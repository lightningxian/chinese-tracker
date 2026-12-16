import '../core/utils/name_pinyin.dart';
import 'app_user.dart';
import 'attendance_record.dart';
import 'student_class_term.dart';
import 'voucher_timeline.dart';

/// What one box of the sheet holds.
enum TermCellKind {
  /// Not used yet.
  empty,

  /// A class the voucher paid for (the date is shown).
  used,

  /// Used on paper or typed before the app kept the class history: no date.
  paper,

  /// Booked ahead, not taken yet (the date is shown, lighter).
  booked,
}

class TermCell {
  const TermCell(this.kind, [this.dateKey = '']);

  final TermCellKind kind;

  /// `yyyy-MM-dd` for used and booked boxes.
  final String dateKey;

  /// "12/9" as on the paper sheet; "✓" for a class with no date.
  String get label {
    if (kind == TermCellKind.paper) return '✓';
    final d = DateTime.tryParse(dateKey);
    if (d == null) return '';
    return '${d.day}/${d.month}';
  }
}

/// One voucher as a row of the paper "DAFTAR TERM MURID" sheet.
class TermSheetRow {
  const TermSheetRow({
    required this.term,
    required this.chineseName,
    required this.latinName,
    this.pinyinName = '',
    required this.cells,
    required this.left,
    required this.lastDateKey,
  });

  final StudentClassTerm term;
  final String chineseName;
  final String latinName;

  /// NAMA PINYIN, made from the Chinese name ("" without one).
  final String pinyinName;

  /// The paper sheet is in pinyin order; a name without Chinese sorts by its Latin name.
  String get sortName =>
      (pinyinName.isNotEmpty ? pinyinName : latinName).toLowerCase();
  final List<TermCell> cells;

  /// SISA: sessions left on the voucher (the voucher's own counter).
  final int left;

  /// The last class (or the deadline when there was none), for "finished lately".
  final String lastDateKey;

  int get packageSize => term.packageSize;

  /// Red on the paper sheet.
  bool get finished => left <= 0;

  /// Orange on the paper sheet.
  bool get lastOne => left == 1;

  /// Builds the row from the voucher, its history ([ledger]) and the
  /// student's class visits ([visits], for classes charged before the
  /// history existed and for bookings), the same way the voucher page does.
  static TermSheetRow build({
    required StudentClassTerm term,
    required List<VoucherLedgerEntry> ledger,
    required List<AttendanceRecord> visits,
    AppUser? student,
  }) {
    final events =
        VoucherEvent.build(termId: term.id, ledger: ledger, visits: visits);
    final used = events
        .where((e) => e.usedSession)
        .map((e) => e.dateKey)
        .toList()
      ..sort();
    final booked = events
        .where((e) => e.kind == VoucherEventKind.booked)
        .map((e) => e.dateKey)
        .toList()
      ..sort();
    final size = term.packageSize <= 0 ? 8 : term.packageSize;
    // Classes counted on the voucher with no line in the history (moved from
    // paper, or typed): boxes without a date, before the dated ones.
    final paper = (term.sessionsUsed - used.length).clamp(0, size);
    final cells = <TermCell>[
      for (var i = 0; i < paper; i++) const TermCell(TermCellKind.paper),
      for (final d in used) TermCell(TermCellKind.used, d),
      for (final d in booked) TermCell(TermCellKind.booked, d),
    ];
    final boxes = <TermCell>[
      for (var i = 0; i < size; i++)
        i < cells.length ? cells[i] : const TermCell(TermCellKind.empty),
    ];
    final last = used.isNotEmpty ? used.last : term.deadlineDate;
    return TermSheetRow(
      term: term,
      chineseName: student?.displayNameChinese ?? '',
      pinyinName: NamePinyin.of(student?.displayNameChinese),
      latinName: student?.latinName ?? term.studentId,
      cells: boxes,
      left: term.sessionsRemaining < 0 ? 0 : term.sessionsRemaining,
      lastDateKey: last,
    );
  }
}

/// One table of the sheet: all vouchers of one size (16 × or 8 × pertemuan).
class TermSheetGroup {
  const TermSheetGroup(this.packageSize, this.rows);

  final int packageSize;
  final List<TermSheetRow> rows;
}

abstract final class TermSheet {
  /// Which vouchers the sheet shows: every active one, and (when
  /// [withFinished]) those that ran out or expired with a class or a
  /// deadline in the last [finishedDays] days. Grouped by size, biggest
  /// first; rows sorted by the Latin name, then the voucher code.
  static List<TermSheetGroup> group(
    List<TermSheetRow> rows, {
    required String todayKey,
    bool withFinished = true,
    int finishedDays = 30,
  }) {
    final today = DateTime.tryParse(todayKey) ?? DateTime.now();
    final cutoff = _key(today.subtract(Duration(days: finishedDays)));
    final shown = rows.where((r) {
      final st = r.term.status;
      if (st == StudentClassTerm.statusActive && r.left > 0) {
        // Past its deadline but not expired by the night job yet: still shown.
        return true;
      }
      if (!withFinished) return false;
      if (st != StudentClassTerm.statusActive &&
          st != StudentClassTerm.statusDepleted &&
          st != StudentClassTerm.statusExpired) {
        return false;
      }
      return r.lastDateKey.isNotEmpty && r.lastDateKey.compareTo(cutoff) >= 0;
    }).toList();
    final bySize = <int, List<TermSheetRow>>{};
    for (final r in shown) {
      bySize.putIfAbsent(r.cells.length, () => []).add(r);
    }
    final sizes = bySize.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final s in sizes)
        TermSheetGroup(
          s,
          bySize[s]!
            ..sort((a, b) {
              final byName = a.sortName.compareTo(b.sortName);
              if (byName != 0) return byName;
              return (a.term.voucherCode ?? '')
                  .compareTo(b.term.voucherCode ?? '');
            }),
        ),
    ];
  }

  static String _key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The sheet as CSV rows (Excel opens the file): a title line per table,
  /// then the header and the rows, a blank line between tables.
  static List<List<Object?>> csvRows(
    List<TermSheetGroup> groups, {
    required String Function(int size) title,
    required List<String> header,
  }) {
    final out = <List<Object?>>[];
    for (final g in groups) {
      if (out.isNotEmpty) out.add(const []);
      out.add([title(g.packageSize)]);
      out.add(
          [...header, for (var i = 1; i <= g.packageSize; i++) '$i', 'SISA']);
      var n = 0;
      for (final r in g.rows) {
        n++;
        out.add([
          n,
          r.pinyinName,
          r.chineseName,
          r.latinName,
          r.term.voucherCode ?? '',
          r.term.priceNote,
          for (final c in r.cells)
            c.kind == TermCellKind.booked ? '(${c.label})' : c.label,
          r.left,
        ]);
      }
    }
    return out;
  }
}
