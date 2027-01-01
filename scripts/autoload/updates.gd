extends Node
## Frågar GitHub efter ny version och hämtar den i bakgrunden medan man är i lobbyn.
## Bara ändrade filer hämtas. Boot lägger på dem vid nästa start.

signal changed

const REPO := "https://github.com/sirfncy/block-five"
const PAGE := "https://sirfncy.github.io/block-five/"
const MAX_SIZE := 300_000_000
const EVERY_MS := 600_000

## "" = inget att visa, loading, ready = starta om, download = kräver ny nedladdning
var state := ""
var next := {}
var _from := "" # bara för test på den egna datorn
var _http: HTTPRequest
var _last := -EVERY_MS
var _busy := false


func _ready() -> void:
	get_tree().create_timer(4.0).timeout.connect(Boot.confirm)
	if OS.has_feature("editor") or not OS.get_name() in ["Windows", "macOS"] \
			or Quality.arg("no-update") != "" or "--bench" in OS.get_cmdline_user_args():
		set_process(false)
		return
	var t := Quality.arg("update-from")
	if t.begins_with("http://127.0.0.1:"):
		_from = t
	_http = HTTPRequest.new()
	_http.max_redirects = 5
	add_child(_http)
	_clean()
	poke()


## Anropas när lobbyn visas.
func poke() -> void:
	if _http == null or _busy or state in ["ready", "download"] or Time.get_ticks_msec() - _last < EVERY_MS:
		return
	_last = Time.get_ticks_msec()
	_busy = true
	await _check()
	_busy = false


func progress() -> float:
	return float(_http.get_downloaded_bytes()) / maxf(1.0, float(next.get("size", 1))) if state == "loading" else 0.0


func text() -> String:
	match state:
		"loading": return "DOWNLOADING %s  %d %%" % [next.version, clampi(roundi(progress() * 100.0), 0, 100)]
		"ready": return "RESTART: %s" % Boot.title(next)
		"download": return "NEW VERSION: DOWNLOAD %s" % next.version
	return ""


## Knappen i lobbyn.
func act() -> void:
	if state == "ready":
		var args := OS.get_cmdline_args()
		if OS.get_cmdline_user_args():
			args.append("--")
			args.append_array(OS.get_cmdline_user_args())
		OS.set_restart_on_exit(true, args)
		get_tree().quit()
	elif state == "download":
		OS.shell_open(PAGE)


func _set_state(s: String) -> void:
	state = s
	changed.emit()


func _get_file(url: String, to: String, timeout: float, limit: int) -> PackedByteArray:
	_http.download_file = to
	_http.timeout = timeout
	_http.body_size_limit = limit
	if _http.request(url) != OK:
		return PackedByteArray()
	var r: Array = await _http.request_completed
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return PackedByteArray()
	return r[3] if to == "" else PackedByteArray([1])


func _check() -> void:
	var body := await _get_file((_from if _from else REPO + "/releases/latest/download") + "/update.json", "", 10.0, 65536)
	var j := JSON.new()
	if body.is_empty() or j.parse(body.get_string_from_utf8()) != OK or not j.data is Dictionary:
		return # inget nät eller GitHub nere: spelet går att köra ändå
	var m: Dictionary = j.data
	var plat := OS.get_name().to_lower()
	var files: Variant = m.get("files")
	if not files is Dictionary or not files.get(plat) is Dictionary:
		return
	var ver := str(m.get("version"))
	var re := RegEx.create_from_string("^\\d{1,4}\\.\\d{1,4}\\.\\d{1,4}$")
	if re.search(ver) == null or not Boot.newer(ver, Boot.current.get("version")) or Boot.read(Boot.STATE).get("bad") == ver:
		return
	var info: Dictionary = files[plat]
	next = {"version": ver, "name": str(m.get("name")).left(40), "size": int(info.get("size", 0)), "sha256": str(info.get("sha256"))}
	if m.get("shell") != Boot.base.get("shell"):
		_set_state("download")
		return
	if next.size <= 0 or next.size > MAX_SIZE:
		return
	_set_state("loading")
	DirAccess.make_dir_recursive_absolute(Boot.DIR)
	var file := "%s.zip" % ver
	var part := Boot.DIR + file + ".part"
	var url := (_from if _from else "%s/releases/download/v%s" % [REPO, ver]) + "/update-%s.zip" % plat
	var got := await _get_file(url, part, 0.0, MAX_SIZE)
	_http.download_file = ""
	if got.is_empty() or FileAccess.get_sha256(part) != next.sha256:
		DirAccess.remove_absolute(part)
		_set_state("")
		return
	DirAccess.rename_absolute(part, Boot.DIR + file)
	Boot.write({"version": ver, "file": file, "sha256": next.sha256, "shell": Boot.base.shell, "tries": 0})
	print("Uppdatering %s hämtad, används vid nästa start" % ver)
	_set_state("ready")
	if Quality.arg("restart-when-ready") != "": # provar knappen utan skärm
		act()


## Tar bort uppdateringar som inte används längre.
func _clean() -> void:
	var keep := str(Boot.read(Boot.STATE).get("file", ""))
	for f in DirAccess.get_files_at(Boot.DIR) if DirAccess.dir_exists_absolute(Boot.DIR) else PackedStringArray():
		if f != keep and (f.ends_with(".zip") or f.ends_with(".part")):
			DirAccess.remove_absolute(Boot.DIR + f)
