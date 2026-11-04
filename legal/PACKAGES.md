# Free package and font notices

The app uses the free public packages below. No premium package or paid icon/font SDK is included. The `hugeicons` package contains its free stroke-rounded set; no Pro pack is used. Keep upstream license notices when redistributing. Flutter includes dependency licenses in its license registry.

| Package | Locked version | License |
| --- | --- | --- |
| [archive](https://pub.dev/packages/archive/versions/3.6.1) | 3.6.1 | MIT |
| [barcode](https://pub.dev/packages/barcode/versions/2.2.9) | 2.2.9 | Apache-2.0 |
| [charset](https://pub.dev/packages/charset/versions/2.0.1) (transitive) | 2.0.1 | Apache-2.0 |
| [csv](https://pub.dev/packages/csv/versions/6.0.0) | 6.0.0 | MIT |
| [drift](https://pub.dev/packages/drift/versions/2.28.2) | 2.28.2 | MIT |
| [excel](https://pub.dev/packages/excel/versions/4.0.6) | 4.0.6 | MIT |
| [file_picker](https://pub.dev/packages/file_picker/versions/10.3.10) | 10.3.10 | MIT |
| [flutter_colorpicker](https://pub.dev/packages/flutter_colorpicker/versions/1.1.0) | 1.1.0 | MIT |
| [flutter_native_splash](https://pub.dev/packages/flutter_native_splash/versions/2.4.4) | 2.4.4 | MIT |
| [get](https://pub.dev/packages/get/versions/4.7.3) | 4.7.3 | MIT |
| [hugeicons](https://pub.dev/packages/hugeicons/versions/1.2.0) | 1.2.0 | MIT |
| [image](https://pub.dev/packages/image/versions/4.3.0) | 4.3.0 | MIT |
| [image_picker](https://pub.dev/packages/image_picker/versions/1.2.4) | 1.2.4 | BSD-3-Clause |
| [intl](https://pub.dev/packages/intl/versions/0.20.3) | 0.20.3 | BSD-3-Clause |
| [path](https://pub.dev/packages/path/versions/1.9.1) | 1.9.1 | BSD-3-Clause |
| [path_provider](https://pub.dev/packages/path_provider/versions/2.1.6) | 2.1.6 | BSD-3-Clause |
| [path_provider_foundation](https://pub.dev/packages/path_provider_foundation/versions/2.4.1) | 2.4.1 | BSD-3-Clause |
| [pdf](https://pub.dev/packages/pdf/versions/3.12.0) | 3.12.0 | Apache-2.0 |
| [qr_flutter](https://pub.dev/packages/qr_flutter/versions/4.1.0) | 4.1.0 | BSD-3-Clause |
| [share_plus](https://pub.dev/packages/share_plus/versions/12.0.2) | 12.0.2 | BSD-3-Clause |
| [sqlite3_flutter_libs](https://pub.dev/packages/sqlite3_flutter_libs/versions/0.5.42) | 0.5.42 | MIT |
| [zxing_lib](https://pub.dev/packages/zxing_lib/versions/1.1.4) | 1.1.4 | Apache-2.0 |
| [xml](https://pub.dev/packages/xml/versions/6.6.1) | 6.6.1 | MIT |

| [google_mobile_ads](https://pub.dev/packages/google_mobile_ads/versions/9.2.0) | 9.2.0 | Apache-2.0 |
| [webview_flutter](https://pub.dev/packages/webview_flutter/versions/4.14.1) (transitive) | 4.14.1 | BSD-3-Clause |
| [webview_flutter_android](https://pub.dev/packages/webview_flutter_android/versions/4.12.0) (transitive) | 4.12.0 | BSD-3-Clause |
| [webview_flutter_platform_interface](https://pub.dev/packages/webview_flutter_platform_interface/versions/2.15.1) (transitive) | 2.15.1 | BSD-3-Clause |
| [webview_flutter_wkwebview](https://pub.dev/packages/webview_flutter_wkwebview/versions/3.25.1) (transitive) | 3.25.1 | BSD-3-Clause |

Bundled fonts come from the Google Fonts repository and use the SIL Open Font License 1.1. Each font has its own `*-OFL.txt` beside the file under `assets/fonts/`. User-imported fonts remain subject to their own licenses.

Compatibility pins: Drift 2.28.2 uses SQLite 2.x plus sqlite3_flutter_libs; path_provider_foundation 2.4.1 avoids Xcode-only native asset hooks during tests on the development host. Excel 4.0.6 requires archive 3.x, so image is pinned to compatible 4.3.0.

Copies of direct-package license notices are included in `legal/packages/`.

AdMob is integrated with Google’s sample test IDs by default. Its Flutter package is free and Apache-2.0 licensed; the native Google Mobile Ads SDK and service are governed by Google’s terms. No paid package is required.
