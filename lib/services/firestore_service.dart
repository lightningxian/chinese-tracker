import 'dart:async';
import 'dart:math' as math;
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/paging/date_range.dart';
import '../core/paging/paged_controller.dart';
import '../core/constants/app_constants.dart';
import '../core/constants/exercise_authoring_platform.dart';
import '../core/errors/class_term_errors.dart';
import '../core/session/active_firebase.dart';
import '../core/utils/exercise_utils.dart';
import '../core/utils/grade_utils.dart';
import '../core/utils/level_utils.dart';
import '../core/errors/conclude_errors.dart';
import '../core/errors/session_errors.dart';
import '../models/app_user.dart';
import '../models/attendance_record.dart';
import '../models/class_session.dart';
import '../models/student_class_term.dart';
import '../models/exercise.dart';
import '../models/exercise_category.dart';
import '../models/exercise_skill_category.dart';
import '../models/exercise_type.dart';
import '../models/exercise_assignment.dart';
import '../models/exercise_level.dart';
import '../models/exercise_mistakes.dart';
import '../models/exercise_result.dart';
import '../models/grade.dart';
import '../models/question_bank_item.dart';
import '../models/student_assigned_exercise.dart';
import '../models/app_notification.dart';
import '../models/audit_log.dart';
import '../models/evaluation.dart';
import '../models/invoice.dart';
import '../models/material_item.dart';
import '../models/org_settings.dart';
import '../models/pricing_settings.dart';
import '../models/lesson.dart';
import '../models/quiz.dart';
import '../models/quiz_result.dart';
import '../models/student_progress.dart';
import 'teaching_day_service.dart';
import '../core/utils/load_errors.dart';

part 'firestore/classes_data.dart';
part 'firestore/learning_data.dart';
part 'firestore/misc_data.dart';
part 'firestore/payments_data.dart';
part 'firestore/question_bank_data.dart';
part 'firestore/users_data.dart';

class FirestoreService {
  FirestoreService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    bool? preview,
  })  : _db = firestore ?? ActiveFirebase.firestore,
        // A test that brings its own database has no Firebase app to take
        // these from.
        _givenAuth = auth ?? (firestore == null ? ActiveFirebase.auth : null),
        _givenFunctions =
            functions ?? (firestore == null ? ActiveFirebase.functions : null),
        _preview = preview ?? ActiveFirebase.isPreview;

  /// Taken once, all three together (owner 2026-12-22): a save that finishes
  /// after a preview closed still runs as the preview account, never as the
  /// admin.
  final FirebaseFirestore _db;
  final FirebaseAuth? _givenAuth;
  final FirebaseFunctions? _givenFunctions;

  FirebaseAuth get _auth => _givenAuth ?? ActiveFirebase.auth;
  FirebaseFunctions get _functions => _givenFunctions ?? ActiveFirebase.functions;

  /// This service belongs to an admin's preview.
  final bool _preview;

  static int _compareExercisesByTitle(Exercise a, Exercise b) {
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  /// Review 2026-12-09: the dashboards read the last [dashboardDays] days
  /// instead of every record ever made (the lists only grow). A result is
  /// always newer than its assignment, so the "overdue" check stays right.
  static const dashboardDays = 120;

  static DateTime _dashboardCutoff() =>
      DateTime.now().subtract(const Duration(days: dashboardDays));

  static String sessionDateKey([DateTime? date]) =>
      DateFormat('yyyy-MM-dd').format(date ?? DateTime.now());

  static int minutesOfDay(TimeOfDay time) => time.hour * 60 + time.minute;

  static String formatTimeRangeMinutes(int startMinutes, int endMinutes) {
    String fmt(int minutes) {
      final h = (minutes ~/ 60).toString().padLeft(2, '0');
      final m = (minutes % 60).toString().padLeft(2, '0');
      return '$h:$m';
    }

    return '${fmt(startMinutes)}–${fmt(endMinutes)}';
  }

  // ---------------------------------------------------------------------------
  // Org settings (Tier 3 · Phase 1)
  // ---------------------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> get _orgSettingsRef => _db
      .collection(AppConstants.settingsCollection)
      .doc(AppConstants.orgSettingsDoc);

  /// Centre-wide settings. Emits defaults until the doc exists.
  DocumentReference<Map<String, dynamic>> get _pricingRef => _db
      .collection(AppConstants.settingsCollection)
      .doc(AppConstants.pricingSettingsDoc);
}

/// Build 9A session 2: what the Users search box sends to the query. Twin
/// of `normalizeQuery` in functions/user_search.js.
abstract final class UserSearch {
  static const maxPrefix = 20;

  static String normalize(String text) {
    final t = text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final chars = t.runes.toList();
    return chars.length <= maxPrefix
        ? t
        : String.fromCharCodes(chars.take(maxPrefix));
  }
}
