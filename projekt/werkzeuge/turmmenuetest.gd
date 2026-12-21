extends SceneTree
## Turm-, Batterie- und MG-Menü im Stil der Truppenfabrik (Prompt AD, Teil 1 und 2).
##   Geschützturm Stufe 1, 2, 3 · Batterie Stufe 0, Hauptpfad 1, mit Nebenpfad · MG-Stellung Stufe 0 und 1 · Truppenturm
## Prüft je Stand:
##   - es gibt nur Kacheln der fälligen Wahl (keine späteren, keine schon gewählten)
##   - je gewählte Stufe bzw. je gewählter Pfad genau eine Plakette
##   - die Knöpfe rufen spiel.werte_auf mit Zelle und richtiger Kennung; ein Druck kauft genau diese Wahl
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/turmmenuetest.gd
## Am Ende „TEST TURMMENUE OK“ oder die Fehler.

var bot: BotApi
var s: Node
var k: Karte
var m: Fabrikmenue
var fehler := 0


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_GRAFIK", "neu")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Labor.sperren()
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
	Werte.setze_anfuehrer("brakk")
	Zufall.gewuenscht = 4242
	var szene: Node = load("res://main.tscn").instantiate()
	root.add_child(szene)
	bot = BotApi.new(szene)


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _process(_dt: float) -> bool:
	if not bot.bereit():
		return false
	s = bot.spiel
	k = s.karte
	m = s._fabrikmenue
	s.ohne_spuren = true
	s.phase = s.Phase.BAU
	Werte.setze_anfuehrer("irrtuermer")   # Türme brauchen keine Stützen
	_geschuetz()
	_batterie()
	_truppenturm()
	Werte.setze_anfuehrer("sonde7")
	_mg()
	print("TEST TURMMENUE %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
	return true


## Plaketten im offenen Menü (Tooltip-Schlüssel "plakette…").
func _plaketten() -> Array:
	return m._tipps.keys().filter(func(x: String) -> bool: return x.begins_with("plakette"))


## Kennung, mit der ein Knopf werte_auf ruft ("?" = ruft es nicht). Kacheln und Karten laufen über _kachel_druck.
func _kennung(feld: Button, z: Vector2i) -> String:
	for c: Dictionary in feld.pressed.get_connections():
		var cb: Callable = c["callable"]
		var args := cb.get_bound_arguments()
		if cb.get_method() == "_kachel_druck" and args.size() == 3:
			var kauf: Callable = args[1]
			var ka := kauf.get_bound_arguments()
			if kauf.get_method() == "werte_auf" and ka.size() == 2 and ka[0] == z:
				return str(ka[1])
	return "?"


func _drueck(schluessel: String) -> void:
	m._vom_finger = false
	(m._tipps[schluessel]["feld"] as Button).pressed.emit()
	m._baue()


## Die Kacheln (fällige Wahl) als Kennungen, wie sie werte_auf bekommt.
func _kacheln(z: Vector2i) -> Array:
	return m._truppen_knoepfe.map(func(b: Button) -> String: return _kennung(b, z))


func _turm(z: Vector2i, art: String) -> void:
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = 1
	k.turm_faehigkeit[z] = ""
	k.turm_wahl2.erase(z)
	k.turm_stufe4.erase(z)


func _platz() -> Vector2i:
	for y in range(4, Werte.ZEILEN - 4):
		for x in range(Werte.ZONE_SPALTEN + 5, Werte.SPALTEN - 5):
			var ok := true
			for dx in range(-2, 3):
				ok = ok and k.ist_frei(Vector2i(x + dx, y))
			if ok:
				return Vector2i(x, y)
	return Karte.KEINE


func _geschuetz() -> void:
	var z := _platz()
	_turm(z, "geschuetz")
	s.budget = 100000
	m.oeffne(z)
	m._baue()
	var s2: Array = Werte.TURM_STUFE_2_WAHL["geschuetz"].keys()
	var s3: Array = Werte.turm_stufe_3("geschuetz").keys()
	var s4: Array = Werte.TURM_STUFE_4_WAHL["geschuetz"].keys()
	_pruefe(_kacheln(z) == s2, "Geschütz Stufe 1: nur die Stufe-2-Kacheln, Kennungen %s" % [_kacheln(z)])
	_pruefe(not m._tipps.has(s3[0]) and not m._tipps.has(s4[0]), "Geschütz Stufe 1: keine späteren Stufen")
	_pruefe(_plaketten().is_empty(), "Geschütz Stufe 1: keine Plakette")
	_pruefe(m.BREITE == m.BREITE_DREI, "Geschütz: breites Menü für drei Kacheln")
	_drueck("hart")
	_pruefe(int(k.turm_stufe[z]) == 2 and str(k.turm_wahl2.get(z, "")) == "hart", "Kachel Hartkern kauft Stufe 2 mit Hartkern")
	_pruefe(_kacheln(z) == s3, "Geschütz Stufe 2: nur die Stufe-3-Kacheln, Kennungen %s" % [_kacheln(z)])
	_pruefe(not m._tipps.has("kurz") and not m._tipps.has(s4[0]), "Geschütz Stufe 2: keine Kacheln aus Stufe 2 oder 4")
	_pruefe(_plaketten() == ["plakette2"], "Geschütz Stufe 2: eine Plakette (%s)" % [_plaketten()])
	_drueck("schwer")
	_pruefe(int(k.turm_stufe[z]) == 3 and str(k.turm_faehigkeit.get(z, "")) == "schwer", "Kachel Schwere Munition kauft Stufe 3")
	_pruefe(_plaketten() == ["plakette2", "plakette3"], "Geschütz Stufe 3: zwei Plaketten (%s)" % [_plaketten()])
	if s.stufe4_wahl_an("geschuetz"):
		_pruefe(_kacheln(z) == s4, "Geschütz Stufe 3: nur die Verwandlungen, Kennungen %s" % [_kacheln(z)])
	else:
		_pruefe(_kacheln(z).is_empty(), "Geschütz Stufe 3: ohne Stufe-4-Wahl keine Kacheln")
	_pruefe(not m._tipps.has("hart") and not m._tipps.has("doppelschuss"), "Geschütz Stufe 3: Gewähltes nicht mehr als Kachel")
	m.schliesse()
	s.reisse_ab(z)


func _batterie() -> void:
	var z := Vector2i(14, 8)
	_pruefe(bot.baue(z, "batterie", "rechts")["ok"], "Batterie gebaut")
	var pz: Vector2i = k.paar[z]
	s.budget = 100000
	m.oeffne(pz)
	m._baue()
	var pfade: Array = Werte.BATTERIE_PFADE.keys()
	_pruefe(_kacheln(pz) == pfade, "Batterie Stufe 0: drei Pfad-Kacheln, Kennungen %s" % [_kacheln(pz)])
	_pruefe(_plaketten().is_empty() and m._upgrade_knopf == null, "Batterie Stufe 0: keine Plakette, keine Karte")
	_drueck("feuerfolge")
	_pruefe(s.batterie_pfad(z) == "feuerfolge" and s.batterie_stufe(z) == 1, "Kachel Feuerfolge wählt den Hauptpfad")
	_pruefe(_plaketten() == ["plakette:feuerfolge"], "Hauptpfad 1: eine Plakette (%s)" % [_plaketten()])
	_pruefe(m._upgrade_knopf != null and _kennung(m._upgrade_knopf, pz) == "feuerfolge", "Hauptpfad 1: nächste Stufe als Karte, kauft feuerfolge")
	_pruefe(_kennung(m._tipps["kaliber"]["feld"], pz) == "neben:kaliber" and _kennung(m._tipps["bodenpersonal"]["feld"], pz) == "neben:bodenpersonal",
		"Hauptpfad 1: die zwei übrigen Pfade als Nebenpfad-Kacheln")
	_drueck("kaliber")
	_pruefe(s.batterie_neben(z) == "kaliber" and s.batterie_neben_stufe(z) == 1, "Kachel Kaliber wählt den Nebenpfad")
	_pruefe(_plaketten() == ["plakette:feuerfolge", "plakette:kaliber"], "Mit Nebenpfad: zwei Plaketten (%s)" % [_plaketten()])
	_pruefe(_kennung(m._tipps["kaliber"]["feld"], pz) == "neben:kaliber", "Nebenpfad: nächste Stufe als Karte, kauft neben:kaliber")
	_pruefe(not m._tipps.has("bodenpersonal"), "Dritter Pfad ohne eigenen Knopf")
	var tipp: Array = m._tipps["plakette:feuerfolge"]["inhalt"]
	_pruefe(tipp.any(func(z2: Array) -> bool: return tr("Bodenpersonal") in str(z2[0])), "Dritter Pfad steht im Tooltip")
	_drueck("feuerfolge")
	_pruefe(s.batterie_stufe(z) == 2, "Karte des Hauptpfads kauft Stufe 2")
	m.schliesse()
	s.reisse_ab(z)


func _truppenturm() -> void:
	var z := _platz()
	_turm(z, "truppen")
	s.budget = 100000
	m.oeffne(z)
	m._baue()
	_pruefe(_kacheln(z) == Werte.TRUPPENTURM_PFADE.keys(), "Truppenturm Grundform: drei Pfad-Kacheln (%s)" % [_kacheln(z)])
	m.schliesse()
	s.reisse_ab(z)


func _mg() -> void:
	if not Werte.mg_stellung():
		_pruefe(false, "MG-Stellung nicht an")
		return
	var z := _platz()
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.STELLUNG
	k.mg_stufe[z] = 0
	k.mg_wahl[z] = []
	s.budget = 100000
	m.oeffne(z)
	m._baue()
	var stoss: bool = s.mg_stellung.stoss_an()
	var w1: Array = Werte.mg_ausbau(0, stoss).keys()
	_pruefe(_kacheln(z) == w1, "MG Stufe 0: nur die Stufe-1-Kacheln (%s)" % [_kacheln(z)])
	_pruefe(_plaketten().is_empty(), "MG Stufe 0: keine Plakette")
	_drueck(str(w1[0]))
	_pruefe(int(k.mg_stufe.get(z, 0)) == 1, "MG-Kachel kauft Stufe 1")
	_pruefe(_kacheln(z) == Werte.mg_ausbau(1, stoss).keys(), "MG Stufe 1: nur die Stufe-2-Kacheln (%s)" % [_kacheln(z)])
	_pruefe(_plaketten() == ["plakette1"], "MG Stufe 1: eine Plakette (%s)" % [_plaketten()])
	m.schliesse()
