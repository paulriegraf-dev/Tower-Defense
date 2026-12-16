extends SceneTree
## C2 (Helden & Paul): Bilder vom Technoclan-HQ (Brakk-Modus Classic) und Myriaden-HQ mit Lichtterminal (Befehl 24)
## in der Ego-Sicht aus 8 Richtungen – beide zeigen je Blickrichtung eine eigene Ansicht statt mitzudrehen.
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/c2_feste_bauten_fenster.gd -- <classic|befehl24> <ordner>
##
## Rechter Bildschirm, ohne Fokus. Eigenen APPDATA setzen.

var spiel: Node
var modus := "classic"
var ordner := "user://c2"
var warte := 30
var t := -1.0
var n := 0
const NAMEN := ["s", "so", "o", "no", "n", "nw", "w", "sw"]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	modus = a[0] if a.size() > 0 else modus
	ordner = a[1] if a.size() > 1 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	if modus == "befehl24":
		OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
		Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
		main_skript.set("naechster_start", "normal")
	else:
		BrakkTutorial.erzwingen = false
		Profil.nur_lesen = true   # keine Übungsgelände-Frage im frischen Benutzerordner
		main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _ziel() -> Vector2:
	var k: Karte = spiel.karte
	if spiel.order24 != null:
		return k.mitte(Werte.ANGRIFFS_ZELLE)   # Myriaden-HQ – dort steckt in Befehl 24 das Lichtterminal
	return k.mitte(k.basis)


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	var ego: EgoModus = spiel.ego
	if ego == null:
		return false
	if t < 0.0:
		t = 0.0
	t += dt
	if t < 6.0:
		if spiel.order24 != null:
			spiel.order24.verrat_ueberspringen = true
		return false
	var i := int((t - 6.0) / 0.6)
	if i >= NAMEN.size():
		print("C2 %s fertig: %d Bilder" % [modus, n])
		quit(0)
		return false
	var w := TAU * float(i) / 8.0   # 0 = Süden, dann gegen den Uhrzeigersinn von oben: Südost, Ost …
	var d := Vector2(sin(w), cos(w)) * 4.5 * Werte.ZELLE
	ego.brakk.position = _ziel() + d
	ego.brakk.leben = ego.brakk.max_leben
	ego.gier = atan2(d.x, d.y)
	ego.nick = -0.05
	if i == n and t - 6.0 - i * 0.6 > 0.45:
		print("C2 Bild %s: Ziel %s, Brakk %s" % [NAMEN[i], str(_ziel()), str(ego.brakk.position)])
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [ordner, modus, NAMEN[i]])
		n += 1
	return false
