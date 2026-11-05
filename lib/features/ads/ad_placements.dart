import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/bento_widgets.dart';
import 'ads_service.dart';
import 'ad_config.dart';

bool get adPlacementsEnabled =>
    Get.isRegistered<AdsService>() && Get.find<AdsService>().ready.value;

class SponsoredCard extends StatefulWidget {
  const SponsoredCard({super.key, required this.placement});
  final String placement;
  @override
  State<SponsoredCard> createState() => _SponsoredCardState();
}

class _SponsoredCardState extends State<SponsoredCard> {
  NativeAd? ad;
  Timer? retry;
  AdsService? service;
  bool loaded = false, attempted = false, closed = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Get.isRegistered<AdsService>()) return;
    service = Get.find<AdsService>();
  }

  void load() {
    if (attempted ||
        service == null ||
        !service!.available ||
        closed ||
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    if (!service!.lease(widget.placement)) {
      retry ??= Timer(const Duration(seconds: 45), () {
        retry = null;
        if (mounted && !closed) setState(() {});
      });
      return;
    }
    retry?.cancel();
    retry = null;
    attempted = true;
    final colors = Theme.of(context).colorScheme;
    final created =
        ad = NativeAd(
          adUnitId: AdConfig.native,
          request: const AdRequest(nonPersonalizedAds: true),
          nativeTemplateStyle: NativeTemplateStyle(
            templateType: TemplateType.small,
            cornerRadius: 16,
            mainBackgroundColor: colors.surface,
            callToActionTextStyle: NativeTemplateTextStyle(
              textColor: colors.onPrimary,
              backgroundColor: colors.primary,
              style: NativeTemplateFontStyle.bold,
              size: 14,
            ),
            primaryTextStyle: NativeTemplateTextStyle(
              textColor: colors.onSurface,
              style: NativeTemplateFontStyle.bold,
              size: 15,
            ),
            secondaryTextStyle: NativeTemplateTextStyle(
              textColor: colors.onSurfaceVariant,
              size: 13,
            ),
            tertiaryTextStyle: NativeTemplateTextStyle(
              textColor: colors.onSurfaceVariant,
              size: 12,
            ),
          ),
          listener: NativeAdListener(
            onAdLoaded: (loadedAd) {
              if (!mounted || closed || !identical(ad, loadedAd)) {
                AdsService.disposeAd(loadedAd);
                return;
              }
              setState(() => loaded = true);
            },
            onAdFailedToLoad: (failed, _) {
              AdsService.disposeAd(failed);
              if (!identical(ad, failed)) return;
              service?.release(widget.placement);
              if (mounted) setState(() => closed = true);
            },
          ),
        );
    created.load().catchError((_) {
      AdsService.disposeAd(created);
      if (!identical(ad, created)) return;
      service?.release(widget.placement);
      if (mounted) setState(() => closed = true);
    });
  }

  void suspend() {
    retry?.cancel();
    retry = null;
    AdsService.disposeAd(ad);
    ad = null;
    loaded = false;
    attempted = false;
    service?.release(widget.placement);
  }

  void close() {
    service?.hidden.add(widget.placement);
    suspend();
    setState(() => closed = true);
  }

  @override
  void dispose() {
    suspend();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (service == null) return const SizedBox.shrink();
    return Obx(() {
      if (closed ||
          !service!.available ||
          MediaQuery.viewInsetsOf(context).bottom > 0 ||
          ModalRoute.isCurrentOf(context) == false) {
        suspend();
        return const SizedBox.shrink();
      }
      if (!attempted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !closed) load();
        });
      }
      if (!loaded) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: BentoCard(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Ad',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 24, minHeight: 24),
                    tooltip: 'Hide advertisement',
                    onPressed: close,
                    icon: const AppIcon('close', size: 14),
                  ),
                ],
              ),
              SizedBox(height: 90, child: AdWidget(ad: ad!)),
            ],
          ),
        ),
      );
    });
  }
}

class AdBannerDock extends StatefulWidget {
  const AdBannerDock({super.key});
  @override
  State<AdBannerDock> createState() => _AdBannerDockState();
}

class _AdBannerDockState extends State<AdBannerDock> {
  BannerAd? ad;
  AdsService? service;
  AdSize? size;
  bool started = false, loaded = false, closed = false;
  int width = 0, token = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Get.isRegistered<AdsService>()) service = Get.find<AdsService>();
  }

  Future<void> load(int requestedWidth) async {
    if (started ||
        service == null ||
        closed ||
        !service!.available ||
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    started = true;
    width = requestedWidth;
    final request = ++token;
    BannerAd? pending;
    try {
      final measured =
          await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width) ??
              AdSize.banner;
      if (!mounted || request != token) {
        if (request == token) started = false;
        return;
      }
      size = measured;
      final collapse = service!.policy.takeCollapsible(DateTime.now());
      final created =
          pending =
              ad = BannerAd(
                adUnitId: AdConfig.banner,
                size: measured,
                request: AdRequest(
                  nonPersonalizedAds: true,
                  extras: collapse ? {'collapsible': 'bottom'} : null,
                ),
                listener: BannerAdListener(
                  onAdLoaded: (loadedAd) {
                    if (mounted && !closed && request == token) {
                      setState(() => loaded = true);
                    } else {
                      AdsService.disposeAd(loadedAd);
                    }
                  },
                  onAdFailedToLoad: (failed, _) {
                    AdsService.disposeAd(failed);
                    if (mounted && request == token) {
                      setState(() => closed = true);
                    }
                  },
                ),
              );
      await created.load();
    } catch (_) {
      AdsService.disposeAd(pending);
      if (mounted && request == token) setState(() => closed = true);
    }
  }

  void suspend() {
    token++;
    AdsService.disposeAd(ad);
    ad = null;
    size = null;
    loaded = false;
    started = false;
    width = 0;
  }

  @override
  void dispose() {
    token++;
    AdsService.disposeAd(ad);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (service == null) return const SizedBox.shrink();
    return Obx(() {
      if (closed ||
          !service!.available ||
          MediaQuery.viewInsetsOf(context).bottom > 0 ||
          ModalRoute.isCurrentOf(context) == false) {
        if (ad != null || started) suspend();
        return const SizedBox.shrink();
      }
      final available = (MediaQuery.sizeOf(context).width - 48).floor();
      if (available < 300) return const SizedBox.shrink();
      if (width != 0 && available != width) {
        token++;
        AdsService.disposeAd(ad);
        ad = null;
        loaded = false;
        started = false;
        width = 0;
      }
      if (!started) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !closed) unawaited(load(available));
        });
      }
      if (!loaded || ad == null || size == null) return const SizedBox.shrink();
      return SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
                width: 0.5,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color:
                            Theme.of(context).colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Ad',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        AdsService.disposeAd(ad);
                        ad = null;
                        setState(() => closed = true);
                      },
                      child: Icon(
                        Icons.close,
                        size: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 1),
              SizedBox(
                width: size!.width.toDouble(),
                height: size!.height.toDouble(),
                child: AdWidget(ad: ad!),
              ),
            ],
          ),
        ),
      );
    });
  }
}
