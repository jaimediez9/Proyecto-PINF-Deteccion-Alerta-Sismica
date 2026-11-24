# Petición al ROA: cuenta y proyecto de Firebase para los avisos

> **Para qué sirve este documento:** describe, en lenguaje no técnico, qué necesitamos
> del ROA para poder enviar avisos push reales a la app. Se puede reenviar por correo
> tal cual.

## Resumen (para el correo)

> Para enviar los avisos push necesitamos un **proyecto de Firebase** a nombre del ROA.
> Firebase no tiene cuentas propias: el proyecto pertenece a una **cuenta de Google**.
> Por eso pedimos **una de estas dos cosas** (la primera es la que preferimos):
> **(1)** que el ROA cree el proyecto con una cuenta suya y nos añada como editores, o
> **(2)** que nos facilite una cuenta de Google institucional para crearlo nosotros.
> No hace falta servidor, ni tarjeta de crédito, ni datos personales de nadie:
> el envío de avisos es gratuito.

## Contexto

Los avisos se envían con **Firebase Cloud Messaging (FCM)**, el servicio de notificaciones
push de Google. La lógica de decisión de avisos ya está **programada y probada**
(`src/backend/app/services/`, ver `docs/propuesta_notificaciones_topics.md`); lo único que
falta es **un proyecto de Firebase real** contra el que enviar.

## Lo que necesitamos (por orden de preferencia)

### Opción 1 — El ROA crea el proyecto y nos añade como editores *(preferida)*

1. El ROA crea un proyecto de Firebase (nombre sugerido: **`sismo-roa`**) con una cuenta
   de Google suya.
2. Nos añade como **Editores** a las personas del equipo que lo necesiten.
3. Con ese permiso ya podemos registrar la app y generar la credencial del servidor.

**Ventaja:** el proyecto queda siempre en manos del ROA; nosotros solo somos invitados.
No hace falta crear ni ceder ninguna cuenta.

### Opción 2 — Nos facilitan una cuenta de Google institucional <- PREGUNTAR AL INFORMÁTICO

1. El ROA nos da una cuenta de Google (institucional o dedicada) con su contraseña.
2. Con ella creamos el proyecto y **añadimos al ROA como propietario**.
3. La contraseña la custodia el ROA; nosotros solo la usamos para el alta inicial.

**Ventaja:** el proyecto nace ya con el nombre institucional desde el primer día.

### Opción 3 — Solo si las dos anteriores no son posibles

Creamos el proyecto con una cuenta de correo del propio proyecto (equipo G5) y añadimos
al ROA como propietario. **Es la menos deseable**: el proyecto no nacería a nombre del ROA.

## Aclaración técnica: "cuenta" hay dos, y son cosas distintas

Conviene no confundirlas, porque una de ellas **no** es un buzón de correo:

| | Qué es | Para qué |
|---|---|---|
| **Cuenta de Google** | una cuenta normal de persona u organización | **ser dueña del proyecto** de Firebase |
| **Cuenta de servicio** | una credencial de máquina (un fichero `.json`) que se **genera dentro del proyecto** | que **el servidor** pueda enviar los avisos |

Es decir: **el servidor no necesita un correo**. Necesita una **cuenta de servicio**, que se
crea desde la consola del proyecto con un par de clics, y que **no se comparte ni se
publica**: es una clave, como una contraseña.

## Qué NO necesitamos

- **Ni servidores ni infraestructura**: FCM es un servicio de Google.
- **Ni tarjeta de crédito ni facturación**: el plan gratuito (Spark) cubre de sobra
  el envío de avisos. *(Si la organización tuviera una política que exija cuenta de
  facturación, nos lo tenéis que decir: es el único punto que podría complicarlo.)*
- **Ni datos personales de usuarios**: a Firebase solo viajan los datos del terremoto
  (magnitud, zona, hora) y el nombre del *topic* al que está suscrito el dispositivo.
  No se envía identificación de personas.
- **Ni dominio propio ni página web**: no usamos hosting.

## Datos que necesitamos que nos confirmen

1. ¿Tenéis **cuenta de Google institucional** (Google Workspace) o se usa otra cosa?
2. ¿Podéis **crear proyectos de Firebase** desde esa cuenta, o hay una política que lo
   impide (por ejemplo, que exija autorización del administrador)?
3. ¿Exige la organización **cuenta de facturación** para dar de alta un proyecto?
4. ¿Qué **nombre** queréis que tenga el proyecto? (sugerimos `sismo-roa`).
5. ¿A **quién** damos los permisos de edición (nombres y correos del equipo)?
6. ¿Quién será el **contacto técnico** del ROA para esta parte?

## Qué haremos nosotros

1. Registrar la app Android en el proyecto (necesitamos fijar antes el *package name*
   definitivo; hoy es el provisional `com.example.frontend`).
2. Integrar el cliente de notificaciones en la app y **suscribir** cada dispositivo a sus
   *topics* según la magnitud y la zona que elija el usuario.
3. Enviar los avisos desde el servidor.

## Seguridad de la credencial (importante)

La credencial del servidor (**cuenta de servicio**) es un secreto, igual que una
contraseña:

- **No se guarda en el repositorio de código** (requisito **RNF‑16** del pliego).
- Se entrega al programador del backend por un canal privado y se guarda fuera del repo.
- La custodia final debe quedar en el ROA: si hay que rotarla o revocarla, se hace desde
  la consola del proyecto en cualquier momento.
