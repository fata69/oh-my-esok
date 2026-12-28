import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

class RowAction {
  const RowAction(this.title, this.icon, this.run, {this.destructive = false});
  final String title;
  final IconData icon;
  final VoidCallback run;
  final bool destructive;
}

/// Reveal buttons only on a deliberate left swipe. Dragging never executes
/// an action, and screen readers can invoke the same actions without dragging.
class SwipeActions extends StatefulWidget {
  const SwipeActions({
    super.key,
    required this.actions,
    required this.child,
    this.inPager = false,
  });
  final List<RowAction> actions;
  final Widget child;
  final bool inPager;

  @override
  State<SwipeActions> createState() => _SwipeActionsState();
}

class _SwipeActionsState extends State<SwipeActions>
    with SingleTickerProviderStateMixin {
  late final _position = AnimationController(vsync: this);
  double get _width => 48.0 * widget.actions.length;
  bool _open = false;

  void _settle(bool open) {
    if (_open != open) setState(() => _open = open);
    if (!_position.isAnimating && _position.value == (open ? 1 : 0)) return;
    _position.animateTo(
      open ? 1 : 0,
      curve: EsokMotion.settle,
      duration: EsokMotion.reduced(context)
          ? Duration.zero
          : EsokMotion.feedback,
    );
  }

  void _invoke(RowAction action) {
    _settle(false);
    action.run();
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = EsokColors.of(context);
    // Match the PageView threshold so slow swipes reach the row first.
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    final buttons = Material(
      color: colors.control,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final action in widget.actions)
            SizedBox.square(
              dimension: 48,
              child: IconButton(
                tooltip: action.title,
                icon: Icon(action.icon, size: 21),
                color: action.destructive ? colors.destructive : colors.ink,
                onPressed: () => _invoke(action),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      customSemanticsActions: {
        for (final a in widget.actions)
          CustomSemanticsAction(label: a.title): () => _invoke(a),
      },
      child: TapRegion(
        enabled: _open,
        onTapOutside: (_) => _settle(false),
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _RowSwipe: GestureRecognizerFactoryWithHandlers<_RowSwipe>(
              () => _RowSwipe(),
              (drag) {
                drag.gestureSettings = gestureSettings;
                drag.accept = (dx) =>
                    !widget.inPager ||
                    _open ||
                    dx >= (context.size?.width ?? 0) * .58;
                drag.onStart = (_) => _position.stop();
                drag.onUpdate = (event) => _position.value =
                    (_position.value - event.delta.dx / _width).clamp(0.0, 1.0);
                drag.onEnd = (event) {
                  final speed = event.velocity.pixelsPerSecond.dx;
                  _settle(speed.abs() > 350 ? speed < 0 : _position.value > .4);
                };
                drag.onCancel = () => _settle(_open);
              },
            ),
          },
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _position,
              child: widget.child,
              builder: (_, child) => Stack(
                children: [
                  Transform.translate(
                    offset: Offset(-_position.value * _width, 0),
                    child: child,
                  ),
                  if (_open)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _settle(false),
                      ),
                    ),
                  if (_position.value > 0)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: (_position.value - 1) * _width,
                      child: buttons,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RowSwipe extends HorizontalDragGestureRecognizer {
  late bool Function(double dx) accept;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      accept(event.localPosition.dx) && super.isPointerAllowed(event);
}
