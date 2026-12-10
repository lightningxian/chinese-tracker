part of 'landing_screen.dart';

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreak;

    final story = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'ABOUT EASY STUDY',
              style: LandingBrand.body(
                      size: 12,
                      weight: FontWeight.w700,
                      color: LandingBrand.teal)
                  .copyWith(letterSpacing: 1.6),
            ),
            const SizedBox(width: 10),
            Text('易华文教中心',
                style: LandingBrand.han(size: 14, color: LandingBrand.ink2)),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Built around the HSK.',
          style: LandingBrand.display(size: wide ? 40 : 30, height: 1.05),
        ),
        const SizedBox(height: 14),
        Text(
          'Easy Study is a Mandarin learning centre that teaches to the HSK '
          'standard, from HSK 1 to HSK 6. Every lesson and exercise is written '
          'for the level it serves, and practice includes past exam questions '
          'taken directly from the test itself, so students meet the real '
          'thing long before exam day.',
          style: LandingBrand.body(size: 17, height: 1.6),
        ),
        const SizedBox(height: 10),
        Text(
          'Classes are face-to-face at our centre, taught by our own teachers. '
          'The app keeps the homework, scores and attendance in one place for '
          'students and their parents.',
          style: LandingBrand.body(
              size: 17, height: 1.6, color: LandingBrand.ink2),
        ),
      ],
    );

    const proofs = [
      ('HSK 1–6', 'Lessons and exercises written to each level'),
      ('Real past papers', 'Practice with questions from actual HSK tests'),
      ('At the centre', 'Face-to-face classes, attendance counted in the app'),
    ];
    final proofColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (big, small) in proofs) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            decoration:
                LandingBrand.card(color: LandingBrand.yellowSoft, liftBy: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(big, style: LandingBrand.display(size: 26, height: 1.1)),
                const SizedBox(height: 4),
                Text(small,
                    style: LandingBrand.body(
                        size: 14, color: LandingBrand.ink2, height: 1.4)),
              ],
            ),
          ),
          if (big != proofs.last.$1) const SizedBox(height: 14),
        ],
      ],
    );

    return _Section(
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: story),
                const SizedBox(width: 48),
                Expanded(flex: 2, child: proofColumn),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [story, const SizedBox(height: 28), proofColumn],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Features
// ---------------------------------------------------------------------------

class _FeaturesSection extends StatelessWidget {
  const _FeaturesSection();

  @override
  Widget build(BuildContext context) {
    return const _Section(
      color: LandingBrand.yellowSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            'Everything your class needs',
            sub: 'One place for lessons, homework, attendance and bills.',
          ),
          SizedBox(height: 30),
          _ResponsiveGrid(
            children: [
              _FeatureCard(
                icon: Icons.storefront_outlined,
                title: 'Classes at the centre',
                body: 'Face-to-face lessons with our teachers. Attendance is '
                    'counted for you, session by session.',
              ),
              _FeatureCard(
                icon: Icons.edit_outlined,
                title: 'HSK practice',
                body:
                    'Reading, listening, typing and speaking exercises, sorted '
                    'by HSK level, including real past exam questions.',
              ),
              _FeatureCard(
                icon: Icons.insights_outlined,
                title: 'Progress and grades',
                body:
                    'Scores, letter grades and teacher notes, all in one view.',
              ),
              _FeatureCard(
                icon: Icons.credit_card_outlined,
                title: 'Pay online',
                body: 'Card, bank transfer or installments through Midtrans. '
                    'Sessions are added as soon as payment clears.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard(
      {required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: LandingBrand.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: LandingBrand.yellow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LandingBrand.black, width: 2),
            ),
            child: Icon(icon, color: LandingBrand.teal, size: 26),
          ),
          const SizedBox(height: 12),
          Text(title, style: LandingBrand.display(size: 22, height: 1.1)),
          const SizedBox(height: 6),
          Text(body,
              style: LandingBrand.body(size: 14.5, color: LandingBrand.ink2)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Roles + term tickets
// ---------------------------------------------------------------------------

class _RolesSection extends StatelessWidget {
  const _RolesSection();

  @override
  Widget build(BuildContext context) {
    return const _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle('One app for the whole family'),
          SizedBox(height: 30),
          _ResponsiveGrid(
            children: [
              _RoleCard('Murid', 'Students',
                  'Classes, homework and your HSK progress.'),
              _RoleCard('Guru', 'Teachers',
                  'Run classes, assign practice, record grades.'),
              _RoleCard('Orang Tua', 'Parents',
                  'Attendance, grades and bills for your child.'),
              _RoleCard(
                  'Admin', 'Centre', 'Users, vouchers, payments and reports.'),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard(this.who, this.en, this.body);

  final String who;
  final String en;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: LandingBrand.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            en.toUpperCase(),
            style: LandingBrand.body(
                    size: 12, weight: FontWeight.w700, color: LandingBrand.ink2)
                .copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 4),
          Text(who, style: LandingBrand.display(size: 28, height: 1.05)),
          const SizedBox(height: 8),
          Text(body,
              style: LandingBrand.body(size: 14.5, color: LandingBrand.ink2)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Prices (from the centre's offline-course flyer)
// ---------------------------------------------------------------------------

class _PricingSection extends StatelessWidget {
  const _PricingSection();

  static String _rp(int v) => 'Rp ${NumberFormat('#,##0', 'id_ID').format(v)}';

  @override
  Widget build(BuildContext context) {
    // Live prices from settings/pricing (public read); flyer values until the
    // document loads or if it is missing.
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('settings')
          .doc('pricing')
          .snapshots().noticeErrors(),
      builder: (context, snap) {
        final pricing = PricingSettings.fromMap(snap.data?.data());
        return _buildSection(context, pricing);
      },
    );
  }

  Widget _buildSection(BuildContext context, PricingSettings pricing) {
    return _Section(
      color: LandingBrand.yellowSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(
            'Pick a term',
            sub:
                'Face-to-face classes at our centre, 1.5 hours each, 6–8 students '
                'per class, for students aged 13 and above. Both terms are valid '
                'for 2 months.',
          ),
          const SizedBox(height: 16),
          _Chip('One-time registration: ${_rp(pricing.registration)}'),
          const SizedBox(height: 26),
          _ResponsiveGrid(
            minItemWidth: 300,
            maxColumns: 2,
            children: [
              _PlanCard(
                sessions: 8,
                hours: 12,
                price: _rp(pricing.package8),
                note: 'A good start for HSK 1–2, or for a busy schedule.',
                onPressed: () => _openWhatsApp(context),
              ),
              _PlanCard(
                sessions: 16,
                hours: 24,
                price: _rp(pricing.package16),
                note: 'Steady progress with two classes a week.',
                highlight: true,
                tag: 'Best value',
                onPressed: () => _openWhatsApp(context),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _ResponsiveGrid(
            minItemWidth: 250,
            maxColumns: 3,
            children: [
              _InfoTile(
                icon: Icons.menu_book_outlined,
                title: 'HSK materials and book',
                body: '${_rp(pricing.book)}.',
              ),
              _InfoTile(
                icon: Icons.schedule_outlined,
                title: 'Open class times (WIB)',
                body: _LandingScope.of(context).classTimesText,
              ),
              const _InfoTile(
                icon: Icons.credit_card_outlined,
                title: 'Pay online',
                body:
                    'Card, bank transfer or installments through Midtrans. Sessions are '
                    'added to your term as soon as payment clears.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.sessions,
    required this.hours,
    required this.price,
    required this.note,
    required this.onPressed,
    this.highlight = false,
    this.tag,
  });

  final int sessions;
  final int hours;
  final String price;
  final String note;
  final VoidCallback onPressed;
  final bool highlight;
  final String? tag;

  Widget _row(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: LandingBrand.teal),
            const SizedBox(width: 10),
            Expanded(
                child: Text(text,
                    style: LandingBrand.body(size: 14.5, height: 1.4))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: LandingBrand.card(liftBy: 6),
      // Round the content to the border's inner curve (18 − 3 px) so the
      // header fill never paints over the card's corners.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 14),
              decoration: BoxDecoration(
                color: highlight ? LandingBrand.yellow : LandingBrand.white,
                border: const Border(
                    bottom: BorderSide(color: LandingBrand.black, width: 3)),
              ),
              child: Row(
                children: [
                  Text('$sessions sessions',
                      style: LandingBrand.display(size: 26, height: 1.1)),
                  const Spacer(),
                  if (tag != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: LandingBrand.black,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        tag!,
                        style: LandingBrand.display(
                            size: 13, color: LandingBrand.yellow, height: 1.2),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(price,
                      style: LandingBrand.display(
                          size: 40, color: LandingBrand.ink, height: 1)),
                  const SizedBox(height: 4),
                  Text('per term',
                      style: LandingBrand.body(
                          size: 14, color: LandingBrand.ink2)),
                  const SizedBox(height: 16),
                  _row(Icons.event_available_outlined,
                      '$sessions meetings of 1.5 hours ($hours hours in total)'),
                  _row(Icons.calendar_month_outlined,
                      'Valid for 2 months from the first class'),
                  _row(Icons.groups_outlined, '6–8 students per class'),
                  const SizedBox(height: 8),
                  Text(note,
                      style: LandingBrand.body(
                          size: 14.5, color: LandingBrand.ink2)),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _BrandButton(
                      label: 'Ask on WhatsApp',
                      leading: const _WhatsAppMark(size: 20),
                      tone: highlight ? _Tone.teal : _Tone.white,
                      onPressed: onPressed,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DownloadAppSection extends StatelessWidget {
  const _DownloadAppSection();

  Future<void> _openApk(BuildContext context) async {
    if (!AppConstants.hasAndroidApk) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Android download will be available soon.')),
      );
      return;
    }
    final uri = Uri.parse(AppConstants.androidApkUrl);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the download link.')),
      );
    }
  }

  void _showIosInstructions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Install on iPhone or iPad',
                style: LandingBrand.display(size: 22, height: 1.1)),
            const SizedBox(height: 16),
            const _IosStep(number: '1', text: 'Open this page in Safari.'),
            const _IosStep(
                number: '2', text: 'Tap Share → "Add to Home Screen".'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _Section(
      vertical: 48,
      child: Container(
        padding: const EdgeInsets.all(32),
        decoration: LandingBrand.card(),
        child: Column(
          children: [
            Text('Learn on your phone',
                style: LandingBrand.display(size: 30, height: 1.1)),
            const SizedBox(height: 8),
            Text(
              'Install Easy Study on Android, or add it to your iPhone home screen from Safari.',
              textAlign: TextAlign.center,
              style: LandingBrand.body(size: 15, color: LandingBrand.ink2),
            ),
            const SizedBox(height: 22),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 14,
              children: [
                _BrandButton(
                  label: 'Download for Android',
                  icon: Icons.android,
                  onPressed: () => _openApk(context),
                ),
                _BrandButton(
                  label: 'Install on iPhone',
                  icon: Icons.phone_iphone,
                  tone: _Tone.white,
                  onPressed: () => _showIosInstructions(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IosStep extends StatelessWidget {
  const _IosStep({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: LandingBrand.teal,
            child: Text(
              number,
              style: LandingBrand.display(
                  size: 14, color: LandingBrand.white, height: 1.2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: LandingBrand.body(size: 15))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CTA + footer
// ---------------------------------------------------------------------------

class _CtaSection extends StatelessWidget {
  const _CtaSection();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _midBreak;
    final title = RichText(
      text: TextSpan(
        style: LandingBrand.display(size: wide ? 40 : 30, height: 1.05),
        children: [
          const TextSpan(text: 'Ready for your first '),
          TextSpan(
              text: '字',
              style: LandingBrand.han(
                  size: wide ? 44 : 34, color: LandingBrand.green)),
          const TextSpan(text: '?'),
        ],
      ),
    );
    final buttons = Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        _BrandButton(
            label: 'WhatsApp us',
            leading: const _WhatsAppMark(size: 20),
            onPressed: () => _openWhatsApp(context)),
        _BrandButton(
            label: 'Sign in',
            tone: _Tone.white,
            onPressed: () => context.push(_signInRoute)),
      ],
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: LandingBrand.black, width: 3)),
      ),
      child: _Section(
        color: LandingBrand.yellow,
        vertical: 44,
        child: Row(
          children: [
            Transform.rotate(
              angle: -8 * math.pi / 180,
              child: Image.asset(
                'assets/brand/mascot_pencil.png',
                height: wide ? 150 : 100,
                fit: BoxFit.fitHeight,
              ),
            ),
            const SizedBox(width: 28),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, const SizedBox(height: 16), buttons],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LandingFooter extends StatelessWidget {
  const _LandingFooter();

  @override
  Widget build(BuildContext context) {
    final content = _LandingScope.of(context);
    return _Section(
      color: LandingBrand.black,
      vertical: 28,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 28,
        runSpacing: 14,
        children: [
          Image.asset(
            'assets/brand/mascot_writing.png',
            height: 32,
            fit: BoxFit.fitHeight,
            semanticLabel: '易华文教中心',
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${content.addressText} · Phone ${content.phoneText} · Instagram @${content.instagramText}',
                style:
                    LandingBrand.body(size: 13, color: const Color(0xFFE6ECE9)),
              ),
              Text(
                'Mandarin Education Center & China Education Consultant · '
                '© ${DateTime.now().year} Easy Study',
                style:
                    LandingBrand.body(size: 13, color: const Color(0xFFB8C4BE)),
              ),
              // Owner 2026-11-24 (App Store): the privacy policy.
              InkWell(
                onTap: () => context.push('/privacy'),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Privacy Policy · Kebijakan Privasi',
                    style: LandingBrand.body(size: 13, color: const Color(0xFFE6ECE9))
                        .copyWith(decoration: TextDecoration.underline),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Notices (owner 2026-12-04)
// ---------------------------------------------------------------------------
