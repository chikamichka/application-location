import 'package:flutter/foundation.dart';

import '../features/profile/user_profile.dart';
import 'api_client.dart';
import 'token_storage.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// État d'authentification global — un seul point de vérité pour "l'utilisateur
/// est-il connecté", partagé via Provider avec toute l'app (voir main.dart).
class AuthSession extends ChangeNotifier {
  AuthSession({required ApiClient apiClient, TokenStorage? tokenStorage})
      : _apiClient = apiClient,
        _tokenStorage = tokenStorage ?? TokenStorage();

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  AuthStatus status = AuthStatus.unknown;
  UserProfile? currentUser;

  /// Appelé une fois au démarrage de l'app. S'il existe un token stocké, le
  /// client re-tente silencieusement `/users/me` — `ApiClient` gère déjà le
  /// rafraîchissement automatique si l'access token a expiré entre-temps
  /// (voir api_client.dart), donc l'utilisateur reste connecté après avoir
  /// fermé/rouvert l'app tant que le refresh token (30 jours) est valide.
  Future<void> tryAutoLogin() async {
    final accessToken = await _tokenStorage.readAccessToken();
    if (accessToken == null) {
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }
    try {
      await refreshProfile();
      status = AuthStatus.authenticated;
    } catch (_) {
      await _tokenStorage.clear();
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String city,
    String? phone,
  }) async {
    await _apiClient.post(
      '/auth/register',
      withAuth: false,
      body: {
        'email': email,
        'password': password,
        'first_name': firstName,
        'last_name': lastName,
        'city': city,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      },
    );
  }

  Future<void> login({required String email, required String password}) async {
    final response = await _apiClient.post(
      '/auth/login',
      withAuth: false,
      body: {'email': email, 'password': password},
    );
    await _tokenStorage.saveTokens(
      accessToken: response['access_token'] as String,
      refreshToken: response['refresh_token'] as String,
    );
    await refreshProfile();
    status = AuthStatus.authenticated;
    notifyListeners();
  }

  /// Recharge le profil depuis /users/me — à rappeler après une édition de
  /// profil ou un retour du flux KYC pour rafraîchir `identity_status`.
  Future<void> refreshProfile() async {
    final response = await _apiClient.get('/users/me');
    currentUser = UserProfile.fromJson(response as Map<String, dynamic>);
  }

  /// PATCH /users/me — seuls les champs non-null sont envoyés (édition
  /// partielle, cohérent avec le comportement du backend).
  Future<void> updateProfile({String? firstName, String? lastName, String? city, String? phone}) async {
    final response = await _apiClient.patch(
      '/users/me',
      body: {
        if (firstName != null) 'first_name': firstName,
        if (lastName != null) 'last_name': lastName,
        if (city != null) 'city': city,
        if (phone != null) 'phone': phone,
      },
    );
    currentUser = UserProfile.fromJson(response as Map<String, dynamic>);
    notifyListeners();
  }

  Future<void> logout() async {
    await _tokenStorage.clear();
    currentUser = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
