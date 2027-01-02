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
  if (body.dataset.mode !== m) { release(); $("gore").replaceChildren(); body.dataset.mode = m; }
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
  bars(0);
  mode("connect", tries > 1 ? "RECONNECTING" : "CONNECTING", tries > 5 ? "Is the game running? Same Wi-Fi?" : "");
  clearTimeout(timer);
  timer = setTimeout(connect, wait);
}

function handle(m) {
  if (m.t === "a") { const r = performance.now() - m.ts; rtt = rtt ? rtt * 0.8 + r * 0.2 : r; bars(rtt); }
  else if (m.t === "slot") {
    tries = 0; slot = m.p; screenName = m.scr; paint(m.c); $("pnum").textContent = "P" + m.p; lap(0); show();
  }
  else if (m.t === "scr") { screenName = m.v; out = false; status(""); show(); }
  else if (m.t === "wait") { tries = 0; slot = 0; mode("wait", m.v, "You will be let in as soon as there is room."); }
  else if (m.t === "hud") { if (m.s !== undefined) status(m.s); if (m.out && !out) { out = true; show(); } }
  else if (m.t === "fx") flash(m.k, m.v);
}
function bars(ms) { $("ms").textContent = ms ? Math.round(ms) + " MS" : ""; body.dataset.net = !ms ? 0 : ms < 30 ? 4 : ms < 60 ? 3 : ms < 110 ? 2 : 1; }
// Femman: avklarade varv slocknar, sista varvet pulserar rött. Precis som på skärmen.
function lap(n) {
  document.querySelectorAll("#five path").forEach((p, i) => p.setAttribute("class", n < 5 && i < n - 1 ? "gone" : ""));
  body.toggleAttribute("data-last", n >= 5);
}
function status(s) {
  const m = /^LAP (\d+)\/5\s*(.*)$/.exec(s);
  lap(m ? +m[1] : 0); $("place").textContent = m ? m[2] : ""; $("info").textContent = m ? "" : s;
}
function paint(c) { // mörka färger får ljus text
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
  body.style.setProperty("--c", c); body.style.setProperty("--on", r * 0.3 + g * 0.59 + b * 0.11 < 105 ? "#f3ead9" : "#0d0b0b");
}
function splat(k) {
  const g = $("gore"), e = document.createElement("i"), s = (0.45 + k * 0.5) * innerHeight;
  e.className = "splat"; e.style.cssText = `width:${s}px;left:${Math.random() * innerWidth - s / 2}px;top:${Math.random() * innerHeight * 0.7 - s / 2}px;background-position:${Math.random() < 0.5 ? 0 : 100}% ${Math.random() < 0.5 ? 0 : 100}%`;
  while (g.childElementCount > 4) g.firstChild.remove();
  g.append(e);
  e.animate([{ opacity: 0, transform: "scale(.5)" }, { opacity: 0.95, transform: "scale(1)", offset: 0.04 }, { opacity: 0.9, offset: 0.45 }, { opacity: 0, transform: "translateY(9%)" }], 1500 + k * 900).onfinish = () => e.remove();
}
function flash(kind, v) {
  if (kind === "hit" && v > 0.35) splat(v);
  const f = $("flash"); f.className = kind === "part" ? "part" : "";
  f.getAnimations().forEach((a) => a.cancel());
  const k = kind === "hit" ? 0.35 + v * 0.65 : 1;
  const frames = kind === "hit" ? [{ opacity: k }, { opacity: 0 }] : [{ opacity: 1 }, { opacity: 0.1 }, { opacity: 1 }, { opacity: 0 }];
  f.animate(frames, { duration: kind === "crush" ? 1400 : kind === "part" ? 520 : 260 });
  if (navigator.vibrate) navigator.vibrate(kind === "crush" ? [200, 60, 400] : kind === "part" ? [70, 40, 70] : Math.round(20 + v * 60));
}

// --- Ratt: tar tag där tummen landar, dra i sidled
const stick = $("stick"), wheel = $("wheel"), SPIN = 105;
let sid = null, cx = 0;
const reach = () => Math.min(innerHeight * 0.46, 190) * 0.42; // så långt tummen behöver dras för fullt utslag
stick.addEventListener("pointerdown", (e) => {
  if (sid !== null) return;
  sid = e.pointerId; stick.setPointerCapture(sid);
  const r = stick.getBoundingClientRect(), R = reach() * 1.1;
  cx = Math.min(Math.max(e.clientX, r.left + R), r.right - R);
  wheel.classList.add("held"); steer(e);
});
function steer(e) {
  const v = Math.max(-1, Math.min(1, (e.clientX - cx) / reach())), a = Math.abs(v); // dödzon + mjukare kring mitten
  input.x = a < 0.08 ? 0 : Math.sign(v) * Math.pow((a - 0.08) / 0.92, 1.3);
  wheel.style.transform = `rotate(${v * SPIN}deg)`;
}
function straight() { sid = null; input.x = 0; wheel.classList.remove("held"); wheel.style.transform = ""; }
stick.addEventListener("pointermove", (e) => { if (e.pointerId === sid) steer(e); });
const letGo = (e) => { if (e.pointerId === sid) straight(); };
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
function release() { straight(); feet.clear(); press(); }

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
// Bilderna som först syns under ett lopp hämtas direkt, så att de aldrig laddas mitt i körningen
const early = ["wheel", "wheel_c", "gas", "brake", "drift", "drift_c", "hand"].map((n) => { const i = new Image(); i.src = `/${n}.webp`; return i; });
