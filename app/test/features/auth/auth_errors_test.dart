import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:strong_box/core/errors/app_exception.dart';
import 'package:strong_box/features/auth/providers/auth_provider.dart';

void main() {
  test('a rejected password gets an actionable message, not Firebase text',
      () {
    final error =
        friendlyAuthError(FirebaseAuthException(code: 'invalid-credential'));
    expect(error.message, isNot(contains('firebase_auth')));
    expect(error.message, contains('Forgot password?'));
    expect(error.message, contains('Continue with Google'));
  });

  test('unknown codes still name the code for support', () {
    final error = friendlyAuthError(FirebaseAuthException(code: 'odd-thing'));
    expect(error.message, contains('odd-thing'));
  });

  group('Android Google sign-in errors', () {
    AppException google(GoogleSignInExceptionCode code, [String? text]) =>
        friendlyGoogleSignInError(
            GoogleSignInException(code: code, description: text));

    test('closing the picker reads like closing the web popup', () {
      final android = google(GoogleSignInExceptionCode.canceled);
      final web = friendlyAuthError(
          FirebaseAuthException(code: 'popup-closed-by-user'));
      expect(android.message, web.message);
    });

    test('no Google account on the phone says how to fix it', () {
      final error = google(GoogleSignInExceptionCode.unknownError,
          'No credential available: no accounts');
      expect(error.message, contains('No Google account'));
    });

    test('misconfiguration points to email sign-in, not raw SDK text', () {
      final error = google(GoogleSignInExceptionCode.clientConfigurationError,
          'CredentialManager requires a serverClientId.');
      expect(error.message, isNot(contains('serverClientId')));
      expect(error.message, contains('email and password'));
      expect(error.code, 'google-clientConfigurationError');
    });
  });
}
