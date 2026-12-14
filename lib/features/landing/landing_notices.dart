part of 'landing_screen.dart';

/// The admin's notices for today: a **Notification** section above the
/// hero, one big card each (owner 2026-12-04: "make it bigger so the
/// student can see it").
class _NoticeBand extends StatelessWidget {
  const _NoticeBand();

  static final _day = DateFormat('d MMM yyyy');

  static String _date(String iso) {
    final d = DateTime.tryParse(iso);
    return d == null ? iso : _day.format(d);
  }

  @override
  Widget build(BuildContext context) {
    final notices = _LandingScope.of(context).activeNotices();
    if (notices.isEmpty) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= _wideBreak;
    // Owner 2026-12-14: one row each on a phone, opened by a tap, so a new
    // visitor still sees what the page is about.
    final phone = width < _midBreak;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: LandingBrand.black, width: 2),
        ),
      ),
      child: _Section(
        color: LandingBrand.yellowSoft,
        vertical: wide
            ? 40
            : phone
                ? 14
                : 28,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: wide
                      ? 52
                      : phone
                          ? 32
                          : 44,
                  height: wide
                      ? 52
                      : phone
                          ? 32
                          : 44,
                  decoration: BoxDecoration(
                    color: LandingBrand.yellow,
                    shape: BoxShape.circle,
                    border: Border.all(color: LandingBrand.black, width: 2),
                  ),
                  child: Icon(Icons.notifications_active_outlined,
                      color: LandingBrand.black,
                      size: wide
                          ? 28
                          : phone
                              ? 18
                              : 24),
                ),
                SizedBox(width: phone ? 10 : 14),
                Expanded(
                  child: phone
                      ? _T('Notification',
                          style: LandingBrand.display(size: 21, height: 1.05))
                      : const _SectionTitle('Notification'),
                ),
              ],
            ),
            SizedBox(
                height: wide
                    ? 24
                    : phone
                        ? 10
                        : 18),
            for (final n in notices)
              Padding(
                padding: EdgeInsets.only(bottom: phone ? 9 : 16),
                child: _NoticeCard(
                  key: ValueKey(n.id),
                  phone: phone,
                  notice: n,
                  wide: wide,
                  dates: n.toDate.isEmpty
                      ? (n.fromDate.isEmpty ? '' : 'From ${_date(n.fromDate)}')
                      : (n.fromDate.isNotEmpty && n.fromDate != n.toDate
                          ? '${_date(n.fromDate)} – ${_date(n.toDate)}'
                          : _date(n.toDate)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NoticeCard extends StatefulWidget {
  const _NoticeCard({
    super.key,
    required this.phone,
    required this.notice,
    required this.wide,
    required this.dates,
  });

  final LandingNotice notice;
  final bool phone;
  final bool wide;
  final String dates;

  @override
  State<_NoticeCard> createState() => _NoticeCardState();
}

class _NoticeCardState extends State<_NoticeCard> {
  var _open = false;

  /// Phones: the title in one row; a tap opens the dates and the text.
  Widget _row(Color tint, IconData icon, String tag) {
    final n = widget.notice;
    final dates = widget.dates;
    final more = n.body.isNotEmpty || dates.isNotEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: LandingBrand.lift(3),
      ),
      child: Material(
        color: tint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: LandingBrand.black, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: more,
              expanded: more ? _open : null,
              child: InkWell(
                onTap: more ? () => setState(() => _open = !_open) : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        Icon(icon, size: 20, color: LandingBrand.black),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _T(n.title,
                              style: LandingBrand.body(
                                  size: 15,
                                  weight: FontWeight.w700,
                                  height: 1.3)),
                        ),
                        if (more)
                          Icon(_open ? Icons.expand_less : Icons.expand_more,
                              size: 22, color: LandingBrand.black),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_open)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _NoticeChip(tag, filled: true),
                        if (dates.isNotEmpty) _NoticeChip(dates),
                      ],
                    ),
                    if (n.body.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _T(n.body, style: LandingBrand.body(height: 1.5)),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notice;
    final wide = widget.wide;
    final dates = widget.dates;
    final (Color tint, IconData icon, String tag) = switch (n.tone) {
      LandingNotice.toneHoliday => (
          LandingBrand.tealTint,
          Icons.beach_access_outlined,
          'Holiday',
        ),
      LandingNotice.toneImportant => (
          const Color(0xFFFFE1D6),
          Icons.priority_high_rounded,
          'Important',
        ),
      _ => (LandingBrand.white, Icons.campaign_outlined, 'Info'),
    };
    if (widget.phone) return _row(tint, icon, tag);
    // Small tablets: the icon sits in the chip row so the text gets the full width.
    final iconBox = Container(
      width: wide ? 64 : 34,
      height: wide ? 64 : 34,
      decoration: BoxDecoration(
        color: LandingBrand.white,
        borderRadius: BorderRadius.circular(wide ? 14 : 10),
        border: Border.all(color: LandingBrand.black, width: 2),
      ),
      child: Icon(icon, color: LandingBrand.black, size: wide ? 34 : 20),
    );
    return Container(
      padding: EdgeInsets.all(wide ? 28 : 20),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LandingBrand.black, width: 2),
        boxShadow: LandingBrand.lift(),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (wide) ...[iconBox, const SizedBox(width: 22)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!wide) iconBox,
                    _NoticeChip(tag, filled: true),
                    if (dates.isNotEmpty) _NoticeChip(dates),
                  ],
                ),
                const SizedBox(height: 10),
                _T(
                  n.title,
                  style: LandingBrand.display(
                    size: wide ? 34 : 26,
                    color: LandingBrand.ink,
                    height: 1.1,
                  ),
                ),
                if (n.body.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _T(
                    n.body,
                    style: LandingBrand.body(size: wide ? 19 : 17, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeChip extends StatelessWidget {
  const _NoticeChip(this.text, {this.filled = false});

  final String text;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? LandingBrand.black : LandingBrand.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: LandingBrand.black, width: 1.5),
        ),
        child: _T(
          text,
          style: LandingBrand.body(
            size: 14,
            weight: FontWeight.w700,
            height: 1.2,
            color: filled ? LandingBrand.white : LandingBrand.ink,
          ),
        ),
      );
}
