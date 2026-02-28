import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:dio/dio.dart';

import 'env.dart';
import 'theme/app_theme.dart';
import 'l10n/app_localizations.dart';
import 'services/language_service.dart';
import 'services/auth_api.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/set_password_screen.dart';
import 'screens/auth/forgot_password_request_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/home/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Env.validate();
  runApp(const ThaiWorldApp());
}

enum _AppRoute { login, setPassword, home }

class ThaiWorldApp extends StatefulWidget {
  const ThaiWorldApp({super.key});

  @override
  State<ThaiWorldApp> createState() => _ThaiWorldAppState();
}

class _ThaiWorldAppState extends State<ThaiWorldApp> {
  final _navKey = GlobalKey<NavigatorState>();

  late final LanguageService languageService;
  late final Dio dio;
  late final AuthApi authApi;

  bool _initialized = false;
  _AppRoute _initialRoute = _AppRoute.login;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    languageService = LanguageService();

    dio = Dio(
      BaseOptions(
        baseUrl: Env.apiBaseUrl, // np. http://localhost:3003/api
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    authApi = AuthApi(
      dio,
      onSessionExpired: () {
        // twardy redirect do login (działa z każdego miejsca)
        _navKey.currentState?.pushNamedAndRemoveUntil('/login', (r) => false);
      },
    );

    await authApi.init();

    final hasAccess = await authApi.hasAccessToken();
    if (hasAccess) {
      try {
        final me = await authApi.me();
        _initialRoute =
            (me.provider == 'GOOGLE' && !me.hasPassword)
            ? _AppRoute.setPassword
            : _AppRoute.home;
      } catch (_) {
        await authApi.clearSession();
        _initialRoute = _AppRoute.login;
      }
    } else {
      _initialRoute = _AppRoute.login;
    }

    setState(() => _initialized = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return AnimatedBuilder(
      animation: languageService,
      builder: (_, __) {
        return MaterialApp(
          navigatorKey: _navKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          locale: languageService.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          initialRoute: switch (_initialRoute) {
            _AppRoute.login => '/login',
            _AppRoute.setPassword => '/set-password',
            _AppRoute.home => '/home',
          },
          routes: {
            '/login': (_) =>
                LoginScreen(languageService: languageService, authApi: authApi),
            '/set-password': (_) => SetPasswordScreen(
                  authApi: authApi,
                  languageService: languageService,
                ),
            '/forgot-password': (_) => ForgotPasswordRequestScreen(
                  authApi: authApi,
                  languageService: languageService,
                ),
            '/reset-password': (_) => ResetPasswordScreen(
                  authApi: authApi,
                  languageService: languageService,
                ),
            '/home': (_) =>
                HomeScreen(authApi: authApi, languageService: languageService),
          },
          onGenerateRoute: (settings) {
            final name = settings.name ?? '';
            final uri = Uri.tryParse(name);
            final path = uri?.path ?? name;

            if (path == '/reset-password') {
              return MaterialPageRoute(
                builder: (_) => ResetPasswordScreen(
                  authApi: authApi,
                  languageService: languageService,
                ),
                settings: settings,
              );
            }

            return null;
          },
        );
      },
    );
  }
}
