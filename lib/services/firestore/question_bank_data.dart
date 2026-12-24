part of '../firestore_service.dart';

/// Review 2026-12-09: [FirestoreService] split by topic. The question bank: questions, worksheets, recordings and answer keys.
/// Same library as the service, so call sites are unchanged.
extension FirestoreServiceQuestionBankData on FirestoreService {

  /// Changes a worksheet as a whole: every question of the sheet gets the
  /// fields that are passed (printed title, level, skill, type, or the word
  /// bank shared by matching / fill-in-the-blank questions).
  Future<void> updateQuestionBankSheet(
    Iterable<String> questionIds, {
    String? title,
    String? level,
    ExerciseSkillCategory? skillCategory,
    ExerciseType? type,
    ExerciseCategory? category,
    List<String>? wordBank,
  }) async {
    final data = <String, dynamic>{
      if (title != null) 'sheetTitle': title.trim(),
      if (level != null) 'level': level,
      if (skillCategory != null) 'skillCategory': skillCategory.value,
      if (type != null) 'type': type.value,
      if (category != null) 'category': category.value,
      if (wordBank != null) 'question.options': wordBank,
    };
    if (data.isEmpty) return;
    data['updatedAt'] = FieldValue.serverTimestamp();
    final ids = questionIds.toList();
    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(chunkSize)) {
        batch.update(
          _db.collection(AppConstants.questionBankCollection).doc(id),
          data,
        );
      }
      await batch.commit();
    }
  }

  /// New order of a worksheet's questions: `sheetIndex` = position in [ids].
  /// Stores the listening recording of a worksheet on every question in
  /// [ids]; null removes it.
  Future<void> setQuestionBankSectionAudio(
    Iterable<String> ids,
    String? url,
  ) async {
    final batch = _db.batch();
    for (final id in ids) {
      batch.update(
        _db.collection(AppConstants.questionBankCollection).doc(id),
        {
          'sectionAudioUrl':
              url == null || url.isEmpty ? FieldValue.delete() : url,
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
    }
    await batch.commit();
  }

  /// Answer keys typed by the admin: question id → index of the right
  /// choice (choice-style questions only).
  Future<void> updateQuestionBankAnswers(Map<String, int> correctById) async {
    if (correctById.isEmpty) return;
    final batch = _db.batch();
    for (final entry in correctById.entries) {
      batch.update(
        _db.collection(AppConstants.questionBankCollection).doc(entry.key),
        {
          'question.correctIndex': entry.value,
          'keyMissing': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
    }
    await batch.commit();
  }

  /// Written answers from the answer key (Build 1B): question id → the
  /// fields to set, `question.segments` (word order in the right order),
  /// `question.altOrders` (other right sentences) or `question.options`
  /// (accepted characters).
  Future<void> updateQuestionBankWrittenKeys(
      Map<String, Map<String, Object>> fieldsById) async {
    if (fieldsById.isEmpty) return;
    final batch = _db.batch();
    for (final entry in fieldsById.entries) {
      batch.update(
        _db.collection(AppConstants.questionBankCollection).doc(entry.key),
        {
          ...entry.value,
          'keyMissing': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
    }
    await batch.commit();
  }

  /// Why each answer is right (owner 2026-12-22, the Explanations page):
  /// question id → text, empty removes it. Nothing else on the question
  /// changes, so a missing answer stays flagged.
  Future<void> setQuestionBankExplanations(Map<String, String> byId) async {
    final entries = byId.entries.toList();
    for (var i = 0; i < entries.length; i += 400) {
      final batch = _db.batch();
      for (final e in entries.skip(i).take(400)) {
        batch.update(
          _db.collection(AppConstants.questionBankCollection).doc(e.key),
          {
            'question.explanation':
                e.value.trim().isEmpty ? FieldValue.delete() : e.value.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    }
  }

  /// The transcript of a worksheet's recording (Build 1B), on every
  /// question of the sheet; null removes it. Students never read the bank;
  /// they get it from `getTestReview` after the session.
  Future<void> setQuestionBankTranscript(
      Iterable<String> ids, String? transcript) async {
    final list = ids.toList();
    for (var i = 0; i < list.length; i += 400) {
      final batch = _db.batch();
      for (final id in list.skip(i).take(400)) {
        batch.update(
          _db.collection(AppConstants.questionBankCollection).doc(id),
          {
            'transcript': transcript == null || transcript.trim().isEmpty
                ? FieldValue.delete()
                : transcript.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    }
  }

  /// The answer-sheet PDF of a worksheet (owner 2026-11-26), on every
  /// question of it; null removes it. Admin only (rules: bank writes).
  Future<void> setQuestionBankAnswerSheet(
      Iterable<String> ids, AnswerSheetFile? file) async {
    final list = ids.toList();
    for (var i = 0; i < list.length; i += 400) {
      final batch = _db.batch();
      for (final id in list.skip(i).take(400)) {
        batch.update(
          _db.collection(AppConstants.questionBankCollection).doc(id),
          {
            'answerSheet': file == null ? FieldValue.delete() : file.toMap(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    }
  }

  /// Standard Course (owner 2026-11-25): the lesson text of a worksheet,
  /// kept on every question of it; empty removes it.
  Future<void> setQuestionBankContext(Iterable<String> ids, String text) async {
    final list = ids.toList();
    for (var i = 0; i < list.length; i += 400) {
      final batch = _db.batch();
      for (final id in list.skip(i).take(400)) {
        batch.update(
          _db.collection(AppConstants.questionBankCollection).doc(id),
          {
            'context':
                text.trim().isEmpty ? FieldValue.delete() : text.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
    }
  }

  Future<void> reorderQuestionBankSheet(List<String> ids) async {
    final batch = _db.batch();
    for (final (i, id) in ids.indexed) {
      batch.update(
        _db.collection(AppConstants.questionBankCollection).doc(id),
        {'sheetIndex': i, 'updatedAt': FieldValue.serverTimestamp()},
      );
    }
    await batch.commit();
  }

  // ---------------------------------------------------------------------------
  // Question bank (Tier 2 · Phase 2)
  // ---------------------------------------------------------------------------

  /// Bank questions owned by [ownerId] (a content-owner teacher/admin id),
  /// newest first. Uses the composite index on (ownerId, createdAt DESC).
  /// The centre's question bank. One shared pool: admins fill it (under
  /// `CONTENT_OWNER_ID`, or their own uid), every teacher reads the same
  /// sheets to build packages (2026-11-13), so [ownerId] no longer filters
  /// the query; it is kept so callers need no change and an empty id still
  /// means "no bank".
  Stream<List<QuestionBankItem>> watchQuestionBank(String ownerId) {
    if (ownerId.isEmpty) return Stream.value(const []);
    return _db
        .collection(AppConstants.questionBankCollection)
        .orderBy('createdAt', descending: true)
        .snapshots().noticeErrors()
        .map((snap) => snap.docs.map(QuestionBankItem.fromFirestore).toList());
  }

  Future<String> createQuestionBankItem(QuestionBankItem item) async {
    final uid = _auth.currentUser?.uid;
    final data = item.toMap()
      ..['createdBy'] = uid
      ..['createdAt'] = FieldValue.serverTimestamp();
    final doc =
        await _db.collection(AppConstants.questionBankCollection).add(data);
    return doc.id;
  }

  Future<void> updateQuestionBankItem(QuestionBankItem item) async {
    await _db
        .collection(AppConstants.questionBankCollection)
        .doc(item.id)
        .update({
      ...item.toMap(),
      // Saved in the editor: its answer is the one the admin kept, unless
      // they said it is not right yet.
      if (!item.keyMissing) 'keyMissing': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Delete a whole worksheet (or any set of bank questions) in batches.
  /// Screens go through `deleteFromBank`, which first checks that no
  /// exercise or test code uses them.
  Future<void> deleteQuestionBankItems(Iterable<String> ids) async {
    final list = ids.where((id) => id.isNotEmpty).toSet().toList();
    const chunkSize = 400;
    for (var i = 0; i < list.length; i += chunkSize) {
      final batch = _db.batch();
      for (final id in list.skip(i).take(chunkSize)) {
        batch.delete(
            _db.collection(AppConstants.questionBankCollection).doc(id));
      }
      await batch.commit();
    }
  }

  /// Batch-insert bank questions (max 500 per Firestore batch).
  Future<void> addQuestionBankItems(List<QuestionBankItem> items) async {
    if (items.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    const chunkSize = 400;
    for (var i = 0; i < items.length; i += chunkSize) {
      final batch = _db.batch();
      final slice = items.skip(i).take(chunkSize);
      for (final item in slice) {
        final ref = _db.collection(AppConstants.questionBankCollection).doc();
        batch.set(ref, {
          ...item.toMap(),
          'createdBy': uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  /// Writes one worksheet and deletes the questions it takes the place of
  /// ([replaceIds]) in one batch, so the bank never holds both or neither
  /// (Exercise Book reader, owner 2026-12-24).
  Future<void> saveQuestionBankSheet(
    List<QuestionBankItem> items, {
    List<String> replaceIds = const [],
  }) async {
    assert(items.length + replaceIds.length <= 450);
    if (items.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    final bank = _db.collection(AppConstants.questionBankCollection);
    final batch = _db.batch();
    for (final item in items) {
      batch.set(bank.doc(), {
        ...item.toMap(),
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    for (final id in replaceIds) {
      batch.delete(bank.doc(id));
    }
    await batch.commit();
  }

  /// Bump usage stats when questions are pulled into an exercise or quiz.
  Future<void> incrementQuestionBankUsage(Iterable<String> questionIds) async {
    final ids = questionIds.where((id) => id.isNotEmpty).toSet().toList();
    if (ids.isEmpty) return;
    const chunkSize = 400;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(chunkSize)) {
        final ref = _db.collection(AppConstants.questionBankCollection).doc(id);
        batch.update(ref, {
          'usageCount': FieldValue.increment(1),
          'lastUsedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }
}
