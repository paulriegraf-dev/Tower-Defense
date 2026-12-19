extends Control
## Emblem des Helden fest im HUD (Normalmodus): Porträt mit Stufe, Leben, EXP, Q/E/R und Aura mit Abklingzeit oder Schloss.
## Klick aufs Porträt = auswählen und Heldenmenü, auf eine Fähigkeit = auslösen (wie die Taste; R bei Paul halten).
## Liegt unten links, bei Paul rechts über Start und Tempo, weil links unten seine Stempelkarte liegt. Maße in UI-Pixeln.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const HeldStil := preload("res://scripts/ui/held_stil.gd")
const GROESSE := Vector2(144, 48)
const PORTRAET := Rect2(4, 4, 40, 40)
const PLAETZE := ["q", "e", "r", "aura"]

var hud: CanvasLayer
var spiel: Node
var _stand: Array = []
var _auf_seit := -100.0         # letzter Aufstieg: Stufenzahl leuchtet kurz
var _gehalten := ""
var _unter := ""                # Feld unter der Maus ("p" = Porträt)
var _von: HeldStufen = null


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
	return Rect2(50.0 + i * 23.0, 24.0, 21.0, 21.0)


func _bei(p: Vector2) -> String:
	for i in PLAETZE.size():
		if _feld(i).grow(1.0).has_point(p):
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
	if p in ["p", "aura"]:
		if not st.gewaehlt():
			st.waehle()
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
		k.stufen.aufgestiegen.connect(func(_s: int) -> void: _auf_seit = hud._jetzt())
	position = Vector2(6.0, hoehe - GROESSE.y - 6.0) if k.stufen.held != "paul" else Vector2(breite - GROESSE.x - 6.0, ueber_start - GROESSE.y - 8.0)
	spiel.held_steuerung.emblem_drueber = get_global_rect().has_point(get_global_mouse_position()) and not _unter in ["q", "e", "r"]
	var s: HeldSteuerung = spiel.held_steuerung
	var frisch: bool = hud._jetzt() - _auf_seit < 1.4
	var stand: Array = [k.stufen.stufe, roundi(k.stufen.exp), ceili(k.leben), k.max_leben, k.gefallen, s.gewaehlt(), s.zielt, _unter,
		roundi(s.halte_anteil() * 40.0), roundi(hud._jetzt() * 12.0) if frisch else 0, k.stufen.wahl_offen()]
	for p: String in ["q", "e", "r"]:
		stand.append(roundi(k.kit.ladung(p) * 40.0))
		stand.append(k.kit.gesperrt(p))
	if stand != _stand:
		_stand = stand
		queue_redraw()


func _draw() -> void:
	var k := _held()
	if k == null:
		return
	var id := k.stufen.held
	var farbe := HeldStil.akzent(id)
	var grau := k.gefallen
	HeldStil.tafel(self, id, Rect2(Vector2.ZERO, size), 0.0, false)
	# Porträt, Auswahlrahmen, Stufe
	var gewaehlt: bool = spiel.held_steuerung.gewaehlt()
	draw_rect(PORTRAET.grow(1.0), farbe if gewaehlt or _unter == "p" else farbe.darkened(0.4))
	draw_rect(PORTRAET, Color("15121f"))
	draw_texture_rect(HeldStil.portraet(id), PORTRAET, false, Color(0.4, 0.4, 0.45) if grau else Color.WHITE)
	var frisch := clampf(1.0 - (hud._jetzt() - _auf_seit) / 1.4, 0.0, 1.0)
	var marke := Rect2(PORTRAET.position + Vector2(-1, 28), Vector2(15 if k.stufen.stufe < 10 else 17, 13))
	draw_rect(marke.grow(1.0 + roundf(frisch * 3.0)), Color(Stil.GOLD, 1.0 if frisch > 0.0 else 0.8))
	draw_rect(marke, Color("1a1226") if frisch <= 0.0 else Color("1a1226").lerp(Stil.GOLD, frisch))
	Stil.schreibe_mittig(self, marke.get_center(), str(k.stufen.stufe), Stil.GROSS, Color.WHITE if frisch < 0.5 else Color("1a1226"))
	if k.stufen.wahl_offen():   # Meisterkarten warten
		draw_rect(Rect2(PORTRAET.end.x - 9.0, PORTRAET.position.y, 9, 11), Stil.GOLD)
		Stil.schreibe_mittig(self, Vector2(PORTRAET.end.x - 4.5, PORTRAET.position.y + 5.5), "!", Stil.NORMAL, Color("1a1226"))
	if grau:
		Stil.absatz_passend(self, Vector2(50, 4), tr("Zurück zur nächsten Runde"), 90.0, 18.0, Stil.KLEIN, Stil.WARN)
	else:
		HeldStil.leiste(self, Rect2(50, 5, 89, 7), k.leben / maxf(1.0, k.max_leben), Color("5fd068") if k.leben > k.max_leben * 0.35 else Stil.ROT)
		var voll := k.stufen.stufe >= HeldStufen.hoechste()
		HeldStil.leiste(self, Rect2(50, 14, 89, 5), 1.0 if voll else k.stufen.exp / maxf(1.0, k.stufen.bedarf()), Stil.GOLD if voll else farbe)
	for i in PLAETZE.size():
		_male_platz(k, id, PLAETZE[i], _feld(i), farbe, grau)


func _male_platz(k: Kommandant, id: String, p: String, r: Rect2, farbe: Color, grau: bool) -> void:
	var offen := k.stufen.offen(p)
	var grund: String = k.kit.gesperrt(p) if p != "aura" else ""
	var zielt: bool = spiel.held_steuerung.zielt == p
	var halt: bool = spiel.held_steuerung.halte_taste == p
	var bereit := offen and grund == "" and not grau
	draw_rect(r, (Color.WHITE if zielt or halt else (farbe if bereit else farbe.darkened(0.55))) if _unter != p else farbe.lightened(0.4))
	draw_rect(r.grow(-1.0), Color("17131f"))
	var m := r.get_center() + Vector2(0, 1 if p != "aura" else 0)
	if not offen:
		HeldStil.symbol(self, id, p, m, 1.0, Color("3b3646"))
		HeldStil.schloss(self, r.position + Vector2(6, 7), Color("b8b2c8"))
		Stil.schreibe(self, r.position + Vector2(11, 15.5), str(HeldStufen.frei_ab(p)), Stil.NORMAL, Color.WHITE)
		return
	HeldStil.symbol(self, id, p, m, 1.0, farbe if bereit or p == "aura" and not grau else Color("6a6478"))
	if p == "aura":
		return
	var ladung := k.kit.ladung(p)
	if ladung < 1.0:   # Abklingzeit: dunkler Vorhang, der nach unten abläuft, dazu die Zahl
		draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2.0, roundf((r.size.y - 2.0) * (1.0 - ladung)))), Color(0, 0, 0, 0.72))
		var rest := _rest(k, p)
		if rest != "":
			Stil.schreibe_mittig(self, m, rest, Stil.GROSS if rest.length() < 3 else Stil.KLEIN, Color.WHITE)
	if halt:
		draw_rect(Rect2(r.position + Vector2(1, r.size.y - 4.0), Vector2((r.size.x - 2.0) * spiel.held_steuerung.halte_anteil(), 3)), Color.WHITE)
	draw_rect(Rect2(r.position + Vector2(-1, -1), Vector2(7, 8)), Color("17131f"))
	Stil.schreibe_mittig(self, r.position + Vector2(2.5, 3), HeldStil.TASTE[p], Stil.KLEIN, Color.WHITE if bereit else Color("9a94a8"))


func _rest(k: Kommandant, p: String) -> String:
	for e: Array in k.kit.anzeige():
		if str(e[0]).to_lower() == p:
			return str(e[1])
	return ""


## Tipp unter der Maus (hud.gd zeigt ihn in der Tafel über der Bauleiste): [Titel, Text], leer = keiner.
func tipp() -> Array:
	var k := _held()
	if k == null or not visible or _unter == "" or not get_global_rect().has_point(get_global_mouse_position()):
		return []
	if _unter == "p":
		return [tr(str(k.daten["name"])) + "  [C]", tr("Klick: auswählen und Heldenmenü. Zweimal [C]: Kamera zum Helden.")]
	var eintrag := HeldStil.platz(k.stufen.held, _unter)
	var titel := tr(str(eintrag[0])) + ("  [%s]" % HeldStil.TASTE[_unter] if HeldStil.TASTE[_unter] != "" else "")
	var sperre: String = k.kit.gesperrt(_unter) if _unter != "aura" else ("" if k.stufen.offen("aura") else tr("Die Aura wird auf Stufe %d frei.") % HeldStufen.frei_ab("aura"))
	return [titel, tr(str(eintrag[1])) + ("\n" + sperre if sperre != "" else "")]
