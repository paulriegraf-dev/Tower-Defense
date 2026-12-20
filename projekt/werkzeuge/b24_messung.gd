extends SceneTree
## Befehl 24 – Zeitachse messen: Truppen je Minute, lebende Jäger, Wellen mit Ankunftsrichtung, Eliten, Sabotagen.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_messung.gd -- [Minuten] [Samen] [dps] [hq|wandern] [sabotage 0/1]
##
## Ein Bot-Brakk hält die Gegend am Myriaden-HQ (oder wandert alle 60 s), wird jedes Bild geheilt und schießt auf die
## nächste sichtbare Truppe in 6 Feldern. Mit Sabotage geht er ab Minute 1 alle 100 s an eine Fabrik-Rückseite und hält
## [F]. Jedes zweite Mal bleibt er dort und wartet auf den Piloten, sonst kehrt er zurück. Herausforderer und Überläufer sind aus. Schreibt nur user://nemesis_messung.json.

var spiel: Node
var o: Order24
var warte := 10
var minuten := 15.0
var samen := 1
var dps := 110.0
var ort := "hq"
var sabotieren := true
var platz_ab := -999.0
var platz := Vector2.ZERO
var naechste_sabo := 60.0
var sabo_ort := Karte.KEINE
var sabo_bis := 0.0
var wache := false           # bleibt an der Fabrik, bis der Zünder abgelaufen oder repariert ist
var gesehen := {}            # Einheit-ID -> Minute, in der sie zum ersten Mal jagte
var je_minute := {}          # Minute -> neue Jäger
var max_minute := {}         # Minute -> meiste lebende Jäger
var wellen: Array = []       # {"t", "n", "taktik", "von", "nach"}
var offen: Array = []        # Wellen, die noch nicht angekommen sind
var schaden_minute := {}
var sab := {"gestartet": 0, "explosionen": 0, "repariert": 0, "pilot": 0}
var lahm_vorher := {}
var takt := 0.0
var elite_kontakte := 0
var elite_gezaehlt := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	minuten = float(args[0]) if args.size() > 0 else 15.0
	samen = int(args[1]) if args.size() > 1 else 1
	dps = float(args[2]) if args.size() > 2 else 110.0
	ort = args[3] if args.size() > 3 else "hq"
	sabotieren = args.size() < 5 or args[4] != "0"
	seed(samen)
	Nemesis.datei = "user://nemesis_messung.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r["karte"] = ["3-zitadelle", "", ""][samen % 3]
	r["geheim_ab"] = 0
	r["herausforderer"] = false
	Order24.test_werte = r
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(delta: float) -> bool:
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
	_stehen(k)
	k.leben = k.max_leben
	_schiessen(k, delta)
	takt -= delta / maxf(Engine.time_scale, 0.01)
	if takt <= 0.0:
		takt = 0.5
		_zaehlen(k)
	if o.zeit >= minuten * 60.0 or o.vorbei:
		_auswerten()
		Nemesis.zuruecksetzen()
		quit(0)
		return true
	return false


func _stehen(k: Kommandant) -> void:
	if o.zeit - platz_ab >= 60.0:
		platz_ab = o.zeit
		platz = o.karte.mitte(_platz(k))
	if sabotieren and sabo_ort == Karte.KEINE and o.zeit >= naechste_sabo:
		var liste: Array = o.rueckseite.keys().filter(func(z: Vector2i) -> bool: return o.fabrik_hp.has(z) and not o.lahm.has(z) and o.rueckseite[z] != Karte.KEINE)
		naechste_sabo = o.zeit + 100.0
		if not liste.is_empty():
			sabo_ort = liste.pick_random()
			sabo_bis = o.zeit + o.wf("sabotage_halten") + 1.0
			k.position = o.karte.mitte(o.rueckseite[sabo_ort] as Vector2i)
			o.sabotage_start()
			sab["gestartet"] += 1
			wache = int(sab["gestartet"]) % 2 == 1
	if sabo_ort != Karte.KEINE:
		k.position = o.karte.mitte(o.rueckseite[sabo_ort] as Vector2i)
		if o.zeit >= sabo_bis and not (wache and o.lahm.has(sabo_ort)):
			sabo_ort = Karte.KEINE
	else:
		k.position = platz
	k.oben = false


func _platz(k: Kommandant) -> Vector2i:
	var um: Vector2i = Werte.ANGRIFFS_ZELLE + Vector2i(3, 0) if ort == "hq" else o.karte.zelle_bei(k.position)
	var r := 3 if ort == "hq" else 18
	for versuch in 200:
		var z := um + Vector2i(randi_range(-r, r), randi_range(-r, r))
		if o.karte.in_karte(z) and z.x >= Werte.ZONE_SPALTEN and o.karte.ist_begehbar(z) and o.karte.ist_frei(z):
			return z
	return um


func _schiessen(k: Kommandant, delta: float) -> void:
	var bester: Einheit = null
	var nah := 6.0 * Werte.ZELLE
	for x: Variant in o._truppen() + ([o.pilot] if is_instance_valid(o.pilot) else []):   # der Pilot zählt nicht zu _truppen
		var e := x as Einheit
		if Nemesis.lebt(e) and e.position.distance_to(k.position) < nah and o.karte.sicht_frei(e.position, k.position):
			nah = e.position.distance_to(k.position)
			bester = e
	if bester != null:
		o.hqgang.getroffen(bester)
		bester.nimm_schaden(dps * (1.0 + 0.08 * o.zeit / 60.0) * delta / maxf(Engine.time_scale, 0.01))   # wächst mit Stufen und Ringen


func _zaehlen(k: Kommandant) -> void:
	var m := int(o.zeit / 60.0) + 1
	var summe := 0.0
	for x: float in o.schaden_an_brakk.values():
		summe += x
	schaden_minute[m] = summe
	var lebend := 0
	var neue_wellen := {}
	for nr in o.trupps.size():
		var t: Dictionary = o.trupps[nr]
		for x: Variant in t["mitglieder"]:
			if not Nemesis.lebt(x):
				continue
			lebend += 1
			var id := (x as Node).get_instance_id()
			if not gesehen.has(id):
				gesehen[id] = m
				je_minute[m] = int(je_minute.get(m, 0)) + 1
			if bool((x as Einheit).daten.get("elite", false)) and not elite_gezaehlt.has(id) and (x as Einheit).position.distance_to(k.position) <= 7.0 * Werte.ZELLE:
				elite_gezaehlt[id] = true
				elite_kontakte += 1
		if t.has("taktik") and not t.has("gemessen"):
			t["gemessen"] = true
			var w := int(t["welle"])
			if not neue_wellen.has(w):
				neue_wellen[w] = {"welle": w, "t": o.zeit, "n": 0, "taktik": t["taktik"], "ausgang": str(t.get("ausgang", "")), "richtung": "", "nach": -1.0, "teile": []}
				wellen.append(neue_wellen[w])
			neue_wellen[w]["n"] += (t["mitglieder"] as Array).size()
			(neue_wellen[w]["teile"] as Array).append(t)
			if str(t.get("ausgang", "")) != "" and not str(neue_wellen[w]["ausgang"]).contains(str(t["ausgang"])):
				neue_wellen[w]["ausgang"] += "+" + str(t["ausgang"])
	max_minute[m] = maxi(int(max_minute.get(m, 0)), lebend)
	for w: Dictionary in wellen:
		for t: Dictionary in w["teile"]:
			if t.has("da"):
				continue
			for x: Variant in t["mitglieder"]:
				if Nemesis.lebt(x) and (x as Einheit).position.distance_to(k.position) <= 6.0 * Werte.ZELLE:
					t["da"] = true
					var i := posmod(roundi(((x as Einheit).position - k.position).angle() / (TAU / 8.0)), 8)
					if float(w["nach"]) < 0.0:
						w["nach"] = o.zeit - float(w["t"])
					if not str(w["richtung"]).contains(str(BrakkJagdtaktik.HIMMEL[i])):
						w["richtung"] += ("+" if str(w["richtung"]) != "" else "") + str(BrakkJagdtaktik.HIMMEL[i])
					break
	for z: Vector2i in lahm_vorher:
		if not o.lahm.has(z):
			sab["repariert" if o.fabrik_hp.has(z) else "explosionen"] += 1
	lahm_vorher = o.lahm.duplicate()


func _auswerten() -> void:
	sab["pilot"] = int(o.sabotage.get("pilot", 0))
	print("B24 Samen %d · %s · dps %.0f · %.1f min · Wellen %d · Kills %d · Sabotage %s · Elite-Kontakte %d" % [samen, ort, dps, o.zeit / 60.0, o.wellen, o.kills, str(sab), elite_kontakte])
	var a := "B24 Min   "
	var b := "B24 neu   "
	var c := "B24 max   "
	for m in range(1, int(minuten) + 1):
		a += "%4d" % m
		b += "%4d" % int(je_minute.get(m, 0))
		c += "%4d" % int(max_minute.get(m, 0))
	print(a + "\n" + b + "\n" + c)
	var schaden := "B24 Schaden je Minute"
	var leben := "B24 Leben ×"
	var kraft := "B24 Schaden ×"
	for m in range(1, int(minuten) + 1):
		schaden += " %d" % roundi(float(schaden_minute.get(m, 0.0)) - float(schaden_minute.get(m - 1, 0.0)))
		leben += " %.2f" % o.leben_mal(m * 60.0, true)
		kraft += " %.2f" % o.schaden_mal(m * 60.0)
	print(schaden + "\n" + leben + "\n" + kraft)
	var kann := {}
	for l: Dictionary in o.nemesis.faehigkeiten.log:
		if str(l["was"]) == "an":
			kann[l["f"]] = int(kann.get(l["f"], 0)) + 1
	print("B24 Elite-Fähigkeiten %s · Speerspitze %s" % [str(kann), str(o.speerspitze.zaehler)])
	print("B24 HQ-Gänger %s · eingenommen %s · Ring %d %%" % [str(o.hqgang.zaehl), str(o.hq_eingenommen), roundi(o.vorstoss_anteil * 100.0)])
	for w: Dictionary in wellen:
		print("B24 Welle %2d bei %3.0f s · %2d Mann · %-11s · Ausgang %-12s · an nach %5.1f s aus %s" % [int(w["welle"]), float(w["t"]), int(w["n"]), str(w["taktik"]), str(w["ausgang"]), float(w["nach"]), str(w["richtung"])])
	var q: Array = o.schaden_an_brakk.keys()
	print("B24 Schaden an Brakk %s" % str(o.schaden_an_brakk) if not q.is_empty() else "B24 kein Schaden")
	print("B24 FERTIG")
