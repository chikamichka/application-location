import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';

/// Client minimal pour interroger l'API backend.
///
/// Phase 0 : ne gère que `/health`. Pas de couche service complète,
/// pas de gestion d'erreurs avancée — ça viendra avec les phases
/// suivantes une fois qu'il y aura de la vraie logique métier à appeler.
class HealthApiClient {
  HealthApiClient({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  Future<Map<String, dynamic>> fetchHealth() async {
    final response = await _httpClient.get(
      Uri.parse('${ApiConfig.baseUrl}/health'),
    );

    if (response.statusCode != 200) {
      throw Exception('Appel /health échoué (code ${response.statusCode})');
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}
