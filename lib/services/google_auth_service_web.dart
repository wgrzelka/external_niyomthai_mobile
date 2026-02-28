import 'dart:async';
import 'dart:js_util' as jsu;

import 'google_auth_service.dart';

class GoogleAuthServiceWeb implements GoogleAuthService {
  Completer<String>? _completer;

  @override
  Future<String> signInAndGetIdToken() async {
    final clientId = const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
    if (clientId.isEmpty) {
      throw GoogleAuthException(
        GoogleAuthError.config,
        'GOOGLE_WEB_CLIENT_ID is missing',
      );
    }

    final google = jsu.getProperty(jsu.globalThis, 'google');
    if (google == null) {
      throw GoogleAuthException(
        GoogleAuthError.unavailable,
        'Google GSI not loaded: window.google is null',
      );
    }

    final accounts = jsu.getProperty(google, 'accounts');
    final id = jsu.getProperty(accounts, 'id');
    if (id == null) {
      throw GoogleAuthException(
        GoogleAuthError.unavailable,
        'Google GSI not loaded: google.accounts.id is null',
      );
    }

    _completer = Completer<String>();

    final options = jsu.jsify({
      'client_id': clientId,
      'callback': jsu.allowInterop((response) {
        final credential = jsu.getProperty(response, 'credential');
        if (credential is String && credential.isNotEmpty) {
          _complete(credential);
          return;
        }

        _completeError(
          GoogleAuthException(
            GoogleAuthError.unavailable,
            'Google credential is missing',
          ),
        );
      }),
    });

    jsu.callMethod(id, 'initialize', [options]);
    jsu.callMethod(id, 'prompt', [
      jsu.allowInterop((notification) {
        if (_isTrue(notification, 'isNotDisplayed')) {
          final reason = _reason(notification, 'getNotDisplayedReason');
          _completeError(
            _fromNotDisplayedReason(reason),
          );
          return;
        }

        if (_isTrue(notification, 'isSkippedMoment')) {
          final reason =
              _reason(notification, 'getSkippedReason') ?? 'skipped';
          _completeError(
            GoogleAuthException(
              GoogleAuthError.cancelled,
              'Google prompt skipped',
              code: reason,
            ),
          );
          return;
        }

        if (_isTrue(notification, 'isDismissedMoment')) {
          final reason = _reason(notification, 'getDismissedReason') ?? '';
          if (reason != 'credential_returned') {
            _completeError(
              GoogleAuthException(
                GoogleAuthError.cancelled,
                reason.isEmpty ? 'Google prompt dismissed' : reason,
                code: reason.isEmpty ? 'dismissed' : reason,
              ),
            );
          }
        }
      }),
    ]);

    return _completer!.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () {
        throw GoogleAuthException(
          GoogleAuthError.unavailable,
          'Google sign-in timeout',
          code: 'timeout',
        );
      },
    );
  }

  @override
  Future<void> signOut() async {}

  void _complete(String credential) {
    if (_completer != null && !_completer!.isCompleted) {
      _completer!.complete(credential);
    }
  }

  void _completeError(Object error) {
    if (_completer != null && !_completer!.isCompleted) {
      _completer!.completeError(error);
    }
  }

  bool _isTrue(dynamic target, String methodName) {
    try {
      final value = jsu.callMethod(target, methodName, []);
      return value == true;
    } catch (_) {
      return false;
    }
  }

  String? _reason(dynamic target, String methodName) {
    try {
      final value = jsu.callMethod(target, methodName, []);
      return value?.toString();
    } catch (_) {
      return null;
    }
  }

  GoogleAuthException _fromNotDisplayedReason(String? rawReason) {
    final reason = (rawReason ?? '').toLowerCase();

    if (reason.contains('opt_out_or_no_session') ||
        reason.contains('not signed in with the identity provider')) {
      return GoogleAuthException(
        GoogleAuthError.notSignedIn,
        'No active Google session in browser',
        code: 'no_session',
      );
    }

    if (reason.contains('popup_failed_to_open') ||
        reason.contains('suppressed_by_user')) {
      return GoogleAuthException(
        GoogleAuthError.unavailable,
        'Google popup was blocked',
        code: 'popup_blocked',
      );
    }

    if (reason.contains('invalid_client') ||
        reason.contains('missing_client_id') ||
        reason.contains('unregistered_origin')) {
      return GoogleAuthException(
        GoogleAuthError.config,
        'Google sign-in client configuration invalid',
        code: 'invalid_client',
      );
    }

    return GoogleAuthException(
      GoogleAuthError.unavailable,
      'Google prompt not displayed',
      code: reason.isEmpty ? 'not_displayed' : reason,
    );
  }
}

GoogleAuthService createGoogleAuthService() => GoogleAuthServiceWeb();
