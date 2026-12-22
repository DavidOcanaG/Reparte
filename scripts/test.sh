#!/usr/bin/env bash
# Pasa los tests del parser y del reparto en local, sin Flutter y sin esperar a GitHub Actions.
#   scripts/test.sh             todos
#   scripts/test.sh real_ocr    solo test/real_ocr_test.dart
# El parser es Dart puro: basta el SDK de Dart (se baja una vez de conda-forge, unos 230 MB) y un sustituto
# mínimo de flutter_test (scripts/mini_test.dart). No cubre pantallas ni servicios: eso lo compila el CI.
set -euo pipefail
cd "$(dirname "$0")/.."; ROOT=$PWD
VER=3.14.4; PKG=dart-sdk-$VER-hfc2019e_1.conda
SHA=8deb76401e024b9d207b02fb45bc0f2d5f78531ff4f69cee526dc594458068f9
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/reparte-dart/$VER
DART=$(command -v dart || true)
if [ -z "$DART" ]; then
  [ ! -e "$CACHE/completo" ] || DART=$(find "$CACHE" -path '*/bin/dart' -type f | head -1)
  if [ -z "$DART" ]; then
    echo "Bajando Dart $VER (solo la primera vez)…"
    T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; rm -rf "$CACHE" "$CACHE.tmp"; mkdir -p "$CACHE.tmp"
    curl -fsSL -o "$T/p.conda" "https://conda.anaconda.org/conda-forge/linux-64/$PKG"
    echo "$SHA  $T/p.conda" | sha256sum -c --quiet
    python3 -c 'import zstandard' 2>/dev/null || pip install -q --break-system-packages zstandard 2>/dev/null
    python3 - "$T/p.conda" "$CACHE.tmp" <<'PY'
import sys, zipfile, tarfile, zstandard
z = zipfile.ZipFile(sys.argv[1]); n = next(x for x in z.namelist() if x.startswith('pkg-'))
with z.open(n) as f, tarfile.open(fileobj=zstandard.ZstdDecompressor().stream_reader(f), mode='r|') as t:
    t.extractall(sys.argv[2], filter='tar')
PY
    touch "$CACHE.tmp/completo"; mv "$CACHE.tmp" "$CACHE"   # si se corta a medias, la próxima vez empieza de cero
    DART=$(find "$CACHE" -path '*/bin/dart' -type f | head -1)
  fi
fi
W=$(mktemp -d); trap 'rm -rf "$W" ${T:+"$T"}' EXIT
mkdir -p "$W/ft/lib"; cp scripts/mini_test.dart "$W/ft/lib/flutter_test.dart"
cat > "$W/pc.json" <<J
{"configVersion":2,"packages":[
{"name":"reparte","rootUri":"file://$ROOT","packageUri":"lib/","languageVersion":"3.8"},
{"name":"flutter_test","rootUri":"file://$W/ft","packageUri":"lib/","languageVersion":"3.8"}]}
J
fail=0; n=0
for f in test/*"${1:-}"*_test.dart; do
  [ -e "$f" ] || continue; n=$((n+1)); echo "== $f"
  "$DART" --packages="$W/pc.json" "$f" || fail=1
done
[ $n -gt 0 ] || { echo "Ningún test coincide con «${1:-}»"; exit 1; }
[ $fail -eq 0 ] && echo "OK: todo pasa" || echo "HAY FALLOS"
exit $fail
