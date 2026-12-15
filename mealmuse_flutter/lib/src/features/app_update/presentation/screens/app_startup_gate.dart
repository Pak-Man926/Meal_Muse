import "package:logger/logger.dart";
import "package:material_ui/material_ui.dart";
import "package:meal_muse/src/core/constants/constants.dart";
import "package:meal_muse/src/core/constants/spacing.dart";
import "package:meal_muse/src/features/app_update/domain/app_update_prompt_data.dart";
import "package:meal_muse/src/features/app_update/presentation/widgets/update_prompt_bottom_sheet.dart";

final _logger = Logger();

/// Callback signature for checking app version config on startup.
///
/// Return `null` (or an [AppUpdatePromptData] whose `updateType` is
/// [AppUpdateType.none]) to proceed straight into the app.
typedef UpdateCheckCallback = Future<AppUpdatePromptData?> Function();

enum _StartupGateState { checking, ready, forcedUpdate }

/// Minimal branded startup gate shown on app launch while checking app version.
///
/// Flow:
/// - `none` / `null` (or check error): transitions smoothly to [child].
/// - `optional` (`min <= current < latest`): transitions to [child] and opens
///   the dismissible [UpdatePromptBottomSheet] over it.
/// - `forced` (`current < min`): stays on the branded backdrop (without
///   exposing [child]) and slides up the non-dismissible
///   [UpdatePromptBottomSheet].
class AppStartupGate extends StatefulWidget {
  final Widget child;

  /// Hook for connecting your `GET /api/app-config` check later.
  ///
  /// When omitted, the gate shows a brief branded startup reveal and proceeds
  /// directly to [child] so the app remains unaffected while in review.
  final UpdateCheckCallback? onCheckUpdate;

  /// Optional override for the "Update Now" button action.
  final VoidCallback? onUpdatePressed;

  /// Optional static prompt data for previewing the optional or forced bottom
  /// sheet locally without a live backend. Leave `null` in production.
  final AppUpdatePromptData? previewPrompt;

  /// Minimum time to display the branded startup screen before transitioning.
  final Duration minimumSplashDuration;

  const AppStartupGate({
    super.key,
    required this.child,
    this.onCheckUpdate,
    this.onUpdatePressed,
    this.previewPrompt,
    this.minimumSplashDuration = const Duration(milliseconds: 900),
  });

  @override
  State<AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends State<AppStartupGate> {
  _StartupGateState _state = _StartupGateState.checking;
  AppUpdatePromptData? _promptData;
  bool _optionalSheetShown = false;

  @override
  void initState() {
    super.initState();
    _runStartupCheck();
  }

  Future<void> _runStartupCheck() async {
    final splashDelay = widget.minimumSplashDuration > Duration.zero
        ? Future<void>.delayed(widget.minimumSplashDuration)
        : Future<void>.value();

    AppUpdatePromptData? result;
    try {
      final checkFuture = widget.previewPrompt != null
          ? Future<AppUpdatePromptData?>.value(widget.previewPrompt)
          : (widget.onCheckUpdate != null
                ? widget.onCheckUpdate!()
                : Future<AppUpdatePromptData?>.value(null));

      final results = await Future.wait<dynamic>([checkFuture, splashDelay]);
      result = results.first as AppUpdatePromptData?;
    } catch (e, stackTrace) {
      // Fail open so network/API errors never lock users out of the app.
      _logger.w(
        "AppStartupGate: Update check failed; continuing to app.",
        error: e,
        stackTrace: stackTrace,
      );
      await splashDelay;
    }

    if (!mounted) return;

    if (result != null && result.isForced) {
      setState(() {
        _promptData = result;
        _state = _StartupGateState.forcedUpdate;
      });
      return;
    }

    setState(() {
      _promptData = result;
      _state = _StartupGateState.ready;
    });

    if (result != null && result.isOptional && !_optionalSheetShown) {
      _optionalSheetShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showUpdatePromptBottomSheet(
          context,
          data: result!,
          onUpdate: widget.onUpdatePressed,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _state == _StartupGateState.ready
          ? KeyedSubtree(key: const ValueKey('app_ready'), child: widget.child)
          : _BrandedStartupView(
              key: const ValueKey('app_startup'),
              isChecking: _state == _StartupGateState.checking,
              forcedPrompt: _state == _StartupGateState.forcedUpdate
                  ? _promptData
                  : null,
              onUpdatePressed: widget.onUpdatePressed,
            ),
    );
  }
}

class _BrandedStartupView extends StatelessWidget {
  final bool isChecking;
  final AppUpdatePromptData? forcedPrompt;
  final VoidCallback? onUpdatePressed;

  const _BrandedStartupView({
    super.key,
    required this.isChecking,
    this.forcedPrompt,
    this.onUpdatePressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final hasForcedPrompt = forcedPrompt != null;

    return PopScope(
      canPop: !hasForcedPrompt,
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: Stack(
          children: [
            // Centered minimal Meal Muse branding
            SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: hasForcedPrompt ? 260 : 0),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(
                            alpha: isDark ? 0.16 : 0.1,
                          ),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: colorScheme.primary.withValues(alpha: 0.2),
                          ),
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

            // Non-dismissible forced update bottom sheet overlay
            if (hasForcedPrompt) ...[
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
                  child: UpdatePromptBottomSheet(
                    data: forcedPrompt!,
                    onUpdate: onUpdatePressed,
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
