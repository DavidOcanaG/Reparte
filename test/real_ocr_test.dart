// OCR real (Tesseract sobre las fotos de los tickets, con el mismo preprocesado que la web).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reparte/core/parser/ocr_types.dart';
import 'package:reparte/core/parser/ticket_parser.dart';

OcrResult load(String name) {
  final j = jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Map;
  List<Pt> box(Map b) {
    final x0 = (b['x0'] as num).toDouble(), y0 = (b['y0'] as num).toDouble();
    final x1 = (b['x1'] as num).toDouble(), y1 = (b['y1'] as num).toDouble();
    return [Pt(x0, y0), Pt(x1, y0), Pt(x1, y1), Pt(x0, y1)];
  }

  return OcrResult(
    (j['width'] as num).toDouble(),
    (j['height'] as num).toDouble(),
    [
      for (final l in j['lines'] as List)
        OcrLineIn(
          [for (final w in (l as Map)['words'] as List) OcrWord((w as Map)['text'] as String, box(w['bbox'] as Map))],
          box(l['bbox'] as Map),
        ),
    ],
  );
}

void main() {
  // Total esperado de cada ticket.
  const expected = {
    'lorri': 8085,
    'bar_albaran': 2935,
    'barzac': 23800,
    'del_estal_1': 9310,
    'del_estal_2': 8040,
  };

  for (final e in {...expected, for (final x in expected.entries) 'web_${x.key}': x.value}.entries) {
    test('OCR real: ${e.key}', () {
      final t = parseTicket(load(e.key));
      // ignore: avoid_print
      print('${e.key}: total=${t.totalCents} suma=${t.sumCents} cuadra=${t.sumMatches}\n  ${t.items.join('\n  ')}');
      // El total nunca debe colarse como artículo.
      expect(t.items.any((i) => i.amountCents == e.value), false, reason: 'el total aparece como plato');
      expect(t.items.every((i) => i.qty <= 20), true, reason: 'cantidades absurdas');
    });
  }

  test('OCR real: los tickets limpios cuadran', () {
    for (final n in ['del_estal_1', 'del_estal_2', 'barzac', 'lorri']) {
      final t = parseTicket(load(n));
      expect(t.totalCents, expected[n], reason: n);
      expect(t.sumMatches, true, reason: '$n: ${t.items}');
    }
  });
}
