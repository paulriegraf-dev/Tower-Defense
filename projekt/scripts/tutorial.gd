class_name Tutorial
extends CanvasLayer
## Tutorial (15.11.) im Stil von Terrain-Conquester: Sonde 7 meldet sich im Hologramm-Funkfenster und erklärt
## in einer echten Partie je Schritt EINEN Handgriff mit kurzem Warum. Ring und Pfeil zeigen auf die Kachel oder
## den Knopf, dann wartet das Tutorial, bis der Spieler es getan hat. „Tutorial beenden“ geht jederzeit; danach läuft
## die Partie normal weiter, mit dem Rest-Budget, aber mindestens dem Startbudget.
## Beim Start des normalen Spiels fragt Sonde 7 zuerst, ob man das Tutorial möchte.
##
## drei Arten von Schritten (statt „Weiter“ überall wie am 22.11.):
##   Aktion     („fertig“): kein „Weiter“; geht von selbst weiter, sobald die Bedingung erfüllt ist.
##   Warten     („fertig“, ohne eigenen Handgriff): kein „Weiter“; wartet, bis die Welle vorbei ist (Bauphase).
##   Erklärung  (ohne „fertig“): „Weiter“.
## Bauen geht nur mit den Werkzeugen des Schritts („werkzeuge“), Aufwerten nur bei „aufwerten“; alles andere ist
## ausgegraut („Später im Tutorial.“). Die Welle startet nur in Schritten mit „welle“.
## „budget“: Beim Betreten setzt der Schritt das Budget genau auf den Preis der Übung, Überschuss verfällt.
## „haelt“: Wird diese Bedingung in einer späteren Bauphase wieder ungültig (Fabrik abgerissen …), springt das
## Tutorial auf diesen Schritt zurück, sagt kurz warum („rueck“) und macht danach dort weiter, wo es war.
##
##  Nr  id               Art        Bedingung („fertig“)                      Werkzeuge         Budget
##   1  prinzip          Erklärung  –                                          –                 –
##   2  weg              Erklärung  –                                          –                 –
##   3  runden           Erklärung  –                                          –                 –
##   4  fabrik_waehlen   Aktion     Werkzeug Fabrik gewählt (oder Fabrik steht) Fabrik           Fabrikpreis
##   5  fabrik_setzen    Aktion     mindestens 1 Fabrik            (hält)     Fabrik            Fabrikpreis
##   6  fabrik_menue     Aktion     Fabrikmenü offen                           –                 –
##   7  truppen          Erklärung  –                                          –                 –
##   8  fabrik2          Aktion     mindestens 2 Fabriken          (hält)     Fabrik            Fabrikpreis
##   9  scharf           Aktion     eine Fabrik baut kein Technogunner (hält) –                 –
##  10  welle1           Aktion     Welle läuft                                Start             –
##  11  tempo            Warten     Bauphase von Runde 2                       –                 –
##  12  waelle           Aktion     3 Erdwälle mehr als zu Beginn  (hält)     Erdwall           3 Erdwälle (meist gratis)
##  13  linie            Erklärung  –                                          –                 –
##  14  stellung         Aktion     eine Stellung steht            (hält)     Stellung          Stellungspreis
##  15  welle2           Aktion     Welle läuft                                Start             –
##  16  sicht            Warten     Bauphase von Runde 3                       –                 –
##  17  turm_waehlen     Aktion     Werkzeug Turm gewählt                      Turm              –
##  18  formen           Aktion     Werkzeug abgelegt                          Turm              –
##  19  h_auf            Aktion     Formationen [H] offen                      –                 –
##  20  h_zu             Aktion     Formationen zu                             –                 –
##  21  turm             Aktion     ein Turm steht                 (hält)     Erdwall, Turm     Turm + bis zu 4 Erdwälle
##  22  turm_menue       Aktion     Turmmenü offen                             –                 –
##  23  stufe1           Aktion     eine Fabrik auf Stufe 1        (hält)     Aufwerten         Preis Stufe 1
##  24  zielwahl         Erklärung  –                                          –                 –
##  25  tor              Erklärung  –                                          –                 –
##  26  batterie         Erklärung  –                                          –                 –
##  27  brakk            Erklärung  –                                          –                 –
##  28  checkpoints      Erklärung  –                                          –                 –
##  29  uebersicht       Aktion     Übersicht [I] auf und wieder zu            –                 –
##  30  schadensliste    Erklärung  –                                          –                 –
##  31  abschluss        Erklärung  –                                          –                 –

const BAU := 0                    # main.gd Phase.BAU
const KAMPF := 1                  # main.gd Phase.KAMPF
const TIPP_TEMPO := 55.0          # Zeichen je Sekunde
## Funkfenster in der Hologramm-Sprache der Oberfläche (ui_stil.gd: Lila, Schrägen, Abtastzeilen)
## statt der glatten Cyan-Platte. Das Ziel eines Schritts zeigen Zielklammern, eine Leitung vom Funkfenster und ein
## kurz abgedunkelter Rest des Bildschirms (vorher: pulsierender Kasten mit Pfeil).
const HOLO := Color("8a5cff")          # = Stil.HOLO
const HOLO_HELL := Color("c9a8ff")     # = Stil.HOLO_HELL
const HOLO_TEXT := Color("c8f4ff")
const ZIEL_EINRASTEN := 0.45           # so lange fliegen die Zielklammern auf das Ziel zu (Sekunden, Echtzeit)
const ZIEL_DUNKEL_START := 0.42        # Abdunkeln außerhalb des Ziels beim Erscheinen ...
const ZIEL_DUNKEL_RUHE := 0.16         # ... und danach
const SONDE := "res://assets/sprites/tutorial/sonde7.png"   # neues Porträt (das 48er doppelt; altes als sonde7_alt.png)
const Stil := preload("res://scripts/ui/ui_stil.gd")
# Lichter im 96er-Porträt (wie in Terrain-Conquester): leuchten, solange Sonde 7 spricht
# neues Porträt – die Lichter sitzen auf dem T-Visier (Balken links/rechts, Steg), vorher auf den alten Linsen
const LICHTER := [[50, 38, 4, Color("6cecfe")], [64, 38, 4, Color("6cecfe")], [60, 50, 4, Color("6cecfe")]]
# Feste Karte fürs Tutorial, damit die gezeigten Felder immer passen
const TUT_CHECKPOINTS := [[7, 3], [13, 6]]
const TUT_BASIS := Vector2i(18, 5)

var spiel: Node
var _schritte: Array = []
var _index := -1
var _gezeigt := 0.0
var _zeit := 0.0
var _merk: Dictionary = {}
var _frage := true                # zuerst: Tutorial ja oder nein?
var _aus := false
var _zurueck := -1                # nach einem Rücksprung geht es bei diesem Schritt weiter
var _w0 := -1                     # Erdwälle vor dem Erdwall-Schritt (für dessen Bedingung)
var _gefuehrt := false            # Sperren gelten nur hier (BrakkTutorial erbt von dieser Klasse, hat aber eigene Regeln)
var _end_frage := false           # Tafel „Weiter ins echte Spiel?“ ist offen
var _ziel_seit := 0.0             # Echtzeit seit Beginn des Schritts (Zielklammern, Abdunkeln)
const GESPERRT := "Später im Tutorial."

var _wurzel: Control
var _zeichner: Control
var _box: PanelContainer
var _bild: TextureRect
var _lichter: Control
var _name: Label
var _text: Label
var _hinweis: Label
var _fortschritt: Label
var _btn_weiter: Button
var _btn_skip: Button
var _btn_ende: Button
var _btn_nein: Button


func _ready() -> void:
	layer = 30
	HinterMenue.an(self, _schliesst_formationen)   # auch während der Pause, die den Baum anhält
	_wurzel = Control.new()
	_wurzel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wurzel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wurzel)
	_zeichner = Control.new()
	_zeichner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_zeichner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zeichner.draw.connect(_zeichne_ziel)
	_wurzel.add_child(_zeichner)

	# Handlungsanweisung als Holo-Pille am Ziel (07.12.; vorher gelber Text am Fenster)
	_hinweis = Label.new()
	_schrift(_hinweis, 18)
	_hinweis.add_theme_color_override("font_color", Color.WHITE)
	var pille := StyleBoxFlat.new()
	pille.bg_color = Color(0.04, 0.02, 0.1, 0.86)
	pille.border_color = HOLO_TEXT
	pille.set_border_width_all(1)
	pille.corner_radius_top_left = 6
	pille.corner_radius_bottom_right = 6
	pille.corner_detail = 1
	pille.content_margin_left = 10
	pille.content_margin_right = 10
	pille.content_margin_top = 2
	pille.content_margin_bottom = 3
	pille.shadow_color = Color(HOLO, 0.45)
	pille.shadow_size = 6
	_hinweis.add_theme_stylebox_override("normal", pille)
	_wurzel.add_child(_hinweis)

	_box = PanelContainer.new()
	var leer := StyleBoxEmpty.new()   # die Holo-Tafel malt _male_box
	leer.content_margin_left = 18
	leer.content_margin_right = 16
	leer.content_margin_top = 14
	leer.content_margin_bottom = 12
	_box.add_theme_stylebox_override("panel", leer)
	_box.draw.connect(_male_box)
	_box.custom_minimum_size = Vector2(640, 0)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.gui_input.connect(_box_klick)
	_wurzel.add_child(_box)

	var reihe := HBoxContainer.new()
	reihe.add_theme_constant_override("separation", 12)
	_box.add_child(reihe)
	_bild = TextureRect.new()
	_bild.texture = load(SONDE)
	_bild.custom_minimum_size = Vector2(96, 96)
	_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bild.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bild.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bild.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reihe.add_child(_bild)
	_lichter = Control.new()
	_lichter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lichter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lichter.draw.connect(_zeichne_lichter)
	_bild.add_child(_lichter)

	var rechts := VBoxContainer.new()
	rechts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rechts.add_theme_constant_override("separation", 4)
	reihe.add_child(rechts)
	_name = Label.new()
	_name.text = tr("SONDE 7 · LEITSTELLE")
	_holo_schrift(_name, 24)
	_name.add_theme_color_override("font_color", HOLO_HELL)
	rechts.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(500, 66)
	_schrift(_text, 19)
	_text.add_theme_color_override("font_color", HOLO_TEXT)
	_text.add_theme_color_override("font_shadow_color", Color(HOLO, 0.6))
	_text.add_theme_constant_override("shadow_offset_x", 0)
	_text.add_theme_constant_override("shadow_offset_y", 0)
	_text.add_theme_constant_override("shadow_outline_size", 4)
	rechts.add_child(_text)
	var knoepfe := HBoxContainer.new()
	knoepfe.add_theme_constant_override("separation", 8)
	rechts.add_child(knoepfe)
	_fortschritt = Label.new()
	_schrift(_fortschritt, 17)
	_fortschritt.add_theme_color_override("font_color", Color(HOLO_HELL, 0.75))
	_fortschritt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knoepfe.add_child(_fortschritt)
	_btn_ende = _leiser_knopf(tr("Tutorial beenden"))
	_btn_ende.pressed.connect(beenden)
	_btn_nein = _knopf(knoepfe, tr("Direkt spielen"), false)
	_btn_nein.pressed.connect(beenden)
	_btn_skip = _knopf(knoepfe, tr("Überspringen"), false)
	_btn_skip.pressed.connect(_weiter)
	_btn_weiter = _knopf(knoepfe, tr("Weiter ▸"), true)
	_btn_weiter.pressed.connect(_weiter)

	_schritte = _baue_schritte()
	_zeige_frage()


## Pixelschrift (VT323) für ein Label/einen Knopf. `einheiten` = Größe im 1280×720-Raum; auf dem 25er-Raster scharf.
## Pixelschrift VT323 für Labels und Knöpfe. Immer die geglättete Fassung: Godot streckt Labels mit dem Fenster
## (z. B. ×1,5 bei 1080p), ungeglättet verlören die Buchstaben dabei Pixel („S“ wird zu „B“).
func _schrift(c: Control, einheiten: int) -> void:
	c.add_theme_font_override("font", Stil.schrift_fuer(1))   # 1 liegt nie im 25er-Raster: geglättete Fassung
	c.add_theme_font_size_override("font_size", einheiten)


func _knopf(eltern: Control, text: String, hell: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	_schrift(b, 18)
	# Holo-Feld (Schräge oben links und unten rechts, lila Grund, helle Kante) – wie im Brakk-Tutorial
	for zustand: String in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(HOLO, (0.75 if hell else 0.16) + (0.2 if zustand != "normal" else 0.0))
		s.border_color = HOLO_TEXT if zustand != "normal" else HOLO_HELL
		s.set_border_width_all(1)
		s.corner_radius_top_left = 5
		s.corner_radius_bottom_right = 5
		s.corner_detail = 1
		s.set_content_margin_all(5)
		s.content_margin_left = 10
		s.content_margin_right = 10
		b.add_theme_stylebox_override(zustand, s)
	b.add_theme_color_override("font_color", Color.WHITE if hell else HOLO_TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	eltern.add_child(b)
	return b


## Nur blasser Text ohne Rahmen, außerhalb des Funkfensters: soll nicht wie der nächste Klick aussehen.
func _leiser_knopf(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	_schrift(b, 16)
	b.add_theme_color_override("font_color", Color(HOLO_TEXT, 0.5))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.1, 0.6))
	b.add_theme_constant_override("outline_size", 4)
	_wurzel.add_child(b)
	return b


## Titelzeile in der Holo-Schrift des Startmenüs (Brakk Holo Hoch, geglättet wie VT323 bei Labels).
func _holo_schrift(c: Control, groesse: int) -> void:
	var f: Variant = load(Stil.HOLO_PFAD) if ResourceLoader.exists(Stil.HOLO_PFAD) else null
	if f is FontFile:
		var h := (f as FontFile).duplicate() as FontFile
		h.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		h.fallbacks = [Stil.schrift_fuer(1)]
		c.add_theme_font_override("font", h)
		c.add_theme_font_size_override("font_size", groesse)
	else:
		_schrift(c, groesse - 6)


## Funkfenster als Holo-Tafel mit dunklem Grund (vorher nur im Brakk-Tutorial).
func _male_box() -> void:
	var r := Rect2(Vector2.ZERO, _box.size)
	_box.draw_colored_polygon(Stil.holo_umriss(r, 12.0), Color(0.04, 0.02, 0.1, 0.82))
	Stil.holo_tafel(_box, r, 1.0, _zeit, false)


# ------------------------------------------------------------------ Ablauf

func _zeige_frage() -> void:
	_frage = true
	Ton.spiele(self, "funkspruch")   # Beginn des Funkspruchs, danach je Schritt ui-dialog-pop
	_setze_text(tr("Kommandant, hier Sonde 7 von der Leitstelle. Die Myriaden rücken an. Soll ich dir in einer echten Partie Schritt für Schritt zeigen, wie du dich verteidigst? Danach spielst du einfach weiter."))
	_fortschritt.text = ""
	_hinweis.text = ""
	_btn_weiter.text = tr("Tutorial starten ▸")
	_btn_weiter.visible = true
	_btn_nein.visible = true
	_btn_skip.visible = false
	_btn_ende.visible = false


func _starte() -> void:
	_frage = false
	_btn_weiter.text = tr("Weiter ▸")
	_btn_nein.visible = false
	_btn_ende.visible = true
	# feste Karte: Checkpoints und Basis stehen immer gleich, damit die gezeigten Felder passen
	spiel.setze_checkpoints(TUT_CHECKPOINTS)
	spiel._protokoll["checkpoints"] = TUT_CHECKPOINTS.duplicate(true)
	spiel.setze_basis(TUT_BASIS)
	spiel._protokoll["tutorial"] = true
	_naechster()


func _weiter() -> void:
	if _frage:
		_starte()
		return
	_naechster()


func _naechster() -> void:
	if _zurueck >= 0:
		# Rücksprung erledigt – zurück zu dem Schritt, bei dem er ausgelöst wurde
		var ziel := _zurueck
		_zurueck = -1
		_zeige(ziel)
		return
	if _index >= _schritte.size() - 1:
		Profil.setze_einstellung("tutorial_fertig", true)   # bis zum Ende durchgespielt (Erfolg „Ausbilder“)
		_frage_ende()
		return
	_zeige(_index + 1)


## Am Ende fragt eine Tafel, ob es ins echte Spiel weitergeht (Ja = Partie läuft ohne Sonde 7 weiter)
## oder ins Hauptmenü (wie „Abbrechen“). Esc = Ja, damit niemand aus Versehen die Partie verliert. Das Tutorial bleibt
## aktiv, solange die Tafel offen ist – die nächste Welle startet also nicht.
func _frage_ende() -> void:
	var tafel: EndTafel = spiel.get("_bestaetigung")
	if tafel == null:
		beenden()
		return
	_end_frage = true
	_wurzel.visible = false
	var ja := func(): tafel.visible = false; beenden()
	var menue := func(): _aus = true; tafel.visible = false; spiel._zum_menue()
	tafel.zeige({
		"kicker": tr("SONDE 7 · LEITSTELLE"), "titel": tr("AUSBILDUNG ABGESCHLOSSEN"), "titel_farbe": HOLO, "rahmen": HOLO,
		"untertitel": tr("Weiter ins echte Spiel?"),
		"punkte": [
			["play", tr("Die Partie läuft weiter – als Nächstes Runde %d von %d.") % [spiel.welle, Werte.LETZTE_RUNDE]],
			["herz", tr("Deine Leben: %d.") % spiel.leben],
			["muenze", tr("Budget: %d – mindestens das Startbudget.") % maxi(spiel.budget, Werte.START_BUDGET)]],
		"knoepfe": [[tr("Ja, weiterspielen"), ja, HOLO], [tr("Hauptmenü"), menue, HOLO_TEXT]],
		"esc": ja,
	})


## Schritt `i` zeigen. `vorweg`: kurzer Satz davor (Rücksprung).
func _zeige(i: int, vorweg: String = "") -> void:
	_index = i
	_ziel_seit = 0.0
	Ton.spiele(self, "ui-dialog-pop")
	_merk = {}
	var s: Dictionary = _schritte[_index]
	if s.has("start"):
		(s["start"] as Callable).call()
	if s.has("budget"):
		spiel.budget = int((s["budget"] as Callable).call())   # genau der Preis der Übung, Rest verfällt
	if spiel.werkzeug != Karte.FREI and sperrt_bau(spiel.werkzeug) != "":
		spiel.werkzeug = Karte.FREI   # das Werkzeug des vorigen Schritts ablegen
	var text := tr(str(s["text"]))
	if s.has("werte"):
		text = text % (s["werte"] as Callable).call()   # Zahlen aus den Spielwerten, nicht fest im Text
	_setze_text((vorweg + " " if vorweg != "" else "") + text)
	# „Weiter“ nur bei Erklärungen. Aktionen und Warten gehen von selbst weiter (das „Weiter“
	# vom 22.11. ließ den Wellenstart überspringen – danach hing das Tutorial).
	_btn_weiter.visible = not s.has("fertig")
	_btn_skip.visible = false
	# Statt „Schritt 3 / 33“ nur das Thema: Orientierung, ohne mit der Gesamtlänge abzuschrecken (21.11.)
	for k in range(_index, -1, -1):
		if (_schritte[k] as Dictionary).has("thema"):
			_fortschritt.text = tr(str(_schritte[k]["thema"]))
			break


func beenden() -> void:
	if _aus:
		return
	_aus = true
	if spiel != null and not _frage:
		spiel.budget = maxi(spiel.budget, Werte.START_BUDGET)   # mindestens das Startbudget für die Partie danach
		spiel.melde(tr("Tutorial beendet – die Partie läuft normal weiter. [I] Übersicht und [H] Formationen helfen jederzeit."), 6.0)
	if spiel != null:
		spiel.tutorial = null
	queue_free()


## Übersicht öffnen/schließen über ihr Signal mitschreiben (in _merk – gilt für den laufenden Schritt).
func _lexikon_beobachten() -> void:
	var lx: CanvasItem = spiel.get("_lexikon")
	if lx == null:
		return
	if lx.visible:
		_merk["lexikon_auf"] = true
	if not lx.visibility_changed.is_connected(_lexikon_gewechselt):
		lx.visibility_changed.connect(_lexikon_gewechselt)


func _lexikon_gewechselt() -> void:
	var lx: CanvasItem = spiel.get("_lexikon") if spiel != null else null
	if lx == null or _aus:
		return
	if lx.visible:
		_merk["lexikon_auf"] = true
	elif bool(_merk.get("lexikon_auf", false)):
		_merk["lexikon_zu"] = true


## Darf die Welle gerade nicht starten? (vor der Antwort auf die Frage und bei Schritten mit "sperre")
func sperrt_welle() -> bool:
	if _aus:
		return false
	if _frage:
		return true
	# Streng Schritt für Schritt (15.11.): Die Welle startet nur in den Schritten, die genau das verlangen.
	return not (_index >= 0 and _index < _schritte.size() and bool((_schritte[_index] as Dictionary).get("welle", false)))


## Start-Knopf grau? Nur im Normal-Tutorial, und nur wenn die Welle gerade nicht starten darf.
func sperrt_start() -> bool:
	return _gefuehrt and sperrt_welle()


## Grund, warum das Werkzeug `typ` gerade gesperrt ist ("" = der Schritt erlaubt es).
func sperrt_bau(typ: int) -> String:
	if _aus or not _gefuehrt:
		return ""
	if _frage or _index < 0 or _index >= _schritte.size():
		return tr(GESPERRT)
	return "" if typ in ((_schritte[_index] as Dictionary).get("werkzeuge", []) as Array) else tr(GESPERRT)


## Grund, warum Aufwerten (Fabrik, Turm, Batterie) gerade gesperrt ist ("" = erlaubt). `z`: was aufgewertet werden soll.
## „aufwerten“ im Schritt: true = alles, "fabrik"/"turm" = nur das (21.12., Paul: Tester bauten im Fabrik-Schritt den Turm
## aus, dann fehlte das Geld und das Tutorial hing).
func sperrt_aufwerten(z: Vector2i = Karte.KEINE) -> String:
	if _aus or not _gefuehrt:
		return ""
	if not _frage and _index >= 0 and _index < _schritte.size():
		var erlaubt: Variant = (_schritte[_index] as Dictionary).get("aufwerten", false)
		if erlaubt is bool and erlaubt:
			return ""
		if erlaubt is String and z != Karte.KEINE:
			var ist_turm: bool = spiel.karte.ausbau.get(z, Karte.FREI) == Karte.TURM
			var ist_fabrik: bool = spiel.fabriken.has(z) and not ist_turm
			if (erlaubt == "fabrik" and ist_fabrik) or (erlaubt == "turm" and ist_turm):   # sprache: fest
				return ""
			if erlaubt == "fabrik":   # sprache: fest
				return tr("Jetzt erst die Fabrik ausbauen.")
			return tr(GESPERRT)
	return tr(GESPERRT)


## Ist in der Bauphase etwas weg, das ein schon erledigter Schritt hergestellt hat? Dann dorthin zurück.
func _pruefe_rueck() -> bool:
	if spiel.phase != BAU:
		return false
	for k in mini(_index, _schritte.size()):
		var s: Dictionary = _schritte[k]
		if s.has("haelt") and not (s["haelt"] as Callable).call():
			_zurueck = maxi(_zurueck, _index)
			_zeige(k, tr(str(s.get("rueck", ""))))
			return true
	return false


func _setze_text(t: String) -> void:
	_text.text = t
	_text.visible_characters = 0
	_gezeigt = 0.0


func _box_klick(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_gezeigt = INF   # Text sofort ganz zeigen


## Schritt „Formationen schließen“: Der Text muss über den offenen Formationen [H] stehen.
func _schliesst_formationen() -> bool:
	return _index >= 0 and _index < _schritte.size() and str((_schritte[_index] as Dictionary).get("id", "")) == "h_zu" \
		and not spiel._hud.pausiert() and not spiel._lexikon.visible


func _process(delta: float) -> void:
	if _aus:
		return
	visible = not spiel.verdeckt() or _schliesst_formationen()   # nicht vor Pause, Übersicht [I] und Formationen [H]
	if _end_frage:
		if not (spiel._bestaetigung as Control).visible:
			beenden()   # Tafel anders geschlossen – wie Ja
		return
	var echt := delta / maxf(Engine.time_scale, 0.01)   # Tippen und Blinken laufen unabhängig vom Spieltempo
	_zeit += echt
	_ziel_seit += echt
	if _gezeigt < INF:
		_gezeigt += TIPP_TEMPO * echt
	var vorher := _text.visible_characters
	_text.visible_characters = -1 if _gezeigt >= _text.text.length() else int(_gezeigt)
	Ton.tippe(self, _text.atr(_text.text), vorher, _text.visible_characters)
	if not _frage and _index >= 0:
		if _pruefe_rueck():
			return
		var s: Dictionary = _schritte[_index]
		if s.has("fertig") and (s["fertig"] as Callable).call():
			_naechster()
			return
		var h: Variant = s.get("hinweis", "")
		_hinweis.text = (h as Callable).call() if h is Callable else tr(str(h))
	_lege_box()
	_zeichner.queue_redraw()
	_lichter.queue_redraw()
	_box.queue_redraw()
	# Hologramm-Flackern (07.12.: leicht lila getönt wie die Tafel)
	_bild.modulate = Color(0.92, 0.88, 1.18, 0.86 if fmod(_zeit, 3.2) < 3.05 else 0.62)


## Fenster unten mittig – liegt das Ziel unten, rutscht es nach oben.
func _lege_box() -> void:
	_box.reset_size()
	var groesse := _box.size
	var y := 620.0 + Bildflaeche.ueberstand().y - groesse.y - 10.0   # über der Konsole (neue Oberfläche, 16.11.)
	var ziel := _ziel_rect()
	# 21.12. (Paul: „Sonde ist extrem im Weg“): nie über dem Ziel oder einem offenen Fabrik-/Turmmenü – der Reihe nach
	# unten Mitte, oben Mitte, unten links/rechts, oben links/rechts; passt nichts, wie bisher.
	var frei: Array[Rect2] = []
	if ziel.size != Vector2.ZERO:
		frei.append(ziel.grow(8.0))
	var menue: Control = spiel.get("_fabrikmenue") as Control
	if menue != null and menue.is_visible_in_tree():
		frei.append(menue.get_global_rect().grow(8.0))
	var breite := Bildflaeche.groesse().x
	var mitte := roundf((breite - groesse.x) / 2.0)
	var rechts := roundf(breite - groesse.x - 16.0)
	var orte: Array[Vector2] = [Vector2(mitte, y), Vector2(mitte, 92.0), Vector2(16.0, y), Vector2(rechts, y), Vector2(16.0, 92.0), Vector2(rechts, 92.0)]
	var ort := Vector2(mitte, 92.0 if ziel.size != Vector2.ZERO and ziel.end.y > y - 30.0 else y)
	for o: Vector2 in orte:
		var r := Rect2(o, groesse)
		if not frei.any(func(b: Rect2) -> bool: return b.intersects(r)):
			ort = o
			break
	y = ort.y
	_box.position = ort
	_hinweis.visible = _hinweis.text != ""
	_hinweis.reset_size()
	var hs := _hinweis.size
	if ziel.size == Vector2.ZERO:
		_hinweis.position = _box.position + (Vector2(16, groesse.y + 8) if y < 100.0 else Vector2(16, -hs.y - 8))
		_lege_ende()
		return
	# die Anweisung steht am Ziel – darunter, sonst darüber; nie auf dem Funkfenster
	var kasten := Rect2(_box.position, groesse).grow(6.0)
	var hp := Vector2(ziel.get_center().x - hs.x / 2.0, ziel.end.y + 16.0)
	if hp.y + hs.y > 712.0 or kasten.intersects(Rect2(hp, hs)):
		hp.y = ziel.position.y - 16.0 - hs.y
	hp.x = clampf(hp.x, 8.0, 1272.0 - hs.x)
	hp.y = clampf(hp.y, 8.0, 712.0 - hs.y)
	_hinweis.position = hp.round()
	_lege_ende()


## „Tutorial beenden“ unten rechts über der Konsole; steht dort gerade die Anweisung, darüber.
func _lege_ende() -> void:
	var g := _btn_ende.size
	var p := SichererRand.sicher().end - Vector2(8.0, 106.0 * SichererRand.faktor()) - g   # 106 = Höhe des Start-Knopfs mit Abstand
	if _hinweis.visible and Rect2(p, g).grow(6.0).intersects(Rect2(_hinweis.position, _hinweis.size)):
		p.y = _hinweis.position.y - g.y - 6.0
	_btn_ende.position = p.round()


func _ziel_rect() -> Rect2:
	if _frage or _index < 0:
		return Rect2()
	var s: Dictionary = _schritte[_index]
	if not s.has("ziel"):
		return Rect2()
	var r: Variant = (s["ziel"] as Callable).call()
	return r if r is Rect2 else Rect2()


func _zeichne_ziel() -> void:
	var r := _ziel_rect()
	if r.size == Vector2.ZERO:
		return
	var g := _zeichner.size
	var t := clampf(_ziel_seit / ZIEL_EINRASTEN, 0.0, 1.0)
	var ein := 1.0 - pow(1.0 - t, 3.0)
	var loch := r.grow(8.0)
	# 1) Rest abdunkeln: kräftig beim Erscheinen, danach zurückhaltend (das Spiel bleibt lesbar)
	var dunkel := lerpf(ZIEL_DUNKEL_START, ZIEL_DUNKEL_RUHE, clampf((_ziel_seit - 0.6) / 1.2, 0.0, 1.0))
	var dc := Color(0.03, 0.01, 0.09, dunkel)
	_zeichner.draw_rect(Rect2(0.0, 0.0, g.x, maxf(0.0, loch.position.y)), dc)
	_zeichner.draw_rect(Rect2(0.0, loch.end.y, g.x, maxf(0.0, g.y - loch.end.y)), dc)
	_zeichner.draw_rect(Rect2(0.0, loch.position.y, maxf(0.0, loch.position.x), loch.size.y), dc)
	_zeichner.draw_rect(Rect2(loch.end.x, loch.position.y, maxf(0.0, g.x - loch.end.x), loch.size.y), dc)
	# 2) Leitung vom Funkfenster zum Ziel (läuft beim Erscheinen aus dem Fenster heraus)
	_zeichne_leitung(loch, ein)
	# 3) Zielklammern fliegen ein und rasten ein, danach atmen sie leicht
	var atmen := 1.5 * sin(_zeit * 4.0) * t
	var k := r.grow(6.0 + 42.0 * (1.0 - ein) + atmen)
	var lang := clampf(minf(k.size.x, k.size.y) * 0.32, 8.0, 18.0)
	var a := 0.35 + 0.65 * ein
	for ecke: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := k.get_center() + k.size * 0.5 * ecke
		var winkel := PackedVector2Array([p + Vector2(0.0, -ecke.y * lang), p, p + Vector2(-ecke.x * lang, 0.0)])
		_zeichner.draw_polyline(winkel, Color(HOLO, 0.4 * a), 7.0)
		_zeichner.draw_polyline(winkel, Color(HOLO_TEXT, a), 2.0)
		_zeichner.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(Color.WHITE, a))


## Leiterbahn von der nächsten Kante des Funkfensters zum Ziel – waagerecht/senkrecht mit einem Knick, ein
## Lichtpunkt läuft darauf zum Ziel. `anteil` (0..1) = wie weit sie schon gezeichnet ist.
func _zeichne_leitung(loch: Rect2, anteil: float) -> void:
	var kasten := Rect2(_box.position, _box.size)
	if kasten.size == Vector2.ZERO or kasten.grow(4.0).intersects(loch):
		return
	var nach_oben := loch.get_center().y < kasten.get_center().y
	var sx := clampf(loch.get_center().x, kasten.position.x + 28.0, kasten.end.x - 28.0)
	var start := Vector2(sx, kasten.position.y - 2.0 if nach_oben else kasten.end.y + 2.0)
	var ende := Vector2(loch.get_center().x, loch.end.y if nach_oben else loch.position.y)
	var weg := PackedVector2Array([start])
	if absf(ende.x - start.x) > 1.0:
		var my := roundf(lerpf(start.y, ende.y, 0.5))
		weg.append(Vector2(start.x, my))
		weg.append(Vector2(ende.x, my))
	weg.append(ende)
	var laenge := 0.0
	for i in range(1, weg.size()):
		laenge += weg[i].distance_to(weg[i - 1])
	if laenge < 4.0:
		return
	var sichtbar := _teilweg(weg, laenge * anteil)
	if sichtbar.size() >= 2:
		_zeichner.draw_polyline(sichtbar, Color(0.02, 0.0, 0.06, 0.55), 5.0)
		_zeichner.draw_polyline(sichtbar, Color(HOLO_HELL, 0.75), 2.0)
	# Anschlussknoten am Fenster
	_zeichner.draw_arc(start, 4.0, 0.0, TAU, 14, Color(HOLO_TEXT, 0.95), 1.5)
	_zeichner.draw_rect(Rect2(start - Vector2(1, 1), Vector2(2, 2)), Color.WHITE)
	if anteil < 1.0:
		return
	# Lichtpunkt läuft zum Ziel
	var s := fposmod(_zeit * 240.0, laenge + 80.0)
	if s <= laenge:
		var pkt := _teilweg(weg, s)
		var q := pkt[pkt.size() - 1]
		_zeichner.draw_circle(q, 6.0, Color(HOLO, 0.35))
		_zeichner.draw_circle(q, 2.5, HOLO_TEXT)


## Anfang eines Linienzugs bis zur Länge `bis`.
func _teilweg(weg: PackedVector2Array, bis: float) -> PackedVector2Array:
	var aus := PackedVector2Array([weg[0]])
	var rest := bis
	for i in range(1, weg.size()):
		var d := weg[i].distance_to(weg[i - 1])
		if rest >= d:
			aus.append(weg[i])
			rest -= d
		else:
			aus.append(weg[i - 1].lerp(weg[i], rest / maxf(d, 0.001)))
			break
	return aus


func _zeichne_lichter() -> void:
	var spricht := _gezeigt < _text.text.length()
	var f := _bild.size.x / 96.0
	for l: Array in LICHTER:
		var staerke := (0.35 + 0.65 * absf(sin(_zeit * 11.0 + float(l[0])))) if spricht else 0.25
		var c: Color = l[3]
		_lichter.draw_circle(Vector2(float(l[0]), float(l[1])) * f, float(l[2]) * f * 1.6, Color(c, 0.22 * staerke))
		_lichter.draw_circle(Vector2(float(l[0]), float(l[1])) * f, float(l[2]) * f * 0.8, Color(c, 0.55 * staerke))


# ------------------------------------------------------------------ Hilfen für die Schritte

func _feld(z: Vector2i, r: float = 0.5) -> Rect2:
	var m: Vector2 = spiel.welt_zu_bild(spiel.karte.mitte(z))   # HD-2D: über die 3D-Kamera
	var h := r * Werte.ZELLE
	return Rect2(m - Vector2(h, h), Vector2(h, h) * 2.0)


## Knöpfe oben rechts (18.11.): 0 = Schadensliste [Tab], 1 = Formationen [H], 2 = Übersicht [I].
func _oben(i: int) -> Rect2:
	var hud = spiel.get("_hud")
	if hud == null or i >= (hud._oben_rechts as Array).size():
		return Rect2()
	var b: Control = hud._oben_rechts[i]
	return b.get_global_rect() if b.is_visible_in_tree() else Rect2()


## Die Turmformen über der Bauleiste (nur sichtbar, solange das Turm-Werkzeug gewählt ist).
func _formen_rect() -> Rect2:
	var hud = spiel.get("_hud")
	if hud == null or hud._formen == null or not (hud._formen as Control).is_visible_in_tree():
		return _knopf_von(Karte.TURM)
	return (hud._formen as Control).get_global_rect()


func _knopf_von(typ: int) -> Rect2:
	var b: Button = spiel._knoepfe.get(typ)
	return b.get_global_rect() if b != null else Rect2()


func _anzahl_waelle() -> int:
	var n := 0
	for z: Vector2i in spiel.karte.feld:
		if spiel.karte.feld[z] == Karte.WALL:
			n += 1
	return n


func _hat_ausbau(typ: int) -> bool:
	return spiel.karte.ausbau.values().has(typ)


func _erster_ausbau(typ: int) -> Vector2i:
	for z: Vector2i in spiel.karte.ausbau:
		if spiel.karte.ausbau[z] == typ:
			return z
	return Karte.KEINE


func _erste_fabrik() -> Vector2i:
	for z: Vector2i in spiel.fabriken:
		if str(spiel.fabriken[z].get("typ", "")) != "pilot":
			return z
	return Karte.KEINE


func _anzahl_fabriken() -> int:
	var n := 0
	for z: Vector2i in spiel.fabriken:
		if str(spiel.fabriken[z].get("typ", "")) != "pilot":
			n += 1
	return n


func _zweite_fabrik() -> Vector2i:
	var erste := _erste_fabrik()
	for z: Vector2i in spiel.fabriken:
		if z != erste and str(spiel.fabriken[z].get("typ", "")) != "pilot":
			return z
	return Karte.KEINE


## Baut eine Fabrik etwas anderes als Technogunner?
func _gemischt() -> bool:
	for z: Vector2i in spiel.fabriken:
		if not str(spiel.fabriken[z].get("typ", "")) in ["technogunner", "pilot"]:
			return true
	return false


## Steht eine Fabrik auf Stufe 1 oder höher?
func _ausgebaut() -> bool:
	for z: Vector2i in spiel.fabriken:
		if int(spiel.fabriken[z].get("stufe", 0)) >= 1:
			return true
	return false


func _blanker_wall() -> Vector2i:
	for z: Vector2i in spiel.karte.feld:
		if spiel.karte.feld[z] == Karte.WALL and not spiel.karte.ausbau.has(z):
			return z
	return Karte.KEINE


## Ein noch offenes Turmmenü schließen (Schritt „stufe1“: dort soll die Fabrik ausgebaut werden).
func _turmmenue_zu() -> void:
	if _menue_offen(true):
		(spiel._fabrikmenue as Fabrikmenue).schliesse()


func _menue_offen(turm: bool = false) -> bool:
	var m: Fabrikmenue = spiel._fabrikmenue
	if not m.visible:
		return false
	return (spiel.karte.ausbau.get(m.zelle, Karte.FREI) == Karte.TURM) == turm


## Ein Wegfeld der Gegner etwa in Kartenmitte (für Erdwälle und den Turm).
func _wegfeld() -> Vector2i:
	if _merk.has("weg"):
		return _merk["weg"]
	var bestes := Vector2i(10, 4)
	var beste := 999
	for z: Vector2i in spiel.karte.pfad:
		if z.x < Werte.ZONE_SPALTEN + 2 or spiel.karte.checkpoints.has(z):
			continue
		var d := absi(z.x - 10)
		if d < beste:
			beste = d
			bestes = z
	_merk["weg"] = bestes
	return bestes


## Freies Feld zwei Felder neben dem Gegnerweg, nahe der Kartenmitte: dort steht die erste Fabrik gut.
func _fabrikplatz() -> Vector2i:
	if _merk.has("fabrik"):
		return _merk["fabrik"]
	var weg: Array = spiel.karte.pfad
	var bestes := Vector2i(10, 7)
	var beste := INF
	for y in Werte.ZEILEN:
		for x in range(Werte.ZONE_SPALTEN + 4, Werte.SPALTEN - 2):
			var z := Vector2i(x, y)
			if spiel.bau_hindernis(z, Karte.FABRIK) != "":
				continue
			var nah := 99
			for w: Vector2i in weg:
				nah = mini(nah, maxi(absi(w.x - z.x), absi(w.y - z.y)))
			if nah != 2:
				continue
			var wert := absf(x - 11.0) + 0.3 * absf(y - 5.0)
			if wert < beste:
				beste = wert
				bestes = z
	_merk["fabrik"] = bestes
	return bestes


# ------------------------------------------------------------------ Die Schritte

func _baue_schritte() -> Array:
	var p: Node = spiel
	_gefuehrt = true   # nur das Normal-Tutorial (BrakkTutorial hat seine eigenen Schritte)
	return [
		# --- Spielprinzip
		{"id": "prinzip", "thema": "Spielprinzip", "text": "So läuft es: Links liegt die Zone der Myriaden, geschützt von ihrem Schild. Von dort ziehen ihre Trupps zu deiner Basis rechts. Jeder Gegner, der sie erreicht, kostet dich ein Leben – du hast 15.",
			"ziel": func(): return _feld(p.karte.basis, 0.6)},
		{"id": "weg", "text": "Die gepunktete Linie zeigt den Weg der nächsten Welle: immer der kürzeste, und immer erst über Checkpoint 1, dann über Checkpoint 2. Wie dieser Weg verläuft, bestimmst gleich du.",
			"ziel": func(): return _feld(p.karte.checkpoints[0], 0.6)},
		{"id": "runden", "text": "20 Runden musst du halten. In Runde 20 drehst du den Spieß um: Dann greifen deine Truppen das HQ der Myriaden an, während deren Wellen ohne Ende weiterlaufen.",
			},
		# --- Fabrik und Truppen
		{"id": "fabrik_waehlen", "thema": "Fabriken und Truppen", "text": "Deine Truppen kommen aus Fabriken – Türme allein reichen hier nicht. Ich stelle dir für jede Übung Budget hin. Wähle unten die Fabrik.",
			"hinweis": "Taste 1 · oder Klick unten auf „Fabrik“",
			"ziel": func(): return _knopf_von(Karte.FABRIK),
			"werkzeuge": [Karte.FABRIK], "budget": func(): return p.kosten(Karte.FABRIK),
			"fertig": func(): return p.werkzeug == Karte.FABRIK or not p.fabriken.is_empty()},
		{"id": "fabrik_setzen", "text": "Setz sie auf das markierte Feld, nah am Weg der Gegner. Fabriken versperren auch den Weg – die Gegner gehen außen herum.",
			"hinweis": "Linksklick aufs Feld · Rechtsklick bricht ab",
			"ziel": func(): return _feld(_fabrikplatz()) if p.werkzeug == Karte.FABRIK else _knopf_von(Karte.FABRIK),
			"werkzeuge": [Karte.FABRIK], "budget": func(): return p.kosten(Karte.FABRIK),
			"haelt": func(): return _anzahl_fabriken() >= 1, "rueck": "Ohne Fabrik geht es nicht – bau wieder eine.",
			"fertig": func(): return _anzahl_fabriken() >= 1},
		{"id": "fabrik_menue", "text": "Eine Fabrik hält 2 Truppen und ersetzt Gefallene laufend. Klick sie an – dort wählst du, was sie baut.",
			"hinweis": "Linksklick auf deine Fabrik",
			"ziel": func(): return _feld(_erste_fabrik()) if _erste_fabrik() != Karte.KEINE else Rect2(),
			"fertig": func(): return _menue_offen()},
		{"id": "truppen", "text": "Drei Truppen: Technogunner (robust, schnell), Scharfschütze (große Reichweite, langsamer Schuss) und Plasmawerfer (Flächenschaden auf kurze Distanz). Solange die Fabrik nicht ausgebaut ist, kannst du jederzeit umstellen.",
			"ziel": func(): return (p._fabrikmenue as Control).get_global_rect() if _menue_offen() else Rect2()},
		{"id": "fabrik2", "text": "Eine Fabrik allein hält nicht lange. Bau eine zweite – jede weitere kostet 25 % mehr als die vorige, der Preis steht unten am Knopf.",
			"hinweis": "Taste 1 · Fabrik, dann aufs markierte Feld",
			"ziel": func(): return _feld(_fabrikplatz()) if p.werkzeug == Karte.FABRIK else _knopf_von(Karte.FABRIK),
			"werkzeuge": [Karte.FABRIK], "budget": func(): return p.kosten(Karte.FABRIK),
			"haelt": func(): return _anzahl_fabriken() >= 2, "rueck": "Du brauchst wieder zwei Fabriken.",
			"fertig": func(): return _anzahl_fabriken() >= 2},
		{"id": "scharf", "text": "Mischen lohnt sich: Klick die neue Fabrik an und stell sie auf Scharfschütze. Er trifft von weit hinten – am besten später aus einer Stellung.",
			"hinweis": "Linksklick auf die neue Fabrik · „Scharfschütze“",
			"ziel": func(): return (p._fabrikmenue as Control).get_global_rect() if _menue_offen() else (_feld(_zweite_fabrik()) if _zweite_fabrik() != Karte.KEINE else Rect2()),
			"haelt": func(): return _gemischt(), "rueck": "Keine Fabrik baut mehr Scharfschützen.",
			"fertig": func(): return _gemischt()},
		# --- Erste Welle
		{"id": "welle1", "thema": "Die erste Welle", "text": "Bereit. Starte jetzt die erste Welle. Deine Truppen laufen den Gegnern selbst entgegen und kämpfen, sobald sie sie sehen.",
			"hinweis": "Leertaste · oder Klick auf „Start“",
			"ziel": func(): return (p._btn_start as Control).get_global_rect(),
			"fertig": func(): return p.phase == KAMPF, "welle": true},
		{"id": "tempo", "text": "Mit [F] schaltest du das Tempo auf ×2 oder ×3. Oben links stehen Leben und Budget, während der Welle daneben deine Beute. Am Rundenende kommen Beute, Zinsen und %d fest dazu – die genauen Regeln stehen in der Übersicht [I].",
			"werte": func(): return [Werte.wellen_bonus(maxi(1, p.welle))],
			"hinweis": "Taste F · Tempo",
			"fertig": func(): return p.phase == BAU and p.welle >= 2},
		# --- Erdwälle und Stellungen
		{"id": "waelle", "thema": "Erdwälle und Stellungen", "text": "Jetzt formst du das Gelände: Erdwälle lenken den Weg. Je länger der Weg, desto länger stehen die Gegner unter Beschuss. Jede Runde bekommst du 5 Erdwälle gratis – was du nicht setzt, verfällt. Setz 3 auf oder neben die Linie.",
			"hinweis": func(): return tr("Taste 2 · Erdwall – Erdwälle: %d / 3") % clampi(_anzahl_waelle() - _w0, 0, 3),
			"ziel": func(): return _feld(_wegfeld(), 1.5) if p.werkzeug == Karte.WALL else _knopf_von(Karte.WALL),
			"start": func():
				if _w0 < 0:
					_w0 = _anzahl_waelle(),   # nur beim ersten Mal: ein Rücksprung zählt vom selben Stand
			"werkzeuge": [Karte.WALL],
			"budget": func(): return maxi(0, _w0 + 3 - _anzahl_waelle() - p.freie_waelle) * Werte.kosten_wall(),
			"haelt": func(): return _anzahl_waelle() >= _w0 + 3, "rueck": "Es fehlen Erdwälle.",
			"fertig": func(): return _anzahl_waelle() >= _w0 + 3},
		{"id": "linie", "text": "Sieh auf die Linie: Der Weg hat sich geändert. Sperrst du ihn ganz zu, reißen die Gegner den Wall ein, der ihnen im Weg steht – also lieber lange Umwege bauen als Mauern.",
			},
		{"id": "stellung", "text": "Auf einem Erdwall baust du eine Stellung. Eine Truppe steigt hinauf, sieht über Wälle hinweg und hat mehr Reichweite. Eine Stellung je Runde ist gratis und lässt sich ansparen. Bau eine auf einen deiner Erdwälle.",
			"hinweis": "Taste 3 · Stellung, dann Klick auf einen Erdwall",
			"ziel": func(): return (_feld(_blanker_wall()) if _blanker_wall() != Karte.KEINE else Rect2()) if p.werkzeug == Karte.STELLUNG else _knopf_von(Karte.STELLUNG),
			"werkzeuge": [Karte.STELLUNG], "budget": func(): return p.kosten(Karte.STELLUNG),
			"haelt": func(): return _hat_ausbau(Karte.STELLUNG), "rueck": "Die Stellung ist weg.",
			"fertig": func(): return _hat_ausbau(Karte.STELLUNG)},
		{"id": "welle2", "text": "Stellungen werden automatisch besetzt und aufgefüllt, wenn dort jemand fällt – aber nur, wenn der Weg dorthin frei ist. Du kannst sie sogar während einer Welle bauen. Starte Welle 2.",
			"hinweis": "Leertaste · Start",
			"ziel": func(): return (p._btn_start as Control).get_global_rect(),
			"fertig": func(): return p.phase == KAMPF, "welle": true},
		{"id": "sicht", "text": "Klick während der Welle auf eine Truppe: Dann siehst du ihre Reichweite – und dunkel, wohin sie nicht schießen kann, weil Wälle die Sicht versperren.",
			"hinweis": "Linksklick auf eine Truppe",
			"fertig": func(): return p.phase == BAU and p.welle >= 3},
		# --- Formtürme
		# Die Turmformen zeigt das Turm-Werkzeug [4], nicht die Formationen [H].
		{"id": "turm_waehlen", "thema": "Türme", "text": "Türme entstehen aus der Form deiner Erdwälle. Welche Form welchen Turm trägt, siehst du, sobald du das Turm-Werkzeug wählst. Drück 4.",
			"hinweis": "Taste 4 · Turm",
			"ziel": func(): return _knopf_von(Karte.TURM),
			"werkzeuge": [Karte.TURM],
			"fertig": func(): return p.werkzeug == Karte.TURM},
		{"id": "formen", "werkzeuge": [Karte.TURM], "text": "T-Stück = Geschütz, Kreuzung = Funkturm, lange Ecke = Frost, Klammer = Lanze, Treppe = Heilturm. Klickst du eine Form an, hängt sie als Vorlage an der Maus. Alle Erdwälle der Form sind Stützen: Fällt einer, schweigt der Turm. Leg das Werkzeug mit Rechtsklick wieder ab.",
			"hinweis": "Rechtsklick · Werkzeug ablegen",
			"ziel": func(): return _formen_rect(),
			"fertig": func(): return p.werkzeug == Karte.FREI},
		{"id": "h_auf", "text": "Ganze Aufstellungen für die Karte – Serpentinen, Zahnreihen, Kernwerke – zeigt dir die Formationen-Karte oben rechts. Öffne sie.",
			"hinweis": "Taste H · Formationen",
			"ziel": func(): return _oben(1),
			"fertig": func(): return p._nachschlag.visible},
		{"id": "h_zu", "text": "Links wählst du eine Formation, rechts siehst du sie auf deiner Karte – mit Stärken und Schwächen. Schließ sie wieder mit H.",
			"hinweis": "Taste H · schließen",
			"fertig": func(): return not p._nachschlag.visible},
		{"id": "turm", "text": "Bau einen Turm: Setz Erdwälle zu einem T – ein Wall mit drei Nachbarn – und dann den Turm auf den mittleren. Komische Wallformen sind hier ausdrücklich erwünscht.",
			"hinweis": "Taste 2 · Erdwälle, dann Taste 4 · Turm auf den Wall in der Mitte",
			"ziel": func(): return _feld(_wegfeld(), 1.5),
			"werkzeuge": [Karte.WALL, Karte.TURM],
			"budget": func(): return Werte.KOSTEN_TURM + maxi(0, 4 - p.freie_waelle) * Werte.kosten_wall(),   # T aus bis zu 4 neuen Erdwällen
			"haelt": func(): return _hat_ausbau(Karte.TURM), "rueck": "Der Turm ist weg.",
			"fertig": func(): return _hat_ausbau(Karte.TURM)},
		{"id": "turm_menue", "text": "Klick deinen Turm an. Dort siehst du seine Werte über die ganze Partie und baust ihn aus: auf Stufe 2 und 3 wählst du je eine von drei Fähigkeiten.",
			"hinweis": "Linksklick auf den Turm",
			"ziel": func(): return _feld(_erster_ausbau(Karte.TURM)) if _hat_ausbau(Karte.TURM) else Rect2(),
			"fertig": func(): return _menue_offen(true)},
		# --- Upgrades
		{"id": "stufe1", "thema": "Upgrades", "text": "Auch Fabriken wachsen: Stufe 1 legt sie auf eine Truppe fest und gibt eine dritte. Auf Stufe 2 wählst du eine von vier Karten – etwa Lafette nur in Stellungen oder Feuerleitung zusammen mit einem Turm. Stufe 3 bringt eine Fähigkeit oder Besatzung in einem Turm. Bau deine Fabrik auf Stufe 1 aus.",
			"hinweis": "Fabrik anklicken · Knopf „Stufe 1“",
			"ziel": func(): return (p._fabrikmenue as Control).get_global_rect() if _menue_offen() else (_feld(_erste_fabrik()) if _erste_fabrik() != Karte.KEINE else Rect2()),
			"aufwerten": "fabrik", "budget": func(): return Werte.kosten_stufen()[0],
			"start": _turmmenue_zu,   # offenes Turmmenü aus dem Schritt davor zu
			"haelt": func(): return _ausgebaut(), "rueck": "Die ausgebaute Fabrik ist weg.",
			"fertig": func(): return _ausgebaut()},
		{"id": "zielwahl", "text": "Im Fabrikmenü stellst du auch die Zielwahl ein: Erste, Letzte oder Stärkste. Und zieh mit der Maus von der Fabrik auf eine Stellung, um sie fest für diese Fabrik zu reservieren."},
		# --- Weitere Bauwerke
		{"id": "tor", "thema": "Weitere Bauwerke", "text": "Weitere Bauwerke: Das Tor [6] lässt nur deine Truppen durch die Mauer. Die Panzerung [7] schützt einen Erdwall vor der ersten Sprengung – die Myriaden haben Sprenger.",
			"ziel": func(): return _knopf_von(Karte.TOR)},
		{"id": "batterie", "text": "Die Batterie [5] feuert weit und über Wälle auf Gruppen – aber nur, wenn ihre drei Piloten an Bord sind. Die kommen aus der angebauten Pilotenfabrik. Ihr Menü hat eigene Stufen, bis hin zu einem Energieschild auf dem Weg.",
			"ziel": func(): return _knopf_von(Karte.BATTERIE)},
		{"id": "brakk", "text": "Und dann ist da Kommandant Brakk [8]: einmal pro Partie. Klick ihn an oder drück [C], dann klick dorthin, wo er stehen soll, oder halt die Maustaste gedrückt und führ ihn. Er steigt bis Stufe 10 auf: ab 3 Ladeschuss [Q] und Lichtsäule [E], ab 5 seine Aura, ab 7 die Klonmaschine [R]. Q und E laden nur in der Welle nach, spar sie dir für den harten Trupp auf. Auf den Stufen dazwischen wählst du Helden-Karten.",
			"ziel": func(): return _knopf_von(Karte.KOMMANDANT)},
		# --- Checkpoints und Gegner
		{"id": "checkpoints", "thema": "Checkpoints und Gegner", "text": "Ab Runde %d nehmen die Gegner die Checkpoints ein, wenn sie dort stehen bleiben. Ein verlorener Checkpoint ist gefährlich: Die nächste Welle startet dort. Eine deiner Truppen geht ihn zurückholen, sobald es ruhig ist.",
			"werte": func(): return [Werte.CHECKPOINTS_AB_WELLE],
			"ziel": func(): return _feld(p.karte.checkpoints[1], 0.6)},
		# Die Übersicht hält das Spiel an, solange sie offen ist (19.11.) – dann läuft auch die Abfrage hier
		# nicht und sah die offene Übersicht nie: Der Schritt hing. Jetzt meldet das Signal visibility_changed (kommt auch
		# in der Pause) das Öffnen und Schließen; erledigt ist der Schritt nach einmal auf und wieder zu.
		{"id": "uebersicht", "text": "Oben steht immer, was als Nächstes kommt. Bevor eine neue Gegnerart oder eine Myriaden-Elite auftaucht, kündige ich sie an. Alles über Gegner, Truppen und Bauten steht in der Übersicht: Öffne sie, schau dich um und schließ sie wieder.",
			"hinweis": func(): return tr("Übersicht schließen: Esc, I oder Rechtsklick") if bool(_merk.get("lexikon_auf", false)) else tr("Taste I · Übersicht öffnen"),
			"ziel": func(): return _oben(2),
			"start": func(): _lexikon_beobachten(),
			"fertig": func(): return bool(_merk.get("lexikon_auf", false)) and bool(_merk.get("lexikon_zu", false)) and not p._lexikon.visible},
		{"id": "schadensliste", "text": "Drück [Tab] oder den Knopf oben rechts: Die Schadensliste zeigt, welche Fabrik, welcher Turm und welche Batterie wie viel geleistet hat. Nochmal [Tab] schließt sie. Ein Klick auf einen Turm oder eine Batterie zeigt ihre Werte über die ganze Partie.",
			"ziel": func(): return _oben(0)},
		# --- Abschluss
		{"id": "abschluss", "thema": "Abschluss", "text": "Das war's. Abreißen geht mit Rechtsklick – was du in derselben Bauphase gebaut hast, gibt es voll zurück. Den Rest lernst du im Gefecht. Viel Erfolg, Kommandant. Sonde 7 Ende."},
	]
