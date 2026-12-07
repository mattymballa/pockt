import 'package:flutter/material.dart';
import 'theme.dart';
import 'Welcome.dart';

void main() => runApp(const PocktApp());

class PocktApp extends StatelessWidget {
  const PocktApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'POCKT',
        theme: buildTheme(),
        // TODO(BACKEND): if a saved session/token exists, start at MainShell instead.
        home: const WelcomeScreen(),
      );
}
