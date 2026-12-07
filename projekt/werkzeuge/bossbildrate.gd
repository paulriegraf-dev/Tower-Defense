extends SceneTree
## Boss-Präsenz 7 (7.12., Paul): Bildrate mit den neuen Boss-Köpfen gegen die alten (BrakkGeschossbild.alt_zum_vergleich),
## gleiche Schusslast. Fenster nötig (headless zeichnet nicht):
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/bossbildrate.gd
##
## Bossarena Technogunner, Brakk schaut zum Boss. Der Boss greift nicht an; stattdessen fliegen SCHUESSE_JE_SEK Boss-Geschosse
## (alle vier Boss-Arten im Wechsel) auf Brakk zu. Je Abschnitt ABSCHNITT_SEK echte Sekunden, Reihenfolge alt/neu/alt/neu,
## ohne Bildratendeckel und ohne VSync. Ausgabe „MESS alt|neu <fps> (<Bilder> in <s>, Köpfe <n>)“.
## Rechter Bildschirm, ohne Fokus, die Maus bleibt frei.

const SCHUESSE_JE_SEK := 40.0
const ABSCHNITT_SEK := 6.0
const ANLAUF_SEK := 1.5                # je Abschnitt erst so lange schießen, dann messen
const ARTEN: Array[String] = ["hf_bolzen", "hf_leucht", "hf_plasma", "hf_salve"]

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var warte := 10
var abschnitt := -1
var _start := 0
var _bilder := 0
var _schuss := 0.0
var _nr := 0
var _koepfe := 0
var ergebnis := {"alt": [], "neu": []}


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	BrakkBossarena.laeuft = true
	BrakkBossarena.wahl = {"boss": "technogunner", "stufe": 8, "ringe": "standard", "frei": [], "ladungen": 1, "phase2": false, "klon": false}
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
	if o == null:
		return false
	h = o.herausforderer
	var k: Kommandant = spiel.kommandant
	if k != null:
		k.leben = k.max_leben
	if abschnitt < 0:
		if h.zustand == "duell" and h.einzug.is_empty() and h.kampfplatz.zu():
			var kp := h.kampfplatz
			h.einheit.position = o.karte.mitte(kp.mitte + Vector2i(-6, 0))
			spiel.ego._setze_fuss(o.karte.mitte(kp.mitte + Vector2i(4, 0)))
			_neuer_abschnitt(0)
		elif o.zeit > 60.0:
			print("MESS kein Duell")
			quit(1)
		return false
	h.angriff = {}
	h._bis_angriff = 999.0
	h._vergeltung_in = 999.0
	_blick()
	# Schusslast
	_schuss += dt * SCHUESSE_JE_SEK
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	while _schuss >= 1.0:
		_schuss -= 1.0
		bg.schiesse(ARTEN[_nr % ARTEN.size()], h.einheit.position, h._hoehe_er(), 0.0, "herausforderer", h.quelle(), 0.5)
		_nr += 1
	var seit := float(Time.get_ticks_usec() - _start) / 1e6
	if seit >= ANLAUF_SEK:
		if _bilder == 0:
			_start = Time.get_ticks_usec()
			_bilder = 1
			_koepfe = 0
			return false
		_bilder += 1
		if bg.bild != null:
			_koepfe = maxi(_koepfe, bg.bild._koepfe.size())
		if seit >= ABSCHNITT_SEK:
			var fps := float(_bilder) / seit
			var name := "alt" if BrakkGeschossbild.alt_zum_vergleich else "neu"
			(ergebnis[name] as Array).append(fps)
			print("MESS %s %.1f fps (%d Bilder in %.1f s, Köpfe %d)" % [name, fps, _bilder, seit, _koepfe])
			if abschnitt >= 3:
				var alt := _mittel(ergebnis["alt"])
				var neu := _mittel(ergebnis["neu"])
				print("MESS Mittel alt %.1f fps, neu %.1f fps (%+.1f %%)" % [alt, neu, (neu / alt - 1.0) * 100.0])
				BrakkGeschossbild.alt_zum_vergleich = false
				quit(0)
				return true
			_neuer_abschnitt(abschnitt + 1)
	return false


func _neuer_abschnitt(nr: int) -> void:
	abschnitt = nr
	BrakkGeschossbild.alt_zum_vergleich = nr % 2 == 0
	(spiel.brakk_geschosse as BrakkGeschosse).leeren()
	_start = Time.get_ticks_usec()
	_bilder = 0


func _mittel(a: Array) -> float:
	var s := 0.0
	for x: float in a:
		s += x
	return s / maxf(1.0, float(a.size()))


func _blick() -> void:
	var ego: EgoModus = spiel.ego
	var d := h.einheit.position - ego._fuss2d()
	if d.length() > 1.0:
		ego.gier = atan2(-d.x, -d.y)
		ego.nick = -0.12
