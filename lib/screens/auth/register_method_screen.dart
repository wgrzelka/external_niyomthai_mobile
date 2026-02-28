import 'package:dio/dio.dart';
import 'package:external_niyomthai_mobile/services/auth_api.dart';
import 'package:flutter/material.dart';

import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/services/google_auth_service.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';
import 'package:external_niyomthai_mobile/widgets/common/social_login_button.dart';
import 'package:external_niyomthai_mobile/services/google_auth_service_factory.dart';

import 'register_email_screen.dart';

class RegisterMethodScreen extends StatefulWidget {
  final LanguageService languageService;
  final AuthApi authApi;

  const RegisterMethodScreen({
    super.key,
    required this.languageService,
    required this.authApi,
  });

  @override
  State<RegisterMethodScreen> createState() => _RegisterMethodScreenState();
}

class _RegisterMethodScreenState extends State<RegisterMethodScreen> {
  bool googleLoading = false;
  String? submitErrorKey;

  Future<void> _submitGoogle() async {
    if (googleLoading) return;

    setState(() {
      googleLoading = true;
      submitErrorKey = null;
    });

    try {
      final googleAuth = createGoogleAuthService();
      final idToken = await googleAuth.signInAndGetIdToken();

      await widget.authApi.loginWithGoogle(idToken: idToken);
      final me = await widget.authApi.me();

      if (!mounted) return;
      if (me.provider == 'GOOGLE' && !me.hasPassword) {
        Navigator.pushReplacementNamed(context, '/set-password');
      } else {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } on GoogleAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        submitErrorKey = _googleErrorKey(e);
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final status = e.response?.statusCode;
      final data = e.response?.data;
      setState(() {
        if (status == 409 &&
            data is Map &&
            data['error'] == 'ACCOUNT_EXISTS_LOCAL') {
          submitErrorKey = 'auth.google.error.account_exists_local';
        } else if (status == 403 &&
            data is Map &&
            data['error'] == 'ACCOUNT_NOT_ACTIVE') {
          submitErrorKey = 'auth.login.error.account_not_active';
        } else {
          submitErrorKey = 'auth.login.error.general';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        submitErrorKey = 'auth.login.error.general';
      });
    } finally {
      if (mounted) {
        setState(() => googleLoading = false);
      }
    }
  }

  String _googleErrorKey(GoogleAuthException e) {
    if (e.error == GoogleAuthError.unavailable && e.code == 'popup_blocked') {
      return 'auth.google.error.popup_blocked';
    }
    if (e.error == GoogleAuthError.unavailable && e.code == 'network') {
      return 'auth.google.error.network';
    }

    switch (e.error) {
      case GoogleAuthError.notSignedIn:
        return 'auth.google.error.not_signed_in';
      case GoogleAuthError.cancelled:
        return 'auth.google.error.cancelled';
      case GoogleAuthError.config:
        return 'auth.google.error.config';
      case GoogleAuthError.unavailable:
        return 'auth.google.error.unavailable';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return AuthScaffold(
      languageService: widget.languageService,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset('assets/images/logo.webp', height: 120),

                const SizedBox(height: 24),

                Text(
                  t.t('auth.register.method.title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 32),

                SocialLoginButton(
                  label: t.t('auth.register.method.google'),
                  icon: Icons.g_mobiledata,
                  onPressed: googleLoading ? null : _submitGoogle,
                ),

                if (submitErrorKey != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    t.t(submitErrorKey!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],

                const SizedBox(height: 24),

                PrimaryButton(
                  label: t.t('auth.register.method.email'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RegisterEmailScreen(
                          languageService: widget.languageService,
                          authApi: widget.authApi,
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 16),

                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t.t('auth.register.method.back_to_login')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
