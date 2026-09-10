import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:outilspret_mobile/core/locale_controller.dart';

/// flutter_secure_storage utilise un canal de plateforme natif
/// (Keychain/Keystore) qui n'existe pas dans l'environnement `flutter test`
/// (pas de vrai appareil ni émulateur) — d'où un `MissingPluginException`
/// si on ne le mocke pas. Pattern standard Flutter pour tester du code qui
/// dépend d'un plugin à canal natif, sans toucher au code de l'app.
const _secureStorageChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storageValues = <String, String>{};

  setUp(() {
    storageValues.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      (MethodCall methodCall) async {
        switch (methodCall.method) {
          case 'read':
            final key = (methodCall.arguments as Map)['key'] as String;
            return storageValues[key];
          case 'write':
            final args = methodCall.arguments as Map;
            storageValues[args['key'] as String] = args['value'] as String;
            return null;
          case 'delete':
            final key = (methodCall.arguments as Map)['key'] as String;
            storageValues.remove(key);
            return null;
          case 'readAll':
            return storageValues;
          default:
            return null;
        }
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _secureStorageChannel,
      null,
    );
  });

  test('tr() renvoie la clé elle-même avant le chargement des traductions', () {
    final controller = LocaleController();
    expect(controller.tr('common.app_name'), 'common.app_name');
  });

  test('tr() renvoie la traduction correcte en français (langue par défaut)', () async {
    final controller = LocaleController();
    await controller.load();
    expect(controller.tr('auth.login_button'), 'Se connecter');
  });

  test("setLocale() bascule vers l'anglais et tr() suit", () async {
    final controller = LocaleController();
    await controller.load();
    await controller.setLocale(const Locale('en'));
    expect(controller.tr('auth.login_button'), 'Log in');
  });

  test('tr() se rabat sur la clé elle-même si le message est introuvable', () async {
    final controller = LocaleController();
    await controller.load();
    expect(controller.tr('clef.qui.nexiste.pas'), 'clef.qui.nexiste.pas');
  });
}
