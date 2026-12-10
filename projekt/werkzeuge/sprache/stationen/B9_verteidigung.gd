extends RefCounted
## Station B9: Verteidigung gegen ein Angriffs-Phantom (Startmeldung, Banner, Portrait) und die Texte, die Phantom,
## Online und Profil an andere Stellen liefern (Wertungszeilen, Plan-Kurzfassung, Import-Absagen, Phantom-Bericht,
## vorläufige Elo, Codes, Avatar-Teile).

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	var pool := Phantom.liste("angriff", true, 0)   # Pool in Git: nur Season 0
	if pool.is_empty():
		printerr("B9_verteidigung: kein Angriffs-Phantom im Pool")
		return
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["datei"]) < str(b["datei"]))
	Werte.karte_name = "paulland"
	Werte.setze_karte(true)
	Zufall.gewuenscht = 4242
	var s := tour.spiel_starten("verteidigt:" + str(pool[0]["pfad"]))
	await tour.warte(3.0)
	var pp: PhantomPartie = s.get("phantom_partie")
	await tour.aufnehmen("start")
	var ab := Phantom.start_runde(pp.angriff_phantom)
	var texte: Array = [pp.banner(ab)]
	var alt: Dictionary = pp.angriff_phantom.duplicate(true)
	for r: Dictionary in pp.angriff_phantom.get("runden", []):
		r["runde"] = int(r.get("runde", 0)) - ab + 1
	texte.append(pp.banner(1))
	pp.angriff_phantom = alt
	s.set("_meldung", "")
	pp.starte_verteidigung("res://gibt_es_nicht.json")
	texte.append(str(s.get("_meldung")))
	# Wertungen
	var runden: Array = [{"runde": 8, "leben_genommen": 3, "punkte": 400, "budget": 500, "staerke": 1.2},
		{"runde": 9, "leben_genommen": 12, "punkte": 500, "budget": 500, "staerke": 0.8, "geknackt": true},
		{"runde": 20, "leben_genommen": 0, "hq_sekunden": 40.0, "staerke": 1.0}]
	texte.append_array(Phantom.wertung(runden)["zeilen"])
	runden[1]["geknackt"] = false
	texte.append_array(Phantom.wertung([runden[1]])["zeilen"])
	texte.append_array(Phantom.verteidigungs_wertung(20, 7, true)["zeilen"])
	texte.append_array(Phantom.verteidigungs_wertung(12, 0, false)["zeilen"])
	texte.append(Phantom.plan_text([{"weg": "l", "typen": ["hund", "hund", "sprenger"], "pause": 0.0},
		{"weg": "w", "typen": ["hund"], "pause": 0.0}, {"weg": "l", "typen": ["sprenger"], "pause": 6.0}]))
	await _melde(tour, s, "phantom_texte", texte)
	# Import-Absagen (nur die Absagen – eine gültige Datei würde gespeichert)
	texte = []
	for t: String in ["kein json", "{\"art\": \"angriff\"}", "{\"runden\": []}", "{\"art\": \"quatsch\", \"runden\": [{}]}",
			"{\"art\": \"angriff\", \"runden\": []}", "{\"art\": \"verteidigung\", \"runden\": [{}]}"]:
		texte.append(str(Phantom.importiere(t)["text"]))
	await _melde(tour, s, "import", texte)
	# Online und Profil
	Online.bericht = {"verteidigt": 3, "gehalten": 2, "angriffe": 2, "geknackt": 1, "elo_aenderung": -12}
	texte = [Online.bericht_text(), Online.vorlaeufig_text(3)]
	Online.bericht = {}
	for slot: String in Profil.AVATAR_NAMEN:
		for n: String in Profil.AVATAR_NAMEN[slot]:
			texte.append(tour.tr(n))
	await _melde(tour, s, "online_profil", texte)


func _melde(tour: Tour, s: Node, teil: String, texte: Array) -> void:
	s.call("melde", " | ".join(PackedStringArray(texte.map(func(t: Variant) -> String: return str(t)))), 30.0)
	await tour.warte(0.4)
	await tour.aufnehmen(teil)
