import 'dart:typed_data';

import '../core/parser/ocr_types.dart';

const bool ocrAvailable = false;

Future<OcrResult> runOcr(Uint8List jpeg, int width, int height) =>
    throw UnsupportedError('El escaneo solo está disponible en la app.');
