import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/contact_centre_button.dart';
import '../../models/landing_content.dart';
import '../landing/landing_brand.dart';

/// Owner 2026-11-24 (App Store): the public privacy policy at `/privacy`
/// (App Store Connect and Google Play ask for its address). The text is
/// kept here in both languages, as a legal page, instead of in the arb
/// files; the page follows the app language and has its own switch.
/// Keep it true to what the app does: change it with the features.
class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({super.key});

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  bool? _indonesian;

  @override
  Widget build(BuildContext context) {
    final id =
        _indonesian ?? Localizations.localeOf(context).languageCode == 'id';
    final sections = id ? _id : _en;
    // Always light, like the landing page, whatever the app theme.
    return Theme(
      data: ThemeData(
        brightness: Brightness.light,
        colorSchemeSeed: LandingBrand.teal,
        textTheme: Theme.of(context)
            .textTheme
            .apply(bodyColor: LandingBrand.ink, displayColor: LandingBrand.ink),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: LandingBrand.ink,
          elevation: 0,
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.canPop() ? context.pop() : context.go('/'),
          ),
          title: Text(id ? 'Kebijakan Privasi' : 'Privacy Policy'),
          actions: [
            TextButton(
              onPressed: () => setState(() => _indonesian = !id),
              child: Text(id ? 'English' : 'Bahasa Indonesia'),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
              children: [
                Text(
                    id
                        ? 'Privasi Anda di Easy Study'
                        : 'Your privacy at Easy Study',
                    style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: LandingBrand.ink)),
                const SizedBox(height: 4),
                Text(
                    id
                        ? 'Diperbarui 25 Desember 2026'
                        : 'Updated 25 December 2026',
                    style: const TextStyle(color: Colors.black54)),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                  decoration: BoxDecoration(
                    color: LandingBrand.yellowSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _PolicySection(
                    icon: Icons.verified_user_outlined,
                    title: id ? 'Singkatnya' : 'In short',
                    points: id ? _shortId : _shortEn,
                  ),
                ),
                for (final s in sections) ...[
                  const SizedBox(height: 24),
                  _PolicySection(icon: s.$1, title: s.$2, points: s.$3),
                ],
                const SizedBox(height: 24),
                _PolicySection(
                  icon: Icons.chat_outlined,
                  title: id ? 'Ada pertanyaan?' : 'Questions?',
                  points: const [
                    'WhatsApp: ${LandingContent.defaultPhone}',
                    'Easy Study (易华文教中心), ${LandingContent.defaultAddress}',
                  ],
                ),
                const SizedBox(height: 4),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: ContactCentreButton(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection(
      {required this.icon, required this.title, required this.points});

  final IconData icon;
  final String title;

  /// One short line each; `Word: rest` shows the word in bold.
  final List<String> points;

  @override
  Widget build(BuildContext context) {
    const base =
        TextStyle(fontSize: 15.5, height: 1.45, color: LandingBrand.ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Row(
            children: [
              Icon(icon, size: 22, color: LandingBrand.teal),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: LandingBrand.ink)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (final p in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  ', style: base),
                Expanded(child: _line(p, base)),
              ],
            ),
          ),
      ],
    );
  }

  static Widget _line(String p, TextStyle base) {
    final cut = p.indexOf(': ');
    if (cut < 0) return Text(p, style: base);
    return Text.rich(TextSpan(style: base, children: [
      TextSpan(
          text: p.substring(0, cut + 1),
          style: const TextStyle(fontWeight: FontWeight.w700)),
      TextSpan(text: p.substring(cut + 1)),
    ]));
  }
}

// Owner 2026-12-14: short points instead of paragraphs. Every point is a
// fact about the app: check the code before changing one.
const _shortEn = [
  'We keep only what we need to run your classes.',
  'We never sell your data. No ads, no tracking.',
  'You can ask us to correct or delete your data.',
];

const _shortId = [
  'Kami hanya menyimpan data yang diperlukan untuk kelas Anda.',
  'Kami tidak pernah menjual data Anda. Tanpa iklan, tanpa pelacak.',
  'Anda bisa meminta kami memperbaiki atau menghapus data Anda.',
];

typedef _Policy = List<(IconData, String, List<String>)>;

const _Policy _en = [
  (
    Icons.folder_outlined,
    'What we keep',
    [
      'You: name, email, WhatsApp number, HSK level, and, if you add them, a photo and your parent\'s name and phone.',
      'Learning: bookings, attendance, answers, scores and teacher notes.',
      'Payments: packages, amounts, and a photo of your receipt or transfer.',
      'Card details: typed on Midtrans\'s page. We never see or keep them.',
      'Placement test without an account: name, WhatsApp number and marks.',
      'Your device: a notification code if you allow notifications, and a report when the app has an error.',
    ]
  ),
  (
    Icons.school_outlined,
    'Why we need it',
    [
      'To run classes and bookings.',
      'To mark exercises and tests, and show your progress.',
      'To handle payments.',
      'To send you notices about classes and results.',
    ]
  ),
  (
    Icons.visibility_outlined,
    'Who can see it',
    [
      'The centre\'s admins: all data.',
      'Teachers: the students of the centre, and people who take a placement test.',
      'Parents: the child linked to their account.',
      'Other students and their parents: only your Chinese name (or first name) in classes.',
      'Test leaderboards: students who sat the same test see that name with your score and time.',
      'Google Firebase stores the data, and Midtrans handles online payments.',
    ]
  ),
  (
    Icons.schedule,
    'How long we keep it',
    [
      'Your account: until you or the centre delete it.',
      'Invoices, test results and attendance: kept as the centre\'s records.',
      'Placement test without an account: cleared after 180 days.',
      'Backup copies, also on the centre\'s own storage: 7 days.',
    ]
  ),
  (
    Icons.tune,
    'Your choices',
    [
      'Change your profile and password: in the app.',
      'Delete your account (students and parents): Profile → Delete my account. This cannot be undone.',
      'Get a copy of your data, or correct it: contact us.',
    ]
  ),
  (
    Icons.family_restroom,
    'Children',
    [
      'Many of our students are children.',
      'Parents can link an account to follow their child.',
      'To remove your child\'s account: contact us.',
    ]
  ),
];

const _Policy _id = [
  (
    Icons.folder_outlined,
    'Data yang kami simpan',
    [
      'Anda: nama, email, nomor WhatsApp, level HSK, dan bila Anda isi: foto Anda serta nama dan telepon orang tua.',
      'Belajar: pemesanan kelas, kehadiran, jawaban, nilai, dan catatan guru.',
      'Pembayaran: paket, jumlah, dan foto kuitansi atau bukti transfer.',
      'Data kartu: diisi di halaman Midtrans. Kami tidak melihat atau menyimpannya.',
      'Tes penempatan tanpa akun: nama, nomor WhatsApp, dan nilai.',
      'Perangkat Anda: kode notifikasi bila Anda mengizinkannya, dan laporan bila aplikasi bermasalah.',
    ]
  ),
  (
    Icons.school_outlined,
    'Untuk apa',
    [
      'Menjalankan kelas dan pemesanan.',
      'Menilai latihan dan tes, serta menampilkan kemajuan Anda.',
      'Mengurus pembayaran.',
      'Mengirim pemberitahuan tentang kelas dan hasil tes.',
    ]
  ),
  (
    Icons.visibility_outlined,
    'Siapa yang bisa melihatnya',
    [
      'Admin kami: semua data.',
      'Guru: murid di tempat kursus kami, dan peserta tes penempatan.',
      'Orang tua: anak yang terhubung dengan akunnya.',
      'Murid lain dan orang tuanya: hanya nama Mandarin (atau nama depan) Anda di kelas.',
      'Papan peringkat tes: murid yang mengikuti tes yang sama melihat nama itu beserta nilai dan waktu Anda.',
      'Google Firebase menyimpan datanya, dan Midtrans memproses pembayaran online.',
    ]
  ),
  (
    Icons.schedule,
    'Berapa lama disimpan',
    [
      'Akun Anda: sampai dihapus oleh Anda atau oleh kami.',
      'Tagihan, hasil tes, dan kehadiran: disimpan sebagai catatan kami.',
      'Tes penempatan tanpa akun: dihapus setelah 180 hari.',
      'Salinan cadangan, juga di penyimpanan kami sendiri: 7 hari.',
    ]
  ),
  (
    Icons.tune,
    'Pilihan Anda',
    [
      'Mengubah profil dan kata sandi: di aplikasi.',
      'Menghapus akun (murid dan orang tua): Profil → Hapus akun saya. Ini tidak bisa dibatalkan.',
      'Meminta salinan data atau memperbaikinya: hubungi kami.',
    ]
  ),
  (
    Icons.family_restroom,
    'Anak-anak',
    [
      'Banyak murid kami masih anak-anak.',
      'Orang tua bisa menghubungkan akun untuk mengikuti perkembangan anaknya.',
      'Untuk menghapus akun anak Anda: hubungi kami.',
    ]
  ),
];
