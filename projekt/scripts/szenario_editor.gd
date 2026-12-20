class_name SzenarioEditor
extends Node
## Szenario-Editor (Startmenü → Sandbox → Szenario bauen). Läuft in main.gd als eigener Modus in der Draufsicht,
## ohne Wellen. 9.12. (Paul: Bauer verschlanken, B1–B4): Links die Holo-Leiste mit fünf Schritten – Spielart, Karte,
## Regeln, Wellen, Fertig – und einer festen Fußleiste (Prüf-Ampel, Rückgängig, Testen, Speichern). Härte-Stufen statt
## Zahlenwand (Feintuning aufklappbar), Wellenstil, Testen ab Runde X, Wirkungs-Überlagerung, Vorschaubild,
## geschätzte Schwierigkeit, Medaillen und Autor. Frühere Fassung (18.–20.11.) mit sechs Reitern:
##   Karte   – malen per Klick und Ziehen (Rechtsklick radiert): Fels, Wasser, Erdwall (vorgebaut), Mauer für
##             „Mauern fest“, Turm/Fabrik (vorgebaut), Basis, Checkpoint 1/2 (fest oder Bereich), Kartengröße.
##   Regeln  – Name, Beschreibung, Einführung, Startbudget, Startleben, Runden, erlaubte Bauten, Herausforderung.
##   Wellen  – eigene Welle je Runde im Taktikplaner (laufband.gd); Runden ohne Plan laufen mit der entworfenen Welle.
##   Datei   – prüfen, speichern (user://karten/), testen, laden, neu, exportieren; Import: Datei ins Fenster ziehen.
## Der Entwurf ist ein Karten-Wörterbuch wie karten/<name>.json (plus regeln, wellen, stand) und überlebt den
## Neuaufbau der Szene (Größenwechsel, Laden, „Szenario testen“ und zurück).

const Stil := preload("res://scripts/ui/ui_stil.gd")
const GROESSEN := [[20, 10], [28, 14], [36, 16]]
const RUNDEN := [8, 10, 15, 20]   # 8 für kurze Szenarien (Belagert)
const WERKZEUGE := [["fels", "Fels"], ["wasser", "Wasser"], ["wall", "Erdwall"], ["fest", "Mauer fest"],
	["turm", "Turm"], ["fabrik", "Fabrik"], ["basis", "Basis"], ["cp0", "Checkpoint 1"], ["cp1", "Checkpoint 2"], ["eingang", "Eingang"]]
## Gelände mit Wirkung – begehbar, mit Regeln (Werte, Abschnitt „Gelände mit Wirkung“)
const BODEN_WERKZEUGE := [["anhoehe", "Anhöhe"], ["sumpf", "Sumpf"], ["bruecke", "Brücke"], ["ruine", "Ruine"], ["wald", "Wald"], ["erz", "Erzader"], ["eis", "Eis"], ["minen", "Minenfeld"]]
const ZIEHEN := ["fels", "wasser", "wall", "fest", "anhoehe", "sumpf", "bruecke", "ruine", "wald", "erz", "eis", "minen"]   # diese Werkzeuge malen beim Ziehen weiter
const RUECKGAENGIG_MAX := 60
const TIPPS := {
	"fels": "Fels: für niemanden begehbar, nicht bebaubar, versperrt die Sicht.",
	"wasser": "Wasser: nicht begehbar, nicht bebaubar, Sicht frei.",
	"wall": "Erdwall der Karte: steht ab Runde 1, ausbaubar, nicht abreißbar.",
	"fest": "Mauer für die Herausforderung „Mauern fest“ (lila). Gilt nur, wenn diese Herausforderung läuft.",
	"turm": "Klick auf einen Erdwall der Karte: vorgebauter Turm (die Form der Wälle bestimmt die Art).",
	"fabrik": "Vorgebaute Fabrik. Nochmal klicken wechselt die Truppe.",
	"basis": "Klick setzt die Basis (3×2 Felder). Fest oder zufällig siehe unten.",
	"cp0": "Checkpoint 1 (näher am Gegner). Fest: Klick. Bereich: Rechteck ziehen.",
	"cp1": "Checkpoint 2. Fest: Klick. Bereich: Rechteck ziehen.",
	"eingang": "Eingang: Klick auf ein Randfeld (auch oben, unten, rechts). Höchstens 2 – die Gegner teilen sich auf. Ohne Eingang kommen sie wie gewohnt aus der ganzen Zone. Rechtsklick entfernt.",
	"anhoehe": "Anhöhe: +1 Reichweite für Truppen, Stellungen und Türme darauf – auch für Gegner. Bebaubar.",
	"sumpf": "Sumpf: Gegner und Truppen laufen mit 70 % Tempo (mit Frost nie unter 45 %). Nicht bebaubar.",
	"bruecke": "Brücke: nur auf Wasser. Begehbar, nicht bebaubar – ein Durchgang, den niemand zumauert.",
	"ruine": "Ruine: Truppen darauf nehmen 25 % weniger Fernschaden. Nur Erdwälle, die kosten dort 5.",
	"wald": "Wald: versperrt die Sicht wie Fels (hinein geht). Truppen darin sieht eine Sphäre erst aus 2 Feldern. Nicht bebaubar.",
	"erz": "Erzader: Fabrik oder Turm darauf bringt +10 Budget je Runde.",
	"eis": "Eis: Gegner und Truppen laufen mit 125 % Tempo. Bebaubar.",
	"minen": "Minenfeld: Der erste Gegner darauf nimmt einmal 40 Schaden; zur nächsten Runde liegt die Mine wieder. Nicht bebaubar.",
}
const FABRIK_TRUPPEN := ["technogunner", "scharfschuetze", "plasmawerfer"]
const FEHLER_FARBE := Color("ff3b3b")
const FEST_FARBE := Color("b07cff")

static var entwurf: Dictionary = {}     # die Karte, an der gerade gebaut wird
static var datei := ""                   # Name unter user://karten/ (ohne .json); "" = noch nie gespeichert
static var letzter_reiter := "spielart"   # der Editor öffnet im zuletzt benutzten Reiter; 9.12.: Schritte
static var test_runde := 1               # „Testen ab Runde X“ (main._normales_spiel springt dorthin)
static var letzter_test: Dictionary = {} # Ergebnis des letzten Tests {sieg, runde, leben, max_leben}
static var testet := false               # läuft gerade „Szenario testen“? Dann führt „Hauptmenü“ zurück in den Editor

var spiel: Node
var _leiste: ModLeiste
var _ebene: CanvasLayer
var _marken: Marken
var _reiter := "karte"
var _sz_ansicht := "vorlagen"           # Reiter Szenarien – vorlagen / eigene / schrauben
var _werkzeug := "fels"
var _strich := 0                         # 1 = malt, -1 = radiert, 0 = nichts
var _letzte := Karte.KEINE
var _bereich_von := Karte.KEINE          # Checkpoint-Bereich: Ecke, an der das Ziehen begann
var _bereich_bis := Karte.KEINE
var _mauern_fest: Dictionary = {}        # Feld -> true
var _fehler: Dictionary = {}             # Feld -> true (rot auf der Karte)
var _meldungen: PackedStringArray = []
var _geprueft := false
var _ok := false
var _runde := 1
var _plaene: Dictionary = {}             # Runde -> Trupps (der Taktikplaner bearbeitet diese Listen direkt)
var _text_ebene: CanvasLayer = null
var _text_uebernehmen: Callable          # „Fertig“ des offenen Textfensters (auch Strg+Enter)
var _symmetrie := false                  # Symmetrie-Pinsel – malt gespiegelt an der Mittelzeile mit
var _rueckgaengig: Array[String] = []    # frühere Stände des Entwurfs (JSON), der letzte = vor dem letzten Schritt
var _live := true                        # nach einer Änderung die Wege neu prüfen (Ampel, rote Felder)
var _boden_offen := false                # Werkzeuge „Gelände mit Wirkung“ aufgeklappt
var _feintuning := false                 # Zahlen unter „Härte“ aufgeklappt
var _ueberlagerung := false              # Wirkungen der Felder auf der Karte zeigen
var _gespeichert_stand := ""             # JSON beim letzten Speichern (ungespeichert = anders)
var _stand_merken := false
var _leiste_zu := false                  # Leiste eingeklappt – die Karte bekommt die ganze Breite ([Tab])
var _werkbank: Werkbank
var _status: Statuszeile
var _aufklapper: Aufklapper


# ------------------------------------------------------------ Entwurf (statisch, überlebt den Szenenwechsel)

static func neuer_entwurf(spalten: int = 28, zeilen: int = 14) -> Dictionary:
	var d := Werte.karten_vorlage(spalten, zeilen)
	d["regeln"] = {"start_budget": Werte.STANDARD_BUDGET, "start_leben": Werte.STANDARD_LEBEN, "runden": Werte.STANDARD_RUNDEN,
		"bauten": {}, "herausforderung": "", "einfuehrung": "", "anfuehrer": ""}   # anfuehrer "" = frei wählbar
	d["wellen"] = {}
	d["stand"] = {}
	return d


## Vor dem Aufbau der Karte (main._ready): den Entwurf als aktuelle Karte einstellen.
static func uebernimm() -> void:
	if entwurf.is_empty():
		entwurf = neuer_entwurf()
	Werte.karte_gross = true
	Werte.uebernimm_karte("editor", entwurf)
	Werte.KARTE_STAND = {}   # vorgebaute Türme/Fabriken stellt der Editor selbst hin (_setze_stand)
	Werte.KARTE_BASIS_FEST = true
	Werte.KARTE_CP_FEST = true
	# der Editor arbeitet in der Draufsicht. Nur die Schalter umstellen, nicht Werte.grafik – sonst würde
	# die nächste gespeicherte Einstellung (z. B. bei „Szenario testen“) HD-2D dauerhaft abschalten.
	if Werte.grafik_hd:
		Werte.grafik_hd = false
		Werte.grafik_neu = true


## Name für eine neue Datei: eigen_<name>, bei Gleichstand mit Zahl.
static func freier_name(titel: String) -> String:
	var kurz := ""
	for c in titel.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			kurz += c
		elif c in ["ä", "ö", "ü", "ß"]:
			kurz += {"ä": "ae", "ö": "oe", "ü": "ue", "ß": "ss"}[c]
		elif not kurz.ends_with("_"):
			kurz += "_"
	kurz = kurz.strip_edges().trim_suffix("_").trim_prefix("_").left(24)
	if kurz == "":
		kurz = "szenario"
	var kname := "eigen_" + kurz
	var n := 2
	while FileAccess.file_exists(Werte.EIGENE_KARTEN + kname + ".json"):
		kname = "eigen_%s_%d" % [kurz, n]
		n += 1
	return kname


static func speichere_datei(kname: String, d: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Werte.EIGENE_KARTEN))
	var f := FileAccess.open(Werte.EIGENE_KARTEN + kname + ".json", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	return true


## Import (Datei ins Fenster gezogen, auch im Browser): prüfen und als eigene Karte ablegen. Gibt den Namen zurück
## (leer = ging nicht; `grund` bekommt dann den Grund).
static func importiere(pfad: String, grund: Array) -> String:
	if not pfad.to_lower().ends_with(".json"):
		grund.append(Sprache.t("Nur .json-Dateien (Export aus dem Szenario-Editor)."))
		return ""
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	if not (d is Dictionary):
		grund.append(Sprache.t("Die Datei ist keine Karte."))
		return ""
	var fehler := Werte.karte_gueltig(d)
	if fehler != "":
		grund.append(Sprache.t("Die Karte lässt sich nicht laden: %s") % fehler)
		return ""
	var kname := freier_name(str((d as Dictionary).get("name", "import")))
	if not speichere_datei(kname, d):
		grund.append(Sprache.t("Speichern ging nicht."))
		return ""
	return kname


# ------------------------------------------------------------ Aufbau

func einrichten(s: Node) -> void:
	spiel = s
	_mauern_fest = {}
	for z: Vector2i in Werte.MAUERN_FEST:
		_mauern_fest[z] = true
	_plaene = {}
	for nr: int in Werte.KARTE_WELLEN:
		_plaene[nr] = (Werte.KARTE_WELLEN[nr] as Array).duplicate(true)
	var karte: Karte = spiel.karte
	karte.cp_aktiv = false
	karte.cp_route = true
	spiel.setze_checkpoints(entwurf["checkpoints"])
	karte.basis = Werte.BASIS_ZELLE
	var st: Variant = entwurf.get("stand", {})
	if st is Dictionary and not (st as Dictionary).is_empty():
		spiel._setze_stand(st)
	spiel.setze_kartenmauern()
	karte.aktualisiere_pfad()
	spiel._hud.visible = false
	spiel.budget = 0
	_ebene = CanvasLayer.new()
	_ebene.layer = 20
	add_child(_ebene)
	_leiste = ModLeiste.new()
	_leiste.inhalt = _baue_leiste
	_leiste.vor_klick = _merke_stand   # jeder Klick in der Leiste ist ein Schritt für „Rückgängig“
	_leiste.breite = LEISTE_B
	_leiste.fuss = _baue_fuss
	_reiter = letzter_reiter if SCHRITTE.any(func(e: Array) -> bool: return e[0] == letzter_reiter) else "spielart"
	_leiste.oben = 6.0
	_ebene.add_child(_leiste)
	var streifen := Meldung.new()
	streifen.spiel = spiel
	_ebene.add_child(streifen)
	_marken = Marken.new()
	_marken.ed = self
	_marken.z_index = 50
	spiel.add_child(_marken)
	# Vorgabe Paul: Kartenfläche rechts gestalten – Werkbank hinter der Karte (Bauplan-Raster, Rahmen, Koordinaten),
	# Statuszeile unter der Karte, Knopf zum Aufklappen der Leiste
	_werkbank = Werkbank.new()
	_werkbank.ed = self
	_werkbank.z_index = -100
	spiel.add_child(_werkbank)
	_status = Statuszeile.new()
	_status.ed = self
	_ebene.add_child(_status)
	_aufklapper = Aufklapper.new()
	_aufklapper.ed = self
	_ebene.add_child(_aufklapper)
	var lb: Laufband = spiel._laufband
	lb.ohne_budget = true
	lb.visible = false
	spiel.get_window().files_dropped.connect(_dateien_fallen)
	_stand_merken = datei != ""   # im ersten Bild den geladenen Stand als „gespeichert“ merken
	spiel.melde(tr("Szenario-Bauer: links Schritt für Schritt – 1 Spielart, 2 Karte malen (Rechtsklick radiert), 3 Regeln, 4 Wellen, 5 Fertig. Mausrad über der Leiste blättert."), 8.0)


func _exit_tree() -> void:
	if spiel != null and spiel.get_window().files_dropped.is_connected(_dateien_fallen):
		spiel.get_window().files_dropped.disconnect(_dateien_fallen)


func _process(_delta: float) -> void:
	var kam: Kamera2D = spiel.kamera_2d
	if kam != null and kam.sicht_links == 0.0:
		_kamera_einpassen(true)
	var lb: Laufband = spiel._laufband
	if _reiter != "wellen" and lb.visible:
		lb.visible = false
	lb.fenster_links = 8.0 if _leiste_zu else LEISTE_B + 10.0   # Fenster des Taktikplaners nicht unter der Leiste
	_leiste.unten = (Laufband.HOEHE - Laufband.RAHMEN_R.position.y + 4.0) if lb.visible else 6.0   # der Taktikplaner unten bleibt frei
	_leiste.visible = _text_ebene == null and not _leiste_zu
	if _stand_merken:
		_stand_merken = false
		_sammle()
		_gespeichert_stand = JSON.stringify(entwurf)
	if _live and _strich == 0:
		_live = false
		pruefe(false)   # Ampel und rote Felder immer aktuell (nicht erst auf Knopfdruck)


## Die Karte neben der Leiste (oder eingeklappt: über die ganze Breite) einpassen. Oben bleibt Platz für die Meldung,
## unten für die Statuszeile, rechts für den Zoom-Regler.
func _kamera_einpassen(sofort: bool = false) -> void:
	var kam: Kamera2D = spiel.kamera_2d
	if kam == null:
		return
	kam.sicht_links = 40.0 if _leiste_zu else (LEISTE_B + 14.0) * Stil.UI_SKALA
	kam.sicht = Vector2(1280.0 - kam.sicht_links - 72.0, 540.0)   # oben Meldung und Spaltennummern, unten die Statuszeile
	kam._ziel_zoom = kam._ganz()
	if sofort:
		kam.zoom = Vector2.ONE * kam._ziel_zoom


func _leiste_umschalten() -> void:
	_leiste_zu = not _leiste_zu
	Ton.spiele(self, "ui-fenster-zu" if _leiste_zu else "ui-fenster-auf")
	_kamera_einpassen()


# ------------------------------------------------------------ Leiste

const LEISTE_B := 220.0
const SCHRITTE := [["spielart", "Spielart"], ["karte", "Karte"], ["regeln", "Regeln"], ["wellen", "Wellen"], ["fertig", "Fertig"]]
const VORLAGEN_EXTRA := ["szenario_order24"]   # neben Werte.SZENARIEN (die stehen auch im Startmenü)
## Werkzeuge in Gruppen, mit Farbmarke wie auf der Karte
const WEG_WERKZEUGE := [["basis", "Basis", Color("7fe0ff")], ["cp0", "Checkpoint 1", Color("ffd34d")], ["cp1", "Checkpoint 2", Color("7fe0ff")], ["eingang", "Eingang", Color("e08a4f")]]
const GELAENDE_WERKZEUGE := [["fels", "Fels", Color("7a7064")], ["wasser", "Wasser", Color("2b5d8a")]]
const BAU_WERKZEUGE := [["wall", "Erdwall", Color("8d9cb0")], ["fest", "Mauer fest", Color("b07cff")], ["turm", "Turm", Color("8a5cff")], ["fabrik", "Fabrik", Color("c9a8ff")]]
const BODEN_FARBEN := {"anhoehe": Color("b9ad6a"), "sumpf": Color("3d4a2c"), "bruecke": Color("8a6239"), "ruine": Color("8d8a96"), "wald": Color("244a26"),
	"erz": Color("c98a3d"), "eis": Color("cfe9f5"), "minen": Color("6b3b3b")}
## Spielarten (Regelpaket „modus“)
const SPIELARTEN := [["normal", "Verteidigung", "Draufsicht wie „Spielen“: Fabriken, Türme, Wälle – halte die Runden.", "res://assets/neu/ui/bau_turm.png"],
	["brakk", "Brakk-Modus", "Ego-Sicht: du spielst Brakk selbst, Runde für Runde gegen gebündelte Trupps.", "res://assets/neu/ui/brakk_frei.png"],
	["rogue", "Befehl 24", "Ego-Sicht: allein gegen den Technoclan überleben (baut auf der Vorlage Befehl 24 auf).", "res://assets/neu/befehl24/befehl.png"]]


func _baue_leiste(l: ModLeiste) -> void:
	l.breite = LEISTE_B
	l.kopf(tr("Szenario-Bauer · %s") % str(entwurf.get("name", "")).left(20), _leiste_umschalten)
	var schritte: Array = []
	for e: Array in SCHRITTE:
		var fertig := false
		match e[0]:
			"karte":
				fertig = _ok_wege()
			"fertig":
				fertig = datei != "" and not _ungespeichert()
		schritte.append([e[0], tr(str(e[1])), fertig])
	l.reiter(schritte, _reiter, _zeige_reiter)
	match _reiter:
		"spielart":
			_leiste_spielart(l)
		"karte":
			_leiste_karte(l)
		"regeln":
			_leiste_regeln(l)
		"wellen":
			_leiste_wellen(l)
		"fertig":
			_leiste_fertig(l)


## feste Fußleiste – Ampel (Klick: zur Karte, erstes Problem als Meldung), Rückgängig, Testen, Speichern.
func _baue_fuss(l: ModLeiste) -> void:
	var probleme := _wege_meldungen()
	l.ampel(probleme.is_empty(), tr("Spielbar: alle Wege führen zur Basis") if probleme.is_empty() else (tr("1 Problem") if probleme.size() == 1 else tr("%d Probleme") % probleme.size()) + " – " + tr("zeigen"), func() -> void:
		if not probleme.is_empty():
			_zeige_reiter("karte")
			spiel.melde(probleme[0], 6.0))
	l.knoepfe([[tr("Rückgängig"), _zuruck, Stil.LEUCHT if not _rueckgaengig.is_empty() else Stil.TEXT_BLASS], [tr("Testen"), _testen, Stil.GOLD], [tr("Speichern") + ("*" if _ungespeichert() else ""), _speichern]])


## Chips-Liste mit übersetzter Beschriftung (Feld 1); die Tabellen selbst bleiben deutsch.
func _tr_liste(liste: Array) -> Array:
	var aus: Array = []
	for e: Array in liste:
		var k := e.duplicate()
		k[1] = tr(str(k[1]))
		aus.append(k)
	return aus


func _zeige_reiter(r: String) -> void:
	Ton.spiele(self, "reiter")
	_reiter = r
	letzter_reiter = r
	if r == "wellen" and _modus() != "rogue":
		_zeige_plan()


func _modus() -> String:
	return str(entwurf["regeln"].get("modus", "normal"))


# ------------------------------------------------------------ Schritt 1: Spielart (9.12., B1)

func _leiste_spielart(l: ModLeiste) -> void:
	l.abschnitt(tr("Was willst du bauen?"))
	var m := _modus()
	for sa: Array in SPIELARTEN:
		l.wahl(tr(str(sa[1])), tr(str(sa[2])), str(sa[3]), m == sa[0], _setze_spielart.bind(str(sa[0])), LICHT_FARBE if sa[0] == "normal" else Stil.KUPFER)
	if m != "rogue":
		l.abschnitt(tr("Kartengröße"))
		var liste: Array = []
		for g: Array in GROESSEN:
			liste.append(["%dx%d" % g, "%d×%d" % g])
		l.chips(liste, "%dx%d" % [Werte.SPALTEN, Werte.ZEILEN], _frage_groesse)
	l.abschnitt(tr("Anfangen"))
	l.knopf(tr("Leere Karte"), _frage_neu)
	var vorlagen: Array = []
	for kn: String in Werte.SZENARIEN + VORLAGEN_EXTRA:
		var k := Werte.karten_daten(kn)
		var km := str((k.get("regeln", {}) as Dictionary).get("modus", "normal")) if k.get("regeln", {}) is Dictionary else "normal"
		if km == m or (m == "normal" and km == ""):
			vorlagen.append(kn)
	if not vorlagen.is_empty():
		l.text(tr("Oder eine Vorlage – sie öffnet sich als neues eigenes Szenario:"))
		for kn: String in vorlagen:
			var k := Werte.karten_daten(kn)
			var kt := k.duplicate()   # mitgelieferte Vorlage: Name und Beschreibung übersetzt (eigene Karten nicht)
			kt["name"] = tr(str(k.get("name", kn)))
			kt["beschreibung"] = tr(str(k.get("beschreibung", ""))) if str(k.get("beschreibung", "")) != "" else ""
			l.kachel(str(kt["name"]), _satz(kt), kurzzeilen(k), _frage_vorlage.bind(kn))
	var eigene := Werte.eigene_karten()
	if not eigene.is_empty():
		l.abschnitt(tr("Weiterbauen"), Stil.GOLD)
		l.text(tr("Klick lädt · Rechtsklick löscht"))
		for kn: String in eigene:
			var k := Werte.karten_daten(kn)
			l.kachel(str(k.get("name", kn)), _satz(k), kurzzeilen(k), _frage_laden.bind(kn), kn == datei, vorschau(kn), _frage_loeschen.bind(kn))
	l.text(tr("Import: eine exportierte .json-Datei ins Fenster ziehen."))


const LICHT_FARBE := Color("7fe0ff")


## Spielart wechseln: Verteidigung und Brakk-Modus nur über das Regelpaket; Befehl 24 baut auf seiner Vorlage auf.
func _setze_spielart(m: String) -> void:
	var r: Dictionary = entwurf["regeln"]
	if m == _modus():
		return
	if m == "rogue":
		spiel.add_child(ModLeiste.Tafel.new(tr("Befehl 24"), tr("Befehl 24 baut auf seiner Vorlage auf (Technoclan-Fabriken, Jagdtrupps, eigene Regeln). Die Vorlage öffnen? Nicht gespeicherte Änderungen gehen verloren."),
			[[tr("Öffnen"), func() -> void:
				_oeffne(VORLAGEN_EXTRA[0])
				datei = ""
				entwurf["name"] = str(entwurf.get("name", "Befehl 24")) + " (eigene)"], [tr("Abbrechen"), Callable()]]))
		return
	r["modus"] = m
	r.erase("order24")
	if m == "brakk":
		r["anfuehrer"] = ""   # im Brakk-Modus spielt man Brakk (oder einen Helden mit Ego-Kit aus dem Startmenü)
	_geaendert()


# ------------------------------------------------------------ Schritt 2: Karte

func _leiste_karte(l: ModLeiste) -> void:
	l.abschnitt(tr("Wege und Ziele"))
	l.chips(_tr_liste(WEG_WERKZEUGE), _werkzeug, func(w: String) -> void: _werkzeug = w)
	l.chips([[true, tr("Basis fest")], [false, tr("Basis zufällig")]], bool(entwurf.get("basis_fest", false)), func(f: bool) -> void:
		entwurf["basis_fest"] = f
		_geaendert())
	l.chips([[true, tr("Checkpoints fest")], [false, tr("Checkpoint-Bereich")]], bool(entwurf.get("checkpoints_fest", false)), func(f: bool) -> void:
		entwurf["checkpoints_fest"] = f
		_geaendert())
	l.abschnitt(tr("Gelände"))
	l.chips(_tr_liste(GELAENDE_WERKZEUGE), _werkzeug, func(w: String) -> void: _werkzeug = w)
	if l.klappe(tr("Gelände mit Wirkung"), _boden_offen or BODEN_FARBEN.has(_werkzeug), func() -> void: _boden_offen = not _boden_offen):
		var bw: Array = []
		for b: Array in BODEN_WERKZEUGE:
			bw.append([b[0], tr(str(b[1])), BODEN_FARBEN.get(b[0], Color.WHITE)])
		l.chips(bw, _werkzeug, func(w: String) -> void: _werkzeug = w)
	l.abschnitt(tr("Vorgebaut"))
	var aus: Array = [] if str(entwurf["regeln"].get("herausforderung", "")) == "mauern_fest" else ["fest"]
	l.chips(_tr_liste(BAU_WERKZEUGE), _werkzeug, func(w: String) -> void: _werkzeug = w, Callable(), aus)
	l.text(tr(str(TIPPS.get(_werkzeug, ""))) + (" " + tr("(Wirkt nur mit der Herausforderung „Mauern fest“ – Schritt 3.)") if _werkzeug == "fest" and not aus.is_empty() else ""), Stil.TEXT)
	l.trenner()
	l.schalter(tr("Symmetrie-Pinsel (oben = unten)"), _symmetrie, func() -> void: _symmetrie = not _symmetrie)
	l.schalter(tr("Wirkungen auf der Karte zeigen"), _ueberlagerung, func() -> void: _ueberlagerung = not _ueberlagerung)
	var probleme := _wege_meldungen()
	if not probleme.is_empty():
		l.abschnitt(tr("Probleme"), FEHLER_FARBE)
		for i in mini(3, probleme.size()):
			l.text(probleme[i], FEHLER_FARBE)


# ------------------------------------------------------------ Schritt 3: Regeln (B1: vier Blöcke, B2: Härte)

func _leiste_regeln(l: ModLeiste) -> void:
	var r: Dictionary = entwurf["regeln"]
	if _modus() == "rogue":
		l.abschnitt(tr("Ziel"))
		l.text(tr("Befehl 24: Brakk muss allein überleben. Dauer und Jagd stehen unter Härte bzw. Feintuning."), Stil.TEXT)
		l.abschnitt(tr("Start"))
		_zahl(l, r, "start_budget", tr("Gold zu Beginn"), 50, 0, 99990, {"start_budget": 0})
		_leiste_haerte(l)
		return
	l.abschnitt(tr("Ziel und Ablauf"))
	var ziele: Array = []
	for z: Array in Werte.ZIELE:
		ziele.append([z[0], tr(str(z[1]))])
	var ziel := str(r.get("ziel", "gegenangriff"))
	l.chips(ziele, ziel, func(z: String) -> void:
		r["ziel"] = z
		_geaendert())
	l.text(tr(Werte.ziel_text(ziel)))
	if ziel != "endlos":
		var runden: Array = []
		for n: int in RUNDEN:
			runden.append([n, tr("%d Runden") % n])
		l.chips(runden, int(r.get("runden", Werte.STANDARD_RUNDEN)), func(n: int) -> void:
			r["runden"] = n
			_geaendert())
	var zeiten: Array = []
	for sek: int in Werte.BAUZEITEN:
		zeiten.append([sek, tr("Bauzeit frei") if sek == 0 else tr("%d s Bauzeit") % sek])
	l.chips(zeiten, int(r.get("bauzeit", 0)), func(sek: int) -> void:
		r["bauzeit"] = sek
		_geaendert())
	_leiste_haerte(l)   # gleich nach dem Ziel – die wichtigste Stellschraube nach der Spielart
	l.abschnitt(tr("Start"))
	l.zeile(tr("Startbudget"), str(int(r.get("start_budget", Werte.STANDARD_BUDGET))), func(d: int) -> void:
		r["start_budget"] = clampi(int(r.get("start_budget", Werte.STANDARD_BUDGET)) + ModLeiste.schritt(d) * 10, 0, 99990)
		_geaendert(), int(r.get("start_budget", Werte.STANDARD_BUDGET)) != Werte.STANDARD_BUDGET)
	l.zeile(tr("Startleben"), str(int(r.get("start_leben", Werte.STANDARD_LEBEN))), func(d: int) -> void:
		r["start_leben"] = clampi(int(r.get("start_leben", Werte.STANDARD_LEBEN)) + ModLeiste.schritt(d), 1, 999)
		_geaendert(), int(r.get("start_leben", Werte.STANDARD_LEBEN)) != Werte.STANDARD_LEBEN)
	l.schalter(tr("Einkommen (Bonus, Zinsen, Prämien)"), bool(r.get("einkommen", true)), func() -> void:
		r["einkommen"] = not bool(r.get("einkommen", true))
		_geaendert())
	l.schalter(tr("Checkpoints schon beim Gegner"), bool(r.get("cp_feind", false)), func() -> void:
		r["cp_feind"] = not bool(r.get("cp_feind", false))
		_geaendert())
	l.schalter(tr("Erste Welle läuft sofort"), bool(r.get("sofort", false)), func() -> void:
		r["sofort"] = not bool(r.get("sofort", false))
		_geaendert())
	var stufen: Array = []
	for pz: int in Werte.MAUER_LEBEN_STUFEN:
		stufen.append([pz, tr("Wälle %d %%") % pz])
	l.chips(stufen, int(r.get("mauer_leben", 100)), func(pz: int) -> void:
		r["mauer_leben"] = pz
		_geaendert())
	l.abschnitt(tr("Erlaubt"))
	if _modus() == "normal":
		var af: Array = [["", tr("Anführer frei")]]
		for a: Dictionary in Anfuehrer.LISTE:
			af.append([a["id"], tr(str(a["name"]))])
		l.chips(af, str(r.get("anfuehrer", "")), func(id: String) -> void:
			r["anfuehrer"] = id
			_geaendert())
	else:
		l.text(tr("Im Brakk-Modus spielt man Brakk (oder einen Helden mit Ego-Kit) selbst."))
	var bauten: Array = []
	var an: Array = []
	var gesperrt: Dictionary = r.get("bauten", {})
	for typ: int in spiel.BAUTEN:
		var e: Array = spiel.BAUTEN[typ]
		bauten.append([e[0], tr(str(e[1]))])
		if bool(gesperrt.get(e[0], true)):
			an.append(e[0])
	l.text(tr("Bauten (Klick schaltet):"))
	l.chips(bauten, an, func(schl: String) -> void:
		var b: Dictionary = r.get("bauten", {})
		if bool(b.get(schl, true)):
			b[schl] = false
		else:
			b.erase(schl)
		r["bauten"] = b
		_geaendert())
	l.text(tr("Herausforderung:"))
	var hf: Array = []
	for h: Array in Werte.HERAUSFORDERUNGEN:
		hf.append([h[0], tr(str(h[1]))])
	l.chips(hf, str(r.get("herausforderung", "")), func(h: String) -> void:
		r["herausforderung"] = h
		_geaendert())


## Härte – eine Stufe stellt die Gegner- und Geld-Werte (bzw. Befehl 24: Jagd und Eskalation) auf einmal.
## Darunter klappt „Feintuning“ die einzelnen Zahlen auf (Werte-Mods, Stellschrauben der Vorlage).
const HAERTE := [["leicht", "Leicht"], ["normal", "Normal"], ["hart", "Hart"], ["albtraum", "Albtraum"]]
const HAERTE_MODS := {
	"leicht": {"gegner_leben": 80.0, "gegner_schaden": 80.0, "einkommen": 120.0},
	"normal": {},
	"hart": {"gegner_leben": 130.0, "gegner_tempo": 110.0, "gegner_schaden": 120.0, "einkommen": 90.0},
	"albtraum": {"gegner_leben": 170.0, "gegner_tempo": 120.0, "gegner_schaden": 150.0, "einkommen": 80.0},
}
const HAERTE_MOD_SCHLUESSEL := ["gegner_leben", "gegner_tempo", "gegner_schaden", "einkommen"]
## Befehl 24: Faktoren auf die Standardwerte (Zeiten länger = leichter, Stärke je Minute, Schaden an Brakk)
const HAERTE_ROGUE := {
	"leicht": {"jagd_start": 1.5, "welle_takt": 1.3, "staerke_je_min": 0.6, "leben_je_min": 0.6, "brakk_schaden": 0.75},
	"normal": {},
	"hart": {"jagd_start": 0.7, "welle_takt": 0.8, "staerke_je_min": 1.4, "leben_je_min": 1.4, "brakk_schaden": 1.25},
	"albtraum": {"jagd_start": 0.5, "welle_takt": 0.6, "staerke_je_min": 1.8, "leben_je_min": 1.8, "brakk_schaden": 1.5},
}
const HAERTE_ROGUE_SCHLUESSEL := ["jagd_start", "welle_takt", "staerke_je_min", "leben_je_min", "brakk_schaden"]
const HAERTE_TEXT := {"leicht": "Gegner schwächer, mehr Geld – zum Ausprobieren.", "normal": "Wie im normalen Spiel.",
	"hart": "Zähere, schnellere Gegner und weniger Geld.", "albtraum": "Für Könner: deutlich zähere Gegner, knappes Geld.",
	"eigene": "Eigene Werte (im Feintuning verstellt)."}


func _leiste_haerte(l: ModLeiste) -> void:
	l.abschnitt(tr("Härte"), Stil.GOLD)
	var h := haerte_von(entwurf)
	l.chips(_tr_liste(HAERTE), h, _setze_haerte)
	l.text(tr(str(HAERTE_TEXT.get(h, ""))))
	if l.klappe(tr("Feintuning (alle Zahlen)"), _feintuning, func() -> void: _feintuning = not _feintuning):
		if _modus() != "rogue":
			_feintuning_mods(l)
		_stellschrauben(l)


## Welche Stufe passt zu den Werten des Entwurfs? „eigene“, wenn keine genau passt.
static func haerte_von(k: Dictionary) -> String:
	var r: Dictionary = k.get("regeln", {}) if k.get("regeln", {}) is Dictionary else {}
	if str(r.get("modus", "")) == "rogue":
		var o: Dictionary = r.get("order24", {}) if r.get("order24", {}) is Dictionary else {}
		for stufe: String in HAERTE_ROGUE:
			var passt := true
			for schl: String in HAERTE_ROGUE_SCHLUESSEL:
				var soll := _rogue_wert(schl, float((HAERTE_ROGUE[stufe] as Dictionary).get(schl, 1.0)))
				if absf(float(o.get(schl, Order24.STANDARD[schl])) - soll) > 0.01:
					passt = false
			if passt:
				return stufe
		return "eigene"
	var mods: Dictionary = r.get("mods", {}) if r.get("mods", {}) is Dictionary else {}
	for stufe: String in HAERTE_MODS:
		var passt := true
		for schl: String in HAERTE_MOD_SCHLUESSEL:
			var soll := float((HAERTE_MODS[stufe] as Dictionary).get(schl, 100.0))
			if absf(float(mods.get(schl, 100.0)) - soll) > 0.01:
				passt = false
		if passt:
			return stufe
	return "eigene"


static func _rogue_wert(schl: String, faktor: float) -> float:
	var std := float(Order24.STANDARD[schl])
	var v := std * faktor
	return float(roundi(v)) if typeof(Order24.STANDARD[schl]) == TYPE_INT else snappedf(v, 0.01)


func _setze_haerte(stufe: String) -> void:
	var r: Dictionary = entwurf["regeln"]
	if _modus() == "rogue":
		if not (r.get("order24", {}) is Dictionary):
			r["order24"] = {}
		var o: Dictionary = r["order24"]
		for schl: String in HAERTE_ROGUE_SCHLUESSEL:
			var f := float((HAERTE_ROGUE[stufe] as Dictionary).get(schl, 1.0))
			if is_equal_approx(f, 1.0):
				o.erase(schl)
			else:
				o[schl] = _rogue_wert(schl, f)
	else:
		var mods: Dictionary = r.get("mods", {}) if r.get("mods", {}) is Dictionary else {}
		for schl: String in HAERTE_MOD_SCHLUESSEL:
			mods.erase(schl)
		for schl: String in (HAERTE_MODS[stufe] as Dictionary):
			mods[schl] = float(HAERTE_MODS[stufe][schl])
		if mods.is_empty():
			r.erase("mods")
		else:
			r["mods"] = mods
	_geaendert()


## Die Werte-Mods einzeln (früher Reiter „Mods“).
func _feintuning_mods(l: ModLeiste) -> void:
	var r: Dictionary = entwurf["regeln"]
	l.text(tr("Umschalt+Klick = 5 Schritte"))
	var mods: Dictionary = r.get("mods", {})
	for m: Array in Werte.MODS:
		var schl: String = m[0]
		var wert: float = float(mods.get(schl, m[3]))
		var text := ("%d %%" % roundi(wert)) if m[2] == "%" else (("+" if wert >= 0.0 else "") + ("%s" % wert).trim_suffix(".0"))
		l.zeile(tr(str(m[1])), text, func(d: int) -> void:
			var mm: Dictionary = r.get("mods", {})
			var neu := clampf(float(mm.get(schl, m[3])) + ModLeiste.schritt(d) * float(m[6]), float(m[4]), float(m[5]))
			if is_equal_approx(neu, float(m[3])):
				mm.erase(schl)
			else:
				mm[schl] = neu
			r["mods"] = mm
			_geaendert(), not is_equal_approx(wert, float(m[3])))
	l.knopf(tr("Alle Werte zurücksetzen"), func() -> void:
		r.erase("mods")
		_geaendert(), Stil.TEXT_BLASS)


# ------------------------------------------------------------ Schritt 4: Wellen (B3: Wellenstil)

func _leiste_wellen(l: ModLeiste) -> void:
	if _modus() == "rogue":
		l.text(tr("Befehl 24 hat keine Runden: Jagdtrupps, Wellentakt und Eskalation stehen unter Regeln → Härte → Feintuning."), Stil.TEXT)
		return
	var r: Dictionary = entwurf["regeln"]
	l.abschnitt(tr("Wellenstil"))
	var stile: Array = []
	for st: Array in Werte.WELLENSTILE:
		stile.append([st[0], tr(str(st[1]))])
	var stil := str(r.get("wellenstil", ""))
	l.chips(stile, stil, func(st: String) -> void:
		if st == "":
			r.erase("wellenstil")
		else:
			r["wellenstil"] = st
		_geaendert())
	l.text(tr(Werte.wellenstil_text(stil)) + (" " + tr("Im Brakk-Modus kommen die Trupps zusätzlich gebündelt.") if _modus() == "brakk" else ""), Stil.TEXT)
	l.abschnitt(tr("Eigene Wellen je Runde"))
	var letzte := int(r.get("runden", Werte.STANDARD_RUNDEN))
	_runde = clampi(_runde, 1, letzte)
	l.zeile(tr("Runde"), "%d/%d" % [_runde, letzte], func(d: int) -> void:
		_runde = clampi(_runde + ModLeiste.schritt(d), 1, letzte)
		_zeige_plan(), _plaene.has(_runde) and not (_plaene[_runde] as Array).is_empty())
	var eigen: bool = _plaene.has(_runde) and not (_plaene[_runde] as Array).is_empty()
	if eigen:
		l.text(tr("Eigene Welle:") + " " + Phantom.plan_text(_plaene[_runde]), Stil.TEXT)
	else:
		l.text(tr("Ohne eigenen Plan: entworfene Welle „%s“ mit dem Wellenstil.") % tr(str(Werte.wellen_plan(_runde)["name"])))
	if _runde == letzte and str(r.get("ziel", "gegenangriff")) == "gegenangriff":
		l.text(tr("Letzte Runde: Nach der Welle fällt der Schild – Gegenangriff, die Welle läuft in Schleife."), Stil.KUPFER)
	l.knoepfe([[tr("Planer zeigen"), _zeige_plan], [tr("Plan löschen"), _loesche_plan, Stil.WARN]])
	var mit: Array = []
	for nr: int in _plaene:
		if not (_plaene[nr] as Array).is_empty():
			mit.append(nr)
	mit.sort()
	var mit_text := PackedStringArray()
	for nr: int in mit:
		mit_text.append(str(nr))
	l.text(tr("Runden mit eigenem Plan:") + " " + (", ".join(mit_text) if not mit.is_empty() else tr("keine")) + " · " + tr("eigene Runden haben Vorrang vor dem Stil."))
	l.text(tr("Im Planer: Einheit unten anklicken = in den Trupp, Kärtchen ziehen = Pause, „Vorlage“ = entworfene Welle."))


# ------------------------------------------------------------ Schritt 5: Fertig (B4)

func _leiste_fertig(l: ModLeiste) -> void:
	var r: Dictionary = entwurf["regeln"]
	l.abschnitt(tr("Name und Texte"))
	l.knopf(tr("Name:") + " " + str(entwurf.get("name", "")).left(26), _bearbeite_text.bind("name", tr("Name des Szenarios"), false))
	l.knoepfe([[tr("Beschreibung"), _bearbeite_text.bind("beschreibung", tr("Beschreibung (steht in der Kartenwahl)"), true)], [tr("Einführung"), _bearbeite_text.bind("einfuehrung", tr("Einführung (Funkspruch zu Spielbeginn)"), true)]])
	l.abschnitt(tr("Einschätzung"))
	var s := schaetze(entwurf)
	l.sterne(tr("Schwierigkeit (geschätzt)"), int(s[0]), 5, " · ".join(s[1]) if not (s[1] as Array).is_empty() else tr("wie das normale Spiel"))
	if not letzter_test.is_empty():
		l.text(tr("Letzter Test:") + " " + (tr("geschafft") if bool(letzter_test.get("sieg", false)) else tr("verloren in Runde %d") % int(letzter_test.get("runde", 0)))
			+ (" · " + tr("%d/%d Leben übrig") % [int(letzter_test.get("leben", 0)), int(letzter_test.get("max_leben", 0))] if bool(letzter_test.get("sieg", false)) else ""), Stil.TEXT)
	if str(r.get("ziel", "gegenangriff")) != "endlos" and _modus() != "rogue":
		l.schalter(tr("Medaillen (Gold: kein Leck · Silber: 2/3 Leben)"), bool(r.get("medaillen", true)), func() -> void:
			r["medaillen"] = not bool(r.get("medaillen", true))
			_geaendert())
	l.abschnitt(tr("Testen"))
	if _modus() != "rogue":
		var letzte := int(r.get("runden", Werte.STANDARD_RUNDEN)) if str(r.get("ziel", "")) != "endlos" else 30
		test_runde = clampi(test_runde, 1, letzte)
		l.zeile(tr("Testen ab Runde"), str(test_runde), func(d: int) -> void: test_runde = clampi(test_runde + ModLeiste.schritt(d), 1, letzte), test_runde > 1)
		if test_runde > 1:
			l.text(tr("Ab Runde %d mit dem Geld der Runden davor (Startbudget plus Rundenbonus) – zählt nicht für Medaillen.") % test_runde)
	l.knopf(tr("Szenario testen"), _testen, Stil.GOLD)
	l.abschnitt(tr("Datei"))
	var pv := vorschau(datei) if datei != "" else null
	if pv != null:
		l.bild(pv, 60.0)
	l.text((tr("Gespeichert als") + " " + datei + (" · " + tr("ungespeicherte Änderungen") if _ungespeichert() else "")) if datei != "" else tr("Noch nicht gespeichert – Speichern legt es unter „Herausforderungen“ ab."))
	if str(entwurf.get("autor", "")) != "":
		l.text(tr("Autor:") + " " + str(entwurf["autor"]))
	l.knoepfe([[tr("Speichern"), _speichern], [tr("Exportieren"), _exportieren]])
	l.knoepfe([[tr("Neu"), _frage_neu, Stil.WARN], [tr("Hauptmenü"), _hauptmenue, Stil.TEXT_BLASS]])
	_zeige_pruefung(l)


## Farbe und Kurztext des gewählten Werkzeugs (Zeiger auf der Karte).
func _werkzeug_farbe() -> Color:
	for liste: Array in [WEG_WERKZEUGE, GELAENDE_WERKZEUGE, BAU_WERKZEUGE]:
		for e: Array in liste:
			if e[0] == _werkzeug:
				return e[2]
	return BODEN_FARBEN.get(_werkzeug, Color.WHITE)


func _werkzeug_kurz() -> String:
	var name := _werkzeug
	for e: Array in WERKZEUGE + BODEN_WERKZEUGE:
		if e[0] == _werkzeug:
			name = tr(str(e[1]))
	var tipp := tr(str(TIPPS.get(_werkzeug, "")))
	var punkt := tipp.find(": ")
	var kurz := tipp.substr(punkt + 2) if punkt > 0 else ""
	var ende := kurz.find(".")
	if ende > 0:
		kurz = kurz.left(ende)
	return name + (" – " + kurz.left(40) if kurz != "" else "") + "  ·  " + tr("Rechtsklick radiert")


## Schwierigkeit 1–5 aus Geld, Leben, Härte, Herausforderung, Wellenstil und Startlage (nur eine Schätzung –
## der Test ist der bessere Beleg). Gibt [Sterne, Gründe] zurück.
static func schaetze(k: Dictionary) -> Array:
	var r: Dictionary = k.get("regeln", {}) if k.get("regeln", {}) is Dictionary else {}
	var p := 3.0
	var gruende: Array[String] = []
	if str(r.get("modus", "")) == "rogue":
		var hr := haerte_von(k)
		p = {"leicht": 2.0, "normal": 3.0, "hart": 4.0, "albtraum": 5.0}.get(hr, 3.0)
		return [clampi(roundi(p), 1, 5), [Sprache.t("Härte %s") % Sprache.t(hr, "haerte")] if hr != "normal" else []]
	var budget := float(r.get("start_budget", Werte.STANDARD_BUDGET))
	if budget < Werte.STANDARD_BUDGET * 0.7:
		p += 0.5
		gruende.append(Sprache.t("wenig Startgeld"))
	elif budget > Werte.STANDARD_BUDGET * 3.0:
		p -= 0.5
		gruende.append(Sprache.t("viel Startgeld"))
	var leben := float(r.get("start_leben", Werte.STANDARD_LEBEN))
	if leben < Werte.STANDARD_LEBEN * 0.67:
		p += 0.5
		gruende.append(Sprache.t("wenig Leben"))
	elif leben > Werte.STANDARD_LEBEN * 1.6:
		p -= 0.5
		gruende.append(Sprache.t("viele Leben"))
	if not bool(r.get("einkommen", true)):
		p += 1.0
		gruende.append(Sprache.t("kein Einkommen"))
	var mods: Dictionary = r.get("mods", {}) if r.get("mods", {}) is Dictionary else {}
	var gegner := (float(mods.get("gegner_leben", 100.0)) + float(mods.get("gegner_schaden", 100.0)) + float(mods.get("gegner_tempo", 100.0))) / 300.0
	var eigen := (float(mods.get("truppen_schaden", 100.0)) + float(mods.get("turm_schaden", 100.0)) + float(mods.get("truppen_leben", 100.0))) / 300.0
	var verh := gegner / maxf(0.25, eigen) * (100.0 / maxf(10.0, float(mods.get("einkommen", 100.0)))) ** 0.5
	if verh > 1.05 or verh < 0.95:
		p += clampf((verh - 1.0) * 3.0, -1.5, 2.0)
		gruende.append(Sprache.t("Gegner zäher") if verh > 1.0 else Sprache.t("Gegner schwächer"))
	var gesperrt := 0
	var b: Variant = r.get("bauten", {})
	if b is Dictionary:
		for schl: Variant in b:
			if not bool((b as Dictionary)[schl]):
				gesperrt += 1
	if gesperrt >= 2:
		p += 0.5
		gruende.append(Sprache.t("%d Bauten gesperrt") % gesperrt)
	var hf := str(r.get("herausforderung", ""))
	if hf in ["doppelt", "keine_fabriken"]:
		p += 0.5
		gruende.append(Werte.herausforderung_name(hf))
	elif hf == "elitewellen":
		p += 1.0
		gruende.append(Sprache.t("Elitewellen"))
	var stil := str(r.get("wellenstil", ""))
	if stil != "":
		p += float(Werte.wellenstil_gewicht(stil))
		gruende.append(Sprache.t("Wellen: %s") % Sprache.t(Werte.wellenstil_name(stil)))
	if bool(r.get("cp_feind", false)):
		p += 0.5
		gruende.append(Sprache.t("Checkpoints beim Gegner"))
	if int(r.get("mauer_leben", 100)) <= 50:
		p += 0.3
	if int(r.get("bauzeit", 0)) in [30]:
		p += 0.5
		gruende.append(Sprache.t("kurze Bauzeit"))
	if str(r.get("modus", "")) == "brakk":
		p += 0.5
		gruende.append(Sprache.t("Brakk-Modus"))
	return [clampi(roundi(p), 1, 5), gruende]


## Vorschaubild einer eigenen Karte (user://karten/<name>.png, beim Speichern aufgenommen) oder null.
static var _vorschauen := {}

static func vorschau(kname: String) -> Texture2D:
	var pfad := Werte.EIGENE_KARTEN + kname + ".png"
	if not FileAccess.file_exists(pfad):
		return null
	var t := FileAccess.get_modified_time(pfad)
	var alt: Array = _vorschauen.get(kname, [])
	if not alt.is_empty() and int(alt[0]) == t:
		return alt[1]
	var img := Image.load_from_file(ProjectSettings.globalize_path(pfad))
	var tex: Texture2D = ImageTexture.create_from_image(img) if img != null else null
	_vorschauen[kname] = [t, tex]
	return tex


## Erster Satz der Beschreibung.
static func _satz(k: Dictionary) -> String:
	var b := str(k.get("beschreibung", "")).strip_edges()
	var ende := b.find(". ")
	return b.left(ende + 1) if ende > 0 else b


## Kurzzeilen einer Karte: Regeln (Startgeld, Runden, Einschränkungen) und Truppenverhalten.
static func kurzzeilen(k: Dictionary) -> Array:
	var r: Dictionary = k.get("regeln", {}) if k.get("regeln", {}) is Dictionary else {}
	var aus: Array = []
	var modus := str(r.get("modus", "normal"))
	if modus == "rogue":
		var o: Dictionary = r.get("order24", {}) if r.get("order24", {}) is Dictionary else {}
		var sek := int(o.get("ueberleben_sek", Order24.STANDARD["ueberleben_sek"]))
		aus.append(Sprache.t("Befehl 24 · %d:%02d überstehen · Gold zu Beginn %d") % [sek / 60, sek % 60, int(r.get("start_budget", 0))])
		aus.append(Sprache.t("Truppen: Jagd ab %d s, %d %% in Trupps%s") % [int(o.get("jagd_start", Order24.STANDARD["jagd_start"])), int(o.get("jagd_anteil", Order24.STANDARD["jagd_anteil"])), Sprache.t(", Vorstoß ab %d s") % int(o.get("vorstoss_start", Order24.STANDARD["vorstoss_start"])) if bool(o.get("vorstoss", true)) else ""])
		return aus
	aus.append(Sprache.t("Startgeld %d · %d Runden%s%s") % [int(r.get("start_budget", Werte.STANDARD_BUDGET)), int(r.get("runden", Werte.STANDARD_RUNDEN)), "" if bool(r.get("einkommen", true)) else Sprache.t(" · kein Einkommen"), Sprache.t(" · Brakk-Ego") if modus == "brakk" else ""])
	var gesperrt: PackedStringArray = []
	var b: Variant = r.get("bauten", {})
	if b is Dictionary:
		for schl: Variant in b:
			if not bool((b as Dictionary)[schl]):
				gesperrt.append(Sprache.t(str(schl).capitalize()))   # Kennung: Schlüssel des Baus als Name
	if not gesperrt.is_empty():
		aus.append(Sprache.t("Gesperrt: %s") % ", ".join(gesperrt))
	var w: Variant = k.get("wellen", {})
	var pool := 0
	if w is Dictionary:
		for nr: Variant in w:
			if (w as Dictionary)[nr] is Dictionary:
				pool += 1
	if k.has("zone2"):
		aus.append(Sprache.t("Truppen: jeder Trupp teilt sich auf zwei Zonen"))
	elif r.has("formation"):
		aus.append(Sprache.t("Truppen: Formation steht, %d Wälle gesprengt, ein Trupp unterwegs") % int(r.get("gesprengt", 6)))
	elif bool(r.get("cp_feind", false)):
		aus.append(Sprache.t("Truppen: Wellen starten an den Checkpoints"))
	elif pool > 0:
		aus.append(Sprache.t("Truppen: %d Wellen aus dem Pool, schwerer als normal") % pool)
	else:
		aus.append(Sprache.t("Truppen: Wellen wie im normalen Spiel"))
	return aus


## Regelpaket-Werte der offenen Karte als Zahlfelder mit kurzem Tipp – je nach Art der Karte.
func _stellschrauben(l: ModLeiste) -> void:
	var r: Dictionary = entwurf["regeln"]
	var irgendwas := false
	if str(r.get("modus", "")) == "rogue":
		irgendwas = true
		if not (r.get("order24", {}) is Dictionary):
			r["order24"] = {}
		var o: Dictionary = r["order24"]
		l.abschnitt(tr("Befehl 24 – Ablauf"))   # Flucht → Sabotage → Jagd → Vorstoß
		_zahl(l, o, "ueberleben_sek", tr("Überleben (s)"), 30, 60, 3600, Order24.STANDARD)
		_zahl(l, o, "flucht_sek", tr("Flucht bis (s)"), 10, 0, 600, Order24.STANDARD)
		_zahl(l, o, "jagd_start", tr("Jagd ab (s)"), 10, 0, 1800, Order24.STANDARD)
		_zahl(l, o, "sabotage_ende_fabriken", tr("Jagd schon nach Fabriken"), 1, 1, 8, Order24.STANDARD)
		_zahl(l, o, "vorstoss_start", tr("Vorstoß ab (s)"), 10, 0, 3600, Order24.STANDARD)
		l.text(tr("Tipp: Flucht – niemand jagt. Sabotage – Verteidiger statisch. Jagd – Trupps suchen Brakk. Vorstoß – ein Trupp nimmt das Myriaden-HQ."))
		_zahl(l, o, "geheim_ab", tr("Überläufer ab (s, 0 = aus)"), 30, 0, 3600, Order24.STANDARD)
		l.abschnitt(tr("Befehl 24 – Jagdtrupps"))
		_zahl(l, o, "jagd_anteil", tr("Jäger (%)"), 5, 0, 100, Order24.STANDARD)
		_zahl(l, o, "trupp_min", tr("Trupp mindestens"), 1, 1, 8, Order24.STANDARD)
		_zahl(l, o, "trupp_max", tr("Trupp höchstens"), 1, 1, 12, Order24.STANDARD)
		_zahl(l, o, "sicht_verlust", tr("Aus der Sicht bis Suche (s)"), 1, 1, 60, Order24.STANDARD)
		_zahl(l, o, "such_sek", tr("Suchen (s)"), 5, 0, 180, Order24.STANDARD)
		_zahl(l, o, "welle_takt", tr("Neuer Trupp alle (s)"), 10, 10, 600, Order24.STANDARD)
		_zahl(l, o, "welle_groesse", tr("Größe neuer Trupps"), 1, 1, 12, Order24.STANDARD)
		_zahl(l, o, "elite_ab", tr("Elitetrupp ab (s)"), 10, 0, 3600, Order24.STANDARD)
		_zahl(l, o, "elite_takt", tr("Elitetrupp alle (s, 0 = nie)"), 10, 0, 1800, Order24.STANDARD)
		_zahl(l, o, "jaeger_max", tr("Jäger höchstens"), 1, 1, 80, Order24.STANDARD)
		l.abschnitt(tr("Befehl 24 – Eskalation"))
		_zahl(l, o, "welle_takt_min", tr("Wellentakt zuletzt (s)"), 5, 5, 600, Order24.STANDARD)
		_zahl(l, o, "eskalation_sek", tr("Bis dahin (s)"), 30, 30, 3600, Order24.STANDARD)
		_zahl(l, o, "welle_wachsen_sek", tr("+1 Mann je Welle alle (s)"), 10, 10, 1200, Order24.STANDARD)
		_zahl(l, o, "stufe2_ab", tr("Wellen Stufe 2 ab (s)"), 30, 0, 3600, Order24.STANDARD)
		_zahl(l, o, "faehigkeit_ab", tr("Wellen mit Fähigkeit ab (s)"), 30, 0, 3600, Order24.STANDARD)
		_zahl(l, o, "staerke_je_min", tr("Schaden je Minute (%)"), 1, 0, 50, Order24.STANDARD)
		_zahl(l, o, "staerke_deckel_ab", tr("Schaden flacher ab (s)"), 30, 0, 3600, Order24.STANDARD)
		_zahl(l, o, "staerke_spaet", tr("Schaden danach je Minute (%)"), 1, 0, 50, Order24.STANDARD)
		_zahl(l, o, "tempo_je_min", tr("Tempo je Minute (%)"), 1, 0, 20, Order24.STANDARD)
		_zahl(l, o, "leben_je_min", tr("Leben je Minute (%)"), 1, 0, 50, Order24.STANDARD)
		_zahl(l, o, "frueh_leben", tr("Mehr Leben am Anfang (%)"), 5, 0, 200, Order24.STANDARD)
		_zahl(l, o, "lager_neu_ab", tr("Neue Fabriken ab (s)"), 30, 0, 3600, Order24.STANDARD)
		_zahl(l, o, "lager_neu_takt", tr("Neue Fabrik alle (s)"), 10, 10, 1200, Order24.STANDARD)
		_zahl(l, o, "lager_max", tr("Fabriken höchstens"), 1, 1, 16, Order24.STANDARD)
		_zahl(l, o, "tore_ab", tr("Tore ab (s)"), 30, 0, 3600, Order24.STANDARD)
		_zahl(l, o, "tore_max", tr("Tore höchstens"), 1, 0, 12, Order24.STANDARD)
		l.abschnitt(tr("Befehl 24 – Überläufer"))
		_zahl(l, o, "myr_takt", tr("Myriaden-Welle alle (s)"), 5, 5, 300, Order24.STANDARD)
		_zahl(l, o, "myr_wert", tr("Wert je Fabrik und Welle"), 10, 10, 1000, Order24.STANDARD)
		_zahl(l, o, "myr_fabrik_preis", tr("Preis der Myriaden-Fabrik"), 10, 10, 2000, Order24.STANDARD)   # eine Fabrik, das Ringfeld bestimmt die Einheit
		_zahl(l, o, "myr_ohne_ring", tr("Wert ohne Ringfeld (%)"), 10, 0, 100, Order24.STANDARD)
		_zahl(l, o, "myr_ring_stufe", tr("Mehr Wert je Ringstufe (%)"), 5, 0, 200, Order24.STANDARD)
		_zahl(l, o, "myr_kosten_anteil", tr("Produktionskosten (%)"), 5, 0, 200, Order24.STANDARD)
		_zahl(l, o, "geheim_einkommen", tr("Gold je Welle"), 5, 0, 500, Order24.STANDARD)
		_zahl(l, o, "geheim_cp_sek", tr("Checkpoints halten (s)"), 5, 5, 300, Order24.STANDARD)
		_zahl(l, o, "geheim_hq_leben", tr("Leben Technoclan-HQ"), 100, 100, 20000, Order24.STANDARD)
		l.text(tr("Tipp: Brakk entkommt mit Rolle, Anker und Lichttreppe – früh jagen und viele Gruppen machen es eng."))
		l.schalter(tr("Vorstoß zum Myriaden-HQ"), bool(o.get("vorstoss", true)), func() -> void:
			o["vorstoss"] = not bool(o.get("vorstoss", true))
			_geaendert())
		_zahl(l, o, "vorstoss_sek", tr("HQ halten (s)"), 2, 2, 120, Order24.STANDARD)
		_zahl(l, o, "hq_anteil", tr("Anteil jeder Welle zum HQ (%)"), 5, 0, 100, Order24.STANDARD)
		_zahl(l, o, "hq_max", tr("HQ-Gänger höchstens"), 1, 0, 20, Order24.STANDARD)
		_zahl(l, o, "brakk_schaden", tr("Schaden an Brakk (%)"), 5, 5, 300, Order24.STANDARD)
		l.abschnitt(tr("Befehl 24 – Karte, Hilfen und Gold"))
		var karten: Array = [["", tr("Zufall")], ["phantom", tr("Phantom")]]
		for f: String in Werte.ALARM_FORMATIONEN:
			karten.append([f, tr(str(Nachschlag.TEXTE[f][0]))])
		l.chips(karten, str(o.get("karte", "")), func(a: String) -> void:
			o["karte"] = a
			_geaendert())
		_zahl(l, o, "fabriken_aussen", tr("Fabriken außen"), 1, 0, 8, Order24.STANDARD)
		_zahl(l, o, "fabriken_innen", tr("Fabriken im Schild"), 1, 0, 6, Order24.STANDARD)
		_zahl(l, o, "stufe_innen", tr("Stufe der Schild-Fabriken"), 1, 0, 3, Order24.STANDARD)
		_zahl(l, o, "besatzung_innen", tr("Verteidiger je Schild-Fabrik"), 1, 0, 8, Order24.STANDARD)
		_zahl(l, o, "lager_tuerme", tr("Türme je Fabrik"), 1, 0, 3, Order24.STANDARD)
		_zahl(l, o, "truppen_leben", tr("Leben der Truppen (%)"), 5, 20, 200, Order24.STANDARD)
		_zahl(l, o, "turm_wall_bonus", tr("Turm-Reichweite gegen Brakk auf Wällen (+Felder)"), 1, 0, 5, Order24.STANDARD)
		_zahl(l, o, "xp_fabrik", tr("Erfahrung Fabrik"), 5, 0, 200, Order24.STANDARD)
		_zahl(l, o, "xp_sabotage", tr("Erfahrung Sabotage"), 5, 0, 200, Order24.STANDARD)
		_zahl(l, o, "xp_kill", tr("Erfahrung je Kill (extra)"), 1, 0, 20, Order24.STANDARD)
		_zahl(l, o, "kill_xp_prozent", tr("Kill-Erfahrung (%)"), 10, 0, 300, Order24.STANDARD)
		_zahl(l, o, "medkit_takt", tr("Med-Kit neu (s)"), 10, 10, 300, Order24.STANDARD)
		_zahl(l, o, "medkit_heilung", tr("Heilung (%)"), 5, 5, 100, Order24.STANDARD)
		_zahl(l, o, "heilturm_prozent", tr("Heilturm: % Leben je s"), 1, 0, 20, Order24.STANDARD)
		_zahl(l, o, "heilturm_radius", tr("Heilturm-Umkreis (Felder)"), 1, 1, 6, Order24.STANDARD)
		_zahl(l, o, "praemie_fabrik", tr("Prämie Fabrik"), 10, 0, 999, Order24.STANDARD)
		_zahl(l, o, "praemie_stellung", tr("Prämie Stellung"), 5, 0, 999, Order24.STANDARD)
		_zahl(l, o, "praemie_kill", tr("Kopfgeld je Kill"), 1, 0, 99, Order24.STANDARD)
		_zahl(l, o, "kill_frist", tr("Kopfgeld wieder voll (s)"), 5, 5, 300, Order24.STANDARD)
		_zahl(l, o, "boss_bereit_vor", tr("Boss: keine Wellen so lange vorher (s)"), 5, 0, 180, Order24.STANDARD)
		_zahl(l, o, "boss_rueckzug_min", tr("Boss: Rückzug mindestens (s)"), 5, 0, 60, Order24.STANDARD)
		_zahl(l, o, "boss_rueckzug_max", tr("Boss: Rückzug höchstens (s)"), 5, 0, 120, Order24.STANDARD)
		_zahl(l, o, "boss_abstand_min", tr("Boss: Abstand nach dem Duell (s)"), 10, 30, 600, Order24.STANDARD)
		_zahl(l, o, "arena_rest_sek", tr("Kampfplatz: Truppen kämpfen noch (s)"), 1, 0, 20, Order24.STANDARD)
		_zahl(l, o, "boss_ruhe_sek", tr("Boss: Ruhe nach dem Duell (s)"), 5, 0, 120, Order24.STANDARD)
		_zahl(l, o, "funk_abstand", tr("Funk: Abstand der Gespräche (s)"), 10, 20, 600, Order24.STANDARD)
		_zahl(l, o, "funk_ruhe_felder", tr("Funk: Ruhe im Umkreis (Felder)"), 1, 4, 30, Order24.STANDARD)
		_zahl(l, o, "praemie_wall", tr("Prämie Erdwall"), 5, 0, 999, Order24.STANDARD)
		_zahl(l, o, "praemie_sabotage", tr("Prämie Sabotage"), 5, 0, 999, Order24.STANDARD)
		l.text(tr("Tipp: Gold kauft Ringe am Lichtterminal – höhere Prämien machen Brakk schneller stark."))
		# Regeln für Fabriken, Türme und Sprengladungen
		l.abschnitt(tr("Befehl 24 – Fabriken und Türme"))
		_zahl(l, o, "stellungen_je_fabrik", tr("Stellungen je Fabrik"), 1, 0, 8, Order24.STANDARD)
		_zahl(l, o, "patrouille", tr("Streife je Fabrik"), 1, 0, 6, Order24.STANDARD)
		_zahl(l, o, "produktion_sek", tr("Ersatz alle (s)"), 1, 1, 60, Order24.STANDARD)
		_zahl(l, o, "fabrik_leben", tr("Leben Fabrik"), 100, 100, 9000, Order24.STANDARD)
		_zahl(l, o, "sabotage_halten", tr("Sabotage [F] (s)"), 1, 1, 15, Order24.STANDARD)
		_zahl(l, o, "sabotage_zuender", tr("Explosion nach Sabotage (s)"), 5, 0, 120, Order24.STANDARD)
		_zahl(l, o, "sabotage_schaden", tr("Schaden an Brakk beim Sabotieren (%)"), 10, 100, 400, Order24.STANDARD)
		_zahl(l, o, "hq_aggro_radius", tr("Aggressiv ab Abstand zum HQ (Felder)"), 1, 0, 30, Order24.STANDARD)
		_zahl(l, o, "hq_aggro_schaden", tr("Mehr Schaden am HQ (%)"), 10, 0, 300, Order24.STANDARD)
		_zahl(l, o, "sabotage_lahm", tr("Sabotiert lahm (s)"), 5, 5, 300, Order24.STANDARD)
		_zahl(l, o, "alarm_radius", tr("Alarm-Umkreis (Felder)"), 1, 0, 20, Order24.STANDARD)
		_zahl(l, o, "pilot_verzug", tr("Pilot kommt nach (s)"), 5, 0, 120, Order24.STANDARD)
		_zahl(l, o, "pilot_neu", tr("Neuer Pilot nach (s)"), 5, 0, 300, Order24.STANDARD)
		_zahl(l, o, "pilot_reparatur", tr("Pilot repariert (s)"), 1, 1, 30, Order24.STANDARD)
		_zahl(l, o, "tuerme", tr("Formtürme"), 1, 0, 12, Order24.STANDARD)
		_zahl(l, o, "heiltuerme", tr("Heiltürme (Instandsetzung)"), 1, 0, 4, Order24.STANDARD)
		_zahl(l, o, "kern_leben", tr("Leben Turmkern"), 50, 50, 3000, Order24.STANDARD)
		l.text(tr("Tipp: Sabotage legt eine Fabrik nur lahm, bis der Pilot kommt – Zerstören kostet Zeit, hält aber für immer."))
		l.abschnitt(tr("Befehl 24 – Sprengladungen"))
		_zahl(l, o, "spreng_drop", tr("Drop-Chance (%)"), 1, 0, 100, Order24.STANDARD)
		_zahl(l, o, "spreng_max", tr("Höchstens im Gepäck"), 1, 1, 9, Order24.STANDARD)
		_zahl(l, o, "spreng_zuender", tr("Zünder (s)"), 1, 1, 10, Order24.STANDARD)
		_zahl(l, o, "mobil_abkling", tr("Abklingzeit Q/E (%)"), 5, 50, 300, Order24.STANDARD)
		_zahl(l, o, "geschoss_tempo", tr("Geschosstempo Laser/Sphäre (%)"), 5, 25, 200, Order24.STANDARD)
		l.text(tr("Tipp: Erdwälle gehen nur durch Sprengladungen weg und kommen nicht wieder – so bahnt sich Brakk eigene Wege."))
	if r.has("formation"):
		irgendwas = true
		l.abschnitt(tr("Alarmstart – Formation und Lage"))
		var f_liste: Array = [["", tr("Zufall")]]
		for f: String in Werte.ALARM_FORMATIONEN:
			f_liste.append([f, tr(str(Nachschlag.TEXTE[f][0]))])
		l.chips(f_liste, str(r.get("formation", "")), func(a: String) -> void:
			r["formation"] = a
			_geaendert())
		var std := {"alarm_fabriken": 6, "alarm_stellungen": 4, "gesprengt": 6}
		_zahl(l, r, "alarm_fabriken", tr("Fabriken (Stufe 1)"), 1, 0, 12, std)
		_zahl(l, r, "alarm_stellungen", tr("Stellungen"), 1, 0, 12, std)
		_zahl(l, r, "gesprengt", tr("Gesprengte Erdwälle"), 1, 0, 40, std)
		var trupp: Array = r.get("trupp_unterwegs", []) if r.get("trupp_unterwegs", []) is Array else []
		l.zeile(tr("Trupp unterwegs: Hunde"), str(trupp.count("hund")), func(d: int) -> void:
			var t: Array = (r.get("trupp_unterwegs", []) as Array).duplicate() if r.get("trupp_unterwegs", []) is Array else []
			if d > 0:
				t.append("hund")
			elif t.has("hund"):
				t.erase("hund")
			r["trupp_unterwegs"] = t
			_geaendert())
		l.text(tr("Tipp: Gesprengte Felder liegen am Gegnerweg – mehr davon heißt kürzere Wege in Runde 1."))
	var w: Variant = entwurf.get("wellen", {})
	var pool: Array = []
	if w is Dictionary:
		for nr: Variant in w:
			if (w as Dictionary)[nr] is Dictionary:
				pool.append(int(nr))
	pool.sort()
	if not pool.is_empty():
		irgendwas = true
		l.abschnitt(tr("Wellen aus dem Pool (Plan und Zähigkeit)"))
		_zahl(l, r, "start_budget", tr("Startgeld"), 50, 0, 99990, {"start_budget": Werte.STANDARD_BUDGET})
		for nr: int in pool:
			var p: Dictionary = (w as Dictionary)[str(nr)]
			l.zeile(tr("R%d Plan %s") % [nr, tr(str(Werte._tabelle(clampi(int(p.get("plan", 1)), 1, Werte.STANDARD_RUNDEN), false)["name"])).left(16)], str(int(p.get("plan", 1))), func(d: int) -> void:
				p["plan"] = clampi(int(p.get("plan", 1)) + d, 1, Werte.STANDARD_RUNDEN)
				_geaendert())
			if int(p.get("plan", 1)) < Werte.STANDARD_RUNDEN:
				l.zeile(tr("   „%s“ Leben") % tr(str(p.get("name", ""))).left(16), "×%.1f" % float(p.get("leben", 1.0)), func(d: int) -> void:
					p["leben"] = snappedf(clampf(float(p.get("leben", 1.0)) + 0.1 * d, 0.5, 9.0), 0.1)
					_geaendert())
		_zahl_f(l, r, "endkampf_leben", tr("HQ-Sturm Leben"), 0.1, 0.5, 9.0, 2.2)
		_zahl(l, r, "hq_leben", tr("HQ-Leben"), 50, 100, 9999, {"hq_leben": 1500})
		l.text(tr("Tipp: Der Plan sagt, was kommt (Nummer im Wellenpool, 20 = HQ-Sturm), die Zähigkeit, wie viel sie aushalten."))
	if entwurf.has("zone2"):
		irgendwas = true
		l.abschnitt(tr("Zange"))
		l.text(tr("Zweite Zone rechts unten: Jeder Trupp teilt sich, die Hälften laufen über Checkpoint 1 bzw. 2."))
	if not irgendwas:
		l.text(tr("Diese Karte hat keine besonderen Stellschrauben. Startgeld, Runden und Bauten stehen im Reiter Regeln; Vorlagen mit Stellschrauben: Belagert, Alarmstart, Befehl 24."))


## Ganzzahl im Regelpaket mit −/+ (Umschalt = 5 Schritte). `std` liefert den Standardwert.
func _zahl(l: ModLeiste, d: Dictionary, schl: String, beschr: String, schritt: int, mini_: int, maxi_: int, std: Dictionary) -> void:
	var wert := int(d.get(schl, std.get(schl, 0)))
	l.zeile(beschr, str(wert), func(r: int) -> void:
		d[schl] = clampi(int(d.get(schl, std.get(schl, 0))) + ModLeiste.schritt(r) * schritt, mini_, maxi_)
		_geaendert(), d.has(schl) and int(d[schl]) != int(std.get(schl, 0)))


func _zahl_f(l: ModLeiste, d: Dictionary, schl: String, beschr: String, schritt: float, mini_: float, maxi_: float, std: float) -> void:
	l.zeile(beschr, "×%.1f" % float(d.get(schl, std)), func(r: int) -> void:
		d[schl] = snappedf(clampf(float(d.get(schl, std)) + float(ModLeiste.schritt(r)) * schritt, mini_, maxi_), 0.1)
		_geaendert())


func _zeige_pruefung(l: ModLeiste) -> void:
	if _ok:
		return
	l.trenner()
	for m: String in _meldungen:
		l.text(m, FEHLER_FARBE)


## Wege-Probleme der letzten Prüfung (ohne den fehlenden Namen – der zählt erst beim Speichern).
func _wege_meldungen() -> PackedStringArray:
	var aus: PackedStringArray = []
	for m: String in _meldungen:
		if m != tr("Das Szenario braucht einen Namen (Schritt 5 · Fertig)."):
			aus.append(m)
	return aus


func _ok_wege() -> bool:
	return _geprueft and _wege_meldungen().is_empty()


func _ungespeichert() -> bool:
	if datei == "":
		return true
	_sammle()
	return JSON.stringify(entwurf) != _gespeichert_stand


# ------------------------------------------------------------ Malen

func _unhandled_input(event: InputEvent) -> void:
	if _text_ebene != null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
			return
		var z: Vector2i = spiel.karte.zelle_bei(spiel.maus_welt(true))
		if mb.pressed:
			if not spiel.karte.in_karte(z):
				return
			_merke_stand()
			_strich = 1 if mb.button_index == MOUSE_BUTTON_LEFT else -1
			_letzte = Karte.KEINE
			if _strich == 1 and _werkzeug.begins_with("cp") and not bool(entwurf.get("checkpoints_fest", false)):
				_bereich_von = z
				_bereich_bis = z
			else:
				_male(z)
		else:
			if _bereich_von != Karte.KEINE:
				_setze_bereich(int(_werkzeug.right(1)), _bereich_von, _bereich_bis)
			_bereich_von = Karte.KEINE
			_strich = 0
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _strich != 0:
		var z: Vector2i = spiel.karte.zelle_bei(spiel.maus_welt(true))
		if _bereich_von != Karte.KEINE:
			if spiel.karte.in_karte(z):
				_bereich_bis = z
		elif _strich == -1 or ZIEHEN.has(_werkzeug):
			_male_linie(z)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_TAB:
		_leiste_umschalten()   # Leiste ein-/ausklappen
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_Z and (event as InputEventKey).is_command_or_control_pressed():
		_zuruck()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		if spiel._laufband.visible:
			spiel._laufband.visible = false
		else:
			_hauptmenue()   # Esc öffnet das Menü – leichter aus dem Editor heraus
		get_viewport().set_input_as_handled()


## Beim schnellen Ziehen liegen zwischen zwei Mausmeldungen mehrere Felder – alle dazwischen mitmalen.
func _male_linie(bis: Vector2i) -> void:
	if _letzte == Karte.KEINE or _letzte == bis:
		_male(bis)
		return
	var von := _letzte
	var n := maxi(absi(bis.x - von.x), absi(bis.y - von.y))
	for i in range(1, n + 1):
		_male(Vector2i((Vector2(von).lerp(Vector2(bis), float(i) / n)).round()))


## Ein Feld malen – mit Symmetrie-Pinsel auch das gespiegelte (nur die Malwerkzeuge, nicht Basis/Checkpoints).
func _male(z: Vector2i) -> void:
	if z == _letzte or not spiel.karte.in_karte(z):
		return
	_letzte = z
	_male_feld(z)
	if _symmetrie and (_strich == -1 or ZIEHEN.has(_werkzeug) or _werkzeug in ["turm", "fabrik"]):
		var s := Vector2i(z.x, Werte.ZEILEN - 1 - z.y)
		if s != z:
			_male_feld(s)


func _male_feld(z: Vector2i) -> void:
	var karte: Karte = spiel.karte
	if _werkzeug == "eingang" or (_strich == -1 and Werte.EINGAENGE.has(z)):
		_setze_eingang(z, _strich == 1)   # auch am linken Rand der Zone
		return
	if z.x < Werte.ZONE_SPALTEN:
		spiel.melde(tr("In der Zone des Gegners (links) liegt nichts – dort stehen HQ und Schleudern."), 3.0)
		return
	if _strich == -1:
		_radiere(z)
		_geaendert()
		return
	var frei_von_basis_und_cp: bool = not karte.ist_basis(z) and not karte.checkpoints.has(z)
	match _werkzeug:
		"fels", "wasser":
			if not frei_von_basis_und_cp:
				spiel.melde(tr("Basis und Checkpoints bleiben frei."), 2.5)
				return
			if karte.feld.has(z):
				spiel.fabriken.erase(z)
				karte.fest.erase(z)
				karte.entferne(z)
				karte.pruefe_stuetzen()
			_mauern_fest.erase(z)
			karte.setze_boden(z, "")
			karte.setze_gelaende(z, _werkzeug)
		"anhoehe", "sumpf", "ruine", "wald", "erz", "eis", "minen":
			if karte.ist_basis(z):
				spiel.melde(tr("Die Basis steht auf normalem Boden."), 2.5)
				return
			if karte.gelaende.has(z):
				karte.setze_gelaende(z, "")
			# was auf dem neuen Boden nicht stehen darf, verschwindet
			var bleibt_wall: bool = not Werte.BODEN_UNBEBAUBAR.has(_werkzeug)
			if karte.feld.has(z) and (not bleibt_wall or karte.inhalt(z) != Karte.WALL or (_werkzeug == "ruine" and karte.ausbau.has(z))):
				spiel.fabriken.erase(z)
				karte.fest.erase(z)
				karte.entferne(z)
				karte.pruefe_stuetzen()
			if not bleibt_wall:
				_mauern_fest.erase(z)
			karte.setze_boden(z, _werkzeug)
		"bruecke":
			if karte.gelaende.get(z, "") != "wasser":
				if karte.boden.get(z, "") != "bruecke":
					spiel.melde(tr("Eine Brücke liegt auf Wasser – erst Wasser malen."), 2.5)
				return
			karte.setze_gelaende(z, "")
			karte.setze_boden(z, "bruecke")
		"wall":
			if not frei_von_basis_und_cp or karte.feld.has(z):
				return
			if Werte.BODEN_UNBEBAUBAR.has(str(karte.boden.get(z, ""))):
				spiel.melde(tr("Auf %s steht kein Erdwall.") % tr(str(Werte.BODEN_NAMEN[karte.boden[z]])), 2.5)
				return
			if karte.gelaende.has(z):
				karte.setze_gelaende(z, "")
			karte.setze(z, Karte.WALL)
			karte.fest[z] = true
		"fest":
			if not frei_von_basis_und_cp or Werte.BODEN_UNBEBAUBAR.has(str(karte.boden.get(z, ""))):
				return
			if karte.gelaende.has(z):
				karte.setze_gelaende(z, "")
			_mauern_fest[z] = true
		"turm":
			if karte.inhalt(z) != Karte.WALL:
				spiel.melde(tr("Ein Turm steht auf einem Erdwall der Karte – erst Erdwälle malen."), 3.0)
				return
			if karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
				return
			var grund := karte.ausbau_hindernis(z, Karte.TURM)
			if grund != "":
				spiel.melde(grund, 4.0)
				return
			karte.baue_aus(z, Karte.TURM)
		"fabrik":
			if spiel.fabriken.has(z):
				var f: Dictionary = spiel.fabriken[z]
				var neu: String = FABRIK_TRUPPEN[(FABRIK_TRUPPEN.find(str(f["typ"])) + 1) % FABRIK_TRUPPEN.size()]
				f["typ"] = neu
				karte.fabrik_typ[z] = neu
			elif karte.ist_bebaubar(z) and karte.boden.get(z, "") != "ruine":
				karte.setze(z, Karte.FABRIK)
				spiel.fabriken[z] = {"timer": 0.0, "einheiten": [], "typ": FABRIK_TRUPPEN[0], "stufe": 0}
				karte.fabrik_typ[z] = FABRIK_TRUPPEN[0]
			else:
				spiel.melde(tr("Hier ist kein Platz für eine Fabrik."), 2.5)
				return
		"basis":
			if not spiel.setze_basis(z):
				spiel.melde(tr("Die Basis (3×2 Felder) passt hier nicht: Alle Felder müssen frei sein."), 3.0)
				return
		"cp0", "cp1":
			var i := int(_werkzeug.right(1))
			if karte.feld.has(z) or karte.gelaende.has(z) or karte.ist_basis(z) or karte.checkpoints.has(z) or _mauern_fest.has(z):
				spiel.melde(tr("Der Checkpoint braucht ein freies Feld."), 2.5)
				return
			karte.checkpoints[i] = z
			karte.aktualisiere_pfad()
	_geaendert()


## Eingang setzen (nur Randfelder, frei von Fels/Wasser/Bauten; ein dritter ersetzt den ältesten) oder entfernen.
func _setze_eingang(z: Vector2i, setzen: bool) -> void:
	var karte: Karte = spiel.karte
	var liste: Array[Vector2i] = Werte.EINGAENGE.duplicate()
	if not setzen:
		liste.erase(z)
	else:
		var rand := z.x == 0 or z.y == 0 or z.x == Werte.SPALTEN - 1 or z.y == Werte.ZEILEN - 1
		if not rand:
			spiel.melde(tr("Ein Eingang liegt am Kartenrand."), 2.5)
			return
		if karte.gelaende.has(z) or karte.feld.has(z) or karte.ist_basis(z) or karte.checkpoints.has(z):
			spiel.melde(tr("Der Eingang braucht ein freies Feld."), 2.5)
			return
		if liste.has(z):
			return
		liste.append(z)
		if liste.size() > Werte.EINGAENGE_MAX:
			liste.pop_front()
	var roh: Array = []
	for e: Vector2i in liste:
		roh.append([e.x, e.y])
	entwurf["eingaenge"] = roh
	Werte.EINGAENGE = liste
	karte.aktualisiere_pfad()
	_geaendert()


func _radiere(z: Vector2i) -> void:
	var karte: Karte = spiel.karte
	if karte.gelaende.has(z):
		karte.setze_gelaende(z, "")
	if karte.boden.has(z):
		karte.setze_boden(z, "")
	_mauern_fest.erase(z)
	if karte.feld.has(z):
		if karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
			karte.entferne(z)   # erst der Turm: der Erdwall bleibt stehen
			karte.setze(z, Karte.WALL)
			karte.fest[z] = true
		else:
			spiel.fabriken.erase(z)
			karte.fest.erase(z)
			karte.entferne(z)
		karte.pruefe_stuetzen()


## Checkpoint-Bereich aus zwei Ecken. Der feste Ersatz-Checkpoint (falls das Würfeln nichts findet) rückt hinein.
func _setze_bereich(i: int, a: Vector2i, b: Vector2i) -> void:
	var von := Vector2i(maxi(mini(a.x, b.x), Werte.ZONE_SPALTEN), mini(a.y, b.y))
	var bis := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	if bis.x < von.x:
		return
	var bereiche: Array = entwurf["checkpoint_bereiche"]
	bereiche[i] = [von.x, von.y, bis.x - von.x + 1, bis.y - von.y + 1]
	var karte: Karte = spiel.karte
	var r := Rect2i(von, bis - von + Vector2i.ONE)
	if not r.has_point(karte.checkpoints[i]):
		var m := r.position + r.size / 2
		for d in maxi(r.size.x, r.size.y):
			var gefunden := false
			for y in range(m.y - d, m.y + d + 1):
				for x in range(m.x - d, m.x + d + 1):
					var z := Vector2i(x, y)
					if r.has_point(z) and karte.ist_bebaubar(z) and not _mauern_fest.has(z):
						karte.checkpoints[i] = z
						gefunden = true
						break
				if gefunden:
					break
			if gefunden:
				break
		karte.aktualisiere_pfad()
	_geaendert()


func _geaendert() -> void:
	_live = true   # im nächsten Bild neu prüfen (Ampel, rote Felder)


# ------------------------------------------------------------ Rückgängig (18.11.)

## Stand vor einem Schritt merken (Strich auf der Karte, Klick in der Leiste). Gleiche Stände zählen nicht doppelt.
func _merke_stand() -> void:
	_sammle()
	var jetzt := JSON.stringify(entwurf)
	if not _rueckgaengig.is_empty() and _rueckgaengig[-1] == jetzt:
		return
	_rueckgaengig.append(jetzt)
	if _rueckgaengig.size() > RUECKGAENGIG_MAX:
		_rueckgaengig.remove_at(0)


func _zuruck() -> void:
	_sammle()
	var jetzt := JSON.stringify(entwurf)
	while not _rueckgaengig.is_empty() and _rueckgaengig[-1] == jetzt:
		_rueckgaengig.pop_back()   # der Klick auf „Rückgängig“ selbst hat den aktuellen Stand gemerkt
	if _rueckgaengig.is_empty():
		spiel.melde(tr("Nichts mehr rückgängig zu machen."), 2.0)
		return
	var d: Variant = JSON.parse_string(_rueckgaengig.pop_back())
	if d is Dictionary:
		_stelle_her(d)
		spiel.melde(tr("Rückgängig."), 1.5)


## Die Karte auf einen gemerkten Stand zurücksetzen – ohne die Szene neu aufzubauen (gleiche Größe).
func _stelle_her(d: Dictionary) -> void:
	var karte: Karte = spiel.karte
	entwurf = d
	Werte.EINGAENGE = Werte._felder(d.get("eingaenge", []))
	for z: Vector2i in karte.gelaende.keys():
		karte.setze_gelaende(z, "")
	for z: Vector2i in karte.boden.keys():
		karte.setze_boden(z, "")
	for z: Vector2i in karte.feld.keys():
		karte.entferne(z)
	spiel.fabriken.clear()
	karte.fest.clear()
	for art: String in ["fels", "wasser"]:
		for p: Array in d.get(art, []):
			karte.setze_gelaende(Vector2i(int(p[0]), int(p[1])), art)
	for art: String in Werte.BODEN_ARTEN:
		for p: Array in d.get(art, []):
			karte.setze_boden(Vector2i(int(p[0]), int(p[1])), art)
	var st: Variant = d.get("stand", {})
	if st is Dictionary and not (st as Dictionary).is_empty():
		spiel._setze_stand(st)
	var mauern: Array[Vector2i] = []
	for p: Array in d.get("mauern", []):
		mauern.append(Vector2i(int(p[0]), int(p[1])))
	spiel.setze_kartenmauern(mauern)
	for z: Vector2i in karte.feld:
		karte.fest[z] = true
	_mauern_fest = {}
	for p: Array in d.get("mauern_fest", []):
		_mauern_fest[Vector2i(int(p[0]), int(p[1]))] = true
	var b: Array = d["basis"]
	karte.basis = Vector2i(int(b[0]), int(b[1]))
	spiel.setze_checkpoints(d["checkpoints"])
	_plaene = {}
	var w: Variant = d.get("wellen", {})
	if w is Dictionary:
		for nr: Variant in w:
			_plaene[int(nr)] = (w[nr] as Array).duplicate(true)
	karte.aktualisiere_pfad()
	_geaendert()
	if _reiter == "wellen" and spiel._laufband.visible:
		_zeige_plan()


# ------------------------------------------------------------ Entwurf zusammenstellen

## Aktuellen Stand der Karte in den Entwurf schreiben.
func _sammle() -> void:
	var karte: Karte = spiel.karte
	var fels: Array = []
	var wasser: Array = []
	for z: Vector2i in _sortiert(karte.gelaende.keys()):
		(fels if karte.gelaende[z] == "fels" else wasser).append([z.x, z.y])
	var mauern: Array = []
	var bauten := false
	for z: Vector2i in _sortiert(karte.feld.keys()):
		if karte.feld[z] == Karte.WALL:
			mauern.append([z.x, z.y])
			if karte.ausbau.has(z):
				bauten = true
		elif karte.feld[z] == Karte.FABRIK:
			bauten = true
	var fest: Array = []
	for z: Vector2i in _sortiert(_mauern_fest.keys()):
		fest.append([z.x, z.y])
	entwurf["fels"] = fels
	entwurf["wasser"] = wasser
	for art: String in Werte.BODEN_ARTEN:
		var liste: Array = []
		for z: Vector2i in _sortiert(karte.boden.keys()):
			if karte.boden[z] == art:
				liste.append([z.x, z.y])
		entwurf[art] = liste
	entwurf["mauern"] = mauern
	entwurf["mauern_fest"] = fest
	entwurf["basis"] = [karte.basis.x, karte.basis.y]
	entwurf["checkpoints"] = [[karte.checkpoints[0].x, karte.checkpoints[0].y], [karte.checkpoints[1].x, karte.checkpoints[1].y]]
	# vorgebaute Türme/Fabriken: der ganze Bau (die Erdwälle sind die Stützen der Türme)
	entwurf["stand"] = Phantom._stand(spiel._zellen_jetzt(), {}) if bauten else {}
	var wellen := {}
	var alt: Variant = entwurf.get("wellen", {})
	if alt is Dictionary:
		for nr: Variant in alt:
			if (alt as Dictionary)[nr] is Dictionary:
				wellen[str(nr)] = ((alt as Dictionary)[nr] as Dictionary).duplicate(true)   # Pool-Wellen bleiben
	for nr: int in _plaene:
		if not (_plaene[nr] as Array).is_empty() and nr <= int(entwurf["regeln"].get("runden", Werte.STANDARD_RUNDEN)):
			wellen[str(nr)] = (_plaene[nr] as Array).duplicate(true)
	entwurf["wellen"] = wellen


static func _sortiert(felder: Array) -> Array:
	felder.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	return felder


# ------------------------------------------------------------ Prüfung

## Weg von oberem Rand, Mitte und unterem Rand der Zone durch die Checkpoints zur Basis – nur über Gelände, ohne
## Wälle einzureißen (Fels, Wasser, Erdwälle und Fabriken der Karte sperren). Auf einem Raster mit Wegen in vier
## Richtungen heißt das: Start, Checkpoints und Basis liegen im selben zusammenhängenden Stück. Mit Mauer für
## „Mauern fest“ wird zusätzlich auch mit dieser Mauer geprüft. Fehlerfelder werden rot.
func pruefe(mit_name: bool = true) -> bool:
	_sammle()
	_fehler.clear()
	_meldungen = []
	var karte: Karte = spiel.karte
	var sperre := {}
	for z: Vector2i in karte.gelaende:
		sperre[z] = true
	for z: Vector2i in karte.feld:
		sperre[z] = true
	# Basis
	var basis_ok := true
	for c: Vector2i in Karte.basis_felder(karte.basis):
		if not karte.in_karte(c) or c.x < Werte.ZONE_SPALTEN or sperre.has(c) or karte.checkpoints.has(c) or _mauern_fest.has(c):
			basis_ok = false
			if karte.in_karte(c):
				_fehler[c] = true
	if not basis_ok:
		_meldungen.append(tr("Die Basis (3×2 Felder) passt nicht: Ihre Felder müssen frei sein und außerhalb der Zone liegen."))
	# Checkpoints
	var fest_cp: bool = bool(entwurf.get("checkpoints_fest", false))
	for i in 2:
		var cp := karte.checkpoints[i]
		if sperre.has(cp) or _mauern_fest.has(cp) or karte.ist_basis(cp) or cp.x < Werte.ZONE_SPALTEN:
			_fehler[cp] = true
			_meldungen.append(tr("Checkpoint %d liegt auf Fels, Wasser, einer Mauer oder der Basis.") % (i + 1))
	if not fest_cp:
		for i in 2:
			var b: Array = entwurf["checkpoint_bereiche"][i]
			var r := Rect2i(int(b[0]), int(b[1]), int(b[2]), int(b[3]))
			if r.position.x < Werte.ZONE_SPALTEN or r.end.x > Werte.SPALTEN or r.end.y > Werte.ZEILEN or r.position.y < 0:
				_meldungen.append(tr("Checkpoint-Bereich %d ragt aus der Karte oder in die Zone.") % (i + 1))
	for mit_fest: bool in ([false, true] if not _mauern_fest.is_empty() else [false]):
		var s := sperre.duplicate()
		if mit_fest:
			s.merge(_mauern_fest)
		var stueck := _erreichbar(s)
		var wo := tr(" (mit „Mauern fest“)") if mit_fest else ""
		var vorher := _meldungen.size()
		# jeder Eingang braucht einen eigenen Weg zur Basis (und liegt nicht auf Fels, Wasser oder einer Mauer)
		for e in Werte.EINGAENGE.size():
			var ez := Werte.EINGAENGE[e]
			var einzeln: Array[Vector2i] = [ez]
			if s.has(ez) or (basis_ok and not _erreichbar(s, einzeln).has(karte.basis)):
				_fehler[ez] = true
				_meldungen.append(tr("Kein Weg von Eingang %d zur Basis%s.") % [e + 1, wo])
		if basis_ok and not stueck.has(karte.basis):
			_fehler[karte.basis] = true
			_meldungen.append(tr("Kein Weg zur Basis%s.") % wo)
		for i in 2:
			var cp := karte.checkpoints[i]
			if not s.has(cp) and not stueck.has(cp):
				_fehler[cp] = true
				_meldungen.append(tr("Kein Weg zu Checkpoint %d%s.") % [i + 1, wo])
		if not fest_cp:
			for i in 2:
				var b: Array = entwurf["checkpoint_bereiche"][i]
				var frei := 0
				var taschen := 0
				for y in range(int(b[1]), int(b[1]) + int(b[3])):
					for x in range(int(b[0]), int(b[0]) + int(b[2])):
						var z := Vector2i(x, y)
						if not karte.in_karte(z) or s.has(z) or karte.ist_basis(z):
							continue
						frei += 1
						if not stueck.has(z):
							taschen += 1
							_fehler[z] = true
				if frei == 0:
					_meldungen.append(tr("Checkpoint-Bereich %d hat kein freies Feld%s.") % [i + 1, wo])
				elif taschen > 0:
					_meldungen.append(tr("Checkpoint-Bereich %d: %d Felder ohne Weg (rot) – dort könnte der Checkpoint landen%s.") % [i + 1, taschen, wo])
		if not bool(entwurf.get("basis_fest", false)) and not mit_fest:
			var taschen := 0
			for y in Werte.ZEILEN:
				for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN):
					var z := Vector2i(x, y)
					if not s.has(z) and not stueck.has(z):
						taschen += 1
						_fehler[z] = true
			if taschen > 0:
				_meldungen.append(tr("%d abgeschlossene Felder (rot): Die zufällige Basis könnte dort landen – Basis fest machen oder öffnen.") % taschen)
		if mit_fest:
			# dieselben Fehler wie ohne Mauer nicht doppelt melden
			var neu: PackedStringArray = []
			for i in range(vorher, _meldungen.size()):
				if not _meldungen.has(_meldungen[i].replace(wo, "")):
					neu.append(_meldungen[i])
			_meldungen = _meldungen.slice(0, vorher)
			_meldungen.append_array(neu)
	if mit_name and _meldungen.is_empty() and str(entwurf.get("name", "")).strip_edges() == "":
		_meldungen.append(tr("Das Szenario braucht einen Namen (Schritt 5 · Fertig)."))
	_geprueft = true
	_ok = _meldungen.is_empty()
	return _ok


## Alle Felder, die von einem der drei Startpunkte am Zonenrand erreichbar sind (vier Richtungen, `sperre` gesperrt).
## Mit Eingängen starten die Gegner nur dort (`starts` = andere Startpunkte, z. B. ein einzelner Eingang).
func _erreichbar(sperre: Dictionary, starts: Array[Vector2i] = []) -> Dictionary:
	var stueck := {}
	var offen: Array[Vector2i] = [Vector2i(0, 1), Werte.START_ZELLE, Vector2i(0, Werte.ZEILEN - 2)]
	if not starts.is_empty():
		offen = starts.duplicate()
	elif not Werte.EINGAENGE.is_empty():
		offen = Werte.EINGAENGE.duplicate()
	for z: Vector2i in offen:
		stueck[z] = true
	while not offen.is_empty():
		var z: Vector2i = offen.pop_back()
		for n: Vector2i in Karte.NACHBARN:
			var c := z + n
			if c.x < 0 or c.y < 0 or c.x >= Werte.SPALTEN or c.y >= Werte.ZEILEN or stueck.has(c) or sperre.has(c):
				continue
			stueck[c] = true
			offen.append(c)
	return stueck


func _pruefe_knopf() -> void:
	if pruefe():
		spiel.melde(tr("Prüfung bestanden."), 3.0)
	else:
		spiel.melde(_meldungen[0], 6.0)


# ------------------------------------------------------------ Datei

func _speichern(still: bool = false) -> bool:
	if not pruefe():
		spiel.melde(tr("Nicht gespeichert: %s") % _meldungen[0], 6.0)
		_reiter = "karte" if not _wege_meldungen().is_empty() else "fertig"
		return false
	if datei == "":
		datei = freier_name(str(entwurf["name"]))
	if str(entwurf.get("autor", "")) == "" and Profil.name() != "":
		entwurf["autor"] = Profil.name()
	if not speichere_datei(datei, entwurf):
		spiel.melde(tr("Speichern ging nicht."), 5.0)
		return false
	_gespeichert_stand = JSON.stringify(entwurf)
	_vorschaubild_aufnehmen(datei)
	if not still:
		spiel.melde(tr("Gespeichert: %s – steht jetzt unter „Herausforderungen“ in der Kartenwahl.") % str(entwurf["name"]), 5.0)
	return true


## Vorschaubild – die Karte, wie sie gerade im Editor zu sehen ist (ohne Marken), auf 192 Bildpunkte Breite.
func _vorschaubild_aufnehmen(kname: String) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var marken_an := _marken.visible
	_marken.visible = false
	await RenderingServer.frame_post_draw
	if not is_instance_valid(self):
		return
	_marken.visible = marken_an
	var vp := get_viewport()
	var img := vp.get_texture().get_image()
	var t := vp.get_canvas_transform() * (spiel.karte as Node2D).get_global_transform()
	var a := t * Vector2.ZERO
	var b := t * Vector2(Werte.SPALTEN * Werte.ZELLE, Werte.ZEILEN * Werte.ZELLE)
	var r := Rect2i(Rect2(a, b - a).abs()).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.size.x < 16 or r.size.y < 8:
		return
	var teil := img.get_region(r)
	teil.resize(192, maxi(8, roundi(192.0 * r.size.y / r.size.x)), Image.INTERPOLATE_BILINEAR)
	teil.save_png(ProjectSettings.globalize_path(Werte.EIGENE_KARTEN + kname + ".png"))
	_vorschauen.erase(kname)


func _testen() -> void:
	if not _speichern(true):
		return
	testet = true
	Werte.karte_gross = true
	Werte.karte_name = datei
	Werte.speichere_einstellungen()
	Werte.herausforderung = str(entwurf["regeln"].get("herausforderung", ""))
	Werte.setze_anfuehrer(str(entwurf["regeln"].get("anfuehrer", "")))   # vorgegeben, sonst Brakk
	spiel.naechster_start = "normal"
	Ladebild.lade(spiel.get_tree())


func _exportieren() -> void:
	_sammle()
	var dname := (datei if datei != "" else freier_name(str(entwurf.get("name", "szenario")))) + ".json"
	var text := JSON.stringify(entwurf, "\t")
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), dname, "application/json")
		spiel.melde(tr("Heruntergeladen: %s") % dname, 5.0)
		return
	var ordner := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if ordner == "":
		ordner = ProjectSettings.globalize_path("user://")
	var pfad := ordner.path_join(dname)
	var f := FileAccess.open(pfad, FileAccess.WRITE)
	if f == null:
		spiel.melde(tr("Export ging nicht: %s") % pfad, 5.0)
		return
	f.store_string(text)
	f.close()
	spiel.melde(tr("Exportiert: %s") % pfad, 8.0)


func _dateien_fallen(pfade: PackedStringArray) -> void:
	for p: String in pfade:
		var grund: Array = []
		var kname := importiere(p, grund)
		if kname == "":
			spiel.melde(str(grund[0]), 6.0)
			continue
		_oeffne(kname)
		return


func _oeffne(kname: String) -> void:
	var d := Werte.karten_daten(kname)
	letzter_test = {}
	if d.is_empty():
		spiel.melde(tr("Diese Karte lässt sich nicht laden."), 4.0)
		return
	entwurf = _ergaenzt(d)
	datei = kname
	_neu_aufbauen()


## Fehlende Teile (ältere oder fremde Dateien) mit Standardwerten auffüllen.
static func _ergaenzt(d: Dictionary) -> Dictionary:
	var n := neuer_entwurf(int(d["spalten"]), int(d["zeilen"]))
	for k: Variant in d:
		n[k] = d[k]
	if not (n["regeln"] is Dictionary):
		n["regeln"] = neuer_entwurf()["regeln"]
	for k: String in ["wellen", "stand"]:
		if not (n[k] is Dictionary):
			n[k] = {}
	return n


func _frage_laden(kname: String) -> void:
	spiel.add_child(ModLeiste.Tafel.new(tr("Laden", "datei"), tr("„%s“ laden? Nicht gespeicherte Änderungen gehen verloren.") % str(Werte.karten_daten(kname).get("name", kname)),
		[[tr("Laden", "datei"), _oeffne.bind(kname)], [tr("Abbrechen"), Callable()]]))


func _frage_loeschen(kname: String) -> void:
	spiel.add_child(ModLeiste.Tafel.new(tr("Löschen"), tr("„%s“ endgültig löschen? Das lässt sich nicht rückgängig machen.") % str(Werte.karten_daten(kname).get("name", kname)),
		[[tr("Löschen"), _loesche.bind(kname)], [tr("Abbrechen"), Callable()]]))


func _loesche(kname: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Werte.EIGENE_KARTEN + kname + ".json"))
	if FileAccess.file_exists(Werte.EIGENE_KARTEN + kname + ".png"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Werte.EIGENE_KARTEN + kname + ".png"))
	if datei == kname:
		datei = ""
	spiel.melde(tr("Gelöscht."), 3.0)


func _frage_neu() -> void:
	spiel.add_child(ModLeiste.Tafel.new(tr("Neues Szenario"), tr("Leere Karte 28×14 anfangen? Nicht gespeicherte Änderungen gehen verloren."),
		[[tr("Neu"), func() -> void:
			entwurf = neuer_entwurf()
			datei = ""
			_neu_aufbauen()], [tr("Abbrechen"), Callable()]]))


## Ein mitgeliefertes Szenario als Vorlage öffnen (nicht gespeichert – „Speichern“ legt eine eigene Karte an).
func _frage_vorlage(kname: String) -> void:
	var titel := str(Werte.karten_daten(kname).get("name", kname))
	spiel.add_child(ModLeiste.Tafel.new(tr("Neu aus Vorlage"), tr("„%s“ als Vorlage öffnen? Nicht gespeicherte Änderungen gehen verloren.") % tr(titel),
		[[tr("Öffnen"), func() -> void:
			_oeffne(kname)
			datei = ""
			entwurf["name"] = titel + " (eigene)"], [tr("Abbrechen"), Callable()]]))   # sprache: fest (Kennung: gespeicherter Name)


func _frage_groesse(schluessel: String) -> void:
	var teile := schluessel.split("x")
	var sp := int(teile[0])
	var ze := int(teile[1])
	if sp == Werte.SPALTEN and ze == Werte.ZEILEN:
		return
	spiel.add_child(ModLeiste.Tafel.new(tr("Kartengröße %d×%d") % [sp, ze],
		tr("Zone, Schleuderplätze, Basis und Checkpoints werden neu berechnet. Gelände und Erdwälle bleiben, soweit sie hineinpassen; vorgebaute Türme und Fabriken fallen weg."),
		[[tr("Ändern"), _groesse.bind(sp, ze)], [tr("Abbrechen"), Callable()]]))


func _groesse(sp: int, ze: int) -> void:
	_sammle()
	var n := neuer_entwurf(sp, ze)
	for k: String in ["name", "beschreibung", "regeln", "wellen"]:
		n[k] = entwurf[k]
	for k: String in ["fels", "wasser", "mauern", "mauern_fest"] + Werte.BODEN_ARTEN:
		var liste: Array = []
		for p: Array in entwurf.get(k, []):
			if int(p[0]) >= Werte.ZONE_SPALTEN and int(p[0]) < sp and int(p[1]) < ze:
				liste.append(p)
		n[k] = liste
	n["basis_fest"] = entwurf.get("basis_fest", false)
	n["checkpoints_fest"] = entwurf.get("checkpoints_fest", false)
	# Basis und Checkpoints der Vorlage dürfen nicht auf Gelände liegen: dort räumen
	var weg := {}
	var b: Array = n["basis"]
	for c: Vector2i in Karte.basis_felder(Vector2i(int(b[0]), int(b[1]))):
		weg[c] = true
	for p: Array in n["checkpoints"]:
		weg[Vector2i(int(p[0]), int(p[1]))] = true
	for k: String in ["fels", "wasser", "mauern", "mauern_fest"] + Werte.BODEN_ARTEN:
		n[k] = (n[k] as Array).filter(func(p: Array) -> bool: return not weg.has(Vector2i(int(p[0]), int(p[1]))))
	entwurf = n
	_neu_aufbauen()


func _neu_aufbauen() -> void:
	spiel.naechster_start = "editor"
	Ladebild.lade(spiel.get_tree())


func _hauptmenue() -> void:
	_sammle()
	spiel.add_child(ModLeiste.Tafel.new(tr("Hauptmenü"), tr("Den Editor verlassen? Der Entwurf bleibt bis zum Beenden des Spiels erhalten – zum Aufheben vorher speichern."),
		[[tr("Zum Menü"), func() -> void:
			spiel.naechster_start = ""
			Ladebild.lade(spiel.get_tree())], [tr("Abbrechen"), Callable()]]))


# ------------------------------------------------------------ Wellen

func _zeige_plan() -> void:
	if not _plaene.has(_runde):
		_plaene[_runde] = []
	spiel.welle = _runde
	var lb: Laufband = spiel._laufband
	lb.visible = true
	lb.brakk = _modus() == "brakk"   # im Brakk-Modus kommen die Trupps gebündelt und dichter
	lb.zeige(_plaene[_runde])


func _loesche_plan() -> void:
	_plaene.erase(_runde)
	_zeige_plan()


# ------------------------------------------------------------ Texte

func _bearbeite_text(schluessel: String, titel: String, mehrzeilig: bool) -> void:
	var quelle: Dictionary = entwurf if schluessel in ["name", "beschreibung"] else entwurf["regeln"]
	_text_ebene = CanvasLayer.new()
	_text_ebene.layer = 95
	add_child(_text_ebene)
	var grund := ColorRect.new()
	grund.color = Color(0, 0, 0, 0.6)
	grund.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_ebene.add_child(grund)
	var tafel := PanelContainer.new()
	var kasten := StyleBoxFlat.new()
	kasten.bg_color = Color(0.07, 0.04, 0.16, 0.97)   # Holo-Farben
	kasten.border_color = Stil.HOLO_HELL
	kasten.set_border_width_all(3)
	kasten.set_content_margin_all(18)
	tafel.add_theme_stylebox_override("panel", kasten)
	# mittig in der Bildfläche (1280×720) – vorher rutschte das Fenster nach rechts aus dem Bild
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(Control.PRESET_FULL_RECT)
	grund.add_child(mitte)
	mitte.add_child(tafel)
	var spalte := VBoxContainer.new()
	spalte.add_theme_constant_override("separation", 10)
	tafel.add_child(spalte)
	var kopf := Label.new()
	kopf.text = titel
	kopf.add_theme_font_override("font", Stil.schrift())
	kopf.add_theme_font_size_override("font_size", 34)
	kopf.add_theme_color_override("font_color", Stil.HOLO_TEXT)
	spalte.add_child(kopf)
	var feld: Control
	if mehrzeilig:
		var te := TextEdit.new()
		te.text = str(quelle.get(schluessel, ""))
		te.custom_minimum_size = Vector2(960, 260)
		te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		feld = te
	else:
		var le := LineEdit.new()
		le.text = str(quelle.get(schluessel, ""))
		le.max_length = 40
		le.custom_minimum_size = Vector2(960, 0)
		le.text_submitted.connect(func(_t: String) -> void: _text_fertig(quelle, schluessel, le.text))
		feld = le
	feld.add_theme_font_override("font", Stil.schrift())
	feld.add_theme_font_size_override("font_size", 30)
	spalte.add_child(feld)
	var hinweis := Label.new()
	hinweis.text = (tr("Strg+Enter übernimmt") if mehrzeilig else tr("Enter übernimmt")) + tr(" · Esc bricht ab")
	hinweis.add_theme_font_override("font", Stil.schrift())
	hinweis.add_theme_font_size_override("font_size", 22)
	hinweis.add_theme_color_override("font_color", Stil.TEXT_BLASS)
	spalte.add_child(hinweis)
	var reihe := HBoxContainer.new()
	reihe.alignment = BoxContainer.ALIGNMENT_END
	reihe.add_theme_constant_override("separation", 12)
	spalte.add_child(reihe)
	_text_uebernehmen = func() -> void:
		_text_fertig(quelle, schluessel, (feld as TextEdit).text if feld is TextEdit else (feld as LineEdit).text)
	for k: Array in [[tr("Abbrechen"), false], [tr("Fertig"), true]]:
		var b := Button.new()
		b.text = k[0]
		b.add_theme_font_override("font", Stil.schrift())
		b.add_theme_font_size_override("font_size", 28)
		var uebernehmen: bool = k[1]
		b.pressed.connect(func() -> void:
			if uebernehmen:
				_text_fertig(quelle, schluessel, (feld as TextEdit).text if feld is TextEdit else (feld as LineEdit).text)
			else:
				_schliesse_text())
		reihe.add_child(b)
	feld.grab_focus.call_deferred()


## Esc bricht das Textfenster ab, Strg+Enter übernimmt (im mehrzeiligen Feld ist Enter ein Zeilenumbruch).
func _input(event: InputEvent) -> void:
	if _text_ebene == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	if k.keycode == KEY_ESCAPE:
		_schliesse_text()
		get_viewport().set_input_as_handled()
	elif (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER) and k.is_command_or_control_pressed() and _text_uebernehmen.is_valid():
		_text_uebernehmen.call()
		get_viewport().set_input_as_handled()


func _text_fertig(quelle: Dictionary, schluessel: String, wert: String) -> void:
	quelle[schluessel] = wert.strip_edges() if schluessel == "name" else wert
	if schluessel == "name" and quelle[schluessel] == "":
		quelle[schluessel] = "Neues Szenario"   # sprache: fest (Kennung: gespeicherter Name)
	_geaendert()
	_schliesse_text()


func _schliesse_text() -> void:
	if _text_ebene != null:
		_text_ebene.queue_free()
		_text_ebene = null


# ------------------------------------------------------------ Meldung (das Spiel-HUD ist im Editor aus)

## Streifen oben in der Mitte: die letzte Meldung des Spiels (spiel.melde), solange sie gilt.
class Meldung extends Control:
	var spiel: Node

	func _ready() -> void:
		scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		visible = float(spiel._meldung_zeit) > 0.0 and str(spiel._meldung) != ""
		queue_redraw()

	func _draw() -> void:
		var w := 300.0
		var text := str(spiel._meldung)
		var g := Stil.absatz_groesse(text, w - 12.0, Stil.KLEIN)
		var r := Rect2(640.0 - 6.0 - w, 6.0, w, g.y + 10.0)
		Stil.holo_insel(self, r, Time.get_ticks_msec() / 1000.0, 1.0, Stil.HOLO, true)   # Holo wie die Leiste
		Stil.absatz(self, r.position + Vector2(7, 5), text, w - 14.0, Stil.KLEIN, Stil.HOLO_TEXT)


# ------------------------------------------------------------ Marken auf der Karte

## Zeichnet über der Karte: Mauer für „Mauern fest“, Checkpoint-Bereiche, Basis fest/zufällig, Fehlerfelder, Zeiger.
class Marken extends Node2D:
	var ed: SzenarioEditor
	const KUERZEL := {"anhoehe": "+1", "sumpf": "70%", "bruecke": "Br", "ruine": "-25%", "wald": "Sicht", "erz": "+10", "eis": "125%", "minen": "Mine"}

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var karte: Karte = ed.spiel.karte
		var zz := float(Werte.ZELLE)
		var schrift := ThemeDB.fallback_font
		for z: Vector2i in ed._mauern_fest:
			var r := Rect2(karte.mitte(z) - Vector2(zz, zz) / 2.0, Vector2(zz, zz)).grow(-6.0)
			draw_rect(r, Color(FEST_FARBE, 0.45))
			draw_rect(r, FEST_FARBE, false, 3.0)
		# Checkpoint-Bereiche (nur wenn die Checkpoints gewürfelt werden)
		if not bool(ed.entwurf.get("checkpoints_fest", false)):
			for i in 2:
				var b: Array = ed.entwurf["checkpoint_bereiche"][i]
				var farbe := Color("ffd34d") if i == 0 else Color("7fe0ff")
				var r := Rect2(karte.mitte(Vector2i(int(b[0]), int(b[1]))) - Vector2(zz, zz) / 2.0, Vector2(int(b[2]), int(b[3])) * zz)
				draw_rect(r.grow(-2.0 - i * 4.0), Color(farbe, 0.9), false, 3.0)
				draw_string(schrift, r.position + Vector2(8 + i * 4, 22 + i * 4), tr("Bereich CP %d") % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, farbe)
		if ed._bereich_von != Karte.KEINE:
			var a := Vector2i(mini(ed._bereich_von.x, ed._bereich_bis.x), mini(ed._bereich_von.y, ed._bereich_bis.y))
			var e := Vector2i(maxi(ed._bereich_von.x, ed._bereich_bis.x), maxi(ed._bereich_von.y, ed._bereich_bis.y))
			draw_rect(Rect2(karte.mitte(a) - Vector2(zz, zz) / 2.0, Vector2(e - a + Vector2i.ONE) * zz), Color(1, 1, 1, 0.25))
		# Eingänge
		for i in Werte.EINGAENGE.size():
			var em := karte.mitte(Werte.EINGAENGE[i])
			var er := Rect2(em - Vector2(zz, zz) / 2.0, Vector2(zz, zz)).grow(-4.0)
			draw_rect(er, Color(Stil.KUPFER, 0.35))
			draw_rect(er, Stil.KUPFER, false, 3.0)
			draw_string(schrift, em - Vector2(30, -6), tr("E%d") % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 60, 20, Color.WHITE)
		# Basis: fest oder zufällig
		var bm := karte.mitte(karte.basis) + Vector2(0, -zz * 1.25)
		var b_text := tr("Basis fest") if bool(ed.entwurf.get("basis_fest", false)) else tr("Basis zufällig")
		draw_string(schrift, bm - Vector2(80, 0), b_text, HORIZONTAL_ALIGNMENT_CENTER, 160, 18, Color.WHITE)
		# Fehler
		var puls := 0.45 + 0.25 * sin(Time.get_ticks_msec() / 150.0)
		for z: Vector2i in ed._fehler:
			var r := Rect2(karte.mitte(z) - Vector2(zz, zz) / 2.0, Vector2(zz, zz))
			draw_rect(r, Color(FEHLER_FARBE, puls * 0.6))
			draw_rect(r.grow(-2.0), FEHLER_FARBE, false, 3.0)
		# Wirkungen der Felder als Überlagerung (Kürzel je Gelände, Schraffur = nicht bebaubar)
		if ed._ueberlagerung:
			for z: Vector2i in karte.boden:
				var art := str(karte.boden[z])
				var r := Rect2(karte.mitte(z) - Vector2(zz, zz) / 2.0, Vector2(zz, zz))
				var f: Color = BODEN_FARBEN.get(art, Color.WHITE)
				draw_rect(r.grow(-3.0), Color(f.lightened(0.3), 0.9), false, 2.0)
				if art in ["sumpf", "bruecke", "wald", "minen"]:
					for k in 4:
						draw_line(r.position + Vector2(k * 16.0, 64.0), r.position + Vector2(k * 16.0 + 16.0, 48.0), Color(0, 0, 0, 0.35), 2.0)
				draw_string(schrift, r.position + Vector2(0, 40), tr(str(KUERZEL[art])) if KUERZEL.has(art) else "", HORIZONTAL_ALIGNMENT_CENTER, zz, 20, Color.WHITE)
			for z: Vector2i in karte.gelaende:
				var r := Rect2(karte.mitte(z) - Vector2(zz, zz) / 2.0, Vector2(zz, zz))
				for k in 4:
					draw_line(r.position + Vector2(k * 16.0, 64.0), r.position + Vector2(k * 16.0 + 16.0, 48.0), Color(0, 0, 0, 0.3), 2.0)
		# Zeiger – 9.12. (B1): in der Farbe des Werkzeugs, daneben Name und Wirkung (vorher sehen, was der Klick tut)
		var mz: Vector2i = karte.zelle_bei(ed.spiel.maus_welt(true))
		if karte.in_karte(mz) and ed._text_ebene == null and not ed._leiste.ueber(ed.get_viewport().get_mouse_position()):
			var wf := ed._werkzeug_farbe()
			var zr := Rect2(karte.mitte(mz) - Vector2(zz, zz) / 2.0, Vector2(zz, zz))
			draw_rect(zr, Color(wf, 0.22))
			draw_rect(zr, Color(wf.lightened(0.3), 0.95), false, 2.0)
			# Name und Wirkung stehen jetzt in der Statuszeile unter der Karte (die Karte bleibt frei)


# ------------------------------------------------------------ Werkbank, Statuszeile, Aufklapper (9.12.)

## Hinter der Karte: Bauplan-Fläche mit feinem Raster, Holo-Rahmen mit Eckwinkeln und Spalten-/Zeilennummern – die
## schwarze Leere um die Karte wird zur Werkbank, und man trifft beim Malen das richtige Feld.
class Werkbank extends Node2D:
	var ed: SzenarioEditor

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var zz := float(Werte.ZELLE)
		var o := Vector2(0, Werte.KARTE_OBEN)
		var g := Vector2(Werte.SPALTEN, Werte.ZEILEN) * zz
		var rand := 8.0 * zz
		var flaeche := Rect2(o - Vector2(rand, rand), g + Vector2(rand, rand) * 2.0)
		draw_rect(flaeche, Color(0.045, 0.03, 0.09))
		var x := flaeche.position.x
		var i := 0
		while x <= flaeche.end.x:
			draw_line(Vector2(x, flaeche.position.y), Vector2(x, flaeche.end.y), Color(Stil.HOLO_HELL, 0.09 if i % 4 == 0 else 0.035), 2.0)
			x += zz
			i += 1
		var y := flaeche.position.y
		i = 0
		while y <= flaeche.end.y:
			draw_line(Vector2(flaeche.position.x, y), Vector2(flaeche.end.x, y), Color(Stil.HOLO_HELL, 0.09 if i % 4 == 0 else 0.035), 2.0)
			y += zz
			i += 1
		# Schein und Rahmen um die Karte
		var k := Rect2(o, g)
		for s_ in 4:
			draw_rect(k.grow(6.0 + s_ * 8.0), Color(Stil.HOLO, 0.06 - s_ * 0.012), false, 8.0)
		draw_rect(k.grow(4.0), Color(Stil.HOLO_TEXT, 0.55), false, 3.0)
		var w := 2.5 * zz
		for ecke: Vector2 in [k.position, Vector2(k.end.x, k.position.y), k.end, Vector2(k.position.x, k.end.y)]:
			var sx := 1.0 if ecke.x <= k.position.x else -1.0
			var sy := 1.0 if ecke.y <= k.position.y else -1.0
			var p := ecke + Vector2(-sx, -sy) * 14.0
			draw_line(p, p + Vector2(sx * w, 0), Stil.HOLO_TEXT, 6.0)
			draw_line(p, p + Vector2(0, sy * w), Stil.HOLO_TEXT, 6.0)
		# Spalten oben, Zeilen links (1-basiert, jede zweite hell)
		var schrift := ThemeDB.fallback_font
		for c in Werte.SPALTEN:
			var f := Color(Stil.HOLO_TEXT, 0.75 if c % 2 == 0 else 0.4)
			draw_string(schrift, Vector2(o.x + c * zz, o.y - 22.0), str(c + 1), HORIZONTAL_ALIGNMENT_CENTER, zz, 26, f)
		for r in Werte.ZEILEN:
			var f := Color(Stil.HOLO_TEXT, 0.75 if r % 2 == 0 else 0.4)
			draw_string(schrift, Vector2(o.x - zz - 18.0, o.y + r * zz + zz * 0.62), str(r + 1), HORIZONTAL_ALIGNMENT_RIGHT, zz, 26, f)


## Unter der Karte: Feld unter der Maus, Werkzeug mit Wirkung, Länge des Gegnerwegs, Tastenhinweise.
class Statuszeile extends Control:
	var ed: SzenarioEditor

	func _ready() -> void:
		scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		visible = ed._text_ebene == null and not ed.spiel._laufband.visible
		queue_redraw()

	func _draw() -> void:
		var karte: Karte = ed.spiel.karte
		var links := (40.0 if ed._leiste_zu else LEISTE_B + 14.0)
		var r := Rect2(links, 360.0 - 22.0, 640.0 - 36.0 - links, 15.0)
		Stil.holo_insel(self, r, Time.get_ticks_msec() / 1000.0, 1.0, Stil.HOLO, true)
		var mz: Vector2i = karte.zelle_bei(ed.spiel.maus_welt(true))
		var feld := (tr("Feld %d/%d") % [mz.x + 1, mz.y + 1]) if karte.in_karte(mz) else "–"
		var wf := ed._werkzeug_farbe()
		var x := r.position.x + 8.0
		Stil.schreibe(self, Vector2(x, r.get_center().y), feld, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))
		x += 50.0
		draw_rect(Rect2(x, r.get_center().y - 2.5, 5.0, 5.0), wf)
		x += 8.0
		var w := Stil.schreibe(self, Vector2(x, r.get_center().y), ed._werkzeug_kurz().split("  ·  ")[0], Stil.KLEIN, Color.WHITE)
		x += w + 10.0
		var rechts_text := (tr("Gegnerweg %d Felder · [Tab] Leiste · Rechtsklick radiert") if ed._leiste_zu else tr("Weg %d Felder · [Tab] Leiste")) % karte.pfad.size()
		var rw := Stil.breite(rechts_text, Stil.KLEIN)
		if x + rw < r.end.x - 8.0:
			Stil.schreibe(self, Vector2(r.end.x - 8.0 - rw, r.get_center().y), rechts_text, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))


## Eingeklappte Leiste: kleiner Holo-Knopf oben links zum Aufklappen.
class Aufklapper extends Control:
	var ed: SzenarioEditor

	func _ready() -> void:
		scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
		position = Vector2(6, 6) * Stil.UI_SKALA
		size = Vector2(16, 44)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(_delta: float) -> void:
		visible = ed._leiste_zu and ed._text_ebene == null
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			ed._leiste_umschalten()
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var drueber := r.has_point(get_local_mouse_position())
		Stil.holo_insel(self, r, Time.get_ticks_msec() / 1000.0, 1.0, Stil.HOLO, true)
		var m := Vector2(8, 12)
		draw_colored_polygon(PackedVector2Array([m + Vector2(-2, -3), m + Vector2(-2, 3), m + Vector2(2, 0)]), Color.WHITE if drueber else Stil.HOLO_TEXT)
		for i in 3:
			Stil.schreibe_mittig(self, Vector2(8, 22 + i * 8), "TAB"[i], Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))   # sprache: fest (Taste)
