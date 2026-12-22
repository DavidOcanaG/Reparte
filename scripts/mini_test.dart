// Sustituto mínimo de flutter_test para scripts/test.sh. Solo lo que usan los tests de lógica;
// un matcher que falte da error de compilación (nunca pasa en falso): añádelo aquí.
import 'dart:async';
import 'dart:io';

class _Fallo implements Exception {
  final String m;
  _Fallo(this.m);
  @override
  String toString() => m;
}

typedef _Matcher = ({bool Function(dynamic) ok, String desc});

final _Matcher isEmpty = (ok: (v) => v.isEmpty as bool, desc: 'vacío');
_Matcher contains(Object? x) => (ok: (v) => v is Map ? v.containsKey(x) : v.contains(x) as bool, desc: 'contiene $x');

bool _eq(dynamic a, dynamic b) {
  if (a is List && b is List) {
    return a.length == b.length && [for (var i = 0; i < a.length; i++) _eq(a[i], b[i])].every((e) => e);
  }
  if (a is Set && b is Set) return a.length == b.length && a.containsAll(b);
  if (a is Map && b is Map) return a.length == b.length && a.keys.every((k) => b.containsKey(k) && _eq(a[k], b[k]));
  return a == b;
}

void expect(dynamic actual, dynamic matcher, {String? reason}) {
  final ok = matcher is _Matcher ? matcher.ok(actual) : _eq(actual, matcher);
  if (!ok) {
    throw _Fallo('esperado: ${matcher is _Matcher ? matcher.desc : matcher} · obtenido: $actual${reason == null ? '' : ' · $reason'}');
  }
}

final _tests = <(String, FutureOr<void> Function())>[];
var _prefijo = '';
var _programado = false;

void group(String n, void Function() body) {
  final p = _prefijo;
  _prefijo = '$p$n · ';
  body();
  _prefijo = p;
}

void test(String n, FutureOr<void> Function() body) {
  _tests.add(('$_prefijo$n', body));
  if (!_programado) {
    _programado = true;
    scheduleMicrotask(_run);
  }
}

Future<void> _run() async {
  var mal = 0;
  for (final (n, f) in _tests) {
    final salida = <String>[]; // los print del test solo salen si falla
    try {
      await runZoned(() async => await f(), zoneSpecification: ZoneSpecification(print: (_, __, ___, l) => salida.add(l)));
    } catch (e, st) {
      mal++;
      salida.forEach(print);
      final linea = st.toString().split('\n').firstWhere((l) => l.contains('_test.dart'), orElse: () => '');
      print('  FALLO  $n\n         $e\n         ${linea.trim()}');
    }
  }
  print('  ${_tests.length - mal}/${_tests.length} pasan');
  exitCode = mal == 0 ? 0 : 1;
}
