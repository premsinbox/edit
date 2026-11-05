import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:bulk_certificate_editor/routes/app_routes.dart';
import 'package:bulk_certificate_editor/routes/app_pages.dart';
import 'package:bulk_certificate_editor/features/onboarding/onboarding_controller.dart';
import 'package:bulk_certificate_editor/features/onboarding/onboarding_view.dart';

void main() {
  group('Onboarding feature', () {
    test('routes and pages include onboarding', () {
      expect(AppRoutes.onboarding, '/onboarding');
      final page = AppPages.pages.firstWhere((p) => p.name == AppRoutes.onboarding);
      expect(page.name, AppRoutes.onboarding);
      expect(page.binding, isA<OnboardingBinding>());
    });

    test('OnboardingBinding registers OnboardingController', () {
      Get.testMode = true;
      final binding = OnboardingBinding();
      binding.dependencies();
      expect(Get.isRegistered<OnboardingController>(), isTrue);
      Get.reset();
    });

    test('OnboardingController page navigation and state', () {
      final controller = OnboardingController();
      expect(controller.page.value, 0);
      expect(controller.isLast, isFalse);

      controller.onPageChanged(1);
      expect(controller.page.value, 1);
      expect(controller.isLast, isFalse);

      controller.onPageChanged(2);
      expect(controller.page.value, 2);
      expect(controller.isLast, isTrue);

      controller.dispose();
    });

    testWidgets('OnboardingView constructs and renders pages', (tester) async {
      Get.testMode = true;
      Get.put(OnboardingController());

      await tester.pumpWidget(
        const GetMaterialApp(
          home: OnboardingView(),
        ),
      );

      expect(find.text('Create in Bulk'), findsOneWidget);
      expect(find.text('CREATE'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);

      Get.reset();
    });
  });
}

