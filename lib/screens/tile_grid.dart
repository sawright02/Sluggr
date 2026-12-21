import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// A scrolling grid whose rows are as tall as their contents, so large text
/// isn't cut off. Fits more columns in wider windows.
class TileGrid extends StatelessWidget {
  const TileGrid({
    required this.itemCount,
    required this.itemBuilder,
    this.minColumns = 2,
    this.tileWidth = 180,
    this.gap = 14,
    this.header,
    this.footer,
    super.key,
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index, double width)
  itemBuilder;
  final int minColumns;

  /// Columns are added while each stays at least this wide.
  final double tileWidth;
  final double gap;
  final Widget? header;
  final Widget? footer;

  static const _padding = 20.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 2 * _padding;
        final columns = max(
          minColumns,
          ((width + gap) / (tileWidth + gap)).floor(),
        );
        final each = (width - gap * (columns - 1)) / columns;
        final rows = (itemCount / columns).ceil();
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(_padding, 0, _padding, 24),
          itemCount: rows + 2,
          itemBuilder: (context, row) {
            if (row == 0) return header ?? const SizedBox.shrink();
            if (row == rows + 1) return footer ?? const SizedBox.shrink();
            final first = (row - 1) * columns;
            return Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: gap,
                children: [
                  for (var i = first; i < min(first + columns, itemCount); i++)
                    SizedBox(width: each, child: itemBuilder(context, i, each)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
