extends Node
## Tar bilder av alla lägen till build/shots/. Öppnar ett fönster (behövs för att rita 3D).

const OUT := "res://build/shots/"
var main: Node


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + n + ".png")


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	AudioServer.set_bus_mute(0, true)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	Players.set_source(1, "bot")
	await wait(0.2)
	await shot("1_lobby")
	Net.host()
	main._screen.open_online()
	await wait(0.3)
	await shot("1b_online")
	Net.leave()
	main.lobby()
	await wait(0.2)
	main.garage()
	await wait(0.5)
	await shot("2_garage")
	for i in 4:
		Players.set_source(i, "bot")
	main.spray()
	await wait(1.9)
	await shot("3_spray")
	main.race(false)
	await wait(1.6)
	await shot("4_nedrakning")
	await wait(7.0)
	var r: Race = main._race
	r.swarm.front_s = r.cars[2].progress + 2.0
	await wait(0.8)
	await shot("5_svarm")
	r.cars[1].crush()
	await wait(3.0)
	await shot("6_krossad")
	main._dbg.visible = true
	for c in r.cars:
		c.progress += r.track.length * 4
	r.swarm.front_s += r.track.length * 4
	await wait(0.6)
	await shot("7_varv5")
	main._dbg.visible = false
	for i in [1, 2, 3]:
		Players.set_source(i, "")
	main.race(false)
	await wait(6.6)
	await shot("8_solo")
	main.results(main._race.results())
	await wait(0.4)
	await shot("9_resultat")
	get_tree().quit()
