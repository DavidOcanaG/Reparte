import 'package:flutter/material.dart';

import '../models/ticket.dart';

const _palette = <Color>[
  Color(0xFF1F8A70), // verde
  Color(0xFF3A6EA5), // azul
  Color(0xFFE07A1F), // naranja
  Color(0xFFB8336A), // frambuesa
  Color(0xFF7B5EA7), // morado
  Color(0xFFC9A227), // mostaza
  Color(0xFF2A9D8F), // turquesa
  Color(0xFFD1495B), // rojo
  Color(0xFF5C7457), // oliva
  Color(0xFF8D6346), // marrón
];

/// Color fijo de cada persona (por su posición en la lista).
Color personColor(Ticket t, String id) {
  final i = t.people.indexWhere((p) => p.id == id);
  return _palette[(i < 0 ? 0 : i) % _palette.length];
}
