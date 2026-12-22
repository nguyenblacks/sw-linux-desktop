import 'package:flutter/material.dart';

import 'error_isolation.dart';

class PanelPopover extends StatefulWidget {
  const PanelPopover({
    required this.child,
    required this.builder,
    this.alignRight = false,
    this.onVisibilityChanged,
    super.key,
  });

  final Widget child;
  final Widget Function(BuildContext context, VoidCallback close) builder;
  final bool alignRight;
  final ValueChanged<bool>? onVisibilityChanged;

  static void closeActive() => _PanelPopoverState.closeActive();

  @override
  State<PanelPopover> createState() => _PanelPopoverState();
}

class _PanelPopoverState extends State<PanelPopover> {
  static _PanelPopoverState? _activePopover;

  OverlayEntry? _entry;
  Offset? _anchorTopLeft;
  Size? _anchorSize;

  @override
  void didUpdateWidget(covariant PanelPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _entry?.markNeedsBuild();
      }
    });
  }

  void _toggle() {
    if (_entry == null) {
      _show();
    } else {
      _close();
    }
  }

  void _show() {
    if (_entry != null) {
      return;
    }
    _activePopover?._close();
    final overlay = Overlay.of(context);
    final target = context.findRenderObject();
    final overlayBox = overlay.context.findRenderObject();
    if (target is! RenderBox ||
        overlayBox is! RenderBox ||
        !target.hasSize ||
        !overlayBox.hasSize) {
      return;
    }
    _anchorTopLeft = target.localToGlobal(Offset.zero, ancestor: overlayBox);
    _anchorSize = target.size;
    _entry = OverlayEntry(
      builder: (context) => LayoutBuilder(
        builder: (context, constraints) {
          final anchor = _anchorTopLeft!;
          final size = _anchorSize!;
          final overlayWidth = constraints.maxWidth;
          final overlayHeight = constraints.maxHeight;
          final maxMenuHeight = (anchor.dy - 20).clamp(0.0, overlayHeight);
          final bottom = (overlayHeight - anchor.dy + 10).clamp(
            0.0,
            overlayHeight,
          );
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _close,
                ),
              ),
              Positioned(
                left: widget.alignRight
                    ? null
                    : anchor.dx.clamp(
                        8.0,
                        (overlayWidth - 8).clamp(8.0, overlayWidth),
                      ),
                right: widget.alignRight
                    ? (overlayWidth - anchor.dx - size.width).clamp(
                        8.0,
                        (overlayWidth - 8).clamp(8.0, overlayWidth),
                      )
                    : null,
                bottom: bottom,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: overlayWidth - 16,
                    maxHeight: maxMenuHeight,
                  ),
                  child: SingleChildScrollView(
                    child: IsolatedApplet(
                      name: 'PanelPopoverContent',
                      child: Builder(
                        builder: (context) => widget.builder(context, _close),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
    overlay.insert(_entry!);
    _activePopover = this;
    widget.onVisibilityChanged?.call(true);
  }

  void _close() {
    final entry = _entry;
    if (entry == null) {
      return;
    }
    entry.remove();
    _entry = null;
    _anchorTopLeft = null;
    _anchorSize = null;
    if (identical(_activePopover, this)) {
      _activePopover = null;
    }
    widget.onVisibilityChanged?.call(false);
  }

  static void closeActive() => _activePopover?._close();

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      child: widget.child,
    );
  }
}
