import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/auth_api.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';
import 'package:external_niyomthai_mobile/widgets/common/text_input.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';

class ForgotPasswordRequestScreen extends StatefulWidget {
  final AuthApi authApi;
  final LanguageService languageService;

  const ForgotPasswordRequestScreen({
    super.key,
    required this.authApi,
    required this.languageService,
  });

  @override
  State<ForgotPasswordRequestScreen> createState() =>
      _ForgotPasswordRequestScreenState();
}

class _ForgotPasswordRequestScreenState
    extends State<ForgotPasswordRequestScreen> {
  final emailCtrl = TextEditingController();
  bool loading = false;
  bool sent = false;
  String? emailErrorKey;
  String? submitErrorKey;

  static final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  bool _validate() {
    final email = emailCtrl.text.trim().toLowerCase();
    setState(() {
      submitErrorKey = null;
      emailErrorKey = email.isEmpty
          ? 'auth.forgot_password.error.required'
          : (!_emailRegex.hasMatch(email)
                ? 'auth.forgot_password.error.email_invalid'
                : null);
    });
    return emailErrorKey == null;
  }

  Future<void> _submit() async {
    if (loading) return;
    if (!_validate()) return;

    setState(() => loading = true);
    try {
      await widget.authApi.requestPasswordReset(
        email: emailCtrl.text.trim().toLowerCase(),
      );
      if (!mounted) return;
      setState(() {
        sent = true;
      });
    } on DioException {
      if (!mounted) return;
      setState(() {
        submitErrorKey = 'auth.forgot_password.error.general';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        submitErrorKey = 'auth.forgot_password.error.general';
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    emailCtrl.dispose();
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
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t.t('auth.forgot_password.title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Text(
                  t.t('auth.forgot_password.info'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 20),
                TextInput(
                  label: t.t('auth.forgot_password.email'),
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  errorText: emailErrorKey != null ? t.t(emailErrorKey!) : null,
                ),
                if (submitErrorKey != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    t.t(submitErrorKey!),
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
                if (sent) ...[
                  const SizedBox(height: 12),
                  Text(
                    t.t('auth.forgot_password.sent'),
                    style: const TextStyle(color: Colors.green),
                  ),
                ],
                const SizedBox(height: 24),
                PrimaryButton(
                  label: loading
                      ? '...'
                      : t.t('auth.forgot_password.action'),
                  onPressed: loading ? null : _submit,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t.t('auth.common.back')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
