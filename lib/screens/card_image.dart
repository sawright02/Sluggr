import 'package:material_ui/material_ui.dart';

/// A card's photo, from an eBay listing, or a placeholder if there is none or
/// it won't load.
class CardImage extends StatelessWidget {
  const CardImage({
    required this.url,
    required this.width,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String? url;
  final double width;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = Icon(
      Icons.image_outlined,
      size: width / 2,
      color: colors.onSurfaceVariant,
    );
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        width: width,
        height: width * 7 / 5, // Cards are 2.5 by 3.5 inches.
        color: colors.surfaceContainerHighest,
        child: switch (url) {
          final url? => Image.network(
            sizedImageUrl(url, pixels),
            fit: fit,
            semanticLabel: 'Card photo',
            errorBuilder: (_, _, _) => placeholder,
          ),
          null => placeholder,
        },
      ),
    );
  }
}

/// The smallest version of an eBay image at least [pixels] wide, where eBay
/// marks the size as in `s-l1600.jpg`. Other links are left alone.
String sizedImageUrl(String url, double pixels) {
  const sizes = [140, 225, 300, 500, 960];
  // Sizes measure the longer side, usually the height.
  final needed = pixels * 7 / 5;
  final size = sizes.firstWhere((s) => s >= needed, orElse: () => 1600);
  return url.replaceFirst(RegExp(r'(?<=/s-l)\d+(?=\.\w+$)'), '$size');
}
