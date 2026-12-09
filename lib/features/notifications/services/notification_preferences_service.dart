import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationPreferencesService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  NotificationPreferencesService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  static const Map<String, bool> defaults = {
    'overspendingWarnings': true,
    'savingsGoalAlerts': true,
    'utangReminders': true,
    'subscriptionReminders': true,
  };

  DocumentReference<Map<String, dynamic>> get _preferencesRef {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError(
        'You must be logged in to access notification settings.',
      );
    }

    return _db
        .collection('users')
        .doc(user.uid)
        .collection('notifications')
        .doc('preferences');
  }

  Future<Map<String, bool>> getPreferences() async {
    final snapshot = await _preferencesRef.get();
    final saved = snapshot.data() ?? {};

    return {
      for (final entry in defaults.entries)
        entry.key: saved[entry.key] is bool
            ? saved[entry.key] as bool
            : entry.value,
    };
  }

  Future<void> savePreference(String key, bool value) async {
    if (!defaults.containsKey(key)) {
      throw ArgumentError('Unknown notification preference: $key');
    }

    await _preferencesRef.set({
      key: value,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
