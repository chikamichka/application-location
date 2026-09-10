import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/translation_extension.dart';

/// Ouvre l'URL Stripe Identity (vérification hébergée par Stripe) dans une
/// webview. Le backend ne configure pas de `return_url` (voir
/// app/api/kyc.py), donc pas de redirection détectable automatiquement à la
/// fin du flux — l'utilisateur ferme lui-même via le bouton "Terminé" une
/// fois la vérification soumise côté Stripe. Le statut réel (`identity_status`)
/// se met à jour de façon asynchrone via le webhook backend ; on rafraîchit
/// simplement le profil au retour, qui peut donc encore afficher "pending"
/// quelques instants si le webhook n'est pas encore arrivé — comportement
/// normal, pas un bug.
class KycWebviewScreen extends StatefulWidget {
  const KycWebviewScreen({super.key, required this.url});

  final String url;

  @override
  State<KycWebviewScreen> createState() => _KycWebviewScreenState();
}

class _KycWebviewScreenState extends State<KycWebviewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() => _isLoading = true),
          onPageFinished: (_) => setState(() => _isLoading = false),
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('kyc.webview_title')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              context.tr('kyc.done_button'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
