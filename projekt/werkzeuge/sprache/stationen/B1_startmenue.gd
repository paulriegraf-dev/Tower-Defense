extends RefCounted
## Station B1 (Muster): Startmenü – Hauptseite und Einstellungen.
## Eine Station öffnet Flächen, wartet, bis sie eingeblendet sind, und nimmt die Texte mit tour.aufnehmen() auf.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	var m := Startmenue.new()
	tour.root.add_child(m)
	await tour.warte(2.0)
	await tour.aufnehmen("haupt")
	m._zeige("einstellungen")
	await tour.warte(2.0)
	await tour.aufnehmen("einstellungen")
	for i in m._eintraege.size():   # Zeile „Sprache“ wählen, damit ihre Unterzeile im Infofeld steht
		var e: Array = m._eintraege[i]
		if e[1] is Callable and (e[1] as Callable).get_method() == "_sprache":
			m._wahl = i
	await tour.warte(0.5)
	await tour.aufnehmen("einstellungen_sprache")
