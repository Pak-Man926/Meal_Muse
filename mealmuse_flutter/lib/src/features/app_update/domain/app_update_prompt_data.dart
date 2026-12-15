/// Represents the update action required for the running app version.
enum AppUpdateType {
  /// Running version is equal to or newer than `latestVersion` (including builds in store review).
  none,

  /// Running version is between `minSupportedVersion` (inclusive) and `latestVersion` (exclusive).
  optional,

  /// Running version is strictly older than `minSupportedVersion`.
  forced,
}

/// UI data model mirroring the payload returned by `GET /api/app-config`.
///
/// Pass this directly to [UpdatePromptBottomSheet] or return it from
/// `AppStartupGate.onCheckUpdate` once the API endpoint is connected.
class AppUpdatePromptData {
  final String currentVersion;
  final String minSupportedVersion;
  final String latestVersion;
  final String? forceUpdateMessage;
  final String? optionalUpdateMessage;
  final String? releaseNotes;
  final String? storeUrl;

  /// Optional explicit override (for example, mapped from the API's
  /// `update_status` field). When null, [updateType] is computed locally
  /// by comparing [currentVersion] against [minSupportedVersion] and [latestVersion].
  final AppUpdateType? overrideType;

  const AppUpdatePromptData({
    required this.currentVersion,
    required this.minSupportedVersion,
    required this.latestVersion,
    this.forceUpdateMessage,
    this.optionalUpdateMessage,
    this.releaseNotes,
    this.storeUrl,
    this.overrideType,
  });

  /// Maps a raw JSON object from `GET /api/app-config?platform=...` into UI data.
  factory AppUpdatePromptData.fromApiJson(
    Map<String, dynamic> json, {
    required String currentVersion,
  }) {
    final minSupported = (json['min_supported_version'] ?? '').toString().trim();
    final latest = (json['latest_version'] ?? '').toString().trim();

    AppUpdateType? parsedOverride;
    final rawStatus = json['update_status']?.toString().toLowerCase().trim();
    if (rawStatus == 'force') {
      parsedOverride = AppUpdateType.forced;
    } else if (rawStatus == 'optional') {
      parsedOverride = AppUpdateType.optional;
    } else if (rawStatus == 'up_to_date') {
      parsedOverride = AppUpdateType.none;
    }

    return AppUpdatePromptData(
      currentVersion: currentVersion,
      minSupportedVersion: minSupported,
      latestVersion: latest,
      forceUpdateMessage: _cleanNullableString(json['force_update_message']),
      optionalUpdateMessage: _cleanNullableString(
        json['optional_update_message'],
      ),
      releaseNotes: _cleanNullableString(json['release_notes']),
      storeUrl: _cleanNullableString(json['store_url']),
      overrideType: parsedOverride,
    );
  }

  /// Resolves whether no update, an optional update, or a forced update applies.
  AppUpdateType get updateType =>
      overrideType ??
      resolveUpdateType(
        currentVersion: currentVersion,
        minSupportedVersion: minSupportedVersion,
        latestVersion: latestVersion,
      );

  bool get isForced => updateType == AppUpdateType.forced;
  bool get isOptional => updateType == AppUpdateType.optional;
  bool get hasUpdate => updateType != AppUpdateType.none;

  String get normalizedCurrentVersion =>
      normalizeVersion(currentVersion) ?? currentVersion.trim();

  String get normalizedLatestVersion =>
      normalizeVersion(latestVersion) ?? latestVersion.trim();

  /// Returns the appropriate message for the current update type, with a safe fallback.
  String get effectiveMessage {
    if (isForced) {
      return _cleanNullableString(forceUpdateMessage) ??
          'A critical update is required to keep using Meal Muse. Please update to the latest version to continue.';
    }
    return _cleanNullableString(optionalUpdateMessage) ??
        'A fresher version of Meal Muse is available with improvements and new touches for your kitchen.';
  }

  /// Splits multiline release notes from the backend into clean, displayable lines.
  List<String> get parsedReleaseNotes {
    final raw = _cleanNullableString(releaseNotes);
    if (raw == null) return const [];

    return raw
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .map((line) => line.replaceFirst(RegExp(r'^[-*•]+\s*'), '').trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  /// Normalizes SemVer strings such as `v1.0.2+3` -> `1.0.2` (matching backend logic).
  static String? normalizeVersion(String? raw) {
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
  static int compareVersions(String a, String b) {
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

  /// Computes update requirement using the same bracket rules as `AppConfig::computeUpdateStatus`:
  /// - `current < minSupported` -> [AppUpdateType.forced]
  /// - `minSupported <= current < latest` -> [AppUpdateType.optional]
  /// - `current >= latest` -> [AppUpdateType.none]
  static AppUpdateType resolveUpdateType({
    required String currentVersion,
    required String minSupportedVersion,
    required String latestVersion,
  }) {
    final current = normalizeVersion(currentVersion);
    final minSupported = normalizeVersion(minSupportedVersion);
    final latest = normalizeVersion(latestVersion);

    if (current == null) {
      return AppUpdateType.none;
    }
    if (minSupported != null && compareVersions(current, minSupported) < 0) {
      return AppUpdateType.forced;
    }
    if (latest != null && compareVersions(current, latest) < 0) {
      return AppUpdateType.optional;
    }
    return AppUpdateType.none;
  }

  static String? _cleanNullableString(Object? value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
