import '../core/parser/ocr_types.dart';

class TicketLine {
  final String id;
  int qty;
  int amountCents;
  String text;

  /// Zona de la foto (TL, TR, BR, BL), coordenadas 0..1. Vacía si se añadió a mano.
  List<Pt> poly;

  TicketLine({
    required this.id,
    required this.qty,
    required this.amountCents,
    this.text = '',
    this.poly = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'qty': qty,
        'amount': amountCents,
        'text': text,
        'poly': [for (final p in poly) ...[p.x, p.y]],
      };

  factory TicketLine.fromJson(Map<String, dynamic> j) {
    final raw = (j['poly'] as List?)?.cast<num>() ?? const [];
    return TicketLine(
      id: j['id'] as String,
      qty: (j['qty'] as num).toInt(),
      amountCents: (j['amount'] as num).toInt(),
      text: (j['text'] as String?) ?? '',
      poly: [
        for (var i = 0; i + 1 < raw.length; i += 2)
          Pt(raw[i].toDouble(), raw[i + 1].toDouble())
      ],
    );
  }
}

class Participant {
  final String id;
  String name;
  Participant({required this.id, required this.name});

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  factory Participant.fromJson(Map<String, dynamic> j) =>
      Participant(id: j['id'] as String, name: j['name'] as String);
}

class Ticket {
  List<TicketLine> lines;
  int? totalCents;
  List<Participant> people;
  String? payerId;

  /// claims[lineId][participantId] = unidades marcadas.
  Map<String, Map<String, int>> claims;
  int imageWidth;
  int imageHeight;

  Ticket({
    required this.lines,
    this.totalCents,
    List<Participant>? people,
    this.payerId,
    Map<String, Map<String, int>>? claims,
    this.imageWidth = 0,
    this.imageHeight = 0,
  })  : people = people ?? [],
        claims = claims ?? {};

  int get linesSumCents => lines.fold(0, (a, b) => a + b.amountCents);

  int unitsOf(String lineId, String personId) => claims[lineId]?[personId] ?? 0;

  Participant? personById(String? id) {
    for (final p in people) {
      if (p.id == id) return p;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'lines': lines.map((l) => l.toJson()).toList(),
        'total': totalCents,
        'people': people.map((p) => p.toJson()).toList(),
        'payer': payerId,
        'claims': claims,
        'imgW': imageWidth,
        'imgH': imageHeight,
      };

  factory Ticket.fromJson(Map<String, dynamic> j) {
    final rawClaims = (j['claims'] as Map?) ?? const {};
    return Ticket(
      lines: ((j['lines'] as List?) ?? const [])
          .map((e) => TicketLine.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      totalCents: (j['total'] as num?)?.toInt(),
      people: ((j['people'] as List?) ?? const [])
          .map((e) => Participant.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      payerId: j['payer'] as String?,
      claims: {
        for (final e in rawClaims.entries)
          e.key as String: {
            for (final c in (e.value as Map).entries)
              if ((c.value as num) > 0) c.key as String: (c.value as num).toInt(),
          },
      },
      imageWidth: (j['imgW'] as num?)?.toInt() ?? 0,
      imageHeight: (j['imgH'] as num?)?.toInt() ?? 0,
    );
  }
}
