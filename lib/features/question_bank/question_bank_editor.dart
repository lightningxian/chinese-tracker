import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_exercises.dart';
import '../../models/exercise_category.dart';
import '../../models/exercise_skill_category.dart';
import '../../models/exercise_type.dart';
import '../../models/question_bank_item.dart';
import '../../services/firestore_service.dart';
import '../../services/question_bank_media_service.dart';
import '../../core/widgets/discard_guard.dart';
import '../../core/utils/load_errors.dart';
import 'question_bank_draft.dart';
import 'question_bank_text.dart';

/// Opens the question editor as a bottom sheet. [existing] edits that
/// question; [sheet] adds a new question to that worksheet (type, level, skill
/// and tags start from the sheet and the question goes last).
Future<void> showQuestionBankEditor(
  BuildContext context, {
  required String ownerId,
  QuestionBankItem? existing,
  QuestionBankSheet? sheet,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    constraints: const BoxConstraints(maxWidth: 760),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => QuestionBankEditorSheet(
      ownerId: ownerId,
      existing: existing,
      sheet: sheet,
    ),
  );
}

/// Create or edit one bank question. The fields follow the type:
/// choices with one correct answer, a shared word bank for matching and fill
/// in the blank, sentence parts for compose, a pinyin hint with accepted
/// answers for type the hanzi, the required word for picture sentences.
class QuestionBankEditorSheet extends StatefulWidget {
  const QuestionBankEditorSheet({
    super.key,
    required this.ownerId,
    this.existing,
    this.sheet,
  });

  final String ownerId;
  final QuestionBankItem? existing;

  /// Worksheet a new question is added to (ignored when [existing] is set).
  final QuestionBankSheet? sheet;

  @override
  State<QuestionBankEditorSheet> createState() =>
      _QuestionBankEditorSheetState();
}

class _QuestionBankEditorSheetState extends State<QuestionBankEditorSheet> {
  static const _maxOptions = 6;

  final _formKey = GlobalKey<FormState>();
  final _promptController = TextEditingController();
  final _tagsController = TextEditingController();
  final _keywordController = TextEditingController();
  final _blankController = TextEditingController();
  final _explanationController = TextEditingController();

  /// Free writing (essay): a text shown for a set time, then hidden (HSK 6).
  final _sourceController = TextEditingController();
  final _sourceMinutesController = TextEditingController();

  /// Multiple choice / listening: one controller per choice.
  final List<TextEditingController> _optionControllers = [];

  /// One entry per line: word bank (matching, fill in the blank), accepted
  /// answers (type the hanzi) or sentence parts (compose).
  final _linesController = TextEditingController();

  /// Word order: other right sentences, one per line.
  final _otherOrdersController = TextEditingController();

  /// The non-text values (type, level, answer, pictures…) live here; the
  /// text boxes are copied in by [_synced] before any check or save.
  late final QuestionBankDraft _d;
  bool _saving = false;
  bool _uploadingMedia = false;

  bool get _isEditing => widget.existing != null;

  /// Picture of each choice, the same length as [_optionControllers].
  List<String> get _optionImageUrls => _d.optionImageUrls;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final sheet = widget.sheet;
    _d = e != null
        ? QuestionBankDraft.fromItem(e)
        : sheet != null
            ? QuestionBankDraft.forSheet(sheet)
            : QuestionBankDraft();
    _promptController.text = _d.prompt;
    _tagsController.text = _d.tags;
    _keywordController.text = _d.keyword;
    _blankController.text = _d.blank;
    _explanationController.text = _d.explanation;
    _sourceController.text = _d.source;
    _sourceMinutesController.text = _d.sourceMinutes;
    _linesController.text = _d.lines;
    _otherOrdersController.text = _d.otherOrders;
    for (final o in _d.options) {
      _optionControllers.add(TextEditingController(text: o));
    }
    _ensureOptionControllers();
    _startSig = _sig();
  }

  /// Choice questions start with four empty choices, never fewer than two.
  void _ensureOptionControllers() {
    final target = QuestionBankDraft.minChoices(_optionControllers.length);
    while (_optionControllers.length < target) {
      _optionControllers.add(TextEditingController());
    }
    while (_optionImageUrls.length < _optionControllers.length) {
      _optionImageUrls.add('');
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
    _tagsController.dispose();
    _keywordController.dispose();
    _blankController.dispose();
    _explanationController.dispose();
    _sourceController.dispose();
    _sourceMinutesController.dispose();
    _linesController.dispose();
    _otherOrdersController.dispose();
    for (final c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  /// The draft with the text boxes copied in.
  QuestionBankDraft _synced() => _d
    ..prompt = _promptController.text
    ..tags = _tagsController.text
    ..keyword = _keywordController.text
    ..blank = _blankController.text
    ..explanation = _explanationController.text
    ..source = _sourceController.text
    ..sourceMinutes = _sourceMinutesController.text
    ..lines = _linesController.text
    ..otherOrders = _otherOrdersController.text
    ..options = [for (final c in _optionControllers) c.text];

  List<String> get _lines => QuestionBankDraft.splitLines(_linesController.text);

  Future<void> _uploadChoicePicture(int i) async {
    setState(() => _uploadingMedia = true);
    try {
      final url = await context
          .read<QuestionBankMediaService>()
          .pickAndUploadImage(widget.ownerId);
      setState(() => _optionImageUrls[i] = url);
    } on QuestionBankMediaCancelledException {
      // user cancelled
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.bankEditorUploadFailed(friendlyError(e)))),
      );
    } finally {
      if (mounted) setState(() => _uploadingMedia = false);
    }
  }

  Future<void> _uploadMedia({required bool image}) async {
    setState(() => _uploadingMedia = true);
    try {
      final service = context.read<QuestionBankMediaService>();
      final url = image
          ? await service.pickAndUploadImage(widget.ownerId)
          : await service.pickAndUploadAudio(widget.ownerId);
      setState(() {
        if (image) {
          _d.imageUrl = url;
        } else {
          _d.audioUrl = url;
        }
      });
    } on QuestionBankMediaCancelledException {
      // user cancelled
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.bankEditorUploadFailed(friendlyError(e)))),
      );
    } finally {
      if (mounted) setState(() => _uploadingMedia = false);
    }
  }

  /// A question saved without its answer, and the answer was not changed:
  /// is it right as it stands? Null when closed.
  Future<bool?> _askAnswerRight(QuestionBankItem item) {
    final l = context.l10n;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.bankEditorAnswerCheckTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.bankEditorAnswerCheckBody),
              const SizedBox(height: 12),
              Text(
                QuestionBankText.answerLine(l, item),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.bankEditorAnswerCheckNo),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.bankEditorAnswerCheckYes),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final l = context.l10n;
    final draft = _synced();
    final question = draft.toQuestion();
    final problem = draft.validate(l, question);
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    final existing = widget.existing;
    final sheet = widget.sheet;
    QuestionBankItem itemOf({bool keyMissing = false}) => draft.toItem(
          ownerId: widget.ownerId,
          existing: existing,
          sheet: sheet,
          question: question,
          keyMissing: keyMissing,
        );
    var item = itemOf();
    if (existing != null &&
        QuestionBankDraft.answerUntouched(existing, draft.type, question)) {
      final right = await _askAnswerRight(item);
      if (right == null || !mounted) return;
      if (!right) item = itemOf(keyMissing: true);
    }
    setState(() => _saving = true);

    final firestore = context.read<FirestoreService>();
    final navigator = Navigator.of(context);

    try {
      if (_isEditing) {
        await firestore.updateQuestionBankItem(item);
      } else {
        await firestore.createQuestionBankItem(item);
      }
      // The word bank is one list per worksheet: copy it to the siblings
      // that still hold an older version.
      final stale = draft.staleWordBankIds(
        sheet: sheet,
        existingId: existing?.id,
        question: question,
      );
      if (stale.isNotEmpty) {
        await firestore.updateQuestionBankSheet(stale,
            wordBank: question.options);
      }
      navigator.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.bankEditorCouldNotSave(friendlyError(e)))),
      );
    }
  }

  /// Owner 2026-11-24: what the editor held when it opened (or loaded).
  String? _startSig;
  String _sig() => _synced().signature();
  bool get _dirty => _startSig != null && _sig() != _startSig;

  @override
  Widget build(BuildContext context) =>
      DiscardGuard(isDirty: () => !_saving && _dirty, child: _buildEditor(context));

  Widget _buildEditor(BuildContext context) {
    final l = context.l10n;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheet = widget.sheet;
    final heading = _isEditing
        ? l.bankSheetEditQuestion
        : sheet != null
            ? l.bankEditorAddToSheetTitle(sheet.title)
            : l.bankEditorNewQuestion;
    return Padding(
      padding: EdgeInsets.only(
          left: 20, right: 20, top: 20, bottom: 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
              ),
              // Owner 2026-12-22: saved from a scan without its answer; the
              // boxes below only hold what the paper printed.
              if (widget.existing?.keyMissing ?? false) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.rule_outlined, size: 20, color: AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.bankEditorNoAnswerYet,
                        style: TextStyle(color: AppColors.error, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<ExerciseType>(
                initialValue: _d.type,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.bankImportType),
                items: [
                  for (final t in ExerciseType.values)
                    DropdownMenuItem(value: t, child: Text(t.localized(l))),
                ],
                onChanged: (t) => setState(() {
                  _d.changeType(t ?? ExerciseType.multipleChoice);
                  _ensureOptionControllers();
                }),
              ),
              const SizedBox(height: 12),
              ..._buildTypeFields(),
              const SizedBox(height: 12),
              TextFormField(
                controller: _explanationController,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: l.bankEditorExplanationOptional,
                  helperText: l.bankEditorExplanationHelper,
                  helperMaxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              _MediaRow(
                imageUrl: _d.imageUrl,
                audioUrl: _d.audioUrl,
                uploading: _uploadingMedia,
                onUploadImage: () => _uploadMedia(image: true),
                onUploadAudio: () => _uploadMedia(image: false),
                onClearImage: () => setState(() => _d.imageUrl = ''),
                onClearAudio: () => setState(() => _d.audioUrl = ''),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _d.level,
                      isExpanded: true,
                      decoration:
                          InputDecoration(labelText: l.bankFiltersLevel),
                      items: [
                        for (final level in AppConstants.hskLevels)
                          DropdownMenuItem(value: level, child: Text(level)),
                      ],
                      onChanged: (level) => setState(
                          () => _d.level = level ?? AppConstants.hskLevels.first),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<ExerciseSkillCategory>(
                      initialValue: _d.skill,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l.bankEditorSkill),
                      items: [
                        for (final c in ExerciseSkillCategory.forQuestions)
                          DropdownMenuItem(
                              value: c, child: Text(c.localized(l))),
                      ],
                      onChanged: (c) => setState(
                          () => _d.skill = c ?? ExerciseSkillCategory.reading),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ExerciseCategory>(
                initialValue: _d.category,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l.bankFiltersTypeOfExercise,
                ),
                items: [
                  for (final c in ExerciseCategory.choices(_d.category))
                    DropdownMenuItem(value: c, child: Text(c.localized(l))),
                ],
                onChanged: (c) => setState(() => _d.category = c ?? _d.category),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isEditing
                          ? l.bankEditorSave
                          : sheet != null
                              ? l.bankEditorAddToWorksheet
                              : l.bankEditorAddToBank),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _prompt(
      {required String label, String? helper, bool optional = false}) {
    return TextFormField(
      controller: _promptController,
      style: AppTextStyles.question,
      minLines: 1,
      maxLines: 4,
      decoration: InputDecoration(
        labelText:
            optional ? context.l10n.bankEditorOptionalSuffix(label) : label,
        helperText: helper,
        helperMaxLines: 2,
      ),
    );
  }

  Widget _linesField({required String label, required String helper}) {
    return TextFormField(
      controller: _linesController,
      style: AppTextStyles.question,
      minLines: 3,
      maxLines: 10,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        alignLabelWithHint: true,
      ),
    );
  }

  List<Widget> _buildTypeFields() {
    final l = context.l10n;
    switch (_d.type) {
      case ExerciseType.multipleChoice:
      case ExerciseType.listening:
        return [
          _prompt(
            label: l.bankEditorQuestion,
            helper: _d.type == ExerciseType.listening
                ? l.bankEditorListeningHelper
                : null,
          ),
          const SizedBox(height: 12),
          Text(l.bankEditorChoicesTick,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          ..._buildChoiceFields(),
        ];
      case ExerciseType.matching:
      case ExerciseType.readingCloze:
        final bank = _lines;
        final isCloze = _d.type == ExerciseType.readingCloze;
        return [
          _prompt(
            label: isCloze
                ? l.bankEditorSentenceWithBlank
                : l.bankEditorQuestionOrLine,
            helper:
                isCloze ? l.bankEditorClozeHelper : l.bankEditorMatchingHelper,
          ),
          const SizedBox(height: 12),
          _linesField(
            label: l.bankEditorWordBank,
            helper: l.bankEditorWordBankHelper,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  // Rebuilds when the bank changes so the key stays valid.
                  key: ValueKey('correct-${bank.length}'),
                  initialValue: bank.isEmpty
                      ? null
                      : _d.correctIndex.clamp(0, bank.length - 1),
                  isExpanded: true,
                  decoration:
                      InputDecoration(labelText: l.bankEditorCorrectAnswer),
                  items: [
                    for (final (i, w) in bank.indexed)
                      DropdownMenuItem(
                        value: i,
                        child: Text(
                          '${String.fromCharCode(65 + i)}. $w',
                          style: const TextStyle(
                            fontFamilyFallback: [AppTextStyles.chineseFamily],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _d.correctIndex = v ?? 0),
                ),
              ),
              if (isCloze) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 110,
                  child: TextFormField(
                    controller: _blankController,
                    keyboardType: TextInputType.number,
                    decoration:
                        InputDecoration(labelText: l.bankEditorBlankNumber),
                  ),
                ),
              ],
            ],
          ),
        ];
      case ExerciseType.composeSentences:
        return [
          _linesField(
            label: l.bankEditorSentenceParts,
            helper: l.bankEditorSentencePartsHelper,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _otherOrdersController,
            style: AppTextStyles.question,
            minLines: 1,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: l.bankEditorOtherOrders,
              helperText: l.bankEditorOtherOrdersHelper,
              helperMaxLines: 3,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          _prompt(label: l.bankEditorInstruction, optional: true),
        ];
      case ExerciseType.typeHanzi:
        return [
          TextFormField(
            controller: _keywordController,
            style: AppTextStyles.question,
            decoration: InputDecoration(
              labelText: l.bankEditorPinyinHint,
              helperText: l.bankEditorPinyinHelper,
            ),
          ),
          const SizedBox(height: 12),
          _linesField(
            label: l.bankEditorAcceptedAnswers,
            helper: l.bankEditorAcceptedHelper,
          ),
          const SizedBox(height: 12),
          _prompt(label: l.bankEditorInstruction, optional: true),
        ];
      case ExerciseType.fillBlanks:
        return [
          _prompt(label: l.bankEditorEnterQuestion, helper: l.bankEditorNeedBlanks),
          const SizedBox(height: 12),
          _linesField(
            label: l.bankEditorBlankAnswers,
            helper: l.bankEditorBlankAnswersHelper,
          ),
        ];
      case ExerciseType.pictureSentence:
        return [
          TextFormField(
            controller: _keywordController,
            style: AppTextStyles.question,
            decoration: InputDecoration(
              labelText: l.bankEditorKeywordLabel,
              helperText: l.bankEditorKeywordHelper,
            ),
          ),
          const SizedBox(height: 12),
          _prompt(label: l.bankEditorInstruction, optional: true),
        ];
      case ExerciseType.typePinyin:
        return [
          _prompt(
            label: l.bankEditorPinyinWord,
            helper: l.bankEditorPinyinWordHelper,
          ),
          const SizedBox(height: 12),
          _linesField(
            label: l.bankEditorAcceptedPinyin,
            helper: l.bankEditorAcceptedPinyinHelper,
          ),
        ];
      case ExerciseType.essay:
        return [
          _prompt(label: l.bankEditorEssayTask),
          const SizedBox(height: 12),
          TextFormField(
            controller: _keywordController,
            style: AppTextStyles.question,
            decoration: InputDecoration(
              labelText: l.bankEditorEssayKeywords,
              helperText: l.bankEditorEssayKeywordsHelper,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _sourceController,
            minLines: 2,
            maxLines: 8,
            style: AppTextStyles.question,
            decoration: InputDecoration(
              labelText: l.bankEditorEssaySource,
              helperText: l.bankEditorEssaySourceHelper,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 220,
            child: TextFormField(
              controller: _sourceMinutesController,
              keyboardType: TextInputType.number,
              decoration:
                  InputDecoration(labelText: l.bankEditorEssaySourceMinutes),
            ),
          ),
        ];
    }
  }

  List<Widget> _buildChoiceFields() {
    final l = context.l10n;
    return [
      for (var i = 0; i < _optionControllers.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Radio<int>(
                value: i,
                groupValue: _d.correctIndex,
                onChanged: (v) => setState(() => _d.correctIndex = v ?? 0),
              ),
              Expanded(
                child: TextFormField(
                  controller: _optionControllers[i],
                  style: AppTextStyles.question,
                  decoration: InputDecoration(
                    labelText: l.bankEditorChoice(String.fromCharCode(65 + i)),
                    isDense: true,
                  ),
                ),
              ),
              if (_optionImageUrls[i].isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(
                      _optionImageUrls[i],
                      height: 44,
                      width: 56,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox(width: 56),
                    ),
                  ),
                ),
              IconButton(
                tooltip: l.bankEditorChoicePicture,
                icon: Icon(
                  _optionImageUrls[i].isEmpty
                      ? Icons.add_photo_alternate_outlined
                      : Icons.photo_outlined,
                  size: 20,
                ),
                onPressed:
                    _uploadingMedia ? null : () => _uploadChoicePicture(i),
              ),
              IconButton(
                tooltip: l.bankEditorRemoveChoice,
                icon: const Icon(Icons.close, size: 18),
                onPressed: _optionControllers.length <= 2
                    ? null
                    : () => setState(() {
                          _optionControllers.removeAt(i).dispose();
                          _optionImageUrls.removeAt(i);
                          if (_d.correctIndex >= _optionControllers.length) {
                            _d.correctIndex = _optionControllers.length - 1;
                          }
                        }),
              ),
            ],
          ),
        ),
      if (_optionControllers.length < _maxOptions)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _optionControllers.add(TextEditingController());
              _optionImageUrls.add('');
            }),
            icon: const Icon(Icons.add, size: 18),
            label: Text(l.bankEditorAddChoice),
          ),
        ),
    ];
  }
}

class _MediaRow extends StatelessWidget {
  const _MediaRow({
    required this.imageUrl,
    required this.audioUrl,
    required this.uploading,
    required this.onUploadImage,
    required this.onUploadAudio,
    required this.onClearImage,
    required this.onClearAudio,
  });

  final String imageUrl;
  final String audioUrl;
  final bool uploading;
  final VoidCallback onUploadImage;
  final VoidCallback onUploadAudio;
  final VoidCallback onClearImage;
  final VoidCallback onClearAudio;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.bankEditorMediaOptional,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: uploading ? null : onUploadImage,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(imageUrl.isEmpty
                  ? l.bankEditorAddImage
                  : l.bankEditorImageAttached),
            ),
            if (imageUrl.isNotEmpty)
              IconButton(
                tooltip: context.l10n.a11yRemovePicture,
                icon: const Icon(Icons.close, size: 18),
                onPressed: onClearImage,
              ),
            OutlinedButton.icon(
              onPressed: uploading ? null : onUploadAudio,
              icon: const Icon(Icons.audiotrack_outlined, size: 18),
              label: Text(audioUrl.isEmpty
                  ? l.bankEditorAddAudio
                  : l.bankEditorAudioAttached),
            ),
            if (audioUrl.isNotEmpty)
              IconButton(
                tooltip: context.l10n.bankSheetRemoveAudio,
                icon: const Icon(Icons.close, size: 18),
                onPressed: onClearAudio,
              ),
          ],
        ),
        if (imageUrl.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Image.network(imageUrl, height: 80, fit: BoxFit.contain),
          ),
      ],
    );
  }
}
