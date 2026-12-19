extends SceneTree
## Befehl 24 – Anmarsch der Jagdwellen: je Taktik Ausgang, Ankunftszeit, Himmelsrichtung und Tempo, Brakk am Myriaden-HQ.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/anmarschtest.gd -- [Samen]

const FOLGE: Array[String] = ["sturm", "zange", "feuerschutz", "hinterhalt", "sturm", "zange", "sturm"]

var spiel: Node
var o: Order24
var warte := 10
var fehler: Array[String] = []
var nr := -1
var welle: Array = []
var start := 0.0
var platz := Vector2.ZERO
var ausgaenge: Array[String] = []
var da := {}                 # Trupp-Nummer der Welle -> [Sekunden, Richtung]
var durch := {}              # Trupp-Nummer -> kleinster Abstand zum Ausgang (Felder)


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var samen := int(args[0]) if args.size() > 0 else 0
	seed(samen)
	Nemesis.datei = "user://nemesis_anmarsch.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": ["3-zitadelle", "", ""][samen % 3], "geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 0,
		"jagd_anteil": 0, "welle_takt": 9999, "elite_takt": 0, "vorstoss": false, "truppen_leben": 2000}, true)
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
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	k.oben = false
	if platz == Vector2.ZERO:
		platz = o.karte.mitte(o._freies_feld_bei(o.karte.mitte(Werte.ANGRIFFS_ZELLE + Vector2i(3, 0)), Werte.ANGRIFFS_ZELLE))
		k.position = platz
		pruefe(o.zangenwerk.ausgaenge().size() == 3, "Schild mit drei Ausgängen: %s" % str(o.zangenwerk.ausgaenge()))
	k.position = platz
	if o.zeit < 2.0 or not o.jagd:
		return false
	if nr < 0:
		return _naechste()
	_messen(k)
	var fertig := da.size() == welle.size()
	if fertig or o.zeit - start > 110.0:
		_auswerten()
		return _naechste()
	return false


func _naechste() -> bool:
	for t: Dictionary in welle:
		for x: Variant in (t["mitglieder"] as Array).duplicate():
			if Nemesis.lebt(x):
				(x as Einheit).nimm_schaden(9999999.0)
	nr += 1
	da.clear()
	durch.clear()
	if nr >= FOLGE.size():
		for i in ausgaenge.size() - 2:
			pruefe(ausgaenge[i] != ausgaenge[i + 1] and ausgaenge[i + 1] != ausgaenge[i + 2] and ausgaenge[i] != ausgaenge[i + 2], "Wellen %d–%d durch drei Ausgänge (%s)" % [i + 1, i + 3, ", ".join(ausgaenge.slice(i, i + 3))])
		print("TEST ANMARSCH OK" if fehler.is_empty() else "TEST ANMARSCH FEHLER %d: %s" % [fehler.size(), str(fehler)])
		Nemesis.zuruecksetzen()
		quit(0 if fehler.is_empty() else 1)
		return true
	o.taktik.erzwingen = FOLGE[nr]
	o._jagdwelle()
	start = o.zeit
	welle = o.trupps.filter(func(t: Dictionary) -> bool: return int(t.get("welle", -1)) == o.wellen)
	ausgaenge.append(str((welle[0] as Dictionary).get("ausgang", "")))
	var e := (welle[0] as Dictionary)["mitglieder"][0] as Einheit
	var tk := str((welle[0] as Dictionary)["taktik"])
	pruefe(is_equal_approx(o.truppen_tempo(e), o.wf("taktik_tempo_" + tk)), "%s: Tempo × %.2f" % [tk, o.truppen_tempo(e)])
	return false


func _messen(k: Kommandant) -> void:
	for i in welle.size():
		var t: Dictionary = welle[i]
		for x: Variant in t["mitglieder"]:
			if not Nemesis.lebt(x):
				continue
			var p := (x as Einheit).position
			if t.has("ausgang_feld"):
				durch[i] = minf(float(durch.get(i, INF)), p.distance_to(o.karte.mitte(t["ausgang_feld"])) / Werte.ZELLE)
			var liegt := str(t["taktik"]) == "hinterhalt" and bool(t.get("liegt", false))
			if not da.has(i) and (liegt or p.distance_to(k.position) <= 5.5 * Werte.ZELLE):
				da[i] = [o.zeit - start, str(BrakkJagdtaktik.HIMMEL[posmod(roundi((p - k.position).angle() / (TAU / 8.0)), 8)]), p.distance_to(k.position) / Werte.ZELLE]


func _auswerten() -> void:
	var tk := FOLGE[nr]
	var zeiten: Array = da.values().map(func(a: Array) -> float: return float(a[0]))
	var text := "ANMARSCH %d %-11s · Ausgang %s · an nach %s s · aus %s" % [nr + 1, str((welle[0] as Dictionary)["taktik"]), "+".join(PackedStringArray(_teile("ausgang"))), ", ".join(PackedStringArray(zeiten.map(func(z: float) -> String: return "%.1f" % z))), ", ".join(PackedStringArray(da.values().map(func(a: Array) -> String: return "%s (%.1f)" % [a[1], a[2]])))]
	print(text)
	pruefe(da.size() == welle.size(), "%s: alle %d Teile kommen an (%d)" % [tk, welle.size(), da.size()])
	pruefe(durch.values().all(func(d: float) -> bool: return d <= 2.0), "%s: jeder Teil geht durch seinen Ausgang %s" % [tk, str(durch.values())])
	if tk == "zange" and str((welle[0] as Dictionary)["taktik"]) == "zange" and zeiten.size() > 1:
		pruefe(_teile("ausgang").size() == welle.size(), "zange: jeder Teil über einen eigenen Ausgang")
		pruefe(float(zeiten.max()) - float(zeiten.min()) <= 10.0, "zange: Teile zeitgleich (%.1f s auseinander)" % (float(zeiten.max()) - float(zeiten.min())))


func _teile(was: String) -> Array:
	var aus: Array = []
	for t: Dictionary in welle:
		if not aus.has(str(t.get(was, ""))):
			aus.append(str(t.get(was, "")))
	return aus
