enum Role { student, admin }

class Session {
  const Session({
    required this.uid,
    required this.email,
    required this.role,
    required this.verified,
  });
  final String uid;
  final String email;
  final Role role;
  final bool verified;
}

class AccessIssue implements Exception {
  const AccessIssue(this.message);
  final String message;
}

abstract interface class AuthRepository {
  Stream<String?> get identities;
  Stream<Session> watchSession(String uid);
  Future<void> signIn(String email, String password);
  Future<void> google();
  Future<void> resetPassword(String email);
  Future<void> sendVerification();
  Future<void> refresh();
  Future<void> signOut();
}
