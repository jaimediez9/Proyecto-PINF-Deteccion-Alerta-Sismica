# Emisor de avisos (Cloudflare Worker)

Servicio mínimo que **solo** manda notificaciones. No sirve datos: la app pide
los terremotos directamente al ROA y los guarda en el móvil.

## Por qué existe

Firmar un push de Firebase exige la clave de servicio del proyecto. Esa clave
permite mandar avisos a **todos** los móviles, así que no puede ir dentro del
APK: cualquiera la extraería y podría enviar un aviso falso. Por eso vive aquí,
en un Worker que se ejecuta cada minuto en la nube de Cloudflare.

## Qué hace cada minuto

1. `GET http://alertes.roa.es:20000/api/ultimos?dias=1` (una consulta, RNF-09).
   Se usa el nombre y no la IP porque Cloudflare no permite que un Worker pida
   una IP pelada (devuelve el error 1003).
2. Compara con el estado guardado en KV (`id → { magnitud, updated }`):
   - evento nuevo → aviso;
   - evento ya visto **revisado por el ROA** (`updated` más reciente) y con la
     magnitud corregida ≥ 0,2 → reaviso (RF-20). Es la misma regla que
     `logica._merece_reaviso` del backend: sin `updated` nuevo no hay reaviso,
     para no avisar dos veces si la magnitud oscila al refrescar.
3. Ignora eventos de más de 3 horas (evita ráfagas si el Worker estuvo caído).
4. Publica por `condition` en los topics `mg_mayor_N` de Firebase.

La primera ejecución solo apunta el histórico: no avisa de los 20 terremotos
que ya había.

## Estado actual

Desplegado y funcionando en la cuenta de Cloudflare del equipo:

```
https://sismo-emisor.sismo-g5.workers.dev
cron: * * * * *   (cada minuto)
```

Comprobado: arranca, apunta el histórico sin avisar, detecta eventos nuevos y
el envío real a Firebase funciona (`enviados: ["roa2026xvxm"]`).

## Puesta en marcha (una vez)

Necesitas una cuenta de Cloudflare (gratis, solo correo).

```bash
cd src/emisor
npx wrangler login                                   # abre el navegador
npx wrangler kv namespace create ESTADO              # copia el id que imprime
# pega ese id en wrangler.toml, en [[kv_namespaces]] -> id

# La clave de servicio, tal cual está en el fichero JSON:
npx wrangler secret put CUENTA_SERVICIO              # pega el contenido entero

# Una contraseña cualquiera para poder lanzarlo a mano:
npx wrangler secret put CLAVE_PRUEBA

npx wrangler deploy
```

## Comprobar que funciona

```bash
# Modo seco: no envía nada, solo dice qué haría
curl "https://sismo-emisor.TU-CUENTA.workers.dev/?clave=LA-CLAVE&enviar=false"

# Ver los logs en vivo
npx wrangler tail
```

## Límites del plan gratuito

- 100.000 peticiones/día (aquí son ~1.440, una por minuto).
- Cron: hasta 5 disparadores por cuenta, frecuencia mínima 1 minuto.
- KV: 100.000 lecturas y **1.000 escrituras** al día. El cron corre 1.440
  veces, así que ninguna pasada rutinaria escribe: `estado` solo se escribe
  cuando cambia de verdad (evento nuevo o magnitud corregida) y `ultimo`
  (diagnóstico) como mucho cada 15 minutos, salvo cuando sale un aviso, que se
  anota al momento.

  Medido con una simulación de un día completo: **14 escrituras** en un día
  normal y **96** con el ROA caído las 24 h.

  > Cuidado con esto: `antes` ya es un string; compararlo con
  > `JSON.stringify(antes)` lo vuelve a escapar y da distinto siempre, lo que
  > hacía escribir `estado` en cada pasada (1.440/día, por encima del cupo).
  > El panel de Cloudflare lo mostraba como límite del plan gratuito superado.

## Prueba local

No hace falta cuenta ni desplegar nada:

```bash
node prueba_local.mjs
```

Simula el ROA, el token de Google y FCM, y comprueba la lógica de avisos: que
no repita, que reavise con +0,2 de magnitud, que no avise de eventos viejos y
que las condiciones por magnitud salgan bien.

```bash
node simula_cuota.mjs
```

Recorre 1.440 pasadas (un día de cron) con el ROA normal y con el ROA caído, y
cuenta las escrituras en KV. Sale con error si se pasa de las 1.000 diarias.
