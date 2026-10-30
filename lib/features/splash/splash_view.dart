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
    final bg = dark ? const Color(0xFF111B21) : Colors.white;
    final bulk = dark ? const Color(0xFF00A884) : const Color(0xFF008069);
    const image = Color(0xFF25D366);

    return Scaffold(
      backgroundColor: bg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: controller.skip,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 220,
                height: 220,
                child: RepaintBoundary(
                  child: CustomPaint(painter: BulkLogoPainter(controller.anim)),
                ),
              ),
              const SizedBox(height: 18),
              AnimatedBuilder(
                animation: controller.anim,
                builder: (context, child) {
                  final p = BulkLogoPainter.seg(
                    controller.anim.value * kSplashMs,
                    3600,
                    600,
                    Curves.easeOut,
                  );
                  return Opacity(
                    opacity: p,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - p)),
                      child: child,
                    ),
                  );
                },
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: 'Bulk ', style: TextStyle(color: bulk)),
                      const TextSpan(
                        text: 'Image',
                        style: TextStyle(color: image),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 34,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
