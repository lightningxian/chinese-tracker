import 'package:cloud_firestore/cloud_firestore.dart' show Query;
import 'package:flutter/foundation.dart';

import '../../core/paging/date_range.dart';
import '../../core/paging/paged_controller.dart';
import '../../models/invoice.dart';
import '../../services/firestore_service.dart';
import '../../services/promotion_service.dart';

/// What the invoice list asks the database for: the Discarded list, or the
/// active list with an optional status and price-list item.
@immutable
class InvoiceFilter {
  const InvoiceFilter({this.discarded = false, this.status, this.itemId});

  final bool discarded;
  final InvoiceStatus? status;
  final String? itemId;

  /// The Discarded list ignores the status and item filters.
  InvoiceFilter get effective =>
      discarded ? const InvoiceFilter(discarded: true) : this;

  @override
  bool operator ==(Object other) =>
      other is InvoiceFilter &&
      other.discarded == discarded &&
      other.status == status &&
      other.itemId == itemId;

  @override
  int get hashCode => Object.hash(discarded, status, itemId);
}

/// Where [AdminInvoicesViewModel] gets its data. The app uses
/// [FirebaseInvoicesSource]; tests pass a fake.
abstract class InvoicesSource {
  PageSource<Invoice> page(DateRangeSel range, InvoiceFilter filter);
  Future<({int count, int amount})> totals(DateRangeSel range, InvoiceFilter filter);
  Future<Map<String, String>> staffLabels(Set<String> studentIds);
}

class FirebaseInvoicesSource implements InvoicesSource {
  FirebaseInvoicesSource(this.firestore, {PromotionService? promotions})
      : _promotions = promotions ?? PromotionService();

  final FirestoreService firestore;
  final PromotionService _promotions;

  Query<Map<String, dynamic>> _query(DateRangeSel range, InvoiceFilter f) {
    final e = f.effective;
    return firestore.invoiceQuery(range,
        discarded: e.discarded, status: e.status, priceItemId: e.itemId);
  }

  @override
  PageSource<Invoice> page(DateRangeSel range, InvoiceFilter filter) =>
      firestore.invoiceSource(_query(range, filter));

  @override
  Future<({int count, int amount})> totals(DateRangeSel range, InvoiceFilter filter) =>
      firestore.invoiceTotals(_query(range, filter));

  @override
  Future<Map<String, String>> staffLabels(Set<String> studentIds) =>
      _promotions.staffLabels(studentIds);
}

/// Review 2026-12-09: the state of the admin Payments list, moved out of
/// `AdminInvoicesTab` (which keeps the table, the dialogs and the sheets).
///
/// One page of invoices at a time in a date range (Build 9A); filters by
/// status and price-list item are database queries; the active and
/// Discarded counts and the active total are aggregations over the same
/// range and filters. Sorting by a column sorts the page on screen. Staff
/// labels (`中文名 (Latin name)`) are fetched only for the students on the
/// page.
class AdminInvoicesViewModel extends ChangeNotifier {
  AdminInvoicesViewModel(this._source, {bool autoLoad = true}) {
    pages = PagedController<Invoice>(
      build: (range) => _source.page(range, filter),
      autoLoad: autoLoad,
    )..addListener(_onPage);
    if (autoLoad) loadTotals();
  }

  final InvoicesSource _source;
  late final PagedController<Invoice> pages;
  bool _disposed = false;

  InvoiceFilter filter = const InvoiceFilter();
  String? sortColumnId;
  bool sortAscending = true;

  /// Staff labels of the students seen so far ('' = none found).
  Map<String, String> labels = const {};

  ({int count, int amount})? totals;
  int? discardedCount;
  int _totalsGen = 0;

  bool get showDiscarded => filter.discarded;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// `中文名 (Latin name)` from the profile, else the name on the invoice.
  String? studentLabel(Invoice inv) {
    final label = labels[inv.studentId];
    if (label != null && label.isNotEmpty) return label;
    final stored = inv.studentName ?? '';
    return stored.isEmpty ? null : stored;
  }

  /// The rows of this page, sorted by the chosen column.
  List<Invoice> get visible {
    final columnId = sortColumnId;
    final items = pages.items;
    if (columnId == null) return items;
    final sorted = [...items];
    sorted.sort((a, b) {
      final compare = switch (columnId) {
        'invoice' => a.invoiceNumber.compareTo(b.invoiceNumber),
        'student' => (studentLabel(a) ?? '')
            .toLowerCase()
            .compareTo((studentLabel(b) ?? '').toLowerCase()),
        'package' => a.packageSize.compareTo(b.packageSize),
        'amount' => a.amount.compareTo(b.amount),
        'due' => a.dueDate.compareTo(b.dueDate),
        'status' => a.status.index.compareTo(b.status.index),
        _ => 0,
      };
      return sortAscending ? compare : -compare;
    });
    return sorted;
  }

  void sortBy(String columnId) {
    if (sortColumnId == columnId) {
      sortAscending = !sortAscending;
    } else {
      sortColumnId = columnId;
      sortAscending = true;
    }
    _changed();
  }

  /// Active list or Discarded list (the counts stay as they are).
  void setShowDiscarded(bool value) {
    if (filter.discarded == value) return;
    filter = InvoiceFilter(
        discarded: value, status: filter.status, itemId: filter.itemId);
    _changed();
    pages.reload();
  }

  void setStatus(InvoiceStatus? status) {
    filter = InvoiceFilter(
        discarded: filter.discarded, status: status, itemId: filter.itemId);
    _changed();
    reload();
  }

  void setItem(String? itemId) {
    filter = InvoiceFilter(
        discarded: filter.discarded, status: filter.status, itemId: itemId);
    _changed();
    reload();
  }

  void setRange(DateRangeSel range) {
    pages.setRange(range);
    loadTotals();
  }

  /// After a filter or one of the page's own writes (paid, discarded…).
  void reload() {
    pages.reload();
    loadTotals();
  }

  Future<void> loadTotals() async {
    final gen = ++_totalsGen;
    final range = pages.range;
    final active = InvoiceFilter(status: filter.status, itemId: filter.itemId);
    try {
      final t = await _source.totals(range, active);
      final gone = await _source.totals(range, const InvoiceFilter(discarded: true));
      if (_disposed || gen != _totalsGen) return;
      totals = t;
      discardedCount = gone.count;
      _changed();
    } catch (e) {
      debugPrint('invoice totals: $e');
    }
  }

  Future<void> _onPage() async {
    _changed();
    final missing = pages.items
        .map((i) => i.studentId)
        .where((id) => id.isNotEmpty && !labels.containsKey(id))
        .toSet();
    if (missing.isEmpty) return;
    try {
      final found = await _source.staffLabels(missing);
      if (_disposed) return;
      labels = {...labels, for (final id in missing) id: found[id] ?? ''};
      _changed();
    } catch (e) {
      debugPrint('invoice labels: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    pages.dispose();
    super.dispose();
  }
}
