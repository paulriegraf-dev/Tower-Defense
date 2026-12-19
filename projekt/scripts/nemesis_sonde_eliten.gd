class_name NemesisSondeEliten
extends RefCounted
## Sonde 7, Verstärkungsruf: ihre Elitetruppe. Sie kämpft neben ihr weiter (nicht statt ihr), jede Elite in ihrer Rolle:
##  - Technogunner = Vorhut: zäh, rückt nah heran und hält Brakk mit Kegelsalven in Bewegung (jede Welle durch die
##    Lücken der vorigen),
##  - Plasmawerfer = Sperrfeuer: mittlere Entfernung, zwei Granaten – eine auf Brakks Stelle, eine auf seinen Weg. Beide
##    brennen nach und nehmen ihm Platz,
##  - Scharfschütze = Wache: weit hinten, zerbrechlich, eine Linie mit Vorhalt; nach jedem Schuss wechselt er die Stelle.
## Fair: alles ist angesagt (Linie bzw. Kreis und Ton). Höchstens BOSS_SONDE_ELITE_ZUGLEICH zielen gleichzeitig, während
## eines Angriffs der Sonde nur einer, während ihres Sturzflugs fängt keiner an.

const BLATT := "res://assets/neu/truppen/%s_sonde.png"
const CYAN := Color("6ee6ff")
const ROT := Color("ff3b3b")
const ARTEN: Array[String] = ["technogunner", "scharfschuetze", "plasmawerfer"]
const MOVE := {"technogunner": "salve4", "plasmawerfer": "moerser", "scharfschuetze": "salve"}
const KOMMT_TAKT := 0.3         # s zwischen zwei Eliten: alle im selben Bild ruckeln im Browser
const ROLLE := {"technogunner": "VORHUT", "plasmawerfer": "SPERR", "scharfschuetze": "WACHE"}   # Werte.BOSS_SONDE_<Rolle>_<Wert>

var boss: NemesisBossSonde
## je {"e": Einheit, "art", "bild": NemesisBossbild, "in": s bis zum Angriff, "ansage": Restzeit (< 0 = zielt nicht),
##  "linie", "welle", "weg_t", "ziel": Vector2, "soll": Abstand}
var liste: Array = []
var angriffe := {"technogunner": 0, "scharfschuetze": 0, "plasmawerfer": 0}   # Prüfung


var _kommen: Array = []         # beim Ruf: Arten, die noch hereinbeamen …
var _kommt_in := 0.0            # … die nächste in so vielen s
var _blaetter: Array = []       # schon zum Duellbeginn geladen, nicht erst beim Ruf


func _init(p_boss: NemesisBossSonde) -> void:
	boss = p_boss


## Zum Duellbeginn (erst dann kennt der Boss das Spiel).
func vorladen() -> void:
	_blaetter = NemesisBossbild.vorladen(boss.spiel.hd, [BLATT % "gun", BLATT % "sni", BLATT % "pla"])


## Wert der Rolle: LEBEN, SOLL (Abstand), TEMPO, ANSAGE, TAKT, ANTEIL.
static func wert(art: String, was: String) -> float:
	return float(Werte.boss_wert("BOSS_SONDE_%s_%s" % [ROLLE[art], was]))


func lebende() -> Array:
	return liste.filter(func(s: Dictionary) -> bool: return Nemesis.lebt(s["e"]))


func rufen() -> int:
	var n := randi_range(Werte.BOSS_SONDE_RUF_ZAHL, Werte.BOSS_SONDE_RUF_ZAHL + 1)
	for i in n:
		_kommen.append(ARTEN[i % ARTEN.size()])
	_kommt_in = 0.0
	return n


func _hereinbeamen(art: String) -> void:
	var h := boss.h
	var kp := h.kampfplatz
	var o24 := boss.o24
	var k := boss._brakk()
	var i := liste.size()
	var ziel := kp.mitte + Vector2i(randi_range(-6, 5), randi_range(-4, 3))
	var z := kp._frei_innen(ziel) if kp.aktiv() else o24.karte.zelle_bei(h.einheit.position)
	if o24.karte.mitte(z).distance_to(k.position) < 4.0 * Werte.ZELLE and kp.aktiv():
		z = kp._frei_innen(kp.mitte + Vector2i(-6 if k.position.x > o24.karte.mitte(kp.mitte).x else 5, -1 + i))
	var e := o24._neue_truppe(art, h._fabrik_fuer(art), 4)
	e.set_meta("kampfplatz_erlaubt", true)   # die Lichtwand schiebt sie nicht hinaus
	e.set_meta("nemesis_umriss", CYAN)       # gehört zu Sonde 7: Umriss und Lebensbalken
	e.halt = true                            # gesteuert wird nur hier
	e._punkte.clear()
	e._ausstehend.clear()
	e.zustand = Einheit.Zustand.BODEN
	e.posten_zelle = Karte.KEINE
	e.position = o24.karte.mitte(z)
	e.max_leben = h.einheit.max_leben * wert(art, "LEBEN")
	e.leben = e.max_leben
	var bild := NemesisBossbild.new()
	var zeilen: Dictionary = {"technogunner": NemesisBossGunner.MOVE_ZEILEN, "plasmawerfer": NemesisBossPlasma.MOVE_ZEILEN, "scharfschuetze": NemesisBossScharf.MOVE_ZEILEN}[art]
	bild.anziehen(e, BLATT % {"technogunner": "gun", "plasmawerfer": "pla", "scharfschuetze": "sni"}[art], zeilen, -1)
	NemesisFx.spiele(boss.spiel, "beamen", e.position, h.boden_h(e.position))
	Ton.am_ort(boss.spiel, "beamen", e.position, "tc-arc")
	liste.append({"e": e, "art": art, "bild": bild, "in": Werte.BOSS_SONDE_ELITE_ERST + 0.4 * i, "ansage": -1.0, "linie": {}, "welle": 0,
		"weg_t": 0.0, "ziel": Vector2.INF, "soll": wert(art, "SOLL")})


func weiter(dt: float, k: Kommandant) -> void:
	if not _kommen.is_empty():
		_kommt_in -= dt
		if _kommt_in <= 0.0:
			_kommt_in = KOMMT_TAKT
			_hereinbeamen(str(_kommen.pop_front()))
	if liste.is_empty():
		return
	var h := boss.h
	var da := lebende()
	var zielen := da.filter(func(s: Dictionary) -> bool: return float(s["ansage"]) >= 0.0).size()
	var stuerzt := str(h.angriff.get("phase", "")) in ["aufstieg", "einflug"]
	var platz := 0 if stuerzt else (1 if h.greift_an() else Werte.BOSS_SONDE_ELITE_ZUGLEICH)
	for s: Dictionary in da:
		var e: Einheit = s["e"]
		e.halt = true
		e._sprite.flip_h = k.position.x < e.position.x
		(s["bild"] as NemesisBossbild).weiter(dt)
		if float(s["ansage"]) >= 0.0:
			e._sprite.bewegt(false)
			s["ansage"] = float(s["ansage"]) - dt
			if float(s["ansage"]) <= 0.0:
				_feuern(s, k)
			continue
		_laufen(s, dt, k, da)
		s["in"] = float(s["in"]) - dt
		if float(s["in"]) <= 0.0 and zielen < platz and h.sieht_von(e, k.position):
			zielen += 1
			_ansagen(s, k)


# ------------------------------------------------------------------ Angriffe

func _ansagen(s: Dictionary, k: Kommandant) -> void:
	var e: Einheit = s["e"]
	s["ansage"] = wert(s["art"], "ANSAGE")
	s["welle"] = 0
	match str(s["art"]):
		"technogunner":
			s["linie"] = _kegel(s)
			Ton.am_ort(boss.spiel, "boss_telegraph", e.position, "tc-arc")
		"scharfschuetze":
			s["linie"] = boss.h.salve_linien(e, float(s["ansage"]), 0.0, Werte.BOSS_SNIPER_STELLUNG_VORHALT, Werte.BOSS_SNIPER_STELLUNG_TEMPO, ROT, 1)
			Ton.am_ort(boss.spiel, "laser", e.position)
		"plasmawerfer":
			Ton.am_ort(boss.spiel, "tc-heavy", e.position, "tc-plasma")
	(s["bild"] as NemesisBossbild).ausholen(MOVE[s["art"]])
	angriffe[s["art"]] += 1


func _kegel(s: Dictionary) -> Dictionary:
	return NemesisKegel.linien(boss.h, s["e"], float(s["ansage"]), Werte.BOSS_SONDE_ELITE_KEGEL_GRAD, Werte.BOSS_SONDE_ELITE_KEGEL_ZAHL, int(s["welle"]) % 2 == 1, ROT)


func _feuern(s: Dictionary, k: Kommandant) -> void:
	var h := boss.h
	var e: Einheit = s["e"]
	var art := str(s["art"])
	var menge := h.schaden() * wert(art, "ANTEIL")
	s["ansage"] = -1.0
	s["in"] = wert(art, "TAKT") * randf_range(0.9, 1.1)
	s["weg_t"] = 0.0
	(s["bild"] as NemesisBossbild).abfeuern(MOVE[art])
	match art:
		"technogunner":
			h.salve_feuern(s["linie"], menge, Werte.BOSS_SONDE_ELITE_KEGEL_TEMPO, "elite", -1, 1, CYAN)
			Ton.am_ort(boss.spiel, "tc-blaster", e.position)
			s["welle"] = int(s["welle"]) + 1
			if int(s["welle"]) < Werte.BOSS_SONDE_ELITE_KEGEL_WELLEN:
				s["ansage"] = Werte.BOSS_SONDE_ELITE_KEGEL_NACH
				s["linie"] = _kegel(s)
				(s["bild"] as NemesisBossbild).ausholen(MOVE[art])
		"scharfschuetze":
			h.salve_feuern(s["linie"], menge, Werte.BOSS_SNIPER_STELLUNG_TEMPO, "elite", -1, 1, CYAN)
			Ton.am_ort(boss.spiel, "tc-blaster", e.position)
			s["ziel"] = Vector2.INF
			s["wechsel"] = e.position   # nicht hier bleiben
		"plasmawerfer":
			_granate(e, k.position, menge)
			var weg := h.vorhersage(Werte.BOSS_SONDE_ELITE_GRANATE_FLUG, 3.0)
			if weg.distance_to(k.position) < Werte.ZELLE:   # er steht: die zweite versperrt ihm eine Seite
				weg = k.position + (k.position - e.position).normalized().orthogonal() * (1.0 if randf() < 0.5 else -1.0) * 1.9 * Werte.ZELLE
			_granate(e, weg, menge)
			Ton.am_ort(boss.spiel, "tc-grenade", e.position, "tc-plasma")
	boss.bg.aufblitzen(e.position, CYAN, h.boden_h(e.position) + 0.5)
	boss._protokoll("elite_schuss", {"art": art})


func _granate(e: Einheit, p: Vector2, menge: float) -> void:
	var h := boss.h
	if h.kampfplatz.aktiv():
		var platz := h.kampfplatz.rechteck.grow(-0.5 * Werte.ZELLE)
		p = p.clamp(platz.position, platz.end)
	var flug := Werte.BOSS_SONDE_ELITE_GRANATE_FLUG
	var r := Werte.BOSS_SONDE_ELITE_GRANATE_RADIUS
	boss.bg.wurf(e.position, p, boss._bg(flug), r * Werte.ZELLE, 0.0, 0.0, menge, h.quelle(), true)
	var w: Dictionary = boss.bg.wuerfe.back()
	w["typ"] = "herausforderer"
	w["zaehl"] = "elite"
	h._treffbereich(p, r, flug)
	var brand := {"r": r * Werte.ZELLE, "sek": boss._bg(Werte.BOSS_SONDE_ELITE_BRAND_SEK), "dps": h.schaden() * Werte.BOSS_SONDE_ELITE_BRAND_JE_SEK / Werte.SPIELTEMPO, "max": 6}
	boss.bg.spaeter(boss._bg(flug), func() -> void:
		if not liste.is_empty():   # nicht nach dem Ende des Duells
			boss.bg._brand_legen(p, brand, h.quelle()))


# ------------------------------------------------------------------ Bewegung

## Alle 0,4 s das beste Feld in der Nähe: Abstand seiner Rolle, Sicht auf Brakk, nicht auf einem Haufen mit den anderen.
func _laufen(s: Dictionary, dt: float, k: Kommandant, da: Array) -> void:
	var h := boss.h
	var karte: Karte = boss.o24.karte
	var e: Einheit = s["e"]
	s["weg_t"] = float(s["weg_t"]) - dt
	if float(s["weg_t"]) <= 0.0 or s["ziel"] == Vector2.INF:
		s["weg_t"] = 0.4
		var hier := karte.zelle_bei(e.position)
		var beste := hier
		var bestes := -INF
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var z := hier + Vector2i(dx, dy)
				var p := karte.mitte(z)
				if not h._begehbar(z) or not h._begehbar(karte.zelle_bei((p + e.position) * 0.5)):
					continue
				var w := -absf(p.distance_to(k.position) / Werte.ZELLE - float(s["soll"])) * 2.0 + (4.0 if karte.sicht_frei(p, k.position) else 0.0) + randf() - 0.15 * Vector2(dx, dy).length()
				for x: Dictionary in da:
					if x != s:
						w -= 2.0 * maxf(0.0, 2.0 - p.distance_to((x["e"] as Einheit).position) / Werte.ZELLE)
				if s.has("wechsel"):
					w -= 2.0 * maxf(0.0, 3.0 - p.distance_to(s["wechsel"]) / Werte.ZELLE)
				if w > bestes:
					bestes = w
					beste = z
		s["ziel"] = karte.mitte(beste)
	var tempo := wert(s["art"], "TEMPO") * Werte.ZELLE * dt
	if e.has_meta("brakk_gebremst"):
		tempo *= Werte.PLASMAGEL_TEMPO
	e._sprite.bewegt(e.position.distance_to(s["ziel"]) > 1.0)
	e.position = e.position.move_toward(s["ziel"], tempo)


func ende() -> void:
	_kommen.clear()
	for s: Dictionary in liste:
		if Nemesis.lebt(s["e"]):
			boss.h.nem._wegbeamen(s["e"] as Einheit, true)
	liste.clear()
