import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Total length of the splash animation in milliseconds.
const int kSplashMs = 4000;

const Color _teal = Color(0xFF007D85);
const Color _green = Color(0xFF3FCBD0);
const Radius _r8 = Radius.circular(8);

const Rect _rPaper3 = Rect.fromLTWH(146, 54, 120, 88);
const Rect _rPaper2 = Rect.fromLTWH(136, 64, 120, 88);
const Rect _rPaper1 = Rect.fromLTWH(126, 74, 120, 88);
const Rect _rFront = Rect.fromLTWH(116, 84, 120, 88);

/// Draws the logo in a 180 x 180 design space (same numbers as the SVG)
/// and animates every part on one timeline driven by [progress] (0..1).
class BulkLogoPainter extends CustomPainter {
  BulkLogoPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  /// 0..1 progress of a segment that starts at [start] ms and lasts [dur] ms.
  static double seg(
    double ms,
    double start,
    double dur, [
    Curve curve = Curves.linear,
  ]) {
    final t = ((ms - start) / dur).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ms = progress.value * kSplashMs;

    canvas.save();
    canvas.scale(size.width / 180, size.height / 180);
    canvas.translate(-100, -20);

    // 1. Teal icon pops in.
    final iconPop = seg(ms, 0, 600, Curves.easeOutBack);
    final iconAlpha = seg(ms, 0, 300);
    canvas.save();
    _scaleAbout(canvas, const Offset(190, 110), 0.55 + 0.45 * iconPop);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(100, 20, 180, 180),
        const Radius.circular(44),
      ),
      Paint()..color = _teal.withValues(alpha: iconAlpha),
    );
    canvas.restore();

    // 2. Back pages slide in one by one, shadows fade in after they land.
    final shadow = seg(ms, 1350, 500);
    _paper(canvas, _rPaper3, const Color(0xFF40A08E), 450, ms);
    _shadow(canvas, _rPaper3, _rPaper2, shadow);
    _paper(canvas, _rPaper2, const Color(0xFF6BB5A8), 620, ms);
    _shadow(canvas, _rPaper2, _rPaper1, shadow);
    _paper(canvas, _rPaper1, const Color(0xFF99CCC3), 790, ms);
    _shadow(canvas, _rPaper1, _rFront, shadow);

    // 3. White front certificate drops in.
    final drop = seg(ms, 1000, 600, Curves.easeOutCubic);
    if (drop > 0) {
      canvas.save();
      canvas.translate(0, -34 * (1 - drop));
      _scaleAbout(canvas, _rFront.center, 0.96 + 0.04 * drop);
      final frontRRect = RRect.fromRectAndRadius(_rFront, _r8);
      canvas.drawRRect(
        frontRRect,
        Paint()..color = Colors.white.withValues(alpha: drop),
      );
      canvas.save();
      canvas.clipRRect(frontRRect);
      canvas.drawRect(
        const Rect.fromLTWH(116, 84, 120, 20),
        Paint()..color = _green.withValues(alpha: drop),
      );
      canvas.restore();
      canvas.restore();
    }

    // 4. Dashed {Name} box with handles.
    final boxAlpha = seg(ms, 1600, 400);
    if (boxAlpha > 0) {
      final stroke =
          Paint()
            ..color = _teal.withValues(alpha: boxAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2;
      final boxPath =
          Path()..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(124, 111, 104, 42),
              const Radius.circular(6),
            ),
          );
      canvas.drawPath(_dashed(boxPath, 6, 3), stroke);
      final fill = Paint()..color = Colors.white.withValues(alpha: boxAlpha);
      final handleStroke =
          Paint()
            ..color = _teal.withValues(alpha: boxAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2;
      for (final o in const [
        Offset(120, 107),
        Offset(224, 107),
        Offset(120, 149),
        Offset(224, 149),
      ]) {
        final r = Rect.fromLTWH(o.dx, o.dy, 8, 8);
        canvas.drawRect(r, fill);
        canvas.drawRect(r, handleStroke);
      }
    }

    // 5. Names flash through the box, then settle on {Name}.
    _text(canvas, 'Priya', _flash(ms, 1800));
    _text(canvas, 'Arun', _flash(ms, 2200));
    _text(canvas, 'Meena', _flash(ms, 2600));
    _text(canvas, '{Name}', seg(ms, 3050, 350));

    // 6. Green tick pops in and draws itself.
    final tickScale = seg(ms, 3350, 500, Curves.easeOutBack);
    if (tickScale > 0) {
      canvas.save();
      _scaleAbout(canvas, const Offset(234, 174), tickScale);
      const c = Offset(234, 174);
      canvas.drawCircle(c, 20, Paint()..color = _green);
      canvas.drawCircle(
        c,
        20,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      final check =
          Path()
            ..moveTo(224.5, 174.5)
            ..lineTo(231, 181)
            ..lineTo(244.5, 166);
      final draw = seg(ms, 3600, 350, Curves.easeOut);
      final metric = check.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * draw),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }

    canvas.restore();
  }

  void _paper(Canvas c, Rect r, Color color, double start, double ms) {
    final p = seg(ms, start, 550, Curves.easeOutCubic);
    if (p <= 0) return;
    final shift = Offset(-46 * (1 - p), 46 * (1 - p));
    c.drawRRect(
      RRect.fromRectAndRadius(r.shift(shift), _r8),
      Paint()..color = color.withValues(alpha: math.min(1.0, p * 2)),
    );
  }

  /// Soft shadow that the page in front casts on [paper], clipped to it.
  void _shadow(Canvas c, Rect paper, Rect front, double alpha) {
    if (alpha <= 0) return;
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(paper, _r8));
    c.drawRRect(
      RRect.fromRectAndRadius(front.shift(const Offset(5, 5)), _r8),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    c.restore();
  }

  double _flash(double ms, double start) {
    final t = (ms - start) / 450;
    if (t <= 0 || t >= 1) return 0;
    if (t < 0.18) return t / 0.18;
    if (t > 0.82) return (1 - t) / 0.18;
    return 1;
  }

  void _text(Canvas c, String s, double alpha) {
    if (alpha <= 0) return;
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 29,
          fontWeight: FontWeight.w500,
          color: _teal.withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(176 - tp.width / 2, 132 - tp.height / 2));
  }

  Path _dashed(Path source, double dash, double gap) {
    final out = Path();
    for (final m in source.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        out.addPath(
          m.extractPath(d, math.min(d + dash, m.length)),
          Offset.zero,
        );
        d += dash + gap;
      }
    }
    return out;
  }

  void _scaleAbout(Canvas c, Offset center, double s) {
    c.translate(center.dx, center.dy);
    c.scale(s, s);
    c.translate(-center.dx, -center.dy);
  }

  @override
  bool shouldRepaint(covariant BulkLogoPainter old) => old.progress != progress;
}
