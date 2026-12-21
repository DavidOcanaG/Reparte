import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/split.dart';
import '../models/ticket.dart';
import 'session_service.dart';

/// Estado del ticket que se está repartiendo. Funciona en local o sincronizado
/// con una sesión compartida (Firestore).
class TicketController extends ChangeNotifier {
  Ticket ticket;
  Uint8List? image;
  String? sessionCode;
  bool isOwner;
  String? meId;
  StreamSubscription<Ticket?>? _sub;
  bool sessionEnded = false;

  TicketController({required this.ticket, this.image, this.isOwner = true, this.meId});

  bool get isShared => sessionCode != null;
  Participant? get me => ticket.personById(meId);
  SplitResult get split => computeSplit(ticket);

  void setMe(String? id) {
    meId = id;
    if (sessionCode != null && id != null) {
      SharedPreferences.getInstance().then((p) => p.setString('me_$sessionCode', id));
    }
    notifyListeners();
  }

  Future<void> tapLine(TicketLine line) async {
    final id = meId;
    if (id == null) return;
    final units = nextUnits(line, ticket.unitsOf(line.id, id));
    await _setUnits(line.id, id, units);
  }

  Future<void> clearLine(TicketLine line) async {
    final id = meId;
    if (id == null) return;
    await _setUnits(line.id, id, 0);
  }

  Future<void> setUnitsFor(String lineId, String personId, int units) =>
      _setUnits(lineId, personId, units);

  Future<void> _setUnits(String lineId, String personId, int units) async {
    // Optimista: se ve al instante, Firestore confirma después.
    final m = ticket.claims.putIfAbsent(lineId, () => {});
    if (units > 0) {
      m[personId] = units;
    } else {
      m.remove(personId);
    }
    notifyListeners();
    if (sessionCode != null) {
      await SessionService.setUnits(sessionCode!, lineId, personId, units);
    }
  }

  /// Borra todo lo marcado (de todas las personas).
  Future<void> clearAll() async {
    ticket.claims = {};
    notifyListeners();
    if (sessionCode != null) await SessionService.clearAll(sessionCode!);
  }

  Future<void> addPerson(Participant p) async {
    ticket.people.add(p);
    notifyListeners();
    if (sessionCode != null) await SessionService.addPerson(sessionCode!, p);
  }

  /// Cambios del creador (líneas, personas, pagador).
  Future<void> commitEdits() async {
    notifyListeners();
    if (sessionCode != null && isOwner) await SessionService.replace(sessionCode!, ticket);
  }

  Future<String> share(Duration? ttl) async {
    final code = await SessionService.create(ticket, image!, ttl);
    attach(code);
    return code;
  }

  void attach(String code) {
    sessionCode = code;
    _sub?.cancel();
    _sub = SessionService.watch(code).listen((t) {
      if (t == null) {
        sessionEnded = true;
      } else {
        ticket = t;
      }
      notifyListeners();
    }, onError: (Object e) {
      sessionEnded = true;
      notifyListeners();
    });
    if (meId == null) {
      SharedPreferences.getInstance().then((p) {
        final saved = p.getString('me_$code');
        if (saved != null && meId == null) {
          meId = saved;
          notifyListeners();
        }
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
