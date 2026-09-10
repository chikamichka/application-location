import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'api_config.dart';
import 'token_storage.dart';

/// Erreur "métier" — le backend a répondu avec un statut d'erreur et un
/// message déjà traduit (voir `Accept-Language` dans `_headers`). Les
/// écrans peuvent afficher `message` tel quel, sans re-traduire côté client.
class ApiException implements Exception {
  ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

/// Levée quand l'access token ET le refresh token sont invalides/expirés —
/// le code appelant (AuthSession) doit déconnecter l'utilisateur.
class UnauthenticatedException implements Exception {}

/// Client HTTP central de l'app.
///
/// Décision Phase 3 : le rafraîchissement de l'access token expiré est
/// **transparent** — si une requête échoue en 401, on tente `/auth/refresh`
/// une fois, puis on rejoue la requête originale automatiquement. L'appelant
/// ne voit un échec que si le refresh token est lui aussi invalide. Évite de
/// dupliquer cette logique dans chaque écran.
///
/// Envoie systématiquement `Accept-Language` basé sur la langue courante de
/// l'app — le backend renvoie déjà ses messages d'erreur traduits (voir
/// `app/core/i18n.py` côté API), pas besoin de dupliquer les traductions
/// d'erreurs côté client.
class ApiClient {
  ApiClient({
    http.Client? httpClient,
    TokenStorage? tokenStorage,
    required String Function() languageCodeProvider,
  })  : _httpClient = httpClient ?? http.Client(),
        _tokenStorage = tokenStorage ?? TokenStorage(),
        _languageCodeProvider = languageCodeProvider;

  final http.Client _httpClient;
  final TokenStorage _tokenStorage;
  final String Function() _languageCodeProvider;

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final normalizedQuery = query?.map((key, value) => MapEntry(key, value.toString()));
    return Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: normalizedQuery);
  }

  Future<Map<String, String>> _headers({required bool withAuth, required bool hasBody}) async {
    final headers = <String, String>{'Accept-Language': _languageCodeProvider()};
    if (hasBody) headers['Content-Type'] = 'application/json';
    if (withAuth) {
      final token = await _tokenStorage.readAccessToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query, bool withAuth = true}) {
    return _send('GET', path, query: query, withAuth: withAuth);
  }

  Future<dynamic> post(String path, {Object? body, bool withAuth = true}) {
    return _send('POST', path, body: body, withAuth: withAuth);
  }

  Future<dynamic> patch(String path, {Object? body, bool withAuth = true}) {
    return _send('PATCH', path, body: body, withAuth: withAuth);
  }

  Future<dynamic> delete(String path, {bool withAuth = true}) {
    return _send('DELETE', path, withAuth: withAuth);
  }

  /// Upload multipart (photos) — même logique de rafraîchissement
  /// automatique sur 401 que `_send`, dupliquée ici car `http.MultipartRequest`
  /// ne s'intègre pas au même chemin de code que les requêtes JSON.
  Future<dynamic> postMultipart(
    String path, {
    required String fieldName,
    required List<int> bytes,
    required String filename,
    String? contentType,
    bool isRetryAfterRefresh = false,
  }) async {
    final uri = _uri(path);
    final headers = await _headers(withAuth: true, hasBody: false);

    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(headers)
      ..files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          bytes,
          filename: filename,
          contentType: MediaType.parse(contentType ?? 'application/octet-stream'),
        ),
      );

    final streamedResponse = await _httpClient.send(request);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 401 && !isRetryAfterRefresh) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        return postMultipart(
          path,
          fieldName: fieldName,
          bytes: bytes,
          filename: filename,
          contentType: contentType,
          isRetryAfterRefresh: true,
        );
      }
      await _tokenStorage.clear();
      throw UnauthenticatedException();
    }

    return _decodeOrThrow(response);
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    required bool withAuth,
    bool isRetryAfterRefresh = false,
  }) async {
    final uri = _uri(path, query);
    final headers = await _headers(withAuth: withAuth, hasBody: body != null);
    final encodedBody = body == null ? null : json.encode(body);

    http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await _httpClient.get(uri, headers: headers);
        case 'POST':
          response = await _httpClient.post(uri, headers: headers, body: encodedBody);
        case 'PATCH':
          response = await _httpClient.patch(uri, headers: headers, body: encodedBody);
        case 'DELETE':
          response = await _httpClient.delete(uri, headers: headers);
        default:
          throw ArgumentError('Méthode HTTP non supportée : $method');
      }
    } on ArgumentError {
      rethrow;
    } catch (_) {
      throw ApiException(0, 'common.error_network');
    }

    if (response.statusCode == 401 && withAuth && !isRetryAfterRefresh) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        return _send(
          method,
          path,
          query: query,
          body: body,
          withAuth: withAuth,
          isRetryAfterRefresh: true,
        );
      }
      await _tokenStorage.clear();
      throw UnauthenticatedException();
    }

    return _decodeOrThrow(response);
  }

  dynamic _decodeOrThrow(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return json.decode(utf8.decode(response.bodyBytes));
    }

    String message = 'common.error_generic';
    try {
      final decoded = json.decode(utf8.decode(response.bodyBytes));
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      }
    } catch (_) {
      // Corps non-JSON (ex. erreur 502 brute) — on garde le message générique.
    }
    throw ApiException(response.statusCode, message);
  }

  Future<bool> _tryRefresh() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    if (refreshToken == null) return false;

    try {
      final response = await _httpClient.post(
        _uri('/auth/refresh'),
        headers: {
          'Content-Type': 'application/json',
          'Accept-Language': _languageCodeProvider(),
        },
        body: json.encode({'refresh_token': refreshToken}),
      );
      if (response.statusCode != 200) return false;
      final decoded = json.decode(utf8.decode(response.bodyBytes));
      await _tokenStorage.saveAccessToken(decoded['access_token'] as String);
      return true;
    } catch (_) {
      return false;
    }
  }
}
