/// Reparto de la cuenta.
///
/// Regla por línea (cantidad Q, importe A, unidades marcadas u_p por persona):
/// - Si el total marcado U <= Q: cada uno paga u_p * A / Q (lo no marcado queda pendiente).
/// - Si U > Q (p. ej. 3 personas marcan una pizza): se divide A a partes iguales
///   según lo marcado: A * u_p / U.
library;

import '../models/ticket.dart';

class SplitResult {
  /// Céntimos que ha consumido cada persona.
  final Map<String, int> shares;

  /// Céntimos que nadie ha marcado todavía.
  final int unassignedCents;

  /// Céntimos que cada persona (que no sea quien pagó) debe a quien pagó.
  final Map<String, int> owes;

  const SplitResult(this.shares, this.unassignedCents, this.owes);
}

const _unassigned = '\u0000pending';

SplitResult computeSplit(Ticket t) {
  final exact = <String, double>{for (final p in t.people) p.id: 0};
  exact[_unassigned] = 0;

  for (final line in t.lines) {
    final c = t.claims[line.id] ?? const <String, int>{};
    final valid = {
      for (final e in c.entries)
        if (e.value > 0 && exact.containsKey(e.key)) e.key: e.value,
    };
    final claimed = valid.values.fold(0, (a, b) => a + b);
    final a = line.amountCents.toDouble();
    final q = line.qty < 1 ? 1 : line.qty;
    if (claimed == 0) {
      exact[_unassigned] = exact[_unassigned]! + a;
    } else if (claimed <= q) {
      for (final e in valid.entries) {
        exact[e.key] = exact[e.key]! + a * e.value / q;
      }
      exact[_unassigned] = exact[_unassigned]! + a * (q - claimed) / q;
    } else {
      for (final e in valid.entries) {
        exact[e.key] = exact[e.key]! + a * e.value / claimed;
      }
    }
  }

  // Redondeo por mayor resto: la suma cuadra al céntimo con el total de líneas.
  final target = t.linesSumCents;
  final floors = {for (final e in exact.entries) e.key: e.value.floor()};
  var rest = target - floors.values.fold(0, (a, b) => a + b);
  final order = exact.keys.toList()
    ..sort((x, y) => (exact[y]! - floors[y]!).compareTo(exact[x]! - floors[x]!));
  for (var i = 0; rest > 0 && order.isNotEmpty; i = (i + 1) % order.length) {
    floors[order[i]] = floors[order[i]]! + 1;
    rest--;
  }

  final unassigned = floors.remove(_unassigned)!;
  final owes = {
    for (final e in floors.entries)
      if (e.key != t.payerId && e.value > 0) e.key: e.value,
  };
  return SplitResult(floors, unassigned, owes);
}

/// Siguiente número de unidades al tocar una línea.
/// Cantidad 1: alterna 0/1. Cantidad >1: suma una hasta Q y luego vuelve a 0.
int nextUnits(TicketLine line, int current) {
  if (line.qty <= 1) return current > 0 ? 0 : 1;
  return current >= line.qty ? 0 : current + 1;
}

String formatCents(int cents) {
  final neg = cents < 0;
  final c = cents.abs();
  final euros = (c ~/ 100).toString();
  final buf = StringBuffer();
  for (var i = 0; i < euros.length; i++) {
    if (i > 0 && (euros.length - i) % 3 == 0) buf.write('.');
    buf.write(euros[i]);
  }
  return '${neg ? '-' : ''}$buf,${(c % 100).toString().padLeft(2, '0')} €';
}

/// Convierte "7,50" / "7.5" / "7" a céntimos.
int? parseUserAmount(String s) {
  final t = s.replaceAll('€', '').replaceAll(' ', '').replaceAll(',', '.');
  final v = double.tryParse(t);
  return v == null ? null : (v * 100).round();
}
