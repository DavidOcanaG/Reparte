import 'dart:math';

final _rnd = Random.secure();

/// Id corto alfanumérico (seguro para rutas de campo de Firestore).
String newId([int len = 10]) {
  const chars = 'abcdefghijkmnpqrstuvwxyz23456789';
  return List.generate(len, (_) => chars[_rnd.nextInt(chars.length)]).join();
}

/// Código de sesión legible (sin 0/O/1/I).
String newSessionCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return List.generate(6, (_) => chars[_rnd.nextInt(chars.length)]).join();
}
