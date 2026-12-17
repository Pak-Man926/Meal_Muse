import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:meal_muse/src/core/shared/widgets/network_error_widget.dart";
import "package:meal_muse/src/core/routes/routes.dart";
import "package:meal_muse/src/core/themes/theme.dart";
import "package:meal_muse/src/features/app_update/presentation/providers/app_update_provider.dart";
import "package:meal_muse/src/features/app_update/presentation/widgets/update_prompt_bottom_sheet.dart";

import "core/network/network_provider.dart";
import "core/themes/providers/theme_provider.dart";

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      top: false,
      bottom: true,
      child: MaterialApp.router(
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.saffronLightTheme,
        darkTheme: AppTheme.saffronDarkTheme,
        themeMode: ref.watch(themeProvider),
        builder: (context, child) {
          // Bridge material_ui ThemeData/Localizations for third-party packages
          // that still import package:flutter/material.dart.
          // ignore: deprecated_member_use
          return MaterialUiCompatibilityBridge(
            child: GlobalNetworkObserver(
              child: GlobalAppUpdateObserver(child: child!),
            ),
          );
        },
      ),
    );
  }
}

/// Displays a blocking forced-update (HTTP 426) or maintenance (HTTP 503) sheet
/// over any active route when triggered mid-session by [ApiClient].
class GlobalAppUpdateObserver extends ConsumerWidget {
  final Widget child;

  const GlobalAppUpdateObserver({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateState = ref.watch(appUpdateProvider).value;
    final showOverlay =
        updateState != null &&
        updateState.triggeredMidSession &&
        updateState.isBlocking &&
        updateState.config != null;

    if (!showOverlay) {
      return child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      child: Stack(
        children: [
          child,
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.45),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: Colors.transparent,
              child: updateState.isForced
                  ? UpdatePromptBottomSheet(
                      appUpdate: updateState.config!,
                      isForced: true,
                      currentVersion: updateState.currentVersion,
                    )
                  : MaintenanceBottomSheet(
                      appUpdate: updateState.config!,
                      onRetry: () =>
                          ref.read(appUpdateProvider.notifier).recheck(),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class GlobalNetworkObserver extends ConsumerWidget {
  final Widget child;

  const GlobalNetworkObserver({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectivity = ref.watch(connectivityStatusProvider);
    final isDisconnected =
        connectivity is AsyncData &&
        connectivity.value == ConnectivityStatus.isDisconnected;

    return Stack(
      children: [
        child,
        if (isDisconnected) const Positioned.fill(child: NetworkErrorWidget()),
      ],
    );
  }
}
