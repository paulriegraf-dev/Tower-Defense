class_name BefehlWegweiser
extends RefCounted
## Zwischenziele in Befehl 24 (`o24.wegweiser`): was Brakk gerade abfangen soll, ist an der Figur und am Bildrand zu
## erkennen. Der Pilot trägt Umriss, breiten Lebensbalken und eine Marke über dem Kopf; ist er nicht im Bild, zeigt ein
## Pfeil am Rand zu ihm.

const PILOT_FARBE := Color("ff9a3d")   # wie der Zündring, den er löschen will
const BALKEN_PILOT := 30.0             # Breite des Lebensbalkens (Balken-Pixel; Truppen 16, große Gegner 26)

var o24: Order24
var _draussen := false                 # der Pilot hat den Schild verlassen (gemeldet)
static var _marken := {}               # Art -> Textur


func _init(e: Order24) -> void:
	o24 = e


## Ein neuer Pilot startet: mehr Leben und das Kennzeichen.
func pilot_los(p: Einheit) -> void:
	_draussen = false
	p.max_leben *= o24.wf("pilot_leben_mal")
	p.leben = p.max_leben
	p.set_meta("nemesis_umriss", PILOT_FARBE)   # immer mit Umriss, auch hinter Wällen
	p.set_meta("balken_breite", BALKEN_PILOT)
	marke(p, "pilot")


## Je Bild: Verlässt der Pilot den Schild, sagt eine Meldung, wie viel Zeit bleibt.
func weiter() -> void:
	if _draussen or not pilot_draussen():
		return
	_draussen = true
	var z := o24._pilot_ziel
	if o24.lahm_zuender.has(z):
		o24.spiel.melde(Sprache.t("Pilot verlässt den Schild – noch %d s bis zur Explosion. Fang ihn ab!") % ceili(float(o24.lahm_zuender[z])), 3.0)
	else:
		o24.spiel.melde(Sprache.t("Pilot verlässt den Schild – er will einen Turm reparieren."), 3.0)


func pilot_draussen() -> bool:
	return is_instance_valid(o24.pilot) and not o24.schild_mitten.is_empty() \
		and o24.pilot.position.distance_to(o24.schild_mitten[0]) > Order24.SCHILD_RADIUS * Werte.ZELLE


## Zeichen über dem Kopf (Sprite2D-Kind: die HD-Ansicht spiegelt es in die Ego-Sicht).
static func marke(e: Einheit, art: String) -> void:
	var s := Sprite2D.new()
	s.name = "Marke"   # sprache: fest (Knotenname)
	s.texture = bild(art)
	s.centered = false
	var hoehe := float(e._sprite.get("_zelle")) * e._sprite.scale.y * 0.8 + 12.0
	s.offset = Vector2(-s.texture.get_width() / 2.0, -float(s.texture.get_height()) - hoehe)
	e.add_child(s)


const MUSTER := {
	# Schraubenschlüssel über einem Pfeil nach unten
	"pilot": [
		"..##...##..",
		"..##...##..",
		"..#######..",
		"...#####...",
		"....###....",
		"....###....",
		"....###....",
		"...........",
		"###########",
		".#########.",
		"..#######..",
		"...#####...",
		"....###....",
		".....#.....",
	],
	# Haus: er will das Myriaden-HQ
	"hq": [
		".....#.....",
		"....###....",
		"...#####...",
		"..#######..",
		".#########.",
		"..#######..",
		"..##...##..",
		"..##...##..",
		"..##...##..",
	],
}
const MARKEN_FARBE := {"pilot": PILOT_FARBE, "hq": Color("ff5ad2")}


## Marke aus dem Muster, doppelt so groß gezeichnet, mit dunklem Rand.
static func bild(art: String) -> Texture2D:
	if _marken.has(art):
		return _marken[art]
	var m: Array = MUSTER[art]
	var b := str(m[0]).length()
	var img := Image.create(b * 2 + 2, m.size() * 2 + 2, false, Image.FORMAT_RGBA8)
	for durchgang in 2:
		for y in m.size():
			for x in b:
				if str(m[y])[x] == "#":
					var r := Rect2i(1 + x * 2, 1 + y * 2, 2, 2)
					img.fill_rect(r.grow(1) if durchgang == 0 else r, Color("14161b") if durchgang == 0 else MARKEN_FARBE[art])
	_marken[art] = ImageTexture.create_from_image(img)
	return _marken[art]


## Für den Trockenlauf: jede Marke einmal zeichnen.
static func vorwaermen(hd: Node3D, ort: Vector3) -> Array:
	var aus: Array = []
	for art: String in MUSTER:
		var s := Sprite3D.new()
		s.texture = bild(art)
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = false
		s.pixel_size = 0.002
		hd.add_child(s)
		s.global_position = ort
		aus.append(s)
	return aus


## HUD: Pfeile am Bildrand.
func male(g: Vector2, ego: EgoModus) -> void:
	if pilot_draussen() and not ego.im_blick(o24.pilot):
		ego.anzeige.holo.randpfeil(g, o24.pilot.position, PILOT_FARBE, 1.7)
