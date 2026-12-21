import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../core/parser/ocr_types.dart';
import 'ocr_outcome.dart';

const bool ocrAvailable = true;

List<Pt> _corners(List<math.Point<int>> cps, Rect box) {
  if (cps.length >= 4) {
    return cps.take(4).map((p) => Pt(p.x.toDouble(), p.y.toDouble())).toList();
  }
  return [
    Pt(box.left, box.top),
    Pt(box.right, box.top),
    Pt(box.right, box.bottom),
    Pt(box.left, box.bottom),
  ];
}

Future<OcrOutcome> runOcr(Uint8List jpeg, int width, int height) async {
  final dir = await Directory.systemTemp.createTemp('reparte');
  final file = File('${dir.path}/ticket.jpg');
  await file.writeAsBytes(jpeg, flush: true);
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final res = await recognizer.processImage(InputImage.fromFilePath(file.path));
    final lines = <OcrLineIn>[];
    for (final block in res.blocks) {
      for (final line in block.lines) {
        final words = [
          for (final e in line.elements)
            OcrWord(e.text, _corners(e.cornerPoints, e.boundingBox)),
        ];
        if (words.isEmpty) continue;
        lines.add(OcrLineIn(words, _corners(line.cornerPoints, line.boundingBox)));
      }
    }
    return OcrOutcome(OcrResult(width.toDouble(), height.toDouble(), lines));
  } finally {
    await recognizer.close();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  }
}
