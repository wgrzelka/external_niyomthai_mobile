import 'package:flutter/material.dart';
import 'package:external_niyomthai_mobile/services/auth_api.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/l10n/app_localizations.dart';
import 'package:external_niyomthai_mobile/widgets/layouts/auth_scaffold.dart';

class HomeScreen extends StatelessWidget {
  final AuthApi authApi;
  final LanguageService languageService;

  const HomeScreen({
    super.key,
    required this.authApi,
    required this.languageService,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return AuthScaffold(
      languageService: languageService,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(t.t('home.welcome'), style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                await authApi.logout();

                Navigator.of(context).pushReplacementNamed('/login');
              },
              child: Text(t.t('home.logout')),
            ),
          ],
        ),
      ),
    );
  }
}
