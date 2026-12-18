extends SceneTree
## Bilder zu Pauls Roguelike-Ausbau: Beförderung vor dem Koffer (Stempel zählen, Karten, Hover mit Kombis),
## Koffer mit Sonnenbrille III und verlängerter Kette, Kapselautomat (Fall, Aufplatzen, Ergebnis), Börsen-Tafel.
##   TD_OFFLINE=1 godot --path . --windowed --resolution 1920x1080 --fixed-fps 30 -s werkzeuge/paul_a3_bild.gd -- <ordner>

var ordner := "user://paul_a3"
var s: Node
var schritt := 0
var warte := 40
var kz := Karte.KEINE
var sz := Karte.KEINE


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


func _frei(ab_x: int) -> Vector2i:
	var k: Karte = s.karte
	for c: Vector2i in k.pfad:
		if c.x < ab_x:
			continue
		for d: Vector2i in [Vector2i(0, -2), Vector2i(0, 2)]:
			var z: Vector2i = c + d
			if k.ist_bebaubar(z) and not k.pfad.has(z) and not p().bauten.has(z) and p().bau_grund(z, "kapsel") == "":
				return z
	return Karte.KEINE


func _setze(z: Vector2i, art: String) -> void:
	s.budget = int(s.budget) + int(Werte.PAUL_LADEN[art]["preis"])
	p().bau_fertig(z, art)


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
			while s.welle < 16:
				s._naechste_bauphase()
			p().tafel.zu()
			p().angebot.clear()
			s.budget = 2500
			kz = _frei(Werte.ZONE_SPALTEN + 4)
			_setze(kz, "kapsel")
			sz = _frei(kz.x + 3)
			_setze(sz, "boerse")
			for id: String in ["steuertrick", "steuertrick", "steuertrick", "kettenwette", "mischmeister", "grossbaustelle", "abrissprofi", "trinkgeld"]:
				p().perks[id] = int(p().perks.get(id, 0)) + 1
			p().marken = 0
			p().stufe = 3
			p().perk_offen = 1
			p().perk_angebot = ["vorkasse", "provision", "dividende"]
			p().richtung_zahl = {"bau": 6, "taktik": 3, "risiko": 1}   # Rangleiste, Farbpunkte und vertagte Gabelung im Koffer
			p().gabel_offen = ["bau"]
			p().gabel_spaeter = ["bau"]
			p().bauphase()   # erst die Beförderung, dann der Koffer
			warte = 75
		1:
			_bild("1_befoerderung_zaehlt")
			warte = 150
		2:
			_bild("2_befoerderung_karten")
			p().tafel._hover = 1
			warte = 6
		3:
			_bild("3_perk_hover_kombi")
			p().tafel._hover = -1
			p().perk_waehlen("vorkasse")
			p().tafel.zu()   # öffnet den Koffer (koffer_danach)
			warte = 240
		4:
			_bild("4_koffer_sonnenbrille")
			while p().wahl_rest > 0 and not p().angebot.is_empty():
				p().karte_nehmen(0)
			p().tafel._t = PaulTafel.T_AUF + 0.5
			warte = 20
		5:
			_bild("5_kette_offen")
			p().kette_schliessen()
			p().tafel.zu()
			p().bau_klick(kz)
			warte = 10
		6:
			p().tafel._bau_text = p().kapsel_ziehen()
			p().tafel._kapsel_t = 0.0
			p().tafel._kapsel_offen = false
			warte = 6
		7:
			_bild("6_kapsel_faellt")
			warte = 12
		8:
			_bild("7_kapsel_auf")
			warte = 20
		9:
			_bild("8_kapsel_ergebnis")
			p().tafel.zu()
			p().bau_klick(sz)
			warte = 12
		10:
			_bild("9_boerse")
		11:
			quit()
	return false
