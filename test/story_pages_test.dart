import 'package:chinese_tracker/features/student/widgets/story_pages.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/exercise_play_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner 2026-12-21: a story (one reading text, a few questions) is one page.
void main() {
  const story = '有一位老师批改作文时，喜欢一行一行地看，甚至每个标点都不放过。';
  PlayQuestion q(String id, String prompt) => PlayQuestion(
        id: id,
        type: ExerciseType.multipleChoice,
        prompt: prompt,
        options: const ['a', 'b', 'c', 'd'],
      );

  final questions = [
    q('81', '他为什么生气？'),
    q('82', '这段话主要谈什么？'),
    q('83', '$story\n\n梁实秋从老师那里学到，写作应该：'),
    q('84', '$story\n\n沈从文批改作文有什么特点？'),
    q('85', '$story\n\n关于汪曾祺，下列哪项正确？'),
    q('86', '$story\n\n上文主要讲的是：'),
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
    expect(StoryPages.questionText(questions[3].prompt, story), '沈从文批改作文有什么特点？');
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
}
