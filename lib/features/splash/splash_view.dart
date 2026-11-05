import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'bulk_logo_painter.dart';
import 'splash_controller.dart';

class SplashBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SplashController>(SplashController.new);
  }
}

class SplashView extends GetView<SplashController> {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    // Deep brand green so the white certificate and light copies stand out.
    final gradient = dark
        ? const [Color(0xFF0A423B), Color(0xFF04251F)]
        : const [Color(0xFF128C7E), Color(0xFF075E54)];

    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: controller.skip,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradient,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 240,
                  height: 240,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: BulkLogoPainter(controller.anim),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _reveal(
                  from: 3000,
                  dur: 600,
                  child: const Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Bulk ',
                          style: TextStyle(color: Colors.white),
                        ),
                        TextSpan(
                          text: 'Image',
                          style: TextStyle(color: kBrandLight),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                _reveal(
                  from: 3300,
                  dur: 600,
                  child: Text(
                    'CERTIFICATES  •  QR  •  BARCODES',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 2,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Fade + slide-up on the shared splash timeline.
  Widget _reveal({
    required double from,
    required double dur,
    required Widget child,
  }) {
    return AnimatedBuilder(
      animation: controller.anim,
      builder: (context, child) {
        final p = BulkLogoPainter.seg(
          controller.anim.value * kSplashMs,
          from,
          dur,
          Curves.easeOut,
        );
        return Opacity(
          opacity: p,
          child: Transform.translate(offset: Offset(0, 14 * (1 - p)), child: child),
        );
      },
      child: child,
    );
  }
}