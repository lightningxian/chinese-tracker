import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/paging/date_range.dart';
import '../core/session/active_firebase.dart';

/// Owner 2026-12-04: a notice on the public front page, e.g. "Closed for the
/// holidays". Shown from [fromDate] to [toDate] (Jakarta days, both
/// included; an empty [toDate] = no end).
class LandingNotice {
  const LandingNotice({
    required this.id,
    required this.title,
    this.body = '',
    this.tone = toneInfo,
    this.fromDate = '',
    this.toDate = '',
  });

  static const toneInfo = 'info';
  static const toneHoliday = 'holiday';
  static const toneImportant = 'important';
  static const tones = [toneInfo, toneHoliday, toneImportant];

  final String id;
  final String title;
  final String body;
  final String tone;
  final String fromDate;
  final String toDate;

  /// Whether the notice shows on [day] (`yyyy-MM-dd`).
  bool showsOn(String day) =>
      (fromDate.isEmpty || fromDate.compareTo(day) <= 0) &&
      (toDate.isEmpty || toDate.compareTo(day) >= 0);

  /// Ended before [day]: kept on the admin list, greyed out.
  bool endedBefore(String day) =>
      toDate.isNotEmpty && toDate.compareTo(day) < 0;

  factory LandingNotice.fromMap(Map<String, dynamic> m) => LandingNotice(
        id: (m['id'] ?? '').toString(),
        title: (m['title'] ?? '').toString(),
        body: (m['body'] ?? '').toString(),
        tone: tones.contains(m['tone']) ? m['tone'] as String : toneInfo,
        fromDate: (m['fromDate'] ?? '').toString(),
        toDate: (m['toDate'] ?? '').toString(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'tone': tone,
        'fromDate': fromDate,
        'toDate': toDate,
      };
}

/// Owner 2026-12-04: what the admin may change on the front page
/// (`settings/landing`, public read, admin write). An empty text keeps the
/// page's built-in wording.
class LandingContent {
  const LandingContent({
    this.notices = const [],
    this.heroChip = '',
    this.heroText = '',
    this.classTimes = '',
    this.phone = '',
    this.address = '',
    this.instagram = '',
  });

  static const maxNotices = 10;

  // Built-in wording (the page before 2026-12-04).
  static const defaultHeroChip = 'HSK 1–6 · teens (13+) and adults';
  static const defaultHeroText =
      'Face-to-face classes at our centre, exercises written to the HSK '
      'standard, and progress parents can see in the app.';
  static const defaultClassTimes =
      'Tue, Wed, Fri 15:00–16:30 · Sat 10:00–11:30 and 11:30–13:00.';
  static const defaultPhone = '0823-3383-6362';
  static const defaultAddress = 'Jl. Manyar Tirtomoyo 7/11, Surabaya';
  static const defaultInstagram = 'easystudy.sby';

  final List<LandingNotice> notices;
  final String heroChip;
  final String heroText;
  final String classTimes;

  /// As people write it (0823-…); WhatsApp links use [whatsAppNumber].
  final String phone;
  final String address;

  /// Without the @.
  final String instagram;

  String get heroChipText => _or(heroChip, defaultHeroChip);
  String get heroBody => _or(heroText, defaultHeroText);
  String get classTimesText => _or(classTimes, defaultClassTimes);
  String get phoneText => _or(phone, defaultPhone);
  String get addressText => _or(address, defaultAddress);
  String get instagramText =>
      _or(instagram.replaceFirst(RegExp(r'^@+'), ''), defaultInstagram);

  /// The phone in the international form wa.me expects (62…).
  String get whatsAppNumber => toWhatsAppNumber(phoneText);

  // Contact links (owner 2026-12-14), the same as in web/landing.js.
  Uri get phoneUri => Uri.parse('tel:+$whatsAppNumber');
  Uri get mapUri => Uri.https('www.google.com', '/maps/search/',
      {'api': '1', 'query': addressText});
  Uri get instagramUri =>
      Uri.https('www.instagram.com', '/$instagramText/');

  static String toWhatsAppNumber(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0')) return '62${digits.substring(1)}';
    return digits;
  }

  /// Notices showing on [day] (default: today in Jakarta), newest start
  /// first.
  List<LandingNotice> activeNotices([String? day]) {
    final d = day ?? DateRangeSel.isoDay(DateRangeSel.jakartaToday());
    final list = notices
        .where((n) => n.showsOn(d) && n.title.isNotEmpty)
        .toList()
      ..sort((a, b) => b.fromDate.compareTo(a.fromDate));
    return list;
  }

  static String _or(String v, String d) => v.trim().isEmpty ? d : v.trim();

  factory LandingContent.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const LandingContent();
    String s(String k) => (m[k] ?? '').toString();
    final raw = m['notices'];
    return LandingContent(
      notices: raw is List
          ? [
              for (final n in raw)
                if (n is Map)
                  LandingNotice.fromMap(Map<String, dynamic>.from(n)),
            ]
          : const [],
      heroChip: s('heroChip'),
      heroText: s('heroText'),
      classTimes: s('classTimes'),
      phone: s('phone'),
      address: s('address'),
      instagram: s('instagram'),
    );
  }

  Map<String, dynamic> toMap() => {
        'notices': [for (final n in notices) n.toMap()],
        'heroChip': heroChip.trim(),
        'heroText': heroText.trim(),
        'classTimes': classTimes.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
        'instagram': instagram.trim().replaceFirst(RegExp(r'^@+'), ''),
      };

  LandingContent copyWith({
    List<LandingNotice>? notices,
    String? heroChip,
    String? heroText,
    String? classTimes,
    String? phone,
    String? address,
    String? instagram,
  }) =>
      LandingContent(
        notices: notices ?? this.notices,
        heroChip: heroChip ?? this.heroChip,
        heroText: heroText ?? this.heroText,
        classTimes: classTimes ?? this.classTimes,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        instagram: instagram ?? this.instagram,
      );
}

/// Reads and writes `settings/landing`.
class LandingContentStore {
  LandingContentStore([FirebaseFirestore? db])
      : _db = db ?? ActiveFirebase.firestore;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _db.collection('settings').doc('landing');

  /// The content; the built-in page when the document is missing or cannot
  /// be read (e.g. before the rules that open it to visitors are live).
  Stream<LandingContent> watch() => _doc
      .snapshots()
      .map((s) => LandingContent.fromMap(s.data()))
      .handleError((Object _) {});

  /// Once, for a contact link on another page; the built-in details when the
  /// read fails or takes too long.
  Future<LandingContent> read() async {
    try {
      final s = await _doc.get().timeout(const Duration(seconds: 8));
      return LandingContent.fromMap(s.data());
    } catch (_) {
      return const LandingContent();
    }
  }

  Future<void> save(LandingContent content, {required String byUid}) =>
      _doc.set({
        ...content.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': byUid,
      });
}
