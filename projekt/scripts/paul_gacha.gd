class_name PaulGacha
extends RefCounted
## Pauls Gacha-Automat an der Basis (Brakk-Modus mit Paul): steht ~1,5 Felder neben dem Lichtterminal, abseits des
## Gegnerwegs, als aufrechtes Bild mit pulsierendem Licht. In der Bauphase öffnet [F] in der Nähe die Gacha-Tafel
## (BrakkRinge leitet [F] und das Zeichnen des Terminal-Fensters hierher, solange der Automat näher ist als das
## Terminal). Paul wirft Jetons ein (−5 / +5 / Alles, mindestens 5) und zieht. Die Tafel zeigt den Automaten groß:
## die Münze fliegt in den Schlitz, die Kurbel dreht, die Kapsel fällt, springt mit Strahlen in Stufenfarbe auf, die
## Karte zeigt die Beute (PaulTraenke: Trank, Rune, Gegenstand oder Leihwaffe). Mehr Jetons = höhere Stufe (I–IV),
## die Stufenlampen unter dem Automaten leuchten mit. Werte: Werte.PAUL_EGO["gacha"].

const Stil := preload("res://scripts/ui/ui_stil.gd")
const JETON := preload("res://assets/neu/ego/paul/fx/jeton.png")
const GOLD := PaulAutomatBild.GOLD
const EINWURF := PaulAutomatBild.EINWURF
const ZUG_SEK := PaulAutomatBild.ZUG_SEK
const SK := 2.0                     # Automat doppelt groß
const RAHMEN := PaulAutomatBild.RAHMEN
const FLAECHE := PaulAutomatBild.FLAECHE
const HOEHE := 1.5                # Felder

var kit: EgoPaul
var ego: EgoModus
var knoten: Sprite3D = null
var licht: OmniLight3D = null
var ort := Vector2(INF, INF)      # Fußpunkt (Pixel)
var offen := false
var einsatz := 5
var zuege := 0                    # Züge insgesamt (Prüfung)
var ergebnis := {}                # letzter Zug {id, stufe}
var _zug := -1.0                  # läuft: Sekunden seit „Ziehen“
var _t := 0.0


func _init(p_kit: EgoPaul) -> void:
	kit = p_kit
	ego = p_kit.ego
	_aufstellen()


func w() -> Dictionary:
	return Werte.PAUL_EGO["gacha"]


## Platz neben der Basismitte: das erste Nachbarfeld, das begehbar ist und nicht auf dem Gegnerweg liegt.
func _aufstellen() -> void:
	var k := ego.karte
	if ego.spiel.order24 != null or k.basis == Karte.KEINE or ego.hd == null:
		return
	var b := k.mitte(k.basis)
	for d: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(0, 2), Vector2i(0, -2),
			Vector2i(2, 0), Vector2i(-2, 0), Vector2i(2, 1), Vector2i(-2, 1), Vector2i(2, -1), Vector2i(-2, -1)]:
		var z := k.basis + d
		if k.in_karte(z) and not k.ist_basis(z) and not k.pfad.has(z) and k.ist_begehbar(z):
			ort = b + (k.mitte(z) - b).normalized() * float(w()["versatz"]) * Werte.ZELLE
			break
	if ort.x == INF:
		return
	knoten = Sprite3D.new()
	knoten.texture = PaulAutomatBild.AUTOMAT
	knoten.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y   # aufrecht wie Pauls Bauten in HD
	knoten.shaded = false
	knoten.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	knoten.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	var hoch := float(knoten.texture.get_height()) if knoten.texture != null else 64.0
	knoten.pixel_size = HOEHE / hoch
	knoten.offset = Vector2(0, hoch / 2.0)   # Fußpunkt unten
	licht = OmniLight3D.new()
	licht.light_color = GOLD
	licht.omni_range = 2.2
	licht.position = Vector3(0, HOEHE * 0.6, 0.25)
	knoten.add_child(licht)
	ego.hd.add_child(knoten)
	knoten.position = ego._zu3d(ort, 0.0)


func da() -> bool:
	return knoten != null


## Paul darf den Automaten bedienen: Bauphase, am Boden, höchstens „nah“ Felder entfernt.
func nah() -> bool:
	if not da() or ego.spiel.phase != 0 or ego.brakk.oben:
		return false
	return ego._fuss2d().distance_to(ort) <= float(w()["nah"]) * Werte.ZELLE


## [F] gilt dem Automaten: nah und näher als das Lichtterminal (Basismitte).
func vor_terminal() -> bool:
	if not nah():
		return false
	var fuss := ego._fuss2d()
	return fuss.distance_to(ort) <= fuss.distance_to(ego.karte.mitte(ego.karte.basis))


func weiter(dt: float) -> void:
	_t += dt
	if licht != null:
		licht.light_energy = 0.9 + 0.5 * sin(_t * 3.0)
	if _zug >= 0.0:
		var vor := _zug
		_zug += dt
		if vor < 0.35 and _zug >= 0.35:
			kit.klang("paul_kasse", "ui-klick", -4.0)   # Münze fällt in den Schlitz
		if vor < EINWURF + 1.0 and _zug >= EINWURF + 1.0 and not ergebnis.is_empty():
			kit.klang("paul_glitzer", "tc-rail", -6.0 if int(ergebnis["stufe"]) < 4 else 0.0)   # Kapsel springt auf
		if _zug >= ZUG_SEK + 0.2:
			_zug = -1.0
	if offen:
		if ego.spiel.phase != 0:
			ego.ringwerk._terminal_zu()   # die Welle beginnt: zu
		elif ego._terminal != null:
			ego._terminal.queue_redraw()


func beenden() -> void:
	if knoten != null and is_instance_valid(knoten):
		knoten.queue_free()
	knoten = null
	licht = null


# ------------------------------------------------------------------ Einsatz und Zug

## Stufe 0–4 für `n` Jetons.
func stufe_fuer(n: int) -> int:
	var st := 0
	for i in (w()["stufen"] as Array).size():
		if n >= int(w()["stufen"][i]):
			st = i + 1
	return st


func mindest() -> int:
	return int(w()["stufen"][0])


func setze_einsatz(n: int) -> void:
	einsatz = clampi(n, mindest(), maxi(mindest(), kit.jetons))


func mehr() -> void:
	setze_einsatz(einsatz + int(w()["schritt"]))


func weniger() -> void:
	setze_einsatz(einsatz - int(w()["schritt"]))


func alles() -> void:
	setze_einsatz(kit.jetons)


## Ziehen: Einsatz abbuchen, Trank würfeln und sofort geben; die Tafel spielt die Kapsel ab. true = gezogen.
func ziehen() -> bool:
	if _zug >= 0.0 and _zug < ZUG_SEK:
		return false
	if not nah():
		return false
	if kit.jetons < mindest():
		ego.spiel.melde(Sprache.t("Mindestens %d Jetons einwerfen.") % mindest(), 1.6)
		Ton.spiele(ego.spiel, "ui-klick", -10.0)
		return false
	var n := clampi(einsatz, mindest(), kit.jetons)
	var st := stufe_fuer(n)
	kit.jetons -= n
	var id := kit.traenke.ziehe(st)
	kit.traenke.gib(id, st)
	ergebnis = {"id": id, "stufe": st, "einsatz": n}
	zuege += 1
	_zug = 0.0
	setze_einsatz(einsatz)
	kit.klang("paul_muenzen", "gold_zaehlen", -8.0)
	return true


# ------------------------------------------------------------------ Tafel

func male(ci: Control) -> void:
	var g := ci.get_viewport_rect().size
	ego._knoepfe.clear()
	var w_ := minf(920.0, g.x - 40.0)
	var h := minf(500.0, g.y - 60.0)
	var o := ((g - Vector2(w_, h)) / 2.0).round()
	var maus := ci.get_local_mouse_position()
	ci.draw_rect(Rect2(Vector2.ZERO, g), Color(0, 0, 0, 0.55))
	PaulAutomatBild.rahmen(ci, Rect2(o, Vector2(w_, h)), FLAECHE, GOLD)
	Stil.schreibe(ci, o + Vector2(20, 28), Sprache.t("GACHA-AUTOMAT"), 26, GOLD)
	Stil.schreibe(ci, o + Vector2(20, 54), Sprache.t("Jetons einwerfen: Trank, Rune, Gegenstand oder Leihwaffe"), 14, Stil.TEXT_BLASS)
	var jt := Sprache.t("Jetons %d") % kit.jetons
	Stil.schreibe(ci, o + Vector2(w_ - 20.0 - Stil.breite(jt, 22), 34), jt, 22, GOLD)
	var st := stufe_fuer(einsatz)
	var ar := _male_automat(ci, Rect2(o.x + 8.0, o.y + 60.0, 320.0, h - 70.0), st)
	# Mitte: Einsatz als Jetonstapel
	var lx := o.x + 332.0
	var ly := o.y + 80.0
	Stil.schreibe(ci, Vector2(lx, ly), Sprache.t("Einsatz"), 18, GOLD)
	_male_stapel(ci, Vector2(lx + 135.0, ly + 120.0), einsatz, st)
	_knopf(ci, Rect2(lx, ly + 60.0, 52, 40), "−%d" % int(w()["schritt"]), weniger, maus, einsatz > mindest())
	_knopf(ci, Rect2(lx + 218.0, ly + 60.0, 52, 40), "+%d" % int(w()["schritt"]), mehr, maus, einsatz < kit.jetons)
	var ez := "%d" % einsatz
	Stil.schreibe(ci, Vector2(lx + 270.0 - Stil.breite(ez, 26), ly + 4.0), ez, 26, GOLD if kit.jetons >= einsatz else Stil.WARN)
	ly += 160.0
	_knopf(ci, Rect2(lx + 80.0, ly, 110, 32), Sprache.t("Alles"), alles, maus, kit.jetons >= mindest(), 16)
	ly += 44.0
	Stil.schreibe(ci, Vector2(lx, ly), Sprache.t("Stufe %s") % PaulTraenke.ROEMISCH[maxi(1, st)], 22, _stufe_farbe(st))
	ly += 22.0
	Stil.schreibe(ci, Vector2(lx, ly), Sprache.t("Ab Stufe III ist seltene Beute häufiger."), 13, Stil.TEXT_BLASS)
	ly += 22.0
	var kann := kit.jetons >= mindest() and (_zug < 0.0 or _zug >= ZUG_SEK)
	_knopf(ci, Rect2(lx, ly, 270, 50), Sprache.t("Ziehen (%d Jetons)") % mini(einsatz, maxi(kit.jetons, mindest())), ziehen, maus, kann, 22)
	ly += 64.0
	_male_aktive(ci, Vector2(lx, ly), 270.0)
	# rechts: Kapsel und Karte
	var kr := Rect2(o.x + 618.0, o.y + 70.0, w_ - 636.0, h - 124.0)
	PaulAutomatBild.rahmen(ci, kr, Color(0.03, 0.02, 0.06, 0.85), Color(GOLD, 0.5))
	_male_kapsel(ci, kr, ar)
	var zu := Rect2(o + Vector2(w_ - 150.0, h - 44.0), Vector2(132, 30))
	_knopf(ci, zu, ego._t(Sprache.t("Schließen [F]")), ego.ringwerk._terminal_zu, maus, true, 16)


## Der Automat groß: Schein und Kapseln in der Kuppel in Stufenfarbe, Münze fliegt in den Schlitz, die Kurbel dreht,
## die Kuppel rüttelt; darunter die vier Stufenlampen. Rückgabe: Bildrechteck (für die Ausgabe).
func _male_automat(ci: Control, r: Rect2, st: int) -> Rect2:
	var farben := [_stufe_farbe(1), _stufe_farbe(2), _stufe_farbe(3), _stufe_farbe(4)]
	var ar := PaulAutomatBild.automat(ci, r, SK, _zug, _t, _stufe_farbe(maxi(1, st)), farben, JETON, Vector2(r.end.x + 130.0, r.position.y + 150.0))
	# Stufenlampen I–IV mit ihrer Schwelle
	var stufen: Array = w()["stufen"]
	var ly := minf(ar.position.y + PaulAutomatBild.UNTEN * SK + 16.0, r.end.y - 30.0)   # unter dem Fuß des Automaten
	var bx := r.get_center().x - 1.5 * 56.0
	for i in stufen.size():
		var c := Vector2(bx + i * 56.0, ly)
		var an := st >= i + 1
		var f := _stufe_farbe(i + 1)
		if an:
			ci.draw_circle(c, 17.0 + 2.0 * sin(_t * 5.0 + i), Color(f, 0.25))
		ci.draw_rect(Rect2(c - Vector2(13, 13), Vector2(26, 26)), RAHMEN)
		ci.draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), f if an else Color(0.18, 0.18, 0.24))
		Stil.schreibe_mittig(ci, c, PaulTraenke.ROEMISCH[i + 1], 14, Color(0.05, 0.05, 0.08) if an else Stil.TEXT_BLASS)
		Stil.schreibe_mittig(ci, c + Vector2(0, 22.0), "%d" % int(stufen[i]), 12, f if an else Stil.TEXT_BLASS)
	return ar


## Einsatz als Jetonstapel (ein Jeton je Schritt, höchstens 14, flach gedrückt wie von der Seite), oben in Stufenfarbe.
func _male_stapel(ci: Control, unten: Vector2, n: int, st: int) -> void:
	var stueck := clampi(n / int(w()["schritt"]), 1, 14)
	for i in stueck:
		var p := unten + Vector2(sin(float(i) * 1.7) * 2.0, -float(i) * 6.0)
		ci.draw_texture_rect(JETON, Rect2((p - Vector2(18, 7)).round(), Vector2(36, 14)), false, Color.WHITE if i < stueck - 1 else Color.WHITE.lerp(_stufe_farbe(st), 0.35))


## Knopf im Pixel-Stil (kein Holo-Rahmen): gedrückt-Look bei Maus darüber.
func _knopf(ci: Control, r: Rect2, text: String, aktion: Callable, maus: Vector2, an: bool, groesse: int = 18) -> void:
	var drueber := an and r.has_point(maus)
	var flaeche := Color("644170") if drueber else (Color("4a3150") if an else Color(0.16, 0.15, 0.2))
	PaulAutomatBild.rahmen(ci, r, flaeche, GOLD if an else Color(0.35, 0.33, 0.4))
	Stil.schreibe_mittig(ci, r.get_center() + (Vector2(0, 1) if drueber else Vector2.ZERO), text, groesse, GOLD.lightened(0.3) if an else Stil.TEXT_BLASS)
	if an:
		ego._knoepfe.append([r, aktion])


func _stufe_farbe(st: int) -> Color:
	return [Stil.TEXT_BLASS, Color("c8d0dc"), Color("7cc8ff"), Color("c08cff"), GOLD][clampi(st, 0, 4)]


## Aktive Beute mit Stufe und Wirkung (die Übersicht zur Buff-Leiste), dazu der Beutel.
func _male_aktive(ci: Control, o: Vector2, breite: float) -> void:
	var tr_ := kit.traenke
	if not tr_.beute.beutel.is_empty():
		var bt := Sprache.t("Beutel [T]:")
		Stil.schreibe(ci, o + Vector2(0, 8), ego._t(bt), 14, Stil.TEXT_BLASS)
		var bx := o.x + Stil.breite(ego._t(bt), 14) + 8.0
		for e: Dictionary in tr_.beute.beutel:
			PaulTraenke.symbol(ci, str(e["id"]), Rect2(bx, o.y - 4.0, 24, 24))
			bx += 28.0
		o.y += 28.0
	if tr_.aktiv.is_empty():
		Stil.schreibe(ci, o + Vector2(0, 8), Sprache.t("Noch nichts aktiv."), 14, Stil.TEXT_BLASS)
		return
	Stil.schreibe(ci, o + Vector2(0, 8), Sprache.t("Aktiv bis zum Ende der nächsten Welle:"), 14, Stil.TEXT_BLASS)
	var y := o.y + 26.0
	for id: String in tr_.w()["reihe"]:
		if not tr_.aktiv.has(id):
			continue
		PaulTraenke.symbol(ci, id, Rect2(o.x, y, 24, 24))
		var st := tr_.stufe(id)
		Stil.schreibe(ci, Vector2(o.x + 30.0, y + 6.0), "%s %s" % [PaulTraenke.trank_name(id), PaulTraenke.ROEMISCH[st]], 14, PaulTraenke.FARBE[id])
		for z in _umbruch(PaulTraenke.wirkung(id, st), 12, breite - 30.0):
			y += 15.0
			Stil.schreibe(ci, Vector2(o.x + 30.0, y + 6.0), z, 12, Stil.HOLO_TEXT)
		y += 22.0


## Kapsel: rollt aus der Ausgabe des Automaten herüber, fällt, wackelt, springt auf (Lichtblitz und Strahlen in
## Stufenfarbe), dann die Ergebnis-Karte (Symbol, Name, Art, Stufe, Wirkung).
func _male_kapsel(ci: Control, kr: Rect2, ar: Rect2) -> void:
	var m := kr.get_center()
	if ergebnis.is_empty():
		Stil.schreibe_mittig(ci, m, Sprache.t("Wirf Jetons ein und ziehe."), 16, Stil.TEXT_BLASS)
		return
	var id := str(ergebnis["id"])
	var st := int(ergebnis["stufe"])
	var farbe: Color = PaulTraenke.FARBE[id]
	if _zug >= 0.0 and _zug < EINWURF:
		Stil.schreibe_mittig(ci, m, "…", 26, Stil.TEXT_BLASS)
		return
	PaulAutomatBild.kapsel_lauf(ci, kr, ar, SK, _zug, _t, _stufe_farbe(maxi(1, st)), 6 + st * 3, Vector2(220, 250), 1.0,
		func(c: CanvasItem, karte: Rect2, s: float) -> void: _male_karte(c, karte, s, m, id, st, farbe))


## Inhalt der Ergebnis-Karte: Symbol, Name, Art und Stufe, Wirkung.
func _male_karte(ci: CanvasItem, karte: Rect2, s: float, m: Vector2, id: String, st: int, farbe: Color) -> void:
	var kw := karte.size.x
	ci.draw_rect(karte.grow(-6.0), Color(farbe, 0.4), false, 1.0)
	if s > 0.8:
		var sym := Rect2(m.x - 48.0, karte.position.y + 18.0, 96.0, 96.0)
		ci.draw_circle(sym.get_center(), 56.0, Color(farbe, 0.12 + 0.06 * sin(_t * 4.0)))
		PaulTraenke.symbol(ci, id, sym)
		Stil.schreibe_mittig(ci, Vector2(m.x, sym.end.y + 20.0), PaulTraenke.trank_name(id), 22, farbe)
		Stil.schreibe_mittig(ci, Vector2(m.x, sym.end.y + 46.0), "%s · %s" % [PaulTraenke.art_name(id), Sprache.t("Stufe %s") % PaulTraenke.ROEMISCH[st]], 16, _stufe_farbe(st))
		var wt := PaulTraenke.wirkung(id, st)
		var zeilen := _umbruch(wt, 14, kw - 24.0)
		for i in zeilen.size():
			Stil.schreibe_mittig(ci, Vector2(m.x, sym.end.y + 72.0 + i * 18.0), zeilen[i], 14, Stil.HOLO_TEXT)


func _umbruch(text: String, groesse: int, breite: float) -> Array[String]:
	var aus: Array[String] = []
	var zeile := ""
	for wort in text.split(" "):
		var neu := wort if zeile == "" else zeile + " " + wort
		if Stil.breite(neu, groesse) > breite and zeile != "":
			aus.append(zeile)
			zeile = wort
		else:
			zeile = neu
	if zeile != "":
		aus.append(zeile)
	return aus
