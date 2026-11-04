import 'package:bulk_certificate_editor/features/ads/ad_config.dart';
import 'package:bulk_certificate_editor/features/ads/ad_policy.dart';
import 'package:bulk_certificate_editor/features/ads/ads_service.dart';
import 'package:bulk_certificate_editor/features/ads/ad_placements.dart';
import 'package:bulk_certificate_editor/core/theme/app_theme.dart';
import 'package:bulk_certificate_editor/core/widgets/bento_widgets.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// Use the SDK's own codec and registry to simulate native callback races.
// ignore: implementation_imports
import 'package:google_mobile_ads/src/ad_instance_manager.dart' as sdk;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 11, 4, 10);
  tearDown(Get.reset);
  test(
    'interstitials skip startup, back, keyboard, background and heavy tasks',
    () {
      final p = AdPolicy();
      expect(p.transition(0, 3, now: now), isFalse);
      expect(p.transition(3, 1, now: now), isFalse);
      expect(p.transition(1, 2, now: now), isFalse);
      expect(p.transition(1, 3, now: now, keyboard: true), isFalse);
      expect(p.transition(1, 3, now: now, busy: true), isFalse);
      expect(p.transition(1, 3, now: now, foreground: false), isFalse);
      expect(p.forwardTransitions, 0);
    },
  );
  test(
    'full screens require three transitions, three minutes and cap at four',
    () {
      final p = AdPolicy();
      expect(p.transition(1, 3, now: now), isFalse);
      expect(p.transition(3, 4, now: now), isFalse);
      expect(p.transition(1, 3, now: now), isTrue);
      p.shown(now);
      for (var i = 0; i < 4; i++) {
        expect(
          p.transition(1, 3, now: now.add(const Duration(minutes: 2))),
          isFalse,
        );
      }
      expect(
        p.transition(1, 3, now: now.add(const Duration(minutes: 3))),
        isTrue,
      );
      p.shown(now.add(const Duration(minutes: 3)));
      for (var batch = 2; batch < 4; batch++) {
        final time = now.add(Duration(minutes: batch * 3));
        expect(p.transition(1, 3, now: time), isFalse);
        expect(p.transition(1, 3, now: time), isFalse);
        expect(p.transition(1, 3, now: time), isTrue);
        p.shown(time);
      }
      for (var i = 0; i < 10; i++) {
        expect(
          p.transition(1, 3, now: now.add(const Duration(hours: 1))),
          isFalse,
        );
      }
      expect(p.fullScreens, 4);
    },
  );
  test('collapsible banners are limited to once per fifteen minutes', () {
    final p = AdPolicy();
    expect(p.takeCollapsible(now), isTrue);
    expect(p.takeCollapsible(now.add(const Duration(minutes: 14))), isFalse);
    expect(p.takeCollapsible(now.add(const Duration(minutes: 15))), isTrue);
  });
  test('inserting sponsored rows retains every real row exactly once', () {
    for (final every in [0, 1, 2, 4, 12]) {
      for (final count in [0, 1, 2, 4, 5, 12, 24, 1001]) {
        final list = AdListIndex(count, every: every);
        final real = [
          for (var i = 0; i < list.count; i++)
            if (!list.isAd(i)) list.dataIndex(i),
        ];
        expect(real, List.generate(count, (i) => i));
        expect(list.count - real.length, every == 0 ? 0 : count ~/ every);
      }
    }
  });
  test(
    'native leases cap memory, suppress hidden placements and throttle retries',
    () {
      final service = Get.put(AdsService());
      expect(service.lease('one'), isFalse);
      service.ready.value = true;
      expect(service.lease('one'), isTrue);
      expect(service.lease('one'), isFalse);
      expect(service.lease('two'), isTrue);
      expect(service.lease('three'), isFalse);
      service.release('one');
      expect(service.lease('one'), isFalse);
      expect(service.lease('three'), isTrue);
      service.release('three');
      service.hidden.add('four');
      expect(service.lease('four'), isFalse);
      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(service.available, isFalse);
      expect(service.lease('five'), isFalse);
      service.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(service.lease('five'), isTrue);
      service.showing.value = true;
      expect(service.available, isFalse);
    },
  );
  test(
    'default development configuration uses only official test ad units',
    () {
      expect(AdConfig.test, isTrue);
      for (final id in [
        AdConfig.banner,
        AdConfig.native,
        AdConfig.interstitial,
      ]) {
        expect(id, startsWith('ca-app-pub-3940256099942544/'));
      }
    },
  );
  testWidgets('offscreen native ads release their slots for the next screen', (
    tester,
  ) async {
    Get.testMode = true;
    sdk.instanceManager = sdk.AdInstanceManager(
      'plugins.flutter.io/google_mobile_ads',
    );
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(sdk.instanceManager.channel, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () =>
          messenger.setMockMethodCallHandler(sdk.instanceManager.channel, null),
    );
    final service = Get.put(AdsService())..ready.value = true;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(
          body: Column(
            children: [
              SponsoredCard(placement: 'first'),
              SponsoredCard(placement: 'second'),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(calls.where((c) => c.method == 'loadNativeAd'), hasLength(2));
    final old = sdk.instanceManager.adFor(0) as NativeAd;
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: SponsoredCard(placement: 'next')),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'loadNativeAd'), hasLength(3));
    expect(sdk.instanceManager.adFor(0), isNull);
    expect(sdk.instanceManager.adFor(1), isNull);
    // A late callback from the hidden route cannot dispose the replacement.
    old.listener.onAdLoaded?.call(old);
    await tester.pump();
    expect(sdk.instanceManager.adFor(2), isNotNull);
    expect(service.lease('available-slot'), isTrue);
    service.release('available-slot');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(sdk.instanceManager.adFor(2), isNull);
    expect(tester.takeException(), isNull);
  });
  testWidgets('ads collapse cleanly when SDK is absent or not ready', (
    tester,
  ) async {
    Future<void> show() => tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [SponsoredCard(placement: 'empty'), AdBannerDock()],
          ),
        ),
      ),
    );
    await show();
    expect(find.text('Advertisement'), findsNothing);
    Get.put(AdsService());
    await tester.pumpWidget(const SizedBox.shrink());
    await show();
    await tester.pump();
    expect(find.text('Advertisement'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'iOS style switch works through both its row and thumb and disables',
    (tester) async {
      var value = false, calls = 0;
      var enabled = true;
      late StateSetter change;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(false),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, set) {
                change = set;
                return AppSwitchTile(
                  value: value,
                  title: const Text('Setting'),
                  onChanged:
                      enabled
                          ? (v) => set(() {
                            value = v;
                            calls++;
                          })
                          : null,
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Setting'));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pumpAndSettle();
      expect(value, isFalse);
      expect(calls, 2);
      change(() => enabled = false);
      await tester.pump();
      await tester.tap(find.text('Setting'));
      await tester.tap(find.byType(CupertinoSwitch));
      expect(calls, 2);
    },
  );
}
