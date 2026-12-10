extends SceneTree
## 9.12. (Szenario-Bauer B4): Speichern mit Vorschaubild – danach Schritt „Spielart“ (Weiterbauen mit Bild) und „Fertig“,
## dann im Startmenü der Steckbrief der eigenen Karte (Schwierigkeit, Autor, Medaille).
##   HOME=<leer> godot --path . -s werkzeuge/editor_speichern_bild.gd -- <Ausgabeordner>
var s: Node
var aus := "user://"
var t := 0
var m: Startmenue


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		aus = a[0]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Online.gesperrt = true
	Profil.setze_einstellung("pe_menue", true)
	Profil.setze_gefragt()
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "editor")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)


func _bild(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(aus.path_join(name + ".png"))
	print("BILD ", name)


func _process(_d: float) -> bool:
	t += 1
	var ed: SzenarioEditor = s.szenario_editor if is_instance_valid(s) else null
	match t:
		50:
			SzenarioEditor.entwurf["name"] = "Bruecke im Sumpf"
			SzenarioEditor.entwurf["beschreibung"] = "Ein schmaler Uebergang, links Sumpf, rechts Fels."
			for x in range(8, 14):
				for y in range(2, 6):
					s.karte.setze_gelaende(Vector2i(x, y), "fels")
			for x in range(8, 14):
				for y in range(9, 12):
					s.karte.setze_boden(Vector2i(x, y), "sumpf")
			ed._setze_haerte("hart")
			(SzenarioEditor.entwurf["regeln"] as Dictionary)["wellenstil"] = "gepanzert"
			ed._geaendert()
		70:
			ed._speichern()
		90:
			ed._reiter = "spielart"
		100:
			_bild("bauer_spielart_weiterbauen")
			ed._reiter = "fertig"
		110:
			_bild("bauer_fertig")
			print("VORSCHAU ", FileAccess.file_exists(Werte.EIGENE_KARTEN + SzenarioEditor.datei + ".png"))
			Profil.setze_einstellung("medaille:" + SzenarioEditor.datei, 2)
			m = Startmenue.new()
			m.maus_test = Vector2(-50, -50)
			root.add_child(m)
		120:
			m._titel = false
			m._wahl_karte = SzenarioEditor.datei
			m._zeige("herausforderung")
		170:
			_bild("menue_eigene_karte")
			quit(0)
	return false
