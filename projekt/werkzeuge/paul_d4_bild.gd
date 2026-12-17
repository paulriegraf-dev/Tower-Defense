extends SceneTree
## Bilder zu den Gegnertyp-, Elite-, Tor- und Zonen-Akten: Koffer mit Rangleiste und Risiko-Stempel,
## dann die Karte mit eingefärbtem Kartendrittel eines laufenden Zonen-Auftrags.
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1920x1080 --fixed-fps 30 -s werkzeuge/paul_d4_bild.gd -- <ordner>

var ordner := "user://paul_d4"
var s: Node
var schritt := 0
var warte := 40


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", "neu")
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	BrakkTutorial.erzwingen = false
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	Werte.setze_anfuehrer("paul")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	s = load("res://main.tscn").instantiate()
	root.add_child(s)


func p() -> PaulModus:
	return s.paul


func _bild(name: String) -> void:
	print("BILD ", name)
	if DisplayServer.get_name() == "headless":
		return
	root.get_texture().get_image().save_png(ordner.path_join("%s.png" % name))


func _wahnsinn() -> Dictionary:
	for a: Dictionary in Auftraege.LISTE:
		if int(a["stufe"]) == 3 and not a.has("rang") and not bool(a.get("police", false)) and not a.has("braucht"):
			return a
	return {}


func _process(_d: float) -> bool:
	if s._hud != null:
		s._hud.pause_aus()
	if warte > 0:
		warte -= 1
		return false
	var jetzt := schritt
	schritt += 1
	match jetzt:
		0:
			while s.welle < 12:
				s._naechste_bauphase()
			p().tafel.zu()
			s.budget = 2500
			p().richtung_zahl = {"kampf": 6, "taktik": 3, "risiko": 2}
			p().spezial = {"kampf": "scharfschuetze"}
			warte = 20
		1:
			var wahn := Auftraege.lauf_neu(s, _wahnsinn())
			wahn["risiko"] = "boss"
			p().angebot = [Auftraege.lauf_neu(s, Auftraege.eintrag("kopfjagd")), Auftraege.lauf_neu(s, Auftraege.eintrag("frontabschnitt")), wahn]
			p().wahl_rest = 2
			p().tafel.koffer_auf()
			warte = 90
		2:
			_bild("1_koffer_risiko_rangleiste")
			p().karte_nehmen(1)
			p().karte_nehmen(0)
			p().tafel.zu()
			warte = 40
		3:
			_bild("2_karte_drittel")
			quit()
			return true
	return false
