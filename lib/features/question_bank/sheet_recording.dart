import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/load_errors.dart';
import '../../l10n/l10n.dart';
import '../../models/question_bank_item.dart';
import '../../services/firestore_service.dart';
import '../../services/question_bank_media_service.dart';

/// Uploads a worksheet's listening recording and puts it on its listening
/// questions. [picked] is a file chosen earlier (owner 2026-12-21: chosen
/// together with the paper); without it the admin chooses one now.
/// Returns whether the recording was saved.
Future<bool> uploadSheetRecording(
  BuildContext context, {
  required String ownerId,
  required QuestionBankSheet sheet,
  PickedMedia? picked,
}) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final media = context.read<QuestionBankMediaService>();
  final firestore = context.read<FirestoreService>();
  // A paper's recording can be large (up to 60 MB): show the upload.
  final progress = ValueNotifier<double>(0);
  var dialogOpen = false;
  try {
    final file = picked ?? await media.pickAudio();
    if (!context.mounted) return false;
    dialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: Text(l.paperUploadingRecording),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (_, v, __) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: v),
              const SizedBox(height: 8),
              Text('${(v * 100).round()}%'),
            ],
          ),
        ),
      ),
    );
    final url = await media.uploadPickedAudio(ownerId, file,
        onProgress: (v) => progress.value = v);
    if (dialogOpen) navigator.pop();
    dialogOpen = false;
    await setSheetRecording(firestore, sheet, url);
    return true;
  } on QuestionBankMediaCancelledException {
    return false;
  } catch (e) {
    if (dialogOpen) navigator.pop();
    messenger.showSnackBar(
        SnackBar(content: Text(l.bankEditorUploadFailed(friendlyError(e)))));
    return false;
  } finally {
    progress.dispose();
  }
}

/// Stores (or clears, [url] null) the recording on the listening questions
/// of the sheet, and clears it from any other question that still carries
/// it.
Future<void> setSheetRecording(
  FirestoreService firestore,
  QuestionBankSheet sheet,
  String? url,
) async {
  final targets = sheet.listeningItems.map((i) => i.id).toSet();
  final others = [
    for (final i in sheet.items)
      if (!targets.contains(i.id) && (i.sectionAudioUrl?.isNotEmpty ?? false))
        i.id,
  ];
  if (others.isNotEmpty) {
    await firestore.setQuestionBankSectionAudio(others, null);
  }
  await firestore.setQuestionBankSectionAudio(targets, url);
}
