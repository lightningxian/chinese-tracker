part of '../firestore_service.dart';

/// Review 2026-12-09: [FirestoreService] split by topic. Invoices, the price list and vouchers (class terms).
/// Same library as the service, so call sites are unchanged.
extension FirestoreServicePaymentsData on FirestoreService {

  Stream<List<StudentClassTerm>> watchAllClassTerms() {
    return _db
        .collection(AppConstants.studentClassTermsCollection)
        .snapshots().noticeErrors()
        .map((snap) {
      final terms = snap.docs.map(StudentClassTerm.fromFirestore).toList();
      terms.sort((a, b) {
        final aTime = a.createdAt ?? a.purchasedAt ?? DateTime(1970);
        final bTime = b.createdAt ?? b.purchasedAt ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });
      return terms;
    });
  }

  /// Build 9 Then list: the admin's vouchers, newest first, in [range].
  PageSource<StudentClassTerm> voucherSource(DateRangeSel range) => FirestorePageSource(
      applyDateRange(
          _db
              .collection(AppConstants.studentClassTermsCollection)
              .orderBy('createdAt', descending: true),
          'createdAt',
          range),
      StudentClassTerm.fromFirestore);

  /// Vouchers matching a search: a voucher code that starts with [text], or
  /// a student whose name matches it (through the Users search index).
  /// Bounded (50 + 10 students), so it is read at once.
  Future<List<StudentClassTerm>> searchVouchers(String text) async {
    final col = _db.collection(AppConstants.studentClassTermsCollection);
    final raw = text.trim();
    final out = <String, StudentClassTerm>{};
    if (raw.isNotEmpty) {
      final upper = raw.toUpperCase();
      final byCode = await col
          .where('voucherCode', isGreaterThanOrEqualTo: upper)
          .where('voucherCode', isLessThan: '$upper\uf8ff')
          .limit(50)
          .get();
      for (final d in byCode.docs) {
        out[d.id] = StudentClassTerm.fromFirestore(d);
      }
      final students = await userListQuery(role: AppConstants.roleStudent, search: raw)
          .limit(10)
          .get();
      final ids = students.docs.map((d) => d.id).toList();
      if (ids.isNotEmpty) {
        final byStudent = await col.where('studentId', whereIn: ids).limit(50).get();
        for (final d in byStudent.docs) {
          out[d.id] = StudentClassTerm.fromFirestore(d);
        }
      }
    }
    return out.values.toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
  }

  /// Invoices by id (the vouchers on one page), 30 ids per read.
  Future<Map<String, Invoice>> invoicesByIds(Iterable<String> ids) async {
    final list = ids.where((id) => id.isNotEmpty).toSet().toList();
    final out = <String, Invoice>{};
    for (var i = 0; i < list.length; i += 30) {
      final snap = await _db
          .collection(AppConstants.invoicesCollection)
          .where(FieldPath.documentId, whereIn: list.skip(i).take(30).toList())
          .get();
      for (final d in snap.docs) {
        out[d.id] = Invoice.fromFirestore(d);
      }
    }
    return out;
  }

  /// The classes charged to one voucher (read when its card is opened).
  Future<List<AttendanceRecord>> termVisits(String studentId, String termId) async {
    final snap = await _db
        .collection(AppConstants.attendanceCollection)
        .where('studentId', isEqualTo: studentId)
        .where('classTermId', isEqualTo: termId)
        .get();
    return snap.docs
        .map(AttendanceRecord.fromFirestore)
        .where((r) => r.attended || r.joinedByStudent)
        .toList()
      ..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
  }

  Stream<List<StudentClassTerm>> watchStudentClassTerms(String studentId) {
    return _db
        .collection(AppConstants.studentClassTermsCollection)
        .where('studentId', isEqualTo: studentId)
        .snapshots().noticeErrors()
        .map((snap) {
      final terms = snap.docs.map(StudentClassTerm.fromFirestore).toList();
      terms.sort((a, b) {
        final aTime = a.createdAt ?? a.purchasedAt ?? DateTime(1970);
        final bTime = b.createdAt ?? b.purchasedAt ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });
      return terms;
    });
  }

  /// Groups concluded visits by the term package they were charged to.
  Map<String, List<AttendanceRecord>> visitsByTermId(
    List<AttendanceRecord> creditedVisits,
  ) {
    final grouped = <String, List<AttendanceRecord>>{};
    for (final record in creditedVisits) {
      final termId = record.classTermId;
      if (termId == null || termId.isEmpty) continue;
      grouped.putIfAbsent(termId, () => []).add(record);
    }
    for (final visits in grouped.values) {
      visits.sort((a, b) {
        final byDate = b.sessionDate.compareTo(a.sessionDate);
        if (byDate != 0) return byDate;
        return b.startMinutes.compareTo(a.startMinutes);
      });
    }
    return grouped;
  }

  Future<String> createClassTermPackage({
    required String studentId,
    required int packageSize,
    required String createdByTeacherId,
    required DateTime startDate,
    required DateTime? deadlineDate,
    required int validDays,
    String? notes,
    String? sourceInvoiceId,
    String? source,
  }) async {
    if (packageSize <= 0) {
      throw ArgumentError('packageSize must be at least 1');
    }
    if (deadlineDate != null && deadlineDate.isBefore(startDate)) {
      throw ArgumentError('Deadline must be on or after the start date.');
    }

    final voucherCode = await _generateVoucherCode();

    final doc =
        await _db.collection(AppConstants.studentClassTermsCollection).add({
      'studentId': studentId,
      'packageSize': packageSize,
      'sessionsRemaining': packageSize,
      'sessionsUsed': 0,
      'status': StudentClassTerm.statusActive,
      'startDate': FirestoreService.sessionDateKey(startDate),
      // Owner 2026-12-14: no deadline = it starts at the first class the
      // student attends (closeSession).
      'deadlineDate': deadlineDate == null
          ? ''
          : FirestoreService.sessionDateKey(deadlineDate),
      'validDays': validDays,
      'createdBy': createdByTeacherId,
      'voucherCode': voucherCode,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (sourceInvoiceId != null && sourceInvoiceId.isNotEmpty)
        'sourceInvoiceId': sourceInvoiceId,
      if (source != null) 'source': source,
      'purchasedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// Links an existing term to the invoice that pays for it.
  Future<void> linkClassTermToInvoice({
    required String termId,
    required String invoiceId,
  }) =>
      _db
          .collection(AppConstants.studentClassTermsCollection)
          .doc(termId)
          .update({'sourceInvoiceId': invoiceId});

  /// Pending invoice recorded by staff for a payment made at the centre
  /// (cash or bank transfer). An admin settles it with
  /// `PaymentService.markInvoicePaid`, which credits the sessions
  /// server-side. [classTermId] links it to a term that already exists.
  Future<String> createManualInvoice({
    required AppUser student,
    required PriceItem item,
    required String createdBy,
    required DateTime dueDate,
    String? classTermId,
  }) async {
    final now = DateTime.now();
    final number =
        'ES-INV-${now.millisecondsSinceEpoch}-M${now.microsecond % 1000}';
    final doc = await _db.collection(AppConstants.invoicesCollection).add({
      'invoiceNumber': number,
      'studentId': student.uid,
      'studentName': student.displayNameIndonesian,
      'teacherId': student.teacherId ?? createdBy,
      'item': item.kind == PriceKind.book ? AppConstants.bookItem : 'package',
      'description': item.name,
      'packageSize': item.sessions,
      'priceItemId': item.id,
      'kind': item.kind.value,
      'sessions': item.sessions,
      'amount': item.price,
      'currency': 'IDR',
      'status': InvoiceStatus.pending.value,
      'paymentMethod': 'manual',
      'dueDate': FirestoreService.sessionDateKey(dueDate),
      if (classTermId != null && classTermId.isNotEmpty)
        'classTermId': classTermId,
      'createdBy': createdBy,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// Admin removes a pending invoice recorded by mistake (rules refuse
  /// anything that is not pending).
  Future<void> deleteInvoice(String invoiceId) =>
      _db.collection(AppConstants.invoicesCollection).doc(invoiceId).delete();

  /// Owner 2026-12-01: the code comes from the server's monthly counter
  /// (`reserveVoucherCode`), so a deleted voucher's code is never given again
  /// and two staff saving at once cannot share one. If the function cannot
  /// be reached, the highest code of the month is read (one document, not the
  /// whole collection as before) and the next one is used.
  Future<String> _generateVoucherCode() async {
    try {
      final r = await FirebaseFunctions.instance
          .httpsCallable('reserveVoucherCode')
          .call<dynamic>();
      final code = (r.data as Map?)?['code'] as String?;
      if (code != null && code.isNotEmpty) return code;
    } catch (_) {
      // Falls back below.
    }
    final now = DateTime.now();
    final prefix = '${now.year}_${now.month.toString().padLeft(2, '0')}_';
    final snap = await _db
        .collection(AppConstants.studentClassTermsCollection)
        .where('voucherCode', isGreaterThanOrEqualTo: prefix)
        .where('voucherCode', isLessThan: '$prefix\uf8ff')
        .orderBy('voucherCode', descending: true)
        .limit(1)
        .get();
    final last = snap.docs.isEmpty
        ? ''
        : snap.docs.first.data()['voucherCode'] as String? ?? '';
    final seq = (int.tryParse(last.length > prefix.length
                ? last.substring(prefix.length)
                : '') ??
            0) +
        1;
    return '$prefix${seq.toString().padLeft(3, '0')}';
  }

  Future<StudentClassTerm?> getClassTerm(String termId) async {
    final doc = await _db
        .collection(AppConstants.studentClassTermsCollection)
        .doc(termId)
        .get();
    if (!doc.exists) return null;
    return StudentClassTerm.fromFirestore(doc);
  }

  /// [deadlineDate] null = the voucher waits for its first class and is then
  /// valid for [validDays] days.
  Future<void> updateClassTerm({
    required String termId,
    required DateTime startDate,
    required DateTime? deadlineDate,
    required int validDays,
    required int sessionsRemaining,
    String? notes,
  }) async {
    if (deadlineDate != null && deadlineDate.isBefore(startDate)) {
      throw ArgumentError('Deadline must be on or after the start date.');
    }

    final ref =
        _db.collection(AppConstants.studentClassTermsCollection).doc(termId);
    final snap = await ref.get();
    if (!snap.exists) throw StateError('Term not found.');

    final packageSize = snap.data()?['packageSize'] as int? ?? 8;
    final remaining = sessionsRemaining.clamp(0, packageSize);
    final used = packageSize - remaining;

    final start = FirestoreService.sessionDateKey(startDate);
    final deadline =
        deadlineDate == null ? '' : FirestoreService.sessionDateKey(deadlineDate);
    final datesChanged = deadline != (snap.data()?['deadlineDate'] ?? '') ||
        start != (snap.data()?['startDate'] ?? '');
    await ref.update({
      'startDate': start,
      'deadlineDate': deadline,
      if (deadlineDate == null) 'validDays': validDays,
      // Dates typed by staff are no longer moved by the class history.
      if (datesChanged) 'firstClassId': FieldValue.delete(),
      'sessionsRemaining': remaining,
      'sessionsUsed': used,
      'status': remaining <= 0
          ? StudentClassTerm.statusDepleted
          : StudentClassTerm.statusActive,
      if (notes != null)
        'notes': notes.trim().isEmpty ? FieldValue.delete() : notes.trim(),
    });
  }

  /// Owner 2026-12-01: deletes a voucher through `deleteVoucher`, which also
  /// puts the invoice it came from on the Discarded list with [reason].
  /// Refused once a session of it was used or booked.
  Future<void> deleteClassTerm(String termId, {required String reason}) async {
    try {
      await FirebaseFunctions.instance.httpsCallable('deleteVoucher').call<dynamic>({
        'termId': termId,
        'reason': reason.trim(),
      });
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Could not delete the voucher.');
    }
  }

  /// Owner 2026-12-14: while the centre moves from paper to the app, an
  /// admin opens a voucher without a payment, with the sessions already used
  /// on paper. The rules let a voucher start full only, so the used ones are
  /// set right after. `ledgerBaseUsed`: these classes are not in the app's
  /// history, so the voucher check does not miss them.
  Future<String> createVoucherFromBeforeApp({
    required String studentId,
    required int packageSize,
    required int sessionsRemaining,
    required String createdBy,
    required DateTime startDate,
    required DateTime? deadlineDate,
    required int validDays,
    String? notes,
  }) async {
    final left = sessionsRemaining.clamp(1, packageSize);
    final id = await createClassTermPackage(
      studentId: studentId,
      packageSize: packageSize,
      createdByTeacherId: createdBy,
      startDate: startDate,
      deadlineDate: deadlineDate,
      validDays: validDays,
      notes: notes,
      source: StudentClassTerm.sourceBeforeApp,
    );
    if (left < packageSize) {
      await _db
          .collection(AppConstants.studentClassTermsCollection)
          .doc(id)
          .update({
        'sessionsRemaining': left,
        'sessionsUsed': packageSize - left,
        'ledgerBaseUsed': packageSize - left,
      });
    }
    return id;
  }

  Future<void> _refundClassSession(String classTermId) async {
    final ref = _db
        .collection(AppConstants.studentClassTermsCollection)
        .doc(classTermId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data()!;
      final remaining = data['sessionsRemaining'] as int? ?? 0;
      final used = data['sessionsUsed'] as int? ?? 0;
      final packageSize = data['packageSize'] as int? ?? remaining + used;
      tx.update(ref, {
        'sessionsRemaining': (remaining + 1).clamp(0, packageSize),
        'sessionsUsed': (used - 1).clamp(0, packageSize),
        'status': StudentClassTerm.statusActive,
      });
    });
  }

  // ---------------------------------------------------------------------------
  // Invoices (Phase 1 — payments)
  // ---------------------------------------------------------------------------

  Stream<List<Invoice>> _mapInvoices(Query<Map<String, dynamic>> query) {
    return query.snapshots().noticeErrors().map((snap) {
      final invoices = snap.docs.map(Invoice.fromFirestore).toList();
      invoices.sort((a, b) {
        final aAt = a.createdAt ?? DateTime(1970);
        final bAt = b.createdAt ?? DateTime(1970);
        return bAt.compareTo(aAt);
      });
      return invoices;
    });
  }

  /// All invoices — admin view. Filtered client-side sort (rules gate access).
  /// Build 9A session 2: the admin's invoices, newest first, within
  /// [range]; discarded ones apart; status and price item as query filters
  /// (indexes: status + createdAt, status + priceItemId + createdAt).
  Query<Map<String, dynamic>> invoiceQuery(
    DateRangeSel range, {
    bool discarded = false,
    InvoiceStatus? status,
    String? priceItemId,
  }) {
    Query<Map<String, dynamic>> q =
        _db.collection(AppConstants.invoicesCollection);
    if (discarded) {
      q = q.where('status', isEqualTo: InvoiceStatus.discarded.value);
    } else if (status != null) {
      q = q.where('status', isEqualTo: status.value);
    } else {
      q = q.where('status', whereIn: [
        for (final s in InvoiceStatus.values)
          if (s != InvoiceStatus.discarded) s.value,
      ]);
    }
    if (priceItemId != null) q = q.where('priceItemId', isEqualTo: priceItemId);
    return applyDateRange(
        q.orderBy('createdAt', descending: true), 'createdAt', range);
  }

  PageSource<Invoice> invoiceSource(Query<Map<String, dynamic>> query) =>
      FirestorePageSource(query, Invoice.fromFirestore);

  /// How many invoices a query matches and their amount, read as two
  /// aggregations (no documents are downloaded).
  Future<({int count, int amount})> invoiceTotals(
      Query<Map<String, dynamic>> query) async {
    final a = await query.aggregate(count(), sum('amount')).get();
    return (count: a.count ?? 0, amount: (a.getSum('amount') ?? 0).round());
  }

  Stream<List<Invoice>> watchAllInvoices() {
    return _mapInvoices(_db.collection(AppConstants.invoicesCollection));
  }

  /// Invoices for one student (student self-view or parent/staff scoped view).
  Stream<List<Invoice>> watchStudentInvoices(String studentId) {
    if (studentId.isEmpty) return Stream.value(const []);
    // Owner 2026-11-24: discarded invoices are not shown here (admin only).
    return _mapInvoices(
      _db
          .collection(AppConstants.invoicesCollection)
          .where('studentId', isEqualTo: studentId),
    ).map((list) => list.where((i) => !i.isDiscarded).toList());
  }

  /// Owner 2026-11-24: discard an invoice with a reason, or restore it.
  /// Owner 2026-12-01: the invoice's voucher (if unused) is deleted with it.
  Future<void> discardInvoice(String invoiceId, {String reason = '', bool restore = false}) async {
    try {
      await FirebaseFunctions.instance.httpsCallable('discardInvoice').call<dynamic>({
        'invoiceId': invoiceId,
        if (reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (restore) 'restore': true,
      });
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Could not change the invoice.');
    }
  }

  /// Invoices owned by a teacher (their students).
  Stream<List<Invoice>> watchTeacherInvoices(String teacherId) {
    if (teacherId.isEmpty) return Stream.value(const []);
    return _mapInvoices(
      _db
          .collection(AppConstants.invoicesCollection)
          .where('teacherId', isEqualTo: teacherId),
    ).map((list) => list.where((i) => !i.isDiscarded).toList());
  }

  Stream<PricingSettings> watchPricing() => _pricingRef.snapshots().noticeErrors().map(
        (doc) => doc.exists
            ? PricingSettings.fromSnapshot(doc)
            : PricingSettings.defaults,
      );

  Future<void> updatePricing(PricingSettings pricing) async {
    await _pricingRef.set({
      ...pricing.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': FirebaseAuth.instance.currentUser?.uid,
    }, SetOptions(merge: true));
  }
}
