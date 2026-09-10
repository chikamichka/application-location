import 'package:flutter/material.dart';

/// Affichage d'une photo distante, cohérent partout dans l'app.
///
/// Corrige un rendu "pas terrible" observé avec certains formats/images :
/// - fond neutre derrière l'image (les PNG à zones transparentes ne
///   laissaient auparavant apparaître qu'un blanc/noir brut selon l'écran)
/// - indicateur de progression pendant le chargement (au lieu d'un flash
///   blanc le temps que l'image réseau arrive)
/// - `BoxFit.cover` uniforme (jamais d'image étirée/déformée, quel que
///   soit le ratio largeur/hauteur d'origine)
class NetworkPhoto extends StatelessWidget {
  const NetworkPhoto({super.key, required this.url, this.borderRadius});

  final String url;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget image = Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            value: progress.expectedTotalBytes != null
                ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                : null,
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) => Icon(
        Icons.broken_image_outlined,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );

    image = Container(color: backgroundColor, child: image);

    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }

    return image;
  }
}
