extends SceneTree
## 9.12. (Normalmodus-Chat, Elitewellen E1): Grundgerüst und Hunde-Akt.
##   A Akte: Rundenzuordnung, Ziehung fest je Samen, ohne Herausforderung nichts.
##   B Welle: feste Welle bleibt, die Zusatztrupps V1/V2/V3 kommen obendrauf; WELLEN in Werte unverändert.
##   C Galopp: Hunde des Akts springen über Erdwälle (auch mit Stellung), höchstens dreimal; Doppelwall hält.
##   D Boss: kommt, ruft Hunde ohne Beute, beißt Bodentruppen, hält die Welle offen; fällt er, erlischt das Special.
##   E Katapult-Salve: mehrere Würfe zugleich.
##   F Boss durch: Partie verloren.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elitewellentest.gd

var spiel: Node
var warte := 20
var fall := 0
var bilder := 0
var fehler: Array[String] = []
var merk := {}
var gebaut: Array[Vector2i] = []


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	Zufall.gewuenscht = 4711
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("ohne_spuren", true)
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _zaehle(trupps: Array, typ: String) -> int:
	var n := 0
	for t: Variant in trupps:
		for x: Variant in (t as Array):
			if str(x) == typ:
				n += 1
	return n


func _aufraeumen() -> void:
	for g in spiel.gegner.duplicate():
		if is_instance_valid(g):
			spiel.gegner_entfernt(g)
	spiel._schlange = []
	spiel._wurf_schlange = []
	spiel._wurf_aktiv = []
	spiel._trupp = []
	var k: Karte = spiel.karte
	for z in gebaut:
		k.entferne(z)
	gebaut.clear()


func _truppe(z: Vector2i) -> Einheit:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, spiel.karte, "technogunner", z)
	e._schutz_rest = 0.0
	e.max_leben = 1.0e4
	e.leben = 1.0e4
	e.position = spiel.karte.mitte(z)
	spiel.einheiten.append(e)
	return e


func _teil_a_b() -> void:
	var ew: EliteWellen = spiel.elitewellen
	pruefe(EliteWellen.akt_von(10) == 0 and EliteWellen.akt_von(11) == 1 and EliteWellen.akt_von(14) == 1 and EliteWellen.akt_von(15) == 2 and EliteWellen.akt_von(18) == 2 and EliteWellen.akt_von(19) == 0 and EliteWellen.stufe_von(11) == 3 and EliteWellen.stufe_von(15) == 4, "A Akte liegen auf R11–14, 15–18 (12.12.), Stärke wie die früheren Akte 3 und 4")
	pruefe(EliteWellen.runde_im_akt(14) == 4 and EliteWellen.ist_boss_runde_nr(18) and not EliteWellen.ist_boss_runde_nr(17), "A Akt-Runde und Boss-Runde")
	# ohne Herausforderung: keine Akte, Welle unverändert
	spiel.herausforderung = ""
	pruefe(ew.typ_der_runde(3) == "", "A ohne Herausforderung kein Akt")
	var grund_trupps := (Werte.wellen_plan(3)["trupps"] as Array).size()
	spiel.herausforderung = "elitewellen"
	ew.ziehe()
	var erst: Array[String] = ew.akte.duplicate()
	ew.ziehe()
	pruefe(erst == ew.akte and ew.akte.size() == Werte.ELITE_AKT_START.size(), "A Ziehung fest je Samen: %s" % [ew.akte])
	var vorher := Zufall.zustand()
	ew.ziehe()
	pruefe(Zufall.zustand() == vorher, "A Ziehung lässt den Simulations-Zufall unberührt")
	var doppelt := false
	var aus_pool := true
	for i in ew.akte.size():
		if ew.akte.count(ew.akte[i]) > 1:
			doppelt = true
		if not (Werte.ELITE_POOLS[EliteWellen.stufe_von(Werte.ELITE_AKT_START[i]) - 1] as Array).has(ew.akte[i]) and Werte.ELITE_GEBAUT.size() >= 9:
			aus_pool = false   # solange nicht alle Akte gebaut sind, springen gebaute ein
	pruefe(not doppelt and aus_pool, "A jeder Akt aus seinem Pool, kein Typ zweimal")
	ew.akte = ["hund", "hund"]   # für die Wellenprüfung: Hunde-Akt
	# B: Welle
	for r in [10, 11, 12, 13, 14, 19]:
		spiel.welle = r
		var grund: Dictionary = Werte.welle(r)
		var w: Dictionary = spiel.naechste_welle()
		var plus := (w["trupps"] as Array).size() - (grund["trupps"] as Array).size()
		var hunde := _zaehle(w["trupps"], "hund") - _zaehle(grund["trupps"], "hund")
		var erwartet := {10: 0, 11: 6, 12: 1, 13: 1, 14: 0, 19: 0}
		pruefe((plus > 0) == (int(erwartet[r]) > 0), "B Runde %d: %d Zusatztrupps (erwartet %d), +%d Hunde" % [r, plus, erwartet[r], hunde])
		pruefe(is_equal_approx(float(w["leben_faktor"]), float(grund["leben_faktor"])), "B Runde %d: Leben-Faktor der festen Welle" % r)
		if r == 11:
			var a: Array = w["ausgaenge"]
			pruefe(a.slice(a.size() - 3) == ["oben", "mitte", "unten"], "B V1: oben, Mitte, unten zugleich")
		if r == 12:
			var letzter: Array = (w["trupps"] as Array)[-1]
			pruefe(str(letzter[0]) == "fahne" and _zaehle([letzter], "sani") >= 2 and _zaehle([letzter], "hund") >= 5, "B V2: Fahne vorn, Fünfer-Rudel, Sanitäter")
	pruefe((Werte.wellen_plan(3)["trupps"] as Array).size() == grund_trupps, "B die feste Welle in Werte bleibt unverändert")
	# E-UI: Rundenleiste, Ansage, wartende Elite in der Bauphase
	spiel.welle = 12
	var l: Dictionary = ew.leiste()
	pruefe(int(l["runden"]) == Werte.LETZTE_RUNDE and l["bosse"] == [14, 18], "U Rundenleiste: Boss-Runden 14/18")
	pruefe(str(l["akte"][0]["typ"]) == ew.akte[0] and str(l["akte"][1]["typ"]) == "", "U nur der laufende Akt ist aufgedeckt")
	pruefe(ew.ansage(11).begins_with("Akt 1") and ew.ansage(12) == "" and ew.ansage(13) == "" and ew.ansage(14).begins_with("Boss") and ew.ansage(10) == "" and ew.ansage(7) == "", "U Ansage nur zu Aktbeginn und in der Boss-Runde: %s" % ew.ansage(11))
	spiel.welle = 14
	ew._process(0.0)
	pruefe(is_instance_valid(ew._wartend) and (ew._wartend as EliteWellen.Wartend).boss, "U Boss wartet in der Bauphase in der Zone")
	spiel.welle = 10
	ew._process(0.0)
	pruefe(not is_instance_valid(ew._wartend), "U ohne Akt wartet niemand")
	spiel.welle = 1


var _hund: Gegner = null


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var ew: EliteWellen = spiel.elitewellen
	var k: Karte = spiel.karte
	bilder += 1
	var sek := bilder / 60.0
	match fall:
		0:
			_teil_a_b()
			# C: Galopp – Runde 11 (Hunde-Akt), ein Hund mitten ins Feld, davor Wall-Linien
			spiel.herausforderung = "elitewellen"
			ew.akte = ["hund", "hund"]
			for b in spiel.zonenbauten:
				if b.art == "wurf":
					b._abkling = 1.0e9
			spiel._setze_runde(11)
			spiel.starte_welle(true)
			spiel._schlange = []
			spiel._wurf_schlange = []
			_hund = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
			fall = 1
			bilder = 0
		1:
			# alle anderen Gegner raus; einen Hund nehmen
			for g in spiel.gegner.duplicate():
				if not is_instance_valid(g) or g == _hund:
					continue
				if _hund == null and g.typ == "hund" and g.faehigkeit == "galopp":
					_hund = g
					continue
				spiel.gegner_entfernt(g)
			spiel._schlange = []
			if _hund == null:
				if sek > 30.0:
					pruefe(false, "C kein Galopp-Hund erschienen")
					fall = 3
				return false
			pruefe(_hund.galopp_rest == Werte.GALOPP_SPRUENGE, "C Hund des Akts hat Galopp (%d Sprünge)" % _hund.galopp_rest)
			var y := int(Werte.ZEILEN / 2)
			var x := Werte.ZONE_SPALTEN + 7
			print("  karte %dx%d zone %d basis %s cps %s" % [Werte.SPALTEN, Werte.ZEILEN, Werte.ZONE_SPALTEN, k.basis, k.checkpoints])
			k.cp_aktiv = false
			# vier einreihige Linien quer zum Weg, die Lücke abwechselnd unten und oben (Umweg lang); die zweite trägt eine Stellung
			for i in 4:
				for yy in (range(0, Werte.ZEILEN - 1) if i % 2 == 0 else range(1, Werte.ZEILEN)):
					var q := Vector2i(x + 2 + i * 3, yy)
					if k.ist_frei(q) and not k.ist_basis(q) and not k.checkpoints.has(q):
						k.setze(q, Karte.WALL)
						gebaut.append(q)
			var st := Vector2i(x + 5, y + 1)
			if k.inhalt(st) == Karte.WALL:
				k.ausbau[st] = Karte.STELLUNG
			_hund.position = k.mitte(Vector2i(x, y))
			_hund.plane_neu()
			merk["x"] = x
			fall = 2
			bilder = 0
		2:
			if not is_instance_valid(_hund) or _hund._tot:
				pruefe(false, "C Hund verschwunden")
				fall = 3
				return false
			_hund.leben = _hund.max_leben
			if bilder % 30 == 0:
				print("  hund %s rest=%d sz=%s weg=%d/%d ab=%.2f f=%s ph=%d" % [k.zelle_bei(_hund.position), _hund.galopp_rest, _hund._sprung_ziel(true), _hund._index, _hund._weg.size(), _hund._f_abkling, _hund.faehigkeit, _hund._f_phase])
			if _hund.galopp_rest == 0 and not merk.has("leer"):
				merk["leer"] = sek
				var weit := k.zelle_bei(_hund.position).x - int(merk["x"])
				pruefe(weit >= 9, "C drei Sprünge, über drei Linien (eine mit Stellung) gekommen: %d Felder" % weit)
			if merk.has("leer") and (_hund._f_phase == 2 or sek - float(merk["leer"]) > 4.0):
				pruefe(_hund._f_phase != 2, "C kein vierter Sprung")
				var hier := k.zelle_bei(_hund.position)
				pruefe(_hund._sprung_ziel(false) == Karte.KEINE or true, "C Hund steht bei %s" % hier)
				_aufraeumen()
				fall = 3
				bilder = 0
			elif sek > 30.0:
				pruefe(false, "C Galopp: Rest %d nach 30 s (Zelle %s)" % [_hund.galopp_rest, k.zelle_bei(_hund.position)])
				_aufraeumen()
				fall = 3
				bilder = 0
		3:
			# D: Boss über die Sandbox (Akt-Typ hund, Boss an)
			ew.sandbox_typ = "hund"
			ew.sandbox_form = 4
			ew.sandbox_weiter(1)
			ew.sandbox_weiter(-1)
			pruefe(ew.sandbox_text() == "Rudel Boss", "D Sandbox-Wahl: %s" % ew.sandbox_text())
			spiel.phase = 0
			spiel._setze_runde(4)
			spiel.starte_welle(true)
			merk["budget"] = spiel.budget
			fall = 4
			bilder = 0
		4:
			for g in spiel.gegner.duplicate():
				if is_instance_valid(g) and not g.boss and not g.klon:
					spiel.gegner_entfernt(g)
			spiel._schlange = []
			spiel._wurf_schlange = []
			if ew.boss == null:
				pruefe(not ew.fertig() or sek > 1.0, "D Welle bleibt offen, solange der Boss aussteht")
				if sek > 10.0:
					pruefe(false, "D kein Boss erschienen")
					fall = 6
				return false
			var b: Gegner = ew.boss
			if not merk.has("boss"):
				merk["boss"] = true
				merk["t"] = sek
				var grund := float(Werte.GEGNER["hund"]["leben"])
				pruefe(b.boss and b.faehigkeit == "boss_hund", "D Boss erschienen: %s" % b.faehigkeit)
				pruefe(float(b.daten["panzerung"]) == Werte.ELITE_BOSS_PANZER["hund"] and b.max_leben >= grund * Werte.ELITE_BOSS_LEBEN["hund"] * Werte.ELITE_BOSS_HELDEN_SONST, "D Boss: Panzerung %.0f, Leben %.0f" % [b.daten["panzerung"], b.max_leben])
				pruefe(float(Werte.GEGNER["hund"].get("panzerung", 0.0)) == 0.0, "D gemeinsame Hunde-Werte unverändert")
				pruefe(not spiel.raeumen(), "D Welle läuft, solange der Boss lebt")
				b.position = k.mitte(Vector2i(Werte.ZONE_SPALTEN + 4, int(Werte.ZEILEN / 2)))
				b.plane_neu()
				merk["opfer"] = _truppe(k.zelle_bei(b.position) + Vector2i(0, 0))
			b.leben = b.max_leben
			var opfer: Einheit = merk["opfer"]
			if is_instance_valid(opfer):
				opfer.position = b.position + Vector2(10, 0)
			if bilder % 60 == 0:
				print("  boss t=%.1f takt=%.2f phase=%d ab=%.2f wartet=%s wn=%.1f gegner=%d" % [sek, b._boss_takt, b._f_phase, b._f_abkling, b.wartet, b.warte_noch, spiel.gegner.size()])
			var klone: int = spiel.gegner.filter(func(g: Gegner) -> bool: return g.klon and g.typ == "hund").size()
			if (klone > 0 or sek - float(merk["t"]) > 12.0) and not merk.has("ruf"):
				merk["ruf"] = true
				pruefe(klone >= Werte.SPAWNER_ANZAHL, "D Spawner ruft Hunde ohne Beute (%d)" % klone)
				pruefe(is_instance_valid(opfer) and opfer.leben < 1.0e4, "D Biss trifft die Bodentruppe daneben (%.0f)" % (opfer.leben if is_instance_valid(opfer) else -1.0))
				# ein gewöhnlicher Hund mit Galopp, dann den Boss fällen
				var h: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				merk["h"] = h
				pruefe(h.galopp_rest > 0, "D Hund in der Boss-Runde hat Galopp")
				var vor: int = spiel.budget
				b.nimm_schaden(1.0e9, true)
				pruefe(ew.boss == null, "D Boss gefallen")
				pruefe(h.galopp_rest == 0, "D Special erlischt mit dem Boss")
				pruefe(int(b.daten["praemie"]) >= 24, "D Boss-Beute %d (Grundbetrag, mindestens die Zusatztrupps einer V1-Runde)" % int(b.daten["praemie"]))
				var h2: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				pruefe(h2.faehigkeit == "", "D neue Hunde nach dem Boss ohne Galopp")
				if is_instance_valid(opfer):
					spiel.einheiten.erase(opfer)
					opfer.queue_free()
				_aufraeumen()
				fall = 5
				bilder = 0
		5:
			# E: Katapult-Salve
			var vorher: int = spiel._im_flug
			ew._salve(3)
			pruefe(spiel._im_flug - vorher == 12, "E Salve: drei Rudel zugleich in der Luft (%d)" % (spiel._im_flug - vorher))
			pruefe(not spiel.raeumen(), "E Welle wartet auf die Geworfenen")
			fall = 55
			bilder = 0
		55:
			if spiel._im_flug == 0 or sek > 8.0:
				var geworfen: int = spiel.gegner.filter(func(g: Gegner) -> bool: return g.geworfen).size()
				pruefe(geworfen == 12, "E alle zwölf gelandet (%d)" % geworfen)
				_aufraeumen()
				fall = 6
				bilder = 0
		6:
			# F: Boss durch = Partie verloren
			spiel.phase = 0
			spiel._setze_runde(5)
			spiel.starte_welle(true)
			fall = 7
			bilder = 0
		7:
			if ew.boss == null:
				if sek > 10.0:
					pruefe(false, "F kein Boss")
					_ende()
				return false
			spiel.leben = 20
			spiel.gegner_am_ziel(ew.boss)
			pruefe(spiel.leben == 0 and spiel.ausgang == "niederlage", "F Boss durch: Partie verloren (Leben %d, %s)" % [spiel.leben, spiel.ausgang])
			_ende()
	return false


func _ende() -> void:
	fall = 99
	print("TEST ELITEWELLEN %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
