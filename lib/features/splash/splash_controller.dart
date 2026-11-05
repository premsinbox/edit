import 'dart:io';
import 'dart:async';
import '../ads/ads_service.dart';
import '../ads/ad_config.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/utils/font_catalog.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/project_repository.dart';
import '../../data/services/app_settings.dart';
import '../editor/project_flow_controller.dart';
import '../../routes/app_routes.dart';
import 'bulk_logo_painter.dart';

class SplashController extends GetxController
    with GetSingleTickerProviderStateMixin {
  late final AnimationController anim;
  bool _navigated = false;
  Future<void>? _warmUpFuture;
  String? _initError;

  @override
  void onInit() {
    super.onInit();
    anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: kSplashMs),
    );
  }

  @override
  void onReady() {
    super.onReady();
    _run();
  }

  Future<void> _run() async {
    if (isClosed || _navigated) return;

    // 1) Start the animation immediately so the first frames already move.
    final animDone = anim.forward();

    // 2) Start-up work begins a moment later, so opening the database /
    //    loading fonts can't stall the first frames of the animation.
    _warmUpFuture ??= Future<void>.delayed(
      const Duration(milliseconds: 350),
      _warmUp,
    );

    await Future.wait([animDone, _warmUpFuture!]);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _goNext();
  }

  /// Put start-up work here (open the drift database, read settings...).
  Future<void> _warmUp() async {
    try {
      if (!Get.isRegistered<ProjectRepository>()) {
        final root = await Directory(
          p.join((await getApplicationDocumentsDirectory()).path, 'bulk_image'),
        ).create(recursive: true);
        final database = AppDatabase(
          File(p.join(root.path, 'projects.sqlite')),
        );
        Get.put(ProjectRepository(database, root), permanent: true);
        final settings = await AppSettings(root).load();
        Get.put(settings, permanent: true);
        Get.put(ProjectFlowController(), permanent: true);
        await FontCatalog.load();
        if (settings.mode.value != ThemeMode.system) {
          Get.changeThemeMode(settings.mode.value);
        }
      }
    } catch (e) {
      _initError = e.toString();
    }
  }

  /// Tapping the screen skips the animation.
  Future<void> skip() async {
    anim.stop();
    await (_warmUpFuture ??= _warmUp());
    _goNext();
  }

  void _goNext() {
    if (_navigated || isClosed) return;
    _navigated = true;
    if (_initError != null) {
      Get.offAll(
        () => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Bulk Image could not start. Your saved files have not been removed.\n\n$_initError',
              ),
            ),
          ),
        ),
      );
      return;
    }
    final settings =
        Get.isRegistered<AppSettings>() ? Get.find<AppSettings>() : null;
    final nextRoute = (settings != null && !settings.onboardingSeen.value)
        ? AppRoutes.onboarding
        : AppRoutes.dashboard;
    Get.offAllNamed(nextRoute);
    if (AdConfig.enabled && !Get.isRegistered<AdsService>()) {
      final ads = Get.put(AdsService(), permanent: true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(ads.initialize());
      });
    }
  }

  @override
  void onClose() {
    anim.dispose();
    super.onClose();
  }
}