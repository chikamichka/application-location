/// Configuration de l'API pour l'app mobile.
///
/// Phase 0 : pointe vers l'API FastAPI locale lancée via `docker compose up`.
///
/// Note Android : un émulateur Android ne voit pas `localhost` de la machine
/// hôte directement. `10.0.2.2` est l'alias fourni par l'émulateur Android
/// pour atteindre le `localhost` de la machine hôte. Sur un appareil
/// physique, remplacer par l'adresse IP locale de la machine qui fait
/// tourner l'API (ex. 192.168.x.x), les deux étant sur le même réseau.
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = 'http://10.0.2.2:8000';

  /// Préfixe un chemin relatif renvoyé par l'API (ex. "/media/tools/...")
  /// avec le host courant. Toutes les URLs de photos passent par ici plutôt
  /// que d'être utilisées telles quelles — voir Phase 3 section 4.2 (le
  /// proxy /media existe justement pour que le client n'ait jamais à
  /// connaître un host de stockage séparé).
  static String mediaUrl(String relativePath) => '$baseUrl$relativePath';
}
