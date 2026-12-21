// Tickets reales (transcritos de fotos) convertidos en OCR sintético:
// cada fila es texto monoespaciado; la posición X sale del índice del carácter.
import 'dart:math' as math;

import 'package:reparte/core/parser/ocr_types.dart';

OcrResult buildOcr(List<String> rows, {double angleDeg = 0, bool splitColumns = true}) {
  const cw = 18.0, lh = 40.0, th = 28.0, left = 60.0, top = 80.0;
  final width = left * 2 + cw * rows.map((r) => r.length).fold(0, math.max);
  final height = top * 2 + lh * rows.length;
  final c = Pt(width / 2, height / 2);
  final rad = angleDeg * math.pi / 180;
  final lines = <OcrLineIn>[];
  for (var i = 0; i < rows.length; i++) {
    final y = top + i * lh;
    final words = <OcrWord>[];
    for (final m in RegExp(r'\S+').allMatches(rows[i])) {
      final l = left + m.start * cw, r = left + m.end * cw;
      words.add(OcrWord(
        m.group(0)!,
        [Pt(l, y), Pt(r, y), Pt(r, y + th), Pt(l, y + th)].map((p) => p.rotate(rad, c)).toList(),
      ));
    }
    if (words.isEmpty) continue;
    // ML Kit suele separar el nombre y los precios en líneas distintas.
    final groups = <List<OcrWord>>[];
    if (splitColumns) {
      var cur = <OcrWord>[];
      double? lastEnd;
      for (final w in words) {
        final startX = w.corners[0].rotate(-rad, c).x;
        if (lastEnd != null && startX - lastEnd > cw * 3) {
          groups.add(cur);
          cur = [];
        }
        cur.add(w);
        lastEnd = w.corners[1].rotate(-rad, c).x;
      }
      groups.add(cur);
    } else {
      groups.add(words);
    }
    for (final g in groups) {
      lines.add(OcrLineIn(g, [g.first.corners[0], g.last.corners[1], g.last.corners[2], g.first.corners[3]]));
    }
  }
  return OcrResult(width, height, lines);
}

const lorri = [
  "            L'ORRI",
  '             1987',
  '       NRT: A-700548-B',
  '    Telefon:  (376) 827 844',
  '     www.lorrirestaurant.com',
  '>> PENDENT DE PAGAMENT',
  '======================================',
  '          FACTURA PROFORMA',
  '--------------------------------------',
  'Tiquet:   2861           Terrassa/254',
  '04/12/2026 19:37',
  '======================================',
  '                                  AIXA',
  'Uts.  Producte                  Import',
  '--------------------------------------',
  ' 3   Canya Barril              7,50 €',
  ' 1   AIGUA 1/2 Ribes           1,85 €',
  ' 1   DAURA DAMM                3,00 €',
  ' 1   AIGUA RIBES               1,85 €',
  ' 3   Copa RESALSO RIBERA      13,20 €',
  ' 3   COPA RESALSO  RIBER      13,20 €',
  ' 1   Combinat Ballentine       7,00 €',
  '     c. COCA-COLA ZERO.',
  ' 1   DOBLE SMASH              13,90 €',
  ' 1   PIZZA DANUBI             14,90 €',
  ' 1   Supl. Pa S/ Gluten        1,50 €',
  ' 1   Olives Adobades           2,95 €',
  '--------------------------------------',
  'Total (Impostos Incl.)        80,85 €',
  '======================================',
];

const barAlbaran = [
  'BAR TOP',
  '/12/26    20H44M55',
  '-------------------------------------------',
  'Documento Albarán',
  '-------------------------------------------',
  '                                -1  0',
  'Mesa:  003  Pax   1 OP: BTOPIC   F1',
  '-------------------------------------------',
  'COCA COLA LLAUNA  2,00    2,20      4,40',
  'AQUARIUS          2,00    2,20      4,40',
  'ESTRELLA CANYA    1,00    2,40      2,40',
  'CERVEZA DAURA S/  1,00    2,40      2,40',
  'CREP XOCOLATA     1,00    5,25      5,25',
  'SANDWICH BIKINI   1,00    4,50      4,50',
  'TRUITA PATATES    1,00    6,00      6,00',
  '-------------------------------------------',
  '    Total     29,35',
  '-------------------------------------------',
  '            NRT: L-703477-X',
  '       AGRAIEM LA SEVA VISITA',
];

const barzac = [
  '                BARZAC',
  '           A.F. BARZAC SRL',
  '    VIA GENERALE GUSTAVO FARA 29',
  '            20124, Milano',
  '          P.IVA 09927650961',
  'OP Cassa                     Esterno 02',
  '-----------------------------------------',
  '7 Coperto                       € 21.00',
  '1 Tagliolini al cinghiale       € 18.00',
  '4 Carbonara alla piacentina     € 80.00',
  '1 Tagliolini al cinghiale no glutine    € 20.00',
  '1 TORTELLI SPINACI              € 16.00',
  '2 COCA COLA                      € 8.00',
  '4 GERMAN ALE - 4,5% vol la classica    € 32.00',
  '  33 cl',
  '1 ACQUA 1 L                      € 3.00',
  '2 TIRAMISù                      € 20.00',
  '1 Sbrisolona                    € 10.00',
  '1 Barozzi                       € 10.00',
  '-----------------------------------------',
  'TOTALE                        € 238.00',
  '-----------------------------------------',
  '15/11/2026 13:46:32             7 Ospiti',
  'Totale a persona                   34.00',
  'Food                              174.00',
  'Beverage                           43.00',
];

const delEstal1 = [
  '             DYLYAS, S.L.',
  '              B06984108',
  'C/ RAMON GOMEZ DE LA SERNA, 99 - 28035 -',
  '         Teléfono:910663966',
  'Cliente',
  'N.I.F.:',
  'Nombre:',
  'Dirección:',
  'Población',
  'Fra Sim: COMPROBANTE    Fecha 24/10/2026',
  'Comensales:       Mesa:   012   Turno:',
  '--------------------------------------------',
  'Unid. Descripción              Precio  Importe',
  '--------------------------------------------',
  '   5 TERCIO                      3,00    15,00',
  '   1 VOLANDRINES DE POLLO       16,00    16,00',
  '   8 COPAS                       7,00    56,00',
  '   1 NESTEA                      3,10     3,10',
  '   1 COCA-COLA                   3,00     3,00',
  '--------------------------------------------',
  '         Base    % IVA   Total IVA',
  '         84,64   10,00    8,46',
  '--------------------------------------------',
  '   TOTAL                             93,10',
  'PENDIENTE DE COBRO                   93,10',
  '          Gracias por su Visita',
  'Total Bases                          84,64',
  'Total IVA                             8,46',
  'Total                                93,10',
];

const delEstal2 = [
  '             DYLYAS, S.L.',
  '              B06984108',
  'C/ RAMON GOMEZ DE LA SERNA, 99 - 28035 -',
  '         Teléfono:910663966',
  'Fra Sim: COMPROBANTE    Fecha 09/09/2026',
  'Comensales:       Mesa:   013   Turno:',
  '--------------------------------------------',
  'Unid. Descripción              Precio  Importe',
  '--------------------------------------------',
  '   4 COPA DE CERVEZA             3,00    12,00',
  '   2 TERCIO                      3,00     6,00',
  '   1 VOLANDRINES DE POLLO       16,00    16,00',
  '   3 COCA COLA ZERO              3,00     9,00',
  '   3 NESTEA                      3,10     9,30',
  '   1 AQUARIUS LIMON              3,10     3,10',
  '   1 HAMBUR. DEL ESTAL          12,50    12,50',
  '   1 HAM. RULO DE CABRA         12,50    12,50',
  '--------------------------------------------',
  '         Base    % IVA   Total IVA',
  '         73,09   10,00    7,31',
  '--------------------------------------------',
  '   TOTAL                             80,40',
  'PENDIENTE DE COBRO                   80,40',
];
