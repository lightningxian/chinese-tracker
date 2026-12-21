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
  /// story.
  static PlayQuestion withoutStory(PlayQuestion question, String story) =>
      question.withPrompt(questionText(question.prompt, story));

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
