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

      final permiso = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: config.sonido,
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

  /// Aplica los topics que corresponden a la configuración actual.
  Future<void> aplicar(ConfigUsuario config) async {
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

    for (final topic in _suscritos.difference(deseados)) {
      try {
        await messaging.unsubscribeFromTopic(topic);
        _suscritos.remove(topic);
      } catch (error) {
        debugPrint('No se pudo dar de baja de $topic: $error');
      }
    }

    estado = _suscritos.isEmpty ? 'sin avisos' : _suscritos.join(', ');
  }
}
