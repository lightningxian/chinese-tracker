part of 'landing_screen.dart';

/// [text] in the chosen language (review 2026-12-14).
String _tr(BuildContext context, String text) =>
    context.l10n.localeName == 'id' ? landingInIndonesian(text) : text;

/// A [Text] of the front page: the code carries the English words, and
/// Indonesian comes from landing_texts_id.dart.
class _T extends StatelessWidget {
  const _T(this.text, {this.style, this.textAlign});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
        _tr(context, text),
        style: style,
        textAlign: textAlign,
      );
}

class _NavLink extends StatelessWidget {
  const _NavLink(this.label, this.onTap, {this.strong = false});

  final String label;
  final bool strong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: LandingBrand.ink,
        backgroundColor: strong ? LandingBrand.yellow : null,
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: _T(
        label,
        style: LandingBrand.body(
            size: 15,
            weight: strong ? FontWeight.w700 : FontWeight.w500),
      ),
    );
  }
}

enum _Tone { teal, white, yellow }

class _BrandButton extends StatelessWidget {
  const _BrandButton({
    required this.label,
    required this.onPressed,
    this.tone = _Tone.teal,
    this.icon,
    this.leading,
    this.compact = false,
  });

  final String label;
  final VoidCallback onPressed;
  final _Tone tone;
  final IconData? icon;
  final Widget? leading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      _Tone.teal => (LandingBrand.teal, LandingBrand.white),
      _Tone.white => (LandingBrand.white, LandingBrand.teal),
      _Tone.yellow => (LandingBrand.yellow, LandingBrand.teal),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: LandingBrand.lift(compact ? 3 : 4),
      ),
      child: Material(
        color: bg,
        shape: const StadiumBorder(
          side: BorderSide(color: LandingBrand.black, width: 3),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 16 : 24,
              vertical: compact ? 7 : 11,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 9),
                ] else if (icon != null) ...[
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(width: 8),
                ],
                _T(
                  label,
                  style: LandingBrand.display(
                    size: compact ? 15 : 18,
                    color: fg,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.child,
    this.color = LandingBrand.white,
    this.vertical = 64,
  });

  final Widget child;
  final Color color;
  final double vertical;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return ColoredBox(
      color: color,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _gutter(width),
          vertical: vertical,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title,
      {this.sub,
      this.color = LandingBrand.teal,
      this.subColor = LandingBrand.ink2});

  final String title;
  final String? sub;
  final Color color;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreak;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _T(title,
            style: LandingBrand.display(
                size: wide ? 40 : 30, color: color, height: 1.05)),
        if (sub != null) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child:
                _T(sub!, style: LandingBrand.body(size: 16, color: subColor)),
          ),
        ],
      ],
    );
  }
}

/// Lays children in equal-width columns that collapse as the width shrinks.
class _ResponsiveGrid extends StatelessWidget {
  const _ResponsiveGrid({
    required this.children,
    this.minItemWidth = 220,
    this.maxColumns = 4,
  });

  static const gap = 18.0;

  final List<Widget> children;
  final double minItemWidth;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        var cols =
            ((w + gap) / (minItemWidth + gap)).floor().clamp(1, maxColumns);
        if (cols > children.length) cols = children.length;
        final itemW = (w - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final c in children) SizedBox(width: itemW, child: c),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Hero
// ---------------------------------------------------------------------------

class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: LandingBrand.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: LandingBrand.black, width: 2),
      ),
      child: _T(
        label,
        style:
            LandingBrand.body(size: 14, weight: FontWeight.w500, height: 1.3),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile(
      {required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: LandingBrand.card(liftBy: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: LandingBrand.yellow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LandingBrand.black, width: 2),
            ),
            child: Icon(icon, color: LandingBrand.teal, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _T(title,
                    style: LandingBrand.display(size: 18, height: 1.15)),
                const SizedBox(height: 4),
                _T(body,
                    style: LandingBrand.body(
                        size: 14, color: LandingBrand.ink2, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Get the app (web only)
// ---------------------------------------------------------------------------
