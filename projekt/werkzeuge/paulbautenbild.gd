extends SceneTree
## Bilder zu Pauls Bauten: Leiste nach [8], Vorschau beim Platzieren (baubar/rot), Klick auf Maut, Inkasso und
## Kapselautomat, Aufstieg der Bau-Stufe, im Kampf Münze und fallende Schranke, zuletzt die Übersicht [I]. Offline, Fenster ohne Fokus; die Maus wird nicht angefasst.
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1920x1080 --position 2020,60 --fixed-fps 30
##     -s werkzeuge/paulbautenbild.gd -- <ordner> [neu|hd|klassisch]

var ordner := "user://paulbauten"
var grafik := "neu"
var bot: BotApi
var s: Node
var schritt := 0
var warte := 40
var mz := Karte.KEINE
var iz := Karte.KEINE
var kz := Karte.KEINE
var kampf := 0
var geschossen := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		grafik = a[1]
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", grafik)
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
	bot = BotApi.new(s)


func p() -> PaulModus:
	return s.paul


func _bild(name: String) -> void:
	print("BILD ", name)
	if DisplayServer.get_name() == "headless":
		return
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s.png" % [name, grafik]))


## Feld neben dem Weg (Abstand 1), frei und bebaubar; `ab_x` schiebt die Suche nach rechts.
func _am_weg(ab_x: int, abstand: int = 1) -> Vector2i:
	var k: Karte = s.karte
	for c: Vector2i in k.pfad:
		if c.x < ab_x:
			continue
		for d: Vector2i in [Vector2i(0, -abstand), Vector2i(0, abstand), Vector2i(-abstand, 0), Vector2i(abstand, 0)]:
			var z: Vector2i = c + d
			if k.ist_bebaubar(z) and not k.pfad.has(z) and not p().bauten.has(z) and p().bau_grund(z, "maut") == "":
				return z
	return Karte.KEINE


func _paul_baut(z: Vector2i, art: String) -> void:
	p().platzieren = art
	p()._setzen(z)
	var fig := p().figur()
	if fig == null or fig.bau.is_empty():
		return
	s.kommandant.position = fig.bau["steh"]
	fig.weiter(0.05)
	fig.weiter(float(Werte.FIGUR_PAUL["bauzeit"]) + 0.1)


func _process(_d: float) -> bool:
	if s._hud != null:
		s._hud.pause_aus()
	if warte > 0:
		warte -= 1
		return false
	var jetzt := schritt
	schritt += 1
	warte = 12
	match jetzt:
		0:
			while s.welle < 2:
				s._naechste_bauphase()
			p().tafel.zu()
			p().angebot.clear()
			p().perk_offen = 0
			s.budget = 3000
			var fz := _am_weg(Werte.ZONE_SPALTEN + 2, 2)
			s.baue(fz, Karte.KOMMANDANT, true)
			mz = _am_weg(Werte.ZONE_SPALTEN + 6)
			_paul_baut(mz, "maut")
			s.freie_waelle = 5
			iz = _am_weg(mz.x + 4)
			s.baue(iz, Karte.WALL, true)
			_paul_baut(iz, "inkasso")
			kz = _am_weg(iz.x + 3, 2)
			_paul_baut(kz, "kapsel")
			print("ORT maut=%s inkasso=%s kapsel=%s" % [mz, iz, kz])
			warte = 30
		1:
			p().taste_8()
		2:
			_bild("1_leiste")
			p().laden_waehlen("schwein")
			p().feld_bild.maus_test = s.karte.mitte(_am_weg(mz.x + 1, 2))
		3:
			_bild("2_vorschau_ok")
			p().feld_bild.maus_test = s.karte.mitte(iz)   # dort steht schon das Inkassobüro
		4:
			_bild("2_vorschau_rot")
			p().feld_bild.maus_test = Vector2.INF
			p().werkzeug_aus()
			p().bau_klick(mz)
		5:
			_bild("3_maut_wirkung")
			p().bau_klick(iz)
		6:
			_bild("4_inkasso_wirkung")
			p().gewaehlt = Karte.KEINE
			p().bau_klick(kz)
		7:
			_bild("5_kapsel_tafel")
			p().tafel.zu()
			p().stufe = 4
			p()._bilder_neu()
			p().feld_bild.aufstieg = 3
		8:
			_bild("6_aufstieg")
			s.starte_welle(true)
			p().bau_klick(mz)
		100:
			s._lexikon.visible = true
			warte = 20
		101:
			if not Profil.hat_code("allesfrei"):   # eigener APPDATA: Paul sonst in der Übersicht gesperrt
				Profil.loese_code("allesfrei")
			s._lexikon.visible = false
			s._lexikon.visible = true
			var lx: Lexikon = s._lexikon
			lx._modus = 0
			lx._reiter = 4
			var liste: Array = lx._daten[4]
			for k in liste.size():
				if str(liste[k]["name"]).contains("Paul"):
					lx._wahl[4] = k
			lx._scroll = 99999.0
			warte = 20
		102:
			_bild("9_lexikon")
			quit(0)
		_:
			schritt = jetzt   # im Kampf bleiben, bis beide Bilder da sind
			warte = 0
			kampf += 1
			var fb := p().feld_bild
			if not fb._flug.is_empty() and not geschossen.has("m"):
				geschossen["m"] = true
				_bild("7_maut_muenze")
			for b: Dictionary in fb._baeume:
				if float(b["t"]) > 0.15 and not geschossen.has("s"):
					geschossen["s"] = true
					_bild("8_schranke_faellt")
			if kampf > 1500 or geschossen.size() >= 2:
				print("BILDER FERTIG %s" % str(geschossen.keys()))
				schritt = 100
				warte = 5
	return false
