extends SceneTree
## 2.12. (Block L4): Fenster-Werkzeug für Bilder aus dem Übungsgelände und vom Hilfe-Fenster.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/brakk_hilfefenster.gd -- <ordner> [720|1080]
## Bilder: Frage, Funkspruch, jedes Kapitel, Schalter an/aus, Lichtterminal mit „Hilfe“, Pausenmenü, Hilfe aus der Pause (Classic).

var spiel: Node
var ego: EgoModus
var ordner := "user://hilfe"
var warte := 40
var schritt := 0
var kap := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1920, 1080) if a.size() < 2 or a[1] != "720" else Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	seed(7)
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	BrakkTutorial.direkt = Touch.ohne_maus()   # am Handy (TD_TOUCH=1) ohne Frage, wie aus dem Startmenü
	Profil.setze_einstellung(BrakkTutorial.MERKER, "")
	Werte.setze_anfuehrer("brakk")
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [ordner, name])


func _process(_dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if warte > 0:
		warte -= 1
		return false
	ego = spiel.ego
	if ego == null:
		return false
	warte = 25
	var tut := spiel.tutorial as BrakkTutorial
	match schritt:
		0:
			tut._gezeigt = 10000.0
		1:
			_bild("1_frage")
			if tut._frage:
				tut._weiter()
			warte = 120
		2:
			_bild("2_funkspruch")
			tut._funk_rest = 0.0
			tut._gezeigt = 10000.0
		3:
			_bild("3_schiessstand")
			ego.ringwerk.am_terminal_f()
			warte = 15
		4:
			_bild("4_hilfe_tippt")
			warte = 2
		5:
			ego.hilfe._waehle(kap, false)
			ego.hilfe._gezeigt = 10000.0
			ego.hilfe._text.visible_characters = -1
			warte = 5
		6:
			_bild("5_kapitel_%d" % kap)
			kap += 1
			if kap < ego.hilfe._liste.size():
				schritt = 4
			else:
				tut.schalte_schnell()
				tut.schalte_stufen()
				ego.hilfe._alles_erklaeren()
		7:
			_bild("6_schalter_alles_erklaeren")
			tut.schalte_stufen()
			ego.hilfe._zu_den_ringen()
		8:
			_bild("7_terminal_reiter")
			ego._terminal.visible = false
			spiel._hud.pause_an()
		9:
			_bild("8_pausenmenue")
			tut._schliessen(false)
			BrakkHilfe.oeffne(spiel)
			warte = 90
		10:
			_bild("9_steuerung_aus_pause_classic")
			quit(0)
	schritt += 1
	return false
