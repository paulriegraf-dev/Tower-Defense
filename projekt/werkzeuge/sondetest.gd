extends SceneTree
## 21.11.: Sonde 7 im Brakk-Mode headless prüfen – Schweben über Mauern und Schrotflinte auf kurze Distanz.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/sondetest.gd -- schweben
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/sondetest.gd -- schrot
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/sondetest.gd -- b1
##
## schweben: Mauerreihe quer vor Sonde 7; Leertaste und W halten → muss auf der Krone landen, dann ohne Leertaste
## von der Krone auf der anderen Seite absteigen; zuletzt wie lange der volle Akku trägt.
## schrot: Gegner 0,3 Felder vor ihr – Einzelschüsse, dann Magazin-Dump (Rechtsklick) mit Rückstoß.
## b1 (7.12., Block B1): kein Doppel-Lasergewehr mehr; MP feuert im Takt; Laser sitzt auf dem Ziel fest und überhitzt
## nach 6 s (ab Stufe 5 nach 8 s); Schild (Dauer, Abklingzeit, fängt Schaden ab, bricht); Sondengewehr trifft mit
## Fläche; alte Statistik-Schlüssel („doppellaser“, „erfassung“) werden beim Laden umbenannt.
## Am Ende „TEST SONDE OK“ oder die Fehler. Schreibt wie das Spiel in user:// – vorher sichern.

var spiel: Node
var ego: EgoModus
var kit: EgoSonde
var karte: Karte
var art := "schweben"
var warte := 10
var schritt := 0
var t0 := 0                     # ms seit Schrittbeginn
var fehler: Array[String] = []
var start_zelle := Vector2i.ZERO
var wand := Vector2i.ZERO
var g: Gegner = null
var akku_t0 := 0
var bilder := 0                 # b1: gezählte Bilder (60 je Sekunde Spielzeit)
var schuesse := 0
var letzt_schuss := 0
var summe := 0.0                # b1: Schaden am Testgegner
var drei: Array = []            # b1: Gegner für die Fläche des Sondengewehrs


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		art = a[0]
	Werte.anfuehrer = "sonde7"
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func taste(k: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = an
	Input.parse_input_event(e)


## Headless gibt es keinen Mausfang (die Ego-Sicht nimmt Klicks nur mit gefangener Maus) – direkt die Belegung.
func maus(rechts: bool, an: bool) -> void:
	ego._aktion("rechts" if rechts else "links", an)


func ms() -> int:
	return Time.get_ticks_msec() - t0


func weiter() -> void:
	schritt += 1
	t0 = Time.get_ticks_msec()


func ende() -> void:
	print("TEST SONDE OK" if fehler.is_empty() else "TEST SONDE FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null or not (ego.kit is EgoSonde):
			ego = null
			return false
		kit = ego.kit
		karte = spiel.karte
		ego.brakk.fortschritt.stufe = 10   # alle Waffen frei
		t0 = Time.get_ticks_msec()
		print("Sonde 7 bereit, Mauerhöhe H=%.2f, Schwebehöhe %.2f" % [ego.hd.H, float(Werte.SONDE7["schweben"]["hoehe"])])
	ego.brakk.leben = ego.brakk.max_leben
	if art == "schweben":
		_schweben()
	elif art == "b1":
		_b1()
	elif art == "laserhund":
		_laserhund()
	else:
		_schrot()
	return false


## Freie Reihe: vier freie Felder nebeneinander nach rechts; das dritte wird Mauer.
func _bahn() -> bool:
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 6):
			var ok := true
			for dx in 6:
				for dy in [-1, 0, 1]:
					var z := Vector2i(x + dx, y + dy)
					if not karte.ist_frei(z) or karte.ist_basis(z) or karte.checkpoints.has(z):
						ok = false
			if ok:
				start_zelle = Vector2i(x, y)
				wand = Vector2i(x + 2, y)
				return true
	return false


func _stelle(z: Vector2i) -> void:
	ego.brakk.oben = false
	ego.brakk.posten_zelle = Karte.KEINE
	ego.hoehe = 0.0
	ego.steig = 0.0
	ego._setze_fuss(karte.mitte(z))
	ego.gier = -PI / 2.0   # Blick nach rechts (+x)
	ego.nick = 0.0


func _schweben() -> void:
	match schritt:
		0:
			if not _bahn():
				pruefe(false, "keine freie Reihe für die Mauer")
				ende()
				return
			karte.setze(wand, Karte.WALL)
			karte.aktualisiere_pfad()
			_stelle(start_zelle)
			kit.akku = float(Werte.SONDE7["schweben"]["akku"])
			print("Start %s, Mauer %s" % [start_zelle, wand])
			taste(KEY_SPACE, true)
			taste(KEY_W, true)
			weiter()
		1:
			# hinauf: muss auf der Mauerkrone landen
			if ego.brakk.oben:
				pruefe(karte.zelle_bei(ego._fuss2d()) == wand, "landet auf der Mauerkrone (nach %d ms, Höhe %.2f)" % [ms(), ego.hoehe])
				taste(KEY_W, false)
				taste(KEY_SPACE, false)
				weiter()
			elif ms() > 6000:
				pruefe(false, "kommt nicht auf die Mauer: Höhe %.2f, Fuß %s (Mauer %s), oben=%s" % [ego.hoehe, karte.zelle_bei(ego._fuss2d()), wand, ego.brakk.oben])
				taste(KEY_W, false)
				taste(KEY_SPACE, false)
				ende()
		2:
			# Leertaste los: sinkt auf die Krone
			if ms() > 2500:
				pruefe(ego.brakk.oben and absf(ego.hoehe - ego.hd.H) < 0.01, "steht auf der Krone (Höhe %.2f = H %.2f, oben=%s)" % [ego.hoehe, ego.hd.H, ego.brakk.oben])
				taste(KEY_W, true)
				weiter()
		3:
			# ohne Leertaste weiter nach rechts: von der Krone absteigen
			var z := karte.zelle_bei(ego._fuss2d())
			if not ego.brakk.oben and z.x > wand.x and ego.hoehe <= 0.001:
				pruefe(true, "von der Krone abgestiegen, unten auf %s (nach %d ms)" % [z, ms()])
				taste(KEY_W, false)
				weiter()
			elif ms() > 6000:
				pruefe(false, "kommt nicht von der Krone: Fuß %s, Höhe %.2f, oben=%s" % [z, ego.hoehe, ego.brakk.oben])
				taste(KEY_W, false)
				weiter()
		4:
			# zurück über die Mauer nach links (Blick drehen), wieder mit Leertaste – über die Mauer hinweg
			ego.gier = PI / 2.0
			kit.akku = float(Werte.SONDE7["schweben"]["akku"])
			taste(KEY_SPACE, true)
			taste(KEY_W, true)
			weiter()
		5:
			var z := karte.zelle_bei(ego._fuss2d())
			if z.x < wand.x and not ego.brakk.oben:
				pruefe(true, "über die Mauer zurück nach %s (nach %d ms)" % [z, ms()])
				taste(KEY_W, false)
				taste(KEY_SPACE, false)
				weiter()
			elif ms() > 8000:
				pruefe(false, "nicht über die Mauer zurück: Fuß %s, Höhe %.2f, oben=%s" % [z, ego.hoehe, ego.brakk.oben])
				taste(KEY_W, false)
				taste(KEY_SPACE, false)
				weiter()
		6:
			# auf den Boden, dann Akku-Dauer messen
			if ego.hoehe <= 0.001 and ms() > 500:
				_stelle(start_zelle)
				kit.akku = float(Werte.SONDE7["schweben"]["akku"])
				taste(KEY_SPACE, true)
				akku_t0 = Time.get_ticks_msec()
				weiter()
			elif ms() > 6000:
				pruefe(false, "kommt nicht zum Boden: Höhe %.2f" % ego.hoehe)
				ende()
		7:
			if kit.akku <= 0.0:
				var sek := (Time.get_ticks_msec() - akku_t0) / 1000.0
				pruefe(absf(sek - float(Werte.SONDE7["schweben"]["akku"])) < 0.6, "voller Akku trägt %.1f s Schweben (Höhe dabei %.2f)" % [sek, ego.hoehe])
				taste(KEY_SPACE, false)
				ende()
			elif ms() > 9000:
				pruefe(false, "Akku leert sich nicht (%.2f)" % kit.akku)
				taste(KEY_SPACE, false)
				ende()


func _gegner_vor(abstand_felder: float, typ: String = "hund") -> Gegner:
	var n := Gegner.new()
	spiel.figuren.add_child(n)
	n.start(spiel, karte, typ, 1.0, start_zelle, karte.erstes_ziel())
	spiel.gegner.append(n)
	n.position = ego._fuss2d() + Vector2(abstand_felder * Werte.ZELLE, 0.0)
	n.set_process(false)   # steht still vor ihr
	return n


func _schrot() -> void:
	match schritt:
		0:
			if not _bahn():
				pruefe(false, "keine freie Reihe")
				ende()
				return
			spiel.starte_welle(true)   # wie im Spiel: Welle läuft (Zerfall des Schwarmgeists braucht die Wellendaten)
			_stelle(start_zelle)
			ego.nick = -0.3
			g = _gegner_vor(0.3)
			kit._rufe("schrot")
			kit._wechsel_t = 1.0
			pruefe(kit.waffe == "schrot", "Schrotflinte gewechselt (Magazin %d)" % int(kit.munition.get("schrot", 0)))
			maus(false, true)
			weiter()
		1:
			# Einzelschüsse links, bis das Magazin halb leer ist
			if int(kit.munition.get("schrot", 0)) <= 4 or kit.waffe != "schrot" or ms() > 6000:
				maus(false, false)
				pruefe(true, "Einzelschüsse aus 0,3 Feldern ohne Absturz (Gegner %s)" % ("tot" if not is_instance_valid(g) or g._tot else "lebt, %d Leben" % roundi(g.leben)))
				weiter()
		2:
			if ms() > 300:
				_schrot_bereit()
				g = _gegner_vor(0.3, "schwarm")
				maus(true, true)   # Magazin-Dump mit Rückstoß
				weiter()
		3:
			if ms() > 100:
				maus(true, false)
			if ms() > 2500:
				pruefe(kit.waffe == "schrot" and (kit._laedt("schrot") or int(kit.munition.get("schrot", 0)) == int(Werte.SONDE7["schrot"]["magazin"])),
					"Magazin-Dump aus 0,3 Feldern ohne Absturz, Schrotflinte bleibt und lädt nach (Höhe jetzt %.2f, oben=%s)" % [ego.hoehe, ego.brakk.oben])
				weiter()
		4:
			# Dump direkt auf den Gegner im selben Punkt (Abstand 0)
			_stelle(start_zelle)
			_schrot_bereit()
			g = _gegner_vor(0.0)
			ego.nick = -1.4   # senkrecht nach unten
			kit._rechts_druck()
			_schrot_bereit()
			kit._schrot(8)
			pruefe(true, "Abstand 0 und Blick senkrecht nach unten ohne Absturz")
			weiter()
		5:
			# 25 s echte Welle: immer zum vordersten Gegner, aus 0,3 Feldern Einzelschüsse und Dumps im Wechsel
			if ms() > 25000:
				pruefe(ego.treffer_zahl > 0, "25 s Welle aus 0,3 Feldern: %d Treffer, %d Dumps, Welle %d" % [ego.treffer_zahl, int(kit.f().zaehler.get("schrot_alles", 0)), spiel.welle])
				ende()
				return
			var ziel: Gegner = null
			for e: Gegner in spiel.gegner:
				if is_instance_valid(e) and not e._tot and karte.ist_begehbar(karte.zelle_bei(e.position)):
					ziel = e
					break
			if ziel == null:
				return
			ego.brakk.oben = false
			ego._setze_fuss(ziel.position - Vector2(0.3 * Werte.ZELLE, 0.0))
			ego.gier = -PI / 2.0
			ego.nick = -0.4
			if kit.waffe != "schrot":
				_schrot_bereit()
			if Engine.get_process_frames() % 20 == 0:
				maus(true, true)
				maus(true, false)
			else:
				maus(false, true)


## 8.12.: Schrotflinte in der Hand, voll, ohne Wechselsperre.
func _schrot_bereit() -> void:
	kit._nachladen = 0.0
	kit._wechsel_rest = 0.0
	if kit.waffe != "schrot":
		kit._rufe("schrot")
	kit._w_laden.erase("schrot")
	kit.munition["schrot"] = int(Werte.SONDE7["schrot"]["magazin"])
	kit._wechsel_t = 1.0


# ------------------------------------------------------------------ 7.12. (Block B1)

## Blick genau auf die Mitte des Gegners (wie ein Spieler, der ihn im Fadenkreuz hält).
func _ziele(e: Gegner) -> void:
	var von := ego.hd.kamera.global_position
	var c := kit._mitte3d(e)
	var d := c - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


func _b1() -> void:
	match schritt:
		0:
			if ego.landet():
				return   # erst nach der Landung hat die Ego-Sicht Tasten (EgoModus._frei)
			if not _bahn():
				pruefe(false, "keine freie Reihe")
				ende()
				return
			var bel: Dictionary = Werte.ANFUEHRER_EGO["sonde7"]
			pruefe(bel["tasten"]["E"] == "schild" and not bel["ab"].has("doppellaser") and int(bel["ab"]["schild"]) == 3, "E = Schild ab Stufe 3, kein Doppel-Lasergewehr in der Belegung")
			pruefe(not Werte.SONDE7.has("doppellaser") and not Werte.SONDE7_WAFFEN.has("doppellaser"), "kein Doppel-Lasergewehr in den Werten")
			kit._rufe("doppellaser")
			pruefe(kit.waffe == "", "„doppellaser“ ruft keine Waffe")
			# Rückfall der alten Statistik-Schlüssel
			var alt := {"doppellaser": 100.0, "erfassung": 40.0, "schild": 5.0, "buendel": 7.0}
			var neu := BrakkFortschritt.umbenannt(alt)
			pruefe(is_equal_approx(float(neu.get("schild", 0.0)), 105.0) and is_equal_approx(float(neu.get("laser_hand", 0.0)), 40.0) and is_equal_approx(float(neu.get("mp", 0.0)), 7.0) and not neu.has("doppellaser"), "alte Schlüssel umbenannt: %s" % str(neu))
			var z := BrakkFortschritt.umbenannt({"waffe_doppellaser": 3, "erfassungen": 2}, BrakkFortschritt.ZAEHLER_ALT)
			pruefe(int(z.get("schild", 0)) == 3 and int(z.get("laser", 0)) == 2, "alte Zähler umbenannt: %s" % str(z))
			spiel.starte_welle(true)
			_stelle(start_zelle)
			g = _gegner_vor(2.0, "hund")
			g.set_physics_process(false)   # steht wirklich still (läuft sonst im Physik-Takt los)
			g.max_leben = 1e9
			g.leben = 1e9
			bilder = 0
			schuesse = 0
			letzt_schuss = kit.hbild.schuss_ms
			maus(false, true)
			weiter()
		1:
			# MP: 2 s Spielzeit Dauerfeuer links
			if not is_instance_valid(g) or g._tot:
				pruefe(false, "Testgegner gefallen (Schritt %d)" % schritt)
				ende()
				return
			summe += 1e9 - g.leben   # abgezogener Schaden seit dem letzten Bild
			g.leben = 1e9
			bilder += 1
			_ziele(g)
			if kit.hbild.schuss_ms != letzt_schuss:
				schuesse += 1
				letzt_schuss = kit.hbild.schuss_ms
			if ms() >= 2000:
				maus(false, false)
				var soll := (ms() / 1000.0) / float(Werte.SONDE7["mp"]["takt"])
				pruefe(absf(schuesse - soll) <= maxf(2.5, soll * 0.15), "MP feuert im Takt: %d Schüsse in %.2f s (soll ≈ %.0f)" % [schuesse, ms() / 1000.0, soll])
				pruefe(summe > 0.0, "MP trifft (%.0f Schaden, Statistik „mp“ %.0f)" % [summe, float(kit.f().schaden_quellen.get("mp", 0.0))])
				summe = 0.0
				ego.brakk.fortschritt.stufe = 4   # Hitze ohne Stufe-5-Verlängerung
				kit._hitze = 0.0
				kit._sperre = 0.0
				bilder = 0
				maus(true, true)
				weiter()
		2:
			# Laser: auf dem Ziel festgesetzt, überhitzt nach 6 s
			if not is_instance_valid(g) or g._tot:
				pruefe(false, "Testgegner gefallen (Schritt %d)" % schritt)
				ende()
				return
			summe += 1e9 - g.leben   # abgezogener Schaden seit dem letzten Bild
			g.leben = 1e9
			bilder += 1
			_ziele(g)
			if ms() >= 500 and bilder > 0:
				bilder = -100000   # einmal
				pruefe(kit._laser_an and kit._laser_ziel == g, "Laser sitzt auf dem Ziel fest")
				pruefe(summe > 0.0, "Laser trifft (%.0f Schaden, Statistik „laser_hand“ %.0f)" % [summe, float(kit.f().schaden_quellen.get("laser_hand", 0.0))])
			if ms() >= 1000 and akku_t0 == 0:
				akku_t0 = 1
				g.position += Vector2(0.0, 0.3 * Werte.ZELLE)   # Ziel geht ein Stück zur Seite: Laser folgt
			if ms() >= 1300 and akku_t0 == 1:
				akku_t0 = 2
				pruefe(kit._laser_ziel == g, "Laser folgt dem Ziel zur Seite")
			if kit._sperre > 0.0:
				var sek := ms() / 1000.0
				pruefe(absf(sek - float(Werte.SONDE7["hitze"]["sek"])) < 0.3, "Laser überhitzt nach %.2f s (soll %.1f)" % [sek, float(Werte.SONDE7["hitze"]["sek"])])
				pruefe(not kit._laser_an or kit._sperre > 0.0, "gesperrt nach dem Überhitzen")
				maus(true, false)
				ego.brakk.fortschritt.stufe = 10
				pruefe(is_equal_approx(kit._hitze_sek(), float(Werte.SONDE7["hitze"]["sek_spaet"])), "ab Stufe %d trägt der Laser %.0f s" % [int(Werte.SONDE7["hitze"]["spaet_ab"]), kit._hitze_sek()])
				weiter()
			elif ms() > 10000:
				pruefe(false, "Laser überhitzt nicht (Hitze %.2f)" % kit._hitze)
				maus(true, false)
				weiter()
		3:
			# Schild
			var d: Dictionary = Werte.SONDE7["schild"]
			kit._schild_rest = 0.0
			kit._schild()
			pruefe(kit.schild_an() and is_equal_approx(kit._schild_hp, float(d["selbst"])), "Schild an mit %.0f" % kit._schild_hp)
			pruefe(is_equal_approx(kit._schild_t, float(d["sek"])) and is_equal_approx(kit._schild_rest, float(d["abkling"])), "Schild hält %.0f s, Abklingzeit %.0f s" % [kit._schild_t, kit._schild_rest])
			var k: Kommandant = ego.brakk
			k.leben = k.max_leben
			var vorher := k.leben
			k.nimm_schaden(50.0)
			pruefe(is_equal_approx(k.leben, vorher) and kit._schild_hp < float(d["selbst"]), "Schild fängt den Treffer ab (Leben %.0f → %.0f, Schild %.0f)" % [vorher, k.leben, kit._schild_hp])
			var rest := kit._schild_hp
			k.nimm_schaden(rest + 30.0)
			pruefe(not kit.schild_an() and k.leben < vorher and k.leben > vorher - rest - 30.0, "Schild bricht, nur der Überschuss trifft (Leben %.0f)" % k.leben)
			var cd := kit._schild_rest
			kit._schild()
			pruefe(not kit.schild_an(), "Schild in der Abklingzeit nicht wieder auslösbar (%.1f s)" % cd)
			kit._schild_rest = 0.0
			kit._schild()
			bilder = 0
			weiter()
		4:
			bilder += 1
			ego.brakk.unverwundbar = 1.0   # nur die Dauer messen, Gegner der Welle sollen ihn nicht brechen
			if not kit.schild_an():
				ego.brakk.unverwundbar = 0.0
				var sek := ms() / 1000.0
				pruefe(absf(sek - float(Werte.SONDE7["schild"]["sek"])) < 0.2, "Schild endet nach %.2f s" % sek)
				weiter()
			elif ms() > 8000:
				pruefe(false, "Schild endet nicht")
				weiter()
		5:
			# 8.12. (Paul): Waffen frei wechseln mit Sperre; Schild und Pistole statt Sondengewehr
			pruefe(not Werte.SONDE7.has("sondengewehr") and Werte.SONDE7_WAFFEN.has("schildpistole") and Werte.ANFUEHRER_EGO["sonde7"]["tasten"]["X"] == "schildpistole",
				"Schild und Pistole auf X statt Sondengewehr")
			kit._wechsel_rest = 0.0
			if kit.waffe != "":
				kit._wechsel_zu("")
				kit._wechsel_rest = 0.0
			kit._rufe("schildpistole")
			pruefe(kit.waffe == "schildpistole" and kit._wechsel_rest > 0.0, "Wechsel zu Schild und Pistole, Sperre läuft (%.1f s)" % kit._wechsel_rest)
			kit._rufe("schrot")
			pruefe(kit.waffe == "schildpistole", "Wechsel während der Sperre geht nicht")
			kit._wechsel_rest = 0.0
			kit._rufe("schildpistole")
			pruefe(kit.waffe == "", "dieselbe Taste nochmal: zurück zur MP")
			kit._wechsel_rest = 0.0
			kit._rufe("schildpistole")
			kit._wechsel_t = 1.0
			_stelle(start_zelle)   # Blick waagerecht nach rechts
			var g1 := _gegner_vor(2.0, "hund")
			var g2 := _gegner_vor(0.9, "hund")
			g2.position += Vector2(0.0, 0.25 * Werte.ZELLE)
			for e: Gegner in [g1, g2]:
				e.set_physics_process(false)
				e.max_leben = 1e6
				e.leben = 1e6
			drei = [g1, g2]
			weiter()
		6:
			if ms() < 150:
				return   # die Kamera übernimmt den neuen Blick erst im nächsten Bild
			var g1: Gegner = drei[0]
			var g2: Gegner = drei[1]
			_ziele(g1)
			kit._takt_l = 0.0
			var vorher_m := int(kit.munition.get("schildpistole", 0))
			kit._pistole()
			pruefe(int(kit.munition.get("schildpistole", 0)) == vorher_m - 1, "Pistole verbraucht einen Schuss (%d → %d)" % [vorher_m, int(kit.munition.get("schildpistole", 0))])
			# Schild hoch fängt 70 % ab
			kit._rechts = true
			kit.weiter(0.016, true)
			pruefe(kit._schild_hoch and kit.tempo_faktor() < 1.0, "Rechtsklick hält den Schild hoch (Tempo %.2f)" % kit.tempo_faktor())
			var k: Kommandant = ego.brakk
			k.leben = k.max_leben
			var e0: float = kit._sh_energie
			k.leben -= 100.0
			kit.nach_treffer(k, 100.0)
			pruefe(absf((k.max_leben - k.leben) - 30.0) < 0.5 and absf((e0 - kit._sh_energie) - 70.0) < 0.5, "Schild fängt 70 von 100 ab (Leben −%.0f, Energie −%.0f)" % [k.max_leben - k.leben, e0 - kit._sh_energie])
			kit._rechts = false
			kit.weiter(0.016, true)
			# Schildstoß: Gegner vor ihr zurück, betäubt, Schaden
			ego.gier = -PI / 2.0
			ego.nick = -0.2
			var g2_vorher := g2.position
			var vor := Vector2(ego._vorne().x, ego._vorne().z).normalized()
			kit._stoss_rest = 0.0
			kit.aktion("schub", true)
			pruefe(kit._stoss_dash and kit._schub >= 0.0, "Schildstoß startet als Schub mit vorgehaltenem Schild")
			for i in 40:   # 8.12.: der Stoß läuft jetzt als Schub (Shift) – Gegner im Weg und am Ende im Kegel
				kit.weiter(1.0 / 60.0, true)
			var weg := (g2.position - g2_vorher).dot(vor)
			pruefe(1e6 - g2.leben > 0.0 and weg > 4.0 and g2.betaeubt > 0.0,
				"Shift mit Schild = Schildstoß: %.0f Schaden, %.0f px nach vorn weggepresst, betäubt %.1f s" % [1e6 - g2.leben, weg, g2.betaeubt])
			pruefe(kit._stoss_rest > 0.0 and kit._schub < 0.0 and not kit._stoss_dash, "Abklingzeit läuft, Schub vorbei")
			# Teleport auf einen Erdwall: Ziel knapp neben dem Wall rastet oben ein
			kit._wechsel_rest = 0.0
			kit._rufe("schildpistole")
			ende()


# ------------------------------------------------------------------ 12.12. (Paul: Spiel friert beim Laser auf einen Hund ein)

## laserhund: Laser halten auf Hunde mit echtem Leben, die laufen und fallen – der Laser hält weiter, bis alle tot sind.
## Je Bild die Rechenzeit messen; ein Bild über 2 s = eingefroren.
var _hunde: Array = []
var _bild_ms := 0
var _laengstes := 0

func _laserhund() -> void:
	var jetzt := Time.get_ticks_msec()
	if _bild_ms > 0:
		_laengstes = maxi(_laengstes, jetzt - _bild_ms)
		if jetzt - _bild_ms > 100:
			print("langes Bild: %d ms bei %d ms" % [jetzt - _bild_ms, ms()])
	_bild_ms = jetzt
	match schritt:
		0:
			if ego.landet():
				return
			if not _bahn():
				pruefe(false, "keine freie Reihe")
				ende()
				return
			spiel.starte_welle(true)
			_stelle(start_zelle)
			if OS.get_cmdline_user_args().has("schulter") and ego.schulter != null:
				ego.schulter.setze(true)
				print("Schulter an: %s" % ego.schulter_an())
			for i in 6:
				var h := _gegner_vor(1.5 + i * 0.5, "hund")
				h.set_process(true)
				h.position.y += (i % 3 - 1) * 0.3 * Werte.ZELLE
				if i == 0 and OS.get_cmdline_user_args().has("boss"):
					h.mache_boss("hund", 10)
					h.max_leben = minf(h.max_leben, 2500.0)
					h.leben = h.max_leben
				if OS.get_cmdline_user_args().has("galopp"):
					h.faehigkeit = "galopp"
					h.galopp_rest = 3
				_hunde.append(h)
			maus(true, true)
			weiter()
		1:
			kit._hitze = 0.0
			kit._sperre = 0.0
			var lebt: Gegner = null
			for h in _hunde:
				if is_instance_valid(h) and not (h as Gegner)._tot:
					lebt = h
					break
			if lebt != null:
				_ziele(lebt)
			if ms() > 20000 or (lebt == null and ms() > 1500):
				maus(true, false)
				var tot := 0
				for h in _hunde:
					if not is_instance_valid(h) or (h as Gegner)._tot:
						tot += 1
				pruefe(tot > 0, "Laser tötet Hunde (%d von %d)" % [tot, _hunde.size()])
				pruefe(_laengstes < 2000, "kein Einfrieren (längstes Bild %d ms)" % _laengstes)
				print("ShaderHalter: %d Merkmal-Kombinationen gehalten" % ShaderHalter.anzahl())
				ende()
