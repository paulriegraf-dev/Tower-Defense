class_name PaulTafel
extends CanvasLayer
## Oberfläche des Anführers Paul – alles im Code gezeichnet (UI-Raster 640×360, doppelt skaliert wie das
## HUD). Teile:
##  Koffer   9.12.: Zu Beginn der Bauphase wirft Paul seinen Aktenkoffer (von seinem Platz [8] in der Bauleiste) auf
##           den Bildschirm: er dreht sich heran, schlägt auf (Ruck, Staub), der Deckel klappt auf, die Akten gleiten
##           heraus und fächern sich auf. Akte = Auftrag in Tinte auf Papier (Seltenheit: Leicht schlicht, Normal
##           blaue Klammer, Schwer Goldklammer und Funkeln, Wahnsinn verkohlter Rand und Glut, zittert). Gewählte Akte:
##           Stempel ANGENOMMEN, fliegt nach oben links; die anderen rutschen zurück, Deckel zu, Koffer fällt weg.
##           [K] holt ihn wieder (gleitet nur herein), [Esc] schließt.
##  Perks    „BEFÖRDERUNG!“ – drei flache Karten, jede zeigt ein Outfit-Teil auf einem Sockel; das gewählte fliegt
##           in die Outfit-Leiste unten links (über den Marken). Dort jederzeit: Maus drüber / Tippen = Name und Wirkung.
##  Gabelung Rang II in einer Richtung: zwei Spezialisierungen zur Wahl, nach der Beförderung, vor dem Koffer
##           (paul_gabel_bild.gd).
##  Bau      Klick auf einen von Pauls Bauten in der Bauphase: seine Tafel (die Bauten wählt [8] über paul_leiste.gd).
##  Stempel  ERLEDIGT / GEWONNEN knallt in die Mitte (Münzregen), VERFEHLT verbrennt.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const KARTE := Vector2(114, 150)   # Akte: 38×50 Bildpunkte, je 3 Raster
const PAPIER := Rect2(15, 21, 87, 114)   # beschreibbares Blatt in der Akte (Raster, von oben links)
const KOFFER_MITTE := Vector2(320, 282)
const KOFFER_PX := 1.5                   # Raster je Bildpunkt (= 3 Bildschirmpixel)
const KOFFER_SCHARNIER := 22             # Bildzeile, an der der Deckel hängt (offen.png: darüber Deckel, darunter Kasten)
const T_FLUG := 0.56                     # Wurf: Koffer fliegt heran (9.12., Paul: gut 30 % langsamer, vorher 0,42)
const T_LAND := 0.78                     # Aufschlag federt aus
const T_AUF := 1.08                      # Deckel ist offen, Akten kommen
const T_ZU := 0.6                        # Schließen: Akten zurück, Deckel zu, Koffer fällt weg
const KOFFER_VERZUG := 1.2               # so lange nach dem Rundenende, bis Paul den Koffer wirft
const PERK_VERZUG := 0.9                 # Pause vor der Beförderung (die Stempelkarte leuchtet erst auf)
const ANSCHLUSS_VERZUG := 0.1            # statt der beiden, wenn es direkt weitergeht: Stempel → Beförderung → Koffer
const WURF_START := Vector2(428, 336)    # Pauls Platz [8] in der Bauleiste
const TINTE := Color("1b1a28")
const PERK_GOLD := Color("ffd66b")
const LEISTE := Vector2(14, 283)    # Mitte des ersten Teils der Outfit-Leiste (über „Paul Stufe … · Marken“)
const LEISTE_SCHRITT := 17.0
const PERK_KARTE := Vector2(120, 178)
const P_FLUG := 0.6                 # Beförderung: Stempelkarte fliegt in die Mitte … (9.12., Paul: ruhiger, vorher 0,35)
const P_DREH := 0.95                # … BEFÖRDERT knallt als Stempel darauf …
const P_KARTEN := 1.75              # … und teilt die drei Outfit-Karten aus
const KARTE_POS := Vector2(4, 293)  # Stempelkarte unten links (über Goldene Munition)
const STEMPEL_SEK := 1.9            # so lange steht ein Stempel (Akte gleitet herein, Stempel knallt, Akte fliegt weg)

var paul: PaulModus
var modus := ""                    # "", "koffer", "perks", "gabel", "bau"
var bau_art := ""
var bau_z := Karte.KEINE           # Feld des Baus, dessen Tafel offen ist
var _t := 0.0                      # Zeit seit dem Öffnen
var _zeit := 0.0
var _wurzel: Control
var _flaeche: Control
var _knoepfe: Array = []           # [Rect2, Callable] – im letzten Bild gezeichnet
var _hover := -1
var _teilchen: Array = []          # [pos, vel, rest, farbe, groesse]
var _stempel: Array = []           # [text, farbe, rest, brennt, stufe, titel, tempo, serie] – die letzten beiden nur aus PaulNachlauf
var _flug: Array = []              # fliegende Karte: [von, rest, stufe_farbe]
var _bau_text := ""                # Ergebnis in der Bau-Tafel (Kapsel, Wette …)
var _kapsel_t := -1.0
var _kapsel_offen := false          # gezogene Kapsel ist schon aufgeplatzt (Funken, Klang einmal)
var _koffer_zu: Texture2D            # PixelLab: Aktenkoffer von oben, zu / offen (leer), Akte (assets/neu/anfuehrer/paul_koffer/)
var _koffer_offen: Texture2D
var _klammer: Array = []             # je Seltenheit nur die Büroklammer (liegt über den Stempeln)
## Mappe je Richtung: die vier Manila-Töne der Akte (hell, mitte, schatten, kante) in der Farbe der Richtung.
## Finanzier behält das Manila. Form kommt dazu: das Emblem der Richtung auf dem Reiter.
const MAPPE_GRUND := [Color("e3d4b6"), Color("d2a866"), Color("b4905c"), Color("a17045")]
const MAPPE_FARBEN := {
	"bau": [Color("8fa858"), Color("6b8441"), Color("566a31"), Color("403d1c")],
	"umbau": [Color("c87743"), Color("a17045"), Color("7b5034"), Color("573626")],
	"kampf": [Color("e8945a"), Color("d0503a"), Color("7b5034"), Color("331c15")],
	"taktik": [Color("70d0da"), Color("74b3bb"), Color("3f7c86"), Color("333e48")],
	"risiko": [Color("b08fb0"), Color("856391"), Color("644170"), Color("4a3150")],
}
var _mappe := {}                    # "richtung:stufe" -> Akte in der Mappenfarbe der Richtung
var _akte: Array = []                # je Seltenheit eine Akte (aus akte.png abgeleitet: Klammer blau/gold, Rand verkohlt)
var _wurf := false                   # diesmal geworfen (Bauphasen-Beginn) oder nur hereingeholt ([K])
var _zu_t := -1.0                    # läuft: Koffer schließt sich und fällt weg
var _ruck := 0.0                     # Aufschlag-Ruck
var _blitz := 0.0
var _stufe_an: Array = []            # angenommene Akte: [Rect2, rest, i, stufe, genommen]
var _kette_t := -1.0                 # Kettenwette – seit dem letzten Einhaken (Animation)
var _gezeigt := -1                   # Marken insgesamt, wie die Stempelkarte sie zeigt (läuft den echten nach)
var _markenflug: Array = []          # [von, rest, ziel_index] – Briefmarke fliegt auf die Karte
var _flug_takt := 0.0
var _perk_verzug := PERK_VERZUG      # Pause vor der laufenden Beförderung
var _karte_voll := 0.0               # Karte gerade voll geworden: Leuchten
var _karte_von := Rect2()            # Beförderung: von hier fliegt die Karte in die Mitte
var _perk_funken := false
var _gezaehlt := 0                  # Beförderung: so viele Stempel sind schon durchgezählt
var _zeichen := {}                  # PixelLab: Kategorie-Symbole (kat_*), Sachpreise (sach_*), Briefmarke (marke)
var _stempel_bild := {}             # Stempel (Tinte weiß, wird gefärbt): erledigt, verfehlt, gewonnen, angenommen, befoerdert, Seltenheit
var _teil_bild := {}                # je Perk ein Gegenstand 32×32 (assets/neu/anfuehrer/paul_teile/<id>.png)
var _teil_flug: Array = []          # [id, von, rest] – gewähltes Teil fliegt in die Leiste
var _leiste: Control                # Klickfläche der Outfit-Leiste (Hover/Tippen zeigt die Wirkung)
var _leiste_hover := -1
var _leiste_fest := -1              # angetippt (Touch): bleibt offen bis zum nächsten Tippen
var _ruhe_stand: Array = []          # in Ruhe: womit zuletzt gezeichnet wurde …
var _ruhe_ab := 0                   # … und ab wann (ms) wieder
var koffer_danach := false        # Bauphase: erst Beförderung und Gabelung, dann kommt der Koffer …
var _koffer_wurf := true           # … geworfen (Beginn der Bauphase) oder nur hereingeholt
var gabel: PaulGabelBild           # Gabelung bei Rang II: Wahl der Spezialisierung
var nachlauf: PaulNachlauf         # nach dem Kampf: Stempel, Münzflug, Beförderung, Koffer der Reihe nach


func _ready() -> void:
	nachlauf = PaulNachlauf.new(self)
	gabel = PaulGabelBild.new(self)
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS   # auch bei Pause, damit die Tafel sich hinter der Übersicht [I] versteckt
	var ordner := "res://assets/neu/anfuehrer/paul_koffer/"
	_koffer_zu = load(ordner + "zu.png") if ResourceLoader.exists(ordner + "zu.png") else null
	_koffer_offen = load(ordner + "offen.png") if ResourceLoader.exists(ordner + "offen.png") else null
	if ResourceLoader.exists(ordner + "akte.png"):
		_akten_bauen((load(ordner + "akte.png") as Texture2D).get_image())
	for r: String in Werte.PAUL_RICHTUNGEN:
		if ResourceLoader.exists(ordner + "zeichen/richtung_%s.png" % r):
			_zeichen["richtung_" + r] = load(ordner + "zeichen/richtung_%s.png" % r)
	for n: String in ["kat_bau", "kat_umbau", "kat_kampf", "kat_taktik", "kat_wirtschaft", "sach_waelle", "sach_fabrik", "sach_stellungen", "sach_leben", "marke"]:
		if ResourceLoader.exists(ordner + "zeichen/%s.png" % n):
			_zeichen[n] = load(ordner + "zeichen/%s.png" % n)
	for n: String in ["erledigt", "verfehlt", "gewonnen", "geschafft", "angenommen", "befoerdert", "leicht", "normal", "schwer", "wahnsinn"]:
		if ResourceLoader.exists(ordner + "stempel/%s.png" % n):
			_stempel_bild[n] = load(ordner + "stempel/%s.png" % n)
	for teil: String in PaulModus.PERKS:
		var pfad := "res://assets/neu/anfuehrer/paul_teile/%s.png" % teil
		if ResourceLoader.exists(pfad):
			_teil_bild[teil] = load(pfad)
	_wurzel = Control.new()
	_wurzel.size = Vector2(640, 360)
	_wurzel.scale = Vector2(2, 2)
	_wurzel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wurzel)
	_flaeche = Control.new()
	_flaeche.size = Vector2(640, 360)
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flaeche.draw.connect(_male)
	_flaeche.gui_input.connect(_eingabe)
	_wurzel.add_child(_flaeche)
	_leiste = Control.new()
	_leiste.position = LEISTE - Vector2(LEISTE_SCHRITT / 2.0, LEISTE_SCHRITT / 2.0)
	_leiste.size = Vector2(LEISTE_SCHRITT, LEISTE_SCHRITT)
	_leiste.mouse_filter = Control.MOUSE_FILTER_STOP
	_leiste.gui_input.connect(_leiste_eingabe)
	_leiste.mouse_exited.connect(func() -> void: _leiste_hover = -1)
	_wurzel.add_child(_leiste)
	SichererRand.einpassen(_wurzel, 2.0)


func offen() -> bool:
	return modus != ""


func _auf(m: String) -> void:
	modus = m
	_t = 0.0
	_hover = -1
	_flaeche.mouse_filter = Control.MOUSE_FILTER_STOP
	Ton.spiele(paul.spiel, "ui-klick", 0.0)


## `wurf`: Paul wirft den Koffer (Beginn der Bauphase) nach `verzug`; sonst gleitet er nur herein.
func koffer_auf(wurf: bool = false, verzug: float = KOFFER_VERZUG) -> void:
	if paul.angebot.is_empty():
		return
	_auf("koffer")
	_wurf = wurf
	_zu_t = -1.0
	if wurf:
		_t = -verzug   # erst kurz durchatmen – der letzte Durchbruch soll noch zu sehen sein
	else:
		Ton.spiele(paul.spiel, "paul_koffer_auf", 0.0, 0.0, "ui-fenster-auf")


## Akte je Seltenheit aus dem einen Bild: Klammer umfärben (Normal blau, Schwer gold), Wahnsinn mit verkohltem Rand.
func _akten_bauen(grund: Image) -> void:
	grund.convert(Image.FORMAT_RGBA8)
	var klammer := [Color("b8c0c6"), Color("8a949f"), Color("6f8491"), Color("4e6571")]
	var faerben := [[], [Color("74b3bb"), Color("3f7c86"), Color("3f7c86"), Color("28153e")],
		[Color("ffd66b"), Color("c9952e"), Color("c9952e"), Color("7a5418")], [Color("e8945a"), Color("d0503a"), Color("7a4a2f"), Color("331c15")]]
	for st in 4:
		var im := grund.duplicate() as Image
		var w := im.get_width()
		var h := im.get_height()
		for y in h:
			for x in w:
				var c := im.get_pixel(x, y)
				if c.a < 0.5:
					continue
				if st > 0 and y < 14 and x > w / 2:   # Klammer oben rechts
					for k in 4:
						if c.is_equal_approx(klammer[k]):
							im.set_pixel(x, y, faerben[st][k])
				if st == 3:   # verkohlt: welliger Brandrand (unten und rechts tiefer), innen Kohle, dann Glutbraun
					var rand := float(mini(mini(x, w - 1 - x), h - 1 - y))
					var tiefe := 1.0 + 2.2 * (0.5 + 0.5 * sin(x * 0.9 + y * 1.3) * sin(x * 0.37 - y * 0.61))
					if x > w * 0.6 and y > h * 0.55:
						tiefe += 1.0
					if y < 10:
						tiefe = 0.0
					if rand < tiefe - 1.0:
						im.set_pixel(x, y, Color(0, 0, 0, 0))
					elif rand < tiefe:
						im.set_pixel(x, y, Color("180610"))
					elif rand < tiefe + 1.0:
						im.set_pixel(x, y, Color("573626"))
		_akte.append(ImageTexture.create_from_image(im))
		# Nur die Klammer: wird nach den Stempeln noch einmal darübergelegt (Stempel liegen auf dem Papier, die Klammer obenauf)
		var kl := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var farben: Array = klammer if st == 0 else faerben[st]
		for y in mini(h, 14):
			for x in range(w / 2, w):
				var c := im.get_pixel(x, y)
				for f: Color in farben:
					if c.a > 0.5 and c.is_equal_approx(f):
						kl.set_pixel(x, y, c)
		_klammer.append(ImageTexture.create_from_image(kl))


## Beförderung: die Stempel der Karte werden einzeln durchgezählt (je Stempel ein Klang), dann knallt BEFÖRDERT.
## So lange dauert das Zählen; alle späteren Zeitpunkte (P_DREH, P_KARTEN) rücken um so viel nach hinten.
func _p_zaehl() -> float:
	return minf(1.8, PaulModus.marken_ziel_fuer(paul.stufe - paul.perk_offen) * 0.12) if _karte_von.size.x > 0.0 else 0.0


func perks_auf(vorlauf: bool = true, verzug: float = PERK_VERZUG) -> void:
	if paul.perk_angebot.is_empty():
		return
	_auf("perks")
	_perk_verzug = verzug
	_t = -verzug if vorlauf else 0.0   # ruhiger Übergang – die volle Stempelkarte leuchtet erst auf
	_karte_von = _karte_rect()
	_perk_funken = false
	_gezaehlt = 0


func bau_auf(art: String, z: Vector2i = Karte.KEINE) -> void:
	bau_art = art
	bau_z = z
	_bau_text = ""
	_kapsel_t = -1.0
	_kapsel_offen = false
	_auf("bau")


## Einen Moment der Bauphase öffnen ("perks", "gabel", "koffer"); die folgenden schließen in zu() an.
## `anschluss`: ohne die Pause davor (nach den Stempeln), `wurf`: Paul wirft den Koffer.
func moment(art: String, anschluss: bool = false, wurf: bool = true) -> void:
	koffer_danach = art != "koffer" and not paul.angebot.is_empty()
	_koffer_wurf = wurf
	match art:
		"perks":
			perks_auf(wurf, ANSCHLUSS_VERZUG if anschluss else PERK_VERZUG)
		"gabel":
			_gabel_auf(paul.gabel_faellig())
		"koffer":
			koffer_auf(wurf, ANSCHLUSS_VERZUG if anschluss else KOFFER_VERZUG)


func _gabel_auf(r: String) -> void:
	_auf("gabel")
	_t = -ANSCHLUSS_VERZUG
	gabel.auf(r)


## Hinweis im Koffer: die vertagte Gabelung jetzt wählen, danach kommt der Koffer wieder.
func gabel_aus_koffer() -> void:
	koffer_danach = true
	_koffer_wurf = false
	_gabel_auf(str(paul.gabel_offen[0]))


## „Später wählen“: kommt nicht mehr von selbst, der Koffer erinnert daran.
func gabel_vertagen() -> void:
	if gabel.wahl >= 0:
		return
	if not paul.gabel_spaeter.has(gabel.r):
		paul.gabel_spaeter.append(gabel.r)
	zu()


## Tafel schließen und den nächsten Moment öffnen: Beförderung → Gabelung → Koffer. Die Gabelung geht nur durch Wahl
## oder Vertagen zu. `weiter` = false (die Welle beginnt): nichts kommt nach.
func zu(weiter: bool = true) -> void:
	var war := modus
	if weiter and war == "gabel" and paul.gabel_faellig() == gabel.r:
		return
	if war != "":
		TafelKlick.zu()
	modus = ""
	_zu_t = -1.0
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not weiter:
		koffer_danach = false
	elif war in ["perks", "gabel"]:
		if paul.gabel_faellig() != "":
			_gabel_auf(paul.gabel_faellig())
		elif koffer_danach:
			koffer_danach = false
			koffer_auf(_koffer_wurf, ANSCHLUSS_VERZUG)


## Koffer schließt sich sichtbar (Akten zurück, Deckel zu, fällt weg), dann zu(); danach ggf. die Beförderung.
func _koffer_schliessen() -> void:
	if _zu_t >= 0.0:
		return
	_zu_t = 0.0
	_hover = -1
	Ton.spiele(paul.spiel, "paul_klammer", -4.0, 0.0, "ui-fenster-zu")


## ERLEDIGT / VERFEHLT / GEWONNEN: Die Akte gleitet aus der Auftragsliste in die Mitte, der Stempel knallt darauf;
## danach fliegt sie zurück (erledigt, gewonnen) oder verkohlt und fällt (verfehlt). `stufe` wählt die Akte,
## `titel` steht oben auf dem Blatt.
func stempel(text: String, farbe: Color, brennt: bool = false, stufe: int = 0, titel: String = "") -> void:
	if nachlauf.laeuft():
		nachlauf.stempel([text, farbe, brennt, stufe, titel])   # kommt in der Reihe nach dem Kampf
		return
	var warte := 0.0   # mehrere Stempel auf einmal (Kettenwette, Strang): nacheinander
	for alt: Array in _stempel:
		warte = maxf(warte, float(alt[2]) - 1.9 + 0.8)
	_stempel.append([text, farbe, 1.9 + warte, brennt, clampi(stufe, 0, 3), titel])


## PaulNachlauf: einen Stempel aus der Reihe jetzt zeigen (die Reihe sorgt für den Abstand), `tempo` > 1 = schneller,
## `serie` = der wievielte erledigte Auftrag der Runde (0 = keiner: verfehlt, Kettenwette …).
func stempel_jetzt(args: Array, tempo: float = 1.0, serie: int = 0) -> void:
	_stempel.append([args[0], args[1], STEMPEL_SEK, args[2], clampi(int(args[3]), 0, 3), args[4], tempo, serie])


func stempel_laufen() -> bool:
	return not _stempel.is_empty()


func stempel_leeren() -> void:
	_stempel.clear()


## Die Abrechnungskarte macht den Stempeln Platz.
func abrechnung_weg() -> void:
	var e: Variant = paul.spiel.get("_einblendung")
	if e is Einblendung:
		(e as Einblendung).karte_weg()


## Klick oder Leertaste überspringt die laufende Stufe der Reihe nach dem Kampf – und startet keine Welle.
func _input(event: InputEvent) -> void:
	if not nachlauf.laeuft() or not visible or get_tree().paused:
		return
	var los := false
	if event is InputEventKey:
		var k := event as InputEventKey
		los = k.pressed and not k.echo and k.keycode == KEY_SPACE
	elif event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_LEFT:
			los = TafelKlick.beim_loslassen(event) != null
			get_viewport().set_input_as_handled()
	if los:
		nachlauf.ueberspringen()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	visible = not (paul != null and paul.spiel != null and paul.spiel.verdeckt())   # Übersicht/Einstellungen lägen sonst unter Pauls Tafel (9.12.: auch die Einstellungen)
	if get_tree().paused:
		return
	delta *= Werte.SPIELTEMPO / maxf(Engine.time_scale, 0.01)   # in echter Zeit – bei Tempo ×3 lief alles dreimal so schnell
	_t += delta
	_zeit += delta
	nachlauf.takt(delta)
	for p: Array in _teilchen:
		p[0] += p[1] * delta
		p[1].y += 140.0 * delta
		p[2] -= delta
	_teilchen = _teilchen.filter(func(p: Array) -> bool: return float(p[2]) > 0.0)
	for s: Array in _stempel:
		var sd := delta * (float(s[6]) if s.size() > 6 else 1.0)   # Reihe nach dem Kampf: viele Stempel laufen schneller
		s[2] = float(s[2]) - sd
		var alt := 1.9 - float(s[2])
		if alt - sd < 0.28 and alt >= 0.28:   # Aufschlag
			_ruck = 0.5
			var serie := int(s[7]) if s.size() > 7 else 0
			Ton.spiele(paul.spiel, "paul_stempel", 0.0, 0.0, "hit-thud", 0.0, PaulNachlauf.halbton(serie) if serie > 0 else 0.0)
			if PaulNachlauf.glocke(serie):
				Ton.spiele(paul.spiel, "paul_serie", 0.0, 0.0, "", 0.0, PaulNachlauf.halbton(serie))
			if not bool(s[3]):
				for i in 30:
					_teilchen.append([Vector2(320 + randf_range(-60, 60), 120 + randf_range(-10, 10)), Vector2(randf_range(-40, 40), randf_range(-70, 0)),
						randf_range(0.6, 1.2), Color("ffd66b") if randf() < 0.6 else Color("c9952e"), 2.0])
		if bool(s[3]) and alt > 0.9 and randf() < 0.8:   # verkohlt
			_teilchen.append([Vector2(320 + randf_range(-55, 55), 190 + randf_range(-10, 10)), Vector2(randf_range(-10, 10), randf_range(-60, -25)),
				randf_range(0.3, 0.8), [Color("e8945a"), Color("d0503a"), Color("f0c040")][randi() % 3], 2.0])
	_stempel = _stempel.filter(func(s: Array) -> bool: return float(s[2]) > 0.0)
	for f: Array in _flug:
		f[1] = float(f[1]) - delta
	_flug = _flug.filter(func(f: Array) -> bool: return float(f[1]) > 0.0)
	for f: Array in _teil_flug:
		f[2] = float(f[2]) - delta
	_teil_flug = _teil_flug.filter(func(f: Array) -> bool: return float(f[2]) > 0.0)
	var n := _getragen().size()
	_leiste.visible = n > 0
	_leiste.size = Vector2(maxf(1.0, n) * LEISTE_SCHRITT, LEISTE_SCHRITT)
	if _kapsel_t >= 0.0:
		_kapsel_t += delta
	for a: Array in _stufe_an:
		a[1] = float(a[1]) - delta
		if float(a[1]) < 0.12 and not bool(a[4]):
			a[4] = true
			_annehmen(int(a[2]), a[0], int(a[3]))
	_stufe_an = _stufe_an.filter(func(a: Array) -> bool: return float(a[1]) > 0.0)
	_marken_takt(delta)
	if _kette_t >= 0.0:
		_kette_t += delta
	_ruck = maxf(0.0, _ruck - delta * 3.0)
	_blitz = maxf(0.0, _blitz - delta * 5.0)
	if modus == "koffer":
		_koffer_takt(delta)
	elif modus == "gabel":
		gabel.takt(delta)
	# Wahnsinn glüht, Schwer funkelt
	if modus == "koffer" and _t > T_AUF + 0.3 and _zu_t < 0.0:
		for i in paul.angebot.size():
			var st := int(Auftraege.eintrag(str(paul.angebot[i]["id"]))["stufe"])
			var r := _karten_rect(i)
			if st == 3 and randf() < 0.5:
				_teilchen.append([Vector2(randf_range(r.position.x, r.end.x), r.end.y - 4), Vector2(randf_range(-6, 6), randf_range(-45, -25)),
					randf_range(0.4, 0.9), [Color("e8945a"), Color("ff8a7a"), Color("ffd66b")][randi() % 3], 2.0])
			elif st == 2 and randf() < 0.25:
				_teilchen.append([r.position + Vector2(randf() * r.size.x, randf() * r.size.y), Vector2(0, -10), 0.35, Color("fff2b0"), 1.0])
	_neu_zeichnen()


## In Ruhe (nur Stempelkarte und Outfit-Leiste, nichts bewegt sich) reicht es zehnmal je Sekunde, sonst jedes Bild.
func _neu_zeichnen() -> void:
	var bewegt := modus != "" or _karte_voll > 0.0 or not (_stempel.is_empty() and _flug.is_empty() and _teil_flug.is_empty()
		and _markenflug.is_empty() and _teilchen.is_empty() and _stufe_an.is_empty())
	var stand := [bewegt, _leiste_hover, _leiste_fest, _gezeigt, paul.spiel.phase if paul != null and paul.spiel != null else 0]
	if bewegt or stand != _ruhe_stand or Time.get_ticks_msec() >= _ruhe_ab:
		_ruhe_stand = stand
		_ruhe_ab = Time.get_ticks_msec() + 100
		_flaeche.queue_redraw()


# ------------------------------------------------------------------ Zeichnen

func _male() -> void:
	_knoepfe.clear()
	var ci := _flaeche
	if modus != "" and modus != "bau":   # die Bau-Tafel ist klein und verdunkelt das Spielfeld nicht
		var dunkel := clampf(_t * 2.0, 0.0, 0.55)
		if _zu_t >= 0.0:
			dunkel *= clampf(1.0 - _zu_t / T_ZU, 0.0, 1.0)
		ci.draw_rect(Bildflaeche.ganz(ci), Color(0.03, 0.02, 0.06, dunkel))
	match modus:
		"koffer":
			_male_koffer(ci)
		"perks":
			_male_perks(ci)
		"gabel":
			gabel.male(ci, _t)
		"bau":
			_male_bau(ci)
	_male_marken(ci)
	_male_leiste(ci)
	_male_markenflug(ci)
	for f: Array in _flug:   # angenommene Akte fliegt klein nach oben links zur Auftragsliste
		var k := 1.0 - float(f[1]) / 0.6
		var p: Vector2 = (f[0] as Vector2).lerp(Vector2(60, 70), ease(k, 0.4))
		var g := KARTE * lerpf(1.0, 0.2, k)
		var st := int(f[2])
		if st < _akte.size():
			ci.draw_texture_rect(_akte[st], Rect2(p - g / 2.0, g), false, Color(1, 1, 1, 1.0 - k * 0.6))
	for p: Array in _teilchen:
		ci.draw_rect(Rect2(p[0], Vector2(p[4], p[4])), Color(p[3], clampf(float(p[2]) * 2.0, 0.0, 1.0)))
	for s: Array in _stempel:
		_male_stempel(ci, s)


## Zeitlauf des Koffers: Geräusche und Staub an den Übergängen, Schließen.
func _koffer_takt(delta: float) -> void:
	var vor := _t - delta
	if _wurf and vor < 0.0 and _t >= 0.0:
		Ton.spiele(paul.spiel, "paul_akten", -4.0, 0.0, "ui-fenster-auf")   # Paul holt aus
	if _wurf and vor < T_FLUG and _t >= T_FLUG:   # Aufschlag
		_ruck = 1.0
		_blitz = 0.6
		Ton.spiele(paul.spiel, "paul_koffer_landet", 0.0, 0.0, "hit-thud")
		for i in 26:
			var seite := -1.0 if i % 2 == 0 else 1.0
			_teilchen.append([KOFFER_MITTE + Vector2(seite * randf_range(20, 50), 30), Vector2(seite * randf_range(30, 90), randf_range(-50, -10)),
				randf_range(0.3, 0.7), [Color("b4905c"), Color("7a4a2f"), Color("d2a866")][randi() % 3], 2.0])
	if _wurf and vor < T_LAND and _t >= T_LAND:
		Ton.spiele(paul.spiel, "paul_koffer_auf", -2.0, 0.0, "ui-dialog-pop")
	if vor < T_AUF - 0.15 and _t >= T_AUF - 0.15:
		Ton.spiele(paul.spiel, "paul_akten", -3.0, 0.0, "ui-dialog-pop")
	if _zu_t >= 0.0:
		_zu_t += delta
		if _zu_t >= T_ZU:
			zu()
			if paul.perk_offen > 0 and not paul.perk_angebot.is_empty():
				perks_auf()


## Lage des Koffers: Wurf (dreht sich aus Pauls Platz heran, wird groß, federt) oder Hereingleiten; beim Schließen
## fällt er nach unten weg. Gibt [Mitte, Drehung, Größe] zurück.
func _koffer_lage() -> Array:
	var m := KOFFER_MITTE
	var dreh := 0.0
	var g := 1.0
	if _t < T_FLUG:
		var k := _t / T_FLUG
		if _wurf:
			m = WURF_START.lerp(KOFFER_MITTE, ease(k, 0.6)) + Vector2(0, -sin(k * PI) * 110.0)
			dreh = (1.0 - k) * TAU * 1.25
			g = lerpf(0.25, 1.35, ease(k, 2.2))
		else:
			m = Vector2(320, 420).lerp(KOFFER_MITTE, _aus_ruck(clampf(k * 1.4, 0.0, 1.0)))
	elif _t < T_LAND and _wurf:
		var k := (_t - T_FLUG) / (T_LAND - T_FLUG)
		g = lerpf(1.35, 1.0, _aus_ruck(k))
	if _zu_t >= 0.0:
		var k := clampf((_zu_t - 0.25) / 0.25, 0.0, 1.0)
		m.y += k * k * 160.0
	m += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 4.0 * _ruck
	return [m, dreh, g]


## Wie weit der Deckel offen ist (0 zu, 1 offen).
func _deckel() -> float:
	var k := clampf((_t - T_LAND) / (T_AUF - T_LAND), 0.0, 1.0) if _wurf else clampf((_t - T_FLUG * 0.7) / 0.2, 0.0, 1.0)
	if _zu_t >= 0.0:
		k = minf(k, 1.0 - clampf((_zu_t - 0.1) / 0.15, 0.0, 1.0))
	return ease(k, 0.5)


## Koffer von oben. Aufklappen ohne Zwischenbilder: der geschlossene Deckel wird zum Scharnier hin flacher, dann wächst
## der offene Deckel darüber hoch; darunter liegt der leere Kasten.
func _male_koffer_bild(ci: Control) -> void:
	if _koffer_zu == null or _koffer_offen == null:
		return
	var lage := _koffer_lage()
	var m: Vector2 = lage[0]
	var g := float(lage[2]) * KOFFER_PX
	var gr := _koffer_offen.get_size()
	var oben := m - gr * g / 2.0
	ci.draw_set_transform_matrix(Stil.ebene * Transform2D(float(lage[1]), m) * Transform2D(0.0, -m))
	ci.draw_rect(Rect2(m + Vector2(-gr.x * g * 0.45, gr.y * g * 0.46), Vector2(gr.x * g * 0.9, 5)), Color(0, 0, 0, 0.35))   # Schatten
	var d := _deckel()
	var s := float(KOFFER_SCHARNIER)
	var scharnier_y := oben.y + s * g
	if d > 0.0:
		ci.draw_texture_rect_region(_koffer_offen, Rect2(Vector2(oben.x, scharnier_y), Vector2(gr.x, gr.y - s) * g), Rect2(0, s, gr.x, gr.y - s))
	if d < 0.5:
		var hz := (gr.y - s) * g * (1.0 - d * 2.0)
		ci.draw_texture_rect_region(_koffer_zu, Rect2(Vector2(oben.x, scharnier_y), Vector2(gr.x * g, hz)), Rect2(0, s, gr.x, gr.y - s))
	else:
		var ho := s * g * (d - 0.5) * 2.0
		ci.draw_texture_rect_region(_koffer_offen, Rect2(Vector2(oben.x, scharnier_y - ho), Vector2(gr.x * g, ho)), Rect2(0, 0, gr.x, s))
	ci.draw_set_transform_matrix(Stil.ebene)


func _male_koffer(ci: Control) -> void:
	if _t < 0.0:
		return   # Paul holt noch aus
	_male_koffer_bild(ci)
	if _blitz > 0.0:
		ci.draw_rect(Bildflaeche.ganz(ci), Color(1, 0.95, 0.85, _blitz * 0.35))
	if _t < T_AUF - 0.1 or _zu_t >= 0.0:
		for i in paul.angebot.size():
			_male_karte(ci, i)   # rutschen beim Schließen zurück
		return
	var a := clampf((_t - T_AUF) / 0.25, 0.0, 1.0)
	Stil.titel(ci, Vector2(320 - Stil.titel_breite(tr("PAULS KOFFER"), Stil.GROSS) / 2.0, 58), tr("PAULS KOFFER"), Stil.GROSS, Color(PERK_GOLD, a))
	var n := paul.wahl_offen()
	var unter := tr("Nimm %d Auftrag – er gilt nur für diese Runde. Reichtum lockt seltene.") % n if n == 1 else tr("Nimm %d Aufträge – sie gelten nur für diese Runde. Reichtum lockt seltene.") % n
	if n <= 0:
		unter = tr("Kette verlängern: Neu mischen gibt ein Glied mehr – oder die Kette abschließen.")
	Stil.schreibe_mittig(ci, Vector2(320, 70), unter, Stil.KLEIN, Color(Stil.HOLO_TEXT, a))
	var rz := paul.rang_zeile()   # Rangleiste: Richtungen, Ränge, Mischrichtung
	if rz != "":
		var pz: Array = Stil.passend(rz, 520.0, Stil.KLEIN, Stil.KLEIN)
		Stil.schreibe_mittig(ci, Vector2(320, 80), str(pz[1]), Stil.KLEIN, Color(PERK_GOLD, a * 0.9))
	_male_koffer_info(ci, a)
	if not paul.gabel_offen.is_empty():
		gabel.male_hinweis(ci, Rect2(Vector2(112, 298), Vector2(156, 26)))
	for i in paul.angebot.size():
		_male_karte(ci, i)
	_male_angenommen(ci)
	var preis := paul.misch_preis()
	_misch_knopf(ci, Rect2(Vector2(404, 298), Vector2(108, 18)), preis, func() -> void: _mische(-1))
	if n <= 0:   # Kettenwette + Mischmeister: Kette fertig
		_knopf(ci, Rect2(Vector2(404, 320), Vector2(108, 15)), tr("Kette abschließen"), func() -> void:
			paul.kette_schliessen()
			_koffer_schliessen(), Stil.LEUCHT)
	if int(paul.perks.get("steuertrick", 0)) >= 3:   # Sonnenbrille III: Seltenheit oder Kategorie der ersten Akte wählen
		for st in 4:
			var stn := st
			_knopf(ci, Rect2(Vector2(520, 262 + st * 14), Vector2(64, 12)), tr(str(Auftraege.STUFEN[st]["name"])), func() -> void: _mische(stn), [Color("9be37b"), Color("7fe0ff"), Color("ffd34d"), Color("ff8a7a")][st])
		var kats: Array = Auftraege.KATEGORIEN.keys()
		for j in kats.size():
			var kat: String = kats[j]
			_knopf_passend(ci, Rect2(Vector2(588, 262 + j * 14), Vector2(48, 12)), tr(str(Auftraege.KATEGORIEN[kat]["kurz"])), func() -> void: _mische(-1, kat), Stil.HOLO_TEXT)
	if not paul.vorschau.is_empty():   # Sonnenbrille: was das nächste Mischen bringt
		var namen: Array = paul.vorschau.map(func(l: Dictionary) -> String: return tr(str(Auftraege.eintrag(str(l["id"])).get("name", ""))))
		Stil.schreibe(ci, Vector2(404, 340), tr("Sonnenbrille – danach: %s") % ", ".join(PackedStringArray(namen)), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.8 * a))


func _mische(nur_stufe: int, nur_kat: String = "") -> void:
	var t := paul.neu_mischen(nur_stufe, nur_kat)
	if t != "":
		paul.spiel.melde(t, 2.5)
	else:
		_t = T_AUF - 0.15   # Akten gleiten neu heraus
		_ruck = 0.4
		Ton.spiele(paul.spiel, "paul_akten", 0.0, 0.0, "ui-dialog-pop")


func _male_angenommen(ci: Control) -> void:
	for st: Array in _stufe_an:   # ANGENOMMEN knallt auf die Akte
		if bool(st[4]):
			continue
		var r: Rect2 = st[0]
		var k := clampf((0.45 - float(st[1])) / 0.12, 0.0, 1.0)
		_abdruck(ci, "angenommen", r.get_center() + Vector2(0, -6), -0.2, 2.0, Color("c8322e", k), lerpf(1.8, 1.0, k), tr("ANGENOMMEN"))


## Vorgabe Paul: „extra Animation, wie die Akten sich aneinanderreihen“ – Kettenwette als Reihe kleiner Akten unter der
## Überschrift – genommene liegen da, freie Plätze sind gestrichelt, Kettenglieder verbinden sie. Wird eine Akte genommen,
## fällt sie in ihren Platz, die Klammer schnappt zu und die Quote springt mit einem Stempel auf den neuen Wert.
func _male_kette(ci: Control, a: float, liste: Array) -> void:
	var genommen: Array = liste.filter(func(l: Dictionary) -> bool: return not l.has("strang"))
	var glieder := genommen.size() + paul.wahl_offen()
	if glieder <= 0:
		return
	var b := 20.0
	var h := 26.0
	var luecke := 14.0
	var breite := glieder * b + (glieder - 1) * luecke
	var mitte_x := 190.0
	var x0 := roundf(mitte_x - breite / 2.0)
	var y := 262.0
	Stil.titel(ci, Vector2(mitte_x - Stil.titel_breite(tr("KETTENWETTE"), Stil.NORMAL) / 2.0, y - 8.0), tr("KETTENWETTE"), Stil.NORMAL, Color(PERK_GOLD, a))
	var neu := genommen.size() - 1 if _kette_t >= 0.0 and _kette_t < 0.6 else -1
	for i in glieder:
		var r := Rect2(Vector2(x0 + i * (b + luecke), y), Vector2(b, h))
		if i < genommen.size():
			var st := int(Auftraege.eintrag(str(genommen[i]["id"])).get("stufe", 0))
			var rr := r
			if i == neu:   # fällt von oben in den Platz und federt
				var k := clampf(_kette_t / 0.25, 0.0, 1.0)
				rr.position.y -= (1.0 - _aus_ruck(k)) * 60.0
				rr = rr.grow((1.0 - k) * 8.0)
			ci.draw_rect(rr.grow(1.0), Color(0, 0, 0, 0.35 * a))
			if st < _akte.size():
				ci.draw_texture_rect(_akte[st], rr, false, Color(1, 1, 1, a))
		else:   # freier Platz, gestrichelt
			var c := Color(PERK_GOLD, (0.35 + 0.2 * sin(_zeit * 4.0 + i)) * a)
			for j in int(b / 4.0):
				ci.draw_rect(Rect2(r.position + Vector2(j * 4.0, 0), Vector2(2, 1)), c)
				ci.draw_rect(Rect2(r.position + Vector2(j * 4.0, h - 1.0), Vector2(2, 1)), c)
			for j in int(h / 4.0):
				ci.draw_rect(Rect2(r.position + Vector2(0, j * 4.0), Vector2(1, 2)), c)
				ci.draw_rect(Rect2(r.position + Vector2(b - 1.0, j * 4.0), Vector2(1, 2)), c)
			Stil.schreibe_mittig(ci, r.get_center(), "?", Stil.NORMAL, c)
		if i < glieder - 1:   # zwei Kettenglieder zum nächsten Platz
			var fest := i + 1 < genommen.size() and not (i + 1 == neu and _kette_t < 0.25)
			var c := Color(PERK_GOLD, a) if fest else Color(PERK_GOLD, 0.3 * a)
			var mx := r.end.x + luecke / 2.0
			var zittern := sin(_kette_t * 90.0) * 1.5 if i + 1 == neu and _kette_t >= 0.25 and _kette_t < 0.45 else 0.0
			ci.draw_arc(Vector2(mx - 3.0, y + h / 2.0 + zittern), 3.5, 0.0, TAU, 12, c, 1.5)
			ci.draw_arc(Vector2(mx + 3.0, y + h / 2.0 - zittern), 3.5, 0.0, TAU, 12, c, 1.5)
			if i + 1 == neu and _kette_t >= 0.25 and _kette_t < 0.5:   # Funken beim Einhaken
				ci.draw_circle(Vector2(mx, y + h / 2.0), 6.0 * (0.5 - _kette_t) / 0.25, Color(1, 0.95, 0.7, 0.6))
	# Quote: springt beim Einhaken auf den neuen Wert
	var f := Auftraege.kette_faktor(glieder)
	var gr := 1.0
	if _kette_t >= 0.25 and _kette_t < 0.6:
		gr = lerpf(1.7, 1.0, (_kette_t - 0.25) / 0.35)
	var qt := "×" + Sprache.komma(String.num(f, 1))
	var qm := Vector2(x0 + breite + 24.0, y + h / 2.0 - 4.0)
	Stil.ebene = Transform2D(0.0, Vector2(gr, gr), 0.0, qm)
	ci.draw_set_transform_matrix(Stil.ebene)
	Stil.titel(ci, Vector2(-Stil.titel_breite(qt, Stil.GROSS) / 2.0, 3.0), qt, Stil.GROSS, Color(PERK_GOLD, a))
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)
	Stil.schreibe_mittig(ci, qm + Vector2(0, 16), tr("wenn alle %d klappen") % glieder, Stil.KLEIN, Color(Stil.HOLO_TEXT, a))


## Zeile unter der Überschrift: laufende Kettenwette (Faktor für alle Akten, die es dann sind) und ein Strang-
## Kapitel, das ohne Wahl beiliegt.
func _male_koffer_info(ci: Control, a: float) -> void:
	var teile: Array = []
	var liste: Array = (paul.spiel.auftrag as Dictionary).get("liste", [])
	if bool((paul.spiel.auftrag as Dictionary).get("kette", false)):
		_male_kette(ci, a, liste)
		return
	for l: Dictionary in liste:
		if l.has("strang") and str(l.get("fertig", "")) == "":
			var st: Dictionary = Auftraege.STRAENGE.get(str(l["strang"]), {})
			if not st.is_empty():
				teile.append(tr("Strang %s %d/%d liegt bei: %s") % [tr(str(st["name"])), int(l["kapitel"]) + 1, (st["kapitel"] as Array).size(), tr(str(Auftraege.eintrag(str(l["id"]))["name"]))])
	if teile.is_empty():
		return
	Stil.schreibe_mittig(ci, Vector2(320, 81), "  ·  ".join(PackedStringArray(teile)), Stil.KLEIN, Color(PERK_GOLD, a))


## Strang-Band oben über die Akte (über dem Reiter): Name und Kapitel.
func _male_strang_band(ci: Control, r: Rect2, lauf: Dictionary) -> void:
	var st: Dictionary = Auftraege.STRAENGE.get(str(lauf["strang"]), {})
	if st.is_empty():
		return
	var b := Rect2(r.position + Vector2(-3, 8), Vector2(r.size.x + 6, 11))
	ci.draw_rect(b.grow(1), Color("150520"))
	ci.draw_rect(b, Color("644170"))
	ci.draw_rect(Rect2(b.position, Vector2(b.size.x, 1)), Color("b08fb0"))
	var t := tr("STRANG %s · %d/%d") % [tr(str(st["name"])).to_upper(), int(lauf.get("kapitel", 0)) + 1, (st["kapitel"] as Array).size()]
	Stil.schreibe_mittig(ci, b.get_center(), t, Stil.KLEIN, PERK_GOLD)


func _stufe_farbe(i: int) -> Color:
	var st := int(Auftraege.eintrag(str(paul.angebot[i]["id"]))["stufe"])
	return [Color("6f8491"), Color("3f7c86"), Color("c9952e"), Color("c8322e")][st]


## Akte der Seltenheit `st` in der Mappenfarbe der Richtung `ri` (leer oder Finanzier: Manila). Wird einmal je
## Richtung und Seltenheit umgefärbt und gemerkt; Klammer, Papier und Brandrand bleiben.
func _mappe_bild(ri: String, st: int) -> Texture2D:
	if not MAPPE_FARBEN.has(ri):
		return _akte[st]
	var schluessel := "%s:%d" % [ri, st]
	if not _mappe.has(schluessel):
		var im := (_akte[st] as Texture2D).get_image()
		var ziel: Array = MAPPE_FARBEN[ri]
		for y in im.get_height():
			for x in im.get_width():
				var c := im.get_pixel(x, y)
				for k in 4:
					if c.a > 0.5 and c.is_equal_approx(MAPPE_GRUND[k]):
						im.set_pixel(x, y, ziel[k])
		_mappe[schluessel] = ImageTexture.create_from_image(im)
	return _mappe[schluessel]


## Akte i: gleitet aus dem Koffer und fächert sich auf; beim Schließen rutscht sie zurück hinein.
func _karten_rect(i: int) -> Rect2:
	var n := paul.angebot.size()
	var abstand := KARTE.x + 16.0
	var ziel := Vector2(320 + (i - (n - 1) / 2.0) * abstand, 164 + absf(i - (n - 1) / 2.0) * 8.0)
	var k := _karten_k(i)
	var start := KOFFER_MITTE + Vector2(0, 6)
	var p := start.lerp(ziel, _aus_ruck(k))
	var g := KARTE * lerpf(0.3, 1.0, ease(k, 0.5))
	if i == _hover:
		p.y -= 6.0
	return Rect2(p - g / 2.0, g)


func _karten_k(i: int) -> float:
	var k := clampf((_t - (T_AUF - 0.1) - i * 0.07) / 0.3, 0.0, 1.0)
	if _zu_t >= 0.0:
		k = minf(k, 1.0 - clampf(_zu_t / 0.18, 0.0, 1.0))
	return k


func _aus_ruck(x: float) -> float:   # easeOutBack
	var c := 1.6
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3) + c * pow(x - 1.0, 2)


## Akte eines Auftrags: Papier mit Tinte. Oben ein Foto-Feld mit dem Kategorie-Zeichen, daneben Seltenheit als
## Stempelrahmen und die Kategorie; Titel, Text, Lohn unten. „Deal mit Haken“ = roter Siegelstempel.
func _male_karte(ci: Control, i: int) -> void:
	var lauf: Dictionary = paul.angebot[i]
	var a := Auftraege.eintrag(str(lauf["id"]))
	var st := int(a["stufe"])
	var farbe := _stufe_farbe(i)
	if _karten_k(i) <= 0.0:
		return   # liegt noch im Koffer
	var r := _karten_rect(i)
	var hover := i == _hover
	if st == 3 and _zu_t < 0.0 and _t > T_AUF + 0.3:   # Wahnsinn zittert
		r.position += Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
	ci.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.35))   # Schatten
	var ri := PaulModus.richtung(a) if Werte.PAUL_RICHTUNGEN_AN and not paul.richtung_zahl.is_empty() else ""
	if st < _akte.size():
		ci.draw_texture_rect(_mappe_bild(ri, st), r, false)
	if lauf.has("strang") and r.size.x >= KARTE.x * 0.95:
		_male_strang_band(ci, r, lauf)
	if hover:
		ci.draw_rect(r.grow(2), Color(PERK_GOLD, 0.8), false, 1.0)
	if r.size.x < KARTE.x * 0.95 or _zu_t >= 0.0:
		return
	var p := Rect2(r.position + PAPIER.position, PAPIER.size)
	# Kopf: Foto-Feld mit dem Kategorie-Bild, daneben die Seltenheit als Stempel, darunter die Kategorie
	var kat := Auftraege.kategorie(a)
	var kf := Rect2(p.position + Vector2(1, 1), Vector2(26, 26))
	ci.draw_rect(kf, Color("8a949f"))
	ci.draw_rect(kf.grow(-1), Color("b8c0c6"))
	if _zeichen.has("kat_" + kat):
		Stil.bild(ci, _zeichen["kat_" + kat], kf.get_center(), 2)
	else:
		Stil.symbol(ci, str(Auftraege.KATEGORIEN[kat]["symbol"]), kf.get_center(), 1.5, TINTE)
	var sx := kf.end.x + 3.0
	var kn := tr(str(Auftraege.KATEGORIEN[kat]["kurz"]))
	Stil.schreibe(ci, Vector2(sx, p.position.y + 8), kn, Stil.KLEIN, Color("4e6571"))
	var seltenheit: String = ["leicht", "normal", "schwer", "wahnsinn"][st]
	var sg: Vector2 = (_stempel_bild[seltenheit] as Texture2D).get_size() * 2.0 / Stil.skala() if _stempel_bild.has(seltenheit) else Vector2(45, 16)
	_abdruck(ci, seltenheit, Vector2(sx + sg.x / 2.0 - 2.0, p.position.y + 27), -0.03, 2.0, farbe, 1.0, tr(str(Auftraege.STUFEN[st]["name"])))
	if st < _klammer.size():
		ci.draw_texture_rect(_klammer[st], r, false)   # die Klammer liegt über dem Seltenheits-Stempel
	var y := p.position.y + 42
	Stil.titel(ci, Vector2(p.position.x + 2, y), tr(str(a["name"])), Stil.NORMAL, TINTE)
	var zweite := a.has("sach") or a.has("strafe_leben") or a.has("strafe_anteil")   # dann ist der Lohn-Abschnitt höher (_male_lohn)
	Stil.absatz_passend(ci, Vector2(p.position.x + 2, y + 8), Auftraege.text(lauf), p.size.x - 4, p.end.y - (37.0 if zweite else 25.0) - y - 8.0, Stil.KLEIN, Color("333e48"), Stil.KLEIN - 2)
	_male_lohn(ci, p, a, lauf, st)
	if ri != "" and _zeichen.has("richtung_" + ri):   # Richtung der Akte: Emblem auf dem Reiter oben links
		Stil.bild(ci, _zeichen["richtung_" + ri], r.position + Vector2(21, 8), 4)
	if lauf.has("risiko"):   # Wahnsinn mit Risiko: roter Stempel, Lohn erst nach der nächsten Runde
		_abdruck(ci, "risiko", Vector2(p.end.x - 30, p.end.y - 42), -0.12, 1.0, Color("c8322e"), 1.0,
			tr("Risiko: %s") % tr(str(Auftraege.RISIKO_NAMEN.get(str(lauf["risiko"]), ""))))
	if paul.nehmen_grund(i) != "":   # Kleinunternehmer: diese Akte geht gerade nicht
		ci.draw_rect(r, Color(0.05, 0.03, 0.1, 0.55))
	_knoepfe.append([r, func() -> void: _nehmen(i, r, st)])
	var spez := paul.spez_auf(lauf, a)
	if not spez.is_empty():   # passt zur Spezialisierung: ihr Zeichen unten auf der Mappe
		gabel.male_marke(ci, Vector2(r.get_center().x, r.end.y - 6.0), spez, lauf, r.size.x - 20.0)
	if int(paul.perks.get("steuertrick", 0)) >= 2 and _zu_t < 0.0:   # Durchblick II: festhalten
		var fest := paul.fest_id == str(lauf["id"])
		var id := str(lauf["id"])
		_knopf_passend(ci, Rect2(Vector2(r.position.x + 14, r.end.y - (10.0 if spez.is_empty() else -1.0)), Vector2(r.size.x - 28, 12)), tr("Festgehalten") if fest else tr("Festhalten"),
			func() -> void: paul.fest_id = "" if fest else id, PERK_GOLD if fest else Stil.HOLO_TEXT)


## Lohn-Abschnitt unten auf der Akte (hinter einer Abrisslinie): Münzstapel und Betrag groß, je Marke eine Briefmarke,
## Sachpreise als kleine Gutscheine mit Zeichen; bei „Deal mit Haken“ steht die Strafe rot daneben.
func _male_lohn(ci: Control, p: Rect2, a: Dictionary, lauf: Dictionary, st: int) -> void:
	var sach: Dictionary = a.get("sach", {})
	var strafe := ""
	if a.has("strafe_leben"):
		strafe = "-%d" % int(a["strafe_leben"])
	elif a.has("strafe_anteil"):
		strafe = tr("-%d %%") % roundi(float(a["strafe_anteil"]) * 100.0)
	var zweite := not sach.is_empty() or strafe != ""
	var oy := p.end.y - (33.0 if zweite else 21.0)
	var x := p.position.x - 3.0
	while x < p.end.x + 2.0:   # Abrisslinie
		ci.draw_rect(Rect2(Vector2(x, oy), Vector2(3, 1)), Color("8a949f"))
		x += 5.0
	var lt := tr("LOHN")
	ci.draw_rect(Rect2(Vector2(p.position.x, oy - 4), Vector2(Stil.breite(lt, Stil.KLEIN) + 5, 8)), Color("e5e8e7"))
	Stil.schreibe(ci, Vector2(p.position.x + 2, oy), lt, Stil.KLEIN, Color("6f8491"))
	var gy := oy + 11.0
	var lohn := roundi(int(lauf["budget"]) * paul.lohn_mal(a))
	var grund := roundi(int(lauf["budget"]) * paul.lohn_mal(a, false))
	for m in 3:   # Münzstapel
		_muenze_flach(ci, Vector2(p.position.x + 5, gy + 4 - m * 2))
	var lx := p.position.x + 12
	if grund != lohn:   # Spezialisierung: Grundlohn → neuer Lohn
		lx += Stil.schreibe(ci, Vector2(lx, gy + 1.0), "%d → " % grund, Stil.KLEIN, Color("8a949f").darkened(0.25))
	lx += Stil.titel(ci, Vector2(lx, gy), "%d" % lohn, Stil.GROSS, Color("257c4e") if grund != lohn else Color("7a5418"))
	var marken_n := int(Werte.PAUL_MARKEN[st])
	var schritt := clampf((p.end.x - 8.0 - lx) / maxf(1.0, marken_n - 1), 3.0, 9.0)   # wenig Platz: gestapelt
	for j in marken_n:   # je Marke eine Briefmarke, von rechts
		_briefmarke(ci, Vector2(p.end.x - 4 - j * schritt, gy))
	if not zweite:
		return
	var tx := p.position.x
	var ty := oy + 27.0
	for art: String in ["fabrik", "waelle", "stellungen", "leben"]:
		if sach.has(art):
			tx = _gutschein(ci, Vector2(tx, ty), "sach_" + art, "+%d" % int(sach[art]))
	if strafe != "":   # Strafe nur als Zeichen und Zahl in Rot (−1 Leben, −33 % Budget)
		var w := -4.0
		if a.has("strafe_leben") and _zeichen.has("sach_leben"):
			Stil.bild(ci, _zeichen["sach_leben"], Vector2(tx + w + 7, ty), 1)
		else:
			_muenze(ci, Vector2(tx + w + 7, ty))
		Stil.schreibe(ci, Vector2(tx + w + 12, ty), strafe, Stil.KLEIN, Color("c8322e"))


## Gutschein-Zettel mit Loch, Bild (PixelLab, 16 px) und Zahl; gibt das rechte Ende zurück.
func _gutschein(ci: Control, links_mitte: Vector2, bild: String, text: String) -> float:
	var w := 21.0 + Stil.breite(text, Stil.KLEIN) + 3.0
	var r := Rect2(links_mitte + Vector2(0, -6), Vector2(w, 12))
	ci.draw_rect(r, Color("b4905c"))
	ci.draw_rect(r.grow(-1), Color("e3d4b6"))
	ci.draw_rect(Rect2(r.position + Vector2(2, 5), Vector2(2, 2)), Color("b4905c"))   # Loch
	if _zeichen.has(bild):
		Stil.bild(ci, _zeichen[bild], r.position + Vector2(12, 6), 2)
	Stil.schreibe(ci, r.position + Vector2(20, 6), text, Stil.KLEIN, Color("257c4e"))
	return r.end.x + 3.0


func _muenze_flach(ci: Control, m: Vector2) -> void:
	ci.draw_rect(Rect2(m + Vector2(-4, -1), Vector2(8, 3)), Color("7a5418"))
	ci.draw_rect(Rect2(m + Vector2(-3, -2), Vector2(6, 3)), Color("c9952e"))
	ci.draw_rect(Rect2(m + Vector2(-2, -2), Vector2(3, 1)), Color("ffd66b"))


## Briefmarke (PixelLab, 16 px): Pauls Marke, `g` Bildschirmpixel je Bildpunkt (1 = klein auf Akte und Karte).
func _briefmarke(ci: Control, m: Vector2, g: float = 1.0) -> void:
	if _zeichen.has("marke"):
		Stil.bild(ci, _zeichen["marke"], m, maxi(1, roundi(g)))
	else:
		ci.draw_rect(Rect2(m - Vector2(3.5, 4) * g, Vector2(7, 8) * g), Color("644170"))


## Klick auf eine Akte: erst knallt ANGENOMMEN darauf, kurz danach (_annehmen) fliegt sie weg.
func _nehmen(i: int, r: Rect2, st: int) -> void:
	if _zu_t >= 0.0 or not _stufe_an.is_empty():
		return
	var grund := paul.nehmen_grund(i)
	if grund != "":
		paul.spiel.melde(grund, 3.0)
		return
	_stufe_an.append([r, 0.45, i, st, false])
	_ruck = 0.3
	Ton.spiele(paul.spiel, "paul_stempel", -2.0, 0.0, "hit-thud")


func _annehmen(i: int, r: Rect2, st: int) -> void:
	var kette: bool = bool((paul.spiel.auftrag as Dictionary).get("kette", false)) and not (paul.angebot[i] as Dictionary).has("strang")
	if kette:   # die Akte hakt sich in die Kette ein (Klammer, Quote springt)
		_kette_t = 0.0
		Ton.spiele(paul.spiel, "paul_klammer", 0.0, 0.0, "ui-klick")
	else:
		_flug.append([r.get_center(), 0.6, st])
		Ton.spiele(paul.spiel, "ui-klick", 0.0)
	paul.karte_nehmen(i)
	if paul.angebot.is_empty():
		_koffer_schliessen()
	else:
		_t = T_AUF - 0.15   # die übrigen ordnen sich neu


## Beförderung (9.12.): Die volle Stempelkarte fliegt von unten links groß in die Mitte, der Stempel BEFÖRDERT knallt
## darauf, dann zieht oben das Holo-Band der Spiel-Einblendungen auf (BEFÖRDERUNG, alter → neuer Titel), die Karte
## schrumpft weg und die drei Outfit-Karten werden ausgeteilt. Auf jeder schwebt das Teil auf einem Sockel.
func _male_perks(ci: Control) -> void:
	var neu := paul.stufe - paul.perk_offen + 1
	if _t < 0.0:   # Vorlauf – die Stempelkarte unten links leuchtet auf, dann geht es los
		var r := _karte_von if _karte_von.size.x > 0.0 else _karte_rect()
		var puls := 0.5 + 0.5 * sin(_zeit * 9.0)
		var an := clampf(1.0 + _t / _perk_verzug, 0.0, 1.0)
		for g in 3:
			ci.draw_rect(r.grow(2.0 + g * 3.0 + puls * 2.0), Color(PERK_GOLD, (0.25 - g * 0.07) * (1.0 - an * 0.3)), false, 2.0)
		return
	var z := _p_zaehl()
	if _t < P_KARTEN + z and _karte_von.size.x > 0.0:
		_male_karte_flug(ci, neu)
	var k := clampf((_t - P_DREH - z - 0.1) / 0.3, 0.0, 1.0) if _karte_von.size.x > 0.0 else 1.0
	if k > 0.0:
		_male_band(ci, k, neu)
	for i in paul.perk_angebot.size():
		var kk := clampf((_t - P_KARTEN - z + 0.15 - i * 0.07) / 0.3, 0.0, 1.0)
		_male_perk_karte(ci, i, str(paul.perk_angebot[i]), kk)
	_male_kombi_zeile(ci, Vector2(320, 100), clampf((_t - P_KARTEN - z) / 0.3, 0.0, 1.0))
	if _hover >= 0 and _hover < paul.perk_angebot.size() and _t > P_KARTEN + z:   # Hover: Wirkung und Kombis des Teils
		var hr := _perk_rect(_hover, 1.0)
		_male_tipp(ci, str(paul.perk_angebot[_hover]), Vector2(hr.get_center().x, hr.position.y))


## Holo-Band wie die Einblendungen des Spiels (einblendung.gd): dunkles Lila, Abtastzeilen, Doppelkante, laufende
## Streifen; Titel groß in Gold, die Zeile darunter (y 78) schreibt der Aufrufer.
func _male_band_grund(ci: Control, k: float, titel: String) -> void:
	var ein := 1.0 - pow(1.0 - k, 3.0)
	var y := 44.0
	var hoehe := 46.0
	var breite := 640.0 * ein
	var farbe := PERK_GOLD
	ci.draw_rect(Rect2(320.0 - breite / 2.0, y, breite, hoehe), Color(0.05, 0.025, 0.12, 0.88))
	for i in int(hoehe / 3.0):
		ci.draw_rect(Rect2(320.0 - breite / 2.0, y + 2.0 + i * 3.0, breite, 1.0), Color(Stil.HOLO_HELL, 0.05))
	for kante: float in [y - 3.0, y + hoehe + 2.0]:
		ci.draw_rect(Rect2(320.0 - breite * 0.2, kante, breite * 0.4, 1.0), Color(farbe, 0.6))
	ci.draw_rect(Rect2(320.0 - breite / 2.0, y, breite, 1.0), Color(farbe, 0.9))
	ci.draw_rect(Rect2(320.0 - breite / 2.0, y + hoehe - 1.0, breite, 1.0), Color(farbe, 0.9))
	for seite: float in [-1.0, 1.0]:
		for i in 6:
			var x := 320.0 + seite * (150.0 + fmod(_zeit * 30.0 + i * 14.0, 84.0))
			if absf(x - 320.0) < breite / 2.0:
				ci.draw_rect(Rect2(roundf(x), y + 4.0, 6.0, hoehe - 8.0), Color(farbe, 0.16 * ein))
	var dx := roundf(sin(_zeit * 80.0) * 2.0 * (1.0 - k))
	var tx := 320.0 + dx - Stil.titel_breite(titel, 22) / 2.0
	Stil.titel(ci, Vector2(tx + 1.0, y + 16.0), titel, 22, Color(farbe.darkened(0.7), ein))
	Stil.titel(ci, Vector2(tx, y + 15.0), titel, 22, Color(farbe.lightened(0.15), ein))


func _male_band(ci: Control, k: float, neu: int) -> void:
	_male_band_grund(ci, k, tr("BEFÖRDERUNG"))
	var ein := 1.0 - pow(1.0 - k, 3.0)
	var y := 44.0
	var alt := PaulModus.titel(neu - 1)
	var jetzt := PaulModus.titel(neu)
	var pfeil := "  →  "
	var w := Stil.breite(alt + pfeil + jetzt, Stil.KLEIN)
	var x := 320.0 - w / 2.0
	x += Stil.schreibe(ci, Vector2(x, y + 34.0), alt, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7 * ein))
	x += Stil.schreibe(ci, Vector2(x, y + 34.0), pfeil, Stil.KLEIN, Color(Stil.HOLO_TEXT, ein))
	Stil.schreibe(ci, Vector2(x, y + 34.0), jetzt, Stil.KLEIN, Color(PERK_GOLD, ein))


## Die Stempelkarte auf dem Weg in die Mitte: groß werden, BEFÖRDERT-Stempel, zusammenschrumpfen.
func _male_karte_flug(ci: Control, neu: int) -> void:
	var g := _karten_groesse(neu - 1)
	var k := clampf(_t / P_FLUG, 0.0, 1.0)
	var z := _p_zaehl()
	var mitte := _karte_von.get_center().lerp(Vector2(320, 190), ease(k, 0.5)) + Vector2(0, -sin(k * PI) * 30.0)
	var sk := lerpf(1.0, 2.4, ease(k, 0.5))
	var weg := clampf((_t - P_DREH - z - 0.15) / (P_KARTEN - P_DREH - 0.15), 0.0, 1.0)
	sk *= 1.0 - ease(weg, 2.0)
	if sk < 0.05:
		return
	var ziel := PaulModus.marken_ziel_fuer(neu - 1)
	var gezaehlt := ziel
	if z > 0.0:   # Stempel einzeln durchzählen, jeder mit Klang und Funken
		gezaehlt = clampi(int((_t - P_FLUG) / z * ziel), 0, ziel)
		if gezaehlt > _gezaehlt and _t >= P_FLUG:
			_gezaehlt = gezaehlt
			Ton.spiele(paul.spiel, "paul_marke", -6.0 + 6.0 * float(gezaehlt) / ziel, 0.0, "ui-tipp-a")
			for n in 4:
				_funke(mitte + Vector2(randf_range(-40, 40), randf_range(-20, 20)), PERK_GOLD, 40.0)
		if _t < P_FLUG:
			gezaehlt = 0
	var schlag := clampf((_t - P_FLUG - z) / 0.12, 0.0, 1.0)   # Stempel knallt
	if schlag >= 1.0 and not _perk_funken:
		_perk_funken = true
		_ruck = 0.6
		for i in 40:
			_funke(mitte, PERK_GOLD, 130.0)
		Ton.spiele(paul.spiel, "paul_stempel", 0.0, 0.0, "hit-thud")
		Ton.spiele(paul.spiel, "paul_befoerderung", 0.0, 0.0, "ui-achievement")   # ruhiger Klang statt der Tröte
	mitte += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.0 * _ruck
	Stil.ebene = Transform2D(0.0, Vector2(sk, sk), 0.0, mitte) * Transform2D(0.0, -g / 2.0)
	ci.draw_set_transform_matrix(Stil.ebene)
	_male_stempelkarte(ci, Rect2(Vector2.ZERO, g), [neu - 1, gezaehlt])
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)
	if schlag > 0.0:
		_abdruck(ci, "befoerdert", mitte, -0.12, 2.0 * sk / 2.4 * 1.6, Color(PERK_GOLD, schlag), lerpf(2.0, 1.0, schlag), tr("BEFÖRDERT"))


func _perk_rect(i: int, k: float) -> Rect2:
	var m := Vector2(320, 190).lerp(Vector2(320 + (i - 1) * 140, 196), _aus_ruck(k))
	if i == _hover:
		m.y -= 6.0
	var g := PERK_KARTE * lerpf(0.25, 1.0, ease(k, 0.4))
	return Rect2(m - g / 2.0, g)


func _male_perk_karte(ci: Control, i: int, id: String, k: float) -> void:
	if k <= 0.0:
		return
	var p: Dictionary = PaulModus.PERKS[id]
	var r := _perk_rect(i, k)
	var hover := i == _hover
	if k < 0.97:   # wird noch ausgeteilt: nur die Karte
		ci.draw_colored_polygon(Stil.fase(r, 4.0), Color("150520"))
		ci.draw_colored_polygon(Stil.fase(r.grow(-1.0), 3.0), Color("4a3150"))
		ci.draw_colored_polygon(Stil.fase(r.grow(-2.0), 2.0), Color("1b1a28"))
		return
	var zahl := int(paul.perks.get(id, 0))
	var schein := PERK_GOLD if zahl > 0 else Color("b08fb0")
	ci.draw_colored_polygon(Stil.fase(r, 5.0), Color("150520"))
	ci.draw_colored_polygon(Stil.fase(r.grow(-1.0), 4.0), Color(PERK_GOLD, 0.9) if hover else Color("4a3150"))
	ci.draw_colored_polygon(Stil.fase(r.grow(-2.0), 3.0), Color("1b1a28"))
	# Sockel mit Schein, Teil schwebt darüber
	var sm := r.position + Vector2(r.size.x / 2.0, 78)
	var puls := 0.5 + 0.5 * sin(_zeit * 3.0 + i)
	for g in 4:
		ci.draw_circle(sm + Vector2(0, -26), 30.0 - g * 6.0, Color(schein, 0.04 + 0.03 * puls))
	ci.draw_rect(Rect2(sm + Vector2(-26, 0), Vector2(52, 8)), Color("28153e"))
	ci.draw_rect(Rect2(sm + Vector2(-26, 0), Vector2(52, 2)), Color("644170"))
	ci.draw_rect(Rect2(sm + Vector2(-20, 8), Vector2(40, 3)), Color("170720"))
	ci.draw_rect(Rect2(sm + Vector2(-16, 1), Vector2(32, 1)), Color(schein, 0.5 + 0.4 * puls))
	var tm := sm + Vector2(0, -28 + roundf(2.0 * sin(_zeit * 2.2 + i)))
	if _teil_bild.has(id):
		Stil.bild(ci, _teil_bild[id], tm, 4)
	else:
		Stil.symbol(ci, str(p["symbol"]), tm, 3.0, PERK_GOLD)
	# Schild: Name (mit Stufe), Teil, Wirkung
	var name_ := tr(str(p["name"])) + (" %s" % "I".repeat(zahl + 1) if zahl > 0 else "")
	var y := r.position.y + 100
	Stil.titel(ci, Vector2(r.get_center().x - Stil.titel_breite(name_, Stil.NORMAL) / 2.0, y), name_, Stil.NORMAL, PERK_GOLD)
	Stil.schreibe_mittig(ci, Vector2(r.get_center().x, y + 11), tr(str(PaulModus.TEIL_NAMEN.get(id, ""))), Stil.KLEIN, Color("b08fb0"))
	ci.draw_line(Vector2(r.position.x + 10, y + 19), Vector2(r.end.x - 10, y + 19), Color("4a3150"))
	Stil.absatz(ci, Vector2(r.position.x + 8, y + 24), tr(str(p["text"])), r.size.x - 16, Stil.KLEIN, Stil.TEXT)
	if zahl > 0:   # sagt genau, was die nächste Stufe bringt (vorher „trägt er schon – stärker“)
		var st := paul.stufen_text(id, zahl + 1)
		var hs := Stil.absatz_groesse(st, r.size.x - 16, Stil.KLEIN).y
		ci.draw_rect(Rect2(Vector2(r.position.x + 5, r.end.y - hs - 9), Vector2(r.size.x - 10, hs + 4)), Color(PERK_GOLD, 0.12))
		Stil.absatz(ci, Vector2(r.position.x + 8, r.end.y - hs - 7), st, r.size.x - 16, Stil.KLEIN, PERK_GOLD)
	_knoepfe.append([r, func() -> void:
		for n in 40:
			_funke(tm, PERK_GOLD, 100.0)
		_teil_flug.append([id, tm, 0.7])
		Ton.spiele(paul.spiel, "ui-klick", 0.0)
		paul.perk_waehlen(id)
		if paul.perk_angebot.is_empty():
			zu()
		else:
			_t = P_KARTEN + _p_zaehl() - 0.1   # nächste Beförderung: gleich neu austeilen
			_karte_von = Rect2()])


## Getragene Teile in der Reihenfolge, in der Paul sie bekam.
func _getragen() -> Array:
	var aus: Array = []
	for id: String in paul.perks:
		if int(paul.perks[id]) > 0:
			aus.append(id)
	return aus


func _leisten_platz(j: int) -> Vector2:
	return LEISTE + Vector2(j * LEISTE_SCHRITT, 0)


## Outfit-Leiste unten links: jedes getragene Teil in Originalgröße, Stufe als Zahl. Hover/Tippen: Name und Wirkung.
func _male_leiste(ci: Control) -> void:
	var teile := _getragen()
	var fliegt := {}
	for f: Array in _teil_flug:
		fliegt[str(f[0])] = true
	for j in teile.size():
		var id := str(teile[j])
		var m := _leisten_platz(j)
		var an := j == _leiste_hover or j == _leiste_fest
		var r := Rect2(m - Vector2(8, 8), Vector2(16, 16))
		ci.draw_rect(r.grow(1), Color("150520", 0.85))
		ci.draw_rect(r, Color("28153e", 0.9))
		ci.draw_rect(r, Color(PERK_GOLD, 0.9) if an else Color("4a3150"), false, 1.0)
		if not fliegt.has(id):
			if _teil_bild.has(id):
				Stil.bild(ci, _teil_bild[id], m, 1)
			else:
				Stil.symbol(ci, str(PaulModus.PERKS[id]["symbol"]), m, 1.0, PERK_GOLD)
		var zahl := int(paul.perks[id])
		if zahl > 1:
			Stil.schreibe(ci, m + Vector2(3, 6), str(zahl), Stil.KLEIN, PERK_GOLD)
	for f: Array in _teil_flug:   # gewähltes Teil fliegt vom Sockel auf seinen Platz
		var j := teile.find(str(f[0]))
		if j < 0 or not _teil_bild.has(str(f[0])):
			continue
		var kf := 1.0 - float(f[2]) / 0.7
		var p: Vector2 = (f[1] as Vector2).lerp(_leisten_platz(j), ease(kf, 0.5)) + Vector2(0, -sin(kf * PI) * 30.0)
		Stil.bild(ci, _teil_bild[str(f[0])], p, 4 if kf < 0.5 else (2 if kf < 0.85 else 1))
	if not teile.is_empty() and modus == "":
		_male_kombi_zeile(ci, Vector2(-1, LEISTE.y - 13.0), 1.0)
	var zeige := _leiste_fest if _leiste_fest >= 0 else _leiste_hover
	if zeige >= 0 and zeige < teile.size():   # über der Kombi-Zeile, damit sie lesbar bleibt
		_male_tipp(ci, str(teile[zeige]), _leisten_platz(zeige) - (Vector2(0, 9) if modus == "" else Vector2.ZERO))


## „Kombi: …“ – laufende Kombinationen in einer Zeile (über der Outfit-Leiste bzw. über den Beförderungs-Karten).
## mitte.x < 0: linksbündig am Rand.
func _male_kombi_zeile(ci: Control, mitte: Vector2, a: float) -> void:
	if a <= 0.0:
		return
	var namen: Array = []
	for kid: String in Werte.PAUL_KOMBIS:
		var teile: Array = Werte.PAUL_KOMBIS[kid]["teile"]
		if paul.kombi(kid) and int(paul.perks.get(str(teile[0]), 0)) > 0:
			namen.append(tr(str(Werte.PAUL_KOMBIS[kid]["name"])))
	if namen.is_empty():
		return
	var text := tr("Kombi: %s") % ", ".join(PackedStringArray(namen))
	if mitte.x < 0.0:
		Stil.schreibe(ci, Vector2(6, mitte.y), text, Stil.KLEIN, Color(PERK_GOLD, a))
	else:
		Stil.schreibe_mittig(ci, mitte, text, Stil.KLEIN, Color(PERK_GOLD, a))


## Text des Tipps zu einem Outfit-Teil. Kombis werden entdeckt, nicht vorher verraten: nur laufende stehen mit ✓ darin.
func tipp_text(id: String) -> String:
	var zahl := int(paul.perks.get(id, 0))
	var text := tr(str(PaulModus.PERKS[id]["text"]))
	if zahl > 1:
		text = paul.stufen_text(id, zahl)
	for kb: Array in PaulModus.kombis_mit(id):
		var kd: Dictionary = Werte.PAUL_KOMBIS[str(kb[0])]
		if paul.kombi(str(kb[0])) and zahl > 0:
			text += "\n" + tr("✓ Kombi %s: %s") % [tr(str(kd["name"])), tr(str(kd["text"]))]
	return text


func _male_tipp(ci: Control, id: String, unter: Vector2) -> void:
	var p: Dictionary = PaulModus.PERKS[id]
	var zahl := int(paul.perks.get(id, 0))
	var name_ := tr(str(p["name"])) + (" %s" % "I".repeat(zahl) if zahl > 1 else "")
	var w := 150.0
	var text := tipp_text(id)
	var h := 30.0 + Stil.absatz_groesse(text, w - 12.0, Stil.KLEIN).y
	var r := Rect2(Vector2(clampf(unter.x - 20.0, 4.0, 640.0 - w - 4.0), maxf(4.0, unter.y - 12.0 - h)), Vector2(w, h))
	ci.draw_colored_polygon(Stil.fase(r, 3.0), Color("150520"))
	ci.draw_colored_polygon(Stil.fase(r.grow(-1.0), 2.0), Color("4a3150"))
	ci.draw_colored_polygon(Stil.fase(r.grow(-2.0), 1.0), Color("1b1a28"))
	Stil.titel(ci, r.position + Vector2(6, 8), name_, Stil.NORMAL, PERK_GOLD)
	Stil.schreibe(ci, r.position + Vector2(6, 19), tr(str(PaulModus.TEIL_NAMEN.get(id, ""))), Stil.KLEIN, Color("b08fb0"))
	Stil.absatz(ci, r.position + Vector2(6, 25), text, w - 12.0, Stil.KLEIN, Stil.TEXT)


func _leiste_eingabe(event: InputEvent) -> void:
	var n := _getragen().size()
	if event is InputEventMouseMotion:
		_leiste_hover = clampi(int((event as InputEventMouseMotion).position.x / LEISTE_SCHRITT), 0, n - 1)
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var j := clampi(int((event as InputEventMouseButton).position.x / LEISTE_SCHRITT), 0, n - 1)
		_leiste_fest = -1 if _leiste_fest == j else j
		_leiste.accept_event()


## Bau-Tafel im Stil von Pauls Gacha-Tafel aus dem Brakk-Modus: deckende dunkelviolette Fläche, goldener Pixelrahmen,
## Pixel-Knöpfe. Links groß der Bau (beim Kapselautomaten der große Automat), rechts in festen Zonen von oben nach unten:
## Kopf (Name, Stufe) · Wirkung (ein Satz) · Stand (Info-Zeilen) · Aktionen (höchstens zwei Knöpfe in einer Reihe) ·
## Ergebnis (beim Kapselautomaten Kapsel und Karte); darunter über die ganze Breite der Fuß (Ausbau, Abriss). Jede Zone
## hat ihre eigene Höhe, nichts liegt übereinander; lange Zeilen werden kleiner statt breiter. Die Tafel steht neben
## dem Bau und seinem Wirkkreis, nie über Budget, Rundenanzeige, Auftragsliste und Bauleiste (_bau_rect).
const BAU_RECHTS := 176.0           # Breite der rechten Spalte
const BAU_RAND := 6.0
const BAU_KOPF := 24.0
const BAU_ZEILE := 10.0
const BAU_KNOPF := 20.0
const BAU_ERGEBNIS := 26.0
const BAU_FUSS := 22.0
const KAPSEL_KARTE := 64.0
const SELTEN_FARBEN := [Color("8a949f"), Color("70d0da"), PERK_GOLD]
const HUD_SPERRE := ["_status", "weg_grund", "_welle", "_akte", "_auftraege", "_konsole", "_tipp"]   # Teile des HUD, die frei bleiben
var _ziehen_von := Vector2.ZERO     # Mitte des Knopfs „Ziehen“: von dort fliegt die Münze in den Automaten


func _bau_inhalt() -> Dictionary:
	var bs := paul.bau_stufe(bau_art)
	var info: Array = []
	var knoepfe: Array = []
	match bau_art:
		"kapsel":
			var preis := paul.kapsel_preis()
			knoepfe.append([tr("Ziehen") + ("  (%s)" % tr("gratis") if preis == 0 else "  (%d)" % preis), _kapsel_ziehen, Stil.GOLD])
			if paul.glitzer_frei > 0:
				knoepfe.append([tr("Glitzer streuen (%d)") % paul.glitzer_frei, paul.glitzer_verteilen, Stil.GOLD])
		"agentur":
			var w: Array = Werte.PAUL_AGENTUR[bs - 1]
			info.append([tr("Je Bauphase %d Ortsauftrag, Kreis %s Felder.") % [int(w[0]), Sprache.komma(String.num(float(w[1]), 1))] if int(w[0]) == 1 \
				else tr("Je Bauphase %d Ortsaufträge, Kreis %s Felder.") % [int(w[0]), Sprache.komma(String.num(float(w[1]), 1))], Stil.GOLD])
			var laufend := ((paul.spiel.auftrag as Dictionary).get("liste", []) as Array).filter(func(l: Dictionary) -> bool: return l.has("agentur"))
			for l: Dictionary in laufend:
				info.append([Auftraege.text(l), Stil.HOLO_TEXT])
			if laufend.is_empty():
				info.append([tr("Der nächste Ortsauftrag kommt mit der nächsten Bauphase."), Stil.TEXT_BLASS])
		"boerse":
			info.append([tr("Depots %d von %d · ein Anteil %d Gold") % [paul.depots.size(), paul.depots_max(), Werte.PAUL_BOERSE_ANTEIL], Stil.GOLD])
			for i in paul.depots.size():
				var d: Dictionary = paul.depots[i]
				info.append([tr("%s: Kurs %s, Wert %d") % [paul.depot_name(d["z"]), Sprache.komma(String.num(float(d["kurs"]), 2)), PaulModus.depot_wert(d)], Stil.HOLO_TEXT])
			if paul.depots.size() < paul.depots_max():
				knoepfe.append([tr("Anteil kaufen (%d)") % Werte.PAUL_BOERSE_ANTEIL, func() -> void: _bau_text = paul.aktie_kaufen(), Stil.GOLD])
			if not paul.depots.is_empty():
				knoepfe.append([tr("Ältesten verkaufen (+%d)") % PaulModus.depot_wert(paul.depots[0]), func() -> void: _bau_text = paul.aktie_verkaufen(0), Stil.LEUCHT])
		"inkasso", "maut":
			var zeilen := paul.wirkung_zeilen(bau_z)
			for i in range(1, mini(3, zeilen.size())):
				info.append([str(zeilen[i]), Stil.GOLD if i == 1 else Stil.HOLO_TEXT])
	return {"info": info, "knoepfe": knoepfe}


func _kapsel_ziehen() -> void:
	_bau_text = paul.kapsel_ziehen()
	_kapsel_t = 0.0
	_kapsel_offen = false
	Ton.spiele(paul.spiel, "paul_kapsel", -2.0, 0.0, "tc-grenade")


func _bau_wirkung() -> String:
	return PaulLeiste.erster_satz(tr(str(Werte.PAUL_LADEN[bau_art]["text"])))


## Höhe der Zonen der rechten Spalte: [Kopf, Wirkung, Stand, Aktionen, Ergebnis, Fuß].
func _bau_zonen(inhalt: Dictionary) -> Array:
	var wirkung := minf(Stil.absatz_groesse(_bau_wirkung(), BAU_RECHTS, Stil.KLEIN).y, 3.0 * BAU_ZEILE) + 4.0
	var ergebnis := 0.0
	if bau_art == "kapsel":
		ergebnis = KAPSEL_KARTE + 4.0
	elif not (inhalt["knoepfe"] as Array).is_empty():
		ergebnis = BAU_ERGEBNIS
	return [BAU_KOPF, wirkung, (inhalt["info"] as Array).size() * BAU_ZEILE + (2.0 if not (inhalt["info"] as Array).is_empty() else 0.0),
		BAU_KNOPF if not (inhalt["knoepfe"] as Array).is_empty() else 0.0, ergebnis, BAU_FUSS]


## Ein Pixel des Bildschirms im Raster der Tafel (Rahmen und Kanten sind wie in der Gacha-Tafel echte Pixel breit).
func _bau_px() -> float:
	return 1.0 / maxf(Stil.skala(), 0.5)


## Bildpunkte je Pixel des großen Automaten: ganzzahlig auf dem Bildschirm (scharf), 64–128 Raster hoch.
func _automat_sk() -> float:
	var sk := maxf(Stil.skala(), 0.5)
	return minf(float(maxi(1, roundi(sk / 2.0))) / sk, 2.0 / 3.0)


func _bau_bildpunkt() -> int:
	return maxi(1, roundi(48.0 * Stil.skala() / 64.0))


## Größe der linken Spalte: der große Automat oder das Bild des Baus im eigenen Feld.
func _bau_links() -> Vector2:
	if bau_art == "kapsel":
		return Vector2(192, 192) * _automat_sk()
	var tex := paul.bau_bild(bau_art)
	var g := (tex.get_size() if tex != null else Vector2(64, 64)) * float(_bau_bildpunkt()) / maxf(Stil.skala(), 0.5)
	return g.min(Vector2(64, 64)) + Vector2(8, 8)


func _bau_rect(inhalt: Dictionary = {}) -> Rect2:
	if inhalt.is_empty():
		inhalt = _bau_inhalt()
	var zonen := _bau_zonen(inhalt)
	var rechts := 0.0
	for i in 5:
		rechts += float(zonen[i])
	var links := _bau_links()
	var groesse := Vector2(BAU_RAND * 2.0 + links.x + 8.0 + BAU_RECHTS, BAU_RAND + maxf(links.y + 4.0, rechts) + BAU_FUSS + 2.0).round()
	if paul.spiel == null or not paul.bauten.has(bau_z):
		return Rect2(Vector2(320, 180) - groesse / 2.0, groesse)
	return _bau_platz(groesse)


## Platz der Bau-Tafel: neben dem Bau (rechts, links, unter oder über ihm, auch verschoben), außerhalb seines Wirkkreises
## und der HUD-Teile; von allen freien Plätzen der nächste. Ist keiner ganz frei, der mit der kleinsten Überdeckung.
func _bau_platz(groesse: Vector2) -> Rect2:
	var inv := _flaeche.get_global_transform_with_canvas().affine_inverse()
	var ort := paul.bild_ort(bau_z)
	var a: Vector2 = inv * paul.spiel.welt_zu_bild(ort)
	var rr := 0.0
	var weite := paul.wirk_weite(bau_art)
	if weite > 0.0:
		rr = ((inv * paul.spiel.welt_zu_bild(ort + Vector2(weite, 0.0))) - a).length()
	var sperre := _bau_sperren()
	var abst := maxf(rr, 18.0) + 6.0
	var frei := Rect2(Vector2(4, 4), _flaeche.size - Vector2(8, 8))
	var orte: Array[Vector2] = []
	var y := frei.position.y
	while y <= frei.end.y - groesse.y:
		orte.append(Vector2(a.x + abst, y))
		orte.append(Vector2(a.x - abst - groesse.x, y))
		y += 6.0
	var x := frei.position.x
	while x <= frei.end.x - groesse.x:
		orte.append(Vector2(x, a.y + abst))
		orte.append(Vector2(x, a.y - abst - groesse.y))
		x += 6.0
	var bester := Rect2(Vector2(320, 180) - groesse / 2.0, groesse)
	var wert := INF
	for o: Vector2 in orte:
		var r := Rect2(o.clamp(frei.position, frei.end - groesse).round(), groesse)
		var deckt := 0.0
		for s: Rect2 in sperre:
			deckt += r.intersection(s).get_area()
		var k := Rect2(a - Vector2(rr, rr), Vector2(rr, rr) * 2.0) if rr > 0.0 else Rect2(a - Vector2(16, 16), Vector2(32, 32))
		if r.intersects(k) and Vector2(clampf(a.x, r.position.x, r.end.x), clampf(a.y, r.position.y, r.end.y)).distance_to(a) < maxf(rr, 16.0):
			deckt += r.intersection(k).get_area() * 0.5
		var w := deckt * 100.0 + r.get_center().distance_to(a)
		if w < wert:
			wert = w
			bester = r
	return bester


## HUD-Teile, die die Bau-Tafel nicht verdecken darf (dazu Pauls Wirkzeile über der Bauleiste), im Raster der Tafel.
func _bau_sperren() -> Array[Rect2]:
	var aus: Array[Rect2] = []
	var hud: Variant = paul.spiel.get("_hud")
	if hud == null:
		return aus
	var inv := _flaeche.get_global_transform_with_canvas().affine_inverse()
	var teile: Array = HUD_SPERRE.map(func(n: String) -> Variant: return (hud as Object).get(n))
	teile.append(paul.leiste)
	for c: Variant in teile:
		if c is Control and is_instance_valid(c) and (c as Control).is_visible_in_tree():
			var cc := c as Control
			aus.append((inv * (cc.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, cc.size))).grow(2.0))
	return aus


func _male_bau(ci: Control) -> void:
	var inhalt := _bau_inhalt()
	var zonen := _bau_zonen(inhalt)
	var r := _bau_rect(inhalt)
	var bs := paul.bau_stufe(bau_art)
	var px := _bau_px()
	PaulAutomatBild.rahmen(ci, r, PaulAutomatBild.FLAECHE, PERK_GOLD, px)
	# links: der Bau groß (beim Kapselautomaten der Automat)
	var lr := Rect2(r.position + Vector2(BAU_RAND, BAU_RAND + 2.0), _bau_links())
	var ar := Rect2()
	if bau_art == "kapsel":
		var licht: Color = SELTEN_FARBEN[paul.kapsel_letzte] if not paul.kapsel_karte.is_empty() and _kapsel_t >= 0.0 else PERK_GOLD
		ar = PaulAutomatBild.automat(ci, lr, _automat_sk(), _kapsel_t, _zeit, licht, SELTEN_FARBEN, null, _ziehen_von)
	else:
		PaulAutomatBild.rahmen(ci, lr, Color(0.03, 0.02, 0.06, 0.85), Color(PERK_GOLD, 0.5), px)
		Stil.bild(ci, paul.bau_bild(bau_art), lr.get_center(), _bau_bildpunkt())
	var x := lr.end.x + 8.0
	var w := r.end.x - BAU_RAND - x
	var y := r.position.y + BAU_RAND
	# Kopf: Name, Stufe als drei Rauten und Text, Schließen
	var name_ := paul.bau_name(bau_art)
	var nw := w - 16.0
	Stil.titel(ci, Vector2(x, y + 5.0), name_, Stil.NORMAL if Stil.titel_breite(name_, Stil.NORMAL) <= nw else Stil.KLEIN, PERK_GOLD)
	for i in 3:
		var m := Vector2(x + 4.0 + i * 9.0, y + 16.0)
		var raute := PackedVector2Array([m + Vector2(0, -3.5), m + Vector2(3.5, 0), m + Vector2(0, 3.5), m + Vector2(-3.5, 0)])
		ci.draw_colored_polygon(raute, PERK_GOLD if i < bs else Color(1, 1, 1, 0.12))
	Stil.schreibe_passend(ci, Vector2(x + 30.0, y + 16.0), tr("Stufe %d von 3") % bs, w - 30.0, Stil.KLEIN, Color("b08fb0"), Stil.KLEIN - 2)
	_pixel_knopf(ci, Rect2(Vector2(r.end.x - BAU_RAND - 11.0, r.position.y + BAU_RAND), Vector2(11, 11)), "×", zu, true, Stil.TEXT_BLASS)
	y += float(zonen[0])
	ci.draw_rect(Rect2(Vector2(x, y - 3.0), Vector2(w, px)), Color(PERK_GOLD, 0.3))
	# Wirkung: ein Satz
	Stil.absatz_passend(ci, Vector2(x, y), _bau_wirkung(), w, float(zonen[1]) - 4.0, Stil.KLEIN, Stil.HOLO_TEXT, Stil.KLEIN - 2)
	y += float(zonen[1])
	# Stand
	for zeile: Array in inhalt["info"]:
		Stil.schreibe_passend(ci, Vector2(x, y + BAU_ZEILE * 0.5), str(zeile[0]), w, Stil.KLEIN, zeile[1], Stil.KLEIN - 2)
		y += BAU_ZEILE
	y += float(zonen[2]) - (inhalt["info"] as Array).size() * BAU_ZEILE
	# Aktionen
	var kn: Array = inhalt["knoepfe"]
	for i in kn.size():
		var kw := (w - 6.0 * (kn.size() - 1)) / kn.size()
		var kr := Rect2(Vector2(x + i * (kw + 6.0), y + 1.0), Vector2(kw, BAU_KNOPF - 5.0))
		if i == 0 and bau_art == "kapsel":
			_ziehen_von = kr.get_center()
		_pixel_knopf(ci, kr, str(kn[i][0]), kn[i][1], true, kn[i][2])
	y += float(zonen[3])
	# Ergebnis
	if bau_art == "kapsel":
		_male_kapsel_karte(ci, Rect2(Vector2(x, y), Vector2(w, KAPSEL_KARTE)), ar)
	elif float(zonen[4]) > 0.0 and _bau_text != "":
		Stil.absatz_passend(ci, Vector2(x, y + 1.0), _bau_text, w, float(zonen[4]) - 4.0, Stil.KLEIN, Color.WHITE, Stil.KLEIN - 2)
	# Fuß über die ganze Breite: Ausbau links, Abriss-Hinweis rechts
	var fx := r.position.x + BAU_RAND
	var fw := r.size.x - 2.0 * BAU_RAND
	y = r.end.y - BAU_FUSS - 2.0
	ci.draw_rect(Rect2(Vector2(fx, y), Vector2(fw, px)), Color(PERK_GOLD, 0.3))
	var ap := paul.ausbau_preis(bau_art)
	var rest := fw
	if ap > 0 and paul.spiel.phase == PaulModus.BAU:
		_pixel_knopf(ci, Rect2(Vector2(fx, y + 5.0), Vector2(96, 14)), tr("Ausbau (%d)") % ap, func() -> void: _bau_text = paul.ausbauen(bau_art), true, Stil.GOLD)
		rest = fw - 104.0
	elif bs >= 3:
		Stil.schreibe(ci, Vector2(fx, y + 12.0), tr("Höchste Stufe"), Stil.KLEIN, PERK_GOLD)
		rest = fw - Stil.breite(tr("Höchste Stufe"), Stil.KLEIN) - 8.0
	if paul.spiel.phase == PaulModus.BAU:
		var hinweis := tr("Rechtsklick: abreißen (+%d)") % (paul.bezahlt(bau_art) / 2)
		var p := Stil.passend(hinweis, rest, Stil.KLEIN, Stil.KLEIN - 2)
		Stil.schreibe(ci, Vector2(r.end.x - BAU_RAND - Stil.breite(str(p[1]), int(p[0])), y + 12.0), str(p[1]), int(p[0]), Stil.TEXT_BLASS)


## Knopf im Pixel-Stil der Gacha-Tafel: violette Fläche, goldene Kante, heller bei Maus darüber (dann 1 px tiefer).
func _pixel_knopf(ci: Control, r: Rect2, text: String, aktion: Callable, an: bool, farbe: Color) -> void:
	var drueber := an and r.has_point(_flaeche.get_local_mouse_position())
	var flaeche := Color("644170") if drueber else (Color("4a3150") if an else Color(0.16, 0.15, 0.2))
	PaulAutomatBild.rahmen(ci, r, flaeche, PERK_GOLD if an else Color(0.35, 0.33, 0.4), _bau_px())
	var p := Stil.passend(text, r.size.x - 6.0, Stil.KLEIN, Stil.KLEIN - 2)
	var tf := farbe.lightened(0.3) if drueber else farbe
	Stil.schreibe_mittig(ci, r.get_center() + (Vector2(0, _bau_px()) if drueber else Vector2.ZERO), str(p[1]), int(p[0]), tf if an else Stil.TEXT_BLASS)
	if an:
		_knoepfe.append([r, aktion])


## Knopf, dessen Aufschrift bei Bedarf kleiner wird (DE/EN verschieden lang).
func _knopf_passend(ci: Control, r: Rect2, text: String, aktion: Callable, farbe: Color) -> void:
	var ueber := r.has_point(_flaeche.get_local_mouse_position())
	Stil.holo_feld(ci, r, ueber, Color("8a5cff"), farbe)
	var p := Stil.passend(text, r.size.x - 6.0, Stil.KLEIN, Stil.KLEIN - 2)
	Stil.schreibe_mittig(ci, r.get_center(), str(p[1]), int(p[0]), Color.WHITE if ueber else farbe)
	_knoepfe.append([r, aktion])


## Ergebnis des Kapselautomaten: vor dem ersten Zug ein Hinweis; nach „Ziehen“ fliegt die Münze in den Automaten, die
## Kurbel dreht, die Kapsel rollt aus der Ausgabe herüber, fällt, wackelt, platzt in der Farbe der Seltenheit auf, und
## die Karte wächst heraus: Symbol, Seltenheit, was es ist und was es tut (ein Satz). `ar` = Bild des Automaten.
func _male_kapsel_karte(ci: Control, r: Rect2, ar: Rect2) -> void:
	var px := _bau_px()
	PaulAutomatBild.rahmen(ci, r, Color(0.03, 0.02, 0.06, 0.85), Color(PERK_GOLD, 0.5), px)
	if _kapsel_t < 0.0 or paul.kapsel_karte.is_empty():
		Stil.absatz_passend(ci, r.position + Vector2(6, 6), tr("Zieh eine Kapsel: gewöhnlich, selten oder sehr selten – nie eine Niete."), r.size.x - 12.0, r.size.y - 12.0, Stil.KLEIN, Stil.TEXT_BLASS, Stil.KLEIN - 2)
		return
	if _kapsel_t < PaulAutomatBild.EINWURF:
		Stil.schreibe_mittig(ci, r.get_center(), "…", Stil.GROSS, Stil.TEXT_BLASS)
		return
	var farbe: Color = SELTEN_FARBEN[paul.kapsel_letzte]
	if _kapsel_t >= PaulAutomatBild.EINWURF + 1.0 and not _kapsel_offen:   # platzt auf
		_kapsel_offen = true
		_ruck = 0.4
		for n in 28:
			_funke(r.get_center(), farbe if n % 3 else Color.WHITE, 90.0 + paul.kapsel_letzte * 30.0)
		Ton.spiele(paul.spiel, "paul_jackpot" if paul.kapsel_letzte == 2 else "paul_glitzer", -2.0, 0.0, "ui-achievement")
	PaulAutomatBild.kapsel_lauf(ci, r, ar, _automat_sk(), _kapsel_t, _zeit, farbe, 8 + 4 * paul.kapsel_letzte, r.size - Vector2(6, 6), px,
		func(c: CanvasItem, karte: Rect2, s: float) -> void: _male_kapsel_inhalt(c as Control, karte, s, farbe))


## Inhalt der Kapsel-Karte: Symbol im Feld in Seltenheitsfarbe, Seltenheit, Titel, ein Satz.
func _male_kapsel_inhalt(ci: Control, karte: Rect2, s: float, farbe: Color) -> void:
	if s <= 0.8:
		return
	var feld := Rect2(karte.position + Vector2(5, roundf((karte.size.y - 44.0) / 2.0)), Vector2(44, 44))
	ci.draw_rect(feld, Color(farbe, 0.12 + 0.06 * sin(_zeit * 4.0)))
	ci.draw_rect(feld, Color(farbe, 0.6), false, _bau_px() * 2.0)
	if paul.kapsel_letzte == 2:
		ci.draw_rect(feld.grow(2.0), Color(farbe, 0.4 + 0.3 * sin(_zeit * 5.0)), false, _bau_px() * 2.0)
	Stil.ebene = Transform2D(0.0, Vector2(1.3, 1.3), 0.0, feld.get_center())
	ci.draw_set_transform_matrix(Stil.ebene)
	_kapsel_symbol(ci, str(paul.kapsel_karte.get("art", "")), farbe)
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)
	var tx := feld.end.x + 6.0
	var tw := karte.end.x - 5.0 - tx
	var selten: String = [tr("GEWÖHNLICH"), tr("SELTEN"), tr("SEHR SELTEN")][paul.kapsel_letzte]
	Stil.schreibe(ci, Vector2(tx, karte.position.y + 8.0), selten, Stil.KLEIN, farbe.lightened(0.2))
	var titel := str(paul.kapsel_karte.get("titel", ""))
	var tp := Stil.passend(titel, tw, Stil.GROSS, Stil.NORMAL)
	Stil.titel(ci, Vector2(tx, karte.position.y + 19.0), str(tp[1]), int(tp[0]), Color.WHITE)
	Stil.absatz_passend(ci, Vector2(tx, karte.position.y + 27.0), str(paul.kapsel_karte.get("satz", "")), tw, karte.size.y - 30.0, Stil.KLEIN, Stil.HOLO_TEXT, Stil.KLEIN - 2)


## Symbol des Kapselinhalts um (0, 0), etwa 28 Raster groß.
func _kapsel_symbol(ci: Control, art: String, farbe: Color) -> void:
	var bild := {"waelle": "sach_waelle", "stellung": "sach_stellungen", "leben": "sach_leben", "marke": "marke", "marken2": "marke"}
	if bild.has(art) and _zeichen.has(bild[art]):
		Stil.bild(ci, _zeichen[bild[art]], Vector2.ZERO if art != "marken2" else Vector2(-4, -3), 2)
		if art == "marken2":
			Stil.bild(ci, _zeichen["marke"], Vector2(5, 4), 2)
		return
	match art:
		"kleingeld", "goldrausch":
			for i in (3 if art == "kleingeld" else 5):
				_muenze(ci, Vector2(-7 + i * 3.5, 6 - i * 3.0))
		"turbo":
			Stil.symbol(ci, "turm", Vector2.ZERO, 2.0, Color("ff8a5a"))
		"konfetti":
			for i in 14:
				var p := Vector2(cos(i * 2.4) * (4.0 + i), sin(i * 2.4) * (4.0 + i) * 0.8)
				ci.draw_rect(Rect2(p, Vector2(2.5, 2.5)), [Color("ff5a9e"), Color("7fe0ff"), Color("ffd34d"), Color("9be37b")][i % 4])
		"glitzer", "glitzer3":
			for i in (1 if art == "glitzer" else 3):
				var m: Vector2 = [Vector2.ZERO, Vector2(-8, 6), Vector2(8, -6)][i]
				var g := 9.0 if i == 0 else 5.0
				ci.draw_line(m + Vector2(-g, 0), m + Vector2(g, 0), farbe, 2.0)
				ci.draw_line(m + Vector2(0, -g), m + Vector2(0, g), farbe, 2.0)
				ci.draw_rect(Rect2(m - Vector2(1.5, 1.5), Vector2(3, 3)), Color.WHITE)


## Leder mit Naht und Messingnieten (Knöpfe am Koffer). `glanz` 0–1: goldener Schein am Rand (Aufmerksamkeit).
func _leder(ci: Control, r: Rect2, ueber: bool, glanz: float = 0.0) -> void:
	if glanz > 0.0:
		ci.draw_rect(r.grow(2.0), Color(PERK_GOLD, 0.25 * glanz))
	ci.draw_rect(r, Color("2e1a16"))
	ci.draw_rect(r.grow(-1.0), Color("8a5434") if ueber else Color("6b3f28"))
	ci.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 2)), Color("b07548") if ueber else Color("925c38"))   # Kante oben
	ci.draw_rect(Rect2(r.position + Vector2(1, r.size.y - 3), Vector2(r.size.x - 2, 2)), Color("4a2a1c"))   # Kante unten
	var x := r.position.x + 5.0
	while x < r.end.x - 6.0:   # Naht
		ci.draw_rect(Rect2(x, r.position.y + 3.0, 2.0, 1.0), Color("d9b27a", 0.55))
		ci.draw_rect(Rect2(x, r.end.y - 4.0, 2.0, 1.0), Color("d9b27a", 0.55))
		x += 4.0
	for p: Vector2 in [r.position + Vector2(2, 2), Vector2(r.end.x - 4, r.position.y + 2), Vector2(r.position.x + 2, r.end.y - 4), r.end - Vector2(4, 4)]:
		ci.draw_rect(Rect2(p, Vector2(2, 2)), Color("c9952e"))
		ci.draw_rect(Rect2(p, Vector2(1, 1)), Color("ffd66b"))


## Messing-Knopf „Neu mischen“: Leder, zwei gekreuzte Pfeile, Preis als Münze.
func _misch_knopf(ci: Control, r: Rect2, preis: int, aktion: Callable) -> void:
	var ueber := r.has_point(_flaeche.get_local_mouse_position())
	if ueber:
		r.position.y -= 1.0
	_leder(ci, r, ueber)
	var m := r.position + Vector2(11, r.size.y / 2.0)   # Pfeile ⇄ gekreuzt
	var gold := Color("ffd66b") if ueber else Color("e8c070")
	ci.draw_line(m + Vector2(-5, -3), m + Vector2(4, 3), gold, 1.0)
	ci.draw_line(m + Vector2(-5, 3), m + Vector2(4, -3), gold, 1.0)
	ci.draw_rect(Rect2(m + Vector2(3, 2), Vector2(2, 2)), gold)
	ci.draw_rect(Rect2(m + Vector2(3, -4), Vector2(2, 2)), gold)
	var text := tr("Neu mischen")
	Stil.schreibe(ci, Vector2(r.position.x + 20, r.get_center().y), text, Stil.KLEIN, Color.WHITE if ueber else Color("fff2d0"))
	var pt := tr("gratis") if preis <= 0 else str(preis)
	var px := r.end.x - 6.0 - Stil.breite(pt, Stil.KLEIN)
	if preis > 0:
		Stil.symbol(ci, "muenze", Vector2(px - 6.0, r.get_center().y), 1.0, Stil.GOLD)
	Stil.schreibe(ci, Vector2(px, r.get_center().y), pt, Stil.KLEIN, PERK_GOLD)
	_knoepfe.append([r, aktion])


## Stempelkarte unten links statt der Marken-Leiste: „Paul · Titel“, je nötiger Marke ein Feld, gesammelte
## Marken als Briefmarken. Neue Marken fliegen vom ERLEDIGT-Stempel einzeln auf die Karte; ist sie voll, leuchtet sie.
## Darunter Goldene Munition.
func _marken_takt(delta: float) -> void:
	var echt := paul.marken_gesamt()
	if _gezeigt < 0 or echt < _gezeigt or echt - _gezeigt > 8:
		_gezeigt = echt   # Start, Spielstand oder großer Sprung: ohne Flug
		_markenflug.clear()
	_karte_voll = maxf(0.0, _karte_voll - delta)
	_flug_takt -= delta
	if _gezeigt + _markenflug.size() < echt and _flug_takt <= 0.0:
		_flug_takt = 0.14
		_markenflug.append([Vector2(320 + randf_range(-30, 30), 110 + randf_range(-6, 6)), 0.55, _gezeigt + _markenflug.size()])
	for f: Array in _markenflug:
		f[1] = float(f[1]) - delta
	while not _markenflug.is_empty() and float(_markenflug[0][1]) <= 0.0:
		var f: Array = _markenflug.pop_front()
		var ziel := _feld_mitte(int(f[2]))
		_gezeigt += 1
		for i in 5:
			_funke(ziel, Color("ffd66b"), 30.0)
		if int(_karten_lage(_gezeigt)[1]) == 0:   # Karte voll
			_karte_voll = 1.2
			for i in 24:
				_funke(_karte_rect().get_center(), PERK_GOLD, 80.0)
			Ton.spiele(paul.spiel, "paul_marke", 2.0, 0.0, "ui-achievement")
		else:
			Ton.spiele(paul.spiel, "paul_marke", 0.0, 0.0, "ui-tipp-a")


## [Stufe, Marken auf der Karte] für eine Gesamtzahl Marken.
func _karten_lage(gesamt: int) -> Array:
	var s := 0
	var rest := gesamt
	while rest >= PaulModus.marken_ziel_fuer(s):
		rest -= PaulModus.marken_ziel_fuer(s)
		s += 1
	return [s, rest]


## Was die Karte gerade zeigt: kurz nach dem Vollwerden noch die volle alte Karte.
func _karten_anzeige() -> Array:
	var lage := _karten_lage(maxi(0, _gezeigt))
	if _karte_voll > 0.0 and int(lage[1]) == 0 and int(lage[0]) > 0:
		return [int(lage[0]) - 1, PaulModus.marken_ziel_fuer(int(lage[0]) - 1)]
	return lage


func _karten_groesse(s: int) -> Vector2:
	var ziel := PaulModus.marken_ziel_fuer(s)
	return Vector2(maxf(104.0, mini(ziel, 10) * 9 + 9), 18 + ceili(ziel / 10.0) * 10 + 2)


func _karte_rect() -> Rect2:
	return Rect2(KARTE_POS, _karten_groesse(int(_karten_anzeige()[0])))


func _feld(r: Rect2, j: int) -> Vector2:
	return r.position + Vector2(8 + (j % 10) * 9, 22 + (j / 10) * 10)


func _feld_mitte(gesamt_index: int) -> Vector2:
	return _feld(_karte_rect(), int(_karten_lage(gesamt_index)[1]))


func _male_marken(ci: Control) -> void:
	var r := _karte_rect()
	if not (modus == "perks" and _t < P_KARTEN + _p_zaehl() and _karte_von.size.x > 0.0):   # sonst fliegt sie gerade
		_male_stempelkarte(ci, r, _karten_anzeige())
	var gf := paul.gold_faktor if paul.spiel.phase == PaulModus.KAMPF else 1.0 + floorf(float(paul.spiel.budget) / Werte.PAUL_GOLD_SCHRITT) * Werte.PAUL_GOLD_JE * (1.0 + 0.5 * int(paul.perks.get("goldkugeln", 0)))
	if gf > 1.005:   # Goldene Munition: Kugel und Wert
		var y := r.end.y + 8
		ci.draw_rect(Rect2(Vector2(7, y - 2), Vector2(5, 3)), Color("7a5418"))
		ci.draw_rect(Rect2(Vector2(7, y - 2), Vector2(4, 2)), Color("c9952e"))
		ci.draw_rect(Rect2(Vector2(11, y - 1), Vector2(2, 1)), Color("ffd66b"))
		Stil.schreibe(ci, Vector2(16, y), tr("Goldene Munition +%d %%") % roundi((gf - 1.0) * 100.0), Stil.KLEIN, Stil.GOLD)


func _male_stempelkarte(ci: Control, r: Rect2, lage: Array) -> void:
	var s := int(lage[0])
	var m := int(lage[1])
	var ziel := PaulModus.marken_ziel_fuer(s)
	var gl := clampf(_karte_voll, 0.0, 1.0) * (0.6 + 0.4 * sin(_zeit * 12.0))
	ci.draw_colored_polygon(Stil.fase(r, 3.0), Color("150520", 0.92))
	ci.draw_colored_polygon(Stil.fase(r.grow(-1.0), 2.0), Color("4a3150").lerp(PERK_GOLD, gl))
	ci.draw_colored_polygon(Stil.fase(r.grow(-2.0), 1.0), Color("1b1a28"))
	Stil.schreibe(ci, r.position + Vector2(5, 8), tr("Paul · %s") % PaulModus.titel(s), Stil.KLEIN, PERK_GOLD)
	var zt := "%d/%d" % [m, ziel]
	Stil.schreibe(ci, Vector2(r.end.x - 5 - Stil.breite(zt, Stil.KLEIN), r.position.y + 8), zt, Stil.KLEIN, Color("b08fb0"))
	ci.draw_line(r.position + Vector2(4, 14), Vector2(r.end.x - 4, r.position.y + 14), Color("4a3150"))
	for j in ziel:
		var fm := _feld(r, j)
		if j < m:
			_briefmarke(ci, fm)
		else:   # leeres Feld
			var f := Rect2(fm - Vector2(3.5, 4), Vector2(7, 8))
			ci.draw_rect(f, Color("28153e"))
			ci.draw_rect(f, Color("4a3150"), false, 1.0)


func _male_markenflug(ci: Control) -> void:
	for f: Array in _markenflug:
		var k := clampf(1.0 - float(f[1]) / 0.55, 0.0, 1.0)
		var p: Vector2 = (f[0] as Vector2).lerp(_feld_mitte(int(f[2])), ease(k, 0.6)) + Vector2(0, -sin(k * PI) * 40.0)
		_briefmarke(ci, p.round(), roundf(lerpf(3.0, 1.0, k)))


func _male_stempel(ci: Control, s: Array) -> void:
	var alt := 1.9 - float(s[2])
	if alt < 0.0:
		return   # wartet auf den vorigen
	var st := int(s[4])
	var brennt := bool(s[3])
	var ein := _aus_ruck(clampf(alt / 0.25, 0.0, 1.0))
	var m := Vector2(60, 70).lerp(Vector2(320, 150), ein)
	var g := lerpf(0.25, 1.0, ein)
	var tint := Color.WHITE
	if alt > 1.3:   # weg: zurück in die Liste bzw. verkohlt nach unten
		var k := clampf((alt - 1.3) / 0.6, 0.0, 1.0)
		if brennt:
			m.y += k * k * 120.0
			tint = Color.WHITE.lerp(Color(0.25, 0.12, 0.1), k)
			tint.a = 1.0 - k
		else:
			m = m.lerp(Vector2(60, 70), ease(k, 2.0))
			g *= lerpf(1.0, 0.2, ease(k, 2.0))
			tint.a = 1.0 - k * 0.5
	elif brennt and alt > 0.6:
		tint = Color.WHITE.lerp(Color(0.55, 0.35, 0.3), (alt - 0.6) / 0.7)
	var r := Rect2(m - KARTE * g / 2.0, KARTE * g)
	r.position += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.0 * _ruck
	ci.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.35 * tint.a))
	if st < _akte.size():
		ci.draw_texture_rect(_akte[st], r, false, tint)
	if g > 0.95 and str(s[5]) != "":
		var p := Rect2(r.position + PAPIER.position, PAPIER.size)
		Stil.titel(ci, Vector2(p.position.x + 2, p.position.y + 10), str(s[5]), Stil.NORMAL, Color(TINTE, tint.a))
	if alt >= 0.12:   # Stempel knallt drauf
		var k := clampf((alt - 0.12) / 0.16, 0.0, 1.0)
		var name := str(s[0]).to_lower()
		var farbe: Color = s[1]
		_abdruck(ci, name, r.get_center() + Vector2(0, 4), -0.14, 3.0 * g, Color(farbe, k * tint.a), lerpf(2.2, 1.0, k), str(s[0]))
	if s.size() > 7 and PaulNachlauf.glocke(int(s[7])) and alt >= 0.28:   # Serie: „×4“, „×5“ … springt golden am Stempel auf
		_male_serie(ci, r.position + r.size * Vector2(0.86, 0.72), int(s[7]), g * lerpf(2.0, 1.0, _aus_ruck(clampf((alt - 0.28) / 0.22, 0.0, 1.0))), tint.a)


func _male_serie(ci: Control, mitte: Vector2, serie: int, groesse: float, a: float) -> void:
	var t := "×%d" % serie
	var links := Vector2(-Stil.titel_breite(t, 22) / 2.0, 0.0)
	Stil.ebene = Transform2D(-0.14, Vector2.ONE * groesse, 0.0, mitte)
	ci.draw_set_transform_matrix(Stil.ebene)
	for v: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5), Vector2(1.5, 2.5)]:
		Stil.titel(ci, links + v, t, 22, Color(Color("5a3a10"), a))
	Stil.titel(ci, links, t, 22, Color(PERK_GOLD, a))
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)


## Stempelabdruck `name` (weiße Tinte im Bild, hier gefärbt) um `mitte`, gedreht, `bildpunkt` Bildschirmpixel je
## Bildpunkt, `groesse` für das Aufknallen. Fehlt das Bild, steht der Text in der Schrift.
## `text`: was in einer anderen Sprache statt des (deutschen) Bildes steht.
func _abdruck(ci: Control, name: String, mitte: Vector2, drehung: float, bildpunkt: float, farbe: Color, groesse: float = 1.0, text: String = "") -> void:
	var deutsch := TranslationServer.get_translation_object(TranslationServer.get_locale()) == null   # Bilder sind deutsch
	var tex: Texture2D = _stempel_bild.get(name) if deutsch or text == "" else null
	Stil.ebene = Transform2D(drehung, Vector2.ONE * groesse, 0.0, mitte)
	ci.draw_set_transform_matrix(Stil.ebene)
	if tex != null:
		var g := tex.get_size() * bildpunkt / Stil.skala()
		ci.draw_texture_rect(tex, Rect2(-g / 2.0, g), false, farbe)
	else:
		Stil.schreibe_mittig(ci, Vector2.ZERO, (text if text != "" else name).to_upper(), Stil.GROSS if bildpunkt >= 2.0 else Stil.KLEIN, farbe)
	Stil.ebene = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Stil.ebene)


func _muenze(ci: Control, m: Vector2) -> void:
	ci.draw_circle(m, 4.0, Color("7a5418"))
	ci.draw_circle(m, 3.0, Color("c9952e"))
	ci.draw_circle(m + Vector2(-1, -1), 1.5, Color("ffd66b"))


func _knopf(ci: Control, r: Rect2, text: String, aktion: Callable, farbe: Color) -> void:
	var ueber := r.has_point(_flaeche.get_local_mouse_position())
	Stil.holo_feld(ci, r, ueber, Color("8a5cff"), farbe)
	Stil.schreibe_mittig(ci, r.get_center(), text, Stil.KLEIN, Color.WHITE if ueber else farbe)
	_knoepfe.append([r, aktion])


func _funke(m: Vector2, farbe: Color, kraft: float) -> void:
	_teilchen.append([m, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.3, 1.0) * kraft, randf_range(0.4, 0.9), farbe, 2.0])


# ------------------------------------------------------------------ Eingabe

func _eingabe(event: InputEvent) -> void:
	event = TafelKlick.beim_loslassen(event)
	if event is InputEventMouseMotion:
		var p := (event as InputEventMouseMotion).position
		_hover = -1
		if modus == "koffer":
			for i in paul.angebot.size():
				if _karten_rect(i).has_point(p):
					_hover = i
		elif modus == "perks":
			for i in paul.perk_angebot.size():
				if _perk_rect(i, 1.0).grow(4).has_point(p):
					_hover = i
		elif modus == "gabel":
			for i in 2:
				if gabel.rect(i).has_point(p):
					_hover = i
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and modus != "":
			if modus != "gabel":   # die Gabelung schließt nur eine Wahl oder „Später wählen“
				zu()
			_flaeche.accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		for i in range(_knoepfe.size() - 1, -1, -1):
			var k: Array = _knoepfe[i]
			if (k[0] as Rect2).has_point(mb.position):
				(k[1] as Callable).call()
				_flaeche.accept_event()
				return
		if modus == "":
			_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			if modus == "bau" and not _bau_rect().has_point(mb.position):   # Klick neben die Bau-Tafel schließt sie
				zu()
			_flaeche.accept_event()
