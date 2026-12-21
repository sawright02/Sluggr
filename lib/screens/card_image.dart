import 'package:material_ui/material_ui.dart';

const _shadow = [
  BoxShadow(color: Color(0x38101420), blurRadius: 14, offset: Offset(0, 6)),
];

/// A card's photo, from an eBay listing, cropped to the shape of a card. A
/// placeholder if there is none or it won't load.
class CardImage extends StatelessWidget {
  const CardImage({
    required this.url,
    required this.width,
    this.shadow = false,
    super.key,
  });

  final String? url;
  final double width;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(width: width);
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    final radius = BorderRadius.circular(width < 80 ? 4 : 7);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadow ? _shadow : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: switch (url) {
          final url? => Image.network(
            sizedImageUrl(url, pixels),
            width: width,
            height: width * 7 / 5, // Cards are 2.5 by 3.5 inches.
            fit: BoxFit.cover,
            semanticLabel: 'Card photo',
            frameBuilder: (_, child, frame, _) =>
                frame == null ? placeholder : child,
            errorBuilder: (_, _, _) => placeholder,
          ),
          null => placeholder,
        },
      ),
    );
  }
}

/// A card's whole photo, uncropped, as large as fits [maxWidth] and
/// [maxHeight].
class CardPhoto extends StatelessWidget {
  const CardPhoto({
    required this.url,
    required this.maxWidth,
    required this.maxHeight,
    super.key,
  });

  final String? url;
  final double maxWidth;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(width: maxHeight * 5 / 7);
    final pixels = maxHeight * 5 / 7 * MediaQuery.devicePixelRatioOf(context);
    final radius = BorderRadius.circular(10);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: _shadow),
        child: ClipRRect(
          borderRadius: radius,
          child: switch (url) {
            final url? => Image.network(
              sizedImageUrl(url, pixels),
              fit: BoxFit.contain,
              semanticLabel: 'Card photo',
              frameBuilder: (_, child, frame, _) =>
                  frame == null ? placeholder : child,
              errorBuilder: (_, _, _) => placeholder,
            ),
            null => placeholder,
          },
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: width * 7 / 5,
      color: colors.surfaceContainerHighest,
      child: Icon(
        Icons.image_outlined,
        size: width / 3,
        color: colors.onSurfaceVariant,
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
