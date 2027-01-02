extends Node
## Lokal server för telefonkontrollerna: HTTP (sidan) + WebSocket (styrningen).
## Körs INUTI spelet, så ingen extra installation behövs – varken på Mac eller PC.

signal clients_changed

const WEB := "res://qr_controller/web/"
const FILES := {"/": ["index.html", "text/html"], "/app.js": ["app.js", "text/javascript"], "/style.css": ["style.css", "text/css"], "/font.ttf": ["font.bin", "font/ttf"]}
const PICS: Array[String] = ["wheel", "wheel_c", "gas", "brake", "drift", "drift_c", "floor", "splats", "drips", "hand", "paint", "title", "worn"] ## /namn.webp, från tools/build_phone.py
const BASE_PORT := 5055
const RATE_MS := 1000.0 / 30.0
const MENU: Array[String] = ["up", "down", "left", "right", "ok", "back", "prev", "next", "high", "low", "mirror", "preset", "mode", "test", "done"]
const MAX_CONNS := 48 # fyra mobiler hämtar sex bilder åt gången

var joinable := true
var p1_prefers_phone := false
var screen := "lobby"
var port := 0
var ip := ""
var url := ""
var clients: Array[Dictionary] = []
var _http := TCPServer.new()
var _ws := TCPServer.new()
var _conns: Array[Dictionary] = []
var _retry := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Quality.arg("no-server") != "":
		return
	for i in 10:
		var p := BASE_PORT + i * 2
		if _http.listen(p) == OK:
			if _ws.listen(p + 1) == OK:
				port = p
				break
			_http.stop()
	ip = lan_ip()
	url = "http://%s:%d" % [ip, port]
	if port == 0:
		push_warning("QR-servern hittade ingen ledig port, telefoner kan inte ansluta")


## Datorns adress på hemmanätet. Hoppar över VPN, Docker och virtuella kort.
static func lan_ip() -> String:
	var forced := Quality.arg("ip")
	if forced != "":
		return forced
	var best := "127.0.0.1"
	var score := 0
	for f in IP.get_local_interfaces():
		var nm := (str(f.name) + " " + str(f.friendly)).to_lower()
		for a in f.addresses:
			if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
				continue
			var s := 1
			if a.begins_with("192.168."):
				s = 5
			elif a.begins_with("10."):
				s = 4
			elif a.begins_with("172."):
				s = 3
			for bad in ["utun", "tun", "bridge", "vethernet", "docker", "virtual", "vmnet", "vbox", "wsl", "tailscale", "zerotier"]:
				if nm.contains(bad):
					s -= 4
			if nm.begins_with("en0") or nm.contains("wi-fi") or nm.contains("wlan"):
				s += 1
			if s > score:
				score = s
				best = a
	return best


func set_screen(s: String) -> void:
	screen = s
	joinable = s in ["lobby", "garage", "results"]
	for c in clients:
		if c.slot >= 0:
			_send(c, {"t": "scr", "v": s})


func send_hud(slot: int, d: Dictionary) -> void:
	d["t"] = "hud"
	for c in clients:
		if c.slot == slot:
			_send(c, d)


## kind: hit | part | crush. Ger kantblink och vibration i mobilen.
func haptic(slot: int, kind: String, v: float) -> void:
	for c in clients:
		if c.slot == slot:
			_send(c, {"t": "fx", "k": kind, "v": snappedf(v, 0.01)})


func client_for(slot: int) -> Dictionary:
	for c in clients:
		if c.slot == slot:
			return c
	return {}


func _send(c: Dictionary, d: Dictionary) -> void:
	var w: WebSocketPeer = c.ws
	if w.get_ready_state() == WebSocketPeer.STATE_OPEN and w.get_current_outbound_buffered_amount() < 32768:
		w.send_text(JSON.stringify(d))


func _process(dt: float) -> void:
	if port == 0:
		return
	_serve_http()
	while _ws.is_connection_available():
		var tcp := _ws.take_connection()
		if clients.size() >= MAX_CONNS:
			tcp.disconnect_from_host()
			continue
		tcp.set_no_delay(true)
		var w := WebSocketPeer.new()
		w.inbound_buffer_size = 16384
		w.max_queued_packets = 128
		if w.accept_stream(tcp) == OK:
			clients.append({"ws": w, "slot": -1, "token": "", "seq": -1, "got": 0, "lost": 0, "jitter": 0.0, "rtt": 0.0,
				"last": Time.get_ticks_msec(), "born": Time.get_ticks_msec(), "window": []})
	_retry += dt
	var again := _retry > 1.0
	if again:
		_retry = 0.0
	for i in range(clients.size() - 1, -1, -1):
		var c := clients[i]
		var w: WebSocketPeer = c.ws
		w.poll()
		while w.get_ready_state() == WebSocketPeer.STATE_OPEN and w.get_available_packet_count() > 0:
			var pkt := w.get_packet()
			if pkt.size() < 1024 and w.was_string_packet():
				_message(c, pkt.get_string_from_utf8())
		var silent := Time.get_ticks_msec() - int(c.last)
		if c.slot >= 0 and silent > 400:
			Players.slots[c.slot].clear_input()
		if w.get_ready_state() == WebSocketPeer.STATE_CLOSED or silent > 4000:
			w.close()
			clients.remove_at(i)
			_lost(c)
		elif again and c.slot < 0 and c.token != "":
			_assign(c)
	if again:
		_drop_ghosts()


func _lost(c: Dictionary) -> void:
	if c.slot < 0:
		return
	var s := Players.slots[c.slot]
	if s.source == "phone" or (s == Players.kb and s.source == "keyboard"):
		s.connected = s.source != "phone"
		s.clear_input()
		s.set_meta("lost_at", Time.get_ticks_msec())
	clients_changed.emit()


## I lobbyn släpps en övergiven plats efter 10 s. Under race hålls den.
func _drop_ghosts() -> void:
	if screen != "lobby":
		return
	for s in Players.slots:
		if s.source == "phone" and not s.connected and Time.get_ticks_msec() - int(s.get_meta("lost_at", 0)) > 10000:
			Players.set_source(s.index, "keyboard" if s == Players.kb else "")
			s.remove_meta("token")


func _assign(c: Dictionary) -> void:
	var slot := -1
	for s in Players.slots:
		if s.get_meta("token", "") == c.token and (s.source == "phone"):
			slot = s.index
	if slot >= 0: # samma telefon igen: ta över den gamla uppkopplingen
		for o in clients:
			if o != c and o.slot == slot:
				o.slot = -1
				o.token = ""
				o.ws.close()
	elif joinable:
		if p1_prefers_phone and Players.kb.source == "keyboard":
			slot = Players.kb.index
		else:
			slot = Players.free_slot()
		if slot >= 0:
			Players.set_source(slot, "phone")
			Players.slots[slot].set_meta("token", c.token)
	if slot < 0:
		_send(c, {"t": "wait", "v": "FULL" if joinable else "RACE IN PROGRESS"})
		return
	c.slot = slot
	Players.slots[slot].connected = true
	tell_slot(slot)
	clients_changed.emit()


## Spelarna fick nya platser (gick online eller offline). move: gammalt -> nytt index.
func remap(move: Dictionary) -> void:
	for c in clients:
		if c.slot >= 0:
			c.slot = move.get(c.slot, -1)
			if c.slot >= 0:
				tell_slot(c.slot)
	clients_changed.emit()


## Platsen togs av någon annan online: telefonen får försöka på nytt.
func release(slot: int) -> void:
	for c in clients:
		if c.slot == slot:
			c.slot = -1
	if Players.slots[slot].has_meta("token"):
		Players.slots[slot].remove_meta("token")


func tell_slot(slot: int) -> void:
	var s := Players.slots[slot]
	for c in clients:
		if c.slot == slot:
			_send(c, {"t": "slot", "p": slot + 1, "c": "#" + s.color().to_html(false), "scr": screen})


func _num(d: Dictionary, k: String, lo: float, hi: float) -> float:
	var v: Variant = d.get(k, 0.0)
	return clampf(float(v), lo, hi) if (v is float or v is int) else 0.0


func _message(c: Dictionary, text: String) -> void:
	var d: Variant = JSON.parse_string(text)
	if not d is Dictionary:
		return
	var now := Time.get_ticks_msec()
	match d.get("t", ""):
		"hello":
			c.last = now
			var tok: Variant = d.get("token", "")
			if c.token == "" and tok is String and tok.length() >= 8 and tok.length() <= 64:
				c.token = tok
				_assign(c)
		"i":
			var seq := int(_num(d, "s", 0, 1e12))
			if c.slot < 0 or seq <= c.seq: # gammalt eller dubblerat paket
				c.last = now
				return
			var gap: int = seq - c.seq - 1 if c.seq >= 0 else 0
			c.window.append([now, mini(gap, 200)])
			while c.window.size() > 150:
				c.window.pop_front()
			if c.got > 0:
				var dev := absf((now - c.last) - RATE_MS * (gap + 1))
				c.jitter = lerpf(c.jitter, dev, 0.06)
			c.seq = seq
			c.got += 1
			c.last = now
			c.rtt = _num(d, "r", 0, 9999)
			var s := Players.slots[c.slot]
			if s.source == "phone":
				s.steer = _num(d, "x", -1, 1)
				s.gas = _num(d, "g", 0, 1)
				s.brake = _num(d, "b", 0, 1)
				s.handbrake = _num(d, "h", 0, 1) > 0.5
			if seq % 5 == 0:
				_send(c, {"t": "a", "ts": _num(d, "ts", 0, 1e15)})
		"k":
			c.last = now
			if c.slot >= 0 and d.get("k", "") in MENU:
				Players.menu.emit(Players.slots[c.slot], d.k)


## Andel tappade styrpaket (0..1) över de senaste fem sekunderna.
func drop_rate(c: Dictionary) -> float:
	var lost := 0
	for w in c.window:
		lost += w[1]
	return float(lost) / maxf(1.0, lost + c.window.size())


func _serve_http() -> void:
	while _http.is_connection_available():
		var t := _http.take_connection()
		if _conns.size() >= MAX_CONNS:
			t.disconnect_from_host()
		else:
			_conns.append({"tcp": t, "buf": PackedByteArray(), "out": PackedByteArray(), "at": 0, "t": Time.get_ticks_msec(), "done": false})
	for i in range(_conns.size() - 1, -1, -1):
		var c := _conns[i]
		var tcp: StreamPeerTCP = c.tcp
		tcp.poll()
		var age := Time.get_ticks_msec() - int(c.t)
		if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED or age > 3000 or c.buf.size() > 8192:
			tcp.disconnect_from_host()
			_conns.remove_at(i)
			continue
		var n := tcp.get_available_bytes()
		if n > 0 and not c.done:
			c.buf.append_array(tcp.get_data(mini(n, 8192))[1])
			var req: String = c.buf.get_string_from_ascii()
			if req.contains("\r\n\r\n"):
				c.out = _reply(req)
				c.done = true
		if c.done and c.at < c.out.size(): # en bit i taget, så att en seg mobil aldrig stoppar spelet
			var sent: Array = tcp.put_partial_data(c.out.slice(c.at, c.at + 65536))
			if sent[0] == OK and sent[1] > 0:
				c.at += sent[1]
				c.t = Time.get_ticks_msec() - (2000 if c.at >= c.out.size() else 0) # allt skickat: låt det hinna fram, stäng sedan


func _reply(req: String) -> PackedByteArray:
	var path := req.get_slice(" ", 1).get_slice("?", 0)
	var code := "404 Not Found"
	var type := "text/plain"
	var body := "Not found".to_utf8_buffer()
	if req.begins_with("GET ") and path.ends_with(".webp") and path.trim_prefix("/").trim_suffix(".webp") in PICS: # bara filerna i listorna går att hämta
		body = FileAccess.get_file_as_bytes(WEB + path.get_file().get_basename() + ".bin")
		code = "200 OK"
		type = "image/webp"
	elif req.begins_with("GET ") and FILES.has(path):
		body = FileAccess.get_file_as_bytes(WEB + FILES[path][0])
		if path != "/font.ttf":
			body = body.get_string_from_utf8().replace("{{WS_PORT}}", str(port + 1)).to_utf8_buffer()
		code = "200 OK"
		type = FILES[path][1]
	var head := "HTTP/1.1 %s\r\nContent-Type: %s; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n" % [code, type, body.size()]
	return head.to_utf8_buffer() + body
