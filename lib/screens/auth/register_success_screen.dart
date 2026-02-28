import 'package:flutter/material.dart';

import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';

class RegisterSuccessScreen extends StatelessWidget {
  final LanguageService languageService;

  const RegisterSuccessScreen({super.key, required this.languageService});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return AuthScaffold(
      languageService: languageService,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.mark_email_read, size: 80, color: Colors.green),

              const SizedBox(height: 24),

              Text(
                t.t('auth.register.success.title'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                t.t('auth.register.success.email_verification_info'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),

              const SizedBox(height: 32),

              PrimaryButton(
                label: t.t('auth.register.success.login'),
                onPressed: () {
                  Navigator.popUntil(context, (r) => r.isFirst);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
