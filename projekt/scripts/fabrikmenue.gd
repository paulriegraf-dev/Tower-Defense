class_name Fabrikmenue
extends Control
## Ankerfenster an Fabrik, Turm, Batterie oder Schildgenerator (16.11.2026, neuer Stil): sitzt neben dem Gebäude,
## eine Haltelinie zeigt darauf, und es weicht der Reichweite aus. Inhalt wie zuvor: Truppe wählen (Stufe 0),
## Zielwahl, Werte über die Partie, Ausbaupfad als Kette, nächste Stufe als Karte, auf Stufe 3 die zwei
## Fähigkeiten nebeneinander. Gezeichnet im UI-Raster (zweifach skaliert) mit ui_stil.gd.
## Hologramm wie das HUD – nur die Darstellung, Lage und Größe aller Knöpfe sind unverändert
## (Klickprüfung: werkzeuge/menuebilder.gd).
## Tasten: Q / W / E = Truppe (Stufe 0) oder Fähigkeit (Stufe 3), U = Upgrade, Esc schließt.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const BREITE_NORMAL := 168.0
const BREITE_DREI := 216.0     # breiter, wenn Stufe 3 drei Fähigkeiten zur Wahl hat
# Stufen v2: vier Kacheln in einer Zeile, das Fenster bleibt dabei so breit wie sonst
const KACHEL_LUECKE := 3.0
const TIPP_BREITE := 156.0
const PASST_GUT := Color("9be37b")
const ZEIGE_PASST := false   # keine Raute/kein Kreuz für Kombinationen mehr – selbst entdecken (Übersicht erklärt)
const HELL := Color("e4faff")          # Fließtext auf der Holo-Tafel
const BLASS := Color(0.78, 0.96, 1.0, 0.68)   # Stil.HOLO_TEXT, zurückgenommen: Nebentext
const AUS := Color(0.78, 0.96, 1.0, 0.52)     # gesperrt oder zu teuer
## Lange Namen auf zwei Zeilen, damit vier Kacheln in die normale Breite passen.
const KACHEL_NAMEN := {
	"panzerknacker": "Panzer-\nknacker", "sperrfeuer": "Sperr-\nfeuer", "lafette": "Lafette", "feuerleitung": "Feuer-\nleitung",
	"rhythmus": "Rhythmus", "kaliber": "Kaliber", "spaeher": "Späher", "spaeher_turm": "Späher\nfür Turm",
	"rueckstoss": "Rückstoß-\ndüse", "ueberladung": "Über-\nladung", "ionisierung": "Ioni-\nsierung", "plasmaleitung": "Plasma-\nleitung",
	"bollwerk": "Bollwerk", "feuerteam": "Feuer-\nteam", "minigun": "Minigun", "besatzung": "Besatzung",
	"durchschuss": "Durch-\nschuss", "laser": "Laser-\nstrahl", "markierung": "Ziel-\nmarkierung",
	"abpraller": "Abpraller", "brandfeld": "Brandfeld", "plasmagel": "Plasmagel",
}
const SCHLAGWORT := {"ueberall": "überall", "stellung": "Stellung", "verbund": "Verbund"}   # Karten der Stufe 2 ("art")
const SCHLAGWORT_3 := {"bollwerk": "Boden", "feuerteam": "überall", "minigun": "Stellung", "durchschuss": "überall", "laser": "überall",
	"markierung": "Stellung", "abpraller": "überall", "brandfeld": "überall", "plasmagel": "Stellung", "besatzung": "Verbund"}
const HALBSATZ := {
	"panzerknacker": "Treffer senken den Panzer", "sperrfeuer": "stärker am selben Ziel", "lafette": "Stellung: weiter, hält an",
	"feuerleitung": "schießt mit dem Turm", "rhythmus": "jeder 4. Angriff doppelt", "kaliber": "härter, wirft zurück",
	"spaeher": "weiter, jeder 5. betäubt", "spaeher_turm": "leiht dem Turm die Sicht", "rueckstoss": "schneller, weiter, rutscht",
	"ueberladung": "seltener, mit Wucht", "ionisierung": "Ziele nehmen mehr Schaden", "plasmaleitung": "Turmtreffer legen Pfützen",
	"bollwerk": "Nahkämpfer, hält fest", "feuerteam": "gemeinsam schneller", "minigun": "Stellung: immer schneller",
	"durchschuss": "trifft die ganze Linie", "laser": "Strahl, der anwächst", "markierung": "markiert den Stärksten",
	"abpraller": "springt weiter", "brandfeld": "der Einschlag brennt nach", "plasmagel": "Gel bremst stark",
	"besatzung": "steigt in Formtürme",
}
var _tipp: Tipp                 # Tooltip neben dem Fenster (nur Stufen v2)
var _tipps := {}                # Schlüssel -> {"feld": Control, "inhalt": [[Zeile, Farbe], …], "farbe": Kennfarbe}
var _tipp_fest := ""            # angetippt (Finger) – bleibt, bis etwas anderes angetippt wird
var _tipp_offen := ""           # was gerade gezeigt wird
var _vom_finger := false
var BREITE := BREITE_NORMAL
const PAD := 6.0
const ABSTAND := 4.0

var spiel: Node
var zelle := Karte.KEINE

var _stand := ""                  # woraus das Fenster zuletzt gebaut wurde – neu bauen nur, wenn sich etwas ändert
var _truppen_knoepfe: Array[Button] = []
var _upgrade_knopf: Button
var _texte: Array = []            # [Position, Text, Größe, Farbe, Weite]
var _stats_y := 0.0               # Zeile mit den Werten über die Partie (ändert sich laufend)
var _stats := ""
var _anker := Vector2.ZERO        # Gebäude in lokalen Koordinaten (für die Haltelinie)


const KLICK_DB := -4.0


## Knopf, der sich selbst zeichnet (Chips, Karten).
class Feld extends Button:
	var malen: Callable
	func _draw() -> void:
		if malen.is_valid():
			malen.call(self)


## Stufen v2: Tooltip mit dem vollen Text einer Karte, im Stil der Tafel.
class Tipp extends Control:
	var farbe := Color.WHITE   # Kennfarbe der Karte (Überschrift)
	var inhalt: Array = []

	func zeige(neu: Array) -> void:
		if visible and neu == inhalt:
			return
		inhalt = neu
		var innen := TIPP_BREITE - 2.0 * PAD
		var h := PAD
		for z: Array in inhalt:
			h += ceilf(Stil.absatz_groesse(z[0], innen, Stil.KLEIN).y) + 2.0
		size = Vector2(TIPP_BREITE, h + PAD - 2.0)
		visible = true
		queue_redraw()

	func _draw() -> void:
		Fabrikmenue._grund(self, Rect2(Vector2.ZERO, size))
		var innen := TIPP_BREITE - 2.0 * PAD
		var y := PAD
		for z: Array in inhalt:
			if y == PAD:   # Überschrift: rechts neben der Schräge
				Stil.titel(self, Vector2(PAD + 5.0, y + 5.0), z[0], Stil.KLEIN, farbe)
			else:
				Stil.absatz(self, Vector2(PAD, y), z[0], innen, Stil.KLEIN, z[1])
			y += ceilf(Stil.absatz_groesse(z[0], innen, Stil.KLEIN).y) + 2.0


## Dichter Holo-Grund: Das Menü trägt viel Text und steht mitten im Kampfbild.
static func _grund(ci: CanvasItem, r: Rect2) -> void:
	if r.size.x < 10.0 or r.size.y < 10.0:
		return
	ci.draw_colored_polygon(Stil.holo_umriss(r, minf(12.0, minf(r.size.x, r.size.y) * 0.25)), Color(0.04, 0.02, 0.1, 0.6))
	Stil.holo_insel(ci, r, Time.get_ticks_msec() / 1000.0)


## Preis als kleine Pille (gleiche Größe wie Stil.preisschild). Gold gefüllt = jetzt kaufbar, Goldrand = bezahlbar, aber
## gerade gesperrt, rot = zu teuer.
static func _preis(ci: CanvasItem, mitte: Vector2, text: String, zahlbar: bool, offen: bool) -> void:
	var w := Stil.breite(text, Stil.KLEIN) + 6.0
	var r := Rect2(Vector2(roundf(mitte.x - w / 2.0), roundf(mitte.y - 4.5)), Vector2(roundf(w), 9.0))
	var farbe := Stil.GOLD if zahlbar else Stil.ROT
	if zahlbar and offen:
		ci.draw_colored_polygon(Stil.holo_umriss(r, 2.0), farbe)
		Stil.schreibe_mittig(ci, r.get_center(), text, Stil.KLEIN, Color("20123a"))
		return
	Stil.holo_feld(ci, r, false, farbe, Color(farbe, 0.9))
	Stil.schreibe_mittig(ci, r.get_center(), text, Stil.KLEIN, farbe)


var _auf_ms := 0                # seit wann das Menü offen ist (Aufblenden)


func _ready() -> void:
	visible = false
	scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	mouse_filter = Control.MOUSE_FILTER_STOP   # solange die Maus darauf ist, wird nicht gebaut
	_tipp = Tipp.new()
	_tipp.visible = false
	_tipp.z_index = 1
	_tipp.mouse_filter = Control.MOUSE_FILTER_STOP   # ein Tipp darauf baut nichts in der Welt
	add_child(_tipp)


func oeffne(z: Vector2i) -> void:
	if not spiel.fabriken.has(z) and not _ist_turm(z) and not _ist_generator(z) and not _ist_mg(z):
		return
	if z != zelle:
		_tipp_fest = ""
	if not visible or z != zelle:
		_auf_ms = Time.get_ticks_msec()
		modulate.a = 0.0
		Ton.klick(self, KLICK_DB)   # nur ein kurzer Klick; Schließen und Überfahren sind still
	zelle = z
	_stand = ""
	visible = true
	_baue()


func schliesse() -> void:
	if visible:
		TafelKlick.zu()
	visible = false
	zelle = Karte.KEINE
	_tipp_fest = ""


func _ist_turm(z: Vector2i) -> bool:
	return spiel.karte.ausbau.get(z, Karte.FREI) == Karte.TURM


func _ist_generator(z: Vector2i) -> bool:
	return spiel.karte.inhalt(z) == Karte.GENERATOR


## MG-Stellung (Sonde 7) – das Nest hat einen eigenen Ausbau.
func _ist_mg(z: Vector2i) -> bool:
	return Werte.mg_stellung() and spiel.karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG


func taste(code: int) -> void:
	if not visible:
		return
	var index := [KEY_Q, KEY_W, KEY_E].find(code)
	if index >= 0 and index < _truppen_knoepfe.size() and not _truppen_knoepfe[index].disabled:
		_truppen_knoepfe[index].pressed.emit()
	elif code == KEY_U and _upgrade_knopf != null and not _upgrade_knopf.disabled:
		_upgrade_knopf.pressed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not spiel.fabriken.has(zelle) and not _ist_turm(zelle) and not _ist_generator(zelle) and not _ist_mg(zelle):
		schliesse()
		return
	modulate.a = UiBewegung.auf((Time.get_ticks_msec() - _auf_ms) / 1000.0)
	_baue()
	var neu := _stats_text()
	if neu != _stats:
		_stats = neu
	_setze_ort()
	_tipp_weiter()
	queue_redraw()
	for k in get_children():
		(k as Control).queue_redraw()


# ------------------------------------------------------------------ Werte über die Partie

func _quelle() -> String:
	if spiel.karte.paar.has(zelle):
		var b: Vector2i = spiel.karte.paar[zelle]
		return "batterie:%d,%d" % [b.x, b.y]
	return "fabrik:%d,%d" % [zelle.x, zelle.y]


## Werte eines Turms, einer Batterie oder eines Generators über die ganze Partie (wie bei Bloons).
func _objekt_text(z: Vector2i) -> String:
	var s: Dictionary = spiel.objekt_stats.get(z, {})
	var teile: Array = []
	if float(s.get("schaden", 0.0)) > 0.0 or float(s.get("kills", 0.0)) > 0.0:
		teile.append(tr("%d Schaden · %d Kills") % [roundi(float(s.get("schaden", 0.0))), int(s.get("kills", 0.0))])
	if s.has("gebremst"):
		teile.append(tr("%d gebremst") % int(s["gebremst"]))
	if s.has("heilung"):
		teile.append(tr("%d geheilt") % roundi(float(s["heilung"])))
	if s.has("gerettet"):
		teile.append(tr("%d gerettet") % int(s["gerettet"]))
	if s.has("instand"):
		teile.append(tr("%d instandgesetzt") % int(s["instand"]))
	if s.has("abgefangen"):
		teile.append(tr("%d abgefangen") % roundi(float(s["abgefangen"])))
	if s.has("abgewehrt"):
		teile.append(tr("%d Steine abgewehrt") % int(s["abgewehrt"]))
	return tr("Gesamt: %s") % (" · ".join(teile) if not teile.is_empty() else tr("noch nichts"))


func _stats_text() -> String:
	if _ist_turm(zelle) or _ist_generator(zelle) or _ist_mg(zelle):
		return _objekt_text(zelle)
	var g: Dictionary = spiel.gesamt_stats.get(_quelle(), {})
	var text := tr("%d Truppen · %d Schaden · %d Kills") % [spiel.truppen_limit(zelle), roundi(float(g.get("schaden", 0.0))), int(g.get("kills", 0))]
	if spiel.turm_formen.vernetzt(zelle):
		text += " · " + tr("vernetzt")   # Fabriknetz (Funkturm Stufe 4)
	if spiel.karte.paar.has(zelle):
		var ab := float(spiel.objekt_stats.get(spiel.karte.paar[zelle], {}).get("abgefangen", 0.0))
		if ab > 0.0:
			text += " · " + tr("Schild %d") % roundi(ab)
	return text


# ------------------------------------------------------------------ Aufbau

var _y := 0.0

func _leeren() -> void:
	for k in get_children():
		if k == _tipp:
			continue
		remove_child(k)
		k.queue_free()
	_tipps = {}
	_truppen_knoepfe = []
	_upgrade_knopf = null
	_texte = []
	_y = PAD
	BREITE = BREITE_NORMAL


func _zeile(text: String, groesse: int, farbe: Color, weite: float = BREITE - 2.0 * PAD) -> void:
	if text == "":
		return
	var g := Stil.absatz_groesse(text, weite, groesse)
	_texte.append([Vector2(PAD, _y), text, groesse, farbe, weite])
	_y += ceilf(g.y) + 2.0


func _kopf(titel: String, stufe_text: String) -> void:
	_texte.append(["kopf", Vector2(PAD + 5.0, _y + 5.0), titel, BREITE - 2.0 * PAD - 8.0 - Stil.breite(stufe_text, Stil.KLEIN)])
	if stufe_text != "":
		_texte.append([Vector2(BREITE - PAD - Stil.breite(stufe_text, Stil.KLEIN), _y), stufe_text, Stil.KLEIN, Stil.LEUCHT, BREITE])
	_y += 12.0


func _stats_zeile() -> void:
	_stats_y = _y
	_stats = _stats_text()
	_y += 10.0


## Brakk-Mode – Knopf „Abbauen (+N)“; der erste Druck fragt nach, der zweite (binnen 3 s) baut ab.
const ABBAU_FRIST_MS := 3000
var _abbau_ms := 0
var _abbau_z := Karte.KEINE


func _abbau_knopf() -> void:
	if not spiel.brakk_modus or spiel.order24 != null or spiel.phantom_modus == "angriff":
		return
	var z := zelle
	var b := Feld.new()
	Stil.leerer_knopf(b)
	b.position = Vector2(PAD, _y + 1.0)
	b.size = Vector2(BREITE - 2.0 * PAD, 12)
	b.pressed.connect(_abbau_druck)
	b.malen = func(ci: Button):
		var grund: String = spiel.brakk_abbau_grund()
		var wartet := _abbau_z == z and Time.get_ticks_msec() - _abbau_ms <= ABBAU_FRIST_MS
		var plus: int = spiel.erstattung(z)
		var text := grund if grund != "" else ((Sprache.t("Nochmal drücken zum Bestätigen (+%d)") if wartet else Sprache.t("Abbauen (+%d)")) % plus)
		var dr := ci.is_hovered() and grund == ""
		Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), dr or wartet, Stil.ROT if wartet else Stil.HOLO, Color(Stil.ROT, 0.95) if wartet else Color(0, 0, 0, 0))
		Stil.schreibe_mittig(ci, ci.size / 2.0, text, Stil.KLEIN, Color.WHITE if wartet or dr else (HELL if grund == "" else AUS))
	add_child(b)
	_y += 15.0


func _abbau_druck() -> void:
	var grund: String = spiel.brakk_abbau_grund()
	if grund != "":
		spiel.melde(grund, 2.0)
		return
	var jetzt := Time.get_ticks_msec()
	if _abbau_z != zelle or jetzt - _abbau_ms > ABBAU_FRIST_MS:
		_abbau_z = zelle
		_abbau_ms = jetzt
		return
	_abbau_ms = 0
	spiel.brakk_abbauen(zelle)


func _fertig() -> void:
	_abbau_knopf()
	size = Vector2(BREITE, _y + PAD - 2.0)
	_setze_ort()
	queue_redraw()


## Reihe kleiner Schalter (Zielwahl, Truppenwahl). eintraege: [[Text, aktiv, Aktion, gesperrt]]
func _chips(titel: String, eintraege: Array, merken: bool = false) -> void:
	var x := PAD
	if titel != "":
		_texte.append([Vector2(PAD, _y + 1.0), titel, Stil.KLEIN, BLASS, BREITE])
		x += Stil.breite(titel, Stil.KLEIN) + 4.0
	for e: Array in eintraege:
		var text: String = e[0]
		var aktiv: bool = e[1]
		var w := ceilf(Stil.breite(text, Stil.KLEIN)) + 8.0
		if x + w > BREITE - PAD:
			x = PAD
			_y += 14.0
		var b := Feld.new()
		Stil.leerer_knopf(b)
		b.position = Vector2(x, _y)
		b.size = Vector2(w, 12)
		b.disabled = e.size() > 3 and bool(e[3])
		if e[2] != null:
			b.pressed.connect(e[2])
		b.malen = func(ci: Button):
			var dr := ci.is_hovered() and not ci.disabled
			Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), aktiv or dr, Stil.HOLO, Color(Stil.LEUCHT, 0.95) if aktiv else Color(0, 0, 0, 0))
			var f := Color.WHITE if aktiv or dr else (BLASS if not ci.disabled else AUS)
			Stil.schreibe_mittig(ci, ci.size / 2.0, text, Stil.KLEIN, f)
		add_child(b)
		if merken:
			_truppen_knoepfe.append(b)
		x += w + 3.0
	_y += 15.0


## Ausbaupfad als Kette: erledigte Stufen cyan, die nächste hell, spätere blass.
func _pfad(namen: Array, erreicht: int) -> void:
	var x := PAD
	var y := _y
	for i in namen.size():
		var text: String = namen[i]
		var w := ceilf(Stil.breite(text, Stil.KLEIN)) + 6.0
		if x + w > BREITE - PAD:
			x = PAD
			y += 13.0
			_y += 13.0
		var r := Rect2(Vector2(x, y), Vector2(w, 10))
		var farbe := AUS
		var rand := Color(Stil.HOLO_HELL, 0.25)
		if i < erreicht:
			farbe = Stil.LEUCHT
			rand = Color(Stil.LEUCHT, 0.7)
		elif i == erreicht:
			farbe = Color.WHITE
			rand = Color(Stil.HOLO_HELL, 0.8)
		_texte.append(["pfad", r, text, farbe, rand])
		x += w
		if i < namen.size() - 1:
			_texte.append([Vector2(x + 1.0, y + 0.5), "›", Stil.KLEIN, BLASS, BREITE])
			x += 7.0
	_y += 14.0


## Karte für eine Ausbaustufe: Titel, Preis, Wirkung, ggf. Stärke/Schwäche. Ganze Karte = Knopf.
func _karte(rect: Rect2, titel: String, preis: int, text: String, stark: String, schwach: String,
		aktion: Variant, zahlbar: bool, gesperrt: bool, gewaehlt: bool = false) -> Button:
	stark = ""     # Stärken und Schwächen stehen künftig in der Übersicht [I] (Paul 16.11.: im Fenster zu viel)
	schwach = ""
	var b := Feld.new()
	Stil.leerer_knopf(b)
	b.position = rect.position
	b.size = rect.size
	b.disabled = gesperrt or aktion == null
	if aktion != null:
		b.pressed.connect(aktion)
	var innen := rect.size.x - 8.0
	b.malen = func(ci: Button):
		var dr := ci.is_hovered() and not ci.disabled
		var offen: bool = not ci.disabled and zahlbar
		var kante := Color(Stil.HOLO_HELL, 0.3)
		if gewaehlt:
			kante = Color(Stil.LEUCHT, 0.95)
		elif not zahlbar:
			kante = Color(Stil.ROT, 0.45)
		elif dr:
			kante = Color.WHITE
		elif offen:   # kaufbar: Goldrand; ohne Preis (Schild ziehen): Cyan
			kante = Color(Stil.GOLD if preis > 0 else Stil.LEUCHT, 0.9)
		Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), dr or gewaehlt, Stil.HOLO, kante)
		if offen and not dr:   # Kauf-Knopf: ruhig pulsierender Schein
			ci.draw_rect(Rect2(2.0, ci.size.y - 3.0, ci.size.x - 8.0, 1.0), Color(Stil.GOLD if preis > 0 else Stil.LEUCHT, 0.25 + 0.35 * UiBewegung.puls(Time.get_ticks_msec() / 1000.0)))
		var y := 3.0
		var p := str(preis) if preis > 0 and not gewaehlt else ""
		var platz := ci.size.x - 10.0 - (Stil.breite(p, Stil.KLEIN) + 8.0 if p != "" else 0.0)
		var eng := Stil.titel_breite(titel, Stil.KLEIN) > platz   # schmale Karte („Schwere Munition“): Name und Preis rücken an die Ränder
		_name(ci, Vector2(3.0 if eng else 6.0, y + 4.0), titel, platz, Stil.LEUCHT if gewaehlt else (Color.WHITE if offen else AUS))
		if p != "":
			_preis(ci, Vector2(ci.size.x - (1.0 if eng else 4.0) - (Stil.breite(p, Stil.KLEIN) + 6.0) / 2.0, y + 4.0), p, zahlbar, offen)
		y += 10.0
		Stil.absatz(ci, Vector2(4, y), text, innen, Stil.KLEIN, HELL if offen or gewaehlt else AUS)
		y += ceilf(Stil.absatz_groesse(text, innen, Stil.KLEIN).y) + 1.0
		if stark != "":
			Stil.absatz(ci, Vector2(4, y), "+ " + stark, innen, Stil.KLEIN, Color("9be37b"))
			y += ceilf(Stil.absatz_groesse("+ " + stark, innen, Stil.KLEIN).y)
		if schwach != "":
			Stil.absatz(ci, Vector2(4, y), "– " + schwach, innen, Stil.KLEIN, Stil.WARN)
	add_child(b)
	return b


func _karten_hoehe(text: String, stark: String, schwach: String, w: float) -> float:
	stark = ""
	schwach = ""
	var innen := w - 8.0
	var h := 13.0 + ceilf(Stil.absatz_groesse(text, innen, Stil.KLEIN).y) + 1.0
	if stark != "":
		h += ceilf(Stil.absatz_groesse("+ " + stark, innen, Stil.KLEIN).y)
	if schwach != "":
		h += ceilf(Stil.absatz_groesse("– " + schwach, innen, Stil.KLEIN).y)
	return h + 4.0


## Eine Karte über die ganze Breite.
func _karte_breit(titel: String, preis: int, text: String, aktion: Variant, zahlbar: bool, gesperrt: bool, gewaehlt: bool = false,
		stark: String = "", schwach: String = "") -> Button:
	var w := BREITE - 2.0 * PAD
	var h := _karten_hoehe(text, stark, schwach, w)
	var b := _karte(Rect2(Vector2(PAD, _y), Vector2(w, h)), titel, preis, text, stark, schwach, aktion, zahlbar, gesperrt, gewaehlt)
	_y += h + ABSTAND
	return b


## Stufen v2: die Wahl aus vier als kleine Kacheln in einer Zeile – Name, Schlagwort, bei Stufe 3 ein Punkt (passt
## gut / schlecht zur Stufe-2-Wahl `wahl2`). Der Preis steht einmal darüber, der volle Text nur im Tooltip.
func _kacheln(typ: String, nr: int, wahl: Dictionary, preis: int, aktion: Callable, zahlbar: bool, gesperrt: bool, wahl2: String = "") -> void:
	_preis_zeile(tr("Stufe %d – eine wählen") % nr, preis, zahlbar, not gesperrt)
	var n := wahl.size()
	var w := floorf((BREITE - 2.0 * PAD - KACHEL_LUECKE * (n - 1)) / float(n))
	var h := 36.0 if nr == 3 else 30.0
	var x := floorf((BREITE - (w * n + KACHEL_LUECKE * (n - 1))) / 2.0)
	for kennung: String in wahl:
		var sperre := Werte.stufe_3_sperre(wahl2, kennung) if nr == 3 else ""
		var darf := zahlbar and not gesperrt and sperre == ""
		var zeilen: PackedStringArray = tr(str(KACHEL_NAMEN.get(kennung, wahl[kennung]["name"]))).split("\n")
		var wort := tr(str(SCHLAGWORT.get(str(wahl[kennung].get("art", "")), SCHLAGWORT_3.get(kennung, ""))), "schlagwort")
		var passt := int((Werte.STUFEN_PARTNER.get(wahl2, {}) as Dictionary).get(kennung, 0)) if nr == 3 else 0
		var kenn := Lexikon.kennfarbe(kennung if nr == 2 else "")   # Kennfarbe der Stufe-2-Wahl (STIL.md §8)
		var b := Feld.new()
		Stil.leerer_knopf(b)
		b.position = Vector2(x, _y)
		b.size = Vector2(w, h)
		b.gui_input.connect(_merke_zeiger)
		b.pressed.connect(_kachel_druck.bind(kennung, aktion.bind(zelle, kennung), darf))
		b.malen = func(ci: Button):
			var offen := _tipp_offen == kennung
			var dr := ci.is_hovered() or offen
			Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), dr, Stil.HOLO, Color(kenn, 1.0 if dr else (0.75 if darf else 0.3)))
			ci.draw_rect(Rect2(6.0, 2.0, ci.size.x - 9.0, 1.0), Color(kenn, 0.9 if darf else 0.3))   # Leiste in der Kennfarbe
			var farbe := (Color.WHITE if dr else HELL) if darf else AUS
			var oben := 8.0 if zeilen.size() > 1 else 12.0   # einzeilige Namen mittig im Namensfeld
			for i in zeilen.size():
				Stil.schreibe_mittig(ci, Vector2(ci.size.x / 2.0, oben + i * 8.0), zeilen[i], Stil.KLEIN, farbe)
			Stil.schreibe_mittig(ci, Vector2(ci.size.x / 2.0, 24.0), wort, Stil.KLEIN, BLASS if darf else AUS)
			if passt != 0 and ZEIGE_PASST:
				_marke(ci, Vector2(ci.size.x / 2.0, 31.0), passt > 0)
		add_child(b)
		_truppen_knoepfe.append(b)
		_tipps[kennung] = {"feld": b, "inhalt": _tipp_inhalt(typ, kennung, nr, wahl2, preis, darf), "farbe": kenn}
		x += w + KACHEL_LUECKE
	_y += h + ABSTAND


## Name in der Holo-Schrift; ist er dafür zu lang (sie läuft breiter als VT323), in VT323 – der Preis bleibt frei.
static func _name(ci: CanvasItem, ort: Vector2, text: String, platz: float, farbe: Color, groesse: int = Stil.KLEIN) -> void:
	if Stil.titel_breite(text, groesse) <= platz:
		Stil.titel(ci, ort, text, groesse, farbe)
	else:
		Stil.schreibe(ci, ort, text, groesse, farbe)


## Marke der Stufe 3: passt gut zur Stufe-2-Wahl = grüne Raute, passt schlecht = rotes Kreuz (Form und Farbe).
static func _marke(ci: CanvasItem, mitte: Vector2, gut: bool) -> void:
	var o := (mitte - Vector2(2.5, 2.5)).round()
	var farbe := PASST_GUT if gut else Stil.ROT
	ci.draw_rect(Rect2(o - Vector2.ONE, Vector2(7, 7)), Color(farbe, 0.22))
	for y in 5:
		for x in 5:
			if (absi(x - 2) + absi(y - 2) <= 2) if gut else (x == y or x == 4 - y):
				ci.draw_rect(Rect2(o + Vector2(x, y), Vector2.ONE), farbe)


## Eine Zeile mit Überschrift links und dem Preisschild rechts.
func _preis_zeile(titel: String, preis: int, zahlbar: bool, offen: bool) -> void:
	_texte.append(["preis", _y + 5.0, titel, str(preis), zahlbar, offen])
	_y += 13.0


## Nach dem Kauf: die gewählte Karte als kurze Plakette (Name und Halbsatz); der volle Text im Tooltip.
func _plakette(typ: String, kennung: String, nr: int, wahl2: String = "") -> void:
	var e: Dictionary = Werte.STUFE_2_WAHL[typ].get(kennung, {}) if nr == 2 else Werte.stufe_3_eintrag(typ, kennung)
	if e.is_empty():
		return
	var titel := tr(str(e["name"]))
	var halbsatz := tr(str(HALBSATZ.get(kennung, "")))
	var b := Feld.new()
	Stil.leerer_knopf(b)
	b.position = Vector2(PAD, _y)
	b.size = Vector2(BREITE - 2.0 * PAD, 20)
	b.gui_input.connect(_merke_zeiger)
	var schluessel := "plakette%d" % nr
	var kenn := Lexikon.kennfarbe(kennung if nr == 2 else wahl2)   # Stufe 3 trägt die Kennfarbe der Stufe-2-Wahl
	b.pressed.connect(func() -> void: _tipp_fest = "" if _tipp_fest == schluessel else schluessel)
	b.malen = func(ci: Button):
		var dr := ci.is_hovered() or _tipp_offen == schluessel
		Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), dr, Stil.HOLO, Color(kenn, 1.0 if dr else 0.8))
		ci.draw_rect(Rect2(2.0, 5.0, 2.0, ci.size.y - 8.0), kenn)
		var marke := tr("Stufe %d") % nr
		_name(ci, Vector2(7.0, 5.0), titel, ci.size.x - 14.0 - Stil.breite(marke, Stil.KLEIN), Color.WHITE)
		Stil.schreibe(ci, Vector2(ci.size.x - 5.0 - Stil.breite(marke, Stil.KLEIN), 6.0), marke, Stil.KLEIN, BLASS)
		Stil.schreibe(ci, Vector2(7.0, 14.0), halbsatz, Stil.KLEIN, BLASS)
	add_child(b)
	_tipps[schluessel] = {"feld": b, "inhalt": _tipp_inhalt(typ, kennung, nr, wahl2, 0, false), "farbe": kenn}
	_y += 20.0 + ABSTAND - 1.0


## Namen der Karten der anderen Stufe, die zu `kennung` gut (1) bzw. schlecht (-1) passen.
func _partner(typ: String, kennung: String, nr: int, wert: int) -> String:
	var namen: Array = []
	if nr == 2:
		var reihe: Dictionary = Werte.STUFEN_PARTNER.get(kennung, {})
		for f: String in reihe:
			if int(reihe[f]) == wert:
				namen.append(tr(str(Werte.stufe_3_eintrag(typ, f).get("name", f))))
	else:
		for w: String in Werte.STUFE_2_WAHL[typ]:
			if int((Werte.STUFEN_PARTNER.get(w, {}) as Dictionary).get(kennung, 0)) == wert:
				namen.append(tr(str(Werte.STUFE_2_WAHL[typ][w]["name"])))
	return ", ".join(PackedStringArray(namen))


## Der volle Text einer Karte: [[Zeile, Farbe], …].
func _tipp_inhalt(typ: String, kennung: String, nr: int, wahl2: String, preis: int, darf: bool) -> Array:
	var e: Dictionary = Werte.STUFE_2_WAHL[typ].get(kennung, {}) if nr == 2 else Werte.stufe_3_eintrag(typ, kennung)
	var kopf := tr(str(e["name"]))
	if e.has("art"):
		kopf += " · " + tr(str(SCHLAGWORT[e["art"]]), "schlagwort")
	var aus: Array = [[kopf, Stil.LEUCHT], [tr(str(e["text"])), HELL]]
	# Kombinationen („Stark mit / Schwach mit / Passt zu“) verrät das Spiel nicht mehr – der Spieler
	# entdeckt sie selbst; erklärt bleiben sie in der Übersicht [I]
	if nr == 2:
		aus.append([tr(Werte.STUFE_2_GRUND_TEXT), BLASS])
	if nr == 3 and Werte.stufe_3_sperre(wahl2, kennung) != "":
		aus.append([tr(Werte.stufe_3_sperre(wahl2, kennung)), Stil.ROT])
	if preis > 0 and darf and Touch.noetig():
		aus.append([tr("Noch einmal tippen: kaufen"), Stil.GOLD])
	return aus


## Kam der letzte Druck vom Finger? (Godot macht aus einem Tipp einen nachgemachten Mausklick.)
func _merke_zeiger(ereignis: InputEvent) -> void:
	if ereignis is InputEventMouseButton and (ereignis as InputEventMouseButton).pressed:
		_vom_finger = ereignis.device == InputEvent.DEVICE_ID_EMULATION


## Maus: ein Klick kauft (der Tooltip stand schon beim Drüberfahren). Finger: erster Tipp zeigt ihn, zweiter kauft.
func _kachel_druck(kennung: String, kaufen: Callable, darf: bool) -> void:
	if _vom_finger and (not darf or _tipp_fest != kennung):
		_tipp_fest = kennung
		return
	if darf:
		_tipp_fest = ""
		kaufen.call()


## Welcher Tooltip gilt gerade: die Kachel unter der Maus, sonst die angetippte. Nach einem Fingertipp zählt nur die
## angetippte – ein stehen gebliebener Mauszeiger darf sie nicht verdrängen.
func _tipp_weiter() -> void:
	var offen := _tipp_fest if _vom_finger and _tipps.has(_tipp_fest) else ""
	for schluessel: String in _tipps:
		if offen != "":
			break
		var feld: Control = _tipps[schluessel]["feld"]
		if is_instance_valid(feld) and Rect2(Vector2.ZERO, feld.size).has_point(feld.get_local_mouse_position()):
			offen = schluessel
	if offen == "" and _tipps.has(_tipp_fest):
		offen = _tipp_fest
	_tipp_offen = offen
	if offen == "":
		_tipp.visible = false
		return
	_tipp.farbe = _tipps[offen]["farbe"]
	_tipp.zeige(_tipps[offen]["inhalt"])
	# neben das Menü, auf der Seite mit Platz, auf Höhe der Kachel – nie aus dem Bild
	var sk := scale.x
	var rechts := position.x + (size.x + 3.0 + _tipp.size.x) * sk <= 1270.0
	var feld: Control = _tipps[offen]["feld"]
	var oben := feld.position.y
	oben -= maxf(0.0, (position.y + (oben + _tipp.size.y) * sk - 712.0) / sk)
	oben = maxf(oben, (8.0 - position.y) / sk)
	_tipp.position = Vector2(size.x + 3.0 if rechts else -_tipp.size.x - 3.0, oben).round()


## Stufe 3: die Fähigkeiten nebeneinander (zwei oder drei). wahl: {kennung: {name, text, stark, schwach}}
func _faehigkeiten(wahl: Dictionary, preis: int, aktion: Callable, zahlbar: bool, gesperrt: bool) -> void:
	var n := wahl.size()
	var w := floorf((BREITE - 2.0 * PAD - ABSTAND * (n - 1)) / float(n))
	var h := 0.0
	for kennung: String in wahl:
		var e: Dictionary = wahl[kennung]
		h = maxf(h, _karten_hoehe(tr(str(e["text"])), e["stark"], e["schwach"], w))
	var x := PAD
	for kennung: String in wahl:
		var e: Dictionary = wahl[kennung]
		var b := _karte(Rect2(Vector2(x, _y), Vector2(w, h)), tr(str(e["name"])), preis, tr(str(e["text"])), e["stark"], e["schwach"],
			aktion.bind(zelle, kennung), zahlbar, gesperrt)
		_truppen_knoepfe.append(b)
		x += w + ABSTAND
	_y += h + ABSTAND


## Formturm: der ganze Ausbaubaum, je Stufe eine Zeile mit drei Kacheln. Gekauftes leuchtet in der Kennfarbe der
## Stufe-2-Wahl, die nächste Stufe ist kaufbar, die späteren stehen blass da. Karten, die gut zur Wahl darüber passen,
## haben eine helle Leitung nach oben, alle anderen sind gedämpft. Der volle Text steht im Tooltip.
const TURM_NAMEN := {
	"schwer": "Schwere\nMunition", "doppelschuss": "Doppel-\nschuss", "doppelstrahl": "Doppel-\nstrahl", "durchschlag": "Durch-\nschlag", "thermo": "Thermo-\nschock",
	"laehmung": "Frost-\nlähmung", "instand": "Instand-\nsetzung", "weitbereich": "Weit-\nbereich", "schutzpuls": "Schutz-\npuls", "verstaerker": "Verstärker",
	"schockfrost": "Schock-\nfrost", "einsatz": "Einsatz-\nfunk", "schnell": "Schnell-\nladung", "gatling": "Gatling-\nKranz", "krater": "Krater-\nmacher",
	"salve": "Salven-\nführer", "orbital": "Orbital-\nlanze", "laserzaun": "Laserzaun", "fokus": "Fokus-\nstrahl", "speicher": "Kälte-\nspeicher",
	"wiederaufbereiter": "Wieder-\naufbereiter", "entzug": "Entzugs-\npuls", "munition": "Heil-\nmunition", "kommando": "Kommando-\nzentrale", "stoersender": "Stör-\nsender", "netz": "Fabriknetz",
}

func _turm_baum(art: String, stufe: int, preise: Array[int], zahlbar: bool, bauphase: bool, mit_4: bool) -> void:
	var k: Karte = spiel.karte
	var gewaehlt := ["", "", str(k.turm_wahl2.get(zelle, "")) if stufe >= 2 else "", str(k.turm_faehigkeit.get(zelle, "")) if stufe >= 3 else "",
		str(k.turm_stufe4.get(zelle, "")) if stufe >= 4 else ""]
	var kenn2 := Color(Werte.TURM_KENNFARBE.get(str(Werte.turm_stufe_2_eintrag(art, gewaehlt[2]).get("kenn", "")), "c7f5ff"))
	var w := floorf((BREITE - 2.0 * PAD - KACHEL_LUECKE * 2.0) / 3.0)
	for nr in ([2, 3, 4] if mit_4 else [2, 3]):
		var wahl: Dictionary = [Werte.TURM_STUFE_2_WAHL[art], Werte.turm_stufe_3(art), Werte.TURM_STUFE_4_WAHL[art]][nr - 2]
		var dran: bool = nr == stufe + 1
		if nr == 2 and stufe >= 2 and gewaehlt[2] == "":   # Turm aus einem alten Stand
			_zeile(tr("Stufe 2: %s") % tr(str(Werte.TURM_STUFE_2[art]["text"])), Stil.KLEIN, Stil.LEUCHT)
			continue
		if dran:
			_preis_zeile(tr("Stufe %d – eine wählen") % nr, preise[nr - 2], zahlbar, bauphase)
		else:
			_y += 7.0
		var x := PAD
		for kennung: String in wahl:
			var e: Dictionary = wahl[kennung]
			var hat: bool = gewaehlt[nr] == kennung
			var darf: bool = dran and zahlbar and bauphase
			var vor: String = gewaehlt[nr - 1]
			var passt := vor != "" and Werte.turm_passt(vor, kennung)
			var blass: bool = not hat and (nr <= stufe or (vor != "" and not passt))
			var kenn := Color(str(Werte.TURM_KENNFARBE[e["kenn"]])) if nr == 2 else (kenn2 if gewaehlt[2] != "" else Stil.HOLO_HELL)
			var zeilen: PackedStringArray = tr(str(TURM_NAMEN.get(kennung, str(e["name"]).replace(" ", "\n")))).split("\n")
			var b := Feld.new()
			Stil.leerer_knopf(b)
			b.position = Vector2(x, _y)
			b.size = Vector2(w, 24.0)
			b.gui_input.connect(_merke_zeiger)
			b.pressed.connect(_kachel_druck.bind(kennung, spiel.werte_auf.bind(zelle, kennung), darf))
			b.malen = func(ci: Button):
				var dr := ci.is_hovered() or _tipp_offen == kennung
				Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), dr or hat, Stil.HOLO, Color(kenn, 1.0 if dr or hat else (0.75 if darf and not blass else 0.3)))
				ci.draw_rect(Rect2(6.0, 2.0, ci.size.x - 9.0, 1.0), Color(kenn, 0.95 if hat or (dran and not blass) else 0.3))
				if passt or (hat and vor != ""):   # Leitung zur Wahl darüber
					ci.draw_rect(Rect2(roundf(ci.size.x / 2.0) - 1.0, -4.0, 2.0, 4.0), Color(kenn2 if gewaehlt[2] != "" else Stil.HOLO_HELL, 0.95 if nr <= stufe + 1 else 0.5))
				var farbe := Color.WHITE if hat or dr else (AUS if blass or not dran or not darf else HELL)
				var oben := 9.0 if zeilen.size() > 1 else 13.0
				for i in zeilen.size():
					Stil.schreibe_mittig(ci, Vector2(ci.size.x / 2.0, oben + i * 8.0), zeilen[i], Stil.KLEIN, Color(farbe, farbe.a * (0.7 if blass else 1.0)))
			add_child(b)
			if dran:
				_truppen_knoepfe.append(b)
			_tipps[kennung] = {"feld": b, "inhalt": _turm_tipp(art, nr, e, vor, kennung, darf), "farbe": kenn}
			x += w + KACHEL_LUECKE
		_y += 24.0 + ABSTAND


## Tooltip einer Karte im Ausbaubaum eines Formturms: [[Zeile, Farbe], …].
func _turm_tipp(art: String, nr: int, e: Dictionary, vor: String, kennung: String, darf: bool) -> Array:
	var aus: Array = [[tr("Stufe %d") % nr + " · " + tr(str(e["name"])), Stil.LEUCHT], [tr(str(e["text"])), HELL]]
	if nr == 2:
		aus.append([tr(str(Werte.TURM_STUFE_2_GRUND_TEXT[art])), BLASS])
	if e.has("s3"):
		aus.append([tr("Aus Stufe 3: %s") % tr(str(e["s3"])), BLASS])
	aus.append(["+ " + tr(str(e["stark"])), PASST_GUT])
	aus.append(["– " + tr(str(e["schwach"])), BLASS])
	if vor != "" and Werte.turm_passt(vor, kennung):
		aus.append([tr("Passt gut zu deiner Wahl darüber."), PASST_GUT])
	if darf and Touch.noetig():
		aus.append([tr("Noch einmal tippen: kaufen"), Stil.GOLD])
	return aus


func _baue() -> void:
	if _ist_mg(zelle):
		_baue_mg()
	elif _ist_turm(zelle) and str(spiel.karte.turm_art.get(zelle, "")) == "pliplop":
		_baue_pliplop()
	elif _ist_turm(zelle) and str(spiel.karte.turm_art.get(zelle, "")) == "truppen" and spiel.truppenturm.an():
		_baue_truppenturm()
	elif _ist_turm(zelle):
		_baue_turm()
	elif _ist_generator(zelle):
		_baue_generator()
	elif spiel.fabriken.has(zelle):
		_baue_fabrik()


func _baue_generator() -> void:
	var offen: bool = spiel.karte.kuppeln.filter(func(k): return k[2] == zelle).is_empty()
	var hof: Array = spiel.karte.hof_von(zelle)
	var stufe := Werte.zitadelle_stufe(hof.size()) if not hof.is_empty() else 0
	var stand := "generator|%s|%d" % [offen, stufe]
	if stand == _stand:
		return
	_stand = stand
	_leeren()
	_kopf(tr("Schildgenerator"), tr("Zitadelle %s") % ["", "I", "II", "III"][stufe] if stufe > 0 else "")   # sprache: fest (römische Ziffern)
	_stats_zeile()
	_zeile(tr("Kuppel über der Zitadelle: Truppen darunter nehmen %d %% weniger Schaden, Steine prallen ab.") % roundi(Werte.KUPPEL_SCHUTZ * 100), Stil.KLEIN, HELL)
	if offen:
		_zeile(tr("Kuppel aus: Der Ring ist offen."), Stil.KLEIN, Stil.WARN)
	elif stufe < 3:
		_zeile(tr("Ausbauen: Ring eine Kachel weiter nach außen ziehen, alten Ring abreißen – die Kuppel wächst mit (Stufe III ab Welle %d).") % Werte.ZITADELLE_III_AB_WELLE, Stil.KLEIN, BLASS)
	_fertig()


func _baue_fabrik() -> void:
	var f: Dictionary = spiel.fabriken[zelle]
	var stufe := int(f.get("stufe", 0))
	var bauphase: bool = spiel.ausbau_moeglich()   # Bauphase – oder die letzte Runde, dort geht Ausbauen auch während des Angriffs
	var preise: Array[int] = Werte.KOSTEN_BATTERIE_STUFE if f["typ"] == "pilot" else Werte.kosten_stufen()   # je Anführer
	var naechste := stufe < preise.size()
	var kann_zahlen: bool = naechste and spiel.budget >= preise[stufe]
	var stand := "%s|%d|%s|%s|%s|%s|%d|%d|%s|%s|%d" % [f["typ"], stufe, bauphase, kann_zahlen, spiel.schilde.size(), f.get("ziel", "erste"), spiel.zugewiesen(zelle).size(), spiel.budget / 20,
		f.get("wahl2", ""), f.get("faehigkeit", ""), spiel.stufenwerk.zugewiesene_tuerme(zelle).size()]
	stand += spiel.namhaft.stand(zelle)   # Marken und Name
	stand += "|%s" % str(f.get("plus_truppe", false))   # Sonde 7: +1 Truppe
	if f["typ"] == "pilot":
		stand += "|%s|%d" % [spiel.batterie_neben(zelle), spiel.batterie_neben_stufe(zelle)]
	if stand == _stand:
		return
	_stand = stand
	_leeren()
	var v2: bool = Werte.v2(str(f["typ"])) and not spiel.brakk_modus   # Stufen v2
	var vier: bool = v2 and (stufe == 1 or stufe == 2 or (stufe == 0 and Werte.fabrik_direkt_stufe_2()))
	if not v2 and stufe == 2 and f["typ"] != "pilot" and (Werte.STUFE_3[f["typ"]] as Dictionary).size() > 2:
		BREITE = BREITE_DREI
	if f["typ"] == "pilot":
		_baue_batterie(stufe, bauphase, naechste, kann_zahlen)
		_fertig()
		return
	var d: Dictionary = Werte.EINHEITEN[f["typ"]]
	_kopf(tr("%s-Fabrik") % tr(str(d["name"])), tr("Stufe %d") % stufe)
	_stats_zeile()
	var nh_abzeichen: String = spiel.namhaft.abzeichen(zelle)
	if nh_abzeichen != "":
		_zeile(nh_abzeichen, Stil.KLEIN, Stil.GOLD if spiel.namhaft.elite_frei(zelle) else Stil.LEUCHT)   # namhafte Truppe
	var ziel := str(f.get("ziel", "erste"))
	var zw: Array = []
	for m: Array in [["erste", tr("Erste")], ["letzte", tr("Letzte")], ["staerkste", tr("Stärkste", "zielwahl")]]:
		zw.append([m[1], ziel == m[0], spiel.setze_zielmodus.bind(zelle, m[0])])
	_chips(tr("Ziel", "zielwahl"), zw)
	var n_zu: int = spiel.zugewiesen(zelle).size()
	_zeile(tr("Stellungen: frei (ziehen = zuweisen)") if n_zu == 0 else tr("Stellungen: %d zugewiesen") % n_zu, Stil.KLEIN, BLASS)
	if str(f.get("faehigkeit", "")) == "besatzung":
		var n_tuerme: int = spiel.stufenwerk.zugewiesene_tuerme(zelle).size()
		_zeile(tr("Türme: keiner (ziehen = zuweisen)") if n_tuerme == 0 else tr("Türme: %d besetzt") % n_tuerme, Stil.KLEIN, Stil.GOLD if n_tuerme == 0 else BLASS)
	if stufe == 0 and not spiel.brakk_modus:   # im Brakk-Mode bestimmen die Ringe die Truppe
		var tw: Array = []
		for typ: String in Werte.FABRIK_EINHEITEN:
			tw.append([tr(str(Werte.EINHEITEN[typ]["name"])), typ == f["typ"], spiel.stelle_um.bind(zelle, typ), typ == f["typ"]])
		_chips("", tw, true)   # ohne Überschrift: passen so in eine Zeile
		if not bauphase:
			_zeile(tr("In der Welle gilt das Umstellen für die nächste Truppe."), Stil.KLEIN, BLASS)
	if Werte.fabrik_direkt_stufe_2():   # Sonde 7 – ohne Spezialisierung
		_pfad([tr("Grund"), tr("Stufe 2"), tr("Fähigkeit")] + ([tr("Elite")] if Werte.fabrik_max_stufe() >= 4 else []), maxi(1, stufe))
	else:
		_pfad([tr("Grund"), tr("Spezial"), tr("Stufe 2"), tr("Fähigkeit")] + ([tr("Elite")] if Werte.fabrik_max_stufe() >= 4 else []), stufe + 1)   # Stufe 4
	if v2 and str(f.get("wahl2", "")) != "":
		_plakette(str(f["typ"]), str(f["wahl2"]), 2)   # unter der Stufenleiste, wie die Plakette der Stufe 3
	if spiel.brakk_modus:
		# im Brakk-Mode keine Ausbauten – Truppe und Stufe kommen über Brakks Ringfelder
		var ring := str(f.get("ring", ""))
		_zeile(tr("Im Feld des Rings: baut %s auf Stufe %d.") % [tr(str(d["name"])), stufe] if ring != "" else tr("Brakk-Modus: keine Ausbauten. Ein Ringfeld (Lichtterminal an der Basis, [C] in der Bauphase) gibt Fabriken Truppe und Stufe."), Stil.KLEIN, Stil.LEUCHT)
	elif vier and stufe <= 1:
		var preis_2: int = Werte.preis_direkt_stufe_2() if stufe == 0 else preise[1]
		var zahlbar_2: bool = spiel.budget >= preis_2
		_kacheln(str(f["typ"]), 2, Werte.STUFE_2_WAHL[f["typ"]], preis_2, spiel.werte_auf, zahlbar_2, not bauphase)
	elif vier:
		_kacheln(str(f["typ"]), 3, Werte.stufe_3(str(f["typ"])), preise[2], spiel.werte_auf, kann_zahlen, not bauphase, str(f.get("wahl2", "")))
	elif stufe == 0 and Werte.fabrik_direkt_stufe_2():
		# Sonde 7 – ohne Spezialisierung gleich auf Stufe 2
		var pd := Werte.preis_direkt_stufe_2()
		var zahlbar_d: bool = spiel.budget >= pd
		_upgrade_knopf = _karte_breit(tr("Stufe 2"), pd, tr("Bleibt bei %s. %s") % [tr(str(d["name"])), tr(str(Werte.STUFE_2[f["typ"]]["text"]))],
			spiel.werte_auf.bind(zelle), zahlbar_d, not bauphase or not zahlbar_d)
	elif stufe == 0:
		var spezial_text := tr("Bleibt bei %s und hält drei statt zwei Truppen. Umstellen geht danach nicht mehr.")
		_upgrade_knopf = _karte_breit(tr("Spezialisieren"), preise[0], spezial_text % tr(str(d["name"])),
			spiel.werte_auf.bind(zelle), kann_zahlen, not bauphase or not kann_zahlen)
	elif stufe == 1:
		_upgrade_knopf = _karte_breit(tr("Stufe 2"), preise[1], tr(str(Werte.STUFE_2[f["typ"]]["text"])), spiel.werte_auf.bind(zelle), kann_zahlen, not bauphase or not kann_zahlen)
	elif stufe == 2:
		_faehigkeiten(Werte.STUFE_3[f["typ"]], preise[2], spiel.werte_auf, kann_zahlen, not bauphase or not kann_zahlen)
	else:
		if v2:
			_plakette(str(f["typ"]), str(f.get("faehigkeit", "")), 3, str(f.get("wahl2", "")))
		else:
			var w3: Dictionary = Werte.stufe_3_eintrag(str(f["typ"]), str(f.get("faehigkeit", "")))
			_karte_breit(tr(str(w3["name"])), 0, tr(str(w3["text"])), null, true, true, true, w3["stark"], w3["schwach"])
		if stufe == 3 and naechste:   # Stufe 4 – Elite (Sonde 7)
			var nh_frei: bool = spiel.namhaft.elite_frei(zelle)   # Elite nur mit namhafter Truppe
			if not nh_frei:
				_gesperrt(tr("Elite"), tr("braucht eine namhafte Truppe"), [{"name": "Elite", "text": Werte.elite_text()}])
			else:
				_upgrade_knopf = _karte_breit(tr("Elite"), preise[3], tr("Die Truppe wird zur Elite: %s, größer, golden.") % Werte.elite_text() + spiel.namhaft.elite_zusatz(str(f["typ"])), spiel.werte_auf.bind(zelle), kann_zahlen, not bauphase or not kann_zahlen)
		elif stufe >= 4:
			_zeile(tr("Elite: %s.") % Werte.elite_text() + spiel.namhaft.elite_zusatz(str(f["typ"])), Stil.KLEIN, Stil.GOLD)
	if Werte.truppen_fest() > 0 and not spiel.brakk_modus:   # Sonde 7: +1 Truppe, unabhängig von den Stufen
		if bool(f.get("plus_truppe", false)):
			_zeile(tr("Hält zwei Truppen."), Stil.KLEIN, Stil.LEUCHT)
		else:
			var pp: int = Werte.SONDE7_PLUS_TRUPPE_PREIS
			var zahlbar_p: bool = spiel.budget >= pp
			_karte_breit(tr("+1 Truppe"), pp, tr("Die Fabrik hält zwei Truppen statt einer."), spiel.kaufe_plus_truppe.bind(zelle), zahlbar_p, not bauphase or not zahlbar_p)
	if naechste and not bauphase:
		_zeile(tr("Ausbauen geht nur zwischen den Wellen."), Stil.KLEIN, BLASS)
	_fertig()


## Turm: Stufe 2 fest, Stufe 3 eine von zwei Fähigkeiten (wie bei den Fabriken).
func _baue_turm() -> void:
	var k: Karte = spiel.karte
	var art: String = k.turm_art.get(zelle, "geschuetz")
	var stufe := int(k.turm_stufe.get(zelle, 1))
	var bauphase: bool = spiel.ausbau_moeglich()
	var preise: Array[int] = Werte.kosten_turm_stufen()   # Preise und höchste Stufe je Anführer
	var naechste := stufe < Werte.turm_max_stufe()
	var kann_zahlen: bool = naechste and spiel.budget >= preise[stufe - 1]
	var besatzung: Array = spiel.stufenwerk.turm_text(zelle)
	var wahl4: bool = spiel.stufe4_wahl_an(art)   # Stufe 4 = eine Verwandlung
	var grenze4: String = spiel.turm_stufe4.grenze_hindernis(zelle) if wahl4 and stufe == 3 else ""
	var s4 := str(k.turm_stufe4.get(zelle, "")) if stufe >= 4 else ""
	var zaun_text: String = spiel.turm_stufe4.zaun.knopf_text(zelle) if s4 == "laserzaun" else ""
	var stand := "turm|%s|%d|%s|%s|%s|%s|%s|%s|%s" % [art, stufe, bauphase, kann_zahlen, k.turm_aktiv(zelle), "/".join(PackedStringArray(besatzung)), grenze4, s4, zaun_text]
	if stand == _stand:
		return
	_stand = stand
	_leeren()
	var baum: bool = spiel.stufe2_wahl_an(art)
	if baum or stufe == 2 and Werte.turm_stufe_3(art).size() > 2:
		BREITE = BREITE_DREI
	var d: Dictionary = Werte.TURMARTEN[art]
	_kopf(tr(str(d["name"])), tr("Stufe %d") % stufe)
	_zeile(tr(str(d["text"])), Stil.KLEIN, BLASS)
	_stats_zeile()
	if not k.turm_aktiv(zelle):
		_zeile(tr("Schweigt gerade: Stütze fehlt oder lahmgelegt."), Stil.KLEIN, Stil.WARN)
	_zeile(tr("Turmleben %d · auf 0 schweigt er %d s") % [roundi(k.turm_leben(zelle)), roundi(Werte.TURM_LAHM_SEK)], Stil.KLEIN, BLASS)
	for i in besatzung.size():
		_zeile(str(besatzung[i]), Stil.KLEIN, Stil.LEUCHT if i == 0 else BLASS)
	var name4 := tr(str(Werte.stufe4_eintrag(art, s4).get("name", "Stufe 4"))).split(" ")[0].split("-")[0] if s4 != "" else (tr("Wandel") if wahl4 else tr("Stufe 4"))
	if not baum:
		_pfad([tr("Stufe 1"), tr("Stufe 2"), tr("Fähigkeit")] + ([name4] if Werte.turm_max_stufe() >= 4 else []), stufe)   # Stufe 4
	if baum:
		_turm_baum(art, stufe, preise, kann_zahlen and grenze4 == "", bauphase, wahl4)
		if grenze4 != "":
			_gesperrt(tr("Stufe 4"), tr("schon %d dieser Art gebaut") % Werte.STUFE_4_JE_ART)
		if zaun_text != "":
			_karte_breit(tr("Zaun ausrichten"), 0, zaun_text, spiel.turm_stufe4.zaun.beginne.bind(zelle), true, not bauphase)
	elif stufe == 1 and naechste:
		_upgrade_knopf = _karte_breit(tr("Stufe 2"), preise[0], tr(str(Werte.TURM_STUFE_2[art]["text"])), spiel.werte_auf.bind(zelle), kann_zahlen, not bauphase or not kann_zahlen)
	elif stufe == 2 and naechste:
		_zeile(tr("Stufe 2: %s") % tr(str(Werte.TURM_STUFE_2[art]["text"])), Stil.KLEIN, Stil.LEUCHT)
		_faehigkeiten(Werte.turm_stufe_3(art), preise[1], spiel.werte_auf, kann_zahlen, not bauphase or not kann_zahlen)
	elif stufe >= 2:
		var w3: Dictionary = Werte.turm_stufe_3(art).get(str(k.turm_faehigkeit.get(zelle, "")), {})
		if not w3.is_empty():
			_karte_breit(tr(str(w3["name"])), 0, tr(str(w3["text"])), null, true, true, true, w3["stark"], w3["schwach"])
		if stufe == 3 and naechste and wahl4:   # die Verwandlungen wie die Stufe-3-Wahl
			var wahl_4: Dictionary = Werte.TURM_STUFE_4_WAHL[art]
			if grenze4 != "":   # schon genug Stufe-4-Türme dieser Art: eine Zeile statt zweier Karten, die niemand kaufen kann
				_gesperrt(tr("Stufe 4"), tr("schon %d dieser Art gebaut") % Werte.STUFE_4_JE_ART, wahl_4.values())
			else:
				_zeile(tr("Stufe 4 – Verwandlung wählen:"), Stil.KLEIN, Stil.GOLD)
				_faehigkeiten(wahl_4, preise[2], spiel.werte_auf, kann_zahlen, not bauphase or not kann_zahlen)
		elif stufe >= 4 and s4 != "":
			var w4 := Werte.stufe4_eintrag(art, s4)
			_karte_breit(tr(str(w4["name"])), 0, tr(str(w4["text"])), null, true, true, true, w4["stark"], w4["schwach"])
			if zaun_text != "":
				_karte_breit(tr("Zaun ausrichten"), 0, zaun_text, spiel.turm_stufe4.zaun.beginne.bind(zelle), true, not bauphase)
		elif stufe == 3 and naechste:   # Stufe 4 – großes Wertepaket (Irrtürmer)
			_upgrade_knopf = _karte_breit(tr("Stufe 4"), preise[2], tr("%s, hält mehr gegen Drohnen aus.") % Werte.turm4_text(), spiel.werte_auf.bind(zelle), kann_zahlen, not bauphase or not kann_zahlen)
		elif stufe >= 4:
			_zeile(tr("Stufe 4: %s.") % Werte.turm4_text(), Stil.KLEIN, Stil.GOLD)
	if naechste and not bauphase:
		_zeile(tr("Ausbauen geht nur zwischen den Wellen."), Stil.KLEIN, BLASS)
	_fertig()


## Truppenturm im Normalmodus – drei Pfade wie Batterie und PliPlop. Turmstufe 2 bis 4 sind die Stufen 1 bis 3 des Hauptpfads.
func _baue_truppenturm() -> void:
	var k: Karte = spiel.karte
	var tt: Truppenturm = spiel.truppenturm
	var stufe := int(k.turm_stufe.get(zelle, 1)) - 1
	var pfad := tt.haupt(zelle)
	var np := tt.neben(zelle)
	var nst := tt.stufe_im(zelle, np) if np != "" else 0
	var bauphase: bool = spiel.ausbau_moeglich()
	var grenze: String = spiel.turm_stufe4.grenze_hindernis(zelle) if stufe == 2 else ""
	var besatzung: Array = spiel.stufenwerk.turm_text(zelle)
	var stand := "tt|%d|%s|%s|%d|%s|%s|%s|%s|%d" % [stufe, pfad, np, nst, bauphase, k.turm_aktiv(zelle), grenze, "/".join(PackedStringArray(besatzung)), spiel.budget / 20]
	if stand == _stand:
		return
	_stand = stand
	_leeren()
	BREITE = BREITE_DREI   # drei Pfadzeilen, in jedem Stand gleich breit
	_kopf(tr("Truppenturm"), tr("Grundform") if stufe == 0 else "%s %d" % [tr(str(Werte.TRUPPENTURM_PFADE[pfad]["name"])), stufe])
	_zeile(tr("Läufe %d · Reichweite %s · Turmleben %d") % [tt.gunner_max(zelle), _z(float(k.turm_wert(zelle, "reichweite"))), roundi(k.turm_leben(zelle))], Stil.KLEIN, BLASS)
	_stats_zeile()
	if not k.turm_aktiv(zelle):
		_zeile(tr("Schweigt gerade: Stütze fehlt oder lahmgelegt."), Stil.KLEIN, Stil.WARN)
	for i in besatzung.size():
		_zeile(str(besatzung[i]), Stil.KLEIN, Stil.LEUCHT if i == 0 else BLASS)
	_pfad_zeilen(Werte.TRUPPENTURM_PFADE, pfad, stufe, np, nst, Werte.kosten_turm_stufen(), Werte.kosten_truppenturm_neben(), Lexikon.truppenturm_stufen, bauphase,
		tr("schon %d dieser Art gebaut") % Werte.STUFE_4_JE_ART if grenze != "" else "", "truppen")
	if (stufe < 3 or nst < Werte.TRUPPENTURM_NEBEN_MAX) and not bauphase:
		_zeile(tr("Ausbauen geht nur zwischen den Wellen."), Stil.KLEIN, BLASS)
	_fertig()


## Ein Ausbau, den es hier nicht mehr gibt: eine Zeile mit Schloss und Grund. Was er gewesen wäre, steht im Tooltip.
func _gesperrt(titel: String, grund: String, eintraege: Array = []) -> void:
	var b := Feld.new()
	Stil.leerer_knopf(b)
	b.position = Vector2(PAD, _y)
	b.size = Vector2(BREITE - 2.0 * PAD, 15.0)
	b.gui_input.connect(_merke_zeiger)
	b.pressed.connect(func() -> void: _tipp_fest = "" if _tipp_fest == titel else titel)
	b.malen = func(ci: Button):
		Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), false, Stil.HOLO, Color(Stil.HOLO_HELL, 0.25))
		_schloss(ci, Vector2(9.0, 7.5))
		var platz := ci.size.x - 20.0 - Stil.breite(grund, Stil.KLEIN) - 8.0
		Stil.schreibe(ci, Vector2(17.0, 7.5), Lexikon._gekuerzt(titel, platz), Stil.KLEIN, BLASS)
		Stil.schreibe(ci, Vector2(ci.size.x - 5.0 - Stil.breite(grund, Stil.KLEIN), 7.5), grund, Stil.KLEIN, AUS)
	add_child(b)
	var inhalt: Array = [["%s – %s: %s" % [titel, tr("gesperrt"), grund], Stil.WARN]]
	for e: Dictionary in eintraege:
		inhalt.append(["%s: %s" % [tr(str(e["name"])), tr(str(e["text"]))], AUS])
	_tipps[titel] = {"feld": b, "inhalt": inhalt, "farbe": Stil.HOLO_HELL}
	_y += 15.0 + ABSTAND


static func _schloss(ci: CanvasItem, mitte: Vector2) -> void:
	Stil.symbol(ci, "schloss", mitte, 1.0, AUS)


## MG-Stellung (Sonde 7) – Ausbau am Nest. Stufe 1 eine von drei, Stufe 2 eine von zwei Richtungen, Stufe 3 die
## Sonderform, die aus beiden folgt. Die Truppe darin ist nur Besatzung.
func _baue_mg() -> void:
	var k: Karte = spiel.karte
	var stufe := int(k.mg_stufe.get(zelle, 0))
	var wahl: Array = k.mg_wahl.get(zelle, [])
	var bauphase: bool = spiel.ausbau_moeglich()
	var naechste := stufe < 3
	var preis: int = Werte.KOSTEN_MG_STUFE[stufe] if naechste else 0
	var kann_zahlen: bool = naechste and spiel.budget >= preis
	var besetzt: bool = k.posten.has(zelle)
	var stoss: bool = spiel.mg_stellung.stoss_an()   # Feuerstoß und Abkühlen (Normalmodus)
	var nest: Array = spiel.mg_stellung.nest_text(zelle) if stoss else []
	var stand := "mg|%d|%s|%s|%s|%s|%s" % [stufe, "|".join(PackedStringArray(wahl)), bauphase, kann_zahlen, besetzt, "/".join(PackedStringArray(nest))]
	if stand == _stand:
		return
	_stand = stand
	_leeren()
	var w := Werte.mg_werte(stufe, wahl, stoss)
	_kopf(tr("MG-Stellung"), tr("Stufe %d") % stufe)
	if stoss:
		_zeile(tr("Feuert in Stößen und kühlt dann ab. Die Truppe darin bringt ihre Art und ihre Stufe-2-Karte mit."), Stil.KLEIN, BLASS)
	else:
		_zeile(tr("Schaden %s alle %s s · Reichweite %s. Die Werte hängen am Nest – jede Truppe darin schießt so.") % [
			Sprache.komma(str(snappedf(float(w["schaden"]), 0.1))), Sprache.komma(str(snappedf(float(w["abklingzeit"]), 0.01))),
			Sprache.komma(str(snappedf(float(spiel.mg_reichweite(zelle)), 0.1)))], Stil.KLEIN, BLASS)
	if not besetzt:
		_zeile(tr("Unbesetzt: Eine Truppe aus einer Fabrik muss hinauf."), Stil.KLEIN, Stil.WARN)
	_stats_zeile()
	for i in nest.size():   # Nest-Ausbau · Truppenart · Karte · Werte
		_zeile(str(nest[i]), Stil.KLEIN, Stil.LEUCHT if i == 0 else BLASS)
	var namen: Array = [tr("Nest")]
	for i in 3:
		var n := tr("Stufe %d") % (i + 1) if i < 2 else tr("Sonder")
		if i < wahl.size():
			var quelle: Dictionary = Werte.mg_ausbau(i, stoss) if i < 2 else Werte.mg_sonder_wahl(wahl, stoss)
			n = tr(str(quelle.get(str(wahl[i]), {}).get("name", n)))
			n = n if stoss and n.length() <= 13 else n.split(" ")[0]   # „Langer Gurt“ ganz
		namen.append(n)
	_pfad(namen, stufe + 1)
	for i in wahl.size():
		var q: Dictionary = Werte.mg_ausbau(i, stoss) if i < 2 else Werte.mg_sonder_wahl(wahl, stoss)
		var e: Dictionary = q.get(str(wahl[i]), {})
		if not e.is_empty():
			_zeile("%s: %s" % [tr(str(e["name"])), tr(str(e["text"]))], Stil.KLEIN, Stil.GOLD if i == 2 else Stil.LEUCHT)
	if naechste:
		var auswahl: Dictionary = Werte.mg_ausbau(stufe, stoss) if stufe < 2 else Werte.mg_sonder_wahl(wahl, stoss)
		_faehigkeiten(auswahl, preis, spiel.werte_auf, kann_zahlen, not bauphase or not kann_zahlen)
		if not bauphase:
			_zeile(tr("Ausbauen geht nur zwischen den Wellen."), Stil.KLEIN, BLASS)
	_fertig()


## PliPlop 3cK (Irrtürmer) – drei Pfade wie bei der Batterie. Turmstufe 2 bis 4 sind die Stufen 1 bis 3 des Hauptpfads.
func _baue_pliplop() -> void:
	var k: Karte = spiel.karte
	var stufe := int(k.turm_stufe.get(zelle, 1))
	var pfad := Werte.pp_pfad(str(k.turm_faehigkeit.get(zelle, "")))   # alte Pfade umgedeutet
	var bauphase: bool = spiel.ausbau_moeglich()
	var preise: Array[int] = Werte.kosten_pliplop_stufen()
	var naechste := stufe < 4
	var tf: Turmfeuer = spiel.turmfeuer
	var np := tf.pp_neben_pfad(zelle)   # Nebenpfad bis Stufe 2
	var nst := tf.pp_neben_stufe(zelle)
	var npreise: Array[int] = Werte.kosten_pliplop_neben()
	var uebernahme: Array = tf.karussell.text(zelle)
	var stand := "pp|%d|%s|%s|%s|%d|%s|%s|%d|%d|%s" % [stufe, pfad, bauphase, k.turm_aktiv(zelle), roundi(float(tf.pp_leben.get(zelle, 0.0)) / 10.0), k.pp_ko.has(zelle),
		np, nst, spiel.budget / 20, "/".join(PackedStringArray(uebernahme))]
	if stand == _stand:
		return
	_stand = stand
	_leeren()
	BREITE = BREITE_DREI   # drei Pfadzeilen, in jedem Stand gleich breit
	var d: Dictionary = Werte.TURMARTEN["pliplop"]
	_kopf(tr(str(d["name"])), tr("Grundform") if stufe == 1 else "%s %d" % [tr(str(Werte.PLIPLOP_TURM[pfad]["name"])), stufe - 1])
	_zeile(tr("Schaden %s alle %s s · Reichweite %s") % [Sprache.komma(str(snappedf(float(k.turm_wert(zelle, "schaden")), 0.1))),
		Sprache.komma(str(snappedf(float(k.turm_wert(zelle, "abklingzeit")), 0.01))), Sprache.komma(str(snappedf(float(k.turm_wert(zelle, "reichweite")), 0.1)))], Stil.KLEIN, BLASS)
	for text: String in uebernahme:
		_zeile(text, Stil.KLEIN, Stil.LEUCHT)
	if bool(tf.pp_werte(zelle).get("halten", false)):   # eigenes Leben, K.o. bis Rundenende (auch als Nebenpfad)
		_zeile(tr("K.o. – steht nächste Runde wieder auf") if k.pp_ko.has(zelle) else tr("Leben %d / %d") % [roundi(float(tf.pp_leben.get(zelle, tf.pp_leben_max(zelle)))), roundi(tf.pp_leben_max(zelle))],
			Stil.KLEIN, Stil.WARN if k.pp_ko.has(zelle) else BLASS)
	_stats_zeile()
	if not k.turm_aktiv(zelle):
		_zeile(tr("Schweigt gerade: lahmgelegt."), Stil.KLEIN, Stil.WARN)
	_pfad_zeilen(Werte.PLIPLOP_TURM, pfad, stufe - 1, np, nst, preise, npreise, Lexikon.pliplop_stufen, bauphase, "", "pliplop")
	if (naechste or nst < Werte.PLIPLOP_NEBEN_MAX) and not bauphase:
		_zeile(tr("Ausbauen geht nur zwischen den Wellen."), Stil.KLEIN, BLASS)
	_fertig()


## Batterie mit Pilotenfabrik. 10.12. (Paul): drei Pfade wie beim PliPlop – erst den Hauptpfad wählen (bis Stufe 3),
## danach ein zweiter Pfad als Nebenpfad bis Stufe 2; der dritte bleibt zu.
func _baue_batterie(stufe: int, bauphase: bool, _naechste: bool, _kann_zahlen: bool) -> void:
	var pfad: String = spiel.batterie_pfad(zelle)
	var np: String = spiel.batterie_neben(zelle)
	var nst: int = spiel.batterie_neben_stufe(zelle)
	var p: Dictionary = Werte.BATTERIE_PFADE.get(pfad, {})
	BREITE = BREITE_DREI   # drei Pfadzeilen, in jedem Stand gleich breit
	_kopf(tr("Batterie"), "%s %d" % [tr(str(p["name"])), stufe] if not p.is_empty() else tr("Grundbatterie"))
	var tf: Turmfeuer = spiel.turmfeuer
	var b: Vector2i = spiel.karte.paar.get(zelle, zelle)
	_zeile(tr("Schaden %s alle %s s · Fläche %s · Reichweite %s") % [_z(tf.batterie_schaden(b)), _z(tf.batterie_takt(b)),
		_z(tf.batterie_radius(b) / Werte.ZELLE), _z(spiel.batterie_reichweite(b) / Werte.ZELLE)], Stil.KLEIN, BLASS)
	_zeile(tr("%d Piloten, %d bemannen sie") % [spiel.truppen_limit(zelle), int(Werte.BATTERIE["plaetze"])], Stil.KLEIN, BLASS)
	_stats_zeile()
	var ziel := str(spiel.fabriken.get(zelle, {}).get("ziel", "dichteste"))
	var zw: Array = []
	for m: Array in [["dichteste", tr("Gruppe")], ["erste", tr("Erste")], ["letzte", tr("Letzte")], ["staerkste", tr("Stärkste", "zielwahl")]]:
		zw.append([m[1], ziel == m[0], spiel.setze_zielmodus.bind(zelle, m[0])])
	_chips(tr("Ziel", "zielwahl"), zw)
	var preise: Array[int] = Werte.KOSTEN_BATTERIE_STUFE
	var npreise: Array[int] = Werte.KOSTEN_BATTERIE_NEBEN
	_pfad_zeilen(Werte.BATTERIE_PFADE, pfad, stufe, np, nst, preise, npreise, func(name: String, _haupt: bool) -> Array:
		return (Werte.BATTERIE_PFADE[name]["stufen"] as Array).map(func(st: Dictionary) -> Array: return [tr(str(st["name"])), tr(str(st["text"]))]), bauphase, "", "batterie")
	if spiel.batterie_im(zelle, "bodenpersonal") >= 3:
		var hat: bool = spiel.schilde.has(spiel.karte.paar[zelle])
		var knopf := _karte_breit(tr("Schild neu ziehen") if hat else tr("Schild ziehen"), 0,
			tr("Von Erdwall zu Erdwall, gerade. Steht nur, solange die Batterie voll bemannt und nicht ausgefallen ist."),
			spiel.waehle_schildfeld.bind(zelle), true, not bauphase)
		_truppen_knoepfe.append(knopf)
	if not bauphase and (stufe < preise.size() or nst < Werte.BATTERIE_NEBEN_MAX):
		_zeile(tr("Ausbauen geht nur zwischen den Wellen."), Stil.KLEIN, BLASS)


## Pfade eines Bauwerks als Zeilen (Batterie, PliPlop, Truppenturm): ein Hauptpfad bis Stufe 3, ein Nebenpfad bis NEBEN_MAX, der dritte
## bleibt zu. sperre: warum es die nächste Hauptstufe hier nicht gibt ("" = frei). stufen_von(Pfad, als Hauptpfad) -> [[Name, Text], …] je Stufe, schon übersetzt.
func _pfad_zeilen(pfade: Dictionary, haupt: String, stufe: int, np: String, nst: int, preise: Array[int], npreise: Array[int],
		stufen_von: Callable, bauphase: bool, sperre: String = "", art: String = "") -> void:
	if stufe == 0:
		_zeile(tr("Wähle den Hauptpfad, er geht bis Stufe 3."), Stil.KLEIN, HELL)
	elif nst == 0:
		_zeile(tr("Dazu ein Nebenpfad bis Stufe 2. Der dritte Pfad bleibt zu."), Stil.KLEIN, HELL)
	for name: String in pfade:
		var ist_haupt := stufe == 0 or name == haupt
		var rolle := "offen" if stufe == 0 else ("haupt" if ist_haupt else ("neben" if name == np and nst > 0 else ("frei" if nst == 0 else "zu")))
		var hat := stufe if ist_haupt else (nst if rolle == "neben" else 0)
		var preisliste: Array[int] = preise if ist_haupt else npreise
		var preis: int = preisliste[hat] if rolle != "zu" and hat < preisliste.size() else 0
		var b := _pfad_zeile(name, pfade[name], stufen_von.call(name, ist_haupt), rolle, hat, preis,
			spiel.werte_auf.bind(zelle, name if ist_haupt else "neben:" + name), bauphase, sperre if ist_haupt and stufe > 0 else "",
			tr(str(Werte.pfad_kreuz(art, haupt, name).get("text", ""))) if rolle in ["neben", "frei"] and spiel.turm_pfade.an() else "")
		if stufe == 0:
			_truppen_knoepfe.append(b)
		elif ist_haupt:
			_upgrade_knopf = b


const NEBEN_MAX := Werte.BATTERIE_NEBEN_MAX   # gilt ebenso für den PliPlop (PLIPLOP_NEBEN_MAX)
const PFAD_ROLLE := {"haupt": "Hauptpfad", "neben": "Nebenpfad", "frei": "als Nebenpfad", "zu": "gesperrt", "offen": ""}

## Ein Ausbaupfad als Zeile: Name, Stufenfelder und Rolle, darunter die nächste Stufe mit Preis. Die ganze Zeile kauft.
## rolle: "offen" (noch kein Hauptpfad), "haupt", "neben", "frei" (als Nebenpfad möglich), "zu". Der Tooltip nennt alle Stufen.
func _pfad_zeile(kennung: String, e: Dictionary, stufen: Array, rolle: String, hat: int, preis: int, aktion: Callable, bauphase: bool, sperre: String = "", kreuz: String = "") -> Button:
	var grenze := stufen.size() if rolle in ["haupt", "offen"] else (0 if rolle == "zu" else NEBEN_MAX)
	var farbe := Color(str(e["farbe"]))
	var zahlbar: bool = preis > 0 and spiel.budget >= preis
	var darf := zahlbar and bauphase and sperre == ""
	var w := BREITE - 2.0 * PAD
	var innen := w - 14.0
	var zeigt: Array = stufen[mini(hat, grenze - 1)] if grenze > 0 else ["", ""]   # nächste Stufe, voll ausgebaut die letzte
	var text: String = zeigt[1]
	if kreuz != "":   # was der Nebenpfad am Hauptpfad verstärkt
		kreuz = tr("verstärkt: %s") % kreuz
	var h := 14.0 if grenze == 0 else 25.0 if sperre != "" else 27.0 + ceilf(Stil.absatz_groesse(text, innen, Stil.KLEIN).y)
	var text_h := ceilf(Stil.absatz_groesse(text, innen, Stil.KLEIN).y)
	if kreuz != "":
		h += ceilf(Stil.absatz_groesse(kreuz, innen, Stil.KLEIN).y)
	var b := Feld.new()
	Stil.leerer_knopf(b)
	b.position = Vector2(PAD, _y)
	b.size = Vector2(w, h)
	b.gui_input.connect(_merke_zeiger)
	b.pressed.connect(_kachel_druck.bind(kennung, aktion, darf))
	b.malen = func(ci: Button):
		var dr := ci.is_hovered() or _tipp_offen == kennung
		var blass := 0.35 if rolle == "zu" else 1.0
		var kante := Color(Stil.HOLO_HELL, 0.2)
		if darf:
			kante = Color.WHITE if dr else Color(Stil.GOLD, 0.9)
		elif rolle in ["haupt", "neben"]:
			kante = Color(farbe, 0.7)
		Stil.holo_feld(ci, Rect2(Vector2.ZERO, ci.size), (dr and rolle != "zu") or rolle == "haupt", Stil.HOLO, kante)
		ci.draw_rect(Rect2(2.0, 5.0, 2.0, ci.size.y - 9.0), Color(farbe, blass))
		_name(ci, Vector2(8.0, 7.0), tr(str(e["name"])), 88.0, Color(farbe.lightened(0.3), maxf(blass, 0.5)))
		for i in stufen.size():   # Stufenfelder: gefüllt = gebaut, Goldrand = als Nächstes, Strich = auf diesem Pfad nicht möglich
			var r := Rect2(100.0 + i * 13.0, 3.0, 10.0, 8.0)
			if i < hat:
				ci.draw_rect(r, farbe)
				Stil.schreibe_mittig(ci, r.get_center(), str(i + 1), Stil.KLEIN, Color("20123a"))
			elif i < grenze:
				ci.draw_rect(r.grow(-0.5), Stil.GOLD if i == hat and zahlbar and sperre == "" else Color(farbe, 0.5), false, 1.0)
				Stil.schreibe_mittig(ci, r.get_center(), str(i + 1), Stil.KLEIN, HELL if i == hat else BLASS)
			else:
				ci.draw_rect(Rect2(r.position.x + 2.0, r.get_center().y, 6.0, 1.0), Color(Stil.HOLO_HELL, 0.35))
		var wort := tr(str(PFAD_ROLLE[rolle])) if rolle != "offen" else ""
		Stil.schreibe(ci, Vector2(ci.size.x - 5.0 - Stil.breite(wort, Stil.KLEIN), 7.0), wort, Stil.KLEIN, farbe.lightened(0.3) if rolle in ["haupt", "neben"] else (AUS if rolle == "zu" else BLASS))
		if grenze == 0:
			_schloss(ci, Vector2(ci.size.x - 12.0 - Stil.breite(wort, Stil.KLEIN), 7.0))
			return
		if sperre != "":   # nächste Stufe hier nicht mehr möglich: Name, Schloss und Grund statt des ganzen Textes
			_schloss(ci, Vector2(12.0, 18.0))
			Stil.schreibe(ci, Vector2(19.0, 18.0), "%d %s" % [hat + 1, zeigt[0]], Stil.KLEIN, BLASS)
			Stil.schreibe(ci, Vector2(ci.size.x - 5.0 - Stil.breite(sperre, Stil.KLEIN), 18.0), sperre, Stil.KLEIN, AUS)
			return
		var voll := hat >= grenze
		Stil.schreibe(ci, Vector2(8.0, 18.0), "%d %s" % [mini(hat, grenze - 1) + 1, zeigt[0]], Stil.KLEIN, Color.WHITE if darf or voll else BLASS)
		if voll:
			var fertig := tr("voll ausgebaut")
			Stil.schreibe(ci, Vector2(ci.size.x - 5.0 - Stil.breite(fertig, Stil.KLEIN), 18.0), fertig, Stil.KLEIN, Stil.GOLD)
		else:
			_preis(ci, Vector2(ci.size.x - 4.0 - (Stil.breite(str(preis), Stil.KLEIN) + 6.0) / 2.0, 18.0), str(preis), zahlbar, darf)
		Stil.absatz(ci, Vector2(8.0, 23.0), text, innen, Stil.KLEIN, HELL if darf or voll else AUS)
		if kreuz != "":
			Stil.absatz(ci, Vector2(8.0, 23.0 + text_h), kreuz, innen, Stil.KLEIN, PASST_GUT if rolle == "neben" else Color(PASST_GUT, 0.65))
	add_child(b)
	var inhalt: Array = [[tr(str(e["name"])), farbe]]
	for i in stufen.size():
		var zeile := "%d %s: %s" % [i + 1, stufen[i][0], stufen[i][1]]
		inhalt.append([zeile, farbe.lightened(0.3) if i < hat else (HELL if i < grenze else AUS)])
	if sperre != "":
		inhalt.append([tr("Stufe %d gesperrt: %s.") % [hat + 1, sperre], Stil.WARN])
	elif rolle == "zu":
		inhalt.append([tr("Gesperrt: Haupt- und Nebenpfad stehen fest."), Stil.WARN])
	elif grenze < stufen.size():
		inhalt.append([tr("Stufe 3 gibt es nur im Hauptpfad."), BLASS])
	if darf and Touch.noetig():
		inhalt.append([tr("Noch einmal tippen: kaufen"), Stil.GOLD])
	_tipps[kennung] = {"feld": b, "inhalt": inhalt, "farbe": farbe}
	_y += h + 3.0
	return b


static func _z(x: float) -> String:
	return Sprache.komma(str(snappedf(x, 0.1)))


# ------------------------------------------------------------------ Lage und Zeichnen

## Reichweite des Gebäudes in Feldern (für den Abstand; 0 = keine).
func _reichweite() -> float:
	if _ist_mg(zelle):
		return float(spiel.mg_reichweite(zelle))
	if _ist_turm(zelle):
		return float(spiel.karte.turm_wert(zelle, "reichweite"))
	if spiel.karte.paar.has(zelle):
		return float(Werte.BATTERIE["reichweite"])
	return 0.0


## Neben das Gebäude setzen – außerhalb seiner Reichweite, wenn es passt, sonst daneben; nie aus dem Bild.
func _setze_ort() -> void:
	if zelle == Karte.KEINE:
		return
	var sk := scale.x
	var mitte_welt: Vector2 = spiel.karte.mitte(zelle)
	var m: Vector2 = spiel.welt_zu_bild(mitte_welt)            # Spielfenster-Koordinaten (1280×720)
	var r_welt := maxf(_reichweite(), 0.6) * Werte.ZELLE
	var r: float = absf((spiel.welt_zu_bild(mitte_welt + Vector2(r_welt, 0)) as Vector2).x - m.x)
	var w := size.x * sk
	var h := size.y * sk
	var oben := 80.0      # unter den Inseln oben
	var unten := 620.0 + Bildflaeche.ueberstand().y    # über der Konsole
	var y := clampf(m.y - h * 0.35, oben, unten - h)
	var ort := Vector2.ZERO
	var rechts := m.x + r + 16.0
	var links := m.x - r - 16.0 - w
	var rand_r := 1226.0 + Bildflaeche.ueberstand().x   # rechts bleibt der Zoomregler frei
	var leiste: Control = spiel._sandbox_leiste
	if leiste != null and leiste.visible:
		rand_r = minf(rand_r, leiste.position.x - 8.0)   # in der Sandbox steht rechts ihre Tafel
	if rechts + w <= rand_r:
		ort = Vector2(rechts, y)
	elif links >= 10.0:
		ort = Vector2(links, y)
	else:
		# passt nicht neben die Reichweite: dicht daneben auf der Seite mit mehr Platz
		ort = Vector2(m.x + 40.0, y) if m.x < Bildflaeche.groesse().x / 2.0 else Vector2(m.x - 40.0 - w, y)
	ort.x = clampf(ort.x, 10.0, rand_r - w)
	position = ort.round()
	_anker = (m - position) / sk


func _draw() -> void:
	if size.x < 10.0:
		return
	# Haltelinie zum Gebäude (von der nächsten Kante der Tafel)
	var kante := Vector2(clampf(_anker.x, 0.0, size.x), clampf(_anker.y, 6.0, size.y - 6.0))
	if _anker.x < 0.0 or _anker.x > size.x:
		var punkte := PackedVector2Array([kante, Vector2(lerpf(kante.x, _anker.x, 0.5), kante.y), _anker])
		draw_polyline(punkte, Color(Stil.HOLO_HELL, 0.8), 1.0)
		draw_arc(_anker, 2.5, 0.0, TAU, 12, Color(Stil.HOLO_TEXT, 0.9), 1.0)   # Anschlussknoten am Gebäude
		draw_rect(Rect2(_anker - Vector2(0.5, 0.5), Vector2.ONE), Color.WHITE)
	_grund(self, Rect2(Vector2.ZERO, size))
	for t: Array in _texte:
		if t[0] is String and t[0] == "preis":
			Stil.schreibe(self, Vector2(PAD, t[1]), t[2], Stil.KLEIN, BLASS)
			_preis(self, Vector2(size.x - PAD - (Stil.breite(t[3], Stil.KLEIN) + 6.0) / 2.0, t[1]), t[3], t[4], t[5])
		elif t[0] is String and t[0] == "kopf":
			_name(self, t[1], t[2], t[3], Color.WHITE, Stil.NORMAL)
		elif t[0] is String and t[0] == "pfad":
			var r: Rect2 = t[1]
			Stil.holo_feld(self, r, false, Stil.HOLO, t[4])
			Stil.schreibe_mittig(self, r.get_center(), t[2], Stil.KLEIN, t[3])
		else:
			Stil.absatz(self, t[0], t[1], t[4], t[2], t[3])
	if _stats != "":
		Stil.absatz(self, Vector2(PAD, _stats_y), _stats, BREITE - 2.0 * PAD, Stil.KLEIN, Stil.LEUCHT)
