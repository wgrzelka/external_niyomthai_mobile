import 'package:flutter/material.dart';
import '../../services/language_service.dart';

class LanguageSwitcher extends StatelessWidget {
  final LanguageService languageService;

  const LanguageSwitcher({super.key, required this.languageService});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<Locale>(
      icon: const Icon(Icons.language),
      onSelected: languageService.setLocale,
      itemBuilder: (_) => const [
        PopupMenuItem(value: Locale('pl'), child: Text('🇵🇱 Polski')),
        PopupMenuItem(value: Locale('en'), child: Text('🇬🇧 English')),
      ],
    );
  }
}
