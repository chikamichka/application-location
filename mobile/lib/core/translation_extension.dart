import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'locale_controller.dart';

/// Permet d'écrire `context.tr('auth.login_button')` dans n'importe quel
/// widget plutôt que de passer `LocaleController` en paramètre partout.
///
/// `listen: false` ici est volontaire et sûr : le widget racine (voir
/// main.dart) écoute déjà `LocaleController` via `Consumer` et reconstruit
/// tout l'arbre au changement de langue — pas besoin que chaque widget
/// individuel écoute aussi, ça reconstruirait deux fois pour rien.
extension TranslationExtension on BuildContext {
  String tr(String key) => Provider.of<LocaleController>(this, listen: false).tr(key);
}
