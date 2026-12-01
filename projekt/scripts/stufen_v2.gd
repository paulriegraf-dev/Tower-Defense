class_name StufenV2
extends Node
## 29.11. Stufen v2 (Proof of Concept): Wirkungen der Stufe-2-Wahlen, Verbund mit Formtürmen und die Stufe-3-Wahl
## „Besatzung“. Werte: werte.gd („29.11. Stufen v2, Platzhalter“), Zeichen: stufen_zeichen.gd.
## Alles hier greift nur, wenn Werte.v2(truppe) gilt – ohne Experimente wird nichts davon aufgerufen.

var spiel: Node
var karte: Karte

## Der Treffer, der gerade ausgeteilt wird: {"e": Einheit, "stun": bool}. Gegner.nimm_schaden fragt danach.
var angriff := {}
var ion_ausnahme := 0          # Brandfeld: von wem es kommt – dessen eigene Ionisierung zählt dafür nicht
var pfuetzen: Array = []       # {"ort", "rest", "dps", "bremse", "quelle", "turm", "tempo"}
var tuerme := {}               # Besatzung: Turm-Zelle -> Einheit (unterwegs oder drin)
var blitze: Array = []         # kurze Zeichen für stufen_zeichen.gd: {"art", "ort", "rest", "dauer", "bis"}
var zaehler := {}              # wie oft welche Wirkung gegriffen hat (Tests, Fehlersuche)


var zeichen: StufenZeichen    # Teil Lesbarkeit (stufen_zeichen.gd)


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte
	var ebene := CanvasLayer.new()
	ebene.layer = 0   # über der Welt, unter HUD und Menüs
	add_child(ebene)
	zeichen = StufenZeichen.new()
	zeichen.spiel = s
	zeichen.werk = self
	zeichen.visible = false
	ebene.add_child(zeichen)


func _zaehle(was: String, menge: float = 1.0) -> void:
	zaehler[was] = float(zaehler.get(was, 0.0)) + menge


func blitz(art: String, ort: Vector2, dauer: float, bis: Vector2 = Vector2.INF) -> void:
	blitze.append({"art": art, "ort": ort, "rest": dauer, "dauer": dauer, "bis": bis})


## Neue Runde bzw. neuer Stand: nichts bleibt liegen, die Türme sind leer.
func raeume_auf() -> void:
	pfuetzen.clear()
	tuerme.clear()
	blitze.clear()
	angriff = {}
	ion_ausnahme = 0


## Je Simulationsschritt im Kampf, vor dem Turmfeuer.
func tick(delta: float) -> void:
	_pfuetzen_wirken(delta)


func _process(delta: float) -> void:
	for b: Dictionary in blitze:
		b["rest"] = float(b["rest"]) - delta / maxf(Engine.time_scale, 0.01)
	blitze = blitze.filter(func(b: Dictionary) -> bool: return float(b["rest"]) > 0.0)


# ------------------------------------------------------------------ Treffer

## `e` teilt gleich Schaden aus; `stun`: dieser Schuss betäubt (Späher).
func beginne(e: Einheit, stun: bool = false) -> void:
	angriff = {"e": e, "stun": stun}


func beende() -> void:
	angriff = {}


## Wer gerade trifft (null = Turm, Brand, Brakk …).
func _angreifer() -> Einheit:
	var e: Variant = angriff.get("e")
	return e if e != null and is_instance_valid(e) else null


## Faktor auf den Schaden an `g` (Gegner.nimm_schaden, nach der Panzerung).
func faktor(g: Gegner) -> float:
	var f := 1.0
	var e := _angreifer()
	var ich := e.get_instance_id() if e != null else ion_ausnahme
	var ionen: Dictionary = g.v2z.get("ionen", {})
	for wer: int in ionen:
		if wer != ich:
			f *= Werte.IONEN_FAKTOR   # einmal – mehrere verlängern nur
			_zaehle("ionen_bonus")
			break
	if e == null:
		return f
	match e.wahl2:
		"sperrfeuer":
			if e.sf_ziel == g.get_instance_id():
				f *= 1.0 + minf(Werte.SPERRFEUER_HOECHST, Werte.SPERRFEUER_JE * e.sf_n)
		"feuerleitung":
			if (g.gefroren > 0.0 or g.gebremst > 0.0 or g.eingefroren > 0.0):
				var t := verbund_turm(e)
				if t != Karte.KEINE and str(karte.turm_art.get(t, "")) == "frost":
					f *= Werte.FEUERLEITUNG_FROST
					_zaehle("feuerleitung_frost")
	return f


## Wirksamer Schaden eines Treffers – zählt mit, was aus den Türmen kommt (Besatzung).
func gebucht(wirksam: float) -> void:
	var e := _angreifer()
	if e != null and e.im_turm():
		_zaehle("besatzung_schaden", wirksam)


## Nach einem Treffer (kein Dauerschaden), `g` lebt noch: die Wirkung der Karte des Schützen.
func nach_treffer(g: Gegner) -> void:
	var e := _angreifer()
	if e == null or g._tot:
		return
	match e.wahl2:
		"panzerknacker":
			if float(g.daten.get("panzerung", 0.0)) > 0.0:
				g.v2z["panzer"] = minf(Werte.PANZERKNACKER_HOECHST, float(g.v2z.get("panzer", 0.0)) + Werte.PANZERKNACKER_JE)
				g.v2z["panzer_t"] = Werte.PANZERKNACKER_SEK
				g.queue_redraw()
				_zaehle("panzerknacker")
		"sperrfeuer":
			if e.sf_ziel == g.get_instance_id():
				e.sf_n += 1
				_zaehle("sperrfeuer")
			else:
				e.sf_ziel = g.get_instance_id()
				e.sf_n = 1
		"lafette":
			if e.auf_wall():
				halte(g)
		"kaliber":
			stoss(g, e.position)
		"spaeher":
			if bool(angriff.get("stun", false)):
				betaeube(g)
		"ionisierung":
			if not g.v2z.has("ionen"):
				g.v2z["ionen"] = {}
			g.v2z["ionen"][e.get_instance_id()] = Werte.IONEN_SEK
			g.queue_redraw()
			_zaehle("ionisierung")


## Späher: betäubt – derselbe Gegner höchstens einmal je SPAEHER_SPERRE_SEK, große nur halb so lang.
func betaeube(g: Gegner) -> bool:
	if float(g.v2z.get("stun_sperre", 0.0)) > 0.0:
		_zaehle("betaeubung_gesperrt")
		return false
	var dauer := Werte.SPAEHER_BETAEUBUNG_SEK * (Werte.SPAEHER_GROSS if bool(g.daten.get("gross", false)) else 1.0)
	g.betaeubt = maxf(g.betaeubt, dauer)
	g.v2z["stun_sperre"] = Werte.SPAEHER_SPERRE_SEK
	g.queue_redraw()
	_zaehle("betaeubung")
	return true


## Lafette: Niederhalten – er bleibt kurz stehen (kämpft weiter).
func halte(g: Gegner) -> bool:
	if float(g.v2z.get("halt_sperre", 0.0)) > 0.0:
		return false
	g.angehalten = Werte.LAFETTE_HALT_SEK
	g.v2z["halt_sperre"] = Werte.LAFETTE_SPERRE_SEK
	blitz("stopp", g.position, 0.3)
	_zaehle("niederhalten")
	return true


## Zeitgeber am Gegner (aus Gegner._physics_process, nur wenn etwas läuft).
static func gegner_tick(g: Gegner, delta: float) -> void:
	g.betaeubt = maxf(0.0, g.betaeubt - delta)
	g.angehalten = maxf(0.0, g.angehalten - delta)
	for k: String in ["stun_sperre", "halt_sperre"]:
		if g.v2z.has(k):
			g.v2z[k] = float(g.v2z[k]) - delta
			if float(g.v2z[k]) <= 0.0:
				g.v2z.erase(k)
	if g.v2z.has("panzer_t"):
		g.v2z["panzer_t"] = float(g.v2z["panzer_t"]) - delta
		if float(g.v2z["panzer_t"]) <= 0.0:
			g.v2z.erase("panzer")
			g.v2z.erase("panzer_t")
	if g.v2z.has("ionen"):
		var ionen: Dictionary = g.v2z["ionen"]
		for wer: int in ionen.keys():
			ionen[wer] = float(ionen[wer]) - delta
			if float(ionen[wer]) <= 0.0:
				ionen.erase(wer)
		if ionen.is_empty():
			g.v2z.erase("ionen")
	g.queue_redraw()


## Kaliber: `g` ein Stück in Schussrichtung zurückwerfen – nie in oder über einen Wall, nie zurück in die Zone.
func stoss(g: Gegner, von: Vector2) -> bool:
	if g._auf_wall or g.wartet or g._angedockt >= 0.0 or g._sp_phase != 0:
		return false
	var weite := Werte.KALIBER_RUECKSTOSS * Werte.ZELLE * (Werte.KALIBER_GROSS if bool(g.daten.get("gross", false)) else 1.0)
	var richtung := (g.position - von).normalized()
	var start := g.position
	var start_zelle := karte.zelle_bei(start)
	var ziel := start
	for i in range(1, 5):
		var p := start + richtung * weite * (i / 4.0)
		var z := karte.zelle_bei(p)
		if not karte.in_karte(z) or not karte.ist_frei(z) or (z.x < Werte.ZONE_SPALTEN and start_zelle.x >= Werte.ZONE_SPALTEN):
			break
		if z != start_zelle and z.x != start_zelle.x and z.y != start_zelle.y \
				and not (karte.ist_frei(Vector2i(z.x, start_zelle.y)) and karte.ist_frei(Vector2i(start_zelle.x, z.y))):
			break   # nicht schräg zwischen zwei Mauerecken hindurch
		ziel = p
	if ziel == start:
		return false
	g.position = ziel
	if karte.zelle_bei(ziel) != start_zelle:
		g.plane_neu()
	blitz("ruck", start, 0.25, ziel)
	_zaehle("kaliber_stoss")
	return true


## Rückstoßdüse am Boden: jeder Schuss schiebt den Schützen vom Ziel weg (nur auf freie Felder, nie in die Zone).
func rueckstoss_selbst(e: Einheit, vom_ziel: Vector2) -> bool:
	var richtung := (e.position - vom_ziel).normalized()
	var neu := e.position + richtung * Werte.RUECKSTOSS_BODEN * Werte.ZELLE
	for p: Vector2 in [e.position.lerp(neu, 0.5), neu]:
		var z := karte.zelle_bei(p)
		if not karte.in_karte(z) or not karte.ist_frei(z) or z.x < Werte.ZONE_SPALTEN:
			return false
	blitz("ruck", e.position, 0.2, neu)
	e.position = neu
	e._punkte.clear()
	e._plan_in = 0.0
	_zaehle("rueckstoss")
	return true


## Rhythmus + Zielmarkierung: das zweitstärkste Ziel für den zweiten Schuss (sonst wieder das erste).
func zweitstaerkster(erstes: Gegner) -> Gegner:
	var bester: Gegner = null
	for g: Gegner in spiel.gegner:
		if g == erstes or g._tot or spiel._geschuetzt(g):
			continue
		if bester == null or g.leben > bester.leben:
			bester = g
	return bester if bester != null else erstes


## Laserstrahl hat keine einzelnen Schüsse: je Pause des Schützen zählt ein „Angriff“.
func laser_angriff(e: Einheit, ziel: Gegner, schaden: float) -> void:
	e.angriff_nr += 1
	beginne(e, e.wahl2 == "spaeher" and e.angriff_nr % Werte.SPAEHER_JEDER == 0)
	if e.wahl2 == "rhythmus" and e.angriff_nr % Werte.RHYTHMUS_JEDER == 0:
		blitz("doppel", ziel.position, 0.35)
		_zaehle("rhythmus")
		ziel.nimm_schaden(schaden)   # Überlade-Tick (zählt als Treffer)
	else:
		nach_treffer(ziel)
	beende()


# ------------------------------------------------------------------ Verbund

static func ist_verbund(wahl2: String) -> bool:
	return wahl2 in ["feuerleitung", "spaeher_turm", "plasmaleitung"]


static func verbund_arten(wahl2: String) -> Array[String]:
	return Werte.VERBUND_SPAEHER if wahl2 == "spaeher_turm" else Werte.VERBUND_SCHIESSEND


## Der Turm, mit dem `e` gerade im Verbund steht (KEINE = keiner). Aus einer Stellung: der nächste passende, aktive
## Formturm höchstens VERBUND_FELDER entfernt (auch schräg). Als Besatzung: der besetzte Turm.
func verbund_turm(e: Einheit) -> Vector2i:
	if not ist_verbund(e.wahl2):
		return Karte.KEINE
	var arten := verbund_arten(e.wahl2)
	if e.im_turm():
		return e.posten_zelle if str(karte.turm_art.get(e.posten_zelle, "")) in arten and karte.turm_aktiv(e.posten_zelle) else Karte.KEINE
	if not e.in_stellung() or e.im_nest():
		return Karte.KEINE
	return naechster_turm(e.posten_zelle, arten)


func naechster_turm(von: Vector2i, arten: Array[String]) -> Vector2i:
	var bester := Karte.KEINE
	var beste := INF
	var r := Werte.VERBUND_FELDER
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var z := von + Vector2i(dx, dy)
			if karte.ausbau.get(z, Karte.FREI) != Karte.TURM or not str(karte.turm_art.get(z, "")) in arten or not karte.turm_aktiv(z):
				continue
			var d := float(dx * dx + dy * dy)
			if d < beste:
				beste = d
				bester = z
	return bester


## Alle Truppen, die gerade im Verbund mit dem Turm `z` stehen (Reihenfolge wie spiel.einheiten).
func partner(z: Vector2i, wahl2: String = "") -> Array:
	var aus: Array = []
	for e: Einheit in spiel.einheiten:
		if is_instance_valid(e) and ist_verbund(e.wahl2) and (wahl2 == "" or e.wahl2 == wahl2) and verbund_turm(e) == z:
			aus.append(e)
	return aus


## Feuerleitung: Der Turm schießt schneller.
func takt(z: Vector2i) -> float:
	return Werte.FEUERLEITUNG_TAKT if not partner(z, "feuerleitung").is_empty() else 1.0


func _gueltig(g: Variant) -> bool:
	return g != null and is_instance_valid(g) and g is Gegner and not (g as Gegner)._tot and not (g as Gegner).is_queued_for_deletion() and not spiel._geschuetzt(g)


## Das Ziel, das der Turm von einem Partner übernimmt: {"g": Gegner, "fern": bool, "weite": Pixel, "e": Einheit} oder {}.
## Späher für den Turm: auch außerhalb der Turmreichweite und -sicht (der Schütze sieht es). Feuerleitung: nur, was der
## Turm selbst erreicht.
func turm_ziel(z: Vector2i, von: Vector2, weite: float) -> Dictionary:
	for e: Einheit in partner(z, "spaeher_turm"):
		var g: Variant = e.visier
		if _gueltig(g):
			var eigene := e.reichweite_jetzt() * Werte.ZELLE
			var fern: bool = von.distance_to((g as Gegner).position) > weite or not karte.sicht_von_wall(z, von, (g as Gegner).position)
			_zaehle("turm_uebernimmt")
			return {"g": g, "fern": fern, "weite": maxf(weite, eigene), "e": e}
	for e: Einheit in partner(z, "feuerleitung"):
		var g: Variant = e.visier
		if _gueltig(g) and von.distance_to((g as Gegner).position) <= weite and karte.sicht_von_wall(z, von, (g as Gegner).position):
			_zaehle("turm_uebernimmt")
			return {"g": g, "fern": false, "weite": weite, "e": e}
	return {}


## Späher für den Turm am Funkturm: dessen Feuerbonus auch für jede Stellung im Sichtfeld des Scharfschützen.
func funk_zusatz(stellung: Vector2i) -> float:
	var bester := 1.0
	if stellung == Karte.KEINE:
		return bester
	var ort := karte.mitte(stellung)
	for e: Einheit in spiel.einheiten:
		if not is_instance_valid(e) or e.wahl2 != "spaeher_turm":
			continue
		var t := verbund_turm(e)
		if t == Karte.KEINE or str(karte.turm_art.get(t, "")) != "funk":
			continue
		if e.position.distance_to(ort) <= e.reichweite_jetzt() * Werte.ZELLE and karte.sicht_von_wall(e.posten_zelle, e.position, ort):
			bester = minf(bester, float(karte.turm_wert(t, "feuer_faktor")))
	return bester


# ------------------------------------------------------------------ Plasmaleitung: Pfützen

func _leiter(z: Vector2i) -> Einheit:
	var p := partner(z, "plasmaleitung")
	return p[0] if not p.is_empty() else null


## Ein Treffer des Turms `z` bei `ort` mit `schaden`: Pfütze, falls ein Plasmawerfer mit Plasmaleitung dazugehört.
func turm_treffer(z: Vector2i, art: String, ort: Vector2, schaden: float) -> void:
	var e := _leiter(z)
	if e != null:
		_lege_pfuetze(z, art, ort, schaden, e)


## Lanzenturm: eine Linie aus Pfützen entlang des Strahls (ohne Überlappung).
func lanzen_linie(z: Vector2i, von: Vector2, ende: Vector2, schaden: float) -> void:
	var e := _leiter(z)
	if e == null:
		return
	var richtung := (ende - von).normalized()
	var weit := von.distance_to(ende)
	var d := float(Werte.ZELLE)
	while d <= weit:
		var p := von + richtung * d
		if karte.in_karte(karte.zelle_bei(p)) and (spiel.endkampf or karte.zelle_bei(p).x >= Werte.ZONE_SPALTEN):
			_lege_pfuetze(z, "lanze", p, schaden, e)
		d += Werte.PFUETZE_ABSTAND * Werte.ZELLE


func _lege_pfuetze(z: Vector2i, art: String, ort: Vector2, schaden: float, e: Einheit) -> void:
	# Der Frostturm trifft ohne Schaden: seine Pfütze rechnet mit dem Schuss des Plasmawerfers
	var grund := schaden if schaden > 0.0 else float(e.daten["schaden"])
	pfuetzen.append({"ort": ort, "rest": Werte.PFUETZE_SEK, "dps": grund * Werte.PFUETZE_ANTEIL, "bremse": art == "frost",
		"quelle": "turm:" + art, "turm": z, "tempo": float(karte.turm_wert(z, "bremse_tempo", 1.0))})
	_zaehle("pfuetze")


func _pfuetzen_wirken(delta: float) -> void:
	if pfuetzen.is_empty():
		return
	var radius := Werte.PFUETZE_RADIUS * Werte.ZELLE
	for p: Dictionary in pfuetzen:
		p["rest"] = float(p["rest"]) - delta
		spiel.schadensquelle = str(p["quelle"])
		spiel.schadensobjekt = p["turm"]
		spiel.schuetze = null
		spiel.schuss_herkunft = Vector2.INF   # von unten: kein Frontschild
		for g: Gegner in spiel.gegner.duplicate():
			if not is_instance_valid(g) or g._tot or spiel._geschuetzt(g) or (p["ort"] as Vector2).distance_to(g.position) > radius:
				continue
			if bool(p["bremse"]):
				if g.gefroren <= 0.0:
					g.frost_tempo = float(p["tempo"])
				else:
					g.frost_tempo = minf(g.frost_tempo, float(p["tempo"]))
				g.gefroren = maxf(g.gefroren, Werte.PFUETZE_BREMS_SEK)
			g.nimm_schaden(float(p["dps"]) * delta, true)
			_zaehle("pfuetzen_schaden", float(p["dps"]) * delta)
	spiel.schadensobjekt = Karte.KEINE
	pfuetzen = pfuetzen.filter(func(p: Dictionary) -> bool: return float(p["rest"]) > 0.0)


# ------------------------------------------------------------------ Besatzung

## Geschütz-, Frost- oder Lanzenturm auf `z`?
func turm_besetzbar(z: Vector2i) -> bool:
	return karte.ausbau.get(z, Karte.FREI) == Karte.TURM and str(karte.turm_art.get(z, "")) in Werte.BESATZUNG_TUERME


## Türme, die der Fabrik `f` per Pfeil zugewiesen sind (nur die, die noch stehen).
func zugewiesene_tuerme(f: Vector2i) -> Array:
	var aus: Array = []
	for z in spiel.fabriken.get(f, {}).get("tuerme", []):
		if turm_besetzbar(z):
			aus.append(z)
	return aus


## Welcher Fabrik gehört der Platz im Turm? (KEINE = frei)
func turm_reserviert(z: Vector2i) -> Vector2i:
	for f: Vector2i in spiel.fabriken:
		if (spiel.fabriken[f].get("tuerme", []) as Array).has(z):
			return f
	return Karte.KEINE


## Gelber Pfeil von einer Besatzungs-Fabrik auf einen Turm: zuweisen bzw. wieder lösen. true = etwas geändert.
func schalte_turm(f: Vector2i, z: Vector2i) -> bool:
	if not spiel.fabriken.has(f) or str(spiel.fabriken[f].get("faehigkeit", "")) != "besatzung" or karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
		return false
	var liste: Array = spiel.fabriken[f].get("tuerme", [])
	if liste.has(z):
		liste.erase(z)
		var drin: Variant = tuerme.get(z)
		if drin != null and is_instance_valid(drin):
			drin.posten_verloren()   # Pfeil gelöst: sie steigt aus
		tuerme.erase(z)
	else:
		if not turm_besetzbar(z):
			spiel.melde(tr("%s hat keinen Platz für eine Truppe – besetzbar sind Geschütz-, Frost- und Lanzenturm.") % tr(str(Werte.TURMARTEN.get(karte.turm_art.get(z, ""), {}).get("name", "Dieser Turm"))), 4.0)
			return false
		var andere := turm_reserviert(z)
		if andere != Karte.KEINE:
			spiel.melde(tr("Dieser Turm ist schon besetzt – erst den Pfeil der anderen Fabrik lösen."), 4.0)
			return false
		liste.append(z)
	spiel.fabriken[f]["tuerme"] = liste
	spiel.melde(tr("Türme dieser Fabrik: %d besetzt") % zugewiesene_tuerme(f).size(), 3.0)
	karte.queue_redraw()
	return true


func _inhaber(z: Vector2i) -> Einheit:
	if not tuerme.has(z):
		return null
	var e: Variant = tuerme[z]
	# 30.11.: nicht vorher auf != null prüfen – ein gelöschtes Objekt zählt dabei wie null, und die Rückgabe bräche ab
	if not is_instance_valid(e) or (e as Einheit).is_queued_for_deletion() or (e as Einheit).posten_zelle != z:
		tuerme.erase(z)
		return null
	return e


## Freier Turm-Platz, den `e` als Besatzung erreichen kann: {"wall": Zelle, "weg": Weg} oder {}.
func turm_platz(e: Einheit) -> Dictionary:
	var bester := {}
	var beste := 1 << 30
	for z: Vector2i in zugewiesene_tuerme(e.fabrik_zelle):
		var wer := _inhaber(z)
		if wer != null and wer != e:
			continue
		var weg: Array[Vector2i] = karte._weg_auf_wall(karte.zelle_bei(e.position), z)
		if not weg.is_empty() and weg.size() < beste:
			beste = weg.size()
			bester = {"wall": z, "weg": weg}
	return bester


func belege_turm(z: Vector2i, e: Einheit) -> void:
	tuerme[z] = e


func verlasse_turm(z: Vector2i, e: Einheit) -> void:
	if tuerme.get(z) == e:
		tuerme.erase(z)


## Reichweite (Pixel) der Besatzung: die des Turms, mit den Stellungs-Boni ihrer Karte (Lafette, Lange Düse).
## Späher für den Turm behält seine eigene, wenn sie weiter ist.
func besatzung_weite(e: Einheit) -> float:
	var felder := float(karte.turm_wert(e.posten_zelle, "reichweite"))
	match e.wahl2:
		"lafette":
			felder += Werte.LAFETTE_REICHWEITE
		"rueckstoss":
			felder += Werte.RUECKSTOSS_STELLUNG
		"spaeher_turm":
			felder = maxf(felder, float(e.daten["reichweite"]) + karte.posten_bonus(e.posten_zelle, e.daten))
	return felder * Werte.ZELLE
