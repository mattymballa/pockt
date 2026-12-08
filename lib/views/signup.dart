
// 02 - Sign Up
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Field;
import 'package:firebase_auth/firebase_auth.dart';
import 'theme.dart';
import 'widgets.dart';
import 'login.dart';
import 'main_shell.dart';

import '../features/auth/services/auth_service.dart';
import '../features/auth/services/auth_error_handler.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final AuthService _authService = AuthService();

  final name = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();
  final confirm = TextEditingController();

  bool showP = false, showC = false, submitted = false, loading = false;
  bool emailTaken = false;

  bool get okLen => pass.text.length >= 8;
  bool get okNum => RegExp(r'\d').hasMatch(pass.text);
  bool get okSpec => RegExp(r'[^A-Za-z0-9]').hasMatch(pass.text);
  bool get okEmail =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.text.trim());

  Future<void> submit() async {
    setState(() {
      submitted = true;
      emailTaken = false;
    });

    final valid = name.text.trim().isNotEmpty &&
        okEmail &&
        okLen &&
        okNum &&
        okSpec &&
        pass.text == confirm.text;

    if (!valid) return;

    setState(() => loading = true);

    try {
      // 1. Create the Firebase Authentication account.
      final credential =
          await _authService.registerWithEmailAndPassword(
        email: email.text.trim(),
        password: pass.text,
      );

      final user = credential.user;

      if (user == null) {
        throw Exception('Account creation failed.');
      }

      // 2. Create the user's Firestore profile.
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'name': name.text.trim(),
          'email': email.text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (error) {
        // Attempt to clean up the Auth account if profile creation fails.
        try {
          await user.delete();
        } catch (_) {
          await _authService.signOut();
        }

        rethrow;
      }

      // 3. Proceed to the dashboard after successful registration.
      if (!mounted) return;

      goHome(context, const MainShell());

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      if (e.code == 'email-already-in-use') {
        setState(() => emailTaken = true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AuthErrorHandler.getMessage(e)),
          ),
        );
      }
    } on FirebaseException {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to create your profile. Please try again.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Something went wrong. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [name, email, pass, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget rule(bool ok, String t) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              ok ? Icons.check_circle : Icons.radio_button_unchecked,
              key: ValueKey(ok),
              size: 16,
              color: ok ? C.paidIcon : C.mutedPurple,
            ),
          ),
          const SizedBox(width: 8),
          Text(t, style: ts(12, c: ok ? C.paidText : C.bodyText)),
        ]),
      );

  Widget eye(bool shown, VoidCallback f) => IconButton(
        icon: Icon(
          shown ? Icons.visibility_off : Icons.visibility,
          color: C.bodyText,
        ),
        onPressed: f,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leadingWidth: 56,
          leading: const Center(child: RoundBack()),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            FadeSlide(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: C.deepPurple,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet,
                          color: C.brightLavender,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'STUDENT BAON & BUDGETING',
                              style: ts(
                                11,
                                w: FontWeight.w700,
                                c: C.royalPurple,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Start your student money journey 🎓',
                              style: ts(22, w: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Set up your POCKT account in 30 seconds. Track your allowance, expenses, and savings goals effortlessly.',
                    style: ts(14, c: C.bodyText),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FadeSlide(
              delayMs: 120,
              child: Box(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Field(
                      'Full Name',
                      name,
                      icon: Icons.badge,
                      hint: 'Chloe Bernardo',
                      onChanged: (_) => setState(() {}),
                      suffix: name.text.trim().isNotEmpty
                          ? const Icon(
                              Icons.check_circle,
                              color: C.royalPurple,
                              size: 20,
                            )
                          : null,
                      error: submitted && name.text.trim().isEmpty
                          ? 'This field is required'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Field(
                      'Email',
                      email,
                      icon: Icons.school,
                      hint: 'student@university.edu.ph',
                      type: TextInputType.emailAddress,
                      onChanged: (_) => setState(() => emailTaken = false),
                      suffix: okEmail
                          ? const Icon(
                              Icons.verified,
                              color: C.royalPurple,
                            )
                          : null,
                      error: submitted && !okEmail
                          ? 'Please enter a valid email address'
                          : null,
                    ),
                    if (emailTaken)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: C.errorBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info,
                              size: 16,
                              color: C.error,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Email already registered.',
                                style: ts(12, c: C.error),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.pushReplacement(
                                context,
                                slideRoute(const LoginScreen()),
                              ),
                              child: Text(
                                'Log in instead',
                                style: ts(
                                  12,
                                  w: FontWeight.w700,
                                  c: C.royalPurple,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    Field(
                      'Create Password',
                      pass,
                      icon: Icons.lock,
                      hint: 'Create strong password',
                      obscure: !showP,
                      onChanged: (_) => setState(() {}),
                      suffix: eye(
                        showP,
                        () => setState(() => showP = !showP),
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: C.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: C.lightLavender),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PASSWORD REQUIREMENTS:',
                            style: ts(
                              11,
                              w: FontWeight.w600,
                              c: C.bodyText,
                            ),
                          ),
                          rule(okLen, 'At least 8 characters'),
                          rule(okNum, 'At least 1 number'),
                          rule(okSpec, 'At least 1 special character'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Field(
                      'Confirm Password',
                      confirm,
                      icon: Icons.lock_reset,
                      hint: 'Re-enter your password',
                      obscure: !showC,
                      error: submitted && confirm.text != pass.text
                          ? 'Passwords do not match'
                          : null,
                      suffix: eye(
                        showC,
                        () => setState(() => showC = !showC),
                      ),
                    ),
                    const SizedBox(height: 20),
                    PButton(
                      loading ? 'Creating...' : 'Create Account',
                      loading ? Icons.sync : Icons.arrow_forward,
                      () {
                        if (!loading) submit();
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Already have an account? ',
                  style: ts(14, c: C.bodyText),
                ),
                GestureDetector(
                  onTap: () => Navigator.pushReplacement(
                    context,
                    slideRoute(const LoginScreen()),
                  ),
                  child: Text(
                    'Log In',
                    style: ts(
                      14,
                      w: FontWeight.w700,
                      c: C.royalPurple,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}
