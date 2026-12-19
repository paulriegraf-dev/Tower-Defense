extends SceneTree
## Fensterbilder eines Helden im Normalmodus (Emblem, Menü, Aura, Zielmodus, Fähigkeiten, Meisterwahl, Tod, Rückkehr).
##   TD_OFFLINE=1 [TEIL=hud] godot --path . --resolution 1920x1080 -s werkzeuge/heldbild.gd -- <Ordner> <held> <2d|hd> <de|en>
## Schreibt <Ordner>/<held>_<2d|hd>_<sprache>_<name>.png. Schreibt user:// – eigenen Benutzerordner nehmen.

var s: Node
var ordner := ""
var held := "brakk"
var hd := false
var sprache := "de"
var _an := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = str(a[0])
	held = str(a[1])
	hd = a.size() > 2 and str(a[2]) == "hd"
	sprache = str(a[3]) if a.size() > 3 else "de"
	if DisplayServer.get_screen_count() > 1:
		DisplayServer.window_set_current_screen(1)   # rechter Bildschirm
	AudioServer.set_bus_mute(0, true)
	var fenster := OS.get_environment("FENSTER").split("x")   # Handygröße, z. B. FENSTER=1830x824 mit TD_TOUCH=1
	if fenster.size() == 2:
		Werte.vollbild = false
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(int(fenster[0]), int(fenster[1])))


func _process(_delta: float) -> bool:
	if not _an:
		_an = true
		_los()
	if s != null and s._hud != null:
		s._hud.pause_aus()
		s._spawn_in = 1.0e9
	return false


func warte(sek: float) -> void:
	await create_timer(sek, true, false, true).timeout


func foto(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s_%s_%s.png" % [held, "hd" if hd else "2d", sprache, name]))


## Ausschnitt um den Helden, doppelt so groß.
func nah(name: String, halb := Vector2i(230, 160), ort := Vector2.INF) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var m := Vector2i(s.welt_zu_bild(s.kommandant.position if ort == Vector2.INF else ort) * Vector2(img.get_size()) / root.get_visible_rect().size)
	var r := Rect2i(m - halb, halb * 2).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var teil := img.get_region(r)
	teil.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_NEAREST)
	teil.save_png(ordner.path_join("%s_%s_%s_%s.png" % [held, "hd" if hd else "2d", sprache, name]))


func _gegner(i: int, leben := 6000.0) -> Gegner:
	var k: Kommandant = s.kommandant
	if not s._welle.has("leben_faktor"):
		s._welle["leben_faktor"] = 1.0
	var g: Gegner = s._neuer_gegner(["hund", "schwarm"][i % 2], s.karte.zelle_bei(k.position), 0)
	g.position = k.position + Vector2(110 + i * 16, -50 + i * 22)
	g.max_leben = leben
	g.leben = leben
	return g


## PliPlop rufen und abstellen: Markierung, Stützen einfahren, Rollen, Ausfahren.
func _pliplop(von: Vector2i, nach: Vector2i) -> void:
	var kit: FigurIrrtuermer = s.kommandant.kit
	await warte(2.0)
	kit.e_rest = 0.0
	print("e2: ", kit.taste("e", Vector2.ZERO), " / ", kit.pp_wahl, " → ", nach)
	await warte(0.2)
	await foto("pp_wahl")
	if s.kamera_2d != null:
		s.kamera_2d._ziel_zoom = 0.8
	for v: Vector2i in [Vector2i(5, 0), Vector2i(5, -2), Vector2i(4, 1), Vector2i(-4, 0), Vector2i(-4, -2), Vector2i(0, -4)]:
		if kit.pp_grund(kit.pp_wahl, nach) != "":
			nach = von + v
	for e in s.einheiten.duplicate():   # freie Sicht: Truppen dahinter machen Türme in HD-2D durchsichtig
		if not e is Kommandant:
			e.nimm_schaden(99999.0)
	for g in s.gegner.duplicate():
		s.gegner_entfernt(g)
	print("pp: ", kit.klick(nach))
	for i in 40:
		var p: Vector2 = s.turmfeuer.pp_roll_punkt(von)[0] if s.turmfeuer.pp_rollt.has(von) else Vector2.INF
		await nah("pp%02d" % i, Vector2i(170, 200) if not hd else Vector2i(110, 90), p if p != Vector2.INF else s.karte.mitte(nach if kit.ist_pliplop(nach) else von))
		await warte(0.07)


## Heldenanzeige und Heldenmenü dürfen Bauleiste, Klappe, Start und Tempo nie überdecken.
func _pruefe_abstand(was: String) -> void:
	var h: Variant = s._hud
	for a: Control in [h.held_emblem, h.held_menue]:
		for b: Control in [h._konsole, h._klapp, h.start, h.tempo, h._tipp, h._status, h._welle]:
			if a.visible and b.visible and a.get_rect().grow(-0.5).intersects(b.get_rect()):
				print("UEBERLAPPT ", was, ": ", a.get_rect(), " mit ", b.get_rect(), " Fläche ", Vector2(h.BREITE, h.HOEHE))


func _hud_bilder(k: Kommandant, st: HeldSteuerung) -> void:
	var m: Control = s._hud.held_menue
	k.stufen.setze(4)
	k.stufe_anwenden()
	m.zeige_karten()
	await warte(0.4)
	m._karte_klick(str(k.stufen.karten("q")[1]["id"]))
	await warte(0.2)
	_pruefe_abstand("Karten")
	await foto("karten4")
	for p: String in ["n", "q"]:
		k.waehle_meister(p, str(k.stufen.karten(p)[0]["id"]))
	k.stufen.setze(9)
	k.stufe_anwenden()
	await warte(0.4)
	await foto("karten9")
	m.zeige_karten()
	st.oeffne_menue()
	m.wahl = false
	await warte(0.2)
	_pruefe_abstand("Menü")
	await foto("menue9")
	m.schliesse()
	k.stufen.setze(10)
	k.stufe_anwenden()
	k.leben *= 0.6
	for p: String in HeldStufen.PLAETZE:
		k.waehle_meister(p, str(k.stufen.karten(p)[0]["id"]))
	var meister := str(k.stufen.karten("finale")[1 if k.stufen.held == "paul" else 0]["id"])
	m.zeige_karten()
	await warte(0.3)
	m._karte_klick(meister)
	await warte(0.2)
	_pruefe_abstand("Meisterstück")
	await foto("finale10")
	m._nimm("finale", meister)
	m.wahl = false
	await warte(0.2)
	await foto("menue10")
	m.schliesse()
	s.phase = 1
	await warte(1.6)
	k.kit.q_rest = 4.0
	await warte(0.1)
	await foto("emblem10")
	for art: Array in [["boden", Vector2(-130, 60)], ["nein", Vector2(-99999, 0)]]:
		var ort: Vector2 = k.position + (art[1] as Vector2)
		if art[0] == "nein":
			st._marke_ab = Time.get_ticks_msec()
			st._marke_art = "nein"
			st._marke_ort = k.position + Vector2(-130, 60)
			ort = st._marke_ort
		else:
			st.befehle_lauf(ort)
		for i in 6:
			await nah("klick_%s%d" % [art[0], i], Vector2i(130, 110), st._marke_ort)
			await warte(0.06)


func _meister_bilder(k: Kommandant, z: Vector2i, pz: Vector2i) -> void:
	k.stufen.setze(10)
	k.stufe_anwenden()
	if held == "irrtuermer":
		BotApi.new(s).wunschturm(z + Vector2i(-2, 2), "pliplop")
	s._hud._tipp.modulate.a = 0.0
	s.zeige_ort((s.karte.mitte(pz) if held == "irrtuermer" else k.position) + Vector2(0, 60))
	for w in 2:
		k.stufen.meister.erase("finale")
		k.stufen._karten.clear()
		k.stufen.waehle("finale", str(k.stufen.karten("finale")[w]["id"]))
		if s.phase == 0:
			if held == "paul" and w == 1:
				k.kit.starte_goldene_runde()
			s.starte_welle(true)
		s._hud.held_menue.schliesse()
		k.unverwundbar = 999.0
		for v: Vector2 in [Vector2(-70, 30), Vector2(50, 70)]:
			_truppe(v)
		await warte(0.8)
		for i in 5:
			_gegner(i)
		for t: String in ["", "q", "e", "r"]:
			if t != "" and not (held == "irrtuermer" and t == "e") and not (held == "brakk" and t == "r"):
				k.kit.q_rest = 0.0
				k.kit.e_rest = 0.0
				print(t, ": ", k.kit.taste(t, s.karte.mitte(pz) if held == "irrtuermer" else k.position + Vector2(150, 0)))
			for i in 3:
				await warte(0.3)
				await nah("finale%d%s%d" % [w, t, i], Vector2i(300, 200) if not hd else Vector2i(130, 90), s.karte.mitte(pz) if held == "irrtuermer" else Vector2.INF)
		for g in s.gegner.duplicate():
			s.gegner_entfernt(g)


func _truppe(v: Vector2) -> void:
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, s.karte, "technogunner", s.karte.zelle_bei(s.kommandant.position), 0, "", "")
	e.position = s.kommandant.position + v
	s.einheiten.append(e)


func _los() -> void:
	BrakkTutorial.erzwingen = false
	OS.set_environment("TD_GRAFIK", "hd" if hd else "neu")
	Sprache.setze(sprache)
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox" if OS.get_environment("TEIL") == "sandbox" else "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer(held)
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	await warte(3.0)
	while s.welle < 3:
		s._naechste_bauphase()
	s.budget = 5000
	if s.sandbox:
		s.sandbox_anfuehrer(held)   # die Sandbox beginnt immer mit Brakk
		await warte(0.5)
	var z: Vector2i = s.karte.basis + Vector2i(-5, 0)
	while not s.karte.ist_begehbar(z):
		z.x -= 1
	s.baue(z, Karte.KOMMANDANT, true)
	var k: Kommandant = s.kommandant
	var st: HeldSteuerung = s.held_steuerung
	var pz := z + Vector2i(1, 2)
	if held == "irrtuermer":
		BotApi.new(s).wunschturm(pz, "pliplop")
	s.zeige_ort(k.position)
	if s.kamera_2d != null:
		s.kamera_2d._ziel_zoom = 1.6
	elif s.hd != null:
		s.hd._tz = 0.6
	await warte(1.0)
	s.zeige_ort(k.position)   # nach dem Zoomen: 2D behält sonst die alte Bildmitte
	await warte(0.3)
	st.waehle()
	st.oeffne_menue()
	await warte(0.4)
	await foto("menue1")
	st.oeffne_menue()
	if OS.get_environment("TEIL") == "meister":   # die Meisterstücke im Kampf
		await _meister_bilder(k, z, pz)
		print("HELDBILD fertig")
		quit()
		return
	if OS.get_environment("TEIL") == "sandbox":   # Ausbilden und Karten nehmen mit echten Klicks
		await _sandbox_klicks(k)
		print("HELDBILD fertig")
		quit()
		return
	if OS.get_environment("TEIL") == "uebersicht":   # [I]: Held und Anführer
		await _uebersicht(k)
		print("HELDBILD fertig")
		quit()
		return
	if OS.get_environment("TEIL") == "fuehren":   # mit gehaltener Maus nach rechts und links geführt
		await _fuehren_bilder(k, st)
		print("HELDBILD fertig")
		quit()
		return
	if OS.get_environment("TEIL") == "hud":   # nur Anzeige, Kartenseite und Klickmarke
		await _hud_bilder(k, st)
		print("HELDBILD fertig")
		quit()
		return
	k.stufen.setze(7)
	k.stufe_anwenden()
	s.starte_welle(true)
	for v: Vector2 in [Vector2(-70, 30), Vector2(-40, 80), Vector2(50, 70), Vector2(-330, 0)]:
		_truppe(v)
	k.unverwundbar = 999.0
	await warte(1.0)
	await foto("aura")
	for i in 5:
		_gegner(i)
	for i in 8:
		await warte(0.09)
		await nah("angriff%d" % i, Vector2i(110, 90))
	for t: String in ["q", "e", "r"]:
		var punkt := k.position + Vector2(150, 0)
		if held == "irrtuermer" and t == "q":
			punkt = s.karte.mitte(pz)
		if held == "paul" and t == "r":
			s.karte.cp_feind[0] = true
		if not k.kit.braucht_ziel(t).is_empty() and t != "r":
			Input.warp_mouse(s.welt_zu_bild(punkt))
			root.warp_mouse(s.welt_zu_bild(punkt) * Vector2(root.size) / root.get_visible_rect().size)
			st.druecke(t)
			await warte(0.3)
			await foto("ziel_" + t)
			st.brich_ab()
		print(t, ": ", k.kit.taste(t, punkt))
		if k.kit.wartet_auf_klick():
			k.kit.klick(z + Vector2i(-3, 1))
		for i in 6:
			await warte(0.22)
			await nah("%s%d" % [t, i])
	if held == "irrtuermer":
		await _pliplop(z + Vector2i(-3, 1), z + Vector2i(2, 3))
	for g in s.gegner.duplicate():
		s.gegner_entfernt(g)
	k.unverwundbar = 0.0
	k.kit.faellt()
	k.luft = false
	k.leben = 1.0
	k.nimm_schaden(99999.0)
	for i in 5:
		await nah("tod%d" % i, Vector2i(110, 90))
		await warte(0.28)
	await warte(1.0)
	await foto("gefallen")
	s._naechste_bauphase()
	s.zeige_ort(k.position)
	for i in 6:
		await warte(0.16)
		await nah("zurueck%d" % i, Vector2i(110, 90))
	k.stufen.gib(9999.0)
	await warte(0.5)
	await nah("aufstieg")
	await warte(0.5)
	await foto("wahl")
	for p: String in HeldStufen.PLAETZE:
		k.waehle_meister(p, str(k.stufen.karten(p)[0]["id"]))
	await warte(0.5)
	await foto("menue10")
	st.oeffne_menue()
	await _uebersicht(k)
	print("HELDBILD fertig")
	quit()


func _sandbox_klicks(k: Kommandant) -> void:
	var m: Control = s._hud.held_menue
	k.stufen.setze(1)
	s.held_steuerung.oeffne_menue()
	await warte(0.3)
	for i in 9:
		await _druecke(m, "aus")
	print("Stufe nach 9-mal Ausbilden: ", k.stufen.stufe, ", Karten frei: ", k.stufen.karten_offen())
	await _druecke(m, "wahl")
	for p: String in HeldStufen.KARTEN_PLAETZE:
		if p == "finale" and not m.finale:
			await _druecke(m, "seite")
		await _druecke(m, str(k.stufen.karten(p)[0]["id"]))
		await _druecke(m, "nehmen")
		print("Karte ", p, ": ", k.stufen.meister.get(p, "NICHT GENOMMEN"))
	await foto("sandbox_fertig")


## Klick auf einen Knopf des Heldenmenüs, wie ihn die Maus schickt; nur Gezeichnetes lässt sich treffen.
func _druecke(m: Control, kennung: String) -> void:
	for b: Array in m._knoepfe:
		if b[1] == kennung:
			for an: bool in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = an
				e.position = root.get_final_transform() * (m.get_global_transform_with_canvas() * (b[0] as Rect2).get_center())
				e.global_position = e.position
				Input.parse_input_event(e)
			await warte(0.15)
			return
	print("KNOPF FEHLT: ", kennung)
	await warte(0.05)


func _fuehren_bilder(k: Kommandant, st: HeldSteuerung) -> void:
	k.stufen.setze(10)
	k.stufen.waehle("finale", str(k.stufen.karten("finale")[0]["id"]))
	s.starte_welle(true)
	await warte(0.5)
	st._fuehrt = true
	var m := k.position
	s._hud._tipp.modulate.a = 0.0
	s.zeige_ort(m + Vector2(-50, 140))
	await warte(0.6)
	for i in 3:
		k.befehl_lauf(m + Vector2(-220 if i % 2 == 0 else 120, 30 * i))
		for j in 3:
			await warte(0.35)
			await nah("fuehren%d%d" % [i, j], Vector2i(300, 200) if not hd else Vector2i(130, 90))


## Übersicht [I]: der Held mit Steuerung, Stufenleiter und Helden-Karten, dann sein Anführer.
func _seite(lex: Variant, name: String) -> void:
	lex._scroll = 0.0
	lex.queue_redraw()
	lex._textfeld.queue_redraw()
	await warte(0.3)
	await foto(name)


func _uebersicht(k: Kommandant) -> void:
	Profil.loese_code("allesfrei")
	var lex: Variant = s._lexikon
	lex.visible = true   # baut neu auf und setzt die Auswahl zurück, darum zuerst
	await warte(0.2)
	lex._reiter = 1
	for i in (lex._daten[1] as Array).size():
		if str(lex._daten[1][i].get("kennung", "")) == "held_" + k.stufen.held:
			lex._wahl[1] = i
	for i: int in [0, 2, 6]:
		lex._knoten["held_" + k.stufen.held] = i
		await _seite(lex, "uebersicht%d" % i)
	for r: int in [4, {"brakk": 5, "irrtuermer": 6, "sonde7": 7, "paul": 9}[k.stufen.held]]:   # Anführer, Held im Brakk-Modus
		lex._modus = 0 if r == 4 else 1
		lex._reiter = r
		for i in (lex._daten[r] as Array).size():
			var a: Array = lex._daten[r][i].get("abschnitte", [])
			if (r == 4 and i == ["brakk", "irrtuermer", "sonde7", "paul"].find(k.stufen.held)) or (r != 4 and a.any(func(x: Array) -> bool: return x.size() > 4)):
				lex._wahl[r] = i
				for x in a.size():
					if a[x].size() > 4:
						lex._auf["%s/0" % lex._kennung(lex._daten[r][i])] = x
						lex._bildwahl["%s/%s" % [lex._kennung(lex._daten[r][i]), a[x][0]]] = 2
						break
				break
		await _seite(lex, "uebersicht_r%d" % r)
	lex.visible = false
