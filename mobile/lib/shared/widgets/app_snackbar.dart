import 'package:flutter/material.dart';

/// Retours visuels centralisés — remplace les `ScaffoldMessenger` ad-hoc
/// dispersés dans chaque écran. Décision prise après un signalement
/// utilisateur : un SnackBar par défaut (texte simple, 4 secondes) est trop
/// discret pour un message d'erreur important (ex. "email déjà utilisé") —
/// facile à manquer, surtout sur un vrai appareil. Les erreurs sont
/// maintenant rouges, avec icône, et restent affichées plus longtemps.
class AppSnackbar {
  AppSnackbar._();

  static void showError(BuildContext context, String message) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: colorScheme.errorContainer,
          duration: const Duration(seconds: 5),
          content: Row(
            children: [
              Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message, style: TextStyle(color: colorScheme.onErrorContainer)),
              ),
            ],
          ),
        ),
      );
  }

  static void showSuccess(BuildContext context, String message) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: colorScheme.primaryContainer,
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              Icon(Icons.check_circle_outline, color: colorScheme.onPrimaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message, style: TextStyle(color: colorScheme.onPrimaryContainer)),
              ),
            ],
          ),
        ),
      );
  }

  static void showInfo(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
