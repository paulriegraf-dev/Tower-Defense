class_name Erfolge
extends CanvasLayer
## Erfolge (18.11.2026): ein heimliches Tutorial – sie lenken auf Mechaniken, die man sonst übersieht.
## Die Liste steht hier, was freigeschaltet ist, im Profil (user://profil.json, Schlüssel „erfolge“).
## Freischalten: Erfolge.melde("id"). Im Spiel geht das über main.gd erfolg(), das die Sandbox ausnimmt.
## Beim Freischalten: Einblendung oben mit Symbol und ein Ton (Ebene am Wurzelknoten, übersteht den Szenenwechsel).
## Belohnungen (18.11., Paul): kommen später. Jeder Eintrag hat dafür das Feld „belohnung“ (leer = keine),
## ausgegeben wird sie in _gib_belohnung().

const Stil := preload("res://scripts/ui/ui_stil.gd")
const ANZEIGE_SEK := 4.5
const TON := "ui-achievement"

## 23 Erfolge quer durch den Inhalt – je Modus und größerem System einer, Kleinkram raus.
## Entfernte IDs (formenlehre, einsamer_posten, letzter_moment, doppelt_haelt, aufgespiesst, feldlazarett, kuppelschlag,
## fester_platz, sparfuchs, doppelgaenger, von_hinten) bleiben im Profil liegen, werden aber weder gezeigt noch gezählt;
## melde() übergeht sie. IDs, an denen etwas hängt (aufgestellt, gegenangriff, baumeister, ausbilder,
## deutscher_sparer), bleiben gleich.
const LISTE: Array[Dictionary] = [
	# Normalmodus
	## schaltet den Brakk-Mode im Startmenü frei (Profil.brakk_modus_frei); der Phantom-Modus hängt an „gegenangriff“
	{"id": "aufgestellt", "name": "Zur Stelle", "text": "Brakk einmal in einer Partie aufgestellt – der Brakk-Modus ist frei.", "symbol": "brakk", "versteckt": false, "belohnung": ""},
	{"id": "gegenangriff", "name": "Gegenangriff", "text": "Das HQ des Gegners in Runde 20 zerstört.", "symbol": "play", "versteckt": false, "belohnung": ""},
	## drei Erfolge, die Anführer freischalten (anfuehrer.gd)
	{"id": "baumeister", "name": "Baumeister", "text": "In einer Partie alle fünf Formtürme gebaut, einen davon auf Stufe 3.", "symbol": "turm", "versteckt": false, "belohnung": ""},
	{"id": "ausbilder", "name": "Ausbilder", "text": "Tutorial abgeschlossen und mit mindestens 6 Fabriken gewonnen, eine davon auf Stufe 3.", "symbol": "fabrik", "versteckt": false, "belohnung": ""},
	{"id": "deutscher_sparer", "name": "Deutscher Sparer", "text": "Eine Runde mit mindestens 1250 Budget begonnen und sie ohne Lebensverlust überstanden.", "symbol": "muenze", "versteckt": false, "belohnung": ""},
	{"id": "zurueckgeholt", "name": "Zurückgeholt", "text": "Einen eingenommenen Checkpoint zurückerobert.", "symbol": "wall", "versteckt": false, "belohnung": ""},
	{"id": "plopparade", "name": "Plopparade", "text": "Drei PliPlops zugleich auf dem Feld (Normalmodus).", "symbol": "turm", "versteckt": false, "belohnung": ""},
	{"id": "seite_an_seite", "name": "Seite an Seite", "text": "Mit Sonde 7 als Anführer eine Partie im Normalmodus gewonnen.", "symbol": "herz", "versteckt": false, "belohnung": ""},
	{"id": "auftragsserie", "name": "Pauls Liebling", "text": "Sechs Aufträge von Paul in Folge erfüllt.", "symbol": "buch", "versteckt": false, "belohnung": ""},
	{"id": "elitejaeger", "name": "Elitejäger", "text": "Den Boss einer Elitewelle besiegt.", "symbol": "panzer", "versteckt": false, "belohnung": ""},
	{"id": "unberuehrt", "name": "Unberührt", "text": "In Runde 20 kein Leben verloren und gewonnen.", "symbol": "herz", "versteckt": true, "belohnung": ""},
	{"id": "ohne_fabrik", "name": "Ohne Nachschub", "text": "Gewonnen, ohne eine Fabrik zu bauen (Batterien zählen nicht).", "symbol": "fabrik", "versteckt": true, "belohnung": ""},
	# Phantom-Modus
	{"id": "spiegelbild", "name": "Spiegelbild", "text": "Dein erstes Phantom hochgeladen.", "symbol": "buch", "versteckt": false, "belohnung": ""},
	{"id": "einbrecher", "name": "Einbrecher", "text": "Deinen ersten Phantom-Angriff gewonnen.", "symbol": "raster", "versteckt": false, "belohnung": ""},
	{"id": "bollwerk", "name": "Bollwerk", "text": "Deine Verteidigung hat einen fremden Angriff aufgehalten.", "symbol": "wall", "versteckt": false, "belohnung": ""},
	{"id": "spitze", "name": "Spitze", "text": "Platz 1 in einer Rangliste.", "symbol": "balken", "versteckt": false, "belohnung": ""},
	# Brakk-Modus
	{"id": "classic", "name": "Brakk Classic", "text": "Eine Partie im Brakk-Modus gewonnen.", "symbol": "brakk", "versteckt": false, "belohnung": ""},
	{"id": "kommandant", "name": "Kommandant", "text": "Brakk hat insgesamt 500 Gegner erledigt.", "symbol": "brakk", "versteckt": false, "belohnung": ""},
	{"id": "bossbezwinger", "name": "Bossbezwinger", "text": "Auf der Flucht einen Boss besiegt (Brakk-Modus).", "symbol": "panzer", "versteckt": false, "belohnung": ""},
	## Befehl 24 (Brakk-Mode Rogue) – versteckt, gesperrt steht statt der Bedingung eine Anspielung („tipp“)
	{"id": "befehl24", "name": "Befehl 24", "text": "Vom eigenen Rat zum Verräter erklärt – und die Flucht angetreten (Brakk-Modus).", "symbol": "brakk", "versteckt": true, "belohnung": "",
		"tipp": "Wer zu oft gewinnt, wird dem Rat unheimlich …"},
	{"id": "ueberlaeufer", "name": "Der Feind meines Feindes", "text": "Mit den Myriaden das Technoclan-HQ zerstört – das geheime Ende von Befehl 24.", "symbol": "raster", "versteckt": true, "belohnung": "",
		"tipp": "1110000 100 010010 1000 1011101010110 01 001"},
	# Editor und Herausforderungen
	{"id": "kartenbauer", "name": "Kartenbauer", "text": "Eine eigene Karte im Editor gebaut und gespielt.", "symbol": "raster", "versteckt": false, "belohnung": ""},
	{"id": "herausgefordert", "name": "Herausgefordert", "text": "Eine Herausforderung oder ein Szenario gewonnen.", "symbol": "play", "versteckt": false, "belohnung": ""},
]
## Schwellen der neuen Erfolge
const AUSBILDER_FABRIKEN := 6        # so viele Fabriken beim Sieg (Pilotenfabriken zählen nicht)
const SPARER_BUDGET := 1250          # mit so viel Budget eine Runde beginnen und sie ohne Lebensverlust überstehen (8.12., Paul; vorher 1000 + Sieg)
const KOMMANDANT_KILLS := 500        # so viele Gegner muss Brakk insgesamt erledigen (vorher 50)
const PLOPPARADE_ZAHL := 3           # so viele PliPlops zugleich
const SERIE_AUFTRAEGE := 6           # so viele Aufträge von Paul in Folge

static var _ebene: Erfolge = null
var _schlange: Array[Dictionary] = []
var _seit := -1.0
var _flaeche: Control


static func eintrag(id: String) -> Dictionary:
	for e: Dictionary in LISTE:
		if str(e["id"]) == id:
			return e
	return {}


static func anzahl() -> int:
	return LISTE.size()


static func freigeschaltet() -> int:
	var n := 0
	for e: Dictionary in LISTE:
		if Profil.hat_erfolg(str(e["id"])):
			n += 1
	return n


## Schaltet einen Erfolg frei (einmalig). Zeigt die Einblendung und gibt die Belohnung, falls es eine gibt.
static func melde(id: String) -> void:
	var e := eintrag(id)
	if e.is_empty() or not Profil.setze_erfolg(id):
		return
	_gib_belohnung(e)
	_zeige(e)


## Dieselbe Einblendung für andere Rückmeldungen (Entwicklercodes): eigener Titel statt „Erfolg: …“.
static func einblendung(titel: String, text: String, symbol: String) -> void:
	_zeige({"titel": titel, "text": text, "symbol": symbol})


static func _zeige(e: Dictionary) -> void:
	var baum := Engine.get_main_loop() as SceneTree
	if baum == null or baum.root == null or DisplayServer.get_name() == "headless":
		return
	if _ebene == null or not is_instance_valid(_ebene):
		_ebene = Erfolge.new()
		baum.root.add_child.call_deferred(_ebene)
	_ebene._schlange.append(e)


## Platzhalter (18.11.): Hier kommen später Belohnungen hin (z. B. Farben, Abzeichen, Budget zum Start).
static func _gib_belohnung(e: Dictionary) -> void:
	if str(e.get("belohnung", "")) == "":
		return
	print("Erfolg %s: Belohnung „%s“ ist noch nicht eingebaut." % [e["id"], e["belohnung"]])


func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	HinterMenue.an(self)
	_flaeche = Control.new()
	_flaeche.size = Vector2(640, 360)
	_flaeche.scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	Bildflaeche.mittig(_flaeche)
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flaeche.draw.connect(_male)
	add_child(_flaeche)


func _process(delta: float) -> void:
	if HinterMenue.verdeckt(self):
		return   # wartet hinter Pause und Übersicht, die Anzeigezeit steht
	if _seit < 0.0:
		if _schlange.is_empty():
			return
		_seit = 0.0
		Ton.spiele(self, "modus_frei" if "freigeschaltet" in str((_schlange[0] as Dictionary).get("titel", "")) else TON)
	_seit += delta / maxf(Engine.time_scale, 0.01)
	if _seit >= ANZEIGE_SEK:
		_schlange.pop_front()
		_seit = -1.0
	_flaeche.queue_redraw()


func _male() -> void:
	if _seit < 0.0 or _schlange.is_empty():
		return
	var e: Dictionary = _schlange[0]
	# schmale Holo-Tafel, fällt schwer von oben ein und federt nach; am Ende kurz hoch und weg
	var fall := UiBewegung.schwer(_seit)
	var weg := UiBewegung.zu(_seit - (ANZEIGE_SEK - UiBewegung.ZU))
	var a := minf(clampf(_seit / 0.1, 0.0, 1.0), weg)
	var titel := tr(str(e["titel"])) if e.has("titel") else tr("Erfolg: %s") % tr(str(e["name"]))   # auch Codes
	var text := tr(str(e["text"]))
	Stil.holo = true
	var tw := Stil.breite(titel, Stil.NORMAL)
	Stil.holo = false
	var h := 40.0
	var w := ceilf(maxf(tw, Stil.breite(text, Stil.KLEIN)) + 60.0)
	var r := Rect2(Vector2(roundf((640.0 - w) / 2.0), roundf(lerpf(-h - 8.0, 44.0, fall) - 8.0 * (1.0 - weg))), Vector2(w, h))
	var u := Stil.holo_umriss(r, 8.0)
	_flaeche.draw_colored_polygon(u, Color(0.03, 0.02, 0.07, 0.7 * a))
	Stil.holo_tafel(_flaeche, r, a, _seit, false)
	u.append(u[0])
	_flaeche.draw_polyline(u, Color(Stil.GOLD, 0.8 * a), 1.0)   # Gold = Erfolge
	male_abzeichen(_flaeche, e, Vector2(r.position.x + 22.0, r.get_center().y), a, 32.0)
	Stil.holo = true
	Stil.schreibe(_flaeche, Vector2(r.position.x + 44.0, r.position.y + (13.0 if text != "" else 20.0)), titel, Stil.NORMAL, Color(Stil.GOLD, a))   # ohne zweite Zeile mittig
	Stil.holo = false
	Stil.schreibe(_flaeche, Vector2(r.position.x + 44.0, r.position.y + 28.0), text, Stil.KLEIN, Color(Stil.TEXT, a))


## Abzeichen je Erfolg – Motiv als Bild (PixelLab, Palette + Gold-Rampe) in zwei Fassungen:
## <id>.png 48 px (für das 64er-Abzeichen) und <id>_24.png (für das 32er), „unbekannt“ für gesperrte versteckte Erfolge.
const ABZEICHEN_PFAD := "res://assets/neu/ui/abzeichen/%s%s.png"
static var _abzeichen := {}


static func abzeichen_bild(id: String, klein: bool) -> Texture2D:
	var pfad := ABZEICHEN_PFAD % [id, "_24" if klein else ""]
	if not _abzeichen.has(pfad):
		_abzeichen[pfad] = load(pfad) as Texture2D if id != "" and ResourceLoader.exists(pfad) else null
	return _abzeichen[pfad]


## Abzeichen eines Erfolgs um `mitte` – Sechseck mit Holo-Rand (Code), darin das Motiv; `hoehe` in
## UI-Pixeln (Einblendung 32, Profil 30 mit Motiv 24), `motiv` = Motivgröße in UI-Pixeln (0 = 3/4 der Höhe), `an` = freigeschaltet (sonst gedämpft, versteckte zeigen das „?“).
## Das Motiv wird in ganzen Bildschirmpixeln je Bildpunkt gezeichnet (scharf). Fehlt das Bild: das alte Bausymbol.
static func male_abzeichen(ci: CanvasItem, e: Dictionary, mitte: Vector2, a: float = 1.0, hoehe: float = 32.0, an: bool = true, motiv: float = 0.0) -> void:
	var verborgen := not an and bool(e.get("versteckt", false))
	var sk := Stil.skala()
	var platz := (motiv if motiv > 0.0 else hoehe * 0.75) * sk   # Bildschirmpixel fürs Motiv; die Fassung, die in ganzen Pixeln am größten passt
	var gross := 48.0 * floorf(platz / 48.0) >= 24.0 * floorf(platz / 24.0)
	var tex := abzeichen_bild("unbekannt" if verborgen else str(e.get("id", "")), not gross)
	if tex == null and not verborgen and str(e.get("symbol", "")) == "brakk":   # Einblendungen ohne Abzeichen – Brakks Porträt statt des Sterns
		tex = load(Werte.NEU + "ui/brakk_frei.png")
	if tex == null:   # Rückfall: Bausymbol wie bisher
		if verborgen:
			Stil.schreibe_mittig(ci, mitte, "???", Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.5 * a))
		else:
			Stil.symbol(ci, str(e.get("symbol", "")), mitte, 2.0, Color(Stil.GOLD if an else Color(Stil.HOLO_TEXT, 0.35), a))
		return
	var m := (mitte * sk).round() / sk
	var h := roundf(hoehe)
	var sechs := Stil.sechseck(m, roundf(h * 0.87), h)
	ci.draw_colored_polygon(sechs, Color(0.07, 0.04, 0.15, 0.85 * a))
	var innen := Stil.sechseck(m, roundf(h * 0.87) - 4.0, h - 4.0)
	ci.draw_colored_polygon(innen, Color(Stil.HOLO, (0.16 if an else 0.08) * a))
	sechs.append(sechs[0])
	innen.append(innen[0])
	var rand := Stil.GOLD if an else Stil.HOLO_HELL
	ci.draw_polyline(sechs, Color(rand, (0.95 if an else 0.45) * a), 1.0)
	ci.draw_polyline(innen, Color(rand, (0.3 if an else 0.15) * a), 1.0)
	ci.draw_rect(Rect2(sechs[0] - Vector2(1, 1), Vector2(2, 2)), Color(Color.WHITE, (0.9 if an else 0.4) * a))   # heller Eckpunkt oben
	var bp := maxi(1, floori(platz / float(tex.get_width())))
	var farbe := Color(1, 1, 1, a) if an or verborgen else Color(0.5, 0.48, 0.6, 0.55 * a)
	Stil.bild(ci, tex, m, bp, farbe)
