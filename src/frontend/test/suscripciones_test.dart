import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/notifications/suscripciones.dart';

void main() {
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
