import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/shell.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/uv.dart';

enum _Mode { signIn, signUp, reset, newPassword }

/// The legacy sign-in card ("Welcome to UniVerse"), with email + password in
/// place of the Google button.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  _Mode mode = _Mode.signIn;
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool hide = true;
  String? info;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.svc.auth;
    setState(() {
      busy = true;
      info = null;
    });
    try {
      switch (mode) {
        case _Mode.signIn:
          await auth.signIn(email.text, password.text);
        case _Mode.signUp:
          final active = await auth.signUp(name.text, email.text, password.text);
          if (!active) {
            setState(() {
              mode = _Mode.signIn;
              info = 'Check your email to confirm your account, then sign in.';
            });
          }
        case _Mode.newPassword:
          await auth.setNewPassword(password.text);
          password.clear();
          toast('Password updated.');
        case _Mode.reset:
          await auth.resetPassword(email.text);
          setState(() {
            mode = _Mode.signIn;
            info = 'If an account exists for that email, a reset link is on its way.';
          });
      }
    } on UserError catch (e) {
      toast(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recovering = context.svc.auth.recovering;
    if (recovering && mode != _Mode.newPassword) {
      mode = _Mode.newPassword;
      info = null; // drop "a reset link is on its way"
    }
    if (!recovering && mode == _Mode.newPassword) mode = _Mode.signIn;
    final (title, lead, action) = switch (mode) {
      _Mode.signIn => ('Welcome to UniVerse', 'Sign in to access your student life and saved records.', 'Sign in'),
      _Mode.signUp => ('Create your account', 'Your timetable, notes and campus in one place.', 'Create account'),
      _Mode.reset => ('Reset password', 'Enter your email and we will send you a reset link.', 'Send reset link'),
      _Mode.newPassword => ('Set a new password', 'Choose a new password for your account.', 'Save password'),
    };
    return Scaffold(
      backgroundColor: UvColors.cream,
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(15, 70, 15, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: UvCard(
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              BrandMark(),
                              SizedBox(width: 10),
                              Text(
                                'UniVerse',
                                style: TextStyle(
                                  color: UvColors.indigo,
                                  fontSize: 22.7,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1.1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Text(title, textAlign: TextAlign.center, style: UvText.pageTitle),
                          const SizedBox(height: 14),
                          Text(lead, textAlign: TextAlign.center, style: UvText.p),
                          if (info != null) Notice(info!),
                          if (mode == _Mode.signUp) ...[
                            const FieldLabel('Your name'),
                            TextField(
                              controller: name,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.name],
                            ),
                          ],
                          if (mode != _Mode.newPassword) ...[
                            const FieldLabel('Email'),
                            TextField(
                              key: const Key('email'),
                              controller: email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              autocorrect: false,
                            ),
                          ],
                          if (mode != _Mode.reset) ...[
                            FieldLabel(mode == _Mode.newPassword ? 'New password' : 'Password'),
                            TextField(
                              key: const Key('password'),
                              controller: password,
                              obscureText: hide,
                              autofillHints: [
                                mode == _Mode.signUp || mode == _Mode.newPassword
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              onSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                suffixIcon: IconButton(
                                  tooltip: hide ? 'Show password' : 'Hide password',
                                  icon: Icon(
                                    hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    color: UvColors.muted,
                                  ),
                                  onPressed: () => setState(() => hide = !hide),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          UvButton(action, busy ? null : _submit, full: true),
                          const SizedBox(height: 10),
                          if (mode == _Mode.signIn) ...[
                            Center(child: UvButton.link('Forgot password?', () => setState(() => mode = _Mode.reset))),
                            Center(
                              child: UvButton.link(
                                'New to UniVerse? Create an account',
                                () => setState(() => mode = _Mode.signUp),
                              ),
                            ),
                          ] else if (mode == _Mode.newPassword)
                            Center(child: UvButton.link('Cancel and sign out', () => context.svc.auth.signOut()))
                          else
                            Center(child: UvButton.link('Back to sign in', () => setState(() => mode = _Mode.signIn))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const ToastLayer(),
        ],
      ),
    );
  }
}
