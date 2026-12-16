import 'dart:convert';

AppUpdate appUpdateFromJson(String str) => AppUpdate.fromJson(json.decode(str));

String appUpdateToJson(AppUpdate data) => json.encode(data.toJson());

class AppUpdate {
  String platform;
  String minSupportedVersion;
  String latestVersion;
  String forceUpdateMessage;
  String optionalUpdateMessage;
  String releaseNotes;
  String storeUrl;
  bool maintenanceMode;
  dynamic maintenanceMessage;
  String updateStatus;
  bool forceUpdate;
  bool optionalUpdate;
  String updatedAt;
  DateTime serverTime;

  AppUpdate({
    required this.platform,
    required this.minSupportedVersion,
    required this.latestVersion,
    required this.forceUpdateMessage,
    required this.optionalUpdateMessage,
    required this.releaseNotes,
    required this.storeUrl,
    required this.maintenanceMode,
    required this.maintenanceMessage,
    required this.updateStatus,
    required this.forceUpdate,
    required this.optionalUpdate,
    required this.updatedAt,
    required this.serverTime,
  });

  factory AppUpdate.fromJson(Map<String, dynamic> json) => AppUpdate(
    platform: (json["platform"] ?? "").toString(),
    minSupportedVersion: (json["min_supported_version"] ?? "").toString(),
    latestVersion: (json["latest_version"] ?? "").toString(),
    forceUpdateMessage: (json["force_update_message"] ?? "").toString(),
    optionalUpdateMessage: (json["optional_update_message"] ?? "").toString(),
    releaseNotes: (json["release_notes"] ?? "").toString(),
    storeUrl: (json["store_url"] ?? "").toString(),
    maintenanceMode: json["maintenance_mode"] == true,
    maintenanceMessage: json["maintenance_message"],
    updateStatus: (json["update_status"] ?? "unknown").toString(),
    forceUpdate: json["force_update"] == true,
    optionalUpdate: json["optional_update"] == true,
    updatedAt: (json["updated_at"] ?? "").toString(),
    serverTime:
        DateTime.tryParse((json["server_time"] ?? "").toString()) ??
        DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    "platform": platform,
    "min_supported_version": minSupportedVersion,
    "latest_version": latestVersion,
    "force_update_message": forceUpdateMessage,
    "optional_update_message": optionalUpdateMessage,
    "release_notes": releaseNotes,
    "store_url": storeUrl,
    "maintenance_mode": maintenanceMode,
    "maintenance_message": maintenanceMessage,
    "update_status": updateStatus,
    "force_update": forceUpdate,
    "optional_update": optionalUpdate,
    "updated_at": updatedAt,
    "server_time": serverTime.toIso8601String(),
  };
}
