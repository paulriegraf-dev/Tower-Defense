class_name Karussell
extends Node2D
## Karussell des PliPlop – „Übernahme“: Holo-Reiter binden sich an Truppen in Stellungen, der PliPlop übernimmt deren
## Eigenart (Schicht A der Turm-Besatzung) und ab dem Projektor-Ring auch ihre Stufe-2-Karte (Schicht B, Geschützturm).
## Er schießt immer selbst, mit den Grundwerten seines Hauptpfads (turmfeuer._pliplop_turm).
##
## Bindung: je Reiter ein Platz an einer Stellung. Beim Wellenstart sind das die nächsten Stellungen im Umkreis – dieselben,
## die der angeklickte PliPlop in der Bauphase zeigt. Sitzt dort eine Truppe, gilt sie, bis sie fällt; danach wartet der
## Reiter auf den Nachrücker in derselben Stellung und sucht erst nach KARUSSELL_WARTEN_SEK eine andere besetzte.
## Kindknoten von main.gd (`spiel.turmfeuer.karussell`): zeichnet die Holo-Linien über den Figuren, vom Reiter zur Truppe.

const TRUPPEN: Array[String] = ["technogunner", "scharfschuetze", "plasmawerfer"]
const F_HOLO := Color("74b3bb")
const F_HOLO_HELL := Color("70d0da")
const TAKT := 0.3
const KAMPF := 1   # wie main.gd Phase.KAMPF

var tf: Turmfeuer
var spiel: Node
var karte: Karte
var plaetze: Dictionary = {}   # PliPlop -> Array[{"st": Stellung, "e": Einheit|null, "leer": Sekunden unbesetzt, "seit": ms der Bindung}]
var _sperrfeuer: Dictionary = {}   # PliPlop -> [Gegner-ID, Treffer in Folge] – getrennt vom Zähler der Truppe
var _schuss: Dictionary = {}       # PliPlop -> Schüsse (Späher, Rhythmus)
var _in := 0.0
var _linien := false


func richte_ein(t: Turmfeuer) -> void:
	tf = t
	spiel = t.spiel
	karte = t.karte


# ---------------------------------------------------------------- Bindung

## Einmal je Takt für alle PliPlops mit Reiter (turmfeuer.pp_takt).
func tick(delta: float) -> void:
	_in -= delta
	if _in > 0.0:
		return
	_in = maxf(0.0, _in + TAKT)
	for z: Vector2i in plaetze.keys():
		if not FigurIrrtuermer.ist_pliplop_auf(karte, z) or not tf.pp_werte(z).has("reiter"):
			loese(z)
	for z: Vector2i in karte.turm_art:
		if str(karte.turm_art[z]) != "pliplop" or karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
			continue
		var w := tf.pp_werte(z)
		if not w.has("reiter"):
			continue
		if tf.pp_rollt.has(z):
			loese(z)
		else:
			_pflege(z, int(w["reiter"]), float(w["kopie_weite"]))


func loese(z: Vector2i) -> void:
	plaetze.erase(z)
	tf.pp_reiter.erase(z)


func _pflege(z: Vector2i, zahl: int, weite: float) -> void:
	var kampf: bool = spiel.phase == KAMPF
	var alt: Array = plaetze.get(z, [])
	var neu: Array = []
	if kampf:
		for p: Dictionary in alt:
			if neu.size() < zahl and karte.ausbau.get(p["st"], Karte.FREI) == Karte.STELLUNG:
				p["leer"] = 0.0 if sitzt(p["st"]) != null else float(p["leer"]) + TAKT
				if float(p["leer"]) >= Werte.KARUSSELL_WARTEN_SEK:
					var andere := _stellungen(z, weite, neu + alt, true)
					if not andere.is_empty():
						p = _platz(andere[0])
				neu.append(p)
	while neu.size() < zahl:
		var frei := _stellungen(z, weite, neu, kampf)
		if frei.is_empty():
			frei = _stellungen(z, weite, neu, false)
		if frei.is_empty():
			break
		neu.append(_platz(frei[0]))
	for p: Dictionary in neu:
		var e := sitzt(p["st"])
		var vorher: Variant = p["e"]
		if not kampf:
			for q: Dictionary in alt:
				if q["st"] == p["st"]:
					vorher = q["e"]   # in der Bauphase werden die Plätze neu bestimmt: gleiche Bindung nicht neu ankündigen
					p["seit"] = q["seit"]
		if e != null and not (is_instance_valid(vorher) and vorher == e):
			p["seit"] = Time.get_ticks_msec()
			if kampf:
				spiel.effekte.welle(karte.mitte(p["st"]), Werte.ZELLE * 0.45, F_HOLO_HELL, "funk", 0.4)
		p["e"] = e
	plaetze[z] = neu
	tf.pp_reiter[z] = gebunden(z)


func _platz(st: Vector2i) -> Dictionary:
	return {"st": st, "e": null, "leer": 0.0, "seit": 0}


## Stellungen im Umkreis (Felder), die nächste zuerst; ohne die Plätze in `ausser`.
func _stellungen(z: Vector2i, weite: float, ausser: Array, besetzt: bool) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	for st: Vector2i in karte.ausbau:
		if karte.ausbau[st] == Karte.STELLUNG and Vector2(st - z).length() <= weite and (not besetzt or sitzt(st) != null) \
				and not ausser.any(func(p: Dictionary) -> bool: return p["st"] == st):
			aus.append(st)
	aus.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := (a - z).length_squared()
		var db := (b - z).length_squared()
		return da < db or (da == db and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	return aus


## Die Truppe, die in der Stellung sitzt (keine Helden, Klone oder Truppen auf dem Weg dorthin).
func sitzt(st: Vector2i) -> Einheit:
	var v: Variant = karte.posten.get(st)
	if not is_instance_valid(v) or not v is Einheit or v is Kommandant:
		return null
	var e: Einheit = v
	return e if e.in_stellung() and not e.klon and e.leben > 0.0 and not e.is_queued_for_deletion() and TRUPPEN.has(e.truppe_typ) else null


## Truppen, die jetzt gerade gelten (zwischen zwei Takten kann eine fallen).
func gebunden(z: Vector2i) -> Array:
	var aus: Array = []
	for p: Dictionary in plaetze.get(z, []):
		if is_instance_valid(p["e"]) and sitzt(p["st"]) == p["e"]:
			aus.append(p["e"])
	return aus


## Sekunden seit der Bindung des i-ten gebundenen Reiters (für die Bindungs-Animation).
func bindung_sek(z: Vector2i, e: Einheit) -> float:
	for p: Dictionary in plaetze.get(z, []):
		if is_instance_valid(p["e"]) and p["e"] == e:
			return (Time.get_ticks_msec() - int(p["seit"])) / 1000.0
	return 100.0


# ---------------------------------------------------------------- Wirkung

## Was der PliPlop gerade übernimmt ({} = nichts). Schlüssel wie StufenV2.turm_mod, dazu "es" (Träger je Karte, jede Karte
## einmal). Jede Eigenart zählt einmal.
func mod(z: Vector2i, werte: Dictionary) -> Dictionary:
	var es := gebunden(z)
	if es.is_empty():
		return {}
	var m := {"es": [], "schaden": 1.0, "pause": 1.0, "reichweite": 0.0, "weite_min": 0.0, "splash": 0.0,
		"farbe": Color(es[0].daten.get("schussfarbe", "7fe0ff"))}
	var arten: Array[String] = []
	var karten: Array[String] = []
	for e: Einheit in es:
		if not arten.has(e.truppe_typ):
			arten.append(e.truppe_typ)
			_dazu(m, StufenV2.eigenart(e.truppe_typ, "geschuetz"))
		if bool(werte.get("karte", false)) and Werte.stufen_aktiv() and e.wahl2 != "" and not karten.has(e.wahl2):
			karten.append(e.wahl2)
			(m["es"] as Array).append(e)
			_dazu(m, spiel.stufenwerk.karte_mod(z, e, "geschuetz"))
			if e.wahl2 == "feuerleitung":
				m["pause"] = float(m["pause"]) / Werte.FEUERLEITUNG_TAKT
	return m


func _dazu(m: Dictionary, teil: Dictionary) -> void:
	for key: String in teil:
		match key:
			"schaden", "pause":
				m[key] = float(m[key]) * float(teil[key])
			"reichweite":
				m[key] = float(m[key]) + float(teil[key])
			_:
				m[key] = maxf(float(m.get(key, 0.0)), float(teil[key]))


func traegt(m: Dictionary, karte_name: String) -> Einheit:
	for e: Einheit in m.get("es", []):
		if e.wahl2 == karte_name:
			return e
	return null


## Ein Schuss beginnt: Treffer-Kontext mit allen Karten. Gibt true zurück, wenn der Rhythmus einen zweiten Schuss auslöst.
func beginne(z: Vector2i, m: Dictionary, ziel: Gegner) -> bool:
	if (m.get("es", []) as Array).is_empty():
		return false
	var n := int(_schuss.get(z, 0)) + 1
	_schuss[z] = n
	var sw: StufenV2 = spiel.stufenwerk
	if not _sperrfeuer.has(z):
		_sperrfeuer[z] = [0, 0]
	sw.angriff = {"e": m["es"][0], "weitere": (m["es"] as Array).slice(1), "turm": z, "art": "geschuetz",
		"stun": traegt(m, "spaeher") != null and n % Werte.SPAEHER_JEDER == 0, "sf": _sperrfeuer[z], "ich": -1 - z.x - z.y * 1000}
	sw.turm_ziele[z] = ziel
	var doppelt := traegt(m, "rhythmus") != null and n % Werte.RHYTHMUS_JEDER == 0
	if doppelt:
		sw.blitz("doppel", karte.mitte(z) + Vector2(0, -14), 0.35)
		sw._zaehle("rhythmus")
	return doppelt


## Nach einem Treffer bei `ort`: Plasma streift die anderen, Plasmaleitung hinterlässt eine Pfütze.
## `innen` (Felder): so weit hat der Schuss selbst schon auf Fläche getroffen (Kanone).
func treffer(z: Vector2i, m: Dictionary, ort: Vector2, schaden: float, ausser: Gegner, innen: float = 0.0) -> void:
	if m.is_empty():
		return
	if innen <= 0.0:
		tf._streifen(z, m, ort, schaden, ausser)
	elif float(m["splash"]) > 0.0:
		for g: Gegner in spiel.gegner.duplicate():
			if is_instance_valid(g) and not g._tot and not spiel._geschuetzt(g):
				var d := g.position.distance_to(ort) / Werte.ZELLE
				if d > innen and d <= innen + float(m["splash"]):
					g.nimm_schaden(schaden * Werte.BESATZUNG_PLASMA_ANTEIL)
	var leiter := traegt(m, "plasmaleitung")
	if leiter != null:
		spiel.stufenwerk._lege_pfuetze(z, "pliplop", ort, schaden, leiter, true)


## Trägt der PliPlop auf `z` diese Karte gerade (für Feuerleitung und Späher für den Turm: Stellungen in der Nähe)?
func hat_karte(z: Vector2i, karte_name: String) -> bool:
	return tf.pp_reiter.has(z) and karte.turm_aktiv(z) and not karte.pp_ko.has(z) and bool(tf.pp_werte(z).get("karte", false)) \
		and gebunden(z).any(func(e: Einheit) -> bool: return e.wahl2 == karte_name)


# ---------------------------------------------------------------- Holo-Linien

func _process(_delta: float) -> void:
	var jetzt := false
	for z: Vector2i in plaetze:
		jetzt = jetzt or not _ziele(z).is_empty()
	if jetzt or _linien:
		queue_redraw()
	_linien = jetzt


## Stellungen, zu denen gerade eine Linie steht: Bauphase nur beim angeklickten PliPlop (auch leere), Welle die gebundenen.
func _ziele(z: Vector2i) -> Array:
	return (plaetze.get(z, []) as Array).filter(func(p: Dictionary) -> bool:
		return is_instance_valid(p["e"]) if spiel.phase == KAMPF and karte.auswahl != z else karte.auswahl == z)


func _draw() -> void:
	var zeit := Time.get_ticks_msec() / 1000.0
	for z: Vector2i in plaetze:
		for p: Dictionary in _ziele(z):
			var von: Vector2 = spiel.bild_punkt(karte.mitte(z), Vector2(0, -44))
			var bis: Vector2 = spiel.bild_punkt(karte.mitte(p["st"]), Vector2(0, -22))
			if minf(von.y, bis.y) < Werte.KARTE_OBEN:   # HD-2D: oberste Reihen lägen außerhalb der Deckschicht – dort am Boden
				von = karte.mitte(z)
				bis = karte.mitte(p["st"])
			var fest := is_instance_valid(p["e"])
			if fest:
				draw_line(von, bis, Color(F_HOLO, 0.45), 7.0)
				draw_line(von, bis, Color(F_HOLO_HELL, 0.8), 3.0)
				var lauf := bis.lerp(von, fposmod(zeit * 0.9, 1.0)).round()   # ein Punkt läuft von der Truppe zum Reiter
				draw_rect(Rect2(lauf - Vector2(4, 4), Vector2(8, 8)), F_HOLO_HELL)
			else:
				draw_dashed_line(von, bis, Color(F_HOLO_HELL, 0.85), 4.0, 12.0)
			if karte.auswahl == z:   # Raute über der Stellung
				var h := 9.0 + 2.0 * sin(zeit * 4.0)
				draw_polyline(PackedVector2Array([bis + Vector2(0, -h), bis + Vector2(h, 0), bis + Vector2(0, h), bis + Vector2(-h, 0), bis + Vector2(0, -h)]), F_HOLO_HELL, 4.0)


## Zeilen fürs Turmfenster: was er gerade übernimmt bzw. wohin er sich binden wird.
func text(z: Vector2i) -> Array:
	var werte := tf.pp_werte(z)
	if not werte.has("reiter"):
		return []
	var aus: Array = []
	for e: Einheit in gebunden(z):
		aus.append(tr("Übernimmt %s: %s") % [tr(str(Werte.EINHEITEN[e.truppe_typ]["name"])), tr(str(Werte.BESATZUNG_TRUPPE_TURM[e.truppe_typ]["geschuetz"]))])
		var b: Array = Werte.BESATZUNG_KARTE_TURM.get(e.wahl2, {}).get("geschuetz", [])
		if bool(werte.get("karte", false)) and not b.is_empty():
			aus.append("%s: %s" % [tr(str(Werte.STUFE_2_WAHL[e.truppe_typ][e.wahl2]["name"])), tr(str(b[1]))])
	if aus.is_empty():
		aus.append(tr("Keine Stellung bis 3 Felder: Er schießt nur mit seinen Grundwerten.") if (plaetze.get(z, []) as Array).is_empty()
			else tr("Die Holo-Linie zeigt, an welche Stellung sich der Reiter bindet."))
	return aus
