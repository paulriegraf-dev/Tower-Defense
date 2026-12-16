class_name Bildflaeche
## Sichtbare Spielfläche bei stretch „canvas_items“ + aspect „expand“: Die kurze Seite bleibt 1280 bzw. 720 Spielpixel,
## die lange wächst mit dem Fenster (nach rechts bzw. unten, Ursprung oben links). Breiter als 43:18 oder höher als 4:3
## gibt es wieder Balken (breiter als 3440×1440; Handy hochkant zeigt ohnehin den Drehhinweis).
## Grundregel für alles, was in 1280×720 gebaut ist: mittig setzen (Versatz = Überstand/2), außer es gehört an eine Kante.

const BREITE := 1280.0
const HOEHE := 720.0
const MAX_BREIT := 43.0 / 18.0   # „21:9“-Bildschirme: 2560×1080 (64:27) und 3440×1440 (43:18) noch ohne Balken
const MAX_HOCH := 3.0 / 4.0   # Höhe/Breite

static var _verbunden := false


## Einmal je Fenster anschließen (mehrfacher Aufruf schadet nicht): begrenzt das Seitenverhältnis bei Größenwechseln.
static func einrichten(knoten: Node) -> void:
	var fenster := knoten.get_tree().root if knoten.is_inside_tree() else null
	if fenster == null:
		return
	_begrenzen(fenster)
	if not _verbunden:
		_verbunden = true
		fenster.size_changed.connect(_begrenzen.bind(fenster))


static func _begrenzen(fenster: Window) -> void:
	var g := Vector2(fenster.size)
	if g.x <= 0.0 or g.y <= 0.0:
		return
	var v := g.x / g.y
	if v > MAX_BREIT:
		fenster.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		fenster.content_scale_size = Vector2i(roundi(HOEHE * MAX_BREIT), int(HOEHE))
	elif g.y / g.x > MAX_HOCH:
		fenster.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		fenster.content_scale_size = Vector2i(int(BREITE), roundi(BREITE * MAX_HOCH))
	else:
		fenster.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		fenster.content_scale_size = Vector2i(int(BREITE), int(HOEHE))


## Sichtbare Fläche in Spielpixeln (≥ 1280×720).
static func groesse() -> Vector2:
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null or ml.root == null:
		return Vector2(BREITE, HOEHE)
	return ml.root.get_visible_rect().size


## Überstand gegenüber 1280×720 (Spielpixel, ≥ 0).
static func ueberstand() -> Vector2:
	return (groesse() - Vector2(BREITE, HOEHE)).max(Vector2.ZERO)


## Versatz, mit dem eine 1280×720-Fläche mittig in der sichtbaren Fläche steht.
static func mitte() -> Vector2:
	return (ueberstand() / 2.0).floor()


## Versatz an eine Kante: richtung je Achse −1 (links/oben), 0 (mittig wie bisher), +1 (rechts/unten).
## Ausgehend von der mittig gesetzten Fläche.
static func kante(richtung: Vector2) -> Vector2:
	return (ueberstand() / 2.0 * richtung).round()


## Maßstab Spielpixel → Bildschirmpixel (canvas_items).
static func bildschirm_faktor() -> float:
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null or ml.root == null:
		return 1.0
	var g := groesse()
	var f := Vector2(ml.root.size)
	return minf(f.x / maxf(1.0, g.x), f.y / maxf(1.0, g.y))


## Eine 1280×720-Fläche (z. B. 640×360 bei Maßstab 2) mittig halten – auch nach Größenwechseln des Fensters.
static func mittig(c: Control) -> void:
	an_kante(c, Vector2.ZERO, Vector2(0.5, 0.5))


## Fest gesetzten Knoten an eine Kante halten: Lage = basis (aus 1280×720) + Überstand × anteil
## (anteil je Achse 0 = links/oben bleibt, 0,5 = mittig, 1 = rechts/unten). Auch nach Größenwechseln.
static func an_kante(c: Control, basis: Vector2, anteil: Vector2) -> void:
	var setzen := func() -> void:
		if is_instance_valid(c):
			var p := basis + (ueberstand() * anteil).floor()
			if c.position != p:
				c.position = p
	# je Bild nachziehen: Größenwechsel und Begrenzung (21:9 / 4:3) melden sich nicht immer über ein Signal
	var an := func() -> void:
		setzen.call()
		if not c.get_tree().process_frame.is_connected(setzen):
			c.get_tree().process_frame.connect(setzen)
	var ab := func() -> void:
		if c.get_tree().process_frame.is_connected(setzen):
			c.get_tree().process_frame.disconnect(setzen)
	c.tree_entered.connect(an)
	c.tree_exiting.connect(ab)
	if c.is_inside_tree():
		an.call()


## Ganze sichtbare Fläche in den Koordinaten von `c` (zum Abdunkeln hinter mittigen Tafeln).
static func ganz(c: Control) -> Rect2:
	var sk := c.get_global_transform_with_canvas().get_scale()
	var ur := c.get_global_transform_with_canvas().origin
	return Rect2(-ur / sk, groesse() / sk)
