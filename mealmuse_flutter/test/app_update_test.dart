import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:meal_muse/src/app.dart";
import "package:meal_muse/src/core/network/dio_client.dart";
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

class _StubHttpAdapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions options) responder;
  RequestOptions? lastRequest;

  _StubHttpAdapter(this.responder);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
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
  group('Streamlined 4-state AppUpdate.fromJson & decision resolution', () {
    test('parses minimal up_to_date JSON cleanly', () {
      final config = AppUpdate.fromJson({
        'status': 'up_to_date',
        'update_required': false,
      });

      expect(config.status, AppUpdate.statusUpToDate);
      expect(config.updateRequired, isFalse);
      expect(config.message, isNull);
      expect(config.releaseNotes, isNull);
      expect(config.storeUrl, isNull);
      expect(
        resolveAppUpdateDecision(config: config, currentVersion: '1.1.0'),
        AppUpdateDecision.none,
      );
    });

    test('parses optional_update JSON with and without release_notes', () {
      final withNotes = AppUpdate.fromJson({
        'status': 'optional_update',
        'update_required': false,
        'latest_version': '1.5.0',
        'message': 'A new version of Meal Muse is available!',
        'release_notes': '- Faster search\n• Bug fixes\n* New coastal recipes',
        'store_url':
            'https://play.google.com/store/apps/details?id=com.mealmuse.app',
      });

      expect(
        resolveAppUpdateDecision(config: withNotes, currentVersion: '1.2.0'),
        AppUpdateDecision.optional,
      );
      expect(
        withNotes.effectiveMessage(isForced: false),
        'A new version of Meal Muse is available!',
      );
      expect(withNotes.parsedReleaseNotes, [
        'Faster search',
        'Bug fixes',
        'New coastal recipes',
      ]);

      final withoutNotes = AppUpdate.fromJson({
        'status': 'optional_update',
        'update_required': false,
        'latest_version': '1.5.0',
        'message': 'Update available.',
        'store_url':
            'https://play.google.com/store/apps/details?id=com.mealmuse.app',
      });
      expect(withoutNotes.parsedReleaseNotes, isEmpty);
    });

    test('parses force_update JSON cleanly', () {
      final config = AppUpdate.fromJson({
        'status': 'force_update',
        'update_required': true,
        'min_supported_version': '1.2.0',
        'latest_version': '1.5.0',
        'message': 'Please update from the Play Store to continue.',
        'store_url':
            'https://play.google.com/store/apps/details?id=com.mealmuse.app',
      });

      expect(config.updateRequired, isTrue);
      expect(config.minSupportedVersion, '1.2.0');
      expect(config.latestVersion, '1.5.0');
      expect(
        resolveAppUpdateDecision(config: config, currentVersion: '1.0.2'),
        AppUpdateDecision.forced,
      );
    });

    test('parses maintenance JSON cleanly', () {
      final config = AppUpdate.fromJson({
        'status': 'maintenance',
        'update_required': false,
        'message': 'Scheduled maintenance in progress.',
      });

      expect(
        resolveAppUpdateDecision(config: config, currentVersion: '1.0.2'),
        AppUpdateDecision.maintenance,
      );
      expect(
        config.effectiveMaintenanceMessage,
        'Scheduled maintenance in progress.',
      );
    });

    test(
      'falls back to local SemVer bracket when backend status is unknown',
      () {
        final rawConfig = AppUpdate.fromJson({
          'status': 'unknown',
          'min_supported_version': '1.1.0',
          'latest_version': '1.2.0',
          'force_update_message': 'Required update.',
          'optional_update_message': 'Optional update.',
        });

        expect(
          resolveAppUpdateDecision(
            config: rawConfig,
            currentVersion: '1.0.2+3',
          ),
          AppUpdateDecision.forced,
        );
        expect(
          resolveAppUpdateDecision(config: rawConfig, currentVersion: '1.1.5'),
          AppUpdateDecision.optional,
        );
        // App in store review newer than latest_version
        expect(
          resolveAppUpdateDecision(
            config: rawConfig,
            currentVersion: '1.3.0+10',
          ),
          AppUpdateDecision.none,
        );
      },
    );
  });

  group('ApiClient global Dio interceptor', () {
    test(
      'attaches X-Platform and X-App-Version headers automatically',
      () async {
        final adapter = _StubHttpAdapter(
          (options) => ResponseBody.fromString(
            jsonEncode({'ok': true}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );

        final dio = ApiClient.createDio(
          platformReader: () => 'android',
          versionReader: () => '1.0.2',
        )..httpClientAdapter = adapter;

        await dio.get(
          'https://example.test/api/categories',
          options: Options(headers: {'X-Device-ID': 'dev-123'}),
        );

        expect(adapter.lastRequest?.headers['X-Platform'], 'android');
        expect(adapter.lastRequest?.headers['X-App-Version'], '1.0.2');
        expect(adapter.lastRequest?.headers['X-Device-ID'], 'dev-123');
      },
    );

    test(
      'intercepts HTTP 426 and HTTP 503 and emits parsed AppUpdate payloads',
      () async {
        final captured = <AppUpdate>[];
        var statusCodeToReturn = 426;
        Map<String, dynamic> bodyToReturn = {
          'status': 'force_update',
          'update_required': true,
          'min_supported_version': '1.2.0',
          'latest_version': '1.5.0',
          'message': 'Upgrade required via 426.',
          'store_url':
              'https://play.google.com/store/apps/details?id=com.mealmuse.app',
        };

        final adapter = _StubHttpAdapter(
          (options) => ResponseBody.fromString(
            jsonEncode(bodyToReturn),
            statusCodeToReturn,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );

        final dio = ApiClient.createDio(
          platformReader: () => 'android',
          versionReader: () => '1.0.2',
          onBlockingStatus: captured.add,
        )..httpClientAdapter = adapter;

        await expectLater(
          dio.get('https://example.test/api/categories'),
          throwsA(isA<DioException>()),
        );

        expect(captured, hasLength(1));
        expect(captured.first.status, AppUpdate.statusForceUpdate);
        expect(captured.first.updateRequired, isTrue);
        expect(captured.first.message, 'Upgrade required via 426.');

        statusCodeToReturn = 503;
        bodyToReturn = {
          'status': 'maintenance',
          'update_required': false,
          'message': 'Down for kitchen upgrades.',
        };

        await expectLater(
          dio.get('https://example.test/api/categories'),
          throwsA(isA<DioException>()),
        );

        expect(captured, hasLength(2));
        expect(captured.last.status, AppUpdate.statusMaintenance);
        expect(captured.last.message, 'Down for kitchen upgrades.');
      },
    );
  });

  group('UpdatePromptBottomSheet UI', () {
    testWidgets(
      'optional sheet shows release notes, Update Now, and Maybe Later',
      (tester) async {
        var updated = false;
        var dismissed = false;

        const config = AppUpdate(
          status: AppUpdate.statusOptionalUpdate,
          updateRequired: false,
          latestVersion: '1.1.0',
          message: 'A new update is ready for you.',
          releaseNotes: '- Faster meal scheduling\n- Improved dark mode',
          storeUrl:
              'https://play.google.com/store/apps/details?id=com.mealmuse.app',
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
      'forced sheet hides Maybe Later and omits What\'s New when release notes are null',
      (tester) async {
        const config = AppUpdate(
          status: AppUpdate.statusForceUpdate,
          updateRequired: true,
          minSupportedVersion: '1.0.0',
          latestVersion: '1.1.0',
          message: 'This version is no longer supported.',
        );

        await tester.pumpWidget(
          _wrapWithApp(
            const Scaffold(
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

  group('AppStartupGate & GlobalAppUpdateObserver Riverpod flows', () {
    testWidgets('proceeds directly to child when up_to_date', (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          const AppStartupGate(
            child: Scaffold(body: Center(child: Text('Dashboard Home'))),
          ),
          overrides: [
            startupSplashMinDurationProvider.overrideWithValue(Duration.zero),
            currentAppVersionProvider.overrideWithValue('1.1.0'),
            appUpdateRepositoryProvider.overrideWithValue(
              _FakeAppUpdateRepository(
                () async => const AppUpdate(
                  status: AppUpdate.statusUpToDate,
                  updateRequired: false,
                ),
              ),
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
                () async => const AppUpdate(
                  status: AppUpdate.statusOptionalUpdate,
                  updateRequired: false,
                  latestVersion: '1.1.0',
                  message: 'A new version is ready!',
                  releaseNotes: '- Smoother recipe browsing',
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
      'blocks access to child and shows non-dismissible sheet on force_update',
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
                  () async => const AppUpdate(
                    status: AppUpdate.statusForceUpdate,
                    updateRequired: true,
                    minSupportedVersion: '1.0.0',
                    latestVersion: '1.1.0',
                    message: 'Please update to continue.',
                    releaseNotes: '- Required security update',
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
                    return const AppUpdate(
                      status: AppUpdate.statusMaintenance,
                      updateRequired: false,
                      message: 'Quick kitchen upgrades underway.',
                    );
                  }
                  return const AppUpdate(
                    status: AppUpdate.statusUpToDate,
                    updateRequired: false,
                  );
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

    testWidgets(
      'GlobalAppUpdateObserver surfaces mid-session HTTP 426 blocking sheet',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            const GlobalAppUpdateObserver(
              child: AppStartupGate(
                child: Scaffold(
                  body: Center(child: Text('Active Recipe Screen')),
                ),
              ),
            ),
            overrides: [
              startupSplashMinDurationProvider.overrideWithValue(Duration.zero),
              currentAppVersionProvider.overrideWithValue('1.0.2'),
              appUpdateRepositoryProvider.overrideWithValue(
                _FakeAppUpdateRepository(
                  () async => const AppUpdate(
                    status: AppUpdate.statusUpToDate,
                    updateRequired: false,
                  ),
                ),
              ),
            ],
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Active Recipe Screen'), findsOneWidget);
        expect(find.text('Update Required'), findsNothing);

        // Simulate a mid-session HTTP 426 emitted by ApiClient interceptor
        ApiClient.emitBlockingStatus(
          const AppUpdate(
            status: AppUpdate.statusForceUpdate,
            updateRequired: true,
            minSupportedVersion: '1.1.0',
            latestVersion: '1.2.0',
            message: 'Please update Meal Muse to continue.',
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Update Required'), findsOneWidget);
        expect(
          find.text('Please update Meal Muse to continue.'),
          findsOneWidget,
        );
        expect(find.text('Maybe Later'), findsNothing);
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
