import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/app_theme.dart';
import 'core/auth_session.dart';
import 'core/locale_controller.dart';
import 'features/auth/auth_gate.dart';
import 'shared/widgets/splash_screen.dart';

void main() {
  runApp(const OutilsPretApp());
}

class OutilsPretApp extends StatefulWidget {
  const OutilsPretApp({super.key});

  @override
  State<OutilsPretApp> createState() => _OutilsPretAppState();
}

class _OutilsPretAppState extends State<OutilsPretApp> {
  late final LocaleController _localeController;
  late final ApiClient _apiClient;
  late final AuthSession _authSession;

  @override
  void initState() {
    super.initState();
    _localeController = LocaleController();
    _apiClient = ApiClient(languageCodeProvider: () => _localeController.locale.languageCode);
    _authSession = AuthSession(apiClient: _apiClient);

    // Chargement des traductions + vérification du token stocké — pendant
    // ce temps, l'app affiche SplashScreen (voir build() ci-dessous).
    _localeController.load();
    _authSession.tryAutoLogin();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LocaleController>.value(value: _localeController),
        Provider<ApiClient>.value(value: _apiClient),
        ChangeNotifierProvider<AuthSession>.value(value: _authSession),
      ],
      child: Consumer<LocaleController>(
        builder: (context, localeController, _) {
          return MaterialApp(
            title: 'OutilsPrêt',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            locale: localeController.locale,
            supportedLocales: LocaleController.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: localeController.isLoaded ? const AuthGate() : const SplashScreen(),
          );
        },
      ),
    );
  }
}
