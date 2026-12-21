// OCR: ML Kit en el móvil; Tesseract.js en la web de pruebas.
export 'ocr_service_stub.dart'
    if (dart.library.io) 'ocr_service_mlkit.dart'
    if (dart.library.js_interop) 'ocr_service_web.dart';
