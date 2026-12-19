extends RefCounted
## Aussehen und Texte der Helden für Emblem, Heldenmenü und Übersicht: Farben, Symbole je Fähigkeit und die
## Bauteile aus Metall im Stil der Bauleiste. Die Lichtkante trägt die Farbe des Helden.

const Stil := preload("res://scripts/ui/ui_stil.gd")

## Rang unter dem Namen und die vier Fähigkeiten [Name, Kurztext]; die Aura steht in Werte.HELD_AURA.
const HELDEN := {
	"brakk": {"titel": "Kommandant des Technoclans", "akzent": "a66bff", "zweit": "ffd34d",
		"n": {"name": "Doppelblaster", "text": "Schießt auf den vordersten Gegner."},
		"q": {"name": "Ladeschuss", "text": "Kurz laden, dann ein Strahl durch alle in einer Linie."},
		"e": {"name": "Lichtsäule", "text": "Säule aus Licht auf einem Feld: brennt 3 s lang."},
		"r": {"name": "Klonmaschine", "text": "Wer hindurchgeht, wird geklont. Danach 3 Runden Pause."}},
	"sonde7": {"titel": "Taktische Einheit 7", "akzent": "70d0da", "zweit": "e5e8e7",
		"n": {"name": "Maschinenpistole", "text": "Schnelle Schüsse auf den vordersten Gegner."},
		"q": {"name": "Schrotflinte", "text": "6 s lang Schüsse im Kegel, die Gegner wegstoßen."},
		"e": {"name": "Heilpuls", "text": "Heilt Truppen im Kreis, Unverletzte bekommen einen Schild."},
		"r": {"name": "Schweben", "text": "Fliegt 10 s und wirft Granaten. Einmal je Runde."}},
	"irrtuermer": {"titel": "Werkmeister", "akzent": "8fa8ff", "zweit": "70d0da",
		"n": {"name": "Fingerpistole", "text": "Schießt Energietropfen auf den vordersten Gegner."},
		"q": {"name": "Überladung", "text": "Ein Turm feuert 8 s lang doppelt so schnell."},
		"e": {"name": "PliPlop rufen", "text": "Stellt den nächsten PliPlop auf ein anderes Feld."},
		"r": {"name": "Großer Plop", "text": "Alle PliPlops werden 10 s lang stärker. Einmal je Runde."}},
	"paul": {"titel": "Geschäftsführung", "akzent": "ffb347", "zweit": "ffd66b",
		"n": {"name": "Münzschnipsen", "text": "Schnipst Goldmünzen auf den vordersten Gegner."},
		"q": {"name": "Tempo-Boost", "text": "Paul und seine Münzen sind 6 s lang viel schneller."},
		"e": {"name": "Geldregen", "text": "Eine Wolke lässt 4 s lang Münzen regnen."},
		"r": {"name": "Reality Shift", "text": "Taste halten: Checkpoints zurück, die Beute der Runde ist weg."}},
}
const TASTE := {"n": "", "q": "Q", "e": "E", "aura": "", "r": "R"}   # sprache: fest

## Symbolblatt (werkzeuge/heldensymbole.py): je Held fünf Felder zu 32×32 in der Reihenfolge von HeldStufen.PLAETZE.
const SYMBOLE := preload("res://assets/neu/ui/symbole_held.png")
const SYMBOL_HELDEN := ["brakk", "sonde7", "irrtuermer", "paul"]
## Dahinter im selben Blatt die Meisterstücke.
const MEISTERSTUECKE := ["doppelgaenger", "oberbefehl", "feuersturm", "schutzengel", "plop_armee", "ueberlast", "jackpot", "goldene_runde"]
const METALL := preload("res://assets/neu/ui/konsole_metall.png")
const MONITOR := preload("res://assets/neu/ui/konsole_monitor.png")
const DUNKEL := Color("0b0a10")
const AUS := Color(0.34, 0.34, 0.42)     # Ton für gesperrte und abklingende Symbole

static var _monitor: StyleBoxTexture = null


static func held(id: String) -> Dictionary:
	return HELDEN.get(id, HELDEN["brakk"])


static func akzent(id: String) -> Color:
	return Color(str(held(id)["akzent"]))


## [Name, Kurztext] eines Platzes ("n", "q", "e", "aura", "r").
static func platz(id: String, p: String) -> Array:
	if p == "aura":
		return [Werte.HELD_AURA[id]["name"], Werte.HELD_AURA[id]["text"]]
	return [held(id)[p]["name"], held(id)[p]["text"]]


## Fähigkeitssymbol im Sechseck, 32 UI-Pixel hoch um `mitte`, `breit` davon sichtbar (das Sechseck selbst hat 22). `anteil` < 1 = Abklingzeit: unten schon hell, oben noch dunkel.
static func symbol(ci: CanvasItem, id: String, p: String, mitte: Vector2, farbe: Color = Color.WHITE, anteil: float = 1.0, breit: float = 32.0) -> void:
	var feld := Vector2((SYMBOL_HELDEN.find(id) * 5 + HeldStufen.PLAETZE.find(p)) * 32.0 + (32.0 - breit) / 2.0, 0.0)
	var o := (mitte - Vector2(breit / 2.0, 16)).round()
	var dunkel := roundf(32.0 * (1.0 - clampf(anteil, 0.0, 1.0)))
	if dunkel > 0.0:
		ci.draw_texture_rect_region(SYMBOLE, Rect2(o, Vector2(breit, dunkel)), Rect2(feld, Vector2(breit, dunkel)), farbe * AUS)
	if dunkel < 32.0:
		var r := Rect2(0, dunkel, breit, 32.0 - dunkel)
		ci.draw_texture_rect_region(SYMBOLE, Rect2(o + r.position, r.size), Rect2(feld + r.position, r.size), farbe)


## Symbol eines Meisterstücks, `kante` UI-Pixel groß um `mitte`.
static func meisterstueck(ci: CanvasItem, kid: String, mitte: Vector2, kante: float, farbe := Color.WHITE) -> void:
	var feld_nr := SYMBOL_HELDEN.size() * 5 + MEISTERSTUECKE.find(kid)
	ci.draw_texture_rect_region(SYMBOLE, Rect2((mitte - Vector2(kante, kante) / 2.0).round(), Vector2(kante, kante)), Rect2(feld_nr * 32.0, 0, 32, 32), farbe)


## Metallplatte wie die Bauleiste: dunkler Rand, helle Kante, gebürstetes Metall, Lichtkante in der Farbe des Helden, Nieten.
static func platte(ci: CanvasItem, r: Rect2, akzent_farbe: Color, e: float = 5.0) -> void:
	ci.draw_colored_polygon(Stil.fase(r, e), DUNKEL)
	ci.draw_colored_polygon(Stil.fase(r.grow(-1.0), e - 0.4), Stil.RAHMEN_HELL)
	ci.draw_colored_polygon(Stil.fase(r.grow(-2.0), e - 0.8), Stil.METALL)
	ci.draw_texture_rect(METALL, r.grow_individual(-e, -2.0, -e, -2.0), true, Color(1, 1, 1, 0.6))
	ci.draw_rect(Rect2(r.position + Vector2(e + 1.0, 2.0), Vector2(r.size.x - 2.0 * e - 2.0, 1.0)), Color(akzent_farbe.lightened(0.2), 0.75))
	for x: float in [r.position.x + 5.0, r.end.x - 7.0]:
		for y: float in [r.position.y + 5.0, r.end.y - 7.0]:
			ci.draw_rect(Rect2(x, y, 2, 2), Color("8a949f"))
			ci.draw_rect(Rect2(x + 1.0, y + 1.0, 1, 1), DUNKEL)


## Feld oder Knopf auf der Platte: dunkler Rand, Kante, Fläche.
static func feld(ci: CanvasItem, r: Rect2, kante: Color, flaeche: Color, e: float = 3.0) -> void:
	ci.draw_colored_polygon(Stil.fase(r, e), DUNKEL)
	ci.draw_colored_polygon(Stil.fase(r.grow(-1.0), e - 0.4), kante)
	ci.draw_colored_polygon(Stil.fase(r.grow(-2.0), e - 0.8), flaeche)


## Porträt (48×48) im Rahmen des Radar-Monitors, außen 54×54 ab `o`.
static func monitor(ci: CanvasItem, id: String, o: Vector2, ton: Color, rahmen: Color = Color.WHITE) -> void:
	ci.draw_rect(Rect2(o + Vector2(2, 2), Vector2(50, 50)), Color("15121f"))
	ci.draw_texture_rect(portraet(id), Rect2(o + Vector2(3, 3), Vector2(48, 48)), false, ton)
	if _monitor == null:
		_monitor = StyleBoxTexture.new()
		_monitor.texture = MONITOR
		_monitor.set_texture_margin_all(6.0)
		_monitor.draw_center = false
	_monitor.modulate_color = rahmen
	_monitor.draw(ci.get_canvas_item(), Rect2(o, Vector2(54, 54)))


## Taste in der Ecke eines Symbols.
static func taste(ci: CanvasItem, p: String, mitte: Vector2, farbe: Color) -> void:
	if TASTE[p] == "":
		return
	ci.draw_colored_polygon(Stil.fase(Rect2(mitte - Vector2(5, 5), Vector2(10, 10)), 2.0), DUNKEL)
	Stil.schreibe_mittig(ci, mitte, TASTE[p], Stil.NORMAL, farbe)


## Leiste mit dunklem Grund, 1 UI-Pixel Rand.
static func leiste(ci: CanvasItem, r: Rect2, anteil: float, farbe: Color) -> void:
	ci.draw_rect(r, Color(0, 0, 0, 0.75))
	var i := r.grow(-1.0)
	ci.draw_rect(Rect2(i.position, Vector2(roundf(i.size.x * clampf(anteil, 0.0, 1.0)), i.size.y)), farbe)
	ci.draw_rect(Rect2(i.position, Vector2(roundf(i.size.x * clampf(anteil, 0.0, 1.0)), 1.0)), farbe.lightened(0.4))


## Kleines Schloss (gesperrt), Mitte `m`.
static func schloss(ci: CanvasItem, m: Vector2, farbe: Color) -> void:
	var o := (m - Vector2(3, 4)).round()
	ci.draw_rect(Rect2(o + Vector2(1, 0), Vector2(4, 1)), farbe)
	ci.draw_rect(Rect2(o + Vector2(1, 1), Vector2(1, 2)), farbe)
	ci.draw_rect(Rect2(o + Vector2(4, 1), Vector2(1, 2)), farbe)
	ci.draw_rect(Rect2(o + Vector2(0, 3), Vector2(6, 5)), farbe)
	ci.draw_rect(Rect2(o + Vector2(2, 5), Vector2(2, 2)), Color(0, 0, 0, 0.7))


static func portraet(id: String) -> Texture2D:
	return load("res://assets/neu/ui/portraet_%s.png" % id)
