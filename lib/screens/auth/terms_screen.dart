import 'package:flutter/material.dart';

import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';
import 'package:external_niyomthai_mobile/widgets/common/primary_button.dart';

class TermsScreen extends StatelessWidget {
  final LanguageService languageService;

  const TermsScreen({super.key, required this.languageService});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return AuthScaffold(
      languageService: languageService,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // TITLE
            Text(
              t.t('auth.terms.title'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 16),

            // CONTENT
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  t.t('auth.terms.content'),
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // BACK
            PrimaryButton(
              label: t.t('auth.terms.back'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
