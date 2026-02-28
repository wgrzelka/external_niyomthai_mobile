import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/services.dart';

import 'google_auth_service.dart';

class GoogleAuthServiceMobile implements GoogleAuthService {
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);

  @override
  Future<String> signInAndGetIdToken() async {
    GoogleSignInAccount? account;
    try {
      account = await _googleSignIn.signIn();
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('sign_in_canceled') || code.contains('canceled')) {
        throw GoogleAuthException(
          GoogleAuthError.cancelled,
          'Google sign-in cancelled by user',
          code: 'cancelled',
        );
      }
      if (code.contains('sign_in_required') ||
          code.contains('user_recoverable_auth') ||
          code.contains('no_account')) {
        throw GoogleAuthException(
          GoogleAuthError.notSignedIn,
          'No Google account configured on device',
          code: 'no_account',
        );
      }
      if (code.contains('network')) {
        throw GoogleAuthException(
          GoogleAuthError.unavailable,
          'Network error during Google sign-in',
          code: 'network',
        );
      }
      throw GoogleAuthException(
        GoogleAuthError.unavailable,
        'Google sign-in failed: ${e.code}',
        code: e.code,
      );
    } catch (_) {
      throw GoogleAuthException(
        GoogleAuthError.unavailable,
        'Google sign-in failed',
        code: 'unknown',
      );
    }

    if (account == null) {
      throw GoogleAuthException(
        GoogleAuthError.notSignedIn,
        'No Google account selected',
        code: 'no_account',
      );
    }

    final auth = await account.authentication;
    final idToken = auth.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw GoogleAuthException(
        GoogleAuthError.unavailable,
        'Google idToken is empty',
        code: 'empty_token',
      );
    }

    return idToken;
  }

  @override
  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }
}

GoogleAuthService createGoogleAuthService() => GoogleAuthServiceMobile();
