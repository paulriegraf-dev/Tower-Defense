class_name HeldSteuerung
extends Node2D
## Steuerung des Helden im Normalmodus. WASD gehört immer der Kamera; der Held läuft auf Klick.
##   Klick auf den Helden oder [C] = auswählen, nochmal auf ihn = Heldenmenü, nochmal [C] = Kamera zu ihm.
##   Ausgewählt: Klick auf freien Boden = Laufbefehl (beim Loslassen, damit Ziehen weiter die Kamera schwenkt),
##   auf einen reinen Erdwall = hinlaufen und hochklettern, auf ein Gebäude = Gebäude wählen.
##   [Q]/[E]/[R] auch ohne Auswahl. Gezielte Fähigkeiten: Taste → Zielmodus, Linksklick (oder nochmal die Taste) wirkt,
##   Rechtsklick oder [Esc] bricht ab. Manche Fähigkeit muss man halten (Reality Shift).
## main._unhandled_input fragt eingabe() vor allem anderen. Im Brakk-Modus und im Phantom-Angriff ist alles aus.
## Zeichnet unter die Figuren: Auswahlring, Reichweite, Laufziel mit Reichweitenvorschau, Zielhilfe.

const HINWEISE := 2            # so oft erklärt die Auswahl die Steuerung
const MARKE_SEK := 1.6         # Reichweitenvorschau am Laufziel kräftig so lange, danach blass bis zur Ankunft

var spiel: Node
var zielt := ""                # Taste im Zielmodus ("" = keiner)
var halte_taste := ""          # Taste, die gerade gehalten wird
var halte_t := 0.0             # seit so vielen Sekunden (echte Zeit)
var emblem_drueber := false    # Maus über dem Emblem (held_emblem.gd)
var _drueber := false
var _druck := false            # linke Taste auf freiem Boden gedrückt: Laufbefehl beim Loslassen
var _marke_seit := -100.0
var _hinweis_nr := 0
var _gezeichnet := false
var _zeichne_ab := 0


func held() -> Kommandant:
	var k: Kommandant = spiel.kommandant
	return k if k != null and is_instance_valid(k) and k.stufen != null else null


func aktiv() -> bool:
	return held() != null and spiel.ego == null and spiel.phantom_modus != "angriff" and spiel.phase != 2 \
		and spiel._schild_fuer == Karte.KEINE and not spiel._setze_basis and spiel._wurfziel_fuer.is_empty()


func gewaehlt() -> bool:
	return held() != null and spiel._auswahl == held()


func hebt_hervor() -> bool:
	return gewaehlt() or _drueber or emblem_drueber


# ------------------------------------------------------------ Eingabe

## true = das Ereignis ist erledigt.
func eingabe(event: InputEvent) -> bool:
	if not aktiv():
		zielt = ""
		halte_taste = ""
		_druck = false
		return false
	if event is InputEventKey:
		return _taste(event as InputEventKey)
	if event is InputEventMouseButton:
		return _maus(event as InputEventMouseButton)
	return false


func _taste(e: InputEventKey) -> bool:
	var t: String = {KEY_Q: "q", KEY_E: "e", KEY_R: "r"}.get(e.keycode, "")
	if t != "":
		if not e.pressed:
			lass_los(t)
		elif not e.echo:
			druecke(t)
		return true
	if not e.pressed or e.echo:
		return false
	if e.keycode == KEY_C and spiel._tastatur_frei():
		if gewaehlt():
			spiel.zeige_ort(held().position)
		else:
			waehle()
		return true
	if e.keycode == KEY_ESCAPE and (zielt != "" or halte_taste != ""):
		brich_ab()
		return true
	if e.keycode == KEY_ESCAPE and spiel._hud.held_menue.schliesse():
		return true
	return false


func _maus(e: InputEventMouseButton) -> bool:
	var k := held()
	if k.kit.wartet_auf_klick():
		return false   # PliPlop abstellen (main)
	if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed and zielt != "":
		brich_ab()
		return true
	if e.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not e.pressed:
		if _druck:
			_druck = false
			befehle_lauf(spiel.maus_welt())
			return true
		return false
	_druck = false
	if zielt != "":
		_wirke(zielt, spiel.maus_welt())
		return true
	if spiel.werkzeug != Karte.FREI:
		return false
	if ueber_held(e.position):
		if gewaehlt():
			oeffne_menue()
		else:
			waehle()
		return true
	if not gewaehlt() or k.gefallen:
		return false
	var maus: Vector2 = spiel.maus_welt()
	if _gebaeude(k.karte.haupt(k.karte.zelle_bei(maus))) or _truppe_bei(maus):
		return false
	_druck = true
	return true


func befehle_lauf(punkt: Vector2) -> void:
	var text := held().befehl_lauf(punkt)
	if text != "":
		spiel._kommandant_meldung(text)
		Ton.spiele(spiel, "ui-gesperrt")
		return
	_marke_seit = spiel._hud._jetzt() if spiel._hud != null else 0.0
	Ton.spiele(spiel, "ui-klick", -6.0)


## Feld mit einem Gebäude oder Ausbau? (reine Erdwälle sind Kletterziele)
func _gebaeude(z: Vector2i) -> bool:
	var karte := held().karte
	if spiel.hd != null:
		var unter: Vector2i = spiel.hd.bau_unter_maus()
		if unter != Karte.KEINE and karte.inhalt(unter) != Karte.WALL:
			return true
	return karte.ausbau.has(z) or not karte.inhalt(z) in [Karte.FREI, Karte.WALL]


func _truppe_bei(maus: Vector2) -> bool:
	for e in spiel.einheiten:
		if is_instance_valid(e) and not (e is Kommandant) and not e.in_batterie() and maus.distance_to(e.position + Vector2(0, -8)) < 14.0:
			return true
	return false


## Maus (Bildschirmpunkt) über der Figur? Großzügige Ellipse um den ganzen Körper, in 2D und HD-2D gleich.
func ueber_held(p: Vector2) -> bool:
	var k := held()
	if k == null or k.gefallen:
		return false
	var fuss: Vector2 = spiel.welt_zu_bild(k.position + Vector2(0, 22))
	var feld: float = absf(spiel.welt_zu_bild(k.position + Vector2(Werte.ZELLE, 22)).x - fuss.x)
	var d := (p - fuss + Vector2(0, feld * 0.55)) / Vector2(feld * 0.48, feld * 0.75)
	return d.length() <= 1.0


func waehle() -> void:
	var k := held()
	if k == null or k.gefallen:
		if k != null:
			spiel._kommandant_meldung(k.kit.gesperrt("n"))
		return
	spiel._waehle_aus(Vector2(-9999, -9999), Karte.KEINE)
	spiel.werkzeug = Karte.FREI
	spiel._auswahl = k
	k.ausgewaehlt = true
	Ton.spiele(spiel, "ui-klick", -4.0)
	if _hinweis_nr < HINWEISE:
		_hinweis_nr += 1
		spiel.melde(k.kit.steuer_text(), 7.0)


func oeffne_menue() -> void:
	if spiel._hud != null:
		spiel._hud.held_menue.umschalten()


# ------------------------------------------------------------ Fähigkeiten

func druecke(t: String) -> void:
	var k := held()
	if k == null:
		return
	if zielt == t:
		_wirke(t, spiel.maus_welt())
		return
	brich_ab()
	var grund := k.kit.gesperrt(t)
	if grund != "":
		spiel._kommandant_meldung(grund)
		Ton.spiele(spiel, "ui-gesperrt")
		return
	if k.kit.halten(t) > 0.0:
		halte_taste = t
		halte_t = 0.0
	elif k.kit.braucht_ziel(t).is_empty():
		_wirke(t, spiel.maus_welt())
	else:
		zielt = t
		spiel.werkzeug = Karte.FREI


func lass_los(t: String) -> void:
	if halte_taste == t:
		halte_taste = ""


func brich_ab() -> void:
	zielt = ""
	halte_taste = ""


func _wirke(t: String, punkt: Vector2) -> void:
	var k := held()
	var offen := zielt
	zielt = ""
	var text := k.kit.taste(t, punkt)
	spiel._kommandant_meldung(text)
	if offen != "" and text != "" and k.kit.gesperrt(t) == "":
		zielt = offen   # daneben geklickt (kein Turm, kein freies Feld): weiter zielen


func halte_anteil() -> float:
	return 0.0 if halte_taste == "" or held() == null else clampf(halte_t / maxf(0.01, held().kit.halten(halte_taste)), 0.0, 1.0)


func _process(delta: float) -> void:
	var k := held()
	if k == null or not aktiv():
		brich_ab()
		_drueber = false
		if _gezeichnet:
			queue_redraw()
		return
	if zielt != "" and k.kit.gesperrt(zielt) != "":
		brich_ab()
	if halte_taste != "":
		halte_t += delta / maxf(Engine.time_scale, 0.01)
		if k.kit.gesperrt(halte_taste) != "":
			brich_ab()
		elif halte_t >= k.kit.halten(halte_taste):
			var t := halte_taste
			halte_taste = ""
			_wirke(t, k.position)
	_drueber = spiel.werkzeug == Karte.FREI and zielt == "" and get_viewport().gui_get_hovered_control() == null and ueber_held(get_viewport().get_mouse_position())
	if (hebt_hervor() or zielt != "" or k.kit.wartet_auf_klick() or halte_taste != "" or k.marsch or _gezeichnet) and Time.get_ticks_msec() >= _zeichne_ab:
		_zeichne_ab = Time.get_ticks_msec() + 16   # höchstens 60-mal je Sekunde (Bodenschicht in HD-2D)
		queue_redraw()


# ------------------------------------------------------------ Bild

func _draw() -> void:
	_gezeichnet = false
	var k := held()
	if k == null or k.gefallen or not aktiv():
		return
	var farbe := Color(str(Werte.HELD_AURA[k.stufen.held]["farbe"])).lightened(0.25)
	var weite := k.reichweite_jetzt() * Werte.ZELLE
	if hebt_hervor() or zielt != "":
		_gezeichnet = true
		_kreis(k.position, weite, farbe, 0.8 if zielt == "" else 0.3, 0.07)
	if gewaehlt():
		var puls := sin(Time.get_ticks_msec() / 300.0)
		draw_set_transform(k.position + Vector2(0, 18 if not k.oben else 30), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 25.0 + puls, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 6.0)
		draw_arc(Vector2.ZERO, 25.0 + puls, 0.0, TAU, 32, farbe, 3.0)
		draw_set_transform(Vector2.ZERO)
	if _druck:
		_gezeichnet = true
		_laufziel(k, k.karte.mitte(k.karte.zelle_bei(spiel.maus_welt())), farbe, 0.5)
	elif k.marsch:
		_gezeichnet = true
		var alter: float = (spiel._hud._jetzt() if spiel._hud != null else 0.0) - _marke_seit
		var ort := k.anker if k.kletter_ziel == Karte.KEINE else k.karte.mitte(k.kletter_ziel)
		_laufziel(k, ort, farbe, 0.5 if alter < MARKE_SEK else 0.22)
	if zielt != "":
		_zielhilfe(k, farbe)
	if k.kit is FigurIrrtuermer and k.kit.wartet_auf_klick():   # PliPlop abstellen: Feld unter der Maus, rot = geht nicht
		_gezeichnet = true
		draw_arc(k.karte.mitte(k.kit.pp_wahl) + Vector2(0, 6), Werte.ZELLE * (0.6 + 0.05 * sin(Time.get_ticks_msec() / 150.0)), 0.0, TAU, 32, Color("f0c040"), 4.0)
		var z: Vector2i = k.karte.zelle_bei(spiel.maus_welt())
		var feld := Rect2(k.karte.mitte(z) - Vector2.ONE * Werte.ZELLE * 0.5, Vector2.ONE * Werte.ZELLE)
		var ton := farbe if (k.kit as FigurIrrtuermer).pp_grund(k.kit.pp_wahl, z) == "" else Color("ff6a5a")
		draw_rect(feld, Color(ton, 0.22))
		draw_rect(feld, Color(ton, 0.9), false, 2.0)
	if halte_taste != "":
		_gezeichnet = true
		draw_arc(k.position, 34.0, 0.0, TAU, 40, Color(0, 0, 0, 0.55), 8.0)
		draw_arc(k.position, 34.0, -PI / 2.0, -PI / 2.0 + TAU * halte_anteil(), 40, farbe, 6.0)


func _kreis(m: Vector2, r: float, farbe: Color, kante: float, flaeche: float) -> void:
	draw_circle(m, r, Color(farbe, flaeche))
	draw_arc(m, r, 0.0, TAU, 96, Color(0, 0, 0, kante * 0.5), 5.0)
	draw_arc(m, r, 0.0, TAU, 96, Color(farbe, kante), 3.0)


## Zielmarke am Laufziel mit der Reichweite, die er dort hätte (auf einem Erdwall mehr).
func _laufziel(k: Kommandant, ort: Vector2, farbe: Color, deckung: float) -> void:
	var z := k.karte.zelle_bei(ort)
	var hoch := k.klettert_auf(z)
	var r := (float(k.daten["reichweite"]) + (float(k.daten["wall_bonus"]) if hoch else 0.0) + k.karte.anhoehe_bonus(z)) * Werte.ZELLE
	_kreis(ort, r, farbe, deckung, 0.03)
	var t := Time.get_ticks_msec() / 1000.0
	var s := 13.0 + 3.0 * sin(t * 5.0)
	for i in 4:   # vier Winkel, die sich aufs Ziel zusammenziehen
		var d := Vector2(1, 0).rotated(PI / 4.0 + i * PI / 2.0) * s
		draw_line(ort + d, ort + d * 1.6, farbe, 4.0)
	draw_rect(Rect2(ort - Vector2(3, 3), Vector2(6, 6)), Color.WHITE)
	if hoch:
		draw_colored_polygon(PackedVector2Array([ort + Vector2(-8, -18), ort + Vector2(8, -18), ort + Vector2(0, -30)]), farbe)


func _zielhilfe(k: Kommandant, farbe: Color) -> void:
	_gezeichnet = true
	var z: Dictionary = k.kit.braucht_ziel(zielt)
	if z.is_empty():
		return
	var maus: Vector2 = spiel.maus_welt()
	var weite := float(z.get("weite", 0.0)) * Werte.ZELLE
	if weite > 0.0:
		_kreis(k.position, weite, Color.WHITE, 0.5, 0.04)
	match str(z["art"]):
		"linie":
			var ri := (maus - k.position).normalized()
			if ri == Vector2.ZERO:
				return
			var bis: Vector2 = k.kit.strahl_ende(ri) if k.kit.has_method("strahl_ende") else k.position + ri * weite
			draw_line(k.position, bis, Color(farbe, 0.25), float(z["breite"]) * Werte.ZELLE * 2.0)
			draw_line(k.position, bis, farbe, 2.0)
			draw_circle(bis, 5.0, farbe)
		"kreis":
			var m := maus if weite <= 0.0 else k.position + (maus - k.position).limit_length(weite)
			_kreis(m, float(z["radius"]) * Werte.ZELLE, farbe, 0.95, 0.22)
			draw_line(m - Vector2(8, 0), m + Vector2(8, 0), Color.WHITE, 2.0)
			draw_line(m - Vector2(0, 8), m + Vector2(0, 8), Color.WHITE, 2.0)
		"feld":
			var f := k.karte.zelle_bei(maus)
			_feld(k.karte.mitte(f), farbe if k.karte.in_karte(f) and k.karte.ist_begehbar(f) and f.x >= Werte.ZONE_SPALTEN else Color("ff5a6e"))
		"turm":
			var f := k.karte.haupt(k.karte.zelle_bei(maus))
			_feld(k.karte.mitte(f), farbe if k.karte.ausbau.get(f, Karte.FREI) == Karte.TURM and (weite <= 0.0 or k.position.distance_to(k.karte.mitte(f)) <= weite) else Color("ff5a6e"))


func _feld(m: Vector2, farbe: Color) -> void:
	var r := Rect2(m - Vector2.ONE * Werte.ZELLE / 2.0, Vector2.ONE * Werte.ZELLE)
	draw_rect(r, Color(farbe, 0.25))
	draw_rect(r, farbe, false, 3.0)
