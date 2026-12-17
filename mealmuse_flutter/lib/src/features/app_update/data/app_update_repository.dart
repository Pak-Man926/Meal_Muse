import 'package:dio/dio.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';
import 'package:meal_muse/src/core/constants/constants.dart';
import 'package:meal_muse/src/core/network/dio_client.dart';
import 'package:meal_muse/src/features/app_update/domain/app_update_model.dart';

final logger = Logger();
final box = GetStorage();

class AppUpdateRepository {
  final Dio _dio;

  AppUpdateRepository({Dio? dio}) : _dio = dio ?? apiDio;

  Future<AppUpdate> getAppConfig() async {
    final devicePlatform = box.read("platform");
    final appVersion = box.read("app_version");
    try {
      final response = await _dio.get(
        "$apiBaseUrl/app-config",
        queryParameters: {
          "platform": ?devicePlatform,
          "version": ?appVersion,
        },
        options: Options(
          headers: {
            "X-Platform": ?devicePlatform,
            "X-App-Version": ?appVersion,
          },
        ),
      );
      if (response.statusCode == 200) {
        logger.i(
          "App config fetched successfully with the data: ${response.data}",
        );
        return AppUpdate.fromJson(response.data);
      } else {
        logger.e(
          "Failed to fetch app config. Status code: ${response.statusCode}",
        );
        throw Exception(
          "Failed to fetch app config. Status code: ${response.statusCode}",
        );
      }
    } catch (e, stackTrace) {
      logger.e("Error fetching app config", error: e, stackTrace: stackTrace);
      rethrow;
    }
  }
}
