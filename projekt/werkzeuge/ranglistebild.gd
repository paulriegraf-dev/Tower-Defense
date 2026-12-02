extends SceneTree
## 23.11.: Bilder der Rangliste (Spieler / Phantome) und der Tafel „Plätze voll“ mit Testdaten – ohne Verbindung.
## 01.12. (Block B1): zwei Zustände – „leer“ (neuer Spieler, offline) und „voll“ (Testdaten online) –, Hinweis eines
## Spaltenkopfs und eine Zeile unter der Maus. Nur mit eigenem Benutzerordner und Vollbild aus (einstellungen.cfg) starten.
##   godot --path . --resolution 1280x720 -s werkzeuge/ranglistebild.gd -- <Ausgabeordner> [leer|voll] [Namenszusatz] [BxH]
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
	m = Startmenue.new()
	m.maus_test = Vector2(-50, -50)
	root.add_child(m)

func _daten() -> void:
	if zustand != "voll":
		Online.zustand = "offline"
		Online.listen = {"angriff": [], "verteidigung": []}
		Online.spieler_listen = {"angriff": [], "verteidigung": []}
		return
	Online.zustand = "online"
	var mein := Profil.id()
	var namen := ["Paul", "Mira", "Tobi", "Kaan", "Lena", "Jo", "Sam", "Ida", "Ben", "Uwe", "Rike", "Max"]
	for art in ["angriff", "verteidigung"]:
		var l: Array = []
		var s: Array = []
		for i in namen.size():
			l.append({"id": "%s%d" % [art, i], "datei": "x", "spieler": namen[i], "profil": mein if i == 3 else "p%d" % i, "spalten": 28, "wertung": 9000 - i * 500, "elo": 1250 - i * 22, "spiele": [12, 9, 3, 7, 15, 5, 2, 8, 6, 11, 4, 5][i], "siege": 4, "anfuehrer": "brakk"})
			s.append({"profil": mein if i == 5 else "p%d" % i, "art": art, "spieler": namen[i], "elo": 1180 - i * 17, "spiele": [20, 14, 9, 3, 7, 6, 12, 5, 8, 2, 10, 5][i], "siege": 3})
		Online.listen[art] = l
		Online.spieler_listen[art] = s

func _bild(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(aus.path_join(name + "_" + zustand + zusatz + ".png"))
	print("BILD ", name)

func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	match schritt:
		0:
			m._titel = false
			m._zeige("phantom")
		2:
			_daten()   # nach _zeige: lade_listen setzt den Stand sonst zurück
			m._rang_ansicht = "spieler"; m._rang_reiter = "angriff"
		60:
			_bild("rangliste_spieler_angriff")
			m._rang_ansicht = "phantome"; m._rang_reiter = "verteidigung"
		70:
			_bild("rangliste_phantome_verteidigung")
			m._rang_ansicht = "phantome"; m._rang_reiter = "angriff"
		80:
			_bild("rangliste_phantome_angriff")
			m._rang_ansicht = "spieler"; m._rang_reiter = "verteidigung"
			var sp := m._rang_spalten(Startmenue.TAFEL.position.x + 12.0, Startmenue.TAFEL.end.x - 12.0)
			m.maus_test = Vector2((sp["elo"] as Vector2).x + 10.0, Startmenue.TAFEL.position.y + 56.0)   # Spaltenkopf ELO
		90:
			_bild("rangliste_kopfhinweis")
			if zustand == "voll":
				m.maus_test = Vector2(Startmenue.TAFEL.get_center().x, Startmenue.TAFEL.position.y + 65.0 + 1.5 * Startmenue.RANG_ZEILE)   # Zeile 2 unter der Maus
		100:
			if zustand == "voll":
				_bild("rangliste_zeile_maus")
			m.queue_free()
			var t := EndTafel.new()
			var ebene := CanvasLayer.new()
			root.add_child(ebene)
			ebene.add_child(t)
			var F := Color("e0a060")
			t.zeige({"kicker": "PHANTOM-POOL", "titel": "PLÄTZE VOLL", "titel_farbe": F, "rahmen": F,
				"untertitel": "Du hast schon 3 Verteidigungen im Pool. Welches soll weichen?",
				"punkte": [["wall", "1: Elo 962 · 4 Duelle · vom 19.11.  (schwächstes)"], ["wall", "2: Elo 1034 · 9 Duelle · vom 21.11."], ["wall", "3: Elo 1121 · 6 Duelle · vom 22.11."]],
				"zeilen": ["Dein neues Phantom nimmt den Platz eines alten ein. Das alte kommt ins Archiv.", "Seit dem 23.11. gilt: 3 Plätze. Deine 7 schwächeren älteren Phantome kommen dabei ebenfalls ins Archiv."],
				"knoepfe": [["Ersetze 1", func(): pass, F], ["Ersetze 2", func(): pass, Color("7fd6ff")], ["Ersetze 3", func(): pass, Color("7fd6ff")], ["Behalten", func(): pass, Color("c8ccd4")]]})
		250:
			_bild("plaetze_voll")
			quit()
	schritt += 1
	return false
