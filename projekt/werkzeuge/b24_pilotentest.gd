extends SceneTree
## Befehl 24 – der Pilot als Zwischenziel: Kennzeichen, Meldung, übersteht einen Ladestrahl, repariert ungestört rechtzeitig
## und fällt unter den Pistolen eines Bots, der ihm mit sechs Feldern Abstand folgt.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_pilotentest.gd -- [Samen] [ungestörte Läufe] [Läufe mit Beschuss]

var spiel: Node
var o: Order24
var ego: EgoModus
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var laeufe: Array = []
var lauf := -1
var z := Karte.KEINE
var seit := 0.0
var beschuss_ab := -1.0
var zeiten: Array[float] = []
var rechtzeitig := 0
var ruhig := 0
var feuert := true
var raus := false
var platz := Vector2.ZERO


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]) if a.size() > 0 else 3)
	for i in (int(a[1]) if a.size() > 1 else 1):
		laeufe.append(false)
	for i in (int(a[2]) if a.size() > 2 else 1):
		laeufe.append(true)
	Nemesis.datei = "user://nemesis_pilot.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 9999, "sabotage_ende_fabriken": 99,
		"vorstoss": false, "lager_neu_ab": 99999, "tore_ab": 99999}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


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
	k.leben = k.max_leben
	if o.zeit < 4.0:
		platz = k.position
		return false
	if lauf < 0:
		_naechster()
	var p := o.pilot
	if not raus and o.wegweiser.pilot_draussen():
		raus = true
		if lauf == 0:
			_kennzeichen(p)
		beschuss_ab = o.zeit
	if bool(laeufe[lauf]) and raus and is_instance_valid(p):
		_jagen(p)
	else:
		ego._feuer = false
		k.position = platz
	var fertig := false
	if bool(laeufe[lauf]) and raus and not is_instance_valid(p):
		zeiten.append(o.zeit - beschuss_ab)
		print("PILOT Lauf %d: gefallen nach %.1f s Beschuss, noch %.0f s am Zünder" % [lauf, o.zeit - beschuss_ab, float(o.lahm_zuender.get(z, 0.0))])
		fertig = true
	elif not o.lahm_zuender.has(z):
		var gerettet := o.fabrik_hp.has(z)
		print("PILOT Lauf %d: %s nach %.1f s%s" % [lauf, "repariert" if gerettet else "explodiert", o.zeit - seit, " trotz Beschuss" if bool(laeufe[lauf]) else ""])
		if bool(laeufe[lauf]):
			zeiten.append(99.0)
		else:
			ruhig += 1
			rechtzeitig += 1 if gerettet else 0
		fertig = true
	if not fertig:
		return false
	if lauf + 1 < laeufe.size():
		_naechster()
		return false
	if ruhig > 0:
		pruefe(rechtzeitig * 2 >= ruhig, "ungestört repariert er rechtzeitig (%d von %d)" % [rechtzeitig, ruhig])
	if not zeiten.is_empty():
		var sortiert := zeiten.duplicate()
		sortiert.sort()
		var m: float = sortiert[sortiert.size() / 2]
		pruefe(m >= 5.0 and m <= 11.0, "unter Beschuss fällt er nach %.1f s (Mitte von %d)" % [m, zeiten.size()])
	print("TEST PILOT OK" if fehler.is_empty() else "TEST PILOT FEHLER %d: %s" % [fehler.size(), str(fehler)])
	Nemesis.zuruecksetzen()
	quit(0 if fehler.is_empty() else 1)
	return true


func _naechster() -> void:
	lauf += 1
	raus = false
	if is_instance_valid(o.pilot):
		spiel.einheiten.erase(o.pilot)
		o.pilot.queue_free()
	for e: Variant in o.eskorte:
		if is_instance_valid(e):
			spiel.einheiten.erase(e)
			(e as Node).queue_free()
	o.pilot = null
	o._hatte_pilot = false
	o._pilot_ab = 0.0
	o.pilot_auftraege.clear()
	var frei := o.fabrik_hp.keys().filter(func(f: Vector2i) -> bool: return not o.lahm.has(f))
	frei.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return Vector2(x - o.karte.basis).length() < Vector2(y - o.karte.basis).length())
	z = frei[lauf % frei.size()]
	o.sabotieren(z)
	seit = o.zeit


func _kennzeichen(p: Einheit) -> void:
	var probe := o._neue_truppe("pilot", o.karte.basis, 0)
	pruefe(absf(p.max_leben / probe.max_leben - 5.0) < 0.05, "Pilot hat %.0f Leben (× %.1f)" % [p.max_leben, p.max_leben / probe.max_leben])
	spiel.einheiten.erase(probe)
	probe.queue_free()
	pruefe(p.has_meta("nemesis_umriss") and p.has_meta("balken_breite") and p.get_node_or_null("Marke") != null, "Umriss, breiter Balken und Marke")
	o.wegweiser.weiter()
	pruefe(bool(o.wegweiser._draussen), "Meldung, sobald er den Schild verlässt")
	o._ziele_pflegen()
	var strahl := EgoModus.LANZE_SCHADEN * ego._faehigkeit_faktor() * 2.0 + p.max_leben * 0.1   # voll aufgeheizt
	spiel.brakk_quelle = "lanze"
	for t: Order24.TechnoZiel in o.ego_ziele():
		if t.einheit == p:
			o.treffer(t, strahl)
	spiel.brakk_quelle = ""
	pruefe(p.leben > 0.0, "übersteht einen voll aufgeheizten Ladestrahl (%.0f von %.0f übrig)" % [p.leben, p.max_leben])


## Der Bot folgt ihm mit höchstens sechs Feldern Abstand, zielt auf die Brust und lässt die Pistolen rechtzeitig abkühlen.
func _jagen(p: Einheit) -> void:
	var beste := platz
	var wert := INF
	for i in 24:
		for d: float in [3.0, 4.5, 6.0]:
			var q := p.position + Vector2.from_angle(TAU * i / 24.0) * d * Werte.ZELLE
			var c := o.karte.zelle_bei(q)
			if o.karte.in_karte(c) and o.karte.ist_frei(c) and o.karte.ist_begehbar(c) and o.karte.sicht_frei(q, p.position):
				var w := q.distance_to(k.position) - d * 4.0
				if w < wert:
					wert = w
					beste = q
	platz = beste
	k.position = beste
	k.oben = false
	ego._setze_fuss(beste)
	var von := ego._zu3d(beste, EgoModus.AUGE)
	var r := (ego._zu3d(p.position, 0.5) - von).normalized()
	ego.gier = atan2(-r.x, -r.z)
	ego.nick = asin(r.y)
	if float(ego._hitze[0]) > 0.8:
		feuert = false
	elif float(ego._hitze[0]) < 0.35:
		feuert = true
	ego._feuer = feuert
