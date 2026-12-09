import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'features/notifications/services/notification_service.dart';
import 'views/data.dart';
import 'views/main_shell.dart';
import 'views/welcome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  try {
    await NotificationService.instance.initialize();
  } catch (e) {
    debugPrint('Notification initialization failed: $e');
  }

  final user = FirebaseAuth.instance.currentUser;

  if (user != null) {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final map = doc.data();
      final resolvedName = (map?['name'] as String?)?.trim();
      final resolvedEmail =
          (map?['email'] as String?)?.trim() ?? user.email?.trim() ?? '';

      data.setUserProfile(
        userName: (resolvedName != null && resolvedName.isNotEmpty)
            ? resolvedName
            : (user.displayName?.trim().isNotEmpty == true
                  ? user.displayName!.trim()
                  : 'Student'),
        userEmail: resolvedEmail,
      );
    } catch (_) {
      data.setUserProfile(
        userName: user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : 'Student',
        userEmail: user.email?.trim() ?? '',
      );
    }
  } else {
    data.clearUserProfile();
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POCKT',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: FirebaseAuth.instance.currentUser != null
          ? const MainShell()
          : const WelcomeScreen(),
    );
  }
}
