import 'package:flutter_test/flutter_test.dart';
import 'package:reparte/core/split.dart';
import 'package:reparte/models/ticket.dart';

void main() {
  Ticket base() => Ticket(
        lines: [
          TicketLine(id: 'l0', qty: 3, amountCents: 750), // 3 cañas
          TicketLine(id: 'l1', qty: 1, amountCents: 1490), // pizza
          TicketLine(id: 'l2', qty: 1, amountCents: 100),
        ],
        totalCents: 2340,
        people: [
          Participant(id: 'a', name: 'Ana'),
          Participant(id: 'b', name: 'Bea'),
          Participant(id: 'c', name: 'Carlos'),
        ],
        payerId: 'a',
      );

  test('cañas por unidad y pizza compartida', () {
    final t = base()
      ..claims = {
        'l0': {'a': 1, 'b': 2},
        'l1': {'a': 1, 'b': 1, 'c': 1},
        'l2': {'c': 1},
      };
    final r = computeSplit(t);
    expect(r.shares['a']! + r.shares['b']! + r.shares['c']! + r.unassignedCents, 2340);
    expect(r.unassignedCents, 0);
    // Bea: 2 cañas (5,00) + 1/3 de pizza (4,97)
    expect((r.shares['b']! - 997).abs() <= 1, true);
    expect(r.owes.containsKey('a'), false);
    expect(r.owes['c'], r.shares['c']);
  });

  test('lo no marcado queda pendiente', () {
    final t = base()..claims = {'l0': {'b': 1}};
    final r = computeSplit(t);
    expect(r.shares['b'], 250);
    expect(r.unassignedCents, 2340 - 250);
  });

  test('tocar: cantidad 1 alterna, cantidad 3 suma', () {
    final one = TicketLine(id: 'x', qty: 1, amountCents: 100);
    final three = TicketLine(id: 'y', qty: 3, amountCents: 300);
    expect(nextUnits(one, 0), 1);
    expect(nextUnits(one, 1), 0);
    expect(nextUnits(three, 2), 3);
    expect(nextUnits(three, 3), 0);
  });

  test('formato', () {
    expect(formatCents(8085), '80,85 €');
    expect(formatCents(123456), '1.234,56 €');
    expect(parseUserAmount('7,5'), 750);
  });

  test('json ida y vuelta', () {
    final t = base()..claims = {'l1': {'a': 1}};
    final back = Ticket.fromJson(t.toJson());
    expect(back.lines.length, 3);
    expect(back.unitsOf('l1', 'a'), 1);
    expect(back.payerId, 'a');
  });
}
