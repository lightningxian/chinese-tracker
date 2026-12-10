import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

/// Starts the PDF engine (pdfium, ~1.8 MB on the web) the first time a PDF
/// is opened, not at app start (2026-12-10): only the admin's scan and
/// answer-sheet screens read PDFs, so every other visitor skips the
/// download.
Future<void>? _ready;

Future<void> ensurePdfEngine() => _ready ??= _start();

Future<void> _start() async {
  try {
    await pdfrxFlutterInitialize();
  } on MissingPluginException {
    // Unit tests have no platform plugins (path_provider); pdfrx then
    // starts by itself on first use, as it did there before.
  }
}

/// [PdfDocument.openData] after [ensurePdfEngine].
Future<PdfDocument> openPdfData(Uint8List bytes) async {
  await ensurePdfEngine();
  return PdfDocument.openData(bytes);
}
