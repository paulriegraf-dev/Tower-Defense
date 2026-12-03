extends SceneTree
## Prüft die Economy-Modelle (labor/modelle/*.json):
##   1) alle mitgelieferten Dateien sind gültig, unbekannte Schlüssel und falsche Typen werden mit Dateiname gemeldet
##   2) zinsen() und wellen_bonus() mit den neuen Werten, modell_zuruecksetzen() stellt die Standards her
##   3) E1 über drei Runden mit Kaufplan „einfach“: Nachschub ab Runde 1, Wälle verfallen, Stellungen sparen an
##   4) Determinismus: Samen 4242, brakk, „einfach“, 8 Runden mit E0 = die vor dem Umbau erzeugte Referenzzeile
##      (werkzeuge/modelltest_referenz.jsonl). Nach gewollten Änderungen an Balance oder Simulation neu erzeugen.
##      3.12.: neu erzeugt nach Wellen v2 (neue Pläne R3–6/8–18, Zange, Sanitäter-Bremse, Myriaden-Eliten) – R1–4 blieben identisch.
##
## Aufruf:
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/modelltest.gd

const REFERENZ := "res://werkzeuge/modelltest_referenz.jsonl"
const NEUE_FELDER: Array[String] = ["modell", "sek_echt", "zuege", "meilensteine", "zins", "zins_leck", "beute", "beute_abzug", "rundenwert"]   # gab es vor dem Umbau nicht bzw. hängt an der Uhr

var fehler := 0
var schritt := "werte"
var bot: BotApi
var plan: Kaufplan
var standard := {}
var gesehen := {}


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _stand() -> Dictionary:
	var aus := {}
	var s: GDScript = Werte
	for n: String in Werte.MODELL_SCHLUESSEL:
		var v: Variant = s.get(n)
		aus[n] = v.duplicate(true) if v is Array or v is Dictionary else v
	aus["START_BUDGET"] = Werte.START_BUDGET
	return aus


func _process(_delta: float) -> bool:
	match schritt:
		"werte":
			_pruefe_werte()
			_pruefe(Werte.lade_modell("E1") == "" and Werte.modell_name == "E1", "E1 geladen, modell_name = E1")
			bot = BotApi.neue_partie(root, "brakk", 4242)
			plan = Kaufplan.new("einfach", 4242)
			schritt = "warten"
		"warten":
			if bot.bereit():
				bot.spiel._tempo_faktor = 8.0
				Engine.time_scale = Werte.SPIELTEMPO * 8.0
				Engine.max_physics_steps_per_frame = 10
				schritt = "bauen"
		"bauen":
			var s: Node = bot.spiel
			var nr: int = s.welle
			gesehen[nr] = [s.freie_waelle, s.freie_stellungen]
			print("     Runde %d, Beginn der Bauphase: %d freie Wälle, %d freie Stellungen" % [nr, s.freie_waelle, s.freie_stellungen])
			if nr >= 3:
				_pruefe(gesehen.get(1) == [5, 1], "R1: Nachschub schon in der ersten Bauphase (5 Wälle, 1 Stellung)")
				_pruefe(gesehen.has(2) and gesehen[2][0] == 5, "R2: freie_waelle = 5")
				_pruefe(gesehen[3][0] == 5, "R3: freie_waelle wieder 5 (nicht 10) – Wälle verfallen")
				_pruefe(gesehen[3][1] == 3, "R3: freie_stellungen = 3 – Stellungen werden angespart (R1, R2, R3)")
				schritt = "zurueck"
				return false
			plan.kaufe(bot)
			var r := bot.welle_starten()
			_pruefe(r["ok"], "Runde %d gestartet %s" % [nr, r["grund"]])
			if not r["ok"]:
				schritt = "zurueck"
				return false
			schritt = "welle"
		"welle":
			if bot.spiel.phase == 1:
				return false
			if bot.spiel.phase == 2:
				_pruefe(false, "Partie zu Ende, bevor R3 erreicht war")
				schritt = "zurueck"
				return false
			schritt = "bauen"
		"zurueck":
			bot.spiel.queue_free()
			Werte.modell_zuruecksetzen()
			var jetzt := _stand()
			_pruefe(var_to_str(jetzt) == var_to_str(standard) and Werte.modell_name == "", "modell_zuruecksetzen(): alle Werte wieder Standard")
			bot = BotApi.neue_partie(root, "brakk", 4242)
			schritt = "standard"
		"standard":
			if bot.bereit():
				# 30.11.: ohne Modell lädt die Partie den Standard B2 (das alte Spiel = E0 ohne Stufen, siehe _determinismus)
				_pruefe(Werte.modell_name == Werte.STANDARD_MODELL and bot.spiel.freie_waelle == 5 and bot.spiel.freie_stellungen == 1 and bot.spiel.budget == 150, "Ohne Modell: Standard B2 – R1 mit Nachschub (5 Wälle, 1 Stellung), 150 Startgeld")
				bot.spiel.queue_free()
				schritt = "determinismus"
		"determinismus":
			_determinismus()
			print("TEST MODELL %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
			quit(0 if fehler == 0 else 1)
			return true
	return false


func _pruefe_werte() -> void:
	standard = _stand()
	for m: String in ["E0", "E1", "E2", "E3", "E4"]:
		var g: String = Werte.pruefe_modell(m)
		_pruefe(g == "", "Modell-Datei %s gültig%s" % [m, "" if g == "" else ": " + g])
	_pruefe(var_to_str(_stand()) == var_to_str(standard), "pruefe_modell() ändert nichts")
	# Fehlerfälle: unbekannter Schlüssel, falscher Typ, falsche Länge, fehlende Datei
	var pfad := OS.get_user_data_dir().path_join("modelltest_kaputt.json")
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	for fall: Array in [['{"KOSTEN_WALL": 5, "KOSTEN_MAUER": 3}', "KOSTEN_MAUER"], ['{"KOSTEN_WALL": "billig"}', "KOSTEN_WALL"], ['{"KOSTEN_STUFE": [1, 2]}', "KOSTEN_STUFE"], ['{"NACHSCHUB_WAELLE": 1.5}', "NACHSCHUB_WAELLE"]]:
		var f := FileAccess.open(pfad, FileAccess.WRITE)
		f.store_string(fall[0])
		f.close()
		var g: String = Werte.pruefe_modell(pfad)
		_pruefe("modelltest_kaputt.json" in g and str(fall[1]) in g, "Fehler gemeldet: %s" % g)
	DirAccess.remove_absolute(pfad)
	_pruefe(Werte.pruefe_modell("gibtsnicht") != "", "Fehlende Datei wird gemeldet")
	# neue Werte und Rechenregeln
	_pruefe(Werte.zinsen(500, 1) == 50 and Werte.wellen_bonus(5) == 125 and Werte.wellen_bonus(3) == 117 and Werte.wellen_bonus(19) == 195, "Standard: Zinsen ab R1, Rundenbonus wie bisher")
	Werte.lade_modell("E2")
	_pruefe(Werte.zinsen(500, 5) == 0 and Werte.zinsen(500, 6) == 30 and Werte.START_BUDGET == 150, "E2: keine Zinsen vor R6, ab R6 höchstens 30, Startgeld 150")
	_pruefe(Werte.zins_stufen() == 3 and Werte.startpaket_waelle() == 0, "E2: Zinsdeckel und Startpaket kommen bei Brakk aus dem Modell")
	Werte.lade_modell("E3")
	_pruefe(Werte.kosten_stellung() == 20 and var_to_str(Werte.kosten_stufen()) == var_to_str([125, 250, 500] as Array[int]) and Werte.KOSTEN_FABRIK_PROZENT == 15.0, "E3: Stellung 20, Stufen 125/250/500, Fabrik +15 %")
	_pruefe(Werte.START_BUDGET == 120 and Werte.zins_stufen() == 5, "E3 nach E2: Werte aus E2 sind wieder weg")
	Werte.lade_modell("E4")
	_pruefe(Werte.wellen_bonus(9) == 90 + 45 and Werte.wellen_bonus(10) == 90 + 50 + 10 and Werte.wellen_bonus(12) == 90 + 60 + 30, "E4: Rundenbonus 90 + 5·R, ab R10 zusätzlich 10 je Runde")
	Werte.modell_zuruecksetzen()
	_pruefe(var_to_str(_stand()) == var_to_str(standard), "Nach den Rechenproben wieder Standard")


static func _ohne_neue(zeile: String) -> String:
	var p: Variant = JSON.parse_string(zeile)
	if not (p is Dictionary):
		return ""
	for k: String in NEUE_FELDER:
		p.erase(k)
	for r: Dictionary in p.get("runden", []):
		for k: String in NEUE_FELDER:
			r.erase(k)
		for k: String in ["waelle", "durch_waelle", "weg_voll"]:   # 29.11.: neue Angaben zum Bau
			(r.get("bau", {}) as Dictionary).erase(k)
	return JSON.stringify(p, "", true)


func _determinismus() -> void:
	var ziel := OS.get_user_data_dir().path_join("modelltest_determinismus.jsonl")
	DirAccess.remove_absolute(ziel)
	var ausgabe: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--audio-driver", "Dummy",
			"-s", "werkzeuge/labor.gd", "--", "spiele", ziel, "4242", "1", "brakk", "einfach", "runden=8", "modelle=E0", "stufen=keine"], ausgabe, true)   # 30.11.: altes Spiel = E0 ohne Stufen v2
	_pruefe(code == 0 and FileAccess.file_exists(ziel), "Determinismus-Partie gespielt (Exit %d)" % code)
	if not FileAccess.file_exists(ziel):
		print("\n".join(PackedStringArray(ausgabe)))
		return
	var neu := FileAccess.get_file_as_string(ziel).split("\n", false)[0]
	var alt := FileAccess.get_file_as_string(REFERENZ).split("\n", false)[0]
	var pn: Dictionary = JSON.parse_string(neu)
	var pa: Dictionary = JSON.parse_string(alt)
	_pruefe(str(pn.get("modell", "")) == "E0", "Partie-Zeile trägt das Feld modell = E0")
	for i in mini(pn["runden"].size(), pa["runden"].size()):
		var a: Dictionary = pa["runden"][i]
		var n: Dictionary = pn["runden"][i]
		var gleich := true
		for k: String in ["runde", "leben_vorher", "leben_nachher", "geld_bauphase", "geld_start", "geld_ende"]:
			gleich = gleich and a.get(k) == n.get(k)
		print("     R%d vorher/nachher: Leben %d/%d, Geld Bauphase %d/%d, Ende %d/%d %s" % [int(a["runde"]), a["leben_nachher"], n["leben_nachher"], a["geld_bauphase"], n["geld_bauphase"], a["geld_ende"], n["geld_ende"], "" if gleich else "<-- abweichend"])
	_pruefe(_ohne_neue(neu) == _ohne_neue(alt), "Ergebnis-Zeile identisch mit der Referenz von vor dem Umbau (%d Runden)" % pa["runden"].size())
	DirAccess.remove_absolute(ziel)
