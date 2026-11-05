import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../data/services/export_share_service.dart';
import '../../data/services/download_service.dart';
import '../../data/services/export_service.dart';
import '../../data/services/app_settings.dart';
import '../../data/services/print_service.dart';
import '../../data/services/export_worker.dart';
import '../../core/widgets/app_sheet.dart';
import 'package:flutter/material.dart'
    show Column, ListTile, Text, MainAxisSize;
import '../../domain/entities/project.dart';
import '../../core/utils/feedback.dart';
import '../editor/project_flow_controller.dart';
import '../ads/ads_service.dart';

class ExportController extends GetxController {
  ExportController({ExportShareService? sharingService})
    : sharingService = sharingService ?? ExportShareService();
  final ExportShareService sharingService;
  final sharing = false.obs;
  final shareTargets = <ExportShareTarget>[].obs;
  late Worker _outputs;

  final flow = Get.find<ProjectFlowController>();
  final settings = ExportSettings();
  final destination = 'printing'.obs;
  final service = ExportService();
  final busy = false.obs, done = 0.obs, total = 0.obs, revision = 0.obs;
  final result = Rxn<ExportResult>();
  final saving = false.obs, saved = false.obs;
  final cancelling = false.obs;
  final printing = false.obs;
  CodeLayout? historyLayout;
  double? historyPrintWidthMm, historyPrintHeightMm;
  late Worker _selection, _layoutChanges;
  int get outputPageCount =>
      flow.p.isCodeGeneration && settings.format.startsWith('pdf')
          ? (pageCount / outputLayout.capacity.clamp(1, 1000)).ceil()
          : pageCount;
  int get selectedCount =>
      flow.p.activeRows.where((r) => flow.selectedPages.contains(r.id)).length;
  int get pageCount =>
      settings.selected ? selectedCount : flow.p.activeRows.length;
  CodeLayout get outputLayout {
    final source = flow.p.codeLayout,
        layout = CodeLayout.fromJson(source.toJson());
    final widthMm = source.widthMm, heightMm = source.heightMm;
    layout.dpi = settings.dpi;
    if (layout.unit == 'px') {
      layout.width = CodeLayout.fromMm(widthMm, 'px', layout.dpi);
      layout.height = CodeLayout.fromMm(heightMm, 'px', layout.dpi);
    }
    if (destination.value == 'mobile') layout.layout = 'single';
    layout.scanEach = settings.scanEach;
    return layout;
  }

  final mobileQuality = 'medium'.obs; // 'low', 'medium', 'high'

  void setMobileQuality(String quality, {bool notify = true}) {
    if (!['low', 'medium', 'high'].contains(quality)) return;
    mobileQuality.value = quality;
    switch (quality) {
      case 'low':
        settings.longEdge = 1080;
        settings.dpi = 96;
        settings.quality = 75;
        break;
      case 'high':
        settings.longEdge = 3840;
        settings.dpi = 300;
        settings.quality = 100;
        break;
      case 'medium':
      default:
        settings.longEdge = 1920;
        settings.dpi = 150;
        settings.quality = 90;
        break;
    }
    if (notify) {
      HapticFeedback.selectionClick();
      revision.value++;
      if (Get.isRegistered<AdsService>()) {
        Get.find<AdsService>().showFeatureAd();
      }
    }
  }

  void chooseDestination(String value) {
    if (!['mobile', 'printing'].contains(value) ||
        busy.value ||
        flow.navigationLocked ||
        saving.value ||
        sharing.value ||
        printing.value) {
      return;
    }
    final oldDpi = settings.dpi;
    destination.value = value;
    settings.zip = false;
    if (value == 'mobile') {
      settings.format = 'png';
      setMobileQuality(mobileQuality.value, notify: false);
    } else {
      settings.format = 'pdf';
      settings.longEdge = 0;
      settings.dpi =
          flow.p.isCodeGeneration || flow.p.codeLayout.customCertificate
              ? flow.p.codeLayout.dpi
              : 300;
      if (!flow.p.isCodeGeneration && !settings.customSize) {
        settings.paper = flow.p.ratio >= 1 ? 'A4 landscape' : 'A4 portrait';
      }
    }
    if (settings.customSize &&
        settings.unit == 'px' &&
        oldDpi != settings.dpi) {
      settings.customWidth *= settings.dpi / oldDpi;
      settings.customHeight *= settings.dpi / oldDpi;
    }
    revision.value++;
    if (Get.isRegistered<AdsService>()) {
      Get.find<AdsService>().showFeatureAd();
    }
  }

  @override
  void onInit() {
    super.onInit();
    settings.selected = selectedCount > 0;
    if (flow.p.isCodeGeneration) {
      settings.format = 'pdf';
      settings.zip = false;
    }
    _layoutChanges = ever(flow.revision, (_) {
      if (flow.project.value != null) revision.value++;
    });
    if (flow.p.isCodeGeneration || flow.p.codeLayout.customCertificate) {
      settings.dpi = flow.p.codeLayout.dpi;
    }
    if (!flow.p.isCodeGeneration && flow.p.codeLayout.customCertificate) {
      settings.customSize = true;
      settings.customWidth = flow.p.codeLayout.width;
      settings.customHeight = flow.p.codeLayout.height;
      settings.unit = flow.p.codeLayout.unit;
    }
    settings.scanEach = flow.p.codeLayout.scanEach;
    chooseDestination(flow.p.isCodeGeneration ? 'printing' : 'mobile');
    _outputs = ever(result, (_) {
      saved.value = false;
      refreshShareTargets();
    });
    _selection = ever(flow.selectedPages, (_) {
      revision.value++;
    });
    final args = Get.arguments;
    if (args is Map && args['exportHistory'] is Map) {
      openHistory(Map<String, dynamic>.from(args['exportHistory']));
    }
  }

  void openHistory(Map<String, dynamic> entry) {
    historyLayout =
        entry['layout'] is Map
            ? CodeLayout.fromJson(Map<String, dynamic>.from(entry['layout']))
            : null;
    historyPrintWidthMm = (entry['printWidthMm'] as num?)?.toDouble();
    historyPrintHeightMm = (entry['printHeightMm'] as num?)?.toDouble();
    settings.format = entry['format'] ?? 'pdf';
    destination.value =
        entry['destination'] ??
        (settings.format.startsWith('pdf') ? 'printing' : 'mobile');
    result.value = ExportResult(
      List<String>.from(entry['files'] ?? []),
      {},
      entry['directory'] ?? '',
      pageFiles: List<String>.from(entry['pageFiles'] ?? []),
    );
  }

  void change(void Function() edit, {bool triggerAd = false}) {
    edit();
    if (!flow.p.isCodeGeneration && destination.value == 'printing') {
      final layout = flow.p.codeLayout;
      if (layout.customCertificate != settings.customSize ||
          (settings.customSize &&
              (layout.width != settings.customWidth ||
                  layout.height != settings.customHeight ||
                  layout.unit != settings.unit ||
                  layout.dpi != settings.dpi))) {
        flow.change(() {
          layout.customCertificate = settings.customSize;
          if (settings.customSize) {
            layout.width = settings.customWidth;
            layout.height = settings.customHeight;
            layout.unit = settings.unit;
            layout.dpi = settings.dpi;
          }
        });
      }
    }
    HapticFeedback.selectionClick();
    revision.value++;
    if (triggerAd && Get.isRegistered<AdsService>()) {
      Get.find<AdsService>().showFeatureAd();
    }
  }

  Future<void> run({bool retry = false}) async {
    if (busy.value || flow.navigationLocked || saving.value || sharing.value) {
      return;
    }
    final previous = result.value;
    // Show the busy state before cloning a potentially large spreadsheet.
    busy.value = true;
    cancelling.value = false;
    saved.value = false;
    flow.exporting.value = true;
    flow.exportStage.value = 'Preparing export…';
    flow.cancelExport = cancel;
    done.value = flow.exportDone.value = 0;
    total.value = flow.exportTotal.value = 0;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (cancelling.value || isClosed) return;
      final snapshot = Project.fromJson(flow.p.toJson());
      if (snapshot.isCodeGeneration) snapshot.codeLayout = outputLayout;
      final rows =
          snapshot.activeRows
              .where(
                (r) =>
                    retry
                        ? (previous?.failed.containsKey(r.id) ?? false)
                        : !settings.selected ||
                            flow.selectedPages.contains(r.id),
              )
              .toList();
      if (rows.isEmpty) {
        notice('Select at least one recipient');
        return;
      }
      total.value = flow.exportTotal.value = rows.length;
      await flow.flush();
      if (cancelling.value || isClosed) return;
      result.value = await service.run(
        snapshot,
        rows,
        settings,
        Get.isRegistered<AppSettings>() &&
                Get.find<AppSettings>().exportPath.isNotEmpty
            ? Directory(Get.find<AppSettings>().exportPath.value)
            : flow.repository.root,
        (n, t) {
          done.value = n;
          flow.exportDone.value = n;
          total.value = t;
          flow.exportTotal.value = t;
        },
        onStage: (stage) {
          if (!cancelling.value) flow.exportStage.value = stage;
        },
      );
      if (retry && previous != null && result.value != null) {
        final current = result.value!;
        result.value = ExportResult.mergeRetry(previous, current);
      }
      final output = result.value;
      if (output != null && output.files.isNotEmpty) {
        historyLayout = CodeLayout.fromJson(snapshot.codeLayout.toJson());
        historyPrintWidthMm =
            snapshot.isCodeGeneration
                ? snapshot.codeLayout.pageWidth
                : ExportDimensions.inches(snapshot, settings).$1 * 25.4;
        historyPrintHeightMm =
            snapshot.isCodeGeneration
                ? snapshot.codeLayout.pageHeight
                : ExportDimensions.inches(snapshot, settings).$2 * 25.4;
      }
      if (output != null && output.files.isNotEmpty) {
        flow.change(() {
          flow.p.generationHistory.insert(0, {
            'created': DateTime.now().toIso8601String(),
            'format': settings.format,
            'destination': destination.value,
            'count': output.completedRows.length,
            'files': output.files,
            'pageFiles': output.pageFiles,
            'directory': output.directory,
            'layout': snapshot.codeLayout.toJson(),
            'printWidthMm':
                snapshot.isCodeGeneration
                    ? snapshot.codeLayout.pageWidth
                    : ExportDimensions.inches(snapshot, settings).$1 * 25.4,
            'printHeightMm':
                snapshot.isCodeGeneration
                    ? snapshot.codeLayout.pageHeight
                    : ExportDimensions.inches(snapshot, settings).$2 * 25.4,
          });
          if (flow.p.generationHistory.length > 20) {
            flow.p.generationHistory.removeLast();
          }
        }, history: false);
        await flow.flush();
      }
    } catch (e) {
      notice('Export failed: $e');
    } finally {
      busy.value = false;
      flow.exporting.value = false;
      flow.cancelExport = null;
    }
  }

  void cancel() {
    if (!busy.value || cancelling.value) return;
    cancelling.value = true;
    flow.exportStage.value = 'Cancelling…';
    service.cancelled = true;
  }

  Future<void> refreshShareTargets() async {
    final output = result.value;
    shareTargets.clear();
    if (output == null || output.files.isEmpty) return;
    final targets = await sharingService.targets(output.files);
    if (!isClosed && identical(result.value, output)) {
      shareTargets.assignAll(targets);
    }
  }

  void exportAgain() {
    if (busy.value || saving.value || sharing.value || printing.value) return;
    result.value = null;
    historyLayout = null;
    historyPrintWidthMm = null;
    historyPrintHeightMm = null;
  }

  Future<void> share({ExportShareTarget? target, Rect? origin}) async {
    final files = result.value?.files ?? [];
    if (files.isEmpty ||
        busy.value ||
        saving.value ||
        sharing.value ||
        printing.value) {
      return;
    }
    sharing.value = true;
    flow.outputAction.value = true;
    try {
      await sharingService.share(files, target: target, origin: origin);
    } catch (e) {
      await refreshShareTargets();
      notice(
        e is FileSystemException
            ? e.message
            : e is PlatformException
            ? e.message ??
                'Sharing is unavailable. Choose another app with Share.'
            : 'Could not open sharing. Choose another app with Share.',
      );
    } finally {
      sharing.value = false;
      flow.outputAction.value = false;
    }
  }

  Future<void> save() async {
    final files = result.value?.files ?? [];
    if (files.isEmpty ||
        busy.value ||
        saving.value ||
        sharing.value ||
        saved.value ||
        printing.value) {
      return;
    }
    saving.value = true;
    flow.outputAction.value = true;
    try {
      await sharingService.validate(files);
      await DownloadService().save(files);
      saved.value = true;
      notice(Platform.isIOS ? 'Saved to Files' : 'Saved to Downloads');
    } catch (e) {
      notice('Could not save: $e');
    } finally {
      saving.value = false;
      flow.outputAction.value = false;
    }
  }

  Future<void> printOutput() async {
    final output = result.value;
    if (output == null ||
        flow.navigationLocked ||
        busy.value ||
        printing.value) {
      return;
    }
    printing.value = true;
    flow.outputAction.value = true;
    final worker = ExportWorker();
    try {
      var paths =
          output.pageFiles.isNotEmpty
              ? List<String>.of(output.pageFiles)
              : output.files.where((p) => !p.endsWith('.zip')).toList();
      if (paths.isEmpty) {
        throw const FileSystemException(
          'Open a recent generation or export a PDF for printing.',
        );
      }
      final pdfs = paths.where((p) => p.endsWith('.pdf')).toList();
      String? path;
      if (pdfs.length > 1) {
        path = await showAppSheet<String>(
          'Choose a PDF to print',
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final file in pdfs)
                ListTile(
                  title: Text(file.split('/').last),
                  onTap: () => Get.back(result: file),
                ),
            ],
          ),
        );
        if (path == null) return;
      } else if (pdfs.isNotEmpty) {
        path = pdfs.first;
      } else {
        path = '${output.directory}/print-preview.pdf';
        final physical = ExportDimensions.inches(flow.p, settings);
        await worker.run('pdf', {
          'paths': paths,
          'path': path,
          'width': physical.$1 * 72,
          'height': physical.$2 * 72,
          if (flow.p.isCodeGeneration)
            'layout': (historyLayout ?? flow.p.codeLayout).toJson(),
        });
      }
      final layout = historyLayout ?? flow.p.codeLayout,
          physical = ExportDimensions.inches(flow.p, settings);
      await PrintService().printPdf(
        path,
        widthMm:
            historyPrintWidthMm ??
            (flow.p.isCodeGeneration ? layout.pageWidth : physical.$1 * 25.4),
        heightMm:
            historyPrintHeightMm ??
            (flow.p.isCodeGeneration ? layout.pageHeight : physical.$2 * 25.4),
      );
    } catch (e) {
      notice('Could not print: $e');
    } finally {
      await worker.dispose();
      printing.value = false;
      flow.outputAction.value = false;
    }
  }

  @override
  void onClose() {
    _selection.dispose();
    _layoutChanges.dispose();
    _outputs.dispose();
    service.cancelled = true;
    super.onClose();
  }
}

class ExportBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => ExportController());
  }
}
