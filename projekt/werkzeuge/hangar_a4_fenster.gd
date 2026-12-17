extends SceneTree
## Fenster-Werkzeug A4: Rundumbilder der Übungshalle (Brakk-Tutorial) aus allen vier Ecken, dazu Schießstand und Mitte.
##
##   TD_OFFLINE=1 TD_KEIN_MAUSFANG=1 godot --path . -s werkzeuge/hangar_a4_fenster.gd -- <ordner> [schulter]
##
## Rechter Bildschirm, ohne Fokus. Eigenen APPDATA setzen (CLAUDE.md „Tests mit Godot“).

var spiel: Node
var ordner := "user://a4"
var schritt := -1
var warte := 0
var plaetze: Array = []   # [Name, Feld, Blickziel (Feld)]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	seed(7)
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	BrakkTutorial.direkt = true
	BrakkLandung._gesehen = 1
	Werte.setze_anfuehrer("brakk")
	HeldSchulter.speichere("brakk", a.size() > 1 and a[1] == "schulter")
	if Werte.karte_name != "paulland" or not Werte.karte_gross:
		Werte.karte_name = "paulland"
		Werte.setze_karte(true)
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/hangar_%s.png" % [ordner, name])
	if name == "start" and spiel.hd != null:   # Bodenbild der Halle (Zeichenebene der Karte) zum Nachsehen
		(spiel.hd._boden_vp as SubViewport).get_texture().get_image().save_png("%s/hangar_boden.png" % ordner)


func _process(_dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	var ego: EgoModus = spiel.get("ego")
	var tut := spiel.get("tutorial") as BrakkTutorial
	if ego == null or ego.landet() or tut == null or tut._hangar == null or tut._stand_schild == null:
		return false
	if tut._frage:
		tut._weiter()
	if schritt < 0:
		var s := Werte.SPALTEN - 1
		var z := Werte.ZEILEN - 1
		var m := Vector2i(s / 2, z / 2)
		var stand := Vector2.ZERO
		for p: Vector2i in tut._stand:
			stand += Vector2(p)
		stand /= maxf(1.0, float(tut._stand.size()))
		plaetze = [["ecke_nw", Vector2i(1, 1), m], ["ecke_no", Vector2i(s - 1, 1), m], ["ecke_so", Vector2i(s - 1, z - 1), m],
			["ecke_sw", Vector2i(1, z - 1), m], ["rand_w", m, Vector2i(-2, m.y)], ["rand_o", m, Vector2i(s + 2, m.y)],
			["rand_n", m, Vector2i(m.x, -2)], ["rand_s", m, Vector2i(m.x, z + 2)],
			["stand", tut._brakk_zelle(), Vector2i(stand.round())], ["start", tut._brakk_zelle(), m]]
		schritt = 0
		warte = 0
	if schritt >= plaetze.size():   # zum Schluss: schwere Challenge vom Schwer-Feld aus, zwei Bilder
		var feld := Karte.KEINE
		for z: Vector2i in tut._stufen_felder:
			if tut._stufen_felder[z] == "schwer":
				feld = z
		if feld == Karte.KEINE or warte > 200:
			print("A4 hangar fertig")
			quit(0)
			return false
		var ziel: Vector2 = spiel.karte.mitte(tut._stand[tut._stand.size() / 2])
		if warte == 0:
			spiel.kommandant.position = spiel.karte.mitte(feld)
			tut._start_frei = true
		elif warte == 2:
			spiel.kommandant.position = spiel.karte.mitte(feld) - Vector2(tut._ss.richtung) * float(Werte.ZELLE) * 0.6
		var dd: Vector2 = ziel - spiel.kommandant.position
		ego.gier = atan2(-dd.x, -dd.y)
		ego.nick = -0.06
		warte += 1
		if warte == 100 or warte == 160:
			_bild("schwer_%d" % warte)
		return false
	var p: Array = plaetze[schritt]
	var von: Vector2 = spiel.karte.mitte(p[1])
	var nach: Vector2 = spiel.karte.mitte(p[2])
	spiel.kommandant.position = von
	var d := nach - von
	ego.gier = atan2(-d.x, -d.y)   # _vorne = (-sin, -cos): Blick in Richtung d (2D y = 3D z)
	ego.nick = -0.08
	warte += 1
	if warte == 25:
		_bild(str(p[0]))
		schritt += 1
		warte = 0
	return false
