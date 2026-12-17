class_name BrakkUebung
extends RefCounted
## Übungsgelände-Extras (Brakk-Tutorial, Hangar): Anzeige für Schießstand-Challenge, Parkour-Bestzeit und
## „Gefecht am Stand“. Gebaut und je Bild weitergeschaltet von BrakkTutorial._hangar_weiter.
## Parkour: Start- und Zielfeld; wer das Startfeld verlässt, läuft auf Zeit, das Zielfeld stoppt (Bestzeit im Profil).
## Gefecht am Stand: ein Leuchtfeld neben den Stufenfeldern startet eine Probewelle – die Gegner kommen durch die
## Hangartore; jeder Abschuss zählt Punkte wie die Challenge (mit Serie), eine Figur an der Basis beendet die Serie.

const BESTZEIT := "brakk_parkour_bestzeit"
const GEFECHT_REKORD := "brakk_gefecht_rekord"
const FARBE_START := Color("74b3bb")
const FARBE_ZIEL := Color("f0c040")
const FARBE_GEFECHT := Color("c8322e")
const SERIE_JE := 3
const SERIE_MAX := 4
const BAU := 0                          # main.Phase.BAU

var tut: BrakkTutorial
var spiel: Node
var anzeige: Anzeige
var start := Karte.KEINE                # Parkour
var ziel := Karte.KEINE
var lauf := -1.0                        # Parkourzeit (−1 = läuft nicht)
var _auf_start := false
var gefecht_feld := Karte.KEINE
var gefecht := false
var gefecht_zeit := 0.0
var gefecht_punkte := 0
var gefecht_serie := 0
var _gefecht_frei := false
var _beobachtet := {}                   # Gegner -> [Leben, Punkte]


## Vorwärmen: Kacheln, Zielfiguren und Klänge des Übungsgeländes im Hintergrund laden, bevor der Einstieg fertig ist
## (EinstiegBereit wartet darauf); die geladenen Dateien bleiben gehalten.
const VORWAERMEN: Array[String] = [
	"res://assets/neu/ego/hangar/boden_hex.png", "res://assets/neu/ego/hangar/boden_rost.png",
	"res://assets/neu/ego/hangar/wand_paneel.png",
	"res://assets/neu/ego/schiessstand/ziel_hund.png", "res://assets/neu/ego/schiessstand/ziel_schild.png",
	"res://assets/neu/ego/schiessstand/ziel_flink.png", "res://assets/neu/ego/schiessstand/ziel_geisel.png",
	"res://assets/neu/ego/schiessstand/ziel_sprenger.png", "res://assets/neu/ego/schiessstand/ziel_sphaere.png",
	"res://assets/ton/stand-ziel-hoch.wav", "res://assets/ton/stand-treffer.wav",
	"res://assets/ton/stand-serie.wav", "res://assets/ton/stand-ende.wav"]
static var _gehalten: Array[Resource] = []


static func vorwaermen() -> void:
	if not _gehalten.is_empty():
		return
	for p: String in VORWAERMEN:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)
	EinstiegBereit.anmelden(BrakkUebung._vorgewaermt)


## 0..1: Anteil der fertig geladenen Dateien (fertige werden übernommen und gehalten).
static func _vorgewaermt() -> float:
	var fertig := 0
	for p: String in VORWAERMEN:
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var r := ResourceLoader.load_threaded_get(p)
			if r != null and not _gehalten.has(r):
				_gehalten.append(r)
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			fertig += 1
	return float(fertig) / float(VORWAERMEN.size())


func _init(t: BrakkTutorial) -> void:
	tut = t
	spiel = t.spiel
	var ebene := CanvasLayer.new()
	ebene.layer = 20
	ebene.name = "UebungAnzeige"   # sprache: fest (Knotenname)
	tut.add_child(ebene)
	anzeige = Anzeige.new()
	anzeige.uebung = self
	anzeige.set_anchors_preset(Control.PRESET_FULL_RECT)
	anzeige.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ebene.add_child(anzeige)


## Felder anlegen (einmal, sobald die Halle steht): Parkour-Start/-Ziel, Gefechtsfeld neben den Stufenfeldern.
func einrichten(hangar: BrakkHangar, platz: Vector2i, stand_feld: Vector2i, quer: Vector2i) -> void:
	var k: Karte = spiel.karte
	if platz != Karte.KEINE:
		start = platz
		for dx: int in [-16, -15, -17, -18, -14]:
			var z := platz + Vector2i(dx, 0)
			if k.in_karte(z) and k.ist_begehbar(z) and k.ist_frei(z):
				ziel = z
				break
		if ziel != Karte.KEINE:
			hangar.feld_marke(tut._feld3(start), FARBE_START)
			hangar.feld_marke(tut._feld3(ziel), FARBE_ZIEL)
			_schild(hangar, tut.tr("START"), start, FARBE_START)
			_schild(hangar, tut.tr("ZIEL"), ziel, FARBE_ZIEL)
	if stand_feld != Karte.KEINE and Werte.SCHIESSSTAND_STUFEN:
		for z: Vector2i in [stand_feld + quer * 2, stand_feld - quer * 2]:
			if k.in_karte(z) and k.ist_begehbar(z) and z != tut._brakk_zelle() and not tut._stufen_felder.has(z):
				gefecht_feld = z
				hangar.feld_marke(tut._feld3(z), FARBE_GEFECHT)
				_schild(hangar, tut.tr("Gefecht"), z, FARBE_GEFECHT)
				break


func _schild(hangar: BrakkHangar, text: String, z: Vector2i, farbe: Color) -> void:
	var l := hangar.schild(text, tut._feld3(z), 0.3)
	l.font_size = 18
	l.modulate = farbe


func weiter(echt: float) -> void:
	if spiel.kommandant == null:
		return
	var hier := tut._brakk_zelle()
	_parkour(hier, echt)
	_gefecht(hier, echt)
	anzeige.queue_redraw()


func _parkour(hier: Vector2i, echt: float) -> void:
	if start == Karte.KEINE or ziel == Karte.KEINE:
		return
	if spiel.phase != BAU:
		lauf = -1.0
		return
	if hier == start:
		_auf_start = true
		lauf = -1.0
	elif _auf_start:
		_auf_start = false
		lauf = 0.0   # losgelaufen
		Ton.spiele(spiel, "stand-ziel-hoch", -4.0, 0.0, "ui-klick")
	if lauf < 0.0:
		return
	lauf += echt
	if hier == ziel:
		var best := float(Profil.einstellung(BESTZEIT, 0.0))
		if best <= 0.0 or lauf < best:
			Profil.setze_einstellung(BESTZEIT, lauf)
			spiel.melde(tut.tr("Parkour: neue Bestzeit %.2f s!") % lauf, 3.5)
			Ton.spiele(spiel, "stand-serie", 0.0, 0.0, "ui-klick-neu")
		else:
			spiel.melde(tut.tr("Parkour: %.2f s (Bestzeit %.2f s)") % [lauf, best], 3.0)
			Ton.spiele(spiel, "stand-ende", -4.0, 0.0, "ui-klick")
		lauf = -1.0


func _gefecht(hier: Vector2i, echt: float) -> void:
	if gefecht_feld == Karte.KEINE:
		return
	if not gefecht:
		if hier == gefecht_feld and _gefecht_frei and spiel.phase == BAU and tut._challenge <= 0.0:
			gefecht = true
			gefecht_zeit = 0.0
			gefecht_punkte = 0
			gefecht_serie = 0
			_beobachtet.clear()
			spiel.melde(tut.tr("Gefecht am Stand: Sie kommen durchs Tor!"), 2.5)
			spiel.starte_welle(true)
		_gefecht_frei = hier != gefecht_feld
		return
	gefecht_zeit += echt
	# Abschüsse zählen: jeder beobachtete Gegner, der mit Leben ≤ 0 verschwindet; wer mit Leben geht, kam durch
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and not g.has_meta("treffer_hoehe"):
			_beobachtet[g] = [g.leben, 2 if g.max_leben > 20.0 else 1]
	for g: Variant in _beobachtet.keys():
		var e: Array = _beobachtet[g]
		if is_instance_valid(g) and spiel.gegner.has(g):
			e[0] = (g as Gegner).leben
			continue
		_beobachtet.erase(g)
		if float(e[0]) <= 0.0:
			var f := mini(SERIE_MAX, 1 + gefecht_serie / SERIE_JE)
			gefecht_punkte += int(e[1]) * f
			gefecht_serie += 1
			if mini(SERIE_MAX, 1 + gefecht_serie / SERIE_JE) > f:
				Ton.spiele(spiel, "stand-serie", -2.0, 0.0, "ui-klick-neu")
		else:
			gefecht_serie = 0
	if spiel.phase == BAU and gefecht_zeit > 1.0:
		gefecht = false
		_gefecht_frei = false
		Ton.spiele(spiel, "stand-ende", 0.0, 0.0, "ui-klick")
		var rekord := int(Profil.einstellung(GEFECHT_REKORD, 0))
		if gefecht_punkte > rekord:
			Profil.setze_einstellung(GEFECHT_REKORD, gefecht_punkte)
			spiel.melde(tut.tr("Gefecht vorbei – neuer Rekord: %d Punkte!") % gefecht_punkte, 4.0)
		else:
			spiel.melde(tut.tr("Gefecht vorbei: %d Punkte (Rekord %d).") % [gefecht_punkte, rekord], 4.0)


func gefecht_faktor() -> int:
	return mini(SERIE_MAX, 1 + gefecht_serie / SERIE_JE)


## Anzeige oben in der Mitte: Zeit, Punkte, Serien-Multiplikator und Bestwert – nur während Challenge, Parkourlauf
## oder Gefecht.
class Anzeige extends Control:
	var uebung: BrakkUebung

	func _draw() -> void:
		var t := uebung.tut
		var teile: Array[String] = []
		var farbe := BrakkHangar.LICHT
		if t._challenge > 0.0 and t._ss != null:
			teile = [t.tr("ZEIT %.1f") % t._challenge, t.tr("PUNKTE %d") % t._punkte, "×%d" % t._ss.faktor(),
				t.tr("REKORD %d") % int(Profil.einstellung(t._rekord_name(t._stufe), 0))]
		elif uebung.gefecht:
			farbe = BrakkUebung.FARBE_GEFECHT.lightened(0.3)
			teile = [t.tr("GEFECHT %.1f") % uebung.gefecht_zeit, t.tr("PUNKTE %d") % uebung.gefecht_punkte,
				"×%d" % uebung.gefecht_faktor(), t.tr("REKORD %d") % int(Profil.einstellung(BrakkUebung.GEFECHT_REKORD, 0))]
		elif uebung.lauf >= 0.0:
			farbe = BrakkUebung.FARBE_ZIEL
			var best := float(Profil.einstellung(BrakkUebung.BESTZEIT, 0.0))
			teile = [t.tr("PARKOUR %.2f") % uebung.lauf, t.tr("BESTZEIT %s") % ("%.2f" % best if best > 0.0 else "–")]
		if teile.is_empty():
			return
		var text := "   ".join(teile)
		var gr := 20
		var w := BrakkHangar.Stil.breite(text, gr) + 40.0
		var oben := 64.0
		if t._wurzel.visible and t._box != null:   # Funkspruch steht oben: darunter
			oben = maxf(oben, t._box.position.y + t._box.size.y + 8.0)
		var r := Rect2(roundf((size.x - w) / 2.0), oben, roundf(w), 38.0)
		BrakkHangar.Stil.platte(self, r, 4.0)
		draw_rect(Rect2(r.position + Vector2(6, r.size.y - 4), Vector2(r.size.x - 12, 2)), farbe)
		BrakkHangar.Stil.schreibe_mittig(self, r.get_center(), text, gr, farbe)
