import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../domain/session.dart';

String authMessage(Object? error) {
  if (error is AccessIssue) return error.message;
  if (error is GoogleSignInException) {
    return error.code == GoogleSignInExceptionCode.canceled
        ? ''
        : 'Google sign-in was unavailable. Try again or use your email.';
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'network-request-failed' ||
      'unavailable' ||
      'deadline-exceeded' => 'Check your connection and try again.',
      'user-disabled' || 'permission-denied' =>
        'This account is unavailable. Contact your administrator.',
      'wrong-password' ||
      'invalid-credential' ||
      'user-not-found' => 'Check your email and password and try again.',
      'too-many-requests' => 'Too many attempts. Please try again later.',
      'invalid-email' => 'Enter a valid email address.',
      'account-exists-with-different-credential' =>
        'Use the same sign-in method you used before.',
      'not-found' =>
        'Account setup is unavailable. Contact your administrator.',
      _ => 'Could not complete that request. Please try again.',
    };
  }
  return 'Something went wrong. Please try again.';
}
