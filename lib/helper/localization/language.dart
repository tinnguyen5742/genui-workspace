import 'package:flutter/material.dart';
import 'package:flutter_core/helper/storage/local_storage.dart';
import 'package:flutter_core/helper/theme/theme_customizer.dart';

class Language {
  final Locale locale;
  final bool supportRTL;
  final String languageName;

  static List<Language> languages = [
    Language(const Locale('en'), "English"),
    Language(const Locale('vi'), "Tiếng Việt"),
  ];

  Language(this.locale, this.languageName, [this.supportRTL = false]);

  static Future<bool> init() async {
    ThemeCustomizer.instance.currentLanguage = await getLanguage();
    return true;
  }

  static List<Locale> getLocales() {
    return languages.map((e) => e.locale).toList();
  }

  static List<String> getLanguagesCodes() {
    return languages.map((e) => e.locale.languageCode).toList();
  }

  static Future<Language> getLanguage() async {
    Language? language;
    String? langCode = LocalStorage.getLanguage();
    if (langCode != null) {
      language = findFromLocale(Locale(langCode));
    }

    return language ?? languages.first;
  }

  static Language getLanguageFromCode(String code) {
    Language selectedLang = languages.first;
    for (var language in languages) {
      if (language.locale.languageCode == code) selectedLang = language;
    }
    return selectedLang;
  }

  static Language? findFromLocale(Locale locale) {
    for (Language language in languages) {
      if (language.locale.languageCode == locale.languageCode) return language;
    }
    return null;
  }

  Language clone() {
    return Language(locale, languageName, supportRTL);
  }

  @override
  String toString() {
    return 'Language{locale: $locale, isRTL: $supportRTL, languageName: $languageName}';
  }
}

class LanguageFlag extends StatelessWidget {
  final Language language;
  final double width;
  final double height;

  const LanguageFlag({
    super.key,
    required this.language,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    if (language.locale.languageCode == 'vi') {
      return Image.asset(
        'assets/lang/${language.locale.languageCode}.jpg',
        width: width,
        height: height,
        fit: BoxFit.cover,
      );
    }

    return Image.asset(
      'assets/lang/${language.locale.languageCode}.jpg',
      width: width,
      height: height,
      fit: BoxFit.cover,
    );
  }
}
