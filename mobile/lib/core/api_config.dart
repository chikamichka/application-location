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
}
