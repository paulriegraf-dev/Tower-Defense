extends RefCounted
## Station B1 (Muster): Sandbox-Partie mit HUD (Brakk als Anführer, PaulLand, fester Zufall).

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	Werte.setze_anfuehrer("brakk")
	tour.spiel_starten("sandbox")
	await tour.warte(3.0)
	await tour.aufnehmen("hud")
