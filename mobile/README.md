# OutilsPrêt — Mobile (Flutter)

Phase 3 : app fonctionnelle de bout en bout — inscription, connexion, KYC,
publication d'annonces (photos + disponibilités), recherche.

Cible V1 : **Android uniquement**.

## Prérequis

- Le backend **et** MinIO doivent tourner (`docker compose up` depuis la
  racine du monorepo) — les photos ne s'afficheront pas sinon.
- Un émulateur Android lancé (ou un appareil physique connecté).

## ⚠️ Action manuelle requise avant de lancer l'app — permissions Android

Le dossier `android/` n'existe que sur ta machine (généré par
`flutter create`, jamais livré dans les zips — voir l'incident documenté
dans `STATUT_Phase_3.md`). Je ne peux donc pas éditer son contenu
directement. **Ajoute ces lignes toi-même** dans
`mobile/android/app/src/main/AndroidManifest.xml`, à l'intérieur de la
balise `<manifest>` (avant `<application>`), si elles n'y sont pas déjà :

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

- `INTERNET` : nécessaire pour tous les appels API (généralement déjà
  présent par défaut sur un projet Flutter neuf, mais à vérifier).
- `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` : recherche par rayon
  géographique (écran Recherche, filtre "Autour de moi").

Sans ces lignes, la géolocalisation échouera silencieusement (permission
refusée) — le reste de l'app fonctionne quand même, la recherche par rayon
sera juste indisponible.

## Lancer l'app

```bash
cd mobile
flutter pub get
flutter run
```

## Nouvelles dépendances (Phase 3)

- `flutter_secure_storage` — tokens JWT (Android Keystore, jamais en clair)
- `provider` — state management (auth globale, langue courante)
- `webview_flutter` — flux KYC Stripe Identity
- `image_picker` — sélection de photos depuis la galerie
- `geolocator` — recherche par rayon géographique
- `intl` + `flutter_localizations` — formatage de dates localisé

## i18n

Système maison en JSON plat (`lib/l10n/fr.json`/`en.json`), même convention
que le backend — pas de `gen-l10n` (génération de code non vérifiable sans
SDK Flutter dans l'environnement de build). Bascule de langue accessible
depuis l'onglet Profil.

## Photos — accès via proxy API

Les URLs de photos sont des chemins relatifs (`/media/tools/...`) renvoyés
par le backend, préfixés avec `ApiConfig.baseUrl` côté client (voir
`lib/core/api_config.dart`, méthode `mediaUrl()`). Ça évite tout problème
d'host de stockage injoignable depuis l'émulateur (voir Phase 2/3 pour le
détail du bug que ça corrige).

## Analyse statique & tests

```bash
flutter analyze
flutter test
```

## Structure

```
lib/
  core/       # config, client API, auth globale, i18n — technique transverse
  features/
    auth/     # inscription, connexion, portail d'authentification
    kyc/      # webview Stripe Identity
    profile/  # profil utilisateur
    tools/    # CRUD annonces, photos, disponibilité
    search/   # recherche + fiche annonce détaillée
    health_check/  # vestige Phase 0 (squelette initial), plus utilisé par
                    # main.dart mais laissé en place, toujours fonctionnel
  l10n/       # traductions FR/EN (JSON)
  shared/     # widgets réutilisables (home shell, écran de démarrage)
```
