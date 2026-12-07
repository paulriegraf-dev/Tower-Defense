extends SceneTree
## 7.12. (Brutschmiede): Fenster-Werkzeug für Bilder der Myriaden-Fabrik im Überläufer-Verlauf von Befehl 24.
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/brakk_schmiedefenster.gd -- <ordner>
##
## Startet Befehl 24, schaltet direkt auf „Überläufer“, stellt vier Fabriken in die Zone (Takt/Hunde Stufe 1,
## Glut/Belagerungsturm Stufe 2, Gel/Sanitäter Stufe 3, eine ohne Ringfeld) und nimmt sie in vier Zuständen auf:
## bau (0,4 s nach dem Setzen), produktion (Kern 60 %), tor (Tor offen), still (Myriaden-HQ besetzt), dazu nah
## (Glut-Fabrik) stillgelegt und in Produktion.
## Rechter Bildschirm, ohne Fokus, Maus frei. Eigenen APPDATA setzen (CLAUDE.md „Tests mit Godot“).

const FABRIKEN := [[Vector2i(2, 1), "feuerteam", 1], [Vector2i(2, 3), "laser", 2], [Vector2i(2, 5), "plasmagel", 3], [Vector2i(2, 7), "", 0]]
const BRAKK := Vector2i(8, 4)
const NAH := Vector2i(4, 3)   # Nahaufnahme der Glut-Fabrik (2, 3)

var spiel: Node
var ordner := "user://schmiede"
var warte := 30
var t := -1.0
var schritt := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/schmiede_%s.png" % [ordner, name])
	print("SCHMIEDE Bild %s" % name)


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
	var ego: EgoModus = spiel.ego
	if ego == null or spiel.order24 == null:
		return false
	var o: Order24 = spiel.order24
	if spiel.tutorial is BrakkTutorial:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	o.verrat_ueberspringen = true
	ego.brakk.leben = ego.brakk.max_leben
	if t < 0.0:
		t = 0.0
	t += dt
	if t < 5.0:
		return false
	var nah := schritt in [7, 8]
	ego.brakk.position = spiel.karte.mitte(NAH if nah else BRAKK)
	ego.gier = PI / 2.0   # nach Westen, zur Zone
	ego.nick = 0.05 if nah else -0.04
	match schritt:
		0:
			o.geheim = true   # direkt, ohne Funk und Banner (verdecken sonst die Zone)
			var f := ego.brakk.fortschritt
			for e: Array in FABRIKEN:
				var z: Vector2i = e[0]
				if str(e[1]) != "":
					f.felder[str(e[1])] = z
					f.ring_stufen[str(e[1])] = int(e[2])
					if not f.ringe.has(str(e[1])):
						f.ringe.append(str(e[1]))
				o.myr_fabriken[z] = {"typ": o.ueberlaeufer.myr_typ(z), "knoten": null, "guthaben": 0.0, "gezeigt": ""}
			schritt = 1
			t = 5.0
		1:
			if t > 5.4:
				for z: Vector2i in o.myr_fabriken:
					var kn: Variant = o.myr_fabriken[z]["knoten"]
					print("SCHMIEDE %s: %s" % [z, "kein Knoten" if kn == null else "%s %s sichtbar=%s" % [(kn as Node3D).global_position, (kn as Node3D).scale, (kn as Node3D).is_visible_in_tree()]])
				print("SCHMIEDE Kamera %s, Brakk %s" % [ego.hd.kamera.global_position, ego.brakk.position])
				_bild("bau")
				schritt = 2
		2:
			if t > 7.5 and not o.has_meta("uhr_gesetzt"):
				o.set_meta("uhr_gesetzt", true)
				o.ueberlaeufer._myr_uhr = o.wf("myr_takt") * 0.6
			if t > 8.0:
				_bild("produktion")
				schritt = 3
		3:
			if t > 8.5:
				for z: Vector2i in o.myr_fabriken:
					o.myr_fabriken[z]["tor_bis"] = o.zeit + 5.0
				schritt = 4
		4:
			if t > 9.0:
				_bild("tor")
				schritt = 5
		5:
			if t > 9.5:
				o.ueberlaeufer.myr_hq_besetzt = true
				schritt = 6
		6:
			if t > 11.5:
				_bild("still")
				schritt = 7
		7:
			if t > 13.0:
				_bild("still_nah")
				o.ueberlaeufer.myr_hq_besetzt = false
				o.ueberlaeufer._myr_uhr = o.wf("myr_takt") * 0.6
				schritt = 8
		8:
			if t > 14.0:
				_bild("produktion_nah")
				print("SCHMIEDE fertig")
				quit(0)
	return false
