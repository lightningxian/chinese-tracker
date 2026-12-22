import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/load_errors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/first_load.dart';
import '../../l10n/l10n.dart';
import '../../services/quiz_service.dart';
import 'quiz_voice.dart';

/// The words of the Quiz levels a student has opened on one HSK path, level
/// by level, with their sound (owner 2026-12-22).
class QuizWordsScreen extends StatefulWidget {
  const QuizWordsScreen({super.key, required this.hsk, this.source, this.voice});

  final int hsk;
  final QuizSource? source;
  final QuizVoice? voice;

  @override
  State<QuizWordsScreen> createState() => _QuizWordsScreenState();
}

class _QuizWordsScreenState extends State<QuizWordsScreen> {
  late final QuizSource _source = widget.source ?? QuizService();
  late final QuizVoice _voice = widget.voice ?? DeviceQuizVoice.instance;
  late Future<List<QuizLevelWords>> _future = _source.words(widget.hsk);
  bool _canSpeak = false;

  @override
  void initState() {
    super.initState();
    _voice.ready().then((ok) {
      if (mounted && ok) setState(() => _canSpeak = true);
    });
  }

  @override
  void dispose() {
    unawaited(_voice.stop());
    super.dispose();
  }

  void _reload() => setState(() {
        _future = _source.words(widget.hsk);
      });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.quizWordsTitle(widget.hsk))),
      body: FutureBuilder<List<QuizLevelWords>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(20), child: LoadingBlock(lines: 6));
          }
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: l.quizWordsFailed,
              subtitle: friendlyError(snap.error),
              action: FilledButton(onPressed: _reload, child: Text(l.quizTryAgain)),
            );
          }
          // One flat list, so a path of 1,800 words builds only what shows:
          // a level number is a heading.
          final rows = <Object>[
            for (final level in snap.data!) ...[level.levelNo, ...level.words],
          ];
          return LayoutBuilder(builder: (context, c) {
            final side = ((c.maxWidth - 640) / 2).clamp(20.0, double.infinity);
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(side, 20, side, 24),
              itemCount: rows.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Text(l.quizWordsIntro, style: TextStyle(color: AppColors.textSecondary, height: 1.5));
                }
                final row = rows[i - 1];
                if (row is QuizCardWord) return _WordRow(word: row, onSay: _canSpeak ? _voice.say : null);
                return Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 4),
                  child: Semantics(
                    header: true,
                    child: Text(
                      l.quizLevel(row as int),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.navy),
                    ),
                  ),
                );
              },
            );
          });
        },
      ),
    );
  }
}

class _WordRow extends StatelessWidget {
  const _WordRow({required this.word, this.onSay});

  final QuizCardWord word;
  final void Function(String text)? onSay;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(word.hanzi, style: AppTextStyles.question.copyWith(fontSize: 24, color: AppColors.navy)),
                      Text(word.pinyin, style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
                    ],
                  ),
                  Text(word.meaning, style: TextStyle(height: 1.4, color: AppColors.textPrimary)),
                ],
              ),
            ),
            if (onSay != null)
              IconButton(
                tooltip: context.l10n.quizHearWord,
                onPressed: () => onSay!(word.hanzi),
                icon: Icon(Icons.volume_up_outlined, color: AppColors.teal),
              ),
          ],
        ),
      );
}
