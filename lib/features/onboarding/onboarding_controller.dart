import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/services/app_settings.dart';
import '../../routes/app_routes.dart';

class OnboardingBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<OnboardingController>(OnboardingController.new);
  }
}

class OnboardingController extends GetxController {
  static const int pageCount = 3;

  final PageController pageController = PageController();
  final RxInt page = 0.obs;

  bool get isLast => page.value == pageCount - 1;

  void onPageChanged(int i) => page.value = i;

  void next() {
    if (isLast) {
      finish();
      return;
    }
    pageController.nextPage(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void skip() => finish();

  void finish() {
    if (Get.isRegistered<AppSettings>()) {
      Get.find<AppSettings>().setOnboardingSeen(true);
    }
    Get.offAllNamed(AppRoutes.dashboard);
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}

