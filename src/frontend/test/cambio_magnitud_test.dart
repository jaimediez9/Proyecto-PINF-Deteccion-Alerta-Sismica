import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/resources/notifications/servicio_avisos.dart';
import 'package:frontend/resources/notifications/suscripciones.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<String> altas;
  late Set<String> enFirebase;
  late ServicioAvisos avisos;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    altas = [];
    enFirebase = {};
    const red = Duration(milliseconds: 60);
    avisos = ServicioAvisos.dePrueba(SincronizadorTopics(
      alta: (t) async {
        await Future<void>.delayed(red);
        altas.add(t);
        enFirebase.add(t);
      },
      baja: (t) async {
        await Future<void>.delayed(red);
        enFirebase.remove(t);
      },
    ));
  });

  test('al arrastrar el slider solo se suscribe al nivel en que se suelta', () async {
    final config = ConfigUsuario();
    late Future<void> fin;
    for (final m in [3.0, 2.0, 1.0, 2.0, 3.0, 2.0]) {
      config.magAvisos = m;
      fin = avisos.aplicar(config);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    await fin;

    expect(altas, ['mg_mayor_2']);
    expect(enFirebase, {'mg_mayor_2'});
  });

  test('cambiar mientras Firebase responde deja solo el último nivel', () async {
    final config = ConfigUsuario()..magAvisos = 1.0;
    avisos.aplicar(config);
    await Future<void>.delayed(const Duration(milliseconds: 500)); // a medias
    config.magAvisos = 3.0;
    await avisos.aplicar(config);

    expect(enFirebase, {'mg_mayor_3'});
    expect(avisos.suscritos, {'mg_mayor_3'});
  });

  test('avisa a la pantalla al empezar y cuando ya está aplicado', () async {
    final vistos = <String>[];
    avisos.alCambiar = () =>
        vistos.add(avisos.aplicando ? 'aplicando' : avisos.suscritos.join(','));
    await avisos.aplicar(ConfigUsuario()..magAvisos = 2.0);

    expect(vistos, ['aplicando', 'mg_mayor_2']);
  });
}
