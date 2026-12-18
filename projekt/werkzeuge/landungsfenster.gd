extends SceneTree
## Fenster-Werkzeug: Bilder der Brakk-Landung (Ladebild, Auftakt, Säule, Figur, Druckwelle, Ankunft).
##
##   TD_OFFLINE=1 TD_KEIN_MAUSFANG=1 godot --path . -s werkzeuge/landungsfenster.gd -- <modus> <ordner> [held] [schulter]
##
## modus: classic oder befehl24. held: brakk (Vorgabe), sonde7, irrtuermer, paul. „schulter“: Schulter-Perspektive.
## „folge“: statt der festen Zeiten eine Bildfolge mit 10 Bildern je Sekunde Landungs-Uhr (ab dem Schwarzen, mit Auftakt);
## „kurz“: wie ein fortgesetzter Lauf (Welle 5 bzw. Befehl-24-Uhr 30 s).
## „beam“ / „wechsel:<held>“: nach der ersten Landung noch die Bergung nach dem Tod bzw. ein Heldenwechsel, als Bildfolge.
## Rechter Bildschirm, ohne Fokus. Eigenen APPDATA setzen (CLAUDE.md „Tests mit Godot“).

const ZEITEN := [0.2, 0.8, 1.5, 2.2, 2.9, 3.5, 4.2, 4.9]   # Sekunden der Landung (nach dem Auftakt)
const AUFTAKT_ZEITEN := [0.4, 1.6, 3.0, 4.3]

var spiel: Node
var modus := "classic"
var ordner := "user://landung"
var plan: Array = []
var n := 0
var ladebild_da := false
var max_ms := 0
var folge := false
var danach := ""                 # "beam" oder "wechsel:<held>"
var zweite := false
var kurz := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	modus = a[0] if a.size() > 0 else modus
	ordner = a[1] if a.size() > 1 else ordner
	var held := a[2] if a.size() > 2 else "brakk"
	folge = a.has("folge")
	for x: String in a:
		if x == "beam" or x.begins_with("wechsel:"):
			danach = x
	kurz = a.has("kurz")
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer(held)
	if a.has("schulter"):
		HeldSchulter.speichere(held, true)
	var main_skript: GDScript = load("res://scripts/main.gd")
	if modus == "befehl24":
		OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
		Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
		main_skript.set("naechster_start", "normal")
		for z: float in AUFTAKT_ZEITEN:
			plan.append(["auftakt_%.1f" % z, z, true])
	else:
		BrakkTutorial.erzwingen = false
		main_skript.set("naechster_start", "brakk")
	if folge:
		plan.clear()
		for i in 120:
			plan.append(["t%05.2f" % (i * 0.1), i * 0.1, true])
	else:
		for z: float in ZEITEN:
			plan.append(["landung_%.1f" % z, z, false])
	Ladebild.nur_schwarz(self)   # wie aus dem Startmenü: das Brakk-Ladebild steht, bis die Landung übernimmt
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


var _kurz_gesetzt := false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [ordner, modus, name])


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	max_ms = maxi(max_ms, int(dt * 1000.0))
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if not ladebild_da and Ladebild._aktiv != null and Ladebild._aktiv._phase == 1 and Ladebild._aktiv._zeit > 0.4:
		ladebild_da = true
		_bild("ladebild")
	if spiel.get("ego") == null:
		return false
	if spiel.tutorial is BrakkTutorial:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	var ego: EgoModus = spiel.ego
	var l := ego.landung
	if l == null:
		return false
	if kurz and not _kurz_gesetzt:
		_kurz_gesetzt = true
		if spiel.order24 != null:
			spiel.order24.zeit = 30.0
		else:
			spiel.welle = 5
		l.starten()
	if not l.laeuft() and danach != "" and not zweite:
		zweite = true
		_bild("danach")
		modus = danach.replace(":", "_")
		n = 0
		plan.clear()
		for i in 30:
			plan.append(["t%05.2f" % (i * 0.1), i * 0.1, true])
		if danach == "beam":
			ego._wieder_da()
		else:
			ego.wechsle_anfuehrer(danach.split(":")[1], true)
		return false
	if not l.laeuft():
		if n < plan.size():
			print("LANDUNG %s: vorbei nach %d von %d Bildern" % [modus, n, plan.size()])
		_bild("danach")
		print("LANDUNG %s fertig, längstes Bild %d ms" % [modus, max_ms])
		quit(0)
		return false
	if n >= plan.size():
		return false
	var p: Array = plan[n]
	var jetzt: float = l._t if bool(p[2]) else l._t - l._auftakt
	if folge:
		jetzt = l._t / l._tempo   # Echtzeit seit dem Schwarzen
	if (folge or not bool(p[2]) or l._auftakt > 0.0) and jetzt >= float(p[1]) and l._t > 0.0:
		_bild(str(p[0]))
		n += 1
	return false
