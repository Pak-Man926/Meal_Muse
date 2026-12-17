import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';
import 'package:meal_muse/src/core/constants/constants.dart';
import 'package:meal_muse/src/core/network/dio_client.dart';
import 'package:meal_muse/src/core/services/device_id_checker.dart';
import 'package:meal_muse/src/features/auth/domain/register_user_model.dart';

final logger = Logger();
final box = GetStorage();

class RegisterUserRepository {
  final AuthService _authService;

  RegisterUserRepository({AuthService? authService})
    : _authService = authService ?? AuthService();

  Future<RegisterUser> registerUser() async {
    try {
      final response = await apiDio.post(
        "$apiBaseUrl/users/register",
        data: {
          "device_uuid": await _authService.getDeviceUuid(),
          "platform": box.read("platform"),
          "app_version": box.read("app_version"),
        },
      );

      if (response.statusCode == 200) {
        final registeredUser = RegisterUser.fromJson(response.data);
        logger.i(
          "${registeredUser.message ?? 'User Registered Successfully.'} \n ${response.data}",
        );
        return registeredUser;
      } else {
        logger.e(
          "Failed to register user. Status code: ${response.statusCode}",
        );
        throw Exception("Failed to register user");
      }
    } catch (e, stackTrace) {
      logger.e(
        "Error occurred while registering user. Error:$e  StackTrace: $stackTrace",
      );
      throw Exception("Error occurred while registering user");
    }
  }
}
