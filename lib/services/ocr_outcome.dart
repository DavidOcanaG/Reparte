import '../core/parser/ocr_types.dart';
import 'image_prep.dart';

/// Resultado del OCR. [image] viene relleno si el OCR ha recortado/enderezado la foto
/// (versión web); las coordenadas de [ocr] son siempre las de la imagen a mostrar.
class OcrOutcome {
  final OcrResult ocr;
  final PreparedImage? image;
  const OcrOutcome(this.ocr, [this.image]);
}
