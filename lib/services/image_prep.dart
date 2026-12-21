import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class PreparedImage {
  final Uint8List jpeg;
  final int width;
  final int height;
  const PreparedImage(this.jpeg, this.width, this.height);
}

PreparedImage _prepare(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('No se pudo leer la imagen');
  var im = img.bakeOrientation(decoded);
  const maxSide = 1800;
  if (math.max(im.width, im.height) > maxSide) {
    im = im.width >= im.height
        ? img.copyResize(im, width: maxSide)
        : img.copyResize(im, height: maxSide);
  }
  return PreparedImage(Uint8List.fromList(img.encodeJpg(im, quality: 80)), im.width, im.height);
}

/// Endereza según EXIF y reduce la foto (mismas coordenadas para OCR y para pintar).
Future<PreparedImage> prepareImage(Uint8List bytes) => compute(_prepare, bytes);

Uint8List _shrink(Uint8List jpeg) {
  // Firestore admite documentos de hasta 1 MiB.
  const limit = 850 * 1024;
  if (jpeg.length <= limit) return jpeg;
  final im = img.decodeJpg(jpeg)!;
  for (final (side, q) in [(1600, 70), (1400, 62), (1200, 55), (1000, 50)]) {
    final r = im.width >= im.height
        ? img.copyResize(im, width: math.min(side, im.width))
        : img.copyResize(im, height: math.min(side, im.height));
    final out = Uint8List.fromList(img.encodeJpg(r, quality: q));
    if (out.length <= limit) return out;
  }
  return Uint8List.fromList(img.encodeJpg(img.copyResize(im, width: 800), quality: 45));
}

/// Versión ligera para subir a la sesión compartida.
Future<Uint8List> shrinkForUpload(Uint8List jpeg) => compute(_shrink, jpeg);
