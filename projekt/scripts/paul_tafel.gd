class_name PaulTafel
extends CanvasLayer
## 8.12. (Paul): Oberfläche des Anführers Paul – alles im Code gezeichnet (UI-Raster 640×360, doppelt skaliert wie das
## HUD). Teile:
##  Koffer   Pauls Aktenkoffer springt unten auf, die Auftragskarten fächern heraus (Seltenheit: Leicht matt, Normal
##           Schimmer, Schwer Goldrand mit Funken, Wahnsinn rot-gold, zittert, Glut). Gewählte Karte fliegt nach oben
##           links aufs Klemmbrett, die anderen zerfallen zu Münzen. [K] öffnet ihn wieder, [Esc] schließt.
##  Perks    „BEFÖRDERUNG!“ – drei Perk-Karten (Sechseck mit Zeichen), eine wählen.
##  Laden    [8] mit Figur: fünf Bau-Karten mit Bild und Preis. Klick auf einen gebauten Laden-Bau: seine Tafel.
##  Stempel  ERLEDIGT / GEWONNEN knallt in die Mitte (Münzregen), VERFEHLT verbrennt.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const KARTE := Vector2(116, 150)
const KOFFER := Vector2(150, 54)
const PERK_GOLD := Color("ffd66b")

var paul: PaulModus
var modus := ""                    # "", "koffer", "perks", "laden", "bau"
var bau_art := ""
var _t := 0.0                      # Zeit seit dem Öffnen
var _zeit := 0.0
var _wurzel: Control
var _flaeche: Control
var _knoepfe: Array = []           # [Rect2, Callable] – im letzten Bild gezeichnet
var _hover := -1
var _teilchen: Array = []          # [pos, vel, rest, farbe, groesse]
var _stempel: Array = []           # [text, farbe, rest, brennt]
var _flug: Array = []              # fliegende Karte: [von, rest, stufe_farbe]
var _bau_text := ""                # Ergebnis in der Bau-Tafel (Kapsel, Wette …)
var _kapsel_t := -1.0
var _pille: Control                # Klickfläche des Hinweises „Koffer wartet“ (nur er fängt Klicks, solange zu)


func _ready() -> void:
	layer = 90
	_wurzel = Control.new()
	_wurzel.size = Vector2(640, 360)
	_wurzel.scale = Vector2(2, 2)
	_wurzel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wurzel)
	_flaeche = Control.new()
	_flaeche.size = Vector2(640, 360)
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flaeche.draw.connect(_male)
	_flaeche.gui_input.connect(_eingabe)
	_wurzel.add_child(_flaeche)
	_pille = Control.new()
	_pille.position = Vector2(240, 50)
	_pille.size = Vector2(160, 16)
	_pille.mouse_filter = Control.MOUSE_FILTER_STOP
	_pille.visible = false
	_pille.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_pille.accept_event()
			if not paul.angebot.is_empty():
				koffer_auf()
			else:
				perks_auf())
	_wurzel.add_child(_pille)
	SichererRand.einpassen(_wurzel, 2.0)


func offen() -> bool:
	return modus != ""


func _auf(m: String) -> void:
	modus = m
	_t = 0.0
	_hover = -1
	_flaeche.mouse_filter = Control.MOUSE_FILTER_STOP
	Ton.spiele(paul.spiel, "ui-klick", 0.0)


func koffer_auf() -> void:
	if paul.angebot.is_empty():
		return
	_auf("koffer")
	Ton.spiele(paul.spiel, "tc-heavy", -8.0)


func perks_auf() -> void:
	if paul.perk_angebot.is_empty():
		return
	_auf("perks")
	for i in 40:
		_funke(Vector2(320, 70), PERK_GOLD, 120.0)


func laden_auf() -> void:
	_auf("laden")


func bau_auf(art: String) -> void:
	bau_art = art
	_bau_text = ""
	_kapsel_t = -1.0
	_auf("bau")


func zu() -> void:
	modus = ""
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE


func stempel(text: String, farbe: Color, brennt: bool = false) -> void:
	_stempel.append([text, farbe, 1.8, brennt])
	if not brennt:
		for i in 30:
			_teilchen.append([Vector2(randf_range(240, 400), randf_range(40, 70)), Vector2(randf_range(-30, 30), randf_range(-60, 10)),
				randf_range(0.8, 1.6), Color("ffd66b") if randf() < 0.6 else Color("c9952e"), 2.0])


func _process(delta: float) -> void:
	_t += delta
	_zeit += delta
	for p: Array in _teilchen:
		p[0] += p[1] * delta
		p[1].y += 140.0 * delta
		p[2] -= delta
	_teilchen = _teilchen.filter(func(p: Array) -> bool: return float(p[2]) > 0.0)
	for s: Array in _stempel:
		s[2] = float(s[2]) - delta
		if bool(s[3]) and randf() < 0.7:
			_teilchen.append([Vector2(320 + randf_range(-50, 50), 60 + randf_range(-6, 10)), Vector2(randf_range(-8, 8), randf_range(-50, -20)),
				randf_range(0.3, 0.7), [Color("e8945a"), Color("d0503a"), Color("f0c040")][randi() % 3], 2.0])
	_stempel = _stempel.filter(func(s: Array) -> bool: return float(s[2]) > 0.0)
	for f: Array in _flug:
		f[1] = float(f[1]) - delta
	_flug = _flug.filter(func(f: Array) -> bool: return float(f[1]) > 0.0)
	if _kapsel_t >= 0.0:
		_kapsel_t += delta
	# Wahnsinn glüht, Schwer funkelt
	if modus == "koffer" and _t > 0.4:
		for i in paul.angebot.size():
			var st := int(Auftraege.eintrag(str(paul.angebot[i]["id"]))["stufe"])
			var r := _karten_rect(i)
			if st == 3 and randf() < 0.5:
				_teilchen.append([Vector2(randf_range(r.position.x, r.end.x), r.end.y - 4), Vector2(randf_range(-6, 6), randf_range(-45, -25)),
					randf_range(0.4, 0.9), [Color("e8945a"), Color("ff8a7a"), Color("ffd66b")][randi() % 3], 2.0])
			elif st == 2 and randf() < 0.25:
				_teilchen.append([r.position + Vector2(randf() * r.size.x, randf() * r.size.y), Vector2(0, -10), 0.35, Color("fff2b0"), 1.0])
	_pille.visible = modus == "" and paul.spiel.phase == PaulModus.BAU and (not paul.angebot.is_empty() or paul.perk_offen > 0)
	_flaeche.queue_redraw()


# ------------------------------------------------------------------ Zeichnen

func _male() -> void:
	_knoepfe.clear()
	var ci := _flaeche
	if modus != "":
		ci.draw_rect(Rect2(Vector2.ZERO, Vector2(640, 360)), Color(0.03, 0.02, 0.06, minf(0.55, _t * 2.0)))
	match modus:
		"koffer":
			_male_koffer(ci)
		"perks":
			_male_perks(ci)
		"laden":
			_male_laden(ci)
		"bau":
			_male_bau(ci)
	if modus == "" and paul.spiel.phase == PaulModus.BAU and (not paul.angebot.is_empty() or paul.perk_offen > 0):
		_male_erinnerung(ci)
	_male_marken(ci)
	for f: Array in _flug:
		var k := 1.0 - float(f[1]) / 0.6
		var p: Vector2 = (f[0] as Vector2).lerp(Vector2(60, 70), ease(k, 0.4))
		var g := KARTE * lerpf(1.0, 0.25, k)
		Stil.holo_feld(ci, Rect2(p - g / 2.0, g), true, f[2], Color(f[2], 1.0 - k))
	for p: Array in _teilchen:
		ci.draw_rect(Rect2(p[0], Vector2(p[4], p[4])), Color(p[3], clampf(float(p[2]) * 2.0, 0.0, 1.0)))
	for s: Array in _stempel:
		_male_stempel(ci, s)


func _male_koffer(ci: Control) -> void:
	var mitte := Vector2(320, 318)
	var auf := clampf(_t / 0.3, 0.0, 1.0)
	# Koffer: Boden, Deckel klappt auf, Griff, Schlösser
	var boden := Rect2(mitte - Vector2(KOFFER.x / 2.0, KOFFER.y / 2.0 - 10), Vector2(KOFFER.x, KOFFER.y - 10))
	ci.draw_rect(boden.grow(2), Color("150520"))
	ci.draw_rect(boden, Color("5a3423"))
	ci.draw_rect(Rect2(boden.position + Vector2(4, 4), Vector2(boden.size.x - 8, 6)), Color("7a4a2f"))
	var deckel_h := lerpf(KOFFER.y - 10, 8.0, auf)
	var deckel := Rect2(Vector2(boden.position.x, boden.position.y - deckel_h), Vector2(KOFFER.x, deckel_h))
	ci.draw_rect(deckel.grow(2), Color("150520"))
	ci.draw_rect(deckel, Color("6b3f2a"))
	ci.draw_rect(Rect2(Vector2(mitte.x - 18, deckel.position.y - 8), Vector2(36, 6)), Color("2a1a14"))
	for x: float in [-40.0, 40.0]:
		ci.draw_rect(Rect2(Vector2(mitte.x + x - 4, boden.position.y - 2), Vector2(8, 5)), Color("c9952e"))
	ci.draw_rect(Rect2(Vector2(mitte.x - 14, boden.position.y + 14), Vector2(28, 10)), Color("8a5cff", 0.9))
	Stil.schreibe_mittig(ci, Vector2(mitte.x, boden.position.y + 19), "PAUL", Stil.KLEIN, Color.WHITE)
	if auf >= 1.0:   # Lichtschein aus dem Koffer
		ci.draw_rect(Rect2(Vector2(boden.position.x + 6, boden.position.y - 6), Vector2(KOFFER.x - 12, 6)), Color("ffd66b", 0.35 + 0.15 * sin(_zeit * 6.0)))
	# Kopfzeile
	var n := paul.wahl_rest
	Stil.titel(ci, Vector2(320 - Stil.titel_breite(tr("PAULS KOFFER"), Stil.GROSS) / 2.0, 58), tr("PAULS KOFFER"), Stil.GROSS, PERK_GOLD)
	Stil.schreibe_mittig(ci, Vector2(320, 72), tr("Nimm %d Auftrag – Reichtum lockt seltene Karten.") % n if n == 1 else tr("Nimm %d Aufträge – Reichtum lockt seltene Karten.") % n, Stil.KLEIN, Stil.HOLO_TEXT)
	for i in paul.angebot.size():
		_male_karte(ci, i)
	# Knöpfe
	var preis := paul.misch_preis()
	_knopf(ci, Rect2(Vector2(392, 300), Vector2(96, 16)), tr("Neu mischen") + ("  (%d)" % preis if preis > 0 else "  (gratis)"), func() -> void:
		var t := paul.neu_mischen()
		if t != "":
			paul.spiel.melde(t, 2.5)
		else:
			_t = 0.0
			Ton.spiele(paul.spiel, "tc-heavy", -10.0), Stil.GOLD)
	_knopf(ci, Rect2(Vector2(152, 300), Vector2(76, 16)), tr("Später [K]"), zu, Stil.TEXT_BLASS)


func _karten_rect(i: int) -> Rect2:
	var n := paul.angebot.size()
	var abstand := KARTE.x + 10.0
	var ziel := Vector2(320 + (i - (n - 1) / 2.0) * abstand, 165)
	var k := clampf((_t - 0.25 - i * 0.08) / 0.35, 0.0, 1.0)
	var start := Vector2(320, 300)
	var p := start.lerp(ziel, _aus_ruck(k))
	var g := KARTE * lerpf(0.3, 1.0, k)
	if i == _hover:
		p.y -= 8.0
		g *= 1.05
	return Rect2(p - g / 2.0, g)


func _aus_ruck(x: float) -> float:   # easeOutBack
	var c := 1.6
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3) + c * pow(x - 1.0, 2)


func _male_karte(ci: Control, i: int) -> void:
	var lauf: Dictionary = paul.angebot[i]
	var a := Auftraege.eintrag(str(lauf["id"]))
	var st := int(a["stufe"])
	var farbe := Color(str(Auftraege.STUFEN[st]["farbe"]))
	var r := _karten_rect(i)
	if r.size.x < 30.0:
		return
	var pflicht := str(a.get("art", "")) == "pflicht"
	var wackel := Vector2(sin(_zeit * 31.0 + i) * 1.2, cos(_zeit * 27.0) * 0.8) if st == 3 else Vector2.ZERO
	r.position += wackel
	# Schein hinter der Karte
	if st >= 1:
		var puls := 0.25 + 0.15 * sin(_zeit * (3.0 + st))
		ci.draw_rect(r.grow(3 + st), Color(farbe, puls * 0.5))
	ci.draw_rect(r, Color("120a1c"))
	Stil.holo_feld(ci, r, i == _hover, Color("8a5cff") if st < 2 else farbe, farbe)
	if st == 2 or st == 3:   # Goldrand
		ci.draw_rect(r.grow(-1), Color(PERK_GOLD if st == 2 else Color("ff8a7a"), 0.9), false, 2.0)
	if st == 1:   # Schimmer: wandernder Lichtstreifen
		var x := fmod(_zeit * 80.0 + i * 37.0, r.size.x + 40.0) - 20.0
		for d in 6:
			var xx := r.position.x + x + d
			if xx > r.position.x and xx < r.end.x - 1:
				ci.draw_line(Vector2(xx, r.position.y + 2), Vector2(xx - 10, r.end.y - 2), Color(1, 1, 1, 0.06), 1.0)
	if r.size.x < KARTE.x * 0.9:
		return
	var y := r.position.y + 10
	var marke := str(Auftraege.STUFEN[st]["name"]).to_upper()
	Stil.holo_pille(ci, Rect2(Vector2(r.position.x + 6, y - 5), Vector2(Stil.breite(marke, Stil.KLEIN) + 8, 10)), farbe)
	Stil.schreibe(ci, Vector2(r.position.x + 10, y), marke, Stil.KLEIN, Color.WHITE)
	if pflicht:
		var t := tr("DEAL MIT HAKEN")
		ci.draw_rect(Rect2(Vector2(r.position.x, r.position.y + 20), Vector2(r.size.x, 10)), Color("c8322e", 0.85))
		Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.position.y + 25), t, Stil.KLEIN, Color.WHITE)
	y += 30
	Stil.titel(ci, Vector2(r.position.x + 7, y), tr(str(a["name"])), Stil.NORMAL, Color.WHITE)
	y += 10
	Stil.absatz(ci, Vector2(r.position.x + 7, y), Auftraege.text(lauf), r.size.x - 14, Stil.KLEIN, Stil.HOLO_TEXT)
	# Lohn
	var sach := Auftraege.sach_text(a)
	var lohn := roundi(int(lauf["budget"]) * paul.lohn_mal())
	var ly := r.end.y - 30
	ci.draw_line(Vector2(r.position.x + 6, ly - 6), Vector2(r.end.x - 6, ly - 6), Color(farbe, 0.5))
	_muenze(ci, Vector2(r.position.x + 12, ly + 1))
	Stil.schreibe(ci, Vector2(r.position.x + 19, ly + 1), "+%d" % lohn, Stil.NORMAL, Stil.GOLD)
	Stil.schreibe(ci, Vector2(r.end.x - 7 - Stil.breite("+%d Marken" % Werte.PAUL_MARKEN[st], Stil.KLEIN), ly + 1), "+%d Marken" % Werte.PAUL_MARKEN[st], Stil.KLEIN, PERK_GOLD)
	if sach != "":
		Stil.absatz(ci, Vector2(r.position.x + 7, ly + 7), "+ " + sach, r.size.x - 14, Stil.KLEIN, Color("9be37b"))
	_knoepfe.append([r, func() -> void: _nehmen(i, r, farbe)])


func _nehmen(i: int, r: Rect2, farbe: Color) -> void:
	_flug.append([r.get_center(), 0.6, farbe])
	for j in paul.angebot.size():
		if j != i:   # die anderen zerfallen zu Münzen
			var rr := _karten_rect(j)
			for n in 14:
				_teilchen.append([rr.position + Vector2(randf() * rr.size.x, randf() * rr.size.y), Vector2(randf_range(-20, 20), randf_range(-40, 0)),
					randf_range(0.5, 1.0), Color("ffd66b") if n % 2 == 0 else Color("c9952e"), 2.0])
	Ton.spiele(paul.spiel, "ui-klick", 0.0)
	paul.karte_nehmen(i)
	if paul.angebot.is_empty():
		zu()
		if paul.perk_offen > 0 and not paul.perk_angebot.is_empty():
			perks_auf()
	else:
		_t = 0.25


func _male_perks(ci: Control) -> void:
	var k := clampf(_t / 0.35, 0.0, 1.0)
	var s := lerpf(2.0, 1.0, _aus_ruck(k))
	Stil.ebene = Transform2D(sin(_zeit * 2.0) * 0.03, Vector2(s, s) * 1.6, 0.0, Vector2(320, 56))
	Stil.schreibe_mittig(ci, Vector2(1, 1), tr("BEFÖRDERUNG!"), Stil.GROSS, Color("150520"))
	Stil.schreibe_mittig(ci, Vector2.ZERO, tr("BEFÖRDERUNG!"), Stil.GROSS, PERK_GOLD)
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)
	Stil.schreibe_mittig(ci, Vector2(320, 76), tr("Paul steigt auf: Stufe %d. Wähle einen Perk.") % paul.stufe, Stil.KLEIN, Stil.HOLO_TEXT)
	for i in paul.perk_angebot.size():
		var id := str(paul.perk_angebot[i])
		var p: Dictionary = PaulModus.PERKS[id]
		var kk := clampf((_t - 0.2 - i * 0.1) / 0.3, 0.0, 1.0)
		var m := Vector2(320 + (i - 1) * 130, lerpf(330, 185, _aus_ruck(kk)))
		var r := Rect2(m - KARTE / 2.0, KARTE)
		if i == _hover:
			r = r.grow(3)
			r.position.y -= 6
		ci.draw_rect(r.grow(4), Color(PERK_GOLD, 0.15 + 0.1 * sin(_zeit * 4.0 + i)))
		ci.draw_rect(r, Color("120a1c"))
		Stil.holo_feld(ci, r, i == _hover, Color("8a5cff"), PERK_GOLD)
		var hm := r.position + Vector2(r.size.x / 2.0, 40)
		ci.draw_colored_polygon(Stil.sechseck(hm, 44, 40), Color("28153e"))
		ci.draw_polyline(Stil.sechseck(hm, 44, 40) + PackedVector2Array([Stil.sechseck(hm, 44, 40)[0]]), PERK_GOLD, 1.5)
		Stil.schreibe_mittig(ci, hm, str(p["symbol"]), Stil.GROSS, PERK_GOLD)
		var zahl := int(paul.perks.get(id, 0))
		Stil.titel(ci, Vector2(r.position.x + 8, r.position.y + 76), tr(str(p["name"])) + (" %s" % "I".repeat(zahl + 1) if zahl > 0 else ""), Stil.NORMAL, Color.WHITE)
		Stil.absatz(ci, Vector2(r.position.x + 8, r.position.y + 88), tr(str(p["text"])), r.size.x - 16, Stil.KLEIN, Stil.HOLO_TEXT)
		_knoepfe.append([r, func() -> void:
			for n in 30:
				_funke(r.get_center(), PERK_GOLD, 90.0)
			paul.perk_waehlen(id)
			if paul.perk_angebot.is_empty():
				zu()
			else:
				_t = 0.0])


func _male_laden(ci: Control) -> void:
	Stil.titel(ci, Vector2(320 - Stil.titel_breite(tr("PAULS LADEN"), Stil.GROSS) / 2.0, 40), tr("PAULS LADEN"), Stil.GROSS, PERK_GOLD)
	Stil.schreibe_mittig(ci, Vector2(320, 56), tr("Bauten auf freien Erdwällen, je einer. Klick auf einen Bau öffnet ihn in der Bauphase."), Stil.KLEIN, Stil.HOLO_TEXT)
	var arten := Werte.PAUL_LADEN.keys()
	for i in arten.size():
		var art := str(arten[i])
		var w: Dictionary = Werte.PAUL_LADEN[art]
		var kk := clampf((_t - i * 0.06) / 0.25, 0.0, 1.0)
		var m := Vector2(320 + (i - 2) * 112, lerpf(320, 175, _aus_ruck(kk)))
		var r := Rect2(m - Vector2(52, 78), Vector2(104, 156))
		var hat := paul.bauten.values().has(art)
		var kann := not hat and int(paul.spiel.budget) >= int(w["preis"])
		if i == _hover and not hat:
			r.position.y -= 6
		ci.draw_rect(r, Color("120a1c"))
		Stil.holo_feld(ci, r, i == _hover, Color("8a5cff"), Stil.GOLD if kann else Stil.TEXT_BLASS)
		var tex := load(str(w["bild"])) as Texture2D
		if tex != null:
			Stil.bild(ci, tex, r.position + Vector2(52, 40), 2, Color(1, 1, 1, 0.45) if hat else Color.WHITE)
		Stil.titel(ci, Vector2(r.position.x + 7, r.position.y + 80), tr(str(w["name"])), Stil.NORMAL, Color.WHITE)
		Stil.absatz(ci, Vector2(r.position.x + 7, r.position.y + 91), tr(str(w["text"])), r.size.x - 14, Stil.KLEIN, Stil.HOLO_TEXT)
		_muenze(ci, Vector2(r.position.x + 12, r.end.y - 9))
		Stil.schreibe(ci, Vector2(r.position.x + 19, r.end.y - 9), tr("steht") if hat else str(w["preis"]), Stil.NORMAL, Stil.GOLD if kann else Stil.TEXT_BLASS)
		if not hat:
			_knoepfe.append([r, func() -> void: paul.laden_waehlen(art)])
	_knopf(ci, Rect2(Vector2(282, 300), Vector2(76, 16)), tr("Schließen"), zu, Stil.TEXT_BLASS)


func _male_bau(ci: Control) -> void:
	var w: Dictionary = Werte.PAUL_LADEN[bau_art]
	var r := Rect2(Vector2(200, 80), Vector2(240, 190))
	Stil.holo_tafel(ci, r, minf(1.0, _t * 4.0), _zeit)
	var tex := load(str(w["bild"])) as Texture2D
	if tex != null:
		Stil.bild(ci, tex, r.position + Vector2(44, 52), 2)
	Stil.titel(ci, r.position + Vector2(84, 22), tr(str(w["name"])), Stil.GROSS, PERK_GOLD)
	Stil.absatz(ci, r.position + Vector2(84, 34), tr(str(w["text"])), 148, Stil.KLEIN, Stil.HOLO_TEXT)
	var y := r.position.y + 100
	match bau_art:
		"kapsel":
			var preis := 0 if paul.kapsel_gratis else Werte.PAUL_KAPSEL_PREIS
			_knopf(ci, Rect2(Vector2(r.position.x + 70, y), Vector2(100, 18)), tr("Ziehen") + ("  (gratis)" if preis == 0 else "  (%d)" % preis), func() -> void:
				_bau_text = paul.kapsel_ziehen()
				_kapsel_t = 0.0
				Ton.spiele(paul.spiel, "tc-grenade", -8.0), Stil.GOLD)
			if _kapsel_t >= 0.0:   # Kapsel platzt auf
				var m := Vector2(r.get_center().x, y + 44)
				var k := clampf(_kapsel_t / 0.4, 0.0, 1.0)
				if k < 1.0:
					ci.draw_circle(m, 10.0 * (1.0 - k) + 4.0, Color("c21dc1"))
					ci.draw_circle(m + Vector2(0, -3), 6.0 * (1.0 - k) + 2.0, Color("70d0da"))
				else:
					ci.draw_arc(m, 8.0 + _kapsel_t * 10.0, 0.0, TAU, 20, Color(PERK_GOLD, maxf(0.0, 1.0 - (_kapsel_t - 0.4))), 2.0)
		"wette":
			if paul.wette.is_empty():
				for i in Werte.PAUL_WETTEN.size():
					var wt: Array = Werte.PAUL_WETTEN[i]
					_knopf(ci, Rect2(Vector2(r.position.x + 14, y + i * 20), Vector2(212, 17)), "%s   × %.1f" % [tr(str(wt[1])), float(wt[2])], func() -> void:
						_bau_text = paul.wette_setzen(i), Stil.GOLD)
			else:
				Stil.schreibe(ci, Vector2(r.position.x + 14, y + 6), tr("Läuft: %s – Einsatz %d, × %.1f") % [tr(str(paul.wette["text"])), int(paul.wette["einsatz"]), float(paul.wette["quote"])], Stil.KLEIN, Stil.GOLD)
		"schwein":
			Stil.schreibe(ci, Vector2(r.position.x + 14, y + 4), tr("Im Schwein: %d  (+%d %% je Runde)") % [paul.schwein, roundi(Werte.PAUL_SCHWEIN_ZINS * 100.0)], Stil.NORMAL, Stil.GOLD)
			_knopf(ci, Rect2(Vector2(r.position.x + 14, y + 18), Vector2(100, 17)), tr("Viertel einzahlen"), func() -> void: _bau_text = paul.schwein_einzahlen(), Stil.GOLD)
			_knopf(ci, Rect2(Vector2(r.position.x + 126, y + 18), Vector2(100, 17)), tr("Alles abheben"), func() -> void: _bau_text = paul.schwein_abheben(), Stil.LEUCHT)
	if _bau_text != "":
		Stil.absatz(ci, Vector2(r.position.x + 14, r.end.y - 34), _bau_text, r.size.x - 28, Stil.NORMAL, Color.WHITE)
	Stil.schreibe(ci, Vector2(r.position.x + 14, r.end.y - 10), tr("Rechtsklick auf den Bau: abreißen (halber Preis)."), Stil.KLEIN, Stil.TEXT_BLASS)
	_knopf(ci, Rect2(Vector2(r.end.x - 70, r.end.y - 18), Vector2(60, 14)), tr("Schließen"), zu, Stil.TEXT_BLASS)


## Kleiner Hinweis, solange Koffer oder Beförderung warten.
func _male_erinnerung(ci: Control) -> void:
	var r := Rect2(Vector2(240, 50), Vector2(160, 16))
	var a := 0.75 + 0.25 * sin(_zeit * 4.0)
	Stil.holo_pille(ci, r, PERK_GOLD, a)
	var t := tr("Koffer wartet [K]") if not paul.angebot.is_empty() else tr("Beförderung wartet [K]")
	Stil.schreibe_mittig(ci, r.get_center(), t, Stil.KLEIN, Color.WHITE)


## Marken-Leiste (unten links über der Bauleiste): Fortschritt zur nächsten Beförderung, Goldene Munition.
func _male_marken(ci: Control) -> void:
	var r := Rect2(Vector2(6, 300), Vector2(96, 8))
	var ziel := paul.marken_ziel()
	ci.draw_rect(r.grow(1), Color("150520", 0.8))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(paul.marken) / float(ziel), 0.0, 1.0), r.size.y)), PERK_GOLD)
	Stil.schreibe(ci, r.position + Vector2(0, -6), tr("Paul Stufe %d · Marken %d/%d") % [paul.stufe, paul.marken, ziel], Stil.KLEIN, PERK_GOLD)
	var gf := paul.gold_faktor if paul.spiel.phase == PaulModus.KAMPF else 1.0 + floorf(float(paul.spiel.budget) / Werte.PAUL_GOLD_SCHRITT) * Werte.PAUL_GOLD_JE * (1.0 + 0.5 * int(paul.perks.get("goldkugeln", 0)))
	if gf > 1.005:
		Stil.schreibe(ci, r.position + Vector2(0, 14), tr("Goldene Munition +%d %%") % roundi((gf - 1.0) * 100.0), Stil.KLEIN, Stil.GOLD)


func _male_stempel(ci: Control, s: Array) -> void:
	var rest := float(s[2])
	var k := clampf((1.8 - rest) / 0.18, 0.0, 1.0)
	var groesse := lerpf(2.6, 1.0, k)
	var alpha := clampf(rest / 0.4, 0.0, 1.0)
	var farbe: Color = s[1]
	Stil.ebene = Transform2D(-0.12, Vector2(groesse, groesse) * 1.5, 0.0, Vector2(320, 110))
	ci.draw_set_transform_matrix(Stil.ebene)
	var b := Stil.breite(str(s[0]), Stil.GROSS) + 16.0
	ci.draw_rect(Rect2(Vector2(-b / 2.0, -10), Vector2(b, 20)), Color(farbe, alpha), false, 2.0)
	ci.draw_rect(Rect2(Vector2(-b / 2.0 + 3, -7), Vector2(b - 6, 14)), Color(farbe, alpha * 0.5), false, 1.0)
	Stil.schreibe_mittig(ci, Vector2.ZERO, str(s[0]), Stil.GROSS, Color(farbe, alpha))
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)


func _muenze(ci: Control, m: Vector2) -> void:
	ci.draw_circle(m, 4.0, Color("7a5418"))
	ci.draw_circle(m, 3.0, Color("c9952e"))
	ci.draw_circle(m + Vector2(-1, -1), 1.5, Color("ffd66b"))


func _knopf(ci: Control, r: Rect2, text: String, aktion: Callable, farbe: Color) -> void:
	var ueber := r.has_point(_flaeche.get_local_mouse_position())
	Stil.holo_feld(ci, r, ueber, Color("8a5cff"), farbe)
	Stil.schreibe_mittig(ci, r.get_center(), text, Stil.KLEIN, Color.WHITE if ueber else farbe)
	_knoepfe.append([r, aktion])


func _funke(m: Vector2, farbe: Color, kraft: float) -> void:
	_teilchen.append([m, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.3, 1.0) * kraft, randf_range(0.4, 0.9), farbe, 2.0])


# ------------------------------------------------------------------ Eingabe

func _eingabe(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var p := (event as InputEventMouseMotion).position
		_hover = -1
		if modus == "koffer":
			for i in paul.angebot.size():
				if _karten_rect(i).has_point(p):
					_hover = i
		elif modus == "perks" or modus == "laden":
			var n := paul.perk_angebot.size() if modus == "perks" else Werte.PAUL_LADEN.size()
			for i in n:
				var m := Vector2(320 + (i - 1) * 130, 185) if modus == "perks" else Vector2(320 + (i - 2) * 112, 175)
				if Rect2(m - Vector2(58, 78), Vector2(116, 156)).has_point(p):
					_hover = i
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and modus != "":
			zu()
			_flaeche.accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		for i in range(_knoepfe.size() - 1, -1, -1):
			var k: Array = _knoepfe[i]
			if (k[0] as Rect2).has_point(mb.position):
				(k[1] as Callable).call()
				_flaeche.accept_event()
				return
		if modus == "":
			_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			_flaeche.accept_event()
