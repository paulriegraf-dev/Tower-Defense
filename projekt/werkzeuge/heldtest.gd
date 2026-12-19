extends SceneTree
## Helden im Normalmodus: Steuerung, Stufen, Aura, Meister-Karten, Speichern, Emblem und Menü.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/heldtest.gd
##
## Klick-Laufbefehl, WASD bleibt bei der Kamera, [C] wählt, Fähigkeiten erst ab ihrer Stufe, Zielmodus bricht ab, Aura
## nur im Radius, Preis fürs Ausbilden, EXP-Kurve, Meisterwahl (jede Karte jedes Helden einmal im Kampf ausgelöst),
## Speichern und Laden, Paul-R nur nach dem Halten, Tod und Rückkehr.
## Am Ende „TEST HELD OK“ oder die Fehler. Schreibt Zwischenstand (user://) – eigenen Benutzerordner nehmen.

var bot: BotApi = null
var fehler: Array[String] = []
var _laeuft := false


func _initialize() -> void:
	BrakkTutorial.erzwingen = false


func _process(_delta: float) -> bool:
	if not _laeuft:
		_laeuft = true
		_alles()
	return false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func s() -> Node:
	return bot.spiel


func k() -> Kommandant:
	return s().kommandant


func warte(bilder: int) -> void:
	for i in bilder:
		await process_frame


func _starte(anfuehrer: String) -> void:
	if bot != null:
		root.remove_child(bot.spiel)
		bot.spiel.queue_free()
		await warte(2)
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer(anfuehrer)
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var n: Node = load("res://main.tscn").instantiate()
	root.add_child(n)
	bot = BotApi.new(n)
	await warte(8)
	s()._hud.pause_aus()
	while s().welle < 3:
		s()._naechste_bauphase()
	s().budget = 5000
	if Profil.hat_erfolg("aufgestellt"):
		Profil._d["erfolge"].erase("aufgestellt")
	pruefe(s().baue(_frei(), Karte.KOMMANDANT, false) and k() != null and k().stufen != null and k().kit != null, "%s: Held mit Stufen und Kit" % anfuehrer)
	pruefe(Profil.hat_erfolg("aufgestellt") == (anfuehrer == "brakk"), "%s: Erfolg „aufgestellt“ nur bei Brakk" % anfuehrer)
	await warte(2)


func _frei(ab_x := 0) -> Vector2i:
	var karte: Karte = s().karte
	for x in range(maxi(ab_x, Werte.ZONE_SPALTEN + 2), Werte.SPALTEN - 4):
		for y in range(3, Werte.ZEILEN - 3):
			var z := Vector2i(x, y)
			var ok := true
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					ok = ok and karte.ist_begehbar(z + Vector2i(dx, dy)) and karte.inhalt(z + Vector2i(dx, dy)) == Karte.FREI
			if ok:
				return z
	return Karte.KEINE


func _rechts() -> bool:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	return s().held_steuerung.eingabe(e)


func _taste(code: Key, gedrueckt := true) -> bool:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = gedrueckt
	return s().held_steuerung.eingabe(e)


func _gegner(typ: String, p: Vector2, leben := 0.0) -> Gegner:
	if not s()._welle.has("leben_faktor"):
		s()._welle["leben_faktor"] = 1.0
	var g: Gegner = s()._neuer_gegner(typ, s().karte.zelle_bei(p), 0)
	g.position = p
	if leben > 0.0:
		g.max_leben = leben
		g.leben = leben
	return g


func _truppe(p: Vector2) -> Einheit:
	var e := Einheit.new()
	s().figuren.add_child(e)
	e.start(s(), s().karte, "technogunner", s().karte.zelle_bei(p), 0, "", "")
	e.position = p
	e._schutz_rest = 0.0
	s().einheiten.append(e)
	return e


func _welle_an() -> void:
	if s().phase == 0:
		s().starte_welle(true)
	s()._spawn_in = 1.0e9
	s()._wurf_schlange = []


func _raeume() -> void:
	for g in s().gegner.duplicate():
		s().gegner_entfernt(g)


func _alles() -> void:
	_kurve()
	var teil := OS.get_environment("TEIL")   # TEIL=brakk|sonde7|irrtuermer|paul: nur dieser Held (gleichzeitige Läufe)
	if teil in ["", "brakk"]:
		await _starte("brakk")
		await _steuerung()
		_stufen()
		await _aura_brakk()
		await _tod()
	for held: String in ["brakk", "sonde7", "irrtuermer", "paul"]:
		if not teil in ["", held]:
			continue
		for wahl in 2:
			await _starte(held)
			await _meister(held, wahl)
	if teil in ["", "paul"]:
		await _paul_r()
	print("TEST HELD OK" if fehler.is_empty() else "TEST HELD FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


# ------------------------------------------------------------ EXP-Kurve (gerechnet)

func _kurve() -> void:
	var ab := _stufe_je_runde(3, true)
	var ohne := _stufe_je_runde(3)
	print("     Stufe zu Beginn der Runde (Kauf in Runde 3): ", ab, "\n     ohne einen Kill: ", ohne)
	pruefe(range(8, 21).all(func(r: int) -> bool: return ab[r] - ohne[r] in [0, 1]) and ab[20] > ohne[20], "EXP: aktiv gespielt höchstens eine Stufe voraus")
	pruefe(ab[6] == 3 and ab[10] == 5 and ab[14] == 7, "EXP: Stufe 3 in Runde 6, 5 in Runde 10, 7 in Runde 14")
	pruefe(ab[18] < 10 and ab[20] == 10, "EXP: Stufe 10 erst in Runde 19–20")
	var bedarf: Array = Werte.HELD_STUFEN["exp"]
	pruefe(range(1, bedarf.size()).all(func(i: int) -> bool: return bedarf[i] > bedarf[i - 1]), "EXP: jede Stufe kostet mehr als die vorige")
	pruefe(_stufe_je_runde(9, true)[20] < 10, "EXP: spät gekauft holt nicht alles auf (Kauf in Runde 9 → Stufe %d)" % _stufe_je_runde(9, true)[20])
	var st := HeldStufen.new("brakk")
	for i in 500:
		st.kill(10, false)
	pruefe(is_equal_approx(st.kill_bonus, HeldStufen.runden_exp(10) * 0.15), "EXP: Kills geben je Runde höchstens 15 %% dazu (%.1f)" % st.kill_bonus)
	var alt := HeldStufen.new("brakk")
	alt.lade({"figur": "brakk", "stufe": 5, "exp": 37.0})
	pruefe(alt.stufe == 5 and is_equal_approx(alt.exp, alt.bedarf() * 0.5), "alter Spielstand: Stufe bleibt, EXP anteilig umgerechnet (%.1f)" % alt.exp)
	var neu := HeldStufen.new("brakk")
	neu.lade(alt.speichern())
	pruefe(is_equal_approx(neu.exp, alt.exp), "neuer Spielstand: EXP unverändert")


## Stufe zu Beginn jeder Runde, wenn der Held in der Bauphase von Runde `kauf` kommt.
func _stufe_je_runde(kauf: int, aktiv := false) -> Dictionary:
	var st := HeldStufen.new("brakk")
	var aus := {}
	for r in range(kauf, 21):
		aus[r] = st.stufe
		st.gib(HeldStufen.runden_exp(r) * (1.0 + (float(Werte.HELD_STUFEN["kill_hoechst"]) if aktiv else 0.0)))
	return aus


# ------------------------------------------------------------ Steuerung

func _steuerung() -> void:
	var st: HeldSteuerung = s().held_steuerung
	var karte: Karte = s().karte
	var fuss: Vector2 = s().welt_zu_bild(k().position + Vector2(0, 22))
	var feld: float = absf(s().welt_zu_bild(k().position + Vector2(Werte.ZELLE, 22)).x - fuss.x)
	var daneben := fuss + Vector2(feld * 0.7, -feld * 0.45)
	pruefe(st.ueber_held(fuss) and st.ueber_held(daneben) and not st.ueber_held(fuss + Vector2(feld * 1.5, 0)), "Klickfeld: Füße und knapp daneben treffen ihn, weiter weg nicht")
	st.waehle()
	pruefe(st.ueber_held(fuss + Vector2(0, -feld * 0.5)) and not st.ueber_held(daneben), "gewählt: knapp daneben ist wieder Boden")
	s()._waehle_aus(Vector2(-9999, -9999), Karte.KEINE)
	pruefe(not st.gewaehlt() and _taste(KEY_C) and st.gewaehlt(), "[C] wählt den Helden")
	# Rechtsklick wählt ihn ab, im Zielmodus bricht er zuerst nur das Zielen ab; der Klick läuft weiter (Abriss bleibt)
	st.zielt = "q"
	pruefe(_rechts() and st.zielt == "" and st.gewaehlt(), "Rechtsklick im Zielmodus: nur das Zielen endet")
	pruefe(not _rechts() and not st.gewaehlt(), "Rechtsklick: Held abgewählt, der Klick wirkt weiter")
	st.waehle()
	# Pausen laufen nur in der Welle und gelten über das Rundenende hinaus
	var kit := k().kit
	kit.q_rest = 10.0
	kit.weiter(1.0)
	var in_bauphase := kit.q_rest
	s().phase = 1
	kit.weiter(1.0)
	s().phase = 0
	kit.neue_runde()
	pruefe(is_equal_approx(in_bauphase, 10.0) and is_equal_approx(kit.q_rest, 9.0), "Pause steht in der Bauphase (%.1f), läuft in der Welle und bleibt am Rundenende (%.1f)" % [in_bauphase, kit.q_rest])
	var pausen: Array = k().stand()["pausen"]
	pruefe(is_equal_approx(float(pausen[0]), 9.0), "Pause steht im Spielstand")
	kit.q_rest = 0.0
	pruefe(s().wasd_kamera() and not s().kommandant_steuerbar(), "WASD bleibt bei der Kamera, auch wenn er gewählt ist")
	var vorher := k().position
	var ziel := karte.zelle_bei(vorher) + Vector2i(2, 0)
	if not karte.ist_begehbar(ziel):
		ziel = karte.zelle_bei(vorher) + Vector2i(-2, 0)
	st.befehle_lauf(karte.mitte(ziel))
	pruefe(k().marsch, "Laufbefehl angenommen")
	for i in 400:
		await physics_frame
		if not k().marsch:
			break
	pruefe(karte.zelle_bei(k().position) == ziel, "steht am Ziel %s (ist %s)" % [ziel, karte.zelle_bei(k().position)])
	pruefe(karte.zelle_bei(k().anker) == ziel, "Posten = letzter Laufbefehl")
	# Erdwall: hinlaufen und hochklettern, dann wieder herunter
	var wall := karte.zelle_bei(vorher)
	karte.setze(wall, Karte.WALL)
	var unten := k().reichweite_jetzt()
	st.befehle_lauf(karte.mitte(wall))
	for i in 400:
		await physics_frame
		if k().oben:
			break
	pruefe(k().oben and k().posten_zelle == wall, "Klick auf den Erdwall: steht oben")
	pruefe(is_equal_approx(k().reichweite_jetzt(), unten + float(k().daten["wall_bonus"])), "oben mehr Reichweite")
	st.befehle_lauf(karte.mitte(ziel))
	for i in 400:
		await physics_frame
		if not k().marsch:
			break
	pruefe(not k().oben and karte.zelle_bei(k().position) == ziel, "und wieder herunter")
	karte.entferne(wall)
	await _fuehren(ziel)
	# Emblem und Menü
	await warte(3)
	var hud: Node = s()._hud
	pruefe(hud.held_emblem.visible, "Emblem sichtbar")
	var figur: Vector2 = s().welt_zu_bild(k().position + Vector2(0, 8))
	for i in 2:
		_zeiger(figur)
		_links(true, figur)
		await warte(2)
		_links(false, figur)
		await warte(2)
	pruefe(st.gewaehlt() and not hud.held_menue.visible, "Klick auf die Figur wählt nur, das Menü bleibt zu")
	st.oeffne_menue()
	await warte(2)
	pruefe(hud.held_menue.visible and _taste(KEY_ESCAPE), "Heldenmenü auf, [Esc] schließt es")
	await warte(2)
	pruefe(not hud.held_menue.visible, "Heldenmenü zu")


func _zeiger(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	p = root.get_final_transform() * p
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _links(an: bool, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = an
	p = root.get_final_transform() * p
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Gedrückt halten: Er folgt der Maus von Feld zu Feld, beim Loslassen ist Schluss.
func _fuehren(von: Vector2i) -> void:
	var st: HeldSteuerung = s().held_steuerung
	if not st.gewaehlt():
		st.waehle()
	var karte: Karte = s().karte
	var weg: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(0, 2), Vector2i(-2, 2)]:
		if karte.ist_begehbar(von + d):
			weg.append(von + d)
	var erst: Vector2 = s().welt_zu_bild(karte.mitte(weg[0]))
	_zeiger(erst)
	_links(true, erst)
	for z in weg:
		_zeiger(s().welt_zu_bild(karte.mitte(z)))
		for i in 40:   # echte Zeit: Schwelle und Takt zählen in ms
			await process_frame
			OS.delay_msec(8)
		pruefe(st._fuehrt and karte.zelle_bei(k().anker) == z, "führen: Ziel folgt der Maus nach %s (ist %s)" % [z, karte.zelle_bei(k().anker)])
	_links(false, s().welt_zu_bild(karte.mitte(weg[-1])))
	var anker := k().anker
	_zeiger(erst + Vector2(200, 0))
	for i in 400:
		await physics_frame
		if not k().marsch:
			break
	pruefe(not st._fuehrt and k().anker == anker and karte.zelle_bei(k().position) == weg[-1], "losgelassen: er bleibt am letzten Ziel")


## Der Doppelgänger läuft neben ihm her, schaut beim Laufen wie er und steht danach schräg hinter ihm.
func _doppel_blick(kit: FigurBrakk) -> void:
	_raeume()
	k().gefallen = false
	for links: bool in [false, true]:
		var gleich := 0
		var schritte := 0
		k()._sprite.flip_h = links
		k().anker = k().position
		for i in 90:
			k().position.x += -0.8 if links else 0.8   # langsam, damit er in der Karte bleibt
			kit._doppel_weiter(1.0 / 60.0)
			schritte += 1
			gleich += int(kit.doppel.bild.flip_h == links and kit.doppel.bild._reihe in [Figur.LAUFEN, Figur.ANGRIFF])
		var hinten: bool = (kit.doppel.position.x > k().position.x) == links
		pruefe(gleich >= schritte - 1 and hinten, "doppelgaenger: läuft und schaut wie Brakk nach %s (%d von %d), steht hinter ihm: %s" % ["links" if links else "rechts", gleich, schritte, hinten])


# ------------------------------------------------------------ Stufen

func _stufen() -> void:
	var st := k().stufen
	_welle_an()
	st.setze(1)
	k().stufe_anwenden()
	var grund := float(Werte.KOMMANDANT["leben"])
	pruefe(k().kit.gesperrt("q").contains("3") and k().kit.gesperrt("r").contains("7") and not st.offen("aura"), "Stufe 1: Q, E, Aura, R gesperrt, Meldung nennt die Stufe")
	pruefe(is_equal_approx(s().held_aura.radius(), 0.0) or not s().held_aura.wirkt(k().position, ""), "Stufe 1: keine Aura")
	st.setze(3)
	pruefe(k().kit.gesperrt("q") == "" and k().kit.gesperrt("e") == "" and k().kit.gesperrt("r") != "", "Stufe 3: Q und E frei")
	st.setze(7)
	pruefe(k().kit.gesperrt("r") == "" and st.offen("aura"), "Stufe 7: R und Aura frei")
	pruefe(is_equal_approx(st.schaden_faktor(), 1.2 * 1.48) and is_equal_approx(st.leben_faktor(), 1.48), "Stufe 7: Schaden ×1,78, Leben ×1,48")
	k().stufe_anwenden()
	pruefe(is_equal_approx(k().max_leben, grund * 1.48), "Leben = Grundwert × Stufe (%.0f)" % k().max_leben)
	# Zielmodus: Taste zielt, Esc bricht ab, nichts verbraucht
	var h: HeldSteuerung = s().held_steuerung
	_taste(KEY_E)
	pruefe(h.zielt == "e" and _taste(KEY_ESCAPE) and h.zielt == "" and k().kit.e_rest == 0.0, "E zielt, [Esc] bricht ab ohne Kosten")
	# Ausbilden
	st.setze(2)
	var voll := st.preis()
	st.exp = st.bedarf() * 0.5
	var halb := st.preis()
	pruefe(voll == int(Werte.HELD_STUFEN["gold"][1]) and halb < voll and halb >= voll * 0.45, "Ausbilden: %d, mit halber EXP %d" % [voll, halb])
	s().budget = halb - 1
	pruefe(k().ausbilden() != "" and st.stufe == 2, "Ausbilden ohne Geld: abgelehnt")
	s().budget = halb
	pruefe(k().ausbilden() == "" and st.stufe == 3 and int(s().budget) == 0 and st.exp == 0.0, "Ausbilden bezahlt, Stufe 3")
	s().budget = 5000
	# ein eigener Kill gibt einen kleinen festen Bonus, egal wie viel Schaden nötig war
	var exp_vor := st.exp
	var g := _gegner("hund", k().position + Vector2(60, 0))
	s().schadensquelle = k().kit.quelle
	g.nimm_schaden(9999.0)
	pruefe(is_equal_approx(st.exp - exp_vor, float(Werte.HELD_STUFEN["kill_exp"])) and st.stufe == 3, "EXP: ein Kill gibt %.2f, egal wie viel Schaden" % (st.exp - exp_vor))
	_raeume()


# ------------------------------------------------------------ Aura

func _aura_brakk() -> void:
	k().stufen.setze(5)
	var a: HeldAura = s().held_aura
	var drin := _truppe(k().position + Vector2(Werte.ZELLE, 0))
	var weit := _truppe(k().position + Vector2((a.radius() if a.radius() > 20.0 else a.radius() * Werte.ZELLE) + 80.0, 0))
	pruefe(is_equal_approx(a.truppen_tempo(drin), 1.15) and is_equal_approx(a.truppen_tempo(weit), 1.0), "Aura Kommando wirkt nur im Radius")
	k().stufen.setze(4)
	pruefe(is_equal_approx(a.truppen_tempo(drin), 1.0), "unter Stufe 5 keine Aura")
	for e in [drin, weit]:
		s().einheiten.erase(e)
		e.queue_free()
	await warte(1)


# ------------------------------------------------------------ Tod und Rückkehr

func _tod() -> void:
	var st := k().stufen
	st.setze(4)
	k().nimm_schaden(99999.0)
	pruefe(k().gefallen and k().kit.gesperrt("q") != "", "gefallen, Fähigkeiten gesperrt")
	var exp := st.exp
	await warte(5)
	pruefe(k().visible, "Sterbeanimation ist zu sehen")
	await warte(200)   # das Spiel läuft langsamer als echte Zeit
	pruefe(not k()._sprite.visible, "danach nur noch die Holo-Marke (Sprite %s, Marke %s, Tempo %s, Pause %s)" % [k()._sprite.visible, k()._marke, Engine.time_scale, paused])
	_raeume()
	s()._naechste_bauphase()
	pruefe(not k().gefallen and k()._sprite.visible and st.exp == exp, "nächste Bauphase: zurück, ohne EXP für die Runde")
	await warte(90)
	pruefe(k().leben == k().max_leben, "volle Leben")


# ------------------------------------------------------------ Meister

func _meister(held: String, wahl: int) -> void:
	var st := k().stufen
	for stufe: int in [[1, 0], [2, 1], [3, 1], [4, 2], [6, 3], [8, 4], [9, 5], [10, 6]].map(func(x: Array) -> int: return x[0] * 10 + x[1]):
		st.setze(1)
		st.setze(stufe / 10)
		pruefe(st.karten_offen() == stufe % 10, "%s: Stufe %d gibt %d Karten frei" % [held, stufe / 10, st.karten_offen()])
	st.setze(5)
	pruefe(not st.waehle("e", str(st.karten("e")[wahl]["id"])), "%s: Karte für E erst ab Stufe 6" % held)
	st.setze(10)
	k().stufe_anwenden()
	await warte(2)
	var menue: Control = s()._hud.held_menue
	pruefe(st.karten_offen() == 6 and not menue.visible, "%s: sechs freie Karten drängen nicht" % held)
	s().held_steuerung.oeffne_menue()
	await warte(2)
	pruefe(menue.visible and not menue.wahl, "%s: Emblem zeigt die Übersicht, auch mit freien Karten" % held)
	menue.schliesse()
	st.setze(4)
	s().budget = 9000
	pruefe(st.karten_offen() == 2 and k().ausbilden() == "" and st.stufe == 5 and st.karten_offen() == 2, "%s: Ausbilden geht mit freien Karten" % held)
	st.setze(10)
	k().stufe_anwenden()
	for p: String in HeldStufen.KARTEN_PLAETZE:
		var id := str(st.karten(p)[wahl]["id"])
		pruefe(k().waehle_meister(p, id) and st.hat(id), "%s: Karte %s" % [held, id])
	pruefe(not st.waehle("n", str(st.karten("n")[1 - wahl]["id"])), "%s: Wahl ist endgültig" % held)
	# Speichern und laden
	var d: Dictionary = JSON.parse_string(JSON.stringify(k().stand()))
	st.setze(1)
	k().lade_stand(d)
	pruefe(st.stufe == 10 and st.meister.size() == 6 and st.hat(str(st.karten("r")[wahl]["id"])), "%s: Stufe und Karten nach dem Laden" % held)
	# alles einmal im Kampf auslösen; Fehler meldet Godot als SCRIPT ERROR
	var karte: Karte = s().karte
	var z := karte.zelle_bei(k().position)
	s().budget = 9000
	var tz := z + Vector2i(2, 2)
	var pz := Karte.KEINE
	if held == "irrtuermer":
		pz = _frei(z.x + 3)
		bot.wunschturm(pz, "pliplop")
		tz = _frei(pz.x + 3)
		bot.wunschturm(tz, "pliplop")
		bot.wunschturm(tz + Vector2i(2, 0), "pliplop")
	else:
		karte.setze(z + Vector2i(1, 2), Karte.WALL)
	for i in 3:
		_truppe(k().position + Vector2(-40 + i * 40, 50))
	if held == "paul" and wahl == 1:
		_gold_start()
	_welle_an()
	for i in 8:
		_gegner("hund" if i % 2 == 0 else "schwarm", k().position + Vector2(90 + i * 14, -30 + i * 8), 4000.0)
	var vor := _summe()
	k().unverwundbar = 60.0
	await _laufen(40)
	for t: String in ["q", "e", "r"]:
		var punkt := k().position + Vector2(110, 0)
		if held == "irrtuermer" and t == "q":
			punkt = karte.mitte(pz)
			k().position = karte.mitte(pz) + Vector2(0, 70)
		if held == "brakk" and t == "r":
			punkt = karte.mitte(_frei(z.x + 2))
		if held == "paul" and t == "r":
			if wahl == 0:
				s().leben -= 1
		var text := k().kit.taste(t, punkt)
		if k().kit.wartet_auf_klick():
			text = k().kit.klick(_frei(pz.x + 5))
		print("     %s %s: „%s“" % [held, t, text])
		await _laufen(50)
	for g in s().gegner.duplicate():
		if is_instance_valid(g) and not g._tot and g.position.distance_to(k().position) < 150.0:
			g.nimm_schaden(999999.0)
			break
	for e in s().einheiten.duplicate():
		if is_instance_valid(e) and not (e is Kommandant):
			e.nimm_schaden(99999.0)
			break
	await _laufen(220)
	pruefe(_summe() < vor, "%s: Schaden gemacht (%.0f)" % [held, vor - _summe()])
	_raeume()
	await _meisterstueck(str(st.karten("finale")[wahl]["id"]))
	_raeume()


func _gold_start() -> void:
	var kit: FigurPaul = k().kit
	kit.starte_goldene_runde()
	pruefe(kit.gold_welle == s().welle, "goldene_runde: für Runde %d gestartet" % s().welle)


## Jedes Meisterstück: Wirkt es so, wie es auf der Karte steht?
func _meisterstueck(id: String) -> void:
	var aura: HeldAura = s().held_aura
	var fern := s().karte.mitte(Vector2i(Werte.SPALTEN - 3, 2)) as Vector2
	var ort := k().position
	match id:
		"doppelgaenger":
			var kit: FigurBrakk = k().kit
			await _laufen(5)
			pruefe(is_instance_valid(kit.doppel), "doppelgaenger: steht neben Brakk")
			var a := _gegner("hund", ort + Vector2(80, 0), 4000.0)
			var b := _gegner("hund", ort + Vector2(60, 40), 4000.0)
			k()._sprite.flip_h = b.position.x < kit.doppel.position.x   # er schießt in Brakks Blickrichtung
			kit._doppel_schuss(a)
			pruefe(b.leben < 4000.0 and a.leben == 4000.0, "doppelgaenger: schießt auf ein eigenes Ziel (%.1f)" % (4000.0 - b.leben))
			kit.saeulen.clear()
			kit.e_rest = 0.0
			kit.taste("e", ort + Vector2(110, 0))
			pruefe(kit.saeulen.any(func(x: Dictionary) -> bool: return x["mal"] == 0.3), "doppelgaenger: eigene Lichtsäule mit 30 %% Kraft (%d Säulen)" % kit.saeulen.size())
			k().unverwundbar = 0.0
			k().nimm_schaden(99999.0)
			pruefe(kit.doppel == null, "doppelgaenger: geht mit Brakk")
			await _doppel_blick(kit)
		"oberbefehl":
			var e := _truppe(fern)
			pruefe(aura.wirkt(fern, "brakk") and aura.truppen_tempo(e) > 1.0, "oberbefehl: Truppe am anderen Ende hat Tempo ×%.2f" % aura.truppen_tempo(e))
			pruefe(not aura.wirkt(fern, "sonde7"), "oberbefehl: nur Brakks Aura")
		"feuersturm":
			var kit: FigurSonde = k().kit
			kit.schweben_rest = 0.0
			var langsam := kit.takt_faktor()
			kit.schweben_rest = 1.0
			pruefe(langsam == 1.0 and kit.takt_faktor() == 2.0, "feuersturm: doppelt so schnell im Schweben")
			var e := _truppe(fern)
			e.leben = 5.0
			kit._einschlag(fern, 60.0, 10.0)
			pruefe(e.leben > 5.0, "feuersturm: Granate heilt (%.0f)" % e.leben)
		"schutzengel":
			var kit: FigurSonde = k().kit
			aura._engel = -1
			aura._gefallene.clear()
			var f: Vector2i = s().karte.zelle_bei(fern)
			s().fabriken[f] = {"typ": "technogunner", "einheiten": [], "stufe": 0}
			for i in 3:
				var e := _truppe(fern)
				e.fabrik_zelle = f
				e.nimm_schaden(99999.0)
			var n: int = s().einheiten.size()
			kit._heilpuls()
			pruefe(s().einheiten.size() == n + 3, "schutzengel: 3 Gefallene stehen wieder auf (%d)" % (s().einheiten.size() - n))
			var e2: Einheit = s().einheiten[-1]
			pruefe(e2.leben == e2.max_leben, "schutzengel: mit vollem Leben")
			e2._schutz_rest = 0.0
			e2.nimm_schaden(99999.0)
			kit._heilpuls()
			pruefe(s().einheiten.size() == n + 2, "schutzengel: nur einmal je Runde")
			s().fabriken.erase(f)
		"plop_armee":
			var kit: FigurIrrtuermer = k().kit
			await _laufen(200)   # ein rollender PliPlop kommt an
			pruefe(kit.pliplops().size() > 0 and kit._zwillinge.size() == kit.pliplops().size(), "plop_armee: %d Zwillinge für %d PliPlops" % [kit._zwillinge.size(), kit.pliplops().size()])
			var z: Vector2i = kit.pliplops()[0]
			var g := _gegner("hund", s().karte.mitte(z) + Vector2(70, 0), 4000.0)
			var zw: HeldZwilling = kit._zwillinge[z]
			zw._abkling = 0.0
			zw.weiter(0.01, 0.5)
			pruefe(g.leben < 4000.0, "plop_armee: Zwilling trifft (%.1f)" % (4000.0 - g.leben))
		"ueberlast":
			var kit: FigurIrrtuermer = k().kit
			await _laufen(200)
			var tuerme: Array = []
			for z: Vector2i in s().karte.ausbau:
				for z2: Vector2i in s().karte.ausbau:
					if z2 == z + Vector2i(2, 0):
						tuerme.append(z)   # die beiden, die nebeneinander stehen
			k().position = s().karte.mitte(tuerme[0]) + Vector2(0, 70)
			kit.ueber.clear()
			kit.q_rest = 0.0
			kit.taste("q", s().karte.mitte(tuerme[0]))
			var nah := 0
			for z: Vector2i in s().karte.ausbau:
				if s().karte.ausbau[z] == Karte.TURM and (z == tuerme[0] or aura.wirkt(s().karte.mitte(z))):
					nah += 1
			pruefe(nah > 1 and kit.ueber.size() == nah, "ueberlast: %d von %d Türmen überladen" % [kit.ueber.size(), nah])
		"jackpot":
			var kit: FigurPaul = k().kit
			var a := _gegner("hund", ort + Vector2(80, 0), 4000.0)
			var b := _gegner("hund", ort + Vector2(120, 0), 4000.0)
			kit._jackpot = 0
			for i in 9:
				kit.schuss(a)
			pruefe(b.leben == 4000.0, "jackpot: 9 Münzen ohne Knall")
			kit.schuss(a)
			pruefe(b.leben < 4000.0, "jackpot: die 10. trifft den Nachbarn (%.0f)" % (4000.0 - b.leben))
		"goldene_runde":
			var kit: FigurPaul = k().kit
			var g := _gegner("hund", fern, 100.0)
			pruefe(aura.beute(g, 10) == 30, "goldene_runde: 10 Beute werden %d" % aura.beute(g, 10))
			var d := k().stand()
			kit.gold_welle = 0
			k().lade_stand(d)
			pruefe(kit.gold_welle == s().welle, "goldene_runde: steht im Spielstand")
			s().welle += 1
			pruefe(aura.gold_mal() == 1 and kit.starte_goldene_runde() == "", "goldene_runde: danach normal und kein zweites Mal")
			s().welle -= 1


func _laufen(n: int) -> void:
	for i in n:
		s()._spawn_in = 1.0e9
		await physics_frame


func _summe() -> float:
	var sum := 0.0
	for g in s().gegner:
		if is_instance_valid(g):
			sum += g.leben
	return sum


# ------------------------------------------------------------ Paul: R nur nach dem Halten

func _paul_r() -> void:
	await _starte("paul")
	k().stufen.setze(7)
	var h: HeldSteuerung = s().held_steuerung
	var kit: FigurPaul = k().kit
	_welle_an()
	pruefe(kit.gesperrt("r") != "", "Reality Shift ohne verlorenen Checkpoint: gesperrt („%s“)" % kit.gesperrt("r"))
	_verliere_checkpoint()
	pruefe(kit.gesperrt("r") == "", "mit verlorenem Checkpoint bereit („%s“)" % kit.gesperrt("r"))
	_taste(KEY_R)
	await warte(10)
	_taste(KEY_R, false)
	await warte(90)
	pruefe(kit.shift_rest == 0, "kurz gedrückt: nichts passiert")
	_taste(KEY_R)
	await warte(90)
	pruefe(kit.shift_rest == int(Werte.FIGUR_PAUL["r"]["runden"]), "gehalten: Reality Shift läuft, Pause %d Runden" % kit.shift_rest)
	var d := k().stand()
	kit.shift_rest = 0
	k().lade_stand(d)
	pruefe(kit.shift_rest > 0, "die Pause steht im Spielstand")
	_taste(KEY_R, false)


func _verliere_checkpoint() -> void:
	s().karte.cp_feind[0] = true
