extends SceneTree
## Block H: Bilder für Handy und Laptop – Hauptmenü, Spielen, Anführerwahl, Normalpartie (Bau, Welle), [I], [H], Pause.
## Offline, Fenster ohne Fokus rechts.
##   [TD_TOUCH=1] [TD_RAND="47,0,47,21"] TD_OFFLINE=1 godot --path . --fixed-fps 60 -s werkzeuge/geraete_bilder.gd -- <ordner> <B>x<H>
## Drittes Argument „frei“: alles freigeschaltet, Englisch, dafür die übrigen Menüseiten (längste Listen und Texte).
## Schreibt dazu je Bild die kleinste gezeichnete Schrift in Bildschirmpixeln auf (Ausgabe „SCHRIFT“). Mit eigenem APPDATA starten.

const Stil := preload("res://scripts/ui/ui_stil.gd")
var ordner := "user://geraete"
var groesse := Vector2i(740, 360)
var s: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		var w := a[1].split("x")
		groesse = Vector2i(int(w[0]), int(w[1]))
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", "hd")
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
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	_ablauf.call_deferred()


func _warte(n: int) -> void:
	for i in n:
		await process_frame


func _bild(name_: String) -> void:
	Stil.protokoll = []
	await _warte(2)
	var klein := INF
	var text := ""
	for e: Array in Stil.protokoll:
		var ci := instance_from_id(e[0]) as CanvasItem
		if ci == null or str(e[1]).strip_edges() == "":
			continue
		var px: float = float(e[3]) * Stil.skala() * SichererRand.faktor()
		if px < klein:
			klein = px
			text = str(e[1])
	Stil.protokoll = null
	print("SCHRIFT %s %s: kleinste %.1f px („%s“)" % [groesse, name_, klein, text.left(40)])
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [ordner, name_, groesse.x, groesse.y])


func _neu(start: String) -> void:
	if s != null:
		s.queue_free()
		await _warte(3)
	paused = false
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", start)
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	s.protokoll_an = false
	if Touch.ohne_maus() and not s.get_children().any(func(n: Node) -> bool: return n is Touch):
		s.add_child(Touch.new())
	await _warte(60)


func _ablauf() -> void:
	Profil.setze_name("Test")
	if OS.get_cmdline_user_args().has("frei"):
		Profil._d["codes"] = ["allesfrei"]
	await _neu("")
	var m = s._menue
	m.maus_test = Vector2(-50, -50)
	m._titel = false
	m._auto = 0
	if OS.get_cmdline_user_args().has("frei"):
		Sprache.setze("en")
	m._erststart = false
	m._zeige("haupt")
	await _warte(160)
	await _bild("1_hauptmenue")
	m._zeige("spielen")
	await _warte(160)
	await _bild("2_spielen")
	m._zeige("anfuehrer")
	await _warte(160)
	await _bild("3_anfuehrer")
	if OS.get_cmdline_user_args().has("frei"):
		for seite: String in ["einstellungen", "phantom", "brakk", "herausforderung", "szenarien", "profil", "avatar"]:
			m._zeige(seite)
			await _warte(100)
			await _bild("s_" + seite)
		quit()
		return
	await _neu("normal")
	var hud = s._hud
	hud.pause_aus(true)
	s.budget = 900
	s.welle = 6
	s.werkzeug = Karte.WALL
	await _warte(40)
	await _bild("4_bau")
	s.werkzeug = Karte.FREI
	s._lexikon.umschalten()
	await _warte(30)
	await _bild("6_uebersicht")
	s._lexikon.visible = false
	s._nachschlag.umschalten()
	await _warte(60)
	await _bild("7_formationen")
	s._nachschlag.visible = false
	hud.pause_an()
	await create_timer(0.1, true, false, true).timeout
	await _warte(90)
	await _bild("8_pause")
	hud._einstellungsseite()
	await _warte(20)
	await _bild("8b_einstellungen")
	hud.pause_aus(true)
	s.starte_welle(true)
	await _warte(240)
	hud.pause_aus(true)
	await _warte(3)
	await _bild("5_welle")
	quit()
