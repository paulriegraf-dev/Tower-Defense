extends RefCounted
## Station B9: Phantom-Angriff gegen ein Verteidigungs-Phantom aus dem Pool – Sonde 7 im Taktikplaner, Taktikplaner
## (Trupp und Wurf gewählt, Absagen beim Planen), Rundenmeldung, Zwischenwertung „Geknackt“, Ersatz-Phantom,
## Schlussbild in jeder Ausgangsart. Nichts wird gespeichert (der Angriff ist nie vollständig).

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	var pool := Phantom.liste("verteidigung", true, 0)   # Pool in Git: nur Season 0
	if pool.size() < 2:
		printerr("B9_angriff: zu wenige Verteidigungs-Phantome im Pool")
		return
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["datei"]) < str(b["datei"]))
	var f: Dictionary = pool[0]
	Werte.karte_name = "paulland"
	Werte.setze_karte(int(f.get("spalten", 20)) == 28)
	Zufall.gewuenscht = 4242
	Online.ersatz_pfade = [str(pool[1]["pfad"])]
	var s := tour.spiel_starten("angriff:" + str(f["pfad"]))
	await tour.warte(3.0)
	tour.ignoriere("^\\d+ s$")
	var pp: PhantomPartie = s.get("phantom_partie")
	await tour.aufnehmen("start")
	# Sonde 7 im Taktikplaner (erster Angriff)
	var funk: Funkfenster = pp.funk
	if funk != null and is_instance_valid(funk):
		var schritte := 0
		while is_instance_valid(funk) and schritte < 5:
			await tour.warte(2.5)
			await tour.aufnehmen("funk_%d" % schritte)
			if is_instance_valid(funk):
				funk._naechster()
			schritte += 1
		if is_instance_valid(funk):
			funk.queue_free()
	var lb: Laufband = s.get("_laufband")
	lb._vorlage()
	lb.plan.append({"weg": "w", "typen": ["hund"], "pause": 0.0, "wenn": "drohnen"})
	lb._neu()
	lb.gewaehlt = 0
	lb._neu()
	await tour.warte(0.5)
	await tour.aufnehmen("planer_trupp")
	lb.gewaehlt = lb.plan.size() - 1
	lb._neu()
	await tour.warte(0.5)
	await tour.aufnehmen("planer_wurf")
	# Absagen beim Planen
	var texte: Array = []
	s.set("_meldung", "")
	lb._hindernis({"weg": "w", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"]}, "hund")
	texte.append(str(s.get("_meldung")))
	lb._hindernis({"weg": "w", "typen": []}, Phantom.NICHT_WERFBAR[0] if not Phantom.NICHT_WERFBAR.is_empty() else "hund")
	texte.append(str(s.get("_meldung")))
	lb._passt(999999)
	texte.append(str(s.get("_meldung")))
	pp.runde_fertig()
	texte.append(str(s.get("_meldung")))
	await _melde(tour, s, "meldungen_planer", texte)
	lb.gewaehlt = -1
	lb.plan.clear()
	lb._neu()
	await tour.warte(0.3)
	await tour.aufnehmen("planer_leer")
	# Zwischenwertung: Verteidigung geknackt, Ersatz-Phantom steht bereit
	var neu := Phantom.lade(str(pool[1]["pfad"]))
	neu["_pfad"] = str(pool[1]["pfad"])
	pp._zeige_geknackt(neu)
	await tour.warte(2.0)
	await tour.aufnehmen("geknackt")
	s.get("_tafel").visible = false
	pp._ersatz_uebernimmt(neu)
	await tour.warte(1.0)
	await tour.aufnehmen("ersatz")
	# Schlussbilder (nicht vollständig: nichts wird gespeichert)
	for grund: String in ["hq", "patt", "ende", "durchbruch"]:
		s.set("endkampf", grund == "hq")
		pp.angriff_ende(grund)
		await tour.warte(2.0)
		await tour.aufnehmen("ende_" + grund)
		s.get("_tafel").visible = false


func _melde(tour: Tour, s: Node, teil: String, texte: Array) -> void:
	s.call("melde", " | ".join(PackedStringArray(texte.map(func(t: Variant) -> String: return str(t)))), 30.0)
	await tour.warte(0.4)
	await tour.aufnehmen(teil)
