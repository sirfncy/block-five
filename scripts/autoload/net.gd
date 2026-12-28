extends Node
## Online: en spelare är värd, de andra ansluter med rumskod. Ingen extern server.
##
## Varje dator kör fysiken för SINA egna bilar (ingen fördröjning i ratten).
## Värden bestämmer allt gemensamt: platser, faser, tid, svärm och zombies.
## Allt som kommer från en annan dator räknas som opålitligt och kontrolleras.

signal changed
signal goto(phase: String, data: Dictionary) ## klient: värden byter skärm
signal left(reason: String) ## klient: anslutningen tog slut

enum { OFF, HOST, JOINING, CLIENT }
const PORT := 5077
const ABC := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const WHAT: Array[String] = ["keyboard", "phone", "gamepad", "bot"]

var state := OFF
var phase := "lobby"
var phase_no := 0
var port := 0
var code := ""
var internet := "" ## "", working, open, failed
var internet_code := ""
var internet_msg := ""
var peers := {} ## peer-id -> {joined, loaded}
var race: RaceNet
var lag_ms := 0.0 ## bara för test: --net-lag=80
var bytes_out := 0

var _t := 0.0
var _join_t := 0.0
var _sent := ["", "", "", ""]
var _roster_sig := ""
var _upnp_thread: Thread
var _upnp: UPNP
var _later: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	lag_ms = float(Quality.arg("net-lag")) if Quality.arg("net-lag") else 0.0
	var sm := multiplayer as SceneMultiplayer
	sm.server_relay = false # klienter pratar bara med värden
	multiplayer.peer_connected.connect(func(id: int): if state == HOST: peers[id] = {"joined": false, "loaded": false, "t": Time.get_ticks_msec()})
	multiplayer.peer_disconnected.connect(_peer_gone)
	multiplayer.connected_to_server.connect(_say_hello)
	multiplayer.connection_failed.connect(func(): _drop("FICK INGEN KONTAKT MED VÄRDEN"))
	multiplayer.server_disconnected.connect(func(): _drop("VÄRDEN AVSLUTADE"))


func online() -> bool:
	return state == HOST or state == CLIENT


func is_host() -> bool:
	return state == HOST


## Offline eller värd = den här datorn bestämmer.
func rules() -> bool:
	return state != CLIENT


func joined() -> int:
	return peers.values().filter(func(p): return p.joined).size()


# ---------------------------------------------------------------- starta / ansluta

func host() -> bool:
	leave()
	for i in 10:
		var p := ENetMultiplayerPeer.new()
		if p.create_server(PORT + i, 3) == OK:
			port = PORT + i
			multiplayer.multiplayer_peer = p
			state = HOST
			code = make_code(Phones.lan_ip(), port)
			_roster_sig = ""
			changed.emit()
			return true
	internet_msg = "INGEN LEDIG PORT"
	changed.emit()
	return false


## Tar en rumskod eller en adress (192.168.1.20 eller 192.168.1.20:5077).
func join(text: String) -> String:
	leave()
	var a := parse(text)
	if a.is_empty():
		return "KODEN STÄMMER INTE – KOLLA ALLA TIO TECKEN"
	var p := ENetMultiplayerPeer.new()
	if p.create_client(a.ip, a.port) != OK:
		return "KAN INTE ANSLUTA TILL ADRESSEN"
	multiplayer.multiplayer_peer = p
	state = JOINING
	_join_t = 0.0
	changed.emit()
	return ""


func leave() -> void:
	_close_upnp()
	var was := state
	if was != OFF:
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	state = OFF
	phase = "lobby"
	peers.clear()
	_later.clear()
	_sent = ["", "", "", ""]
	code = ""
	internet_msg = ""
	if was == HOST or was == CLIENT:
		Players.go_offline()
	if was != OFF:
		changed.emit()


func _drop(reason: String) -> void:
	if state == OFF:
		return
	leave()
	left.emit(reason)


func _exit_tree() -> void:
	_close_upnp()


# ---------------------------------------------------------------- rumskod

## IPv4 + port + kontrollsiffra = tio tecken utan I, L, O och U.
static func make_code(ip: String, p: int) -> String:
	var v := 0
	for q in ip.split("."):
		v = v * 256 + int(q)
	v = v * 65536 + p
	v = v * 4 + _check(v)
	var s := ""
	for i in 10:
		s = ABC[v & 31] + s
		v >>= 5
	return s.insert(5, "-")


static func _check(v: int) -> int:
	return (v ^ (v >> 7) ^ (v >> 19) ^ (v >> 31)) & 3


static func parse(text: String) -> Dictionary:
	var t := text.strip_edges()
	var host_ := t.get_slice(":", 0)
	if host_.is_valid_ip_address() and t.count(":") <= 1:
		var p := int(t.get_slice(":", 1)) if t.contains(":") else PORT
		return {"ip": host_, "port": p} if p > 0 and p < 65536 else {}
	var c := t.to_upper().replace("-", "").replace(" ", "").replace("O", "0").replace("I", "1").replace("L", "1")
	if c.length() != 10:
		return {}
	var v := 0
	for ch in c:
		var k := ABC.find(ch)
		if k < 0:
			return {}
		v = v * 32 + k
	var chk := v & 3
	v >>= 2
	if _check(v) != chk or v >= 1 << 48:
		return {}
	var ip := v >> 16
	return {"ip": "%d.%d.%d.%d" % [ip >> 24 & 255, ip >> 16 & 255, ip >> 8 & 255, ip & 255], "port": v & 65535}


## Tailscale och liknande ger datorn en 100.64–100.127-adress som fungerar över internet.
static func tailnet_ip() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("100."):
			var b := int(a.get_slice(".", 1))
			if b >= 64 and b < 128:
				return a
	return ""


# ---------------------------------------------------------------- internet via UPnP

## Ber hemmaroutern släppa in spelets UDP-port. Görs bara när värden trycker på knappen.
func open_internet() -> void:
	if state != HOST or internet == "working":
		return
	internet = "working"
	internet_msg = "FRÅGAR ROUTERN…"
	changed.emit()
	_upnp_thread = Thread.new()
	_upnp_thread.start(_upnp_work.bind(port))


func _upnp_work(p: int) -> void:
	var u := UPNP.new()
	var ext := ""
	if u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		var r := u.add_port_mapping(p, p, "BLOCK FIVE", "UDP", 14400)
		if r != UPNP.UPNP_RESULT_SUCCESS:
			r = u.add_port_mapping(p, p, "BLOCK FIVE", "UDP", 0)
		if r == UPNP.UPNP_RESULT_SUCCESS:
			ext = u.query_external_address()
	_upnp_done.call_deferred(u, ext, p)


func _upnp_done(u: UPNP, ext: String, p: int) -> void:
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	if state != HOST:
		return
	if ext.is_valid_ip_address() and not private_ip(ext):
		_upnp = u
		internet = "open"
		internet_code = make_code(ext, p)
		internet_msg = "ÖPPET FÖR INTERNET"
	else:
		internet = "failed"
		internet_msg = "OPERATÖREN DELAR IP-ADRESS – ANVÄND TAILSCALE" if ext != "" else "ROUTERN SA NEJ – ÖPPNA UDP %d I ROUTERN ELLER ANVÄND TAILSCALE" % p
	changed.emit()


static func private_ip(a: String) -> bool:
	var q := a.split(".")
	if q.size() != 4:
		return true
	var x := int(q[0])
	var y := int(q[1])
	return x == 10 or x == 127 or x == 0 or (x == 192 and y == 168) or (x == 172 and y >= 16 and y < 32) or (x == 100 and y >= 64 and y < 128) or (x == 169 and y == 254)


func _close_upnp() -> void:
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	if _upnp:
		_upnp.delete_port_mapping(port, "UDP")
		_upnp = null
	internet = ""
	internet_code = ""


# ---------------------------------------------------------------- platser

func _say_hello() -> void:
	var list := []
	for s in Players.slots:
		if s.local() and not s.is_bot():
			list.append(_pack(s))
	_hello.rpc_id(1, {"version": Boot.current.get("version"), "players": list})


func _pack(s: PlayerSlot) -> Dictionary:
	return {"i": s.index, "what": s.source if s.source != "net" else s.what, "color": s.color_id, "build": s.build.to_list(),
		"on": s.connected, "ready": s.ready, "sprayed": s.sprayed, "no": phase_no}


@rpc("any_peer", "call_remote", "reliable")
func _hello(d: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != HOST or not peers.has(id) or peers[id].joined:
		return
	var why := ""
	var mine := str(Boot.current.get("version"))
	if str(d.get("version")) != mine:
		why = "VÄRDEN HAR VERSION %s, DU HAR %s. STARTA OM SPELEN SÅ UPPDATERAS DE." % [mine, str(d.get("version")).left(12)]
	elif not phase in ["lobby", "garage", "results"]:
		why = "LOPPET ÄR IGÅNG – FÖRSÖK IGEN OM EN STUND"
	var want: Array = d.get("players") if d.get("players") is Array else []
	var map := {}
	if why == "":
		for e in want.slice(0, 4):
			if not e is Dictionary:
				continue
			var i := Players.free_for_guest()
			if i < 0:
				break
			_take(i, id, e)
			map[int(_n(e.get("i"), 0, 3))] = i
		if map.is_empty():
			why = "SPELET ÄR FULLT"
	if why != "":
		_reject.rpc_id(id, why)
		get_tree().create_timer(0.5).timeout.connect(func(): if state == HOST and id in multiplayer.get_peers(): multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	peers[id].joined = true
	_welcome.rpc_id(id, map, phase, phase_no)
	_roster_sig = ""
	Sfx.play("beep", 0.8, 1.3)
	changed.emit()


## En annan dators spelare tar plats i. Allt valideras.
func _take(i: int, id: int, e: Dictionary) -> void:
	var s := Players.slots[i]
	s.source = "net"
	s.peer = id
	s.connected = true
	s.ready = false
	s.sprayed = false
	s.clear_input()
	_fill(s, e)


func _fill(s: PlayerSlot, e: Dictionary) -> void:
	var w: Variant = e.get("what", "")
	s.what = w if w is String and w in WHAT else "keyboard"
	s.connected = e.get("on", true) == true
	var b: Variant = e.get("build")
	if b is Array and b.size() <= 64 and b != s.build.to_list():
		var nb := Build.from_list(b)
		if nb.wheel_count() >= 1:
			s.build = nb
	var c := int(_n(e.get("color"), 0, 4))
	if state == HOST and Players.active().any(func(o): return o != s and o.color_id == c):
		c = s.color_id
		while Players.active().any(func(o): return o != s and o.color_id == c):
			c = (c + 1) % 5
	s.color_id = c


@rpc("authority", "call_remote", "reliable")
func _reject(why: String) -> void:
	_drop.call_deferred(why)


@rpc("authority", "call_remote", "reliable")
func _welcome(map: Dictionary, phase_: String, no: int) -> void:
	if state != JOINING:
		return
	state = CLIENT
	phase_no = no
	Players.go_online(map)
	_sent = ["", "", "", ""]
	changed.emit()
	if phase_ != "lobby":
		_goto(phase_, no, {})


## Klient -> värd: min plats i ändrades (ny telefon, nytt bygge, klar, färg).
@rpc("any_peer", "call_remote", "reliable")
func _slot(d: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state != HOST or not peers.get(id, {}).get("joined", false):
		return
	var i := int(_n(d.get("i"), 0, 3))
	var s := Players.slots[i]
	var gone: bool = d.get("what", "") == ""
	if s.source == "net" and s.peer == id:
		if gone:
			if phase != "race":
				Players.set_source(i, "")
			return
		if phase != "race":
			_fill(s, d)
		if int(_n(d.get("no"), 0, 1e9)) == phase_no:
			s.ready = d.get("ready") == true
			s.sprayed = d.get("sprayed") == true
	elif not gone and phase in ["lobby", "garage", "results"] and (not s.active() or s.source == "bot"):
		_take(i, id, d)
	_roster_sig = "" # svara alltid, även om platsen var upptagen
	Players.roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _roster(list: Array, diff: String) -> void:
	if state != CLIENT or list.size() != 4:
		return
	Players.difficulty = diff if Swarm.LEVELS.has(diff) else Players.difficulty
	var me := multiplayer.get_unique_id()
	for i in 4:
		var e: Dictionary = list[i]
		var s := Players.slots[i]
		var fresh := Time.get_ticks_msec() - int(s.get_meta("claim", -9999)) < 1500
		if e.peer == me:
			if not s.local():
				_slot.rpc_id(1, {"i": i, "what": ""}) # ingen här längre: lämna tillbaka
			elif not fresh:
				s.color_id = e.color
			continue
		if s.local():
			if fresh and e.what in ["", "bot"]:
				continue
			Phones.release(i)
		if e.what == "":
			s.source = ""
		else:
			s.source = "net"
			s.peer = e.peer
			s.ready = e.ready
			s.sprayed = e.sprayed
			_fill(s, e)
	Players.roster_changed.emit()


func _sync_slots() -> void:
	if state == HOST:
		var list := []
		for s in Players.slots:
			var d := _pack(s)
			d["peer"] = s.peer if s.source == "net" else 1
			list.append(d)
		var sig := str(list) + Players.difficulty
		if sig != _roster_sig:
			_roster_sig = sig
			for id in peers:
				if peers[id].joined:
					_roster.rpc_id(id, list, Players.difficulty)
	elif state == CLIENT:
		for s in Players.slots:
			var d2 := _pack(s) if s.local() else {"i": s.index, "what": ""}
			var sig2 := str(d2)
			if sig2 != _sent[s.index]:
				var had: bool = _sent[s.index] != "" and not '"what": ""' in _sent[s.index]
				_sent[s.index] = sig2
				if s.local() or (had and s.source == ""):
					_slot.rpc_id(1, d2)


# ---------------------------------------------------------------- faser

## Värden byter skärm för alla. Anropas av main.gd.
func announce(phase_: String, data := {}) -> void:
	phase = phase_
	if state != HOST:
		return
	phase_no += 1
	for id in peers:
		peers[id].loaded = false
	_sync_slots()
	for id in peers:
		if peers[id].joined:
			_goto.rpc_id(id, phase_, phase_no, data)


@rpc("authority", "call_remote", "reliable")
func _goto(phase_: String, no: int, data: Dictionary) -> void:
	if state != CLIENT:
		return
	phase = phase_
	phase_no = no
	goto.emit(phase_, data)


@rpc("any_peer", "call_remote", "reliable")
func _loaded(no: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if state == HOST and peers.has(id) and no == phase_no:
		peers[id].loaded = true


func tell_loaded() -> void:
	if state == CLIENT:
		_loaded.rpc_id(1, phase_no)


func all_loaded() -> bool:
	return peers.values().all(func(p): return p.loaded or not p.joined)


func start_race() -> void:
	for id in peers:
		if peers[id].joined:
			_start.rpc_id(id, phase_no)


@rpc("authority", "call_remote", "reliable")
func _start(no: int) -> void:
	if state == CLIENT and no == phase_no and is_instance_valid(race):
		race.begin(rtt(1) * 0.0005)


# ---------------------------------------------------------------- loppet

func _defer(f: Callable) -> void:
	if lag_ms <= 0.0:
		f.call()
	else:
		_later.append({"t": Time.get_ticks_msec() + lag_ms, "f": f})


## Klient -> värd: mina bilar.  Värd -> klienter: allt. Får tappas på vägen.
func send_state(b: PackedByteArray) -> void:
	bytes_out += b.size()
	_defer(func():
		if state == CLIENT:
			_state.rpc_id(1, b)
		elif state == HOST:
			for id in peers:
				if peers[id].joined and peers[id].loaded:
					_state.rpc_id(id, b))


@rpc("any_peer", "call_remote", "unreliable")
func _state(b: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_instance_valid(race) and b.size() < 4096 and (state == CLIENT and id == 1 or peers.get(id, {}).get("joined", false)):
		race.receive(b, id)


## Saker som måste fram: krossad, tappad del, träffad zombie, välta stolpar.
func send_event(kind: String, d: Array, skip := 0) -> void:
	_defer(func():
		if state == CLIENT:
			_event.rpc_id(1, phase_no, kind, d)
		elif state == HOST:
			for id in peers:
				if id != skip and peers[id].joined:
					_event.rpc_id(id, phase_no, kind, d))


@rpc("any_peer", "call_remote", "reliable")
func _event(no: int, kind: String, d: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if no != phase_no or not is_instance_valid(race):
		return
	if state == HOST and not peers.get(id, {}).get("joined", false):
		return
	if race.event(kind, d, id) and state == HOST:
		send_event(kind, d, id)


func _peer_gone(id: int) -> void:
	if state != HOST:
		return
	peers.erase(id)
	for s in Players.slots:
		if s.source == "net" and s.peer == id:
			if is_instance_valid(race): # en bot tar ratten så att loppet kan fortsätta
				Players.set_source(s.index, "bot")
				race.adopt(s)
			else:
				Players.set_source(s.index, "")
	changed.emit()


func rtt(id: int) -> float:
	var e := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if e == null or (state == HOST and not id in multiplayer.get_peers()):
		return 0.0
	var p := e.get_peer(id)
	return (p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) if p else 0.0) + lag_ms * 2.0


func loss(id: int) -> float:
	var e := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var p := e.get_peer(id) if e else null
	return p.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / float(ENetPacketPeer.PACKET_LOSS_SCALE) if p else 0.0


func _process(dt: float) -> void:
	while not _later.is_empty() and _later[0].t <= Time.get_ticks_msec():
		(_later.pop_front().f as Callable).call()
	if state == JOINING:
		_join_t += dt
		if _join_t > 8.0:
			_drop("FICK INGET SVAR – ÄR KODEN RÄTT OCH VÄRDEN IGÅNG?")
		return
	if not online():
		return
	_t += dt
	if _t < 0.1:
		return
	_t = 0.0
	_sync_slots()
	if state == HOST: # någon som ansluter men aldrig presenterar sig
		for id in peers.keys():
			if not peers[id].joined and Time.get_ticks_msec() - int(peers[id].t) > 5000:
				peers.erase(id)
				multiplayer.multiplayer_peer.disconnect_peer(id)


static func _n(v: Variant, lo: float, hi: float) -> float:
	if (v is float or v is int) and is_finite(v):
		return clampf(float(v), lo, hi)
	return lo
