import 'package:chinese_tracker/features/student/widgets/story_pages.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Every text here is made up. Owner 2026-12-21: a story (one reading text, a few questions) is one page.
void main() {
  const story = '我家的小猫每天早上都跑到花园里，坐在大树下面看小鸟。';
  PlayQuestion q(String id, String prompt) => PlayQuestion(
        id: id,
        type: ExerciseType.multipleChoice,
        prompt: prompt,
        options: const ['a', 'b', 'c', 'd'],
      );

  final questions = [
    q('81', '他为什么生气？'),
    q('82', '这段话主要谈什么？'),
    q('83', '$story\n\n小猫为什么跑到花园里？'),
    q('84', '$story\n\n小猫最喜欢什么？'),
    q('85', '$story\n\n关于花园，哪句话是对的？'),
    q('86', '$story\n\n这个故事讲的是什么？'),
    q('87', '另一个故事，讲的是一个人去北京旅游的经历。\n\n他去了哪里？'),
  ];

  test('questions sharing a reading text are one story', () {
    final pages = StoryPages.of(questions);
    expect(pages[0], isNull);
    expect(pages[1], isNull);
    for (var i = 2; i <= 5; i++) {
      expect(pages[i]!.start, 2);
      expect(pages[i]!.end, 5);
      expect(pages[i]!.story, story);
    }
    // A text with only one question is not a story page.
    expect(pages[6], isNull);
  });

  test('the question is shown without the story', () {
    expect(StoryPages.questionText(questions[3].prompt, story), '小猫最喜欢什么？');
    final shown = StoryPages.withoutStory(questions[3], story);
    expect(shown.id, '84');
    expect(shown.options, questions[3].options);
  });

  test('Next and Back move a whole story', () {
    final pages = StoryPages.of(questions);
    expect(StoryPages.nextIndex(pages, 1), 2);
    expect(StoryPages.nextIndex(pages, 2), 6);
    expect(StoryPages.nextIndex(pages, 4), 6);
    expect(StoryPages.previousIndex(pages, 6), 2);
    expect(StoryPages.previousIndex(pages, 3), 1);
    expect(StoryPages.previousIndex(pages, 0), 0);
  });

  test('a short shared opening is not a story', () {
    final pages = StoryPages.of([
      q('1', '请选择\n\n你好'),
      q('2', '请选择\n\n再见'),
    ]);
    expect(pages, [null, null]);
  });

  // Owner 2026-12-22: HSK 5-6 reading part 1, one passage with numbered
  // blanks and four choices for each (text made up for the test).
  group('cloze', () {
    const passage = '小王每天早上 __21__ 去公园跑步。他说跑步让他一整天都21 22很有精神，'
        '所以1921年以后他从来没有＿23＿过一天。';
    PlayQuestion blank(int n, List<String> options) => PlayQuestion(
          id: '$n',
          type: ExerciseType.multipleChoice,
          prompt: '$passage\n\n第$n题',
          options: options,
        );
    final qs = [
      blank(21, const ['都', '才', '再', '还']),
      blank(22, const ['感到', '觉得', '显得', '看来']),
      blank(23, const ['停', '休', '断', '误']),
    ];

    test('the blanks are one story; each blank has no text of its own', () {
      final pages = StoryPages.of(qs);
      expect((pages[0]!.start, pages[0]!.end), (0, 2));
      expect(StoryPages.blankAt(pages[0]!, qs, 1), 22);
      expect(StoryPages.withoutStory(qs[0], passage).prompt, '');
      expect(StoryPages.withoutStory(qs[0], passage, blank: (n) => 'Blank $n').prompt, 'Blank 21');
    });

    test('the chosen words fill their blanks', () {
      final page = StoryPages.of(qs)[0]!;
      final answers = {'21': const PlayAnswer.index(0), '23': const PlayAnswer.index(9)};
      expect(StoryPages.blanks(page, qs, (q) => answers[q.id]), {21: '都', 22: null, 23: null});
    });

    test('the passage is cut at each blank once; 1921 is not blank 21', () {
      final parts = StoryPages.clozeParts(passage, const [21, 22, 23]);
      expect(parts.whereType<int>(), [21, 22, 23]);
      expect(parts.first, '小王每天早上');
      expect(parts[2], '去公园跑步。他说跑步让他一整天都21 ');
      expect((parts[4] as String).contains('1921年'), isTrue);
      expect(parts.last, '过一天。');
    });

    test('an ordinary story has no blanks', () {
      final page = StoryPages.of(questions)[2]!;
      expect(StoryPages.blanks(page, questions, (_) => null), isEmpty);
      expect(StoryPages.clozeParts(story, const []), [story]);
    });
  });
}
