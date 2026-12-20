class_name BrakkSieg
extends Control
## Sieg im Brakk-Mode – die Übersicht nach dem Kameraflug: Stufe, Spielzeit, Leben · Titel für den Spielstil ·
## Ringe mit Stufe · Balken Brakk / Truppen / Türme und Brakks Schaden je Quelle · drei Höhepunkte. Zwei Knöpfe: Nochmal,
## Hauptmenü. `male_bericht` zeichnet denselben Bericht auch im Profil (letzter Sieg zum Nachschauen).
## Gezeichnet im UI-Raster 640×360 wie die übrige Oberfläche, eingepasst in die sicheren Ränder.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const TAFEL := Rect2(120, 34, 400, 292)
const KNOPF_NOCHMAL := Rect2(196, 298, 116, 20)
const KNOPF_MENUE := Rect2(328, 298, 116, 20)
const KNOPF_WEITER := Rect2(240, 332, 160, 20)   # nach dem Classic-Sieg – weiter in Befehl 24
## Befehl 24 – drei Knöpfe mit „Zum Hangar“ in der Mitte
const KNOPF_DREI: Array[Rect2] = [Rect2(132, 298, 116, 20), Rect2(262, 298, 116, 20), Rect2(392, 298, 116, 20)]
const ERKLAER := Rect2(130, 214, 184, 78)   # Erklärung zur gewählten Zeile, unten in der linken Spalte
## rechts neben dem Sieg-Bericht steht Brakk groß im Bild; die Tafel rückt dafür nach links.
## Bild: freigestellte Kopie von assets/neu/brakk_neu/brakk_final_v1.png (jener Ordner hat .gdignore).
const BRAKK_BILD := "res://assets/neu/ui/brakk_sieg.png"
const BILD_VERSATZ := 84.0
const ROT_TOD := Color("ff5a6e")

var spiel: Node
var bericht: Dictionary = {}
var _t := 0.0
var _maus := Vector2(-100, -100)
var _marken: Array = []     # Zeilen „Eliten dieses Laufs“: je [Rect2, Überschrift, Erklärung]
var _zeile := -1            # angeklickte bzw. angetippte Zeile
var _tod_gesehen := false   # erst der Deathscreen „Erledigt von …“, dann der Bericht
var _druck_r := Rect2()     # zuletzt gedrückter Knopf (kurzer Einzug „druck“)
var _druck_t := -1.0
var _brakk_tex: Texture2D = null
var _bef: Array = []         # Beförderung durch diesen Sieg ([Abzeichen-Callable, Text]), einmal abgeholt
var _bef_geholt := false


## Deathscreen zeigen? (Befehl 24: Brakk fiel durch einen Soldaten – sonst gleich der Bericht wie bisher)
func _tod_seite() -> bool:
	return not _tod_gesehen and not (bericht.get("nemesis_tod", {}) as Dictionary).is_empty()


## Bericht nach einer Niederlage (Befehl 24 „GEFALLEN …“) – Tafel in Rot, ohne Siegerbild.
func _niederlage() -> bool:
	return bericht.has("nemesis_tod") or str(bericht.get("kopf", "")).begins_with("GEFALLEN")


## Brakk-Standbild rechts – nur beim Sieg mit Brakk als Anführer.
func _mit_bild() -> bool:
	if _tod_seite() or _niederlage() or str(bericht.get("anfuehrer", "brakk")) != "brakk":
		return false
	if _brakk_tex == null and ResourceLoader.exists(BRAKK_BILD):
		_brakk_tex = load(BRAKK_BILD) as Texture2D
	return _brakk_tex != null


## Ort eines Tafel-Teils: mit Brakk-Bild um BILD_VERSATZ nach links gerückt.
func _ort(r: Rect2) -> Rect2:
	return Rect2(r.position - Vector2(BILD_VERSATZ if _mit_bild() else 0.0, 0.0), r.size)


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_t += delta
	SichererRand.einpassen(self, Stil.UI_SKALA)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if event is InputEventMouseMotion:
		_maus = (event as InputEventMouseMotion).position
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var p := (event as InputEventMouseButton).position
		if _tod_seite():
			if KNOPF_NOCHMAL.has_point(p):
				_tod_gesehen = true   # „Zum Bericht“
				_t = 0.4
				_gedrueckt(KNOPF_NOCHMAL)
			elif KNOPF_MENUE.has_point(p):
				_gedrueckt(KNOPF_MENUE)
				spiel._neustart()
			return
		if zeile_bei(p) >= 0:
			Ton.klick(self)
			_zeile = -1 if _zeile == zeile_bei(p) else zeile_bei(p)
			return
		if bool(bericht.get("weiter", false)) and _ort(KNOPF_WEITER).has_point(p):
			_gedrueckt(_ort(KNOPF_WEITER))
			spiel.befehl24_weiterspielen()
			return
		for k: Array in knoepfe():
			if (k[0] as Rect2).has_point(p):
				_gedrueckt(k[0] as Rect2)
				if str(k[2]) == "hangar":
					hangar_oeffnen()
				elif str(k[2]) == "nochmal":
					spiel._neustart()
				else:
					spiel._zum_menue()
				return


## Die Knöpfe unter dem Bericht: [Rect2, Beschriftung, Aktion]. In Befehl 24 gibt es dazu „Zum Hangar“.
func knoepfe() -> Array:
	if bericht.has("nemesis"):
		return [[_ort(KNOPF_DREI[0]), tr("Nochmal"), "nochmal"], [_ort(KNOPF_DREI[1]), tr("Zum Hangar"), "hangar"], [_ort(KNOPF_DREI[2]), tr("Hauptmenü"), "menue"]]
	return [[_ort(KNOPF_NOCHMAL), tr("Nochmal"), "nochmal"], [_ort(KNOPF_MENUE), tr("Hauptmenü"), "menue"]]


## Knopf merkt sich den Druck (die Aktion läuft sofort, der Einzug ist nur zu sehen).
func _gedrueckt(r: Rect2) -> void:
	Ton.klick(self)
	_druck_r = r
	_druck_t = _t


func hangar_oeffnen() -> Hangar:
	var h := Hangar.new()   # nur lesend; liegt über dem Bericht und schließt sich selbst
	h.aufstiege = bericht.get("aufstiege", {})   # C1 (26.11.): die in diesem Lauf Beförderten treten vor
	h.ohne_start = true   # aus dem Bericht kein „Befehl 24 starten“ im Steckbrief von Sonde 7
	add_child(h)
	return h


func zeile_bei(p: Vector2) -> int:
	for i in _marken.size():
		if ((_marken[i] as Array)[0] as Rect2).has_point(p):
			return i
	return -1


## die Zeilen zum Herausforderer: je [Name, Ausgang, Erklärung]; ohne Duell „nicht gestellt“.
static func herausforderer_zeilen(ergebnisse: Array) -> Array:
	var aus: Array = []
	for e: Array in ergebnisse:
		if str(e[1]) == "gesiegt":
			aus.append([str(e[0]), "hat gesiegt", "Er trat allein gegen dich an – und du bist gefallen. Er wird befördert."])
		else:
			aus.append([str(e[0]), "vertrieben", "Er trat allein gegen dich an, und du hast ihn zu Boden gebracht."])
	if aus.is_empty():
		aus.append(["", "nicht gestellt", "In diesem Lauf kam kein Herausforderer – er tritt ab Minute 8 und ab Minute 13 an."])
	return aus


## Was eine Zeile bei „Eliten dieses Laufs“ bedeutet: [Überschrift, Erklärung].
static func erklaerung(zeile: Array) -> Array:
	var wer := Nemesis.satz(str(zeile[0]))
	match str(zeile[1]):
		"befoerdert":
			return [wer, Sprache.t("Befördert: Die Einheit %s – und hat sich damit einen Namen verdient. Unter dem jagt sie dich weiter.") % Nemesis.satz(str(zeile[2]))]
		"vertrieben":
			return [wer, Sprache.t("Vertrieben: kampfunfähig geschossen, in den Schild geborgen – er kommt wieder%s.") % ("" if str(zeile[2]) == "" else Sprache.t(" (%s in diesem Lauf)") % str(zeile[2]))]
		"ausgeschaltet":
			return [wer, Sprache.t("Ausgeschaltet: mit [E] erledigt, bevor die Bergung kam – er ist für immer von der Liste.")]
		"versetzt":
			return [wer, Sprache.t("Degradiert: Die Liste fasst höchstens %d Namen. Wer die schlechteste Bilanz gegen dich hat, macht einem Neuen Platz.") % Werte.NEMESIS_LISTE_MAX]
	return [wer, ""]


func _draw() -> void:
	var a := clampf(_t * 3.0, 0.0, 1.0)
	draw_rect(Rect2(-40, -40, 720, 440), Color(0.02, 0.03, 0.05, 0.55 * a))
	if _tod_seite():
		draw_rect(Rect2(-40, -40, 720, 440), Color(ROT_TOD, 0.3 * (1.0 - clampf(_t / 0.5, 0.0, 1.0))))   # Block I: kurz rot getönt
		_auf_an()
		_male_tod(bericht["nemesis_tod"] as Dictionary)
		_auf_aus()
		return
	var tafel := _ort(TAFEL)
	var rot := _niederlage()
	if _mit_bild():
		_male_brakk(Rect2(tafel.end.x + 6.0, 0.0, 634.0 - tafel.end.x, 360.0))
	_auf_an()
	_holo_tafel(tafel, ROT_TOD if rot else Stil.LEUCHT, ROT_TOD if rot else Stil.HOLO, false)
	if not _bef_geholt and not rot:
		_bef_geholt = true
		_bef = MenueTafeln.befoerderung_punkt()
		if not _bef.is_empty():
			get_tree().create_timer(0.8).timeout.connect(Ton.spiele.bind(get_tree().root, "ui-achievement"))
	if not _bef.is_empty():   # neuer Dienstgrad durch diesen Sieg – über der Tafel
		var bw := Stil.breite(str(_bef[1]), Stil.NORMAL) + 22.0
		var bx := roundf(tafel.get_center().x - bw / 2.0)
		(_bef[0] as Callable).call(self, Rect2(bx - 4.0, tafel.position.y - 30.0, 28.0, 28.0), _t)
		Stil.schreibe(self, Vector2(bx + 22.0, tafel.position.y - 16.0), str(_bef[1]), Stil.NORMAL, Stil.GOLD)
	var af := str(bericht.get("anfuehrer", "brakk"))   # der Anführer steht mit drauf (Brakk wie bisher)
	Stil.holo = true
	Stil.schreibe_mittig(self, Vector2(tafel.get_center().x, tafel.position.y + 16.0), bericht_satz(str(bericht.get("kopf", "SIEG"))) + ("" if af == "brakk" else " · " + Anfuehrer.name(af).to_upper()), Stil.GROSS, ROT_TOD if rot else Stil.GOLD)   # Kopf aus dem Bericht (Befehl 24: Überstanden / Gefallen)
	Stil.holo = false
	_marken.clear()
	male_bericht(self, Rect2(tafel.position + Vector2(10, 28), TAFEL.size - Vector2(20, 64)), bericht, false, _marken)
	_male_erklaerung()
	var alle := knoepfe()
	if bool(bericht.get("weiter", false)):
		alle.append([_ort(KNOPF_WEITER), tr("Weiterspielen …?"), "weiter"])
	for k: Array in alle:
		_knopf(k[0] as Rect2, str(k[1]), Stil.HOLO)
	_auf_aus()


## Tafel geht mit „auf“ vom Bildmittelpunkt aus auf (breit und flach → voll); Texte wandern über
## Stil.ebene mit. Nach dem Aufgehen ist die Verschiebung null, Klickflächen bleiben also, wo sie gezeichnet sind.
func _auf_an() -> void:
	var e := UiBewegung.auf(_t)
	var m := Vector2(320.0, 180.0)
	Stil.ebene = Transform2D(0.0, Vector2(lerpf(0.86, 1.0, e), maxf(e, 0.02)), 0.0, m) * Transform2D(0.0, -m)
	draw_set_transform_matrix(Stil.ebene)


func _auf_aus() -> void:
	Stil.ebene = Transform2D.IDENTITY
	draw_set_transform_matrix(Transform2D.IDENTITY)


## dunkler Grund (lesbar über der Szene), Holo-Tafel in `farbe`, Rahmen in `rahmen`.
func _holo_tafel(r: Rect2, rahmen: Color, farbe: Color, ruhig: bool) -> void:
	var c := minf(12.0, minf(r.size.x, r.size.y) * 0.25)
	draw_colored_polygon(Stil.holo_umriss(r, c), Color(0.03, 0.02, 0.07, 0.66))
	Stil.holo_tafel(self, r, 1.0, _t, false, farbe, ruhig)
	for i in 3:
		var g := Stil.holo_umriss(r.grow(i * 2.0), c + i * 0.8)
		g.append(g[0])
		draw_polyline(g, Color(rahmen, [0.9, 0.35, 0.12][i]), 1.0)


## Holo-Feld als Knopf; unter der Maus hell, beim Druck kurz eingezogen.
func _knopf(r: Rect2, text: String, farbe: Color) -> void:
	var an := r.has_point(_maus)
	var d := UiBewegung.druck(_t - _druck_t) if _druck_t >= 0.0 and _druck_r == r else 0.0
	var rr := r.grow(-1.5 * d)
	Stil.holo_feld(self, rr, an or d > 0.0, farbe, Stil.HOLO_TEXT if an else Color(0, 0, 0, 0))
	Stil.schreibe_mittig(self, rr.get_center(), text, Stil.NORMAL, Stil.HOLO_TEXT if an else Stil.TEXT)


## Brakk als großes Standbild in `bereich` (rechts neben der Tafel), leicht ins Holo-Lila getönt, auf
## einem Projektor-Schein; blendet nach der Tafel ein. 1 Bildpunkt = 1 UI-Pixel (scharf in jeder Auflösung).
func _male_brakk(bereich: Rect2) -> void:
	var a := clampf((_t - 0.15) / 0.4, 0.0, 1.0)
	if a <= 0.0 or _brakk_tex == null:
		return
	var g := _brakk_tex.get_size()
	var mitte := Vector2(roundf(bereich.get_center().x), 180.0)
	var fuss := mitte.y + g.y / 2.0 - 6.0
	# Schein hinter der Figur und Projektor-Ellipse am Boden
	for i in 4:
		draw_circle(Vector2(mitte.x, mitte.y + 10.0), 40.0 + i * 16.0, Color(Stil.HOLO, 0.045 * a))
	var ellipse := PackedVector2Array()
	for k in 24:
		ellipse.append(Vector2(mitte.x + cos(k * TAU / 24.0) * 58.0, fuss + sin(k * TAU / 24.0) * 9.0))
	draw_colored_polygon(ellipse, Color(Stil.HOLO, 0.22 * a))
	ellipse.append(ellipse[0])
	draw_polyline(ellipse, Color(Stil.HOLO_HELL, 0.55 * a), 1.0)
	Stil.bild(self, _brakk_tex, mitte, maxi(1, roundi(Stil.skala())), Color(0.86, 0.8, 1.0, a))


## die Erklärung zur Zeile unter der Maus bzw. zur angetippten.
func _male_erklaerung() -> void:
	if _marken.is_empty():
		return
	var i := zeile_bei(_maus)
	if i < 0:
		i = _zeile
	var er := _ort(ERKLAER)
	if i < 0 or i >= _marken.size():
		Stil.schreibe(self, Vector2(er.position.x + 4.0, er.end.y - 6.0), tr("Eliten: Zeile antippen – was heißt das?"), Stil.KLEIN, Stil.TEXT_BLASS)
		return
	var m: Array = _marken[i]
	draw_rect(m[0] as Rect2, Color(Stil.LEUCHT, 0.13))
	draw_colored_polygon(Stil.holo_umriss(er, 4.0), Color(0.03, 0.03, 0.08, 0.96))   # Block I: Holo-Feld statt Platte
	Stil.holo_feld(self, er, false, Stil.LEUCHT, Stil.LEUCHT)
	var x := er.position.x + 6.0
	var weite := er.size.x - 12.0
	Stil.absatz(self, Vector2(x, er.position.y + 5.0), str(m[1]), weite, Stil.KLEIN, Stil.GOLD)
	var y := er.position.y + 7.0 + Stil.absatz_groesse(str(m[1]), weite, Stil.KLEIN).y
	Stil.absatz(self, Vector2(x, y), str(m[2]), weite, Stil.KLEIN, Stil.TEXT)


## Deathscreen – groß „Erledigt von <Dienstgrad Name ‚Beiname‘>“ mit Truppenart, Rang, die
## wievielte Begegnung, Bilanz, womit er Brakk erwischt hat, und einer Zeile von ihm (Hologramm). War er namenlos:
## „… wird befördert zu <Name>“ mit der Tat als Begründung.
func _male_tod(d: Dictionary) -> void:
	_holo_tafel(TAFEL, ROT_TOD, ROT_TOD, true)   # Holo-Tafel in Rot, ruhig (ohne Flimmern und Bildfehler)
	var mx := TAFEL.get_center().x
	var y := TAFEL.position.y + 16.0
	Stil.holo = true
	Stil.schreibe_mittig(self, Vector2(mx, y), bericht_satz(str(bericht.get("kopf", "GEFALLEN"))), Stil.NORMAL, Color(Stil.TEXT, 0.7))
	Stil.holo = false
	y += 22.0
	var namenlos := bool(d.get("namenlos", false))
	Stil.holo = not namenlos   # Überschrift in Brakk Holo, der Satz in VT323
	Stil.schreibe_mittig(self, Vector2(mx, y), tr("Erledigt von einem namenlosen %s …") % tr(str(d.get("art_dativ", d.get("art", "")))) if namenlos else (tr("IM DUELL ERLEDIGT VON") if bool(d.get("duell", false)) else tr("ERLEDIGT VON")), Stil.NORMAL if namenlos else Stil.GROSS, ROT_TOD)
	Stil.holo = false
	y += 14.0 if namenlos else 22.0
	if namenlos:
		Stil.schreibe_mittig(self, Vector2(mx, y), tr("… der dafür befördert wird – ab jetzt heißt er"), Stil.KLEIN, Stil.TEXT_BLASS)
		y += 18.0
	# der Name groß (zweifach, wenn er passt)
	var name_text := str(d.get("name", "?"))
	var groesse := Stil.GROSS
	Stil.holo = true   # Block I: der Name in Brakk Holo, ruhig (ohne Flackern)
	for g: int in [Stil.GROSS * 2, roundi(Stil.GROSS * 1.5)]:
		if Stil.breite(name_text, g) <= TAFEL.size.x - 24.0:
			groesse = g
			break
	y += float(groesse - Stil.GROSS) * 0.4
	Stil.schreibe_mittig(self, Vector2(mx + 1.0, y + 1.0), name_text, groesse, Color(Stil.GOLD.darkened(0.7), 0.8))
	Stil.schreibe_mittig(self, Vector2(mx, y), name_text, groesse, Stil.GOLD)
	Stil.holo = false
	y += float(groesse) * 0.6 + 8.0
	if namenlos:
		Stil.schreibe_mittig(self, Vector2(mx, y), str(d.get("grund", "")), Stil.KLEIN, Stil.TEXT)
		y += 12.0
	elif str(d.get("aufstieg", "")) != "":
		Stil.schreibe_mittig(self, Vector2(mx, y), tr("%s · „Brakks Bezwinger“") % str(d["aufstieg"]), Stil.KLEIN, Stil.GOLD)
		y += 12.0
	# Kacheln: Truppenart, Rang, Begegnung, Bilanz
	var kacheln := [[tr("TRUPPENART"), tr(str(d.get("art", ""))), Stil.TEXT], [tr("RANG"), "%d · %s" % [int(d.get("rang", 0)), tr(str(d.get("dienstgrad", "")))], Stil.GOLD],
		[tr("BEGEGNUNG"), "%d." % int(d.get("begegnung", 1)), Stil.LEUCHT], [tr("BILANZ"), str(d.get("bilanz", "")).trim_prefix("Stand "), ROT_TOD]]   # sprache: fest („Stand “ ist Teil der gespeicherten Bilanz)
	var kb := (TAFEL.size.x - 20.0 - 3.0 * 4.0) / 4.0
	for i in kacheln.size():
		var kr := Rect2(roundf(TAFEL.position.x + 10.0 + i * (kb + 4.0)), y, roundf(kb), 28.0)
		Stil.holo_feld(self, kr, false, ROT_TOD, Color(kacheln[i][2], 0.7))
		Stil.schreibe_mittig(self, Vector2(kr.get_center().x, kr.position.y + 11.0), str(kacheln[i][1]), Stil.NORMAL, kacheln[i][2])
		Stil.schreibe_mittig(self, Vector2(kr.get_center().x, kr.position.y + 22.0), str(kacheln[i][0]), Stil.KLEIN, Stil.TEXT_BLASS)
	y += 40.0
	Stil.schreibe(self, Vector2(TAFEL.position.x + 14.0, y), tr("Erwischt:"), Stil.KLEIN, Stil.TEXT_BLASS)
	Stil.schreibe(self, Vector2(TAFEL.position.x + 58.0, y), str(d.get("womit", "")), Stil.NORMAL, Stil.TEXT)
	y += 12.0
	Stil.schreibe(self, Vector2(TAFEL.position.x + 14.0, y), tr("Bilanz:"), Stil.KLEIN, Stil.TEXT_BLASS)
	Stil.schreibe(self, Vector2(TAFEL.position.x + 58.0, y), str(d.get("bilanz", "")), Stil.NORMAL, Stil.TEXT)
	y += 16.0
	# seine Zeile im Hologramm (cyan, Rasterzeilen, leichtes Flackern)
	var holo := Rect2(TAFEL.position.x + 24.0, y, TAFEL.size.x - 48.0, 40.0)
	var a := clampf((_t - 0.6) * 2.0, 0.0, 1.0)
	draw_rect(holo, Color(0.3, 0.85, 1.0, 0.07 * a))
	draw_rect(holo, Color(0.5, 0.9, 1.0, 0.5 * a), false, 1.0)
	var zy := holo.position.y + 2.0
	while zy < holo.end.y:
		draw_line(Vector2(holo.position.x, zy), Vector2(holo.end.x, zy), Color(0.5, 0.9, 1.0, 0.05 * a), 1.0)
		zy += 3.0
	Stil.absatz(self, holo.position + Vector2(8, 8), tr("„%s“") % str(d.get("zeile", "")), holo.size.x - 16.0, Stil.NORMAL, Color(Stil.LEUCHT, a))   # Block I: ruhig
	for k: Array in [[KNOPF_NOCHMAL, tr("Zum Bericht")], [KNOPF_MENUE, tr("Nochmal")]]:
		_knopf(k[0] as Rect2, str(k[1]), ROT_TOD)


static func _zeit(sek: float) -> String:
	var s := roundi(sek)
	return "%d:%02d" % [s / 60, s % 60]


## Fertig formatierte Zeilen des gespeicherten Berichts (Kopf, Unterzeile, Spielstil-Grund, Höhepunkt-Werte) – je
## [Muster, Kontext]. Gespeichert bleiben sie deutsch; `bericht_satz` gleicht sie beim Zeigen gegen diese Muster ab.
const BERICHT_SAETZE: Array = [
	["GEFALLEN · %s ÜBERLEBT", ""], ["Das Technoclan-HQ ist gefallen – nach %s.", ""], ["%s gegen den Technoclan überstanden.", ""],
	["%d Technoclan-Truppen ausgeschaltet", ""], ["%d Fabriken zerstört oder sabotiert, %d Erdwälle gesprengt", ""],
	["%d %% der Zeit in Deckung, nur %d Kills", ""], ["%d (Runde %d)", ""], ["%s von %s", "zeit"], ["%d · %d %%", ""],
]


## Eine gespeicherte Berichtszeile in der gewählten Sprache: als ganzer Schlüssel, sonst nach BERICHT_SAETZE.
static func bericht_satz(text: String) -> String:
	if Sprache.wahl != "en" or text == "":
		return text
	var ganz := Sprache.t(text)
	if ganz != text:
		return ganz
	for s: Array in BERICHT_SAETZE:
		var mu := Nemesis.muster(str(s[0]))
		var t := (mu[0] as RegEx).search(text)
		if t == null:
			continue
		var teile: Array = []
		for i in (mu[1] as Array).size():
			teile.append(int(t.get_string(i + 1)) if mu[1][i] == "d" else t.get_string(i + 1))
		return Sprache.t(str(s[0]), str(s[1])) % teile
	return text


## Den Bericht in `r` zeichnen (UI-Raster). Zwei Spalten: links Kennzahlen, Titel, Ringe, Höhepunkte – rechts die Balken.
static func male_bericht(ci: CanvasItem, r: Rect2, b: Dictionary, kompakt: bool = false, marken: Array = []) -> void:
	if b.is_empty():
		Stil.schreibe(ci, r.position + Vector2(4, 8), Sprache.t("Noch kein Sieg im Brakk-Modus."), Stil.NORMAL, Stil.TEXT_BLASS)
		return
	var links := r.position.x
	var af := str(b.get("anfuehrer", "brakk"))   # Quellen und Namen je Anführer
	var mitte := r.position.x + r.size.x * 0.5
	var y := r.position.y + 6.0
	# Kennzahlen als drei Kacheln
	var kacheln := [[Sprache.t("STUFE"), str(int(b.get("stufe", 1))), Stil.GOLD], [Sprache.t("SPIELZEIT"), _zeit(float(b.get("sekunden", 0.0))), Stil.LEUCHT],
		[Sprache.t("LEBEN", "brakk"), "%d/%d" % [int(b.get("leben", 0)), int(b.get("max_leben", 0))], Color("ff6b6b")]]
	var kb := (r.size.x - 8.0) / 3.0
	for i in kacheln.size():
		var kr := Rect2(roundf(links + i * (kb + 4.0)), y - 4.0, roundf(kb), 26.0)
		Stil.holo_feld(ci, kr, false, Stil.HOLO, Color(kacheln[i][2], 0.7))   # Holo-Feld statt Platte
		Stil.schreibe_mittig(ci, Vector2(kr.get_center().x, kr.position.y + 10.0), kacheln[i][1], Stil.GROSS, kacheln[i][2])
		Stil.schreibe_mittig(ci, Vector2(kr.get_center().x, kr.position.y + 21.0), kacheln[i][0], Stil.KLEIN, Stil.TEXT_BLASS)
	y += 32.0
	# Titel
	Stil.schreibe(ci, Vector2(links, y), Sprache.t("Spielstil:"), Stil.KLEIN, Stil.TEXT_BLASS)
	Stil.schreibe(ci, Vector2(links + 44.0, y), Sprache.t(str(b.get("titel", "?"))), Stil.GROSS, Stil.GOLD)
	y += 11.0
	Stil.schreibe(ci, Vector2(links, y), bericht_satz(str(b.get("titel_grund", ""))), Stil.KLEIN, Stil.TEXT_BLASS)
	y += 14.0
	# Ringe – 02.12. (G7): der ganze Ring wie in der Ringleiste (RingBilder.zeichne_liste), daneben die Stufe
	y += 2.0
	Stil.schreibe(ci, Vector2(links, y), Sprache.t("Ringe"), Stil.KLEIN, Stil.LEUCHT)
	var rx := links + 34.0
	var rg := RingBilder.LISTE / Stil.UI_SKALA   # LISTE ist in 720p-Pixeln, diese Tafel in UI-Einheiten
	for e: Array in b.get("ringe", []):
		var ring := str(e[0])
		var farbe: Color = Einheit.ABZEICHEN.get(ring, Stil.GOLD)
		RingBilder.zeichne_liste(ci, ring, Vector2(rx + rg * 0.5, y), 1.0, rg)
		var text := str(int(e[1]))
		Stil.schreibe(ci, Vector2(rx + rg + 1.0, y), text, Stil.KLEIN, farbe)
		rx += rg + 1.0 + Stil.breite(text, Stil.KLEIN) + 6.0
	if (b.get("ringe", []) as Array).is_empty():
		Stil.schreibe(ci, Vector2(rx, y), Sprache.t("keine"), Stil.KLEIN, Stil.TEXT_BLASS)
	y += 16.0
	# Höhepunkte
	Stil.schreibe(ci, Vector2(links, y), Sprache.t("Höhepunkte"), Stil.KLEIN, Stil.LEUCHT)
	y += 11.0
	for h: Array in b.get("hoehepunkte", []):
		Stil.schreibe(ci, Vector2(links + 4.0, y), Sprache.t(str(h[0])), Stil.KLEIN, Stil.TEXT_BLASS)
		if str(h[0]) == "Lieblings-Kombos" and not (b.get("kombis", []) as Array).is_empty():
			_male_kombis(ci, Vector2(mitte - 10.0, y), b["kombis"])   # Paul: Q/X/V als Symbole
			y += 12.0
			continue
		var wert := bericht_satz(str(h[1]))
		Stil.schreibe(ci, Vector2(mitte - 10.0 - Stil.breite(wert, Stil.NORMAL), y), wert, Stil.NORMAL, Stil.TEXT)
		y += 12.0
	# rechts: Anteile und Quellen
	var bx := mitte + 4.0
	var bw := r.end.x - bx
	var by := r.position.y + 38.0
	var an: Dictionary = b.get("anteile", {})
	var gesamt := maxf(1.0, float(an.get("brakk", 0.0)) + float(an.get("truppen", 0.0)) + float(an.get("tuerme", 0.0)))
	var ohne := bool(b.get("ohne_anteile", false))   # Befehl 24 – keine Anteile (Truppen und Türme sind dort der Gegner)
	if not ohne:
		Stil.schreibe(ci, Vector2(bx, by), Sprache.t("Schaden der Partie"), Stil.KLEIN, Stil.LEUCHT)
		by += 11.0
	for z: Array in ([] if ohne else [[Anfuehrer.name(af), "brakk", Stil.GOLD], [Sprache.t("Truppen"), "truppen", Stil.LEUCHT], [Sprache.t("Türme"), "tuerme", Color("bfa3ff")]]):
		var v := float(an.get(z[1], 0.0))
		Stil.schreibe(ci, Vector2(bx, by), str(z[0]), Stil.KLEIN, Stil.TEXT)
		var anteil := Sprache.t("%d %%") % roundi(100.0 * v / gesamt)
		Stil.schreibe(ci, Vector2(bx + bw - Stil.breite(anteil, Stil.KLEIN), by), anteil, Stil.KLEIN, z[2])
		ci.draw_rect(Rect2(bx + 40.0, by - 2.0, bw - 64.0, 5.0), Color(1, 1, 1, 0.06))
		ci.draw_rect(Rect2(bx + 40.0, by - 2.0, (bw - 64.0) * v / gesamt, 5.0), Color(z[2], 0.75))
		by += 11.0
	by += 4.0
	Stil.schreibe(ci, Vector2(bx, by), Sprache.t("Brakks Schaden je Quelle") if af == "brakk" else Sprache.t("Schaden je Quelle · %s") % Anfuehrer.name(af), Stil.KLEIN, Stil.LEUCHT)
	by += 11.0
	var q: Dictionary = BrakkFortschritt.umbenannt(b.get("quellen", {}))   # alte Siegberichte der Sonde 7
	var brakk := 0.0
	var spitze := 1.0
	for k: String in q:
		brakk += float(q[k])
		spitze = maxf(spitze, float(q[k]))
	var gezeigt := 0
	var reihe: Array = BrakkFortschritt.quellen(af).duplicate()
	if kompakt:
		reihe.sort_custom(func(a: String, c: String) -> bool: return float(q.get(a, 0.0)) > float(q.get(c, 0.0)))   # nur die größten
	for k: String in reihe:
		var v := float(q.get(k, 0.0))
		if v <= 0.0 or (kompakt and gezeigt >= 3):
			continue
		gezeigt += 1
		Stil.schreibe(ci, Vector2(bx, by), Sprache.t(str(BrakkFortschritt.QUELLEN[k])), Stil.KLEIN, Stil.TEXT)
		var anteil := Sprache.t("%d %%") % roundi(100.0 * v / maxf(1.0, brakk))
		Stil.schreibe(ci, Vector2(bx + bw - Stil.breite(anteil, Stil.KLEIN), by), anteil, Stil.KLEIN, Stil.GOLD)
		ci.draw_rect(Rect2(bx + 64.0, by - 2.0, bw - 88.0, 4.0), Color(1, 1, 1, 0.06))
		ci.draw_rect(Rect2(bx + 64.0, by - 2.0, (bw - 88.0) * v / spitze, 4.0), Color(Stil.GOLD, 0.6))
		by += 10.0
	# der Herausforderer – über der Elitenliste, eine Zeile je Duell
	if b.has("herausforderer") and not kompakt:
		by += 6.0
		for zeile: Array in herausforderer_zeilen(b["herausforderer"] as Array):
			var farbe := Color("7fe0ff") if str(zeile[1]) == "vertrieben" else (Color("ff5a6e") if str(zeile[1]) == "hat gesiegt" else Color("8b95a3"))
			var ausgang := Sprache.t(str(zeile[1]))   # zeile[1] bleibt deutsch (Vergleich oben)
			Stil.schreibe(ci, Vector2(bx, by), Sprache.t("Herausforderer:"), Stil.KLEIN, Stil.LEUCHT)
			Stil.schreibe(ci, Vector2(bx + bw - Stil.breite(ausgang, Stil.KLEIN), by), ausgang, Stil.KLEIN, farbe)
			var wer := Nemesis.satz(str(zeile[0]))
			var platz := bw - 74.0 - Stil.breite(ausgang, Stil.KLEIN)
			if wer != "" and Stil.breite(wer, Stil.KLEIN) > platz:
				while wer.length() > 4 and Stil.breite(wer + "…", Stil.KLEIN) > platz:
					wer = wer.left(-1)
				wer += "…"
			Stil.schreibe(ci, Vector2(bx + 66.0, by), wer, Stil.KLEIN, Stil.TEXT)
			marken.append([Rect2(bx - 2.0, by - 5.0, bw + 4.0, 10.0), Nemesis.satz(str(zeile[0])) if str(zeile[0]) != "" else Sprache.t("Herausforderer"), Sprache.t(str(zeile[2]))])
			by += 10.0
	# Befehl 24 – Feldbeförderungen dieses Laufs, vertriebene und ausgeschaltete Benannte
	var nem: Array = b.get("nemesis", [])
	if not nem.is_empty():
		by += 6.0
		Stil.schreibe(ci, Vector2(bx, by), Sprache.t("Eliten dieses Laufs"), Stil.KLEIN, Stil.LEUCHT)
		by += 11.0
		const MARKE := {"befoerdert": ["Befördert", Color("ffb84d")], "vertrieben": ["Vertrieben", Color("7fe0ff")], "ausgeschaltet": ["Ausgeschaltet", Color("ff5a6e")], "versetzt": ["Degradiert", Color("8b95a3")]}
		var gezeigt_n := 0
		for zeile: Array in nem:
			if by > r.end.y - 4.0 or (kompakt and gezeigt_n >= 3):
				Stil.schreibe(ci, Vector2(bx, by), Sprache.t("+ %d weitere") % (nem.size() - gezeigt_n), Stil.KLEIN, Stil.TEXT_BLASS)
				break
			var oben := by - 5.0
			var m: Array = MARKE.get(str(zeile[1]), ["", Stil.TEXT])
			Stil.schreibe(ci, Vector2(bx, by), Sprache.t(str(m[0])), Stil.KLEIN, m[1] as Color)
			var nm := Nemesis.satz(str(zeile[0])) + ("" if str(zeile[2]) == "" or str(zeile[1]) in ["befoerdert", "versetzt"] else " · " + str(zeile[2]))
			if Stil.breite(nm, Stil.KLEIN) > bw - 50.0:
				while nm.length() > 4 and Stil.breite(nm + "…", Stil.KLEIN) > bw - 50.0:
					nm = nm.left(-1)
				nm += "…"
			Stil.schreibe(ci, Vector2(bx + 48.0, by), nm, Stil.KLEIN, Stil.TEXT)
			by += 10.0
			gezeigt_n += 1
			if str(zeile[1]) == "versetzt" and str(zeile[2]) != "" and not kompakt:   # wer nachrückt, als Satz
				var satz := Nemesis.satz(Nemesis.versetzt_satz(str(zeile[0]), str(zeile[2])))
				var hoch := Stil.absatz_groesse(satz, bw - 6.0, Stil.KLEIN).y
				if by + hoch <= r.end.y + 4.0:
					Stil.absatz(ci, Vector2(bx + 6.0, by - 4.0), satz, bw - 6.0, Stil.KLEIN, Stil.TEXT_BLASS)
					by += hoch + 1.0
			if not kompakt:
				var erkl := erklaerung(zeile)
				marken.append([Rect2(bx - 2.0, oben, bw + 4.0, by - oben - 1.0), erkl[0], erkl[1]])


## Pauls Lieblings-Kombinationen als Symbolreihen (je drei Element-Glyphen und die Anzahl), rechtsbündig an `rechts`.
static func _male_kombis(ci: CanvasItem, rechts: Vector2, kombis: Array) -> void:
	var px := 1.0
	var glyphe := 8.0 * px
	var x := rechts.x
	for i in range(kombis.size() - 1, -1, -1):
		var k: Array = kombis[i]
		var zahl := "×%d" % int(k[1])
		x -= Stil.breite(zahl, Stil.KLEIN)
		Stil.schreibe(ci, Vector2(x, rechts.y), zahl, Stil.KLEIN, Stil.TEXT)
		x -= 2.0
		var kombi := str(k[0])
		for j in range(kombi.length() - 1, -1, -1):
			var e := kombi[j]
			x -= glyphe
			EgoPaul.male_glyphe(ci, "elem_" + e.to_lower(), Vector2(x + glyphe / 2.0, rechts.y), px, PaulZauber.FARBE.get(e, Stil.TEXT))
		x -= 8.0
