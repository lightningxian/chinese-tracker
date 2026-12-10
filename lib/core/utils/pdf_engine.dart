import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

/// Starts the PDF engine (pdfium, ~1.8 MB on the web) the first time a PDF
/// is opened, not at app start: only the admin's scan and answer-sheet
/// screens read PDFs, so every other visitor skips the download.
Future<void>? _ready;

Future<void> ensurePdfEngine() => _ready ??= pdfrxFlutterInitialize();

/// [PdfDocument.openData] after [ensurePdfEngine].
Future<PdfDocument> openPdfData(Uint8List bytes) async {
  await ensurePdfEngine();
  return PdfDocument.openData(bytes);
}
