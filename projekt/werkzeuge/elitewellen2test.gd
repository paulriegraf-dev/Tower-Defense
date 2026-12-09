extends SceneTree
## 9.12. (Normalmodus-Chat, Elitewellen E2): Schild-, Sprenger- und Sani-Akt.
##   A Zusatztrupps V1–V3 der drei Akte; Sprenger-V3 mit Wurf „bei Bresche“.
##   B Rammbock light: stößt zwei Bodentruppen ein Feld zurück, nur einmal.
##   C Pionier: überlebt seine Ladung, weicht zurück; an einer Fabrik legt er sie lahm (nur eine); nach drei Ladungen leer.
##   D Feldarzt: Schild schluckt Treffer und erneuert sich; heilt auf 4 Felder.
##   E Stein-Schleuder im Sprenger-Akt ab V2: Fabriken zuerst, weiter.
##   F Boss Wall: Sturmstoß wirft zurück, Hunde sprinten.  G Bohrmeister: sprengt gepanzerten Wall, Trümmer bremsen Truppen.
##   H Chefarzt: holt Gefallene zurück (ohne Beute, halbes Leben).  I Boss fällt: Specials erlöschen.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elitewellen2test.gd

var spiel: Node
var warte := 20
var fall := ""
var bilder := 0
var fehler: Array[String] = []
var merk := {}
var gebaut: Array[Vector2i] = []
var ablauf: Array[String] = ["A", "B", "C", "C2", "D", "E", "F", "G", "H", "I"]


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
	for e in spiel.einheiten.duplicate():
		if is_instance_valid(e) and not (e is Kommandant):
			spiel.einheiten.erase(e)
			e.queue_free()
	var k: Karte = spiel.karte
	for z in gebaut:
		if spiel.fabriken.has(z):
			spiel.fabriken.erase(z)
		k.entferne(z)
		k.panzer.erase(z)
	gebaut.clear()
	k.truemmer.clear()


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


func _wall(z: Vector2i, panzer := false) -> void:
	var k: Karte = spiel.karte
	if k.ist_frei(z) and not k.ist_basis(z):
		k.setze(z, Karte.WALL)
		gebaut.append(z)
		if panzer:
			k.panzer[z] = true


## Neue Welle mit Akt `typ` in Form `form` (Sandbox), alle Gegner der Welle weg.
func _welle(typ: String, form: int) -> void:
	_leeren()
	var ew: EliteWellen = spiel.elitewellen
	ew.sandbox_typ = typ
	ew.sandbox_form = form
	spiel.phase = 0
	spiel._setze_runde(8)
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
	var mitte_y := int(Werte.ZEILEN / 2)
	var x0 := Werte.ZONE_SPALTEN + 7
	match fall:
		"A":
			for typ: String in ["schild", "sprenger", "sani"]:
				for r in [1, 2, 3]:
					var z: Array = ew.zusatz(typ, r, 2)
					pruefe(_zaehle(z, typ) >= (1 if typ != "sani" else 2), "A %s V%d: %d Trupps, %d × %s" % [typ, r, z.size(), _zaehle(z, typ), typ])
			var schild_v2: Array = ew.zusatz("schild", 2, 1)
			pruefe(schild_v2.size() == 2 and str(schild_v2[0]["ausgang"]) == "oben" and str(schild_v2[1]["ausgang"]) == "unten", "A Zangenschild: zwei Arme oben/unten")
			pruefe(_zaehle(ew.zusatz("schild", 3, 1), "fahne") == 0, "A Phalanx ohne Fahne")
			var spr_v3: Array = ew.zusatz("sprenger", 3, 2)
			var wurf := spr_v3.filter(func(t: Dictionary) -> bool: return str(t["weg"]) == "w")
			pruefe(wurf.size() == 1 and str(wurf[0]["wenn"]) == "bresche", "A Bresche: Wurf-Trupp mit Auslöser „bresche“")
			pruefe(_zaehle(ew.zusatz("sani", 2, 1), "sani") >= 3, "A Verbandsplatz: drei Sanitäter")
			_naechster()
		"B":
			if bilder == 1:
				_welle("schild", 1)
				var s: Gegner = spiel._neuer_gegner("schild", Werte.START_ZELLE, spiel._erstes_ziel)
				merk["s"] = s
				pruefe(s.faehigkeit == "rammbock_l", "B Schildträger des Akts: Rammbock light")
				s.position = k.mitte(Vector2i(x0, mitte_y))
				s.plane_neu()
				s.warte_noch = 0.0
				s.wartet = false
			var s: Gegner = merk["s"]
			if not merk.has("truppen") and bilder > 2 and s._index + 2 < s._weg.size():
				var vor: Vector2i = s._weg[s._index + 1]
				var a := _truppe(vor)
				var b := _truppe(vor)
				b.position += Vector2(6, 0)
				merk["truppen"] = [a, b]
				merk["start"] = [a.position, b.position]
			if merk.has("truppen") and (s._f_genutzt and s._f_phase == 0 or sek > 8.0):
				var a: Einheit = merk["truppen"][0]
				var da: float = a.position.distance_to(merk["start"][0]) / Werte.ZELLE
				pruefe(s._f_genutzt, "B Rammbock light ausgelöst")
				pruefe(da >= 0.6 and da <= 1.3, "B um etwa ein Feld zurückgestoßen (%.2f)" % da)
				_naechster()
		"C":
			# Pionier: eine Wall-Linie quer, er sprengt, lebt weiter und weicht zurück
			if bilder == 1:
				_welle("sprenger", 1)
				for yy in range(0, Werte.ZEILEN - 1):
					_wall(Vector2i(x0 + 3, yy))
				var p: Gegner = spiel._neuer_gegner("sprenger", Werte.START_ZELLE, spiel._erstes_ziel)
				merk["p"] = p
				pruefe(p.faehigkeit == "pionier" and p.pi_ladungen == Werte.PIONIER_LADUNGEN, "C Sprenger des Akts: Pionier mit %d Ladungen" % p.pi_ladungen)
				p.position = k.mitte(Vector2i(x0, mitte_y))
				p.geworfen = true   # kein Mindestanmarsch
				p.plane_neu()
			var p: Gegner = merk["p"]
			p.leben = p.max_leben
			if p.pi_ladungen < Werte.PIONIER_LADUNGEN and not merk.has("eins"):
				merk["eins"] = true
				pruefe(is_instance_valid(p) and not p._tot and spiel.gegner.has(p), "C Pionier lebt nach der Ladung")
				pruefe(p._pi_abkling > 0.0, "C Abklingzeit läuft (%.1f s)" % p._pi_abkling)
				var weg := 0
				for z in gebaut:
					if k.inhalt(z) != Karte.WALL:
						weg += 1
				pruefe(weg >= 1, "C Wall gesprengt (%d)" % weg)
				merk["t"] = sek
				merk["pos"] = p.position
				pruefe(p._pi_zurueck != Vector2.INF, "C weicht zurück (Ziel %.1f Felder entfernt)" % (p._pi_zurueck.distance_to(p.position) / Werte.ZELLE if p._pi_zurueck != Vector2.INF else -1.0))
			if merk.has("eins") and (p._pi_zurueck == Vector2.INF or sek - float(merk["t"]) > 8.0):
				pruefe(p._pi_zurueck == Vector2.INF and p.position.distance_to(merk["pos"]) >= Werte.ZELLE, "C zurückgewichen (%.1f Felder)" % (p.position.distance_to(merk["pos"]) / Werte.ZELLE))
				p.pionier_gezuendet(k.zelle_bei(p.position) + Vector2i(1, 0), false)
				p.pionier_gezuendet(k.zelle_bei(p.position) + Vector2i(1, 0), false)
				pruefe(p.pi_ladungen == 0 and p.faehigkeit == "" and p.rolle == "pionier_leer", "C nach drei Ladungen ein gewöhnlicher Läufer")
				_naechster()
			elif sek > 25.0:
				pruefe(false, "C Pionier hat nicht gesprengt (Ladungen %d, Ziel %s)" % [p.pi_ladungen, p._sonderziel])
				_naechster()
		"C2":
			# Pionier an einer Fabrik: Zündschnur 4 s, Fabrik fällt aus, nur eine je Pionier
			if bilder == 1:
				_welle("sprenger", 1)
				var fz := Vector2i(x0 + 2, mitte_y)
				k.setze(fz, Karte.FABRIK)
				spiel.fabriken[fz] = {"timer": 0.0, "typ": "technogunner", "einheiten": []}
				gebaut.append(fz)
				merk["fz"] = fz
				var p: Gegner = spiel._neuer_gegner("sprenger", Werte.START_ZELLE, spiel._erstes_ziel)
				merk["p"] = p
				p.position = k.mitte(Vector2i(x0, mitte_y))
				p.geworfen = true
				p.plane_neu()
			var p: Gegner = merk["p"]
			p.leben = p.max_leben
			var fz: Vector2i = merk["fz"]
			if p._zuendung >= 0.0 and not merk.has("zuend"):
				merk["zuend"] = true
				pruefe(p._ziel_ist_fabrik and is_equal_approx(p.zuendzeit(), Werte.PIONIER_ZUENDUNG_FABRIK), "C2 Zündschnur an der Fabrik: %.1f s" % p.zuendzeit())
			if p._pi_fabrik:
				pruefe(k.ausgefallen.has(fz), "C2 Fabrik lahmgelegt")
				pruefe(spiel.gegner.has(p), "C2 Pionier lebt")
				pruefe(p._sonderziel == Karte.KEINE, "C2 nach der Fabrik kein Fabrikziel mehr")
				_naechster()
			elif sek > 25.0:
				pruefe(false, "C2 Pionier hat die Fabrik nicht erreicht (Ziel %s, Fabrik? %s)" % [p._sonderziel, p._ziel_ist_fabrik])
				_naechster()
		"D":
			if bilder == 1:
				_welle("sani", 1)
				var s: Gegner = spiel._neuer_gegner("sani", Werte.START_ZELLE, spiel._erstes_ziel)
				merk["s"] = s
				pruefe(s.faehigkeit == "feldarzt" and s.fa_schild == Werte.FELDARZT_SCHILD, "D Sanitäter des Akts: Feldarzt mit Schild %.0f" % s.fa_schild)
				pruefe(is_equal_approx(s.reichweite_px(), Werte.FELDARZT_WEIT * Werte.ZELLE), "D Heilreichweite 4 Felder")
				var l0 := s.leben
				s.nimm_schaden(30.0, true)
				pruefe(is_equal_approx(s.leben, l0) and is_equal_approx(s.fa_schild, Werte.FELDARZT_SCHILD - 30.0), "D Schild schluckt 30 (Rest %.0f)" % s.fa_schild)
				s.nimm_schaden(30.0, true)
				pruefe(s.leben < l0 and s.fa_schild == 0.0, "D Schild leer, der Rest trifft (%.0f / %.0f)" % [s.leben, l0])
				s.position = k.mitte(Vector2i(x0, mitte_y))
				s.wartet = true   # bleibt stehen
				var h: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				h.position = s.position + Vector2(Werte.ZELLE * 3.5, 0)
				h.wartet = true
				h.leben = h.max_leben * 0.3
				merk["h"] = h
				merk["hl"] = h.leben
			var s: Gegner = merk["s"]
			var h: Gegner = merk["h"]
			s.wartet = false
			s.warte_noch = 0.0
			s.position = k.mitte(Vector2i(x0, mitte_y))
			h.position = s.position + Vector2(Werte.ZELLE * 3.5, 0)
			if sek > Werte.FELDARZT_ERNEUERN / Werte.SPIELTEMPO + 1.5:
				pruefe(s.fa_schild == Werte.FELDARZT_SCHILD, "D Schild nach %.0f s ohne Treffer erneuert" % Werte.FELDARZT_ERNEUERN)
				pruefe(h.leben > float(merk["hl"]), "D Hund auf 3,5 Feldern geheilt (%.0f → %.0f)" % [merk["hl"], h.leben])
				_naechster()
		"E":
			ew.sandbox_typ = "sprenger"
			ew.sandbox_form = 1
			pruefe(ew.schleuder_fabrik_plus() == 0.0, "E V1: Stein-Schleuder normal")
			ew.sandbox_form = 2
			pruefe(ew.schleuder_fabrik_plus() == Werte.STEIN_FABRIK_PLUS, "E V2: Stein-Schleuder +%.0f Felder auf Fabriken" % ew.schleuder_fabrik_plus())
			ew.sandbox_form = 4
			pruefe(ew.schleuder_fabrik_plus() > 0.0, "E Boss-Runde: ebenso")
			var von := Vector2(0, k.mitte(Vector2i(0, mitte_y)).y)
			var weite: float = Werte.SCHLEUDER["reichweite"] * Werte.ZELLE
			var fz := k.zelle_bei(von + Vector2(weite + Werte.ZELLE * 2.0, 0))
			if k.ist_frei(fz):
				k.setze(fz, Karte.FABRIK)
				gebaut.append(fz)
				var ziel: Variant = spiel.schleuderziel(von, weite)
				pruefe(ziel is Vector2i and ziel == fz, "E Fabrik zwei Felder hinter der Reichweite wird Ziel (%s)" % [ziel])
				ew.sandbox_typ = ""
				var ziel2: Variant = spiel.schleuderziel(von, weite)
				pruefe(not (ziel2 is Vector2i and ziel2 == fz), "E ohne Akt außer Reichweite")
			else:
				pruefe(false, "E kein freies Feld für die Fabrik %s" % fz)
			ew.sandbox_typ = ""
			_naechster()
		"F":
			if bilder == 1:
				_welle("schild", 4)
			if ew.boss == null:
				if sek > 8.0:
					pruefe(false, "F kein Wall erschienen")
					_naechster()
				return false
			var b: Gegner = ew.boss
			b.leben = b.max_leben
			if not merk.has("b"):
				merk["b"] = true
				pruefe(b.faehigkeit == "boss_schild" and float(b.daten["panzerung"]) == 6.0, "F Wall: Panzerung %.0f" % b.daten["panzerung"])
				b.position = k.mitte(Vector2i(x0, mitte_y))
				b.plane_neu()
				var e := _truppe(Vector2i(x0 + 1, mitte_y))
				merk["e"] = e
				merk["e0"] = e.position
				var h: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				h.position = b.position + Vector2(-Werte.ZELLE, 0)
				h.wartet = true   # bleibt hinter dem Wall stehen
				merk["h"] = h
			var e: Einheit = merk["e"]
			if not merk.has("e1") and e.position.distance_to(merk["e0"]) > Werte.ZELLE * 0.8:
				merk["e1"] = true
				var h: Gegner = merk["h"]
				pruefe(true, "F Sturmstoß wirft zurück (%.1f Felder)" % (e.position.distance_to(merk["e0"]) / Werte.ZELLE))
				pruefe(is_instance_valid(h) and h.rausch > 0.0 and h.rausch_faktor > 1.0, "F Hund dahinter sprintet (×%.1f, %.1f Felder vom Wall)" % [h.rausch_faktor if is_instance_valid(h) else 0.0, h.position.distance_to(b.position) / Werte.ZELLE if is_instance_valid(h) else -1.0])
				_naechster()
			elif sek > 8.0:
				pruefe(false, "F kein Sturmstoß")
				_naechster()
		"G":
			if bilder == 1:
				_welle("sprenger", 4)
				ew._boss_in = 0.0
			if ew.boss == null:
				if sek > 8.0:
					pruefe(false, "G kein Bohrmeister erschienen")
					_naechster()
				return false
			var b: Gegner = ew.boss
			b.leben = b.max_leben
			if not merk.has("b"):
				merk["b"] = true
				pruefe(b.faehigkeit == "boss_sprenger" and b.rolle == "bohrmeister", "G Bohrmeister: läuft wie ein Gegner, sprengt mit seiner Fähigkeit")
				for yy in range(0, Werte.ZEILEN - 1):
					_wall(Vector2i(x0 + 2, yy), true)
				b.position = k.mitte(Vector2i(x0 + 1, mitte_y))
				b.plane_neu()
				b._f_abkling = 0.0
			var weg: Array = gebaut.filter(func(z: Vector2i) -> bool: return k.inhalt(z) != Karte.WALL)
			if not weg.is_empty():
				var z: Vector2i = weg[0]
				pruefe(not k.panzer.has(z), "G gepanzerter Wall gesprengt, Panzer mitgerissen (%s)" % z)
				pruefe(k.truemmer.has(z), "G Trümmer liegen")
				pruefe(k.truppen_tempo(k.mitte(z)) < 0.5, "G Trümmer bremsen Truppen (×%.2f)" % k.truppen_tempo(k.mitte(z)))
				_naechster()
			elif sek > 10.0:
				pruefe(false, "G Bohrmeister sprengt nicht (Ziel %s)" % b._bohr_ziel())
				_naechster()
		"H":
			if bilder == 1:
				_welle("sani", 4)
				ew._boss_in = 0.0
			if ew.boss == null:
				if sek > 8.0:
					pruefe(false, "H kein Chefarzt erschienen")
					_naechster()
				return false
			var b: Gegner = ew.boss
			b.leben = b.max_leben
			if not merk.has("b"):
				merk["b"] = true
				b.position = k.mitte(Vector2i(x0, mitte_y))
				b.plane_neu()
				b.wartet = true
				for i in 4:
					var g: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
					g.position = b.position + Vector2(Werte.ZELLE * (1.0 + i * 0.5), 0)
					g.nimm_schaden(1.0e9, true)
				b._boss_takt = 0.0
				b._f_abkling = 0.0
				merk["n"] = spiel.gegner.size()
			b.wartet = false
			b.warte_noch = 0.0
			var zurueck: Array = spiel.gegner.filter(func(g: Gegner) -> bool: return g.klon and g.typ == "hund")
			if zurueck.size() >= 3:
				var g: Gegner = zurueck[0]
				pruefe(zurueck.size() == Werte.CHEFARZT_BELEBEN_ANZAHL, "H drei Gefallene zurückgeholt")
				pruefe(g.klon and g.leben < g.max_leben, "H angeschlagen zurück (%.0f / %.0f), ohne Beute" % [g.leben, g.max_leben])
				_naechster()
			elif sek > 8.0:
				pruefe(false, "H niemand zurückgeholt (%d)" % zurueck.size())
				_naechster()
		"I":
			if bilder == 1:
				_welle("sani", 4)
				ew._boss_in = 0.0
			if ew.boss == null:
				if sek > 8.0:
					pruefe(false, "I kein Boss")
					_naechster()
				return false
			var b: Gegner = ew.boss
			var s: Gegner = spiel._neuer_gegner("sani", Werte.START_ZELLE, spiel._erstes_ziel)
			pruefe(s.faehigkeit == "feldarzt", "I Feldarzt, solange der Boss lebt")
			b.nimm_schaden(1.0e9, true)
			pruefe(s.faehigkeit == "" and s.fa_schild == 0.0, "I Boss gefallen: Feldarzt erloschen")
			_naechster()
	return false


func _ende() -> void:
	fall = "ENDE"
	print("TEST ELITEWELLEN E2 %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
