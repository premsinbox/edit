import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_config.dart';
import 'ad_policy.dart';

class AdsService extends GetxService with WidgetsBindingObserver {
  final ready = false.obs,
      showing = false.obs,
      foreground = true.obs,
      privacyRequired = false.obs;
  final policy = AdPolicy();
  final hidden = <String>{};
  final _leases = <String>{};
  final _attempts = <String, DateTime>{};
  bool _started = false, _loading = false;
  InterstitialAd? _interstitial;
  DateTime? _loadedAt, _retryAt;
  Completer<void>? _pending;
  bool get available => ready.value && foreground.value && !showing.value;
  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> initialize() async {
    if (_started || !AdConfig.enabled) return;
    _started = true;
    try {
      if (!AdConfig.test && !await _consent()) return;
      await MobileAds.instance.initialize();
      if (isClosed) return;
      ready.value = true;
      preload();
    } catch (_) {
      if (!isClosed) ready.value = false;
    }
  }

  Future<bool> _consent() async {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) {
            if (!done.isCompleted) done.complete();
          });
        } catch (_) {
          if (!done.isCompleted) done.complete();
        }
      },
      (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future;
    if (isClosed) return false;
    privacyRequired.value =
        await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    return ConsentInformation.instance.canRequestAds();
  }

  Future<void> showPrivacyChoices() async {
    if (AdConfig.test || !privacyRequired.value || showing.value) return;
    await ConsentForm.showPrivacyOptionsForm((_) {});
    if (isClosed) return;
    ready.value = await ConsentInformation.instance.canRequestAds();
    if (!ready.value) {
      disposeAd(_interstitial);
      _interstitial = null;
    }
  }

  bool lease(String placement) {
    final now = DateTime.now();
    if (!available ||
        hidden.contains(placement) ||
        _leases.contains(placement) ||
        _leases.length >= 2) {
      return false;
    }
    final last = _attempts[placement];
    if (last != null && now.difference(last) < const Duration(seconds: 45)) {
      return false;
    }
    _leases.add(placement);
    _attempts[placement] = now;
    if (_attempts.length > 250) _attempts.remove(_attempts.keys.first);
    return true;
  }

  void release(String placement) => _leases.remove(placement);
  void preload() {
    if (!ready.value ||
        isClosed ||
        _loading ||
        _interstitial != null ||
        (_retryAt != null && DateTime.now().isBefore(_retryAt!))) {
      return;
    }
    _loading = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitial,
      request: const AdRequest(nonPersonalizedAds: true),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          if (isClosed || !ready.value) {
            disposeAd(ad);
            return;
          }
          _interstitial = ad;
          _loadedAt = DateTime.now();
        },
        onAdFailedToLoad: (_) {
          _loading = false;
          _retryAt = DateTime.now().add(const Duration(seconds: 60));
        },
      ),
    ).catchError((_) {
      _loading = false;
      _retryAt = DateTime.now().add(const Duration(seconds: 60));
    });
  }

  bool qualifies(
    int from,
    int to, {
    bool keyboard = false,
    bool busy = false,
  }) =>
      available &&
      policy.transition(
        from,
        to,
        now: DateTime.now(),
        keyboard: keyboard,
        busy: busy,
        foreground: foreground.value,
      );
  DateTime? _lastFeatureAd;
  bool _showingFeatureAd = false;

  /// Trigger an ad when user adjusts main features in preview or export.
  Future<void> showFeatureAd() async {
    if (!available || _showingFeatureAd) return;
    final now = DateTime.now();
    if (_lastFeatureAd != null &&
        now.difference(_lastFeatureAd!) < const Duration(seconds: 25)) {
      return;
    }
    _lastFeatureAd = now;
    final ad = _interstitial;
    if (ad == null) {
      preload();
      return;
    }
    _interstitial = null;
    if (_loadedAt == null ||
        now.difference(_loadedAt!) > const Duration(minutes: 50)) {
      disposeAd(ad);
      preload();
      return;
    }
    _showingFeatureAd = true;
    showing.value = true;
    final done = _pending = Completer<void>();
    void finish() {
      disposeAd(ad);
      if (!isClosed) showing.value = false;
      _showingFeatureAd = false;
      if (!done.isCompleted) done.complete();
      _pending = null;
      if (!isClosed) preload();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => policy.shown(DateTime.now()),
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, __) => finish(),
    );
    try {
      await ad.show();
    } catch (_) {
      finish();
    }
    await done.future;
  }

  Future<void> beforeNavigation() async {
    if (!available) return;
    final ad = _interstitial;
    if (ad == null) {
      preload();
      return;
    }
    _interstitial = null;
    if (_loadedAt == null ||
        DateTime.now().difference(_loadedAt!) > const Duration(minutes: 50)) {
      disposeAd(ad);
      preload();
      return;
    }
    final done = _pending = Completer<void>();
    showing.value = true;
    void finish() {
      disposeAd(ad);
      if (!isClosed) showing.value = false;
      if (!done.isCompleted) done.complete();
      _pending = null;
      if (!isClosed) preload();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => policy.shown(DateTime.now()),
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, __) => finish(),
    );
    try {
      await ad.show();
    } catch (_) {
      finish();
    }
    await done.future;
  }

  static void disposeAd(Ad? ad) {
    if (ad != null) unawaited(ad.dispose().catchError((_) {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground.value = state == AppLifecycleState.resumed;
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    disposeAd(_interstitial);
    if (!(_pending?.isCompleted ?? true)) _pending!.complete();
    super.onClose();
  }
}
