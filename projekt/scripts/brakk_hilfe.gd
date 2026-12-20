class_name BrakkHilfe
extends CanvasLayer
## Hilfe-Fenster des Brakk-Modus – eine Holo-Tafel mit Kapiteln (Steuerung, Bewegung, Bauen,
## Ringe, Fähigkeiten, Fabriken und Ringfeld, Befehl 24). Sonde 7 tippt die Texte Buchstabe für Buchstabe
## (`visible_characters`); „Alles erklären“ spielt die Kapitel nacheinander ab. Jederzeit schließbar.
##  - Am Lichtterminal: Reiter „Ringe | Hilfe“ ([H]); im Übungsgelände öffnet [F] gleich die Hilfe.
##  - Im Pausenmenü: Eintrag „Steuerung“ (`pause_eintraege`).
##  - In der Übersicht [I]: Karte „Steuerung“ (`lexikon_karte`).
##  - Nur im Übungsgelände unten: die Spielplatz-Schalter, „Held“ (Brakk / Sonde 7 / Irrtürmer / Paul wechseln) und
##    „Einsatz starten“ (brakk_tutorial.gd).
## Solange das Fenster offen ist, steht das Spiel – Lesen kostet keine Bauzeit und kein Leben.
## Gezeichnet im UI-Raster (640×360, zweifach wie hud.gd); nur der Text ist ein Label in echter Auflösung.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const GROESSE := Vector2(568, 306)
const LINKS := 132.0                     # Breite der Kapitelliste
const FUSS := 44.0                       # Höhe des Streifens unten im Übungsgelände
const TIPPEN := 55.0                     # Zeichen je Sekunde (wie tutorial.gd)
const LESEN := 2.5                       # „Alles erklären“: so lange steht ein fertiger Text …
const LESEN_JE_ZEICHEN := 0.012          # … und je Zeichen etwas länger
const SONDE := "res://assets/sprites/tutorial/sonde7.png"   # neues Porträt (im 48er-Feld genau halb = das 48er-Porträt)

var spiel: Node
var ego: EgoModus
var am_terminal := false                 # vom Lichtterminal aus geöffnet: Reiter „Ringe“
var kapitel := 0
var alles := false                       # „Alles erklären“ läuft
var _liste: Array = []
var _pause_vorher := false
var _zeit := 0.0
var _zu := -1.0                          # Sekunden seit dem Schließen (-1 = offen)
var _gezeigt := 0.0
var _fertig_seit := 0.0
var _flaeche: Control
var _text: Label
var _knoepfe: Array = []                 # [Rect2 (UI-Raster), Callable]
var _o := Vector2.ZERO                   # linke obere Ecke der Tafel
var _sonde: Texture2D


# ------------------------------------------------------------------ Öffnen und Schließen

static func oeffne(p: Node, vom_terminal: bool = false, welches: int = 0) -> void:
	var e: EgoModus = p.ego
	if e == null or (e.hilfe != null and is_instance_valid(e.hilfe)):
		return
	var h := BrakkHilfe.new()
	h.spiel = p
	h.ego = e
	h.am_terminal = vom_terminal
	h.kapitel = welches
	e.hilfe = h
	e.add_child(h)


func _ready() -> void:
	layer = 101                          # über dem Pausenmenü (100)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_vorher = get_tree().paused
	get_tree().paused = true
	ego._feuer = false
	ego._lanze = -1.0
	_liste = kapitel_liste(ego.kit == null, ego.touch != null, ego.anfuehrer())
	if _uebung() != null:
		_liste.append(uebung_kapitel())
	_sonde = load(SONDE)
	_flaeche = Control.new()
	_flaeche.scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	_flaeche.mouse_filter = Control.MOUSE_FILTER_STOP
	_flaeche.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flaeche.draw.connect(_male)
	_flaeche.gui_input.connect(_klick)
	add_child(_flaeche)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_override("font", Stil.schrift_fuer(1))   # 1 liegt nie im Raster: die geglättete Fassung (wie tutorial.gd)
	_text.add_theme_font_size_override("font_size", 19)
	_text.add_theme_color_override("font_color", Stil.HOLO_TEXT)
	add_child(_text)
	_waehle(kapitel, false)
	Ton.spiele(spiel, "reiter" if am_terminal else "ui-fenster-auf", 0.0, 0.0, "ui-klick")


func schliessen() -> void:
	if _zu >= 0.0:
		return
	_zu = 0.0
	TafelKlick.zu()
	_text.visible = false
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ego.hilfe = null
	get_tree().paused = _pause_vorher or spiel._hud.pausiert()
	if OS.has_feature("web") and not get_tree().paused:
		ego.fange_maus()                 # Klick oder Taste eben war die Nutzergeste
	Ton.spiele(spiel, "ui-fenster-zu", 0.0, 0.0, "ui-klick")


func _zu_den_ringen() -> void:
	Ton.spiele(spiel, "reiter")
	schliessen()
	ego.ringwerk._terminal_auf()


func _einsatz() -> void:
	var t: BrakkTutorial = _uebung()
	schliessen()
	t.einsatz_starten()


## Nur im Übungsgelände: was es hier gibt (am Handy ohne Tastennamen: Pult über den goldenen Knopf).
static func uebung_kapitel() -> Dictionary:
	if Touch.ohne_maus():
		return {"name": Sprache.t("Übungsgelände"), "titel": Sprache.t("HANGAR"), "tasten": [],
			"text": Sprache.t("Drei Bereiche, jeder mit eigenem Bogen, Boden und Licht.\n\nSchießstand (cyan): Attrappen auf vier Bahnen klappen hoch, fahren und ducken sich. Am Pult eine Taste anschauen und den goldenen Knopf antippen: Leicht, Normal oder Schwer wählen, dann Start – nach 3-2-1 laufen 30 Sekunden. Ferne, kleine und schnelle Ziele zählen mehr, Treffer in Folge erhöhen den Multiplikator. Geiseln (violett-cyan, „Nicht schießen“) kosten Punkte. Danach steht das Ergebnis am Pult. Ohne Start darfst du frei schießen.\n\nParkour (gelb): zwei Mauern und eine Kistenreihe. Wer den Startbogen verlässt, startet die Uhr („Los!“), das Ziel zeigt Zeit und Bestzeit. Umgedreht oder abgestürzt: am Startbogen neu beginnen.\n\nGefecht (rot): Start am Pult schickt echte Gegner durchs Hangartor.")}
	return {"name": Sprache.t("Übungsgelände"), "titel": Sprache.t("HANGAR"), "tasten": [],
		"text": Sprache.t("Drei Bereiche, jeder mit eigenem Bogen, Boden und Licht.\n\nSchießstand (cyan): Attrappen auf vier Bahnen klappen hoch, fahren und ducken sich. Am Pult eine Taste anschauen und [F] drücken: Leicht, Normal oder Schwer wählen, dann Start – nach 3-2-1 laufen 30 Sekunden. Ferne, kleine und schnelle Ziele zählen mehr, Treffer in Folge erhöhen den Multiplikator. Geiseln (violett-cyan, „Nicht schießen“) kosten Punkte. Danach steht das Ergebnis am Pult. Ohne Start darfst du frei schießen.\n\nParkour (gelb): zwei Mauern und eine Kistenreihe. Wer den Startbogen verlässt, startet die Uhr („Los!“), das Ziel zeigt Zeit und Bestzeit. Umgedreht oder abgestürzt: am Startbogen neu beginnen.\n\nGefecht (rot): Start am Pult schickt echte Gegner durchs Hangartor.\n\n[Enter] schickt jederzeit eine Probewelle.")}


## Das laufende Übungsgelände – sonst null (dann fehlen Schalter und „Einsatz starten“).
func _uebung() -> BrakkTutorial:
	return spiel.tutorial as BrakkTutorial if spiel.tutorial is BrakkTutorial else null


## Held wechseln – die Kapitel folgen (Brakks Fähigkeiten nur bei Brakk).
func _held(af: String) -> void:
	ego.wechsle_anfuehrer(af, true)
	_liste = kapitel_liste(ego.kit == null, ego.touch != null, ego.anfuehrer())
	if _uebung() != null:
		_liste.append(uebung_kapitel())
	_waehle(mini(kapitel, _liste.size() - 1), false)


# ------------------------------------------------------------------ Kapitel

func _waehle(i: int, klang: bool = true) -> void:
	kapitel = posmod(i, _liste.size())
	_text.text = str(_liste[kapitel]["text"])
	_text.visible_characters = 0
	_gezeigt = 0.0
	_fertig_seit = 0.0
	if klang:
		Ton.spiele(spiel, "reiter", 0.0, 0.0, "ui-klick")


func _alles_erklaeren() -> void:
	alles = not alles
	if alles:
		_waehle(0, false)
		Ton.spiele(spiel, "funkspruch")


func text_fertig() -> bool:
	return _gezeigt >= _text.text.length()


func _process(delta: float) -> void:
	var echt := delta / maxf(Engine.time_scale, 0.01)
	_zeit += echt
	if _zu >= 0.0:
		_zu += echt
		if _zu >= UiBewegung.ZU:
			queue_free()
			return
	elif not text_fertig():
		_gezeigt += TIPPEN * echt
		var vorher := _text.visible_characters
		_text.visible_characters = mini(int(_gezeigt), _text.text.length())
		Ton.tippe(self, _text.text, vorher, _text.visible_characters)
	elif alles:
		_fertig_seit += echt
		if _fertig_seit >= LESEN + LESEN_JE_ZEICHEN * _text.text.length():
			if kapitel >= _liste.size() - 1:
				alles = false
			else:
				_waehle(kapitel + 1, false)
	_lege()
	_flaeche.queue_redraw()


func _lege() -> void:
	var g := _flaeche.get_viewport_rect().size
	_flaeche.size = g / Stil.UI_SKALA
	_o = ((_flaeche.size - GROESSE) / 2.0).round()
	var f := UiBewegung.zu(_zu) if _zu >= 0.0 else UiBewegung.auf(_zeit)
	_flaeche.modulate.a = f
	_text.modulate.a = f
	_o.y += roundf(6.0 * (1.0 - f))
	var oben := 62.0 + _zeilen_hoehe()
	_text.position = (_o + Vector2(LINKS + 24.0, oben)) * Stil.UI_SKALA
	_text.size = Vector2(GROESSE.x - LINKS - 40.0, GROESSE.y - oben - 10.0 - (FUSS if _uebung() != null else 0.0)) * Stil.UI_SKALA


func _zeilen_hoehe() -> float:
	return ceilf((_liste[kapitel]["tasten"] as Array).size() / 2.0) * 17.0


# ------------------------------------------------------------------ Eingabe

func _klick(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if not (event is InputEventMouseButton) or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p := (event as InputEventMouseButton).position
	for k: Array in _knoepfe:
		if (k[0] as Rect2).has_point(p):
			Ton.klick(spiel)
			(k[1] as Callable).call()
			return
	if Rect2(_o, GROESSE).has_point(p):
		_gezeigt = _text.text.length()   # Text sofort ganz zeigen
		_text.visible_characters = -1


func _input(event: InputEvent) -> void:
	if _zu >= 0.0 or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	get_viewport().set_input_as_handled()   # solange das Fenster offen ist, gehören die Tasten ihm
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ESCAPE:
			if not OS.has_feature("web"):   # dort zählt Esc nicht als Nutzergeste (wie beim Lichtterminal)
				schliessen()
		KEY_F, KEY_H:
			schliessen()
		KEY_DOWN, KEY_S:
			alles = false
			_waehle(kapitel + 1)
		KEY_UP, KEY_W:
			alles = false
			_waehle(kapitel - 1)
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if not text_fertig():
				_gezeigt = _text.text.length()
				_text.visible_characters = -1
			else:
				_waehle(kapitel + 1)


# ------------------------------------------------------------------ Zeichnen

func _titel(p: Vector2, t: String, gr: int, farbe: Color) -> float:
	Stil.holo = true
	var w := Stil.schreibe(_flaeche, p, t, gr, farbe)
	Stil.holo = false
	return w


func _knopf(r: Rect2, t: String, farbe: Color, tun: Callable, an: bool = false) -> void:
	var drueber := r.has_point(_flaeche.get_local_mouse_position())
	Stil.holo_feld(_flaeche, r, an or drueber, farbe if an or drueber else Stil.HOLO)
	Stil.holo = true
	Stil.schreibe_mittig(_flaeche, r.get_center(), t, Stil.KLEIN, Color.WHITE if an or drueber else Stil.HOLO_TEXT)
	Stil.holo = false
	_knoepfe.append([r, tun])


func _schalter(r: Rect2, t: String, an: bool, tun: Callable) -> void:
	var drueber := r.has_point(_flaeche.get_local_mouse_position())
	Stil.holo_feld(_flaeche, r, an or drueber)
	var k := Rect2(r.position + Vector2(6, (r.size.y - 8.0) / 2.0), Vector2(18, 8))
	_flaeche.draw_rect(k, Color(0.04, 0.02, 0.1, 0.8))
	_flaeche.draw_rect(k, Color(Stil.LEUCHT if an else Stil.HOLO_HELL, 0.9 if an else 0.5), false, 1.0)
	_flaeche.draw_rect(Rect2(k.position + Vector2(10 if an else 2, 2), Vector2(6, 4)), Stil.LEUCHT if an else Stil.TEXT_BLASS)
	Stil.schreibe(_flaeche, Vector2(k.end.x + 6.0, r.get_center().y), t, Stil.NORMAL, Color.WHITE if an else Stil.HOLO_TEXT)
	Stil.schreibe(_flaeche, Vector2(r.end.x - 24.0, r.get_center().y), tr("an") if an else tr("aus"), Stil.NORMAL, Stil.LEUCHT if an else Stil.TEXT_BLASS)
	_knoepfe.append([r, tun])


## Tastenkappe mit linker Mitte `p`; gibt ihre Breite zurück.
func _taste(p: Vector2, t: String) -> float:
	var w := maxf(13.0, roundf(Stil.breite(t, Stil.NORMAL)) + 7.0)
	var r := Rect2(p.x, p.y - 6.0, w, 12.0)
	_flaeche.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.45))
	Stil.platte(_flaeche, r, 2.0, Color("1b1233"), Stil.LEUCHT)
	Stil.schreibe_mittig(_flaeche, r.get_center(), t, Stil.NORMAL, Color.WHITE)
	return w


func _male() -> void:
	var ci := _flaeche
	_knoepfe.clear()
	var r := Rect2(_o, GROESSE)
	ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color(0.02, 0.01, 0.05, 0.55))
	ci.draw_colored_polygon(Stil.holo_umriss(r, 12.0), Color(0.04, 0.02, 0.1, 0.93))   # dichter – Hinweise darunter schienen durch den Text
	Stil.holo_tafel(ci, r, 1.0, _zeit, false)
	# Kopf: Titel, Reiter, Schließen
	_titel(_o + Vector2(18, 17), tr("LICHTTERMINAL") if am_terminal else tr("HILFE"), Stil.GROSS, Stil.HOLO_HELL)
	if am_terminal:
		_knopf(Rect2(_o + Vector2(LINKS + 24.0, 9), Vector2(64, 16)), tr("Ringe"), Stil.HOLO, _zu_den_ringen)
		var h := Rect2(_o + Vector2(LINKS + 94.0, 9), Vector2(64, 16))
		_knopf(h, tr("Hilfe"), Stil.LEUCHT, func() -> void: pass, true)
		Stil.holo_doppelkante(ci, h, Stil.LEUCHT)
	_knopf(Rect2(_o + Vector2(GROESSE.x - 92.0, 9), Vector2(80, 16)), tr("Schließen") + ("" if ego.touch != null else " [F]"), Stil.HOLO, schliessen)
	ci.draw_rect(Rect2(_o + Vector2(14, 31), Vector2(GROESSE.x - 28.0, 1)), Color(Stil.HOLO_HELL, 0.3))
	# links: Kapitel
	var y := _o.y + 40.0
	for i in _liste.size():
		var z := Rect2(_o.x + 12.0, y, LINKS, 19.0)
		var an := i == kapitel
		var drueber := z.has_point(ci.get_local_mouse_position())
		if an or drueber:
			Stil.holo_feld(ci, z, an)
		if an:
			ci.draw_rect(Rect2(z.position + Vector2(0, 5), Vector2(2, 9)), Stil.LEUCHT)
		_titel(z.position + Vector2(9, 9.5), str(_liste[i]["name"]), Stil.NORMAL, Color.WHITE if an else Color(Stil.HOLO_TEXT, 0.95 if drueber else 0.7))
		_knoepfe.append([z, func() -> void:
			alles = false
			_waehle(i)])
		y += 21.0
	_knopf(Rect2(_o.x + 12.0, y + 6.0, LINKS, 18.0), tr("Erklärung anhalten") if alles else tr("Alles erklären"), Stil.LEUCHT, _alles_erklaeren, alles)
	# rechts: Kapitel mit Tasten, der Text ist das Label
	var x := _o.x + LINKS + 24.0
	ci.draw_rect(Rect2(x - 7.0, _o.y + 38.0, 1.0, GROESSE.y - 50.0 - (FUSS if _uebung() != null else 0.0)), Color(Stil.HOLO_HELL, 0.2))
	var d: Dictionary = _liste[kapitel]
	_titel(Vector2(x, _o.y + 46.0), str(d["titel"]), Stil.GROSS, Stil.LEUCHT)
	if alles:
		var t := "%d / %d" % [kapitel + 1, _liste.size()]
		Stil.schreibe(ci, Vector2(_o.x + GROESSE.x - 18.0 - Stil.breite(t, Stil.NORMAL), _o.y + 46.0), t, Stil.NORMAL, Stil.TEXT_BLASS)
	var spalte := (GROESSE.x - LINKS - 40.0) / 2.0
	var tasten: Array = d["tasten"]
	for i in tasten.size():
		var p := Vector2(x + (i % 2) * spalte, _o.y + 66.0 + (i / 2) * 17.0)
		for k: String in tasten[i][0]:
			p.x += _taste(p, k) + 2.0
		Stil.schreibe(ci, Vector2(p.x + 4.0, p.y), str(tasten[i][1]), Stil.NORMAL, Stil.TEXT)
	# Sonde 7 unten links spricht, solange der Text läuft
	var sb := Rect2(_o + Vector2(18, GROESSE.y - 60.0 - (FUSS if _uebung() != null else 0.0)), Vector2(48, 48))
	if sb.position.y > y + 28.0:
		ci.draw_texture_rect(_sonde, sb, false, Color(0.8, 0.95, 1.15, 0.9 if fmod(_zeit, 3.2) < 3.05 else 0.6))
		for l: Array in Tutorial.LICHTER:
			var stark := (0.35 + 0.65 * absf(sin(_zeit * 11.0 + float(l[0])))) if not text_fertig() else 0.25
			ci.draw_circle(sb.position + Vector2(float(l[0]), float(l[1])) / 2.0, float(l[2]) * 0.6, Color(l[3], 0.5 * stark))
		_titel(sb.position + Vector2(54, 24), "SONDE 7", Stil.NORMAL, Color(Stil.HOLO_TEXT, 0.8))   # sprache: fest (Eigenname)
	_male_spielplatz()


## Nur im Übungsgelände: Schalter und „Einsatz starten“.
func _male_spielplatz() -> void:
	var t := _uebung()
	if t == null:
		return
	var y := _o.y + GROESSE.y - FUSS
	_flaeche.draw_rect(Rect2(_o.x + 14.0, y, GROESSE.x - 28.0, 1), Color(Stil.HOLO_HELL, 0.3))
	_titel(Vector2(_o.x + 18.0, y + 10.0), tr("ÜBUNGSGELÄNDE"), Stil.KLEIN, Color(Stil.HOLO_HELL, 0.8))
	# Held wählen – zum Üben mit jedem Helden, ohne Freischaltsperre (Ringe und Stufe bleiben)
	Stil.schreibe(_flaeche, Vector2(_o.x + 150.0, y + 10.0), tr("Held:"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))
	var hx := _o.x + 178.0
	for af: String in HELDEN:
		var an := ego.anfuehrer() == af
		_knopf(Rect2(hx, y + 3.0, 62, 13), Anfuehrer.name(af), Stil.LEUCHT, _held.bind(af), an)
		hx += 66.0
	_schalter(Rect2(_o.x + 14.0, y + 18.0, 176, 18), tr("Abklingzeiten −80 %"), t.schnell, t.schalte_schnell)
	_schalter(Rect2(_o.x + 196.0, y + 18.0, 176, 18), tr("Alle Stufen frei"), t.alle_stufen, t.schalte_stufen)
	_knopf(Rect2(_o.x + GROESSE.x - 148.0, y + 18.0, 134, 18), tr("Einsatz starten"), Stil.GOLD, _einsatz, true)


# ------------------------------------------------------------------ Inhalt

## Helden, zwischen denen das Übungsgelände wechselt (Knöpfe unten).
const HELDEN := ["brakk", "sonde7", "irrtuermer", "paul"]

## Pauls Kapitel am Handy (statt TEXT_TOUCH; Schlüssel = Name des Kapitels).
const TEXT_TOUCH_PAUL := {
	"Steuerung": "Paul wirft Goldmünzen zum Fadenkreuz. Treffer bringen Jetons.\n\nSteine und Plasma kündigen sich mit einem Kreis am Boden an: ausweichen. Fällst du, stehst du nach 10 Sekunden an der Basis wieder auf.",
	"Zaubern": "Ein bis drei Elemente füllen die Slots: eins ist ein kleiner, zwei ein mittlerer, drei ein großer Zauber. Der Zauber-Knopf öffnet das Zielen: die Vorschau zeigt, wo der Zauber wirkt. „Setzen“ zaubert dort, „Weglegen“ bricht ab – ohne Abklingzeit.",
}

## Am Handy gibt es keine Tasten und Klicks: eigene Fassung der Kapitel, die davon reden (Schlüssel = Name des Kapitels).
const TEXT_TOUCH := {
	"Steuerung": "Liegt das Fadenkreuz auf einem Gegner, schießt Brakk von selbst. Zielen musst du.\n\nSteine und Plasma kündigen sich mit einem Kreis am Boden an: ausweichen. Fällst du, stehst du nach 10 Sekunden an der Basis wieder auf – in Befehl 24 nicht.",
	"Bewegung": "Während der Rolle gehen Schüsse durch dich hindurch, und der erste Schuss danach ist verstärkt.\n\nSchau eine Mauer an und tippe „Treppe“: Eine Lichttreppe führt hinauf. Oben spannt sie eine Brücke zur nächsten Mauer oder führt hinunter. Der Doppelsprung von der Mauer schlägt mit einer Druckwelle ein.\n\nDer Anker bleibt an Mauern und Boden hängen, ein zweites Tippen zieht dich heran.",
	"Fähigkeiten": "Strahl: ein starker Schuss durch alles in einer Linie.\nSäule: schlägt am Ziel ein – ideal gegen Gruppen.\nKlon: wer durch die Maschine geht, wird einmal geklont, auch Gegner. Sie lädt sich über deine Kills.\nZeitlupe: alles um dich wird langsam, nur du nicht.\n\nErfahrung aus Kills und Wellen hebt Brakks Stufe. Jede bringt Schaden und Leben, viele eine neue Fähigkeit.",
	"Fabriken": "Im Brakk-Modus stellst du Fabriken nicht im Menü ein. Welche Truppe sie bauen, bestimmen deine Ringe, und jede weitere Fabrik kostet nur 10 % mehr.\n\nDas Ringfeld des aktiven Rings ist 2 × 2 Felder groß. Jede Fabrik darin baut die Truppe dieses Rings auf seiner Stufe. Stufe 1 spezialisiert sie, Stufe 2 bringt ein Wertepaket, Stufe 3 die Fähigkeit des Rings. Im Kampf liegen die Felder fest.",
}


## Die Kapitel: {"name" (Liste), "titel", "tasten": [[[Kappen], Text], …], "text"}. `brakk`: mit seinen Fähigkeiten
## (Irrtürmer und Sonde 7 haben eigene – die stehen in der Übersicht). `touch`: ohne Tastennamen.
## `af` = Held (Sonde 7 / Irrtürmer bekommen ihr eigenes Kapitel „Steuerung“ statt Brakks Pistolen).
static func kapitel_liste(brakk: bool, touch: bool, af: String = "brakk") -> Array:
	var ab := BrakkFortschritt.AB
	var ab_stufe := func(was: String, s: String) -> String: return Sprache.t(s) + " · " + Sprache.t("ab St. %d", "erfahrung") % int(ab[was])
	var aus: Array = [
		{"name": Sprache.t("Steuerung"), "titel": Sprache.t("STEUERUNG"),
			"tasten": ([[["links"], Sprache.t("laufen")], [["rechts"], Sprache.t("wischen: zielen")], [["tippen"], Sprache.t("Fähigkeit auslösen")],
				[["halten"], Sprache.t("und ziehen: Fähigkeit zielen")], [["Rand"], Sprache.t("bauen, ausbauen, Ringe")]] if touch else
				[[["W", "A", "S", "D"], Sprache.t("laufen")], [["Maus"], Sprache.t("umsehen, zielen")], [["Klick"], Sprache.t("schießen")], [["Leer"], Sprache.t("springen")],
				[["E"], Sprache.t("Lichttreppe, oben Lichtbrücke")], [["1–7"], Sprache.t("bauen")], [["F"], Sprache.t("ausbauen, Lichtterminal")], [["Rad"], Sprache.t("aktiver Ring")],
				[["Enter"], Sprache.t("Welle jetzt starten")], [["I"], Sprache.t("Übersicht")], [["Tab"], Sprache.t("Schaden je Quelle")], [["Alt"], Sprache.t("Maus frei")]]),
			"text": Sprache.t("Die Pistolen feuern im Wechsel und werden heiß. Überhitzt eine, ist sie kurz gesperrt. Kurze Salven halten dich im Feuer.\n\nSteine und Plasma kündigen sich mit einem Kreis am Boden an: ausweichen. Fällst du, stehst du nach 10 Sekunden an der Basis wieder auf – in Befehl 24 nicht.")},
	]
	if af == "sonde7" and not touch:   # Steuerung von Sonde 7
		aus[0]["tasten"] = [[["W", "A", "S", "D"], Sprache.t("laufen")], [["Maus"], Sprache.t("umsehen, zielen")], [["Klick"], Sprache.t("MP (Magazin 40)")], [["RMB"], Sprache.t("halten: Laser")],
			[["Leer"], Sprache.t("halten: schweben")], [["Shift"], Sprache.t("Schub (mit Schild: Stoß)")], [["Q"], Sprache.t("Teleport")], [["E"], Sprache.t("Schild")],
			[["V", "X", "R"], Sprache.t("Schrot, Schildpistole, Luftschlag")], [["Rad"], Sprache.t("aktiver Ring")], [["F"], Sprache.t("ausbauen, Lichtterminal")], [["Enter"], Sprache.t("Welle jetzt starten")]]
		aus[0]["text"] = Sprache.t("Die MP hat 40 Schuss; leer lädt sie von selbst nach. Der Laser bleibt an seinem Ziel und wird heiß. In der Luft sehen dich nur Fernkämpfer – der Akku lädt am Boden.\n\nDie Ringe sitzen in deiner Rüstung: Beim Wechsel mit dem Mausrad zeigt der Handschuh den aktiven Ring als Hologramm.")
	elif af == "irrtuermer" and not touch:   # Steuerung des Irrtürmers
		aus[0]["tasten"] = [[["W", "A", "S", "D"], Sprache.t("laufen")], [["Maus"], Sprache.t("umsehen, zielen")], [["Klick"], Sprache.t("Fingerpistole")], [["RMB"], Sprache.t("halten: hacken")],
			[["Leer"], Sprache.t("springen")], [["Shift"], Sprache.t("Rolle")], [["Q"], Sprache.t("Überladen")], [["E"], Sprache.t("Lichttreppe")],
			[["X"], Sprache.t("PliPlop: Hierher!")], [["V"], Sprache.t("Holotor")], [["R"], Sprache.t("Cockpit")], [["Rad"], Sprache.t("Ring des Helden")]]
		aus[0]["text"] = Sprache.t("Linksklick schießt Dreischuss-Salven, die zweimal von Mauern abprallen. Rechtsklick auf einen Turm, eine Batterie oder den PliPlop hält ihn im Hack – er schießt dann für dich; ohne Ziel lädt Rechtsklick den Fingerstrahl.\n\nDer PliPlop folgt dir und trägt seinen eigenen Ring. Beim Ringwechsel hebt sich deine linke Hand: das Armband zeigt deine Ringe, darüber der aktive als Hologramm.")
	elif af == "paul":
		aus[0]["tasten"] = [[["W", "A", "S", "D"], Sprache.t("laufen")], [["Maus"], Sprache.t("umsehen, zielen")], [["Klick"], Sprache.t("Münzwurf")], [["RMB"], Sprache.t("halten: Dash")],
			[["Q", "X", "V"], Sprache.t("Elemente in die Slots")], [["R"], Sprache.t("Zauber zielen")], [["Shift"], Sprache.t("Blink")], [["Leer"], Sprache.t("springen, in der Luft Münzsprung")],
			[["E"], Sprache.t("Lichttreppe")], [["F9"], Sprache.t("Schulter oder Ego")], [["Rad"], Sprache.t("aktiver Ring")], [["Enter"], Sprache.t("Welle jetzt starten")]]
		aus[0]["text"] = Sprache.t("Linksklick wirft im Takt eine Goldmünze zum Fadenkreuz; gehalten wirft Paul weiter. Je ein paar Treffer und jeder Kill bringen Jetons.\n\nPaul spielst du von hinten. [F9] schaltet zur Ego-Sicht und zurück – das merkt sich das Spiel für jeden Helden.")
		aus.append_array(_paul_kapitel())
	if brakk:
		aus.append({"name": Sprache.t("Bewegung"), "titel": Sprache.t("BEWEGUNG"),
			"tasten": [[["Leer"], Sprache.t("Sprung")], [["2× Leer"], ab_stufe.call("doppelsprung", "Doppelsprung")], [["Shift"], ab_stufe.call("tumble", "Rolle")],
				[["E"], Sprache.t("Lichttreppe")], [["Q"], ab_stufe.call("anker", "Lichtanker")]],
			"text": Sprache.t("Während der Rolle gehen Schüsse durch dich hindurch, und der erste Schuss danach ist verstärkt.\n\nSchau eine Mauer an und drück [E]: Eine Lichttreppe führt hinauf. Oben spannt [E] eine Brücke zur nächsten Mauer oder eine Treppe hinunter. Der Doppelsprung von der Mauer schlägt mit einer Druckwelle ein.\n\nDer Lichtanker bleibt an Mauern und Boden hängen. Ein zweites [Q] zieht dich heran, [Leer] lässt dich am Seil schwingen.")})
	aus.append({"name": Sprache.t("Bauen"), "titel": Sprache.t("BAUEN"),
		"tasten": [[["1–7"], Sprache.t("Bauwerk wählen")], [["Klick"], Sprache.t("setzen, Rechtsklick legt weg")], [["F"], Sprache.t("Gebäude im Blick ausbauen")],
			[["Z"], Sprache.t("letztes Bauwerk zurück")], [["Entf"], Sprache.t("halten: abbauen")]],
		"text": Sprache.t("Du baust, wohin du schaust, bis 5 Felder weit und nur zwischen den Wellen. Jede Runde gibt es 3 Erdwälle und eine Stellung gratis.\n\nErdwälle lenken den Weg der Myriaden; die gepunktete Linie zeigt ihn. Lange Umwege halten sie länger unter Beschuss. Eine Stellung auf dem Wall gibt einer Truppe freies Schussfeld.")})
	aus.append({"name": Sprache.t("Ringe"), "titel": Sprache.t("RINGE"),
		"tasten": [[["F"], Sprache.t("an der Basis: Lichtterminal")], [["Rad"], Sprache.t("aktiven Ring wählen")]],
		"text": Sprache.t("Ringe kaufst du am Lichtterminal der Basis und baust sie dort bis Stufe 3 aus. Je mehr Stufen du hast, desto mehr Finger sind frei: einer zu Beginn, fünf ab Stufe 9.\n\nAlle getragenen Ringe wirken zugleich auf deine Pistolen: Durchschlag, Brand, Sprünge, Markierung. Der aktive Ring leuchtet an der linken Hand und bestimmt, was Lichtsäule und Zeitlupe tun.\n\nRinge wirken zusammen: zwei derselben Familie stärken sich, drei geben eine Signatur, bestimmte Paare eine eigene Wirkung. Alles in der Übersicht [I], Karte „Ringsynergien“.")})
	if brakk:
		aus.append({"name": Sprache.t("Fähigkeiten"), "titel": Sprache.t("FÄHIGKEITEN"),
			"tasten": [[["Q"], ab_stufe.call("anker", "Lichtanker")], [["RMB"], ab_stufe.call("lanze", "Ladestrahl")], [["X"], ab_stufe.call("saeule", "Lichtsäule")],
				[["R"], ab_stufe.call("ulti", "Klonmaschine")], [["V"], ab_stufe.call("zeitlupe", "Zeitlupe")], [["E"], Sprache.t("Lichttreppe")]],
			"text": Sprache.t("Ladestrahl: Rechtsklick halten lädt, loslassen feuert durch alles in einer Linie.\nLichtsäule: [X] zielt, Linksklick lässt sie einschlagen – ideal gegen Gruppen.\nKlonmaschine: wer hindurchgeht, wird einmal geklont, auch Gegner. Sie lädt sich über deine Kills.\nZeitlupe: alles um dich wird langsam, nur du nicht.\n\nErfahrung aus Kills und Wellen hebt Brakks Stufe. Jede bringt Schaden und Leben, viele eine neue Fähigkeit.")})
	aus.append({"name": Sprache.t("Fabriken"), "titel": Sprache.t("FABRIKEN UND RINGFELD"),
		"tasten": [[["1"], Sprache.t("Fabrik bauen")], [["C"], Sprache.t("Ringfeld des aktiven Rings")]],
		"text": Sprache.t("Im Brakk-Modus stellst du Fabriken nicht im Menü ein. Welche Truppe sie bauen, bestimmen deine Ringe, und jede weitere Fabrik kostet nur 10 % mehr.\n\n[C] zielt das Ringfeld, Linksklick setzt es: ein Feld von 2 × 2. Jede Fabrik darin baut die Truppe dieses Rings auf seiner Stufe. Stufe 1 spezialisiert sie, Stufe 2 bringt ein Wertepaket, Stufe 3 die Fähigkeit des Rings. Im Kampf liegen die Felder fest.")})
	if brakk:
		aus.append({"name": Sprache.t("Befehl 24"), "titel": Sprache.t("BEFEHL 24"),
			"tasten": [[["F"], Sprache.t("sabotieren, Lichtterminal")], [["C"], Sprache.t("Sprengladung")], [["E"], Sprache.t("halten: Benannte ausschalten")]],
			"text": Sprache.t("Der Technoclan wendet sich gegen dich, und du bist allein: keine Bauten, keine Truppen, kein Wiederaufstehen.\n\nLauf zum Myriaden-HQ im Westen. Dort stehen ein Lichtterminal, Med-Kits und eine Sprengladung. Halte dich in Deckung, leg Fabriken und Türme lahm und übersteh die Zeit. Wer dich besiegt, steigt auf und erinnert sich.") + "\n\n" + "\n".join(PackedStringArray(sabotage_zeilen())) + "\n\n" + Sprache.t("Fällt die Front, baut Sonde 7 sie neu: Ringe am Boden zeigen, wo etwas landet. Zuflucht gibt es danach nur noch in der Mitte. Der Heilturm am Myriaden-HQ heilt stärker, wenn weit und breit kein Technoclan steht.")})
	if touch:
		var texte: Dictionary = TEXT_TOUCH_PAUL if af == "paul" else TEXT_TOUCH
		for k: Dictionary in aus:
			if k != aus[0]:
				k["tasten"] = []
			for schluessel: String in texte:   # k["name"] ist schon übersetzt: mit dem übersetzten Schlüssel vergleichen
				if str(k["name"]) == Sprache.t(schluessel):
					k["text"] = Sprache.t(str(texte[schluessel]))
	for k: Dictionary in aus:   # Tastenkappen in der gewählten Sprache („Leer“ → „Space“)
		for z: Array in k["tasten"]:
			z[0] = (z[0] as Array).map(func(s: String) -> String: return Sprache.t(s, "taste"))
	return aus


## Pauls eigene Kapitel: Zaubern, Spielautomat, Jetons, Blink und Silhouette, Dash und Kontakt.
static func _paul_kapitel() -> Array:
	var ab: Dictionary = BrakkFortschritt.ab_tabelle("paul")
	var paul_ab := func(was: String, s: String) -> String: return Sprache.t(s) + " · " + Sprache.t("ab St. %d", "erfahrung") % int(ab[was])
	return [
		{"name": Sprache.t("Zaubern"), "titel": Sprache.t("ELEMENTE UND ZAUBERN"),
			"tasten": [[["Q"], Sprache.t("Element Geld")], [["X"], paul_ab.call("elem_x", "Element Chaos")], [["V"], paul_ab.call("elem_v", "Element Zauber")],
				[["R"], Sprache.t("Zauber zielen")], [["Klick"], Sprache.t("zaubern (oder R)")], [["RMB"], Sprache.t("abbrechen (oder Esc)")]],
			"text": Sprache.t("[Q], [X] und [V] legen Elemente in bis zu drei Slots; ein viertes verdrängt das älteste. [R] wirkt, was darin liegt: ein Element ist ein kleiner Zauber, zwei ein mittlerer, drei ein großer. Danach sind die Slots leer. Jede Größe hat ihre eigene Abklingzeit.\n\n[R] öffnet das Zielen: Erst jetzt zeigt die Vorschau am Boden, wo der Zauber wirkt. Linksklick zaubert dort, Rechtsklick bricht ab – ohne Abklingzeit. Beim Zielen darfst du die Slots noch ändern.")},
		{"name": Sprache.t("Spielautomat"), "titel": Sprache.t("SPIELAUTOMAT"),
			"tasten": [[["R"], Sprache.t("zaubern dreht die Walzen")]],
			"text": Sprache.t("Bei jedem Zauber drehen über Paul drei Walzen. Zeigen alle ein Element des Zaubers, ist es ein Jackpot: Der Zauber kommt noch einmal (Multicast ×2, ab Stufe %d ×3, ab Stufe %d ×4). Zwei Treffer sind ein Kleiner Gewinn: stärker und Jetons.") % [int(ab["automat"]), int(ab["paulslot"])]},
		{"name": Sprache.t("Jetons"), "titel": Sprache.t("JETONS"),
			"tasten": [[["Klick"], Sprache.t("Münztreffer bringen Jetons")], [["F"], Sprache.t("am Automaten: Trank ziehen")]],
			"text": Sprache.t("Jetons stehen unten links, ohne Obergrenze. Münztreffer, Kills, Goldregen und gepfändete Gegner füllen sie auf. Zauber kosten nichts.\n\nNeben dem Lichtterminal steht der Gacha-Automat: In der Bauphase öffnet [F] seine Tafel. Je mehr Jetons du einwirfst, desto stärker der Trank (Stufe I–IV); er wirkt bis zum Ende der nächsten Welle.\n\nFällst du, sind %d %% der Jetons weg, jedes Leben der Basis kostet %d %%.") % [roundi(float(Werte.PAUL_EGO["jetons"]["tod"]) * 100.0), roundi(float(Werte.PAUL_EGO["jetons"]["leben"]) * 100.0)]},
		{"name": Sprache.t("Silhouette"), "titel": Sprache.t("BLINK UND SILHOUETTE"),
			"tasten": [[["Shift"], paul_ab.call("blink", "Blink")]],
			"text": Sprache.t("Blink springt drei Felder weit und lässt eine goldene Silhouette zurück; der Doppelgänger [V] setzt eine ans Ziel. Bis zu drei stehen zugleich und werfen deine Münzen mit.\n\nRelais: Zielst du einen Flächenzauber auf sie, springt er von ihr aus weiter.\nEcho: Goldregen, Bannkreis und Schmiergeld wirken an ihr noch einmal schwächer.\nBand: Wer die Linie zwischen dir und ihr kreuzt, nimmt Schaden.")},
		{"name": Sprache.t("Dash"), "titel": Sprache.t("DASH UND KONTAKT"),
			"tasten": [[["RMB"], paul_ab.call("dash", "Dash (halten)")]],
			"text": Sprache.t("Rechtsklick halten lädt den Dash, loslassen schießt Paul vor – unverwundbar, wer auf der Linie steht, nimmt Schaden.\n\nKontakt: Dashst du durch die Glücksbombe, fliegt sie weiter. Blinkst du hindurch, erscheint eine Kopie an der neuen Silhouette.")},
	]


# ------------------------------------------------------------------ Anschlüsse

## Pausenmenü (hud.gd _hauptseite): im Brakk-Modus kommt nach „Einstellungen“ der Eintrag „Steuerung“ dazu.
static func pause_eintraege(p: Node, eintraege: Array) -> Array:
	if p.brakk_modus and p.ego != null:
		eintraege.insert(eintraege.size() - 1, [TranslationServer.translate("Steuerung"), func() -> void: oeffne(p)])
	return eintraege


## Ablauf einer Sabotage in Befehl 24 in drei Zeilen (Hilfe und Lexikon).
static func sabotage_zeilen() -> Array:
	return [Sprache.t("Sabotage: %d s an der Rückseite einer Fabrik bleiben, dann brennt ihr Zünder %d s.") % [int(Order24.STANDARD["sabotage_halten"]), int(Order24.STANDARD["sabotage_zuender"])],
		Sprache.t("Ein Pilot läuft los und will ihn löschen. Stopp ihn."),
		Sprache.t("Dann fliegt die Fabrik in die Luft, mit Stellungen und Turm.")]


## Übersicht [I] → Brakk-Modus → Brakk: Karte „Steuerung“ (nur Anzeige, aus denselben Kapiteln).
static func lexikon_karte() -> Dictionary:
	var touch := Touch.noetig()
	var abschnitte: Array = []
	for k: Dictionary in kapitel_liste(true, touch):
		if str(k["titel"]) == TranslationServer.translate("BEFEHL 24") and not Profil.rogue_frei():
			continue
		var zeilen: Array = []
		for z: Array in k["tasten"]:
			zeilen.append("[%s] %s" % ["][".join(PackedStringArray(z[0] as Array)), str(z[1])])
		if not zeilen.is_empty():
			abschnitte.append([k["name"], Stil.LEUCHT, zeilen])
		if str(k["titel"]) == TranslationServer.translate("BEFEHL 24"):
			abschnitte.append([TranslationServer.translate("Sabotage"), Stil.GOLD, sabotage_zeilen()])
	return {"name": TranslationServer.translate("Steuerung"), "unter": TranslationServer.translate("alle Tasten"), "marke": TranslationServer.translate("Hilfe"),
		"marke_farbe": Stil.LEUCHT, "bild": {"glyphe": "steuerung"}, "werte": [], "abschnitte": abschnitte}
