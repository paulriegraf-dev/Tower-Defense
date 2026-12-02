extends SceneTree
## 2.12. (Block L): Fenster-Werkzeug für Bilder von Himmel und Kulisse in der Ego-Sicht.
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/brakk_kulissenfenster.gd -- <modus> <ordner> [720|1080] [lande]
##
## modus: classic, befehl24, bossarena, uebung (je vier Himmelsrichtungen, schräg nach oben und steil nach oben) oder
## normal (Normalmodus, Draufsicht in HD-2D: ganze Karte und nah – darf sich durch die Kulisse nicht ändern).
## „lande“: statt der Standbilder 2,5 Sekunden Landung als Einzelbilder (für das GIF).
## Rechter Bildschirm, ohne Fokus, Maus frei. Eigenen APPDATA setzen (CLAUDE.md „Tests mit Godot“).

const RICHTUNG := {"west": PI / 2.0, "nord": 0.0, "ost": -PI / 2.0, "sued": PI}

var spiel: Node
var modus := "classic"
var ordner := "user://kulisse"
var lande := false
var warte := 30
var t := -1.0
var n := 0
var plan: Array = []
var bilder: Array[Image] = []
var start_ms := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	modus = a[0] if a.size() > 0 else modus
	ordner = a[1] if a.size() > 1 else ordner
	var hoehe := int(a[2]) if a.size() > 2 else 1080
	lande = a.has("lande")
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1920, 1080) if hoehe >= 1080 else Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	match modus:
		"befehl24", "bossarena":
			OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
			Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
			BrakkBossarena.laeuft = modus == "bossarena"
			main_skript.set("naechster_start", "normal")
		"uebung":
			BrakkTutorial.direkt = true
			main_skript.set("naechster_start", "brakk")
		"normal":
			Werte.setze_grafik("hd")
			main_skript.set("naechster_start", "normal")
		_:
			BrakkTutorial.erzwingen = false
			main_skript.set("naechster_start", "brakk")
	start_ms = Time.get_ticks_msec()
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	if modus == "normal":
		plan = [["ganz", 0.0, 0.0], ["nah", 0.8, 0.0]]
	else:
		for r: String in RICHTUNG:
			plan.append([r, float(RICHTUNG[r]), 0.0])
		plan.append(["west_oben", PI / 2.0, 0.5])
		plan.append(["nord_oben", 0.0, 0.5])
		plan.append(["zenit", PI / 2.0, 1.2])


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [ordner, modus, name])


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if start_ms > 0 and spiel.ego != null and spiel.ego.landung != null and spiel.ego.landung._t > 0.0:
		print("LADEN %s: %d ms vom Aufbau der Szene bis zur Landung" % [modus, Time.get_ticks_msec() - start_ms])
		start_ms = 0
	if warte > 0:
		warte -= 1
		return false
	if modus == "normal":
		return _normal()
	var ego: EgoModus = spiel.ego
	if ego == null:
		return false
	if spiel.tutorial is BrakkTutorial and modus != "uebung":
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	if t < 0.0:
		t = 0.0
		if lande:
			ego.landung.starten()   # von vorn: das Aufnehmen beginnt im Schwarzen
	t += dt
	if lande:
		bilder.append(root.get_texture().get_image())   # erst am Ende speichern, sonst ruckelt die Landung
		if t >= 2.5:
			for i in bilder.size():
				bilder[i].save_png("%s/%s_lande_%04d.png" % [ordner, modus, i])
			print("KULISSE Landung: %d Bilder in %.1f s" % [bilder.size(), t])
			quit(0)
		return false
	if t < 6.0:
		if spiel.order24 != null:
			spiel.order24.verrat_ueberspringen = true
		return false
	var i := int((t - 6.0) / 0.5)
	if i >= plan.size():
		print("KULISSE %s fertig: %d Bilder" % [modus, n])
		quit(0)
		return false
	ego.gier = float(plan[i][1])
	ego.nick = float(plan[i][2])
	ego.brakk.leben = ego.brakk.max_leben
	if i == n and t - 6.0 - i * 0.5 > 0.35:
		_bild(str(plan[i][0]))
		n += 1
	return false


func _normal() -> bool:
	if spiel.hd == null:
		return false
	if t < 0.0:
		t = 0.0
	t += 1.0 / 30.0
	if n >= plan.size():
		quit(0)
		return false
	spiel.hd._tz = maxf(float(plan[n][1]), spiel.hd._z_min)
	spiel.hd._z = spiel.hd._tz
	if t > 2.0 + n:
		_bild(str(plan[n][0]))
		n += 1
	return false
