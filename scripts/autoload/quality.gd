extends Node
## Läser config/quality_profiles.json. Ordning: --profile=X > sparat val > plattformens standard.

signal changed
signal trimmed ## bara ljuseffekterna har ändrats: bygg inte om något

const PATH := "res://config/quality_profiles.json"
const SAVE := "user://settings.json"

var profiles := {}
var active := ""
var p := {}
var scale := 1.0 ## 3D-upplösning just nu, sänks av watch() om datorn inte hinner med
var _t := 0.0
var _n := 0
var _roof := 9.0 ## högsta 3D-storleken som datorn har visat sig orka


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
	elif pick == "pc_ultra" and not FileAccess.file_exists(SAVE) and RenderingServer.get_video_adapter_type() != RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		pick = "pc_60fps" # inbyggd grafik: börja lägre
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
	_roof = float(p.top_scale)
	Engine.max_fps = int(p.max_fps)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if p.vsync else DisplayServer.VSYNC_DISABLED)
	RenderingServer.directional_shadow_atlas_set_size(int(p.shadow_size), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p.shadow_quality))
	RenderingServer.positional_soft_shadow_filter_set_quality(int(p.shadow_quality))
	RenderingServer.environment_set_ssao_quality(int(p.ssao_quality), true, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(1, true, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_ssr_half_size(bool(p.ssr_half))
	RenderingServer.environment_set_volumetric_fog_volume_size(int(p.fog_size), int(p.fog_depth))
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	if save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"profile": name_}))
	changed.emit()


static func _pixels() -> float:
	var w := Vector2(DisplayServer.window_get_size())
	return w.x * w.y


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
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), float(p.top_scale) > float(p.viewport_scale))
	_rescale(vp)
	vp.msaa_3d = int(p.msaa) as Viewport.MSAA
	vp.mesh_lod_threshold = 1.0 if int(p.msaa) > 1 else 2.0 # fyra små vyer: ingen ser skillnaden, grafikkortet gör det
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if p.smaa else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.anisotropic_filtering_level = (int(p.anisotropy) if p.viewport_scale >= 1.0 else 2) as Viewport.AnisotropicFiltering
	vp.positional_shadow_atlas_size = int(p.point_shadow_size)
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16


func _rescale(vp: Viewport) -> void:
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale
	vp.fsr_sharpness = 0.4


## Ny start: räkna inte laddningshacket.
func settle() -> void:
	_t = -4.0
	_n = 0


## Stäng av nästa dyra effekt. Falskt när inget finns kvar att ta bort.
func _trim() -> bool:
	for k in ["ssil", "lamp_shadows", "headlight_shadows"]:
		if p[k]:
			p[k] = type_convert(0, typeof(p[k]))
			trimmed.emit()
			return true
	return false


## Hellre lite mjukare bild än hack: sänker 3D-upplösningen stegvis under 56 FPS.
func watch(dt: float, vps: Array) -> void:
	if arg("lock") != "": # bilder och mätning: visa profilen precis som den är
		return
	_t += dt
	if _t <= 0.0:
		return
	_n += 1
	if _t < 1.5:
		return
	var fps := _n / _t
	_t = 0.0
	_n = 0
	if fps >= 56.0:
		# kraft över? Skarpare bild. Tiden finns bara på kort som kan mäta den.
		var ms := float(arg("gpu-ms")) # för prov, annars 0
		for v in vps:
			ms += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
		var up := minf(scale + 0.1, minf(_roof, sqrt(7.5e6 / maxf(_pixels(), 1.0))))
		if ms > 0.1 and ms < 8.5 and up > scale + 0.02:
			scale = up
			for v in vps:
				_rescale(v)
		return
	_roof = minf(_roof, maxf(1.0, scale - 0.1)) # orkade inte: försök inte igen
	if scale <= 1.0 and _trim(): # full skärpa först, sedan de dyraste ljuseffekterna, sist upplösningen
		_t = -0.5
		return
	if scale > float(p.min_scale):
		scale = maxf(float(p.min_scale), (maxf(1.0, scale - 0.18) if scale > 1.0 else scale - (0.15 if fps < 45.0 else 0.08)))
		for v in vps:
			_rescale(v)
