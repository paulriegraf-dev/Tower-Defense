extends SceneTree
## 07.12. (UI Block P): Bildfolge des Starts – Titelbild, Klick, Aufklaren, Hauptliste, Ladebild (Neustart und Wechsel ins
## Menü) – und Bildzeit im Titel gegenüber dem normalen Menü. Offline, Fenster ohne Fokus auf dem rechten Bildschirm, der
## echte Mauszeiger bleibt unberührt (Klicks über push_input).
##   TD_OFFLINE=1 godot --path . --windowed --position 1920,0 --audio-driver Dummy -s werkzeuge/markebilder.gd -- <ordner> [1080|720|BxH] [messen]
## „messen“: zusätzlich je 4 s Bildzeit ohne VSync und ohne Deckel (Titel ruhend, Hauptliste ruhend), Ausgabe zeiten.txt.

var ordner := "user://markebilder"
var hoehe := 1080
var groesse := Vector2i.ZERO      # „BxH“ statt der Höhe: freie Fenstergröße (Handy hoch/quer, mit TD_TOUCH=1)
var marke := "1080"
var messen := false
var s: Node
var _t := 0.0
var _plan: Array = []          # [Sekunden ab Start, Callable]
var _schritt := 0
var _zeiten := PackedFloat64Array()
var _mess_name := ""
var _log: PackedStringArray = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		marke = a[1]
		if a[1].contains("x"):
			groesse = Vector2i(int(a[1].get_slice("x", 0)), int(a[1].get_slice("x", 1)))
			hoehe = groesse.y
		else:
			hoehe = int(a[1])
	messen = a.has("messen")
	DirAccess.make_dir_recursive_absolute(ordner)
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	if not Profil.hat_namen():
		Profil.setze_name("Testlauf")
	_fenster()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	OS.set_environment("TD_KARTE_NAME", "paulland")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	current_scene = s   # Ladebild.lade lädt die aktuelle Szene neu
	var p := 0.0
	_plan.append([0.0, _fenster])   # main.gd stellt das Fenster beim Start ein: danach noch einmal setzen
	for z in [0.0, 0.1, 0.4, 0.9, 1.6, 3.0]:
		_plan.append([z, _bild.bind("a_titel_%04.1f" % z)])
	p = 3.2
	if messen:
		_plan.append([p, _messe.bind("titel")])
		p += 4.5
	_plan.append([p, _klick])
	for z in [0.05, 0.25, 0.5, 0.75, 1.0, 1.3, 1.6, 2.0, 2.5, 3.2]:
		_plan.append([p + z, _bild.bind("b_klick_%04.2f" % z)])
	p += 4.0
	if messen:
		_plan.append([p, _messe.bind("hauptliste")])
		p += 4.5
	_plan.append([p, _bild.bind("c_hauptliste")])
	_plan.append([p + 0.2, func() -> void: Ladebild.lade(root.get_tree())])
	for z in [0.25, 0.32, 0.45, 0.6, 0.8, 1.0, 1.3, 1.8, 2.5]:
		_plan.append([p + z, _bild.bind("d_lade_%04.2f" % z)])
	p += 3.5
	_plan.append([p, _ende])


func _process(delta: float) -> bool:
	if paused:
		paused = false
	_t += delta
	if _mess_name != "":
		_zeiten.append(delta * 1000.0)
		if _zeiten.size() > 30 and _t > float(_plan[_schritt - 1][0]) + 4.0:
			_mess_ende()
		return false
	while _schritt < _plan.size() and _t >= float(_plan[_schritt][0]):
		var c: Callable = _plan[_schritt][1]
		_schritt += 1
		c.call()
		if _mess_name != "":
			break
	return false


func _fenster() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(groesse if groesse != Vector2i.ZERO else Vector2i(roundi(hoehe * 16.0 / 9.0), hoehe))
	DisplayServer.window_set_position(Vector2i(1920, 0))


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s.png" % [name, marke]))
	_log.append("%6.2f s  %s" % [_t, name])


## Klick in die Fenstermitte.
func _klick() -> void:
	for druck in [true, false]:
		var k := InputEventMouseButton.new()
		k.button_index = MOUSE_BUTTON_LEFT
		k.pressed = druck
		k.position = Vector2(root.size) * 0.5
		k.global_position = k.position
		root.push_input(k)
	_log.append("%6.2f s  Klick" % _t)


func _messe(name: String) -> void:
	_mess_name = name
	_zeiten.clear()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _mess_ende() -> void:
	var z := Array(_zeiten)
	z.sort()
	var median: float = z[z.size() / 2]
	var p95: float = z[mini(z.size() - 1, int(z.size() * 0.95))]
	_log.append("Bildzeit %s: Median %.2f ms, 95 %% %.2f ms, Bilder %d" % [_mess_name, median, p95, z.size()])
	_mess_name = ""
	Engine.max_fps = 30
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	_t = float(_plan[_schritt - 1][0]) + 4.5


func _ende() -> void:
	var f := FileAccess.open(ordner.path_join("ablauf_%s.txt" % marke), FileAccess.WRITE)
	f.store_string("\n".join(_log) + "\n")
	f.close()
	print("\n".join(_log))
	quit()
