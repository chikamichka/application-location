# OutilsPrêt — Mobile (Flutter)

Phase 0 : squelette technique uniquement. Un seul écran, qui appelle
`GET /health` sur l'API locale et affiche le résultat.

Cible V1 : **Android uniquement**.

## Prérequis

- Le backend doit tourner en local (voir `../backend/README.md`,
  `docker compose up` depuis la racine du monorepo).
- Un émulateur Android lancé (ou un appareil physique connecté).

## Lancer l'app

```bash
cd mobile
flutter pub get
flutter run
```

L'app appelle `http://10.0.2.2:8000/health` par défaut — c'est l'alias que
l'émulateur Android utilise pour atteindre le `localhost` de la machine hôte
(voir `lib/core/api_config.dart`). Sur un appareil physique, remplacer cette
URL par l'adresse IP locale de la machine qui fait tourner l'API.

## Analyse statique & tests

```bash
flutter analyze
flutter test
```

## Structure

```
lib/
  core/       # config, client API — code technique transverse
  features/   # un dossier par fonctionnalité (ex. health_check/)
  shared/     # widgets/composants réutilisables entre features (vide en Phase 0)
```
