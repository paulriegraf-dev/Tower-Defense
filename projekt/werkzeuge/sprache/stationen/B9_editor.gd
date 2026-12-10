extends RefCounted
## Station B9: Szenario-Editor mit leerer Karte – alle fünf Schritte (Verteidigung und Brakk-Modus), Werkzeuge mit
## Statuszeile, Feintuning, Taktikplaner im Editor (Trupp und Wurf gewählt), Prüf-Meldungen, Fragen (Tafeln), Textfenster
## und die Meldungen beim Malen.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	SzenarioEditor.entwurf = SzenarioEditor.neuer_entwurf()
	SzenarioEditor.datei = ""
	SzenarioEditor.letzter_reiter = "spielart"
	SzenarioEditor.letzter_test = {}
	SzenarioEditor.test_runde = 1
	SzenarioEditor.testet = false
	var s := tour.spiel_starten("editor")
	await tour.warte(3.0)
	tour.ignoriere("^Feld \\d+/\\d+$")   # Feld unter der Maus
	tour.ignoriere("^Field \\d+/\\d+$")
	var ed: SzenarioEditor = s.get("szenario_editor")
	await tour.aufnehmen("start")
	for r: String in ["spielart", "karte", "regeln", "wellen", "fertig"]:
		ed._zeige_reiter(r)
		await tour.warte(0.5)
		await tour.aufnehmen("normal_" + r)
	# Karte: alle Werkzeuge (Statuszeile), Gelände mit Wirkung offen, Mauer fest mit Hinweis, Überlagerung
	ed._zeige_reiter("karte")
	ed._boden_offen = true
	ed._ueberlagerung = true
	ed._symmetrie = true
	for w: Array in SzenarioEditor.WERKZEUGE + SzenarioEditor.BODEN_WERKZEUGE:
		ed._werkzeug = str(w[0])
		await tour.warte(0.2)
		await tour.aufnehmen("werkzeug_" + str(w[0]))
	ed._werkzeug = "fels"
	ed._leiste_zu = true
	await tour.warte(0.3)
	await tour.aufnehmen("leiste_zu")
	ed._leiste_zu = false
	# Regeln mit Feintuning und jeder Härte
	ed._zeige_reiter("regeln")
	ed._feintuning = true
	for h: String in ["leicht", "hart", "albtraum", "normal"]:
		ed._setze_haerte(h)
		await tour.warte(0.3)
		await tour.aufnehmen("regeln_" + h)
	ed._feintuning = false
	var r: Dictionary = SzenarioEditor.entwurf["regeln"]
	r["ziel"] = "endlos"
	await tour.warte(0.3)
	await tour.aufnehmen("regeln_endlos")
	r.erase("ziel")
	# Wellen: eigene Welle in Runde 1 (Trupp und Wurf), Taktikplaner mit gewähltem Trupp bzw. Wurf
	ed._zeige_reiter("wellen")
	await tour.warte(0.5)
	var lb: Laufband = s.get("_laufband")
	lb._vorlage()
	lb.plan.append({"weg": "w", "typen": ["hund", "hund"], "pause": 0.0, "wenn": "dock"})
	lb.plan.append({"weg": "w", "typen": ["sprenger"], "pause": 0.0, "ziel": [14, 5]})
	lb._neu()
	lb.gewaehlt = 0
	lb._neu()
	await tour.warte(0.5)
	await tour.aufnehmen("wellen_trupp")
	lb.gewaehlt = lb.plan.size() - 2
	lb._neu()
	await tour.warte(0.5)
	await tour.aufnehmen("wellen_wurf")
	lb.gewaehlt = -1
	lb._neu()
	r["runden"] = 10
	ed._runde = 10
	ed._zeige_plan()
	await tour.warte(0.5)
	await tour.aufnehmen("wellen_letzte")
	lb.visible = false
	ed._runde = 1
	# Fertig: mit Namen, Autor, letztem Test, Testen ab Runde 3
	SzenarioEditor.entwurf["name"] = "Testkarte"
	SzenarioEditor.entwurf["autor"] = "Tester"
	SzenarioEditor.test_runde = 3
	r["start_budget"] = 50
	r["einkommen"] = false
	r["cp_feind"] = true
	r["bauzeit"] = 30
	r["herausforderung"] = "elitewellen"
	r["wellenstil"] = str(Werte.WELLENSTILE[1][0]) if Werte.WELLENSTILE.size() > 1 else ""
	r["bauten"] = {"turm": false, "stellung": false}
	SzenarioEditor.letzter_test = {"sieg": true, "runde": 20, "leben": 9, "max_leben": 15}
	ed._zeige_reiter("fertig")
	await tour.warte(0.5)
	await tour.aufnehmen("fertig_sieg")
	SzenarioEditor.letzter_test = {"sieg": false, "runde": 7}
	await tour.warte(0.3)
	await tour.aufnehmen("fertig_verloren")
	# Prüfung: Name fehlt, Weg zugemauert, Mauern fest
	SzenarioEditor.entwurf["name"] = ""
	var karte: Karte = s.get("karte")
	for y in Werte.ZEILEN:
		karte.setze_gelaende(Vector2i(Werte.ZONE_SPALTEN + 3, y), "fels")
	ed._mauern_fest[Vector2i(Werte.ZONE_SPALTEN + 6, 2)] = true
	SzenarioEditor.entwurf["checkpoints_fest"] = false
	SzenarioEditor.entwurf["basis_fest"] = false
	Werte.EINGAENGE = [Vector2i(0, 2)]
	ed.pruefe(true)
	await tour.warte(0.3)
	await tour.aufnehmen("fertig_probleme")
	ed._zeige_reiter("karte")
	await tour.warte(0.5)
	await tour.aufnehmen("karte_probleme")
	ed._speichern()
	await tour.warte(0.3)
	await tour.aufnehmen("speichern_geht_nicht")
	for y in Werte.ZEILEN:
		karte.setze_gelaende(Vector2i(Werte.ZONE_SPALTEN + 3, y), "")
	ed._mauern_fest.clear()
	Werte.EINGAENGE = []
	SzenarioEditor.entwurf["name"] = "Testkarte"
	ed.pruefe(true)
	ed._pruefe_knopf()
	await tour.warte(0.3)
	await tour.aufnehmen("pruefung_bestanden")
	# Meldungen beim Malen
	ed._strich = 1
	var meldungen: Array = []
	var proben: Array = [["fels", Vector2i(0, 3)], ["fels", karte.basis], ["anhoehe", karte.basis], ["bruecke", Vector2i(Werte.ZONE_SPALTEN + 2, 1)],
		["turm", Vector2i(Werte.ZONE_SPALTEN + 2, 1)], ["basis", Vector2i(Werte.SPALTEN - 1, Werte.ZEILEN - 1)], ["cp0", karte.basis]]
	karte.setze_boden(Vector2i(Werte.ZONE_SPALTEN + 4, 1), "sumpf")
	proben.append(["wall", Vector2i(Werte.ZONE_SPALTEN + 4, 1)])
	karte.setze_gelaende(Vector2i(Werte.ZONE_SPALTEN + 5, 1), "fels")
	proben.append(["fabrik", Vector2i(Werte.ZONE_SPALTEN + 5, 1)])
	for p: Array in proben:
		ed._werkzeug = str(p[0])
		ed._letzte = Karte.KEINE
		s.set("_meldung", "")
		ed._male_feld(p[1])
		meldungen.append(str(s.get("_meldung")))
	ed._setze_eingang(Vector2i(Werte.ZONE_SPALTEN + 5, 5), true)
	meldungen.append(str(s.get("_meldung")))
	ed._rueckgaengig.clear()
	ed._zuruck()
	meldungen.append(str(s.get("_meldung")))
	ed._strich = 0
	ed._werkzeug = "fels"
	await _melde(tour, s, "meldungen_malen", meldungen)
	# Fragen (Tafeln) und Textfenster
	var tafeln: Array = [func() -> void: ed._frage_neu(), func() -> void: ed._frage_groesse("20x10"),
		func() -> void: ed._frage_vorlage(str(Werte.SZENARIEN[0])), func() -> void: ed._hauptmenue(),
		func() -> void: ed._setze_spielart("rogue")]
	var nr := 0
	for t: Callable in tafeln:
		t.call()
		await tour.warte(0.4)
		await tour.aufnehmen("tafel_%d" % nr)
		for k in s.get_children():
			if k is ModLeiste.Tafel:
				k.free()
		nr += 1
	ed._bearbeite_text("name", "Name des Szenarios", false)
	await tour.warte(0.4)
	await tour.aufnehmen("text_name")
	ed._schliesse_text()
	ed._bearbeite_text("einfuehrung", "Einführung (Funkspruch zu Spielbeginn)", true)
	await tour.warte(0.4)
	await tour.aufnehmen("text_einfuehrung")
	ed._schliesse_text()
	# Brakk-Modus: Regeln und Wellen
	ed._setze_spielart("brakk")
	for rr: String in ["spielart", "regeln", "wellen"]:
		ed._zeige_reiter(rr)
		await tour.warte(0.5)
		await tour.aufnehmen("brakk_" + rr)
	s.get("_laufband").visible = false
	# Schätzung mit vielen Gründen (Texte der Einschätzung)
	await _melde(tour, s, "schaetzung", SzenarioEditor.schaetze(SzenarioEditor.entwurf)[1])


func _melde(tour: Tour, s: Node, teil: String, texte: Array) -> void:
	s.call("melde", " | ".join(PackedStringArray(texte.map(func(t: Variant) -> String: return str(t)))), 30.0)
	await tour.warte(0.4)
	await tour.aufnehmen(teil)
