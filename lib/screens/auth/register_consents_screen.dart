import 'package:external_niyomthai_mobile/screens/auth/register_success_screen.dart';
import 'package:flutter/material.dart';

import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/services/auth_api.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';
import 'package:external_niyomthai_mobile/widgets/common/checkbox_field.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';

class RegisterConsentsScreen extends StatefulWidget {
  final LanguageService languageService;
  final int customerId;
  final AuthApi authApi;

  const RegisterConsentsScreen({
    super.key,
    required this.languageService,
    required this.customerId,
    required this.authApi,
  });

  @override
  State<RegisterConsentsScreen> createState() => _RegisterConsentsScreenState();
}

class _RegisterConsentsScreenState extends State<RegisterConsentsScreen> {
  bool marketingEmail = false;
  bool marketingSms = false;

  bool loading = false;
  String? submitErrorKey;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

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
                  t.t('auth.register.consents.title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 24),

                CheckboxField(
                  value: marketingEmail,
                  label: t.t('auth.register.consents.marketing_email'),
                  onChanged: (v) {
                    if (loading) return;
                    setState(() => marketingEmail = v);
                  },
                ),
                const SizedBox(height: 8),

                CheckboxField(
                  value: marketingSms,
                  label: t.t('auth.register.consents.marketing_sms'),
                  onChanged: (v) {
                    if (loading) return;
                    setState(() => marketingSms = v);
                  },
                ),

                const SizedBox(height: 32),

                if (submitErrorKey != null) ...[
                  Text(
                    t.t(submitErrorKey!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                ],

                PrimaryButton(
                  label: loading
                      ? '${t.t('auth.register.consents.continue')}...'
                      : t.t('auth.register.consents.continue'),
                  onPressed: loading
                      ? null
                      : () async {
                          setState(() {
                            loading = true;
                            submitErrorKey = null;
                          });

                          try {
                            await widget.authApi.registerConsents(
                              customerId: widget.customerId,
                              consents: [
                                ConsentPayload(
                                  type: 'MARKETING_EMAIL',
                                  granted: marketingEmail,
                                ),
                                ConsentPayload(
                                  type: 'MARKETING_SMS',
                                  granted: marketingSms,
                                ),
                              ],
                            );

                            if (!mounted) return;
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => RegisterSuccessScreen(
                                  languageService: widget.languageService,
                                ),
                              ),
                            );
                          } catch (_) {
                            if (!mounted) return;
                            setState(() {
                              submitErrorKey =
                                  'auth.register.consents.error.general';
                            });
                          } finally {
                            if (mounted) {
                              setState(() => loading = false);
                            }
                          }
                        },
                ),

                const SizedBox(height: 16),

                TextButton(
                  onPressed: loading ? null : () => Navigator.pop(context),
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
