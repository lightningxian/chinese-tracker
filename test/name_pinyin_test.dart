import 'package:chinese_tracker/core/utils/name_pinyin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('owner 2026-12-16: names read as on the paper sheet', () {
    // From the paper DAFTAR TERM MURID.
    expect(NamePinyin.of('蔡国征'), 'Cai Guo Zheng');
    expect(NamePinyin.of('陈伶俐'), 'Chen Ling Li');
    expect(NamePinyin.of('邝永盛'), 'Kuang Yong Sheng');
    expect(NamePinyin.of('曾伟盛'), 'Zeng Wei Sheng');
    expect(NamePinyin.of('谢期娥'), 'Xie Qi E');
    expect(NamePinyin.of('余馥珊'), 'Yu Fu Shan');
    expect(NamePinyin.of('翁一帆'), 'Weng Yi Fan');
    expect(NamePinyin.of('黎珍秀'), 'Li Zhen Xiu');
    expect(NamePinyin.of('叶志成'), 'Ye Zhi Cheng');
    expect(NamePinyin.of('尤荻'), 'You Di');
    expect(NamePinyin.of('王绍辉'), 'Wang Shao Hui');
    expect(NamePinyin.of('林汉雄(LP)'), 'Lin Han Xiong (LP)');
  });

  test('family-name readings, ü, empty', () {
    expect(NamePinyin.of('单良'), 'Shan Liang');
    expect(NamePinyin.of('吕乐'), 'Lü Le');
    expect(NamePinyin.of(''), '');
    expect(NamePinyin.of(null), '');
  });
}
