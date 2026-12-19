class_name Nachschlag
extends Control
## Formationen [H] (16.11.2026 im Stil der neuen Oberfläche, wie die Übersicht [I]): bekannte Erdwall-Formationen
## als Skizzen mit Stärke und Schwäche. Links neun Kärtchen, rechts die gewählte groß mit Erklärung und Legende.
## Nur zum Ansehen und Ideen holen – gebaut wird weiter von Hand. Gezeichnet im UI-Raster 640×360 (zweifach skaliert).
## Die Pläne sind für die große Karte (28×14, Zone Spalten 0–2, Basis 3×2 um (26, 7)) neu gezeichnet; die alten für die
## normale Karte stehen weiter in werkzeuge/plaene.gd (Probeläufe). Der gestrichelte Weg ist der kürzeste Weg der
## Gegner vom Start über beide Checkpoints in die Basis (Tore und Fabriken sperren, wie im Spiel).
## Alte Fassung: _vor_formationen/nachschlag.gd.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const RAHMEN_R := Rect2(8, 8, 624, 344)
## links die Holo-Reiterleiste, rechts die Vorschau aus der echten Spielgrafik
## (FormationVorschau, 2:1 wie die Karte), darunter Stark/Anfällig und die Kennzahlen als Holo-Felder.
const LEISTE := Rect2(14, 38, 136, 306)
const REITER_SCHRITT := 34.0
const VORSCHAU_R := Rect2(158, 36, 468, 234)
const SCHLIESSEN := Rect2(604, 13, 20, 17)
const GUT := Color("8dff8a")
const SCHLECHT := Color("ff8a7a")

## Plan -> [Name, wofür gut, wofür anfällig]
const TEXTE := {
	"1-schlauch": ["Serpentine", "Längster Weg, wächst mit dem Nachschub Wand für Wand (jede Runde 5 Erdwälle und 1 Stellung gratis).", "Sprenger, Checkpoints tief im Gang, keine Türme."],
	"2-kamm": ["Zahnreihe", "Langer Weg, weite Sicht, jeder Zahn stützt einen Turm.", "Braucht viele Erdwälle und Türme: Der Nachschub reicht lange nicht, halb gebaut ist sie wenig wert."],
	"3-zitadelle": ["Kernwerk", "Ein Wallstück: alle sehen alles. Fabriken im Kern, Tor als Ausgang.", "Kurzer Weg, dünne Arme für Sprenger."],
	"4-inseln": ["Geschützinseln", "Viel Feuerkraft, kurze Fußwege.", "Keine Wegführung, erst mit Türmen stark."],
	"5-doppelriegel": ["Doppelriegel", "Sprengsicher und billig, die dicke Mauer stützt Türme.", "Kürzester Weg, nah an der Schleuder."],
	"6-gestaffelt": ["Gestaffelte Linien", "Billig und schnell gebaut.", "Die Linien verdecken sich die Sicht."],
	"7-kamm-mit-kern": ["Zahnreihe mit Kern", "Langer Weg und geschützte Fabriken mit Tor.", "Dünne Zähne für Sprenger."],
	"8-riegel-und-schlauch": ["Sperre und Serpentine", "Türme vorn, langer Weg dahinter.", "Sprenger, Checkpoints tief im Gang."],
	"9-dicker-schlauch": ["Doppelserpentine", "Sprengsicher, Stützen für mehrere Türme.", "Doppelt so viele Erdwälle: mit dem Nachschub allein erst spät fertig, und erst dann stark."],
}

const PLAENE_GROSS := {
	"1-schlauch": [
		".....#...#...#...#...#......",
		".....#.#.#.#.#.#.#.#.#.#.F..",
		".....#.#.#.#.#.#.#.#.#.#....",
		".....#.#.#.#.#.#.#.#.#.#.F..",
		".....S.S.S.S.S.S.S.S.S.S....",
		".....#.#.#.#.#.#.#.#.#.#....",
		".....#.#1#.#.#.#.#.#.#.#....",
		".....#.#.#.#.#.#.#2#.#.#....",
		".....#.#.#.#.#.#.#.#.#.#....",
		".....S.S.S.S.S.S.S.S.S.S....",
		".....#.#.#.#.#.#.#.#.#.#.F..",
		".....#.#.#.#.#.#.#.#.#.#....",
		".....#.#.#.#.#.#.#.#.#.#.F..",
		".......#...#...#...#...#....",
	],
	"2-kamm": [
		"....##T###T###T###T###T###..",
		"......#...#...#...#...#.....",
		"......#...#...#...#...#.....",
		"....F.#...#...#...#...#..F..",
		"......#.#.#.#.#.#.#.#.#.....",
		"......#.#.#.#.#.#.#.#.#.....",
		"......S.#1S.#.S.#.S.#.S.....",
		"......#.#.#.#.#.#.#2#.#.....",
		"......#.S.#.S.#.S.#.S.#.....",
		"......#.#.#.#.#.#.#.#.#.....",
		"....F...#...#...#...#....F..",
		"........#...#...#...#.......",
		"........#...#...#...#...F...",
		"....####T###T###T###T####...",
	],
	"3-zitadelle": [
		"............................",
		"...........S......S.........",
		"...........#......#.....F...",
		"...........#......#.........",
		"......S####T###########S....",
		"...........#......#.........",
		"........1..#.F..F.O.........",
		"...........#.F..F.#..2......",
		"...........#......#.........",
		"......S###########T####S....",
		"...........#......#.........",
		"...........#......#.....F...",
		"...........S......S.........",
		"............................",
	],
	"4-inseln": [
		"............................",
		"......S...........S.........",
		".....#T#.........#T#........",
		"......S...........S.........",
		".........F.....F.....F......",
		"............S...............",
		"...........#T#......2..S....",
		".........1..S.........#T#...",
		".......................S....",
		".........F.....F............",
		"......S...........S.........",
		".....#T#.........#T#........",
		"......S...........S.........",
		"............................",
	],
	"5-doppelriegel": [
		"....##......................",
		"....T#......................",
		"....#S.F....................",
		"....#S....F.................",
		"....##......................",
		"............................",
		".........1..................",
		"..................2.........",
		"............................",
		"....##......................",
		"....#S....F.................",
		"....#S.F....................",
		"....T#......................",
		"....##..F...................",
	],
	"6-gestaffelt": [
		".......#.....#.....#........",
		".......#...........#........",
		".......S..F..S.....S........",
		".......#.....#.....#..F.....",
		".......#.....#..F..#........",
		".......S.....S.....S........",
		"..........1..#..............",
		".............#...2..........",
		".......S.....S.....S........",
		".......#.....#..F..#........",
		".......#.....#.....#........",
		".......S..F..S.....S........",
		".......#...........#........",
		".......#.....#.....#........",
	],
	"7-kamm-mit-kern": [
		"....##T###T###T###########..",
		"......#...#...#....#.....#..",
		"......#...#...#....#.FFF.#..",
		"......#...#...#....S.....S..",
		"......#.#.#.#.#.#..#.....#..",
		"......#.#.#.#.#.#..T##O###..",
		"......S.#1S.#.S.#...........",
		"......#.#.#.#.#.#...........",
		"......#.S.#.S.#.S...........",
		"......#.#.#.#.#.#.2.........",
		"........#...#...#.....F.....",
		"........#...#...#...........",
		"........#...#...#.......F...",
		"....####T###T###T###........",
	],
	"8-riegel-und-schlauch": [
		"....##...#...#...#...#......",
		"....T#...#.#.#.#.#.#.#.#.F..",
		"....#S...#.#.#.#.#.#.#.#....",
		"....#S...#.#.#.#.#.#.#.#.F..",
		"....##...#.#.#.#.#.#.#.#....",
		".........#.#.#.#.#.#.#.#....",
		".......1.S.S.S.S.S.S.S.S....",
		".........#.#.#.#.#2#.#.#....",
		".........#.#.#.#.#.#.#.#....",
		"....##...#.#.#.#.#.#.#.#....",
		"....#S...#.#.#.#.#.#.#.#.F..",
		"....#S...#.#.#.#.#.#.#.#....",
		"....T#...#.#.#.#.#.#.#.#.F..",
		"....##.....#...#...#...#....",
	],
	"9-dicker-schlauch": [
		".....##........##...........",
		".....##........##...........",
		".....##...##...##...##..F...",
		".....T#.F.T#...T#.F.T#......",
		".....##...##...##...##......",
		".....##...##...##...##......",
		".....#S...#S...#S...#S......",
		".....##.1.##...##.2.##......",
		".....##...##...##...##......",
		".....T#...T#...T#...T#......",
		".....##...##.F.##...##.F....",
		".....##...##...##...##......",
		"..........##........##......",
		"..........##........##......",
	],
}
const SP := 28
const ZE := 14
const START := Vector2i(0, 6)
const BASIS := Vector2i(26, 7)

## Farben der Skizze (wie die Tech-Mauer im Spiel: Stahlgrau, Cyan für alles Eigene, Kupfer für die Myriaden)
const BODEN := Color("1e2a24")
const BODEN_RASTER := Color("26342c")
const ZONE := Color("3a2a20")
const WALL := Color("7d8898")
const WALL_KANTE := Color("a9b4c2")
const STELLUNG := Color("7fe0ff")
const TURM := Color("ffd34d")
const TOR := Color("15171c")
const FABRIK := Color("9a7be0")
const CHECKPOINT := Color("e08a4f")
const BASIS_FARBE := Color("7fe0ff")

var _wahl := 0
var _maus := Vector2(-100, -100)
var _zeit := 0.0
var _namen: Array = []
var _wege := {}                # Plan -> Weg der Gegner (einmal berechnet)
var _angepasst := {}           # Plan -> an die laufende Partie angepasster Plan (Checkpoints und Basis von dort)
var _basis := BASIS
var _aktiv := false            # passen die Pläne gerade zur Karte der laufenden Partie?
var _vorschau: FormationVorschau = null   # entsteht beim ersten Öffnen
var _wahl_seit := -10.0        # seit wann der Reiter gewählt ist (Einblenden der Vorschau)


func _ready() -> void:
	size = Vector2(640, 360)
	scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	Bildflaeche.mittig(self)   # aspect expand: Tafelfläche mittig
	mouse_filter = Control.MOUSE_FILTER_STOP   # solange die Karte offen ist, wird nicht versehentlich gebaut
	visible = false
	_namen = PLAENE_GROSS.keys()
	visibility_changed.connect(_sichtbar_geaendert)


func umschalten() -> void:
	if not visible:
		_passe_an()   # erst an die Karte anpassen, dann öffnen (die Vorschau baut beim Öffnen)
		_wahl_seit = _zeit
	visible = not visible
	if visible:
		_zeige_vorschau()
	queue_redraw()


## Die Vorschläge zeigen die Karte der laufenden Partie – mit ihren Checkpoints und ihrer Basis.
## Jeder Plan wird so gelegt (normal oder oben/unten gespiegelt), dass seine Checkpoints möglichst nah an den echten
## liegen; dann stehen Checkpoints und Basis genau dort, wo sie im Spiel sind, und Weg und Zahlen werden neu berechnet.
func _passe_an() -> void:
	_angepasst.clear()
	_wege.clear()
	_basis = BASIS
	_aktiv = false
	var welt := get_tree().current_scene
	if welt == null or welt.get("karte") == null:
		return
	var karte = welt.karte
	if Werte.SPALTEN != SP or Werte.ZEILEN != ZE or karte.checkpoints.size() < 2:
		return   # andere Kartengröße: die festen Beispiele bleiben
	_aktiv = true
	_basis = karte.basis
	var cps: Array = [karte.checkpoints[0], karte.checkpoints[1]]
	for name: String in PLAENE_GROSS:
		var beste: Array = []
		var beste_wert := 1 << 30
		for gespiegelt in [false, true]:
			var plan: Array = (PLAENE_GROSS[name] as Array).duplicate()
			if gespiegelt:
				plan.reverse()
			var wert := 0
			for i in 2:
				for y in plan.size():
					var x := (plan[y] as String).find(str(i + 1))
					if x >= 0:
						wert += absi(x - cps[i].x) + absi(y - cps[i].y)
			if wert < beste_wert:
				beste_wert = wert
				beste = plan
		var zeilen: Array = []
		for y in ZE:
			zeilen.append((beste[y] as String).replace("1", ".").replace("2", "."))
		# Basis (3×2) und Checkpoints freiräumen, dann die echten Checkpoints setzen
		for y in range(_basis.y - 1, _basis.y + 1):
			for x in range(_basis.x - 1, _basis.x + 2):
				_setze(zeilen, x, y, ".")
		for i in 2:
			_setze(zeilen, cps[i].x, cps[i].y, str(i + 1))
		_angepasst[name] = zeilen
		# Sperren die Mauern die echten Checkpoints ein, wird dort ein Durchgang geöffnet (kürzester Weg durch die Mauern)
		if _weg(name).is_empty():
			var von: Vector2i = START
			for ziel: Vector2i in [cps[0], cps[1], _basis]:
				for z: Vector2i in _bfs(_alle_frei(), von, ziel):
					if str(zeilen[z.y][z.x]) in ["#", "S", "T", "O", "F"]:
						_setze(zeilen, z.x, z.y, ".")
				von = ziel
			_wege.erase(name)


func _alle_frei() -> Array:
	var leer: Array = []
	for y in ZE:
		leer.append(".".repeat(SP))
	return leer


func _setze(zeilen: Array, x: int, y: int, c: String) -> void:
	if y < 0 or y >= zeilen.size() or x < 0 or x >= (zeilen[y] as String).length():
		return
	var z: String = zeilen[y]
	zeilen[y] = z.substr(0, x) + c + z.substr(x + 1)


func _plan(name: String) -> Array:
	return _angepasst.get(name, PLAENE_GROSS[name])


func _process(delta: float) -> void:
	if visible:
		_zeit += delta
		_vorschau_groesse()
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if event is InputEventMouseMotion:
		_maus = event.position
	elif event is InputEventMouseButton and event.pressed:
		var p: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and SCHLIESSEN.has_point(p)):
			visible = false
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		for i in _namen.size():
			if _reiter_recht(i).has_point(p) and i != _wahl:
				_wahl = i
				_wahl_seit = _zeit
				Ton.spiele(self, "reiter", 0.0, 0.0, "ui-klick")
				_zeige_vorschau()
				return


## links eine Holo-Reiterleiste mit den neun Namen.
func _reiter_recht(i: int) -> Rect2:
	return Rect2(LEISTE.position + Vector2(0, i * REITER_SCHRITT), Vector2(LEISTE.size.x, REITER_SCHRITT - 3.0))


# ------------------------------------------------------------------ Vorschau (echte Spielgrafik)

## Die Vorschau entsteht beim ersten Öffnen und läuft nur, solange [H] offen ist. Am Handy/Tablet
## (ohne Maus) und ohne neue Grafik bleibt die Skizze – eine zweite HD-2D-Ansicht wäre dort zu schwer.
func _sichtbar_geaendert() -> void:
	Ton.spiele(self, "ui-fenster-auf" if visible else "ui-fenster-zu")
	if not visible:
		TafelKlick.zu()
	if visible and _mit_vorschau() and _vorschau == null:
		_vorschau = FormationVorschau.new()
		_vorschau_groesse()   # vor dem Einhängen: die HD-Ansicht richtet ihre Kamera nach dieser Größe ein
		add_child(_vorschau)
	if _vorschau != null:
		_vorschau.an = visible


func _mit_vorschau() -> bool:
	return Werte.grafik_hd and not Touch.ohne_maus() and Werte.SPALTEN == SP and Werte.ZEILEN == ZE


var _vorschau_stand := ""

## Baut die Anlage des gewählten Plans in der Vorschau – nur, wenn sie sich geändert hat.
func _zeige_vorschau() -> void:
	if _vorschau == null:
		return
	var plan := _plan(_namen[_wahl])
	var stand := str([plan, _basis].hash())
	if stand != _vorschau_stand:
		_vorschau_stand = stand
		_vorschau.zeige(plan, _basis)


## Größe der Vorschau in echten Bildschirmpixeln (scharf bei 720p und 1080p).
func _vorschau_groesse() -> void:
	if _vorschau == null:
		return
	var soll := Vector2i((VORSCHAU_R.size * Stil.skala()).round())
	if _vorschau.size != soll:
		_vorschau.size = soll


# ------------------------------------------------------------------ Zeichnen

func _draw() -> void:
	Stil.mindest = Stil.lesbar(0)   # größere Schrift am Handy
	_male_tafeln()
	Stil.mindest = 0


func _male_tafeln() -> void:
	draw_rect(Rect2(Vector2(-8, -8), size + Vector2(16, 16)), Color(0.02, 0.02, 0.05, 0.72))
	draw_colored_polygon(Stil.holo_umriss(RAHMEN_R, 12.0), Color(0.04, 0.02, 0.1, 0.8))
	Stil.holo_tafel(self, RAHMEN_R, 1.0, _zeit, false)
	Stil.symbol(self, "raster", Vector2(25, 21), 1.0, Stil.HOLO_TEXT)
	Stil.holo = true
	Stil.schreibe(self, Vector2(34, 21), tr("Formationen").to_upper(), Stil.GROSS, Color.WHITE)
	Stil.holo = false
	var tipp := (tr("Auf deine Karte gelegt: deine Checkpoints und deine Basis") + " · " if _aktiv else "") + (tr("Ideen, keine Vorschrift · × schließt") if Touch.ohne_maus() else tr("Ideen, keine Vorschrift · [H] schließt"))
	Stil.schreibe(self, Vector2(SCHLIESSEN.position.x - 8.0 - Stil.breite(tipp, Stil.KLEIN), 21), tipp, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.55))
	var zu_an := SCHLIESSEN.has_point(_maus)
	Stil.holo_feld(self, SCHLIESSEN, zu_an)
	var m := SCHLIESSEN.get_center().floor()
	for i in range(-3, 4):
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			draw_rect(Rect2(m + d * float(i) - Vector2(0.5, 0.5), Vector2(1, 1)), Color.WHITE if zu_an else Stil.HOLO_TEXT)
	for i in _namen.size():
		_zeichne_reiter(i)
	_zeichne_tafel(_namen[_wahl])


## Reiter: Name in der Holo-Schrift, darunter klein Weg und Türme; der gewählte mit Doppelkante und Anschluss zur Vorschau.
func _zeichne_reiter(i: int) -> void:
	var r := _reiter_recht(i)
	var an := i == _wahl
	var drueber := r.has_point(_maus)
	Stil.holo_feld(self, r, an or drueber)
	if an:
		draw_rect(Rect2(r.position.x + 4.0, r.position.y - 2.0, r.size.x - 8.0, 1.0), Color(Stil.HOLO_TEXT, 0.9))
		draw_rect(Rect2(r.end.x, roundf(r.get_center().y), VORSCHAU_R.position.x - r.end.x, 1.0), Color(Stil.HOLO_HELL, 0.6))   # Leitung zur Vorschau
		draw_rect(Rect2(r.position.x + 1.0, r.position.y + 4.0, 2.0, r.size.y - 8.0), Stil.HOLO_TEXT)
	var texte: Array = TEXTE.get(_namen[i], [_namen[i], "", ""])
	Stil.holo = true
	Stil.schreibe(self, r.position + Vector2(8, 10), tr(str(texte[0])), Stil.NORMAL, Color.WHITE if an else (Stil.HOLO_TEXT if drueber else Color(Stil.HOLO_TEXT, 0.75)))
	Stil.holo = false
	var z := _zaehle(_namen[i])
	var weg := tr("Weg %d Felder") % z["weg"] if z["weg"] > 0 else tr("kein Durchgang")
	Stil.schreibe(self, r.position + Vector2(8, 22), "%s · %d %s" % [weg, z["turm"], tr("Türme")], Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.55))


func _zeichne_tafel(plan_name: String) -> void:
	var texte: Array = TEXTE.get(plan_name, [plan_name, "", ""])
	# Vorschau: echte Spielgrafik (FormationVorschau) im Holo-Rahmen; sonst die Skizze
	var v := VORSCHAU_R
	draw_rect(v.grow(1.0), Color(0.03, 0.02, 0.07))
	if _vorschau != null:
		var w := UiBewegung.auf(_zeit - _wahl_seit)
		draw_texture_rect(_vorschau.get_texture(), v, false, Color(1, 1, 1, w))
	else:
		var k := floorf(minf(v.size.x / SP, v.size.y / ZE))
		_skizze(plan_name, (v.get_center() - Vector2(SP, ZE) * k / 2.0).round(), k, true)
	var kontur := Stil.holo_umriss(v.grow(1.0), 8.0)
	kontur.append(kontur[0])
	draw_polyline(kontur, Color(Stil.HOLO_HELL, 0.7), 1.0)
	draw_rect(Rect2(v.position.x + 9.0, v.position.y - 2.0, v.size.x * 0.35, 1.0), Color(Stil.HOLO_TEXT, 0.9))   # Reiter-Kante
	Stil.holo = true
	var titel := tr(str(texte[0])).to_upper()
	var tb := Stil.breite(titel, Stil.GROSS)
	Stil.holo = false
	var schild := Rect2(v.position + Vector2(8, 7), Vector2(tb + 16.0, 18))
	draw_colored_polygon(Stil.holo_umriss(schild, 4.0), Color(0.05, 0.02, 0.12, 0.7))
	Stil.holo = true
	Stil.schreibe(self, schild.position + Vector2(8, 9), titel, Stil.GROSS, Color.WHITE)
	Stil.holo = false
	# Stark / Anfällig als Holo-Felder nebeneinander
	var handy := Touch.ohne_maus()   # größere Schrift: die zwei Felder höher, dafür ohne Luft dazwischen
	var y := v.end.y + (3.0 if handy else 7.0)
	var hb := floorf((v.size.x - 6.0) / 2.0)
	for j in 2:
		var teil: Array = [[tr("Stark"), texte[1], GUT], [tr("Anfällig"), texte[2], SCHLECHT]][j]
		var feld := Rect2(Vector2(v.position.x + j * (hb + 6.0), y), Vector2(hb, 48.0 if handy else 40.0))
		Stil.holo_feld(self, feld, false)
		draw_rect(Rect2(feld.position.x + 1.0, feld.position.y + 5.0, 2.0, feld.size.y - 10.0), teil[2])
		Stil.schreibe(self, feld.position + Vector2(8, 7), str(teil[0]), Stil.KLEIN, teil[2])
		Stil.absatz(self, feld.position + Vector2(8, 13), tr(str(teil[1])), feld.size.x - 14.0, Stil.NORMAL, Color.WHITE)
	# Kennzahlen als Holo-Felder
	var z := _zaehle(plan_name)
	var felder := [[tr("Gegnerweg"), tr("%d Felder") % z["weg"] if z["weg"] > 0 else tr("zu", "weg")], [tr("Wallfelder"), z["wall"]], [tr("Stellungen"), z["stellung"]], [tr("Türme"), z["turm"]]]
	var fw := floorf((v.size.x - 3.0 * 6.0) / 4.0)
	y += 51.0 if handy else 46.0
	for i in felder.size():
		var feld := Rect2(Vector2(v.position.x + i * (fw + 6.0), y), Vector2(fw, 24))
		Stil.holo_feld(self, feld, false)
		Stil.schreibe(self, feld.position + Vector2(6, 7), str(felder[i][0]), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
		Stil.schreibe(self, feld.position + Vector2(6, 17), str(felder[i][1]), Stil.NORMAL, Color.WHITE)


## Skizze eines Plans auf der großen Karte: k UI-Pixel je Feld. Mauern mit heller Krone und dunkler Flanke (wie die
## Tech-Mauer), Zone der Myriaden links in Kupfer, Basis rechts, darüber der Weg der Gegner als wandernde Punkte.
func _skizze(plan_name: String, ecke: Vector2, k: float, lebendig: bool) -> void:
	var plan: Array = _plan(plan_name)
	draw_rect(Rect2(ecke, Vector2(SP, ZE) * k), BODEN)
	if k >= 6.0:
		for x in range(1, SP):
			draw_rect(Rect2(ecke + Vector2(x * k, 0), Vector2(1, ZE * k)), BODEN_RASTER)
		for y in range(1, ZE):
			draw_rect(Rect2(ecke + Vector2(0, y * k), Vector2(SP * k, 1)), BODEN_RASTER)
	draw_rect(Rect2(ecke, Vector2(3 * k, ZE * k)), ZONE)
	draw_rect(Rect2(ecke + Vector2(3 * k - 1.0, 0), Vector2(1, ZE * k)), Color(Stil.KUPFER, 0.5))
	# Basis 3×2
	var basis := Rect2(ecke + Vector2(_basis.x - 1, _basis.y - 1) * k, Vector2(3, 2) * k).grow(-maxf(0.5, k / 8.0))
	draw_rect(basis, Color(BASIS_FARBE, 0.22))
	draw_rect(basis, BASIS_FARBE, false, 1.0)
	# Weg der Gegner
	var weg := _weg(plan_name)
	if weg.size() > 1:
		var schritt := 0.5 if k >= 6.0 else 1.0
		var lauf := fmod(_zeit * 4.0, 2.0) if lebendig else 0.0
		for i in weg.size() - 1:
			var a: Vector2 = ecke + (Vector2(weg[i]) + Vector2(0.5, 0.5)) * k
			var b: Vector2 = ecke + (Vector2(weg[i + 1]) + Vector2(0.5, 0.5)) * k
			var t := 0.0
			while t < 1.0:
				if fmod(i + t + 2.0 - lauf, 2.0) < 1.0:
					var p := a.lerp(b, t).round()
					var d := maxf(1.0, floorf(k / 5.0))
					draw_rect(Rect2(p - Vector2(d, d) / 2.0, Vector2(d, d)), Color(Stil.KUPFER, 0.75))
				t += schritt
	var puls := 0.75 + 0.25 * sin(_zeit * 3.0)
	for y in plan.size():
		for x in (plan[y] as String).length():
			var c: String = plan[y][x]
			var feld := Rect2(ecke + Vector2(x, y) * k, Vector2(k, k))
			var rand := maxf(1.0, floorf(k / 4.0))
			var innen := feld.grow(-rand)
			match c:
				"#":
					_mauer(feld, k, plan, x, y)
				"S":
					_mauer(feld, k, plan, x, y)
					draw_rect(innen, Color(STELLUNG, 0.9))
				"T":
					_mauer(feld, k, plan, x, y)
					draw_rect(innen, TURM)
					if k >= 6.0:
						draw_rect(innen.grow(-1.0), TURM.lightened(0.35))
				"O":
					_mauer(feld, k, plan, x, y)
					draw_rect(innen, TOR)
					draw_rect(innen, Color(STELLUNG, 0.7), false, 1.0)
				"F":
					var f := feld.grow(-maxf(0.5, k / 8.0))
					draw_rect(f, FABRIK.darkened(0.3))
					draw_rect(Rect2(f.position, Vector2(f.size.x, f.size.y * 0.6)), FABRIK)
					if k >= 6.0:
						draw_rect(Rect2(f.get_center() - Vector2(1, 1), Vector2(2, 2)), Color(Stil.LEUCHT, 0.9))
				"B":
					draw_rect(feld.grow(-maxf(0.5, k / 8.0)), Stil.GOLD)
				"1", "2":
					var m := feld.get_center()
					var r := maxf(1.5, k * 0.36)
					draw_circle(m, r + 1.0, Color(0, 0, 0, 0.5))
					draw_circle(m, r, Color(CHECKPOINT, puls))
					if k >= 6.0:
						Stil.schreibe_mittig(self, m + Vector2(0, 0.5), c, Stil.KLEIN, Color.BLACK)


## Ein Mauerfeld. Mit `plan` bekommt nur die Oberkante einer Mauer die helle Krone und nur die Unterkante die
## dunkle Flanke – so wirken zusammenhängende Wälle wie ein Stück.
func _mauer(feld: Rect2, k: float, plan: Array = [], x: int = -1, y: int = -1) -> void:
	draw_rect(feld, WALL)
	var oben_frei := plan.is_empty() or y == 0 or not (str(plan[y - 1][x]) in ["#", "S", "T", "O"])
	var unten_frei := plan.is_empty() or y == ZE - 1 or not (str(plan[y + 1][x]) in ["#", "S", "T", "O"])
	var d := 2.0 if k >= 6.0 else 1.0
	if oben_frei:
		draw_rect(Rect2(feld.position, Vector2(feld.size.x, d)), WALL_KANTE)
	if unten_frei and k >= 6.0:
		draw_rect(Rect2(feld.position + Vector2(0, feld.size.y - d), Vector2(feld.size.x, d)), WALL.darkened(0.4))


## Kürzester Weg vom Start über Checkpoint 1 und 2 in die Basis (Breitensuche, vier Richtungen). Leer, wenn zu.
func _weg(plan_name: String) -> Array:
	if _wege.has(plan_name):
		return _wege[plan_name]
	var plan: Array = _plan(plan_name)
	var ziele: Array = []
	for c in ["1", "2"]:
		for y in plan.size():
			var x := (plan[y] as String).find(c)
			if x >= 0:
				ziele.append(Vector2i(x, y))
	ziele.append(_basis)
	var weg: Array = [START]
	var von := START
	for ziel: Vector2i in ziele:
		var stueck := _bfs(plan, von, ziel)
		if stueck.is_empty():
			weg = []
			break
		weg.append_array(stueck.slice(1))
		von = ziel
	_wege[plan_name] = weg
	return weg


func _bfs(plan: Array, a: Vector2i, b: Vector2i) -> Array:
	var vor := {a: a}
	var offen: Array = [a]
	while not offen.is_empty():
		var z: Vector2i = offen.pop_front()
		if z == b:
			var pfad: Array = [b]
			while pfad[0] != a:
				pfad.push_front(vor[pfad[0]])
			return pfad
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0)]:
			var n: Vector2i = z + d
			if n.x < 0 or n.y < 0 or n.x >= SP or n.y >= ZE or vor.has(n):
				continue
			if not (str(plan[n.y][n.x]) in [".", "1", "2"]):
				continue
			vor[n] = z
			offen.append(n)
	return []


## Wie viel steckt in einem Plan? Wallfelder zählen alles, was auf einem Wall steht (Stellung, Turm, Tor).
func _zaehle(plan_name: String) -> Dictionary:
	var z := {"wall": 0, "stellung": 0, "turm": 0, "fabrik": 0, "weg": maxi(0, _weg(plan_name).size() - 1)}
	for zeile: String in _plan(plan_name):
		for c in zeile:
			if c in ["#", "S", "T", "O"]:
				z["wall"] += 1
			if c == "S":
				z["stellung"] += 1
			elif c == "T":
				z["turm"] += 1
			elif c == "F":
				z["fabrik"] += 1
	return z
