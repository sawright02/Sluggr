import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';
import 'card_image.dart';

String cardPath(String cardId) => '/cards/${Uri.encodeComponent(cardId)}';

class CardTile extends StatelessWidget {
  const CardTile({required this.entry, required this.onTap, super.key});

  final CatalogEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CardImage(url: entry.card.imageUrl, width: 40),
      title: Text(entry.card.player),
      subtitle: Text(entry.description),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
