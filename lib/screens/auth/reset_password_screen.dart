import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/auth_api.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';
import 'package:external_niyomthai_mobile/widgets/common/text_input.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';

class ResetPasswordScreen extends StatefulWidget {
  final AuthApi authApi;
  final LanguageService languageService;

  const ResetPasswordScreen({
    super.key,
    required this.authApi,
    required this.languageService,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final tokenCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();
  final confirmPasswordCtrl = TextEditingController();

  bool loading = false;
  bool done = false;
  String? tokenErrorKey;
  String? passwordErrorKey;
  String? confirmPasswordErrorKey;
  String? submitErrorKey;

  static final _upperRegex = RegExp(r'[A-Z]');
  static final _lowerRegex = RegExp(r'[a-z]');
  static final _digitRegex = RegExp(r'\d');
  static final _specialRegex = RegExp(r'[!@#$%^&*(),.?":{}|<>_\-\\[\]\/+=~`]');
  static final _repeatedRegex = RegExp(r'(.)\1\1');
  final List<String> _weakPatterns = const [
    '12345678',
    'password',
    'qwerty',
    '11111111',
    '00000000',
  ];

  bool _hasUpper(String p) => _upperRegex.hasMatch(p);
  bool _hasLower(String p) => _lowerRegex.hasMatch(p);
  bool _hasDigit(String p) => _digitRegex.hasMatch(p);
  bool _hasSpecial(String p) => _specialRegex.hasMatch(p);
  bool _hasNoRepeated(String p) => !_repeatedRegex.hasMatch(p);
  bool _hasNoWeakPattern(String p) =>
      !_weakPatterns.any((w) => p.toLowerCase().contains(w));

  bool _validate() {
    final token = tokenCtrl.text.trim();
    final password = passwordCtrl.text;
    final confirmPassword = confirmPasswordCtrl.text;

    setState(() {
      submitErrorKey = null;

      tokenErrorKey = token.isEmpty
          ? 'auth.reset_password.error.required'
          : (token.length < 20 ? 'auth.reset_password.error.token_invalid' : null);

      passwordErrorKey = password.isEmpty
          ? 'auth.reset_password.error.required'
          : password.length < 8 ||
                !_hasUpper(password) ||
                !_hasLower(password) ||
                !_hasDigit(password) ||
                !_hasSpecial(password) ||
                !_hasNoRepeated(password) ||
                !_hasNoWeakPattern(password)
          ? 'auth.reset_password.error.password_weak'
          : null;

      confirmPasswordErrorKey = confirmPassword != password
          ? 'auth.reset_password.error.passwords_not_match'
          : null;
    });

    return tokenErrorKey == null &&
        passwordErrorKey == null &&
        confirmPasswordErrorKey == null;
  }

  Future<void> _submit() async {
    if (loading) return;
    if (!_validate()) return;

    setState(() => loading = true);
    try {
      await widget.authApi.confirmPasswordReset(
        token: tokenCtrl.text.trim(),
        password: passwordCtrl.text,
      );

      if (!mounted) return;
      setState(() {
        done = true;
      });
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;

      setState(() {
        if (status == 400 &&
            data is Map &&
            data['error'] == 'INVALID_OR_EXPIRED_TOKEN') {
          submitErrorKey = 'auth.reset_password.error.token_invalid';
        } else if (status == 400 &&
            data is Map &&
            data['error'] == 'WEAK_PASSWORD') {
          submitErrorKey = 'auth.reset_password.error.password_weak';
        } else {
          submitErrorKey = 'auth.reset_password.error.general';
        }
      });
    } catch (_) {
      setState(() {
        submitErrorKey = 'auth.reset_password.error.general';
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final tokenFromUrl = Uri.base.queryParameters['token'];
    if (tokenFromUrl != null && tokenFromUrl.isNotEmpty) {
      tokenCtrl.text = tokenFromUrl;
    }
    passwordCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    tokenCtrl.dispose();
    passwordCtrl.dispose();
    confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Widget _passwordRule({required bool satisfied, required String label}) {
    return Row(
      children: [
        Icon(
          satisfied ? Icons.check_circle : Icons.cancel,
          size: 18,
          color: satisfied ? Colors.green : Colors.red,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: satisfied ? Colors.green : Colors.red,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final p = passwordCtrl.text;

    return AuthScaffold(
      languageService: widget.languageService,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t.t('auth.reset_password.title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Text(
                  t.t('auth.reset_password.info'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 20),
                TextInput(
                  label: t.t('auth.reset_password.token'),
                  controller: tokenCtrl,
                  errorText: tokenErrorKey != null ? t.t(tokenErrorKey!) : null,
                ),
                const SizedBox(height: 12),
                TextInput(
                  label: t.t('auth.reset_password.password'),
                  controller: passwordCtrl,
                  obscure: true,
                  errorText: passwordErrorKey != null
                      ? t.t(passwordErrorKey!)
                      : null,
                ),
                const SizedBox(height: 8),
                _passwordRule(
                  satisfied: _hasUpper(p),
                  label: t.t('auth.register.email.password_rule.upper'),
                ),
                _passwordRule(
                  satisfied: _hasLower(p),
                  label: t.t('auth.register.email.password_rule.lower'),
                ),
                _passwordRule(
                  satisfied: _hasDigit(p),
                  label: t.t('auth.register.email.password_rule.digit'),
                ),
                _passwordRule(
                  satisfied: _hasSpecial(p),
                  label: t.t('auth.register.email.password_rule.special'),
                ),
                _passwordRule(
                  satisfied: _hasNoRepeated(p),
                  label: t.t('auth.register.email.password_rule.no_repeat'),
                ),
                _passwordRule(
                  satisfied: _hasNoWeakPattern(p),
                  label: t.t('auth.register.email.password_rule.no_weak'),
                ),
                const SizedBox(height: 12),
                TextInput(
                  label: t.t('auth.reset_password.confirm_password'),
                  controller: confirmPasswordCtrl,
                  obscure: true,
                  errorText: confirmPasswordErrorKey != null
                      ? t.t(confirmPasswordErrorKey!)
                      : null,
                ),
                if (submitErrorKey != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    t.t(submitErrorKey!),
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
                if (done) ...[
                  const SizedBox(height: 12),
                  Text(
                    t.t('auth.reset_password.success'),
                    style: const TextStyle(color: Colors.green),
                  ),
                ],
                const SizedBox(height: 24),
                PrimaryButton(
                  label: loading
                      ? '...'
                      : t.t('auth.reset_password.action'),
                  onPressed: loading ? null : _submit,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false),
                  child: Text(t.t('auth.reset_password.back_to_login')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
