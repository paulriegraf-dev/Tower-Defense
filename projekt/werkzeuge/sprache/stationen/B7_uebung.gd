extends RefCounted
## Station B7: Übungsgelände – Funkspruch von Sonde 7 nach der Landung, Hilfe mit Spielplatz-Schaltern.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const Classic := preload("res://werkzeuge/sprache/stationen/B7_classic.gd")


func ablauf(tour: Tour) -> void:
	Werte.setze_anfuehrer("brakk")
	BrakkTutorial.direkt = true
	var spiel := tour.spiel_starten("brakk")
	Classic._ignoriere_zeiten(tour)
	await tour.warte(8.0)
	await tour.aufnehmen("funk")
	BrakkHilfe.oeffne(spiel, false, 0)
	await tour.warte(0.5)
	var h: BrakkHilfe = spiel.ego.hilfe
	h._gezeigt = h._text.text.length()
	h._text.visible_characters = -1
	await tour.aufnehmen("hilfe_spielplatz")
