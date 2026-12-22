import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_dates.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../l10n/l10n.dart';
import '../../services/quiz_service.dart';

/// The Quiz card on the students' Exercises tab (owner 2026-12-16).
class QuizEntryCard extends StatelessWidget {
  const QuizEntryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppCard(
      onTap: () => context.push('/student/quiz'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.chipAmberBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.videogame_asset_outlined, color: AppColors.chipAmberFg, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.quizTitle,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: AppColors.navy),
                ),
                const SizedBox(height: 4),
                Text(l.quizEntryBody, style: TextStyle(color: AppColors.textSecondary, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => context.push('/student/quiz'),
            child: Text(l.quizPlay),
          ),
        ],
      ),
    );
  }
}

/// `/student/quiz`: the six HSK paths. Own level and below are open.
class QuizHomeScreen extends StatefulWidget {
  const QuizHomeScreen({super.key, this.source});

  final QuizSource? source;

  @override
  State<QuizHomeScreen> createState() => _QuizHomeScreenState();
}

class _QuizHomeScreenState extends State<QuizHomeScreen> {
  late final QuizSource _source = widget.source ?? QuizService();
  late Future<QuizOverview> _future = _source.overview();

  void _reload() => setState(() {
        _future = _source.overview();
      });

  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.quizTitle)),
      body: FutureBuilder<QuizOverview>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: l.quizStartFailed,
              subtitle: friendlyError(snap.error),
              action: FilledButton(onPressed: _reload, child: Text(l.quizTryAgain)),
            );
          }
          final overview = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.quizHomeIntro, style: TextStyle(color: AppColors.textSecondary, height: 1.5)),
                      const SizedBox(height: 16),
                      for (final path in overview.paths) ...[
                        _PathCard(
                          path: path,
                          onOpen: () => _open('/student/quiz/${path.hsk}'),
                          onPractise: () => _open('/student/quiz/${path.hsk}/mistakes'),
                          onWords: () => _openWords(context, path.hsk),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        l.quizCredits,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The word list has its own address: Back leaves it, Refresh reopens it.
void _openWords(BuildContext context, int hsk) => context.push('/student/quiz/$hsk/words');

/// The missed words of a path: those due today with the practice button, or
/// the day the next ones come back (practising early is still possible).
class _MissedWords extends StatelessWidget {
  const _MissedWords({required this.path, required this.onPractise});

  final QuizPath path;
  final VoidCallback onPractise;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final next = path.missedNext;
    if (path.missedDue > 0 || next == null) {
      return OutlinedButton.icon(
        onPressed: onPractise,
        icon: const Icon(Icons.replay_circle_filled_outlined),
        label: Text(l.quizMistakesDueButton(path.missedDue)),
      );
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Text(
          l.quizMistakesNext(AppDates.dayWithWeekday(next)),
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        TextButton(onPressed: onPractise, child: Text(l.quizMistakesAnyway)),
      ],
    );
  }
}

class _PathCard extends StatelessWidget {
  const _PathCard({
    required this.path,
    required this.onOpen,
    required this.onPractise,
    required this.onWords,
  });

  final QuizPath path;
  final VoidCallback onOpen;
  final VoidCallback onPractise;
  final VoidCallback onWords;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final done = path.passed;
    final share = path.total == 0 ? 0.0 : done / path.total;
    return Opacity(
      opacity: path.open ? 1 : 0.55,
      child: AppCard(
        onTap: path.open ? onOpen : null,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _head(l, done, share),
            if (path.open) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: onWords,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(l.quizWordsButton),
                  ),
                  if (path.missed > 0) _MissedWords(path: path, onPractise: onPractise),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _head(AppLocalizations l, int done, double share) => Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: path.open ? AppColors.teal : AppColors.border,
              borderRadius: BorderRadius.circular(16),
            ),
            child: path.open
                ? Text(
                    'HSK\n${path.hsk}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  )
                : Icon(Icons.lock_outline, color: AppColors.textSecondary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.quizPathTitle(path.hsk),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.navy),
                ),
                const SizedBox(height: 4),
                Text(
                  path.open ? l.quizLevelsProgress(done, path.total) : l.quizLockedHsk,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
                if (path.open) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 6,
                      backgroundColor: AppColors.border,
                      color: AppColors.teal,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (path.open) ...[
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ],
      );
}

/// `/student/quiz/:hsk`: the level map of one path, like a game board.
class QuizPathScreen extends StatefulWidget {
  const QuizPathScreen({super.key, required this.hsk, this.source});

  final int hsk;
  final QuizSource? source;

  @override
  State<QuizPathScreen> createState() => _QuizPathScreenState();
}

class _QuizPathScreenState extends State<QuizPathScreen> {
  late final QuizSource _source = widget.source ?? QuizService();
  late Future<QuizOverview> _future = _source.overview();
  final _scroll = ScrollController();
  bool _scrolled = false;

  void _reload() => setState(() {
        _scrolled = false;
        _future = _source.overview();
      });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// [level] 0 = practise the missed words.
  Future<void> _play(int level) async {
    final part = level == quizMistakesLevel ? 'mistakes' : '$level';
    await context.push('/student/quiz/${widget.hsk}/$part');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.quizPathTitle(widget.hsk)),
        actions: [
          IconButton(
            tooltip: l.quizWordsTitle(widget.hsk),
            onPressed: () => _openWords(context, widget.hsk),
            icon: const Icon(Icons.menu_book_outlined),
          ),
        ],
      ),
      body: FutureBuilder<QuizOverview>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final path = snap.data?.path(widget.hsk);
          if (snap.hasError || path == null) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: l.quizStartFailed,
              subtitle: snap.hasError ? friendlyError(snap.error) : '',
              action: FilledButton(onPressed: _reload, child: Text(l.quizTryAgain)),
            );
          }
          if (!path.open) {
            return EmptyState(
              icon: Icons.lock_outline,
              title: l.quizPathTitle(widget.hsk),
              subtitle: l.quizLockedHsk,
            );
          }
          return LayoutBuilder(builder: (context, c) {
            final width = c.maxWidth.clamp(0.0, 720.0);
            final perRow = (width / 72).floor().clamp(4, 9);
            const rowHeight = 76.0;
            if (!_scrolled) {
              _scrolled = true;
              final row = (path.unlocked - 1) ~/ perRow;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!_scroll.hasClients) return;
                final target = (row * rowHeight - 120).clamp(0.0, _scroll.position.maxScrollExtent);
                _scroll.jumpTo(target);
              });
            }
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.quizLevelsProgress(path.passed, path.total),
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _play(path.unlocked),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(l.quizContinueLevel(path.unlocked)),
                      ),
                    ],
                  ),
                ),
                if (path.missed > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _MissedWords(path: path, onPractise: () => _play(quizMistakesLevel)),
                    ),
                  ),
                Expanded(
                  child: GridView.builder(
                    controller: _scroll,
                    padding: EdgeInsets.symmetric(
                      horizontal: (c.maxWidth - width) / 2 + 16,
                      vertical: 12,
                    ),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: perRow,
                      mainAxisExtent: rowHeight,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: path.total,
                    itemBuilder: (context, i) {
                      final n = i + 1;
                      return _LevelTile(
                        number: n,
                        exam: quizIsExam(n, path.total, every: path.examEvery),
                        open: n <= path.unlocked,
                        current: n == path.unlocked,
                        stars: quizStars(path.best[n], pass: path.passScore),
                        onTap: n <= path.unlocked ? () => _play(n) : null,
                      );
                    },
                  ),
                ),
              ],
            );
          });
        },
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.number,
    required this.exam,
    required this.open,
    required this.current,
    required this.stars,
    required this.onTap,
  });

  final int number;
  final bool exam;
  final bool open;
  final bool current;
  final int stars;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final done = stars > 0;
    final Color fill = !open
        ? AppColors.border
        : exam
            ? AppColors.chipAmberBg
            : done
                ? AppColors.teal
                : AppColors.card;
    final Color ink = !open
        ? AppColors.textSecondary
        : exam
            ? AppColors.chipAmberFg
            : done
                ? Colors.white
                : AppColors.navy;
    return Semantics(
      button: open,
      label: exam ? l.quizExamLevel(number) : l.quizLevel(number),
      child: Tooltip(
        message: open ? (exam ? l.quizExamLevel(number) : l.quizLevel(number)) : l.quizLevelLocked,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fill,
                  shape: exam ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius: exam ? BorderRadius.circular(14) : null,
                  border: Border.all(
                    color: current ? AppColors.navy : AppColors.border,
                    width: current ? 3 : 1,
                  ),
                ),
                child: !open
                    ? Icon(Icons.lock_outline, size: 18, color: ink)
                    : exam
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.emoji_events_outlined, size: 18, color: ink),
                              Text('$number',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: ink)),
                            ],
                          )
                        : Text('$number', style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var s = 0; s < 3; s++)
                    Icon(
                      s < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 13,
                      color: s < stars ? AppColors.chipAmberFg : AppColors.border,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
