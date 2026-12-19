extends Control
## Emblem des Helden fest im HUD (Normalmodus): Porträt im Monitorrahmen, Stufenschild, Leben, EXP, Q/E/R und Aura.
## Warten Helden-Karten, leuchtet oben ein Schild „n Karten frei“; ein Klick darauf öffnet die Wahl.
## Klick aufs Porträt = auswählen und Heldenmenü, auf eine Fähigkeit = auslösen (wie die Taste; R bei Paul halten).
## Liegt unten links, bei Paul rechts über Start und Tempo, weil links unten seine Stempelkarte liegt. Maße in UI-Pixeln.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const HeldStil := preload("res://scripts/ui/held_stil.gd")
const GROESSE := Vector2(150, 62)        # schmal genug für den Platz links neben der Bauleiste bei 16:9
const PLATTE := Rect2(0, 11, 150, 51)
const PORTRAET := Rect2(2, 1, 54, 54)
const KARTEN := Rect2(58, 0, 88, 13)
const PLAETZE := ["q", "e", "r", "aura"]

var hud: CanvasLayer
var spiel: Node
var _stand: Array = []
var _auf_seit := -100.0         # letzter Aufstieg: Stufenzahl leuchtet kurz
var _gehalten := ""
var _unter := ""                # Feld unter der Maus ("p" = Porträt, "karten" = Schild der offenen Karten)
var _von: HeldStufen = null
const BEREIT_SEK := 1.2         # so lange blitzt eine Fähigkeit auf, die gerade wieder bereit ist
var _bereit := {}               # Platz -> war im letzten Bild bereit
var _bereit_seit := {"q": -100.0, "e": -100.0, "r": -100.0}


func _ready() -> void:
	size = GROESSE
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_exited.connect(func() -> void:
		_unter = ""
		_loslassen())


func _held() -> Kommandant:
	return spiel.held_steuerung.held() if spiel.held_steuerung != null else null


func _feld(i: int) -> Rect2:
	return Rect2(57.0 + i * 22.5, 28.0, 23.0, 32.0)


func _bei(p: Vector2) -> String:
	if KARTEN.has_point(p) and _held() != null and _held().stufen.wahl_offen():
		return "karten"
	for i in PLAETZE.size():
		if _feld(i).has_point(p):
			return PLAETZE[i]
	return "p"


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_unter = _bei(e.position)
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var st: HeldSteuerung = spiel.held_steuerung
	if not e.pressed:
		_loslassen()
		return
	var p := _bei(e.position)
	if p == "p" and st.gewaehlt() and e.device == InputEvent.DEVICE_ID_EMULATION:
		st.waehle_ab()   # Finger: noch ein Tipp aufs Bild wählt ihn ab (dort gibt es keinen Rechtsklick)
		return
	if p in ["p", "aura", "karten"]:
		if not st.gewaehlt():
			st.waehle()
		if p == "karten":
			hud.held_menue.zeige_karten()
		else:
			st.oeffne_menue()
	elif st.aktiv():
		_gehalten = p
		st.druecke(p)


func _loslassen() -> void:
	if _gehalten != "":
		spiel.held_steuerung.lass_los(_gehalten)
		_gehalten = ""


## Vom HUD in jedem Bild: Ort, Sichtbarkeit, neu zeichnen nur bei Änderung.
func aktualisiere(breite: float, hoehe: float, ueber_start: float) -> void:
	var k := _held()
	visible = k != null and spiel.ego == null and spiel.phantom_modus != "angriff" and spiel.phase != 2
	if not visible:
		spiel.held_steuerung.emblem_drueber = false
		return
	if _von != k.stufen:
		_von = k.stufen
		_bereit.clear()
		k.stufen.aufgestiegen.connect(func(_s: int) -> void: _auf_seit = hud._jetzt())
	position = Vector2(3.0, hoehe - GROESSE.y - 4.0)
	if k.stufen.held == "paul":   # links unten stehen seine Auftragsanzeigen; die offene Sandbox-Leiste deckt rechts alles ab
		var rechts := Vector2(breite - GROESSE.x - 6.0, ueber_start - GROESSE.y - 8.0)
		var leiste: Variant = spiel._sandbox_leiste
		if not (is_instance_valid(leiste) and leiste.is_visible_in_tree() and leiste._offen and leiste.get_global_rect().intersects(get_parent_control().get_global_transform() * Rect2(rechts, GROESSE) if get_parent_control() != null else Rect2(rechts * scale, GROESSE * scale))):
			position = rechts
	var bau: Control = hud._konsole   # reicht die Bauleiste bis hierher (schmales Fenster, Handy), weicht das Emblem nach oben aus
	if bau.visible and get_rect().intersects(bau.get_rect()):
		position.y = minf(bau.position.y, hud._klapp.position.y) - GROESSE.y - 3.0
	spiel.held_steuerung.emblem_drueber = get_global_rect().has_point(get_global_mouse_position()) and not _unter in ["q", "e", "r"]
	var s: HeldSteuerung = spiel.held_steuerung
	var frisch: bool = hud._jetzt() - _auf_seit < 1.4
	var stand: Array = [k.stufen.stufe, roundi(k.stufen.exp), ceili(k.leben), k.max_leben, k.gefallen, s.gewaehlt(), s.zielt, _unter,
		roundi(s.halte_anteil() * 40.0), roundi(hud._jetzt() * 12.0) if frisch else 0, k.stufen.karten_offen(),
		roundi(hud._jetzt() * 4.0) if k.stufen.wahl_offen() else 0]
	for p: String in ["q", "e", "r"]:
		stand.append(roundi(k.kit.ladung(p) * 40.0))
		stand.append(k.kit.gesperrt(p))
		_merke_bereit(k, p)
		stand.append(roundi(hud._jetzt() * 20.0) if hud._jetzt() - float(_bereit_seit[p]) < BEREIT_SEK else 0)
	if stand != _stand:
		_stand = stand
		queue_redraw()


## Pause abgelaufen: das Feld blitzt auf, dazu in der Welle ein leiser Ton.
func _merke_bereit(k: Kommandant, p: String) -> void:
	var jetzt := k.stufen.offen(p) and not k.gefallen and k.kit.ladung(p) >= 1.0
	if jetzt and _bereit.get(p) == false and spiel.im_kampf():
		_bereit_seit[p] = hud._jetzt()
		Ton.spiele(spiel, "modus_frei", -8.0)
	_bereit[p] = jetzt


func _draw() -> void:
	var k := _held()
	if k == null:
		return
	var id := k.stufen.held
	var farbe := HeldStil.akzent(id)
	var grau := k.gefallen
	HeldStil.platte(self, PLATTE, farbe)
	# Porträt, Auswahlrahmen, Stufenschild
	var gewaehlt: bool = spiel.held_steuerung.gewaehlt()
	if gewaehlt or _unter == "p":
		draw_rect(PORTRAET.grow(1.0), farbe if gewaehlt else Color(farbe, 0.5))
	HeldStil.monitor(self, id, PORTRAET.position, Color(0.4, 0.4, 0.45) if grau else Color.WHITE)
	var frisch := clampf(1.0 - (hud._jetzt() - _auf_seit) / 1.4, 0.0, 1.0)
	var voll := k.stufen.stufe >= HeldStufen.hoechste()
	var schild := Rect2(PORTRAET.get_center().x - 15.0, 48, 30, 14).grow(roundf(frisch * 2.0))
	var kante := Stil.GOLD if voll or frisch > 0.0 else farbe.lerp(Stil.RAHMEN_HELL, 0.35)
	HeldStil.feld(self, schild, kante, Color("1b1a28").lerp(Stil.GOLD, frisch), 4.0)
	Stil.schreibe_mittig(self, schild.get_center(), str(k.stufen.stufe), Stil.GROSS, Color("1a1226") if frisch >= 0.5 else (Stil.GOLD if voll else Color.WHITE))
	if grau:
		Stil.absatz_passend(self, Vector2(59, 13), tr("Zurück zur nächsten Runde"), 86.0, 17.0, Stil.KLEIN, Stil.WARN)
	else:
		HeldStil.leiste(self, Rect2(58, 15, 85, 7), k.leben / maxf(1.0, k.max_leben), Color("5fd068") if k.leben > k.max_leben * 0.35 else Stil.ROT)
		HeldStil.leiste(self, Rect2(58, 23, 85, 5), 1.0 if voll else k.stufen.exp / maxf(1.0, k.stufen.bedarf()), Stil.GOLD if voll else farbe)
	for i in PLAETZE.size():
		_male_platz(k, id, PLAETZE[i], _feld(i), grau)
	var n := k.stufen.karten_offen()
	if n > 0:   # Helden-Karten warten: das Schild atmet langsam
		var puls := 0.5 + 0.5 * sin(hud._jetzt() * 3.0)
		var an := _unter == "karten"
		HeldStil.feld(self, KARTEN, Stil.GOLD.lerp(Color("a5701f"), puls * 0.6) if not an else Color.WHITE, Color("5a3f12") if an else Color("3a2a0e"), 3.5)
		Stil.schreibe_mittig(self, KARTEN.get_center(), tr("1 Karte frei") if n == 1 else tr("%d Karten frei") % n, Stil.NORMAL, Stil.GOLD)


func _male_platz(k: Kommandant, id: String, p: String, r: Rect2, grau: bool) -> void:
	var offen := k.stufen.offen(p)
	var grund: String = k.kit.gesperrt(p) if p != "aura" else ""
	var halt: bool = spiel.held_steuerung.halte_taste == p
	var aktiv: bool = spiel.held_steuerung.zielt == p or halt
	var bereit := offen and grund == "" and not grau
	var m := r.get_center()
	if aktiv or _unter == p:
		draw_colored_polygon(Stil.sechseck(m, 26.0, 30.0), Color(Stil.GOLD if aktiv else HeldStil.akzent(id), 0.9 if aktiv else 0.55))
	var blitz := clampf(1.0 - (hud._jetzt() - float(_bereit_seit.get(p, -100.0))) / BEREIT_SEK, 0.0, 1.0)
	if p != "aura" and bereit and not aktiv and _unter != p:   # bereit: heller Rahmen, der beim Freiwerden kurz groß aufblitzt
		draw_colored_polygon(Stil.sechseck(m, 25.0 + 5.0 * blitz, 29.0 + 5.0 * blitz), Color(Stil.GOLD.lerp(Color.WHITE, blitz), 0.75))
	var taste := Vector2(r.position.x + 4.0, r.end.y - 6.0)
	if not offen:
		HeldStil.symbol(self, id, p, m, HeldStil.AUS, 1.0, 22.0)
		HeldStil.schloss(self, m + Vector2(0, -5), Color("b8c0c6"))
		Stil.schreibe_mittig(self, m + Vector2(0, 6), str(HeldStufen.frei_ab(p)), Stil.GROSS, Color.WHITE)
		return
	var ladung := k.kit.ladung(p) if p != "aura" else 1.0
	if grau:
		HeldStil.symbol(self, id, p, m, HeldStil.AUS, 1.0, 22.0)
	elif ladung < 1.0:
		HeldStil.symbol(self, id, p, m, Color.WHITE, ladung, 22.0)
		var rest := _rest(k, p)
		if rest != "":
			for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				Stil.schreibe_mittig(self, m + d, rest, Stil.GROSS if rest.length() < 3 else Stil.NORMAL, HeldStil.DUNKEL)
			Stil.schreibe_mittig(self, m, rest, Stil.GROSS if rest.length() < 3 else Stil.NORMAL, Color.WHITE)
	else:
		HeldStil.symbol(self, id, p, m, Color.WHITE if bereit or p == "aura" else Color(0.62, 0.62, 0.7), 1.0, 22.0)
	if halt:
		draw_rect(Rect2(r.position + Vector2(1, 14), Vector2(21, 5)), HeldStil.DUNKEL)
		draw_rect(Rect2(r.position + Vector2(2, 15), Vector2(19.0 * spiel.held_steuerung.halte_anteil(), 3)), Color.WHITE)
	HeldStil.taste(self, p, taste, Color.WHITE if bereit else Color("8a949f"))


func _rest(k: Kommandant, p: String) -> String:
	for e: Array in k.kit.anzeige():
		if str(e[0]).to_lower() == p:
			return str(e[1])
	return ""


## Tipp unter der Maus (hud.gd zeigt ihn in der Tafel über der Bauleiste): [Titel, Text], leer = keiner.
func tipp() -> Array:
	var k := _held()
	if k == null or not visible or Touch.finger or _unter == "" or not get_global_rect().has_point(get_global_mouse_position()):
		return []
	if _unter == "p":
		return [tr(str(k.daten["name"])) + "  [C]", tr("Leben %d/%d · Erfahrung %d/%d") % [ceili(k.leben), roundi(k.max_leben), int(k.stufen.exp), int(k.stufen.bedarf())] + "\n"
			+ tr("Klick: auswählen und Heldenmenü. Zweimal [C]: Kamera zum Helden.")]
	if _unter == "karten":
		return [tr("Helden-Karten"), tr("Je Platz eine Karte, gilt für die ganze Partie.") + ("" if spiel.phase == 0 else "\n" + tr("Helden-Karte: Wahl in der Bauphase"))]
	var eintrag := HeldStil.platz(k.stufen.held, _unter)
	var titel := tr(str(eintrag[0])) + ("  [%s]" % HeldStil.TASTE[_unter] if HeldStil.TASTE[_unter] != "" else "")
	var sperre: String = k.kit.gesperrt(_unter) if _unter != "aura" else ("" if k.stufen.offen("aura") else tr("Die Aura wird auf Stufe %d frei.") % HeldStufen.frei_ab("aura"))
	return [titel, tr(str(eintrag[1])) + ("\n" + sperre if sperre != "" else "")]
