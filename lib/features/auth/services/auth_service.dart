import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _firebaseAuth =
      FirebaseAuth.instance; // Firebase Authentication instance

  User? get currentUser => _firebaseAuth
      .currentUser; // Returns the currently signed-in user, or null if no user is signed in

  Stream<User?> get authStateChanges => _firebaseAuth
      .authStateChanges(); // Listens for login and logout state changes

  // Registers a new user using email and password
  Future<UserCredential> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return await _firebaseAuth.createUserWithEmailAndPassword(
      email: email.trim(), // Removes unnecessary spaces from the email
      password: password, // Firebase securely handles password storage
    );
  }

  // Signs in an existing user using email and password
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return await _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim(), // Removes unnecessary spaces from the email
      password: password,
    );
  }

  // Signs out the currently authenticated user
  Future<void> signOut() async {
    await _firebaseAuth.signOut(); // Ends the user's Firebase session
  }
}
