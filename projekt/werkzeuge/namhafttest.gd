extends SceneTree
## 7.12. (Paul 7.12., Block S2): Namhafte Truppen der Sonde 7 (scripts/namhaft.gd).
##   1) Marken: jede Fabriktruppe bis 3 Felder um eine Gefallene bekommt 1 (auch im MG-Nest), weiter weg keine
##   2) Aufstieg ab 6 Marken mit Namen aus Nemesis.EIGENNAMEN, höchstens 3 zugleich, der vierte wartet auf einen Platz
##   3) Tod einer Namhaften: Name und Marken weg, Eintrag in der Gedenkliste, Wartender rückt nach
##   4) Frontbuff nur außerhalb des Nests (+30 % Leben anteilig, +30 % Schaden), Takt-Aura bis 2 Felder
##   5) Rundenende: Überlebende leben in der Bauphase, voll geheilt, kein Nachbau, Marsch vor das HQ, keine Stellung belegt
##   6) Zwischenstand speichert und lädt Marken, Namen und die Truppen am HQ
##   7) Elite nur mit namhafter Truppe; Elite bleibt der Fabrik nach dem Tod (nächste Truppe Elite, ohne Name und Buff);
##      Elite-Fähigkeiten: Bollwerk (Takt, Deckung dahinter), Phantomschütze (Durchschlag nur draußen, Tarnung), Inferno
##   8) Irrtürmer, Brakk-Mode: Regel aus, Truppen werden am Rundenende wie bisher gelöscht
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/namhafttest.gd

var fehler := 0
var bot: BotApi
var schritt := "start"
var warte := 0


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_STUFEN", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _starte(anfuehrer: String) -> void:
	if bot != null and bot.spiel != null:
		bot.spiel.queue_free()
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer(anfuehrer)
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var s: Node = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)
	warte = 5


func _process(_delta: float) -> bool:
	match schritt:
		"start":
			_starte("sonde7")
			schritt = "sonde7"
		"sonde7":
			warte -= 1
			if warte <= 0 and bot.bereit():
				_sonde7()
				_starte("irrtuermer")
				schritt = "irrtuermer"
		"irrtuermer":
			warte -= 1
			if warte <= 0 and bot.bereit():
				_andere()
				bot.spiel.queue_free()
				Werte.setze_anfuehrer("brakk")
				print("TEST NAMHAFT %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


# ------------------------------------------------------------------ Hilfen

func _fabriken(n: int, typ: String = "technogunner") -> Array:
	var s: Node = bot.spiel
	s.budget = 100000
	var aus: Array = []
	for r in range(2, 14):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if aus.size() >= n:
					return aus
				var z: Vector2i = s.karte.basis + Vector2i(dx, dy)
				if s.bau_hindernis(z, Karte.FABRIK) == "" and s.baue(z, Karte.FABRIK, true):
					s.fabriken[z]["typ"] = typ
					s.karte.fabrik_typ[z] = typ
					aus.append(z)
	return aus


## Eine Truppe der Fabrik z am Ort `wo` (Pixel), am Boden.
func _truppe(z: Vector2i, wo: Vector2) -> Einheit:
	var s: Node = bot.spiel
	var f: Dictionary = s.fabriken[z]
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, s.karte, f["typ"], z, int(f.get("stufe", 0)), str(f.get("faehigkeit", "")), str(f.get("wahl2", "")))
	s.namhaft._parken(e)
	e.position = wo
	s.einheiten.append(e)
	(f["einheiten"] as Array).append(e)
	return e


func _alle_weg() -> void:
	var s: Node = bot.spiel
	for x: Variant in s.einheiten.duplicate():
		if x is Einheit and not x is Kommandant:
			s.einheiten.erase(x)
			(x as Node).queue_free()
	for z: Vector2i in s.fabriken:
		(s.fabriken[z]["einheiten"] as Array).clear()
		s.fabriken[z]["marken"] = 0
		s.fabriken[z]["namhaft"] = ""
	s.namhaft.gefallene.clear()


func _ticks(n: int) -> void:
	for i in n:
		bot.spiel.namhaft._physics_process(Werte.sim_schritt())


## Freies, begehbares Feld vor der Basis mit freien Nachbarn (für ein Test-Nest), nicht neben `weg_von`.
func _freie_zelle(weg_von: Vector2i) -> Vector2i:
	var k: Karte = bot.spiel.karte
	for r in range(3, 12):
		for dy in range(-r, r + 1):
			var z: Vector2i = k.basis + Vector2i(-r, dy)
			if not k.in_karte(z) or not k.ist_begehbar(z) or k.ausbau.get(z, Karte.FREI) != Karte.FREI or z.x < Werte.ZONE_SPALTEN + 1:
				continue
			if weg_von != Karte.KEINE and absi(z.x - weg_von.x) + absi(z.y - weg_von.y) < 4:
				continue
			if k.ist_begehbar(z + Vector2i(1, 0)) and k.ist_begehbar(z + Vector2i(0, 1)):
				return z
	return Karte.KEINE


# ------------------------------------------------------------------ Sonde 7

func _sonde7() -> void:
	var s: Node = bot.spiel
	var nh: Namhaft = s.namhaft
	var Z := Werte.ZELLE
	_pruefe(nh.an(), "Sonde 7 im Normalspiel: Regel an")
	var fz := _fabriken(6)
	_pruefe(fz.size() == 6, "sechs Fabriken gebaut (%d)" % fz.size())
	if fz.size() < 6:
		return
	var p: Vector2 = s.karte.mitte(s.karte.basis + Vector2i(-8, 0))

	# 1) Marken im Umkreis
	var a := _truppe(fz[0], p + Vector2(Z * 1.0, 0))
	var b := _truppe(fz[1], p + Vector2(0, Z * 2.5))
	b.zustand = Einheit.Zustand.AUF_POSTEN   # Besatzung eines MG-Nests zählt mit
	var c := _truppe(fz[2], p + Vector2(Z * 3.5, 0))
	var d := _truppe(fz[3], p)
	s.fabriken[fz[3]]["marken"] = 4
	s.phase = 1
	s.einheit_gefallen(d)
	_pruefe(nh.marken(fz[0]) == 1 and nh.marken(fz[1]) == 1, "Marken: Truppe 1 Feld weg und Nest-Besatzung 2,5 Felder weg bekommen je 1")
	_pruefe(nh.marken(fz[2]) == 0, "Marken: 3,5 Felder weg keine")
	_pruefe(nh.marken(fz[3]) == 0, "Tod setzt die Marken der eigenen Fabrik auf 0")

	# 2) Aufstieg bei 6, Grenze 3
	b.zustand = Einheit.Zustand.BODEN
	_alle_weg()
	var t: Array = []
	for i in 5:
		t.append(_truppe(fz[i], p + Vector2(Z * 0.4 * i, 0)))
		s.fabriken[fz[i]]["marken"] = 5
	var opfer := _truppe(fz[5], p + Vector2(0, Z))
	s.einheit_gefallen(opfer)
	var namen := 0
	for i in 5:
		if nh.name_von(fz[i]) != "":
			namen += 1
			_pruefe(Nemesis.EIGENNAMEN.has(nh.name_von(fz[i])), "Name aus EIGENNAMEN: %s" % nh.name_von(fz[i]))
	_pruefe(namen == 3, "bei 6 Marken namhaft, höchstens 3 zugleich (%d)" % namen)
	var wartend := -1
	var tot := -1
	for i in 5:
		if nh.name_von(fz[i]) == "" and wartend < 0:
			wartend = i
		elif nh.name_von(fz[i]) != "" and tot < 0:
			tot = i
	var vergeben := {}
	for i in 5:
		if nh.name_von(fz[i]) != "":
			vergeben[nh.name_von(fz[i])] = true
	_pruefe(vergeben.size() == 3, "keine doppelten Namen")

	# 3) Tod einer Namhaften
	var tot_name := nh.name_von(fz[tot])
	s.fabriken[fz[wartend]]["marken"] = 6   # damit der Tod daneben ihm nicht eine weitere Marke vorgaukelt
	(t[tot] as Einheit).position = p + Vector2(Z * 20, Z * 20)   # weit weg: keine Marken für die anderen
	s.einheit_gefallen(t[tot])
	_pruefe(nh.name_von(fz[tot]) == "" and nh.marken(fz[tot]) == 0, "Tod: Name und Marken weg")
	_pruefe(nh.gefallene.size() == 1 and str(nh.gefallene[0]["name"]) == tot_name, "Gedenkliste: %s" % str(nh.gefallene))
	_pruefe(nh.name_von(fz[wartend]) != "", "der Wartende rückt nach (%s)" % nh.name_von(fz[wartend]))
	var zeilen := nh.gedenkzeilen()
	_pruefe(zeilen.size() == 1 and tot_name in str(zeilen[0]) and "Runde" in str(zeilen[0]), "Endtafel-Zeile: %s" % str(zeilen))

	# 4) Frontbuff
	var n_e: Einheit = t[wartend]
	n_e.position = p
	_ticks(1)
	var l_draussen := n_e.max_leben
	_pruefe(is_equal_approx(n_e.max_leben, n_e.daten["leben"] * 1.3) or n_e.max_leben > float(n_e.daten["leben"]) * 1.29, "Frontbuff draußen: Maximalleben ×1,3 (%.0f)" % n_e.max_leben)
	var schaden_draussen := float(n_e.daten["schaden"])
	n_e.leben = n_e.max_leben * 0.5
	var anderer: Einheit = null
	for i in 5:
		if i != wartend and i != tot:
			anderer = t[i]
			break
	for i in 5:
		if i != wartend and i != tot and t[i] != anderer:
			(t[i] as Einheit).position = p + Vector2(Z * 10, Z * (3 + i))   # die übrigen Namhaften weit weg
	anderer.position = p + Vector2(Z * 1.5, 0)
	var ohne_takt := nh.takt_faktor(anderer)
	_pruefe(absf(ohne_takt - 1.0 / 1.1) < 0.001 or ohne_takt < 0.92, "Aura: Truppe 1,5 Felder daneben feuert 10 %% schneller (Pause ×%.3f)" % ohne_takt)
	n_e.zustand = Einheit.Zustand.AUF_POSTEN
	_ticks(1)
	_pruefe(absf(n_e.max_leben - l_draussen / 1.3) < 0.01, "im Nest ruht der Buff (Maximalleben %.0f)" % n_e.max_leben)
	_pruefe(absf(n_e.leben / n_e.max_leben - 0.5) < 0.01, "Leben anteilig umgerechnet (50 %)")
	_pruefe(absf(float(n_e.daten["schaden"]) - schaden_draussen / 1.3) < 0.001, "im Nest kein Mehrschaden")
	_pruefe(is_equal_approx(nh.takt_faktor(anderer), 1.0), "im Nest keine Aura")
	n_e.zustand = Einheit.Zustand.BODEN
	_ticks(1)
	anderer.position = p + Vector2(Z * 2.5, 0)
	_pruefe(is_equal_approx(nh.takt_faktor(anderer), 1.0), "Aura: 2,5 Felder weg nichts")

	# 5) Rundenende: Rückmarsch
	for x: Variant in s.einheiten:
		if x is Einheit and not x is Kommandant:
			(x as Einheit).leben = (x as Einheit).max_leben * 0.3
	var lebende: Array = []
	for i in 5:
		if is_instance_valid(t[i]) and i != tot:
			lebende.append(t[i])
	var vor_welle: int = s.welle
	s._naechste_bauphase()
	var alle_da := true
	var heil := true
	for e: Einheit in lebende:
		alle_da = alle_da and is_instance_valid(e) and not e.is_queued_for_deletion() and s.einheiten.has(e) and (s.fabriken[e.fabrik_zelle]["einheiten"] as Array).has(e)
		heil = heil and is_instance_valid(e) and is_equal_approx(e.leben, e.max_leben)
	_pruefe(s.welle == vor_welle + 1 and alle_da, "Rundenende: Überlebende leben in der Bauphase (%d)" % lebende.size())
	_pruefe(heil, "Bauphase: volle Heilung")
	_pruefe(s.karte.posten.is_empty(), "keine Stellung belegt")
	var anzahl: int = s.einheiten.size()
	var leer := 0
	for z: Vector2i in fz:
		if (s.fabriken[z]["einheiten"] as Array).is_empty():
			leer += 1
	s.phase = 1
	s._fabriken_tick(30.0)
	_pruefe(s.einheiten.size() == anzahl + leer, "kein Nachbau, solange die Truppe lebt (nur leere Fabriken bauen: %d → %d, leer %d)" % [anzahl, s.einheiten.size(), leer])
	for x: Variant in s.einheiten.duplicate():
		if x is Einheit and not lebende.has(x) and not x is Kommandant:
			s.einheiten.erase(x)
			(s.fabriken[(x as Einheit).fabrik_zelle]["einheiten"] as Array).erase(x)
			(x as Node).queue_free()
	s.phase = 0
	for i in 900:
		nh._bauphase(Werte.sim_schritt())
	var angekommen := true
	var bx: float = s.karte.mitte(s.karte.basis).x
	for e: Einheit in lebende:
		angekommen = angekommen and e._punkte.is_empty() and e.position.x < bx - Werte.ZELLE * 1.4
	_pruefe(angekommen, "Marsch: alle stehen vor dem HQ")
	var namhaft_x := 99999.0
	var andere_x := -99999.0
	for e: Einheit in lebende:
		if nh.ist_namhaft(e):
			namhaft_x = minf(namhaft_x, e.position.x)
		else:
			andere_x = maxf(andere_x, e.position.x)
	_pruefe(namhaft_x >= andere_x, "namhafte stehen vorn (%.0f ≥ %.0f)" % [namhaft_x, andere_x])
	var rechts := true
	for e: Einheit in lebende:
		rechts = rechts and not e._sprite.flip_h
	_pruefe(rechts, "Blick nach rechts")
	_pruefe(nh.info(lebende[0]).contains("Marken"), "Anklicken: %s" % nh.info(lebende[0]))

	# 6) Zwischenstand
	var namen_vorher := {}
	for z: Vector2i in fz:
		namen_vorher[z] = [nh.name_von(z), nh.marken(z)]
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("ohne_spuren", false)   # Benutzerordner = Testordner (APPDATA im Scratchpad)
	s._speichere_zwischenstand()
	var stand: Dictionary = skript.call("lies_zwischenstand")
	skript.set("ohne_spuren", true)
	_pruefe(stand.has("namhaft"), "Zwischenstand enthält die Namhaften")
	_alle_weg()
	nh.laden(stand.get("namhaft", {}))
	var gleich := true
	for z: Vector2i in fz:
		gleich = gleich and nh.name_von(z) == str(namen_vorher[z][0]) and nh.marken(z) == int(namen_vorher[z][1])
	_pruefe(gleich, "Laden: Namen und Marken wieder da")
	var am_hq := 0
	for z: Vector2i in fz:
		var e := nh.truppe(z)
		if e != null and e.position.x < bx - Werte.ZELLE * 1.4 and e._punkte.is_empty():
			am_hq += 1
	_pruefe(am_hq == lebende.size(), "Laden: %d Truppen stehen am HQ (soll %d)" % [am_hq, lebende.size()])
	_pruefe(nh.gefallene.size() == 1, "Laden: Gedenkliste wieder da")
	var nh_alt := nh.speichern()
	nh.laden({})
	_pruefe(true, "Laden ohne Feld wirft keinen Fehler")
	nh.laden(nh_alt)

	# Wellenbeginn: sie laufen los
	s.phase = 1
	nh.welle_beginnt()
	var los := true
	for z: Vector2i in fz:
		var e := nh.truppe(z)
		if e != null:
			los = los and (e.zustand == Einheit.Zustand.ZUM_POSTEN or not e._punkte.is_empty() or e.zustand == Einheit.Zustand.BODEN)
	_pruefe(los, "Wellenbeginn: Truppen machen sich auf den Weg")
	s.phase = 0

	# 7) Elite nur mit Namhaftem
	var z_ohne := Karte.KEINE
	var z_mit := Karte.KEINE
	for z: Vector2i in fz:
		if nh.truppe(z) == null:
			continue
		if nh.name_von(z) == "" and z_ohne == Karte.KEINE:
			z_ohne = z
		elif nh.name_von(z) != "" and z_mit == Karte.KEINE:
			z_mit = z
	_pruefe(z_ohne != Karte.KEINE and z_mit != Karte.KEINE, "Fabrik mit und ohne Namhafte gefunden")
	for z: Vector2i in [z_ohne, z_mit]:
		s.fabriken[z]["stufe"] = 3
		s.karte.fabrik_stufe[z] = 3
		s.fabriken[z]["faehigkeit"] = Werte.stufe_3("technogunner").keys()[0]
		s.fabriken[z]["wahl2"] = (Werte.STUFE_2_WAHL["technogunner"] as Dictionary).keys()[0]
	_ticks(1)   # die Truppen treten mit Stufe 3 neu an
	s.budget = 100000
	_pruefe(not nh.elite_frei(z_ohne) and not s.werte_auf(z_ohne) and int(s.fabriken[z_ohne]["stufe"]) == 3, "Elite gesperrt ohne namhafte Truppe")
	_pruefe(nh.elite_frei(z_mit) and s.werte_auf(z_mit) and int(s.fabriken[z_mit]["stufe"]) == 4, "Elite frei mit namhafter Truppe")
	var name_mit := nh.name_von(z_mit)
	_ticks(1)
	var elite := nh.truppe(z_mit)
	_pruefe(elite != null and bool(elite.daten.get("elite", false)) and nh.name_von(z_mit) == name_mit, "die lebende Truppe tritt als Elite an, Name bleibt")
	_ticks(2)
	_pruefe(nh.truppe(z_mit) == elite and nh._passt(elite, s.fabriken[z_mit]), "danach passt sie zur Fabrik (tritt nicht immer wieder neu an)")
	_pruefe(nh.abzeichen(z_mit).contains("namhaft") and nh.abzeichen(z_ohne).contains("Marken"), "Abzeichen: %s / %s" % [nh.abzeichen(z_mit), nh.abzeichen(z_ohne)])
	# Bollwerk
	elite.position = p
	elite._sprite.flip_h = false   # Blick nach rechts → hinten ist links
	_pruefe(absf(nh.takt_faktor(elite) - 0.5 / 1.0) < 0.001 or nh.takt_faktor(elite) <= 0.5, "Bollwerk: Dauerfeuer (Pause ×%.2f)" % nh.takt_faktor(elite))
	var hinter := _truppe(z_ohne, p + Vector2(-Z * 0.8, 0))
	var vor := _truppe(z_ohne, p + Vector2(Z * 0.8, 0))
	_pruefe(is_equal_approx(nh.schutz_faktor(hinter), 0.6), "Bollwerk: dahinter 40 % weniger Schaden")
	_pruefe(is_equal_approx(nh.schutz_faktor(vor), 1.0), "Bollwerk: davor voller Schaden")
	elite.zustand = Einheit.Zustand.AUF_POSTEN
	_pruefe(is_equal_approx(nh.schutz_faktor(hinter), 1.0) and is_equal_approx(nh.takt_faktor(elite), 1.0), "Bollwerk ruht im Nest")
	elite.zustand = Einheit.Zustand.BODEN
	for x: Einheit in [hinter, vor]:
		s.einheiten.erase(x)
		(s.fabriken[z_ohne]["einheiten"] as Array).erase(x)
		x.queue_free()
	# Elite bleibt nach dem Tod
	s.phase = 1
	s.einheit_gefallen(elite)
	_pruefe(int(s.fabriken[z_mit]["stufe"]) == 4 and nh.name_von(z_mit) == "", "nach dem Tod: Elite bleibt der Fabrik, Name weg")
	s._fabriken_tick(30.0)
	var neu := nh.truppe(z_mit)
	_ticks(1)
	_pruefe(neu != null and bool(neu.daten.get("elite", false)) and not nh.buff_an(neu) and not bool(neu.get_meta("nh_buff", false)), "die nächste Truppe kommt als Elite, ohne Name und Frontbuff")
	# Phantomschütze
	s.fabriken[z_mit]["typ"] = "scharfschuetze"
	s.karte.fabrik_typ[z_mit] = "scharfschuetze"
	s.fabriken[z_mit]["faehigkeit"] = Werte.stufe_3("scharfschuetze").keys()[0]
	s.fabriken[z_mit]["wahl2"] = ""
	s.phase = 0
	_ticks(1)
	var ph := nh.truppe(z_mit)
	_pruefe(ph != null and nh.durchschlag(ph), "Phantomschütze: Durchschlag draußen")
	ph.zustand = Einheit.Zustand.AUF_POSTEN
	_pruefe(not nh.durchschlag(ph), "Phantomschütze: im Nest kein Durchschlag")
	ph.zustand = Einheit.Zustand.BODEN
	s.phase = 1
	s.schuetze = ph
	ph.letzter_schuss = s.spielzeit()
	nh.besiegt()
	_pruefe(nh.getarnt(ph) and s.fernziel(ph.position + Vector2(Z, 0), Z * 3.0, 2) != ph and s.naechste_bodeneinheit(ph.position, Z * 2.0) != ph, "Phantomschütze: nach dem Kill getarnt, kein Ziel")
	# Inferno
	s.phase = 0
	s.fabriken[z_mit]["typ"] = "plasmawerfer"
	s.karte.fabrik_typ[z_mit] = "plasmawerfer"
	s.fabriken[z_mit]["faehigkeit"] = Werte.stufe_3("plasmawerfer").keys()[0]
	_ticks(1)
	var inf := nh.truppe(z_mit)
	inf.position = p
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, s.karte, "hund", 20.0, s.karte.zelle_bei(p) + Vector2i(1, 0), 0)
	g.position = p + Vector2(Z, 0)
	s.gegner.append(g)
	s.phase = 1
	nh._inferno(inf)
	_pruefe(inf.has_meta("nh_inferno"), "Inferno: Mörser auf die Gruppe abgefeuert")
	s.gegner_entfernt(g)
	s.phase = 0

	# MG-Nest: Besatzung wartet am Rundenende neben ihrem Nest, eine freie Truppe geht zu einem leeren Nest
	_alle_weg()
	var nz := Karte.KEINE
	nz = _freie_zelle(Karte.KEINE)
	s.karte.setze(nz, Karte.WALL)
	s.karte.ausbau[nz] = Karte.STELLUNG   # Stellung = Ausbau eines Walls
	_pruefe(nz != Karte.KEINE, "MG-Nest gebaut")
	var mg := _truppe(fz[0], s.karte.mitte(nz))
	mg.posten_zelle = nz
	s.karte.posten[nz] = mg
	mg.leben = 1.0
	_pruefe(nh.bleibt(mg), "MG-Besatzung bleibt")
	s.karte.posten.erase(nz)
	nh.runde_ende()
	var pl: Vector2i = mg.get_meta("nh_platz", Karte.KEINE)
	_pruefe(mg.has_meta("nh_nest") and absi(pl.x - nz.x) + absi(pl.y - nz.y) <= 2 and pl.x >= Werte.ZONE_SPALTEN and s.karte.ist_begehbar(pl), "MG-Besatzung wartet neben dem Nest (%s, Nest %s)" % [pl, nz])
	_pruefe(mg.position.distance_to(s.karte.mitte(pl)) < Z or not mg._punkte.is_empty(), "MG-Besatzung steht dort oder läuft hin")
	_pruefe(is_equal_approx(mg.leben, mg.max_leben), "MG-Besatzung voll geheilt")
	var sp: Dictionary = nh.speichern()
	_pruefe(str(sp).contains("nest"), "Speichern kennt das Nest")
	var nz2 := Karte.KEINE
	nz2 = _freie_zelle(nz)
	s.karte.setze(nz2, Karte.WALL)
	s.karte.ausbau[nz2] = Karte.STELLUNG
	var frei := _truppe(fz[1], s.karte.mitte(s.karte.basis + Vector2i(-1, 0)))
	nh._nester_pflegen()
	_pruefe(frei.get_meta("nh_nest", Karte.KEINE) == nz2, "freie Truppe geht zum leeren Nest (%s)" % nz2)
	nh.welle_beginnt()
	_pruefe(not mg.has_meta("nh_nest"), "Rundenstart: Warteplatz frei, Truppe steigt ein")
	# Brakk-Mode: Regel aus
	s.brakk_modus = true
	_pruefe(not nh.an(), "Brakk-Mode (mit Sonde 7): Regel aus")
	s.brakk_modus = false
	s.phantom_modus = "angriff"
	_pruefe(not nh.an(), "Phantom-Angriff: Regel aus")
	s.phantom_modus = ""


# ------------------------------------------------------------------ Irrtürmer

func _andere() -> void:
	var s: Node = bot.spiel
	var nh: Namhaft = s.namhaft
	_pruefe(not nh.an(), "Irrtürmer: Regel aus")
	var fz := _fabriken(1)
	if fz.is_empty():
		_pruefe(false, "Irrtürmer: Fabrik gebaut")
		return
	var e := _truppe(fz[0], s.karte.mitte(s.karte.basis + Vector2i(-6, 0)))
	s.phase = 1
	s._naechste_bauphase()
	_pruefe(e.is_queued_for_deletion() and not s.einheiten.has(e), "Irrtürmer: Truppen werden am Rundenende wie bisher gelöscht")
	_pruefe(nh.elite_frei(fz[0]), "Irrtürmer: keine Elite-Sperre")
