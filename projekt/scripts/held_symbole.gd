class_name HeldSymbole
extends RefCounted
## 7.12. (Block B1, Paul): Fähigkeitssymbole von Sonde 7 und Irrtürmer – Satz „eckig“ wie BrakkSymbole (Sechseckrahmen,
## 32×32). Bild: `assets/neu/ego/g/symbole_helden.png`, 22 Felder in der Reihenfolge von ARTEN. Zuordnung über den
## Aktionsnamen der Belegung (Werte.ANFUEHRER_EGO) in ZU; gemeinsame Aktionen (Rolle, Sprung, Treppe, Ringfeld) nehmen
## Brakks Symbole. Dazu je Aktion eine 13×12-Glyphe im Holo-Stil wie BrakkSymbole.GLYPHEN (kleine Leiste an der Hand,
## Rückfall ohne Bild). Fehlt die Datei, zeichnet die Leiste die Glyphe.

const PFAD := "res://assets/neu/ego/g/symbole_helden.png"
const ZELLE := 32
const ARTEN := ["s_mp", "s_laser", "s_teleport", "s_schild", "s_schrot", "s_sondengewehr", "s_luftschlag", "s_schub",
	"s_schweben", "s_granatwerfer", "s_heilpuls", "i_fingerpistole", "i_hack", "i_ueberladen", "i_cockpit", "i_holotor",
	"i_hierher", "i_pliplop_rufen", "i_grosser_plop", "s_schildpistole", "i_verbund", "i_pliplop"]   # 8.12.: Feld 20 Schild + Pistole, 21 Verbund, 22 PliPlop (Feld 7 Luftschlag neu)
## Aktion -> Feld (Aufsatz [R] nimmt bis B3 schon das Cockpit-Symbol: das Cockpit ersetzt ihn auf derselben Taste).
const ZU := {
	"hand_links": "s_mp", "hand_rechts": "s_laser", "teleport": "s_teleport", "schild": "s_schild", "schrot": "s_schrot",
	"sondengewehr": "s_sondengewehr", "schildpistole": "s_schildpistole", "luftschlag": "s_luftschlag", "schub": "s_schub", "schweben": "s_schweben",
	"prellbolzen": "i_fingerpistole", "hack": "i_hack", "ueberladen": "i_ueberladen", "cockpit": "i_cockpit",
	"holotor": "i_holotor", "hierher": "i_hierher", "verbund": "i_verbund", "pliplop": "i_pliplop",
}
## Gemeinsame Aktionen -> Brakks Symbol.
const BRAKK := {"tumble": "tumble", "sprung": "sprung", "treppe": "treppe", "feld": "ringfeld"}

static var _tex: Texture2D = null
static var _gesucht := false


static func textur() -> Texture2D:
	if not _gesucht:
		_gesucht = true
		_tex = load(PFAD) if ResourceLoader.exists(PFAD) else null
	return _tex


## Gibt es für die Aktion ein Symbol (eigenes oder Brakks)?
static func hat(was: String) -> bool:
	if BRAKK.has(was):
		return BrakkSymbole.hat(str(BRAKK[was]))
	return textur() != null and ZU.has(was)


## Symbol der Aktion mittig bei `mitte` (32×32 je Stufe `k`), getönt mit `farbe`. false = keins.
static func zeichne(ci: CanvasItem, was: String, mitte: Vector2, k: float, farbe: Color = Color.WHITE) -> bool:
	if BRAKK.has(was):
		if not BrakkSymbole.hat(str(BRAKK[was])):
			return false
		BrakkSymbole.zeichne(ci, str(BRAKK[was]), mitte, k, farbe)
		return true
	var t := textur()
	var i := ARTEN.find(str(ZU.get(was, "")))
	if t == null or i < 0:
		return false
	var g := Vector2(ZELLE, ZELLE) * k
	ci.draw_texture_rect_region(t, Rect2((mitte - g / 2.0).round(), g), Rect2(i * ZELLE, 0, ZELLE, ZELLE), farbe)
	return true


static func hat_glyphe(was: String) -> bool:
	return GLYPHEN.has(was) or (BRAKK.has(was) and BrakkSymbole.GLYPHEN.has(str(BRAKK[was])))


## 13×12-Glyphe (# voll, + dunkler) mittig bei `mitte`; gemeinsame Aktionen mit Brakks Glyphe. false = keine.
static func glyphe(ci: CanvasItem, was: String, mitte: Vector2, px: float, farbe: Color) -> bool:
	if not GLYPHEN.has(was):
		return BRAKK.has(was) and BrakkSymbole.glyphe(ci, str(BRAKK[was]), mitte, px, farbe)
	var b: Array = GLYPHEN[was]
	var o := (mitte - Vector2(13, 12) * px / 2.0).round()
	for y in b.size():
		var z: String = b[y]
		for x in z.length():
			if z[x] != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), farbe if z[x] == "#" else farbe.darkened(0.45))
	return true


const GLYPHEN := {
	"hand_links": [".............", "....###......", "############.", "#############", "###########.+", "..###.##...+.",
		"..###..#.....", "..##...##....", ".###.........", ".##..........", ".............", "............."],
	"hand_rechts": [".............", ".............", "+++..........", "###+.........", "#####++++++++", "#############",
		"#############", "#####++++++++", "###+.........", "+++..........", ".............", "............."],
	"teleport": [".......#.....", "......###....", "..+....#..#..", ".+.+..###.##.", "..+..#.#.####", ".+.+...#.####",
		"..+...#.#.##.", ".+.+..#.#.#..", "......#.#....", ".............", "+++++++++++++", "............."],
	"schild": ["....#####....", "...#.....#...", "..#..+++..#..", ".#..+++++..#.", "#..+++++++..#", "#..+++++++..#",
		"#..+++++++..#", ".#..+++++..#.", "..#..+++..#..", "...#.....#...", "....#####....", "............."],
	"schrot": [".........+...", "........+..+.", "#######.+.+..", "########.+..+", "#######..+.+.", "..##.....+...",
		"..##.........", ".##..........", ".##..........", ".............", ".............", "............."],
	"sondengewehr": [".............", "...####......", "...####......", "#############", "#############", ".###..#......",
		".##...#......", "##...........", "##...........", ".............", "......+++++++", "............."],
	"schildpistole": ["#####........", "#+++#........", "#+++#...####.", "#+++#..#####.", "#+++#...##...", ".#+#....##...",
		"..#.....#....", ".............", ".............", ".............", "......+++++++", "............."],   # 8.12.: Schild und Pistole
	"luftschlag": ["......#......", "......#......", "#############", "..#########..", "......#......", ".....###.....",
		".............", "..+...+...+..", "..#...#...#..", "..#...#...#..", ".............", "............."],
	"schub": [".............", "..#....#.....", "...#....#....", "....#....#...", ".....#....#..", "......#....#.",
		".....#....#..", "....#....#...", "...#....#....", "..#....#.....", ".............", "+++++........"],
	"schweben": ["...###.###...", "...###.###...", "...###.###...", "...###.###...", "...###.###...", "....#...#....",
		"...+++.+++...", "....+...+....", "....+...+....", ".............", ".............", "+++++++++++++"],
	"prellbolzen": ["....#.....+..", "....#....+#+.", "....#.....+..", "..#########..", ".##########..", ".#####.......",
		".######......", ".#####.......", "..####.......", "..###........", "..###........", "............."],
	"hack": ["........###..", ".......###...", "......###....", ".....###.....", "....#######..", "......###....",
		".....###.....", "....###......", "...##........", "..#..........", ".............", "+++++++++++++"],
	"ueberladen": ["..#.......#..", ".###.....###.", "#####...#####", "..#.......#..", "..#.......#..", "..#.......#..",
		"..#.......#..", ".###.....###.", ".###.....###.", ".###.....###.", ".............", "++++++.++++++"],
	"cockpit": ["....####.....", "...######....", "...######+++.", "...######....", "....####.....", "...######....",
		"..########...", "..##....##...", ".##......##..", "##........##.", ".............", "............."],
	"holotor": ["##.........##", "##+++++++++##", "##+.+.+.+.+##", "##.+.+.+.+.##", "##+.+.+.+.+##", "##.+.+.+.+.##",
		"##+.+.+.+.+##", "##.+.+.+.+.##", "##+++++++++##", "##.........##", "##.........##", "#############"],   # 9.12.: Holotor statt Ringtausch
	"hierher": ["....#####....", "...#######...", "..###...###..", "..###...###..", "...#######...", "....#####....",
		".....###.....", "......#......", ".............", "...+++++++...", ".............", "............."],
}
