import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/worksheet_import_platform.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/question_bank_item.dart';
import '../../models/worksheet_import_stage.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/hsk_paper/hsk_paper_import.dart';
import '../../services/hsk_paper/hsk_paper_reader.dart';
import '../../services/hsk_paper/paper_draft_service.dart';
import '../../services/question_bank_media_service.dart';
import '../teacher/widgets/worksheet_import_progress_dialog.dart';
import '../teacher/worksheet_scan_flow.dart';
import 'hsk_paper_proofread_screen.dart';
import 'question_bank_bulk_import.dart';
import 'sheet_answer_key.dart';
import 'answer_sheet_screen.dart';
import 'exercise_book_scan.dart';
import 'sheet_recording.dart';
import '../../core/theme/app_theme.dart';
import '../../services/answer_sheet_service.dart';
import '../../core/utils/load_errors.dart';

/// **Scan paper** (Build 1B): the built-in reader. The admin picks the
/// paper's PDF; every page is read in the browser (nothing leaves the
/// computer); the proofreading screen shows what was read against the
/// format; saving makes one worksheet in the bank; the answer key is
/// offered right after. Admin, web only. Returns the sheet code, or null.
Future<String?> runHskPaperScan(
  BuildContext context, {
  required String ownerId,
}) async {
  final l = context.l10n;
  final user = context.read<AuthService>().appUser;
  if (!WorksheetImportPlatform.isSupportedFor(user)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.worksheetUploadUnsupported)),
    );
    return null;
  }
  // Owner 2026-12-21: the paper, its answer sheet and its recording are
  // chosen together; after saving, the recording is put on the listening
  // questions and the answer sheet opens on its check screen.
  final files = await showDialog<_PaperFiles>(
    context: context,
    builder: (_) => _PaperFilesDialog(user: user),
  );
  if (files == null || !context.mounted) return null;
  final file = files.paper;
  final bytes = file.bytes!;

  // Owner 2026-12-24: the centre's own Exercise Books carry their text, so
  // they are read from it, not from a picture of the page.
  final book = await scanExerciseBook(
    context,
    ownerId: ownerId,
    bytes: bytes,
    fileName: file.name,
    answers: files.answers?.bytes,
  );
  if (!context.mounted) return book.codes?.firstOrNull;
  if (book.isBook) {
    if (files.recording != null && book.codes != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.bookScanRecordingUnused)),
      );
    }
    return book.codes?.firstOrNull;
  }

  final progress = ValueNotifier(
    WorksheetImportStage.reading(0, detail: l.paperOpening),
  );
  unawaited(showWorksheetImportProgress(
    context: context,
    fileName: file.name,
    progress: progress,
  ));
  final started = DateTime.now();
  List<PaperPage> pages;
  final reader = HskPaperReader();
  try {
    pages = await reader.readPdf(
      bytes,
      onProgress: (fraction, page, count) {
        progress.value = WorksheetImportStage.reading(
          fraction,
          detail: l.paperReadingPage(page, count),
        );
      },
    );
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.paperReadFailed(friendlyError(e)))),
      );
    }
    return null;
  }
  final readSeconds = DateTime.now().difference(started).inSeconds;
  debugPrint('HSK paper reader: ${pages.length} pages in $readSeconds s '
      '(${reader.engineUsed})');
  if (!context.mounted) return null;
  Navigator.of(context, rootNavigator: true).pop();

  final draft = HskPaperImport.draftFrom(pages, fileName: file.name);
  if (draft.slots.isEmpty) {
    // Not an HSK paper (no `第 a-b 题` blocks): one of the centre's own
    // worksheets (fill in, true/false, word order…). The worksheet reader
    // knows those forms (docs/WORKSHEET_FORMS.md), so the same file goes
    // there instead of stopping here.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.paperReadAsWorksheet)),
    );
    final result =
        await reviewWorksheetFile(context, bytes: bytes, fileName: file.name);
    if (result == null || !context.mounted) return null;
    final codes = await addReviewedWorksheetToBank(
      context,
      ownerId: ownerId,
      result: result,
    );
    return codes == null || codes.isEmpty ? null : codes.first;
  }
  final vm = HskPaperProofreadViewModel(
    pages: pages,
    draft: draft,
    pdfBytes: bytes,
    fileName: file.name,
    readSeconds: readSeconds,
    engine: reader.engineUsed,
  );
  return _proofreadAndSave(context, vm,
      ownerId: ownerId, readSeconds: readSeconds, files: files);
}

/// Owner 2026-11-24: opens an unfinished scan again (no reading: the pages
/// are drawn from its PDF) on the proofreading screen.
Future<String?> resumePaperDraft(
  BuildContext context, {
  required String ownerId,
  required String draftId,
}) async {
  final l = context.l10n;
  final progress = ValueNotifier(WorksheetImportStage.reading(0, detail: l.paperOpening));
  unawaited(showWorksheetImportProgress(
    context: context,
    fileName: l.paperDraftsTitle,
    progress: progress,
  ));
  LoadedPaperDraft loaded;
  try {
    loaded = await PaperDraftService().load(draftId, onPage: (page, count) {
      progress.value = WorksheetImportStage.reading(
        (page - 1) / count,
        detail: l.paperReadingPage(page, count),
      );
    });
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.paperReadFailed(friendlyError(e)))));
    }
    return null;
  }
  if (!context.mounted) return null;
  Navigator.of(context, rootNavigator: true).pop();
  final vm = HskPaperProofreadViewModel(
    pages: loaded.pages,
    draft: loaded.draft,
    pdfBytes: loaded.pdfBytes,
    fileName: loaded.fileName,
    readSeconds: loaded.readSeconds,
    engine: loaded.engine,
  )
    ..draftId = loaded.id
    ..edited.addAll(loaded.edited)
    ..drawnBoxes.addAll(loaded.drawnBoxes);
  return _proofreadAndSave(context, vm, ownerId: ownerId, readSeconds: loaded.readSeconds);
}

Future<String?> _proofreadAndSave(
  BuildContext context,
  HskPaperProofreadViewModel vm, {
  required String ownerId,
  required int readSeconds,
  _PaperFiles? files,
}) async {
  final l = context.l10n;
  final media = context.read<QuestionBankMediaService>();
  // Owner 2026-11-24: over the whole window (inside the admin frame its
  // right side, with Save, fell off the screen).
  final result = await Navigator.of(context, rootNavigator: true).push<HskProofreadResult>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => HskPaperProofreadScreen(
        viewModel: vm,
        ownerId: ownerId,
        upload: (png, name) => media.uploadBytes(
          ownerId,
          png,
          fileName: name,
          contentType: 'image/png',
        ),
      ),
    ),
  );
  if (result == null || !context.mounted) {
    vm.dispose();
    return null;
  }

  final firestore = context.read<FirestoreService>();
  try {
    await firestore.addQuestionBankItems(result.items);
  } catch (e) {
    // Owner 2026-11-24: keep the work when the bank refuses the save.
    final draftId = vm.draftId;
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 12),
        content: Text(l.paperBankSaveFailed(friendlyError(e))),
      ));
    }
    debugPrint('HSK paper reader: bank save failed: $e (draft $draftId)');
    return null;
  }
  final draftId = vm.draftId;
  if (draftId != null) {
    try {
      await PaperDraftService().delete(draftId);
    } catch (_) {
      // The draft stays in the list; it can be deleted there.
    }
  }
  final code = result.items.isEmpty ? null : result.items.first.sheetCode;
  debugPrint('HSK paper reader: saved ${result.items.length} questions; '
      '${result.untouched} of ${result.total} needed no correction; '
      'proofreading ${result.duration.inMinutes} min ${result.duration.inSeconds % 60} s');
  if (!context.mounted) return code;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    duration: const Duration(seconds: 8),
    content: Text(l.paperSaved(
      result.items.length,
      result.untouched,
      result.total,
      result.duration.inMinutes,
      readSeconds,
    )),
  ));

  Future<QuestionBankSheet?> savedSheet() async {
    final bank = await firestore.watchQuestionBank(ownerId).first;
    return QuestionBankSheet.group(bank).where((s) => s.key == code).firstOrNull;
  }

  // Owner 2026-12-21: the recording and the answer sheet chosen with the
  // paper.
  final recording = files?.recording;
  final answers = files?.answers;
  if (code != null && (recording != null || answers != null)) {
    var sheet = await savedSheet();
    if (sheet != null && recording != null && context.mounted) {
      final saved = await uploadSheetRecording(context,
          ownerId: ownerId, sheet: sheet, picked: recording);
      if (saved && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l.paperRecordingAdded)));
        sheet = await savedSheet() ?? sheet;
      }
    }
    if (sheet != null && answers != null && context.mounted) {
      await checkAnswerSheet(context, sheet, preset: answers);
      return code;
    }
  }
  if (code == null || !context.mounted) return code;

  // Owner 2026-12-21: ask only when questions still have no answer, and say
  // how many (a paper with every answer marked while proofreading is ready).
  final saved = await savedSheet();
  final missing = saved?.missingAnswerNumbers ?? const <int>[];
  if (saved == null || missing.isEmpty || !context.mounted) return code;
  final now = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.bankMissingAnswersTitle(missing.length)),
      content: Text(l.paperMissingAnswersBody(missing.join(', '))),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.paperLater),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l.bankSheetAnswerKey),
        ),
      ],
    ),
  );
  if (now != true || !context.mounted) return code;
  await showSheetAnswerKeyDialog(context, saved);
  return code;
}


/// Owner 2026-11-24: **Unfinished scans**: open a draft again or delete it.
Future<void> showPaperDrafts(BuildContext context, {required String ownerId}) async {
  final l = context.l10n;
  final service = PaperDraftService();
  final picked = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.paperDraftsTitle),
      content: SizedBox(
        width: 560,
        child: StreamBuilder<List<PaperDraftInfo>>(
          stream: service.watchDrafts(),
          builder: (ctx, snap) {
            final list = snap.data ?? const <PaperDraftInfo>[];
            if (!snap.hasData) return const LinearProgressIndicator();
            if (list.isEmpty) return Text(l.paperDraftsNone);
            return ListView(
              shrinkWrap: true,
              children: [
                for (final d in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(d.code.isEmpty ? d.fileName : '${d.code} · ${d.fileName}'),
                    subtitle: Text(l.paperDraftLine(
                      d.questions,
                      d.toCheck,
                      d.answered,
                      d.savedAt == null ? '' : MaterialLocalizations.of(ctx).formatShortDate(d.savedAt!),
                    )),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: l.timetableDelete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: ctx,
                              builder: (c2) => AlertDialog(
                                title: Text(l.paperDraftDeleteTitle),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(c2, false),
                                      child: Text(l.commonCancel)),
                                  FilledButton(
                                      onPressed: () => Navigator.pop(c2, true),
                                      child: Text(l.timetableDelete)),
                                ],
                              ),
                            );
                            if (ok == true) await service.delete(d.id);
                          },
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, d.id),
                          child: Text(l.paperDraftOpen),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.teacherAttClose)),
      ],
    ),
  );
  if (picked == null || !context.mounted) return;
  await resumePaperDraft(context, ownerId: ownerId, draftId: picked);
}

/// The files of one paper (owner 2026-12-21): the question paper (needed),
/// its answer sheet and its listening recording (both may come later).
class _PaperFiles {
  const _PaperFiles(this.paper, {this.answers, this.recording});
  final PlatformFile paper;
  final PickedAnswerSheet? answers;
  final PickedMedia? recording;
}

class _PaperFilesDialog extends StatefulWidget {
  const _PaperFilesDialog({required this.user});

  final AppUser? user;

  @override
  State<_PaperFilesDialog> createState() => _PaperFilesDialogState();
}

class _PaperFilesDialogState extends State<_PaperFilesDialog> {
  PlatformFile? _paper;
  PickedAnswerSheet? _answers;
  PickedMedia? _recording;
  String? _error;

  Future<void> _pickPaper() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    if (file == null || !mounted) return;
    setState(() {
      _paper = file.bytes == null ? null : file;
      _error = file.bytes == null ? context.l10n.worksheetCouldNotReadFile : null;
    });
  }

  Future<void> _pickAnswers() async {
    try {
      final picked = await AnswerSheetService().pick(widget.user);
      if (picked != null && mounted) setState(() => _answers = picked);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _pickRecording() async {
    try {
      final picked = await context.read<QuestionBankMediaService>().pickAudio();
      if (mounted) setState(() => _recording = picked);
    } on QuestionBankMediaCancelledException {
      // nothing chosen
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.paperFilesTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, minWidth: 320),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FileRow(
              number: 1,
              label: l.paperFileQuestions,
              hint: l.paperFileNeeded,
              name: _paper?.name,
              icon: Icons.description_outlined,
              onPick: _pickPaper,
              onClear: null,
            ),
            _FileRow(
              number: 2,
              label: l.paperFileAnswers,
              hint: l.paperFileOptional,
              name: _answers?.name,
              icon: Icons.fact_check_outlined,
              onPick: _pickAnswers,
              onClear: _answers == null ? null : () => setState(() => _answers = null),
            ),
            _FileRow(
              number: 3,
              label: l.paperFileListening,
              hint: l.paperFileOptional,
              name: _recording?.name,
              icon: Icons.headphones_outlined,
              onPick: _pickRecording,
              onClear:
                  _recording == null ? null : () => setState(() => _recording = null),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: AppColors.error, fontSize: 12)),
            ],
            const SizedBox(height: 8),
            Text(
              l.paperFilesNote,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton.icon(
          onPressed: _paper == null
              ? null
              : () => Navigator.pop(
                    context,
                    _PaperFiles(_paper!, answers: _answers, recording: _recording),
                  ),
          icon: const Icon(Icons.document_scanner_outlined, size: 18),
          label: Text(l.paperFilesStart),
        ),
      ],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.number,
    required this.label,
    required this.hint,
    required this.name,
    required this.icon,
    required this.onPick,
    required this.onClear,
  });

  final int number;
  final String label;
  final String hint;
  final String? name;
  final IconData icon;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final chosen = name != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(chosen ? Icons.check_circle : icon,
              color: chosen ? AppColors.success : AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$number. $label',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  name ?? hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: chosen ? AppColors.navy : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (onClear != null)
            IconButton(
              tooltip: l.paperFileRemove,
              onPressed: onClear,
              icon: const Icon(Icons.close, size: 18),
            ),
          OutlinedButton(
            onPressed: onPick,
            child: Text(chosen ? l.paperFileChange : l.paperFileChoose),
          ),
        ],
      ),
    );
  }
}
