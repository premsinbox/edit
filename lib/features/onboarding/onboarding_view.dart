import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../splash/bulk_logo_painter.dart';
import 'onboarding_controller.dart';

// ---------------------------------------------------------------------------
// Page content
// ---------------------------------------------------------------------------

class _PageData {
  const _PageData({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.painter,
  });

  final String eyebrow;
  final String title;
  final String body;
  final _IllPainter Function(Animation<double>) painter;
}

final List<_PageData> _pages = [
  _PageData(
    eyebrow: 'CREATE',
    title: 'Create in Bulk',
    body:
        'Create certificates, badges, QR code and barcode sheets in bulk with '
        'just a few taps. Map names and numbers automatically using '
        '{column} placeholders.',
    painter: _CreatePainter.new,
  ),
  _PageData(
    eyebrow: 'CUSTOMIZE',
    title: 'Fine-Tune Every Detail',
    body:
        'Style text, add verified QR codes, and override individual cards as '
        'needed.',
    painter: _CustomizePainter.new,
  ),
  _PageData(
    eyebrow: 'EXPORT',
    title: 'Save & Share in Ultra HD',
    body:
        'High-resolution PDF and image exports. Fast, free, and fully offline.',
    painter: _ExportPainter.new,
  ),
];

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

class OnboardingView extends GetView<OnboardingController> {
  const OnboardingView({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final gradient = dark
        ? const [Color(0xFF0A423B), Color(0xFF04251F)]
        : const [Color(0xFF128C7E), Color(0xFF075E54)];

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: gradient,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: controller.pageController,
                  onPageChanged: controller.onPageChanged,
                  itemCount: _pages.length,
                  itemBuilder: (_, i) => _OnboardPage(index: i),
                ),
              ),
              const _BottomBar(),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardPage extends GetView<OnboardingController> {
  const _OnboardPage({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final d = _pages[index];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(
              () => _Illustration(
                active: controller.page.value == index,
                painterBuilder: d.painter,
              ),
            ),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                d.eyebrow,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: kBrandLight,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              d.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 28,
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            _body(d.body),
          ],
        ),
      ),
    );
  }

  /// Body text; {column}-style placeholders are highlighted.
  Widget _body(String text) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\{[^}]+\}');
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      spans.add(
        TextSpan(
          text: m.group(0),
          style: const TextStyle(
            color: kBrandLight,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));

    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        height: 1.5,
        color: Colors.white.withValues(alpha: 0.78),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom bar: Skip  ·  pager dots  ·  Continue
// ---------------------------------------------------------------------------

class _BottomBar extends GetView<OnboardingController> {
  const _BottomBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Obx(() {
        final i = controller.page.value;
        final last = i == OnboardingController.pageCount - 1;
        return Row(
          children: [
            SizedBox(
              width: 140,
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: last ? 0 : 1,
                  child: IgnorePointer(
                    ignoring: last,
                    child: TextButton(
                      onPressed: controller.skip,
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var k = 0; k < OnboardingController.pageCount; k++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: k == i ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: k == i
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: 140,
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: controller.next,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: kBrandDark,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 14,
                    ),
                  ),
                  child: Text(
                    last ? 'Get Started' : 'Continue',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// Illustration host: replays the animation every time the page becomes active
// ---------------------------------------------------------------------------

const double _kW = 320;
const double _kH = 260;
const double _kIllMs = 1800;

class _Illustration extends StatefulWidget {
  const _Illustration({required this.active, required this.painterBuilder});

  final bool active;
  final _IllPainter Function(Animation<double>) painterBuilder;

  @override
  State<_Illustration> createState() => _IllustrationState();
}

class _IllustrationState extends State<_Illustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _kIllMs.toInt()),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.forward();
  }

  @override
  void didUpdateWidget(covariant _Illustration old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _c.forward(from: 0);
    } else if (!widget.active && old.active) {
      // Reset after the page has swiped away, so it can replay later.
      Future<void>.delayed(const Duration(milliseconds: 450), () {
        if (mounted && !widget.active) _c.value = 0;
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: AspectRatio(
        aspectRatio: _kW / _kH,
        child: RepaintBoundary(
          child: CustomPaint(painter: widget.painterBuilder(_c)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Painter helpers
// ---------------------------------------------------------------------------

double _seg(
  double ms,
  double start,
  double dur, [
  Curve curve = Curves.linear,
]) => BulkLogoPainter.seg(ms, start, dur, curve);

double _pop(double ms, double start, double dur) =>
    _seg(ms, start, dur, Curves.easeOutBack);

/// 0 -> 1 -> 0 pulse inside a time window.
double _window(double ms, double start, double dur) =>
    math.sin(math.pi * _seg(ms, start, dur));

void _scaleAbout(Canvas c, Offset center, double s) {
  c.translate(center.dx, center.dy);
  c.scale(s, s);
  c.translate(-center.dx, -center.dy);
}

void _text(
  Canvas c,
  String s,
  Offset center,
  double size,
  Color color, {
  FontWeight w = FontWeight.w600,
  double alpha = 1,
}) {
  if (alpha <= 0) return;
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: w,
        color: color.withValues(alpha: alpha),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
}

void _dashedRRect(
  Canvas c,
  RRect r,
  Paint p, {
  double dash = 8,
  double gap = 5,
  double draw = 1,
}) {
  if (draw <= 0) return;
  final path = Path()..addRRect(r);
  for (final m in path.computeMetrics()) {
    final limit = m.length * draw;
    var d = 0.0;
    while (d < limit) {
      c.drawPath(m.extractPath(d, math.min(d + dash, limit)), p);
      d += dash + gap;
    }
  }
}

abstract class _IllPainter extends CustomPainter {
  _IllPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  void draw(Canvas c, double ms);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _kW, size.height / _kH);
    draw(canvas, progress.value * _kIllMs);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IllPainter old) => old.progress != progress;
}

// ---------------------------------------------------------------------------
// 1. CREATE: CSV rows feed a template, copies are generated
// ---------------------------------------------------------------------------

class _CreatePainter extends _IllPainter {
  _CreatePainter(super.progress);

  static final RRect _master = RRect.fromRectAndRadius(
    const Rect.fromLTWH(150, 52, 150, 112),
    const Radius.circular(12),
  );

  @override
  void draw(Canvas c, double ms) {
    final base = 0.55 + 0.45 * _seg(ms, 0, 300);

    // Generated copies, behind the master.
    void copy(Color col, double rot, Offset off, double start) {
      if (_seg(ms, start, 550) <= 0) return;
      final p = _pop(ms, start, 550);
      c.save();
      c.translate(225, 108);
      c.rotate(rot * p);
      c.translate(off.dx * p, off.dy * p);
      c.translate(-225, -108);
      c.drawRRect(_master, Paint()..color = col);
      c.restore();
    }

    copy(kBrandLight, -0.13, const Offset(-6, -10), 1350);
    copy(kBrandMid, 0.10, const Offset(6, -6), 1100);

    // CSV table.
    c.save();
    _scaleAbout(c, const Offset(70, 132), 0.9 + 0.1 * _pop(ms, 0, 450));
    final table = RRect.fromRectAndRadius(
      const Rect.fromLTWH(14, 70, 112, 124),
      const Radius.circular(12),
    );
    c.drawRRect(table, Paint()..color = Colors.white.withValues(alpha: base));
    c.save();
    c.clipRRect(table);
    c.drawRect(
      const Rect.fromLTWH(14, 70, 112, 26),
      Paint()..color = kBrandGreen,
    );
    c.restore();
    _text(c, 'Name', const Offset(42, 83), 11, Colors.white, w: FontWeight.w700);
    _text(c, 'ID', const Offset(98, 83), 11, Colors.white, w: FontWeight.w700);
    for (var i = 0; i < 4; i++) {
      final y = 108.0 + i * 20;
      final hl = i == 0
          ? _window(ms, 700, 300)
          : i == 1
          ? _window(ms, 1000, 300)
          : 0.0;
      if (hl > 0) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(20, y - 9, 100, 18),
            const Radius.circular(6),
          ),
          Paint()..color = kBrandLight.withValues(alpha: hl),
        );
      }
      final bar = Paint()..color = const Color(0xFFD5E3DE);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(26, y - 4, 44, 8),
          const Radius.circular(4),
        ),
        bar,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(82, y - 4, 28, 8),
          const Radius.circular(4),
        ),
        bar,
      );
    }
    c.restore();

    // Data dots flying from table rows into the template.
    for (var k = 0; k < 2; k++) {
      final t = _seg(ms, 700.0 + k * 300, 300, Curves.easeInOut);
      if (t <= 0 || t >= 1) continue;
      final from = Offset(122, 108.0 + k * 20);
      final to = const Offset(168, 116);
      final pos = Offset.lerp(from, to, t)!;
      c.drawCircle(pos, 9, Paint()..color = kBrandGreen.withValues(alpha: 0.3));
      c.drawCircle(pos, 5, Paint()..color = kBrandGreen);
    }

    // Master template.
    c.save();
    _scaleAbout(c, const Offset(225, 108), 0.9 + 0.1 * _pop(ms, 0, 600));
    c.drawRRect(_master, Paint()..color = Colors.white.withValues(alpha: base));
    c.save();
    c.clipRRect(_master);
    c.drawRect(
      const Rect.fromLTWH(150, 52, 150, 24),
      Paint()..color = kBrandGreen,
    );
    c.restore();
    for (var i = 0; i < 3; i++) {
      c.drawCircle(
        Offset(163 + i * 11.0, 64),
        3,
        Paint()..color = Colors.white,
      );
    }
    _dashedRRect(
      c,
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(162, 96, 126, 40),
        const Radius.circular(8),
      ),
      Paint()
        ..color = kBrandTeal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
      draw: _seg(ms, 300, 500, Curves.easeInOut),
    );
    _text(
      c,
      '{Name}',
      const Offset(225, 116),
      18,
      kBrandDark,
      alpha: _seg(ms, 700, 300),
    );
    c.restore();
  }
}

// ---------------------------------------------------------------------------
// 2. CUSTOMIZE: style bar, selected {Name} box, verified QR badge
// ---------------------------------------------------------------------------

class _CustomizePainter extends _IllPainter {
  _CustomizePainter(super.progress);

  @override
  void draw(Canvas c, double ms) {
    final base = 0.55 + 0.45 * _seg(ms, 0, 300);

    final card = RRect.fromRectAndRadius(
      const Rect.fromLTWH(40, 66, 200, 146),
      const Radius.circular(14),
    );

    // Tilted second card: "override individual cards".
    final back = _pop(ms, 500, 550);
    if (_seg(ms, 500, 550) > 0) {
      c.save();
      c.translate(140, 139);
      c.rotate(-0.12 * back);
      c.translate(-8 * back, -4 * back);
      c.translate(-140, -139);
      c.drawRRect(card, Paint()..color = kBrandMid);
      c.restore();
    }

    // Main card.
    c.save();
    _scaleAbout(c, const Offset(140, 139), 0.9 + 0.1 * _pop(ms, 0, 600));
    c.drawRRect(card, Paint()..color = Colors.white.withValues(alpha: base));
    c.save();
    c.clipRRect(card);
    c.drawRect(
      const Rect.fromLTWH(40, 66, 200, 28),
      Paint()..color = kBrandGreen,
    );
    c.restore();
    for (var i = 0; i < 3; i++) {
      c.drawCircle(
        Offset(54 + i * 11.0, 80),
        3,
        Paint()..color = Colors.white,
      );
    }

    // Selected {Name} box with handles.
    final boxR = RRect.fromRectAndRadius(
      const Rect.fromLTWH(58, 118, 164, 50),
      const Radius.circular(9),
    );
    _dashedRRect(
      c,
      boxR,
      Paint()
        ..color = kBrandTeal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
      draw: _seg(ms, 250, 450, Curves.easeInOut),
    );
    const corners = [
      Offset(58, 118),
      Offset(222, 118),
      Offset(58, 168),
      Offset(222, 168),
    ];
    for (var i = 0; i < corners.length; i++) {
      final s = _pop(ms, 600 + i * 50, 250);
      if (s <= 0) continue;
      final r = Rect.fromCenter(center: corners[i], width: 10, height: 10);
      c.save();
      _scaleAbout(c, r.center, s);
      c.drawRect(r, Paint()..color = Colors.white);
      c.drawRect(
        r,
        Paint()
          ..color = kBrandTeal
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      c.restore();
    }

    // Text restyles when the style bar is used.
    final sw = _seg(ms, 1000, 300);
    c.save();
    _scaleAbout(c, const Offset(140, 143), 1 + 0.08 * math.sin(math.pi * sw));
    _text(
      c,
      '{Name}',
      const Offset(140, 143),
      26,
      Color.lerp(kBrandDark, kBrandGreen, sw)!,
      w: FontWeight.w700,
      alpha: _seg(ms, 500, 300),
    );
    c.restore();
    c.restore();

    // Style toolbar drops in.
    final tb = _seg(ms, 300, 400, Curves.easeOutCubic);
    if (tb > 0) {
      c.save();
      c.translate(0, -24 * (1 - tb));
      final pill = RRect.fromRectAndRadius(
        const Rect.fromLTWH(60, 16, 160, 34),
        const Radius.circular(17),
      );
      c.drawRRect(
        pill.shift(const Offset(0, 4)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.2 * tb)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      c.drawRRect(pill, Paint()..color = Colors.white.withValues(alpha: tb));
      _text(c, 'Aa', const Offset(84, 33), 15, kBrandDark,
          w: FontWeight.w700, alpha: tb);
      const dotColors = [kBrandDark, kBrandGreen, kBrandMid];
      for (var i = 0; i < 3; i++) {
        c.drawCircle(
          Offset(116 + i * 24.0, 33),
          7,
          Paint()..color = dotColors[i].withValues(alpha: tb),
        );
      }
      final ringX = 116 + 24 * _seg(ms, 800, 200, Curves.easeInOut);
      c.drawCircle(
        Offset(ringX, 33),
        11,
        Paint()
          ..color = kBrandDark.withValues(alpha: tb)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      _text(c, 'B', const Offset(196, 33), 15, kBrandDark,
          w: FontWeight.w900, alpha: tb);
      c.restore();
    }

    _qrBadge(c, ms);
  }

  void _qrBadge(Canvas c, double ms) {
    final p = _pop(ms, 1250, 500);
    if (_seg(ms, 1250, 500) <= 0) return;
    const center = Offset(237, 193);
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(-0.2 * (1 - p));
    c.scale(0.2 + 0.8 * p);
    c.translate(-center.dx, -center.dy);

    final badge = RRect.fromRectAndRadius(
      const Rect.fromLTWH(194, 150, 86, 86),
      const Radius.circular(22),
    );
    c.drawRRect(badge, Paint()..color = kBrandBadge);
    c.drawRRect(
      badge,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );

    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final white = Paint()..color = Colors.white;
    const finders = [Offset(208, 164), Offset(246, 164), Offset(208, 202)];
    for (final o in finders) {
      c.drawRect(Rect.fromLTWH(o.dx, o.dy, 20, 20), line);
      c.drawRect(Rect.fromLTWH(o.dx + 7, o.dy + 7, 6, 6), white);
    }
    for (final o in const [
      Offset(246, 202),
      Offset(257, 202),
      Offset(246, 213),
      Offset(257, 213),
    ]) {
      c.drawRect(Rect.fromLTWH(o.dx, o.dy, 9, 9), white);
    }

    // "Verified" tick.
    final v = _pop(ms, 1650, 350);
    if (v > 0) {
      const vc = Offset(278, 154);
      c.save();
      _scaleAbout(c, vc, v);
      c.drawCircle(vc, 15, Paint()..color = kBrandGreen);
      c.drawCircle(
        vc,
        15,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      final tick = Path()
        ..moveTo(271, 154)
        ..lineTo(276, 159)
        ..lineTo(285, 148);
      final m = tick.computeMetrics().first;
      c.drawPath(
        m.extractPath(0, m.length * _seg(ms, 1700, 250, Curves.easeOut)),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      c.restore();
    }
    c.restore();
  }
}

// ---------------------------------------------------------------------------
// 3. EXPORT: a full sheet, PDF / PNG chips, HD badge, download button
// ---------------------------------------------------------------------------

class _ExportPainter extends _IllPainter {
  _ExportPainter(super.progress);

  @override
  void draw(Canvas c, double ms) {
    final base = 0.55 + 0.45 * _seg(ms, 0, 300);

    // Sheet.
    final sheet = RRect.fromRectAndRadius(
      const Rect.fromLTWH(90, 22, 140, 184),
      const Radius.circular(12),
    );
    c.save();
    _scaleAbout(c, const Offset(160, 114), 0.9 + 0.1 * _pop(ms, 0, 600));
    c.drawRRect(
      sheet.shift(const Offset(0, 8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.2)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    c.drawRRect(sheet, Paint()..color = Colors.white.withValues(alpha: base));

    // 2 x 4 grid of generated certificates.
    for (var i = 0; i < 8; i++) {
      final col = i % 2;
      final row = i ~/ 2;
      final r = Rect.fromLTWH(100 + col * 64.0, 32 + row * 42.0, 56, 36);
      final s = _pop(ms, 250 + i * 80, 320);
      if (s <= 0) continue;
      c.save();
      _scaleAbout(c, r.center, s);
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(5));
      c.drawRRect(rr, Paint()..color = kBrandLight);
      c.save();
      c.clipRRect(rr);
      c.drawRect(
        Rect.fromLTWH(r.left, r.top, r.width, 9),
        Paint()..color = kBrandGreen,
      );
      c.restore();
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(r.center.dx, r.center.dy + 6),
            width: 30,
            height: 6,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = kBrandTeal.withValues(alpha: 0.55),
      );
      c.restore();
    }
    c.restore();

    // PDF / PNG chips.
    _chip(c, ms, 'PDF', const Offset(52, 92), -0.15, kBrandGreen, Colors.white,
        1050);
    _chip(c, ms, 'PNG', const Offset(268, 150), 0.15, Colors.white,
        kBrandDark, 1200);

    // HD badge.
    final hd = _pop(ms, 1000, 400);
    if (hd > 0) {
      const hc = Offset(230, 34);
      c.save();
      _scaleAbout(c, hc, hd);
      c.drawCircle(hc, 21, Paint()..color = kBrandGreen);
      c.drawCircle(
        hc,
        21,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      _text(c, 'HD', hc, 15, Colors.white, w: FontWeight.w800);
      c.restore();
    }

    // Download button with a gentle bob.
    final dl = _pop(ms, 1400, 400);
    if (dl > 0) {
      const dc = Offset(160, 232);
      final bob = ms > 1800 ? 0.0 : 2.5 * math.sin(ms / 110);
      c.save();
      _scaleAbout(c, dc, dl);
      c.drawCircle(dc, 22, Paint()..color = kBrandGreen);
      c.drawCircle(
        dc,
        22,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      final arrow = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      c.drawLine(Offset(160, 222 + bob), Offset(160, 238 + bob), arrow);
      c.drawPath(
        Path()
          ..moveTo(152, 231 + bob)
          ..lineTo(160, 239 + bob)
          ..lineTo(168, 231 + bob),
        arrow,
      );
      c.restore();
    }
  }

  void _chip(
    Canvas c,
    double ms,
    String label,
    Offset center,
    double rot,
    Color fill,
    Color textColor,
    double start,
  ) {
    final p = _pop(ms, start, 400);
    if (p <= 0) return;
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(rot);
    c.scale(p);
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 58, height: 30),
      const Radius.circular(15),
    );
    c.drawRRect(
      r.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.2)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    c.drawRRect(r, Paint()..color = fill);
    _text(c, label, Offset.zero, 13, textColor, w: FontWeight.w800);
    c.restore();
  }
}

