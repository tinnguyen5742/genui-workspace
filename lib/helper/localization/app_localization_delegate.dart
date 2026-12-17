import 'package:flutter/material.dart';
import 'package:flutter_core/helper/localization/language.dart';
import 'package:flutter_core/helper/localization/translator.dart';

/// Loads the project's JSON dictionary for the currently selected locale.
class AppLocalizationsDelegate extends LocalizationsDelegate<String> {
  const AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      Language.getLanguagesCodes().contains(locale.languageCode);

  @override
  Future<String> load(Locale locale) async {
    final language = Language.getLanguageFromCode(locale.languageCode);
    await Translator.changeLanguage(language);
    return locale.languageCode;
  }

  @override
  bool shouldReload(AppLocalizationsDelegate old) => false;
}
