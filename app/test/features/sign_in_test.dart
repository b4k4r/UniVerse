import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:universe/app/services.dart';
import 'package:universe/data/auth/auth_service.dart';
import 'package:universe/core/theme/theme.dart';
import 'package:universe/features/auth/sign_in_screen.dart';

import '../helpers/harness.dart';

Future<Services> _pump(WidgetTester tester, {AuthService Function(GoTrueClient)? auth}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  final s = await testServices(auth: auth);
  await tester.pumpWidget(
    AppScope(
      services: s,
      child: MaterialApp(theme: buildTheme(), home: const SignInScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

void main() {
  testWidgets('sign-in, create-account and reset modes', (tester) async {
    await _pump(tester);
    expect(find.text('Welcome to UniVerse'), findsOneWidget);
    await tester.tap(find.text('New to UniVerse? Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Your name'), findsOneWidget);
    await tester.tap(find.text('Back to sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Send reset link'), findsOneWidget);
    expect(find.byKey(const Key('password')), findsNothing);
  });

  testWidgets('client-side validation runs before any network call', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byKey(const Key('email')), 'not-an-email');
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('reset-password link switches to "Set a new password"', (tester) async {
    final s = await _pump(tester, auth: _ResetOk.new);
    // Coming back from "Send reset link": its notice must not linger.
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('email')), 'a@b.co');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.textContaining('reset link is on its way'), findsOneWidget);
    s.auth.recovering = true;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    s.auth.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('Set a new password'), findsOneWidget);
    expect(find.textContaining('reset link is on its way'), findsNothing);
    expect(find.text('New password'), findsOneWidget);
    expect(find.byKey(const Key('email')), findsNothing);
    await tester.enterText(find.byKey(const Key('password')), 'short');
    await tester.tap(find.text('Save password'));
    await tester.pump();
    expect(find.text('Use a password of at least 8 characters.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}

/// Password-reset request that succeeds without a network.
class _ResetOk extends AuthService {
  _ResetOk(super.auth);
  @override
  Future<void> resetPassword(String email) async {}
}
