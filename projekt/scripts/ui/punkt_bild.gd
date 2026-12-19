class_name PunktBild
## Kleine Spielbilder für Aufzählungen auf Tafeln (EndTafel „punkte“ mit Callable statt Symbolname).
## Jede Funktion zeichnet in ein Rechteck `r` (UI-Raster 640×360) zur Zeit `t` (Sekunden); Bildpunkte bleiben ganzzahlig
## auf Bildschirmpixeln, damit nichts verschwimmt.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const GEIST := Color(0.55, 0.92, 1.0)
const NACHBILD := Color(1.0, 0.45, 0.95, 0.22)

static var _cache: Dictionary = {}


static func _tex(pfad: String) -> Texture2D:
	if not _cache.has(pfad):
		_cache[pfad] = load(pfad) if ResourceLoader.exists(pfad) else null
	return _cache[pfad]


## Größter ganzzahliger Bildschirmpixel-Faktor, mit dem `zelle` in `platz` (UI-Pixel) passt (mindestens 1).
static func _faktor(zelle: Vector2, platz: Vector2) -> float:
	var sk := Stil.skala()
	return maxf(1.0, floorf(minf(platz.x / zelle.x, platz.y / zelle.y) * sk))


## Ziel-Rechteck: Füße unten mittig in `r`, auf ganze Bildschirmpixel gelegt.
static func _ziel(r: Rect2, zelle: Vector2, bp: float) -> Rect2:
	var sk := Stil.skala()
	var g := zelle * bp / sk
	var o := ((Vector2(r.get_center().x - g.x / 2.0, r.end.y - g.y)) * sk).round() / sk
	return Rect2(o, g)


## Phantom-Schein über fertig gesetzten Teilen ([Textur, Ziel, Quelle]): lila Nachbild, cyaner Schein, das Bild selbst
## flackernd. Gemeinsam für die Phantom-Sperrtafel im Startmenü und die Offensive-Tafel.
static func male_phantom(ci: CanvasItem, teile: Array, t: float) -> void:
	var flackern := 0.86 + 0.14 * sin(t * 7.0) * sin(t * 2.3)
	var nachbild := Vector2(roundf(2.0 + sin(t * 1.7) * 1.5), -1.0)
	for s: Array in teile:   # lila Nachbild
		_teil(ci, s, nachbild, NACHBILD)
	for s: Array in teile:   # cyaner Schein rundum (das Phantom leuchtet)
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			_teil(ci, s, d, Color(GEIST * 1.4, 0.2 * flackern))
	for s: Array in teile:   # das Phantom selbst
		_teil(ci, s, Vector2.ZERO, Color(GEIST, 0.72 * flackern))


static func _teil(ci: CanvasItem, s: Array, versatz: Vector2, farbe: Color) -> void:
	var ziel := Rect2((s[1] as Rect2).position + versatz, (s[1] as Rect2).size)
	if s.size() > 2:
		ci.draw_texture_rect_region(s[0], ziel, s[2], farbe)
	else:
		ci.draw_texture_rect(s[0], ziel, false, farbe)


## Phantom eines Baus: Fabrik vorn, MG-Nest dahinter, wie auf der Phantom-Sperrtafel.
static func phantom(ci: CanvasItem, r: Rect2, t: float) -> void:
	var fabrik := _tex(Werte.NEU + "gebaeude/fabrik_grund.png")
	var nest := _tex(Werte.NEU + "tuerme/mg_nest_offen.png")
	var teile: Array = []
	if nest != null:
		var zn := _ziel(Rect2(r.position + Vector2(r.size.x * 0.35, -6.0), r.size * 0.65), Vector2(64, 64), _faktor(Vector2(64, 64), r.size * 0.65))
		teile.append([nest, zn])
	if fabrik != null:
		teile.append([fabrik, _ziel(r, Vector2(64, 64), _faktor(Vector2(64, 64), r.size))])
	male_phantom(ci, teile, t)


## Figur eines Gegners (Laufbild aus seinem Blatt), z. B. „hund“ oder Elite-Blatt mit `elite`.
static func gegner(ci: CanvasItem, r: Rect2, t: float, typ: String, elite := false, bild_nr := -1) -> void:
	var g := Werte.grafik_daten(Werte.GEGNER[typ])
	var pfad := str(g["blatt"])
	if elite:
		var e := pfad.get_basename() + "_elite.png"
		if ResourceLoader.exists(e):
			pfad = e
	var tex := _tex(pfad)
	if tex == null:
		return
	var z := float(g["zelle"])
	var zelle := Vector2(z, z)
	var reihe := 1 if (g["bilder"] as Array).size() > 1 else 0
	var n := maxi(1, int((g["bilder"] as Array)[reihe]))
	var nr := bild_nr if bild_nr >= 0 else int(t * 8.0) % n
	var quelle := Rect2(Vector2(nr * z, reihe * z), zelle)
	ci.draw_texture_rect_region(tex, _ziel(r, zelle, _faktor(zelle, r.size)), quelle)


## Myriaden-Trupp: Fahnenträger hinten, Hund vorn.
static func trupp(ci: CanvasItem, r: Rect2, t: float) -> void:
	gegner(ci, Rect2(r.position + Vector2(r.size.x * 0.3, -4.0), r.size * 0.8), t, "fahne")
	gegner(ci, Rect2(r.position + Vector2(-r.size.x * 0.15, 0.0), r.size * 0.75), t + 0.3, "hund")


## Elite-Boss (Battlesphäre im Elite-Blatt), leicht pulsierend kupfern hinterlegt.
static func boss(ci: CanvasItem, r: Rect2, t: float) -> void:
	var c := r.get_center() + Vector2(0, 4)
	ci.draw_circle(c, r.size.x * 0.42, Color(Stil.KUPFER, 0.12 + 0.05 * sin(t * 3.0)))
	gegner(ci, r, t, "sphaere", true)


## Einzelbild bzw. ein Feld eines waagrechten Bildstreifens (`felder` Felder, läuft mit 8 Bildern/s). Ein Einzelbild wird
## auf seinen benutzten Bereich zugeschnitten (leerer Rand zählt nicht); passt es knapp nicht, ragt es mit 1 Bildpunkt je
## Bildschirmpixel etwas über die Spalte statt unscharf zu werden.
static func bild(ci: CanvasItem, r: Rect2, t: float, pfad: String, felder := 1) -> void:
	var tex := _tex(pfad)
	if tex == null:
		return
	var quelle := Rect2(Vector2.ZERO, Vector2(tex.get_width() / float(felder), tex.get_height()))
	if felder == 1:
		quelle = _benutzt(pfad, tex)
	else:
		quelle.position.x = (int(t * 8.0) % felder) * quelle.size.x
	ci.draw_texture_rect_region(tex, _ziel(r, quelle.size, _faktor(quelle.size, r.size)), quelle)


static var _rand: Dictionary = {}


static func _benutzt(pfad: String, tex: Texture2D) -> Rect2:
	if not _rand.has(pfad):
		var img := tex.get_image()
		if img != null and img.is_compressed():
			img.decompress()
		_rand[pfad] = Rect2(img.get_used_rect()) if img != null else Rect2(Vector2.ZERO, tex.get_size())
	return _rand[pfad]
