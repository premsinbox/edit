import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:bulk_certificate_editor/routes/app_routes.dart';
import 'package:bulk_certificate_editor/routes/app_pages.dart';
import 'package:bulk_certificate_editor/features/splash/bulk_logo_painter.dart';
import 'package:bulk_certificate_editor/features/splash/splash_controller.dart';
import 'package:bulk_certificate_editor/features/splash/splash_view.dart';

void main() {
  group('Splash feature', () {
    test('routes and pages have splash as first entry', () {
      expect(AppRoutes.splash, '/splash');
      expect(AppRoutes.dashboard, '/dashboard');
      expect(AppPages.pages.first.name, AppRoutes.splash);
      expect(AppPages.pages.first.transition, Transition.fadeIn);
    });

    test('BulkLogoPainter.seg computes progress correctly', () {
      expect(BulkLogoPainter.seg(0, 100, 500), 0.0);
      expect(BulkLogoPainter.seg(100, 100, 500), 0.0);
      expect(BulkLogoPainter.seg(350, 100, 500), 0.5);
      expect(BulkLogoPainter.seg(600, 100, 500), 1.0);
      expect(BulkLogoPainter.seg(1000, 100, 500), 1.0);
    });

    test('SplashBinding registers SplashController', () {
      Get.testMode = true;
      final binding = SplashBinding();
      binding.dependencies();
      expect(Get.isRegistered<SplashController>(), isTrue);
      Get.reset();
    });

    test('SplashView can be constructed', () {
      const view = SplashView();
      expect(view, isA<SplashView>());
    });
  });
}
