class_name ZaunAusrichten
extends Node
## Laserzaun ausrichten (Normalmodus, Sandbox, Phantom-Verteidigung): nach dem Kauf der Verwandlung und in jeder Bauphase
## über den Knopf im Turmfenster. Alle erlaubten Ziel-Erdwälle leuchten, unter der Maus steht eine Vorschau, ein Klick legt
## das Ziel fest, Rechtsklick oder [Esc] bricht ab. Kostenlos.
## Gespeichert wird das Ziel in Karte.zaun_ziel (Turm -> Erdwall). Fehlt der Eintrag, sucht sich der Zaun sein Ziel selbst.
## Kindknoten von TurmStufe4 (`spiel.turm_stufe4.zaun`); gezeichnet wird auf dessen Ebenen. main.gd leitet Maus und [Esc] hierher.

const RICHTUNGEN: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]
const MARKE := "res://assets/neu/fx/zaun_empfaenger.png"
const ENDE := "res://assets/neu/fx/zaun_strahlende.png"   # zwei Bilder nebeneinander, 32 px
# Palette aus assets/neu/STIL.md (Laserturm)
const F_DUNKEL := Color("7a4a2f")
const F_ROT := Color("d0503a")
const F_GLUT := Color("e8945a")
const F_HELL := Color("eed7d1")
const F_BLASS := Color("74b3bb")   # Ziele und Vorschau ohne Gegnerweg
const F_RAND := Color("150520")

var werk: TurmStufe4
var spiel: Node
var karte: Karte
var fuer := Karte.KEINE       # dieser Turm wird gerade ausgerichtet
var _marke: Texture2D = load(MARKE)
var _ende: Texture2D = load(ENDE)


func richte_ein(w: TurmStufe4) -> void:
	werk = w
	spiel = w.spiel
	karte = w.karte


# ---------------------------------------------------------------- Regeln

## Alle Felder, über die gerade ein Gegnerweg läuft (Haupt- und Nebenwege).
func wegfelder() -> Dictionary:
	var weg := {}
	for z: Vector2i in karte.pfad:
		weg[z] = true
	for r: Dictionary in karte.routen:
		for z: Vector2i in r["weg"]:
			weg[z] = true
	return weg


## Erlaubte Ziele des Turms: Erdwall -> {"felder": freie Felder dazwischen, "weg": davon auf dem Gegnerweg}.
## Je Richtung der erste Erdwall in Reichweite; dazwischen liegt mindestens ein Feld, und alle sind frei.
func ziele(z: Vector2i, weg: Dictionary = wegfelder()) -> Dictionary:
	var aus := {}
	var reich := int(floorf(float(karte.turm_wert(z, "reichweite"))))
	for r: Vector2i in RICHTUNGEN:
		var felder: Array[Vector2i] = []
		for i in range(1, reich + 1):
			var c := z + r * i
			if karte.in_karte(c) and karte.inhalt(c) == Karte.WALL:
				if not felder.is_empty():
					aus[c] = {"felder": felder, "weg": felder.filter(func(f: Vector2i) -> bool: return weg.has(f))}
				break
			if not karte.ist_frei(c):
				break   # Kartenrand, Fabrik, Fels, Wasser: kein Zaun in diese Richtung
			felder.append(c)
	return aus


## Wohin der Zaun gerade spannt (Karte.KEINE = gar nicht): das gewählte Ziel, ohne Wahl der längste Strahl über den Weg.
func ziel(z: Vector2i, moeglich: Dictionary) -> Vector2i:
	if karte.zaun_ziel.has(z):
		var fest: Vector2i = karte.zaun_ziel[z]
		return fest if moeglich.has(fest) else Karte.KEINE
	var beste := Karte.KEINE
	var laenge := 0
	for c: Vector2i in moeglich:
		var n := (moeglich[c]["felder"] as Array).size()
		if n > laenge and not (moeglich[c]["weg"] as Array).is_empty():
			laenge = n
			beste = c
	return beste


## Zustand für Turmfenster und Hinweiszeichen: "fehlt" (kein Ziel, Zaun aus), "leer" (deckt keinen Weg) oder "ok".
func zustand(z: Vector2i) -> String:
	var moeglich := ziele(z)
	var c := ziel(z, moeglich)
	if c == Karte.KEINE:
		return "fehlt"
	return "leer" if (moeglich[c]["weg"] as Array).is_empty() else "ok"


func fehlt_text() -> String:
	return tr("Laserzaun: Ihm fehlt ein Erdwall in gerader Linie auf der anderen Seite des Gegnerwegs.")


## Zeile unter dem Knopf im Turmfenster.
func knopf_text(z: Vector2i) -> String:
	match zustand(z):
		"fehlt":
			return tr("Zaun aus: Der Erdwall am anderen Ende fehlt.")
		"leer":
			return tr("Achtung: Der Zaun deckt gerade keinen Gegnerweg.")
	return tr("Ziel selbst gewählt. Neu ausrichten kostet nichts.") if karte.zaun_ziel.has(z) \
		else tr("Ziel automatisch: der längste Strahl über den Gegnerweg.")


## Legt das Ziel fest. Gibt "" zurück, wenn es geklappt hat, sonst den Grund.
func setze(z: Vector2i, c: Vector2i) -> String:
	if werk.wahl(z) != "laserzaun" or not spiel.ausbau_moeglich():
		return tr("Den Zaun richtest du nur in der Bauphase aus.")
	if not ziele(z).has(c):
		return tr("Nur ein leuchtender Erdwall: gerade Linie, in Reichweite, dazwischen frei.")
	karte.zaun_ziel[z] = c
	werk._zaeune_berechnen()
	spiel._notiere({"a": "zaun", "x": z.x, "y": z.y, "zx": c.x, "zy": c.y})
	return ""


# ---------------------------------------------------------------- Bedienung

func an() -> bool:
	return fuer != Karte.KEINE


func beginne(z: Vector2i) -> void:
	if werk.wahl(z) != "laserzaun" or not spiel.ausbau_moeglich():
		return
	if ziele(z).is_empty():
		spiel.melde(fehlt_text(), 6.0)
		return
	fuer = z
	spiel.werkzeug = Karte.FREI
	spiel._schliesse_fabrikmenue()


func beende() -> void:
	fuer = Karte.KEINE


## Mausereignis, solange ausgerichtet wird.
func eingabe(event: InputEvent, z: Vector2i) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and z == fuer):
		beende()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		var grund := setze(fuer, unter(z))
		if grund != "":
			spiel.melde(grund, 4.0)
			return
		Ton.am_ort(spiel, "schild_auf", karte.mitte(karte.zaun_ziel[fuer]))
		spiel.melde(tr("Laserzaun ausgerichtet."), 3.0)
		beende()


## Das Ziel zu einem Feld: der Erdwall selbst oder ein Feld auf der Linie dorthin (leichter zu treffen).
func unter(z: Vector2i) -> Vector2i:
	var moeglich := ziele(fuer)
	if moeglich.has(z):
		return z
	for c: Vector2i in moeglich:
		if (moeglich[c]["felder"] as Array).has(z):
			return c
	return Karte.KEINE


func _maus_feld() -> Vector2i:
	return karte.zelle_bei(spiel.maus_welt())


## Text der Hinweistafel, solange ausgerichtet wird: [Text, ist Warnung].
func hinweis() -> Array:
	var c := unter(_maus_feld())
	if c == Karte.KEINE:
		return [tr("Zaun ausrichten: leuchtenden Erdwall anklicken. Ein Klick auf den Turm bricht ab.") if Touch.ohne_maus()
			else tr("Zaun ausrichten: leuchtenden Erdwall anklicken. Rechtsklick oder [Esc] bricht ab."), false]
	var n := (ziele(fuer)[c]["weg"] as Array).size()
	if n == 0:
		return [tr("Dieser Zaun kreuzt keinen Weg."), true]
	return [tr("Dieser Zaun deckt 1 Feld des Gegnerwegs.") if n == 1 else tr("Dieser Zaun deckt %d Felder des Gegnerwegs.") % n, false]


func _process(_delta: float) -> void:
	if an() and (werk.wahl(fuer) != "laserzaun" or not spiel.ausbau_moeglich()):
		beende()


# ---------------------------------------------------------------- Zeichnen

## Bodenebene: die Zäune selbst (Bauphase ruhig und dünn, Welle voller Strahl), Empfänger-Marken, beim Ausrichten die Ziele.
func zeichne_boden(b: Node2D, zeit: float) -> void:
	var o := karte.position
	for l: Array in _linien():
		var z: Vector2i = l[0]
		if z == fuer:
			continue
		var von: Vector2 = l[1][0] - o
		var bis: Vector2 = l[1][1] - o
		var wall: Vector2 = karte.mitte(l[1][2]) - o
		_bild(b, _marke, wall, 0, 1)
		if spiel.ausbau_moeglich() and spiel.phase == 0:
			b.draw_line(von, bis, Color(F_ROT, 0.35), 3.0)
			b.draw_line(von, bis, Color(F_GLUT, 0.7), 1.0)
			b.draw_rect(Rect2(bis - Vector2(3, 3), Vector2(6, 6)), F_RAND)
			b.draw_rect(Rect2(bis - Vector2(2, 2), Vector2(4, 4)), F_GLUT)
			continue
		var flacker := 0.75 + 0.25 * sin(zeit * 23.0 + float(z.x))
		var aktiv := karte.turm_aktiv(z)
		b.draw_line(von, bis, Color(F_ROT, (0.45 if aktiv else 0.15) * flacker), 9.0 if karte.auswahl == z else 7.0)
		b.draw_line(von, bis, Color(F_GLUT, (0.8 if aktiv else 0.2) * flacker), 3.0)
		b.draw_line(von, bis, Color(F_HELL, (0.7 if aktiv else 0.1) * flacker), 1.0)
		if aktiv:
			var bild := int(zeit * 10.0) % 2
			_bild(b, _ende, von, bild, 2)
			_bild(b, _ende, bis, 1 - bild, 2)
	if an():
		_zeichne_wahl(b, zeit)


## Alle gespannten Zäune: [Turm, [Anfang, Ende, Erdwall]]; mit Doppelstrahl hat ein Turm zwei.
func _linien() -> Array:
	var aus := []
	for d: Dictionary in [werk.zaeune, werk.zaeune2]:
		for z: Vector2i in d:
			aus.append([z, d[z]])
	return aus


func _bild(b: Node2D, t: Texture2D, mitte: Vector2, nr: int, zahl: int) -> void:
	var g := Vector2(t.get_width() / float(zahl), t.get_height())
	b.draw_texture_rect_region(t, Rect2((mitte - g / 2.0).round(), g), Rect2(Vector2(g.x * nr, 0), g))


func _zeichne_wahl(b: Node2D, zeit: float) -> void:
	var o := karte.position
	var h := Vector2(Werte.ZELLE, Werte.ZELLE) * 0.5
	var moeglich := ziele(fuer)
	var jetzt := ziel(fuer, moeglich)
	var maus := unter(_maus_feld())
	var puls := 0.5 + 0.5 * sin(zeit * 5.0)
	var von := karte.mitte(fuer) - o
	for c: Vector2i in moeglich:
		var m := karte.mitte(c) - o
		var kreuzt := not (moeglich[c]["weg"] as Array).is_empty()
		var farbe := F_GLUT if kreuzt else F_BLASS
		b.draw_rect(Rect2(m - h, h * 2.0), Color(farbe, 0.4 + 0.25 * puls + (0.2 if c == maus else 0.0)))
		b.draw_rect(Rect2(m - h + Vector2(1, 1), h * 2.0 - Vector2(2, 2)), F_HELL if c == maus else farbe, false, 4.0)
		if c == jetzt:
			_bild(b, _marke, m, 0, 1)
		if c != maus:
			b.draw_dashed_line(von, m, Color(farbe, 0.45), 1.0, 6.0)
	if maus == Karte.KEINE:
		return
	var bis := karte.mitte(maus) - o
	var deckt: Array = moeglich[maus]["weg"]
	if deckt.is_empty():
		b.draw_dashed_line(von, bis, Color(F_BLASS, 0.7), 2.0, 8.0)
		return
	for c: Vector2i in deckt:
		var m := karte.mitte(c) - o
		b.draw_rect(Rect2(m - h, h * 2.0), Color(F_ROT, 0.35 + 0.15 * puls))
		b.draw_rect(Rect2(m - h + Vector2(1, 1), h * 2.0 - Vector2(2, 2)), F_GLUT, false, 2.0)
	b.draw_line(von, bis, Color(F_ROT, 0.6), 7.0)
	b.draw_line(von, bis, F_GLUT, 3.0)
	b.draw_line(von, bis, F_HELL, 1.0)
	_bild(b, _marke, bis, 0, 1)


## Türme, die in der Bauphase ein Hinweiszeichen tragen: der Zaun steht nicht oder deckt keinen Weg.
func sorgen() -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	if spiel.phase != 0 or spiel.phantom_modus == "angriff":
		return aus
	for z: Vector2i in karte.turm_stufe4:
		if werk.wahl(z) == "laserzaun" and zustand(z) != "ok":
			aus.append(z)
	return aus


## Obere Ebene: Warndreieck an der Schulter des Turms; beim Ausrichten ein hüpfender Pfeil über jedem erlaubten Ziel.
func zeichne_oben(n: Node2D, tuerme: Array[Vector2i], zeit: float) -> void:
	for z: Vector2i in tuerme:
		if z == fuer:
			continue
		var m: Vector2 = (spiel.bild_punkt(karte.mitte(z), Vector2(34, -52)) as Vector2).round()
		n.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -14), m + Vector2(15, 11), m + Vector2(-15, 11)]), F_RAND)
		n.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -10), m + Vector2(11, 9), m + Vector2(-11, 9)]), F_GLUT)
		n.draw_rect(Rect2(m + Vector2(-1, -3), Vector2(3, 7)), F_RAND)
		n.draw_rect(Rect2(m + Vector2(-1, 6), Vector2(3, 2)), F_RAND)
	if not an():
		return
	var maus := unter(_maus_feld())
	var moeglich := ziele(fuer)
	for c: Vector2i in moeglich:
		var farbe := F_BLASS if (moeglich[c]["weg"] as Array).is_empty() else F_GLUT
		var m: Vector2 = (spiel.bild_punkt(karte.mitte(c), Vector2(0, -30 - 5.0 * absf(sin(zeit * 4.0)))) as Vector2).round()
		n.draw_colored_polygon(PackedVector2Array([m + Vector2(-15, -15), m + Vector2(15, -15), m + Vector2(0, 4)]), F_RAND)
		n.draw_colored_polygon(PackedVector2Array([m + Vector2(-10, -13), m + Vector2(10, -13), m]), F_HELL if c == maus else farbe)
