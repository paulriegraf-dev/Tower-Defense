extends SceneTree
## Bilder der Phantom-Eliten (1280×720): Draft in Runde 11, Laufband mit Boss-Karte in Runde 14 (Angriff) und
## Vorschau mit Boss in Runde 14 (Verteidigung).
##   TD_OFFLINE=1 godot --path . --position 2020,60 -s werkzeuge/phantomelite_bilder.gd -- <Ausgabeordner> angriff <verteidigung.json>
##   TD_OFFLINE=1 godot --path . --position 2020,60 -s werkzeuge/phantomelite_bilder.gd -- <Ausgabeordner> verteidigung <angriff.json>
var s: Node
var aus := "user://"
var art := "angriff"
var t := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	aus = a[0]
	art = a[1]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(2020, 60))
	Engine.max_fps = 30
	Online.gesperrt = true
	Profil.setze_einstellung("pe_taktik", true)   # ohne Sonde-7-Führung durch den Planer
	OS.set_environment("TD_OHNE_MENUE", "1")
	if art == "angriff":
		OS.set_environment("TD_PHANTOM", a[2])
	else:
		OS.set_environment("TD_PHANTOM_V", _angriff_mit_boss(a[2]))
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)


## Kopie des Angriffs-Phantoms mit Hunde-Akt in Runde 11–14 und Boss-Karte in Runde 14.
func _angriff_mit_boss(pfad: String) -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	for r: Dictionary in d["runden"]:
		var nr := int(r["runde"])
		if nr in [11, 12, 13, 14]:
			r["elite"] = {"typ": "hund", "boss": nr == 14}
		if nr == 14:
			r["trupps"] = [Phantom.boss_trupp("hund")] + (r["trupps"] as Array)
	var ziel := "user://pe2_angriff_bild.json"
	var f := FileAccess.open(ziel, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return ziel


func _bild(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(aus.path_join(name))
	print("BILD ", name)


func _ohne_pause() -> void:
	if paused:
		var hud: Node = s.get("_hud")
		if hud != null and hud.has_method("pause_aus"):
			hud.pause_aus()
		paused = false


func _process(_d: float) -> bool:
	t += 1
	_ohne_pause()
	if art == "angriff":
		var pp: PhantomPartie = s.phantom_partie
		var lb: Laufband = s._laufband
		if t == 40:
			pp.elite = {"folge": {"11": ["hund", "schild", "sani"], "15": ["schwarm", "sphaere", "belagerung"]}, "wahl": {}}
			s._setze_runde(11)
			pp.lade_stand()
			pp.zeige_laufband()
		if t == 60:
			_bild("pe2_draft_r11.png")
			lb._waehle_elite("hund")
			s._setze_runde(14)
			pp.lade_stand()
			pp.zeige_laufband()
			lb._boss_hinzu()
			lb.gewaehlt = -1
			for i in 8:
				lb._fuege_hinzu("hund", lb.plan.size())
		if t == 80:
			_bild("pe2_laufband_boss_r14.png")
			lb.gewaehlt = 0
			lb._neu()
		if t == 95:
			_bild("pe2_laufband_boss_r14_fenster.png")
			quit(0)
		return false
	if t == 40:
		s._setze_runde(13)
		s._naechste_bauphase()
	if t == 70:
		_bild("pe2_verteidigung_vorschau_r14.png")
		quit(0)
	return false
