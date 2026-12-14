import 'package:chinese_tracker/core/widgets/voucher_validity.dart';
import 'package:chinese_tracker/l10n/generated/app_localizations_en.dart';
import 'package:chinese_tracker/models/pricing_settings.dart';
import 'package:chinese_tracker/models/student_class_term.dart';
import 'package:chinese_tracker/models/voucher_timeline.dart';
import 'package:flutter_test/flutter_test.dart';

StudentClassTerm _t(String id, String deadline, {int validDays = 60, String status = 'active'}) =>
    StudentClassTerm(
      id: id,
      studentId: 's1',
      packageSize: 8,
      sessionsRemaining: 8,
      sessionsUsed: 0,
      status: status,
      startDate: '2026-12-14',
      deadlineDate: deadline,
      validDays: validDays,
    );

// Owner 2026-12-14: the 2 months start on the first class the student attends.
void main() {
  final l = AppLocalizationsEn();

  test('a voucher without a deadline waits for its first class and is usable', () {
    final w = _t('w', '');
    expect(w.waitsForFirstClass, isTrue);
    expect(w.isWithinTermDates, isTrue);
    expect(w.daysLeft(), isNull);
    expect(voucherUntilText(l, w), '60 days from the first class');
    expect(voucherUntilText(l, _t('d', '2027-02-18')), '18 Feb 2027');
    // Old vouchers without a date, and used-up ones, do not "wait".
    expect(_t('o', '', validDays: 0).waitsForFirstClass, isFalse);
    expect(_t('x', '', status: 'depleted').waitsForFirstClass, isFalse);
  });

  test('the started voucher is used before the waiting one', () {
    final terms = [_t('waiting', ''), _t('started', '2027-01-20')];
    expect(voucherInUseId(terms, '2026-12-20'), 'started');
    expect(vouchersInOrder(terms, '2026-12-20').map((t) => t.id), ['started', 'waiting']);
  });

  test('a voucher moved from paper is not an unpaid one', () {
    StudentClassTerm t({String source = '', String? invoice}) => StudentClassTerm(
          id: 'v', studentId: 's1', packageSize: 16, sessionsRemaining: 11, //
          sessionsUsed: 5, status: 'active', startDate: '2026-11-20',
          deadlineDate: '2027-01-19', source: source, sourceInvoiceId: invoice,
        );
    expect(t(source: StudentClassTerm.sourceBeforeApp).isFromBeforeApp, isTrue);
    expect(t().isFromBeforeApp, isFalse);
    expect(t(source: StudentClassTerm.sourceBeforeApp, invoice: 'i1').isFromBeforeApp, isFalse);
  });

  test('validity comes from the package, else from the Price list', () {
    expect(PricingSettings.defaults.validDaysFor(8), 60);
    expect(PricingSettings.defaults.validDaysFor(99), PricingSettings.defaults.termValidDays);
  });
}
