enum ExportFormat { pdf, jpg, png }

enum ExportSizePreset { original, a4Portrait, a4Landscape, letter, a3 }

class ExportOptions {
  const ExportOptions({
    this.format = ExportFormat.pdf,
    this.quality = 90,
    this.dpi = 300,
    this.sizePreset = ExportSizePreset.original,
    this.onePdfPerCertificate = false,
    this.zipBundle = false,
    this.filenamePattern = '{project}_{Name}_{#}',
  });

  final ExportFormat format;
  final int quality;
  final int dpi;
  final ExportSizePreset sizePreset;
  final bool onePdfPerCertificate;
  final bool zipBundle;
  final String filenamePattern;

  ExportOptions copyWith({
    ExportFormat? format,
    int? quality,
    int? dpi,
    ExportSizePreset? sizePreset,
    bool? onePdfPerCertificate,
    bool? zipBundle,
    String? filenamePattern,
  }) {
    return ExportOptions(
      format: format ?? this.format,
      quality: quality ?? this.quality,
      dpi: dpi ?? this.dpi,
      sizePreset: sizePreset ?? this.sizePreset,
      onePdfPerCertificate: onePdfPerCertificate ?? this.onePdfPerCertificate,
      zipBundle: zipBundle ?? this.zipBundle,
      filenamePattern: filenamePattern ?? this.filenamePattern,
    );
  }
}
