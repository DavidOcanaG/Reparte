import 'dart:typed_data';

import 'ocr_outcome.dart';

const bool ocrAvailable = false;

Future<OcrOutcome> runOcr(Uint8List jpeg, int width, int height) =>
    throw UnsupportedError('El escaneo solo está disponible en la app.');
