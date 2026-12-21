import 'package:flutter_test/flutter_test.dart';
import 'package:reparte/core/parser/ticket_parser.dart';

import 'ticket_fixtures.dart';

void expectTicket(List<String> rows, {required int items, required int total, required List<int> qtys, double angle = 0, bool removeSeparators = false}) {
  final src = removeSeparators
      ? rows.where((r) => !RegExp(r'^[-=]{5,}$').hasMatch(r.trim())).toList()
      : rows;
  final t = parseTicket(buildOcr(src, angleDeg: angle));
  expect(t.totalCents, total, reason: 'total');
  expect(t.items.length, items, reason: 'nº artículos: ${t.items}');
  expect(t.sumCents, total, reason: 'la suma cuadra: ${t.items}');
  expect(t.items.map((i) => i.qty).toList(), qtys);
  for (final it in t.items) {
    expect(it.poly.length, 4);
  }
}

void main() {
  test('precios', () {
    expect(parsePriceCents('7,50'), 750);
    expect(parsePriceCents('€21.00'), 2100);
    expect(parsePriceCents('1.234,50'), 123450);
    expect(parsePriceCents('4,5%'), null);
    expect(parsePriceCents('2861'), null);
    expect(parsePriceCents('19:37'), null);
  });

  test("L'Orri", () => expectTicket(lorri, items: 11, total: 8085, qtys: [3, 1, 1, 1, 3, 3, 1, 1, 1, 1, 1]));
  test("L'Orri con la foto girada 4°", () => expectTicket(lorri, angle: 4, items: 11, total: 8085, qtys: [3, 1, 1, 1, 3, 3, 1, 1, 1, 1, 1]));
  test("L'Orri girada -3° y sin separadores", () => expectTicket(lorri, angle: -3, removeSeparators: true, items: 11, total: 8085, qtys: [3, 1, 1, 1, 3, 3, 1, 1, 1, 1, 1]));
  test('Bar albarán (cantidad en medio)', () => expectTicket(barAlbaran, items: 7, total: 2935, qtys: [2, 2, 1, 1, 1, 1, 1]));
  test('Barzac (Italia, punto decimal)', () => expectTicket(barzac, angle: 1.5, items: 11, total: 23800, qtys: [7, 1, 4, 1, 1, 2, 4, 1, 2, 1, 1]));
  test('Del Estal 1 (IVA encima del total)', () => expectTicket(delEstal1, angle: -2, items: 5, total: 9310, qtys: [5, 1, 8, 1, 1]));
  test('Del Estal 1 sin separadores', () => expectTicket(delEstal1, removeSeparators: true, items: 5, total: 9310, qtys: [5, 1, 8, 1, 1]));
  test('Del Estal 2', () => expectTicket(delEstal2, items: 8, total: 8040, qtys: [4, 2, 1, 3, 3, 1, 1, 1]));

  test('nombre en dos líneas se une', () {
    final t = parseTicket(buildOcr(lorri));
    expect(t.items[6].text, contains('COCA-COLA'));
  });

  test('corrige céntimos mal leídos si así cuadra con el total', () {
    // "6,03" por "6,00" y "4,59" por "4,50" (cantidad×precio no ayuda: solo hay importe).
    final rows = [...delEstal2];
    rows[rows.indexWhere((r) => r.contains('NESTEA'))] = '   3 NESTEA                      3,10     9,38';
    final t = parseTicket(buildOcr(rows));
    expect(t.sumCents, 8040);
    final t2 = parseTicket(buildOcr([
      for (final r in barzac) r.contains('Tagliolini al cinghiale ') && !r.contains('glutine') ? r.replaceFirst('18.00', '18.03') : r,
    ]));
    expect(t2.sumCents, 23800);
  });

  test('columnas indicadas a mano', () {
    final ocr = buildOcr(barAlbaran);
    final words = ocr.words.toList();
    final q = words.firstWhere((w) => w.text == '2,00');
    final a = words.firstWhere((w) => w.text == '4,40');
    final t = parseTicket(ocr, hint: ColumnHint(qty: q.center, amount: a.center));
    expect(t.items.map((i) => i.qty).toList(), [2, 2, 1, 1, 1, 1, 1]);
    expect(t.sumCents, 2935);
  });
}
