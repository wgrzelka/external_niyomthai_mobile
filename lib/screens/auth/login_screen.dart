import 'package:external_niyomthai_mobile/services/auth_api.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/services/google_auth_service.dart';
import 'package:external_niyomthai_mobile/services/google_auth_service_factory.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';
import 'package:external_niyomthai_mobile/widgets/common/social_login_button.dart';
import 'package:external_niyomthai_mobile/widgets/common/text_input.dart';

import 'register_method_screen.dart';

class LoginScreen extends StatefulWidget {
  final LanguageService languageService;
  final AuthApi authApi;

  const LoginScreen({
    super.key,
    required this.languageService,
    required this.authApi,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();

  bool loading = false;
  bool googleLoading = false;

  String? emailErrorKey;
  String? passwordErrorKey;
  String? submitErrorKey;

  static final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  bool _validate() {
    final email = emailCtrl.text.trim().toLowerCase();
    final password = passwordCtrl.text;

    setState(() {
      submitErrorKey = null;

      emailErrorKey = email.isEmpty
          ? 'auth.login.error.required'
          : !_emailRegex.hasMatch(email)
          ? 'auth.login.error.email_invalid'
          : null;

      passwordErrorKey = password.isEmpty ? 'auth.login.error.required' : null;
    });

    return emailErrorKey == null && passwordErrorKey == null;
  }

  Future<void> _submit() async {
    if (loading) return;
    if (!_validate()) return;

    setState(() => loading = true);

    try {
      await widget.authApi.loginEmail(
        email: emailCtrl.text.trim().toLowerCase(),
        password: passwordCtrl.text,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/home');
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;

      setState(() {
        submitErrorKey = null;

        if (status == 401) {
          submitErrorKey = 'auth.login.error.invalid_credentials';
        } else if (status == 403 &&
            data is Map &&
            data['error'] == 'ACCOUNT_NOT_ACTIVE') {
          submitErrorKey = 'auth.login.error.account_not_active';
        } else if (status == 423) {
          submitErrorKey = 'auth.login.error.account_locked';
        } else {
          submitErrorKey = 'auth.login.error.general';
        }
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _submitGoogle() async {
    if (loading || googleLoading) return;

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
        Navigator.of(context).pushReplacementNamed('/set-password');
      } else {
        Navigator.of(context).pushReplacementNamed('/home');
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
  void dispose() {
    emailCtrl.dispose();
    passwordCtrl.dispose();
    super.dispose();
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
            constraints: const BoxConstraints(maxWidth: 300),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/images/logo.webp',
                    height: 140,
                    fit: BoxFit.contain,
                  ),
                ),

                const SizedBox(height: 24),

                Text(
                  t.t('auth.login.title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 32),

                TextInput(
                  label: t.t('auth.login.email'),
                  controller: emailCtrl,
                  prefixIcon: Icons.person_outline,
                  errorText: emailErrorKey != null ? t.t(emailErrorKey!) : null,
                ),

                const SizedBox(height: 16),

                TextInput(
                  label: t.t('auth.login.password'),
                  controller: passwordCtrl,
                  obscure: true,
                  prefixIcon: Icons.lock_outline,
                  errorText: passwordErrorKey != null
                      ? t.t(passwordErrorKey!)
                      : null,
                ),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: loading || googleLoading
                        ? null
                        : () => Navigator.pushNamed(context, '/forgot-password'),
                    child: Text(t.t('auth.login.forgot_password')),
                  ),
                ),

                const SizedBox(height: 16),

                if (submitErrorKey != null)
                  Text(
                    t.t(submitErrorKey!),
                    style: const TextStyle(color: Colors.red),
                  ),

                const SizedBox(height: 24),

                Center(
                  child: SizedBox(
                    width: 180,
                    height: 42,
                    child: PrimaryButton(
                      label: loading ? '…' : t.t('auth.login.action'),
                      icon: Icons.login,
                      onPressed: loading ? null : _submit,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        t.t('auth.login.or'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),

                const SizedBox(height: 12),

                SocialLoginButton(
                  label: t.t('auth.login.google'),
                  icon: Icons.g_mobiledata,
                  onPressed: googleLoading || loading ? null : _submitGoogle,
                ),

                const SizedBox(height: 16),

                Center(
                  child: TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RegisterMethodScreen(
                            languageService: widget.languageService,
                            authApi: widget.authApi,
                          ),
                        ),
                      );
                    },
                    child: Text(t.t('auth.login.register')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
