extends RefCounted
## Aussehen und Texte der Helden für Emblem, Heldenmenü und Übersicht: Farben, Symbole je Fähigkeit, Rahmen im Stil des
## Helden (Brakk Technoclan-Militär, Sonde 7 taktisch-mechanisch, Irrtürmer Blaupause, Paul Leder und Gold).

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

## Symbole 11×11: '#' Akzent, '*' hell, '+' dunkel.
const SYMBOLE := {
	"brakk_n": ["...........", "...........", "######..**.", "#**###+....", "######..**.", ".##........", ".##........", "...........", "...........", "...........", "..........."],
	"brakk_q": ["...........", ".........*.", "........**.", ".##....**..", "####..**...", "#**#***....", "####*......", ".##*.......", "..*........", ".*.........", "..........."],
	"brakk_e": ["....#*#....", "....#*#....", "....#*#....", "....#*#....", "....#*#....", "....#*#....", "...##*##...", "..+##*##+..", ".+#######+.", "..+++++++..", "..........."],
	"brakk_r": ["..##...**..", ".####.****.", "..##...**..", ".####.****.", ".####.****.", ".####.****.", ".#..#.*..*.", ".#..#.*..*.", "...........", "###########", "+++++++++++"],
	"brakk_aura": [".....#.....", "....###....", "...##*##...", "..##***##..", "...........", ".....#.....", "....###....", "...##*##...", "..##***##..", "...........", "..........."],
	"sonde7_n": ["...........", "...........", ".########*.", ".#**#####..", ".####+##...", ".##..+#....", ".##..+#....", ".....+#....", "...........", "...........", "..........."],
	"sonde7_q": ["........*..", ".......*...", ".....#...*.", "...##..**..", ".###.......", "####***.***", ".###.......", "...##..**..", ".....#...*.", ".......*...", "........*.."],
	"sonde7_e": ["...........", "....###....", "....#*#....", "....#*#....", ".####*####.", ".#*******#.", ".####*####.", "....#*#....", "....#*#....", "....###....", "..........."],
	"sonde7_r": [".....*.....", "....***....", "...#####...", "..#######..", "...#####...", "..+.....+..", "...........", ".#..#..#...", "...#..#..#.", "..#.......#", "..........."],
	"sonde7_aura": [".#########.", ".#+++#+++#.", ".#+**#**+#.", ".#+*###*+#.", ".####*####.", ".#+*###*+#.", "..#+*#*+#..", "..#++#++#..", "...#+#+#...", "....###....", ".....#....."],
	"irrtuermer_n": ["...........", "...........", "........*..", "########.*.", "#******#...", "#+######...", "#+##.......", "#+##.......", "####.......", "...........", "..........."],
	"irrtuermer_q": ["......**...", ".....**....", "....**.....", "...***.....", "..*****....", "....***....", "....**.....", "...**......", "#.**.....#.", "##*.....##.", "##########."],
	"irrtuermer_e": ["..#######..", ".#.......#.", ".#.*...*.#.", ".#.*...*.#.", ".#.......#.", ".#..***..#.", "..#######..", "...#...#...", "..##...##..", "...........", "..+++++++.."],
	"irrtuermer_r": ["#.#######.#", ".#.......#.", "#..*...*..#", "#.***.***.#", "#..*...*..#", "#.........#", "#.*.....*.#", "#..*****..#", ".#.......#.", "..#######..", ".##.....##."],
	"irrtuermer_aura": ["....###....", ".##.###.##.", ".#########.", "..##+++##..", "###+...+###", "###+.*.+###", "###+...+###", "..##+++##..", ".#########.", ".##.###.##.", "....###...."],
	"paul_n": ["...........", "....###....", "..##***##..", "..#*#+#*#..", ".#**#+#**#.", ".#**#+#**#.", ".#**#+#**#.", "..#*#+#*#..", "..##***##..", "....###....", "..........."],
	"paul_q": ["...........", "#....#.....", "##...##....", "#*#..#*#...", "#**#.#**#..", "#***##***#.", "#**#.#**#..", "#*#..#*#...", "##...##....", "#....#.....", "..........."],
	"paul_e": ["...####....", "..#****##..", ".#*******#.", "#*********#", ".#########.", "...........", "..*...*..*.", "...........", ".*..*...*..", "......*....", "..*......*."],
	"paul_r": ["...#####...", "..#.....#..", ".#...*...#.", "#....*....#", "#....*....#", "#....****.#", "#.........#", ".#.......#.", "..#....##.*", "...####..**", "........***"],
	"paul_aura": ["...........", "......***..", ".....*###*.", ".....*###*.", "..***.***..", ".*###*.....", ".*###*.***.", "..***.*###*", "......*###*", ".......***.", "..........."],
}


static func held(id: String) -> Dictionary:
	return HELDEN.get(id, HELDEN["brakk"])


static func akzent(id: String) -> Color:
	return Color(str(held(id)["akzent"]))


## [Name, Kurztext] eines Platzes ("n", "q", "e", "aura", "r").
static func platz(id: String, p: String) -> Array:
	if p == "aura":
		return [Werte.HELD_AURA[id]["name"], Werte.HELD_AURA[id]["text"]]
	return [held(id)[p]["name"], held(id)[p]["text"]]


static func symbol(ci: CanvasItem, id: String, p: String, mitte: Vector2, px: float, farbe: Color) -> void:
	var b: Array = SYMBOLE.get("%s_%s" % [id, p], [])
	var o := (mitte - Vector2(11, 11) * px / 2.0).round()
	for y in b.size():
		for x in 11:
			var c := (b[y] as String)[x]
			if c != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), farbe.lightened(0.6) if c == "*" else (farbe.darkened(0.5) if c == "+" else farbe))


## Tafelgrund im Stil des Helden: Holo-Insel in seiner Farbe, dazu sein Beiwerk am Rand.
static func tafel(ci: CanvasItem, id: String, r: Rect2, zeit: float, gross: bool) -> void:
	var a := akzent(id)
	if id == "paul":   # Koffer: Leder, Naht, goldene Ecken
		ci.draw_colored_polygon(Stil.fase(r, 5.0), Color("1a0e0a"))
		ci.draw_colored_polygon(Stil.fase(r.grow(-1.0), 4.5), Color("4a2a20"))
		ci.draw_colored_polygon(Stil.fase(r.grow(-3.0), 3.5), Color("2e1814"))
		var x := r.position.x + 9.0
		while x < r.end.x - 11.0:
			ci.draw_rect(Rect2(x, r.position.y + 1.5, 4.0, 1.0), Color("c87743", 0.8))
			ci.draw_rect(Rect2(x, r.end.y - 2.5, 4.0, 1.0), Color("c87743", 0.8))
			x += 7.0
		for e: Array in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [Vector2(r.position.x, r.end.y), 1, -1], [r.end, -1, -1]]:
			var p: Vector2 = e[0]
			var sx := float(e[1])
			var sy := float(e[2])
			ci.draw_colored_polygon(PackedVector2Array([p, p + Vector2(9 * sx, 0), p + Vector2(0, 9 * sy)]), Color("c9952e"))
			ci.draw_rect(Rect2(p + Vector2(2.5 * sx, 2.5 * sy) - Vector2(1, 1), Vector2(2, 2)), Color("ffd66b"))
		return
	Stil.holo_insel(ci, r, zeit, 1.0, a, true)
	ci.draw_colored_polygon(Stil.holo_umriss(r, minf(12.0, minf(r.size.x, r.size.y) * 0.25)), Color(0.05, 0.03, 0.1, 0.82))
	if not gross:
		return
	match id:
		"brakk":   # Ehrenkordel: geflochtene Schnur mit Quaste an der rechten Schulter
			for i in 9:
				var p := Vector2(r.end.x - 34.0 + i * 3.0, r.position.y + 4.0 + sin(i / 8.0 * PI) * 9.0)
				ci.draw_rect(Rect2(p.round(), Vector2(3, 2)), Color("ffd34d") if i % 2 == 0 else Color("a5701f"))
			for i in 3:
				ci.draw_rect(Rect2(r.end.x - 11.0 + i * 2.0, r.position.y + 6.0, 1.0, 7.0), Color("ffd34d"))
		"sonde7":   # Messskala und Zielwinkel
			for i in int((r.size.y - 30.0) / 6.0):
				ci.draw_rect(Rect2(r.end.x - (6.0 if i % 4 == 0 else 4.0), r.position.y + 16.0 + i * 6.0, 4.0 if i % 4 == 0 else 2.0, 1.0), Color(a, 0.7))
			for s: float in [0.0, 1.0]:
				var p := Vector2(lerpf(r.position.x + 4.0, r.end.x - 5.0, s), r.end.y - 5.0)
				ci.draw_rect(Rect2(p - Vector2(4.0 * s, 0), Vector2(5, 1)), Color.WHITE)
				ci.draw_rect(Rect2(p - Vector2(0, 4), Vector2(1, 5)), Color.WHITE)
		"irrtuermer":   # Blaupause: Millimeterpapier und ein Zahnrad, das langsam läuft
			var g := r.grow(-3.0)
			var x := g.position.x + 8.0
			while x < g.end.x:
				ci.draw_rect(Rect2(x, g.position.y + 8.0, 1.0, g.size.y - 16.0), Color(a, 0.07))
				x += 8.0
			var y := g.position.y + 10.0
			while y < g.end.y - 8.0:
				ci.draw_rect(Rect2(g.position.x, y, g.size.x, 1.0), Color(a, 0.07))
				y += 8.0
			zahnrad(ci, Vector2(r.end.x - 13.0, r.position.y + 13.0), 8.0, zeit * 0.5, Color("f0c040"))
			zahnrad(ci, Vector2(r.end.x - 26.0, r.position.y + 9.0), 5.0, -zeit * 0.8, a)


static func zahnrad(ci: CanvasItem, m: Vector2, r: float, winkel: float, farbe: Color) -> void:
	for i in 8:
		var v := Vector2.RIGHT.rotated(winkel + TAU * i / 8.0)
		ci.draw_line(m + v * r * 0.6, m + v * r, farbe, 2.0)
	ci.draw_arc(m, r * 0.62, 0.0, TAU, 16, farbe, 2.0)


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
