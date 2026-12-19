extends SceneTree
## 7.12. (Paul 7.12., Block S1): MG-Stellung von Sonde 7 mit Feuerstoß und Abkühlen.
##   1) Stoß- und Abkühlzeiten im Grund (6 s / 8 s), Langer Gurt (Stoß +50 %), Schnellwechsel (Abkühlen −40 %)
##   2) Technogunner: Stoß +2 s · vorzeitiges Ende ohne Ziel kühlt anteilig ab (mindestens 1 s)
##   3) Kühlkreislauf: Nester bis 1,5 Felder kühlen 30 % schneller ab (weiter weg nicht)
##   4) Besatzung: Grundpaket/Kaliber auf die Nest-Schüsse, Scharfschütze +1 Reichweite und zähestes Ziel,
##      Plasmawerfer-Entladung am Stoßende, Rhythmus jeder 4. Schuss doppelt
##   5) Nachschub: Sonde 7 bekommt keine Gratis-Stellung, Brakk weiter 1; Brakk-Mode und Phantom-Angriff: alter Pfad
## Die Zeitmessung ruft MgStellung.tick/feuer selbst auf (Sandbox in der Bauphase, das Spiel tickt dann nicht mit).
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/mgstosstest.gd

const DT := 0.05

var fehler := 0
var bot: BotApi
var schritt := "start"
var _z := Karte.KEINE


func _initialize() -> void:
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
			schritt = "warte"
		"warte":
			if bot.bereit():
				_alles()
				Werte.setze_anfuehrer("brakk")
				print("TEST MGSTOSS %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


# ------------------------------------------------------------------ Aufbau

func _platz() -> Vector2i:
	var k: Karte = bot.spiel.karte
	for y in range(1, 4):
		for x in range(Werte.ZONE_SPALTEN + 5, Werte.SPALTEN - 5):
			var gut := true
			for dy in range(0, 6):
				for dx in range(-3, 4):
					gut = gut and k.in_karte(Vector2i(x + dx, y + dy)) and k.ist_frei(Vector2i(x + dx, y + dy))
			if gut:
				return Vector2i(x, y)
	return Karte.KEINE


func _nest(z: Vector2i, wahl: Array = []) -> void:
	var k: Karte = bot.spiel.karte
	k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.STELLUNG
	if wahl.is_empty():
		k.mg_stufe.erase(z)
		k.mg_wahl.erase(z)
	else:
		k.mg_stufe[z] = wahl.size()
		k.mg_wahl[z] = wahl.duplicate()


func _besatzung(z: Vector2i, truppe: String, stufe: int = 0, wahl2: String = "") -> Einheit:
	var s: Node = bot.spiel
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, s.karte, truppe, z + Vector2i(3, 0), stufe, "", wahl2)
	e.posten_zelle = z
	e.position = s.karte.mitte(z)
	e._punkte.clear()
	e.zustand = Einheit.Zustand.AUF_POSTEN
	s.karte.posten[z] = e
	s.einheiten.append(e)
	return e


func _gegner(zelle: Vector2i, leben: float = 1.0e7) -> Gegner:
	var s: Node = bot.spiel
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, s.karte, "hund", 20.0, zelle, 0)
	g.position = s.karte.mitte(zelle)
	g.max_leben = leben
	g.leben = leben
	s.gegner.append(g)
	return g


func _raeumen() -> void:
	var s: Node = bot.spiel
	for x: Variant in s.gegner.duplicate():
		s.gegner_entfernt(x)
	for x: Variant in s.einheiten.duplicate():
		if x is Einheit and not x is Kommandant:
			s.einheiten.erase(x)
			(x as Node).queue_free()
	var k: Karte = s.karte
	for z: Vector2i in k.posten.keys():
		k.posten.erase(z)
	var mg: MgStellung = s.mg_stellung
	mg.stoss.clear()
	mg.ladung.clear()
	var sw: StufenV2 = s.stufenwerk
	sw.turm_zaehler.clear()
	sw.zaehler = {}


## Das Nest feuert `sek` lang auf `ziel` (null = kein Ziel). Rückgabe: Liste der Phasenwechsel [[Zeit, Phase], …].
var _uhr := 0.0
var _abkling := 0.0

func _laufen(z: Vector2i, e: Einheit, ziel: Gegner, sek: float) -> Array:
	var mg: MgStellung = bot.spiel.mg_stellung
	var wechsel: Array = []
	var alt := int(mg._st(z)["phase"])
	var t := 0.0
	while t < sek - 0.001:
		mg.tick(DT)
		_abkling -= DT
		if ziel != null and is_instance_valid(ziel) and _abkling <= 0.0:
			var p := mg.feuer(e, ziel, z)
			if p > 0.0:
				_abkling = p
		t += DT
		_uhr += DT
		var ph := int(mg._st(z)["phase"])
		if ph != alt:
			wechsel.append([_uhr, ph, alt])   # ein Nest mit Ziel geht im selben Schritt von „bereit“ gleich in den Stoß
			alt = ph
	return wechsel


## Zeit vom Stoßbeginn bis zum Abkühlen und vom Abkühlen bis „bereit“.
func _zeiten(z: Vector2i, e: Einheit, ziel: Gegner, gesamt: float) -> Array:
	_uhr = 0.0
	_abkling = 0.0
	var w := _laufen(z, e, ziel, gesamt)
	var t_stoss := -1.0
	var t_kuehl := -1.0
	var t_bereit := -1.0
	for x: Array in w:
		if int(x[1]) == MgStellung.STOSS and t_stoss < 0.0:
			t_stoss = float(x[0])
		elif int(x[1]) == MgStellung.KUEHL and t_kuehl < 0.0:
			t_kuehl = float(x[0])
		elif int(x[2]) == MgStellung.KUEHL and t_kuehl >= 0.0 and t_bereit < 0.0:
			t_bereit = float(x[0])
	return [t_kuehl - t_stoss, t_bereit - t_kuehl]


func _nah(a: float, b: float, toleranz: float = 0.11) -> bool:
	return absf(a - b) <= toleranz


# ------------------------------------------------------------------ Prüfungen

func _alles() -> void:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	var mg: MgStellung = s.mg_stellung

	# 5) Nachschub (zuerst, solange die Sandbox mit B2 läuft)
	_pruefe(Werte.NACHSCHUB_STELLUNGEN == 1, "B2: Nachschub 1 Stellung je Bauphase (Modellwert)")
	Werte.setze_anfuehrer("brakk")
	_pruefe(Werte.nachschub_stellungen() == 1, "Brakk: weiter 1 Gratis-Stellung")
	s.welle = 3
	var vorher: int = s.freie_stellungen
	s._nachschub()
	_pruefe(int(s.freie_stellungen) == vorher + 1, "Brakk: _nachschub gibt 1 Stellung (%d → %d)" % [vorher, s.freie_stellungen])
	Werte.setze_anfuehrer("sonde7")
	_pruefe(Werte.nachschub_stellungen() == 0, "Sonde 7: keine Gratis-Stellung")
	vorher = s.freie_stellungen
	s._nachschub()
	_pruefe(int(s.freie_stellungen) == vorher, "Sonde 7: _nachschub gibt keine Stellung (%d → %d)" % [vorher, s.freie_stellungen])
	_pruefe(Werte.kosten_stellung() == Werte.KOSTEN_MG_STELLUNG, "Sonde 7: MG-Stellung kostet %d" % Werte.KOSTEN_MG_STELLUNG)
	_pruefe(BrakkFortschritt.FREIE_STELLUNGEN == 1, "Brakk-Mode: eigene Regel unverändert (1 Stellung)")

	# Modus-Weiche: nur Normalspiel/Sandbox/Phantom-Verteidigung
	_pruefe(mg.stoss_an(), "Sonde 7 im Normalspiel: Stoß-Modus an")
	s.brakk_modus = true
	_pruefe(not mg.stoss_an(), "Brakk-Mode (auch mit Sonde 7): Stoß-Modus aus")
	s.brakk_modus = false
	s.phantom_modus = "angriff"
	_pruefe(not mg.stoss_an(), "Phantom-Angriff: Stoß-Modus aus")
	s.phantom_modus = ""
	var alt := Werte.mg_werte(1, ["takt"])
	_pruefe(_nah(float(alt["abklingzeit"]), 0.55 / 1.5, 0.001) and _nah(float(alt["schaden"]), 9.0, 0.001) and not alt.has("stoss_sek"),
		"alter Pfad: Takt wie bisher (0,37 s, 9 Schaden)")
	_pruefe(Werte.mg_ausbau(0)["takt"]["name"] == "Takt" and Werte.mg_ausbau(0, true)["takt"]["name"] == "Langer Gurt", "Namen: alt „Takt“, neu „Langer Gurt“")
	var neu := Werte.mg_werte(1, ["takt"], true)
	_pruefe(_nah(float(neu["abklingzeit"]), 0.24, 0.001) and _nah(float(neu["schaden"]), 9.0, 0.001), "Stoß-Modus: Takt 0,24 s, 9 Schaden, kein Takt-Bonus")

	_z = _platz()
	_pruefe(_z != Karte.KEINE, "freier Platz für das Nest %s" % [_z])
	if _z == Karte.KEINE:
		return
	var ziel_zelle := _z + Vector2i(0, 2)

	# 1) Grund, Langer Gurt, Schnellwechsel (Besatzung ohne Stoß-Bonus: Scharfschütze Stufe 0)
	for fall: Array in [[[], 6.0, 8.0, "Grund"], [["takt"], 9.0, 8.0, "Langer Gurt"], [["wucht"], 6.0, 4.8, "Schnellwechsel"]]:
		_raeumen()
		_nest(_z, fall[0])
		var e := _besatzung(_z, "scharfschuetze")
		var g := _gegner(ziel_zelle)
		var t := _zeiten(_z, e, g, float(fall[1]) + float(fall[2]) + 1.0)
		_pruefe(_nah(float(t[0]), float(fall[1])), "%s: Stoß %.2f s (soll %.1f)" % [fall[3], t[0], fall[1]])
		_pruefe(_nah(float(t[1]), float(fall[2])), "%s: Abkühlen %.2f s (soll %.1f)" % [fall[3], t[1], fall[2]])

	# 2) Technogunner +2 s
	_raeumen()
	_nest(_z)
	var tg := _besatzung(_z, "technogunner")
	var tz := _zeiten(_z, tg, _gegner(ziel_zelle), 17.0)
	_pruefe(_nah(float(tz[0]), 8.0), "Technogunner: Stoß %.2f s (soll 8)" % tz[0])
	_pruefe(_nah(float(tz[1]), 8.0), "Technogunner: Abkühlen %.2f s (soll 8)" % tz[1])

	# 2b) vorzeitiges Ende: 3 s Feuer, dann kein Ziel → Ende nach 1 s, Abkühlen 3/6 × 8 = 4 s
	_raeumen()
	_nest(_z)
	var sc := _besatzung(_z, "scharfschuetze")
	var g2 := _gegner(ziel_zelle)
	_uhr = 0.0
	_abkling = 0.0
	_laufen(_z, sc, g2, 3.0)
	var st: Dictionary = mg._st(_z)
	var kontakt := float(st["kontakt"])
	var w2 := _laufen(_z, sc, null, 6.0)
	var ende := -1.0
	var bereit := -1.0
	for x: Array in w2:
		if int(x[1]) == MgStellung.KUEHL and ende < 0.0:
			ende = float(x[0])
		elif int(x[1]) == MgStellung.BEREIT and bereit < 0.0:
			bereit = float(x[0])
	_pruefe(_nah(ende, kontakt + 1.0), "ohne Ziel: Stoß endet 1 s nach dem letzten Ziel (%.2f s, letzter Kontakt %.2f s)" % [ende, kontakt])
	_pruefe(_nah(bereit - ende, kontakt / 6.0 * 8.0, 0.15), "ohne Ziel: anteilig abgekühlt %.2f s (soll %.2f)" % [bereit - ende, kontakt / 6.0 * 8.0])
	# … und mindestens 1 s
	_raeumen()
	_nest(_z)
	var sc2 := _besatzung(_z, "scharfschuetze")
	_uhr = 0.0
	_abkling = 0.0
	_laufen(_z, sc2, _gegner(ziel_zelle), 0.1)
	for x: Variant in s.gegner.duplicate():
		s.gegner_entfernt(x)
	var w3 := _laufen(_z, sc2, null, 4.0)
	var e3 := -1.0
	var b3 := -1.0
	for x: Array in w3:
		if int(x[1]) == MgStellung.KUEHL and e3 < 0.0:
			e3 = float(x[0])
		elif int(x[1]) == MgStellung.BEREIT and b3 < 0.0:
			b3 = float(x[0])
	_pruefe(_nah(b3 - e3, 1.0), "kurzer Stoß: Abkühlen mindestens 1 s (%.2f s)" % [b3 - e3])

	# 3) Kühlkreislauf
	_raeumen()
	_nest(_z)
	var nachbar := _z + Vector2i(1, 0)
	_nest(nachbar, ["takt", "lafette", "kuehlkreislauf"])
	_pruefe(_nah(mg.kuehl_tempo(_z), 1.3, 0.001), "Kühlkreislauf daneben: kühlt 30 %% schneller (%.2f)" % mg.kuehl_tempo(_z))
	_pruefe(_nah(mg.kuehl_tempo(nachbar), 1.3, 0.001), "Kühlkreislauf selbst: kühlt 30 % schneller")
	var ke := _besatzung(_z, "scharfschuetze")
	var kt := _zeiten(_z, ke, _gegner(ziel_zelle), 13.5)
	_pruefe(_nah(float(kt[1]), 8.0 / 1.3, 0.12), "Kühlkreislauf: Abkühlen %.2f s (soll %.2f)" % [kt[1], 8.0 / 1.3])
	k.ausbau.erase(nachbar)
	k.mg_stufe.erase(nachbar)
	k.mg_wahl.erase(nachbar)
	k.setze(nachbar, Karte.FREI)
	var weit := _z + Vector2i(2, 0)
	_nest(weit, ["takt", "lafette", "kuehlkreislauf"])
	_pruefe(_nah(mg.kuehl_tempo(_z), 1.0, 0.001), "Kühlkreislauf 2 Felder weit: kein Bonus")
	k.ausbau.erase(weit)
	k.mg_stufe.erase(weit)
	k.mg_wahl.erase(weit)
	k.setze(weit, Karte.FREI)

	# 4) Besatzung
	_raeumen()
	_nest(_z)
	var kal := _besatzung(_z, "technogunner", 2, "kaliber")
	var m := mg.besatzung_mod(kal)
	_pruefe(_nah(float(m["schaden"]), 1.1 * Werte.KALIBER_SCHADEN, 0.001), "Kaliber + Grundpaket: Nest-Schaden ×%.2f (soll ×1,54)" % m["schaden"])
	var nest_ziel := _gegner(ziel_zelle)
	nest_ziel.daten = nest_ziel.daten.duplicate()
	nest_ziel.daten["panzerung"] = 0.0
	var l0 := nest_ziel.leben
	_uhr = 0.0
	_abkling = 0.0
	_laufen(_z, kal, nest_ziel, DT)
	_pruefe(_nah(l0 - nest_ziel.leben, 9.0 * 1.1 * Werte.KALIBER_SCHADEN, 0.05), "Kaliber: erster Nest-Schuss macht %.2f (soll %.2f)" % [l0 - nest_ziel.leben, 9.0 * 1.1 * Werte.KALIBER_SCHADEN])
	_raeumen()
	_nest(_z)
	var sch := _besatzung(_z, "scharfschuetze")
	_pruefe(_nah(mg.reichweite(_z), float(Werte.MG_NEST["reichweite"]) + 1.0 + k.anhoehe_bonus(_z) + (Werte.WACHPOSTEN_BONUS if k.ist_wachposten(_z) else 0.0), 0.001),
		"Scharfschütze: Nest-Reichweite +1 (%.1f)" % mg.reichweite(_z))
	var schwach := _gegner(ziel_zelle, 100.0)
	var zaeh := _gegner(ziel_zelle + Vector2i(1, 0), 5000.0)
	var gewaehlt := mg.nest_ziel(sch, _z, mg.reichweite(_z) * Werte.ZELLE, schwach)
	_pruefe(gewaehlt == zaeh, "Scharfschütze: wählt im Stoß das Ziel mit dem höchsten Maximalleben")
	_raeumen()
	_nest(_z)
	var pw := _besatzung(_z, "plasmawerfer")
	var haupt := _gegner(ziel_zelle)
	var neben := _gegner(ziel_zelle + Vector2i(1, 0))
	_uhr = 0.0
	_abkling = 0.0
	_laufen(_z, pw, haupt, 0.5)
	var vor_neben := neben.leben
	for x: Variant in [haupt]:
		s.gegner.erase(x)
	_laufen(_z, pw, null, 2.0)
	_pruefe(vor_neben - neben.leben >= 9.0 * float(Werte.MG_BESATZUNG["plasma_mal"]) * 0.5, "Plasmawerfer: Entladung am Stoßende trifft daneben (%.1f Schaden)" % (vor_neben - neben.leben))
	haupt.queue_free()
	_raeumen()
	_nest(_z)
	var rh := _besatzung(_z, "scharfschuetze", 2, "rhythmus")
	_uhr = 0.0
	_abkling = 0.0
	_laufen(_z, rh, _gegner(ziel_zelle), 0.24 * 8 + 0.01)
	var sw: StufenV2 = s.stufenwerk
	_pruefe(int(sw.zaehler.get("rhythmus", 0.0)) >= 2, "Rhythmus: jeder 4. Nest-Schuss doppelt (%d×)" % int(sw.zaehler.get("rhythmus", 0.0)))
	var text: Array = mg.nest_text(_z)
	_pruefe(text.size() == 4, "Nest-Menü: vier Zeilen (%s)" % " | ".join(PackedStringArray(text)))
	# Rundenstart: wieder bereit
	_laufen(_z, rh, null, 0.05)
	s.welle = int(s.welle) + 1
	mg.tick(DT)
	_pruefe(int(mg._st(_z)["phase"]) == MgStellung.BEREIT, "Rundenstart: Nest wieder bereit")
	_raeumen()
	_nestbild()
	_raeumen()


## Nestbild: je Ausbaustand ein eigener Ausschnitt, die Besatzung ist die unveränderte Grundfigur ihrer Art
## (auch mit Ausbau), das Geschütz wendet sich zum Ziel, im Brakk-Modus gibt es kein Nest.
func _nestbild() -> void:
	var s: Node = bot.spiel
	_nest(_z)
	s._turmbilder_abgleichen()
	var b := s._mg_bilder.get(_z) as MgBild
	_pruefe(b != null, "Nestbild: MgBild außerhalb des Brakk-Modus")
	if b == null:
		return
	b._process(0.0)
	_pruefe(b._figur == null, "Nestbild: leeres Nest ohne Figur")
	var staende := {}
	for w1: String in ["", "takt", "wucht"]:
		for w2: String in ["", "streuung", "lafette"]:
			if w1 == "" and w2 != "":
				continue
			for w3: String in [""] + ((Werte.MG_SONDER["%s+%s" % [w1, w2]] as Dictionary).keys() if w2 != "" else []):
				var wahl := [w1, w2, w3].filter(func(x: String) -> bool: return x != "")
				_pruefe(MgBild.STAENDE.has(MgBild.stand(wahl)), "Nestbild: Stand %s im Blatt" % str(wahl))
				_nest(_z, wahl)
				b._process(0.0)
				staende[b._vorn.region_rect.position] = true
	_pruefe(staende.size() == 15, "Nestbild: 15 verschiedene Ausbaustände (%d)" % staende.size())
	for t: String in ["technogunner", "scharfschuetze", "plasmawerfer"]:
		_raeumen()
		_besatzung(_z, t, 2)
		b._process(0.0)
		var d: Dictionary = Werte.grafik_daten(Werte.EINHEITEN[t])
		_pruefe(b._figur != null and b._figur.texture == load(str(d["blatt"])) and is_equal_approx(b._figur.scale.x, float(d["massstab"])),
			"Nestbild: %s steht als Grundfigur in Spielgröße darin" % t)
	b.schaut(100.0)
	b._process(0.0)
	var rechts := b.muendung().x - b.global_position.x
	b.schaut(-100.0)
	b._process(0.0)
	_pruefe(rechts > 0.0 and b.muendung().x < b.global_position.x and b._figur.flip_h, "Nestbild: Geschütz und Truppe wenden sich zum Ziel")
	s.brakk_modus = true
	s._turmbilder_abgleichen()
	_pruefe(s._mg_bilder.is_empty(), "Nestbild: im Brakk-Modus steht kein Nest")
	s.brakk_modus = false
