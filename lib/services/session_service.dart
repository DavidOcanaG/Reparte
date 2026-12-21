import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/ticket.dart';
import 'firebase_boot.dart';
import 'ids.dart';
import 'image_prep.dart';

/// Sesiones compartidas en Firestore.
///
/// sessions/{CODE}: datos del ticket + claims (lo que marca cada uno)
/// images/{CODE}:   foto del ticket (bytes JPEG, < 1 MiB)
/// Ambos llevan `expiresAt`; una política TTL de Firestore los borra al caducar.
class SessionService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> _doc(String code) =>
      _db.collection('sessions').doc(code);

  static Future<String> create(Ticket t, Uint8List jpeg, Duration? ttl) async {
    final uid = FirebaseBoot.uid!;
    final expires = ttl == null ? null : Timestamp.fromDate(DateTime.now().add(ttl));
    final small = await shrinkForUpload(jpeg);
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = newSessionCode();
      final ref = _doc(code);
      final exists = await ref.get().then((s) => s.exists).catchError((_) => false);
      if (exists) continue;
      await ref.set({
        ...t.toJson(),
        'owner': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': expires,
      });
      await _db.collection('images').doc(code).set({
        'jpeg': Blob(small),
        'owner': uid,
        'expiresAt': expires,
      });
      return code;
    }
    throw StateError('No se pudo crear la sesión');
  }

  static Stream<Ticket?> watch(String code) => _doc(code).snapshots().map(
        (s) => s.exists ? Ticket.fromJson(s.data()!) : null,
      );

  static Future<Ticket?> fetch(String code) async {
    final s = await _doc(code).get();
    return s.exists ? Ticket.fromJson(s.data()!) : null;
  }

  static Future<Uint8List?> image(String code) async {
    final s = await _db.collection('images').doc(code).get();
    final b = s.data()?['jpeg'];
    return b is Blob ? b.bytes : null;
  }

  static Future<void> setUnits(String code, String lineId, String personId, int units) =>
      _doc(code).update({
        'claims.$lineId.$personId': units > 0 ? units : FieldValue.delete(),
      });

  static Future<void> clearPerson(String code, Ticket t, String personId) => _doc(code).update({
        for (final l in t.lines)
          if (t.unitsOf(l.id, personId) > 0) 'claims.${l.id}.$personId': FieldValue.delete(),
      });

  static Future<void> clearAll(String code) => _doc(code).update({'claims': <String, dynamic>{}});

  static Future<void> addPerson(String code, Participant p) =>
      _doc(code).update({'people': FieldValue.arrayUnion([p.toJson()])});

  /// Solo el creador: reemplaza datos editables (líneas, personas, pagador...).
  static Future<void> replace(String code, Ticket t) => _doc(code).update({
        'lines': t.lines.map((l) => l.toJson()).toList(),
        'total': t.totalCents,
        'people': t.people.map((p) => p.toJson()).toList(),
        'payer': t.payerId,
      });
}
