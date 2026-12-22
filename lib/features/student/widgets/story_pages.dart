import '../../../services/exercise_play_service.dart';

/// One story (owner 2026-12-21): a reading text with the questions about
/// it (an HSK `83-86.` group), shown together on one page.
class StoryPage {
  const StoryPage(this.start, this.end, this.story);

  /// Index of the first and the last question of the story.
  final int start;
  final int end;
  final String story;

  int get length => end - start + 1;
  bool contains(int index) => index >= start && index <= end;
}

/// Finds the stories of a worksheet. The paper reader puts a group's text
/// on every question of the group as `text\n\nquestion`
/// (`question_import_hsk_paper.dart`), so questions in a row whose prompts
/// begin with the same text are one story. Papers scanned before this
/// change are found the same way; nothing new is stored.
abstract final class StoryPages {
  /// Shorter shared openings are not a story (two questions that both
  /// start with "请选择" are not one).
  static const minStoryLength = 20;

  /// The story page of each question, or null for a question on its own.
  static List<StoryPage?> of(List<PlayQuestion> questions) {
    final pages = List<StoryPage?>.filled(questions.length, null);
    var i = 0;
    while (i < questions.length - 1) {
      final story = _shared(questions[i].prompt, questions[i + 1].prompt);
      if (story == null) {
        i++;
        continue;
      }
      var end = i + 1;
      while (end + 1 < questions.length &&
          _startsWithStory(questions[end + 1].prompt, story)) {
        end++;
      }
      final page = StoryPage(i, end, story);
      for (var k = i; k <= end; k++) {
        pages[k] = page;
      }
      i = end + 1;
    }
    return pages;
  }

  /// The question without its story text.
  static String questionText(String prompt, String story) {
    if (!_startsWithStory(prompt, story)) return prompt;
    return prompt.substring(story.length).trimLeft();
  }

  /// [question] with only its own question text, for showing under the
  /// story. A cloze blank has no words of its own: its `第53题` becomes
  /// [blank] (the result page's "Blank 53"), or nothing in the player,
  /// where the blank's label stands above its choices.
  static PlayQuestion withoutStory(PlayQuestion question, String story,
      {String Function(int number)? blank}) {
    final text = questionText(question.prompt, story);
    final n = blankOf(text);
    if (n == null) return question.withPrompt(text);
    return question.withPrompt(blank == null ? '' : blank(n));
  }

  // The paper reader's text for a question of a group that has no words of
  // its own (`question_import_hsk_paper.dart`): a blank of the passage.
  static final _blankLabel = RegExp(r'^第\s*(\d{1,3})\s*题$');

  /// The blank's number when [questionText] is only `第53题` (HSK 5-6
  /// reading part 1: a passage with numbered blanks, four choices each).
  static int? blankOf(String questionText) {
    final m = _blankLabel.firstMatch(questionText.trim());
    return m == null ? null : int.parse(m.group(1)!);
  }

  /// The blank number of the question at [index] of a cloze story, or null.
  static int? blankAt(StoryPage page, List<PlayQuestion> questions, int index) =>
      blankOf(questionText(questions[index].prompt, page.story));

  /// A cloze story (owner 2026-12-22: `53-56.`, one passage with four
  /// blanks): blank number -> the word the student chose for it (null
  /// before a choice). Empty when not every question of [page] is a blank.
  static Map<int, String?> blanks(
    StoryPage page,
    List<PlayQuestion> questions,
    PlayAnswer? Function(PlayQuestion question) answerOf,
  ) {
    final out = <int, String?>{};
    for (var i = page.start; i <= page.end; i++) {
      final q = questions[i];
      final n = blankAt(page, questions, i);
      if (n == null) return const {};
      final chosen = answerOf(q)?.index;
      out[n] = chosen != null && chosen >= 0 && chosen < q.options.length
          ? q.options[chosen]
          : null;
    }
    return out;
  }

  /// [story] cut at its blanks: text pieces ([String]) and blank numbers
  /// ([int]) in reading order. A blank is the printed number with any
  /// underline the reader kept (`__53__`, `＿53＿`, `53`); only the first
  /// place of each number counts, and a number inside a longer one
  /// (`1953`) is not a blank.
  static List<Object> clozeParts(String story, Iterable<int> numbers) {
    final wanted = numbers.toSet();
    if (wanted.isEmpty) return [story];
    final pattern = RegExp(
        '[ \t]*[_＿﹍]*[ \t]*(?<![0-9])(${wanted.join('|')})(?![0-9])[ \t]*[_＿﹍]*[ \t]*');
    final parts = <Object>[];
    final seen = <int>{};
    var at = 0;
    for (final m in pattern.allMatches(story)) {
      final n = int.parse(m.group(1)!);
      if (!seen.add(n)) continue;
      if (m.start > at) parts.add(story.substring(at, m.start));
      parts.add(n);
      at = m.end;
    }
    if (at < story.length) parts.add(story.substring(at));
    return parts;
  }

  /// The first question after [page] (or after [index] when it is on its
  /// own).
  static int nextIndex(List<StoryPage?> pages, int index) =>
      (index < pages.length ? pages[index]?.end ?? index : index) + 1;

  /// The first question of the page before the one holding [index].
  static int previousIndex(List<StoryPage?> pages, int index) {
    final start = index < pages.length ? pages[index]?.start ?? index : index;
    final before = start - 1;
    if (before < 0) return 0;
    return pages[before]?.start ?? before;
  }

  static bool _startsWithStory(String prompt, String story) =>
      prompt.startsWith(story) &&
      prompt.length > story.length &&
      prompt.substring(story.length).startsWith('\n\n');

  /// The text two prompts share before a blank line, when it is long
  /// enough to be a story and both have a question after it.
  static String? _shared(String a, String b) {
    final limit = a.length < b.length ? a.length : b.length;
    var same = 0;
    while (same < limit && a.codeUnitAt(same) == b.codeUnitAt(same)) {
      same++;
    }
    final cut = a.substring(0, same).lastIndexOf('\n\n');
    if (cut < minStoryLength) return null;
    final story = a.substring(0, cut);
    if (story.trim().length < minStoryLength) return null;
    if (!_startsWithStory(a, story) || !_startsWithStory(b, story)) return null;
    if (questionText(a, story).isEmpty || questionText(b, story).isEmpty) {
      return null;
    }
    return story;
  }
}
