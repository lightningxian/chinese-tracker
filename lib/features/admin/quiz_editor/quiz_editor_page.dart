import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/load_errors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_data_table.dart';
import '../../../core/widgets/shell_nested_page.dart';
import '../../../l10n/l10n.dart';
import '../../../services/quiz_admin_service.dart';
import 'quiz_editor_view_model.dart';
import 'quiz_word_import.dart';

/// Admin → Learning → **Quiz** (owner 2026-12-21): the words of each HSK
/// level of the Quiz and its rules. A change is saved at once.
class QuizEditorPage extends StatefulWidget {
  const QuizEditorPage({super.key, this.embedded = false, this.source});

  final bool embedded;

  /// Tests pass a fake.
  final QuizAdminSource? source;

  @override
  State<QuizEditorPage> createState() => _QuizEditorPageState();
}

class _QuizEditorPageState extends State<QuizEditorPage> {
  late final QuizEditorViewModel vm = QuizEditorViewModel(widget.source ?? QuizAdminService())
    ..addListener(_changed)
    ..open(1);
  final _search = TextEditingController();

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    vm.dispose();
    _search.dispose();
    super.dispose();
  }

  void _open(int hsk) {
    _search.clear();
    vm.open(hsk);
  }

  /// Runs a save; tells the admin when it failed (another admin's save in
  /// between reads the list again).
  Future<void> _run(Future<void> Function() action, String done) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('${l.quizEdSaveFailed} ${friendlyError(e)}')));
      vm.open(vm.hsk);
    }
  }

  Future<void> _editWord(int? index, {bool focusEnglish = false}) async {
    final l = context.l10n;
    final result = await showDialog<_WordEdit>(
      context: context,
      builder: (_) => _WordDialog(word: index == null ? null : vm.words[index], focusEnglish: focusEnglish),
    );
    if (result == null || !mounted) return;
    if (result.delete) {
      await _run(() => vm.deleteWord(index!), l.quizEdDeleted);
    } else {
      await _run(() => vm.saveWord(index, result.word!), l.quizEdSaved);
    }
  }

  Future<void> _deleteWord(int index) async {
    final l = context.l10n;
    if (!await _confirmDelete(context, vm.words[index]) || !mounted) return;
    await _run(() => vm.deleteWord(index), l.quizEdDeleted);
  }

  Future<void> _import() async {
    final l = context.l10n;
    final imported = await showDialog<List<QuizWord>>(
      context: context,
      builder: (_) => _ImportDialog(hsk: vm.hsk, current: vm.words.length),
    );
    if (imported == null || !mounted) return;
    await _run(() => vm.replaceAll(imported), l.quizEdImported(imported.length));
  }

  Future<void> _reset() async {
    final l = context.l10n;
    final list = vm.list;
    if (list == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.quizEdResetTitle(vm.hsk)),
        content: Text(l.quizEdResetBody(list.builtInCount)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.quizEdReset)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(vm.reset, l.quizEdResetDone);
  }

  Future<void> _editRules() async {
    final l = context.l10n;
    final next = await showDialog<QuizRules>(
      context: context,
      builder: (_) => _RulesDialog(rules: vm.rules),
    );
    if (next == null || next == vm.rules || !mounted) return;
    await _run(() => vm.saveRules(next), l.quizEdRulesSaved);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final list = vm.list;
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final Widget body;
    if (vm.loading && list == null) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (vm.error != null && list == null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(child: Text(friendlyError(vm.error))),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDataTable<(int, QuizWord)>(
            rows: vm.pageRows,
            columns: _columns(l),
            onRowTap: vm.saving ? null : (row) => _editWord(row.$1),
            empty: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  vm.onlyNoEnglish && vm.query.trim().isEmpty ? l.quizEdAllHaveEnglish : l.quizEdNoMatch,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ),
            mobileCardBuilder: (row) => _WordCard(
              number: row.$1 + 1,
              level: vm.rules.levelOfWord(row.$1),
              word: row.$2,
              onEdit: vm.saving ? null : () => _editWord(row.$1),
              onAddEnglish: vm.saving ? null : () => _editWord(row.$1, focusEnglish: true),
            ),
          ),
          if (vm.pageCount > 1) ...[
            const SizedBox(height: 8),
            _pager(l),
          ],
        ],
      );
    }
    return ShellNestedPage(
      embedded: widget.embedded,
      title: l.quizEdTitle,
      child: ListView(
        padding: EdgeInsets.all(isWide ? 32 : 20),
        children: [
          _RulesCard(rules: vm.rules, onEdit: vm.saving ? null : _editRules),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (var n = 1; n <= 6; n++) ButtonSegment(value: n, label: Text(_countLabel(l, list, n))),
              ],
              selected: {vm.hsk},
              onSelectionChanged: (s) => _open(s.first),
            ),
          ),
          const SizedBox(height: 16),
          _toolbar(l, list, isWide),
          const SizedBox(height: 12),
          _filters(l, list),
          if (vm.saving) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
          const SizedBox(height: 12),
          body,
        ],
      ),
    );
  }

  /// Search on the left, the list's buttons on the right (as Users and the
  /// question bank); they wrap under each other on a phone.
  Widget _toolbar(AppLocalizations l, QuizWordList? list, bool isWide) {
    final busy = list == null || vm.saving;
    final search = TextField(
      controller: _search,
      onChanged: vm.search,
      decoration: InputDecoration(
        isDense: true,
        prefixIcon: const Icon(Icons.search),
        hintText: l.quizEdSearch,
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: () {
                  _search.clear();
                  vm.search('');
                },
              ),
      ),
    );
    final buttons = [
      if (list != null && !list.builtIn)
        TextButton.icon(
          onPressed: vm.saving ? null : _reset,
          icon: const Icon(Icons.restore, size: 18),
          label: Text(l.quizEdReset),
        ),
      OutlinedButton.icon(
        onPressed: busy ? null : _import,
        icon: const Icon(Icons.upload_file_outlined, size: 18),
        label: Text(l.quizEdImport),
      ),
      FilledButton.icon(
        onPressed: busy ? null : () => _editWord(null),
        style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
        icon: const Icon(Icons.add, size: 18),
        label: Text(l.quizEdAdd),
      ),
    ];
    if (!isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          search,
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: buttons),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: Align(alignment: Alignment.centerLeft, child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: search,
        ))),
        const SizedBox(width: 12),
        for (final b in buttons) ...[b, const SizedBox(width: 8)],
      ],
    );
  }

  /// All words | Without English (owner 2026-12-21: a tap shows which ones),
  /// then what this list is.
  Widget _filters(AppLocalizations l, QuizWordList? list) {
    final missing = vm.missingEnglish;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceChip(
          label: Text(l.quizEdFilterAll(vm.words.length)),
          selected: !vm.onlyNoEnglish,
          onSelected: (_) => vm.setOnlyNoEnglish(false),
        ),
        ChoiceChip(
          avatar: missing > 0 ? Icon(Icons.error_outline, size: 18, color: AppColors.error) : null,
          label: Text(l.quizEdFilterNoEnglish(missing)),
          selected: vm.onlyNoEnglish,
          onSelected: (_) => vm.setOnlyNoEnglish(true),
        ),
        if (list != null)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              [
                l.quizEdListInfo(list.words.length, _levels(list)),
                list.builtIn ? l.quizEdBuiltIn : l.quizEdEdited,
              ].join(' · '),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ),
      ],
    );
  }

  Widget _pager(AppLocalizations l) {
    final total = vm.shown.length;
    final from = vm.page * QuizEditorViewModel.pageSize + 1;
    final to = (from + QuizEditorViewModel.pageSize - 1).clamp(0, total);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(l.pagingSpanOf(from, to, total), style: TextStyle(color: AppColors.textSecondary)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l.pagingPrevious,
              onPressed: vm.page > 0 ? () => vm.setPage(vm.page - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Text(l.pagingPage(vm.page + 1), style: const TextStyle(fontWeight: FontWeight.w600)),
            IconButton(
              tooltip: l.pagingNext,
              onPressed: vm.page < vm.pageCount - 1 ? () => vm.setPage(vm.page + 1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }

  List<AppTableColumn<(int, QuizWord)>> _columns(AppLocalizations l) {
    final meta = TextStyle(color: AppColors.textSecondary, fontSize: 12);
    final busy = vm.saving;
    return [
      AppTableColumn(
        id: 'no',
        label: l.quizEdColNo,
        width: 48,
        cell: (row) => Text('${row.$1 + 1}', style: meta),
      ),
      AppTableColumn(
        id: 'level',
        label: l.quizEdColLevel,
        width: 56,
        cell: (row) => Text('${vm.rules.levelOfWord(row.$1)}', style: meta),
      ),
      AppTableColumn(
        id: 'word',
        label: l.quizEdColWord,
        width: 150,
        cell: (row) => _HanziPinyin(word: row.$2),
      ),
      AppTableColumn(
        id: 'indonesian',
        label: l.quizEdColIndonesian,
        cell: (row) => Text(row.$2.indonesian, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      AppTableColumn(
        id: 'english',
        label: l.quizEdColEnglish,
        cell: (row) => row.$2.hasEnglish
            ? Text(
                row.$2.english,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textSecondary),
              )
            : _AddEnglishButton(onPressed: busy ? null : () => _editWord(row.$1, focusEnglish: true)),
      ),
      AppTableColumn(
        id: 'actions',
        label: l.quizEdColActions,
        width: 104,
        alignment: Alignment.centerRight,
        cell: (row) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.outlined(
              onPressed: busy ? null : () => _editWord(row.$1),
              tooltip: l.quizEdEdit,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
            const SizedBox(width: 6),
            IconButton.outlined(
              onPressed: busy ? null : () => _deleteWord(row.$1),
              tooltip: l.quizEdDelete,
              visualDensity: VisualDensity.compact,
              color: AppColors.error,
              style: IconButton.styleFrom(side: BorderSide(color: AppColors.error)),
              icon: const Icon(Icons.delete_outline, size: 18),
            ),
          ],
        ),
      ),
    ];
  }

  int _levels(QuizWordList list) {
    for (final c in list.counts) {
      if (c.hsk == list.hsk) return c.levels;
    }
    return 0;
  }

  String _countLabel(AppLocalizations l, QuizWordList? list, int hsk) {
    for (final c in list?.counts ?? const <QuizLevelCount>[]) {
      if (c.hsk == hsk) return l.quizEdHskCount(hsk, c.words);
    }
    return 'HSK $hsk';
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.rules, required this.onEdit});

  final QuizRules rules;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Icon(Icons.tune, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.quizEdRules, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  l.quizEdRulesLine(rules.perLevel, rules.questions, rules.pass, rules.examEvery),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onEdit, child: Text(l.quizEdChange)),
        ],
      ),
    );
  }
}

class _HanziPinyin extends StatelessWidget {
  const _HanziPinyin({required this.word});

  final QuizWord word;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(word.s, style: const TextStyle(fontSize: 20, height: 1.2)),
        Text(word.p, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
      ],
    );
  }
}

/// In place of a missing English meaning: one tap opens the word with the
/// English box ready.
class _AddEnglishButton extends StatelessWidget {
  const _AddEnglishButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.l10n.quizEdNoEnglish,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        icon: const Icon(Icons.add, size: 16),
        label: Text(context.l10n.quizEdAddEnglish, style: const TextStyle(fontSize: 12.5)),
      ),
    );
  }
}

/// A word on a phone: the word, its meanings, and the Edit button.
class _WordCard extends StatelessWidget {
  const _WordCard({
    required this.number,
    required this.level,
    required this.word,
    this.onEdit,
    this.onAddEnglish,
  });

  final int number;
  final int level;
  final QuizWord word;
  final VoidCallback? onEdit;
  final VoidCallback? onAddEnglish;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: InkWell(
        onTap: onEdit,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${l.quizEdColNo} $number · ${l.quizLevel(level)}',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  _HanziPinyin(word: word),
                  const SizedBox(height: 6),
                  Text(word.indonesian),
                  const SizedBox(height: 2),
                  if (word.hasEnglish)
                    Text(word.english, style: TextStyle(color: AppColors.textSecondary, fontSize: 13))
                  else
                    _AddEnglishButton(onPressed: onAddEnglish),
                ],
              ),
            ),
            IconButton.outlined(
              onPressed: onEdit,
              tooltip: l.quizEdEdit,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks before a word is deleted (from its row or from its dialog).
Future<bool> _confirmDelete(BuildContext context, QuizWord word) async {
  final l = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.quizEdDeleteTitle(word.s)),
      content: Text(l.quizEdDeleteBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.commonCancel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.quizEdDelete),
        ),
      ],
    ),
  );
  return ok == true;
}

class _WordEdit {
  const _WordEdit.save(QuizWord this.word) : delete = false;
  const _WordEdit.delete()
      : word = null,
        delete = true;

  final QuizWord? word;
  final bool delete;
}

class _WordDialog extends StatefulWidget {
  const _WordDialog({this.word, this.focusEnglish = false});

  final QuizWord? word;

  /// Opened from "Add English": the cursor waits in the English box.
  final bool focusEnglish;

  @override
  State<_WordDialog> createState() => _WordDialogState();
}

class _WordDialogState extends State<_WordDialog> {
  late final _s = TextEditingController(text: widget.word?.s ?? '');
  late final _p = TextEditingController(text: widget.word?.p ?? '');
  late final _i = TextEditingController(text: widget.word?.indonesian ?? '');
  late final _m = TextEditingController(text: widget.word?.english ?? '');
  bool _tried = false;

  static final _hanzi = RegExp(r'[\u3400-\u9fff\uf900-\ufaff]');

  @override
  void dispose() {
    for (final c in [_s, _p, _i, _m]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _problem(AppLocalizations l, String field) {
    if (!_tried) return null;
    switch (field) {
      case 's':
        return _hanzi.hasMatch(_s.text) && _s.text.trim().length <= 16 ? null : l.quizEdNeedHanzi;
      case 'p':
        return _p.text.trim().isEmpty ? l.quizEdNeedPinyin : null;
      default:
        return splitMeanings(_i.text).isEmpty && splitMeanings(_m.text).isEmpty ? l.quizEdNeedMeaning : null;
    }
  }

  void _save() {
    final l = context.l10n;
    setState(() => _tried = true);
    if (['s', 'p', 'i'].any((f) => _problem(l, f) != null)) return;
    Navigator.pop(
      context,
      _WordEdit.save(QuizWord(
        s: _s.text.trim(),
        p: _p.text.trim(),
        i: splitMeanings(_i.text),
        // Typed here: kept as typed, even empty (no English is added).
        m: splitMeanings(_m.text),
      )),
    );
  }

  Future<void> _delete() async {
    final ok = await _confirmDelete(context, widget.word!);
    if (ok && mounted) Navigator.pop(context, const _WordEdit.delete());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(widget.word == null ? l.quizEdAddTitle : l.quizEdEditTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _s,
                autofocus: widget.word == null,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(labelText: l.quizEdHanzi, errorText: _problem(l, 's')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _p,
                decoration: InputDecoration(labelText: l.quizEdPinyin, errorText: _problem(l, 'p')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _i,
                maxLines: null,
                decoration: InputDecoration(
                  labelText: l.quizEdIndonesian,
                  helperText: l.quizEdMeaningHelp,
                  errorText: _problem(l, 'i'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _m,
                autofocus: widget.focusEnglish,
                maxLines: null,
                decoration: InputDecoration(labelText: l.quizEdEnglish, helperText: l.quizEdMeaningHelp),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.word != null)
          TextButton(
            onPressed: _delete,
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l.quizEdDelete),
          ),
        TextButton(onPressed: () => Navigator.maybePop(context), child: Text(l.commonCancel)),
        FilledButton(onPressed: _save, child: Text(l.commonSave)),
      ],
    );
  }
}

class _ImportDialog extends StatefulWidget {
  const _ImportDialog({required this.hsk, required this.current});

  final int hsk;
  final int current;

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  final _text = TextEditingController();
  QuizWordImport? _read;
  String? _fileName;
  String? _fileError;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _parse() => setState(() => _read = QuizWordImport.parse(_text.text));

  Future<void> _pick() async {
    final l = context.l10n;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['docx', 'txt'],
      withData: true,
    );
    final file = picked?.files.singleOrNull;
    if (file == null || file.bytes == null || !mounted) return;
    final isDocx = file.name.toLowerCase().endsWith('.docx');
    final text = isDocx ? QuizWordImport.docxText(file.bytes!) : String.fromCharCodes(file.bytes!);
    setState(() {
      _fileName = file.name;
      _fileError = text == null ? l.quizEdNotWordFile : null;
    });
    if (text == null) return;
    _text.text = isDocx ? text : _utf8(file.bytes!);
    _parse();
  }

  static String _utf8(Uint8List bytes) {
    try {
      return const Utf8Decoder().convert(bytes);
    } catch (_) {
      return String.fromCharCodes(bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final read = _read;
    return AlertDialog(
      title: Text(l.quizEdImportTitle(widget.hsk)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.quizEdImportHelp, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pick,
                    icon: const Icon(Icons.description_outlined),
                    label: Text(l.quizEdChooseFile),
                  ),
                  const SizedBox(width: 12),
                  if (_fileName != null) Expanded(child: Text(_fileName!, overflow: TextOverflow.ellipsis)),
                ],
              ),
              if (_fileError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_fileError!, style: TextStyle(color: AppColors.error)),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                minLines: 5,
                maxLines: 8,
                onChanged: (_) => _parse(),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  labelText: l.quizEdPasteLabel,
                  hintText: '爱 = ài → Cinta; Suka',
                  alignLabelWithHint: true,
                ),
              ),
              if (read != null) ...[
                const SizedBox(height: 12),
                Text(
                  l.quizEdImportRead(read.words.length, read.skipped.length),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final s in read.skipped.take(3))
                  Text('• $s', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                if (read.words.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l.quizEdImportReplaces(widget.current, read.words.length),
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.maybePop(context), child: Text(l.commonCancel)),
        FilledButton(
          onPressed: read == null || read.words.isEmpty ? null : () => Navigator.pop(context, read.words),
          child: Text(l.quizEdReplaceList),
        ),
      ],
    );
  }
}

class _RulesDialog extends StatefulWidget {
  const _RulesDialog({required this.rules});

  final QuizRules rules;

  @override
  State<_RulesDialog> createState() => _RulesDialogState();
}

class _RulesDialogState extends State<_RulesDialog> {
  late final _perLevel = TextEditingController(text: '${widget.rules.perLevel}');
  late final _questions = TextEditingController(text: '${widget.rules.questions}');
  late final _pass = TextEditingController(text: '${widget.rules.pass}');
  late final _examEvery = TextEditingController(text: '${widget.rules.examEvery}');

  @override
  void dispose() {
    for (final c in [_perLevel, _questions, _pass, _examEvery]) {
      c.dispose();
    }
    super.dispose();
  }

  QuizRules get _rules => QuizRules(
        perLevel: int.tryParse(_perLevel.text) ?? 0,
        questions: int.tryParse(_questions.text) ?? 0,
        pass: int.tryParse(_pass.text) ?? 0,
        examEvery: int.tryParse(_examEvery.text) ?? 0,
      );

  Widget _field(TextEditingController c, String label, String help, bool bad) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label, helperText: help, errorText: bad ? help : null),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final rules = _rules;
    final problem = rules.problem;
    const r = QuizRules.perLevelRange;
    const q = QuizRules.questionsRange;
    const e = QuizRules.examEveryRange;
    final moves = rules.perLevel != widget.rules.perLevel || rules.examEvery != widget.rules.examEvery;
    return AlertDialog(
      title: Text(l.quizEdRulesTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field(_perLevel, l.quizEdPerLevel, l.quizEdRange(r.$1, r.$2), problem == 'perLevel'),
              _field(_questions, l.quizEdQuestions, l.quizEdRange(q.$1, q.$2), problem == 'questions'),
              _field(_pass, l.quizEdPass, l.quizEdPassHelp(rules.questions), problem == 'pass'),
              _field(_examEvery, l.quizEdExamEvery, l.quizEdRange(e.$1, e.$2), problem == 'examEvery'),
              if (moves)
                Text(l.quizEdRulesMoveNote, style: TextStyle(color: AppColors.error, fontSize: 13)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            _perLevel.text = '5';
            _questions.text = '10';
            _pass.text = '7';
            _examEvery.text = '10';
            setState(() {});
          },
          child: Text(l.quizEdRulesDefault),
        ),
        TextButton(onPressed: () => Navigator.maybePop(context), child: Text(l.commonCancel)),
        FilledButton(
          onPressed: problem == null ? () => Navigator.pop(context, rules) : null,
          child: Text(l.commonSave),
        ),
      ],
    );
  }
}
