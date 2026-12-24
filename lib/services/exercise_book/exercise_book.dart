import 'dart:typed_data';

import '../../models/exercise_type.dart';
import '../../models/question_bank_item.dart';

/// The kinds of worksheet in the centre's Exercise Books (owner 2026-12-24).
enum BookForm {
  /// Isi kata, Tulis kata dari kotak: a box of words, one blank a sentence.
  wordBox,

  /// Pasangkan kalimat: lettered replies, numbered sentences.
  matching,

  /// Pemahaman bacaan: a text, a question and three choices.
  reading,

  /// Bacaan pendek: one story a page with a/b/c questions.
  stories,

  /// Tes kosakata: Indonesian = pinyin = hanzi.
  vocabulary,

  /// Menyusun kalimat: words to put in order.
  wordOrder,

  /// Buat kalimat sesuai gambar: a picture and a word to use.
  pictureSentence,
}

/// What the reader is not sure about. It never guesses an answer: a question
/// it could not answer from the key is listed here and saved without one.
enum BookIssueKind {
  /// No printed answer for these questions.
  missingAnswer,

  /// The printed answer does not fit the question (a letter past the last
  /// choice, a sentence that uses other words).
  answerNotMatched,

  /// Printed numbers that were not found on the page.
  missingQuestion,

  /// Fewer choices than the other questions of the worksheet.
  missingChoices,

  /// No picture found beside the word.
  missingPicture,

  /// Printed, but a task the app has no question for (extra tasks under a
  /// story); not saved.
  leftOut,

  /// The page also has a small task of another kind (write the pinyin, make a
  /// sentence); not saved, and without numbers of its own.
  extraTask,

  /// The key has answers for questions that are not on the worksheet.
  extraAnswers,
}

class BookIssue {
  const BookIssue(this.kind, this.numbers);

  final BookIssueKind kind;

  /// Question numbers in the worksheet (1 = first), or printed numbers for
  /// [BookIssueKind.missingQuestion], [BookIssueKind.leftOut] and
  /// [BookIssueKind.extraAnswers].
  final List<int> numbers;

  @override
  String toString() => '${kind.name}$numbers';
}

/// Where a question's picture stands on its page, in PDF points.
class BookPictureSpot {
  const BookPictureSpot(this.page, this.left, this.top, this.right, this.bottom);

  /// 1-based page of the file.
  final int page;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

/// One question of a worksheet, ready for the bank.
class BookQuestion {
  const BookQuestion({
    required this.item,
    required this.printedNumber,
    required this.page,
    this.story = '',
    this.text = '',
    this.pictureSpot,
    this.picture,
  });

  /// The question as it will be saved (id empty, owner set when saving).
  /// A choice question without a known answer has `keyMissing: true`.
  final QuestionBankItem item;

  /// The number printed on the page (parts of a worksheet start again at 1).
  final int printedNumber;
  final int page;

  /// The reading text above the question, or empty; the item's prompt is
  /// `story\n\ntext`.
  final String story;

  /// The question without its story.
  final String text;

  final BookPictureSpot? pictureSpot;

  /// The picture cut from the page (JPEG), uploaded when saving.
  final Uint8List? picture;

  ExerciseType get type => item.type;
  bool get needsAnswer => item.needsAnswer;

  BookQuestion copyWith({QuestionBankItem? item, Uint8List? picture}) =>
      BookQuestion(
        item: item ?? this.item,
        printedNumber: printedNumber,
        page: page,
        story: story,
        text: text,
        pictureSpot: pictureSpot,
        picture: picture ?? this.picture,
      );

  /// The right choice set by hand (choice, matching, word box).
  BookQuestion withChoice(int index) => copyWith(
        item: item.copyWith(
          question: item.question.copyWith(correctIndex: index),
          keyMissing: false,
        ),
      );

  /// The accepted typed answers set by hand (hanzi, pinyin).
  BookQuestion withAccepted(List<String> answers) => copyWith(
        item: item.copyWith(
          question: item.question.copyWith(options: answers),
          keyMissing: false,
        ),
      );

  /// The right word order set by hand.
  BookQuestion withOrder(List<String> segments, List<String> altOrders) =>
      copyWith(
        item: item.copyWith(
          question: item.question
              .copyWith(segments: segments, altOrders: altOrders),
          keyMissing: false,
        ),
      );
}

/// One worksheet of the book: a package (Paket A), a story, or the whole
/// file when it has one exercise.
class BookSheet {
  const BookSheet({
    required this.code,
    required this.title,
    required this.form,
    required this.questions,
    this.keyCount,
    this.issues = const [],
  });

  /// The worksheet code in the bank, e.g. `EB2-4-A`. Reading the same book
  /// again gives the same codes.
  final String code;

  /// e.g. `Exercise Book 2-4 · Latihan Isi Kata (A)`.
  final String title;
  final BookForm form;
  final List<BookQuestion> questions;

  /// Answers printed for this worksheet, null when the file has no key page
  /// for it.
  final int? keyCount;
  final List<BookIssue> issues;

  int get answered => questions.where((q) => !q.needsAnswer).length;

  /// A teacher marks these; no key is needed.
  bool get teacherMarked => questions.every((q) => q.type.isTeacherMarked);

  BookSheet copyWith({List<BookQuestion>? questions, List<BookIssue>? issues}) =>
      BookSheet(
        code: code,
        title: title,
        form: form,
        questions: questions ?? this.questions,
        keyCount: keyCount,
        issues: issues ?? this.issues,
      );
}

/// One Exercise Book file as the reader understood it.
class ExerciseBook {
  const ExerciseBook({
    required this.code,
    required this.title,
    required this.level,
    required this.form,
    required this.sheets,
    this.unreadPages = const [],
    this.keyFromOtherBook = false,
  });

  /// `EB2-4`, `EB3-R03`.
  final String code;

  /// `Exercise Book 2-4 · Latihan Isi Kata`.
  final String title;

  /// `HSK 2`: the book's number.
  final String level;
  final BookForm form;
  final List<BookSheet> sheets;

  /// Pages with text the reader did not understand.
  final List<int> unreadPages;

  /// The answer PDF chosen with the book belongs to another book; its
  /// answers were not used.
  final bool keyFromOtherBook;

  int get questionCount => sheets.fold(0, (n, s) => n + s.questions.length);

  /// The book with each picture cut out put on its question: [pictures] by
  /// worksheet code and question position (0-based). A question whose
  /// picture was not found is listed on its worksheet.
  ExerciseBook withPictures(Map<(String, int), Uint8List> pictures) =>
      ExerciseBook(
        code: code,
        title: title,
        level: level,
        form: form,
        unreadPages: unreadPages,
        keyFromOtherBook: keyFromOtherBook,
        sheets: [
          for (final s in sheets)
            s.copyWith(
              questions: [
                for (final (i, q) in s.questions.indexed)
                  q.copyWith(picture: pictures[(s.code, i)]),
              ],
              issues: [
                ...s.issues,
                if ([
                  for (final (i, q) in s.questions.indexed)
                    if (q.pictureSpot != null &&
                        pictures[(s.code, i)] == null)
                      i + 1,
                ] case final none when none.isNotEmpty)
                  BookIssue(BookIssueKind.missingPicture, none),
              ],
            ),
        ],
      );
}
