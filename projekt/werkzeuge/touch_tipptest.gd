extends SceneTree
## Block H (Handy): echte Touch-Folgen (InputEventScreenTouch über Input.parse_input_event) auf der Oberfläche. Braucht ein
## Fenster (headless stellt Godot die Berührungen nicht zu); es liegt rechts, ohne Fokus.
##   TD_TOUCH=1 TD_OFFLINE=1 godot --path . --fixed-fps 60 -s werkzeuge/touch_tipptest.gd [-- <B>x<H>]
## Jede Glyphe oben rechts, Tafel-X von [I] und [H], Pausenmenü, Bauleiste + zweimal Feld, Start und Tempo – kurz und mit
## 10 px Verwischen, in Bauphase und laufender Welle. Nach jedem Tipp darf nur das Gemeinte offen sein, und keine
## Tipp-Tafel bleibt stehen. Am Ende „TEST TOUCH TIPP OK“. Mit eigenem APPDATA starten.

var spiel: Node
var hud
var fehler: Array[String] = []
var groesse := Vector2i(740, 360)
var wisch := 0.0          # Verwischen in Fensterpixeln
var lage := ""


func _initialize() -> void:
	if not Touch.ohne_maus():
		print("TEST TOUCH TIPP: nur mit TD_TOUCH=1")
		quit(1)
		return
	for a in OS.get_cmdline_user_args():
		var w := a.split("x")
		groesse = Vector2i(int(w[0]), int(w[1]))
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(groesse)
	DisplayServer.window_set_position(Vector2i(1920, 0))
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Werte.herausforderung = ""
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	_ablauf.call_deferred()


func pruefe(ok: bool, text: String) -> void:
	text = "[%s, %d px Wisch] %s" % [lage, int(wisch), text]
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _bilder(n: int) -> void:
	for i in n:
		await process_frame


## Echte Zeit abwarten (der Klickschutz zählt echte Zeit, --fixed-fps läuft schneller).
func _warte(ms: int) -> void:
	var bis := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < bis:
		await process_frame


func _finger(p: Vector2, druck: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = p
	e.pressed = druck
	Input.parse_input_event(e)


## Ein Tipp auf einen Punkt der Spielfläche (1280×720-Raster).
func tippe(p: Vector2, ruhe := true) -> void:
	var f := root.get_final_transform() * p
	_finger(f, true)
	await _bilder(3)
	if wisch > 0.0:
		for i in 2:
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.relative = Vector2(wisch / 2.0, 0)
			d.position = f + Vector2(wisch / 2.0 * (i + 1), 0)
			Input.parse_input_event(d)
			await _bilder(1)
	_finger(f + Vector2(wisch, 0), false)
	await _bilder(4)
	if ruhe:
		await _warte(260)


func mitte(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size / 2.0)


func offen() -> Array:
	var a: Array = []
	if spiel._lexikon.visible: a.append("uebersicht")
	if spiel._nachschlag.visible: a.append("formationen")
	if hud.schadensliste.per_knopf: a.append("schaden")
	if hud.pausiert(): a.append("pause")
	return a


func keine_tipps(nach: String) -> void:
	await _bilder(3)
	pruefe(hud._tipp_oben_text == "" and not (hud._oben_rechts + [hud.menue, hud.tempo, hud.start] + hud.kacheln.values()).any(
		func(b: Variant) -> bool: return hud._drueber(b)), "kein Hinweis bleibt stehen nach %s (%s)" % [nach, hud._tipp_oben_titel])


func _pauseknopf(text: String) -> Control:
	for k: Control in hud._pause_knoepfe:
		if not k.is_queued_for_deletion() and str(k.beschriftung) == text:
			return k
	return null


func _glyphen() -> void:
	for paar: Array in [[2, "uebersicht"], [1, "formationen"]]:
		await tippe(mitte(hud._oben_rechts[paar[0]]))
		pruefe(offen() == [paar[1]], "Glyphe öffnet %s: %s" % [paar[1], offen()])
		var tafel: Control = spiel._lexikon if paar[0] == 2 else spiel._nachschlag
		var zu: Rect2 = tafel.zu_recht() if tafel.has_method("zu_recht") else tafel.SCHLIESSEN
		await tippe(tafel.get_global_transform_with_canvas() * zu.get_center())
		pruefe(offen() == [], "X von %s schließt nur sie: %s" % [paar[1], offen()])
		hud.schadensliste.per_knopf = false
		spiel._lexikon.visible = false
		spiel._nachschlag.visible = false
		await keine_tipps(paar[1])
		await _warte(260)
	await tippe(mitte(hud._oben_rechts[0]))
	pruefe(offen() == ["schaden"], "Glyphe öffnet die Schadensliste: %s" % [offen()])
	await keine_tipps("Schadensliste auf")
	await tippe(mitte(hud._oben_rechts[0]))
	pruefe(offen() == [], "Glyphe schließt die Schadensliste: %s" % [offen()])
	await keine_tipps("Schadensliste zu")


func _pause() -> void:
	await tippe(mitte(hud.menue))
	pruefe(offen() == ["pause"], "Menü öffnet die Pause: %s" % [offen()])
	await _warte(750)
	await tippe(mitte(_pauseknopf("Hauptmenü")))
	pruefe(hud.pausiert() and _pauseknopf("Sicher? Nochmal tippen") != null, "Hauptmenü fragt nach")
	await tippe(mitte(_pauseknopf("Weiter")))
	pruefe(offen() == [] and not paused, "Weiter schließt die Pause: %s" % [offen()])
	await keine_tipps("Pause")


func _tempo() -> void:
	var vorher: float = spiel._tempo_faktor
	await tippe(mitte(hud.tempo))
	pruefe(not is_equal_approx(spiel._tempo_faktor, vorher), "Tempo schaltet (%s → %s)" % [vorher, spiel._tempo_faktor])
	await keine_tipps("Tempo")


## Freies Feld, das im Bild nicht unter der Oberfläche liegt.
func _freies_feld() -> Vector2i:
	for y in range(6, 18):
		for x in range(6, 18):
			var z := Vector2i(x, y)
			var p: Vector2 = spiel.welt_zu_bild(spiel.karte.mitte(z))
			if spiel.bau_hindernis(z, Karte.WALL) == "" and Rect2(350, 200, 500, 260).has_point(p):
				return z
	return Karte.KEINE


func _touch() -> Touch:
	for n: Node in spiel.get_children():
		if n is Touch:
			return n
	return null


func _bauen() -> void:
	await tippe(mitte(hud.kacheln[Karte.WALL]))
	pruefe(spiel.werkzeug == Karte.WALL, "Kachel Mauer gewählt")
	var z := _freies_feld()
	var p: Vector2 = spiel.welt_zu_bild(spiel.karte.mitte(z))
	var w := wisch
	wisch = 0.0   # Wischen baut nie
	spiel.hd.maus_test = p   # am PC fragt Godot sonst den echten Zeiger
	await tippe(p)
	pruefe(spiel.karte.inhalt(z) == Karte.FREI, "erster Tipp merkt nur vor")
	var vor: Vector2i = _touch()._vormerk
	await tippe(p)
	pruefe(spiel.karte.inhalt(z) == Karte.WALL, "zweiter Tipp baut auf %s (dort: %s, Finger trifft %s, vorgemerkt %s)" % [z, spiel.karte.inhalt(z), spiel.karte.zelle_bei(spiel.maus_welt()), vor])
	wisch = w
	spiel.hd.maus_test = Vector2.INF
	await tippe(mitte(hud.kacheln[Karte.WALL]))
	pruefe(spiel.werkzeug == Karte.FREI, "Kachel Mauer abgewählt")
	await keine_tipps("Bauen")


func _ablauf() -> void:
	await _bilder(20)
	hud = spiel._hud
	if not spiel.get_children().any(func(n: Node) -> bool: return n is Touch):
		spiel.add_child(Touch.new())   # Touch.noetig() ist am PC falsch
	spiel.budget = 5000
	await _bilder(60)
	if hud.pausiert():
		hud.pause_aus(true)   # ohne Fokus kann das Pausenmenü offen sein
	await _warte(260)
	for phase in ["Bauphase", "Welle"]:
		lage = phase
		for w in [0.0, 10.0]:
			wisch = w
			await _glyphen()
			await _pause()
			await _tempo()
			if phase == "Bauphase":
				await _bauen()
		if phase == "Bauphase":
			await tippe(mitte(hud.start))
			await tippe(mitte(hud.start))   # ohne Fabrik fragt der erste Druck nach
			pruefe(spiel.im_kampf(), "Start startet die Welle (Phase %s, gesperrt %s)" % [spiel.phase, hud.start.disabled])
			await keine_tipps("Start")
	print("TEST TOUCH TIPP %s" % ("OK" if fehler.is_empty() else "%d FEHLER" % fehler.size()))
	quit(0 if fehler.is_empty() else 1)
