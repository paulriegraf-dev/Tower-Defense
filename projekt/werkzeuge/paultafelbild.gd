extends SceneTree
## Bilder zu Pauls Tafeln im Normalspiel: alle Bau-Tafeln (Gacha-Stil), der Kapselautomat in drei Zuständen (Münze und
## Kurbel, Kapsel platzt, Karte; dazu eine sehr seltene Karte), der Kettenwette-Tipp ohne und mit Kombi und die Reihe
## nach dem Kampf als Bildfolge (Abrechnungskarte, Stempel, Beförderung, Koffer). Offline, Fenster ohne Fokus.
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1280x720 --position 2020,60 --fixed-fps 30
##     -s werkzeuge/paultafelbild.gd -- <ordner> [de|en] [1280x720|1920x1080]

var ordner := "user://paultafel"
var sprache := "de"
var groesse := Vector2i(1280, 720)
var s: Node
var schritt := 0
var warte := 40
var orte := {}
var folge := 0
var reihe_t := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		sprache = a[1]
	if a.size() > 2:
		groesse = Vector2i(int(a[2].get_slice("x", 0)), int(a[2].get_slice("x", 1)))
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", "neu")
	OS.set_environment("TD_SPRACHE", sprache)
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
	root.get_texture().get_image().save_png(ordner.path_join("%s_%s_%dx%d.png" % [name, sprache, groesse.x, groesse.y]))


## Feld neben dem Weg (Abstand `abstand`), frei und bebaubar; `ab_x` schiebt die Suche nach rechts.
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


func _klick(art: String) -> void:
	p().tafel.zu()
	p().gewaehlt = Karte.KEINE
	p().bau_klick(orte[art])


func _process(_d: float) -> bool:
	if s._hud != null:
		s._hud.pause_aus()
	if warte > 0:
		warte -= 1
		return false
	var jetzt := schritt
	schritt += 1
	warte = 12
	var t := p().tafel if s.get("paul") != null else null
	match jetzt:
		0:
			DisplayServer.window_set_size(groesse)
			while s.welle < 2:
				s._naechste_bauphase()
			p().tafel.zu()
			p().angebot.clear()
			p().perk_offen = 0
			s.budget = 5000
			s.freie_waelle = 5
			s.baue(_am_weg(Werte.ZONE_SPALTEN + 2, 2), Karte.KOMMANDANT, true)
			var x := Werte.ZONE_SPALTEN + 4
			for art: String in ["maut", "inkasso", "kapsel", "agentur", "boerse"]:
				var z := _am_weg(x, 1 if art == "maut" else 2)
				if z == Karte.KEINE:
					z = _am_weg(Werte.ZONE_SPALTEN + 3, 3)
				if art == "inkasso":
					s.baue(z, Karte.WALL, true)
				_paul_baut(z, art)
				orte[art] = z
				x = z.x + 4
			print("ORTE ", orte)
			warte = 30
		1:
			_klick("maut")
		2:
			_bild("bau_maut")
			_klick("inkasso")
		3:
			_bild("bau_inkasso")
			_klick("agentur")
		4:
			_bild("bau_agentur")
			_klick("boerse")
		5:
			_bild("bau_boerse")
			_klick("kapsel")
		6:
			_bild("bau_kapsel")
			t._kapsel_ziehen()
			p().kapsel_letzte = 1
			t._kapsel_t = 0.42
			warte = 0
		7:
			t._kapsel_t = 0.42
			_bild("kapsel_1_kurbel")
			t._kapsel_t = 0.95
		8:
			_bild("kapsel_2_rollt")
			t._kapsel_t = 1.58
			warte = 1
		9:
			_bild("kapsel_3_platzt")
			t._kapsel_t = 3.0
		10:
			_bild("kapsel_4_karte")
			p().kapsel_letzte = 2
			t._kapsel_t = 3.0
		11:
			_bild("kapsel_5_sehr_selten")
			t.zu()
			p().gewaehlt = Karte.KEINE
			p().perks = {"kettenwette": 1}
			t._leiste_fest = 0
		12:
			_bild("tipp_kettenwette_ohne_kombi")
			p().perks = {"kettenwette": 1, "grosskunde": 1}
			t._leiste_fest = maxi(0, t._getragen().find("kettenwette"))
		13:
			_bild("tipp_kettenwette_mit_kombi")
			t._leiste_fest = -1
			p().perks = {}
			_runde_mit_auftraegen()
		14:
			if int(s.phase) != 0:   # Welle läuft ohne Gegner aus
				schritt = 14
				warte = 0
				return false
			folge = 0
			reihe_t = 0
			warte = 0
		15:
			reihe_t += 1
			schritt = 15
			warte = 0
			if reihe_t % 12 == 1 and folge < 18:
				_bild("reihe_%02d_%s" % [folge, t.nachlauf.stufe if t.nachlauf.laeuft() else t.modus])
				folge += 1
			if (not t.nachlauf.laeuft() and t.modus == "koffer" and t._t > 2.0) or reihe_t > 600:
				_bild("reihe_%02d_koffer" % folge)
				print("BILDER FERTIG")
				quit(0)
	return false


## Runde mit drei erfüllten Bau-Aufträgen und einem Kill-Auftrag, dazu eine Beförderung; die Welle läuft ohne Gegner aus.
func _runde_mit_auftraegen() -> void:
	p().tafel.zu()
	p().angebot = []
	s.starte_welle(true)
	(s.get("_schlange") as Array).clear()
	for g: Variant in s.gegner.duplicate():
		s.gegner_entfernt(g)
	var a := Auftraege.paket(s)
	a.erase("bestand")
	var liste: Array = []
	for i in 3:
		liste.append({"id": "mauerbau", "ziele": [1.0], "budget": 40 + 10 * i, "welle_ok": false, "fertig": ""})
	liste.append({"id": "turmschuetzen", "ziele": [3.0], "budget": 60, "welle_ok": false, "fertig": ""})
	a["liste"] = liste
	a["zaehler"] = {"bau:wall": 5}
	s.auftrag = a
	s.runde_stats = {"turm:geschuetz": {"schaden": 80.0, "kills": 4}}
	s._auftrag_pruefen("welle")
	p().perk_offen = 1
	p().perk_angebot = ["trinkgeld", "zinseszins", "abrissprofi"]
