extends RefCounted
## Station B5: Tutorial des Normalmodus – Frage von Sonde 7, jeder Schritt mit Text, Thema und Hinweis,
## jeder Rücksprung-Satz, die Schluss-Tafel und die Meldung nach dem Ende.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	var s := tour.spiel_starten("tutorial")
	await tour.warte(3.0)
	var tut: Node = s.get("tutorial")
	tour.ignoriere("^\\d+:\\d\\d$")
	# Schritte bleiben stehen: keine Bedingung ist je erfüllt, nichts springt zurück
	for st: Dictionary in tut.get("_schritte"):
		if st.has("fertig"):
			st["fertig"] = func() -> bool: return false
		if st.has("haelt"):
			st["haelt"] = func() -> bool: return true
	tut.call("_zeige_frage")
	await tour.warte(0.3)
	await tour.aufnehmen("frage")
	tut.set("_frage", false)
	var schritte: Array = tut.get("_schritte")
	for i in schritte.size():
		tut.call("_zeige", i)
		await tour.warte(0.3)
		await tour.aufnehmen("schritt_%02d_%s" % [i + 1, str(schritte[i]["id"])])
		if schritte[i].has("rueck"):
			tut.call("_zeige", i, tut.tr(str(schritte[i]["rueck"])))
			await tour.warte(0.3)
			await tour.aufnehmen("rueck_%02d_%s" % [i + 1, str(schritte[i]["id"])])
	s.set("welle", 4)
	s.set("leben", 13)
	tut.call("_frage_ende")
	await tour.warte(0.8)
	await tour.aufnehmen("ende_tafel")
	(s.get("_bestaetigung") as Control).visible = false
	tut.call("beenden")
	await tour.warte(0.3)
	await tour.aufnehmen("beendet")
