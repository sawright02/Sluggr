import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// A row to swipe left on. A short swipe leaves a trash can showing, to tap;
/// a long one asks to delete right away.
class SwipeToDelete extends StatefulWidget {
  const SwipeToDelete({
    required this.label,
    required this.onDelete,
    required this.onDeleted,
    required this.child,
    super.key,
  });

  /// What the trash can does, for screen readers.
  final String label;

  /// Asks the user, then deletes it. Whether it did.
  final Future<bool> Function() onDelete;

  /// Called once the row has closed up, to take it out of the list.
  final VoidCallback onDeleted;

  final Widget child;

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete>
    with TickerProviderStateMixin {
  static const _trashWidth = 80.0;

  /// The share of the row to swipe past to delete without a tap.
  static const _longSwipe = 0.4;

  /// Pixels a second that count as a flick.
  static const _flick = 300.0;

  static const _duration = Duration(milliseconds: 200);

  /// How far the row has moved left, as a share of its width.
  late final _moved = AnimationController(vsync: this, duration: _duration);

  /// The row's height, which closes up once it is deleted.
  late final _height = AnimationController(
    vsync: this,
    duration: _duration,
    value: 1,
  );
  var _width = 1.0;
  var _deleting = false;

  @override
  void dispose() {
    _moved.dispose();
    _height.dispose();
    super.dispose();
  }

  void _close() {
    if (!_deleting && _moved.value > 0) _moved.animateTo(0);
  }

  void _dragged(DragUpdateDetails details) {
    if (!_deleting) _moved.value -= details.primaryDelta! / _width;
  }

  void _released(DragEndDetails details) {
    if (_deleting) return;
    final speed = -details.primaryVelocity!; // Leftward.
    final showing = _moved.value * _width;
    if (speed < -_flick) {
      _close();
    } else if (_moved.value > _longSwipe) {
      _delete(to: 1);
    } else if (speed > _flick || showing > _trashWidth / 2) {
      _moved.animateTo(_trashWidth / _width);
    } else {
      _close();
    }
  }

  /// The row stays moved, by default just past the trash can, until the user
  /// has answered.
  Future<void> _delete({double? to}) async {
    if (_deleting) return;
    _deleting = true;
    _moved.animateTo(to ?? _trashWidth / _width);
    final deleted = await widget.onDelete();
    if (!mounted) return;
    if (deleted) {
      await _height.animateTo(0);
      if (mounted) widget.onDeleted();
    } else {
      _deleting = false;
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizeTransition(
      sizeFactor: _height,
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: widget.label): _delete,
        },
        // Touching anything else, or scrolling, puts the row back.
        child: TapRegion(
          onTapOutside: (_) => _close(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              _width = constraints.maxWidth;
              return GestureDetector(
                onHorizontalDragUpdate: _dragged,
                onHorizontalDragEnd: _released,
                onHorizontalDragCancel: _close,
                child: AnimatedBuilder(
                  animation: _moved,
                  child: widget.child,
                  builder: (context, child) {
                    final showing = _moved.value * _width;
                    return ClipRect(
                      child: Stack(
                        children: [
                          Transform.translate(
                            offset: Offset(-showing, 0),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: showing > 0 ? _close : null,
                              child: IgnorePointer(
                                ignoring: showing > 0,
                                child: child,
                              ),
                            ),
                          ),
                          if (showing > 0)
                            Positioned(
                              top: 0,
                              bottom: 0,
                              right: 0,
                              width: showing,
                              child: Tooltip(
                                message: widget.label,
                                child: Material(
                                  color: colors.error,
                                  child: InkWell(
                                    onTap: _delete,
                                    child: ClipRect(
                                      child: OverflowBox(
                                        alignment: Alignment.centerRight,
                                        minWidth: _trashWidth,
                                        maxWidth: _trashWidth,
                                        child: Icon(
                                          Icons.delete,
                                          color: colors.onError,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
