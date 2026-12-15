import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/backend.dart';
import '../domain/session.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this.auth, this.db, this.functions, this._detach);
  final Future<void> Function(String uid) _detach;
  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final FirebaseFunctions functions;
  final _google = GoogleSignIn.instance;
  late final Future<void> _ready = _google.initialize();

  @override
  Stream<String?> get identities =>
      auth.authStateChanges().map((u) => u?.uid).distinct();

  User _current([String? uid]) {
    final user = auth.currentUser;
    if (user == null || (uid != null && user.uid != uid)) {
      throw const AccessIssue('Please sign in again.');
    }
    return user;
  }

  Future<Role?> _role(String uid, {bool refresh = false}) async {
    final token = await _current(uid).getIdTokenResult(refresh);
    return switch (token.claims?['role']) {
      'admin' => Role.admin,
      'student' => Role.student,
      null => useCloudFunctions ? null : Role.student,
      _ => throw const AccessIssue('The account role needs review.'),
    };
  }

  Future<void> _createStudent(
    String uid,
    DocumentReference<Map<String, dynamic>> profile,
  ) async {
    final user = _current(uid);
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw const AccessIssue(
        'Sign in with an account that has an email address.',
      );
    }
    // A concurrent sign-in or admin update wins. Never overwrite a profile.
    await db.runTransaction<void>((transaction) async {
      final existing = await transaction.get(profile);
      if (existing.exists) return;
      _current(uid);
      final name = user.displayName ?? '';
      transaction.set(profile, {
        'email': email,
        'displayName': name.length <= 128 ? name : '',
        'role': 'student',
        'disabled': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Stream<Session> watchSession(String uid) async* {
    final profile = db.collection('users').doc(uid);
    Role? role;
    try {
      role = await _role(uid);
    } on FirebaseAuthException catch (e) {
      // A previously provisioned student may open cached data without a fresh token.
      // All queued writes still go through server rules when the device reconnects.
      if (e.code != 'network-request-failed') rethrow;
      final cache = await profile.get(const GetOptions(source: Source.cache));
      if (cache.data()?['role'] != 'student' ||
          cache.data()?['disabled'] != false) {
        rethrow;
      }
      role = Role.student;
    }
    if (useCloudFunctions && role == null) {
      await functions.httpsCallable('ensureProfile').call();
      role = await _role(uid, refresh: true);
    }
    var repaired = false;
    await for (final snapshot in profile.snapshots(
      includeMetadataChanges: true,
    )) {
      var data = snapshot.data();
      if ((repaired && data == null) ||
          (snapshot.metadata.isFromCache &&
              (data == null ||
                  data['role'] != role?.name ||
                  data['disabled'] != false))) {
        // Never wait indefinitely on an empty or outdated local profile.
        final fresh = await profile
            .get(const GetOptions(source: Source.server))
            .timeout(
              const Duration(seconds: 15),
              onTimeout: () {
                throw const AccessIssue(
                  'Connect to the internet to finish checking your access.',
                );
              },
            );
        data = fresh.data();
      }
      if (data == null) {
        if (repaired) {
          throw const AccessIssue('Account setup could not finish.');
        }
        repaired = true;
        if (useCloudFunctions) {
          await functions.httpsCallable('ensureProfile').call();
          role = await _role(uid, refresh: true);
        } else if (role == Role.student) {
          await _createStudent(uid, profile);
        } else {
          throw const AccessIssue(
            'Ask an administrator to restore your admin profile.',
          );
        }
        data = (await profile.get(
          const GetOptions(source: Source.server),
        )).data();
        if (data == null) {
          throw const AccessIssue('Account setup could not finish.');
        }
      }
      if (data['disabled'] != false) {
        throw const AccessIssue(
          'This account is disabled. Contact your administrator.',
        );
      }
      if (role == null || data['role'] != role.name) {
        role = await _role(uid, refresh: true);
        if (role == null || role.name != data['role']) {
          throw const AccessIssue('Your account access changed. Try again.');
        }
      }
      final user = _current(uid);
      yield Session(
        uid: uid,
        email: user.email ?? data['email'] as String,
        role: role,
        verified: user.emailVerified,
      );
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<void> google() async {
    await _ready;
    final account = await _google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) {
      throw const AccessIssue('Google could not verify this sign-in.');
    }
    await auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
  }

  @override
  Future<void> resetPassword(String email) =>
      auth.sendPasswordResetEmail(email: email.trim());

  @override
  Future<void> sendVerification() => _current().sendEmailVerification();

  @override
  Future<void> refresh() async {
    final uid = _current().uid;
    await _current(uid).reload();
    await _current(uid).getIdTokenResult(true);
  }

  @override
  Future<void> signOut() async {
    final usedGoogle =
        auth.currentUser?.providerData.any(
          (p) => p.providerId == 'google.com',
        ) ??
        false;
    final uid = auth.currentUser?.uid;
    if (useCloudFunctions && uid != null) {
      await _detach(uid);
    }
    await auth.signOut();
    if (usedGoogle) {
      try {
        await _ready;
        await _google.signOut();
      } on Exception {
        // Firebase is already signed out. Credential Manager may be offline.
      }
    }
  }
}
