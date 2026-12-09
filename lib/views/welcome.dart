// 01 - Welcome Onboarding
import 'package:flutter/material.dart';
import '../views/theme.dart';
import '../views/widgets.dart';
import '../views/signup.dart';
import '../views/login.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  // Gentle floating animation on the logo.
  late final AnimationController float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);
  bool tapped = false;

  @override
  void dispose() {
    float.dispose();
    super.dispose();
  }

  Widget glow(double size, Color c) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)]),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        // Soft ambient glow background
        Positioned(
          top: -40,
          left: 0,
          right: 0,
          child: Center(child: glow(300, C.lightLavender)),
        ),
        Positioned(
          bottom: 60,
          right: -50,
          child: glow(220, C.brightLavender.withValues(alpha: .4)),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: float,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(0, -8 * float.value),
                          child: child,
                        ),
                        child: GestureDetector(
                          // Playful tap feedback on the logo
                          onTap: () {
                            setState(() => tapped = true);
                            Future.delayed(
                              const Duration(milliseconds: 250),
                              () {
                                if (mounted) setState(() => tapped = false);
                              },
                            );
                          },
                          child: AnimatedScale(
                            scale: tapped ? 1.08 : 1,
                            duration: const Duration(milliseconds: 200),
                            child: AnimatedRotation(
                              turns: tapped ? .01 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [C.royalPurple, C.deepPurple],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(32),
                                  boxShadow: [
                                    BoxShadow(
                                      color: C.royalPurple.withValues(
                                        alpha: .3,
                                      ),
                                      blurRadius: 22,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet,
                                  color: Colors.white,
                                  size: 44,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FadeSlide(
                        delayMs: 150,
                        child: Text('POCKT', style: ts(36, w: FontWeight.w800)),
                      ),
                      const SizedBox(height: 8),
                      FadeSlide(
                        delayMs: 250,
                        child: Text(
                          'Your money, in control.',
                          style: ts(19, w: FontWeight.w700, c: C.deepPurple),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FadeSlide(
                        delayMs: 350,
                        child: Text(
                          'Take control of your allowance, track your expenses, and reach your savings goals.',
                          textAlign: TextAlign.center,
                          style: ts(14, c: C.bodyText),
                        ),
                      ),
                    ],
                  ),
                ),
                FadeSlide(
                  delayMs: 450,
                  child: PButton(
                    'Sign Up',
                    Icons.mail,
                    () => go(context, const SignUpScreen()),
                  ),
                ),
                const SizedBox(height: 12),
                FadeSlide(
                  delayMs: 550,
                  child: PButton(
                    'Log In to Existing Account',
                    Icons.login,
                    () => go(context, const LoginScreen()),
                    soft: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
