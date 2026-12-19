extends RefCounted
## Gemeinsamer Stil der neuen Oberfläche (16.11.2026): Farben, Schrift (VT323), Metallplatten, Sechsecke und kleine
## Pixelsymbole. Alles im Code gezeichnet – Platzhalter, bis die PixelLab-Bilder kommen. Maße in UI-Pixeln
## (Raster 640×360, siehe hud.gd).

const METALL := Color("2a2f38")
const METALL_DUNKEL := Color("1d2027")
const METALL_TIEF := Color("15171c")
const RAHMEN := Color("4a515e")
const RAHMEN_HELL := Color("6b7380")
const LEUCHT := Color("7fe0ff")          # Technoclan: alles Eigene und Anklickbare leuchtet so
const TEXT := Color("e6edf3")
const TEXT_BLASS := Color("8b95a3")
const GOLD := Color("ffd34d")            # Geld und Zinsen
const ROT := Color("ff5a6e")             # Leben, Warnungen
const WARN := Color("ff8a7a")
const KUPFER := Color("e08a4f")          # alles über die Gegner (Myriaden)
const SCHILD_GRUND := Color("3a3f4a")
const SCHILD_RAND := Color("5d6573")

const GROSS := 14
const NORMAL := 9
const KLEIN := 8

const SCHRIFT_PFAD := "res://assets/fonts/VT323-Regular.ttf"
const RASTER := 25        # VT323 ist auf 25 Schriftpixel je Geviert gezeichnet: nur in Vielfachen davon gestochen scharf
const UI_SKALA := 2.0     # die Wurzel der Oberfläche ist zweifach skaliert (hud.gd)
static var _schrift: Font = null

## Hologramm-Schrift des Startmenüs (eigene PixelLab-Schrift, 24 Schriftpixel je Geviert). Solange `holo` an ist,
## schreiben schreibe()/breite() mit ihr; fehlende Zeichen kommen aus VT323.
const HOLO_PFAD := "res://assets/fonts/brakk_holo_hoch.ttf"
const HOLO_RASTER := 24
static var holo := false
static var _holo_schrift: Font = null


static func _raster() -> int:
	return HOLO_RASTER if holo and schrift() != ThemeDB.fallback_font else RASTER


static func schrift() -> Font:
	if holo:
		if _holo_schrift == null:
			var h: Variant = load(HOLO_PFAD) if ResourceLoader.exists(HOLO_PFAD) else null
			if h is FontFile:
				var hf := h as FontFile
				hf.antialiasing = TextServer.FONT_ANTIALIASING_NONE
				hf.hinting = TextServer.HINTING_NONE
				hf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
				hf.oversampling = 1.0
				holo = false
				var basis := schrift()
				holo = true
				if basis is FontFile:
					hf.fallbacks = [basis]
				_holo_schrift = hf
			else:
				holo = false
				_holo_schrift = schrift()
				holo = true
		return _holo_schrift
	if _schrift == null:
		var f: Variant = load(SCHRIFT_PFAD) if ResourceLoader.exists(SCHRIFT_PFAD) else null
		if f is FontFile:
			var ff := f as FontFile
			# Scharf (16.11.): ohne Glättung und ohne Überabtastung gerastert, gezeichnet in echten Bildschirmpixeln
			# (siehe schreibe()). So ist 1 Schriftpixel = 1 (bzw. 2) Bildschirmpixel, unabhängig von der Streckung.
			ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			ff.hinting = TextServer.HINTING_NONE
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			ff.oversampling = 1.0
			_schrift = ff
		else:
			_schrift = ThemeDB.fallback_font   # Schrift noch nicht importiert: Standardschrift
	return _schrift


## Bildschirmpixel je UI-Pixel (bei 1920×1080: 1,5 vom Fenster mal 2 von der Oberfläche = 3).
## Zusatz-Maßstab für eine Fläche, die über UI_SKALA hinaus vergrößert ist (z. B. die [Tab]-Liste am Handy) – nur
## während deren Zeichnen gesetzt, damit die Schrift in der echten Größe gerendert wird (scharf statt gestreckt).
static var zusatz := 1.0


## Kleinste Schriftgröße beim Zeichnen: Menüs und Tafeln setzen sie am Handy für die Dauer ihres Zeichnens auf
## lesbar(0) und danach wieder auf 0. Am PC bleibt sie 0.
const HANDY_SCHRIFT := 11
static var mindest := 0


## Schriftgröße, die am Handy noch lesbar ist (am PC unverändert).
static func lesbar(groesse: int) -> int:
	return maxi(groesse, HANDY_SCHRIFT) if Touch.ohne_maus() else groesse


static func skala() -> float:
	var st := 1.0
	var baum := Engine.get_main_loop() as SceneTree
	if baum != null and baum.root != null:
		var soll := Vector2(baum.root.content_scale_size)
		if soll.x > 0.0 and soll.y > 0.0:
			st = minf(baum.root.size.x / soll.x, baum.root.size.y / soll.y)
	return UI_SKALA * maxf(st, 0.01) * zusatz


## Schriftgröße in Bildschirmpixeln: das nächste Vielfache von 25 (mindestens 25).
## Weicht das Raster mehr als 20 % ab (z. B. 720p/768p-Laptops, kleine Fenster, 1440p), lieber die echte Größe –
## sonst läuft Text über seinen Platz hinaus.
static func _roh(groesse: int) -> int:
	var ideal := maxi(groesse, mindest) * skala()
	var r := _raster()
	var raster := r * maxi(1, roundi(ideal / r))
	if absf(raster - ideal) > ideal * 0.2 or (mindest > 0 and raster < ideal):
		return maxi(1, roundi(ideal))
	return raster


## Außerhalb des 25er-Rasters geglättet zeichnen – ungeglättet verlieren die Buchstaben Pixel („T“ wird zu „B“).
static var _schrift_weich: Font = null
static func schrift_fuer(roh: int) -> Font:
	if holo or roh % RASTER == 0 or not (schrift() is FontFile):
		return schrift()
	if _schrift_weich == null:
		var ff := (schrift() as FontFile).duplicate() as FontFile
		ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		ff.oversampling = 0.0
		_schrift_weich = ff
	# Fenster kleiner als die Grundgröße (Handy ohne hohe Pixeldichte): nicht noch einmal verkleinert rastern, sonst matscht es
	var fein := 1.0 if skala() < UI_SKALA * zusatz else 0.0
	if _schrift_weich.oversampling != fein:
		_schrift_weich.oversampling = fein
	return _schrift_weich


static func breite(text: String, groesse: int) -> float:
	return schrift_fuer(_roh(groesse)).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _roh(groesse)).x / skala()


## Äußere Zeichen-Verschiebung (sichere Ränder am iPhone): Wer mit draw_set_transform_matrix(ebene) zeichnet,
## setzt sie hier, damit Texte mitwandern. Sonst Identität.
static var ebene := Transform2D.IDENTITY


## Prüfwerkzeug (werkzeuge/terminaltest.gd) – solange ein Array, merkt schreibe()/absatz() je Text
## [CanvasItem-ID, Text, Rect2 (sichtbare Zeilenhöhe), Größe].
static var protokoll: Variant = null


## Text, dessen Großbuchstaben senkrecht um `links_mitte.y` stehen. Gibt die Breite zurück.
static func schreibe(ci: CanvasItem, links_mitte: Vector2, text: String, groesse: int, farbe: Color) -> float:
	var roh := _roh(groesse)
	var f := schrift_fuer(roh)
	var sk := skala()
	if protokoll is Array:
		var hoch := (f.get_ascent(roh) - f.get_descent(roh) * 0.2) / sk * 0.78
		(protokoll as Array).append([ci.get_instance_id(), text, Rect2(links_mitte.x, links_mitte.y - hoch / 2.0, breite(text, groesse), hoch), maxi(groesse, mindest)])
	var basis := Vector2(links_mitte.x, links_mitte.y + (f.get_ascent(roh) - f.get_descent(roh)) / 2.0 / sk)
	basis = (basis * sk).round() / sk   # auf ganze Bildschirmpixel
	ci.draw_set_transform_matrix(ebene * Transform2D(0.0, Vector2(1.0 / sk, 1.0 / sk), 0.0, basis))
	ci.draw_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, roh, farbe)
	ci.draw_set_transform_matrix(ebene)
	return breite(text, groesse)


static func schreibe_mittig(ci: CanvasItem, mitte: Vector2, text: String, groesse: int, farbe: Color) -> void:
	schreibe(ci, Vector2(mitte.x - breite(text, groesse) / 2.0, mitte.y), text, groesse, farbe)


## Mehrzeiliger Text ab `oben_links` (obere Kante der ersten Zeile).
static func absatz(ci: CanvasItem, oben_links: Vector2, text: String, weite: float, groesse: int, farbe: Color) -> void:
	var roh := _roh(groesse)
	var f := schrift_fuer(roh)
	var sk := skala()
	var start := ((oben_links + Vector2(0, f.get_ascent(roh) / sk)) * sk).round() / sk
	if protokoll is Array:
		(protokoll as Array).append([ci.get_instance_id(), text, Rect2(oben_links, absatz_groesse(text, weite, groesse)), maxi(groesse, mindest)])
	ci.draw_set_transform_matrix(ebene * Transform2D(0.0, Vector2(1.0 / sk, 1.0 / sk), 0.0, start))
	ci.draw_multiline_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, weite * sk, roh, -1, farbe)
	ci.draw_set_transform_matrix(ebene)


## Vorgabe Paul: Lichtterminal – nichts zu lang – größte Schrift von `groesse` bis `kleinste`, mit der `text` in `weite`
## passt; [Größe, Text] – passt es auch so nicht, wird der Text mit „…“ gekürzt.
static func passend(text: String, weite: float, groesse: int, kleinste: int = 12) -> Array:
	for gr in range(groesse, kleinste - 1, -1):
		if breite(text, gr) <= weite:
			return [gr, text]
	var t := text
	while t.length() > 1 and breite(t + "…", kleinste) > weite:
		t = t.left(t.length() - 1)
	return [kleinste, t.strip_edges() + "…"]


## Wie schreibe(), aber höchstens `weite` breit (siehe passend()).
static func schreibe_passend(ci: CanvasItem, links_mitte: Vector2, text: String, weite: float, groesse: int, farbe: Color, kleinste: int = 12) -> float:
	var p := passend(text, weite, groesse, kleinste)
	return schreibe(ci, links_mitte, str(p[1]), int(p[0]), farbe)


## Absatz in einem Kasten `weite` × `hoehe`: die größte Schrift bis `kleinste`, mit der er hineinpasst.
static func absatz_passend(ci: CanvasItem, oben_links: Vector2, text: String, weite: float, hoehe: float, groesse: int, farbe: Color, kleinste: int = 12) -> void:
	var gr := groesse
	while gr > kleinste and absatz_groesse(text, weite, gr).y > hoehe:
		gr -= 1
	absatz(ci, oben_links, text, weite, gr, farbe)


static func absatz_groesse(text: String, weite: float, groesse: int) -> Vector2:
	var sk := skala()
	return schrift_fuer(_roh(groesse)).get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, weite * sk, _roh(groesse)) / sk


## Rechteck mit abgeschrägten Ecken (Fase `e`).
static func fase(r: Rect2, e: float) -> PackedVector2Array:
	e = clampf(e, 0.0, minf(r.size.x, r.size.y) / 2.0)
	var a := r.position
	var b := r.end
	return PackedVector2Array([
		Vector2(a.x + e, a.y), Vector2(b.x - e, a.y), Vector2(b.x, a.y + e), Vector2(b.x, b.y - e),
		Vector2(b.x - e, b.y), Vector2(a.x + e, b.y), Vector2(a.x, b.y - e), Vector2(a.x, a.y + e)])


## Metallplatte: Rahmen, Kante, Fläche.
static func platte(ci: CanvasItem, r: Rect2, e: float = 3.0, innen: Color = METALL_DUNKEL, rand: Color = RAHMEN) -> void:
	if r.size.x < 6.0 or r.size.y < 6.0:
		return   # noch nicht ausgemessen (erstes Bild)
	ci.draw_colored_polygon(fase(r, e), rand)
	ci.draw_colored_polygon(fase(r.grow(-1.0), maxf(e - 0.4, 0.0)), METALL)
	ci.draw_colored_polygon(fase(r.grow(-2.0), maxf(e - 0.8, 0.0)), innen)


## Bild (z. B. Bausymbol) mittig um `mitte`, jeder Bildpunkt genau `bildpunkt` Bildschirmpixel groß und auf ganze
## Bildschirmpixel gelegt – so bleibt es scharf, egal wie die Oberfläche skaliert ist.
static func bild(ci: CanvasItem, tex: Texture2D, mitte: Vector2, bildpunkt: int, farbe: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var sk := skala()
	var g := tex.get_size() * float(bildpunkt) / sk
	var o := ((mitte - g / 2.0) * sk).round() / sk
	ci.draw_texture_rect(tex, Rect2(o, g), false, farbe)


## Kleines Preisschild unter einer Kachel.
static func preisschild(ci: CanvasItem, mitte: Vector2, text: String, farbe: Color) -> void:
	var w := breite(text, KLEIN) + 6.0
	var r := Rect2(Vector2(roundf(mitte.x - w / 2.0), roundf(mitte.y - 4.5)), Vector2(roundf(w), 9.0))
	platte(ci, r, 1.0, SCHILD_GRUND, SCHILD_RAND)
	schreibe_mittig(ci, r.get_center(), text, KLEIN, farbe)


## Sechseck mit Spitze oben.
static func sechseck(m: Vector2, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([m + Vector2(0, -h / 2.0), m + Vector2(w / 2.0, -h / 4.0), m + Vector2(w / 2.0, h / 4.0),
		m + Vector2(0, h / 2.0), m + Vector2(-w / 2.0, h / 4.0), m + Vector2(-w / 2.0, -h / 4.0)])


## Hologramm-Sprache für alles, was „aus Brakks Sicht“ eingeblendet wird (Startmenü, Tafeln, Fenster
## im Spiel): durchscheinendes Lila mit Abtastzeilen, abgeschrägte Ecken, helle Eckpunkte, Reiter mit Doppelkante,
## Anschlussknoten, ab und zu ein kurzer Bildfehler. Vorher nur im Startmenü (startmenue.gd _male_holo).
const HOLO := Color("8a5cff")          # Technoclan-Lila
const HOLO_HELL := Color("c9a8ff")
const HOLO_TEXT := Color("c8f4ff")     # Text: Cyan/Weiß


## Umriss einer Holo-Fläche: Schräge `c` oben links und unten rechts.
static func holo_umriss(r: Rect2, c: float) -> PackedVector2Array:
	var p0 := r.position
	var p1 := r.end
	return PackedVector2Array([Vector2(p0.x + c, p0.y), Vector2(p1.x, p0.y), Vector2(p1.x, p1.y - c),
		Vector2(p1.x - c, p1.y), Vector2(p0.x, p1.y), Vector2(p0.x, p0.y + c)])


## Hologramm-Tafel (30.11. im Startmenü entstanden, Vorbild Sci-Fi-HUD-Rahmen). `zeit` in Sekunden (Echtzeit) treibt
## Flimmern, Streifen und Bildfehler; `knoten` zeichnet links den Anschlussknoten (dort kommt im Menü der Strahl an).
## `farbe` färbt die ganze Tafel um (z. B. Rot für „Gefallen“; Lila bleibt wie bisher), `ruhig` lässt
## Flimmern, wandernden Streifen und Bildfehler weg.
static func holo_tafel(ci: CanvasItem, r: Rect2, alpha: float, zeit: float, knoten: bool = true, farbe: Color = HOLO, ruhig: bool = false) -> void:
	if r.size.x < 6.0 or r.size.y < 6.0:
		return
	var schein := HOLO
	var hell := HOLO_HELL
	var text := HOLO_TEXT
	var grund_o := Color(0.2, 0.11, 0.4)
	var grund_u := Color(0.07, 0.04, 0.18)
	if farbe != HOLO:
		schein = farbe
		hell = farbe.lightened(0.45)
		text = farbe.lightened(0.75)
		grund_o = farbe.darkened(0.62)
		grund_u = farbe.darkened(0.86)
	var flimmern := 1.0 if ruhig else 0.9 + 0.1 * sin(zeit * 23.0) * sin(zeit * 7.3)
	var a := alpha * flimmern
	var c := minf(12.0, minf(r.size.x, r.size.y) * 0.25)   # Schräge
	var p0 := r.position
	var p1 := r.end
	var umriss := holo_umriss(r, c)
	# Schein nach außen
	for i in 3:
		var g := PackedVector2Array()
		var m := r.get_center()
		for q: Vector2 in umriss:
			g.append(q + (q - m).sign() * (2.0 + i * 2.0))
		g.append(g[0])
		ci.draw_polyline(g, Color(schein, 0.05 * a * (3 - i)), 2.0)
	# Grund: Verlauf von oben (heller) nach unten
	var farben := PackedColorArray()
	for q: Vector2 in umriss:
		var f := (q.y - p0.y) / r.size.y
		farben.append(Color(grund_o, 0.42 * a).lerp(Color(grund_u, 0.56 * a), f))
	ci.draw_polygon(umriss, farben)
	# Abtastzeilen und wandernder Streifen (innerhalb, Schrägen ausgespart)
	var y := p0.y + 2.0
	while y < p1.y - 2.0:
		var links := p0.x + maxf(0.0, c - (y - p0.y)) + 1.0
		var rechts := p1.x - maxf(0.0, c - (p1.y - y)) - 1.0
		ci.draw_rect(Rect2(links, y, rechts - links, 1.0), Color(hell, 0.035 * a))
		y += 3.0
	var band := p0.y + fposmod(zeit * 22.0, r.size.y + 30.0) - 15.0
	var bo := maxf(band, p0.y + c)
	var bu := minf(band + 12.0, p1.y - c)
	if bu > bo and not ruhig:
		ci.draw_rect(Rect2(p0.x + 1.0, bo, r.size.x - 2.0, bu - bo), Color(hell, 0.04 * a))
	if fposmod(zeit, 3.7) < 0.08 and not ruhig:   # Bildfehler
		var gy := p0.y + c + fposmod(floorf(zeit / 3.7) * 37.0, maxf(1.0, r.size.y - 2.0 * c))
		ci.draw_rect(Rect2(p0.x + 6.0, gy, r.size.x - 12.0, 1.0), Color(text, 0.25 * a))
	# Kontur
	var kontur := umriss.duplicate()
	kontur.append(umriss[0])
	ci.draw_polyline(kontur, Color(hell, 0.5 * a), 1.0)
	# Doppelkante oben: heller Reiter vom Schrägen-Ende bis 40 %, dann Stufe nach unten
	var rw := r.size.x * 0.4
	ci.draw_polyline(PackedVector2Array([Vector2(p0.x + c + 2.0, p0.y + 3.0), Vector2(p0.x + rw, p0.y + 3.0),
		Vector2(p0.x + rw + 4.0, p0.y + 1.0)]), Color(text, 0.85 * a), 1.0)
	ci.draw_rect(Rect2(p0.x + c, p0.y - 1.0, rw - c, 1.0), Color(text, 0.9 * a))
	# Schraffur oben rechts und unten links
	for k in 5:
		var sx := p1.x - 10.0 - k * 4.0
		ci.draw_line(Vector2(sx, p0.y - 3.0), Vector2(sx + 2.0, p0.y - 1.0), Color(hell, 0.7 * a), 1.0)
		var ux := p0.x + 8.0 + k * 4.0
		ci.draw_line(Vector2(ux, p1.y + 1.0), Vector2(ux + 2.0, p1.y + 3.0), Color(hell, 0.7 * a), 1.0)
	# Eckpunkte hell auf den Schrägen
	ci.draw_rect(Rect2(Vector2(p0.x + c - 1.0, p0.y - 1.0), Vector2(2, 2)), Color(Color.WHITE, a))
	ci.draw_rect(Rect2(Vector2(p1.x - c - 1.0, p1.y - 1.0), Vector2(2, 2)), Color(Color.WHITE, a))
	if not knoten:
		return
	# Anschlussknoten links: Ring mit kurzer Leitung zur Tafel
	var k_ort := holo_knoten(r)
	ci.draw_line(k_ort + Vector2(3.0, 0.0), Vector2(p0.x, k_ort.y), Color(hell, 0.7 * a), 1.0)
	ci.draw_arc(k_ort, 2.5, 0.0, TAU, 12, Color(text, 0.9 * a), 1.0)
	ci.draw_rect(Rect2(k_ort - Vector2(0.5, 0.5), Vector2.ONE), Color(Color.WHITE, a))


## Anschlussknoten links an einer Holo-Tafel.
static func holo_knoten(r: Rect2) -> Vector2:
	return Vector2(r.position.x - 9.0, r.position.y + minf(r.size.y * 0.5, 40.0)).round()


## kleines Holo-Feld (Wert, Eingabe, Knopf) – lila Grund, feine Kante, Schräge oben links und unten
## rechts, heller Eckpunkt. `an` = markiert/unter der Maus (heller). 01.12. (Block B): `kante` färbt die Kante
## (z. B. Signalgelb für die Rang-Pille); ohne Angabe Lila/Cyan wie bisher.
static func holo_feld(ci: CanvasItem, r: Rect2, an: bool = false, farbe: Color = HOLO, kante: Color = Color(0, 0, 0, 0)) -> void:
	if r.size.x < 4.0 or r.size.y < 4.0:
		return
	var c := minf(4.0, minf(r.size.x, r.size.y) * 0.3)
	var u := holo_umriss(r, c)
	ci.draw_colored_polygon(u, Color(farbe, 0.30 if an else 0.14))
	var k := u.duplicate()
	k.append(u[0])
	var kf: Color = (HOLO_TEXT if an else HOLO_HELL) if kante.a <= 0.0 else kante
	ci.draw_polyline(k, Color(kf, 0.85 if an else (0.45 if kante.a <= 0.0 else 0.7)), 1.0)
	ci.draw_rect(Rect2(r.position.x + c - 1.0, r.position.y - 1.0, 2.0, 2.0), Color(Color.WHITE, 0.9 if an else 0.5))


## Doppelkante über einem Holo-Feld (Reiter, Kachel) in der Akzentfarbe – lange Linie dicht über der
## Kante, kurze darüber. Braucht 5 UI-Pixel Platz über dem Feld.
static func holo_doppelkante(ci: CanvasItem, r: Rect2, farbe: Color, alpha: float = 1.0) -> void:
	ci.draw_rect(Rect2(r.position.x + 5.0, r.position.y - 3.0, r.size.x - 10.0, 1.0), Color(farbe, 0.9 * alpha))
	ci.draw_rect(Rect2(r.position.x + 8.0, r.position.y - 5.0, roundf(r.size.x * 0.4), 1.0), Color(farbe, 0.5 * alpha))


## Text in der Holo-Schrift („Brakk Holo Hoch“, für Titel, Namen und Menüeinträge); gibt die Breite zurück.
static func titel(ci: CanvasItem, links_mitte: Vector2, text: String, groesse: int, farbe: Color) -> float:
	holo = true
	var w := schreibe(ci, links_mitte, text, groesse, farbe)
	holo = false
	return w


static func titel_breite(text: String, groesse: int) -> float:
	holo = true
	var w := breite(text, groesse)
	holo = false
	return w


## Holo-Tafel mit dunklem Grund – für alles, was über dem hellen Spielfeld steht.
static func holo_insel(ci: CanvasItem, r: Rect2, zeit: float, alpha: float = 1.0, farbe: Color = HOLO, ruhig: bool = false) -> void:
	if r.size.x < 6.0 or r.size.y < 6.0:
		return
	ci.draw_colored_polygon(holo_umriss(r, minf(12.0, minf(r.size.x, r.size.y) * 0.25)), Color(0.04, 0.02, 0.1, 0.72 * alpha))
	holo_tafel(ci, r, alpha, zeit, false, farbe, ruhig)


## kleine Holo-Pille mit dunklem Grund (Meldung, Hinweis am Feld) in der Farbe ihrer Aussage.
static func holo_pille(ci: CanvasItem, r: Rect2, farbe: Color, alpha: float = 1.0) -> void:
	if r.size.x < 6.0 or r.size.y < 6.0:
		return
	ci.draw_colored_polygon(holo_umriss(r, minf(4.0, minf(r.size.x, r.size.y) * 0.3)), Color(0.04, 0.02, 0.1, 0.8 * alpha))
	holo_feld(ci, r, false, farbe, Color(farbe, 0.9 * alpha))


## handgesetzte Glyphe ('#' = Farbe), ein UI-Pixel je Zeichen, um `mitte` auf ganze Pixel gelegt.
static func glyphe(ci: CanvasItem, zeilen: Array, mitte: Vector2, farbe: Color) -> void:
	var o := (mitte - Vector2((zeilen[0] as String).length(), zeilen.size()) / 2.0).floor()
	for y in zeilen.size():
		var z: String = zeilen[y]
		for x in z.length():
			if z[x] == "#":
				ci.draw_rect(Rect2(o + Vector2(x, y), Vector2.ONE), farbe)


## Pixelsymbole als kleine Bitmaps: '#' = Farbe, '+' = dunkler, '*' = heller, '.' = leer.
const SYMBOLE := {
	"herz": [
		".##.##.",
		"#*#####",
		"#######",
		".#####.",
		"..###..",
		"...#...",
	],
	"muenze": [
		"..###..",
		".#*###.",
		"##+#+##",
		"##+#+##",
		"##+#+##",
		".#####.",
		"..###..",
	],
	"fabrik": [
		"...........",
		".##........",
		".##........",
		".##..#..#..",
		".##.##.##.#",
		".##########",
		".####++####",
		".####++####",
	],
	"wall": [
		"...........",
		"####.######",
		"+++++++++++",
		"######.####",
		"+++++++++++",
		"####.######",
		"+++++++++++",
	],
	"stellung": [
		".....#.....",
		"....###....",
		".....#.....",
		"..#######..",
		"###########",
		"+++++++++++",
		"###########",
		"+++++++++++",
	],
	"turm": [
		"...#.#.#...",
		"...#####...",
		"....###....",
		"....#*#....",
		"....###....",
		"....###....",
		"...#####...",
		"..#######..",
	],
	"batterie": [
		"...........",
		"......#####",
		"....####...",
		"..######...",
		".########..",
		".##*#####..",
		"..#....#...",
	],
	"tor": [
		"###########",
		"##+.....+##",
		"##.......##",
		"##.......##",
		"##.......##",
		"##.......##",
	],
	"panzer": [
		".#########.",
		".####+####.",
		".####+####.",
		".####+####.",
		"..###+###..",
		"...##+##...",
		"....###....",
	],
	"brakk": [
		".....#.....",
		"....###....",
		"###########",
		".#########.",
		"..#######..",
		".####.####.",
		".##.....##.",
	],
	"buch": [
		"###.###",
		"#*#.#*#",
		"#*#.#*#",
		"#*#.#*#",
		"###.###",
	],
	"band": [
		"##..###",
		".......",
		"###.##.",
		".......",
		"#######",
	],
	"raster": [
		"#.#.#",
		".....",
		"#.#.#",
		".....",
		"#.#.#",
	],
	"balken": [
		"#....",
		"#.#..",
		"#.#.#",
		"#.#.#",
		"#####",
	],
	"menue": [
		"#####",
		".....",
		"#####",
		".....",
		"#####",
	],
	"schloss": [   # gesperrter Modus im Startmenü
		"..###..",
		".#...#.",
		".#...#.",
		"#######",
		"###+###",
		"###+###",
		"#######",
	],
	"play": [
		"#....",
		"###..",
		"#####",
		"###..",
		"#....",
	],
	# Symbolknöpfe im Startmenü (Platzhalter bis zum 30.11.)
	"kopf": [
		"...###...",
		"..#####..",
		"..##*##..",
		"..#####..",
		"...###...",
		".#######.",
		"####*####",
		"#########",
	],
	"buch_offen": [
		"##.....##",
		"#*##.##*#",
		"#**#.#**#",
		"#*##.##*#",
		"#**#.#**#",
		"#########",
		"...+++...",
	],
	"zahnrad": [
		"....#....",
		".#.###.#.",
		"..#####..",
		".##...##.",
		"###...###",
		".##...##.",
		"..#####..",
		".#.###.#.",
		"....#....",
	],
	"tuer": [
		"#######",
		"#+++++#",
		"#+++++#",
		"#+++++#",
		"#+++*+#",
		"#+++++#",
		"#+++++#",
		"#######",
	],
}


static func symbol(ci: CanvasItem, art: String, mitte: Vector2, px: float, farbe: Color) -> void:
	var b: Array = SYMBOLE.get(art, [])
	if b.is_empty():
		return
	var w := (b[0] as String).length()
	var h := b.size()
	var o := (mitte - Vector2(w, h) * px / 2.0).round()
	for y in h:
		var zeile: String = b[y]
		for x in zeile.length():
			var c := zeile[x]
			if c == ".":
				continue
			var f := farbe
			if c == "+":
				f = farbe.darkened(0.45)
			elif c == "*":
				f = farbe.lightened(0.55)
			ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), f)


## Knopf ohne eigene Godot-Optik: Er zeichnet sich selbst (Kachel, Emblem), Text und Rahmen von Godot bleiben unsichtbar.
static func leerer_knopf(b: Button) -> void:
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	b.focus_mode = Control.FOCUS_NONE   # sonst löst die Leertaste den zuletzt geklickten Knopf aus
