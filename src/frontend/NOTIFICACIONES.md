# Notificaciones: comprobaciones que cuestan horas

Notas de la primera prueba real de avisos, para no repetir el camino.

## 1. En primer plano no se muestra nada

Si la app está abierta, FCM entrega el mensaje a la app y **no lo pinta en la
bandeja**. Solo entra en `onMessage`, que ahora mismo únicamente escribe en el
log. No es un fallo: es cómo funciona Android.

Para probar un aviso de verdad: **pulsa Home** y dispara el push después.

## 2. MIUI bloquea los push de fondo

En un Xiaomi/Redmi hay que hacer dos cosas o las notificaciones no llegan
nunca, aunque el móvil esté suscrito y la app funcione:

- Ajustes → Apps → SISMO → **Ahorro de batería → Sin restricciones**
- Ajustes → Apps → SISMO → **Autoarranque activado**

Esto fue lo que impedía que llegara el aviso en la primera prueba.

## 3. El umbral de magnitud filtra de verdad

`mg_mayor_N` significa "avisadme de magnitud ≥ N". Un M2.9 **no** se envía a
quien esté suscrito a `mg_mayor_3`. Si pruebas con un sismo pequeño, baja el
umbral en Ajustes o dispara a los tres niveles.

## 4. El backend y el Worker deben mandar la misma condición

La app solo se suscribe a topics de magnitud. Si el emisor usa condiciones que
exigen además un topic de zona (`'zona_i_j' in topics`), **ningún móvil las
cumple y el aviso se pierde en silencio**: FCM responde 200 igualmente.

## Cómo comprobar la suscripción del móvil

Ajustes → Avisos. Bajo el interruptor pone el estado:

- `Suscrito: mg_mayor_1` → correcto
- `Suscrito: ninguno` → no hay topic activo
- `error: ...` / `permiso denied` → Firebase no arrancó o falta el permiso

Ojo: ese texto muestra el permiso solo cuando Firebase **no** está listo. Si
dice "Suscrito", la suscripción es correcta pero no informa del permiso.
