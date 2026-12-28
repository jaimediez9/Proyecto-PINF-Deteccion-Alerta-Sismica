// Texto del aviso legal de la primera apertura y del apartado del ROA (RS-02).
const textoLegal =
    'La aplicación informa de terremotos que ya han ocurrido. Los datos son meramente\n'
    'informativos, pueden ser provisionales y cambiar tras ser revisados por el Real\n'
    'Observatorio de la Armada, y no sustituyen a las indicaciones de Protección Civil ni del 112.';

/// Política de privacidad (RNF-14), por apartados: título y texto.
///
/// Describe lo que la app hace **hoy**. Si cambia qué se guarda o qué se envía
/// (por ejemplo, cuando el cuestionario llegue al ROA), hay que cambiarla aquí.
const politicaPrivacidad = [
  (
    'En resumen',
    'No hay registro, ni publicidad, ni estadísticas de uso. No te pedimos nombre, '
        'correo ni teléfono. Tu ubicación no sale del móvil.'
  ),
  (
    'Quién es el responsable',
    'Esta es una versión de pruebas, desarrollada por estudiantes de la Universidad de '
        'Cádiz (grupo G5) para el Real Observatorio de la Armada. El responsable del '
        'tratamiento y su dirección de contacto se indicarán aquí antes de abrirla al público.'
  ),
  (
    'Terremotos',
    'La app descarga datos reales del servicio de pruebas del Real Observatorio de la '
        'Armada. Como en cualquier conexión a internet, ese servidor recibe la dirección IP '
        'de tu móvil. Esa conexión todavía no va cifrada.'
  ),
  (
    'Avisos',
    'Los avisos se envían con Firebase Cloud Messaging, un servicio de Google. Al abrir la '
        'app, Google asigna a esta instalación un identificador y recibe tu dirección IP. '
        'También guarda a qué avisos estás suscrito: magnitud mínima, zona elegida y si los '
        'quieres con sonido. La zona es la que eliges en Ajustes, no tu posición.\n\n'
        'Si desactivas los avisos, la app cancela esas suscripciones, pero el identificador '
        'sigue existiendo mientras esté instalada. Google puede tratar estos datos fuera de '
        'la Unión Europea: firebase.google.com/support/privacy'
  ),
  (
    'Ubicación',
    'Es opcional y solo se pide si la activas. Se usa dentro del móvil para situarte en el '
        'mapa y calcular distancias. No se guarda ni se envía, y puedes desactivarla en '
        'Ajustes cuando quieras.'
  ),
  (
    '«¿Lo has sentido?»',
    'En esta versión el cuestionario es una simulación: tus respuestas no se envían ni se '
        'guardan.'
  ),
  (
    'Qué se guarda en tu móvil',
    'Tus ajustes, las zonas y suscripciones de los avisos y la última lista de terremotos, '
        'para poder verla sin conexión. Se borra al desinstalar la app; si tienes activadas '
        'las copias de seguridad de Android, puede quedar una copia en tu cuenta de Google.'
  ),
  (
    'Tus derechos',
    'Puedes pedir el acceso, la rectificación, la supresión o la limitación del uso de tus '
        'datos, y oponerte a él. También puedes reclamar ante la Agencia Española de '
        'Protección de Datos (aepd.es).'
  ),
];
