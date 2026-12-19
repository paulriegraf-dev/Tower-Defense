extends SceneTree
## 29.11. Stufen v2: prüft jede Stufe-2- und Stufe-3-Wahl.
##   1) Rechenregeln direkt (Werte, Panzerknacker, Sperrfeuer, Sperren, Rückstoß, Ionisierung, Pfützen)
##   2) je Fall eine Sandbox-Partie über 3 Runden: Fabriken mit der Wahl, Stellungen neben einem Geschützturm – die
##      Wirkung muss mindestens einmal gegriffen haben
##   3) Besatzung: dieselbe Welle mit und ohne Pfeil auf den Turm – mit Besatzung kommt mehr Schaden aus dem Turm
##
## Aufruf (die Skriptfehler zählt der Aufrufer im Protokoll: „SCRIPT ERROR“ darf nicht vorkommen):
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/stufentest.gd -- [nur=<Teil eines Fallnamens>] [runden=3]

const START_RUNDE := 11   # ab hier kommen auch gepanzerte und große Gegner

## [Truppe, Stufe-2-Wahl, Stufe-3-Wahl, [Zähler, die > 0 sein müssen], ohne Stellungen?]
const FAELLE: Array = [
	["technogunner", "panzerknacker", "bollwerk", ["panzerknacker"], false],
	["technogunner", "sperrfeuer", "minigun", ["sperrfeuer"], false],
	["technogunner", "lafette", "feuerteam", ["niederhalten"], false],
	["technogunner", "feuerleitung", "besatzung", ["turm_uebernimmt", "besatzung_turmangriff", "besatzung_schaden"], false],   # 06.12.: der Turm feuert, nicht die Truppe
	["scharfschuetze", "rhythmus", "markierung", ["rhythmus"], false],
	["scharfschuetze", "kaliber", "durchschuss", ["kaliber_stoss"], false],
	["scharfschuetze", "spaeher", "laser", ["betaeubung"], false],
	["scharfschuetze", "spaeher_turm", "besatzung", ["turm_uebernimmt", "besatzung_schaden"], false],
	["plasmawerfer", "rueckstoss", "brandfeld", ["rueckstoss"], true],
	["plasmawerfer", "ueberladung", "abpraller", [], false],
	["plasmawerfer", "ionisierung", "plasmagel", ["ionisierung", "ionen_bonus"], false],
	["plasmawerfer", "plasmaleitung", "besatzung", ["pfuetze", "pfuetzen_schaden", "besatzung_schaden"], false],
	# Die Stufe-2-Wirkung geht auf die Turmschüsse über (06.12.: die Besatzung schießt nicht mehr selbst – besatzungtest.gd prüft alle 36 Fälle)
	["technogunner", "panzerknacker", "besatzung", ["panzerknacker", "besatzung_schaden"], false],
	["scharfschuetze", "spaeher", "besatzung", ["betaeubung", "besatzung_schaden"], false],
	["scharfschuetze", "rhythmus", "durchschuss", ["rhythmus"], false],
]

var fehler := 0
var nur := ""
var runden := 3
var schritt := "regeln"
var fall := -1
var bot: BotApi
var gespielt := 0
var _turm := Karte.KEINE
var _stellungen: Array[Vector2i] = []
var _fabriken: Array[Vector2i] = []
var _warte := 0
var _stand := {}
var _ab_ergebnis := {}
var _ab_lauf := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nur="):
			nur = a.get_slice("=", 1)
		elif a.begins_with("runden="):
			runden = int(a.get_slice("=", 1))
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_STUFEN", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _ende() -> bool:
	print("TEST STUFEN %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
	quit(0 if fehler == 0 else 1)
	return true


func _neue_sandbox(alle_an: bool) -> void:
	var leer: Array[String] = []
	Werte.stufen_vorgabe = Werte.stufen_liste("alle") if alle_an else leer
	Werte.stufen_vorgabe_gesetzt = true   # 30.11.: ohne Vorgabe gälte der Standard (alle drei)
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "sandbox")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var s: Node = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)


func _tempo() -> void:
	bot.spiel._tempo_faktor = 8.0
	Engine.time_scale = Werte.SPIELTEMPO * 8.0
	Engine.max_physics_steps_per_frame = 10


func _process(_delta: float) -> bool:
	match schritt:
		"regeln":
			_pruefe_werte()
			_neue_sandbox(true)
			schritt = "direkt"
		"direkt":
			if bot.bereit():
				_pruefe_direkt()
				bot.spiel.queue_free()
				schritt = "aus"
		"aus":
			_warte += 1
			if _warte > 3:
				_warte = 0
				_neue_sandbox(false)
				schritt = "aus_pruefen"
		"aus_pruefen":
			if bot.bereit():
				_pruefe_schalter_aus()
				bot.spiel.queue_free()
				if nur == "" or nur in "labor":
					_neue_sandbox(true)
					schritt = "labor"
				else:
					schritt = "naechster"
		"labor":
			if bot.bereit():
				_pruefe_labor_bot()
				bot.spiel.queue_free()
				schritt = "naechster"
		"naechster":
			_warte += 1
			if _warte <= 3:
				return false
			_warte = 0
			fall += 1
			while fall < FAELLE.size() and nur != "" and not nur in _name(fall):
				fall += 1
			if fall >= FAELLE.size():
				if nur == "" or nur in "vergleich":
					_neue_sandbox(true)
					schritt = "vergleich_aufbau"
					return false
				return _ende()
			_neue_sandbox(true)
			gespielt = 0
			schritt = "aufbau"
		"aufbau":
			if not bot.bereit():
				return false
			_tempo()
			if not _baue_fall(FAELLE[fall], true):
				bot.spiel.queue_free()
				schritt = "naechster"
				return false
			schritt = "start"
		"start":
			bot.spiel.leben = 9999
			bot.spiel.budget = 999999
			var r := bot.welle_starten()
			if not r["ok"]:
				_pruefe(false, "%s: Welle startet nicht (%s)" % [_name(fall), r["grund"]])
				bot.spiel.queue_free()
				schritt = "naechster"
				return false
			schritt = "welle"
		"welle":
			if bot.spiel.phase == 1:
				return false
			gespielt += 1
			if gespielt < runden and bot.spiel.phase == 0:
				schritt = "start"
				return false
			_werte_fall_aus(FAELLE[fall])
			bot.spiel.queue_free()
			schritt = "naechster"
		"vergleich_aufbau":
			if not bot.bereit():
				return false
			_tempo()
			if not _baue_fall(["technogunner", "sperrfeuer", "besatzung", [], false], false):
				return _ende()
			bot.spiel.leben = 9999
			_stand = bot.sichern()
			_ab_lauf = 0
			schritt = "vergleich_start"
		"vergleich_start":
			if _ab_lauf == 1:
				bot.laden(_stand)
				for f in _fabriken:
					_pruefe(bot.spiel.schalte_turm_zuweisung(f, _turm), "Vergleich: Pfeil auf den Turm gesetzt")
					break
			bot.spiel.stufenwerk.zaehler = {}
			var r := bot.welle_starten()
			if not r["ok"]:
				_pruefe(false, "Vergleich: Welle startet nicht (%s)" % r["grund"])
				return _ende()
			schritt = "vergleich_welle"
		"vergleich_welle":
			if bot.spiel.phase == 1:
				return false
			var turm := float((bot.spiel.runde_stats.get("turm:geschuetz", {}) as Dictionary).get("schaden", 0.0))
			var besatzung := float(bot.spiel.stufenwerk.zaehler.get("besatzung_schaden", 0.0))
			_ab_ergebnis[_ab_lauf] = [turm, besatzung]
			print("     Lauf %s: Geschützturm %.0f, Besatzung aus dem Turm %.0f" % ["ohne Pfeil" if _ab_lauf == 0 else "mit Pfeil", turm, besatzung])
			_ab_lauf += 1
			if _ab_lauf < 2:
				schritt = "vergleich_start"
				return false
			# 06.12.: Die Besatzung schießt nicht mehr selbst – ihre Treffer SIND die des Turms (in „turm:geschuetz“ enthalten)
			var ohne: float = _ab_ergebnis[0][0]
			var mit: float = _ab_ergebnis[1][0]
			_pruefe(_ab_ergebnis[0][1] == 0.0 and _ab_ergebnis[1][1] > 0.0 and mit > ohne, "Besatzung erhöht den Schaden aus dem Turm: %.0f -> %.0f" % [ohne, mit])
			return _ende()
	return false


func _name(i: int) -> String:
	return "%s %s+%s" % [FAELLE[i][0], FAELLE[i][1], FAELLE[i][2]]


# ------------------------------------------------------------------ Aufbau

## Freie Felder für einen Geschützturm (T-Stück) mit einer Stellung darüber und zwei weiteren daneben, nah am Weg.
func _suche_platz() -> Vector2i:
	var k: Karte = bot.spiel.karte
	var weg: Array = k.pfad
	var kandidaten: Array = []
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 4):
			var c := Vector2i(x, y)
			var gut := true
			for d: Vector2i in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -2), Vector2i(-2, -1), Vector2i(2, -1)]:
				if not k.ist_bebaubar(c + d) or weg.has(c + d):
					gut = false
					break
			if not gut:
				continue
			var nah := INF
			var wo := 0
			for i in weg.size():
				var a := Vector2((weg[i] as Vector2i) - c).length()
				if a < nah:
					nah = a
					wo = i
			if nah <= 2.5:
				kandidaten.append([absi(wo - weg.size() / 2) + nah * 3.0, c])
	kandidaten.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return kandidaten[0][1] if not kandidaten.is_empty() else Karte.KEINE


func _baue_fall(f: Array, mit_pfeil: bool) -> bool:
	var s: Node = bot.spiel
	s.welle = START_RUNDE
	var c := _suche_platz()
	if c == Karte.KEINE:
		_pruefe(false, "kein Platz für den Aufbau gefunden")
		return false
	_turm = c
	_stellungen = []
	if not bool(f[4]):
		for d: Vector2i in [Vector2i(0, -2), Vector2i(-2, -1), Vector2i(2, -1)]:
			bot.baue(c + d, "wall")
			if bot.baue(c + d, "stellung")["ok"]:
				_stellungen.append(c + d)
	for d: Vector2i in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		bot.baue(c + d, "wall")
	var r := bot.baue(c, "turm")
	if not r["ok"] or str(r.get("form", "")) != "geschuetz":
		_pruefe(false, "Geschützturm entsteht nicht (%s, %s)" % [r.get("form", ""), r["grund"]])
		return false
	_fabriken = []
	var k: Karte = s.karte
	var frei: Array = []
	for y in Werte.ZEILEN:
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 1):
			var z := Vector2i(x, y)
			if k.ist_bebaubar(z) and not k.pfad.has(z) and Vector2(z - c).length() >= 2.0:
				frei.append(z)
	frei.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - c).length_squared() < Vector2(b - c).length_squared())
	for z: Vector2i in frei:
		if _fabriken.size() >= 2:
			break
		if not bot.baue(z, "fabrik")["ok"]:
			continue
		bot.fabrik_einheit(z, str(f[0]))
		var u1 := bot.aufwerten(z)
		var u2 := bot.aufwerten(z, str(f[1]))
		var u3 := bot.aufwerten(z, str(f[2]))
		if not (u1["ok"] and u2["ok"] and u3["ok"]):
			_pruefe(false, "Ausbau mit %s/%s scheitert: %s %s %s" % [f[1], f[2], u1["grund"], u2["grund"], u3["grund"]])
			return false
		if str(f[2]) == "besatzung" and _fabriken.is_empty() and mit_pfeil:
			_pruefe(s.schalte_turm_zuweisung(z, c), "%s: gelber Pfeil auf den Geschützturm" % f[1])
		_fabriken.append(z)
	if _fabriken.size() < 2:
		_pruefe(false, "keine zwei Fabriken gebaut")
		return false
	return true


func _werte_fall_aus(f: Array) -> void:
	var z: Dictionary = bot.spiel.stufenwerk.zaehler
	var schaden := 0.0
	for q: String in bot.spiel.gesamt_stats:
		if q.begins_with("fabrik:") and q != "fabrik:-1,-1":
			schaden += float(bot.spiel.gesamt_stats[q].get("schaden", 0.0))
	var fehlt: Array = []
	for k: String in f[3]:
		if float(z.get(k, 0.0)) <= 0.0:
			fehlt.append(k)
	var text: Array = []
	for k: String in z:
		text.append("%s %d" % [k, roundi(float(z[k]))])
	if str(f[2]) == "besatzung" and float(z.get("besatzung_schuss", 0.0)) > 0.0:
		fehlt.append("besatzung_schuss = 0 (die Truppe im Turm darf nicht selbst schießen)")
	_pruefe(fehlt.is_empty() and schaden > 0.0, "%s: %d Runden, Truppenschaden %d | %s%s" % [_name(fall), gespielt, roundi(schaden), ", ".join(PackedStringArray(text)), "" if fehlt.is_empty() else "  <-- fehlt: " + str(fehlt)])


## Balance-Labor: Der Bot nimmt je Partie eine Karte (aus dem Samen), „Besatzung“ nur mit freiem Turm, und zieht den Pfeil.
func _pruefe_labor_bot() -> void:
	var s: Node = bot.spiel
	var samen := 1
	while samen < 500:   # ein Samen, bei dem „Besatzung“ als erste gewürfelt ist
		var reihe: Array = Werte.stufe_3("technogunner").keys()
		reihe.sort_custom(func(a: String, b: String) -> bool: return hash([samen, "stufen", "3", "technogunner", a]) < hash([samen, "stufen", "3", "technogunner", b]))
		if reihe[0] == "besatzung":
			break
		samen += 1
	bot.samen = samen
	var c := _suche_platz()
	var fabriken: Array = []
	for y in range(1, Werte.ZEILEN - 1):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 2):
			var z := Vector2i(x, y)
			if fabriken.size() < 2 and Vector2(z - c).length() >= 4.0 and s.karte.ist_bebaubar(z) and not s.karte.pfad.has(z) and bot.baue(z, "fabrik")["ok"]:
				bot.fabrik_einheit(z, "technogunner")
				bot.aufwerten(z)
				fabriken.append(z)
	var wahlen_2: Array = bot.ausbau_wahlen().filter(func(a: Dictionary) -> bool: return a["a"] == "aufwerten" and Vector2i(a["x"], a["y"]) == fabriken[0])
	_pruefe(wahlen_2.size() == 1 and Werte.STUFE_2_WAHL["technogunner"].has(wahlen_2[0]["wahl"]), "Labor: je Fabrik genau eine gewürfelte Stufe-2-Karte")
	var karte_2 := str(wahlen_2[0]["wahl"])
	_pruefe(bot.aufwerten(fabriken[0])["ok"] and str(s.fabriken[fabriken[0]].get("wahl2", "")) == karte_2, "Labor: ohne Angabe wird die Karte der Partie gekauft")
	bot.aufwerten(fabriken[1])
	_pruefe(str(s.fabriken[fabriken[1]].get("wahl2", "")) == karte_2 and bot.stufen_wahl["technogunner"]["2"] == karte_2, "Labor: die zweite Fabrik nimmt dieselbe Karte")
	_pruefe(bot.stufen_karte(fabriken[0], "technogunner", "3") != "besatzung", "Labor: ohne Turm keine Besatzung")
	for d: Vector2i in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		bot.baue(c + d, "wall")
	bot.baue(c, "turm")
	_pruefe(s.stufenwerk.turm_besetzbar(c) and bot.stufen_karte(fabriken[0], "technogunner", "3") == "besatzung", "Labor: mit Geschützturm wird die gewürfelte Besatzung wählbar")
	_pruefe(bot.aufwerten(fabriken[0])["ok"] and str(s.fabriken[fabriken[0]]["faehigkeit"]) == "besatzung" and bot.stufen_wahl["technogunner"]["3"] == "besatzung", "Labor: Besatzung gekauft und vermerkt")
	bot.besatzung_zuweisen()
	_pruefe(s.stufenwerk.zugewiesene_tuerme(fabriken[0]) == [c], "Labor: der Bot zieht den Pfeil auf den freien Turm")
	_pruefe(bot.stufen_karte(fabriken[1], "technogunner", "3") != "besatzung", "Labor: ist der Turm vergeben, nimmt die nächste Fabrik eine andere Karte")
	_pruefe(not s.schalte_turm_zuweisung(fabriken[1], c), "Pfeil auf einen vergebenen Turm wird abgelehnt")
	# Zwischenstand (im Speicher, ohne Datei): Karte und Turm-Pfeil überleben Speichern und Hinstellen
	s._setze_stand(JSON.parse_string(JSON.stringify(Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt()))))
	var wieder: Dictionary = s.fabriken.get(fabriken[0], {})
	_pruefe(str(wieder.get("wahl2", "")) == karte_2 and wieder.get("tuerme", []) == [c], "Zwischenstand: Stufe-2-Karte und Turm-Pfeil bleiben erhalten")


# ------------------------------------------------------------------ Rechenregeln

func _pruefe_werte() -> void:
	_pruefe(Werte.pruefe_modell("B1") == "", "Modell-Datei B1 gültig %s" % Werte.pruefe_modell("B1"))
	var summe := 0
	Werte.lade_modell("B1")
	for r in range(1, 20):
		summe += Werte.wellen_bonus(r)
	_pruefe(summe == 5073 and Werte.wellen_bonus(20) == 400, "B1: Rundenbonus R1–19 = %d, R20 = %d" % [summe, Werte.wellen_bonus(20)])
	_pruefe(Werte.praemie(25) == 0 and Werte.BONUS_JE_CHECKPOINT == 0 and Werte.START_BUDGET == 150, "B1: keine Prämien, kein Checkpoint-Gold, 150 Startgeld")
	Werte.modell_zuruecksetzen()
	_pruefe(Werte.praemie(25) == 25 and Werte.BONUS_JE_CHECKPOINT == 20, "ohne Modell: Prämien und Checkpoint-Gold wie bisher")
	_pruefe(Werte.stufen_liste("tg,sc") == (["technogunner", "scharfschuetze"] as Array[String]) and Werte.stufen_liste("alle").size() == 3, "Option stufen= wird gelesen")
	for typ: String in Werte.STUFEN_TRUPPEN:
		_pruefe((Werte.STUFE_2_WAHL[typ] as Dictionary).size() == 4, "%s: vier Stufe-2-Karten" % typ)
		for w: String in Werte.STUFE_2_WAHL[typ]:
			_pruefe(Werte.STUFEN_PARTNER.has(w), "%s: Partner-Tabelle für %s" % [typ, w])


func _pruefe_schalter_aus() -> void:
	var tg: Dictionary = Werte.einheit_daten("technogunner", 2, "", "panzerknacker")
	var alt: Dictionary = Werte.EINHEITEN["technogunner"]
	_pruefe(not Werte.stufen_aktiv() and is_equal_approx(tg["leben"], alt["leben"] * 1.5) and not tg.has("wahl2"), "Schalter aus: Stufe 2 ist das alte Wertepaket")
	_pruefe(not Werte.stufe_3("technogunner").has("besatzung"), "Schalter aus: keine Besatzung")


func _gegner(typ: String, zelle: Vector2i) -> Gegner:
	var s: Node = bot.spiel
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, s.karte, typ, 20.0, zelle, 0)
	s.gegner.append(g)
	return g


func _truppe(typ: String, wahl2: String, zelle: Vector2i) -> Einheit:
	var s: Node = bot.spiel
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, s.karte, typ, zelle, 2, "", wahl2)
	e.position = s.karte.mitte(zelle)
	e.zustand = Einheit.Zustand.BODEN
	e._punkte.clear()
	s.einheiten.append(e)
	return e


func _pruefe_direkt() -> void:
	var s: Node = bot.spiel
	var sw: StufenV2 = s.stufenwerk
	_pruefe(Werte.stufen_aktiv() and Werte.v2("technogunner") and Werte.modell_name == Werte.STANDARD_MODELL and not Werte.experiment_aktiv(), "Sandbox mit Standard (30.11.): Stufen v2 an, B2 geladen, Partie zählt")
	_pruefe(Werte.stufe_3("plasmawerfer").has("besatzung") and Werte.stufe_3("plasmawerfer").size() == 4, "Stufe 3: vier Karten mit Besatzung")
	var basis: Dictionary = Werte.EINHEITEN["scharfschuetze"]
	var sc: Dictionary = Werte.einheit_daten("scharfschuetze", 2, "", "kaliber")
	_pruefe(is_equal_approx(sc["leben"], basis["leben"] * 1.15) and is_equal_approx(sc["schaden"], basis["schaden"] * 1.1 * 1.4) and sc.get("klarsicht", false), "Kaliber: Grundpaket, +40 % Schaden, Klarsicht")
	var pw: Dictionary = Werte.einheit_daten("plasmawerfer", 2, "", "ueberladung")
	var pwb: Dictionary = Werte.EINHEITEN["plasmawerfer"]
	_pruefe(is_equal_approx(pw["schaden"], pwb["schaden"] * 1.1 * 2.5) and is_equal_approx(pw["abklingzeit"], pwb["abklingzeit"] * 2.0), "Überladung: Schaden ×2,5, Pause ×2")
	var rs: Dictionary = Werte.einheit_daten("plasmawerfer", 2, "", "rueckstoss")
	_pruefe(is_equal_approx(rs["abklingzeit"], pwb["abklingzeit"] / 1.3) and is_equal_approx(rs["reichweite"], pwb["reichweite"] + 1.0), "Rückstoßdüse: +30 % Tempo, +1 Reichweite")
	_pruefe(is_equal_approx(Werte.stellung_bonus(Werte.einheit_daten("technogunner", 2, "", "lafette")), Werte.stellung_bonus(Werte.EINHEITEN["technogunner"]) + 1.0), "Lafette: +1 Reichweite nur in der Stellung")
	_pruefe(is_equal_approx(Werte.einheit_daten("scharfschuetze", 2, "", "spaeher")["reichweite"], basis["reichweite"] + 1.0), "Späher: +1 Reichweite")

	# freie Fläche für die Einzelproben
	var k: Karte = s.karte
	var ort := Karte.KEINE
	for y in range(1, Werte.ZEILEN - 1):
		for x in range(Werte.ZONE_SPALTEN + 4, Werte.SPALTEN - 5):
			var gut := true
			for dx in range(-2, 4):
				gut = gut and k.ist_frei(Vector2i(x + dx, y))
			if gut and ort == Karte.KEINE:
				ort = Vector2i(x, y)
	_pruefe(ort != Karte.KEINE, "freie Fläche für die Einzelproben")

	var pk := _truppe("technogunner", "panzerknacker", ort + Vector2i(-2, 0))
	var g := _gegner("belagerung", ort)
	if float(g.daten.get("panzerung", 0.0)) <= 0.0:
		_pruefe(false, "Belagerungsturm ohne Panzer?")
	var vorher := g.leben
	g.nimm_schaden(10.0)
	var ohne := vorher - g.leben
	for i in 4:
		sw.beginne(pk)
		g.nimm_schaden(10.0)
		sw.beende()
	_pruefe(is_equal_approx(float(g.v2z.get("panzer", 0.0)), 3.0), "Panzerknacker: Panzer sinkt höchstens um 3 (ist %s)" % g.v2z.get("panzer", 0.0))
	vorher = g.leben
	g.nimm_schaden(10.0)
	_pruefe(vorher - g.leben > ohne, "Panzerknacker: auch andere Quellen richten mehr an (%.1f -> %.1f)" % [ohne, vorher - g.leben])
	StufenV2.gegner_tick(g, 4.1)
	_pruefe(not g.v2z.has("panzer"), "Panzerknacker: nach 4 s ist der Panzer wieder da")

	var sf := _truppe("technogunner", "sperrfeuer", ort + Vector2i(-2, 0))
	var h := _gegner("hund", ort + Vector2i(1, 0))
	var faktoren: Array = []
	for i in 8:
		sw.beginne(sf)
		faktoren.append(sw.faktor(h))
		sw.nach_treffer(h)
		sw.beende()
	_pruefe(is_equal_approx(faktoren[0], 1.0) and is_equal_approx(faktoren[1], 1.1) and is_equal_approx(faktoren[7], 1.5), "Sperrfeuer: 100 %, 110 %, … höchstens 150 %")
	sw.beginne(sf)
	sw.nach_treffer(g)
	_pruefe(is_equal_approx(sw.faktor(h), 1.0), "Sperrfeuer: Zielwechsel setzt zurück")
	sw.beende()

	var klein := _gegner("hund", ort)
	_pruefe(sw.betaeube(klein) and is_equal_approx(klein.betaeubt, 0.6) and klein.tempo() == 0.0, "Späher: 0,6 s betäubt, steht")
	StufenV2.gegner_tick(klein, 1.0)
	_pruefe(klein.betaeubt == 0.0 and not sw.betaeube(klein), "Späher: Sperre – innerhalb 3 s nicht noch einmal")
	StufenV2.gegner_tick(klein, 2.1)
	_pruefe(sw.betaeube(klein), "Späher: nach 3 s wieder möglich")
	var gross := _gegner("belagerung", ort + Vector2i(1, 0))
	sw.betaeube(gross)
	_pruefe(is_equal_approx(gross.betaeubt, 0.3), "Späher: große Gegner halb so lang")

	var ka := _truppe("scharfschuetze", "kaliber", ort + Vector2i(-2, 0))
	var weg := _gegner("hund", ort)
	weg.position = k.mitte(ort)
	var alt := weg.position
	sw.stoss(weg, ka.position)
	_pruefe(is_equal_approx(weg.position.x - alt.x, 0.5 * Werte.ZELLE), "Kaliber: 0,5 Felder in Schussrichtung (%.0f px)" % (weg.position.x - alt.x))
	var turm_g := _gegner("belagerung", ort)
	turm_g.position = k.mitte(ort)
	alt = turm_g.position
	sw.stoss(turm_g, ka.position)
	_pruefe(is_equal_approx(turm_g.position.x - alt.x, 0.25 * Werte.ZELLE), "Kaliber: große Gegner halb so weit")
	k.setze(ort + Vector2i(1, 0), Karte.WALL)
	weg.position = k.mitte(ort)
	sw.stoss(weg, ka.position)
	_pruefe(k.zelle_bei(weg.position) == ort, "Kaliber: nie in einen Wall")
	k.entferne(ort + Vector2i(1, 0))

	var rd := _truppe("plasmawerfer", "rueckstoss", ort)
	alt = rd.position
	_pruefe(sw.rueckstoss_selbst(rd, k.mitte(ort + Vector2i(2, 0))) and is_equal_approx(alt.x - rd.position.x, 0.6 * Werte.ZELLE), "Rückstoßdüse: je Schuss 0,6 Felder vom Ziel weg")
	rd.position = k.mitte(Vector2i(Werte.ZONE_SPALTEN, ort.y))
	_pruefe(not sw.rueckstoss_selbst(rd, rd.position + Vector2(Werte.ZELLE, 0)) or k.zelle_bei(rd.position).x >= Werte.ZONE_SPALTEN, "Rückstoßdüse: nie in die Zone")

	# Kauf: wer in der Stellung sitzt, geht heraus, danach keine Stellung, kein Pfeil, kein Plasmagel, keine Besatzung
	var fz := ort + Vector2i(-2, 0)
	var post := ort + Vector2i(1, 0)
	bot.baue(fz, "fabrik")
	bot.fabrik_einheit(fz, "plasmawerfer")
	bot.aufwerten(fz)
	k.setze(post, Karte.WALL)
	k.ausbau[post] = Karte.STELLUNG
	var alter := _truppe("plasmawerfer", "", ort)
	alter.fabrik_zelle = fz
	alter.position = k.mitte(ort)
	s.fabriken[fz]["einheiten"] = [alter]
	_pruefe(k.posten.get(post) == alter, "Rückstoßdüse: vor dem Kauf nimmt er die Stellung")
	s.schalte_zuweisung(fz, post)
	k.posten[post] = alter
	alter.posten_zelle = post
	alter.zustand = Einheit.Zustand.AUF_POSTEN
	var gekauft: bool = bot.aufwerten(fz, "rueckstoss")["ok"]
	_pruefe(gekauft and not k.posten.has(post) and alter.zustand == Einheit.Zustand.BODEN and s.zugewiesen(fz).is_empty(), "Rückstoßdüse: beim Kauf geht er aus der Stellung, der Pfeil fällt weg")
	s.schalte_zuweisung(fz, post)
	_pruefe(k.finde_posten(ort, alter).is_empty() and s.zugewiesen(fz).is_empty(), "Rückstoßdüse: geht in keine Stellung, nimmt keinen Pfeil an")
	_pruefe(not bot.aufwerten(fz, "plasmagel")["ok"] and not bot.aufwerten(fz, "besatzung")["ok"] and bot.aufwerten(fz, "abpraller")["ok"], "Rückstoßdüse: Plasmagel und Besatzung gesperrt, Abpraller geht")
	s.fabriken[fz]["einheiten"] = []
	k.ausbau.erase(post)
	k.entferne(post)
	k.entferne(fz)
	s.fabriken.erase(fz)

	var io1 := _truppe("plasmawerfer", "ionisierung", ort + Vector2i(-2, 0))
	var io2 := _truppe("plasmawerfer", "ionisierung", ort + Vector2i(-2, 0))
	var ig := _gegner("hund", ort)
	_pruefe(is_equal_approx(sw.faktor(ig), 1.0), "Ionisierung: ohne Treffer nichts")
	sw.beginne(io1)
	sw.nach_treffer(ig)
	_pruefe(is_equal_approx(sw.faktor(ig), 1.0), "Ionisierung: der eigene Schaden zählt nicht mehr")
	sw.beende()
	_pruefe(is_equal_approx(sw.faktor(ig), 1.2), "Ionisierung: alle anderen +20 %")
	sw.beginne(io2)
	sw.nach_treffer(ig)
	sw.beende()
	_pruefe(is_equal_approx(sw.faktor(ig), 1.2), "Ionisierung: zwei stapeln nicht")
	StufenV2.gegner_tick(ig, 2.1)
	_pruefe(is_equal_approx(sw.faktor(ig), 1.0), "Ionisierung: nach 2 s vorbei")

	var pg := _gegner("hund", ort)
	pg.position = k.mitte(ort)
	sw.pfuetzen.append({"ort": pg.position, "rest": 2.0, "dps": 5.0, "bremse": true, "quelle": "turm:frost", "turm": Karte.KEINE, "tempo": 0.65})
	vorher = pg.leben
	sw.tick(1.0)
	_pruefe(is_equal_approx(vorher - pg.leben, 5.0) and pg.gefroren > 0.0, "Plasmapfütze: Schaden je Sekunde, Frost bremst")
	sw.tick(1.1)
	_pruefe(sw.pfuetzen.is_empty(), "Plasmapfütze: verschwindet nach 2 s")

	# 30.11.: eine gefallene (schon gelöschte) Besatzung darf den Turm-Platz nicht blockieren („previously freed instance“)
	var platz := ort + Vector2i(0, 1)
	var weg_e := Einheit.new()
	sw.belege_turm(platz, weg_e)
	weg_e.free()
	sw._inhaber(platz)
	_pruefe(not sw.tuerme.has(platz), "Besatzung gelöscht: der Turm-Platz wird wieder frei")
	for x: Variant in s.gegner.duplicate():
		s.gegner_entfernt(x)
	for x: Variant in s.einheiten.duplicate():
		if not x is Kommandant:
			s.einheit_gefallen(x)
