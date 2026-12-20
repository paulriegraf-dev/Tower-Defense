extends SceneTree
## Turmpfade gegenprüfen (Lanze, Heil, Funk) und den Laserzaun nachrechnen.
##   1) Messung: dieselbe Gegnerschlange läuft an einem Turm vorbei – Schaden je Gegner für jeden Ausbau
##   2) Laserzaun: Schaden = Schaden je Sekunde × Zeit im Strahl, egal wie schnell der Gegner und wie groß der Schritt ist
##   4) Stufe 2 als Wahl: jede Wahl × jede Stufe-3-Fähigkeit × jede Verwandlung, Speichern und Laden, Brakk-Regeln unverändert
##   5) neue Stufe-3-Fähigkeiten (Bresche, Thermoschock, Frostlähmung, Schutzpuls, Einsatzfunk) und die Deckel
##   3) Weitbereich (Brakk-Mode: Feldlazarett), Instandsetzung, Peilsender, Kommandozentrale: Wirkung wie im Text
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/turmpfadtest.gd [-- nur=heil,deckel]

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
	var nur: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nur="):
			nur = a.trim_prefix("nur=").split(",")
	for teil: String in ["messung", "zaun", "heil", "funk", "stufe_2_wahl", "stufe_2_speichern", "stufe_3_neu", "deckel"]:
		if nur.is_empty() or nur.has(teil):
			var ab := Time.get_ticks_msec()
			call("_" + teil)
			print("     Teil %s: %d ms" % [teil, Time.get_ticks_msec() - ab])
	print("TEST TURMPFAD %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
	quit(0 if fehler == 0 else 1)
	return true


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _turm(z: Vector2i, art: String, stufe: int, s3: String = "", s4: String = "", s2: String = "") -> void:
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = stufe
	k.turm_faehigkeit[z] = s3
	k.turm_wahl2.erase(z)
	if s2 != "":
		k.turm_wahl2[z] = s2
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
	# Weitbereich: heilt bis 4,5 Felder, rettet niemanden
	_turm(z, "heil", 3, "weitbereich")
	var innen := _truppe(z + Vector2i(4, 1))
	var aussen := _truppe(z + Vector2i(-4, 1))
	aussen.position = k.mitte(z) - Vector2(4.7 * Werte.ZELLE, 0)
	innen.leben = 1.0
	aussen.leben = 1.0
	s.turmfeuer.tick(0.05)
	_pruefe(is_equal_approx(float(k.turm_wert(z, "reichweite")), 4.5 + k.anhoehe_bonus(z)) and innen.leben > 1.0 and is_equal_approx(aussen.leben, 1.0), "Weitbereich: heilt bis 4,5 Felder, bei 4,7 nicht mehr")
	_pruefe(is_equal_approx(innen.leben, 15.0), "Weitbereich: Heilung unverändert 14 (%.1f)" % (innen.leben - 1.0))
	innen.leben = 0.0
	_pruefe(not s.lazarett_rettet(innen), "Weitbereich holt keine Gefallenen zurück")
	_raeumen()
	_pruefe(Werte.turm_stufe_3("heil").keys() == ["weitbereich", "instand", "schutzpuls"], "Normalmodus: Weitbereich, Instandsetzung oder Schutzpuls")
	# alter Stand mit Feldlazarett lädt als Weitbereich
	_turm(z, "heil", 3, "lazarett")
	s._setze_stand(JSON.parse_string(JSON.stringify(Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt()))))
	_pruefe(str(k.turm_faehigkeit.get(z, "")) == "weitbereich", "Alter Stand: Feldlazarett lädt als Weitbereich (%s)" % k.turm_faehigkeit.get(z, ""))
	_raeumen()
	_turm(z, "heil", 2)
	s.budget = 10000
	s.phase = s.Phase.BAU
	_pruefe(s.werte_turm_auf(z, "lazarett") and str(k.turm_faehigkeit.get(z, "")) == "weitbereich", "Altes Protokoll: Kauf „lazarett“ wird Weitbereich")
	_raeumen()
	# Brakk-Mode: Feldlazarett wie bisher
	Werte.bau_wie_brakk = true
	_pruefe(Werte.turm_stufe_3("heil").keys() == ["lazarett", "instand"], "Brakk-Mode: Feldlazarett oder Instandsetzung")
	for c: Vector2i in [z, z + Vector2i(1, 1), z - Vector2i(1, 1)]:   # dort braucht der Turm seine Stützen
		k.setze(c, Karte.WALL)
		gebaut.append(c)
	k.baue_aus(z, Karte.TURM, "heil")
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
	Werte.bau_wie_brakk = false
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


# ------------------------------------------------------------------ Stufe 2 als Wahl

func _wert(z: Vector2i, schluessel: String) -> float:
	return float(k.turm_wert(z, schluessel, 0.0))


func _gleich(ist: float, soll: float, text: String) -> void:
	_pruefe(absf(ist - soll) < 0.011, "%s: %.2f (soll %.2f)" % [text, ist, soll])


func _stufe_2_wahl() -> void:
	var z := _platz()
	var hoehe := k.anhoehe_bonus(z)
	# [Art, Wahl, Stufe 3, Verwandlung, Wert, erwartet]
	for r: Array in [
		["geschuetz", "kurz", "", "", "abklingzeit", 0.5625], ["geschuetz", "hart", "", "", "schaden", 28.0], ["geschuetz", "rohr", "", "", "reichweite", 4.5 + hoehe],
		["geschuetz", "kurz", "schwer", "", "abklingzeit", 0.5625 * 1.7], ["geschuetz", "hart", "schwer", "", "schaden", 70.0], ["geschuetz", "rohr", "schwer", "", "reichweite", 4.5 + hoehe],
		["geschuetz", "kurz", "schwer", "gatling", "abklingzeit", 0.45 * 0.75], ["geschuetz", "hart", "bresche", "gatling", "schaden", 6.0 * 1.4], ["geschuetz", "rohr", "schwer", "krater", "reichweite", 15.0 + hoehe],
		["lanze", "dicht", "", "", "schaden", 87.75], ["lanze", "schnell", "", "", "abklingzeit", 3.0], ["lanze", "breit", "", "", "breite", 0.6],
		["lanze", "dicht", "durchschlag", "", "reichweite", 8.0 + hoehe], ["lanze", "schnell", "durchschlag", "", "abklingzeit", 3.75],
		["lanze", "dicht", "thermo", "orbital", "orbital_schaden", 405.0], ["lanze", "schnell", "doppelstrahl", "orbital", "orbital_alle", 11.25],
		["lanze", "breit", "durchschlag", "laserzaun", "zaun_breite", 0.6], ["lanze", "dicht", "durchschlag", "laserzaun", "zaun_dps", 270.0],
		["frost", "tief", "", "", "bremse_tempo", 0.48], ["frost", "nachfrost", "", "", "bremse_sek", 3.6], ["frost", "weitfrost", "", "", "reichweite", 4.0 + hoehe],
		["frost", "tief", "sproede", "gletscher", "eis_alle", 9.6], ["frost", "nachfrost", "schockfrost", "gletscher", "eis_sek", 12.0], ["frost", "weitfrost", "laehmung", "kryo", "reichweite", 4.0 + hoehe],
		["heil", "dosis", "", "", "heilung", 16.0], ["heil", "puls", "", "", "abklingzeit", 1.4], ["heil", "hilfe", "", "", "erste_mal", 2.5],
		["heil", "dosis", "weitbereich", "", "reichweite", 4.5 + hoehe], ["heil", "puls", "instand", "", "reichweite", 3.0 + hoehe], ["heil", "dosis", "schutzpuls", "entzug", "entzug", 17.4],
		["funk", "sender", "", "", "feuer_faktor", 0.66], ["funk", "mast", "", "", "reichweite", 4.0 + hoehe], ["funk", "boden", "", "", "boden_faktor", 0.85],
		["funk", "sender", "verstaerker", "", "feuer_faktor", 0.56], ["funk", "boden", "verstaerker", "", "boden_faktor", 0.75], ["funk", "sender", "peilsender", "stoersender", "feuer_faktor", 1.0],
	]:
		_turm(z, str(r[0]), 4 if r[3] != "" else (3 if r[2] != "" else 2), str(r[2]), str(r[3]), str(r[1]))
		_gleich(_wert(z, str(r[4])), float(r[5]), "%s %s › %s › %s, %s" % [r[0], r[1], r[2], r[3], r[4]])
	# Jede Wahl wirkt auf jeder Stufe-3-Fähigkeit weiter: der Wert der Wahl unterscheidet sich immer vom reinen Grundpaket
	var leer := 0
	for art: String in Werte.TURM_STUFE_2_WAHL:
		for w2: String in Werte.TURM_STUFE_2_WAHL[art]:
			var schluessel := ""
			for n: String in Werte.TURM_STUFE_2_WAHL[art][w2]:
				if n == "erste_mal" or n.trim_suffix("_mal").trim_suffix("_plus") in ["schaden", "abklingzeit", "reichweite", "breite", "bremse_tempo", "bremse_sek", "heilung", "erste_mal", "feuer_faktor", "boden_faktor"]:
					schluessel = n if n == "erste_mal" else n.trim_suffix("_mal").trim_suffix("_plus")
					break
			for s3: String in Werte.turm_stufe_3(art):
				_turm(z, art, 3, s3, "", w2)
				var mit := float(k.turm_wert(z, schluessel, 0.0))
				var andere: String = (Werte.TURM_STUFE_2_WAHL[art] as Dictionary).keys().filter(func(x: String) -> bool: return x != w2)[0]
				k.turm_wahl2[z] = andere
				if is_equal_approx(mit, float(k.turm_wert(z, schluessel, 0.0))):
					leer += 1
					print("     ohne Wirkung: %s %s %s (%s)" % [art, w2, s3, schluessel])
	_pruefe(leer == 0, "alle 45 Kombinationen Stufe 2 × Stufe 3: die Wahl wirkt weiter")
	_raeumen()


func _stufe_2_speichern() -> void:
	var z := _platz()
	s.budget = 100000
	s.phase = s.Phase.BAU
	_turm(z, "frost", 1)
	_pruefe(not s.werte_turm_auf(z, "unsinn") and int(k.turm_stufe[z]) == 1, "unbekannte Stufe-2-Wahl wird abgelehnt")
	var vorher: int = s.budget
	_pruefe(s.werte_turm_auf(z, "nachfrost") and str(k.turm_wahl2.get(z, "")) == "nachfrost" and vorher - int(s.budget) == Werte.kosten_turm_stufen()[0], "Stufe 2 gekauft: Nachfrost, normaler Preis")
	_pruefe(s.werte_turm_auf(z, "laehmung") and str(k.turm_faehigkeit[z]) == "laehmung", "Stufe 3 gekauft: Frostlähmung")
	var stand: Dictionary = JSON.parse_string(JSON.stringify(Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt())))
	s._setze_stand(stand)
	_pruefe(str(k.turm_wahl2.get(z, "")) == "nachfrost" and str(k.turm_faehigkeit.get(z, "")) == "laehmung", "Zwischenstand: Wahl geht nicht verloren")
	_pruefe(not k.zaun_ziel.has(z), "Zwischenstand: leeres Zaunfeld bleibt leer")
	# Bauprotokoll (Phantom)
	var zellen := {}
	for a: Dictionary in [{"a": "bau", "typ": "turm", "art": "lanze", "x": 9, "y": 5}, {"a": "upgrade", "x": 9, "y": 5, "stufe": 2, "turm2": "breit"}, {"a": "upgrade", "x": 9, "y": 5, "stufe": 3, "faehigkeit": "thermo"}]:
		Phantom._wende_an(zellen, {}, a)
	var wall: Array = Phantom._stand(zellen, {})["waelle"][0]
	_pruefe(wall.size() == 14 and str(wall[13]) == "breit", "Phantom: Feld 14 trägt die Stufe-2-Wahl (%s)" % [wall])
	_raeumen()
	# Alter Stand ohne Feld 14: das feste Paket
	var y := _platz()
	_turm(y, "geschuetz", 2)
	s._setze_stand(JSON.parse_string(JSON.stringify(Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt()))))
	_pruefe(not k.turm_wahl2.has(y) and is_equal_approx(_wert(y, "schaden"), 22.0) and is_equal_approx(_wert(y, "abklingzeit"), 0.65) and is_equal_approx(_wert(y, "reichweite"), 4.0 + k.anhoehe_bonus(y)), "alter Stand ohne Wahl: 22 Schaden, 0,65 s, 4 Felder")
	k.turm_faehigkeit[y] = "schwer"
	k.turm_stufe[y] = 3
	_pruefe(is_equal_approx(_wert(y, "schaden"), 55.0) and is_equal_approx(_wert(y, "abklingzeit"), 1.1), "alter Stand, Schwere Munition: 55 alle 1,1 s")
	_raeumen()
	# Brakk-Mode und Befehl 24
	s.brakk_modus = true
	_pruefe(not s.stufe2_wahl_an("geschuetz") and not s.turm_pfade.an(), "Brakk-Mode: keine Wahl auf Stufe 2, keine neuen Regeln")
	_pruefe(Werte.turm_stufe_3("geschuetz").keys() == ["doppelschuss", "schwer"] and Werte.turm_stufe_3("funk").keys() == ["verstaerker", "peilsender"], "Brakk-Mode: nur die alten Stufe-3-Fähigkeiten")
	_turm(y, "frost", 1)
	_pruefe(s.werte_turm_auf(y, "") and not k.turm_wahl2.has(y) and is_equal_approx(_wert(y, "bremse_sek"), 2.4), "Brakk-Mode: Stufe 2 bleibt das feste Paket")
	s.brakk_modus = false
	_raeumen()


# ------------------------------------------------------------------ neue Stufe-3-Fähigkeiten

func _stufe_3_neu() -> void:
	var z := _platz()
	var p: TurmPfade = s.turm_pfade
	var von := k.mitte(z) + Vector2(0, -14)
	s.phase = s.Phase.KAMPF
	# Bresche: der 4. Treffer reißt auf
	_turm(z, "geschuetz", 3, "bresche", "", "kurz")
	var schild := _gegner(k.mitte(z) + Vector2(2.0 * Werte.ZELLE, -14), "schild")
	schild.daten = schild.daten.duplicate()   # die Tabelle selbst ist gesperrt
	schild.daten["panzerung"] = 6.0
	for i in 3:
		p.bresche(z, schild)
	_pruefe(schild.offen <= 0.0, "Bresche: nach drei Treffern noch zu")
	schild.blick = (von - schild.position).normalized()
	s.schuss_herkunft = von
	var vor := schild.leben
	schild.nimm_schaden(20.0)
	var zu := vor - schild.leben
	p.bresche(z, schild)
	vor = schild.leben
	schild.nimm_schaden(20.0)
	_pruefe(schild.offen > 0.0 and is_equal_approx(vor - schild.leben, 20.0) and zu < 14.0, "Bresche: offen trifft voll (%.1f statt %.1f)" % [vor - schild.leben, zu])
	var boss := _gegner(k.mitte(z) + Vector2(2.0 * Werte.ZELLE, 20), "hund")
	boss.elite = true
	boss.daten = boss.daten.duplicate()
	boss.daten["panzerung"] = 8.0
	p.reisse_auf(boss)
	vor = boss.leben
	boss.nimm_schaden(40.0)
	_pruefe(is_equal_approx(vor - boss.leben, 35.0), "Bresche: Elite verliert nur 3 Panzer (%.1f von 40)" % (vor - boss.leben))
	_raeumen()
	# Thermoschock
	_turm(z, "lanze", 3, "thermo", "", "dicht")
	var ziel := _gegner(k.mitte(z) + Vector2(2.0 * Werte.ZELLE, -14))
	var summen: Array[float] = []
	for zustand in 3:
		ziel.gefroren = 1.0 if zustand == 1 else 0.0
		ziel.eingefroren = 1.0 if zustand == 2 else 0.0
		vor = ziel.leben
		s.turmfeuer._lanzenstrahl(von, ziel.position, Color.WHITE, 20.0, 100.0, z)
		summen.append(vor - ziel.leben)
	_pruefe(absf(summen[0] - 100.0) < 0.5 and absf(summen[1] - 160.0) < 0.5 and absf(summen[2] - 250.0) < 0.5, "Thermoschock: 100 / gebremst 160 / gefroren 250 (%s)" % [summen])
	_pruefe(ziel.gefroren <= 0.0 and ziel.eingefroren <= 0.0, "Thermoschock verbraucht Bremse und Eis")
	_raeumen()
	# Frostlähmung
	_turm(z, "frost", 3, "laehmung", "", "nachfrost")
	var g := _gegner(k.mitte(z) + Vector2(Werte.ZELLE, -14))
	s.turmfeuer.abkling.clear()
	s.turmfeuer.tick(0.05)
	_pruefe(absf(g.gelaehmt - 3.6) < 0.01 and absf(g.gefroren - 3.6) < 0.01, "Frostlähmung hält so lange wie die Bremse (%.1f s)" % g.gelaehmt)
	var sani := _gegner(g.position + Vector2(20, 0), "sanitaeter" if Werte.GEGNER.has("sanitaeter") else "hund")
	sani.daten = sani.daten.duplicate()
	sani.daten["heilung"] = 10.0
	sani.rolle = "sani"
	g.leben = 100.0
	sani._abkling = 0.0
	sani._heile(200.0)
	var halb := g.leben - 100.0
	g.leben = 100.0
	g.gelaehmt = 0.0
	g._sani_topf = 1000.0
	sani._abkling = 0.0
	sani._heile(200.0)
	_pruefe(halb > 0.0 and absf(halb * 2.0 - (g.leben - 100.0)) < 0.1, "Frostlähmung: Heilung halbiert (%.1f statt %.1f)" % [halb, g.leben - 100.0])
	_raeumen()
	# Schutzpuls und Erste Hilfe
	_turm(z, "heil", 3, "schutzpuls", "", "dosis")
	var e := _truppe(z + Vector2i(1, 0))
	e._schutz_rest = 0.0
	s.turmfeuer.abkling.clear()
	s.turmfeuer.tick(0.05)
	_pruefe(is_equal_approx(e.puls_schild, 16.0), "Schutzpuls: volle Truppe bekommt 16 Schild (%.1f)" % e.puls_schild)
	for i in 3:
		s.turmfeuer.abkling.clear()
		s.turmfeuer.tick(0.05)
	_pruefe(is_equal_approx(e.puls_schild, 30.0), "Schutzpuls: höchstens 30 (%.1f)" % e.puls_schild)
	e.nimm_schaden(10.0)
	_pruefe(is_equal_approx(e.leben, e.max_leben) and is_equal_approx(e.puls_schild, 20.0), "Schutzpuls fängt den Treffer ab")
	s._kampf_sek += 5.0
	e.nimm_schaden(10.0)
	_pruefe(e.leben < e.max_leben, "Schutzpuls verfällt 4 s nach dem letzten Puls")
	_turm(z, "heil", 2, "", "", "hilfe")
	e.leben = e.max_leben * 0.2
	vor = e.leben
	s.turmfeuer.abkling.clear()
	s.turmfeuer.tick(0.05)
	_pruefe(is_equal_approx(e.leben - vor, 27.5), "Erste Hilfe: 27,5 statt 11 unter 40 %% (%.1f)" % (e.leben - vor))
	# Instandsetzung heilt beschädigte Türme
	_turm(z, "heil", 3, "instand", "", "dosis")
	var t2 := z + Vector2i(2, 0)
	_turm(t2, "geschuetz", 3, "schwer")
	k.turm_schaden[t2] = 20.0
	s.turmfeuer.abkling.clear()
	s.turmfeuer.tick(0.05)
	_pruefe(is_equal_approx(float(k.turm_schaden.get(t2, 0.0)), 4.0), "Instandsetzung heilt einen beschädigten Turm um 16 (Rest %.1f)" % float(k.turm_schaden.get(t2, 0.0)))
	_raeumen()
	# Bodenkanal und Einsatzfunk
	_turm(z, "funk", 3, "verstaerker", "", "boden")
	var boden := _truppe(z + Vector2i(1, 0))
	_pruefe(is_equal_approx(p.boden_faktor(boden), 0.75), "Bodenkanal mit Verstärker: Bodentruppe ×0,75")
	boden.position += Vector2(5.0 * Werte.ZELLE, 0)
	_pruefe(is_equal_approx(p.boden_faktor(boden), 1.0), "Bodenkanal endet am Umkreis")
	_turm(z, "funk", 3, "einsatz", "", "mast")
	var fz := z + Vector2i(0, 2)
	s.fabriken[fz] = {"timer": 0.0, "einheiten": [], "typ": "technogunner", "stufe": 0}
	boden.fabrik_zelle = fz
	boden.posten_zelle = z + Vector2i(1, 0)
	boden.zustand = Einheit.Zustand.AUF_POSTEN
	p.gefallen(boden)
	_pruefe(is_equal_approx(float(s.fabriken[fz]["timer"]), Werte.PRODUKTION_SEK - 2.0), "Einsatzfunk: Ersatz in 2 s")
	p.neue_truppe(s.fabriken[fz], boden)
	_pruefe(is_equal_approx(boden.eil, 2.0) and not s.fabriken[fz].has("einsatz"), "Einsatzfunk: der Ersatz läuft doppelt so schnell")
	s.fabriken.erase(fz)
	_raeumen()


# ------------------------------------------------------------------ Deckel

func _deckel() -> void:
	var z := _platz()
	var p: TurmPfade = s.turm_pfade
	var g := _gegner(k.mitte(z) + Vector2(2.0 * Werte.ZELLE, 0))
	var gross := _gegner(g.position + Vector2(10, 0))
	gross.elite = true
	var summe := 0.0
	var summe_gross := 0.0
	for i in 11:   # 5,5 s lang alle 0,5 s ein halbe Sekunde Stillstand
		summe += p.stillstand(g, 0.5)
		summe_gross += p.stillstand(gross, 0.5)
		s._kampf_sek += 0.5
	_pruefe(is_equal_approx(summe, 1.5) and is_equal_approx(summe_gross, 0.75), "Stillstand: 1,5 s in 6 s, Große 0,75 s (%.2f / %.2f)" % [summe, summe_gross])
	s._kampf_sek += 6.5
	_pruefe(is_equal_approx(p.stillstand(g, 0.5), 0.5), "Stillstand: nach 6 s wieder frei")
	g.eingefroren = 0.5
	_pruefe(is_equal_approx(p.stillstand(g, 0.3), 0.3) and float((g.still_konto as Array).back()[1]) == 0.5, "Stillstand: was nicht verlängert, kostet nichts")
	_raeumen()
	# Störsender: zwei Türme, derselbe Gegner nur einmal
	var z2 := z + Vector2i(1, 1)
	_turm(z, "funk", 4, "peilsender", "stoersender")
	_turm(z2, "funk", 4, "peilsender", "stoersender")
	g = _gegner(k.mitte(z) + Vector2(Werte.ZELLE, 0))
	m._stoersender(z, 0.05)
	_pruefe(g.rueckwaerts > 0.0, "Störsender wirkt")
	g.rueckwaerts = 0.0
	m._stoersender(z2, 0.05)
	_pruefe(g.rueckwaerts <= 0.0, "Störsender: zweiter Turm erst nach 9 s wieder")
	_raeumen()
	# Orbitallanze: zwei Türme, zwei Ziele
	_turm(z, "lanze", 4, "durchschlag", "orbital")
	_turm(z2, "lanze", 4, "durchschlag", "orbital")
	g = _gegner(k.mitte(z) + Vector2(Werte.ZELLE, 0))
	var h := _gegner(k.mitte(z) + Vector2(2.0 * Werte.ZELLE, 0))
	h.leben = 5.0e5
	m.orbital_takt = {z: 0.0, z2: 0.0}
	m._orbital(z, 0.05)
	m._orbital(z2, 0.05)
	_pruefe(m.schlaege.size() == 2 and m.schlaege[0]["g"] == g and m.schlaege[1]["g"] == h, "Orbitallanze: der zweite Schlag nimmt ein anderes Ziel")
	_raeumen()
	for i in 4:
		m.eis[Vector2i(i, 0)] = Vector2i(99, 99)
	_turm(z, "frost", 4, "sproede", "gletscher")
	g = _gegner(k.mitte(z) + Vector2(Werte.ZELLE, 0))
	m._gletscher(z, 0.05)
	_pruefe(m.eis.size() == 4, "Gletscher: höchstens 4 Blöcke auf der Karte")
	m.eis.clear()
	_raeumen()
