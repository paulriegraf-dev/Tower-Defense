extends SceneTree
## 1.12. (Einheiten-Grafik E6): Turm- und Schusseffekte einzeln ansehen (Fenster, ohne Spiel):
##
##   godot --path . --windowed --resolution 1280x720 --position 2020,60 -s werkzeuge/effektbilder.gd -- <Bildordner> [flaechen]
##
## Mit `flaechen`: ein einzelnes Brandfeld, zwei überlappende und ein Plasmagel (Bodenflächen) statt der Schüsse.
##
## Feuert auf grünem Grund einen Lanzenstrahl und Truppenschüsse in den Kennfarben und speichert eine Bildfolge
## (bild_00 …) für Kontaktbogen und GIF.

var ordner := "user://effektbilder"
var e: Effekte
var t := 0.0
var _bild := 0
var _naechstes := 0.0
var flaechen := false
const TAKT := 1.0 / 30.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		ordner = str(a[0])
	flaechen = a.size() >= 2 and a[1] == "flaechen"
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Werte.grafik_neu = true
	var grund := ColorRect.new()
	grund.color = Color("5a7d3a")
	grund.size = Vector2(1280, 720)
	root.add_child(grund)
	e = Effekte.new()
	root.add_child(e)
	e.set_physics_process(false)   # Zeit läuft hier von Hand (unabhängig von der Spielgeschwindigkeit)


func _feuern() -> void:
	if flaechen:
		var r := 1.1 * Werte.ZELLE
		e.brand(Vector2(220, 360), r, 99.0)
		e.brand(Vector2(560, 340), r, 99.0)
		e.brand(Vector2(660, 400), r, 99.0)
		e.gel(Vector2(960, 340), r, 99.0)
		e.gel(Vector2(1070, 400), r, 99.0)
		return
	e.lanzenstrahl(Vector2(120, 140), Vector2(1150, 140), 6.0)
	var y := 280.0
	for kenn: String in ["", "panzerknacker", "sperrfeuer", "lafette", "feuerleitung"]:
		e.neu_schuss(Vector2(120, y), Vector2(520, y), Color("7fe0ff"), kenn)
		e.neu_schuss(Vector2(640, y), Vector2(1150, y), Color("9dff8a"), kenn)
		y += 80.0


func _process(delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if t == 0.0:
		_feuern()
	t += TAKT
	# Effekte von Hand weiterlaufen lassen
	if flaechen:
		for b in e._braende:
			b[2] = Werte.BRANDFELD_SEK * 0.5   # mitten im Brennen halten
		for g in e._gele:
			g[2] = Werte.PLASMAGEL_SEK * 0.5
	for s in e._lanzen:
		s[2] -= TAKT
	e._lanzen = e._lanzen.filter(func(s): return s[2] > 0.0)
	e._fx_weiter(TAKT)
	e.queue_redraw()
	if t >= _naechstes and _bild < 12:
		root.get_texture().get_image().save_png("%s/bild_%02d.png" % [ordner, _bild])
		_bild += 1
		_naechstes = t + 0.04
	if _bild >= 12:
		quit()
	return false
