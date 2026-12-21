/// Tipos neutros de OCR (independientes de ML Kit) para poder testear el parser.
library;

import 'dart:math' as math;

class Pt {
  final double x;
  final double y;
  const Pt(this.x, this.y);

  Pt rotate(double rad, Pt c) {
    final dx = x - c.x, dy = y - c.y;
    final cs = math.cos(rad), sn = math.sin(rad);
    return Pt(c.x + dx * cs - dy * sn, c.y + dx * sn + dy * cs);
  }

  @override
  String toString() => '(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// Una palabra reconocida con sus 4 esquinas (TL, TR, BR, BL) en píxeles de la imagen.
class OcrWord {
  final String text;
  final List<Pt> corners;
  const OcrWord(this.text, this.corners);

  factory OcrWord.rect(String text, double l, double t, double r, double b) =>
      OcrWord(text, [Pt(l, t), Pt(r, t), Pt(r, b), Pt(l, b)]);

  Pt get center {
    var sx = 0.0, sy = 0.0;
    for (final p in corners) {
      sx += p.x;
      sy += p.y;
    }
    return Pt(sx / corners.length, sy / corners.length);
  }

  double get height {
    final a = corners[0], d = corners[3];
    return math.sqrt(math.pow(d.x - a.x, 2) + math.pow(d.y - a.y, 2));
  }
}

/// Una línea de OCR (tal como la agrupa el motor). Solo se usa para estimar la inclinación.
class OcrLineIn {
  final List<OcrWord> words;
  final List<Pt> corners; // TL, TR, BR, BL
  const OcrLineIn(this.words, this.corners);
}

class OcrResult {
  final double width;
  final double height;
  final List<OcrLineIn> lines;
  const OcrResult(this.width, this.height, this.lines);

  Iterable<OcrWord> get words => lines.expand((l) => l.words);
}
