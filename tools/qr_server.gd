extends Node
## Startar bara QR-servern i terminalen, för att prova mobilen utan att öppna spelet.

var _t := 0.0


func _ready() -> void:
	if Phones.port == 0:
		print("Ingen ledig port. Är spelet redan igång? Stäng det och försök igen.")
		get_tree().quit(1)
		return
	Phones.set_screen("race")
	Phones.joinable = true
	print("\n  BLOCK FIVE – TELEFONKONTROLL\n")
	print(QrCode.terminal(Phones.url))
	print("  Skanna koden, eller skriv in i mobilen:  ", Phones.url)
	print("  Mobilen måste vara på samma wifi. Avsluta med Ctrl+C.\n")


func _process(dt: float) -> void:
	_t += dt
	if _t < 0.5:
		return
	_t = 0.0
	for s in Players.slots:
		var c := Phones.client_for(s.index)
		if not c.is_empty():
			print("  %s  ratt %+.2f  gas %d  broms %d   |  RTT %3d ms  jitter %4.1f ms  drop %.1f %%" % [
				s.label(), s.steer, s.gas, s.brake, c.rtt, c.jitter, Phones.drop_rate(c) * 100.0])
			if s.brake > 0.5: # broms = prova kantblinket
				Phones.haptic(s.index, "hit", 0.8)
