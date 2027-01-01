extends Node
## Ljudmixer med en liten röstpool. Saknas en ljudfil blir det tyst, aldrig krasch.

const VOICES := 20
const SETS := {
	"metal": ["metal_1.wav", "metal_2.wav", "metal_3.wav", "clang.wav"],
	"thud": ["thud_1.wav", "thud_2.wav"],
	"glass": ["glass_1.wav", "glass_2.wav"],
	"squish": ["squish_1.wav", "squish_2.wav"],
	"crush": ["crush.wav"],
	"thunder": ["thunder_1.wav", "thunder_2.wav"],
	"spray": ["spray.wav"],
	"beep": ["beep.wav"],
	"go": ["go.wav"],
	"click": ["click.wav"],
	"zombie": ["zombie_call_1.mp3", "zombie_call_2.mp3", "zombie_call_3.mp3", "zombie_call_4.mp3",
		"zombie_call_5.mp3", "zombie_call_6.mp3", "zombie_noise_1.ogg", "zombie_noise_2.ogg", "zombie_noise_3.ogg"],
	"zombie_attack": ["zombie_fast.ogg"],
}

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name := ""
var _horde: AudioStreamPlayer
var _engines: Array[AudioStreamPlayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in SETS:
		var list: Array[AudioStream] = []
		for f in SETS[k]:
			var s := _load("res://assets/sfx/" + f)
			if s:
				list.append(s)
		_streams[k] = list
	for i in VOICES:
		_voices.append(_player(0.0))
	_music = _player(-11.0)
	_horde = _player(-60.0)
	_horde.stream = _loop(_load("res://assets/sfx/zombie_horde.ogg"))
	var eng := _loop(_load("res://assets/sfx/engine_loop.wav"))
	for i in 4:
		var e := _player(-60.0)
		e.stream = eng
		_engines.append(e)


func _load(path: String) -> AudioStream:
	return load(path) if ResourceLoader.exists(path) else null


func _player(db: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.volume_db = db
	add_child(a)
	return a


func _loop(s: AudioStream) -> AudioStream:
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	elif s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.loop = true
	return s


## loud: 0..1. Avstånd räknas av den som anropar (närmaste spelare).
func play(kind: String, loud := 1.0, pitch := 1.0) -> void:
	var list: Array = _streams.get(kind, [])
	if list.is_empty() or loud < 0.02:
		return
	var v := _voices[_next]
	_next = (_next + 1) % VOICES
	v.stream = list.pick_random()
	v.volume_db = linear_to_db(clampf(loud, 0.0, 1.5))
	v.pitch_scale = clampf(pitch * randf_range(0.9, 1.1), 0.2, 3.0)
	v.play()


func music(name_: String) -> void:
	if name_ == _music_name:
		return
	_music_name = name_
	_music.stop()
	if name_ != "":
		_music.stream = _loop(_load("res://assets/music/%s.ogg" % name_))
		if _music.stream:
			_music.play()


func horde(loud: float) -> void:
	_fade(_horde, loud)


func engine(i: int, loud: float, pitch: float) -> void:
	_engines[i].pitch_scale = clampf(pitch, 0.3, 2.6)
	_fade(_engines[i], loud)


func stop_world() -> void:
	horde(0.0)
	for i in 4:
		engine(i, 0.0, 1.0)


func _fade(a: AudioStreamPlayer, loud: float) -> void:
	if a.stream == null:
		return
	if loud < 0.01:
		if a.playing:
			a.stop()
		return
	a.volume_db = linear_to_db(loud)
	if not a.playing:
		a.play(randf() * a.stream.get_length() * 0.5)
