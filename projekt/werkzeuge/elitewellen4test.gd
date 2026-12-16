extends SceneTree
## 9.12. (Normalmodus-Chat, Elitewellen E4): Belagerungs- und Schwarm-Akt.
##   A Zusatztrupps V1–V3.  B Kaperturm: lahmer Turm schießt 8 s auf Truppen, einmal je Runde.
##   C Drohnenwurf: Drohnen landen bis 3 Felder weit (Akt 4: vier), die Welle wartet auf sie.
##   D Festung: dockt an einem Wallstück mit Stellung an (sechs Drohnen), schlägt nahe Truppen.
##   E Schwarmmutter: Puls wirft zwei Drohnen; Tod: sechs Drohnen nach hinten, jede zerfällt in zwei kleine ohne Beute.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elitewellen4test.gd

var spiel: Node
var warte := 20
var fall := ""
var bilder := 0
var fehler: Array[String] = []
var merk := {}
var gebaut: Array[Vector2i] = []
var ablauf: Array[String] = ["A", "B", "C", "D", "E"]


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
	for t: Dictionary in trupps:
		for x: Variant in t["typen"]:
			if str(x) == typ:
				n += 1
	return n


func _leeren() -> void:
	for g in spiel.gegner.duplicate():
		if is_instance_valid(g):
			spiel.gegner_entfernt(g)
	spiel._schlange = []
	spiel._wurf_schlange = []
	spiel._wurf_aktiv = []
	spiel._trupp = []
	spiel._im_flug = 0
	for e in spiel.einheiten.duplicate():
		if is_instance_valid(e) and not (e is Kommandant):
			spiel.einheiten.erase(e)
			e.queue_free()
	var k: Karte = spiel.karte
	for z in gebaut:
		k.entferne(z)
	gebaut.clear()
	k.turm_schaden.clear()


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


func _welle(typ: String, form: int, runde := 8) -> void:
	_leeren()
	var ew: EliteWellen = spiel.elitewellen
	ew.sandbox_typ = typ
	ew.sandbox_form = form
	spiel.phase = 0
	spiel._setze_runde(runde)
	spiel.karte.cp_aktiv = false
	for b in spiel.zonenbauten:
		if b.art == "wurf" or b.art == "schleuder":
			b._abkling = 1.0e9
	spiel.starte_welle(true)
	spiel._schlange = []
	spiel._wurf_schlange = []


func _naechster() -> void:
	_leeren()
	var i := ablauf.find(fall)
	if i + 1 >= ablauf.size():
		_ende()
		return
	fall = ablauf[i + 1]
	bilder = 0
	merk = {}


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if fall == "":
		fall = "A"
		bilder = 0
	bilder += 1
	var sek := bilder / 60.0
	var ew: EliteWellen = spiel.elitewellen
	var k: Karte = spiel.karte
	var my := int(Werte.ZEILEN / 2)
	var x0 := Werte.ZONE_SPALTEN + 7
	match fall:
		"A":
			for typ: String in ["belagerung", "schwarm"]:
				for r in [1, 2, 3]:
					var z: Array = ew.zusatz(typ, r, 3)
					pruefe(_zaehle(z, typ) >= 1, "A %s V%d: %d Trupps, %d × %s" % [typ, r, z.size(), _zaehle(z, typ), typ])
			pruefe(ew.zusatz("belagerung", 1, 3).filter(func(t: Dictionary) -> bool: return str(t.get("wenn", "")) == "dock").size() == 1, "A Belagerung V1: Wurf beim Andocken")
			pruefe(float(ew.zusatz("belagerung", 2, 3)[1]["pause"]) == 8.0, "A Belagerung V2: zweiter Turm 8 s später")
			pruefe(ew.zusatz("schwarm", 3, 3).size() == 4, "A Schwarm V3: Kette aus drei Geistern und ein Zusatztrupp")
			_naechster()
		"B":
			if bilder == 1:
				_welle("belagerung", 1)
				var t := Vector2i(x0 + 2, my)
				k.setze(t, Karte.WALL)
				k.baue_aus(t, Karte.TURM)
				gebaut.append(t)
				merk["t"] = t
				merk["e"] = _truppe(Vector2i(x0 + 2, my + 2))
				var b: Gegner = spiel._neuer_gegner("belagerung", Werte.START_ZELLE, spiel._erstes_ziel)
				b.wartet = true   # ein Belagerungsturm lebt: das Special gilt
				k.schade_turm(t, 1.0e6)
			var t: Vector2i = merk["t"]
			var e: Einheit = merk["e"]
			if not merk.has("kap") and ew.gekapert(t):
				merk["kap"] = sek
				pruefe(true, "B lahmer Turm gekapert")
			if merk.has("kap") and not merk.has("schuss") and e.leben < 1.0e4:
				merk["schuss"] = true
				pruefe(true, "B gekaperter Turm schießt auf Truppen (%.0f)" % e.leben)
			if merk.has("kap") and not ew.gekapert(t) and not merk.has("frei"):
				merk["frei"] = true
				var dauer := sek - float(merk["kap"])
				pruefe(dauer >= Werte.KAPER_SEK * 0.9 / 1.0 and merk.has("schuss"), "B nach %.1f s wieder frei" % dauer)
				k.turm_schaden.erase(t)   # repariert …
				k.schade_turm(t, 1.0e6)   # … und wieder lahm
				merk["t2"] = sek
			if merk.has("frei") and sek - float(merk["t2"]) > 1.0:
				pruefe(not ew.gekapert(t), "B kein zweites Kapern in derselben Runde")
				_naechster()
			elif sek > 25.0:
				pruefe(false, "B Kaperturm: kap=%s schuss=%s" % [merk.has("kap"), merk.has("schuss")])
				_naechster()
		"C":
			if bilder == 1:
				_welle("schwarm", 1)
				var s: Gegner = spiel._neuer_gegner("schwarm", Werte.START_ZELLE, spiel._erstes_ziel)
				s.position = k.mitte(Vector2i(x0, my))
				var vorher: int = spiel._im_flug
				merk["von"] = s.position
				s.nimm_schaden(1.0e9, true)
				pruefe(spiel._im_flug - vorher == Werte.DROHNENWURF_ANZAHL, "C Drohnenwurf: DROHNENWURF_ANZAHL Drohnen in der Luft (%d)" % (spiel._im_flug - vorher))
				pruefe(not spiel.raeumen(), "C die Welle wartet auf sie")
			if spiel._im_flug == 0 and bilder > 2:
				var d: Array = spiel.gegner.filter(func(g: Gegner) -> bool: return g.typ == "enterer")
				var weit := 0.0
				for g: Gegner in d:
					weit = maxf(weit, g.position.distance_to(merk["von"]) / Werte.ZELLE)
				pruefe(d.size() == Werte.DROHNENWURF_ANZAHL and weit <= Werte.DROHNENWURF_WEIT + 0.6 and weit >= 1.0, "C alle gelandet, bis %.1f Felder weit" % weit)
				_naechster()
			elif sek > 6.0:
				pruefe(false, "C Drohnen landen nicht")
				_naechster()
		"D":
			if bilder == 1:
				_welle("belagerung", 4)
			if ew.boss == null:
				if sek > 8.0:
					pruefe(false, "D keine Festung")
					_naechster()
				return false
			var b: Gegner = ew.boss
			b.leben = b.max_leben
			if not merk.has("b"):
				merk["b"] = true
				pruefe(b.rolle == "festung" and float(b.daten["panzerung"]) == 6.0, "D Festung: Panzerung 6")
				var w := Vector2i(x0 + 1, my)
				k.setze(w, Karte.WALL)
				gebaut.append(w)
				var st := Vector2i(x0 + 1, my - 1)
				k.setze(st, Karte.WALL)
				k.baue_aus(st, Karte.STELLUNG)
				gebaut.append(st)
				b.position = k.mitte(Vector2i(x0, my))
				b.plane_neu()
				b.wartet = true
				b._f_abkling = 0.0
				merk["n"] = spiel.gegner.size()
			b.wartet = false
			b.warte_noch = 0.0
			b.position = k.mitte(Vector2i(x0, my))
			var drohnen: int = spiel.gegner.filter(func(g: Gegner) -> bool: return g.typ == "enterer").size()
			if drohnen >= Werte.FESTUNG_DOCK_DROHNEN and not merk.has("dock"):
				merk["dock"] = true
				pruefe(true, "D angedockt: %d Drohnen" % drohnen)
				for g in spiel.gegner.duplicate():
					if g.typ == "enterer":
						spiel.gegner_entfernt(g)
				merk["e"] = _truppe(Vector2i(x0, my + 1))
				merk["t"] = sek
			if merk.has("dock"):
				var e: Einheit = merk["e"]
				if e.leben <= 1.0e4 - Werte.FESTUNG_SCHLAG_SCHADEN * 0.5:
					pruefe(true, "D Schlag trifft die Truppe daneben (%.0f)" % e.leben)
					_naechster()
				elif sek - float(merk["t"]) > 6.0:
					pruefe(false, "D kein Schlag (%.0f)" % e.leben)
					_naechster()
			elif sek > 8.0:
				pruefe(false, "D kein Andocken (%d Drohnen)" % drohnen)
				_naechster()
		"E":
			if bilder == 1:
				_welle("schwarm", 4)
			if ew.boss == null and not merk.has("tot"):
				if sek > 8.0:
					pruefe(false, "E keine Schwarmmutter")
					_naechster()
				return false
			if not merk.has("b"):
				var b: Gegner = ew.boss
				merk["b"] = true
				b.position = k.mitte(Vector2i(x0 + 2, my))
				b.plane_neu()
				b._boss_takt = 0.0
				merk["t"] = sek
				merk["x"] = b.position.x
			if not merk.has("puls") and spiel._im_flug >= Werte.MUTTER_PULS:
				merk["puls"] = true
				pruefe(true, "E Pulsschlag: zwei Drohnen geworfen")
			if merk.has("puls") and not merk.has("tot") and spiel._im_flug == 0:
				for g in spiel.gegner.duplicate():
					if g.typ == "enterer":
						spiel.gegner_entfernt(g)
				merk["tot"] = true
				var b: Gegner = ew.boss
				merk["x"] = b.position.x
				b.nimm_schaden(1.0e9, true)
				pruefe(spiel._im_flug == Werte.MUTTER_TOD, "E Tod: sechs Drohnen fliegen (%d)" % spiel._im_flug)
				merk["t2"] = sek
			if merk.has("tot") and spiel._im_flug == 0 and sek - float(merk["t2"]) > 0.2 and not merk.has("teil"):
				var d: Array = spiel.gegner.filter(func(g: Gegner) -> bool: return g.typ == "enterer")
				var hinten := d.filter(func(g: Gegner) -> bool: return g.position.x <= float(merk["x"]) + 1.0).size()
				pruefe(d.size() == Werte.MUTTER_TOD and hinten == d.size(), "E alle sechs nach hinten (%d von %d)" % [hinten, d.size()])
				var g0: Gegner = d[0]
				pruefe(g0.teilt == Werte.MUTTER_TEILT, "E jede zerfällt noch einmal")
				g0.nimm_schaden(1.0e9, true)
				var klein: Array = spiel.gegner.filter(func(g: Gegner) -> bool: return g.typ == "enterer" and g.klon)
				pruefe(klein.size() == Werte.MUTTER_TEILT and (klein[0] as Gegner).max_leben < g0.max_leben, "E zwei kleine ohne Beute")
				merk["teil"] = true
				_naechster()
			elif sek > 30.0:
				pruefe(false, "E Schwarmmutter: puls=%s tot=%s flug=%d" % [merk.has("puls"), merk.has("tot"), spiel._im_flug])
				_naechster()
	return false


func _ende() -> void:
	fall = "ENDE"
	print("TEST ELITEWELLEN E4 %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
