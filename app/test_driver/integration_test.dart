// Host side of `flutter drive`: saves screenshots taken by integration tests
// to $SHOTS_DIR (default build/parity/app).
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() => integrationDriver(
      onScreenshot: (name, bytes, [args]) async {
        final dir = Platform.environment['SHOTS_DIR'] ?? 'build/parity/app';
        final f = File('$dir/$name.png');
        await f.create(recursive: true);
        await f.writeAsBytes(bytes);
        return true;
      },
    );
