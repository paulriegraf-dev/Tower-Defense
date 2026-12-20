class_name Lexikon
extends Control
## Übersicht [I] (16.11.2026, neuer Stil nach dem Vorbild von Bloons TD 6): Kartenraster links, Reiter unten
## (Gegner, Truppen, Bauten, Regeln), rechts die Tafel zur gewählten Karte mit laufender Figur. Truppen, Türme und
## Batterie haben einen anklickbaren Ausbaupfad: jede Stufe zeigt, wie die Einheit dann aussieht, was sie bewirkt,
## was sie kostet, Stärken (grün) und Schwächen (rot). Zahlen kommen aus werte.gd und stimmen deshalb immer.
## Gezeichnet im UI-Raster (640×360, zweifach skaliert) mit ui_stil.gd. Alte Fassung: _vor_uebersicht/lexikon.gd.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const HeldStil := preload("res://scripts/ui/held_stil.gd")
## oben zwei große Reiter „Normalmodus“ und „Brakk-Mode“ mit eigener Leuchtfarbe, unten ihre
## Unterreiter. Geöffnet wird der Modus der laufenden Partie. Je Unterreiter eine Liste in _daten (gleiche Reihenfolge).
const REITER := ["Gegner", "Truppen", "Bauten", "Regeln", "Anführer", "Brakk", "Irrtürmer", "Sonde 7", "Ringe", "Paul"]
const MODI := [[0, 1, 2, 3, 4], [5, 6, 7, 9, 8]]
const MODUS_NAME := ["Normalmodus", "Brakk-Modus"]
const MODUS_FARBE := [Color("7fe0ff"), Color("ff9a3d")]
const MODUS_R := [Rect2(122, 11, 92, 20), Rect2(218, 11, 92, 20)]   # Platz für den Titel in der Holo-Schrift
const RAHMEN_R := Rect2(8, 8, 624, 344)
const GITTER := Rect2(14, 36, 312, 282)
const SPALTEN := 4
const TAFEL_R := Rect2(332, 36, 294, 310)
const SCHLIESSEN := Rect2(604, 13, 20, 17)
const GUT := Color("8dff8a")
const SCHLECHT := Color("ff8a7a")
## Tafel im Holo-Stil – Sockel mit doppelt großer Figur, Ausbaupfad als Baum, Scroll-Regler rechts
const SOCKEL := Vector2(92, 92)
const BAUM_Y := 104.0          # der Baum beginnt unter Sockel und Werten
const LIN := 26.0              # Knoten einer geraden Stufe (Grund, St. 1 …)
const STAPEL := 20.0           # Knoten einer Wahl (untereinander, Name rechts)
const STAPEL_SCHRITT := 24.0
const FALTE := 15.0            # Höhe einer Überschrift, wenn der Text gefaltet ist
const WAHL := 22.0             # Feld einer Symbolreihe im Text
const GRIFF := ["..#####..", ".#+++++#.", "#+*****+#", ".#+++++#.", "..#####.."]   # Sechseck wie beim Zoomregler

var _reiter := 0
var _wahl: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]   # zehn Unterreiter
var _modus := 0                # 0 = Normalmodus, 1 = Brakk-Mode
var _letzter := [0, 5]         # zuletzt gewählter Unterreiter je Modus
var _knoten := {}             # Name des Eintrags -> gewählter Knoten im Ausbaupfad
var _maus := Vector2(-100, -100)
var _zeit := 0.0
var _daten: Array = []        # je Reiter eine Liste von Einträgen
var _bilder := {}
var _textfeld: Textfeld
var _scroll := 0.0
var _gitter_y := 0.0              # Kartenraster mit Abschnitten (Karten mit „teil“): gerollte Höhe
var _text_hoehe := 0.0
var _wahl2 := {}               # Name des Eintrags -> zuletzt gewählte Stufe-2-Karte (färbt die Stufe 3)
var _mg_weg: Array = ["takt", "streuung"]   # MG-Stellung: gewählte Richtungen auf Stufe 1 und 2
var _auf := {}                 # Eintrag/Knoten -> offener Abschnitt, wenn der Text gefaltet ist
var _bildwahl := {}            # Eintrag/Überschrift -> gewähltes Symbol einer Symbolreihe
var _textknoepfe: Array = []   # [Rect2 im Textfeld, Ziel-Dictionary, Schlüssel, Wert]
var _scroll_zieht := false     # Griff des Scroll-Reglers wird gezogen
var _gitter_zieht := false     # Rollbalken rechts am Raster wird gezogen


## Textbereich der Tafel: schneidet ab, das Mausrad scrollt.
class Textfeld extends Control:
	var malen: Callable
	func _draw() -> void:
		if malen.is_valid():
			Stil.mindest = Stil.lesbar(0)
			malen.call(self)
			Stil.mindest = 0


func _ready() -> void:
	size = Vector2(640, 360)
	scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	Bildflaeche.mittig(self)   # aspect expand: Tafelfläche mittig
	mouse_filter = Control.MOUSE_FILTER_STOP   # solange die Übersicht offen ist, wird nicht versehentlich gebaut
	process_mode = Node.PROCESS_MODE_ALWAYS   # läuft weiter, während das Spiel steht
	visible = false
	visibility_changed.connect(_sichtbar_geaendert)
	_textfeld = Textfeld.new()
	_textfeld.clip_contents = true
	_textfeld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_textfeld.malen = _male_text
	add_child(_textfeld)
	_baue_daten()


func umschalten() -> void:
	visible = not visible
	queue_redraw()


## Solange die Übersicht offen ist, steht die Zeit (alle Modi, auch der Bauzeit-Countdown).
var _pausiert_von_mir := false

func _sichtbar_geaendert() -> void:
	Ton.spiele(self, "ui-fenster-auf" if visible else "ui-fenster-zu")
	if not visible:
		TafelKlick.zu()
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # Ego-Sicht: Maus frei, solange die Übersicht offen ist (danach fängt die Ego-Sicht sie wieder)
		# neu aufbauen (Freischaltungen) und den Modus der laufenden Partie öffnen
		_baue_daten()
		var sp := get_tree().current_scene
		_waehle_modus(1 if sp != null and bool(sp.get("brakk_modus")) else 0)
	if visible and get_tree().current_scene != null and get_tree().current_scene.get("_zoom_grund") != null:
		get_tree().current_scene._zoom_grund.visible = false   # der Zoomregler liegt sonst über der Übersicht (main blendet ihn danach wieder ein)
	if visible and not get_tree().paused:
		get_tree().paused = true
		_pausiert_von_mir = true
	elif not visible and _pausiert_von_mir:
		_pausiert_von_mir = false
		get_tree().paused = false


func _process(delta: float) -> void:
	if visible:
		_zeit += delta
		var r := _text_recht()
		_textfeld.position = r.position
		_textfeld.size = r.size
		queue_redraw()
		_textfeld.queue_redraw()


# ------------------------------------------------------------------ Eingabe

## Esc, [I] und Rechtsklick schließen die Übersicht. Hier statt in main.gd, weil das Spiel steht, solange
## sie offen ist (main bekommt dann keine Tasten), und weil in der Ego-Sicht die Maus gefangen ist.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var zu := false
	if event is InputEventKey and event.pressed and not event.echo:
		zu = (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_I]
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		zu = TafelKlick.beim_loslassen(event) != null
		get_viewport().set_input_as_handled()
	if zu:
		visible = false
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var tipp := TafelKlick.beim_loslassen(event) as InputEventMouseButton
		if tipp != null and SCHLIESSEN.has_point(tipp.position):
			visible = false
			return
	if event is InputEventMouseMotion:
		_maus = event.position
		## Ziehen mit gedrückter Taste scrollt den Text – am Handy (Finger) und Touchpad ohne Mausrad.
		var mm := event as InputEventMouseMotion
		if _gitter_zieht and mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_gitter_nach(mm.position.y)   # Rollbalken des Rasters
		elif _scroll_zieht and mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_scroll_nach(mm.position.y)   # Griff des Scroll-Reglers
		elif mm.button_mask & MOUSE_BUTTON_MASK_LEFT and TAFEL_R.has_point(mm.position):
			_scroll -= mm.relative.y
		elif mm.button_mask & MOUSE_BUTTON_MASK_LEFT and GITTER.has_point(mm.position) and _gitter_balken().has_area():
			_gitter_y = clampf(_gitter_y - mm.relative.y, 0.0, float(_lage()["hoehe"]) - GITTER.size.y)   # Finger zieht das Raster
			queue_redraw()
	elif event is InputEventMouseButton and not event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_scroll_zieht = false
		_gitter_zieht = false
	elif event is InputEventMouseButton and event.pressed:
		var p: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_LEFT and _gitter_balken().has_point(p):
			_gitter_zieht = true   # Klick in den Rollbalken springt hin, Ziehen folgt
			_gitter_nach(p.y)
			return
		if event.button_index == MOUSE_BUTTON_LEFT and _text_hoehe > _textfeld.size.y + 1.0 and _regler_recht().grow(3.0).has_point(p):
			_scroll_zieht = true   # Klick auf die Schiene springt hin, Ziehen folgt
			_scroll_nach(p.y)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if TAFEL_R.has_point(p):
				_scroll += 14.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -14.0
			elif GITTER.has_point(p) and _mit_teilen():
				_gitter_rolle(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			return
		if event.button_index != MOUSE_BUTTON_LEFT or SCHLIESSEN.has_point(p):
			return
		for m in 2:
			if (MODUS_R[m] as Rect2).has_point(p):
				_waehle_modus(m)
				Ton.spiele(self, "reiter")
				return
		for i: int in MODI[_modus]:
			if _reiter_recht(i).has_point(p):
				_reiter = i
				_letzter[_modus] = i
				Ton.spiele(self, "reiter")
				_scroll = 0.0
				_gitter_y = 0.0
				return
		var liste: Array = _daten[_reiter]
		for i in liste.size():
			if _karten_recht(i).has_point(p) and GITTER.has_point(p) and _karte_sichtbar(i):
				_wahl[_reiter] = i
				Ton.klick(self)
				_scroll = 0.0
				return
		for t: Array in _textknoepfe:
			if _textfeld.get_rect().has_point(p) and (t[0] as Rect2).has_point(p - _textfeld.position):
				if is_same(t[1], _auf):   # Überschrift: nur diesen Abschnitt auf- oder zuklappen
					var offen := _offen(t[2])
					if offen.has(t[3]):
						offen.erase(t[3])
					else:
						offen[t[3]] = true
					_auf[t[2]] = offen
				else:
					(t[1] as Dictionary)[t[2]] = t[3]
				Ton.klick(self)
				return
		var e: Dictionary = liste[_wahl[_reiter]]
		if not e.has("pfad"):
			return
		var rechtecke: Array = _baum(e)["rechtecke"]
		for i in rechtecke.size():
			if (rechtecke[i] as Rect2).grow(2.0).has_point(p):
				_knoten[_kennung(e)] = i
				var k: Dictionary = e["pfad"][i]
				if str(k.get("gruppe", "")) == "s2":
					_wahl2[_kennung(e)] = str(k["id"])   # färbt die Stufe-3-Karten in ihrer Kennfarbe
				if str(k.get("gruppe", "")) in ["mg1", "mg2"]:   # MG-Stellung: Bilder und Sonderformen folgen den zwei Richtungen
					_mg_weg[int(str(k["gruppe"]).right(1)) - 1] = str(k["id"])
					e["pfad"] = _mg_karte()["pfad"]
				Ton.klick(self)
				_scroll = 0.0
				return


# ------------------------------------------------------------------ Lage

func _karten_recht(i: int) -> Rect2:
	if _mit_teilen():
		var r: Rect2 = (_lage()["karten"] as Array)[i]
		return Rect2(r.position - Vector2(0.0, _gitter_y), r.size)
	var n := (_daten[_reiter] as Array).size()
	var reihen := maxi(4, ceili(n / float(SPALTEN)))
	var w := floorf((GITTER.size.x - 4.0 * (SPALTEN - 1)) / SPALTEN)
	var h := floorf((GITTER.size.y - 4.0 * (reihen - 1)) / reihen)
	return Rect2(GITTER.position + Vector2((i % SPALTEN) * (w + 4.0), int(i / float(SPALTEN)) * (h + 4.0)), Vector2(w, h))


## Karten mit „teil“ (Pauls Übersicht): Abschnitte mit Überschrift, jeder beginnt eine neue Zeile.
const TEIL_H := 14.0


func _mit_teilen() -> bool:
	var liste: Array = _daten[_reiter] if _daten.size() > _reiter else []
	return not liste.is_empty() and (liste[0] as Dictionary).has("teil")


## Lage im Raster mit Abschnitten, ungerollt: Kartenrechtecke, Überschriften [y, Text], Haltepunkte fürs Rollen
## (Oberkante jeder Abschnittsüberschrift und jeder Zeile), Gesamthöhe. Karten so groß wie im Raster mit vier Zeilen.
func _lage() -> Dictionary:
	var liste: Array = _daten[_reiter]
	var w := floorf((GITTER.size.x - 4.0 * (SPALTEN - 1)) / SPALTEN)
	var h := floorf((GITTER.size.y - 4.0 * 3.0) / 4.0)
	var karten: Array = []
	var titel: Array = []
	var halte: Array = []
	var y := GITTER.position.y
	var teil := ""
	var spalte := 0
	for e: Dictionary in liste:
		if str(e.get("teil", "")) != teil:
			if spalte > 0:
				y += h + 4.0
			teil = str(e.get("teil", ""))
			halte.append(y)
			titel.append([y, teil])
			y += TEIL_H
			spalte = 0
		elif spalte == SPALTEN:
			y += h + 4.0
			spalte = 0
		if spalte == 0 and halte[-1] != y - TEIL_H:
			halte.append(y)
		karten.append(Rect2(GITTER.position.x + spalte * (w + 4.0), y, w, h))
		spalte += 1
	var hoehe := y + h - GITTER.position.y
	return {"karten": karten, "titel": titel, "halte": halte, "hoehe": hoehe}


func _karte_sichtbar(i: int) -> bool:
	return not _mit_teilen() or GITTER.grow(1.0).encloses(_karten_recht(i))


## Mausrad über dem Raster: zum nächsten Haltepunkt (Überschrift oder Zeile), höchstens bis die letzte Zeile unten steht.
func _gitter_rolle(richtung: int) -> void:
	var l := _lage()
	var halte: Array = l["halte"]
	var max_y := maxf(0.0, float(l["hoehe"]) - GITTER.size.y)
	var jetzt := _gitter_y + GITTER.position.y
	var ziel := _gitter_y
	if richtung > 0:
		for y: float in halte:
			if y > jetzt + 0.5:
				ziel = y - GITTER.position.y
				break
	else:
		for k in range(halte.size() - 1, -1, -1):
			if float(halte[k]) < jetzt - 0.5:
				ziel = float(halte[k]) - GITTER.position.y
				break
	_gitter_y = clampf(ziel, 0.0, max_y)
	queue_redraw()


## Rollbalken rechts am Raster (zum Greifen etwas breiter als gezeichnet); leer, wenn alles passt.
func _gitter_balken() -> Rect2:
	if not _mit_teilen() or float(_lage()["hoehe"]) <= GITTER.size.y:
		return Rect2()
	return Rect2(GITTER.end.x - 7.0, GITTER.position.y, 9.0, GITTER.size.y)


## Raster so rollen, dass der Balken mittig auf `y` liegt.
func _gitter_nach(y: float) -> void:
	var hoehe := float(_lage()["hoehe"])
	var bh := GITTER.size.y * GITTER.size.y / hoehe
	var anteil := clampf((y - GITTER.position.y - bh / 2.0) / maxf(1.0, GITTER.size.y - bh), 0.0, 1.0)
	_gitter_y = roundf(anteil * (hoehe - GITTER.size.y))
	queue_redraw()


## Überschriften der Abschnitte und ein Rollbalken rechts am Raster.
func _zeichne_teile() -> void:
	var l := _lage()
	for t: Array in l["titel"]:
		var y := float(t[0]) - _gitter_y
		if y < GITTER.position.y - 1.0 or y + TEIL_H > GITTER.end.y:
			continue
		Stil.schreibe(self, Vector2(GITTER.position.x + 2.0, y + 9.0), str(t[1]).to_upper(), Stil.KLEIN, Stil.GOLD)
		var tx := GITTER.position.x + 8.0 + Stil.breite(str(t[1]).to_upper(), Stil.KLEIN)
		draw_rect(Rect2(tx, y + 6.0, GITTER.end.x - tx - 6.0, 1.0), Color(Stil.GOLD, 0.35))
	var hoehe := float(l["hoehe"])
	if hoehe > GITTER.size.y:
		var bh := GITTER.size.y * GITTER.size.y / hoehe
		var by := GITTER.position.y + (GITTER.size.y - bh) * _gitter_y / (hoehe - GITTER.size.y)
		var an := _gitter_zieht or _gitter_balken().has_point(_maus)
		var bw := 3.0 if an else 2.0
		draw_rect(Rect2(GITTER.end.x - bw, GITTER.position.y, bw, GITTER.size.y), Color(Stil.HOLO_TEXT, 0.25 if an else 0.15))
		draw_rect(Rect2(GITTER.end.x - bw, by, bw, bh), Color.WHITE if an else Color(Stil.HOLO_TEXT, 0.6))


## Unterreiter unten – nur die des gewählten Modus, gleichmäßig auf die Breite des Rasters verteilt.
func _reiter_recht(i: int) -> Rect2:
	var liste: Array = MODI[_modus]
	var n := liste.size()
	var w := floorf((GITTER.size.x - 4.0 * float(n - 1)) / float(n))
	return Rect2(GITTER.position.x + float(liste.find(i)) * (w + 4.0), 324.0, w, 20.0)


## Modus wechseln – der zuletzt gewählte Unterreiter dieses Modus.
func _waehle_modus(m: int) -> void:
	_modus = m
	_reiter = int(_letzter[m])
	_scroll = 0.0
	_gitter_y = 0.0


## Ausbaupfad als Baum. Gerade Stufen (Grund, St. 1 …) stehen je in einer eigenen Spalte, Wahlen
## (Knoten mit „gruppe“ bzw. „zweig“) untereinander in einer Spalte mit dem Namen rechts daneben – bei Stufen v2 also
## Grund → St. 1 → vier Stufe-2-Karten → vier Stufe-3-Karten. Ergebnis: Rechtecke je Knoten, Spalten, Namensbreite je
## Spalte, Oberkante und Unterkante des Baums.
func _baum(e: Dictionary) -> Dictionary:
	var pfad: Array = e.get("pfad", [])
	var spalten: Array = []
	var art_vorher := ""
	for i in pfad.size():
		var k: Dictionary = pfad[i]
		var art := str(k.get("gruppe", "zweig" if k.get("zweig", false) else ""))
		if art != "" and art == art_vorher:
			(spalten[-1] as Array).append(i)
		else:
			spalten.append([i])
		art_vorher = art
	var zeilen := 1
	for s: Array in spalten:
		zeilen = maxi(zeilen, s.size())
	var top := TAFEL_R.position.y + BAUM_Y + 12.0
	var bau := _bau_kachel(pfad)   # Bauten: so groß, dass jedes Bild ganz hineinpasst
	var lin := maxf(LIN, bau)
	var stapel := bau if bau > 0.0 else (STAPEL if zeilen > 2 else LIN)   # bis zu zwei Wahlen: so groß wie die geraden Stufen
	var luecke := 2.0 if stapel > LIN else 4.0
	var schritt := stapel + luecke
	var hoehe := lin + 10.0 if zeilen == 1 else zeilen * schritt - luecke
	var mitte := roundf(top + (lin / 2.0 if zeilen == 1 else hoehe / 2.0))
	# drei Wahlen nebeneinander (Formtürme, MG-Stellung): neben den Kacheln ist kein Platz, die Namen stehen darunter
	var gestapelt := spalten.filter(func(s: Array) -> bool: return _gestapelt(pfad, s) and not str(pfad[s[0]].get("gruppe", "")).begins_with("bp"))
	if gestapelt.size() >= 3:
		return _baum_namen_unten(spalten, zeilen, top, lin, stapel)
	# Namensbreiten der gestapelten Spalten; passt es nicht, werden die Namen gekürzt
	var breiten: Array = []
	var fest := 0.0
	var frei_spalten := 0
	for s: Array in spalten:
		if _gestapelt(pfad, s):
			var lw := 0.0
			for i: int in s:
				lw = maxf(lw, Stil.breite(str(pfad[i]["kurz"]), Stil.lesbar(Stil.KLEIN)))
			breiten.append(ceilf(lw))
			fest += stapel + 4.0 + 12.0
			frei_spalten += 1
		else:
			breiten.append(0.0)
			fest += lin + 12.0
	var platz := TAFEL_R.size.x - 20.0 - 12.0 - fest + 12.0
	var summe := 0.0
	for b: float in breiten:
		summe += b
	if summe > platz and frei_spalten > 0:
		for j in breiten.size():
			breiten[j] = floorf(float(breiten[j]) * platz / summe)
	var rechtecke: Array = []
	rechtecke.resize(pfad.size())
	var x := TAFEL_R.position.x + 10.0
	for j in spalten.size():
		var s: Array = spalten[j]
		if _gestapelt(pfad, s):
			var h := s.size() * schritt - luecke
			var y0 := roundf(mitte - h / 2.0)
			for n in s.size():
				rechtecke[s[n]] = Rect2(x, y0 + n * schritt, stapel, stapel)
			x += stapel + 4.0 + float(breiten[j]) + 12.0
		else:
			rechtecke[s[0]] = Rect2(x, mitte - lin / 2.0, lin, lin)
			x += lin + 12.0
	return {"rechtecke": rechtecke, "spalten": spalten, "breiten": breiten, "top": top, "unten": top + hoehe, "namen_unten": false}


const NAME_UNTEN := 11.0   # Platz für den Namen unter einer Kachel

## Ausbaubaum mit gleich breiten Spalten; jeder Name steht mittig unter seiner Kachel.
func _baum_namen_unten(spalten: Array, zeilen: int, top: float, lin: float, stapel: float) -> Dictionary:
	var breite := floorf((TAFEL_R.size.x - 32.0) / spalten.size())
	var schritt := stapel + NAME_UNTEN + 2.0
	var hoehe := zeilen * schritt - 2.0
	var rechtecke := {}
	var breiten: Array = []
	for j in spalten.size():
		var s: Array = spalten[j]
		var kante := stapel if s.size() > 1 else lin
		var x := TAFEL_R.position.x + 10.0 + roundf(breite * j + (breite - kante) / 2.0)
		var y0 := roundf(top + (hoehe - (s.size() * schritt - 2.0)) / 2.0)
		for n in s.size():
			rechtecke[s[n]] = Rect2(x, y0 + n * schritt, kante, kante)
		breiten.append(breite - 2.0)
	var liste: Array = []
	for i in rechtecke.size():
		liste.append(rechtecke[i])
	return {"rechtecke": liste, "spalten": spalten, "breiten": breiten, "top": top, "unten": top + hoehe, "namen_unten": true}


## Kantenlänge der Knoten im Ausbaubaum eines Bauwerks: Bei 1280×720 (2 Bildschirmpixel je UI-Pixel) passt das größte Bild
## 1:1 samt 2 px Rand hinein. 0 = kein Bauwerk (Truppen, Gegner behalten ihre festen Größen).
func _bau_kachel(pfad: Array) -> float:
	var groesste := 0.0
	for k: Dictionary in pfad:
		if _eingepasst(k["bild"]):
			var g := _bemalt(k["bild"]).size
			groesste = maxf(groesste, maxf(g.x, g.y))
	return 0.0 if groesste == 0.0 else maxf(STAPEL, ceilf((groesste + 2.0 * EINPASS_RAND) / Stil.UI_SKALA))


const EINPASS_RAND := 2.0   # Bildschirmpixel zwischen Bild und Kachelrahmen

## Bild eines Bauwerks (Turm, Batterie, MG-Nest)? Es steht im Ausbaubaum immer ganz in seiner Kachel.
static func _eingepasst(b: Dictionary) -> bool:
	return b.has("nest") or b.get("bau", false)


var _bemalt_merk := {}   # Bild -> bemalter Bereich seiner Zelle

## Nicht durchsichtiger Bereich der Zelle über alle Bilder, die der Knoten zeigen kann (auch die bewegten).
func _bemalt(b: Dictionary) -> Rect2:
	var nest := b.has("nest")
	var stand := str(b.get("nest", ""))
	var tex: Texture2D = _lade(Werte.NEU + (MgBild.BLATT_DOPPEL if MgBild.DOPPEL.has(stand) else MgBild.BLATT)) if nest else b.get("tex")
	if tex == null:
		return Rect2()
	var schluessel := [tex.resource_path, b.get("nest", ""), b.get("ursprung", Vector2.ZERO), b.get("reihe", 0), b.get("karte_reihe", 0)]
	if not _bemalt_merk.has(schluessel):
		var zelle: Vector2 = (MgBild.ZELLE_DOPPEL if MgBild.DOPPEL.has(stand) else MgBild.ZELLE) if nest else b["zelle"]
		var orte: Array = _nest_teile(str(b["nest"])).map(func(r: Rect2) -> Vector2: return r.position) if nest else []
		if not nest:
			for reihe: int in [int(b["reihe"]), int(b.get("karte_reihe", 0))]:
				for i in int(b.get("n", 1)):
					orte.append(b.get("ursprung", Vector2.ZERO) + Vector2(i, reihe) * zelle)
		var bild := tex.get_image()
		if bild.is_compressed():
			bild.decompress()
		var feld := Rect2i()
		for o: Vector2 in orte:
			var teil := bild.get_region(Rect2i(Vector2i(o), Vector2i(zelle))).get_used_rect()
			feld = teil if feld.size == Vector2i.ZERO else (feld.merge(teil) if teil.size != Vector2i.ZERO else feld)
		_bemalt_merk[schluessel] = Rect2(feld)
	return _bemalt_merk[schluessel]


## Die drei Lagen des MG-Nests im Blatt: Sockel, Anbauteile, Geschütz.
static func _nest_teile(stand: String) -> Array:
	return MgBild.ebenen(stand).map(func(nr: int) -> Rect2: return MgBild.ausschnitt(nr, MgBild.DOPPEL.has(stand)))


## Bild eines Bauwerks ganz in die Kachel `r`: ohne leeren Rand, mittig, in ganzen Bildschirmpixeln je Bildpunkt (in sehr
## kleinen Fenstern der nächste ganze Teiler).
func _male_eingepasst(ci: CanvasItem, b: Dictionary, r: Rect2, bewegt: bool) -> void:
	var feld := _bemalt(b)
	if feld.size.x <= 0.0 or feld.size.y <= 0.0:
		return
	var sk := Stil.skala()
	var platz := r.size * sk - Vector2(EINPASS_RAND, EINPASS_RAND) * 2.0
	var mal := minf(platz.x / feld.size.x, platz.y / feld.size.y)
	mal = floorf(mal) if mal >= 1.0 else 1.0 / ceilf(1.0 / maxf(mal, 0.05))
	var ziel := Rect2((r.get_center() * sk - feld.size * mal / 2.0).round() / sk, feld.size * mal / sk)
	if b.has("licht"):   # dunkle Figur auf dunklem Feld: heller Schein dahinter
		for i in 10:
			_ellipse_auf(ci, r.get_center(), r.size * (0.46 - i * 0.032), Color(b["licht"], 0.07))
	if b.has("nest"):
		for teil: Rect2 in _nest_teile(str(b["nest"])):
			ci.draw_texture_rect_region(_lade(Werte.NEU + (MgBild.BLATT_DOPPEL if MgBild.DOPPEL.has(str(b["nest"])) else MgBild.BLATT)), ziel, Rect2(teil.position + feld.position, feld.size))
		return
	var zelle: Vector2 = b["zelle"]
	var bild := int(_zeit * 8.0) % int(b.get("n", 1)) if bewegt else 0
	var reihe := int(b["reihe"]) if bewegt else int(b.get("karte_reihe", 0))
	ci.draw_texture_rect_region(b["tex"], ziel, Rect2(b.get("ursprung", Vector2.ZERO) + Vector2(bild, reihe) * zelle + feld.position, feld.size))


static func _gestapelt(pfad: Array, s: Array) -> bool:
	var k: Dictionary = pfad[s[0]]
	return s.size() > 1 or k.has("gruppe") or k.get("zweig", false)


func _text_recht() -> Rect2:
	if _daten.is_empty():
		return Rect2()
	var e: Dictionary = _daten[_reiter][_wahl[_reiter]]
	var oben := TAFEL_R.position.y + 104.0
	if e.has("pfad"):
		oben = float(_baum(e)["unten"]) + 6.0
	return Rect2(TAFEL_R.position.x + 8.0, oben, TAFEL_R.size.x - 24.0, TAFEL_R.end.y - oben - 6.0)


## Scroll-Regler rechts neben dem Text (Stil wie der Zoomregler).
func _regler_recht() -> Rect2:
	var t := _text_recht()
	return Rect2(TAFEL_R.end.x - 13.0, t.position.y, 9.0, t.size.y)


func _scroll_nach(y: float) -> void:
	var r := _regler_recht()
	var luft := maxf(0.0, _text_hoehe - _textfeld.size.y)
	_scroll = clampf((y - r.position.y - 3.0) / maxf(1.0, r.size.y - 6.0), 0.0, 1.0) * luft


# ------------------------------------------------------------------ Zeichnen

## Hologramm-Sprache wie die Einstellungen-Tafel – Holo-Rahmen, Reiter mit Doppelkante, Holo-Kacheln.
func _draw() -> void:
	Stil.mindest = Stil.lesbar(0)   # größere Schrift am Handy
	_male_tafeln()
	Stil.mindest = 0


func _male_tafeln() -> void:
	draw_rect(Rect2(Vector2(-8, -8), size + Vector2(16, 16)), Color(0.02, 0.02, 0.05, 0.72))
	draw_colored_polygon(Stil.holo_umriss(RAHMEN_R, 12.0), Color(0.04, 0.02, 0.1, 0.8))
	Stil.holo_tafel(self, RAHMEN_R, 1.0, _zeit, false)
	# Kopf
	Stil.symbol(self, "buch", Vector2(25, 21), 1.0, Stil.HOLO_TEXT)
	Stil.holo = true
	Stil.schreibe(self, Vector2(34, 21), tr("Übersicht").to_upper(), Stil.GROSS, Color.WHITE)
	Stil.holo = false
	for m in 2:
		var r: Rect2 = MODUS_R[m]
		_holo_reiter(r, m == _modus, r.has_point(_maus), MODUS_FARBE[m], MODUS_NAME[m])
	var tipp := tr("Karte antippen · wischen scrollt · × schließt") if Touch.ohne_maus() else tr("Karte anklicken · Mausrad scrollt · [I] schließt")
	Stil.schreibe(self, Vector2(SCHLIESSEN.position.x - 8.0 - Stil.breite(tipp, Stil.KLEIN), 21), tipp, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.55))
	var zu_an := SCHLIESSEN.has_point(_maus)
	Stil.holo_feld(self, SCHLIESSEN, zu_an)
	var m := SCHLIESSEN.get_center().floor()
	for i in range(-3, 4):
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			draw_rect(Rect2(m + d * float(i) - Vector2(0.5, 0.5), Vector2(1, 1)), Color.WHITE if zu_an else Stil.HOLO_TEXT)
	# Karten, Reiter, Tafel
	var liste: Array = _daten[_reiter]
	for i in liste.size():
		if _karte_sichtbar(i):
			_zeichne_karte(_karten_recht(i), liste[i], i == _wahl[_reiter])
	if _mit_teilen():
		_zeichne_teile()
	for i: int in MODI[_modus]:
		_zeichne_reiter(i)
	_zeichne_tafel(liste[_wahl[_reiter]])


## Reiter mit Doppelkante (wie die Einstellungen-Tafel): gewählt heller, oben zwei feine Linien, unten die Akzentfarbe.
func _holo_reiter(r: Rect2, an: bool, drueber: bool, akzent: Color, text: String) -> void:
	Stil.holo_feld(self, r, an or drueber)
	if an:
		draw_rect(Rect2(r.position.x + 5.0, r.position.y - 3.0, r.size.x - 10.0, 1.0), Color(Stil.HOLO_TEXT, 0.9))
		draw_rect(Rect2(r.position.x + 8.0, r.position.y - 5.0, r.size.x * 0.4, 1.0), Color(Stil.HOLO_HELL, 0.6))
		draw_rect(Rect2(r.position.x + 4.0, r.end.y - 2.0, r.size.x - 8.0, 1.0), akzent)
	Stil.holo = true
	Stil.schreibe_mittig(self, r.get_center(), tr(text), Stil.NORMAL, Color.WHITE if an else (Stil.HOLO_TEXT if drueber else Color(Stil.HOLO_TEXT, 0.6)))
	Stil.holo = false


func _zeichne_karte(r: Rect2, e: Dictionary, gewaehlt: bool) -> void:
	var drueber := r.has_point(_maus)
	Stil.holo_feld(self, r, gewaehlt or drueber)
	if gewaehlt:   # helle Eckpunkte und Leuchtlinie unten
		draw_rect(Rect2(r.end.x - 2.0, r.position.y, 2.0, 2.0), Color.WHITE)
		draw_rect(Rect2(r.position.x, r.end.y - 2.0, 2.0, 2.0), Color.WHITE)
		draw_rect(Rect2(r.position.x + 6.0, r.end.y - 2.0, r.size.x - 12.0, 1.0), Stil.HOLO_TEXT)
	var bildbox := Vector2(r.size.x - 10.0, r.size.y - 18.0)
	_male_bild(self, e["bild"], Vector2(r.get_center().x, r.position.y + 4.0 + bildbox.y), bildbox, drueber, true)
	Stil.schreibe_mittig(self, Vector2(r.get_center().x, r.end.y - 7.0), _gekuerzt(str(e["name"]), r.size.x - 6.0), Stil.KLEIN, Color.WHITE if gewaehlt else (Stil.HOLO_TEXT if drueber else Color(Stil.HOLO_TEXT, 0.6)))
	if e.has("kachel_oben"):
		Stil.schreibe_mittig(self, Vector2(r.get_center().x, r.position.y + 8.0), str(e["kachel_oben"]), Stil.KLEIN, e.get("marke_farbe", Stil.TEXT_BLASS) if gewaehlt or drueber else Color(Stil.HOLO_TEXT, 0.5))


func _zeichne_reiter(i: int) -> void:
	var name := str(REITER[i])
	var af := {6: "irrtuermer", 7: "sonde7", 9: "paul"}.get(i, "") as String
	if af != "" and not Anfuehrer.frei(af):
		name = "?"   # gesperrter Held
	var r := _reiter_recht(i)
	_holo_reiter(r, i == _reiter, r.has_point(_maus), MODUS_FARBE[_modus], name)


## Die Wahl im Ausbaupfad wird je Karte unter ihrem deutschen Namen gemerkt, nie unter dem übersetzten.
static func _kennung(e: Dictionary) -> String:
	return str(e.get("kennung", e["name"]))


func _gewaehlter_knoten(e: Dictionary) -> int:
	return clampi(int(_knoten.get(_kennung(e), 0)), 0, maxi(0, (e.get("pfad", []) as Array).size() - 1))


## Bild eines Knotens – Stufe-3-Karten tragen die Kennfarbe der zuletzt gewählten Stufe-2-Karte (wie im Spiel).
func _knoten_bild(e: Dictionary, k: Dictionary) -> Dictionary:
	var je: Dictionary = k.get("bilder_wahl", {})
	if je.is_empty():
		return k["bild"]
	return je.get(str(_wahl2.get(_kennung(e), "")), k["bild"])


func _zeichne_tafel(e: Dictionary) -> void:
	var o := TAFEL_R.position
	draw_colored_polygon(Stil.holo_umriss(TAFEL_R, 8.0), Color(0.06, 0.03, 0.14, 0.55))
	var kontur := Stil.holo_umriss(TAFEL_R, 8.0)
	kontur.append(kontur[0])
	draw_polyline(kontur, Color(Stil.HOLO_HELL, 0.35), 1.0)
	var pfad: Array = e.get("pfad", [])
	var k := _gewaehlter_knoten(e)
	var bild: Dictionary = _knoten_bild(e, pfad[k]) if not pfad.is_empty() else e["bild"]
	# Sockel mit der Figur – doppelt so groß, Laufen, Stehen und Angriff im Wechsel
	var sockel := Rect2(o + Vector2(6, 6), SOCKEL)
	Stil.holo_feld(self, sockel, false)
	var boden := Vector2(sockel.get_center().x, sockel.end.y - 10.0)
	_ellipse(boden + Vector2(0, 1), Vector2(30, 6), Color(0, 0, 0, 0.35))
	_ellipse(boden, Vector2(28, 5), Color(Stil.HOLO, 0.28))
	_male_bild(self, bild, boden + Vector2(0, 2), SOCKEL - Vector2(6, 8), true, false, true)
	# Name, Untertitel, Marke
	var x := o.x + SOCKEL.x + 14.0
	Stil.holo = true
	Stil.schreibe(self, Vector2(x, o.y + 13.0), e["name"], Stil.GROSS, Color.WHITE)
	Stil.holo = false
	var marke: String = e.get("marke", "")
	if marke != "":
		Stil.schreibe(self, Vector2(TAFEL_R.end.x - 8.0 - Stil.breite(marke, Stil.KLEIN), o.y + 29.0), marke, Stil.KLEIN, e.get("marke_farbe", Stil.GOLD))
	var bis := TAFEL_R.end.x - 8.0 - (Stil.breite(marke, Stil.KLEIN) + 6.0 if marke != "" else 0.0)
	_schreibe_passend(Vector2(x, o.y + 29.0), str(e["unter"]), Stil.KLEIN, bis - x, Color(Stil.HOLO_TEXT, 0.6))
	# Werte als Holo-Felder (bei einer Stufe mit eigenen Werten diese; Geändertes leuchtet grün)
	var werte: Array = e.get("werte", [])
	var vorher: Array = werte
	if not pfad.is_empty() and (pfad[k] as Dictionary).has("werte"):
		werte = (pfad[k] as Dictionary)["werte"]
	var fb := floorf((TAFEL_R.end.x - 8.0 - x - 6.0) / 3.0)
	for i in mini(werte.size(), 6):
		var anders := i < vorher.size() and str(vorher[i][1]) != str(werte[i][1])
		var feld := Rect2(Vector2(x + (i % 3) * (fb + 3.0), o.y + 40.0 + int(i / 3.0) * 26.0), Vector2(fb, 23))
		Stil.holo_feld(self, feld, false)
		_schreibe_passend(feld.position + Vector2(5, 7), str(werte[i][0]), Stil.KLEIN, fb - 7.0, Color(Stil.HOLO_TEXT, 0.6))
		_schreibe_passend(feld.position + Vector2(5, 16), str(werte[i][1]), Stil.NORMAL, fb - 7.0, GUT if anders else Color.WHITE)
	if not pfad.is_empty():
		_zeichne_pfad(e, pfad, k)
	_zeichne_regler()


## Partnerwert zweier Knoten (Stufe-2-Karte ↔ Stufe-3-Karte): 1 passt, −1 Falle, 0 ohne Hinweis.
static func _partner(a: Dictionary, b: Dictionary) -> int:
	var ga := str(a.get("gruppe", ""))
	var gb := str(b.get("gruppe", ""))
	if ga.begins_with("mg") and gb.begins_with("mg"):
		return 1 if bool(b.get("auf_weg", false)) and ga != gb else 0   # MG-Stellung: die zwei gewählten Richtungen leuchten
	if ga in ["t2", "t3", "t4"] and gb in ["t2", "t3", "t4"]:   # Formturm: benachbarte Stufen im Ausbaubaum
		if absi(int(ga.right(1)) - int(gb.right(1))) != 1:
			return 0
		var zuerst := ga < gb
		return 1 if Werte.turm_passt(str(a["id"] if zuerst else b["id"]), str(b["id"] if zuerst else a["id"])) else -1
	if ga == "s2" and gb == "s3":
		return int((Werte.STUFEN_PARTNER.get(str(a["id"]), {}) as Dictionary).get(str(b["id"]), 0))
	if ga == "s3" and gb == "s2":
		return int((Werte.STUFEN_PARTNER.get(str(b["id"]), {}) as Dictionary).get(str(a["id"]), 0))
	return 0


func _zeichne_pfad(e: Dictionary, pfad: Array, gewaehlt: int) -> void:
	var baum := _baum(e)
	var rechtecke: Array = baum["rechtecke"]
	var spalten: Array = baum["spalten"]
	var breiten: Array = baum["breiten"]
	Stil.schreibe(self, Vector2(TAFEL_R.position.x + 10.0, TAFEL_R.position.y + BAUM_Y + 3.0), str(e.get("pfad_titel", tr("Ausbau – Stufe anklicken"))), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.55))
	var sel: Dictionary = pfad[gewaehlt]
	var linie := Color(Stil.HOLO_HELL, 0.45)
	var hell := Color(Stil.HOLO_TEXT, 0.95)
	# Verbindungen: Lila-Leitungen von Spalte zu Spalte, über eine Sammelleitung vor jeder gestapelten Spalte
	for j in range(1, spalten.size()):
		var vor: Array = spalten[j - 1]
		var nach: Array = spalten[j]
		if str(pfad[vor[0]].get("gruppe", "")).begins_with("bp"):   # Batterie: jeder Pfad läuft in seiner eigenen Zeile weiter
			for n in nach.size():
				var a: Rect2 = rechtecke[vor[n]]
				var b: Rect2 = rechtecke[nach[n]]
				var auf_pfad: bool = str(sel.get("id", "")) == str(pfad[nach[n]]["id"]) and int(str(sel["gruppe"]).right(1)) > j - 1
				draw_rect(Rect2(a.end.x, roundf(a.get_center().y), b.position.x - a.end.x, 1.0), pfad[nach[n]]["kenn"] if auf_pfad else linie)
			continue
		var bus_x := (rechtecke[nach[0]] as Rect2).position.x - 7.0
		if bool(baum["namen_unten"]):   # mitten zwischen den Spalten, sonst läuft die Leitung durch lange Namen
			bus_x = roundf(((rechtecke[vor[0]] as Rect2).end.x + (rechtecke[nach[0]] as Rect2).position.x) / 2.0)
		var ys: Array = []
		for i: int in vor:
			var a: Rect2 = rechtecke[i]
			var von := a.end.x
			if _gestapelt(pfad, vor) and not bool(baum["namen_unten"]):
				von = a.end.x + 4.0 + minf(float(breiten[j - 1]), Stil.breite(str(pfad[i]["kurz"]), Stil.KLEIN)) + 2.0
			var an_sel := i == gewaehlt and _partner(sel, pfad[nach[0]]) != 0 or (_gestapelt(pfad, nach) and _partner(pfad[i], sel) == 1)
			draw_rect(Rect2(von, roundf(a.get_center().y), bus_x - von + 1.0, 1.0), hell if an_sel else linie)
			ys.append(roundf(a.get_center().y))
		for i: int in nach:
			var b: Rect2 = rechtecke[i]
			var an_sel := _partner(sel, pfad[i]) == 1 or (i == gewaehlt and _gestapelt(pfad, vor) and str(sel.get("gruppe", "")) == "s3")
			draw_rect(Rect2(bus_x, roundf(b.get_center().y), b.position.x - bus_x, 1.0), hell if an_sel else linie)
			ys.append(roundf(b.get_center().y))
		ys.sort()
		draw_rect(Rect2(bus_x, ys[0], 1.0, ys[-1] - ys[0] + 1.0), linie)
		# Hervorgehobene Strecke auf der Sammelleitung (gewählte Karte ↔ ihre Partner)
		var hy: Array = []
		for i: int in vor + nach:
			if i == gewaehlt or _partner(sel, pfad[i]) == 1:
				hy.append(roundf((rechtecke[i] as Rect2).get_center().y))
		if hy.size() > 1 and (vor.has(gewaehlt) or nach.has(gewaehlt)):
			hy.sort()
			draw_rect(Rect2(bus_x, hy[0], 1.0, hy[-1] - hy[0] + 1.0), hell)
	# Knoten
	for j in spalten.size():
		var s: Array = spalten[j]
		var gest := _gestapelt(pfad, s)
		for i: int in s:
			var k: Dictionary = pfad[i]
			var r: Rect2 = rechtecke[i]
			var an := i == gewaehlt
			var drueber := r.grow(2.0).has_point(_maus)
			var p := _partner(sel, k)
			var gedaempft := p == -1
			Stil.holo_feld(self, r, an or drueber or p == 1)
			if k.has("kenn"):   # Kennfarbe der Stufe-2-Karte: Streifen links
				draw_rect(Rect2(r.position.x + 1.0, r.position.y + 4.0, 2.0, r.size.y - 8.0), k["kenn"])
			if an:
				var aussen := Stil.holo_umriss(r.grow(2.0), 5.0)
				aussen.append(aussen[0])
				draw_polyline(aussen, Color.WHITE, 1.0)
			if _eingepasst(k["bild"]):
				_male_eingepasst(self, k["bild"], r, an)
			else:
				_male_bild(self, _knoten_bild(e, k), Vector2(r.get_center().x, r.end.y - 2.0), r.size - Vector2(4, 4), an, true)
			if gedaempft:
				draw_rect(r.grow(1.0), Color(0.04, 0.02, 0.1, 0.6))
			var farbe := Color.WHITE if an else (Color(Stil.HOLO_TEXT, 0.35) if gedaempft else (Stil.HOLO_TEXT if p == 1 or drueber else Color(Stil.HOLO_TEXT, 0.7)))
			if k.has("kenn") and not an and not gedaempft:
				farbe = (k["kenn"] as Color).lightened(0.25)
			if gest:
				var name := str(k["kurz"]) if Stil.mindest > 0 else _gekuerzt(str(k["kurz"]), float(breiten[j]))
				var ort := Vector2(r.end.x + 4.0, r.get_center().y)
				if bool(baum["namen_unten"]):
					ort = Vector2(r.get_center().x - minf(Stil.breite(name, Stil.KLEIN), float(breiten[j])) / 2.0, r.end.y + 6.0)
				_schreibe_passend(ort, name, Stil.KLEIN, float(breiten[j]), farbe)
				if p == 1:
					draw_rect(Rect2(r.position.x - 3.0, r.get_center().y - 0.5, 2.0, 1.0), GUT)   # kleiner Haken links: passt
				elif p == -1:
					draw_rect(Rect2(r.position.x - 3.0, r.get_center().y - 0.5, 2.0, 1.0), SCHLECHT)
			else:
				Stil.schreibe_mittig(self, Vector2(r.get_center().x, r.end.y + 7.0), k["kurz"], Stil.KLEIN, farbe)


## Am Handy: Passt der Text in der größeren Schrift nicht in `weite`, wird er bis zur Größe am PC verkleinert und erst dann
## gekürzt. Am PC (mindest 0) unverändert wie Stil.schreibe.
func _schreibe_passend(ort: Vector2, text: String, groesse: int, weite: float, farbe: Color) -> void:
	var vorher := Stil.mindest
	if vorher > 0:
		while Stil.mindest > groesse and Stil.breite(text, groesse) > weite:
			Stil.mindest -= 1
		if groesse == Stil.KLEIN:
			text = _gekuerzt(text, weite)
	Stil.schreibe(self, ort, text, groesse, farbe)
	Stil.mindest = vorher


## Text auf eine Breite kürzen (mit „…“).
static func _gekuerzt(text: String, weite: float) -> String:
	if Stil.breite(text, Stil.KLEIN) <= weite:
		return text
	while text.length() > 2 and Stil.breite(text + "…", Stil.KLEIN) > weite:
		text = text.substr(0, text.length() - 1)
	return text.strip_edges() + "…"


## Scroll-Regler rechts im Stil des Zoomreglers – schmale Holo-Schiene, Sechseck-Griff; nur, wenn
## der Text nicht ganz passt.
func _zeichne_regler() -> void:
	var luft := _text_hoehe - _textfeld.size.y
	if luft <= 1.0:
		return
	var r := _regler_recht()
	var mx := roundf(r.get_center().x)
	draw_rect(Rect2(mx, r.position.y, 1.0, r.size.y), Color(Stil.HOLO, 0.45))
	var gy := roundf(r.position.y + 3.0 + (r.size.y - 6.0) * clampf(_scroll / luft, 0.0, 1.0))
	draw_rect(Rect2(mx, r.position.y, 1.0, gy - r.position.y), Color(Stil.HOLO_HELL, 0.7))
	var an := _scroll_zieht or r.grow(3.0).has_point(_maus)
	for y in GRIFF.size():
		var z: String = GRIFF[y]
		for xx in z.length():
			if z[xx] != ".":
				var c: Color = {"#": Color.WHITE if an else Stil.HOLO_TEXT, "+": Color(Stil.HOLO, 0.9), "*": Color.WHITE if an else Stil.HOLO_HELL}[z[xx]]
				draw_rect(Rect2(mx - 4.0 + xx, gy - 2.0 + y, 1.0, 1.0), c)


## Offene Abschnitte eines gefalteten Textes {Nummer: true}.
func _offen(schluessel: String) -> Dictionary:
	return _auf.get(schluessel, {0: true})


## Text der Tafel: bei einem Ausbaupfad der Text der gewählten Stufe, sonst die Abschnitte des Eintrags.
## Passt er nicht ins Feld, sind die Abschnitte gefaltet: Alle Überschriften stehen da, zuerst ist der erste offen, ein Klick klappt genau diesen auf oder zu.
func _male_text(ci: Control) -> void:
	_textknoepfe.clear()
	if _daten.is_empty() or ci.size.x < WAHL:   # beim ersten Bild hat das Feld noch keine Größe
		return
	var e: Dictionary = _daten[_reiter][_wahl[_reiter]]
	var abschnitte: Array = e.get("abschnitte", [])
	var pfad: Array = e.get("pfad", [])
	if not pfad.is_empty():
		abschnitte = (pfad[_gewaehlter_knoten(e)] as Dictionary)["abschnitte"]
	var w := ci.size.x - 2.0
	# erst messen, dann mit Scroll zeichnen
	var hoehe := 0.0
	for a: Array in abschnitte:
		hoehe += 16.0 + _male_abschnitt(ci, a, 0.0, w, false)
	var gefaltet := abschnitte.size() > 1 and hoehe > ci.size.y + 1.0
	var schluessel := "%s/%d" % [_kennung(e), _gewaehlter_knoten(e)]
	var offen := _offen(schluessel)
	if gefaltet:
		hoehe = abschnitte.size() * FALTE
		for i: int in offen:
			hoehe += 4.0 + _male_abschnitt(ci, abschnitte[i], 0.0, w, false)
	_text_hoehe = hoehe
	_scroll = clampf(_scroll, 0.0, maxf(0.0, hoehe - ci.size.y))
	var y := -roundf(_scroll)
	for i in abschnitte.size():
		var a: Array = abschnitte[i]
		if not gefaltet:
			Stil.schreibe(ci, Vector2(0, y + 5.0), a[0], Stil.NORMAL, a[1])
			y += 12.0 + _male_abschnitt(ci, a, y + 12.0, w, true) + 4.0
			continue
		var r := Rect2(0.0, y, w, FALTE - 2.0)
		var unter := r.has_point(_maus - _textfeld.position)
		ci.draw_rect(r, Color(Stil.HOLO, 0.3 if unter or offen.has(i) else 0.14))
		for k in 4:   # Pfeil: nach unten = offen, nach rechts = zu
			ci.draw_rect(Rect2(4.0 + k, r.position.y + 5.0 + k, 7.0 - 2.0 * k, 1.0) if offen.has(i) else Rect2(5.0 + k, r.position.y + 3.0 + k, 1.0, 7.0 - 2.0 * k), a[1])
		Stil.schreibe(ci, Vector2(15.0, r.get_center().y), _gekuerzt(str(a[0]), w - 18.0), Stil.KLEIN, Color.WHITE if unter else a[1])
		_textknoepfe.append([r, _auf, schluessel, i])
		y += FALTE
		if offen.has(i):
			y += 2.0 + _male_abschnitt(ci, a, y + 2.0, w, true) + 2.0


## Zeilen eines Abschnitts ab `y`, gibt ihre Höhe zurück; ohne `malen` nur gemessen. 4. Feld: je Zeile ein Bild.
## 5. Feld "wahl": die Bilder stehen als Symbolreihe, darunter nur die Zeile des gewählten; überzählige Zeilen folgen darunter.
func _male_abschnitt(ci: Control, a: Array, y: float, w: float, malen: bool) -> float:
	var start := y
	var zeilen: Array = a[2]
	var bilder: Array = a[3] if a.size() > 3 else []
	if a.size() > 4:
		var schluessel := "%s/%s" % [_kennung(_daten[_reiter][_wahl[_reiter]]), a[0]]
		var wahl := clampi(int(_bildwahl.get(schluessel, 0)), 0, bilder.size() - 1)
		var je := maxi(1, int((w + 3.0) / (WAHL + 3.0)))
		for i in bilder.size() if malen else 0:
			var r := Rect2(i % je * (WAHL + 3.0), y + int(i / float(je)) * (WAHL + 3.0), WAHL, WAHL)
			var an := i == wahl
			Stil.holo_feld(ci, r, an or r.has_point(_maus - _textfeld.position))
			if an:
				ci.draw_rect(Rect2(r.position.x + 4.0, r.end.y - 1.0, r.size.x - 8.0, 1.0), Color.WHITE)
			var b: Dictionary = bilder[i]
			if not b.has("zelle") and b.get("tex") != null:   # Einzelbild
				b = {"tex": b["tex"], "zelle": (b["tex"] as Texture2D).get_size(), "reihe": 0, "farbe": b.get("farbe", Color.WHITE)}
			_male_bild(ci, b, Vector2(r.get_center().x, r.end.y - 3.0), r.size - Vector2(6, 6), false, true)
			_textknoepfe.append([r, _bildwahl, schluessel, i])
		y += ceilf(bilder.size() / float(je)) * (WAHL + 3.0) + 2.0
		zeilen = [zeilen[wahl]] + zeilen.slice(bilder.size())
		bilder = []
	for zi in zeilen.size():
		var zeile: String = zeilen[zi]
		if zi < bilder.size():
			var b: Dictionary = bilder[zi]
			var tz := Stil.absatz_groesse(zeile, w - 21.0, Stil.KLEIN).y
			if malen:
				Stil.bild(ci, b["tex"], Vector2(8, y + 8), 1, b.get("farbe", Color.WHITE))
				Stil.absatz(ci, Vector2(21, y + maxf(0.0, (16.0 - tz) / 2.0)), zeile, w - 21.0, Stil.KLEIN, Stil.HOLO_TEXT)
			y += maxf(tz + 1.0, 18.0)
			continue
		var farbe := Stil.HOLO_TEXT
		var marke := "·"
		if zeile.begins_with("+ "):
			farbe = GUT
			marke = "+"
		elif zeile.begins_with("– "):
			farbe = SCHLECHT
			marke = "–"
		var text := _ohne_marke(zeile)
		if malen:
			var zh := Stil.absatz_groesse("A", 100.0, Stil.KLEIN).y
			if marke == "·":
				ci.draw_rect(Rect2(Vector2(2, y + roundf(zh * 0.5) - 1.0), Vector2(2, 2)), Stil.HOLO_HELL)
			else:
				Stil.schreibe(ci, Vector2(1, y + zh * 0.5), marke, Stil.KLEIN, farbe)
			Stil.absatz(ci, Vector2(9, y), text, w - 9.0, Stil.KLEIN, farbe)
		y += Stil.absatz_groesse(text, w - 9.0, Stil.KLEIN).y + 1.0
	return y - start


static func _ohne_marke(zeile: String) -> String:
	if zeile.begins_with("+ ") or zeile.begins_with("– "):
		return zeile.substr(2)
	return zeile


## Bild mit den Füßen auf `fuss`, eingepasst in `box`, pixelgenau (ganze Bildschirmpixel je Bildpunkt).
## bild: {"tex", "zelle", "reihe", "n", "ursprung", "spiegeln", "farbe", "karte_reihe"} oder {"symbol", "farbe"}.
## Karten zeigen das Standbild (Zeile karte_reihe), unter der Maus und auf der Tafel läuft die Animation.
## `zwei` = Figur auf der Tafel doppelt so groß (2 UI-Pixel je Bildpunkt, sonst so groß wie passt);
## hat das Blatt Zeilen für Stehen/Laufen/Angriff, wechseln sie sich ab. {"zeichen": [...], "farbe"} = Pixelzeichen
## (Besatzung, TruppenGrafik.ZEICHEN).
func _male_bild(ci: CanvasItem, b: Dictionary, fuss: Vector2, box: Vector2, bewegt: bool, karte: bool, zwei: bool = false) -> void:
	if b.has("nest"):
		_male_nest(ci, str(b["nest"]), fuss, box, bewegt and not karte)
		return
	if b.has("zeichen"):
		var zb: Array = b["zeichen"]
		var zpx := clampf(floorf(minf(box.x, box.y) * 0.45 / 13.0), 1.0, 3.0)
		var zo := (fuss - Vector2(0, box.y / 2.0) - Vector2((zb[0] as String).length(), zb.size()) * zpx / 2.0).round()
		for zy in zb.size():
			var zz: String = zb[zy]
			for zx in zz.length():
				if zz[zx] != ".":
					ci.draw_rect(Rect2(zo + Vector2(zx, zy) * zpx, Vector2(zpx, zpx)), b.get("farbe", Stil.HOLO_HELL))
		return
	if b.has("glyphe"):
		var sym := str(b.get("symbol_art", b["glyphe"]))
		var sm := (fuss - Vector2(0, box.y / 2.0)).round()
		var sk_stufe := clampf(floorf(minf(box.x, box.y) * 0.7 / 32.0), 1.0, 4.0)
		if sym == "steuerung":   # Tasten und Maus im selben Rahmen
			BrakkSymbole.zeichne_steuerung(ci, sm, sk_stufe)
			return
		if b.has("trank"):   # Pauls Tränke (traenke.png)
			PaulTraenke.symbol(ci, str(b["trank"]), Rect2(sm - Vector2(16, 16) * sk_stufe, Vector2(32, 32) * sk_stufe))
			return
		if b.has("paul_symbol") and PaulSymbole.zeichne(ci, str(b["paul_symbol"]), sm, sk_stufe):
			return   # Pauls Symbole (symbole_paul.png)
		if b.has("held_symbol") and HeldSymbole.zeichne(ci, str(b["held_symbol"]), sm, sk_stufe):
			return   # Symbole von Sonde 7 und Irrtürmer
		if BrakkSymbole.hat(sym):   # Brakks Fähigkeitssymbole (gewählter Satz), sonst die Glyphe
			BrakkSymbole.zeichne(ci, sym, sm, sk_stufe)
			return
		# Fähigkeitssymbol aus der Ego-Sicht (EgoModus.GLYPHEN, Pauls in EgoPaul.GLYPHEN)
		var gpx := clampf(floorf(minf(box.x, box.y) * 0.6 / 8.0), 1.0, 4.0)
		if EgoPaul.GLYPHEN.has(b["glyphe"]):
			EgoPaul.male_glyphe(ci, str(b["glyphe"]), sm, gpx, b.get("farbe", Stil.LEUCHT))
			return
		var gb: Array = EgoModus.GLYPHEN[b["glyphe"]]
		var go := (fuss - Vector2(0, box.y / 2.0) - Vector2((gb[0] as String).length(), gb.size()) * gpx / 2.0).round()
		for gy in gb.size():
			var gz: String = gb[gy]
			for gx in gz.length():
				if gz[gx] != ".":
					ci.draw_rect(Rect2(go + Vector2(gx, gy) * gpx, Vector2(gpx, gpx)), b.get("farbe", Stil.LEUCHT) if gz[gx] == "#" else Stil.GOLD)
		return
	if b.has("symbol"):
		var px := clampf(floorf(minf(box.x, box.y) * 0.5 / 7.0), 1.0, 3.0)
		Stil.symbol(ci, b["symbol"], fuss - Vector2(0, box.y / 2.0), px, b.get("farbe", Stil.GOLD))
		return
	var tex: Texture2D = b.get("tex")
	if tex == null:
		return
	var zelle: Vector2 = b["zelle"]
	var sk := Stil.skala()
	if karte and b.has("inhalt"):   # ohne den leeren Rand der Zelle, so groß, wie es pixelgenau passt
		var feld: Rect2 = b.get("brust", b["inhalt"])
		bewegt = bewegt and not b.has("brust")
		var px := maxf(1.0, floorf(minf(box.x / feld.size.x, box.y / feld.size.y) * sk))
		var nr := int(_zeit * 8.0) % int(b.get("n", 1)) if bewegt else 0
		var zeile := int(b["reihe"]) if bewegt else int(b.get("karte_reihe", 0))
		var gr := feld.size * px / sk
		if b.has("licht"):   # dunkle Figur auf dunklem Feld: heller Schein dahinter
			for i in 10:
				_ellipse_auf(ci, fuss - Vector2(0, box.y * 0.46), box * (0.5 - i * 0.035), Color(b["licht"], 0.07))
		ci.draw_texture_rect_region(tex, Rect2(((fuss - Vector2(gr.x / 2.0, gr.y)) * sk).round() / sk, gr), Rect2(feld.position + Vector2(nr, zeile) * zelle, feld.size))
		return
	var rand: float = b.get("rand", 1.0)   # Figurenblätter haben viel leeren Rand: so viel der Zelle ist Figur
	var bp := maxf(1.0, floorf(minf(box.x / (zelle.x * rand), box.y / (zelle.y * rand)) * sk))
	bp = minf(bp, float(b.get("max_bp", 3 if karte else 5)))   # nicht zu grob: Karten höchstens 3, Tafel 5 Bildschirmpixel je Bildpunkt
	if zwei:
		bp = floorf(2.0 * sk)   # doppelt so groß (2 UI-Pixel je Bildpunkt) …
	if zwei and b.has("inhalt"):   # … Helden und PliPlop so groß, wie ihr bemalter Teil in den Sockel passt
		var feld: Rect2 = b["inhalt"]
		bp = maxf(1.0, floorf(minf(box.x * 0.95 / feld.size.x, box.y * 0.95 / feld.size.y) * sk))
	while not (zwei and b.has("inhalt")) and bp > 1.0 and (zelle.y * bp / sk > box.y * 1.1 or zelle.x * bp / sk > box.x * 1.25):
		bp -= 1.0   # große Figuren (Brakk, Belagerungsturm) nicht über den Rand ragen lassen
	var g := zelle * bp / sk
	var reihe: int = int(b.get("karte_reihe", 0)) if karte and not bewegt else int(b["reihe"])
	var n := int(b.get("n", 1)) if bewegt or not b.has("karte_reihe") else 1
	if not bewegt:
		n = 1
	var t_bild := _zeit
	var reihen: Array = b.get("reihen", [])
	if zwei and reihe == 1 and reihen.size() >= 2:
		# auf der Tafel im Wechsel laufen (2,4 s), stehen (1 s), angreifen (ein Durchlauf)
		var phase := fmod(_zeit, 4.6)
		if phase >= 2.4 and phase < 3.4:
			reihe = 0
			t_bild = phase - 2.4
		elif phase >= 3.4 and reihen.size() >= 3:
			reihe = 2
			t_bild = phase - 3.4
		n = maxi(1, int(reihen[reihe]))
	var bild := int(t_bild * 8.0) % n if n > 1 else 0
	var ursprung: Vector2 = b.get("ursprung", Vector2.ZERO)
	var quelle := Rect2(ursprung + Vector2(bild * zelle.x, reihe * zelle.y), zelle)
	if karte and (g.x > box.x + 1.0 or g.y > box.y + 1.0):
		# passt das Bild auch mit 1 Bildschirmpixel je Bildpunkt nicht in den Knoten, wird es pixelgenau
		# beschnitten (Mitte bleibt, Füße bleiben unten) statt über den Rand zu ragen
		var sicht := Vector2(minf(zelle.x, floorf(box.x * sk / bp)), minf(zelle.y, floorf(box.y * sk / bp)))
		quelle = Rect2(quelle.position + Vector2(floorf((zelle.x - sicht.x) / 2.0), zelle.y - sicht.y), sicht)
		g = sicht * bp / sk
	var o := ((fuss - Vector2(g.x / 2.0, g.y)) * sk).round() / sk
	if zwei and b.has("inhalt"):   # Füße auf den Boden, Mitte auf die Mitte des bemalten Teils
		var feld: Rect2 = b["inhalt"]
		o = ((fuss - Vector2(feld.get_center().x, feld.end.y) * bp / sk) * sk).round() / sk
	var ziel := Rect2(o, g)
	if b.get("spiegeln", false):
		ziel = Rect2(o, Vector2(-g.x, g.y))   # Godot spiegelt negative Breiten an Ort und Stelle
	ci.draw_texture_rect_region(tex, ziel, quelle, b.get("farbe", Color.WHITE))


## MG-Stellung wie im Spiel aus ihren Ebenen (MgBild); `mit_truppe`: auf der Tafel sitzt abwechselnd jede Truppenart darin.
func _male_nest(ci: CanvasItem, stand: String, fuss: Vector2, box: Vector2, mit_truppe: bool) -> void:
	var doppel := MgBild.DOPPEL.has(stand)
	var blatt := _lade(Werte.NEU + (MgBild.BLATT_DOPPEL if doppel else MgBild.BLATT))
	if blatt == null:
		return
	var sk := Stil.skala()
	var inhalt := Vector2(86 if doppel else 70, 60)   # so viel der Zelle ist höchstens Bild
	var px := maxf(1.0, floorf(minf(box.x * 1.05 / inhalt.x, box.y / inhalt.y) * sk)) / sk
	var versatz := MgBild.VERSATZ_DOPPEL if doppel else MgBild.VERSATZ
	var o := ((fuss + (versatz + Vector2(2, -3)) * px) * sk).round() / sk
	var teile := _nest_teile(stand)
	var ziel := Rect2(o, (teile[0] as Rect2).size * px)
	ci.draw_texture_rect_region(blatt, ziel, teile[0])
	for i in (2 if doppel else 1) if mit_truppe else 0:
		var arten := Werte.MG_BESATZUNG_TEXT.keys()
		var g := Werte.grafik_daten(Werte.EINHEITEN[arten[(int(_zeit / 2.4) + i) % arten.size()]])
		var platz: Vector2 = MgBild.PLAETZE[i] if doppel else MgBild.FIGUR_VERSATZ
		var z := float(g["zelle"])
		var fp := px * float(g["massstab"]) / MgBild.MASSSTAB
		var ort := o - versatz * px + Vector2(-z / 2.0 + platz.x, -z + platz.y) * fp
		var bild := int(_zeit * 4.0) % int((g["bilder"] as Array)[0])
		ci.draw_texture_rect_region(_lade(str(g["blatt"])), Rect2(ort, Vector2(-z, z) * fp), Rect2(bild * z, 0, z, z))   # Blick nach links
	ci.draw_texture_rect_region(blatt, ziel, teile[1])
	ci.draw_texture_rect_region(blatt, ziel, teile[2])


func _ellipse(mitte: Vector2, halb: Vector2, farbe: Color) -> void:
	_ellipse_auf(self, mitte, halb, farbe)


static func _ellipse_auf(ci: CanvasItem, mitte: Vector2, halb: Vector2, farbe: Color) -> void:
	var punkte := PackedVector2Array()
	for i in 20:
		var w := TAU * i / 20.0
		punkte.append(mitte + Vector2(cos(w), sin(w)) * halb)
	ci.draw_colored_polygon(punkte, farbe)


# ------------------------------------------------------------------ Bilder

## Bild ohne den leeren Rand seiner Zelle: `inhalt` = was in den ersten Bildern der Zeilen `reihen` bemalt ist.
func _ohne_rand(b: Dictionary, reihen: Array) -> Dictionary:
	var tex: Texture2D = b.get("tex")
	if tex == null:
		return b
	var bild := tex.get_image()
	var zelle: Vector2 = b["zelle"]
	var feld := Rect2i()
	for z: int in reihen:
		var teil := bild.get_region(Rect2i(Vector2i(0, z * int(zelle.y)), Vector2i(zelle))).get_used_rect()
		feld = teil if feld.size == Vector2i.ZERO else feld.merge(teil)
	b["inhalt"] = Rect2(feld)
	return b


## Im kleinen Knoten nur Kopf und Brust: quadratischer Ausschnitt, mittig über dem Kopf.
func _brustbild(b: Dictionary) -> Dictionary:
	if not b.has("inhalt"):
		return b
	var feld: Rect2 = b["inhalt"]
	var kopf := Rect2((b["tex"] as Texture2D).get_image().get_region(Rect2i(feld.position, Vector2(feld.size.x, feld.size.y * 0.2))).get_used_rect())
	var seite := roundf(feld.size.y * 0.55)
	b["brust"] = Rect2(roundf(feld.position.x + kopf.get_center().x - seite / 2.0), feld.position.y, seite, seite)
	return b


func _lade(pfad: String) -> Texture2D:
	if not _bilder.has(pfad):
		_bilder[pfad] = load(pfad) if ResourceLoader.exists(pfad) else null
	return _bilder[pfad]


## Figur aus einem Animationsblatt (Zeilen Stehen / Laufen / Angriff), in der neuen Grafik deren Blatt.
## „reihen“ = Bilder je Zeile – die Tafel spielt damit Laufen, Stehen und Angriff im Wechsel.
func _figur(d: Dictionary, reihe: int = 1, spiegeln: bool = false) -> Dictionary:
	var g := Werte.grafik_daten(d)
	var z := float(g["zelle"])
	return {"tex": _lade(str(g["blatt"])), "zelle": Vector2(z, z), "reihe": reihe, "n": int((g["bilder"] as Array)[reihe]), "spiegeln": spiegeln, "rand": 0.75,
		"reihen": g["bilder"]}


## Einzelbild (oder ein Feld aus einem Blatt ohne Animation).
func _einzel(pfad: String, zelle: Vector2, ursprung: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"tex": _lade(pfad), "zelle": zelle, "reihe": 0, "n": 1, "ursprung": ursprung}


## Truppe auf einer Stufe (ab Stufe 2 mit eigenem Blatt in der neuen Grafik). 01.12. (Block A2): mit `wahl2` das Blatt
## der Stufe-2-Wahl bzw. auf Stufe 3 die Kennfarbe der Wahl (TruppenGrafik), wie im Spiel.
func _truppen_bild(id: String, stufe: int, faehigkeit: String = "", wahl2: String = "") -> Dictionary:
	var d: Dictionary = (Werte.EINHEITEN[id] as Dictionary).duplicate()
	if faehigkeit != "":
		d["faehigkeit"] = faehigkeit
	if wahl2 != "":
		d["wahl2"] = wahl2
	var g := Werte.grafik_einheit(d, id, stufe)
	if str(g["blatt"]) == str(d["blatt"]):
		return _figur(Werte.EINHEITEN[id])
	var z := float(g["zelle"])
	var tex: Texture2D = TruppenGrafik.textur(g) if g.has("kennfarbe") else _lade(str(g["blatt"]))
	return {"tex": tex, "zelle": Vector2(z, z), "reihe": 1, "n": int((g["bilder"] as Array)[1]), "rand": 0.75, "reihen": g["bilder"]}


func _turm_bild(art: String, stufe: int, faehigkeit: String = "") -> Dictionary:
	var b := _turm_bild_roh(art, stufe, faehigkeit)
	b["bau"] = true
	return b


func _turm_bild_roh(art: String, stufe: int, faehigkeit: String) -> Dictionary:
	var n := Werte.NEU + "tuerme/"
	if TurmBild.BLAETTER.has(art) and ResourceLoader.exists(n + str(TurmBild.BLAETTER[art]["blatt"]).get_file()):
		# animiertes Blatt v2 wie im Spiel – Zeilen Stufe 1, 2, dann je Fähigkeit; 4 Ruhe- + 4 Pulsbilder
		var bl: Dictionary = TurmBild.BLAETTER[art]
		var zeile := TurmBild.blatt_zeile(art, stufe, faehigkeit, faehigkeit)
		return {"tex": _lade(Werte.NEU + str(bl["blatt"])), "zelle": Vector2(64, 64), "reihe": zeile, "n": 8, "karte_reihe": zeile}
	match art:
		"geschuetz":
			if stufe <= 1:
				return {"tex": _lade(n + "gef_frames.png"), "zelle": Vector2(68, 68), "reihe": 0, "n": 9, "karte_reihe": 0}
			var r := TurmBild.gef_reihe(stufe, faehigkeit, faehigkeit)
			return _einzel(n + "gef_stufen.png", Vector2(68, 68), Vector2(0, r * 68))
		"lanze":
			var name := "lanze"
			if stufe == 2:
				name = "lan_s2"
			elif stufe >= 3:
				name = "lan_doppel" if faehigkeit == "doppelstrahl" else "lan_durchschlag"
			return _einzel(n + name + ".png", Vector2(64, 64))
		"truppen":
			return _einzel(Werte.NEU + TurmBild.truppen_bild(faehigkeit, stufe - 1), Vector2(64, 64))
		"pliplop":   # Blatt je Pfad und Stufe wie im Spiel, Blick nach links unten
			var zeile: int = Platzhalter.PP_NEU_ZEILE["SW"]
			return _ohne_rand({"tex": _lade(Werte.NEU + Platzhalter.pp_blatt("rollen", faehigkeit, stufe)), "zelle": Vector2(64, 64),
				"reihe": zeile, "n": 7, "karte_reihe": zeile, "licht": Color("b6e6ff")}, [zeile])
	return _einzel(n + art + ".png", Vector2(64, 64))

func _batterie_bild(stufe: Variant) -> Dictionary:   # Zahl (alte Stufe) oder Bildname
	var name := "bat_%d" % int(stufe) if (stufe is int) else str(stufe)
	return {"tex": _lade(Werte.NEU + "batterie/%s.png" % name), "zelle": Vector2(48, 48), "reihe": 1, "n": 9, "karte_reihe": 0, "rand": 0.8, "bau": true}


func _wurf_bild() -> Dictionary:
	var b := _figur(Werte.wurf_figur(), 0)
	if not Werte.grafik_neu:
		b["farbe"] = Werte.WURF_FARBE
	return b


# ------------------------------------------------------------------ Inhalt

static func _z(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return Sprache.komma("%.1f" % v)


## Panzerung (17.11.) in Worten.
func _panzer_text(id: String) -> String:
	return tr("Gepanzert (Plakette am Fuß): %s weniger Schaden je Treffer, höchstens die Hälfte. Laser und Brandfeld wirken voll.") % _z(Werte.GEGNER[id]["panzerung"])


func _gegner(id: String, ab: String, tut: Array, hilft: Array) -> Dictionary:
	var d: Dictionary = Werte.GEGNER[id]
	var w: Array = [[tr("Leben"), _z(d["leben"])], [tr("Tempo"), _z(d["tempo"])]]
	if d["reichweite"] > 0.0:
		w.append([tr("Reichweite"), _z(d["reichweite"])])
	var schaden_bei := -1   # Feld „Schaden“, gefolgt von „Angriff alle“ (nicht „Wurf alle“) – ohne Textvergleich
	if d["schaden"] > 0.0:
		if id != "rauch":
			schaden_bei = w.size()
		w.append([tr("Schaden"), _z(d["schaden"])])
	if d["schaden"] > 0.0 or id == "rauch":
		w.append([tr("Wurf alle") if id == "rauch" else tr("Angriff alle"), _z(d["abklingzeit"]) + " s"])
	if float(d.get("panzerung", 0.0)) > 0.0:
		w.append([tr("Panzerung", "gegner"), tr("−%s/Treffer") % _z(d["panzerung"])])
	w.append([tr("Beute") if Werte.PRAEMIE_AM_ENDE else tr("Prämie"), str(Werte.praemie(int(d["praemie"])))])   # Prämie × 1,5 als Beute
	if w.size() > 6 and schaden_bei >= 0:
		# höchstens 6 Felder: Schaden und Takt zusammen
		var i := schaden_bei
		w[i] = [tr("Schaden/Takt"), "%s/%s" % [w[i][1], w[i + 1][1]]]
		w.remove_at(i + 1)
	# Myr-Drohne: Beine laufen in Zeile 0. Sprenger und Drohne schauen im Blatt nach links – gespiegelt wie die anderen.
	return {"name": tr(str(d["name"])), "unter": tr(str(d["art"])), "marke": ab, "marke_farbe": Stil.KUPFER,
		"bild": _figur(d, 0 if id == "enterer" else 1, id in ["sprenger", "enterer"]),
		"werte": w, "abschnitte": [[tr("Was er macht"), Stil.KUPFER, tut], [tr("Dagegen hilft"), GUT, hilft]]}


## Werte einer Truppe als Felder; `d` kann schon mit Stufe 2 verrechnet sein.
func _truppen_werte(d: Dictionary) -> Array:
	var w: Array = [[tr("Leben"), _z(d["leben"])], [tr("Tempo"), _z(d["tempo"])], [tr("Reichweite"), _z(d["reichweite"])],
		[tr("Schaden"), ("%d × " % (d["schuss_bilder"] as Array).size() if (d.get("schuss_bilder", []) as Array).size() > 1 else "") + _z(d["schaden"])], [tr("Angriff alle"), _z(d["abklingzeit"]) + " s"]]
	if d.has("flaeche"):
		w.append([tr("Fläche"), _z(d["flaeche"])])
	return w


## Werte einer Truppe mit Stufe-3-Fähigkeit (17.11.): echte Zahlen statt der Stufe-2-Werte.
## Höchstens 6 Felder – bei Bedarf ersetzt ein Fähigkeitswert das Tempo.
func _faehigkeit_werte(id: String, f: String, vorgabe: Dictionary = {}) -> Array:
	var W := Werte
	var d: Dictionary = vorgabe if not vorgabe.is_empty() else W.einheit_daten(id, 3, f)
	var w := _truppen_werte(d)
	var abk := float(d["abklingzeit"])
	var dmg := float(d["schaden"])
	var mehr := (d.get("schuss_bilder", []) as Array).size()
	var vor := "%d × " % mehr if mehr > 1 else ""
	match f:
		"feuerteam":
			w[4] = [tr("Angriff alle"), tr("%s–%s s") % [_z2(abk), _z2(abk * W.FEUERTEAM_HOECHST)]]
		"minigun":
			w[3] = [tr("Schaden"), _z(dmg * W.MINIGUN_SCHADEN_FAKTOR)]
			w[4] = [tr("Angriff alle"), tr("%s–%s s") % [_z2(W.MINIGUN_ABKLING), _z2(W.MINIGUN_ABKLING * W.MINIGUN_SCHNELLSTE)]]
		"bollwerk":
			w.append([tr("Stellung"), tr("keine")])
		"laser":
			var dps := dmg / abk
			w[3] = [tr("Schaden/s"), "%s–%s" % [_z(dps), _z(dps * W.LASER_HOECHST)]]
			w[4] = [tr("Angriff"), tr("Dauerstrahl")]
		"durchschuss":
			w.append([tr("Trifft"), tr("ganze Linie")])
		"markierung":
			w[2] = [tr("Reichweite"), tr("ganze Karte")]
			w[3] = [tr("Schaden"), vor + _z(dmg * W.MARKIERUNG_EIGENER_SCHADEN)]
			w[4] = [tr("Angriff alle"), _z2(abk * W.MARKIERUNG_ABKLING) + " s"]
			w.append([tr("Markiert"), tr("+%d %% · %s s") % [roundi((W.MARKIERUNG_FAKTOR - 1.0) * 100.0), _z(W.MARKIERUNG_SEK)]])
		"abpraller":
			w[1] = [tr("Sprünge"), tr("%d × %d %%") % [W.ABPRALLER_SPRUENGE, roundi(W.ABPRALLER_SCHADEN * 100.0)]]
		"brandfeld":
			w[1] = [tr("Nachbrand"), tr("%s s · %d %%/s") % [_z(W.BRANDFELD_SEK), roundi(W.BRANDFELD_SCHADEN * 100.0)]]
		"plasmagel":
			w[3] = [tr("Schaden"), vor + _z(dmg * W.PLASMAGEL_SCHADEN)]
			w[1] = [tr("Bremst"), tr("%d %% · %s s") % [roundi(W.PLASMAGEL_TEMPO * 100.0), _z(W.PLASMAGEL_SEK)]]
	return w


static func _z2(v: float) -> String:
	if is_equal_approx(v, roundf(v * 10.0) / 10.0):
		return _z(v)
	return Sprache.komma("%.2f" % v)



## Stufe 2 auf die Grundwerte anwenden (plus / mal aus Werte.STUFE_2).
static func _mit_stufe_2(d: Dictionary, s2: Dictionary) -> Dictionary:
	var n := d.duplicate()
	for k: String in (s2.get("plus", {}) as Dictionary):
		n[k] = float(n.get(k, 0.0)) + float(s2["plus"][k])
	for k: String in (s2.get("mal", {}) as Dictionary):
		n[k] = float(n.get(k, 0.0)) * float(s2["mal"][k])
	return n


## Truppe mit Ausbaupfad: Grund › Stufe 1 (Fabrik legt sich fest) › Stufe 2 › eine von drei Fähigkeiten.
func _truppe(id: String, unter: String, tut: Array, stellung: Array) -> Dictionary:
	var W := Werte
	var d: Dictionary = W.EINHEITEN[id]
	var w := _truppen_werte(d)
	var grund := _truppen_bild(id, 1)
	var oben := stellung.duplicate()
	oben.append(tr("Deckung: %d %% weniger Schaden.") % roundi(W.STELLUNG_DECKUNG * 100.0))
	var pfad: Array = [
		{"kurz": tr("Grund"), "bild": grund, "abschnitte": [[tr("Was sie macht"), Stil.LEUCHT, tut], [tr("In der Stellung"), Stil.TEXT_BLASS, oben]]},
		{"kurz": tr("St. 1"), "bild": grund, "abschnitte": [[tr("Stufe 1 · %d Budget") % W.KOSTEN_STUFE[0], Stil.GOLD, [
			tr("Die Fabrik baut fest diese Truppe, dafür eine mehr (%d statt %d). Ein Wechsel ist danach nicht mehr möglich.") % [W.MAX_JE_FABRIK + 1, W.MAX_JE_FABRIK]]]]},
	]
	if _stufen_neu(id):
		_pfad_stufen_v2(id, pfad)   # Stufen v2
	elif W.STUFE_2.has(id):
		var s2: Dictionary = W.STUFE_2[id]
		var w2 := _truppen_werte(Werte.einheit_daten(id, 2))
		pfad.append({"kurz": tr("St. 2"), "bild": _truppen_bild(id, 2), "werte": w2, "abschnitte": [[tr("Stufe 2 · %d Budget") % W.KOSTEN_STUFE[1], Stil.GOLD, [tr(str(s2["text"])) + "."]]]})
		for f: String in (W.STUFE_3[id] as Dictionary):
			var s3: Dictionary = W.STUFE_3[id][f]
			pfad.append({"kurz": tr(str(s3["name"])).split(" ")[0], "zweig": true, "bild": _truppen_bild(id, 3, f), "werte": _faehigkeit_werte(id, f), "abschnitte": [
				[tr("Stufe 3 · %s · %d Budget") % [tr(str(s3["name"])), W.KOSTEN_STUFE[2]], Stil.GOLD, [tr(str(s3["text"]))]],
				[tr("Stärken und Schwächen"), Stil.TEXT_BLASS, ["+ " + tr(str(s3["stark"])), "– " + tr(str(s3["schwach"]))]],
				[tr("Hinweis"), Stil.TEXT_BLASS, [tr("Je Fabrik eine der drei Fähigkeiten.")]]]})
	return {"name": tr(str(d["name"])), "kennung": d["name"], "unter": unter, "marke": tr("aus der Fabrik"), "marke_farbe": Stil.LEUCHT, "bild": grund, "werte": w, "pfad": pfad}


## Stufen v2: Zeigt die Übersicht die neuen Wahlen? In der Partie zählt der laufende Stand, im Startmenü der
## Standard des Normalmodus (30.11.: Stufen v2 für alle drei Truppen).
func _stufen_neu(id: String) -> bool:
	if Werte.v2(id):
		return true
	var sp := get_tree().current_scene if is_inside_tree() else null
	return sp != null and sp.get("_menue") != null


## Werte nach dem Grundpaket der Stufe 2 (ohne Karte), mit den Aufschlägen einer Stufe-3-Fähigkeit.
func _daten_v2(id: String, f: String = "") -> Dictionary:
	var d: Dictionary = (Werte.EINHEITEN[id] as Dictionary).duplicate()
	d["faehigkeit"] = f
	Werte._stufe_2_v2(d, id, "")
	if f == "bollwerk":
		d["leben"] = float(d["leben"]) * Werte.BOLLWERK_LEBEN
		d["schaden"] = float(d["schaden"]) * Werte.BOLLWERK_SCHADEN
		d["reichweite"] = Werte.BOLLWERK_REICHWEITE
	return d


## Namen der Karten, die laut Partner-Tabelle gut (1) bzw. schlecht (-1) zusammenpassen.
func _partner_namen(id: String, karte_id: String, wert: int, ist_stufe_2: bool) -> String:
	var namen: Array = []
	if ist_stufe_2:
		var reihe: Dictionary = Werte.STUFEN_PARTNER.get(karte_id, {})
		for f: String in reihe:
			if int(reihe[f]) == wert:
				var e: Dictionary = Werte.STUFE_3_BESATZUNG if f == "besatzung" else Werte.STUFE_3[id][f]
				namen.append(tr(str(e["name"])))
	else:
		for w: String in Werte.STUFE_2_WAHL[id]:
			if int((Werte.STUFEN_PARTNER.get(w, {}) as Dictionary).get(karte_id, 0)) == wert:
				namen.append(tr(str(Werte.STUFE_2_WAHL[id][w]["name"])))
	return ", ".join(PackedStringArray(namen))


## Kennfarbe einer Stufe-2-Wahl in Worten (STIL.md 8) – nach dem mittleren Ton.
const KENN_NAME := {"c87743": "Orange · Wucht", "74b3bb": "Cyan · Takt", "b08fb0": "Hellviolett · Stellung", "8a949f": "Stahlhell · Verbund"}


static func kennfarbe(wahl: String) -> Color:
	var t: Array = TruppenGrafik.KENNFARBE.get(wahl, [])
	return Color(str(t[2])) if t.size() > 2 else Stil.HOLO_HELL


## Werte einer Stufe-2-Wahl (Grundpaket + die Werte der Karte, wie Werte._stufe_2_v2), höchstens 6 Felder.
func _wahl_werte(id: String, wahl: String) -> Array:
	var d: Dictionary = (Werte.EINHEITEN[id] as Dictionary).duplicate()
	Werte._stufe_2_v2(d, id, wahl)
	var w := _truppen_werte(d)
	var extra: Array = []
	if wahl == "rueckstoss":
		extra.append([tr("in Stellung"), tr("nie")])
	if wahl == "lafette":   # nur diese Karte ändert den Stellungsbonus
		extra.append([tr("in Stellung"), tr("+%s Reichw.") % _z(float(d["stellung_bonus"]))])
	if bool(d.get("klarsicht", false)):
		extra.append([tr("Sicht"), tr("Klarsicht")])
	for x: Array in extra:
		if w.size() < 6:
			w.append(x)
		else:
			w[1] = x   # Tempo weicht (die Stufe-2-Karte ändert es nie)
	return w


## Stufen v2 – 01.12. (Block A2): Stufe 2 fächert sich in die vier Karten (je ein Knoten mit Blatt, Kennfarbe und
## eigenen Werten), Stufe 3 in vier Karten inkl. Besatzung. Knoten mit „gruppe“ stehen im Baum untereinander.
func _pfad_stufen_v2(id: String, pfad: Array) -> void:
	var W := Werte
	var wahlen: Array = (W.STUFE_2_WAHL[id] as Dictionary).keys()
	for w: String in wahlen:
		var e: Dictionary = W.STUFE_2_WAHL[id][w]
		var kenn := str(KENN_NAME.get(str((TruppenGrafik.KENNFARBE.get(w, ["", ""]) as Array)[1]), ""))
		var zeilen: Array = [tr(str(e["text"])), tr("Daran zu sehen: %s") % tr(str(e["zeichen"]))]
		if kenn != "":
			zeilen.append(tr("Kennfarbe: %s") % tr(kenn))
		zeilen.append_array(["+ " + tr(str(e["stark"])), "– " + tr(str(e["schwach"]))])
		var schlecht := _partner_namen(id, w, -1, true)
		if schlecht != "":
			zeilen.append(tr("Falle: %s") % schlecht)
		for f: String in W.STUFEN_SPERRE.get(w, {}):
			zeilen.append("%s: %s" % [tr(str(W.stufe_3_eintrag(id, f)["name"])), tr(W.stufe_3_sperre(w, f))])
		pfad.append({"kurz": tr(str(e["name"])), "gruppe": "s2", "id": w, "kenn": kennfarbe(w), "bild": _truppen_bild(id, 2, "", w),
			"werte": _wahl_werte(id, w), "abschnitte": [
				["%s · %s" % [tr(str(e["name"])), tr(str(W.STUFE_ART_NAMEN[e["art"]]))], kennfarbe(w), zeilen],
				[tr("Stufe 2 · %d Budget · eine von vier Karten") % W.KOSTEN_STUFE[1], Stil.GOLD, [tr(W.STUFE_2_GRUND_TEXT)]]]})
	var drei: Dictionary = (W.STUFE_3[id] as Dictionary).duplicate()
	drei["besatzung"] = W.STUFE_3_BESATZUNG
	for f: String in drei:
		var s3: Dictionary = drei[f]
		var partner: Array = []
		var schlecht := _partner_namen(id, f, -1, false)
		if schlecht != "":
			partner.append(tr("Passt schlecht zu: %s") % schlecht)
		var text: Array = [tr(str(s3["text"]))]
		if f == "brandfeld":
			text.append(tr("Brennt mit %d %% des Einschlagschadens je Sekunde, %s s lang.") % [roundi(W.V2_BRANDFELD_SCHADEN * 100.0), _z(W.BRANDFELD_SEK)])
		if s3.has("zeichen"):
			text.append(tr("Daran zu sehen: %s") % tr(str(s3["zeichen"])))
		text.append(tr("Trägt die Kennfarbe ihrer Stufe-2-Karte."))
		var werte := _faehigkeit_werte(id, f, _daten_v2(id, f))
		if f == "brandfeld":
			werte[1] = [tr("Nachbrand"), tr("%s s · %d %%/s") % [_z(W.BRANDFELD_SEK), roundi(W.V2_BRANDFELD_SCHADEN * 100.0)]]
		var bilder := {}
		for w: String in wahlen:
			bilder[w] = _truppen_bild(id, 3, f, w)
		var bild: Dictionary = bilder[wahlen[0]]
		if f == "besatzung":
			# Besatzung: unverwundbar im Turm, schießt mit der Reichweite des Turms; im Spiel ihr Zeichen über dem Turm
			werte[0] = [tr("Leben"), tr("unverwundbar")]
			werte[1] = [tr("Platz"), tr("im Turm")]
			werte[2] = [tr("Wirkung"), tr("geht auf den Turm über")]
			bild = {"zeichen": TruppenGrafik.ZEICHEN.get(str(W.NEU_TRUPPEN[id]), TruppenGrafik.ZEICHEN["gun"]), "farbe": Stil.HOLO_HELL}
			bilder = {}
			for w: String in wahlen:
				bilder[w] = {"zeichen": bild["zeichen"], "farbe": kennfarbe(w)}
			text.append(tr("Schießt mit der Reichweite des Turms. Ihr Zeichen schwebt über ihm."))
		pfad.append({"kurz": tr(str(s3["name"])).split(" ")[0], "gruppe": "s3", "zweig": true, "id": f, "bild": bild, "bilder_wahl": bilder, "werte": werte, "abschnitte": [
			[tr("Stufe 3 · %s · %d Budget") % [tr(str(s3["name"])), W.KOSTEN_STUFE[2]], Stil.GOLD, text],
			[tr("Stärken und Schwächen"), Stil.TEXT_BLASS, ["+ " + tr(str(s3["stark"])), "– " + tr(str(s3["schwach"]))]]]
			+ ([[tr("Partner"), Stil.LEUCHT, partner]] if not partner.is_empty() else [])   # nur noch die Fallen
			+ [[tr("Hinweis"), Stil.TEXT_BLASS, [tr("Je Fabrik eine der vier Fähigkeiten.")]]]})

## Formturm mit Ausbaubaum: Grund › Stufe 2 bis 4 mit je drei Karten.
## MG-Stellung – Ausbau am Nest, die Truppe ist nur Besatzung.
func _mg_karte() -> Dictionary:
	var W := Werte
	var bild := {"nest": ""}
	var n: Dictionary = W.MG_NEST
	var st: Dictionary = W.MG_STOSS   # Feuerstoß und Abkühlen, Besatzung bringt ihre Truppe mit
	var truppen: Array = []
	for t: String in W.MG_BESATZUNG_TEXT:
		truppen.append("%s: %s" % [tr(str(W.EINHEITEN[t]["name"])), tr(str(W.MG_BESATZUNG_TEXT[t]))])
	var eins: Dictionary = W.mg_ausbau(0, true)
	var zwei: Dictionary = W.mg_ausbau(1, true)
	var pfad: Array = [{"kurz": tr("Nest"), "bild": bild, "abschnitte": [[tr("Was sie macht"), Stil.LEUCHT, [
		tr("Nur mit Sonde 7: Jede Stellung ist ein MG-Nest. Es schießt, solange eine Truppe darin steht."),
		tr("Feuerstoß %s s, dann %s s Abkühlen. Ohne Ziel endet der Stoß nach %s s und kühlt anteilig ab.") % [_z(st["stoss_sek"]), _z(st["kuehl_sek"]), _z(st["ohne_ziel_sek"])],
		tr("Wachposten und Anhöhe geben auch dem Nest mehr Reichweite."),
		tr("Stufe 1 und 2 bestimmen die Sonderform auf Stufe 3: Klick oben zwei Richtungen an, Bilder und Sonderformen folgen deiner Wahl.")]],
		[tr("Besatzung"), Stil.GOLD, truppen + [tr("Stufe-2-Karte wirkt auf die Nest-Schüsse wie beim Geschützturm."), tr("Stufe 2: +10 % Schaden, Elite: +40 % Schaden.")]]]}]
	for i in 2:
		var wahlen: Dictionary = [eins, zwei][i]
		for k: String in wahlen:
			pfad.append(_mg_knoten(wahlen[k], k if i == 0 else "%s+%s" % [_mg_weg[0], k], "mg%d" % (i + 1),
				(tr("Stufe %d · %d Budget · eine von drei") if i == 0 else tr("Stufe %d · %d Budget · eine von zwei")) % [i + 1, W.KOSTEN_MG_STUFE[i]]))
			pfad[-1]["id"] = k
			pfad[-1]["auf_weg"] = k == _mg_weg[i]
	var titel := "%s + %s" % [tr(str(eins[_mg_weg[0]]["name"])), tr(str(zwei[_mg_weg[1]]["name"]))]
	var sonder := W.mg_sonder_wahl(_mg_weg, true)
	for k: String in sonder:
		pfad.append(_mg_knoten(sonder[k], MgBild.stand(_mg_weg + [k]), "mg3",
			tr("Stufe 3 nach %s · %d Budget") % [titel, W.KOSTEN_MG_STUFE[2]]))
	return {"name": tr("MG-Stellung"), "kennung": "MG-Stellung", "unter": tr("Stellung mit eigenem Ausbau (Sonde 7)"), "marke": "%d · [3]" % W.KOSTEN_MG_STELLUNG, "bild": bild,   # sprache: fest (Kennung)
		"werte": [[tr("Schaden"), _z(st["schaden"])], [tr("Im Stoß alle"), _z(st["takt"]) + " s"], [tr("Stoß / Abkühlen"), tr("%s / %s s") % [_z(st["stoss_sek"]), _z(st["kuehl_sek"])]], [tr("Reichweite"), _z(n["reichweite"])], [tr("Stufen"), "%d / %d / %d" % [W.KOSTEN_MG_STUFE[0], W.KOSTEN_MG_STUFE[1], W.KOSTEN_MG_STUFE[2]]]],
		"pfad": pfad}


## Knoten im Ausbaubaum der MG-Stellung: ein Ausbau mit dem Bild des Nests in diesem Stand (MgBild.STAENDE).
func _mg_knoten(d: Dictionary, stand: String, gruppe: String, titel: String) -> Dictionary:
	return {"kurz": tr(str(d["name"])), "gruppe": gruppe, "bild": {"nest": stand}, "abschnitte": [["%s · %s" % [tr(str(d["name"])), titel], Stil.GOLD, [tr(str(d["text"]))]],
		[tr("Stärken und Schwächen"), Stil.TEXT_BLASS, ["+ " + tr(str(d["stark"])), "– " + tr(str(d["schwach"]))]]]}


## Stufen eines PliPlop-Pfads als [[Name, Text], …], übersetzt. Der Name steht in der Tabelle vor dem Doppelpunkt („+ Rammsporn: …“).
## Als Nebenpfad gelten eigene Texte, Stufe 3 gibt es nur im Hauptpfad.
static func pliplop_stufen(name: String, haupt: bool) -> Array:
	var p: Dictionary = Werte.PLIPLOP_TURM[name]
	var aus: Array = []
	for i in 3:
		var quelle: Array = p["stufen"] if haupt or i >= (p["neben"] as Array).size() else p["neben"]
		var teile := Sprache.t(str(quelle[i]["text"])).trim_prefix("+ ").split(": ", true, 1)
		aus.append([_gross(teile[0]), _gross(teile[1])])
	return aus


static func _gross(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## PliPlop 3cK – Turm ohne Formvorschrift, drei Pfade.
func _pliplop_karte() -> Dictionary:
	var W := Werte
	var d: Dictionary = W.TURMARTEN["pliplop"]
	var pr: Array[int] = W.kosten_pliplop_stufen()
	var pfad: Array = [{"kurz": tr("Grund"), "bild": _turm_bild("pliplop", 1), "abschnitte": [[tr("Was er macht"), Stil.LEUCHT, [tr(str(d["text"])),
		tr("Ein Hauptpfad bis Stufe 3 (%d / %d / %d).") % [pr[0], pr[1], pr[2]],
		tr("Dazu ein Nebenpfad bis Stufe %d (%d / %d): er bringt nur seine Fähigkeit mit, Schaden und Takt bleiben die des Hauptpfads. Der dritte Pfad bleibt zu.") % [W.PLIPLOP_NEBEN_MAX, W.kosten_pliplop_neben()[0], W.kosten_pliplop_neben()[1]],
		tr("Braucht keine Stützen: Sprenger legen ihn nicht still."),
		tr("Der erste kostet %d, jeder weitere doppelt so viel wie der vorige (%d / %d / %d …), ohne Obergrenze. Beim Abriss zählt, was dieser gekostet hat.") % [W.pliplop_preis(0), W.pliplop_preis(0), W.pliplop_preis(1), W.pliplop_preis(2)],
		tr("Mit [E] der Figur rollt er über freie Felder an einen neuen Platz (den Gegnerweg meidet er) und schießt unterwegs nicht.")]],
		[tr("Gesicht"), Stil.TEXT_BLASS, [tr("Sein Display zeigt, wie es ihm geht: freundlich als Grundform, je Pfad und Stufe entschlossener, beim Großen Plop strahlend, K.o. mit X X.")]]]}]
	# drei Pfade als Zeilen wie bei der Batterie (Gruppe bp1 bis bp3)
	var npr: Array[int] = W.kosten_pliplop_neben()
	for i in 3:
		for name: String in W.PLIPLOP_TURM:
			var p: Dictionary = W.PLIPLOP_TURM[name]
			var st: Array = pliplop_stufen(name, true)[i]
			var farbe := Color(str(p["farbe"]))
			var zeilen: Array = [st[1]]
			if i < W.PLIPLOP_NEBEN_MAX:
				zeilen.append(tr("Als Nebenpfad: %s") % pliplop_stufen(name, false)[i][1])
				zeilen.append(tr("Als Hauptpfad %d, als Nebenpfad %d Budget.") % [pr[i], npr[i]])
			else:
				zeilen.append(tr("Nur im Hauptpfad, %d Budget.") % pr[i])
			pfad.append({"kurz": tr(str(p["name"])) if i == 2 else "", "gruppe": "bp%d" % (i + 1), "id": name, "kenn": farbe, "bild": _turm_bild("pliplop", i + 2, name),
				"abschnitte": [["%s %d · %s" % [tr(str(p["name"])), i + 1, st[0]], farbe, zeilen],
					[tr("Stärken und Schwächen"), Stil.TEXT_BLASS, ["+ " + tr(str(p["stark"])), "– " + tr(str(p["schwach"]))]]]})
	(pfad[0]["abschnitte"] as Array).append(_kreuz_liste("pliplop", W.PLIPLOP_TURM))
	return {"name": tr(str(d["name"])), "kennung": d["name"], "unter": tr("Rollender Kleinturm (Irrtürmer)"), "marke": "%d · [9]" % W.KOSTEN_PLIPLOP, "bild": _turm_bild("pliplop", 1),
		"werte": [[tr("Preis"), tr("%d, dann ×2") % W.pliplop_preis(0)], [tr("Form"), tr("Einzelwall")], [tr("Reichweite"), _z(d["reichweite"])], [tr("Schaden"), _z(d["schaden"])], [tr("Angriff alle"), _z(d["abklingzeit"]) + " s"]],
		"pfad": pfad, "pfad_titel": tr("Ausbau – ein Hauptpfad bis Stufe 3, ein Nebenpfad bis Stufe 2")}


## Truppenturm – drei Pfade als Zeilen wie bei Batterie und PliPlop (Gruppe bp1 bis bp3).
func _truppenturm_karte() -> Dictionary:
	var W := Werte
	var d: Dictionary = W.TURMARTEN["truppen"]
	var pr: Array[int] = W.kosten_truppenturm_stufen()
	var npr: Array[int] = W.kosten_truppenturm_neben()
	var pfad: Array = [{"kurz": tr("Grund"), "bild": _turm_bild("truppen", 1), "abschnitte": [[tr("Was er macht"), Stil.LEUCHT, _truppenturm_zeilen().slice(0, 2) + [
			tr("Die Punkte am Turm zeigen, wie viele Truppen gerade darin sind.")]],
		[tr("Bauen und ausbauen"), Stil.TEXT_BLASS, [tr("Steht auf einem Erdwall mit genau zwei Nachbarwällen, auf den keine andere Turmform passt."),
			tr("Ein Hauptpfad bis Stufe 3 (%d / %d / %d).") % [pr[0], pr[1], pr[2]],
			tr("Dazu ein Nebenpfad bis Stufe %d (%d / %d), seine Wirkung kommt voll dazu. Der dritte Pfad bleibt zu.") % [W.TRUPPENTURM_NEBEN_MAX, npr[0], npr[1]]]]]}]
	for i in 3:
		for name: String in W.TRUPPENTURM_PFADE:
			var p: Dictionary = W.TRUPPENTURM_PFADE[name]
			var st: Array = truppenturm_stufen(name, true)[i]
			var farbe := Color(str(p["farbe"]))
			var kosten := tr("Als Hauptpfad %d, als Nebenpfad %d Budget.") % [pr[i], npr[i]] if i < W.TRUPPENTURM_NEBEN_MAX else tr("Nur im Hauptpfad, %d Budget.") % pr[i]
			var zeilen: Array = [st[1], kosten]
			if i == 2 and W.STUFE_4_JE_ART > 0:
				zeilen.append(tr("Höchstens %d Truppentürme auf Stufe 3.") % W.STUFE_4_JE_ART)
			pfad.append({"kurz": tr(str(p["name"])) if i == 2 else "", "gruppe": "bp%d" % (i + 1), "id": name, "kenn": farbe, "bild": _turm_bild("truppen", i + 2, name),
				"abschnitte": [["%s %d · %s" % [tr(str(p["name"])), i + 1, st[0]], farbe, zeilen],
					[tr("Stärken und Schwächen"), Stil.TEXT_BLASS, ["+ " + tr(str(p["stark"])), "– " + tr(str(p["schwach"]))]]]})
	(pfad[0]["abschnitte"] as Array).append(_kreuz_liste("truppen", W.TRUPPENTURM_PFADE))
	return {"name": tr(str(d["name"])), "kennung": d["name"], "unter": tr("Turm mit eigener Besatzung"), "marke": "%d · [4]" % W.KOSTEN_TURM, "bild": _turm_bild("truppen", 1),
		"werte": [[tr("Preis"), str(W.KOSTEN_TURM)], [tr("Stützen"), str(d["nachbarn"])], [tr("Reichweite"), _z(d["reichweite"])], [tr("Besatzung"), tr("%d Technogunner") % int(d["gunner"])]],
		"pfad": pfad, "pfad_titel": tr("Ausbau – ein Hauptpfad bis Stufe 3, ein Nebenpfad bis Stufe 2")}


func _turmkarte(art: String, extra: Array) -> Dictionary:
	var W := Werte
	var d: Dictionary = W.TURMARTEN[art]
	var w: Array = [[tr("Preis"), str(W.KOSTEN_TURM)], [tr("Form"), tr(str(d["form"]))], [tr("Stützen"), str(d["nachbarn"])], [tr("Reichweite"), _z(d["reichweite"])]]
	if float(d["schaden"]) > 0.0:
		w.append([tr("Schaden"), _z(d["schaden"])])
		w.append([tr("Angriff alle"), _z(d["abklingzeit"]) + " s"])
	var regeln: Array = [tr(str(d["text"]))]
	regeln.append_array(extra)
	var unter: String = {"Ecke": tr("Turm auf einer Ecke"), "Kreuzung": tr("Turm auf einer Kreuzung"), "T-Stück": tr("Turm auf einem T-Stück"), "Lange Ecke": tr("Turm auf einer langen Ecke"),
		"Klammer": tr("Turm auf einer Klammer"), "Treppe": tr("Turm auf einer Treppe")}.get(d["form"], tr("Turm auf %s") % tr(str(d["form"])))
	var pfad: Array = [
		{"kurz": tr("Grund"), "bild": _turm_bild(art, 1), "abschnitte": [[tr("Was er macht"), Stil.LEUCHT, regeln], [tr("Für alle Türme"), Stil.TEXT_BLASS, [
			tr("Die Form der Erdwälle bestimmt den Turm: T-Stück = Geschütz, Kreuzung = Funk, lange Ecke = Frost, Klammer = Lanze, Treppe = Heilung."),
			tr("Jede Stütze trägt nur einen Turm. Stellungen darauf sind erlaubt."),
			tr("Arbeitet ohne Truppe und auch im Rauch. Sein Erdwall hält Sprengern stand."),
			tr("Myr-Drohnen legen ihn lahm. Nach %d s startet er mit halbem Leben neu.") % roundi(W.TURM_LAHM_SEK)]]]},
	]
	var verbund := _turm_verbund(art)   # Stufen v2 – welche Truppen-Karten mit diesem Turm zusammenspielen
	if not verbund.is_empty():
		(pfad[0]["abschnitte"] as Array).append([tr("Mit Truppen (Stufe 2 und 3)"), Stil.LEUCHT, verbund])
	# Drei Stufen mit je drei Karten; passende Partner leuchten, alles andere ist gedämpft (Werte.TURM_PARTNER)
	var preise: Array = W.KOSTEN_TURM_STUFE + ([W.KOSTEN_TURM_STUFE_4] as Array[int])
	for nr in [2, 3, 4]:
		var wahl: Dictionary = [W.TURM_STUFE_2_WAHL[art], W.turm_stufe_3(art), W.TURM_STUFE_4_WAHL[art]][nr - 2]
		for f: String in wahl:
			var e: Dictionary = wahl[f]
			var text: Array = [tr(str(e["text"]))]
			if nr == 2:
				text.append(tr(str(W.TURM_STUFE_2_GRUND_TEXT[art])))
			if e.has("s3"):
				text.append(tr("Aus Stufe 3: %s") % tr(str(e["s3"])))
			if nr == 4:
				text.append(tr("Nur mit Irrtürmer und Paul."))
			var knoten := {"kurz": tr(str(e["name"])), "gruppe": "t%d" % nr, "id": f, "bild": _turm_bild(art, nr, f), "abschnitte": [
				[tr("Stufe %d · %s · %d Budget") % [nr, tr(str(e["name"])), preise[nr - 2]], Stil.GOLD, text],
				[tr("Stärken und Schwächen"), Stil.TEXT_BLASS, ["+ " + tr(str(e["stark"])), "– " + tr(str(e["schwach"]))]]]}
			if nr == 2:
				knoten["kenn"] = Color(str(W.TURM_KENNFARBE[e["kenn"]]))
			pfad.append(knoten)
	return {"name": tr(str(d["name"])), "kennung": d["name"], "unter": unter, "marke": "%d · [4]" % W.KOSTEN_TURM, "bild": _turm_bild(art, 1), "werte": w, "pfad": pfad}


## Verbund und Besatzung (Stufen v2) für einen Formturm, aus den Listen in werte.gd.
func _turm_verbund(art: String) -> Array:
	var W := Werte
	var z: Array = []
	if W.VERBUND_SCHIESSEND.has(art):
		z.append(tr("Stellung bis %d Felder daneben: Feuerleitung gibt gemeinsames Ziel und mehr Tempo, Plasmaleitung Pfützen bei Turmtreffern.") % W.VERBUND_FELDER)
	if W.VERBUND_SPAEHER.has(art):
		z.append(tr("Späher für den Turm bis %d Felder daneben: Der Turm beschießt das Ziel des Scharfschützen mit dessen Reichweite.") % W.VERBUND_FELDER)
	if W.BESATZUNG_TUERME.has(art):
		z.append(tr("Besatzung: Eine Truppe steigt ein und ist dort unverwundbar. Sie schießt nicht selbst – der Turm übernimmt ihre Eigenart und ihre Stufe-2-Wirkung."))
	return z


## Haupt- und Nebenpfad übers Kreuz als Abschnitt (Werte.PFAD_KREUZ).
func _kreuz_liste(art: String, pfade: Dictionary) -> Array:
	var z: Array = []
	for paar: String in Werte.PFAD_KREUZ[art]:
		var teile := paar.split("+")
		z.append("%s + %s: %s" % [tr(str(pfade[teile[0]]["name"])), tr(str(pfade[teile[1]]["name"])), tr(str(Werte.PFAD_KREUZ[art][paar]["text"]))])
	return [tr("Haupt- und Nebenpfad zusammen"), Stil.LEUCHT, z]


func _batteriekarte() -> Dictionary:
	var W := Werte
	var b: Dictionary = W.BATTERIE
	var w: Array = [[tr("Preis"), tr("%d, +%s %%") % [W.KOSTEN_BATTERIE, _z(W.KOSTEN_BATTERIE_PROZENT)]], [tr("Reichweite"), _z(b["reichweite"])], [tr("Schaden"), _z(b["schaden"])],
		[tr("Angriff alle"), _z(b["abklingzeit"]) + " s"], [tr("Fläche"), _z(b["flaeche"])], [tr("Plätze"), tr("%d Piloten") % b["plaetze"]]]
	var pfad: Array = [{"kurz": tr("Grund"), "bild": _batterie_bild(0), "abschnitte": [[tr("Was sie macht"), Stil.LEUCHT, [
		tr("Schießt weit, über Erdwälle hinweg und mit Flächenschaden."),
		tr("Feuert nur, solange alle %d Plätze mit Piloten besetzt sind.") % b["plaetze"],
		tr("Belegt mit ihrer Pilotenfabrik drei Felder ([T] dreht). Ausgebaut wird über die Pilotenfabrik."),
		tr("Ausbau: ein Hauptpfad bis Stufe 3, ein zweiter Pfad bis Stufe 2 (%d / %d).") % [W.KOSTEN_BATTERIE_NEBEN[0], W.KOSTEN_BATTERIE_NEBEN[1]]]]]}]
	# drei Pfade als Zeilen, je Stufe ein Knoten (Gruppe bp1 bis bp3); der Pfadname steht rechts hinter Stufe 3
	var bilder := {"kaliber": ["bat_k1", "bat_k2", "bat_k3"], "feuerfolge": ["bat_f1", "bat_f2", "bat_f3"], "bodenpersonal": ["bat_1", "bat_1", "bat_3"]}   # wie main.batterie_bild
	for i in 3:
		for name: String in W.BATTERIE_PFADE:
			var e: Dictionary = W.BATTERIE_PFADE[name]
			var st: Dictionary = e["stufen"][i]
			var farbe := Color(str(e["farbe"]))
			var kosten := tr("Als Hauptpfad %d, als Nebenpfad %d Budget.") % [W.KOSTEN_BATTERIE_STUFE[i], W.KOSTEN_BATTERIE_NEBEN[i]] if i < W.BATTERIE_NEBEN_MAX \
				else tr("Nur im Hauptpfad, %d Budget.") % W.KOSTEN_BATTERIE_STUFE[i]
			pfad.append({"kurz": tr(str(e["name"])) if i == 2 else "", "gruppe": "bp%d" % (i + 1), "id": name, "kenn": farbe, "bild": _batterie_bild(bilder[name][i]),
				"abschnitte": [["%s %d · %s" % [tr(str(e["name"])), i + 1, tr(str(st["name"]))], farbe, [tr(str(st["text"])), kosten]],
					[tr("Stärken und Schwächen"), Stil.TEXT_BLASS, ["+ " + tr(str(e["stark"])), "– " + tr(str(e["schwach"]))]]]})
	(pfad[0]["abschnitte"] as Array).append(_kreuz_liste("batterie", W.BATTERIE_PFADE))
	return {"name": tr("Batterie"), "kennung": "Batterie", "unter": tr("Railgun mit Pilotenfabrik"), "marke": "%d · [5]" % W.KOSTEN_BATTERIE, "bild": _batterie_bild(0), "werte": w, "pfad": pfad, "pfad_titel": tr("Ausbau – ein Hauptpfad bis Stufe 3, ein Nebenpfad bis Stufe 2")}   # sprache: fest (Kennung)


func _baue_daten() -> void:
	var W := Werte
	# Die Karten des Normalmodus zeigen dessen Standard (Economy B2), auch im Startmenü und im
	# Brakk-Modus (dort gelten die Grundwerte). Das Modell wird nur zum Lesen geladen und gleich wieder zurückgenommen.
	var b2_geliehen := W.modell_name == "" and W.lade_modell(W.STANDARD_MODELL) == ""
	var schleuder: Dictionary = W.SCHLEUDER
	var laser: Dictionary = W.LASER
	var TITEL := Stil.KUPFER
	var gegner: Array = [
		_gegner("hund", tr("ab Runde 1"), [
			tr("Schneller Nahkämpfer, kommt im Rudel."),
			tr("Beißt Bodentruppen. An Stellungen kommt er nicht heran.")], [
			tr("Stellungen am Weg, Bodentruppen dahinter."),
			tr("Plasmawerfer gegen dichte Rudel.")]),
		_gegner("sphaere", tr("ab Runde 3"), [
			tr("Fernkämpfer, schießt im Laufen."),
			tr("Schießt erst auf Stellungen, dann auf Fabriken und Batterien, zuletzt auf Bodentruppen."),
			tr("Schaden: %s an Truppen, %s an Gebäuden.") % [_z(W.GEGNER["sphaere"]["schaden_einheit"]), _z(W.GEGNER["sphaere"]["schaden"])],
			tr("Beim Schießen läuft sie nur mit %d %% Tempo.") % roundi(W.FERNKAMPF_GEFECHT_TEMPO * 100),
			tr("Schießt sich ein: Jeder Treffer auf ein Feld stärkt alle Sphären, die darauf schießen, bis +%d %% Schaden. Nach %s s ohne Treffer ist der Bonus weg.") % [roundi(W.EINSCHUSS_MAX * 100), _z(W.EINSCHUSS_SEK)],
			tr("Zerstörte Fabriken und Batterien fallen bis zum Rundenende aus.")], [
			tr("Scharfschützen: mehr Reichweite als die Sphäre."),
			tr("Eine bedrängte Stellung räumen: Das Einschießen gilt dem Feld."),
			tr("Fabriken nicht direkt an den Weg stellen."),
			tr("Der Reservepilot repariert Ausgefallenes.")]),
		_gegner("fahne", tr("ab Runde 6"), [
			tr("Macht seinen Trupp 30 % schneller. Er selbst fällt dadurch zurück."),
			tr("Seine Spur hält %s s und macht Gegner darauf ebenfalls 30 %% schneller.") % _z(W.FAHNE_SPUR_SEK),
			tr("Kämpft nicht, nimmt Checkpoints aber doppelt so schnell ein.")], [
			tr("Zuerst ausschalten: Dann läuft der Trupp wieder normal."),
			tr("Plasmagel bremst den Trupp, Zielmarkierung trifft ihn überall.")]),
		_gegner("sprenger", tr("ab Runde 8"), [
			tr("Sprengt den Erdwall, der eine große Abkürzung öffnet. Wälle in den ersten %d Feldern seines Wegs lässt er stehen.") % W.SPRENGER_MIN_WEG,
			tr("Dicke Mauern aus bloßen Erdwällen reißt er bis zu 4 Felder tief auf. Stellungen, Tore und Linien in Sprengrichtung verlieren nur ein Feld."),
			tr("Lohnt sich kein Erdwall, sprengt er eine Fabrik (%s s Ausfall) und trifft Bodentruppen daneben.") % _z(W.SPRENGER_FABRIK_SEK),
			tr("Am Ziel steht er %s s still und zündet. Fällt er vorher, gibt es keine Sprengung.") % _z(W.SPRENGER_ZUENDZEIT),
			tr("Er trägt ein Warnzeichen. Sein Ziel blinkt, sobald die Welle läuft.")], [
			tr("Vor dem Ziel abfangen: Er hält wenig aus."),
			tr("Erdwälle mit Turm halten stand, ein Wallpanzer übersteht eine Sprengung.")]),
		_gegner("rauch", tr("ab Runde 11"), [
			tr("Wirft Rauch auf die dichteste Gruppe von Stellungen, sonst auf einen Truppenhaufen."),
			tr("Truppen im Rauch schießen %s s lang nicht. Türme schießen weiter.") % _z(W.RAUCH_SEK),
			tr("Blind ist nur, wer selbst im Rauch steht. Hineinschießen geht.")], [
			tr("Türme, verteilte Stellungen, vorrückende Bodentruppen."),
			tr("Scharfschützen ab Stufe 2 sehen durch Rauch (Klarsicht). Ein markiertes Ziel treffen alle."),
			tr("Die Batterie mit Schwerer Ladung bläst Rauch weg.")]),
		_gegner("belagerung", tr("ab Runde 13"), [
			_panzer_text("belagerung"),
			tr("Dockt am ersten Erdwall an, der höchstens %d Erdwälle von einer Stellung oder einem Turm entfernt ist.") % W.ANDOCK_NAH,
			tr("Dann springt alle %s s eine Myr-Drohne auf den Wall, bis zu %d zugleich, höchstens %s s lang.") % [_z(W.ENTERER_ABSTAND), W.ENTERER_GLEICHZEITIG, _z(W.BELAGERUNG_SEK)],
			tr("Beim Andocken wirft die Wurf-Schleuder sofort auf die andere Seite."),
			tr("Danach rückt er selbst vor: %d %% mehr Leben, Nahkampf (%s Schaden), keine Drohnen mehr.") % [roundi(W.BELAGERUNG_VORSTOSS_BONUS * 100.0), _z(W.GEGNER["belagerung"]["vorstoss_schaden"])]], [
			tr("Schon unterwegs zerstören: Er ist langsam, aber sehr zäh."),
			tr("Laserstrahl und Zielmarkierung gegen zähe Einzelziele.")]),
		_gegner("schild", tr("ab Runde 9"), [
			_panzer_text("schild"),
			tr("Sein Schild lässt von vorn nur %d %% Schaden durch, auch bei Batterie, Plasma und Lanze.") % roundi(W.SCHILD_FRONT_FAKTOR * 100),
			tr("Er schützt auch Gegner direkt hinter ihm vor Fläche und Strahlen."),
			tr("Er zieht alles Feuer auf sich, egal welche Zielwahl."),
			tr("Er geht %s s vor seinem Trupp los. Von der Seite und von hinten trifft alles voll.") % _z(W.SCHILD_VORLAUF_SEK),
			tr("Mit Battlesphären im Trupp bleibt er knapp vor ihnen (%s Felder).") % _z(W.SCHILD_VORSPRUNG)], [
			tr("Stellungen und Türme seitlich am Gang oder hinter einer Kurve."),
			tr("Ein Lanzenturm am Ende des Gangs trifft ihn, sobald er abbiegt.")]),
		_gegner("sani", tr("ab Runde 14"), [
			tr("Kämpft nicht. Heilt alle %s s die Gegner im Umkreis von %s Feldern um %s Leben.") % [_z(W.GEGNER["sani"]["abklingzeit"]), _z(W.GEGNER["sani"]["reichweite"]), _z(W.GEGNER["sani"]["heilung"])],
			tr("Sich selbst heilt er nicht. Je Ziel zählen die %d nächsten Sanitäter voll, weitere weniger, ab dem %d. keiner mehr.") % [W.SANITAETER_STAPEL.count(1.0), W.SANITAETER_STAPEL.find(0.0) + 1]], [
			tr("Einzeln herausschießen: Zielmarkierung, Schwere Munition. Zielwahl „Stärkste“ hilft nicht, er hat wenig Leben."),
			tr("Flächenschaden auf den ganzen Trupp.")]),
		_gegner("schwarm", tr("ab Runde 12"), [
			_panzer_text("schwarm"),
			tr("Langsam und zäh. Besiegt zerfällt er in %d Myr-Drohnen, die am Boden weiterkämpfen.") % int(W.GEGNER["schwarm"]["zerfall"])], [
			tr("Flächenschaden, Doppelschuss und Frost gegen die Drohnen."),
			tr("Früh besiegen: Die Drohnen sind schnell.")]),
		_gegner("enterer", tr("ab Runde 12"), [
			tr("Aus dem Belagerungsturm läuft sie oben auf den Erdwällen. Aus dem Schwarmgeist kämpft sie am Boden."),
			tr("Greift Truppen in Stellungen an und legt Türme kurz lahm."),
			tr("Ohne Ziel springt sie ab und läuft zur Basis.")], [
			tr("Getrennte Wallstücke: Sie läuft nur über verbundene Erdwälle."),
			tr("Der Reservepilot repariert lahmgelegte Türme.")]),
		{"name": tr("Stein-Schleuder"), "unter": tr("steht in der Zone"), "marke": tr("ab Runde 5"), "marke_farbe": Stil.KUPFER, "bild": _figur(schleuder, 0),
			"werte": [[tr("Reichweite"), _z(schleuder["reichweite"])], [tr("auf Truppe"), _z(schleuder["schaden_einheit"])], [tr("auf Fabrik"), _z(schleuder["schaden_fabrik"])], [tr("Wurf alle"), _z(schleuder["abklingzeit"]) + " s"]],
			"abschnitte": [[tr("Was sie macht"), TITEL, [
				tr("Wirft Steine auf Stellungen und Fabriken im pinken Kreis. Der Schild der Zone schützt sie."),
				tr("Sonst trifft sie Haufen ab %d Bodentruppen.") % W.HAUFEN_MIN,
				tr("Ab Runde %d sind es zwei. Sie wechseln den Platz vor jeder Runde und alle %s s.") % [W.SPRENGER_AB_WELLE, _z(W.SCHLEUDER_UMZUG_SEK)],
				tr("Zerstörte Fabriken und Batterien fallen bis zum Rundenende aus.")]],
				[tr("Dagegen hilft"), GUT, [tr("Wichtiges außerhalb des Kreises bauen."), tr("Truppen nicht auf einem Haufen sammeln.")]]]},
		{"name": tr("Wurf-Schleuder"), "unter": tr("steht in der Zone"), "marke": tr("ab Runde 10"), "marke_farbe": Stil.KUPFER, "bild": _wurf_bild(),
			"werte": [[tr("Wurfweite"), _z(W.WURF["reichweite"])], [tr("je Wurf"), tr("%d Gegner") % W.WURF["rudel"]], [tr("Wurf alle"), _z(W.WURF["abklingzeit"]) + " s"]],
			"abschnitte": [[tr("Was sie macht"), TITEL, [
				tr("Wirft Vierertrupps über die Erdwälle: Hunde, Fahnenträger, Sprenger oder Rauchwerfer."),
				tr("Sie landen hinter der Mauer mit dem größten Umweg, gern nahe an einem Checkpoint. Den Landekreis siehst du erst in der Welle."),
				tr("Ohne echte Mauer wirft sie weiter (%s Felder). Über sehr dicke Mauern kommt ein Rudel Hunde dazu.") % _z(W.WURF["tasche_weit"]),
				tr("In einen rundum geschlossenen Kern wirft sie nicht."),
				tr("Ab Runde 14 sind es zwei.")]],
				[tr("Dagegen hilft"), GUT, [tr("Bodentruppen auch hinter der Mauer haben."), tr("Checkpoints hinter Erdwällen schützen.")]]]},
		{"name": tr("Laser"), "unter": tr("verteidigt die Zone"), "marke": tr("Runde %d") % W.LETZTE_RUNDE, "marke_farbe": Stil.KUPFER, "bild": _figur(laser, 0),
			"werte": [[tr("Leben"), _z(laser["leben"])], [tr("Reichweite"), _z(laser["reichweite"])], [tr("Schaden"), _z(laser["schaden"])], [tr("Angriff alle"), _z(laser["abklingzeit"]) + " s"]],
			"abschnitte": [[tr("Was er macht"), TITEL, [
				tr("Drei Laser verteidigen die Zone in der letzten Runde."),
				tr("Sie schießen nur auf Bodentruppen. Erdwälle geben Deckung."),
				tr("Der Strahl geht durch und trifft bis zu %d Truppen in einer Linie, jede weitere %d %% schwächer.") % [int(laser["ziele"]), roundi(float(laser["durchschlag"]) * 100.0)]]],
				[tr("Dagegen hilft"), GUT, [tr("Im Schutz der eigenen Erdwälle vorrücken."), tr("Truppen verteilen statt hintereinander aufreihen.")]]]},
	]

	var truppen: Array = [
		_truppe("technogunner", tr("Allrounder"), [
			tr("Schießt schnell auf mittlere Reichweite."),
			tr("Gut in Stellungen und am Boden zum Abfangen.")],
			[tr("+%s Reichweite. Schießt nur über Erdwälle, die mit seinem verbunden sind.") % _z(W.stellung_bonus(W.EINHEITEN["technogunner"]))]),
		_truppe("scharfschuetze", tr("weit und genau"), [
			tr("Größte Reichweite und hoher Schaden auf ein Ziel, aber langsam."),
			tr("Hält wenig aus und gehört in eine Stellung.")],
			[tr("+%s Reichweite. Schießt nur über Erdwälle, die mit seinem verbunden sind.") % _z(W.stellung_bonus(W.EINHEITEN["scharfschuetze"]))]),
		_truppe("plasmawerfer", tr("Flächenschaden"), [
			tr("Trifft alle Gegner im Umkreis des Ziels."),
			tr("Stark gegen Rudel, schwach gegen einzelne zähe Gegner.")],
			[tr("Keine Extra-Reichweite, aber freier Schuss über die verbundenen Erdwälle."),
				tr("Mit der Stufe-2-Karte Rückstoßdüse +%s Reichweite, dafür geht er in keine Stellung.") % _z(W.RUECKSTOSS_REICHWEITE)]),
	]
	truppen.append(_held_karte("brakk", tr("Kommandant Brakk"), tr("Held, einmal pro Partie"), W.KOSTEN_KOMMANDANT, [
		tr("Holt Checkpoints %s-mal so schnell zurück. Fällt er, kommt er zur nächsten Runde wieder.") % _z(W.KOMMANDANT["cp_faktor"])]))
	truppen.append(_held_karte("sonde7", tr("Sonde 7"), tr("Figur von Sonde 7, einmal je Partie"), W.KOSTEN_KOMMANDANT, [
		tr("Fällt sie, kommt sie zur nächsten Runde wieder.")]))
	truppen.append(_held_karte("irrtuermer", tr("Irrtürmer"), tr("Figur des Irrtürmers, einmal je Partie"), W.KOSTEN_KOMMANDANT, [
		tr("Fällt er, kommt er zur nächsten Runde wieder.")]))
	truppen.append(_held_karte("paul", tr("Paul"), tr("Figur von Paul, einmal je Partie"), W.PAUL_FIGUR_PREIS, [
		tr("Besiegte Gegner lassen Kleingeld liegen (halbe Prämie). Paul hebt es auf."),
		tr("Goldene Munition und jede Beförderung (+%d %%) stärken auch seine Münzen.") % roundi(float(W.FIGUR_PAUL["je_titel"]) * 100.0),
		tr("Steht er, öffnet [8] seine Bauten. Er läuft hin und baut selbst (%s s).") % _z(W.FIGUR_PAUL["bauzeit"]),
		tr("Fällt er, kommt er zur nächsten Runde wieder.")]))
	var pilot: Dictionary = W.EINHEITEN["pilot"]
	truppen.append({"name": tr("Pilot"), "unter": tr("bemannt Batterien"), "marke": tr("Pilotenfabrik"), "marke_farbe": Stil.LEUCHT, "bild": _figur(pilot),
		"werte": [[tr("Leben"), _z(pilot["leben"])], [tr("Tempo"), _z(pilot["tempo"])]],
		"abschnitte": [[tr("Was er macht"), Stil.LEUCHT, [
			tr("Kämpft nicht. Kommt aus der Pilotenfabrik der Batterie."),
			tr("Bemannt die nächste Batterie mit freiem Platz und wartet sonst an der Fabrik."),
			tr("Reservepilot (Batterie, Bodenpersonal ab Stufe 1): rückt nach, wenn einer fehlt. Sonst repariert er Fabriken, Batterien und Türme in je %s s.") % _z(W.REPARATUR_SEK)]]]})

	var ui := Werte.NEU + "ui/"
	var bauten: Array = [
		{"name": tr("Fabrik"), "unter": tr("baut Truppen"), "marke": "%d · [1]" % W.KOSTEN_FABRIK, "bild": _einzel(Werte.NEU + "gebaeude/fabrik_grund.png", Vector2(64, 64)),
			"werte": [[tr("Preis"), str(W.KOSTEN_FABRIK)], [tr("jede weitere"), tr("+%s %%") % _z(W.KOSTEN_FABRIK_PROZENT)], [tr("Truppen"), str(W.MAX_JE_FABRIK)], [tr("Leben"), _z(W.LEBEN_FABRIK)]],
			"abschnitte": [[tr("Was sie macht"), Stil.LEUCHT, [
				tr("Hält bis zu %d Truppen am Leben. Welche, wählst du in ihrem Fenster.") % W.MAX_JE_FABRIK,
				tr("Versperrt den Weg wie ein Erdwall, aber nicht die Sicht."),
				tr("Braucht als Ausgang ein freies Feld oder Tor direkt daneben. Ohne Ausgang (rotes Kreuz) besetzt sie nur direkt anliegende Stellungen."),
				tr("Sphären, Schleudern und Sprenger legen sie still. Nahkämpfer greifen sie nicht an.")]],
				[tr("Ausbau"), Stil.GOLD, [
				tr("Stufe 1 (%d): feste Truppe, dafür eine mehr.") % W.KOSTEN_STUFE[0],
				tr("Stufe 2 (%d) und Stufe 3 (%d): siehe Reiter Truppen.") % [W.KOSTEN_STUFE[1], W.KOSTEN_STUFE[2]]]]]},
		{"name": tr("Erdwall"), "unter": tr("lenkt den Gegnerweg"), "marke": "%d · [2]" % W.KOSTEN_WALL, "bild": _einzel(ui + "bau_wall.png", Vector2(32, 32)),
			"werte": [[tr("Preis"), str(W.KOSTEN_WALL)], [tr("Leben"), _z(W.LEBEN_WALL)], [tr("ab Runde"), str(W.WAELLE_AB_WELLE)]] + ([[tr("Nachschub"), tr("%d je Runde") % W.NACHSCHUB_WAELLE]] if W.NACHSCHUB_WAELLE > 0 else []),
			"abschnitte": [[tr("Was er macht"), Stil.LEUCHT, [
				tr("Gegner nehmen den kürzesten freien Weg zur Basis. Erdwälle machen ihn länger."),
				tr("Nur ohne freien Weg reißen sie Erdwälle ein."),
				tr("Maustaste halten zieht eine Reihe. Während der Welle sind keine neuen Erdwälle möglich."),
				tr("Trägt Stellung, Turm, Tor, Wallpanzer und den Energieschild der Batterie.")]]] + _nachschub_abschnitt()},
		{"name": tr("Stellung"), "unter": tr("Ausbau eines Erdwalls"), "marke": "%d · [3]" % W.KOSTEN_STELLUNG, "bild": _einzel(ui + "bau_stellung.png", Vector2(32, 32)),
			"werte": [[tr("Preis"), str(W.KOSTEN_STELLUNG)], [tr("Platz"), tr("1 Truppe")]] + ([[tr("Nachschub"), tr("%d je Runde") % W.nachschub_stellungen()]] if W.nachschub_stellungen() > 0 else []),   # je Anführer
			"abschnitte": [[tr("Was sie macht"), Stil.LEUCHT, [
				tr("Eine Truppe schießt von oben über die verbundenen Erdwälle. Fremde Wallstücke versperren die Sicht."),
				tr("Mehr Reichweite: Technogunner +%s, Scharfschütze +%s, Plasmawerfer +%s.") % [_z(W.stellung_bonus(W.EINHEITEN["technogunner"])), _z(W.stellung_bonus(W.EINHEITEN["scharfschuetze"])), _z(W.stellung_bonus(W.EINHEITEN["plasmawerfer"]))],
				tr("Kein Schuss zwischen Erdwällen hindurch, die sich nur an der Ecke berühren."),
				tr("Wachposten: Auf einem Erdwall ohne Nachbarn +%s Reichweite.") % _z(W.WACHPOSTEN_BONUS),
				tr("Gefährlich sind Sphären, Schleudern, Rauch und Myr-Drohnen. Andere Nahkämpfer kommen nicht heran."),
				tr("Auch in der Welle baubar, solange kein Gegner in der Nähe ist.")]]] + _nachschub_abschnitt()},
		_mg_karte(),   # MG-Stellung (Sonde 7)
		_turmkarte("geschuetz", []),
		_turmkarte("frost", [tr("Lange Ecke: Der Turm steht im Knick, beide Arme sind mindestens 2 Erdwälle lang."),
			tr("Gut gegen Fahnenträger und schnelle Rudel.")]),
		_turmkarte("funk", [tr("Je mehr Stellungen im Umkreis, desto mehr lohnt er sich.")]),
		_turmkarte("lanze", [tr("Klammer: drei Erdwälle in einer Linie, an beiden Enden biegt die Mauer zur selben Seite ab (⊐). Der Turm steht in der Mitte."),
			tr("Am stärksten an langen, geraden Gängen.")]),
		_pliplop_karte(),   # PliPlop 3cK (Irrtürmer)
		_truppenturm_karte(),
		_turmkarte("heil", [tr("Treppe: drei Erdwälle schräg hintereinander, der Turm in der Mitte. Weitere Erdwälle stören nicht, solange keine andere Form passt."),
			tr("Wer überlebt, muss nicht nachgebaut werden.")]),
		{"name": tr("Schildgenerator"), "unter": tr("Großbau in einer Zitadelle"), "marke": "%d · [4]" % W.KOSTEN_GENERATOR, "bild": {"tex": _lade(Werte.NEU + TurmBild.SCHILD_BLATT), "zelle": Vector2(64, 64), "reihe": 0, "n": 4} if ResourceLoader.exists(Werte.NEU + TurmBild.SCHILD_BLATT) else _einzel(Werte.NEU + "tuerme/schild.png", Vector2(64, 64)),
			"werte": [[tr("Preis"), str(W.KOSTEN_GENERATOR)], [tr("Felder"), "1"], [tr("Zitadelle"), tr("%d–%d Felder") % [W.HOF_MIN, W.HOF_MAX]], [tr("Schutz"), tr("%d %%") % roundi(W.KUPPEL_SCHUTZ * 100)]],
			"abschnitte": [[tr("Was er macht"), Stil.LEUCHT, [
				tr("Zitadelle: freie Felder, rundum von Erdwällen eingeschlossen (Tore zählen mit, Ecken sind egal). [4] auf ein Feld darin baut den Generator."),
				tr("Stufe I: bis 2×2 Felder innen (8 Erdwälle). Stufe II: bis 4×4 (16). Stufe III: bis 6×6 (24), ab Welle %d.") % W.ZITADELLE_III_AB_WELLE,
				tr("Ausbau: größeren Ring bauen, alten abreißen. Der Generator bleibt, die Kuppel wächst mit."),
				tr("Seine Kuppel reicht ein Feld über den Ring hinaus. Truppen darunter nehmen %d %% weniger Schaden.") % roundi(W.KUPPEL_SCHUTZ * 100),
				tr("Steine prallen an ihr ab. Schleudern und Rauchwerfer suchen sich Ziele außerhalb."),
				tr("Bricht der Ring, erlischt sie, bis er wieder geschlossen ist. Je Zitadelle ein Generator.")]],
				[tr("Dagegen spricht"), SCHLECHT, [tr("– teuer, bindet Platz und Erdwälle")]]]},
		{"name": tr("Wallpanzer"), "unter": tr("Ausbau eines Erdwalls"), "marke": "%d · [7]" % W.KOSTEN_PANZER, "bild": _einzel(ui + "bau_panzer.png", Vector2(32, 32)),
			"werte": [[tr("Preis"), str(W.KOSTEN_PANZER)]],
			"abschnitte": [[tr("Was er macht"), Stil.LEUCHT, [
				tr("Die erste Sprengung reißt nur den Wallpanzer weg. Erst die zweite trifft den Erdwall."),
				tr("Sprengungen in die Tiefe enden an ihm."),
				tr("Geht zusammen mit Stellung, Turm und Tor.")]]]},
		{"name": tr("Tor"), "unter": tr("Ausbau eines Erdwalls"), "marke": "%d · [6]" % W.KOSTEN_TOR, "bild": _einzel(ui + "bau_tor.png", Vector2(32, 32)),
			"werte": [[tr("Preis"), str(W.KOSTEN_TOR)]],
			"abschnitte": [[tr("Was es macht"), Stil.LEUCHT, [
				tr("Durchgang nur für eigene Truppen. Für Gegner ein Erdwall."),
				tr("Direkt an einer Fabrik ist es ihr Ausgang."),
				tr("Kürzere Wege für deine Truppen zum Abfangen und zu Checkpoints."),
				tr("Fabriken lassen sich damit in einer Zitadelle einschließen.")]]]},
		_batteriekarte(),
	]

	var regeln: Array = [
		{"name": tr("Budget"), "unter": tr("woher das Geld kommt"), "marke": tr("Regeln"), "marke_farbe": Stil.TEXT_BLASS, "bild": {"symbol": "muenze", "farbe": Stil.GOLD},
			"werte": [[tr("Start"), str(W.START_BUDGET)], [tr("Leben"), str(W.START_LEBEN)], [tr("Abriss"), tr("%d %% zurück") % int(W.ERSTATTUNG * 100)], _zins_feld()],
			"abschnitte": _budget_abschnitte()},
		{"name": tr("Verhalten"), "unter": tr("so entscheiden deine Truppen selbst"), "marke": tr("Regeln"), "marke_farbe": Stil.TEXT_BLASS, "bild": _figur(W.EINHEITEN["technogunner"]),
			"werte": [[tr("je Fabrik"), tr("%d (St. 1: %d)") % [W.MAX_JE_FABRIK, W.MAX_JE_FABRIK + 1]], [tr("Nachbau"), _z(W.PRODUKTION_SEK) + " s"], [tr("Endkampf"), tr("%d je Fabrik") % W.MAX_JE_FABRIK_ENDKAMPF]],
			"abschnitte": [
				[tr("Nachschub"), Stil.LEUCHT, [
					tr("Fällt eine Truppe, baut ihre Fabrik nach %s s kostenlos eine neue.") % _z(W.PRODUKTION_SEK),
					tr("Freie Stellungen füllen sich von selbst, solange der Weg frei ist."),
					tr("Stellungen zuweisen: Fabrik anklicken, Maustaste halten und auf die Stellung ziehen.")]],
				[tr("Im Kampf"), Stil.LEUCHT, [
					tr("In der Stellung schießen sie über die verbundenen Erdwälle, am Boden fangen sie Gegner ab."),
					tr("Sie treffen nur Gegner in Reichweite und Sicht. Wen zuerst, stellst du an der Fabrik ein (Zielwahl)."),
					tr("Durchgebrochene Gegner verfolgen sie nicht. Dafür brauchst du Stellungen und Türme weiter hinten."),
					tr("Am Rundenende verlassen Truppen ohne Ziel ihre Stellung und jagen die letzten Gegner.")]],
				[tr("Checkpoints"), Stil.LEUCHT, [tr("Je verlorenem Checkpoint holt ihn eine Bodentruppe zurück.")]],
				[tr("Tipp"), Stil.TEXT_BLASS, [tr("Klick auf eine Truppe zeigt ihre Reichweite und ihre toten Winkel.")]]]},
		{"name": tr("Checkpoints"), "unter": tr("zwei Fahnen auf dem Gegnerweg"), "marke": tr("ab Runde %d") % W.CHECKPOINTS_AB_WELLE, "marke_farbe": Stil.KUPFER, "bild": _einzel(Werte.NEU + "gebaeude/checkpoint.png", Vector2(48, 48)),
			"werte": [[tr("Einnahme"), _z(W.EINNAHME_SEK) + " s"], [tr("Zurück", "checkpoint"), _z(W.RUECKEROBERUNG_SEK) + " s"], [tr("Bonus"), "+%d" % W.BONUS_JE_CHECKPOINT] if W.BONUS_JE_CHECKPOINT > 0 else [tr("Zinsen"), tr("nur Anteil") if W.ZINS_CP_FAKTOR else "–"]],
			"abschnitte": [[tr("Regeln"), Stil.LEUCHT, [
				tr("Der Gegnerweg führt durch beide, einnehmbar sind sie ab Runde %d. Ihre Lage und die der Basis wechseln von Partie zu Partie.") % W.CHECKPOINTS_AB_WELLE,
				tr("Gegner bleiben stehen, bis sie ihn eingenommen haben. Dann startet die nächste Welle dort."),
				tr("Eine Bodentruppe holt ihn zurück, aber nur während der Welle und kurz danach."),
				_checkpoint_geld_text()]]]},
		{"name": tr("Zone und HQ"), "unter": tr("die drei linken Spalten"), "marke": tr("Runde %d") % W.LETZTE_RUNDE, "marke_farbe": Stil.KUPFER, "bild": _einzel(Werte.NEU + "gebaeude/myr_hq_gross.png", Vector2(128, 128)),
			"werte": [[tr("HQ-Leben"), _z(W.hq_leben())], [tr("Abstand"), tr("%d Felder") % W.ZONE_ABSTAND]],
			"abschnitte": [[tr("Regeln"), Stil.LEUCHT, [
				tr("In der Zone kannst du nicht bauen. Bis zur letzten Runde schützt sie ein Schild."),
				tr("Deine Truppen halten Abstand zu ihr."),
				tr("Runde %d: Nach der Welle fällt der Schild, und der Gegenangriff beginnt. Das HQ muss fallen.") % W.LETZTE_RUNDE,
				tr("Gegner kommen dann ohne Ende. Je Fabrik kämpfen bis zu %d Truppen, nur eine bleibt in Stellung.") % W.MAX_JE_FABRIK_ENDKAMPF,
				tr("Ausgefallene Gebäude laufen im Gegenangriff nach einiger Zeit wieder an."),
				tr("Bauen und Ausbauen geht weiter, nur keine neuen Erdwälle.")]]]},
		# Gelände mit Wirkung auf eigenen Karten aus dem Szenario-Editor
		{"name": tr("Gelände"), "kennung": "Gelände", "unter": tr("auf eigenen Karten"), "marke": tr("Szenario"), "marke_farbe": Stil.LEUCHT, "bild": _einzel(Werte.NEU + "kulisse/felsen.png", Vector2(96, 64)),   # sprache: fest (Kennung)
			"werte": [[tr("Anhöhe"), tr("+%s Reichweite") % _z(W.ANHOEHE_BONUS)], [tr("Sumpf"), tr("%d %% Tempo") % roundi(W.SUMPF_TEMPO * 100.0)], [tr("Erzader"), tr("+%d je Runde") % W.ERZ_BONUS]],
			"abschnitte": [[tr("Gesperrt"), Stil.TEXT_BLASS, [
				tr("Fels und Wasser: nicht begehbar, nicht bebaubar, unzerstörbar. Fels versperrt die Sicht, Wasser nicht.")]],
				[tr("Mit Wirkung (begehbar)"), Stil.LEUCHT, [
				tr("Anhöhe: +%s Reichweite für alle darauf, auch für Gegner, nicht für Batterien.") % _z(W.ANHOEHE_BONUS),
				tr("Sumpf: alle laufen mit %d %% Tempo, mit Frost nie unter %d %%. Nicht bebaubar.") % [roundi(W.SUMPF_TEMPO * 100.0), roundi(W.SUMPF_MIN_TEMPO * 100.0)],
				tr("Brücke: Weg über Wasser, nicht bebaubar."),
				tr("Ruine: Truppen nehmen %d %% weniger Schaden von Sphären, Schleudern und Lasern. Bebaubar nur mit Erdwällen (je %d).") % [roundi(W.RUINE_DECKUNG * 100.0), W.RUINE_KOSTEN_WALL],
				tr("Wald: versperrt die Sicht, hineinschießen geht. Battlesphären sehen Truppen darin erst aus %s Feldern. Nicht bebaubar.") % _z(W.WALD_SICHT),
				tr("Erzader: Fabrik oder Turm darauf bringt +%d Budget je Runde.") % W.ERZ_BONUS,
				tr("Eis: alle laufen mit %d %% Tempo. Bebaubar.") % roundi(W.EIS_TEMPO * 100.0),
				tr("Minenfeld: %d Schaden für den ersten Gegner darauf, jede Runde neu. Nicht bebaubar.") % roundi(W.MINE_SCHADEN)]]]},
	]

	# Gelände nur, wo es welches gibt – laufende Karte mit Gelände oder Szenario-Editor, nie im Startmenü
	if not _mit_gelaende():
		regeln = regeln.filter(func(e: Dictionary) -> bool: return _kennung(e) != "Gelände")
	regeln = _eliten_karte() + regeln   # nur in einer Partie mit Elite-Akten, dann vorn

	if b2_geliehen:
		W.modell_zuruecksetzen()   # B2 nur zum Lesen – die laufenden Regeln bleiben unberührt
	# Normalmodus (Gegner, Truppen, Bauten, Regeln, Anführer) und Brakk-Mode (Brakk, Irrtürmer, Sonde 7, Ringe)
	# die Karten „Befehl 24 · …“ stehen im Hangar (Akten)
	_daten = [gegner, truppen, bauten, regeln, _anfuehrer_karten(), _held_karten("brakk"), _held_karten("irrtuermer"), _held_karten("sonde7"), _ring_karten(), _held_karten("paul")]
	for i in _wahl.size():
		_wahl[i] = clampi(_wahl[i], 0, maxi(0, (_daten[i] as Array).size() - 1))


## Karte „Eliten und Bosse“ (Reiter Regeln), solange die laufende Partie Elite-Akte hat (Elitewellen, Phantom-Modus):
## je aufgedecktem Akt Special und Boss mit den langen Texten, künftige Akte „noch unbekannt“. Sonst leer.
func _eliten_karte() -> Array:
	var sp := get_tree().current_scene if is_inside_tree() else null
	if sp == null or sp.get("_menue") != null or not (sp.get("elitewellen") is EliteWellen):
		return []
	var ew: EliteWellen = sp.get("elitewellen")
	var st := ew.leiste()
	if st.is_empty():
		return _myriaden_karte(sp.get("eliteansage"))
	var bosse: Array = st["bosse"]
	var abschnitte: Array = [[tr("Bosse"), Stil.KUPFER, [tr("Bosse laufen an Bodentruppen vorbei; nur der Spawner-Hund kämpft.")]]]
	var bild_typ := "hund"
	for i in (st["akte"] as Array).size():
		var a: Dictionary = st["akte"][i]
		var von := int(a["start"])
		var bis := von + int(a["laenge"]) - 1
		var typ := str(a["typ"])
		if not Werte.ELITE_AKTE.has(typ):
			abschnitte.append([tr("Akt %d · Runde %d–%d") % [i + 1, von, bis], Stil.TEXT_BLASS, [tr("noch unbekannt")]])
			continue
		var info: Dictionary = Werte.ELITE_AKTE[typ]
		var zeilen: Array = ["%s: %s" % [tr(str(info["special_name"])), tr(str(info["special_text"]))]]   # sprache: fest
		if bosse.has(bis) or not ew.phantom():   # Phantom: der Boss nur, wenn der Angreifer ihn geplant hat
			zeilen.append(tr("Boss in Runde %d: %s – %s") % [bis, tr(str(info["boss"])), tr(str(info["boss_text"]))])
		abschnitte.append([tr("Akt %d: %s · Runde %d–%d") % [i + 1, tr(str(info["name"])), von, bis], Stil.KUPFER, zeilen])
		if von <= int(st["aktuell"]):
			bild_typ = typ
	return [{"name": tr("Eliten und Bosse"), "kennung": "Eliten", "unter": tr("Akte dieser Partie"), "marke": tr("Elitewellen"), "marke_farbe": Stil.KUPFER,   # sprache: fest (Kennung)
		"bild": _figur(Werte.GEGNER[bild_typ]), "abschnitte": abschnitte}]


## Normales Spiel: Karte „Eliten“ mit den Eliterunden und dem langen Text samt Konter (Werte.ELITE_ANSAGE).
func _myriaden_karte(ea: Variant) -> Array:
	if not (ea is EliteAnsage):
		return []
	var liste: Array = []   # je Elite [erste Runde, Typ, alle Runden]
	for e: Array in (ea as EliteAnsage).eliten():
		for typ in Werte.elite_typen(int(e[0])):
			var i := liste.find_custom(func(l: Array) -> bool: return l[1] == typ)
			if i < 0:
				liste.append([e[0], typ, [e[0]]])
			else:
				(liste[i][2] as Array).append(e[0])
	if liste.is_empty():
		return []
	var abschnitte: Array = []
	for e: Array in liste:
		var f := str(Werte.ELITE_FAEHIGKEIT[e[1]])
		var titel := tr("Runde %s: %s") % [", ".join(PackedStringArray((e[2] as Array).map(func(r: int) -> String: return str(r)))), tr(str(Werte.ELITE_NAMEN[f]))]
		abschnitte.append([titel, Stil.KUPFER, [tr(str(Werte.ELITE_ANSAGE[f]))]])
	return [{"name": tr("Eliten"), "kennung": "Eliten", "unter": tr("Verstärkte Gegner mit einer Fähigkeit"), "marke": tr("Elite"), "marke_farbe": Stil.KUPFER,   # sprache: fest (Kennung)
		"bild": _figur(Werte.GEGNER[str(liste[0][1])]), "abschnitte": abschnitte}]


## Öffnet die Übersicht auf der Karte „Eliten und Bosse“ (Klick auf die Elite-Ansage im HUD).
func zeige_eliten() -> void:
	visible = true
	var i := (_daten[3] as Array).find_custom(func(e: Dictionary) -> bool: return _kennung(e) == "Eliten")
	if i < 0:
		return
	_modus = 0
	_reiter = 3
	_letzter[0] = 3
	_wahl[3] = i
	_scroll = 0.0
	queue_redraw()


func _mit_gelaende() -> bool:
	var sp := get_tree().current_scene if is_inside_tree() else null
	if sp == null or sp.get("_menue") != null:
		return false
	var k: Variant = sp.get("karte")
	return sp.get("szenario_editor") != null or (k is Karte and not (k as Karte).boden.is_empty())


## Nachschub der Bauphase (B2) als Abschnitt – leer ohne Nachschub.
func _nachschub_abschnitt() -> Array:
	var W := Werte
	if W.NACHSCHUB_WAELLE <= 0 and W.nachschub_stellungen() <= 0:   # Gratis-Stellungen je Anführer
		return []
	var z: Array = []
	if W.NACHSCHUB_WAELLE > 0:
		z.append(tr("Jede Bauphase ab Runde %d: %d Erdwälle gratis%s.") % [W.WAELLE_AB_WELLE, W.NACHSCHUB_WAELLE, tr(" – ungenutzte verfallen") if W.NACHSCHUB_WAELLE_VERFALLEN else ""])
	if W.nachschub_stellungen() > 0:
		z.append(tr("Dazu %d Stellung gratis – nicht genutzte werden angespart.") % W.nachschub_stellungen())
	return [[tr("Nachschub"), Stil.GOLD, z]]


## Zinsen als Feld – mit Staffel der höchste Satz, sonst der Deckel.
func _zins_feld() -> Array:
	var W := Werte
	if not W.ZINS_STAFFEL.is_empty():
		return [tr("Zinsen bis"), tr("%d %%") % roundi(float(W.ZINS_STAFFEL[0][1]) * 100.0)]
	return [tr("Zinsen max."), "+%d" % (W.ZINS_STUFEN * W.ZINS_JE_SCHRITT)]


## Staffel in Worten, z. B. „20 % auf die ersten 100, 10 % bis 200, 5 % bis 400, darüber 1 %“.
func _staffel_text() -> String:
	var teile: Array = []
	var st: Array = Werte.ZINS_STAFFEL
	for i in st.size():
		var satz := tr("%s %%") % _z(float(st[i][1]) * 100.0)
		if i == 0:
			teile.append(tr("%s auf die ersten %d") % [satz, int(st[i][0])])
		elif i == st.size() - 1 and int(st[i][0]) >= 99999:
			teile.append(tr("darüber %s") % satz)
		else:
			teile.append(tr("%s bis %d") % [satz, int(st[i][0])])
	return ", ".join(PackedStringArray(teile))


## Was ein Checkpoint am Rundenende bringt (B2: kein Gold, aber Zinsen nur im eigenen Anteil).
func _checkpoint_geld_text() -> String:
	var W := Werte
	if W.BONUS_JE_CHECKPOINT > 0:
		return tr("Jeder Checkpoint, der am Rundenende dir gehört, bringt +%d Budget.") % W.BONUS_JE_CHECKPOINT
	if W.ZINS_CP_FAKTOR:
		return tr("Kein Gold, aber ab Runde %d gibt es Zinsen nur im Anteil der Checkpoints, die dir am Rundenende gehören.") % W.CHECKPOINTS_AB_WELLE
	return tr("Gold bringen sie nicht.")


## Budget-Karte nach den Regeln, die gerade gelesen werden (B2: Beute, Zinsstaffel, Rundenwert).
func _budget_abschnitte() -> Array:
	var W := Werte
	var ende: Array = []
	if W.PRAEMIE_AM_ENDE:
		ende.append(tr("Beute: Besiegte Gegner legen ihre Prämie × %s hinein, Klone nichts. Jedes verlorene Leben kostet %d %% davon, höchstens %d %%.") % [
			_z(W.PRAEMIE_FAKTOR), roundi(W.BEUTE_ABZUG_JE_LEBEN * 100.0), roundi(W.BEUTE_ABZUG_MAX * 100.0)])
	if not W.ZINS_STAFFEL.is_empty():
		ende.append(tr("Zinsen auf den Kontostand: %s.") % _staffel_text())
		if W.ZINS_LECK_SPERRE:
			ende.append(tr("Keine Zinsen in einer Runde mit verlorenem Leben."))
		if W.ZINS_CP_FAKTOR:
			ende.append(tr("Ab Runde %d Zinsen nur im Anteil der Checkpoints, die dir gehören.") % W.CHECKPOINTS_AB_WELLE)
	else:
		ende.append(tr("Zinsen: je volle %d übriges Budget +%d, höchstens +%d (ab %d Budget).") % [W.ZINS_SCHRITT, W.ZINS_JE_SCHRITT, W.ZINS_STUFEN * W.ZINS_JE_SCHRITT, W.ZINS_STUFEN * W.ZINS_SCHRITT])
	if not W.BONUS_LISTE.is_empty():
		var erst := W.wellen_bonus(1)
		var letzt := W.wellen_bonus(W.LETZTE_RUNDE)
		ende.append((tr("Zuletzt der Rundenwert: %d je Runde") % erst) + (tr(" (Runde %d: %d).") % [W.LETZTE_RUNDE, letzt] if letzt != erst else "."))
	else:
		ende.append(tr("Rundenbonus: %d + %d × Rundennummer (nach Runde 5 also %d).") % [W.BONUS_JE_WELLE, W.BONUS_ZUWACHS, W.wellen_bonus(5)])
	if W.BONUS_JE_CHECKPOINT > 0:
		ende.append(tr("Checkpoints: +%d je Checkpoint, der dir am Rundenende gehört.") % W.BONUS_JE_CHECKPOINT)
	var a: Array = [[tr("Am Rundenende") if W.PRAEMIE_AM_ENDE else tr("Nach jeder Runde"), Stil.GOLD, ende]]
	if not W.PRAEMIE_AM_ENDE:
		a.append([tr("Während der Runde"), Stil.GOLD, [tr("Jeder besiegte Gegner bringt sofort seine Prämie (steht auf seiner Karte). Klone geben nichts.")]])
	var aus: Array = [
		tr("Jede weitere Fabrik kostet %s %% mehr als die vorige.") % _z(W.KOSTEN_FABRIK_PROZENT),
		tr("Abriss (Rechtsklick): Neues aus dieser Bauphase gibt alles zurück, Älteres %d %%.") % int(W.ERSTATTUNG * 100)]
	if W.STARTPAKET_WAELLE > 0 or W.WAELLE_AB_WELLE > 1:
		aus.append(tr("Runde 1: nur Fabriken. Erdwälle gibt es ab Runde %d – die ersten %d davon gratis.") % [W.WAELLE_AB_WELLE, W.STARTPAKET_WAELLE])
	a.append([tr("Ausgaben"), Stil.LEUCHT, aus])
	a.append_array(_nachschub_abschnitt())
	if not W.ZINS_STAFFEL.is_empty():
		a.append([tr("Tipp"), Stil.TEXT_BLASS, [tr("+ Polster halten: Die ersten %d bringen die höchsten Zinsen.") % int(W.ZINS_STAFFEL[0][0]),
			tr("– Ein verlorenes Leben kostet Beute und Zinsen dieser Runde.")]])
	else:
		a.append([tr("Tipp"), Stil.TEXT_BLASS, [tr("+ Bis %d Budget lohnt Sparen – darüber wachsen die Zinsen nicht mehr.") % (W.ZINS_STUFEN * W.ZINS_SCHRITT)]])
	return a


## Figur Paul – Münzschnipsen, Schmiergeld, Koffer-Wurf, Reality Shift, selbst bauen.
## Daten eines Helden, wie er im Normalmodus auf Stufe 1 dasteht (vgl. Kommandant.einrichten_kommandant).
func _held_daten(id: String) -> Dictionary:
	var d: Dictionary = (Werte.FIGUREN[id] if Werte.FIGUREN.has(id) else Werte.KOMMANDANT).duplicate()
	if not Werte.FIGUREN.has(id):
		d.merge(Werte.FIGUR_BRAKK, true)
	d.merge(d.get("normal", {}), true)
	d["schaden"] = float(d["schaden"]) * float(Werte.HELD_STUFEN["grund"])
	return d


## Karte eines Helden (Normalmodus): oben er selbst und seine Fähigkeiten als Symbole, darunter nur der Text des angeklickten.
func _held_karte(id: String, name: String, unter: String, preis: int, eigenes: Array) -> Dictionary:
	var d := _held_daten(id)
	var steuerung: Array = [tr("Kämpft von selbst. Anklicken oder [C], dann: Klick = hinlaufen, halten = führen.")]
	if float(d["wall_bonus"]) > 0.0:
		steuerung.append(tr("Klick auf einen Erdwall: Er klettert hinauf."))
	steuerung.append(tr("Emblem unten am Rand: „Ausbilden“ und Helden-Karten. Freie Karten sammeln sich."))
	steuerung.append(tr("EXP je überlebter Runde. Eigene Kills geben bis %d %% dazu, mit Q, E und R doppelt.") % roundi(float(Werte.HELD_STUFEN["kill_hoechst"]) * 100.0))
	steuerung.append(tr("Jede Stufe: +%d %% Schaden, +%d %% Leben.") % [roundi(float(Werte.HELD_STUFEN["schaden_je"]) * 100.0), roundi(float(Werte.HELD_STUFEN["leben_je"]) * 100.0)])
	var pfad: Array = [{"kurz": tr("Held"), "bild": _brustbild(_ohne_rand(_figur(d), [0])), "abschnitte": [[tr("Im normalen Spiel"), Stil.LEUCHT, steuerung + eigenes]]}]
	for p: String in HeldStufen.PLAETZE:
		var f := HeldStil.platz(id, p)
		pfad.append({"kurz": HeldStil.TASTE[p] if HeldStil.TASTE[p] != "" else (tr("Aura") if p == "aura" else tr("Normal")),
			"bild": _held_symbol((HeldStil.SYMBOL_HELDEN.find(id) * 5 + HeldStufen.PLAETZE.find(p))),
			"abschnitte": [[tr(str(f[0])) + " · " + tr("Stufe %d") % HeldStufen.frei_ab(p), HeldStil.akzent(id), [tr(str(f[1]))]], _held_wahl(id, p)]})
	var meister: Array = Werte.HELD_MEISTER[id]["finale"]
	pfad.append({"kurz": tr("Stufe %d") % HeldStufen.karte_ab("finale"), "bild": _held_symbol(HeldStil.SYMBOL_HELDEN.size() * 5 + HeldStil.MEISTERSTUECKE.find(meister[0]["id"])),
		"abschnitte": [_held_wahl(id, "finale")]})
	return {"name": name, "kennung": "held_" + id, "unter": unter, "marke": "%d · [8]" % preis, "bild": _ohne_rand(_figur(d), [0, 1]),
		"werte": [[tr("Leben"), _z(d["leben"])], [tr("Tempo"), _z(d["tempo"])], [tr("Reichweite"), _z(d["reichweite"])], [tr("Schaden"), ("2 × " if id == "brakk" else "") + _z(d["schaden"])], [tr("Angriff alle"), _z(d["abklingzeit"]) + " s"]],
		"pfad_titel": tr("Fähigkeit anklicken"), "pfad": pfad}


## Feld `nr` im Symbolblatt der Helden.
func _held_symbol(nr: int) -> Dictionary:
	return _einzel(HeldStil.SYMBOLE.resource_path, Vector2(32, 32), Vector2(nr * 32.0, 0.0))


## Die zwei Karten eines Platzes, von denen eine gewählt wird.
func _held_wahl(id: String, p: String) -> Array:
	var titel := tr("Meisterstück") if p == "finale" else tr("Helden-Karten")
	return [titel + " · " + tr("Stufe %d") % HeldStufen.karte_ab(p) + " · " + tr("eine von zwei"), Stil.GOLD,
		(Werte.HELD_MEISTER[id][p] as Array).map(func(k: Dictionary) -> String: return tr(str(k["name"])) + ": " + tr(str(k["text"])))]


## Reiter Regeln – je Anführer eine Karte mit Perks und Nachteilen (Texte aus anfuehrer.gd).
const ANFUEHRER_SYMBOL := {"irrtuermer": "turm", "sonde7": "stellung", "paul": "muenze"}


## Brakk mit seinem Porträt (vorher der Stern), die anderen mit ihrem Symbol, bis ihre Porträts neu sind.
## brakk_frei.png = portraet_brakk.png ohne den dunklen Hintergrund.
func _anfuehrer_bild(a: Dictionary) -> Dictionary:
	if str(a["id"]) in ["brakk", "irrtuermer", "sonde7", "paul"]:
		# neue Porträts (48 px); 8.12.: Brakk neu im selben Stil (vorher brakk_frei.png). 11.12. (Paul): Zelle = Bildgröße –
		# Pauls Porträt ist 32 px, eine feste 48er-Zelle zog seine unterste Zeile (Oberkörper) und den Rand lang.
		var tex := _lade(str(a["portraet"]))
		return _einzel(str(a["portraet"]), Vector2(tex.get_size()) if tex != null else Vector2(48, 48))
	return {"symbol": str(ANFUEHRER_SYMBOL[str(a["id"])]), "farbe": a["farbe"]}

func _anfuehrer_karten() -> Array:
	var karten: Array = []
	for a: Dictionary in Anfuehrer.LISTE:
		var id := str(a["id"])
		var frei := Anfuehrer.frei(id)
		if not frei:
			# gesperrter Held – verschlüsseltes Porträt, nur das grobe Thema und wie man ihn freischaltet
			var vt := Anfuehrer.verdeckt(id)
			karten.append({"name": tr("Anführer ???"), "unter": tr(Anfuehrer.thema(id)), "marke": tr("gesperrt"), "marke_farbe": Stil.TEXT_BLASS,
				"bild": {"tex": vt, "zelle": vt.get_size(), "reihe": 0, "n": 1} if vt != null else {"symbol": "buch", "farbe": Stil.TEXT_BLASS},
				"werte": [], "abschnitte": [[tr("Freischalten"), Stil.GOLD, [Anfuehrer.freischalt_text(id)]]]})
			continue
		var abschnitte: Array = [[tr("Perks"), Stil.LEUCHT, _tr_liste(a["perks"])], [tr("Nachteile"), Stil.WARN, _tr_liste(a["nachteile"])]]
		if not (a["genauer"] as Array).is_empty():
			abschnitte.append([tr("Im Einzelnen"), Stil.LEUCHT, _tr_liste(a["genauer"])])   # Zahlen, die in der Anführerwahl keinen Platz haben
		if id == "paul":
			abschnitte.append([tr("Aufträge (ab Runde %d)") % Auftraege.AB_RUNDE, Stil.GOLD, Auftraege.uebersicht()])
			if Werte.PAUL_RICHTUNGEN_AN:
				abschnitte.append([tr("Richtungen, Ränge und Gabelung"), Stil.GOLD, PaulGabelBild.uebersicht()])
			abschnitte.append(_paul_outfit())
			abschnitte.append_array(PaulLeiste.uebersicht())   # Pauls Bauten und Laden: Werte je Stufe aus den Tabellen
		if id == "irrtuermer":
			abschnitte.append([tr("Stufe 4: Verwandlungen (eine je Turm)"), Stil.GOLD, _stufe4_zeilen(), _stufe4_arten().map(func(art: String) -> Dictionary: return _turm_bild(art, 3)), "wahl"])
			abschnitte.append([tr("Truppenturm"), Stil.LEUCHT, _truppenturm_zeilen()])
		if not frei:
			abschnitte.append([tr("Freischalten"), Stil.GOLD, [Anfuehrer.freischalt_text(id)]])
		karten.append({"name": tr("Anführer %s") % tr(str(a["name"])), "unter": tr(str(a["kurz"])), "marke": tr("Anführer") if frei else tr("gesperrt"),
			"marke_farbe": Stil.LEUCHT if frei else Stil.TEXT_BLASS, "bild": _anfuehrer_bild(a),
			"werte": [[tr("Rangliste"), tr("ja") if bool(a["rangliste"]) else tr("nein")], [tr("Figur [8]"), "Brakk" if id == "brakk" else (tr(str(a["name"])) if Werte.FIGUREN.has(id) else tr("folgt"))]],   # sprache: fest (Eigenname Brakk; F1-Figuren)
			"abschnitte": abschnitte})
	return karten


## Liste aus einer Tabelle zum Zeichnen übersetzen (die Tabelle selbst bleibt deutsch).
static func _tr_liste(liste: Array) -> Array:
	return liste.map(func(t: Variant) -> String: return Sprache.t(str(t)))


## Abschnitt „Outfit“ auf Pauls Karte – je Beförderungs-Perk eine Zeile mit dem Teil als Bild (4. Feld des
## Abschnitts: je Zeile ein Bild). In einer laufenden Partie mit Paul: getragene Teile mit „trägt er“, fehlende grau.
func _paul_outfit() -> Array:
	var sp := get_tree().current_scene if is_inside_tree() else null
	var pm: Variant = sp.get("paul") if sp != null else null
	var perks: Dictionary = (pm as PaulModus).perks if pm is PaulModus else {}
	var zeilen: Array = []
	var bilder: Array = []
	for id: String in PaulModus.PERKS:
		var p: Dictionary = PaulModus.PERKS[id]
		var n := int(perks.get(id, 0))
		var stand := ""
		if pm is PaulModus:
			stand = (tr("  – trägt er") + (" ×%d" % n if n > 1 else "")) if n > 0 else tr("  – fehlt noch")
		zeilen.append("%s (%s): %s%s" % [tr(str(PaulModus.TEIL_NAMEN.get(id, id))), tr(str(p["name"])), tr(str(p["text"])), stand])
		bilder.append({"tex": _lade("res://assets/neu/anfuehrer/paul_teile/%s.png" % id), "farbe": Color(0.35, 0.35, 0.4, 0.8) if pm is PaulModus and n == 0 else Color.WHITE})
	return [tr("Outfit (Beförderung: Stempelkarte voll → eins von drei Teilen)"), Stil.GOLD, zeilen + _paul_kombi_zeilen(), bilder, "wahl"]


## Türme mit Verwandlungen zur Wahl; der Truppenturm hat stattdessen seine drei Pfade.
static func _stufe4_arten() -> Array:
	return Werte.TURM_STUFE_4_WAHL.keys().filter(func(art: String) -> bool: return art != "truppen")


## die Verwandlungen der Turm-Stufe 4 (Irrtürmer), je Zeile Turm, Buchstabe, Name, Text und was
## aus der Stufe-3-Fähigkeit wird – aus Werte.TURM_STUFE_4_WAHL.
func _stufe4_zeilen() -> Array:
	var W := Werte
	var z: Array = []
	for art: String in _stufe4_arten():
		var i := 0
		var je: Array[String] = []
		for k: String in W.TURM_STUFE_4_WAHL[art]:
			var e: Dictionary = W.TURM_STUFE_4_WAHL[art][k]
			je.append(tr("%s %s · %s: %s (Stufe 3: %s)") % [tr(str(W.TURMARTEN[art]["name"])), "ABC"[i], tr(str(e["name"])), tr(str(e["text"])), tr(str(e["s3"]))])   # sprache: fest (Buchstaben A bis C)
			i += 1
		z.append("\n".join(je))
	if W.STUFE_4_JE_ART > 0:
		z.append(tr("Höchstens %d Stufe-4-Türme je Turmart.") % W.STUFE_4_JE_ART)
	return z


## Truppenturm im Normalmodus in Kürze: Besatzung, Läufe und die drei Pfade.
func _truppenturm_zeilen() -> Array:
	var z: Array = [tr("Je Technogunner im Turm ein Lauf, der schießt wie ein Technogunner. Leer schweigt er."),
		tr("Wird ein Checkpoint bedroht, rücken sie aus. Gefallene kommen nach.")]
	for name: String in Werte.TRUPPENTURM_PFADE:
		var p: Dictionary = Werte.TRUPPENTURM_PFADE[name]
		z.append("%s: %s" % [tr(str(p["name"])), tr(str(p["text"]))])
	return z


## Stufen eines Truppenturm-Pfads als [[Name, Text], …], übersetzt.
static func truppenturm_stufen(name: String, _haupt: bool) -> Array:
	return (Werte.TRUPPENTURM_PFADE[name]["stufen"] as Array).map(func(st: Dictionary) -> Array: return [Sprache.t(str(st["name"])), Sprache.t(str(st["text"]))])


# ------------------------------------------------------------------ Brakk-Mode: Fähigkeiten und Ringe (19.11.)

## Eine Karte im Reiter „Brakk“: ab welcher Stufe, Taste am PC, Knopf am Handy, was sie tut. Zahlen aus den Tabellen.
func _faehigkeit(name: String, unter: String, bild: Dictionary, ab: int, pc: String, handy: String, werte: Array, abschnitte: Array) -> Dictionary:
	# am PC nur die Taste, am Handy nur der Knopf
	var w: Array = [[tr("ab Stufe"), str(ab)], [tr("Knopf"), handy] if Touch.noetig() else [tr("Taste"), pc]]
	w.append_array(werte)
	return {"name": name, "unter": unter, "marke": tr("ab St. %d") % ab if ab > 1 else tr("von Anfang an"), "marke_farbe": Stil.GOLD if ab > 1 else Stil.LEUCHT,
		"bild": bild, "werte": w, "abschnitte": abschnitte}


static func _liste(werte: Array) -> String:
	var t: Array[String] = []
	for v: Variant in werte:
		t.append(str(v))
	return ", ".join(t)


func _brakk_karten() -> Array:
	var E := EgoModus
	var B := BrakkFortschritt
	var ab: Dictionary = B.AB
	return [
		_faehigkeit(tr("Sprung", "faehigkeit"), tr("Doppelsprung · Absprung"), {"glyphe": "treppe", "symbol_art": "sprung", "farbe": Stil.LEUCHT}, 1, tr("Leertaste"), tr("Sprung", "touch"), [[tr("Doppel ab"), tr("St. %d", "erfahrung") % int(ab["doppelsprung"])], [tr("Druckwelle"), _z(E.DRUCK_SCHADEN)]], [
			[tr("Springen"), Stil.LEUCHT, [
				tr("Leertaste springt. Ab Stufe %d in der Luft nochmal: Doppelsprung.") % int(ab["doppelsprung"]),
				tr("Fliegst du höher als die Mauerkrone, landest du oben auf dem Wall.")]],
			[tr("Absprung vom Wall"), Stil.GOLD, [
				tr("Oben zweimal springen: Brakk fliegt hinunter und schlägt mit einer Druckwelle ein. %s × Fähigkeitsschaden im Umkreis von %s Feldern.") % [_z(E.DRUCK_SCHADEN), _z(E.DRUCK_RADIUS)]]]]),
		_faehigkeit(tr("Lichttreppe"), tr("auf den Wall · Lichtbrücke"), {"glyphe": "treppe", "farbe": Stil.LEUCHT}, 1, "E", tr("Treppe"), [[tr("Weite"), tr("%s Felder") % _z(E.TREPPE_WEITE)], [tr("steht"), _z(E.TREPPE_HALTEN) + " s"], [tr("Brücke"), _z(E.BRUECKE_ABKLING) + " s"]], [
			[tr("Hinauf"), Stil.LEUCHT, [
				tr("[E] mit Blick auf einen Erdwall (bis %s Felder) baut eine Lichttreppe, aus der Ferne bis zu %d Felder länger. Oben hast du mehr Reichweite.") % [_z(E.TREPPE_WEITE), E.TREPPE_LAENGER]]],
			[tr("Oben auf dem Wall"), Stil.GOLD, [
				tr("[E] mit Blick auf einen anderen Wall (bis %s Felder): Lichtbrücke, %s s begehbar, %s s Cooldown.") % [_z(E.BRUECKE_WEITE), _z(E.BRUECKE_HALTEN), _z(E.BRUECKE_ABKLING)],
				tr("Sonst baut [E] eine Treppe hinunter.")]]]),
		_faehigkeit(tr("Tumble"), tr("Hechtrolle"), {"glyphe": "tumble", "farbe": Stil.LEUCHT}, int(ab["tumble"]), tr("Shift"), tr("Rolle"), [[tr("Weite"), tr("%s Felder") % _z(E.TUMBLE_FELDER)], [tr("Cooldown"), _z(E.TUMBLE_ABKLING) + " s"]], [
			[tr("Ausweichen"), Stil.LEUCHT, [
				tr("Rolle in Laufrichtung, %s Felder weit und kurz unverwundbar. Gut gegen Steine der Schleudern.") % _z(E.TUMBLE_FELDER),
				tr("Danach läuft Brakk %s s lang %s-mal so schnell.") % [_z(E.SCHWUNG_SEK), _z(E.SCHWUNG_MAL)]]],
			[tr("Tumble-Schuss"), Stil.GOLD, [
				tr("Der erste Schuss innerhalb von %s s macht ×%s Schaden, gegen große Gegner (%s) ×%s.") % [_z(B.TUMBLE_SCHUSS["fenster"]), _z(B.TUMBLE_SCHUSS["mal"]), _gross_namen(), _z(B.TUMBLE_SCHUSS["mal_gross"])],
				tr("Besiegt er einen großen Gegner, ist die Rolle sofort wieder bereit.")]]]),
		_faehigkeit(tr("Lichtanker"), tr("werfen, ziehen, schwingen"), {"glyphe": "anker", "farbe": Stil.LEUCHT}, int(ab["anker"]), "Q", tr("Anker"), [[tr("Weite"), tr("%s Felder") % _z(E.ANKER_WEITE)], [tr("hängt"), _z(E.HAKEN_HALTEN) + " s"], [tr("Cooldown"), _z(E.ANKER_ABKLING) + " s"]], [
			[tr("Zwei Stufen"), Stil.LEUCHT, [
				tr("Erstes [Q]: Der Haken fliegt zum Fadenkreuz (bis %s Felder) und hängt %s s.") % [_z(E.ANKER_WEITE), _z(E.HAKEN_HALTEN)],
				tr("Zweites [Q]: zieht Brakk hin, an einer Mauer bis nach oben."),
				tr("Dazwischen schwingst du am Seil. Springen in der Luft löst es mit Schwung."),
				tr("Der Cooldown läuft ab dem Lösen.")]]]),
		_faehigkeit(tr("Ladestrahl"), tr("geladener Durchschuss"), {"glyphe": "lanze", "farbe": Stil.LEUCHT}, int(ab["lanze"]), tr("RMB halten"), tr("Strahl"), [[tr("Schaden"), _z(E.LANZE_SCHADEN)], [tr("+ max. Leben"), tr("%d %%") % roundi(float(B.LANZE_ANTEIL["normal"]) * 100.0)], [tr("Cooldown"), _z(E.LANZE_ABKLING) + " s"]], [
			[tr("Laden und loslassen"), Stil.LEUCHT, [
				tr("Rechtsklick halten lädt (%s s), loslassen trifft alle Gegner auf der Linie (bis %s Felder).") % [_z(E.LANZE_LADEN), _z(E.LANZE_WEITE)],
				tr("Je heißer die Pistolen, desto stärker; danach sind sie kühl. Am Handy fest ×%s.") % _z(E.LANZE_TOUCH)]],
			[tr("Fürs späte Spiel"), Stil.GOLD, [
				tr("Nimmt jedem Getroffenen zusätzlich %d %% seines maximalen Lebens, großen Gegnern (%s) %d %%.") % [roundi(float(B.LANZE_ANTEIL["normal"]) * 100.0), _gross_namen(), roundi(float(B.LANZE_ANTEIL["gross"]) * 100.0)]]],
			[tr("Ringe"), Stil.GOLD, [
				tr("Nur zwei Ringe wirken, und nur als aktiver Ring: Glutstrahlring (mehr Schaden) und Gelring (Bonus gegen Gebremste).")]]]),
		_faehigkeit(tr("Lichtsäule"), tr("Einschlag von oben"), {"glyphe": "saeule", "farbe": Stil.LEUCHT}, int(ab["saeule"]), tr("X + Klick"), tr("Säule"), [[tr("Schaden"), _z(E.SAEULE_SCHADEN)], [tr("Weite"), tr("%s Felder") % _z(E.SAEULE_WEITE)], [tr("Cooldown"), _z(E.SAEULE_ABKLING) + " s"]], [
			[tr("Zielen und setzen"), Stil.LEUCHT, [
				tr("[X] zielt, Linksklick setzt, Rechtsklick bricht ab. Nach %s s: %s × Fähigkeitsschaden im Umkreis von %s Feldern.") % [_z(E.SAEULE_VORLAUF), _z(E.SAEULE_SCHADEN), _z(E.SAEULE_RADIUS)],
				tr("Die Marke am Boden zeigt die Form des Einschlags. Beim Durchschlagring dreht Linksklick halten + Maus die Linie.")]],
			_brakk_ring_abschnitt("saeule")]),   # aus dem Reiter Ringe hierher
		_faehigkeit(tr("Klonmaschine"), tr("Ultimative"), {"glyphe": "ulti", "farbe": Stil.GOLD}, int(ab["ulti"]), "R", tr("Klon"), [[tr("lädt durch"), tr("%d Kills") % B.ULTI_KILLS]], [
			[tr("Klonen"), Stil.LEUCHT, [
				tr("Lädt durch %d eigene Kills, danach eine ganze Runde Pause.") % B.ULTI_KILLS,
				tr("[R] setzt sie auf das Feld im Blick. Sie klont jeden, der hindurchgeht, einmal – auch Gegner.")]]]),
		_faehigkeit(tr("Zeitlupe"), tr("die Welt wird langsam"), {"glyphe": "zeitlupe", "farbe": Stil.LEUCHT}, int(ab["zeitlupe"]), "V", tr("Zeitlupe"), [[tr("Dauer"), _z(E.ZEITLUPE_SEK) + " s"], [tr("Tempo"), "×" + _z(E.ZEITLUPE_TEMPO)], [tr("Cooldown"), _z(E.ZEITLUPE_ABKLING) + " s"]], [
			[tr("Langsam"), Stil.LEUCHT, [
				tr("%s s lang läuft alles außer Brakk nur mit %d %% Tempo.") % [_z(E.ZEITLUPE_SEK), roundi(E.ZEITLUPE_TEMPO * 100.0)]]],
			_brakk_ring_abschnitt("zeitlupe")]),
		_faehigkeit(tr("Ringe an der Hand"), tr("Finger · Lichtterminal"), _ring_bild("laser"), 1, tr("F · C"), tr("Ringe · Feld"), [[tr("Preise"), _liste(B.RING_PREISE).replace(", ", "/")]], [
			[tr("Kaufen"), Stil.LEUCHT, [
				tr("[F] an der Basis öffnet in der Bauphase das Lichtterminal. Ein Finger je Ring, frei ab Stufe %s.") % _liste(B.FINGER_AB),
				tr("Alle getragenen Ringe wirken auf Brakks Schüsse. Das Mausrad wählt den aktiven Ring für Lichtsäule, Ladestrahl, Zeitlupe und Ringfeld.")]],
			[tr("Ringfeld [C]"), Stil.GOLD, [
				tr("[C] setzt in der Bauphase das Feld des aktiven Rings (2×2 Felder, höchstens 4 Fabriken). Fabriken darin bauen die Truppe des Rings auf seiner Stufe.")]]]),
	]


## Brakks Ring-Wirkung an Lichtsäule bzw. Zeitlupe (früher im Reiter Ringe) – je Ring eine Zeile.
func _brakk_ring_abschnitt(spell: String) -> Array:
	var zeilen: Array = []
	for r: String in BrakkFortschritt.RINGE:
		var d: Dictionary = BrakkFortschritt.RINGE[r]
		var text := BrakkFortschritt.zeitlupe_text(r)
		if spell == "saeule":
			text = tr(str(d["saeule"])) if d.has("saeule") else tr("normaler Einschlag")
		zeilen.append("%s: %s" % [tr(str(d["name"])), text])
	return [tr("Ringe (aktiver Ring)"), Stil.GOLD, zeilen, BrakkFortschritt.RINGE.keys().map(_ring_bild), "wahl"]


## Namen der großen Gegner (Werte.GEGNER "gross").
static func _gross_namen() -> String:
	var n: Array[String] = []
	for id: String in Werte.GEGNER:
		if bool((Werte.GEGNER[id] as Dictionary).get("gross", false)):
			n.append(Sprache.t(str(Werte.GEGNER[id]["name"])))
	return ", ".join(n)


## Reiter „Ringe“ – nur Allgemeines (Lichtterminal, Stufen, Preise, Ringfeld [C], Truppe im Feld,
## Färbung des Grundschusses). Was ein Ring an den Fähigkeiten eines Helden ändert, steht auf dessen Seite.
func _ring_karten() -> Array:
	var B := BrakkFortschritt
	var karten: Array = [
		{"name": tr("Ringe"), "unter": tr("Lichtterminal · Ringfeld"), "marke": tr("alle Helden"), "marke_farbe": Stil.GOLD,
			"bild": _ring_bild("laser"),
			"werte": [[tr("Kauf"), str(B.RING_PREISE[0])], [tr("St. 2"), "+%d" % B.RING_PREISE[1]], [tr("St. 3"), "+%d" % B.RING_PREISE[2]], [tr("Feld", "ringfeld"), "%d×%d" % [B.FELD_GROESSE, B.FELD_GROESSE]]],
			"abschnitte": [
				[tr("Kaufen und ausbauen"), Stil.LEUCHT, [
					tr("[F] an der Basis öffnet in der Bauphase das Lichtterminal. Dort kaufst du Ringe und baust sie bis Stufe 3 aus."),
					tr("Verkaufen gibt %d %% zurück, in derselben Bauphase alles.") % roundi(B.RING_ZURUECK * 100.0)]],
				[tr("Grundschuss"), Stil.GOLD, [
					tr("Alle getragenen Ringe verändern den Grundschuss, jeder auf seiner Stufe."),
					tr("Das Mausrad wählt den aktiven Ring. Er verändert die Fähigkeiten des Helden.")]],
				[tr("Ringfeld [C]"), Stil.LEUCHT, [
					tr("[C] setzt in der Bauphase das Feld des aktiven Rings (%d×%d Felder, höchstens 4 Fabriken). Fabriken darin bauen die Truppe des Rings auf seiner Stufe.") % [B.FELD_GROESSE, B.FELD_GROESSE]]]]},
	]
	for r: String in B.RINGE:
		var d: Dictionary = B.RINGE[r]
		var stufen: Array = d["brakk_stufen"]
		var truppe: String = d["truppe"]
		var tname := tr(str(Werte.EINHEITEN[truppe]["name"]))
		var f3 := tr(str(((Werte.STUFE_3[truppe] as Dictionary).get(r, {}) as Dictionary).get("name", r)))
		var farbe: Color = Einheit.ABZEICHEN.get(r, Stil.GOLD)
		var schuss: Array = []
		for i in 3:
			schuss.append(tr("St. %d: %s") % [i + 1, tr(str(stufen[i]["text"]))])
		var s3: Dictionary = (Werte.STUFE_3[truppe] as Dictionary).get(r, {})
		if BefehlRinge.hinweis(r) != "":
			schuss.append(BefehlRinge.hinweis(r))   # ehrlich: der Ring lässt dort spät nach
		var abschnitte: Array = [[tr("Grundschuss"), Stil.LEUCHT, schuss]]
		if (stufen[0] as Dictionary).has("takt") or (stufen[0] as Dictionary).has("anlauf"):
			# bei den Helden ohne Hitze – Munition und Salven
			abschnitte.append([tr("Bei den Helden"), Stil.LEUCHT, [tr("Sonde 7: %s (St. 1)") % B.held_text(r, 1, "sonde7"), tr("Irrtürmer: %s (St. 1)") % B.held_text(r, 1, "irrtuermer"),
				tr("Paul: %s (St. 1)") % B.held_text(r, 1, "paul")]])
		karten.append({"name": EgoModus.ring_kurz(r), "unter": tr(str(d["name"])), "marke": tname, "marke_farbe": farbe,
			"kachel_oben": tname,
			"bild": _ring_bild(r),   # neue Ringbilder
			"werte": [[tr("Kauf"), str(B.RING_PREISE[0])], [tr("St. 2"), "+%d" % B.RING_PREISE[1]], [tr("St. 3"), "+%d" % B.RING_PREISE[2]], [tr("Truppe"), tname]],
			"abschnitte": abschnitte + [
				[tr("Truppe im Ringfeld"), Stil.GOLD, [tr("Fabriken im Feld bauen %s auf der Stufe des Rings, auf Stufe 3 mit %s.") % [tname, f3]]],
				[tr("Wann stark"), Stil.LEUCHT, [tr("Stark: %s") % tr(str(s3.get("stark", "–"))), tr("Schwach: %s") % tr(str(s3.get("schwach", "–")))]],
			]})
	return karten


## G7: Kartenbild eines Rings – der ganze Ring wie in Ringleiste und Lichtterminal (`RingBilder.symbol`).
static func _ring_bild(r: String) -> Dictionary:
	var t := RingBilder.symbol(r, Einheit.ABZEICHEN.get(r, Stil.GOLD))
	return {"tex": t, "zelle": Vector2(t.get_size()), "reihe": 0, "n": 1}


## Abschnitt „Ringe“ einer Fähigkeit – aus Werte.RING_SPELLS erzeugt (aktiver Ring, Werte auf Stufe 1).
func _ring_spell_abschnitt(af: String, spell: String) -> Array:
	var zeilen: Array = []
	var bilder: Array = []
	for r: String in BrakkFortschritt.RINGE:
		var e := Werte.ring_spell(af, spell, r)
		if not e.is_empty():
			zeilen.append("%s: %s" % [tr(str(BrakkFortschritt.RINGE[r]["name"])), Werte.ring_spell_text(e, 1)])
			bilder.append(_ring_bild(r))
	if zeilen.is_empty():
		return [tr("Ringe"), Stil.GOLD, [tr("Kein Ring ändert diese Fähigkeit.")]]
	zeilen.append(tr("Werte auf Ringstufe 1, je Stufe darüber +%d %%.") % roundi(Werte.RING_SPELL_JE_STUFE * 100.0))
	return [tr("Ringe (aktiver Ring)"), Stil.GOLD, zeilen, bilder, "wahl"]


## Karte „Holotor“ – Regeln, je Ring Ziel und Wirkung, Paare (Werte.HOLOTOR).
func _holotor_karte(af: String) -> Dictionary:
	var H: Dictionary = Werte.HOLOTOR
	var ziele := {"gegner": [], "geschoss": [], "verbuendete": []}
	for r: String in H["ringe"]:
		var name := tr(str(BrakkFortschritt.RINGE[r]["name"])) if BrakkFortschritt.RINGE.has(r) else r
		(ziele[str(H["ringe"][r]["ziel"])] as Array).append("%s: %s" % [name, Werte.holotor_text(r, 1)])
	var paare: Array = []
	for k: String in H["paare"]:
		paare.append("%s (%s): %s" % [tr(str(H["paare"][k]["name"])), " + ".join(PackedStringArray(Array(k.split("+")).map(func(r: String) -> String: return EgoModus.ring_kurz(r) if BrakkFortschritt.RINGE.has(r) else r))), Werte.holotor_paar_text(k)])
	return _held_faehigkeit(af, "holotor", tr("Holotor"), tr("Lichttor zwischen zwei Erdwällen"),
		[[tr("Höchstens"), "%d" % int(H["max"])], [tr("Abklingzeit"), _z(H["abkling"]) + " s"], [tr("Ladung"), "%d" % int(H["ladung"])]], [
		[tr("Setzen"), Stil.LEUCHT, [tr("Ziel auf eine Lücke von 1–%d Feldern zwischen zwei Erdwällen: das Tor spannt sich von Wall zu Wall. Es blockiert nichts, bleibt stehen, nutzt sich aber ab (Gegner %s, Geschoss %s, Verbündete %s Ladung je Auslösung). Ein neues über dem Höchstwert ersetzt das älteste; fällt ein Wall, fällt das Tor.") % [int(H["breite"]), _z(H["verschleiss"]["gegner"]), _z2(H["verschleiss"]["geschoss"]), _z(H["verschleiss"]["verbuendete"])],
			tr("Der aktive Ring deiner Hand beim Setzen bestimmt, was das Tor tut und wen es trifft. Werte auf Ringstufe 1, je Stufe +%d %%.") % roundi(Werte.RING_SPELL_JE_STUFE * 100.0)]],
		[tr("Gegner, die durchlaufen"), Stil.GOLD, ziele["gegner"]],
		[tr("Geschosse, die durchfliegen"), Stil.GOLD, [tr("Deine Bolzen und die Schüsse des PliPlop (nicht die Schockwelle).")] + ziele["geschoss"]],
		[tr("Verbündete, die durchlaufen"), Stil.GOLD, ziele["verbuendete"]],
		[tr("Paare"), Stil.LEUCHT, [tr("Zwei Tore mit verschiedenen Ringen, mindestens %s Felder auseinander: kommen ihre Wirkungen auf demselben Gegner, Geschoss oder Treffer zusammen, gibt es mehr. Dasselbe Ring-Tor zweimal stapelt nicht.") % _z(H["abstand"])] + paare],
	], false)


## Taste einer Aktion beim Anführer (für die Karten).
static func _taste(af: String, was: String) -> String:
	var tasten: Dictionary = Werte.ANFUEHRER_EGO[af]["tasten"]
	for t: String in tasten:
		if str(tasten[t]) == was:
			return Sprache.t(str(Werte.EGO_TASTEN_NAME.get(t, t)))
	return "–"


## Fähigkeitskarte eines Helden (wie bei Brakk): ab Stufe aus Werte.ANFUEHRER_EGO[…]["ab"], dazu der Ring-Abschnitt.
func _held_faehigkeit(af: String, was: String, name: String, unter: String, werte: Array, abschnitte: Array, mit_ringen: bool = true) -> Dictionary:
	var ab := int(BrakkFortschritt.ab_tabelle(af).get(was, 1))
	var a := Anfuehrer.eintrag(af)
	var liste := abschnitte.duplicate()
	if mit_ringen:
		liste.append(_ring_spell_abschnitt(af, was))
	var bild := {"glyphe": was if EgoModus.GLYPHEN.has(was) or EgoPaul.GLYPHEN.has(was) else "treppe", "farbe": a["farbe"]}
	if af != "brakk":
		bild["held_symbol"] = was   # Symbol aus symbole_helden.png (HeldSymbole), sonst die Glyphe
	var k := _faehigkeit(name, unter, bild, ab, _taste(af, was), "–", werte, liste)
	return k


## Seite eines Helden im Brakk-Mode – erst eine Karte mit Kit, Tasten und Titeln, dann seine Fähigkeiten.
## Gesperrt: nur ein Fragezeichen mit dem Erfolg, der ihn freischaltet.
func _held_karten(af: String) -> Array:
	var a := Anfuehrer.eintrag(af)
	if not Anfuehrer.frei(af):
		return [{"name": "?", "unter": tr("noch gesperrt"), "marke": tr("gesperrt"), "marke_farbe": Stil.TEXT_BLASS,
			"bild": {"symbol": "buch", "farbe": Stil.TEXT_BLASS}, "werte": [],
			"abschnitte": [[tr("Freischalten"), Stil.GOLD, [tr("%s (im Normalmodus).") % Anfuehrer.freischalt_text(af)]]]}]
	var karten: Array = [_held_uebersicht(af)]
	match af:
		"brakk":
			karten.append_array(_brakk_karten())
			karten.append(BrakkHilfe.lexikon_karte())   # Steuerung, nur Anzeige
		"irrtuermer":
			karten.append_array(_irrtuermer_karten())
		"sonde7":
			karten.append_array(_sonde_karten())
		"paul":
			karten.append_array(_paul_karten())
	var syn := _synergie_karte(af)   # Familienbonus, Signatur, Paare, Truppen
	if af == "paul":   # Pauls Übersicht hat Abschnitte: Kit-Karte und Synergien gehören zu den Grundlagen
		(karten[0] as Dictionary)["teil"] = tr("Grundlagen")
		syn["teil"] = tr("Grundlagen")
		karten.insert(karten.filter(func(k: Dictionary) -> bool: return str(k.get("teil", "")) == tr("Grundlagen")).size(), syn)
	else:
		karten.append(syn)
	return karten


## Karte „Ringsynergien“ eines Helden – aus Werte.RING_SYNERGIE.
func _synergie_karte(af: String) -> Dictionary:
	var a := Anfuehrer.eintrag(af)
	var z := RingSynergie.zeilen(af)
	var abschnitte: Array = [[tr("Familienbonus"), Stil.GOLD, z["familie"]]]
	if not (z["signatur"] as Array).is_empty():
		abschnitte.append([tr("Signatur"), Stil.LEUCHT, z["signatur"]])
	abschnitte.append([tr("Paare"), Stil.GOLD, z["paare"]])
	abschnitte.append([tr("Truppen"), Stil.LEUCHT, z["truppen"]])
	return {"name": tr("Ringsynergien"), "unter": tr("Ringe wirken zusammen"), "marke": tr(str(a["name"])), "marke_farbe": a["farbe"],
		"bild": _ring_bild({"brakk": "durchschuss", "sonde7": "feuerteam", "irrtuermer": "abpraller"}.get(af, "feuerteam")), "werte": [], "abschnitte": abschnitte}


## Abschnitt „Ringe verändern den Angriff“ – aus Werte.RING_GRUND.
static func _ring_grund_abschnitt(af: String, titel: String) -> Array:
	var zeilen: Array = []
	var bilder: Array = []
	for r: String in BrakkFortschritt.RINGE:
		var e := Werte.ring_grund(af, r)
		if not e.is_empty():
			zeilen.append("%s: %s" % [Sprache.t(str(BrakkFortschritt.RINGE[r]["name"])), Werte.ring_grund_text(e, 1)])
			bilder.append(_ring_bild(r))
	zeilen.append(Sprache.t("Werte auf Ringstufe 1, je Stufe darüber +%d %%.") % roundi(Werte.RING_SPELL_JE_STUFE * 100.0))
	return [titel, Stil.GOLD, zeilen, bilder, "wahl"] if not bilder.is_empty() else [titel, Stil.GOLD, zeilen]


func _held_uebersicht(af: String) -> Dictionary:
	var a := Anfuehrer.eintrag(af)
	var d: Dictionary = Werte.ANFUEHRER_EGO[af]
	var tasten: Array[String] = []
	for t: String in Werte.EGO_TASTEN:
		var was := str((d["tasten"] as Dictionary).get(t, ""))
		if was != "":
			var ab := int(BrakkFortschritt.ab_tabelle(af).get(was, 1))
			tasten.append("%s: %s%s" % [tr(str(Werte.EGO_TASTEN_NAME.get(t, t))), tr(str(Werte.EGO_AKTIONEN.get(was, was))), (tr(" (ab Stufe %d)") % ab) if ab > 1 else ""])
	var titel: Array[String] = []
	for r: Array in BrakkFortschritt.TITEL_JE.get(af, BrakkFortschritt.TITEL):
		titel.append("%s – %s" % [tr(str(r[0])), tr(str(r[3]))])
	var werte: Array = [[tr("Leben"), tr("%d %%") % roundi(float(d["leben"]) * 100.0)], [tr("Tempo"), tr("%d %%") % roundi(float(d["tempo"]) * 100.0)]]
	var abschnitte: Array = [[tr("Kit"), Stil.LEUCHT, _tr_liste(d["kit"])]]
	if af == "brakk":   # Pistolen und Stufen stehen hier, die Karte „Pistolen“ ist weg
		werte.append_array([[tr("Schaden"), _z(EgoModus.SCHUSS_SCHADEN)], [tr("Schuss alle"), _z2(EgoModus.SCHUSS_TAKT) + " s"], [tr("je Stufe"), tr("+%d %% Schaden") % roundi(BrakkFortschritt.SCHADEN_JE_STUFE * 100.0)]])
		abschnitte.append_array(_brakk_grundlagen())
	abschnitte.append_array([[tr("Tasten"), Stil.GOLD, tasten], [tr("Spielstil-Titel"), Stil.LEUCHT, titel]])
	return {"name": tr(str(a["name"])), "unter": tr("im Brakk-Modus"), "marke": tr("Held"), "marke_farbe": a["farbe"],
		"bild": _anfuehrer_bild(a), "werte": werte, "abschnitte": abschnitte}


func _brakk_grundlagen() -> Array:
	var B := BrakkFortschritt
	return [
		[tr("Stufen"), Stil.GOLD, [
			tr("Kills und überstandene Wellen geben Erfahrung (EXP), bis Stufe %d.") % B.STUFE_HOECHST,
			tr("Jede Stufe: +%d %% Schaden und +%d Leben (in Befehl 24: +%d). Dazu kommen neue Fähigkeiten.") % [roundi(B.SCHADEN_JE_STUFE * 100.0), roundi(B.LEBEN_JE_STUFE), roundi(B.LEBEN_JE_STUFE_B24)]]],
		[tr("Pistolen"), Stil.LEUCHT, [
			tr("Sie feuern im Wechsel. Schaden je Schuss: Grundschaden × %s auf Stufe 1, dazu Stufe und Ringe.") % _z2(B.SCHADEN_START),
			tr("Am Handy schießt Brakk von selbst, sobald das Fadenkreuz auf einem Gegner liegt – ohne Hitze.") if Touch.noetig()
				else tr("Beide teilen sich eine Hitze: Die Balken an den Läufen füllen sich beim Schießen. Voll = beide %s s gesperrt.") % _z(EgoModus.HITZE_SPERRE),
			tr("[Tab] zeigt Brakks Schaden je Quelle, das Werte-Fenster neben der Lebensleiste jeden Bonus.")]],
		[tr("Bauen im Brakk-Modus"), Stil.GOLD, [
			tr("Die Runden starten von selbst, [Enter] startet früher. Jede Runde 3 Erdwälle gratis, eine Fabrik ist nicht nötig."),
			tr("[1]–[7] baut bis 5 Felder weit. [F] baut aus, Fabriken baut es ab."),
			tr("[Entf] halten baut das Gebäude im Blick ab. [Z] nimmt das zuletzt Gebaute zurück (nur Bauphase, nicht in Befehl 24)."),
			tr("Fabriken haben keine eigenen Ausbauten. Jede weitere kostet nur 10 % mehr statt 25 %.")]],
		[tr("Gefahr"), Stil.WARN, [
			tr("Schleudern werfen auch auf Brakk: dem roten Landekreis mit [Shift] ausweichen. Der rote Bogen am Rand zeigt, woher Treffer kommen.")]]]


# ------------------------------------------------------------------ Brakk-Mode: Anführer (20.11.)

## Pfad des PliPlop mit diesem Ring – aus Werte.PLIPLOP_PFADE erzeugt.
static func _pfad_text(ring: String) -> String:
	var p: Dictionary = Werte.PLIPLOP_PFADE.get(ring, Werte.PLIPLOP_PFADE[""])
	var art := ""
	match str(p["art"]):
		"einzel":
			art = Sprache.t("ein Ziel bis %s Felder") % _z(p["weite"])
		"mehr":
			art = Sprache.t("%d Ziele bis %s Felder") % [int(p.get("ziele", 2)), _z(p["weite"])]
		"welle":
			art = Sprache.t("alle im Umkreis von %s Feldern um ihn") % _z(p["weite"])
		"flaeche":
			art = Sprache.t("Einschlag mit %s Feldern Radius, bis %s Felder") % [_z(p.get("radius", 0.6)), _z(p["weite"])]
		"linie":
			art = Sprache.t("durch alle in einer Linie, %s Felder") % _z(p["weite"])
		"sprung":
			art = Sprache.t("springt auf %d weitere") % int(p.get("spruenge", 2))
	var zusatz: Array[String] = []
	if p.has("bremse"):
		zusatz.append(Sprache.t("bremst %s s") % _z(p["bremse"]))
	if bool(p.get("brand", false)):
		zusatz.append(Sprache.t("legt ein Brandfeld"))
	if p.has("schutz"):
		zusatz.append(Sprache.t("PliPlop nimmt %d %% weniger Schaden") % roundi(float(p["schutz"]) * 100.0))
	return Sprache.t("%s: %s, %s Schaden alle %s s%s.") % [Sprache.t(str(p["name"])), art, _z(p["schaden"]), _z2(p["takt"]), (", " + ", ".join(zusatz)) if not zusatz.is_empty() else ""]


static func _verbund_text() -> String:
	var v: Dictionary = Werte.IRRTUERMER["verbund"]
	return Sprache.t("Treffen beide aktiven Ringe (Irrtürmer und PliPlop) denselben Gegner innerhalb von %s s, nimmt er +%d %% Schaden.") % [_z(v["fenster"]), roundi((float(v["bonus"]) - 1.0) * 100.0)]


func _irrtuermer_karten() -> Array:
	var I: Dictionary = Werte.IRRTUERMER
	var b: Dictionary = I["bolzen"]
	var h: Dictionary = I["hack"]
	var u: Dictionary = I["ueberladen"]
	var cp: Dictionary = I["cockpit"]
	var pp: Dictionary = I["pliplop"]
	var pfade: Array = []
	for r: String in BrakkFortschritt.RINGE:
		pfade.append("%s → %s" % [tr(str(BrakkFortschritt.RINGE[r]["name"])), _pfad_text(r)])
	pfade.append(tr("ohne Ring → %s") % _pfad_text(""))
	pfade.append(tr("Je Stufe des aktiven Rings +%d %% Schaden. Dazu wirken alle Ringe des PliPlop.") % roundi(Werte.PLIPLOP_JE_STUFE * 100.0))
	var A := "irrtuermer"
	return [
		_held_faehigkeit(A, "prellbolzen", tr("Prellbolzen"), tr("Dreischuss · Fingerstrahl"), [[tr("Schaden"), _z(b["schaden"])], [tr("Dreischuss alle"), _z2(b["takt"]) + " s"], [tr("Abpraller"), str(b["abpraller"])]], [
			[tr("Bolzen"), Stil.LEUCHT, [tr("Linksklick: Dreischuss, gehalten Salve um Salve. Rechtsklick ohne Hack-Ziel lädt den Fingerstrahl (bis %s s), loslassen feuert ihn durch alle Gegner in der Linie, am Ende platzt er in der Fläche.") % _z2(Werte.IRRTUERMER["fingerstrahl"]["voll"]),tr("Prallt bis zu %d× von Mauern ab und platzt am Gegner (Fläche %s Felder).") % [int(b["abpraller"]), _z(b["flaeche"])],
				tr("Platzt er bis %s Feld neben dem PliPlop, stößt er Nahkämpfer im Umkreis von %s Feldern %s Felder weg.") % [_z(b["stoss_naehe"]), _z(b["stoss_radius"]), _z(b["stoss"])]]],
			[tr("Ringe"), Stil.GOLD, [tr("Alle Ringe des Irrtürmers wirken auf ihn, derselbe Ring auch mehrfach.")]],
			_ring_grund_abschnitt(A, tr("Ringe im Satz an Dreischuss und Fingerstrahl"))], false),
		_held_faehigkeit(A, "tumble", tr("Rolle"), tr("Hechtrolle"), [], [[tr("Ausweichen"), Stil.LEUCHT, [tr("Rolle in Laufrichtung, kurz unverwundbar.")]]], false),
		_held_faehigkeit(A, "hierher", tr("Hierher!"), tr("PliPlop schicken · zurückrufen"), [], [[tr("Befehl"), Stil.LEUCHT, [tr("Der PliPlop rollt zum Fadenkreuz und bleibt dort, nochmal: er folgt wieder. Die Ring-Wirkung gilt, solange er dort steht.")]]]),
		_held_faehigkeit(A, "hack", tr("Hack"), tr("fremden Turm mitschießen · sonst Fingerstrahl"), [[tr("Weite"), tr("%s Felder") % _z(h["weite"])], [tr("Tempo"), tr("%d %%") % roundi(float(h["tempo"]) * 100.0)]], [
			[tr("Fremder Schuss"), Stil.LEUCHT, [tr("Strahl auf Formturm, Batterie oder PliPlop: Solange du hältst, feuerst du dessen Schuss mit. Kein Cooldown, aber du läufst langsamer."),
				tr("Funkturm: Deine Bolzen fliegen schneller. Heilturm: heilt dich und den PliPlop."),
				tr("Markierung, Bremse, Brand und Sprung deiner Ringe wirken auch hier.")]]]),
		_held_faehigkeit(A, "ueberladen", tr("Überladen"), tr("Dauerfeuer · Turm überladen"), [[tr("Dauer"), _z(u["sek"]) + " s"], [tr("Cooldown"), _z(u["abkling"]) + " s"], [tr("Takt"), "×" + _z(u["mal"])]], [
			[tr("Doppelt so schnell"), Stil.LEUCHT, [tr("PliPlop oder gehackter Turm feuert %s s lang %s-mal so schnell. Nicht im Cockpit.") % [_z(u["sek"]), _z(u["mal"])],
				tr("Du selbst schießt solange Dauerfeuer aus beiden Zeigefingern im Wechsel – das geht immer, auch ohne PliPlop und Hack-Ziel.")]]]),
		_holotor_karte(A),   # Holotor statt Ringtausch
		_held_faehigkeit(A, "cockpit", tr("Cockpit"), tr("Ultimative · Turm wie deine Basis"), [[tr("Dauer"), _z(cp["sek"]) + " s"], [tr("Schutz"), tr("%d %%") % roundi(float(cp["schutz"]))], [tr("Radar"), tr("%s Felder") % _z(cp["radar"])]], [
			[tr("Einmal je Runde"), Stil.LEUCHT, [tr("An deinem Fuß entsteht ein Turm – zuerst ein Geschütz, danach wie dein häufigster Turm (Geschütz, Lanze, Frost; sonst Mörser) –, du steigst ein: Die Maus dreht ihn im Kreis, du nimmst %d %% weniger Schaden. Nach %s s oder mit [R] steigst du aus, der Turm zerfällt sofort.") % [roundi(float(cp["schutz"])), _z(cp["sek"])],
				tr("Shift: Visier (Rahmen blendet aus, leichter Zoom). Der PliPlop kämpft draußen weiter. Schaden wächst mit Stufe und Ringen.")]],
			[tr("Geschütz"), Stil.LEUCHT, [tr("Links: Dauerfeuer alle %s s (%s Schaden). Rechts: Salve aus %d schweren Schüssen (je %s), alle %s s.") % [_z2(cp["geschuetz"]["takt"]), _z(cp["geschuetz"]["schaden"]), int(cp["geschuetz"]["salve"]), _z(cp["geschuetz"]["salve_schaden"]), _z(cp["geschuetz"]["abkling"])]]],
			[tr("Lanze"), Stil.LEUCHT, [tr("Links: alle %s s ein Strahl (%s Schaden, %s Felder), der %s s steht und ±%d° schwingt. Rechts: %s s laden, dann Durchschlag auch durch Wälle (%s), alle %s s.") % [_z(cp["lanze"]["takt"]), _z(cp["lanze"]["schaden"]), _z(cp["lanze"]["weite"]), _z(cp["lanze"]["stehen"]), int(cp["lanze"]["schwenk"]), _z(cp["lanze"]["laden"]), _z(cp["lanze"]["durch_schaden"]), _z(cp["lanze"]["abkling"])]]],
			[tr("Frost"), Stil.LEUCHT, [tr("Links: Eisscheibe alle %s s, schlägt durch bis zu %d Gegner (je %s) und bremst %s s auf %d %%. Rechts: Scheibe platzt am ersten Treffer und friert alle im Umkreis %s Felder %s s ein (Bosse und Eliten nur gebremst), alle %s s.") % [_z2(cp["frost"]["takt"]), int(cp["frost"]["durch"]), _z(cp["frost"]["schaden"]), _z(cp["frost"]["bremse_sek"]), roundi(float(cp["frost"]["bremse"]) * 100.0), _z(cp["frost"]["frier_radius"]), _z(cp["frost"]["frier_sek"]), _z(cp["frost"]["abkling"])]]],
			[tr("Mörser"), Stil.LEUCHT, [tr("Zielkreis am Boden (bis %s Felder). Links: alle %s s eine Granate im Bogen über Wälle, %s Schaden im Umkreis %s Felder. Rechts: Dreifachsalve auf den Zielkreis, alle %s s.") % [_z(cp["moerser"]["weite"]), _z(cp["moerser"]["takt"]), _z(cp["moerser"]["schaden"]), _z(cp["moerser"]["radius"]), _z(cp["moerser"]["abkling"])]]]]),
		_held_faehigkeit(A, "treppe", tr("Lichttreppe"), tr("auf den Wall"), [], [[tr("Hinauf"), Stil.LEUCHT, [tr("[E] mit Blick auf einen Erdwall baut eine Treppe hinauf.")]]], false),
		_ego_karte(A, tr("PliPlop 3cK"), tr("rollender Begleitturm"), [[tr("Leben"), tr("%d %%") % roundi(float(pp["leben"]) * 100.0)], [tr("Abstand"), tr("%s Felder") % _z(pp["abstand"])], [tr("zurück"), _z(pp["respawn"]) + " s"]], [
			[tr("Gefährte"), Stil.LEUCHT, [tr("Rollt ab Runde 1 hinter dir her. Fällt er, ist er nach %s s wieder da; fällst du, fällt er mit.") % _z(pp["respawn"])]],
			[tr("Zwei Ringsätze"), Stil.GOLD, [tr("Irrtürmer und PliPlop tragen je bis zu %d Ringe, derselbe Ring wirkt auch mehrfach. Im Terminal kaufst du „für Irrtürmer“ oder „für PliPlop“.") % BrakkFortschritt.SATZ_MAX]],
			[tr("Pfad je Ring (aktiver Ring des PliPlop)"), Stil.LEUCHT, pfade, BrakkFortschritt.RINGE.keys().map(_ring_bild), "wahl"],
			# Zusammenspiel Irrtürmer und PliPlop auf einen Blick
			[tr("Zusammenspiel"), Stil.GOLD, [
				tr("Verbund: Treffen deine Bolzen und sein Schuss denselben Gegner kurz nacheinander, gibt es Zusatzschaden."),
				tr("Bolzen, die neben ihm platzen, stoßen Nahkämpfer von ihm weg."),
				tr("Hack auf den PliPlop: du feuerst seinen Schuss mit. Ein gehackter Heilturm heilt euch beide."),
				tr("[Q] Überladen: er feuert doppelt so schnell. Geht dein Fingerstrahl durch ihn, lädt er ihn ebenfalls 3 s auf."),
				tr("[X] Hierher! stellt ihn ab. Seinen Ring (und damit Pfad) wählst du am Lichtterminal. Fällst du, fällt er mit.")]]], "pliplop"),
		_ego_karte(A, tr("Verbund"), tr("Ring-Signatur"), [[tr("Fenster"), _z(I["verbund"]["fenster"]) + " s"], [tr("Bonus"), tr("+%d %%") % roundi((float(I["verbund"]["bonus"]) - 1.0) * 100.0)]], [
			[tr("Eine Regel"), Stil.LEUCHT, [_verbund_text()]]], "verbund"),
	]


func _ego_karte(wer: String, name: String, unter: String, werte: Array, abschnitte: Array, symbol: String = "") -> Dictionary:
	var a := Anfuehrer.eintrag(wer)
	var bild := {"symbol": str(ANFUEHRER_SYMBOL.get(wer, "brakk")), "farbe": a["farbe"]}
	if symbol != "":
		bild = {"glyphe": "treppe", "held_symbol": symbol, "farbe": a["farbe"]}   # eigenes Symbol (PliPlop, Verbund) statt des Anführer-Zeichens
	return {"name": name, "unter": unter, "marke": tr(str(a["name"])), "marke_farbe": a["farbe"],
		"bild": bild, "werte": werte, "abschnitte": abschnitte}


func _sonde_karten() -> Array:
	var S: Dictionary = Werte.SONDE7
	var sw: Dictionary = S["schweben"]
	var mp: Dictionary = S["mp"]
	var la: Dictionary = S["laser"]
	var sd: Dictionary = S["schild"]
	var sr: Dictionary = S["schrot"]
	var sg: Dictionary = S["schildpistole"]
	var sgs: Dictionary = sg["schild"]
	var sgt: Dictionary = sg["stoss"]
	var ls: Dictionary = S["luftschlag"]
	var hz: Dictionary = S["hitze"]
	var A := "sonde7"
	return [
		# Maschinenpistole und Laser statt Farblaser und Energiebündel
		_held_faehigkeit(A, "hand_links", tr("Maschinenpistole"), tr("Dauerfeuer · Laser"), [[tr("MP"), _z(mp["schaden"]) + " / " + _z2(mp["takt"]) + " s"], [tr("Laser"), _z(la["schaden"]) + " / " + _z2(la["takt"]) + " s"], [tr("Hitze"), _z(hz["sek"]) + " s"]], [
			[tr("Links: Maschinenpistole"), Stil.LEUCHT, [tr("Schnelle Energiegeschosse mit kleiner Streuung. Magazin %d, lädt leer in %s s nach – die Lichtleisten an der Waffe zeigen, wie viel noch drin ist. Der aktive Ring wirkt auf jeden Treffer.") % [int(mp["magazin"]), _z(mp["nachladen"])]]],
			[tr("Rechts halten: Laser"), Stil.GOLD, [tr("Setzt sich auf den ersten Gegner fest und folgt ihm, solange du ihn siehst. Überhitzt nach %s s (ab Stufe %d: %s s), dann %s s Pause.") % [_z(hz["sek"]), int(hz["spaet_ab"]), _z(hz["sek_spaet"]), _z(hz["pause"])],
				tr("Die Leisten der Waffe glühen dabei von Cyan über Orange nach Rot, überhitzt blinken sie und die Mündung dampft. Ohne Feuern kühlt sie doppelt so schnell ab.")]],
			_ring_grund_abschnitt(A, tr("Ringe (aktiver Ring) an MP und Laser"))], false),
		_held_faehigkeit(A, "schweben", tr("Düsen"), tr("Schweben · Fallen"), [[tr("Akku"), _z(sw["akku"]) + " s"], [tr("lädt"), _z(sw["laden"]) + " s"], [tr("Höhe"), tr("%s Felder") % _z(sw["hoehe"])]], [
			[tr("Schweben"), Stil.LEUCHT, [tr("Leertaste halten = steigen, loslassen = sinken, zweimal tippen = fallen. Der Akku hält %s s und lädt am Boden in %s s.") % [_z(sw["akku"]), _z(sw["laden"])],
				tr("In der Luft erreichen dich keine Nahkämpfer, aber alle Fernkämpfer sehen dich.")]]]),
		_held_faehigkeit(A, "schub", tr("Schub"), tr("Dash · mit Schild: Schildstoß"), [[tr("Weite"), tr("%s Felder") % _z(S["schub"]["felder"])], [tr("Cooldown"), _z(S["schub"]["abkling"]) + " s"]], [
			[tr("Dash"), Stil.LEUCHT, [tr("Kurzer Dash in Blickrichtung, auch in der Luft. Kostet Akku.")]]]),
		_held_faehigkeit(A, "schild", tr("Schild"), tr("Schild für dich und Truppen"), [[tr("Sonde 7"), _z(sd["selbst"])], [tr("Truppen"), _z(sd["truppen"])], [tr("Dauer"), _z(sd["sek"]) + " s"], [tr("Cooldown"), _z(sd["abkling"]) + " s"]], [
			[tr("Schild"), Stil.LEUCHT, [tr("Fängt %s Schaden für dich ab und gibt eigenen Truppen bis %s Felder um dich je %s Schild, %s s lang.") % [_z(sd["selbst"]), _z(sd["radius"]), _z(sd["truppen"]), _z(sd["sek"])]]]]),
		_held_faehigkeit(A, "teleport", tr("Teleport"), tr("Blink · Vorschau"), [[tr("Weite"), tr("%s Felder") % _z(S["teleport"]["weite"])], [tr("Cooldown"), _z(S["teleport"]["abkling"]) + " s"]], [
			[tr("Blink"), Stil.LEUCHT, [tr("Q halten zeigt eine Silhouette am Ziel, loslassen springt dorthin – auch durch Wände, bis %s Felder. Zielst du auf einen Erdwall, landest du oben. Nicht während des Luftschlags.") % _z(S["teleport"]["weite"])]]]),
		_held_faehigkeit(A, "schrot", tr("Schrotflinte"), tr("Energiekern · vier Läufe"), [[tr("Magazin"), str(sr["magazin"])], [tr("Nachladen"), _z(sr["nachladen"]) + " s"], [tr("Kugeln"), str(sr["kugeln"])]], [
			[tr("Links"), Stil.LEUCHT, [tr("Ein Schuss: %d Kugeln à %s Schaden, breit und kurz (%s Felder).") % [int(sr["kugeln"]), _z(sr["schaden"]), _z(sr["weite"])]]],
			[tr("Rechts"), Stil.GOLD, [tr("Das ganze Magazin auf einmal, der Rückstoß wirft dich nach hinten oben. Danach lädt sie nach (%s s).") % _z(sr["nachladen"])]],
			[tr("Wechseln"), Stil.TEXT_BLASS, [tr("V wechselt zur Schrotflinte, nochmal V zurück zur MP. Zwischen zwei Wechseln %s s Pause.") % _z(S["wechsel"]["sek"])]]]),
		_held_faehigkeit(A, "schildpistole", tr("Schild und Pistole"), tr("Holo-Schild · Handpistole"), [[tr("Pistole"), _z(sg["schaden"]) + " / " + _z2(sg["takt"]) + " s"], [tr("Schild"), _z(sgs["energie"])], [tr("Stoß"), _z(sgt["abkling"]) + " s"]], [
			[tr("Links: Handpistole"), Stil.LEUCHT, [tr("Präzise Einzelschüsse, Magazin %d, lädt in %s s nach.") % [int(sg["magazin"]), _z(sg["nachladen"])]]],
			[tr("Rechts halten: Schild hoch"), Stil.GOLD, [tr("Der Holo-Schild aus dem Emitter am linken Arm fängt %d %% des Schadens ab, solange Energie da ist (%s). Du läufst langsamer. Bricht er, %s s kein Schild.") % [roundi(float(sgs["schutz"])), _z(sgs["energie"]), _z(sgs["sperre"])]]],
			[tr("Shift: Schildstoß"), Stil.GOLD, [tr("Schub nach vorn mit vorgehaltenem Schild: wer im Weg steht, wird mitgeschoben, am Ende presst der Stoß alle im Kegel %s Felder zurück und hält sie %s s fest (%s Schaden, alle %s s). Große und Eliten nehmen nur Schaden.") % [_z(sgt["stoss"]), _z(sgt["betaeubt"]), _z(sgt["schaden"]), _z(sgt["abkling"])]]]]),
		_held_faehigkeit(A, "luftschlag", tr("Luftschlag"), tr("Ultimative · einmal je Runde"), [[tr("Granaten"), str(ls["magazin"])], [tr("Dauer"), _z(ls["sek"]) + " s"], [tr("Schaden"), _z(ls["schaden"])]], [
			[tr("Von oben"), Stil.LEUCHT, [tr("Du schwebst %s s ohne Akku (%s Felder hoch) und wirfst %d Granaten: je %s Schaden im Umkreis von %s Feldern. Kein Teleport währenddessen.") % [_z(ls["sek"]), _z(ls["hoehe"]), int(ls["magazin"]), _z(ls["schaden"]), _z(ls["radius"])]]]]),
	]


## Pauls Seite im Brakk-Modus: Grundlagen, Elemente, Zauber klein/mittel/groß, Silhouette, Spielautomat, Jetons und
## Gacha, Tränke (Werte.PAUL_EGO). Jede Karte trägt ihren Teil in „teil“ (Zwischenüberschrift der Seite).
func _paul_karten() -> Array:
	var P: Dictionary = Werte.PAUL_EGO
	var m: Dictionary = P["muenze"]
	var j: Dictionary = P["jetons"]
	var z: Dictionary = P["zauber"]
	var bl: Dictionary = P["blink"]
	var da: Dictionary = P["dash"]
	var si: Dictionary = P["silhouette"]
	var ko: Dictionary = P["kontakt"]
	var ab := BrakkFortschritt.ab_tabelle("paul")
	var A := "paul"
	var ca: Array = z["cast"]
	var ak: Array = z["abkling"]
	var grund: Array = [
		_paul_symbol(_held_faehigkeit(A, "muenze", tr("Münzwurf"), tr("Goldmünze zum Fadenkreuz"), [[tr("Schaden"), _z(m["schaden"])], [tr("Wurf alle"), _z2(m["takt"]) + " s"], [tr("Weite"), tr("%s Felder") % _z(m["weite"])]], [
			[tr("Links"), Stil.LEUCHT, [tr("Paul wirft im Takt eine Goldmünze von der rechten Hand zum Fadenkreuz. Gehalten wirft er weiter.")]],
			[tr("Jetons"), Stil.GOLD, [tr("Je %d Münztreffer ein Jeton, je Kill %d. Zauber kosten nichts – Jetons füttern den Gacha-Automaten an der Basis.") % [int(j["treffer_je"]), int(j["kill"])]]],
			[tr("Ringe"), Stil.GOLD, [tr("Der aktive Ring (Mausrad) wirkt mit seinem Grundeffekt auf Münzwurf, Dash-Spur und Band: Markierung, Bremse, Brand, Sprung. Im Ringregen des Jackpots wirken alle gekauften Ringe. Glutstrahlring mehr Schaden, Taktring schnellere Würfe, Wirbelring wird im Dauerwurf schneller.")]],
			[tr("Goldene Munition"), Stil.GOLD, [tr("Wie im Normalmodus: Zum Wellenstart +%d %% Schaden und Tempo je %d Gold im Konto – für Münze und Zauber.") % [roundi(Werte.PAUL_GOLD_JE * 100.0), Werte.PAUL_GOLD_SCHRITT]]]], false)),
		_held_faehigkeit(A, "zauber", tr("Koffer-Zauber"), tr("ein bis drei Elemente · R zaubert"), [[tr("Zaubern"), "%s / %s / %s s" % [_z2(ca[0]), _z2(ca[1]), _z2(ca[2])]], [tr("Cooldown"), "%s / %s / %s s" % [_z(ak[0]), _z(ak[1]), _z(ak[2])]]], [
			[tr("Elemente"), Stil.LEUCHT, [tr("[Q] Geld (Schaden und Jetons), [X] Chaos (Bewegung und Kontrolle, ab Stufe %d), [V] Zauber (Vorbereitung, ab Stufe %d) füllen bis zu drei Slots; ein viertes verdrängt das älteste.") % [int(ab["elem_x"]), int(ab["elem_v"])]]],
			[tr("Zaubern"), Stil.LEUCHT, [tr("[R] wirkt, was in den Slots liegt: ein Element ist ein kleiner, zwei ein mittlerer, drei ein großer Zauber. Danach sind die Slots leer. Erst zielen: die Vorschau am Boden zeigt, wo er wirkt. Linksklick (oder [R]) zaubert, Rechtsklick oder Esc bricht ab – ohne Abklingzeit.")]],
			[tr("Abklingzeit"), Stil.GOLD, [tr("Klein, mittel und groß haben je eine eigene Abklingzeit (%s / %s / %s s), die Balken unter den Slots zeigen sie. Laufende Zauber dürfen sich überlagern.") % [_z(ak[0]), _z(ak[1]), _z(ak[2])]]]], false),
		_paul_symbol(_held_faehigkeit(A, "dash", tr("Dash"), tr("halten · loslassen"), [[tr("Weite"), tr("%s–%s Felder") % [_z(da["min"]), _z(da["max"])]], [tr("Schaden"), _z(da["schaden"])], [tr("Cooldown"), _z(da["abkling"]) + " s"]], [
			[tr("Rechts halten"), Stil.LEUCHT, [tr("Lädt bis %s s, loslassen: Paul schießt in Blickrichtung vor, %s bis %s Felder in %s s, unverwundbar. Wer auf der Linie steht, nimmt %s Schaden und ist %s s markiert.") % [_z2(da["laden"]), _z(da["min"]), _z(da["max"]), _z2(da["dauer"]), _z(da["schaden"]), _z(da["mark_sek"])]]],
			[tr("Spur"), Stil.GOLD, [tr("Die Spur am Boden wirkt %s s mit dem Effekt des aktiven Rings auf jeden, der sie betritt.") % _z(da["spur_sek"])]]], false)),
		_paul_symbol(_held_faehigkeit(A, "dash", tr("Kontakt"), tr("Dash und Blink durch die Glücksbombe"), [[tr("Abstand"), tr("%s Felder") % _z2(ko["abstand"])]], [
			[tr("Dash"), Stil.LEUCHT, [tr("Dashst du durch die Glücksbombe, fliegt sie in Dash-Richtung %s Felder weiter.") % _z(ko["dash_weite"])]],
			[tr("Blink"), PaulSilhouette.FARBE, [tr("Blinkst du hindurch, erscheint an der neuen Silhouette eine Kopie in gleicher Richtung mit %d %% Kraft.") % roundi(float(ko["blink_staerke"]) * 100.0),
				tr("Nur für die Bombe, nicht für Münzen, Inflation oder den Ringregen. Am Fadenkreuz steht dann „Kontakt“.")]]], false)),
		_paul_sprung_karte(),
		_held_faehigkeit(A, "treppe", tr("Lichttreppe"), tr("auf den Wall"), [], [[tr("Hinauf"), Stil.LEUCHT, [tr("[E] mit Blick auf einen Erdwall baut eine Treppe hinauf.")]]], false),
	]
	var sil: Array = [
		_paul_symbol(_held_faehigkeit(A, "blink", tr("Blink"), tr("Sprung mit Silhouette"), [[tr("Weite"), tr("%s Felder") % _z(bl["felder"])], [tr("Cooldown"), _z(bl["abkling"]) + " s"], [tr("Silhouette"), _z(bl["silhouette_sek"]) + " s"]], [
			[tr("Shift"), Stil.LEUCHT, [tr("Paul springt %s Felder in Laufrichtung (ohne Taste nach vorn); Mauern halten ihn auf. %s s unverwundbar.") % [_z(bl["felder"]), _z2(bl["unverwundbar"])],
				tr("Wo er stand, bleibt %s s eine goldene Silhouette mit einem Band zu ihm.") % _z(bl["silhouette_sek"])]]], false)),
		_paul_symbol(_held_faehigkeit(A, "blink", tr("Silhouette – Regeln"), tr("Relais · Echo · Band · Mitwurf"), [[tr("Echo"), "%d %%" % roundi(float(si["echo"]) * 100.0)], [tr("Band"), tr("%s / %s s") % [_z(si["band_schaden"]), _z2(si["band_takt"])]], [tr("Höchstens"), "%d" % int(z["sil_max"])]], [
			[tr("Relais"), PaulSilhouette.FARBE, [tr("Liegt der Zielpunkt eines Flächenzaubers auf der Silhouette oder landet die Glücksbombe auf ihr, springt der Zauber von ihr aus %s Felder weiter.") % _z(si["relais_weite"])]],
			[tr("Echo"), PaulSilhouette.FARBE, [tr("Goldregen, Bannkreis und Schmiergeld wirken zusätzlich an der Silhouette mit %d %% Kraft.") % roundi(float(si["echo"]) * 100.0)]],
			[tr("Band"), PaulSilhouette.FARBE, [tr("Wer das Band zwischen Paul und Silhouette kreuzt, nimmt %s Schaden alle %s s und ist markiert. Nur bis %s Felder Abstand, weiter weg ist es gestrichelt und wirkungslos.") % [_z(si["band_schaden"]), _z2(si["band_takt"]), _z(si["band_max"])]]],
			[tr("Mitwurf"), PaulSilhouette.FARBE, [tr("Bis zu %d Silhouetten stehen zugleich (Blink, Doppelgänger), die älteste geht. Wirft Paul eine Münze, wirft jede mit %d %% Schaden mit, wenn ein Gegner in Wurfweite ist.") % [int(z["sil_max"]), roundi(float(z["mitwurf"]) * 100.0)]]]], false)),
	]
	var ch: Array = z["chance"]
	var kg: Dictionary = Werte.PAUL_EGO["kleiner_gewinn"]
	var automat := _paul_symbol(_held_faehigkeit(A, "zauber", tr("Spielautomat"), tr("Walzen · Jackpot · Multicast"), [[tr("Jackpot"), "%d–%d %%" % [roundi(float(ch[2]) * 100.0), roundi(float(ch[0]) * 100.0)]], [tr("Multicast"), "×2–×4"]], [
		[tr("Walzen"), Stil.LEUCHT, [tr("Bei jedem Zauber drehen über Paul drei Walzen zufällig. Treffer ist jedes Element, das im Zauber steckt (groß gemischt: das stärkste).")]],
		[tr("Jackpot"), Stil.GOLD, [tr("Drei Treffer: Der Zauber kommt noch einmal – Multicast ×2, ab Stufe %d ×3, ab Stufe %d ×4. Wiederholungen wirken an der Silhouette, falls eine steht.") % [int(ab["automat"]), int(ab["paulslot"])],
			tr("Chance: klein %d %%, mittel %d %%, groß gemischt %d %%, groß rein %d %%. Der Kasinotrank erhöht sie.") % [roundi(float(ch[0]) * 100.0), roundi(float(ch[1]) * 100.0), roundi(float(ch[2]) * 100.0), roundi(float(ch[3]) * 100.0)]]],
		[tr("Kleiner Gewinn"), Stil.GOLD, [tr("Zwei Treffer: Der Zauber wirkt mit %d %% Kraft, dazu +%d Jetons.") % [roundi(float(kg["staerke"]) * 100.0), int(kg["jetons"])]]]], false), "jackpot")
	if bool(z.get("walzen_timing", false)):
		automat = _paul_symbol(_held_faehigkeit(A, "automat", tr("Spielautomat"), tr("Walzen · Gratiszauber · Paulslot"), [[tr("Symbol"), _z2(z["walzen_takt"]) + " s"], [tr("Paulslot"), tr("alle %s s") % _z(z["paulslot_takt"])]], [
			[tr("Walzen"), Stil.LEUCHT, [tr("Über Paul dreht immer eine Walze langsam durch Q, X und V (%s s je Symbol). Jeder Zauber hält sie auf dem Element an, das sie gerade zeigt – dann dreht die nächste.") % _z2(z["walzen_takt"])]],
			[tr("Gratiszauber"), Stil.GOLD, [tr("Steht die dritte Walze, wirkt der große Zauber der drei Elemente gratis am selben Ziel.")]],
			[tr("Paulslot"), Stil.GOLD, [tr("Drei gleiche (ab Stufe %d): Bis zum Ende der Welle zaubert Paul alle %s s einen zufälligen Zauber auf den nächsten Gegner.") % [int(ab["paulslot"]), _z(z["paulslot_takt"])]]]], false), "jackpot")
	automat["bild"]["glyphe"] = "elem_x"
	var teile: Array = [[tr("Grundlagen"), grund], [tr("Elemente"), []], [tr("Zauber klein"), []], [tr("Zauber mittel"), []], [tr("Zauber groß"), []],
		[tr("Silhouette"), sil], [tr("Spielautomat"), [automat]], [tr("Jetons & Gacha"), [_paul_gacha_karte()]], [tr("Tränke & Gegenstände"), []]]
	for e: String in ["Q", "X", "V"]:
		(teile[1][1] as Array).append(_paul_element(e))
	for kombi: String in PaulZauber.KOMBI:
		(teile[1 + kombi.length()][1] as Array).append(_paul_kombi(kombi))
	for id: String in P["traenke"]["reihe"]:
		(teile[8][1] as Array).append(_paul_trank_karte(id))
	var karten: Array = []
	for t: Array in teile:
		for k: Dictionary in t[1]:
			k["teil"] = t[0]
			karten.append(k)
	return karten


func _paul_sprung_karte() -> Dictionary:
	var k := _held_faehigkeit("paul", "doppelsprung", tr("Münzsprung"), tr("Doppelsprung"), [[tr("Höhe"), tr("%s Felder") % _z(Werte.PAUL_EGO["doppelsprung"]["hoehe"])]], [
		[tr("In der Luft"), Stil.LEUCHT, [tr("Leertaste in der Luft: ein Münzfunke unter den Füßen trägt dich noch einmal hoch – gerade so auf die Wallkrone.")]]], false)
	k["bild"]["symbol_art"] = "sprung"
	return k


## Was ein Zauber tut (Abschnitte seiner Karte).
func _paul_zauber_text(spell: String) -> Array:
	var P: Dictionary = Werte.PAUL_EGO
	var d: Dictionary = P.get(spell, {})
	match spell:
		"muenzfaecher":
			return [tr("%d Münzen fliegen im Fächer (%s°) von der Hand, je %d %% Münzschaden, %s Felder weit.") % [int(d["muenzen"]), _z(d["winkel"]), roundi(float(d["schaden"]) * 100.0), _z(d["weite"])]]
		"wuerfelwurf":
			return [tr("Ein Würfel fliegt %s Felder geradeaus und trifft jeden Gegner auf der Linie (%s Schaden). Die Augenzahl gilt für alle:") % [_z(d["weite"]), _z(d["schaden"])],
				tr("1 Frost (%d %% langsamer, %s s) · 2 Betäubung (%s s) · 3 Markierung (%s s) · 4 Rückstoß (%s Felder) · 5 doppelter Schaden · 6 ein Jeton je Treffer.") % [roundi((1.0 - float(d["frost"])) * 100.0), _z(d["sek"]), _z(d["betaeubt"]), _z(d["mark_sek"]), _z(d["rueck"])]]
		"doppelgaenger":
			return [tr("Setzt eine Silhouette ans Ziel (%s s), mit allen Regeln der Silhouette. Bis zu %d stehen zugleich – die älteste geht.") % [_z(d["sek"]), int(P["zauber"]["sil_max"])]]
		"geldwirbel":
			return [tr("Lädt %s s vor Paul, dann fährt der Wirbel %s Felder geradeaus: %s Schaden, hebt jeden Gegner hoch (%s s außer Gefecht) und schiebt ihn %s Felder weiter.") % [_z2(d["cast"]), _z(d["weite"]), _z(d["schaden"]), _z2(d["hoch_sek"]), _z(d["stoss"])]]
		"gluecksbombe":
			var bombe: Array = [tr("Fliegt im Bogen ans Ziel und platzt bei der Landung. Landet sie auf einer Silhouette, wirft die sie %s Felder weiter. Gewürfelt wird beim Knall:") % _z(P["silhouette"]["relais_weite"])]
			for e: Array in d["stufen"]:
				bombe.append(tr("%d %%: %s – %s Schaden, %s Felder") % [roundi(float(e[1]) * 100.0), tr(str(e[0])), _z(e[2]), _z(e[3])] + (tr(", stößt %s Felder weg") % _z(e[4]) if float(e[4]) > 0.0 else ""))
			return bombe
		"bannkreis":
			return [tr("Ein Kreis von %s Feldern Radius, %s s lang: Gegner darin sind %d %% langsamer und markiert.") % [_z(d["radius"]), _z(d["sek"]), roundi((1.0 - float(d["tempo"])) * 100.0)]]
		"schnellfeuer":
			return [tr("%s s lang wirft Paul seine Münzen ×%s so schnell.") % [_z(d["sek"]), _z(d["faktor"])]]
		"falschgeld":
			return [tr("Erscheint ohne Flug als Hologramm am Ziel und bleibt %s s als Münzhaufen liegen: Gegner in Reichweite greifen ihn statt deiner Truppen an. Platzt nach %s Schaden oder am Ende (%s Schaden). Auf die Silhouette: sie wird der Köder.") % [_z(d["liegt"]), _z(d["leben"]), _z(d["knall"])]]
		"zaubertrick":
			return [tr("Paul und Silhouette tauschen den Platz, die Silhouette steht wieder %s s. Auf der Strecke reißt der Boden auf: %s Schaden und Rückstoß.") % [_z(P["blink"]["silhouette_sek"]), _z(d["schaden"])]]
		"goldregen":
			return [tr("Eine Goldwolke regnet %s s Münzen auf %s Felder Radius: wenig Schaden (%s alle %s s), aber jeder %d. Treffer ein Jeton.") % [_z(d["sek"]), _z(d["radius"]), _z(d["schaden"]), _z2(d["takt"]), int(d["jeton_jeder"])]]
		"zahltag":
			return [tr("%s s lang eine goldene Aura um Paul (%s Felder): %s Schaden alle %s s an jeden darin, jeder %d. Treffer ein Jeton.") % [_z(d["sek"]), _z(d["radius"]), _z(d["schaden"]), _z2(d["takt"]), int(d["jeton_jeder"])]]
		"kurssturz":
			return [tr("Eine fallende Kurslinie, %s Felder weit durch alles, auch Mauern: %s Schaden an jeden darauf, %s s markiert (nimmt mehr Schaden).") % [_z(d["weite"]), _z(d["schaden"]), _z(d["verwundbar"])]]
		"sturmlauf":
			return [tr("%s s lang dashen Paul und seine Silhouetten abwechselnd durch den nächsten Gegner in %s Feldern: je %s Schaden und Stoß auf der Strecke. Paul ist so lange unverwundbar.") % [_z(d["kanal"]), _z(d["weite"]), _z(d["schaden"])]]
		"echosturm":
			return [tr("Jede Silhouette wiederholt den zuletzt gewirkten mittleren Zauber mit %d %% Kraft. Ohne Silhouette wirkt Paul ihn selbst.") % roundi(float(d["staerke"]) * 100.0)]
		"schmiergeld":
			return [tr("%s s lang greifen Gegner in %s Feldern Radius nicht an und treiben ziellos. Bosse werden nur gebremst.") % [_z(d["sek"]), _z(d["radius"])]]
		"inflation":
			return [tr("Überlauf-Kette vom Gegner am Fadenkreuz: Der Blitz trägt %s Schaden. Jeder Treffer verbraucht, was der Gegner an Leben verliert; der Rest springt weiter, mindestens %s je Sprung.") % [_z(d["pool"]), _z(d["schaden"])],
				tr("%d Sprünge, je %d Jetons im Vorrat einer mehr (bis %d). Springt auch über die Silhouette und trifft dabei das Band. Am letzten Gegner ein Knall (%s Schaden, %s Felder).") % [int(d["spruenge"]), int(d["je_jetons"]), int(d["max"]), _z(d["knall"]), _z(d["knall_radius"])]]
		"pfaendung":
			return [tr("Ein Siegel am Ziel (%s Felder Radius, %s s): Wer darin steht, ist gepfändet und nimmt +%d %% Schaden von allem, auch von Truppen und Türmen.") % [_z(d["radius"]), _z(d["sek"]), roundi((float(d["aufschlag"]) - 1.0) * 100.0)],
				tr("Fällt ein Gepfändeter, gibt es %d Jetons. Echo an jeder Silhouette.") % int(d["jetons"])]
		"spiegel":
			return [tr("Zwei Spiegel-Silhouetten %s Felder links und rechts der echten (oder von Paul); sie stehen, bis der nächste große Zauber bereit ist, und %s s länger. Für jede gelten alle Regeln; das Band teilt seinen Schaden. Der Zaubertrick tauscht mit einer zufälligen.") % [_z(d["abstand"]), _z(d["plus"])]]
		"jackpot":
			return [tr("Die drei Grundzauber klein nacheinander am Ziel: Goldregen, Glücksbombe und Bannkreis."),
				tr("Dazu der Ringregen: Alle gekauften Ringe kreisen %s s um das Ziel und wirken dann je einmal auf jeden Gegner in %s Feldern.") % [_z(d["ringe_sek"]), _z(d["ringe_radius"])]]
	return []


## Jetons und Gacha-Automat: Quellen, Verlust, Stufen.
func _paul_gacha_karte() -> Dictionary:
	var P: Dictionary = Werte.PAUL_EGO
	var j: Dictionary = P["jetons"]
	var ga: Dictionary = P["gacha"]
	var st: Array = ga["stufen"]
	var t: Dictionary = P["traenke"]
	var k := _faehigkeit(tr("Jetons und Gacha-Automat"), tr("Jetons einwerfen · Trank ziehen"), {"glyphe": "muenze", "farbe": Stil.GOLD}, 1, "[F]", "–",
		[[tr("Stufen"), "I–IV"], [tr("ab"), "%d / %d / %d / %d" % [int(st[0]), int(st[1]), int(st[2]), int(st[3])]]], [
		[tr("Quellen"), Stil.GOLD, [tr("Je %d Münztreffer ein Jeton, je Kill %d, dazu Treffer des Goldregens, Würfel-Sechsen und ein gewonnener Einsatz. Keine Obergrenze.") % [int(j["treffer_je"]), int(j["kill"])]]],
		[tr("Verlust"), Stil.WARN, [tr("Fällst du, sind %d %% weg, jedes Leben, das die Basis verliert, kostet %d %% (abgerundet, mindestens 1).") % [roundi(float(j["tod"]) * 100.0), roundi(float(j["leben"]) * 100.0)]]],
		[tr("Automat"), Stil.LEUCHT, [tr("Steht neben dem Lichtterminal. In der Bauphase öffnet [F] in der Nähe die Tafel: Einsatz in %d-er-Schritten oder alles, dann ziehen – so oft du willst.") % int(ga["schritt"]),
			tr("Stufe I ab %d Jetons, II ab %d, III ab %d, IV ab %d. Der Trank wirkt bis zum Ende der nächsten Welle; derselbe noch einmal: die höhere Stufe gilt, die Zeit beginnt neu. Verschiedene Tränke wirken zugleich, Fallen nimmt keinen.") % [int(st[0]), int(st[1]), int(st[2]), int(st[3])],
			tr("Neben Tränken gibt es Runen (wirken wie Tränke), Gegenstände (Beutel, [T] benutzt) und Leihwaffen anderer Helden. Seltene Beute (Glückstrunk, Granatwerfer, Leihwaffen) je %d %%, ab Stufe III je %d %%.") % [roundi(float(t["gewicht"][6])), roundi(float(t["selten_ab3"]))]]]])
	return _paul_symbol(k, "muenze")


## Karte eines Tranks mit Symbol (traenke.png) und Wirkung je Stufe.
func _paul_trank_karte(id: String) -> Dictionary:
	var zeilen: Array[String] = []
	for st in 4:
		zeilen.append("%s: %s" % [PaulTraenke.ROEMISCH[st + 1], PaulTraenke.wirkung(id, st + 1)])
	var i := (Werte.PAUL_EGO["traenke"]["reihe"] as Array).find(id)
	var selten := (Werte.PAUL_EGO["traenke"]["selten"] as Array).has(id)
	return _faehigkeit(PaulTraenke.trank_name(id), tr("%s · selten") % PaulTraenke.art_name(id) if selten else PaulTraenke.art_name(id), {"glyphe": "zauber", "farbe": PaulTraenke.FARBE[id], "trank": id}, 1, "–", "–",
		[[tr("Chance"), "%d %%" % roundi(float(Werte.PAUL_EGO["traenke"]["gewicht"][i]))]], [[tr("Je Stufe"), PaulTraenke.FARBE[id], zeilen]])


## Symbol aus symbole_paul.png (PaulSymbole) auf eine Karte legen.
func _paul_symbol(k: Dictionary, symbol: String = "") -> Dictionary:
	k["bild"]["paul_symbol"] = symbol if symbol != "" else str(k["bild"].get("held_symbol", ""))
	return k


## Karte eines Elements: seine drei reinen Zauber und in welchen Mischungen es steckt.
func _paul_element(e: String) -> Dictionary:
	var art := "elem_" + e.to_lower()
	var namen: Array[String] = []
	for kombi: String in PaulZauber.KOMBI:
		if e in kombi and kombi.count(e) < kombi.length():
			namen.append("%s %s" % [kombi, tr(str(PaulZauber.SPELL_NAME[PaulZauber.KOMBI[kombi]]))])
	var rein: Array[String] = []
	for n in range(1, 4):
		rein.append("%s %s" % [e.repeat(n), tr(str(PaulZauber.SPELL_NAME[PaulZauber.KOMBI[e.repeat(n)]]))])
	var k := _held_faehigkeit("paul", art, tr(str(Werte.EGO_AKTIONEN.get(art, art))), tr("Element · füllt einen Slot"), [], [
		[tr("Rein"), PaulZauber.FARBE[e], rein],
		[tr("Mischungen"), Stil.GOLD, namen]], false)
	k["bild"]["farbe"] = PaulZauber.FARBE[e]
	return _paul_symbol(k, art)


## Karte eines Zaubers, ab der Stufe seines spätesten Elements; Zaubern und Cooldown seiner Größe.
## Outfit-Kombinationen auf Pauls Anführer-Karte: werden beim Spielen entdeckt. In einer Partie mit Paul nur die laufenden.
func _paul_kombi_zeilen() -> Array:
	var sp := get_tree().current_scene if is_inside_tree() else null
	var paul: Variant = sp.get("paul") if sp != null else null
	var kz: Array = []
	if paul is PaulModus:
		for kid: String in Werte.PAUL_KOMBIS:
			if (paul as PaulModus).kombi(kid):
				var kd: Dictionary = Werte.PAUL_KOMBIS[kid]
				kz.append("✓ %s (%s + %s): %s" % [tr(str(kd["name"])), PaulModus.partner_name(str(kd["teile"][0])), PaulModus.partner_name(str(kd["teile"][1])), tr(str(kd["text"]))])
	if kz.is_empty():
		kz.append(tr("Kombis entdeckst du beim Spielen."))
	return kz


func _paul_kombi(kombi: String) -> Dictionary:
	var spell: String = PaulZauber.KOMBI[kombi]
	var ab := BrakkFortschritt.ab_tabelle("paul")
	var stufe := 1
	for e: String in ["X", "V"]:
		if e in kombi:
			stufe = maxi(stufe, int(ab.get("elem_" + e.to_lower(), 1)))
	var z: Dictionary = Werte.PAUL_EGO["zauber"]
	var n := kombi.length()
	var cast := float((z["cast"] as Array)[n - 1])
	if Werte.PAUL_EGO.has(spell):
		cast = float(Werte.PAUL_EGO[spell].get("cast", cast))
	var werte: Array = [[tr("Zaubern"), _z2(cast) + " s"], [tr("Cooldown"), _z(float((z["abkling"] as Array)[n - 1])) + " s"]]
	var farbe: Color = PaulZauber.FARBE[PaulZauber.element_von(spell)] if kombi.count(kombi[0]) == n else Stil.GOLD
	var bild := {"glyphe": "zauber", "farbe": farbe}
	var k := _faehigkeit(tr(str(PaulZauber.SPELL_NAME[spell])), kombi, bild, stufe, _taste("paul", "zauber"), "–", werte, [[kombi, farbe, _paul_zauber_text(spell)]])   # sprache: fest (Kombination)
	return _paul_symbol(k, spell)
