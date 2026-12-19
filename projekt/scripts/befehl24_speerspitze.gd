class_name BefehlSpeerspitze
extends RefCounted
## Die Eliten einer Jagdwelle in Befehl 24 (`o24.speerspitze`). Jede hat nach Truppenart eine Rolle im Ansturm:
##   Technogunner   = Schildträger: läuft vor der Welle und hält in den letzten Feldern ein Frontschild vor sich. Schüsse
##                    und der Ladestrahl enden daran; von der Seite, von hinten und von oben ist die Welle frei treffbar.
##   Scharfschütze  = Späher: beim ersten Sichtkontakt der Welle markiert er Brakk für alle Trupps.
##   Plasmawerfer   = Deckung: legt vor dem Ansturm eine Reihe Brandfelder quer zwischen Brakk und Welle.
## Der Schild ist ein Ziel (Order24.TechnoZiel, art „schild“); sein Bild ist das Wabenfeld des Plasmawerfers in Lila.

const FARBE := Color("b46cff")       # Technoclan-Lila
const HELL := Color("f0dcff")
const TAKT := 0.2                    # so oft schaut eine Elite, ob ihre Rolle dran ist
const ABSTAND := 0.6                 # Felder: so weit vor dem Träger steht der Schild
const MASS := 1.4                    # Maßstab des Wabenfelds
const HALB := 1.3                    # halbe Breite (Felder), in der er aufhält …
const HOCH := 1.75                   # … und seine Höhe
const FOLGE_WEITE := 6.0             # Felder: Truppen der Welle so nah am Träger gehen hinter ihm
const FOLGE_REIHE := 3               # so viele nebeneinander

var o24: Order24
var schilde := {}                    # Einheit-ID -> {"e", "r", "leben", "max", "rest", "bild", "klang", "plaetze"}
var _splitter: Array = []
var _bereit := {}                    # Einheit-ID -> Zeit, ab der Schild bzw. Deckung wieder gehen
var _gespaeht := {}                  # Gruppe -> true: der Späher hat diese Welle schon gemeldet
var _takt := 0.0
var zaehler := {"schilde": 0, "gebrochen": 0, "geblockt": 0, "gespaeht": 0, "deckung": 0}


func _init(e: Order24) -> void:
	o24 = e


## Die Elite gehört zu einer Jagdwelle mit Angriffstaktik: deren Weg gilt, nicht der selbst gelernte.
func in_welle(e: Einheit) -> bool:
	return o24.taktik != null and o24.taktik.an() and not o24.taktik.trupp_von(e).is_empty()


# ------------------------------------------------------------------ Ablauf

func weiter(dt: float, k: Kommandant) -> void:
	_splitter = _splitter.filter(func(s: NemesisPlasmaSchild) -> bool: return s.weiter(dt))
	for id: int in schilde.keys():
		_schild_weiter(id, schilde[id] as Dictionary, dt, k)
	_takt -= dt
	if _takt > 0.0 or o24.herausforderer.sperrt():
		return
	_takt = TAKT
	for t: Dictionary in o24.trupps:
		if str(t["modus"]) != "jagd" or not t.has("taktik"):
			continue
		for id: int in t.get("eliten", []):
			var e: Object = instance_from_id(id)
			if Nemesis.lebt(e):
				_rolle(e as Einheit, t, k)


func _rolle(e: Einheit, t: Dictionary, k: Kommandant) -> void:
	var id := e.get_instance_id()
	var d := e.position.distance_to(k.position) / Werte.ZELLE
	if d > 14.0:
		return
	match Nemesis.art_von(e):
		"scharfschuetze":
			var g := int(t["gruppe"])
			if not _gespaeht.has(g) and _welle_sieht(g, k):
				_gespaeht[g] = true
				zaehler["gespaeht"] += 1
				o24.nemesis.faehigkeiten._markieren(k.position, e)
				Ton.am_ort(o24.spiel, "boss_telegraph", e.position, "tc-arc")
		"technogunner":
			if not schilde.has(id) and o24.zeit >= float(_bereit.get(id, 0.0)) and d <= Werte.ELITE_SCHILD_AB and d >= 1.5 and (d <= Werte.ELITE_SCHILD_SPAET or _ist_vorn(e, t, k)) and _stuermt(t) and o24.karte.sicht_frei(e.position, k.position):
				_schild_auf(e, k)
		"plasmawerfer":
			if o24.zeit >= float(_bereit.get(id, 0.0)) and d <= Werte.ELITE_DECKUNG_AB and d >= 3.5 and _stuermt(t) and o24.karte.sicht_frei(e.position, k.position):
				_deckung(e, k)


## Der Trupp greift an (kein liegender Hinterhalt, keine wartende Zange).
func _stuermt(t: Dictionary) -> bool:
	return str(t["verhalten"]) in ["sturm", "feuerschutz"] or bool(t.get("zu", false)) and str(t["verhalten"]) != "hinterhalt"


func _welle_sieht(gruppe: int, k: Kommandant) -> bool:
	for t: Dictionary in o24.trupps:
		if int(t.get("gruppe", -1)) != gruppe:
			continue
		for x: Variant in t["mitglieder"]:
			if Nemesis.lebt(x) and (x as Einheit).position.distance_to(k.position) <= Order24.SICHT_JAEGER * Werte.ZELLE and o24.karte.sicht_frei((x as Einheit).position, k.position):
				return true
	return false


## Brandfelder quer vor Brakk: angekündigt wie der Sperrbrand, brennen nur für ihn – die Welle rückt dahinter vor.
func _deckung(e: Einheit, k: Kommandant) -> void:
	_bereit[e.get_instance_id()] = o24.zeit + Werte.ELITE_DECKUNG_PAUSE
	zaehler["deckung"] += 1
	var r := (e.position - k.position).normalized()
	var schaden := float(e.daten["schaden"])
	var vor := minf(Werte.ELITE_DECKUNG_VOR, e.position.distance_to(k.position) / Werte.ZELLE - 1.5)
	for i: int in [-1, 0, 1]:
		var p := k.position + (r * vor + r.orthogonal() * float(i) * Werte.ELITE_DECKUNG_BREIT) * Werte.ZELLE
		if o24.karte.in_karte(o24.karte.zelle_bei(p)) and o24.karte.ist_frei(o24.karte.zelle_bei(p)):
			o24.spiel.brakk_geschosse.wurf(e.position, p, Werte.ELITE_DECKUNG_WARNUNG, Werte.ELITE_DECKUNG_RADIUS * Werte.ZELLE, Werte.ELITE_DECKUNG_BRAND, schaden * Werte.ELITE_DECKUNG_DPS, schaden * 0.5, o24.nemesis.faehigkeiten._quelle(e), false)
	Ton.am_ort(o24.spiel, "boss_telegraph", e.position, "tc-arc")


# ------------------------------------------------------------------ Schild

func _schild_auf(e: Einheit, k: Kommandant) -> void:
	var leben := Werte.ELITE_SCHILD_LEBEN * (1.0 + o24.wf("leben_je_min") / 100.0 * o24.plan_zeit() / 60.0)
	schilde[e.get_instance_id()] = {"e": e, "r": (k.position - e.position).normalized(), "leben": leben, "max": leben, "rest": Werte.ELITE_SCHILD_SEK, "bild": null, "klang": -1.0, "plaetze": {}}
	zaehler["schilde"] += 1
	Ton.am_ort(o24.spiel, "sonde_schild_auf", e.position, "tc-arc")


func _schild_weiter(id: int, s: Dictionary, dt: float, k: Kommandant) -> void:
	s["rest"] = float(s["rest"]) - dt
	if not is_instance_valid(s["e"]) or not Nemesis.lebt(s["e"]) or float(s["rest"]) <= 0.0:
		_bricht(id)
		return
	var e := s["e"] as Einheit
	var soll := (k.position - e.position).angle()
	var r: Vector2 = s["r"]
	s["r"] = Vector2.from_angle(rotate_toward(r.angle(), soll, deg_to_rad(Werte.ELITE_SCHILD_DREHEN) * dt))   # träge: man kommt herum
	_plaetze(s)
	if o24.spiel.hd == null:
		return
	if s["bild"] == null:
		var neu := NemesisPlasmaSchild.neu(o24.spiel.hd)
		neu.knoten.scale = Vector3.ONE * MASS
		neu.stoff.set_shader_parameter("farbe", FARBE)
		neu.stoff.set_shader_parameter("hell", HELL)
		s["bild"] = neu
	var bild := s["bild"] as NemesisPlasmaSchild
	bild.setze(_mitte3d(s), s["r"])
	bild.weiter(dt)


func _mitte(s: Dictionary) -> Vector2:
	return (s["e"] as Einheit).position + (s["r"] as Vector2) * ABSTAND * Werte.ZELLE


func _mitte3d(s: Dictionary) -> Vector3:
	var m := _mitte(s) / float(Werte.ZELLE)
	return Vector3(m.x, 0.92, m.y)


## Schild weg: nach der Zeit, gebrochen oder mit seinem Träger. Er zerspringt sichtbar.
func _bricht(id: int) -> void:
	var s: Dictionary = schilde[id]
	schilde.erase(id)
	_bereit[id] = o24.zeit + Werte.ELITE_SCHILD_PAUSE
	var bild := s["bild"] as NemesisPlasmaSchild
	if bild != null:
		bild.bruch = 0.0
		_splitter.append(bild)
	if is_instance_valid(s["e"]):
		Ton.am_ort(o24.spiel, "schild_bruch", (s["e"] as Einheit).position, "hit-thud")


## Schaden am Schild; `wo` in der 2D-Logik.
func schild_treffer(id: int, menge: float) -> void:
	if not schilde.has(id):
		return
	var s: Dictionary = schilde[id]
	s["leben"] = float(s["leben"]) - menge
	zaehler["geblockt"] += 1
	if o24.zeit - float(s["klang"]) >= 0.1:
		s["klang"] = o24.zeit
		Ton.am_ort(o24.spiel, "schild_treffer", _mitte(s), "hit-thud")
		if s["bild"] != null:
			(s["bild"] as NemesisPlasmaSchild).getroffen(_mitte3d(s))
	if float(s["leben"]) <= 0.0:
		zaehler["gebrochen"] += 1
		o24.spiel.effekte.flaeche(_mitte(s), Werte.ZELLE * 0.9, FARBE)
		_bricht(id)


## Ego-Sicht: Abstand, in dem ein Strahl (Welt in Feldern) von vorn auf einen Schild trifft – INF = keiner.
## `nur`: nur dieser Träger.
func strahl(von: Vector3, r: Vector3, weite: float, nur: int = 0) -> float:
	var beste := INF
	for id: int in schilde:
		if nur != 0 and id != nur:
			continue
		var s: Dictionary = schilde[id]
		if not is_instance_valid(s["e"]):
			continue
		var n: Vector2 = s["r"]
		var nenner := r.x * n.x + r.z * n.y
		if nenner >= -0.05:
			continue   # von hinten oder längs daran vorbei
		var m := _mitte(s) / float(Werte.ZELLE)
		var t := ((m.x - von.x) * n.x + (m.y - von.z) * n.y) / nenner
		if t <= 0.0 or t > weite or t >= beste:
			continue
		var p := von + r * t
		if p.y >= 0.0 and p.y <= HOCH and absf((Vector2(p.x, p.z) - m).dot(n.orthogonal())) <= HALB:
			beste = t
	return beste


## Direkter Schuss in der 2D-Logik von `von` auf `ziel`: welcher Schild fängt ihn ab (0 = keiner)?
func deckt(von: Vector2, ziel: Vector2) -> int:
	var weg := (ziel - von) / float(Werte.ZELLE)
	if weg.length() < 0.01:
		return 0
	for id: int in schilde:
		var a := von / float(Werte.ZELLE)
		var r := weg.normalized()
		if strahl(Vector3(a.x, 0.5, a.y), Vector3(r.x, 0.0, r.y), weg.length(), id) < INF:
			return id
	return 0


# ------------------------------------------------------------------ Bewegung

## Wer während des Schilds hinter wem geht: Truppen derselben Welle in der Nähe, die nicht schon näher an Brakk sind.
func _plaetze(s: Dictionary) -> void:
	var e := s["e"] as Einheit
	var gruppe := int(o24.taktik.trupp_von(e).get("gruppe", -1)) if in_welle(e) else -1
	var plaetze: Dictionary = s["plaetze"]
	if gruppe < 0:
		plaetze.clear()
		return
	for t: Dictionary in o24.trupps:
		if int(t.get("gruppe", -1)) != gruppe:
			continue
		for x: Variant in t["mitglieder"]:
			var id: int = (x as Node).get_instance_id() if is_instance_valid(x) else 0
			if id != 0 and x != e and Nemesis.lebt(x) and not plaetze.has(id) and not _feuert(t, id) and (x as Einheit).position.distance_to(e.position) <= FOLGE_WEITE * Werte.ZELLE:
				plaetze[id] = plaetze.size()


func _feuert(t: Dictionary, id: int) -> bool:
	return str(t["verhalten"]) == "feuerschutz" and str((t.get("rollen", {}) as Dictionary).get(id, "")) == "feuer"


func _traeger_von(e: Einheit) -> Dictionary:
	for id: int in schilde:
		var s: Dictionary = schilde[id]
		if is_instance_valid(s["e"]) and (s["plaetze"] as Dictionary).has(e.get_instance_id()):
			return s
	return {}


## Marschziel während eines Schilds (KEINE = wie die Taktik): der Träger geht auf Brakk zu, die anderen in Reihen dahinter.
func ziel(e: Einheit, t: Dictionary) -> Vector2i:
	if schilde.is_empty():
		return Karte.KEINE
	var hier := o24.karte.zelle_bei(e.position)
	if schilde.has(e.get_instance_id()):
		return t.get("ziel_ok", t["zuletzt"])
	var s := _traeger_von(e)
	if s.is_empty():
		return Karte.KEINE
	var nr := int((s["plaetze"] as Dictionary)[e.get_instance_id()])
	var r: Vector2 = s["r"]
	var quer := float(nr % FOLGE_REIHE - 1) * 0.7
	var p := (s["e"] as Einheit).position + (-r * (1.2 + 0.8 * float(nr / FOLGE_REIHE)) + r.orthogonal() * quer) * Werte.ZELLE
	return o24._erreichbar_nahe(o24._freies_feld_bei(p, hier), hier)


## Träger und Truppen dahinter schießen im Gehen.
func drueckt(e: Einheit) -> bool:
	return not schilde.is_empty() and (schilde.has(e.get_instance_id()) or not _traeger_von(e).is_empty())


## Der Schildträger holt auf, bis er vor seiner Welle läuft. Steht der Schild, geht er langsamer, und wer noch nicht
## dahinter ist, beeilt sich.
func tempo(e: Einheit, t: Dictionary) -> float:
	var id := e.get_instance_id()
	if schilde.has(id):
		return Werte.ELITE_SCHILD_TEMPO
	var k: Kommandant = o24.spiel.kommandant
	if not schilde.is_empty() and not _traeger_von(e).is_empty():
		return 1.0 if deckt(k.position, e.position) != 0 else Werte.ELITE_SCHILD_AUFHOLEN
	var traeger := _bereiter_traeger(t)
	if traeger == null or not _stuermt(t):
		return 1.0
	if e == traeger:
		return 1.0 if _ist_vorn(e, t, k) else Werte.ELITE_SCHILD_AUFHOLEN
	# die anderen lassen ihn kurz vor dem Ansturm vorbei
	var d := e.position.distance_to(k.position) / Werte.ZELLE
	var dt := traeger.position.distance_to(k.position) / Werte.ZELLE
	return Werte.ELITE_SCHILD_TEMPO if d <= Werte.ELITE_SCHILD_AB + 4.0 and d < dt + 1.0 and dt < d + FOLGE_WEITE else 1.0


## Schildträger dieses Trupps, dessen Schild bereit ist (null = keiner).
func _bereiter_traeger(t: Dictionary) -> Einheit:
	for id: int in t.get("eliten", []):
		var x: Object = instance_from_id(id)
		if Nemesis.lebt(x) and Nemesis.art_von(x as Einheit) == "technogunner" and o24.zeit >= float(_bereit.get(id, 0.0)):
			return x as Einheit
	return null


func _ist_vorn(e: Einheit, t: Dictionary, k: Kommandant) -> bool:
	var d := e.position.distance_to(k.position)
	return (t["mitglieder"] as Array).all(func(x: Variant) -> bool: return x == e or not Nemesis.lebt(x) or (x as Einheit).position.distance_to(k.position) >= d + 1.0 * Werte.ZELLE)


## Lauf zu Ende: Bilder weg.
func ende() -> void:
	for s: Dictionary in schilde.values():
		if s["bild"] != null:
			(s["bild"] as NemesisPlasmaSchild).weg()
	schilde.clear()
	for b: NemesisPlasmaSchild in _splitter:
		b.weg()
	_splitter.clear()
