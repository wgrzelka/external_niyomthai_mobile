import 'dart:async';

import 'package:dio/dio.dart';

import '../models/auth/login_response.dart';
import 'session_storage.dart';

typedef SessionExpiredCallback = void Function();

class AuthApi {
  final Dio _dio;
  final SessionStorage _storage = SessionStorage();

  final SessionExpiredCallback onSessionExpired;

  // Jeden refresh na raz (kolejka requestów poczeka na ten Future)
  Future<bool>? _refreshFuture;

  AuthApi(this._dio, {required this.onSessionExpired}) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // zawsze wstrzykuj access token jeśli mamy
          final access = await _storage.getAccessToken();
          if (access != null && access.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $access';
          }
          return handler.next(options);
        },
        onError: (e, handler) async {
          final status = e.response?.statusCode;

          // tylko 401
          if (status != 401) {
            return handler.next(e);
          }

          final path = e.requestOptions.path;

          // NIGDY nie próbuj refreshować:
          // - refresh endpoint (pętla)
          // - login/register/activate
          if (_isExcludedFromRefresh(path)) {
            return handler.next(e);
          }

          // spróbuj odświeżyć (pojedynczy refresh na raz)
          final ok = await _ensureRefreshed();

          if (!ok) {
            // refresh padł -> twarde wylogowanie
            await clearSession();
            onSessionExpired();
            return handler.next(e);
          }

          // retry oryginalnego requesta z nowym tokenem
          try {
            final access = await _storage.getAccessToken();
            final req = e.requestOptions;

            req.headers['Authorization'] = 'Bearer $access';

            final res = await _dio.fetch(req);
            return handler.resolve(res);
          } catch (e2) {
            // jeśli retry też nie przejdzie -> czyścimy i wracamy do login
            await clearSession();
            onSessionExpired();
            return handler.next(e);
          }
        },
      ),
    );
  }

  // =========================================================
  // INIT
  // =========================================================
  Future<void> init() async {
    final access = await _storage.getAccessToken();
    if (access != null && access.isNotEmpty) {
      _dio.options.headers['Authorization'] = 'Bearer $access';
    }
  }

  Future<bool> hasAccessToken() async {
    final token = await _storage.getAccessToken();
    return token != null && token.isNotEmpty;
  }

  // =========================================================
  // REGISTER – STEP 1 (EMAIL)
  // =========================================================
  Future<RegisterEmailResponse> registerEmail({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    required bool acceptTerms,
  }) async {
    final res = await _dio.post(
      '/mobile/auth/register/email',
      data: {
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'phone': phone,
        'password': password,
        'acceptTerms': acceptTerms,
      },
    );

    return RegisterEmailResponse.fromJson(res.data);
  }

  // =========================================================
  // REGISTER – STEP 2 (CONSENTS)
  // =========================================================
  Future<RegisterConsentsResponse> registerConsents({
    required int customerId,
    required List<ConsentPayload> consents,
  }) async {
    final res = await _dio.post(
      '/mobile/auth/register/consents',
      data: {
        'customerId': customerId,
        'consents': consents.map((c) => c.toJson()).toList(),
      },
    );

    return RegisterConsentsResponse.fromJson(res.data);
  }

  // =========================================================
  // LOGIN
  // =========================================================
  Future<LoginResponse> loginEmail({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post(
      '/mobile/auth/login/email',
      data: {'email': email, 'password': password},
    );

    final result = LoginResponse.fromJson(response.data);

    await _storage.saveTokens(result.accessToken, result.refreshToken);

    // ustaw globalnie header na start
    _dio.options.headers['Authorization'] = 'Bearer ${result.accessToken}';

    return result;
  }

  // =========================================================
  // ME / PROTECTED
  // =========================================================
  Future<AuthMeResponse> me() async {
    final res = await _dio.get('/mobile/auth/me');
    return AuthMeResponse.fromJson((res.data as Map).cast<String, dynamic>());
  }

  Future<Map<String, dynamic>> internalTest() async {
    final res = await _dio.get('/mobile/internal/test');
    return (res.data as Map).cast<String, dynamic>();
  }

  // =========================================================
  // REFRESH
  // =========================================================
  Future<bool> _ensureRefreshed() async {
    // jeśli już ktoś refreshuje, poczekaj na jego wynik
    if (_refreshFuture != null) return await _refreshFuture!;

    final completer = Completer<bool>();
    _refreshFuture = completer.future;

    try {
      final ok = await _tryRefresh();
      completer.complete(ok);
      return ok;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _refreshFuture = null;
    }
  }

  Future<bool> _tryRefresh() async {
    final refresh = await _storage.getRefreshToken();
    if (refresh == null || refresh.isEmpty) return false;

    try {
      final res = await _dio.post(
        '/mobile/auth/refresh',
        data: {'refreshToken': refresh},
      );

      final access = res.data['accessToken']?.toString();
      final newRefresh = res.data['refreshToken']?.toString();

      if (access == null ||
          access.isEmpty ||
          newRefresh == null ||
          newRefresh.isEmpty) {
        await _storage.clear();
        return false;
      }

      await _storage.saveTokens(access, newRefresh);
      _dio.options.headers['Authorization'] = 'Bearer $access';

      return true;
    } catch (_) {
      await _storage.clear();
      return false;
    }
  }

  // =========================================================
  // LOGOUT
  // =========================================================
  Future<void> logout() async {
    // MUST: backend oczekuje refreshToken -> wysyłamy
    final refresh = await _storage.getRefreshToken();
    try {
      await _dio.post('/mobile/auth/logout', data: {'refreshToken': refresh});
    } catch (_) {
      // nawet jak backend padnie -> i tak czyścimy lokalnie
    } finally {
      await clearSession();
      onSessionExpired();
    }
  }

  // =========================================================
  // SESSION
  // =========================================================
  Future<void> clearSession() async {
    await _storage.clear();
    _dio.options.headers.remove('Authorization');
  }

  bool _isExcludedFromRefresh(String path) {
    // Uwaga: Dio path może być z lub bez prefixu, ale u Ciebie jest baseUrl = .../api
    // i tu używasz "/mobile/..." więc path będzie "/mobile/..."
    return path.contains('/mobile/auth/refresh') ||
        path.contains('/mobile/auth/login') ||
        path.contains('/mobile/auth/register') ||
        path.contains('/mobile/auth/activate');
  }

  // =========================================================
  // LOGIN – GOOGLE
  // =========================================================
  Future<LoginResponse> loginWithGoogle({required String idToken}) async {
    final response = await _dio.post(
      '/mobile/auth/login/google',
      data: {'idToken': idToken},
    );

    final result = LoginResponse.fromJson(response.data);

    await _storage.saveTokens(result.accessToken, result.refreshToken);

    _dio.options.headers['Authorization'] = 'Bearer ${result.accessToken}';

    return result;
  }

  // =========================================================
  // PASSWORD SETUP (for social accounts)
  // =========================================================
  Future<void> setPassword({required String password}) async {
    await _dio.post(
      '/mobile/auth/password/set',
      data: {'password': password},
    );
  }

  Future<void> requestPasswordReset({required String email}) async {
    await _dio.post(
      '/mobile/auth/password/reset/request',
      data: {'email': email},
    );
  }

  Future<void> confirmPasswordReset({
    required String token,
    required String password,
  }) async {
    await _dio.post(
      '/mobile/auth/password/reset/confirm',
      data: {'token': token, 'password': password},
    );
  }
}

// ============================================================================
// RESPONSES
// ============================================================================

class RegisterEmailResponse {
  final String status;
  final int customerId;

  RegisterEmailResponse({required this.status, required this.customerId});

  factory RegisterEmailResponse.fromJson(Map<String, dynamic> json) {
    return RegisterEmailResponse(
      status: json['status'] as String,
      customerId: (json['customerId'] is int)
          ? json['customerId'] as int
          : int.parse(json['customerId'].toString()),
    );
  }
}

class RegisterConsentsResponse {
  final String status;

  RegisterConsentsResponse({required this.status});

  factory RegisterConsentsResponse.fromJson(Map<String, dynamic> json) {
    return RegisterConsentsResponse(status: json['status'] as String);
  }
}

class AuthMeResponse {
  final int customerId;
  final String provider;
  final bool hasPassword;

  AuthMeResponse({
    required this.customerId,
    required this.provider,
    required this.hasPassword,
  });

  factory AuthMeResponse.fromJson(Map<String, dynamic> json) {
    return AuthMeResponse(
      customerId: (json['customerId'] is int)
          ? json['customerId'] as int
          : int.parse(json['customerId'].toString()),
      provider: json['provider']?.toString() ?? 'LOCAL',
      hasPassword: json['hasPassword'] == true,
    );
  }
}

// ============================================================================
// PAYLOAD MODELS
// ============================================================================

class ConsentPayload {
  final String type;
  final bool granted;

  ConsentPayload({required this.type, required this.granted});

  Map<String, dynamic> toJson() {
    return {'type': type, 'granted': granted};
  }
}
