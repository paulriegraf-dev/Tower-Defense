extends SceneTree
## 9.12. (Normalmodus-Chat, Elitewellen E3): Sphären-, Fahnen- und Rauchwerfer-Akt.
##   A Zusatztrupps V1–V3 (Fahne-V3 mit Wurf „fahne_cp“, Sphäre-V3 zweite Gruppe 10 s später).
##   B Splitterschuss streift Bodentruppen.  C Kriegsbanner: einmal, Rausch im Umkreis, Tempo-Deckel.
##   D Granaten: Sorten je Variante; Kleber hält Truppen und Fabrik, Gas schadet, Schall bremst Türme, Aufputsch treibt an.
##   E Belagerer: zwei Schildträger, nur Gebäude, Marke legt einen Turm lahm.  F Bannerträger: Aura, Checkpoint fällt sofort.
##   G Grenadier: EMP lässt Türme schweigen und Fabriken stehen.  H Boss fällt: Specials erlöschen.
##   I Bannerträger: weder seine Aura noch sein Schlachtruf treiben ihn selbst an (Grundtempo), ein Hund daneben ist schneller.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elitewellen3test.gd

var spiel: Node
var warte := 20
var fall := ""
var bilder := 0
var fehler: Array[String] = []
var merk := {}
var gebaut: Array[Vector2i] = []
var ablauf: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "H", "I"]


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


func _turm(z: Vector2i) -> void:
	var k: Karte = spiel.karte
	k.setze(z, Karte.WALL)
	k.baue_aus(z, Karte.TURM)
	gebaut.append(z)


func _fabrik(z: Vector2i) -> void:
	var k: Karte = spiel.karte
	k.setze(z, Karte.FABRIK)
	if not spiel.fabriken.has(z):
		spiel.fabriken[z] = {"timer": 0.0, "typ": "technogunner", "einheiten": []}
	gebaut.append(z)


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


func _boss_da(sek: float) -> Gegner:
	var ew: EliteWellen = spiel.elitewellen
	if ew.boss == null and sek > 8.0:
		pruefe(false, "%s kein Boss erschienen" % fall)
		_naechster()
	return ew.boss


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
			for typ: String in ["sphaere", "fahne", "rauch"]:
				for r in [1, 2, 3]:
					var z: Array = ew.zusatz(typ, r, 2)
					pruefe(_zaehle(z, typ) >= 1, "A %s V%d: %d Trupps, %d × %s" % [typ, r, z.size(), _zaehle(z, typ), typ])
			var f3: Array = ew.zusatz("fahne", 3, 1)
			pruefe(f3.filter(func(t: Dictionary) -> bool: return str(t.get("wenn", "")) == "fahne_cp").size() == 1, "A Fahne V3: Wurf „fahne_cp“")
			var s3: Array = ew.zusatz("sphaere", 3, 1)
			pruefe(s3.size() == 2 and float(s3[1]["pause"]) == 10.0, "A Sphäre V3: zweite Gruppe 10 s später")
			pruefe(_zaehle(ew.zusatz("rauch", 3, 1), "rauch") == 3, "A Rauch V3: drei Werfer")
			_naechster()
		"B":
			if bilder == 1:
				_welle("sphaere", 1)
				var s: Gegner = spiel._neuer_gegner("sphaere", Werte.START_ZELLE, spiel._erstes_ziel)
				merk["s"] = s
				pruefe(s.faehigkeit == "splitter", "B Sphäre des Akts: Splitterschuss")
				s.position = k.mitte(Vector2i(x0, my))
				s.wartet = true
				var a := _truppe(Vector2i(x0 + 2, my))
				var b := _truppe(Vector2i(x0 + 2, my))
				b.position += Vector2(Werte.ZELLE * 0.5, 0)
				merk["a"] = a
				merk["b"] = b
			var s: Gegner = merk["s"]
			s.position = k.mitte(Vector2i(x0, my))
			s.wartet = false
			s.warte_noch = 0.0
			var a: Einheit = merk["a"]
			var b: Einheit = merk["b"]
			if a.leben < 1.0e4 and b.leben < 1.0e4:
				pruefe(true, "B Splitter: beide Bodentruppen getroffen (%.0f / %.0f)" % [a.leben, b.leben])
				_naechster()
			elif sek > 6.0:
				pruefe(false, "B kein Splitter (%.0f / %.0f)" % [a.leben, b.leben])
				_naechster()
		"C":
			if bilder == 1:
				_welle("fahne", 1)
				var f: Gegner = spiel._neuer_gegner("fahne", Werte.START_ZELLE, spiel._erstes_ziel)
				merk["f"] = f
				pruefe(f.faehigkeit == "banner", "C Fahne des Akts: Kriegsbanner")
				f.position = k.mitte(Vector2i(x0, my))
				f.plane_neu()
				var h: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				h.position = f.position + Vector2(Werte.ZELLE, 0)
				h.wartet = true
				merk["h"] = h
				_truppe(Vector2i(x0 + 2, my))
			var h: Gegner = merk["h"]
			if not ew.banner.is_empty() and not merk.has("b"):
				merk["b"] = true
				var f: Gegner = merk["f"]
				pruefe(f._f_genutzt, "C Banner gepflanzt")
				merk["t"] = sek
			if merk.has("b") and sek - float(merk["t"]) > 0.2:
				pruefe(h.rausch > 0.0 and h.rausch_faktor >= 1.0 + Werte.BANNER_PLUS - 0.01, "C Hund im Umkreis im Rausch (×%.2f)" % h.rausch_faktor)
				h.rausch_faktor = 5.0
				h.wartet = false
				pruefe(h.tempo() <= float(h.daten["tempo"]) * Werte.TEMPO_DECKEL + 0.01, "C Tempo-Deckel ×2 (%.2f)" % h.tempo())
				_naechster()
			elif sek > 8.0:
				pruefe(false, "C kein Banner")
				_naechster()
		"D":
			if bilder == 1:
				_welle("rauch", 1)
				var r1: Gegner = spiel._neuer_gegner("rauch", Werte.START_ZELLE, spiel._erstes_ziel)
				var r2: Gegner = spiel._neuer_gegner("rauch", Werte.START_ZELLE, spiel._erstes_ziel)
				pruefe(r1.granate == "gas" and r2.granate == "kleber", "D V1: Gas und Kleber (%s, %s)" % [r1.granate, r2.granate])
				var p := k.mitte(Vector2i(x0 + 2, my))
				_fabrik(Vector2i(x0 + 3, my))
				_turm(Vector2i(x0 + 2, my + 3))
				merk["e"] = _truppe(Vector2i(x0 + 2, my))
				merk["g"] = _truppe(Vector2i(x0 + 2, my - 3))
				ew.wirf_granate(p + Vector2(-200, 0), p, "kleber", Werte.GRANATE_RADIUS)
				ew.wirf_granate(p + Vector2(-200, 0), k.mitte(Vector2i(x0 + 2, my - 3)), "gas", Werte.GRANATE_RADIUS)
				ew.wirf_granate(p + Vector2(-200, 0), k.mitte(Vector2i(x0 + 2, my + 3)), "schall", Werte.GRANATE_RADIUS)
				var hz := Vector2i(x0 + 5, my)
				ew.wirf_granate(p + Vector2(-200, 0), k.mitte(hz), "aufputsch", Werte.GRANATE_RADIUS)
				var h: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				h.position = k.mitte(hz)
				h.wartet = true
				merk["h"] = h
			if sek > Werte.GRANATE_ANSAGE / Werte.SPIELTEMPO + 1.0:
				var e: Einheit = merk["e"]
				var g: Einheit = merk["g"]
				var h: Gegner = merk["h"]
				h.position = k.mitte(Vector2i(x0 + 5, my))
				pruefe(k.truppen_tempo(e.position) == 0.0, "D Kleber: Bodentruppe steckt fest")
				pruefe(ew.fabrik_gestoppt(Vector2i(x0 + 3, my)), "D Kleber vor der Fabrik: Nachschub steht")
				pruefe(g.leben < 1.0e4, "D Gas schadet (%.1f)" % g.leben)
				pruefe(is_equal_approx(spiel.turm_takt(Vector2i(x0 + 2, my + 3)), Werte.SCHALL_TAKT), "D Schall: Turm feuert langsamer (×%.2f)" % spiel.turm_takt(Vector2i(x0 + 2, my + 3)))
				pruefe(h.rausch > 0.0 and h.rausch_faktor >= Werte.AUFPUTSCH_TEMPO - 0.01, "D Aufputsch: Hund schneller (×%.2f)" % h.rausch_faktor)
				pruefe(is_equal_approx(h.schaden_gegen(e, 10.0), 10.0 * Werte.AUFPUTSCH_SCHADEN), "D Aufputsch: mehr Schaden (%.1f)" % h.schaden_gegen(e, 10.0))
				_naechster()
		"E":
			if bilder == 1:
				_welle("sphaere", 4)
			var b := _boss_da(sek)
			if b == null:
				return false
			b.leben = b.max_leben
			if not merk.has("b"):
				merk["b"] = true
				var schilde: int = b.trupp.filter(func(x: Gegner) -> bool: return is_instance_valid(x) and x.typ == "schild").size()
				pruefe(schilde == 2, "E Belagerer kommt hinter zwei Schildträgern (%d)" % schilde)
				for x in b.trupp.duplicate():
					if x != b:
						spiel.gegner_entfernt(x)
				b.trupp = [b]
				b.position = k.mitte(Vector2i(x0, my))
				b.wartet = true
				merk["e"] = _truppe(Vector2i(x0 + 1, my))
				_fabrik(Vector2i(x0 + 3, my + 1))
				_turm(Vector2i(x0 + 3, my - 2))
				merk["fl"] = float(k.leben.get(Vector2i(x0 + 3, my + 1), 0.0))
				b._f_abkling = 0.0
			b.wartet = false
			b.warte_noch = 0.0
			b.position = k.mitte(Vector2i(x0, my))
			var e: Einheit = merk["e"]
			if sek > 6.0:
				pruefe(e.leben >= 1.0e4, "E Belagerer schießt nicht auf Truppen")
				var fz := Vector2i(x0 + 3, my + 1)
				pruefe(float(k.leben.get(fz, 0.0)) < float(merk["fl"]) or k.ausgefallen.has(fz), "E Belagerer beschießt die Fabrik")
				pruefe(float(k.turm_schaden.get(Vector2i(x0 + 3, my - 2), 0.0)) > 0.0, "E Marke: Einschlag auf dem Turm (%.0f)" % float(k.turm_schaden.get(Vector2i(x0 + 3, my - 2), 0.0)))
				_naechster()
		"F":
			if bilder == 1:
				_welle("fahne", 4)
				ew._boss_in = 0.0
			var b := _boss_da(sek)
			if b == null:
				return false
			b.leben = b.max_leben
			if not merk.has("b"):
				merk["b"] = true
				var h: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				h.position = b.position + Vector2(Werte.ZELLE, 0)
				h.wartet = true
				merk["h"] = h
				merk["t"] = sek
			var h: Gegner = merk["h"]
			if is_instance_valid(h):
				h.position = b.position + Vector2(Werte.ZELLE, 0)
			if sek - float(merk["t"]) > 0.5 and not merk.has("aura"):
				merk["aura"] = true
				pruefe(is_instance_valid(h) and h.rausch > 0.0 and h.rausch_faktor >= 1.0 + Werte.AURA_PLUS - 0.01, "F Großbanner-Aura (×%.2f)" % (h.rausch_faktor if is_instance_valid(h) else 0.0))
				k.cp_aktiv = true
				var cp: Vector2i = k.checkpoints[0]
				k.cp_feind[0] = false
				b.position = k.mitte(cp)
			if merk.has("aura"):
				if k.cp_feind[0]:
					pruefe(true, "F Bannerträger auf dem Checkpoint: er fällt sofort")
					k.cp_aktiv = false
					_naechster()
				elif sek - float(merk["t"]) > 3.0:
					pruefe(false, "F Checkpoint fällt nicht")
					k.cp_aktiv = false
					_naechster()
		"G":
			if bilder == 1:
				_welle("rauch", 4)
			var b := _boss_da(sek)
			if b == null:
				return false
			b.leben = b.max_leben
			if not merk.has("b"):
				merk["b"] = true
				b.position = k.mitte(Vector2i(x0, my))
				b.wartet = true
				_turm(Vector2i(x0 + 4, my))
				_fabrik(Vector2i(x0 + 4, my + 1))
				b._f_abkling = 0.0
			b.wartet = false
			b.warte_noch = 0.0
			b.position = k.mitte(Vector2i(x0, my))
			if ew.turm_still(Vector2i(x0 + 4, my)):
				pruefe(true, "G EMP: Turm schweigt")
				pruefe(ew.fabrik_gestoppt(Vector2i(x0 + 4, my + 1)), "G EMP: Fabrik steht")
				pruefe(spiel.turm_takt(Vector2i(x0 + 4, my)) == 0.0, "G Turmtakt 0")
				_naechster()
			elif sek > 8.0:
				pruefe(false, "G kein EMP")
				_naechster()
		"H":
			if bilder == 1:
				_welle("sphaere", 4)
			var b := _boss_da(sek)
			if b == null:
				return false
			var s: Gegner = spiel._neuer_gegner("sphaere", Werte.START_ZELLE, spiel._erstes_ziel)
			pruefe(s.faehigkeit == "splitter", "H Splitter, solange der Boss lebt")
			b.nimm_schaden(1.0e9, true)
			pruefe(s.faehigkeit == "", "H Boss gefallen: Splitter erloschen")
			_naechster()
		"I":
			if bilder == 1:
				_welle("fahne", 4)
				ew._boss_in = 0.0
			var b := _boss_da(sek)
			if b == null:
				return false
			b.leben = b.max_leben
			var grund := float(b.daten["tempo"])
			if not merk.has("b"):
				merk["b"] = true
				pruefe(is_equal_approx(grund, float(Werte.GEGNER["fahne"]["tempo"]) * float(Werte.ELITE_BOSS_TEMPO["fahne"])), "I Grundtempo %.2f Felder/s" % grund)
				b.position = k.mitte(Vector2i(x0, my))
				b.plane_neu()
				var h: Gegner = spiel._neuer_gegner("hund", Werte.START_ZELLE, spiel._erstes_ziel)
				h.wartet = true
				merk["h"] = h
				merk["t"] = sek
				b._f_abkling = 1.0e9   # erst nur die Aura
			var h: Gegner = merk["h"]
			if is_instance_valid(h):
				h.position = b.position + Vector2(Werte.ZELLE, 0)
			if sek - float(merk["t"]) > 0.5 and not merk.has("aura"):
				merk["aura"] = true
				pruefe(is_equal_approx(b.tempo(), grund), "I Aura läuft: Bannerträger im Grundtempo (%.2f / %.2f)" % [b.tempo(), grund])
				pruefe(is_instance_valid(h) and h.rausch > 0.0 and h.rausch_faktor >= 1.0 + Werte.AURA_PLUS - 0.01, "I Hund daneben in der Aura (×%.2f)" % (h.rausch_faktor if is_instance_valid(h) else 0.0))
				b._f_abkling = 0.0   # jetzt der Schlachtruf
				merk["p0"] = b.position
				merk["k0"] = float(spiel._kampf_sek)
			if merk.has("aura") and not merk.has("ruf"):
				var ruf := ew.banner.filter(func(x: Dictionary) -> bool: return x["traeger"] == b)
				if not ruf.is_empty() and b._f_phase == 0:
					merk["ruf"] = true
					merk["p1"] = b.position
					merk["k1"] = float(spiel._kampf_sek)
				elif sek - float(merk["t"]) > 6.0:
					pruefe(false, "I kein Schlachtruf")
					_naechster()
			if merk.has("ruf") and float(spiel._kampf_sek) - float(merk["k1"]) > 2.0:
				var weg := b.position.distance_to(merk["p1"]) / float(Werte.ZELLE)
				var tempo := weg / (float(spiel._kampf_sek) - float(merk["k1"]))
				pruefe(is_equal_approx(b.tempo(), grund) and tempo <= grund * 1.05, "I Schlachtruf: Bannerträger im Grundtempo (tempo() %.2f, gemessen %.2f Felder/s, Grund %.2f)" % [b.tempo(), tempo, grund])
				pruefe(is_instance_valid(h) and h.rausch_faktor >= Werte.SCHLACHTRUF_MAL - 0.01 and h.tempo() > b.tempo(), "I Hund im Schlachtruf schneller (×%.2f, %.2f gegen %.2f)" % [h.rausch_faktor if is_instance_valid(h) else 0.0, h.tempo() if is_instance_valid(h) else 0.0, b.tempo()])
				_naechster()
	return false


func _ende() -> void:
	fall = "ENDE"
	print("TEST ELITEWELLEN E3 %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
