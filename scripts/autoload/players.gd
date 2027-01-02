extends Node
## Alla spelplatser och all inmatning. Tangentbordet (kb) är ALLTID P1 lokalt och hos
## värden, även om en telefon eller handkontroll också är kopplad dit. Ansluter man
## till någon annans spel får tangentbordet den plats värden delar ut.

signal menu(slot: PlayerSlot, action: String) ## up/down/left/right/ok/back/prev/next/high/low/mirror/preset/mode/test/done
signal roster_changed

const SAVE := "user://rigs.json"
const KEYS := {
	KEY_W: "up", KEY_UP: "up", KEY_S: "down", KEY_DOWN: "down", KEY_A: "left", KEY_LEFT: "left", KEY_D: "right", KEY_RIGHT: "right",
	KEY_SPACE: "ok", KEY_ENTER: "done", KEY_KP_ENTER: "done", KEY_BACKSPACE: "back", KEY_X: "back", KEY_DELETE: "back",
	KEY_Q: "prev", KEY_E: "next", KEY_R: "high", KEY_F: "low", KEY_M: "mirror", KEY_P: "preset", KEY_T: "test", KEY_B: "mode",
}
const PAD := {
	JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
	JOY_BUTTON_A: "ok", JOY_BUTTON_B: "back", JOY_BUTTON_LEFT_SHOULDER: "prev", JOY_BUTTON_RIGHT_SHOULDER: "next",
	JOY_BUTTON_LEFT_STICK: "low", JOY_BUTTON_RIGHT_STICK: "high", JOY_BUTTON_Y: "preset", JOY_BUTTON_X: "mirror",
	JOY_BUTTON_BACK: "test", JOY_BUTTON_START: "done",
}

var _rumble := {} ## handkontroll -> [styrka, slutar vid ms]
var slots: Array[PlayerSlot] = []
var difficulty := "Dusk"
var kb: PlayerSlot ## platsen som har tangentbordet
var _saved := {"rigs": [null, null, null, null], "unlocked": [{}, {}, {}, {}]}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	for i in 4:
		slots.append(null)
	_load_rigs()
	for i in 4:
		slots[i] = _fresh(i)
	kb = slots[0]
	kb.source = "keyboard"


func _fresh(i: int) -> PlayerSlot:
	var s := PlayerSlot.new()
	s.index = i
	s.home = i
	s.color_id = i
	s.preset = i
	s.build = Build.preset(Build.PRESETS.keys()[i])
	if _saved.rigs[i] is Array:
		var b := Build.from_list(_saved.rigs[i])
		if b.wheel_count() >= 2:
			s.build = b
	if _saved.unlocked[i] is Dictionary:
		s.unlocked = _saved.unlocked[i].duplicate(true)
	return s


## Ansluten till en värd: flytta mina spelare till platserna värden delade ut.
func go_online(map: Dictionary) -> void:
	var old := slots.duplicate()
	var move := {}
	for i in 4:
		slots[i] = _fresh(i)
	for s in old:
		if map.has(s.index) and s.local() and not s.is_bot():
			var to: int = clampi(map[s.index], 0, 3)
			move[s.index] = to
			s.index = to
			slots[to] = s
	Phones.remap(move)
	roster_changed.emit()


## Tillbaka till lokalt spel: mina egna spelare får sina vanliga platser.
func go_offline() -> void:
	var old := slots.duplicate()
	var move := {}
	for i in 4:
		slots[i] = _fresh(i)
	for s in old:
		if s.local():
			if slots[s.home].active(): # två om samma plats: ta en ledig
				for i in 4:
					if not slots[i].active():
						s.home = i
						break
			move[s.index] = s.home
			s.index = s.home
			s.color_id = s.home
			s.ready = false
			slots[s.home] = s
	if not kb.active() or slots[kb.home] != kb:
		kb = slots[0]
		if not kb.active():
			kb.source = "keyboard"
	Phones.remap(move)
	roster_changed.emit()


func active() -> Array[PlayerSlot]:
	return slots.filter(func(s): return s.active())


func set_source(i: int, source: String, device := -1) -> void:
	slots[i].source = source
	slots[i].device = device
	slots[i].what = ""
	slots[i].ready = false
	slots[i].set_meta("claim", Time.get_ticks_msec())
	slots[i].connected = true
	slots[i].clear_input()
	roster_changed.emit()


## Lediga platser delas ut P2, P3, P4 och sist P1 (tangentbordet).
func free_slot() -> int:
	var i := free_for_guest()
	if i < 0 and kb.source == "keyboard":
		return kb.index
	return i


## Plats för en ny spelare utan att röra tangentbordet: tom i första hand, sedan en bot.
func free_for_guest() -> int:
	for i in [1, 2, 3, 0]:
		if not slots[i].active():
			return i
	for i in [1, 2, 3, 0]:
		if slots[i].is_bot():
			return i
	return -1


func _physics_process(_dt: float) -> void:
	for s in slots:
		if s.source == "gamepad":
			s.steer = _dead(Input.get_joy_axis(s.device, JOY_AXIS_LEFT_X))
			s.steer *= lerpf(0.55, 1.0, absf(s.steer)) # fint kring mitten, fullt utslag i kanten
			s.gas = Input.get_joy_axis(s.device, JOY_AXIS_TRIGGER_RIGHT)
			s.brake = Input.get_joy_axis(s.device, JOY_AXIS_TRIGGER_LEFT)
			if Input.is_joy_button_pressed(s.device, JOY_BUTTON_A):
				s.gas = 1.0
			if Input.is_joy_button_pressed(s.device, JOY_BUTTON_X):
				s.brake = 1.0
			s.handbrake = Input.is_joy_button_pressed(s.device, JOY_BUTTON_B)
	var p1 := kb
	if p1.source == "bot" or not p1.active():
		return
	var l := _key(KEY_A) or _key(KEY_LEFT)
	var r := _key(KEY_D) or _key(KEY_RIGHT)
	var g := _key(KEY_W) or _key(KEY_UP)
	var b := _key(KEY_S) or _key(KEY_DOWN)
	var h := _key(KEY_SPACE)
	if p1.source == "keyboard" or l or r or g or b or h:
		p1.steer = float(r) - float(l)
		p1.gas = float(g)
		p1.brake = float(b)
		p1.handbrake = h


func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


## Skakar spelarens handkontroll. En svag skakning tar aldrig över en stark som pågår.
func rumble(s: PlayerSlot, weak: float, strong: float, sec: float) -> void:
	if s.source != "gamepad" or s.device < 0:
		return
	var now := Time.get_ticks_msec()
	var on: Array = _rumble.get(s.device, [0.0, 0])
	if now < int(on[1]) and weak + strong < float(on[0]):
		return
	_rumble[s.device] = [weak + strong, now + int(sec * 1000.0)]
	Input.start_joy_vibration(s.device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), sec)


func _dead(v: float) -> float:
	return 0.0 if absf(v) < 0.12 else signf(v) * (absf(v) - 0.12) / 0.88


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		var a: String = KEYS.get(e.physical_keycode, "")
		if a != "" and kb.human():
			if e.echo and not a in ["up", "down", "left", "right"]:
				return
			menu.emit(kb, a)
	elif e is InputEventJoypadButton and e.pressed:
		var a2: String = PAD.get(e.button_index, "")
		for s in slots:
			if s.source == "gamepad" and s.device == e.device:
				if a2 != "":
					menu.emit(s, a2)
				return
		if e.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
			_join_pad(e.device)


## Handkontroll som fallback: tar i första hand över en telefonplats som tappat kontakten.
func _join_pad(device: int) -> void:
	for s in slots:
		if s.source == "phone" and not s.connected:
			set_source(s.index, "gamepad", device)
			return
	if Phones.joinable:
		var i := free_slot()
		if i >= 0:
			set_source(i, "gamepad", device)


## Bara den här datorns egna bilar sparas.
func save_rigs() -> void:
	if Quality.arg("no-save") != "":
		return
	for s in slots:
		if s.local():
			_saved.rigs[s.home] = s.build.to_list()
			_saved.unlocked[s.home] = s.unlocked
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_saved))


func _load_rigs() -> void:
	if not FileAccess.file_exists(SAVE):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary:
		return
	for k in _saved:
		var l: Variant = d.get(k)
		if l is Array:
			for i in mini(4, l.size()):
				_saved[k][i] = l[i]
