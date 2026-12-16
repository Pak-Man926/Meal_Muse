import 'dart:io' show Platform;
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart';

final logger = Logger();
final box = GetStorage();

void checkNativePlatform() {
  if (Platform.isAndroid) {
    logger.i('Running on Android');
    box.write("platform", "android");
  } else if (Platform.isIOS) {
    logger.i('Running on iOS');
    box.write("platform", "ios");
  } else if (Platform.isLinux) {
    logger.i('Running on Linux');
    box.write("platform", "linux");
  }
  // Also available: isMacOS, isWindows, isFuchsia
}
