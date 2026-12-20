extends SceneTree
## 7.12. (Paul 7.12., Block I1): Irrtürmer im Normalmodus – 7 Erdwälle je Runde und Turm-Stufe 4 als Wahl.
##   1) Haken: nachschub_waelle / startpaket_waelle (Brakk unverändert, Irrtürmer 7, im Brakk-Mode weiter 12)
##   2) Kauf: ohne Wahl kein Stufe-4-Kauf, mit Wahl ja, Grenze je Turmart, Brakk-Mode behält das alte Wertepaket
##   3) je Turm A und B eine Kernwirkung (zehn Fälle), Deckel gegen Eliten (Orbitallanze, Entzugspuls)
##   4) Hindernisse (Krater/Eis) nur bei offenem Weg und nicht auf einem Gegner; Kosten der Neuberechnung
##   5) Speichern/Laden: Zwischenstand-/Phantom-Stand (Feld 9), Bauprotokoll -> Phantom, alter Stand ohne Feld
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/stufe4test.gd -- [nur=<Teil>]

var fehler := 0
var nur := ""
var bot: BotApi
var schritt := "start"
var s: Node
var k: Karte
var m: TurmStufe4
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
				m = s.turm_stufe4
				s.ohne_spuren = true
				_alles()
				print("TEST STUFE4 %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


# ------------------------------------------------------------------ Aufbau

## Linke obere Ecke eines freien Rechtecks (w × h) außerhalb der Zone, das den Gegnerweg nicht berührt.
func _frei(w: int, h: int, ab_x: int = 0) -> Vector2i:
	var weg := {}
	for z: Vector2i in k.pfad:
		weg[z] = true
	for y in range(1, Werte.ZEILEN - h):
		for x in range(maxi(Werte.ZONE_SPALTEN + 2, ab_x), Werte.SPALTEN - w - 1):
			var gut := true
			for dy in h:
				for dx in w:
					var c := Vector2i(x + dx, y + dy)
					gut = gut and k.ist_frei(c) and not weg.has(c) and not k.checkpoints.has(c) and not k.ist_basis(c)
			if gut:
				return Vector2i(x, y)
	return Karte.KEINE


## Turm direkt hinstellen (ohne Stützen – der Irrtürmer braucht keine): Art, Stufe, Stufe-3-Fähigkeit, Verwandlung.
func _turm(z: Vector2i, art: String, stufe: int, s3: String = "", s4: String = "") -> void:
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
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
	_gebaut.append(z)


func _gegner(typ: String, zelle: Vector2i, leben: float = 1.0e6, versatz: Vector2 = Vector2.ZERO) -> Gegner:
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, k, typ, 1.0, zelle, 0)
	g.position = k.mitte(zelle) + versatz
	g.max_leben = leben
	g.leben = leben
	s.gegner.append(g)
	return g


func _truppe(zelle: Vector2i) -> Einheit:
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, k, "technogunner", zelle, 0)
	e.position = k.mitte(zelle)
	s.einheiten.append(e)
	return e


func _raeumen() -> void:
	for x: Variant in s.gegner.duplicate():
		s.gegner_entfernt(x)
	for x: Variant in s.einheiten.duplicate():
		if x is Einheit and not x is Kommandant:
			s.einheiten.erase(x)
			(x as Node).queue_free()
	m.runde_ende()
	m.zaeune.clear()
	m.zaehler = {}
	karte_leeren()


func karte_leeren() -> void:
	for z: Vector2i in _gebaut:
		if k.inhalt(z) != Karte.FREI:
			k.entferne(z)
	_gebaut.clear()
	k.kommando_bonus = {}
	s.turmfeuer.abkling.clear()


## Turmfeuer und Stufe-4-Knoten für `sek` Spielsekunden laufen lassen (Gegner stehen still).
func _laufen(sek: float) -> void:
	var dt := 0.05
	var t := 0.0
	while t < sek:
		s.turmfeuer.tick(dt)
		m.tick(dt)
		s._kampf_sek += dt
		t += dt


# ------------------------------------------------------------------ Prüfungen

func _alles() -> void:
	_pruefe(Werte.stufen_aktiv(), "Sandbox läuft mit den Regeln des Normalmodus")
	if _teil("haken"):
		_haken()
	Werte.setze_anfuehrer("irrtuermer")
	s.budget = 999999
	if _teil("kauf"):
		_kauf()
	if _teil("geschuetz"):
		_geschuetz()
	if _teil("hindernis"):
		_hindernis()
	if _teil("frost"):
		_frost()
	if _teil("lanze"):
		_lanze()
	if _teil("funk"):
		_funk()
	if _teil("heil"):
		_heil()
	if _teil("formen"):
		_fokus()
		_salve()
		_speicher()
		_munition()
		_netz()
	if _teil("weiter"):
		_s3_wirkt_weiter()
	if _teil("speichern"):
		_speichern()
	Werte.setze_anfuehrer("brakk")


func _haken() -> void:
	Werte.setze_anfuehrer("brakk")
	_pruefe(Werte.nachschub_waelle() == Werte.NACHSCHUB_WAELLE, "Brakk: Nachschub-Wälle = Modell (%d)" % Werte.NACHSCHUB_WAELLE)
	_pruefe(Werte.startpaket_waelle() == Werte.STARTPAKET_WAELLE and Werte.startpaket_waelle(true) == Werte.STARTPAKET_WAELLE, "Brakk: Startpaket unverändert (%d), auch im Brakk-Mode" % Werte.STARTPAKET_WAELLE)
	Werte.setze_anfuehrer("irrtuermer")
	_pruefe(Werte.nachschub_waelle() == 7, "Irrtürmer: 7 Erdwälle je Runde")
	_pruefe(Werte.startpaket_waelle() == Werte.STARTPAKET_WAELLE, "Irrtürmer: kein eigenes Startpaket mehr im Normalmodus (%d)" % Werte.startpaket_waelle())
	_pruefe(Werte.startpaket_waelle(true) == 12, "Irrtürmer im Brakk-Mode: weiter 12 Gratis-Wälle")
	for id: String in ["sonde7", "paul"]:
		Werte.setze_anfuehrer(id)
		_pruefe(Werte.nachschub_waelle() == Werte.NACHSCHUB_WAELLE, "%s: Nachschub-Wälle = Modell" % id)
	Werte.setze_anfuehrer("irrtuermer")
	var vorher: int = s.freie_waelle
	s.freie_waelle = 0
	var welle_vorher: int = s.welle
	s.welle = Werte.WAELLE_AB_WELLE + 1
	s._nachschub()
	_pruefe(s.freie_waelle == 7, "main._nachschub gibt dem Irrtürmer 7 Wälle (%d)" % s.freie_waelle)
	s.welle = welle_vorher
	s.freie_waelle = vorher


func _kauf() -> void:
	var p := _frei(6, 3)
	_pruefe(p != Karte.KEINE, "Platz für den Kauf-Test")
	if p == Karte.KEINE:
		return
	_turm(p, "geschuetz", 3, "schwer")
	_pruefe(s.stufe4_wahl_an("geschuetz") and s.stufe4_wahl_an("truppen") and not s.stufe4_wahl_an("pliplop"), "Wahl im Normalmodus an (seit I2 auch Truppenturm, nicht PliPlop)")
	_pruefe(not s.werte_turm_auf(p, ""), "Stufe 4 ohne Wahl wird nicht gekauft")
	var budget: int = s.budget
	_pruefe(s.werte_turm_auf(p, "gatling") and str(k.turm_stufe4.get(p, "")) == "gatling" and int(k.turm_stufe[p]) == 4, "Stufe 4 mit Wahl Gatling-Kranz gekauft")
	_pruefe(budget - int(s.budget) == Werte.kosten_turm_stufen()[2] and Werte.kosten_turm_stufen()[2] == 600, "Preis 600 (800 × 0,75)")
	_pruefe(m.verwandlung.size() == 1, "Freischalt-Moment läuft (Animation)")
	_pruefe(is_equal_approx(float(k.turm_wert(p, "schaden")), 6.0 * 1.6) and is_equal_approx(float(k.turm_wert(p, "abklingzeit")), 0.45), "Gatling mit Schwerer Munition: 9,6 Schaden alle 0,45 s")
	_pruefe(is_equal_approx(k.turm_leben(p), 90.0 * Werte.TURM_LEBEN_STUFE[3]), "Turmleben Stufe 4 bleibt (×3,5)")
	var q := p + Vector2i(3, 0)
	_turm(q, "geschuetz", 3, "doppelschuss")
	_pruefe(Werte.STUFE_4_JE_ART == 0 and m.grenze_hindernis(q) == "" and s.werte_turm_auf(q, "krater"), "unbegrenzt: zweiter Stufe-4-Geschützturm")
	var q3 := p + Vector2i(1, 2)
	_turm(q3, "geschuetz", 3, "schwer")
	_pruefe(m.grenze_hindernis(q3) == "" and s.werte_turm_auf(q3, "gatling") and int(k.turm_stufe[q3]) == 4, "unbegrenzt: dritter Stufe-4-Geschützturm")
	var r := p + Vector2i(5, 0)
	_turm(r, "frost", 3, "sproede")
	_pruefe(m.grenze_hindernis(r) == "" and s.werte_turm_auf(r, "kryo"), "andere Turmart: Stufe 4 frei")
	# Brakk-Mode: altes Wertepaket, keine Wahl
	s.brakk_modus = true
	_turm(q, "geschuetz", 3, "doppelschuss")
	# 8.12. (Paul): im Brakk-Mode bauen alle Helden nach Brakks Regeln – keine Turm-Stufe 4 mehr
	_pruefe(Werte.bau_wie_brakk and Werte.turm_max_stufe() == 3 and not s.werte_turm_auf(q, "") and int(k.turm_stufe.get(q, 1)) == 3, "Brakk-Mode: Bauregeln wie Brakk, keine Stufe 4")
	_pruefe(not m.uebernimmt(q, 0.1), "Stufe 4 ohne Wahl feuert wie bisher (turmfeuer)")
	s.brakk_modus = false
	_raeumen()


func _geschuetz() -> void:
	var p := _frei(9, 5)
	_pruefe(p != Karte.KEINE, "Platz für den Geschütz-Test")
	if p == Karte.KEINE:
		return
	var t := p + Vector2i(0, 2)
	_turm(t, "geschuetz", 4, "doppelschuss", "gatling")
	var gs: Array = [_gegner("hund", t + Vector2i(2, 0)), _gegner("hund", t + Vector2i(2, 1)), _gegner("hund", t + Vector2i(3, -1))]
	_laufen(0.05)
	var alle := true
	for g: Gegner in gs:
		alle = alle and g.leben < g.max_leben
	_pruefe(alle, "Gatling-Kranz trifft alle drei Gegner in Reichweite zugleich")
	_raeumen()
	# Kratermacher: weit weg, über Wälle, Fläche
	p = _frei(14, 4)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Kratermacher")
		return
	t = p + Vector2i(0, 1)
	_turm(t, "geschuetz", 4, "schwer", "krater")
	var a := _gegner("hund", t + Vector2i(10, 1), 1000.0)
	var b := _gegner("hund", t + Vector2i(10, 1), 1000.0, Vector2(6, 4))
	_laufen(2.0)
	_pruefe(is_equal_approx(a.leben, 1000.0 - 140.0) and is_equal_approx(b.leben, 1000.0 - 140.0), "Kratermacher: 140 Schaden an beiden in 1,5 Feldern, 10 Felder weit (%.0f / %.0f)" % [a.leben, b.leben])
	_pruefe(int(m.zaehler.get("krater", 0)) + int(m.zaehler.get("krater_abgelehnt", 0)) == 1, "Kratermacher: ein Einschlag, Krater geprüft")
	_laufen(4.0)
	_pruefe(int(m.zaehler.get("krater_schuss", 0)) == 1, "Kratermacher: nur alle 8 s ein Schuss")
	_raeumen()


func _hindernis() -> void:
	# Spalte quer zur Karte zumauern bis auf ein Loch: dort darf kein Hindernis entstehen, daneben schon.
	var x := Werte.ZONE_SPALTEN + 3
	while x < Werte.SPALTEN - 3:
		var frei := true
		for y in Werte.ZEILEN:
			frei = frei and not k.checkpoints.has(Vector2i(x, y)) and not k.ist_basis(Vector2i(x, y))
		if frei:
			break
		x += 1
	var loch := Karte.KEINE
	for y in range(2, Werte.ZEILEN - 2):
		if k.ist_frei(Vector2i(x, y)):
			loch = Vector2i(x, y)
			break
	_pruefe(loch != Karte.KEINE, "Spalte %d für die Wegprüfung" % x)
	if loch == Karte.KEINE:
		return
	for y in Werte.ZEILEN:
		var c := Vector2i(x, y)
		if c != loch and k.ist_frei(c):
			k.setze(c, Karte.WALL)
			_gebaut.append(c)
	_pruefe(not k.weg_bricht_durch(k.pfad), "mit Loch ist der Weg offen")
	_pruefe(not m._versuche_hindernis(loch, 10.0, false) and not k.hindernis.has(loch), "kein Hindernis im einzigen Loch (Weg bliebe nicht offen)")
	# ein Wegfeld ein Stück hinter dem Loch (im offenen Gelände, dort gibt es einen Umweg)
	var daneben := Karte.KEINE
	var ab := k.pfad.find(loch)
	for i in range(maxi(ab, 0) + 3, k.pfad.size() - 2):
		var c := k.pfad[i]
		if c.x > x + 1 and k.ist_frei(c) and not k.checkpoints.has(c) and not k.ist_basis(c):
			daneben = c
			break
	var ok := m._versuche_hindernis(daneben, 10.0, false)
	_pruefe(ok and k.hindernis.has(daneben), "Hindernis auf dem Weg hinter dem Loch erlaubt (%s)" % [daneben])
	_pruefe(not k.pfad.has(daneben) and not k.weg_bricht_durch(k.pfad), "der Gegnerweg geht um das Hindernis herum")
	print("     Neuberechnung nach Hindernis: höchstens %.2f ms (Weg + %d Gegner)" % [m.spitze_ms, s.gegner.size()])
	m.runde_ende()
	_pruefe(k.hindernis.is_empty() and k.pfad.has(loch), "Rundenende: Hindernisse weg, Weg wieder wie vorher")
	# Gegner auf dem Feld: kein Eisblock
	var g := _gegner("hund", daneben)
	_pruefe(not m._versuche_hindernis(daneben, 8.0, true), "kein Eisblock auf einem Feld mit Gegner")
	_pruefe(m._versuche_hindernis(daneben, 8.0, false), "Krater auch unter einem Gegner (er geht hinaus)")
	g.plane_neu()
	_pruefe(g._weg.size() >= 2 and not g._weg.slice(1).has(daneben), "der Gegner auf dem Krater plant hinaus und nicht mehr hindurch")
	# Spitze mit vielen Gegnern messen
	m.runde_ende()
	for i in 60:
		_gegner("hund", Vector2i(Werte.ZONE_SPALTEN + 1 + i % 4, 1 + i % (Werte.ZEILEN - 2)))
	m.spitze_ms = 0.0
	m._versuche_hindernis(daneben, 8.0, false)
	print("     Neuberechnung mit %d Gegnern: %.2f ms" % [s.gegner.size(), m.spitze_ms])
	_pruefe(m.spitze_ms < 50.0, "Neuberechnung mit 60 Gegnern unter 50 ms (%.2f)" % m.spitze_ms)
	_raeumen()


func _frost() -> void:
	var p := _frei(8, 5)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Frost-Test")
		return
	var t := p + Vector2i(0, 2)
	_turm(t, "frost", 4, "sproede", "kryo")
	var a := _gegner("hund", t + Vector2i(2, 0), 10.0)
	var b := _gegner("hund", t + Vector2i(2, 0), 1000.0, Vector2(10, 0))
	var c := _gegner("hund", t + Vector2i(2, 0), 10.0, Vector2(-6, 6))
	a.gefroren = 2.0
	s.gegner_besiegt(a)
	_pruefe(b.eingefroren > 0.0 and c.eingefroren > 0.0, "Kryo-Kern: stirbt ein Gebremster, frieren die Nachbarn ein")
	b.eingefroren = 0.0
	s.gegner_besiegt(c)   # c ist eingefroren = gebremst -> Kette, aber b hat noch Sperre
	_pruefe(b.eingefroren == 0.0, "Kryo-Kern: derselbe Gegner höchstens alle 3 s (keine Endlos-Kette)")
	s._kampf_sek += 3.1
	var d := _gegner("hund", t + Vector2i(2, 0), 10.0, Vector2(4, -4))
	d.gefroren = 1.0
	s.gegner_besiegt(d)
	_pruefe(b.eingefroren > 0.0, "Kryo-Kern: nach der Sperre wieder")
	_raeumen()
	# Gletscher: kein Bremsen, Eisblock vor der Spitze
	p = _frei(8, 5)
	t = p + Vector2i(0, 2)
	_turm(t, "frost", 4, "schockfrost", "gletscher")
	var g := _gegner("hund", Vector2i(Werte.ZONE_SPALTEN + 1, 3))
	g.position = k.mitte(g._weg[mini(3, g._weg.size() - 1)])
	g.plane_neu()
	# der Turm steht nahe am Weg des Gegners
	k.entferne(t)
	_gebaut.erase(t)
	var nahe := Karte.KEINE
	for i in range(2, mini(10, g._weg.size())):
		for dy: int in [-2, 2, -3, 3]:
			var cand: Vector2i = g._weg[i] + Vector2i(0, dy)
			if nahe == Karte.KEINE and k.ist_frei(cand) and not k.pfad.has(cand) and not k.checkpoints.has(cand):
				nahe = cand
	_pruefe(nahe != Karte.KEINE, "Platz für den Gletscher nahe am Weg")
	if nahe == Karte.KEINE:
		_raeumen()
		return
	_turm(nahe, "frost", 4, "schockfrost", "gletscher")
	g.plane_neu()
	_laufen(0.1)
	_pruefe(g.gefroren <= 0.0 and g.eingefroren <= 0.0, "Gletscher bremst nicht (auch kein Schockfrost)")
	_pruefe(m.eis.size() == 1 and k.hindernis.has(m.eis.keys()[0]), "Gletscher: ein Eisblock auf dem Weg")
	if not m.eis.is_empty():
		var c_eis: Vector2i = m.eis.keys()[0]
		_pruefe(k.zelle_bei(g.position) != c_eis and Vector2(c_eis - nahe).length() <= float(k.turm_wert(nahe, "reichweite")), "Eisblock in Reichweite, nicht unter dem Gegner")
		_pruefe(not g._weg.slice(1).has(c_eis), "der Gegner plant um den Eisblock herum")
	_laufen(3.0)
	_pruefe(m.eis.size() == 1, "nächster Eisblock erst nach 12 s")
	_laufen(10.0)
	_pruefe(m.eis.size() <= 2, "höchstens 2 Eisblöcke zugleich")
	_laufen(9.0)
	_pruefe(m.eis.size() <= 2 and int(m.zaehler.get("eis", 0)) >= 2, "Eisblöcke schmelzen nach 8 s, neue wachsen (%d gesetzt)" % int(m.zaehler.get("eis", 0)))
	_raeumen()


func _lanze() -> void:
	var p := _frei(8, 5)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Lanzen-Test")
		return
	var t := p + Vector2i(0, 2)
	_turm(t, "lanze", 4, "doppelstrahl", "orbital")
	var weit := _frei(3, 3, p.x + 9)
	var e := _gegner("schild", weit if weit != Karte.KEINE else p + Vector2i(7, 0), 500.0)
	e.elite = true
	var n := _gegner("hund", weit + Vector2i(1, 1) if weit != Karte.KEINE else p + Vector2i(7, 1), 400.0)
	m.orbital_takt[t] = 0.0
	m._orbital(t, 0.0)
	m._schlaege_weiter(0.7)
	_pruefe(is_equal_approx(e.leben, 400.0), "Orbitallanze trifft den Gegner mit dem meisten Leben (ganze Karte) – Elite höchstens 20 %% (%.0f)" % e.leben)
	e.elite = false
	e.leben = 350.0
	m.orbital_takt[t] = 0.0
	m._orbital(t, 0.0)
	m._schlaege_weiter(0.3)
	_pruefe(is_equal_approx(n.leben, 400.0), "Orbitallanze: 0,6 s Ansage, vorher kein Schaden")
	m._schlaege_weiter(0.4)
	_pruefe(is_equal_approx(n.leben, 100.0), "Orbitallanze: 300 Schaden auf das stärkste normale Ziel (%.0f)" % n.leben)
	_raeumen()
	# Laserzaun: Turm und Erdwall quer über einem geraden Stück des Gegnerwegs
	var stelle := Karte.KEINE
	for i in range(3, k.pfad.size() - 3):
		var c := k.pfad[i]
		if k.pfad[i - 1].y == c.y and k.pfad[i + 1].y == c.y and c.x > Werte.ZONE_SPALTEN + 1:
			var ok := true
			for dy in [-3, -2, -1, 1, 2, 3]:
				var d := c + Vector2i(0, dy)
				ok = ok and k.ist_frei(d) and not k.pfad.has(d) and not k.checkpoints.has(d)
			if ok:
				stelle = c
				break
	_pruefe(stelle != Karte.KEINE, "gerades Wegstück für den Laserzaun")
	if stelle == Karte.KEINE:
		return
	var tz := stelle + Vector2i(0, -3)
	_turm(tz, "lanze", 4, "durchschlag", "laserzaun")
	var wand := stelle + Vector2i(0, 3)
	k.setze(wand, Karte.WALL)
	_gebaut.append(wand)
	m._zaeune_berechnen()
	_pruefe(m.zaeune.has(tz), "Laserzaun spannt sich zum Erdwall quer über den Weg")
	var g := _gegner("hund", stelle, 1000.0)
	m._zaun_schaden(tz, 1.0)
	_pruefe(is_equal_approx(g.leben, 800.0), "Laserzaun: 200 Schaden je Sekunde im Strahl (%.0f)" % g.leben)
	_pruefe(k.ist_frei(stelle) and k.pfad.has(stelle), "Laserzaun blockiert nicht")
	var vorher := g.leben
	s.turmfeuer.tick(5.0)
	_pruefe(is_equal_approx(g.leben, vorher), "Laserzaun schießt keine Einzelstrahlen")
	_raeumen()


func _funk() -> void:
	var p := _frei(8, 5)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Funk-Test")
		return
	var t := p + Vector2i(0, 2)
	_turm(t, "funk", 4, "verstaerker", "kommando")
	var a := p + Vector2i(2, 2)
	var b := p + Vector2i(2, 0)
	_turm(a, "geschuetz", 1)
	_turm(b, "frost", 3, "schockfrost")
	m._kommando_pflegen()
	_pruefe(k.kommando_bonus.has(a) and k.kommando_bonus.has(b) and not k.kommando_bonus.has(t), "Kommandozentrale: Türme im Umkreis (nicht sie selbst)")
	_pruefe(is_equal_approx(float(k.turm_wert(a, "schaden")), float(Werte.TURM_STUFE_2["geschuetz"]["schaden"])), "Stufe 1 bekommt die Werte von Stufe 2 (%.1f)" % float(k.turm_wert(a, "schaden")))
	_pruefe(is_equal_approx(float(k.turm_wert(b, "bremse_sek")), float(Werte.TURM_STUFE_2["frost"]["bremse_sek"]) * 1.3), "Stufe 3: +30 % Wirkung (Bremsdauer)")
	_pruefe(is_equal_approx(float(k.turm_wert(t, "feuer_faktor")), 0.6), "Verstärker bleibt an der Kommandozentrale")
	_raeumen()
	_pruefe(is_equal_approx(float(Werte.TURM_STUFE_2["geschuetz"]["schaden"]), 22.0) and k.kommando_bonus.is_empty(), "ohne Kommandozentrale wieder normal")
	# Störsender
	p = _frei(8, 5)
	t = p + Vector2i(0, 2)
	_turm(t, "funk", 4, "peilsender", "stoersender")
	_pruefe(is_equal_approx(float(k.turm_wert(t, "feuer_faktor")), 1.0) and not bool(k.turm_wert(t, "peilung", false)), "Störsender bufft nicht mehr (kein Tempo, kein Peilsender)")
	var g := _gegner("hund", Vector2i(Werte.ZONE_SPALTEN + 1, 4))
	var e := _gegner("schild", Vector2i(Werte.ZONE_SPALTEN + 1, 4))
	e.elite = true
	# beide auf den Weg in die Nähe des Turms stellen: Wegpunkt 4 des Gegners
	var i := mini(4, g._weg.size() - 2)
	t = Karte.KEINE
	for dy: int in [-1, 1, -2, 2]:
		var cand: Vector2i = g._weg[i] + Vector2i(0, dy)
		if t == Karte.KEINE and k.ist_frei(cand) and not g._weg.has(cand):
			t = cand
	karte_leeren()
	_turm(t, "funk", 4, "peilsender", "stoersender")
	g.plane_neu()
	g.position = k.mitte(g._weg[mini(3, g._weg.size() - 2)])
	g.plane_neu()
	e.position = g.position
	g._physics_process(0.0)
	m._stoersender(t, 0.0)
	_pruefe(is_equal_approx(g.rueckwaerts, 2.0) and e.rueckwaerts == 0.0, "Störsender: Gegner laufen 2 s rückwärts, die Elite nicht")
	_pruefe(e.gefroren >= 2.0 and is_equal_approx(e.frost_tempo, 0.5), "Störsender: Eliten/Große 2 s auf 50 % gebremst")
	var start := g.position
	var ziel_vorher := k.mitte(g._weg[mini(g._index, g._weg.size() - 1)])
	var zurueck := k.mitte(g._rueck_weg.back()) if not g._rueck_weg.is_empty() else start
	s.phase = 1
	for j in 90:
		g._physics_process(1.0 / 60.0)
	_pruefe(g.position.distance_to(zurueck) < start.distance_to(zurueck) - 4.0 and g.position.distance_to(ziel_vorher) > start.distance_to(ziel_vorher), "der Gegner läuft wirklich zurück (%.0f px)" % g.position.distance_to(start))
	var ziel_cp := k.ziel_zelle(g._ziel)
	var rest1 := k.gegner_weg("hund", k.zelle_bei(g.position), ziel_cp).size()
	for j in 240:
		g._physics_process(1.0 / 60.0)
	s.phase = 0
	var rest2 := k.gegner_weg("hund", k.zelle_bei(g.position), ziel_cp).size()
	_pruefe(g.rueckwaerts <= 0.0 and rest2 < rest1, "nach 2 s läuft er wieder vorwärts (Restweg %d -> %d Felder)" % [rest1, rest2])
	_raeumen()


func _heil() -> void:
	var p := _frei(8, 5)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Heil-Test")
		return
	var t := p + Vector2i(0, 2)
	_turm(t, "heil", 4, "weitbereich", "wiederaufbereiter")
	var e := _truppe(t + Vector2i(1, 0))
	e.position = k.mitte(t) + Vector2(4.4 * Werte.ZELLE, 0)   # Umkreis des Weitbereichs
	e.leben = 0.0
	_pruefe(s.lazarett_rettet(e) and is_equal_approx(e.leben, e.max_leben * 0.5), "Wiederaufbereiter: gefallene Truppe steht mit halbem Leben auf")
	e.leben = 0.0
	_pruefe(not s.lazarett_rettet(e), "innerhalb der 10 s fällt sie (Sperre)")
	s._kampf_sek += 10.5
	e.leben = 0.0
	e.position = k.mitte(t) + Vector2(4.7 * Werte.ZELLE, 0)
	_pruefe(not s.lazarett_rettet(e), "Wiederaufbereiter mit Weitbereich: bei 4,7 Feldern nicht mehr")
	e.position = k.mitte(t) + Vector2(4.4 * Werte.ZELLE, 0)
	_pruefe(s.lazarett_rettet(e), "nach 10 s wieder, bis 4,5 Felder")
	var lahm := p + Vector2i(2, 2)
	_turm(lahm, "geschuetz", 1)
	k.schade_turm(lahm, 1.0e6)
	_pruefe(k.turm_lahm(lahm), "Turm im Umkreis lahmgelegt")
	m.tick(0.05)
	_pruefe(not k.turm_lahm(lahm), "Wiederaufbereiter: lahmgelegter Turm läuft sofort wieder")
	_raeumen()
	# Entzugspuls
	p = _frei(8, 5)
	t = p + Vector2i(0, 2)
	_turm(t, "heil", 4, "instand", "entzug")
	var nachbar := p + Vector2i(2, 2)
	_turm(nachbar, "geschuetz", 1)
	var g := _gegner("hund", t + Vector2i(1, 0), 100.0)
	var el := _gegner("schild", t + Vector2i(1, 1), 1000.0)
	el.elite = true
	var truppe := _truppe(t + Vector2i(0, 1))
	truppe.entzug_schild = 0.0
	m.abkling.erase(t)
	m._entzug(t, 0.0)
	_pruefe(is_equal_approx(g.leben, 88.0), "Entzugspuls: 12 Leben je Puls (%.1f)" % g.leben)
	_pruefe(is_equal_approx(el.leben, 990.0), "Entzugspuls: Elite höchstens 1 %% je Puls (%.1f)" % el.leben)
	_pruefe(truppe.entzug_schild > 0.0 and truppe.entzug_schild <= 40.0 and float(k.turm_schild.get(nachbar, 0.0)) > 0.0, "Entzugspuls: Schild auf Truppe (%.1f) und Turm (%.1f)" % [truppe.entzug_schild, float(k.turm_schild.get(nachbar, 0.0))])
	var sch: float = k.turm_schild[nachbar]
	k.schade_turm(nachbar, sch * 0.5)
	_pruefe(float(k.turm_schaden.get(nachbar, 0.0)) == 0.0, "Turmschild fängt Drohnenschaden zuerst ab")
	for j in 20:
		m.abkling.erase(t)
		g.leben = 100.0
		m._entzug(t, 0.0)
	_pruefe(truppe.entzug_schild <= 40.0 and float(k.turm_schild.get(nachbar, 0.0)) <= 80.0, "Schild höchstens 40 je Truppe, mit Instandsetzung 80 je Turm")
	var v := truppe.leben
	truppe.nimm_schaden(10.0)
	_pruefe(is_equal_approx(truppe.leben, v), "Truppenschild fängt Schaden ab")
	var heil_vorher := truppe.leben
	truppe.leben = 1.0
	s.turmfeuer.tick(3.0)
	_pruefe(is_equal_approx(truppe.leben, 1.0), "Entzugspuls heilt nicht mehr")
	truppe.leben = heil_vorher
	m.runde_ende()
	_pruefe(k.turm_schild.is_empty(), "Rundenende: Turmschilde verfallen (Truppen kommen ohnehin neu)")
	_raeumen()


# ------------------------------------------------------------------ die dritten Verwandlungen

## Turm in freiem Gelände samt Feld rechts daneben; `w2` = Stufe-2-Wahl.
func _form(art: String, w2: String, s3: String, s4: String) -> Vector2i:
	var t := _frei(9, 5) + Vector2i(0, 2)
	_turm(t, art, 4, s3, s4)
	if w2 != "":
		k.turm_wahl2[t] = w2
	s.turm_formen.zaehler = {}
	s.turm_formen.runde_ende()
	return t


func _fabrik(z: Vector2i) -> Vector2i:
	s.fabriken[z] = {"typ": "technogunner", "timer": 0.0, "stufe": 0, "faehigkeit": "", "einheiten": []}
	return z


## Truppe der Fabrik `f` in einer Stellung auf `z`.
func _sitzt(z: Vector2i, f: Vector2i) -> Einheit:
	k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.STELLUNG
	_gebaut.append(z)
	var e := _truppe(z)
	e.fabrik_zelle = f
	e.posten_zelle = z
	e.zustand = Einheit.Zustand.AUF_POSTEN
	k.posten[z] = e
	return e


func _schiesst(e: Einheit, g: Gegner, schaden: float = 1.0) -> void:
	s.schadensquelle = "fabrik:%d,%d" % [e.fabrik_zelle.x, e.fabrik_zelle.y]
	s.schuetze = e
	s.schuss_herkunft = Vector2.INF
	g.nimm_schaden(schaden)


func _fokus() -> void:
	var f: TurmFormen = s.turm_formen
	var t := _form("lanze", "dicht", "thermo", "fokus")
	var g := _gegner("hund", t + Vector2i(3, 0), 100000.0)
	var nah := _gegner("hund", t + Vector2i(3, 0), 100000.0, Vector2(Werte.ZELLE * 0.9, 0))
	_laufen(1.0)
	_pruefe(absf(100000.0 - minf(g.leben, nah.leben) - 30.0 * 1.35) < 5.0, "Fokusstrahl: 30 × 1,35 Schaden je Sekunde auf ein Ziel (%.1f)" % (100000.0 - minf(g.leben, nah.leben)))
	_pruefe(g.leben == 100000.0 or nah.leben == 100000.0, "Fokusstrahl: nur ein Ziel")
	_laufen(1.7)
	_pruefe(int(f.zaehler.get("fokus_knall", 0)) == 1 and maxf(g.leben, nah.leben) < 100000.0 - 120.0, "nach 2,5 s explodiert es und trifft den Nachbarn (%.0f)" % maxf(g.leben, nah.leben))
	var ziel: Gegner = f.fokus[t][0]["g"]
	ziel.position += Vector2(Werte.ZELLE * 30.0, 0)
	_laufen(0.1)
	_pruefe(f.fokus[t][0]["g"] != ziel and float(f.fokus[t][0]["ladung"]) < 0.1, "Zielwechsel: Ladung weg, sofort aufs nächste")
	_raeumen()
	t = _form("lanze", "schnell", "thermo", "fokus")
	g = _gegner("hund", t + Vector2i(3, 0), 100000.0)
	g.gefroren = 9.0
	_laufen(1.1)
	_pruefe(int(f.zaehler.get("fokus_knall", 0)) == 1 and g.gefroren == 0.0, "Schnellladung + Thermoschock: an Gebremsten nach 0,94 s, dann ist das Eis verbraucht")
	_raeumen()
	t = _form("lanze", "breit", "doppelstrahl", "fokus")
	g = _gegner("hund", t + Vector2i(2, -1), 100000.0)
	var h := _gegner("hund", t + Vector2i(4, 2), 100000.0)
	_laufen(1.0)
	_pruefe(absf(100000.0 - g.leben - 18.0) < 3.0 and absf(100000.0 - h.leben - 18.0) < 3.0, "Doppelstrahl: zwei Ziele mit je 60 %% (%.1f / %.1f)" % [100000.0 - g.leben, 100000.0 - h.leben])
	_pruefe(is_equal_approx(float(k.turm_wert(t, "fokus_radius")), 1.6), "Breitstrahl: Explosion 1,6 Felder")
	_raeumen()
	t = _form("lanze", "", "durchschlag", "fokus")
	_turm(t + Vector2i(2, 0), "frost", 1)
	k.ausbau.erase(t + Vector2i(2, 0))
	g = _gegner("hund", t + Vector2i(4, 0), 100000.0)
	_laufen(0.5)
	_pruefe(g.leben < 100000.0 and float(k.turm_wert(t, "reichweite")) >= 8.0, "Durchschlag: durch den Erdwall, 8 Felder")
	_raeumen()


func _salve() -> void:
	var f: TurmFormen = s.turm_formen
	for s3: String in ["doppelschuss", "schwer", "bresche"]:
		var t := _form("geschuetz", "hart", s3, "salve")
		var b := t + Vector2i(0, 2)
		_turm(b, "lanze", 1)
		var sitz := _sitzt(t + Vector2i(1, -2), _fabrik(Vector2i(0, 0)))
		var g := _gegner("schild", t + Vector2i(3, 0), 100000.0)
		g.daten = g.daten.duplicate()
		_pruefe(f._salve(t) and int(f.zaehler.get("salve_schuss", 0)) == 3, "Salvenführer + %s: er, die Lanze und die Stellung schießen mit (%d)" % [s3, int(f.zaehler.get("salve_schuss", 0))])
		if s3 == "bresche":
			_pruefe(g.offen > 0.0, "Bresche: das Salvenziel ist sofort offen")
		if s3 == "schwer":
			_pruefe(is_equal_approx(float(k.turm_wert(t, "salve_eigen")), 2.5), "Schwere Munition: eigener Salvenschuss ×2,5")
		f._salve(t)
		_pruefe(int(f.zaehler.get("salve_schuss", 0)) == 3, "je Bauwerk höchstens ein Zusatzschuss in 4 s")
		k.posten.erase(sitz.posten_zelle)
		s.fabriken.erase(Vector2i(0, 0))
		_raeumen()


func _speicher() -> void:
	var f: TurmFormen = s.turm_formen
	for s3: String in ["schockfrost", "sproede", "laehmung"]:
		var t := _form("frost", "tief", s3, "speicher")
		var b := t + Vector2i(2, 2)
		_turm(b, "geschuetz", 1)
		var g := _gegner("hund", t + Vector2i(3, 0), 100000.0)
		s.turmfeuer.abkling[b] = 99.0
		_laufen(1.0)
		_pruefe(g.gefroren <= 0.0, "Kältespeicher pulst nicht")
		s.turmfeuer.abkling[b] = 0.0
		_laufen(0.1)
		_pruefe(g.gefroren > 0.0 and is_equal_approx(g.frost_tempo, 0.48), "Frostmunition des Geschützes bremst auf 48 % (Tiefkälte)")
		_pruefe({"schockfrost": g.eingefroren, "sproede": g.sproede, "laehmung": g.gelaehmt}[s3] > 0.0, "… und trägt die Stufe-3-Wahl %s" % s3)
		_raeumen()


func _munition() -> void:
	var f: TurmFormen = s.turm_formen
	for s3: String in ["weitbereich", "instand", "schutzpuls"]:
		var t := _form("heil", "dosis", s3, "munition")
		f.pflege()
		var e := _truppe(t + Vector2i(1, 0))
		e.fabrik_zelle = Vector2i(3, 3)
		var vorn := _truppe(t + Vector2i(7, 0))
		vorn.leben = vorn.max_leben if s3 == "schutzpuls" else 20.0
		var g := _gegner("hund", t + Vector2i(7, 1), 100000.0)
		var b := t + Vector2i(8, 2)
		_turm(b, "geschuetz", 1)
		k.turm_schaden[b] = 40.0
		for i in 3:
			_schiesst(e, g)
		_pruefe(int(f.zaehler.get("muni", 0)) == 0, "Heilmunition: drei Treffer heilen noch nicht")
		_schiesst(e, g)
		if s3 == "schutzpuls":
			_pruefe(vorn.puls_schild > 0.0, "Schutzpuls: Überschuss wird Schild")
		else:
			_pruefe(is_equal_approx(vorn.leben, 36.0), "der vierte heilt die Truppe vorn um 16 (Starke Dosis, %.1f)" % vorn.leben)
		_pruefe((float(k.turm_schaden.get(b, 0.0)) < 40.0) == (s3 == "instand"), "Türme heilt sie nur mit Instandsetzung")
		var nachher := vorn.leben
		for i in 8:
			_schiesst(e, g)
		_pruefe(vorn.leben == nachher, "höchstens eine Heilung je Truppe und Sekunde")
		s._kampf_sek += 1.1
		for i in 4:
			_schiesst(e, g)
		_pruefe(vorn.leben > nachher or s3 == "schutzpuls", "nach 1 s wieder")
		_raeumen()


func _netz() -> void:
	var f: TurmFormen = s.turm_formen
	for s3: String in ["verstaerker", "peilsender", "einsatz"]:
		var t := _form("funk", "boden", s3, "netz")
		var fa := _fabrik(Vector2i(0, 0))
		var fb := _fabrik(Vector2i(0, 1))
		var antenne := _sitzt(t + Vector2i(1, 2), fa)
		var fern := _sitzt(t + Vector2i(8, -1), fa)
		var fremd := _sitzt(t + Vector2i(8, 1), fb)
		f.pflege()
		_pruefe(f.vernetzt(fa) and not f.vernetzt(fb) and s.funk_faktor(fern.posten_zelle) < 1.0 and s.funk_faktor(fremd.posten_zelle) == 1.0, "Fabriknetz: nur die Fabrik mit Antenne ist vernetzt (%.2f)" % s.funk_faktor(fern.posten_zelle))
		_pruefe(is_equal_approx(s.funk_faktor(fern.posten_zelle), s.funk_faktor(antenne.posten_zelle)), "ferne Truppen bekommen denselben Bonus")
		_pruefe(s.peilung(fern.posten_zelle) == (s3 == "peilsender") and (k.peil_weite(fern.posten_zelle) > 0.0) == (s3 == "peilsender"), "Peilsender im Netz: Klarsicht und Reichweite")
		_pruefe(s.turm_pfade.funk_wirkt(t, fern.posten_zelle), "Einsatzfunk erreicht die ferne Stellung")
		var boden := _truppe(t + Vector2i(8, 2))
		boden.fabrik_zelle = fa
		_pruefe(s.turm_pfade.boden_faktor(boden) < 1.0, "Bodenkanal: auch ferne Bodentruppen der Fabrik")
		k.posten.erase(antenne.posten_zelle)
		f.pflege()
		_pruefe(s.funk_faktor(fern.posten_zelle) == 1.0 and k.netz_weite.is_empty(), "Antenne gefallen: Netz aus")
		k.posten[antenne.posten_zelle] = antenne
		f.pflege()
		_pruefe(s.funk_faktor(fern.posten_zelle) < 1.0, "Nachrücker sitzt: Netz wieder an")
		for e: Einheit in [antenne, fern, fremd]:
			k.posten.erase(e.posten_zelle)
		s.fabriken.erase(fa)
		s.fabriken.erase(fb)
		_raeumen()
		f.pflege()


## Stufe-3-Fähigkeiten, die auf den älteren Verwandlungen früher verfielen.
func _s3_wirkt_weiter() -> void:
	var t := _form("geschuetz", "", "doppelschuss", "gatling")
	var nah := _gegner("hund", t + Vector2i(1, 0), 1000.0)
	var nah2 := _gegner("hund", t + Vector2i(2, 0), 1000.0)
	var weit := _gegner("hund", t + Vector2i(3, 0), 1000.0)
	_laufen(0.05)
	_pruefe(nah.leben < weit.leben and is_equal_approx(nah.leben, nah2.leben) and weit.leben < 1000.0, "Gatling + Doppelschuss: die zwei nächsten doppelt")
	_raeumen()
	t = _form("geschuetz", "", "bresche", "gatling")
	nah = _gegner("hund", t + Vector2i(1, 0), 100000.0)
	_laufen(1.3)
	_pruefe(nah.offen > 0.0, "Gatling + Bresche: nach 1,2 s offen")
	_raeumen()
	t = _form("geschuetz", "", "doppelschuss", "krater")
	nah = _gegner("hund", t + Vector2i(6, 0), 1000.0)
	_laufen(2.5)
	_pruefe(int(m.zaehler.get("krater_zweite", 0)) == 1 and is_equal_approx(nah.leben, 1000.0 - 210.0), "Krater + Doppelschuss: zweite Granate mit 50 %% (%.0f)" % nah.leben)
	_raeumen()
	t = _form("geschuetz", "", "bresche", "krater")
	nah = _gegner("hund", t + Vector2i(6, 0), 1000.0)
	_laufen(1.5)
	_pruefe(nah.offen > 0.0, "Krater + Bresche: alles im Einschlag offen")
	k.turm_faehigkeit[t] = "schwer"
	_pruefe(is_equal_approx(float(k.turm_wert(t, "krater_sek")), 14.0), "Krater + Schwere Munition: 14 s")
	_raeumen()
	for s3: String in ["schockfrost", "sproede", "laehmung"]:
		t = _form("frost", "", s3, "gletscher")
		var c := t + Vector2i(3, 0)
		nah = _gegner("hund", c + Vector2i(1, 0), 1000.0)
		m.eis[c] = t
		m._eis_schock(t, c)
		m._eis_wirkt()
		_pruefe((nah.eingefroren > 0.0) == (s3 == "schockfrost") and (nah.sproede > 0.0) == (s3 == "sproede") and (nah.gelaehmt > 0.0) == (s3 == "laehmung"), "Gletscher + %s wirkt um den Block" % s3)
		m.eis.clear()
		_raeumen()
	t = _form("frost", "", "laehmung", "kryo")
	nah = _gegner("hund", t + Vector2i(1, 0), 1000.0)
	var toter := _gegner("hund", t + Vector2i(1, 0), 10.0)
	toter.gefroren = 1.0
	m.gegner_tot(toter)
	_pruefe(nah.eingefroren > 0.0 and nah.gelaehmt > nah.eingefroren, "Kryo-Kern + Frostlähmung: danach gelähmt")
	_raeumen()
	# Laserzaun mit Doppelstrahl: Wälle auf beiden Seiten
	t = _form("lanze", "", "doppelstrahl", "laserzaun")
	karte_leeren()
	var r := _frei(9, 3)
	t = r + Vector2i(4, 1)
	_turm(t, "lanze", 4, "doppelstrahl", "laserzaun")
	for w: Vector2i in [r + Vector2i(1, 1), r + Vector2i(7, 1)]:
		k.setze(w, Karte.WALL)
		_gebaut.append(w)
	k.zaun_ziel[t] = r + Vector2i(7, 1)
	m._zaeune_berechnen()
	nah = _gegner("hund", r + Vector2i(2, 1), 1000.0)
	weit = _gegner("hund", r + Vector2i(6, 1), 1000.0)
	m._zaun_schaden(t, 1.0)
	_pruefe(is_equal_approx(nah.leben, 880.0) and is_equal_approx(weit.leben, 880.0), "Laserzaun + Doppelstrahl: zwei Zäune mit je 60 %% (%.0f / %.0f)" % [nah.leben, weit.leben])
	k.turm_faehigkeit[t] = "thermo"
	m._zaeune_berechnen()
	weit.gefroren = 5.0
	m._zaun_schaden(t, 1.0)
	_pruefe(is_equal_approx(weit.leben, 880.0 - 260.0) and weit.gefroren > 0.0 and is_equal_approx(nah.leben, 880.0), "Laserzaun + Thermoschock: +30 %% an Gebremsten, verbraucht nichts (%.0f)" % weit.leben)
	k.zaun_ziel.erase(t)
	_raeumen()
	t = _form("lanze", "", "thermo", "orbital")
	nah = _gegner("hund", t + Vector2i(1, 0), 2000.0)
	nah.eingefroren = 3.0
	m.orbital_takt[t] = 0.0
	m._orbital(t, 0.0)
	m._schlaege_weiter(0.7)
	_pruefe(is_equal_approx(nah.leben, 1250.0) and nah.eingefroren == 0.0, "Orbitallanze + Thermoschock nutzt Eis (%.0f)" % nah.leben)
	_raeumen()
	t = _form("heil", "", "instand", "wiederaufbereiter")
	var b := t + Vector2i(1, 2)
	_turm(b, "geschuetz", 1)
	k.schade_turm(b, 1.0e6)
	m.tick(0.05)
	_pruefe(is_equal_approx(s.turm_formen.turm_takt(b), 1.2), "Wiederaufbereiter + Instandsetzung: 20 % schneller nach dem Neustart")
	s._kampf_sek += 5.5
	_pruefe(s.turm_formen.turm_takt(b) == 1.0, "… nur 5 s lang")
	k.turm_faehigkeit[t] = "schutzpuls"
	var e := _truppe(t + Vector2i(1, 0))
	e.leben = 0.0
	_pruefe(m.rettet(e) and is_equal_approx(e.puls_schild, 30.0), "Wiederaufbereiter + Schutzpuls: steht mit 30 Schild auf")
	_raeumen()
	t = _form("heil", "", "instand", "entzug")
	_pruefe(is_equal_approx(float(k.turm_wert(t, "turm_schild_mal")), 2.0), "Entzugspuls + Instandsetzung: Turmschild doppelt")
	k.turm_faehigkeit[t] = "schutzpuls"
	_pruefe(is_equal_approx(float(k.turm_wert(t, "schild_max")), 60.0), "Entzugspuls + Schutzpuls: bis 60")
	k.turm_art[t] = "funk"
	k.turm_stufe4[t] = "stoersender"
	k.turm_faehigkeit[t] = "verstaerker"
	_pruefe(is_equal_approx(float(k.turm_wert(t, "stoer_sek")), 3.0), "Störsender + Verstärker: 3 s rückwärts")
	k.turm_faehigkeit[t] = "peilsender"
	nah = _gegner("hund", t + Vector2i(1, 0), 1000.0)
	m.abkling.erase(t)
	m._stoersender(t, 0.0)
	_pruefe(nah.markiert > 0.0 and is_equal_approx(nah.markier_faktor, 1.0), "Störsender + Peilsender: im Rauch sichtbar, kein Mehrschaden")
	_raeumen()


func _speichern() -> void:
	var p := _frei(6, 3)
	if p == Karte.KEINE:
		_pruefe(false, "Platz für den Speicher-Test")
		return
	var t := p + Vector2i(1, 1)
	_turm(t, "lanze", 4, "doppelstrahl", "orbital")
	var alt := p + Vector2i(4, 1)
	_turm(alt, "frost", 4, "schockfrost")   # Stufe 4 ohne Wahl (alter Stand)
	var stand := Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt())
	var feld := []
	var feld_alt := []
	for w: Array in stand["waelle"]:
		if Vector2i(int(w[0]), int(w[1])) == t:
			feld = w
		if Vector2i(int(w[0]), int(w[1])) == alt:
			feld_alt = w
	_pruefe(feld.size() > 8 and str(feld[8]) == "orbital" and str(feld[7]) == "lanze", "Stand: Feld 9 trägt die Verwandlung (%s)" % [feld])
	_pruefe(feld_alt.size() <= 8, "Stand: Stufe 4 ohne Wahl ohne Feld 9")
	var json: Variant = JSON.parse_string(JSON.stringify(stand))
	s._setze_stand(json)
	_pruefe(str(k.turm_stufe4.get(t, "")) == "orbital" and int(k.turm_stufe.get(t, 1)) == 4 and str(k.turm_faehigkeit.get(t, "")) == "doppelstrahl", "Laden: Verwandlung, Stufe und Fähigkeit wieder da")
	_pruefe(not k.turm_stufe4.has(alt) and int(k.turm_stufe.get(alt, 1)) == 4, "Laden: alter Stufe-4-Turm bleibt ohne Wahl (Wertepaket)")
	# alter Stand ohne Feld 9 (z. B. altes Phantom): Rückfall
	for w: Array in (json as Dictionary)["waelle"]:
		if w.size() > 8:
			w.resize(8)
	s._setze_stand(json)
	_pruefe(k.turm_stufe4.is_empty() and int(k.turm_stufe.get(t, 1)) == 4, "Laden ohne Feld 9: Rückfall auf das alte Wertepaket")
	_pruefe(is_equal_approx(float(k.turm_wert(t, "schaden")), float(Werte.TURM_STUFE_2["lanze"]["schaden"]) * 1.2), "Rückfall rechnet wie bisher (+20 %)")
	# Bauprotokoll -> Phantom
	var zellen := {t: {"typ": "wall", "ausbau": "turm", "art": "lanze"}}
	Phantom._wende_an(zellen, {}, {"a": "upgrade", "x": t.x, "y": t.y, "stufe": 4, "stufe4": "laserzaun"})
	var st := Phantom._stand(zellen, {})
	_pruefe((st["waelle"][0] as Array).size() > 8 and str(st["waelle"][0][8]) == "laserzaun", "Bauprotokoll -> Phantom: Verwandlung kommt mit")
	# Bauprotokoll-Eintrag beim Kauf
	_raeumen()
	var q := _frei(4, 3)
	_turm(q + Vector2i(1, 1), "heil", 3, "weitbereich")
	s.werte_turm_auf(q + Vector2i(1, 1), "entzug")
	var letzter: Dictionary = {}
	for a: Variant in s._protokoll.get("aktionen", []):
		if a is Dictionary and str(a.get("a", "")) == "upgrade":
			letzter = a
	if letzter.is_empty():
		for r: Variant in s._protokoll.get("runden", []):
			if r is Dictionary:
				for a: Variant in r.get("aktionen", []):
					if a is Dictionary and str(a.get("a", "")) == "upgrade":
						letzter = a
	_pruefe(str(letzter.get("stufe4", "")) == "entzug", "Bauprotokoll: Eintrag „stufe4“ beim Kauf (%s)" % [letzter])
	_raeumen()
