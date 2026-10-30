import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bulk_certificate_editor/data/services/export_share_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late File file;
  final calls = <MethodCall>[];
  setUp(() async {
    root = await Directory.systemTemp.createTemp('bulk-share-');
    file = await File('${root.path}/Certificate 1.png').writeAsBytes([1, 2, 3]);
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ExportShareService.channel, (call) async {
          calls.add(call);
          if (call.method == 'targets') {
            return [
              {
                'package': 'com.whatsapp',
                'label': 'WhatsApp',
                'icon': Uint8List.fromList([1, 2]),
              },
              {'package': 'com.google.android.gm', 'label': 'Gmail'},
            ];
          }
          return null;
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ExportShareService.channel, null);
    await root.delete(recursive: true);
  });
  test('installed Android targets retain native identity and icon', () async {
    final service = ExportShareService(platform: TargetPlatform.android);
    final targets = await service.targets([file.path]);
    expect(targets.map((t) => t.label), ['WhatsApp', 'Gmail']);
    expect(targets.first.id, 'com.whatsapp');
    expect(targets.first.icon, [1, 2]);
    expect(calls.single.arguments, {
      'paths': [file.path],
    });
  });
  test(
    'direct share passes original paths and selected package to native composer',
    () async {
      final service = ExportShareService(platform: TargetPlatform.android);
      await service.share(
        [file.path],
        target: const ExportShareTarget(id: 'com.whatsapp', label: 'WhatsApp'),
      );
      expect(calls.single.method, 'share');
      expect(calls.single.arguments, {
        'paths': [file.path],
        'package': 'com.whatsapp',
      });
    },
  );
  test('missing and empty files never reach native sharing', () async {
    final service = ExportShareService(platform: TargetPlatform.android);
    const target = ExportShareTarget(id: 'com.whatsapp', label: 'WhatsApp');
    await expectLater(
      service.share(['${root.path}/missing.png'], target: target),
      throwsA(isA<FileSystemException>()),
    );
    await file.writeAsBytes([]);
    await expectLater(
      service.share([file.path], target: target),
      throwsA(isA<FileSystemException>()),
    );
    await expectLater(
      service.validate([]),
      throwsA(isA<FileSystemException>()),
    );
    expect(calls, isEmpty);
  });
  test(
    'unsupported platforms and empty outputs do not request Android targets',
    () async {
      expect(
        await ExportShareService(
          platform: TargetPlatform.iOS,
        ).targets([file.path]),
        isEmpty,
      );
      expect(
        await ExportShareService(platform: TargetPlatform.android).targets([]),
        isEmpty,
      );
      expect(calls, isEmpty);
    },
  );
  test(
    'missing plugin and query errors gracefully preserve system sharing',
    () async {
      final service = ExportShareService(platform: TargetPlatform.android);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        ExportShareService.channel,
        (_) async => throw MissingPluginException(),
      );
      expect(await service.targets([file.path]), isEmpty);
      messenger.setMockMethodCallHandler(
        ExportShareService.channel,
        (_) async => throw PlatformException(code: 'TARGETS'),
      );
      expect(await service.targets([file.path]), isEmpty);
    },
  );
  test(
    'unavailable direct target reports failure without pretending files were sent',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            ExportShareService.channel,
            (_) async => throw PlatformException(code: 'UNAVAILABLE'),
          );
      await expectLater(
        ExportShareService(platform: TargetPlatform.android).share(
          [file.path],
          target: const ExportShareTarget(
            id: 'com.whatsapp',
            label: 'WhatsApp',
          ),
        ),
        throwsA(isA<PlatformException>()),
      );
    },
  );
  test('all export formats carry the correct share MIME type', () {
    expect(ExportShareService.mime('output.PNG'), 'image/png');
    expect(ExportShareService.mime('output.jpg'), 'image/jpeg');
    expect(ExportShareService.mime('output.jpeg'), 'image/jpeg');
    expect(ExportShareService.mime('output.pdf'), 'application/pdf');
    expect(ExportShareService.mime('output.zip'), 'application/zip');
    expect(ExportShareService.mime('output'), 'application/octet-stream');
  });
}
