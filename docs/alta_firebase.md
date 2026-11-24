# Alta de Firebase, paso a paso

> Guía para crear el proyecto y **probar el envío real** de avisos. No contiene ninguna
> credencial: la clave se genera en el paso 3 y **nunca** entra en el repositorio (**RNF‑16**).

## 0. Qué hace falta

- Una **cuenta de Google** (idealmente del equipo; si no, la de quien lo cree).
- Nada más: **FCM es gratis** y no pide tarjeta.

> **Decisión pendiente (equipo):** el *package* de la app. Hoy es el de fábrica de Flutter,
> `com.example.frontend`. Ese nombre **se queda pegado** a la app en Firebase (y `com.example.*`
> no se puede publicar en Play). Solo importa **antes del paso 5**; para probar el envío (pasos 1–4)
> da igual.

## 1. Crear el proyecto (~5 min)

1. Entrar en <https://console.firebase.google.com/>.
2. **Crear un proyecto** (o *Añadir proyecto*).
3. Nombre: **`sismo-roa`**. La consola propondrá un **ID** (p. ej. `sismo-roa-1a2b3`):
   ese ID es **definitivo**, apuntadlo.
4. Google Analytics: **se puede desactivar** (no lo usamos).
5. **Crear proyecto** y esperar.

## 2. Dar acceso al equipo (~2 min)

Configuración del proyecto (⚙️) → **Usuarios y permisos** → *Añadir usuario*.

- Meter a **1 o 2 compañeros como Propietarios**.
- Por qué: si el proyecto cuelga de una sola cuenta, esa cuenta es un punto único de fallo.
  Y así nadie puede decir que el proyecto "es de uno".

## 3. La credencial del servidor (~3 min) — **ES SECRETA**

La cuenta de servicio **ya existe**: se crea sola con el proyecto, no hay que crearla a mano.
Lo único que se genera es su **clave privada**:

1. En la consola, abrir el proyecto.
2. Arriba a la izquierda, junto a *Descripción general del proyecto*, pulsar el **engranaje ⚙️**.
3. **Configuración del proyecto** (en inglés, *Project settings*).
4. Pestaña **Cuentas de servicio** (*Service accounts*).
5. En la tarjeta *SDK de administrador de Firebase*, botón **Generar nueva clave privada**
   (*Generate new private key*).
6. Sale un aviso de que la clave hay que guardarla bien → **Generar clave**.
7. Se descarga un `.json` a la carpeta de descargas.

> **Si esa pestaña no aparece** (a veces la consola cambia), vía Google Cloud:
> <https://console.cloud.google.com> → seleccionar el proyecto → **IAM y administración** →
> **Cuentas de servicio** → la que empieza por `firebase-adminsdk-…` → menú **⋮** →
> **Administrar claves** → **Agregar clave** → **Crear clave nueva** → **JSON** → **Crear**.

Ese fichero **es una contraseña con poderes de administrador**. Tratarlo como tal:

```bash
mkdir -p ~/.config/sismo
mv ~/Descargas/*.json ~/.config/sismo/service-account.json
chmod 600 ~/.config/sismo/service-account.json
```

- **Nunca** al repositorio (`.gitignore` ya cubre `.env`, pero no el JSON: guardadlo fuera).
- **Nunca** por el chat ni por correo.
- Si se filtra: se revoca en esa misma pantalla y se genera otra.

Comprobar que es el fichero correcto **sin enseñar la clave privada**:

```bash
grep -o '"project_id": "[^"]*"'   ~/.config/sismo/service-account.json
grep -o '"client_email": "[^"]*"' ~/.config/sismo/service-account.json
grep -o '"type": "[^"]*"'         ~/.config/sismo/service-account.json
```

Debe decir `"type": "service_account"`, el `project_id` **igual** al `FIREBASE_PROJECT_ID`
del `.env` y un `client_email` terminado en `…@<proyecto>.iam.gserviceaccount.com`.
**No imprimir el fichero entero**: contiene la clave privada.

## 4. Probarlo (~2 min)

Crear `src/backend/.env` (plantilla en `.env.example`):

```
FIREBASE_PROJECT_ID=sismo-roa
GOOGLE_APPLICATION_CREDENTIALS=/home/jd/.config/sismo/service-account.json
```

Instalar las dependencias en un entorno virtual del backend (una sola vez):

```bash
cd src/backend
python3 -m venv .venv
./.venv/bin/pip install -r requirements.txt
```

Y lanzar:

```bash
cd src/backend
./.venv/bin/python scripts/probar_fcm.py            # enseña el mensaje, no envía
./.venv/bin/python scripts/probar_fcm.py --enviar   # envía de verdad a FCM
./.venv/bin/python scripts/probar_fcm.py --enviar --roa   # con el último del ROA
```

**Si funciona**, aparece algo así:

```
Enviando a FCM del proyecto 'sismo-roa-1a2b3'...
  OK -> projects/sismo-roa-1a2b3/messages/1234567890
```

Eso significa que **las credenciales, la URL y el formato del mensaje son correctos**.
Que **nadie reciba la notificación es lo esperado**: todavía no hay ningún móvil suscrito a
esos *topics*. Para verla de verdad hace falta el paso 5 (y que la app se suscriba).

## 5. Registrar la app Android (cuando el frontend lo necesite)

Configuración del proyecto → **Tus apps** → icono **Android**.

- **Nombre del paquete**: el `applicationId` de `src/frontend/android/app/build.gradle.kts`.
- Descargar **`google-services.json`** → colocarlo en `src/frontend/android/app/`.
- **Esto NO es secreto** (es configuración pública): se puede subir al repo.

Después, en el frontend: `firebase_core` + `firebase_messaging`, permiso `POST_NOTIFICATIONS`
(Android 13+) y `subscribeToTopic('mg_mayor_2')` / `subscribeToTopic('zona_148_-17')`.

## 6. Si el envío falla

- **`403 PERMISSION_DENIED`** → activar *Firebase Cloud Messaging API* en la consola de Google
  Cloud del proyecto (APIs y servicios → Biblioteca).
- **`404`** → el `FIREBASE_PROJECT_ID` del `.env` no coincide con el ID real del proyecto.
- **Error al leer el JSON** → ruta mal en `GOOGLE_APPLICATION_CREDENTIALS`.

## 7. Lo que NO hay que hacer

- No commitear la **clave de servicio** (el JSON del paso 3).
- No cambiar el *package* después de registrar la app en el paso 5.
- No activar facturación: no hace falta.
