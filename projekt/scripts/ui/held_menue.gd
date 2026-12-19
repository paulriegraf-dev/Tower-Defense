extends Control
## Heldenmenü im Normalmodus: Tafel über dem Emblem (nicht modal, das Spiel läuft weiter) mit Porträt, Stufe, EXP,
## „Ausbilden“, den fünf Plätzen und der Seite der Helden-Karten (5 Plätze × 2 Karten, endgültig für die Partie). Die
## Karten sind immer einsehbar, damit man planen kann; nehmen geht ab ihrer Stufe und nur in der Bauphase. Wird eine neue
## frei, öffnet sich die Seite in der nächsten Bauphase einmal von selbst. Bauteile: held_stil.gd. Maße in UI-Pixeln.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const HeldStil := preload("res://scripts/ui/held_stil.gd")
const BREITE := 240.0
const WAHL_BREITE := 390.0
const ZEILE := 30.0
const OBEN := 52.0              # darüber liegen Leben, Budget und Welle
const KOPF := 62.0
const KARTE := Vector2(155, 39)
const KARTEN_AB := 27.0         # Höhe des Kopfes über den Karten
const NEHMEN := Vector2(50, 12)

var hud: CanvasLayer
var spiel: Node
var offen := false
var wahl := false               # Seite Helden-Karten
var finale := false             # … davon das Meisterstück der höchsten Stufe
var _knoepfe: Array = []        # [Rect2, Kennung, Callable] – beim Zeichnen gesammelt
var _unter := ""
var _stand: Array = []
var _gezeigt := 0               # bei so vielen freien Plätzen hat sich die Kartenseite schon von selbst geöffnet
var _sicher := ""               # angeklickte Karte: zeigt den Knopf „Nehmen“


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
	_waehle_seite()
	_sicher = ""
	Ton.spiele(spiel, "ui-klick", -4.0)


func zeige_karten() -> void:
	offen = not (offen and wahl)
	wahl = true
	_waehle_seite()
	_sicher = ""
	Ton.spiele(spiel, "ui-klick", -4.0)


## Wartet nur noch das Meisterstück, gleich dessen Seite zeigen.
func _waehle_seite() -> void:
	var k := _held()
	finale = k != null and k.stufen.karte_frei("finale") and k.stufen.karten_offen() == 1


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
	else:
		var frei := HeldStufen.KARTEN_PLAETZE.filter(func(p: String) -> bool: return k.stufen.stufe >= HeldStufen.karte_ab(p)).size()
		if frei < _gezeigt:
			_gezeigt = frei   # neuer Held oder Stufe zurückgesetzt
		elif frei > _gezeigt and _wahl_geht() and spiel._menue == null:
			_gezeigt = frei
			offen = true
			wahl = true
			_waehle_seite()
	visible = offen
	if not visible:
		return
	size = Vector2(WAHL_BREITE, KARTEN_AB + 5.0 * (KARTE.y + 2.0) + 5.0) if wahl else Vector2(BREITE, KOPF + 5.0 * ZEILE + 23.0 + (13.0 if spiel.sandbox else 0.0))
	var x := emblem.position.x if k.stufen.held != "paul" else breite - size.x - 26.0   # links vom Zoomregler
	var bau: Control = hud._konsole   # das Menü endet immer über Emblem und Bauleiste samt Klappe
	var unten := minf(emblem.position.y, hud._klapp.position.y if bau.visible else emblem.position.y) - 3.0
	if unten - size.y < OBEN - 2.0:   # über dem Emblem zu wenig Platz (Paul, Handy): daneben, bis zur Bauleiste
		x = emblem.position.x + emblem.size.x + 3.0 if emblem.position.x < breite / 2.0 else emblem.position.x - size.x - 3.0
		unten = (hud._klapp.position.y if bau.visible else hoehe) - 3.0
		position = Vector2(clampf(x, 3.0, breite - size.x - 3.0), maxf(2.0, minf(OBEN, unten - size.y)))
		return
	position = Vector2(x, unten - size.y)
	var stand: Array = [k.stufen.stufe, roundi(k.stufen.exp * 2.0), ceili(k.leben), k.gefallen, k.stufen.meister.duplicate(), wahl, finale, _gold_stand(k), _unter, _sicher, size,
		k.stufen.preis(), int(spiel.budget) >= k.stufen.preis(), spiel.phase]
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
	HeldStil.platte(self, Rect2(Vector2.ZERO, size), HeldStil.akzent(id), 8.0)
	if wahl and finale:
		_male_finale(k, id)
	elif wahl:
		_male_wahl(k, id)
	else:
		_male_uebersicht(k, id)
	var zu := Rect2(size.x - 23.0, 7.0, 14, 14)
	var an := _knopf(zu, "zu", func() -> void: offen = false)
	Stil.schreibe_mittig(self, zu.get_center(), "×", Stil.GROSS, Color.WHITE if an else Color(Stil.TEXT, 0.7))   # sprache: fest


func _male_uebersicht(k: Kommandant, id: String) -> void:
	var farbe := HeldStil.akzent(id)
	var zweit := Color(str(HeldStil.held(id)["zweit"]))
	var st := k.stufen
	# Kopf
	HeldStil.monitor(self, id, Vector2(6, 6), Color.WHITE)
	Stil.titel(self, Vector2(66, 14), tr(str(k.daten["name"])), Stil.GROSS, Color.WHITE)
	Stil.schreibe(self, Vector2(66, 26), tr(str(HeldStil.held(id)["titel"])), Stil.KLEIN, zweit)
	var voll := st.stufe >= HeldStufen.hoechste()
	Stil.schreibe(self, Vector2(66, 35), tr("Stufe %d") % st.stufe, Stil.NORMAL, Stil.GOLD)
	var werte := tr("Schaden ×%.1f · Leben %d") % [st.schaden_faktor(), roundi(k.max_leben)]
	Stil.schreibe(self, Vector2(66 + Stil.breite(tr("Stufe %d") % st.stufe, Stil.NORMAL) + 8.0, 35), werte, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.85))
	if voll:
		_male_hoechste(k, Rect2(66, 42, 166, 15))
	else:
		HeldStil.leiste(self, Rect2(66, 44, 76, 11), st.exp / st.bedarf(), farbe.darkened(0.2))
		Stil.schreibe_mittig(self, Vector2(104, 49.5), tr("%d/%d EXP") % [int(st.exp), int(st.bedarf())], Stil.KLEIN, Color.WHITE)
		var r := Rect2(146, 42, 86, 15)
		var an := _knopf(r, "aus", _ausbilden)
		var geld: bool = spiel.sandbox or int(spiel.budget) >= st.preis()
		_male_knopf(r, an and geld, Stil.GOLD if geld else Stil.RAHMEN)
		var text := tr("Ausbilden (%d)") % st.preis()
		Stil.schreibe_mittig(self, r.get_center(), text, Stil.NORMAL if Stil.breite(text, Stil.NORMAL) < 80.0 else Stil.KLEIN, Stil.GOLD if geld else Stil.TEXT_BLASS)
	# fünf Plätze
	for i in HeldStufen.PLAETZE.size():
		_male_platz(k, id, HeldStufen.PLAETZE[i], Rect2(7, KOPF + i * ZEILE, BREITE - 14.0, ZEILE - 2.0), farbe)
	var y := KOPF + 5.0 * ZEILE
	var rk := Rect2(8, y + 2.0, BREITE - 16.0, 16)
	var n := st.karten_offen()
	var an_k := _knopf(rk, "wahl", zeige_karten)
	_male_knopf(rk, an_k, Stil.GOLD if n > 0 else Stil.RAHMEN_HELL)
	Stil.schreibe_mittig(self, rk.get_center(), tr("Helden-Karte wählen") if _wahl_geht() else (tr("Helden-Karte: Wahl in der Bauphase") if n > 0 else tr("Helden-Karten")), Stil.NORMAL, Stil.GOLD if n > 0 else Stil.TEXT)
	y += 17.0
	if spiel.sandbox:   # Sandbox: Stufe frei einstellen
		Stil.schreibe(self, Vector2(8, y + 9.0), tr("Sandbox: Stufe"), Stil.KLEIN, Stil.HOLO_TEXT)
		for s in HeldStufen.hoechste():
			var r := Rect2(78.0 + s * 13.5, y + 3.0, 12, 11)
			var an := _knopf(r, "s%d" % s, _setze_stufe.bind(s + 1))
			HeldStil.feld(self, r, farbe if an or st.stufe == s + 1 else Stil.RAHMEN, farbe.darkened(0.5) if st.stufe == s + 1 else Stil.METALL_TIEF, 2.0)
			Stil.schreibe_mittig(self, r.get_center(), str(s + 1), Stil.KLEIN, Color.WHITE)


## Höchste Stufe: Statt der EXP steht hier das Meisterstück; die „Goldene Runde“ startet man hier.
func _male_hoechste(k: Kommandant, r: Rect2) -> void:
	var st := k.stufen
	var gold := _gold_stand(k)
	if gold == 1:
		var an := _knopf(r, "gold", _starte_gold)
		_male_knopf(r, an, Stil.GOLD)
		Stil.schreibe_mittig(self, r.get_center(), tr("Goldene Runde starten"), Stil.NORMAL, Stil.GOLD)
		return
	HeldStil.leiste(self, r.grow(-1.0), 1.0, Stil.GOLD.darkened(0.55))
	var text := tr("Höchste Stufe")
	if gold == 2:
		text = tr("Goldene Runde läuft: Beute ×3")
	elif st.meister.has("finale"):
		text = tr("Meisterstück: %s") % tr(str(st.karte(str(st.meister["finale"]))["name"]))
	Stil.schreibe_mittig(self, r.get_center(), text, Stil.KLEIN, Stil.GOLD if st.meister.has("finale") else Color.WHITE)


## „Goldene Runde“: 0 = nichts zu tun, 1 = kann jetzt starten, 2 = gilt gerade.
func _gold_stand(k: Kommandant) -> int:
	if not k.stufen.hat("goldene_runde"):
		return 0
	var paul := k.kit as FigurPaul
	if paul.gold_welle == 0 and spiel.phase == 0:
		return 1
	return 2 if paul.goldene_runde() else 0


func _starte_gold() -> void:
	spiel._kommandant_meldung((_held().kit as FigurPaul).starte_goldene_runde())


func _male_platz(k: Kommandant, id: String, p: String, r: Rect2, farbe: Color) -> void:
	var st := k.stufen
	var offen_p := st.offen(p)
	var eintrag := HeldStil.platz(id, p)
	draw_colored_polygon(Stil.fase(r, 3.0), Stil.METALL_TIEF if offen_p else Color(Stil.METALL_TIEF, 0.6))
	draw_rect(Rect2(r.position + Vector2(0, 4), Vector2(1, r.size.y - 8.0)), farbe if offen_p else farbe.darkened(0.6))
	HeldStil.symbol(self, id, p, r.position + Vector2(18, r.size.y / 2.0), Color.WHITE if offen_p else HeldStil.AUS)
	var name_text := ("[%s] " % HeldStil.TASTE[p] if HeldStil.TASTE[p] != "" else (tr("Aura") + " " if p == "aura" else "")) + _gross(tr(str(eintrag[0])))
	Stil.schreibe(self, r.position + Vector2(38, 7), name_text, Stil.NORMAL, Color.WHITE if offen_p else Stil.TEXT_BLASS)
	if not offen_p:
		HeldStil.schloss(self, Vector2(r.end.x - 42.0, r.position.y + 7.0), Color("b8c0c6"))
		Stil.schreibe(self, Vector2(r.end.x - 36.0, r.position.y + 7.0), tr("Stufe %d") % HeldStufen.frei_ab(p), Stil.KLEIN, Color("d8d2e6"))
	elif st.meister.has(p):   # gewählte Helden-Karte ersetzt den Kurztext
		var karte := st.karte(str(st.meister[p]))
		var t := tr(str(karte["name"]))
		Stil.schreibe(self, Vector2(r.end.x - Stil.breite(t, Stil.KLEIN) - 3.0, r.position.y + 7.0), t, Stil.KLEIN, Stil.GOLD)
		eintrag = [eintrag[0], karte["text"]]
	Stil.absatz(self, r.position + Vector2(38, 11), tr(str(eintrag[1])), r.size.x - 42.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.9 if offen_p else 0.55))


func _male_knopf(r: Rect2, an: bool, farbe: Color) -> void:
	HeldStil.feld(self, r, farbe if not an else Color.WHITE, farbe.darkened(0.72) if not an else farbe.darkened(0.5))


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


# ------------------------------------------------------------ Helden-Karten

func _male_wahl(k: Kommandant, id: String) -> void:
	var farbe := HeldStil.akzent(id)
	var innen := Rect2(6, KARTEN_AB - 4.0, size.x - 12.0, size.y - KARTEN_AB - 2.0)
	draw_colored_polygon(Stil.fase(innen, 4.0), Stil.METALL_TIEF)
	var w := Stil.titel(self, Vector2(14, 12), tr("Helden-Karten"), Stil.GROSS, Color.WHITE)
	_male_seitenknopf(k, 24.0 + w, tr("Meisterstück"))
	_male_punkte(k)
	for i in HeldStufen.PLAETZE.size():
		var p: String = HeldStufen.PLAETZE[i]
		var y := KARTEN_AB + i * (KARTE.y + 2.0)
		var da := k.stufen.stufe >= HeldStufen.karte_ab(p)
		HeldStil.symbol(self, id, p, Vector2(37, y + 13.0), Color.WHITE if da else HeldStil.AUS)
		HeldStil.taste(self, p, Vector2(24, y + 22.0), Color.WHITE)
		var t: Array = Stil.passend(tr(str(HeldStil.platz(id, p)[0])), 58.0, Stil.KLEIN, 6)
		Stil.schreibe_mittig(self, Vector2(37, y + 32.5), _gross(str(t[1])), int(t[0]), farbe.lightened(0.35) if da else Stil.TEXT_BLASS)
		for j in 2:
			_male_karte(k, p, k.stufen.karten(p)[j], Rect2(Vector2(69.0 + j * (KARTE.x + 4.0), y), KARTE), farbe)


## Fortschritt: ein Punkt je Platz, der letzte (größer) ist das Meisterstück.
func _male_punkte(k: Kommandant) -> void:
	for i in HeldStufen.KARTEN_PLAETZE.size():
		var p: String = HeldStufen.KARTEN_PLAETZE[i]
		var gross := 2.0 if p == "finale" else 0.0
		var m := Vector2(size.x - 91.0 + i * 11.0 + gross, 13.0)
		draw_colored_polygon(Stil.sechseck(m, 9.0 + gross, 10.0 + gross), HeldStil.DUNKEL if not k.stufen.karte_frei(p) else Stil.GOLD)
		draw_colored_polygon(Stil.sechseck(m, 7.0 + gross, 8.0 + gross), Stil.GOLD if k.stufen.meister.has(p) else Stil.RAHMEN)


## Umschalter zwischen den Karten und dem Meisterstück, golden, wenn drüben etwas zu wählen ist.
func _male_seitenknopf(k: Kommandant, x: float, text: String) -> void:
	var st := k.stufen
	var ruft := st.karte_frei("finale") if not finale else st.karten_offen() > (1 if st.karte_frei("finale") else 0)
	var r := Rect2(x, 5.5, Stil.breite(text, Stil.NORMAL) + 16.0, 14.0)
	var an := _knopf(r, "seite", _andere_seite)
	_male_knopf(r, an, Stil.GOLD if ruft else Stil.RAHMEN_HELL)
	Stil.schreibe_mittig(self, r.get_center(), text, Stil.NORMAL, Stil.GOLD if ruft else Stil.TEXT)


func _andere_seite() -> void:
	finale = not finale
	_sicher = ""
	Ton.spiele(spiel, "ui-klick", -4.0)


## Meisterstück: zwei große Karten mit Bild, eine davon krönt den Helden.
func _male_finale(k: Kommandant, id: String) -> void:
	var farbe := HeldStil.akzent(id)
	var st := k.stufen
	draw_colored_polygon(Stil.fase(Rect2(6, KARTEN_AB - 4.0, size.x - 12.0, size.y - KARTEN_AB - 2.0), 4.0), Stil.METALL_TIEF)
	var w := Stil.titel(self, Vector2(14, 12), tr("Meisterstück"), Stil.GROSS, Stil.GOLD)
	_male_seitenknopf(k, 24.0 + w, tr("Helden-Karten"))
	_male_punkte(k)
	var frei := st.karte_frei("finale")
	for j in 2:
		var karte: Dictionary = st.karten("finale")[j]
		var kid := str(karte["id"])
		var r := Rect2(11.0 + j * 186.0, KARTEN_AB + 1.0, 182.0, size.y - KARTEN_AB - 12.0)
		var gewaehlt := st.hat(kid)
		var weg := st.meister.has("finale") and not gewaehlt
		var vor := _sicher == kid and frei
		var kn := Rect2(r.get_center().x - 45.0, r.end.y - 26.0, 90, 19)
		if vor and _wahl_geht():   # vor der Karte eintragen: der erste Treffer zählt
			_knopf(kn, "nehmen", _nimm.bind("finale", kid))
		var an := _knopf(r, kid, _karte_klick.bind(kid)) if frei else false
		var kante := Stil.GOLD if gewaehlt or vor else (Stil.GOLD.lerp(Stil.RAHMEN_HELL, 0.3 if an else 0.7) if frei else Stil.RAHMEN)
		HeldStil.feld(self, r, kante, Color("34290f") if gewaehlt else (farbe.darkened(0.68) if vor or an else Stil.METALL_DUNKEL), 6.0)
		var blass := weg or not (frei or gewaehlt)
		var m := Vector2(r.get_center().x, r.position.y + 48.0)
		if not blass:   # Schein hinter dem Bild
			for s in 3:
				draw_colored_polygon(Stil.sechseck(m, 92.0 - s * 14.0, 104.0 - s * 16.0), Color(Stil.GOLD if gewaehlt or vor else farbe, 0.07))
		HeldStil.meisterstueck(self, kid, m, 64.0, Color.WHITE if not blass else HeldStil.AUS)
		var t: Array = Stil.passend(tr(str(karte["name"])), r.size.x - 16.0, Stil.GROSS, 6)
		Stil.schreibe_mittig(self, Vector2(m.x, r.position.y + 94.0), str(t[1]), int(t[0]), Color("5f6773") if weg else (Stil.GOLD if not blass else Color("b8c0c6")))
		Stil.absatz(self, r.position + Vector2(12, 104), tr(str(karte["text"])), r.size.x - 24.0, Stil.NORMAL, Color("5f6773") if weg else Color(Stil.HOLO_TEXT, 0.95 if not blass else 0.7))
		if vor and _wahl_geht():
			var drauf := _unter == "nehmen"
			HeldStil.feld(self, kn, Color.WHITE if drauf else Stil.GOLD, Stil.GOLD.lightened(0.4) if drauf else Stil.GOLD, 3.0)
			Stil.schreibe_mittig(self, kn.get_center(), tr("Nehmen"), Stil.GROSS, Color("1a1226"))
		elif gewaehlt:
			Stil.schreibe_mittig(self, kn.get_center(), tr("Dein Meisterstück"), Stil.NORMAL, Stil.GOLD)
		elif not frei and not weg:
			var ab := tr("Stufe %d") % HeldStufen.karte_ab("finale")
			HeldStil.schloss(self, kn.get_center() - Vector2(Stil.breite(ab, Stil.NORMAL) / 2.0 + 7.0, 0), Color("8a949f"))
			Stil.schreibe_mittig(self, kn.get_center(), ab, Stil.NORMAL, Color("b8c0c6"))


func _male_karte(k: Kommandant, p: String, karte: Dictionary, r: Rect2, farbe: Color) -> void:
	var kid := str(karte["id"])
	var gewaehlt := k.stufen.hat(kid)
	var frei := k.stufen.karte_frei(p)
	var weg: bool = k.stufen.meister.has(p) and not gewaehlt
	var vor := _sicher == kid and frei
	if vor and _wahl_geht():   # vor der Karte eintragen: der erste Treffer zählt
		var kn := Rect2(r.end - NEHMEN - Vector2(4, 4), NEHMEN)
		kn.position.y = r.position.y + 2.5
		_knopf(kn, "nehmen", _nimm.bind(p, kid))
	var an := _knopf(r, kid, _karte_klick.bind(kid)) if frei else false
	var kante := Stil.RAHMEN_HELL
	var flaeche := Stil.METALL_DUNKEL
	if gewaehlt:
		kante = Stil.GOLD
		flaeche = Color("34290f")
	elif weg:
		kante = Color("2d313a")
		flaeche = Color("181a20")
	elif not frei:
		kante = Stil.RAHMEN
	elif vor or an:
		kante = farbe if vor else farbe.lerp(Stil.RAHMEN_HELL, 0.4)
		flaeche = farbe.darkened(0.68)
	HeldStil.feld(self, r, kante, flaeche, 4.0)
	if frei:
		draw_rect(Rect2(r.position + Vector2(6, 2), Vector2(r.size.x - 12.0, 1)), Color(farbe.lightened(0.3), 0.5))
	var blass := weg or not frei and not gewaehlt
	Stil.schreibe(self, r.position + Vector2(7, 9), tr(str(karte["name"])), Stil.NORMAL, Stil.GOLD if gewaehlt else (Color("5f6773") if weg else (Color("b8c0c6") if blass else Color.WHITE)))
	if vor and _wahl_geht():
		var kn2 := Rect2(Vector2(r.end.x - NEHMEN.x - 4.0, r.position.y + 2.5), NEHMEN)
		HeldStil.feld(self, kn2, Color.WHITE if _unter == "nehmen" else Stil.GOLD, Stil.GOLD if _unter != "nehmen" else Stil.GOLD.lightened(0.4), 2.5)
		Stil.schreibe_mittig(self, kn2.get_center(), tr("Nehmen"), Stil.NORMAL, Color("1a1226"))
	elif not frei and not k.stufen.meister.has(p):
		var ab := tr("Stufe %d") % HeldStufen.karte_ab(p)
		var x := r.end.x - Stil.breite(ab, Stil.KLEIN) - 7.0
		Stil.schreibe(self, Vector2(x, r.position.y + 9.0), ab, Stil.KLEIN, Color("b8c0c6"))
		HeldStil.schloss(self, Vector2(x - 6.0, r.position.y + 9.0), Color("8a949f"))
	elif gewaehlt:   # Haken
		var h := Vector2(r.end.x - 15.0, r.position.y + 9.0)
		draw_polyline(PackedVector2Array([h + Vector2(-4, 0), h + Vector2(-1, 3), h + Vector2(5, -4)]), Stil.GOLD, 2.0)
	Stil.absatz(self, r.position + Vector2(7, 13), tr(str(karte["text"])), r.size.x - 12.0, Stil.KLEIN, Color("5f6773") if weg else Color(Stil.HOLO_TEXT, 0.7 if blass else 0.95))


func _karte_klick(kid: String) -> void:
	_sicher = kid
	if _wahl_geht():
		Ton.spiele(spiel, "ui-klick", -4.0)
	else:
		spiel._kommandant_meldung(tr("Helden-Karte: Wahl in der Bauphase"))
		Ton.spiele(spiel, "ui-gesperrt")


func _nimm(p: String, kid: String) -> void:
	_sicher = ""
	if _wahl_geht() and _held().waehle_meister(p, kid):
		Ton.spiele(spiel, "ui-achievement")
		if p != "finale":
			_waehle_seite()   # alle anderen Karten vergeben: weiter zum Meisterstück
		elif kid == "goldene_runde":
			wahl = false   # ihr Startknopf steht auf der Hauptseite


## Erster Buchstabe groß (manche englischen Begriffe stehen für den Satz klein im Wörterbuch).
func _gross(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)
