import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_sheet.dart';
import '../../data/services/certificate_renderer.dart';
import '../../data/services/code_service.dart';
import '../../data/services/code_sheet_renderer.dart';
import '../../data/services/export_service.dart';
import '../../data/services/export_worker.dart';
import '../../domain/entities/project.dart';
import '../editor/project_flow_controller.dart';
import '../export/code_layout_form.dart';
import '../export/code_layout_controls.dart';
import '../ads/ads_service.dart';

Future<void> openProductionWorkspace(
  ProjectFlowController flow,
  Recipient row,
  int index,
) =>
    Get.to<void>(
      () => ProductionWorkspace(flow: flow, rowId: row.id, index: index),
    ) ??
    Future.value();

class ProductionWorkspace extends StatefulWidget {
  const ProductionWorkspace({
    super.key,
    required this.flow,
    required this.rowId,
    required this.index,
    this.sheetRowIds,
  });
  final ProjectFlowController flow;
  final String rowId;
  final int index;
  final List<String>? sheetRowIds;
  @override
  State<ProductionWorkspace> createState() => _ProductionWorkspaceState();
}

class _ProductionWorkspaceState extends State<ProductionWorkspace> {
  final transform = TransformationController();
  Map<String, ui.Image> images = {};
  bool loading = true, rulers = true, guides = true, scanning = false;
  String? error;
  double zoom = 1;
  Size viewport = Size.zero, document = Size.zero;
  int request = 0;
  ExportWorker? worker;
  final horizontal = <double>[.5], vertical = <double>[.5];
  Project get project => widget.flow.p;
  List<Recipient> get sheetRows =>
      project.activeRows
          .where((r) => widget.sheetRowIds?.contains(r.id) ?? false)
          .toList();
  Recipient? get row =>
      project.activeRows.where((r) => r.id == widget.rowId).firstOrNull;
  @override
  void initState() {
    super.initState();
    load();
    transform.addListener(zoomChanged);
  }

  void zoomChanged() {
    if (mounted) {
      final next = transform.value.getMaxScaleOnAxis();
      if ((next - zoom).abs() > .001) setState(() => zoom = next);
    }
  }

  Future<void> load() async {
    final token = ++request;
    try {
      final loaded = <String, ui.Image>{};
      for (final recipient in widget.sheetRowIds == null ? [row] : sheetRows) {
        loaded.addAll(
          await ImageCacheService.load(
            project,
            row: recipient,
            index:
                recipient == null
                    ? widget.index
                    : project.activeRows.indexWhere(
                      (r) => r.id == recipient.id,
                    ),
            size: 4096,
            reuse: loaded,
          ),
        );
      }
      if (mounted && token == request) {
        setState(() {
          images = loaded;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = 'Preview could not load: $e';
          loading = false;
        });
      }
    }
  }

  void fit() {
    if (document.isEmpty || viewport.isEmpty) return;
    final scale =
        math.min(
          viewport.width / document.width,
          viewport.height / document.height,
        ) *
        .9;
    transform.value =
        Matrix4.identity()
          ..translateByDouble(
            (viewport.width - document.width * scale) / 2,
            (viewport.height - document.height * scale) / 2,
            0,
            1,
          )
          ..scaleByDouble(scale, scale, scale, 1);
  }

  void actual() {
    transform.value =
        Matrix4.identity()..translateByDouble(
          (viewport.width - document.width) / 2,
          (viewport.height - document.height) / 2,
          0,
          1,
        );
  }

  Future<void> size() async {
    if (project.isCodeGeneration) {
      await openCodeLayout(
        widget.flow,
        previewRowIds: (widget.sheetRowIds ?? [widget.rowId]).toSet(),
      );
      if (!mounted) return;
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) => fit());
      return;
    }
    final original = project;
    var draft = CodeLayout.fromJson(project.codeLayout.toJson());
    if (!project.isCodeGeneration && !project.codeLayout.customCertificate) {
      final physical = ExportDimensions.inches(project, ExportSettings());
      draft.width = physical.$1 * 25.4;
      draft.height = physical.$2 * 25.4;
      draft.unit = 'mm';
    }
    final ok = await showAppSheet<bool>(
      'Output size & layout',
      StatefulBuilder(
        builder:
            (context, set) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CodeLayoutForm(
                  layout: draft,
                  sheets: project.isCodeGeneration,
                  onChanged: (v) => set(() => draft = v),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed:
                      draft.error == null ? () => Get.back(result: true) : null,
                  child: const Text('Apply output size'),
                ),
              ],
            ),
      ),
    );
    if (ok == true &&
        mounted &&
        identical(widget.flow.project.value, original)) {
      draft.customCertificate = !project.isCodeGeneration;
      widget.flow.change(() {
        project.codeLayout = draft;
        if (project.isCodeGeneration) {
          project.ratio = draft.widthMm / draft.heightMm;
        }
      });
      if (Get.isRegistered<AdsService>()) {
        Get.find<AdsService>().showFeatureAd();
      }
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) => fit());
    }
  }

  Future<void> scan() async {
    if (scanning || row == null) return;
    final layers = project.layersFor(row!.id).where((l) => l.isCode).toList();
    if (layers.isEmpty) {
      await showAppSheet(
        'Scan check',
        const Text('Add a QR code or barcode to the design first.'),
      );
      return;
    }
    setState(() => scanning = true);
    final job = worker = ExportWorker();
    final checks = <String>[];
    try {
      final settings = ExportSettings()..dpi = project.codeLayout.dpi;
      if (project.codeLayout.customCertificate) {
        settings.customSize = true;
        settings.customWidth = project.codeLayout.width;
        settings.customHeight = project.codeLayout.height;
        settings.unit = project.codeLayout.unit;
      }
      final cell =
          widget.sheetRowIds == null ? null : project.codeLayout.cell(0);
      final pixels =
          cell == null
              ? ExportDimensions.pixels(project, settings)
              : (
                (cell.width * settings.dpi / 25.4).round(),
                (cell.height * settings.dpi / 25.4).round(),
              );
      final target =
          applyBoxFit(
            BoxFit.contain,
            Size(project.ratio, 1),
            Size(pixels.$1.toDouble(), pixels.$2.toDouble()),
          ).destination;
      for (final recipient in widget.sheetRowIds == null ? [row!] : sheetRows) {
        for (final layer in project
            .layersFor(recipient.id)
            .where((l) => l.isCode)) {
          final result =
              await job.request('scan', {
                    'layer': layer.toJson(),
                    'value': CodeService.resolve(
                      layer,
                      project,
                      recipient,
                      project.activeRows.indexWhere(
                        (r) => r.id == recipient.id,
                      ),
                    ),
                    'width': layer.w * target.width,
                    'height': layer.h * target.height,
                  })
                  as Map;
          checks.add(
            '${CodeOptions.types[layer.code.kind]}: ${result['ok'] == true ? 'PASS' : 'CHECK'}\n${result['message']}',
          );
        }
      }
      if (mounted) await showAppSheet('Scan check', Text(checks.join('\n\n')));
    } catch (e) {
      if (mounted) {
        await showAppSheet(
          'Scan check',
          Text('Code check could not complete: $e'),
        );
      }
    } finally {
      await job.dispose();
      if (mounted) setState(() => scanning = false);
    }
  }

  @override
  void dispose() {
    request++;
    worker?.close();
    transform.removeListener(zoomChanged);
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to preview',
                onPressed: () => Get.back(),
                icon: const AppIcon('back'),
              ),
              const Expanded(child: Text('Production preview')),
              Text('${(zoom * 100).round()}%'),
              const SizedBox(width: 16),
            ],
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                TextButton(onPressed: fit, child: const Text('Fit')),
                TextButton(onPressed: actual, child: const Text('100%')),
                TextButton(
                  onPressed: scanning ? null : size,
                  child: const Text('Size & layout'),
                ),
                TextButton(
                  onPressed: () => setState(() => rulers = !rulers),
                  child: Text(rulers ? 'Hide rulers' : 'Rulers'),
                ),
                TextButton(
                  onPressed: () => setState(() => guides = !guides),
                  child: Text(guides ? 'Hide guides' : 'Guides'),
                ),
                TextButton(
                  onPressed: () => setState(() => vertical.add(.25)),
                  child: const Text('+ Vertical guide'),
                ),
                TextButton(
                  onPressed: () => setState(() => horizontal.add(.25)),
                  child: const Text('+ Horizontal guide'),
                ),
                TextButton(
                  onPressed:
                      () => setState(() {
                        vertical.clear();
                        horizontal.clear();
                      }),
                  child: const Text('Clear guides'),
                ),
                TextButton(
                  onPressed: scanning ? null : scan,
                  child: Text(scanning ? 'Checking…' : 'Scan check'),
                ),
              ],
            ),
          ),
          Expanded(
            child:
                loading
                    ? const Center(child: CircularProgressIndicator())
                    : error != null
                    ? Center(child: Text(error!))
                    : Obx(() {
                      widget.flow.revision.value;
                      if (row == null) {
                        return const Center(
                          child: Text('This recipient is no longer enabled.'),
                        );
                      }
                      final settings =
                          ExportSettings()..dpi = project.codeLayout.dpi;
                      if (project.codeLayout.customCertificate) {
                        settings.customSize = true;
                        settings.customWidth = project.codeLayout.width;
                        settings.customHeight = project.codeLayout.height;
                        settings.unit = project.codeLayout.unit;
                      }
                      final layout = project.codeLayout;
                      final pixels =
                              widget.sheetRowIds == null
                                  ? ExportDimensions.pixels(project, settings)
                                  : (
                                    (layout.pageWidth * settings.dpi / 25.4)
                                        .round(),
                                    (layout.pageHeight * settings.dpi / 25.4)
                                        .round(),
                                  ),
                          dpr = MediaQuery.devicePixelRatioOf(context);
                      final physical =
                          widget.sheetRowIds == null
                              ? ExportDimensions.inches(project, settings)
                              : (
                                layout.pageWidth / 25.4,
                                layout.pageHeight / 25.4,
                              );
                      document = Size(pixels.$1 / dpr, pixels.$2 / dpr);
                      return LayoutBuilder(
                        builder: (context, box) {
                          final first = viewport.isEmpty;
                          viewport = box.biggest;
                          if (first) {
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => fit(),
                            );
                          }
                          return ColoredBox(
                            color:
                                Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                            child: InteractiveViewer(
                              transformationController: transform,
                              constrained: false,
                              minScale: .01,
                              maxScale: 32,
                              boundaryMargin: const EdgeInsets.all(3000),
                              child: SizedBox(
                                width: document.width,
                                height: document.height,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter:
                                            widget.sheetRowIds != null
                                                ? CodeSheetPainter(
                                                  project,
                                                  sheetRows,
                                                  images,
                                                )
                                                : _ProductionPainter(
                                                  project,
                                                  row!,
                                                  widget.index,
                                                  images,
                                                ),
                                      ),
                                    ),
                                    if (rulers)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: CustomPaint(
                                            painter: _Rulers(
                                              physical.$1 * 25.4,
                                              physical.$2 * 25.4,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (guides) ...[
                                      for (var i = 0; i < vertical.length; i++)
                                        Positioned(
                                          left:
                                              vertical[i] * document.width -
                                              24 / zoom,
                                          top: 0,
                                          bottom: 0,
                                          width: 48 / zoom,
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onPanUpdate:
                                                (d) => setState(
                                                  () =>
                                                      vertical[i] =
                                                          (vertical[i] +
                                                                  d.delta.dx /
                                                                      document
                                                                          .width)
                                                              .clamp(0, 1),
                                                ),
                                            child: Center(
                                              child: Container(
                                                width: 1,
                                                color: Colors.cyan,
                                              ),
                                            ),
                                          ),
                                        ),
                                      for (
                                        var i = 0;
                                        i < horizontal.length;
                                        i++
                                      )
                                        Positioned(
                                          top:
                                              horizontal[i] * document.height -
                                              24 / zoom,
                                          left: 0,
                                          right: 0,
                                          height: 48 / zoom,
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onPanUpdate:
                                                (d) => setState(
                                                  () =>
                                                      horizontal[i] =
                                                          (horizontal[i] +
                                                                  d.delta.dy /
                                                                      document
                                                                          .height)
                                                              .clamp(0, 1),
                                                ),
                                            child: Center(
                                              child: Container(
                                                height: 1,
                                                color: Colors.cyan,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    }),
          ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Pinch or scroll to zoom · drag to pan · cyan guides are draggable',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ProductionPainter extends CustomPainter {
  _ProductionPainter(this.p, this.row, this.index, this.images);
  final Project p;
  final Recipient row;
  final int index;
  final Map<String, ui.Image> images;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(Colors.white, BlendMode.src);
    final target =
        applyBoxFit(BoxFit.contain, Size(p.ratio, 1), size).destination;
    canvas.save();
    canvas.translate(
      (size.width - target.width) / 2,
      (size.height - target.height) / 2,
    );
    CertificatePainter(
      project: p,
      row: row,
      index: index,
      images: images,
    ).paint(canvas, target);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ProductionPainter old) => true;
}

class _Rulers extends CustomPainter {
  _Rulers(this.widthMm, this.heightMm);
  final double widthMm, heightMm;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x88667781);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 14),
      Paint()..color = const Color(0xdde9edef),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, 14, size.height),
      Paint()..color = const Color(0xdde9edef),
    );
    final step = math.max(
      1.0,
      (math.max(widthMm, heightMm) / 20).ceilToDouble(),
    );
    for (var n = 0.0; n <= widthMm; n += step) {
      final x = n / widthMm * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, 7), paint);
      if ((n / step).round() % 2 == 0) {
        final t = TextPainter(
          text: TextSpan(
            text: '${n.round()}',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 7,
              color: Colors.black,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        t.paint(canvas, Offset(x + 1, 5));
      }
    }
    for (var n = 0.0; n <= heightMm; n += step) {
      final y = n / heightMm * size.height;
      canvas.drawLine(Offset(0, y), Offset(7, y), paint);
      if ((n / step).round() % 2 == 0) {
        final t = TextPainter(
          text: TextSpan(
            text: '${n.round()}',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 7,
              color: Colors.black,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        t.paint(canvas, Offset(1, y + 1));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Rulers old) => true;
}
