// Review 2026-12-09: the admin Payments list rules, tested without Firebase
// through AdminInvoicesViewModel and a fake data source.
import 'package:chinese_tracker/core/paging/date_range.dart';
import 'package:chinese_tracker/core/paging/paged_controller.dart';
import 'package:chinese_tracker/features/admin/admin_invoices_view_model.dart';
import 'package:chinese_tracker/models/invoice.dart';
import 'package:flutter_test/flutter_test.dart';

Invoice _inv(String n, String student, int amount, InvoiceStatus status,
        {String item = 'package', String? name}) =>
    Invoice(
      id: n,
      invoiceNumber: n,
      studentId: student,
      teacherId: 't1',
      packageSize: 8,
      item: item,
      amount: amount,
      status: status,
      dueDate: '2026-12-${n.substring(n.length - 2)}',
      studentName: name,
    );

final _all = [
  _inv('INV-03', 's1', 300, InvoiceStatus.pending, name: 'Budi'),
  _inv('INV-01', 's2', 100, InvoiceStatus.paid),
  _inv('INV-02', 's3', 200, InvoiceStatus.pending, item: 'book'),
  _inv('INV-04', 's1', 400, InvoiceStatus.discarded),
];

class _FakeSource implements InvoicesSource {
  final pageFilters = <InvoiceFilter>[];
  final totalsFilters = <InvoiceFilter>[];
  final labelCalls = <Set<String>>[];

  List<Invoice> _rows(InvoiceFilter f) {
    final e = f.effective;
    return _all.where((i) {
      if (e.discarded) return i.status == InvoiceStatus.discarded;
      if (i.status == InvoiceStatus.discarded) return false;
      if (e.status != null && i.status != e.status) return false;
      if (e.itemId != null && i.item != e.itemId) return false;
      return true;
    }).toList();
  }

  @override
  PageSource<Invoice> page(DateRangeSel range, InvoiceFilter filter) {
    pageFilters.add(filter);
    return ListPageSource(_rows(filter));
  }

  @override
  Future<({int count, int amount})> totals(DateRangeSel range, InvoiceFilter filter) async {
    totalsFilters.add(filter);
    final rows = _rows(filter);
    return (count: rows.length, amount: rows.fold<int>(0, (a, i) => a + i.amount));
  }

  @override
  Future<Map<String, String>> staffLabels(Set<String> studentIds) async {
    labelCalls.add(studentIds);
    return {if (studentIds.contains('s2')) 's2': '王小明 (Andi)'};
  }
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('first load: the active page, totals, the Discarded count, labels once', () async {
    final source = _FakeSource();
    final vm = AdminInvoicesViewModel(source);
    await _settle();
    expect(vm.pages.items.map((i) => i.invoiceNumber), ['INV-03', 'INV-01', 'INV-02']);
    expect(vm.totals, (count: 3, amount: 600));
    expect(vm.discardedCount, 1);
    expect(source.labelCalls, [
      {'s1', 's2', 's3'}
    ]);
    // Profile label first, then the name on the invoice, else nothing.
    expect(vm.studentLabel(_all[1]), '王小明 (Andi)');
    expect(vm.studentLabel(_all[0]), 'Budi');
    expect(vm.studentLabel(_all[2]), isNull);

    vm.reload();
    await _settle();
    expect(source.labelCalls, hasLength(1), reason: 'labels are kept between pages');
    vm.dispose();
  });

  test('sorting a column, then the same column again reverses it', () async {
    final vm = AdminInvoicesViewModel(_FakeSource());
    await _settle();
    vm.sortBy('amount');
    expect(vm.visible.map((i) => i.amount), [100, 200, 300]);
    vm.sortBy('amount');
    expect(vm.visible.map((i) => i.amount), [300, 200, 100]);
    vm.sortBy('invoice');
    expect(vm.sortAscending, isTrue);
    expect(vm.visible.first.invoiceNumber, 'INV-01');
    vm.sortBy('student');
    // '' (no label) sorts before 'budi' and '王小明 (andi)'.
    expect(vm.visible.map((i) => i.studentId), ['s3', 's1', 's2']);
    vm.dispose();
  });

  test('status and item filters are queries and change the totals', () async {
    final source = _FakeSource();
    final vm = AdminInvoicesViewModel(source);
    await _settle();
    vm.setStatus(InvoiceStatus.pending);
    await _settle();
    expect(vm.pages.items.map((i) => i.invoiceNumber), ['INV-03', 'INV-02']);
    expect(vm.totals, (count: 2, amount: 500));
    vm.setItem('book');
    await _settle();
    expect(vm.pages.items.single.invoiceNumber, 'INV-02');
    expect(vm.totals, (count: 1, amount: 200));
    expect(source.pageFilters.last,
        const InvoiceFilter(status: InvoiceStatus.pending, itemId: 'book'));
    vm.dispose();
  });

  test('the Discarded list ignores the filters and keeps the active totals', () async {
    final source = _FakeSource();
    final vm = AdminInvoicesViewModel(source);
    await _settle();
    vm.setStatus(InvoiceStatus.paid);
    await _settle();
    final totalsBefore = vm.totals;
    final totalsCalls = source.totalsFilters.length;

    vm.setShowDiscarded(true);
    await _settle();
    expect(vm.showDiscarded, isTrue);
    expect(vm.pages.items.single.invoiceNumber, 'INV-04');
    expect(vm.totals, totalsBefore);
    expect(source.totalsFilters.length, totalsCalls, reason: 'switching lists reads no totals');

    vm.setShowDiscarded(false);
    await _settle();
    expect(vm.pages.items.single.invoiceNumber, 'INV-01', reason: 'the status filter is kept');
    vm.dispose();
  });

  test('a changed date range reloads the page and the totals', () async {
    final source = _FakeSource();
    final vm = AdminInvoicesViewModel(source);
    await _settle();
    final pagesBefore = source.pageFilters.length;
    final totalsBefore = source.totalsFilters.length;
    vm.setRange(DateRangeSel.preset(RangePreset.today));
    await _settle();
    expect(source.pageFilters.length, greaterThan(pagesBefore));
    expect(source.totalsFilters.length, totalsBefore + 2);
    vm.dispose();
  });
}
