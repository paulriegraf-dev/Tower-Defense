extends SceneTree
## 06.12. (Paul, Patch-Liste P1 + P2): Turmleben je Ausbau und Besatzung, die ihre Wirkungen auf den Turm überträgt.
##   1) P1: Turmleben gegen Myr-Drohnen je Stufe (×1 / 1,5 / 2,5 / 3,5), mit Besatzung ×1,15
##   2) P2: jede Truppe × Stufe-2-Karte × Turm (3 × 4 × 3 = 36): Modifikatoren (A/B/C) und die Wirkung im Turmfeuer
##      – je Fall feuert der Turm einige Angriffe auf stehende Gegner, die Zähler/Zustände müssen wie in der Tabelle
##      (Werte.BESATZUNG_KARTE_TURM) greifen bzw. ausbleiben
##   3) Die Besatzung selbst schießt nicht mehr
##   4) Feuerleitung und Späher für den Turm im Turm: Stellungen bis 2 Felder (Ziel, Takt, Frost-Bonus, Klarsicht)
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/besatzungtest.gd -- [nur=<Teil>]

const TURM_ARTEN: Array[String] = ["geschuetz", "frost", "lanze"]

var fehler := 0
var nur := ""
var bot: BotApi
var schritt := "start"
var _t := Karte.KEINE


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


func _process(_delta: float) -> bool:
	match schritt:
		"start":
			var leer: Array[String] = []
			Werte.stufen_vorgabe = Werte.stufen_liste("alle")
			Werte.stufen_vorgabe_gesetzt = true
			var skript: GDScript = load("res://scripts/main.gd")
			skript.set("naechster_start", "sandbox")
			OS.set_environment("TD_KARTE_NAME", "paulland")
			Werte.setze_anfuehrer("brakk")
			Werte.herausforderung = ""
			Zufall.gewuenscht = 4242
			var s: Node = load("res://main.tscn").instantiate()
			root.add_child(s)
			bot = BotApi.new(s)
			leer.clear()
			schritt = "warte"
		"warte":
			if bot.bereit():
				_alles()
				print("TEST BESATZUNG %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


# ------------------------------------------------------------------ Aufbau

## Ein freies Feld mit viel Platz nach unten (Gegner stehen unter dem Turm, Kaliber braucht Raum).
func _platz() -> Vector2i:
	var k: Karte = bot.spiel.karte
	for y in range(1, 4):
		for x in range(Werte.ZONE_SPALTEN + 5, Werte.SPALTEN - 5):
			var gut := true
			for dy in range(0, 8):
				for dx in range(-3, 4):
					gut = gut and k.in_karte(Vector2i(x + dx, y + dy)) and k.ist_frei(Vector2i(x + dx, y + dy))
			if gut:
				return Vector2i(x, y)
	return Karte.KEINE


func _setze_turm(art: String, stufe: int = 1) -> void:
	var k: Karte = bot.spiel.karte
	k.ausbau[_t] = Karte.TURM
	k.turm_art[_t] = art
	k.turm_stufe[_t] = stufe
	k.turm_faehigkeit.erase(_t)
	k.turm_schaden.erase(_t)
	var fake: Array[Vector2i] = []
	for i in int(Werte.TURMARTEN[art]["nachbarn"]):
		fake.append(Vector2i(-50 - i, -50))   # Stützen nur zum Zählen (turm_aktiv)
	k.stuetzen[_t] = fake


func _gegner(typ: String, zelle: Vector2i, versatz: Vector2 = Vector2.ZERO) -> Gegner:
	var s: Node = bot.spiel
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, s.karte, typ, 20.0, zelle, 0)
	g.position = s.karte.mitte(zelle) + versatz
	g.max_leben = 1.0e7
	g.leben = 1.0e7
	s.gegner.append(g)
	return g


func _besatzung(truppe: String, wahl2: String) -> Einheit:
	var s: Node = bot.spiel
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, s.karte, truppe, _t + Vector2i(3, 0), 3, "besatzung", wahl2)
	e.posten_zelle = _t
	e.position = s.karte.mitte(_t)
	e._punkte.clear()
	e.zustand = Einheit.Zustand.IM_TURM
	s.einheiten.append(e)
	s.stufenwerk.belege_turm(_t, e)
	return e


func _raeumen() -> void:
	var s: Node = bot.spiel
	for x: Variant in s.gegner.duplicate():
		s.gegner_entfernt(x)
	for x: Variant in s.einheiten.duplicate():
		if x is Einheit and not x is Kommandant:
			s.einheiten.erase(x)
			(x as Node).queue_free()
	var sw: StufenV2 = s.stufenwerk
	sw.tuerme.clear()
	sw.turm_zaehler.clear()
	sw.turm_sf.clear()
	sw.turm_ziele.clear()
	sw.pfuetzen.clear()
	sw.zaehler = {}
	s.turmfeuer.abkling.erase(_t)
	s.turmfeuer.nachschuss.erase(_t)


## Turmfeuer für `sek` Spielsekunden laufen lassen (Gegner stehen still).
func _feuern(sek: float) -> void:
	var dt := 0.05
	var t := 0.0
	while t < sek:
		bot.spiel.turmfeuer.tick(dt)
		bot.spiel.stufenwerk.tick(dt)
		for g: Gegner in bot.spiel.gegner:
			if is_instance_valid(g):
				StufenV2.gegner_tick(g, dt)   # Sperren, Panzer, Ionen laufen ab wie im Spiel
		t += dt


# ------------------------------------------------------------------ Prüfungen

func _alles() -> void:
	var s: Node = bot.spiel
	var sw: StufenV2 = s.stufenwerk
	var k: Karte = s.karte
	_pruefe(Werte.stufen_aktiv(), "Sandbox mit Stufen v2")
	_t = _platz()
	_pruefe(_t != Karte.KEINE, "freier Platz für den Turm %s" % [_t])
	if _t == Karte.KEINE:
		return
	k.setze(_t, Karte.WALL)

	# 1) P1 – Turmleben je Stufe
	if nur == "" or "p1".contains(nur):
		for stufe in range(1, 5):
			_setze_turm("geschuetz", stufe)
			var soll := float(Werte.TURM["leben"]) * float(Werte.TURM_LEBEN_STUFE[stufe - 1]) * _zusatz()
			_pruefe(is_equal_approx(k.turm_leben(_t), soll), "P1: Stufe %d hält %.0f Drohnenschaden aus (soll %.0f)" % [stufe, k.turm_leben(_t), soll])
			k.schade_turm(_t, soll - 1.0)
			var steht := not k.turm_lahm(_t)
			k.schade_turm(_t, 1.001)   # krumme Werte (Zuschläge): Rundungsrest abdecken
			_pruefe(steht and k.turm_lahm(_t), "P1: Stufe %d fällt erst beim vollen Wert" % stufe)
			k.turm_schaden.erase(_t)
		_setze_turm("geschuetz", 3)
		_besatzung("technogunner", "sperrfeuer")
		_pruefe(is_equal_approx(k.turm_leben(_t), 90.0 * 2.5 * 1.15 * _zusatz()), "P1+P2: Stufe 3 mit Besatzung %.1f (soll 258,8 × Stützen/Runde)" % k.turm_leben(_t))
		_raeumen()

	# 2) P2 – 36 Fälle
	for truppe: String in Werte.STUFEN_TRUPPEN:
		for wahl2: String in Werte.STUFE_2_WAHL[truppe]:
			if Werte.stufe_3_sperre(wahl2, "besatzung") != "":
				continue   # Rückstoßdüse steigt in keinen Turm
			for art: String in TURM_ARTEN:
				var name := "%s %s @ %s" % [truppe, wahl2, art]
				if nur != "" and not name.contains(nur):
					continue
				_fall(truppe, wahl2, art, name)

	# 3) Die Besatzung schießt nicht selbst
	if nur == "" or "selbst".contains(nur):
		_setze_turm("geschuetz")
		var e := _besatzung("technogunner", "panzerknacker")
		_gegner("hund", _t + Vector2i(0, 2))
		sw.zaehler = {}
		for i in 30:
			e._physics_process(1.0 / 60.0)
		_pruefe(float(sw.zaehler.get("besatzung_schuss", 0.0)) == 0.0 and e._ausstehend.is_empty() and e.visier == null, "Die Besatzung schießt nicht selbst")
		_raeumen()

	# 4) Verbund-Karten im Turm: Stellungen in der Nähe
	if nur == "" or "verbund".contains(nur):
		_verbund()

	# Tabellen vollständig
	var voll := true
	for truppe: String in Werte.STUFEN_TRUPPEN:
		for wahl2: String in Werte.STUFE_2_WAHL[truppe]:
			if Werte.stufe_3_sperre(wahl2, "besatzung") != "":
				continue   # Rückstoßdüse steigt in keinen Turm
			for art: String in TURM_ARTEN:
				voll = voll and (Werte.BESATZUNG_KARTE_TURM.get(wahl2, {}) as Dictionary).has(art)
		for art: String in TURM_ARTEN:
			voll = voll and (Werte.BESATZUNG_TRUPPE_TURM.get(truppe, {}) as Dictionary).has(art)
	_pruefe(voll, "Texttabellen A und B decken alle 33 Fälle")


func _fall(truppe: String, wahl2: String, art: String, name: String) -> void:
	var s: Node = bot.spiel
	var sw: StufenV2 = s.stufenwerk
	var k: Karte = s.karte
	_raeumen()
	_setze_turm(art)
	var e := _besatzung(truppe, wahl2)
	var m: Dictionary = sw.turm_mod(_t)
	if m.is_empty():
		_pruefe(false, "%s: keine Modifikatoren" % name)
		return
	var frost := art == "frost"
	# --- A + C + B: Modifikatoren
	var soll_weite := 0.0
	var soll_pause := 1.0
	var soll_schaden := Werte.BESATZUNG_SCHADEN
	match truppe:
		"technogunner":
			soll_pause = 1.0 / Werte.BESATZUNG_TECHNO_TAKT
		"scharfschuetze":
			soll_weite = Werte.BESATZUNG_SCHARF_FROST if frost else Werte.BESATZUNG_SCHARF_REICHWEITE
	match wahl2:
		"lafette": soll_weite += Werte.LAFETTE_REICHWEITE
		"spaeher": soll_weite += Werte.SPAEHER_REICHWEITE
		"spaeher_turm":
			if frost:
				soll_weite += Werte.BESATZUNG_SPAEHER_TURM_FROST
		"kaliber":
			if not frost:
				soll_schaden *= Werte.KALIBER_SCHADEN
		"ueberladung":
			soll_pause *= Werte.UEBERLADUNG_PAUSE
			if not frost:
				soll_schaden *= Werte.UEBERLADUNG_SCHADEN
	var mods_ok := is_equal_approx(float(m["reichweite"]), soll_weite) and is_equal_approx(float(m["pause"]), soll_pause) and is_equal_approx(float(m["schaden"]), soll_schaden)
	if wahl2 == "spaeher_turm" and not frost:
		mods_ok = mods_ok and float(m["weite_min"]) > float(k.turm_wert(_t, "reichweite"))
	if truppe == "plasmawerfer":
		mods_ok = mods_ok and (float(m["splash"]) > 0.0 if art == "geschuetz" else true) and (float(m["breite"]) > 0.0 if art == "lanze" else true) and (float(m["frostbrand"]) > 0.0 if frost else true)
	if frost and wahl2 == "ueberladung":
		mods_ok = mods_ok and is_equal_approx(float(m["bremse_tempo"]), Werte.BESATZUNG_UEBERLADUNG_FROST_TEMPO)
	# --- Gegner unter dem Turm: ein gepanzerter vorn, ein Hund knapp daneben (Fläche), einer dahinter (Linie)
	var haupt := _gegner("schild", _t + Vector2i(0, 2))
	var neben := _gegner("hund", _t + Vector2i(0, 2), Vector2(10, 4))
	var hinten := _gegner("hund", _t + Vector2i(0, 3))
	var start_pos := haupt.position
	var abk := float(k.turm_wert(_t, "abklingzeit")) * float(m["pause"]) / float(s.turm_takt(_t))
	_feuern(abk * 6.0 + 0.3)
	var z: Dictionary = sw.zaehler
	var angriffe := int(z.get("besatzung_turmangriff", 0.0))
	# --- Erwartung je Zelle
	var wirkt := true
	var was := ""
	match wahl2:
		"panzerknacker":
			wirkt = float(haupt.v2z.get("panzer", 0.0)) > 0.0
			was = "Panzer −%s" % haupt.v2z.get("panzer", 0.0)
		"sperrfeuer":
			wirkt = float(z.get("sperrfeuer", 0.0)) > 0.0
			if frost:
				wirkt = wirkt and haupt.frost_tempo < float(k.turm_wert(_t, "bremse_tempo")) - 0.01
			was = "Sperrfeuer %d, Tempo %.2f" % [int(z.get("sperrfeuer", 0.0)), haupt.frost_tempo]
		"lafette":
			wirkt = float(z.get("niederhalten", 0.0)) > 0.0 if not frost else float(z.get("niederhalten", 0.0)) == 0.0
			was = "Niederhalten %d" % int(z.get("niederhalten", 0.0))
		"feuerleitung":
			wirkt = is_equal_approx(sw.takt(_t), Werte.FEUERLEITUNG_TAKT)
			was = "Takt %.2f" % sw.takt(_t)
		"rhythmus":
			wirkt = float(z.get("rhythmus", 0.0)) > 0.0
			was = "Rhythmus %d" % int(z.get("rhythmus", 0.0))
		"kaliber":
			wirkt = float(z.get("kaliber_stoss", 0.0)) > 0.0 if not frost else float(z.get("kaliber_stoss", 0.0)) == 0.0
			was = "Rückstoß %d (%.0f px)" % [int(z.get("kaliber_stoss", 0.0)), haupt.position.distance_to(start_pos)]
		"spaeher":
			wirkt = float(z.get("betaeubung", 0.0)) > 0.0
			was = "Betäubung %d" % int(z.get("betaeubung", 0.0))
		"spaeher_turm":
			wirkt = sw.besatzung_weite(e) > float(k.turm_wert(_t, "reichweite")) * Werte.ZELLE
			was = "Reichweite %.1f" % (sw.besatzung_weite(e) / Werte.ZELLE)
		"ueberladung":
			wirkt = haupt.frost_tempo <= Werte.BESATZUNG_UEBERLADUNG_FROST_TEMPO + 0.001 if frost else true
			was = "Tempo %.2f" % haupt.frost_tempo if frost else "Schaden ×%.2f" % float(m["schaden"])
		"ionisierung":
			wirkt = float(z.get("ionisierung", 0.0)) > 0.0
			was = "Ionisierung %d" % int(z.get("ionisierung", 0.0))
		"plasmaleitung":
			sw.turm_treffer(_t, art, haupt.position, 10.0)   # frische Pfütze (die aus dem Feuer können schon abgelaufen sein)
			if art == "lanze":
				sw.lanzen_linie(_t, k.mitte(_t), haupt.position, 10.0)
			var gross := not sw.pfuetzen.is_empty() and is_equal_approx(float((sw.pfuetzen[-1] as Dictionary).get("radius", 0.0)), Werte.BESATZUNG_PFUETZE_RADIUS) \
				and is_equal_approx(float((sw.pfuetzen[-1] as Dictionary)["rest"]), Werte.BESATZUNG_PFUETZE_SEK)
			wirkt = float(z.get("pfuetze", 0.0)) > 0.0 and gross
			was = "Pfützen %d (groß: %s)" % [int(z.get("pfuetze", 0.0)), gross]
	# Grundprägung, die im Feuer sichtbar sein muss
	var a_ok := true
	var a_was := ""
	if truppe == "plasmawerfer":
		match art:
			"geschuetz":
				a_ok = float(z.get("besatzung_streifen", 0.0)) > 0.0
				a_was = "Streifen %d" % int(z.get("besatzung_streifen", 0.0))
			"frost":
				a_ok = float(z.get("frostbrand", 0.0)) > 0.0
				a_was = "Frostbrand %d" % int(z.get("frostbrand", 0.0))
			"lanze":
				a_ok = hinten.leben < hinten.max_leben and neben.leben < neben.max_leben
				a_was = "breiter Strahl"
	var schaden_ok := float(z.get("besatzung_schaden", 0.0)) > 0.0 if (not frost or truppe == "plasmawerfer") else true
	var gruen := mods_ok and wirkt and a_ok and schaden_ok and angriffe >= 4
	_pruefe(gruen, "%s: %d Angriffe | %s%s | Besatzungsschaden %.0f%s" % [name, angriffe, was, (" · " + a_was) if a_was != "" else "",
		float(z.get("besatzung_schaden", 0.0)), "" if mods_ok else "  <-- Modifikatoren %s" % str(m)])


func _verbund() -> void:
	var s: Node = bot.spiel
	var sw: StufenV2 = s.stufenwerk
	var k: Karte = s.karte
	var nah := _t + Vector2i(2, 1)
	var fern := _t + Vector2i(4, 0)
	# Feuerleitung im Geschützturm
	_raeumen()
	_setze_turm("geschuetz")
	_besatzung("technogunner", "feuerleitung")
	var g := _gegner("hund", _t + Vector2i(1, 2))
	sw.turm_ziele[_t] = g
	_pruefe(is_equal_approx(sw.leit_takt(nah), 1.0 / Werte.FEUERLEITUNG_TAKT) and is_equal_approx(sw.leit_takt(fern), 1.0), "Feuerleitung im Turm: Stellungen bis 2 Felder feuern 15 % schneller, weiter weg nicht")
	_pruefe(sw.leitziel(nah, k.mitte(nah), 5.0 * Werte.ZELLE) == g and sw.leitziel(fern, k.mitte(fern), 5.0 * Werte.ZELLE) == null, "Feuerleitung im Turm: Stellungen daneben übernehmen sein Ziel")
	# Feuerleitung im Frostturm: Gebremste nehmen mehr von Stellungen daneben, kein Ziel zum Übernehmen
	_raeumen()
	_setze_turm("frost")
	_besatzung("technogunner", "feuerleitung")
	var schuetze := Einheit.new()
	s.figuren.add_child(schuetze)
	schuetze.start(s, k, "scharfschuetze", nah, 2, "", "rhythmus")
	schuetze.zustand = Einheit.Zustand.AUF_POSTEN
	schuetze.posten_zelle = nah
	s.einheiten.append(schuetze)
	var langsam := _gegner("hund", _t + Vector2i(1, 2))
	langsam.gefroren = 2.0
	sw.beginne(schuetze)
	var f := sw.faktor(langsam)
	sw.beende()
	_pruefe(is_equal_approx(f, Werte.FEUERLEITUNG_FROST), "Feuerleitung im Frostturm: Gebremste nehmen 20 %% mehr von Stellungen daneben (×%.2f)" % f)
	sw.turm_ziele[_t] = langsam
	_pruefe(sw.leitziel(nah, k.mitte(nah), 5.0 * Werte.ZELLE) == null, "Feuerleitung im Frostturm: kein Ziel zum Übernehmen")
	# Späher für den Turm: Stellungen daneben sehen durch Rauch
	_raeumen()
	_setze_turm("lanze")
	_besatzung("scharfschuetze", "spaeher_turm")
	_pruefe(s.peilung(nah) and not s.peilung(fern), "Späher für den Turm im Turm: Stellungen bis 2 Felder sehen durch Rauch")
	# Turmmenü
	var text: Array = sw.turm_text(_t)
	_pruefe(text.size() == 4 and str(text[0]).contains("Scharfschütze"), "Turmmenü: Besatzung in vier Zeilen (%s)" % " | ".join(PackedStringArray(text)))
	_raeumen()
	_pruefe(sw.turm_text(_t).is_empty(), "Turmmenü: ohne Besatzung keine Zeilen")


## Turmleben-Zuschläge außerhalb der Stufen: je Stütze (gedeckelt) und je Runde.
func _zusatz() -> float:
	var k: Karte = bot.spiel.karte
	var n: int = (k.stuetzen.get(_t, []) as Array).size()
	return (1.0 + minf(Werte.TURM_STUETZE_MAX, Werte.TURM_STUETZE_LEBEN * n)) * (1.0 + Werte.TURM_LEBEN_JE_RUNDE * maxi(0, int(bot.spiel.welle) - 1))
