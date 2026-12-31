extends Node
## Läser config/quality_profiles.json. Ordning: --profile=X > sparat val > plattformens standard.

signal changed

const PATH := "res://config/quality_profiles.json"
const SAVE := "user://settings.json"

var profiles := {}
var active := ""
var p := {}
var scale := 1.0 ## 3D-upplösning just nu, sänks av watch() om datorn inte hinner med
var _t := 0.0
var _n := 0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	profiles = data.profiles
	var pick: String = data.default_by_platform.get(OS.get_name(), "mac_60fps")
	if FileAccess.file_exists(SAVE):
		var s: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if s is Dictionary and profiles.has(s.get("profile", "")):
			pick = s.profile
	var forced := arg("profile")
	if profiles.has(forced):
		pick = forced
	use(pick, false)


static func arg(key: String) -> String:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return ""


func use(name_: String, save := true) -> void:
	if not profiles.has(name_):
		return
	active = name_
	p = profiles[name_].duplicate()
	for o in arg("set").split(",", false): # t.ex. --set=ssr:0,msaa:2 vid felsökning
		var k := o.get_slice(":", 0)
		if p.has(k):
			p[k] = type_convert(float(o.get_slice(":", 1)), typeof(p[k]))
	scale = _start_scale()
	Engine.max_fps = int(p.max_fps)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if p.vsync else DisplayServer.VSYNC_DISABLED)
	RenderingServer.directional_shadow_atlas_set_size(int(p.shadow_size), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p.shadow_quality))
	if save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"profile": name_}))
	changed.emit()


## Retinaskärmar i helskärm har tre gånger så många bildpunkter som 1080p: börja på en 3D-storlek som håller.
func _start_scale() -> float:
	var s: float = p.viewport_scale
	if float(p.max_mpx) > 0.0:
		var w := Vector2(DisplayServer.window_get_size())
		s = minf(s, sqrt(float(p.max_mpx) * 1e6 / maxf(w.x * w.y, 1.0)))
	return maxf(s, float(p.min_scale))


func toggle() -> void:
	var names := profiles.keys()
	use(names[(names.find(active) + 1) % names.size()])


func apply_viewport(vp: Viewport) -> void:
	scale = minf(scale, _start_scale()) # fönstret kan ha blivit större sedan profilen valdes
	_rescale(vp)
	vp.msaa_3d = int(p.msaa) as Viewport.MSAA
	vp.mesh_lod_threshold = 2.0 # fyra små vyer: ingen ser skillnaden, grafikkortet gör det
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if p.smaa else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_8X if p.viewport_scale >= 1.0 else Viewport.ANISOTROPY_4X


func _rescale(vp: Viewport) -> void:
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale
	vp.fsr_sharpness = 0.4


## Ny start: räkna inte laddningshacket.
func settle() -> void:
	_t = -4.0
	_n = 0


## Hellre lite mjukare bild än hack: sänker 3D-upplösningen stegvis under 56 FPS.
func watch(dt: float, vps: Array) -> void:
	_t += dt
	if _t <= 0.0:
		return
	_n += 1
	if _t < 1.5:
		return
	var fps := _n / _t
	_t = 0.0
	_n = 0
	if fps < 56.0 and scale > float(p.min_scale):
		scale = maxf(float(p.min_scale), scale - (0.15 if fps < 45.0 else 0.08))
		for v in vps:
			_rescale(v)
