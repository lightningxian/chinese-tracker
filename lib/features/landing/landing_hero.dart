part of 'landing_screen.dart';

class _HeroSection extends StatelessWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= _wideBreak;
    final content = _LandingScope.of(context);

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Chip(content.heroChipText),
        const SizedBox(height: 18),
        _Headline(size: wide ? 64 : 42),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _T(
            content.heroBody,
            style: LandingBrand.body(size: 17, height: 1.55),
          ),
        ),
        const SizedBox(height: 26),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            // WhatsApp first: prospective students and parents ask the centre
            // before anything else. Sign in / Sign up stay in the top bar.
            _BrandButton(
              label: 'WhatsApp us',
              leading: const _WhatsAppMark(size: 20),
              onPressed: () => _openWhatsApp(context),
            ),
            // UX review 2026-12-09: "what level am I?" is a first question,
            // so the placement test sits in the hero too.
            _BrandButton(
              label: 'Placement test',
              tone: _Tone.white,
              icon: Icons.quiz_outlined,
              onPressed: () => context.push('/placement'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // Owner 2026-12-14: how to reach us, on the first screen.
        Wrap(
          spacing: 22,
          runSpacing: 6,
          children: [
            _ReachLink(Icons.phone, content.phoneText, content.phoneUri),
            _ReachLink(Icons.place, content.addressText, content.mapUri),
          ],
        ),
        const SizedBox(height: 14),
        // Since Build 3 the teacher link code is optional: an admin approves
        // every new student.
        _T(
          'New here? Sign up with your name and WhatsApp number; '
          'the centre approves your account.',
          style: LandingBrand.body(size: 13, color: LandingBrand.ink2),
        ),
      ],
    );

    final art = _HeroArt(height: wide ? 420 : 280);

    return _Section(
      color: LandingBrand.yellow,
      vertical: wide ? 64 : 40,
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 11, child: copy),
                const SizedBox(width: 24),
                Expanded(flex: 9, child: art),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [copy, const SizedBox(height: 28), art],
            ),
    );
  }
}

/// "Mandarin made easy." with the last word outlined in teal on white.
class _Headline extends StatelessWidget {
  const _Headline({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final base = LandingBrand.display(size: size, height: 0.95);
    final stroke = base.copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = LandingBrand.teal,
    );
    final fill = base.copyWith(color: LandingBrand.white);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _T('Mandarin', style: base),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            _T('made ', style: base),
            Stack(
              children: [
                _T('easy.', style: fill),
                _T('easy.', style: stroke),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Big 易华 (owner 2026-12-01; was 易 alone), pencil mascot, bubble.
class _HeroArt extends StatelessWidget {
  const _HeroArt({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final hanHeight = height * 0.78;
    final pencilHeight = height * 0.8;
    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Big 易华, the centre's name (owner 2026-12-01). Drawn as text in
          // the app's CJK font; shrinks to fit left of the pencil.
          Positioned(
            left: 0,
            right: height * 0.30,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _T(
                  '易华',
                  style: LandingBrand.han(
                          size: hanHeight * 0.62, color: LandingBrand.green)
                      .copyWith(fontWeight: FontWeight.w900, height: 1),
                ),
              ),
            ),
          ),
          Positioned(
            right: height * 0.02,
            bottom: 0,
            child: Transform.rotate(
              angle: 8 * math.pi / 180,
              child: Image.asset(
                'assets/brand/mascot_pencil.png',
                height: pencilHeight,
                fit: BoxFit.fitHeight,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
          Positioned(
            top: height * 0.02,
            left: height * 0.04,
            child: const _SpeechBubble(),
          ),
        ],
      ),
    );
  }
}

class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          decoration: LandingBrand.card(radius: 22, liftBy: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _T('你好!', style: LandingBrand.han(size: 30)),
              _T(
                'nǐ hǎo',
                style: LandingBrand.body(
                    size: 13, color: LandingBrand.ink2, height: 1.2),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: -11,
          right: 24,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: LandingBrand.white,
                border: Border(
                  right: BorderSide(color: LandingBrand.black, width: 3),
                  bottom: BorderSide(color: LandingBrand.black, width: 3),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The wavy line between the pencil's yellow body and its teal tip.
class _Scallop extends StatelessWidget {
  const _Scallop();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 26,
      width: double.infinity,
      child: CustomPaint(painter: _ScallopPainter()),
    );
  }
}

class _ScallopPainter extends CustomPainter {
  const _ScallopPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = LandingBrand.teal);
    final yellow = Paint()..color = LandingBrand.yellow;
    const step = 34.0;
    for (var x = step / 2; x < size.width + step; x += step) {
      canvas.drawCircle(Offset(x, 0), 13, yellow);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// HSK ruler
// ---------------------------------------------------------------------------

class _RulerSection extends StatelessWidget {
  const _RulerSection();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreak;
    return _Section(
      color: LandingBrand.teal,
      vertical: wide ? 56 : 44,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(
            'Measure your Mandarin',
            sub: 'Six HSK levels. Each one roughly doubles the words you know, '
                'and every lesson and exercise is tagged with its level.',
            color: LandingBrand.white,
            subColor: LandingBrand.tealTint,
          ),
          const SizedBox(height: 30),
          _RulerBar(columns: wide ? 6 : 3),
        ],
      ),
    );
  }
}

/// Build 3: "Not sure of your level?" → /placement, where a visitor sits
/// a short placement paper with the token their teacher gives in the room.
class _PlacementSection extends StatelessWidget {
  const _PlacementSection();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreak;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          'Not sure of your level?',
          sub: 'Take a short placement test at the centre. Your teacher gives '
              'you a token; you get your marks and a result code to register '
              'with.',
        ),
        const SizedBox(height: 20),
        _BrandButton(
          label: 'Placement test',
          onPressed: () => context.push('/placement'),
        ),
      ],
    );
    return _Section(
      vertical: wide ? 56 : 44,
      child: wide
          ? Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: 32),
                _T('测', style: LandingBrand.han(size: 120,
                    color: LandingBrand.teal)),
              ],
            )
          : text,
    );
  }
}

class _RulerBar extends StatelessWidget {
  const _RulerBar({required this.columns});

  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <List<(String, String)>>[];
    for (var i = 0; i < _hskLevels.length; i += columns) {
      rows.add(_hskLevels.sublist(i, math.min(i + columns, _hskLevels.length)));
    }
    const line = BorderSide(color: LandingBrand.black, width: 3);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration:
          LandingBrand.card(color: LandingBrand.yellow, radius: 10, liftBy: 6),
      child: Column(
        children: [
          const SizedBox(
            height: 16,
            width: double.infinity,
            child: CustomPaint(painter: _TickPainter()),
          ),
          Table(
            border:
                const TableBorder(verticalInside: line, horizontalInside: line),
            children: [
              for (final row in rows)
                TableRow(
                  children: [
                    for (final (level, words) in row)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _T(level,
                                style: LandingBrand.display(
                                    size: 24, height: 1.1)),
                            const SizedBox(height: 2),
                            _T(words,
                                style:
                                    LandingBrand.body(size: 13, height: 1.3)),
                          ],
                        ),
                      ),
                    for (var i = row.length; i < columns; i++)
                      const SizedBox.shrink(),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  const _TickPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = LandingBrand.black.withValues(alpha: 0.7)
      ..strokeWidth = 2;
    for (var x = 8.0; x < size.width; x += 14) {
      final tall = ((x - 8) / 14).round() % 5 == 0;
      canvas.drawLine(Offset(x, 0),
          Offset(x, tall ? size.height : size.height * 0.55), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// About
// ---------------------------------------------------------------------------
