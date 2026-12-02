extends SceneTree
## 24.11.: Bilder der Spielerkarte, der Bilanz im Phantom-Menü und der Profilseite mit Testdaten – ohne Verbindung.
## 01.12. (Block B): zwei Zustände – „leer“ (neuer Spieler, offline) und „voll“ (Testdaten online und im Profil) –,
## dazu die Brakk-Modus-Ansicht des Profils mit und ohne letzten Sieg, Held-Wechsel und der Rang-Tooltip.
## Nur mit eigenem Benutzerordner starten (schreibt Testdaten ins Profil), Vollbild vorher in einstellungen.cfg aus.
##   godot --path . --resolution 1280x720 -s werkzeuge/bilanzbild.gd -- <Ausgabeordner> [leer|voll] [Namenszusatz]
var m: Startmenue
var schritt := 0
var warte := 30
var aus := "user://"
var zustand := "voll"
var zusatz := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		aus = a[0]
	if a.size() > 1:
		zustand = a[1]
	if a.size() > 2:
		zusatz = a[2]
	if a.size() > 3:   # Fenstergröße fest (sonst nimmt das Fenster die Bildschirmgröße)
		var g := str(a[3]).split("x")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(int(g[0]), int(g[1])))
	Online.gesperrt = true
	Profil.setze_einstellung("pe_menue", true)
	Profil.setze_gefragt()
	if zustand == "voll":
		_profil_daten()
	m = Startmenue.new()
	m.maus_test = Vector2(-50, -50)   # der echte Zeiger (z. B. über dem Fenster) soll nichts hervorheben
	root.add_child(m)

## Testdaten im Profil: Statistik, Lieblinge, Brakk-Modus (Brakk und Sonde 7 mit Sieg, Irrtürmer ohne).
func _profil_daten() -> void:
	Profil.setze_name("Kaan")
	Profil.loese_code("allesfrei")
	Profil._lade()
	var st: Dictionary = Profil._d["stat"]
	st["partien"] = 37
	st["siege"] = 12
	st["spielzeit"] = 12 * 3600 + 34 * 60 + 12
	st["kills"] = 8421
	st["angriffe"] = 9
	Profil._d["kills"] = {"einheit:technogunner": 2210, "einheit:sanitaeter": 340, "turm:geschuetz": 1980, "turm:lanze": 870, "brakk": 120}
	var hoehe := [["Meiste Kills in einer Runde", "41 (Runde 17)"], ["Rollen", "88"], ["Zeit auf den Wällen", "312 s"]]
	Profil._d["stat"]["brakk_siege"] = 4
	Profil._d["e_brakk_ringe"] = {"laser": 3, "durchschuss": 2, "bollwerk": 1}
	Profil._d["e_brakk_titel"] = {"Lichtmagier": 3, "Akrobat": 1}
	Profil._d["e_brakk_letzter_sieg"] = {"anfuehrer": "brakk", "stufe": 8, "sekunden": 1694.0, "leben": 11, "max_leben": 15,
		"titel": "Lichtmagier", "titel_grund": "mehr als ein Drittel von Brakks Schaden aus Fähigkeiten",
		"ringe": [["laser", 3], ["durchschuss", 2], ["bollwerk", 1]], "anteile": {"brakk": 5200.0, "truppen": 3100.0, "tuerme": 1700.0},
		"quellen": {}, "hoehepunkte": hoehe, "datum": "2026-11-29"}
	Profil._d["stat"]["brakk_siege_sonde7"] = 1
	Profil._d["e_brakk_ringe_sonde7"] = {"minigun": 1}
	Profil._d["e_brakk_titel_sonde7"] = {"Allrounder": 1}
	Profil._d["e_brakk_letzter_sieg_sonde7"] = {"anfuehrer": "sonde7", "stufe": 6, "sekunden": 2011.0, "titel": "Allrounder",
		"titel_grund": "von allem etwas", "ringe": [["minigun", 2]],
		"hoehepunkte": [["Meiste Kills in einer Runde", "29 (Runde 19)"], ["Teleports", "57"], ["Zeit in der Luft", "140 s"]], "datum": "2026-11-30"}

func _online_daten() -> void:
	Online.zustand = "online"
	var mein := Profil.id()
	var namen := ["Paul", "Mira", "Tobi", "Kaan", "Lena", "Jo", "Sam", "Ida", "Ben", "Uwe", "Rike", "Max"]
	for art in ["angriff", "verteidigung"]:
		var l: Array = []
		var s: Array = []
		for i in namen.size():
			l.append({"id": "%s%d" % [art, i], "datei": "x", "spieler": namen[i], "profil": mein if i == 3 else "p%d" % i, "spalten": 28, "wertung": 9000 - i * 500, "elo": 1250 - i * 22, "spiele": 8, "siege": 4, "anfuehrer": "brakk"})
			var spiele: int = [20, 14, 9, 3, 7, 6, 12, 5, 8, 7, 10, 5][i]
			s.append({"profil": mein if i == 5 else "p%d" % i, "art": art, "spieler": namen[i], "elo": 1180 - i * 17, "elo_max": 1210 - i * 12, "spiele": spiele,
				"siege": [9, 7, 5, 1, 4, 3, 6, 2, 3, 2, 4, 2][i] * (2 if art == "angriff" else 1), "duelle": spiele * (3 if art == "angriff" else 1)})
		Online.listen[art] = l
		Online.spieler_listen[art] = s

## Maus auf einen Punkt im UI-Raster (640×360) – nur fürs Menü, der echte Mauszeiger bleibt, wo er ist.
func _maus_auf(ui: Vector2) -> void:
	m.maus_test = ui

func _bild(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(aus.path_join(name + "_" + zustand + zusatz + ".png"))
	print("BILD ", name)

func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	match schritt:
		0:
			m._titel = false
			m._erststart = false
			if zustand == "voll":
				_online_daten()
			else:
				Online.zustand = "offline"
			m._zeige("profil")
		40:
			_bild("profil_gesamt")
			if zustand == "voll":
				_maus_auf(m._rang_pille_rect_fuer(12).get_center())   # 12 Siege
		60:
			if zustand == "voll":
				_bild("profil_rangtipp")
			_maus_auf(Vector2(-50, -50))
			m._profil_ansicht_umschalten()
		90:
			_bild("profil_brakk")   # Brakk: voll mit letztem Sieg, leer ohne
			if zustand == "voll":
				m._profil_held()   # → Irrtürmer (ohne Sieg)
		110:
			if zustand == "voll":
				_bild("profil_brakk_irrtuermer")
				m._profil_held()   # → Sonde 7 (mit Sieg)
		130:
			if zustand == "voll":
				_bild("profil_brakk_sonde7")
			m._zeige("haupt")
		150:
			m._zeige("profil")   # wieder geöffnet: Gesamtübersicht
		240:
			_bild("profil_wieder")
			m._zeige("phantom")
			if zustand == "voll":
				_online_daten()   # 01.12. (Block B1): lade_listen setzt den Stand sonst auf leer zurück
		280:
			m.maus_test = m._bilanz_rect.get_center()   # Bilanz unter der Maus
		290:
			_bild("bilanz_maus")
			m.maus_test = Vector2(-50, -50)
		300:
			_bild("bilanz_menue")
			m._karte_profil = Profil.id()
		320:
			_bild("karte_eigen")
			quit()
	schritt += 1
	return false
