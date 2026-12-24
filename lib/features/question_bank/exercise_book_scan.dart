import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/worksheet_import_platform.dart';
import '../../l10n/l10n.dart';
import '../../models/worksheet_import_stage.dart';
import '../../services/auth_service.dart';
import '../../services/exercise_book/book_page.dart';
import '../../services/exercise_book/book_pictures.dart';
import '../../services/exercise_book/exercise_book.dart';
import '../../services/exercise_book/exercise_book_reader.dart';
import '../teacher/widgets/worksheet_import_progress_dialog.dart';
import 'exercise_book_check_screen.dart';

/// Exercise Books (owner 2026-12-24): when [bytes] is one of the centre's
/// Exercise Book PDFs, reads its own text, shows the check page and saves
/// its worksheets. Every scan button looks here first; `isBook: false` means
/// the file is something else and the caller reads it its own way. [answers]
/// is the answer PDF chosen with it, if any. Admin, web only.
Future<({bool isBook, List<String>? codes})> scanExerciseBook(
  BuildContext context, {
  required String ownerId,
  required Uint8List bytes,
  required String fileName,
  Uint8List? answers,
}) async {
  WorksheetImportPlatform.ensureSupportedFor(
      context.read<AuthService>().appUser);
  const other = (isBook: false, codes: null);
  if (!_isPdf(bytes)) return other;

  final l = context.l10n;
  final progress = ValueNotifier(
    WorksheetImportStage.reading(0, detail: l.paperOpening),
  );
  unawaited(showWorksheetImportProgress(
    context: context,
    fileName: fileName,
    progress: progress,
  ));
  ExerciseBook? book;
  try {
    // The first pages say what it is; another file is not read further.
    final head = await BookPage.read(bytes, maxPages: 3);
    if (ExerciseBookReader.codeOf(head) != null) {
      final pages = await BookPage.read(bytes);
      final key = answers == null ? null : await BookPage.read(answers);
      book = ExerciseBookReader.read(pages, answers: key);
      if (book != null) {
        book = await BookPictures.cut(
          book,
          bytes,
          onPicture: (done, count) => progress.value =
              WorksheetImportStage.reading(done / count,
                  detail: l.bookScanPicture(done, count)),
        );
      }
    }
  } catch (e) {
    // The other readers say what is wrong with the file.
    debugPrint('Exercise Book reader: $e');
    book = null;
  }
  if (!context.mounted) return (isBook: true, codes: null);
  Navigator.of(context, rootNavigator: true).pop();
  if (book == null) return other;

  final found = book;
  final codes = await Navigator.of(context, rootNavigator: true)
      .push<List<String>>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ExerciseBookCheckScreen(book: found, ownerId: ownerId),
  ));
  if (codes != null && codes.isNotEmpty && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.bookScanSaved(codes.length))),
    );
  }
  return (isBook: true, codes: codes);
}

bool _isPdf(Uint8List bytes) =>
    bytes.length > 4 &&
    bytes[0] == 0x25 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x44 &&
    bytes[3] == 0x46;
