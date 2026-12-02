extends SceneTree
## 2.12. (Block R1): Das Spielfeld zeichnet sich nur noch bei Änderung neu – wird dabei nichts vergessen? Nach jeder Aktion
## (bauen, ausbauen, abreißen, Werkzeug wählen, anklicken, beschädigen, Checkpoint verlieren …) vergleicht der Test das Bild,
## das im Spiel gerade steht, mit einem erzwungenen vollen Neuzeichnen: Es muss Punkt für Punkt gleich sein.
## Das Netz (viermal je Sekunde alles neu) ist dafür abgeschaltet, Pulsieren und laufende Pfeile ebenso.
##
##   set TD_OFFLINE=1
##   godot --path . --windowed --resolution 1280x720 --position 1920,0 --audio-driver Dummy -s werkzeuge/neuzeichnentest.gd -- [2d]
##
## Am Ende „TEST NEUZEICHNEN OK“ oder die Fehler (Bilder der Abweichung in user://neuzeichnen/).

var s: Node
var k: Karte
var fehler: Array[String] = []
var zwei_d := false
var n := 0
var warte := 0
var schritt := -1
var phase := 0
var a_bild: Image
var schritte: Array = []
var wall := Vector2i.ZERO
var fab := Vector2i.ZERO


func _initialize() -> void:
	zwei_d = "2d" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("user://neuzeichnen")
	OS.set_environment("TD_GRAFIK", "neu" if zwei_d else "hd")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_grafik(OS.get_environment("TD_GRAFIK"))
	Werte.vollbild = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	BrakkTutorial.erzwingen = false
	Zufall.gewuenscht = 4242
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	current_scene = s
	s.protokoll_an = false


func _plan() -> void:
	s.budget = 90000
	s.welle = 11
	k.schild = false
	k.zeige_pfad_kraeftig = false
	var frei := func(typ: int, ab: Vector2i) -> Vector2i:
		for y in range(ab.y, Werte.ZEILEN - 1):
			for x in range(ab.x, Werte.SPALTEN - 2):
				if s.bau_hindernis(Vector2i(x, y), typ) == "" and not k.pfad.has(Vector2i(x, y)):
					return Vector2i(x, y)
		return Karte.KEINE
	schritte = [
		["Erdwälle", func() -> void:
			wall = frei.call(Karte.WALL, Vector2i(Werte.ZONE_SPALTEN + 3, 2))
			for i in 4:
				s.baue(wall + Vector2i(i, 0), Karte.WALL, true)],
		["Stellung", func() -> void: s.baue(wall, Karte.STELLUNG, true)],
		["Wallpanzer", func() -> void: s.baue(wall + Vector2i(1, 0), Karte.PANZER, true)],
		["Turm", func() -> void: s.baue(wall + Vector2i(2, 0), Karte.TURM, true)],
		["Tor", func() -> void: s.baue(wall + Vector2i(3, 0), Karte.TOR, true)],
		["Fabrik", func() -> void:
			fab = frei.call(Karte.FABRIK, Vector2i(Werte.SPALTEN - 8, 8))
			s.baue(fab, Karte.FABRIK, true)],
		["Fabrik umgestellt", func() -> void: s.stelle_um(fab, "scharfschuetze")],
		["Fabrikstufe", func() -> void: k.fabrik_stufe[fab] = 1],
		["Fabrik beschädigt", func() -> void: k.leben[fab] = float(k.leben[fab]) * 0.5],
		["Fabrik ausgefallen", func() -> void: k.ausgefallen[fab] = true],
		["Fabrik wieder da", func() -> void:
			k.ausgefallen.erase(fab)
			k.leben[fab] = k.max_leben(Karte.FABRIK)],
		["Baufortschritt", func() -> void: k.fortschritt[fab] = 0.4],
		["Wall angeknackst", func() -> void: k.leben[wall] = float(k.leben[wall]) * 0.4],
		["Turm angeklickt", func() -> void: k.auswahl = wall + Vector2i(2, 0)],
		["Auswahl weg", func() -> void: k.auswahl = Karte.KEINE],
		["Blinde Felder", func() -> void: k._sicht_blind.append(wall + Vector2i(0, 2))],
		["Blinde Felder weg", func() -> void: k._sicht_blind.clear()],
		["Checkpoint aktiv", func() -> void: k.cp_aktiv = not k.cp_aktiv],
		["Checkpoint halb eingenommen", func() -> void: k.cp_einnahme[0] = Werte.EINNAHME_SEK * 0.5],
		["Wall abgerissen", func() -> void: s.reisse_ab(wall + Vector2i(1, 0))],
		["Vorschau Erdwall", func() -> void: _werkzeug(Karte.WALL)],
		["Vorschau weg", func() -> void: _werkzeug(Karte.FREI)],
		["Vorschau Fabrik", func() -> void: _werkzeug(Karte.FABRIK)],
		["Vorschau Batterie", func() -> void: _werkzeug(Karte.BATTERIE)],
		["Vorschau weg 2", func() -> void: _werkzeug(Karte.FREI)],
		["Fabrik abgerissen", func() -> void: s.reisse_ab(fab)],
	]


## Vorschau direkt auf ein festes Feld setzen (main.gd sucht sonst je Bild das Feld unter der Maus).
func _werkzeug(typ: int) -> void:
	s.werkzeug = Karte.FREI
	k.vorschau_pfad.clear()
	k.setze_vorschau(wall + Vector2i(0, 3) if typ != Karte.FREI else Karte.KEINE, typ, true)
	k.vorschau_pfad.clear()


func _bild() -> Image:
	if zwei_d:
		return root.get_texture().get_image()
	return s.hd._boden_vp.get_texture().get_image()


func _alles_neu() -> void:
	for n2: Node in [k as Node] + k.find_children("*", "Node2D", true, false):
		(n2 as CanvasItem).queue_redraw()


func _process(_d: float) -> bool:
	if paused:
		s._hud.pause_aus()
		paused = false
	n += 1
	if n < 60:
		return false
	if n == 60:
		k = s.karte
		_plan()
		s.set_process(false)   # main.gd setzt sonst je Bild die Vorschau unter der Maus
		if zwei_d:
			s._hud.wurzel.visible = false
		return false
	k._netz_rest = 1.0e9
	if s.hd != null:
		s.hd._vp_netz = 1.0e9
	match phase:
		0:
			schritt += 1
			if schritt >= schritte.size():
				print("TEST NEUZEICHNEN OK" if fehler.is_empty() else "TEST NEUZEICHNEN: %d Fehler: %s" % [fehler.size(), str(fehler)])
				quit(0 if fehler.is_empty() else 1)
				return true
			(schritte[schritt][1] as Callable).call()
			k.schild = false
			phase = 1
			warte = 40   # der Gegnerweg rechnet sich nach dem Bauen noch um
		1:
			warte -= 1
			if warte <= 0:
				phase = 4
		4:
			a_bild = _bild()
			_alles_neu()
			phase = 5
		5, 6:
			phase += 1
		7:
			_vergleiche(str(schritte[schritt][0]), a_bild, _bild())
			phase = 0
	return false


func _vergleiche(name: String, a: Image, b: Image) -> void:
	var da := a.get_data()
	var gleich := da == b.get_data()
	print("%s %s" % ["OK  " if gleich else "FEHL", name])
	if not gleich:
		fehler.append(name)
		a.save_png("user://neuzeichnen/%02d_a.png" % schritt)
		b.save_png("user://neuzeichnen/%02d_b.png" % schritt)
