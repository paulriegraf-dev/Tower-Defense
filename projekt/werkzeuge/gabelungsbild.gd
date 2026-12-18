extends SceneTree
## Bilder zu Pauls Gabelung, Koffer und Serie beim Abhaken: Wahlmoment (zwei Richtungen, Wahl gestempelt), Koffer mit
## markierten Akten, Koffer mit vertagter Gabelung, Auftragsliste mit „[K] Koffer“, Stempelreihe mit „×5“.
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1920x1080 --position 1920,0 --fixed-fps 30
##     -s werkzeuge/gabelungsbild.gd -- <ordner> [de|en]

var ordner := "user://gabelung"
var sprache := "de"
var s: Node
var schritt := 0
var warte := 40


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		sprache = a[1]
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", "neu")
	OS.set_environment("TD_SPRACHE", sprache)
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
	Sprache.setze(sprache)
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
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
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s.png" % [name, sprache]))


func _akten(ids: Array) -> Array:
	return ids.map(func(id: String) -> Dictionary: return Auftraege.lauf_neu(s, Auftraege.eintrag(id)))


func _process(_d: float) -> bool:
	if s._hud != null:
		s._hud.pause_aus()
	if warte > 0:
		warte -= 1
		return false
	var jetzt := schritt
	schritt += 1
	warte = 10
	match jetzt:
		0:
			while s.welle < 12:
				s._naechste_bauphase()
			p().tafel.zu(false)
			s.budget = 1850
			p().perk_offen = 0
			p().richtung_zahl = {"bau": 6, "kampf": 6, "risiko": 1}
			p().gabel_offen = ["bau", "kampf"]
			p().gabel_spaeter = []
			p().bauphase()
			p().angebot = _akten(["gleichschritt", "turmrekord", "firmenlogo", "schraeglage"])
			p().tafel.gabel.auf("bau")
			warte = 50
		1:
			_bild("1_gabelung_bau")
			p().tafel._hover = 0
			p().tafel.gabel.waehle(0)
			warte = 12
		2:
			_bild("2_gabelung_gewaehlt")
			warte = 60
		3:
			_bild("3_gabelung_kampf")
			p().tafel._hover = -1
			p().tafel.gabel_vertagen()
			warte = 80
		4:
			_bild("4_koffer_architekt_hinweis")
			p().tafel.gabel_aus_koffer()
			p().tafel.gabel.waehle(0)
			warte = 100
		5:
			_bild("5_koffer_beide")
			p().karte_nehmen(3)
			p().tafel.zu()
			warte = 20
		6:
			_bild("6_liste_koffer")
			p().angebot = []
			p().wahl_rest = 0
			s._hud._auftrag_ab = 0
			for i in 7:
				p().tafel.nachlauf._reihe.append([[tr("ERLEDIGT"), Color("257c4e"), false, i % 4, tr("Mauerbau")], 120])
			p().tafel.nachlauf.stufe = "vor"
			p().tafel.nachlauf._t = 0.0
			warte = 0
		7:
			if p().tafel.nachlauf._gezeigt < 5:
				schritt -= 1
				warte = 0
				return false
			warte = 5
		8:
			_bild("7_serie_x5")
			p().tafel.nachlauf._reihe.clear()
			p().tafel.nachlauf.stufe = ""
			p().tafel.stempel_leeren()
			p().perks = {"trinkgeld": 3, "kettenwette": 2, "provision": 1, "goldkugeln": 2, "dividende": 1}
			s.auftrag["liste"] = _akten(["schraeglage", "gleichschritt", "firmenlogo", "turmrekord", "mauerbau", "fundament", "turmfieber",
				"neuordnung", "aufruestung", "turmpark", "panzertausch", "unterschrift"])
			s.auftrag["liste"][1]["fertig"] = "ja"
			s.auftrag["liste"][4]["fertig"] = "nein"
			p().angebot = _akten(["kopfjagd"])
			p().wahl_rest = 1
			warte = 60
		9:
			_bild("8_liste_lang")
			var h: Node = s._hud
			print("LISTE unten %.0f von %.0f, gekürzt %d von %d" % [h._auftraege.position.y + h._auftraege.size.y, h.AUFTRAG_UNTEN,
				h._auftrag_zeilen.filter(func(z: Dictionary) -> bool: return z["kurz"]).size(), h._auftrag_zeilen.size()])
			h._auftrag_unter = h._auftrag_zeilen.size() - 1   # wie unter der Maus
			h.set_process(false)
			h._auftraege.queue_redraw()
			s.set_process(false)
			warte = 3
		10:
			_bild("9_liste_hover")
			quit()
	return false
