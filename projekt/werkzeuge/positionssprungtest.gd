extends SceneTree
## Befehl 24 – kein Positionssprung: Brakk (oder ein anderer Held) steht vor einem Schildträger und sechs Truppen, lädt
## und feuert den Rechtsklick, rollt in die Gruppe und läuft an ihr entlang, erst in der Ego-Sicht, dann in der Schulter.
## Fehler: mehr als 0,3 Felder in einem Schritt (über das hinaus, was Laufen und Rolle in der Zeit schaffen) und in der
## Schulter ein Ruck der Figur zur Seite im Bild, obwohl Blick und Figur ruhen.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/positionssprungtest.gd -- [brakk|sonde7|irrtuermer|paul]

const SPRUNG := 0.3          # Felder
const BILD_RUCK := 0.01      # Anteil der halben Bildbreite (rund 10 von 1920 Bildpunkten); das Kamerawackeln allein macht 0,005

var spiel: Node
var o: Order24
var ego: EgoModus
var k: Kommandant
var held := "brakk"
var warte := 10
var fehler: Array[String] = []
var sicht := 0               # 0 = Ego, 1 = Schulter
var teil := 0
var t := 0.0
var feld := Karte.KEINE
var truppen: Array = []
var letzt := Vector2.INF
var letzt_bild := INF
var letzt_uhr := 0
var messen := false
var groesster := 0.0
var groesster_ruck := 0.0
var spruenge := 0
var irr := 0.0
var versetzt := 0            # so viele Bilder nach einem eigenen Umsetzen nicht messen


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		held = a[0]
	seed(5)
	Nemesis.datei = "user://nemesis_sprung.json"
	Nemesis.zuruecksetzen()
	Werte.setze_anfuehrer(held)
	Profil.setze_einstellung("perspektive_" + held, "ego")
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": "3-zitadelle", "geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 0, "jagd_anteil": 0,
		"welle_takt": 9999, "elite_ab": 0, "elite_takt": 99999, "vorstoss": false, "truppen_leben": 100}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _taste(code: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = an
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Freie Fläche 9 × 6; Erdwälle darin werden abgeräumt.
func _bahn() -> Vector2i:
	for y in range(2, Werte.ZEILEN - 7):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 10):
			var ok := true
			for dy in 6:
				for dx in 9:
					var z := Vector2i(x + dx, y + dy)
					if not o.karte.ist_frei(z) and (o.karte.inhalt(z) != Karte.WALL or o.karte.gelaende.has(z)) or o._im_schild(o.karte.mitte(z)):
						ok = false
			if not ok:
				continue
			for dy in range(-1, 6):
				for dx in range(-1, 11):
					var c := Vector2i(x + dx, y + dy)
					if o.karte.in_karte(c) and o.karte.inhalt(c) == Karte.WALL:
						o.karte.fest.erase(c)
						o.karte.entferne(c)
			return Vector2i(x, y + 2)
	return Karte.KEINE


func _aufstellen() -> void:
	for e: Variant in truppen:
		if is_instance_valid(e):
			(e as Einheit).nimm_schaden(1e9)
	truppen.clear()
	k.oben = false
	ego.hoehe = 0.0
	ego.steig = 0.0
	ego._lanze_rest = 0.0
	ego._tumble_rest = 0.0
	ego._setze_fuss(o.karte.mitte(feld))
	ego.gier = -PI / 2.0
	ego.nick = 0.0
	for i in 7:
		var e := o._neue_truppe("technogunner", feld, 2)
		e.position = ego._fuss2d() + Vector2(2.2 + 0.7 * float(i / 3), 0.6 * float(i % 3 - 1)) * Werte.ZELLE
		e.halt = true
		truppen.append(e)
	var erster := truppen[0] as Einheit
	erster.position = ego._fuss2d() + Vector2(1.8 * Werte.ZELLE, 0.0)
	o.speerspitze._schild_auf(erster, k)
	versetzt = 3


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	if not o.laeuft:
		o.verrat_ueberspringen = true
		return false
	k = spiel.kommandant
	ego = spiel.ego
	if ego == null or ego.landet() or o.zeit < 1.0:
		return false
	k.leben = k.max_leben
	if k.fortschritt != null:
		k.fortschritt.stufe = 10
	if feld == Karte.KEINE:
		feld = _bahn()
		if feld == Karte.KEINE:
			print("FEHL keine freie Bahn")
			quit(1)
			return true
		_aufstellen()
	var uhr := Time.get_ticks_usec()
	var dt := clampf((uhr - letzt_uhr) / 1000000.0, 0.0, 0.1)
	letzt_uhr = uhr
	_messe(dt)
	t += dt
	return _ablauf()


func _messe(dt: float) -> void:
	var f := ego._fuss2d()
	var bild := INF
	if ego.schulter_an():
		var lokal: Vector3 = ego.hd.kamera.global_transform.affine_inverse() * ego.schulter._bild.global_position
		bild = lokal.x / (-lokal.z * tan(deg_to_rad(ego.hd.kamera.fov) * 0.5) * 16.0 / 9.0)
	if versetzt > 0:
		versetzt -= 1
	elif letzt != Vector2.INF:
		var d := f.distance_to(letzt) / Werte.ZELLE
		groesster = maxf(groesster, d)
		if d > SPRUNG and d > 18.0 * (dt + 0.01):
			spruenge += 1
			print("SPRUNG %s Teil %d t=%.2f: %.2f Felder, %s" % ["Schulter" if sicht == 1 else "Ego", teil, t, d, str((f - letzt) / Werte.ZELLE)])
		if bild != INF and letzt_bild != INF and teil == 0 and d < 0.001:
			groesster_ruck = maxf(groesster_ruck, absf(bild - letzt_bild))
	letzt = f
	letzt_bild = bild


## 0 Ladestrahl im Stehen · 1 Ladestrahl im Seitwärtsgehen · 2 Rolle in die Gruppe · 3 Rolle seitwärts · 4 Laufen in die Gruppe
## 5 quer über die Karte: zufällig laufen, springen und rollen, auch gegen und über Wälle
func _ablauf() -> bool:
	var dauer: float = [1.6, 1.6, 1.0, 1.0, 1.0, 12.0][teil]
	if t < 0.3:
		return false
	if not messen:
		messen = true
		match teil:
			0:
				ego._aktion("rechts", true)
			1:
				_taste(KEY_D, true)
				ego._aktion("rechts", true)
			2, 3:
				_taste(KEY_W if teil == 2 else KEY_A, true)
				ego._aktion("shift", true)
			4:
				_taste(KEY_W, true)
	if teil == 5 and t > irr:
		irr = t + randf_range(0.15, 0.6)
		ego.gier = randf_range(-PI, PI)
		_taste(KEY_W, randf() < 0.8)
		_taste([KEY_A, KEY_D][randi() % 2], randf() < 0.5)
		if randf() < 0.5:
			ego._aktion("leertaste", true)
		if randf() < 0.5:
			ego._tumble_rest = 0.0
			ego._aktion("shift", true)
	if teil <= 1 and t > 1.2:
		ego._aktion("rechts", false)
	if t < dauer:
		return false
	for c: Key in [KEY_W, KEY_A, KEY_D]:
		_taste(c, false)
	messen = false
	irr = 0.0
	t = 0.0
	teil += 1
	if teil == 6:
		teil = 0
		print("%s %s: größter Schritt %.2f Felder, Sprünge %d, Ruck der Figur im Bild %.4f" % [held, "Schulter" if sicht == 1 else "Ego", groesster, spruenge, groesster_ruck])
		if spruenge > 0:
			fehler.append("Positionssprung")
		if groesster_ruck > BILD_RUCK:
			fehler.append("Figur ruckt im Bild")
		sicht += 1
		if sicht == 2:
			print("TEST POSITIONSSPRUNG OK" if fehler.is_empty() else "TEST POSITIONSSPRUNG FEHLER: %s" % str(fehler))
			Profil.setze_einstellung("perspektive_" + held, "ego")
			Nemesis.zuruecksetzen()
			quit(0 if fehler.is_empty() else 1)
			return true
		ego.schulter.umschalten()
		groesster = 0.0
		spruenge = 0
	_aufstellen()
	return false
