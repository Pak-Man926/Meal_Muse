import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:meal_muse/src/core/themes/theme.dart";
import "package:meal_muse/src/features/app_update/domain/app_update_prompt_data.dart";
import "package:meal_muse/src/features/app_update/presentation/screens/app_startup_gate.dart";
import "package:meal_muse/src/features/app_update/presentation/widgets/update_prompt_bottom_sheet.dart";

Widget _wrapWithApp(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AppTheme.saffronLightTheme,
    home: child,
  );
}

void main() {
  group('AppUpdatePromptData version bracket resolution', () {
    test('returns forced when current version is below minSupportedVersion', () {
      final type = AppUpdatePromptData.resolveUpdateType(
        currentVersion: '1.0.2+3',
        minSupportedVersion: '1.1.0',
        latestVersion: '1.2.0',
      );
      expect(type, AppUpdateType.forced);
    });

    test('returns optional when current version is between min (inclusive) and latest (exclusive)', () {
      expect(
        AppUpdatePromptData.resolveUpdateType(
          currentVersion: '1.1.0',
          minSupportedVersion: '1.1.0',
          latestVersion: '1.2.0',
        ),
        AppUpdateType.optional,
      );
      expect(
        AppUpdatePromptData.resolveUpdateType(
          currentVersion: '1.0.2',
          minSupportedVersion: '1.0.0',
          latestVersion: '1.0.10',
        ),
        AppUpdateType.optional,
      );
    });

    test('returns none when current version equals or exceeds latestVersion', () {
      expect(
        AppUpdatePromptData.resolveUpdateType(
          currentVersion: '1.2.0',
          minSupportedVersion: '1.0.0',
          latestVersion: '1.2.0',
        ),
        AppUpdateType.none,
      );
      // App in store review newer than currently published latest_version
      expect(
        AppUpdatePromptData.resolveUpdateType(
          currentVersion: '1.3.0+10',
          minSupportedVersion: '1.0.0',
          latestVersion: '1.2.0',
        ),
        AppUpdateType.none,
      );
    });

    test('parses GET /api/app-config JSON payload and release notes cleanly', () {
      final data = AppUpdatePromptData.fromApiJson(
        {
          'platform': 'android',
          'min_supported_version': '1.0.0',
          'latest_version': '1.1.0',
          'force_update_message': 'Please update to continue.',
          'optional_update_message': 'Fresh recipes await!',
          'release_notes': '- Faster search\n• Bug fixes\n* New coastal recipes',
          'store_url': 'https://play.google.com/store/apps/details?id=com.example.app',
          'update_status': 'optional',
        },
        currentVersion: '1.0.2+3',
      );

      expect(data.updateType, AppUpdateType.optional);
      expect(data.effectiveMessage, 'Fresh recipes await!');
      expect(data.parsedReleaseNotes, [
        'Faster search',
        'Bug fixes',
        'New coastal recipes',
      ]);
      expect(data.normalizedCurrentVersion, '1.0.2');
      expect(data.normalizedLatestVersion, '1.1.0');
    });
  });

  group('UpdatePromptBottomSheet UI', () {
    testWidgets('optional sheet shows release notes, Update Now, and Maybe Later', (tester) async {
      var updated = false;
      var dismissed = false;

      const data = AppUpdatePromptData(
        currentVersion: '1.0.2',
        minSupportedVersion: '1.0.0',
        latestVersion: '1.1.0',
        optionalUpdateMessage: 'A new update is ready for you.',
        releaseNotes: '- Faster meal scheduling\n- Improved dark mode',
      );

      await tester.pumpWidget(
        _wrapWithApp(
          Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: UpdatePromptBottomSheet(
                data: data,
                onUpdate: () => updated = true,
                onLater: () => dismissed = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Update Available'), findsOneWidget);
      expect(find.text('v1.0.2'), findsOneWidget);
      expect(find.text('v1.1.0'), findsOneWidget);
      expect(find.text('A new update is ready for you.'), findsOneWidget);
      expect(find.text("What's New"), findsOneWidget);
      expect(find.text('Faster meal scheduling'), findsOneWidget);
      expect(find.text('Improved dark mode'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.text('Maybe Later'), findsOneWidget);

      await tester.tap(find.text('Update Now'));
      expect(updated, isTrue);

      await tester.tap(find.text('Maybe Later'));
      expect(dismissed, isTrue);
    });

    testWidgets('forced sheet hides Maybe Later and omits What\'s New when release notes are null', (tester) async {
      const data = AppUpdatePromptData(
        currentVersion: '0.9.0',
        minSupportedVersion: '1.0.0',
        latestVersion: '1.1.0',
        forceUpdateMessage: 'This version is no longer supported.',
      );

      await tester.pumpWidget(
        _wrapWithApp(
          const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: UpdatePromptBottomSheet(data: data),
            ),
          ),
          theme: AppTheme.saffronDarkTheme,
        ),
      );

      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('This version is no longer supported.'), findsOneWidget);
      expect(find.text("What's New"), findsNothing);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.text('Maybe Later'), findsNothing);
    });
  });

  group('AppStartupGate flows', () {
    testWidgets('proceeds directly to child when up-to-date or null', (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          AppStartupGate(
            minimumSplashDuration: Duration.zero,
            onCheckUpdate: () async => null,
            child: const Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Dashboard Home'), findsOneWidget);
      expect(find.text('Update Available'), findsNothing);
      expect(find.text('Update Required'), findsNothing);
    });

    testWidgets('shows dismissible optional bottom sheet over child app', (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          AppStartupGate(
            minimumSplashDuration: Duration.zero,
            onCheckUpdate: () async => const AppUpdatePromptData(
              currentVersion: '1.0.2',
              minSupportedVersion: '1.0.0',
              latestVersion: '1.1.0',
              releaseNotes: '- Smoother recipe browsing',
            ),
            child: const Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Dashboard Home'), findsOneWidget);
      expect(find.text('Update Available'), findsOneWidget);
      expect(find.text('Smoother recipe browsing'), findsOneWidget);

      await tester.tap(find.text('Maybe Later'));
      await tester.pumpAndSettle();
      expect(find.text('Update Available'), findsNothing);
      expect(find.text('Dashboard Home'), findsOneWidget);
    });

    testWidgets('blocks access to child and shows non-dismissible sheet on forced update', (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          AppStartupGate(
            minimumSplashDuration: Duration.zero,
            onCheckUpdate: () async => const AppUpdatePromptData(
              currentVersion: '0.9.5',
              minSupportedVersion: '1.0.0',
              latestVersion: '1.1.0',
              releaseNotes: '- Required security update',
            ),
            child: const Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Dashboard Home'), findsNothing);
      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('Required security update'), findsOneWidget);
      expect(find.text('Maybe Later'), findsNothing);
    });

    testWidgets('fails open and loads child if update check throws', (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          AppStartupGate(
            minimumSplashDuration: Duration.zero,
            onCheckUpdate: () async => throw Exception('Endpoint not live yet'),
            child: const Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Dashboard Home'), findsOneWidget);
    });
  });
}
