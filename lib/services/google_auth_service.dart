abstract class GoogleAuthService {
  Future<String> signInAndGetIdToken();
  Future<void> signOut();
}

enum GoogleAuthError {
  notSignedIn,
  cancelled,
  unavailable,
  config,
}

class GoogleAuthException implements Exception {
  final GoogleAuthError error;
  final String message;
  final String? code;

  GoogleAuthException(this.error, this.message, {this.code});

  @override
  String toString() => 'GoogleAuthException($error/$code): $message';
}
