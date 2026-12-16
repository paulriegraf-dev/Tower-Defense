extends SceneTree
## Block G1 (volle Bildfläche): Bilder einer Fenstergröße zur Sichtprüfung plus Klickprobe. Offline, Fenster ohne
## Fokus auf dem rechten Bildschirm, der echte Mauszeiger bleibt unberührt.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/bildflaeche_bilder.gd -- <ordner> <B>x<H> [menue|normal|brakk]
## Touch am Handy: TD_TOUCH=1 (und TD_RAND="47,0,47,21" für die iPhone-Ränder).

var ordner := "user://bildflaeche"
var groesse := Vector2i(1920, 1080)
var teil := "menue"
var s: Node
var _schritt := -1
var _warte := 60
var _liste: Array = []
var _log: PackedStringArray = []
var _ziel_welt := Vector2.ZERO


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		var w := a[1].split("x")
		groesse = Vector2i(int(w[0]), int(w[1]))
	if a.size() > 2:
		teil = a[2]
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
	DisplayServer.window_set_size(groesse)
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	BrakkTutorial.erzwingen = false
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Zufall.gewuenscht = 4242
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", {"normal": "normal", "brakk": "brakk"}.get(teil, ""))
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	s.protokoll_an = false
	_liste = {"menue": _menue(), "normal": _normal(), "brakk": _brakk()}[teil]


func _bild(name: String) -> void:
	var pfad := ordner.path_join("%s_%dx%d.png" % [name, groesse.x, groesse.y])
	root.get_texture().get_image().save_png(pfad)
	_log.append("BILD %s  sichtbar %s  fenster %s" % [pfad.get_file(), str(Bildflaeche.groesse()), str(DisplayServer.window_get_size())])


## Klick ins Fenster (Bildschirmpixel) – wie eine echte Maus, aber ohne den Zeiger zu bewegen.
func _klick(p: Vector2) -> void:
	for gedrueckt: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = gedrueckt
		e.position = p
		e.global_position = p
		root.push_input(e)


func _bewege(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e)


## Bildschirmpunkt eines Punktes im UI-Raster des Startmenüs (640×360 der Tafelfläche).
func _menue_punkt(ui: Vector2) -> Vector2:
	var sm: Startmenue = s._menue
	return root.get_final_transform() * (sm._welt.get_global_transform_with_canvas() * ui)


func _menue() -> Array:
	return [
		func(): _bild("titel"),
		func():
			s._menue._titel = false
			_warte = 40,
		func(): _bild("hauptmenue"),
		func():
			var sm: Startmenue = s._menue
			var r := sm._knopf_rect(2)   # Einstellungen oben rechts
			var p := _menue_punkt(r.get_center())
			_bewege(p)
			_klick(p)
			_warte = 50,
		func():
			_log.append("Klick Einstellungen-Glyphe -> Seite %s" % str(s._menue._seite))
			_bild("einstellungen"),
	]


func _normal() -> Array:
	return [
		func(): _warte = 30,
		func(): _bild("normal_bau"),
		func():
			var hud: Node = s._hud
			var k: Control = hud.kacheln[Karte.WALL]
			var p := root.get_final_transform() * (k.get_global_transform_with_canvas() * (k.size / 2.0))
			_bewege(p)
			_klick(p)
			_log.append("Klick Bauleiste Wall -> Werkzeug %s (Wall = %d)" % [str(s.get("werkzeug")), Karte.WALL])
			_warte = 10,
		func(): _bild("normal_kachel"),
		func():
			var w := (Vector2(12, 9) + Vector2(0.5, 0.5)) * Werte.ZELLE + Vector2(0, Werte.KARTE_OBEN)
			_ziel_welt = w
			_bewege(root.get_final_transform() * s.welt_zu_bild(w)),
		func():
			# Der echte Mauszeiger bleibt unberührt (get_mouse_position liest ihn) – daher die Umrechnung selbst:
			# Bildpunkt des Feldes (Viewport-Koordinaten wie get_mouse_position) -> Strahl der Kamera -> Boden.
			var p: Vector2 = s.welt_zu_bild(_ziel_welt)
			var kam: Camera3D = s.hd.kamera
			var von := kam.project_ray_origin(p)
			var r := kam.project_ray_normal(p)
			var b := von + r * ((0.0 - von.y) / r.y)
			var m := Vector2(b.x * Werte.ZELLE, b.z * Werte.ZELLE + Werte.KARTE_OBEN)
			_log.append("Feld unter Bildpunkt %s: soll %s ist %s -> %s" % [str(p), str(_ziel_welt), str(m), "ok" if m.distance_to(_ziel_welt) < Werte.ZELLE * 0.5 else "FALSCH"]),
		func(): s._hud.pause_an(),
		func(): _bild("normal_pause"),
	]


func _brakk() -> Array:
	return [
		func():
			for nd: Node in root.find_children("*", "", true, false):
				if nd is BrakkTutorial:
					(nd as BrakkTutorial)._ablehnen()
			_warte = 110,
		func(): _bild("brakk_ego"),
	]


func _process(_dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if teil == "brakk":
		s.bauzeit_rest = 999.0
	if paused and s.phase != 0 and _schritt < _liste.size() - 2:
		s._hud.pause_aus()   # ohne Fokus öffnet sich im Kampf das Pausenmenü
	if _warte > 0:
		_warte -= 1
		return false
	_schritt += 1
	if _schritt >= _liste.size():
		FileAccess.open(ordner.path_join("log_%s_%dx%d.txt" % [teil, groesse.x, groesse.y]), FileAccess.WRITE).store_string("\n".join(_log))
		print("\n".join(_log))
		quit()
		return true
	_warte = 15
	(_liste[_schritt] as Callable).call()
	return false
