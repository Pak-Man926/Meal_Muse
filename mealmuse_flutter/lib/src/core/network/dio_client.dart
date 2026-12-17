import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';
import 'package:meal_muse/src/core/constants/constants.dart';
import 'package:meal_muse/src/features/app_update/domain/app_update_model.dart';

final _logger = Logger();

/// Centralized Dio client for all Meal Muse API calls.
///
/// Automatically:
/// 1. Attaches `X-Platform` and `X-App-Version` headers to every outgoing request
///    (so `AppVersionMiddleware` & `AuthMiddleware` track user platform/version
///    and enforce version rules accurately across all endpoints).
/// 2. Intercepts `HTTP 426 Upgrade Required` and `HTTP 503 Service Under Maintenance`
///    responses and broadcasts the parsed [AppUpdate] payload on
///    [blockingStatusStream] so the UI can react immediately mid-session.
class ApiClient {
  static final StreamController<AppUpdate> _blockingStatusController =
      StreamController<AppUpdate>.broadcast();

  /// Broadcast stream emitting blocking [AppUpdate] payloads (`force_update` on
  /// HTTP 426 or `maintenance` on HTTP 503) received from any API call.
  static Stream<AppUpdate> get blockingStatusStream =>
      _blockingStatusController.stream;

  /// Creates a configured [Dio] instance. Optional reader overrides allow
  /// isolated unit testing without initializing `GetStorage` or `PackageInfo`.
  static Dio createDio({
    String? Function()? platformReader,
    String? Function()? versionReader,
    void Function(AppUpdate config)? onBlockingStatus,
  }) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final platform = (platformReader ?? _readPlatform)();
          final version = (versionReader ?? _readAppVersion)();

          if (platform != null &&
              platform.isNotEmpty &&
              !options.headers.containsKey('X-Platform')) {
            options.headers['X-Platform'] = platform;
          }
          if (version != null &&
              version.isNotEmpty &&
              !options.headers.containsKey('X-App-Version')) {
            options.headers['X-App-Version'] = version;
          }

          handler.next(options);
        },
        onError: (err, handler) {
          final statusCode = err.response?.statusCode;
          if (statusCode == 426 || statusCode == 503) {
            final config = _parseBlockingResponse(
              statusCode: statusCode!,
              data: err.response?.data,
            );
            _logger.w(
              'ApiClient: Received HTTP $statusCode (${config.status}) on ${err.requestOptions.path}',
            );
            if (onBlockingStatus != null) {
              onBlockingStatus(config);
            } else {
              _blockingStatusController.add(config);
            }
          }
          handler.next(err);
        },
      ),
    );

    return dio;
  }

  /// Emits a blocking status manually (useful for testing).
  static void emitBlockingStatus(AppUpdate config) {
    _blockingStatusController.add(config);
  }

  static AppUpdate _parseBlockingResponse({
    required int statusCode,
    required Object? data,
  }) {
    final fallbackStatus = statusCode == 426
        ? AppUpdate.statusForceUpdate
        : AppUpdate.statusMaintenance;

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      map['status'] ??= fallbackStatus;
      map['update_required'] ??= statusCode == 426;
      return AppUpdate.fromJson(map);
    }

    return AppUpdate(
      status: fallbackStatus,
      updateRequired: statusCode == 426,
    );
  }

  static String? _readPlatform() {
    try {
      final raw = GetStorage().read('platform');
      if (raw != null) {
        final trimmed = raw.toString().trim();
        if (trimmed.isNotEmpty) return trimmed;
      }
    } catch (_) {
      // GetStorage may not be initialized in tests.
    }
    return null;
  }

  static String? _readAppVersion() {
    try {
      final raw = GetStorage().read('app_version');
      if (raw != null) {
        final trimmed = raw.toString().trim();
        if (trimmed.isNotEmpty) return trimmed;
      }
    } catch (_) {
      // GetStorage may not be initialized in tests.
    }

    try {
      final trimmed = packageInfo.version.trim();
      if (trimmed.isNotEmpty) return trimmed;
    } catch (_) {
      // packageInfo may not be initialized in tests.
    }
    return null;
  }
}

/// Shared Dio instance used across all Meal Muse repositories.
final Dio apiDio = ApiClient.createDio();
