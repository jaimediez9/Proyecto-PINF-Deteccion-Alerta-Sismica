// Prueba local del emisor: simula el ROA, el token de Google y FCM.
// Verifica la lógica de avisos (nuevos, RF-20) y que el mensaje salga bien
// formado, sin tocar Firebase de verdad.
//
//   node prueba_local.mjs

import { readFileSync } from 'node:fs';
import { generateKeyPairSync } from 'node:crypto';
import { revisar, condicionTopics, codigoZona, cuerpoAviso } from './src/index.js';

// Firma de mentira: si hay una clave en CLAVE_PRUEBA_PEM (o en /tmp) se usa;
// si no, se genera una desechable en memoria. Así la prueba no depende de tener
// nada preparado.
function claveDePrueba() {
  const ruta = process.env.CLAVE_PRUEBA_PEM ?? '/tmp/clave_prueba.pem';
  try {
    return readFileSync(ruta, 'utf8');
  } catch {
    return generateKeyPairSync('rsa', {
      modulusLength: 2048,
      privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
      publicKeyEncoding: { type: 'spki', format: 'pem' },
    }).privateKey;
  }
}

const clave = claveDePrueba();

const almacen = new Map();
const env = {
  ESTADO: {
    async get(k, tipo) {
      const v = almacen.get(k);
      if (v === undefined) return null;
      return tipo === 'json' ? JSON.parse(v) : v;
    },
    async put(k, v) {
      almacen.set(k, v);
    },
  },
  CUENTA_SERVICIO: JSON.stringify({
    client_email: 'prueba@sismo-roa.iam.gserviceaccount.com',
    project_id: 'sismo-roa',
    private_key: clave,
  }),
  CLAVE_PRUEBA: 'secreta',
};

// --- estado del ROA simulado ------------------------------------------------
const haceMinutos = (m) => new Date(Date.now() - m * 60000).toISOString();
let eventosRoa = [
  { id: 'roa2026a', time: haceMinutos(30), lat: 36.5, lon: -7.6, depth: 10, mag: 2.2, mag_type: 'M', zona: 'Golfo de Cádiz', region: 'Gulf of Cadiz', revisado: false, updated: haceMinutos(25) },
  { id: 'roa2026b', time: haceMinutos(90), lat: 37.1, lon: -4.2, depth: 5, mag: 1.4, mag_type: 'M', zona: 'Andalucía oriental', region: 'Andalucia', revisado: true, updated: haceMinutos(80) },
];

// Se guardan solo los mensajes con sonido: hay uno por aviso, y los silenciosos
// van aparte para comprobar que siempre salen emparejados.
const enviados = [];
const silenciosos = [];
const porZona = [];
let fallaFcm = () => false;
globalThis.fetch = async (url, opciones = {}) => {
  const u = String(url);

  if (u.includes('alertes.roa.es')) {
    return Response.json({ generated: new Date().toISOString(), stale: false, n: eventosRoa.length, eventos: eventosRoa });
  }
  if (u.includes('oauth2.googleapis.com')) {
    return Response.json({ access_token: 'token_falso', expires_in: 3600 });
  }
  if (u.includes('fcm.googleapis.com')) {
    const mensaje = JSON.parse(opciones.body);
    const silencioso = mensaje.message.android.notification.channel_id === 'avisos_silencio';
    if (fallaFcm(silencioso)) return new Response('no disponible', { status: 503 });
    if (mensaje.message.condition.includes('_z_')) porZona.push(mensaje);
    else (silencioso ? silenciosos : enviados).push(mensaje);
    return Response.json({ name: 'projects/sismo-roa/messages/1' });
  }
  throw new Error(`fetch inesperado: ${u}`);
};

const comprobar = (nombre, condicion) => {
  console.log(`${condicion ? 'OK  ' : 'FALLO'} ${nombre}`);
  if (!condicion) process.exitCode = 1;
};

// 1. Primera ejecución: apunta el histórico, no avisa de nada.
let r = await revisar(env);
comprobar('arranque en frío no avisa', r.arranque === true && enviados.length === 0);

// 2. Terremoto nuevo -> un aviso.
eventosRoa = [
  ...eventosRoa,
  { id: 'roa2026c', time: haceMinutos(2), lat: 36.09, lon: -3.72, depth: 0, mag: 1.2, mag_type: 'M', zona: 'Mar de Alborán', region: 'Alboran Sea', revisado: false, updated: haceMinutos(1) },
];
r = await revisar(env);
comprobar('detecta el nuevo y envía uno', r.enviados.length === 1 && enviados.length === 1);
comprobar('el cuerpo es factual', enviados[0].message.notification.title === 'Terremoto registrado');
comprobar('lleva los datos del evento', enviados[0].message.data.id === 'roa2026c');
comprobar('M1.2 solo avisa a nivel 1', enviados[0].message.condition === "'mg_mayor_1' in topics");

// 3. Misma descarga -> no repite.
r = await revisar(env);
comprobar('no repite el aviso', r.enviados.length === 0 && enviados.length === 1);

// 4. Magnitud corregida en +0.3 -> reavisa (RF-20).
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, mag: 1.5, updated: haceMinutos(0) } : e));
r = await revisar(env);
comprobar('reavisa al corregir +0.3', r.enviados.length === 1 && enviados.length === 2);

// 5. Corrección pequeña (+0.1) -> no reavisa.
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, mag: 1.6 } : e));
r = await revisar(env);
comprobar('no reavisa por +0.1', r.enviados.length === 0 && enviados.length === 2);

// 6. Cambia la magnitud, pero el ROA no ha vuelto a tocar el evento -> no reavisa.
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, mag: 2.4 } : e));
r = await revisar(env);
comprobar('no reavisa si el ROA no revisó el evento', r.enviados.length === 0 && enviados.length === 2);

// 7. La misma corrección con `updated` más reciente -> sí reavisa (RF-20).
const updatedNuevo = new Date(Date.parse(eventosRoa.find((e) => e.id === 'roa2026c').updated) + 3_600_000).toISOString();
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026c' ? { ...e, updated: updatedNuevo } : e));
r = await revisar(env);
comprobar('reavisa si la corrección es posterior', r.enviados.length === 1 && enviados.length === 3);

// 8. Evento viejo que aparece de golpe -> no avisa (evita ráfagas atrasadas).
eventosRoa = [...eventosRoa, { id: 'roa2026viejo', time: haceMinutos(600), lat: 36, lon: -6, depth: 0, mag: 3.1, mag_type: 'M', zona: 'Cádiz', region: 'Cadiz', revisado: true, updated: haceMinutos(590) }];
r = await revisar(env);
comprobar('no avisa de un evento de hace 10 h', r.enviados.length === 0 && r.descartados.includes('roa2026viejo'));

// 9. Condiciones por magnitud.
comprobar('M0.4 no avisa a nadie', condicionTopics(0.4) === '');
comprobar('M2.9 avisa a niveles 1 y 2', condicionTopics(2.9) === "'mg_mayor_1' in topics || 'mg_mayor_2' in topics");
comprobar('M4.2 avisa a los tres', condicionTopics(4.2) === "'mg_mayor_1' in topics || 'mg_mayor_2' in topics || 'mg_mayor_3' in topics");

// 10. Cuerpo del aviso.
const texto = cuerpoAviso({ mag: 2.9, zona: 'Golfo de Cádiz', time: '2026-12-02T15:04:25.796Z' });
comprobar('cuerpo con hora UTC', texto === 'M2.9 en Golfo de Cádiz · 02/12 15:04 UTC');

// 11. Estado con el formato antiguo (id -> magnitud): no rompe ni reavisa de golpe.
const almacenAntiguo = new Map([
  ['estado', JSON.stringify({ ids: { roa2026a: 2.2, roa2026b: 1.4, roa2026c: 2.4 }, arrancado: true })],
]);
const envAntiguo = {
  ...env,
  ESTADO: {
    async get(k, tipo) {
      const v = almacenAntiguo.get(k);
      if (v === undefined) return null;
      return tipo === 'json' ? JSON.parse(v) : v;
    },
    async put(k, v) {
      almacenAntiguo.set(k, v);
    },
  },
};
const antesDelViejo = enviados.length;
r = await revisar(envAntiguo);
comprobar('acepta el estado con formato antiguo',
  r.ok === true && r.enviados.length === 0 && enviados.length === antesDelViejo);

// 12. Variante silenciosa (RF-18): mismo aviso, otro topic, otro canal y sin sonido.
comprobar('cada aviso sale también en silencio', silenciosos.length === enviados.length);
comprobar('el silencioso usa su topic', silenciosos[0].message.condition === "'mg_mayor_1_silencio' in topics");
comprobar('solo el sonoro lleva sonido',
  enviados[0].message.android.notification.sound === 'default' &&
  !('sound' in silenciosos[0].message.android.notification));
comprobar('lleva lo que necesita la ficha (RF-19)',
  ['id', 'time', 'lat', 'lon', 'depth', 'mag', 'mag_type', 'zona', 'revisado', 'updated']
    .every((k) => typeof enviados[0].message.data[k] === 'string'));

// 13. El modo seco no gasta el aviso.
const nuevo = (id, mag) => ({ id, time: haceMinutos(2), lat: 36, lon: -6, depth: 3, mag, mag_type: 'M', zona: 'Cádiz', region: 'Cadiz', revisado: false, updated: haceMinutos(1) });
eventosRoa = [...eventosRoa, nuevo('roa2026d', 1.5)];
const antesSeco = JSON.stringify([...almacen]);
r = await revisar(env, false);
comprobar('el modo seco anuncia y no escribe',
  r.enviaria.includes('roa2026d') && JSON.stringify([...almacen]) === antesSeco);
r = await revisar(env);
comprobar('tras el modo seco el aviso sale', r.enviados.includes('roa2026d'));

// 14. Firebase caído: no se pierde el aviso, se reintenta.
eventosRoa = [...eventosRoa, nuevo('roa2026e', 2.1)];
let sonoros = enviados.length;
let mudos = silenciosos.length;
fallaFcm = () => true;
r = await revisar(env);
comprobar('con Firebase caído no da por enviado', r.enviados.length === 0 && r.errores.length === 4);
fallaFcm = (silencioso) => silencioso; // ahora solo falla la variante silenciosa
r = await revisar(env);
comprobar('reintenta en la siguiente pasada', enviados.length === sonoros + 1);
fallaFcm = () => false;
r = await revisar(env);
comprobar('solo repite la variante que falló',
  enviados.length === sonoros + 1 && silenciosos.length === mudos + 1);
r = await revisar(env);
comprobar('una vez enviado no insiste', r.candidatos === 0);

// 15. Un cambio de 0,2 exactos reavisa pese a la coma flotante (RF-20).
eventosRoa = eventosRoa.map((e) => (e.id === 'roa2026d' ? { ...e, mag: 1.7, updated: haceMinutos(0) } : e));
r = await revisar(env);
comprobar('1.5 -> 1.7 reavisa', r.enviados.includes('roa2026d'));

// 16. Por debajo de M1 no hay topic: se anota y no queda pendiente para siempre.
eventosRoa = [...eventosRoa, nuevo('roa2026f', 0.6)];
r = await revisar(env);
comprobar('M0.6 no es un error', r.errores.length === 0 && r.enviados.length === 0);
r = await revisar(env);
comprobar('M0.6 no se reintenta', r.candidatos === 0);

// 17. Avisos por zona (RF-17).
const ZONAS = { 'Golfo de Cádiz': 'golfo.20de.20c.c3.a1diz', 'Atarfe (Granada)': 'atarfe.20.28granada.29', " D'Or_x ": 'd.27or.5fx' };
comprobar('código de zona (mismos ejemplos que la app)',
  Object.entries(ZONAS).every(([n, c]) => codigoZona(n) === c));
eventosRoa = [...eventosRoa, { ...nuevo('roa2026g', 2.4), zona: 'Golfo de Cádiz' }];
let previos = porZona.length;
r = await revisar(env);
const deZona = porZona.slice(previos).map((m) => m.message.condition);
comprobar('publica a su zona, con sonido y en silencio', deZona.length === 2 &&
  deZona[0] === "'mg_mayor_1_z_golfo.20de.20c.c3.a1diz' in topics || 'mg_mayor_2_z_golfo.20de.20c.c3.a1diz' in topics" &&
  deZona[1].includes("'mg_mayor_2_z_golfo.20de.20c.c3.a1diz_silencio'"));

// 18. La prueba final del pliego: dos terremotos, y un móvil que pide M >= 2 en
// el Golfo de Cádiz. Se evalúa la condición como lo haría FCM.
const llegaA = (topic, mensajes) => mensajes
  .filter((m) => m.message.condition.split(' || ').includes(`'${topic}' in topics`))
  .map((m) => m.message.data.id);
const marca = [enviados.length, silenciosos.length, porZona.length];
eventosRoa = [...eventosRoa,
  { ...nuevo('cumple', 2.6), zona: 'Golfo de Cádiz' },
  { ...nuevo('otra_zona', 3.5), zona: 'Mar de Alborán' },
  { ...nuevo('poca_magnitud', 1.9), zona: 'Golfo de Cádiz' }];
r = await revisar(env);
const todos = [...enviados.slice(marca[0]), ...silenciosos.slice(marca[1]), ...porZona.slice(marca[2])];
comprobar('zona + magnitud: solo llega el que cumple',
  llegaA('mg_mayor_2_z_golfo.20de.20c.c3.a1diz', todos).join() === 'cumple');
comprobar('sin zona elegida llegan de cualquier sitio',
  llegaA('mg_mayor_2', todos).join() === 'cumple,otra_zona');

// 19. Evento sin zona: sale el general y no queda nada pendiente.
eventosRoa = [...eventosRoa, { ...nuevo('sin_zona', 2.0), zona: null, region: null }];
previos = porZona.length;
r = await revisar(env);
comprobar('sin zona solo sale el aviso general', r.enviados.includes('sin_zona') && porZona.length === previos);
r = await revisar(env);
comprobar('sin zona no se reintenta', r.candidatos === 0);

console.log(`\nAvisos emitidos en total: ${enviados.length}`);
