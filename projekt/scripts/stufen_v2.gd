class_name StufenV2
extends Node
## Stufen v2 (Proof of Concept): Wirkungen der Stufe-2-Wahlen, Verbund mit Formtürmen und die Stufe-3-Wahl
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
	turm_zaehler.clear()
	turm_sf.clear()
	turm_ziele.clear()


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


## Wer von den Trägern dieses Treffers die Karte hat (Karussell: bis zu zwei) – null = keiner.
func _angreifer_mit(karte_name: String) -> Einheit:
	for e: Variant in [angriff.get("e")] + angriff.get("weitere", []):
		if e != null and is_instance_valid(e) and (e as Einheit).wahl2 == karte_name:
			return e
	return null


## Faktor auf den Schaden an `g` (Gegner.nimm_schaden, nach der Panzerung).
func faktor(g: Gegner) -> float:
	var f := 1.0
	var e := _angreifer()
	var ich := int(angriff.get("ich", e.get_instance_id())) if e != null else ion_ausnahme   # "ich": Karussell – der PliPlop, nicht die Truppe
	var ionen: Dictionary = g.v2z.get("ionen", {})
	for wer: int in ionen:
		if wer != ich:
			f *= Werte.IONEN_FAKTOR   # einmal – mehrere verlängern nur
			_zaehle("ionen_bonus")
			break
	if e == null:
		return f
	var turm_art := str(angriff.get("art", ""))   # Treffer eines besetzten Turms ("" = die Truppe selbst)
	# Feuerleitung im Frostturm – Gebremste nehmen mehr von Stellungen in der Nähe
	if turm_art == "" and e.in_stellung() and (g.gefroren > 0.0 or g.gebremst > 0.0 or g.eingefroren > 0.0) \
			and _leitturm(e.posten_zelle, "feuerleitung", "frost") != Karte.KEINE:
		f *= Werte.FEUERLEITUNG_FROST
		_zaehle("feuerleitung_frost")
	if angriff.has("sf"):   # Karussell: eigener Zähler, mehrere Karten
		if _angreifer_mit("sperrfeuer") != null and int(angriff["sf"][0]) == g.get_instance_id():
			f *= 1.0 + minf(Werte.SPERRFEUER_HOECHST, Werte.SPERRFEUER_JE * int(angriff["sf"][1]))
		return f
	match e.wahl2:
		"sperrfeuer":
			if turm_art != "lanze" and e.sf_ziel == g.get_instance_id():   # Lanze: eigener Zähler (lanze_sperrfeuer)
				f *= 1.0 + minf(Werte.SPERRFEUER_HOECHST, Werte.SPERRFEUER_JE * e.sf_n)
		"feuerleitung":
			if turm_art == "" and (g.gefroren > 0.0 or g.gebremst > 0.0 or g.eingefroren > 0.0):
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
	if g._tot:
		return
	for e: Variant in [angriff.get("e")] + angriff.get("weitere", []):
		if e != null and is_instance_valid(e):
			_karte_trifft(e, g)


func _karte_trifft(e: Einheit, g: Gegner) -> void:
	match e.wahl2:
		"panzerknacker":
			if float(g.daten.get("panzerung", 0.0)) > 0.0:
				g.v2z["panzer"] = minf(Werte.PANZERKNACKER_HOECHST, float(g.v2z.get("panzer", 0.0)) + Werte.PANZERKNACKER_JE)
				g.v2z["panzer_t"] = Werte.PANZERKNACKER_SEK
				g.queue_redraw()
				_zaehle("panzerknacker")
		"sperrfeuer":
			if str(angriff.get("art", "")) == "lanze":
				pass   # Lanzenturm zählt Strahlen auf das Hauptziel (lanze_sperrfeuer)
			elif angriff.has("sf"):
				var sf: Array = angriff["sf"]
				sf[1] = int(sf[1]) + 1 if int(sf[0]) == g.get_instance_id() else 1
				sf[0] = g.get_instance_id()
				_zaehle("sperrfeuer")
			elif e.sf_ziel == g.get_instance_id():
				e.sf_n += 1
				_zaehle("sperrfeuer")
			else:
				e.sf_ziel = g.get_instance_id()
				e.sf_n = 1
		"lafette":
			if e.auf_wall():
				halte(g)
		"kaliber":
			if angriff.has("turm"):
				# vom Turm aus – derselbe Gegner höchstens alle BESATZUNG_KALIBER_SPERRE Sekunden
				if float(g.v2z.get("kaliber_sperre", 0.0)) <= 0.0 and stoss(g, karte.mitte(angriff["turm"])):
					g.v2z["kaliber_sperre"] = Werte.BESATZUNG_KALIBER_SPERRE
			else:
				stoss(g, e.position)
		"spaeher":
			if bool(angriff.get("stun", false)):
				betaeube(g)
		"ionisierung":
			if not g.v2z.has("ionen"):
				g.v2z["ionen"] = {}
			g.v2z["ionen"][int(angriff.get("ich", e.get_instance_id()))] = Werte.IONEN_SEK
			g.queue_redraw()
			_zaehle("ionisierung")


## Späher: betäubt – derselbe Gegner höchstens einmal je SPAEHER_SPERRE_SEK, große nur halb so lang.
func betaeube(g: Gegner) -> bool:
	if float(g.v2z.get("stun_sperre", 0.0)) > 0.0:
		_zaehle("betaeubung_gesperrt")
		return false
	var dauer := Werte.SPAEHER_BETAEUBUNG_SEK * (Werte.SPAEHER_GROSS if bool(g.daten.get("gross", false)) else 1.0)
	g.betaeubt = maxf(g.betaeubt, spiel.turm_pfade.stillstand(g, dauer))
	g.v2z["stun_sperre"] = Werte.SPAEHER_SPERRE_SEK
	g.queue_redraw()
	_zaehle("betaeubung")
	return true


## Lafette: Niederhalten – er bleibt kurz stehen (kämpft weiter).
func halte(g: Gegner) -> bool:
	if float(g.v2z.get("halt_sperre", 0.0)) > 0.0:
		return false
	g.angehalten = maxf(g.angehalten, spiel.turm_pfade.stillstand(g, Werte.LAFETTE_HALT_SEK))
	g.v2z["halt_sperre"] = Werte.LAFETTE_SPERRE_SEK
	blitz("stopp", g.position, 0.3)
	_zaehle("niederhalten")
	return true


## Zeitgeber am Gegner (aus Gegner._physics_process, nur wenn etwas läuft).
static func gegner_tick(g: Gegner, delta: float) -> void:
	g.betaeubt = maxf(0.0, g.betaeubt - delta)
	g.angehalten = maxf(0.0, g.angehalten - delta)
	for k: String in ["stun_sperre", "halt_sperre", "kaliber_sperre", "sf_puls_t"]:   # Kaliber vom Turm, Sperrfeuer am Frostturm
		if g.v2z.has(k):
			g.v2z[k] = float(g.v2z[k]) - delta
			if float(g.v2z[k]) <= 0.0:
				g.v2z.erase(k)
				if k == "sf_puls_t":
					g.v2z.erase("sf_puls")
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
	var weite := Werte.KALIBER_RUECKSTOSS * Werte.ZELLE * (Werte.KALIBER_GROSS if bool(g.daten.get("gross", false)) else 1.0) * (Werte.ELITE_BOSS_CC if g.boss else 1.0)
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


## Rückstoßdüse an der Fabrik `f` gekauft: ihre Truppen räumen Stellungen und Türme, die Pfeile der Fabrik fallen weg.
func rueckstoss_gekauft(f: Vector2i) -> void:
	for z: Vector2i in zugewiesene_tuerme(f):
		tuerme.erase(z)
	spiel.fabriken[f]["tuerme"] = []
	spiel.fabriken[f]["stellungen"] = []
	for e: Variant in spiel.fabriken[f]["einheiten"]:
		if not is_instance_valid(e) or (e as Einheit).posten_zelle == Karte.KEINE:
			continue
		if karte.posten.get((e as Einheit).posten_zelle) == e:
			karte.posten.erase((e as Einheit).posten_zelle)
		(e as Einheit).posten_verloren()
	karte.queue_redraw()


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
	# Vorgabe Paul: „nicht die ganze Map“ – die Linie reicht nur bis kurz hinter den letzten getroffenen Gegner und liegt nur
	# auf begehbaren Feldern (nicht auf Wällen, Bauten oder hinter der Mauer im Leeren)
	var bis := 0.0
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g) or g._tot:
			continue
		var t := (g.position - von).dot(richtung)
		if t > 0.0 and t <= weit and (von + richtung * t).distance_to(g.position) <= Werte.ZELLE * 0.7:
			bis = maxf(bis, t)
	weit = minf(weit, bis + Werte.ZELLE * 0.6)
	var d := float(Werte.ZELLE)
	while d <= weit:
		var p := von + richtung * d
		var c := karte.zelle_bei(p)
		if karte.in_karte(c) and karte.ist_begehbar(c) and not karte.feld.has(c) and (spiel.endkampf or c.x >= Werte.ZONE_SPALTEN):
			_lege_pfuetze(z, "lanze", p, schaden, e)
		d += Werte.PFUETZE_ABSTAND * Werte.ZELLE


func _lege_pfuetze(z: Vector2i, art: String, ort: Vector2, schaden: float, e: Einheit, gross: bool = false) -> void:
	# Der Frostturm trifft ohne Schaden: seine Pfütze rechnet mit dem Schuss des Plasmawerfers
	var grund := schaden if schaden > 0.0 else float(e.daten["schaden"])
	var drin := gross or e.im_turm() and Werte.stufen_aktiv()   # Plasmaleitung im Turm – größere, längere Pfützen
	pfuetzen.append({"ort": ort, "rest": Werte.BESATZUNG_PFUETZE_SEK if drin else Werte.PFUETZE_SEK, "dps": grund * Werte.PFUETZE_ANTEIL, "bremse": art == "frost",
		"quelle": "turm:" + art, "turm": z, "tempo": float(karte.turm_wert(z, "bremse_tempo", 1.0)),
		"radius": Werte.BESATZUNG_PFUETZE_RADIUS if drin else Werte.PFUETZE_RADIUS})
	_zaehle("pfuetze")


func _pfuetzen_wirken(delta: float) -> void:
	if pfuetzen.is_empty():
		return
	for p: Dictionary in pfuetzen:
		var radius := float(p.get("radius", Werte.PFUETZE_RADIUS)) * Werte.ZELLE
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
	# nicht vorher auf != null prüfen – ein gelöschtes Objekt zählt dabei wie null, und die Rückgabe bräche ab
	if not is_instance_valid(e) or (e as Einheit).is_queued_for_deletion() or (e as Einheit).posten_zelle != z:
		tuerme.erase(z)
		return null
	return e


## Freier Turm-Platz, den `e` als Besatzung erreichen kann: {"wall": Zelle, "weg": Weg} oder {}.
func turm_platz(e: Einheit) -> Dictionary:
	var bester := {}
	if e.ohne_stellung():
		return bester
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


## Reichweite (Pixel) des besetzten Turms – seit 06.12. schießt nur noch der Turm (turm_mod).
func besatzung_weite(e: Einheit) -> float:
	var m := turm_mod(e.posten_zelle)
	var felder := float(karte.turm_wert(e.posten_zelle, "reichweite"))
	if not m.is_empty():
		felder = maxf(felder + float(m["reichweite"]), float(m["weite_min"]))
	return felder * Werte.ZELLE


# ------------------------------------------------------------------ 06.12. Besatzung: Wirkungen gehen auf den Turm über
# Paul (Patch-Liste P2): Die Truppe im Turm feuert nicht selbst. Ihr Turm bekommt A (Truppenart), B (Stufe-2-Karte, für
# den Turmtyp übersetzt) und C (Grundpaket). Die Karten-Wirkungen laufen über denselben Treffer-Kontext wie bei der
# Truppe (`beginne(e)` → faktor/nach_treffer); für den Frostturm, der keinen Schaden macht, wirkt `puls_wirkung`.

var turm_zaehler := {}   # Turm-Zelle -> Angriffe seit Besatzung (Rhythmus, Späher)
var turm_sf := {}        # Lanzenturm mit Sperrfeuer: Turm-Zelle -> [Gegner-ID, Strahlen in Folge]


## Die Truppe, die gerade im Turm `z` sitzt (nicht nur unterwegs dorthin) – sonst null.
func besatzung(z: Vector2i) -> Einheit:
	var e := _inhaber(z)
	return e if e != null and e.im_turm() else null


## Truppenart einer Einheit aus ihrer Stufe-2-Karte ("" = keine Karte).
static func truppe_von(e: Einheit) -> String:
	for t: String in Werte.STUFE_2_WAHL:
		if (Werte.STUFE_2_WAHL[t] as Dictionary).has(e.wahl2):
			return t
	return ""


## Modifikatoren des Turms `z` durch seine Besatzung ({} = keine). Schlüssel:
##   e, art, truppe, wahl2 · schaden (×) · pause (×) · reichweite (+Felder) · weite_min (Felder, Späher für den Turm)
##   splash (Felder, Plasmawerfer am Geschütz) · breite (Felder, Plasmawerfer an der Lanze, 0 = Turmwert)
##   frostbrand (Schaden je Puls) · bremse_sek (×) · bremse_tempo (<0 = Turmwert) · farbe (Schussfarbe der Truppe)
func turm_mod(z: Vector2i) -> Dictionary:
	if not Werte.stufen_aktiv():
		return {}
	var e := besatzung(z)
	if e == null:
		return {}
	var art := str(karte.turm_art.get(z, ""))
	var frost := art == "frost"
	var m := {"e": e, "art": art, "truppe": truppe_von(e), "wahl2": e.wahl2, "schaden": Werte.BESATZUNG_SCHADEN, "pause": 1.0,
		"reichweite": 0.0, "weite_min": 0.0, "splash": 0.0, "breite": 0.0, "frostbrand": 0.0,
		"bremse_sek": Werte.BESATZUNG_SCHADEN if frost else 1.0, "bremse_tempo": -1.0, "farbe": Color(e.daten.get("schussfarbe", "7fe0ff"))}
	for teil: Dictionary in [eigenart(str(m["truppe"]), art, int(karte.turm_stufe.get(z, 1))), karte_mod(z, e, art)]:
		for key: String in teil:
			match key:
				"schaden", "pause", "bremse_sek":
					m[key] = float(m[key]) * float(teil[key])
				"reichweite":
					m[key] = float(m[key]) + float(teil[key])
				_:
					m[key] = teil[key]
	return m


## A – Grundprägung der Truppenart an einem Turm der Art `art` (Faktoren auf schaden/pause/bremse_sek, Zuschlag reichweite,
## sonst Werte). Auch fürs Karussell des PliPlop (Spalte Geschützturm).
static func eigenart(truppe: String, art: String, stufe: int = 1) -> Dictionary:
	match truppe:
		"technogunner":
			return {"pause": 1.0 / Werte.BESATZUNG_TECHNO_TAKT}
		"scharfschuetze":
			return {"reichweite": Werte.BESATZUNG_SCHARF_FROST if art == "frost" else Werte.BESATZUNG_SCHARF_REICHWEITE}
		"plasmawerfer":
			match art:
				"geschuetz":
					return {"splash": Werte.BESATZUNG_PLASMA_RADIUS}
				"lanze":
					return {"breite": Werte.BESATZUNG_PLASMA_BREITE}
				"frost":
					return {"frostbrand": Werte.FROSTBRAND_SCHADEN[clampi(stufe, 1, Werte.FROSTBRAND_SCHADEN.size()) - 1] * Werte.BESATZUNG_SCHADEN}
	return {}


## B – Stufe-2-Karte der Truppe `e` am Turm `z` (Wirkungen am Ziel kommen über nach_treffer bzw. puls_wirkung).
func karte_mod(z: Vector2i, e: Einheit, art: String) -> Dictionary:
	var frost := art == "frost"
	match e.wahl2:
		"lafette":
			return {"reichweite": Werte.LAFETTE_REICHWEITE}
		"spaeher":
			return {"reichweite": Werte.SPAEHER_REICHWEITE}
		"spaeher_turm":
			return {"reichweite": Werte.BESATZUNG_SPAEHER_TURM_FROST} if frost \
				else {"weite_min": float(e.daten["reichweite"]) + karte.posten_bonus(z, e.daten)}
		"kaliber":
			return {} if frost else {"schaden": Werte.KALIBER_SCHADEN}
		"ueberladung":
			return {"pause": Werte.UEBERLADUNG_PAUSE, "bremse_tempo": Werte.BESATZUNG_UEBERLADUNG_FROST_TEMPO, "bremse_sek": Werte.BESATZUNG_UEBERLADUNG_FROST_SEK} if frost \
				else {"pause": Werte.UEBERLADUNG_PAUSE, "schaden": Werte.UEBERLADUNG_SCHADEN}
	return {}


## Ein Angriff des besetzten Turms `z`: zählt ihn und sagt, ob er betäubt (Späher, jeder 5.) bzw. doppelt auslöst
## (Rhythmus, jeder 4.). {"stun": bool, "doppelt": bool}
func turm_angriff(z: Vector2i, m: Dictionary) -> Dictionary:
	var n := int(turm_zaehler.get(z, 0)) + 1
	turm_zaehler[z] = n
	var karten: Array = m.get("karten", [str(m["wahl2"])])   # MG-Nest mit zweitem Platz: bis zu zwei
	var aus := {"stun": karten.has("spaeher") and n % Werte.SPAEHER_JEDER == 0,
		"doppelt": karten.has("rhythmus") and n % Werte.RHYTHMUS_JEDER == 0}
	_zaehle("besatzung_turmangriff")
	if bool(aus["doppelt"]):
		blitz("doppel", karte.mitte(z) + Vector2(0, -14), 0.35)
		_zaehle("rhythmus")
	return aus


## Treffer des besetzten Turms beginnen: die Karte der Besatzung wirkt, als träfe sie selbst.
func beginne_turm(z: Vector2i, m: Dictionary, stun: bool) -> void:
	angriff = {"e": m["e"], "stun": stun, "turm": z, "art": str(m["art"])}


## Treffer eines MG-Nests (Sonde 7) beginnen – die Stufe-2-Karte der Besatzung wirkt auf die
## Nest-Schüsse wie beim Geschützturm (Kaliber wirft vom Nest aus zurück, mit Sperre). Art "mg": keine Turm-Sonderfälle.
## Zweiter Platz: ein Schuss trägt die Karten beider, dieselbe Karte nur einmal; gezählt wird je Nest wie beim Karussell.
func beginne_nest(z: Vector2i, es: Array[Einheit], stun: bool) -> void:
	angriff = {"e": es[0], "stun": stun, "turm": z, "art": "mg"}
	if es.size() > 1:
		if not nest_sf.has(z):
			nest_sf[z] = [0, 0]
		angriff.merge({"sf": nest_sf[z], "ich": -1 - z.x - z.y * 1000, "weitere": es.slice(1) if es[1].wahl2 != es[0].wahl2 else []})


var nest_sf: Dictionary = {}   # MG-Nest mit zwei Truppen -> [Ziel, Treffer] für die Karte Sperrfeuer


## Lanzenturm mit Sperrfeuer: Bonus, wenn der Strahl dasselbe Hauptziel erneut trifft (1.0 = keiner).
func lanze_sperrfeuer(z: Vector2i, ziel: Gegner) -> float:
	var alt: Array = turm_sf.get(z, [0, 0])
	var n := 1
	if int(alt[0]) == ziel.get_instance_id():
		n = int(alt[1]) + 1
	turm_sf[z] = [ziel.get_instance_id(), n]
	if n > 1:
		_zaehle("sperrfeuer")
	return 1.0 + minf(Werte.BESATZUNG_SPERRFEUER_LANZE_HOECHST, Werte.BESATZUNG_SPERRFEUER_LANZE_JE * float(n - 1))


## Frostturm mit Besatzung: was ein Puls an `g` zusätzlich tut (er macht keinen Schaden, also kein nach_treffer).
## Gibt das Bremstempo zurück, das für `g` gilt (`tempo` = Turmwert bzw. Überladung).
func puls_wirkung(z: Vector2i, m: Dictionary, g: Gegner, tempo: float, stun: bool) -> float:
	var e: Einheit = m["e"]
	match str(m["wahl2"]):
		"panzerknacker":
			if float(g.daten.get("panzerung", 0.0)) > 0.0:
				g.v2z["panzer"] = minf(Werte.PANZERKNACKER_HOECHST, float(g.v2z.get("panzer", 0.0)) + Werte.PANZERKNACKER_JE)
				g.v2z["panzer_t"] = Werte.PANZERKNACKER_SEK
				_zaehle("panzerknacker")
		"sperrfeuer":
			var n := int(g.v2z.get("sf_puls", 0)) + 1
			g.v2z["sf_puls"] = n
			g.v2z["sf_puls_t"] = Werte.BESATZUNG_SPERRFEUER_FROST_SEK
			if n > 1:
				_zaehle("sperrfeuer")
			tempo = maxf(0.05, tempo - minf(Werte.BESATZUNG_SPERRFEUER_FROST_HOECHST, Werte.BESATZUNG_SPERRFEUER_FROST_JE * float(n - 1)))
		"spaeher":
			if stun:
				betaeube(g)
		"ionisierung":
			if not g.v2z.has("ionen"):
				g.v2z["ionen"] = {}
			g.v2z["ionen"][e.get_instance_id()] = Werte.IONEN_SEK
			_zaehle("ionisierung")
	g.queue_redraw()
	return tempo


## Feuerleitung im Turm (verstärkt): das Ziel dieses Turms für eine Stellung bei `stellung` – die Stellung schießt
## darauf, wenn sie es erreicht und sieht. null = keins.
var turm_ziele := {}   # besetzter Turm -> Gegner, auf den er zuletzt geschossen hat

func leitziel(stellung: Vector2i, von: Vector2, weite: float) -> Gegner:
	var t := _leitturm(stellung, "feuerleitung")
	if t != Karte.KEINE and str(karte.turm_art.get(t, "")) == "frost":
		return null   # der Frostturm hat kein Ziel, er pulst
	if t == Karte.KEINE:
		return null
	var g: Variant = turm_ziele.get(t)
	if _gueltig(g) and von.distance_to((g as Gegner).position) <= weite and karte.sicht_von_wall(stellung, von, (g as Gegner).position):
		_zaehle("leitziel")
		return g
	return null


## Ein besetzter Turm mit dieser Karte höchstens BESATZUNG_LEIT_FELDER von der Stellung (KEINE = keiner).
func _leitturm(stellung: Vector2i, karte_name: String, nur_art: String = "") -> Vector2i:
	if stellung == Karte.KEINE:
		return Karte.KEINE
	if nur_art == "":
		for z: Vector2i in spiel.turmfeuer.karussell.plaetze:   # Projektor-Ring: der PliPlop trägt die Karte
			if maxi(absi(z.x - stellung.x), absi(z.y - stellung.y)) <= Werte.BESATZUNG_LEIT_FELDER and spiel.turmfeuer.karussell.hat_karte(z, karte_name):
				return z
	for z: Vector2i in tuerme.keys():
		var e := besatzung(z)
		if e != null and e.wahl2 == karte_name and karte.turm_aktiv(z) and (nur_art == "" or str(karte.turm_art.get(z, "")) == nur_art) \
				and maxi(absi(z.x - stellung.x), absi(z.y - stellung.y)) <= Werte.BESATZUNG_LEIT_FELDER:
			return z
	return Karte.KEINE


## Feuerleitung im Turm: Stellungen in der Nähe feuern schneller (Faktor auf die Pause, 1.0 = nichts).
func leit_takt(stellung: Vector2i) -> float:
	return 1.0 / Werte.FEUERLEITUNG_TAKT if _leitturm(stellung, "feuerleitung") != Karte.KEINE else 1.0


## Späher für den Turm im Turm: Stellungen in der Nähe sehen durch Rauch.
func peilt(stellung: Vector2i) -> bool:
	return Werte.stufen_aktiv() and _leitturm(stellung, "spaeher_turm") != Karte.KEINE


## Text fürs Turmmenü: welche Besatzung sitzt drin und was sie dem Turm gibt ([] = keine).
func turm_text(z: Vector2i) -> Array:
	var m := turm_mod(z)
	if m.is_empty():
		return []
	var art := str(m["art"])
	var truppe := str(m["truppe"])
	var name := str(Werte.STUFE_2_WAHL.get(truppe, {}).get(str(m["wahl2"]), {}).get("name", m["wahl2"]))
	var zeilen: Array = []
	zeilen.append(tr("Besatzung: %s · %s") % [tr(str(Werte.EINHEITEN.get(truppe, {}).get("name", truppe))), tr(name)])
	zeilen.append(tr("Truppe: %s") % tr(str(Werte.BESATZUNG_TRUPPE_TURM.get(truppe, {}).get(art, "–"))))
	var b: Array = Werte.BESATZUNG_KARTE_TURM.get(str(m["wahl2"]), {}).get(art, ["–", ""])
	zeilen.append(tr("%s (%s): %s") % [tr(name), tr(str(b[0])), tr(str(b[1]))])
	zeilen.append(tr("Grundpaket: +10 % Schaden, +15 % Leben gegen Drohnen") if art != "frost" else tr("Grundpaket: +10 % Bremsdauer, +15 % Leben gegen Drohnen"))
	return zeilen
