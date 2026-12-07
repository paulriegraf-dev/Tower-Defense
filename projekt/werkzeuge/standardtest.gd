extends SceneTree
## 30.11. Standardregeln des Normalmodus (B2 + Stufen v2) und Season 1 der Phantome:
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/standardtest.gd
## Prüft: Normalspiel und Sandbox mit allen Anführern laden B2 und Stufen v2 und zählen (kein Experiment); Sonde 7,
## Irrtürmer und Paul können eine Stufe-2-Karte kaufen; Tutorial mit den Regeln des Normalmodus (seit 7.12.), Brakk-Mode beim alten Spiel; Labor-
## Abweichungen (E0, stufen=keine) sind ein Experiment; Zwischenstände mit und ohne Regeln; Phantom mit Season und
## Regeln, Stufe-2-Karte und Turm-Pfeil im Phantom-Bau; Season-0-Dateien werden nicht gezogen; Online-Schalter aus.

var fehler := 0
var schritt := 0
var warte := 0
var bot: BotApi
var faelle: Array = ["brakk", "sonde7", "irrtuermer", "paul"]
var fall := 0
var _phantom_s1 := {}


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_STUFEN", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _ende() -> bool:
	print("TEST STANDARD %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
	quit(0 if fehler == 0 else 1)
	return true


func _weg() -> void:
	if bot != null and bot.spiel != null:
		bot.spiel.queue_free()
	bot = null


func _starte(start: String, anfuehrer: String) -> void:
	_weg()
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", start)
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer(anfuehrer)
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var s: Node = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)
	warte = 5


## Ein freies Feld für eine Fabrik (in der Nähe der Basis, wie ein Spieler bauen würde).
func _fabrik_feld() -> Vector2i:
	var s: Node = bot.spiel
	for r in range(2, 12):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var z: Vector2i = s.karte.basis + Vector2i(dx, dy)
				if s.bau_hindernis(z, Karte.FABRIK) == "":
					return z
	return Karte.KEINE


func _pruefe_standard(wo: String) -> void:
	var s: Node = bot.spiel
	_pruefe(Werte.modell_name == Werte.STANDARD_MODELL and Werte.PRAEMIE_AM_ENDE and Werte.PRAEMIE_FAKTOR == 1.5, "%s: Economy B2 geladen (Beute am Rundenende, Prämien × 1,5)" % wo)
	_pruefe(Werte.v2("technogunner") and Werte.v2("scharfschuetze") and Werte.v2("plasmawerfer"), "%s: Stufen v2 für alle drei Truppen" % wo)
	_pruefe(not Werte.experiment_aktiv() and not s._protokoll.has("experiment"), "%s: kein Experiment – Phantom, Rangliste, Profil und Erfolge zählen" % wo)
	var r: Variant = s._protokoll.get("regeln")
	_pruefe(r is Dictionary and str(r.get("modell", "")) == "B2" and (r.get("stufen", []) as Array).size() == 3, "%s: Bauprotokoll trägt die Regeln" % wo)


func _pruefe_karte(wo: String) -> void:
	var s: Node = bot.spiel
	s.budget = 5000
	var z := _fabrik_feld()
	_pruefe(z != Karte.KEINE and bot.baue(z, "fabrik")["ok"], "%s: Fabrik gebaut" % wo)
	if z == Karte.KEINE or not s.fabriken.has(z):
		return
	bot.fabrik_einheit(z, "technogunner")
	var stufe2: int = 2
	if not Werte.fabrik_direkt_stufe_2():
		_pruefe(bot.aufwerten(z)["ok"] and int(s.fabriken[z]["stufe"]) == 1, "%s: Stufe 1 (Spezialisierung)" % wo)
	var a: Dictionary = bot.aufwerten(z, "panzerknacker")
	_pruefe(a["ok"] and int(s.fabriken[z]["stufe"]) == stufe2 and str(s.fabriken[z].get("wahl2", "")) == "panzerknacker", "%s: Stufe 2 als Karte „Panzerknacker“%s (%s)" % [wo, " – direkt" if Werte.fabrik_direkt_stufe_2() else "", a.get("grund", "")])
	var b: Dictionary = bot.aufwerten(z, "besatzung")
	_pruefe(b["ok"] and int(s.fabriken[z]["stufe"]) == 3 and str(s.fabriken[z].get("faehigkeit", "")) == "besatzung", "%s: Stufe 3 „Besatzung“ (%s)" % [wo, b.get("grund", "")])
	var hat_wahl := false
	for runde: Dictionary in s._protokoll.get("runden", []):
		for akt: Dictionary in runde.get("aktionen", []):
			if str(akt.get("a", "")) == "upgrade" and str(akt.get("wahl2", "")) == "panzerknacker":
				hat_wahl = true
	_pruefe(hat_wahl, "%s: Bauprotokoll merkt die Stufe-2-Karte" % wo)


func _pruefe_alt(wo: String) -> void:
	_pruefe(Werte.modell_name == "" and not Werte.stufen_aktiv() and not Werte.PRAEMIE_AM_ENDE, "%s: altes Spiel (keine Economy B2, keine Stufen v2)" % wo)
	_pruefe(not Werte.experiment_aktiv(), "%s: kein Experiment" % wo)


func _pruefe_werte() -> void:
	# Labor-Abweichungen
	Werte.experimente_aus()
	Werte.lade_modell("E0")
	Werte.stufen_vorgabe = Werte.stufen_liste("keine")
	Werte.stufen_vorgabe_gesetzt = true
	Werte.experimente_ein()
	_pruefe(Werte.modell_name == "E0" and not Werte.stufen_aktiv() and not Werte.PRAEMIE_AM_ENDE and Werte.experiment_aktiv(), "Labor modelle=E0 stufen=keine: altes Spiel, als Experiment")
	Werte.modell_zuruecksetzen()
	Werte.stufen_vorgabe = Werte.stufen_liste("tg")
	Werte.experimente_ein()
	_pruefe(Werte.modell_name == "B2" and Werte.v2("technogunner") and not Werte.v2("plasmawerfer") and Werte.experiment_aktiv(), "Labor stufen=tg: B2, nur Technogunner, Experiment")
	Werte.stufen_vorgabe = []
	Werte.stufen_vorgabe_gesetzt = false
	Werte.experimente_ein()
	_pruefe(Werte.modell_name == "B2" and Werte.stufen_aktiv() and not Werte.experiment_aktiv(), "ohne Vorgabe: Standard")
	_pruefe(Werte.regeln_stand()["modell"] == "B2" and (Werte.regeln_stand()["stufen"] as Array).size() == 3 and Werte.experimente_stand().is_empty(), "regeln_stand() / experimente_stand()")
	# Zwischenstand bzw. Phantom: Regeln von damals
	Werte.experimente_herstellen({})
	_pruefe(Werte.modell_name == "" and not Werte.stufen_aktiv() and not Werte.experiment_aktiv(), "herstellen({}): alte Regeln, kein Experiment")
	Werte.experimente_herstellen({"stufen": ["technogunner", "scharfschuetze", "plasmawerfer"], "modell": "B2"})
	_pruefe(Werte.modell_name == "B2" and Werte.stufen_aktiv() and not Werte.experiment_aktiv(), "herstellen(Standard): kein Experiment")
	Werte.experimente_herstellen({"stufen": ["technogunner", "scharfschuetze", "plasmawerfer"]})
	_pruefe(Werte.modell_name == "" and Werte.v2("plasmawerfer") and Werte.experiment_aktiv(), "herstellen(nur Stufen, ohne Modell): Abweichung = Experiment")
	Werte.stufen_herstellen(["technogunner", "scharfschuetze", "plasmawerfer"])
	_pruefe(Werte.modell_name == "" and Werte.v2("plasmawerfer") and not Werte.experiment_aktiv(), "Phantom-Angriff: Stufen des Baus, alte Economy, kein Experiment (Erfolge zählen)")
	Werte.experimente_aus()
	_pruefe(Werte.modell_name == "" and not Werte.stufen_aktiv(), "experimente_aus(): Standardmodell wieder zurückgenommen")
	_pruefe(not Online.aktiv(), "headless offline: dieser Lauf meldet nichts")   # 1.12.: Schalter seit Version 89 an


func _pruefe_phantom() -> void:
	# Phantom aus einem Protokoll mit Regeln: Season 1, Regeln, Stufe-2-Karte und Turm-Pfeil im Bau
	var partie := {"begonnen": "2026-11-30T12:00:00", "anfuehrer": "brakk", "checkpoints": [], "basis": [5, 5],
		"regeln": {"stufen": ["technogunner", "scharfschuetze", "plasmawerfer"], "modell": "B2"},
		"runden": [{"runde": 1, "budget_vorher": 150, "aktionen": [
			{"a": "bau", "typ": "fabrik", "x": 3, "y": 3}, {"a": "einheit", "typ": "technogunner", "x": 3, "y": 3},
			{"a": "upgrade", "x": 3, "y": 3, "stufe": 1}, {"a": "upgrade", "x": 3, "y": 3, "stufe": 2, "wahl2": "lafette"},
			{"a": "upgrade", "x": 3, "y": 3, "stufe": 3, "faehigkeit": "besatzung"},
			{"a": "turmzuweisung", "x": 3, "y": 3, "sx": 8, "sy": 8}, {"a": "turmzuweisung", "x": 3, "y": 3, "sx": 9, "sy": 9},
			{"a": "turmzuweisung", "x": 3, "y": 3, "sx": 9, "sy": 9}],
			"ergebnis": {"ausgang": "geschafft", "leben": 20, "leben_verloren": 0, "checkpoints_verloren": 0, "sekunden": 30.0, "waelle": 0}}]}
	var p := Phantom.aus_partie(partie, "test")
	_phantom_s1 = p.duplicate(true)
	_pruefe(Phantom.season(p) == Phantom.SEASON and Phantom.SEASON == 1 and (p.get("regeln", {}) as Dictionary).get("modell", "") == "B2", "Phantom: Season 1 und Regeln der Aufnahme")
	var f: Dictionary = p["runden"][0]["stand"]["fabriken"][0]
	_pruefe(str(f.get("wahl2", "")) == "lafette" and str(f.get("faehigkeit", "")) == "besatzung" and f.get("tuerme", []) == [[8, 8]], "Phantom-Bau: Stufe-2-Karte, Besatzung und Turm-Pfeil (an/aus)")
	partie.erase("regeln")
	_pruefe(Phantom.season(Phantom.aus_partie(partie, "alt")) == 0, "Partie ohne Regeln (alt) wird Season 0")
	partie["experiment"] = {"stufen": [], "modell": "E0"}
	_pruefe(Phantom.aus_partie(partie, "x").is_empty(), "Experiment-Partie wird kein Phantom")
	# eingebaute Dateien sind Season 0: keine wird mehr gezogen
	var alle := 0
	for o: String in Phantom.ordner("verteidigung") + Phantom.ordner("angriff"):
		var d := DirAccess.open(o)
		if d != null:
			for datei in d.get_files():
				if datei.ends_with(".json") and Phantom.season(Phantom.lade(o + "/" + datei)) != Phantom.SEASON:
					alle += 1
	var gezogen := 0
	for e: Dictionary in Phantom.liste("verteidigung", true) + Phantom.liste("angriff"):
		if Phantom.season(Phantom.lade(str(e["pfad"]))) != Phantom.SEASON:
			gezogen += 1
	_pruefe(gezogen == 0, "Pool: %d Dateien anderer Seasons liegen als Archiv, gezogen wird keine" % alle)
	_pruefe(not Phantom.liste("verteidigung", true, 0).is_empty(), "Befehl 24 findet seine Phantom-Karten weiter (Season 0)")


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	match schritt:
		0:
			_pruefe_werte()
			_pruefe_phantom()
			_starte("normal", faelle[fall])
			schritt = 1
		1:
			if not bot.bereit():
				return false
			var wo := "Normalspiel/%s" % faelle[fall]
			_pruefe_standard(wo)
			_pruefe(bot.spiel.budget == Werte.START_BUDGET and (Werte.START_BUDGET == 150 or faelle[fall] != "brakk"), "%s: Startgeld %d" % [wo, bot.spiel.budget])
			_pruefe_karte(wo)
			fall += 1
			if fall < faelle.size():
				_starte("normal", faelle[fall])
			else:
				_starte("sandbox", "brakk")
				schritt = 2
		2:
			if not bot.bereit():
				return false
			_pruefe_standard("Sandbox")
			_starte("tutorial", "brakk")
			schritt = 3
		3:
			if not bot.bereit():
				return false
			_pruefe_standard("Tutorial")   # 7.12. (Paul): das Tutorial läuft mit den Regeln des Normalmodus
			_starte("brakk", "brakk")
			schritt = 4
		4:
			if bot.spiel == null or not bot.spiel.is_node_ready():
				return false
			_pruefe_alt("Brakk-Mode")
			# Zwischenstand: ein Normalspiel sichern, einmal ohne Regeln (Stand von vor dem 30.11.), einmal Brakk-Mode
			_starte("normal", "brakk")
			schritt = 5
		5:
			if not bot.bereit():
				return false
			var s: Node = bot.spiel
			var skript: GDScript = load("res://scripts/main.gd")
			skript.set("ohne_spuren", false)
			s.welle = 2
			s._speichere_zwischenstand()   # ohne_spuren bleibt bis nach dem Fortsetzen aus (Benutzerordner = Testordner)
			var d: Dictionary = skript.call("lies_zwischenstand")
			_pruefe((d.get("regeln", {}) as Dictionary).get("modell", "") == "B2", "Zwischenstand merkt die Regeln")
			d.erase("regeln")
			d.erase("experimente")
			var datei := FileAccess.open("user://zwischenstand.json", FileAccess.WRITE)
			datei.store_string(JSON.stringify(d))
			datei.close()
			Werte.experimente_aus()
			_starte("fortsetzen", "brakk")
			schritt = 6
		6:
			if not bot.bereit():
				return false
			_pruefe(bot.spiel.welle == 2, "alter Zwischenstand ohne Regeln: fortgesetzt in Runde %d" % bot.spiel.welle)
			_pruefe_standard("Fortgesetzt (ohne Regeln)")
			(load("res://scripts/main.gd") as GDScript).call("loesche_zwischenstand")
			(load("res://scripts/main.gd") as GDScript).set("ohne_spuren", true)
			# Phantom-Angriff auf ein Season-1-Phantom: der Bau verteidigt mit Stufen v2
			var pfad := "user://standardtest_phantom.json"
			var f := FileAccess.open(pfad, FileAccess.WRITE)
			f.store_string(JSON.stringify(_phantom_s1))
			f.close()
			_starte("", "brakk")
			schritt = 7
		7:
			if bot.spiel == null or not bot.spiel.is_node_ready():
				return false
			var s: Node = bot.spiel
			_pruefe(s.phantom_partie.starte_angriff("user://standardtest_phantom.json"), "Angriff auf ein Season-1-Phantom gestartet")
			var fab: Dictionary = s.fabriken.get(Vector2i(3, 3), {})
			_pruefe(Werte.v2("technogunner") and Werte.modell_name == "" and not Werte.experiment_aktiv(), "Angriff: Stufen v2 des Baus, alte Economy, kein Experiment")
			_pruefe(str(fab.get("wahl2", "")) == "lafette" and str(fab.get("faehigkeit", "")) == "besatzung", "Angriff: Fabrik steht mit Stufe-2-Karte und Besatzung")
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://standardtest_phantom.json"))
			_weg()
			return _ende()
	return false
