// Simula un día entero del emisor y cuenta las escrituras en KV, para vigilar
// el cupo gratuito (1.000/día) sin desplegar nada.
//
//   node simula_cuota.mjs
//
// Si en un día normal o con el ROA caído se pasa de 1.000 escrituras, sale con
// código 1: es un tope real del plan gratuito, no un aviso.

import { generateKeyPairSync } from 'node:crypto';
import { pathToFileURL } from 'node:url';

const { revisar } = await import(pathToFileURL('./src/index.js').href);

// Clave desechable pero válida: con una falsa la firma falla y no se envía nada.
const clave = generateKeyPairSync('rsa', {
  modulusLength: 2048,
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  publicKeyEncoding: { type: 'spki', format: 'pem' },
}).privateKey;

const MINUTO = 60_000;
const INICIO = Date.parse('2026-12-06T00:00:00Z');
let reloj = INICIO;
const ahoraReal = Date.now;

function crearEnv() {
  const almacen = new Map();
  const cuenta = { puts: 0, gets: 0, claves: new Map() };
  return {
    cuenta,
    env: {
      ESTADO: {
        async get(k, tipo) {
          cuenta.gets++;
          const v = almacen.get(k);
          if (v === undefined) return null;
          return tipo === 'json' ? JSON.parse(v) : v;
        },
        async put(k, v) {
          cuenta.puts++;
          cuenta.claves.set(k, (cuenta.claves.get(k) ?? 0) + 1);
          almacen.set(k, v);
        },
      },
      CUENTA_SERVICIO: JSON.stringify({ client_email: 'x', project_id: 'p', private_key: clave }),
    },
  };
}

const evento = (id, minAtras, mag = 2.1) => ({
  id,
  time: new Date(reloj - minAtras * MINUTO).toISOString(),
  lat: 36.1, lon: -6.2, depth: 10, mag, mag_type: 'M',
  zona: 'Golfo de Cádiz', region: 'Gulf of Cadiz', revisado: false,
  updated: new Date(reloj).toISOString(),
});

async function dia(nombre, modo) {
  reloj = INICIO;
  const { env, cuenta } = crearEnv();
  let actuales = [];
  let enviados = 0;

  globalThis.fetch = async (url) => {
    const u = String(url);
    if (u.includes('roa.es')) {
      if (modo === 'caido') return new Response('pasarela caída', { status: 503 });
      return Response.json({ eventos: actuales });
    }
    if (modo === 'fcm' && !u.includes('roa.es')) return new Response('caído', { status: 503 });
    if (u.includes('oauth2')) return Response.json({ access_token: 't', expires_in: 3600 });
    if (u.includes('fcm')) {
      enviados++;
      return Response.json({ name: 'messages/1' });
    }
    throw new Error(`fetch inesperado: ${u}`);
  };

  Date.now = () => reloj;
  for (let min = 0; min < 1440; min++) {
    reloj = INICIO + min * MINUTO;
    if (modo !== 'caido') {
      // Un terremoto nuevo cada 4 h y uno corregido a media mañana.
      if (min % 240 === 0) actuales = [evento(`roa${min}`, 0), ...actuales].slice(0, 30);
      if (min === 600) actuales[0] = { ...actuales[0], mag: 2.9 };
    }
    await revisar(env, true);
  }
  Date.now = ahoraReal;

  console.log(
    `${nombre.padEnd(18)} escrituras=${String(cuenta.puts).padStart(4)} ` +
    `lecturas=${String(cuenta.gets).padStart(5)} avisos=${String(enviados).padStart(2)} ` +
    `[${[...cuenta.claves].map(([k, n]) => `${k}:${n}`).join(' ')}]`,
  );
  return cuenta.puts;
}

const caido = await dia('ROA caído 24 h', 'caido');
const sinFcm = await dia('Firebase caído', 'fcm');
const normal = await dia('Día normal', 'normal');

const peor = Math.max(caido, normal, sinFcm);
console.log(`\nCupo del plan gratuito: 1.000 escrituras/día -> peor caso ${peor}: ${peor <= 1000 ? 'dentro' : 'FUERA'}`);
if (peor > 1000 || normal === 0) process.exitCode = 1;
