extends Node
## Lägger på hämtad uppdatering innan resten av spelet laddas.
## MÅSTE vara första autoload och får inte nämna andra klasser: allt som laddas
## före load_resource_pack() blir kvar i gammal version. Ändras den här filen
## eller project.godot krävs en ny nedladdning ("shell" i version.json byts då).

const DIR := "user://update/"
const STATE := DIR + "state.json"
const MAX_TRIES := 3

var base := {} ## versionen i den nedladdade filen
var current := {} ## versionen som körs
var patched := false


func _init() -> void:
	base = read("res://version.json")
	current = base
	if not OS.has_feature("editor"):
		_apply()
	print("BLOCK FIVE %s%s" % [title(current), " (uppdaterad från %s)" % base.get("version") if patched else ""])


func _apply() -> void:
	var st := read(STATE)
	if not st.has("file"):
		return
	var path := DIR + String(st.file).get_file()
	if st.get("shell") != base.get("shell") or not newer(st.get("version"), base.get("version")) \
			or not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != st.get("sha256"):
		write({}) # gammal eller skadad: kör versionen som laddades ner
		return
	if int(st.get("tries", 0)) >= MAX_TRIES:
		print("Uppdatering %s startar inte, går tillbaka till %s" % [st.version, base.get("version")])
		write({"bad": st.version})
		return
	st.tries = int(st.get("tries", 0)) + 1
	write(st)
	if ProjectSettings.load_resource_pack(path, true):
		current = read("res://version.json")
		patched = true


## Spelet kom igång: uppdateringen är godkänd.
func confirm() -> void:
	var st := read(STATE)
	if patched and int(st.get("tries", 0)) > 0:
		st.tries = 0
		write(st)


func _exit_tree() -> void:
	confirm()


static func title(v: Dictionary) -> String:
	return "%s – %s" % [v.get("version", "?"), v.get("name", "")]


static func newer(a: Variant, b: Variant) -> bool:
	var x := str(a).split(".")
	var y := str(b).split(".")
	if x.size() != 3 or y.size() != 3:
		return false
	for i in 3:
		if int(x[i]) != int(y[i]):
			return int(x[i]) > int(y[i])
	return false


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary:
		return {}
	return j.data


static func write(d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
