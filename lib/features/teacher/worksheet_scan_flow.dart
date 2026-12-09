import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/worksheet_import_platform.dart';
import '../../l10n/l10n.dart';
import '../../models/worksheet_import_stage.dart';
import '../../services/auth_service.dart';
import '../../services/worksheet_import_service.dart';
import 'widgets/worksheet_import_progress_dialog.dart';
import 'worksheet_import_review_screen.dart';
import '../../core/utils/load_errors.dart';

/// Pick a worksheet (PDF, Word, image), read it on the device, let the admin
/// review what the scanner detected, and return the confirmed result.
/// Returns null when the admin cancels or nothing could be read. Shared by
/// the question bank, the quiz editor and the exercise form.
Future<WorksheetImportReviewResult?> scanWorksheet(BuildContext context) async {
  final user = context.read<AuthService>().appUser;
  final l = context.l10n;
  if (!WorksheetImportPlatform.isSupportedFor(user)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.worksheetUploadUnsupported)),
    );
    return null;
  }

  final picked = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: WorksheetImportService.allowedExtensions.toList(),
    withData: true,
  );
  if (picked == null || picked.files.isEmpty || !context.mounted) return null;

  final file = picked.files.first;
  final bytes = file.bytes;
  if (bytes == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.worksheetCouldNotReadFile)),
    );
    return null;
  }
  return reviewWorksheetFile(context, bytes: bytes, fileName: file.name);
}

/// Read a worksheet file already in memory (text layer first, OCR for a
/// scan) and open the review. Also used by **Scan paper** when the file is
/// a centre worksheet rather than an HSK paper.
Future<WorksheetImportReviewResult?> reviewWorksheetFile(
  BuildContext context, {
  required Uint8List bytes,
  required String fileName,
}) async {
  final l = context.l10n;
  final progress = ValueNotifier(WorksheetImportStage.prepare());
  unawaited(
    showWorksheetImportProgress(
      context: context,
      fileName: fileName,
      progress: progress,
    ),
  );

  try {
    final text =
        await context.read<WorksheetImportService>().extractTextFromWorksheet(
              bytes: bytes,
              fileName: fileName,
              onProgress: (s) => progress.value = s,
            );
    progress.value = WorksheetImportStage.analyze();
    if (!context.mounted) return null;
    // The dialog lives on the root navigator (showDialog default); the
    // calling screen may sit in the shell's nested navigator, so a plain
    // Navigator.of(context).pop() would miss it and leave it open forever.
    Navigator.of(context, rootNavigator: true).pop();

    final result = await Navigator.of(context, rootNavigator: true)
        .push<WorksheetImportReviewResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WorksheetImportReviewScreen(
          extractedText: text,
          fileName: fileName,
        ),
      ),
    );
    if (result == null ||
        result.action != WorksheetImportReviewAction.importQuestions ||
        result.parseResult == null) {
      return null;
    }
    return result;
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).popUntil(
        (route) => route is! PopupRoute || route.isFirst,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.worksheetImportFailed(friendlyError(e)))),
      );
    }
    return null;
  }
}
