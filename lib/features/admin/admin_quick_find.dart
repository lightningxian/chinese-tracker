import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/load_errors.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/student_class_term.dart';
import '../../services/firestore_service.dart';
import '../../core/utils/shell_tabs.dart';

/// Review 2026-12-14: one search box for the admin, on every page. Finds a
/// page of the app, a person (by the first letters of any name) and a
/// voucher (by code or its student).
Future<void> showQuickFind(BuildContext context) async {
  final target = await showDialog<String>(
    context: context,
    builder: (_) => CloseOnAddressChange(
      child: _QuickFindDialog(firestore: context.read<FirestoreService>()),
    ),
  );
  if (target == null || !context.mounted) return;
  // A tab is an address of the shell itself; everything else opens on top,
  // with an arrow back to where the admin was.
  if (target.contains('?tab=')) {
    context.go(target);
  } else {
    unawaited(context.push(target));
  }
}

/// Every page an admin may look for by name; pure, so it can be tested.
List<({String label, String path, IconData icon})> quickFindPages(AppLocalizations l) => [
      (label: l.adminShellNavUsers, path: '/admin?tab=users', icon: Icons.people_outline),
      (label: l.routeTitleNewUser, path: '/admin/users/new', icon: Icons.person_add_outlined),
      (label: l.approvalTitle, path: '/admin/users/approval', icon: Icons.how_to_reg_outlined),
      (label: l.promotionTitle, path: '/admin/tests/promotion', icon: Icons.trending_up),
      (label: l.adminNavCalendar, path: '/admin?tab=classes', icon: Icons.event_outlined),
      (label: l.routeTitleNewClass, path: '/admin/session/new', icon: Icons.add),
      (label: l.timetableTitle, path: '/admin/timetable', icon: Icons.calendar_view_week_outlined),
      (label: l.adminShellNavExercises, path: '/admin?tab=exercises', icon: Icons.menu_book_outlined),
      (label: l.adminShellNavQuestionBank, path: '/admin/question-bank', icon: Icons.inventory_2_outlined),
      (label: l.testsTitle, path: '/admin?tab=tests', icon: Icons.timer_outlined),
      (label: l.testsResultsTitle, path: '/admin/tests/results', icon: Icons.fact_check_outlined),
      (label: l.markingTitle, path: '/admin/tests/marking', icon: Icons.rate_review_outlined),
      (label: l.testsCodesTitle, path: '/admin/tests/codes', icon: Icons.qr_code_2_outlined),
      (label: l.adminShellNavVouchers, path: '/admin?tab=vouchers', icon: Icons.confirmation_number_outlined),
      (label: l.routeTitleNewVoucher, path: '/admin/vouchers/new', icon: Icons.add),
      (label: l.navPayments, path: '/admin?tab=payments', icon: Icons.receipt_long_outlined),
      (label: l.adminPriceTitle, path: '/admin/price-list', icon: Icons.sell_outlined),
      (label: l.adminShellNavReports, path: '/admin?tab=reports', icon: Icons.bar_chart_outlined),
      (label: l.newsTitle, path: '/admin?tab=news', icon: Icons.campaign_outlined),
      (label: l.adminShellNavLanding, path: '/admin?tab=landing', icon: Icons.web_outlined),
      (label: l.orgSettingsTitle, path: '/admin/settings', icon: Icons.settings_outlined),
      (label: l.auditLogTitle, path: '/admin/audit-logs', icon: Icons.history),
      (label: l.clientErrorsTitle, path: '/admin/app-errors', icon: Icons.bug_report_outlined),
      (label: l.studentHomeQuickMaterials, path: '/admin/materials', icon: Icons.folder_open_outlined),
    ];

class _QuickFindDialog extends StatefulWidget {
  const _QuickFindDialog({required this.firestore});

  final FirestoreService firestore;

  @override
  State<_QuickFindDialog> createState() => _QuickFindDialogState();
}

class _QuickFindDialogState extends State<_QuickFindDialog> {
  final _text = TextEditingController();
  Timer? _wait;
  String _query = '';
  bool _busy = false;
  String? _error;
  List<AppUser> _people = const [];
  List<(StudentClassTerm, AppUser?)> _vouchers = const [];

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _changed(String text) {
    final q = text.trim();
    _wait?.cancel();
    setState(() {
      _query = q;
      _error = null;
      if (q.length < 2) {
        _people = const [];
        _vouchers = const [];
        _busy = false;
      } else {
        _busy = true;
      }
    });
    if (q.length < 2) return;
    _wait = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    final fs = widget.firestore;
    try {
      final found = await Future.wait<Object>([
        fs.userListQuery(search: q).limit(8).get().then(
            (s) => [for (final d in s.docs) AppUser.fromFirestore(d)]),
        fs.searchVouchers(q),
      ]);
      final people = found[0] as List<AppUser>;
      final terms = (found[1] as List<StudentClassTerm>).take(8).toList();
      final known = {for (final p in people) p.uid: p};
      final missing = {
        for (final t in terms)
          if (!known.containsKey(t.studentId)) t.studentId,
      };
      for (final u in await Future.wait(missing.map(fs.getUser))) {
        if (u != null) known[u.uid] = u;
      }
      if (!mounted || q != _query) return;
      setState(() {
        _people = people;
        _vouchers = [for (final t in terms) (t, known[t.studentId])];
        _busy = false;
      });
    } catch (e) {
      if (!mounted || q != _query) return;
      setState(() {
        _busy = false;
        _error = friendlyError(e);
      });
    }
  }

  void _open(String path) => Navigator.pop(context, path);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final low = _query.toLowerCase();
    final pages = low.isEmpty
        ? const <({String label, String path, IconData icon})>[]
        : quickFindPages(l)
            .where((p) => p.label.toLowerCase().contains(low))
            .take(5)
            .toList();
    final nothing = !_busy &&
        _error == null &&
        _query.length >= 2 &&
        pages.isEmpty &&
        _people.isEmpty &&
        _vouchers.isEmpty;
    final first = pages.isNotEmpty
        ? pages.first.path
        : _people.isNotEmpty
            ? '/admin/users/${_people.first.uid}'
            : _vouchers.isNotEmpty
                ? '/admin/vouchers/${_vouchers.first.$1.id}'
                : null;

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
          child: Text(text,
              style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700)),
        );

    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: TextField(
                controller: _text,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _changed,
                onSubmitted: (_) {
                  if (first != null && !_busy) _open(first);
                },
                decoration: InputDecoration(
                  hintText: l.quickFindHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  if (_query.length < 2 && pages.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(l.quickFindStart,
                          style: TextStyle(color: AppColors.textSecondary)),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_error!, style: TextStyle(color: AppColors.error)),
                    ),
                  if (nothing)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(l.quickFindNothing(_query),
                          style: TextStyle(color: AppColors.textSecondary)),
                    ),
                  if (pages.isNotEmpty) heading(l.quickFindPages),
                  for (final p in pages)
                    ListTile(
                      dense: true,
                      leading: Icon(p.icon, size: 20),
                      title: Text(p.label, style: const TextStyle(fontSize: 15)),
                      onTap: () => _open(p.path),
                    ),
                  if (_people.isNotEmpty) heading(l.quickFindPeople),
                  for (final u in _people)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.person_outline, size: 20),
                      title: Text(u.staffLabel, style: const TextStyle(fontSize: 15)),
                      subtitle: Text([
                        _role(l, u),
                        if ((u.level ?? '').isNotEmpty) u.level!,
                        if (!u.active) l.studentInactive,
                      ].join(' · ')),
                      onTap: () => _open('/admin/users/${u.uid}'),
                    ),
                  if (_vouchers.isNotEmpty) heading(l.quickFindVouchers),
                  for (final (t, u) in _vouchers)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.confirmation_number_outlined, size: 20),
                      title: Text(t.voucherCode ?? t.id, style: const TextStyle(fontSize: 15)),
                      subtitle: Text([
                        if (u != null) u.staffLabel,
                        l.parentGlanceSessionsLeft(t.sessionsRemaining),
                      ].join(' · ')),
                      onTap: () => _open('/admin/vouchers/${t.id}'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _role(AppLocalizations l, AppUser u) => u.isAdmin
      ? l.adminUsersRoleAdmin
      : u.isTeacher
          ? l.adminUsersRoleTeacher
          : u.isParent
              ? l.adminUsersRoleParent
              : l.adminUsersRoleStudent;
}
