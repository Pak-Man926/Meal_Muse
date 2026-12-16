import 'package:dio/dio.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';
import 'package:meal_muse/src/core/constants/constants.dart';
import 'package:meal_muse/src/features/app_update/domain/app_update_model.dart';

final dio = Dio();
final logger = Logger();
final box = GetStorage();

class AppUpdateRepository {
  Future<AppUpdate> getAppConfig() async {
    var devicePlatform = box.read("platform");
    var appVersion = box.read("app_version");
    try {
      final response = await dio.get(
        "$apiBaseUrl/app-config",
        queryParameters: {
          if (devicePlatform != null) "platform": devicePlatform,
          if (appVersion != null) "version": appVersion,
        },
        options: Options(
          headers: {
            if (devicePlatform != null) "X-Platform": devicePlatform,
            if (appVersion != null) "X-App-Version": appVersion,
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
