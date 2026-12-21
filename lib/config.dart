/// Dirección donde se publica la versión web (para que los invitados entren sin instalar).
/// Cámbiala por la de tu Firebase Hosting tras el primer despliegue (ver README).
const String kGuestWebBase = 'https://reparte-app.web.app';

String sessionLink(String code) => '$kGuestWebBase/?s=$code';

const String kAppName = 'Reparte';
