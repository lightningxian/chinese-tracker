// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonOk => 'OK';

  @override
  String get commonEmail => 'Email';

  @override
  String get commonPassword => 'Password';

  @override
  String get commonSignIn => 'Sign in';

  @override
  String get commonSignOut => 'Sign out';

  @override
  String get commonCreateNewAccount => 'Create new account';

  @override
  String get commonRememberDevice => 'Remember on this device';

  @override
  String get commonClassSession => 'Class session';

  @override
  String get commonViewClassCalendar => 'View class calendar';

  @override
  String get commonViewGrades => 'View grades & transcript';

  @override
  String get commonLearningMaterials => 'Learning materials';

  @override
  String get commonYourLevel => 'Your level';

  @override
  String get commonCodeHint => '6-character code';

  @override
  String get commonHskLevel => 'HSK level';

  @override
  String get commonLessonsPerTerm => 'Lessons per term';

  @override
  String commonLessonsPerTermOption(int count) {
    return '$count lessons per term';
  }

  @override
  String get commonCompleted => 'Completed';

  @override
  String get commonFull => 'Full';

  @override
  String commonSpotsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count spots left',
      one: '1 spot left',
    );
    return '$_temp0';
  }

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonStudent => 'Student';

  @override
  String get commonParent => 'Parent';

  @override
  String get pushRowLabel => 'Push notifications';

  @override
  String get pushRowHint =>
      'Reminders on this device when something is due or graded.';

  @override
  String get pushRowBlocked =>
      'Notifications are blocked in the browser or phone settings.';

  @override
  String get pushEnableFailed => 'Could not turn on notifications. Try again.';

  @override
  String get languageRowLabel => 'Bahasa / Language';

  @override
  String get languageToggleIndonesian => 'Bahasa Indonesia';

  @override
  String get languageToggleEnglish => 'English';

  @override
  String get themeRowLabel => 'Appearance';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get themeSystemHint =>
      'System: follows your phone or computer setting.';

  @override
  String get textSizeRowLabel => 'Text size';

  @override
  String get textSizeNormal => 'Normal';

  @override
  String get textSizeBig => 'Big';

  @override
  String get textSizeBigger => 'Bigger';

  @override
  String get appearanceMenuTooltip => 'Appearance: dark mode and text size';

  @override
  String get authBrandHeadline => 'Learn Chinese,\nthe easy way.';

  @override
  String get teacherLinkCodeLabel => 'Teacher link code';

  @override
  String get teacherLinkCodeHelper =>
      'Ask your teacher for the current code (refreshes every 15 min)';

  @override
  String get teacherLinkCodeRequired => 'Enter your teacher link code';

  @override
  String get loginSubtitle => 'Tap an account to sign in';

  @override
  String get loginSubtitleForm => 'Sign in with your email';

  @override
  String get loginFailed => 'Sign in failed';

  @override
  String loginProfileLoadFailed(String code) {
    return 'Signed in, but your profile could not be loaded ($code). Check your connection and try again.';
  }

  @override
  String get loginRemoveAccountTitle => 'Remove account?';

  @override
  String loginRemoveAccountBody(String name) {
    return 'Remove $name from this device? You can sign in again later.';
  }

  @override
  String get loginRemove => 'Remove';

  @override
  String get loginResetTitle => 'Reset your password';

  @override
  String get loginResetBody =>
      'Enter your account email. We\'ll send a link to set a new password.';

  @override
  String get loginSendResetLink => 'Send reset link';

  @override
  String loginResetSent(String email) {
    return 'If $email has an account, a reset link is on its way. Check your inbox and spam folder.';
  }

  @override
  String get loginResetInvalidEmail =>
      'That email address doesn\'t look right. Check it and try again.';

  @override
  String get loginResetTooManyRequests =>
      'Too many attempts. Wait a few minutes and try again.';

  @override
  String get loginResetFailed => 'Couldn\'t send the reset link. Try again.';

  @override
  String get loginWithAnotherEmail => 'Sign in with another email';

  @override
  String get loginAnotherAccount => 'Another account';

  @override
  String get loginForgotPassword => 'Forgot password?';

  @override
  String get loginBackToAccountList => 'Back to account list';

  @override
  String get loginBackToTestLogin => 'Back to test login';

  @override
  String get registerTitle => 'Create account';

  @override
  String get registerSubtitle => 'Join Easy Study as a student or parent';

  @override
  String get registerErrorEmailInUse =>
      'This email is already registered. Try Sign in instead.';

  @override
  String get registerErrorWeakPassword =>
      'Password is too weak. Use at least 6 characters.';

  @override
  String get registerErrorInvalidEmail => 'Invalid email address.';

  @override
  String get registerErrorOperationNotAllowed =>
      'Email/password sign-in is disabled in Firebase.';

  @override
  String registerErrorGeneric(String code) {
    return 'Registration failed ($code)';
  }

  @override
  String get registerErrorPermissionDenied =>
      'Firestore blocked this action. Publish firestore.rules from the project.';

  @override
  String registerErrorFirebase(String code) {
    return 'Firebase error ($code)';
  }

  @override
  String get registerEmailInvalid => 'Enter a valid email';

  @override
  String get registerPasswordTooShort => 'Minimum 6 characters';

  @override
  String get registerChildCodeLabel => 'Child access code';

  @override
  String get registerChildCodeHelper =>
      'Find this in your child\'s Profile under \'Parent access\'.';

  @override
  String get registerChildCodeRequired => 'Enter your child access code';

  @override
  String get registerSubmitParent => 'Register as parent';

  @override
  String get identityNameIndonesian => 'Indonesian name';

  @override
  String get identityNameIndonesianRequired => 'Indonesian name is required';

  @override
  String get identityNameChinese => 'Chinese name';

  @override
  String get identityNameChineseOptional => 'Chinese name (optional)';

  @override
  String get identityNameChineseRequired => 'Chinese name is required';

  @override
  String get identityWhatsapp => 'WhatsApp number';

  @override
  String get identityWhatsappOptional => 'WhatsApp number (optional)';

  @override
  String get identityWhatsappRequired => 'WhatsApp number is required';

  @override
  String get identityParentSection => 'Parent / guardian';

  @override
  String get identityParentSectionHint =>
      'Optional. Leave empty if you handle your own account.';

  @override
  String get identityParentName => 'Parent name';

  @override
  String get identityParentNameOptional => 'Parent name (optional)';

  @override
  String get identityParentNameRequired => 'Parent name is required';

  @override
  String get identityParentPhone => 'Parent WhatsApp';

  @override
  String get identityParentPhoneOptional => 'Parent WhatsApp (optional)';

  @override
  String get identityParentPhoneRequired => 'Parent WhatsApp is required';

  @override
  String get completeProfileTitle => 'Complete your profile';

  @override
  String get completeProfileMissing =>
      'We found your login, but your profile data is missing.';

  @override
  String get completeProfileFailed => 'Could not complete profile';

  @override
  String get completeProfileSave => 'Save profile';

  @override
  String get studentNavHome => 'Home';

  @override
  String get studentNavMyClasses => 'Classes';

  @override
  String get studentNavLessons => 'Exercises';

  @override
  String get studentNavProgress => 'Progress';

  @override
  String get navPayments => 'Payments';

  @override
  String get navProfile => 'Profile';

  @override
  String studentHomeGreeting(String name) {
    return 'Hello, $name';
  }

  @override
  String get studentHomeContinueLearning => 'Continue learning';

  @override
  String get studentHomeNoPracticeSubtitle =>
      'Your teacher will give you homework here. Start with the Quiz.';

  @override
  String studentHomeLevelPractice(String level) {
    return '$level practice';
  }

  @override
  String get studentHomeNextLesson => 'Next lesson';

  @override
  String studentHomeLessonMeta(String term, int order) {
    return '$term · Lesson $order';
  }

  @override
  String get studentHomeAllDoneSubtitle =>
      'Great work — you completed every available lesson.';

  @override
  String get studentHomeCompletedPractice => 'Completed practice';

  @override
  String get studentHomeSessionsLeft => 'Sessions left';

  @override
  String get studentHomeExercisesDone => 'Exercises done';

  @override
  String get studentHomeAvgScore => 'Avg. score';

  @override
  String studentHomeStreak(int days) {
    return '$days-day streak';
  }

  @override
  String studentHomeBest(int score) {
    return 'best $score%';
  }

  @override
  String studentHomeUntil(String date) {
    return 'until $date';
  }

  @override
  String get studentHomeNoVoucher => 'no voucher yet';

  @override
  String studentHomeSeeAll(int count) {
    return 'See all ($count)';
  }

  @override
  String studentHomeSeeScores(int count) {
    return '$count done · see your scores';
  }

  @override
  String get studentHomeQuickCalendar => 'Calendar';

  @override
  String get studentHomeQuickGrades => 'Grades';

  @override
  String get studentHomeQuickMaterials => 'Materials';

  @override
  String get studentHomeQuickHistory => 'History';

  @override
  String get studentJoinTitle => 'Join class session';

  @override
  String get studentJoinHint =>
      'Pick an open class below. You stay joined until the teacher concludes it.';

  @override
  String get studentJoinNoSessionsTitle => 'No open sessions';

  @override
  String get studentJoinNoSessionsSubtitle =>
      'No class sessions are open right now. Check back later.';

  @override
  String get studentJoinPermissionDenied =>
      'Could not join: permission denied.';

  @override
  String studentJoinFailed(String code) {
    return 'Could not join ($code)';
  }

  @override
  String get studentJoinClassFullTitle => 'Class is full';

  @override
  String studentJoinClassFullBody(int capacity, int joined) {
    String _temp0 = intl.Intl.pluralLogic(
      capacity,
      locale: localeName,
      other: '$capacity students',
      one: '1 student',
    );
    return 'This class has reached its capacity of $_temp0 ($joined/$capacity joined). Try another session or check back later.';
  }

  @override
  String get studentJoinJoined => 'You joined this session';

  @override
  String get studentJoinLeftClass => 'You left this class';

  @override
  String studentJoinCount(int joined, int capacity) {
    return '$joined / $capacity joined';
  }

  @override
  String get studentJoinView => 'View';

  @override
  String get studentJoinLeave => 'Leave';

  @override
  String get studentJoinNoSessionsLeft => 'No sessions';

  @override
  String get studentJoinJoin => 'Join';

  @override
  String get studentLessonsNoContentTitle => 'No content yet';

  @override
  String get studentLessonsNoDemoData =>
      'No demo data yet — run scripts/seed_test_accounts.sh then python3 scripts/seed_report_demo_data.py';

  @override
  String get studentLessonsSetLevel =>
      'The centre sets your HSK level. After that, the lessons of your level appear here.';

  @override
  String studentLessonsWillAppear(String level) {
    return 'Homework from your teacher and $level lessons will appear here.';
  }

  @override
  String studentLessonsExercisesHeader(String level, int count) {
    return '$level exercises ($count)';
  }

  @override
  String get studentLessonsNoExercisesTitle => 'No exercises yet';

  @override
  String get studentLessonsNoExercisesSetLevel =>
      'Homework from your teacher will appear here. The centre sets your HSK level.';

  @override
  String studentLessonsNoPublishedExercises(String level) {
    return 'Homework from your teacher will appear here.';
  }

  @override
  String studentLessonsLevelTermInfo(String level, int count) {
    return '$level · $count lessons per term';
  }

  @override
  String studentLessonsTermHeader(String term, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lessons',
      one: '1 lesson',
    );
    return 'Term $term ($_temp0)';
  }

  @override
  String studentLessonsQuizScore(String score) {
    return 'Quiz: $score%';
  }

  @override
  String get studentMyClassesEmptyTitle => 'No classes joined yet';

  @override
  String get studentMyClassesEmptySubtitle =>
      'Booked classes will appear here.';

  @override
  String get studentMyClassesTapToSee => 'Tap to see who joined';

  @override
  String get historyVouchersTitle => 'Your vouchers';

  @override
  String get historyNoVouchers =>
      'No voucher yet. After you pay for a package the admin adds it here.';

  @override
  String historyVoucherTitle(int sessions) {
    return '$sessions-session voucher';
  }

  @override
  String historyValid(String start, String end) {
    return 'Valid $start – $end';
  }

  @override
  String get historyStatusActive => 'Active';

  @override
  String get historyStatusUsedUp => 'Used up';

  @override
  String get historyStatusExpired => 'Expired';

  @override
  String historySessionsUsed(int used, int total) {
    return '$used of $total sessions used';
  }

  @override
  String historyRemaining(int count) {
    return '$count left';
  }

  @override
  String historyShowSessions(int count) {
    return 'Show classes ($count)';
  }

  @override
  String get historyHideSessions => 'Hide classes';

  @override
  String get historyNoSessionsYet =>
      'No class has been charged to this voucher yet.';

  @override
  String get historyAllClasses => 'All classes';

  @override
  String historyClassesCount(int count) {
    return '$count classes';
  }

  @override
  String get attendancePresent => 'Present';

  @override
  String get attendanceExcused => 'Excused';

  @override
  String get attendanceAbsent => 'Absent';

  @override
  String get attendanceJoined => 'Joined';

  @override
  String get studentPaymentsDisabledTitle => 'Payments are disabled';

  @override
  String get studentPaymentsDisabledSubtitle =>
      'Your centre is not collecting payments through the app right now. Contact your teacher about session packages.';

  @override
  String get studentPaymentsInvoices => 'Invoices';

  @override
  String get studentPaymentsNoInvoices =>
      'No invoices yet. Your teacher will bill you for session packages here.';

  @override
  String studentPaymentsSessionsRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions remaining',
      one: '1 session remaining',
    );
    return '$_temp0';
  }

  @override
  String get studentPaymentsQuotaHint =>
      'Sessions are added automatically when a payment is confirmed.';

  @override
  String studentPaymentsParentHandles(String name) {
    return 'Payments are handled by $name.';
  }

  @override
  String get studentPaymentsParentHandlesHint =>
      'Your parent sees the same invoices and can pay them. You can still pay one yourself below if needed.';

  @override
  String get studentProgressNoProgressTitle => 'No progress yet';

  @override
  String get studentProgressNoProgressSubtitle =>
      'Complete a lesson or quiz to see your history here.';

  @override
  String get studentProgressNoLessonsTitle => 'No lessons yet';

  @override
  String studentProgressNoLessonsSubtitle(String level) {
    return 'No lessons for $level yet.';
  }

  @override
  String get studentProgressYourHskLevel => 'your HSK level';

  @override
  String get studentProgressTermSize => 'Term size';

  @override
  String get studentProgressStartFirst =>
      'Start your first lesson to track progress';

  @override
  String get studentProgressTermPlan => 'Your term plan';

  @override
  String get studentProgressCurrentTerm => 'Current term';

  @override
  String get studentProgressLessons => 'Lessons';

  @override
  String get studentProgressExercises => 'Exercises';

  @override
  String get studentProgressAttempts => 'Attempts';

  @override
  String get studentProgressAvgScore => 'Avg. score';

  @override
  String get studentProgressBestScore => 'Best score';

  @override
  String get studentProgressNoExercisesTitle => 'No exercises finished yet';

  @override
  String get studentProgressNoExercisesSubtitle =>
      'Finish an exercise from Home or Lessons and your scores will appear here.';

  @override
  String resultCorrectOf(int correct, int total) {
    return '$correct/$total correct';
  }

  @override
  String get commonExerciseFallback => 'Exercise';

  @override
  String get studentProfileUpdated => 'Profile updated';

  @override
  String get studentProfilePersonalTitle => 'Personal information';

  @override
  String get studentProfilePersonalSubtitle =>
      'Indonesian and Chinese names, WhatsApp, and parent contacts.';

  @override
  String get studentProfileLearningTitle => 'Learning';

  @override
  String get studentProfileLearningSubtitle =>
      'Your HSK level controls which practice exercises you see.';

  @override
  String get studentProfileLevelSetByCentre =>
      'Your HSK level is set by the centre and decides which practice you see. Ask your teacher if it looks wrong.';

  @override
  String studentProfileCodeFailed(String error) {
    return 'Could not generate code: $error';
  }

  @override
  String get studentProfileParentAccessTitle => 'Parent access';

  @override
  String get studentProfileParentAccessBody =>
      'Share this code with a parent so they can register and follow your progress (read-only).';

  @override
  String get studentProfileCodeCopied => 'Code copied';

  @override
  String get studentProfileShowParentCode => 'Show parent access code';

  @override
  String studentClassLeaveFailed(String code) {
    return 'Could not leave class ($code)';
  }

  @override
  String get studentClassNotFound => 'Class not found';

  @override
  String get studentClassYourTeacher => 'Your teacher';

  @override
  String studentClassTimeAndTeacher(String time, String teacher) {
    return '$time · Teacher: $teacher';
  }

  @override
  String studentClassStudentsJoined(int joined, int capacity) {
    return '$joined/$capacity students joined';
  }

  @override
  String get studentClassLeaveClass => 'Leave class';

  @override
  String studentClassWhoJoined(int count) {
    return 'Who joined ($count)';
  }

  @override
  String get studentClassNoneJoined => 'No students have joined yet.';

  @override
  String studentClassYou(String name) {
    return '$name (you)';
  }

  @override
  String get studentClassJoinedFromApp => 'Joined from app';

  @override
  String get studentClassAddedByTeacher => 'Added by teacher';

  @override
  String get lessonDetailTitle => 'Lesson';

  @override
  String get lessonDetailNotFoundTitle => 'Lesson not found';

  @override
  String get lessonDetailNotFoundSubtitle =>
      'This lesson may have been removed.';

  @override
  String get lessonDetailVocabulary => 'Vocabulary & notes';

  @override
  String get lessonDetailStartQuiz => 'Start quiz';

  @override
  String get parentNavOverview => 'Overview';

  @override
  String get parentNavCalendar => 'Classes';

  @override
  String get parentNoChildrenTitle => 'No children linked';

  @override
  String get parentNoChildrenSubtitle =>
      'Ask your centre admin to link your account to your child, or register again with your child access code.';

  @override
  String get parentChildLabel => 'Child';

  @override
  String get parentOverviewSessionsRemaining => 'Sessions remaining';

  @override
  String get parentOverviewLessonsDone => 'Lessons done';

  @override
  String get parentOverviewAvgScore => 'Avg score';

  @override
  String get parentOverviewRecentGrades => 'Recent grades';

  @override
  String get parentOverviewNoGrades => 'No graded practice yet.';

  @override
  String get parentOverviewPractice => 'Practice';

  @override
  String get parentOverviewRecentClasses => 'Recent classes';

  @override
  String get parentOverviewClassHistory => 'Classes and vouchers';

  @override
  String get parentOverviewNoClasses => 'No classes attended yet.';

  @override
  String get parentPaymentsEmptyTitle => 'No invoices';

  @override
  String get parentPaymentsEmptySubtitle =>
      'Invoices for your child will appear here.';

  @override
  String get parentProfileRole => 'Parent';

  @override
  String get parentProfileLinkedChildren => 'Linked children';

  @override
  String get parentProfileNoChildren =>
      'No children linked yet. Ask your admin to link your account.';

  @override
  String get exercisePlayNotAvailableTitle => 'Exercise not available';

  @override
  String get exercisePlayNotAvailableSubtitle =>
      'This exercise has not been assigned to you. Ask your teacher.';

  @override
  String get exercisePlayLegacyTitle => 'Old exercise format';

  @override
  String get exercisePlayLegacySubtitle =>
      'This exercise was made before the question bank and can no longer be played. Ask your teacher for a new one.';

  @override
  String get exercisePlayLoadFailedTitle => 'Could not load the exercise';

  @override
  String get exercisePlayNotFoundTitle => 'Exercise not found';

  @override
  String get exercisePlayNotFoundSubtitle =>
      'This exercise may have been removed.';

  @override
  String get exercisePlayNoQuestionsTitle => 'No questions yet';

  @override
  String get exercisePlayNoQuestionsSubtitle =>
      'Your teacher has not added questions to this exercise.';

  @override
  String get exercisePlayChecking => 'Checking your answers…';

  @override
  String get exercisePlayCouldNotSubmitTitle => 'Could not submit';

  @override
  String get exercisePlayCouldNotSubmitMessage => 'Could not submit.';

  @override
  String get exercisePlayCheckConnection =>
      'Check your connection and try again.';

  @override
  String get exercisePlayTryAgain => 'Try again';

  @override
  String get exercisePlayDone => 'Done';

  @override
  String get exercisePlayTimeUpSubtitle =>
      'Time\'s up. The answers you gave were submitted.';

  @override
  String get exercisePlayReview => 'Review';

  @override
  String get exercisePlaySubmitNowTitle => 'Submit now?';

  @override
  String exercisePlayUnansweredWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions have no answer yet. They will count as wrong.',
      one: '1 question has no answer yet. It will count as wrong.',
    );
    return '$_temp0';
  }

  @override
  String get exercisePlayKeepAnswering => 'Keep answering';

  @override
  String get exercisePlaySubmit => 'Submit';

  @override
  String exercisePlaySentenceOf(int current, int total) {
    return 'Sentence $current of $total';
  }

  @override
  String exercisePlayBlankOf(int current, int total) {
    return 'Blank $current of $total';
  }

  @override
  String exercisePlayMatchOf(int current, int total) {
    return 'Match $current of $total';
  }

  @override
  String exercisePlayQuestionOf(int current, int total) {
    return 'Question $current of $total';
  }

  @override
  String exercisePlayAnsweredOf(int answered, int total) {
    return '$answered of $total answered';
  }

  @override
  String get exercisePlayComposePrompt =>
      'Arrange the words to form a correct sentence';

  @override
  String get exercisePlayComposeHint =>
      'Tap words below to build your sentence';

  @override
  String get exercisePlayComposeEmpty => 'Your sentence appears here…';

  @override
  String get exercisePlayWordBank => 'Word bank';

  @override
  String get exercisePlayPictureSentencePrompt =>
      'Write a sentence that uses this word:';

  @override
  String get exercisePlayClozeLabel => 'Choose the word for the blank';

  @override
  String get exercisePlayPromptLabel => 'Prompt';

  @override
  String get exercisePlayChooseResponse => 'Choose the best response';

  @override
  String get exercisePlayBack => 'Back';

  @override
  String get exercisePlaySubmitAnswers => 'Submit answers';

  @override
  String get exercisePlayNextSentence => 'Next sentence';

  @override
  String get exercisePlayNextMatch => 'Next match';

  @override
  String get exercisePlayNextQuestion => 'Next question';

  @override
  String get exercisePlaySubmitAllNow => 'Submit all answers now';

  @override
  String exercisePlayReviewPictureSentence(String keyword) {
    return 'Write a sentence with \"$keyword\"';
  }

  @override
  String get exercisePlayReviewCompose => 'Arrange the words into a sentence';

  @override
  String exercisePlayReviewQuestionNumber(int number) {
    return 'Question $number';
  }

  @override
  String exercisePlayReviewKeywordKey(String keyword) {
    return 'A sentence that uses \"$keyword\"';
  }

  @override
  String get exercisePlayNotAnswered => 'Not answered';

  @override
  String exercisePlayYourAnswer(String answer) {
    return 'Your answer: $answer';
  }

  @override
  String exercisePlayCorrectAnswer(String answer) {
    return 'Correct answer: $answer';
  }

  @override
  String get materialsTitle => 'Materials';

  @override
  String get materialsAdd => 'Add material';

  @override
  String get materialsEmptyTitle => 'No materials yet';

  @override
  String get materialsEmptyStudentSubtitle =>
      'Published materials from your teacher will appear here.';

  @override
  String get materialsEmptyStaffSubtitle =>
      'Tap \"Add material\" to upload a file or add a resource.';

  @override
  String get materialsOpenFailed => 'Could not open the file.';

  @override
  String get materialsEdit => 'Edit';

  @override
  String get materialsStatusPublished => 'Published';

  @override
  String get materialsStatusDraft => 'Draft';

  @override
  String get materialsEditTitle => 'Edit material';

  @override
  String get materialsFieldTitle => 'Title';

  @override
  String get materialsTitleRequired => 'Enter a title';

  @override
  String get materialsFieldLevel => 'Level (optional)';

  @override
  String get materialsFieldSkill => 'Skill (optional)';

  @override
  String get materialsFieldTags => 'Tags (comma-separated)';

  @override
  String get materialsReplaceFile => 'Replace file';

  @override
  String get materialsUploadFile => 'Upload file (optional)';

  @override
  String get materialsPublishedHint => 'Visible to students and parents.';

  @override
  String get materialsSaveChanges => 'Save changes';

  @override
  String get materialsDelete => 'Delete';

  @override
  String get materialsDeleteTitle => 'Delete material?';

  @override
  String materialsDeleteBody(String title) {
    return 'Delete \"$title\"? This cannot be undone.';
  }

  @override
  String scoreSummaryCorrectOf(int correct, int total) {
    return '$correct of $total correct';
  }

  @override
  String get scoreSummaryPassed => 'Great work!';

  @override
  String get scoreSummaryKeepPracticing =>
      'Some parts need more work. Read the answers below.';

  @override
  String get statusPillOpen => 'Open';

  @override
  String get statusPillClosed => 'Closed';

  @override
  String get statusPillConcluded => 'Concluded';

  @override
  String get tableToolsExportCsv => 'Export CSV';

  @override
  String tableToolsDownloadingRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Downloading $count rows as CSV…',
      one: 'Downloading 1 row as CSV…',
    );
    return '$_temp0';
  }

  @override
  String tableToolsCopiedRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copied $count rows as CSV to the clipboard.',
      one: 'Copied 1 row as CSV to the clipboard.',
    );
    return '$_temp0';
  }

  @override
  String tableToolsSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get tableToolsClear => 'Clear';

  @override
  String get adminDashTotalUsers => 'Total users';

  @override
  String adminDashUsersBreakdown(int students, int teachers) {
    return '$students students · $teachers teachers';
  }

  @override
  String get adminDashActiveMurid => 'Active students';

  @override
  String get adminDashIncomePerMonth => 'Income / mo';

  @override
  String adminDashNoPaymentsInMonth(String month) {
    return 'No payments in $month';
  }

  @override
  String adminDashPaymentsInMonth(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments in $month',
      one: '1 payment in $month',
    );
    return '$_temp0';
  }

  @override
  String get adminDashNeedsAttention => 'Needs attention';

  @override
  String get adminDashAllCaughtUpNoAlerts =>
      'All caught up — no voucher alerts right now.';

  @override
  String get adminDashFinancialSummary => 'Financial summary';

  @override
  String get adminDashRevenueThisMonth => 'Revenue this month';

  @override
  String get adminDashPendingPayments => 'Pending payments';

  @override
  String get adminDashVouchersWithoutPayment => 'Vouchers without payment';

  @override
  String get adminDashActiveVouchersNoInvoice =>
      'Active vouchers with no invoice';

  @override
  String get adminDashPendingToChase => 'Pending payments to chase';

  @override
  String get adminDashOverdue => 'overdue';

  @override
  String adminDashDue(String date) {
    return 'due $date';
  }

  @override
  String get adminDashNoPaymentsYet => 'No payments recorded yet.';

  @override
  String get adminDashRecentPayments => 'Recent payments';

  @override
  String get adminDashNewStudentsPerMonth => 'New students / month';

  @override
  String get adminDashQuickActions => 'Quick actions';

  @override
  String get adminDashNewExercise => 'New exercise';

  @override
  String get adminDashNewClass => 'New class';

  @override
  String adminDashVoucherDepleted(String name) {
    return '$name — voucher depleted';
  }

  @override
  String adminDashVoucherLowBalance(String name) {
    return '$name — low balance';
  }

  @override
  String get adminDashStatAllUsersTitle => 'All users';

  @override
  String get adminDashStatAllUsersDesc =>
      'Every account on the platform — admins, teachers and students.';

  @override
  String get adminDashStatActiveMuridDesc =>
      'Student accounts that are currently active.';

  @override
  String get adminDashStatExercisesTitle => 'Published exercises';

  @override
  String get adminDashStatExercisesDesc =>
      'Practice worksheets that are published and visible to students.';

  @override
  String get adminDashStatIncomeTitle => 'Monthly income';

  @override
  String get adminDashStatIncomeDesc =>
      'Payments received each month (invoices marked paid, by the date they were paid), for the last twelve months.';

  @override
  String get adminDashStatSignupsTitle => 'New student signups';

  @override
  String get adminDashStatSignupsDesc =>
      'Students who registered in each of the last six months.';

  @override
  String get adminDashStatVoucherAlertsTitle => 'Voucher alerts';

  @override
  String get adminDashStatVoucherAlertsDesc =>
      'Class packages with two or fewer sessions remaining, or fully depleted.';

  @override
  String get adminDashNoActiveMurid => 'No active students';

  @override
  String get adminDashActiveAccountsAppear =>
      'Active student accounts will appear here.';

  @override
  String adminDashMuridCount(int count) {
    return '$count students';
  }

  @override
  String adminDashGuruCount(int count) {
    return '$count teachers';
  }

  @override
  String adminDashAdminCount(int count) {
    return '$count admin';
  }

  @override
  String adminDashInactiveCount(int count) {
    return '$count inactive';
  }

  @override
  String get adminDashNoUsers => 'No users';

  @override
  String get adminDashUsersAppear =>
      'Users will appear here after registration.';

  @override
  String get adminDashInactive => 'Inactive';

  @override
  String get adminDashNoPublishedExercises => 'No published exercises';

  @override
  String get adminDashPublishFromTab =>
      'Publish exercises from the Exercises tab.';

  @override
  String adminDashQuestionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0';
  }

  @override
  String get adminDashPublished => 'Published';

  @override
  String get adminDashNoSignups => 'No student signups yet';

  @override
  String get adminDashSignupsAppear =>
      'New student registrations will appear here.';

  @override
  String get adminDashAllCaughtUp => 'All caught up';

  @override
  String get adminDashNoVoucherAlerts => 'No voucher alerts right now.';

  @override
  String get adminDashNoPaymentsTwelveMonths =>
      'No payments in the last twelve months';

  @override
  String get adminDashPaymentsShowHint =>
      'Payments show here once an invoice is marked paid in Payments.';

  @override
  String adminDashPaymentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String get adminReportsTitle => 'Reports';

  @override
  String adminReportsAsOf(String time) {
    return 'Numbers as of $time';
  }

  @override
  String adminReportsLoadFailed(String error) {
    return 'Could not load report data: $error';
  }

  @override
  String adminReportsSubtitle(String month) {
    return 'Live numbers for $month. Each PDF covers the last 6 months.';
  }

  @override
  String get adminReportsSectionClasses => 'Classes & teachers';

  @override
  String get adminReportsSectionMoney => 'Money';

  @override
  String get adminReportsSectionPlatform => 'Platform exports';

  @override
  String get adminReportsPdf => 'PDF';

  @override
  String get adminReportsAttendanceTitle => 'Attendance per student';

  @override
  String get adminReportsAttendanceDesc =>
      'Hadir / Izin / Alpa for every student, month by month.';

  @override
  String get adminReportsAlpa => 'Alpa';

  @override
  String get adminReportsRetentionTitle => 'New students & retention';

  @override
  String get adminReportsRetentionDesc =>
      'Sign-ups per month and how many are still active today.';

  @override
  String get adminReportsNewThisMonth => 'New this month';

  @override
  String get adminReportsRetention => 'Retention';

  @override
  String get adminReportsProgressTitle => 'Progress per HSK level';

  @override
  String get adminReportsProgressDesc =>
      'Exercises assigned and done, average best score, no activity.';

  @override
  String get adminReportsDone => 'Done';

  @override
  String get adminReportsNoActivity => 'No activity';

  @override
  String get adminReportsOverdueHomeworkTitle => 'Overdue homework';

  @override
  String get adminReportsOverdueHomeworkDesc =>
      'Past-due assignments without a submission, per teacher.';

  @override
  String get adminReportsOpen => 'Open';

  @override
  String get adminReportsTeachers => 'Teachers';

  @override
  String get adminReportsFillRateTitle => 'Class fill rate';

  @override
  String get adminReportsFillRateDesc =>
      'Seats taken against capacity, per month and per class.';

  @override
  String get adminReportsClasses => 'Classes';

  @override
  String get adminReportsEmpty => 'Empty';

  @override
  String get adminReportsTeacherRecapTitle => 'Teacher recap';

  @override
  String get adminReportsTeacherRecapDesc =>
      'Classes, teaching hours, students taught and attendance per teacher.';

  @override
  String get adminReportsClassesHeld => 'Classes held';

  @override
  String get adminReportsHours => 'Hours';

  @override
  String get adminReportsTermAlertsTitle => 'Term balance alerts';

  @override
  String get adminReportsTermAlertsDesc =>
      'Who to call: 2 or fewer sessions left, expiring within 7 days, expired.';

  @override
  String get adminReportsLowBalance => 'Low balance';

  @override
  String get adminReportsExpiring => 'Expiring';

  @override
  String get adminReportsRevenueTitle => 'Revenue per month';

  @override
  String get adminReportsRevenueDesc =>
      'Paid invoices by item, plus every unpaid invoice and how overdue it is.';

  @override
  String get adminReportsThisMonth => 'This month';

  @override
  String get adminReportsUnpaid => 'Unpaid';

  @override
  String get adminReportsUserRosterTitle => 'User roster';

  @override
  String get adminReportsUserRosterDesc =>
      'Every account with role, join date and status.';

  @override
  String get adminReportsUsers => 'Users';

  @override
  String get adminReportsGrowthTitle => 'Registration & growth';

  @override
  String get adminReportsGrowthDesc =>
      'New students per month and current HSK level bands.';

  @override
  String get adminReportsLastSixMonths => 'Last 6 months';

  @override
  String get adminReportsVouchersTitle => 'Vouchers & packages';

  @override
  String get adminReportsVouchersDesc =>
      'All session packages with codes and balance.';

  @override
  String get adminReportsPackages => 'Packages';

  @override
  String get adminReportsIssuedThisMonth => 'Issued this month';

  @override
  String get adminReportsWorksheetInventoryTitle => 'Worksheet inventory';

  @override
  String get adminReportsWorksheetInventoryDesc =>
      'Practice worksheets by HSK level and skill section.';

  @override
  String get adminReportsWorksheets => 'Worksheets';

  @override
  String get adminReportsDraft => 'Draft';

  @override
  String get adminPriceTitle => 'Price list';

  @override
  String get adminPriceSaved => 'Price list saved';

  @override
  String adminPriceSaveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String adminPriceRemoveTitle(String name) {
    return 'Remove \"$name\"?';
  }

  @override
  String get adminPriceRemoveBody =>
      'Invoices already created keep their price. New invoices can no longer pick this item.';

  @override
  String get adminPriceVoucherValidity => 'Voucher validity';

  @override
  String get adminPriceValidityDaysLabel => 'Days a paid voucher stays valid';

  @override
  String get adminPriceValidityHelper => 'Flyer: 2 months = 60 days';

  @override
  String get adminPriceSave => 'Save';

  @override
  String get adminPriceIntro =>
      'Everything a payment can be for. Create invoice picks a row from this list and the server charges exactly this price. Rows that give class sessions become vouchers when paid.';

  @override
  String get adminPriceItems => 'Items';

  @override
  String get adminPriceAddItem => 'Add item';

  @override
  String adminPriceGives(String what) {
    return 'Gives $what';
  }

  @override
  String get adminPriceEdit => 'Edit';

  @override
  String adminPriceValiditySummary(int days, String months) {
    return '$days days from the first class ($months months)';
  }

  @override
  String adminPriceLastSaved(String date) {
    return 'Last saved $date';
  }

  @override
  String get adminPriceNewItem => 'New item';

  @override
  String get adminPriceEditItem => 'Edit item';

  @override
  String get adminPriceName => 'Name';

  @override
  String get adminPriceNameHint => 'e.g. 8 class sessions';

  @override
  String get adminPriceNameRequired => 'Enter a name';

  @override
  String get adminPricePriceLabel => 'Price (Rp, whole number)';

  @override
  String get adminPricePriceInvalid => 'Enter a price above 0';

  @override
  String get adminPriceWhatItGives => 'What it gives';

  @override
  String get adminPriceSessionsLabel => 'Number of class sessions';

  @override
  String get adminPriceSessionsInvalid => 'Enter 1 or more';

  @override
  String get adminPriceKindSessions => 'Class sessions';

  @override
  String get adminPriceKindBook => 'Book / materials';

  @override
  String get adminPriceKindRegistration => 'Registration';

  @override
  String get adminPriceKindOther => 'Other';

  @override
  String get orgSettingsTitle => 'Settings';

  @override
  String get orgSettingsFeatures => 'Features';

  @override
  String get orgSettingsPaymentsHint =>
      'Show invoices and the pay/checkout UI for students and admins. Turn off to hide billing entirely.';

  @override
  String get orgSettingsEvalOpen => 'Evaluation forms open';

  @override
  String get orgSettingsEvalOpenHint =>
      'Allow teachers to create or edit semester evaluations. Close between terms to freeze the forms.';

  @override
  String get orgSettingsTeacherReschedule => 'Teachers can reschedule';

  @override
  String get orgSettingsTeacherRescheduleHint =>
      'Let teachers edit their own class sessions. Turn off so only admins can reschedule.';

  @override
  String get orgSettingsAccounts => 'Accounts';

  @override
  String get orgSettingsRequireEmailVerification =>
      'Require email verification';

  @override
  String get orgSettingsRequireEmailVerificationHint =>
      'Stored preference for future sign-up flows. Not enforced automatically yet.';

  @override
  String get orgSettingsAutoPasswords => 'Auto-generate staff passwords';

  @override
  String get orgSettingsAutoPasswordsHint =>
      'Stored preference for future staff creation. Not enforced automatically yet.';

  @override
  String get orgSettingsPrices => 'Prices';

  @override
  String get orgSettingsPriceListHint =>
      'What a payment can be for: sessions, book, registration. Invoices pick from this list.';

  @override
  String get orgSettingsAdministration => 'Administration';

  @override
  String get orgSettingsAuditLogsHint =>
      'Money and permission events, newest first.';

  @override
  String get orgSettingsMaterialsHint =>
      'Shared files for students and parents.';

  @override
  String orgSettingsLastUpdated(String date) {
    return 'Last updated $date';
  }

  @override
  String get auditLogTitle => 'Audit logs';

  @override
  String get auditLogEmptyTitle => 'No activity yet';

  @override
  String get auditLogEmptySubtitle =>
      'Money movements and permission changes will be recorded here automatically.';

  @override
  String get cohortNoStudentsTitle => 'No students yet';

  @override
  String get cohortNoStudentsSubtitle =>
      'Students appear here after they register in the app.';

  @override
  String get cohortNoMatch => 'No students match this search.';

  @override
  String get cohortLevel => 'Level';

  @override
  String get cohortThisTerm => 'This term';

  @override
  String get cohortHomework => 'Homework';

  @override
  String get cohortQuizAvg => 'Quiz avg';

  @override
  String get cohortSessionsLeft => 'Sessions left';

  @override
  String get cohortLastActive => 'Last active';

  @override
  String cohortStudentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students',
      one: '1 student',
    );
    return '$_temp0';
  }

  @override
  String cohortShownCount(int count) {
    return '$count shown';
  }

  @override
  String cohortNeedAttentionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count need attention',
      one: '1 needs attention',
    );
    return '$_temp0';
  }

  @override
  String get cohortSearchStudents => 'Search students';

  @override
  String get cohortAllLevels => 'All levels';

  @override
  String cohortQuizPercent(int score) {
    return 'Quiz $score%';
  }

  @override
  String get cohortCentreStatistics => 'Centre statistics';

  @override
  String get cohortHomeworkDone => 'Homework done';

  @override
  String get cohortOverdue => 'Overdue';

  @override
  String get cohortAvgQuiz => 'Avg quiz';

  @override
  String get cohortAvgPractice => 'Avg practice';

  @override
  String get cohortClassesThisWeek => 'Classes this week';

  @override
  String get cohortNeedAttention => 'Need attention';

  @override
  String get cohortStudents => 'Students';

  @override
  String get cohortRosterCsvDownloaded => 'Roster CSV downloaded';

  @override
  String get cohortRosterCsvCopied => 'Roster CSV copied to clipboard';

  @override
  String get cohortReportsSubtitle =>
      'Export centre summaries and worksheet inventory for your records.';

  @override
  String get cohortCentreSummary => 'Centre summary';

  @override
  String get cohortCentreSummaryDesc =>
      'Homework completion, quiz averages, sessions remaining, and students needing attention.';

  @override
  String cohortStudentsTracked(int count) {
    return 'Students tracked: $count';
  }

  @override
  String cohortWorksheetsPublished(int count) {
    return 'Worksheets published: $count';
  }

  @override
  String get cohortStudentRoster => 'Student roster';

  @override
  String get cohortStudentRosterDesc =>
      'Full student list with progress, homework, and session balance. Spreadsheet export.';

  @override
  String cohortStudentsPreview(int count) {
    return 'Students: $count';
  }

  @override
  String get cohortColumnsPreview => 'Columns: level, homework, quiz, sessions';

  @override
  String get cohortWorksheetInventoryDesc =>
      'All practice worksheets produced, grouped by HSK level and skill section (Reading, Listening, etc.).';

  @override
  String cohortTotalWorksheets(int count) {
    return 'Total worksheets: $count';
  }

  @override
  String get teacherActivityThisWeek => 'Activity this week';

  @override
  String get teacherActivityThisWeekSubtitle =>
      'Lesson completions and practice submissions';

  @override
  String get teacherActivityHomeworkOverview => 'Homework overview';

  @override
  String get teacherActivityQuickView => 'Quick view';

  @override
  String get teacherActivityNoHomeworkAssign =>
      'No homework assigned yet. Assign practice from the Exercises tab.';

  @override
  String teacherActivityToDo(int count) {
    return '$count to do';
  }

  @override
  String teacherActivityOverdueCount(int count) {
    return '$count overdue';
  }

  @override
  String teacherActivityDoneCount(int count) {
    return '$count done';
  }

  @override
  String teacherActivityAssignmentsCompleted(int done, int total) {
    return '$done/$total assignments completed';
  }

  @override
  String get teacherActivityNoHomework => 'No homework assigned yet.';

  @override
  String teacherActivityCompletedOf(int done, int total) {
    return '$done/$total completed';
  }

  @override
  String get teacherActivityPending => 'Pending';

  @override
  String get teacherActivityClose => 'Close';

  @override
  String get teacherActivityRecent => 'Recent activity';

  @override
  String get teacherActivityNoRecent => 'No recent activity for this filter.';

  @override
  String get teacherActivityFilterAll => 'All';

  @override
  String get teacherActivityJustNow => 'Just now';

  @override
  String teacherActivityMinutesAgo(int count) {
    return '${count}m ago';
  }

  @override
  String teacherActivityHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String teacherActivityDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String get adminShellNavDashboard => 'Dashboard';

  @override
  String get adminShellNavUsers => 'Users';

  @override
  String get adminShellNavExercises => 'Exercises';

  @override
  String get adminShellNavQuestionBank => 'Question bank';

  @override
  String get adminShellNavClasses => 'Classes';

  @override
  String get adminShellNavVouchers => 'Vouchers';

  @override
  String get adminShellNavReports => 'Reports';

  @override
  String get adminShellNavAccount => 'Account';

  @override
  String get adminShellScanWorksheet => 'Scan worksheet';

  @override
  String get adminShellNewClass => 'New class';

  @override
  String get adminProfileSubtitle => 'Platform administrator';

  @override
  String get adminProfileIntro =>
      'Manage users, vouchers, reports, and notifications from the admin tabs. Teaching workflows use the Teacher role.';

  @override
  String get adminProfileCentreSettings => 'Centre settings';

  @override
  String get adminProfileCentreSettingsHint =>
      'Payments, evaluations, materials, audit logs.';

  @override
  String get adminProfilePersonalSubtitle =>
      'Indonesian and Chinese names plus WhatsApp contact.';

  @override
  String get profileWidgetPhotoUpdated => 'Profile photo updated';

  @override
  String get profileWidgetEmailHelper => 'Contact support to change your email';

  @override
  String get profileWidgetParentHint =>
      'Used by staff to contact family when needed.';

  @override
  String get profileWidgetAccountTitle => 'Account';

  @override
  String get profileWidgetMemberSince => 'Member since';

  @override
  String get profileWidgetStatus => 'Status';

  @override
  String get profileWidgetInactive => 'Inactive';

  @override
  String get profileWidgetSaveChanges => 'Save changes';

  @override
  String get linkCardCopied => 'Link code copied';

  @override
  String get linkCardTitle => 'Student linking';

  @override
  String get linkCardBody =>
      'Share this code when a student registers. It refreshes every 15 minutes.';

  @override
  String get linkCardCopyTooltip => 'Copy code';

  @override
  String linkCardRefreshesIn(String time) {
    return 'Refreshes in $time';
  }

  @override
  String get termDatesTitle => 'Term dates';

  @override
  String get termStartDate => 'Start date';

  @override
  String get termDeadlineDate => 'Deadline date';

  @override
  String get termSave => 'Save';

  @override
  String get termDelete => 'Delete';

  @override
  String termMeetingsLeftTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Class meetings left this term',
      one: 'Class meeting left this term',
    );
    return '$_temp0';
  }

  @override
  String get termNoPaidSessions =>
      'No paid sessions left. Ask your teacher to add a new term.';

  @override
  String termUsedRemaining(int used, int remaining, int total) {
    return '$used used · $remaining remaining of $total';
  }

  @override
  String termValidUntil(String date) {
    return 'Valid until $date';
  }

  @override
  String get termNoActiveInRange => 'No active term in the current date range.';

  @override
  String termActivePackages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active packages',
      one: '1 active package',
    );
    return '$_temp0';
  }

  @override
  String get termChargedOnConclude =>
      'One session is charged when your teacher concludes each class.';

  @override
  String termSessionsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count class sessions left',
      one: '1 class session left',
    );
    return '$_temp0';
  }

  @override
  String get termNoActiveInRangeShort => 'No active term in date range';

  @override
  String get termDeductOnConclude =>
      'Sessions deduct when the teacher concludes a class.';

  @override
  String termRowLabel(int sessions, String start, String end) {
    return '$sessions-session · $start – $end';
  }

  @override
  String get termNoPaymentRecorded => 'No payment recorded';

  @override
  String termPaidLine(String amount, String method) {
    return 'Paid $amount ($method)';
  }

  @override
  String termPendingPayment(String amount) {
    return 'Pending payment · $amount';
  }

  @override
  String get termUpdated => 'Term updated';

  @override
  String get termDeleteTitle => 'Delete this term?';

  @override
  String termDeleteBody(int sessions, int remaining) {
    return 'Delete the $sessions-session term ($remaining left)? Past class charges linked to this term are kept in history. This cannot be undone.';
  }

  @override
  String get termDeleted => 'Term deleted';

  @override
  String get termNoPackages =>
      'No paid term packages yet. Add an 8 or 16 session term when the student pays.';

  @override
  String termPackageTitle(int sessions) {
    return '$sessions-session term';
  }

  @override
  String get termEdit => 'Edit term';

  @override
  String get termDeleteTooltip => 'Delete term';

  @override
  String termStartDeadline(String start, String deadline) {
    return 'Start: $start · Deadline: $deadline';
  }

  @override
  String get termOutsideDates => 'Outside term dates today';

  @override
  String termRemainingOf(int remaining, int total) {
    return '$remaining / $total left';
  }

  @override
  String termClassesAttended(int count) {
    return 'Classes attended ($count)';
  }

  @override
  String get termNoClassesCharged => 'No classes charged to this term yet.';

  @override
  String get termNoConcludedVisits => 'No concluded class visits yet.';

  @override
  String get termClassFallback => 'Class';

  @override
  String get termMinusOneSession => '−1 session';

  @override
  String termRemainingRangeError(int max) {
    return 'Enter sessions remaining between 0 and $max';
  }

  @override
  String termEditTitle(int sessions) {
    return 'Edit $sessions-session term';
  }

  @override
  String get termSessionsRemaining => 'Sessions remaining';

  @override
  String termOutOfPackage(int total) {
    return 'Out of $total in this package';
  }

  @override
  String get termAddTitle => 'Add paid term';

  @override
  String get termAddBody =>
      'Choose how many class sessions the student paid for. Sessions are deducted when you conclude each class.';

  @override
  String termSessionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$_temp0';
  }

  @override
  String termPaymentNoteRecorded(String amount) {
    return 'Pending payment of $amount recorded for the admin.';
  }

  @override
  String termPaymentNoteNoItem(int count) {
    return 'No price-list item for $count sessions: the admin must add the payment by hand.';
  }

  @override
  String termPaymentNoteFailed(String error) {
    return 'Could not record the payment ($error); the admin must add it in Payments.';
  }

  @override
  String termAdded(int sessions) {
    return 'Added $sessions-session term.';
  }

  @override
  String get termAddButton => 'Add term';

  @override
  String get termPaidTermsTitle => 'Paid class terms';

  @override
  String get termPackagesTitle => 'Term packages';

  @override
  String termOtherVisits(int count) {
    return 'Other concluded visits ($count)';
  }

  @override
  String get adminUsersRoleAdmin => 'Admin';

  @override
  String get adminUsersRoleTeacher => 'Teacher';

  @override
  String get adminUsersRoleStudent => 'Student';

  @override
  String get adminUsersRoleParent => 'Parent';

  @override
  String get adminUsersTabStudents => 'Students';

  @override
  String get adminUsersTabTeachers => 'Teachers';

  @override
  String get adminUsersTabParents => 'Parents';

  @override
  String get adminUsersTabAdmins => 'Admins';

  @override
  String get adminUsersAllRoles => 'All roles';

  @override
  String get adminUsersAllStatus => 'All status';

  @override
  String get adminUsersColName => 'Name';

  @override
  String get adminUsersColRole => 'Role';

  @override
  String get adminUsersColHsk => 'HSK';

  @override
  String get adminUsersColWhatsapp => 'WhatsApp';

  @override
  String get adminUsersColParentPhone => 'Parent phone';

  @override
  String get adminUsersColActions => 'Actions';

  @override
  String adminUsersActivated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts activated.',
      one: '1 account activated.',
    );
    return '$_temp0';
  }

  @override
  String adminUsersDeactivated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts deactivated.',
      one: '1 account deactivated.',
    );
    return '$_temp0';
  }

  @override
  String adminUsersHskDialogTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'HSK level for $count students',
      one: 'HSK level for 1 student',
    );
    return '$_temp0';
  }

  @override
  String get adminUsersApply => 'Apply';

  @override
  String get adminUsersLevelTold =>
      'Students whose level changes get a notice, and so does a linked parent. The count of passed test codes starts again.';

  @override
  String get adminUsersLevelReason => 'Reason (optional, only staff see it)';

  @override
  String adminUsersLevelFailed(int failed, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other:
          '$failed students could not be changed and are still ticked: $names. Try again.',
      one:
          'This student could not be changed and is still ticked: $names. Try again.',
    );
    return '$_temp0';
  }

  @override
  String adminUsersLevelSet(int count, String level) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students set to $level.',
      one: '1 student set to $level.',
    );
    return '$_temp0';
  }

  @override
  String get adminUsersActivate => 'Activate';

  @override
  String get adminUsersDeactivate => 'Deactivate';

  @override
  String get adminUsersSetHskLevel => 'Set HSK level';

  @override
  String adminUsersSetHskLevelCount(int count) {
    return 'Set HSK level ($count)';
  }

  @override
  String get adminUsersNoChildLinked => 'No child linked yet';

  @override
  String adminUsersChildrenMore(String names, int more) {
    return 'Children: $names +$more';
  }

  @override
  String adminUsersChildren(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Children: $names',
      one: 'Child: $names',
    );
    return '$_temp0';
  }

  @override
  String adminUsersParentOf(String name) {
    return 'Parent: $name';
  }

  @override
  String adminUsersDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String adminUsersDeleteBody(String email) {
    return '$email will no longer be able to sign in and the profile is removed. This cannot be undone. Exercise results, invoices and attendance stay as the centre\'s records.';
  }

  @override
  String get adminUsersDeleteAccount => 'Delete account';

  @override
  String adminUsersDeleted(String email) {
    return 'Deleted $email.';
  }

  @override
  String get adminUsersDeleteFailed => 'Could not delete the account.';

  @override
  String adminUsersLoadFailed(String error) {
    return 'Could not load users: $error';
  }

  @override
  String get adminUsersEmpty =>
      'No users found. Run scripts/seed_test_accounts.sh or check that your admin account has role: admin in Firestore.';

  @override
  String get adminUsersNoMatch => 'No users match your search.';

  @override
  String get adminUsersNewUser => 'New user';

  @override
  String get adminUsersSearchHint => 'Search users…';

  @override
  String get adminUsersSortBy => 'Sort by';

  @override
  String get adminUsersEditProfile => 'Edit profile';

  @override
  String get adminUsersEdit => 'Edit';

  @override
  String get adminUserFormTitle => 'Register new user';

  @override
  String get adminUserFormHeading => 'Create a student or teacher account';

  @override
  String get adminUserFormIntro =>
      'The new user signs in with this email and a one-time password (shown after you press Create), then chooses their own. You stay signed in as admin.';

  @override
  String get adminUserFormRoleParentShort => 'Parent';

  @override
  String get adminUserFormSelectChild =>
      'Select at least one child for this parent.';

  @override
  String adminUserFormCreated(String role, String name) {
    return '$role account created for $name';
  }

  @override
  String get adminUserFormErrorEmailInUse =>
      'This email is already registered.';

  @override
  String adminUserFormSubmit(String role) {
    return 'Create $role account';
  }

  @override
  String get adminUserFormChildHint =>
      'Choose which students this parent can follow (read-only).';

  @override
  String get adminUserFormNoStudents => 'No students to link yet.';

  @override
  String get adminUserFormSearchHint => 'Search by name, email or HSK level';

  @override
  String adminUserFormSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get adminUserFormNoMatch => 'No students match this search.';

  @override
  String get adminUserFormNotFound => 'User not found';

  @override
  String get adminUserFormLevelFailed =>
      'The other changes are saved, but the level could not be changed. Try again.';

  @override
  String adminUserFormUpdated(String name) {
    return '$name updated';
  }

  @override
  String get adminUserFormEditTitle => 'Edit user';

  @override
  String adminUserFormEditRole(String role) {
    return 'Edit $role';
  }

  @override
  String get adminUserFormProfileDetails => 'Profile details';

  @override
  String get adminUserFormHskHint =>
      'Change HSK level to control which practice exercises this student can access.';

  @override
  String get adminInvoicesStatusPending => 'Pending';

  @override
  String get adminInvoicesStatusPaid => 'Paid';

  @override
  String get adminInvoicesStatusFailed => 'Failed';

  @override
  String get adminInvoicesMethodOnline => 'Online';

  @override
  String get adminInvoicesMethodCash => 'Cash';

  @override
  String get adminInvoicesMethodTransfer => 'Transfer';

  @override
  String get adminInvoicesMethodAtCentre => 'At the centre';

  @override
  String get adminInvoicesMethodManual => 'Manual';

  @override
  String get adminInvoicesItemBook => 'HSK materials & book';

  @override
  String get priceNameRegistration => 'Registration (one-time)';

  @override
  String priceNameSessions(int count) {
    return '$count class sessions';
  }

  @override
  String get adminInvoicesGivesBook => 'book / materials, no sessions';

  @override
  String get adminInvoicesGivesRegistration => 'registration, no sessions';

  @override
  String get adminInvoicesGivesNone => 'no sessions';

  @override
  String get adminInvoicesColInvoice => 'Invoice';

  @override
  String get adminInvoicesColInvoiceNumber => 'Invoice #';

  @override
  String get adminInvoicesColItem => 'Item';

  @override
  String get adminInvoicesColAmount => 'Amount';

  @override
  String get adminInvoicesColMethod => 'Method';

  @override
  String get adminInvoicesColDue => 'Due';

  @override
  String get adminInvoicesColPaidOn => 'Paid on';

  @override
  String get adminInvoicesColCreated => 'Created';

  @override
  String get adminInvoicesDisabledSubtitle =>
      'Enable payments in Settings to create invoices and bill students for session packages.';

  @override
  String get adminInvoicesPriceList => 'Price list';

  @override
  String get adminInvoicesCreate => 'Create invoice';

  @override
  String get adminInvoicesCodeOnlyBanner =>
      'Payments run in code-only mode: add Midtrans keys and deploy Cloud Functions (Blaze) to enable live checkout.';

  @override
  String get adminInvoicesEmptyTitle => 'No invoices yet';

  @override
  String get adminInvoicesEmptySubtitle =>
      'Tap \"Create invoice\" to bill a student for a session package or the HSK book.';

  @override
  String get adminInvoicesOverdue => 'Overdue';

  @override
  String get adminInvoicesMarkPaidMenu => 'Mark as paid (cash / transfer)';

  @override
  String get adminInvoicesDeletePending => 'Delete pending invoice';

  @override
  String get adminInvoicesStudentFallback => 'student';

  @override
  String adminInvoicesRecorded(String name, String item, String method) {
    return 'Recorded: $name paid $item by $method.';
  }

  @override
  String get adminInvoicesDeleteTitle => 'Delete this pending invoice?';

  @override
  String adminInvoicesDeleteBody(String number, String item, String name) {
    return '$number · $item for $name. A voucher linked to it will show \"No payment\" again.';
  }

  @override
  String adminInvoicesDeleteFailed(String error) {
    return 'Could not delete: $error';
  }

  @override
  String adminInvoicesCardInvoice(String number) {
    return 'Invoice $number';
  }

  @override
  String adminInvoicesCardDue(String date) {
    return 'due $date';
  }

  @override
  String get adminInvoicesPayNow => 'Pay now';

  @override
  String get adminInvoicesPayAtCentre =>
      'Pay at the centre by cash or bank transfer. The admin marks it paid and your sessions are added.';

  @override
  String get adminInvoicesMarkPaid => 'Mark as paid';

  @override
  String get adminInvoicesItemFromPriceList => 'Item (from the Price list)';

  @override
  String adminInvoicesGives(String gives) {
    return 'Gives $gives.';
  }

  @override
  String get adminInvoicesVoucherOpened =>
      'A voucher is opened when this is paid.';

  @override
  String get adminInvoicesCashTransfer => 'Cash / transfer';

  @override
  String get adminInvoicesOnlineLink => 'Online link';

  @override
  String get adminInvoicesOnlineHint =>
      'The student gets a Midtrans payment link; the sessions are added automatically when they pay.';

  @override
  String get adminInvoicesManualHint =>
      'Recorded as pending. When the money arrives, open the invoice menu and choose Mark as paid.';

  @override
  String get adminInvoicesOnlineNeedsKeys =>
      'Online payments need Midtrans keys and the Cloud Functions deployed.';

  @override
  String get adminInvoicesDueDate => 'Due date';

  @override
  String get adminInvoicesChange => 'Change';

  @override
  String adminInvoicesCreateWithPrice(String price) {
    return 'Create invoice · $price';
  }

  @override
  String get adminInvoicesChooseStudent => 'Choose a student.';

  @override
  String get adminInvoicesChooseItem => 'Choose an item from the Price list.';

  @override
  String adminInvoicesCreatedOnline(String name) {
    return 'Invoice created for $name';
  }

  @override
  String adminInvoicesCreatedManual(String name) {
    return 'Invoice created for $name · pending until you mark it paid';
  }

  @override
  String get adminInvoicesBankTransfer => 'Bank transfer';

  @override
  String get adminInvoicesNoteOptional => 'Note (optional)';

  @override
  String get adminInvoicesNoteHint => 'e.g. BCA transfer 27 Oct';

  @override
  String get adminInvoicesLinkedVoucherPaid =>
      'The linked voucher is marked paid.';

  @override
  String adminInvoicesVoucherOpenedFor(int sessions) {
    return 'A $sessions-session voucher is opened for the student.';
  }

  @override
  String get adminInvoicesNoSessionsAdded =>
      'No sessions are added for this item.';

  @override
  String get adminInvoicesConfirmPayment => 'Confirm payment';

  @override
  String get adminVouchersNewVoucher => 'New voucher';

  @override
  String get adminVouchersPendingPayment => 'Pending payment';

  @override
  String get adminVouchersNoPayment => 'No payment';

  @override
  String get adminVouchersInvoiceMissing => 'Invoice missing';

  @override
  String get adminVouchersStatusActive => 'Active';

  @override
  String get adminVouchersStatusLow => 'Running low';

  @override
  String get adminVouchersStatusDepleted => 'Used up';

  @override
  String get adminVouchersColVoucher => 'Voucher';

  @override
  String get adminVouchersColSessions => 'Sessions';

  @override
  String get adminVouchersColUsed => 'Used';

  @override
  String get adminVouchersColRemaining => 'Remaining';

  @override
  String get adminVouchersColStart => 'Start';

  @override
  String get adminVouchersColDeadline => 'Deadline';

  @override
  String get adminVouchersColPayment => 'Payment';

  @override
  String get adminVouchersColPackage => 'Package';

  @override
  String get adminVouchersVoucherCode => 'Voucher code';

  @override
  String get adminVouchersUnknownStudent => 'Unknown student';

  @override
  String adminVouchersDeletedAccount(String name) {
    return '$name (account deleted)';
  }

  @override
  String get adminVouchersEdit => 'Edit voucher';

  @override
  String get adminVouchersDelete => 'Delete voucher';

  @override
  String get adminVouchersThisVoucher => 'this voucher';

  @override
  String get adminVouchersDeleteTitle => 'Delete voucher?';

  @override
  String adminVouchersDeleteBody(String code, String name) {
    return 'Delete $code for $name? This cannot be undone.';
  }

  @override
  String adminVouchersDeleted(String code) {
    return 'Deleted $code';
  }

  @override
  String get adminVouchersIntro =>
      'A voucher is a student\'s paid term: 8 or 16 class sessions, valid from the first class until a deadline, usually linked to a payment (Payments tab). \"Pending payment\" means the invoice is not settled yet; \"Before the app\" was moved from paper without a payment. One session is deducted each time a class is concluded.';

  @override
  String get adminVouchersSearchHint => 'Search by code or student…';

  @override
  String get adminVouchersFilterAll => 'All';

  @override
  String get adminVouchersEmptyTitle => 'No vouchers yet';

  @override
  String get adminVouchersNoMatch => 'No vouchers match your search';

  @override
  String get adminVouchersEmptySubtitle =>
      'Create a voucher to issue session packages with trackable codes like 2026_07_001.';

  @override
  String adminVouchersCardSessions(int sessions, int remaining) {
    return '$sessions sessions · $remaining remaining';
  }

  @override
  String get adminVoucherFormAddPriceItem =>
      'Add a sessions item to the Price list first.';

  @override
  String get adminVoucherFormRecordPaymentFor => 'Record a payment for';

  @override
  String adminVoucherFormRecordFailed(String error) {
    return 'Could not record the payment: $error';
  }

  @override
  String get adminVoucherFormNotFound => 'Voucher not found';

  @override
  String get adminVoucherFormChoosePayment =>
      'Choose the payment this voucher belongs to, or record a new one.';

  @override
  String get adminVoucherFormUpdated => 'Voucher updated';

  @override
  String get adminVoucherFormCreated => 'Voucher created';

  @override
  String get adminVoucherFormIntro =>
      'Pick the student, then the invoice that pays for the voucher (or record a cash / transfer payment here). For a student who paid before the app, turn on \"No payment: moved from paper\". A unique code is generated automatically (e.g. 2026_07_001).';

  @override
  String get adminVoucherFormBeforeApp => 'No payment: moved from paper';

  @override
  String get adminVoucherFormBeforeAppHelp =>
      'For a student who paid before the app. No invoice is made. You can enter the sessions left.';

  @override
  String adminVoucherFormRangeFromOne(int max) {
    return 'Must be between 1 and $max';
  }

  @override
  String get adminVouchersBeforeApp => 'Before the app';

  @override
  String get adminVoucherFormNoHsk => 'No HSK';

  @override
  String get adminVoucherFormSelectStudent => 'Select a student';

  @override
  String get adminVoucherFormPackageSize => 'Package size';

  @override
  String get adminVoucherFormPackageSizeFromPayment =>
      'Package size (from the payment)';

  @override
  String adminVoucherFormOfTotal(int total) {
    return 'Of $total total in this package';
  }

  @override
  String get adminVoucherFormEnterNumber => 'Enter a number';

  @override
  String adminVoucherFormRange(int max) {
    return 'Must be between 0 and $max';
  }

  @override
  String adminVoucherFormStart(String date) {
    return 'Start: $date';
  }

  @override
  String adminVoucherFormDeadline(String date) {
    return 'Deadline: $date';
  }

  @override
  String get adminVoucherFormNotesOptional => 'Notes (optional)';

  @override
  String get adminVoucherFormCreate => 'Create voucher';

  @override
  String get adminVoucherFormPaymentHelper =>
      'Paid or pending session invoices without a voucher yet';

  @override
  String get adminVoucherFormChoosePaymentShort =>
      'Choose a payment or record a new one';

  @override
  String get adminVoucherFormRecordPayment =>
      'Record a cash / transfer payment';

  @override
  String get adminVoucherFormNoPaymentOlder =>
      'No payment recorded (older voucher)';

  @override
  String get teacherShellNavDashboard => 'Today';

  @override
  String get teacherShellNavStudents => 'Students';

  @override
  String get teacherShellNavExercises => 'Exercises';

  @override
  String get teacherShellNavClasses => 'Classes';

  @override
  String get teacherShellNavGrades => 'Grades';

  @override
  String get teacherShellNewClass => 'New class';

  @override
  String get teacherProfileRoleSubtitle => 'Teacher · Centre teacher';

  @override
  String get teacherProfilePersonalSubtitle =>
      'Indonesian and Chinese names plus WhatsApp contact.';

  @override
  String get teacherDashNoDemoTitle => 'No demo data yet';

  @override
  String get teacherDashNoDemoSubtitle =>
      'Run scripts/seed_test_accounts.sh then python3 scripts/seed_report_demo_data.py';

  @override
  String get teacherDashGradebook => 'Gradebook';

  @override
  String teacherDashPendingCount(int count) {
    return '$count pending';
  }

  @override
  String get teacherDashActiveThisWeek => 'Active this week';

  @override
  String get teacherDashNeedsAttention => 'Needs attention';

  @override
  String get teacherDashAllCaughtUp => 'All caught up';

  @override
  String get teacherDashNoFollowUp => 'No students need follow-up right now.';

  @override
  String get teacherDashRecentStudents => 'Recent students';

  @override
  String get teacherDashNoStudentsTitle => 'No students yet';

  @override
  String get teacherDashNoStudentsSubtitle =>
      'Students appear here after they register.';

  @override
  String get teacherDashNoCompletedHomeworkTitle => 'No completed homework yet';

  @override
  String get teacherDashNoCompletedHomeworkSubtitle =>
      'Completed practice will appear here once students submit scores.';

  @override
  String get teacherDashNoOverdueTitle => 'No overdue practice';

  @override
  String get teacherDashNoOverdueSubtitle =>
      'All assigned homework is on track.';

  @override
  String get teacherDashNoQuizScoresTitle => 'No quiz scores yet';

  @override
  String get teacherDashNoQuizScoresSubtitle =>
      'Quiz averages appear after students complete lesson quizzes.';

  @override
  String get teacherDashNoPracticeScoresTitle => 'No practice scores yet';

  @override
  String get teacherDashNoPracticeScoresSubtitle =>
      'Practice averages appear after students complete assigned exercises.';

  @override
  String get teacherDashNoHomeworkTitle => 'No homework assigned yet';

  @override
  String get teacherDashNoHomeworkSubtitle =>
      'Assign practice from the Exercises tab to track completion here.';

  @override
  String teacherDashExerciseCountLevel(int count, String level) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exercises',
      one: '1 exercise',
    );
    return '$_temp0 · $level';
  }

  @override
  String get teacherDashNoStudentsToShowTitle => 'No students to show';

  @override
  String get teacherDashNoStudentsToShowSubtitle =>
      'Try again later or check your student roster.';

  @override
  String teacherDashHomeworkDone(int count) {
    return '$count done';
  }

  @override
  String teacherDashHomeworkToDo(int count) {
    return '$count to do';
  }

  @override
  String teacherDashHomeworkOverdue(int count) {
    return '$count overdue';
  }

  @override
  String get teacherDashOverdue => 'Overdue';

  @override
  String get teacherDashPending => 'Pending';

  @override
  String get teacherDashNoSessionPackagesTitle => 'No session packages';

  @override
  String get teacherDashNoSessionPackagesSubtitle =>
      'Add class terms on a student profile to track sessions.';

  @override
  String teacherDashSessionsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions left',
      one: '1 session left',
    );
    return '$_temp0';
  }

  @override
  String get teacherDashNoClassesThisWeekTitle => 'No classes this week';

  @override
  String get teacherDashNoClassesThisWeekSubtitle =>
      'Create a class session from the Classes tab.';

  @override
  String get teacherDashConcluded => 'Concluded';

  @override
  String get teacherDashNoActivityTitle => 'No activity this week';

  @override
  String get teacherDashNoActivitySubtitle =>
      'Lesson and practice activity will show up here.';

  @override
  String get teacherDashStatStudentsTitle => 'All students';

  @override
  String get teacherDashStatStudentsDescription =>
      'Every registered student with progress, homework, and session balance.';

  @override
  String get teacherDashStatActiveThisWeekDescription =>
      'Students who practised (exercises, Quiz, My mistakes), finished a lesson or came to class in the last 7 days.';

  @override
  String get teacherDashStatHomeworkDoneTitle => 'Homework completed';

  @override
  String get teacherDashStatHomeworkDoneDescription =>
      'Assigned practice that students have finished.';

  @override
  String get teacherDashStatOverdueTitle => 'Overdue practice';

  @override
  String get teacherDashStatOverdueDescription =>
      'Assigned practice past the due date and not yet completed.';

  @override
  String get teacherDashStatAvgQuizTitle => 'Quiz averages';

  @override
  String get teacherDashStatAvgQuizDescription =>
      'Average quiz score per student across completed lessons.';

  @override
  String get teacherDashStatAvgPracticeTitle => 'Practice averages';

  @override
  String get teacherDashStatAvgPracticeDescription =>
      'Best practice score per student across assigned exercises.';

  @override
  String get teacherDashStatSessionsLeftTitle => 'Class sessions remaining';

  @override
  String get teacherDashStatSessionsLeftDescription =>
      'Remaining live-class sessions on active voucher packages.';

  @override
  String get teacherDashStatClassesThisWeekTitle => 'Classes this week';

  @override
  String get teacherDashStatClassesThisWeekDescription =>
      'Scheduled class sessions in the current calendar week.';

  @override
  String get teacherDashStatNeedAttentionTitle => 'Students needing attention';

  @override
  String get teacherDashStatNeedAttentionDescription =>
      'Overdue homework, stale assignments, inactive students, and low session balance.';

  @override
  String get teacherDashStatWeeklyActivityTitle => 'Weekly activity';

  @override
  String get teacherDashStatWeeklyActivityDescription =>
      'Lesson completions and practice submissions day by day.';

  @override
  String get teacherDashStatHomeworkOverviewTitle => 'Homework overview';

  @override
  String get teacherDashStatHomeworkOverviewDescription =>
      'Every assigned exercise with status, due date, and best score.';

  @override
  String teacherAttClassCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count classes',
      one: '1 class',
    );
    return '$_temp0';
  }

  @override
  String teacherAttConcludedCount(int count) {
    return '$count concluded';
  }

  @override
  String get teacherAttNewClassThisDay => 'New class this day';

  @override
  String get teacherAttEmptyDayHint =>
      'Pick another day, or create a class on this date. Dots on the calendar mark days with classes: teal = open, grey = concluded.';

  @override
  String get teacherAttClassConcludedTitle => 'Class concluded';

  @override
  String teacherAttClassConcludedBody(String title, String summary) {
    return '$title concluded. $summary.';
  }

  @override
  String teacherAttConcludeSummary(int charged, int excused) {
    String _temp0 = intl.Intl.pluralLogic(
      excused,
      locale: localeName,
      other: '$charged charged, $excused not charged',
      zero: '$charged charged',
    );
    return '$_temp0';
  }

  @override
  String teacherAttConcludedSnack(String summary) {
    return 'Class concluded. $summary.';
  }

  @override
  String teacherAttConcludedWithFailures(int charged, String names) {
    return 'Class concluded. $charged charged; could not charge: $names';
  }

  @override
  String teacherAttStudentAdded(String name) {
    return '$name added to class';
  }

  @override
  String teacherAttRemoveBookedBody(String name, String title) {
    return 'Take $name off \"$title\"? The session goes back to the voucher.';
  }

  @override
  String get teacherAttRemoveStudentTitle => 'Remove student?';

  @override
  String teacherAttRemoveStudentBody(String name, String title) {
    return 'Remove $name from \"$title\"?';
  }

  @override
  String teacherAttStudentRemoved(String name) {
    return '$name removed from class';
  }

  @override
  String get teacherAttAllStudentsInClass =>
      'All students are already in this class';

  @override
  String get teacherAttAddStudent => 'Add student';

  @override
  String get teacherAttClose => 'Close';

  @override
  String get teacherAttDeleteClassTitle => 'Delete this class?';

  @override
  String teacherAttDeleteClassBody(String title) {
    return 'Delete \"$title\"? All student join records for this class will be removed. This cannot be undone.';
  }

  @override
  String get teacherAttDelete => 'Delete';

  @override
  String get teacherAttClassDeleted => 'Class deleted';

  @override
  String get teacherAttThisStudent => 'This student';

  @override
  String teacherAttNoCreditsFor(String name) {
    return '$name has no class sessions left. Add an 8 or 16 session term from their profile.';
  }

  @override
  String get teacherAttDeletePermissionDenied =>
      'Could not delete: permission denied.';

  @override
  String teacherAttDeleteFailed(String code) {
    return 'Could not delete class ($code)';
  }

  @override
  String teacherAttStatsConcluded(int joined, int charged) {
    return '$joined joined · $charged charged';
  }

  @override
  String teacherAttStatsOpen(int joined, int capacity, int pending) {
    return '$joined/$capacity joined · $pending pending';
  }

  @override
  String teacherAttConcludedAt(String date) {
    return 'Concluded $date';
  }

  @override
  String get teacherAttConclude => 'Conclude';

  @override
  String get teacherAttEdit => 'Edit';

  @override
  String get teacherAttAdd => 'Add a student';

  @override
  String classSeatsEdit(int count) {
    return 'Seats: $count';
  }

  @override
  String get classSeatsTitle => 'Seats in this class';

  @override
  String classSeatsHelper(int min, int max) {
    return 'From $min (students already in the class) to $max.';
  }

  @override
  String classSeatsSaved(int count) {
    return 'This class now has $count seats.';
  }

  @override
  String classSeatsInvalid(int min, int max) {
    return 'Type a number from $min to $max.';
  }

  @override
  String get teacherAttAtCapacity => 'Class is at capacity.';

  @override
  String teacherAttStudentsCount(int count) {
    return 'Students ($count)';
  }

  @override
  String get teacherAttNoStudentsJoined => 'No students joined yet.';

  @override
  String get teacherAttChipCharged => 'Charged';

  @override
  String get teacherAttChipNotCharged => 'Not charged';

  @override
  String get teacherAttChipAdded => 'Added';

  @override
  String get teacherAttNoAttendanceYet => 'No attendance recorded yet.';

  @override
  String get teacherAttNoClassAttendanceYet =>
      'No class attendance recorded yet.';

  @override
  String get teacherAttSessions => 'Sessions';

  @override
  String get teacherAttRate => 'Rate';

  @override
  String get teacherSessionPermissionDenied =>
      'Could not complete action: permission denied.';

  @override
  String teacherSessionActionFailed(String code) {
    return 'Could not complete action ($code)';
  }

  @override
  String teacherSessionTimeAndDuration(String time, int minutes) {
    return '$time · $minutes min';
  }

  @override
  String get teacherSessionStudentsJoined => 'Students who joined';

  @override
  String get teacherSessionSelfJoin => 'Self join';

  @override
  String get teacherSessionDeleteClass => 'Delete class';

  @override
  String get teacherSessionEndAfterStart =>
      'End time must be after start time.';

  @override
  String get teacherSessionEditTitle => 'Edit class';

  @override
  String get teacherSessionClassTitle => 'Class title';

  @override
  String get teacherSessionClassTitleHint => 'e.g. HSK 3 — Speaking practice';

  @override
  String get teacherSessionClassTitleRequired => 'Enter a class title';

  @override
  String get teacherSessionDate => 'Date';

  @override
  String get teacherSessionStart => 'Start';

  @override
  String get teacherSessionEnd => 'End';

  @override
  String get teacherSessionDuration => 'Duration';

  @override
  String teacherSessionMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get teacherSessionCapacity => 'Capacity';

  @override
  String get teacherSessionCapacityHint => 'Max students who can join';

  @override
  String get teacherSessionCapacityMin => 'Enter a capacity of at least 1';

  @override
  String get teacherSessionOpenToJoin => 'Open for students to join';

  @override
  String get teacherSessionOpenToJoinHint =>
      'Students can join from Home while the class is open.';

  @override
  String get teacherSessionSaveChanges => 'Save changes';

  @override
  String get teacherSessionCreate => 'Create class';

  @override
  String get teacherSessionModeOffline => 'In-person';

  @override
  String get teacherSessionModeOnline => 'Online';

  @override
  String get teacherSessionModeHybrid => 'Hybrid';

  @override
  String get teacherSessionRegDraft => 'Draft';

  @override
  String get teacherSessionRegOpen => 'Open for registration';

  @override
  String get teacherSessionRegActive => 'Active';

  @override
  String get teacherSessionRegClosed => 'Closed';

  @override
  String teacherStudentsLoadFailed(String error) {
    return 'Could not load students: $error';
  }

  @override
  String get studentDetailNotFound => 'Student not found';

  @override
  String get studentDetailEditProfile => 'Edit profile';

  @override
  String get studentDetailExportReport => 'Export progress report';

  @override
  String studentDetailLessonsPerTerm(int count) {
    return '$count lessons/term';
  }

  @override
  String get studentDetailContact => 'Contact';

  @override
  String get studentDetailExportReportPdf => 'Export progress report (PDF)';

  @override
  String get studentDetailAttendance => 'Attendance';

  @override
  String get studentDetailPracticeResults => 'Practice results';

  @override
  String get studentDetailLessonProgressByTerm => 'Lesson progress by term';

  @override
  String get studentDetailNoLessonProgress => 'No lesson progress yet.';

  @override
  String get studentDetailNoInvoices => 'No invoices yet.';

  @override
  String studentDetailPaidTotal(String amount) {
    return 'Paid $amount';
  }

  @override
  String studentDetailPendingTotal(String amount) {
    return 'Pending $amount';
  }

  @override
  String studentDetailPaidOn(String date) {
    return 'paid $date';
  }

  @override
  String studentDetailDueOn(String date) {
    return 'due $date';
  }

  @override
  String studentDetailMoreInPayments(int count) {
    return 'and $count more in Payments';
  }

  @override
  String studentDetailPresentCount(int count) {
    return '$count present';
  }

  @override
  String studentDetailExcusedCount(int count) {
    return '$count excused';
  }

  @override
  String studentDetailAbsentCount(int count) {
    return '$count absent';
  }

  @override
  String get studentDetailNotMarked => 'Not marked';

  @override
  String get teacherGradesNew => 'New grade';

  @override
  String get teacherGradesEmptyTitle => 'No grades yet';

  @override
  String get teacherGradesEmptySubtitle =>
      'Record an assessment score, or schedule a pending grade to fill in later.';

  @override
  String teacherGradesPendingHeader(int count) {
    return 'Grades pending ($count)';
  }

  @override
  String get teacherGradesRecorded => 'Recorded';

  @override
  String get teacherGradesNoRecorded => 'No recorded grades yet.';

  @override
  String get teacherGradesColAssessment => 'Assessment';

  @override
  String get teacherGradesColCategory => 'Category';

  @override
  String get teacherGradesColScore => 'Score';

  @override
  String get teacherGradesColLetter => 'Letter';

  @override
  String get teacherGradesColStatus => 'Status';

  @override
  String get teacherGradesColActions => 'Actions';

  @override
  String get teacherGradesAddScore => 'Add score';

  @override
  String get teacherGradesEdit => 'Edit grade';

  @override
  String get teacherGradesDelete => 'Delete grade';

  @override
  String get teacherGradesDeleteTitle => 'Delete grade?';

  @override
  String get teacherGradesDeleteBody =>
      'This removes the grade for this student.';

  @override
  String get teacherGradesPickStudent => 'Pick a student';

  @override
  String get teacherGradesPickStudentError => 'Pick a student.';

  @override
  String teacherGradesSaveFailed(String error) {
    return 'Could not save grade: $error';
  }

  @override
  String get teacherGradesTitleLabel => 'Title';

  @override
  String get teacherGradesTitleHint => 'e.g. Speaking Test, Midterm';

  @override
  String get teacherGradesTitleRequired => 'Enter a title';

  @override
  String get teacherGradesScoreLabel => 'Score (0–100)';

  @override
  String get teacherGradesScoreLabelOptional =>
      'Score (0–100) — leave blank to schedule';

  @override
  String get teacherGradesScoreRange => 'Enter a number 0–100';

  @override
  String get teacherGradesSave => 'Save';

  @override
  String get teacherGradesCreate => 'Create grade';

  @override
  String teacherGradesLetterHint(String letter) {
    return 'Letter grade: $letter';
  }

  @override
  String get teacherGradesCategoryQuiz => 'Quiz';

  @override
  String get teacherGradesCategoryExercise => 'Exercise';

  @override
  String get teacherGradesCategorySpeaking => 'Speaking';

  @override
  String get teacherGradesCategoryWriting => 'Writing';

  @override
  String get teacherGradesCategoryExam => 'Exam';

  @override
  String get teacherGradesCategoryOther => 'Other';

  @override
  String get teacherGradesStatusPending => 'Pending';

  @override
  String get teacherGradesStatusGraded => 'Graded';

  @override
  String get concludeTitle => 'Conclude class';

  @override
  String get attendanceNotHere => 'Not here';

  @override
  String get concludeHintCame =>
      'Mark who came: 1 session is used. A student who is not here is taken off this class and no session is used.';

  @override
  String get rulesAbsentTitle => 'Students who do not come';

  @override
  String get rulesAbsentHelp =>
      'Off: whoever does not come is taken off the class and no session is used. On: the thesis rule, where an absence without notice uses 1 session.';

  @override
  String get rulesAbsentOn => 'On: an absence uses 1 session';

  @override
  String get rulesAbsentOff => 'Off: an absence uses no session';

  @override
  String get concludeHint =>
      'Mark who came. Present and Absent charge 1 session from the student\'s term; Excused (before class) is not charged.';

  @override
  String get concludeNoStudents =>
      'No students to charge. Concluding only closes the class.';

  @override
  String concludeChargeSummary(int charged, int total) {
    return '$charged of $total will be charged. This cannot be undone.';
  }

  @override
  String get leaveClassTitle => 'Leave this class?';

  @override
  String get leaveClassBody =>
      'You will be removed from the class roster. You can join again from Home if the class is still open and has space.';

  @override
  String get leaveClassStay => 'Stay in class';

  @override
  String get appShellBack => 'Back';

  @override
  String get evaluationsTitle => 'Evaluations';

  @override
  String get evaluationsNew => 'New';

  @override
  String get evaluationsFormsClosed =>
      'Evaluation forms are closed. An admin can open them in Settings.';

  @override
  String get evaluationsEmpty => 'No evaluations yet.';

  @override
  String get evaluationsFallbackTitle => 'Evaluation';

  @override
  String get evaluationsPublished => 'Published';

  @override
  String get evaluationsDraft => 'Draft';

  @override
  String get evaluationsEditTitle => 'Edit evaluation';

  @override
  String get evaluationsNewTitle => 'New evaluation';

  @override
  String get evaluationsTermLabel => 'Term';

  @override
  String get evaluationsTermHint => 'e.g. Semester 1 2026';

  @override
  String get evaluationsTermRequired => 'Enter a term';

  @override
  String get evaluationsRating => 'Rating';

  @override
  String get evaluationsStrengths => 'Strengths';

  @override
  String get evaluationsImprovements => 'Areas to improve';

  @override
  String get evaluationsComment => 'Comment';

  @override
  String get evaluationsSaveDraft => 'Save draft';

  @override
  String get evaluationsPublish => 'Publish';

  @override
  String get transcriptEmptySubtitle =>
      'Assessment results and practice scores will appear here as they are recorded.';

  @override
  String get transcriptPendingHeader => 'Upcoming / pending';

  @override
  String get transcriptTeacherEvaluations => 'Teacher evaluations';

  @override
  String get transcriptTitle => 'Transcript';

  @override
  String get transcriptPracticeExercise => 'Practice exercise';

  @override
  String get transcriptLessonQuiz => 'Lesson quiz';

  @override
  String get transcriptToImprove => 'To improve';

  @override
  String transcriptAwaitingScore(String category) {
    return '$category · awaiting score';
  }

  @override
  String get calendarFormatMonth => 'Month';

  @override
  String get calendarFormatTwoWeeks => '2 weeks';

  @override
  String get calendarFormatWeek => 'Week';

  @override
  String get calendarNoClasses => 'No classes';

  @override
  String calendarNoSessionsOn(String date) {
    return 'No class sessions on $date.';
  }

  @override
  String calendarCapacity(int count) {
    return 'Cap $count';
  }

  @override
  String get calendarConcluded => 'concluded';

  @override
  String get exerciseTypeMultipleChoice => 'Multiple choice';

  @override
  String get exerciseTypeComposeSentences => 'Compose sentences (组词成句)';

  @override
  String get exerciseTypeMatching => 'Matching (对话配对)';

  @override
  String get exerciseTypeListening => 'Listening (听力)';

  @override
  String get exerciseTypeReadingCloze => 'Fill in the blank (选词填空)';

  @override
  String get exerciseTypePictureSentence => 'Picture + keyword sentence';

  @override
  String get exerciseTypeTypeHanzi => 'Type the hanzi (写汉字)';

  @override
  String get exerciseCategoryExercise => 'Exercise';

  @override
  String get exerciseCategoryQuiz => 'Quiz';

  @override
  String get exerciseCategoryExam => 'Exam';

  @override
  String get exerciseCategoryHskSimulation => 'HSK Simulation';

  @override
  String get skillCategoryReading => 'Reading';

  @override
  String get skillCategoryListening => 'Listening';

  @override
  String get skillCategoryTyping => 'Typing (Writing)';

  @override
  String get skillCategorySpeaking => 'Speaking';

  @override
  String bankTextOrder(String segments) {
    return 'Order: $segments';
  }

  @override
  String bankTextAnswer(String answer) {
    return 'Answer: $answer';
  }

  @override
  String bankTextPinyin(String pinyin, String answers) {
    return 'Pinyin $pinyin → $answers';
  }

  @override
  String get bankTextTypeHanziInEditor => 'type the hanzi in the editor';

  @override
  String bankTextKeyword(String keyword) {
    return 'Keyword: $keyword';
  }

  @override
  String get bankTextNoOptionsYet => 'No answer options read yet';

  @override
  String bankTextQuestionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0';
  }

  @override
  String exerciseCardToDoCount(int count) {
    return '$count to do';
  }

  @override
  String exerciseCardOverdueCount(int count) {
    return '$count overdue';
  }

  @override
  String exerciseCardDoneCount(int count) {
    return '$count done';
  }

  @override
  String exerciseCardWorksheets(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count worksheets',
      one: '1 worksheet',
    );
    return '$_temp0';
  }

  @override
  String get exerciseCardNotStarted => 'Not started';

  @override
  String get exerciseCardOverdueLower => 'overdue';

  @override
  String exerciseCardBest(int score) {
    return 'Best $score%';
  }

  @override
  String exerciseCardAttempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attempts',
      one: '1 attempt',
    );
    return '$_temp0';
  }

  @override
  String get exerciseCardTapToRetry => 'Tap to retry';

  @override
  String exerciseCardLast(String date) {
    return 'Last $date';
  }

  @override
  String get exerciseCardStatusToDo => 'To do';

  @override
  String get exerciseCardStatusOverdue => 'Overdue';

  @override
  String get exerciseCardStatusDone => 'Done';

  @override
  String exerciseCardDue(String date) {
    return 'Due $date';
  }

  @override
  String exerciseCardOverdueOn(String date) {
    return 'Overdue · $date';
  }

  @override
  String get exerciseCardUnknownStudent => 'Unknown student';

  @override
  String get exerciseCardThisLevel => 'this level';

  @override
  String get exerciseCardStudentProgress => 'Student progress';

  @override
  String exerciseCardNoStudentsRegistered(String level) {
    return 'No $level students registered yet.';
  }

  @override
  String exerciseCardCompletedOpenTo(int completed, int total, String level) {
    return '$completed/$total completed · open to $level';
  }

  @override
  String get exerciseCardPending => 'Pending';

  @override
  String get exerciseCardClose => 'Close';

  @override
  String get exerciseCardNoPracticeTitle => 'No practice assigned';

  @override
  String get exerciseCardNoPracticeSubtitle =>
      'Assigned exercises will appear here.';

  @override
  String exerciseCardBestScoreRetry(int score) {
    return 'Best score: $score% · Tap to retry';
  }

  @override
  String get bankFiltersSearchHint => 'Search worksheet or question';

  @override
  String get bankFiltersTypeOfExercise => 'Type of exercise';

  @override
  String get bankFiltersQuestionType => 'Question type';

  @override
  String get bankFiltersLevel => 'Level';

  @override
  String get bankFiltersAll => 'All';

  @override
  String get bankTitle => 'Question bank';

  @override
  String get bankCsvWorksheetOrQuestion => 'Worksheet / question';

  @override
  String get bankCsvCode => 'Code';

  @override
  String get bankQuestions => 'Questions';

  @override
  String get bankUsed => 'Used';

  @override
  String get bankActions => 'Actions';

  @override
  String bankTypeOfExerciseFor(String what) {
    return 'Type of exercise for $what';
  }

  @override
  String bankLevelFor(String what) {
    return 'Level for $what';
  }

  @override
  String bankSetTo(String what, String value) {
    return '$what set to $value.';
  }

  @override
  String bankDeleteWhat(String what) {
    return 'Delete $what?';
  }

  @override
  String bankDeleteBulkBody(String questions) {
    return 'All $questions leave the bank. No exercise or test code uses them now. Scores students already have stay, but the review of an old attempt no longer shows these questions. This cannot be undone.';
  }

  @override
  String bankDeleted(String what) {
    return '$what deleted.';
  }

  @override
  String bankCountJoin(String a, String b) {
    return '$a and $b';
  }

  @override
  String get bankApply => 'Apply';

  @override
  String bankNewExerciseWithSheets(String worksheets) {
    return 'New exercise ($worksheets)';
  }

  @override
  String get bankSetTypeOfExercise => 'Set type of exercise';

  @override
  String get bankSetLevel => 'Set level';

  @override
  String get bankDelete => 'Delete';

  @override
  String get bankEdit => 'Edit';

  @override
  String get bankView => 'View';

  @override
  String get bankTypeAQuestion => 'Type a question';

  @override
  String get bankLoadSamples =>
      'Load the centre\'s sample sheets (10 worksheets)';

  @override
  String get bankBulkPaste => 'Bulk import — paste';

  @override
  String get bankScanWorksheet => 'Scan worksheet';

  @override
  String get bankNoWorksheetsTitle => 'No worksheets yet';

  @override
  String get bankNoWorksheetsSubtitle =>
      'Scan a worksheet to add it whole, or type a single question. Exercises pull from here.';

  @override
  String get bankNoMatchesTitle => 'No matches';

  @override
  String get bankAdjustFilters => 'Adjust the filters.';

  @override
  String bankUsedCount(int count) {
    return 'Used $count';
  }

  @override
  String bankAddFromBankType(String type) {
    return 'Add from bank — $type';
  }

  @override
  String bankAddCount(int count) {
    return 'Add ($count)';
  }

  @override
  String get bankFilterHint => 'Filter worksheets and questions…';

  @override
  String bankSelectAllFiltered(int count) {
    return 'Select all ($count filtered)';
  }

  @override
  String get bankNoMatchingTitle => 'No matching bank questions';

  @override
  String get bankNoMatchingSubtitle =>
      'Add questions of this type to the bank first.';

  @override
  String get bankSheetAssignThis => 'Assign this worksheet';

  @override
  String get bankSheetEditTooltip => 'Edit worksheet (title, type, level)';

  @override
  String get bankSheetDeleteTooltip => 'Delete worksheet';

  @override
  String get bankSheetRemovedTitle => 'Worksheet removed';

  @override
  String get bankSheetRemovedSubtitle =>
      'Its questions are no longer in the bank.';

  @override
  String get bankSheetAddQuestion => 'Add question';

  @override
  String get bankSheetRemoveQuestionTitle => 'Remove this question?';

  @override
  String get bankSheetRemoveQuestionBody =>
      'It leaves the bank. No exercise or test code uses it now. Scores students already have stay, but the review of an old attempt no longer shows it. This cannot be undone.';

  @override
  String bankSheetDeleteSheetTitle(String code) {
    return 'Delete worksheet $code?';
  }

  @override
  String bankSheetDeleteSheetBody(String questions) {
    return 'All $questions leave the bank. No exercise or test code uses this worksheet now. Scores students already have stay, but the review of an old attempt no longer shows these questions. This cannot be undone.';
  }

  @override
  String bankSheetUsedTimes(int count) {
    return 'used $count×';
  }

  @override
  String get bankSheetNoPrompt => '(no prompt)';

  @override
  String get bankSheetEditQuestion => 'Edit question';

  @override
  String get bankSheetRemoveFromSheet => 'Remove from worksheet';

  @override
  String get bankSheetEditSheet => 'Edit worksheet';

  @override
  String bankSheetCodeStays(String code) {
    return 'Code $code stays the same.';
  }

  @override
  String get bankSheetCategoryHelper =>
      'Exercise, quiz, exam or HSK simulation.';

  @override
  String get bankSheetTypeChangesShape =>
      'This type stores answers differently: open each question afterwards and check its answer.';

  @override
  String get bankSheetTypeAppliesAll =>
      'Applies to every question on the sheet.';

  @override
  String get bankEditorNeedTwoParts => 'Enter at least two sentence parts.';

  @override
  String get bankEditorEnterQuestion => 'Enter the question.';

  @override
  String get bankEditorNeedTwoWords =>
      'Enter at least two words in the word bank.';

  @override
  String get bankEditorEnterPinyin => 'Enter the pinyin hint.';

  @override
  String get bankEditorNeedAccepted => 'Enter at least one accepted answer.';

  @override
  String get bankEditorEnterKeyword => 'Enter the word the sentence must use.';

  @override
  String get bankEditorNeedTwoChoices => 'Enter at least two choices.';

  @override
  String get bankEditorCorrectEmpty => 'The correct choice is empty.';

  @override
  String bankEditorUploadFailed(String error) {
    return 'Upload failed: $error';
  }

  @override
  String bankEditorCouldNotSave(String error) {
    return 'Could not save: $error';
  }

  @override
  String bankEditorAddToSheetTitle(String title) {
    return 'Add a question to $title';
  }

  @override
  String get bankEditorNewQuestion => 'New question';

  @override
  String get bankEditorExplanationOptional => 'Explanation (optional)';

  @override
  String get bankEditorExplanationHelper =>
      'Why the answer is right. Students see it on the result page after they submit, never while answering.';

  @override
  String get bankEditorSkill => 'Skill';

  @override
  String get bankEditorSave => 'Save';

  @override
  String get bankEditorAddToWorksheet => 'Add to worksheet';

  @override
  String get bankEditorAddToBank => 'Add to bank';

  @override
  String bankEditorOptionalSuffix(String label) {
    return '$label (optional)';
  }

  @override
  String get bankEditorQuestion => 'Question';

  @override
  String get bankEditorListeningHelper =>
      'Add the audio below; the student hears it and picks a choice.';

  @override
  String get bankEditorChoicesTick => 'Choices (tick the correct one)';

  @override
  String get bankEditorSentenceWithBlank => 'Sentence with the blank';

  @override
  String get bankEditorQuestionOrLine => 'Question or line';

  @override
  String get bankEditorClozeHelper =>
      'Write the blank as ____ ; the student picks the word from the bank.';

  @override
  String get bankEditorMatchingHelper =>
      'The student matches it to one word or reply from the bank.';

  @override
  String get bankEditorWordBank => 'Word bank (one per line)';

  @override
  String get bankEditorWordBankHelper =>
      'Shared by the whole worksheet: the same list on every question of this sheet.';

  @override
  String get bankEditorCorrectAnswer => 'Correct answer';

  @override
  String get bankEditorBlankNumber => 'Blank #';

  @override
  String get bankEditorSentenceParts =>
      'Sentence parts in the right order (one per line)';

  @override
  String get bankEditorSentencePartsHelper =>
      'The student sees them shuffled and puts them back in order.';

  @override
  String get bankEditorInstruction => 'Instruction';

  @override
  String get bankEditorPinyinHint => 'Pinyin hint';

  @override
  String get bankEditorPinyinHelper => 'What the student sees, e.g. nǐ hǎo.';

  @override
  String get bankEditorAcceptedAnswers => 'Accepted answers (one per line)';

  @override
  String get bankEditorAcceptedHelper =>
      'Hanzi that count as correct, e.g. 你好.';

  @override
  String get bankEditorKeywordLabel => 'Word the sentence must use';

  @override
  String get bankEditorKeywordHelper =>
      'The student writes a sentence with this word about the picture.';

  @override
  String bankEditorChoice(String letter) {
    return 'Choice $letter';
  }

  @override
  String get bankEditorRemoveChoice => 'Remove choice';

  @override
  String get bankEditorAddChoice => 'Add choice';

  @override
  String get bankEditorMediaOptional => 'Media (optional)';

  @override
  String get bankEditorAddImage => 'Add image';

  @override
  String get bankEditorImageAttached => 'Image attached';

  @override
  String get bankEditorAddAudio => 'Add audio';

  @override
  String get bankEditorAudioAttached => 'Audio attached';

  @override
  String get bankImportPasteTitle => 'Paste questions';

  @override
  String get bankImportPasteHint =>
      'Paste worksheet text (numbered questions + A/B/C/D options).';

  @override
  String get bankImportPasteExample => '1. 你好 means…\nA. hello\nB. goodbye';

  @override
  String get bankImportType => 'Type';

  @override
  String get bankImportImport => 'Import';

  @override
  String get bankImportNoneParsed => 'No questions could be parsed.';

  @override
  String get bankImportAllSamplesPresent =>
      'All sample questions are already in the bank.';

  @override
  String bankImportSampleSummary(String name, int count, String skippedNote) {
    return '$name: $count questions from 10 sheets with answer keys$skippedNote. Pictures for the 看图写句子 keywords are added in the editor.';
  }

  @override
  String bankImportSampleSkipped(int count) {
    return ', $count already in the bank';
  }

  @override
  String get bankImportNothingToImport => 'No questions to import.';

  @override
  String bankImportParsedFromPaste(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions parsed from the pasted text.',
      one: '1 question parsed from the pasted text.',
    );
    return '$_temp0';
  }

  @override
  String bankImportReplacedSheet(String code, String questions) {
    return 'Replaced worksheet $code ($questions) in the bank.';
  }

  @override
  String bankImportAddedSheet(String code, String questions) {
    return 'Added worksheet $code ($questions) in the bank.';
  }

  @override
  String bankImportReplacedQuestions(String questions) {
    return 'Replaced $questions in the bank.';
  }

  @override
  String bankImportAddedQuestions(String questions) {
    return 'Added $questions in the bank.';
  }

  @override
  String bankImportCouldNotImport(String error) {
    return 'Could not import: $error';
  }

  @override
  String get bankImportReviewTitle => 'Check before adding';

  @override
  String bankImportReviewWorksheet(String code) {
    return 'Worksheet $code';
  }

  @override
  String get bankImportReviewAddedAsOne =>
      'Added to the bank as one worksheet. Untick a question to leave it out.';

  @override
  String bankImportReviewAlreadyInBank(String questions) {
    return 'This worksheet is already in the bank with $questions.';
  }

  @override
  String get bankImportReviewReplaceIt => 'Replace it';

  @override
  String get bankImportReviewKeepBoth => 'Keep both';

  @override
  String bankImportReviewReplaceWorksheet(String questions) {
    return 'Replace worksheet ($questions)';
  }

  @override
  String bankImportReviewAddWorksheet(String questions) {
    return 'Add worksheet ($questions)';
  }

  @override
  String bankImportReviewAddToBank(int count) {
    return 'Add $count to bank';
  }

  @override
  String bankHarvestCouldNotLoad(String error) {
    return 'Could not load exercises: $error';
  }

  @override
  String bankHarvestNoNew(int skipped) {
    return 'No new questions — $skipped already in the bank.';
  }

  @override
  String get bankHarvestTitle => 'Import from exercises';

  @override
  String bankHarvestFound(int count, int skipped) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Found $count new questions.',
      one: 'Found 1 new question.',
    );
    return '$_temp0\n$skipped already in the bank (skipped).';
  }

  @override
  String bankHarvestImportCount(int count) {
    return 'Import $count';
  }

  @override
  String bankHarvestImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count questions from exercises.',
      one: 'Imported 1 question from exercises.',
    );
    return '$_temp0';
  }

  @override
  String get worksheetCouldNotReadFile => 'Could not read the selected file.';

  @override
  String worksheetImportFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get worksheetImporting => 'Importing worksheet';

  @override
  String get worksheetTimingNote =>
      'Text files take a few seconds; scanned pages about 5–40 s each. The first scan downloads the reading files once (15–45 MB).';

  @override
  String worksheetElapsed(String time) {
    return 'Elapsed $time';
  }

  @override
  String get worksheetEstimating => 'estimating time left…';

  @override
  String get worksheetAlmostDone => 'almost done';

  @override
  String worksheetAboutSecondsLeft(int seconds) {
    return 'about $seconds s left';
  }

  @override
  String worksheetAboutMinutesLeft(int minutes) {
    return 'about $minutes min left';
  }

  @override
  String get worksheetFewMinutesLeft => 'a few minutes left';

  @override
  String worksheetAnswerKeyFilled(int filled, int total) {
    return 'Answer key: $filled of $total answers filled from the centre\'s sample set.';
  }

  @override
  String worksheetAnswerKeyFilledCode(int filled, int total, String code) {
    return 'Answer key: $filled of $total answers filled from the centre\'s sample set ($code).';
  }

  @override
  String get worksheetNoKeyCompose =>
      'No answer key on this sheet: the sentences keep the order shown on the sheet. Put the words in the correct order in the question bank.';

  @override
  String get worksheetNoKeyTypeHanzi =>
      'No answer key on this sheet: add the accepted hanzi for each item in the question bank.';

  @override
  String get worksheetNoKeyDefault =>
      'No answer key on this sheet: every answer is set to A (the first option). Correct them in the question bank.';

  @override
  String get worksheetReviewTitle => 'Review import';

  @override
  String get worksheetDetectedFormat => 'Detected format';

  @override
  String worksheetSuggestedLevel(String level) {
    return 'Suggested level: $level';
  }

  @override
  String get worksheetTypeNotSupported =>
      'This exercise type is not fully supported yet. You can still copy instructions or edit the text.';

  @override
  String get worksheetInstructionsOnly => 'Instructions only';

  @override
  String worksheetImportCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count questions',
      one: 'Import 1 question',
    );
    return '$_temp0';
  }

  @override
  String get worksheetImportQuestions => 'Import questions';

  @override
  String get worksheetExerciseType => 'Exercise type';

  @override
  String get worksheetExtractedText => 'Extracted text';

  @override
  String get worksheetEditIfMisread => 'Edit if OCR misread anything…';

  @override
  String get worksheetReanalyze => 'Re-analyze';

  @override
  String get worksheetSentencePreview => 'Sentence preview';

  @override
  String get worksheetQuestionPreview => 'Question preview';

  @override
  String get worksheetNoQuestionsDetected =>
      'No questions detected yet. Edit the text and tap Re-analyze.';

  @override
  String worksheetAndMore(int count) {
    return '…and $count more';
  }

  @override
  String worksheetPreviewPinyin(String pinyin, String answers) {
    return 'pinyin: $pinyin → $answers';
  }

  @override
  String get worksheetPreviewTypeInEditor => '(type the hanzi in the editor)';

  @override
  String worksheetPreviewKeyword(String keyword) {
    return 'keyword: $keyword';
  }

  @override
  String get worksheetPreviewAddOptions => '(add options)';

  @override
  String assignAssignedTo(int count, String removed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Assigned to $count students',
      one: 'Assigned to 1 student',
    );
    return '$_temp0$removed.';
  }

  @override
  String assignRemovedFrom(int count) {
    return ', removed from $count';
  }

  @override
  String assignCouldNot(String error) {
    return 'Could not assign: $error';
  }

  @override
  String assignTitle(String title) {
    return 'Assign \"$title\"';
  }

  @override
  String get assignOnlyTicked =>
      'Only the students you tick can open this exercise.';

  @override
  String get assignSearchStudents => 'Search students';

  @override
  String assignSelectAllShown(int count) {
    return 'Select all shown ($count)';
  }

  @override
  String get assignClear => 'Clear';

  @override
  String get assignNoDueDate => 'No due date';

  @override
  String get assignNoStudentsTitle => 'No students match';

  @override
  String get assignNoStudentsSubtitle => 'Change the level or the search.';

  @override
  String get assignAlreadyAssigned => 'assigned';

  @override
  String get assignSaving => 'Saving…';

  @override
  String assignSaveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Save ($count students)',
      one: 'Save (1 student)',
    );
    return '$_temp0';
  }

  @override
  String get packageFormAddAtLeastOne =>
      'Add at least one worksheet or question.';

  @override
  String get packageFormSaved => 'Exercise saved.';

  @override
  String get packageFormCreated => 'Exercise created.';

  @override
  String get packageFormEditTitle => 'Edit exercise';

  @override
  String get packageFormTitle => 'Title';

  @override
  String get packageFormEnterTitle => 'Enter a title';

  @override
  String get packageFormSkillSection => 'Skill section';

  @override
  String get packageFormInstructionsOptional => 'Instructions (optional)';

  @override
  String get packageFormTimeLimit => 'Time limit in minutes (optional)';

  @override
  String get packageFormTimeLimitHelper =>
      'Leave empty for no limit. With a limit the clock counts down and the exercise submits itself at zero.';

  @override
  String get packageFormEnterMinutes => 'Enter a whole number of minutes';

  @override
  String get packageFormPublishedSubtitle =>
      'Assigned students can open it. Drafts stay hidden.';

  @override
  String packageFormContents(String questions) {
    return 'Contents · $questions';
  }

  @override
  String get packageFormAddFromBank => 'Add from bank';

  @override
  String get packageFormNothingYet =>
      'Nothing yet. Add worksheets from the question bank; the students get them in this order. Edit a worksheet in the bank later and this exercise follows.';

  @override
  String get packageFormNotInBank => 'Not in the bank any more';

  @override
  String get packageFormQuestionRemoved => '(question removed)';

  @override
  String get packageFormSaveDraftOrPublish => 'Save as draft or publish';

  @override
  String get packageFormSaveAndAssign => 'Save and assign';

  @override
  String get packageFormMoveUp => 'Move up';

  @override
  String get packageFormMoveDown => 'Move down';

  @override
  String get packageFormRemove => 'Remove';

  @override
  String get packageFormAddFromQuestionBank => 'Add from the question bank';

  @override
  String packageFormDoneCount(int count) {
    return 'Done ($count)';
  }

  @override
  String get packageFormSearchHint => 'Search worksheets and questions…';

  @override
  String get packageFormBankEmptyTitle => 'The bank is empty';

  @override
  String get packageFormNoMatchTitle => 'Nothing in the bank matches';

  @override
  String get packageFormBankEmptySubtitle =>
      'Scan a worksheet to add the first one.';

  @override
  String get packageFormNoMatchSubtitle => 'Change the search or the filters.';

  @override
  String get packageFormOpenEditSheet => 'Open and edit this worksheet';

  @override
  String get packageFormEditQuestion => 'Edit this question';

  @override
  String get teacherExExercise => 'Exercise';

  @override
  String get teacherExContents => 'Contents';

  @override
  String get teacherExStudents => 'Students';

  @override
  String get teacherExDone => 'Done';

  @override
  String get teacherExNextDue => 'Next due';

  @override
  String get teacherExStatus => 'Status';

  @override
  String get teacherExExportCsv => 'Export CSV';

  @override
  String get teacherExSelected => 'selected';

  @override
  String teacherExBulkPublished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exercises published.',
      one: '1 exercise published.',
    );
    return '$_temp0';
  }

  @override
  String teacherExBulkDraft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exercises set to draft.',
      one: '1 exercise set to draft.',
    );
    return '$_temp0';
  }

  @override
  String teacherExDeleteCountTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count exercises?',
      one: 'Delete 1 exercise?',
    );
    return '$_temp0';
  }

  @override
  String get teacherExDeleteBulkBody =>
      'Students lose these assignments. Their past results stay. This cannot be undone.';

  @override
  String teacherExBulkDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exercises deleted.',
      one: '1 exercise deleted.',
    );
    return '$_temp0';
  }

  @override
  String get teacherExPublish => 'Publish';

  @override
  String get teacherExSetToDraft => 'Set to draft';

  @override
  String get teacherExViewOnly => 'View only';

  @override
  String get teacherExAdminRequired => 'Admin access required';

  @override
  String get teacherExDeleteTitle => 'Delete exercise?';

  @override
  String teacherExDeleteBody(String title) {
    return 'Delete \"$title\"? This cannot be undone.';
  }

  @override
  String get teacherExDeleted => 'Exercise deleted';

  @override
  String teacherExSingleQuestions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count single questions',
      one: '1 single question',
    );
    return '$_temp0';
  }

  @override
  String teacherExSentences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sentences',
      one: '1 sentence',
    );
    return '$_temp0';
  }

  @override
  String get teacherExSearchExercises => 'Search exercises';

  @override
  String get teacherExNewExercise => 'New exercise';

  @override
  String get teacherExFromBank => 'From the question bank';

  @override
  String get teacherExOldFormat => 'Old format, students cannot play it';

  @override
  String get teacherExNone => 'None';

  @override
  String teacherExStudentsFinished(int completed, int total) {
    return '$completed of $total students finished';
  }

  @override
  String get teacherExDue => 'Due';

  @override
  String get teacherExNoExercisesTitle => 'No exercises yet';

  @override
  String get teacherExNoExercisesSubtitle =>
      'An exercise bundles worksheets from the question bank; students see it once it is assigned to them.';

  @override
  String get teacherExNoExercisesSubtitleReadOnly =>
      'An exercise bundles worksheets from the question bank; students see it once it is assigned to them. Exercises are built on web.';

  @override
  String get teacherExPublished => 'Published';

  @override
  String get teacherExDraft => 'Draft';

  @override
  String get teacherExAssign => 'Assign';

  @override
  String get teacherExDraftHidden => 'Draft — not visible to students';

  @override
  String get teacherExNotAssigned => 'Not assigned yet';

  @override
  String teacherExStudentsDone(int completed, int total) {
    return '$completed/$total students done';
  }

  @override
  String teacherExDueLower(String date) {
    return 'due $date';
  }

  @override
  String get routeTitleNewUser => 'New user';

  @override
  String get routeTitleEditUser => 'Edit user';

  @override
  String get routeTitleStudent => 'Student';

  @override
  String get routeTitleNewVoucher => 'New voucher';

  @override
  String get routeTitleEditVoucher => 'Edit voucher';

  @override
  String get routeTitleNewExercise => 'New exercise';

  @override
  String get routeTitleEditExercise => 'Edit exercise';

  @override
  String get routeTitleNewClass => 'New class';

  @override
  String get routeTitleEditClass => 'Edit class';

  @override
  String get routeTitleClassDetails => 'Class details';

  @override
  String get routeTitleQuestionBank => 'Question bank';

  @override
  String get routeTitleLevels => 'Levels';

  @override
  String get routeTitleNewLevel => 'New level';

  @override
  String get routeTitleEditLevel => 'Edit level';

  @override
  String get routeTitleQuizzes => 'Quizzes';

  @override
  String get routeTitleSettings => 'Settings';

  @override
  String get routeTitlePriceList => 'Price list';

  @override
  String get routeTitleAuditLogs => 'Audit logs';

  @override
  String get routeTitleMaterials => 'Materials';

  @override
  String get routeTitleAdmin => 'Admin';

  @override
  String get routeTitleStudentProfile => 'Student profile';

  @override
  String get routeTitleCalendar => 'Calendar';

  @override
  String get routeTitleGrades => 'Grades';

  @override
  String get routeTitleTeacher => 'Teacher';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications yet.';

  @override
  String get teacherExAuthoringUnsupported =>
      'Creating and editing exercises is only available on web. Open Easy Study in a browser on desktop to manage exercises.';

  @override
  String get teacherExAuthoringAdminOnly =>
      'Creating and editing exercises is only available to admins on web.';

  @override
  String get teacherExAuthoringReadOnly =>
      'View only — browse published practice and assign it to students. Creating and editing exercises is done on web.';

  @override
  String get worksheetUploadUnsupported =>
      'Worksheet upload is only available to admins on web. Open Easy Study in a browser on desktop to import worksheets.';

  @override
  String get worksheetStepPrepare => 'Prepare file';

  @override
  String get worksheetStepRead => 'Read file';

  @override
  String get worksheetStepDetect => 'Detect questions';

  @override
  String get worksheetStagePreparing => 'Preparing file…';

  @override
  String get worksheetStageReading => 'Reading your worksheet…';

  @override
  String get worksheetStageDetecting => 'Detecting question type…';

  @override
  String get worksheetStageDone => 'Done';

  @override
  String get cohortNoActivity => 'No activity';

  @override
  String get cohortToday => 'Today';

  @override
  String cohortDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String get cohortNoHomework => 'No homework';

  @override
  String cohortHomeworkOverdueOf(int done, int assigned, int overdue) {
    return '$done/$assigned · $overdue overdue';
  }

  @override
  String cohortHomeworkDoneOf(int done, int assigned) {
    return '$done/$assigned done';
  }

  @override
  String attentionOverdue(String name) {
    return '$name has overdue practice';
  }

  @override
  String attentionStale(String name, int count) {
    return '$name has assigned practice not started (${count}d)';
  }

  @override
  String attentionInactive(String name, int count) {
    return '$name inactive for $count+ days';
  }

  @override
  String attentionNoSessions(String name) {
    return '$name has no class sessions left';
  }

  @override
  String attentionSessionsLeft(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count class sessions',
      one: '1 class session',
    );
    return '$name has $_temp0 left';
  }

  @override
  String activityScored(String name, int score) {
    return '$name scored $score%';
  }

  @override
  String activitySubmitted(int score) {
    return 'Practice submitted · $score%';
  }

  @override
  String get activityExerciseFallback => 'Exercise';

  @override
  String activityLessonCompletedBy(String name) {
    return '$name completed a lesson';
  }

  @override
  String get activityLessonCompleted => 'Lesson completed';

  @override
  String activityLessonFallback(String id) {
    return 'Lesson $id';
  }

  @override
  String activityAssignedTo(String name) {
    return 'Assigned practice to $name';
  }

  @override
  String get activityAssigned => 'Practice assigned';

  @override
  String get activityStudentFallback => 'Student';

  @override
  String activityJoined(String name) {
    return '$name joined a class';
  }

  @override
  String activityAdded(String name) {
    return 'You added $name to a class';
  }

  @override
  String get activityClassConcluded => 'Class concluded';

  @override
  String activityTermAddedFor(String name) {
    return 'Term package added for $name';
  }

  @override
  String get activityTermAdded => 'Term package added';

  @override
  String activityTermSubtitle(int count, String start, String end) {
    return '$count sessions · $start → $end';
  }

  @override
  String get commonNoHskLevel => 'No HSK level';

  @override
  String get exercisePlayExamIntroTitle => 'Before you start';

  @override
  String get exercisePlayOneAttempt =>
      'You get one attempt. Once you submit, you cannot take it again.';

  @override
  String exercisePlayTimeLimit(int minutes) {
    return 'Time limit: $minutes minutes. The clock keeps running if you close the page.';
  }

  @override
  String exercisePlayQuestionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0';
  }

  @override
  String get exercisePlayStart => 'Start';

  @override
  String get exercisePlayAttemptUsedTitle => 'Already submitted';

  @override
  String get exercisePlayAttemptUsedSubtitle =>
      'This exam allows one attempt. Your score is under Progress.';

  @override
  String get exercisePlayLateSubtitle =>
      'Submitted after the time limit, so it was not scored.';

  @override
  String get resultLate => 'Late';

  @override
  String get bankAiScanWorksheet => 'Scan paper with AI';

  @override
  String get bankScanWithoutAi => 'Scan without AI (on this device)';

  @override
  String get aiImportSending => 'Sending the file to the AI reader…';

  @override
  String get aiImportReading => 'The AI is reading the paper (about a minute)…';

  @override
  String aiImportCropping(int n, int total) {
    return 'Cutting out picture $n of $total…';
  }

  @override
  String aiImportSummary(
      String level, int questions, int sections, int pictures, int missing) {
    return 'AI reading · $level · $questions questions in $sections parts · $pictures pictures · $missing without an answer key (listening: add it later with Answer key on the worksheet)';
  }

  @override
  String aiImportFailed(String error) {
    return 'AI reading failed: $error';
  }

  @override
  String get aiImportNothingFound =>
      'The AI reader found no questions in this file.';

  @override
  String get bankSheetListeningAudio => 'Listening recording';

  @override
  String get bankSheetListeningAudioHelp =>
      'One recording for the whole listening part. Students hear it while they answer those questions.';

  @override
  String get bankSheetUploadAudio => 'Upload recording';

  @override
  String get bankSheetReplaceAudio => 'Replace';

  @override
  String get bankSheetRemoveAudio => 'Remove recording';

  @override
  String get bankSheetAudioAttached =>
      'Recording attached. Students get one player for the listening questions.';

  @override
  String get bankSheetAnswerKey => 'Answer key';

  @override
  String get bankSheetAnswerKeyHint =>
      'Type the key as printed: 1 D 2 A 3 C · 11 √ 12 × · 41-45 ECBAD. Numbers follow the order on this worksheet.';

  @override
  String get bankSheetAnswerKeyApply => 'Apply key';

  @override
  String bankSheetAnswerKeyApplied(int n) {
    return 'Answer key applied to $n questions.';
  }

  @override
  String get bankSheetAnswerKeyNone => 'No answers found in the text.';

  @override
  String bankSheetParts(int n) {
    return '$n parts';
  }

  @override
  String get bankEditorChoicePicture => 'Picture for this choice';

  @override
  String get exercisePlayListeningRecording => 'Listening recording';

  @override
  String get exercisePlayQuestionAudio => 'Audio for this question';

  @override
  String get exercisePlayPickPicture => 'Choose the picture';

  @override
  String get exercisePlayHskMarks => 'HSK marks';

  @override
  String get exercisePlayHskListening => 'Listening';

  @override
  String get exercisePlayHskReading => 'Reading';

  @override
  String get exercisePlayHskWriting => 'Writing';

  @override
  String exercisePlayHskTotal(int total, int max, int pass) {
    return 'Total $total of $max · pass mark $pass';
  }

  @override
  String get exercisePlayHskPassed => 'Passed';

  @override
  String get exercisePlayHskNotPassed => 'Not passed yet';

  @override
  String get testsTitle => 'Tests';

  @override
  String get testsSkillListening => 'Listening';

  @override
  String get testsSkillReading => 'Reading';

  @override
  String get testsSkillWriting => 'Writing';

  @override
  String get testsSkillSpeaking => 'Speaking';

  @override
  String get testsErrorBadToken =>
      'This token is not valid. Check it with your teacher.';

  @override
  String get testsErrorTokenBlocked =>
      'Too many wrong tokens. Wait a few minutes and try again.';

  @override
  String get testsErrorJoinClosed =>
      'The time to join has ended. Ask your teacher for a new token.';

  @override
  String get testsErrorAlreadyAttempted =>
      'You have already sat this test. Each code can be taken once.';

  @override
  String get testsErrorPartClosed => 'This part is already closed.';

  @override
  String get testsErrorReviewSessionOpen =>
      'The review opens when your teacher ends the session.';

  @override
  String get testsErrorReviewNotFinished => 'Finish the test first.';

  @override
  String get testsErrorReasonRequired => 'Write a reason.';

  @override
  String testsErrorNoAnswers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'This paper cannot be used yet: $count questions have no answer. Open the worksheet in the question bank and add them.',
      one:
          'This paper cannot be used yet: 1 question has no answer. Open the worksheet in the question bank and add it.',
    );
    return '$_temp0';
  }

  @override
  String get testsErrorGeneric => 'Something went wrong. Try again.';

  @override
  String get testsHskSimulationInTests =>
      'HSK simulations are taken in Tests: ask your teacher for a token.';

  @override
  String get testsAddPart => 'Add part';

  @override
  String get testsRemovePart => 'Remove part';

  @override
  String get testsPassMark => 'Pass mark';

  @override
  String testsTotalsLine(int max, int minutes) {
    return 'Max $max · $minutes minutes';
  }

  @override
  String testsPartNumber(int n) {
    return 'Part $n';
  }

  @override
  String get testsQuestions => 'Questions';

  @override
  String get testsMinutes => 'Minutes';

  @override
  String get testsMaxMark => 'Marks';

  @override
  String testsFoundMatch(int found) {
    return 'The worksheet has $found questions for this part.';
  }

  @override
  String testsFoundMismatch(int expected, int found) {
    return 'Expected $expected, the worksheet has $found.';
  }

  @override
  String get testsFormatsTitle => 'Test formats';

  @override
  String get testsLoadStandardFormats => 'Load standard formats';

  @override
  String testsFormatsAdded(int count) {
    return '$count formats added.';
  }

  @override
  String get testsFormatsNothingAdded =>
      'Every standard format is already there. Nothing changed.';

  @override
  String get testsFormatsEmptyTitle => 'No formats yet';

  @override
  String get testsFormatsEmptySubtitle =>
      'Load the standard formats, then edit them against your papers.';

  @override
  String get testsDraft => 'draft';

  @override
  String testsMaxPassLine(int max, int pass) {
    return 'Max $max · pass $pass';
  }

  @override
  String get testsDraftSwitch => 'Draft (not confirmed from a paper)';

  @override
  String get testsDraftSwitchHint =>
      'Switch off once the timing matches a real paper.';

  @override
  String get testsSave => 'Save';

  @override
  String get testsCodesTitle => 'Test codes';

  @override
  String get testsNewCode => 'New test code';

  @override
  String get testsEditCode => 'Edit test code';

  @override
  String get testsCreateCode => 'Create test code';

  @override
  String get testsCodesEmptyTitle => 'No test codes yet';

  @override
  String get testsCodesEmptySubtitle =>
      'Scan a paper into the question bank, then make a code from the worksheet.';

  @override
  String testsMinutesTotal(int minutes) {
    return '$minutes min';
  }

  @override
  String get testsInactive => 'Inactive';

  @override
  String get testsCodeSaved => 'Test code saved.';

  @override
  String testsCodeDuplicate(String code) {
    return 'The code $code already exists.';
  }

  @override
  String get testsWorksheet => 'Worksheet (question bank)';

  @override
  String get testsCode => 'Test code';

  @override
  String get testsCodeHint =>
      'Letters and digits as printed on the paper, e.g. H31005';

  @override
  String get testsFormat => 'Format';

  @override
  String get testsReleaseYear => 'Release year';

  @override
  String get testsNoFormatsYet =>
      'No formats yet: load the standard formats first (Tests → Test formats).';

  @override
  String get testsTimingTitle => 'Timing and marks of this code';

  @override
  String get testsTimingHint =>
      'Copied from the format. Correct it against the paper\'s cover page.';

  @override
  String get testsCountWarning =>
      'The worksheet and the format do not have the same number of questions in every part. You can still save.';

  @override
  String get testsActive => 'Active (can be opened in a session)';

  @override
  String get testsCountsForPromotion => 'Counts for promotion';

  @override
  String get testsOpenSession => 'Open session';

  @override
  String get testsResultsTitle => 'Test results';

  @override
  String get testsSessionsTitle => 'Sessions';

  @override
  String get testsSessionsEmptyTitle => 'No sessions yet';

  @override
  String get testsSessionsEmptySubtitle =>
      'Open a session to give your students a token.';

  @override
  String get testsSessionOpen => 'open';

  @override
  String get testsSessionClosed => 'Session closed';

  @override
  String get testsNoActiveCodes =>
      'There is no active test code yet. An admin creates codes in Tests → Test codes.';

  @override
  String get testsPartClocks => 'A clock per part';

  @override
  String get testsPartClocksOn =>
      'Each part has its own clock; the recording plays once; no way back to a closed part.';

  @override
  String get testsPartClocksOff =>
      'One clock for the whole paper; students move freely between parts and may replay the recording; one submit at the end.';

  @override
  String get testsOpen => 'Open';

  @override
  String get testsSupervisionTitle => 'Supervision';

  @override
  String get testsEndForEveryone => 'End test for everyone';

  @override
  String get testsEndForEveryoneConfirm =>
      'Every student still sitting is finished now. Their app first sends what they have typed (about 15 seconds); anything not sent counts as empty. This cannot be undone.';

  @override
  String testsEnded(int count) {
    return 'Session closed · $count tests finished.';
  }

  @override
  String testsJoinCountdown(String time) {
    return 'Students can join for $time';
  }

  @override
  String get testsJoinClosed =>
      'Joining is closed. Give a new token to let someone in.';

  @override
  String get testsNewToken => 'New token';

  @override
  String testsStudentsCount(int count) {
    return 'Students ($count)';
  }

  @override
  String get testsNoStudentsYetTitle => 'Nobody has joined yet';

  @override
  String get testsNoStudentsYetSubtitle =>
      'Students type the token in their Tests page.';

  @override
  String get testsStatusFinished => 'finished';

  @override
  String get testsStatusSitting => 'sitting';

  @override
  String testsPartOf(int n, int total) {
    return 'Part $n of $total';
  }

  @override
  String get testsWholePaper => 'Whole paper';

  @override
  String testsLeftPageCount(int count) {
    return 'Left the page: $count';
  }

  @override
  String get testsCardTitle => 'Result card';

  @override
  String get testsCardName => 'Name';

  @override
  String get testsCardChineseName => 'Chinese name';

  @override
  String get testsCardExamType => 'Test';

  @override
  String get testsCardTestCode => 'Test code';

  @override
  String get testsCardResultNumber => 'Result number';

  @override
  String get testsCardDate => 'Date';

  @override
  String get testsCardSupervisor => 'Supervising teacher';

  @override
  String get testsCardTotal => 'Total';

  @override
  String get testsCardOutcome => 'Result';

  @override
  String testsCardPassMark(int pass) {
    return 'Pass mark $pass';
  }

  @override
  String get testsPassed => 'Passed';

  @override
  String get testsNotPassed => 'Not passed';

  @override
  String get testsInvalid => 'Not valid';

  @override
  String get testsAllCodes => 'All codes';

  @override
  String get testsResultsEmptyTitle => 'No results yet';

  @override
  String get testsResultsEmptySubtitle =>
      'Results appear when students finish a supervised test.';

  @override
  String get testsMarkInvalid => 'Mark invalid';

  @override
  String get testsMarkValid => 'Mark valid';

  @override
  String get testsInvalidReason => 'Reason';

  @override
  String get testsPrintPdf => 'Print / PDF';

  @override
  String get testsResultNotFound => 'Result not found.';

  @override
  String get testsOpenReview => 'Review answers';

  @override
  String get testsCouldNotOpen => 'The test could not be opened';

  @override
  String get testsFinishTitle => 'Finish the test?';

  @override
  String get testsFinishBody =>
      'Your answers are sent and the test is closed. You cannot change them afterwards.';

  @override
  String get testsNextPartTitle => 'Go to the next part?';

  @override
  String get testsNextPartBody =>
      'This part is closed and sent. There is no way back to it.';

  @override
  String get testsFinish => 'Finish test';

  @override
  String get testsNextPart => 'Next part';

  @override
  String testsQuestionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0';
  }

  @override
  String get testsRulesTitle => 'Rules';

  @override
  String get testsRulePartClocks =>
      'Each part has its own clock. When it reaches zero, the part is sent by itself.';

  @override
  String get testsRuleOneClock =>
      'One clock for the whole paper. When it reaches zero, your answers are sent.';

  @override
  String get testsRuleRecording =>
      'The listening recording starts with the part and plays once. It cannot be paused or replayed.';

  @override
  String get testsRuleNoBack => 'A part you have sent cannot be opened again.';

  @override
  String get testsRuleLeaving =>
      'Leaving this page or window is recorded and shown to your teacher.';

  @override
  String get testsRuleOnce => 'Each test code can be taken once.';

  @override
  String get testsStart => 'Start the test';

  @override
  String get testsLeftNotice =>
      'You left the test page. This was recorded and your teacher can see it.';

  @override
  String get testsPartEmptyTitle => 'No questions in this part';

  @override
  String get testsPartEmptySubtitle => 'Go on to the next part.';

  @override
  String get testsWaitForRecording => 'Wait until the recording has finished.';

  @override
  String get testsRecordingDone => 'Recording finished';

  @override
  String get testsContinueRecording => 'Continue recording';

  @override
  String testsClipPlaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plays left',
      one: '1 play left',
      zero: 'No plays left',
    );
    return '$_temp0';
  }

  @override
  String get testsEnterToken => 'Enter token';

  @override
  String get testsEnterTokenHint =>
      'Type the 6-character token your teacher shows.';

  @override
  String get testsGo => 'Go';

  @override
  String testsContinueTest(String code) {
    return 'Continue test $code';
  }

  @override
  String get testsMyResults => 'My results';

  @override
  String get testsMyResultsEmptyTitle => 'No results yet';

  @override
  String get testsMyResultsEmptySubtitle =>
      'Your supervised tests appear here.';

  @override
  String get testsReviewTitle => 'Review';

  @override
  String get testsReviewNotYet => 'Review not open yet';

  @override
  String get testsYourAnswer => 'Your answer';

  @override
  String get testsKey => 'Answer';

  @override
  String get paperScan => 'Scan paper';

  @override
  String get paperOpening => 'Opening the paper…';

  @override
  String paperReadingPage(int page, int count) {
    return 'Reading page $page of $count';
  }

  @override
  String paperReadFailed(String error) {
    return 'The paper could not be read: $error';
  }

  @override
  String get paperNothingFound => 'No questions were found in this file.';

  @override
  String get paperReadAsWorksheet =>
      'This is not an HSK paper: reading it as a worksheet.';

  @override
  String get paperFormOpen => 'Open answer (a teacher marks it)';

  @override
  String get paperFormFillBlanks => 'Fill in the blanks';

  @override
  String paperBlankAnswers(int count) {
    return 'Answers, one line per blank ($count blanks)';
  }

  @override
  String get paperBlankAnswersHint =>
      'In the order of the blanks. Two right answers for one blank: write them on one line as a/b.';

  @override
  String get exerciseTypeFillBlanks => 'Fill in the blanks (填空)';

  @override
  String playBlankHint(int n) {
    return 'Blank $n';
  }

  @override
  String get bankEditorBlankAnswers => 'Answers, one line per blank';

  @override
  String get bankEditorBlankAnswersHelper =>
      'Write ____ in the sentence for each blank; here the answers in the same order (a/b = either is right).';

  @override
  String get bankEditorNeedBlanks =>
      'Write ____ in the sentence for each blank.';

  @override
  String bankEditorBlankCountMismatch(int count) {
    return 'The sentence has $count blanks: give one answer per blank.';
  }

  @override
  String get paperContextTitle => 'Lesson text for the students';

  @override
  String get paperContextEmpty =>
      'No textbook text was found. Type or paste it here, or leave it empty.';

  @override
  String paperContextLines(int count) {
    return '$count lines · open to correct';
  }

  @override
  String get paperContextHint =>
      'The textbook dialogues and new words. Students can open this text while they answer. Correct what the reader got wrong before saving.';

  @override
  String get exercisePlayLessonText => 'Lesson text';

  @override
  String get bankContextTitle => 'Lesson text';

  @override
  String get bankContextNone =>
      'No lesson text. Students only see the questions.';

  @override
  String get bankContextEdit => 'Edit lesson text';

  @override
  String get bankContextSaved => 'Lesson text saved.';

  @override
  String paperProofreadTitle(String code) {
    return 'Check the reading · $code';
  }

  @override
  String get paperSaveWorksheet => 'Save worksheet';

  @override
  String get paperUnsavableTitle => 'Some questions cannot be saved yet';

  @override
  String paperUnsavableBody(String numbers) {
    return 'These numbers are not complete and would be left out: $numbers. Check them first, or save without them.';
  }

  @override
  String get paperKeepChecking => 'Keep checking';

  @override
  String get paperSaveAnyway => 'Save anyway';

  @override
  String paperUploadingPicture(int done, int total) {
    return 'Picture $done of $total';
  }

  @override
  String paperUnplaced(String numbers) {
    return 'Not found on any page: $numbers. Use Only to check to see them.';
  }

  @override
  String get paperNothingOnPage => 'No questions were read from this page.';

  @override
  String paperCountOf(String skill, int count, int expected) {
    return '$skill $count of $expected';
  }

  @override
  String paperToCheck(int count) {
    return 'To check: $count';
  }

  @override
  String paperNotRead(String numbers) {
    return 'Not read: $numbers';
  }

  @override
  String paperPageShort(int page) {
    return 'p. $page';
  }

  @override
  String get paperFormPicture => 'Picture choice';

  @override
  String get paperFormTrueFalse => '★ true / false';

  @override
  String get paperFormChoice => 'Choices';

  @override
  String get paperFormMatching => 'Match a sentence';

  @override
  String get paperFormWordBank => 'Word bank';

  @override
  String get paperFormReorder => 'Word order';

  @override
  String get paperFormPinyinChar => 'Character for pinyin';

  @override
  String get paperFormSentenceWithWord => 'Sentence with a word';

  @override
  String get paperFlagMissing => 'not read: type it';

  @override
  String get paperFlagUnsure => 'number misread';

  @override
  String get paperFlagOptions => 'a choice is missing';

  @override
  String get paperFlagIncomplete => 'incomplete';

  @override
  String get paperLooksRight => 'Looks right';

  @override
  String paperPictures(int count, int page) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pictures',
      one: '1 picture',
    );
    return '$_temp0 (page $page)';
  }

  @override
  String get paperEditBoxes => 'Picture boxes';

  @override
  String paperEditBoxesTitle(int page) {
    return 'Picture boxes · page $page';
  }

  @override
  String get paperEditBoxesHint =>
      'Drag on the page to draw a box. Tap a box to select it; drawing then replaces it. Letters follow the reading order.';

  @override
  String get paperDeleteBox => 'Delete box';

  @override
  String paperUseBoxes(int count) {
    return 'Use $count boxes';
  }

  @override
  String get paperPrompt => 'Question';

  @override
  String get paperOptions => 'Choices';

  @override
  String get paperOptionsHint => 'One per line, in letter order (A, B, C…).';

  @override
  String get paperSegments => 'Words to order';

  @override
  String get paperSegmentsHint => 'Separate the words with /';

  @override
  String get paperPinyin => 'Pinyin';

  @override
  String get paperPinyinHint =>
      'Tap the tone of each syllable, or type the number after it (guan1 becomes guān).';

  @override
  String get paperKeyword => 'Word to use';

  @override
  String paperSaved(
      int count, int untouched, int total, int minutes, int seconds) {
    return '$count questions saved · $untouched of $total needed no correction · checked in $minutes min · read in $seconds s';
  }

  @override
  String get paperKeyNowTitle => 'Enter the answer key now?';

  @override
  String get paperKeyNowBody =>
      'The paper prints no key. Type it once (choices and the writing answers) and the worksheet is ready for a test code.';

  @override
  String get paperLater => 'Later';

  @override
  String get paperAnswerKeyWrittenHint =>
      'Writing: “71 the sentence” orders that question\'s words; put / between two right orders. “76 长” sets the character.';

  @override
  String paperAnswerKeyNotMatched(String numbers) {
    return 'These sentences do not use exactly the question\'s words: $numbers.';
  }

  @override
  String get paperUploadingRecording => 'Uploading the recording…';

  @override
  String get paperTranscript => 'Transcript';

  @override
  String get paperTranscriptAdd => 'Add transcript';

  @override
  String get paperTranscriptEdit => 'Edit transcript';

  @override
  String get paperTranscriptNone =>
      'No transcript yet. Students see it in their review after the session.';

  @override
  String get paperTranscriptHint =>
      'Write it from the recording, type or paste it, or read the official listening script (PDF or picture). Students see it only in their review after the session.';

  @override
  String get paperTranscriptReadFile => 'Read from a file';

  @override
  String get paperTranscriptSaved => 'Transcript saved.';

  @override
  String get paperFlagGarbled => 'a choice looks misread';

  @override
  String get paperFlagGap => 'no gap for the pinyin';

  @override
  String get paperFlagForm => 'form differs from its block';

  @override
  String get paperFlagMarks => 'stray marks';

  @override
  String paperFlagLevel(int level, String characters) {
    return 'above HSK $level: $characters';
  }

  @override
  String get paperFlagTones => 'type the tone marks';

  @override
  String get paperFlagSplit => 'check the word split';

  @override
  String get exerciseTypeTypePinyin => 'Type the pinyin (写拼音)';

  @override
  String get exerciseTypeEssay => 'Free writing (写作)';

  @override
  String bankTextPinyinKeys(String answers) {
    return 'Pinyin: $answers';
  }

  @override
  String bankTextKeywords(String words) {
    return 'Words to use: $words';
  }

  @override
  String get bankEditorPinyinWord => 'Hanzi to write in pinyin';

  @override
  String get bankEditorPinyinWordHelper =>
      'The student sees this and types its pinyin.';

  @override
  String get bankEditorAcceptedPinyin => 'Accepted pinyin';

  @override
  String get bankEditorAcceptedPinyinHelper =>
      'One per line, with tone marks or numbers (nǐ hǎo or ni3 hao3). Right letters with a wrong or missing tone get half and go to the teacher.';

  @override
  String get bankEditorEssayTask => 'Writing task';

  @override
  String get bankEditorEssayKeywords => 'Words to use';

  @override
  String get bankEditorEssayKeywordsHelper =>
      'Separate with commas. The teacher sees which ones the answer uses.';

  @override
  String get bankEditorEssaySource => 'Text to read first (optional)';

  @override
  String get bankEditorEssaySourceHelper =>
      'Shown at the start for the minutes below, then hidden (HSK 6).';

  @override
  String get bankEditorEssaySourceMinutes => 'Minutes the text is shown';

  @override
  String get playEssayUseWords => 'Use these words:';

  @override
  String get playEssaySourceShown =>
      'Read this text. It hides after the set time.';

  @override
  String get playEssaySourceHidden =>
      'The text is hidden now. Write from memory.';

  @override
  String get playEssayHint => 'Write here…';

  @override
  String playEssayCount(int count) {
    return '$count characters';
  }

  @override
  String get playPinyinPrompt => 'Write the pinyin of:';

  @override
  String get playPinyinHelper =>
      'Tone marks or tone numbers both count. Without tones you get half.';

  @override
  String get playWaitingForTeacher => 'Waiting for your teacher\'s marking';

  @override
  String get playHalfWaiting =>
      'Half marks for now; your teacher will check it';

  @override
  String playPartRight(int percent) {
    return '$percent% of the blanks right';
  }

  @override
  String get playPendingSubtitle =>
      'Some answers wait for your teacher. The score can still change.';

  @override
  String get testsPendingMarking => 'Waiting for marking';

  @override
  String get markingTitle => 'Marking';

  @override
  String get markingEmptyTitle => 'Nothing to mark';

  @override
  String get markingEmptySubtitle =>
      'Typed answers that are nearly right and free writing appear here.';

  @override
  String get markingIntro =>
      'Open an answer to mark it. The student\'s score is updated and they are told when nothing is left to mark.';

  @override
  String get markingReasonOneCharacter => 'one character off';

  @override
  String get markingReasonTone => 'tone wrong or missing';

  @override
  String get markingReasonFreeWriting => 'free writing';

  @override
  String get markingQuestion => 'Question';

  @override
  String get markingAnswer => 'Student\'s answer';

  @override
  String markingKeys(String keys) {
    return 'Key: $keys';
  }

  @override
  String markingKeywordsFound(int found, int total) {
    return '$found of $total required words used';
  }

  @override
  String markingMachineGave(String points, String max) {
    return 'The machine gave $points / $max.';
  }

  @override
  String get markingFull => 'Full marks';

  @override
  String get markingKeepHalf => 'Keep half';

  @override
  String get markingZero => 'Zero';

  @override
  String get markingGrammar => 'Grammar';

  @override
  String get markingVocabulary => 'Vocabulary';

  @override
  String get markingContent => 'Content';

  @override
  String markingRubricTotal(int total, String points, String max) {
    return 'Rubric $total / 100 = $points of $max points';
  }

  @override
  String get markingSave => 'Save mark';

  @override
  String get markingSaved => 'Mark saved.';

  @override
  String get testsScanToJoin => 'Students can scan this to join';

  @override
  String get testsResetAttempt => 'Reset attempt';

  @override
  String testsResetAttemptBody(String student, String code) {
    return 'This deletes $student\'s answers and result of $code, so they can sit it again. Use it after a power cut or a broken device. The audit log keeps a record.';
  }

  @override
  String get testsResetReason => 'Reason';

  @override
  String get testsResetDone =>
      'Attempt reset. The student can sit the code again.';

  @override
  String testsMarkedPoints(String points, String max) {
    return 'Your teacher gave $points of $max points';
  }

  @override
  String get bankSheetDownloadText => 'Download text';

  @override
  String bankSheetTextDownloaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions saved as a truth file.',
      one: '1 question saved as a truth file.',
    );
    return '$_temp0';
  }

  @override
  String get paperRecordTitle => 'Proofreading record';

  @override
  String paperRecordLine(
      int slots, int flagged, int changed, int untouched, String minutes) {
    return '$slots questions · $flagged flagged by the reader · $changed changed by the admin ($untouched kept as read) · $minutes min proofreading';
  }

  @override
  String paperRecordRead(String engine, int seconds) {
    return 'Read by $engine in $seconds s';
  }

  @override
  String get paperCompareTruth => 'Compare with a truth file';

  @override
  String paperCompareSummary(
      int right, int total, int flagged, int wrongNotFlagged, int seconds) {
    return '$right of $total right as read · $flagged flagged · $wrongNotFlagged wrong and not flagged · read in $seconds s';
  }

  @override
  String paperCompareWrong(String numbers) {
    return 'Not right as read (! = not flagged): $numbers';
  }

  @override
  String paperCompareFailed(String error) {
    return 'Could not compare: $error';
  }

  @override
  String get leaderboardShort => 'Leaderboard';

  @override
  String leaderboardTitle(String code) {
    return 'Leaderboard · $code';
  }

  @override
  String get leaderboardLockedTitle => 'Not open for you';

  @override
  String get leaderboardLockedSubtitle =>
      'A code\'s leaderboard opens after you have sat that code.';

  @override
  String get leaderboardEmptyTitle => 'No results on the board yet';

  @override
  String get leaderboardEmptySubtitle =>
      'Final, valid results appear here. Results waiting for marking come when they are marked.';

  @override
  String get leaderboardIntroStaff =>
      'Highest total first; with equal totals, the faster student first. Invalid and pending results are not on the board.';

  @override
  String get leaderboardIntroStudent =>
      'Highest total first; with equal totals, the faster student first. Your row is highlighted.';

  @override
  String leaderboardYou(String name) {
    return '$name (you)';
  }

  @override
  String leaderboardRankOf(int rank, int total) {
    return 'Rank $rank of $total';
  }

  @override
  String get promotionTitle => 'Promotion';

  @override
  String promotionRule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'A student is recommended after passing $count different codes at their level.',
      one: 'A student is recommended after passing 1 code at their level.',
    );
    return '$_temp0';
  }

  @override
  String get promotionChange => 'Change';

  @override
  String get promotionMinCodesTitle => 'Codes needed for promotion';

  @override
  String promotionMinCodesValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count codes',
      one: '1 code',
    );
    return '$_temp0';
  }

  @override
  String get promotionEmptyTitle => 'No one is waiting';

  @override
  String get promotionEmptySubtitle =>
      'When a student passes enough codes at their level, they appear here.';

  @override
  String promotionCodesPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count codes passed',
      one: '1 code passed',
    );
    return '$_temp0';
  }

  @override
  String promotionApprove(String level) {
    return 'Approve: $level';
  }

  @override
  String promotionApproved(String level) {
    return 'Approved. The student is now $level.';
  }

  @override
  String get promotionDecline => 'Decline';

  @override
  String get promotionDeclineTitle => 'Decline the promotion';

  @override
  String get promotionDeclineReason => 'Reason (the student keeps their level)';

  @override
  String get promotionDeclined => 'Declined.';

  @override
  String promotionProgress(int count, int min) {
    return '$count of $min codes passed';
  }

  @override
  String promotionTowards(String level) {
    return 'Toward $level. Each code counts once; it must be passed, valid and final.';
  }

  @override
  String promotionWaitingForAdmin(String level) {
    return 'Enough codes passed: waiting for the admin to confirm $level.';
  }

  @override
  String get promotionTopLevel => 'HSK 6 is the highest level.';

  @override
  String get promotionErrNotWaiting =>
      'This recommendation was already decided or withdrawn.';

  @override
  String get promotionErrLevelChanged =>
      'The student\'s level has changed since this recommendation.';

  @override
  String get levelGroupBeginner => 'Beginner';

  @override
  String get levelGroupIntermediate => 'Intermediate';

  @override
  String get levelGroupAdvance => 'Advance';

  @override
  String promotionNotYetStudent(String next) {
    return 'Not moved up to $next yet. Your teacher will talk with you about the next step.';
  }

  @override
  String get placementTestLabel => 'Placement test';

  @override
  String get placementSessionLabel => 'Placement session';

  @override
  String get placementRuleNoReview =>
      'You see your marks at the end. The questions are not shown again.';

  @override
  String get placementErrNotApproved =>
      'Your registration is waiting for the admin\'s approval.';

  @override
  String get placementErrBadKey =>
      'This test link is no longer valid. Ask your teacher for a new token.';

  @override
  String get placementErrVisitorDetails =>
      'Type your name and a WhatsApp number (8 to 15 digits).';

  @override
  String get placementErrNotPlacement =>
      'This token is not for a placement test.';

  @override
  String get placementErrBadResultCode =>
      'This result code is not valid. It has 6 letters and digits.';

  @override
  String get placementErrClaimed =>
      'This result code was already used by another student.';

  @override
  String get placementErrTokenShort => 'The token has 6 letters and digits.';

  @override
  String get approvalErrNotPending => 'This registration is already decided.';

  @override
  String get approvalErrTeacher => 'Pick an active teacher.';

  @override
  String get approvalErrLevel => 'Pick a starting level.';

  @override
  String get registerStartLevelTitle => 'Where do you start?';

  @override
  String get registerChoiceHsk1 => 'Start from HSK 1';

  @override
  String get registerChoiceHsk1Help =>
      'For beginners. The admin approves you at HSK 1.';

  @override
  String get registerChoiceTest => 'Take a placement test';

  @override
  String get registerChoiceTestHelp =>
      'You already know some Mandarin. A short test finds your level.';

  @override
  String get registerTargetLevel => 'Level you aim for';

  @override
  String get registerTargetLevelRequired => 'Pick the level you aim for.';

  @override
  String get registerResultCodeLabel => 'Placement result code (optional)';

  @override
  String get registerResultCodeHelper =>
      'From a placement test you took at the centre. Press Check.';

  @override
  String get registerResultCodeCheck => 'Check';

  @override
  String get registerResultCodeCheckFirst =>
      'Press Check next to the result code first.';

  @override
  String placementSummaryLine(String level, int total, int max) {
    return '$level paper: $total of $max';
  }

  @override
  String get placementPassed => 'Passed';

  @override
  String get placementNotPassed => 'Not passed';

  @override
  String placementRecommended(String level) {
    return 'Recommended level: $level';
  }

  @override
  String get teacherLinkCodeOptionalLabel => 'Teacher\'s link code (optional)';

  @override
  String get teacherLinkCodeOptionalHelper =>
      'Leave it empty if you have none: the admin chooses your teacher.';

  @override
  String get waitingTitle => 'Waiting for approval';

  @override
  String get waitingSubtitle =>
      'Your account is made. The admin checks it and sets your level.';

  @override
  String get waitingRejectedTitle => 'Registration not approved';

  @override
  String get waitingRejectedSubtitle =>
      'The admin did not approve this registration. Contact the centre.';

  @override
  String get waitingYourChoice => 'Your choice:';

  @override
  String waitingChoiceTest(String target) {
    return 'Placement test, aiming for $target';
  }

  @override
  String waitingResultCode(String code) {
    return 'Result code $code';
  }

  @override
  String get waitingForAdmin =>
      'Waiting for the admin. This page opens the app by itself once you are approved.';

  @override
  String get waitingReason => 'Reason:';

  @override
  String get contactNeedHelp => 'Need help? WhatsApp us';

  @override
  String get approvalChip => 'Approval';

  @override
  String get approvalTitle => 'Registrations to approve';

  @override
  String get approvalIntro =>
      'New students wait here. Pick their starting level, then approve or reject.';

  @override
  String get approvalEmpty => 'No registration is waiting.';

  @override
  String approvalRejectedList(int count) {
    return 'Rejected ($count)';
  }

  @override
  String get approvalTeacher => 'Teacher';

  @override
  String get approvalStartLevel => 'Starting level';

  @override
  String get approvalApprove => 'Approve';

  @override
  String get approvalReject => 'Reject';

  @override
  String approvalApproved(String name, String level) {
    return '$name approved at $level.';
  }

  @override
  String get approvalRejected => 'Registration rejected.';

  @override
  String approvalRejectTitle(String name) {
    return 'Reject $name?';
  }

  @override
  String get approvalRejectReason => 'Reason (the student sees it)';

  @override
  String approvalRejectedBecause(String reason) {
    return 'Rejected: $reason';
  }

  @override
  String get placementScanToJoin => 'Visitors scan to open the placement test';

  @override
  String placementVisitorRow(String name) {
    return 'Visitor · $name';
  }

  @override
  String get placementSessionTick => 'Placement session';

  @override
  String get placementSessionTickHelp =>
      'Results stay off the leaderboard and the promotion count.';

  @override
  String get placementCodeTick => 'Placement code';

  @override
  String get placementCodeTickHelp =>
      'Visitors may sit it from the landing page. It never counts toward promotion.';

  @override
  String get placementPaperPassed => 'Placement paper passed';

  @override
  String get placementPaperFailed => 'Placement paper not passed';

  @override
  String placementStudentWaiting(String level) {
    return 'Waiting for the admin (recommended: $level).';
  }

  @override
  String placementStudentApproved(String level) {
    return 'You start at $level.';
  }

  @override
  String get placementStudentDeclined =>
      'Your teacher will talk with you about your level.';

  @override
  String get placementHomeTitle => 'Find your level';

  @override
  String get placementHomeIntro =>
      'Sit a short placement test at the centre. Your teacher gives you a token. At the end you see your marks and get a result code to register with.';

  @override
  String get placementResumeBody =>
      'You have a placement test in progress in this tab.';

  @override
  String get placementResume => 'Continue';

  @override
  String get placementMenuEmpty => 'No placement test is open right now.';

  @override
  String get placementFormTitle => 'Start with your token';

  @override
  String get placementToken => 'Token';

  @override
  String get placementName => 'Your name';

  @override
  String get placementWhatsapp => 'WhatsApp number';

  @override
  String get placementKeptNote =>
      'Your name and number are kept by the centre for your registration.';

  @override
  String get placementContinue => 'Continue';

  @override
  String get placementNoResult => 'No result in this tab.';

  @override
  String get placementResultTitle => 'Your placement result';

  @override
  String get placementTotal => 'Total';

  @override
  String get placementYourCode => 'Your result code';

  @override
  String get placementCodeHelp =>
      'Type it when you register, or show it at the centre.';

  @override
  String get placementCopied => 'Result code copied.';

  @override
  String get placementRegisterNow => 'Register now';

  @override
  String get roomsTitle => 'Rooms';

  @override
  String get roomsLabel => 'Room';

  @override
  String get roomsHint => 'The rooms the class form offers.';

  @override
  String get roomsName => 'Room name';

  @override
  String get roomsAdd => 'Add room';

  @override
  String get roomsRename => 'Rename';

  @override
  String get roomsRemove => 'Remove';

  @override
  String get roomsSave => 'Save';

  @override
  String get teacherLevelsTitle => 'Levels taught';

  @override
  String get teacherLevelsHint =>
      'The levels this teacher teaches (used by the weekly timetable).';

  @override
  String get teacherLevelsNone => 'The admin has not set your levels yet.';

  @override
  String get progressReportTitle => 'Progress report';

  @override
  String get progressReportTab => 'Report';

  @override
  String get progressPrint => 'Print report';

  @override
  String progressPrintFailed(String error) {
    return 'Could not make the PDF: $error';
  }

  @override
  String get progressReportUnavailable => 'This report cannot be opened.';

  @override
  String get progressReportEmptyTitle => 'No report yet';

  @override
  String get progressReportEmptySubtitle =>
      'The report fills in after the first practice, class or test.';

  @override
  String get progressStatusGood => 'Good progress';

  @override
  String get progressStatusAttention => 'Needs attention';

  @override
  String get progressStatusFollowUp => 'Needs follow-up';

  @override
  String progressCodesToward(int count, int min, String next) {
    return '$count of $min codes passed toward $next';
  }

  @override
  String get progressKpiAttendance => 'Attendance (30 days)';

  @override
  String progressKpiAttendanceNote(int hadir, int alpa, int izin) {
    return 'Present $hadir · absent $alpa · excused $izin';
  }

  @override
  String get progressKpiPractice => 'Practice average (14 days)';

  @override
  String progressKpiPracticeNote(int n) {
    return '$n attempts';
  }

  @override
  String progressKpiPracticeChange(String change) {
    return '$change against the 14 days before';
  }

  @override
  String get progressKpiTests => 'Tests passed at this level';

  @override
  String progressKpiTestsNote(String level) {
    return 'Codes passed at $level';
  }

  @override
  String get progressKpiVoucher => 'Voucher sessions left';

  @override
  String progressKpiVoucherNote(int days) {
    return '$days days to the deadline';
  }

  @override
  String get progressKpiNoVoucher => 'No active voucher';

  @override
  String get progressWarnings => 'Warnings';

  @override
  String get progressWarn1 => 'Attendance';

  @override
  String get progressWarn2 => 'Score drop';

  @override
  String get progressWarn3 => 'Inactive';

  @override
  String get progressWarn4 => 'Voucher';

  @override
  String get progressWarn5 => 'Tests failed';

  @override
  String get progressWarn1Rule => 'Attendance under 75% in the last 30 days.';

  @override
  String get progressWarn2Rule =>
      'Practice average under 60 in the last 2 weeks, or 10 points lower than before.';

  @override
  String get progressWarn3Rule => 'No practice for 14 days.';

  @override
  String get progressWarn4Rule =>
      '2 or fewer sessions left, or the voucher ends within 7 days.';

  @override
  String get progressWarn5Rule => 'The last two tests were not passed.';

  @override
  String get progressPracticeChart => 'Weekly practice (last 12 weeks)';

  @override
  String get progressPracticeEmpty => 'No practice in the last 12 weeks.';

  @override
  String progressAttempts(int n) {
    return '$n attempts';
  }

  @override
  String get progressSkills => 'Average per skill (90 days)';

  @override
  String get progressSkillsEmpty =>
      'No practice with a skill tag in the last 90 days.';

  @override
  String get progressTeacherNote => 'Teacher\'s note';

  @override
  String get progressNoteEmpty => 'No note yet.';

  @override
  String get progressAddNote => 'Add note';

  @override
  String get progressEditNote => 'Edit note';

  @override
  String get progressNoteHint => 'What should the student and the parent know?';

  @override
  String get progressTestHistory => 'Test history';

  @override
  String get progressTestsEmpty => 'No test yet.';

  @override
  String progressRank(int rank, int size) {
    return 'Rank $rank of $size';
  }

  @override
  String get progressTagInvalid => 'Invalid';

  @override
  String get progressAttendance => 'Attendance (last 10)';

  @override
  String get progressAttendanceEmpty => 'No attendance recorded yet.';

  @override
  String get progressLevelHistory => 'Level history';

  @override
  String get progressLevelHistoryEmpty => 'No level change yet.';

  @override
  String progressAttentionTitle(int n) {
    return 'Students needing attention ($n)';
  }

  @override
  String get progressAttentionEmpty => 'Every student is on track.';

  @override
  String get progressFilterAll => 'All';

  @override
  String progressShowAll(int n) {
    return 'Show all $n';
  }

  @override
  String get progressRebuildTitle => 'Rebuild progress summaries';

  @override
  String get progressRebuildHint =>
      'Once after an update: recounts every student\'s report.';

  @override
  String progressRebuilt(int n) {
    return '$n reports rebuilt.';
  }

  @override
  String get voucherNameChinese => 'Chinese name';

  @override
  String get voucherValidDays => 'Valid for (days)';

  @override
  String get voucherSoldInApp => 'Sold in the app';

  @override
  String voucherValidFor(int days) {
    return 'valid $days days';
  }

  @override
  String get voucherNotSoldInApp => 'not sold in the app';

  @override
  String get voucherTerm1 =>
      'Valid for 2 months from your first class. Meetings not used by then are forfeited.';

  @override
  String get voucherTerm2 =>
      'Remaining meetings cannot be moved to another student.';

  @override
  String get voucherTerm3 => 'Payment in full before the first class.';

  @override
  String get voucherTerm4 => 'No refunds.';

  @override
  String get voucherBuyTitle => 'Buy a voucher';

  @override
  String get voucherBuyIntro =>
      'Pick a package. One meeting is 1.5 hours; 6 to 8 students per class.';

  @override
  String get voucherNoPackages => 'No package is on sale right now.';

  @override
  String get voucherTermsTitle => 'Terms';

  @override
  String get voucherAgree => 'I agree to the terms above';

  @override
  String get voucherPay => 'Pay';

  @override
  String get voucherPayNote =>
      'The payment page (Midtrans) opens in a new tab. The voucher appears here once the payment is confirmed.';

  @override
  String voucherOfferLine(int sessions, int days) {
    return '$sessions meetings · valid $days days';
  }

  @override
  String get voucherMyVouchers => 'Vouchers';

  @override
  String get voucherBuy => 'Buy voucher';

  @override
  String get voucherNone => 'No voucher yet.';

  @override
  String get voucherHistory => 'Voucher history';

  @override
  String voucherHistoryPurchase(int n) {
    return '+$n sessions bought';
  }

  @override
  String voucherHistoryExpiry(int n) {
    return '$n sessions expired';
  }

  @override
  String get voucherStatusActive => 'Active';

  @override
  String get voucherStatusUsedUp => 'Used up';

  @override
  String get voucherStatusExpired => 'Expired';

  @override
  String voucherSessionsPackage(int n) {
    return '$n sessions';
  }

  @override
  String voucherLeft(int left, int total) {
    return '$left of $total left';
  }

  @override
  String voucherBooked(int n) {
    return '$n booked';
  }

  @override
  String voucherFromFirstClass(int days) {
    return '$days days from the first class';
  }

  @override
  String get voucherStartFirstClass => 'Start at the first class';

  @override
  String voucherStartFirstClassHelp(int days) {
    return 'The $days days start on the first class the student attends.';
  }

  @override
  String voucherUntil(String date, int days) {
    return 'until $date ($days days)';
  }

  @override
  String voucherEnded(String date) {
    return 'ended $date';
  }

  @override
  String voucherForfeited(int n) {
    return '$n forfeited';
  }

  @override
  String get voucherSourceCash => 'cash';

  @override
  String get voucherSourceTransfer => 'transfer';

  @override
  String get voucherSourceOnline => 'online';

  @override
  String get invoicesBoughtInApp => 'bought in the app';

  @override
  String get invoicesFilterMonth => 'Month';

  @override
  String invoicesFilteredTotal(int count, String total) {
    return '$count invoices · $total';
  }

  @override
  String get bookingTitle => 'Class sessions (today and tomorrow)';

  @override
  String get bookingMyLevel => 'My level';

  @override
  String get bookingNone => 'No session today or tomorrow.';

  @override
  String get bookingAllLevels => 'All levels';

  @override
  String bookingSeatsLeft(int left, int total) {
    return '$left of $total seats left';
  }

  @override
  String get bookingBook => 'Book';

  @override
  String get bookingCancel => 'Cancel';

  @override
  String get bookingFullShort => 'Full';

  @override
  String get bookingDone => 'Booked.';

  @override
  String get bookingCancelled => 'Booking cancelled.';

  @override
  String get bookingFull => 'This class is full.';

  @override
  String get bookingNoSessions =>
      'No voucher session left to book. Buy a voucher first.';

  @override
  String get bookingExpired => 'Your voucher ends before this class.';

  @override
  String get bookingOverlap => 'You already booked a class at this time.';

  @override
  String get bookingTooLate => 'This class has already started.';

  @override
  String get bookingTooEarly => 'You can book this class from the day before.';

  @override
  String get bookingNeedsTeacher => 'Waiting for a teacher';

  @override
  String get bookingLevel => 'This class is for another level.';

  @override
  String get bookingNotYours => 'You can only book for yourself or your child.';

  @override
  String get bookingFailed => 'Could not book. Try again.';

  @override
  String get timetableTitle => 'Timetable';

  @override
  String get timetableGrid => 'Week';

  @override
  String get timetableList => 'List';

  @override
  String get timetableAvailability => 'Availability';

  @override
  String get timetableNew => 'New schedule';

  @override
  String get timetableEdit => 'Edit schedule';

  @override
  String timetableSeats(int n) {
    return '$n seats';
  }

  @override
  String get timetableClassName => 'Class name';

  @override
  String get timetableWeekday => 'Day';

  @override
  String get timetableStart => 'Start';

  @override
  String get timetableEnd => 'End';

  @override
  String get timetableCapacity => 'Seats';

  @override
  String get timetableFrom => 'Valid from';

  @override
  String get timetableTo => 'Valid to';

  @override
  String get timetableNoClash => 'No clash.';

  @override
  String get timetableSuggestions => 'Free times';

  @override
  String get timetableDayOff => 'Day off';

  @override
  String get timetableDaysOff => 'Days off';

  @override
  String get timetableReason => 'Reason';

  @override
  String get availabilityTitle => 'My availability';

  @override
  String get availabilityHint =>
      'Times you can teach each week, e.g. 15:00-18:00, 19:00-20:30.';

  @override
  String availabilityInvalid(String day) {
    return 'Check the times on $day.';
  }

  @override
  String get availabilitySaved => 'Availability saved.';

  @override
  String get weekdayMon => 'Mon';

  @override
  String get weekdayTue => 'Tue';

  @override
  String get weekdayWed => 'Wed';

  @override
  String get weekdayThu => 'Thu';

  @override
  String get weekdayFri => 'Fri';

  @override
  String get weekdaySat => 'Sat';

  @override
  String get weekdaySun => 'Sun';

  @override
  String get voucherClassDay => 'Class day (books each week)';

  @override
  String get voucherNoClassDay => 'No fixed class day';

  @override
  String get cancelAdminOnly => 'Ask the admin to cancel a timetable session.';

  @override
  String cancelSessionBody(Object title, Object date) {
    return 'Cancel $title on $date? Every booking comes back to its voucher and the students are told.';
  }

  @override
  String get cancelSessionButton => 'Cancel session';

  @override
  String get cancelSessionConfirm => 'Cancel session';

  @override
  String get cancelSessionDone => 'Session cancelled. Bookings returned.';

  @override
  String get cancelSessionKeep => 'Keep';

  @override
  String get cancelSessionTitle => 'Cancel this session?';

  @override
  String get changeAccept => 'Done';

  @override
  String get changeAcceptHint =>
      'Make the change on the schedule (New schedule / edit), then mark it done.';

  @override
  String get changeAcceptTitle => 'Mark the change as done';

  @override
  String get changeDecline => 'Decline';

  @override
  String get changeDeclineTitle => 'Decline the request';

  @override
  String get changeNote => 'Note for the teacher';

  @override
  String get changeStatusDeclined => 'declined';

  @override
  String get changeStatusDone => 'done';

  @override
  String get changeStatusOpen => 'waiting';

  @override
  String get checkInButton => 'Teacher check-in';

  @override
  String get checkInDone => 'Checked in.';

  @override
  String checkInDoneLate(int minutes) {
    return 'Checked in, $minutes minutes late.';
  }

  @override
  String get checkInTooEarly =>
      'Too early: you can check in 30 minutes before the class.';

  @override
  String get checkInTooLate =>
      'The class time is over; ask the admin to close it.';

  @override
  String get closeAlreadyDone =>
      'This session was already closed. Nothing changed.';

  @override
  String closeDone(int credited, int excused) {
    return 'Session closed: $credited charged, $excused not charged.';
  }

  @override
  String closeDoneWithFailures(int credited, Object names) {
    return 'Session closed: $credited charged. No voucher for: $names.';
  }

  @override
  String get closeNotStarted => 'Start the session first.';

  @override
  String get closeSessionButton => 'Close session';

  @override
  String get followUpNothing => 'Nothing to follow up.';

  @override
  String followUpRequests(int count) {
    return 'Change requests ($count)';
  }

  @override
  String followUpSessions(int count) {
    return 'Sessions to check ($count)';
  }

  @override
  String followUpUnconfirmed(int count) {
    return 'Not confirmed by the teacher ($count)';
  }

  @override
  String get recapCancelled => 'Cancelled';

  @override
  String get recapCopied => 'Copied as CSV.';

  @override
  String get recapEmpty => 'No sessions this month.';

  @override
  String get recapHeld => 'Held';

  @override
  String get recapHint =>
      'Data only, no pay. Held and hours count closed sessions.';

  @override
  String get recapHours => 'Hours';

  @override
  String get recapLate => 'Late check-ins';

  @override
  String get recapScheduled => 'Scheduled';

  @override
  String get recapTeacher => 'Teacher';

  @override
  String get reconcileButton => 'Check vouchers';

  @override
  String get reconcileHint =>
      'Compares every voucher\'s used and booked sessions with the voucher history and the open bookings.';

  @override
  String reconcileMismatches(int count) {
    return '$count vouchers do not match:';
  }

  @override
  String reconcileOk(int count) {
    return 'All $count vouchers match.';
  }

  @override
  String get reconcileTitle => 'Voucher check';

  @override
  String get scheduleAskChange => 'Ask for a change';

  @override
  String get scheduleChangeReason => 'Reason';

  @override
  String get scheduleChangeReasonRequired => 'Give a reason.';

  @override
  String get scheduleChangeSend => 'Send';

  @override
  String get scheduleChangeSent => 'Sent to the admin.';

  @override
  String get scheduleChangeWanted => 'What should change (day, time, room)';

  @override
  String get scheduleConfirm => 'Confirm';

  @override
  String get scheduleConfirmed => 'Schedule confirmed.';

  @override
  String get scheduleEntryHint => 'Today\'s sessions, the week, availability';

  @override
  String get scheduleMyRequests => 'My change requests';

  @override
  String get scheduleMySchedules => 'My weekly classes';

  @override
  String get scheduleNextSevenDays => 'Next 7 days';

  @override
  String get scheduleNoSchedules => 'No weekly classes yet.';

  @override
  String get scheduleNoSessionsToday => 'No sessions today.';

  @override
  String get scheduleNoSessionsWeek => 'No sessions in the next 7 days.';

  @override
  String get scheduleNoStudents => 'No students booked yet.';

  @override
  String get scheduleStatusConfirmed => 'Confirmed';

  @override
  String get scheduleStatusUnconfirmed => 'Not confirmed';

  @override
  String scheduleStudents(int count) {
    return '$count students';
  }

  @override
  String get scheduleTabToday => 'Today';

  @override
  String get scheduleTabWeek => 'Week';

  @override
  String get scheduleTitle => 'Schedule';

  @override
  String get sessionAlreadyClosed => 'This session is closed.';

  @override
  String get sessionLateCheckIn => 'Not started on time';

  @override
  String sessionLateMinutes(int minutes) {
    return 'Late $minutes min';
  }

  @override
  String get sessionNotYours => 'This is another teacher\'s session.';

  @override
  String get sessionStatusCancelled => 'Cancelled';

  @override
  String get sessionStatusDone => 'Done';

  @override
  String get sessionStatusNeedsTeacher => 'Needs a teacher';

  @override
  String get sessionStatusOngoing => 'Ongoing';

  @override
  String get sessionStatusScheduled => 'Scheduled';

  @override
  String get sessionSubstitute => 'Substitute';

  @override
  String get sessionUnclosed => 'Not closed';

  @override
  String get substituteButton => 'Substitute';

  @override
  String get substituteDone => 'Substitute assigned. Everyone was told.';

  @override
  String get substituteHint =>
      'Free at that time, can teach the level, no clash.';

  @override
  String get substituteNone =>
      'No teacher is free at that time. Move this class to another time, or cancel it.';

  @override
  String get substituteTitle => 'Pick a substitute teacher';

  @override
  String get timetableFollowUp => 'Follow-up';

  @override
  String get timetableRecap => 'Teacher recap';

  @override
  String get dutyPending => 'Pending registrations';

  @override
  String get dutyUnconfirmed => 'Unconfirmed schedules';

  @override
  String get dutyLate => 'Late check-ins today';

  @override
  String dutyLateWeek(int count) {
    return '$count this week';
  }

  @override
  String get dutyUnclosed => 'Unclosed sessions';

  @override
  String get dutyAttention => 'Students needing attention';

  @override
  String get dutyToday => 'Today\'s sessions';

  @override
  String get monthlyReportTitle => 'Monthly report';

  @override
  String get monthlyRebuild => 'Rebuild';

  @override
  String get monthlyReportRebuilt => 'Report rebuilt.';

  @override
  String get monthlyNotBuilt => 'Not built yet. Press Rebuild.';

  @override
  String get monthlyNewStudents => 'New students';

  @override
  String get monthlyRevenue => 'Revenue (paid invoices)';

  @override
  String get monthlyActive => 'Active students';

  @override
  String get monthlyAttendance => 'Attendance';

  @override
  String get monthlyHours => 'Teaching hours';

  @override
  String get monthlyLevel => 'Level';

  @override
  String get monthlyTeacher => 'Teacher';

  @override
  String get monthlyItem => 'Item';

  @override
  String get monthlyValue => 'Value';

  @override
  String get passwordChangeTitle => 'Change password';

  @override
  String get passwordChangeButton => 'Change password';

  @override
  String get passwordCurrent => 'Current password';

  @override
  String get passwordNew => 'New password';

  @override
  String get passwordNewAgain => 'New password again';

  @override
  String get passwordRule =>
      'At least 8 characters. You stay signed in on this device.';

  @override
  String get passwordCurrentMissing => 'Type your current password.';

  @override
  String get passwordTooShort =>
      'The new password needs at least 8 characters.';

  @override
  String get passwordMismatch => 'The two new passwords are not the same.';

  @override
  String get passwordSameAsOld =>
      'The new password is the same as the old one.';

  @override
  String get passwordCurrentWrong => 'The current password is wrong.';

  @override
  String get passwordTooManyTries =>
      'Too many tries. Wait a few minutes and try again.';

  @override
  String get sessionNoteLabel => 'Note for the admin (optional)';

  @override
  String get sessionNoteHint =>
      'Anything the admin should know about this class';

  @override
  String get sessionNoteHelper =>
      'Only staff see it, in the voucher\'s class history.';

  @override
  String get sessionNoteSaved => 'Note saved.';

  @override
  String get sessionNoteEdit => 'Edit note';

  @override
  String voucherPageTitle(Object code) {
    return 'Voucher $code';
  }

  @override
  String get voucherOpen => 'Open voucher';

  @override
  String get voucherStatUsed => 'Used';

  @override
  String get voucherStatBooked => 'Booked';

  @override
  String get voucherStatLeft => 'Free to book';

  @override
  String get voucherStatValidUntil => 'Valid until';

  @override
  String voucherDaysLeft(Object n) {
    return '$n days left';
  }

  @override
  String get voucherEndsToday => 'Ends today';

  @override
  String get voucherHasEnded => 'Ended';

  @override
  String voucherStartsOn(Object date) {
    return 'From $date';
  }

  @override
  String voucherOfTotalSuffix(Object total) {
    return 'of $total sessions left';
  }

  @override
  String get voucherClassHistory => 'Class history';

  @override
  String get voucherAddClass => 'Add a class';

  @override
  String get voucherNoEvents => 'Nothing on this voucher yet.';

  @override
  String voucherEventBought(Object n) {
    return 'Voucher bought · +$n sessions';
  }

  @override
  String voucherEventExpired(Object n) {
    return 'Expired · $n sessions lost';
  }

  @override
  String get voucherEventBooked => 'Booked';

  @override
  String get voucherEventRemoved => 'Removed';

  @override
  String get voucherEventUsedSession => '1 session used';

  @override
  String get voucherEventNoSession => 'No session used';

  @override
  String get voucherEventWith => 'Classmates';

  @override
  String get voucherEventAlone => 'No other students';

  @override
  String get voucherEventTeacherNote => 'Teacher\'s note';

  @override
  String voucherEventRemovedBy(Object name, Object reason) {
    return 'Removed by $name: $reason';
  }

  @override
  String voucherEventAddedBy(Object name, Object reason) {
    return 'Added by $name: $reason';
  }

  @override
  String voucherEventTeacher(Object name) {
    return 'Teacher: $name';
  }

  @override
  String get voucherRemoveAction => 'Remove from voucher';

  @override
  String get voucherOpenClass => 'Open class';

  @override
  String get voucherRemoveTitle => 'Remove this class from the voucher?';

  @override
  String voucherRemoveBody(Object date, Object title) {
    return '$title on $date. The session goes back on the voucher and the student is taken off the class list. The line stays in the history, marked removed.';
  }

  @override
  String get voucherReasonLabel => 'Reason (required)';

  @override
  String get voucherRemoveConfirm => 'Remove';

  @override
  String get voucherRemoveDone =>
      'Class removed; the session is back on the voucher.';

  @override
  String get voucherAddTitle => 'Add a class to this voucher';

  @override
  String get voucherAddHelp =>
      'For a class the student took that is missing here. One session is used.';

  @override
  String get voucherAddDate => 'Class date';

  @override
  String get voucherAddPickClass => 'Class';

  @override
  String get voucherAddNoClasses => 'No classes on this day.';

  @override
  String get voucherAddConfirm => 'Add class';

  @override
  String get voucherAddDone => 'Class added; one session used.';

  @override
  String get voucherErrAlreadyCharged =>
      'This class is already on a voucher. Remove it there first.';

  @override
  String get voucherErrNoSessions => 'No free sessions left on this voucher.';

  @override
  String get voucherErrFuture =>
      'That class has not happened yet. Book it instead.';

  @override
  String get voucherErrExpired => 'This voucher has expired.';

  @override
  String get voucherErrCancelled => 'That class was cancelled.';

  @override
  String get voucherInUse => 'In use';

  @override
  String get voucherWaiting => 'Next';

  @override
  String get voucherInUseHelp =>
      'Classes use the voucher marked In use (the one that ends first). The others wait their turn.';

  @override
  String voucherPaidOn(Object date) {
    return 'Paid $date';
  }

  @override
  String get adminVouchersStatusExpired => 'Expired';

  @override
  String get routeTitleVoucher => 'Voucher';

  @override
  String get passwordChanged => 'Password changed.';

  @override
  String appVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get timetableRecheck => 'Recheck';

  @override
  String get timetableFillTimes =>
      'Pick a teacher and a room, and type the times as 16:30, to check.';

  @override
  String get timetableDelete => 'Delete';

  @override
  String get timetableDeleteTitle => 'Delete this schedule?';

  @override
  String timetableDeleteBody(String what) {
    return '$what\n\nIts future sessions are cancelled: bookings and voucher sessions go back to the students, who are told. Past sessions stay in the reports. This cannot be undone.';
  }

  @override
  String timetableDeleted(int n) {
    return 'Schedule deleted, $n future sessions cancelled.';
  }

  @override
  String get timetableRules => 'Timetable rules';

  @override
  String get timetableGapLabel => 'Minutes needed between two classes';

  @override
  String get timetableGapHelp =>
      'For one teacher and for one room. 0 = a class may start right when the previous one ends.';

  @override
  String get timetableHoursLabel =>
      'Warn when a teacher teaches more than (hours a week)';

  @override
  String get timetableRulesInvalid => 'Use 0 to 180 minutes and 1 to 80 hours.';

  @override
  String get bookingGoingOn => 'Going on now: you can still join';

  @override
  String get bookingGoingOnBooked => 'Going on now: you are in';

  @override
  String get bookingJoinNow => 'Join now';

  @override
  String get scheduleDaySheet => 'Print day sheet';

  @override
  String get voucherClassDayHelp =>
      'Your weekly class: you are booked into it every week. Leave empty to book each class yourself.';

  @override
  String get rulesIntro =>
      'These rules apply to every weekly schedule and to the automatic checks.';

  @override
  String get rulesGapTitle => 'Break between two classes';

  @override
  String get rulesGapHelp =>
      'For one teacher and for one room. 0 means a class may start right when the previous one ends.';

  @override
  String get rulesUnitMinutes => 'minutes';

  @override
  String get rulesMinTitle => 'Minimum students per class';

  @override
  String get rulesMinHelp =>
      'A timetable class with fewer booked students closes by itself; the students get their session back and everyone is told. 0 switches this off.';

  @override
  String get rulesUnitStudents => 'students';

  @override
  String get rulesCheckedBefore => 'checked';

  @override
  String get rulesUnitHours => 'hours before';

  @override
  String get rulesHoursTitle => 'Teaching load warning';

  @override
  String get rulesHoursHelp =>
      'Show a warning when a new schedule gives a teacher more hours a week than this.';

  @override
  String get rulesUnitHoursWeek => 'hours / week';

  @override
  String get rulesReadinessTitle =>
      'Teacher availability, confirmation and recap';

  @override
  String get rulesReadinessHelp =>
      'Off: teachers are taken as ready all the time (no availability check, no confirmation, no late check-in, no recap). On: the thesis features come back.';

  @override
  String get rulesReadinessOn => 'On';

  @override
  String get rulesReadinessOff => 'Off: teachers are always ready';

  @override
  String get rulesGapInvalid => 'The break must be 0 to 180 minutes.';

  @override
  String get rulesHoursInvalid => 'The teaching load must be 1 to 80 hours.';

  @override
  String get rulesMinInvalid => 'The minimum must be 0 to 30 students.';

  @override
  String get rulesCheckInvalid => 'Check 1 to 48 hours before the class.';

  @override
  String get holidaysTab => 'Holidays';

  @override
  String get timetableHelpers => 'Helper teachers (up to 3)';

  @override
  String timetableHelperOf(String name) {
    return 'You help $name';
  }

  @override
  String get holidayKindNational => 'National holiday';

  @override
  String get holidayKindLeave => 'Joint leave';

  @override
  String get holidayKindCentre => 'Centre day off';

  @override
  String get holidayUndecided => 'Not decided';

  @override
  String get holidayOpen => 'Classes run';

  @override
  String get holidayClosed => 'Closed';

  @override
  String dayCloseTitle(String date) {
    return 'Close the centre on $date?';
  }

  @override
  String dayOpenTitle(String date) {
    return 'Open the centre on $date?';
  }

  @override
  String get dayCloseBody =>
      'Every class of that day that has not started is cancelled. Bookings and voucher sessions go back to the students, and they are told.';

  @override
  String get dayOpenBody =>
      'Classes run on this day. Timetable classes cancelled by an earlier closing come back (students book again).';

  @override
  String get dayCloseReason => 'Reason (e.g. holiday, vacation)';

  @override
  String get dayCloseAnnounce =>
      'Post an announcement for students, parents and teachers';

  @override
  String get dayCloseButton => 'Close this day';

  @override
  String get dayOpenButton => 'Classes run';

  @override
  String dayClosedDone(int n) {
    return 'Day closed, $n classes cancelled.';
  }

  @override
  String dayOpenedDone(int n) {
    return 'Day open, $n classes back.';
  }

  @override
  String get holidaysImport => 'Load Indonesian holidays';

  @override
  String holidaysImported(int n) {
    return '$n holidays added.';
  }

  @override
  String get holidaysCloseOther => 'Close another day';

  @override
  String get holidaysCloseThisDay => 'Close the centre on this day';

  @override
  String get holidaysTitle => 'Holidays';

  @override
  String get holidaysHelp =>
      'National holidays and joint leave (SKB 3 Menteri). Decide for each day whether classes run.';

  @override
  String get holidaysNone => 'No holidays ahead.';

  @override
  String get announcementsTitle => 'Announcements';

  @override
  String get announcementsNone => 'No announcements right now.';

  @override
  String get announcementNew => 'New announcement';

  @override
  String get announcementTitleLabel => 'Title';

  @override
  String get announcementBodyLabel => 'Message';

  @override
  String get announcementTitleMissing => 'Give the announcement a title.';

  @override
  String get announcementForAll => 'Everyone';

  @override
  String get announcementForStudents => 'Students & parents';

  @override
  String get announcementForTeachers => 'Teachers';

  @override
  String announcementUntil(String date) {
    return 'Shown until $date';
  }

  @override
  String get announcementPickDate => 'Change date';

  @override
  String get announcementPost => 'Post';

  @override
  String get boardSigned => 'Signed the board';

  @override
  String get boardTitle => 'Attendance board';

  @override
  String get boardHelp =>
      'Tick each student whose name is on the board in the room. Names on the board that are not in this list go below.';

  @override
  String get boardExtrasLabel => 'Names on the board, not in the app';

  @override
  String get boardExtrasHint => 'Separate with commas';

  @override
  String get boardMatches => 'The board and the app match.';

  @override
  String boardDifferences(int n) {
    return '$n differences between the board and the app';
  }

  @override
  String get boardPresentNotSigned => 'Present here, not on the board';

  @override
  String get boardSignedNotPresent => 'On the board, not marked present';

  @override
  String get boardNotBooked => 'On the board, not booked in the app';

  @override
  String get newsTitle => 'News';

  @override
  String get newsIntro =>
      'Announcements show on the home page of everyone you choose until their end date. Closing a day on the Timetable posts one here too.';

  @override
  String newsActive(int n) {
    return 'Showing now ($n)';
  }

  @override
  String newsPast(int n) {
    return 'Ended ($n)';
  }

  @override
  String newsPosted(String date) {
    return 'posted $date';
  }

  @override
  String get newsClosure => 'Centre closed';

  @override
  String get announcementEdit => 'Edit announcement';

  @override
  String get announcementDeleteTitle => 'Delete this announcement?';

  @override
  String get announcementWhoSees => 'Who sees it';

  @override
  String get announcementNotify => 'Also send a notification';

  @override
  String get announcementNotifyHelp =>
      'It rings the bell of everyone who sees it.';

  @override
  String get promoteManualHint =>
      'Move a capable student up without waiting for passed codes, or down a level when the work is too hard.';

  @override
  String get promoteManualButton => 'Change a student\'s level';

  @override
  String get promoteManualHelp =>
      'The level goes up at once. The student and a linked parent are told, the reason is kept in the level history, and the code count starts again.';

  @override
  String get promoteStudentLabel => 'Student';

  @override
  String get promoteLevelLabel => 'New level';

  @override
  String promoteLevelFrom(String level) {
    return 'New level (now $level)';
  }

  @override
  String get promoteTopLevel => 'This student is already at the highest level.';

  @override
  String get promoteReasonLabel => 'Reason (required)';

  @override
  String promoteConfirm(String level) {
    return 'Promote to $level';
  }

  @override
  String get promoteAnyway => 'Promote anyway';

  @override
  String promotionDeclinedList(int n) {
    return 'Declined recommendations ($n)';
  }

  @override
  String dashHello(String name) {
    return 'Hello, $name';
  }

  @override
  String get dashTodayTitle => 'Today';

  @override
  String get dashAllClear => 'Nothing needs your action.';

  @override
  String dashOpenTasks(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n things need your action',
      one: '1 thing needs your action',
    );
    return '$_temp0';
  }

  @override
  String dashClassesToday(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n classes today',
      one: '1 class today',
      zero: 'No classes today',
    );
    return '$_temp0';
  }

  @override
  String get dashMoreFigures => 'More figures';

  @override
  String get dashMoreFiguresHint => 'Payments, vouchers and centre numbers';

  @override
  String get transcribeFromRecording => 'Write from the recording';

  @override
  String get transcribeFromFile => 'Write from an audio file';

  @override
  String transcribeLoading(int pct) {
    return 'Loading the speech reader… $pct% (once per computer, about 250 MB)';
  }

  @override
  String transcribeWriting(int pct) {
    return 'Writing the script… $pct%';
  }

  @override
  String get transcribeDone =>
      'Script written. Read it through and correct it before saving.';

  @override
  String get transcribeNote =>
      'The script is written on this computer from the recording; it can mishear names and numbers, so check it against the recording.';

  @override
  String get deleteAccountTitle => 'Delete my account';

  @override
  String get deleteAccountSubtitle =>
      'Removes your sign-in and profile for good.';

  @override
  String get deleteAccountButton => 'Delete account';

  @override
  String get deleteAccountBody =>
      'Your sign-in and your profile are deleted and cannot be brought back. Sessions left on your vouchers are lost. The centre keeps the records it needs (invoices, test results and attendance). Type your password to confirm.';

  @override
  String get deleteAccountConfirm => 'I understand this cannot be undone.';

  @override
  String get deleteAccountDone => 'Your account has been deleted.';

  @override
  String get skillCategoryMixed => 'Mixed';

  @override
  String get sessionStatusEnded => 'Ended';

  @override
  String get announcementNoEnd => 'No end date (shown until you delete it)';

  @override
  String get announcementSetDate => 'Set an end date';

  @override
  String get announcementClearDate => 'No end date';

  @override
  String get newsOpened => 'Classes run';

  @override
  String get dayOpenAnnounce =>
      'Tell students, parents and teachers that classes run';

  @override
  String get dashNewsTitle => 'Latest news';

  @override
  String get dashNewsAll => 'All news';

  @override
  String dashNextClass(String time, String title, String inText) {
    return 'Next class $time $title · $inText';
  }

  @override
  String dashInMinutes(int n) {
    return 'in $n min';
  }

  @override
  String dashInHours(int h, int m) {
    return 'in $h h $m min';
  }

  @override
  String dashClassGoingOn(String title) {
    return '$title is going on now';
  }

  @override
  String get paperPrevPage => 'Previous page';

  @override
  String get paperNextPage => 'Next page';

  @override
  String paperPageOf(int page, int count) {
    return 'Page $page of $count';
  }

  @override
  String get discardTitle => 'Discard your changes?';

  @override
  String get discardBody =>
      'You changed something here and have not saved it. If you leave now, the changes are lost.';

  @override
  String get discardKeepEditing => 'Keep editing';

  @override
  String get discardConfirm => 'Discard';

  @override
  String get invoiceStatusDiscarded => 'Discarded';

  @override
  String get invoiceDiscardMenu => 'Discard…';

  @override
  String get invoiceDiscardTitle => 'Discard this invoice?';

  @override
  String invoiceDiscardBody(String number, String student, String amount) {
    return '$number for $student, $amount. It leaves the list and the student no longer sees it. It is kept with your reason under Discarded invoices, where you can restore it.';
  }

  @override
  String get invoiceDiscardReason => 'Reason (required)';

  @override
  String get invoiceDiscarded => 'Invoice discarded.';

  @override
  String get invoiceRestored => 'Invoice restored.';

  @override
  String get invoiceRestore => 'Restore';

  @override
  String invoiceActiveList(int n) {
    return 'Invoices ($n)';
  }

  @override
  String invoiceDiscardedList(int n) {
    return 'Discarded invoices ($n)';
  }

  @override
  String get invoiceDiscardedNone => 'No discarded invoices.';

  @override
  String invoiceDiscardedWhy(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get classOpenDetails => 'Details';

  @override
  String get classDetailTitle => 'Class';

  @override
  String get classInfoRoom => 'Room';

  @override
  String get classInfoTeachers => 'Teachers';

  @override
  String get classInfoLevel => 'Level';

  @override
  String get classInfoSeats => 'Seats';

  @override
  String classInfoSeatsValue(int booked, int capacity) {
    return '$booked of $capacity booked';
  }

  @override
  String get classInfoKind => 'Kind';

  @override
  String get classKindTimetable => 'Weekly timetable';

  @override
  String get classKindOneOff => 'One-off class';

  @override
  String get classInfoHoliday => 'Holiday';

  @override
  String get classAllLevels => 'All levels';

  @override
  String get studentTabOverview => 'Overview';

  @override
  String get studentTabClasses => 'Classes';

  @override
  String get studentTabHistory => 'History';

  @override
  String get studentTabLearning => 'Learning';

  @override
  String get studentUpcomingClasses => 'Booked classes';

  @override
  String get studentInactive => 'Inactive';

  @override
  String get studentMemberSince => 'Member since';

  @override
  String get studentReportPdf => 'PDF report';

  @override
  String get activityAttended => 'Attended';

  @override
  String get activityExcused => 'Excused';

  @override
  String get activityAbsent => 'Absent';

  @override
  String get activityBooked => 'Booked';

  @override
  String get activityCancelled => 'Class cancelled';

  @override
  String activityPractice(String title, int score) {
    return 'Practice: $title · $score%';
  }

  @override
  String activityTest(String code, int total, int max) {
    return 'Test $code: $total of $max';
  }

  @override
  String get activityPassed => 'passed';

  @override
  String get activityNotPassed => 'not passed';

  @override
  String activityPaid(String amount) {
    return 'Paid $amount';
  }

  @override
  String activityLevel(String from, String to) {
    return 'Level $from → $to';
  }

  @override
  String get activityNone => 'Nothing yet.';

  @override
  String get activityNoUpcoming => 'No booked classes ahead.';

  @override
  String activityShowMore(int n) {
    return 'Show more ($n left)';
  }

  @override
  String get invoiceDiscardConfirm => 'Discard invoice';

  @override
  String get staffPhone => 'Phone';

  @override
  String get staffHoursThisMonth => 'hours taught this month';

  @override
  String get staffHoursLastMonth => 'hours taught last month';

  @override
  String get staffTabWeekly => 'Weekly classes';

  @override
  String get staffTabClasses => 'Classes';

  @override
  String get staffTabStudents => 'Students';

  @override
  String get staffNoWeekly => 'No weekly classes.';

  @override
  String get staffAsHelper => 'helper teacher';

  @override
  String get staffComing => 'Coming classes';

  @override
  String get staffRecent => 'Recent classes';

  @override
  String get staffNoClasses => 'No classes.';

  @override
  String get staffNoStudents => 'No students linked to this teacher.';

  @override
  String get parentTabChildren => 'Children';

  @override
  String get parentNoChildren => 'No child linked yet.';

  @override
  String get waitlistJoin => 'Join waiting list';

  @override
  String get waitlistLeave => 'Leave list';

  @override
  String get waitlistOn =>
      'On the waiting list: you are booked when a seat opens';

  @override
  String get waitlistJoined => 'You are on the waiting list.';

  @override
  String get waitlistLeft => 'You left the waiting list.';

  @override
  String get waitlistNotFull => 'There is a free seat: book it.';

  @override
  String get waitlistAlready => 'Already booked.';

  @override
  String get routeTitleProfile => 'Profile';

  @override
  String get paperNoAnswer => 'No answer yet';

  @override
  String paperAnswerIs(String letter) {
    return 'Answer: $letter';
  }

  @override
  String get paperChoicesTick => 'Choices: tick the right one';

  @override
  String get paperAddChoice => 'Add a choice';

  @override
  String get paperRemoveChoice => 'Remove this choice';

  @override
  String get paperSharedChoices => 'Choices for this part (A, B, C…)';

  @override
  String get paperRightAnswer => 'Right answer';

  @override
  String get paperLeaveTitle => 'Leave this scan?';

  @override
  String get paperLeaveBody =>
      'The questions are not in the bank yet. Save the scan as a draft to finish it later, or discard it.';

  @override
  String get paperSaveDraft => 'Save draft';

  @override
  String get paperDraftSaved =>
      'Draft saved. Open it again from Unfinished scans in the question bank.';

  @override
  String paperDraftFailed(String error) {
    return 'Could not save the draft: $error';
  }

  @override
  String get paperDraftsTitle => 'Unfinished scans';

  @override
  String get paperDraftsNone => 'No unfinished scans.';

  @override
  String paperDraftsButton(int n) {
    return 'Unfinished scans ($n)';
  }

  @override
  String paperDraftLine(int questions, int toCheck, int answered, String date) {
    return '$questions questions · $toCheck to check · $answered answered · $date';
  }

  @override
  String get paperDraftOpen => 'Open';

  @override
  String get paperDraftDeleteTitle => 'Delete this unfinished scan?';

  @override
  String paperBankSaveFailed(String error) {
    return 'The question bank refused the save: $error';
  }

  @override
  String get levelPathsTitle => 'Level checklists';

  @override
  String get levelPathsHelp =>
      'What a student must finish to move up. A level with a checklist uses it instead of the test-code count; when everything is done, the student appears here for you to approve.';

  @override
  String get levelPathNone => 'No checklist: the test-code count is used';

  @override
  String levelPathCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get levelPathEdit => 'Edit';

  @override
  String levelPathEditorTitle(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String get levelPathEditorHelp =>
      'Add the exercises and tests a student must finish. For an exercise you may ask for a minimum score.';

  @override
  String get levelPathEmpty => 'Nothing yet.';

  @override
  String get levelPathAddExercise => 'Add an exercise';

  @override
  String get levelPathAddTest => 'Add a test code';

  @override
  String get levelPathMinScore => 'Needs';

  @override
  String get levelPathJustFinish => 'just finish';

  @override
  String get levelPathPassTest => 'pass the test';

  @override
  String get levelPathUp => 'Move up';

  @override
  String levelPathProgressTitle(String from, String to, int done, int total) {
    return '$from → $to: $done of $total done';
  }

  @override
  String get levelPathPassed => 'passed';

  @override
  String levelPathScoreNeeded(int best, int min) {
    return 'best $best% · needs $min%';
  }

  @override
  String get levelPathFinished => 'finished';

  @override
  String get levelPathToDo => 'to do';

  @override
  String get paperSaveFailedTitle => 'The worksheet could not be saved';

  @override
  String get paperSaveFailedBody =>
      'Nothing is lost: keep editing, or save the scan as a draft. Please send this message to the developer:';

  @override
  String get paperRightOrder => 'Right order';

  @override
  String get paperOrderHint =>
      'tap the words in the order of the right sentence';

  @override
  String get paperOrderDone => 'set (tap again to change)';

  @override
  String get paperOrderReset => 'Start again';

  @override
  String get paperCharAnswer => 'Answer (the character)';

  @override
  String get paperCharAnswerHint =>
      'e.g. 长. More than one accepted? Separate them with /';

  @override
  String get exerciseCategoryStandardCourse => 'Standard Course';

  @override
  String get bankAudioPlay => 'Play the recording';

  @override
  String get bankAudioStop => 'Stop';

  @override
  String bankAudioFailed(String error) {
    return 'The recording could not be played: $error';
  }

  @override
  String get bankTypeHsk => 'HSK';

  @override
  String get bankNeedsRecording => 'No listening recording yet';

  @override
  String get bankRecordingRequired =>
      'Required: this worksheet has listening questions, so it needs its recording before a test code or an assignment.';

  @override
  String get testsRemoveCode => 'Remove code';

  @override
  String testsRemoveCodeTitle(String code) {
    return 'Remove $code?';
  }

  @override
  String get testsRemoveCodeBody =>
      'Students can no longer use this code. An unused code is deleted. A code that was already used is hidden and switched off; its results stay and its name stays taken.';

  @override
  String get testsRemoveCodeConfirm => 'Remove';

  @override
  String testsCodeRemoved(String code) {
    return '$code removed.';
  }

  @override
  String testsCodeRemovedKept(String code) {
    return '$code removed. It was already used, so its results are kept and the name stays taken.';
  }

  @override
  String get rangeToday => 'Today';

  @override
  String get rangeLast7 => 'Last 7 days';

  @override
  String get rangeThisMonth => 'This month';

  @override
  String get rangeLastMonth => 'Last month';

  @override
  String get rangeThisYear => 'This year';

  @override
  String get rangeAll => 'All dates';

  @override
  String get rangeCustom => 'Choose dates…';

  @override
  String get pagingNone => 'No rows';

  @override
  String pagingSpan(int from, int to) {
    return '$from–$to';
  }

  @override
  String pagingSpanOf(int from, int to, int total) {
    return '$from–$to of $total';
  }

  @override
  String get pagingPrevious => 'Previous page';

  @override
  String get pagingNext => 'Next page';

  @override
  String pagingPage(int n) {
    return 'Page $n';
  }

  @override
  String get pagingRowsPerPage => 'Rows per page';

  @override
  String get pagingRefresh => 'Refresh';

  @override
  String pagingError(String error) {
    return 'Could not load this list: $error';
  }

  @override
  String get pagingEmptyTitle => 'Nothing in this period';

  @override
  String get pagingEmptySubtitle => 'Choose another date range or filter.';

  @override
  String pagingExportCapped(int count) {
    return 'Only the first $count rows were exported. Choose a shorter date range for the rest.';
  }

  @override
  String get pagingExportCsv => 'Export CSV (date range)';

  @override
  String get auditFilterAction => 'Action';

  @override
  String get auditGroupAll => 'All actions';

  @override
  String get auditGroupInvoice => 'Invoices and payments';

  @override
  String get auditGroupTest => 'Tests';

  @override
  String get auditGroupPromotion => 'Promotions';

  @override
  String get auditGroupRegistration => 'Registrations';

  @override
  String get auditGroupSchedule => 'Timetable';

  @override
  String get auditGroupDay => 'Days closed or opened';

  @override
  String get auditGroupProgress => 'Rebuilds (progress, leaderboards)';

  @override
  String get monthlyActiveEnd => 'Active students (last month of the period)';

  @override
  String get monthlyMonth => 'Month';

  @override
  String get monthlyRevenueShort => 'Revenue';

  @override
  String get monthlyPaidShort => 'Paid invoices';

  @override
  String get monthlyNotBuiltShort => 'Not built';

  @override
  String monthlyPeriodLine(String period) {
    return 'Period: $period';
  }

  @override
  String get monthlyTotal => 'Total';

  @override
  String monthlyMissingMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count months have no report yet. Press their Rebuild buttons; they are left out of the total.',
      one:
          '1 month has no report yet. Press its Rebuild button; it is left out of the total.',
    );
    return '$_temp0';
  }

  @override
  String get periodLast3Months => 'Last 3 months';

  @override
  String get periodFrom => 'From';

  @override
  String get periodTo => 'to';

  @override
  String adminReportsPeriodSubtitle(String period) {
    return 'Figures for $period. Every PDF covers the same period.';
  }

  @override
  String get adminReportsNewInPeriod => 'New in period';

  @override
  String get adminReportsInPeriod => 'In period';

  @override
  String get adminReportsMonths => 'Months';

  @override
  String get adminReportsIssuedInPeriod => 'Issued in period';

  @override
  String get leaderboardShare => 'Share PDF';

  @override
  String get leaderboardShareMine => 'Share my result';

  @override
  String get leaderboardYourPlace => 'Your place';

  @override
  String get orgRebuildLeaderboards => 'Rebuild leaderboards';

  @override
  String get orgRebuildLeaderboardsHint =>
      'Writes every board row again from the test results (needed once after the Build 9 update, so the boards can be paged).';

  @override
  String orgRebuildLeaderboardsDone(int count) {
    return '$count results written to the boards again.';
  }

  @override
  String get exercisePlayAttemptsInfo =>
      'Each attempt has its own clock. When you have finished, you may start a new attempt; every attempt is kept with its number.';

  @override
  String get exercisePlayEarlierAttempts => 'Your earlier attempts';

  @override
  String exercisePlayStartAttempt(int n) {
    return 'Start attempt $n';
  }

  @override
  String resultAttemptNo(int n) {
    return 'Attempt $n';
  }

  @override
  String testsSitting(int n) {
    return 'Sitting $n';
  }

  @override
  String testsSittingRepeat(int n) {
    return 'Sitting $n · practice';
  }

  @override
  String testsRepeatIntro(int n) {
    return 'This is your sitting $n of this test. Your first sitting is the one that counts for the leaderboard and promotion; this one is practice.';
  }

  @override
  String usersNotIndexed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts are not in this list yet.',
      one: '1 account is not in this list yet.',
    );
    return '$_temp0 An admin presses Org settings → Rebuild user search once.';
  }

  @override
  String get orgRebuildUserSearch => 'Rebuild user search';

  @override
  String get orgRebuildUserSearchHint =>
      'Writes the search index on every account (needed once after the Build 9 update, so the Users list can be paged and searched).';

  @override
  String orgRebuildUserSearchDone(int count) {
    return '$count accounts written to the search index.';
  }

  @override
  String get newsAll => 'All posts';

  @override
  String listIndexMissingAdmin(int count) {
    return '$count packages or worksheets are not in the list index yet. Press Rebuild list indexes once after the update.';
  }

  @override
  String listIndexMissingTeacher(int count) {
    return '$count packages or worksheets are not listed yet. Ask an admin to press Rebuild list indexes once.';
  }

  @override
  String get listIndexRebuild => 'Rebuild list indexes';

  @override
  String get listIndexRebuildHint =>
      'Writes the worksheet index of the question bank and the list fields of every exercise package (needed once after the Build 9 part 2 update, so these lists can be paged and searched).';

  @override
  String listIndexRebuildDone(int sheets, int exercises) {
    return '$sheets worksheets and $exercises packages indexed.';
  }

  @override
  String get answerSheetTitle => 'Answer sheet';

  @override
  String get answerSheetNone =>
      'Upload the answer PDF of this worksheet. The app reads the key of every question; you only check it and save.';

  @override
  String get answerSheetUpload => 'Upload answer sheet';

  @override
  String answerSheetUploaded(String name, String date) {
    return '$name · uploaded $date';
  }

  @override
  String get answerSheetOpen => 'Open PDF';

  @override
  String get answerSheetReadAgain => 'Read again';

  @override
  String get answerSheetReplace => 'Replace';

  @override
  String get answerSheetRemove => 'Remove the answer sheet';

  @override
  String get answerSheetRemoveTitle => 'Remove the answer sheet?';

  @override
  String get answerSheetRemoveBody =>
      'The PDF is deleted. The keys of the questions stay as they are.';

  @override
  String get answerSheetRemoved => 'Answer sheet removed.';

  @override
  String get answerSheetReading => 'Reading the answer sheet…';

  @override
  String answerSheetReadingPage(int page, int pages) {
    return 'Page $page of $pages';
  }

  @override
  String answerSheetReadFailed(String error) {
    return 'Could not read the PDF: $error';
  }

  @override
  String get answerSheetCheckTitle => 'Check the answer sheet';

  @override
  String get answerSheetSave => 'Save keys';

  @override
  String get answerSheetSaving => 'Saving the keys…';

  @override
  String answerSheetSaved(int count) {
    return 'Answer sheet kept, $count keys saved.';
  }

  @override
  String answerSheetSaveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String answerSheetCountChanged(int count) {
    return '$count to save';
  }

  @override
  String answerSheetCountSame(int count) {
    return '$count already right';
  }

  @override
  String answerSheetCountCheck(int count) {
    return '$count to check';
  }

  @override
  String answerSheetCountMissing(int count) {
    return '$count not found';
  }

  @override
  String answerSheetCountFree(int count) {
    return '$count free writing';
  }

  @override
  String get answerSheetFilterAll => 'All';

  @override
  String get answerSheetFilterCheck => 'To check';

  @override
  String get answerSheetFilterChanged => 'Changes';

  @override
  String answerSheetNow(String key) {
    return 'Now: $key';
  }

  @override
  String get answerSheetNoKeyYet => 'no key yet';

  @override
  String get answerSheetKeyLabel => 'Key from the sheet';

  @override
  String get answerSheetStatusSame => 'Already right';

  @override
  String get answerSheetStatusChanged => 'Will be saved';

  @override
  String get answerSheetStatusCheck => 'Check this one';

  @override
  String get answerSheetStatusMissing => 'Not in the PDF: the key stays';

  @override
  String get answerSheetStatusFree => 'Free writing: a teacher marks it';

  @override
  String get answerSheetIssueNotAChoice => 'Not a choice of this question';

  @override
  String get answerSheetIssuePastLast => 'This question has fewer choices';

  @override
  String get answerSheetIssueWords =>
      'The words of the question do not make this sentence';

  @override
  String get answerSheetIssueBlanks => 'One answer per blank, | between them';

  @override
  String get answerSheetIssueTwice =>
      'The PDF gives two answers for this number';

  @override
  String get answerSheetIssueInOrder => 'Matched by order';

  @override
  String get answerSheetIssueHanzi => 'Characters expected';

  @override
  String get answerSheetIssuePinyin => 'Pinyin expected';

  @override
  String get answerSheetInOrderBanner =>
      'The numbering of this answer sheet does not line up with the parts of the worksheet, so the answers were given out in order. Compare them with the PDF text.';

  @override
  String get answerSheetReaderBanner =>
      'The pages of this PDF are pictures, so the built-in reader read them. Check every key.';

  @override
  String get answerSheetNothingBanner =>
      'No numbered answers were found in this PDF. Is it the right file?';

  @override
  String get answerSheetTextPanel => 'Text read from the PDF';

  @override
  String get answerSheetSaveScript =>
      'Also save the listening script found in the PDF as the transcript';

  @override
  String get answerSheetHint =>
      'A, √ or ×, a sentence (/ between two right orders), or blanks with | between';

  @override
  String answerSheetNumber(int number) {
    return 'Question $number';
  }

  @override
  String get invoiceProofAdd => 'Add payment photo';

  @override
  String invoiceProofChange(String name) {
    return 'Change photo ($name)';
  }

  @override
  String get invoiceProofRequired => 'Add a photo of the payment first.';

  @override
  String get invoiceProofHintCash =>
      'Photo of the receipt or the cash received (required, kept as a record).';

  @override
  String get invoiceProofHintTransfer =>
      'Screenshot or photo of the transfer (required, kept as a record).';

  @override
  String get invoiceProofView => 'Payment photo';

  @override
  String invoiceProofTitle(String number) {
    return 'Payment photo · $number';
  }

  @override
  String get invoiceProofLoadFailed => 'Could not open the photo.';

  @override
  String get invoiceProofDownload => 'Download';

  @override
  String get invoiceProofDownloadFailed =>
      'Could not download the photo. Try again.';

  @override
  String get invoiceDeletePaidMenu => 'Delete (with its voucher)';

  @override
  String get invoiceDiscardVoucherNote =>
      'If this invoice has a voucher, the voucher is deleted too. That is not possible once a session of the voucher was used or booked. The invoice stays on the Discarded list as a record.';

  @override
  String invoiceVoucherDeleted(String code) {
    return 'Voucher $code was deleted with it; it cannot be restored.';
  }

  @override
  String get invoiceProofSaving =>
      'Uploading the photo and saving the payment…';

  @override
  String get voucherDeleteInvoiceNote =>
      'The invoice this voucher came from moves to Discarded invoices with this reason. Not possible once a session of the voucher was used or booked.';

  @override
  String get invoiceDeletePaidTitle => 'Delete this paid invoice?';

  @override
  String invoiceDeletePaidBody(String number, String student, String amount) {
    return '$number for $student, $amount. It leaves the list, the student no longer sees it, and it no longer counts in the totals. It is kept with your reason under Discarded invoices as a record.';
  }

  @override
  String get invoiceDeletePaidNote =>
      'Its voucher is deleted too, and the invoice cannot be restored afterwards. Not possible once a session of the voucher was used or booked.';

  @override
  String get appShellMore => 'More';

  @override
  String get receiptDownload => 'Receipt (PDF)';

  @override
  String get receiptTitle => 'Payment receipt';

  @override
  String get receiptNumber => 'No.';

  @override
  String get receiptDatePaid => 'Date paid';

  @override
  String get receiptStudent => 'Student';

  @override
  String get receiptItem => 'For';

  @override
  String get receiptSessions => 'Class sessions';

  @override
  String get receiptMethod => 'Paid by';

  @override
  String get receiptAmount => 'Amount paid';

  @override
  String get receiptStatus => 'Status';

  @override
  String get receiptPaid => 'Paid in full';

  @override
  String get receiptFooter =>
      'This receipt was made by the Easy Study app from the centre\'s payment record.';

  @override
  String get receiptFailed => 'Could not make the receipt. Try again.';

  @override
  String get clientErrorsTitle => 'App errors';

  @override
  String get clientErrorsHint =>
      'Errors the app met on people\'s devices, newest first';

  @override
  String get clientErrorsIntro =>
      'When the app hits an error on someone\'s device, a short record lands here: what went wrong, on which page and for which account. Tap one for the details.';

  @override
  String get clientErrorsNone => 'No errors recorded.';

  @override
  String get clientErrorsClear => 'Clear these';

  @override
  String get clientErrorsClearTitle => 'Clear the errors?';

  @override
  String clientErrorsClearBody(int count) {
    return 'The $count errors on this page are deleted.';
  }

  @override
  String get paperQuestionMenu => 'Question actions';

  @override
  String get paperAddQuestionAfter => 'Add a question after this one';

  @override
  String get paperDeleteQuestion => 'Delete this question';

  @override
  String get paperChangeNumber => 'Change the number';

  @override
  String paperDeleteQuestionTitle(int number) {
    return 'Delete question $number?';
  }

  @override
  String get paperDeleteQuestionBody =>
      'Its text, choices, pictures and answer are removed from this scan.';

  @override
  String get paperRenumberAfter => 'Number the questions after it one lower';

  @override
  String get paperNumberLabel => 'Question number';

  @override
  String paperNumberTaken(int number) {
    return 'Number $number is already used.';
  }

  @override
  String get paperQuestionPicture => 'Picture';

  @override
  String get paperNoPicture => 'No picture';

  @override
  String get paperAddPicture => 'Add a picture';

  @override
  String get paperRemovePictures => 'Remove the pictures';

  @override
  String get paperPicturesOnPage => 'Pictures on';

  @override
  String get paperQuestionMenuButton => 'Add · delete';

  @override
  String get paperAddQuestionHere => 'Add a question on this page';

  @override
  String get playQuestionsTitle => 'Questions';

  @override
  String get playLegendAnswered => 'Answered';

  @override
  String get playCheckAgain => 'Mark to review';

  @override
  String get playCheckAgainOn => 'Marked to review';

  @override
  String get playKeysHint => 'Keys: 1–4 or A–D choose · Enter next · ← → move';

  @override
  String playFlaggedWarning(String numbers) {
    return 'Marked to review: $numbers';
  }

  @override
  String get playLeaveTitle => 'Leave this exercise?';

  @override
  String get playLeaveBody =>
      'Your answers are not sent yet. They are kept on this device for a day, so you can come back and finish. A time limit keeps running.';

  @override
  String get playLeave => 'Leave';

  @override
  String get adminShellNavLanding => 'Landing page';

  @override
  String get landingAdminTitle => 'Landing page';

  @override
  String get landingAdminIntro =>
      'What visitors see on easy-study.id before they sign in. Changes show at once.';

  @override
  String get landingAdminPreview => 'Preview';

  @override
  String get landingAdminNoticesTitle => 'Notices';

  @override
  String get landingAdminNoticesHint =>
      'A strip at the top of the front page, e.g. a holiday closure. It shows only between its dates.';

  @override
  String get landingAdminNoticesNone =>
      'No notices. The front page shows none.';

  @override
  String get landingAdminNoticeAdd => 'Add notice';

  @override
  String get landingAdminNoticeEdit => 'Edit notice';

  @override
  String get landingAdminNoticeSaved => 'Notice saved';

  @override
  String get landingAdminNoticeDeleted => 'Notice deleted';

  @override
  String get landingAdminNoticeDeleteTitle => 'Delete this notice?';

  @override
  String get landingAdminNoticeTitle => 'Title';

  @override
  String get landingAdminNoticeTitleHint => 'e.g. Closed for the holidays';

  @override
  String get landingAdminNoticeBody => 'Message (optional)';

  @override
  String get landingAdminNoticeBodyHint =>
      'e.g. Classes start again on 5 January.';

  @override
  String get landingAdminNoticeLanguageHint =>
      'Shown exactly as typed. Visitors read Indonesian and English, so you may write both.';

  @override
  String get landingAdminNoticeTitleRequired => 'Type a title.';

  @override
  String get landingAdminNoticeDatesWrong =>
      'The end date is before the start date.';

  @override
  String get landingAdminToneHoliday => 'Holiday';

  @override
  String get landingAdminToneInfo => 'Info';

  @override
  String get landingAdminToneImportant => 'Important';

  @override
  String landingAdminShowFrom(String date) {
    return 'From: $date';
  }

  @override
  String landingAdminShowUntil(String date) {
    return 'Until: $date';
  }

  @override
  String get landingAdminClearEnd => 'No end date';

  @override
  String get landingAdminFromNow => 'now';

  @override
  String get landingAdminNoEnd => 'no end';

  @override
  String get landingAdminShowing => 'Showing';

  @override
  String get landingAdminComing => 'Coming';

  @override
  String get landingAdminEnded => 'Ended';

  @override
  String get landingAdminTextsTitle => 'Texts and contacts';

  @override
  String get landingAdminTextsHint => 'The front page itself stays in English.';

  @override
  String get landingAdminHeroChip => 'Label above the headline';

  @override
  String get landingAdminHeroText => 'Text under the headline';

  @override
  String get landingAdminClassTimes => 'Open class times (WIB)';

  @override
  String get landingAdminPhone => 'WhatsApp / phone';

  @override
  String get landingAdminPhoneHelper =>
      'Every WhatsApp button on the front page opens this number.';

  @override
  String get landingAdminAddress => 'Address';

  @override
  String get landingAdminInstagram => 'Instagram';

  @override
  String get landingAdminEmptyKeeps =>
      'Empty a box and save to go back to the original text.';

  @override
  String get landingAdminSave => 'Save';

  @override
  String get landingAdminEdit => 'Edit';

  @override
  String get landingAdminSaved => 'Front page saved';

  @override
  String landingAdminSaveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String get landingAdminPricesNote =>
      'Prices on the front page come from the Price list.';

  @override
  String get landingAdminOpenPriceList => 'Open Price list';

  @override
  String get landingAdminClosePreview => 'Close preview';

  @override
  String get registerPasswordHelper =>
      'At least 8 characters. You use it to sign in.';

  @override
  String get registerPasswordAgain => 'Password again';

  @override
  String get passwordTooEasy =>
      'This password is too easy to guess. Choose another one.';

  @override
  String get firstPasswordTitle => 'Choose your password';

  @override
  String get firstPasswordSubtitle =>
      'You signed in with a one-time or old starting password. Choose your own to keep your account safe.';

  @override
  String get firstPasswordSave => 'Save my password';

  @override
  String get firstPasswordSignOut => 'Sign out';

  @override
  String get firstPasswordNotDefault =>
      'Choose a password other than the starting one.';

  @override
  String get firstPasswordAlreadyChanged =>
      'This account already has its own password. Sign out and sign in with it.';

  @override
  String get teacherTodayNoClasses => 'No classes for you today.';

  @override
  String teacherTodayToMark(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n answers to mark',
      one: '1 answer to mark',
      zero: 'No answers to mark',
    );
    return '$_temp0';
  }

  @override
  String teacherTodaySeats(int booked, int capacity) {
    return '$booked/$capacity booked';
  }

  @override
  String get teacherTodayNow => 'Now';

  @override
  String parentGlanceTitle(String name) {
    return '$name at a glance';
  }

  @override
  String get parentGlanceNoClass => 'No class booked yet';

  @override
  String parentGlanceNextClass(String day, String time) {
    return 'Next class: $day, $time';
  }

  @override
  String get parentGlanceBook => 'Book';

  @override
  String parentGlanceSessionsLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n sessions left',
      one: '1 session left',
      zero: 'No sessions left',
    );
    return '$_temp0';
  }

  @override
  String get parentGlanceAllPaid => 'No bills to pay';

  @override
  String parentGlanceUnpaid(int n, String total) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n bills to pay · $total',
      one: '1 bill to pay · $total',
    );
    return '$_temp0';
  }

  @override
  String get parentGlancePay => 'Pay';

  @override
  String get parentGlanceToday => 'Today';

  @override
  String get parentGlanceTomorrow => 'Tomorrow';

  @override
  String progressPracticeFew(int weeks, int avg) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: 'Practised in $weeks weeks so far',
      one: 'Practised in 1 week so far',
    );
    return '$_temp0, average $avg%. The chart appears after three weeks of practice.';
  }

  @override
  String get adminStaffPasswordNote =>
      'Every new account gets a random one-time password, shown once after you press Create. Give it to the person; at their first sign-in they choose their own.';

  @override
  String get adminStaffPasswordTitle => 'One-time password';

  @override
  String adminStaffPasswordBody(String email) {
    return 'Give this password to $email in person or by WhatsApp. It is shown only once. At their first sign-in they choose their own.';
  }

  @override
  String get loadErrorNotice =>
      'Some information could not load. Check your connection and open the page again. If it keeps happening, tell the admin.';

  @override
  String get errorGeneric =>
      'Something went wrong. Try again; if it keeps happening, tell the admin.';

  @override
  String get errorPermission =>
      'Your account is not allowed to do this. If it should be, ask the admin.';

  @override
  String get errorNetwork =>
      'No connection to the server. Check the internet and try again.';

  @override
  String get errorNotFound => 'This item no longer exists. Refresh the page.';

  @override
  String get errorBusy =>
      'Too many tries for now. Wait a few minutes and try again.';

  @override
  String get errorPrecondition =>
      'This can\'t be done right now (the data changed or is still being prepared). Refresh and try again.';

  @override
  String get a11yShowPassword => 'Show password';

  @override
  String get a11yHidePassword => 'Hide password';

  @override
  String get a11yPlay => 'Play';

  @override
  String get a11yPause => 'Pause';

  @override
  String a11yRateStars(int count) {
    return '$count stars';
  }

  @override
  String get a11yRemovePicture => 'Remove picture';

  @override
  String get a11yPreviousMonth => 'Previous month';

  @override
  String get a11yNextMonth => 'Next month';

  @override
  String get a11yAddDayOff => 'Add day off';

  @override
  String get systemHealthTitle => 'System health';

  @override
  String get systemHealthIntro =>
      'Every background job records each run. A failed job rings the bell at once; the 08:00 check also finds jobs that stopped running and a jump in app errors.';

  @override
  String get systemHealthCheckNow => 'Check now';

  @override
  String get systemHealthAllGood => 'All background jobs are fine.';

  @override
  String systemHealthProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problems',
      one: '1 problem',
    );
    return '$_temp0';
  }

  @override
  String systemHealthChecked(String time) {
    return 'Last check $time';
  }

  @override
  String systemHealthLastOk(String time) {
    return 'Last success $time';
  }

  @override
  String get systemHealthNoRun => 'No run recorded yet';

  @override
  String systemHealthFailed(String time, String error) {
    return 'Failed $time: $error';
  }

  @override
  String get pageLoadFailed =>
      'This page could not be loaded. Check your connection and try again.';

  @override
  String get navGroupPeople => 'People';

  @override
  String get navGroupClasses => 'Classes';

  @override
  String get navGroupLearning => 'Learning';

  @override
  String get navGroupMoney => 'Money';

  @override
  String get navGroupWebsite => 'News & website';

  @override
  String get adminNavCalendar => 'Calendar';

  @override
  String get adminNavApprovals => 'Approvals';

  @override
  String get teacherNavTestsGrades => 'Tests & grades';

  @override
  String get classesBook => 'Book a class';

  @override
  String get classesHistory => 'History & vouchers';

  @override
  String get quickFindButton => 'Find';

  @override
  String get quickFindHint => 'Name, voucher code, or page';

  @override
  String get quickFindPages => 'Pages';

  @override
  String get quickFindPeople => 'People';

  @override
  String get quickFindVouchers => 'Vouchers';

  @override
  String get quickFindPayments => 'Payments';

  @override
  String quickFindNothing(String text) {
    return 'Nothing found for \"$text\". Try the first letters of the name.';
  }

  @override
  String get quickFindStart =>
      'Type a student, parent or teacher name, a voucher code, or the name of a page.';

  @override
  String get dutyMarking => 'Answers to mark';

  @override
  String get dutyPromotion => 'Students ready for the next level';

  @override
  String get twoStepTitle => 'Two-step sign-in';

  @override
  String get twoStepOffHint =>
      'Off. Add a code from your phone, so a stolen password alone is not enough.';

  @override
  String get twoStepOnHint =>
      'On. Signing in asks for a code from your authenticator app.';

  @override
  String get twoStepTurnOn => 'Turn on';

  @override
  String get twoStepTurnOff => 'Turn off';

  @override
  String get twoStepContinue => 'Continue';

  @override
  String get twoStepIntro =>
      'You need an authenticator app on your phone (Google Authenticator, Microsoft Authenticator or similar). First type your password.';

  @override
  String get twoStepOffBody =>
      'Your account will be protected by the password only. Type your password to turn it off.';

  @override
  String get twoStepScan =>
      'Scan this picture with the authenticator app, then type the 6-digit code it shows.';

  @override
  String get twoStepKey => 'Cannot scan? Type this key in the app:';

  @override
  String get twoStepCodeTitle => 'Enter your code';

  @override
  String get twoStepCodeBody =>
      'Open the authenticator app on your phone and type the 6-digit code for Easy Study.';

  @override
  String get twoStepCodeLabel => '6-digit code';

  @override
  String get twoStepWrong => 'That code is not right. Type the newest one.';

  @override
  String get twoStepVerifyEmail =>
      'We sent a link to your email. Open it, then come back and press Turn on again.';

  @override
  String get twoStepNotReady =>
      'Two-step sign-in is not switched on for this project yet.';

  @override
  String get twoStepNowOn => 'Two-step sign-in is on.';

  @override
  String get twoStepNowOff => 'Two-step sign-in is off.';

  @override
  String updateReady(String version) {
    return 'A new version ($version) is ready.';
  }

  @override
  String get updateButton => 'Update';

  @override
  String get updateRefresh => 'Refresh';

  @override
  String get updateLater => 'Later';

  @override
  String updateDownloading(int percent) {
    return 'Downloading the update… $percent%';
  }

  @override
  String get updateDownloadingWait =>
      'Downloading the update. On mobile data this can take a few minutes; keep the app open.';

  @override
  String get updateInstalling => 'Tap Update on the Android screen to finish.';

  @override
  String get updateFailed => 'The download did not finish.';

  @override
  String get updateAllowHelp =>
      'First let Easy Study install its update: tap Allow, switch on “Allow from this source”, then come back. The update carries on by itself.';

  @override
  String get updateAllow => 'Allow';

  @override
  String get updateNotFinished =>
      'The update did not finish. Tap Update to try again.';

  @override
  String stayDialogTitle(String name) {
    return 'How long did $name stay?';
  }

  @override
  String get stayDialogHelp =>
      'Only a record: the voucher still uses one session for this class.';

  @override
  String stayWholeClass(String length) {
    return 'Whole class ($length)';
  }

  @override
  String staySaved(String name, String length) {
    return '$name: $length recorded.';
  }

  @override
  String stayOfClass(String stayed, String length) {
    return '$stayed of $length';
  }

  @override
  String get stayTooltip => 'How long the student stayed';

  @override
  String get liveClassesTitle => 'Class';

  @override
  String get liveClassesNow => 'In class now';

  @override
  String get liveClassesLater => 'Later today';

  @override
  String get liveClassesToConclude => 'To conclude';

  @override
  String get liveClassesToConcludeHelp =>
      'These classes have ended but are not concluded yet. Open one to check the students and conclude it.';

  @override
  String get liveClassesNone => 'No class is running now.';

  @override
  String get liveClassesNoneLater => 'No more classes today.';

  @override
  String get liveClassesAllConcluded =>
      'Every class that ended has been concluded.';

  @override
  String liveClassesStudents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students',
      one: '1 student',
    );
    return '$_temp0';
  }

  @override
  String liveClassesEndsIn(String time) {
    return 'Ends $time';
  }

  @override
  String get liveClassesConclude => 'Conclude';

  @override
  String get termSheetTitle => 'Term sheet';

  @override
  String get termSheetPrintTitle => 'DAFTAR TERM MURID EASY STUDY';

  @override
  String termSheetGroupTitle(int size) {
    return '$size × PERTEMUAN';
  }

  @override
  String get termSheetNo => 'No';

  @override
  String get termSheetStudent => 'Student';

  @override
  String get termSheetPinyinName => 'Pinyin name';

  @override
  String get termSheetChineseName => 'Chinese name';

  @override
  String get termSheetLatinName => 'Indonesian name';

  @override
  String get termSheetVoucher => 'Voucher';

  @override
  String get termSheetPrice => 'Price';

  @override
  String termSheetPriceTitle(String code) {
    return 'Price note · $code';
  }

  @override
  String get termSheetPriceHelp =>
      'Free text, e.g. BARU for the new price list. Leave empty to clear.';

  @override
  String get termSheetPriceTooltip => 'Type a price note';

  @override
  String get termSheetLeft => 'Left';

  @override
  String get termSheetPrinted => 'Printed';

  @override
  String get termSheetPdf => 'PDF';

  @override
  String get termSheetExcel => 'Excel';

  @override
  String termSheetWithFinished(int days) {
    return 'Also finished (last $days days)';
  }

  @override
  String get termSheetLegendFinished => 'Nothing left';

  @override
  String get termSheetLegendLastOne => '1 left';

  @override
  String get termSheetLegendPaper => 'used, no date (paper or typed)';

  @override
  String get termSheetLegendBooked => 'booked, not taken yet';

  @override
  String get termSheetEmpty => 'No active vouchers.';

  @override
  String get testsStillRunning =>
      'The test is still running. Finish or send this part first.';

  @override
  String get testsSending => 'Sending your answers… Do not close this page.';

  @override
  String get testsTryAgain => 'Try again';

  @override
  String get testsBackToTests => 'Back to Tests';

  @override
  String get testsSendFailedTitle => 'Your answers have not been sent yet';

  @override
  String get testsSendFailedBody =>
      'They are kept on this device. Check the internet connection, then press Send again. If it keeps failing, tell your teacher.';

  @override
  String get testsSendAgain => 'Send again';

  @override
  String get testsRecordingNeedsTap =>
      'Your device did not start the recording by itself.';

  @override
  String get testsRecordingPaused =>
      'The recording stopped. Tap to continue where the clock is.';

  @override
  String get testsStartRecording => 'Tap to start the recording';

  @override
  String get testsRecordingFailed => 'The recording could not load.';

  @override
  String get playImageFailed => 'The picture did not load. Tell your teacher.';

  @override
  String testsTimeWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes left in this part',
      one: '1 minute left in this part',
    );
    return '$_temp0';
  }

  @override
  String testsPartSent(int part) {
    return 'Part $part sent.';
  }

  @override
  String testsPartTimeUp(int part) {
    return 'Time is up for part $part. Your answers in it were sent; the next part has started.';
  }

  @override
  String get playAnswersRestored => 'Your earlier answers were put back.';

  @override
  String get quizTitle => 'Quiz';

  @override
  String get quizEntryBody =>
      'Level up your HSK words: 10 questions a level, 7 right to pass.';

  @override
  String get quizPlay => 'Play';

  @override
  String get quizHomeIntro =>
      'Each level has 10 questions about HSK words. Get 7 right to open the next level. Every 10th level is an exam: pass it to go on.';

  @override
  String get quizCredits =>
      'Word lists and Indonesian meanings: Easy Study (HSK 3.0). English meanings: CC-CEDICT (CC BY-SA 4.0) via complete-hsk-vocabulary (MIT).';

  @override
  String get quizStartFailed => 'The Quiz could not be opened.';

  @override
  String get quizTryAgain => 'Try again';

  @override
  String quizPathTitle(int hsk) {
    return 'HSK $hsk Quiz';
  }

  @override
  String quizLevelsProgress(int done, int total) {
    return '$done of $total levels passed';
  }

  @override
  String get quizLockedHsk => 'Opens when you reach this HSK level.';

  @override
  String quizContinueLevel(int level) {
    return 'Play level $level';
  }

  @override
  String quizLevel(int level) {
    return 'Level $level';
  }

  @override
  String quizExamLevel(int level) {
    return 'Exam · level $level';
  }

  @override
  String get quizLevelLocked => 'Pass the level before to open this one.';

  @override
  String get quizChecking => 'Checking your answers…';

  @override
  String get quizNotOpen => 'This level is not open yet.';

  @override
  String quizQuestionOf(int n, int total) {
    return 'Question $n of $total';
  }

  @override
  String get quizAskMeaning => 'What does it mean?';

  @override
  String get quizAskHanzi => 'Which word means this?';

  @override
  String get quizAskPinyin => 'Which pinyin is right?';

  @override
  String get quizAskReading => 'Which word is read like this?';

  @override
  String get quizPassed => 'Level passed!';

  @override
  String quizNotPassed(int pass, int total) {
    return 'Not yet: you need $pass of $total right.';
  }

  @override
  String get quizExamPassed => 'Exam passed! The next levels are open.';

  @override
  String quizExamNotPassed(int pass, int total) {
    return 'Pass this exam ($pass of $total right) to open the next levels.';
  }

  @override
  String quizScore(int correct, int total) {
    return '$correct / $total right';
  }

  @override
  String get quizPathDone => 'You finished this HSK path!';

  @override
  String get quizNextLevel => 'Next level';

  @override
  String get quizBackToMap => 'Back to the map';

  @override
  String get quizReview => 'Answers';

  @override
  String get quizNoAnswer => 'No answer';

  @override
  String quizYourAnswer(String answer) {
    return 'Your answer: $answer';
  }

  @override
  String get quizAskListen => 'Which word did you hear?';

  @override
  String get quizPlaySound => 'Play the sound';

  @override
  String get quizHearWord => 'Hear the word';

  @override
  String get quizMistakesTitle => 'Practise my mistakes';

  @override
  String quizMistakesLeft(int n) {
    return 'Missed words: $n';
  }

  @override
  String get quizMistakesCleared => 'All mistakes cleared. Well done!';

  @override
  String get quizNoMistakes =>
      'No words to practise right now. Words you get wrong in a level come here.';

  @override
  String get quizPractiseAgain => 'Practise again';

  @override
  String get quizProgressNone => 'Has not played the Quiz yet.';

  @override
  String quizProgressExams(int passed, int total) {
    return 'Exams passed: $passed of $total';
  }

  @override
  String quizProgressLast(String date) {
    return 'Last played $date';
  }

  @override
  String get playAllQuestions => 'All questions';

  @override
  String get playLegendOpen => 'Not answered';

  @override
  String playFirstUnanswered(int n) {
    return 'Go to question $n';
  }

  @override
  String get playReviewAll => 'All';

  @override
  String playReviewWrongOnly(int n) {
    return 'Wrong ($n)';
  }

  @override
  String get playStory => 'Story';

  @override
  String playBlank(int n) {
    return 'Blank $n';
  }

  @override
  String playQuestionsOf(int from, int to, int total) {
    return 'Questions $from–$to of $total';
  }

  @override
  String get paperFilesTitle => 'Scan a paper';

  @override
  String get paperFileQuestions => 'Question paper (PDF)';

  @override
  String get paperFileAnswers => 'Answer sheet (PDF)';

  @override
  String get paperFileListening => 'Listening recording (MP3)';

  @override
  String get paperFileNeeded => 'Needed';

  @override
  String get paperFileOptional => 'Optional (can be added later)';

  @override
  String get paperFileChoose => 'Choose';

  @override
  String get paperFileChange => 'Change';

  @override
  String get paperFileRemove => 'Remove';

  @override
  String get paperFilesNote =>
      'The paper is read first and you check it. After saving, the recording is put on the listening questions and the answer sheet opens to be checked. An Exercise Book is recognised by itself, with the answers on its own key pages.';

  @override
  String get paperFilesStart => 'Read the paper';

  @override
  String get paperRecordingAdded => 'Listening recording added.';

  @override
  String bankMissingAnswers(int count) {
    return '$count without an answer';
  }

  @override
  String bankMissingAnswersTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions have no answer yet',
      one: '1 question has no answer yet',
    );
    return '$_temp0';
  }

  @override
  String bankMissingAnswersHelp(String numbers) {
    return 'Question $numbers. Add the answers with Answer key (type or paste), the answer sheet PDF, or Edit on the question.';
  }

  @override
  String get bankAnswersRequired =>
      'Every question needs its answer before a test code or an assignment.';

  @override
  String get bankAddAnswers => 'Add answers';

  @override
  String paperMissingAnswersBody(String numbers) {
    return 'The scan has no answer for question $numbers. Add them now? You can also do it later on the worksheet.';
  }

  @override
  String get quizEdTitle => 'Quiz words';

  @override
  String get quizEdSaveFailed => 'Not saved:';

  @override
  String get quizEdDeleted => 'Word deleted.';

  @override
  String get quizEdSaved => 'Saved.';

  @override
  String quizEdImported(int count) {
    return '$count words saved.';
  }

  @override
  String quizEdResetTitle(int hsk) {
    return 'Back to the built-in HSK $hsk list?';
  }

  @override
  String quizEdResetBody(int count) {
    return 'Your changes to this level are replaced by the built-in list ($count words). Students keep their level numbers.';
  }

  @override
  String get quizEdReset => 'Back to built-in list';

  @override
  String get quizEdResetDone => 'Built-in list restored.';

  @override
  String get quizEdRulesSaved => 'Rules saved.';

  @override
  String get quizEdSearch => 'Search Chinese, pinyin or meaning';

  @override
  String get quizEdAdd => 'Add word';

  @override
  String get quizEdImport => 'Import list';

  @override
  String quizEdListInfo(int words, int levels) {
    return '$words words · $levels levels';
  }

  @override
  String get quizEdBuiltIn => 'built-in list';

  @override
  String get quizEdEdited => 'edited';

  @override
  String quizEdNoEnglishCount(int count) {
    return '$count without English';
  }

  @override
  String get quizEdNoMatch => 'No word matches.';

  @override
  String quizEdHskCount(int hsk, int count) {
    return 'HSK $hsk · $count';
  }

  @override
  String get quizEdRules => 'Quiz rules';

  @override
  String quizEdRulesLine(int perLevel, int questions, int pass, int every) {
    return '$perLevel new words a level · $questions questions · $pass right to pass · an exam every $every levels';
  }

  @override
  String get quizEdChange => 'Change';

  @override
  String get quizEdNoEnglish => 'No English yet: students see Indonesian only';

  @override
  String get quizEdNeedHanzi => 'Chinese characters (up to 16)';

  @override
  String get quizEdNeedPinyin => 'Pinyin is needed';

  @override
  String get quizEdNeedMeaning => 'Type a meaning';

  @override
  String quizEdDeleteTitle(String word) {
    return 'Delete $word?';
  }

  @override
  String get quizEdDeleteBody =>
      'The words after it move up one place, so later levels change a little.';

  @override
  String get quizEdDelete => 'Delete';

  @override
  String get quizEdAddTitle => 'Add a word';

  @override
  String get quizEdEditTitle => 'Edit word';

  @override
  String get quizEdHanzi => 'Chinese (simplified)';

  @override
  String get quizEdPinyin => 'Pinyin';

  @override
  String get quizEdIndonesian => 'Indonesian meaning';

  @override
  String get quizEdEnglish => 'English meaning';

  @override
  String get quizEdMeaningHelp => 'Separate meanings with ;';

  @override
  String get quizEdNotWordFile => 'This is not a Word file (.docx).';

  @override
  String quizEdImportTitle(int hsk) {
    return 'Import the HSK $hsk list';
  }

  @override
  String get quizEdImportHelp =>
      'Choose a Word file with one word per line (爱 = ài → Cinta; Suka) or paste the lines. From a spreadsheet: Chinese, pinyin, Indonesian and English in columns. A word with no English gets it from the built-in list when it is there.';

  @override
  String get quizEdChooseFile => 'Choose file';

  @override
  String get quizEdPasteLabel => 'Or paste the words here';

  @override
  String quizEdImportRead(int words, int skipped) {
    String _temp0 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other: '$skipped lines',
      one: '1 line',
    );
    return '$words words read, $_temp0 skipped';
  }

  @override
  String quizEdImportReplaces(int current, int count) {
    return 'The $current words now on this level are replaced by these $count. Students keep their level numbers.';
  }

  @override
  String get quizEdReplaceList => 'Replace the list';

  @override
  String get quizEdRulesTitle => 'Quiz rules';

  @override
  String get quizEdPerLevel => 'New words per level';

  @override
  String get quizEdQuestions => 'Questions per level';

  @override
  String get quizEdPass => 'Right answers to pass';

  @override
  String quizEdPassHelp(int questions) {
    return '1 to $questions';
  }

  @override
  String get quizEdExamEvery => 'An exam every … levels';

  @override
  String quizEdRange(int min, int max) {
    return '$min to $max';
  }

  @override
  String get quizEdRulesMoveNote =>
      'Changing new words per level or the exam spacing changes which words each level has. Students keep their level numbers.';

  @override
  String get quizEdRulesDefault => 'Defaults';

  @override
  String quizEdFilterAll(int count) {
    return 'All words ($count)';
  }

  @override
  String quizEdFilterNoEnglish(int count) {
    return 'Without English ($count)';
  }

  @override
  String get quizEdColNo => 'No.';

  @override
  String get quizEdColLevel => 'Level';

  @override
  String get quizEdColWord => 'Word';

  @override
  String get quizEdColIndonesian => 'Indonesian';

  @override
  String get quizEdColEnglish => 'English';

  @override
  String get quizEdColActions => 'Actions';

  @override
  String get quizEdEdit => 'Edit';

  @override
  String get quizEdAddEnglish => 'Add English';

  @override
  String get quizEdAllHaveEnglish =>
      'Every word of this HSK level has an English meaning.';

  @override
  String get updateTryBrowser => 'Download in browser';

  @override
  String get updateCheck => 'Check for updates';

  @override
  String get updateNewest => 'You have the newest version.';

  @override
  String get updateCheckFailed =>
      'Could not check for updates. Try again later.';

  @override
  String get levelMoveUp => 'Move up';

  @override
  String get levelMoveDown => 'Move down';

  @override
  String get levelDownHelp =>
      'The level goes down at once. The student and a linked parent are told the new level (not the reason), the reason is kept in the level history, and the code count starts again.';

  @override
  String get levelBottom =>
      'This student is already at the lowest level, or has no level yet.';

  @override
  String levelDownConfirm(String level) {
    return 'Move down to $level';
  }

  @override
  String levelMovedDown(String level) {
    return 'Done. The student is now $level.';
  }

  @override
  String get routeTitleExerciseResults => 'Exercise results';

  @override
  String get routeTitleExerciseReview => 'Answers and review';

  @override
  String get routeTitleExplanations => 'Explanations';

  @override
  String get mistakesTitle => 'My mistakes';

  @override
  String mistakesCardTitle(int n) {
    return 'My mistakes ($n)';
  }

  @override
  String mistakesDueToday(int n) {
    return '$n to practise today';
  }

  @override
  String mistakesNextDue(String date) {
    return 'Nothing to practise today. The next ones come back on $date.';
  }

  @override
  String get mistakesPractise => 'Practise';

  @override
  String activityPracticeWaiting(String title) {
    return 'Practice: $title · waiting for marking';
  }

  @override
  String activityHandedIn(String name) {
    return '$name handed in an exercise · waiting for marking';
  }

  @override
  String get activitySubmittedWaiting =>
      'Practice submitted · waiting for marking';

  @override
  String get notificationKindRegistration => 'Registration';

  @override
  String get notificationKindSession => 'Class';

  @override
  String get notificationKindGrading => 'Score';

  @override
  String get notificationKindReminder => 'Reminder';

  @override
  String get notificationKindPromotion => 'Level';

  @override
  String get notificationKindProgress => 'Progress';

  @override
  String get notificationKindHomework => 'Homework';

  @override
  String get notificationKindAnnouncement => 'News';

  @override
  String get notificationKindSystem => 'System';

  @override
  String get scoreSummaryGood =>
      'Good work! Have a look at the ones you missed.';

  @override
  String get scoreSummaryHard =>
      'This one was hard. Read the answers below, and ask your teacher about anything that is not clear.';

  @override
  String reviewSentWaiting(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Sent. Your teacher will mark $n answers',
      one: 'Sent. Your teacher will mark 1 answer',
    );
    return '$_temp0';
  }

  @override
  String reviewWaitingStaff(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n answers wait for marking',
      one: '1 answer waits for marking',
    );
    return '$_temp0';
  }

  @override
  String reviewSoFar(int right, int checked) {
    return 'So far: $right of $checked right';
  }

  @override
  String reviewPractiseWrong(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Practise the $n wrong ones',
      one: 'Practise the wrong one',
    );
    return '$_temp0';
  }

  @override
  String get reviewNotAllSaved =>
      'This attempt was sent before the app kept the answers. You see what was right or wrong and the right answers, but not what was answered.';

  @override
  String reviewMissingQuestions(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n questions are no longer in the question bank and are not shown.',
      one: '1 question is no longer in the question bank and is not shown.',
    );
    return '$_temp0';
  }

  @override
  String reviewMistakesLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n questions are still in My mistakes. They come back until you know them.',
      one:
          '1 question is still in My mistakes. It comes back until you know it.',
    );
    return '$_temp0';
  }

  @override
  String get reviewMistakesNone => 'My mistakes is empty now. Well done!';

  @override
  String get reviewNoKey => 'No answer key yet, not counted.';

  @override
  String reviewAlsoRight(String answers) {
    return 'Also right: $answers';
  }

  @override
  String reviewAnswerOf(String answer) {
    return 'Answer: $answer';
  }

  @override
  String get reviewYourAnswerPicture => 'Your answer';

  @override
  String get reviewAnswerPicture => 'Answer';

  @override
  String get reviewRightAnswerPicture => 'Correct answer';

  @override
  String get reviewWaitingMark => 'Waiting to be marked';

  @override
  String get reviewHalfRight => 'Nearly right: half marks';

  @override
  String reviewMarks(String points, String max) {
    return 'Marks: $points of $max points';
  }

  @override
  String reviewMarkedBy(String name) {
    return 'Marked by $name';
  }

  @override
  String get reviewComment => 'Comment';

  @override
  String get reviewCorrection => 'Corrected text';

  @override
  String reviewWords(int n) {
    return 'Words ($n)';
  }

  @override
  String get reviewScript => 'Listening script';

  @override
  String get reviewAudioBack => 'Back 5 seconds';

  @override
  String get reviewAudioForward => 'Forward 5 seconds';

  @override
  String get reviewAudioSpeed => 'Speed';

  @override
  String get reviewAudioFailed => 'The recording did not load.';

  @override
  String get reviewLoadFailed => 'Could not open the review';

  @override
  String get reviewAttemptOpen =>
      'You have started this exam again. Finish the open attempt first, then the review opens.';

  @override
  String reviewPicture(String letter) {
    return 'Picture $letter';
  }

  @override
  String get assignDifferentDates => 'Different dates';

  @override
  String get assignDueLabel => 'Due date';

  @override
  String get assignChooseDate => 'Choose a date';

  @override
  String get assignClearDate => 'Clear the due date';

  @override
  String get assignDifferentDatesHint =>
      'The students have different due dates. Choose a date to give every ticked student the same one; otherwise new students get no due date.';

  @override
  String assignDateChangeHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students who already have it get this date too.',
      one: '1 student who already has it gets this date too.',
    );
    return '$_temp0';
  }

  @override
  String assignOutcomeAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students added',
      one: '1 student added',
    );
    return '$_temp0';
  }

  @override
  String assignOutcomeDates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count due dates changed',
      one: '1 due date changed',
    );
    return '$_temp0';
  }

  @override
  String assignOutcomeRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students removed',
      one: '1 student removed',
    );
    return '$_temp0';
  }

  @override
  String get assignOutcomePublished => 'Published';

  @override
  String get assignOutcomeNothing => 'Nothing changed.';

  @override
  String get assignOutcomeStillDraft =>
      'The exercise is still a draft, so students cannot see it yet.';

  @override
  String get assignDraftNote =>
      'This exercise is a draft. Students see it only after it is published.';

  @override
  String get assignPublishAndAssign => 'Publish and assign';

  @override
  String get assignKeepDraft => 'Save, keep as draft';

  @override
  String get assignFinished => 'finished';

  @override
  String assignRowDue(String date) {
    return 'due $date';
  }

  @override
  String get assignRowNoDue => 'no due date';

  @override
  String get packageProblemTitle => 'Not ready for students yet';

  @override
  String get packageProblemBody =>
      'Every question needs its answer, and listening questions need their recording, before students can do this exercise.';

  @override
  String get packageProblemOrDraft =>
      'You can also save it as a draft (turn off Published) and finish it later.';

  @override
  String packageProblemAnswers(int count, String numbers) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'No answers yet: questions $numbers',
      one: 'No answer yet: question $numbers',
    );
    return '$_temp0';
  }

  @override
  String get packageProblemAnswerSingle => 'No answer yet';

  @override
  String get packageProblemRecording => 'Needs its listening recording';

  @override
  String get packageProblemOpenSheet => 'Open worksheet';

  @override
  String packageMissingAnswers(int count) {
    return 'Missing answers ($count)';
  }

  @override
  String get exResultsTabStudents => 'Students';

  @override
  String get exResultsTabQuestions => 'Questions';

  @override
  String get exResultsNotFound => 'This exercise was deleted';

  @override
  String get exResultsNotAssigned => 'Not assigned to anyone yet';

  @override
  String get exResultsNotAssignedHint =>
      'Assign the exercise on the Exercises tab; the students then appear here.';

  @override
  String get exResultsAll => 'All';

  @override
  String get exResultsNotFinished => 'Not finished';

  @override
  String get exResultsLate => 'Late';

  @override
  String get exResultsWaiting => 'Waiting for marking';

  @override
  String get exResultsDone => 'Done';

  @override
  String exResultsCount(String label, int count) {
    return '$label ($count)';
  }

  @override
  String get exResultsNobodyHere => 'No students in this group';

  @override
  String get exResultsStudent => 'Student';

  @override
  String get exResultsFirstTry => 'First try';

  @override
  String get exResultsBest => 'Best';

  @override
  String get exResultsTries => 'Tries';

  @override
  String get exResultsUnassigned => 'not assigned any more';

  @override
  String exResultsRemind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind $count students',
      one: 'Remind 1 student',
    );
    return '$_temp0';
  }

  @override
  String get exResultsRemindHint =>
      'Rings the bell of every student without a result, at most once a day.';

  @override
  String exResultsReminded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reminder sent to $count students.',
      one: 'Reminder sent to 1 student.',
      zero: 'No reminder sent.',
    );
    return '$_temp0';
  }

  @override
  String exResultsRemindSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count students were already reminded today or have just finished.',
      one: '1 student was already reminded today or has just finished.',
    );
    return '$_temp0';
  }

  @override
  String exResultsAttempts(String name) {
    return 'Attempts of $name';
  }

  @override
  String get exResultsQuestionsIntro =>
      'Each student\'s first try, hardest question first. Repeats and tests sent after the time ran out are not counted.';

  @override
  String get exResultsNoQuestions => 'No results per question yet';

  @override
  String get exResultsNoQuestionsHint =>
      'They appear when the first student sends this exercise.';

  @override
  String exResultsQuestionNo(int number) {
    return 'Question $number';
  }

  @override
  String exResultsRightOf(int right, int total) {
    return '$right of $total students right';
  }

  @override
  String exResultsMarkedAverage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Average mark of $count students',
      one: 'Average mark of 1 student',
    );
    return '$_temp0';
  }

  @override
  String exResultsWaitingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count answers wait for marking',
      one: '1 answer waits for marking',
    );
    return '$_temp0';
  }

  @override
  String get markingComment => 'Comment for the student (optional)';

  @override
  String get markingCorrection => 'Corrected text (optional)';

  @override
  String get markingFeedbackHint => 'The student sees both with the mark.';

  @override
  String get markingPhraseWordOrder => 'Check the word order.';

  @override
  String get markingPhraseCharacters => 'Check how the characters are written.';

  @override
  String get markingPhraseTones => 'Check the tones.';

  @override
  String get markingPhraseMeasure => 'Check the measure word.';

  @override
  String get markingPhraseLonger => 'Write a little more.';

  @override
  String get markingPhraseGood => 'Good work!';

  @override
  String get bankInUseTitle => 'Still in use, not deleted';

  @override
  String get bankInUseBody =>
      'Exercises and tests read their questions from the bank, so deleting here would take questions out of them. Remove the worksheet or question from the ones below first, or edit it instead.';

  @override
  String bankInUseExercises(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n exercises',
      one: '1 exercise',
    );
    return '$_temp0';
  }

  @override
  String bankInUseTestCodes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n test codes',
      one: '1 test code',
    );
    return '$_temp0';
  }

  @override
  String bankDeleteFailed(String error) {
    return 'Could not delete: $error';
  }

  @override
  String bankImportReplaceInUse(String names) {
    return 'Not replaced: this worksheet or its questions are still used in: $names. Take it out of there first, or edit its questions in the bank instead.';
  }

  @override
  String bankTextOrderAlso(String segments, String also) {
    return 'Order: $segments · also right: $also';
  }

  @override
  String get bankTextNoAnswerYet => 'No answer yet';

  @override
  String bankTextWordsNoOrder(String segments) {
    return 'Words: $segments · right order not set yet';
  }

  @override
  String get bankEditorNoAnswerYet =>
      'This question was saved without its answer. Set the right answer here, then save.';

  @override
  String get bankEditorOtherOrders => 'Other correct orders (optional)';

  @override
  String get bankEditorOtherOrdersHelper =>
      'One whole sentence per line, with the same parts, for example 我明天去北京. Each gets full marks.';

  @override
  String bankEditorOtherOrderWrong(String sentence) {
    return '“$sentence” does not use exactly the sentence parts above.';
  }

  @override
  String explanationsCount(int done, int total) {
    return 'Explanations $done / $total';
  }

  @override
  String get explanationsCardHelp =>
      'Why each answer is right. Students see it on the result page.';

  @override
  String get explanationsWrite => 'Write explanations';

  @override
  String get explanationsView => 'View explanations';

  @override
  String get explanationsPageHelp =>
      'Write why the answer is right, in one or two short sentences. Students see it after they send their answers, never before. Leave a box empty when it needs no explanation.';

  @override
  String get explanationsReadOnly =>
      'Only the admin, or the teacher who made this worksheet, can change these, on the web.';

  @override
  String get explanationsPaste => 'Paste many';

  @override
  String get explanationsPasteHint =>
      'One line per question: its number, a full stop, then the explanation. The boxes are filled in; check them, then press Save.';

  @override
  String get explanationsPasteFill => 'Fill in';

  @override
  String get explanationsPasteNone =>
      'No line starts with a question number, such as “12. text”.';

  @override
  String explanationsPasted(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n explanations filled in. Check them, then save.',
      one: '1 explanation filled in. Check it, then save.',
    );
    return '$_temp0';
  }

  @override
  String explanationsPasteUnknown(String numbers) {
    return 'Not on this worksheet: $numbers.';
  }

  @override
  String get explanationsSave => 'Save';

  @override
  String explanationsSaveCount(int n) {
    return 'Save ($n)';
  }

  @override
  String explanationsSaved(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n explanations saved.',
      one: '1 explanation saved.',
    );
    return '$_temp0';
  }

  @override
  String explanationsSaveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String playAllAnsweredTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'All $n answered. Send now?',
      one: 'Your answer is ready. Send now?',
    );
    return '$_temp0';
  }

  @override
  String get playLeaveBodyPractice =>
      'Your answers are not sent yet. They are kept on this device for 14 days, so you can come back and finish.';

  @override
  String get playLeaveBodyMistakes =>
      'This practice is not saved if you leave now. You can start it again later.';

  @override
  String playAnswersDropped(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          'This exercise was changed: $n of your earlier answers were removed.',
      one: 'This exercise was changed: 1 of your earlier answers was removed.',
    );
    return '$_temp0';
  }

  @override
  String get playClockStartsInfo =>
      'The clock starts when you press Start. When the time is up, your answers are sent.';

  @override
  String get playAudioFailed => 'The recording did not load.';

  @override
  String get playAudioRestart => 'Play from the start';

  @override
  String get playAudioBack5 => 'Back 5 seconds';

  @override
  String get playAudioForward5 => 'Forward 5 seconds';

  @override
  String get playAudioPosition => 'Position in the recording';

  @override
  String get playAudioSpeed => 'Speed';

  @override
  String get playMistakesNoneTitle => 'Nothing to practise now';

  @override
  String get playMistakesNoneSubtitle =>
      'Questions you got wrong come back here on the day they are due.';

  @override
  String get assignPastDateHint =>
      'This due date has passed. New students get no due date unless you choose a new one.';

  @override
  String get bankEditorAnswerCheckTitle => 'Is this the right answer?';

  @override
  String get bankEditorAnswerCheckBody =>
      'This question was saved without its answer, and you did not change it:';

  @override
  String get bankEditorAnswerCheckYes => 'Yes, it is right';

  @override
  String get bankEditorAnswerCheckNo => 'Not yet';

  @override
  String get parentExercisesTitle => 'Latest exercises';

  @override
  String get studentHomeNoLevel =>
      'The centre sets your HSK level. If it is not set yet, ask us.';

  @override
  String get todayHomeworkOverdue => 'Homework is overdue';

  @override
  String todayHomeworkDue(String day) {
    return 'Homework due: $day';
  }

  @override
  String get todayHomework => 'Homework to do';

  @override
  String get todayQuizTitle => 'Learn new HSK words';

  @override
  String get todayPlayQuiz => 'Play the Quiz';

  @override
  String get contactChat => 'Chat with us';

  @override
  String get contactAskClass => 'Ask about this class';

  @override
  String contactClassMessage(String when) {
    return 'Question about my class on $when';
  }

  @override
  String get quizNewWords => 'New words';

  @override
  String quizWordOf(int n, int total) {
    return '$n of $total';
  }

  @override
  String get quizWordBack => 'Back';

  @override
  String get quizWordNext => 'Next';

  @override
  String get quizSkipWords => 'Skip the words';

  @override
  String get quizStartQuestions => 'Start the questions';

  @override
  String get quizWordsButton => 'Words';

  @override
  String quizWordsTitle(int hsk) {
    return 'HSK $hsk words';
  }

  @override
  String get quizWordsIntro => 'The words of the levels you have opened.';

  @override
  String get quizWordsFailed => 'The words could not be opened.';

  @override
  String quizMistakesDueButton(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n words',
      one: '1 word',
    );
    return 'Practise my mistakes ($_temp0 today)';
  }

  @override
  String quizMistakesNext(String date) {
    return 'Missed words: the next ones come back on $date.';
  }

  @override
  String get quizMistakesAnyway => 'Practise now';

  @override
  String quizMistakesDueLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n words',
      one: '1 word',
    );
    return '$_temp0 left to practise today.';
  }

  @override
  String quizMistakesRest(String date) {
    return 'Done for today. The next words come back on $date.';
  }

  @override
  String get previewTitle => 'Preview';

  @override
  String get previewIntro =>
      'See the app the way a student, a teacher or a parent sees it. You stay signed in as admin, and no one else\'s data is changed.';

  @override
  String previewBar(String name) {
    return 'Preview: $name. Nothing is changed.';
  }

  @override
  String previewBarViewing(String name) {
    return 'Viewing as $name. You can look, nothing is changed.';
  }

  @override
  String get previewBack => 'Back to admin';

  @override
  String get previewAddStudent => 'Add Admin Student';

  @override
  String get previewAddTeacher => 'Add Admin Teacher';

  @override
  String get previewAddParent => 'Add Admin Parent';

  @override
  String get previewParentChildren =>
      'Your Admin Student is shown as the child.';

  @override
  String get previewParentNoChild =>
      'No child yet. Add an Admin Student to see one.';

  @override
  String get previewOpen => 'Open';

  @override
  String get previewRemove => 'Remove';

  @override
  String previewRemoveConfirm(String name) {
    return 'Remove $name? Its Quiz progress is deleted too. Real people are not affected.';
  }

  @override
  String get previewViewAsStudent => 'View as this student';

  @override
  String get previewViewAsTeacher => 'View as this teacher';

  @override
  String get previewViewAsParent => 'View as this parent';

  @override
  String get previewNotAllowed =>
      'This is only a preview, so this is not available here.';

  @override
  String get previewNotSaved => 'Preview: this result is not saved.';

  @override
  String get previewEnded =>
      'The preview has ended. You are back in the admin app.';

  @override
  String get previewOpenedElsewhere =>
      'This preview was opened in another tab or device, so it closed here.';

  @override
  String get previewEmpty =>
      'You have no preview accounts yet. Add one to see the app as a student, a teacher or a parent.';

  @override
  String get previewSampleHomework =>
      'Sample homework: the newest published exercises.';

  @override
  String get previewName => 'Name';

  @override
  String previewLimit(int max) {
    return 'You have $max preview accounts, which is the most. Remove one to add another.';
  }

  @override
  String get bookCheckTitle => 'Check the exercise book';

  @override
  String bookCheckSheets(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count worksheets',
      one: '1 worksheet',
    );
    return '$_temp0';
  }

  @override
  String bookCheckAnswersFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count answers found',
      one: '1 answer found',
    );
    return '$_temp0';
  }

  @override
  String get bookCheckAllAnswered => 'Every question has its answer.';

  @override
  String bookCheckMissingAnswers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions still have no answer.',
      one: '1 question still has no answer.',
    );
    return '$_temp0 You can fill them in here, or save now and fill them in later: students cannot get a worksheet until its answers are complete.';
  }

  @override
  String get bookCheckTeacherMarks =>
      'A teacher marks these answers, so no key is needed.';

  @override
  String get bookCheckKeyOtherBook =>
      'The answer PDF you chose belongs to another book, so its answers were not used.';

  @override
  String bookCheckUnreadPages(String pages) {
    return 'Some text could not be read on these pages of the PDF: $pages. Compare them with the book.';
  }

  @override
  String get bookCheckTickAll => 'Tick all';

  @override
  String get bookCheckUntickAll => 'Untick all';

  @override
  String get bookCheckLoading =>
      'Checking what is already in the question bank…';

  @override
  String get bookCheckLoadFailed =>
      'Could not check the question bank, so nothing can be saved yet.';

  @override
  String get bookCheckInBank => 'Already in the bank: will be replaced';

  @override
  String bookCheckInBankHelp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count questions in the bank now are',
      one: 'The 1 question in the bank now is',
    );
    return '$_temp0 deleted when you save, with every change made there. Untick this worksheet to keep them.';
  }

  @override
  String get bookCheckInUse => 'In use';

  @override
  String bookCheckInUseHelp(String names) {
    return 'Already in the bank and used by: $names. It cannot be replaced, so this one is not saved.';
  }

  @override
  String get bookCheckSaved => 'Saved';

  @override
  String bookCheckWithoutAnswer(int count) {
    return '$count without an answer';
  }

  @override
  String get bookCheckShow => 'Show the questions';

  @override
  String get bookCheckHide => 'Hide the questions';

  @override
  String bookCheckIssueMissingAnswer(String numbers) {
    return 'Questions without a printed answer: $numbers.';
  }

  @override
  String bookCheckIssueNotMatched(String numbers) {
    return 'The printed answer does not fit the question, so it was not used: $numbers.';
  }

  @override
  String bookCheckIssueMissingQuestion(String numbers) {
    return 'Printed numbers that were not found on the page: $numbers.';
  }

  @override
  String bookCheckIssueMissingChoices(String numbers) {
    return 'Questions with fewer choices than the others: $numbers.';
  }

  @override
  String bookCheckIssueMissingPicture(String numbers) {
    return 'Questions without a picture: $numbers.';
  }

  @override
  String bookCheckIssueLeftOut(String numbers) {
    return 'In the book but not added, because the app has no question of this kind: $numbers.';
  }

  @override
  String get bookCheckIssueExtraTask =>
      'The page also has a small extra task (for example writing the pinyin or making sentences). It was not added.';

  @override
  String bookCheckIssueExtraAnswers(String numbers) {
    return 'On the answer page but not on this worksheet: $numbers.';
  }

  @override
  String bookCheckPage(int page) {
    return 'page $page';
  }

  @override
  String get bookCheckNoPicture => 'No picture';

  @override
  String get bookCheckAnswerField => 'Right answer';

  @override
  String get bookCheckAnswerFieldHelp =>
      'More than one right answer: put / between them.';

  @override
  String get bookCheckOrderField => 'The sentence in the right order';

  @override
  String get bookCheckOrderWrong => 'Use exactly these words, each one once.';

  @override
  String bookCheckWords(String words) {
    return 'Words: $words';
  }

  @override
  String get bookCheckTapToSet => 'Tap the right answer.';

  @override
  String bookCheckAdd(String sheets, String questions) {
    return 'Add $sheets ($questions)';
  }

  @override
  String get bookCheckAddNone => 'No worksheet ticked';

  @override
  String bookCheckSaving(int done, int total) {
    return 'Saving: $done of $total worksheets done. Keep this page open.';
  }

  @override
  String bookCheckSaveFailed(String title, String error) {
    return '“$title” could not be saved: $error';
  }

  @override
  String bookCheckSaveInUse(String title, String names) {
    return '“$title” is now used by $names, so it was not replaced.';
  }

  @override
  String get bookCheckSaveFailedNext =>
      'Nothing on this page is lost. Press the button again to save the rest.';

  @override
  String get bookCheckClose => 'Close';

  @override
  String bookScanPicture(int done, int count) {
    return 'Cutting out picture $done of $count';
  }

  @override
  String bookScanSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count worksheets',
      one: '1 worksheet',
    );
    return '$_temp0 added to the question bank.';
  }

  @override
  String get bookScanRecordingUnused =>
      'The recording was not used: these worksheets have no listening questions.';

  @override
  String get classAddOne => 'Add one class';

  @override
  String get classSaved => 'Class saved.';

  @override
  String get classSaveAnyway => 'Save anyway';

  @override
  String get classSaveAnywayHint =>
      'If you save it anyway, their booking is cancelled, the voucher session comes back and they are told why.';

  @override
  String get classTeacherRequired => 'Pick a teacher.';

  @override
  String get classRoomRequired => 'Pick a room.';

  @override
  String get classBookable => 'Students can book it';

  @override
  String get classBookableHint =>
      'On: students find it in their booking list, like a timetable class. Off: only staff add students.';

  @override
  String get classConflictTitle => 'This does not fit:';

  @override
  String get classInfoMoved => 'Moved';

  @override
  String classMovedFrom(String when) {
    return 'Moved from $when';
  }

  @override
  String classMovedFromRoom(String when, String room) {
    return 'Moved from $when ($room)';
  }

  @override
  String get sessionScheduleChanged => 'Timetable changed';

  @override
  String get classScheduleChanged =>
      'The timetable changed after students booked this class, so it kept its old day, time, room and teacher. An admin can change it with Move class.';

  @override
  String get classSaveAnywayHelpersHint =>
      'If you save it anyway, the class goes on without that helper teacher, who is told.';

  @override
  String get moveClassTitle => 'Move class';

  @override
  String get moveClassHint =>
      'Only this class moves. The booked students come along and are told.';

  @override
  String get moveClassButton => 'Move';

  @override
  String get moveClassAnyway => 'Move anyway';

  @override
  String moveClassCannotCome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count students cannot come along:',
      one: '1 student cannot come along:',
    );
    return '$_temp0';
  }

  @override
  String get moveClassReasonOverlap => 'has another class at that time';

  @override
  String get moveClassReasonExpired => 'the voucher ends before that day';

  @override
  String get moveClassHelpersCannot => 'A helper teacher cannot come along:';

  @override
  String get moveClassHelpersHint =>
      'If you move it anyway, the class goes on without that helper, who is told.';

  @override
  String get moveClassAnywayHint =>
      'If you move it anyway, their booking is cancelled, the voucher session comes back and they are told why.';

  @override
  String moveClassDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Class moved with $count students.',
      one: 'Class moved with 1 student.',
      zero: 'Class moved.',
    );
    return '$_temp0';
  }

  @override
  String moveClassDoneRemoved(int moved, int removed) {
    return 'Class moved: $moved came along, $removed cancelled.';
  }

  @override
  String get progressMyClasses => 'My classes';

  @override
  String get progressAllStudents => 'All students';

  @override
  String get progressAttentionEmptyMine =>
      'No student from your classes in the last 30 days needs attention.';

  @override
  String progressVoucherLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions left',
      one: '1 session left',
      zero: 'No sessions left',
    );
    return '$_temp0';
  }

  @override
  String progressVoucherEnds(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Voucher ends in $days days',
      one: 'Voucher ends in 1 day',
      zero: 'Voucher ends today',
    );
    return '$_temp0';
  }

  @override
  String get progressVoucherUsedUp =>
      'All sessions are used. A new voucher is needed for the next class.';

  @override
  String get progressKpiVoucherUsed => 'All sessions used';

  @override
  String dayOffClasses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count classes on that day need a substitute.',
      one: '1 class on that day needs a substitute.',
    );
    return '$_temp0';
  }
}
