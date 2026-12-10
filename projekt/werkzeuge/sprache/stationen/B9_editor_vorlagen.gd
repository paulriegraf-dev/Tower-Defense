extends RefCounted
## Station B9: Szenario-Editor mit Vorlagen – Befehl 24 (Regeln, Härte, alle Stellschrauben, Wellen), Alarmstart,
## Belagert und Zange (Stellschrauben im Feintuning), Kurzzeilen und Vorlagen-Kacheln der Spielart.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	tour.ignoriere("^Feld \\d+/\\d+$")
	tour.ignoriere("^Field \\d+/\\d+$")
	await _vorlage(tour, "szenario_order24", ["spielart", "regeln", "wellen", "fertig"])
	await _vorlage(tour, "szenario_alarmstart", ["spielart", "regeln"])
	await _vorlage(tour, "szenario_belagert", ["regeln"])
	await _vorlage(tour, "szenario_zange", ["regeln"])


func _vorlage(tour: Tour, kname: String, reiter: Array) -> void:
	SzenarioEditor.entwurf = SzenarioEditor._ergaenzt(Werte.karten_daten(kname))
	SzenarioEditor.datei = ""
	SzenarioEditor.letzter_reiter = "spielart"
	SzenarioEditor.letzter_test = {}
	SzenarioEditor.test_runde = 1
	var s := tour.spiel_starten("editor")
	await tour.warte(3.0)
	var ed: SzenarioEditor = s.get("szenario_editor")
	ed._feintuning = true
	for r: String in reiter:
		ed._zeige_reiter(r)
		await tour.warte(0.5)
		await tour.aufnehmen(kname + "_" + r)
	s.get("_laufband").visible = false
	var zeilen: Array = SzenarioEditor.kurzzeilen(SzenarioEditor.entwurf)
	zeilen.append(SzenarioEditor._satz({"beschreibung": Sprache.t(str(SzenarioEditor.entwurf.get("beschreibung", "")))}))   # wie die Vorlagen-Kachel
	s.call("melde", " | ".join(PackedStringArray(zeilen.map(func(t: Variant) -> String: return str(t)))), 30.0)
	await tour.warte(0.4)
	await tour.aufnehmen(kname + "_kurzzeilen")
	s.queue_free()
	await tour.warte(0.3)
