import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Charge les traductions FR/EN et expose la langue courante à toute l'app.
///
/// Décision Phase 3 : fichiers JSON à plat (mêmes clés que le backend,
/// `app/locales/fr.json`/`en.json`), plutôt que le système `gen-l10n`
/// officiel de Flutter (fichiers .arb + génération de code). Le gen-l10n
/// demande une étape de génération de code que je ne peux pas vérifier dans
/// mon environnement (pas de SDK Flutter) — un JSON chargé au runtime est
/// plus simple à auditer et cohérent avec la convention déjà posée côté
/// backend.
class LocaleController extends ChangeNotifier {
  static const _supportedCodes = ['fr', 'en'];
  static const _defaultCode = 'fr';
  static const _storageKey = 'app_locale';

  final FlutterSecureStorage _storage;
  final Map<String, Map<String, String>> _translations = {};

  Locale _locale = const Locale(_defaultCode);
  bool _isLoaded = false;

  LocaleController({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Locale get locale => _locale;
  bool get isLoaded => _isLoaded;

  static const supportedLocales = [Locale('fr'), Locale('en')];

  Future<void> load() async {
    for (final code in _supportedCodes) {
      final raw = await rootBundle.loadString('lib/l10n/$code.json');
      final Map<String, dynamic> decoded = json.decode(raw);
      _translations[code] = decoded.map((key, value) => MapEntry(key, value.toString()));
    }

    final savedCode = await _storage.read(key: _storageKey);
    if (savedCode != null && _supportedCodes.contains(savedCode)) {
      _locale = Locale(savedCode);
    }

    _isLoaded = true;
    notifyListeners();
  }

  Future<void> setLocale(Locale newLocale) async {
    if (!_supportedCodes.contains(newLocale.languageCode)) return;
    _locale = newLocale;
    await _storage.write(key: _storageKey, value: newLocale.languageCode);
    notifyListeners();
  }

  /// Traduit `key` dans la langue courante. Repli sur le français si la
  /// langue n'est pas chargée, puis sur la clé elle-même si le message est
  /// manquant — même philosophie que le backend (`app/core/i18n.py`) :
  /// mieux vaut un texte imparfait affiché qu'un écran cassé.
  String tr(String key) {
    final currentMap = _translations[_locale.languageCode];
    final fallbackMap = _translations[_defaultCode];
    return currentMap?[key] ?? fallbackMap?[key] ?? key;
  }
}
