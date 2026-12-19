// Puerta de Scrito: cola de turnos y proteccion de la clave delante de tu IA local.
// La arranca «Abrir IA para Scrito.bat». No necesita instalar nada aparte de Node.js.
'use strict';
const http = require('http'), crypto = require('crypto'), fs = require('fs'), path = require('path'), dns = require('dns').promises, net = require('net'), { spawn } = require('child_process');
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
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'authorization, content-type, ngrok-skip-browser-warning');
  res.setHeader('Access-Control-Max-Age', '86400');
  res.setHeader('Access-Control-Allow-Private-Network', 'true'); // para que el chat del PC pueda hablar con http://127.0.0.1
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

/* ---------- herramientas para el chat: buscar en internet y leer paginas ---------- */
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36';
const ent = s => String(s).replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#x27;|&#39;/g, "'").replace(/&nbsp;/g, ' ').replace(/&#(\d+);/g, (m, n) => String.fromCharCode(+n));
const strip = s => ent(String(s).replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim();
// «leer_pagina» no puede abrir direcciones de tu casa (router, la propia IA, otros PC): solo internet
function privateIp(ip) {
  if (net.isIPv4(ip)) { const [a, b] = ip.split('.').map(Number);
    return a === 10 || a === 127 || a === 0 || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168) || (a === 100 && b >= 64 && b <= 127) || a >= 224; }
  const v = ip.toLowerCase(); if (v.startsWith('::ffff:')) return privateIp(v.slice(7));
  return v === '::1' || v === '::' || v.startsWith('fc') || v.startsWith('fd') || v.startsWith('fe80');
}
async function checkHost(u) {
  if (!/^https?:$/.test(u.protocol)) throw new Error('La dirección tiene que empezar por http:// o https://');
  const h = u.hostname.replace(/^\[|\]$/g, ''); if (/^localhost$/i.test(h) || h.endsWith('.local')) throw new Error('Esa dirección es de tu red de casa: no se puede abrir.');
  const ips = net.isIP(h) ? [h] : (await dns.lookup(h, { all: true })).map(x => x.address);
  if (!ips.length || ips.some(privateIp)) throw new Error('Esa dirección es de tu red de casa: no se puede abrir.');
}
async function getText(url, ms = 15000, max = 3e6) {
  const ac = new AbortController(), tm = setTimeout(() => ac.abort(), ms);
  try {
    let u = new URL(url), r;
    for (let hop = 0; ; hop++) { // las redirecciones se siguen a mano, comprobando cada salto
      await checkHost(u);
      r = await fetch(u, { headers: { 'User-Agent': UA, 'Accept-Language': 'es-ES,es;q=0.9,en;q=0.8' }, signal: ac.signal, redirect: 'manual' });
      const loc = r.headers.get('location');
      if (r.status >= 300 && r.status < 400 && loc && hop < 5) { u = new URL(loc, u); continue; }
      break;
    }
    const buf = Buffer.from(await r.arrayBuffer()); return { status: r.status, type: r.headers.get('content-type') || '', url: String(u), text: buf.subarray(0, max).toString('utf8') };
  } finally { clearTimeout(tm); }
}
async function search(q, n = 6) {
  const out = [];
  try { // DuckDuckGo (version sin JavaScript)
    const r = await getText('https://html.duckduckgo.com/html/?q=' + encodeURIComponent(q) + '&kl=es-es');
    const re = /<a[^>]+class="result__a"[^>]+href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g, hits = []; let m;
    while ((m = re.exec(r.text))) hits.push({ u: m[1], t: m[2], end: re.lastIndex });
    hits.forEach((h, i) => { if (out.length >= n) return; const seg = r.text.slice(h.end, i + 1 < hits.length ? hits[i + 1].end - 400 : h.end + 3000);
      const sn = /class="result__snippet"[^>]*>([\s\S]*?)<\/(?:a|td|div)>/.exec(seg); let u = ent(h.u); const g = /[?&]uddg=([^&]+)/.exec(u); if (g) u = decodeURIComponent(g[1]); if (u.startsWith('//')) u = 'https:' + u;
      if (/^https?:/.test(u) && !/duckduckgo\.com\/y\.js/.test(u)) out.push({ title: strip(h.t), url: u, snippet: strip(sn ? sn[1] : '') }); });
  } catch (e) {}
  if (!out.length) try { // Bing (RSS) si DuckDuckGo no responde
    const r = await getText('https://www.bing.com/search?format=rss&setlang=es&q=' + encodeURIComponent(q));
    const re = /<item>[\s\S]*?<title>([\s\S]*?)<\/title>[\s\S]*?<link>([\s\S]*?)<\/link>[\s\S]*?<description>([\s\S]*?)<\/description>/g; let m;
    while ((m = re.exec(r.text)) && out.length < n) out.push({ title: strip(m[1]), url: ent(m[2]).trim(), snippet: strip(m[3]) });
  } catch (e) {}
  return out;
}
async function readPage(url, maxChars = 16000) {
  if (!/^https?:\/\//i.test(url)) throw new Error('La dirección tiene que empezar por http:// o https://');
  const r = await getText(url);
  if (!/text|html|json|xml/i.test(r.type)) return { url: r.url, title: '', text: '(No es una página de texto: ' + r.type + ')' };
  const title = strip((/<title[^>]*>([\s\S]*?)<\/title>/i.exec(r.text) || [])[1] || '');
  let h = r.text.replace(/<(script|style|noscript|svg|nav|footer|header|form|iframe)[\s\S]*?<\/\1>/gi, ' ').replace(/<!--[\s\S]*?-->/g, ' ');
  h = h.replace(/<\/(p|div|li|h\d|tr|br|section|article)>/gi, '\n').replace(/<br\s*\/?>/gi, '\n');
  const text = ent(h.replace(/<[^>]+>/g, ' ')).replace(/[ \t]+/g, ' ').replace(/\n\s*\n+/g, '\n').trim();
  return { url: r.url, title, text: text.slice(0, maxChars) + (text.length > maxChars ? '\n[…recortado]' : '') };
}

/* ---------- MCP: servidores de herramientas (locales por stdio o remotos por HTTP) ---------- */
const MCP_FILE = process.env.SCRITO_MCP || path.join(process.env.APPDATA || process.env.HOME || '.', 'Scrito', 'mcp.json');
const mcp = new Map(); // nombre -> {cfg, status, error, tools, client}
let rpcId = 1;
class StdioClient {
  constructor(cfg) { this.cfg = cfg; this.pending = new Map(); this.buf = '';
    this.p = spawn(cfg.command, cfg.args || [], { shell: process.platform === 'win32', env: { ...process.env, ...(cfg.env || {}) }, windowsHide: true });
    this.p.stdout.setEncoding('utf8'); this.p.stdout.on('data', d => { this.buf += d; let i; while ((i = this.buf.indexOf('\n')) >= 0) { const ln = this.buf.slice(0, i).trim(); this.buf = this.buf.slice(i + 1); if (ln) this.onMsg(ln); } });
    this.p.stderr.on('data', d => { this.err = String(d).slice(-400); });
    this.p.on('exit', c => { this.dead = true; for (const [, pr] of this.pending) pr.ko(new Error('El servidor MCP se ha cerrado (' + c + '). ' + (this.err || ''))); this.pending.clear(); });
    this.p.on('error', e => { this.dead = true; this.err = e.message; }); }
  onMsg(ln) { let m; try { m = JSON.parse(ln); } catch (e) { return; } if (m.id != null && this.pending.has(m.id)) { const pr = this.pending.get(m.id); this.pending.delete(m.id); m.error ? pr.ko(new Error(m.error.message || 'Error MCP')) : pr.ok(m.result); } }
  request(method, params, ms = 120000) { if (this.dead) return Promise.reject(new Error('El servidor MCP no está en marcha. ' + (this.err || ''))); const id = rpcId++;
    return new Promise((ok, ko) => { const tm = setTimeout(() => { this.pending.delete(id); ko(new Error('El servidor MCP no contesta')); }, ms); this.pending.set(id, { ok: v => { clearTimeout(tm); ok(v); }, ko: e => { clearTimeout(tm); ko(e); } });
      this.p.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n'); }); }
  notify(method, params) { if (!this.dead) this.p.stdin.write(JSON.stringify({ jsonrpc: '2.0', method, params }) + '\n'); }
  close() { try { this.p.kill(); } catch (e) {} }
}
class HttpClient {
  constructor(cfg) { this.cfg = cfg; this.sid = null; }
  async request(method, params, ms = 120000, notif = false) {
    const ac = new AbortController(), tm = setTimeout(() => ac.abort(), ms);
    try { const body = notif ? { jsonrpc: '2.0', method, params } : { jsonrpc: '2.0', id: rpcId++, method, params };
      const r = await fetch(this.cfg.url, { method: 'POST', signal: ac.signal, headers: { 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream', ...(this.sid ? { 'Mcp-Session-Id': this.sid } : {}), ...(this.cfg.headers || {}) }, body: JSON.stringify(body) });
      const sid = r.headers.get('mcp-session-id'); if (sid) this.sid = sid; if (notif) return null;
      if (!r.ok) throw new Error('El servidor MCP respondió ' + r.status);
      const t = await r.text(); let msg = null;
      if ((r.headers.get('content-type') || '').includes('event-stream')) { for (const ln of t.split('\n')) if (ln.startsWith('data:')) { try { const j = JSON.parse(ln.slice(5)); if (j.id === body.id) msg = j; } catch (e) {} } } else msg = JSON.parse(t);
      if (!msg) throw new Error('Respuesta MCP vacía'); if (msg.error) throw new Error(msg.error.message || 'Error MCP'); return msg.result;
    } finally { clearTimeout(tm); } }
  notify(method, params) { this.request(method, params, 15000, true).catch(() => {}); }
  close() {}
}
function mcpLoad() { try { return JSON.parse(fs.readFileSync(MCP_FILE, 'utf8')); } catch (e) { return { servers: [] }; } }
function mcpSave(cfg) { fs.mkdirSync(path.dirname(MCP_FILE), { recursive: true }); fs.writeFileSync(MCP_FILE, JSON.stringify(cfg, null, 2)); }
async function mcpStart(cfg) {
  const old = mcp.get(cfg.name); if (old && old.client) old.client.close();
  const e = { cfg, status: 'arrancando', tools: [], error: '' }; mcp.set(cfg.name, e);
  try { e.client = cfg.url ? new HttpClient(cfg) : new StdioClient(cfg);
    await e.client.request('initialize', { protocolVersion: '2025-03-26', capabilities: {}, clientInfo: { name: 'scrito-chat', version: '1.0' } }, 60000);
    e.client.notify('notifications/initialized', {});
    const tl = await e.client.request('tools/list', {}, 60000); e.tools = (tl && tl.tools) || []; e.status = 'listo'; log(`MCP «${cfg.name}»: ${e.tools.length} herramientas`);
  } catch (err) { e.status = 'error'; e.error = String(err.message || err).slice(0, 400); log(`MCP «${cfg.name}» falló: ${e.error}`); }
}
async function mcpStartAll() { for (const [, e] of mcp) if (e.client) e.client.close(); mcp.clear(); for (const c of mcpLoad().servers || []) if (c && c.name && c.enabled !== false) await mcpStart(c); }
const mcpInfo = () => ({ archivo: MCP_FILE, servers: (mcpLoad().servers || []).map(c => { const e = mcp.get(c.name) || {}; return { name: c.name, command: c.command, args: c.args, url: c.url, enabled: c.enabled !== false, status: c.enabled === false ? 'apagado' : e.status || 'apagado', error: e.error || '', tools: (e.tools || []).map(x => ({ name: x.name, description: x.description || '', inputSchema: x.inputSchema || { type: 'object', properties: {} } })) }; }) });
const isLocal = req => !req.headers['x-forwarded-for'] && !req.headers['x-forwarded-proto'] && !req.headers['ngrok-trace-id'] && /^(::1|127\.|::ffff:127\.)/.test(req.socket.remoteAddress || '');
function json(res, code, obj) { if (res.headersSent) return; res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' }); res.end(JSON.stringify(obj)); }
async function scritoApi(req, res, u) {
  try {
    if (u.pathname === '/scrito/search') { const q = u.searchParams.get('q') || ''; if (!q.trim()) return json(res, 400, { error: { message: 'Falta la búsqueda' } }); return json(res, 200, { results: await search(q, Math.min(10, +u.searchParams.get('n') || 6)) }); }
    if (u.pathname === '/scrito/fetch') return json(res, 200, await readPage(u.searchParams.get('url') || ''));
    if (u.pathname === '/scrito/mcp' && req.method === 'GET') return json(res, 200, { ...mcpInfo(), local: isLocal(req) });
    if (u.pathname === '/scrito/mcp/call' && req.method === 'POST') {
      const b = JSON.parse((await readBody(req)).toString() || '{}'), e = mcp.get(b.server);
      if (!e || e.status !== 'listo') return json(res, 400, { error: { message: 'El servidor MCP «' + b.server + '» no está listo' } });
      const r = await e.client.request('tools/call', { name: b.tool, arguments: b.arguments || {} });
      return json(res, 200, r || {});
    }
    if (u.pathname === '/scrito/mcp/servers' && req.method === 'PUT') {
      // cambiar que programas se arrancan solo se permite desde este PC, nunca desde internet
      if (!isLocal(req)) return json(res, 403, { error: { message: 'Por seguridad, los servidores MCP solo se pueden añadir o cambiar desde el propio PC.' } });
      const b = JSON.parse((await readBody(req)).toString() || '{}'); if (!Array.isArray(b.servers)) return json(res, 400, { error: { message: 'Formato incorrecto' } });
      mcpSave({ servers: b.servers.filter(s => s && s.name) }); await mcpStartAll(); return json(res, 200, { ...mcpInfo(), local: true });
    }
    if (u.pathname === '/scrito/mcp/reload' && req.method === 'POST') { await mcpStartAll(); return json(res, 200, { ...mcpInfo(), local: isLocal(req) }); }
    return json(res, 404, { error: { message: 'No existe' } });
  } catch (err) { return json(res, 500, { error: { message: String(err.message || err).slice(0, 500) } }); }
}

/* ---------- cola de turnos ---------- */
const queue = []; let running = 0;
let lastAct = Date.now(); // última vez que alguien la usó (la vigilancia del .bat reinicia tras 20 min sin uso)
function positions() { queue.forEach((j, i) => j.tell(i + 1)); }
function next() {
  while (running < PARALLEL && queue.length) { const j = queue.shift(); running++; positions(); j.go(() => { running--; lastAct = Date.now(); next(); }); }
}

const server = http.createServer(async (req, res) => {
  cors(res);
  if (req.method === 'OPTIONS') { res.writeHead(204); return res.end(); }
  if (req.url === '/scrito/ping') { res.writeHead(200, { 'Content-Type': 'application/json' }); return res.end(JSON.stringify({ ok: true, cola: queue.length, trabajando: running, idle: (running || queue.length) ? 0 : Math.floor((Date.now() - lastAct) / 1000) })); }
  const ip = ipOf(req), until = blocked(ip);
  if (lockdown > Date.now() && !trusted.has(ip)) return send(res, 429, 'Ahora mismo no se aceptan conexiones nuevas. Prueba más tarde.');
  if (until) { res.setHeader('Retry-After', Math.ceil((until - Date.now()) / 1000)); return send(res, 429, 'Demasiados intentos con una clave incorrecta. Espera media hora.'); }
  if (!keyOk(req)) { fail(ip); return setTimeout(() => send(res, 401, 'Clave incorrecta'), 800); } // la espera frena a quien prueba claves
  fails.delete(ip); trusted.set(ip, Date.now()); lastAct = Date.now();
  const u0 = new URL(req.url, 'http://x'); if (u0.pathname.startsWith('/scrito/')) return scritoApi(req, res, u0);
  const hdr = { 'content-type': req.headers['content-type'] || 'application/json', accept: req.headers['accept'] || '*/*' };
  // solo se deja pasar lo que usan Scrito y el chat: nadie con la clave puede borrar o descargar modelos
  const ALLOW = req.method === 'POST' ? /^\/(v1\/chat\/completions|v1\/completions|chat\/completions|completion|api\/chat|api\/generate|api\/show)$/ : /^\/(v1\/models|models|api\/tags|api\/version|api\/ps|props|health)$/;
  if (!(req.method === 'GET' || req.method === 'POST') || !ALLOW.test(u0.pathname)) return send(res, 403, 'Eso no está permitido desde fuera.');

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
server.listen(PORT, '127.0.0.1', () => { log(`Puerta de Scrito lista en el puerto ${PORT} -> ${TARGET.origin}. Una tarea cada vez, las demas esperan su turno.`); mcpStartAll(); });
process.on('exit', () => { for (const [, e] of mcp) if (e.client) e.client.close(); });
