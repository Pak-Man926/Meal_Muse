import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';
import 'package:meal_muse/src/core/constants/constants.dart';
import 'package:meal_muse/src/core/network/dio_client.dart';
import 'package:meal_muse/src/features/app_update/data/app_update_repository.dart';
import 'package:meal_muse/src/features/app_update/domain/app_update_model.dart';

final _logger = Logger();

/// Decision resolved from the backend [AppUpdate] response.
enum AppUpdateDecision {
  /// App is up to date (or check failed open) — proceed straight into the app.
  none,

  /// App version is between min supported and latest — prompt optionally.
  optional,

  /// App version is below min supported — block app entry until updated.
  forced,

  /// Backend has enabled maintenance mode for this platform.
  maintenance,
}

/// Immutable update check state managed by [AppUpdateNotifier].
class AppUpdateState {
  final AppUpdate? config;
  final String currentVersion;
  final AppUpdateDecision decision;
  final bool optionalPromptDismissed;

  /// True when a `force_update` (HTTP 426) or `maintenance` (HTTP 503) state
  /// arrived mid-session from another API call after startup already finished.
  final bool triggeredMidSession;

  const AppUpdateState({
    this.config,
    required this.currentVersion,
    required this.decision,
    this.optionalPromptDismissed = false,
    this.triggeredMidSession = false,
  });

  const AppUpdateState.upToDate({this.config, this.currentVersion = ''})
    : decision = AppUpdateDecision.none,
      optionalPromptDismissed = false,
      triggeredMidSession = false;

  bool get isForced => decision == AppUpdateDecision.forced;
  bool get isOptional => decision == AppUpdateDecision.optional;
  bool get isMaintenance => decision == AppUpdateDecision.maintenance;
  bool get isBlocking => isForced || isMaintenance;
  bool get shouldShowOptionalPrompt =>
      isOptional && config != null && !optionalPromptDismissed;

  AppUpdateState copyWith({
    AppUpdate? config,
    String? currentVersion,
    AppUpdateDecision? decision,
    bool? optionalPromptDismissed,
    bool? triggeredMidSession,
  }) {
    return AppUpdateState(
      config: config ?? this.config,
      currentVersion: currentVersion ?? this.currentVersion,
      decision: decision ?? this.decision,
      optionalPromptDismissed:
          optionalPromptDismissed ?? this.optionalPromptDismissed,
      triggeredMidSession: triggeredMidSession ?? this.triggeredMidSession,
    );
  }
}

/// Provides the [AppUpdateRepository] instance (overridable in tests).
final appUpdateRepositoryProvider = Provider<AppUpdateRepository>((ref) {
  return AppUpdateRepository();
});

/// Minimum time to show the branded startup gate before transitioning.
/// Override with [Duration.zero] in widget tests.
final startupSplashMinDurationProvider = Provider<Duration>((ref) {
  return const Duration(milliseconds: 900);
});

/// Resolves the running app version from GetStorage (populated in `main.dart`)
/// with a safe fallback to [packageInfo].
final currentAppVersionProvider = Provider<String>((ref) {
  try {
    final stored = GetStorage().read<String>('app_version');
    if (stored != null && stored.trim().isNotEmpty) {
      return stored.trim();
    }
  } catch (_) {
    // GetStorage may not be initialized in isolated tests.
  }

  try {
    return packageInfo.version.trim();
  } catch (_) {
    return '';
  }
});

/// Manages fetching `GET /api/app-config` on app start and listening for
/// mid-session `HTTP 426` / `HTTP 503` blocking responses from [ApiClient].
class AppUpdateNotifier extends AsyncNotifier<AppUpdateState> {
  StreamSubscription<AppUpdate>? _blockingSub;

  @override
  Future<AppUpdateState> build() async {
    _blockingSub?.cancel();
    _blockingSub = ApiClient.blockingStatusStream.listen(applyBlockingResponse);
    ref.onDispose(() {
      _blockingSub?.cancel();
      _blockingSub = null;
    });

    return _checkForUpdate();
  }

  Future<AppUpdateState> _checkForUpdate() async {
    final repository = ref.read(appUpdateRepositoryProvider);
    final currentVersion = ref.read(currentAppVersionProvider);
    final minSplash = ref.read(startupSplashMinDurationProvider);

    final splashDelay = minSplash > Duration.zero
        ? Future<void>.delayed(minSplash)
        : Future<void>.value();

    try {
      final results = await Future.wait<dynamic>([
        repository.getAppConfig(),
        splashDelay,
      ]);
      final config = results.first as AppUpdate;
      final decision = resolveAppUpdateDecision(
        config: config,
        currentVersion: currentVersion,
      );

      return AppUpdateState(
        config: config,
        currentVersion: currentVersion,
        decision: decision,
      );
    } catch (e, stackTrace) {
      // Fail open so network/API errors never lock users out on startup.
      _logger.w(
        'AppUpdateNotifier: Failed to fetch app config; continuing to app.',
        error: e,
        stackTrace: stackTrace,
      );
      await splashDelay;
      return AppUpdateState.upToDate(currentVersion: currentVersion);
    }
  }

  /// Applies a mid-session `HTTP 426` (`force_update`) or `HTTP 503`
  /// (`maintenance`) response intercepted by [ApiClient].
  void applyBlockingResponse(AppUpdate config) {
    final currentVersion = ref.read(currentAppVersionProvider);
    final decision = resolveAppUpdateDecision(
      config: config,
      currentVersion: currentVersion,
    );
    if (decision != AppUpdateDecision.forced &&
        decision != AppUpdateDecision.maintenance) {
      return;
    }

    state = AsyncData(
      AppUpdateState(
        config: config,
        currentVersion: currentVersion,
        decision: decision,
        triggeredMidSession: true,
      ),
    );
  }

  /// Marks the optional update prompt as dismissed for this session.
  void dismissOptionalPrompt() {
    final current = state.value;
    if (current == null || current.optionalPromptDismissed) return;
    state = AsyncData(current.copyWith(optionalPromptDismissed: true));
  }

  /// Re-runs the startup config check (e.g. from maintenance mode retry).
  Future<void> recheck() async {
    state = const AsyncLoading();
    state = AsyncData(await _checkForUpdate());
  }
}

/// Primary Riverpod provider watched by [AppStartupGate] and global overlay.
final appUpdateProvider =
    AsyncNotifierProvider<AppUpdateNotifier, AppUpdateState>(
      AppUpdateNotifier.new,
    );

/// Resolves the [AppUpdateDecision] from the streamlined 4-state [AppUpdate] payload.
///
/// Uses a clean server-driven switch on `config.status`:
/// - `maintenance` -> [AppUpdateDecision.maintenance]
/// - `force_update` -> [AppUpdateDecision.forced]
/// - `optional_update` -> [AppUpdateDecision.optional]
/// - `up_to_date` -> [AppUpdateDecision.none]
/// Falls back to `updateRequired` / SemVer bracket comparison only if `status` is `unknown`.
AppUpdateDecision resolveAppUpdateDecision({
  required AppUpdate config,
  required String currentVersion,
}) {
  switch (config.status) {
    case AppUpdate.statusMaintenance:
      return AppUpdateDecision.maintenance;
    case AppUpdate.statusForceUpdate:
      return AppUpdateDecision.forced;
    case AppUpdate.statusOptionalUpdate:
      return AppUpdateDecision.optional;
    case AppUpdate.statusUpToDate:
      return AppUpdateDecision.none;
    default:
      if (config.updateRequired) {
        return AppUpdateDecision.forced;
      }
      return resolveVersionBracket(
        currentVersion: currentVersion,
        minSupportedVersion: config.minSupportedVersion ?? '',
        latestVersion: config.latestVersion ?? '',
      );
  }
}

/// Normalizes SemVer strings such as `v1.0.2+3` -> `1.0.2`.
String? normalizeSemVer(String? raw) {
  if (raw == null) return null;
  var value = raw.trim();
  if (value.isEmpty) return null;

  value = value.replaceFirst(RegExp(r'^[vV]+'), '');
  final plusIndex = value.indexOf('+');
  if (plusIndex != -1) {
    value = value.substring(0, plusIndex);
  }
  value = value.trim();

  if (!RegExp(r'^\d+\.\d+(\.\d+)?$').hasMatch(value)) {
    return null;
  }
  return value;
}

/// Compares two normalized SemVer strings (`< 0` if a < b, `0` if equal, `> 0` if a > b).
int compareSemVer(String a, String b) {
  final partsA = a.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final partsB = b.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final maxLen = partsA.length > partsB.length ? partsA.length : partsB.length;

  for (var i = 0; i < maxLen; i++) {
    final numA = i < partsA.length ? partsA[i] : 0;
    final numB = i < partsB.length ? partsB[i] : 0;
    if (numA != numB) {
      return numA.compareTo(numB);
    }
  }
  return 0;
}

/// Local SemVer bracket fallback used only if the server returns `status: "unknown"`.
AppUpdateDecision resolveVersionBracket({
  required String currentVersion,
  required String minSupportedVersion,
  required String latestVersion,
}) {
  final current = normalizeSemVer(currentVersion);
  final minSupported = normalizeSemVer(minSupportedVersion);
  final latest = normalizeSemVer(latestVersion);

  if (current == null) {
    return AppUpdateDecision.none;
  }
  if (minSupported != null && compareSemVer(current, minSupported) < 0) {
    return AppUpdateDecision.forced;
  }
  if (latest != null && compareSemVer(current, latest) < 0) {
    return AppUpdateDecision.optional;
  }
  return AppUpdateDecision.none;
}

/// Presentation helpers on [AppUpdate].
extension AppUpdatePresentationX on AppUpdate {
  String get normalizedLatestVersion {
    final raw = latestVersion ?? '';
    return normalizeSemVer(raw) ?? raw.trim();
  }

  String effectiveMessage({required bool isForced}) {
    final msg = message?.trim() ?? '';
    if (msg.isNotEmpty) return msg;

    if (isForced) {
      return 'A critical update is required to keep using Meal Muse. Please update to the latest version to continue.';
    }
    return 'A fresher version of Meal Muse is available with improvements and new touches for your kitchen.';
  }

  String get effectiveMaintenanceMessage {
    final msg = message?.trim() ?? '';
    return msg.isNotEmpty
        ? msg
        : 'Meal Muse is currently undergoing scheduled maintenance. Please check back shortly.';
  }

  /// Splits multiline release notes from the backend into clean displayable items.
  List<String> get parsedReleaseNotes {
    final raw = releaseNotes?.trim() ?? '';
    if (raw.isEmpty) return const [];

    return raw
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .map((line) => line.replaceFirst(RegExp(r'^[-*•]+\s*'), '').trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }
}
