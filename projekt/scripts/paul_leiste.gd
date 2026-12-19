class_name PaulLeiste
extends Control
## Pauls Bauten über der Konsole (im Raster des HUD, 640×360, doppelt skaliert).
##  Wahl     [8] mit Figur in der Bauphase: fünf Kärtchen wie die Turmformen bei [4] – Bild der aktuellen Bau-Stufe,
##           Name, Preis; „steht“ ausgegraut, zu teuer blass. Klick wählt den Bau, die Leiste verschwindet (das Feld
##           bleibt frei sichtbar). Liegt Glitzer-Staub bereit, steht er als sechstes Kärtchen dabei.
##  Wirkung  Ist ein Inkassobüro oder eine Mautstelle angeklickt: Name und Stufe, eine Zeile Wirkung, die Bilanz der
##           Runde und der Abriss-Hinweis. Nur zum Lesen, Klicks gehen durch.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const SCHRITT := 59.0        # Kärtchen 56 breit, 3 Abstand (wie die Turmformen)
const KARTE_H := 57.0
const WIRKUNG_B := 268.0

var paul: PaulModus
var hud: Node
var _unter := -1
var _modus := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	gui_input.connect(_eingabe)
	mouse_exited.connect(func() -> void: _unter = -1)


## Kärtchen der Wahl: die fünf Bauten, dazu Glitzer-Staub, solange welcher bereitliegt.
func arten() -> Array:
	var l: Array = Werte.PAUL_LADEN.keys().filter(func(a: String) -> bool: return (a != "agentur" or Werte.PAUL_AGENTUR_AN) and (a != "boerse" or Werte.PAUL_BOERSE_AN))
	if paul.glitzer_frei > 0:
		l.append("glitzer")
	return l


func _process(_d: float) -> void:
	_modus = paul.leiste_modus()
	var oben: float = hud.ueber_konsole()
	visible = _modus != "" and oben > 0.0 and not paul.spiel.verdeckt()
	if not visible:
		_unter = -1
		return
	if _modus == "wahl":
		size = Vector2(arten().size() * SCHRITT - 3.0 + 10.0, KARTE_H + 25.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
	else:
		var zl := paul.wirkung_zeilen(paul.gewaehlt)
		var breit := WIRKUNG_B   # so breit wie die längste Zeile (Englisch ist oft länger)
		for i in zl.size():
			breit = maxf(breit, Stil.breite(str(zl[i]), Stil.NORMAL if i == 0 else Stil.KLEIN) + 20.0)
		size = Vector2(minf(breit, 620.0), 14.0 + 11.0 * zl.size())
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_unter = -1
	position = Vector2(roundf((640.0 - size.x) / 2.0), oben - size.y)
	queue_redraw()


func _draw() -> void:
	if _modus == "wahl":
		_male_wahl()
	elif _modus == "wirkung":
		_male_wirkung()


func _male_wahl() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	Stil.holo_insel(self, Rect2(Vector2.ZERO, size), t)
	Stil.schreibe_mittig(self, Vector2(size.x / 2.0, 10.0), tr("Pauls Bauten · Klick = wählen, dann aufs Feld"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.8))
	var l := arten()
	for i in l.size():
		var art := str(l[i])
		var r := Rect2(Vector2(5.0 + i * SCHRITT, 20.0), Vector2(56, KARTE_H))
		var drueber := i == _unter
		if art == "glitzer":
			_male_glitzer(r, drueber)
			continue
		var w: Dictionary = Werte.PAUL_LADEN[art]
		var steht := paul.bauten.values().has(art)
		var kann := not steht and int(paul.spiel.budget) >= int(w["preis"])
		var an := drueber and not steht
		Stil.holo_feld(self, r, an or art == paul.platzieren, Stil.HOLO, Color(Stil.GOLD, 0.9) if an else Color(0, 0, 0, 0))
		var tex := paul.bau_bild(art)
		var deck := 0.35 if steht else (0.55 if not kann else 1.0)
		if tex != null:
			draw_texture_rect(tex, Rect2(r.position + Vector2(10, 1), Vector2(36, 36)), false, Color(1, 1, 1, deck))
		var name_ := paul.bau_name(art)
		var farbe := Stil.TEXT_BLASS if steht or not kann else (Stil.GOLD if an else Color.WHITE)
		Stil.titel(self, Vector2(r.get_center().x - Stil.titel_breite(name_, Stil.KLEIN) / 2.0, r.end.y - 16.0), name_, Stil.KLEIN, farbe)
		var unten := tr("steht") if steht else str(int(w["preis"]))
		Stil.schreibe_mittig(self, Vector2(r.get_center().x, r.end.y - 7.0), unten, Stil.KLEIN, Stil.TEXT_BLASS if steht else (Stil.GOLD if kann else Stil.WARN))
	if _unter >= 0 and _unter < l.size():
		_male_tipp(str(l[_unter]))


func _male_glitzer(r: Rect2, drueber: bool) -> void:
	Stil.holo_feld(self, r, drueber or paul.platzieren == "glitzer", Stil.HOLO, Color(Stil.GOLD, 0.9) if drueber else Color(0, 0, 0, 0))
	var m := r.position + Vector2(28, 19)
	var t := Time.get_ticks_msec() / 1000.0
	for i in 5:   # funkelnde Sterne
		var p := m + Vector2(cos(i * 1.3 + 0.4), sin(i * 2.1)) * (4.0 + 6.0 * float(i % 3))
		var g := 1.0 + float(i % 2) + (1.0 if fposmod(t * 1.7 + i * 0.37, 1.0) < 0.25 else 0.0)
		draw_rect(Rect2(p - Vector2(g, 0.5), Vector2(g * 2.0 + 1.0, 1.0)), Stil.GOLD)
		draw_rect(Rect2(p - Vector2(0.5, g), Vector2(1.0, g * 2.0 + 1.0)), Stil.GOLD)
	var name_ := tr("Glitzer-Staub")
	Stil.titel(self, Vector2(r.get_center().x - Stil.titel_breite(name_, Stil.KLEIN) / 2.0, r.end.y - 16.0), name_, Stil.KLEIN, Stil.GOLD if drueber else Color.WHITE)
	Stil.schreibe_mittig(self, Vector2(r.get_center().x, r.end.y - 7.0), "×%d" % paul.glitzer_frei, Stil.KLEIN, Stil.LEUCHT)


## Tipp über dem Kärtchen: Name, ein Satz Wirkung, die Bau-Stufe.
func _male_tipp(art: String) -> void:
	var titel := ""
	var text := ""
	if art == "glitzer":
		titel = tr("Glitzer-Staub")
		text = tr("Ein Erdwall glitzert: was darauf steht, macht +%d %% Schaden.") % roundi((Werte.PAUL_GLITZER - 1.0) * 100.0)
	else:
		titel = paul.bau_name(art)
		text = PaulLeiste.erster_satz(tr(str(Werte.PAUL_LADEN[art]["text"])))
		text += "\n" + tr("Bau-Stufe %d von 3 – Klick auf den Bau: ausbauen") % paul.bau_stufe(art)
	var g := Stil.absatz_groesse(text, 200.0, Stil.KLEIN)
	var gr := Vector2(ceilf(maxf(g.x, Stil.titel_breite(titel, Stil.NORMAL))) + 18.0, ceilf(g.y) + 22.0)
	var mx := 5.0 + _unter * SCHRITT + 28.0
	var r := Rect2(Vector2(roundf(clampf(mx - gr.x / 2.0, 4.0 - position.x, 636.0 - gr.x - position.x)), -gr.y - 8.0), gr)
	draw_rect(Rect2(mx, r.end.y, 1.0, -r.end.y), Color(Stil.HOLO_HELL, 0.8))   # Leitung zur Leiste
	Stil.holo_insel(self, r, Time.get_ticks_msec() / 1000.0)
	Stil.titel(self, r.position + Vector2(9, 10), titel, Stil.NORMAL, Stil.GOLD)
	Stil.absatz(self, r.position + Vector2(9, 16), text, 200.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.85))


func _male_wirkung() -> void:
	var zeilen := paul.wirkung_zeilen(paul.gewaehlt)
	Stil.holo_insel(self, Rect2(Vector2.ZERO, size), Time.get_ticks_msec() / 1000.0, 1.0, Stil.HOLO)
	for i in zeilen.size():
		var y := 10.0 + 11.0 * i
		if i == 0:
			Stil.titel(self, Vector2(9, y), str(zeilen[i]), Stil.NORMAL, Stil.GOLD)
		else:
			Stil.schreibe(self, Vector2(9, y), str(zeilen[i]), Stil.KLEIN, Stil.TEXT_BLASS if i == zeilen.size() - 1 and paul.spiel.phase == PaulModus.BAU else Stil.HOLO_TEXT)


## Erster Satz eines Texts (bis zum ersten Punkt mit Leerzeichen danach).
static func erster_satz(text: String) -> String:
	var i := text.find(". ")
	return text if i < 0 else text.substr(0, i + 1)


func _eingabe(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if _modus != "wahl":
		return
	if event is InputEventMouseMotion:
		var u := int(floorf(((event as InputEventMouseMotion).position.x - 5.0) / SCHRITT))
		_unter = u if u >= 0 and u < arten().size() else -1
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		accept_event()
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			paul.werkzeug_aus()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var i := int(floorf((mb.position.x - 5.0) / SCHRITT))
		var l := arten()
		if i < 0 or i >= l.size():
			return
		Ton.klick(self)
		if str(l[i]) == "glitzer":
			paul.glitzer_verteilen()
		else:
			paul.laden_waehlen(str(l[i]))


# ------------------------------------------------------------------ Übersicht [I] / Lexikon

## Abschnitte für Pauls Karte in der Übersicht, aus den Tabellen erzeugt: „Pauls Bauten“ (Platz, Stufen nach Titel,
## Bedienung) und „Pauls Laden“ (je Bau eine Zeile mit kleinem Bild, Preis und den Werten je Stufe).
static func uebersicht() -> Array:
	var W := Werte
	var allg: Array = [
		Sprache.t("Platz: ein freies Feld oder ein freier Erdwall (ohne Stellung, Turm, Tor). Auf dem Boden ist der Bau ein Hindernis wie eine Fabrik – den Gegnerweg darf er nicht ganz versperren. Paul läuft hin und baut selbst."),
		Sprache.t("Jeden Bau einzeln ausbauen: Klick auf den Bau in der Bauphase. Stufe 2 kostet das %s-Fache, Stufe 3 das %s-Fache des Ladenpreises.") % [Sprache.komma(String.num(float(W.PAUL_AUSBAU[0]), 1)), Sprache.komma(String.num(float(W.PAUL_AUSBAU[1]), 1))],
		Sprache.t("Klick auf Inkassobüro oder Mautstelle: Wirkkreis und Bilanz der Runde. Rechtsklick in der Bauphase: abreißen (halber Preis)."),
		Sprache.t("Glitzer-Staub (Kapselautomat): ein Erdwall glitzert golden; die Truppe in der Stellung bzw. der Turm darauf macht +%d %% Schaden.") % roundi((W.PAUL_GLITZER - 1.0) * 100.0)]
	var zeilen: Array = []
	var bilder: Array = []
	for art: String in W.PAUL_LADEN:
		var bn: Array = W.PAUL_BAU_NAMEN[art]
		var kopf := "%s → %s → %s · %s" % [Sprache.t(str(bn[0])), Sprache.t(str(bn[1])), Sprache.t(str(bn[2])), Sprache.t("%d Gold") % int(W.PAUL_LADEN[art]["preis"])]
		zeilen.append("%s\n%s\n%s" % [kopf, erster_satz(Sprache.t(str(W.PAUL_LADEN[art]["text"]))), _stufen_werte(art)])
		bilder.append({"tex": klein(str(W.PAUL_LADEN[art]["bild"]))})
	return [[Sprache.t("Pauls Bauten"), Stil.GOLD, allg], [Sprache.t("Pauls Laden"), Stil.LEUCHT, zeilen, bilder, "wahl"]]


## Werte je Bau-Stufe als eine Zeile „Stufe 1 / 2 / 3: …“.
static func _stufen_werte(art: String) -> String:
	var W := Werte
	match art:
		"kapsel":
			var g: Array = W.PAUL_KAPSEL_GRATIS
			return Sprache.t("Stufe 1 / 2 / 3: %d / %d / %d Gratis-Züge je Bauphase, danach ab %d Gold (verdoppelt sich)") % [g[0], g[1], g[2], W.PAUL_KAPSEL_PREIS]
		"agentur":
			var g: Array = W.PAUL_AGENTUR
			return Sprache.t("Stufe 1 / 2 / 3: %d / %d / %d Ortsaufträge je Bauphase, Kreis %s / %s / %s Felder, Stufe 2 und 3 seltener") % [g[0][0], g[1][0], g[2][0],
				_zahl(g[0][1]), _zahl(g[1][1]), _zahl(g[2][1])]
		"boerse":
			var b: Array = W.PAUL_BOERSE
			return Sprache.t("Stufe 1 / 2 / 3: %d / %d / %d Depots, Dividende %d / %d / %d %% des Depotwerts je Runde") % [b[0][0], b[1][0], b[2][0],
				roundi(b[0][1] * 100.0), roundi(b[1][1] * 100.0), roundi(b[2][1] * 100.0)]
		"inkasso":
			var i: Array = W.PAUL_INKASSO
			return Sprache.t("Stufe 1 / 2 / 3: Umkreis %s / %s / %s Felder · Prämie +%d / %d / %d %%") % [_zahl(i[0][0]), _zahl(i[1][0]), _zahl(i[2][0]),
				roundi(i[0][1] * 100.0), roundi(i[1][1] * 100.0), roundi(i[2][1] * 100.0)]
		"maut":
			var m: Array = W.PAUL_MAUT
			var sch: Array = W.PAUL_MAUT_SCHRANKE.map(func(n: int) -> String: return "–" if n <= 0 else Sprache.t("jeder %d.") % n)
			return Sprache.t("Stufe 1 / 2 / 3: %d / %d / %d Gold je Gegner · Schranke hält %s / %s / %s") % [m[0], m[1], m[2], sch[0], sch[1], sch[2]]
	return ""


static func _zahl(x: float) -> String:
	return Sprache.komma(String.num(x, 2))


static var _klein := {}

## Bild eines Baus für Listen: auf den benutzten Bereich zugeschnitten, höchstens 32 Bildpunkte.
static func klein(pfad: String) -> Texture2D:
	if _klein.has(pfad):
		return _klein[pfad]
	if not ResourceLoader.exists(pfad):
		return null
	var im := (load(pfad) as Texture2D).get_image()
	im.decompress()
	im = im.get_region(im.get_used_rect())
	var f := 32.0 / maxf(im.get_width(), im.get_height())
	if f < 1.0:
		im.resize(maxi(1, roundi(im.get_width() * f)), maxi(1, roundi(im.get_height() * f)), Image.INTERPOLATE_NEAREST)
	_klein[pfad] = ImageTexture.create_from_image(im)
	return _klein[pfad]
