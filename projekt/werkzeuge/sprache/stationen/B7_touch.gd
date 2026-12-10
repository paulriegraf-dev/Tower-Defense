extends RefCounted
## Station B7: Brakk Classic mit Touch-Steuerung (TD_TOUCH) – HUD mit Knöpfen, Lichtterminal.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const Classic := preload("res://werkzeuge/sprache/stationen/B7_classic.gd")


func ablauf(tour: Tour) -> void:
	OS.set_environment("TD_TOUCH", "1")
	Werte.setze_anfuehrer("brakk")
	var spiel := tour.spiel_starten("brakk")
	await tour.warte(4.0)
	Classic._ignoriere_zeiten(tour)
	await tour.aufnehmen("hud")
	spiel.ego.ringwerk._terminal_auf()
	await tour.warte(0.5)
	await tour.aufnehmen("terminal_ringe")
	spiel.ego.ringwerk._terminal_zu()
	OS.set_environment("TD_TOUCH", "")
