extends Node
## Provar den automatiska kvaliteten med påhittad bildfrekvens. Körs av tools/smoke_test.sh.

func run(fps: float, secs: float) -> void:
	var v: Array = [$V]
	for i in int(fps * secs):
		Quality.watch(1.0 / fps, v)


func _ready() -> void:
	var v := SubViewport.new()
	v.name = "V"
	add_child(v)
	var bad: Array[String] = []
	Quality.use("pc_ultra", false)
	Quality.apply_viewport(v)
	var start := Quality.scale
	run(60, 30) # starkt kort (--gpu-ms=4): skarpare
	var top := Quality.scale
	if top <= start: bad.append("höjde inte skärpan")
	if not Quality.p.ssil: bad.append("tog bort effekter i onödan")
	run(50, 20) # orkar inte: ner till normal skärpa, sedan bort med effekter
	if Quality.scale > 1.0: bad.append("sänkte inte skärpan")
	if Quality.p.ssil or Quality.p.lamp_shadows: bad.append("stängde inte av effekter")
	var low := Quality.scale
	if low < float(Quality.p.min_scale) - 0.001: bad.append("för låg upplösning")
	run(60, 30) # får inte pendla upp igen
	if Quality.scale > maxf(1.0, low) + 0.001: bad.append("pendlar")
	print("KVALITETSPROV %s: %.2f -> %.2f -> %.2f -> %.2f" % ["GODKÄNT" if bad.is_empty() else "UNDERKÄNT " + ", ".join(bad), start, top, low, Quality.scale])
	get_tree().quit(0 if bad.is_empty() else 1)
