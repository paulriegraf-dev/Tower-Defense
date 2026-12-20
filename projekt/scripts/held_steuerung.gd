class_name HeldSteuerung
extends Node2D
## Steuerung des Helden im Normalmodus. WASD gehört immer der Kamera; der Held läuft auf Klick.
##   Klick auf den Helden oder [C] = auswählen, nochmal [C] = Kamera zu ihm. Das Heldenmenü öffnet nur das Emblem.
##   Ausgewählt: Klick auf freien Boden = Laufbefehl (beim Loslassen), auf einen reinen Erdwall = hinlaufen und
##   hochklettern, auf ein Gebäude = Gebäude wählen. Linke Taste halten = führen: Er folgt der Maus, bis man loslässt.
##   Mit der Maus schwenkt dann die mittlere Taste (oder WASD) die Kamera. Am Handy führt erst ein ruhig gehaltener
##   Finger, sofortiges Wischen schwenkt weiter; vom Helden weg ziehen führt überall sofort.
##   [Q]/[E]/[R] auch ohne Auswahl. Gezielte Fähigkeiten: Taste → Zielmodus, Linksklick (oder nochmal die Taste) wirkt,
##   Rechtsklick oder [Esc] bricht ab. Manche Fähigkeit muss man halten (Reality Shift).
## main._unhandled_input fragt eingabe() vor allem anderen. Im Brakk-Modus und im Phantom-Angriff ist alles aus.
## Zeichnet unter die Figuren: Auswahlring, Reichweite, Klickmarke am Laufziel, Zielhilfe.

const HINWEISE := 2            # so oft erklärt die Auswahl die Steuerung
const MARKE_SEK := 0.6         # so lange antwortet der Boden auf einen Laufbefehl (echte Zeit)
const FUEHREN_MS := 220        # so lange gehalten = führen statt klicken
const FUEHREN_WEG := 6.0       # so weit gezogen (Bildpunkte) = führen; dieselbe Grenze wie das Schwenken der Kamera
const FUEHREN_TAKT := 150      # ms zwischen zwei Befehlen beim Führen (jeder steht im Protokoll) …
const FUEHREN_SCHRITT := 0.35  # … und nur, wenn die Maus so viele Felder weiter ist
const MARKE_FARBE := Color("7dff8a")   # Grün wie in jedem Strategiespiel: „Befehl verstanden“

var spiel: Node
var zielt := ""                # Taste im Zielmodus ("" = keiner)
var halte_taste := ""          # Taste, die gerade gehalten wird
var halte_t := 0.0             # seit so vielen Sekunden (echte Zeit)
var emblem_drueber := false    # Maus über dem Emblem (held_emblem.gd)
var _drueber := false
var _druck := false            # linke Taste auf freiem Boden gedrückt: Laufbefehl beim Loslassen
var _vom_held := false         # … oder auf dem Helden: führt, sobald man wegzieht
var _druck_ab := 0             # seit wann (ms)
var _druck_ort := Vector2.ZERO
var _finger := false           # Druck kam vom Touchscreen
var _fuehrt := false
var _fuehr_ab := 0
var _fuehr_ziel := Vector2.INF
var _marke_ab := -100000        # Zeitpunkt des letzten Laufbefehls (ms)
var _marke_ort := Vector2.ZERO
var _marke_art := ""           # "" = Boden, "hoch" = Erdwall, "nein" = geht nicht
var _hell: Sprite2D = null     # Figur, die unter der Maus aufleuchtet
var _hinweis_nr := 0
var _gezeichnet := false
var _zeichne_ab := 0


func held() -> Kommandant:
	var k: Kommandant = spiel.kommandant
	return k if k != null and is_instance_valid(k) and k.stufen != null else null


func aktiv() -> bool:
	return held() != null and spiel.ego == null and spiel.phantom_modus != "angriff" and spiel.phase != 2 \
		and spiel._schild_fuer == Karte.KEINE and not spiel.turm_stufe4.zaun.an() and not spiel._setze_basis and spiel._wurfziel_fuer.is_empty()


func gewaehlt() -> bool:
	return held() != null and spiel._auswahl == held()


func hebt_hervor() -> bool:
	return gewaehlt() or _drueber or emblem_drueber


## Gehört die gedrückte linke Taste dem Helden? Dann schwenkt die Kamera nicht (kamera_2d.gd, hd_ansicht.gd).
func haelt_maus() -> bool:
	return _fuehrt or _vom_held or (_druck and not _finger)


# ------------------------------------------------------------ Eingabe

## true = das Ereignis ist erledigt.
func eingabe(event: InputEvent) -> bool:
	if not aktiv():
		zielt = ""
		halte_taste = ""
		_lass_maus()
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
	if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed and gewaehlt():
		waehle_ab()   # der Klick wirkt weiter: auf einem Gebäude Abriss, auf freiem Feld nichts (main)
	if e.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not e.pressed:
		var klick := _druck and not _fuehrt
		var war := klick or _fuehrt or _vom_held
		if _fuehrt:
			_fuehre(true)
		_lass_maus()
		if klick:
			befehle_lauf(spiel.maus_welt())
		return war
	_lass_maus()
	_druck_ab = Time.get_ticks_msec()
	_druck_ort = e.position
	_finger = e.device == InputEvent.DEVICE_ID_EMULATION
	if zielt != "":
		_wirke(zielt, spiel.maus_welt())
		return true
	if spiel.werkzeug != Karte.FREI:
		return false
	if ueber_held(e.position):
		if not gewaehlt():
			waehle()
		_vom_held = gewaehlt()
		return true
	if not gewaehlt() or k.gefallen:
		return false
	var maus: Vector2 = spiel.maus_welt()
	if _gebaeude(k.karte.haupt(k.karte.zelle_bei(maus))) or _truppe_bei(maus):
		return false
	_druck = true
	return true


func _lass_maus() -> void:
	_druck = false
	_vom_held = false
	_fuehrt = false
	_fuehr_ziel = Vector2.INF


## Je Bild, solange die linke Taste gedrückt ist: Wird aus dem Klick ein Führen?
func _halte_maus() -> void:
	if not _druck and not _vom_held:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not gewaehlt() or held().gefallen:
		_lass_maus()   # über einer Tafel oder außerhalb des Fensters losgelassen
		return
	if not _fuehrt:
		var gezogen := get_viewport().get_mouse_position().distance_to(_druck_ort) > FUEHREN_WEG
		if _druck and _finger and gezogen:
			_lass_maus()   # gewischt: gehört der Kamera
			return
		_fuehrt = gezogen if _vom_held else (gezogen or Time.get_ticks_msec() - _druck_ab >= FUEHREN_MS)
	if _fuehrt:
		_fuehre(false)


## Laufbefehl zur Maus. Unterwegs klettert er nicht und unerreichbare Stellen bleiben still; erst beim Loslassen gilt
## auch ein Erdwall.
func _fuehre(zuletzt: bool) -> void:
	var k := held()
	var punkt: Vector2 = spiel.maus_welt()
	if not zuletzt and (Time.get_ticks_msec() < _fuehr_ab or k.klettert_auf(k.karte.zelle_bei(punkt))):
		return
	if punkt.distance_to(_fuehr_ziel) < FUEHREN_SCHRITT * Werte.ZELLE:
		return
	_fuehr_ab = Time.get_ticks_msec() + FUEHREN_TAKT
	_fuehr_ziel = punkt
	k.befehl_lauf(punkt)


func befehle_lauf(punkt: Vector2) -> void:
	var k := held()
	var text := k.befehl_lauf(punkt)
	_marke_ab = Time.get_ticks_msec()
	_marke_art = "nein" if text != "" else ("hoch" if k.kletter_ziel != Karte.KEINE else "")
	_marke_ort = k.karte.mitte(k.kletter_ziel) if _marke_art == "hoch" else (punkt if text != "" else k.anker)
	if text != "":
		spiel._kommandant_meldung(text)
		Ton.spiele(spiel, "ui-gesperrt")
		return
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


## Maus (Bildschirmpunkt) über der Figur? Ellipse um den ganzen Körper, in 2D und HD-2D gleich. Solange er nicht gewählt
## ist, zählt auch ein breiter Hof samt Füßen – außer dort steht ein Gebäude oder eine Truppe. Ist er gewählt, bleibt der
## Boden dicht neben ihm frei für kurze Laufwege.
func ueber_held(p: Vector2) -> bool:
	var k := held()
	if k == null or k.gefallen:
		return false
	var fuss: Vector2 = spiel.welt_zu_bild(k.position + Vector2(0, 22))
	var feld: float = absf(spiel.welt_zu_bild(k.position + Vector2(Werte.ZELLE, 22)).x - fuss.x)
	var d := p - fuss + Vector2(0, feld * 0.55)
	if (d / Vector2(feld * 0.48, feld * 0.75)).length() <= 1.0:
		return true
	if gewaehlt() or ((d - Vector2(0, feld * 0.1)) / Vector2(feld * 0.9, feld * 1.05)).length() > 1.0:
		return false
	var maus: Vector2 = spiel.maus_welt()
	return not _gebaeude(k.karte.haupt(k.karte.zelle_bei(maus))) and not _truppe_bei(maus)


## Held abwählen (Rechtsklick aufs Feld, Tipp aufs Emblem); das Heldenmenü geht mit zu.
func waehle_ab() -> void:
	spiel._hud.held_menue.schliesse()
	spiel._waehle_aus(Vector2(-9999, -9999), Karte.KEINE)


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
		_lass_maus()
		_drueber = false
		_leuchte(null)
		if _gezeichnet:
			queue_redraw()
		return
	_halte_maus()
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
	_leuchte(k._sprite if (_drueber or emblem_drueber) and not k.gefallen else null)
	if (hebt_hervor() or _marke_anteil() < 1.0 or zielt != "" or k.kit.wartet_auf_klick() or halte_taste != "" or _gezeichnet) and Time.get_ticks_msec() >= _zeichne_ab:
		_zeichne_ab = Time.get_ticks_msec() + 16   # höchstens 60-mal je Sekunde (Bodenschicht in HD-2D)
		queue_redraw()


## Die Figur unter der Maus wird heller (self_modulate, damit Treffer- und Statusfarben bleiben).
func _leuchte(s: Sprite2D) -> void:
	if s == _hell:
		return
	if _hell != null and is_instance_valid(_hell):
		_hell.self_modulate = Color.WHITE
	_hell = s
	if s != null:
		s.self_modulate = Color(1.35, 1.35, 1.35)


func _marke_anteil() -> float:
	return (Time.get_ticks_msec() - _marke_ab) / (MARKE_SEK * 1000.0)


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
	if gewaehlt() or _drueber:
		var puls := sin(Time.get_ticks_msec() / 300.0)
		draw_set_transform(k.position + Vector2(0, 18 if not k.oben else 30), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 25.0 + puls, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 6.0)
		draw_arc(Vector2.ZERO, 25.0 + puls, 0.0, TAU, 32, Color(farbe, 1.0 if gewaehlt() else 0.6), 3.0)
		draw_set_transform(Vector2.ZERO)
	var anteil := _marke_anteil()
	if anteil < 1.0:
		_gezeichnet = true
		_klickmarke(anteil)
	if _fuehrt and k.marsch:   # geführt: ein ruhiger Ring am Ziel statt vieler Klickmarken
		draw_set_transform(k.anker, 0.0, Vector2(1.0, 0.62 if spiel.hd == null else 1.0))
		draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 32, Color(0, 0, 0, 0.45), 5.0)
		draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 32, MARKE_FARBE, 2.5)
		draw_circle(Vector2.ZERO, 3.0, MARKE_FARBE)
		draw_set_transform(Vector2.ZERO)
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


## Antwort des Bodens auf einen Laufbefehl, einmal und kurz: heller Blitz am Klickpunkt, ein Ring läuft nach außen, vier
## Pfeile stoßen nach innen. Auf einem Erdwall zeigt ein Pfeil nach oben, rot mit Kreuz heißt „geht nicht“.
func _klickmarke(a: float) -> void:
	var geht := _marke_art != "nein"
	var farbe := (MARKE_FARBE if geht else Color("ff5a6e"))
	var weg := 1.0 - smoothstep(0.55, 1.0, a)
	var auf := 1.0 - pow(1.0 - a, 3.0)   # schnell los, weich aus
	draw_set_transform(_marke_ort, 0.0, Vector2(1.0, 0.62 if spiel.hd == null else 1.0))   # HD-2D staucht selbst
	draw_circle(Vector2.ZERO, 15.0 * (1.0 - auf * 0.6), Color(farbe, 0.5 * (1.0 - a)))
	var r := lerpf(6.0, 27.0, auf)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0, 0, 0, 0.45 * weg), 6.0 * (1.0 - a) + 2.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(farbe, weg), 4.0 * (1.0 - a) + 1.0)
	if geht:
		var zu := 1.0 - pow(1.0 - minf(a * 1.7, 1.0), 2.0)
		for i in 4:
			var d := Vector2.RIGHT.rotated(PI / 4.0 + i * PI / 2.0)
			var spitze := d * lerpf(26.0, 6.0, zu)
			var quer := d.orthogonal() * 7.0
			var pfeil := PackedVector2Array([spitze, spitze + d * 15.0 + quer, spitze + d * 10.0, spitze + d * 15.0 - quer])
			var rand := PackedVector2Array([spitze - d * 3.0, spitze + d * 18.0 + quer * 1.5, spitze + d * 18.0 - quer * 1.5])
			draw_colored_polygon(rand, Color(0, 0, 0, 0.4 * weg))
			draw_colored_polygon(pfeil, Color(farbe.lightened(0.45 * (1.0 - a)), weg))
	else:
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			draw_line(-d * 8.0, d * 8.0, Color(0, 0, 0, 0.5 * weg), 8.0)
			draw_line(-d * 8.0, d * 8.0, Color(farbe, weg), 4.0)
	draw_set_transform(Vector2.ZERO)
	if _marke_art == "hoch":
		var o := _marke_ort + Vector2(0, -22.0 - 12.0 * auf)
		draw_colored_polygon(PackedVector2Array([o + Vector2(-12, 3), o + Vector2(12, 3), o + Vector2(0, -15)]), Color(0, 0, 0, 0.45 * weg))
		draw_colored_polygon(PackedVector2Array([o + Vector2(-8, 0), o + Vector2(8, 0), o + Vector2(0, -11)]), Color(farbe, weg))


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
