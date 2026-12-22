import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/session/active_firebase.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/app_logo.dart';
import '../../models/landing_content.dart';
import '../../models/pricing_settings.dart';
import 'landing_brand.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/language_toggle.dart';
import '../../l10n/l10n.dart';
import 'landing_texts_id.dart';

part 'landing_widgets.dart';
part 'landing_hero.dart';
part 'landing_faq.dart';
part 'landing_sections.dart';
part 'landing_notices.dart';

/// Debug → one-click test login; release → real login.
String get _signInRoute => kDebugMode ? '/dev-login' : '/login';

const _maxWidth = 1120.0;
const _wideBreak = 900.0;
const _midBreak = 600.0;

const _whatsAppGreeting =
    'Halo Easy Study, saya ingin bertanya tentang kursus Mandarin.';

/// Owner 2026-12-04: what the admin set on **Landing page**
/// (`settings/landing`); the built-in wording while it loads or is missing.
class _LandingScope extends InheritedWidget {
  const _LandingScope({required this.content, required super.child});

  final LandingContent content;

  static LandingContent of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LandingScope>()?.content ??
      const LandingContent();

  @override
  bool updateShouldNotify(_LandingScope old) => old.content != content;
}

Future<void> _openWhatsApp(BuildContext context) async {
  final content = _LandingScope.of(context);
  final uri = Uri.parse(
    'https://wa.me/${content.whatsAppNumber}?text=${Uri.encodeComponent(_whatsAppGreeting)}',
  );
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: _T(
            'Could not open WhatsApp. Message us on ${content.phoneText}.'),
      ),
    );
  }
}

/// Phone, map or Instagram: opens the phone's own app.
Future<void> _openContact(BuildContext context, Uri uri, String shown) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    // No phone app on a computer, for example: show it, to copy by hand.
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(shown)));
  }
}

/// WhatsApp mark drawn with widgets (no asset, no icon font): green bubble
/// with a tail and a white handset.
class _WhatsAppMark extends StatelessWidget {
  const _WhatsAppMark({this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF25D366);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Tail at the bottom-left, under the bubble.
          Positioned(
            left: size * 0.02,
            bottom: size * 0.02,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: size * 0.3,
                height: size * 0.3,
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(size * 0.05),
                ),
              ),
            ),
          ),
          Container(
            width: size,
            height: size,
            decoration:
                const BoxDecoration(color: green, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(Icons.phone, color: Colors.white, size: size * 0.56),
          ),
        ],
      ),
    );
  }
}

/// WhatsApp button pinned to the bottom corner of the landing page.
class _WhatsAppFab extends StatelessWidget {
  const _WhatsAppFab();

  @override
  Widget build(BuildContext context) {
    // Owner 2026-12-14: with words, so people see it is the way to reach us.
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Tooltip(
      message: _tr(context, 'Chat with us on WhatsApp'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: LandingBrand.lift(4),
        ),
        child: Material(
          color: LandingBrand.teal,
          shape: const StadiumBorder(
            side: BorderSide(color: LandingBrand.black, width: 3),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openWhatsApp(context),
            child: Padding(
              padding: phone
                  ? const EdgeInsets.fromLTRB(10, 8, 16, 8)
                  : const EdgeInsets.fromLTRB(12, 10, 20, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _WhatsAppMark(size: phone ? 26 : 32),
                  const SizedBox(width: 9),
                  _T('Chat with us',
                      style: LandingBrand.display(
                          size: phone ? 16 : 18,
                          color: LandingBrand.white,
                          height: 1.2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _gutter(double width) => width >= _wideBreak ? 48 : 20;

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _scroll = ScrollController();
  final _featuresKey = GlobalKey();
  final _levelsKey = GlobalKey();
  final _rolesKey = GlobalKey();
  final _aboutKey = GlobalKey();
  final _pricingKey = GlobalKey();
  final _contactKey = GlobalKey();
  final _content = LandingContentStore().watch();

  /// Height of the pinned top bar (toolbar + black rule). Sections scroll to
  /// sit just below it instead of under it.
  static const _navHeight = 72.0 + 3;

  void _scrollTo(GlobalKey key) {
    final target = key.currentContext?.findRenderObject();
    if (target == null || !_scroll.hasClients) return;
    final viewport = RenderAbstractViewport.of(target);
    final offset = viewport.getOffsetToReveal(target, 0).offset - _navHeight;
    _scroll.animateTo(
      offset.clamp(0.0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final showLinks = width >= 960;

    return StreamBuilder<LandingContent>(
      stream: _content,
      builder: (context, snap) => _LandingScope(
        content: snap.data ?? const LandingContent(),
        child: _buildPage(context, width, showLinks),
      ),
    );
  }

  Widget _buildPage(BuildContext context, double width, bool showLinks) {
    return Scaffold(
      backgroundColor: LandingBrand.white,
      floatingActionButton: const _WhatsAppFab(),
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverAppBar(
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: LandingBrand.white,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: 72,
            titleSpacing: _gutter(width),
            title: AppLogo(
              variant: AppLogoVariant.primary,
              height: width >= _midBreak ? 54 : 44,
            ),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(3),
              child: ColoredBox(
                color: LandingBrand.black,
                child: SizedBox(height: 3, width: double.infinity),
              ),
            ),
            actions: [
              const LanguageToggle(),
              const SizedBox(width: 4),
              if (showLinks) ...[
                // Same order as the sections appear down the page.
                _NavLink('HSK levels', () => _scrollTo(_levelsKey)),
                if (width >= 1160) _NavLink('About', () => _scrollTo(_aboutKey)),
                _NavLink('Classes', () => _scrollTo(_featuresKey)),
                if (width >= 1160) _NavLink('For parents', () => _scrollTo(_rolesKey)),
                _NavLink('Prices', () => _scrollTo(_pricingKey)),
                _NavLink('Contact us', () => _scrollTo(_contactKey),
                    strong: true),
                _NavLink('Sign in', () => context.push(_signInRoute)),
                const SizedBox(width: 8),
              ] else ...[
                if (width >= _midBreak)
                  _NavLink('Contact us', () => _scrollTo(_contactKey),
                      strong: true),
                _NavLink('Sign in', () => context.push(_signInRoute)),
              ],
              Padding(
                padding: EdgeInsets.only(right: _gutter(width)),
                child: _BrandButton(
                  label: 'Sign up',
                  compact: true,
                  onPressed: () => context.push('/register'),
                ),
              ),
            ],
          ),
          // Owner 2026-12-04: notices from the admin (holidays and so on).
          const SliverToBoxAdapter(child: _NoticeBand()),
          const SliverToBoxAdapter(child: _HeroSection()),
          const SliverToBoxAdapter(child: _Scallop()),
          SliverToBoxAdapter(
            child: KeyedSubtree(key: _levelsKey, child: const _RulerSection()),
          ),
          // Build 3: the public placement test (behind a teacher's token).
          const SliverToBoxAdapter(child: _PlacementSection()),
          SliverToBoxAdapter(
            child: KeyedSubtree(key: _aboutKey, child: const _AboutSection()),
          ),
          SliverToBoxAdapter(
            child: KeyedSubtree(
              key: _featuresKey,
              child: const _FeaturesSection(),
            ),
          ),
          SliverToBoxAdapter(
            child: KeyedSubtree(key: _rolesKey, child: const _RolesSection()),
          ),
          SliverToBoxAdapter(
            child:
                KeyedSubtree(key: _pricingKey, child: const _PricingSection()),
          ),
          if (kIsWeb) const SliverToBoxAdapter(child: _DownloadAppSection()),
          const SliverToBoxAdapter(child: _FaqSection()),
          SliverToBoxAdapter(
            child:
                KeyedSubtree(key: _contactKey, child: const _ContactSection()),
          ),
          const SliverToBoxAdapter(child: _LandingFooter()),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------

const _hskLevels = [
  ('HSK 1', '150 words'),
  ('HSK 2', '300 words'),
  ('HSK 3', '600 words'),
  ('HSK 4', '1,200 words'),
  ('HSK 5', '2,500 words'),
  ('HSK 6', '5,000 words'),
];
