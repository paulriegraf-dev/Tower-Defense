extends SceneTree
## 02.12. (UI Block J): Bilder vom Normalmodus-HUD zur Sichtprüfung (grafik=hd). Offline, Fenster ohne Fokus auf dem
## rechten Bildschirm; der echte Mauszeiger bleibt unberührt (Hover über eingespeiste Ereignisse, Feld unter der Maus
## über die abgeleitete main-Klasse unten).
##   TD_OFFLINE=1 godot --path . -s werkzeuge/hudbilder.gd -- <ordner> [1080|720] [normal|sandbox|brakk|irr|anzeigen]

var ordner := "user://hudbilder"
var hoehe := 1080
var teil := "normal"
var s: Node
var bot: BotApi
var _schritt := -1
var _warte := 40
var _liste: Array = []
var _p := Vector2i.ZERO


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		hoehe = int(a[1])
	if a.size() > 2:
		teil = a[2]
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", "hd")
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	DisplayServer.window_set_size(Vector2i(1920 if hoehe >= 1080 else 1280, hoehe))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	BrakkTutorial.erzwingen = false
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("irrtuermer" if teil == "irr" else "brakk")
	Zufall.gewuenscht = 4242
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", {"sandbox": "sandbox", "brakk": "brakk"}.get(teil, "normal"))
	s = load("res://main.tscn").instantiate()
	var ab := GDScript.new()
	ab.source_code = "extends \"res://scripts/main.gd\"\nvar maus_test := Vector2(-9999, -9999)\nfunc maus_welt(_nur_boden: bool = false) -> Vector2:\n\treturn maus_test\n"
	ab.reload()
	s.set_script(ab)
	root.add_child(s)
	s.protokoll_an = false
	bot = BotApi.new(s)
	_liste = {"normal": _normal(), "sandbox": _sandbox(), "brakk": _brakk(), "irr": _irr(), "anzeigen": _anzeigen()}[teil]


func _bild(name: String) -> void:
	var pfad := ordner.path_join("%s_%d.png" % [name, hoehe])
	root.get_texture().get_image().save_png(pfad)
	print("BILD ", pfad)


## Maus nur für die Oberfläche bewegen (UI-Raster 640×360).
func _maus(ui: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = ui * 2.0 * float(root.size.y) / 720.0
	m.global_position = m.position
	root.notification(1010)   # NOTIFICATION_VP_MOUSE_ENTER: das Fenster gilt als „Maus ist drin“
	root.push_input(m)


func _mitte(c: Control) -> Vector2:
	return c.get_global_rect().get_center() / 2.0


func _feld(z: Vector2i) -> void:
	s.maus_test = s.karte.mitte(z)


## Freier Platz nahe der Kartenmitte, abseits des Wegs.
func _platz() -> Vector2i:
	var k: Karte = s.karte
	var beste := Karte.KEINE
	var wert := INF
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 4, Werte.SPALTEN - 5):
			var frei := true
			for dy in range(-2, 3):
				for dx in range(-3, 4):
					var c := Vector2i(x + dx, y + dy)
					if not k.ist_bebaubar(c) or k.pfad.has(c):
						frei = false
			var v := Vector2(x, y).distance_to(Vector2(Werte.SPALTEN, Werte.ZEILEN) / 2.0)
			if frei and v < wert:
				wert = v
				beste = Vector2i(x, y)
	return beste


func _aufbau() -> void:
	s.welle = 7
	s.budget = 3400
	_p = _platz()
	bot.baue(_p + Vector2i(2, -2), "fabrik")
	# fertiger Geschützturm links, seine Stützen sind vergeben
	for d: Vector2i in [Vector2i(-2, 0), Vector2i(-3, 0), Vector2i(-1, 0), Vector2i(-2, -1)]:
		bot.baue(_p + d, "wall")
	print("Platz ", _p, " Turm ", bot.baue(_p + Vector2i(-2, 0), "turm"))
	s.budget = 340
	s.melde("", 0.0)


func _formturm(art: String) -> void:
	s.werkzeug = Karte.TURM
	s._hud.formen_offen = art == ""
	s._hud.formvorlage = art
	s.turm_wunsch = art if not art.begins_with("schild") else ""


func _normal() -> Array:
	return [
		func(): _aufbau(),
		func(): _maus(Vector2(320, 150)),
		func(): _bild("bau"),
		func(): _maus(_mitte(s._hud._oben_rechts[2])),
		func(): _bild("tooltip_uebersicht"),
		func(): _maus(_mitte(s._hud.menue)),
		func(): _bild("tooltip_menue"),
		func(): _maus(_mitte(s._hud.kacheln[Karte.WALL])),
		func(): _bild("tipp_kachel"),
		func():
			_maus(Vector2(320, 150))
			_formturm(""),
		func(): _bild("formleiste"),
		func(): _maus(s._hud._formen.position + Vector2(90, 40)),
		func(): _bild("formleiste_tooltip"),
		func():
			_maus(Vector2(320, 150))
			_formturm("geschuetz")
			_feld(_p + Vector2i(1, 1)),
		func(): _bild("vorschau_fehlt"),
		func():
			for d: Vector2i in [Vector2i(1, 1), Vector2i(1, 0)]:
				bot.baue(_p + d, "wall")
			_formturm("geschuetz")
			_feld(_p + Vector2i(1, 1)),
		func(): _bild("vorschau_teils"),
		func():
			_formturm("geschuetz")
			_feld(_p),
		func(): _bild("vorschau_belegt"),
		func():
			s.budget = 900
			for d: Vector2i in [Vector2i(0, 1), Vector2i(2, 1)]:
				bot.baue(_p + d, "wall")
			_formturm("geschuetz")
			_feld(_p + Vector2i(1, 1)),
		func(): _bild("vorschau_passt"),
		func():
			_formturm("schild2")
			_feld(_p + Vector2i(0, 2)),
		func(): _bild("vorschau_zitadelle"),
		func():
			_formturm("")
			_feld(_p + Vector2i(-1, 0)),
		func(): _bild("stuetze_vergeben"),
		func():
			s.werkzeug = Karte.FREI
			s.maus_test = Vector2(-9999, -9999)
			s.melde("Geschützturm abreißen? Nochmal rechts klicken (+80 Budget zurück).", 60.0),
		func(): _bild("meldung_geld"),
		func(): s.melde("Nicht genug Budget.", 60.0),
		func(): _bild("meldung_warnung"),
		func(): s.melde("Checkpoint 1 verloren! Die nächste Welle startet dort.", 60.0),
		func(): _bild("meldung_verloren"),
		func(): s.melde("Sprenger unterwegs! Sein Ziel blinkt orange.", 60.0),
		func(): _bild("meldung_ereignis"),
		func(): s.melde("Umgestellt auf Scharfschütze. Gilt für die nächste Einheit, die diese Fabrik baut.", 60.0),
		func(): _bild("meldung_neutral"),
		func():
			s.melde("", 0.0)
			s._hud.pause_an(),
		func(): _maus(_mitte(s._hud._pause_knoepfe[0])),
		func(): _bild("pause"),
		func(): s._hud._einstellungsseite(),
		func(): _maus(_mitte(s._hud._pause_knoepfe[0])),
		func(): _bild("pause_einstellungen"),
		func():
			s._hud.pause_aus()
			_maus(Vector2(320, 150))
			s.starte_welle(true)
			_warte = 150,
		func(): _bild("welle"),
		func():
			s._einblendung.abrechnung("RUNDE 7 ÜBERSTANDEN", [["Beute", 96], ["Rundenwert", 40], ["Zinsen", 34]])
			_warte = 60,
		func(): _bild("abrechnung"),
		func():
			s._einblendung.banner("GEGENANGRIFF", "Der Schild ist gefallen", Color("e08a4f"))
			_warte = 25,
		func(): _bild("banner"),
	]


## Gegenüber-Anzeige (Phantom) und Pauls Aufträge – nur zum Zeichnen mit Beispieldaten gefüllt.
func _anzeigen() -> Array:
	return [
		func(): _aufbau(),
		func():
			var h: Node = s._hud
			h._auftrag_zeilen = [
				{"stufe": 0, "name": "Sparfuchs", "pflicht": false, "text": "Beende die Runde mit mindestens 200 Budget", "lohn": "+40 Budget", "stand": "340/200", "zustand": "bereit"},
				{"stufe": 1, "name": "Kein Durchkommen", "pflicht": true, "text": "Kein Gegner erreicht einen Checkpoint", "lohn": "Gratis-Turm", "stand": "", "zustand": "halb"},
				{"stufe": 2, "name": "Blitzsieg", "pflicht": false, "text": "Welle in 40 Sekunden", "lohn": "+90 Budget", "stand": "", "zustand": "nein"}]
			h._miss_auftraege()
			h._ordne_an()
			h._auftraege.queue_redraw()
			s.process_mode = Node.PROCESS_MODE_DISABLED,
		func(): _bild("auftraege"),
		func():
			var h: Node = s._hud
			h._auftrag_zeilen = []
			h._gegenueber_info = {"name": "Klingenfuchs", "portrait": 2}
			h._gegenueber.visible = true
			h._ordne_an()
			h._gegenueber.queue_redraw(),
		func(): _bild("gegenueber"),
	]


func _irr() -> Array:
	return [
		func(): _aufbau(),
		func(): _formturm(""),
		func(): _bild("formleiste_irrtuermer"),
	]


func _sandbox() -> Array:
	return [
		func():
			s.melde("", 0.0)
			s.sandbox_aendere_gegner("sphaere", 3),
		func(): _bild("sandbox"),
		func(): s._sandbox_leiste._offen = false,
		func(): _bild("sandbox_zu"),
	]


func _brakk() -> Array:
	return [
		func():
			for nd: Node in root.find_children("*", "", true, false):
				if nd is BrakkTutorial:
					(nd as BrakkTutorial)._ablehnen()
			if s.ego.anzeige._briefing != null:
				s.ego.anzeige._briefing_los()
			_warte = 110,   # Einflug abwarten
		func(): _maus(Vector2(320, 150)),
		func(): _bild("brakk"),
		func(): _maus(_mitte(s._hud._oben_rechts[1])),
		func(): _bild("brakk_tooltip"),
		func(): s._hud.pause_an(),
		func(): s._hud._einstellungsseite(),
		func(): _bild("brakk_pause_einstellungen"),
	]


func _process(_dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if teil == "brakk":
		s.bauzeit_rest = 999.0
	if paused and s.phase != 0:
		s._hud.pause_aus()   # ohne Fokus öffnet sich im Kampf das Pausenmenü
	if _warte > 0:
		_warte -= 1
		return false
	_schritt += 1
	if _schritt >= _liste.size():
		quit()
		return true
	_warte = 12
	(_liste[_schritt] as Callable).call()
	return false
