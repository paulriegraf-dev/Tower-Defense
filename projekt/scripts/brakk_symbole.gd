class_name BrakkSymbole
extends RefCounted
## Fähigkeits- und Ringsymbole Brakks in zwei Formen zum Vergleich – Satz „eckig“ (Sechseck wie
## die Bauleiste) und Satz „rund“ (Kreis mit Holo-Rand). Bilder: `assets/neu/ego/g/symbole_<satz>.png`, 10 Felder zu
## 32×32 (Piktogramme aus PixelLab in den Rahmen gesetzt, eine Palette für beide Sätze): tumble, anker, lanze, ulti,
## saeule, zeitlupe, treppe, ringfeld, sprung, leerer Rahmen (für die Ringe). Dazu je Fähigkeit eine 13×12-Glyphe (per
## Hand, Holo-Stil) für die kleine Leiste an der Hand. Welcher Satz gilt, steht in `WAHL` (Paul wählt; Bild-Werkzeuge
## stellen `wahl` um).
## Fehlt die Datei, zeichnet die Leiste wie bisher die 7×7-Glyphen (Rückfall). Nur Brakk am PC.

const PFAD := "res://assets/neu/ego/g/symbole_%s.png"
const ZELLE := 32
const ARTEN := ["tumble", "anker", "lanze", "ulti", "saeule", "zeitlupe", "treppe", "ringfeld", "sprung"]

const WAHL := "eckig"   # Pauls Wahl nach dem Vergleich (G5): "eckig" oder "rund"
static var wahl := WAHL
static var _tex := {}


static func satz() -> String:
	return "rund" if wahl == "rund" else "eckig"


static func textur(s: String = "") -> Texture2D:
	var k := s if s != "" else satz()
	if not _tex.has(k):
		var p := PFAD % k
		_tex[k] = load(p) if ResourceLoader.exists(p) else null
	return _tex[k]


static func hat(art: String) -> bool:
	return textur() != null and ARTEN.has(art)


## Symbol einer Fähigkeit (32×32 je Stufe `k`) mittig bei `mitte`; `farbe` tönt (gesperrt grau, bereit weiß).
static func zeichne(ci: CanvasItem, art: String, mitte: Vector2, k: float, farbe: Color = Color.WHITE, s: String = "") -> void:
	var t := textur(s)
	var i := ARTEN.find(art)
	if t == null or i < 0:
		return
	var g := Vector2(ZELLE, ZELLE) * k
	ci.draw_texture_rect_region(t, Rect2((mitte - g / 2.0).round(), g), Rect2(i * ZELLE, 0, ZELLE, ZELLE), farbe)


## 13×12-Glyphen (# voll, + dunkler) für die Leiste an der Hand (Layout „an den Händen“).
const GLYPHEN := {
	"tumble": [".....###.....", "...##...##...", "..#.......#..", ".#..###....#.", ".#.#####...#.", "#..#####....#",
		"#..#####..#.#", "#...###..###.", ".#......#####", ".#.........#.", "..##.....##..", "....#####...."],
	"anker": [".....###.....", ".....#.#.....", ".....###.....", "......#......", "...#######...", "......#......",
		"......#......", "#.....#.....#", "##....#....##", ".##...#...##.", "..###.#.###..", "....#####...."],
	"lanze": [".............", ".............", ".###.........", "#####...+..+.", "###########++", "#############",
		"#############", "###########++", "#####...+..+.", ".###.........", ".............", "............."],
	"ulti": ["..###...+++..", "..###...+++..", "...#.....+...", ".#####.+++++.", "#.###.#+++.+.", "..###...+++..",
		"..#.#...+.+..", "..#.#...+.+..", ".##.##.++.++.", ".............", "#############", "............."],
	"saeule": [".....###.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....",
		"....#####....", "...#######...", "..+.#####.+..", ".+.........+.", "..+++++++++..", "............."],
	"zeitlupe": ["#############", ".#.........#.", "..#.......#..", "...#.+++.#...", "....#.+.#....", "......#......",
		"....#.+.#....", "...#.....#...", "..#.+++++.#..", ".#.#######.#.", "#############", "............."],
	"treppe": ["..........###", "..........#.#", ".......####.#", ".......#....#", "....####....#", "....#.......#",
		".####.......#", ".#..........#", "##..........#", "#############", ".............", "............."],
	"ringfeld": ["....#####....", "...#.....#...", "...#.....#...", "....#####....", "......+......", "......+......",
		"..#########..", ".#....#....#.", "#############", "#.....#.....#", "#############", "............."],
	"ladung": [".....###.....", "....#####....", ".....###.....", "..+.+++++.+..", "..++#####++..", "....#+++#....",
		"....#####....", "....#+++#....", "....#####....", ".....###.....", ".....###.....", "......#......"],   # Block M3
	"sprung": ["......#......", ".....###.....", "....#####....", "...##.#.##...", "......#......", "..#...#...#..",
		"...#..#..#...", "....#.#.#....", ".....###.....", "......#......", ".............", "+++++++++++++"],
}


## Sprengladung aus H6 (assets/neu/befehl24/ladung_wand.png) als kleines Abbild im leeren Rahmen des
## Satzes: rote Zündleuchte, Metallkörper, Dorn.
const LADUNG := ["....RRR....", "...RHRRR...", "...RRRRR...", ".K..RRR..K.", ".K.DDDDD.K.", ".KDLLLLLDK.", "..DGGGGGD..", "..DGGDGGDO.",
	"..DGGGGGDO.", "..DDDDDDD..", "...DGLGD...", "...DGGGD...", "...DDDDD...", "....DDD....", ".....D....."]
const LADUNG_FARBEN := {"R": Color("c8322e"), "H": Color("ffd9c8"), "K": Color("4e6571"), "D": Color("35424c"), "G": Color("6f8491"), "L": Color("c4ccd8"), "O": Color("e08a4f")}


## Sprengladung mittig bei `mitte` (Feld 32×32 je Stufe `k`); `farbe` tönt wie bei zeichne().
static func zeichne_ladung(ci: CanvasItem, mitte: Vector2, k: float, farbe: Color = Color.WHITE) -> void:
	_im_rahmen(ci, LADUNG, LADUNG_FARBEN, Vector2(10, 8), mitte, k, farbe)


## „Steuerung“ (Übersicht [I]) – Tastenblock und Maus im leeren Rahmen, Farben wie die übrigen Symbole.
const STEUERUNG := ["..............KKKK..", "....KKKKK....KWKKWK.", "....KWWWK...KCCKKCCK", "....KCCCK...KCCKKCCK", "....KTTTK...KTTTTTTK", "KKKKKKKKKKKKKCCCCCCK",   # sprache: fest (Pixelbild)
	"KWWWKWWWKWWWKCCCCCCK", "KCCCKCCCKCCCKCCCCCCK", "KTTTKTTTKTTTKTCCCCTK", "KKKKKKKKKKKKKKTTTTK.", "..............KKKK.."]   # sprache: fest (Pixelbild)
const STEUERUNG_FARBEN := {"K": Color.BLACK, "W": Color.WHITE, "C": Color("70d0da"), "T": Color("3f7c86")}


static func zeichne_steuerung(ci: CanvasItem, mitte: Vector2, k: float) -> void:
	_im_rahmen(ci, STEUERUNG, STEUERUNG_FARBEN, Vector2(6, 10), mitte, k, Color.WHITE)


## Pixelbild `zeilen` (Zeichen → Farbe) ab `versatz` im leeren Rahmen des Satzes.
static func _im_rahmen(ci: CanvasItem, zeilen: Array, farben: Dictionary, versatz: Vector2, mitte: Vector2, k: float, farbe: Color) -> void:
	var t := textur()
	var g := Vector2(ZELLE, ZELLE) * k
	var o := (mitte - g / 2.0).round()
	if t != null:
		ci.draw_texture_rect_region(t, Rect2(o, g), Rect2(ARTEN.size() * ZELLE, 0, ZELLE, ZELLE), farbe)
	o += versatz * k
	for y in zeilen.size():
		var z: String = zeilen[y]
		for x in z.length():
			if z[x] != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * k, Vector2(k, k)), (farben[z[x]] as Color) * farbe)


static func glyphe(ci: CanvasItem, art: String, mitte: Vector2, px: float, farbe: Color) -> bool:
	if not GLYPHEN.has(art):
		return false
	var b: Array = GLYPHEN[art]
	var o := (mitte - Vector2(13, 12) * px / 2.0).round()
	for y in b.size():
		var z: String = b[y]
		for x in z.length():
			if z[x] != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), farbe if z[x] == "#" else farbe.darkened(0.45))
	return true
