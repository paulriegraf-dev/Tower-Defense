extends SceneTree
## 9.12. (Paul): Bilder der Herausforderungs-Seiten im Startmenü – Steckbrief der Karte (mit und ohne Herausforderung),
## Szenarien, Sperr-Tafeln (Brakk-Modus, Phantom-Modus) und die Anführerwahl mit gesperrten Helden (Normal und Brakk-Modus).
## Mit eigenem Benutzerordner starten (frisches Profil: nur Brakk frei).
##   HOME=<leer> godot --path . -s werkzeuge/herausforderung_bilder.gd -- <Ausgabeordner> [BxH]
var m: Startmenue
var schritt := 0
var warte := 30
var aus := "user://"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		aus = a[0]
	var g := (str(a[1]) if a.size() > 1 else "1280x720").split("x")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(int(g[0]), int(g[1])))
	Online.gesperrt = true
	Profil.setze_einstellung("pe_menue", true)
	Profil.setze_gefragt()
	m = Startmenue.new()
	m.maus_test = Vector2(-50, -50)
	root.add_child(m)


func _bild(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(aus.path_join(name + ".png"))
	print("BILD ", name)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	schritt += 1
	match schritt:
		1:
			m._titel = false
			m._wahl_karte = "felsenpass"
			m._zeige("herausforderung")
		50:
			_bild("hf_karte")
			m._wahl_herausforderung = str((Werte.HERAUSFORDERUNGEN[1] as Array)[0])
			m._baue()
		60:
			_bild("hf_karte_herausforderung")
			m._wahl_herausforderung = ""
			m._zeige("szenarien")
		62:
			m._wahl = 1
		100:
			_bild("hf_szenario")
			m._zeige("haupt")
		130:
			m._tafel_auf("brakk")
		160:
			_bild("sperre_brakk")
			m._tafel_zu()
			m._tafel_auf("phantom")
		190:
			_bild("sperre_phantom")
			m._tafel_zu()
			m._zeige_anfuehrer("spielen", Callable())
		230:
			m._wahl = 1
		240:
			_bild("anfuehrer_normal")
			m._zeige_anfuehrer("brakk", Callable(), true)
		280:
			_bild("anfuehrer_brakk")
			quit(0)
	return false
