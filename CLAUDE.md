# Reparte

App Flutter (iOS y Android) para dividir la cuenta de un ticket fotografiado. La web de GitHub Pages es solo para que D pruebe desde el iPhone; el producto final es la app. D no tiene nada en su ordenador: todo se hace desde el entorno de Claude y se guarda en GitHub. Las decisiones técnicas las toma Claude.

## Flujo
- **Parser, reparto y zonas de toque:** `scripts/test.sh` antes de cada push (un segundo; la primera vez baja Dart). No uses GitHub Actions para saber si un cambio de lógica funciona: cada vuelta son de 1 a 7 minutos.
- Itera en local hasta que pase y haz **un solo push** por tarea. Ese push compila y publica la web.
- Pantallas y servicios (Flutter, Firebase, ML Kit) no se pueden compilar aquí: los valida el CI. Junta esos cambios y espera al CI una vez.
- Todo fallo que vea D en un ticket se convierte primero en un test con ese ticket (`test/fixtures/`) que falle, y luego se arregla. Los 5 tickets reales tienen que seguir pasando.
- Si un ticket no cuadra, compara la suma con el total antes de tocar el parser y di qué línea se ha leído mal.

## Cuánto comprobar
- `scripts/test.sh <nombre>` mientras trabajas; `scripts/test.sh` entero una vez al final. No repitas lo que ya pasa.
- Haz lo que se ha pedido. Si ves otra cosa que arreglar, apúntala al final y no la toques.
- Cambios en las sesiones compartidas o en `firestore.rules`: comprueba todo lo que haga falta.
- Di qué has probado y qué no. En un móvil de verdad solo lo prueba D.

## Producto
- Nada pintado encima del ticket, salvo el color de las líneas que marca cada persona.
- El escaneo solo lee cantidades, importes y total. El usuario reconoce lo suyo tocando la foto; no hace falta entender los nombres.
- Una pantalla nueva que vayan a ver los usuarios la critica antes un subagente sin contexto, una vez. Su opinión es una pista, no una orden.
