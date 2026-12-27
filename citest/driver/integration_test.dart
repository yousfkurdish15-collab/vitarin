import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';
Future<void> main() => integrationDriver(onScreenshot: (n, b, [a]) async {
      File('shots/$n.png')..createSync(recursive: true)..writeAsBytesSync(b);
      return true;
    });
