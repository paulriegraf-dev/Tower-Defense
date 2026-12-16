extends SceneTree
## 2.12. (Block R0): Leistung messen – feste Szenen, je `sek` Sekunden. Ausgabe als Tabelle: Median, 95 %, Höchstwert der
## Bildzeit (ms), davon Zeichnen (CPU und GPU je Bild, gemessen vom RenderingServer), Zeichenaufrufe, Objekte.
## Ohne VSync und ohne Deckel, sonst sieht man keinen Unterschied. Immer dieselbe Größe und derselbe Rechner vergleichen;
## Nebenlast (ein zweites Spiel) verfälscht. Fenster, offline, eigenes APPDATA, ohne Ton:
##
##   set TD_OFFLINE=1
##   godot --path . --windowed --resolution 1920x1080 --position 1920,0 --audio-driver Dummy -s werkzeuge/leistungslauf.gd -- <Ausgabeordner> [sek=10] [nur=menue,r1,…]
##
## Szenen: menue, menue_unter, r1 (leeres Feld, Bauphase), r12, r19 (voll bebaut, Welle läuft), r12d, r19d (Draufsicht),
## r19_2d (ohne HD, wie am Handy), brakk5, befehl24. Je Szene ein Bild <szene>.png zum Vergleich und tabelle.md.

const ALLE := ["menue", "menue_unter", "r1", "r12", "r19", "r12d", "r19d", "r19_2d", "brakk5", "befehl24"]

var aus := "user://leistung"
var sek := 10.0
var szenen: Array = ALLE.duplicate()
var i := -1
var s: Node = null
var phase := 0            # 0 = aufbauen, 1 = warten, 2 = messen
var warte := 0.0
var zeiten := PackedFloat64Array()
var zeichnen := PackedFloat64Array()
var gpu := PackedFloat64Array()
var aufrufe := 0.0
var objekte := 0.0
var letzte := 0
var zeilen: PackedStringArray = []
var ansichten: Array[RID] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sek="):
			sek = float(a.get_slice("=", 1))
		elif a.begins_with("nur="):
			szenen = Array(a.get_slice("=", 1).split(","))
		else:
			aus = a
	DirAccess.make_dir_recursive_absolute(aus)
	Nemesis.datei = "user://nemesis_test.json"
	BrakkTutorial.erzwingen = false
	BrakkTutorial.ohne_neustart = true
	Werte.vollbild = false
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	if not Profil.hat_code("allesfrei"):
		Profil.loese_code("allesfrei")
	zeilen.append("| Szene | Bild Median | 95 % | Max | Zeichnen CPU | GPU | Aufrufe | Objekte | Grafikspeicher MB | Texturen MB | SubViewports |")
	zeilen.append("|---|---|---|---|---|---|---|---|---|---|---|")


func _naechste() -> void:
	if s != null:
		s.queue_free()
		s = null
	i += 1
	if i >= szenen.size():
		var f := FileAccess.open(aus.path_join("tabelle.md"), FileAccess.WRITE)
		f.store_string("\n".join(zeilen) + "\n")
		f.close()
		print("\n".join(zeilen))
		print("LEISTUNGSLAUF FERTIG")
		quit()
		return
	phase = 0
	warte = 0.3


func _starte() -> void:
	var name: String = szenen[i]
	seed(7)
	Zufall.gewuenscht = 4242
	OS.set_environment("TD_OHNE_MENUE", "")
	OS.set_environment("TD_DRAUF", "1" if name.ends_with("d") and name.begins_with("r1") and name != "r19_2d" else "")
	OS.set_environment("TD_GRAFIK", "neu" if name == "r19_2d" else "hd")
	Werte.setze_grafik(OS.get_environment("TD_GRAFIK"))
	OS.set_environment("TD_KARTE_NAME", "szenario_order24" if name == "befehl24" else "paulland")
	Werte.lade_karte(OS.get_environment("TD_KARTE_NAME"))
	Werte.setze_anfuehrer("brakk")
	Order24.test_werte = {}
	if name == "befehl24":
		var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
		r.merge({"karte": "3-zitadelle", "brakk_schaden": 0, "ueberleben_sek": 2000, "geheim_ab": 0, "flucht_sek": 2, "jagd_start": 5}, true)
		Order24.test_werte = r
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "" if name.begins_with("menue") else ("brakk" if name == "brakk5" else "normal"))
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	current_scene = s
	s.protokoll_an = false
	if OS.get_environment("TD_FENSTER") != "":   # feste Fenstergröße (Handy-Bilder), z. B. 915x412
		var g := OS.get_environment("TD_FENSTER").split("x")
		DisplayServer.window_set_size(Vector2i(int(g[0]), int(g[1])))
	phase = 1
	warte = 2.0
	set_meta("gebaut", false)


## Volle Bebauung: Wallreihen mit Lücken (Schlangenweg), darauf Stellungen, Türme, Panzer und Tore, dahinter Fabriken.
func _baue(voll: bool) -> void:
	var name: String = szenen[i]
	s.budget = 900000
	s.welle = int(name.trim_prefix("r")) if name.begins_with("r1") else 5
	if not voll:
		return
	var k: Karte = s.karte
	var x0 := Werte.ZONE_SPALTEN + 3
	var n := 0
	for x in range(x0, Werte.SPALTEN - 6, 3):
		for y in range(1, Werte.ZEILEN - 1):
			var z := Vector2i(x, y)
			if (n % 2 == 0 and y >= Werte.ZEILEN - 3) or (n % 2 == 1 and y <= 2) or s.bau_hindernis(z, Karte.WALL) != "":
				continue
			s.baue(z, Karte.WALL, true)
			if y % 4 == 0:
				s.baue(z, Karte.TURM, true)
			elif y % 4 == 2:
				s.baue(z, Karte.STELLUNG, true)
			elif y % 4 == 1:
				s.baue(z, Karte.PANZER, true)
		n += 1
	var typen := ["technogunner", "scharfschuetze", "plasmawerfer"]
	var f := 0
	for x in range(Werte.SPALTEN - 5, Werte.SPALTEN - 1):
		for y in range(2, Werte.ZEILEN - 1, 2):
			var z := Vector2i(x, y)
			if f < 10 and s.bau_hindernis(z, Karte.FABRIK) == "":
				s.baue(z, Karte.FABRIK, true)
				if s.fabriken.has(z):
					s.stelle_um(z, typen[f % 3])
					f += 1
	print("BEBAUUNG %s: %d Felder, %d Fabriken, %d Ausbauten" % [name, k.feld.size(), s.fabriken.size(), k.ausbau.size()])


func _vorbereiten() -> void:
	match szenen[i]:
		"menue", "menue_unter":
			s._menue._titel = false
			s._menue._zeige("haupt" if szenen[i] == "menue" else "brakk")
		"r1":
			_baue(false)
		"brakk5":
			s.budget = 90000
			s.welle = 5
			s.starte_welle(true)
		"befehl24":
			if s.order24 != null:
				s.order24.verrat_ueberspringen = true
		_:
			_baue(true)
			s.starte_welle(true)


func _process(_delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.max_fps = 0
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if paused:
		if s != null and s.get("_hud") != null:
			s._hud.pause_aus()
		paused = false
	var jetzt := Time.get_ticks_usec()
	var ms := (jetzt - letzte) / 1000.0
	letzte = jetzt
	if i < 0:
		_naechste()
		return false
	if s != null and szenen[i] != "menue" and not szenen[i].begins_with("menue"):
		s.leben = 999
		if s.kommandant != null:
			s.kommandant.leben = s.kommandant.max_leben
	warte -= ms / 1000.0
	match phase:
		0:
			if warte <= 0.0:
				_starte()
		1:
			if warte <= 0.0 and not bool(get_meta("gebaut")):
				set_meta("gebaut", true)
				_vorbereiten()
				warte = 14.0 if szenen[i] == "befehl24" else (2.0 if szenen[i].begins_with("menue") or szenen[i] == "r1" else 5.0)
			elif warte <= 0.0:
				phase = 2
				warte = sek
				zeiten.clear()
				zeichnen.clear()
				gpu.clear()
				aufrufe = 0.0
				objekte = 0.0
				ansichten.clear()
				for v: Node in [root as Node] + root.find_children("*", "SubViewport", true, false):
					ansichten.append((v as Viewport).get_viewport_rid())
					RenderingServer.viewport_set_measure_render_time(ansichten[-1], true)
		2:
			zeiten.append(ms)
			var c := RenderingServer.get_frame_setup_time_cpu()
			var g := 0.0
			for r in ansichten:
				c += RenderingServer.viewport_get_measured_render_time_cpu(r)
				g += RenderingServer.viewport_get_measured_render_time_gpu(r)
			zeichnen.append(c)
			gpu.append(g)
			aufrufe += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			objekte += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			if warte <= 0.0:
				_auswerten()
				_naechste()
	return false


func _auswerten() -> void:
	Ruckelwaechter.ueberspringen()   # das Speichern des Bildes ist kein Hänger des Spiels
	root.get_texture().get_image().save_png(aus.path_join(str(szenen[i]) + ".png"))
	var n := zeiten.size()
	zeiten.sort()
	zeichnen.sort()
	gpu.sort()
	var vps: PackedStringArray = []
	var vp_px := 0
	for v: Node in root.find_children("*", "SubViewport", true, false):
		var g := (v as SubViewport).size
		vp_px += g.x * g.y
		vps.append("%dx%d" % [g.x, g.y])
	zeilen.append("| %s | %.2f | %.2f | %.1f | %.2f | %.2f | %d | %d | %.0f | %.0f | %d (%.1f MPx): %s |" % [szenen[i], zeiten[n / 2], zeiten[int(n * 0.95)], zeiten[n - 1],
		zeichnen[n / 2], gpu[n / 2], roundi(aufrufe / n), roundi(objekte / n),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		vps.size(), vp_px / 1000000.0, ", ".join(vps)])
	print(zeilen[-1])
	if OS.get_environment("TD_TEXTUREN") != "":   # größte Texturen im Szenenbaum (Schätzung RGBA8, ohne Mipmaps)
		var tex := {}
		for kn: Node in root.find_children("*", "", true, false):
			_texturen_sammeln(kn, tex, 0)
		var liste: Array = tex.keys()
		liste.sort_custom(func(a: Texture2D, b: Texture2D) -> bool: return a.get_width() * a.get_height() > b.get_width() * b.get_height())
		var summe := 0
		for x: Texture2D in liste:
			summe += x.get_width() * x.get_height() * 4
		var t := FileAccess.open(aus.path_join(str(szenen[i]) + "_texturen.txt"), FileAccess.WRITE)
		t.store_line("%d Texturen im Baum, ~%.1f MB" % [liste.size(), summe / 1048576.0])
		for x: Texture2D in liste.slice(0, 30):
			t.store_line("%.2f MB  %dx%d  %s %s" % [x.get_width() * x.get_height() * 4 / 1048576.0, x.get_width(), x.get_height(), x.resource_path, x.get_class()])
		t.close()


func _texturen_sammeln(o: Object, tex: Dictionary, tiefe: int) -> void:
	if o == null or tiefe > 3:
		return
	for p: Dictionary in o.get_property_list():
		if int(p["type"]) != TYPE_OBJECT or not (int(p["usage"]) & PROPERTY_USAGE_STORAGE):
			continue
		var w: Variant = o.get(p["name"])
		if w is Texture2D and not (w is ViewportTexture):
			tex[w] = true
		elif w is Material or w is SpriteFrames or w is Mesh or w is Theme or w is StyleBox:
			_texturen_sammeln(w, tex, tiefe + 1)
	if o is ShaderMaterial:
		for u: Dictionary in (o as ShaderMaterial).shader.get_shader_uniform_list() if (o as ShaderMaterial).shader != null else []:
			var w2: Variant = (o as ShaderMaterial).get_shader_parameter(u["name"])
			if w2 is Texture2D and not (w2 is ViewportTexture):
				tex[w2] = true
	if o is SpriteFrames:
		var sf := o as SpriteFrames
		for a in sf.get_animation_names():
			for k in sf.get_frame_count(a):
				var f := sf.get_frame_texture(a, k)
				if f != null:
					tex[f] = true
