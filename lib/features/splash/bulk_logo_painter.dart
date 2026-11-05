import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Total length of the splash animation in milliseconds.
const int kSplashMs = 4200;

const Color kBrandGreen = Color(0xFF25D366);
const Color kBrandTeal = Color(0xFF128C7E);
const Color kBrandDark = Color(0xFF075E54);
const Color kBrandMid = Color(0xFF6FD6A2);
const Color kBrandLight = Color(0xFFD9FDD3);
const Color kBrandBadge = Color(0xFF0A423B);

// ---------------------------------------------------------------------------
// Geometry, copied 1:1 from Frame.svg (512 x 512 design space).
// ---------------------------------------------------------------------------

/// Back-most generated copy (light mint).
final Path _card1 = Path()
  ..moveTo(351.513, 69.3951)
  ..lineTo(86.2142, 101.209)
  ..cubicTo(70.3741, 103.109, 59.1166, 117.852, 61.0698, 134.14)
  ..lineTo(84.9416, 333.209)
  ..cubicTo(86.8948, 349.497, 101.319, 361.161, 117.159, 359.262)
  ..lineTo(382.458, 327.448)
  ..cubicTo(398.298, 325.548, 409.556, 310.805, 407.602, 294.517)
  ..lineTo(383.73, 95.4475)
  ..cubicTo(381.777, 79.1597, 367.353, 67.4956, 351.513, 69.3951)
  ..close();

/// Second generated copy (mid green).
final Path _card2 = Path()
  ..moveTo(325.379, 165.074)
  ..lineTo(56.0555, 206.646)
  ..cubicTo(39.9751, 209.128, 28.7938, 223.154, 31.0812, 237.972)
  ..lineTo(59.0378, 419.086)
  ..cubicTo(61.3252, 433.905, 76.2152, 443.905, 92.2955, 441.423)
  ..lineTo(361.619, 399.851)
  ..cubicTo(377.699, 397.368, 388.88, 383.343, 386.593, 368.525)
  ..lineTo(358.636, 187.411)
  ..cubicTo(356.349, 172.592, 341.459, 162.592, 325.379, 165.074)
  ..close();

const Offset _card1Center = Offset(234.3, 214.3);
const Offset _card2Center = Offset(208.8, 303.2);
const double _card1Tilt = 0.1187; // rad, ~6.8 deg
const double _card2Tilt = 0.1529; // rad, ~8.8 deg

/// Master certificate.
final RRect _master = RRect.fromLTRBR(
  33,
  109.422,
  402.468,
  404.996,
  const Radius.circular(32.8),
);
const Offset _masterCenter = Offset(217.734, 257.209);

/// Dashed {Name} placeholder box and its four handles.
final RRect _box = RRect.fromLTRBR(
  65.84,
  214.99,
  369.63,
  324.78,
  const Radius.circular(16),
);
const List<Offset> _handleOrigins = [
  Offset(53.5215, 202.316),
  Offset(357.305, 202.316),
  Offset(53.5215, 312.109),
  Offset(357.305, 312.109),
];
const double _handleW = 24.631;
const double _handleH = 25.335;

/// QR badge.
final RRect _badge = RRect.fromLTRBR(
  328.576,
  289.234,
  476.133,
  441.71,
  const Radius.circular(38),
);
const Offset _badgeCenter = Offset(402.35, 365.47);
const List<Offset> _finderOrigins = [
  Offset(361.773, 322.426),
  Offset(417.07, 322.426),
  Offset(361.773, 377.293),
];
const double _finderSize = 32.92;
const List<Offset> _finderDots = [
  Offset(372.52, 332.77),
  Offset(427.385, 332.77),
  Offset(372.52, 387.637),
];
const double _finderDotSize = 10.973;
const List<Offset> _qrBlocks = [
  Offset(413.213, 373.863),
  Offset(436.359, 373.863),
  Offset(413.213, 397.012),
  Offset(436.359, 397.012),
];
const double _qrBlockSize = 16.717;

/// What the template box shows over time: the placeholder, then CSV rows
/// flowing through it, then back to the placeholder.
const String _kQrGlyph = '@qr';
const String _kBarcodeGlyph = '@barcode';
const List<String> _labels = [
  '{Name}',
  'ID1',
  'ID2',
  'ID3',
  _kQrGlyph,
  _kBarcodeGlyph,
  '{Name}',
];
// Fast cadence: a new item every 160 ms.
const List<double> _labelAt = [1300, 1500, 1660, 1820, 1980, 2140, 2300];

/// Bulk Image logo + splash animation.
///
/// Story (4.2 s):
///   0.00  master certificate lands, header band wipes in
///   0.80  dashed {Name} box draws itself, handles pop
///   1.30  CSV rows flow through the box; every row "prints" a copy that
///         slides out from behind the master (the two back cards)
///   2.30  QR / barcode data is stamped: the QR badge pops and draws itself
///   3.00  soft ripple, final settle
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

  static final Map<String, TextPainter> _textCache = {};

  static TextPainter _textFor(String s) {
    return _textCache.putIfAbsent(
      s,
      () => TextPainter(
        text: TextSpan(
          text: s,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 64,
            fontWeight: FontWeight.w600,
            color: kBrandDark,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ms = progress.value * kSplashMs;

    canvas.save();
    canvas.scale(size.width / 512, size.height / 512);

    _ripple(canvas, ms);

    // Generated copies slide out from behind the master, one per CSV row.
    _copy(canvas, _card1, kBrandLight, _card1Center, _card1Tilt, 1660, ms);
    _copy(canvas, _card2, kBrandMid, _card2Center, _card2Tilt, 1500, ms);

    _masterBody(canvas, ms);
    _placeholderBox(canvas, ms);
    _labelsLayer(canvas, ms);
    _qrBadge(canvas, ms);

    canvas.restore();
  }

  // ---- layers -------------------------------------------------------------

  void _ripple(Canvas c, double ms) {
    final r = seg(ms, 3000, 900, Curves.easeOut);
    if (r <= 0 || r >= 1) return;
    c.drawCircle(
      const Offset(256, 256),
      235 + 90 * r,
      Paint()
        ..color = kBrandGreen.withValues(alpha: 0.4 * (1 - r))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
  }

  void _copy(
    Canvas c,
    Path path,
    Color color,
    Offset center,
    double tilt,
    double start,
    double ms,
  ) {
    if (seg(ms, start, 650) <= 0) return;
    final p = seg(ms, start, 650, Curves.easeOutBack);
    final k = 1 - p;
    final to = _masterCenter - center;

    c.save();
    c.translate(center.dx + to.dx * k, center.dy + to.dy * k);
    c.rotate(tilt * k);
    final s = 0.88 + 0.12 * p;
    c.scale(s, s);
    c.translate(-center.dx, -center.dy);
    c.drawPath(
      path.shift(const Offset(0, 8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    c.drawPath(path, Paint()..color = color);
    c.restore();
  }

  void _masterBody(Canvas c, double ms) {
    // Already visible on the very first frame (no empty screen), then it
    // springs to full size.
    final a = 0.5 + 0.5 * seg(ms, 0, 200);
    final pop = seg(ms, 0, 650, Curves.easeOutBack);
    final rise = seg(ms, 0, 650, Curves.easeOutCubic);

    c.save();
    c.translate(0, 24 * (1 - rise));
    _scaleAbout(c, _masterCenter, 0.88 + 0.12 * pop);

    c.drawRRect(
      _master.shift(const Offset(0, 10)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    c.drawRRect(_master, Paint()..color = Colors.white.withValues(alpha: a));

    // Header band wipes in from the left.
    final w = 369.468 * seg(ms, 100, 500, Curves.easeInOutCubic);
    if (w > 0) {
      c.save();
      c.clipRRect(_master);
      c.drawRect(
        Rect.fromLTWH(33, 109.422, w, 67.56),
        Paint()..color = kBrandGreen,
      );
      c.restore();
    }

    // Three window dots pop one by one.
    for (var i = 0; i < 3; i++) {
      final s = seg(ms, 350 + i * 90, 260, Curves.easeOutBack);
      if (s <= 0) continue;
      final center = Offset(69.947 + i * 28.738, 143.211);
      c.save();
      _scaleAbout(c, center, s);
      c.drawCircle(center, 8.3, Paint()..color = Colors.white);
      c.restore();
    }

    c.restore();
  }

  void _placeholderBox(Canvas c, double ms) {
    // Dashed border draws itself like a pen.
    final draw = seg(ms, 600, 600, Curves.easeInOutCubic);
    if (draw > 0) {
      final stroke = Paint()
        ..color = kBrandTeal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.88;
      final path = Path()..addRRect(_box);
      for (final m in path.computeMetrics()) {
        final limit = m.length * draw;
        var d = 0.0;
        while (d < limit) {
          c.drawPath(m.extractPath(d, math.min(d + 20.5, limit)), stroke);
          d += 32.8;
        }
      }
    }

    // Corner handles pop in.
    for (var i = 0; i < _handleOrigins.length; i++) {
      final s = seg(ms, 1000 + i * 60, 260, Curves.easeOutBack);
      if (s <= 0) continue;
      final o = _handleOrigins[i];
      final r = Rect.fromLTWH(o.dx, o.dy, _handleW, _handleH);
      c.save();
      _scaleAbout(c, r.center, s);
      c.drawRect(r, Paint()..color = Colors.white);
      c.drawRect(
        r,
        Paint()
          ..color = kBrandTeal
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7,
      );
      c.restore();
    }
  }

  /// Text inside the box: slot-machine style slide between labels.
  void _labelsLayer(Canvas c, double ms) {
    if (ms < _labelAt.first) return;
    final clip = Rect.fromLTRB(76, 224, 359, 315);
    final center = _box.outerRect.center;

    c.save();
    c.clipRect(clip);
    for (var i = 0; i < _labels.length; i++) {
      final e = seg(ms, _labelAt[i], 150, Curves.easeOutCubic);
      final x = i < _labels.length - 1
          ? seg(ms, _labelAt[i + 1], 150, Curves.easeInCubic)
          : 0.0;
      final a = e * (1 - x);
      if (a <= 0) continue;
      final dy = 36 * (1 - e) - 36 * x;

      c.saveLayer(clip, Paint()..color = Color.fromRGBO(0, 0, 0, a));
      c.translate(center.dx, center.dy + dy);
      final label = _labels[i];
      if (label == _kQrGlyph) {
        _miniQr(c);
      } else if (label == _kBarcodeGlyph) {
        _miniBarcode(c);
      } else {
        final tp = _textFor(label);
        c.scale(math.min(1.0, 250 / tp.width));
        tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      }
      c.restore();
    }
    c.restore();
  }

  static const List<String> _qrRows = [
    '###.#.###',
    '#.#...#.#',
    '###.#.###',
    '....#....',
    '#.#.#.#.#',
    '...#.#...',
    '###.#.#.#',
    '#.#..#.#.',
    '###.#.###',
  ];

  /// Small QR pattern, centred on the origin.
  void _miniQr(Canvas c) {
    const cell = 8.0;
    const n = 9;
    final paint = Paint()..color = kBrandDark;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (_qrRows[y][x] != '#') continue;
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              (x - n / 2) * cell,
              (y - n / 2) * cell,
              cell - 0.8,
              cell - 0.8,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
    }
  }

  static const List<double> _bars = [
    5, 3, 8, 3, 5, 3, 3, 8, 5, 3, 8, 3, //
    5, 5, 3, 8, 3, 5, 8, 3, 5, 3, 8,
  ];

  /// Small barcode, centred on the origin.
  void _miniBarcode(Canvas c) {
    const gap = 5.0;
    final paint = Paint()..color = kBrandDark;
    var total = gap * (_bars.length - 1);
    for (final w in _bars) {
      total += w;
    }
    var x = -total / 2;
    for (final w in _bars) {
      c.drawRect(Rect.fromLTWH(x, -33, w, 66), paint);
      x += w + gap;
    }
  }

  void _qrBadge(Canvas c, double ms) {
    const start = 2300.0;
    final a = seg(ms, start, 150);
    if (a <= 0) return;
    final p = seg(ms, start, 520, Curves.easeOutBack);
    // Little "stamp" pulse once everything has landed.
    final pulse = 1 + 0.05 * math.sin(math.pi * seg(ms, 3200, 450));

    c.save();
    c.translate(_badgeCenter.dx, _badgeCenter.dy);
    c.rotate(-0.2 * (1 - p));
    final s = (0.2 + 0.8 * p) * pulse;
    c.scale(s);
    c.translate(-_badgeCenter.dx, -_badgeCenter.dy);

    c.drawRRect(_badge, Paint()..color = kBrandBadge.withValues(alpha: a));
    c.drawRRect(
      _badge,
      Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11.8,
    );

    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.3155;
    final white = Paint()..color = Colors.white;

    // Finder squares draw themselves.
    for (var i = 0; i < _finderOrigins.length; i++) {
      final t = seg(ms, 2520 + i * 90, 380, Curves.easeOutCubic);
      if (t <= 0) continue;
      final o = _finderOrigins[i];
      final path = Path()
        ..addRect(Rect.fromLTWH(o.dx, o.dy, _finderSize, _finderSize));
      if (t >= 1) {
        c.drawPath(path, line);
      } else {
        for (final m in path.computeMetrics()) {
          c.drawPath(m.extractPath(0, m.length * t), line);
        }
      }
    }

    // Finder centres pop.
    for (var i = 0; i < _finderDots.length; i++) {
      final t = seg(ms, 2800 + i * 70, 220, Curves.easeOutBack);
      if (t <= 0) continue;
      final o = _finderDots[i];
      final r = Rect.fromLTWH(o.dx, o.dy, _finderDotSize, _finderDotSize);
      c.save();
      _scaleAbout(c, r.center, t);
      c.drawRect(r, white);
      c.restore();
    }

    // Data blocks pop.
    for (var i = 0; i < _qrBlocks.length; i++) {
      final t = seg(ms, 2950 + i * 60, 220, Curves.easeOutBack);
      if (t <= 0) continue;
      final o = _qrBlocks[i];
      final r = Rect.fromLTWH(o.dx, o.dy, _qrBlockSize, _qrBlockSize);
      c.save();
      _scaleAbout(c, r.center, t);
      c.drawRect(r, white);
      c.restore();
    }

    c.restore();
  }

  void _scaleAbout(Canvas c, Offset center, double s) {
    c.translate(center.dx, center.dy);
    c.scale(s, s);
    c.translate(-center.dx, -center.dy);
  }

  @override
  bool shouldRepaint(covariant BulkLogoPainter old) => old.progress != progress;
}