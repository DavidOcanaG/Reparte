/// Parser de tickets: a partir de las palabras del OCR obtiene, por cada fila de
/// artículo, la cantidad, el importe y la zona de la foto; y el TOTAL del ticket.
///
/// No interpreta nombres: el usuario ve la foto y toca lo que ha tomado.
library;

import 'dart:math' as math;

import 'ocr_types.dart';

class ParsedItem {
  int qty;
  int amountCents;
  String text;

  /// Polígono (TL, TR, BR, BL) en coordenadas normalizadas 0..1 de la imagen.
  List<Pt> poly;

  /// Importe alternativo (cantidad × precio unitario) por si el OCR leyó mal el importe.
  int? altAmountCents;

  ParsedItem({
    required this.qty,
    required this.amountCents,
    required this.text,
    required this.poly,
  });

  @override
  String toString() => '$qty x "$text" = $amountCents';
}

class ParsedTicket {
  final List<ParsedItem> items;
  final int? totalCents;
  final double angleDeg;

  const ParsedTicket(this.items, this.totalCents, this.angleDeg);

  int get sumCents => items.fold(0, (a, b) => a + b.amountCents);
  bool get sumMatches => totalCents != null && totalCents == sumCents;
}

/// Posiciones X (en píxeles de la imagen original) de las columnas que el
/// usuario ha indicado a mano, cuando el reconocimiento automático falla.
class ColumnHint {
  final Pt qty;
  final Pt amount;
  const ColumnHint({required this.qty, required this.amount});
}

// ---------------------------------------------------------------- tokens

final _priceRe = RegExp(r'^-?\d{1,4}(?:[.,]\d{3})*[.,]\d{2}$');
final _intRe = RegExp(r'^\d{1,3}$');
final _letterRe = RegExp(r'[A-Za-zÀ-ÿ]');
final _sepRe = RegExp(r'^[-=_.·*~—–]{5,}$');

String _stripCurrency(String s) => s
    .replaceAll('€', '')
    .replaceAll(RegExp(r'EUR$', caseSensitive: false), '')
    .trim()
    .replaceAll(RegExp(r'''^[.,'"`*]+|[.,:;'"`*]+$'''), '');

const _ocrDigit = {
  'O': '0', 'o': '0', 'D': '0', 'l': '1', 'I': '1', '|': '1', ']': '1', 'i': '1',
  'S': '5', 's': '5', r'$': '5', 'B': '8', 'Z': '2',
};

/// Corrige confusiones típicas del OCR en números ("1,5O" → "1,50", "3/00" → "3,00").
String _fixNumeric(String s) {
  final t = s;
  if (_priceRe.hasMatch(t)) return t;
  final digits = RegExp(r'\d').allMatches(t).length;
  if (digits < 2) return t;
  final mapped = t.split('').map((c) => _ocrDigit[c] ?? c).join();
  return _priceRe.hasMatch(mapped) ? mapped : t;
}

/// Devuelve céntimos si el texto es un precio ("7,50", "€21.00", "1.234,50 €").
int? parsePriceCents(String raw) {
  final s = _fixNumeric(_stripCurrency(raw));
  if (!_priceRe.hasMatch(s)) return null;
  final neg = s.startsWith('-');
  final digits = s.replaceAll('-', '');
  final decSep = digits.length - 3; // último separador = decimales
  final intPart = digits.substring(0, decSep).replaceAll(RegExp(r'[.,]'), '');
  final dec = digits.substring(decSep + 1);
  final v = int.parse(intPart) * 100 + int.parse(dec);
  return neg ? -v : v;
}

bool _isCurrencyToken(String s) {
  final t = s.trim().toUpperCase();
  return t == '€' || t == 'EUR';
}

String _norm(String s) {
  const from = 'ÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑÇ';
  const to = 'AAAAEEEEIIIIOOOOUUUUNC';
  final up = s.toUpperCase();
  final b = StringBuffer();
  for (final r in up.runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

int _lev(String a, String b) {
  final d = List.generate(a.length + 1, (i) => List.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= b.length; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      d[i][j] = [
        d[i - 1][j] + 1,
        d[i][j - 1] + 1,
        d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      ].reduce(math.min);
    }
  }
  return d[a.length][b.length];
}

/// "TOTAL", "TOTALE" y lecturas con un error ("TOTA]", "T0TAL", "TOTAI").
bool _isTotalWord(String w) {
  if (w.length < 4 || w.length > 7) return false;
  final x = w.replaceAll('0', 'O').replaceAll('1', 'L');
  return x.startsWith('TOTAL') || _lev(x, 'TOTAL') <= 1 || _lev(x, 'TOTALE') <= 1;
}

Set<String> _wordsOf(String s) => _norm(s)
    .split(RegExp(r'[^A-Z0-9%]+'))
    .where((w) => w.isNotEmpty)
    .toSet();

const _headerKw = {
  'UTS', 'UDS', 'UD', 'UNID', 'UNIDADES', 'CANT', 'CANTIDAD', 'QTY', 'QTA',
  'PRODUCTE', 'PRODUCTO', 'DESCRIPCION', 'DESCRIPCIO', 'ARTICULO', 'ARTICLE',
  'CONCEPTO', 'DESCRIZIONE', 'IMPORT', 'IMPORTE', 'IMPORTO', 'PRECIO', 'PREU',
  'PREZZO', 'PVP',
};

const _stopKw = {
  'TOTAL', 'TOTALE', 'SUBTOTAL', 'BASE', 'BASES', 'IVA', 'IGIC', 'ENTREGADO',
  'CAMBIO', 'EFECTIVO', 'TARJETA', 'PENDIENTE', 'COBRO', 'FOOD', 'BEVERAGE',
  'PERSONA', 'IMPONIBLE', 'CUOTA',
};

// ---------------------------------------------------------------- filas

class _W {
  final OcrWord w;
  final double x, y, minX, maxX, minY, maxY, h;
  _W(this.w, this.x, this.y, this.minX, this.maxX, this.minY, this.maxY, this.h);
}

/// Une números partidos por el OCR: "7," + "50" → "7,50"; "7" + ",50" → "7,50".
List<_W> _mergeSplitNumbers(List<_W> ws) {
  final out = <_W>[];
  for (final w in ws) {
    if (out.isNotEmpty) {
      final a = out.last.w.text.trim(), b = w.w.text.trim();
      final joinable = (RegExp(r'^\d{1,4}[.,]$').hasMatch(a) && RegExp(r'^\d{2}€?$').hasMatch(b)) ||
          (RegExp(r'^\d{1,4}$').hasMatch(a) && RegExp(r'^[.,]\d{2}€?$').hasMatch(b));
      if (joinable && (w.minX - out.last.maxX) < w.h * 1.2) {
        final p = out.removeLast();
        final merged = OcrWord('$a$b', [p.w.corners[0], w.w.corners[1], w.w.corners[2], p.w.corners[3]]);
        out.add(_W(merged, (p.x + w.x) / 2, (p.y + w.y) / 2, p.minX, w.maxX,
            math.min(p.minY, w.minY), math.max(p.maxY, w.maxY), math.max(p.h, w.h)));
        continue;
      }
    }
    out.add(w);
  }
  return out;
}

class _Row {
  final List<_W> words = [];
  double sumY = 0;
  double get meanY => sumY / words.length;
  void add(_W w) {
    words.add(w);
    sumY += w.y;
  }

  late final List<_W> sorted = _mergeSplitNumbers([...words]..sort((a, b) => a.x.compareTo(b.x)));
  late final String text = sorted.map((w) => w.w.text).join(' ');
  late final Set<String> kw = _wordsOf(text);
  double get minY => words.map((w) => w.minY).reduce(math.min);
  double get maxY => words.map((w) => w.maxY).reduce(math.max);

  late final List<(_W, int)> prices = _computePrices();

  List<(_W, int)> _computePrices() {
    final strict = [
      for (final w in sorted)
        if (parsePriceCents(w.w.text) case final c?) (w, c),
    ];
    if (strict.isNotEmpty) {
      // "3/00": la coma leída como barra (solo si la fila ya tiene otros precios).
      final slash = RegExp(r'^(\d{1,4})/(\d{2})$');
      return [
        for (final w in sorted)
          if (parsePriceCents(w.w.text) case final c?)
            (w, c)
          else if (slash.firstMatch(w.w.text.trim()) case final m?)
            (w, int.parse(m[1]!) * 100 + int.parse(m[2]!)),
      ];
    }
    // Importes sin coma al final de la fila ("1 HAM. RULO 1250 1250").
    final bare = RegExp(r'^\d{3,5}$');
    final tail = <_W>[];
    for (final w in sorted.reversed) {
      if (!bare.hasMatch(_stripCurrency(w.w.text)) || tail.length == 2) break;
      tail.insert(0, w);
    }
    if (tail.isEmpty || !sorted.any((w) => _isText(w.w.text) && w.w.text.length >= 3)) return const [];
    final v = [for (final w in tail) int.parse(_stripCurrency(w.w.text))];
    final lead = _leadingIntRaw();
    final ok = (v.length == 2 && (v[0] == v[1] || (lead != null && lead * v[0] == v[1]))) ||
        (v.length == 1 && lead != null && lead >= 1);
    return ok ? [for (var i = 0; i < tail.length; i++) (tail[i], v[i])] : const [];
  }

  bool get hasLetters => sorted.any((w) => _isText(w.w.text));
  bool get isSeparator => _sepRe.hasMatch(text.replaceAll(' ', ''));
  bool get hasStop => kw.any(_stopKw.contains) || kw.any(_isTotalWord);
  bool get isHeader => !hasStop && prices.isEmpty &&
      kw.where(_headerKw.contains).isNotEmpty;

  /// Cantidad al principio de la fila. Ignora 1-2 restos de ruido del OCR delante ("sI 4 Carbonara").
  int? get leadingInt => _leadingIntRaw();

  int? _leadingIntRaw() {
    if (sorted.length < 2) return null;
    for (var i = 0; i < math.min(3, sorted.length - 1); i++) {
      final t = sorted[i].w.text.trim().replaceAll(RegExp(r'''^[¡!¿?\[\]|'"`.,:;(]+'''), '');
      if (_intRe.hasMatch(t)) return int.parse(t);
      if (const {'l', 'I', '|', ']', 'i', '!', '['}.contains(t) && i == 0) return 1; // "1" mal leído
      if (t.length > 2 || parsePriceCents(t) != null) return null;
    }
    return null;
  }

  /// Importe sin separador decimal ("1600" por "16,00"): solo si cuadra con cantidad × precio.
  int? get bareAmount {
    if (sorted.length < 2) return null;
    final t = _stripCurrency(sorted.last.w.text);
    if (!RegExp(r'^\d{3,5}$').hasMatch(t)) return null;
    return int.parse(t);
  }

  /// Palabras útiles de la fila (cantidad, texto con 3+ letras, precios) y las que hay
  /// entre ellas; deja fuera el ruido de los bordes.
  late final List<_W> core = () {
    bool useful(_W w) {
      final t = w.w.text;
      return parsePriceCents(t) != null ||
          _intRe.hasMatch(t.trim()) ||
          t.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ]'), '').length >= 3;
    }

    final i0 = sorted.indexWhere(useful), i1 = sorted.lastIndexWhere(useful);
    return i0 < 0 ? sorted : sorted.sublist(i0, i1 + 1);
  }();

  double get coreTop => _median(core.map((w) => w.minY).toList());
  double get coreBottom => _median(core.map((w) => w.maxY).toList());
  double get coreLeft => core.first.minX;
  double get coreRight => (prices.isNotEmpty ? prices.last.$1 : core.last).maxX;

  /// Texto "de verdad" (3+ letras), para no confundir restos de ruido con nombres.
  bool get hasRealText => sorted.any((w) => _isText(w.w.text) && w.w.text.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ]'), '').length >= 3);
  bool get isPriceOnly => prices.isNotEmpty && !hasRealText;
}

bool _isText(String s) =>
    _letterRe.hasMatch(s) && !_isCurrencyToken(s) && parsePriceCents(s) == null;

double _median(List<double> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}

double estimateAngle(OcrResult r) {
  final angles = <double>[];
  final longOnes = <double>[];
  for (final l in r.lines) {
    if (l.corners.length < 4) continue;
    final a = l.corners[0], b = l.corners[1];
    final len = math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
    if (len < 5) continue;
    final ang = math.atan2(b.y - a.y, b.x - a.x);
    angles.add(ang);
    if (len > r.width * 0.15) longOnes.add(ang);
  }
  final m = _median(longOnes.isNotEmpty ? longOnes : angles);
  const lim = 30 * math.pi / 180;
  return m.clamp(-lim, lim);
}

// ---------------------------------------------------------------- parser

ParsedTicket parseTicket(OcrResult r, {ColumnHint? hint}) {
  final angle = estimateAngle(r);
  final center = Pt(r.width / 2, r.height / 2);

  // 1) Enderezar: rotamos todo -angle para que las filas queden horizontales.
  final ws = <_W>[];
  for (final w in r.words) {
    if (w.text.trim().isEmpty) continue;
    final cs = w.corners.map((p) => p.rotate(-angle, center)).toList();
    final c = w.center.rotate(-angle, center);
    ws.add(_W(
      w,
      c.x,
      c.y,
      cs.map((p) => p.x).reduce(math.min),
      cs.map((p) => p.x).reduce(math.max),
      cs.map((p) => p.y).reduce(math.min),
      cs.map((p) => p.y).reduce(math.max),
      w.height,
    ));
  }
  if (ws.isEmpty) return ParsedTicket(const [], null, 0);

  // 2) Agrupar en filas por Y (ignorando manchas mucho más altas que el texto).
  final medH = _median(ws.map((w) => w.h).toList());
  ws.removeWhere((w) => w.h > medH * 2.2);
  ws.sort((a, b) => a.y.compareTo(b.y));
  final rows = <_Row>[];
  for (final w in ws) {
    if (rows.isNotEmpty && (w.y - rows.last.meanY).abs() <= medH * 0.55) {
      rows.last.add(w);
    } else {
      rows.add(_Row()..add(w));
    }
  }

  bool isItemCandidate(_Row row) =>
      row.prices.isNotEmpty && row.hasLetters && !row.hasStop;

  // 3) Inicio: tras la última cabecera previa al primer artículo.
  final firstItem = rows.indexWhere(isItemCandidate);
  if (firstItem < 0) return ParsedTicket(const [], _findTotal(rows, 0), angle * 180 / math.pi);
  var start = firstItem;
  for (var i = firstItem - 1; i >= 0; i--) {
    if (rows[i].isHeader) {
      start = i + 1;
      break;
    }
  }
  // Saltar separadores justo después de la cabecera.
  while (start < firstItem && (rows[start].isSeparator || !rows[start].hasLetters && rows[start].prices.isEmpty)) {
    start++;
  }

  // 4) Fin: primer separador tras algún artículo, fila con palabra de corte, o TOTAL.
  var end = rows.length;
  var seenItem = false;
  for (var i = start; i < rows.length; i++) {
    final row = rows[i];
    if (row.hasStop) {
      end = i;
      break;
    }
    if (row.isSeparator && seenItem) {
      end = i;
      break;
    }
    if (row.prices.isNotEmpty) seenItem = true;
  }

  final total = _findTotal(rows, end);

  // Posiciones de columnas indicadas por el usuario (en el marco enderezado).
  final hq = hint?.qty.rotate(-angle, center).x;
  final ha = hint?.amount.rotate(-angle, center).x;

  // 5) Artículos.
  final items = <ParsedItem>[];
  final extents = <ParsedItem, List<double>>{}; // minY, maxY (marco enderezado)
  double bandMinX = double.infinity, bandMaxX = -double.infinity;
  ParsedItem? pending; // fila con nombre cuyo precio viene en la fila siguiente
  int? totalFromSum;
  final lefts = <double>[], rights = <double>[];

  for (var i = start; i < end; i++) {
    final row = rows[i];
    if (row.isSeparator) continue;
    final next = i + 1 < end ? rows[i + 1] : null;

    if (row.prices.isEmpty) {
      if (!row.hasLetters) continue;
      if (next != null && next.isPriceOnly && row.leadingInt != null) {
        pending = ParsedItem(
          qty: row.leadingInt!,
          amountCents: 0,
          text: _textOf(row),
          poly: const [],
        );
        items.add(pending);
        extents[pending] = [row.coreTop, row.coreBottom];
      } else if (items.isNotEmpty && row.hasRealText && row.core.length <= 5 &&
          _median(row.core.map((w) => w.h).toList()) > medH * 0.6 &&
          _median(row.core.map((w) => w.h).toList()) < medH * 1.6 &&
          row.coreTop - extents[items.last]![1] < medH * 0.8) {
        // Nombre partido en dos líneas: lo añadimos al artículo anterior.
        items.last.text = '${items.last.text} ${_textOf(row)}'.trim();
        extents[items.last]![1] = math.max(extents[items.last]![1], row.coreBottom);
      }
      _growBand(row, (a, b) {
        bandMinX = math.min(bandMinX, a);
        bandMaxX = math.max(bandMaxX, b);
      });
      continue;
    }

    if (!row.hasRealText) {
      if (pending != null) {
        pending.amountCents = row.prices.last.$2;
        extents[pending]![1] = math.max(extents[pending]![1], row.coreBottom);
        pending = null;
        _growBand(row, (a, b) {
          bandMinX = math.min(bandMinX, a);
          bandMaxX = math.max(bandMaxX, b);
        });
      }
      continue;
    }
    pending = null;

    final (qty, amount) = (hq != null && ha != null)
        ? _qtyAmountFromHint(row, hq, ha)
        : _qtyAmount(row);

    // Una fila cuyo importe es la suma de todo lo anterior es el TOTAL (aunque se lea mal).
    final running = items.fold(0, (a, b) => a + b.amountCents);
    if (items.length >= 2 && row.leadingInt == null && amount == running) {
      totalFromSum = amount;
      break;
    }
    final it = ParsedItem(qty: qty, amountCents: amount, text: _textOf(row), poly: const []);
    if (row.prices.length >= 2) {
      final unit = row.prices[row.prices.length - 2].$2;
      if (unit * qty != amount && unit > 0) it.altAmountCents = unit * qty;
    }
    items.add(it);
    extents[it] = [row.coreTop, row.coreBottom];
    lefts.add(row.coreLeft);
    rights.add(row.coreRight);
  }

  items.removeWhere((it) => it.amountCents == 0);

  // 6) Polígonos: de la columna de cantidades a la de importes (medianas, para que el
  // ruido de una fila no ensanche todas), ajustados a la altura del texto.
  if (lefts.isNotEmpty) {
    final l = [...lefts]..sort(), r = [...rights]..sort();
    bandMinX = l[(l.length * 0.2).floor()];
    bandMaxX = r[(r.length * 0.8).floor().clamp(0, r.length - 1)];
  }
  final pad = medH * 0.18;
  // Huecos entre líneas seguidas: cada una se queda con su mitad, sin pisarse.
  final ys = {for (final it in items) it: [extents[it]![0] - pad, extents[it]![1] + pad]};
  final byTop = [...items]..sort((a, b) => ys[a]![0].compareTo(ys[b]![0]));
  for (var k = 0; k + 1 < byTop.length; k++) {
    final a = ys[byTop[k]]!, b = ys[byTop[k + 1]]!;
    if (a[1] > b[0]) {
      final mid = (extents[byTop[k]]![1] + extents[byTop[k + 1]]![0]) / 2;
      a[1] = mid;
      b[0] = mid;
    }
  }
  for (final it in items) {
    final e = ys[it]!;
    final corners = [
      Pt(bandMinX - pad, e[0]),
      Pt(bandMaxX + pad, e[0]),
      Pt(bandMaxX + pad, e[1]),
      Pt(bandMinX - pad, e[1]),
    ].map((p) => p.rotate(angle, center)).map((p) => Pt(
          (p.x / r.width).clamp(0.0, 1.0),
          (p.y / r.height).clamp(0.0, 1.0),
        ));
    it.poly = corners.toList();
  }

  var finalTotal = total ?? totalFromSum;
  if (finalTotal != null) {
    reconcile(items, finalTotal);
    // Total mal leído ("233.00" por "238.00"): si la suma es esa misma cifra con un
    // dígito de los que el OCR confunde, el bueno es el de la suma.
    final sum = items.fold(0, (a, b) => a + b.amountCents);
    if (sum != finalTotal && _digitVariants(finalTotal).contains(sum)) finalTotal = sum;
  }
  return ParsedTicket(items, finalTotal, angle * 180 / math.pi);
}

void _growBand(_Row row, void Function(double, double) f) =>
    f(row.sorted.first.minX, row.sorted.last.maxX);

String _textOf(_Row row) {
  final parts = <String>[];
  for (var i = 0; i < row.sorted.length; i++) {
    final t = row.sorted[i].w.text;
    if (i == 0 && _intRe.hasMatch(t.trim())) continue;
    if (_isCurrencyToken(t) || parsePriceCents(t) != null) continue;
    parts.add(t);
  }
  return parts.join(' ').trim();
}

(int, int) _qtyAmount(_Row row) {
  final prices = row.prices.map((p) => p.$2).toList();
  var amount = prices.last;
  var others = prices.sublist(0, prices.length - 1);
  final lead = row.leadingInt;
  // "8 COPAS 7,00 5600": el importe perdió la coma.
  final bare = row.bareAmount;
  if (bare != null && parsePriceCents(row.sorted.last.w.text) == null) {
    final unit = prices.last;
    if (bare == unit * (lead ?? 1) || (lead == null && bare % unit == 0 && bare > unit)) {
      amount = bare;
      others = prices;
    }
  }
  int qty;
  if (lead != null && lead > 0) {
    qty = lead;
    // Si hay precio unitario y no cuadra, la cantidad se leyó mal ("7" por "1").
    if (others.isNotEmpty) {
      final unit = others.last;
      if (unit > 0 && unit * qty != amount && amount % unit == 0) qty = amount ~/ unit;
    }
  } else if (others.length >= 2) {
    // [cantidad, precio unitario, importe] (p. ej. "2,00 2,20 4,40")
    qty = others.first % 100 == 0 ? others.first ~/ 100 : 1;
    final expected = qty * others.last;
    // "94,40" por "4,40": un dígito de más delante.
    if (expected != amount && amount > expected && expected > 0 &&
        amount.toString().endsWith(expected.toString())) {
      amount = expected;
    }
  } else if (others.length == 1) {
    final o = others.first;
    if (o == amount || o <= 0) {
      qty = 1;
    } else if (amount % o == 0) {
      qty = amount ~/ o; // o es el precio unitario
    } else if (o % 100 == 0 && o ~/ 100 <= 99) {
      qty = o ~/ 100; // o es la cantidad con decimales ("2,00")
    } else {
      qty = 1;
    }
  } else {
    qty = 1;
  }
  // "41 Tagliolini ... 18,00": una cantidad que daría menos de 0,60 € la unidad es un error de lectura.
  if (qty > 1 && others.isEmpty && amount / qty < 60) qty = 1;
  return (qty.clamp(1, 999), amount);
}

(int, int) _qtyAmountFromHint(_Row row, double qx, double ax) {
  _W? nearest(double x, bool Function(_W) ok) {
    _W? best;
    for (final w in row.sorted) {
      if (!ok(w)) continue;
      if (best == null || (w.x - x).abs() < (best.x - x).abs()) best = w;
    }
    return best;
  }

  final a = nearest(ax, (w) => parsePriceCents(w.w.text) != null);
  if (a == null) return _qtyAmount(row);
  final amount = parsePriceCents(a.w.text)!;
  final q = nearest(qx, (w) =>
      !identical(w, a) &&
      (_intRe.hasMatch(w.w.text.trim()) || parsePriceCents(w.w.text) != null));
  var qty = 1;
  if (q != null) {
    final t = q.w.text.trim();
    if (_intRe.hasMatch(t)) {
      qty = int.parse(t);
    } else {
      final c = parsePriceCents(t)!;
      if (c % 100 == 0) qty = c ~/ 100;
    }
  }
  return (qty.clamp(1, 999), amount);
}

int? _findTotal(List<_Row> rows, int from) {
  for (var i = from; i < rows.length; i++) {
    final row = rows[i];
    final kw = row.kw;
    final isTotal = kw.any(_isTotalWord) &&
        !kw.contains('SUBTOTAL') &&
        !kw.contains('IVA') &&
        !kw.contains('BASE') &&
        !kw.contains('BASES') &&
        !kw.contains('PERSONA');
    if (!isTotal) continue;
    if (row.prices.isNotEmpty) return row.prices.last.$2;
    for (var k = i + 1; k < math.min(rows.length, i + 3); k++) {
      if (rows[k].isPriceOnly) return rows[k].prices.last.$2;
    }
  }
  return null;
}


// ---------------------------------------------------------------- corrección

/// Dígitos que el OCR confunde entre sí.
const _confusable = {
  '0': ['8', '6', '9', '3'],
  '3': ['0', '8', '5'],
  '5': ['6', '9', '3'],
  '6': ['0', '5', '8'],
  '8': ['0', '3', '6'],
  '9': ['0', '5', '6'],
  '1': ['7'],
  '7': ['1'],
};

/// Variantes de un importe cambiando un solo dígito por uno con el que se confunde.
List<int> _digitVariants(int cents) {
  final s = cents.toString();
  final out = <int>{};
  for (var i = 0; i < s.length; i++) {
    for (final d in _confusable[s[i]] ?? const <String>[]) {
      final v = int.parse(s.substring(0, i) + d + s.substring(i + 1));
      if (v > 0) out.add(v);
    }
  }
  return out.toList();
}

/// Si la suma no cuadra con el total, prueba a corregir una o dos líneas con
/// cantidad × precio unitario o con dígitos que el OCR suele confundir.
/// Solo aplica el cambio si hay UNA única forma de que cuadre.
void reconcile(List<ParsedItem> items, int total) {
  final sum = items.fold(0, (a, b) => a + b.amountCents);
  if (sum == total || items.isEmpty) return;
  final diff = total - sum;

  final alts = <int, List<int>>{};
  for (var i = 0; i < items.length; i++) {
    final it = items[i];
    alts[i] = {
      if (it.altAmountCents != null) it.altAmountCents!,
      ..._digitVariants(it.amountCents),
    }.toList();
  }

  // Una línea.
  final single = <(int, int)>[];
  for (var i = 0; i < items.length; i++) {
    for (final v in alts[i]!) {
      if (v - items[i].amountCents == diff) single.add((i, v));
    }
  }
  // Preferimos cantidad × precio (más fiable) si es la única de ese tipo.
  final byAlt = single.where((c) => items[c.$1].altAmountCents == c.$2).toList();
  if (byAlt.length == 1) {
    items[byAlt.first.$1].amountCents = byAlt.first.$2;
    return;
  }
  if (single.length == 1) {
    items[single.first.$1].amountCents = single.first.$2;
    return;
  }
  if (single.isNotEmpty) return; // ambiguo: que lo revise el usuario

  // Dos líneas.
  (int, int, int, int)? found;
  var count = 0;
  for (var i = 0; i < items.length && count < 2; i++) {
    for (final vi in alts[i]!) {
      final di = vi - items[i].amountCents;
      for (var j = i + 1; j < items.length && count < 2; j++) {
        for (final vj in alts[j]!) {
          if (di + vj - items[j].amountCents == diff) {
            found = (i, vi, j, vj);
            count++;
          }
        }
      }
    }
  }
  if (count == 1 && found != null) {
    items[found.$1].amountCents = found.$2;
    items[found.$3].amountCents = found.$4;
  }
}
