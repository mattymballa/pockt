// 03 - Log In
import 'package:flutter/material.dart';
import 'theme.dart';
import 'widgets.dart';
import 'signup.dart';
import 'main_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController(), pass = TextEditingController();
  bool show = false, error = false, loading = false;

  Future<void> submit() async {
    if (email.text.trim().isEmpty || pass.text.isEmpty) {
      setState(() => error = true);
      return;
    }
    setState(() {
      error = false;
      loading = true;
    });
    // TODO(BACKEND): verify the credentials here, e.g.
    //   final ok = await auth.signIn(email.text, pass.text);
    //   if (!ok) { setState(() { loading = false; error = true; }); return; }
    //   then store the session/token and load the user's data.
    // For now ANY non-empty email + password logs in.
    await Future.delayed(const Duration(milliseconds: 600)); // fake network delay
    if (!mounted) return;
    goHome(context, const MainShell());
  }

  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leadingWidth: 56,
          leading: const Center(child: RoundBack()),
          title: Text('Welcome Back', style: ts(14, w: FontWeight.w600)),
          centerTitle: true,
          actions: const [SizedBox(width: 56)],
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          FadeSlide(
            child: Column(children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: C.deepPurple,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [BoxShadow(color: C.deepPurple.withOpacity(.25), blurRadius: 18, offset: const Offset(0, 8))],
                ),
                child: Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: C.brightLavender, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.account_balance_wallet, color: C.deepPurple, size: 26),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Good to see you again! 👋', textAlign: TextAlign.center, style: ts(28, w: FontWeight.w700)),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(style: ts(14, c: C.bodyText), children: [
                  const TextSpan(text: 'Log in to check your daily allowance, '),
                  TextSpan(text: 'baon', style: ts(14, w: FontWeight.w600, c: C.royalPurple)),
                  const TextSpan(text: ' savings, and campus budget.'),
                ]),
                textAlign: TextAlign.center,
              ),
            ]),
          ),
          const SizedBox(height: 24),
          FadeSlide(
            delayMs: 120,
            child: Box(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Field('Email', email,
                    icon: Icons.school, hint: 'your.name@gmail.com', type: TextInputType.emailAddress),
                const SizedBox(height: 16),
                Field('Password', pass,
                    icon: Icons.lock,
                    hint: 'Enter your secret PIN or password',
                    obscure: !show,
                    suffix: IconButton(
                        icon: Icon(show ? Icons.visibility_off : Icons.visibility, color: C.deepPurple),
                        onPressed: () => setState(() => show = !show))),
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  child: error
                      ? Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(children: [
                            const Icon(Icons.error, size: 16, color: C.error),
                            const SizedBox(width: 6),
                            Expanded(child: Text('Incorrect email or password. Please try again.', style: ts(12, c: C.error))),
                          ]),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                const SizedBox(height: 20),
                PButton(loading ? 'Logging in...' : 'Log In', loading ? Icons.sync : Icons.arrow_forward, () {
                  if (!loading) submit();
                }),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text("Don't have an account yet? ", style: ts(14)),
            GestureDetector(
              onTap: () => Navigator.pushReplacement(context, slideRoute(const SignUpScreen())),
              child: Text('Sign Up', style: ts(14, w: FontWeight.w700, c: C.royalPurple)),
            ),
          ]),
        ]),
      );
}
