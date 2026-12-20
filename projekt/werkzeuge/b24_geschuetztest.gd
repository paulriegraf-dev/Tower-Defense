extends SceneTree
## Befehl 24, Überläufer – die zwei Myriaden-Geschütze: kommen mit der ersten Myriaden-Fabrik, [E] zum Ein- und Aussteigen
## ohne Lichttreppe, Hinweis nur in Reichweite und beim Hinsehen, Holo-Schild vorn −85 %, von oben und hinten voll,
## Überhitzen, Ausfall und Neuaufbau nach 45 s, unbemannt halbe Laserwirkung, schweigen bei besetztem Myriaden-HQ.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_geschuetztest.gd

var spiel: Node
var o: Order24
var k: Kommandant
var ego: EgoModus
var w: BefehlGeschuetze
var warte := 10
var fehler := 0
var schritt := 0
var seit := 0.0
var merk := {}
var ziel: Einheit = null


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	fehler += 0 if ok else 1


func _initialize() -> void:
	seed(11)
	Nemesis.datei = "user://nemesis_geschuetz.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"geheim_ab": 2, "herausforderer": false, "flucht_sek": 0, "ueberleben_sek": 0, "geheim_cp_sek": 9999,
		"elite_ab": 0, "elite_takt": 99999, "elite_jede": 0, "vorstoss": false, "welle_takt": 99999, "welle_takt_min": 99999,
		"jagd_anteil": 0, "produktion_sek": 99999, "lager_neu_ab": 99999, "myr_takt": 99999}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _weiter() -> void:
	schritt += 1
	seit = o.zeit


func _leer() -> void:
	for e: Einheit in o._truppen():
		spiel.einheiten.erase(e)
		e.queue_free()
	spiel.brakk_geschosse.braende.clear()


func _treffer(von: Vector2, oben: bool) -> float:
	k.leben = k.max_leben
	k.unverwundbar = 0.0
	spiel.brakk_geschosse._von_oben = oben
	spiel.brakk_geschosse._treffe_brakk(20.0, "technogunner", "test", von, false)
	spiel.brakk_geschosse._von_oben = false
	return k.max_leben - k.leben


func _schau(g: Dictionary, weg: float, drehung: float = 0.0) -> void:
	var ort: Vector2 = g["ort"]
	var winkel := float(g["basis"])
	for d: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:   # freie Stelle rundherum, am liebsten dahinter
		var p := ort - Vector2.from_angle(float(g["basis"]) + d) * weg * Werte.ZELLE
		if ego._passt_unten(p):
			winkel = (ort - p).angle()
			ego._setze_fuss(p)
			break
	ego.gier = BefehlGeschuetze._gier(winkel + drehung)
	ego.nick = -0.2
	ego._kamera()


func _process(d: float) -> bool:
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
	w = o.geschuetze
	if not o.geheim or ego == null:
		k.leben = k.max_leben
		return false
	return _test(d)


func _test(_d: float) -> bool:
	if schritt > 0 and schritt < 99:
		o._terminal_erklaert = true
	match schritt:
		0:
			_leer()
			pruefe(w.liste.is_empty() and not w.erschienen, "ohne Myriaden-Fabrik steht kein Geschütz")
			spiel.budget = 5000
			var gebaut := ""
			for x in range(0, Werte.ZONE_SPALTEN):
				for y in Werte.ZEILEN:
					if o.myr_fabriken.is_empty():
						gebaut = o.myr_bauen("sani", Vector2i(x, y), o.karte.mitte(Vector2i(x, y)))
			pruefe(o.myr_fabriken.size() == 1, "erste Myriaden-Fabrik gebaut %s" % gebaut)
			pruefe(w.liste.size() == 2, "damit kommen genau zwei Geschütze")
			var hq := o.hq_mitte()
			if w.liste.size() == 2:
				pruefe((w.liste[0]["ort"] as Vector2).y < hq.y and (w.liste[1]["ort"] as Vector2).y > hq.y, "eins auf jeder Seite des Myriaden-HQ")
				for g in w.liste:
					var z: Vector2i = g["zelle"]
					pruefe(not o.myr_fabriken.has(z) and not o.karte.pfad.has(z) and (g["ort"] as Vector2).distance_to(k.position) >= 2.0 * Werte.ZELLE and w._wall_abstand(z) > 1.4,
						"Platz %s: nicht auf Fabrik, Weg oder Brakk, kein Wall daneben (%.1f Felder), Blick %.0f°" % [z, w._wall_abstand(z), rad_to_deg(float(g["basis"]))])
				pruefe(o.myr_bauen("sani", w.liste[0]["zelle"], w.liste[0]["ort"]) != "", "auf ein Geschütz lässt sich keine Fabrik bauen")
			_weiter()
		1:
			if w.liste.all(func(g: Dictionary) -> bool: return w.steht(g)) or _seit() > 6.0:
				pruefe(_seit() < 4.0, "beide sind nach %.1f s gelandet" % _seit())
				var g := w.liste[0]
				_schau(g, 1.2)
				pruefe(w.im_blick(ego) == 0 and w.hinweis(0).contains("[E]"), "nah und im Blick: Hinweis")
				_schau(g, 1.2, PI * 0.6)
				pruefe(w.im_blick(ego) < 0, "nah, aber weggedreht: kein Hinweis")
				_schau(g, 2.6)
				pruefe(w.im_blick(ego) < 0, "zu weit weg: kein Hinweis")
				_schau(g, 1.2)
				ego._aktion("E", true)
				pruefe(w.sitzt == 0 and ego._treppe == null, "[E] setzt Brakk ins Geschütz, keine Lichttreppe")
				_weiter()
		2:
			if _seit() > 0.2:
				var g := w.liste[0]
				var vorn: Vector2 = g["ort"] + Vector2.from_angle(float(g["basis"])) * 4.0 * Werte.ZELLE
				var hinten: Vector2 = g["ort"] - Vector2.from_angle(float(g["basis"])) * 4.0 * Werte.ZELLE
				var voll := _treffer(hinten, false)
				var gedeckt := _treffer(vorn, false)
				var oben := _treffer(vorn, true)
				pruefe(voll > 0.0 and absf(gedeckt / voll - 0.15) < 0.01, "von vorn kommen %.0f %% durch (Soll 15)" % (100.0 * gedeckt / maxf(voll, 0.01)))
				pruefe(absf(oben - voll) < 0.01, "von oben und von hinten voll")
				pruefe(float(g["leben"]) < float(g["max"]), "das Geschütz trägt einen Teil davon")
				ego.gier = BefehlGeschuetze._gier(float(g["basis"]) + 2.5)
				_weiter()
		3:
			if _seit() > 0.2:
				pruefe(absf(w.schwenk()) <= 1.001, "der Blick bleibt im Schwenkbogen (%.2f)" % w.schwenk())
				ego._aktion("leertaste", true)
				pruefe(w.sitzt < 0 and ego.hoehe < 0.01, "Leertaste steigt aus, ohne Sprung")
				_schau(w.liste[0], 1.2)
				ego._aktion("E", true)
				ego._aktion("E", true)
				pruefe(w.sitzt < 0 and ego._treppe == null, "[E] steigt auch wieder aus, keine Lichttreppe")
				_schau(w.liste[0], 1.2)
				ego._aktion("E", true)
				merk = {"schuesse": w.schuesse}
				_weiter()
		4:
			# Technoclan vor die Läufe, Dauerfeuer bis zum Überhitzen
			var g := w.liste[0]
			if ziel == null:
				ziel = o._neue_truppe("technogunner", g["zelle"], 1)
				ziel.max_leben = 1e6
				ziel.leben = 1e6
			ziel.position = g["ort"] + Vector2.from_angle(float(g["basis"])) * 3.0 * Werte.ZELLE
			ego.gier = BefehlGeschuetze._gier(float(g["basis"]))
			ego.nick = -0.16
			k.leben = k.max_leben
			ego._feuer = true
			var dt := 1.0 / 60.0
			ego.set_process(false)   # headless hat die Maus nicht: den Abzug hier selbst führen
			w.ego_weiter(ego, dt, true)
			ego._kick = 0.0
			ego._kamera()
			merk["t"] = float(merk.get("t", 0.0)) + dt
			if w.ueberhitzt or float(merk["t"]) > 9.0:
				var n: int = w.schuesse - int(merk["schuesse"])
				pruefe(w.ueberhitzt and float(merk["t"]) > 5.5 and float(merk["t"]) < 7.0, "Dauerfeuer überhitzt nach %.1f s" % float(merk["t"]))
				pruefe(n >= 55 and n <= 62, "%d Schuss im Feuerstoß" % n)
				var soll := n * o.wf("geschuetz_schaden") * float(w._wachstum()["schaden"])
				print("Schaden im Feuerstoß %.0f (höchstens %.0f), %.0f je Sekunde" % [1e6 - ziel.leben, soll, (1e6 - ziel.leben) / float(merk["t"])])
				pruefe(1e6 - ziel.leben > soll * 0.5, "der Feuerstoß trifft")
				ego._feuer = false
				merk["t"] = 0.0
				_weiter()
		5:
			k.leben = k.max_leben
			w.ego_weiter(ego, 1.0 / 60.0, true)
			merk["t"] = float(merk["t"]) + 1.0 / 60.0
			if not w.ueberhitzt or float(merk["t"]) > 5.0:
				ego.set_process(true)
				pruefe(absf(float(merk["t"]) - 2.5) < 0.1, "nach %.1f s wieder feuerbereit (Soll 2,5)" % float(merk["t"]))
				# Ausfall
				var g := w.liste[0]
				g["leben"] = 1.0
				k.unverwundbar = 0.0
				k.leben = k.max_leben
				w.treffer(40.0, "plasmawerfer", g["ort"] + Vector2.from_angle(float(g["basis"])) * 200.0, false)
				pruefe(str(g["zustand"]) == "kaputt" and w.sitzt < 0 and not k.gefallen, "fällt das Geschütz, fliegt Brakk heraus und lebt")
				_leer()
				ziel = null
				_weiter()
		6:
			k.leben = k.max_leben
			if w.steht(w.liste[0]) or _seit() > 50.0:
				pruefe(absf(_seit() - 45.0) < 0.5, "Neuaufbau nach %.1f s (Soll 45)" % _seit())
				merk = {"vor": w.unbemannt_schaden}
				var g := w.liste[0]
				ego._setze_fuss(o.karte.mitte(o.karte.zelle_bei(o.hq_mitte()) + Vector2i(0, 0)))
				ziel = o._neue_truppe("technogunner", g["zelle"], 1)
				ziel.max_leben = 1e6
				ziel.leben = 1e6
				_weiter()
		7, 8:
			k.leben = k.max_leben
			var g := w.liste[0]
			w.liste[1]["abkling"] = 1.0   # nur eins messen
			ziel.position = g["ort"] + Vector2.from_angle(float(g["basis"])) * 2.0 * Werte.ZELLE
			if schritt == 7 and _seit() > 10.0:
				var je := (w.unbemannt_schaden - float(merk["vor"])) / 10.0
				var soll := float(Werte.LASER["schaden"]) / float(Werte.LASER["abklingzeit"]) * 0.5 * float(w._wachstum()["schaden"])
				pruefe(absf(je / soll - 1.0) < 0.25, "unbemannt %.1f Schaden/s, halber Laser wäre %.1f" % [je, soll])
				o.ueberlaeufer.myr_hq_besetzt = true
				merk["vor"] = w.unbemannt_schaden
				_weiter()
			elif schritt == 8 and _seit() > 3.0:
				pruefe(w.unbemannt_schaden == float(merk["vor"]), "Myriaden-HQ besetzt: die Geschütze schweigen")
				_schau(g, 1.2)
				ego._aktion("E", true)
				pruefe(w.sitzt < 0, "… und lassen sich nicht bemannen")
				o.ueberlaeufer.myr_hq_besetzt = false
				merk["vor"] = w.unbemannt_schaden
				_weiter()
		9:
			k.leben = k.max_leben
			ziel.position = w.liste[0]["ort"] + Vector2.from_angle(float(w.liste[0]["basis"])) * 2.0 * Werte.ZELLE
			if _seit() > 3.0:
				pruefe(w.unbemannt_schaden > float(merk["vor"]), "nach der Rückeroberung feuern sie wieder")
				print("Ergebnis: %s" % ("alles in Ordnung" if fehler == 0 else "%d FEHLER" % fehler))
				quit(1 if fehler > 0 else 0)
				return true
	return false


func _seit() -> float:
	return o.zeit - seit
