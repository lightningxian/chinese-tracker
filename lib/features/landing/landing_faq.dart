part of 'landing_screen.dart';

/// Owner 2026-12-14: the questions people ask on WhatsApp, with the centre's
/// own rules as answers. Same texts as `#faq` in web/index.html.
class _FaqSection extends StatelessWidget {
  const _FaqSection();

  static const questions = [
    (
      'Which level should I start at?',
      'New to Mandarin? You start at HSK 1. If you have learned before, take a short placement test at the centre.',
    ),
    (
      'Who can join?',
      'Students aged 13 and above (or from the first year of middle school) and adults. You don\'t need to know any Mandarin.',
    ),
    (
      'Is there a trial class?',
      'No, but you are welcome to visit the centre and ask us anything before you sign up.',
    ),
    (
      'How big are the classes?',
      '6 to 8 students. Each student works on material for their own level.',
    ),
    (
      'What should I bring?',
      'A pencil case, and the books and material we gave you.',
    ),
    (
      'What if I can\'t come to a class?',
      'Cancel in the app before the class starts, and you can book another day. If you are too late to cancel, we take your name off the class. Your session is not used.',
    ),
    (
      'How long can I use my sessions?',
      '2 months, counted from your first class. Sessions you don\'t use in that time are lost. They can\'t be refunded or given to another student.',
    ),
    (
      'How do I pay?',
      'Cash at the centre or by bank transfer. Please pay in full before the first class.',
    ),
    (
      'Can parents follow the progress?',
      'Yes. With a free parent account in the app you see attendance, scores and bills.',
    ),
  ];

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: LandingBrand.black, width: 3)),
        ),
        child: _Section(
          color: LandingBrand.tealTint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionTitle(
                'Questions people ask',
                sub: 'Tap a question to see the answer.',
                subColor: Color(0xFF34433B),
              ),
              const SizedBox(height: 24),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  children: [
                    for (final (q, a) in questions) ...[
                      _FaqRow(question: q, answer: a),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _FaqRow extends StatefulWidget {
  const _FaqRow({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  State<_FaqRow> createState() => _FaqRowState();
}

class _FaqRowState extends State<_FaqRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: LandingBrand.lift(),
        ),
        child: Material(
          color: LandingBrand.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: LandingBrand.black, width: 3),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                expanded: _open,
                child: InkWell(
                  onTap: () => setState(() => _open = !_open),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: _T(widget.question,
                                style: LandingBrand.body(
                                    size: 17,
                                    weight: FontWeight.w600,
                                    height: 1.35)),
                          ),
                          const SizedBox(width: 12),
                          Icon(_open ? Icons.expand_less : Icons.expand_more,
                              color: LandingBrand.black),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_open)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                  child: _T(widget.answer,
                      style: LandingBrand.body(
                          color: const Color(0xFF34433B), height: 1.55)),
                ),
            ],
          ),
        ),
      );
}
