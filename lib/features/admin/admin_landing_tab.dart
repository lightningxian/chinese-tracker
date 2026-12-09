import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/paging/date_range.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/discard_guard.dart';
import '../../l10n/l10n.dart';
import '../../models/landing_content.dart';
import '../../services/auth_service.dart';
import '../landing/landing_screen.dart';
import '../../core/utils/load_errors.dart';

/// Admin **Landing page** (owner 2026-12-04): what visitors see on the
/// public front page before they sign in. Notices (holidays and so on) with
/// dates, and the few texts that change (hero line, class times, contacts).
/// Everything lives in `settings/landing`; prices stay on the Price list.
class AdminLandingTab extends StatefulWidget {
  const AdminLandingTab({super.key});

  @override
  State<AdminLandingTab> createState() => _AdminLandingTabState();
}

class _AdminLandingTabState extends State<AdminLandingTab> {
  final _store = LandingContentStore();
  StreamSubscription<LandingContent>? _sub;

  /// The latest saved content (null while loading).
  LandingContent? _content;

  final _heroChip = TextEditingController();
  final _heroText = TextEditingController();
  final _classTimes = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _instagram = TextEditingController();

  /// The saved content the text fields were last filled from.
  LandingContent? _loaded;
  bool _saving = false;

  List<TextEditingController> get _fields =>
      [_heroChip, _heroText, _classTimes, _phone, _address, _instagram];

  @override
  void initState() {
    super.initState();
    // Fill the boxes on load, and again after a save elsewhere unless the
    // admin is typing.
    _sub = _store.watch().listen((c) {
      if (!mounted) return;
      setState(() {
        if (_loaded == null || !_textsDirty) _fill(c);
        _content = c;
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  /// The boxes show what the front page shows now (the built-in text when
  /// nothing was set), so the admin edits the real wording.
  void _fill(LandingContent c) {
    _heroChip.text = c.heroChipText;
    _heroText.text = c.heroBody;
    _classTimes.text = c.classTimesText;
    _phone.text = c.phoneText;
    _address.text = c.addressText;
    _instagram.text = c.instagramText;
    _loaded = c;
  }

  bool get _textsDirty {
    final c = _loaded ?? const LandingContent();
    return _heroChip.text.trim() != c.heroChipText ||
        _heroText.text.trim() != c.heroBody ||
        _classTimes.text.trim() != c.classTimesText ||
        _phone.text.trim() != c.phoneText ||
        _address.text.trim() != c.addressText ||
        _instagram.text.trim().replaceFirst(RegExp(r'^@+'), '') !=
            c.instagramText;
  }

  /// '' when [typed] is the built-in text, so the stored doc stays small.
  static String _own(String typed, String builtIn) =>
      typed.trim() == builtIn ? '' : typed.trim();

  String get _uid => context.read<AuthService>().appUser?.uid ?? '';

  Future<void> _save(LandingContent content, String done) async {
    final l = context.l10n;
    setState(() => _saving = true);
    try {
      await _store.save(content, byUid: _uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.landingAdminSaveFailed(friendlyError(e)))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveTexts(LandingContent current) async {
    final next = current.copyWith(
      heroChip: _own(_heroChip.text, LandingContent.defaultHeroChip),
      heroText: _own(_heroText.text, LandingContent.defaultHeroText),
      classTimes: _own(_classTimes.text, LandingContent.defaultClassTimes),
      phone: _own(_phone.text, LandingContent.defaultPhone),
      address: _own(_address.text, LandingContent.defaultAddress),
      instagram: _own(
          _instagram.text.replaceFirst(RegExp(r'^@+'), ''),
          LandingContent.defaultInstagram),
    );
    await _save(next, context.l10n.landingAdminSaved);
    if (mounted) setState(() => _fill(next));
  }

  Future<void> _editNotice(LandingContent current,
      {LandingNotice? existing}) async {
    final l = context.l10n;
    final notice = await _NoticeDialog.show(context, existing: existing);
    if (notice == null || !mounted) return;
    final list = [
      for (final n in current.notices)
        if (n.id != notice.id) n,
      notice,
    ];
    await _save(current.copyWith(notices: list), l.landingAdminNoticeSaved);
  }

  Future<void> _deleteNotice(
      LandingContent current, LandingNotice notice) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.landingAdminNoticeDeleteTitle),
        content: Text(notice.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.timetableDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _save(
      current.copyWith(
        notices: [
          for (final n in current.notices)
            if (n.id != notice.id) n
        ],
      ),
      l.landingAdminNoticeDeleted,
    );
  }

  void _preview() {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (ctx) => Stack(
          children: [
            const LandingScreen(),
            Positioned(
              left: 16,
              bottom: 16,
              child: SafeArea(
                child: FloatingActionButton.extended(
                  heroTag: 'closeLandingPreview',
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close),
                  label: Text(ctx.l10n.landingAdminClosePreview),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final content = _content;
    if (content == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final today = DateRangeSel.isoDay(DateRangeSel.jakartaToday());
    final notices = [...content.notices]
      ..sort((a, b) => b.fromDate.compareTo(a.fromDate));
    return ListView(
      padding: EdgeInsets.all(wide ? 32 : 16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.landingAdminTitle,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.landingAdminIntro,
                    style:
                        TextStyle(color: AppColors.textSecondary, height: 1.4),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: _preview,
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: Text(l.landingAdminPreview),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Notices -------------------------------------------------------
        _Heading(
          title: l.landingAdminNoticesTitle,
          subtitle: l.landingAdminNoticesHint,
          action: FilledButton.icon(
            onPressed:
                _saving || content.notices.length >= LandingContent.maxNotices
                    ? null
                    : () => _editNotice(content),
            icon: const Icon(Icons.add, size: 18),
            label: Text(l.landingAdminNoticeAdd),
          ),
        ),
        const SizedBox(height: 10),
        if (notices.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Text(
              l.landingAdminNoticesNone,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final n in notices)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _NoticeRow(
                notice: n,
                state: n.showsOn(today)
                    ? _NoticeState.showing
                    : n.endedBefore(today)
                        ? _NoticeState.ended
                        : _NoticeState.coming,
                onEdit:
                    _saving ? null : () => _editNotice(content, existing: n),
                onDelete: _saving ? null : () => _deleteNotice(content, n),
              ),
            ),
        const SizedBox(height: 28),

        // Texts ---------------------------------------------------------
        _Heading(
          title: l.landingAdminTextsTitle,
          subtitle: l.landingAdminTextsHint,
        ),
        const SizedBox(height: 10),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(_heroChip, l.landingAdminHeroChip,
                  LandingContent.defaultHeroChip),
              _field(_heroText, l.landingAdminHeroText,
                  LandingContent.defaultHeroText,
                  lines: 3),
              _field(_classTimes, l.landingAdminClassTimes,
                  LandingContent.defaultClassTimes,
                  lines: 2),
              _field(_phone, l.landingAdminPhone, LandingContent.defaultPhone,
                  helper: l.landingAdminPhoneHelper,
                  keyboard: TextInputType.phone),
              _field(_address, l.landingAdminAddress,
                  LandingContent.defaultAddress),
              _field(_instagram, l.landingAdminInstagram,
                  LandingContent.defaultInstagram,
                  prefix: '@'),
              const SizedBox(height: 4),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _saveTexts(content),
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: Text(l.landingAdminSave),
                  ),
                  Text(
                    l.landingAdminEmptyKeeps,
                    style:
                        TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.sell_outlined, color: AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l.landingAdminPricesNote,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/admin/price-list'),
                child: Text(l.landingAdminOpenPriceList),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    String builtIn, {
    int lines = 1,
    String? helper,
    String? prefix,
    TextInputType? keyboard,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: c,
        minLines: 1,
        maxLines: lines,
        maxLength: lines > 1 ? 400 : 120,
        keyboardType: keyboard,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          hintText: builtIn,
          hintMaxLines: 3,
          helperText: helper,
          prefixText: prefix,
          counterText: '',
          floatingLabelBehavior: FloatingLabelBehavior.always,
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.subtitle, this.action});

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.4)),
            ],
          ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

enum _NoticeState { showing, coming, ended }

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    required this.notice,
    required this.state,
    required this.onEdit,
    required this.onDelete,
  });

  final LandingNotice notice;
  final _NoticeState state;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final (label, bg, fg) = switch (state) {
      _NoticeState.showing => (
          l.landingAdminShowing,
          AppColors.chipGreenBg,
          AppColors.chipGreenFg
        ),
      _NoticeState.coming => (
          l.landingAdminComing,
          AppColors.chipAmberBg,
          AppColors.chipAmberFg
        ),
      _NoticeState.ended => (
          l.landingAdminEnded,
          AppColors.border,
          AppColors.textSecondary
        ),
    };
    return Opacity(
      opacity: state == _NoticeState.ended ? 0.6 : 1,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(_toneIcon(notice.tone), color: AppColors.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(notice.title,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(label,
                            style: TextStyle(
                                color: fg,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  if (notice.body.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(notice.body,
                        style: TextStyle(color: AppColors.textSecondary)),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    _range(l, notice),
                    style:
                        TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l.landingAdminEdit,
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: l.timetableDelete,
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline, color: AppColors.error),
            ),
          ],
        ),
      ),
    );
  }

  static String _range(AppLocalizations l, LandingNotice n) {
    final f = DateFormat('d MMM yyyy');
    String d(String iso) {
      final p = DateTime.tryParse(iso);
      return p == null ? iso : f.format(p);
    }

    final from = n.fromDate.isEmpty ? l.landingAdminFromNow : d(n.fromDate);
    final to = n.toDate.isEmpty ? l.landingAdminNoEnd : d(n.toDate);
    return '$from – $to';
  }
}

IconData _toneIcon(String tone) => switch (tone) {
      LandingNotice.toneHoliday => Icons.beach_access_outlined,
      LandingNotice.toneImportant => Icons.priority_high_rounded,
      _ => Icons.campaign_outlined,
    };

/// Add or edit one notice.
class _NoticeDialog extends StatefulWidget {
  const _NoticeDialog({this.existing});

  final LandingNotice? existing;

  static Future<LandingNotice?> show(BuildContext context,
          {LandingNotice? existing}) =>
      showDialog<LandingNotice>(
        context: context,
        builder: (_) => _NoticeDialog(existing: existing),
      );

  @override
  State<_NoticeDialog> createState() => _NoticeDialogState();
}

class _NoticeDialogState extends State<_NoticeDialog> {
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _body = TextEditingController(text: widget.existing?.body ?? '');
  late String _tone = widget.existing?.tone ?? LandingNotice.toneHoliday;
  late String _from = widget.existing?.fromDate ??
      DateRangeSel.isoDay(DateRangeSel.jakartaToday());
  late String _to = widget.existing?.toDate ?? '';
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _dirty {
    final e = widget.existing;
    return _title.text.trim() != (e?.title ?? '') ||
        _body.text.trim() != (e?.body ?? '');
  }

  Future<void> _pick({required bool from}) async {
    final current = DateTime.tryParse(from ? _from : _to) ??
        (from
            ? DateRangeSel.jakartaToday()
            : (DateTime.tryParse(_from) ?? DateRangeSel.jakartaToday()));
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      final iso = DateRangeSel.isoDay(picked);
      if (from) {
        _from = iso;
      } else {
        _to = iso;
      }
      _error = null;
    });
  }

  void _submit() {
    final l = context.l10n;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = l.landingAdminNoticeTitleRequired);
      return;
    }
    if (_to.isNotEmpty && _from.isNotEmpty && _to.compareTo(_from) < 0) {
      setState(() => _error = l.landingAdminNoticeDatesWrong);
      return;
    }
    Navigator.of(context).pop(LandingNotice(
      id: widget.existing?.id ??
          DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      title: title,
      body: _body.text.trim(),
      tone: _tone,
      fromDate: _from,
      toDate: _to,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final f = DateFormat('d MMM yyyy');
    String show(String iso) {
      final d = DateTime.tryParse(iso);
      return d == null ? iso : f.format(d);
    }

    return DiscardGuard(
      isDirty: () => _dirty,
      child: AlertDialog(
        title: Text(widget.existing == null
            ? l.landingAdminNoticeAdd
            : l.landingAdminNoticeEdit),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.landingAdminNoticeLanguageHint,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: LandingNotice.toneHoliday,
                      icon: Icon(_toneIcon(LandingNotice.toneHoliday)),
                      label: Text(l.landingAdminToneHoliday),
                    ),
                    ButtonSegment(
                      value: LandingNotice.toneInfo,
                      icon: Icon(_toneIcon(LandingNotice.toneInfo)),
                      label: Text(l.landingAdminToneInfo),
                    ),
                    ButtonSegment(
                      value: LandingNotice.toneImportant,
                      icon: Icon(_toneIcon(LandingNotice.toneImportant)),
                      label: Text(l.landingAdminToneImportant),
                    ),
                  ],
                  selected: {_tone},
                  onSelectionChanged: (s) => setState(() => _tone = s.first),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _title,
                  autofocus: true,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: l.landingAdminNoticeTitle,
                    hintText: l.landingAdminNoticeTitleHint,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _body,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 600,
                  decoration: InputDecoration(
                    labelText: l.landingAdminNoticeBody,
                    hintText: l.landingAdminNoticeBodyHint,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pick(from: true),
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(l.landingAdminShowFrom(
                          _from.isEmpty ? l.landingAdminFromNow : show(_from))),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pick(from: false),
                      icon: const Icon(Icons.event_busy_outlined, size: 18),
                      label: Text(l.landingAdminShowUntil(
                          _to.isEmpty ? l.landingAdminNoEnd : show(_to))),
                    ),
                    if (_to.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() => _to = ''),
                        child: Text(l.landingAdminClearEnd),
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: AppColors.error)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.maybePop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(onPressed: _submit, child: Text(l.landingAdminSave)),
        ],
      ),
    );
  }
}
