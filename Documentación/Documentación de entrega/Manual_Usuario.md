# SISMO · Manual de usuario

Aplicación móvil de información sísmica del Real Observatorio de la Armada (ROA). Versión 1.0 · Grupo G5, PINF 2026.

SISMO muestra los terremotos registrados por la red del ROA y te avisa cuando se publica uno nuevo, aunque la aplicación esté cerrada.

> **SISMO no es una alerta temprana.** Informa de terremotos que ya han ocurrido. Los datos pueden ser provisionales y no sustituyen a las indicaciones de Protección Civil ni del 112.

## 1. Instalar la aplicación

Necesitas un móvil con Android 7 o posterior y conexión a internet.

1. Copia al móvil el archivo APK que te haya dado el equipo o el ROA y ábrelo.
2. Si Android lo pide, permite instalar aplicaciones de esa procedencia.
3. Pulsa **Instalar** y abre **SISMO**.
4. Cuando pregunte si puede enviarte notificaciones, acepta. Sin ese permiso no verás los avisos.
5. Lee el aviso legal y pulsa **Entendido y acepto**. Solo sale la primera vez.

![Aviso legal de la primera apertura](imagenes/aviso_legal.png)

## 2. Ver los terremotos

La pantalla principal muestra los terremotos del más reciente al más antiguo. De cada uno verás la magnitud, la zona, la profundidad, la fecha y la hora.

- **Color de la magnitud:** verde, menos de 3; amarillo, de 3 a 4; naranja, de 4 a 5; rojo, 5 o más.
- **Provisional:** la localización es automática y ningún sismólogo la ha revisado todavía. Puede cambiar.
- **Actualizar:** desliza la lista hacia abajo. Arriba a la derecha pone la hora de la última descarga.
- **Hora:** elige **Local** (hora de España) o **UTC**.

Para acotar la lista, elige **24 h**, **7 días** o **30 días**. El icono de la derecha abre más filtros: magnitud mínima y zona. **Restablecer** quita esos dos filtros.

> En esta versión la aplicación descarga los últimos 7 días, así que «30 días» no muestra terremotos más antiguos.

![Lista de terremotos](imagenes/lista.png)
![Filtros de magnitud y zona](imagenes/filtros.png)

## 3. Consultar un terremoto

Pulsa un terremoto de la lista para abrir su ficha: hora local y UTC, coordenadas, profundidad, tipo de magnitud, zona, estado de revisión e identificador.

- **Ampliar mapa** abre el mapa general.
- **Compartir** envía un resumen por WhatsApp, correo u otra aplicación.
- **¿Lo has sentido?** abre un cuestionario de tres preguntas. **En esta versión es una simulación: las respuestas no se envían al ROA.**
- Si has activado tu ubicación, verás a qué distancia estás del epicentro.

![Ficha de un terremoto](imagenes/ficha.png)

## 4. Usar el mapa

Pulsa **Mapa** en la pantalla principal. Pellizca para acercar o alejar, o usa los botones **+** y **−**.

- **Tamaño del círculo:** cuanto mayor, más magnitud.
- **Color:** cuanto más oscuro, más reciente.
- **Borde discontinuo:** localización provisional.
- **Periodo:** el mapa tiene el suyo, independiente del de la lista.
- **Estaciones** y **Límites** muestran u ocultan las estaciones sísmicas y las fronteras. Las posiciones de las estaciones son de demostración.
- El icono de arriba a la derecha abre la leyenda; el de abajo, tu ubicación.

Pulsa un círculo para ver el terremoto y después **Ver ficha completa**.

![Mapa con la leyenda abierta](imagenes/mapa_leyenda.png)
![Terremoto elegido en el mapa](imagenes/mapa_terremoto.png)

## 5. Configurar los avisos

Abre el menú, arriba a la derecha, y entra en **Ajustes**. Los cambios se guardan solos.

1. Activa **Recibir avisos**.
2. Elige si los quieres **Con sonido**. Sin sonido, el aviso aparece en la bandeja en silencio.
3. Mueve la barra hasta la magnitud mínima: 1, 2 o 3.
4. En **Avisar de terremotos en**, elige toda la zona del ROA o una zona concreta.

Al llegar un aviso verás la magnitud, la zona y la hora UTC. **Púlsalo para abrir la ficha.** Si el ROA corrige la magnitud de forma apreciable, recibirás otro aviso.

> Las zonas van por nombre exacto: «Portugal» no incluye «Sur de Portugal». Si dudas, elige toda la zona del ROA.

> Con la aplicación abierta en pantalla, el aviso no aparece en la bandeja. Desliza la lista para actualizarla.

![Menú](imagenes/menu.png)
![Ajustes de los avisos](imagenes/ajustes_avisos.png)

## 6. Otros ajustes

- **Zona de la lista:** filtra lo que ves en la lista. No cambia los avisos.
- **Formato:** horas en UTC y distancias en kilómetros o millas.
- **Apariencia:** tema claro, oscuro o el del sistema.
- **Usar mi ubicación:** opcional. Te sitúa en el mapa y calcula distancias. No sale del móvil.
- **Servidor** y **Demostración** son para las pruebas del equipo. No los cambies.

En el menú tienes también información sobre el ROA, consejos para antes, durante y después de un terremoto, un glosario y la política de privacidad.

![Resto de ajustes](imagenes/ajustes_resto.png)

## 7. Sin conexión

Si no hay red o el servicio del ROA no responde, verás los últimos datos descargados con una franja amarilla que indica de cuándo son. Pueden no estar al día.

![Aviso de datos no actualizados](imagenes/sin_conexion.png)

## 8. Si algo no funciona

| Problema | Qué hacer |
|---|---|
| No llegan avisos | Comprueba que **Recibir avisos** está activado y que Android permite las notificaciones de SISMO. Prueba con magnitud 1 y toda la zona del ROA. |
| No llegan con la aplicación cerrada en un Xiaomi o Redmi | En los ajustes del móvil, entra en Aplicaciones → SISMO, quita la restricción de batería y activa el autoarranque. |
| El aviso llega sin sonido | Activa **Con sonido** y revisa el volumen y el modo «No molestar». |
| La lista sale vacía | Amplía el periodo y quita los filtros con **Restablecer**. |
| No aparece la distancia | Activa **Usar mi ubicación** y acepta el permiso. |
| Aparece la franja amarilla | Revisa tu conexión y desliza la lista hacia abajo. Si sigue, el servicio del ROA no responde. |
