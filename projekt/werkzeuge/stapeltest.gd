extends SceneTree
## 1.12. (Einheiten-Grafik E5, Teil A): Testszene für den Scheiben-Stapel (scripts/grafik/stapel.gd) – Fenster:
##
##   godot --path . --windowed --resolution 1280x720 --position 2020,60 -s werkzeuge/stapeltest.gd -- <Bildordner> [objekte=60] [scheiben=16] [modus=mesh|multimesh]
##
## Platzhalter-Zylinder in einem Raster, alle drehen sich zu einem kreisenden Ziel; die hinteren Reihen liegen jenseits
## der Billboard-Grenze. Misst 5 Sekunden lang die Bildrate ohne VSync und schreibt „STAPEL fps mittel … min …“ und
## die Draw Calls ins Log; speichert ein Bild. Ohne Fokus, Maus bleibt frei.

var ordner := "user://stapel"
var objekte := 60
var scheiben := 16
var modus := "mesh"
var stapel: Array[Stapel] = []
var welt: Node3D
var t := 0.0
var _bilder := 0
var _fps: Array[float] = []
var _mess_t := 0.0
var _frames := 0
var _letztes_bild := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("objekte="):
			objekte = int(a.trim_prefix("objekte="))
		elif a.begins_with("scheiben="):
			scheiben = int(a.trim_prefix("scheiben="))
		elif a.begins_with("modus="):
			modus = a.trim_prefix("modus=")
		else:
			ordner = a
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(2020, 60))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	welt = Node3D.new()
	root.add_child(welt)
	var umwelt := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2a3a2a")
	umwelt.environment = env
	welt.add_child(umwelt)
	var kam := Camera3D.new()
	kam.position = Vector3(7.5, 1.5, 4.5)   # etwa Brakks Augenhöhe
	welt.add_child(kam)
	kam.look_at(Vector3(7.5, 0.3, -4.0))
	kam.make_current()
	var d := 40
	var blatt := Stapel.platzhalter_blatt(scheiben, d)
	var billboard := Stapel.platzhalter_billboard(blatt, scheiben, d, 2)
	var spalten := 10
	for i in objekte:
		var s := Stapel.new()
		s.modus = modus
		welt.add_child(s)
		s.einrichten(blatt, Vector2i(d, d), scheiben, 0.03, billboard)
		s.billboard_ab = 9.0   # die hinteren Reihen als Billboard
		s.position = Vector3(1.0 + (i % spalten) * 1.5, 0.0, 0.5 - (i / spalten) * 1.6)
		stapel.append(s)
	print("STAPEL %s: Objekte %d × Scheiben %d, Zelle %dpx, Abstand 0.03" % [modus, objekte, scheiben, d])


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/stapel_%s.png" % [ordner, name])
	print("BILD ", name)


func _process(delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	t += delta
	var ziel := Vector3(7.5 + cos(t * 0.8) * 9.0, 0.0, -2.0 + sin(t * 0.8) * 6.0)
	for s in stapel:
		s.richte_auf(ziel)
	if t > 1.0 and t <= 6.0:
		_frames += 1
		_mess_t += delta
		if _mess_t >= 1.0:
			_fps.append(_frames / _mess_t)
			_frames = 0
			_mess_t = 0.0
	if t > 3.0 and _bilder == 0:
		_bild("raster_" + modus)
		_bilder += 1
	if t > 6.0 and not _letztes_bild:
		_letztes_bild = true
		var mittel := 0.0
		var tief := 1e9
		for f in _fps:
			mittel += f
			tief = minf(tief, f)
		mittel /= maxf(1.0, _fps.size())
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prim := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var zeile := "STAPEL %s: Objekte %d × Scheiben %d | fps mittel %.0f min %.0f | Draw Calls %d | Dreiecke %d | Renderer %s | %s" % [modus, objekte, scheiben, mittel, tief, calls, prim, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()]
		print(zeile)
		var f := FileAccess.open("%s/stapel_messung_%s.txt" % [ordner, modus], FileAccess.WRITE)   # Fensterläufe geben nichts auf die Konsole
		if f != null:
			f.store_line(zeile)
		quit()
	return false
