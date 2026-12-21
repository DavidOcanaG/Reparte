// OCR en el propio móvil (ML Kit). En web no hay OCR: los invitados solo se unen a sesiones.
export 'ocr_service_stub.dart' if (dart.library.io) 'ocr_service_mlkit.dart';
