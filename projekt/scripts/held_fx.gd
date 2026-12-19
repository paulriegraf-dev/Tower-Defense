class_name HeldFx
extends Node2D
## Pixelbild-Effekte der Helden im Normalmodus (Lichtsäule, Beam, Geldwolke, Holo-Marke, Aufstieg …): ein Träger unter
## `figuren` mit einem Sprite2D – so steht der Effekt in der 2D-Ansicht richtig zwischen den Figuren und in HD-2D
## aufrecht im Bild (hd_ansicht.gd spiegelt jedes Sprite2D dort). Dazu der Strahl des Ladeschusses als Linie.
## Nur Bild: Schaden und Zeiten rechnen die Kits im Simulationsschritt.
## Blätter: assets/neu/anfuehrer/held_fx/<art>.png (werkzeuge/held_fx.py), eine Reihe Bilder nebeneinander.

const ORDNER := "res://assets/neu/anfuehrer/held_fx/"
## Blatt: [Bildbreite, Bilder, Bilder je Sekunde, Schleife, Maßstab, Füße (Pixel über dem unteren Rand)]
const BLAETTER := {
	"saeule": [48, 8, 12.0, true, 2.0, 6],
	"beam": [40, 10, 14.0, false, 2.0, 4],
	"aufstieg": [64, 10, 16.0, false, 2.0, 8],
	"wolke": [64, 8, 10.0, true, 2.0, 4],
	"marke": [24, 6, 6.0, true, 2.0, 2],
	"einschlag": [40, 7, 18.0, false, 2.0, 10],
	"muenzen": [48, 8, 14.0, false, 2.0, 6],
	"funken": [40, 7, 16.0, false, 2.0, 8],
	"staub": [32, 6, 13.0, false, 2.0, 4],
}
static var _texturen := {}

var art := ""
var sek := 0.0              # Lebensdauer (Spielsekunden), 0 = bis die Reihe durch ist bzw. bis frei gegeben
var hoehe := 0.0            # so viele Bildpunkte über dem Boden
var _t := 0.0
var _bild: Sprite2D
var _strahl: Array = []     # [nach, breite, farbe] – dann ohne Bild


## Alle Blätter vorab laden (beim Aufstellen des Helden), damit der erste Einsatz nicht auf die Platte wartet.
static func vorladen() -> void:
	for art_name: String in BLAETTER:
		textur(art_name)


static func textur(name: String) -> Texture2D:
	if not _texturen.has(name):
		var pfad := ORDNER + name + ".png"
		_texturen[name] = load(pfad) if ResourceLoader.exists(pfad) else null
	return _texturen[name]


## Effekt an einem Weltpunkt. `p_sek` 0 = einmal durchlaufen (Schleifen brauchen eine Dauer oder queue_free()).
static func zeige(spiel: Node, p_art: String, ort: Vector2, farbe := Color.WHITE, p_sek := 0.0, groesse := 1.0, p_hoehe := 0.0) -> HeldFx:
	var f := HeldFx.new()
	f.art = p_art
	f.sek = p_sek
	f.hoehe = p_hoehe
	f.position = ort
	var tex := textur(p_art)
	if tex != null:
		var b: Array = BLAETTER[p_art]
		f._bild = Sprite2D.new()
		f._bild.texture = tex
		f._bild.centered = false
		f._bild.region_enabled = true
		f._bild.region_rect = Rect2(0, 0, b[0], tex.get_height())
		f._bild.offset = Vector2(-float(b[0]) / 2.0, -tex.get_height() + float(b[5]))
		f._bild.scale = Vector2.ONE * float(b[4]) * groesse
		f._bild.position = Vector2(0, 22.0 - p_hoehe)   # wie die Figuren: Füße im unteren Teil des Felds
		f._bild.modulate = farbe
		f.add_child(f._bild)
	spiel.figuren.add_child(f)
	return f


## Energiestrahl von `von` nach `nach` (Ladeschuss, Splitter): breiter Schein, heller Kern, wird schmaler und verglimmt.
static func strahl(spiel: Node, von: Vector2, nach: Vector2, breite: float, farbe: Color, p_sek := 0.28) -> void:
	var f := HeldFx.new()
	f.sek = p_sek
	f.position = von
	f.z_index = 20
	f._strahl = [nach - von, breite, farbe]
	spiel.figuren.add_child(f)


func _process(delta: float) -> void:
	_t += delta
	if not _strahl.is_empty():
		queue_redraw()
		if _t >= sek:
			queue_free()
		return
	if _bild == null:
		queue_free()
		return
	var b: Array = BLAETTER[art]
	var n := int(_t * float(b[2]))
	if sek <= 0.0 and not bool(b[3]) and n >= int(b[1]) or sek > 0.0 and _t >= sek:
		queue_free()
		return
	n = n % int(b[1]) if bool(b[3]) else mini(n, int(b[1]) - 1)
	_bild.region_rect.position.x = n * float(b[0])


func _draw() -> void:
	if _strahl.is_empty():
		return
	var k := clampf(1.0 - _t / sek, 0.0, 1.0)
	var nach: Vector2 = _strahl[0]
	var w := roundf(float(_strahl[1]) * (0.35 + 0.65 * k) / 2.0) * 2.0
	var c: Color = _strahl[2]
	draw_line(Vector2.ZERO, nach, Color(c, 0.35 * k), w * 2.0)
	draw_line(Vector2.ZERO, nach, Color(c, 0.9 * k), w)
	draw_line(Vector2.ZERO, nach, Color(c.lightened(0.75), k), maxf(2.0, w * 0.45))
