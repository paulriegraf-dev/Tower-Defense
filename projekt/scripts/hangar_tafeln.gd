class_name HangarTafeln
extends RefCounted
## alles, was im Hangar als Hologramm eingeblendet wird – Steckbrief mit Erklärfenster,
## Akten (die Befehl-24-Karten, die früher in [I] standen), Namen über den Figuren und der Stempel der Schau.
## Maße in UI-Pixeln (640×360); gezeichnet auf `hangar._ui`.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const KARTE_X := 372.0
const KARTE_Y := 30.0
const KARTE_B := 256.0
const KARTE_UNTEN := 338.0
const SPALTE := 66.0                          # Breite der Beschriftungen im Steckbrief
const HILFE_B := 150.0
const CHRONIK_ZEILEN := 5
const AKTEN := Rect2(40, 34, 560, 252)
const AKTEN_LISTE := 178.0
const AKTEN_ZEILE := 16.0
const GRUND := Color(0.035, 0.02, 0.08, 0.86)
const BLASS := Color("a99cc9")                # Beschriftungen auf Holo-Lila
const GELB := Color("ffd34d")                 # Steckbrief-Gelb (Name)
const ROT := Color("ff8a97")
const ERKLAERBAR: Array[String] = ["Fähigkeit", "Gelernt von dir", "Vergeltung"]   # sprache: fest (Kennungen der Zeilen)

## Kleine Zeichen der Chronik (7×7), je Ereignisart mit Farbe
const ZEICHEN := {
	"rang": [["...#...", "..###..", ".##.##.", "##...##", "...#...", "..###..", ".##.##."], Color("ffd34d")],
	"bergung": [["...#...", "..###..", ".#.#.#.", "...#...", "...#...", ".......", "#######"], Color("70d0da")],
	"sieg": [[".#####.", "#.###.#", "#..#..#", "#######", ".##.##.", ".#####.", ".#.#.#."], Color("ff5a6e")],
	"gelernt": [[".#####.", "#.....#", "#..#..#", "#.###.#", "#..#..#", "#.....#", ".#####."], Color("c9a8ff")],
	"titel": [["...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", ".#...#."], Color("ffd27a")],
	"duell": [["#.....#", ".#...#.", "..#.#..", "...#...", "..#.#..", ".#...#.", "#.....#"], Color("e8945a")],
	"schwaeche": [["..###..", ".#...#.", ".....#.", "...##..", "...#...", ".......", "...#..."], Color("8fa858")],
	"sonst": [[".......", ".......", "..###..", "..###..", "..###..", ".......", "......."], Color("b8c0c6")],
}

var hangar: Node = null
var ci: Control = null
var hilfe_rects: Array = []                   # je [Rect2, Beschriftung] – Zeilen mit Erklärfenster (zuletzt gezeichnet)
var akten_wahl := 0
var _karte_h := 200.0
var _karte_seit := 0.0
var _akten_seit := 0.0
var _akten: Array = []                        # je {"kopf": String, "marke", "titel", "farbe", "zeilen", "art"}


func _init(p_hangar: Node, p_ci: Control) -> void:
	hangar = p_hangar
	ci = p_ci


func tr_(text: String) -> String:
	return hangar.tr(text)


# ------------------------------------------------------------------ Bausteine

func _tafel(r: Rect2, auf: float) -> void:
	ci.draw_colored_polygon(Stil.holo_umriss(r, minf(12.0, minf(r.size.x, r.size.y) * 0.25)), Color(GRUND, GRUND.a * auf))
	Stil.holo_tafel(ci, r, auf, hangar._t, false)


func _holo(ort: Vector2, text: String, groesse: int, farbe: Color) -> float:
	Stil.holo = true
	var b := Stil.schreibe(ci, ort, text, groesse, farbe)
	Stil.holo = false
	return b


func _zeichen(art: String, ort: Vector2) -> void:
	var z: Array = ZEICHEN.get(art, ZEICHEN["sonst"])
	for y in 7:
		var zeile: String = (z[0] as Array)[y]
		for x in 7:
			if zeile[x] == "#":
				ci.draw_rect(Rect2(ort + Vector2(x, y), Vector2.ONE), z[1])


## Eine Zeile, notfalls mit „…“ gekürzt.
static func kuerzen(text: String, weite: float, groesse: int) -> String:
	if Stil.breite(text, groesse) <= weite:
		return text
	while text.length() > 1 and Stil.breite(text + "…", groesse) > weite:
		text = text.left(text.length() - 1)
	return text.strip_edges() + "…"


func knopf(r: Rect2, text: String, an: bool) -> void:
	ci.draw_colored_polygon(Stil.holo_umriss(r, 4.0), GRUND)
	Stil.holo_feld(ci, r, an)
	Stil.holo = true
	Stil.schreibe_mittig(ci, r.get_center(), text, Stil.NORMAL, Color.WHITE if an else Stil.HOLO_TEXT)
	Stil.holo = false


# ------------------------------------------------------------------ Namen über den Figuren und Stempel

## Zweizeilig: Name, darunter der Spitzname. Scharf im UI-Raster (vorher 3D-Text). Die Schilder überdecken sich nie:
## vorn stehende Figuren behalten ihren Platz, dahinter rückt ein Schild nach oben; am Rand bleibt es ganz im Bild.
func namen() -> void:
	var dran: Dictionary = hangar.schau.figur()
	var schilder: Array = []   # je [Kopf, oben, unten, Farbe, aktiv]
	for f: Dictionary in hangar.figuren + hangar.gaeste:
		if not (f["knoten"] as Node3D).visible or (not dran.is_empty() and f != dran) or float(f["auftauchen"]) < 1.0:
			continue
		var kopf: Vector2 = hangar.ui_ort(f, 1.0)
		if kopf.x < -900.0:
			continue
		var p: Dictionary = f["p"]
		var aktiv: bool = str(f["was"]) != "versetzt" or f == dran or f["ziel"] != f["ort"]   # wer gleich abgeht, trägt noch seinen vollen Namen
		var oben := str(p.get("name", "?"))   # ohne Dienstgrad: den zeigen die Rangwinkel
		var unten := (tr_("‚%s‘") % tr_(str(p.get("beiname", ""))) if str(p.get("beiname", "")) != "" else "") if aktiv else tr_("degradiert")   # statt „versetzt“
		var farbe := Nemesis.umriss_farbe(p).lightened(0.35) if aktiv else Color("9aa0b0")
		schilder.append([kopf, oben, unten, farbe, aktiv])
	schilder.sort_custom(func(a: Array, c: Array) -> bool: return (a[0] as Vector2).y > (c[0] as Vector2).y)
	var belegt: Array[Rect2] = []
	for e: Array in schilder:
		var kopf: Vector2 = e[0]
		var groesse := Stil.NORMAL if bool(e[4]) else Stil.KLEIN
		var unten := str(e[2])
		var breite := maxf(Stil.breite(str(e[1]), groesse), Stil.breite(unten, Stil.KLEIN) if unten != "" else 0.0) + 6.0
		var hoehe := 9.0 + (9.0 if unten != "" else 0.0)
		var x := clampf(kopf.x, breite / 2.0 + 2.0, hangar._ui.size.x - breite / 2.0 - 2.0)
		var r := Rect2(x - breite / 2.0, kopf.y - hoehe, breite, hoehe)
		var weiter := true
		while weiter:
			weiter = false
			for b: Rect2 in belegt:
				if b.intersects(r):
					r.position.y = b.position.y - hoehe - 1.0
					weiter = true
		belegt.append(r)
		var y := r.end.y - 5.0
		if unten != "":
			schattenschrift(Vector2(x, y), unten, Stil.KLEIN, (e[3] as Color).darkened(0.12))
			y -= 9.0
		schattenschrift(Vector2(x, y), str(e[1]), groesse, e[3])


func schattenschrift(mitte: Vector2, text: String, groesse: int, farbe: Color) -> void:
	var d := 1.0 / Stil.UI_SKALA
	for v: Vector2 in [Vector2(-d, 0), Vector2(d, 0), Vector2(0, -d), Vector2(0, d), Vector2(d, d), Vector2(0, 2.0 * d)]:
		Stil.schreibe_mittig(ci, mitte + v, text, groesse, Color(0.05, 0.02, 0.09, 0.95))
	Stil.schreibe_mittig(ci, mitte, text, groesse, farbe)


## Der Stempel der Schau knallt schräg auf die Figur; bei Abgängen streicht vorher eine Linie sie durch.
func stempel() -> void:
	var s: Dictionary = hangar.schau.stempel
	if s.is_empty():
		return
	var f: Dictionary = s["f"]
	var fuss: Vector2 = hangar.ui_ort(f, 0.0)
	var kopf: Vector2 = hangar.ui_ort(f, 1.0)
	if fuss.x < -900.0:
		return
	var t := float(s["t"])
	var farbe: Color = s["farbe"]
	if bool(s["schlicht"]):   # Beförderung: „Rang 2 → 3“ über dem Namen
		schattenschrift(kopf - Vector2(0, 26.0), str(s["text"]), Stil.GROSS, farbe)
		return
	var mitte := fuss.lerp(kopf, 0.5)
	if bool(s["strich"]):
		var halb := Vector2(26.0, -30.0)
		var ende := (mitte - halb).lerp(mitte + halb, clampf(t / 0.15, 0.0, 1.0))
		ci.draw_line(mitte - halb, ende, Color(0.2, 0.02, 0.05, 0.9), 5.0)
		ci.draw_line(mitte - halb, ende, farbe, 3.0)
		t -= 0.12
		if t < 0.0:
			return
	var gross := lerpf(2.2, 1.0, UiBewegung.schwer(t))
	var vorher := Stil.ebene
	Stil.ebene = vorher * Transform2D(-0.21, Vector2(gross, gross), 0.0, mitte)
	ci.draw_set_transform_matrix(Stil.ebene)
	Stil.holo = true
	var b := Stil.breite(str(s["text"]), Stil.GROSS)
	var r := Rect2(-b / 2.0 - 7.0, -10.0, b + 14.0, 20.0)
	ci.draw_rect(r, Color(0.16, 0.02, 0.05, 0.82))
	ci.draw_rect(r, farbe, false, 2.0)
	ci.draw_rect(r.grow(-3.0), Color(farbe, 0.6), false, 1.0)
	Stil.schreibe_mittig(ci, Vector2.ZERO, str(s["text"]), Stil.GROSS, farbe)
	Stil.holo = false
	Stil.ebene = vorher
	ci.draw_set_transform_matrix(vorher)


# ------------------------------------------------------------------ Steckbrief

func karte_auf() -> void:
	_karte_seit = hangar._t
	hilfe_rects.clear()


func karte_rect() -> Rect2:
	if hangar.gewaehlt >= 0 and str((hangar.figuren[hangar.gewaehlt] as Dictionary)["was"]) == "versetzt":
		return _klein_rect(hangar.figuren[hangar.gewaehlt] as Dictionary)
	return Rect2(KARTE_X, KARTE_Y, KARTE_B, _karte_h)


var _sonde_knoepfe: Array = []                # je [Rect2, Kennung] – zuletzt gezeichnet


## Steckbrief von Sonde 7 in Lila: wer sie ist, ihre Zahlen, Appell, Akten und (aus dem Menü) Befehl 24 starten.
func sonde_karte() -> void:
	var auf := 1.0 if hangar._sofort else UiBewegung.auf(hangar._t - _karte_seit)
	var r := Rect2(KARTE_X, KARTE_Y, KARTE_B, _karte_h)
	r.size.y = roundf(r.size.y * lerpf(0.35, 1.0, auf))
	_tafel(r, auf)
	_sonde_knoepfe.clear()
	if auf < 1.0:
		return
	var lila := HangarSonde.LILA.lightened(0.35)
	var x := r.position.x + 14.0
	var weite := r.size.x - 26.0
	var y := r.position.y + 13.0
	_holo(Vector2(x, y), tr_("OBERKOMMANDO"), Stil.NORMAL, HangarSonde.LILA.lightened(0.15))
	y += 16.0
	_holo(Vector2(x, y), "SONDE 7", Stil.GROSS, lila)   # sprache: fest (Name)
	y += 14.0
	Stil.schreibe(ci, Vector2(x, y), "%s · %s" % [tr_("Kommandantin"), tr_("Befehl 24")], Stil.NORMAL, Stil.HOLO_TEXT)
	y += 8.0
	ci.draw_rect(Rect2(x, y, weite, 1.0), Color(lila, 0.45))
	y += 6.0
	var z := Nemesis.sonde_zaehler()
	var siege := 0
	for f: Dictionary in hangar.figuren:
		if str(f["was"]) == "aktiv":
			siege += int(((f["p"] as Dictionary).get("bilanz", {}) as Dictionary).get("er", 0))
	var aktive: int = hangar.figuren.filter(func(f: Dictionary) -> bool: return str(f["was"]) == "aktiv").size()
	for zeile: Array in [[tr_("Duelle mit dir"), int(z["begegnet"])], [tr_("Von dir vertrieben"), int(z["besiegt"])],
			[tr_("Benannte im Hangar"), aktive], [tr_("Siege ihrer Truppe"), siege]]:
		Stil.schreibe(ci, Vector2(x, y + 4.5), str(zeile[0]), Stil.KLEIN, BLASS)
		var w := str(zeile[1])
		Stil.schreibe(ci, Vector2(r.end.x - 12.0 - Stil.breite(w, Stil.NORMAL), y + 4.5), w, Stil.NORMAL, Color.WHITE)
		y += 12.0
	y += 6.0
	var maus: Vector2 = hangar._maus
	var halb := floorf((weite - 6.0) / 2.0)
	var knoepfe := [[Rect2(x, y, halb, 18.0), "appell", tr_("Appell")], [Rect2(x + halb + 6.0, y, halb, 18.0), "akten", tr_("Akten")]]
	y += 24.0
	if not hangar.ohne_start:
		knoepfe.append([Rect2(x, y, weite, 18.0), "start", tr_("Befehl 24 starten")])
		y += 24.0
	for k: Array in knoepfe:
		var kr: Rect2 = k[0]
		if str(k[1]) == "start" and not Profil.rogue_frei():
			ci.draw_colored_polygon(Stil.holo_umriss(kr, 4.0), GRUND)
			Stil.holo_feld(ci, kr, false)
			Stil.schreibe_mittig(ci, kr.get_center(), str(k[2]), Stil.NORMAL, Color(BLASS, 0.6))
			var b := tr_("Erst Classic gewinnen (Runde 20) – dann geht es weiter …")
			Stil.absatz(ci, Vector2(x, y - 2.0), b, weite, Stil.KLEIN, BLASS)
			y += Stil.absatz_groesse(b, weite, Stil.KLEIN).y + 2.0
			continue
		knopf(kr, str(k[2]), kr.has_point(maus))
		_sonde_knoepfe.append([kr, k[1]])
	_karte_h = ceilf(y + 4.0 - r.position.y)


func sonde_knopf_bei(u: Vector2) -> String:
	for k: Array in _sonde_knoepfe:
		if (k[0] as Rect2).has_point(u):
			return str(k[1])
	return ""


## Infofenster eines Degradierten – klein, direkt über ihm (keine Kamerafahrt, keine große Karte).
const KLEIN_B := 150.0
var _klein_h := 60.0


func _klein_rect(f: Dictionary) -> Rect2:
	var kopf: Vector2 = hangar.ui_ort(f, 1.0)
	var x := clampf(kopf.x - KLEIN_B / 2.0, 8.0, 632.0 - KLEIN_B)
	var y := clampf(kopf.y - 6.0 - _klein_h, 30.0, 322.0 - _klein_h)
	return Rect2(roundf(x), roundf(y), KLEIN_B, _klein_h)


func _karte_klein(f: Dictionary) -> void:
	var auf := 1.0 if hangar._sofort else UiBewegung.auf(hangar._t - _karte_seit)
	var r := _klein_rect(f)
	_tafel(r, auf)
	hilfe_rects.clear()
	if auf < 1.0:
		return
	var p: Dictionary = f["p"]
	var x := r.position.x + 9.0
	var weite := r.size.x - 18.0
	var y := r.position.y + 10.0
	_holo(Vector2(x, y), tr_("DEGRADIERT"), Stil.KLEIN, Color("9aa0b0"))
	if str(f["datum"]) != "":
		var d := datum_kurz(str(f["datum"]))
		Stil.schreibe(ci, Vector2(r.end.x - 9.0 - Stil.breite(d, Stil.KLEIN), y), d, Stil.KLEIN, BLASS)
	y += 12.0
	_holo(Vector2(x, y), kuerzen(str(p.get("name", "?")).to_upper(), weite, Stil.NORMAL), Stil.NORMAL, GELB)
	y += 11.0
	Stil.schreibe(ci, Vector2(x, y), "%s · %s" % [tr_(Nemesis.dienstgrad(p)), tr_("Rang %d") % int(p.get("rang", 1))], Stil.KLEIN, Stil.HOLO_TEXT)
	y += 10.0
	Stil.schreibe(ci, Vector2(x, y), kuerzen(tr_("Bilanz") + ": " + Nemesis.satz(Nemesis.bilanz_text(p)), weite, Stil.KLEIN), Stil.KLEIN, Color.WHITE)
	y += 6.0
	var text := tr_("Ein Neuer hat seinen Platz in der Liste.")
	Stil.absatz(ci, Vector2(x, y), text, weite, Stil.KLEIN, BLASS)
	y += Stil.absatz_groesse(text, weite, Stil.KLEIN).y + 2.0
	y = _pillen(p, Vector2(x, y), weite)
	_klein_h = ceilf(y + 6.0 - r.position.y)


func karte(f: Dictionary) -> void:
	if str(f["was"]) == "versetzt":
		_karte_klein(f)
		return
	var auf := 1.0 if hangar._sofort else UiBewegung.auf(hangar._t - _karte_seit)
	var r := karte_rect()
	r.size.y = roundf(r.size.y * lerpf(0.35, 1.0, auf))
	_tafel(r, auf)
	hilfe_rects.clear()
	if auf < 1.0:
		return
	var p: Dictionary = f["p"]
	var aktiv := str(f["was"]) == "aktiv"
	var x := r.position.x + 14.0
	var weite := r.size.x - 26.0
	var y := r.position.y + 13.0
	var kopf := tr_("DEGRADIERT")
	if aktiv:
		kopf = tr_("NEU GESUCHT") if bool(f.get("neu", false)) else tr_("GESUCHT")
	_holo(Vector2(x, y), kopf, Stil.NORMAL, ROT if aktiv else Color("9aa0b0"))
	if str(f["datum"]) != "":
		var d := datum_kurz(str(f["datum"]))
		Stil.schreibe(ci, Vector2(r.end.x - 12.0 - Stil.breite(d, Stil.KLEIN), y), d, Stil.KLEIN, BLASS)
	y += 16.0
	var nb := _holo(Vector2(x, y), str(p.get("name", "?")).to_upper(), Stil.GROSS, GELB)
	if str(p.get("beiname", "")) != "":
		Stil.schreibe(ci, Vector2(x + nb + 6.0, y + 1.0), tr_("‚%s‘") % tr_(str(p["beiname"])), Stil.NORMAL, GELB.lightened(0.25))
	var rang := int(p.get("rang", 1))
	var winkel := Nemesis.rangwinkel(rang)
	y += 11.0 + winkel.get_height() / 2.0
	ci.draw_texture_rect(winkel, Rect2(Vector2(x, roundf(y - winkel.get_height() / 2.0)), winkel.get_size()), false)
	Stil.schreibe(ci, Vector2(x + 19.0, y), "%s · %s" % [tr_(Nemesis.dienstgrad(p)), tr_("Rang %d") % rang], Stil.NORMAL, Stil.HOLO_TEXT)
	y = roundf(y + 4.0 + winkel.get_height() / 2.0)
	ci.draw_rect(Rect2(x, y, weite, 1.0), Color(Stil.HOLO_HELL, 0.35))
	y += 5.0
	if not aktiv:
		var text := tr_("Ein Neuer hat seinen Platz in der Liste.")
		Stil.absatz(ci, Vector2(x, y), text, weite, Stil.NORMAL, Stil.HOLO_TEXT)
		y += Stil.absatz_groesse(text, weite, Stil.NORMAL).y + 3.0
		y = _pillen(p, Vector2(x, y), weite)
		_karte_h = ceilf(y + 10.0 - r.position.y)
		return
	var maus: Vector2 = hangar._maus
	var offen := ""
	var offen_y := 0.0
	for z: Array in Hangar.karten_zeilen_alle(p):
		var name := str(z[0])
		if name == "Titel":
			if Nemesis.titel_text(p) == "":
				continue
			Stil.schreibe(ci, Vector2(x, y + 7.0), tr_(name), Stil.KLEIN, BLASS)
			y = _pillen(p, Vector2(x + SPALTE, y + 1.0), weite - SPALTE) + 1.0
			continue
		var wert := Nemesis.satz(str(z[1]))   # die Werte bleiben deutsch (Prüfung), übersetzt wird hier
		if name == "Spielt wie du":
			if wert == "—":
				continue
			wert = kuerzen(wert, weite - SPALTE, Stil.KLEIN)
		var hoch := Stil.absatz_groesse(wert, weite - SPALTE, Stil.KLEIN).y
		var zeile := Rect2(x - 3.0, y - 1.0, weite + 6.0, hoch + 2.0)
		var hilfe := ERKLAERBAR.has(name) and wert != "—"
		if hilfe:
			hilfe_rects.append([zeile, name])
			if zeile.has_point(maus):
				offen = name
				offen_y = zeile.position.y
				Stil.holo_feld(ci, zeile, true)
		Stil.schreibe(ci, Vector2(x, y + 4.5), tr_(name), Stil.KLEIN, BLASS)
		Stil.absatz(ci, Vector2(x + SPALTE, y), wert, weite - SPALTE, Stil.KLEIN, BLASS if wert in ["?", "—"] else Color.WHITE)
		if hilfe:   # kleines „i“: hier gibt es eine Erklärung
			Stil.schreibe(ci, Vector2(r.end.x - 15.0, y + 4.5), "i", Stil.KLEIN, Stil.HOLO_TEXT if name == offen else Color(Stil.HOLO_HELL, 0.75))
		y += hoch + 3.0
	y = _chronik(p, Vector2(x, y + 3.0), weite)
	_karte_h = ceilf(minf(y + 9.0, KARTE_UNTEN) - r.position.y)
	if offen != "":
		_hilfe(erklaerung(offen, p), offen_y)


## Titel als kleine Holo-Pillen; gibt die untere Kante zurück.
func _pillen(p: Dictionary, ort: Vector2, weite: float) -> float:
	var titel: Variant = p.get("titel", [])
	if not (titel is Array) or (titel as Array).is_empty():
		return ort.y
	var x := ort.x
	var y := ort.y
	for t: Variant in (titel as Array):
		var b := ceilf(Stil.breite(tr_(str(t)), Stil.KLEIN)) + 10.0
		if x + b > ort.x + weite and x > ort.x:
			x = ort.x
			y += 14.0
		var r := Rect2(roundf(x), roundf(y), b, 12.0)
		Stil.holo_feld(ci, r, false, Stil.HOLO, GELB)
		Stil.schreibe_mittig(ci, r.get_center(), tr_(str(t)), Stil.KLEIN, GELB.lightened(0.3))
		x += b + 4.0
	return y + 14.0


func _chronik(p: Dictionary, ort: Vector2, weite: float) -> float:
	var liste := chronik_kurz(p.get("chronik", []) as Array)
	if liste.is_empty():
		return ort.y
	var y := ort.y
	ci.draw_rect(Rect2(ort.x, y, weite, 1.0), Color(Stil.HOLO_HELL, 0.35))
	_holo(Vector2(ort.x, y + 9.0), tr_("Chronik"), Stil.NORMAL, Stil.HOLO_TEXT)
	y += 17.0
	for c: Dictionary in liste.slice(0, CHRONIK_ZEILEN):
		var text := str(c["text"])
		var tx := ort.x + 42.0
		var hoch := Stil.absatz_groesse(text, weite - 42.0, Stil.KLEIN).y
		if y + hoch > KARTE_UNTEN - 8.0:
			break
		_zeichen(str(c["art"]), Vector2(ort.x, roundf(y + 1.0)))
		Stil.schreibe(ci, Vector2(ort.x + 11.0, y + 4.5), datum_kurz(str(c["datum"])), Stil.KLEIN, BLASS)
		Stil.absatz(ci, Vector2(tx, y), text, weite - 42.0, Stil.KLEIN, Color.WHITE)
		y += hoch + 2.0
	return y


## „2026-11-27“ → „27.11.“
static func datum_kurz(d: String) -> String:
	var t := d.split("-")
	return "%s.%s." % [t[2], t[1]] if t.size() == 3 else d


## Ereignisart eines Chronik-Satzes (die Sätze schreibt nemesis.gd / nemesis_gewohnheiten.gd / nemesis_herausforderer.gd).
static func ereignis(text: String) -> String:
	if text.begins_with("Feldbeförderung") or text.begins_with("Rang "):
		return "rang"
	if text.contains("Zusatztitel"):   # sprache: fest (gespeicherter Chronik-Satz)
		return "titel"
	if text.begins_with("von Brakk kampfunfähig") or text.begins_with("in den Schild"):
		return "bergung"
	if text.begins_with("hat Brakk erledigt") or text.begins_with("hat Brakk im Duell"):
		return "sieg"
	if text.contains("abgeschaut"):
		return "gelernt"
	if text.begins_with("fordert Brakk"):
		return "duell"
	if text.begins_with("Schwäche"):
		return "schwaeche"
	return "sonst"


## Chronik für den Steckbrief: neueste zuerst, gleiche Ereignisse desselben Tages in einer Zeile („5× kampfunfähig
## geschossen“); „in den Schild geborgen“ gehört zur Bergung. Je {"datum", "art", "text", "n"}.
static func chronik_kurz(chronik: Array) -> Array:
	var aus: Array = []
	var wo := {}
	for i in range(chronik.size() - 1, -1, -1):
		var c: Variant = chronik[i]
		var text := str((c as Dictionary).get("text", "")) if c is Dictionary else str(c)
		var datum := str((c as Dictionary).get("datum", "")) if c is Dictionary else ""
		var art := ereignis(text)
		var k := "%s|%s" % [datum, "bergung" if art == "bergung" else text]
		var zaehlt := 0 if text.begins_with("in den Schild") else 1
		if wo.has(k):
			(aus[wo[k]] as Dictionary)["n"] = int(aus[wo[k]]["n"]) + zaehlt
		else:
			wo[k] = aus.size()
			aus.append({"datum": datum, "art": art, "text": text, "n": zaehlt})
	for e: Dictionary in aus:
		var n := maxi(1, int(e["n"]))
		if str(e["art"]) == "bergung":
			e["text"] = TranslationServer.translate("von dir kampfunfähig geschossen")
		elif str(e["art"]) == "gelernt":
			e["text"] = TranslationServer.translate("von dir abgeschaut: %s") % Sprache.t(str(e["text"]).get_slice(": ", 1))
		e["text"] = Nemesis.satz(str(e["text"]).replace(" versetzt", " degradiert"))   # angezeigt „degradiert“, gespeichert bleibt „versetzt“
		if n > 1:
			e["text"] = "%d× %s" % [n, str(e["text"])]
	return aus


# ------------------------------------------------------------------ Erklärfenster

## Was das im Kampf bedeutet: je [Überschrift, Text, Konter] (Texte aus nemesis_faehigkeiten/-gewohnheiten/-herausforderer).
static func erklaerung(zeile: String, p: Dictionary) -> Array:
	var aus: Array = []
	match zeile:
		"Fähigkeit":
			for f: Variant in NemesisFaehigkeiten.von_person(p):
				aus.append([Sprache.t(NemesisFaehigkeiten.name_von(str(f))), faehigkeit_text(str(f)), Sprache.t(str(NemesisFaehigkeiten.KONTER.get(str(f), "")))])
		"Gelernt von dir":
			for a: Variant in NemesisGewohnheiten.von_person(p):
				var du := Sprache.t(str(NemesisGewohnheiten.BRAKK.get(str(a), "")))
				aus.append([Sprache.t(NemesisGewohnheiten.name_von(str(a))), Sprache.t("%s. Er %s.") % [du.left(1).to_upper() + du.substr(1), Sprache.t(str(NemesisGewohnheiten.WIRKUNG.get(str(a), "")))],
					Sprache.t(str(NemesisGewohnheiten.KONTER.get(str(a), "")))])
		"Vergeltung":
			var name := str(p.get("vergeltung", ""))
			var was := ""
			for k: String in NemesisHerausforderer.WAFFEN:
				if str(NemesisHerausforderer.WAFFEN[k]) == name:
					was = str(NemesisHerausforderer.VERGELTUNG_TEXT.get(k, ""))
			for k: String in BrakkFortschritt.RINGE:
				if str((BrakkFortschritt.RINGE[k] as Dictionary).get("name", "")) == name:
					was = str(NemesisHerausforderer.VERGELTUNG_TEXT.get(k, ""))
			aus.append([Sprache.t(name), TranslationServer.translate("Im Duell setzt er deine eigene Waffe gegen dich ein.") + (" " + TranslationServer.translate("Dich erwartet: %s.") % Sprache.t(was) if was != "" else ""), ""])
	return aus


static func faehigkeit_text(f: String) -> String:
	var w: Dictionary = Werte.NEMESIS_FAEHIGKEITEN.get(f, {})
	match f:
		"unterdrueckung":
			return TranslationServer.translate("Legt an und hält %d s Dauerfeuer in einen festen Kegel. Darin bist du %d %% langsamer.") % [roundi(float(w["dauer"])), roundi((1.0 - float(w["bremse"])) * 100.0)]
		"sturmlauf":
			return TranslationServer.translate("Ruft und rennt %d s lang mit doppeltem Tempo auf dich zu, dann eine Salve aus nächster Nähe mit doppeltem Schaden.") % roundi(float(w["dauer"]))
		"markierung":
			return TranslationServer.translate("Zielt mit einem orangen Strahl. Trifft er, kennen alle Trupps %d s lang deinen Ort.") % roundi(float(w["dauer"]))
		"durchschuss":
			return TranslationServer.translate("Lädt sichtbar auf, dann geht sein Schuss durch genau einen Erdwall.")
		"sperrbrand":
			return TranslationServer.translate("Legt dir ein Brandfeld in den Laufweg. Ein Kreis am Boden warnt %d s vorher.") % roundi(float(w["warnung"]))
		"ausraeuchern":
			return TranslationServer.translate("Wirft Plasma im hohen Bogen über den Wall in deine Deckung. Dort brennt es %d s.") % roundi(float(w["brand"]))
	return ""


func _hilfe(teile: Array, y: float) -> void:
	if teile.is_empty():
		return
	var weite := HILFE_B - 18.0
	var h := 8.0
	for t: Array in teile:
		h += 13.0 + Stil.absatz_groesse(str(t[1]), weite, Stil.KLEIN).y + 5.0
		if str(t[2]) != "":
			h += Stil.absatz_groesse(tr_("Konter: %s") % str(t[2]), weite, Stil.KLEIN).y + 5.0
	var r := Rect2(KARTE_X - HILFE_B - 8.0, clampf(y - 8.0, 30.0, 322.0 - h), HILFE_B, ceilf(h)).abs()
	_tafel(r, 1.0)
	ci.draw_line(Vector2(r.end.x, y + 5.0), Vector2(KARTE_X + 10.0, y + 5.0), Color(Stil.HOLO_TEXT, 0.8), 1.0)
	var ty := r.position.y + 12.0
	for t: Array in teile:
		_holo(Vector2(r.position.x + 10.0, ty), str(t[0]), Stil.NORMAL, Color.WHITE)
		ty += 8.0
		Stil.absatz(ci, Vector2(r.position.x + 10.0, ty), str(t[1]), weite, Stil.KLEIN, Stil.HOLO_TEXT)
		ty += Stil.absatz_groesse(str(t[1]), weite, Stil.KLEIN).y + 3.0
		if str(t[2]) != "":
			var k := tr_("Konter: %s") % str(t[2])
			Stil.absatz(ci, Vector2(r.position.x + 10.0, ty), k, weite, Stil.KLEIN, GELB)
			ty += Stil.absatz_groesse(k, weite, Stil.KLEIN).y + 5.0
		ty += 7.0


# ------------------------------------------------------------------ Akten (N6)

## Die Befehl-24-Karten als Aktenblätter: je Abschnitt ein Blatt, die Karte ist die Mappe darüber.
func akten_auf() -> void:
	_akten_seit = hangar._t
	_akten.clear()
	akten_wahl = 0
	for k: Dictionary in [NemesisGewohnheiten.lexikon_karte(Nemesis.gesehen_gesamt()), Nemesis.lexikon_karte()]:
		var kopf := str(k["name"]).trim_prefix("Befehl 24 · ")   # sprache: fest (Kennung; übersetzt beim Zeichnen)
		for a: Array in (k["abschnitte"] as Array):
			_akten.append({"kopf": kopf, "marke": str(k.get("marke", "")), "unter": str(k.get("unter", "")), "titel": str(a[0]), "farbe": a[1],
				"zeilen": a[2], "werte": k.get("werte", [])})


func akten_zahl() -> int:
	return _akten.size()


## Rechtecke der Blätter in der Liste links (vor jeder neuen Mappe steht ihre Überschrift).
func akten_rects() -> Array:
	var aus: Array = []
	var y := AKTEN.position.y + 32.0
	var kopf := ""
	for a: Dictionary in _akten:
		if str(a["kopf"]) != kopf:
			kopf = str(a["kopf"])
			y += 17.0 if aus.is_empty() else 23.0
		aus.append(Rect2(AKTEN.position.x + 16.0, y, AKTEN_LISTE - 22.0, AKTEN_ZEILE - 1.0))
		y += AKTEN_ZEILE
	return aus


func akten_klick(u: Vector2) -> void:
	var rects := akten_rects()
	for i in rects.size():
		if (rects[i] as Rect2).has_point(u) and i != akten_wahl:
			akten_wahl = i
			Ton.spiele(hangar, "reiter", 0.0, 0.0, "ui-klick")


func akten() -> void:
	var auf := 1.0 if hangar._sofort else UiBewegung.auf(hangar._t - _akten_seit)
	ci.draw_rect(Rect2(-200, -200, 1040, 760), Color(0.02, 0.01, 0.05, 0.45 * auf))
	var r := AKTEN
	r.size.x = roundf(r.size.x * lerpf(0.4, 1.0, auf))
	_tafel(r, auf)
	if auf < 1.0 or _akten.is_empty():
		return
	_holo(Vector2(r.position.x + 16.0, r.position.y + 17.0), tr_("AKTEN · BEFEHL 24"), Stil.GROSS, Color.WHITE)
	ci.draw_rect(Rect2(r.position.x + 16.0, r.position.y + 28.0, r.size.x - 32.0, 1.0), Color(Stil.HOLO_TEXT, 0.5))
	ci.draw_rect(Rect2(r.position.x + AKTEN_LISTE, r.position.y + 36.0, 1.0, r.size.y - 48.0), Color(Stil.HOLO_HELL, 0.3))
	var rects := akten_rects()
	var kopf := ""
	for i in _akten.size():
		var a: Dictionary = _akten[i]
		var z: Rect2 = rects[i]
		if str(a["kopf"]) != kopf:
			kopf = str(a["kopf"])
			var ky := z.position.y - 8.0
			_holo(Vector2(z.position.x - 4.0, ky), tr_(kopf), Stil.NORMAL, Stil.KUPFER.lightened(0.25))
			var m := str(a["marke"])
			Stil.schreibe(ci, Vector2(z.end.x - Stil.breite(m, Stil.KLEIN), ky), m, Stil.KLEIN, BLASS)
		var an := i == akten_wahl
		if an or z.has_point(hangar._maus):
			Stil.holo_feld(ci, z, an)
		Stil.schreibe(ci, Vector2(z.position.x + 7.0, z.get_center().y), kuerzen(str(a["titel"]), z.size.x - 12.0, Stil.NORMAL), Stil.NORMAL,
			Color.WHITE if an else (BLASS if str(a["titel"]) == "???" else Stil.HOLO_TEXT))
	_blatt(_akten[clampi(akten_wahl, 0, _akten.size() - 1)], Rect2(r.position.x + AKTEN_LISTE + 14.0, r.position.y + 40.0, r.size.x - AKTEN_LISTE - 30.0, r.size.y - 52.0))


func _blatt(a: Dictionary, r: Rect2) -> void:
	var y := r.position.y + 4.0
	_holo(Vector2(r.position.x, y), str(a["titel"]), Stil.GROSS, a["farbe"])
	y += 15.0
	Stil.schreibe(ci, Vector2(r.position.x, y), str(a["unter"]), Stil.KLEIN, BLASS)
	y += 10.0
	var klein := (a["zeilen"] as Array).size() > 3
	for zeile: Variant in (a["zeilen"] as Array):
		var text := str(zeile).replace(tr_("Wenn du "), tr_("Du ")).replace(tr_(": er "), tr_(". Er "))   # „Wenn du kletterst oft …: er …“ (Lexikon-Satz)
		var konter := text.begins_with(tr_("Konter: %s") % "")
		Stil.absatz(ci, Vector2(r.position.x, y), text, r.size.x, Stil.KLEIN if klein else Stil.NORMAL, GELB if konter else Stil.HOLO_TEXT)
		y += Stil.absatz_groesse(text, r.size.x, Stil.KLEIN if klein else Stil.NORMAL).y + (4.0 if klein else 6.0)
	y += 4.0
	for w: Variant in (a["werte"] as Array):
		Stil.schreibe(ci, Vector2(r.position.x, y + 4.0), str((w as Array)[0]), Stil.KLEIN, BLASS)
		Stil.schreibe(ci, Vector2(r.position.x + 60.0, y + 4.0), str((w as Array)[1]), Stil.KLEIN, Color.WHITE)
		y += 11.0
	# wer diese Angewohnheit gerade trägt
	var traeger := PackedStringArray()
	for f: Dictionary in hangar.figuren:
		if str(f["was"]) == "aktiv" and NemesisGewohnheiten.von_person(f["p"] as Dictionary).any(func(x: Variant) -> bool: return Sprache.t(NemesisGewohnheiten.name_von(str(x))) == str(a["titel"])):   # der Titel ist übersetzt
			traeger.append("%s %s" % [tr_(Nemesis.dienstgrad(f["p"] as Dictionary)), str((f["p"] as Dictionary)["name"])])
	if not traeger.is_empty():
		Stil.absatz(ci, Vector2(r.position.x, y), tr_("Trägt gerade: %s") % ", ".join(traeger), r.size.x, Stil.NORMAL, Stil.KUPFER.lightened(0.25))
