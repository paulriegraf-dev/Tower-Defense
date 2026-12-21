extends CanvasLayer
## Neue Oberfläche im Spiel (16.11.2026, Platzhalter): Inseln an den Bildrändern statt Leisten.
##   oben links   Leben, Budget, Zins (Zins nur in der Bauphase)
##   oben Mitte   Runde und nächste Welle als Gegnerbilder mit Anzahl, „Neu“-Abzeichen
##   oben rechts  Übersicht [I], Formationen [H], Schadensliste [Tab], abgesetzt das Hauptmenü
##   unten Mitte  Konsole mit Sechseck-Kacheln (Bauwerk, Preisschild, Taste in der Ecke)
##   unten rechts Start-Emblem und Tempo, darüber die Weganzeige (Bauphase)
## Tipps erscheinen nur noch über der Konsole: zur Kachel unter der Maus bzw. zum gewählten Werkzeug, dazu Meldungen
## und Warnungen. 02.12. (UI Block J): alles Eingeblendete ist Hologramm (Stil.holo_insel/holo_pille/titel); Bauleiste,
## Konsole, Monitor, Klappe, Start und Tempo bleiben Metall. Gezeichnet wird im Raster 640×360: Die Wurzel ist zweifach skaliert (Spielfenster 1280×720), bei
## 1920×1080 ist ein UI-Pixel also 3 Bildschirmpixel.

const Stil := preload("res://scripts/ui/ui_stil.gd")
var BREITE := 640.0   # sichtbare Fläche in UI-Pixeln (aspect expand: 640×360 oder breiter bzw. höher, Bildflaeche)
var HOEHE := 360.0
const RAND := 6.0
const BAU := 0      # wie main.gd Phase.BAU / KAMPF / ENDE
const KAMPF := 1

## Kacheln der Konsole: [Werkzeug, Symbol, Taste, Name]
const KACHELN := [
	[Karte.FABRIK, "fabrik", "1", "Fabrik"],
	[Karte.WALL, "wall", "2", "Erdwall"],
	[Karte.STELLUNG, "stellung", "3", "Stellung"],
	[Karte.TURM, "turm", "4", "Turm"],
	[Karte.BATTERIE, "batterie", "5", "Batterie"],
	[Karte.TOR, "tor", "6", "Tor"],
	[Karte.PANZER, "panzer", "7", "Wallpanzer"],
	[Karte.KOMMANDANT, "brakk", "8", "Brakk"],
]
## Zusatzkacheln je Anführer – Turm-Werkzeug mit festem Ziel: [Turmart, Symbol, Taste, Name, Tipp]
const WUNSCH_KACHELN := [
	["pliplop", "pliplop", "9", "PliPlop 3cK", "Klick auf ein freies Feld: Einzelwall und PliPlop in einem. Steht allein, mehrere erlaubt."],
	["truppen", "truppenturm", "0", "Truppenturm", "Auf einen Erdwall mit zwei freien Nachbarwällen (in einer Mauer oder an einer Ecke)."],
]
const WUNSCH_IN_LEISTE := false   # PliPlop und Truppenturm nur noch in der [4]-Tafel
const KACHEL_B := 28.0
const KACHEL_H := 40.0
const KACHEL_ABSTAND := 3.0
## Auf Touchgeräten sind die Kacheln so groß gezeichnet (28 UI-Pixel ≈ 5 mm am Handy, Ziel ≥ 9 mm).
const KACHEL_TOUCH := 1.75
var _kachel_faktor := 1.0
## Touch – langes Drücken zeigt den Tipp des Knopfs unter dem Finger (es gibt kein Überfahren mit der Maus).
var _touch_tipp: Control = null
var _touch_tipp_bis := 0.0

var spiel: Node
var schadensliste: Control         # setzt main.gd (Knopf oben rechts zeigt sie wie [Tab])
var wurzel: Control
var kacheln: Dictionary = {}       # Werkzeug -> Kachel
var wunsch_kacheln: Array = []     # Zusatzkacheln (Kachel, art = Turmart)
var start: Emblem
var tempo: Emblem
var menue: Emblem
var weg_grund: Control             # Weganzeige (main.gd setzt Text und Sichtbarkeit)
var weg_text: Label

var held_emblem: Control           # Held im Normalmodus: Emblem (ui/held_emblem.gd) …
var held_menue: Control            # … und Heldenmenü (ui/held_menue.gd)
var _status: Malflaeche
var _gegenueber: Malflaeche        # Portrait und Name des Phantom-Gegners
var _gegenueber_info: Dictionary = {}
var _welle: Malflaeche
var _auftraege: Malflaeche          # Liste der laufenden Aufträge
var _auftrag_zeilen: Array = []
var _auftrag_hoch := 0.0            # Höhe der Liste, zu _auftrag_zeilen
var _koffer_zeile := ""             # Paul: „[K] Koffer“ als letzte Zeile der Liste, solange er zugeklappt wartet
var _koffer_knopf: Emblem           # … und ihre Klickfläche (am Handy gibt es kein [K])
var _auftrag_stand: Array = []      # Phase und Zahl der Aufträge beim letzten Lesen
var _auftrag_ab := 0                # ab dann (ms) wieder lesen
const AUFTRAG_TAKT := 100           # so oft (ms) liest die Liste den Stand: je Bild wäre mit vielen Akten spürbar teuer
const AUFTRAG_BREITE := 172.0
const AUFTRAG_OBEN := 52.0         # Oberkante der Liste (RAND + Leben/Budget + Zeile „Gegnerweg …“)
const AUFTRAG_UNTEN := 262.0        # tiefer darf sie nicht reichen: dort beginnen Pauls Kombi-Zeile und Outfit-Leiste (PaulTafel.LEISTE)
const AUFTRAG_KURZ := 11.0          # Höhe eines Auftrags, von dem nur die Kopfzeile steht
var _auftrag_unter := -1            # gekürzter Auftrag unter der Maus: sein Text steht rechts daneben
const KOFFER_ZEILE_HOCH := 12.0
var _konsole: Malflaeche
var _tipp: Malflaeche
var _formen: Malflaeche          # Turm [4] gewählt: welche Wallform welchen Turm ergibt (16.11.)
var formen_offen := false        # die Formen-Tafel geht nur mit [4] bzw. Slot 4 auf und nach der Wahl einer Turmart zu
var _wahl_marke: Malflaeche      # kleine Marke über Slot 4: was bei geschlossener Tafel an der Maus hängt
var formvorlage := ""            # angeklickte Turmart: ihre Wallform liegt als Vorlage an der Maus
## Die fünf Turmformen als Raster 3×3 (Turm = T, Erdwall = #), Reihenfolge wie in der Übersicht.
const TURM_FORMEN := [
	["geschuetz", [".#.", "#T#", "..."]],
	["funk", [".#.", "#T#", ".#."]],
	["frost", ["T##", "#..", "#.."]],   # sprache: fest
	["lanze", ["#T#", "#.#", "..."]],
	["heil", ["#..", ".T.", "..#"]],
	["schild", [".##.", "#T.#", "#..#", ".##."]],   # Zitadelle (19.11., vorher Hof): Ring aus Erdwällen (Ecken egal), Stufe I–III, siehe ZITADELLE
]
## Zitadelle in drei Stufen (19.11.): Klick auf die Karte schaltet die Vorlage I → II → III → I.
const ZITADELLE := {
	"schild": [".##.", "#T.#", "#..#", ".##."],
	"schild2": [".####.", "#T...#", "#....#", "#....#", "#....#", ".####."],
	"schild3": [".######.", "#T.....#", "#......#", "#......#", "#......#", "#......#", "#......#", ".######."],
}
const SCHILD_FARBE := Color("b48cff")


## Kärtchen der Turmformen – beim Irrtürmer zusätzlich PliPlop und Truppenturm (Klick = dieser Turm
## wird gebaut, wie die Kacheln [9] und [0]).
static func formen_liste() -> Array:
	var l: Array = TURM_FORMEN.duplicate()
	if Werte.pliplop():
		l.append(["pliplop", ["...", ".T.", "..."]])
	if Werte.truppenturm():
		l.append(["truppen", ["...", "#T#", "..."]])
	return l.filter(func(f: Array) -> bool: return Werte.turmart_erlaubt(str(f[0])))   # Sonde 7 nur Funk und Heil


## Name, Formname und Farbe eines Kärtchens.
static func _form_info(art: String) -> Array:
	if art.begins_with("schild"):
		var st: String = {"schild": "I", "schild2": "II", "schild3": "III"}.get(art, "I")   # sprache: fest
		return [Sprache.t("Zitadelle"), Sprache.t("Stufe %s") % st if art != "schild" else "I · II · III", SCHILD_FARBE, Sprache.t("Zitadelle %s") % st]   # sprache: fest
	var d: Dictionary = Werte.TURMARTEN[art]
	var kurz: String = {"geschuetz": "Geschütz", "funk": "Funk", "frost": "Frost", "lanze": "Lanze", "heil": "Heil", "pliplop": "PliPlop", "truppen": "Truppen"}.get(art, art)
	var form: String = {"pliplop": "Freies Feld", "truppen": "In der Mauer"}.get(art, str(d["form"]))
	return [Sprache.t(kurz), Sprache.t(form), Color(str(d["farbe"])), Sprache.t(str(d["name"]))]
var _tipp_oben: Malflaeche
## Glyphen der Knöpfe oben rechts (13×12, von Hand gesetzt; Übersicht = Buch wie im Startmenü).
const GLYPHEN := {
	"balken": ["#.###########", "#.###########", "#............", "#.########...", "#.########...", "#............",
		"#.######.....", "#.######.....", "#............", "#.###........", "#.###........", "#............"],
	"raster": [".###.###.###.", ".###.###.###.", ".###.###.###.", ".............", ".###.....###.", ".###..#..###.",
		".###.....###.", ".............", ".###.....###.", ".###.....###.", ".###.....###.", "............."],
	"menue": [".............", "#############", "#############", ".............", ".............", "#########.###",
		"#########.###", ".............", ".............", "#############", "#############", "............."],
	"band": [".............", "#####.###....", "#####.###....", ".............", "...#######.##", "...#######.##",
		".............", "##.#####.....", "##.#####.....", ".............", "#############", "............."],
}
const KNOPF_G := 20.0
const KNOPF_TOUCH := 40.0   # am Handy: Knöpfe oben rechts, Tempo und Zurück mindestens 44 Bildpunkte (auch bei 915×412)
var _knopf_g := KNOPF_G
var _zurueck: Emblem        # nur am Handy: nimmt den letzten Bauschritt zurück wie [Z]
var _neu: Emblem
var _oben_rechts: Array[Emblem] = []
var _planer: Emblem
var _konsole_tief := 0.0           # im Kampf sinkt die Konsole ein Stück ab
var eingeklappt := false           # Bauleiste eingeklappt (16.11.: in der Vogelperspektive liegt sie über den unteren Feldern) – [B]
var _klapp_anteil := 0.0
var _klapp: Emblem
## Das Besondere an der Konsole (16.11.): Paul hat "a" gewählt = Monitor auf der linken Schulter. "b" (Lauflicht und
## Kabel zum Start-Emblem) bleibt nur über die Umgebungsvariable TD_KONSOLE=b erreichbar.
var entwurf := "a"
const SCHULTER := 44.0             # Breite der Schultern links und rechts (Platz für Monitor bzw. Kabelanschluss)
var _kampf_seit := -100.0          # Zeitpunkt des letzten Wellenstarts (Entwurf b: Puls zum Start)
var _war_kampf := false

# Was gerade angezeigt wird (in aktualisiere() gesammelt, in den _male_*-Funktionen gezeichnet)
var _leben := 0
var _budget_text := ""
var _zins := 0
var _beute_text := ""              # gesammelte Beute der laufenden Welle
var _angreifer := false
var _bauphase := true
var _runde_text := ""
var _welle_zeile := ""             # Text statt Gegnerbildern (Endkampf, laufende Welle)
var _gruppen: Array = []           # [Typ, Anzahl]
var _welle_zusatz := ""            # Leben-Faktor, Wurf
var _neu_text := ""
var _akte: Control                 # Rundenleiste unter der Welleninsel
var _akte_stand: Dictionary = {}
var _akte_klein := false           # eingeklappt: nur die Striche (9.12. abends: Leiste steckt jetzt in der Welleninsel)
var _welle_marke := ""             # „ELITE“ / „BOSS“ hinter „Runde n/20“ (statt interner Namen)
var _welle_marke_typ := ""         # Gegner der Elite/des Bosses (kleines Bild vor der Marke)
var _tipp_titel := ""
var _tipp_text := ""
var _tipp_warnung := false
var _tipp_oben_titel := ""
var _tipp_oben_text := ""
var _tipp_oben_x := 0.0            # Mitte des Knopfs, zu dem der Tipp gehört; < 0 = mittig unter der Welle
var _fehler := false               # kurzer Holo-Bildfehler (alle 3,7 s) – nur dann zeichnen die Inseln neu
var _auf_seit := {}                # Fläche -> seit wann sie offen ist (Aufblenden)
var _form_unter := -1              # Kärtchen der Turmformen unter der Maus
var _blaetter := {}
var _zuweis: Control
var _start_bild: Texture2D
var _metall: Texture2D            # abends: Konsole – gebürstetes Metall (PixelLab)
var _gitter: Texture2D            # abends: Lüftungsgitter an der rechten Schulter (PixelLab)
var _lampe_gruen: Texture2D       # abends: Statuslampe (PixelLab; rot = umgefärbt auf Palettenfarben)
var _lampe_rot: Texture2D
var _monitor_rahmen: Texture2D    # abends: Rahmen des Radar-Monitors (PixelLab, Bildschirm durchsichtig)
var _start_laeuft: Texture2D


# ------------------------------------------------------------------ Bausteine

## Fläche, die sich über einen Aufruf zeichnet (Inseln, Konsole, Tafeln).
class Malflaeche extends Control:
	var malen: Callable
	func _draw() -> void:
		if malen.is_valid():
			malen.call(self)


## Sechseck-Kachel der Konsole.
class Kachel extends Button:
	const Stil := preload("res://scripts/ui/ui_stil.gd")
	var typ := 0
	var art := ""
	var taste := ""
	var name_text := ""
	var preis := ""
	var preis_farbe := Color.WHITE
	var gewaehlt := false
	var bild: Texture2D        # Bausymbol (assets/neu/ui/bau_*.png, PixelLab 16.11.); ohne Bild das gezeichnete Symbol
	var portraet: Texture2D    # Held in Slot [8] – Porträt sauber ins Sechseck gesetzt (statt bild)
	# abends (Paul: Bauleiste „zu wenig, billig, effektlos“): Zustände mit Bewegung
	var frei_seit := -10.0     # eben freigeschaltet → kurzer Scan-Schimmer
	var leistbar := true       # Budget reicht (sonst entsättigt, Preis rot)
	var leistbar_seit := -10.0 # Budget reicht neu → Sockel leuchtet kurz golden
	static var _plakette: StyleBoxTexture = null

	static func _t() -> float:
		return Time.get_ticks_msec() / 1000.0

	## Läuft gerade eine Animation (HUD zeichnet die Kachel dann in jedem Bild neu)?
	func animiert() -> bool:
		var t := _t()
		return gewaehlt or (Touch.drueber(self) and not disabled) or t - frei_seit < 1.0 or t - leistbar_seit < 0.8 or t - gedrueckt_seit < 0.3 or button_pressed or is_pressed()

	var gedrueckt_seit := -10.0   # Vorgabe Paul: „mehr wie Knöpfe“ – Klick oder Zifferntaste – Kappe sackt ein und federt zurück

	func _ready() -> void:
		button_down.connect(drueck)

	func drueck() -> void:
		gedrueckt_seit = _t()
		queue_redraw()

	## Wie tief die Kappe steht: −1 Maus darüber (gehoben), +1 gewählt (eingerastet), +2 beim Drücken, dann federt sie zurück.
	func _tiefe(t: float) -> float:
		var ruhe := 1.0 if gewaehlt else (-1.0 if Touch.drueber(self) and not disabled else 0.0)
		if is_pressed() and not disabled:
			return 2.0
		var d := t - gedrueckt_seit
		if d < 0.3:
			return lerpf(2.0, ruhe, clampf((d - 0.06) / 0.24, 0.0, 1.0))
		return ruhe

	func _draw() -> void:
		var t := _t()
		var drueber := Touch.drueber(self) and not disabled
		var hoch := roundf(_tiefe(t))
		var boden := Vector2(size.x / 2.0, 18.0)       # Sockel in der Wanne – bleibt stehen
		var m := Vector2(size.x / 2.0, 16.0 + hoch)    # Kappe – bewegt sich
		var rand := Stil.LEUCHT if gewaehlt else (Stil.RAHMEN_HELL if drueber else Stil.RAHMEN)
		draw_colored_polygon(Stil.sechseck(boden + Vector2(0, 1), 28.0, 32.0), Color(0, 0, 0, 0.5 if not disabled else 0.3))   # Schatten
		if drueber or gewaehlt:   # Glühen um den Ring (knapp, damit es nicht an die Kante der Konsole stößt)
			var g := 0.22 + (0.12 * sin(t * 5.0) if gewaehlt else 0.0)
			draw_colored_polygon(Stil.sechseck(m, 31.0, 35.0), Color(Stil.LEUCHT, g))
		if t - leistbar_seit < 0.8 and not disabled:   # Budget reicht neu: goldener Puls
			var k := 1.0 - (t - leistbar_seit) / 0.8
			draw_colored_polygon(Stil.sechseck(m, 29.0 + (1.0 - k) * 6.0, 33.0 + (1.0 - k) * 6.0), Color(Stil.GOLD, 0.45 * k))
		# Tastenkörper: Kappe bis zum Sockel hinunter (je tiefer gedrückt, desto weniger Körper sichtbar)
		var koerper := rand.darkened(0.55)
		var y := boden.y
		while y > m.y:
			draw_colored_polygon(Stil.sechseck(Vector2(m.x, y), 28.0, 32.0), koerper)
			y -= 1.0
		draw_colored_polygon(Stil.sechseck(m, 28.0, 32.0), rand)
		draw_colored_polygon(Stil.sechseck(m, 25.0, 29.0), Stil.METALL)
		draw_colored_polygon(Stil.sechseck(m, 23.0, 27.0), Stil.METALL_DUNKEL if not disabled else Stil.METALL_TIEF)
		# Lichtkante oben links am Ring (Material statt flacher Fläche)
		var e := Stil.sechseck(m, 25.0, 29.0)
		draw_line(e[5], e[0], Color(Stil.RAHMEN_HELL, 0.8 if not disabled else 0.3), 1.0)
		draw_line(e[0], e[1], Color(Stil.RAHMEN_HELL, 0.45 if not disabled else 0.15), 1.0)
		draw_line(e[2], e[3], Color(0, 0, 0, 0.5), 1.0)
		draw_line(e[3], e[4], Color(0, 0, 0, 0.5), 1.0)
		var farbe := Stil.TEXT
		if gewaehlt:
			farbe = Stil.LEUCHT
		elif disabled:
			farbe = Stil.TEXT_BLASS.darkened(0.35)
		if portraet != null:
			var ton_p := Color.WHITE
			if disabled:
				ton_p = Color(0.42, 0.44, 0.5)
			elif gewaehlt:
				ton_p = Color(1.1, 1.15, 1.2)
			# Vorgabe Paul: „Porträts glatt machen“ – das Porträt füllt das innere Sechseck, an dessen Kante beschnitten –
			# vergrößert und gefiltert (Mipmaps), damit keine ungleich großen Pixel und kein überstehendes Quadrat entstehen
			var ecken := Stil.sechseck(m, 23.0, 27.0)
			var uv := PackedVector2Array()
			for q: Vector2 in ecken:
				uv.append(Vector2(0.5, 0.52) + (q - m) / 28.0)
			draw_colored_polygon(ecken, ton_p, uv, portraet)
			var rand_p := ecken.duplicate()
			rand_p.append(ecken[0])
			draw_polyline(rand_p, Stil.METALL_DUNKEL, 1.0, true)
		elif bild != null:
			var ton := Color.WHITE
			if disabled:
				ton = Color(0.42, 0.44, 0.5)
			elif gewaehlt:
				ton = Color(1.1, 1.15, 1.2)
			elif not leistbar:
				ton = Color(0.62, 0.62, 0.68)   # zu teuer: gedämpft
			Stil.bild(self, bild, m, 2, ton)
		else:
			Stil.symbol(self, art, m + Vector2(0, 1), 2.0, farbe)
		if t - frei_seit < 1.0:   # eben freigeschaltet: Scan-Schimmer läuft von oben nach unten durchs Sechseck
			var k := (t - frei_seit) / 1.0
			var sy := m.y - 14.0 + k * 28.0
			var halb := 12.5 * (1.0 - absf(sy - m.y) / 14.0) + 2.0
			draw_rect(Rect2(Vector2(m.x - halb, sy - 1.0), Vector2(halb * 2.0, 2.0)), Color(Stil.LEUCHT.lightened(0.4), 0.8 * (1.0 - k)))
			draw_colored_polygon(Stil.sechseck(m, 23.0, 27.0), Color(Stil.LEUCHT, 0.18 * (1.0 - k)))
		if gewaehlt:   # Eckklammern, die atmen (bleiben unterhalb der Konsolenkante)
			var o := 16.0 + sin(t * 4.0) * 1.0
			for sx: float in [-1.0, 1.0]:
				for sy: float in [-1.0, 1.0]:
					var c := m + Vector2(sx * (o - 2.0), sy * o)
					draw_rect(Rect2(c - Vector2(0 if sx < 0 else 3, 0), Vector2(4, 1)), Stil.LEUCHT)
					draw_rect(Rect2(c - Vector2(0, 0 if sy < 0 else 3), Vector2(1, 4)), Stil.LEUCHT)
		if preis != "":   # Plakette am Sockel angedockt: Halterung zur Kappe, bewegt sich nicht mit
			var hx := size.x / 2.0
			draw_rect(Rect2(Vector2(hx - 4.0, 30.0), Vector2(8, 4)), Stil.METALL_TIEF)
			draw_rect(Rect2(Vector2(hx - 3.0, 30.0), Vector2(1, 4)), Stil.RAHMEN)
			draw_rect(Rect2(Vector2(hx + 2.0, 30.0), Vector2(1, 4)), Stil.RAHMEN)
			_preis_plakette(Vector2(hx, 35.0))
		# Ziffer eingraviert: kleines vertieftes Feld oben links am Sockel
		var fr := Rect2(Vector2(0, 1), Vector2(7, 8))
		draw_rect(fr, Stil.METALL_TIEF)
		draw_rect(Rect2(fr.position, Vector2(fr.size.x, 1)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(Vector2(fr.position.x, fr.end.y - 1.0), Vector2(fr.size.x, 1)), Color(Stil.RAHMEN, 0.8))
		Stil.schreibe_mittig(self, fr.get_center() + Vector2(0, -0.5), taste, Stil.KLEIN, Stil.LEUCHT if not disabled else Stil.TEXT_BLASS.darkened(0.3))

	## Preis auf einer Metall-Plakette (PixelLab, assets/neu/ui/preis_plakette.png, als 9-Teil gestreckt); Anzahl „×n“ als
	## leuchtende LED-Ziffer.
	func _preis_plakette(mitte: Vector2) -> void:
		if _plakette == null:
			_plakette = StyleBoxTexture.new()
			if ResourceLoader.exists("res://assets/neu/ui/preis_plakette.png"):
				_plakette.texture = load("res://assets/neu/ui/preis_plakette.png")
				_plakette.texture_margin_left = 7
				_plakette.texture_margin_right = 7
				_plakette.texture_margin_top = 6
				_plakette.texture_margin_bottom = 6
				_plakette.modulate_color = Color(0.78, 0.8, 0.86)   # Fläche etwas dunkler: Gold liest sich besser
		if _plakette.texture == null:
			Stil.preisschild(self, mitte, preis, preis_farbe)
			return
		var gr := Stil.lesbar(Stil.KLEIN)
		var w := Stil.breite(preis, gr) + 18.0   # Platz für die Nieten links und rechts
		var r := Rect2(Vector2(roundf(mitte.x - w / 2.0), roundf(mitte.y - 8.0)), Vector2(roundf(w), 16.0))   # Bild hat 3 px Rand oben/unten
		draw_style_box(_plakette, r)
		var led := preis.begins_with("×")
		if led:   # LED: leichter Schein hinter der Ziffer
			draw_rect(Rect2(r.get_center() - Vector2(w / 2.0 - 7.0, 3.0), Vector2(w - 14.0, 6.0)), Color(preis_farbe, 0.18))
		Stil.schreibe_mittig(self, r.get_center() + Vector2(0, -0.5), preis, gr, preis_farbe)


## Achteckiges Emblem (Start, Tempo, Knöpfe oben rechts).
class Emblem extends Button:
	const Stil := preload("res://scripts/ui/ui_stil.gd")
	var malen: Callable      # zeichnet den Inhalt
	var leuchtet := false    # Rand dauerhaft hell (z. B. Start bereit)
	var warnt := false       # Rand rot (z. B. „Abbrechen?“)
	var nur_bild := false    # zeichnet nur malen (Start-Emblem als Pixelbild), keinen eigenen Rahmen

	func _draw() -> void:
		if size.x < 6.0 or size.y < 6.0:
			return
		if nur_bild:
			if malen.is_valid():
				malen.call(self)
			return
		var r := Rect2(Vector2.ZERO, size)
		var e := floorf(minf(size.x, size.y) * 0.28)
		var rand := Stil.RAHMEN
		if warnt:
			rand = Stil.ROT
		elif Touch.drueber(self) and not disabled:
			rand = Stil.LEUCHT
		elif leuchtet and not disabled:
			rand = Stil.LEUCHT.darkened(0.25)
		draw_colored_polygon(Stil.fase(r, e), rand)
		draw_colored_polygon(Stil.fase(r.grow(-1.0), e - 0.4), Stil.METALL)
		draw_colored_polygon(Stil.fase(r.grow(-2.0), e - 0.8), Stil.METALL_DUNKEL if not disabled else Stil.METALL_TIEF)
		# abends: gleiches Material wie die Konsole – Lichtkante oben links, Schattenkante unten rechts
		var f := Stil.fase(r.grow(-1.0), e - 0.4)
		if f.size() >= 8:
			draw_polyline(PackedVector2Array([f[6], f[7], f[0], f[1]]), Color(Stil.RAHMEN_HELL, 0.75 if not disabled else 0.3), 1.0)
			draw_polyline(PackedVector2Array([f[2], f[3], f[4], f[5]]), Color(0, 0, 0, 0.45), 1.0)
		if malen.is_valid():
			malen.call(self)


# ------------------------------------------------------------------ Aufbau

func _ready() -> void:
	if OS.get_environment("TD_KONSOLE") in ["a", "b"]:
		entwurf = OS.get_environment("TD_KONSOLE")
	if Touch.noetig() or OS.get_environment("TD_TOUCH") != "":   # TD_TOUCH: Touch-Leiste am PC ansehen
		_kachel_faktor = KACHEL_TOUCH
		_knopf_g = KNOPF_TOUCH
	# Zuweisungspfeil Fabrik -> Stellung (HD-2D): im Bild gezeichnet, unter den Inseln (16.11.)
	_zuweis = Control.new()
	_zuweis.size = Vector2(1280, 720)
	_zuweis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zuweis.draw.connect(_male_zuweisung)
	add_child(_zuweis)
	# „!“ über einer Stein-Schleuder, die in der Bauphase etwas von dir in Reichweite hat (16.11.)
	_warnung = Control.new()
	_warnung.size = Vector2(1280, 720)
	_warnung.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warnung.draw.connect(_male_schleuder_warnung)
	add_child(_warnung)
	wurzel = Control.new()
	wurzel.size = Vector2(BREITE, HOEHE)
	wurzel.scale = Vector2(2, 2)
	wurzel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wurzel)

	_status = _flaeche(_male_status)
	_gegenueber = _flaeche(_male_gegenueber)   # Phantom-Modus
	_gegenueber.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_welle = _flaeche(_male_welle)
	_akte = _flaeche(_male_akte)   # Rundenleiste mit Akten und Bossen
	_akte.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_akte.mouse_filter = Control.MOUSE_FILTER_STOP
	_akte.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_akte_klein = not _akte_klein
			_akte.accept_event())
	_auftraege = _flaeche(_male_auftraege)   # Pauls Aufträge, oben links unter Leben und Budget
	_koffer_knopf = _emblem(Vector2(AUFTRAG_BREITE, KOFFER_ZEILE_HOCH), func() -> void: spiel.paul.koffer_holen(), _male_koffer_zeile)
	_koffer_knopf.nur_bild = true
	_koffer_knopf.visible = false
	_tipp_oben = _flaeche(_male_tipp_oben)
	_konsole = _flaeche(_male_konsole)
	_konsole.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # abends: Metall gekachelt
	_konsole.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/neu/ui/konsole_metall.png"):
		_metall = load("res://assets/neu/ui/konsole_metall.png")
	if ResourceLoader.exists("res://assets/neu/ui/konsole_gitter.png"):
		_gitter = load("res://assets/neu/ui/konsole_gitter.png")
	if ResourceLoader.exists("res://assets/neu/ui/konsole_lampe_gruen.png"):
		_lampe_gruen = load("res://assets/neu/ui/konsole_lampe_gruen.png")
		_lampe_rot = load("res://assets/neu/ui/konsole_lampe_rot.png")
	if ResourceLoader.exists("res://assets/neu/ui/konsole_monitor.png"):
		_monitor_rahmen = load("res://assets/neu/ui/konsole_monitor.png")
	_tipp = _flaeche(_male_tipp)
	_formen = _flaeche(_male_formen)
	_formen.mouse_filter = Control.MOUSE_FILTER_STOP
	_formen.gui_input.connect(_formen_klick)
	_formen.mouse_exited.connect(func() -> void: _form_unter = -1)
	_wahl_marke = _flaeche(_male_wahl_marke)

	baue_kacheln()

	# Klappe über der Konsole: Bauleiste ein- und ausklappen [B]
	_klapp = _emblem(Vector2(18, 8), klappe, _male_klappe)
	_klapp.set_meta("tipp", "Bauleiste ein/aus [B]")

	# Start-Emblem als Pixelbild (PixelLab 16.11.; „läuft“ = gedimmte Fassung), 48×48 Bildpunkte = 48 UI-Pixel
	if ResourceLoader.exists("res://assets/neu/ui/start.png"):
		_start_bild = load("res://assets/neu/ui/start.png")
		_start_laeuft = load("res://assets/neu/ui/start_laeuft.png") if ResourceLoader.exists("res://assets/neu/ui/start_laeuft.png") else null
	var sg := 48.0 if _start_bild != null else 44.0
	start = _emblem(Vector2(sg, sg), spiel.starte_welle, _male_start)
	start.nur_bild = _start_bild != null
	start.position = Vector2(BREITE - RAND - sg, HOEHE - RAND - sg)
	var tg := 24.0 if _knopf_g == KNOPF_G else KNOPF_TOUCH
	tempo = _emblem(Vector2(tg, tg), spiel._tempo_umschalten, _male_tempo)
	tempo.position = Vector2(start.position.x - tg - 4.0, HOEHE - RAND - tg)
	tempo.set_meta("tipp", "Tempo [F]")
	if _knopf_g != KNOPF_G:
		_zurueck = _emblem(Vector2(tg, tg), func() -> void: spiel.bau_zurueck.zurueck(), _male_zurueck)
		_zurueck.position = tempo.position - Vector2(0, tg + 6.0)   # über Tempo: auch für den rechten Daumen
		_zurueck.set_meta("tipp", "Letzten Bau zurücknehmen [Z]")
		_zurueck.visible = false

	# oben rechts: Übersicht, Formationen, Schadensliste – abgesetzt das Hauptmenü
	# Holo-Glyphen ohne Platte wie im Startmenü
	var x := BREITE - RAND - _knopf_g
	var finger := _knopf_g != KNOPF_G   # am Handy weiter auseinander, sonst trifft der Daumen den Nachbarn
	menue = _glyphenknopf(x, pause_an, "menue", "Menü [Esc]", "Pause, Neustart, Einstellungen")
	x -= 18.0 if finger else 8.0
	for eintrag: Array in [["balken", "Schadensliste [Tab]", "Wer wie viel Schaden macht", _schadensliste_klick],
			["raster", "Formationen [H]", "Mauerformen zum Nachbauen", _formationen_klick],
			["buch", "Übersicht [I]", "Gegner, Truppen, Bauten, Regeln", _lexikon_klick]]:
		x -= _knopf_g
		_oben_rechts.append(_glyphenknopf(x, eintrag[3], eintrag[0], eintrag[1], eintrag[2]))
		x -= 12.0 if finger else 4.0
	# nur im Phantom-Angriff: Taktikplaner ein/aus (16.11.)
	x -= _knopf_g
	_planer = _glyphenknopf(x, _planer_klick, "band", "Taktikplaner [L]", "Deine Welle planen")
	_oben_rechts.append(_planer)

	held_emblem = preload("res://scripts/ui/held_emblem.gd").new()
	held_menue = preload("res://scripts/ui/held_menue.gd").new()
	for c: Control in [held_emblem, held_menue]:
		c.set("hud", self)
		c.set("spiel", spiel)
		wurzel.add_child(c)

	_neu = _emblem(Vector2(22, 12), _neu_klick, _male_neu)
	_neu.nur_bild = true
	_neu.visible = false

	# Weganzeige über Start und Tempo (Text und Sichtbarkeit setzt main.gd)
	weg_grund = _flaeche(func(ci: Control):
		Stil.holo_pille(ci, Rect2(Vector2.ZERO, ci.size), Stil.HOLO_HELL)
		Stil.schreibe(ci, Vector2(6, ci.size.y / 2.0), weg_text.text, Stil.KLEIN, Stil.HOLO_TEXT))
	weg_text = Label.new()   # trägt nur den Text (main.gd schreibt hinein), gezeichnet wird oben
	weg_text.visible = false
	weg_grund.add_child(weg_text)
	weg_grund.visible = false

	_baue_pause()
	_baue_wiedereinstieg()



## Kacheln der Bauleiste (Slots, MG-Nest, Figur [8], PliPlop/Truppenturm) – nach dem Anführer. 8.12.: eigene Funktion,
## damit die Sandbox sie beim Anführerwechsel neu baut (alte werden entfernt).
func baue_kacheln() -> void:
	for k: Variant in kacheln.values() + wunsch_kacheln:
		if is_instance_valid(k):
			(k as Node).queue_free()
	kacheln.clear()
	wunsch_kacheln.clear()
	for eintrag: Array in KACHELN:
		var k := Kachel.new()
		Stil.leerer_knopf(k)
		k.typ = eintrag[0]
		k.art = eintrag[1]
		k.taste = eintrag[2]
		k.name_text = eintrag[3]
		var pfad := "res://assets/neu/ui/bau_%s.png" % k.art
		if ResourceLoader.exists(pfad):
			k.bild = load(pfad)
		k.size = Vector2(KACHEL_B, KACHEL_H)
		k.scale = Vector2(_kachel_faktor, _kachel_faktor)
		k.pressed.connect(_nur_frei.bind(spiel.waehle.bind(k.typ)))
		_konsole.add_child(k)
		kacheln[k.typ] = k
	# Sonde 7 – die Stellung ist ein MG-Nest (eigenes Symbol und Name)
	if Werte.mg_stellung() and kacheln.has(Karte.STELLUNG):
		var ks: Kachel = kacheln[Karte.STELLUNG]
		ks.name_text = "MG-Nest"
		var nest_bild := "res://assets/neu/ui/bau_mg_nest_offen.png"
		if ResourceLoader.exists(nest_bild):
			ks.bild = load(nest_bild)
	# Slot [8] mit der Figur des Anführers – Name der Figur, Symbol vorerst wie Brakk
	if Werte.FIGUREN.has(Werte.figur()) and kacheln.has(Karte.KOMMANDANT):
		(kacheln[Karte.KOMMANDANT] as Kachel).name_text = str(Werte.FIGUREN[Werte.figur()]["name"])
		var fb := "res://assets/neu/ui/bau_%s.png" % Werte.figur()   # eigenes Kachelbild (aus dem Porträt)
		if ResourceLoader.exists(fb):
			(kacheln[Karte.KOMMANDANT] as Kachel).bild = load(fb)
	if kacheln.has(Karte.KOMMANDANT):
		var kk: Kachel = kacheln[Karte.KOMMANDANT]
		kk.portraet = portraet_glatt(Werte.figur())
		if kk.portraet != null:
			kk.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Irrtürmer – eigene Kacheln für PliPlop und Truppenturm. 8.12. (Paul): nicht mehr extra in der Leiste –
	# beide stehen in der Formen-Tafel von [4] bei den anderen Türmen (dort mit Preis); [9] und [0] wählen sie weiter direkt.
	for eintrag: Array in (WUNSCH_KACHELN if WUNSCH_IN_LEISTE else []):
		if (eintrag[0] == "pliplop" and not Werte.pliplop()) or (eintrag[0] == "truppen" and not Werte.truppenturm()):
			continue
		var k := Kachel.new()
		Stil.leerer_knopf(k)
		k.typ = Karte.TURM
		k.art = eintrag[0]
		k.taste = eintrag[2]
		k.name_text = eintrag[3]
		k.set_meta("tipp", eintrag[4])
		var pfad := "res://assets/neu/ui/bau_%s.png" % eintrag[1]
		if ResourceLoader.exists(pfad):
			k.bild = load(pfad)
		k.size = Vector2(KACHEL_B, KACHEL_H)
		k.scale = Vector2(_kachel_faktor, _kachel_faktor)
		k.pressed.connect(_nur_frei.bind(spiel.waehle_turm.bind(eintrag[0])))
		_konsole.add_child(k)
		wunsch_kacheln.append(k)

static var _portraets := {}


## Porträt eines Helden für die Kachel – viermal vergrößert (scharfe Pixel) und mit Mipmaps, damit es
## gefiltert verkleinert glatt aussieht, egal bei welcher Bildschirmgröße. null = kein Porträt.
static func portraet_glatt(held: String) -> Texture2D:
	if _portraets.has(held):
		return _portraets[held]
	var pfad := "res://assets/neu/ui/portraet_%s.png" % held
	var tex: Texture2D = null
	if ResourceLoader.exists(pfad):
		var img: Image = (load(pfad) as Texture2D).get_image()
		if img != null:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_portraets[held] = tex
	return tex


func _flaeche(malen: Callable) -> Malflaeche:
	var f := Malflaeche.new()
	f.malen = malen
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wurzel.add_child(f)
	return f


## Klickschutz: kurz nach dem Schließen einer Tafel nehmen Embleme und Kacheln keinen Druck an.
func _nur_frei(aktion: Callable) -> void:
	if not TafelKlick.gesperrt():
		aktion.call()


func _emblem(groesse: Vector2, aktion: Callable, malen: Callable) -> Emblem:
	var b := Emblem.new()
	Stil.leerer_knopf(b)
	b.size = groesse
	b.malen = malen
	b.pressed.connect(_nur_frei.bind(aktion))
	wurzel.add_child(b)
	return b


## Glyphenknopf oben rechts – ohne Platte, zeichnet sich ganz über _male_glyphe.
func _glyphenknopf(x: float, aktion: Callable, art: String, name_text: String, tipp: String) -> Emblem:
	var zeilen: Array = GLYPHEN.get(art, Startmenue.GLYPHEN["uebersicht"])
	var b := _emblem(Vector2(_knopf_g, _knopf_g), aktion, _male_glyphe.bind(zeilen, Stil.KUPFER if art == "band" else Stil.HOLO))
	b.nur_bild = true
	b.position = Vector2(x, RAND)
	if _knopf_g != KNOPF_G:   # Tippfläche bis an den oberen Rand
		b.position.y = 0.0
		b.size.y += RAND
	b.set_meta("titel", name_text)
	b.set_meta("tipp", tipp)
	return b


# ------------------------------------------------------------------ jedes Bild

func aktualisiere(_delta: float) -> void:
	var s := spiel
	var phase: int = s.phase
	_fehler = fposmod(_jetzt(), 3.7) < 0.08
	_angreifer = s.phantom_modus == "angriff"
	_bauphase = phase == BAU
	_leben = s.leben
	_budget_text = "∞" if s.sandbox else str(s.budget)
	_zins = s.zins_jetzt()
	_beute_text = tr("Beute %d") % s.beute if Werte.PRAEMIE_AM_ENDE and not _bauphase else ""   # Zähler in der Welle
	if not _bauphase and not s.sandbox:   # auch in der Welle sehen, was an Zinsen kommt (und dass ein Leck sie kostet)
		_beute_text += ("  ·  " if _beute_text != "" else "") + (tr("Zinsen +%d") % _zins if _zins > 0 or s.leben >= s._leben_vor_runde else tr("Zinsen weg (Leck)"))
	_gegenueber_info = s.phantom_partie.gegner_portrait()
	_gegenueber.visible = not _gegenueber_info.is_empty()
	if _gegenueber.visible and not RangVerzierung.plaetze(str(_gegenueber_info.get("profil", ""))).is_empty():
		_gegenueber.queue_redraw()   # Rang-1-Verzierung glimmt

	# --- Welle
	_runde_text = (tr("Runde %d · endlos") % s.welle) if Werte.ziel() == "endlos" else (tr("Runde %d/%d") % [s.welle, Werte.LETZTE_RUNDE])
	if phase == BAU and float(s.bauzeit_rest) >= 0.0:
		_runde_text += "  ·  " + tr("Bauzeit %d s") % ceili(float(s.bauzeit_rest))   # Bauzeit-Limit
	# Namen der Herausforderung und der Welle („Elitewellen“, „Erste Rudel“) sind interne Begriffe – raus
	_lies_auftraege()
	_auftrag_unter = _auftrag_bei(_auftraege.get_local_mouse_position()) if not Touch.finger or _touch_tipp == _auftraege else -1
	_bei_aenderung(_auftraege, [_auftrag_zeilen, _fehler, _auftrag_unter])
	_welle_zeile = ""
	_welle_zusatz = ""
	_gruppen = []
	var w: Dictionary = {}
	if s.endkampf:
		var hq_leben: int = ceili(s.hq.leben) if is_instance_valid(s.hq) else 0
		if _angreifer:
			_welle_zeile = tr("Dein HQ hält %d/%d · Durchgang %d") % [hq_leben, int(Werte.hq_leben()), s._durchgang]
		else:
			_welle_zeile = tr("Zerstöre das HQ: %d/%d") % [hq_leben, int(Werte.hq_leben())]
		var rest: float = s.patt_rest()
		if rest >= 0.0 and rest <= Phantom.PATT_WARNUNG_SEK:
			_welle_zusatz = tr("Patt in %d s") % ceili(rest)
	elif phase == KAMPF:
		w = s._welle
		_runde_text += "  ·  " + tr("noch %d") % (s._noch_offen() + s.gegner.size())
	else:
		w = s.naechste_welle()
	# erkennbar bleiben soll, ob Eliten oder ein Boss kommen
	_welle_marke = ""
	_welle_marke_typ = ""
	if not s.endkampf and s.phantom_modus != "angriff":   # Phantom-Verteidigung: Elite-Akt und Boss des Angreifers
		var ew_typ: String = s.elitewellen.typ_der_runde(s.welle)
		if ew_typ != "":
			_welle_marke = "BOSS" if s.elitewellen.boss_runde(s.welle) else "ELITE"
			_welle_marke_typ = ew_typ
		elif s.phantom_modus == "":
			var el: Array = (w.get("eliten", []) as Array).filter(func(e: Variant) -> bool: return str(e) != "")
			if not el.is_empty():   # je Trupp ein Eintrag, "" = ohne Elite
				_welle_marke = "ELITE"
				_welle_marke_typ = str(el[0]) if Werte.GEGNER.has(str(el[0])) else ""
	if not w.is_empty():
		for g: Dictionary in w.get("gruppen", []):
			_gruppen.append([str(g["typ"]), int(g["anzahl"])])
		if not is_equal_approx(float(w.get("leben_faktor", 1.0)), 1.0):
			_welle_zusatz = tr("Leben ×%.1f") % float(w["leben_faktor"])
		if not (w.get("wurf", []) as Array).is_empty():
			_welle_zusatz += ("  ·  " if _welle_zusatz != "" else "") + tr("Wurf")

	# Ansage: neue Gegner (normales Spiel) bzw. der Plan des Angreifers (Phantom-Verteidigung)
	_neu_text = ""
	if _bauphase and s.phantom_modus == "" and s.elitewellen.aktiv():
		_neu_text = s.elitewellen.neu_text(s.welle)   # Akt bzw. Boss allein, Neuheiten in der Bauphase danach
	elif _bauphase and s.phantom_modus == "":
		_neu_text = Werte.ansage(s.welle)   # Szenario-Wellen bringen ihre eigene Ansage
		var akt_text: String = s.elitewellen.ansage(s.welle)   # Sandbox: der dort gewählte Akt
		if akt_text != "":
			_neu_text = akt_text + ("\n" + _neu_text if _neu_text != "" else "")
	elif _bauphase and s.phantom_modus == "verteidigung" and not s.phantom_partie.trupps(s.welle).is_empty():
		_neu_text = tr("Plan des Angreifers: %s") % Phantom.plan_text(s.phantom_partie.trupps(s.welle))
		var elite_text: String = s.elitewellen.ansage(s.welle)   # Special und Boss des Angreifers
		if elite_text != "":
			_neu_text = elite_text + "\n" + _neu_text

	_flaeche_anpassen()   # ganze sichtbare Fläche; iPhone – nicht unter Notch und Home-Balken
	_aktualisiere_kacheln()
	_aktualisiere_oben_rechts()
	_aktualisiere_tipps()
	_ordne_an()
	held_emblem.aktualisiere(BREITE, HOEHE, _zurueck.position.y if _zurueck != null and _zurueck.visible else start.position.y)
	held_menue.aktualisiere(BREITE, HOEHE, held_emblem)
	if held_menue.visible and _tipp.visible and held_menue.get_rect().intersects(_tipp.get_rect()):   # Hinweistafel neben das Heldenmenü
		var rechts: float = held_menue.position.x + held_menue.size.x + 3.0
		if rechts + _tipp.size.x <= BREITE - 2.0 and not Rect2(Vector2(rechts, _tipp.position.y), _tipp.size).intersects(held_emblem.get_rect()):
			_tipp.position.x = rechts
		elif held_menue.position.x - _tipp.size.x - 3.0 >= 2.0:
			_tipp.position.x = held_menue.position.x - _tipp.size.x - 3.0
		elif spiel._meldung_zeit <= 0.0 or (spiel.kommandant != null and spiel._meldung == spiel.kommandant.kit.steuer_text()):
			_tipp.visible = false   # kein Platz daneben: ein bloßer Hinweis wartet, bis das Menü zu ist
	# Leistung – neu gezeichnet wird nur, was sich geändert hat (vorher alles in jedem Bild, ~1 ms am PC).
	# Überfahren mit der Maus und Größenwechsel zeichnen die Flächen selbst neu. In jedem Bild bleiben: die Konsole
	# (Monitor flimmert, Radar läuft), das Start-Emblem, solange es pulsiert, und die Zeichnungen im Spielfeld (Kamera).
	_bei_aenderung(_status, [_leben, _budget_text, _zins, _angreifer, _bauphase, _beute_text, _fehler])
	_bei_aenderung(_gegenueber, [_gegenueber_info, _fehler])
	_bei_aenderung(_welle, [_runde_text, _welle_zeile, _gruppen, _welle_zusatz, _fehler, _akte_stand, _welle_marke, _welle_marke_typ])
	if _welle_marke != "":
		_welle.queue_redraw()   # die ELITE/BOSS-Marke pulsiert
	_bei_aenderung(_tipp, [_tipp_titel, _tipp_text, _tipp_warnung, s._meldung_art, s._meldung_zeit > 0.0, s._meldung, _fehler])
	for f: Control in [_tipp, _tipp_oben, _formen]:
		_blende_auf(f)
	if _tipp_oben.visible:
		_tipp_oben.queue_redraw()
	_bei_aenderung(weg_grund, [weg_text.text])
	if _wahl_marke.visible:
		_bei_aenderung(_wahl_marke, [wahl_art(), _marke_preis(), s.budget, _fehler])
	if s.order24 != null:
		_welle.visible = false   # Befehl 24 – Runde und Gegnerweg gibt es hier nicht
		weg_grund.visible = false
	if s.brakk_modus:
		weg_grund.visible = false   # keine Weganzeige im Brakk-Modus (main.gd rechnet weiter – weg_info fürs Protokoll)
		if s.ego != null and s.ego.anzeige.holo.aktiv():
			_welle.visible = false   # Runde und Basis stehen in Holo-Feldern der Ego-Sicht (brakk_holo.gd)
			_status.visible = false
	for f: Control in [_konsole, _zuweis, _warnung, _formen]:
		f.queue_redraw()
	if not start.disabled and _start_bild != null:
		start.queue_redraw()
	else:
		_bei_aenderung(start, [start.disabled, start.leuchtet, start.warnt, _angreifer])
	_bei_aenderung(tempo, [tempo.disabled, tempo.leuchtet, tempo.warnt, s._tempo_faktor])
	for b: Emblem in [menue, _neu] + _oben_rechts:
		_bei_aenderung(b, [b.disabled, b.leuchtet, b.warnt])


## Tafel blendet beim Erscheinen auf (nur Deckkraft – die Lage steht sofort).
func _blende_auf(f: Control) -> void:
	if not f.visible:
		_auf_seit.erase(f)
		return
	if not _auf_seit.has(f):
		_auf_seit[f] = _jetzt()
	f.modulate.a = UiBewegung.auf(_jetzt() - float(_auf_seit[f]))


## Leistung – Fläche nur neu zeichnen, wenn sich geändert hat, was sie zeigt (`stand`).
func _bei_aenderung(c: CanvasItem, stand: Array) -> void:
	if not c.has_meta("stand") or c.get_meta("stand") != stand:
		c.set_meta("stand", stand)
		c.queue_redraw()


## Pauls Aufträge lesen: alle AUFTRAG_TAKT ms, sofort bei neuer Phase oder anderer Zahl von Aufträgen.
func _lies_auftraege() -> void:
	var a: Dictionary = spiel.auftrag
	_koffer_zeile = spiel.paul.koffer_zeile() if spiel.paul != null else ""
	var stand := [spiel.phase, Auftraege._liste(a).size(), spiel.welle, _koffer_zeile]
	if stand == _auftrag_stand and Time.get_ticks_msec() < _auftrag_ab:
		return
	_auftrag_stand = stand
	_auftrag_ab = Time.get_ticks_msec() + AUFTRAG_TAKT
	_auftrag_zeilen = Auftraege.zeilen(spiel, a) if not a.is_empty() else []
	_miss_auftraege()


func _miss_auftraege() -> void:
	_auftrag_hoch = 6.0   # je Auftrag Kopfzeile (Stufe, Name, Stand) und Text mit Lohn
	for z: Dictionary in _auftrag_zeilen:
		z["kurz"] = false
		z["hoch"] = 11.0 + ceilf(Stil.absatz_groesse(_auftrag_text(z), AUFTRAG_BREITE - 10.0, Stil.KLEIN).y) + 4.0 + 9.0 * (z.get("teile", []) as Array).size()
		_auftrag_hoch += float(z["hoch"])
	if _koffer_zeile != "":
		_auftrag_hoch += KOFFER_ZEILE_HOCH
	# zu viele: von unten her nur noch Kopfzeilen, entschiedene Aufträge zuerst
	for entschieden: bool in [true, false]:
		for i in range(_auftrag_zeilen.size() - 1, -1, -1):
			var z: Dictionary = _auftrag_zeilen[i]
			if AUFTRAG_OBEN + _auftrag_hoch <= AUFTRAG_UNTEN:
				return
			if not bool(z["kurz"]) and (str(z["zustand"]) in ["ja", "nein"]) == entschieden:
				_auftrag_hoch -= float(z["hoch"]) - AUFTRAG_KURZ
				z["kurz"] = true
				z["hoch"] = AUFTRAG_KURZ


## Nummer des gekürzten Auftrags an der Stelle `m` der Liste, sonst -1.
func _auftrag_bei(m: Vector2) -> int:
	if not _auftraege.visible or (spiel.paul != null and spiel.paul.tafel.modus != ""):
		return -1
	if m.x < 0.0 or m.x > AUFTRAG_BREITE:
		return -1
	var y := 6.0
	for i in _auftrag_zeilen.size():
		var z: Dictionary = _auftrag_zeilen[i]
		if m.y >= y and m.y < y + float(z["hoch"]):
			return i if bool(z["kurz"]) else -1
		y += float(z["hoch"])
	return -1


func _aktualisiere_kacheln() -> void:
	var s := spiel
	var phase: int = s.phase
	var ab_welle_2: bool = s.alles_frei()   # in manchen Herausforderungen alles ab Runde 1
	for typ: int in kacheln:
		var k: Kachel = kacheln[typ]
		k.visible = not _angreifer
		var aus: bool = (phase != BAU and not (phase == KAMPF and s.darf_in_welle(typ))) or (typ != Karte.FABRIK and not ab_welle_2) or _angreifer or s.herausforderung_sperrt(typ) != ""   # von der Herausforderung gesperrt
		var preis: int = s.kosten(typ)
		k.preis = str(preis)
		k.preis_farbe = Stil.GOLD if s.budget >= preis else Stil.WARN
		if typ == Karte.WALL and s.freie_waelle > 0:
			k.preis = "×%d" % s.freie_waelle
			k.preis_farbe = Stil.LEUCHT
		if typ == Karte.TURM:
			k.preis = ""   # Türme und Generator kosten verschieden – kein Preis an der Kachel
		if typ == Karte.KOMMANDANT and Werte.figur() != "brakk" and not Werte.FIGUREN.has(Werte.figur()):   # Sonde 7 / Irrtürmer haben ihre Figur
			k.preis = tr("folgt")   # Figur des Anführers kommt in Schritt 2c – Slot [8] bis dahin gesperrt
			k.preis_farbe = Stil.TEXT_BLASS
			aus = true
		elif typ == Karte.KOMMANDANT and s.kommandant != null and s.paul != null and s.paul.figur() != null:
			k.preis = tr("Laden")   # Pauls Bild öffnet den Laden (nur in der Bauphase)
			k.preis_farbe = Stil.GOLD
			aus = phase != BAU
		elif typ == Karte.KOMMANDANT and s.kommandant != null:
			k.preis = tr("im Feld") if s.kommandant.klon_anzeige() == "" else tr("R in %d") % s.kommandant.klon_rest   # Klonmaschine lädt
			k.preis_farbe = Stil.TEXT_BLASS
			aus = true
		if typ != Karte.FABRIK and not ab_welle_2:
			k.preis_farbe = Stil.TEXT_BLASS   # noch nicht freigeschaltet
		if s.tutorial != null and s.tutorial.sperrt_bau(typ) != "":
			aus = true   # das Tutorial braucht gerade ein anderes Werkzeug
		if k.disabled and not aus and k.has_meta("stand"):
			k.frei_seit = _jetzt()   # abends: eben frei geworden – Schimmer
		var reicht: bool = s.budget >= preis or (typ == Karte.WALL and s.freie_waelle > 0)
		if reicht and not k.leistbar and not aus:
			k.leistbar_seit = _jetzt()   # Budget reicht neu – goldener Puls
		k.leistbar = reicht
		k.disabled = aus
		var war_gewaehlt := k.gewaehlt
		k.gewaehlt = s.werkzeug == typ and (typ != Karte.TURM or not str(s.turm_wunsch) in ["pliplop", "truppen"])   # Formtürme haben keine eigene Kachel
		if typ == Karte.KOMMANDANT and s.paul != null and s.paul.bauten_werkzeug():
			k.gewaehlt = true   # Pauls Bauten [8] gewählt (Leiste offen oder Bau an der Maus)
		if k.gewaehlt and not war_gewaehlt and Kachel._t() - k.gedrueckt_seit > 0.3:
			k.drueck()   # auch über die Zifferntaste sackt die Kachel ein
		_bei_aenderung(k, [k.preis, k.preis_farbe, k.disabled, k.gewaehlt, k.leistbar])   # nur bei Änderung
		if k.animiert():
			k.queue_redraw()
	for k: Kachel in wunsch_kacheln:   # PliPlop / Truppenturm
		var preis: int = Werte.pliplop_preis(s.pliplop_zahl()) if k.art == "pliplop" else Werte.KOSTEN_TURM   # steigender Preis; 9.12.: verdoppelt sich, ohne Deckel
		var voll := preis < 0
		k.visible = not _angreifer
		k.preis = tr("max") if voll else str(preis)
		k.preis_farbe = (Stil.GOLD if s.budget >= preis and not voll else Stil.WARN) if ab_welle_2 else Stil.TEXT_BLASS
		k.disabled = voll or (phase != BAU and not (phase == KAMPF and s.darf_in_welle(Karte.TURM))) or not ab_welle_2 or _angreifer or s.herausforderung_sperrt(Karte.TURM) != "" or (s.tutorial != null and s.tutorial.sperrt_bau(Karte.TURM) != "")
		var war_gewaehlt := k.gewaehlt
		k.gewaehlt = s.werkzeug == Karte.TURM and str(s.turm_wunsch) == k.art
		if k.gewaehlt and not war_gewaehlt and Kachel._t() - k.gedrueckt_seit > 0.3:
			k.drueck()
		k.leistbar = s.budget >= preis and not voll
		_bei_aenderung(k, [k.preis, k.preis_farbe, k.disabled, k.gewaehlt, k.leistbar])
		if k.animiert():
			k.queue_redraw()
	start.disabled = phase != BAU or (s.tutorial != null and s.tutorial.sperrt_start())   # Start nur im Schritt „Welle starten“
	start.leuchtet = phase == BAU
	start.visible = not bool(s.get("brakk_modus"))   # Brakk-Modus – Countdown und [Enter] starten die Welle
	tempo.visible = not bool(s.get("brakk_modus"))   # der Brakk-Mode läuft fest auf ×2 – der Knopf bringt dort nichts
	_konsole_tief = move_toward(_konsole_tief, 3.0 if phase == KAMPF and not s.endkampf else 0.0, 1.0)
	_klapp_anteil = move_toward(_klapp_anteil, 1.0 if eingeklappt else 0.0, 0.12)
	if phase == KAMPF and not _war_kampf:
		_kampf_seit = _jetzt()
	_war_kampf = phase == KAMPF


func _planer_klick() -> void:
	var s := spiel
	if s.phantom_modus == "angriff" and s.phase == BAU and s._wurfziel_fuer.is_empty():
		s._laufband.visible = not s._laufband.visible


func _aktualisiere_oben_rechts() -> void:
	var s := spiel
	(_oben_rechts[2] as Emblem).leuchtet = s._lexikon.visible
	(_oben_rechts[1] as Emblem).leuchtet = s._nachschlag.visible
	(_oben_rechts[0] as Emblem).leuchtet = is_instance_valid(schadensliste) and schadensliste.get("per_knopf") == true
	_neu.visible = _neu_text != "" and not _angreifer
	_planer.visible = _angreifer
	_planer.disabled = not (_bauphase and s._wurfziel_fuer.is_empty())
	_planer.leuchtet = s._laufband.visible
	if _zurueck != null:
		_zurueck.visible = s.bau_zurueck._an() and s.bau_zurueck.anzahl() > 0


func _aktualisiere_tipps() -> void:
	# Tafel oben: Name des Knopfs unter der Maus bzw. die Ansage hinter dem „Neu“-Abzeichen
	_tipp_oben_titel = ""
	_tipp_oben_text = ""
	if _touch_tipp != null and _jetzt() > _touch_tipp_bis:
		_touch_tipp = null
	for b: Emblem in _oben_rechts + [menue]:
		if _drueber(b):
			_tipp_oben_titel = tr(str(b.get_meta("titel", "")))
			_tipp_oben_text = tr(str(b.get_meta("tipp", "")))
			_tipp_oben_x = b.position.x + b.size.x / 2.0
	if _welle.visible and not _akte_stand.is_empty() and _ueber_flaeche(_welle):
		_tipp_oben_titel = tr("Eliten und Bosse")   # abends: statt der zweiten Insel
		_tipp_oben_text = _welle_tipp()
		_tipp_oben_x = -1.0
	if _status.visible and not _angreifer and _ueber_flaeche(_status):
		_tipp_oben_titel = tr("Zinsen am Rundenende")   # erklären, woher die Zahl kommt
		_tipp_oben_text = spiel.zins_erklaerung()
		_tipp_oben_x = _status.position.x + _status.size.x / 2.0
	if _neu.visible and _drueber(_neu):
		_tipp_oben_titel = tr("Neu")
		_tipp_oben_text = _neu_text
		_tipp_oben_x = -1.0   # mittig unter der Welleninsel
	# Tafel unten: Kachel unter der Maus, sonst gewähltes Werkzeug, Meldung oder Warnung
	var unter := Karte.FREI
	for typ: int in kacheln:
		if _drueber(kacheln[typ]):
			unter = typ
	var held_tipp: Array = held_emblem.tipp()
	if not held_tipp.is_empty() and spiel._meldung_zeit <= 0.0:
		_tipp_titel = held_tipp[0]
		_tipp_text = held_tipp[1]
		_tipp_warnung = false
		return
	_monitor_typ = unter if unter != Karte.FREI else int(spiel.werkzeug)
	if _drueber(tempo) and spiel._meldung_zeit <= 0.0:
		_tipp_titel = tr("Tempo  [F]")
		_tipp_text = tr("Im Brakk-Modus fest auf ×2.") if spiel.brakk_modus else tr("Spielgeschwindigkeit: ×1 › ×2 › ×3 › ×1.")
		_tipp_warnung = false
		return
	var h: Array = spiel.hinweis_text(unter)
	if _drueber(start) and not start.disabled and spiel._meldung_zeit <= 0.0:
		h = [tr("Startet deinen Angriff.") if _angreifer else tr("Startet die nächste Welle."), false]
	_tipp_text = h[0]
	_tipp_warnung = h[1]
	_tipp_titel = ""
	var titel_typ: int = unter if unter != Karte.FREI else spiel.werkzeug
	if _drueber(start) and not start.disabled and spiel._meldung_zeit <= 0.0:
		_tipp_titel = tr("Start  [Leertaste]")
	elif kacheln.has(titel_typ) and _tipp_text != "" and spiel._meldung_zeit <= 0.0:
		var k: Kachel = kacheln[titel_typ]
		_tipp_titel = "%s  [%s]" % [tr(k.name_text), k.taste]
	if unter == Karte.FREI and spiel.werkzeug == Karte.TURM and not formen_offen and spiel._meldung_zeit <= 0.0 and not _tipp_warnung and _formen_moeglich():
		_tipp_text = ""   # Turmart gewählt, Tafel zu: Das Baufeld bleibt frei, die Marke an Slot 4 nennt die Wahl
	# Zusatzkacheln – unter der Maus oder gewählt: eigener Titel, unter der Maus auch der eigene Tipp
	for k: Kachel in wunsch_kacheln:
		if _drueber(k) and spiel._meldung_zeit <= 0.0:
			_tipp_titel = "%s  [%s]" % [tr(k.name_text), k.taste]
			_tipp_text = tr(str(k.get_meta("tipp", "")))
			_tipp_warnung = false
			return
		if k.gewaehlt and unter == Karte.FREI and spiel._meldung_zeit <= 0.0 and _tipp_text != "":
			_tipp_titel = "%s  [%s]" % [tr(k.name_text), k.taste]


## Maus darüber – oder am Handy gerade lange gedrückt (18.11.).
func _drueber(b: BaseButton) -> bool:
	return (b.is_hovered() and not Touch.finger) or b == _touch_tipp


func _ueber_flaeche(f: Control) -> bool:
	return (not Touch.finger and f.get_global_rect().has_point(f.get_global_mouse_position())) or f == _touch_tipp


## Von touch.gd beim langen Drücken (Position im Bild). Liegt dort eine Kachel oder ein Emblem, zeigt sie
## 4 s ihren Tipp, und touch.gd macht keinen Rechtsklick daraus. true = Tipp gezeigt.
func touch_tipp(bei: Vector2) -> bool:
	var knoepfe: Array[Control] = [start, tempo, menue, _neu, _status, _welle, _auftraege]
	for k: Kachel in kacheln.values():
		knoepfe.append(k)
	for k: Kachel in wunsch_kacheln:
		knoepfe.append(k)
	for b: Emblem in _oben_rechts:
		knoepfe.append(b)
	for c: Control in knoepfe:
		if not c.is_visible_in_tree():
			continue
		var lokal: Vector2 = c.get_global_transform().affine_inverse() * bei
		if Rect2(Vector2.ZERO, c.size).has_point(lokal):
			_touch_tipp = c
			_touch_tipp_bis = _jetzt() + 4.0
			return true
	return false


## Ein Punkt je Zinsschritt – bei gestaffelten Zinsen (Economy-Modell) gibt es keine Schritte, nur die Zahl.
func _zins_punkte() -> int:
	return Werte.zins_stufen() if Werte.ZINS_STAFFEL.is_empty() else 0


func _ordne_an() -> void:
	# oben links: Leben · Budget · Zins
	var w := RAND + 2.0
	w += 14.0 + Stil.breite(str(_leben), Stil.GROSS) + 8.0
	if not _angreifer:
		w += 14.0 + Stil.breite(_budget_text, Stil.GROSS) + 8.0
		if _bauphase:
			w += _zins_punkte() * 6.0 + 4.0 + Stil.breite(tr("Zinsen +%d") % _zins, Stil.NORMAL) + 4.0   # Zinsdeckel je Anführer; 9.12.: mit Wort
		elif _beute_text != "":
			w += Stil.breite(_beute_text, Stil.NORMAL) + 4.0
	else:
		w += Stil.breite(tr("Verteidigung"), Stil.NORMAL) + 6.0
	_status.position = Vector2(RAND, RAND)
	_status.size = Vector2(ceilf(w), 24.0)
	# Pauls Aufträge darunter
	_auftraege.visible = not _auftrag_zeilen.is_empty() or _koffer_zeile != ""
	if _auftraege.visible:
		_auftraege.position = Vector2(RAND, AUFTRAG_OBEN)   # unter der Zeile „Gegnerweg …“
		_auftraege.size = Vector2(AUFTRAG_BREITE, _auftrag_hoch)
	_koffer_knopf.visible = _koffer_zeile != ""
	if _koffer_knopf.visible:
		_koffer_knopf.position = _auftraege.position + Vector2(0, _auftrag_hoch - KOFFER_ZEILE_HOCH - 3.0)

	# oben Mitte: Runde, darunter die Gegner
	var zeile2 := 0.0
	if _welle_zeile != "":
		zeile2 = Stil.breite(_welle_zeile, Stil.NORMAL) + (Stil.breite(_welle_zusatz, Stil.KLEIN) + 8.0 if _welle_zusatz != "" else 0.0)
	else:
		for g: Array in _gruppen:
			zeile2 += 16.0 + Stil.breite("×%d" % g[1], Stil.NORMAL) + 6.0
		if _welle_zusatz != "":
			zeile2 += Stil.breite(_welle_zusatz, Stil.KLEIN) + 4.0
	var zeile1 := Stil.breite(_runde_text, Stil.NORMAL) + (_marke_breite() + 8.0 if _welle_marke != "" else 0.0)
	_akte_stand = spiel.elitewellen.leiste() if _welle.visible else {}
	if _akte_stand.is_empty() and _welle.visible:
		_akte_stand = spiel.eliteansage.leiste()   # normales Spiel: die Eliterunden
	var leiste_b := _leiste_breite()
	var ww := ceilf(maxf(maxf(zeile1, zeile2), leiste_b) + 16.0)
	_welle.size = Vector2(ww, (36.0 if (_welle_zeile != "" or not _gruppen.is_empty()) else 20.0) + (8.0 if leiste_b > 0.0 else 0.0))
	_welle.position = Vector2(roundf((BREITE - ww) / 2.0), RAND)
	_neu.position = Vector2(_welle.position.x + ww + 5.0, RAND + 2.0)
	_akte.visible = false   # abends (Paul): keine zweite Insel mehr – die Rundenleiste steckt unten in der Welleninsel
	# Phantom-Gegner rechts neben Leben/Budget; wird es dort eng, unter die Zeile „Gegnerweg“
	if _gegenueber.visible:
		var gb := ceilf(maxf(38.0, Stil.breite(str(_gegenueber_info["name"]), Stil.KLEIN) + 14.0))
		_gegenueber.size = Vector2(gb, 48.0)
		_gegenueber.position = Vector2(_status.position.x + _status.size.x + 5.0, RAND)
		if _gegenueber.position.x + gb > _welle.position.x - 3.0:
			_gegenueber.position = Vector2(RAND, _status.position.y + _status.size.y + 22.0)

	# Tafel oben (unter dem Knopf bzw. unter der Welle)
	if _tipp_oben_text != "":
		var g := Stil.absatz_groesse(_tipp_oben_text, 200.0, Stil.KLEIN)
		_tipp_oben.size = Vector2(ceilf(maxf(g.x, Stil.titel_breite(_tipp_oben_titel, Stil.NORMAL))) + 18.0, ceilf(g.y) + 22.0)
		if _tipp_oben_x < 0.0:
			var unter_welle := _akte.position.y + _akte.size.y if _akte.visible else _welle.position.y + _welle.size.y   # unter der Rundenleiste
			_tipp_oben.position = Vector2(roundf((BREITE - _tipp_oben.size.x) / 2.0), unter_welle + 7.0)
		else:
			_tipp_oben.position = Vector2(roundf(minf(_tipp_oben_x - _tipp_oben.size.x / 2.0, BREITE - RAND - _tipp_oben.size.x)), RAND + _knopf_g + 8.0)
			if spiel.brakk_modus and spiel.ego != null and spiel.ego.anzeige.holo.aktiv():
				_tipp_oben.position.x = minf(_tipp_oben.position.x, 518.0 - _tipp_oben.size.x)   # links neben der Minikarte der Ego-Sicht (die liegt darüber)
	_tipp_oben.visible = _tipp_oben_text != ""

	# unten Mitte: Konsole
	var n := kacheln.size() + wunsch_kacheln.size()
	var f := _kachel_faktor
	var reihe := n * KACHEL_B * f + (n - 1) * KACHEL_ABSTAND
	var kw := reihe + 2.0 * SCHULTER
	var kh := 54.0 + roundf(KACHEL_H * (f - 1.0))   # 4 höher – Kacheln stoßen nicht mehr an die Kante oben
	var kx := roundf((BREITE - kw) / 2.0)
	if f > 1.0:
		kx = minf(kx, tempo.position.x - 4.0 - kw)   # breite Touch-Leiste rückt links neben Tempo und Start
	_konsole.size = Vector2(kw, kh)
	_konsole.position = Vector2(kx, HOEHE - kh + roundf(_konsole_tief + _klapp_anteil * (kh - 6.0)))
	var klapp_w := 18.0 if not eingeklappt else Stil.breite(tr("Bauleiste [B]"), Stil.KLEIN) + 18.0
	_klapp.size = Vector2(roundf(klapp_w), 9)
	_klapp.position = Vector2(roundf(kx + (kw - klapp_w) / 2.0), _konsole.position.y - 6.0)
	_klapp.visible = _konsole.visible
	_konsole.visible = not _angreifer and not spiel.brakk_modus   # im Brakk-Mode keine Bauleiste (links steht die Ego-Liste)
	var i := 0
	for eintrag: Array in KACHELN:
		var k: Kachel = kacheln[eintrag[0]]
		k.position = Vector2(SCHULTER + i * (KACHEL_B * f + KACHEL_ABSTAND), 12.0)
		i += 1
	for k: Kachel in wunsch_kacheln:
		k.position = Vector2(SCHULTER + i * (KACHEL_B * f + KACHEL_ABSTAND), 12.0)
		i += 1

	# Marke über Slot 4
	if spiel.werkzeug != Karte.TURM:
		formvorlage = ""   # Vorlage nur, solange man gerade einen Turm ausgesucht hat
		formen_offen = false
	_wahl_marke.visible = wahl_art() != "" and not formen_offen and _formen_moeglich()
	if _wahl_marke.visible:
		var slot: Kachel = kacheln[Karte.TURM]
		_wahl_marke.size = Vector2(_marke_weite(), MARKE_HOCH)
		_wahl_marke.position = Vector2(roundf(_konsole.position.x + slot.position.x + KACHEL_B * f / 2.0 - _wahl_marke.size.x / 2.0), _konsole.position.y - 8.0 - MARKE_HOCH)

	# Tafel über der Konsole
	if _tipp_text != "":
		var g := Stil.absatz_groesse(_tipp_text, 220.0, Stil.KLEIN)
		var th := ceilf(g.y) + (24.0 if _tipp_titel != "" else 10.0)
		_tipp.size = Vector2(ceilf(maxf(g.x, Stil.titel_breite(_tipp_titel, Stil.NORMAL))) + 20.0, th)
		var unten := _konsole.position.y - 10.0 if _konsole.visible else (HOEHE - RAND if spiel.brakk_modus else HOEHE - RAND - 50.0)   # Brakk-Mode – ganz unten, unter Brakks Leisten
		if spiel.brakk_modus and spiel.ego != null and spiel.ego.anzeige.holo.aktiv() and not spiel.ego.anzeige.holo.haende():
			unten = HOEHE - 66.0   # über der Holo-Konsole (Leben und Fähigkeiten unten Mitte)
		if _wahl_marke.visible:
			unten = _wahl_marke.position.y - 2.0
		_tipp.position = Vector2(roundf((BREITE - _tipp.size.x) / 2.0), unten - th)
	_tipp.visible = _tipp_text != ""

	# Turmformen über der Tafel. Nach der Wahl einer Turmart verschwinden die Kärtchen, damit man das Feld sieht; [4] zeigt sie wieder.
	_formen.visible = formen_offen and spiel.werkzeug == Karte.TURM and _formen_moeglich()
	if _formen.visible:
		_formen.size = Vector2(formen_liste().size() * FORM_SCHRITT - 3.0 + 10.0, 82.0)
		var oben := (_tipp.position.y if _tipp.visible else _konsole.position.y - 4.0) - 6.0
		_formen.position = Vector2(roundf((BREITE - _formen.size.x) / 2.0), oben - _formen.size.y)

	# Weganzeige rechts über Start
	weg_grund.size = Vector2(ceilf(Stil.breite(weg_text.text, Stil.KLEIN)) + 12.0, 12.0)
	weg_grund.position = Vector2(RAND, _status.position.y + _status.size.y + 5.0)   # unter Leben und Budget


## Ist gerade Platz für die Formen-Tafel (Bauphase, Bauleiste ausgeklappt)?
func _formen_moeglich() -> bool:
	return _bauphase and _konsole.visible and not eingeklappt


## [4] bzw. Slot 4 bei gewähltem Turm-Werkzeug: die geschlossene Tafel wieder zeigen, die Wahl bleibt. false = sie ist
## schon offen (oder hat keinen Platz), dann gilt der gewöhnliche Weg in main.waehle.
func formen_zeigen() -> bool:
	if formen_offen or not _formen_moeglich():
		return false
	formen_offen = true
	return true


func _formen_schliessen() -> void:
	formen_offen = false
	_form_unter = -1


## Die gewählte Turmart ("" = keine): ihre Vorlage, sonst PliPlop oder Truppenturm.
func wahl_art() -> String:
	return formvorlage if formvorlage != "" else str(spiel.turm_wunsch)


# ------------------------------------------------------------------ Zeichnen

const MARKE_HOCH := 13.0
const MARKE_FELD := 2.0   # ein Feld der Wallform in der Marke

## Wallform der gewählten Turmart als Zeilen.
func _wahl_raster() -> Array:
	if ZITADELLE.has(wahl_art()):
		return ZITADELLE[wahl_art()]
	for f: Array in formen_liste():
		if f[0] == wahl_art():
			return f[1]
	return []


func _marke_preis() -> String:
	var preis := _form_preis(wahl_art())
	return tr("max") if preis == "max" else preis


func _marke_weite() -> float:
	return ceilf(7.0 + _wahl_raster().size() * MARKE_FELD + 4.0 + Stil.breite(str(_form_info(wahl_art())[3]), Stil.KLEIN) + 5.0 + Stil.breite(_marke_preis(), Stil.KLEIN) + 7.0)


## Marke über Slot 4: Wallform, Name und Preis der gewählten Turmart.
func _male_wahl_marke(ci: Control) -> void:
	var art := wahl_art()
	if art == "":
		return
	var info := _form_info(art)
	var farbe: Color = info[2]
	Stil.holo_pille(ci, Rect2(Vector2.ZERO, ci.size), farbe)
	var raster := _wahl_raster()
	var weit := raster.size() * MARKE_FELD
	var ecke := Vector2(7.0, roundf((ci.size.y - weit) / 2.0))
	for y in raster.size():
		for x in (raster[y] as String).length():
			var c: String = (raster[y] as String)[x]
			if c != ".":
				ci.draw_rect(Rect2(ecke + Vector2(x, y) * MARKE_FELD, Vector2(MARKE_FELD, MARKE_FELD)), farbe if c == "T" else Stil.HOLO_HELL)
	var tx := 7.0 + weit + 4.0
	tx += Stil.schreibe(ci, Vector2(tx, ci.size.y / 2.0), str(info[3]), Stil.KLEIN, Color.WHITE) + 5.0
	var preis := _form_preis(art)
	Stil.schreibe(ci, Vector2(tx, ci.size.y / 2.0), _marke_preis(), Stil.KLEIN, Stil.GOLD if preis == "max" or spiel.budget >= int(preis) else Stil.WARN)


## Unterkante für eine Leiste über der Konsole (wie die Turmformen; Pauls Bauten), -1 = Konsole nicht zu sehen.
func ueber_konsole() -> float:
	if not _konsole.visible or eingeklappt:
		return -1.0
	return (_tipp.position.y if _tipp.visible else _konsole.position.y - 4.0) - 6.0


## Turmformen (16.11., Paul: „wieder anzeigen, wie man die überhaupt baut“): fünf Kärtchen mit der Wallform als
## kleines Raster, Turmname und Formname. Passt die Form unter der Maus, leuchtet ihr Kärtchen auf.
## Vorlage an der Maus (02.12., Block J3: Holo-Geisterfelder): Turmfeld gefüllt in der Turmfarbe, die nötigen Erdwälle
## hell gefüllt, wo schon einer steht, nur als Kontur, wo noch einer fehlt, und rot pulsierend, wo das Feld nicht geht
## (bebaut, Weg, Kartenrand – oder der Erdwall gehört schon einem Turm, dann zusätzlich schraffiert).
func _male_formvorlage() -> void:
	if formvorlage == "" or spiel.werkzeug != Karte.TURM or not _bauphase or eingeklappt:
		return
	var k: Karte = spiel.karte
	var z: Vector2i = k.zelle_bei(spiel.maus_welt())
	if not k.in_karte(z):
		return
	var wunsch_hier: bool = str(spiel.turm_wunsch) == formvorlage and k.inhalt(z) == Karte.WALL
	if wunsch_hier and k.ausbau_hindernis(z, Karte.TURM) == "":
		return   # die gewählte Turmart passt hier: die Stützen-Vorschau zeigt die belegten Erdwälle
	var info := _form_info(formvorlage)
	var farbe: Color = info[2]
	var mitte: Vector2 = spiel.welt_zu_bild(k.mitte(z))
	var nachbar: Vector2 = spiel.welt_zu_bild(k.mitte(z) + Vector2(Werte.ZELLE, 0))
	var halb := maxf(8.0, absf(nachbar.x - mitte.x) * 0.42)
	var zitadelle := formvorlage.begins_with("schild")
	if zitadelle and k.ist_frei(z) and not k.hof_von(z).is_empty():
		# Die Maus steht schon in einer fertigen Zitadelle – deren Innenfeld zeigen statt einer Vorlage
		var hof: Array = k.hof_von(z)
		var hoch := mitte.y
		for c: Vector2i in hof:
			var pc: Vector2 = spiel.welt_zu_bild(k.mitte(c))
			hoch = minf(hoch, pc.y)
			_geist(pc, halb, farbe, 0.28)
		var st := Werte.zitadelle_stufe(hof.size())
		var txt := tr("Zitadelle %s (%d Felder): Generator passt") % [["", "I", "II", "III"][st], hof.size()]   # sprache: fest
		var spaeter: bool = st >= 3 and spiel.welle < Werte.ZITADELLE_III_AB_WELLE and not spiel.sandbox
		if spaeter:
			txt = tr("Zitadelle III erst ab Welle %d") % Werte.ZITADELLE_III_AB_WELLE
		_hinweis_pille(Vector2(mitte.x, hoch - halb), txt, Stil.ROT if spaeter else Stil.LEUCHT)
		return
	var fehlt := 0
	var zu := 0
	var oben := mitte.y
	for e: Array in formvorlage_felder(formvorlage, z):
		var p: Vector2 = spiel.welt_zu_bild(k.mitte(e[0]))
		oben = minf(oben, p.y)
		match _form_feld(e[0], z, zitadelle):
			"steht":
				_geist(p, halb, Stil.HOLO_TEXT, 0.5)
			"fehlt":
				fehlt += 1
				_geist(p, halb, Stil.LEUCHT, 0.0)
			"vergeben":
				zu += 1
				_geist_rot(p, halb)
				_schraffur(_geist_rect(p, halb).grow(-3.0), Color(Stil.ROT, 0.85))
			_:
				zu += 1
				_geist_rot(p, halb)
	# Turmfeld: der Turm steht selbst auf einem Erdwall, der Generator dagegen auf einem freien Feld
	var eigenes := _form_feld(z, z, false)
	if zitadelle:
		eigenes = "steht" if k.ist_bebaubar(z) else "falsch"
	elif eigenes == "steht" and k.ausbau.has(z):
		eigenes = "vergeben"
	if eigenes == "steht" or eigenes == "fehlt":
		fehlt += 1 if eigenes == "fehlt" else 0
		_geist(mitte, halb, farbe, 0.5, Color.WHITE)
	else:
		zu += 1
		_geist_rot(mitte, halb)
	var name: String = info[3]
	var text := tr("%s: Form passt") % name
	var ton := Stil.LEUCHT
	if wunsch_hier and fehlt == 0:
		text = spiel.wunsch_hindernis(z)   # alle Wälle stehen, aber der Turm geht trotzdem nicht (z. B. Stützen vergeben)
		ton = Stil.ROT
	elif zu > 0:
		text = tr("%s: %d Feld belegt") % [name, zu] if zu == 1 else tr("%s: %d Felder belegt") % [name, zu]
		ton = Stil.ROT
	elif fehlt > 0:
		text = tr_n("%s: noch %d Erdwall", "%s: noch %d Erdwälle", fehlt) % [name, fehlt]
		ton = Stil.HOLO_HELL
	_hinweis_pille(Vector2(mitte.x, oben - halb), text, ton)


## Was ist mit einem Wallfeld der Vorlage? "steht" · "fehlt" · "vergeben" (stützt schon einen anderen
## Turm oder trägt einen) · "falsch" (bebaut, nicht bebaubar, außerhalb). Für die Zitadelle zählt jeder Erdwall.
func _form_feld(f: Vector2i, turm: Vector2i, zitadelle: bool) -> String:
	var k: Karte = spiel.karte
	if k.inhalt(f) == Karte.WALL and k.in_karte(f):
		if not zitadelle and (k.ausbau.get(f, Karte.FREI) == Karte.TURM or (k.stuetze_von.has(f) and k.stuetze_von[f] != turm)):
			return "vergeben"
		return "steht"
	return "fehlt" if k.ist_bebaubar(f) else "falsch"


## Geisterfeld im Bild (Raster 1280×720, 2 = ein UI-Pixel): auf ganze UI-Pixel gelegt, flacher als breit wie das Feld.
func _geist_rect(p: Vector2, halb: float) -> Rect2:
	var g := (Vector2(halb, halb * 0.7)).snappedf(2.0)
	return Rect2(p.snappedf(2.0) - g, g * 2.0)


## dünne Kontur mit abgeschrägten Ecken und hellen Eckpunkten, wandernde Abtastzeile; `voll` = Füllung.
func _geist(p: Vector2, halb: float, farbe: Color, voll: float, kante: Color = Color(0, 0, 0, 0)) -> void:
	var r := _geist_rect(p, halb)
	var u := Stil.holo_umriss(r, 8.0)
	_warnung.draw_colored_polygon(u, Color(0.04, 0.02, 0.1, 0.22))
	if voll > 0.0:
		_warnung.draw_colored_polygon(u, Color(farbe, voll))
	var y := snappedf(r.position.y + 8.0 + fposmod(_jetzt() * 22.0, maxf(2.0, r.size.y - 18.0)), 2.0)
	_warnung.draw_rect(Rect2(r.position.x + 2.0, y, r.size.x - 4.0, 2.0), Color(farbe.lightened(0.3), 0.55))
	var rand := u.duplicate()
	rand.append(u[0])
	_warnung.draw_polyline(rand, Color(0.04, 0.02, 0.1, 0.4), 6.0)
	_warnung.draw_polyline(rand, Color(farbe, 0.95) if kante.a <= 0.0 else kante, 2.0)
	for e: Vector2 in [u[0], u[3]]:
		_warnung.draw_rect(Rect2(e - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)


func _geist_rot(p: Vector2, halb: float) -> void:
	_geist(p, halb, Stil.ROT, 0.18 + 0.3 * UiBewegung.puls(_jetzt() * 1.6))


## Hinweis am Feld als Holo-Pille; `spitze` (Raster 1280×720) ist die Oberkante dessen, worauf sie zeigt.
func _hinweis_pille(spitze: Vector2, text: String, farbe: Color) -> void:
	var w := ceilf(Stil.breite(text, Stil.KLEIN)) + 14.0
	var m := (spitze / 2.0).round()
	var r := Rect2(roundf(clampf(m.x - w / 2.0, 4.0, BREITE - 4.0 - w)), maxf(m.y - 19.0, 46.0), w, 13.0)
	Stil.ebene = Transform2D(0.0, Vector2(Stil.UI_SKALA, Stil.UI_SKALA), 0.0, Vector2.ZERO)
	_warnung.draw_set_transform_matrix(Stil.ebene)
	if m.y - 2.0 > r.end.y:
		_warnung.draw_rect(Rect2(m.x, r.end.y, 1.0, m.y - 2.0 - r.end.y), Color(farbe, 0.8))   # Leitung zum Feld
	Stil.holo_pille(_warnung, r, farbe)
	Stil.schreibe_mittig(_warnung, r.get_center(), text, Stil.KLEIN, Color.WHITE.lerp(farbe, 0.25))
	Stil.ebene = Transform2D.IDENTITY
	_warnung.draw_set_transform_matrix(Stil.ebene)


## Vorgabe Paul: „klarer machen, dass die Felder nach dem Bau nicht mehr für andere Türme gelten“ – Mit dem
## Turm-Werkzeug [4] bekommen vergebene Erdwälle die Farbe ihres Turms, eine Schraffur und eine Linie zum Turm.
## Über einem freien Erdwall zeigt die Vorschau genau die Wälle, die der neue Turm belegen würde.
func _male_turm_stuetzen() -> void:
	if spiel.werkzeug != Karte.TURM or not _bauphase:
		return
	var k: Karte = spiel.karte
	var a: Vector2 = spiel.welt_zu_bild(k.mitte(Vector2i.ZERO))
	var b: Vector2 = spiel.welt_zu_bild(k.mitte(Vector2i(1, 0)))
	var halb := maxf(8.0, absf(b.x - a.x) * 0.42)
	for n: Vector2i in k.stuetze_von:
		var t: Vector2i = k.stuetze_von[n]
		if k.ausbau.get(t, Karte.FREI) != Karte.TURM or k.inhalt(n) != Karte.WALL:
			continue
		var farbe := Color(str(Werte.TURMARTEN[k.turm_art.get(t, "geschuetz")]["farbe"]))
		var p: Vector2 = spiel.welt_zu_bild(k.mitte(n))
		_warnung.draw_line(p, spiel.welt_zu_bild(k.mitte(t)), Color(farbe, 0.5), 2.0)
		_geist(p, halb, farbe, 0.16)
		_schraffur(_geist_rect(p, halb).grow(-3.0), Color(farbe, 0.85))
	var z: Vector2i = k.zelle_bei(spiel.maus_welt())
	# Mit Vorlage nur dort, wo die gewählte Turmart passt (25.11., N1) – sonst spricht die Vorlage (_male_formvorlage)
	if formvorlage != "" and not (str(spiel.turm_wunsch) == formvorlage and k.in_karte(z) and k.ausbau_hindernis(z, Karte.TURM) == ""):
		return
	if not k.in_karte(z) or k.inhalt(z) != Karte.WALL or k.ausbau.get(z, Karte.FREI) == Karte.TURM:
		return
	var pz: Vector2 = spiel.welt_zu_bild(k.mitte(z))
	if k.stuetze_von.has(z) and k.ausbau.get(k.stuetze_von[z], Karte.FREI) == Karte.TURM:
		_hinweis_pille(pz - Vector2(0, halb), tr("Gehört schon einem Turm"), Stil.ROT)
		return
	var art := k.turm_form(z)
	if art == "":
		if str(spiel.turm_wunsch) != "":   # sagen, was der gewählten Turmart fehlt
			_hinweis_pille(pz - Vector2(0, halb), spiel.wunsch_hindernis(z), Stil.ROT)
			return
		_hinweis_pille(pz - Vector2(0, halb), tr("Keine Turmform – [4]-Leiste zeigt die Formen"), Stil.HOLO_HELL)
		return
	var farbe := Color(str(Werte.TURMARTEN[art]["farbe"]))
	var oben := pz.y
	for w: Vector2i in k._waehle_stuetzen(z, art):
		var p: Vector2 = spiel.welt_zu_bild(k.mitte(w))
		oben = minf(oben, p.y)
		_geist(p, halb, Stil.HOLO_TEXT, 0.5, farbe)
	_geist(pz, halb, farbe, 0.5, Color.WHITE)
	_hinweis_pille(Vector2(pz.x, oben - halb), tr("%s – belegt diese Erdwälle") % tr(str(Werte.TURMARTEN[art]["name"])), farbe)


## Schräge Striche in einem Rechteck (45°), auf das Rechteck beschnitten.
func _schraffur(r: Rect2, farbe: Color, abstand: float = 8.0) -> void:
	var w := r.size.x
	var h := r.size.y
	var c := -h
	while c < w:
		var s0 := Vector2(c, h)
		var s1 := Vector2(c + h, 0)
		if s0.x < 0.0:
			s0 = Vector2(0.0, h + s0.x)
		if s1.x > w:
			s1 = Vector2(w, s1.x - w)
		_warnung.draw_line(r.position + s0, r.position + s1, farbe, 2.0)
		c += abstand


const FORM_SCHRITT := 59.0        # Kärtchen 56 breit, 3 Abstand, 5 Rand


func _formen_klick(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if event is InputEventMouseMotion:
		var u := int(floorf(((event as InputEventMouseMotion).position.x - 5.0) / FORM_SCHRITT))
		_form_unter = u if u >= 0 and u < formen_liste().size() else -1
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := int(floorf(((event as InputEventMouseButton).position.x - 5.0) / FORM_SCHRITT))
		var liste := formen_liste()
		if i >= 0 and i < liste.size():
			Ton.klick(self)
			var art: String = liste[i][0]
			if art in ["pliplop", "truppen"]:
				# eigener Turm des Irrtürmers – ein Klick wählt ihn zum Bauen
				formvorlage = ""
				spiel.turm_wunsch = art
				_formen_schliessen()
				_formen.accept_event()
				return
			spiel.turm_wunsch = ""
			if art == "schild":
				# Zitadelle – jeder weitere Klick eine Stufe höher, nach III wieder I
				formvorlage = str({"schild": "schild2", "schild2": "schild3"}.get(formvorlage, "schild"))
			else:
				formvorlage = art
				spiel.turm_wunsch = art   # die angeklickte Turmart wird auch gebaut
			_formen_schliessen()
		_formen.accept_event()


## Die Felder der Wallform von `art`, wenn der Turm auf `z` stünde – in der Lage (gedreht/gespiegelt), in der schon die
## meisten Erdwälle stehen. Ergebnis: Liste von [Feld, steht schon].
func formvorlage_felder(art: String, z: Vector2i) -> Array:
	var raster: Array = ZITADELLE.get(art, [])
	for f: Array in TURM_FORMEN:
		if f[0] == art:
			raster = f[1]
	var turm := Vector2i.ZERO
	var waelle: Array[Vector2i] = []
	for y in raster.size():
		for x in (raster[y] as String).length():
			var c: String = (raster[y] as String)[x]
			if c == "T":
				turm = Vector2i(x, y)
			elif c == "#":
				waelle.append(Vector2i(x, y))
	var k: Karte = spiel.karte
	var beste: Array = []
	var bestes := -1
	for spiegel in [false, true]:
		for dreh in 4:
			var liste: Array = []
			var stehen := 0
			for w: Vector2i in waelle:
				var d := w - turm
				if spiegel:
					d.x = -d.x
				for _i in dreh:
					d = Vector2i(-d.y, d.x)
				var feld := z + d
				var steht: bool = k.in_karte(feld) and k.inhalt(feld) == Karte.WALL
				if steht:
					stehen += 1
				liste.append([feld, steht])
			if stehen > bestes:
				bestes = stehen
				beste = liste
	return beste


func _male_formen(ci: Control) -> void:
	# Holo-Tafel, die Vorlagen als Leuchtraster; der Satz zu den Schraffuren steht im Tooltip
	Stil.holo_insel(ci, Rect2(Vector2.ZERO, ci.size), _jetzt())
	Stil.schreibe_mittig(ci, Vector2(ci.size.x / 2.0, 10.0), tr("Klick = Vorlage an der Maus"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.8))
	var unter := ""
	var k: Karte = spiel.karte
	var mz: Vector2i = k.zelle_bei(spiel.maus_welt())
	if k.in_karte(mz) and k.inhalt(mz) == Karte.WALL:
		unter = k.turm_form(mz)
	elif k.in_karte(mz) and k.ist_frei(mz) and not k.hof_von(mz).is_empty():
		unter = "schild"
	var liste := formen_liste()
	for i in liste.size():
		var art: String = liste[i][0]
		var raster: Array = liste[i][1]
		if art == "schild" and formvorlage.begins_with("schild"):
			art = formvorlage   # Zitadelle: die gewählte Stufe zeigen
			raster = ZITADELLE[art]
		var info := _form_info(art)
		var farbe: Color = info[2]
		var r := Rect2(Vector2(5.0 + i * FORM_SCHRITT, 20.0), Vector2(56, 57))
		var an := art == unter or art == formvorlage or (unter == "schild" and art.begins_with("schild"))
		if art in ["pliplop", "truppen"] or spiel.turm_wunsch != "":
			an = art == spiel.turm_wunsch   # gewählter Irrtürmer-Turm
		var drueber := i == _form_unter
		Stil.holo_feld(ci, r, an or drueber, Stil.HOLO, Color(farbe, 0.9) if an or drueber else Color(0, 0, 0, 0))
		var spalten := (raster[0] as String).length()
		var feld := floorf(30.0 / maxf(3.0, raster.size()))
		var ecke := Vector2(r.get_center().x - feld * spalten / 2.0, r.position.y + 4.0 + (30.0 - raster.size() * feld) / 2.0).round()
		for y in raster.size():
			for x in spalten:
				var c: String = (raster[y] as String)[x]
				var f := Rect2(ecke + Vector2(x, y) * feld, Vector2(feld - 1.0, feld - 1.0))
				if c == "#":
					ci.draw_rect(f, Color(Stil.HOLO_HELL, 0.9))
					if feld >= 5.0:
						ci.draw_rect(f.grow(-1.0), Color(0.36, 0.24, 0.66))
						ci.draw_rect(Rect2(f.position, Vector2(f.size.x, 1)), Stil.HOLO_TEXT)
				elif c == "T":
					ci.draw_rect(f.grow(1.0), Color(farbe, 0.35))
					ci.draw_rect(f, farbe)
					if feld >= 5.0:
						ci.draw_rect(Rect2(f.position, Vector2(f.size.x, 1)), farbe.lightened(0.5))
				else:
					ci.draw_rect(Rect2(f.get_center().floor(), Vector2.ONE), Color(Stil.HOLO_HELL, 0.35))
		var nx := r.get_center().x - Stil.titel_breite(info[0], Stil.KLEIN) / 2.0
		Stil.titel(ci, Vector2(nx, r.end.y - 16.0), info[0], Stil.KLEIN, farbe if an or drueber else Color.WHITE)
		Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.end.y - 7.0), info[1], Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.65))
		# Preis je Turm oben rechts am Kärtchen (nicht alle kosten gleich viel)
		var preis := _form_preis(art)
		if preis != "":
			var leisten: bool = preis == "max" or spiel.budget >= int(preis)
			var preis_text := tr("max") if preis == "max" else preis
			Stil.preisschild(ci, Vector2(r.end.x - Stil.breite(preis_text, Stil.KLEIN) / 2.0 - 6.0, r.position.y + 6.0), preis_text, Stil.GOLD if leisten else Stil.WARN)
	if _form_unter >= 0 and _form_unter < liste.size():
		_male_form_tipp(ci, str(liste[_form_unter][0]))


## Preis einer Form in der Tafel ("" = keiner, "max" = Grenze erreicht).
func _form_preis(art: String) -> String:
	if art == "pliplop":
		var pp := Werte.pliplop_preis(spiel.pliplop_zahl())
		return "max" if pp < 0 else str(pp)
	if art.begins_with("schild"):
		return str(Werte.KOSTEN_GENERATOR)
	return str(spiel.kosten(Karte.TURM))


## Tooltip über dem Kärtchen – Name, was die Form braucht, und was die Schraffur heißt.
func _male_form_tipp(ci: Control, art: String) -> void:
	var info := _form_info(art)
	var text := ""
	var schraffur := true
	if art == "schild":
		text = tr("Ring aus Erdwällen um freie Felder, Ecken egal. Der Generator steht innen. Klick wählt Stufe I, II, III.")
		schraffur = false
	elif art == "pliplop":
		text = tr("Klick auf ein freies Feld: Einzelwall und PliPlop in einem.")
		schraffur = false
	elif art == "truppen":
		text = tr("Auf einen Erdwall mit zwei freien Nachbarwällen.")
	else:
		text = tr("Auf einen Erdwall: %s.") % tr(str(spiel.TURMWUNSCH_BEDINGUNG[art]))
	if schraffur:
		text += "\n" + tr("Schraffierte Erdwälle gehören schon einem Turm und zählen für keinen anderen.")
	var name := tr("Zitadelle") if art == "schild" else str(info[3])
	var g := Stil.absatz_groesse(text, 200.0, Stil.KLEIN)
	var gr := Vector2(ceilf(maxf(g.x, Stil.titel_breite(name, Stil.NORMAL))) + 18.0, ceilf(g.y) + 22.0)
	var mx := 5.0 + _form_unter * FORM_SCHRITT + 28.0
	var r := Rect2(Vector2(roundf(clampf(mx - gr.x / 2.0, 4.0 - ci.position.x, BREITE - 4.0 - gr.x - ci.position.x)), -gr.y - 8.0), gr)
	ci.draw_rect(Rect2(mx, r.end.y, 1.0, -r.end.y), Color(Stil.HOLO_HELL, 0.8))   # Leitung zur Leiste
	_male_tafel_tipp(ci, r, name, text, info[2])


## Grund einer festen Insel. Ruhig, bis auf den kurzen Bildfehler – so muss sie nicht in jedem Bild neu.
func _insel(ci: Control, farbe: Color = Stil.HOLO) -> void:
	Stil.holo_insel(ci, Rect2(Vector2.ZERO, ci.size), _jetzt(), 1.0, farbe, not _fehler)


## Portrait 32×32 mit Spielername darunter.
func _male_gegenueber(ci: Control) -> void:
	if _gegenueber_info.is_empty():
		return
	_insel(ci, Stil.KUPFER)   # Kupfer = Gegner
	var x := roundf((ci.size.x - 32.0) / 2.0)
	var pr := Rect2(x, 4.0, 32.0, 32.0)
	ci.draw_texture_rect(Profil.portrait_bild(int(_gegenueber_info["portrait"])), pr, false)
	var wer := str(_gegenueber_info.get("profil", ""))
	RangVerzierung.male(ci, pr, wer, _jetzt())   # Platz 1 einer Rangliste
	var tipp := RangVerzierung.tipp(Rect2(Vector2.ZERO, ci.size), ci.get_local_mouse_position(), wer)
	Stil.schreibe_mittig(ci, Vector2(ci.size.x / 2.0, 41.0), tipp if tipp != "" else str(_gegenueber_info["name"]), Stil.KLEIN, Stil.GOLD if tipp != "" else Color.WHITE)


func _male_status(ci: Control) -> void:
	_insel(ci)
	var y := ci.size.y / 2.0
	var x := RAND + 2.0
	if _angreifer:
		x += Stil.schreibe(ci, Vector2(x, y), tr("Verteidigung"), Stil.NORMAL, Color(Stil.HOLO_TEXT, 0.65)) + 6.0
	Stil.symbol(ci, "herz", Vector2(x + 5.0, y), 1.5, Stil.ROT)
	x += 14.0
	x += Stil.schreibe(ci, Vector2(x, y), str(_leben), Stil.GROSS, Color.WHITE) + 8.0
	if _angreifer:
		return
	Stil.symbol(ci, "muenze", Vector2(x + 5.0, y), 1.5, Stil.GOLD)
	x += 14.0
	x += Stil.schreibe(ci, Vector2(x, y), _budget_text, Stil.GROSS, Stil.GOLD) + 8.0
	if not _bauphase:
		if _beute_text != "":
			Stil.schreibe(ci, Vector2(x, y), _beute_text, Stil.NORMAL, Stil.KUPFER)
		return
	for i in _zins_punkte():
		var r := Rect2(Vector2(x + i * 6.0, y - 2.5), Vector2(5, 5))
		ci.draw_rect(r, Color(Stil.HOLO_HELL, 0.6))
		if (i + 1) * Werte.ZINS_JE_SCHRITT <= _zins:
			ci.draw_rect(r.grow(-1.0), Stil.GOLD)
		else:
			ci.draw_rect(r.grow(-1.0), Color(0.07, 0.04, 0.18))
	x += _zins_punkte() * 6.0 + 4.0
	Stil.schreibe(ci, Vector2(x, y), tr("Zinsen +%d") % _zins, Stil.NORMAL, Stil.GOLD)   # „+27“ allein war nicht klar


## Mitte der Münze vor dem Budget (Raster des HUD) – dorthin fliegt Pauls Auftragslohn (paul_geldflug.gd).
func budget_punkt() -> Vector2:
	var x := RAND + 2.0 + 14.0 + Stil.breite(str(_leben), Stil.GROSS) + 8.0 + 5.0
	return _status.position + Vector2(x, _status.size.y / 2.0)


func _auftrag_text(z: Dictionary) -> String:
	return "%s  →  %s" % [z["text"], z["lohn"]]


## Pauls Aufträge. Farbe der Marke = Stufe, Haken/Kreuz = Ergebnis, „bereit“ = Bedingung zum Wellenstart steht.
func _male_auftraege(ci: Control) -> void:
	_insel(ci)
	var y := 6.0
	for z: Dictionary in _auftrag_zeilen:
		var st: Dictionary = Auftraege.STUFEN[int(z["stufe"])]
		var farbe := Color(str(st["farbe"]))
		var zustand := str(z["zustand"])
		var blass := zustand == "nein"
		var marke := tr("%s · Pflicht") % tr(str(st["name"])) if bool(z["pflicht"]) else tr(str(st["name"]))
		var mw := ceilf(Stil.breite(marke, Stil.KLEIN)) + 6.0
		var mx := 13.0 if y < 12.0 else 5.0   # oben links liegt die Schräge der Tafel
		Stil.holo_feld(ci, Rect2(Vector2(mx, y), Vector2(mw, 10)), false, farbe, Color(farbe, 0.35 if blass else 0.85))
		Stil.schreibe_mittig(ci, Vector2(mx + mw / 2.0, y + 5.0), marke, Stil.KLEIN, farbe.darkened(0.4) if blass else farbe)
		Stil.titel(ci, Vector2(mx + mw + 4.0, y + 4.0), tr(str(z["name"])), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6) if blass else Color.WHITE)
		var rechts := str(z["stand"])
		var rf := Color(Stil.HOLO_TEXT, 0.65)
		match zustand:
			"ja":
				rechts = tr("erfüllt")
				rf = Color("9be37b")
			"nein":
				rechts = tr("verfehlt")
				rf = Stil.WARN
			"halb":
				rechts = tr("läuft")
				rf = Stil.LEUCHT
			"bereit":
				rechts = (rechts + " ✓").strip_edges()
				rf = Color("9be37b")
		if rechts != "":
			Stil.schreibe(ci, Vector2(ci.size.x - 5.0 - Stil.breite(rechts, Stil.KLEIN), y + 5.0), rechts, Stil.KLEIN, rf)
		if bool(z["kurz"]):
			y += AUFTRAG_KURZ
			continue
		y += 11.0
		var t := _auftrag_text(z)
		Stil.absatz(ci, Vector2(5, y), t, ci.size.x - 10.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.45 if blass else 0.75))
		y += ceilf(Stil.absatz_groesse(t, ci.size.x - 10.0, Stil.KLEIN).y) + 2.0
		for teil: Array in z.get("teile", []):   # zusammengesetzte Aufträge: jedes Teilziel mit eigenem Zustand
			var tz := str(teil[1])
			var tf := Color("9be37b") if tz == "ja" else (Stil.WARN if tz == "nein" else Color(Stil.HOLO_TEXT, 0.6))
			var zeichen := "✓" if tz == "ja" else ("x" if tz == "nein" else "·")
			Stil.schreibe(ci, Vector2(9, y + 4.0), zeichen, Stil.KLEIN, tf)
			Stil.schreibe(ci, Vector2(17, y + 4.0), str(teil[0]), Stil.KLEIN, tf)
			y += 9.0
		y += 2.0
	if _auftrag_unter >= 0 and _auftrag_unter < _auftrag_zeilen.size():   # gekürzter Auftrag: alles Weitere rechts neben der Liste
		var z: Dictionary = _auftrag_zeilen[_auftrag_unter]
		var text := _auftrag_text(z)
		for teil: Array in z.get("teile", []):
			text += "\n%s %s" % ["✓" if str(teil[1]) == "ja" else ("x" if str(teil[1]) == "nein" else "·"), teil[0]]
		var oben := 6.0
		for i in _auftrag_unter:
			oben += float(_auftrag_zeilen[i]["hoch"])
		var name := tr(str(z["name"]))
		var g := Stil.absatz_groesse(text, 200.0, Stil.KLEIN)
		_male_tafel_tipp(ci, Rect2(Vector2(ci.size.x + 4.0, oben), Vector2(ceilf(maxf(g.x, Stil.titel_breite(name, Stil.NORMAL))) + 18.0, ceilf(g.y) + 22.0)), name, text, Stil.GOLD)


## Letzte Zeile der Auftragsliste: Koffer bzw. Beförderung wartet zugeklappt.
func _male_koffer_zeile(ci: Control) -> void:
	var farbe := Color.WHITE if Touch.drueber(_koffer_knopf) else Stil.GOLD
	var x := 13.0 if _auftrag_zeilen.is_empty() else 5.0   # oben links liegt die Schräge der Tafel
	Stil.schreibe(ci, Vector2(x, ci.size.y / 2.0), _koffer_zeile, Stil.KLEIN, farbe)


func _male_welle(ci: Control) -> void:
	_insel(ci)
	if ci.size.y > 24.0:   # kupferne Linie: darunter geht es um die Gegner
		ci.draw_rect(Rect2(Vector2(12, 17), Vector2(ci.size.x - 24.0, 1)), Color(Stil.KUPFER, 0.55))
	var kopf_b := Stil.breite(_runde_text, Stil.NORMAL) + (_marke_breite() + 8.0 if _welle_marke != "" else 0.0)
	var tx := roundf((ci.size.x - kopf_b) / 2.0)
	Stil.schreibe(ci, Vector2(tx, 10.0), _runde_text, Stil.NORMAL, Color.WHITE)
	if _welle_marke != "":
		_male_marke(ci, Vector2(tx + Stil.breite(_runde_text, Stil.NORMAL) + 8.0, 3.0))
	if not _akte_stand.is_empty():
		_male_leiste(ci, Vector2(roundf((ci.size.x - _leiste_breite()) / 2.0), ci.size.y - 8.0))
	var y := 26.0
	if _welle_zeile != "":
		var zb := Stil.breite(_welle_zusatz, Stil.KLEIN) + 8.0 if _welle_zusatz != "" else 0.0   # Patt-Countdown
		Stil.schreibe_mittig(ci, Vector2((ci.size.x - zb) / 2.0, y), _welle_zeile, Stil.NORMAL, Stil.KUPFER)
		if zb > 0.0:
			Stil.schreibe(ci, Vector2((ci.size.x - zb) / 2.0 + Stil.breite(_welle_zeile, Stil.NORMAL) / 2.0 + 8.0, y + 1.0), _welle_zusatz, Stil.KLEIN, Stil.GOLD)
		return
	var gesamt := 0.0
	for g: Array in _gruppen:
		gesamt += 16.0 + Stil.breite("×%d" % g[1], Stil.NORMAL) + 6.0
	if _welle_zusatz != "":
		gesamt += Stil.breite(_welle_zusatz, Stil.KLEIN) + 4.0
	var x := roundf((ci.size.x - gesamt) / 2.0)
	for g: Array in _gruppen:
		_gegner_bild(ci, str(g[0]), Rect2(Vector2(x, y - 8.0), Vector2(16, 16)))
		x += 16.0
		x += Stil.schreibe(ci, Vector2(x, y + 2.0), "×%d" % g[1], Stil.NORMAL, Color.WHITE) + 6.0
	if _welle_zusatz != "":
		Stil.schreibe(ci, Vector2(x, y + 2.0), _welle_zusatz, Stil.KLEIN, Stil.KUPFER)


const AKTE_STRICH := 9.0   # Breite je Runde in der Rundenleiste (UI-Pixel)
const LEISTE_STRICH := 6.0  # abends: je Runde in der schmalen Leiste unten in der Welleninsel
const LEISTE_LUECKE := 3.0  # zusätzlicher Abstand zwischen zwei Akten


## abends (Paul: „doppelte Aneinanderreihung nimmt zu viel Platz ein“): Rundenleiste als eine schmale Zeile unten in
## der Welleninsel – ein Strich je Runde, Boss-Runden rot mit Goldpunkt, die aktuelle hell und höher, zwischen Akten eine
## kleine Lücke. Die Akte selbst zeigt der Tipp beim Drüberfahren (_welle_tipp).
func _leiste_breite() -> float:
	if _akte_stand.is_empty():
		return 0.0
	return int(_akte_stand["runden"]) * LEISTE_STRICH + (_akte_stand["akte"] as Array).size() * LEISTE_LUECKE


func _leiste_x(r: int) -> float:
	var x := (r - 1) * LEISTE_STRICH
	for a: Dictionary in _akte_stand["akte"]:
		if r >= int(a["start"]):
			x += LEISTE_LUECKE
	return x


func _male_leiste(ci: Control, o: Vector2) -> void:
	var runden := int(_akte_stand["runden"])
	var jetzt := int(_akte_stand["aktuell"])
	var bosse: Array = _akte_stand["bosse"]
	var im_akt := {}
	for a: Dictionary in _akte_stand["akte"]:
		for r in range(int(a["start"]), int(a["start"]) + int(a["laenge"])):
			im_akt[r] = true
	for r in range(1, runden + 1):
		var x := o.x + _leiste_x(r)
		var boss: bool = bosse.has(r)
		var f := Color(Stil.HOLO_TEXT, 0.22 if not im_akt.has(r) else 0.4)
		if r < jetzt:
			f = Color(Stil.HOLO_TEXT, 0.55)
		if im_akt.has(r) and r >= jetzt:
			f = Color(Stil.KUPFER, 0.75)
		if boss:
			f = Color(1.0, 0.35, 0.42, 0.45 if r < jetzt else 1.0)
		if r == jetzt:
			f = Color.WHITE
		var h := 4.0 if r == jetzt else 2.0
		ci.draw_rect(Rect2(x + 1.0, o.y + 3.0 - h, LEISTE_STRICH - 2.0, h), f)
		if boss and r >= jetzt:
			ci.draw_rect(Rect2(x + LEISTE_STRICH / 2.0 - 1.0, o.y - 2.0, 2.0, 2.0), Color("ffb347"))


func _marke_breite() -> float:
	return Stil.breite(tr(_welle_marke), Stil.KLEIN) + 10.0 + (14.0 if _welle_marke_typ != "" else 0.0)


## Marke „ELITE“ (orange) oder „BOSS“ (rot) mit kleinem Gegnerbild.
func _male_marke(ci: Control, p: Vector2) -> void:
	var farbe := Color("ff4d6d") if _welle_marke == "BOSS" else Color("ff8a3a")
	var r := Rect2(p, Vector2(_marke_breite(), 13.0))
	var puls := 0.55 + 0.25 * sin(_jetzt() * 4.0)
	ci.draw_rect(r, Color(farbe, 0.18))
	ci.draw_rect(r, Color(farbe, puls), false, 1.0)
	var x := r.position.x + 5.0
	if _welle_marke_typ != "":
		_gegner_bild(ci, _welle_marke_typ, Rect2(Vector2(x - 1.0, r.position.y), Vector2(13, 13)))
		x += 14.0
	Stil.schreibe(ci, Vector2(x, r.get_center().y), tr(_welle_marke), Stil.KLEIN, farbe.lightened(0.2))


## Tipp beim Drüberfahren: welche Eliten in welchen Runden (nur aufgedeckte, künftige als „?“).
func _welle_tipp() -> String:
	if _akte_stand.is_empty():
		return ""
	var zeilen: Array = []
	for a: Dictionary in _akte_stand["akte"]:
		var von := int(a["start"])
		var bis := von + int(a["laenge"]) - 1
		var typ := str(a["typ"])
		if a.has("kurz"):   # Myriaden-Elite des normalen Spiels (EliteAnsage.leiste)
			zeilen.append(tr("Runde %d: Elite – %s") % [von, str(a["name"])])
			zeilen.append("   " + str(a["kurz"]))
			continue
		var wer := tr("noch unbekannt") if typ == "" else tr(str(Werte.GEGNER[typ].get("name", typ))) if Werte.GEGNER.has(typ) else typ
		zeilen.append(tr("Runde %d–%d: Eliten – %s, Boss in Runde %d") % [von, bis, wer, bis] if (_akte_stand["bosse"] as Array).has(bis) else tr("Runde %d–%d: Eliten – %s") % [von, bis, wer])
		if Werte.ELITE_AKTE.has(typ):   # aufgedeckt: das Special in einem Halbsatz
			zeilen.append("   %s: %s" % [tr(str(Werte.ELITE_AKTE[typ]["special_name"])), tr(str(Werte.ELITE_AKTE[typ]["special_kurz"]))])   # sprache: fest
	return "\n".join(zeilen)

## Rundenleiste – ein Strich je Runde (vergangen gedimmt, aktuell hell), Boss-Runden mit
## Krone, darunter je Akt eine Klammer mit dem Gegnerbild (nur aufgedeckte Akte; künftige „?“). Klick klappt ein.
func _male_akte(ci: Control) -> void:
	_insel(ci)
	var st := _akte_stand
	if st.is_empty():
		return
	var runden := int(st["runden"])
	var jetzt := int(st["aktuell"])
	var bosse: Array = st["bosse"]
	var x0 := 6.0
	for r in range(1, runden + 1):
		var x := x0 + (r - 1) * AKTE_STRICH
		var boss: bool = bosse.has(r)
		var farbe := Color(Stil.HOLO_TEXT, 0.35)
		if r < jetzt:
			farbe = Color(Stil.HOLO_TEXT, 0.6)
		elif r == jetzt:
			farbe = Color.WHITE
		if boss:
			farbe = Color(1.0, 0.35, 0.42, 0.5 if r < jetzt else 1.0)
		var h := 6.0 if r != jetzt else 8.0
		ci.draw_rect(Rect2(x + 2.0, 4.0 + (8.0 - h), AKTE_STRICH - 4.0, h), farbe)
		if r == jetzt:
			ci.draw_rect(Rect2(x + 1.0, 2.0, AKTE_STRICH - 2.0, 11.0), Color(Stil.LEUCHT, 0.8), false, 1.0)
		if boss and r >= jetzt and not _akte_klein:
			# Krone über dem Boss-Strich
			var k := Vector2(x + AKTE_STRICH / 2.0, 3.0)
			ci.draw_colored_polygon(PackedVector2Array([k + Vector2(-3, 1), k + Vector2(-3, -2), k + Vector2(-1.5, -0.5), k + Vector2(0, -3), k + Vector2(1.5, -0.5), k + Vector2(3, -2), k + Vector2(3, 1)]), Color("ffb347"))
	if _akte_klein:
		return
	for a: Dictionary in st["akte"]:
		var von := x0 + (int(a["start"]) - 1) * AKTE_STRICH + 1.0
		var bis := x0 + (int(a["start"]) + int(a["laenge"]) - 1) * AKTE_STRICH - 1.0
		var laeuft := jetzt >= int(a["start"]) and jetzt < int(a["start"]) + int(a["laenge"])
		var kante := Color(Stil.KUPFER, 0.9 if laeuft else 0.45)
		ci.draw_rect(Rect2(von, 14.0, bis - von, 1.0), kante)
		ci.draw_rect(Rect2(von, 13.0, 1.0, 2.0), kante)
		ci.draw_rect(Rect2(bis - 1.0, 13.0, 1.0, 2.0), kante)
		var mitte := (von + bis) / 2.0
		if str(a["typ"]) != "":
			_gegner_bild(ci, str(a["typ"]), Rect2(Vector2(mitte - 5.0, 15.0), Vector2(10, 10)))
		else:
			Stil.schreibe_mittig(ci, Vector2(mitte, 20.0), "?", Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))


## Erstes Standbild eines Gegners (Blick nach rechts), eingepasst in `r`.
func _gegner_bild(ci: Control, typ: String, r: Rect2) -> void:
	if not Werte.GEGNER.has(typ):
		return
	var d := Werte.grafik_daten(Werte.GEGNER[typ])
	var pfad := str(d.get("blatt", ""))
	if pfad == "":
		return
	if not _blaetter.has(pfad):
		_blaetter[pfad] = load(pfad) if ResourceLoader.exists(pfad) else null
	var tex: Texture2D = _blaetter[pfad]
	if tex == null:
		return
	var kante := float(d.get("zelle", 48))
	ci.draw_texture_rect_region(tex, r, Rect2(0, 0, kante, kante))


func _male_neu(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	Stil.holo_pille(ci, r, Stil.LEUCHT)
	if Touch.drueber(ci as Emblem):
		Stil.holo_feld(ci, r, true)
	Stil.schreibe_mittig(ci, ci.size / 2.0, tr("NEU"), Stil.KLEIN, Color.WHITE if Touch.drueber(ci as Emblem) else Stil.LEUCHT)


func _male_tipp_oben(ci: Control) -> void:
	if _tipp_oben_x >= 0.0 and _tipp_oben_x < ci.position.x + ci.size.x:   # feine Leitung vom Knopf zur Tafel (wie im Startmenü)
		var kx := roundf(_tipp_oben_x - ci.position.x)
		ci.draw_rect(Rect2(kx, -5.0, 1.0, 5.0), Color(Stil.HOLO_HELL, 0.8))
		ci.draw_rect(Rect2(kx - 1.0, -5.0, 3.0, 1.0), Stil.HOLO_TEXT)
	_male_tafel_tipp(ci, Rect2(Vector2.ZERO, ci.size), _tipp_oben_titel, _tipp_oben_text, Color.WHITE)


## Tooltip-Tafel – Name in Brakk Holo, Text in VT323.
func _male_tafel_tipp(ci: Control, r: Rect2, titel: String, text: String, farbe: Color) -> void:
	Stil.holo_insel(ci, r, _jetzt())
	Stil.titel(ci, r.position + Vector2(9, 10), titel, Stil.NORMAL, farbe)
	Stil.absatz(ci, r.position + Vector2(9, 16), text, 200.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.85))


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


## Bauleiste ein- oder ausklappen (Klappe über der Konsole oder [B]).
func klappe() -> void:
	eingeklappt = not eingeklappt
	if eingeklappt:
		spiel.werkzeug = Karte.FREI   # mit eingeklappter Leiste ist kein Werkzeug mehr sichtbar gewählt


func _male_klappe(ci: Control) -> void:
	var m := Vector2(9.0, ci.size.y / 2.0)
	var farbe := Stil.LEUCHT if Touch.drueber(ci as Emblem) else Stil.TEXT
	var pfeil := PackedVector2Array([m + Vector2(-3, 1.5), m + Vector2(3, 1.5), m + Vector2(0, -2)]) if eingeklappt \
		else PackedVector2Array([m + Vector2(-3, -1.5), m + Vector2(3, -1.5), m + Vector2(0, 2)])
	ci.draw_colored_polygon(pfeil, farbe)
	if eingeklappt:
		Stil.schreibe(ci, Vector2(16, ci.size.y / 2.0), tr("Bauleiste [B]"), Stil.KLEIN, farbe)


func _male_konsole(ci: Control) -> void:
	if ci.size.x < 60.0:
		return   # noch nicht ausgemessen (erstes Bild)
	var w := ci.size.x
	var h := ci.size.y
	var t := _jetzt()
	# Sockel mit schrägen Schultern, der aus dem unteren Bildrand wächst
	var aussen := PackedVector2Array([Vector2(0, h), Vector2(14, 16), Vector2(36, 4), Vector2(w - 36, 4), Vector2(w - 14, 16), Vector2(w, h)])
	var innen := PackedVector2Array([Vector2(3, h), Vector2(16, 17), Vector2(37, 6), Vector2(w - 37, 6), Vector2(w - 16, 17), Vector2(w - 3, h)])
	# abends (Paul: „Farbe gut, aber zu wenig, billig, effektlos“): Material, Tiefe, Licht und Zustände
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-2, h), Vector2(13, 14), Vector2(35, 2), Vector2(w - 35, 2), Vector2(w - 13, 14), Vector2(w + 2, h)]), Color(0, 0, 0, 0.35))   # weicher Schatten nach außen
	ci.draw_colored_polygon(aussen, Stil.RAHMEN)
	if _metall != null:   # gebürstetes Metall (PixelLab-Textur, gekachelt)
		var uv := PackedVector2Array()
		for q: Vector2 in innen:
			uv.append(q / _metall.get_size())
		ci.draw_colored_polygon(innen, Color.WHITE, uv, _metall)
	else:
		ci.draw_colored_polygon(innen, Stil.METALL_DUNKEL)
	# Fase: Lichtkante oben, Schattenkante an den Schultern
	ci.draw_line(Vector2(37, 6), Vector2(w - 37, 6), Color(Stil.RAHMEN_HELL, 0.9), 1.0)
	ci.draw_line(Vector2(16, 17), Vector2(37, 6), Color(Stil.RAHMEN_HELL, 0.55), 1.0)
	ci.draw_line(Vector2(w - 37, 6), Vector2(w - 16, 17), Color(0, 0, 0, 0.45), 1.0)
	ci.draw_rect(Rect2(Vector2(38, 7), Vector2(w - 76, 1)), Color(0, 0, 0, 0.35))
	_male_wanne(ci)
	# Leuchtlinie oben: Energieleitung mit wanderndem Lichtpuls (im Kampf gedimmt, beim Wellenstart rasen drei Pulse)
	_male_lauflicht(ci, w, t)
	# Nieten (runder Kopf, `_niete`) an Schultern und Ecken
	for p: Vector2 in [Vector2(8, h - 7), Vector2(w - 10, h - 7), Vector2(40, 9), Vector2(w - 42, 9), Vector2(19, h - 7)]:
		_niete(ci, p)
	# rechte Schulter: Lüftungsgitter (PixelLab) und Statuslampe – grün in der Bauphase, rot pulsierend im Kampf
	if _gitter != null:
		Stil.bild(ci, _gitter, Vector2(w - 25, h - 10), 2)
	var lampe := Vector2(w - 28, h - 28)
	var an := Color("8fa858") if _bauphase else Color("d0503a")
	var puls := 0.85 + 0.15 * sin(t * 1.5) if _bauphase else 0.5 + 0.5 * absf(sin(t * 3.0))
	ci.draw_circle(lampe, 9.0, Color(an, 0.10 * puls))   # Schein auf dem Metall
	ci.draw_circle(lampe, 7.0, Color(an, 0.12 * puls))
	var lampe_bild := _lampe_gruen if _bauphase else _lampe_rot
	if lampe_bild != null:
		Stil.bild(ci, lampe_bild, lampe, 2, Color(1, 1, 1).lerp(Color(0.6, 0.6, 0.65), 1.0 - puls))
	else:
		ci.draw_circle(lampe, 2.0, Stil.METALL_TIEF)
		ci.draw_circle(lampe, 1.5, Color(an, puls))
	if entwurf == "a":
		_male_monitor(ci, Rect2(Vector2(13, 18), Vector2(28, 26)), t)
	else:
		_male_kabel(ci, w, h, t)


## abends: Nietkopf 4×4 – runde Ecken, Glanz oben links, Schatten unten rechts (zu klein für PixelLab, das erst ab 16 px malt).
func _niete(ci: Control, p: Vector2) -> void:
	ci.draw_rect(Rect2(p + Vector2(1, 0), Vector2(2, 4)), Color("4e6571"))
	ci.draw_rect(Rect2(p + Vector2(0, 1), Vector2(4, 2)), Color("4e6571"))
	ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(1, 1)), Color("b8c0c6"))   # Glanz
	ci.draw_rect(Rect2(p + Vector2(2, 1), Vector2(1, 1)), Color("8a949f"))
	ci.draw_rect(Rect2(p + Vector2(1, 2), Vector2(1, 1)), Color("8a949f"))
	ci.draw_rect(Rect2(p + Vector2(3, 2), Vector2(1, 1)), Color("333e48"))   # Schatten
	ci.draw_rect(Rect2(p + Vector2(1, 3), Vector2(2, 1)), Color("333e48"))
	ci.draw_rect(Rect2(p + Vector2(1, 4), Vector2(2, 1)), Color(0, 0, 0, 0.4))


## abends: dunkle, eingelassene Wanne hinter den Kacheln – die Kacheln sitzen darin, statt auf der Fläche zu kleben.
func _male_wanne(ci: Control) -> void:
	var r := Rect2()
	for k: Kachel in kacheln.values() + wunsch_kacheln:
		if not k.visible:
			continue
		var kr := Rect2(k.position + Vector2(0, -1.0), Vector2(k.size.x, 42.0) * k.scale)   # Kacheln sind Kinder der Konsole
		r = kr if r.size.x <= 0.0 else r.merge(kr)
	if r.size.x <= 0.0:
		return
	r = r.grow_individual(4.0, 1.0, 4.0, 2.0)
	if _metall != null:   # gleiches gebürstetes Metall wie die Schultern, nur tiefer und dunkler (Paul: auch die Fläche unter den Kacheln)
		ci.draw_texture_rect(_metall, r, true, Color(0.62, 0.64, 0.72))
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(0, 0, 0, 0.25))   # oben tiefer im Schatten
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(0, 0, 0, 0.25))
	else:
		ci.draw_rect(r, Color(Stil.METALL_TIEF, 0.85))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(0, 0, 0, 0.6))                       # Innenschatten oben
	ci.draw_rect(Rect2(r.position + Vector2(0, 1), Vector2(1, r.size.y - 1)), Color(0, 0, 0, 0.35))
	ci.draw_rect(Rect2(Vector2(r.position.x, r.end.y - 1.0), Vector2(r.size.x, 1)), Color(Stil.RAHMEN, 0.7))   # Lichtkante unten
	ci.draw_rect(Rect2(Vector2(r.end.x - 1.0, r.position.y + 1.0), Vector2(1, r.size.y - 1)), Color(Stil.RAHMEN, 0.4))


## Entwurf a: kleiner Bildschirm auf der linken Schulter – zeigt das Bauwerk unter der Maus bzw. das gewählte, sonst Radar.
var _monitor_typ := Karte.FREI

func _male_monitor(ci: Control, r: Rect2, t: float) -> void:
	var schirm := r.grow(-2.0)
	if _monitor_rahmen != null:   # PixelLab-Rahmen (27×27, Bildschirm 17×17 ab 5/5) – Inhalt darunter, Rahmen obendrauf
		r = Rect2(r.position + Vector2(0, -1), _monitor_rahmen.get_size())
		schirm = Rect2(r.position + Vector2(5, 5), Vector2(17, 17))
	else:
		ci.draw_rect(r, Stil.RAHMEN)
	ci.draw_rect(schirm, Color("0b1a20"))
	var m := schirm.get_center()
	if kacheln.has(_monitor_typ) and (kacheln[_monitor_typ] as Kachel).bild != null:
		var flimmern := 0.92 + 0.08 * sin(t * 23.0)
		Stil.bild(ci, (kacheln[_monitor_typ] as Kachel).bild, m, 2, Color(0.8 * flimmern, 1.05 * flimmern, 1.1 * flimmern))
	else:
		# Radar: Kreis, umlaufender Strahl, ein paar Punkte (im Kampf schneller)
		var rad := minf(9.0, schirm.size.x / 2.0 - 1.0)
		ci.draw_arc(m, rad, 0.0, TAU, 24, Stil.LEUCHT.darkened(0.55), 1.0)
		ci.draw_arc(m, rad * 0.5, 0.0, TAU, 16, Stil.LEUCHT.darkened(0.7), 1.0)
		var winkel := t * (2.0 if _bauphase else 4.5)
		for j in 7:   # abends: Nachleuchten hinter dem Strahl
			var wj := winkel - j * 0.12
			ci.draw_line(m, m + Vector2(cos(wj), sin(wj)) * rad, Color(Stil.LEUCHT, 0.55 * (1.0 - j / 7.0) if j > 0 else 1.0), 1.0)
		# Punkte: so viele wie Gegnergruppen der (nächsten) Welle, sie leuchten auf, wenn der Strahl sie streift
		var punkte := clampi(_gruppen.size() * 2, 3, 9)
		for i in punkte:
			var a := float(i) * 2.399 + 0.6
			var hell := clampf(1.0 - fposmod(winkel - a, TAU) / 2.5, 0.0, 1.0)
			var q := m + Vector2(cos(a), sin(a)) * rad * (0.3 + fmod(i * 0.37, 0.65))
			ci.draw_rect(Rect2(q - Vector2(0.5, 0.5), Vector2(1, 1)), Color(Stil.KUPFER, 0.15 + hell * 0.85))
			if hell > 0.8:
				ci.draw_rect(Rect2(q - Vector2(1.5, 1.5), Vector2(3, 3)), Color(Stil.KUPFER, 0.25))
	# Abtastlinien
	var y := schirm.position.y
	while y < schirm.end.y:
		ci.draw_rect(Rect2(Vector2(schirm.position.x, y), Vector2(schirm.size.x, 0.5)), Color(0, 0, 0, 0.35))
		y += 1.5
	# abends: Glas – schräger Reflex oben links, Lichtkante am Rahmen
	ci.draw_colored_polygon(PackedVector2Array([schirm.position, schirm.position + Vector2(9, 0), schirm.position + Vector2(0, 7)]), Color(1, 1, 1, 0.08))
	ci.draw_line(schirm.position + Vector2(11, 0), schirm.position + Vector2(0, 10), Color(1, 1, 1, 0.07), 1.0)
	if _monitor_rahmen != null:
		ci.draw_texture(_monitor_rahmen, r.position)
	else:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(Stil.RAHMEN_HELL, 0.8))


## Entwurf b: Lichtpuls läuft über die Leuchtleiste; beim Wellenstart rasen drei Pulse zum Start-Emblem.
func _male_lauflicht(ci: Control, w: float, t: float) -> void:
	var x0 := 40.0
	var lang := w - 80.0
	ci.draw_rect(Rect2(Vector2(x0, 6), Vector2(lang, 1)), Stil.LEUCHT.darkened(0.2 if _bauphase else 0.65))   # abends: Leitung wieder kräftig, der Puls läuft heller darüber
	var start_puls := t - _kampf_seit < 1.6
	var pulse: Array = []
	if start_puls:
		for i in 3:
			pulse.append(fmod((t - _kampf_seit) * 1.8 + i * 0.18, 1.0))
	elif _bauphase:
		pulse.append(fmod(t / 2.6, 1.0))
	for f: float in pulse:
		var x := x0 + f * lang
		ci.draw_rect(Rect2(Vector2(x - 14.0, 5), Vector2(16, 3)), Color(Stil.LEUCHT, 0.18))   # Schein
		for k in 8:
			var hell := 1.0 - k / 8.0
			ci.draw_rect(Rect2(Vector2(x - k * 2.0, 6), Vector2(2, 1)), Color(Stil.LEUCHT.lightened(0.6), hell))


## Entwurf b: zwei Kabel von der rechten Schulter am Boden entlang zum Start-Emblem, mit wanderndem Lichtpunkt.
func _male_kabel(ci: Control, w: float, h: float, t: float) -> void:
	var ziel := start.position - _konsole.position + Vector2(8.0, start.size.y - 4.0)
	# Anschlusskasten an der rechten Schulter
	ci.draw_rect(Rect2(Vector2(w - 26, h - 16), Vector2(12, 8)), Stil.RAHMEN)
	ci.draw_rect(Rect2(Vector2(w - 25, h - 15), Vector2(10, 6)), Stil.METALL)
	ci.draw_rect(Rect2(Vector2(w - 22, h - 13), Vector2(4, 2)), Stil.LEUCHT if _bauphase else Stil.LEUCHT.darkened(0.5))
	for n in 2:
		var y := h - 4.0 + n * 2.0
		var punkte := PackedVector2Array([Vector2(w - 20, h - 8), Vector2(w - 20 + n * 2, y), Vector2(ziel.x - 6 + n * 2, y), Vector2(ziel.x - 6 + n * 2, ziel.y)])
		ci.draw_polyline(punkte, Stil.METALL_TIEF, 2.0)
		ci.draw_polyline(punkte, Stil.RAHMEN, 1.0)
	# wandernder Punkt (beim Wellenstart schnell)
	var tempo_f := 1.6 if t - _kampf_seit < 1.6 else 0.35
	var f := fmod(t * tempo_f, 1.0)
	var x := lerpf(w - 20.0, ziel.x - 6.0, f)
	ci.draw_rect(Rect2(Vector2(x - 1.0, h - 4.5), Vector2(2, 1)), Stil.LEUCHT if (_bauphase or t - _kampf_seit < 1.6) else Stil.LEUCHT.darkened(0.6))


func _male_tipp(ci: Control) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	var meldung: bool = spiel._meldung_zeit > 0.0 and _tipp_text == spiel._meldung
	if meldung or _tipp_warnung or _tipp_titel == "":
		# Meldezeile als Holo-Pille, Farbe nach der Art (18.11.: Geld, Ereignis)
		var farbe: Color = {"geld": Stil.GOLD, "ereignis": Stil.LEUCHT, "warnung": Stil.ROT}.get(
			"warnung" if _tipp_warnung else (_meldungs_art(_tipp_text, str(spiel._meldung_art)) if meldung else ""), Stil.HOLO_HELL)
		Stil.holo_pille(ci, r, farbe)
		ci.draw_rect(Rect2(3.0, 5.0, 2.0, ci.size.y - 8.0), farbe)
		Stil.absatz(ci, Vector2(11, 4), _tipp_text, 220.0, Stil.KLEIN, Color.WHITE.lerp(farbe, 0.3))
		return
	_insel(ci)
	Stil.titel(ci, Vector2(11, 11), _tipp_titel, Stil.NORMAL, Color.WHITE)
	Stil.absatz(ci, Vector2(11, 18), _tipp_text, 220.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.9))


## main.melde kennt nur „geld“ und „ereignis“ – schlechte Nachrichten und Absagen erkennt die Anzeige am
## Text und färbt sie rot.
const ABSAGEN := ["Nicht genug", "Kein ", "Hier ist kein", "Dort ", "Zu weit"]
const SCHLECHT := ["verloren!", "verloren und", "wurde zerstört", "gesprengt", "ausgefallen –", "lahmgelegt"]
## Englische Gegenstücke (Regel für die Übersetzung von Meldungen: sprache/berichte/B3.md → „Kennungen“). Auf Englisch
## gelten beide Listen, weil noch nicht übersetzte Meldungen deutsch ankommen; auf Deutsch nur die deutsche.
const ABSAGEN_EN := ["Not enough", "No ", "Nothing ", "There's no", "There is no", "There's already", "Can't", "Too far"]   # sprache: fest (Kennungen)
const SCHLECHT_EN := ["lost!", "lost its", "was destroyed", "blew up", "blown up", "broke down", "disabled"]   # sprache: fest (Kennungen)

static func _meldungs_art(text: String, art: String) -> String:
	var englisch := Sprache.wahl == "en"
	for a: String in (ABSAGEN + ABSAGEN_EN if englisch else ABSAGEN):
		if text.begins_with(a):
			return "warnung"
	if art == "geld":
		return art
	for a: String in (SCHLECHT + SCHLECHT_EN if englisch else SCHLECHT):
		if text.contains(a):
			return "warnung"
	return art


func _male_start(ci: Control) -> void:
	var m := ci.size / 2.0
	var bereit: bool = not (ci as Emblem).disabled
	if _start_bild != null:
		if bereit:
			# bereit: pulsiert sanft, unter der Maus heller
			var puls := 0.92 + 0.08 * sin(_jetzt() * 3.0)
			if Touch.drueber(ci as Emblem):
				puls = 1.15
			if _bauphase:   # abends: in der Bauphase atmet ein Leuchtring nach außen – „hier geht's los“
				var k := fmod(_jetzt() / 1.8, 1.0)
				var rad := minf(ci.size.x, ci.size.y) * 0.5
				ci.draw_arc(m, rad * (0.78 + k * 0.32), 0.0, TAU, 8, Color(Stil.LEUCHT, 0.5 * (1.0 - k)), 2.0)
				ci.draw_arc(m, rad * 0.9, 0.0, TAU, 8, Color(Stil.LEUCHT, 0.08 + 0.06 * sin(_jetzt() * 3.0)), 4.0)
			Stil.bild(ci, _start_bild, m, 3, Color(puls, puls, puls))
		else:
			Stil.bild(ci, _start_laeuft if _start_laeuft != null else _start_bild, m, 3, Color(1, 1, 1) if _start_laeuft != null else Color(0.45, 0.45, 0.5))
		return
	var farbe := Stil.LEUCHT if bereit else Stil.TEXT_BLASS
	if bereit:
		Stil.symbol(ci, "play", m + Vector2(1, -7), 2.0, farbe)
		Stil.schreibe_mittig(ci, m + Vector2(0, 7), tr("Angriff") if _angreifer else tr("Start"), Stil.NORMAL, farbe)
		Stil.schreibe_mittig(ci, m + Vector2(0, 15), tr("Leer"), Stil.KLEIN, Stil.TEXT_BLASS)
	else:
		Stil.schreibe_mittig(ci, m, tr("läuft"), Stil.NORMAL, farbe)


func _male_tempo(ci: Control) -> void:
	# Vorspul-Pfeile (einer je Stufe leuchtet) und darunter die Stufe: man sieht, dass hier das Tempo sitzt
	var stufe := roundi(spiel._tempo_faktor)
	var m := ci.size / 2.0
	for i in 3:
		var farbe := Stil.LEUCHT if i < stufe else Stil.RAHMEN_HELL
		var x := m.x - 7.0 + i * 5.0
		for k in 4:
			ci.draw_rect(Rect2(Vector2(x + k * 0.5, m.y - 6.0 + k), Vector2(1, 1)), farbe)
			ci.draw_rect(Rect2(Vector2(x + k * 0.5, m.y - 1.0 - k), Vector2(1, 1)), farbe)
	Stil.schreibe_mittig(ci, m + Vector2(0, 6), "×%d" % stufe, Stil.KLEIN, Stil.LEUCHT if stufe > 1 else Stil.TEXT)


## Zurück-Pfeil (Bogen mit Spitze) für den Handy-Knopf [Z].
func _male_zurueck(ci: Control) -> void:
	var m := ci.size / 2.0
	var farbe := Stil.LEUCHT if Touch.drueber(ci as Emblem) else Stil.TEXT
	ci.draw_arc(m + Vector2(1, 2), 7.0, -PI * 0.95, PI * 0.5, 12, farbe, 2.0)
	var spitze := m + Vector2(-6, 0)
	ci.draw_colored_polygon(PackedVector2Array([spitze + Vector2(-4, -2), spitze + Vector2(4, -2), spitze + Vector2(0, 4)]), farbe)


func _male_glyphe(ci: Control, zeilen: Array, akzent: Color) -> void:
	# weicher Schein, Glyphe, unter der Maus weiß mit Linie darunter; eingeschaltet bleibt beides an
	var b := ci as Emblem
	var drueber := Touch.drueber(b) and not b.disabled
	var an := b.leuchtet or drueber
	var m := (ci.size / 2.0).floor()
	ci.draw_circle(m, 11.0, Color(0.04, 0.02, 0.1, 0.5))   # dunkler Grund: das Spielfeld dahinter ist hell
	ci.draw_circle(m, 11.0, Color(akzent, 0.4 if an else 0.2))
	var farbe := Color.WHITE if an else Color(Stil.HOLO_TEXT, 0.9)
	Stil.glyphe(ci, zeilen, m, Color(farbe, 0.35) if b.disabled else farbe)
	if an:
		ci.draw_rect(Rect2(m.x - 7.0, m.y + 11.0, 14.0, 1.0), Color(Stil.HOLO_TEXT if drueber else akzent.lightened(0.4), 0.95))


# ------------------------------------------------------------------ Knöpfe oben rechts

func _lexikon_klick() -> void:
	spiel._nachschlag.visible = false
	spiel._lexikon.umschalten()


## Klick auf „Neu“: in einer Partie mit Elite-Akten öffnet die Übersicht gleich bei „Eliten und Bosse“,
## im normalen Spiel vor einer Eliterunde bei „Eliten“.
func _neu_klick() -> void:
	if spiel._lexikon.visible or (spiel.elitewellen.leiste().is_empty() and spiel.eliteansage.elite_typ(spiel.welle) == ""):
		_lexikon_klick()
		return
	spiel._nachschlag.visible = false
	spiel._lexikon.zeige_eliten()


func _formationen_klick() -> void:
	spiel._lexikon.visible = false
	spiel._nachschlag.umschalten()


func _schadensliste_klick() -> void:
	if is_instance_valid(schadensliste) and schadensliste.get("per_knopf") != null:
		schadensliste.set("per_knopf", not bool(schadensliste.get("per_knopf")))


# ------------------------------------------------------------------ Pausenmenü (16.11.)
## Knopf oben rechts oder [Esc]: Das Spiel hält an, in der Mitte erscheint das Menü – Weiter, Neustart, Einstellungen,
## Hauptmenü. Die Oberfläche läuft weiter (process_mode ALWAYS), das Spiel steht (get_tree().paused).

## Eintrag des Pausenmenüs als Leuchtschrift ohne Kasten (wie Hauptliste und Einstellungen im
## Startmenü): Name in Brakk Holo, Wert rechts in VT323; unter der Maus Lila-Schein, Linie darunter und Einzug.
class Tafelknopf extends Button:
	const Stil := preload("res://scripts/ui/ui_stil.gd")
	var beschriftung := ""
	var wert := ""
	var art := "zeile"       # "zeile", "regler" (Name und Wert, nur Anzeige), "schritt" (kleines Feld − oder +)
	var warnt := false
	var t := 0.0             # 0..1: wie weit die Zeile markiert ist

	func _process(dt: float) -> void:
		var ziel := 1.0 if Touch.drueber(self) and not disabled else 0.0
		if not is_equal_approx(t, ziel):
			t = UiBewegung.naeher(t, ziel, dt / maxf(Engine.time_scale, 0.01), UiBewegung.ZEILE)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var w := UiBewegung.weich(t)
		var cy := size.y / 2.0
		if art == "schritt":
			Stil.holo_feld(self, r, Touch.drueber(self))
			Stil.schreibe_mittig(self, r.get_center(), beschriftung, Stil.NORMAL, Color.WHITE if Touch.drueber(self) else Stil.HOLO_TEXT)
			return
		if w > 0.01:
			var c0 := Color(Stil.HOLO, 0.4 * w)
			var c1 := Color(Stil.HOLO, 0.0)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0.0), r.end, Vector2(0.0, r.end.y)]), PackedColorArray([c0, c1, c1, c0]))
			draw_rect(Rect2(0.0, size.y - 1.0, roundf(size.x * w), 1.0), Color(Stil.HOLO_TEXT, 0.8 * w))
			draw_rect(Rect2(0.0, 0.0, 2.0, size.y), Color(Stil.HOLO_TEXT, w))
		var farbe := Stil.HOLO_TEXT.lerp(Color.WHITE, w)
		if warnt:
			farbe = Stil.WARN
		elif disabled:
			farbe = Color(Stil.HOLO_TEXT, 0.35)
		var klein := Stil.lesbar(Stil.NORMAL)
		Stil.titel(self, Vector2(8.0 + 3.0 * w, cy - 2.0), tr(beschriftung), klein if beschriftung == "Zurück" or warnt else Stil.GROSS, farbe)
		if wert != "":
			var rechts := size.x - (PAUSE_SCHRITT_HANDY + 19.0 if Touch.ohne_maus() else 37.0) - Stil.breite(wert, klein) / 2.0 if art == "regler" else size.x - 8.0 - Stil.breite(wert, klein)
			Stil.schreibe(self, Vector2(rechts, cy), wert, klein, Stil.LEUCHT if Touch.drueber(self) else Color(Stil.HOLO_TEXT, 0.35 if disabled else 0.8))


var _pause: Control
var _pause_tafel: Malflaeche
var _pause_titel := "Pause"
var _pause_knoepfe: Array[Tafelknopf] = []
var _einstellungen := false
var _code_feld: LineEdit   # unsichtbares Eingabefeld für Entwicklercodes (Einstellungen), gezeichnet wird der Knopf
# Das Pause-Menü geht im Kampf von selbst auf, wenn die Seite den
# Fokus verliert – ein Tipp, der gerade unterwegs war, traf dann „Hauptmenü“ oder „Neustart“. Deshalb: kurze Sperre nach
# dem Aufgehen, und beide Knöpfe fragen nach (zweiter Tipp innerhalb weniger Sekunden).
const PAUSE_BREITE := 190.0        # Zeilen des Pausenmenüs
const PAUSE_RAND := 14.0
const PAUSE_ZEILE := 20.0
const PAUSE_ZEILE_HANDY := 36.0    # am Handy Zeilen und −/+ so groß wie eine Fingerkuppe
const PAUSE_BREITE_HANDY := 230.0
const PAUSE_SCHRITT_HANDY := 34.0
const PAUSE_SPERRE_MS := 700
const SICHER_FRIST_MS := 4000
var _pause_seit_ms := 0
var _sicher_was := ""
var _sicher_ms := 0


func _baue_pause() -> void:
	_pause = ColorRect.new()
	(_pause as ColorRect).color = Color(0.02, 0.01, 0.06, 0.6)
	_pause.size = Vector2(BREITE, HOEHE)
	_pause.mouse_filter = Control.MOUSE_FILTER_STOP   # nichts dahinter anklicken
	_pause.visible = false
	wurzel.add_child(_pause)
	_pause_tafel = Malflaeche.new()
	_pause_tafel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_tafel.malen = func(ci: Control):
		# Holo-Tafel mit Überschrift als Leuchtzeile, wie die Einstellungen im Startmenü
		Stil.holo_insel(ci, Rect2(Vector2.ZERO, ci.size), _jetzt())
		var tw := Stil.titel(ci, Vector2(PAUSE_RAND, 18.0), tr(_pause_titel).to_upper(), Stil.GROSS, Color.WHITE)
		ci.draw_rect(Rect2(PAUSE_RAND, 27.0, ceilf(tw) + 20.0, 1.0), Color(Stil.HOLO_TEXT, 0.9))
		ci.draw_rect(Rect2(PAUSE_RAND, 28.0, ceilf(tw) + 20.0, 2.0), Color(Stil.HOLO_HELL, 0.25))
	_pause.add_child(_pause_tafel)
	_code_feld = LineEdit.new()
	_code_feld.max_length = 32
	_code_feld.modulate = Color(1, 1, 1, 0)
	_code_feld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_code_feld.position = Vector2(-400, -400)
	_code_feld.size = Vector2(200, 30)
	_code_feld.context_menu_enabled = false
	_code_feld.text_changed.connect(func(_t: String) -> void: _einstellungsseite())
	_code_feld.text_submitted.connect(func(_t: String) -> void: _loese_code())
	_pause.add_child(_code_feld)
	process_mode = Node.PROCESS_MODE_ALWAYS   # Oberfläche bedienbar, während das Spiel pausiert


func _pause_zeige(eintraege: Array) -> void:
	var vorher := {}   # beim Neuaufbau derselben Seite bleibt die markierte Zeile markiert (kein Aufblitzen)
	for k in _pause_knoepfe:
		vorher[k.position] = k.t
		k.queue_free()
	_pause_knoepfe.clear()
	var y := 37.0
	# lange Listen (Ego/Schulter mit allen Schaltern) rücken enger, damit die Tafel in 360 Bildpunkte Höhe passt
	var handy := Touch.ohne_maus()
	var breit := PAUSE_BREITE_HANDY if handy else PAUSE_BREITE
	var zeile := PAUSE_ZEILE_HANDY if handy else PAUSE_ZEILE
	var takt := minf(zeile + (1.0 if handy else 3.0), floorf((HOEHE - 46.0) / maxf(1.0, eintraege.size())))
	var zh := minf(zeile, takt - 1.0)
	var schritt := Vector2(PAUSE_SCHRITT_HANDY, zh - 2.0) if handy else Vector2(18, 18)
	for e: Array in eintraege:
		var teile := str(e[0]).split(": ", true, 1)
		if e.size() >= 3:
			# Regler (16.11.): [Text, lauter, leiser] – Name links, rechts − Wert +
			_pause_knopf(teile[0], teile[1], "regler", Vector2(PAUSE_RAND, y), Vector2(breit, zh), null)
			_pause_knopf("−", "", "schritt", Vector2(PAUSE_RAND + breit - 37.0 - 2.0 * schritt.x, y + 1.0), schritt, e[2])
			_pause_knopf("+", "", "schritt", Vector2(PAUSE_RAND + breit - schritt.x, y + 1.0), schritt, e[1])
		else:
			var k := _pause_knopf(teile[0], teile[1] if teile.size() > 1 else "", "zeile", Vector2(PAUSE_RAND, y), Vector2(breit, zh), e[1])
			k.warnt = str(e[0]).begins_with("Sicher?")
			k.t = float(vorher.get(k.position, 0.0))
		y += takt
	_pause_tafel.size = Vector2(breit + 2.0 * PAUSE_RAND, y + 9.0)
	_pause_tafel.position = ((Vector2(BREITE, HOEHE) - _pause_tafel.size) / 2.0).round()
	_pause_tafel.queue_redraw()


func _pause_knopf(text: String, wert: String, art: String, ort: Vector2, groesse: Vector2, aktion: Variant) -> Tafelknopf:
	var k := Tafelknopf.new()
	Stil.leerer_knopf(k)
	k.beschriftung = text
	k.wert = wert
	k.art = art
	k.position = ort
	k.size = groesse
	if art == "regler":
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE   # nur Anzeige, nicht ausgegraut
	elif aktion == null:
		k.disabled = true
	else:
		k.pressed.connect(aktion)
	_pause_tafel.add_child(k)
	_pause_knoepfe.append(k)
	return k


func pause_an() -> void:
	if _pause.visible:
		return
	if wiedereinstieg_offen():
		_wieder.visible = false   # das Pausenmenü übernimmt („Weiter“ per Klick fängt Maus und Vollbild)
		get_tree().paused = _wieder_war_pausiert
	_pause.visible = true
	Ton.spiele(self, "ui-fenster-auf")
	_pause.modulate.a = 0.0
	_pause_seit_ms = Time.get_ticks_msec()
	_sicher_was = ""
	get_tree().paused = true
	if spiel.get("_zoom_grund") != null:
		spiel._zoom_grund.visible = false   # das Spiel steht: main blendet ihn erst danach wieder ein
	if spiel.get("_laufband") != null and spiel._laufband.visible:
		spiel._laufband.visible = false   # Taktikplaner nicht über dem Pause-Menü; main holt ihn danach zurück
		spiel._laufband_vor_pause = true
	_hauptseite()


## Fenster verliert den Fokus (Alt+Tab, anderer Browser-Tab, Handy: App im Hintergrund) → im Kampf pausieren.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if _pause != null and spiel != null and spiel.phase == KAMPF:
			pause_an()


## per_klick: aus einer Nutzergeste („Weiter“) – dann fängt _weiter die Maus selbst. Mit Esc geschlossen (keine
## Nutzergeste) bleibt das Spiel in Ego/Schulter im Browser stehen, bis ein Klick die Maus fängt.
func pause_aus(per_klick := false) -> void:
	_code_feld.release_focus()
	if _pause.visible:
		Ton.spiele(self, "ui-fenster-zu")
		TafelKlick.zu()
	_pause.visible = false
	get_tree().paused = false
	if not per_klick and _braucht_fangklick():
		wiedereinstieg_zeigen()


## „Weiter“ per Klick ist eine Nutzergeste: erst die Maus fangen, dann ein im Web verlorenes Vollbild zurückholen
## (in dieser Reihenfolge – sonst lehnte der Browser den Mausfang während des Wechsels ins Vollbild teils ab).
func _weiter() -> void:
	pause_aus(true)
	if spiel != null and is_instance_valid(spiel.ego):
		spiel.ego.fange_maus()
	if _voll_zurueck:
		_voll_zurueck = false
		Werte.setze_vollbild(true)


## Browser, Ego-/Schultersicht mit Maus: Mausfang geht nur aus einer Nutzergeste (Klick, Taste außer Esc).
func _braucht_fangklick() -> bool:
	return OS.has_feature("web") and spiel != null and is_instance_valid(spiel.ego) and spiel.ego.touch == null \
		and not WebMess.ohne_fang


func pausiert() -> bool:
	return _pause != null and _pause.visible


# ------------------------------------------------------------------ Wiedereinstieg im Web (21.11.)
## Der Browser beendet bei Esc Vollbild und Mausfang (Pointer Lock). Geht beides während der Partie verloren, öffnet
## sich das Pausenmenü („Weiter“ holt Maus und Vollbild zurück). Wurde das Menü in Ego/Schulter mit Esc geschlossen,
## steht das Spiel, unten steht klein „Klicken zum Weiterspielen“; der Klick fängt die Maus und löst keinen Schuss aus.
## Den Mausfang meldet die Ego-Sicht (ego_modus.gd), das Vollbild prüft _process hier.
var _wieder: Control
var _wieder_war_pausiert := false
var _voll_gesehen := false   # war das Vollbild seit dem letzten Einschalten wirklich an?
var _voll_zurueck := false   # beim Klick wieder ins Vollbild


func _baue_wiedereinstieg() -> void:
	var ebene := CanvasLayer.new()
	ebene.layer = 100   # über der Ego-Sicht (Ebene 2) und ihrem Ringterminal
	add_child(ebene)
	_wieder = ColorRect.new()
	(_wieder as ColorRect).color = Color(0, 0, 0, 0.2)
	_wieder.size = Vector2(BREITE, HOEHE)
	_wieder.scale = Vector2(2, 2)
	_wieder.mouse_filter = Control.MOUSE_FILTER_STOP
	_wieder.visible = false
	_wieder.gui_input.connect(_wiedereinstieg_klick)
	ebene.add_child(_wieder)
	var tafel := Malflaeche.new()
	tafel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var zeile := tr("Klicken zum Weiterspielen")
	tafel.size = Vector2(Stil.breite(zeile, Stil.KLEIN) + 20.0, 16.0).round()
	tafel.position = Vector2(((BREITE - tafel.size.x) / 2.0), HOEHE - 40.0).round()   # unten mittig, klein
	tafel.malen = func(ci: Control):
		Stil.holo_insel(ci, Rect2(Vector2.ZERO, ci.size), 0.0, 1.0, Stil.HOLO, true)
		Stil.schreibe_mittig(ci, Vector2(ci.size.x / 2.0, 11.0), zeile, Stil.KLEIN, Stil.HOLO_TEXT)
	_wieder.add_child(tafel)


func wiedereinstieg_offen() -> bool:
	return _wieder != null and _wieder.visible


## Spiel anhalten und auf den Klick warten. Steht das Pausenmenü offen, übernimmt das (sein Klick auf „Weiter“ fängt).
func wiedereinstieg_zeigen() -> void:
	if _wieder == null or _wieder.visible or pausiert():
		return
	_wieder_war_pausiert = get_tree().paused
	_wieder.visible = true
	get_tree().paused = true


func _wiedereinstieg_klick(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if not (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
		return
	_wieder.accept_event()
	wiedereinstieg_fertig()


## Weiter nach „Klicken zum Weiterspielen“: per Klick auf die Tafel oder, im Web, sobald die Seite die Maus beim
## Drücken schon gefangen hat (ego_modus.gd) – dann kommt der Klick selbst womöglich gar nicht mehr hier an.
func wiedereinstieg_fertig() -> void:
	if not wiedereinstieg_offen():
		return
	_wieder.visible = false
	TafelKlick.zu()
	get_tree().paused = _wieder_war_pausiert
	# Jetzt ist eine Nutzergeste da: Vollbild und Mausfang dürfen angefordert werden (12.12.: erst die Maus, dann das
	# Vollbild – sonst lehnte der Browser den Mausfang während des Wechsels ins Vollbild teils ab)
	if spiel != null and is_instance_valid(spiel.ego):
		spiel.ego.fange_maus()
	if _voll_zurueck:
		_voll_zurueck = false
		Werte.setze_vollbild(true)


func _process(_delta: float) -> void:
	if pausiert():   # Tafel blendet auf, Streifen und Bildfehler laufen weiter
		_pause.modulate.a = UiBewegung.auf((Time.get_ticks_msec() - _pause_seit_ms) / 1000.0)
		_pause_tafel.queue_redraw()
	if not OS.has_feature("web") or _wieder == null:
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		_voll_gesehen = true
		return
	if not (_voll_gesehen and Werte.vollbild):
		_voll_gesehen = false
		return
	# Vollbild verloren (Esc oder langes Esc im Browser), ohne dass das Spiel es ausgeschaltet hat
	_voll_gesehen = false
	Werte.vollbild = false   # Anzeige = echter Zustand, bis der Klick es zurückholt
	_voll_zurueck = true
	if pausiert():
		if _einstellungen:
			_einstellungsseite()
		else:
			_hauptseite()
	elif spiel.phase != 2:   # nicht auf der End-/Siegtafel
		pause_an()


func _hauptseite() -> void:
	if _code_feld != null:
		_code_feld.release_focus()
	if _einstellungen:
		Ton.spiele(self, "ui-fenster-zu")
	_einstellungen = false
	_pause_titel = "Pause"
	var neu := "Nochmal angreifen" if spiel.phantom_modus == "angriff" else "Neustart"
	var fragt := Time.get_ticks_msec() - _sicher_ms <= SICHER_FRIST_MS
	var zeilen: Array = [
		["Weiter", _weiter],
		["Sicher? Nochmal tippen" if fragt and _sicher_was == "neustart" else neu, _nachfragen.bind("neustart")],
		["Einstellungen", _einstellungsseite],
		["Sicher? Nochmal tippen" if fragt and _sicher_was == "menue" else ("Zurück in den Editor" if SzenarioEditor.testet else "Hauptmenü"), _nachfragen.bind("menue")],   # beim Szenario-Test ausdrücklich
	]
	if not Touch.ohne_maus():   # PC und Browser am PC: Vollbild direkt umschalten, das Menü bleibt offen
		zeilen.insert(1, ["Vollbild: %s" % (tr("an") if Werte.vollbild else tr("aus")), func():
			_voll_zurueck = false
			Werte.setze_vollbild(not Werte.vollbild)
			Werte.speichere_einstellungen()
			_hauptseite()])
	_pause_zeige(BrakkHilfe.pause_eintraege(spiel, zeilen))   # im Brakk-Modus mit „Steuerung“


## Neustart und Hauptmenü beenden die laufende Partie: erster Tipp fragt nach, der zweite (innerhalb der Frist) führt aus.
func _nachfragen(was: String) -> void:
	var jetzt := Time.get_ticks_msec()
	if jetzt - _pause_seit_ms < PAUSE_SPERRE_MS:
		return   # Tipp, der schon unterwegs war, als das Menü aufging
	if _sicher_was == was and jetzt - _sicher_ms <= SICHER_FRIST_MS:
		_sicher_was = ""
		get_tree().paused = false
		if was == "neustart":
			spiel._neustart()
		else:
			spiel._zum_menue()
		return
	_sicher_was = was
	_sicher_ms = jetzt
	_hauptseite()


func _einstellungsseite() -> void:
	if not _einstellungen:
		Ton.spiele(self, "ui-fenster-auf")
	_einstellungen = true
	_pause_titel = "Einstellungen"
	var zeilen: Array = [
		["Vollbild: %s" % (tr("an") if Werte.vollbild else tr("aus")), func():
			Werte.setze_vollbild(not Werte.vollbild)
			Werte.speichere_einstellungen()
			_einstellungsseite()],
		[("Ansicht: %s" if Touch.ohne_maus() else "Ansicht: %s [V]") % (tr("Draufsicht") if spiel.hd != null and spiel.hd.ist_draufsicht() else tr("schräg")), (func():
			spiel.hd.draufsicht_umschalten()
			_einstellungsseite()) if spiel.hd != null else null],
		["Musik: %s" % _prozent(Werte.musik), func(): _lautstaerke("musik", 10), func(): _lautstaerke("musik", -10)],
		["Geräusche: %s" % _prozent(Werte.toene), func(): _lautstaerke("toene", 10), func(): _lautstaerke("toene", -10)],
		["Code: " + (_code_feld.text + "_" if _code_feld.has_focus() else (_code_feld.text if _code_feld.text != "" else "–")), _code_tippen],   # Entwicklercodes
		["Einlösen", _loese_code],
		["Zurück", _hauptseite],
	]
	if spiel.brakk_modus and spiel.ego != null and spiel.ego.kit == null and spiel.ego.touch == null:
		zeilen.insert(4, [BrakkHolo.hud_text(), func():   # Brakk-HUD Konsole ↔ an den Händen
			BrakkHolo.hud_wechseln()
			_einstellungsseite()])
	if spiel.brakk_modus and spiel.ego != null and HeldSchulter.moeglich(spiel.ego.anfuehrer()):
		var vor := zeilen.size() - 3   # vor Code, Einlösen, Zurück
		zeilen.insert(vor, ["Perspektive: %s" % (tr("Schulter") if spiel.ego.schulter_an() else tr("Ego")), func():   # gespeichert je Held
			spiel.ego.schulter.umschalten()
			_einstellungsseite()])
		if spiel.ego.schulter_an():
			vor += 1
			zeilen.insert(vor, ["Schulter: %s" % (tr("links") if bool(Profil.einstellung(HeldSchulter.LINKS, false)) else tr("rechts")), func():
				Profil.setze_einstellung(HeldSchulter.LINKS, not bool(Profil.einstellung(HeldSchulter.LINKS, false)))
				_einstellungsseite()])
		if spiel.ego.anfuehrer() == "paul":
			zeilen.insert(vor + 1, ["Zielvorschau: %s" % (tr("an") if bool(Profil.einstellung("paul_zielvorschau", true)) else tr("aus")), func():
				Profil.setze_einstellung("paul_zielvorschau", not bool(Profil.einstellung("paul_zielvorschau", true)))
				_einstellungsseite()])
	if HandyLeistung.leicht():   # nur am Handy/Tablet: feste Bildrate (handy_leistung.gd)
		zeilen.insert(zeilen.size() - 3, ["Bildrate: %d" % HandyLeistung.bildrate(), func():
			HandyLeistung.bildrate_wechseln()
			_einstellungsseite()])
	if spiel.brakk_modus and spiel.ego != null:   # Bewegungsgefühl der Ego-/Schultersicht (ego_gefuehl.gd)
		var vor2 := zeilen.size() - 3
		zeilen.insert(vor2, ["Bewegungsglättung: %s" % (tr("an") if EgoGefuehl.glatt() else tr("aus")), func():
			Profil.setze_einstellung(EgoGefuehl.GLATT, not EgoGefuehl.glatt())
			_einstellungsseite()])
		if spiel.ego.touch == null:
			zeilen.insert(vor2 + 1, ["Zielhilfe (Maus): %s" % (tr("an") if bool(Profil.einstellung(EgoGefuehl.REIBUNG, true)) else tr("aus")), func():
				Profil.setze_einstellung(EgoGefuehl.REIBUNG, not bool(Profil.einstellung(EgoGefuehl.REIBUNG, true)))
				_einstellungsseite()])
		if Werte.HL_EGO:   # Helden lebendig (ego_lebendig.gd): Kamerawackeln 100/50/0, Mausempfindlichkeit 25–300 %
			zeilen.insert(zeilen.size() - 3, ["Kamerawackeln: %s" % _prozent(int(Profil.einstellung(EgoLebendig.WACKELN, 100))), func():
				EgoLebendig.wackeln_weiter()
				_einstellungsseite()])
			if spiel.ego.touch == null:
				zeilen.insert(zeilen.size() - 3, ["Mausempfindlichkeit: %s" % _prozent(int(Profil.einstellung(EgoLebendig.MAUS, 100))),
					_maus.bind(25), _maus.bind(-25)])
	_pause_zeige(zeilen)


## Entwicklercode – Knopf „Code“ aktiviert das Eingabefeld (am Handy das Eingabefenster des Browsers).
func _code_tippen() -> void:
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		var antwort: Variant = JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify("Code:"), JSON.stringify(_code_feld.text)], true)
		if antwort is String:
			_code_feld.text = (antwort as String).strip_edges()
	else:
		_code_feld.grab_focus()
		_code_feld.caret_column = _code_feld.text.length()
	_einstellungsseite()


func _loese_code() -> void:
	_code_feld.release_focus()
	if Profil.code_einloesen(_code_feld.text):
		_code_feld.text = ""
	_einstellungsseite()


func _maus(d: int) -> void:
	EgoLebendig.maus_aendern(d)
	_einstellungsseite()


static func _prozent(p: int) -> String:
	return Sprache.t("aus") if p <= 0 else Sprache.t("%d %%") % p


func _lautstaerke(was: String, d: int) -> void:
	if was == "musik":
		Werte.musik = clampi(Werte.musik + d, 0, 100)
		Musik.lautstaerke(get_tree())
	else:
		Werte.toene = clampi(Werte.toene + d, 0, 100)
	Werte.speichere_einstellungen()
	_einstellungsseite()


func _unhandled_input(event: InputEvent) -> void:
	if not pausiert():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_P]:
		if _einstellungen:
			_hauptseite()
		else:
			pause_aus()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ Zuweisungspfeil (HD-2D)
## Wie früher in 2D: kräftiger Pfeil mit Spitze, Einrastrahmen auf der Stellung. In HD-2D lag er auf dem Boden und
## verschwand unter den Mauern – jetzt im Bild, oben auf der Mauerkrone. Dazu laufen Lichtpunkte zum Ziel.
var _warnung: Control

func _male_schleuder_warnung() -> void:
	if spiel == null or spiel.im_kampf():
		return
	_male_turm_stuetzen()
	_male_formvorlage()
	var t := _jetzt()
	for b: Zonenbau in spiel.zonenbauten:
		if not is_instance_valid(b) or b.art != "schleuder" or (b.bedroht.is_empty() and not b.bedroht_vorschau):
			continue
		var warn: bool = b.bedroht_vorschau
		var hoch := 74.0 if spiel.hd != null else 64.0
		var m: Vector2 = spiel.welt_zu_bild(b.position) + Vector2(0, -hoch - 4.0 * absf(sin(t * (8.0 if warn else 3.0))))
		var gr := 15.0 if warn else 12.0
		var farbe := Color(1.0, 0.42, 0.2) if warn else Stil.KUPFER
		# Warnschild: Raute mit dunklem Rand, darin ein „!“
		var raute := PackedVector2Array([m + Vector2(0, -gr), m + Vector2(gr, 0), m + Vector2(0, gr), m + Vector2(-gr, 0)])
		var rand := PackedVector2Array([m + Vector2(0, -gr - 3), m + Vector2(gr + 3, 0), m + Vector2(0, gr + 3), m + Vector2(-gr - 3, 0)])
		_warnung.draw_colored_polygon(rand, Color(0.06, 0.05, 0.08, 0.85))
		_warnung.draw_colored_polygon(raute, farbe)
		_warnung.draw_rect(Rect2(m + Vector2(-2, -gr * 0.55), Vector2(4, gr * 0.7)), Color(0.08, 0.05, 0.04))
		_warnung.draw_rect(Rect2(m + Vector2(-2, gr * 0.3), Vector2(4, 4)), Color(0.08, 0.05, 0.04))
		if warn:
			var txt := tr("Schleuder trifft hier!")
			_hinweis_pille(m + Vector2(0, -gr), txt, Stil.ROT)


func _male_zuweisung() -> void:
	if spiel.hd == null:
		return
	var k: Karte = spiel.karte
	if k.zuweis_fabrik == Karte.KEINE:
		return
	var von: Vector2 = spiel.welt_zu_bild(k.mitte(k.zuweis_fabrik))
	for w: Vector2i in k.zuweis_ziele:
		var nach: Vector2 = spiel.welt_zu_bild(k.mitte(w))
		_pfeil_bild(von, nach, Stil.GOLD, 1.0)
		_einrasten_bild(nach, Stil.GOLD)
	if k.zuweis_einrast != Karte.KEINE:
		var nach: Vector2 = spiel.welt_zu_bild(k.mitte(k.zuweis_einrast))
		_pfeil_bild(von, nach, Color(1, 0.95, 0.75), 1.0)
		_einrasten_bild(nach, Color.WHITE)
	elif k.zuweis_zug != Vector2.INF:
		_pfeil_bild(von, _zuweis.get_local_mouse_position(), Color(1, 0.83, 0.3), 0.75)


func _pfeil_bild(von: Vector2, nach: Vector2, farbe: Color, deckung: float) -> void:
	var r := nach - von
	if r.length() < 20.0:
		return
	var n := r.normalized()
	var q := Vector2(-n.y, n.x)
	var anfang := von + n * 16.0
	var spitze := nach - n * 18.0
	var dunkel := Color(0.06, 0.05, 0.08, 0.75 * deckung)
	_zuweis.draw_line(anfang, spitze, dunkel, 9.0)
	_zuweis.draw_line(anfang, spitze, Color(farbe, deckung), 5.0)
	var kopf := PackedVector2Array([nach - n * 4.0, spitze - n * 8.0 + q * 11.0, spitze - n * 8.0 - q * 11.0])
	var kopf_rand := PackedVector2Array([nach + n * 0.0, spitze - n * 11.0 + q * 14.0, spitze - n * 11.0 - q * 14.0])
	_zuweis.draw_colored_polygon(kopf_rand, dunkel)
	_zuweis.draw_colored_polygon(kopf, Color(farbe, deckung))
	# Lichtpunkte, die zum Ziel wandern
	var lang := (spitze - anfang).length()
	var t := fmod(_jetzt() * 90.0, 26.0)
	var d := t
	while d < lang - 6.0:
		_zuweis.draw_circle(anfang + n * d, 2.0, Color(1, 1, 1, 0.8 * deckung))
		d += 26.0


func _einrasten_bild(m: Vector2, farbe: Color) -> void:
	var h := 22.0
	var dunkel := Color(0.06, 0.05, 0.08, 0.7)
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var ecke := m + e * h
		for f: Array in [[dunkel, 6.0], [farbe, 3.0]]:
			_zuweis.draw_line(ecke, ecke - Vector2(e.x * 10.0, 0), f[0], f[1])
			_zuweis.draw_line(ecke, ecke - Vector2(0, e.y * 10.0), f[0], f[1])


## Wurzel über die ganze sichere Fläche legen; ändert sich ihre Größe, rücken die fest gesetzten Inseln an ihre Kante
## (Start/Tempo unten rechts, Glyphen oben rechts). Alles aus _ordne_an rechnet ohnehin mit BREITE/HOEHE.
func _flaeche_anpassen() -> void:
	var fl := SichererRand.einpassen_voll(wurzel, 2.0)
	if fl == Vector2(BREITE, HOEHE):
		return
	var d := fl - Vector2(BREITE, HOEHE)
	BREITE = fl.x
	HOEHE = fl.y
	wurzel.size = fl
	for c: Control in [start, tempo, _zurueck]:
		if c != null:
			c.position += d
	for c: Control in [menue] + _oben_rechts:
		c.position.x += d.x
	for c: Control in [_pause, _wieder]:
		if c != null:
			c.size = fl
