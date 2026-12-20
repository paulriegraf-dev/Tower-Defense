extends SceneTree
## Erfolge neu (Prompt AB) und Rang-1-Verzierung. Überschreibt user://profil.json – nur mit eigenem Benutzerordner
## starten (APPDATA auf einen Testordner). Rangliste nur im Speicher nachgebaut, nichts geht online.
##   godot --headless --path . -s werkzeuge/erfolge_ab_test.gd

var fehler: Array[String] = []


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	# alter Spielstand: entfernte IDs, Freischaltungen und Belege für Nachträge
	var alt := {"id": "testprofil01", "name": "Test",
		"erfolge": {"aufgestellt": "x", "gegenangriff": "x", "baumeister": "x", "formenlehre": "x", "sparfuchs": "x", "von_hinten": "x", "kuppelschlag": "x"},
		"stat": {"phantome": 2, "geknackt": 1}, "kills": {"brakk": 612}, "e_rogue_frei": true, "e_medaille:szenario_test": 2}
	var f := FileAccess.open(Profil.DATEI, FileAccess.WRITE)
	f.store_string(JSON.stringify(alt))
	f.close()
	pruefe(Erfolge.anzahl() >= 20 and Erfolge.anzahl() <= 25, "20–25 Erfolge (%d)" % Erfolge.anzahl())
	var versteckt := Erfolge.LISTE.filter(func(e: Dictionary) -> bool: return bool(e["versteckt"])).size()
	pruefe(versteckt >= 2 and versteckt <= 4, "2–4 versteckte (%d)" % versteckt)
	var ids := {}
	for e: Dictionary in Erfolge.LISTE:
		pruefe(not ids.has(e["id"]), "ID einmalig: %s" % e["id"])
		ids[e["id"]] = true
		pruefe(Erfolge.abzeichen_bild(str(e["id"]), false) != null and Erfolge.abzeichen_bild(str(e["id"]), true) != null, "Abzeichen 48/24 da: %s" % e["id"])
	for pflicht: String in ["aufgestellt", "gegenangriff", "baumeister", "ausbilder", "deutscher_sparer", "befehl24", "ueberlaeufer"]:
		pruefe(ids.has(pflicht), "ID bleibt: %s" % pflicht)
	for af: String in ["irrtuermer", "sonde7", "paul"]:
		var e := str(Anfuehrer.eintrag(af).get("erfolg", ""))
		pruefe(e == "" or ids.has(e), "Anführer %s hängt an bestehendem Erfolg (%s)" % [af, e])
	pruefe(Profil.brakk_modus_frei() and Profil.phantom_frei(), "Brakk- und Phantom-Modus bleiben frei")
	pruefe(Anfuehrer.frei("irrtuermer"), "Anführer über Baumeister bleibt frei")
	pruefe(Profil.hat_erfolg("formenlehre") and Profil.hat_erfolg("sparfuchs"), "entfernte IDs bleiben im Profil")
	for nach: String in ["spiegelbild", "einbrecher", "kommandant", "classic", "herausgefordert"]:
		pruefe(Profil.hat_erfolg(nach), "still nachgetragen: %s" % nach)
	for nicht: String in ["bollwerk", "elitejaeger", "kartenbauer", "auftragsserie", "spitze"]:
		pruefe(not Profil.hat_erfolg(nicht), "ohne Beleg nicht nachgetragen: %s" % nicht)
	# aufgestellt, gegenangriff, baumeister + 5 Nachträge = 8; formenlehre/sparfuchs/von_hinten/kuppelschlag zählen nicht
	pruefe(Erfolge.freigeschaltet() == 8, "Zähler %d/%d (erwartet 8)" % [Erfolge.freigeschaltet(), Erfolge.anzahl()])
	Erfolge.melde("formenlehre")   # entfernte ID: nichts passiert
	pruefe(Erfolge.freigeschaltet() == 8, "melde() übergeht entfernte IDs")

	# Rang-1-Verzierung mit nachgebauter Liste (nur im Speicher)
	var ich := Profil.id()
	Online.zustand = "offline"
	Online.listen = {"angriff": [{"profil": ich}], "verteidigung": [{"profil": ich}]}
	pruefe(RangVerzierung.plaetze(ich).is_empty(), "offline: keine Verzierung")
	Online.zustand = "online"
	Online.listen = {"angriff": [{"profil": ich}, {"profil": "b"}], "verteidigung": [{"profil": "b"}]}
	pruefe(RangVerzierung.plaetze(ich) == ["angriff"], "nur Angriff")
	Online.listen = {"angriff": [{"profil": "b"}], "verteidigung": [{"profil": ich}]}
	pruefe(RangVerzierung.plaetze(ich) == ["verteidigung"], "nur Verteidigung")
	Online.listen = {"angriff": [{"profil": ich}], "verteidigung": [{"profil": ich}]}
	pruefe(RangVerzierung.plaetze(ich) == ["angriff", "verteidigung"], "beides")
	pruefe(RangVerzierung.tipp(Rect2(0, 0, 10, 10), Vector2(5, 5), ich).contains("Platz 1"), "Hinweis beim Überfahren")
	pruefe(RangVerzierung.tipp(Rect2(0, 0, 10, 10), Vector2(50, 5), ich) == "", "kein Hinweis daneben")
	Online.listen = {"angriff": [], "verteidigung": []}
	pruefe(RangVerzierung.plaetze(ich).is_empty(), "leere Liste: keine Verzierung")
	pruefe(RangVerzierung.bild("angriff") != null and RangVerzierung.bild("verteidigung") != null, "Verzierungsbilder da")
	print("FEHLER: %d" % fehler.size() if not fehler.is_empty() else "ALLES OK")
	quit(1 if not fehler.is_empty() else 0)
