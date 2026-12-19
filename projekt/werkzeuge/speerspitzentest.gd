extends SceneTree
## Befehl 24 – Eliten als Speerspitze: Zusammensetzung, Ortung, Schildträger (Ladestrahl vorn/Seite, Dauer, Bruch),
## Folgeposition, Späher und Deckung.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/speerspitzentest.gd

var spiel: Node
var o: Order24
var ego: EgoModus
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var schritt := 0
var seit := 0.0
var merk := {}
var feld := Karte.KEINE      # Anfang der freien Bahn (Brakk); sie läuft nach Osten


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]) if a.size() > 0 else 5)
	Nemesis.datei = "user://nemesis_speer.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": "3-zitadelle", "geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 0, "jagd_anteil": 0,
		"welle_takt": 9999, "elite_ab": 0, "elite_takt": 99999, "vorstoss": false, "truppen_leben": 1000}, true)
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
	k.oben = false
	if merk.has("brakk"):
		k.position = merk["brakk"]
	match schritt:
		0:
			if o.zeit > 3.0 and o.jagd:
				_welle()
				_weiter()
		1:
			_ansturm()
		2:
			_ortung()
		3:
			_aufbau()
			_weiter()
		4:
			if _seit() > 0.4:
				_lanze_vorn()
				_weiter()
		5:
			if _seit() > 0.4:
				_lanze_seite()
				_weiter()
		6:
			if _seit() > 0.3:
				_bruch()
				_weiter()
		7:
			_dauer()
		8:
			print("TEST SPEERSPITZE OK" if fehler.is_empty() else "TEST SPEERSPITZE FEHLER %d: %s" % [fehler.size(), str(fehler)])
			Nemesis.zuruecksetzen()
			quit(0 if fehler.is_empty() else 1)
			return true
	return false


func _weiter() -> void:
	schritt += 1
	seit = o.zeit


func _seit() -> float:
	return o.zeit - seit


func _eliten() -> Array:
	var aus: Array = []
	for t: Dictionary in o.trupps:
		for id: int in t.get("eliten", []):
			if Nemesis.lebt(instance_from_id(id)):
				aus.append(instance_from_id(id))
	return aus


func _welle() -> void:
	merk["brakk"] = o.karte.mitte(o._freies_feld_bei(o.karte.mitte(Werte.ANGRIFFS_ZELLE + Vector2i(3, 0)), Werte.ANGRIFFS_ZELLE))
	k.position = merk["brakk"]
	o.taktik.erzwingen = "sturm"
	var vorher: Array = spiel.einheiten.duplicate()
	o._jagdwelle()
	var neu: Array = spiel.einheiten.filter(func(x: Variant) -> bool: return not vorher.has(x))
	var eliten := _eliten()
	var arten := eliten.map(func(e: Variant) -> String: return Nemesis.art_von(e as Einheit))
	arten.sort()
	pruefe(eliten.size() == 3 and arten == ["plasmawerfer", "scharfschuetze", "technogunner"], "Elitetrupp: drei, je Truppenart eine (%s)" % ", ".join(PackedStringArray(arten)))
	pruefe(neu.size() >= 10, "… zusammen mit einer normalen Welle (%d Mann)" % neu.size())
	for e: Variant in eliten:
		var p := o.nemesis.person_von(e as Einheit)
		var probe := o._neue_truppe(Nemesis.art_von(e as Einheit), (e as Einheit).fabrik_zelle, 4)   # Elite ohne Person
		var roh := probe.max_leben / Werte.ROGUE_ELITE_LEBEN
		spiel.einheiten.erase(probe)
		probe.queue_free()
		merk["anteil"] = (e as Einheit).max_leben / (roh * (1.0 + Werte.NEMESIS_RANG_BONUS * int(p["rang"])) * (Werte.NEMESIS_ZAEH if str(p.get("staerke", "")) == "zaeh" else 1.0))
		pruefe(absf(float(merk["anteil"]) - Werte.ROGUE_ELITE_LEBEN * 0.85) < 0.06, "%s: %d %% Leben" % [Nemesis.art_von(e as Einheit), roundi(100.0 * float(merk["anteil"]))])
	merk["vorn"] = false


## Die Welle kommt: der Schildträger hält sein Schild, läuft vor den anderen, der Späher meldet, der Plasmawerfer deckt.
func _ansturm() -> void:
	var sp := o.speerspitze
	for id: int in sp.schilde:
		var s: Dictionary = sp.schilde[id]
		var e := s["e"] as Einheit
		var alter := Werte.ELITE_SCHILD_SEK - float(s["rest"])
		for sek: int in [1, 2, 3]:
			if alter >= float(sek) and not merk.has("deckung%d" % sek):
				var gedeckt := 0
				var alle := 0
				for pid: int in s["plaetze"]:
					var m: Object = instance_from_id(pid)
					if Nemesis.lebt(m):
						alle += 1
						if sp.deckt(k.position, (m as Einheit).position) == id:
							gedeckt += 1
				merk["deckung%d" % sek] = [gedeckt, alle]
				print("INFO nach %d s: %d von %d hinter dem Schild" % [sek, gedeckt, alle])
		if alter < 1.2 or merk.has("folge"):
			continue
		var dahinter := 0
		var davor := 0
		for t: Dictionary in o.trupps:
			for x: Variant in t["mitglieder"]:
				if x != e and Nemesis.lebt(x) and (s["plaetze"] as Dictionary).has((x as Node).get_instance_id()):
					if (x as Einheit).position.distance_to(k.position) >= e.position.distance_to(k.position) - 0.3 * Werte.ZELLE:
						dahinter += 1
					else:
						davor += 1
		merk["folge"] = [dahinter, davor]
		merk["abstand"] = e.position.distance_to(k.position) / Werte.ZELLE
	if _seit() > 25.0 or (merk.has("deckung3") and int(sp.zaehler["deckung"]) > 0 and int(sp.zaehler["gespaeht"]) > 0):
		pruefe(int(sp.zaehler["schilde"]) >= 1, "Schildträger hebt im Ansturm sein Schild")
		var f: Array = merk.get("folge", [0, 9])
		pruefe(int(f[0]) >= 2 and int(f[1]) * 2 <= int(f[0]), "… läuft voran (nach 1,2 s %.1f Felder vor Brakk), %d dahinter, %d davor" % [float(merk.get("abstand", 0.0)), f[0], f[1]])
		var dk: Array = merk.get("deckung2", [0, 1])
		pruefe(int(dk[0]) * 2 >= int(dk[1]), "… nach 2 s sind %d von %d Truppen der Welle hinter dem Schild gedeckt" % dk)
		pruefe(int(sp.zaehler["gespaeht"]) == 1, "Späher markiert Brakk beim ersten Sichtkontakt (einmal je Welle)")
		pruefe(int(sp.zaehler["deckung"]) >= 1, "Plasmawerfer legt Deckung")
		merk["ohne"] = 0.0
		# Brakk zieht weit weg: die Eliten müssen ihm folgen
		var weit := Karte.KEINE
		for versuch in 300:
			var z := Vector2i(randi_range(Werte.ZONE_SPALTEN, Werte.SPALTEN - 1), randi_range(0, Werte.ZEILEN - 1))
			if o.karte.ist_begehbar(z) and o.karte.ist_frei(z) and o.karte.mitte(z).distance_to(k.position) > 9.0 * Werte.ZELLE and o.karte.mitte(z).distance_to(o.schild_mitten[0]) > 8.0 * Werte.ZELLE:
				weit = z
				break
		merk["brakk"] = o.karte.mitte(weit)
		_weiter()


## Eine Elite der Welle kennt Brakks Ort spätestens nach ortung_takt wieder.
func _ortung() -> void:
	var jetzt := o.karte.zelle_bei(k.position)
	for e: Variant in _eliten():
		var t := o.taktik.trupp_von(e as Einheit)
		if not t.is_empty() and Vector2((t["zuletzt"] as Vector2i) - jetzt).length() > 4.5:
			merk["ohne"] = maxf(float(merk["ohne"]), _seit())
	if _seit() > o.wf("ortung_takt") + 6.0:
		var da := _eliten()
		pruefe(not da.is_empty() and da.all(func(e: Variant) -> bool: return o.speerspitze.in_welle(e as Einheit)), "Eliten bleiben in ihrer Welle (%d)" % da.size())
		pruefe(float(merk["ohne"]) <= o.wf("ortung_takt") + 1.1, "Elite verliert Brakk höchstens %.1f s (Funkortung %d s)" % [float(merk["ohne"]), int(o.w("ortung_takt"))])
		_weiter()


## Freie Bahn: Brakk, fünf Felder weiter der Schildträger, dahinter vier Mann.
func _aufbau() -> void:
	for x: Variant in spiel.einheiten.duplicate():
		if x != k and is_instance_valid(x) and not o.speerspitze.in_welle(x as Einheit):
			(x as Einheit).visible = false
	for y in range(1, Werte.ZEILEN - 1):
		for x in range(2, Werte.SPALTEN - 10):
			if feld == Karte.KEINE and _bahn(Vector2i(x, y)):
				feld = Vector2i(x, y)
	for dy in range(-1, 6):   # Platz schaffen
		for dx in range(-1, 11):
			var c := feld + Vector2i(dx, dy)
			if o.karte.in_karte(c) and o.karte.inhalt(c) == Karte.WALL:
				o.karte.fest.erase(c)
				o.karte.entferne(c)
	feld += Vector2i(0, 2)
	merk["brakk"] = o.karte.mitte(feld)
	k.position = merk["brakk"]
	var alle: Array = _eliten()
	var traeger: Einheit = alle.filter(func(e: Variant) -> bool: return Nemesis.art_von(e as Einheit) == "technogunner")[0]
	var t := o.taktik.trupp_von(traeger)
	var mann: Array = []
	for tr: Dictionary in o.trupps:
		for x: Variant in tr["mitglieder"]:
			if x != traeger and Nemesis.lebt(x) and mann.size() < 4 and not (tr["eliten"] as Array).has((x as Node).get_instance_id()):
				mann.append(x)
	pruefe(mann.size() == 4, "vier Mann für die Aufstellung")
	merk["traeger"] = traeger
	merk["mann"] = mann
	merk["trupp"] = t
	_stelle()


## nur freie Felder und Wälle (keine Fabrik, Stellung, kein Turm)
func _bahn(z: Vector2i) -> bool:
	for dy in 6:
		for dx in 9:
			var c := z + Vector2i(dx, dy)
			if not o.karte.ist_frei(c) and (o.karte.inhalt(c) != Karte.WALL or o.karte.gelaende.has(c)):
				return false
	return true


func _stelle() -> void:
	var tr := merk["traeger"] as Einheit
	tr.position = o.karte.mitte(feld + Vector2i(5, 0))
	tr.leben = tr.max_leben
	tr._punkte.clear()
	var i := 0
	for x: Variant in merk["mann"]:
		(x as Einheit).position = o.karte.mitte(feld + Vector2i(6, 0)) + Vector2(0.6 * float(i / 2), 0.5 * float(i % 2) - 0.25) * Werte.ZELLE
		(x as Einheit).leben = (x as Einheit).max_leben
		(x as Einheit)._punkte.clear()
		i += 1
	o.speerspitze.schilde.clear()
	o.speerspitze._bereit.clear()
	o.speerspitze._schild_auf(tr, k)
	o._ziele_pflegen()


func _leben() -> Array:
	var aus: Array = [(merk["traeger"] as Einheit).leben]
	for x: Variant in merk["mann"]:
		aus.append((x as Einheit).leben)
	return aus


func _lanze(ziel: Vector2) -> void:
	ego.hoehe = 0.0
	ego._setze_fuss(k.position)
	var kam := spiel.hd.kamera as Camera3D
	kam.global_position = ego._zu3d(k.position, 0.55)
	kam.look_at(ego._zu3d(ziel, 0.45), Vector3.UP)
	o._ziele_pflegen()
	ego._hitze = [0.0, 0.0]
	ego._lanze_rest = 0.0
	ego._lanze_feuer()


func _lanze_vorn() -> void:
	_stelle()
	var vor := _leben()
	var s: Dictionary = o.speerspitze.schilde[(merk["traeger"] as Einheit).get_instance_id()]
	var sl := float(s["leben"])
	_lanze((merk["traeger"] as Einheit).position)
	pruefe(_leben() == vor, "Ladestrahl frontal: Träger und vier Truppen dahinter unverletzt")
	pruefe(float(s["leben"]) < sl, "… nur der Schild nimmt Schaden (%.0f von %.0f)" % [sl - float(s["leben"]), sl])


func _lanze_seite() -> void:
	_stelle()   # der Schild zeigt nach Westen zu Brakk …
	merk["brakk"] = o.karte.mitte(feld + Vector2i(6, 3))   # … der steht jetzt südlich der Reihe
	k.position = merk["brakk"]
	var vor := _leben()
	var getroffen := 0
	for i in 5:
		var x: Einheit = merk["traeger"] if i == 0 else (merk["mann"] as Array)[i - 1]
		_lanze(x.position)
		if x.leben < float(vor[i]):
			getroffen += 1
	pruefe(getroffen == 5, "Ladestrahl von der Seite: alle fünf treffbar (%d)" % getroffen)


func _bruch() -> void:
	merk["brakk"] = o.karte.mitte(feld)
	k.position = merk["brakk"]
	_stelle()
	var id := (merk["traeger"] as Einheit).get_instance_id()
	var schuesse := 0
	while o.speerspitze.schilde.has(id) and schuesse < 60:
		schuesse += 1
		o.speerspitze.schild_treffer(id, 25.0)
	pruefe(schuesse * 25.0 >= Werte.ELITE_SCHILD_LEBEN and schuesse < 20, "Schild bricht nach %d Pistolentreffern (je 25)" % schuesse)
	var vor := _leben()
	_lanze((merk["traeger"] as Einheit).position)
	pruefe(_leben()[0] < float(vor[0]), "… danach trifft der Ladestrahl wieder")
	pruefe(float(o.speerspitze._bereit[id]) - o.zeit > Werte.ELITE_SCHILD_PAUSE - 0.1, "… und der nächste kommt erst nach %d s" % int(Werte.ELITE_SCHILD_PAUSE))
	_stelle()


func _dauer() -> void:
	var id := (merk["traeger"] as Einheit).get_instance_id()
	if not o.speerspitze.schilde.has(id):
		pruefe(absf(_seit() - Werte.ELITE_SCHILD_SEK) < 0.4, "Schild zerspringt von selbst nach %.1f s" % _seit())
		_weiter()
	elif _seit() > 8.0:
		pruefe(false, "Schild endet nicht")
		_weiter()
