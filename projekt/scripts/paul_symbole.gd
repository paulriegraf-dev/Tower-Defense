class_name PaulSymbole
extends RefCounted
## Pauls Fähigkeitssymbole (32×32) aus `assets/neu/ego/paul/symbole/symbole_paul.png`, 26 Felder in der Reihenfolge
## von ARTEN. Zuordnung über den Aktionsnamen der Leiste (ZU) oder den Zaubernamen (PaulZauber.KOMBI). Fehlt das
## Bild, gibt `zeichne` false zurück und der Aufrufer zeichnet die Glyphe (EgoPaul.GLYPHEN) – wie HeldSymbole.

const PFAD := "res://assets/neu/ego/paul/symbole/symbole_paul.png"
const ZELLE := 32
const ARTEN := ["el_q", "el_x", "el_v", "goldregen", "gluecksbombe", "bannkreis", "falschgeld", "schmiergeld",
	"inflation", "zaubertrick", "pfaendung", "spiegelkabinett", "jackpot", "muenze", "blink", "dash", "koffer",
	"muenzfaecher", "wuerfelwurf", "doppelgaenger", "geldwirbel", "schnellfeuer", "zahltag", "kurssturz", "sturmlauf", "echosturm"]
## Aktion bzw. Zauber -> Feld (alles andere heißt wie sein Feld).
const ZU := {"elem_q": "el_q", "elem_x": "el_x", "elem_v": "el_v", "spiegel": "spiegelkabinett"}

static var _tex: Texture2D = null
static var _gesucht := false


static func textur() -> Texture2D:
	if not _gesucht:
		_gesucht = true
		_tex = load(PFAD) if ResourceLoader.exists(PFAD) else null
	return _tex


static func feld(was: String) -> int:
	return ARTEN.find(str(ZU.get(was, was)))


static func hat(was: String) -> bool:
	return textur() != null and feld(was) >= 0


## Symbol mittig bei `mitte` (32×32 je Stufe `k`), getönt mit `farbe`. false = keins.
static func zeichne(ci: CanvasItem, was: String, mitte: Vector2, k: float, farbe: Color = Color.WHITE) -> bool:
	var t := textur()
	var i := feld(was)
	if t == null or i < 0:
		return false
	var g := Vector2(ZELLE, ZELLE) * k
	ci.draw_texture_rect_region(t, Rect2((mitte - g / 2.0).round(), g), Rect2(i * ZELLE, 0, ZELLE, ZELLE), farbe)
	return true
