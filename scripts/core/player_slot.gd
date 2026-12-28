class_name PlayerSlot
extends RefCounted
## En spelplats P1–P4 och dess aktuella styrsignal.

var index := 0
var home := 0 ## platsen spelaren har när man inte är online
var source := "" ## "", keyboard, phone, gamepad, bot, net (styrs från en annan dator)
var what := "" ## för net: vad spelaren har på sin egen dator
var peer := 0 ## för net: datorns nätverks-id
var device := -1
var color_id := 0
var build: Build
var preset := 0
var steer := 0.0
var gas := 0.0
var brake := 0.0
var handbrake := false
var connected := true ## false = telefonen tappade kontakten
var ready := false ## klar i garaget
var sprayed := false ## har sprayat klart
var unlocked := {} ## byggets nyckel -> lista med upplåsta stats


func active() -> bool:
	return source != ""


func is_bot() -> bool:
	return source == "bot" or (source == "net" and what == "bot")


func human() -> bool:
	return source != "" and not is_bot()


## Styrs den från den här datorn (tangentbord, telefon, handkontroll eller egen bot)?
func local() -> bool:
	return source != "" and source != "net"


func color() -> Color:
	return Brand.SPRAY[color_id]


func label() -> String:
	return "P%d" % (index + 1)


func clear_input() -> void:
	steer = 0.0
	gas = 0.0
	brake = 0.0
	handbrake = false


func knows(stat: String) -> bool:
	return stat in unlocked.get(build.key(), [])


func learn(stat: String) -> void:
	var k := build.key()
	if not unlocked.has(k):
		unlocked[k] = []
	if not stat in unlocked[k]:
		unlocked[k].append(stat)
