import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth_session.dart';
import '../../shared/widgets/home_shell.dart';
import '../../shared/widgets/splash_screen.dart';
import '../auth/login_screen.dart';

/// Bascule entre l'écran de connexion et l'app une fois authentifié.
/// Écoute `AuthSession` — toute déconnexion (manuelle ou via un refresh
/// token expiré côté `ApiClient`) ramène automatiquement ici vers le login.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authSession = context.watch<AuthSession>();

    switch (authSession.status) {
      case AuthStatus.unknown:
        return const SplashScreen();
      case AuthStatus.unauthenticated:
        return const LoginScreen();
      case AuthStatus.authenticated:
        return const HomeShell();
    }
  }
}
