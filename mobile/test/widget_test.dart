import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:outilspret_mobile/core/health_client.dart';
import 'package:outilspret_mobile/features/health_check/health_check_screen.dart';

void main() {
  testWidgets('affiche le résultat de /health une fois la réponse reçue',
      (WidgetTester tester) async {
    final mockClient = MockClient((request) async {
      return http.Response(jsonEncode({'status': 'ok'}), 200);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: HealthCheckScreen(
          apiClient: HealthApiClient(httpClient: mockClient),
        ),
      ),
    );

    // Juste après le premier pump : état de chargement affiché.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();

    // Une fois la réponse (mockée) reçue : le résultat s'affiche.
    expect(find.textContaining('status'), findsOneWidget);
  });
}
