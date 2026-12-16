import 'package:lpinyin/lpinyin.dart';

/// Owner 2026-12-16: the NAMA PINYIN column of the Term sheet, made from the
/// Chinese name as on the paper sheet ("蔡国征" → "Cai Guo Zheng"): one
/// capitalised syllable per character, no tone marks. Uses lpinyin (BSD-2,
/// a dictionary in Dart; nothing is sent anywhere).
///
/// A few characters read differently as a family name; the first character
/// uses the surname reading below. Other characters with two readings may
/// still come out wrong now and then (the owner accepted that).
abstract final class NamePinyin {
  static const _surnames = <String, String>{
    '曾': 'zeng',
    '单': 'shan',
    '解': 'xie',
    '仇': 'qiu',
    '朴': 'piao',
    '区': 'ou',
    '查': 'zha',
    '乐': 'yue',
    '缪': 'miao',
    '盖': 'ge',
    '覃': 'qin',
    '尉': 'yu',
    '翟': 'zhai',
    '秘': 'bi',
    '召': 'shao',
    '万': 'wan',
    '沈': 'shen',
    '华': 'hua',
    '任': 'ren',
    '黑': 'he',
    '员': 'yun',
    '繁': 'po',
    '纪': 'ji',
    '那': 'na',
    '燕': 'yan',
    '阚': 'kan',
    '洗': 'xian',
    '冼': 'xian',
    '藏': 'zang',
    '石': 'shi',
    '长': 'chang',
    '重': 'chong',
  };

  static final _cache = <String, String>{};

  /// "" when there is no Chinese name.
  static String of(String? chinese) {
    final name = (chinese ?? '').trim();
    if (name.isEmpty) return '';
    return _cache.putIfAbsent(name, () => _convert(name));
  }

  static String _convert(String name) {
    final out = <String>[];
    final other = StringBuffer();
    void flush() {
      final t = other.toString().trim();
      if (t.isNotEmpty) out.add(t);
      other.clear();
    }

    var first = true;
    for (final c in name.runes.map(String.fromCharCode)) {
      if (!ChineseHelper.isChinese(c)) {
        // Latin letters or marks typed in the Chinese name stay as they are.
        other.write(c);
        continue;
      }
      flush();
      final syllable = first && _surnames.containsKey(c)
          ? _surnames[c]!
          : PinyinHelper.getPinyinE(c,
              defPinyin: c, format: PinyinFormat.WITHOUT_TONE);
      first = false;
      // lpinyin writes ü as v (lv); the paper sheet writes ü.
      out.add(_cap(syllable.trim().replaceAll('v', 'ü')));
    }
    flush();
    return out.join(' ');
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
