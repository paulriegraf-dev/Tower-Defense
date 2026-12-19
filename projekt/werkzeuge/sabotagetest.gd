extends SceneTree
## Befehl 24 – Sabotage mit Überlastung: Explosion ohne Pilot, Wettlauf mit dem Piloten (Laufzeit je Lager), Pilot
## abgefangen, Nachschub und Wellenverzug, Kaputtschießen ohne Kettenreaktion.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/sabotagetest.gd -- [Samen]

var spiel: Node
var o: Order24
var karte: Karte
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var schritt := 0
var seit := 0.0
var merk := {}
var lager: Array = []
var zeiten: Array = []


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]) if a.size() > 0 else 3)
	Nemesis.datei = "user://nemesis_sabo.json"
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
	karte = spiel.karte
	k.leben = k.max_leben
	if merk.has("brakk"):
		k.position = merk["brakk"]
	match schritt:
		0:
			if o.zeit > 25.0:   # die Stellungen sind besetzt
				lager = o.fabrik_hp.keys()
				merk["brakk"] = k.position
				merk["nr"] = 0
				_wettlauf_start()
				_weiter()
		1:
			_wettlauf()
		2:
			_ohne_pilot()
		3:
			_explodiert()
		4:
			_abgefangen()
		5:
			if not o.lahm_zuender.has(merk["z"]):
				pruefe(not o.fabrik_hp.has(merk["z"]) and int(o.sabotage["explosionen"]) == 2, "Pilot gefallen: das Lager explodiert nach %.1f s trotzdem" % _seit())
				_zerschossen()
				_weiter()
			elif _seit() > 40.0:
				pruefe(false, "keine Explosion nach dem Fall des Piloten")
				_weiter()
		6:
			print("TEST SABOTAGE OK" if fehler.is_empty() else "TEST SABOTAGE FEHLER %d: %s" % [fehler.size(), str(fehler)])
			Nemesis.zuruecksetzen()
			quit(0 if fehler.is_empty() else 1)
			return true
	return false


func _weiter() -> void:
	schritt += 1
	seit = o.zeit


func _seit() -> float:
	return o.zeit - seit


func _posten(z: Vector2i) -> Array:
	return karte.ausbau.keys().filter(func(s: Vector2i) -> bool: return karte.ausbau[s] == Karte.STELLUNG and o.lager_von(s) == z)


func _besatzung(posten: Array) -> Array:
	return spiel.einheiten.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e != k and (e as Einheit).in_stellung() and posten.has((e as Einheit).posten_zelle))


## Je Lager: Wie lange braucht der Pilot von der Sabotage bis zur Reparatur? (Zünder für die Messung sehr lang)
func _wettlauf_start() -> void:
	o.werte["sabotage_zuender"] = 300
	o.sabotieren(lager[int(merk["nr"])])
	merk["ab"] = o.zeit


func _wettlauf() -> void:
	var z: Vector2i = lager[int(merk["nr"])]
	if o.lahm_zuender.has(z) and o.zeit - float(merk["ab"]) < 120.0:
		return
	pruefe(o.fabrik_hp.has(z) and not o.lahm.has(z), "Pilot repariert %s nach %.1f s (Weg %d Felder), keine Explosion" % [o.lager_name(z), o.zeit - float(merk["ab"]), karte.einheiten_weg(karte.zelle_bei(karte.mitte(karte.basis) + Vector2(-4 * Werte.ZELLE, 0)), o.rueckseite[z]).size()])
	zeiten.append(o.zeit - float(merk["ab"]))
	merk["nr"] = int(merk["nr"]) + 1
	if is_instance_valid(o.pilot):   # der nächste startet wieder im Schild
		o.pilot.queue_free()
	for e: Variant in o.eskorte:
		if is_instance_valid(e):
			spiel.einheiten.erase(e)
			(e as Node).queue_free()
	spiel.einheiten.erase(o.pilot)
	o.pilot = null
	o._hatte_pilot = false
	o._pilot_ab = 0.0
	if int(merk["nr"]) < lager.size():
		_wettlauf_start()
		return
	o.werte["sabotage_zuender"] = int(Order24.STANDARD["sabotage_zuender"])
	var rechtzeitig := zeiten.filter(func(x: float) -> bool: return x <= 30.0).size()
	print("INFO Wettlauf: %d von %d Lagern rettet ein ungestörter Pilot in 30 s" % [rechtzeitig, zeiten.size()])
	pruefe(rechtzeitig >= 1, "… der Wettlauf ist für ihn zu gewinnen")
	_weiter()


func _ohne_pilot() -> void:
	if not merk.has("ohne"):
		lager.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _besatzung(_posten(a)).size() > _besatzung(_posten(b)).size())
		var z: Vector2i = lager[0]
		merk["z"] = z
		merk["ohne"] = true
		merk["posten"] = _posten(z)
		merk["mann"] = _besatzung(merk["posten"])
		merk["tuerme"] = o.kern.keys().filter(func(s: Vector2i) -> bool: return maxi(absi(s.x - z.x), absi(s.y - z.y)) <= Order24.LAGER_RADIUS and not karte.turm_lahm(s))
		merk["budget"] = int(spiel.budget)
		merk["xp"] = k.fortschritt.erfahrung
		merk["ringe"] = o.beute_boden.size()
		merk["fern"] = o.kern.keys().filter(func(s: Vector2i) -> bool: return not (merk["tuerme"] as Array).has(s) and not karte.turm_lahm(s)).size()
		o.sabotieren(z)
		o._3d_pflegen()
		pruefe(int(spiel.budget) == int(merk["budget"]), "Sabotage selbst: noch keine Prämie")
		o.pilot_auftraege.clear()   # kein Pilot
		seit = o.zeit
		merk["einheiten"] = (spiel.fabriken[z]["einheiten"] as Array).filter(func(e: Variant) -> bool: return is_instance_valid(e)).size()
		(merk["mann"] as Array)[-1].nimm_schaden(1.0e6)   # einer fehlt: es kommt kein Ersatz
		return
	var z: Vector2i = merk["z"]
	if o.lahm_zuender.has(z):
		if _seit() > 20.0 and not merk.has("ersatz"):
			merk["ersatz"] = true
			var n := (spiel.fabriken[z]["einheiten"] as Array).filter(func(e: Variant) -> bool: return Nemesis.lebt(e)).size()
			pruefe(n < int(merk["einheiten"]), "während der Sabotage kein Ersatz (%d statt %d)" % [n, int(merk["einheiten"])])
			o.jagd = true   # für den Wellenverzug
			o._naechste_welle = o.zeit + 500.0
			merk["welle"] = o._naechste_welle
		if _seit() > 35.0:
			pruefe(false, "keine Explosion")
			_weiter()
		return
	pruefe(absf(_seit() - 30.0) < 0.3, "ohne Pilot: Explosion nach %.1f s" % _seit())
	_weiter()


func _explodiert() -> void:
	var z: Vector2i = merk["z"]
	o.jagd = false
	pruefe(not o.fabrik_hp.has(z) and o.truemmer.has(z), "… die Fabrik ist Trümmer")
	pruefe(not (merk["posten"] as Array).is_empty() and (merk["posten"] as Array).all(func(s: Vector2i) -> bool: return karte.ausbau.get(s, 0) != Karte.STELLUNG), "… ihre %d Stellungen sind weg" % (merk["posten"] as Array).size())
	for e: Variant in merk["mann"]:
		if Nemesis.lebt(e):
			print("INFO lebt noch: ", e.leben, "/", e.max_leben, " Stellung ", e.in_stellung(), " ", e.posten_zelle, " ", e.zustand)
	pruefe((merk["mann"] as Array).all(func(e: Variant) -> bool: return not Nemesis.lebt(e)), "… die Truppen darauf (%d) sind gefallen" % (merk["mann"] as Array).size())
	pruefe((merk["tuerme"] as Array).all(func(s: Vector2i) -> bool: return karte.turm_lahm(s)), "… der Lagerturm ist aus (%d), %d andere laufen" % [(merk["tuerme"] as Array).size(), int(merk["fern"])])
	pruefe(o.beute_boden.size() == int(merk["ringe"]) + 1, "… ein Ring liegt da")
	pruefe(absf(o._naechste_welle - float(merk["welle"]) - 15.0) < 0.1, "… die nächste Welle kommt %.0f s später" % (o._naechste_welle - float(merk["welle"])))
	pruefe(int(spiel.budget) - int(merk["budget"]) >= 240, "… +%d Gold (mit Kopfgeldern)" % (int(spiel.budget) - int(merk["budget"])))
	pruefe(int(o.sabotage["explosionen"]) == 1 and int(o.sabotage["fabriken"]) == 1, "… zählt als zerstörte Fabrik")
	lager.erase(z)
	merk["z"] = lager[0]
	o.sabotieren(lager[0])
	merk["gold"] = int(spiel.budget)
	_weiter()


func _abgefangen() -> void:
	if is_instance_valid(o.pilot) and _seit() > 9.0 and not merk.has("tot"):
		merk["tot"] = true
		pruefe(o.eskorte.size() == 2, "Pilot ist mit zwei Begleitern unterwegs")
		o.pilot.nimm_schaden(1.0e6)
		merk["gold"] = int(spiel.budget)
		seit = o.zeit - 9.0
	elif merk.has("tot") and int(o.sabotage["pilot"]) == 1:
		pruefe(int(spiel.budget) - int(merk["gold"]) >= 48, "Pilot abgefangen: +%d Gold" % (int(spiel.budget) - int(merk["gold"])))
		pruefe(o.pilot_auftraege.all(func(a: Dictionary) -> bool: return a["z"] != merk["z"]), "… für diese Fabrik kommt keiner mehr")
		var s0 := seit
		_weiter()
		seit = s0
	elif _seit() > 20.0:
		pruefe(false, "kein Pilot oder keine Prämie")
		_weiter()


func _zerschossen() -> void:
	lager.erase(merk["z"])
	if lager.is_empty():
		return
	var z: Vector2i = lager[0]
	var posten := _posten(z)
	o.fabrik_treffer(z, o.wf("fabrik_leben") + 1.0)
	pruefe(not o.fabrik_hp.has(z) and posten.all(func(s: Vector2i) -> bool: return karte.ausbau.get(s, 0) == Karte.STELLUNG), "Kaputtschießen: nur die Fabrik fällt, %d Stellungen bleiben" % posten.size())
