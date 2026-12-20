extends SceneTree
## Truppenturm im Normalmodus (scripts/truppenturm.gd) mit seinen drei Pfaden.
##   1) Läufe: schießt nur mit Besatzung, Läufe = Technogunner im Turm, Takt und Schaden eines Technogunners
##   2) Kauf: Hauptpfad bis 3, Nebenpfad bis 2, dritter zu, Grenze der dritten Stufe, Preise
##   3) Werkstatt: Reparatur über die Erdwälle, Strahl, Truppenheilung, Leitwerk
##   4) Koloss: Stampfwerk, Verwandlung, Kampf, Fall, Rückweg; Kaserne: Sturmtrupp bis 6 Felder
##   5) Speichern/Laden, alte Stände, Bauprotokoll; Brakk-Mode bleibt beim alten Werkschutz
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
	k.pp_neben.erase(z)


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
	if _teil("leitwerk"):
		_leitwerk()
	if _teil("kauf"):
		_kauf()
	if _teil("stampfen"):
		_stampfen()
	if _teil("kaserne"):
		_kaserne()
	if _teil("wandel"):
		_wandel()
	if _teil("kreuz"):
		_kreuz()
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
	# Sturmtrupp 1: 2 Läufe
	k.turm_stufe[t] = 2
	k.turm_faehigkeit[t] = "sturm"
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


func _kauf() -> void:
	var p := _frei(6, 3)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Kauf-Test")
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "truppen", 1)
	_pruefe(not tt.werte_auf(t, "neben:koloss"), "Nebenpfad erst nach dem Hauptpfad")
	var budget: int = s.budget
	_pruefe(s.werte_auf(t, "koloss") and tt.haupt(t) == "koloss" and tt.stufe_im(t, "koloss") == 1, "Hauptpfad Koloss 1 gekauft")
	_pruefe(budget - int(s.budget) == Werte.kosten_turm_stufen()[0], "Preis der ersten Stufe")
	budget = s.budget
	_pruefe(s.werte_auf(t, "neben:sturm") and s.werte_auf(t, "neben:sturm") and tt.stufe_im(t, "sturm") == 2, "Nebenpfad Sturmtrupp bis 2")
	_pruefe(budget - int(s.budget) == Werte.kosten_truppenturm_neben()[0] + Werte.kosten_truppenturm_neben()[1], "Preise des Nebenpfads")
	_pruefe(not s.werte_auf(t, "neben:sturm") and not s.werte_auf(t, "neben:werkstatt"), "Nebenpfad endet bei 2, der dritte bleibt zu")
	_pruefe(tt.gunner_max(t) == 3, "Wirkungen zählen zusammen: 1 + 2 Läufe (%d)" % tt.gunner_max(t))
	_pruefe(is_equal_approx(float(k.turm_wert(t, "leben_mal", 1.0)), 1.6) and is_equal_approx(float(k.turm_wert(t, "nachschub", 1.0)), 2.0), "Rüstung und Nachschub gelten beide")
	_pruefe(s.werte_auf(t) and s.werte_auf(t) and str(k.turm_stufe4.get(t, "")) == "wandel" and tt.gunner_max(t) == 5, "Koloss 3 mit 5 Läufen")
	_pruefe(not s.werte_auf(t), "nach Stufe 3 ist Schluss")
	var zurueck: int = s.erstattung(t)
	var alle := 0
	for n: int in Werte.kosten_turm_stufen() + Werte.kosten_truppenturm_neben():
		alle += n
	_pruefe(zurueck >= alle, "frisch gekauft kommt alles zurück (%d von %d)" % [zurueck, alle])
	var a := p + Vector2i(3, 0)
	var b := p + Vector2i(5, 0)
	_turm(a, "truppen", 4, "sturm", "kaserne")
	_turm(b, "truppen", 3, "werkstatt")
	_pruefe(s.turm_stufe4.grenze_hindernis(b) == "" and s.werte_auf(b) and tt.stufe_im(b, "werkstatt") == 3, "dritte Stufe beliebig oft: auch der dritte Truppenturm")
	_raeumen()


func _werkstatt() -> void:
	var p := _frei(8, 3)
	_pruefe(p != Karte.KEINE, "Platz für den Werkstatt-Test")
	if p == Karte.KEINE:
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "truppen", 1)
	for i in 3:
		_wall(t + Vector2i(1 + i, 0))
	var lahm := t + Vector2i(4, 0)
	_turm(lahm, "geschuetz", 1)
	k.schade_turm(lahm, 1.0e6)
	_laufen(10.0)
	_pruefe(k.turm_lahm(lahm) and int(tt.zaehler.get("pilot_los", 0)) == 0, "ohne Werkstatt keine Reparatur")
	_pruefe(tt.kaufe_werkstatt(t) and tt.haupt(t) == "werkstatt", "alter Kauf „werkstatt“ ohne Hauptpfad: Werkstatt wird Hauptpfad")
	var pfad_vorher := k.pfad.duplicate()
	_laufen(1.2)
	var w: Dictionary = tt.tuerme[t]
	var p1: Dictionary = w["piloten"][0]
	_pruefe(str(p1["stand"]) == "weg" and is_instance_valid(p1["e"]), "der Pilot steigt aus")
	if is_instance_valid(p1["e"]):
		var e: Einheit = p1["e"]
		_pruefe(e.in_stellung() and s.einheiten.has(e), "auf der Mauer zählt er wie in einer Stellung (Gegner können ihn treffen)")
		var ok_wall := true
		for c: Variant in p1["weg"]:
			ok_wall = ok_wall and k.inhalt(c) == Karte.WALL
		_pruefe(ok_wall and (p1["weg"] as Array).size() == 4, "er geht nur über Erdwälle und bleibt vor dem Turm stehen, sobald der Strahl reicht (%s)" % [p1["weg"]])
	_laufen(8.0)
	_pruefe(not k.turm_lahm(lahm) and int(tt.zaehler.get("reparatur", 0)) == 1, "der lahme Turm läuft nach 5 s Reparatur wieder")
	_laufen(4.0)
	_pruefe(str(p1["stand"]) == "drin" and not is_instance_valid(p1["e"]), "danach geht der Pilot zurück in den Turm")
	k.turm_schaden[lahm] = 30.0
	_laufen(9.0)
	_pruefe(not k.turm_schaden.has(lahm) and int(tt.zaehler.get("heilung", 0)) > 0, "Drohnenschaden wird geheilt (10 je Sekunde)")
	# Reparaturstrahl: ein Feld vom Turm weg reicht schon, der Weg ist kürzer
	_pruefe(s.werte_auf(t) and tt._wall_weg(t, lahm, 3.0).size() == 2, "Reparaturstrahl: aus 3 Feldern Abstand (%d Felder Weg)" % tt._wall_weg(t, lahm, 3.0).size())
	k.turm_schaden[lahm] = 200.0
	_laufen(1.2)
	var truppe := Einheit.new()
	s.figuren.add_child(truppe)
	truppe.start(s, k, "technogunner", t, 0, "")
	truppe.position = k.mitte(t + Vector2i(2, 1))
	truppe.leben = truppe.max_leben * 0.5
	s.einheiten.append(truppe)
	var vorher := truppe.leben
	_laufen(2.0)
	_pruefe(truppe.leben > vorher + 5.0, "der Strahl heilt draußen auch Truppen (%.0f → %.0f)" % [vorher, truppe.leben])
	s.einheiten.erase(truppe)
	truppe.queue_free()
	_laufen(14.0)
	# Gegnerweg: ein Wallfeld der Kette gilt als Weg der Gegner -> kein Weg
	k.pfad.append(t + Vector2i(1, 0))
	_pruefe(tt._wall_weg(t, lahm).is_empty() and tt._wall_weg(t, lahm, 3.0).is_empty(), "kein Weg über ein Feld des Gegnerwegs")
	k.pfad = pfad_vorher
	_pruefe(not tt._wall_weg(t, lahm).is_empty(), "ohne das Wegfeld wieder erreichbar")
	# Lücke gleich neben dem Truppenturm: der Pilot bleibt drin
	k.entferne(t + Vector2i(1, 0))
	k.schade_turm(lahm, 1.0e6)
	tt.zaehler = {}
	_laufen(4.0)
	_pruefe(int(tt.zaehler.get("pilot_los", 0)) == 0 and str(p1["stand"]) == "drin", "ohne zusammenhängende Wälle bleibt er im Turm")
	_raeumen()


## Leitwerk: zwei Piloten; ist alles heil und läuft ein Angriff, treiben sie je einen Turm an.
func _leitwerk() -> void:
	var p := _frei(9, 3)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Leitwerk-Test")
		return
	var t := p + Vector2i(4, 1)
	_turm(t, "truppen", 3, "werkstatt")
	for i in [-3, -2, -1, 1, 2, 3]:
		_wall(t + Vector2i(i, 0))
	var l := t + Vector2i(-3, 0)
	var rr := t + Vector2i(3, 0)
	_turm(l, "geschuetz", 1)
	_turm(rr, "geschuetz", 1)
	_pruefe(s.werte_auf(t) and str(k.turm_stufe4.get(t, "")) == "leitwerk", "Leitwerk gekauft")
	k.turm_schaden[l] = 20.0
	_laufen(3.0)
	_pruefe((tt.tuerme[t]["piloten"] as Array).size() == 2, "zwei Piloten")
	_pruefe(not k.turm_schaden.has(l) and s.turm_ueberladen.has(l) and int(tt.zaehler.get("leit", 0)) == 0, "geheilt und überholt; ohne Gegner kein Antrieb")
	s.turm_ueberladen.clear()
	var g := _gegner("hund", t + Vector2i(0, 1))
	_laufen(5.0)
	_pruefe(is_equal_approx(tt.takt(l), 1.25) and is_equal_approx(tt.takt(rr), 1.25), "im Gefecht treibt jeder einen anderen Turm an (%.2f / %.2f)" % [tt.takt(l), tt.takt(rr)])
	k.schade_turm(rr, 1.0e6)
	_laufen(1.2)
	_pruefe(is_equal_approx(tt.takt(rr), 1.0), "ein lahmer Turm geht vor")
	s.gegner_entfernt(g)
	_laufen(12.0)
	_pruefe((tt.tuerme[t]["piloten"] as Array).all(func(x: Dictionary) -> bool: return str(x["stand"]) == "drin"), "nach dem Gefecht sind beide wieder im Turm")
	s.turm_ueberladen.clear()
	_raeumen()


## Stampfwerk: Schaden und Bremse im Umkreis, nicht darüber hinaus.
func _stampfen() -> void:
	var p := _frei(7, 3)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Stampf-Test")
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "truppen", 3, "koloss")
	tt.tick(0.01)
	tt.tuerme[t]["drin"] = 0   # nur das Stampfen messen
	var nah := _gegner("hund", t + Vector2i(1, 0))
	var fern := _gegner("hund", t + Vector2i(4, 0))
	_laufen(0.6)
	_pruefe(is_equal_approx(nah.max_leben - nah.leben, 40.0) and nah.gefroren > 0.0, "Stampfen: 40 Schaden und Bremse im Umkreis (%.0f)" % (nah.max_leben - nah.leben))
	_pruefe(is_equal_approx(fern.leben, fern.max_leben), "weiter weg passiert nichts")
	_laufen(4.0)
	_pruefe(int(tt.zaehler.get("stampf", 0)) == 1, "erst nach 5 s wieder")
	_raeumen()


func _kaserne() -> void:
	var nah := _nahe_checkpoint(4.5, 6.0)
	_pruefe(not nah.is_empty(), "Platz 5–6 Felder vor einem Checkpoint")
	if nah.is_empty():
		return
	var t: Vector2i = nah[0]
	var cp: Vector2i = nah[1]
	_turm(t, "truppen", 3, "sturm")
	_pruefe(s.werte_turm_auf(t) and str(k.turm_stufe4.get(t, "")) == "kaserne", "Sturmtrupp 3 (Kaserne) gekauft")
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
	_turm(t, "truppen", 3, "koloss")
	_pruefe(s.werte_turm_auf(t), "Koloss 3 gekauft")
	tt.tick(0.05)
	var a := _gegner("hund", cp, 1.0e6)
	tt.tick(0.05)
	var w: Dictionary = tt.tuerme[t]
	_pruefe(str(w["k"]) == "geht" and is_instance_valid(w["koloss"]), "Checkpoint bedroht: der Turm löst sich als Koloss")
	if not is_instance_valid(w["koloss"]):
		_raeumen()
		return
	var kol: Einheit = w["koloss"]
	_pruefe(is_equal_approx(kol.max_leben, k.turm_leben(t)), "Koloss-Leben = Turmleben mit Rüstung: %.0f" % kol.max_leben)
	_pruefe(k.ausbau.get(t, -1) == Karte.TURM and k.inhalt(t) == Karte.WALL, "der Wall bleibt stehen")
	_pruefe(str(w["anim"]) == "raus", "Verwandlung läuft")
	_laufen(0.5)
	_pruefe(kol.position.distance_to(k.mitte(t)) < Werte.ZELLE * 0.5, "erst steht er auf dem Wall auf")
	_laufen(1.0)
	_pruefe(str(w["anim"]) == "" and int(tt.zaehler.get("stampf", 0)) == 1, "dann springt er herunter und landet mit einem Stampfen")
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


func _speichern() -> void:
	var p := _frei(4, 3)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Speicher-Test")
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "truppen", 1)
	s.werte_auf(t, "koloss")
	s.werte_auf(t, "neben:werkstatt")
	var stand := Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt())
	var json: Variant = JSON.parse_string(JSON.stringify(stand))
	s._setze_stand(json)
	_pruefe(k.tt_stufen(t) == {"koloss": 1, "werkstatt": 1}, "Speichern und Laden: beide Pfade wieder da (%s)" % [k.tt_stufen(t)])
	# Stände von vor den drei Pfaden: [Stufe, Fähigkeit, Stufe 4, Werkstatt] -> Pfade
	for fall: Array in [[1, "", "", 1, {"werkstatt": 1}], [2, "", "", 0, {"sturm": 1}], [3, "panzer", "", 2, {"koloss": 2, "werkstatt": 2}],
			[4, "nachschub", "wandel", 3, {"koloss": 3, "werkstatt": 2}], [4, "panzer", "kaserne", 0, {"sturm": 3}], [1, "", "", 0, {}]]:
		_turm(t, "truppen", fall[0], fall[1], fall[2])
		if fall[3] > 0:
			k.turm_werkstatt[t] = fall[3]
		tt.deute_um()
		_pruefe(k.tt_stufen(t) == fall[4], "alter Stand %s -> %s" % [fall.slice(0, 4), k.tt_stufen(t)])
	# Bauprotokoll -> Phantom
	var zellen := {t: {"typ": "wall", "ausbau": "turm", "art": "truppen"}}
	for r: Variant in [s._protokoll.get("aktionen", [])] + (s._protokoll.get("runden", []) as Array).map(func(x: Variant) -> Variant: return x.get("aktionen", []) if x is Dictionary else []):
		for a: Variant in r:
			if a is Dictionary and str(a.get("a", "")) == "upgrade" and int(a["x"]) == t.x and int(a["y"]) == t.y:
				Phantom._wende_an(zellen, {}, a)
	_pruefe(str(zellen[t].get("faehigkeit", "")) == "koloss" and str(zellen[t].get("pp_neben", "")) == "werkstatt:1", "Bauprotokoll -> Phantom: beide Pfade kommen mit (%s)" % [zellen[t]])
	_raeumen()


# ------------------------------------------------------------------ Haupt- und Nebenpfad übers Kreuz (Werte.PFAD_KREUZ)

func _turm_neben(z: Vector2i, stufe: int, pfad: String, np: String, nst: int) -> void:
	_turm(z, "truppen", stufe, pfad)
	k.pp_neben[z] = {"pfad": np, "stufe": nst}


func _kreuz() -> void:
	var p := _frei(9, 3)
	_pruefe(p != Karte.KEINE, "Platz für den Kreuz-Test")
	if p == Karte.KEINE:
		return
	# Koloss + Sturmtrupp: Stampfen je Technogunner stärker
	var t := p + Vector2i(1, 1)
	_turm_neben(t, 3, "koloss", "sturm", 2)
	tt.tick(0.01)
	var drin := int(tt.tuerme[t]["drin"])
	var g := _gegner("hund", t + Vector2i(1, 0))
	tt._stampf_schlag(t, k.mitte(t), 1.8 * Werte.ZELLE)
	_pruefe(drin == 4 and is_equal_approx(g.max_leben - g.leben, 40.0 * 1.6), "Koloss + Sturmtrupp: Stampfen 40 × 1,6 mit 4 Technogunnern (%.1f)" % (g.max_leben - g.leben))
	s.brakk_modus = true
	_pruefe(s.turm_pfade.kreuz("truppen", t, "koloss+sturm").is_empty(), "Brakk-Mode: keine Kreuz-Wirkung")
	s.brakk_modus = false
	_raeumen()
	# Koloss + Werkstatt: Stampfen weckt lahme Türme bis 1,8 Felder
	_turm_neben(t, 3, "koloss", "werkstatt", 1)
	_turm(t + Vector2i(1, 0), "geschuetz", 1)
	_turm(t + Vector2i(3, 0), "geschuetz", 1)
	k.schade_turm(t + Vector2i(1, 0), 1.0e6)
	k.schade_turm(t + Vector2i(3, 0), 1.0e6)
	tt._stampf_schlag(t, k.mitte(t), 1.8 * Werte.ZELLE)
	_pruefe(not k.turm_lahm(t + Vector2i(1, 0)) and k.turm_lahm(t + Vector2i(3, 0)), "Koloss + Werkstatt: Stampfen weckt den nahen lahmen Turm, den fernen nicht")
	_raeumen()
	# Werkstatt + Koloss: reparierter Turm hält 4 s lang 30 % mehr aus
	_turm_neben(t, 2, "werkstatt", "koloss", 1)
	_wall(t + Vector2i(1, 0))
	var l := t + Vector2i(2, 0)
	_turm(l, "geschuetz", 1)
	k.turm_schaden[l] = 5.0
	var zeit := 0.0
	while not k.turm_ruestung.has(l) and zeit < 8.0:
		_laufen(0.05)
		zeit += 0.05
	k.schade_turm(l, 13.0)
	var mit := float(k.turm_schaden.get(l, 0.0))
	_pruefe(is_equal_approx(mit, 10.0), "Werkstatt + Koloss: 13 Schaden zählen als 10 (%.1f)" % mit)
	k.turm_schaden.erase(l)
	_laufen(4.1)
	_pruefe(not k.turm_ruestung.has(l), "Werkstatt + Koloss: nach 4 s vorbei")
	_raeumen()
	# Werkstatt + Sturmtrupp: Antrieb je Technogunner
	_turm_neben(t, 4, "werkstatt", "sturm", 2)
	k.turm_stufe4[t] = "leitwerk"
	_wall(t + Vector2i(1, 0))
	_turm(l, "geschuetz", 1)
	_gegner("hund", t + Vector2i(1, 1))
	_laufen(4.0)
	var n := int(tt.tuerme[t]["drin"])
	_pruefe(n == 3 and is_equal_approx(tt.takt(l), 1.25 * 1.15), "Werkstatt + Sturmtrupp: 3 Technogunner, Antrieb 1,25 × 1,15 (%.3f)" % tt.takt(l))
	_raeumen()
	# Mit Checkpoint: Sturmtrupp + Koloss, Sturmtrupp + Werkstatt
	var nah := _nahe_checkpoint(2.5, 4.0)
	_pruefe(not nah.is_empty(), "Platz 3–4 Felder vor einem Checkpoint")
	if nah.is_empty():
		return
	var cp: Vector2i = nah[1]
	_turm_neben(nah[0], 3, "sturm", "koloss", 1)
	tt.tick(0.05)
	var a := _gegner("hund", cp)
	tt.tick(0.05)
	var w: Dictionary = tt.tuerme[nah[0]]
	var e: Einheit = w["einheiten"][0]
	_pruefe(is_equal_approx(e.max_leben, float(Werte.einheit_daten("technogunner", 2, "")["leben"]) * 1.6), "Sturmtrupp + Koloss: der Trupp trägt die Rüstung (%.0f Leben)" % e.max_leben)
	a.position = k.mitte(cp) + Vector2(Werte.ZELLE * 1.2, 0)
	var vorher := a.leben
	_laufen(3.2)
	_pruefe(int(tt.zaehler.get("abzug_stampf", 0)) == 1 and vorher - a.leben >= 40.0, "Sturmtrupp + Koloss: beim Abzug bebt der Checkpoint einmal (%.0f)" % (vorher - a.leben))
	_raeumen()
	_turm_neben(nah[0], 3, "sturm", "werkstatt", 1)
	tt.tick(0.05)
	a = _gegner("hund", cp)
	tt.tick(0.05)
	w = tt.tuerme[nah[0]]
	e = w["einheiten"][0]
	e.leben = 10.0
	_laufen(1.0)
	_pruefe(str(w["piloten"][0]["stand"]) == "mit" and e.leben > 16.0, "Sturmtrupp + Werkstatt: der Pilot ist draußen und heilt (%.1f)" % e.leben)
	s.gegner_entfernt(a)
	_laufen(21.0)
	_pruefe(str(w["piloten"][0]["stand"]) == "drin" and (w["einheiten"] as Array).is_empty(), "Sturmtrupp + Werkstatt: danach alle wieder im Turm")
	_raeumen()
	# Koloss unterwegs: jeder Technogunner feuert, der Pilot läuft mit
	nah = _nahe_checkpoint(5.0, 8.0)
	for np: String in ["sturm", "werkstatt"]:
		_turm_neben(nah[0], 4, "koloss", np, 2)
		k.turm_stufe4[nah[0]] = "wandel"
		tt.tick(0.05)
		a = _gegner("hund", nah[1])
		_laufen(1.8)
		w = tt.tuerme[nah[0]]
		var kol: Einheit = w["koloss"]
		if np == "sturm":
			_gegner("hund", k.zelle_bei(kol.position))
			w["schuss"] = 0.0
			tt.zaehler = {}
			tt._salve(nah[0], w, 0.05, kol.position, Karte.KEINE)
			_pruefe(int(tt.zaehler.get("laeufe", 0)) == 5, "Koloss + Sturmtrupp: unterwegs feuern alle 5 Läufe (%d)" % int(tt.zaehler.get("laeufe", 0)))
		else:
			kol.leben = kol.max_leben * 0.5
			var halb := kol.leben
			_laufen(1.0)
			_pruefe(str(w["piloten"][0]["stand"]) == "mit" and kol.leben > halb + 10.0, "Koloss + Werkstatt: der Pilot läuft mit und heilt ihn (%.0f → %.0f)" % [halb, kol.leben])
		_raeumen()
