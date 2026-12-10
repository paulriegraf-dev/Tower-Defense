extends SceneTree
## 9.12. (Paul: Szenario-Bauer gegenchecken): Bilder aller Reiter des Szenario-Editors (Draufsicht, 1280×720).
##   HOME=<leer> godot --path . -s werkzeuge/editor_bilder.gd -- <Ausgabeordner>
var s: Node
var aus := "user://"
var t := 0
const SCHRITTE := [["spielart", ""], ["karte", ""], ["karte", "wirkung"], ["karte", "zu"], ["regeln", ""], ["regeln", "fein"], ["wellen", ""], ["fertig", ""]]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		aus = a[0]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Online.gesperrt = true
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "editor")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)


func _process(_d: float) -> bool:
	t += 1
	if t < 60:
		return false
	var i := (t - 60) / 20
	var ed: SzenarioEditor = s.szenario_editor
	if i >= SCHRITTE.size():
		quit(0)
		return false
	if (t - 60) % 20 == 0:
		ed._reiter = SCHRITTE[i][0]
		ed._feintuning = SCHRITTE[i][1] == "fein"
		if (SCHRITTE[i][1] == "zu") != ed._leiste_zu:
			ed._leiste_umschalten()
		if SCHRITTE[i][1] == "wirkung":
			ed._boden_offen = true
			ed._ueberlagerung = true
			ed._werkzeug = "sumpf"
			for x in range(9, 13):
				for y in range(9, 12):
					s.karte.setze_boden(Vector2i(x, y), "sumpf" if x < 11 else "anhoehe")
			ed._live = true
			root.warp_mouse(Vector2(900, 400))
		if SCHRITTE[i][0] == "wellen":
			ed._zeige_plan()
	if (t - 60) % 20 == 15:
		root.get_viewport().get_texture().get_image().save_png(aus.path_join("ed_%d_%s%s.png" % [i, SCHRITTE[i][0], SCHRITTE[i][1]]))
		print("BILD ", i)
	return false
