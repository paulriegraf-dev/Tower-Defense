extends Control
## Heldenmenü im Normalmodus: Tafel über dem Emblem (nicht modal, das Spiel läuft weiter) mit Porträt, Stufe, EXP,
## „Ausbilden“, den fünf Plätzen und – ab Stufe 10 in der Bauphase – der Meisterwahl (5 Plätze × 2 Karten, endgültig).
## In der ersten Bauphase mit offener Wahl öffnet sie sich selbst. Stil je Held: held_stil.gd. Maße in UI-Pixeln.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const HeldStil := preload("res://scripts/ui/held_stil.gd")
const BREITE := 236.0
const WAHL_BREITE := 356.0
const ZEILE := 27.0
const KOPF := 62.0
const KARTE := Vector2(155, 40)
const PLATZ_NAME := {"n": "Normal", "q": "Q", "e": "E", "aura": "Aura", "r": "R"}

var hud: CanvasLayer
var spiel: Node
var offen := false
var wahl := false               # Seite Meisterwahl
var _knoepfe: Array = []        # [Rect2, Kennung, Callable] – beim Zeichnen gesammelt
var _unter := ""
var _stand: Array = []
var _gezeigt_runde := -1        # in dieser Runde hat sich die Meisterwahl schon von selbst geöffnet
var _sicher := ""               # Karte, die schon einmal angeklickt ist (zweiter Klick wählt endgültig)


func _ready() -> void:
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void: _unter = "")


func _held() -> Kommandant:
	return spiel.held_steuerung.held() if spiel.held_steuerung != null else null


func umschalten() -> void:
	offen = not offen
	wahl = offen and _wahl_geht()
	_sicher = ""
	Ton.spiele(spiel, "ui-klick", -4.0)


func schliesse() -> bool:
	var war := offen
	offen = false
	_sicher = ""
	return war


func _wahl_geht() -> bool:
	var k := _held()
	return k != null and k.stufen.wahl_offen() and spiel.phase == 0


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_unter = _kennung(e.position)
	if e is InputEventMouseButton:
		accept_event()
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			for b: Array in _knoepfe:
				if (b[0] as Rect2).has_point(e.position):
					(b[2] as Callable).call()
					return


func _kennung(p: Vector2) -> String:
	for b: Array in _knoepfe:
		if (b[0] as Rect2).has_point(p):
			return str(b[1])
	return ""


func aktualisiere(breite: float, hoehe: float, emblem: Control) -> void:
	var k := _held()
	if k == null or not emblem.visible:
		offen = false
	elif _wahl_geht() and _gezeigt_runde != int(spiel.welle) and spiel._menue == null:
		_gezeigt_runde = int(spiel.welle)
		offen = true
		wahl = true
	if wahl and not _wahl_geht():
		wahl = false
	visible = offen
	if not visible:
		return
	size = Vector2(WAHL_BREITE, 34.0 + 5.0 * (KARTE.y + 3.0)) if wahl else Vector2(BREITE, KOPF + 5.0 * ZEILE + (21.0 if k.stufen.wahl_offen() else 4.0) + (16.0 if spiel.sandbox else 0.0))
	var x := emblem.position.x if k.stufen.held != "paul" else breite - size.x - 26.0   # links vom Zoomregler
	position = Vector2(x, maxf(34.0, emblem.position.y - size.y - 6.0))
	var jetzt: float = hud._jetzt()
	var stand: Array = [k.stufen.stufe, roundi(k.stufen.exp * 2.0), ceili(k.leben), k.gefallen, k.stufen.meister.duplicate(), wahl, _unter, _sicher, size,
		k.stufen.preis(), int(spiel.budget) >= k.stufen.preis(), spiel.phase, int(jetzt * 12.0) if k.stufen.held == "irrtuermer" else 0]
	if stand != _stand:
		_stand = stand
		queue_redraw()


func _knopf(r: Rect2, kennung: String, aktion: Callable) -> bool:
	_knoepfe.append([r, kennung, aktion])
	return _unter == kennung


func _draw() -> void:
	_knoepfe.clear()
	var k := _held()
	if k == null:
		return
	var id := k.stufen.held
	HeldStil.tafel(self, id, Rect2(Vector2.ZERO, size), hud._jetzt(), true)
	if wahl:
		_male_wahl(k, id)
	else:
		_male_uebersicht(k, id)
	var zu := Rect2(size.x - 52.0, 5.0, 12, 12)   # links neben dem Beiwerk des Helden
	var an := _knopf(zu, "zu", func() -> void: offen = false)
	Stil.schreibe_mittig(self, zu.get_center(), "×", Stil.GROSS, Color.WHITE if an else Color(Stil.HOLO_TEXT, 0.7))   # sprache: fest


func _male_uebersicht(k: Kommandant, id: String) -> void:
	var farbe := HeldStil.akzent(id)
	var zweit := Color(str(HeldStil.held(id)["zweit"]))
	var st := k.stufen
	# Kopf
	draw_rect(Rect2(7, 7, 50, 50), zweit)
	draw_rect(Rect2(8, 8, 48, 48), Color("15121f"))
	draw_texture_rect(HeldStil.portraet(id), Rect2(8, 8, 48, 48), false)
	Stil.titel(self, Vector2(63, 13), tr(str(k.daten["name"])), Stil.GROSS, Color.WHITE)
	Stil.schreibe(self, Vector2(63, 25.5), tr(str(HeldStil.held(id)["titel"])), Stil.KLEIN, zweit)
	var voll := st.stufe >= HeldStufen.hoechste()
	Stil.schreibe(self, Vector2(63, 34), tr("Stufe %d") % st.stufe, Stil.NORMAL, Stil.GOLD)
	var werte := tr("Schaden ×%.1f · Leben %d") % [st.schaden_faktor(), roundi(k.max_leben)]
	Stil.schreibe(self, Vector2(63 + Stil.breite(tr("Stufe %d") % st.stufe, Stil.NORMAL) + 8.0, 34), werte, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.85))
	if voll:
		HeldStil.leiste(self, Rect2(63, 42, 165, 13), 1.0, Stil.GOLD.darkened(0.3))
		Stil.schreibe_mittig(self, Vector2(145, 48.5), tr("Höchste Stufe"), Stil.KLEIN, Color.WHITE)
	else:
		HeldStil.leiste(self, Rect2(63, 43, 78, 11), st.exp / st.bedarf(), farbe.darkened(0.2))
		Stil.schreibe_mittig(self, Vector2(102, 48.5), tr("%d/%d EXP") % [int(st.exp), int(st.bedarf())], Stil.KLEIN, Color.WHITE)
		var r := Rect2(145, 41, 84, 15)
		var an := _knopf(r, "aus", _ausbilden)
		var geld: bool = spiel.sandbox or int(spiel.budget) >= st.preis()
		Stil.holo_feld(self, r, an and geld, Stil.GOLD if geld else Color("6a6478"), Stil.GOLD if geld else Color("6a6478"))
		var text := tr("Ausbilden (%d)") % st.preis()
		Stil.schreibe_mittig(self, r.get_center(), text, Stil.NORMAL if Stil.breite(text, Stil.NORMAL) < 80.0 else Stil.KLEIN, Stil.GOLD if geld else Color("9a94a8"))
	# fünf Plätze
	for i in HeldStufen.PLAETZE.size():
		_male_platz(k, id, HeldStufen.PLAETZE[i], Rect2(7, KOPF + i * ZEILE, BREITE - 14.0, ZEILE - 2.0), farbe)
	var y := KOPF + 5.0 * ZEILE
	if st.wahl_offen():
		var r := Rect2(7, y + 2.0, BREITE - 28.0, 15)
		var geht := _wahl_geht()
		var an := _knopf(r, "wahl", func() -> void: wahl = _wahl_geht())
		Stil.holo_feld(self, r, an and geht, Stil.GOLD, Stil.GOLD)
		Stil.schreibe_mittig(self, r.get_center(), tr("Meister-Karten wählen") if geht else tr("Meisterwahl in der Bauphase"), Stil.NORMAL, Stil.GOLD)
		y += 17.0
	if spiel.sandbox:   # Sandbox: Stufe frei einstellen
		Stil.schreibe(self, Vector2(8, y + 9.0), tr("Sandbox: Stufe"), Stil.KLEIN, Stil.HOLO_TEXT)
		for s in HeldStufen.hoechste():
			var r := Rect2(78.0 + s * 13.5, y + 3.0, 12, 11)
			var an := _knopf(r, "s%d" % s, _setze_stufe.bind(s + 1))
			Stil.holo_feld(self, r, an or st.stufe == s + 1, farbe)
			Stil.schreibe_mittig(self, r.get_center(), str(s + 1), Stil.KLEIN, Color.WHITE)


func _male_platz(k: Kommandant, id: String, p: String, r: Rect2, farbe: Color) -> void:
	var st := k.stufen
	var offen_p := st.offen(p)
	var eintrag := HeldStil.platz(id, p)
	draw_rect(r, Color(farbe, 0.10 if offen_p else 0.04))
	draw_rect(Rect2(r.position, Vector2(1, r.size.y)), farbe if offen_p else farbe.darkened(0.6))
	HeldStil.symbol(self, id, p, r.position + Vector2(13, r.size.y / 2.0), 1.5, farbe if offen_p else Color("55505f"))
	var name_text := ("[%s] " % HeldStil.TASTE[p] if HeldStil.TASTE[p] != "" else (tr("Aura") + " " if p == "aura" else "")) + _gross(tr(str(eintrag[0])))
	Stil.schreibe(self, r.position + Vector2(27, 5.5), name_text, Stil.NORMAL, Color.WHITE if offen_p else Color("9a94a8"))
	if not offen_p:
		HeldStil.schloss(self, Vector2(r.end.x - 42.0, r.position.y + 6.0), Color("b8b2c8"))
		Stil.schreibe(self, Vector2(r.end.x - 36.0, r.position.y + 5.5), tr("Stufe %d") % HeldStufen.frei_ab(p), Stil.KLEIN, Color("d8d2e6"))
	elif st.meister.has(p):   # gewählte Meister-Karte ersetzt den Kurztext
		var karte := st.karte(str(st.meister[p]))
		var t := tr(str(karte["name"]))
		Stil.schreibe(self, Vector2(r.end.x - Stil.breite(t, Stil.KLEIN) - 3.0, r.position.y + 5.5), t, Stil.KLEIN, Stil.GOLD)
		eintrag = [eintrag[0], karte["text"]]
	Stil.absatz(self, r.position + Vector2(27, 8.5), tr(str(eintrag[1])), r.size.x - 30.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.9 if offen_p else 0.55))


func _ausbilden() -> void:
	var text := _held().ausbilden()
	if text != "":
		spiel._kommandant_meldung(text)
		Ton.spiele(spiel, "ui-gesperrt")


func _setze_stufe(s: int) -> void:
	var k := _held()
	var vorher := k.stufen.stufe
	k.stufen.setze(s)
	k.stufe_anwenden()
	if s > vorher:
		k.stufen.aufgestiegen.emit(s)
	_gezeigt_runde = -1


# ------------------------------------------------------------ Meisterwahl

func _male_wahl(k: Kommandant, id: String) -> void:
	var farbe := HeldStil.akzent(id)
	Stil.titel(self, Vector2(12, 12), tr("Meisterwahl: %s") % tr(str(k.daten["name"])), Stil.GROSS, Color.WHITE)
	Stil.schreibe(self, Vector2(12, 25), tr("Je Platz eine Karte, gilt für die ganze Partie. Zweimal klicken."), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.85))
	for i in HeldStufen.PLAETZE.size():
		var p: String = HeldStufen.PLAETZE[i]
		var y := 31.0 + i * (KARTE.y + 3.0)
		HeldStil.symbol(self, id, p, Vector2(18, y + 15.0), 1.5, farbe)
		Stil.schreibe_mittig(self, Vector2(18, y + 31.0), tr(PLATZ_NAME[p]), Stil.KLEIN, farbe.lightened(0.4))
		for j in 2:
			_male_karte(k, p, k.stufen.karten(p)[j], Rect2(Vector2(33.0 + j * (KARTE.x + 4.0), y), KARTE), farbe)


func _male_karte(k: Kommandant, p: String, karte: Dictionary, r: Rect2, farbe: Color) -> void:
	var kid := str(karte["id"])
	var gewaehlt := k.stufen.hat(kid)
	var weg: bool = k.stufen.meister.has(p) and not gewaehlt
	var an := false
	if not k.stufen.meister.has(p):
		an = _knopf(r, kid, _karte_klick.bind(p, kid))
	var kante := Stil.GOLD if gewaehlt or _sicher == kid else (farbe.lightened(0.5) if an else farbe.darkened(0.2))
	draw_colored_polygon(Stil.fase(r, 3.0), kante if not weg else Color("3b3646"))
	draw_colored_polygon(Stil.fase(r.grow(-1.0), 2.6), Color("1d1730") if not an else Color("33264f"))
	Stil.schreibe(self, r.position + Vector2(6, 7), tr(str(karte["name"])), Stil.NORMAL, (Stil.GOLD if gewaehlt or _sicher == kid else Color.WHITE) if not weg else Color("6a6478"))
	if _sicher == kid:
		var t := tr("nochmal = nehmen")
		Stil.schreibe(self, Vector2(r.end.x - Stil.breite(t, Stil.KLEIN) - 5.0, r.position.y + 7.0), t, Stil.KLEIN, Stil.GOLD)
	Stil.absatz(self, r.position + Vector2(6, 13), tr(str(karte["text"])), r.size.x - 11.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.95) if not weg else Color("6a6478"))


func _karte_klick(p: String, kid: String) -> void:
	if _sicher != kid:
		_sicher = kid
		Ton.spiele(spiel, "ui-klick", -4.0)
		return
	_sicher = ""
	if _held().waehle_meister(p, kid):
		Ton.spiele(spiel, "ui-achievement")


## Erster Buchstabe groß (manche englischen Begriffe stehen für den Satz klein im Wörterbuch).
func _gross(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)
