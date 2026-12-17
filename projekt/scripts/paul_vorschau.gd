class_name PaulVorschau
extends RefCounted
## Zielvorschau und Zaubername (Teil von EgoPaul). Im Zielmodus ([R], EgoPaul.zielt) zeigt der
## Boden, wo der Zauber wirken würde: gestrichelter, langsam drehender Ring im Radius des Zaubers (Fläche), gepunktete
## Bahn mit Knallkreis (Geschoss), Kreis am ersten Ziel mit blassem Sprungkreis (Kette), Umrisse (Tausch,
## Spiegelkabinett). Relais und Echo an Silhouetten wie in PaulZauber._wirke_ort. Alles wird über die Kamera auf den
## Bildschirm projiziert – so stimmt es in der Ego- und der Schultersicht. Dazu Kegel (Münzfächer), Linie
## (Würfelwurf, Geldwirbel), Bogen mit Knallkreis (Glücksbombe) und ein Ring um Paul (Schnellfeuer).
## Dazu der Name der Kombination: klein über dem Fadenkreuz, groß beim Zaubern (Holo, 1,2 s), in der Leiste über [R].

const FARBE := {"Q": Color("ffd66b"), "X": Color("e0507a"), "V": Color("9a7fe8")}
const CYAN := Color("70d0da")      # [V] strichelt violett und cyan im Wechsel
const GEMISCHT := Color("ffb070")
const ROT := Color("e04a3a")       # außer Reichweite
const SCHATTEN := Color(0.03, 0.02, 0.06, 0.45)   # dunkler Rand unter jeder Linie – lesbar auf Gras und Stein
const STRICH := 3.0                # Linienbreite in Bildschirmpunkten
const FUELLUNG := 0.13             # Deckkraft der Fläche im Kreis (Elementfarbe)
const KREUZ := 9.0                 # halbe Länge des Mittelpunkt-Kreuzes (Bildschirmpunkte)
const DREH := 0.35                 # Umdrehungen des Rings je Sekunde (Bogenmaß/s)
const GROSS_SEK := 1.2
const KETTE_ZIEL := 0.6            # Felder: Kreis am ersten Ziel der Inflation
const BREITE := 0.55               # Felder: Umriss einer Silhouette
const Stil := preload("res://scripts/ui/ui_stil.gd")

var kit: EgoPaul
var ego: EgoModus
var z: PaulZauber
var _gross_t := -1.0               # läuft: Sekunden seit Beginn des Zauberns
var _gross_text := ""
var _gross_farbe := GEMISCHT
var _zauberte := false


func _init(p_kit: EgoPaul) -> void:
	kit = p_kit
	ego = p_kit.ego
	z = p_kit.zauber


func an() -> bool:
	return bool(Profil.einstellung("paul_zielvorschau", true))


## Vorschau am Boden: nur im Zielmodus (und wenn sie in den Einstellungen an ist).
func boden_an() -> bool:
	return an() and kit.zielt and bereit()


## [R] bereit: mindestens ein Slot, keine Abklingzeit dieser Größe, kein Zauber läuft.
func bereit() -> bool:
	return not z.slots.is_empty() and z.abkling <= 0.0 and not z.zaubert()


## Farbe des dominanten Elements; gemischte Kombinationen in Pauls Farbe.
func farbe() -> Color:
	var dom := z.dominant()
	if dom == "" or z.slots.count(dom) < z.slots.size():
		return GEMISCHT
	return FARBE[dom]


# ------------------------------------------------------------------ Name

## Alle Elemente der Slots frei und die Kombination ein Zauber.
func gelernt() -> bool:
	if not PaulZauber.KOMBI.has(z.kombi()):
		return false
	for e: String in z.slots:
		if e != "Q" and not kit.f().frei("elem_" + e.to_lower()):
			return false
	return true


## Name der Kombination ("" ohne Slots).
func spell_name() -> String:
	var spell := str(PaulZauber.KOMBI.get(z.kombi(), ""))
	return tr(str(PaulZauber.SPELL_NAME[spell])) if spell != "" else ""


## „QQX · Falschgeld“ (nicht gelernt: mit Zusatz).
func name_text() -> String:
	if z.slots.is_empty():
		return ""
	var n := spell_name()
	if n == "":
		return "%s · %s" % [z.kombi(), tr("noch nicht gelernt")]
	return "%s · %s" % [z.kombi(), n if gelernt() else tr("%s (noch nicht gelernt)") % n]


func weiter(dt: float) -> void:
	var jetzt := z.zaubert()
	if jetzt and not _zauberte:
		_gross_t = 0.0
		_gross_text = tr(str(PaulZauber.SPELL_NAME.get(z._spell, z._spell)))
		_gross_farbe = farbe() if z.letzte_kombi.length() < 2 or z.letzte_kombi.count(z.letzte_kombi[0]) == z.letzte_kombi.length() else GEMISCHT
	_zauberte = jetzt
	if _gross_t >= 0.0:
		_gross_t += dt
		if _gross_t >= GROSS_SEK:
			_gross_t = -1.0


func gross_an() -> bool:
	return _gross_t >= 0.0


# ------------------------------------------------------------------ Geometrie

## Was die Vorschau zeigt (leer: nichts). Punkte und Radien in Spielfeld-Pixeln.
##   art: flaeche | geschoss | kette | tausch | spiegel | kegel | linie | selbst; mitte, radius; weit (außer
##   Reichweite, rot); relais: Silhouette, von der der Wirkort weiterspringt (Linie); echos: Kreismitten an Silhouetten
##   (echo_r); bahn: Bodenpunkte des Bogens (Landestellen); zweit_r: blasser zweiter Kreis; umrisse: Fußpunkte von
##   Silhouetten-Umrissen; kegel: winkel (Grad) und radius = Weite; linie: von Paul bis mitte, radius = halbe Breite.
func daten() -> Dictionary:
	var spell := z.spell_jetzt()
	if spell == "":
		return {}
	var o := z._ort(spell, false, 1.0)
	var weite := (float(z.w(spell).get("weite", 9.0)) if Werte.PAUL_EGO.has(spell) else 9.0) * kit.trank_faktor("weite")
	var wf := kit.trank_faktor("weite")   # Weitentrank: größere Kreise
	var d := {"spell": spell, "art": "flaeche", "mitte": o["ziel"], "radius": 0.0, "weit": _weit(weite), "relais": Vector2.INF,
		"echos": [], "echo_r": 0.0, "bahn": [], "zweit_r": 0.0, "umrisse": []}
	match spell:
		"goldregen", "bannkreis", "schmiergeld", "jackpot":
			var j := z.w("jackpot")
			d["radius"] = (float(j["kreis_radius"]) if spell == "jackpot" else float(z.w(spell)["radius"])) * Werte.ZELLE * wf
			if spell == "jackpot":
				d["zweit_r"] = float(j["ringe_radius"]) * Werte.ZELLE
			_relais_echo(d, o)
		"pfaendung":
			d["radius"] = float(z.w("pfaendung")["radius"]) * Werte.ZELLE * wf
			if kit.haupt() != null:
				d["mitte"] = kit.haupt().fuss2d
				d["weit"] = false
		"gluecksbombe":
			d["art"] = "geschoss"
			d["radius"] = float((z.w("gluecksbombe")["stufen"] as Array)[1][3]) * Werte.ZELLE * wf
			d["bahn"] = _bogen_bahn(o)
			d["mitte"] = (d["bahn"] as Array)[-1]
		"falschgeld":
			d["radius"] = float(z.w("falschgeld")["knall_radius"]) * Werte.ZELLE * wf
			var sil := kit.silhouette_bei(o["ziel"])
			if sil != null:   # Falschgeld auf einer Silhouette: sie wird selbst der Köder
				d["mitte"] = sil.fuss2d
				d["weit"] = false
		"muenzfaecher":
			d["art"] = "kegel"
			d["mitte"] = ego._fuss2d()
			d["radius"] = float(z.w("muenzfaecher")["weite"]) * Werte.ZELLE
			d["winkel"] = float(z.w("muenzfaecher")["winkel"])
			d["r"] = o["r"]
			d["weit"] = false
		"wuerfelwurf", "geldwirbel", "kurssturz":
			d["art"] = "linie"
			var von := ego._fuss2d()
			var bis := von + (o["r"] as Vector2) * float(z.w(spell)["weite"]) * wf * Werte.ZELLE
			d["mitte"] = bis if spell == "kurssturz" else kit.boden_bis(von, bis)   # der Kurssturz geht durch alles
			d["radius"] = float(z.w(spell)["breite"]) * Werte.ZELLE
			d["weit"] = false
		"doppelgaenger":
			d["art"] = "tausch"
			var p := kit.platz_bei(o["ziel"])
			d["weit"] = p.x == INF
			d["umrisse"] = [p] if p.x != INF else []
			if p.x != INF:
				d["mitte"] = p
		"schnellfeuer", "echosturm":
			d["art"] = "selbst"
			d["mitte"] = ego._fuss2d()
			d["radius"] = 0.7 * Werte.ZELLE
			d["weit"] = false
			if spell == "echosturm":   # wo die Silhouetten den letzten mittleren Zauber wiederholen
				var u: Array[Vector2] = []
				for s in kit.silhouetten:
					if s.sichtbar():
						u.append(s.fuss2d)
				d["umrisse"] = u
		"zahltag", "sturmlauf":
			d["art"] = "selbst"
			d["mitte"] = ego._fuss2d()
			d["radius"] = float(z.w(spell)["radius" if spell == "zahltag" else "weite"]) * Werte.ZELLE * (wf if spell == "zahltag" else 1.0)
			d["weit"] = false
		"inflation":
			d["art"] = "kette"
			d["radius"] = KETTE_ZIEL * Werte.ZELLE
			d["zweit_r"] = float(z.w("inflation")["weite"]) * Werte.ZELLE
			var erstes := z.misch._gegner_am(o)
			d["weit"] = erstes == null
			if erstes != null:
				d["mitte"] = erstes.position
		"zaubertrick":
			d["art"] = "tausch"
			var stehen: Array[Vector2] = []
			for s in kit.silhouetten:
				if s.sichtbar():
					stehen.append(s.fuss2d)
			if stehen.is_empty():
				var p := kit.platz_bei(kit.ziel_boden(float(z.w("zaubertrick")["weite"])))
				d["weit"] = p.x == INF
				if p.x != INF:
					stehen.append(p)
			else:
				d["weit"] = false
			d["umrisse"] = stehen
			if not stehen.is_empty():
				d["mitte"] = stehen[0]
		"spiegel":
			d["art"] = "spiegel"
			d["weit"] = false
			var echt := kit.haupt()
			var mitte: Vector2 = echt.fuss2d if echt != null else ego._fuss2d()
			var r := Vector2(ego._rechts().x, ego._rechts().z).normalized()
			var u: Array[Vector2] = []
			for seite: float in [-1.0, 1.0]:
				u.append(kit.boden_bis(mitte, mitte + r * seite * float(z.w("spiegel")["abstand"]) * Werte.ZELLE))
			d["umrisse"] = u
			d["mitte"] = mitte
	return d


## Fadenkreuz weiter als `weite` Felder (oder im Himmel): der Zauber landet am Rand.
func _weit(weite: float) -> bool:
	var p := ego.ziel_welt(true)
	return p.x < -9000.0 or p.distance_to(ego._fuss2d()) > weite * Werte.ZELLE + 1.0


## Relais (Zielpunkt auf einer Silhouette: +„relais_weite“ Felder) und Echos wie PaulZauber._wirke_ort.
func _relais_echo(d: Dictionary, o: Dictionary) -> void:
	var sw := z.w("silhouette")
	var s := kit.silhouette_bei(o["ziel"])
	if s != null:
		var r: Vector2 = s.fuss2d - ego._fuss2d()
		r = r.normalized() if r.length() > 1.0 else (o["r"] as Vector2)
		d["mitte"] = kit.boden_bis(s.fuss2d, s.fuss2d + r * float(sw["relais_weite"]) * Werte.ZELLE)
		d["relais"] = s.fuss2d
		d["weit"] = false
	d["echo_r"] = float(d["radius"]) * float(sw["echo"])
	for e in kit.silhouetten:
		if e.sichtbar() and e.fuss2d.distance_to(d["mitte"]) >= float(sw["radius"]) * Werte.ZELLE:
			(d["echos"] as Array).append(e.fuss2d)


## Landestellen der Glücksbombe wie PaulZauber._bombe / _relais_bogen: Start, Ziel und ein Sprung je Silhouette.
func _bogen_bahn(o: Dictionary) -> Array:
	var sw := z.w("silhouette")
	var start: Vector2 = o["von"]
	var p: Vector2 = o["ziel"]
	var punkte: Array = [start, p]
	var schon := {}
	for i in 3:
		var naechste: PaulSilhouette = null
		for s in kit.silhouetten:
			if not schon.has(s) and s.sichtbar() and p.distance_to(s.fuss2d) <= float(sw["radius"]) * Werte.ZELLE:
				naechste = s
				break
		if naechste == null:
			break
		schon[naechste] = true
		var r: Vector2 = naechste.fuss2d - start
		r = r.normalized() if r.length() > 1.0 else (o["r"] as Vector2)
		start = naechste.fuss2d
		p = kit.boden_bis(start, start + r * float(sw["relais_weite"]) * Werte.ZELLE)
		punkte[-1] = start
		punkte.append(p)
	return punkte


# ------------------------------------------------------------------ Bild

## Bodenvorschau (unter dem übrigen HUD) und Namen.
func male(ci: CanvasItem, g: Vector2, px: float) -> void:
	if boden_an():
		_male_boden(ci)
	if not z.slots.is_empty() and not gross_an():
		var c := farbe() if gelernt() else Stil.TEXT_BLASS
		if z.abkling > 0.0 or z.zaubert():
			c.a = 0.5
		var m := (g / 2.0).round() - Vector2(0, 13.0 * px)
		var b := Stil.breite(name_text(), 16) + 12.0
		ci.draw_rect(Rect2(m - Vector2(b / 2.0, 11.0), Vector2(b, 22.0)), Color(0.03, 0.03, 0.06, 0.7))
		Stil.schreibe_mittig(ci, m, name_text(), 16, c)
	_male_gross(ci, g, px)


func _male_boden(ci: CanvasItem) -> void:
	var d := daten()
	if d.is_empty():
		return
	var c := ROT if bool(d["weit"]) else farbe()
	var zweit := CYAN if c == FARBE["V"] else c
	var m: Vector2 = d["mitte"]
	var r := float(d["radius"])
	match str(d["art"]):
		"flaeche":
			_fuellung(ci, m, r, c)
			_ring(ci, m, r, c, zweit, 0.95)
			_mittelpunkt(ci, m, c)
			if float(d["zweit_r"]) > 0.0:
				_ring(ci, m, float(d["zweit_r"]), c, zweit, 0.35)
			if (d["relais"] as Vector2).x != INF:
				_linie(ci, d["relais"], m, PaulSilhouette.FARBE, false)
			for e: Vector2 in d["echos"]:
				_ring(ci, e, float(d["echo_r"]), c, zweit, 0.45)
		"geschoss":
			var bahn: Array = d["bahn"]
			var hoch := float(z.w("gluecksbombe")["bogen"])
			for i in range(1, bahn.size()):
				_bogen(ci, bahn[i - 1], bahn[i], hoch, c)
			_fuellung(ci, m, r, c)
			_ring(ci, m, r, c, zweit, 0.95)
			_mittelpunkt(ci, m, c)
		"kette":
			_fuellung(ci, m, r, c)
			_ring(ci, m, r, c, zweit, 0.95)
			_mittelpunkt(ci, m, c)
			_ring(ci, m, float(d["zweit_r"]), c, zweit, 0.3)
		"tausch", "spiegel":
			for u: Vector2 in d["umrisse"]:
				_umriss(ci, u, c)
			if str(d["art"]) == "tausch" and not (d["umrisse"] as Array).is_empty():
				_linie(ci, ego._fuss2d(), d["umrisse"][0], c, true)
		"kegel":
			var r0: Vector2 = d["r"]
			var halb := deg_to_rad(float(d["winkel"])) / 2.0
			var flaeche: Array[Vector2] = [m]
			for i in 9:
				flaeche.append(m + r0.rotated(-halb + halb * 2.0 * i / 8.0) * r)
			_flaeche(ci, flaeche, c)
			_linie(ci, m, m + r0.rotated(-halb) * r, c, false)
			_linie(ci, m, m + r0.rotated(halb) * r, c, false)
			for i in 8:
				var a0 := -halb + halb * 2.0 * i / 8.0
				var a1 := -halb + halb * 2.0 * (i + 1) / 8.0
				_linie(ci, m + r0.rotated(a0) * r, m + r0.rotated(a1) * r, c, i % 2 == 1)
		"linie":
			var von := ego._fuss2d()
			var quer := (m - von).normalized().orthogonal() * r
			_flaeche(ci, [von + quer, m + quer, m - quer, von - quer], c)
			_linie(ci, von + quer, m + quer, c, true)
			_linie(ci, von - quer, m - quer, c, true)
			_linie(ci, m + quer, m - quer, c, false)
		"selbst":
			_fuellung(ci, m, r, c)
			_ring(ci, m, r, c, zweit, 0.95)
			for u: Vector2 in d["umrisse"]:
				_umriss(ci, u, c)


## Bodenpunkt auf den Bildschirm (INF: hinter der Kamera).
func _bild(p3: Vector3) -> Vector2:
	var kam := ego.hd.kamera
	if kam.is_position_behind(p3):
		return Vector2.INF
	return kam.unproject_position(p3).round()


## Flacher, gestrichelter Ring am Boden, dreht langsam. `b`: Farbe jedes zweiten Strichs.
func _ring(ci: CanvasItem, m: Vector2, r: float, a: Color, b: Color, alpha: float) -> void:
	if r <= 0.0:
		return
	var n := clampi(int(r / 6.0) * 2, 16, 64)
	var dreh := Time.get_ticks_msec() / 1000.0 * DREH
	for i in n:
		if i % 2 == 1:
			continue
		var w0 := dreh + TAU * i / n
		var w1 := dreh + TAU * (i + 1) / n
		var p0 := _bild(ego._zu3d(m + Vector2(cos(w0), sin(w0)) * r, 0.04))
		var p1 := _bild(ego._zu3d(m + Vector2(cos(w1), sin(w1)) * r, 0.04))
		if p0.x != INF and p1.x != INF:
			ci.draw_line(p0, p1, Color(SCHATTEN, SCHATTEN.a * alpha), STRICH + 2.0)
			ci.draw_line(p0, p1, Color(a if i % 4 == 0 else b, alpha), STRICH)


## Leichte Fläche im Kreis (Elementfarbe, FUELLUNG Deckkraft), auf den Boden projiziert.
func _fuellung(ci: CanvasItem, m: Vector2, r: float, c: Color) -> void:
	if r <= 0.0:
		return
	var n := clampi(int(r / 6.0) * 2, 16, 64)
	var punkte := PackedVector2Array()
	for i in n:
		var p := _bild(ego._zu3d(m + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r, 0.03))
		if p.x == INF:
			return   # teils hinter der Kamera: nur der Ring
		punkte.append(p)
	if Geometry2D.triangulate_polygon(punkte).is_empty():
		return
	ci.draw_colored_polygon(punkte, Color(c, FUELLUNG))


## Bodenfläche aus Spielfeld-Punkten, blass gefüllt (Kegel, Linie).
func _flaeche(ci: CanvasItem, boden: Array, c: Color) -> void:
	var punkte := PackedVector2Array()
	for b: Vector2 in boden:
		var p := _bild(ego._zu3d(b, 0.03))
		if p.x == INF:
			return
		punkte.append(p)
	if not Geometry2D.triangulate_polygon(punkte).is_empty():
		ci.draw_colored_polygon(punkte, Color(c, FUELLUNG))


## Mittelpunkt-Kreuz mit dunklem Rand.
func _mittelpunkt(ci: CanvasItem, m: Vector2, c: Color) -> void:
	var p := _bild(ego._zu3d(m, 0.04))
	if p.x != INF:
		for i in 2:
			var d := 1.0 if i == 0 else 0.0
			var f := SCHATTEN if i == 0 else Color(c, 0.95)
			ci.draw_rect(Rect2(p - Vector2(KREUZ + d, 1.0 + d), Vector2(KREUZ * 2.0 + d * 2.0, 2.0 + d * 2.0)), f)
			ci.draw_rect(Rect2(p - Vector2(1.0 + d, KREUZ + d), Vector2(2.0 + d * 2.0, KREUZ * 2.0 + d * 2.0)), f)


## Gepunkteter Wurfbogen von `a` nach `b` (Bodenpunkte), höchster Punkt `hoch` über der Mitte.
func _bogen(ci: CanvasItem, a: Vector2, b: Vector2, hoch: float, c: Color) -> void:
	var n := maxi(4, ceili(a.distance_to(b) / (Werte.ZELLE * 0.3)))
	for i in n + 1:
		var k := float(i) / n
		var p := _bild(ego._zu3d(a.lerp(b, k), 0.25 + 4.0 * hoch * k * (1.0 - k)))
		if p.x != INF:
			ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), SCHATTEN)
			ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(c, 0.95))


## Linie am Boden (Relais, Tausch), auf Wunsch gestrichelt.
func _linie(ci: CanvasItem, a: Vector2, b: Vector2, c: Color, gestrichelt: bool) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / (Werte.ZELLE * 0.25)))
	for i in n:
		if gestrichelt and i % 2 == 1:
			continue
		var p0 := _bild(ego._zu3d(a.lerp(b, float(i) / n), 0.05))
		var p1 := _bild(ego._zu3d(a.lerp(b, float(i + 1) / n), 0.05))
		if p0.x != INF and p1.x != INF:
			ci.draw_line(p0, p1, SCHATTEN, STRICH + 2.0)
			ci.draw_line(p0, p1, Color(c, 0.8), STRICH)


## Gestrichelter Umriss einer stehenden Figur (zur Kamera gedreht) mit Fußkreis.
func _umriss(ci: CanvasItem, fuss: Vector2, c: Color) -> void:
	var f := ego._zu3d(fuss, 0.0)
	var re := ego._rechts() * BREITE / 2.0
	var hoch := Vector3(0, kit.groesse() * 1.15, 0)
	var ecken: Array[Vector3] = [f - re, f - re + hoch, f + re + hoch, f + re, f - re]
	for i in 4:
		var a := ecken[i]
		var b := ecken[i + 1]
		for k in 6:
			if k % 2 == 0:
				var p0 := _bild(a.lerp(b, k / 6.0))
				var p1 := _bild(a.lerp(b, (k + 1) / 6.0))
				if p0.x != INF and p1.x != INF:
					ci.draw_line(p0, p1, Color(c, 0.9), STRICH)
	_ring(ci, fuss, BREITE * 0.6 * Werte.ZELLE, c, c, 0.7)


## Großer Name beim Zaubern: über dem Spielautomaten (Ego-Sicht: darunter), Holo, zoomt leicht hinein.
func _male_gross(ci: CanvasItem, g: Vector2, px: float) -> void:
	if _gross_t < 0.0:
		return
	var anker := z.walzen_anker(g)
	var pos := anker + (Vector2(0, 16.0) if not ego.schulter_an() else Vector2(0, -PaulAutomat.oben(px) - 30.0))
	var k := clampf(_gross_t / 0.15, 0.0, 1.0)
	var s := lerpf(0.85, 1.0, 1.0 - pow(1.0 - k, 3.0))
	var a := clampf(_gross_t / 0.08, 0.0, 1.0) * clampf((GROSS_SEK - _gross_t) / 0.3, 0.0, 1.0)
	var text := _gross_text
	Stil.ebene = Transform2D(0.0, Vector2(s, s), 0.0, pos.round())
	ci.draw_set_transform_matrix(Stil.ebene)
	Stil.holo = true
	Stil.schreibe_mittig(ci, Vector2.ZERO, text, 34, Color(_gross_farbe, a))
	Stil.holo = false
	PaulSymbole.zeichne(ci, z._spell, Vector2(-Stil.breite(text, 34) / 2.0 - 24.0, 0.0), 1.0, Color(1, 1, 1, a))   # Symbol links daneben
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)
