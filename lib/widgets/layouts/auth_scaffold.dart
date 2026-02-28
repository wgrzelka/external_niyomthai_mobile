import 'package:flutter/material.dart';
import 'package:external_niyomthai_mobile/services/language_service.dart';
import 'package:external_niyomthai_mobile/widgets/common/language_switcher.dart';

class AuthScaffold extends StatelessWidget {
  final Widget body;
  final LanguageService languageService;

  const AuthScaffold({
    super.key,
    required this.body,
    required this.languageService,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      body: SafeArea(
        child: Stack(
          children: [
            // 🔹 GŁÓWNA TREŚĆ (LOGIN / REGISTER)
            Positioned.fill(child: body),

            // 🔹 LANGUAGE SWITCHER – ZAWSZE WIDOCZNY
            Positioned(
              top: 12,
              right: 12,
              child: LanguageSwitcher(languageService: languageService),
            ),
          ],
        ),
      ),
    );
  }
}
