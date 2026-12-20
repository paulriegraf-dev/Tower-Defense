extends SceneTree
## Befehl 24 – Leben und Schaden neuer Truppen nach Fahrplanzeit: Tabelle je Minute vorher/nachher (vorher = ohne
## frueh_leben, Schaden ohne Deckel) und gemessener Schaden eines 10er-Trupps auf den stehenden Brakk.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_kurventest.gd

const MESSEN := 30.0
var spiel: Node
var o: Order24
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var faelle: Array = [[10, false], [10, true], [15, false], [15, true], [20, false], [20, true]]
var fall := -1
var trupp: Array = []
var seit := 0.0
var summe := 0.0
var dps := {}
var feld := Vector2.INF


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	seed(3)
	Nemesis.datei = "user://nemesis_kurve.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": "3-zitadelle", "geheim_ab": 0, "herausforderer": false, "flucht_sek": 9999, "jagd_start": 9999, "vorstoss": false, "medkit_takt": 9999}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _neu(minute: float, alt: bool, typ := "technogunner", stufe := 1) -> Einheit:
	var z := o.zeit
	var w := o.werte.duplicate()
	o.zeit = minute * 60.0 + o.plan_pause
	if alt:
		o.werte["frueh_leben"] = 0
		o.werte["staerke_spaet"] = o.w("staerke_je_min")
	var e := o._neue_truppe(typ, o.karte.zelle_bei(feld if feld != Vector2.INF else k.position), stufe)
	o.zeit = z
	o.werte = w
	return e


func _weg(e: Variant) -> void:
	if is_instance_valid(e):
		spiel.einheiten.erase(e)
		(e as Node).queue_free()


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
	if fall < 0:
		if o.zeit < 3.0:
			return false
		_tabelle()
		feld = _platz()
		_naechster()
		return false
	k.position = feld
	k.oben = false
	k.leben = k.max_leben
	for i in trupp.size():   # der Trupp steht im Halbkreis und schießt
		var e := trupp[i] as Einheit
		e.position = feld + Vector2.from_angle(TAU * i / trupp.size()) * 2.5 * Werte.ZELLE
		e._punkte.clear()
		e.leben = e.max_leben
	if o.zeit - seit < MESSEN:
		return false
	dps[fall] = (_truppschaden() - summe) / MESSEN
	for e: Variant in trupp:
		_weg(e)
	if fall + 1 < faelle.size():
		_naechster()
		return false
	for m in 3:
		print("KURVE Minute %d: 10er-Trupp %.1f → %.1f Schaden/s (%+d %%)" % [faelle[m * 2][0], dps[m * 2 + 1], dps[m * 2], roundi(100.0 * (float(dps[m * 2]) / float(dps[m * 2 + 1]) - 1.0))])
	pruefe(float(dps[0]) > 0.0, "der Trupp trifft")
	pruefe(float(dps[4]) < float(dps[5]), "Minute 20: weniger Schaden als vorher")
	print("KURVE Quellen ", o.schaden_an_brakk)
	print("TEST KURVE OK" if fehler.is_empty() else "TEST KURVE FEHLER %s" % str(fehler))
	Nemesis.zuruecksetzen()
	quit(0 if fehler.is_empty() else 1)
	return true


func _naechster() -> void:
	fall += 1
	seed(77 + fall / 2)
	trupp = []
	for x: Variant in o._truppen():   # sonst mischt die Besatzung mit
		_weg(x)
	for i in 10:
		trupp.append(_neu(float(faelle[fall][0]), bool(faelle[fall][1])))
	seit = o.zeit
	summe = _truppschaden()


## Schaden an Brakk, der von Truppen kommt (ohne Türme)
func _truppschaden() -> float:
	var aus := 0.0
	for q: String in o.schaden_an_brakk:
		if not q.contains("turm"):
			aus += float(o.schaden_an_brakk[q])
	return aus


func _platz() -> Vector2:
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN - 3):
			var frei := true
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var c := Vector2i(x + dx, y + dy)
					if not o.karte.in_karte(c) or not o.karte.ist_frei(c):
						frei = false
			if frei and o.karte.mitte(Vector2i(x, y)).distance_to(o.schild_mitten[0]) > 5.0 * Werte.ZELLE:
				return o.karte.mitte(Vector2i(x, y))
	return k.position


func _tabelle() -> void:
	var zeilen := ["KURVE Minute      ", "KURVE Leben alt   ", "KURVE Leben neu   ", "KURVE Schaden alt ", "KURVE Schaden neu "]
	var basis := 0.0
	var schaden := 0.0
	for m in range(0, 21):
		var neu := _neu(m, false)
		var alt := _neu(m, true)
		if m == 0:
			basis = alt.max_leben
			schaden = float(alt.daten["schaden"])
		var l := neu.max_leben / basis
		zeilen[0] += "%6d" % m
		zeilen[1] += "%6.2f" % (alt.max_leben / basis)
		zeilen[2] += "%6.2f" % l
		zeilen[3] += "%6.2f" % (float(alt.daten["schaden"]) / schaden)
		zeilen[4] += "%6.2f" % (float(neu.daten["schaden"]) / schaden)
		var soll: Dictionary = {0: 1.30, 7: 1.42, 10: 1.60}
		if soll.has(m):
			pruefe(absf(l - float(soll[m])) < 0.005, "Leben bei %d:00 × %.2f" % [m, l])
		var s := float(neu.daten["schaden"]) / schaden
		var soll_s: Dictionary = {5: 1.2, 10: 1.4, 15: 1.45, 20: 1.5}
		if soll_s.has(m):
			pruefe(absf(s - float(soll_s[m])) < 0.005, "Schaden bei %d:00 × %.2f" % [m, s])
		_weg(neu)
		_weg(alt)
	for z: String in zeilen:
		print(z)
	for was: Array in [["technogunner", 4, "Elite"], ["pilot", 0, "Pilot"]]:
		var a := _neu(0, true, was[0], was[1])
		var n := _neu(0, false, was[0], was[1])
		pruefe(is_equal_approx(a.max_leben, n.max_leben), "%s ohne Aufschlag am Anfang" % str(was[2]))
		_weg(a)
		_weg(n)
