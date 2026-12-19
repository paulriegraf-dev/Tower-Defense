extends SceneTree
## Turmpfade gegenprüfen (Lanze, Heil, Funk) und den Laserzaun nachrechnen.
##   1) Messung: dieselbe Gegnerschlange läuft an einem Turm vorbei – Schaden je Gegner für jeden Ausbau
##   2) Laserzaun: Schaden = Schaden je Sekunde × Zeit im Strahl, egal wie schnell der Gegner und wie groß der Schritt ist
##   3) Feldlazarett, Instandsetzung, Peilsender, Kommandozentrale: Wirkung wie im Text
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/turmpfadtest.gd

const AUSBAU := [
	["geschuetz", 2, "", ""], ["geschuetz", 3, "doppelschuss", ""], ["geschuetz", 3, "schwer", ""],
	["lanze", 2, "", ""], ["lanze", 3, "durchschlag", ""], ["lanze", 3, "doppelstrahl", ""],
	["lanze", 4, "durchschlag", "orbital"], ["lanze", 4, "doppelstrahl", "orbital"], ["lanze", 4, "durchschlag", "laserzaun"],
]
const TEMPO := 1.3        # Felder je Sekunde
const ABSTAND := 0.8      # Felder zwischen zwei Gegnern
const ZAHL := 10

var fehler := 0
var bot: BotApi
var s: Node
var k: Karte
var m: TurmStufe4
var gebaut: Array[Vector2i] = []


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_STUFEN", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var szene: Node = load("res://main.tscn").instantiate()
	root.add_child(szene)
	bot = BotApi.new(szene)


func _process(_dt: float) -> bool:
	if not bot.bereit():
		return false
	s = bot.spiel
	k = s.karte
	m = s.turm_stufe4
	s.ohne_spuren = true
	Werte.setze_anfuehrer("irrtuermer")   # braucht keine Stützen
	_messung()
	_zaun()
	_heil()
	_funk()
	print("TEST TURMPFAD %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
	quit(0 if fehler == 0 else 1)
	return true


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _turm(z: Vector2i, art: String, stufe: int, s3: String = "", s4: String = "") -> void:
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = stufe
	k.turm_faehigkeit[z] = s3
	k.turm_stufe4.erase(z)
	if s4 != "":
		k.turm_stufe4[z] = s4
	k.turm_schaden.erase(z)
	gebaut.append(z)


func _gegner(ort: Vector2, typ: String = "hund") -> Gegner:
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, k, typ, 1.0, k.zelle_bei(ort), 0)
	g.position = ort
	g.max_leben = 1.0e6
	g.leben = 1.0e6
	s.gegner.append(g)
	return g


func _truppe(z: Vector2i) -> Einheit:
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, k, "technogunner", z, 0)
	e.position = k.mitte(z)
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
	for z in gebaut:
		if k.inhalt(z) != Karte.FREI:
			k.entferne(z)
	gebaut.clear()
	k.kommando_bonus = {}
	s.turmfeuer.abkling.clear()
	s.turmfeuer.nachschuss.clear()
	s.turmfeuer.lahm_zeit.clear()


## Gerade, waagerechte Wegstücke mit je drei freien Feldern darüber und darunter.
func _gerade(weg: Array, hoch: int) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	for i in range(3, weg.size() - 3):
		var c: Vector2i = weg[i]
		if weg[i - 1].y != c.y or weg[i + 1].y != c.y or c.x <= Werte.ZONE_SPALTEN + 1:
			continue
		var ok := true
		for dy in range(-hoch, hoch + 1):
			var d := c + Vector2i(0, dy)
			ok = ok and (dy == 0 or (k.ist_frei(d) and not weg.has(d) and not k.checkpoints.has(d)))
		if ok:
			aus.append(c)
	return aus


func _punkt(weg: Array, s_felder: float) -> Vector2:
	if s_felder <= 0.0:
		return k.mitte(weg[0])
	var i := int(s_felder)
	if i >= weg.size() - 1:
		return k.mitte(weg.back())
	return k.mitte(weg[i]).lerp(k.mitte(weg[i + 1]), s_felder - float(i))


## Schaden je Gegner, wenn die Schlange einmal den ganzen Weg läuft.
func _schlange(weg: Array, dt: float = 1.0 / 30.0, tempo: float = TEMPO) -> float:
	var gg: Array = []
	for i in ZAHL:
		gg.append(_gegner(k.mitte(weg[0])))
	var t := 0.0
	while t < (float(weg.size()) + ABSTAND * ZAHL) / tempo:
		t += dt
		for i in ZAHL:
			var g: Gegner = gg[i]
			g.position = _punkt(weg, t * tempo - ABSTAND * i)
			# vor dem Start und am Ziel kein Ziel
			g.leben = maxf(g.leben, 1.0)
		s._kampf_sek += dt
		s.turmfeuer.tick(dt)
		m.tick(dt)
	var summe := 0.0
	for g: Gegner in gg:
		summe += 1.0e6 - g.leben
	return summe / ZAHL


func _messung() -> void:
	var weg: Array = k.pfad.duplicate()
	var gerade := _gerade(weg, 2)
	_pruefe(gerade.size() > 0, "%d gerade Wegstücke, Weg %d Felder" % [gerade.size(), weg.size()])
	var orte: Array[Vector2i] = []
	for i in mini(5, gerade.size()):
		orte.append(gerade[i * gerade.size() / mini(5, gerade.size())])
	for a: Array in AUSBAU:
		var werte: Array = []
		for c in orte:
			_turm(c + Vector2i(0, -2), a[0], a[1], a[2], a[3])
			k.setze(c + Vector2i(0, 2), Karte.WALL)
			gebaut.append(c + Vector2i(0, 2))
			m._zaeune_berechnen()
			werte.append(roundi(_schlange(weg)))
			_raeumen()
		var mittel := 0.0
		for w: int in werte:
			mittel += float(w) / werte.size()
		print("MESSUNG %-10s St. %d %-13s %-10s Schaden je Gegner %5.0f  (%s)" % [a[0], a[1], a[2], a[3], mittel, ", ".join(werte.map(func(x: int) -> String: return str(x)))])


func _zaun() -> void:
	var weg: Array = k.pfad.duplicate()
	var c: Vector2i = _gerade(weg, 2)[0]
	for fall: Array in [[1.0, 1.0 / 60.0], [2.3, 1.0 / 60.0], [4.0, 1.0 / 60.0], [2.3, 1.0 / 20.0]]:
		_turm(c + Vector2i(0, -2), "lanze", 4, "durchschlag", "laserzaun")
		k.setze(c + Vector2i(0, 2), Karte.WALL)
		gebaut.append(c + Vector2i(0, 2))
		m._zaeune_berechnen()
		var ist := 0.0
		var orte: Array = [Vector2(-2, 0), Vector2(2, 0)]
		var gg: Array = []
		for i in 8:
			gg.append(_gegner(k.mitte(c) + Vector2(-2.0 - 0.13 * i, 0) * Werte.ZELLE))
		for n in int(5.5 / (fall[0] * fall[1])):
			for g: Gegner in gg:
				g.position.x += float(fall[0]) * float(fall[1]) * Werte.ZELLE
			m.tick(fall[1])
		var kleinster := 1.0e9
		for g: Gegner in gg:
			ist += (1.0e6 - g.leben) / gg.size()
			kleinster = minf(kleinster, 1.0e6 - g.leben)
		var soll := float(Werte.TURM_STUFE_4_WAHL["lanze"]["laserzaun"]["zaun_dps"]) * 2.0 * float(Werte.TURM_STUFE_4_WAHL["lanze"]["laserzaun"]["zaun_breite"]) / float(fall[0])
		_pruefe(absf(ist - soll) <= maxf(1.5, soll * 0.12) and kleinster >= soll * 0.75, "Laserzaun bei Tempo %.1f, Schritt %.3f s: %.1f Schaden je Durchgang (Soll %.1f, kleinster %.1f)" % [fall[0], fall[1], ist, soll, kleinster])
		_raeumen()


## Freies Feld mit freiem Umkreis von vier Feldern, abseits des Wegs.
func _platz() -> Vector2i:
	for y in range(4, Werte.ZEILEN - 4):
		for x in range(Werte.ZONE_SPALTEN + 5, Werte.SPALTEN - 5):
			var ok := true
			for dx in range(-4, 5):
				ok = ok and k.ist_frei(Vector2i(x + dx, y)) and k.ist_frei(Vector2i(x + dx, y + 1))
			if ok:
				return Vector2i(x, y)
	return Karte.KEINE


func _heil() -> void:
	var z := _platz()
	_pruefe(z != Karte.KEINE, "freier Platz für Heil- und Funkturm")
	_turm(z, "heil", 3, "lazarett")
	s._lazarett_genutzt.clear()
	var gerettet := 0
	for i in 5:
		var e := _truppe(z + Vector2i(1, 0))
		e.leben = 0.0
		if s.lazarett_rettet(e):
			gerettet += 1
			_pruefe(is_equal_approx(e.leben, e.max_leben * 0.5), "Feldlazarett: Rettung %d mit halbem Leben" % gerettet)
	_pruefe(gerettet == 3, "Feldlazarett rettet drei je Runde (%d)" % gerettet)
	_raeumen()
	s._lazarett_genutzt.clear()
	var zeiten := {}
	for clan: bool in [false, true]:
		k.befehl24 = clan
		_turm(z, "heil", 3, "instand")
		var t := z + Vector2i(3, 0)
		_turm(t, "geschuetz", 3, "schwer")
		k.turm_schaden[t] = 1.0e9
		var e := _truppe(z + Vector2i(3, 1))
		e.leben = 1.0
		var sek := 0.0
		while k.turm_lahm(t) and sek < 12.0:
			s.turmfeuer.tick(0.05)
			sek += 0.05
		zeiten[clan] = [sek, e.leben > 1.0]
		_raeumen()
	k.befehl24 = false
	_pruefe(float(zeiten[false][0]) < 4.2 and zeiten[false][1], "Instandsetzung: Turm in 3 Feldern läuft nach %.1f s, Truppe dort geheilt" % zeiten[false][0])
	_pruefe(float(zeiten[true][0]) >= 11.9 and not zeiten[true][1], "Befehl 24: Instandsetzung behält 2,5 Felder")


func _funk() -> void:
	var z := _platz()
	var posten := z + Vector2i(2, 0)
	var daten: Dictionary = Werte.EINHEITEN["technogunner"]
	var weite := {}
	for wahl: String in ["verstaerker", "peilsender"]:
		_turm(z, "funk", 3, wahl)
		weite[wahl] = k.posten_bonus(posten, daten)
		_pruefe(s.peilung(posten) == (wahl == "peilsender"), "%s: Klarsicht %s" % [wahl, str(s.peilung(posten))])
		_raeumen()
	_pruefe(is_equal_approx(float(weite["peilsender"]) - float(weite["verstaerker"]), 0.5), "Peilsender: Stellung schießt 0,5 Felder weiter")
	_turm(z, "funk", 4, "peilsender", "stoersender")
	_pruefe(is_equal_approx(k.posten_bonus(posten, daten), float(weite["verstaerker"])), "Störsender nimmt die Reichweite wieder weg")
	_raeumen()
	# Kommandozentrale: Turm daneben +30 %
	_turm(z, "funk", 4, "verstaerker", "kommando")
	_turm(posten, "geschuetz", 2)
	m._kommando_pflegen()
	_pruefe(is_equal_approx(float(k.turm_wert(posten, "schaden")), 22.0 * 1.3), "Kommandozentrale: %.1f statt 22 Schaden" % float(k.turm_wert(posten, "schaden")))
	_raeumen()
