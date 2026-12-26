import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/services.dart';
import 'core/config/env.dart';
import 'core/theme/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Inter'], await rootBundle.loadString('assets/fonts/Inter-LICENSE.txt'));
  });
  if (!Env.configured) {
    runApp(const _MissingConfig());
    return;
  }
  final services = await Services.create();
  runApp(UniVerseApp(services: services));
}

/// Shown when the app was built without `env/<name>.json` (developer error).
class _MissingConfig extends StatelessWidget {
  const _MissingConfig();
  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('UniVerse was built without configuration.\n'
                  'Run with --dart-define-from-file=env/dev.json (see docs/SETUP.md).'),
            ),
          ),
        ),
      );
}
