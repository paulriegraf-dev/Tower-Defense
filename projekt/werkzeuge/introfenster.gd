extends SceneTree
## Fenstertest Rogue-Intro (kein headless): spielt Landung, Gang, Gespräch und Übergabe ab, ein Bild je Abschnitt und Zeile.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/introfenster.gd -- <Bildordner> [schulter] [weiter] [karte=<name>]   (TD_INTRO=film/ego wählt die Fassung)
## Rechter Bildschirm, ohne Fokus. „weiter“ zeigt die Zeilen nach dem Classic-Sieg. Blättert 2,2 s nach jeder Zeile.

var spiel: Node
var o: Order24
var ordner := "user://intro"
var schulter := false
var weiter := false
var warte := 10
var bild := 0
var zeile := -1
var seit := 0.0
var _fern := false
var letzter := ""
var t := 0.0
var max_ms := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	schulter = a.has("schulter")
	weiter = a.has("weiter")
	var karte := Werte.ORDER24_KARTE_NAME
	for x: String in a:
		if x.begins_with("karte="):
			karte = x.trim_prefix("karte=")
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	seed(4)
	Nemesis.datei = "user://nemesis_fenster.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", karte)
	Werte.lade_karte(karte)
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s%02d_%s.png" % [ordner, "s_" if schulter else "e_", bild, name])
	bild += 1
	print("FENSTER %5.1f s Bild %s" % [t, name])


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	t += dt
	if paused:
		var hud: Variant = spiel.get("_hud") if spiel != null else null
		if hud != null:
			hud.pause_aus()
			if hud.wiedereinstieg_offen():
				hud._wieder.visible = false
		paused = false
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null or spiel.ego == null:
		return false
	o.weiter = o.weiter or weiter
	if schulter and not spiel.ego.schulter.an:
		spiel.ego.schulter.setze(true)
	seit += dt
	var l: BrakkLandung = spiel.ego.landung
	var wo := o.auftakt.zustand
	if l != null and l.laeuft():
		var lt := l._t - l._auftakt
		wo = "flug%d" % int(l._t / (0.5 if o.auftakt.aus_augen else 1.5)) if lt < 0.0 else "landung%d" % int(lt)
	elif wo == "gang":
		wo = "gang%d" % int(o.auftakt._t / 1.0)
	elif wo == "uebergabe":
		wo = "uebergabe%d" % int(o.auftakt._t / 0.4)
	elif o.auftakt._bild == "einsturz" and wo == "gespraech":
		wo = "einsturz%d" % int(o.auftakt._bild_t / 0.6)
	if wo != letzter and wo != "gespraech":
		letzter = wo
		if not wo.begins_with("einsturz"):
			seit = 0.0
		if wo != "":
			_bild(wo)
	if o.verrat != null and o.verrat._index != zeile and o.verrat._index >= 0:
		zeile = o.verrat._index
		seit = 0.0
	if o.verrat != null and o.verrat._index >= 0 and seit > (5.5 if o.auftakt._bild == "einsturz" else 2.2):
		_bild("zeile%02d_%s" % [zeile, o.auftakt._bild])
		seit = -99.0
		var alt := zeile
		o.verrat.weiter()   # Rest der Zeile zeigen, kurz darauf die nächste
		create_timer(0.5).timeout.connect(func() -> void:
			if o.verrat != null and o.verrat._index == alt:
				o.verrat.weiter())
	if o.laeuft and o.zeit > 1.0:
		if not _fern:
			_fern = true
			_bild("spiel")
			spiel.ego._setze_fuss(o.karte.mitte(Werte.ANGRIFFS_ZELLE) + Vector2(Werte.ZELLE * 2.0, 0))   # Schild vom Myriaden-HQ aus
			spiel.ego.gier = -PI / 2.0
			spiel.ego.nick = 0.06
		return false if o.zeit < 2.0 else _ende()

	if t > 120.0:
		print("FENSTER Frist abgelaufen")
		quit(1)
	return false


func _ende() -> bool:
	_bild("fern")
	print("FENSTER fertig, Feld %s" % str(o.karte.zelle_bei(spiel.kommandant.position)))
	Nemesis.zuruecksetzen()
	quit(0)
	return false
