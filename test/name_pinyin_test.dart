import 'package:chinese_tracker/core/utils/name_pinyin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('owner 2026-12-16: names read as on the paper sheet', () {
    // Invented names, in the form the paper sheet uses.
    expect(NamePinyin.of('蔡明华'), 'Cai Ming Hua');
    expect(NamePinyin.of('陈美玲'), 'Chen Mei Ling');
    expect(NamePinyin.of('邝志强'), 'Kuang Zhi Qiang');
    expect(NamePinyin.of('曾文杰'), 'Zeng Wen Jie');
    expect(NamePinyin.of('谢小雨'), 'Xie Xiao Yu');
    expect(NamePinyin.of('余家宝'), 'Yu Jia Bao');
    expect(NamePinyin.of('翁大海'), 'Weng Da Hai');
    expect(NamePinyin.of('黎小春'), 'Li Xiao Chun');
    expect(NamePinyin.of('叶青青'), 'Ye Qing Qing');
    expect(NamePinyin.of('尤佳'), 'You Jia');
    expect(NamePinyin.of('王大明'), 'Wang Da Ming');
    expect(NamePinyin.of('林春生(LP)'), 'Lin Chun Sheng (LP)');
  });

  test('family-name readings, ü, empty', () {
    expect(NamePinyin.of('单良'), 'Shan Liang');
    expect(NamePinyin.of('吕乐'), 'Lü Le');
    expect(NamePinyin.of(''), '');
    expect(NamePinyin.of(null), '');
  });
}
