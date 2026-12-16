import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:meal_muse/src/core/themes/theme.dart";
import "package:meal_muse/src/features/app_update/data/app_update_repository.dart";
import "package:meal_muse/src/features/app_update/domain/app_update_model.dart";
import "package:meal_muse/src/features/app_update/presentation/providers/app_update_provider.dart";
import "package:meal_muse/src/features/app_update/presentation/screens/app_startup_gate.dart";
import "package:meal_muse/src/features/app_update/presentation/widgets/update_prompt_bottom_sheet.dart";

class _FakeAppUpdateRepository extends AppUpdateRepository {
  final Future<AppUpdate> Function() handler;

  _FakeAppUpdateRepository(this.handler);

  @override
  Future<AppUpdate> getAppConfig() => handler();
}

AppUpdate _makeConfig({
  String platform = 'android',
  String minSupportedVersion = '1.0.0',
  String latestVersion = '1.1.0',
  String forceUpdateMessage = 'Please update Meal Muse to continue.',
  String optionalUpdateMessage = 'A fresher Meal Muse is ready!',
  String releaseNotes = '',
  String storeUrl = 'https://play.google.com/store/apps/details?id=com.example',
  bool maintenanceMode = false,
  dynamic maintenanceMessage,
  String updateStatus = 'up_to_date',
  bool forceUpdate = false,
  bool optionalUpdate = false,
}) {
  return AppUpdate(
    platform: platform,
    minSupportedVersion: minSupportedVersion,
    latestVersion: latestVersion,
    forceUpdateMessage: forceUpdateMessage,
    optionalUpdateMessage: optionalUpdateMessage,
    releaseNotes: releaseNotes,
    storeUrl: storeUrl,
    maintenanceMode: maintenanceMode,
    maintenanceMessage: maintenanceMessage,
    updateStatus: updateStatus,
    forceUpdate: forceUpdate,
    optionalUpdate: optionalUpdate,
    updatedAt: '2026-12-16 12:00:00',
    serverTime: DateTime.utc(2026, 12, 16, 12),
  );
}

Widget _wrapWithApp(
  Widget child, {
  ThemeData? theme,
  List<dynamic> overrides = const [],
}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(theme: theme ?? AppTheme.saffronLightTheme, home: child),
  );
}

void main() {
  group('resolveAppUpdateDecision & version bracket helpers', () {
    test(
      'honors explicit backend flags (force, optional, up_to_date, maintenance)',
      () {
        expect(
          resolveAppUpdateDecision(
            config: _makeConfig(
              maintenanceMode: true,
              forceUpdate: true,
              updateStatus: 'force',
            ),
            currentVersion: '1.0.0',
          ),
          AppUpdateDecision.maintenance,
        );

        expect(
          resolveAppUpdateDecision(
            config: _makeConfig(forceUpdate: true, updateStatus: 'force'),
            currentVersion: '0.9.0',
          ),
          AppUpdateDecision.forced,
        );

        expect(
          resolveAppUpdateDecision(
            config: _makeConfig(optionalUpdate: true, updateStatus: 'optional'),
            currentVersion: '1.0.2',
          ),
          AppUpdateDecision.optional,
        );

        expect(
          resolveAppUpdateDecision(
            config: _makeConfig(updateStatus: 'up_to_date'),
            currentVersion: '1.1.0',
          ),
          AppUpdateDecision.none,
        );
      },
    );

    test(
      'falls back to local SemVer bracket when backend status is unknown',
      () {
        expect(
          resolveAppUpdateDecision(
            config: _makeConfig(
              minSupportedVersion: '1.1.0',
              latestVersion: '1.2.0',
              updateStatus: 'unknown',
            ),
            currentVersion: '1.0.2+3',
          ),
          AppUpdateDecision.forced,
        );

        expect(
          resolveAppUpdateDecision(
            config: _makeConfig(
              minSupportedVersion: '1.0.0',
              latestVersion: '1.0.10',
              updateStatus: 'unknown',
            ),
            currentVersion: '1.0.2',
          ),
          AppUpdateDecision.optional,
        );

        // Build in store review newer than latest_version
        expect(
          resolveAppUpdateDecision(
            config: _makeConfig(
              minSupportedVersion: '1.0.0',
              latestVersion: '1.2.0',
              updateStatus: 'unknown',
            ),
            currentVersion: '1.3.0+10',
          ),
          AppUpdateDecision.none,
        );
      },
    );

    test('parses multiline and bulleted release notes cleanly', () {
      final config = _makeConfig(
        releaseNotes: '- Faster search\n• Bug fixes\n* New coastal recipes',
      );
      expect(config.parsedReleaseNotes, [
        'Faster search',
        'Bug fixes',
        'New coastal recipes',
      ]);
    });

    test(
      'AppUpdate.fromJson handles null release_notes and nullable backend fields safely',
      () {
        final parsed = AppUpdate.fromJson({
          'platform': 'android',
          'min_supported_version': '1.0.3',
          'latest_version': '1.0.3',
          'force_update_message': 'Please update from the Play Store.',
          'optional_update_message': null,
          'release_notes': null,
          'store_url':
              'https://play.google.com/store/apps/details?id=com.mealmuse.app',
          'maintenance_mode': false,
          'maintenance_message': null,
          'update_status': 'force',
          'force_update': true,
          'optional_update': false,
          'updated_at': '2026-12-16 18:03:00',
          'server_time': '2026-12-16T18:03:00+03:00',
        });

        expect(parsed.platform, 'android');
        expect(parsed.releaseNotes, '');
        expect(parsed.parsedReleaseNotes, isEmpty);
        expect(parsed.forceUpdate, isTrue);
        expect(
          resolveAppUpdateDecision(config: parsed, currentVersion: '1.0.2'),
          AppUpdateDecision.forced,
        );
      },
    );
  });

  group('UpdatePromptBottomSheet UI', () {
    testWidgets(
      'optional sheet shows release notes, Update Now, and Maybe Later',
      (tester) async {
        var updated = false;
        var dismissed = false;

        final config = _makeConfig(
          latestVersion: '1.1.0',
          optionalUpdateMessage: 'A new update is ready for you.',
          releaseNotes: '- Faster meal scheduling\n- Improved dark mode',
          optionalUpdate: true,
          updateStatus: 'optional',
        );

        await tester.pumpWidget(
          _wrapWithApp(
            Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: UpdatePromptBottomSheet(
                  appUpdate: config,
                  isForced: false,
                  currentVersion: '1.0.2',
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
      },
    );

    testWidgets(
      'forced sheet hides Maybe Later and omits What\'s New when release notes are empty',
      (tester) async {
        final config = _makeConfig(
          minSupportedVersion: '1.0.0',
          latestVersion: '1.1.0',
          forceUpdateMessage: 'This version is no longer supported.',
          releaseNotes: '',
          forceUpdate: true,
          updateStatus: 'force',
        );

        await tester.pumpWidget(
          _wrapWithApp(
            Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: UpdatePromptBottomSheet(
                  appUpdate: config,
                  isForced: true,
                  currentVersion: '0.9.0',
                ),
              ),
            ),
            theme: AppTheme.saffronDarkTheme,
          ),
        );

        expect(find.text('Update Required'), findsOneWidget);
        expect(
          find.text('This version is no longer supported.'),
          findsOneWidget,
        );
        expect(find.text("What's New"), findsNothing);
        expect(find.text('Update Now'), findsOneWidget);
        expect(find.text('Maybe Later'), findsNothing);
      },
    );
  });

  group('AppStartupGate Riverpod flows', () {
    testWidgets('proceeds directly to child when up to date', (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          const AppStartupGate(
            child: Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
          overrides: [
            startupSplashMinDurationProvider.overrideWithValue(Duration.zero),
            currentAppVersionProvider.overrideWithValue('1.1.0'),
            appUpdateRepositoryProvider.overrideWithValue(
              _FakeAppUpdateRepository(() async => _makeConfig()),
            ),
          ],
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Dashboard Home'), findsOneWidget);
      expect(find.text('Update Available'), findsNothing);
      expect(find.text('Update Required'), findsNothing);
    });

    testWidgets('shows dismissible optional bottom sheet over child app', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(
          const AppStartupGate(
            child: Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
          overrides: [
            startupSplashMinDurationProvider.overrideWithValue(Duration.zero),
            currentAppVersionProvider.overrideWithValue('1.0.2'),
            appUpdateRepositoryProvider.overrideWithValue(
              _FakeAppUpdateRepository(
                () async => _makeConfig(
                  latestVersion: '1.1.0',
                  releaseNotes: '- Smoother recipe browsing',
                  optionalUpdate: true,
                  updateStatus: 'optional',
                ),
              ),
            ),
          ],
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

    testWidgets(
      'blocks access to child and shows non-dismissible sheet on forced update',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            const AppStartupGate(
              child: Scaffold(body: Center(child: Text('Dashboard Home'))),
            ),
            overrides: [
              startupSplashMinDurationProvider.overrideWithValue(Duration.zero),
              currentAppVersionProvider.overrideWithValue('0.9.5'),
              appUpdateRepositoryProvider.overrideWithValue(
                _FakeAppUpdateRepository(
                  () async => _makeConfig(
                    minSupportedVersion: '1.0.0',
                    latestVersion: '1.1.0',
                    releaseNotes: '- Required security update',
                    forceUpdate: true,
                    updateStatus: 'force',
                  ),
                ),
              ),
            ],
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Dashboard Home'), findsNothing);
        expect(find.text('Update Required'), findsOneWidget);
        expect(find.text('Required security update'), findsOneWidget);
        expect(find.text('Maybe Later'), findsNothing);
      },
    );

    testWidgets(
      'shows maintenance bottom sheet and allows retry to enter app',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          _wrapWithApp(
            const AppStartupGate(
              child: Scaffold(body: Center(child: Text('Dashboard Home'))),
            ),
            overrides: [
              startupSplashMinDurationProvider.overrideWithValue(Duration.zero),
              currentAppVersionProvider.overrideWithValue('1.1.0'),
              appUpdateRepositoryProvider.overrideWithValue(
                _FakeAppUpdateRepository(() async {
                  callCount++;
                  if (callCount == 1) {
                    return _makeConfig(
                      maintenanceMode: true,
                      maintenanceMessage: 'Quick kitchen upgrades underway.',
                    );
                  }
                  return _makeConfig();
                }),
              ),
            ],
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Dashboard Home'), findsNothing);
        expect(find.text("We'll Be Right Back"), findsOneWidget);
        expect(find.text('Quick kitchen upgrades underway.'), findsOneWidget);

        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();
        expect(find.text('Dashboard Home'), findsOneWidget);
        expect(callCount, 2);
      },
    );

    testWidgets('fails open and loads child if repository throws', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(
          const AppStartupGate(
            child: Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
          overrides: [
            startupSplashMinDurationProvider.overrideWithValue(Duration.zero),
            currentAppVersionProvider.overrideWithValue('1.0.2'),
            appUpdateRepositoryProvider.overrideWithValue(
              _FakeAppUpdateRepository(
                () async => throw Exception('Endpoint not live yet'),
              ),
            ),
          ],
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Dashboard Home'), findsOneWidget);
    });
  });
}
