import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// ISO/IEC 7810 ID-1 dimensions, in millimetres.
abstract final class WalletSize {
  static const aspect = 85.60 / 53.98;
  static double radius(double width) => width * 3.18 / 85.60;
  static double depth(double width) => width * .76 / 85.60;
}

enum CardFinish { glossy, metal, matte, satin }

/// A rounded card with two parallel planes, a lit rim and a reflective coating.
/// Positive Z is towards the eye. The face stays a live, accessible Flutter UI.
class WalletSurface extends StatefulWidget {
  const WalletSurface({
    super.key,
    required this.child,
    this.tilt = Offset.zero,
    this.interactive = false,
    this.lift = 0,
    this.stacked = false,
    this.finish = CardFinish.glossy,
  });
  final Widget child;
  final Offset tilt;
  final double lift;
  final bool stacked;
  final CardFinish finish;
  final bool interactive;

  @override
  State<WalletSurface> createState() => _WalletSurfaceState();
}

class _WalletSurfaceState extends State<WalletSurface>
    with SingleTickerProviderStateMixin {
  late final _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
    value: 1,
  );
  Offset _drag = Offset.zero;
  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _move(Offset position, Size size) {
    _settle.stop();
    _settle.value = 0;
    setState(() {
      final x = (2 * position.dx / size.width - 1).clamp(-1.0, 1.0);
      final y = (2 * position.dy / size.height - 1).clamp(-1.0, 1.0);
      _drag = Offset(x * .97, -y * .72) - widget.tilt;
    });
  }

  void _release() => _settle.forward();

  @override
  Widget build(BuildContext context) {
    final reduced = EsokMotion.reduced(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (reduced) return widget.child;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final content = AnimatedBuilder(
          animation: _settle,
          child: RepaintBoundary(child: widget.child),
          builder: (context, child) {
            final tilt =
                widget.tilt +
                _drag * (1 - Curves.easeOutBack.transform(_settle.value));
            final pitch = tilt.dy.clamp(-.80, .80);
            final yaw = tilt.dx.clamp(-1.5707, 1.5707);
            final angle = Offset(yaw, pitch);
            final scale = 1 - .14 * angle.distance;
            final camera = math.max(480.0, size.width * 1.82);
            final matrix = Matrix4.identity()
              ..setEntry(3, 2, -1 / camera)
              ..rotateZ(-.030 * widget.lift)
              ..rotateY(yaw)
              ..rotateX(pitch)
              ..translateByDouble(
                0,
                0,
                WalletSize.depth(size.width) * 1.55 * widget.lift,
                1,
              )
              ..scaleByDouble(scale, scale, 1, 1);
            return CustomPaint(
              painter: _CardRim(matrix, angle, widget.lift, widget.stacked),
              child: Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: CustomPaint(
                  foregroundPainter: _Coating(
                    angle,
                    dark: dark,
                    finish: widget.finish,
                  ),
                  child: WalletTilt(angle: angle, child: child!),
                ),
              ),
            );
          },
        );
        if (!widget.interactive) return content;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (event) => _move(event.localPosition, size),
          onPanUpdate: (event) => _move(event.localPosition, size),
          onPanEnd: (_) => _release(),
          onPanCancel: _release,
          onTapUp: (_) => _release(),
          child: content,
        );
      },
    );
  }
}

class WalletTilt extends InheritedWidget {
  const WalletTilt({super.key, required this.angle, required super.child});
  final Offset angle;
  static Offset of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WalletTilt>()?.angle ??
      Offset.zero;
  @override
  bool updateShouldNotify(WalletTilt old) => angle != old.angle;
}

class _CardRim extends CustomPainter {
  const _CardRim(this.matrix, this.tilt, this.lift, this.stacked);
  final double lift;
  final bool stacked;
  final Matrix4 matrix;
  final Offset tilt;

  // All wallet cards have the same ID-1 proportions. Only the projection
  // changes between frames, so construct the rounded outline once.
  static final _unitOutline = _outline();

  static List<Offset> _outline() {
    final radius = WalletSize.radius(1);
    final x = .5 - radius, y = .5 / WalletSize.aspect - radius;
    return [
      for (final (index, corner) in [
        Offset(x, y),
        Offset(-x, y),
        Offset(-x, -y),
        Offset(x, -y),
      ].indexed)
        for (int i = 0; i <= 8; i++)
          corner + Offset.fromDirection((index + i / 8) * math.pi / 2, radius),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (tilt.distance < .001 && !stacked) return;
    final center = size.center(Offset.zero);
    final m = matrix.storage;
    Offset project(Offset p, double z) {
      final w = m[3] * p.dx + m[7] * p.dy + m[11] * z + m[15];
      return center +
          Offset(
            (m[0] * p.dx + m[4] * p.dy + m[8] * z + m[12]) / w,
            (m[1] * p.dx + m[5] * p.dy + m[9] * z + m[13]) / w,
          );
    }

    final outline = [for (final point in _unitOutline) point * size.width];
    // Exaggerate the bevel for legibility at phone scale. The outline,
    // shadow and face share a camera, even when the card moves off centre.
    final depth =
        WalletSize.depth(size.width) * 3.1; // Visible bevel at phone scale.
    final back = [for (final p in outline) project(p, -depth)];
    final shadow = Path()..addPolygon(back, true);
    final elevation = math.max(lift, tilt.distance.clamp(0.0, 1.0));
    // One soft contact shadow instead of two full-card blur passes.
    canvas.drawShadow(
      shadow.shift(Offset(2 * elevation - tilt.dx * 3, 3 * elevation - 2)),
      Colors.black.withValues(alpha: .48 + .30 * elevation),
      2.5 + 6 * elevation,
      false,
    );
    if (tilt.distance < .001) return;
    final brush = Paint()..isAntiAlias = true;
    canvas.drawPath(shadow, brush..color = const Color(0xff43516a));
    // Project each strip of the extruded rounded perimeter with the same
    // camera as the face. The face occludes the far wall.
    final front = [for (final p in outline) project(p, 0)];
    final seam = Paint()
      ..strokeWidth = .85
      ..color = const Color(0xcce9f3ff);
    final border = Paint()
      ..strokeWidth = .65
      ..color = const Color(0xff637289);
    for (int i = 0; i < outline.length; i++) {
      final j = (i + 1) % outline.length;
      final a = front[i], b = front[j];
      final edge = b - a;
      final depth = back[i] - a;
      if (edge.dx * depth.dy - edge.dy * depth.dx >= 0) continue;
      final diffuse = (.5 + .5 * math.cos(edge.direction + .8)).clamp(0.0, 1.0);
      final tint = Color.lerp(
        const Color(0xff303a52),
        const Color(0xffb2c5dd),
        diffuse,
      )!;
      canvas.drawPath(
        Path()..addPolygon([a, b, back[j], back[i]], true),
        brush..color = tint,
      );
      canvas.drawLine(
        Offset.lerp(a, back[i], .3)!,
        Offset.lerp(b, back[j], .3)!,
        seam,
      );
      canvas.drawLine(back[i], back[j], border);
    }
  }

  @override
  bool shouldRepaint(_CardRim old) =>
      old.tilt != tilt || old.lift != lift || old.stacked != stacked;
}

class _Coating extends CustomPainter {
  const _Coating(this.tilt, {required this.dark, required this.finish});
  final CardFinish finish;
  final bool dark;
  final Offset tilt;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final face = RRect.fromRectAndRadius(
      rect,
      Radius.circular(WalletSize.radius(size.width)),
    );
    // Project the reflected light direction onto the face.
    final nx = math.sin(tilt.dx) * math.cos(tilt.dy);
    final ny = -math.sin(tilt.dy);
    final nz = math.cos(tilt.dx) * math.cos(tilt.dy);
    final rx = 2 * nz * nx, ry = 2 * nz * ny;
    final brush = Paint();
    // Dark mode keeps the ink clear at rest and catches a narrow glint in motion.
    if (!dark || tilt != Offset.zero) {
      final (strength, spread, light) = switch (finish) {
        CardFinish.metal => (1.14, .76, const Color(0xffffe396)),
        CardFinish.glossy => (1.0, 1.0, Colors.white),
        CardFinish.matte => (.30, 2.5, Colors.white),
        CardFinish.satin => (.66, 1.7, const Color(0xffc6ffff)),
      };
      final glint =
          strength *
          (dark
              ? .24 * math.min(1.0, tilt.distance * 3)
              : .065 + .10 * (1 - nz) + .28 * math.min(1.0, tilt.distance * 3));
      final white = light.withValues(alpha: glint);
      final clear = Colors.white.withValues(alpha: 0);
      if (!dark) {
        canvas.drawRRect(
          face,
          brush
            ..shader = RadialGradient(
              center: Alignment(-.72 + rx * 2.3 + ry * .62, -.72 + ry * 2.2),
              radius: 1.18,
              colors: [white, clear],
            ).createShader(rect),
        );
      }
      final shift = .92 + rx * .91 + ry * .19;
      canvas.drawRRect(
        face,
        brush
          ..shader = LinearGradient(
            begin: Alignment(shift - spread, -.92 * spread),
            end: Alignment(shift + spread, .92 * spread),
            colors: [
              clear,
              clear,
              Colors.cyanAccent.withValues(alpha: glint * .26),
              white,
              clear,
              white.withValues(alpha: glint * .38),
              clear,
            ],
            stops: dark
                ? const [0, .36, .425, .47, .495, .51, .59]
                : const [0, .24, .37, .47, .54, .565, .78],
          ).createShader(rect),
      );
    }

    canvas.drawRRect(
      face.deflate(.55),
      brush
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment(-1 + rx, -1 + ry),
          end: const Alignment(.9, 1),
          colors: [
            const Color(0xccffffff),
            const Color(0x12ffffff),
            const Color(0x65ffffff),
            const Color(0x26000000),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Coating old) =>
      old.finish != finish || old.tilt != tilt || old.dark != dark;
}
