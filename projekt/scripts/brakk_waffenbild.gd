class_name BrakkWaffenbild
extends RefCounted
## 1.12. (Block G3): Brakks Pistolen und die Lichtklinge nach dem neuen Brakk-Design (PixelLab, `assets/neu/ego/g/`).
## Je Pistole ein Streifen aus 9 Bildern zu 64×96: 0 Ruhe · 1–4 Rückstoß · 5–7 Laden (Ladestrahl) · 8 Überhitzt.
## Die linke Pistole wird wie bisher gespiegelt gezeichnet. Jede Pistole bringt ihre Anker mit (Mündung, Laufkante für
## den Hitzebalken aus Block C, Handkante für Leben/EXP bzw. Schaden/s im Layout „an den Händen“, Glyphen-Anker), die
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
	"links": {"muendung": Vector2(16, 14), "balken": [Vector2(28, 52), Vector2(14, 33)], "hand": [Vector2(57, 84), Vector2(53, 52)],
		"glyphen": Vector2(17, 10), "griff": Vector2(38, 66)},
	"rechts": {"muendung": Vector2(44, 44), "balken": [Vector2(16, 52), Vector2(9, 24)], "dps": Vector2(58, 66), "griff": Vector2(40, 68)},
}
## Lichtklinge: 0–2 Ziehen, 3–4 Halten, 5–8 Schlag (Bild 3, gedreht). Griff = Drehpunkt beim Schlag.
const KLINGE_GRIFF := Vector2(44, 62)

var ego: EgoModus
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
	if ResourceLoader.exists(KLINGE):
		_klinge = _teile_klinge((load(KLINGE) as Texture2D).get_image())


## Neue Pistolen da (beide)? Nur dann gelten die neuen Anker.
func da() -> bool:
	_laden()
	return _tex.get("links") != null and _tex.get("rechts") != null


func textur(rechts: bool) -> Texture2D:
	_laden()
	return _tex.get("rechts" if rechts else "links")


func anker(rechts: bool, was: String) -> Variant:
	return (ANKER["rechts" if rechts else "links"] as Dictionary).get(was)


## Welches Bild zeigt die Pistole gerade?
func bild(seite: int, glut: float, heiss: bool) -> int:
	if heiss:
		return HEISS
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
	var nr := 3 + (int(Time.get_ticks_msec() / 120) % 2)
	if auf < 1.0:
		nr = clampi(int(auf * 3.0), 0, 2)
	var winkel := 0.0
	# G4b: Klingenspur aus dem pixelfx-Sheet – läuft ab Schlagbeginn ihre volle Länge, auch nach dem Schlag
	var jetzt := Time.get_ticks_msec()
	if schlag_t >= 0.0 and (_letzt_schlag_t < 0.0 or schlag_t < _letzt_schlag_t):
		_spur_ms = jetzt - int(schlag_t * 1000.0)
		_spur_seite = seite
	_letzt_schlag_t = schlag_t
	var spur_t := float(jetzt - _spur_ms) / 1000.0
	var spur := _spur_ms >= 0 and BrakkFx.sheet("klingenspur") != null
	if spur and spur_t < BrakkFx.sheet_dauer("klingenspur"):
		var griff := pos.round() + KLINGE_GRIFF * wpx
		BrakkFx.sheet_zeichnen(ci, "klingenspur", BrakkFx.sheet_bild("klingenspur", spur_t), griff, 0.0, wpx * SPUR_K,
			Color(farbe.lightened(0.2), 0.95), griff.x > g.x * 0.5)   # Bogen läuft immer zur Bildmitte
	if schlag_t >= 0.0 and schlag_t < BrakkRinge.KLINGE_SCHLAG_SEK:
		var x := clampf(schlag_t / BrakkRinge.KLINGE_SCHLAG_SEK, 0.0, 1.0)
		nr = 5 + mini(3, int(x * 4.0))
		winkel = ((1.0 - pow(1.0 - x, 3.0)) * 1.3 - 0.65) * float(seite) * -1.0
		# Leuchtspur: blasse Klingen auf den vorigen Winkeln (Rückfall ohne Sheet)
		for s in (0 if spur else 4):
			var ws := winkel + float(seite) * 0.14 * float(s + 1)
			_klinge_bild(ci, pos, ts, wpx, 3, ws, Color(farbe, 0.28 * (1.0 - float(s) / 4.0) * (1.0 - x)), false)
	_klinge_bild(ci, pos, ts, wpx, nr, winkel, farbe, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _klinge_bild(ci: CanvasItem, pos: Vector2, ts: Vector2, wpx: float, nr: int, winkel: float, farbe: Color, mit_hand: bool) -> void:
	var dreh := pos.round() + KLINGE_GRIFF * wpx
	ci.draw_set_transform(dreh, winkel, Vector2.ONE)
	var quelle := Rect2(Vector2(nr * ZELLE.x, 0), ZELLE)
	var ziel := Rect2(-KLINGE_GRIFF * wpx, ts)
	ci.draw_texture_rect_region(_klinge[1], ziel, quelle, farbe.lightened(0.25))
	if mit_hand:
		ci.draw_texture_rect_region(_klinge[0], ziel, quelle)
