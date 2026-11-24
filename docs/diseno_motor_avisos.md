# Diseño: motor de avisos (GestorAlertas) y control de repetición (RF‑20)

> **Estado: diseño, sin implementar.** Para revisar en equipo antes de escribir código.
> Cubre **RF‑16** (que llegue el aviso) y **RF‑20** (no repetirlo). No cubre RF‑17/RF‑18
> (configuración del usuario), que vive en el móvil.

## 1. El problema

Hoy tenemos las piezas sueltas, pero **nada las conecta**:

```
parser_json.py    JSON del ROA  →  Terremoto        ✅ probado
topic_router.py   Terremoto     →  topics/condición ✅ probado
fcm.py            condición     →  mensaje enviado  ✅ probado (con enviador falso)

nadie llama a avisar_de  ←  EL HUECO
```

Verificado con `grep`: `avisar_de` solo aparece en su propio fichero y en los tests.
**Aunque tengamos credenciales de Firebase mañana, hoy no habría nada que disparase un aviso.**

## 2. Qué dice el modelo oficial (literal)

- **GestorAlertas** — «Detecta terremotos nuevos o revisados **comparando `ultimaModificacion`**,
  decide con `ConfigUsuario` si deben avisar y crea las notificaciones. Evita repetir el aviso
  salvo **cambio apreciable de magnitud** (RF‑16, RF‑17, RF‑20).»
- **GestorNotifs** — «Entrega las notificaciones al servicio de notificaciones (RF‑16, RF‑18).»
- **RF‑20** — «Si después se revisa el terremoto, no se vuelve a avisar, salvo que la magnitud
  cambie de forma apreciable.» **Prioridad: deseable** (no imprescindible).
- **§9.1 del análisis** — «Un topic por magnitud no cubre» la zona ni el radio (RF‑17); la
  arquitectura de avisos debe tenerlo en cuenta. *(Nuestra rejilla de zonas + condiciones lo cubre.)*

## 3. Decisiones de diseño

### 3.1 Sondear, no esperar
El servicio del ROA **no avisa a nadie**: no hay webhook ni suscripción. Por tanto el motor
**pregunta periódicamente** (sondeo).

Desde el **24/11** el servicio expone la **lista de los últimos 7 días** (`/api/ultimos`, alias
`/api/eventos`), así que el sondeo ya no se limita al último evento. La Sección de Geofísica pide
**no consultar más de una vez por minuto** (RNF‑09) y ofrece **ETag**: si se manda
`If-None-Match` y nada ha cambiado, responde **304 sin cuerpo**. Sondear cada 60 s sale casi gratis.

### 3.2 Separar *decidir* de *entregar*
El modelo oficial ya tiene dos clases y nosotros hoy las tenemos fundidas en `avisar_de`:

- **GestorAlertas** → decide: ¿es nuevo? ¿está revisado? ¿merece aviso?
- **GestorNotifs** → entrega: construye el mensaje y lo manda a FCM.

### 3.3 El registro de «ya avisado» es del servidor
`RegistroTerremotos` del modelo **es del móvil** (caché de la lista + `fechaUltimaDescarga`, RD‑06),
así que no nos sirve. Necesitamos un registro **propio del servidor**: una interfaz
`RegistroAvisos`, con implementación **en memoria** para desarrollo/pruebas y la **BD de Carlos**
para producción.

### 3.4 El servidor no conoce `ConfigUsuario`
El modelo dice que las preferencias están «guardadas **en el móvil**» (RF‑04, RF‑17, RF‑18).
Consecuencia clara: **el filtrado por usuario no lo hace el servidor, lo hace FCM** con los
topics a los que cada dispositivo está suscrito. El servidor solo decide *a qué condición
de topics* mandar. Esto justifica toda la arquitectura de conditions.

### 3.5 «Nuevo» y «revisado» se miden con `ultimaModificacion`
No basta con comparar el identificador (eso lo dice el modelo explícitamente):

| Situación | Criterio |
|---|---|
| **Nuevo** | `identificador` que no está en el registro |
| **Revisado** | mismo `identificador` y `ultimaModificacion` **mayor** que la registrada |
| **Repetido** | mismo `identificador` y `ultimaModificacion` igual → **no se avisa** |

Y aun estando revisado, **solo se reavisa si la magnitud cambia de forma apreciable**
(`DELTA_MAGNITUD_APRECIABLE`, a definir — ver §7).

El ROA lo confirma **por escrito** en la descripción de sus campos: *«`updated`: si cambia, el
terremoto se ha revisado o corregido… No se vuelve a avisar salvo que la magnitud cambie de forma
apreciable (RF‑20)»*. O sea: nuestro criterio no es una interpretación nuestra, es el suyo.

### 3.6 Dónde corre el bucle
Dentro del proceso del backend (tarea de fondo al arrancar, `lifespan` de FastAPI), y
**en una sola instancia**. Con varios *workers* habría varios sondeos → **avisos duplicados**.

### 3.7 Si el servicio falla, no se avisa y no se rompe
`503` (servicio *stale*), timeout o JSON inválido → se anota y se reintenta en el siguiente
ciclo. **Nunca se inventa ni se deduce un terremoto.**

## 4. Arquitectura (puertos y adaptadores)

```
FuenteTerremotos ──JSON──► ParserJSON ──Terremoto──► GestorAlertas ──► GestorNotifs ──► EnviadorFCM
                                                          │
                                                          ▼
                                                   RegistroAvisos
```

### Puertos (firmas, sin implementación)

```python
class FuenteTerremotos(Protocol):
    """De dónde sale el JSON. HTTP contra el ROA en producción; un doble en pruebas."""
    def obtener_ultimo(self) -> dict | None: ...

class RegistroAvisos(Protocol):
    """Qué se ha avisado ya. En memoria para pruebas; BD en producción."""
    def buscar(self, identificador: str) -> AvisoRegistrado | None: ...
    def registrar(self, terremoto: Terremoto) -> None: ...

@dataclass(frozen=True)
class AvisoRegistrado:
    identificador: str
    magnitud: float
    ultimaModificacion: datetime | None

class GestorAlertas:
    def __init__(self, fuente, parser, registro, notificador, *, delta_apreciable: float): ...
    def ciclo(self) -> ResultadoCiclo: ...
```

`ResultadoCiclo` responde **qué pasó** en cada vuelta (`sin_terremoto`, `repetido`,
`avisado`, `fallo_fuente`): sirve para los tests y para los logs, y evita tener que adivinar
por qué no llegó un aviso.

## 5. Flujo con el evento real

| Vuelta | Lo que llega | Registro | Decisión |
|---|---|---|---|
| 1 | `roa2026whof`, M2.0, `updated 04:58` | no existe | **NUEVO → avisa** (1 mensaje) |
| 2 | igual | M2.0, `04:58` | **REPETIDO → no avisa** |
| 3 | revisado: M3.4, `updated 06:10` | M2.0, `04:58` | `updated` mayor y Δ=1.4 → **REAVISA** |
| 4 | revisado: M2.1, `updated 07:00` | M3.4, `06:10` | Δ=1.3 pero **baja** la magnitud → *(decisión §7)* |

## 6. Casos de prueba previstos

- Primer evento → avisa una sola vez.
- Mismo evento dos veces → no reavisa.
- Revisión con subida de magnitud por encima del umbral → reavisa.
- Revisión con cambio por debajo del umbral → no reavisa.
- Servicio devuelve 503 / timeout / JSON roto → no avisa, no lanza excepción.
- Servicio devuelve el mismo evento pero con `updated` más nuevo y misma magnitud → no reavisa.
- Registro vacío al arrancar y evento ya viejo → *(decisión §7)*.

## 7. Preguntas abiertas (para el equipo / ROA)

1. **¿Cuánto es «apreciable»?** Propongo **±0,2** de magnitud, configurable. RF‑20 es *deseable*,
   así que un valor razonable y documentado es suficiente.
2. **¿Reavisar si la magnitud *baja*?** (pasa al revisar: 3.4 → 2.1). Propongo **sí reavisar
   cualquiera de los dos sentidos**: el dato ha cambiado y el usuario merece saberlo.
3. ~~¿Cada cuánto se sondea?~~ **Resuelto por el ROA**: no más de una vez por minuto (RNF‑09).
   Se sondea cada **60 s**, aprovechando el ETag (304 si nada ha cambiado).
4. **¿Se avisa de eventos `automatic` o se espera a `manual`?** Avisar de un automático que
   luego se corrige es justo lo que RF‑20 intenta paliar.
5. **Al arrancar en frío**: ¿se avisa del último terremoto si no lo tenemos registrado?
   Propongo **no avisar** de nada anterior a `X` horas (evita el aviso «retroactivo» al desplegar).
6. **¿Quién implementa el `RegistroAvisos` real?** (BD de Carlos: 2 métodos).

## 8. Plan de implementación (por pasos, sin código aún)

1. Puertos + `GestorAlertas` + registro en memoria + **tests** (todo con dobles, sin red).
2. Adaptador `FuenteTerremotosHttp` contra la URL del ROA *(sin tocar `earthquake_fetcher.py`,
   que es de otro compañero y él mismo dijo que lo completa)*.
3. `RegistroAvisos` sobre la BD de Carlos (cuando exista el esquema).
4. Enganche en FastAPI (`lifespan`) + logs de cada ciclo.
5. Cuando lleguen las credenciales: cambiar el enviador a `EnviadorFCMHttp` y probar de verdad.

## 9. Riesgos (importante)

- **✅ Resuelto (24/11): ya hay lista.** `/api/ultimos` devuelve los últimos **7 días**, del más
  reciente al más antiguo, así que el motor avisa de **todos** los eventos y no solo del último.
  Los riesgos que quedan son otros dos:
  - **Ventana de 7 días**: lo más antiguo que eso desaparece del servicio. No afecta a los avisos
    (se sondea cada minuto), pero sí a cualquier proceso que esté caído más de una semana.
  - **Caída larga**: si el sondeo falla más de 7 días, ese hueco no se puede recuperar del
    servicio (solo de la base de 2026 que el ROA tiene prometida).
- **Duplicados** si se despliegan varios *workers*. Un solo bucle.
- **Reavisos tras un reinicio** si el registro no es persistente.
- **FCM no es idempotente**: dos envíos = dos notificaciones en el móvil. El control tiene que
  estar **antes** del envío.
