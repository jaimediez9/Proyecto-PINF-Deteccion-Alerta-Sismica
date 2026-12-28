// CU-14, RF-27: los ajustes siguen igual al cerrar y volver a abrir la app.
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('los ajustes se recuperan en el siguiente arranque', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final antes = GestorApp();
    antes.cambiar(() => antes.config
      ..tema = TemaPreferido.oscuro
      ..horaUTC = true
      ..millas = true
      ..sonido = false
      ..magAvisos = 1.0
      ..zonaAvisos = 'Cabo de San Vicente');
    await antes.guardarPreferencias();

    SharedPreferences.resetStatic(); // se relee del almacén, como al reabrir
    final despues = GestorApp();
    await despues.cargarPreferencias();

    expect(despues.config.toJson(), antes.config.toJson());
    expect(despues.config.tema, TemaPreferido.oscuro);
  });
}
