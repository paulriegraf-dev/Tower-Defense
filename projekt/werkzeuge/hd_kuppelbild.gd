extends SceneTree
## 2.12. (Block BE3): Gegencheck der Schildkuppel im Normalmodus (HD-2D): schräge Ansicht = 3D-Halbkugel,
## Draufsicht [V] = 2D-Kuppel wie bisher. Testkuppel ohne Generator, Steine prallen ab.
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/hd_kuppelbild.gd -- <ordner>

var spiel: Node
var ordner := "user://kuppelbild"
var warte := 40
var t := -1.0
var _schritt := 0
var _kuppel: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		ordner = a[0]
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [ordner, name])
	print("BILD ", name)


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	var hd: HdAnsicht = spiel.hd
	if hd == null:
		print("KEIN HD")
		quit(1)
		return false
	if t < 0.0:
		t = 0.0
		var m: Vector2 = spiel.karte.mitte(spiel.karte.basis) + Vector2(0, -3.0 * Werte.ZELLE)
		_kuppel = [m, 2.2 * Werte.ZELLE, Vector2i(-99, -99)]
		spiel.karte.kuppeln.append(_kuppel)
	t += dt
	var m: Vector2 = _kuppel[0]
	if _schritt == 0 and t > 1.0:
		_schritt = 1
		for i in 3:
			var z := m + Vector2(-50 + 50 * i, 40)
			spiel.effekte.wurf(m + Vector2(300, -400), z, 0.5, func() -> void: spiel._prallt_ab(z), "stein")
	if _schritt == 1 and t > 1.62:
		_schritt = 2
		_bild("normal_schraeg_treffer")
	if _schritt == 2 and t > 2.6:
		_schritt = 3
		_bild("normal_schraeg")
		hd.draufsicht_umschalten()
	if _schritt == 3 and t > 4.5:
		_schritt = 4
		_bild("normal_draufsicht")
		print("WABEN_RAUM ", spiel.karte.waben_raum)
		hd.draufsicht_umschalten()
	if _schritt == 4 and t > 6.0:
		_bild("normal_schraeg_zurueck")
		print("WABEN_RAUM ", spiel.karte.waben_raum)
		quit(0)
	return false
