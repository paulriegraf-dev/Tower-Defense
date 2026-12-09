class_name FigurSonde
extends FigurKit
## 7.12. (Paul 7.12., Block F1): Sonde 7 als Figur im Normalmodus. Werte (Platzhalter): Werte.FIGUR_SONDE7.
##   Normalwaffe Maschinenpistole: kleine weiß-lila Geschosse.
##   [Q] Schrotflinte: eine Zeit lang in festem Takt ein Kegel in Blickrichtung (auf den nächsten Gegner im Kegelweite,
##       sonst geradeaus), Schaden und Rückstoß (nicht bei Großen und Eliten). Die Maschinenpistole schweigt so lange.
##   [E] Heilpuls: verletzte eigene Truppen im Umkreis werden geheilt, unverletzte bekommen kurz einen Schild.
##   [R] Schweben + Granatwerfer (einmal je Runde): hebt sich (Schatten bleibt am Boden, Düsen flackern), zieht über
##       Erdwälle, Nahkämpfer erreichen sie nicht (Kommandant.luft); im Takt eine Granate im Bogen auf die dichteste
##       Gruppe. Landet sie auf einem Wall, setzt sie aufs nächste freie Feld.

const MP_FARBE := Color("e5e8e7")     # weiß …
const MP_KERN := Color("b08fb0")      # … mit lila Rand (Technoclan-Violett)
const SCHROT_FARBE := Color("b8c0c6")
const HEIL_FARBE := Color("257c4e")   # Signal-Grün (Heilung, mit Kreuz)
const SCHILD_FARBE := Color("70d0da")
const DUESE := [Color("70d0da"), Color("e5e8e7"), Color("74b3bb")]

var schrot_rest := 0.0          # Q läuft noch so lange
var _schrot_takt := 0.0
var blick := Vector2.RIGHT      # Blickrichtung des Kegels
var schweben_rest := 0.0        # R läuft noch so lange
var _granate_takt := 0.0
var schilde: Array = []         # [Einheit, Rest-Sekunden] – Schild aus dem Heilpuls
var _kegel_zeigen := 0.0        # Kegel kurz sichtbar


func weiter(delta: float) -> void:
	super.weiter(delta)
	for s: Array in schilde:
		s[1] = float(s[1]) - delta
		if float(s[1]) <= 0.0 and is_instance_valid(s[0]):
			(s[0] as Einheit).heil_schild = 0.0
	schilde = schilde.filter(func(s: Array) -> bool: return float(s[1]) > 0.0 and is_instance_valid(s[0]) and (s[0] as Einheit).heil_schild > 0.0)
	_kegel_zeigen = maxf(0.0, _kegel_zeigen - delta)
	if schrot_rest > 0.0:
		schrot_rest -= delta
		_schrot_takt -= delta
		if _schrot_takt <= 0.0 and spiel.im_kampf():
			_schrot_takt = float(d["q"]["takt"])
			_schrot()
	if schweben_rest > 0.0:
		schweben_rest -= delta
		_granate_takt -= delta
		if _granate_takt <= 0.0 and spiel.im_kampf():
			_granate_takt = float(d["r"]["takt"])
			_granate()
		if schweben_rest <= 0.0:
			_landen()


func waffe_frei() -> bool:
	return schrot_rest <= 0.0


## Maschinenpistole: Schaden sofort, das Geschoss fliegt kurz hinterher (nur Bild).
func schuss(ziel: Gegner) -> void:
	var von := muendung()
	blick = (ziel.position - k.position).normalized()
	Ton.am_ort(spiel, "sonde_mp_schuss", k.position, "tc-pistol")   # 9.12.: eigene Klänge statt tc-* (wie im Brakk-Modus)
	var dauer := 0.05 + von.distance_to(ziel.position) / 2600.0
	spiel.effekte.leuchtschuss(von, 0.0, ziel.position + Vector2(0, -10), 0.0, MP_KERN, dauer, 4.0)
	spiel.effekte.leuchtschuss(von, 0.0, ziel.position + Vector2(0, -10), 0.0, MP_FARBE, dauer, 2.0)
	ziel.nimm_schaden(float(d["schaden"]))


func taste(t: String, punkt: Vector2) -> String:
	if k.gefallen:
		return ""
	match t:
		"q":
			if q_rest > 0.0:
				return tr("Schrotflinte wieder in %d s.") % ceili(q_rest)
			var q: Dictionary = d["q"]
			q_rest = float(q["abkling"])
			schrot_rest = float(q["sek"])
			_schrot_takt = 0.0
			if punkt.distance_to(k.position) > 4.0:
				blick = (punkt - k.position).normalized()
			k._sprite.einmal(Figur.Q, float(d["faehigkeit_sek"][0]))
			notiere(t, punkt)
			return tr("Schrotflinte: %d s lang Kegel in Blickrichtung.") % int(q["sek"])
		"e":
			if e_rest > 0.0:
				return tr("Heilpuls wieder in %d s.") % ceili(e_rest)
			e_rest = float(d["e"]["abkling"])
			var n := _heilpuls()
			k._sprite.einmal(Figur.E, float(d["faehigkeit_sek"][1]))
			notiere(t, punkt)
			return tr("Heilpuls: %d geheilt, %d mit Schild.") % [n[0], n[1]]
		"r":
			if r_genutzt:
				return tr("Schweben gibt es einmal je Runde.")
			r_genutzt = true
			schweben_rest = float(d["r"]["sek"])
			_granate_takt = 0.3
			k.luft = true
			k._sprite.hoehe = float(d["r"]["hoehe"])
			k._sprite.einmal(Figur.R, 0.25)
			k._sprite.halte(Figur.R)
			Ton.am_ort(spiel, "sonde_schub", k.position, "tc-arc")
			notiere(t, punkt)
			return tr("Schweben: %d s über Wälle, Granaten auf die dichteste Gruppe.") % int(d["r"]["sek"])
	return ""


## Kegel: alle Gegner bis „weite“ Felder im Winkel um die Blickrichtung. Blick auf den nächsten Gegner in Kegelweite.
func _schrot() -> void:
	var q: Dictionary = d["q"]
	var weite := float(q["weite"]) * Werte.ZELLE
	var naechster: Gegner = null
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and not g._tot and k.position.distance_to(g.position) <= weite \
				and (naechster == null or k.position.distance_to(g.position) < k.position.distance_to(naechster.position)):
			naechster = g
	if naechster != null:
		blick = (naechster.position - k.position).normalized()
	if absf(blick.x) > 0.01:
		k._sprite.flip_h = blick.x < 0.0
	k._sprite.einmal(Figur.Q, 0.5)
	_kegel_zeigen = 0.18
	Ton.am_ort(spiel, "sonde_schrot", k.position, "tc-heavy")
	_quelle_setzen()
	for g: Gegner in im_kegel(k.position, blick, weite, float(q["winkel"])):
		var stoss := stossbar(g)
		g.nimm_schaden(float(q["schaden"]))
		if stoss and is_instance_valid(g) and not g._tot:
			stosse(g, k.position, float(q["stoss"]) * Werte.ZELLE)
	var von := muendung()
	for i in 5:
		var w := deg_to_rad(float(q["winkel"])) * (float(i) / 4.0 - 0.5)
		spiel.effekte.leuchtschuss(von, 0.0, k.position + blick.rotated(w) * weite, 0.0, SCHROT_FARBE, 0.1, 2.0)


## Gegner im Kegel (Spitze `von`, Richtung `richtung`, Weite in Bildpunkten, voller Öffnungswinkel in Grad).
func im_kegel(von: Vector2, richtung: Vector2, weite: float, winkel: float) -> Array:
	var aus: Array = []
	var halb := deg_to_rad(winkel) / 2.0
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g) or g._tot or spiel._geschuetzt(g):
			continue
		var v := g.position - von
		if v.length() > weite:
			continue
		if v.length() < 4.0 or absf(richtung.angle_to(v)) <= halb:
			aus.append(g)
	return aus


## Heilpuls: [geheilt, geschildet].
func _heilpuls() -> Array:
	var e: Dictionary = d["e"]
	var radius := float(e["radius"]) * Werte.ZELLE
	var geheilt := 0
	var geschildet := 0
	spiel.effekte.welle(k.position, radius, HEIL_FARBE, "heilaura", 0.7)
	Ton.am_ort(spiel, "sonde_heilpuls", k.position, "tc-arc")
	for u in spiel.einheiten:
		if u == k or not is_instance_valid(u) or u.in_batterie() or k.position.distance_to(u.position) > radius:
			continue
		var einheit := u as Einheit
		if einheit.leben < einheit.max_leben:
			einheit.leben = minf(einheit.max_leben, einheit.leben + float(e["heilung"]))
			einheit.queue_redraw()
			spiel.effekte.heilplus(einheit.position, HEIL_FARBE)
			geheilt += 1
		else:
			einheit.heil_schild = float(e["schild"])
			schilde = schilde.filter(func(s: Array) -> bool: return s[0] != einheit)
			schilde.append([einheit, float(e["schild_sek"])])
			geschildet += 1
	return [geheilt, geschildet]


## Granate auf die dichteste Gruppe in Reichweite: das Ziel, um das die meisten Gegner im Flächenradius stehen.
func _granate() -> void:
	var r: Dictionary = d["r"]
	var weite := float(r["weite"]) * Werte.ZELLE
	var flaeche := float(r["flaeche"]) * Werte.ZELLE
	var beste: Gegner = null
	var anzahl := 0
	var kandidaten: Array = []
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and not g._tot and k.position.distance_to(g.position) <= weite:
			kandidaten.append(g)
	for g: Gegner in kandidaten:
		var n := 0
		for h: Gegner in kandidaten:
			if g.position.distance_to(h.position) <= flaeche:
				n += 1
		if n > anzahl:
			anzahl = n
			beste = g
	if beste == null:
		_granate_takt = 0.0
		return
	var ziel := beste.position
	var schaden := float(r["schaden"])
	k._sprite.flip_h = ziel.x < k.position.x
	Ton.am_ort(spiel, "sonde_granatwerfer", k.position, "tc-heavy")
	spiel.effekte.wurf(muendung(), ziel, float(r["flug"]), _einschlag.bind(ziel, flaeche, schaden), "granate")


func _einschlag(ziel: Vector2, flaeche: float, schaden: float) -> void:
	if not is_instance_valid(spiel) or not is_instance_valid(k):
		return
	_quelle_setzen()
	spiel.schuss_herkunft = Vector2.INF   # Granate von oben: kein Schildträger deckt
	spiel.flaechenschaden(ziel, flaeche, schaden, SCHILD_FARBE)
	spiel.effekte.welle(ziel, flaeche, SCHILD_FARBE, "staub", 0.4)


func _landen() -> void:
	schweben_rest = 0.0
	k.luft = false
	k._sprite.hoehe = 0.0
	k._sprite.halte(-1)
	var z := karte.zelle_bei(k.position)
	if not karte.ist_begehbar(z):
		k.position = freies_feld(k.position)   # nie auf einem Wall landen
	k.anker = k.position


func faellt() -> void:
	schrot_rest = 0.0
	if schweben_rest > 0.0:
		_landen()


func neue_runde() -> void:
	super.neue_runde()
	schrot_rest = 0.0
	if schweben_rest > 0.0:
		_landen()


func steuer_text() -> String:
	return tr("Sonde 7 gesteuert: [WASD] bewegen · [Q] Schrotflinte · [E] Heilpuls · [R] Schweben (einmal je Runde). [Esc]: sie handelt wieder selbst.")


func zeichne(ci: CanvasItem) -> void:
	if k.luft:
		# Schatten bleibt am Boden, Düsen flackern unter den Füßen
		ci.draw_set_transform(Vector2(0, 20), 0.0, Vector2(1.0, 0.4))
		ci.draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.35))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var fuss := Vector2(0, 20 - k._sprite.hoehe)
		var t := Time.get_ticks_msec() / 70
		for i in 3:
			var c: Color = DUESE[(t + i) % 3]
			ci.draw_rect(Rect2(fuss + Vector2(-9 + i * 7, 1 + (t + i) % 3 * 2), Vector2(4, 4 + (t * 3 + i) % 4)), c)
	if _kegel_zeigen > 0.0:
		var weite := float(d["q"]["weite"]) * Werte.ZELLE
		var halb := deg_to_rad(float(d["q"]["winkel"])) / 2.0
		var pts := PackedVector2Array([Vector2.ZERO])
		for i in 9:
			pts.append(blick.rotated(-halb + halb * 2.0 * i / 8.0) * weite)
		ci.draw_colored_polygon(pts, Color(SCHROT_FARBE, 0.18 * _kegel_zeigen / 0.18))
	for s: Array in schilde:
		if is_instance_valid(s[0]):
			var p: Vector2 = (s[0] as Node2D).position - k.position
			var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 120.0)
			ci.draw_arc(p + Vector2(0, -8), 15.0, 0.0, TAU, 20, Color(SCHILD_FARBE, 0.55 * puls), 2.0)
			ci.draw_arc(p + Vector2(0, -8), 12.0, -2.4, -1.2, 6, Color(Color.WHITE, 0.7 * puls), 2.0)
