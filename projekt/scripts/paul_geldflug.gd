class_name PaulGeldflug
extends Control
## Auftragslohn sichtbar machen: kleine Münzen fliegen im Bogen vom Auftragsfeld oben links ins Budget, dort springt
## kurz „+n“ auf. Liegt im HUD (Raster 640×360) über allem; zeichnet nur, solange etwas fliegt.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const FLUG := 0.55        # Sekunden je Münze
const ABSTAND := 0.045    # Verzug zwischen zwei Münzen
const PLUS_SEK := 1.4     # so lange steht „+n“ am Budget

var hud: Node
var _muenzen: Array = []  # {"von", "nach", "t", "bogen", "da", "klang"}
var _plus: Array = []     # [Betrag, Rest, Verzug]


## Lohn `betrag` zeigen (Auftraege._zahle, PaulNachlauf). Legt den Knoten im HUD bei Bedarf an.
## `nr`: der wievielte erledigte Auftrag nach dem Kampf (ab 1) – je Auftrag einen Halbton höher (PaulNachlauf.halbton).
static func zeige(spiel: Node, betrag: int, nr: int = 0) -> void:
	if betrag <= 0 or spiel.get("_hud") == null or not is_instance_valid(spiel._hud):
		return
	var hud: Node = spiel._hud
	var flug: PaulGeldflug = null
	for c: Node in (hud.wurzel as Control).get_children():
		if c is PaulGeldflug:
			flug = c
	if flug == null:
		flug = PaulGeldflug.new()
		flug.hud = hud
		flug.size = Vector2(640, 360)
		flug.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(hud.wurzel as Control).add_child(flug)
	flug.los(betrag, nr)


func _ready() -> void:
	set_process(false)


func los(betrag: int, nr: int = 0) -> void:
	var feld: Control = hud.get("_auftraege")
	var von := Vector2(320, 180)
	if feld != null and feld.visible:
		von = feld.position + Vector2(feld.size.x - 24.0, 12.0)
	var nach: Vector2 = hud.budget_punkt()
	var n := clampi(betrag / 15, 4, 12)
	for i in n:
		_muenzen.append({"von": von + Vector2(randf_range(-6, 6), randf_range(-4, 4)), "nach": nach, "t": -i * ABSTAND,
			"bogen": randf_range(18.0, 34.0), "da": false, "klang": PaulNachlauf.halbton(nr) if i == 0 else 0.0, "leiser": PaulNachlauf.glocke(nr)})
	if not _plus.is_empty() and float(_plus[-1][1]) > PLUS_SEK - 0.6:   # kurz nacheinander: ein „+n“ mit der Summe
		_plus[-1][0] = int(_plus[-1][0]) + betrag
		_plus[-1][1] = PLUS_SEK
	else:
		_plus.append([betrag, PLUS_SEK, FLUG + (n - 1) * ABSTAND * 0.5])
	set_process(true)


func _process(dt: float) -> void:
	for m: Dictionary in _muenzen:
		m["t"] = float(m["t"]) + dt
		if not bool(m["da"]) and float(m["t"]) >= FLUG:
			m["da"] = true
			if float(m["klang"]) > 0.0:   # die erste Münze landet: Münzen auf Holz, warmer Zweiklang
				Ton.spiele(hud.spiel, "paul_muenzflug", -6.0 if bool(m["leiser"]) else -3.0, 0.0, "gold_zaehlen", 0.0, float(m["klang"]))
	_muenzen = _muenzen.filter(func(m: Dictionary) -> bool: return not bool(m["da"]))
	for p: Array in _plus:
		if float(p[2]) > 0.0:
			p[2] = float(p[2]) - dt
		else:
			p[1] = float(p[1]) - dt
	_plus = _plus.filter(func(p: Array) -> bool: return float(p[1]) > 0.0)
	queue_redraw()
	if _muenzen.is_empty() and _plus.is_empty():
		set_process(false)


func _draw() -> void:
	for m: Dictionary in _muenzen:
		var t := float(m["t"])
		if t < 0.0:
			continue
		var k := clampf(t / FLUG, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var von: Vector2 = m["von"]
		var nach: Vector2 = m["nach"]
		var mitte := (von + nach) / 2.0 + Vector2(0, -float(m["bogen"]))
		var p := von.lerp(mitte, k).lerp(mitte.lerp(nach, k), k)   # Bogen (quadratische Bézier)
		p = p.round()
		var breit := 2.0 if int(t * 14.0) % 2 == 0 else 1.0   # dreht sich: schmal, breit
		draw_rect(Rect2(p - Vector2(breit + 1.0, 3.0), Vector2(breit * 2.0 + 2.0, 6.0)), Color("7a5418"))
		draw_rect(Rect2(p - Vector2(breit, 2.0), Vector2(breit * 2.0, 4.0)), Color("ffd66b"))
	var nach_budget: Vector2 = hud.budget_punkt()
	var y := 0.0
	for p: Array in _plus:
		if float(p[2]) > 0.0:
			continue
		var rest := float(p[1])
		var a := clampf(rest / 0.4, 0.0, 1.0)
		var hoch := (PLUS_SEK - rest) * 8.0
		var gr := Stil.GROSS
		Stil.titel(self, nach_budget + Vector2(2.0, 18.0 + y - hoch), "+%d" % int(p[0]), gr, Color(Stil.GOLD, a))
		y += 12.0
