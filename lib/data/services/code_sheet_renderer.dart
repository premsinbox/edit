import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../domain/entities/project.dart';
import 'certificate_renderer.dart';

/// Preview and PDF use CodeLayout.cell so centering, gaps and physical size agree.
class CodeSheetPainter extends CustomPainter {
  CodeSheetPainter(this.project, this.rows, this.images);
  final Project project;
  final List<Recipient> rows;
  final Map<String, ui.Image> images;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final layout = project.codeLayout;
    if (layout.error != null) return;
    final active = project.activeRows;
    final indexes = {for (var i = 0; i < active.length; i++) active[i].id: i};
    final sx = size.width / layout.pageWidth,
        sy = size.height / layout.pageHeight;
    for (var i = 0; i < rows.length && i < layout.capacity; i++) {
      final box = layout.cell(i), row = rows[i];
      canvas.save();
      canvas.translate(box.x * sx, box.y * sy);
      canvas.clipRect(Rect.fromLTWH(0, 0, box.width * sx, box.height * sy));
      CertificatePainter(
        project: project,
        row: row,
        index: indexes[row.id] ?? i,
        images: images,
      ).paint(canvas, Size(box.width * sx, box.height * sy));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CodeSheetPainter old) => true;
}

class CodeSheetThumbnail extends StatefulWidget {
  const CodeSheetThumbnail({
    super.key,
    required this.project,
    required this.rows,
  });
  final Project project;
  final List<Recipient> rows;
  @override
  State<CodeSheetThumbnail> createState() => _CodeSheetThumbnailState();
}

class _CodeSheetThumbnailState extends State<CodeSheetThumbnail> {
  Map<String, ui.Image> images = {};
  int token = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant CodeSheetThumbnail old) {
    super.didUpdateWidget(old);
    load();
  }

  Future<void> load() async {
    final request = ++token, loaded = <String, ui.Image>{};
    try {
      final active = widget.project.activeRows;
      for (final row in widget.rows) {
        loaded.addAll(
          await ImageCacheService.load(
            widget.project,
            row: row,
            index: active.indexWhere((r) => r.id == row.id),
            size: 2048,
            reuse: loaded,
          ),
        );
        if (!mounted || request != token) return;
      }
      if (mounted && request == token) {
        setState(() {
          images = loaded;
          error = null;
        });
      }
    } catch (_) {
      if (mounted && request == token) {
        setState(
          () => error = 'Some images could not load. Check the code options.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio:
        widget.project.codeLayout.pageWidth /
        widget.project.codeLayout.pageHeight,
    child: Semantics(
      label: 'Print page with ${widget.rows.length} codes',
      image: true,
      child:
          error == null
              ? CustomPaint(
                painter: CodeSheetPainter(widget.project, widget.rows, images),
              )
              : Center(child: Text(error!)),
    ),
  );
}
