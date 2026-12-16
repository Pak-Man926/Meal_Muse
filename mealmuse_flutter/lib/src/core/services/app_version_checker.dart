import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';
import 'package:meal_muse/src/core/constants/constants.dart';

final logger = Logger();
final box = GetStorage();

void checkAppVersion() {
  final currentVersion = packageInfo.version;
  //box.write("app_version", currentVersion);
  final storedVersion = box.read("app_version") ?? "";

  if (currentVersion != storedVersion) {
    logger.i(
      "App version changed from $storedVersion to $currentVersion. Performing necessary actions.",
    );
    box.write("app_version", currentVersion);
  } else {
    logger.i("App version remains the same: $currentVersion");
  }
}
