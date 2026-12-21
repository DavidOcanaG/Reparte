import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import '../core/parser/ocr_types.dart';
import 'image_prep.dart';
import 'ocr_outcome.dart';

@JS('reparteOcr')
external JSPromise<JSString> _reparteOcr(JSString dataUrl);

const bool ocrAvailable = true;

List<Pt> _box(Map b) {
  final x0 = (b['x0'] as num).toDouble(), y0 = (b['y0'] as num).toDouble();
  final x1 = (b['x1'] as num).toDouble(), y1 = (b['y1'] as num).toDouble();
  return [Pt(x0, y0), Pt(x1, y0), Pt(x1, y1), Pt(x0, y1)];
}

Future<OcrOutcome> runOcr(Uint8List jpeg, int width, int height) async {
  final url = 'data:image/jpeg;base64,${base64Encode(jpeg)}';
  final res = jsonDecode((await _reparteOcr(url.toJS).toDart).toDart) as Map;
  final lines = <OcrLineIn>[];
  for (final l in res['lines'] as List) {
    final m = l as Map;
    final words = <OcrWord>[
      for (final w in (m['words'] as List? ?? const []))
        if (((w as Map)['text'] as String).trim().isNotEmpty)
          OcrWord(w['text'] as String, _box(w['bbox'] as Map)),
    ];
    if (words.isEmpty) continue;
    var corners = _box(m['bbox'] as Map);
    final bl = m['baseline'];
    if (bl is Map && bl['x0'] != null) {
      final bx0 = (bl['x0'] as num).toDouble(), by0 = (bl['y0'] as num).toDouble();
      final bx1 = (bl['x1'] as num).toDouble(), by1 = (bl['y1'] as num).toDouble();
      corners = [Pt(bx0, by0), Pt(bx1, by1), Pt(bx1, by1 + 1), Pt(bx0, by0 + 1)];
    }
    lines.add(OcrLineIn(words, corners));
  }
  // Foto ya recortada y enderezada: es la que se muestra.
  final dataUrl = res['image'] as String;
  final bytes = base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1));
  final w = (res['width'] as num).toInt(), h = (res['height'] as num).toInt();
  return OcrOutcome(
    OcrResult(w.toDouble(), h.toDouble(), lines),
    PreparedImage(bytes, w, h),
  );
}
