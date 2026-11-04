# AdMob integration — November 4, 2026

The app uses the free `google_mobile_ads 9.2.0` package with Google's sample app IDs and sample ad-unit IDs by default. The delivered APK is a **test-ad build**. Project contents, spreadsheet values, filenames and images are never attached to advertising requests. All requests set `nonPersonalizedAds: true`; this does not disable the SDK's network/device diagnostics and ad measurement. The local privacy policy now discloses the SDK.

## Placements and behavior

- Dashboard: a native sponsored card after every four projects, plus an adaptive bottom banner. Google’s collapsible banner behavior is requested at most once per 15 minutes.
- Data: a sponsored card after every twelve rows. Source row indices remain unchanged.
- Code Preview: a sponsored card after every two sheets, or after the only sheet. Certificate Preview has a sponsored card above its grid.
- Completed Export: a sponsored card below Save, Share and the compatible-app shortcuts.
- Full-screen ads: only at natural forward transitions into Preview/Export, after at least three eligible transitions, at least three minutes apart, and at most four impressions per app session. There is no wait for an unloaded ad. Back, startup, keyboard entry and running export/output operations do not qualify.

Cards keep SDK attribution and AdChoices, use themed native templates, and offer Hide. Dashboard banners also offer Hide. No custom full-screen advertisement dialog is used. A maximum of two native cards are allocated at once; offscreen/background/keyboard-obscured cards release their resources. Failed requests collapse without obstructing the workflow. Per-placement retries are throttled, and full-screen loading has backoff. SDK callback failures release the navigation lock.

## Configuration

`ADS_MODE` is a compile-time Dart define. `test` is the default, `off` skips SDK initialization and placements, and `live` requires non-sample ad-unit IDs for the current platform. Desktop targets skip the mobile SDK.

Android live configuration uses the Gradle property `ADMOB_APP_ID` (environment alternative `ORG_GRADLE_PROJECT_ADMOB_APP_ID`) and Dart defines `ADMOB_ANDROID_BANNER`, `ADMOB_ANDROID_NATIVE`, `ADMOB_ANDROID_INTERSTITIAL`. iOS uses its own app ID in `ios/Runner/Info.plist`, with `ADMOB_IOS_BANNER`, `ADMOB_IOS_NATIVE`, `ADMOB_IOS_INTERSTITIAL` defines. Use IDs from the app's own AdMob account; the repository intentionally contains sample IDs only.

In live mode, UMP refreshes consent information and shows a required form before ad requests. Settings exposes **Ad privacy choices** when UMP requires that entry. Configure the applicable messages in the AdMob console before a live build. SDK/provider data practices are described in the local privacy policy. No mediation adapters or custom user targeting are included.

The current native SDK requires Kotlin 2.3 metadata support. Android uses Kotlin 2.3.21, AGP 8.13.2 and Gradle 8.13. The pinned splash plugin compiles against API 36 via its final DSL configuration; the existing app minSdk remains unchanged. Do not bypass Kotlin metadata checks.

## Verification limits

Automated tests simulate ad callbacks, late native results, route disposal, navigation errors, frequency caps and row indexing. Native ad serving/fill, Google consent screens, real-device ad rendering and iOS builds have not been exercised. The user requested automated checks instead of phone testing. Publishing live ads additionally needs the publisher's own AdMob configuration and normal store signing/disclosures.

References: [Flutter SDK setup](https://developers.google.com/admob/flutter/quick-start), [test ads](https://developers.google.com/admob/flutter/test-ads), [native templates](https://developers.google.com/admob/flutter/native/templates), [collapsible banners](https://developers.google.com/admob/flutter/banner/collapsible), [privacy](https://developers.google.com/admob/flutter/privacy), [Android data disclosure](https://developers.google.com/admob/android/privacy/play-data-disclosure).
