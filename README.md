# Reparte

App (iOS + Android) para dividir la cuenta de un ticket. Funciona así:

1. Haces una foto al ticket y la app lee la cantidad y el importe de cada línea.
2. Si la suma no cuadra con el total, puedes corregir líneas o indicar a mano qué columna es la cantidad y cuál el importe.
3. Añades a los participantes (o cargas un grupo guardado) y marcas quién ha pagado.
4. Cada uno toca en la foto lo que ha tomado:
   - En una línea de cantidad 1 (una pizza), si la tocan varios se divide a partes iguales.
   - En una línea de cantidad mayor que 1 (3 cañas), cada toque es una unidad.
   - Si se pulsa de más (se marcan más unidades de las que hay), la línea se reparte en proporción.
   - Mantener pulsado quita lo tuyo de esa línea.
5. En el resumen se ve cuánto debe cada uno a quien pagó, y se puede enviar por WhatsApp.
6. **Sesión compartida** (opcional): genera un QR o un enlace. Los demás entran desde el navegador, sin instalar nada, eligen quién son y marcan lo suyo. Las sesiones duran 1 h, 24 h, 7 días o no caducan.

## Estructura

```
lib/
  core/parser/     OCR → filas (enderezado, cantidad, importe, total). Código Dart puro, con tests.
  core/split.dart  Reglas de reparto y redondeo al céntimo.
  models/          Ticket, líneas, participantes.
  services/        OCR (ML Kit), preparación de imagen, grupos guardados, sesiones Firestore.
  screens/         Inicio → Revisar → Participantes → Repartir · Unirse · Grupos.
  widgets/         Foto con zonas tocables, resumen, compartir sesión.
test/              Tests del parser con los tickets reales (L'Orri, Barzac, Del Estal...).
```

## Compilación (GitHub Actions)

No hace falta instalar nada en tu ordenador. En cada push a `main`, el workflow **CI**:
- La primera vez, genera las carpetas `android/`, `ios/` y `web/`, fija las versiones de los paquetes y lo sube al repo.
- Pasa el análisis y los tests, y compila el APK de Android y la web.
- Deja el APK descargable en *Actions → la ejecución → Artifacts*.

Para compilar iOS: *Actions → CI → Run workflow*, marcando "Compilar también iOS".

## Sesiones compartidas (Firebase, plan gratuito)

Sin Firebase, la app funciona igual en un solo móvil. Para activar las sesiones:

1. Crea un proyecto en https://console.firebase.google.com.
2. Activa **Authentication → Anónimo** y **Firestore Database**.
3. En *Firestore → TTL*, crea dos políticas sobre el campo `expiresAt`, una en la colección `sessions` y otra en `images`, para que lo caducado se borre solo.
4. Ejecuta `flutterfire configure` (sustituye `lib/firebase_options.dart`) y publica las reglas y la web con `firebase deploy`. Se puede automatizar en Actions; me lo puedes pedir.
5. Pon tu dirección de Hosting en `lib/config.dart` (`kGuestWebBase`).

## Publicar en tiendas

- Google Play: 25 USD, pago único.
- App Store: 99 USD al año. Para firmar y subir hace falta un Mac o un servicio de compilación como Codemagic.
