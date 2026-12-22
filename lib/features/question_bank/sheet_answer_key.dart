import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/answer_key_parser.dart';
import '../../core/utils/question_import_utils.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise_type.dart';
import '../../models/question_bank_item.dart';
import '../../services/firestore_service.dart';

/// The worksheet's **Answer key** dialog: the admin types or pastes the
/// printed key; numbers follow the sheet order. Choice questions take a
/// letter (`1 D`, `11 √`, `41-45 ECBAD`); since Build 1B the writing
/// questions take their answer too: `71 书被妹妹拿走了` puts that
/// question's words in the order of the sentence, `76 长` sets the
/// accepted character. Owner 2026-11-24: the box opens filled with the
/// answers the worksheet already has ([SheetAnswerKeyPlan.keyText]), so the
/// admin only corrects what is wrong. Returns how many questions changed
/// (null when cancelled).
Future<int?> showSheetAnswerKeyDialog(
  BuildContext context,
  QuestionBankSheet sheet,
) async {
  final l = context.l10n;
  final controller = TextEditingController(text: SheetAnswerKeyPlan.keyText(sheet));
  final text = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.bankSheetAnswerKey),
      content: SizedBox(
        width: 460,
        child: TextField(
          controller: controller,
          autofocus: true,
          minLines: 4,
          maxLines: 12,
          decoration: InputDecoration(
            hintText: '1 D 2 A 3 C\n11 √ 12 ×\n41-45 ECBAD\n71 明天我去北京 / 我明天去北京\n76 长',
            helperText: '${l.bankSheetAnswerKeyHint} ${l.paperAnswerKeyWrittenHint}',
            helperMaxLines: 5,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: Text(l.bankSheetAnswerKeyApply),
        ),
      ],
    ),
  );
  controller.dispose();
  if (text == null || !context.mounted) return null;

  final choices = AnswerKeyParser.parse(text);
  final written = AnswerKeyParser.parseWritten(text);
  final messenger = ScaffoldMessenger.of(context);
  if (choices.isEmpty && written.isEmpty) {
    messenger.showSnackBar(SnackBar(content: Text(l.bankSheetAnswerKeyNone)));
    return 0;
  }
  final plan = SheetAnswerKeyPlan.of(sheet, choices: choices, written: written);
  final firestore = context.read<FirestoreService>();
  await firestore.updateQuestionBankAnswers(plan.indexes);
  await firestore.updateQuestionBankWrittenKeys(plan.fields);
  final changed = plan.indexes.length + plan.fields.length;
  messenger.showSnackBar(SnackBar(
    content: Text(plan.notMatched.isEmpty
        ? l.bankSheetAnswerKeyApplied(changed)
        : '${l.bankSheetAnswerKeyApplied(changed)} '
            '${l.paperAnswerKeyNotMatched(plan.notMatched.join(', '))}'),
  ));
  return changed;
}

/// What an answer key changes on a sheet (pure, unit tested).
class SheetAnswerKeyPlan {
  const SheetAnswerKeyPlan({
    required this.indexes,
    required this.fields,
    required this.notMatched,
  });

  /// Question id → index of the right choice.
  final Map<String, int> indexes;

  /// Question id → fields of a written answer.
  final Map<String, Map<String, Object>> fields;

  /// Numbers whose sentence does not use exactly that question's words.
  final List<int> notMatched;

  /// The key as the worksheet holds it now, in the format the dialog reads
  /// back: choice letters five per line (`1 D  2 A  3 C …`), true/false as
  /// √ / ×, then one line per writing answer (`71 我们一起去吧`, `76 长`).
  /// Free writing has no key and is left out. Applying this text unchanged
  /// changes nothing.
  static String keyText(QuestionBankSheet sheet) {
    final choices = <String>[];
    final written = <String>[];
    for (var i = 0; i < sheet.items.length; i++) {
      final item = sheet.items[i];
      final key = keyFor(item);
      if (key == null) continue;
      (_usesIndex(item.type) ? choices : written).add('${sheet.numberAt(i)} $key');
    }
    final lines = <String>[
      for (var i = 0; i < choices.length; i += 5)
        choices.sublist(i, (i + 5).clamp(0, choices.length)).join('  '),
      ...written,
    ];
    return lines.join('\n');
  }

  /// One question's key in the dialog's form (`D`, `√`, `我们一起去吧`,
  /// `明天我去 / 我明天去`, `长`, `想 | 要/想`), or null when it has none (free writing, no
  /// choice set). Shared with the answer-sheet check screen.
  static String? keyFor(QuestionBankItem item) {
    // Saved with no answer (owner 2026-12-21): the stored first choice is
    // not a key.
    if (item.keyMissing) return null;
    final q = item.question;
    switch (item.type) {
      case ExerciseType.multipleChoice ||
            ExerciseType.listening ||
            ExerciseType.matching ||
            ExerciseType.readingCloze:
        if (q.correctIndex < 0 || q.correctIndex >= q.options.length) return null;
        final trueFalse = q.options.length == 2 &&
            q.options.join() == QuestionImportUtils.trueFalseOptions.join();
        return trueFalse
            ? (q.correctIndex == 0 ? '√' : '×')
            : String.fromCharCode(65 + q.correctIndex);
      case ExerciseType.composeSentences:
        return q.segments.length > 1
            ? [q.segments.join(), ...q.altOrders].join(' / ')
            : null;
      case ExerciseType.typeHanzi || ExerciseType.typePinyin:
        // Every accepted answer, ` / ` between (2026-11-26).
        final accepted = [
          for (final o in q.options)
            if (o.trim().isNotEmpty) o.trim(),
        ];
        return accepted.isEmpty ? null : accepted.join(' / ');
      case ExerciseType.fillBlanks:
        // One answer per blank, `|` between blanks.
        return q.options.isEmpty ? null : q.options.join(' | ');
      default:
        return null;
    }
  }

  static bool _usesIndex(ExerciseType t) => switch (t) {
        ExerciseType.multipleChoice ||
        ExerciseType.listening ||
        ExerciseType.matching ||
        ExerciseType.readingCloze =>
          true,
        _ => false,
      };

  /// Accepted answers of a typed question: `长 / 常` gives both.
  static List<String> alternatives(String value) => [
        for (final a in value.split(RegExp(r'\s*[/／]\s*')))
          if (a.trim().isNotEmpty) a.trim(),
      ];

  static SheetAnswerKeyPlan of(
    QuestionBankSheet sheet, {
    required Map<int, int> choices,
    required Map<int, String> written,
  }) {
    final indexes = <String, int>{};
    for (final entry in choices.entries) {
      // By the printed number when the paper was scanned (owner 2026-12-21).
      final index = sheet.indexOfNumber(entry.key);
      if (index == null) continue;
      final item = sheet.items[index];
      if (!_usesIndex(item.type) || entry.value >= item.question.options.length) continue;
      if (item.question.correctIndex != entry.value || item.keyMissing) {
        indexes[item.id] = entry.value;
      }
    }
    final fields = <String, Map<String, Object>>{};
    final notMatched = <int>[];
    for (final entry in written.entries) {
      final index = sheet.indexOfNumber(entry.key);
      if (index == null) continue;
      final item = sheet.items[index];
      switch (item.type) {
        case ExerciseType.composeSentences:
          final key =
              AnswerKeyParser.wordOrder(item.question.segments, entry.value);
          if (key == null) {
            notMatched.add(entry.key);
          } else {
            fields[item.id] = {
              'question.segments': key.order,
              // The line is the whole key: an order taken out is removed.
              if (key.also.isNotEmpty || item.question.altOrders.isNotEmpty)
                'question.altOrders': key.also,
            };
          }
        case ExerciseType.typeHanzi || ExerciseType.typePinyin:
          final accepted = alternatives(entry.value);
          if (accepted.isNotEmpty) fields[item.id] = {'question.options': accepted};
        case ExerciseType.fillBlanks:
          final answers = [
            for (final a in entry.value.split(RegExp(r'\s*[|｜]\s*')))
              if (a.trim().isNotEmpty) a.trim(),
          ];
          // One answer per blank, as the player draws them; else it is
          // listed as not matched and nothing is changed.
          final blanks =
              ExerciseType.blankMark.allMatches(item.question.prompt).length;
          if (answers.length != blanks) {
            notMatched.add(entry.key);
          } else {
            fields[item.id] = {'question.options': answers};
          }
        default:
          break;
      }
    }
    return SheetAnswerKeyPlan(
      indexes: indexes,
      fields: fields,
      notMatched: notMatched,
    );
  }
}
