import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:meal_muse/src/core/constants/constants.dart";
import "package:meal_muse/src/core/constants/spacing.dart";
import "package:meal_muse/src/features/app_update/domain/app_update_model.dart";
import "package:meal_muse/src/features/app_update/presentation/providers/app_update_provider.dart";
import "package:meal_muse/src/features/app_update/presentation/widgets/update_prompt_bottom_sheet.dart";

/// Minimal branded startup gate powered by Riverpod ([appUpdateProvider]).
///
/// Flow:
/// - `AsyncLoading`: shows the minimal Meal Muse startup screen with spinner.
/// - `none` (or check error, fail-open): transitions smoothly to [child].
/// - `optional` (`min <= current < latest`): transitions to [child] and opens
///   the dismissible [UpdatePromptBottomSheet] once.
/// - `forced` (`current < min`): stays on the branded backdrop (without
///   exposing [child]) and slides up the non-dismissible
///   [UpdatePromptBottomSheet].
/// - `maintenance`: stays on the branded backdrop and slides up
///   [MaintenanceBottomSheet] with a Retry action.
class AppStartupGate extends ConsumerStatefulWidget {
  final Widget child;

  /// Optional override for the "Update Now" button action (useful in tests).
  final VoidCallback? onUpdatePressed;

  const AppStartupGate({super.key, required this.child, this.onUpdatePressed});

  @override
  ConsumerState<AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends ConsumerState<AppStartupGate> {
  bool _optionalSheetQueued = false;

  @override
  void initState() {
    super.initState();
    // Handle the case where appUpdateProvider already has data on initial build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref.read(appUpdateProvider).value;
      if (current != null && current.shouldShowOptionalPrompt) {
        _presentOptionalSheet(current);
      }
    });
  }

  void _presentOptionalSheet(AppUpdateState updateState) {
    final config = updateState.config;
    if (config == null || _optionalSheetQueued) return;
    _optionalSheetQueued = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showUpdatePromptBottomSheet(
        context,
        appUpdate: config,
        isForced: false,
        currentVersion: updateState.currentVersion,
        onUpdate: widget.onUpdatePressed,
      ).whenComplete(() {
        if (!mounted) return;
        ref.read(appUpdateProvider.notifier).dismissOptionalPrompt();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppUpdateState>>(appUpdateProvider, (prev, next) {
      final data = next.value;
      if (data != null && data.shouldShowOptionalPrompt) {
        _presentOptionalSheet(data);
      }
    });

    final updateAsync = ref.watch(appUpdateProvider);

    final Widget activeView = updateAsync.when(
      loading: () => const _BrandedStartupView(
        key: ValueKey('app_startup_checking'),
        isChecking: true,
      ),
      error: (error, stackTrace) =>
          KeyedSubtree(key: const ValueKey('app_ready'), child: widget.child),
      data: (updateState) {
        if (!updateState.triggeredMidSession &&
            updateState.isForced &&
            updateState.config != null) {
          return _BrandedStartupView(
            key: const ValueKey('app_startup_forced'),
            isChecking: false,
            forcedConfig: updateState.config,
            currentVersion: updateState.currentVersion,
            onUpdatePressed: widget.onUpdatePressed,
          );
        }

        if (!updateState.triggeredMidSession &&
            updateState.isMaintenance &&
            updateState.config != null) {
          return _BrandedStartupView(
            key: const ValueKey('app_startup_maintenance'),
            isChecking: false,
            maintenanceConfig: updateState.config,
            onRetryMaintenance: () =>
                ref.read(appUpdateProvider.notifier).recheck(),
          );
        }

        return KeyedSubtree(
          key: const ValueKey('app_ready'),
          child: widget.child,
        );
      },
    );

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: activeView,
    );
  }
}

class _BrandedStartupView extends StatelessWidget {
  final bool isChecking;
  final AppUpdate? forcedConfig;
  final AppUpdate? maintenanceConfig;
  final String currentVersion;
  final VoidCallback? onUpdatePressed;
  final VoidCallback? onRetryMaintenance;

  const _BrandedStartupView({
    super.key,
    required this.isChecking,
    this.forcedConfig,
    this.maintenanceConfig,
    this.currentVersion = '',
    this.onUpdatePressed,
    this.onRetryMaintenance,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final hasBlockingSheet = forcedConfig != null || maintenanceConfig != null;

    return PopScope(
      canPop: !hasBlockingSheet,
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: Stack(
          children: [
            // Centered minimal Meal Muse branding
            SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: hasBlockingSheet ? 260 : 0),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          // color: colorScheme.primary.withValues(
                          //   alpha: isDark ? 0.16 : 0.1,
                          // ),
                          borderRadius: BorderRadius.circular(28),
                          // border: Border.all(
                          //   //color: colorScheme.primary.withValues(alpha: 0.2),
                          // ),
                        ),
                        child: Center(
                          child: Image.asset(
                            'assets/icons8-food-100.png',
                            width: 58,
                            height: 58,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.restaurant_menu_rounded,
                                size: 46,
                                color: colorScheme.primary,
                              );
                            },
                          ),
                        ),
                      ),
                      const Spacing.vertical(18),
                      Text(
                        appName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (isChecking) ...[
                        const Spacing.vertical(28),
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Non-dismissible blocking bottom sheet (forced update or maintenance)
            if (hasBlockingSheet) ...[
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.35),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: TweenAnimationBuilder<Offset>(
                  tween: Tween(begin: const Offset(0, 1), end: Offset.zero),
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  builder: (context, offset, child) {
                    return FractionalTranslation(
                      translation: offset,
                      child: child,
                    );
                  },
                  child: forcedConfig != null
                      ? UpdatePromptBottomSheet(
                          appUpdate: forcedConfig!,
                          isForced: true,
                          currentVersion: currentVersion,
                          onUpdate: onUpdatePressed,
                        )
                      : MaintenanceBottomSheet(
                          appUpdate: maintenanceConfig!,
                          onRetry: onRetryMaintenance ?? () {},
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
