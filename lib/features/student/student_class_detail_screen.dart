import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/contact_centre_button.dart';
import '../../core/widgets/leave_class_dialog.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/l10n.dart';
import '../../models/app_user.dart';
import '../../models/attendance_record.dart';
import '../../models/class_session.dart';
import '../../core/errors/session_errors.dart';
import '../../services/firestore_service.dart';
import '../../services/timetable_service.dart';
import '../../core/utils/load_errors.dart';

class StudentClassDetailScreen extends StatelessWidget {
  const StudentClassDetailScreen({
    super.key,
    required this.sessionId,
    required this.student,
  });

  final String sessionId;
  final AppUser student;

  /// "Question about my class on Tue 23 Dec, 16:00 (HSK 1)". Not the class
  /// title: a private class may carry a student's name, and this text goes
  /// into a web address.
  static String contactMessage(AppLocalizations l, ClassSession session) {
    final date = DateTime.tryParse(session.sessionDate);
    final day = date == null
        ? session.sessionDate
        : DateFormat('EEE d MMM', l.localeName).format(date);
    final level = session.level.trim();
    return l.contactClassMessage(
      '$day, ${clockOf(session.startMinutes)}'
      '${level.isEmpty ? '' : ' ($level)'}',
    );
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final l = context.l10n;
    final leave = await showLeaveClassDialog(context);

    if (leave != true || !context.mounted) return;

    try {
      // Build 6: cancelling goes through cancelBooking (the seat and the
      // voucher session come back).
      await TimetableService().cancel(sessionId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.studentJoinLeftClass)),
        );
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_errorMessage(l, e))),
        );
      }
    }
  }

  static String _errorMessage(AppLocalizations l, Object e) {
    if (e is BookingException && e.reason == 'preview') {
      return l.previewNotAllowed;
    }
    if (e is SessionFullException) {
      return friendlyError(e);
    }
    if (e is FirebaseException) {
      return e.message ?? l.studentClassLeaveFailed(e.code);
    }
    return friendlyError(e);
  }

  @override
  Widget build(BuildContext context) {
    final firestore = context.read<FirestoreService>();
    final l = context.l10n;

    return FutureBuilder(
      future: firestore.getClassSession(sessionId),
      builder: (context, sessionSnap) {
        if (sessionSnap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final session = sessionSnap.data;
        if (session == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(l.studentClassNotFound)),
          );
        }

        final date = DateTime.tryParse(session.sessionDate);
        final dateLabel = date != null
            ? DateFormat('EEE, d MMM yyyy', l.localeName).format(date)
            : session.sessionDate;

        return Scaffold(
          appBar: AppBar(title: Text(session.sessionTitle)),
          body: FutureBuilder<AppUser?>(
            future: firestore.getUser(session.teacherId),
            builder: (context, teacherSnap) {
              final teacherName =
                  teacherSnap.data?.name ?? l.studentClassYourTeacher;

              return StreamBuilder<List<AttendanceRecord>>(
                stream: firestore.watchSessionAttendance(sessionId),
                builder: (context, rosterSnap) {
                  final roster =
                      (rosterSnap.data ?? []).where((r) => r.inClass).toList();
                  roster.sort((a, b) {
                    final nameA = a.studentName ?? a.studentId;
                    final nameB = b.studentName ?? b.studentId;
                    return nameA.toLowerCase().compareTo(nameB.toLowerCase());
                  });

                  final iAmJoined =
                      roster.any((r) => r.studentId == student.uid);
                  final isFull =
                      firestore.isSessionFull(session, roster.length);
                  final spotsLeft = (session.capacity - roster.length)
                      .clamp(0, session.capacity);

                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dateLabel,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l.studentClassTimeAndTeacher(
                                session.timeRangeLabel,
                                teacherName,
                              ),
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (session.isConcluded)
                                  StatusPills.concluded()
                                else if (session.isOpen)
                                  StatusPills.open()
                                else
                                  StatusPills.closed(),
                                if (isFull && !session.isConcluded)
                                  StatusPills.full(),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${l.studentClassStudentsJoined(roster.length, session.capacity)}'
                              ' · ${isFull ? l.commonFull : l.commonSpotsLeft(spotsLeft)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color:
                                    isFull ? AppColors.error : AppColors.teal,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      ContactCentreButton(
                        label: l.contactAskClass,
                        message: contactMessage(l, session),
                      ),
                      if (iAmJoined) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _confirmLeave(context),
                          icon: const Icon(Icons.cancel_outlined),
                          label: Text(l.studentClassLeaveClass),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: BorderSide(color: AppColors.error),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      SectionHeader(
                        title: l.studentClassWhoJoined(roster.length),
                      ),
                      if (rosterSnap.hasError)
                        AppCard(
                          child: Text(
                            rosterSnap.error.toString(),
                            style: TextStyle(color: AppColors.error),
                          ),
                        )
                      else if (roster.isEmpty)
                        AppCard(
                          child: Text(
                            l.studentClassNoneJoined,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      else
                        ...roster.map((record) {
                          final isMe = record.studentId == student.uid;
                          // Classmates see the peer label (PLAN.md §3): the
                          // Chinese name (owner 2026-12-01: now stored on the
                          // record); an old record without it shows the
                          // first Latin word.
                          final stored = record.studentName ?? '';
                          final chinese = record.studentNameChinese ?? '';
                          final name = stored.isEmpty && chinese.isEmpty
                              ? l.commonStudent
                              : isMe
                                  ? AppUser.staffLabelOf(chinese, stored)
                                  : AppUser.peerLabelOf(chinese, stored);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: isMe
                                        ? AppColors.navy.withValues(alpha: 0.12)
                                        : AppColors.teal
                                            .withValues(alpha: 0.12),
                                    child: Text(
                                      name.isNotEmpty
                                          ? name[0].toUpperCase()
                                          : '?',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: isMe
                                            ? AppColors.navy
                                            : AppColors.teal,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isMe ? l.studentClassYou(name) : name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          record.joinedByStudent
                                              ? l.studentClassJoinedFromApp
                                              : l.studentClassAddedByTeacher,
                                          style: TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isMe)
                                    Icon(
                                      Icons.check_circle,
                                      color: AppColors.success,
                                      size: 20,
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}
