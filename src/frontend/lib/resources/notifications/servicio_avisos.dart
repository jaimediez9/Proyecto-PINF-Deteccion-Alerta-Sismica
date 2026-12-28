// Avisos push con Firebase: pide permiso, obtiene el token del dispositivo y
// mantiene la suscripción a los topics de magnitud (`mg_mayor_N`) según los
// ajustes. La app no envía nada: el aviso lo publica el Worker de Cloudflare
// (ver `src/emisor/README.md`).
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/notifications/suscripciones.dart';

/// Mantiene la suscripción del dispositivo a los topics de avisos.
///
/// Se llama al arrancar y cada vez que cambian los ajustes: calcula los topics
/// deseados y aplica solo la diferencia (alta de los nuevos, baja de los que
/// sobran), para no repetir llamadas a Firebase en cada toque de un slider.
class ServicioAvisos {
  bool _listo = false;
  String? _token;
  final Set<String> _suscritos = <String>{};

  /// Topics de los que falta confirmar la baja. La suscripción vive en Firebase
  /// y sobrevive al cierre de la app; al arrancar no sabemos cuáles quedaron, así
  /// que se limpian todos los que no toquen. Sin esto, quien actualizase la app
  /// con el sonido apagado recibiría el aviso por los dos topics.
  final Set<String> _porLimpiar = {...todosLosTopics};

  /// Qué hacer cuando el usuario pulsa un aviso (RF-19). Recibe el `data` del
  /// mensaje. Hay que asignarlo antes de [iniciar].
  void Function(Map<String, dynamic> datos)? alPulsar;

  /// Texto legible del estado, para enseñarlo en Ajustes.
  String estado = 'sin iniciar';

  bool get activo => _listo;
  String? get token => _token;
  Set<String> get suscritos => Set.unmodifiable(_suscritos);

  /// Firebase solo está configurado en las plataformas móviles.
  bool get _soportado =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> iniciar(ConfigUsuario config) async {
    if (!_soportado) {
      estado = 'solo en el móvil';
      return;
    }
    try {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;

      // Antes de pedir permiso o token: esos pasos pueden tardar o fallar sin
      // red, y el aviso pulsado tiene que abrirse igual.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => alPulsar?.call(m.data));
      final inicial = await messaging.getInitialMessage(); // app cerrada del todo
      if (inicial != null) alPulsar?.call(inicial.data);

      final permiso = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true, // el permiso se pide una vez; el silencio va por topic
      );
      estado = 'permiso ${permiso.authorizationStatus.name}';

      _token = await messaging.getToken();
      _listo = true;
      await aplicar(config);

      FirebaseMessaging.onMessage.listen((mensaje) {
        debugPrint('Aviso en primer plano: ${mensaje.notification?.title}');
      });
    } catch (error) {
      estado = 'error: $error';
      debugPrint('Avisos no disponibles: $error');
    }
  }

  /// Cola de sincronizaciones.
  ///
  /// Cada toque de un ajuste llama aquí, y el slider de magnitud dispara
  /// decenas de avisos mientras se arrastra. Sin cola, esas llamadas corren a
  /// la vez: dos de ellas leen el mismo `_suscritos` viejo, se dan de alta y de
  /// baja de los mismos topics en orden distinto según cuál termine antes, y el
  /// dispositivo acaba suscrito a lo que no toca. De ahí que a veces fuera bien
  /// y a veces no.
  Future<void> _cola = Future<void>.value();

  /// Aplica los topics que corresponden a la configuración actual.
  ///
  /// Las llamadas se encadenan: cada una espera a que termine la anterior y
  /// recalcula los topics con la configuración vigente en ese momento.
  Future<void> aplicar(ConfigUsuario config) {
    _cola = _cola.then((_) async {
      try {
        await _sincronizar(config);
      } catch (error) {
        debugPrint('No se pudieron aplicar los avisos: $error');
      }
    });
    return _cola;
  }

  Future<void> _sincronizar(ConfigUsuario config) async {
    if (!_listo) return;

    final deseados = topicsPara(config);
    final messaging = FirebaseMessaging.instance;

    for (final topic in deseados.difference(_suscritos)) {
      try {
        await messaging.subscribeToTopic(topic);
        _suscritos.add(topic);
      } catch (error) {
        debugPrint('No se pudo suscribir a $topic: $error');
      }
    }

    for (final topic in {..._suscritos, ..._porLimpiar}.difference(deseados)) {
      try {
        await messaging.unsubscribeFromTopic(topic);
        _suscritos.remove(topic);
        _porLimpiar.remove(topic);
      } catch (error) {
        debugPrint('No se pudo dar de baja de $topic: $error');
      }
    }

    estado = _suscritos.isEmpty ? 'sin avisos' : _suscritos.join(', ');
  }
}
