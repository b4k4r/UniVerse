import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/theme.dart';
import '../core/theme/tokens.dart';
import '../features/auth/sign_in_screen.dart';
import 'nav.dart';
import 'services.dart';
import 'shell.dart';

class UniVerseApp extends StatelessWidget {
  const UniVerseApp({super.key, required this.services});
  final Services services;

  @override
  Widget build(BuildContext context) {
    services.reminders.onOpen = () => services.nav.go(P.notices);
    return AppScope(
      services: services,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: UvColors.cream,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: UvColors.paper,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: MaterialApp(
          title: 'UniVerse — Student life',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: ListenableBuilder(
            listenable: services.auth,
            builder: (context, _) =>
                services.auth.signedIn && !services.auth.recovering ? const Shell() : const SignInScreen(),
          ),
        ),
      ),
    );
  }
}
