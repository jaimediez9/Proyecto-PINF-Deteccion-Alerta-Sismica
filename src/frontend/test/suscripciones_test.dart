import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/notifications/suscripciones.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('avisos por zona (RF-17)', () {
    // Los mismos ejemplos que src/emisor/prueba_local.mjs.
    test('el código de zona coincide con el del emisor', () {
      expect(codigoZona('Golfo de Cádiz'), 'golfo.20de.20c.c3.a1diz');
      expect(codigoZona('Atarfe (Granada)'), 'atarfe.20.28granada.29');
      expect(codigoZona(" D'Or_x "), 'd.27or.5fx');
    });

    test('con zona elegida, solo el topic de esa zona', () {
      final c = ConfigUsuario()
        ..magAvisos = 2.0
        ..zonaAvisos = 'Golfo de Cádiz';
      expect(topicsPara(c), {'mg_mayor_2_z_golfo.20de.20c.c3.a1diz'});
      c.sonido = false;
      expect(topicsPara(c), {'mg_mayor_2_z_golfo.20de.20c.c3.a1diz_silencio'});
    });

    test('Firebase admite el nombre de todas las zonas habituales', () {
      final valido = RegExp(r'^[a-zA-Z0-9\-_.~%]{1,900}$');
      for (final z in zonasHabituales) {
        expect(topicsPara(ConfigUsuario()..zonaAvisos = z).single, matches(valido));
      }
    });

    test('la zona se guarda, y se puede volver a toda la zona', () {
      final c = ConfigUsuario()
        ..cargarDesdeJson((ConfigUsuario()..zonaAvisos = 'Portugal').toJson());
      expect(c.zonaAvisos, 'Portugal');
      c.cargarDesdeJson(ConfigUsuario().toJson());
      expect(c.zonaAvisos, isNull);
    });
  });

  group('SincronizadorTopics', () {
    late Set<String> firebase; // lo que Firebase recuerda, sobrevive a la app
    late bool hayRed;
    SincronizadorTopics arrancar() => SincronizadorTopics(
          alta: (t) async => hayRed ? firebase.add(t) : throw Exception('sin red'),
          baja: (t) async => hayRed ? firebase.remove(t) : throw Exception('sin red'),
        );
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      firebase = {};
      hayRed = true;
    });

    test('al cambiar de zona se deja la anterior', () async {
      final s = arrancar();
      await s.sincronizar({'mg_mayor_2_z_a'});
      await s.sincronizar({'mg_mayor_2_z_b'});
      expect(firebase, {'mg_mayor_2_z_b'});
    });

    test('si la baja falla y se cierra la app, se limpia al volver', () async {
      await arrancar().sincronizar({'mg_mayor_2_z_a'});
      final s = arrancar();
      hayRed = false;
      await s.sincronizar({'mg_mayor_2_z_b'});
      expect(firebase, {'mg_mayor_2_z_a'});
      hayRed = true;
      await arrancar().sincronizar({'mg_mayor_2_z_b'});
      expect(firebase, {'mg_mayor_2_z_b'});
    });

    test('limpia el topic que dejó la versión anterior de la app', () async {
      firebase = {'mg_mayor_3'};
      await arrancar().sincronizar({'mg_mayor_3_z_a'});
      expect(firebase, {'mg_mayor_3_z_a'});
    });
  });

  group('nivelPara', () {
    test('redondea hacia arriba: no avisa por debajo de lo pedido', () {
      expect(nivelPara(1.0), 1);
      expect(nivelPara(1.5), 2);
      expect(nivelPara(2.0), 2);
      expect(nivelPara(2.5), 3);
      expect(nivelPara(3.0), 3);
    });

    test('no baja del primer nivel ni sube del último', () {
      expect(nivelPara(0.0), 1);
      expect(nivelPara(-2.0), 1);
      expect(nivelPara(4.5), 3);
      expect(nivelPara(6.0), 3);
    });
  });

  group('topicsPara', () {
    test('con los avisos apagados no se suscribe a nada', () {
      final c = ConfigUsuario()..avisos = false;
      expect(topicsPara(c), isEmpty);
    });

    test('suscribe solo al nivel que corresponde al umbral', () {
      expect(topicsPara(ConfigUsuario()..magAvisos = 1.0), {'mg_mayor_1'});
      expect(topicsPara(ConfigUsuario()..magAvisos = 2.0), {'mg_mayor_2'});
      expect(topicsPara(ConfigUsuario()..magAvisos = 3.0), {'mg_mayor_3'});
    });

    test('sin sonido usa el topic silencioso, y solo ese (RF-18)', () {
      final c = ConfigUsuario()
        ..magAvisos = 2.0
        ..sonido = false;
      expect(topicsPara(c), {'mg_mayor_2_silencio'});
      expect(todosLosTopics, containsAll(topicsPara(c)));
    });

    test('un umbral por encima del máximo sigue siendo el nivel 3', () {
      expect(topicsPara(ConfigUsuario()..magAvisos = 4.5), {'mg_mayor_3'});
    });

    test('un umbral con decimales no inventa un topic que no existe', () {
      expect(topicsPara(ConfigUsuario()..magAvisos = 2.5), {'mg_mayor_3'});
      expect(topicsPara(ConfigUsuario()..magAvisos = 1.5), {'mg_mayor_2'});
    });
  });
}
