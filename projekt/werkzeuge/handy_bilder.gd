extends SceneTree
## Block D (Handy): Bilder der Touch-Steuerung je Held zur Sichtprüfung. Offline, Fenster ohne Fokus rechts.
##   TD_TOUCH=1 TD_OFFLINE=1 godot --path . -s werkzeuge/handy_bilder.gd -- <ordner> <B>x<H> <held> <ego|schulter>
## Bilder: Bauphase, Ringleiste offen, Kampf (Stufe 10, drei Ringe). Mit eigenem APPDATA starten.
## Held „normal“: Normalspiel R1 (Mauerlinie mit Haken/Kreuz, danach Zurück-Knopf) und R14 im Kampf.

var ordner := "user://handy"
var groesse := Vector2i(915, 412)
var held := "brakk"
var sicht := "ego"
var s: Node
var _schritt := -1
var _warte := 90
var _liste: Array = []
var _log: PackedStringArray = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		var w := a[1].split("x")
		groesse = Vector2i(int(w[0]), int(w[1]))
	if a.size() > 2:
		held = a[2]
	if a.size() > 3:
		sicht = a[3]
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
	Werte.setze_anfuehrer(held if held != "normal" else "brakk")
	Profil.setze_einstellung("perspektive_" + held, sicht)
	Zufall.gewuenscht = 4242
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "brakk" if held != "normal" else "normal")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	s.protokoll_an = false
	if held == "normal":
		_liste = _normal()
		return
	_liste = [
		func():
			for nd: Node in root.find_children("*", "", true, false):
				if nd is BrakkTutorial:
					(nd as BrakkTutorial)._ablehnen()
			var f: BrakkFortschritt = s.ego.brakk.fortschritt
			f.stufe = 10
			f.ringe.assign(["laser", "plasmagel", "markierung"])
			f.gewaehlt = 0
			_warte = 330,
		func(): _bild("bau"),
		func():
			var t: EgoTouch = s.ego.touch
			if t != null and t.has_method("leiste_auf"):
				t.leiste_auf()
			_warte = 6,
		func(): _bild("ringleiste"),
		func():
			s.starte_welle()
			_warte = 150,
		func(): _bild("kampf"),
	]


func _normal() -> Array:
	var t := Touch.new()   # am PC hängt main.gd ihn nicht an (Touch.noetig() ist falsch)
	return [
		func():
			s.add_child(t)
			s.budget = 5000
			s.werkzeug = Karte.WALL
			t._vormerk_werkzeug = Karte.WALL
			t._vormerk = Vector2i(9, 8)
			_warte = 10,
		func(): _bild("r1_vormerken"),
		func():
			t._linie_bis(Vector2i(14, 8))
			t._linie_fragt = true
			_warte = 5,
		func(): _bild("r1_linie"),
		func():
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			e.position = t._linie_knoepfe()[0]
			t._linie_antwort(e)
			_warte = 10,
		func(): _bild("r1_gebaut"),
		func():
			s.werkzeug = Karte.FREI
			s.welle = 13
			s.starte_welle()
			_warte = 200,
		func(): _bild("r14_kampf"),
	]


func _bild(name: String) -> void:
	var pfad := ordner.path_join("%s_%s_%s_%dx%d.png" % [held, sicht, name, groesse.x, groesse.y])
	root.get_texture().get_image().save_png(pfad)
	_log.append("BILD %s  fenster %s" % [pfad.get_file(), str(DisplayServer.window_get_size())])


func _process(_dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if s.phase == 0 and (s.ego != null or held == "normal"):
		s.bauzeit_rest = 999.0
	if s.ego != null and s.ego.brakk != null:
		s.ego.brakk.leben = s.ego.brakk.max_leben
	if held == "normal" and s.phase != 0:
		s.leben = maxi(int(s.leben), 20)
	if paused:
		s._hud.pause_aus()   # ohne Fokus öffnet sich das Pausenmenü
	if _warte > 0:
		_warte -= 1
		return false
	_schritt += 1
	if _schritt >= _liste.size():
		print("\n".join(_log))
		quit()
		return true
	_warte = 15
	(_liste[_schritt] as Callable).call()
	return false
