extends SceneTree
## Prüft die Zinsregeln und Rundenkurven der Economy-Modelle (Lauf 3).
##   1) die sechs Modelle L/F/S × alt/neu: Grundwerte wie E2, Summe Rundenbonus R1–19 ≈ 2850 (±10)
##   2) Staffelzinsen 0/100/150/300/600 → 0/20/25/35/42, Leck-Sperre, Checkpoint-Anteil (abgerundet)
##   3) ohne Modell und mit alten Zinsen gilt die Rechnung wie bisher
##   4) in einer Partie: Abrechnung, HUD-Vorschau und Meldung
##   5) echte Partien im eigenen Prozess: Meilensteine und Zinsen je Runde stehen in der Partie-Zeile
##   6) Determinismus E0 wie Teil A (werkzeuge/modelltest.gd)
##   7) 29.11. B2: Prämien als Beute – Abzug je verlorenem Leben, Buchung Beute → Zinsen → Rundenwert, Gegenangriff
##
## Aufruf:
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/zinstest.gd

const KURVEN: Array[String] = ["L", "F", "S"]
const NAMEN: Array[String] = ["L-alt", "F-alt", "S-alt", "L-neu", "F-neu", "S-neu"]

var fehler := 0
var schritt := "rechnen"
var bot: BotApi


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _process(_delta: float) -> bool:
	match schritt:
		"rechnen":
			_summen()
			_zinsen()
			Werte.lade_modell("L-neu")
			bot = BotApi.neue_partie(root, "brakk", 4242)
			schritt = "partie"
		"partie":
			if bot.bereit():
				_in_der_partie()
				bot.spiel.queue_free()
				Werte.modell_zuruecksetzen()
				_beute_rechnen()
				Werte.lade_modell("B2")
				bot = BotApi.neue_partie(root, "brakk", 4242)
				schritt = "beute"
		"beute":
			if bot.bereit():
				_beute_in_der_partie()
				bot.spiel.queue_free()
				Werte.modell_zuruecksetzen()
				schritt = "prozesse"
		"prozesse":
			_partien()
			print("TEST ZINS %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
			quit(0 if fehler == 0 else 1)
			return true
	return false


# ------------------------------------------------------------------ 1) Modelle und Summen

func _summen() -> void:
	var e2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Werte.modell_pfad("E2")))
	print("     Modell  | Summe Rundenbonus R1–19 | R1 / R7 / R13 / R20")
	for m: String in NAMEN:
		var g: String = Werte.pruefe_modell(m)
		_pruefe(g == "", "Modell-Datei %s gültig%s" % [m, "" if g == "" else ": " + g])
		Werte.lade_modell(m)
		var summe := 0
		for nr in range(1, 20):
			summe += Werte.wellen_bonus(nr)
		print("     %-7s | %d | %d / %d / %d / %d" % [m, summe, Werte.wellen_bonus(1), Werte.wellen_bonus(7), Werte.wellen_bonus(13), Werte.wellen_bonus(20)])
		_pruefe(absi(summe - 2850) <= 10, "%s: Summe %d liegt bei 2850 ± 10" % [m, summe])
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Werte.modell_pfad(m)))
		var grund := ["STANDARD_BUDGET", "WAELLE_AB_WELLE", "STARTPAKET_WAELLE", "NACHSCHUB_WAELLE", "NACHSCHUB_STELLUNGEN", "NACHSCHUB_WAELLE_VERFALLEN"]
		_pruefe(grund.all(func(k: String) -> bool: return d.get(k) == e2.get(k)), "%s: Start, Nachschub und Wälle wie E2" % m)
	Werte.lade_modell("F-alt")
	_pruefe(range(1, 20).all(func(n: int) -> bool: return Werte.wellen_bonus(n) == 150) and Werte.wellen_bonus(20) == 200, "F: R1–R19 je 150, R20 200")
	Werte.lade_modell("S-alt")
	var soll_s := func(n: int) -> int: return 120 if n <= 6 else (150 if n <= 12 else (177 if n <= 19 else 200))
	_pruefe(range(1, 21).all(func(n: int) -> bool: return Werte.wellen_bonus(n) == soll_s.call(n)), "S: 120 / 150 / 177, R20 200")
	for k: String in KURVEN:
		Werte.lade_modell(k + "-alt")
		var alt: Array = range(1, 21).map(func(n: int) -> int: return Werte.wellen_bonus(n))
		Werte.lade_modell(k + "-neu")
		_pruefe(alt == range(1, 21).map(func(n: int) -> int: return Werte.wellen_bonus(n)), "%s: alt und neu haben dieselbe Kurve" % k)
	Werte.modell_zuruecksetzen()
	_pruefe(Werte.BONUS_LISTE.is_empty() and Werte.ZINS_STAFFEL.is_empty() and not Werte.ZINS_LECK_SPERRE and not Werte.ZINS_CP_FAKTOR, "modell_zuruecksetzen(): neue Werte wieder aus")
	# falsche Listen werden gemeldet
	var pfad := OS.get_user_data_dir().path_join("zinstest_kaputt.json")
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	for fall: String in ['{"BONUS_LISTE": [100, 100]}', '{"ZINS_STAFFEL": [[200, 0.1], [100, 0.2]]}', '{"ZINS_STAFFEL": [[100]]}', '{"ZINS_LECK_SPERRE": 1}']:
		var f := FileAccess.open(pfad, FileAccess.WRITE)
		f.store_string(fall)
		f.close()
		_pruefe(Werte.pruefe_modell(pfad) != "", "Fehler gemeldet für %s" % fall)
	DirAccess.remove_absolute(pfad)


# ------------------------------------------------------------------ 2) + 3) Rechenregeln

func _zinsen() -> void:
	Werte.lade_modell("L-neu")
	var staende := [0, 100, 150, 300, 600]
	var ist: Array = staende.map(func(b: int) -> int: return Werte.zinsen(b, 1))
	_pruefe(ist == [0, 20, 25, 35, 42], "Staffel: Kontostand %s → Zins %s" % [str(staende), str(ist)])
	_pruefe(Werte.zins_ende(300, 1, false, 2, 2) == 35 and Werte.zins_ende(300, 8, false, 2, 2) == 35, "alle Checkpoints gehalten: voller Zins")
	_pruefe(staende.all(func(b: int) -> bool: return Werte.zins_ende(b, 8, true, 2, 2) == 0 and Werte.zins_ende(b, 1, true, 2, 2) == 0), "mit Leck: 0")
	var halb: Array = staende.map(func(b: int) -> int: return Werte.zins_ende(b, Werte.CHECKPOINTS_AB_WELLE, false, 1, 2))
	_pruefe(halb == [0, 10, 12, 17, 21], "1 von 2 Checkpoints: die Hälfte, abgerundet → %s" % str(halb))
	_pruefe(Werte.zins_ende(600, 8, false, 0, 2) == 0, "kein Checkpoint: 0")
	_pruefe(Werte.zins_ende(300, Werte.CHECKPOINTS_AB_WELLE - 1, false, 1, 2) == 35, "vor Runde %d zählt der Checkpoint-Anteil nicht" % Werte.CHECKPOINTS_AB_WELLE)
	Werte.lade_modell("L-alt")
	_pruefe(Werte.zinsen(600, 5) == 0 and Werte.zinsen(600, 6) == 30 and Werte.zins_ende(600, 8, true, 0, 2) == 30 and not Werte.zins_regeln_neu(), "L-alt: Zinsen wie E2, ohne Leck-Sperre und Checkpoint-Anteil")
	Werte.modell_zuruecksetzen()
	var gleich := true
	for b: int in [0, 99, 100, 150, 499, 500, 900]:
		for nr: int in [1, 8, 20]:
			gleich = gleich and Werte.zins_ende(b, nr, true, 0, 2) == mini(b / 100, 5) * 10
	_pruefe(gleich and not Werte.zins_regeln_neu(), "ohne Modell: je 100 → 10, höchstens 50, auch mit Leck und ohne Checkpoints")


# ------------------------------------------------------------------ 4) in der Partie

func _in_der_partie() -> void:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	s.budget = 300
	s._leben_vor_runde = s.leben
	_pruefe(s.zins_jetzt() == 35, "HUD-Vorschau in der Bauphase: 35 bei 300 Gold")
	s._leben_vor_runde = s.leben + 3   # die letzte Welle hatte ein Leck – für die neue Bauphase egal
	_pruefe(s.zins_jetzt() == 35, "Ein Leck der letzten Runde sperrt die Vorschau der neuen nicht")
	var z: int = s._rechne_zinsen()
	_pruefe(z == 0 and s.zins_runde["leck"] and s.zins_meldung() == "Zinsen 0 – Leck in dieser Runde", "Abrechnung mit Leck: 0, Meldung „%s“" % s.zins_meldung())
	s._leben_vor_runde = s.leben
	s.welle = Werte.CHECKPOINTS_AB_WELLE
	k.cp_feind[0] = true
	z = s._rechne_zinsen()
	_pruefe(z == 17 and s.zins_meldung() == "Zinsen 17 · Checkpoints 1/2", "Abrechnung mit 1 von 2 Checkpoints: %d, Meldung „%s“" % [z, s.zins_meldung()])
	_pruefe(s.zins_jetzt() == 17, "HUD-Vorschau rechnet den Checkpoint-Anteil mit")
	k.cp_feind[0] = false
	# der echte Weg durchs Rundenende: Abrechnung und Meldung zusammen mit der nächsten Bauphase
	s.welle = 2
	s.budget = 300
	s._leben_vor_runde = s.leben
	var vorher: int = s.budget
	s._welle_geschafft()
	_pruefe(s.zins_runde.get("zins", -1) == 35 and s.budget >= vorher + 35 + Werte.wellen_bonus(2), "Rundenende zahlt 35 Zinsen (Gold %d → %d)" % [vorher, s.budget])
	_pruefe(str(s._meldung).begins_with("Zinsen 35 · Checkpoints 2/2") and "Nachschub" in str(s._meldung), "Meldung bleibt neben dem Nachschub stehen: „%s“" % s._meldung)


# ------------------------------------------------------------------ 7) B2: Beute

func _beute_rechnen() -> void:
	_pruefe(Werte.beute_abrechnung(100, 3) == {"zahlt": 100, "abzug": 0, "prozent": 0} and not Werte.PRAEMIE_AM_ENDE, "ohne Modell: keine Beute-Regel, kein Abzug")
	var ohne_beute: Array = []
	for m: String in ["B1", "F-neu", "F-neu0"]:
		Werte.lade_modell(m)
		if Werte.PRAEMIE_AM_ENDE:
			ohne_beute.append(m)
	_pruefe(ohne_beute.is_empty(), "B1, F-neu und F-neu0 zahlen Prämien weiter sofort")
	_pruefe(Werte.lade_modell("F-neu0") == "" and Werte.BONUS_JE_CHECKPOINT == 0 and Werte.PRAEMIE_FAKTOR == 1.0, "F-neu0 = F-neu ohne Checkpoint-Gold")
	_pruefe(Werte.lade_modell("B2") == "" and Werte.PRAEMIE_AM_ENDE and Werte.BONUS_JE_CHECKPOINT == 0 and Werte.PRAEMIE_FAKTOR == 1.5 and Werte.START_BUDGET == 150, "B2 gültig: Beute am Rundenende, Prämien × 1,5, 150 Startgeld, kein Checkpoint-Gold")
	_pruefe(Werte.praemie(2) == 3 and Werte.praemie(8) == 12 and Werte.praemie(15) == 23, "B2: Prämien 2 / 8 / 15 werden 3 / 12 / 23 (je Abschuss gerundet)")
	_pruefe(Werte.wellen_bonus(1) == 150 and Werte.wellen_bonus(19) == 150 and Werte.wellen_bonus(20) == 200, "B2: Rundenwert 150 je Runde, R20 200")
	_pruefe(Werte.zins_ende(300, 1, false, 2, 2) == 35, "B2: 300 Gold übrig ergeben 35 Zinsen")
	for fall: Array in [[0, 100, 0], [2, 80, 20], [5, 50, 50], [7, 50, 50]]:
		var a := Werte.beute_abrechnung(100, int(fall[0]))
		_pruefe(a["zahlt"] == fall[1] and a["prozent"] == fall[2], "100 Beute, %d Leben verloren: %d ausgezahlt (−%d %%)" % [fall[0], a["zahlt"], a["prozent"]])
	_pruefe(Werte.beute_abrechnung(37, 1)["zahlt"] == 33, "abgerundet: 37 Beute mit 1 Leben ergeben 33")
	Werte.modell_zuruecksetzen()
	_pruefe(not Werte.PRAEMIE_AM_ENDE and Werte.BEUTE_ABZUG_MAX == 0.0 and Werte.BEUTE_ABZUG_JE_LEBEN == 0.0, "zurückgesetzt: Standardwerte")


func _runde_beenden(verloren: int) -> Array:
	var s: Node = bot.spiel
	s.welle = 2
	s.phase = 1
	s.endkampf = false
	s.leben = 15
	s._leben_vor_runde = 15 + verloren
	s.budget = 100
	s.beute = 100
	s.zins_runde = {}
	s.runde_geld = {"beute": 0, "beute_abzug": 0, "rundenwert": 0}
	s._welle_geschafft()
	return [s.budget, str(s._meldung)]


func _beute_in_der_partie() -> void:
	var s: Node = bot.spiel
	# Abschuss in der Welle: nichts aufs Konto, alles in die Beute
	s.budget = 300
	s.beute = 0
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, s.karte, "hund", 1.0, Werte.START_ZELLE, 0)
	s.gegner.append(g)
	s.gegner_besiegt(g)
	var praemie := Werte.praemie(int(Werte.GEGNER["hund"]["praemie"]))
	_pruefe(s.budget == 300 and s.beute == praemie and s.beute_zahlen != null and s.beute_zahlen.zahlen.size() == (1 if BeuteZahlen.ZEIGEN else 0), "Abschuss in der Welle: Gold bleibt 300, Beute %d (Zahl „+%d“ über dem Gegner: %s)" % [s.beute, praemie, "ja" if BeuteZahlen.ZEIGEN else "aus seit 2.12."])
	var w: Dictionary = s.naechste_welle()
	var summe := 0
	for gruppe: Dictionary in w["gruppen"]:
		summe += int(gruppe["anzahl"]) * Werte.praemie(int(Werte.GEGNER[gruppe["typ"]]["praemie"]))
	var alle := 0
	for liste: String in ["trupps", "wurf"]:
		for trupp: Array in w[liste]:
			for typ: String in trupp:
				alle += Werte.praemie(int(Werte.GEGNER[typ]["praemie"]))
	_pruefe(s.beute_hoechstens(w) == summe and summe == alle and summe > 0, "„Beute bis %d“ = alle Gegner der Welle samt Würfen" % summe)

	var r := _runde_beenden(0)
	_pruefe(r[0] == 100 + 100 + 30 + 150 and s.zins_runde["zins"] == 30 and s.runde_geld == {"beute": 100, "beute_abzug": 0, "rundenwert": 150}, "100 übrig + 100 Beute: Zinsen auf 200 = %d, dann 150 Rundenwert (Gold %d)" % [s.zins_runde["zins"], r[0]])
	_pruefe(str(r[1]).begins_with("Beute 100 · Zinsen 30 (Checkpoints 2/2) · Rundenwert 150") and not "(−" in str(r[1]), "Meldung: „%s“" % r[1])
	r = _runde_beenden(2)
	_pruefe(r[0] == 100 + 80 + 150 and s.zins_runde["zins"] == 0 and s.runde_geld["beute"] == 80 and s.runde_geld["beute_abzug"] == 20, "2 Leben verloren: Beute 80, Zinsen 0 (Leck), Gold %d" % r[0])
	_pruefe(str(r[1]).begins_with("Beute 80 (−20 %: 2 Leben) · Zinsen 0 – Leck · Rundenwert 150"), "Meldung mit Leck: „%s“" % r[1])
	r = _runde_beenden(7)
	_pruefe(r[0] == 100 + 50 + 150 and s.runde_geld["beute"] == 50, "7 Leben verloren: höchstens 50 %% Abzug, Beute 50, Gold %d" % r[0])
	_pruefe(s.beute == 0, "nach der Abrechnung ist die Beute leer")

	# Runde 20: erst wird die Beute des Abwehrteils wie an einem Rundenende gezahlt, im Gegenangriff dann sofort
	s.welle = Werte.LETZTE_RUNDE
	s.phase = 1
	s.endkampf = false
	s.leben = 15
	s._leben_vor_runde = 15
	s.budget = 100
	s.beute = 100
	s.runde_geld = {"beute": 0, "beute_abzug": 0, "rundenwert": 0}
	for i in s.karte.cp_feind.size():
		s.karte.cp_feind[i] = false
	s._starte_gegenangriff()
	_pruefe(s.budget == 100 + 100 + 30 + 200 and s.beute == 0 and s.endkampf, "Gegenangriff: vorher 100 Beute, 30 Zinsen darauf und 200 Rundenwert (Gold %d)" % s.budget)
	var vorher: int = s.budget
	var h := Gegner.new()
	s.figuren.add_child(h)
	h.start(s, s.karte, "hund", 1.0, Werte.START_ZELLE, 0)
	s.gegner.append(h)
	s.gegner_besiegt(h)
	_pruefe(s.budget == vorher + praemie and s.beute == 0 and s.runde_geld["beute"] == 100 + praemie, "Im Gegenangriff kommt die Prämie sofort aufs Konto")


# ------------------------------------------------------------------ 5) + 6) eigene Prozesse

func _godot(args: Array) -> Array:
	var ausgabe: Array = []
	var kopf := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--audio-driver", "Dummy", "-s"]
	var code := OS.execute(OS.get_executable_path(), kopf + args, ausgabe, true)
	return [code, "\n".join(PackedStringArray(ausgabe))]


func _spiele(rest: Array) -> Dictionary:
	var ziel := OS.get_user_data_dir().path_join("zinstest.jsonl")
	DirAccess.remove_absolute(ziel)
	var e := _godot(["werkzeuge/labor.gd", "--", "spiele", ziel] + rest)
	if "SCRIPT ERROR" in str(e[1]):
		_pruefe(false, "Skriptfehler in der Partie:\n" + str(e[1]))
	if not FileAccess.file_exists(ziel):
		_pruefe(false, "Partie lieferte nichts:\n" + str(e[1]))
		return {}
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ziel).split("\n", false)[0])
	DirAccess.remove_absolute(ziel)
	return p


func _partien() -> void:
	for fall: Array in [["L-neu", "W6:K7", "4242"], ["S-neu", "P1", "1"]]:
		print("--- %s mit %s, volle Partie" % [fall[1], fall[0]])
		var p := _spiele([fall[2], "1", "brakk", fall[1], "reaktiv=0", "modelle=" + fall[0]])
		if p.is_empty():
			continue
		var m: Dictionary = p.get("meilensteine", {})
		var teile: PackedStringArray = []
		for name: String in m:
			teile.append("%s %s" % [name, "–" if m[name] == null else "R%d" % int(m[name])])
		print("     %s R%d | %s" % [p["ergebnis"], int(p["runde"]), ", ".join(teile)])
		var zinsen: PackedStringArray = []
		var stimmig := true
		var gesperrt := 0
		var abgerechnet := 0
		for r: Dictionary in p["runden"]:
			stimmig = stimmig and r.has("zins")
			zinsen.append("%d%s" % [int(r.get("zins", 0)), "L" if bool(r.get("zins_leck", false)) else ""])
			if r.has("zins_leck"):
				abgerechnet += 1
				var leck := int(r["leben_nachher"]) < int(r["leben_vorher"])
				stimmig = stimmig and bool(r["zins_leck"]) == leck and (not leck or int(r["zins"]) == 0)
				gesperrt += int(leck)
		print("     Zinsen je Runde (L = Leck-Sperre): ", " ".join(zinsen))
		_pruefe(m.size() == 10 and m.has("fabrik_3") and m.has("turmstufe2_erste"), "Feld meilensteine mit zehn Einträgen")
		_pruefe(stimmig and abgerechnet > 0, "Jede Runde hat „zins“; Leck-Sperre genau in den %d von %d Runden mit Lebensverlust" % [gesperrt, abgerechnet])
		if fall[1] == "P1":
			print("     P1: %d von %d Zügen gelungen, nicht_moeglich %d" % [int(p["aktionen"]["gelungen"]), int(p["aktionen"]["gesamt"]), int(p["nicht_moeglich"])])
			_pruefe(m.values().any(func(v: Variant) -> bool: return v != null), "Meilensteine auch für die Paul-Linie")
	print("--- Determinismus (modelltest)")
	var mt := _godot(["werkzeuge/modelltest.gd"])
	for zeile: String in str(mt[1]).split("\n"):
		if "Ergebnis-Zeile" in zeile or "TEST MODELL" in zeile or zeile.begins_with("FEHL"):
			print("     ", zeile.strip_edges())
	_pruefe(mt[0] == 0, "modelltest grün (E0 wie vor Teil A)")
