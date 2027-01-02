"use strict";
// BLOCK FIVE telefonkontroll. Fast sändningstakt, sekvensnummer, återanslutning med backoff.
const RATE = 30, $ = (id) => document.getElementById(id), body = document.body;
const input = { x: 0, g: 0, b: 0, h: 0 };
let ws = null, seq = 0, rtt = 0, tries = 0, timer = 0, slot = 0, out = false, screenName = "lobby", lastRx = 0;

let token = "";
try { token = localStorage.getItem("bf5") || ""; } catch (e) {}
if (token.length < 8) {
  token = Array.from(crypto.getRandomValues(new Uint8Array(12)), (b) => b.toString(16).padStart(2, "0")).join("");
  try { localStorage.setItem("bf5", token); } catch (e) {}
}

function mode(m, title, sub) {
  if (body.dataset.mode !== m) { release(); body.dataset.mode = m; }
  if (title) { $("msgtext").textContent = title; $("msgsub").textContent = sub || ""; }
}
function show() {
  if (!slot) return;
  if (screenName === "race" && out) mode("out", "CRUSHED", "Your view is locked. Wait for the results.");
  else mode(screenName);
}
function send(o) { if (ws && ws.readyState === 1) ws.send(JSON.stringify(o)); }

function connect() {
  clearTimeout(timer);
  if (ws) { ws.onclose = null; ws.close(); }
  ws = new WebSocket(`ws://${location.hostname}:${body.dataset.ws}`);
  const mine = ws;
  ws.onopen = () => { lastRx = Date.now(); send({ t: "hello", token }); };
  ws.onmessage = (e) => { lastRx = Date.now(); handle(JSON.parse(e.data)); };
  ws.onclose = () => { if (mine === ws) retry(); };
}
function retry() {
  // 0.25 s, 0.5, 1, 2, 4, max 5 s. Lite slump så att fyra mobiler inte krockar.
  const wait = Math.min(5000, 250 * 2 ** tries) * (0.8 + Math.random() * 0.4);
  tries++;
  $("net").textContent = "–";
  mode("connect", tries > 1 ? "RECONNECTING" : "CONNECTING", tries > 5 ? "Is the game running? Same Wi-Fi?" : "");
  clearTimeout(timer);
  timer = setTimeout(connect, wait);
}

function handle(m) {
  if (m.t === "a") { const r = performance.now() - m.ts; rtt = rtt ? rtt * 0.8 + r * 0.2 : r; $("net").textContent = Math.round(rtt) + " MS"; }
  else if (m.t === "slot") {
    tries = 0; slot = m.p; screenName = m.scr; body.style.setProperty("--c", m.c); $("pnum").textContent = "P" + m.p; show();
  }
  else if (m.t === "scr") { screenName = m.v; out = false; $("info").textContent = ""; show(); }
  else if (m.t === "wait") { tries = 0; slot = 0; mode("wait", m.v, "You will be let in as soon as there is room."); }
  else if (m.t === "hud") { if (m.s !== undefined) $("info").textContent = m.s; if (m.out && !out) { out = true; show(); } }
  else if (m.t === "fx") flash(m.k, m.v);
}
function flash(kind, v) {
  const f = $("flash"); f.className = kind === "part" ? "part" : "";
  f.getAnimations().forEach((a) => a.cancel());
  const k = kind === "hit" ? 0.35 + v * 0.65 : 1;
  const frames = kind === "hit" ? [{ opacity: k }, { opacity: 0 }] : [{ opacity: 1 }, { opacity: 0.1 }, { opacity: 1 }, { opacity: 0 }];
  f.animate(frames, { duration: kind === "crush" ? 1400 : kind === "part" ? 520 : 260 });
  if (navigator.vibrate) navigator.vibrate(kind === "crush" ? [200, 60, 400] : kind === "part" ? [70, 40, 70] : Math.round(20 + v * 60));
}

// --- Styrspak: tar tag där tummen landar
const stick = $("stick"), ring = $("ring"), knob = $("knob");
let sid = null, cx = 0, cy = 0;
stick.addEventListener("pointerdown", (e) => {
  if (sid !== null) return;
  sid = e.pointerId; stick.setPointerCapture(sid);
  const r = stick.getBoundingClientRect(), R = ring.offsetWidth / 2;
  cx = Math.min(Math.max(e.clientX, r.left + R), r.right - R); cy = Math.min(Math.max(e.clientY, r.top + R), r.bottom - R);
  ring.style.left = cx - r.left - R + "px"; ring.style.top = cy - r.top - R + "px"; ring.style.placeSelf = "auto";
  steer(e);
});
function steer(e) {
  const R = ring.offsetWidth * 0.42; let dx = e.clientX - cx, dy = e.clientY - cy; const l = Math.hypot(dx, dy);
  if (l > R) { dx *= R / l; dy *= R / l; }
  knob.style.transform = `translate(${dx}px,${dy}px)`;
  const v = dx / R, a = Math.abs(v); // dödzon + mjukare kring mitten
  input.x = a < 0.08 ? 0 : Math.sign(v) * Math.pow((a - 0.08) / 0.92, 1.3);
}
stick.addEventListener("pointermove", (e) => { if (e.pointerId === sid) steer(e); });
const letGo = (e) => { if (e.pointerId === sid) { sid = null; input.x = 0; knob.style.transform = ""; } };
stick.addEventListener("pointerup", letGo); stick.addEventListener("pointercancel", letGo);

// --- Pedaler: man kan glida mellan gas, drift och broms utan att lyfta tummen
const pedals = $("pedals"), feet = new Map();
function foot(e) { const el = document.elementFromPoint(e.clientX, e.clientY); return el && el.closest ? (el.closest("[data-pedal]") || {}).id : null; }
function press() {
  const on = [...feet.values()];
  input.h = on.includes("drift") ? 1 : 0; input.g = on.includes("gas") || input.h ? 1 : 0; // drift gasar också, så att tummen räcker till
  input.b = on.includes("brake") ? 1 : 0;
  $("gas").classList.toggle("on", !!input.g); $("drift").classList.toggle("on", !!input.h); $("brake").classList.toggle("on", !!input.b);
}
pedals.addEventListener("pointerdown", (e) => { pedals.setPointerCapture(e.pointerId); feet.set(e.pointerId, foot(e)); press(); });
pedals.addEventListener("pointermove", (e) => { if (feet.has(e.pointerId)) { const f = foot(e); if (f) { feet.set(e.pointerId, f); press(); } } });
const lift = (e) => { feet.delete(e.pointerId); press(); };
pedals.addEventListener("pointerup", lift); pedals.addEventListener("pointercancel", lift);
function release() { sid = null; input.x = 0; knob.style.transform = ""; feet.clear(); press(); }

// --- Garageknappar, piltangenter upprepas när man håller inne
document.querySelectorAll("[data-k]").forEach((b) => {
  let rep = 0;
  const k = b.dataset.k, stop = () => { clearInterval(rep); clearTimeout(rep); b.classList.remove("down"); };
  b.addEventListener("pointerdown", (e) => {
    e.preventDefault(); stop(); b.classList.add("down"); send({ t: "k", k });
    if (navigator.vibrate) navigator.vibrate(12);
    if (["up", "down", "left", "right", "prev", "next"].includes(k)) rep = setTimeout(() => { rep = setInterval(() => send({ t: "k", k }), 130); }, 380);
  });
  ["pointerup", "pointercancel", "pointerleave"].forEach((n) => b.addEventListener(n, stop));
});

// --- Fast sändningstakt
setInterval(() => {
  if (!ws || ws.readyState !== 1 || !slot) return;
  seq++; // hoppas en sändning över syns det som "drop" i spelets F3-ruta
  if (ws.bufferedAmount > 600) return; // skicka hellre nästa färska läge än en kö av gamla
  send({ t: "i", s: seq, x: +input.x.toFixed(3), g: input.g, b: input.b, h: input.h, ts: +performance.now().toFixed(1), r: +rtt.toFixed(1) });
}, 1000 / RATE);
setInterval(() => { if (ws && ws.readyState === 1 && slot && Date.now() - lastRx > 3000) { ws.onclose = null; ws.close(); retry(); } }, 1000);
document.addEventListener("visibilitychange", () => { if (document.hidden) release(); else if (!ws || ws.readyState !== 1) { tries = 0; connect(); } });
["contextmenu", "gesturestart", "dblclick"].forEach((n) => document.addEventListener(n, (e) => e.preventDefault()));
document.addEventListener("touchmove", (e) => e.preventDefault(), { passive: false });
connect();
