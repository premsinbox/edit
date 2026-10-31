import 'dart:math' as math;

class CodeOptions {
  CodeOptions({
    this.enabled = false,
    this.kind = 'qr',
    this.background = 0xffffffff,
    this.margin = 4,
    this.correction = 'H',
    this.label = false,
    this.labelText = '',
    this.logoPath = '',
    this.rejectDuplicates = false,
  });
  bool enabled, label, rejectDuplicates;
  String kind, correction, labelText, logoPath;
  int background;
  double margin;
  bool get matrix => kind == 'qr' || kind == 'data-matrix';
  static const types = {
    'qr': 'QR Code',
    'code128': 'Code 128',
    'code39': 'Code 39',
    'ean13': 'EAN-13',
    'upca': 'UPC-A',
    'data-matrix': 'Data Matrix',
  };
  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'kind': kind,
    'background': background,
    'margin': margin,
    'correction': correction,
    'label': label,
    'labelText': labelText,
    'logoPath': logoPath,
    'rejectDuplicates': rejectDuplicates,
  };
  factory CodeOptions.fromJson(Map<String, dynamic>? j) {
    j ??= {};
    return CodeOptions(
      enabled: j['enabled'] ?? false,
      kind: j['kind'] ?? 'qr',
      background: j['background'] ?? 0xffffffff,
      margin: (j['margin'] as num? ?? 4).toDouble(),
      correction: j['correction'] ?? 'H',
      label: j['label'] ?? false,
      labelText: j['labelText'] ?? '',
      logoPath: j['logoPath'] ?? '',
      rejectDuplicates: j['rejectDuplicates'] ?? false,
    );
  }
  CodeOptions copy() => CodeOptions.fromJson(toJson());
}

class CodeLayout {
  CodeLayout({
    this.width = 40,
    this.height = 40,
    this.unit = 'mm',
    this.dpi = 300,
    this.layout = 'single',
    this.columns = 3,
    this.rows = 6,
    this.gapX = 2,
    this.gapY = 2,
    this.margin = 10,
    this.sheetWidth = 210,
    this.sheetHeight = 297,
    this.scanEach = false,
    this.fitToPage = false,
  });
  double width, height, gapX, gapY, margin, sheetWidth, sheetHeight;
  String unit, layout;
  int dpi, columns, rows;
  bool scanEach, fitToPage;
  bool customCertificate = false;
  double get widthMm => mm(width, unit, dpi);
  double get heightMm => mm(height, unit, dpi);
  static double mm(double value, String unit, int dpi) => switch (unit) {
    'cm' => value * 10,
    'inch' => value * 25.4,
    'px' => value * 25.4 / dpi,
    _ => value,
  };
  static double fromMm(double value, String unit, int dpi) => switch (unit) {
    'cm' => value / 10,
    'inch' => value / 25.4,
    'px' => value * dpi / 25.4,
    _ => value,
  };
  int get capacity => layout == 'sheet' ? columns * rows : 1;
  double get pageWidth => layout == 'sheet' ? sheetWidth : widthMm;
  double get pageHeight => layout == 'sheet' ? sheetHeight : heightMm;
  double get cellWidth =>
      layout == 'sheet' && fitToPage
          ? (sheetWidth - 2 * margin - (columns - 1) * gapX) / columns
          : widthMm;
  double get cellHeight =>
      layout == 'sheet' && fitToPage
          ? (sheetHeight - 2 * margin - (rows - 1) * gapY) / rows
          : heightMm;
  ({double x, double y, double width, double height}) cell(int index) {
    final scale =
        layout == 'sheet' && fitToPage
            ? math.min(cellWidth / widthMm, cellHeight / heightMm)
            : 1.0;
    final w = widthMm * scale, h = heightMm * scale;
    return (
      x:
          layout == 'sheet'
              ? margin +
                  (index % columns) * (cellWidth + gapX) +
                  (cellWidth - w) / 2
              : 0,
      y:
          layout == 'sheet'
              ? margin +
                  (index ~/ columns) * (cellHeight + gapY) +
                  (cellHeight - h) / 2
              : 0,
      width: w,
      height: h,
    );
  }

  String get preset =>
      layout != 'sheet'
          ? (layout == 'roll' ? 'roll' : 'single')
          : fitToPage && columns == 3 && rows == 3
          ? '3x3'
          : fitToPage && columns == 3 && rows == 4
          ? '3x4'
          : 'custom';
  void usePreset(String preset) {
    if (preset == 'single') {
      layout = 'single';
      return;
    }
    layout = 'sheet';
    if (preset == '3x3' || preset == '3x4') {
      columns = 3;
      rows = preset == '3x3' ? 3 : 4;
      fitToPage = true;
      // Preserve a valid chosen sheet; start on A4 for a fresh project.
      if (!sheetWidth.isFinite || sheetWidth <= 0) sheetWidth = 210;
      if (!sheetHeight.isFinite || sheetHeight <= 0) sheetHeight = 297;
      if (!margin.isFinite ||
          margin < 0 ||
          margin * 2 >= math.min(sheetWidth, sheetHeight)) {
        margin = 10;
      }
      if (!gapX.isFinite || gapX < 0 || gapX * 2 + 2 * margin >= sheetWidth) {
        gapX = 2;
      }
      if (!gapY.isFinite ||
          gapY < 0 ||
          gapY * (rows - 1) + 2 * margin >= sheetHeight) {
        gapY = 2;
      }
    }
  }

  String? get error {
    final values = [
      widthMm,
      heightMm,
      pageWidth,
      pageHeight,
      gapX,
      gapY,
      margin,
    ];
    if (values.any((v) => !v.isFinite) ||
        widthMm <= 0 ||
        heightMm <= 0 ||
        ![150, 300, 600].contains(dpi)) {
      return 'Choose positive dimensions and 150, 300 or 600 DPI.';
    }
    if (widthMm > 2000 ||
        heightMm > 2000 ||
        pageWidth > 2000 ||
        pageHeight > 2000) {
      return 'The maximum dimension is 2000 mm.';
    }
    if (layout == 'sheet' &&
        (columns < 1 ||
            rows < 1 ||
            capacity > 1000 ||
            gapX < 0 ||
            gapY < 0 ||
            margin < 0)) {
      return 'Choose 1–1000 cells per sheet and nonnegative spacing.';
    }
    if (layout == 'sheet' && fitToPage && (cellWidth <= 0 || cellHeight <= 0)) {
      return 'The spacing leaves no room for codes. Reduce gaps or margins.';
    }
    if (layout == 'sheet' &&
        !fitToPage &&
        (columns * widthMm + (columns - 1) * gapX + 2 * margin >
                sheetWidth + .001 ||
            rows * heightMm + (rows - 1) * gapY + 2 * margin >
                sheetHeight + .001)) {
      return 'The labels do not fit. Reduce rows, columns, gaps or margins, or enlarge the sheet.';
    }
    final pixels = widthMm * dpi / 25.4 * heightMm * dpi / 25.4;
    if (pixels > 65000000 || math.min(widthMm, heightMm) * dpi / 25.4 < 8) {
      return 'Choose a label size between 8 pixels and 65 megapixels.';
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'width': width,
    'height': height,
    'unit': unit,
    'dpi': dpi,
    'layout': layout,
    'columns': columns,
    'rows': rows,
    'gapX': gapX,
    'gapY': gapY,
    'margin': margin,
    'sheetWidth': sheetWidth,
    'sheetHeight': sheetHeight,
    'scanEach': scanEach,
    'fitToPage': fitToPage,
    'customCertificate': customCertificate,
  };
  factory CodeLayout.fromJson(Map<String, dynamic>? j) {
    j ??= {};
    double n(String k, double d) => (j![k] as num? ?? d).toDouble();
    final result = CodeLayout(
      width: n('width', 40),
      height: n('height', 40),
      unit: j['unit'] ?? 'mm',
      dpi: j['dpi'] ?? 300,
      layout: j['layout'] ?? 'single',
      columns: j['columns'] ?? 3,
      rows: j['rows'] ?? 6,
      gapX: n('gapX', 2),
      gapY: n('gapY', 2),
      margin: n('margin', 10),
      sheetWidth: n('sheetWidth', 210),
      sheetHeight: n('sheetHeight', 297),
      scanEach: j['scanEach'] ?? false,
      fitToPage: j['fitToPage'] ?? false,
    );
    result.customCertificate = j['customCertificate'] ?? false;
    return result;
  }
}
