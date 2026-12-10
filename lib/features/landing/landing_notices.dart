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
    final wide = MediaQuery.sizeOf(context).width >= _wideBreak;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: LandingBrand.black, width: 2),
        ),
      ),
      child: _Section(
        color: LandingBrand.yellowSoft,
        vertical: wide ? 40 : 28,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: wide ? 52 : 44,
                  height: wide ? 52 : 44,
                  decoration: BoxDecoration(
                    color: LandingBrand.yellow,
                    shape: BoxShape.circle,
                    border: Border.all(color: LandingBrand.black, width: 2),
                  ),
                  child: Icon(Icons.notifications_active_outlined,
                      color: LandingBrand.black, size: wide ? 28 : 24),
                ),
                const SizedBox(width: 14),
                const Expanded(child: _SectionTitle('Notification')),
              ],
            ),
            SizedBox(height: wide ? 24 : 18),
            for (final n in notices)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _NoticeCard(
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

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.notice,
    required this.wide,
    required this.dates,
  });

  final LandingNotice notice;
  final bool wide;
  final String dates;

  @override
  Widget build(BuildContext context) {
    final n = notice;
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
    // Phones: the icon sits in the chip row so the text gets the full width.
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
                Text(
                  n.title,
                  style: LandingBrand.display(
                    size: wide ? 34 : 26,
                    color: LandingBrand.ink,
                    height: 1.1,
                  ),
                ),
                if (n.body.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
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
        child: Text(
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
