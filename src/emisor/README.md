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
2. Compara con el estado guardado en KV:
   - evento nuevo → aviso;
   - evento ya visto con la magnitud corregida ≥ 0,2 → reaviso (RF-20).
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
- KV: 100.000 lecturas y 1.000 escrituras al día. Aquí se escribe **una vez
  por minuto como máximo**, y solo si hay algo nuevo; en la práctica son unas
  pocas decenas al día.

## Prueba local

No hace falta cuenta ni desplegar nada:

```bash
node prueba_local.mjs
```

Simula el ROA, el token de Google y FCM, y comprueba la lógica de avisos: que
no repita, que reavise con +0,2 de magnitud, que no avise de eventos viejos y
que las condiciones por magnitud salgan bien.
