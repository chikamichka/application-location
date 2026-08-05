import 'package:flutter/material.dart';

import '../../core/health_client.dart';

/// Écran unique de la Phase 0.
///
/// Objectif unique : prouver que l'app Flutter peut appeler l'API FastAPI
/// locale et afficher le résultat. Rien d'autre côté UI à ce stade
/// (voir "Hors périmètre" du brief Phase 0).
class HealthCheckScreen extends StatefulWidget {
  const HealthCheckScreen({super.key, this.apiClient});

  /// Injectable pour les tests (voir test/widget_test.dart).
  final HealthApiClient? apiClient;

  @override
  State<HealthCheckScreen> createState() => _HealthCheckScreenState();
}

class _HealthCheckScreenState extends State<HealthCheckScreen> {
  late final HealthApiClient _apiClient = widget.apiClient ?? HealthApiClient();
  late Future<Map<String, dynamic>> _healthFuture;

  @override
  void initState() {
    super.initState();
    _healthFuture = _apiClient.fetchHealth();
  }

  void _retry() {
    setState(() {
      _healthFuture = _apiClient.fetchHealth();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OutilsPrêt — Phase 0')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FutureBuilder<Map<String, dynamic>>(
            future: _healthFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Appel de /health en cours…'),
                  ],
                );
              }

              if (snapshot.hasError) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Erreur : ${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(onPressed: _retry, child: const Text('Réessayer')),
                  ],
                );
              }

              final data = snapshot.data!;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle, color: Colors.green, size: 48),
                  const SizedBox(height: 16),
                  Text('Réponse de /health : $data'),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
