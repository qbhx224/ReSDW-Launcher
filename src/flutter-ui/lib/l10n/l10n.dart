import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart' show AppLocalizations, lookupAppLocalizations;

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Keep the latest translations available to callbacks that outlive a build.
mixin LocalizedState<T extends StatefulWidget> on State<T> {
  late AppLocalizations l10n;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = context.l10n;
  }
}

const _hans = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans');
const _hant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
const _english = Locale('en');
const launcherLocales = [_hans, _hant, Locale('zh'), _english];

Locale resolveLauncherLocale(String language, Locale? platformLocale) {
  switch (language) {
    case 'zh_Hans':
      return _hans;
    case 'zh_Hant':
      return _hant;
    case 'en':
      return _english;
  }
  if (platformLocale == null || platformLocale.languageCode != 'zh') {
    return _english;
  }
  if (platformLocale.scriptCode == 'Hans') return _hans;
  final traditional =
      platformLocale.scriptCode == 'Hant' || const {'TW', 'HK', 'MO'}.contains(platformLocale.countryCode);
  return traditional ? _hant : _hans;
}

extension LauncherLabels on AppLocalizations {
  Map<String, String> get languageOptions => {
    'system': systemDefault,
    'zh_Hans': '简体中文',
    'zh_Hant': '繁體中文',
    'en': 'English',
  };

  String patchName(String id, String name) => switch (id.toLowerCase()) {
    'sdwmodfixes' => compatibilityPatches,
    'lookupanything' => lookupAnything,
    'smartsavebackup' => smartSave,
    'screenkeyoverlay' => onScreenKeys,
    _ => name.isEmpty ? id : name,
  };
}
