import 'dart:convert';

AppUpdate appUpdateFromJson(String str) => AppUpdate.fromJson(json.decode(str));

String appUpdateToJson(AppUpdate data) => json.encode(data.toJson());

/// Streamlined 4-state response model for `GET /api/app-config` and
/// `HTTP 426` / `HTTP 503` payloads from `AppVersionMiddleware`.
///
/// Expected `status` values:
/// - `up_to_date`
/// - `optional_update`
/// - `force_update`
/// - `maintenance`
/// - `unknown` (fallback when version/platform is omitted)
class AppUpdate {
  static const String statusUpToDate = 'up_to_date';
  static const String statusOptionalUpdate = 'optional_update';
  static const String statusForceUpdate = 'force_update';
  static const String statusMaintenance = 'maintenance';
  static const String statusUnknown = 'unknown';

  final String status;
  final bool updateRequired;
  final String? minSupportedVersion;
  final String? latestVersion;
  final String? message;
  final String? releaseNotes;
  final String? storeUrl;

  const AppUpdate({
    required this.status,
    required this.updateRequired,
    this.minSupportedVersion,
    this.latestVersion,
    this.message,
    this.releaseNotes,
    this.storeUrl,
  });

  factory AppUpdate.fromJson(Map<String, dynamic> json) {
    final normalizedStatus =
        _cleanString(json['status'])?.toLowerCase() ?? statusUnknown;

    final bool requiredFlag = json['update_required'] is bool
        ? json['update_required'] as bool
        : normalizedStatus == statusForceUpdate;

    // Primary `message` key from streamlined API, with safe fallbacks if raw config is returned.
    final resolvedMessage =
        _cleanString(json['message']) ??
        (normalizedStatus == statusMaintenance
            ? _cleanString(json['maintenance_message'])
            : normalizedStatus == statusForceUpdate
            ? _cleanString(json['force_update_message'])
            : _cleanString(json['optional_update_message']));

    return AppUpdate(
      status: normalizedStatus,
      updateRequired: requiredFlag,
      minSupportedVersion: _cleanString(json['min_supported_version']),
      latestVersion: _cleanString(json['latest_version']),
      message: resolvedMessage,
      releaseNotes: _cleanString(json['release_notes']),
      storeUrl: _cleanString(json['store_url']),
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status,
    'update_required': updateRequired,
    if (minSupportedVersion != null)
      'min_supported_version': minSupportedVersion,
    if (latestVersion != null) 'latest_version': latestVersion,
    if (message != null) 'message': message,
    if (releaseNotes != null) 'release_notes': releaseNotes,
    if (storeUrl != null) 'store_url': storeUrl,
  };

  static String? _cleanString(Object? value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
