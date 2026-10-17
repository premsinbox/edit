import 'dart:ui';

class AppConstants {
  const AppConstants._();

  static const appName = 'Bulk Certificate Editor';
  static const projectsFolder = 'bulk_certificate_editor';
  static const pageWidth = 1123.0;
  static const pageHeight = 794.0;
  static const pageSize = Size(pageWidth, pageHeight);
  static const autosaveDelay = Duration(milliseconds: 800);
  static const maxUndoSteps = 80;
  static const maxVersionSnapshots = 15;
  static const trashRetention = Duration(days: 30);
  static const pdfSplitEvery = 150;

  static const dpiPresets = [150, 300, 600];
  static const swatches = <int>[
    0xFF0A0A0A,
    0xFF404040,
    0xFF7A5C1E,
    0xFFB91C1C,
    0xFF1D4ED8,
    0xFF15803D,
    0xFFFFFFFF,
  ];
}
