extends SceneTree
## 9.12. (Paul: Ringvorschlag freigegeben, auch für Brakk): Ringsynergien headless prüfen – Familienbonus, Paare,
## Signaturen, Grundangriff je Ring, Lücken an den Fähigkeiten, Truppenbezug.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/ringsynergietest.gd -- brakk|sonde7|irrtuermer
##
## Erst Rechenprüfungen (ohne Zeit), dann Fälle im Spiel: zwei Gegner vor dem Helden (g2 dahinter oder daneben).
## Am Ende „TEST RINGSYNERGIE OK“ oder die Fehler.

var spiel: Node
var ego: EgoModus
var held := "sonde7"
var warte := 10
var fehler: Array[String] = []
var start_zelle := Vector2i.ZERO
var g1: Gegner
var g2: Gegner
var faelle: Array = []
var fall := -1
var bilder := 0
var t0 := 0
var merk := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		held = a[0]
	Werte.anfuehrer = held
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	# {name, ringe, aktiv, lage ("dahinter"/"daneben"), feuer (ms, 0 = nicht), waffe}
	match held:
		"brakk":
			faelle = [
				{"name": "Paar Präzision: Markierte nehmen den Durchschuss voll", "ringe": ["markierung", "durchschuss"], "aktiv": 0, "lage": "dahinter", "feuer": 1200},
				{"name": "Signatur Lichtkimme (drei Scharfschützen-Ringe)", "ringe": ["durchschuss", "laser", "markierung"], "aktiv": 1, "lage": "daneben", "feuer": 3000},
				{"name": "Paar Kaltlauf: angelaufen heizt es halb", "ringe": ["feuerteam", "minigun"], "aktiv": 1, "lage": "daneben", "feuer": 1500},
			]
		"sonde7":
			faelle = [
				{"name": "Laser mit Durchschlagring trifft dahinter", "ringe": ["durchschuss"], "aktiv": 0, "lage": "dahinter", "feuer": 1200, "waffe": "laser"},
				{"name": "MP mit Glutstrahlring: Getroffene glühen nach", "ringe": ["laser"], "aktiv": 0, "lage": "daneben", "feuer": 800, "waffe": "mp"},
				{"name": "Signatur Feuerkraft: Mini-Granate trifft daneben", "ringe": ["feuerteam", "minigun", "bollwerk"], "aktiv": 2, "lage": "daneben", "feuer": 1800, "waffe": "mp"},
				{"name": "Paar Überdruck: angelaufen spart Kugeln", "ringe": ["feuerteam", "minigun"], "aktiv": 1, "lage": "daneben", "feuer": 2900, "waffe": "mp"},
				{"name": "Düsen mit Gelring: Landung bremst", "ringe": ["plasmagel"], "aktiv": 0, "lage": "nah", "feuer": 0, "waffe": "landen"},
			]
		_:
			faelle = [
				{"name": "Taktring: Vierschuss", "ringe": ["feuerteam"], "aktiv": 0, "lage": "daneben", "feuer": 900, "waffe": "bolzen"},
				{"name": "Fingerstrahl mit Sprungring verzweigt sich", "ringe": ["abpraller"], "aktiv": 0, "lage": "seitlich", "feuer": 1400, "waffe": "strahl"},
				{"name": "Signatur Plasmapfütze (drei Plasmawerfer-Ringe)", "ringe": ["abpraller", "brandfeld", "plasmagel"], "aktiv": 0, "lage": "daneben", "feuer": 0, "waffe": ""},
			]


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _rechnen() -> void:
	var B := BrakkFortschritt
	pruefe(absf(float(B.verstaerkt("takt", 1.0 / 1.2, 1.1)) - 1.0 / 1.22) < 0.001 and absf(float(B.verstaerkt("schaden", 1.2, 1.1)) - 1.22) < 0.001
		and (B.verstaerkt("weitere", [1.0, 0.5], 1.1) as Array)[0] == 1.0 and int(B.verstaerkt("spruenge", 2, 1.1)) == 2, "verstaerkt: Takt, Schaden, Durchschuss-Anteile, Zahlen")
	var f: BrakkFortschritt = ego.brakk.fortschritt
	_setze(["feuerteam", "minigun"], 0)
	var mal1 := RingSynergie.familien_mal(f, "feuerteam")
	var tw := float(f.brakk_wert("takt", 1.0))
	_setze(["feuerteam", "laser"], 0)
	var mal2 := RingSynergie.familien_mal(f, "feuerteam")
	var tw2 := float(f.brakk_wert("takt", 1.0))
	pruefe(mal1 > 1.0 and mal2 == 1.0 and tw < tw2, "Familienbonus: zwei Technogunner-Ringe ×%.2f (Takt %.3f statt %.3f), gemischt ×%.2f" % [mal1, tw, tw2, mal2])
	var pd: Dictionary = RingSynergie.paare(held)[0]
	var dritter := "laser" if not (pd["ringe"] as Array).has("laser") else "bollwerk"
	_setze([pd["ringe"][0], pd["ringe"][1]], 0)
	var p1 := RingSynergie.paar(f, str(pd["id"]))
	_setze([pd["ringe"][0], pd["ringe"][1], dritter], 2)
	var p2 := RingSynergie.paar(f, str(pd["id"]))
	pruefe(p1 and not p2, "Paar: wirkt mit einem der beiden aktiv (%s), nicht mit einem dritten aktiv (%s)" % [str(p1), str(p2)])
	var sig := RingSynergie.signatur_daten(held)
	_setze([], 0)
	var fam := str(sig["familie"])
	var drei: Array = []
	for r: String in B.RINGE:
		if RingSynergie.familie(r) == fam:
			drei.append(r)
	_setze(drei, 0)
	pruefe(RingSynergie.signatur(f) and RingSynergie.aktive(f).has(str(sig["name"])), "Signatur %s mit %s; aktiv: %s" % [str(sig["name"]), str(drei), ", ".join(RingSynergie.aktive(f))])
	var z := RingSynergie.zeilen(held)
	pruefe((z["paare"] as Array).size() == 5 and not (z["familie"] as Array).is_empty() and not (z["truppen"] as Array).is_empty(), "Übersicht: Zeilen für Familie, Signatur, Paare, Truppen")
	var leer := 0
	for af: String in ["sonde7", "irrtuermer"]:
		for r: String in B.RINGE:
			var e := Werte.ring_grund(af, r)
			if e.is_empty() or Werte.ring_grund_text(e, 2).contains("{"):
				leer += 1
	pruefe(leer == 0, "Grundangriff: jeder Ring hat bei Sonde 7 und Irrtürmer einen Text ohne offene Platzhalter (%d fehlen)" % leer)
	var e := Einheit.new()
	e.truppe_typ = "scharfschuetze" if held == "brakk" else ("plasmawerfer" if held == "irrtuermer" else "technogunner")
	e.position = ego._fuss2d() + Vector2(Werte.ZELLE, 0)
	var tf := ego.truppen_takt(e)
	e.free()
	pruefe(tf < 0.95, "Truppenbezug: Feuerpause ×%.2f" % tf)


func _setze(ringe: Array, aktiv: int) -> void:
	var f: BrakkFortschritt = ego.brakk.fortschritt
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	for r: String in ringe:
		f.ringe.append(r)
		f.ring_stufen[r] = 1
		f.held_st.append(1)
		f.held_bez.append(0)
		f.held_runde.append(1)
	f.gewaehlt = aktiv
	f.wechsel_rest = 0.0


func _bahn(k: Karte) -> bool:
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 8):
			var ok := true
			for dx in 8:
				for dy in [-2, -1, 0, 1, 2]:
					var z := Vector2i(x + dx, y + dy)
					if not k.ist_frei(z) or k.ist_basis(z) or k.checkpoints.has(z):
						ok = false
			if ok:
				start_zelle = Vector2i(x, y)
				return true
	return false


func _gegner(abstand: float) -> Gegner:
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, "hund", 1.0, start_zelle, spiel.karte.erstes_ziel())
	spiel.gegner.append(g)
	g.position = ego._fuss2d() + Vector2(abstand * Werte.ZELLE, 0.0)
	g.set_process(false)
	g.set_physics_process(false)
	g.max_leben = 1e6
	g.leben = 1e6
	return g


func _ziele(g: Gegner) -> void:
	var von := ego.hd.kamera.global_position
	var d := ego._ziel_mitte(g) - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


func _naechster() -> void:
	fall += 1
	bilder = 0
	merk = {}
	t0 = Time.get_ticks_msec()
	ego._feuer = false
	if ego.kit != null and held == "sonde7":
		ego.kit._links = false
		ego.kit._rechts = false
	if fall >= faelle.size():
		print("TEST RINGSYNERGIE OK" if fehler.is_empty() else "TEST RINGSYNERGIE FEHLER: %s" % ", ".join(fehler))
		quit(0 if fehler.is_empty() else 1)
		return
	var c: Dictionary = faelle[fall]
	var basis := ego._fuss2d()
	g1.position = basis + Vector2(2.5 * Werte.ZELLE, 0.0)
	match str(c["lage"]):
		"dahinter":
			g2.position = basis + Vector2(4.0 * Werte.ZELLE, 0.0)
		"daneben":
			g2.position = g1.position + Vector2(0.0, 0.55 * Werte.ZELLE)
		"seitlich":
			g2.position = g1.position + Vector2(0.0, 1.6 * Werte.ZELLE)
		"nah":
			g1.position = basis + Vector2(0.8 * Werte.ZELLE, 0.0)
			g2.position = basis + Vector2(6.0 * Werte.ZELLE, 3.0 * Werte.ZELLE)
	for g: Gegner in [g1, g2]:
		g.leben = 1e6
		g.gebremst = 0.0
		g.markiert = 0.0
	_setze(c["ringe"], int(c["aktiv"]))
	ego._takt = 0.0
	ego._hitze = [0.0, 0.0]
	ego._gesperrt = [0.0, 0.0]
	ego._wirbel = 0.0
	var kit = ego.kit
	if held == "sonde7":
		kit._mp_laden = 0.0
		kit.mp_kugeln = int(Werte.SONDE7["mp"]["magazin"])
		kit.waffe = ""
		kit._wechsel_t = 1.0
		kit._nachladen = 0.0
		kit._sperre = 0.0
		kit._hitze = 0.0
		if str(c.get("waffe", "")) == "landen":
			ego.hoehe = 1.5
			ego.brakk.luft = true
			kit._war_luft = true
	if held == "irrtuermer":
		kit._salve_n = 0
		kit._strahl_rest = 0.0
		if kit.pp != null and str(c.get("waffe", "")) == "strahl":
			kit.pp.position = ego._fuss2d() + Vector2(0.0, 6.0 * Werte.ZELLE)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		ego.brakk.fortschritt.stufe = 9
		ego.brakk.fortschritt.alle_frei = true
		return false
	ego.brakk.leben = ego.brakk.max_leben
	if fall == -1:
		if ego.landet():
			return false
		if not _bahn(spiel.karte):
			pruefe(false, "keine freie Reihe")
			quit(1)
			return true
		spiel.starte_welle(true)
		ego.brakk.oben = false
		ego.hoehe = 0.0
		ego._setze_fuss(spiel.karte.mitte(start_zelle))
		g1 = _gegner(2.5)
		g2 = _gegner(4.0)
		_rechnen()
		_naechster()
		return false
	var c: Dictionary = faelle[fall]
	_ziele(g1)
	var kit = ego.kit
	bilder += 1
	var ms := Time.get_ticks_msec() - t0
	var feuer := int(c["feuer"])
	var w := str(c.get("waffe", ""))
	var an := ms < feuer
	match held:
		"brakk":
			ego._feuer = an
			merk["kimme_max"] = maxi(int(merk.get("kimme_max", 0)), ego._kimme_zaehler)
			if int(merk.get("kimme_max", 0)) > 0 and ego._kimme_zaehler < int(merk.get("kimme_vor", 0)):
				merk["kimme_rund"] = true
			merk["kimme_vor"] = ego._kimme_zaehler
			merk["hitze_max"] = maxf(float(merk.get("hitze_max", 0.0)), float(ego._hitze[0]))
		"sonde7":
			kit._links = an and w == "mp"
			kit._rechts = an and w == "laser"
			ego._feuer = an and w == "mp"
			if kit._ueberdruck:
				merk["ueberdruck"] = true
			if ms >= feuer and not merk.has("nach_feuer"):
				merk["nach_feuer"] = 1e6 - g1.leben
		_:
			if w == "bolzen":
				if bilder == 1:
					kit.aktion("prellbolzen", true)
				if ms >= feuer and kit._taste_l:
					kit.aktion("prellbolzen", false)
				merk["salve_max"] = maxi(int(merk.get("salve_max", 0)), kit._salve_n)
			elif w == "strahl":
				if bilder == 1:
					kit.aktion("hack", true)
				if ms >= feuer and kit._taste_r:
					kit.aktion("hack", false)
			merk["pfuetzen"] = maxi(int(merk.get("pfuetzen", 0)), kit.pfuetzen_zahl())
	if ms < maxi(feuer, 600) + 1200:
		return false
	var d1 := 1e6 - g1.leben
	var d2 := 1e6 - g2.leben
	var n := str(c["name"])
	match held:
		"brakk":
			match fall:
				0:
					pruefe(d1 > 0.0 and d2 >= d1 * 0.85, "%s: vorn %.0f, dahinter %.0f" % [n, d1, d2])
				1:
					pruefe(bool(merk.get("kimme_rund", false)), "%s: Zähler läuft durch (höchstens %d)" % [n, int(merk.get("kimme_max", 0))])
				2:
					pruefe(RingSynergie.paar(ego.brakk.fortschritt, "kaltlauf") and float(merk.get("hitze_max", 1.0)) < 0.95, "%s: Hitze höchstens %.2f" % [n, float(merk.get("hitze_max", 0.0))])
		"sonde7":
			match fall:
				0:
					pruefe(d1 > 0.0 and d2 > 0.0, "%s: vorn %.0f, dahinter %.0f" % [n, d1, d2])
				1:
					pruefe(d1 > float(merk.get("nach_feuer", d1)) + 0.5, "%s: nach dem Feuern %.1f → %.1f" % [n, float(merk.get("nach_feuer", 0.0)), d1])
				2:
					pruefe(d1 > 0.0 and d2 > 0.0, "%s: vorn %.0f, daneben %.0f" % [n, d1, d2])
				3:
					pruefe(bool(merk.get("ueberdruck", false)), "%s: ein Schuss ohne Kugel" % n)
				4:
					pruefe(g1.gebremst > 0.0 and not ego.brakk.luft, "%s: gebremst %.2f s" % [n, g1.gebremst])
		_:
			match fall:
				0:
					pruefe(int(merk.get("salve_max", 0)) >= 3, "%s: %d Bolzen in einer Salve" % [n, int(merk.get("salve_max", 0)) + 1])
				1:
					pruefe(d1 > 0.0 and d2 > 0.0, "%s: Linie %.0f, Sprung %.0f" % [n, d1, d2])
				2:
					pruefe(int(merk.get("pfuetzen", 0)) > 0, "%s: %d Pfützen" % [n, int(merk.get("pfuetzen", 0))])
	_naechster()
	return false
