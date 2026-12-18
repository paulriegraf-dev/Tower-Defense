class_name BrakkWaffenbild
extends RefCounted
## Brakks Pistolen und die Lichtklinge nach dem neuen Brakk-Design (PixelLab, `assets/neu/ego/g/`).
## Je Pistole ein Streifen aus 9 Bildern zu 64×96: 0 Ruhe · 1–4 Rückstoß · 5–7 Laden (Ladestrahl) · 8 Überhitzt.
## Die linke Pistole wird wie bisher gespiegelt gezeichnet. Jede Pistole bringt ihre Anker mit (Mündung, Laufspitze
## für das Ladelicht, Handkante für Leben/EXP bzw. Schaden/s im Layout „an den Händen“, Glyphen-Anker), die
## BrakkAnzeige, BrakkHolo und der 3D-Startpunkt des Schusses lesen. Fehlt ein Bild, gilt das alte (Rückfall).
## Bewegung per Code: Laufen wippt und rollt beide Hände versetzt, im Nachschwung stärker; in der Luft sinken die Hände,
## bei der Landung federn sie; Tumble schwingt die Hände mit; Schuss = Rückstoßbild, Hochreißen, kleiner Bildstoß und
## Mündungslicht auf der Hand; Ladestrahl = Ladebilder, beide Hände ziehen zur Mitte.
## Teil der Ego-Sicht (`ego.waffen`, angelegt in EgoModus._init). Nur Brakk am PC.

const LINKS := "res://assets/neu/ego/g/pistole_links.png"
const RECHTS := "res://assets/neu/ego/g/pistole_rechts.png"
const KLINGE := "res://assets/neu/ego/g/klinge.png"
const ZELLE := Vector2(64, 96)
const RUHE := 0
const RUECK := 1          # 1..4
const LADEN := 5          # 5..7
const HEISS := 8
const RUECK_SEK := 0.16   # so lange laufen die vier Rückstoßbilder

## Anker in Bildpunkten des 64×96-Bilds (links: im ungespiegelten Bild).
const ANKER := {
	"links": {"muendung": Vector2(16, 14), "spitze": Vector2(17, 13), "hand": [Vector2(57, 84), Vector2(53, 52)],
		"glyphen": Vector2(17, 10), "griff": Vector2(38, 66)},
	"rechts": {"muendung": Vector2(44, 44), "spitze": Vector2(14, 18), "dps": Vector2(58, 66), "griff": Vector2(40, 68)},
}
## Lichtklinge: 0–2 Ziehen, 3–4 Halten, 5–8 Schlag (Bild 3, gedreht). Griff = Drehpunkt beim Schlag.
const KLINGE_GRIFF := Vector2(44, 62)

## Vorgabe Paul: „Arme abgeschnitten“ – Die Bilder enden rechts bei x = 57 und unten bei y = 89 mitten im Unterarm.
## Der Ärmel läuft deshalb als eigenes Bild schräg aus dem Bildschirm. Je Waffe: Oberkante an der Schnittkante, Dicke
## (senkrecht), Farben quer über den Arm [bis Anteil, Farbe] – aus den Bildern abgelesen.
const ARM_ECKE := Vector2(57, 89)
const ARM_STEIGUNG := 1.7
const ARM_URSPRUNG := Vector2(40, 64)
const ARM_GROESSE := Vector2i(88, 112)
const ARM_RAND := Color("0b0a10")
const ARM := {
	"links": [72.0, 34.0, [[0.12, Color("644170")], [0.24, Color("b08fb0")], [0.4, Color("644170")], [0.74, Color("4a3150")], [0.78, Color("170720")], [1.0, Color("28153e")]]],
	"rechts": [78.0, 32.0, [[0.12, Color("333e48")], [0.26, Color("8a949f")], [0.58, Color("5c636b")], [0.74, Color("333e48")], [0.78, Color("0b0a10")], [1.0, Color("333e48")]]],
	"klinge": [81.0, 31.0, [[0.7, Color("4a3150")], [0.96, Color("28153e")], [1.0, Color("1b1a28")]]],
}

## Leuchtteile (Hitzeanzeige): Mitte und Radius der Linse, oberste und unterste Zeile der Füllung.
const LINSE := {"links": Vector2(46.5, 50.5), "rechts": Vector2(45, 44.5)}
const LINSE_R := {"links": 5.5, "rechts": 10.0}
const LICHT_Y := {"links": Vector2(17, 57), "rechts": Vector2(14, 56)}

var ego: EgoModus
var _licht := {}              # "links"/"rechts" -> ImageTexture (Schablone der Leuchtteile)
var _arme := {}               # "links"/"rechts"/"klinge" -> ImageTexture
var _tex := {}                # "links"/"rechts" -> Texture2D oder null
var _klinge: Array = []       # [Hand, Klinge] (Klinge weiß, wird in Ringfarbe getönt)
var _geladen := false
var schuss_ms := [-100000, -100000]
var muendung_bild := [Vector2.INF, Vector2.INF]   # Mündung auf dem Bildschirm (zuletzt gezeichnet), für den 3D-Schuss
const SPUR_K := 1.6           # G4b: Klingenspur-Sheet in Waffen-Bildpunkten
var _spur_ms := -1
var _spur_seite := 1
var _letzt_schlag_t := -1.0


func _init(e: EgoModus) -> void:
	ego = e


func _laden() -> void:
	if _geladen:
		return
	_geladen = true
	for s: String in ["links", "rechts"]:
		var p: String = LINKS if s == "links" else RECHTS
		_tex[s] = load(p) if ResourceLoader.exists(p) else null
	for s: String in _tex:
		if _tex[s] != null:
			_tex[s] = _geputzt(s, (_tex[s] as Texture2D).get_image())
	for s: String in (["links", "rechts"] if _tex["links"] != null and _tex["rechts"] != null else []):
		_licht[s] = _licht_bild(s, (_tex[s] as Texture2D).get_image())
	for s: String in ARM:
		_arme[s] = _arm_bild(s)
	if ResourceLoader.exists(KLINGE):
		_klinge = _teile_klinge((load(KLINGE) as Texture2D).get_image())


## Neue Pistolen da (beide)? Nur dann gelten die neuen Anker.
func da() -> bool:
	_laden()
	return _tex.get("links") != null and _tex.get("rechts") != null


## Der weiße Fleck vor der rechten Waffe (Rückstoß, Laden, überhitzt) ist im Bild links und oben abgeschnitten und stand als
## Viereck da. Weg damit: alles Helle, das von außen erreichbar ist (die Waffe selbst hat eine dunkle Kante). Dazu einzelne
## grelle Magenta-Punkte (Reste des Freistellens) in die Waffenfarbe.
func _geputzt(s: String, img: Image) -> ImageTexture:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.r > 0.6 and c.b > 0.6 and c.g < 0.25:
				img.set_pixel(x, y, Color("644170"))
	for nr in (range(1, 9) if s == "rechts" else []):
		for p: Vector2i in _von_aussen(img, Rect2i(nr * int(ZELLE.x), 0, 22, 22)):
			img.set_pixelv(p, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


func _arm_bild(s: String) -> ImageTexture:
	var oben: float = ARM[s][0]
	var dicke: float = ARM[s][1]
	var img := Image.create(ARM_GROESSE.x, ARM_GROESSE.y, false, Image.FORMAT_RGBA8)
	for y in ARM_GROESSE.y:
		for x in ARM_GROESSE.x:
			var p := ARM_URSPRUNG + Vector2(x, y)
			if p.x <= ARM_ECKE.x and p.y <= ARM_ECKE.y:
				continue
			var v := p.y - oben - (p.x - ARM_ECKE.x) * ARM_STEIGUNG
			if v < -2.0 or v > dicke + 2.0:
				continue
			var u := v / dicke
			var farbe := ARM_RAND
			if u > 0.0 and u < 1.0:
				for f: Array in ARM[s][2]:
					if u <= float(f[0]):
						farbe = f[1]
						break
				# Falten bzw. Plattenkanten quer über den Arm, gewölbt
				var laengs := (p.x - ARM_ECKE.x) * 0.5 + (p.y - oben) * 0.86 - 16.0 * u + 10.0 * (u - 0.5) * (u - 0.5)
				var q := fposmod(laengs, 15.0)
				if q < 1.2:
					farbe = farbe.darkened(0.45)
				elif q < 2.4:
					farbe = farbe.lightened(0.12)
			img.set_pixel(x, y, farbe)
	return ImageTexture.create_from_image(img)


## Ärmel unter der Waffe; `o` = linke obere Ecke des Waffenbilds im Zeichenraum.
func arm_zeichnen(s: String, o: Vector2, px: float) -> void:
	ego._bild.draw_texture_rect(_arme[s], Rect2(o + ARM_URSPRUNG * px, Vector2(ARM_GROESSE) * px), false)


## Ladestrahl lädt – Licht hinter der Laufspitze aus Waffen-Bildpunkten (vorher ein runder Fleck davor):
## Funken strömen hinein, der Kern wächst, voll geladen strahlt ein Stern.
func ladelicht(m: Vector2, px: float, glut: float, farbe: Color) -> void:
	var ci := ego._bild
	var t := Time.get_ticks_msec() / 1000.0
	for i in 3:
		ci.draw_circle(m, (4.0 + 5.0 * glut + i * 2.5) * px, Color(farbe, 0.07 * glut))
	for k in 8:
		var a := fmod(t * 1.8 + k / 8.0, 1.0)
		var w := k * TAU / 8.0 + t * 0.9
		var q := (Vector2(cos(w), sin(w)) * (1.0 - a) * (9.0 + 7.0 * glut)).round()
		ci.draw_rect(Rect2(m + (q - Vector2(0.5, 0.5)) * px, Vector2(px, px)), Color(farbe.lightened(0.4), 0.9 * a))
	var r := 1.5 + 3.5 * glut
	for y in range(-5, 6):
		for x in range(-5, 6):
			var d := Vector2(x, y).length() / r
			if d <= 1.0:
				ci.draw_rect(Rect2(m + (Vector2(x, y) - Vector2(0.5, 0.5)) * px, Vector2(px, px)), Color.WHITE if d < 0.5 else (farbe.lightened(0.35) if d < 0.8 else Color(farbe, 0.7)))
	if glut >= 1.0:
		var lang := 9 if fmod(t, 0.2) < 0.1 else 7
		for i in range(4, lang):
			for s: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				ci.draw_rect(Rect2(m + (s * i - Vector2(0.5, 0.5)) * px, Vector2(px, px)), Color(farbe.lightened(0.5), 1.0 - (i - 3) / 7.0))


## Vorgabe Paul: „Teil der Waffe, nicht angeklebt“ – Die Leuchtteile der Waffe SIND die Hitzeanzeige. Linse,
## Lichtschlitze und Trommel färben sich von unten nach oben um (blau → lila → orange → rot), ab der Hälfte glüht dazu der
## Lauf. Gesperrt pulst alles rot, sinkt mit der Sperre zurück, und an der Spitze steigt Dampf auf.
func hitze_zeichnen(rechts: bool, ziel: Rect2, quelle: Rect2, px: float, h: float, gesperrt: bool) -> void:
	if h <= 0.02 and not gesperrt:
		return
	var ci := ego._bild
	var ms := Time.get_ticks_msec()
	var puls := 0.5 + 0.5 * sin(ms / 70.0)
	var glut := 0.35 + 0.3 * puls if gesperrt else 0.45 * smoothstep(0.45, 1.0, h)
	if glut > 0.0:   # der Lauf glüht, von der Spitze zum Griff in Stufen schwächer
		for i in 4:
			var y0 := i * 14.0 + (6.0 if rechts else 4.0)
			ci.draw_texture_rect_region(textur(rechts), Rect2(ziel.position + Vector2(0, y0) * px, Vector2(ziel.size.x, 14.0 * px)),
				Rect2(quelle.position + Vector2(0, y0), Vector2(quelle.size.x, 14.0)), Color(2.4, 0.75, 0.4, glut * (1.0 - i * 0.24)))
	var s := "rechts" if rechts else "links"
	var spanne: Vector2 = LICHT_Y[s]
	var oben := roundf(lerpf(spanne.y, spanne.x, clampf(h, 0.0, 1.0)))
	var farbe := BrakkHolo.hitze_farbe(1.0 if gesperrt else h)
	if gesperrt:
		farbe = farbe.lerp(Color("ffb060"), puls * 0.6)
	_licht_teil(s, ziel, quelle, px, oben, spanne.y, farbe)
	_licht_teil(s, ziel, quelle, px, oben, oben + 1.0, farbe.lightened(0.6))   # Oberkante der Füllung
	if gesperrt:
		var m: Vector2 = ziel.position + (anker(rechts, "spitze") as Vector2) * px
		for k in 7:
			var q := fmod(ms / 1000.0 * 0.8 + k / 7.0, 1.0)
			var p := (Vector2(sin(ms / 400.0 + k * 1.7) * (2.0 + 3.0 * q) + (k % 3) * 2.0, 2.0 - q * 24.0)).round()
			var gr := 2.0 + floorf(2.0 * q)
			ci.draw_rect(Rect2(m + p * px, Vector2(gr, gr) * px), Color(0.86, 0.86, 0.92, 0.55 * (1.0 - q)))


## Leuchtteile der Waffe zwischen zwei Bildzeilen einfärben.
func _licht_teil(s: String, ziel: Rect2, quelle: Rect2, px: float, von: float, bis: float, farbe: Color) -> void:
	if bis > von:
		ego._bild.draw_texture_rect_region(_licht[s], Rect2(ziel.position + Vector2(0, von) * px, Vector2(ziel.size.x, (bis - von) * px)),
			Rect2(quelle.position + Vector2(0, von), Vector2(quelle.size.x, bis - von)), farbe)


## Leuchtteile eines Streifens als weiße Schablone: cyanfarbene und orange Punkte der Waffe und die ganze Linse, ohne die
## Lichtbögen vor dem Lauf (alles Helle, das von außen erreichbar ist).
func _licht_bild(s: String, img: Image) -> ImageTexture:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var aus := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for nr in 9:
		var feld := Rect2i(nr * int(ZELLE.x), 0, int(ZELLE.x), int(ZELLE.y))
		var aussen := _von_aussen(img, feld)
		var linse: Vector2 = LINSE[s] + Vector2(feld.position)
		for y in range(0, 62):
			for x in range(feld.position.x, feld.end.x):
				var p := Vector2i(x, y)
				var c := img.get_pixelv(p)
				if c.a < 0.5 or aussen.has(p):
					continue
				var in_linse: bool = Vector2(p).distance_to(linse) <= float(LINSE_R[s]) and c.get_luminance() > 0.12
				var cyan := c.b > 0.55 and c.g > 0.55 and c.s > 0.3
				var orange := c.r > 0.7 and c.b < 0.45
				if in_linse or cyan or orange:
					var v := clampf(0.55 + 0.45 * c.v, 0.0, 1.0)
					aus.set_pixelv(p, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(aus)


## Helle oder leere Punkte, die vom Rand des Felds aus erreichbar sind.
func _von_aussen(img: Image, feld: Rect2i) -> Dictionary:
	var offen: Array[Vector2i] = [feld.position]
	var war := {}
	while not offen.is_empty():
		var p: Vector2i = offen.pop_back()
		if war.has(p) or not feld.has_point(p):
			continue
		var c := img.get_pixelv(p)
		if c.a > 0.0 and c.get_luminance() < 0.5:
			continue
		war[p] = true
		offen.append_array([p + Vector2i.LEFT, p + Vector2i.RIGHT, p + Vector2i.UP, p + Vector2i.DOWN])
	return war


func textur(rechts: bool) -> Texture2D:
	_laden()
	return _tex.get("rechts" if rechts else "links")


func anker(rechts: bool, was: String) -> Variant:
	return (ANKER["rechts" if rechts else "links"] as Dictionary).get(was)


## Welches Bild zeigt die Pistole gerade?
func bild(seite: int, glut: float, heiss: bool) -> int:
	if heiss:
		return HEISS if seite == 1 else LADEN + 2   # links ohne die aufgesetzten Flämmchen
	if glut > 0.0:
		return LADEN + mini(2, int(glut * 3.0))
	var t := float(Time.get_ticks_msec() - int(schuss_ms[seite])) / 1000.0
	if t < RUECK_SEK:
		return RUECK + mini(3, int(t / RUECK_SEK * 4.0))
	return RUHE


## Rückstoß 1..0 (für Hochreißen und Mündungslicht).
func rueck(seite: int) -> float:
	var t := float(Time.get_ticks_msec() - int(schuss_ms[seite])) / 1000.0
	return clampf(1.0 - t / RUECK_SEK, 0.0, 1.0)


func schuss(seite: int) -> void:
	schuss_ms[seite] = Time.get_ticks_msec()


## Sekunden seit dem letzten Schuss dieser Seite (für den Mündungsblitz aus dem Sheet, G4b).
func seit_schuss(seite: int) -> float:
	return float(Time.get_ticks_msec() - int(schuss_ms[seite])) / 1000.0


## Bewegung beider Hände (Bildschirmpunkte in Waffen-Bildpunkten und Drehung), je Seite: [Versatz, Winkel].
## Laufen: Wippen + Rollen, versetzt; Nachschwung (Sprint) stärker. Luft: Hände sinken beim Steigen, heben sich leicht
## beim Fallen. Tumble: Schwung zur Rollseite. Ladestrahl: zur Mitte. Schuss: kleiner Bildstoß.
func bewegung(seite: int) -> Array:
	var versatz := Vector2.ZERO
	var winkel := 0.0
	var innen := 1.0 if seite == 0 else -1.0   # links nach rechts zur Mitte, rechts nach links
	if ego._geht:
		var stark := 1.6 if ego._schwung > 0.0 else 1.0
		var ph := ego._gang * 0.5 + (PI if seite == 0 else 0.0)
		winkel += sin(ph) * 0.035 * stark
		versatz.y += (1.0 - cos(ph * 2.0)) * 0.8 * stark
	var boden := ego._boden()
	if ego.hoehe > boden + 0.01:
		versatz.y += clampf(ego.steig * 1.2, -4.0, 9.0)
	if ego._tumble >= 0.0:
		var tw := sin(clampf(ego._tumble / EgoModus.TUMBLE_DAUER, 0.0, 1.0) * PI)
		versatz += Vector2(-ego._tumble_seite * 16.0, 22.0) * tw
		winkel += -ego._tumble_seite * 0.35 * tw
	var glut := ego._glut()
	if glut > 0.0:
		versatz.x += innen * 9.0 * glut
		versatz += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * glut * 0.8   # Zittern wächst
	var r := maxf(rueck(0), rueck(1))
	if r > 0.0:
		versatz += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * r * 0.4   # Bildstoß 1–2 px
	versatz += ego.lebendig.hand()   # Atmen, Landedelle, Geste der letzten Taste
	winkel += ego.lebendig.hand_drehung()
	return [versatz, winkel]


## Klinge in Hand- und Klingen-Ebene teilen (helle, ungesättigte Bildpunkte = Licht).
func _teile_klinge(img: Image) -> Array:
	img.convert(Image.FORMAT_RGBA8)
	var hand := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var licht := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	hand.fill(Color(0, 0, 0, 0))
	licht.fill(Color(0, 0, 0, 0))
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			if c.get_luminance() > 0.62 and c.s < 0.2:
				licht.set_pixel(x, y, Color(c.v, c.v, c.v, c.a))
			else:
				hand.set_pixel(x, y, c)
	return [ImageTexture.create_from_image(hand), ImageTexture.create_from_image(licht)]


func klinge_da() -> bool:
	_laden()
	return _klinge.size() == 2


## Lichtklinge an der rechten Hand zeichnen. `auf` 0..1 (Aufbau), `schlag_t` Sekunden seit dem Schlag (-1 = keiner),
## `seite` ±1 (Schlagrichtung), `farbe` = Ringfarbe.
func klinge_zeichnen(g: Vector2, wpx: float, auf: float, schlag_t: float, seite: int, farbe: Color) -> void:
	var ci := ego._bild
	var ts := ZELLE * wpx
	var pos := Vector2(g.x * 0.80 - ts.x * 0.5, g.y - ts.y + 12.0 * wpx) + (ego._sway + Vector2(0, 7.0 * ego._delle)) * wpx
	pos.y += (1.0 - clampf(auf * 1.5, 0.0, 1.0)) * ts.y * 0.6   # kommt von unten
	if not Werte.BRAKK_KLINGE_SCHWUNG:
		schlag_t = -1.0
	var nr := 3 + (int(Time.get_ticks_msec() / 120) % 2)
	if auf < 1.0:
		nr = clampi(int(auf * 3.0), 0, 2)
	var winkel := 0.0
	# G4b: Klingenspur aus dem pixelfx-Sheet – läuft ab Schlagbeginn ihre volle Länge, auch nach dem Schlag
	var jetzt := Time.get_ticks_msec()
	if schlag_t >= 0.0 and (_letzt_schlag_t < 0.0 or schlag_t < _letzt_schlag_t):
		_spur_ms = jetzt - int((schlag_t - KLINGE_AUSHOLEN * BrakkRinge.KLINGE_SCHLAG_SEK) * 1000.0)   # Spur ab dem Schwung
		_spur_seite = seite
	_letzt_schlag_t = schlag_t
	var spur_t := float(jetzt - _spur_ms) / 1000.0
	var spur := _spur_ms >= 0 and BrakkFx.sheet("klingenspur") != null
	if spur and spur_t >= 0.0 and spur_t < BrakkFx.sheet_dauer("klingenspur"):
		var griff := pos.round() + KLINGE_GRIFF * wpx
		BrakkFx.sheet_zeichnen(ci, "klingenspur", BrakkFx.sheet_bild("klingenspur", spur_t), griff, 0.0, wpx * SPUR_K,
			Color(farbe.lightened(0.2), 0.95), griff.x > g.x * 0.5)   # Bogen läuft immer zur Bildmitte
	var bogen := Vector2.ZERO
	if schlag_t >= 0.0 and schlag_t < BrakkRinge.KLINGE_SCHLAG_SEK + KLINGE_NACH_SEK:
		var x := clampf(schlag_t / BrakkRinge.KLINGE_SCHLAG_SEK, 0.0, 1.0)
		nr = 5 + mini(3, int(x * 4.0))
		var sw := _schwung(schlag_t)
		# Immer zur Bildmitte wie die Spur: Ausholen nach rechts außen (nur wenig, sonst aus dem Bild), Schwung nach links
		winkel = -sw.x
		bogen = Vector2(-sw.y * g.x * KLINGE_BOGEN, absf(sw.y) * absf(sw.y) * ts.y * (0.12 if seite > 0 else 0.2))
		if bogen.x > 0.0:
			bogen.x *= 0.3
		pos += bogen
		# Leuchtspur: blasse Klingen auf den vorigen Winkeln (Rückfall ohne Sheet)
		for s in (0 if spur else 4):
			var ws := winkel + 0.14 * float(s + 1)
			_klinge_bild(ci, pos, ts, wpx, 3, ws, Color(farbe, 0.28 * (1.0 - float(s) / 4.0) * (1.0 - x)), false)
	_klinge_bild(ci, pos, ts, wpx, nr, winkel, farbe, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Armschwung der Klinge: x = Winkel (Bogenmaß), y = Weg des Arms quer über das Bild (-1..1).
## Ausholen (Arm zurück) → Schwung (schnell, weiter Bogen) → Nachschwung (über das Ziel hinaus, dann zurück).
const KLINGE_NACH_SEK := 0.2     # Nachschwung nach dem Treffer
const KLINGE_BOGEN := 0.22       # so weit fährt der Arm quer (Anteil der Bildbreite)
const KLINGE_AUSHOLEN := 0.3     # Anteil der Schlagzeit fürs Ausholen
static func _schwung(t: float) -> Vector2:
	var schlag := BrakkRinge.KLINGE_SCHLAG_SEK
	var aus := schlag * KLINGE_AUSHOLEN
	if t < aus:   # ausholen
		var a := t / aus
		var e := a * a * (3.0 - 2.0 * a)
		return Vector2(lerpf(0.0, -0.95, e), lerpf(0.0, -0.6, e))   # aus der Haltung zurück
	if t < schlag:   # Schwung
		var a := (t - aus) / (schlag - aus)
		var e := 1.0 - pow(1.0 - a, 3.0)
		return Vector2(lerpf(-0.95, 1.05, e), lerpf(-0.6, 0.9, e))
	var a := clampf((t - schlag) / KLINGE_NACH_SEK, 0.0, 1.0)   # Nachschwung und zurück in die Haltung
	var ueber := sin(a * PI) * 0.15
	return Vector2(lerpf(1.05, 0.0, a * a) + ueber, lerpf(0.9, 0.0, a * a) + ueber)


func _klinge_bild(ci: CanvasItem, pos: Vector2, ts: Vector2, wpx: float, nr: int, winkel: float, farbe: Color, mit_hand: bool) -> void:
	var dreh := pos.round() + KLINGE_GRIFF * wpx
	ci.draw_set_transform(dreh, winkel, Vector2.ONE)
	var quelle := Rect2(Vector2(nr * ZELLE.x, 0), ZELLE)
	var ziel := Rect2(-KLINGE_GRIFF * wpx, ts)
	if mit_hand:
		arm_zeichnen("klinge", ziel.position, wpx)
	ci.draw_texture_rect_region(_klinge[1], ziel, quelle, farbe.lightened(0.25))
	if mit_hand:
		ci.draw_texture_rect_region(_klinge[0], ziel, quelle)
