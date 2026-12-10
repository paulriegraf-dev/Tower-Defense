extends RefCounted
## Station B7: Irrtürmer im Brakk-Modus – HUD, Lichtterminal (Ringe), alle Hilfe-Kapitel.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const Classic := preload("res://werkzeuge/sprache/stationen/B7_classic.gd")


func ablauf(tour: Tour) -> void:
	Werte.setze_anfuehrer("irrtuermer")
	var spiel := tour.spiel_starten("brakk")
	await tour.warte(4.0)
	Classic._ignoriere_zeiten(tour)
	await tour.aufnehmen("hud")
	await Classic.ringe_und_hilfe(tour, spiel, spiel.ego)
