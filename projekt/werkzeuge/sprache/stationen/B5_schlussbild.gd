extends RefCounted
## Station B5: Schlussbilder des Normalmodus – Niederlage je Gegnertyp (Funkspruch und Tipp), Endkampf, Sieg mit
## Gegenangriff, altes Schlussbild mit Knöpfen.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	var s := tour.spiel_starten("normal")
	await tour.warte(3.0)
	tour.ignoriere("^\\d+:\\d\\d$")
	var sb: Node = s.get("schlussbild")
	s.set("welle", 12)
	for typ: String in ["", "hund", "fahne", "sphaere", "sprenger", "schild", "schwarm", "enterer", "belagerung", "rauch", "sani"]:
		s.set("_durch_typen", {typ: 3} if typ != "" else {})
		for n in 2:
			seed(7 + n)
			sb.call("zeige_niederlage", "", 9, 57)
			await tour.warte(0.5)
			await tour.aufnehmen("niederlage_%s_%d" % [typ if typ != "" else "sonst", n])
	s.set("endkampf", true)
	s.set("leben", 0)
	seed(3)
	sb.call("zeige_niederlage", "", 0, 80)
	await tour.warte(0.5)
	await tour.aufnehmen("niederlage_endkampf")
	s.set("endkampf", false)
	s.set("welle", 20)
	sb.call("zeige_sieg", {"welle": 20, "leben": 11, "max_leben": 15, "besiegt": 412, "sekunden": 1234.0,
		"phantom": true, "wertung": ""}, true)
	await tour.warte(0.8)
	await tour.aufnehmen("sieg")
	(s.get("_tafel") as Control).visible = false
	s.set("_export_text", "{}")
	sb.call("zeige_ende", s.tr("Die Basis ist gefallen."), 36, true)
	await tour.warte(0.5)
	await tour.aufnehmen("ende_alt")
