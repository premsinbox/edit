import 'dart:io';
import 'package:flutter/foundation.dart';

class AdConfig {
  static const mode = String.fromEnvironment('ADS_MODE', defaultValue: 'test');
  static bool get supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  static bool get test => mode != 'live';
  static String get banner =>
      test
          ? (Platform.isIOS
              ? 'ca-app-pub-3940256099942544/8388050270'
              : 'ca-app-pub-3940256099942544/2014213617')
          : (Platform.isIOS
              ? const String.fromEnvironment('ADMOB_IOS_BANNER')
              : const String.fromEnvironment('ADMOB_ANDROID_BANNER'));
  static String get native =>
      test
          ? (Platform.isIOS
              ? 'ca-app-pub-3940256099942544/3986624511'
              : 'ca-app-pub-3940256099942544/2247696110')
          : (Platform.isIOS
              ? const String.fromEnvironment('ADMOB_IOS_NATIVE')
              : const String.fromEnvironment('ADMOB_ANDROID_NATIVE'));
  static String get interstitial =>
      test
          ? (Platform.isIOS
              ? 'ca-app-pub-3940256099942544/4411468910'
              : 'ca-app-pub-3940256099942544/1033173712')
          : (Platform.isIOS
              ? const String.fromEnvironment('ADMOB_IOS_INTERSTITIAL')
              : const String.fromEnvironment('ADMOB_ANDROID_INTERSTITIAL'));
  static bool get enabled =>
      supported &&
      mode != 'off' &&
      (test ||
          [banner, native, interstitial].every(
            (id) =>
                RegExp(r'^ca-app-pub-\d{16}/\d{10}$').hasMatch(id) &&
                !id.startsWith('ca-app-pub-3940256099942544'),
          ));
}
