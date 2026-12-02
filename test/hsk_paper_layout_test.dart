import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chinese_tracker/services/hsk_paper/hsk_paper_import.dart';
import 'package:chinese_tracker/services/hsk_paper/hsk_paper_reader.dart';
import 'package:chinese_tracker/services/hsk_paper/paper_image_ops.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

// The whole draft (texts and picture boxes) of papers read by
// tool/paper_measure/run.mjs with PAPER_PNGS=1 (owner report 2026-12-02).
// Skipped unless PAPER_FULL lists the files (comma-separated); with
// PAPER_OUT set, one report per paper is written next to it
// (`<out>/<code>.txt`). Papers and their texts are never committed.
//   PAPER_FULL=a.full.json,b.full.json PAPER_OUT=out flutter test test/hsk_paper_layout_test.dart
void main() {
  final list = Platform.environment['PAPER_FULL'];
  final outDir = Platform.environment['PAPER_OUT'];

  test('draft of whole papers', () {
    for (final path in list!.split(',')) {
      final data = jsonDecode(File(path.trim()).readAsStringSync()) as Map;
      final pages = <PaperPage>[];
      for (final p in data['pages'] as List) {
        final m = p as Map;
        final url = m['png'] as String?;
        var width = 0, height = 0;
        var boxes = const <PixelBox>[];
        if (url != null) {
          final bytes = base64Decode(url.substring(url.indexOf(',') + 1));
          final image = img.decodePng(Uint8List.fromList(bytes))!;
          width = image.width;
          height = image.height;
          final gray = Uint8List(width * height);
          for (var y = 0; y < height; y++) {
            for (var x = 0; x < width; x++) {
              gray[y * width + x] = image.getPixel(x, y).r.toInt();
            }
          }
          boxes = PaperImageOps.findPictureBoxes(gray, width, height);
        }
        pages.add(PaperPage(
          number: m['page'] as int,
          width: width,
          height: height,
          text: m['text'] as String,
          png: Uint8List(0),
          pictureBoxes: boxes,
        ));
      }
      final draft = HskPaperImport.draftFrom(pages,
          fileName: path.split(RegExp(r'[\\/]')).last);
      final line = '${draft.code} L${draft.level} · ${draft.slots.length} slots '
          '(${draft.countFor('listening')}/${draft.countFor('reading')}/'
          '${draft.countFor('writing')}) · missing ${draft.missingNumbers} · '
          '${draft.flagged.length} flagged';
      // ignore: avoid_print
      print(line);
      if (outDir != null) {
        Directory(outDir).createSync(recursive: true);
        String pic(PixelBox b) => '${b.x0},${b.y0},${b.width}x${b.height}';
        File('$outDir/${draft.code.isEmpty ? 'paper' : draft.code}.txt')
            .writeAsStringSync([
          line,
          for (final p in pages)
            'page ${p.number}: ${p.pictureBoxes.length} boxes ${p.pictureBoxes.map(pic).join(' ')}',
          for (final s in draft.slots)
            [
              '${s.flagged ? 'F' : ' '} ${s.number} ${s.form} p${s.page} '
                  '[${s.section}] pics:${s.pictures.length}'
                  '${s.pictures.isEmpty ? '' : ' (${s.pictures.map(pic).join(' ')})'}',
              '    prompt: ${s.prompt.replaceAll('\n', ' / ')}',
              if (s.options.isNotEmpty)
                '    options: ${s.options.map((o) => o.replaceAll('\n', ' / ')).join(' | ')}',
              if (s.segments.isNotEmpty) '    segments: ${s.segments.join(' · ')}',
              if (s.keyword.isNotEmpty) '    keyword: ${s.keyword}',
            ].join('\n'),
        ].join('\n'));
      }
    }
  }, skip: list == null ? 'set PAPER_FULL to *.full.json files' : false);
}
