extends SceneTree
## 7.12. (Paul 7.12., Block I2): Truppenturm im Normalmodus (scripts/truppenturm.gd).
##   1) Läufe: schießt nur mit Besatzung, Läufe = Gunner im Turm (Stufe 1: 1, Stufe 2: 2, Kaserne: 5), Takt/Schaden eines Technogunners
##   2) Werkstatt-Pilot: ohne Ausbau keine Reparatur; mit Ausbau repariert er einen lahmen Turm über die Erdwälle;
##      kein Weg über ein Feld des Gegnerwegs, keiner ohne zusammenhängende Wälle
##   3) Stufe 4: Kaserne (5 Läufe, Sturmtrupp bis 6 Felder), Wandelturm (Koloss los, läuft, fällt, steht nächste Runde wieder)
##   4) Speichern/Laden des Ausbaus (Stand-Feld 10, Bauprotokoll), Brakk-Mode bleibt beim alten Werkschutz
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/truppenturmtest.gd -- [nur=<Teil>]

var fehler := 0
var nur := ""
var bot: BotApi
var schritt := "start"
var s: Node
var k: Karte
var tt: Truppenturm
var _gebaut: Array[Vector2i] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nur="):
			nur = a.get_slice("=", 1)
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_STUFEN", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _teil(name: String) -> bool:
	return nur == "" or name.contains(nur)


func _process(_delta: float) -> bool:
	match schritt:
		"start":
			var skript: GDScript = load("res://scripts/main.gd")
			skript.set("naechster_start", "sandbox")
			OS.set_environment("TD_KARTE_NAME", "paulland")
			Werte.setze_anfuehrer("brakk")
			Werte.herausforderung = ""
			Zufall.gewuenscht = 4242
			var szene: Node = load("res://main.tscn").instantiate()
			root.add_child(szene)
			bot = BotApi.new(szene)
			schritt = "warte"
		"warte":
			if bot.bereit():
				s = bot.spiel
				k = s.karte
				tt = s.truppenturm
				s.ohne_spuren = true
				_alles()
				print("TEST TRUPPENTURM %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


# ------------------------------------------------------------------ Aufbau

func _weg_set() -> Dictionary:
	var weg := {}
	for z: Vector2i in k.pfad:
		weg[z] = true
	return weg


## Linke obere Ecke eines freien Rechtecks (w × h) außerhalb der Zone, das den Gegnerweg nicht berührt.
func _frei(w: int, h: int) -> Vector2i:
	var weg := _weg_set()
	for y in range(1, Werte.ZEILEN - h):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - w - 1):
			var gut := true
			for dy in h:
				for dx in w:
					var c := Vector2i(x + dx, y + dy)
					gut = gut and k.ist_frei(c) and not weg.has(c) and not k.checkpoints.has(c) and not k.ist_basis(c)
			if gut:
				return Vector2i(x, y)
	return Karte.KEINE


func _wall(z: Vector2i) -> void:
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
	_gebaut.append(z)


func _turm(z: Vector2i, art: String, stufe: int, s3: String = "", s4: String = "") -> void:
	_wall(z)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = stufe
	if s3 != "":
		k.turm_faehigkeit[z] = s3
	else:
		k.turm_faehigkeit.erase(z)
	if s4 != "":
		k.turm_stufe4[z] = s4
	else:
		k.turm_stufe4.erase(z)
	k.turm_schaden.erase(z)
	k.turm_werkstatt.erase(z)


func _gegner(typ: String, zelle: Vector2i, leben: float = 1.0e6, versatz: Vector2 = Vector2.ZERO) -> Gegner:
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, k, typ, 1.0, zelle, 0)
	g.position = k.mitte(zelle) + versatz
	g.max_leben = leben
	g.leben = leben
	s.gegner.append(g)
	return g


func _raeumen() -> void:
	for x: Variant in s.gegner.duplicate():
		s.gegner_entfernt(x)
	tt.runde_ende()
	tt.zaehler = {}
	for z: Vector2i in _gebaut:
		if k.inhalt(z) != Karte.FREI:
			k.entferne(z)
	_gebaut.clear()
	tt.runde_ende()


func _laufen(sek: float) -> void:
	var dt := 0.05
	var t := 0.0
	while t < sek:
		tt.tick(dt)
		s._kampf_sek += dt
		t += dt


## Freies Feld (nicht auf dem Weg) mit Abstand `von_d`..`bis_d` zu einem Checkpoint und freien Nachbarn; [Feld, Checkpoint].
func _nahe_checkpoint(von_d: float, bis_d: float) -> Array:
	var weg := _weg_set()
	for cp: Vector2i in k.checkpoints:
		for y in Werte.ZEILEN:
			for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN):
				var c := Vector2i(x, y)
				var d := Vector2(c - cp).length()
				if d < von_d or d > bis_d or not k.ist_frei(c) or weg.has(c) or k.checkpoints.has(c) or k.ist_basis(c):
					continue
				var frei := 0
				for n: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if k.ist_frei(c + n) and not weg.has(c + n):
						frei += 1
				if frei >= 3:
					return [c, cp]
	return []


# ------------------------------------------------------------------ Prüfungen

func _alles() -> void:
	Werte.setze_anfuehrer("irrtuermer")
	s.budget = 999999
	_pruefe(tt.an(), "Normalmodus (Sandbox): neuer Truppenturm an")
	if _teil("laeufe"):
		_laeufe()
	if _teil("werkstatt"):
		_werkstatt()
	if _teil("werkstatt"):
		_werkstatt_stufen()
	if _teil("kaserne"):
		_kaserne()
	if _teil("wandel"):
		_wandel()
	if _teil("speichern"):
		_speichern()
	if _teil("brakk"):
		s.brakk_modus = true
		_pruefe(not tt.an(), "Brakk-Mode: alter Werkschutz (turmfeuer)")
		s.brakk_modus = false
	Werte.setze_anfuehrer("brakk")


func _laeufe() -> void:
	var p := _frei(6, 5)
	_pruefe(p != Karte.KEINE, "Platz für den Läufe-Test")
	if p == Karte.KEINE:
		return
	var t := p + Vector2i(1, 2)
	_turm(t, "truppen", 1)
	var d0: Dictionary = Werte.einheit_daten("technogunner", 0, "")
	var a := _gegner("hund", t + Vector2i(2, 0))
	var b := _gegner("hund", t + Vector2i(2, 1))
	tt.tick(0.05)
	var w: Dictionary = tt.tuerme[t]
	_pruefe(int(w["drin"]) == 1 and int(tt.zaehler.get("laeufe", 0)) == 1, "Stufe 1: 1 Gunner = 1 Lauf (%d)" % int(tt.zaehler.get("laeufe", 0)))
	var schaden := (a.max_leben - a.leben) + (b.max_leben - b.leben)
	_pruefe(is_equal_approx(schaden, float(d0["schaden"])), "ein Schuss mit dem Schaden eines Technogunners (%.1f)" % schaden)
	var takt := float(d0["abklingzeit"]) / float((d0["schuss_bilder"] as Array).size())
	_pruefe(is_equal_approx(float(w["schuss"]), takt), "nächste Salve nach %.2f s (Takt eines Technogunners)" % takt)
	# leer: schweigt
	w["drin"] = 0
	w["schuss"] = 0.0
	w["timer"] = 0.0
	var vorher := a.leben + b.leben
	_laufen(1.0)
	_pruefe(is_equal_approx(a.leben + b.leben, vorher), "ohne Gunner im Turm schweigt er")
	_laufen(Werte.PRODUKTION_SEK + 0.5)
	_pruefe(int(w["drin"]) == 1 and a.leben + b.leben < vorher, "der Gefallene kommt nach, dann schießt er wieder")
	# Stufe 2: 2 Läufe
	k.turm_stufe[t] = 2
	w["schuss"] = 0.0
	tt.zaehler = {}
	tt.tick(0.05)
	_pruefe(tt.gunner_max(t) == 2, "Stufe 2: 2 Gunner-Plätze")
	_laufen(Werte.PRODUKTION_SEK + 0.5)
	w["schuss"] = 0.0
	tt.zaehler = {}
	var la := a.leben
	var lb := b.leben
	tt.tick(0.05)
	var d2: Dictionary = Werte.einheit_daten("technogunner", 2, "")
	_pruefe(int(tt.zaehler.get("laeufe", 0)) == 2 and is_equal_approx(la - a.leben, float(d2["schaden"])) and is_equal_approx(lb - b.leben, float(d2["schaden"])), "Stufe 2: 2 Läufe, je ein Ziel, Schaden der Truppenstufe 2")
	_raeumen()


func _werkstatt() -> void:
	var p := _frei(7, 3)
	_pruefe(p != Karte.KEINE, "Platz für den Werkstatt-Test")
	if p == Karte.KEINE:
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "truppen", 1)
	_wall(t + Vector2i(1, 0))
	_wall(t + Vector2i(2, 0))
	var lahm := t + Vector2i(3, 0)
	_turm(lahm, "geschuetz", 1)
	k.schade_turm(lahm, 1.0e6)
	_pruefe(k.turm_lahm(lahm), "Nachbarturm lahmgelegt")
	_laufen(10.0)
	_pruefe(k.turm_lahm(lahm) and int(tt.zaehler.get("pilot_los", 0)) == 0, "ohne Ausbau: der Pilot sitzt nur im Turm, keine Reparatur")
	var budget: int = s.budget
	_pruefe(tt.kaufe_werkstatt(t) and k.turm_werkstatt.has(t), "Werkstatt-Pilot gekauft")
	_pruefe(budget - int(s.budget) == Werte.kosten_werkstatt() and Werte.kosten_werkstatt() == 55, "Preis 75 × 0,75 = 55 (%d)" % Werte.kosten_werkstatt())
	_pruefe(not tt.kaufe_werkstatt(t), "Werkstatt 2 erst ab Turm-Stufe 2")
	var pfad_vorher := k.pfad.duplicate()
	_laufen(1.2)
	var w: Dictionary = tt.tuerme[t]
	_pruefe(str(w["pilot"]) == "weg" and is_instance_valid(w["pilot_e"]), "der Pilot steigt aus")
	if is_instance_valid(w["pilot_e"]):
		var e: Einheit = w["pilot_e"]
		_pruefe(e.in_stellung() and s.einheiten.has(e), "auf der Mauer zählt er wie in einer Stellung (Gegner können ihn treffen)")
		var ok_wall := true
		for c: Variant in w["pilot_weg"]:
			ok_wall = ok_wall and k.inhalt(c) == Karte.WALL
		_pruefe(ok_wall and (w["pilot_weg"] as Array).size() == 4, "sein Weg führt nur über die Erdwälle (%s)" % [w["pilot_weg"]])
	_laufen(8.0)
	_pruefe(not k.turm_lahm(lahm) and int(tt.zaehler.get("reparatur", 0)) == 1, "der lahme Turm läuft nach 5 s Reparatur wieder")
	_laufen(4.0)
	_pruefe(str(w["pilot"]) == "drin" and not is_instance_valid(w["pilot_e"]), "danach geht der Pilot zurück in den Turm")
	# Heilen statt Reparieren
	k.turm_schaden[lahm] = 30.0
	_laufen(9.0)
	_pruefe(not k.turm_schaden.has(lahm) and int(tt.zaehler.get("heilung", 0)) > 0, "Drohnenschaden wird geheilt (10 je Sekunde)")
	# Gegnerweg: ein Wallfeld der Kette gilt als Weg der Gegner -> kein Weg
	var mitte := t + Vector2i(1, 0)
	k.pfad.append(mitte)
	_pruefe(tt._wall_weg(t, lahm).is_empty(), "kein Weg über ein Feld des Gegnerwegs")
	k.pfad = pfad_vorher
	_pruefe(not tt._wall_weg(t, lahm).is_empty(), "ohne das Wegfeld wieder erreichbar")
	# Lücke in der Mauer: nicht erreichbar, der Pilot bleibt drin
	k.entferne(t + Vector2i(2, 0))
	k.schade_turm(lahm, 1.0e6)
	tt.zaehler = {}
	_laufen(4.0)
	_pruefe(int(tt.zaehler.get("pilot_los", 0)) == 0 and str(w["pilot"]) == "drin", "ohne zusammenhängende Wälle bleibt er im Turm")
	_raeumen()


func _kaserne() -> void:
	var nah := _nahe_checkpoint(4.5, 6.0)
	_pruefe(not nah.is_empty(), "Platz 5–6 Felder vor einem Checkpoint")
	if nah.is_empty():
		return
	var t: Vector2i = nah[0]
	var cp: Vector2i = nah[1]
	_turm(t, "truppen", 3, "nachschub")
	_pruefe(s.werte_turm_auf(t, "kaserne") and str(k.turm_stufe4.get(t, "")) == "kaserne", "Stufe 4 Kaserne gekauft")
	tt.tick(0.05)
	_pruefe(tt.gunner_max(t) == 5 and int(tt.tuerme[t]["drin"]) == 5, "Kaserne: 5 Gunner")
	var g := _gegner("hund", t + Vector2i(1, 1))
	tt.tuerme[t]["schuss"] = 0.0
	tt.zaehler = {}
	tt.tick(0.05)
	_pruefe(int(tt.zaehler.get("laeufe", 0)) == 5, "Kaserne: 5 Läufe")
	s.gegner_entfernt(g)
	var a := _gegner("hund", cp, 1.0e6)
	tt.tick(0.05)
	var w: Dictionary = tt.tuerme[t]
	_pruefe((w["einheiten"] as Array).size() == 5 and int(w["drin"]) == 0, "Checkpoint %.1f Felder entfernt bedroht: alle 5 rücken gemeinsam aus" % Vector2(cp - t).length())
	s.gegner_entfernt(a)
	_laufen(21.0)
	_pruefe((w["einheiten"] as Array).is_empty() and int(w["drin"]) == 5, "nach der Abwehr wieder im Turm")
	_raeumen()


func _wandel() -> void:
	var nah := _nahe_checkpoint(5.0, 8.0)
	_pruefe(not nah.is_empty(), "Platz 5–8 Felder vor einem Checkpoint")
	if nah.is_empty():
		return
	var t: Vector2i = nah[0]
	var cp: Vector2i = nah[1]
	_turm(t, "truppen", 3, "panzer")
	_pruefe(s.werte_turm_auf(t, "wandel"), "Stufe 4 Wandelturm gekauft")
	tt.tick(0.05)
	var a := _gegner("hund", cp, 1.0e6)
	tt.tick(0.05)
	var w: Dictionary = tt.tuerme[t]
	_pruefe(str(w["k"]) == "geht" and is_instance_valid(w["koloss"]), "Checkpoint bedroht: der Turm löst sich als Koloss")
	if not is_instance_valid(w["koloss"]):
		_raeumen()
		return
	var kol: Einheit = w["koloss"]
	_pruefe(is_equal_approx(kol.max_leben, k.turm_leben(t) * 1.6), "Koloss-Leben = Turmleben × 1,6 (Schwere Rüstung): %.0f" % kol.max_leben)
	_pruefe(k.ausbau.get(t, -1) == Karte.TURM and k.inhalt(t) == Karte.WALL, "der Wall bleibt stehen")
	_pruefe(str(w["anim"]) == "raus", "8.12.: Verwandlung läuft (der Turm verschwindet nicht schlagartig)")
	_laufen(0.3)
	_pruefe(not s.turmbilder.has(t) or (s.turmbilder[t] as Node2D).scale.y < 0.9, "… das Turmbild zieht sich zusammen")
	_laufen(0.4)
	_pruefe(not s.turmbilder.has(t) or not (s.turmbilder[t] as Node2D).visible, "das Turmbild ist weg, solange er unterwegs ist")
	var d0 := kol.position.distance_to(k.mitte(cp))
	_laufen(3.0)
	var d1 := kol.position.distance_to(k.mitte(cp))
	_pruefe(d1 < d0 - 10.0, "er stapft zum Checkpoint (%.0f -> %.0f px)" % [d0, d1])
	_pruefe(a.leben < a.max_leben or int(tt.zaehler.get("laeufe", 0)) > 0 or d1 > 3.0 * Werte.ZELLE, "er kämpft mit seinen Läufen, sobald der Gegner in Reichweite ist")
	_pruefe(not s.lazarett_rettet(kol), "kein Lazarett für den Koloss")
	kol.nimm_schaden(1.0e7)
	tt.tick(0.05)
	_pruefe(str(w["k"]) == "gefallen", "Koloss gefallen: bis Rundenende weg")
	_laufen(1.0)
	_pruefe(str(w["k"]) == "gefallen" and int(tt.zaehler.get("koloss_los", 0)) == 1, "er geht nicht noch einmal los")
	s.gegner_entfernt(a)
	tt.runde_ende()
	_pruefe(not tt.unterwegs(t) and (not s.turmbilder.has(t) or (s.turmbilder[t] as Node2D).visible), "nächste Runde steht er wieder auf dem Wall")
	# Rückweg nach der Abwehr
	tt.zaehler = {}
	var b := _gegner("hund", cp, 1.0e6)
	tt.tick(0.05)
	tt.tick(0.05)
	s.gegner_entfernt(b)
	_laufen(40.0)
	_pruefe(int(tt.zaehler.get("koloss_heim", 0)) == 1 and not tt.unterwegs(t), "nach der Abwehr kehrt er auf seinen Wall zurück")
	_raeumen()


## 8.12. (Paul): Werkstatt-Pfad mit drei Stufen, jede ab gleicher Turmstufe; Stufe 3 überholt reparierte Türme.
func _werkstatt_stufen() -> void:
	var p := _frei(6, 3)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Werkstatt-Stufen-Test")
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "truppen", 1)
	_pruefe(tt.kaufe_werkstatt(t) and tt.werkstatt_stufe(t) == 1, "Werkstatt 1")
	_pruefe(not tt.kaufe_werkstatt(t), "Werkstatt 2 gesperrt bei Turm-Stufe 1")
	k.turm_stufe[t] = 3
	_pruefe(tt.kaufe_werkstatt(t) and tt.werkstatt_stufe(t) == 2 and is_equal_approx(tt._ww(t, "weite"), 6.0), "Werkstatt 2: Schnellwerkzeug (6 Felder)")
	_pruefe(tt.kaufe_werkstatt(t) and tt.werkstatt_stufe(t) == 3, "Werkstatt 3: Überholung")
	_pruefe(not tt.kaufe_werkstatt(t), "höchstens Stufe 3")
	var ziel := t + Vector2i(2, 0)
	tt._ueberhole(t, ziel)
	_pruefe(s.turm_ueberladen.has(ziel) and absf(s.turm_takt(ziel) - 1.3 * (s.stufenwerk.takt(ziel) if Werte.stufen_aktiv() else 1.0)) < 0.01, "Überholung: Turm feuert 30 % schneller")
	s.turm_ueberladen.erase(ziel)
	_raeumen()


func _speichern() -> void:
	var p := _frei(4, 3)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Speicher-Test")
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "truppen", 1)
	tt.kaufe_werkstatt(t)
	var stand := Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt())
	var feld := []
	for w: Array in stand["waelle"]:
		if Vector2i(int(w[0]), int(w[1])) == t:
			feld = w
	_pruefe(feld.size() > 9 and str(feld[9]) in ["true", "1"], "Stand: Feld 10 trägt den Werkstatt-Piloten (%s)" % [feld])
	var json: Variant = JSON.parse_string(JSON.stringify(stand))
	s._setze_stand(json)
	_pruefe(k.turm_werkstatt.has(t) and str(k.turm_art.get(t, "")) == "truppen", "Laden: Werkstatt-Pilot wieder da")
	for w: Array in (json as Dictionary)["waelle"]:
		if w.size() > 9:
			w.resize(9)
	s._setze_stand(json)
	_pruefe(not k.turm_werkstatt.has(t), "alter Stand ohne Feld 10: ohne Ausbau")
	var zellen := {t: {"typ": "wall", "ausbau": "turm", "art": "truppen"}}
	Phantom._wende_an(zellen, {}, {"a": "werkstatt", "x": t.x, "y": t.y})
	var st := Phantom._stand(zellen, {})
	_pruefe((st["waelle"][0] as Array).size() > 9, "Bauprotokoll -> Phantom: Ausbau kommt mit")
	var gefunden := false
	for r: Variant in s._protokoll.get("runden", []):
		if r is Dictionary:
			for a: Variant in r.get("aktionen", []):
				if a is Dictionary and str(a.get("a", "")) == "werkstatt":
					gefunden = true
	for a: Variant in s._protokoll.get("aktionen", []):
		if a is Dictionary and str(a.get("a", "")) == "werkstatt":
			gefunden = true
	_pruefe(gefunden, "Bauprotokoll: Eintrag „werkstatt“")
	_raeumen()
