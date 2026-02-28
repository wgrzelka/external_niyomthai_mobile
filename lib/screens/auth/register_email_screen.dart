import 'package:external_niyomthai_mobile/services/auth_api.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import 'package:external_niyomthai_mobile/screens/auth/terms_screen.dart';
import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';
import 'package:external_niyomthai_mobile/widgets/common/text_input.dart';
import 'package:external_niyomthai_mobile/widgets/common/checkbox_field.dart';

import 'register_consents_screen.dart';

class RegisterEmailScreen extends StatefulWidget {
  final LanguageService languageService;
  final AuthApi authApi;

  const RegisterEmailScreen({
    super.key,
    required this.languageService,
    required this.authApi,
  });

  @override
  State<RegisterEmailScreen> createState() => _RegisterEmailScreenState();
}

class _RegisterEmailScreenState extends State<RegisterEmailScreen> {
  final firstNameCtrl = TextEditingController();
  final lastNameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();
  final confirmPasswordCtrl = TextEditingController();

  // ================= PASSWORD RULES =================

  static final _upperRegex = RegExp(r'[A-Z]');
  static final _lowerRegex = RegExp(r'[a-z]');
  static final _digitRegex = RegExp(r'\d');
  static final _specialRegex = RegExp(r'[!@#$%^&*(),.?":{}|<>_\-\\[\]\/+=~`]');
  static final _repeatedRegex = RegExp(r'(.)\1\1'); // 3 identyczne pod rząd

  final List<String> _weakPatterns = [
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

  bool acceptedTerms = false;
  bool loading = false;

  String? firstNameErrorKey;
  String? lastNameErrorKey;
  String? emailErrorKey;
  String? phoneErrorKey;
  String? passwordErrorKey;
  String? confirmPasswordErrorKey;
  String? submitErrorKey;
  String? termsErrorKey;

  static final _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );
  static final _nameRegex = RegExp(
    r'^[A-Za-zÀ-ÖØ-öø-ÿĄąĆćĘęŁłŃńÓóŚśŹźŻż\- ]+$',
  );
  static final _plPhoneRegex = RegExp(r'^(?:\+48|48)?[1-9]\d{8}$');

  String? _normalizePlPhone(String input) {
    final raw = input.replaceAll(RegExp(r'\s+'), '');
    if (!_plPhoneRegex.hasMatch(raw)) return null;
    if (raw.startsWith('+48')) return raw;
    if (raw.startsWith('48')) return '+$raw';
    return '+48$raw';
  }

  bool _validate() {
    final firstName = firstNameCtrl.text.trim();
    final lastName = lastNameCtrl.text.trim();
    final email = emailCtrl.text.trim().toLowerCase();
    final phoneRaw = phoneCtrl.text.trim();
    final password = passwordCtrl.text;
    final confirmPassword = confirmPasswordCtrl.text;

    setState(() {
      submitErrorKey = null;

      firstNameErrorKey = firstName.isEmpty
          ? 'auth.register.email.error.required'
          : firstName.length < 2
          ? 'auth.register.email.error.name_min_2'
          : !_nameRegex.hasMatch(firstName)
          ? 'auth.register.email.error.name_invalid'
          : null;

      lastNameErrorKey = lastName.isEmpty
          ? 'auth.register.email.error.required'
          : lastName.length < 2
          ? 'auth.register.email.error.name_min_2'
          : !_nameRegex.hasMatch(lastName)
          ? 'auth.register.email.error.name_invalid'
          : null;

      emailErrorKey = email.isEmpty
          ? 'auth.register.email.error.required'
          : !_emailRegex.hasMatch(email)
          ? 'auth.register.email.error.email_invalid'
          : null;

      phoneErrorKey = phoneRaw.isEmpty
          ? 'auth.register.email.error.required'
          : _normalizePlPhone(phoneRaw) == null
          ? 'auth.register.email.error.phone_pl_only'
          : null;

      passwordErrorKey = password.isEmpty
          ? 'auth.register.email.error.required'
          : password.length < 8 ||
                !_hasUpper(password) ||
                !_hasLower(password) ||
                !_hasDigit(password) ||
                !_hasSpecial(password) ||
                !_hasNoRepeated(password) ||
                !_hasNoWeakPattern(password)
          ? 'auth.register.email.error.password_weak'
          : null;

      confirmPasswordErrorKey = confirmPassword != password
          ? 'auth.register.email.error.passwords_not_match'
          : null;

      termsErrorKey = !acceptedTerms
          ? 'auth.register.email.error.terms_required'
          : null;
    });

    return firstNameErrorKey == null &&
        lastNameErrorKey == null &&
        emailErrorKey == null &&
        phoneErrorKey == null &&
        passwordErrorKey == null &&
        confirmPasswordErrorKey == null &&
        termsErrorKey == null;
  }

  Future<void> _submit() async {
    if (loading) return;
    if (!_validate()) return;

    final phone = _normalizePlPhone(phoneCtrl.text)!;

    setState(() => loading = true);

    try {
      final res = await widget.authApi.registerEmail(
        firstName: firstNameCtrl.text.trim(),
        lastName: lastNameCtrl.text.trim(),
        email: emailCtrl.text.trim().toLowerCase(),
        phone: phone,
        password: passwordCtrl.text,
        acceptTerms: acceptedTerms,
      );

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RegisterConsentsScreen(
            languageService: widget.languageService,
            customerId: res.customerId,
            authApi: widget.authApi,
          ),
        ),
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;

      setState(() {
        submitErrorKey = null;
        emailErrorKey = null;
        phoneErrorKey = null;

        if (status == 409 && data is Map) {
          if (data['error'] == 'EMAIL_ALREADY_EXISTS') {
            emailErrorKey = 'auth.register.email.error.email_exists';
          } else if (data['error'] == 'PHONE_ALREADY_EXISTS') {
            phoneErrorKey = 'auth.register.email.error.phone_exists';
          } else {
            submitErrorKey = 'auth.register.email.error.general';
          }
        } else {
          submitErrorKey = 'auth.register.email.error.general';
        }
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    passwordCtrl.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    firstNameCtrl.dispose();
    lastNameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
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
                Text(
                  t.t('auth.register.email.title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 24),

                TextInput(
                  label: t.t('auth.register.email.first_name'),
                  controller: firstNameCtrl,
                  errorText: firstNameErrorKey != null
                      ? t.t(firstNameErrorKey!)
                      : null,
                ),
                const SizedBox(height: 12),

                TextInput(
                  label: t.t('auth.register.email.last_name'),
                  controller: lastNameCtrl,
                  errorText: lastNameErrorKey != null
                      ? t.t(lastNameErrorKey!)
                      : null,
                ),
                const SizedBox(height: 12),

                TextInput(
                  label: t.t('auth.register.email.email'),
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  errorText: emailErrorKey != null ? t.t(emailErrorKey!) : null,
                ),
                const SizedBox(height: 12),

                TextInput(
                  label: t.t('auth.register.email.phone'),
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  errorText: phoneErrorKey != null ? t.t(phoneErrorKey!) : null,
                ),
                const SizedBox(height: 12),

                TextInput(
                  label: t.t('auth.register.email.password'),
                  controller: passwordCtrl,
                  obscure: true,
                  errorText: passwordErrorKey != null
                      ? t.t(passwordErrorKey!)
                      : null,
                ),
                const SizedBox(height: 8),

                Builder(
                  builder: (_) {
                    final p = passwordCtrl.text;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                          label: t.t(
                            'auth.register.email.password_rule.special',
                          ),
                        ),
                        _passwordRule(
                          satisfied: _hasNoRepeated(p),
                          label: t.t(
                            'auth.register.email.password_rule.no_repeat',
                          ),
                        ),
                        _passwordRule(
                          satisfied: _hasNoWeakPattern(p),
                          label: t.t(
                            'auth.register.email.password_rule.no_weak',
                          ),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 12),

                TextInput(
                  label: t.t('auth.register.email.confirm_password'),
                  controller: confirmPasswordCtrl,
                  obscure: true,
                  errorText: confirmPasswordErrorKey != null
                      ? t.t(confirmPasswordErrorKey!)
                      : null,
                ),
                const SizedBox(height: 16),

                CheckboxField(
                  value: acceptedTerms,
                  labelWidget: Wrap(
                    spacing: 4,
                    children: [
                      Text(t.t('auth.register.email.accept_terms_prefix')),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TermsScreen(
                                languageService: widget.languageService,
                              ),
                            ),
                          );
                        },
                        child: Text(
                          t.t('auth.register.email.accept_terms_link'),
                          style: const TextStyle(
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  onChanged: (v) => setState(() => acceptedTerms = v),
                ),

                if (termsErrorKey != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    t.t(termsErrorKey!),
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ],

                if (submitErrorKey != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    t.t(submitErrorKey!),
                    style: const TextStyle(color: Colors.red),
                  ),
                ],

                const SizedBox(height: 24),

                PrimaryButton(
                  label: loading
                      ? '…'
                      : t.t('auth.register.email.create_account'),
                  onPressed: loading ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
