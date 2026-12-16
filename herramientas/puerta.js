// Puerta de Scrito: cola de turnos y proteccion de la clave delante de tu IA local.
// La arranca «Abrir IA para Scrito.bat». No necesita instalar nada aparte de Node.js.
'use strict';
const http = require('http'), crypto = require('crypto'), fs = require('fs');
const TARGET = new URL(process.env.TARGET || 'http://127.0.0.1:11434');
const KEY = process.env.SCRITO_KEY || '';
const PORT = +process.env.PUERTA_PORT || 8787;
const PARALLEL = Math.max(1, +process.env.PUERTA_PARALLEL || 1); // tareas a la vez
const MAX_QUEUE = 25;                  // como mucho, personas esperando
const MAX_FAILS = 5;                   // claves incorrectas seguidas por IP...
const FAIL_WINDOW = 15 * 60e3;         // ...en 15 minutos
const BLOCK_TIME = 30 * 60e3;          // => bloqueada 30 minutos
const MAX_BODY = 60 * 1024 * 1024;     // 60 MB (fotos de la tarea)
const JOB_TIMEOUT = 15 * 60e3;         // una tarea no puede pasar de 15 minutos

if (process.env.PUERTA_PID) try { fs.writeFileSync(process.env.PUERTA_PID, String(process.pid)); } catch (e) {}
const t = () => new Date().toLocaleTimeString('es-ES');
const log = (...a) => console.log(`[${t()}]`, ...a);

/* ---------- proteccion contra fuerza bruta ---------- */
const fails = new Map(); // ip -> {n, first, until}
// ngrok añade la IP real al final de X-Forwarded-For: se usa la ultima, que el atacante no puede inventar
const ipOf = req => String(req.headers['x-forwarded-for'] || req.socket.remoteAddress || '?').split(',').pop().trim();
/* ataque repartido entre muchas IP: si hay demasiados fallos en total, solo pasan las IP que ya acertaron la clave */
const GLOBAL_FAILS = 40, trusted = new Map(); let gFails = [], lockdown = 0;
function blocked(ip) { const f = fails.get(ip); return f && f.until && f.until > Date.now() ? f.until : 0; }
function fail(ip) {
  const now = Date.now(); let f = fails.get(ip);
  if (!f || now - f.first > FAIL_WINDOW) f = { n: 0, first: now, until: 0 };
  const n2 = Date.now(); gFails = gFails.filter(x => n2 - x < FAIL_WINDOW); gFails.push(n2);
  if (gFails.length >= GLOBAL_FAILS && lockdown < n2) { lockdown = n2 + BLOCK_TIME; log('Demasiados fallos desde muchas IP: durante 30 min solo entran las IP que ya usaron la clave bien'); }
  f.n++; if (f.n >= MAX_FAILS) { f.until = now + BLOCK_TIME; log(`IP ${ip} bloqueada 30 min por ${f.n} claves incorrectas`); }
  fails.set(ip, f);
}
setInterval(() => { const now = Date.now(); for (const [ip, tt] of trusted) if (now - tt > 24 * 3600e3) trusted.delete(ip); for (const [ip, f] of fails) if ((f.until || f.first + FAIL_WINDOW) < now) fails.delete(ip); }, 60e3).unref();
function keyOk(req) {
  if (!KEY) return true;
  const got = Buffer.from(String(req.headers['authorization'] || '')), want = Buffer.from('Bearer ' + KEY);
  return got.length === want.length && crypto.timingSafeEqual(got, want); // misma duracion acierte o no
}

/* ---------- utilidades ---------- */
function cors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'authorization, content-type, ngrok-skip-browser-warning');
  res.setHeader('Access-Control-Max-Age', '86400');
}
function send(res, code, msg) { if (res.headersSent) return; res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify({ error: { message: msg } })); }
function readBody(req) {
  return new Promise((ok, ko) => { const ch = []; let n = 0;
    req.on('data', c => { n += c.length; if (n > MAX_BODY) { ko(new Error('big')); req.destroy(); } else ch.push(c); });
    req.on('end', () => ok(Buffer.concat(ch))); req.on('error', ko); });
}
function upstream(method, path, body, headers) {
  return http.request({ hostname: TARGET.hostname, port: TARGET.port || 80, path, method,
    headers: { ...headers, host: TARGET.host, ...(body ? { 'content-length': body.length } : {}) } });
}

/* ---------- cola de turnos ---------- */
const queue = []; let running = 0, served = 0;
function positions() { queue.forEach((j, i) => j.tell(i + 1)); }
function next() {
  while (running < PARALLEL && queue.length) { const j = queue.shift(); running++; positions(); j.go(() => { running--; served++; next(); }); }
}

const server = http.createServer(async (req, res) => {
  cors(res);
  if (req.method === 'OPTIONS') { res.writeHead(204); return res.end(); }
  if (req.url === '/scrito/ping') { res.writeHead(200, { 'Content-Type': 'application/json' }); return res.end(JSON.stringify({ ok: true, cola: queue.length, trabajando: running })); }
  const ip = ipOf(req), until = blocked(ip);
  if (lockdown > Date.now() && !trusted.has(ip)) return send(res, 429, 'Ahora mismo no se aceptan conexiones nuevas. Prueba más tarde.');
  if (until) { res.setHeader('Retry-After', Math.ceil((until - Date.now()) / 1000)); return send(res, 429, 'Demasiados intentos con una clave incorrecta. Espera media hora.'); }
  if (!keyOk(req)) { fail(ip); return setTimeout(() => send(res, 401, 'Clave incorrecta'), 800); } // la espera frena a quien prueba claves
  fails.delete(ip); trusted.set(ip, Date.now());
  const hdr = { 'content-type': req.headers['content-type'] || 'application/json', accept: req.headers['accept'] || '*/*' };

  if (req.method !== 'POST') { // listar modelos y similares: no pasan por la cola
    const u = upstream(req.method, req.url, null, hdr);
    u.on('response', r => { res.writeHead(r.statusCode, { 'Content-Type': r.headers['content-type'] || 'application/json' }); r.pipe(res); });
    u.on('error', () => send(res, 502, 'Tu IA no responde. Mira si el servidor sigue abierto.'));
    return u.end();
  }

  let body; try { body = await readBody(req); } catch (e) { return send(res, 413, 'La tarea es demasiado grande.'); }
  if (queue.length >= MAX_QUEUE) return send(res, 503, 'La cola está llena. Prueba en unos minutos.');

  // Se responde ya y, mientras espera, se le va diciendo su puesto en la cola
  res.writeHead(200, { 'Content-Type': 'application/x-ndjson', 'Cache-Control': 'no-cache', 'X-Accel-Buffering': 'no' });
  let gone = false, last = -1, up = null;
  const job = {
    tell(pos) { if (!gone && pos !== last) { last = pos; res.write(JSON.stringify({ scrito_queue: pos }) + '\n'); } },
    go(done) {
      if (gone) return done();
      log(`Turno de ${ip} (${req.url}). Esperando: ${queue.length}`);
      res.write(JSON.stringify({ scrito_queue: 0 }) + '\n');
      let fin = false; const end = () => { if (!fin) { fin = true; clearTimeout(tm); done(); } };
      const tm = setTimeout(() => { if (up) up.destroy(); if (!gone) { res.write(JSON.stringify({ error: { message: 'La tarea tardaba demasiado y se ha cortado.' } }) + '\n'); res.end(); } end(); }, JOB_TIMEOUT);
      up = upstream('POST', req.url, body, hdr);
      up.on('response', r => {
        if (r.statusCode >= 400) { let s = ''; r.on('data', c => s += c); r.on('end', () => {
          let m = s; try { const j = JSON.parse(s); m = (j.error && (j.error.message || j.error)) || s; } catch (e) {}
          if (!gone) { res.write(JSON.stringify({ error: { message: String(m).slice(0, 500), status: r.statusCode } }) + '\n'); res.end(); } end(); }); return; }
        r.on('data', c => { if (!gone) res.write(c); });
        r.on('end', () => { if (!gone) res.end(); end(); });
        r.on('error', () => { if (!gone) res.end(); end(); });
      });
      up.on('error', () => { if (!gone) { res.write(JSON.stringify({ error: { message: 'Tu IA no responde. Mira si el servidor sigue abierto.' } }) + '\n'); res.end(); } end(); });
      up.end(body);
    }
  };
  // si quien espera cierra la pagina, deja su sitio en la cola (o se corta su tarea)
  res.on('close', () => { if (res.writableEnded) return; gone = true; const i = queue.indexOf(job); if (i >= 0) { queue.splice(i, 1); positions(); } if (up) up.destroy(); });
  queue.push(job); log(`Nueva tarea de ${ip}. En cola: ${queue.length}, trabajando: ${running}`);
  job.tell(queue.length); next();
});
server.requestTimeout = 0; server.headersTimeout = 60e3;
server.listen(PORT, '127.0.0.1', () => log(`Puerta de Scrito lista en el puerto ${PORT} -> ${TARGET.origin}. Una tarea cada vez, las demas esperan su turno.`));
