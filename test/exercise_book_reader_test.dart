import 'dart:typed_data';

import 'package:chinese_tracker/core/utils/answer_key_parser.dart';
import 'package:chinese_tracker/models/exercise_type.dart';
import 'package:chinese_tracker/services/exercise_book/book_page.dart';
import 'package:chinese_tracker/services/exercise_book/book_pictures.dart';
import 'package:chinese_tracker/services/exercise_book/exercise_book.dart';
import 'package:chinese_tracker/services/exercise_book/exercise_book_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'support/book_page_builder.dart';

// Owner 2026-12-24: the reader of the centre's Exercise Books. The pages are
// drawn here and every sentence is made up; the real books stay private.

typedef Draw = void Function(BookPageBuilder page);

/// A file of drawn pages, each with the book's [name] at the top.
List<BookPage> pagesOf(String name, List<Draw> pages) => [
      for (final (i, draw) in pages.indexed)
        (() {
          final page = BookPageBuilder(i + 1)..header(name);
          draw(page);
          return page.build();
        })(),
    ];

/// A key page: its title and lines of `number. answer` cells by x.
Draw keyPage(String title, List<Map<double, String>> lines) => (page) {
      page.row(60, {44: 'KUNCI JAWABAN $title'}, size: 17);
      for (final (i, line) in lines.indexed) {
        page.row(110 + 33.0 * i, line);
      }
    };

ExerciseBook readBook(List<BookPage> pages, {List<BookPage>? answers}) {
  final book = ExerciseBookReader.read(pages, answers: answers);
  expect(book, isNotNull, reason: 'the reader does not know this book');
  return book!;
}

List<String> textsOf(BookSheet s) => [for (final q in s.questions) q.text];

List<int> numbersOf(BookSheet s) =>
    [for (final q in s.questions) q.printedNumber];

/// The right choice as its words, or null when the question has no answer.
String? rightChoice(BookQuestion q) => q.item.keyMissing
    ? null
    : q.item.question.options[q.item.question.correctIndex];

List<String?> rightChoices(BookSheet s) =>
    [for (final q in s.questions) rightChoice(q)];

/// The issues as kind → numbers.
Map<BookIssueKind, List<int>> issuesOf(BookSheet s) =>
    {for (final i in s.issues) i.kind: i.numbers};

// ---- Pages used by more than one test ----

const wordBoxName = 'Exercise Book 2 - 4';

/// Isi kata (A): two parts, each with its box and the numbers 1 to 3.
void wordBoxPage(BookPageBuilder page) {
  page
    ..row(50, {44: 'LATIHAN ISI KATA (A)'}, size: 17)
    ..row(70, {44: '(Pilih kata yang tepat untuk melengkapi kalimat)'}, size: 11)
    ..row(110, {60: 'A 牛奶', 160: 'B 跑步', 260: 'C 一共', 360: 'D 便宜'})
    ..row(145, {44: '例如：我每天早上喝一杯（ A ）。'})
    ..row(180, {44: '1. 他每天都去公园（      ）。'})
    ..row(215, {44: '2. 这个杯子很（      ），我想买两个。'})
    ..row(250, {44: '3. A：你们（      ）有几个人？'})
    ..row(280, {72: 'B：我们有五个人。'})
    ..row(340, {60: 'A 游泳', 160: 'B 生病', 260: 'C 铅笔', 360: 'D 旁边'})
    ..row(380, {44: '1. 弟弟（      ）了，今天在家休息。'})
    ..row(415, {44: '2. 商店在学校的（      ）。'})
    ..row(450, {44: '3. 夏天我喜欢去（      ）。'});
}

const matchingName = 'Exercise Book 2 - 5';

/// Pasangkan kalimat (A): replies in two columns, some on two lines.
void matchingPage(BookPageBuilder page) {
  page
    ..row(50, {160: 'LATIHAN PASANGKAN KALIMAT (A)'}, size: 13)
    ..row(83, {36: 'A. 我喝茶。', 300: 'C. 他明天坐飞机回来。'})
    ..row(107, {36: 'B. 今天太冷了，我们在家'})
    ..row(131, {62: '看电视吧。', 300: 'D. 就在桌子上面，你没'})
    ..row(150, {326: '看见吗？'})
    ..row(170, {52: '例如：你想喝什么？', 420: '（ A ）'})
    ..row(205, {36: '1. 我的书在哪儿？', 420: '(      )'})
    ..row(240, {36: '2. 我们出去玩儿吧。', 420: '(      )'})
    ..row(275, {36: '3. 你爸爸什么时候到家？', 420: '(      )'});
}

const readingName = 'Exercise Book 2 - 6';

/// Pemahaman bacaan (A): a short text of its own above each question.
void readingPage(BookPageBuilder page) {
  page
    ..row(48, {44: 'PEMAHAMAN BACAAN (A)'}, size: 13)
    ..row(66, {43: '(Bacalah teks, lalu pilih jawaban yang tepat)'}, size: 10)
    ..row(100, {43: '1.', 75: '小王喜欢吃鱼，不喜欢吃羊肉，所以他每天'})
    ..row(125, {75: '都去买鱼。'})
    ..row(150, {76: '★ 小王喜欢吃什么？'})
    ..row(175, {95: 'A 羊肉', 230: 'B 鱼', 350: 'C 鸡蛋'})
    ..row(210, {43: '2.', 75: '我家离公司很近，我走路去上班。'})
    ..row(235, {76: '★ 他怎么去上班？'})
    ..row(260, {95: 'A 走路', 230: 'B 坐车', 350: 'C 骑车'})
    ..row(295, {43: '3.', 75: '外面下雨了，你带伞去吧。'})
    ..row(320, {76: '★ 今天天气怎么样？'})
    ..row(345, {95: 'A 晴天', 230: 'B 下雪', 350: 'C 下雨'});
}

const storiesName = 'Exercise Book 2 - 1';

/// One story page: a title, two lines of text, two questions on the left and
/// one on the right that stands a little higher.
void shortStory(BookPageBuilder page, String title, String who) {
  page
    ..row(60, {270: title}, size: 18)
    ..row(97, {62: '$who住在北京，他每天早上六点起床，然后去公园跑步。'}, size: 16)
    ..row(128, {62: '他很高兴。'})
    ..row(273, {55: '1. $who住在哪儿？'})
    ..row(304, {93: 'a. 北京'})
    ..row(328, {93: 'b. 上海'})
    ..row(390, {55: '2. $who几点起床？'})
    ..row(424, {93: 'a. 五点'})
    ..row(448, {93: 'b. 六点'})
    ..row(268, {310: '3. $who去公园做什么？'})
    ..row(299, {342: 'a. 跳舞'})
    ..row(323, {342: 'b. 跑步'});
}

const vocabularyName = 'Exercise Book 2 - 2';

/// Tes kosakata, printed loosely: letters 2 points apart, words 4.
void vocabularyPage(BookPageBuilder page) {
  page.row(46, {37: 'Exercise Book 2 - Tes Kosakata Bacaan 1-12'}, size: 15);
  page.row(80, {284: 'Pinyin', 440: 'Hanzi'}, size: 11);
  for (final (i, word) in const [
    'Sebuah Meja / Bangku',
    'Air Teh',
    'Pergi ke Pasar',
  ].indexed) {
    page.row(
      115 + 34.0 * i,
      {
        36: '${i + 1}. $word',
        216: '=',
        229: '_____________________',
        380: '=',
        395: '_____________________',
      },
      gap: 2,
      space: 4,
    );
  }
}

const wordOrderName = 'Exercise Book 4 - Writing 02';

/// Menyusun kalimat (A1): the parts of each sentence far apart, over a line.
Draw wordOrderPage(List<List<String>> questions) => (page) {
      page.row(60, {156: 'LATIHAN MENYUSUN KALIMAT (A1)'}, size: 17);
      for (final (i, parts) in questions.indexed) {
        final y = 100 + 64.0 * i;
        page.row(y, {
          36: '${i + 1}.',
          for (final (k, p) in parts.indexed) 58 + 100.0 * k: p,
        });
        page.row(y + 36, {85: '_' * 50});
      }
    };

Draw wordOrderKey(List<String> sentences) =>
    keyPage('MENYUSUN KALIMAT (A1)', [
      for (final (i, s) in sentences.indexed) {58: '${i + 1}. $s'},
    ]);

const pictureName = 'Exercise Book 4 - Writing 01';

/// Kalimat sesuai gambar (A): number, room for the picture, the word.
void picturePage(BookPageBuilder page) {
  page.row(60, {
    37: 'Buatlah Kalimat Sesuai Dengan Gambar Yang Tersedia ! (HSK 4)',
    500: '(A)',
  }, size: 12);
  for (final (i, word) in const ['帽子', '一共', '跑步'].indexed) {
    page.row(149 + 89.0 * i, {36: '${i + 1}.', 183: '$word：', 260: '—' * 20});
  }
}

void main() {
  group('Which book it is', () {
    String? codeOf(String header) =>
        ExerciseBookReader.codeOf(pagesOf(header, [(_) {}]));

    test('the code comes from the name at the top of the page', () {
      expect(codeOf('Exercise Book 2 - 4'), 'EB2-4');
      expect(codeOf('Exercise Book 3 - Reading 03'), 'EB3-R03');
      expect(codeOf('Exercise Book 4 - Writing 02'), 'EB4-W02');
    });

    test('a file with a second part gets its own code', () {
      final pages = pagesOf('Exercise Book 2 - 4', [
        (page) => page.row(18, {529: 'Part II'}, size: 7),
      ]);
      expect(ExerciseBookReader.codeOf(pages), 'EB2-4II');
    });

    test('another file is not an Exercise Book', () {
      expect(codeOf('HSK 2 Practice Paper'), isNull);
      expect(codeOf('Exercise Book'), isNull);
      expect(ExerciseBookReader.codeOf(const []), isNull);
      expect(
        ExerciseBookReader.read(pagesOf('HSK 2 Practice Paper', [wordBoxPage])),
        isNull,
      );
    });

    test('an Exercise Book without questions gives no book', () {
      final empty = pagesOf(wordBoxName, [
        (page) => page.row(50, {44: 'LATIHAN ISI KATA (A)'}, size: 17),
      ]);
      expect(ExerciseBookReader.read(empty), isNull);
    });
  });

  group('Word box', () {
    late final book = readBook(pagesOf(wordBoxName, [
      wordBoxPage,
      keyPage('LATIHAN ISI KATA (A)', [
        {43: '1. B', 245: '1. B'},
        {43: '2. D', 245: '2. D'},
        {43: '3. C', 245: '3. A'},
      ]),
    ]));
    late final sheet = book.sheets.single;

    test('the worksheet carries the name, level and package of the book', () {
      expect(book.code, 'EB2-4');
      expect(book.level, 'HSK 2');
      expect(book.form, BookForm.wordBox);
      expect(book.unreadPages, isEmpty);
      expect(sheet.code, 'EB2-4-A');
      expect(sheet.title, 'Exercise Book 2-4 (A) · Isi Kata');
      expect(sheet.questions.first.item.sheetCode, 'EB2-4-A');
      expect(sheet.questions.first.item.level, 'HSK 2');
    });

    test('two parts that both start at 1 stay two parts with their own box',
        () {
      expect(numbersOf(sheet), [1, 2, 3, 1, 2, 3]);
      expect([for (final q in sheet.questions) q.item.section], [
        for (var i = 0; i < 3; i++) '第一部分',
        for (var i = 0; i < 3; i++) '第二部分',
      ]);
      expect(sheet.questions[0].item.question.options,
          ['牛奶', '跑步', '一共', '便宜']);
      expect(sheet.questions[3].item.question.options,
          ['游泳', '生病', '铅笔', '旁边']);
      expect(sheet.questions.first.type, ExerciseType.readingCloze);
    });

    test('the left column of the key belongs to the first part', () {
      expect(rightChoices(sheet), ['跑步', '便宜', '一共', '生病', '旁边', '游泳']);
      expect(sheet.keyCount, 6);
      expect(sheet.issues, isEmpty);
    });

    test('the blank, the second speaker and the example', () {
      expect(textsOf(sheet).take(3), [
        '他每天都去公园（ ）。',
        '这个杯子很（ ），我想买两个。',
        'A：你们（ ）有几个人？\nB：我们有五个人。',
      ]);
    });

    test('a box without letters, answered with the word itself', () {
      final typed = readBook(pagesOf('Exercise Book 3 - Writing 02', [
        (page) => page
          ..row(50, {28: 'LATIHAN TULIS KATA (A)'}, size: 18)
          ..row(86, {36: '电影', 130: '衣服', 220: '一起', 310: '累'})
          ..row(124, {28: '1. 我们', 116: '_________', 200: '去吃饭吧。'})
          ..row(150, {28: '2. 她买了一件新', 190: '_________', 270: '。'}),
        keyPage('TULIS KATA (A)', [
          {43: '1. 一起'},
          {43: '2. 衣服'},
        ]),
      ])).sheets.single;
      expect(typed.code, 'EB3-W02-A');
      expect(textsOf(typed), ['我们____去吃饭吧。', '她买了一件新____。']);
      expect(rightChoices(typed), ['一起', '衣服']);
      expect(typed.issues, isEmpty);
    });
  });

  group('Matching', () {
    late final sheet = readBook(pagesOf(matchingName, [
      matchingPage,
      keyPage('LATIHAN PASANGKAN KALIMAT (A)', [
        {37: '1. D'},
        {37: '2. B'},
        {37: '3. C'},
      ]),
    ])).sheets.single;

    test('the second line of a reply goes back to its own column', () {
      for (final q in sheet.questions) {
        expect(q.item.question.options, [
          '我喝茶。',
          '今天太冷了，我们在家看电视吧。',
          '他明天坐飞机回来。',
          '就在桌子上面，你没看见吗？',
        ]);
      }
    });

    test('sentences without their ( ), and without the example', () {
      expect(sheet.questions.first.type, ExerciseType.matching);
      expect(textsOf(sheet), ['我的书在哪儿？', '我们出去玩儿吧。', '你爸爸什么时候到家？']);
      expect(rightChoices(sheet),
          ['就在桌子上面，你没看见吗？', '今天太冷了，我们在家看电视吧。', '他明天坐飞机回来。']);
      expect(sheet.issues, isEmpty);
    });

    test('a reply that wraps on the right beside a new one on the left', () {
      final sheet = readBook(pagesOf(matchingName, [
        (page) => page
          ..row(50, {160: 'LATIHAN PASANGKAN KALIMAT (A)'}, size: 13)
          ..row(83, {36: 'A. 我喝茶。', 300: 'C. 他明天坐飞机从上海'})
          ..row(107, {36: 'B. 我在家看书。', 326: '回来。'})
          ..row(150, {36: '1. 你想喝什么？', 420: '(      )'}),
      ])).sheets.single;
      expect(sheet.questions.single.item.question.options,
          ['我喝茶。', '我在家看书。', '他明天坐飞机从上海回来。']);
    });

    test('small pinyin above the characters is left out', () {
      final plain = readBook(pagesOf(matchingName, [matchingPage]));
      final withPinyin = readBook(pagesOf(matchingName, [
        (page) {
          matchingPage(page);
          page
            ..pinyinOver(83, {62: 'wǒ hē chá', 326: 'tā míngtiān zuò fēijī'})
            ..pinyinOver(107, {62: 'jīntiān tài lěng le', 326: 'huílái'})
            ..pinyinOver(205, {58: 'wǒ de shū zài nǎr'})
            ..pinyinOver(240, {58: 'wǒmen chūqù wánr ba'});
        },
      ]));
      final a = plain.sheets.single, b = withPinyin.sheets.single;
      expect(textsOf(b), textsOf(a));
      expect(b.questions.first.item.question.options,
          a.questions.first.item.question.options);
      expect(withPinyin.unreadPages, isEmpty);
    });
  });

  group('Reading', () {
    test('a text of its own above each question', () {
      final sheet = readBook(pagesOf(readingName, [
        readingPage,
        keyPage('', [
          {44: 'Paket A', 144: 'Paket B'},
          {44: '1. B', 144: '1. C'},
          {44: '2. A', 144: '2. C'},
          {44: '3. C', 144: '3. A'},
        ]),
      ])).sheets.single;
      expect(sheet.questions.first.type, ExerciseType.multipleChoice);
      expect(sheet.questions.first.story, '小王喜欢吃鱼，不喜欢吃羊肉，所以他每天都去买鱼。');
      expect(sheet.questions.first.item.question.prompt,
          '小王喜欢吃鱼，不喜欢吃羊肉，所以他每天都去买鱼。\n\n小王喜欢吃什么？');
      expect(sheet.questions[1].story, '我家离公司很近，我走路去上班。');
      expect(textsOf(sheet), ['小王喜欢吃什么？', '他怎么去上班？', '今天天气怎么样？']);
      expect(sheet.questions.first.item.question.options, ['羊肉', '鱼', '鸡蛋']);
      // The key has a column for every package; this one is A.
      expect(rightChoices(sheet), ['鱼', '走路', '下雨']);
      expect(sheet.issues, isEmpty);
    });

    test('one text for several questions, then the next text', () {
      final sheet = readBook(pagesOf('Exercise Book 3 - Reading 12', [
        (page) => page
          ..row(50, {192: 'LATIHAN PEMAHAMAN BACAAN (G)'}, size: 13)
          ..row(72, {37: '第1-3题：请选出正确答案。'})
          ..row(100, {64: '我有一只小狗，它的名字叫小白。每天下午我和它'})
          ..row(120, {37: '去公园玩儿，它跑得很快。'})
          ..row(140, {64: '晚上它睡在我的房间里。'})
          ..row(170, {37: '1. ★ 小白是什么？'})
          ..row(190, {66: 'A 小猫', 230: 'B 小狗', 390: 'C 小鸟'})
          ..row(215, {37: '2. ★ 他们下午去哪儿？'})
          ..row(235, {66: 'A 公园', 230: 'B 商店', 390: 'C 学校'})
          ..row(270, {64: '这个周末姐姐要去北京旅游。'})
          ..row(300, {37: '3. ★ 姐姐什么时候去北京？'})
          ..row(320, {66: 'A 今天', 230: 'B 明年', 390: 'C 周末'}),
      ])).sheets.single;
      const dog = '我有一只小狗，它的名字叫小白。每天下午我和它去公园玩儿，它跑得很快。\n晚上它睡在我的房间里。';
      expect([for (final q in sheet.questions) q.story],
          [dog, dog, '这个周末姐姐要去北京旅游。']);
      expect(textsOf(sheet), ['小白是什么？', '他们下午去哪儿？', '姐姐什么时候去北京？']);
      expect(sheet.questions.last.item.question.options, ['今天', '明年', '周末']);
    });

    test('a question with fewer choices than the others is listed', () {
      final sheet = readBook(pagesOf(readingName, [
        (page) => page
          ..row(48, {44: 'PEMAHAMAN BACAAN (A)'}, size: 13)
          ..row(100, {43: '1.', 75: '她今天很忙，没吃饭。'})
          ..row(125, {76: '★ 她今天怎么样？'})
          ..row(150, {95: 'A 很忙', 230: 'B 很冷', 350: 'C 很饿'})
          ..row(190, {43: '2.', 75: '哥哥在医院工作。'})
          ..row(215, {76: '★ 哥哥在哪儿工作？'})
          ..row(240, {95: 'A 医院', 230: 'B 饭店'}),
      ])).sheets.single;
      expect(issuesOf(sheet), {BookIssueKind.missingChoices: [2]});
    });
  });

  group('Short stories', () {
    /// Questions 1 to 3 left, 5 to 7 right and a little higher; 6 is a task
    /// without choices and an extra task stands under the right column.
    void page(BookPageBuilder page) {
      page
        ..row(60, {267: '我的小狗'}, size: 18)
        ..row(97, {62: '我有一只小狗，它今年已经三岁了。它有一个黑黑的小鼻子，还有两个'}, size: 17)
        ..row(128, {62: '很长的耳朵。'}, size: 17)
        // Pinyin beside a character, printed letter by letter.
        ..row(159, {62: '小狗每天都跟我去跑步'}, size: 16)
        ..row(159, {250: '(p à o b ù)', 330: '。'}, size: 12, space: 4)
        ..row(273, {55: '1. 小狗几岁了？'})
        ..row(304, {93: 'a. 两岁'})
        ..row(328, {93: 'b. 三岁'})
        ..row(352, {93: 'c. 四岁'})
        ..row(390, {55: '2. 小狗的耳朵怎么样？'})
        ..row(424, {93: 'a. 很长'})
        ..row(448, {93: 'b. 很短'})
        ..row(471, {93: 'c. 很红'})
        ..row(510, {55: '3. 谁跟小狗去跑步？'})
        ..row(540, {93: 'a. 我'})
        ..row(564, {93: 'b. 爸爸'})
        ..row(588, {93: 'c. 老师'})
        ..row(267, {310: '5. 小狗的鼻子是什么颜'})
        ..row(291, {328: '色的？'})
        ..row(316, {342: 'a. 白'})
        ..row(340, {342: 'b. 黑'})
        ..row(364, {342: 'c. 红'})
        ..row(395, {310: '6. 小狗喜欢（      ）。'})
        ..row(430, {310: '7. 小狗每天做什么？'})
        ..row(460, {342: 'a. 跑步'})
        ..row(484, {342: 'b. 唱歌'})
        ..row(508, {342: 'c. 看书和'})
        ..row(532, {364: '睡觉'})
        ..row(570, {330: '圈一圈对的词！'})
        ..row(600, {330: '1) 小(狗/够)'});
    }

    late final sheet = readBook(pagesOf(storiesName, [page])).sheets.single;

    test('title, paragraphs, and pinyin in brackets put together', () {
      expect(sheet.code, 'EB2-1-01');
      expect(sheet.title, 'Exercise Book 2-1 (01) · 我的小狗');
      expect(
        sheet.questions.first.story,
        '我有一只小狗，它今年已经三岁了。它有一个黑黑的小鼻子，还有两个很长的耳朵。\n'
        '小狗每天都跟我去跑步(pàobù)。',
      );
    });

    test('two columns of questions, the right one a little higher', () {
      expect(numbersOf(sheet), [1, 2, 3, 5, 7]);
      expect(textsOf(sheet), [
        '小狗几岁了？',
        '小狗的耳朵怎么样？',
        '谁跟小狗去跑步？',
        '小狗的鼻子是什么颜色的？',
        '小狗每天做什么？',
      ]);
      expect([for (final q in sheet.questions) q.item.question.options], [
        ['两岁', '三岁', '四岁'],
        ['很长', '很短', '很红'],
        ['我', '爸爸', '老师'],
        ['白', '黑', '红'],
        ['跑步', '唱歌', '看书和睡觉'],
      ]);
    });

    test('the gap in the numbers and the task left out are both listed', () {
      expect(issuesOf(sheet), {
        BookIssueKind.missingQuestion: [4],
        BookIssueKind.leftOut: [6],
      });
    });

    test('a separate key with a heading for each story', () {
      final book = readBook(
        pagesOf(storiesName, [
          (page) => shortStory(page, '小王', '小王'),
          (page) => shortStory(page, '小李', '小李'),
        ]),
        answers: pagesOf(storiesName, [
          (page) => page
            ..row(60, {44: 'KUNCI JAWABAN'}, size: 17)
            ..row(100, {44: 'Cerita 1'})
            ..row(130, {44: '1. a', 144: '2. b', 244: '3. b'})
            ..row(170, {44: 'Cerita 2'})
            ..row(200, {44: '1. b', 144: '2. a', 244: '3. a'}),
        ]),
      );
      expect([for (final s in book.sheets) s.code], ['EB2-1-01', 'EB2-1-02']);
      expect(rightChoices(book.sheets[0]), ['北京', '六点', '跑步']);
      expect(rightChoices(book.sheets[1]), ['上海', '五点', '跳舞']);
      expect(book.keyFromOtherBook, isFalse);
      expect([for (final s in book.sheets) ...s.issues], isEmpty);
    });

    test('a page that cannot be read does not move the answers of the next',
        () {
      final book = readBook(
        pagesOf(storiesName, [
          (page) => shortStory(page, '小王', '小王'),
          (page) => page.row(60, {270: '小李'}, size: 18),
          (page) => shortStory(page, '小张', '小张'),
        ]),
        answers: pagesOf(storiesName, [
          (page) => page
            ..row(60, {44: 'KUNCI JAWABAN'}, size: 17)
            ..row(100, {44: 'Cerita 1'})
            ..row(130, {44: '1. a', 144: '2. b', 244: '3. b'})
            ..row(170, {44: 'Cerita 2'})
            ..row(200, {44: '1. b', 144: '2. a', 244: '3. a'})
            ..row(240, {44: 'Cerita 3'})
            ..row(270, {44: '1. a', 144: '2. b', 244: '3. b'}),
        ]),
      );
      expect(book.unreadPages, [2]);
      // Its own answers, or none; never those of story 2.
      expect(rightChoices(book.sheets.last),
          [anyOf(isNull, '北京'), anyOf(isNull, '六点'), anyOf(isNull, '跑步')]);
    });

    test('a line that ends with a comma does not end its paragraph', () {
      final sheet = readBook(pagesOf(storiesName, [
        (page) {
          shortStory(page, '小王', '小王');
          page
            ..row(159, {62: '他有一个很好的朋友，'}, size: 16)
            ..row(190, {62: '名字叫大明。'}, size: 16);
        },
      ])).sheets.single;
      expect(sheet.questions.first.story, contains('他有一个很好的朋友，名字叫大明。'));
    });
  });

  group('Vocabulary', () {
    test('without a key: loose letters become words, and no answers', () {
      final book = readBook(pagesOf(vocabularyName, [vocabularyPage]));
      expect([for (final s in book.sheets) s.code], ['EB2-2-HZ', 'EB2-2-PY']);
      for (final s in book.sheets) {
        expect(textsOf(s), ['Sebuah Meja / Bangku', 'Air Teh', 'Pergi ke Pasar']);
        expect(s.keyCount, isNull);
        expect(s.answered, 0);
        expect(s.issues, isEmpty);
      }
    });

    test('with an answer PDF: pinyin, hanzi and their other forms', () {
      final book = readBook(
        pagesOf(vocabularyName, [vocabularyPage]),
        answers: pagesOf(vocabularyName, [
          (page) => page
            ..row(60, {37: 'Kunci Jawaban Tes Kosakata'})
            ..row(100, {
              37: '1. Sebuah Meja / Bangku = yì zhāng zhuōzi = 一张桌子 / 桌子',
            }, size: 11)
            ..row(130, {37: '3. Pergi ke Pasar = qù shìchǎng = 去市场'},
                size: 11),
        ]),
      );
      final [hanzi, pinyin] = book.sheets;
      expect([for (final q in hanzi.questions) q.type],
          everyElement(ExerciseType.typeHanzi));
      expect([for (final q in pinyin.questions) q.type],
          everyElement(ExerciseType.typePinyin));
      expect([for (final q in hanzi.questions) q.item.question.options], [
        ['一张桌子', '桌子'],
        <String>[],
        ['去市场'],
      ]);
      expect([for (final q in pinyin.questions) q.item.question.options], [
        ['yì zhāng zhuōzi'],
        <String>[],
        ['qù shìchǎng'],
      ]);
      for (final s in book.sheets) {
        expect(issuesOf(s), {BookIssueKind.missingAnswer: [2]});
        expect([for (final q in s.questions) q.item.keyMissing],
            [false, true, false]);
      }
    });

    test('two packages that both start at 1 keep their own words', () {
      Draw words(String package, String line) => (page) => page
        ..row(60, {37: 'Tes Kosakata ($package)'})
        ..row(115, {36: line, 216: '=', 229: '_____', 380: '=', 395: '_____'},
            size: 11);
      Draw key(String package, String line) => (page) => page
        ..row(60, {37: 'Kunci Jawaban Tes Kosakata ($package)'})
        ..row(115, {36: line}, size: 11);
      final book = readBook(
        pagesOf(vocabularyName, [words('A', '1. Buku'), words('B', '1. Teh')]),
        answers: pagesOf(vocabularyName, [
          key('A', '1. Buku = shū = 书'),
          key('B', '1. Teh = chá = 茶'),
        ]),
      );
      expect([
        for (final s in book.sheets) s.questions.single.item.question.options,
      ], [
        ['书'],
        ['shū'],
        ['茶'],
        ['chá'],
      ]);
    });
  });

  group('Word order', () {
    BookSheet sheetOf(List<List<String>> parts, List<String> key) => readBook(
          pagesOf(wordOrderName, [wordOrderPage(parts), wordOrderKey(key)]),
        ).sheets.single;

    test('the parts are put in the order of the sentence in the key', () {
      final sheet = sheetOf([
        ['很好吃', '做的', '妈妈', '饺子'],
        ['一本书', '他', '买了', '昨天'],
      ], [
        '妈妈做的饺子很好吃。',
        '昨天他买了一本书。 / 他昨天买了一本书。',
      ]);
      expect(sheet.code, 'EB4-W02-A1');
      expect(sheet.questions.first.type, ExerciseType.composeSentences);
      expect([for (final q in sheet.questions) q.item.question.segments], [
        ['妈妈', '做的', '饺子', '很好吃'],
        ['昨天', '他', '买了', '一本书'],
      ]);
      expect(sheet.questions[1].item.question.altOrders, ['他昨天买了一本书。']);
      expect(sheet.answered, 2);
      expect(sheet.issues, isEmpty);
    });

    test('a sentence with other words is no answer', () {
      final sheet = sheetOf([
        ['很好吃', '做的', '妈妈', '饺子'],
        ['一本书', '他', '买了', '昨天'],
      ], [
        '爸爸做的饺子很好吃。',
        '昨天他买了一本书。',
      ]);
      final first = sheet.questions.first;
      expect(first.item.keyMissing, isTrue);
      expect(first.needsAnswer, isTrue);
      expect(first.item.question.segments, ['很好吃', '做的', '妈妈', '饺子']);
      expect(sheet.questions[1].item.keyMissing, isFalse);
      expect(issuesOf(sheet), {BookIssueKind.answerNotMatched: [1]});
    });

    test('goes back one step when the longest part leads nowhere', () {
      // 大学生 fits at the start too, but then nothing goes on with 活.
      final sheet = sheetOf([
        ['大学生', '生活', '大学', '都喜欢'],
      ], [
        '大学生都喜欢大学生活。',
      ]);
      expect(sheet.questions.single.item.question.segments,
          ['大学生', '都喜欢', '大学', '生活']);
      expect(
        AnswerKeyParser.orderSegments(
            ['大学生', '很有意思', '生活', '大学', '都说'], '大学生活很有意思，大学生都说。'),
        ['大学', '生活', '很有意思', '大学生', '都说'],
      );
    });

    test('parts that are not all used are no order', () {
      expect(AnswerKeyParser.orderSegments(['我', '去', '也'], '我去'), isNull);
      expect(AnswerKeyParser.orderSegments(['我', '去'], '我也去'), isNull);
    });
  });

  group('Picture sentences', () {
    late final book = readBook(pagesOf(pictureName, [picturePage]));
    late final sheet = book.sheets.single;

    test('the word to use; a teacher marks it, so no answer is missing', () {
      expect(sheet.code, 'EB4-W01-A');
      expect([for (final q in sheet.questions) q.item.question.keyword],
          ['帽子', '一共', '跑步']);
      expect(sheet.teacherMarked, isTrue);
      expect(sheet.answered, 3);
      expect(sheet.issues, isEmpty);
    });

    test('the picture stands between the number and the word', () {
      final spots = [for (final q in sheet.questions) q.pictureSpot!];
      for (final (i, spot) in spots.indexed) {
        final line = 149 + 89.0 * i;
        expect(spot.page, 1);
        expect(spot.left, inInclusiveRange(42, 60));
        expect(spot.right, inInclusiveRange(175, 183));
        expect(spot.top, lessThan(line - 60));
        expect(spot.bottom, closeTo(line + 6, 2));
        // Below the line of the question before.
        if (i > 0) expect(spot.top, greaterThan(line - 89));
      }
    });

    test('a picture that was not found is listed on its worksheet', () {
      final found = Uint8List.fromList([1, 2, 3]);
      final done = book.withPictures({
        ('EB4-W01-A', 0): found,
        ('EB4-W01-A', 2): found,
      });
      final questions = done.sheets.single.questions;
      expect([for (final q in questions) q.picture], [found, null, found]);
      expect(issuesOf(done.sheets.single), {BookIssueKind.missingPicture: [2]});
      expect(done.code, book.code);
    });

    test('questions without a picture spot never miss a picture', () {
      final done = readBook(pagesOf(wordBoxName, [wordBoxPage]))
          .withPictures(const {});
      expect(done.sheets.single.issues, isEmpty);
    });
  });

  group('A key that does not fit', () {
    BookSheet matchingWith(List<Map<double, String>> key) => readBook(
          pagesOf(matchingName, [
            matchingPage,
            keyPage('LATIHAN PASANGKAN KALIMAT (A)', key),
          ]),
        ).sheets.single;

    test('a number the key does not have', () {
      final sheet = matchingWith([
        {37: '1. D'},
        {37: '3. C'},
      ]);
      expect(rightChoices(sheet), ['就在桌子上面，你没看见吗？', null, '他明天坐飞机回来。']);
      expect(issuesOf(sheet), {BookIssueKind.missingAnswer: [2]});
    });

    test('a letter past the last choice', () {
      final sheet = matchingWith([
        {37: '1. D'},
        {37: '2. F'},
        {37: '3. C'},
      ]);
      expect(rightChoices(sheet)[1], isNull);
      expect(sheet.questions[1].needsAnswer, isTrue);
      expect(issuesOf(sheet), {BookIssueKind.answerNotMatched: [2]});
    });

    test('answers for questions that are not on the page', () {
      final sheet = matchingWith([
        {37: '1. D', 245: '4. A'},
        {37: '2. B', 245: '5. A'},
        {37: '3. C'},
      ]);
      expect(sheet.answered, 3);
      expect(issuesOf(sheet), {BookIssueKind.extraAnswers: [4, 5]});
    });

    test('the answers PDF of another book is not used', () {
      final answers = pagesOf('Exercise Book 2 - 7', [
        keyPage('LATIHAN PASANGKAN KALIMAT (A)', [
          {37: '1. A'},
          {37: '2. A'},
          {37: '3. A'},
        ]),
      ]);
      final book =
          readBook(pagesOf(matchingName, [matchingPage]), answers: answers);
      expect(book.keyFromOtherBook, isTrue);
      expect(book.sheets.single.keyCount, isNull);
      expect(book.sheets.single.answered, 0);
    });

    test('a book with its own key and the same key as a PDF', () {
      final key = keyPage('LATIHAN PASANGKAN KALIMAT (A)', [
        {37: '1. D'},
        {37: '2. B'},
        {37: '3. C'},
      ]);
      final sheet = readBook(
        pagesOf(matchingName, [matchingPage, key]),
        answers: pagesOf(matchingName, [key]),
      ).sheets.single;
      expect(sheet.answered, 3);
      expect(sheet.keyCount, 3);
      expect(sheet.issues, isEmpty);
    });

    test('a key that goes on, from 1 again, on a second page', () {
      final sheet = readBook(pagesOf(wordBoxName, [
        wordBoxPage,
        keyPage('LATIHAN ISI KATA (A)', [
          {43: '1. B'},
          {43: '2. D'},
          {43: '3. C'},
        ]),
        keyPage('LATIHAN ISI KATA (A)', [
          {43: '1. B'},
          {43: '2. D'},
          {43: '3. A'},
        ]),
      ])).sheets.single;
      expect(rightChoices(sheet), ['跑步', '便宜', '一共', '生病', '旁边', '游泳']);
    });

    test('without any key nothing is silently A', () {
      final books = [
        readBook(pagesOf(wordBoxName, [wordBoxPage])),
        readBook(pagesOf(matchingName, [matchingPage])),
        readBook(pagesOf(readingName, [readingPage])),
        readBook(pagesOf(
            storiesName, [(page) => shortStory(page, '小王', '小王')])),
        readBook(pagesOf(vocabularyName, [vocabularyPage])),
        readBook(pagesOf(wordOrderName, [
          wordOrderPage([
            ['很好吃', '妈妈', '做的饺子'],
          ]),
        ])),
      ];
      for (final book in books) {
        for (final s in book.sheets) {
          for (final q in s.questions) {
            final reason = '${s.code} ${q.printedNumber}';
            expect(q.item.keyMissing, isTrue, reason: reason);
            expect(q.needsAnswer, isTrue, reason: reason);
          }
          // No key page at all is not an issue of each question.
          expect(s.keyCount, isNull);
          expect(s.issues, isEmpty);
        }
      }
    });
  });

  group('What is not text of the exercise', () {
    test('a sign of the font itself (a ribbon, a bullet) is dropped', () {
      final sheet = readBook(pagesOf(matchingName, [
        (page) {
          matchingPage(page);
          page.row(205, {20: '\uf0d8'});
          page.row(240, {180: '\uf0d8'});
        },
      ])).sheets.single;
      expect(numbersOf(sheet), [1, 2, 3]);
      expect(textsOf(sheet), ['我的书在哪儿？', '我们出去玩儿吧。', '你爸爸什么时候到家？']);
    });

    test('the date and the page number at the foot are dropped', () {
      final book = readBook(pagesOf(matchingName, [
        (page) {
          matchingPage(page);
          page.row(819, {36: '23 Desember 2026', 550: '5'}, size: 9);
        },
      ]));
      expect(textsOf(book.sheets.single).last, '你爸爸什么时候到家？');
      expect(book.unreadPages, isEmpty);
    });

    test('a page with only a picture on it is listed as not read', () {
      final book = readBook(pagesOf(matchingName, [matchingPage, (_) {}]));
      expect(book.unreadPages, [2]);
    });
  });

  group('Cutting the pictures out', () {
    final red = img.ColorRgb8(190, 40, 40);
    final black = img.ColorRgb8(20, 20, 20);
    final pale = img.ColorRgb8(232, 214, 190);

    img.Image paper() => img.fill(img.Image(width: 500, height: 400),
        color: img.ColorRgb8(255, 255, 255));

    void block(img.Image on, int x, int y, int width, int height,
            img.Color color) =>
        img.fillRect(on,
            x1: x, y1: y, x2: x + width - 1, y2: y + height - 1, color: color);

    test('the white border goes', () {
      final drawn = paper();
      block(drawn, 100, 80, 200, 160, red);
      final cut = BookPictures.trim(drawn)!;
      expect((cut.width, cut.height), (200, 160));
      expect(cut.getPixel(0, 0).r, red.r);
      expect(cut.getPixel(199, 159).r, red.r);
    });

    test('an empty spot has no picture', () {
      expect(BookPictures.trim(paper()), isNull);
      expect(BookPictures.trim(img.Image(width: 3, height: 3)), isNull);
    });

    test('a small mark in the corner is not the picture', () {
      final drawn = paper();
      block(drawn, 4, 4, 24, 40, black);
      expect(BookPictures.trim(drawn), isNull);
      block(drawn, 200, 120, 180, 140, red);
      final cut = BookPictures.trim(drawn)!;
      expect((cut.width, cut.height), (180, 140));
    });

    test('the pale mark of the page beside the picture stays out', () {
      final drawn = paper();
      block(drawn, 200, 0, 300, 400, pale);
      block(drawn, 100, 80, 200, 160, red);
      final cut = BookPictures.trim(drawn, paper: [pale])!;
      expect((cut.width, cut.height), (200, 160));
      // Without its colour the mark counts as part of the picture.
      expect(BookPictures.trim(drawn)!.width, 400);
    });

    test('pixels where the pale mark fades into the paper are paper too', () {
      final drawn = paper();
      block(drawn, 200, 0, 300, 400, pale);
      block(drawn, 192, 0, 8, 400, img.ColorRgb8(243, 234, 222));
      block(drawn, 40, 80, 120, 160, red);
      final cut = BookPictures.trim(drawn, paper: [pale])!;
      expect((cut.width, cut.height), (120, 160));
    });

    test('the flat colours of a page: pale, big, each once', () {
      final page = paper();
      block(page, 0, 0, 100, 200, pale);
      // Nearly the same colour, a dark one, and a pale speck.
      block(page, 100, 0, 50, 200, img.ColorRgb8(230, 212, 188));
      block(page, 200, 0, 100, 200, black);
      block(page, 400, 0, 10, 10, img.ColorRgb8(180, 220, 240));
      final colours = BookPictures.flatColours(page);
      expect([for (final c in colours) (c.r, c.g, c.b)],
          [(255, 255, 255), (232, 214, 190)]);
    });
  });
}
