import 'dart:async';

import 'package:flutter/widgets.dart';

typedef HdrLayout = ({Rect bounds, BoxFit fit});

extension HdrLayoutArguments on HdrLayout {
  Map<String, String> arguments(int handle) => {
    'handle': handle.toString(),
    'left': bounds.left.toInt().toString(),
    'top': bounds.top.toInt().toString(),
    'width': bounds.width.toInt().toString(),
    'height': bounds.height.toInt().toString(),
  };
}

/// A transparent opening in Flutter's UI plane. Report painted geometry so
/// moving a player without changing its layout constraints also moves video.
class HdrViewport extends StatefulWidget {
  const HdrViewport({
    super.key,
    required this.fit,
    required this.onLayout,
    required this.child,
  });

  final BoxFit fit;
  final Future<void> Function(HdrLayout layout, bool fitChanged) onLayout;
  final Widget child;

  @override
  State<HdrViewport> createState() => _HdrViewportState();
}

class _HdrViewportState extends State<HdrViewport> {
  HdrLayout? _applied;
  HdrLayout? _pending;
  bool _busy = false;
  bool _scheduled = false;

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox;
      if (!box.attached || !box.hasSize || box.size.isEmpty) return;
      final dpr = View.of(context).devicePixelRatio;
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      if (!rect.isFinite) return;
      final bounds = Rect.fromLTRB(
        (rect.left * dpr).roundToDouble(),
        (rect.top * dpr).roundToDouble(),
        (rect.right * dpr).roundToDouble(),
        (rect.bottom * dpr).roundToDouble(),
      );
      if (bounds.isEmpty) return;
      // Always replace the pending value, even when returning to the last
      // applied position while a different update is still in flight.
      _pending = (bounds: bounds, fit: widget.fit);
      if (!_busy) unawaited(_flush());
    });
  }

  Future<void> _flush() async {
    _busy = true;
    try {
      while (mounted && _pending != null) {
        final layout = _pending!;
        _pending = null;
        if (layout == _applied) continue;
        try {
          await widget.onLayout(layout, layout.fit != _applied?.fit);
          _applied = layout;
        } catch (error) {
          if (mounted) debugPrint('HDR layout update failed: $error');
        }
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    MediaQuery.devicePixelRatioOf(context);
    _schedule();
    return CustomPaint(painter: _Opening(_schedule), child: widget.child);
  }
}

class _Opening extends CustomPainter {
  const _Opening(this.onPaint);
  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..blendMode = BlendMode.clear);
    onPaint();
  }

  @override
  bool shouldRepaint(_Opening oldDelegate) => oldDelegate.onPaint != onPaint;
}
