class_name Nemesis
extends Node
## Nemesis-System für „Befehl 24“ (Brakk-Modus Rogue) – Eliten, die überleben und sich einen Namen verdienen.
## Vorbild: das Nemesis-System aus Mittelerde: Mordors Schatten, in klein. Gilt nur in Befehl 24 (Kind von Order24).
##
## Teil 1+2 (22.11.):
##  - Personen: jede Elite (und jede beförderte Truppe) hat einen Datensatz – Truppenart, Rang 0–4, Eigenname und Beiname
##    (leer, bis verdient), Fähigkeit, Angewohnheit, Stärke, Schwäche, Bilanz gegen Brakk, Taktikwerte, Chronik.
##  - Eliten sterben nicht: bei 0 Leben „kampfunfähig“ (main.lazarett_rettet → rettet), nach NEMESIS_BERGUNG_SEK Beam in den
##    Schild. Die Sprengladung fällt trotzdem. In der nächsten Elitewelle sind sie wieder da – mit Narbe, −15 % Leben.
##  - Begegnung: Einheit und Brakk beschießen sich, bis einer fällt oder NEMESIS_BEGEGNUNG_RUHE s kein Schuss fällt.
##  - Feldbeförderung (sieben Bedingungen, Garantie zur zweiten Elitewelle, höchstens drei je Lauf), Name = Dienstgrad +
##    Eigenname + Beiname aus der Tat, Stärke und Schwäche passend zur Tat.
##  - Die Drei vom Appell (Verrat-Sequenz) sind von Anfang an benannt und bilden im ersten Lauf den ersten Elitetrupp.
## Speicherung über Läufe (user://nemesis.json), Fähigkeiten, Angewohnheiten und Lernen folgen in den Teilen 3–6.

## Dienstgrad je Rang (Rang 0 = namenlos)
const DIENSTGRADE: Array[String] = ["", "Gefreiter", "Hauptgefreiter", "Korporal", "Feldwebel"]

## Vorgabe Paul: selbst erstellen – 40 Eigennamen im Technoclan-Klang, kurz und hart, ein paar Werkstattwörter dabei.
const EIGENNAMEN: Array[String] = [
	"Vex", "Kord", "Taln", "Brix", "Oxa", "Zed", "Rusk", "Ferro", "Kalix", "Nox",   # sprache: fest (Eigennamen)
	"Joss", "Volt", "Dekk", "Rho", "Pell", "Strax", "Ivo", "Tesk", "Morr", "Quill",   # sprache: fest (Eigennamen)
	"Sax", "Lumo", "Gant", "Brem", "Holt", "Vask", "Ondo", "Ziv", "Krell", "Pax",   # sprache: fest (Eigennamen)
	"Tyr", "Mags", "Dross", "Kip", "Fenn", "Hask", "Bolzen", "Spule", "Ohm", "Diode",   # sprache: fest (Eigennamen)
]

## Spitznamen der Benannten: zufällig gezogen, ein Wort, höchstens 9 Zeichen, auf Deutsch und Englisch gleich.
## Nie doppelt unter allen gespeicherten Personen (auch Degradierten in der Chronik). Tat und Lage stehen getrennt in der
## Person ("tat", "lage") und in der Chronik.
const SPITZNAMEN: Array[String] = [   # sprache: fest (Spitznamen, in beiden Sprachen gleich)
	"Turbo", "Domino", "Radar", "Veto", "Tango", "Kilo", "Zero", "Echo", "Omen", "Magma", "Cobra", "Bingo", "Diesel",
	"Titan", "Salto", "Karma", "Smog", "Crash", "Reset", "Nitro", "Granit", "Kobalt", "Mamba", "Gong", "Orkan", "Kaktus",
	"Wasabi", "Disco", "Jumbo", "Modem", "Sigma", "Delta", "Bravo", "Nova", "Piranha", "Panda", "Puma", "Jaguar",
	"Python", "Gecko", "Tornado", "Sonar", "Pixel", "Joker", "Bazooka", "Samba", "Limbo", "Voodoo", "Rodeo", "Mojo",
	"Bandit", "Gorilla", "Tiger", "Hammer", "Dynamo", "Atom", "Neon", "Xenon", "Lava", "Sumo", "Judo", "Chaos", "Yeti",
	"Tempo",
]

## Bis 17.12. hieß ein Benannter nach seiner Tat bzw. Lage. Die alten Beinamen bleiben hier, damit alte Dateien beim Laden
## Tat und Lage zurückbekommen und einmal einen Spitznamen erhalten (alte Chroniktexte bleiben, wie sie sind).
## Zuerst die Tat (Bedingung der Beförderung) …
const BEINAME_TAT := {
	"zwei_begegnungen": "der Wiedergänger",   # zwei Begegnungen mit Brakk überlebt
	"anteil": "Volltreffer",                  # ihm in einer Begegnung mehr als 25 % Leben genommen
	"rest": "der Rest",                       # als Letzte ihres Jagdtrupps entkommen
	"medkit": "der Sanitäter",                # ihn am Med-Kit erwischt
	"sabotage": "der Hausmeister",            # ihn beim Sabotieren einer Fabrik erwischt
	"ladung": "der Entschärfer",              # ihn beim Setzen einer Sprengladung erwischt
	"sprengung": "Taubes Ohr",                # eine seiner Sprengladungen überlebt
	"sichtung": "Spürnase",                   # ihn für einen Trupp aufgedeckt, der dann traf
	"letzter_treffer": "Brakkbrecher",        # ihm den letzten Treffer gegeben
	"garantie": "der Fleißige",               # Garantie: meister Schaden an Brakk, ohne dass sonst wer befördert wurde
}
## … dann die Lage beim entscheidenden Treffer (gilt für Volltreffer, Wiedergänger und Garantie) …
const BEINAME_LAGE := {
	"hinterhalt": "der Geduldige",            # aus dem Hinterhalt (von hinten, Brakk sah weg)
	"wall": "Falkenauge",                     # von einem Wall herab (aus der Stellung)
	"brand": "Aschefuß",                      # Brakk stand im Brandfeld
	"dach": "Dachdecker",                     # Brakk oben auf einem Erdwall getroffen
	"luft": "Vogelschreck",                   # Brakk im Sprung getroffen
	"fern": "Weitblick",                      # aus mehr als NEMESIS_FERN Feldern
	"nah": "Tuchfühlung",                     # aus weniger als NEMESIS_NAH Feldern
}
## … und der Zustand der Person.
const BEINAME_ZUSTAND := {
	"knapp": "Haaresbreite",                  # bei der Beförderung fast tot (unter NEMESIS_KNAPP Leben)
	"frueh": "Frühaufsteher",                 # schon vor der Jagd befördert (Flucht- oder Sabotagephase)
}
## Zusatztitel stehen neben dem Beinamen und ersetzen ihn nicht (eine Person kann mehrere tragen).
const TITEL_BEZWINGER := "Brakks Bezwinger"   # hat Brakk den letzten Treffer gegeben
const TITEL_UNBELEHRBAR := "Unbelehrbar"      # nach NEMESIS_UNBELEHRBAR_AB Bergungen
## Bis zum 25.11. ersetzte dieser Beiname den alten – beim Laden wird daraus der Zusatztitel.
const ALT_UNBELEHRBAR := "der Unbelehrbare"
const BEINAME_ERSATZ := "der Zähe"            # alte Datei, Tat nicht mehr bekannt

## Die Drei vom Appell: Eigenname, Beiname, Truppenart nach dem Umrüsten (in der Sequenz alle drei Technogunner)
const APPELL := [
	["Vex", "der Pünktliche", "technogunner"],
	["Kord", "Stillgestanden", "scharfschuetze"],
	["Taln", "Befehl ist Befehl", "plasmawerfer"],
]

const STAERKEN := {
	"zaeh": "zäh (+30 % Leben)",
	"flink": "flink (+25 % Tempo)",
	"verstaerkung": "ruft Verstärkung (zwei Gunner)",
	"sprengfest": "sprengfest (Sprengladungen kaum)",
	"nerven": "eiserne Nerven (weicht nie zurück)",
}
const SCHWAECHEN := {
	"feuer": "fürchtet Feuer (weicht Brandfeldern weit aus)",
	"nachtragend": "nachtragend (läuft Brakk allein hinterher)",
	"nachladen": "langsam beim Nachladen",
	"nerven_letzter": "verliert die Nerven, wenn er als Letzter übrig ist",
}
## Stärke bzw. Schwäche, die zur Tat passt (sonst gezogen)
const TAT_STAERKE := {
	"zwei_begegnungen": "zaeh", "anteil": "nerven", "rest": "flink", "medkit": "flink", "sabotage": "zaeh",
	"ladung": "sprengfest", "sprengung": "sprengfest", "sichtung": "verstaerkung", "letzter_treffer": "nerven", "garantie": "verstaerkung",
}
const TAT_SCHWAECHE := {"rest": "nerven_letzter", "sichtung": "nachtragend", "anteil": "nachtragend", "medkit": "nachladen"}
## der Herausforderer – diesen Titel trägt immer nur einer (er führt im Hangar aufs Podest)
const TITEL_HERAUSFORDERER := "Herausforderer"
const TAT_TEXT := {
	"zwei_begegnungen": "hat zwei Begegnungen mit Brakk überlebt",
	"anteil": "hat Brakk in einer Begegnung mehr als ein Viertel seines Lebens genommen",
	"rest": "ist als Letzte ihres Trupps entkommen",
	"medkit": "hat Brakk am Med-Kit erwischt",
	"sabotage": "hat Brakk beim Sabotieren erwischt",
	"ladung": "hat Brakk beim Setzen einer Sprengladung erwischt",
	"sprengung": "hat Brakks Sprengladung überlebt",
	"sichtung": "hat Brakk für ihren Trupp aufgedeckt",
	"letzter_treffer": "hat Brakk den letzten Treffer gegeben",
	"garantie": "hat Brakk den meisten Schaden gemacht",
}
const SONDE_BEFOERDERUNG: Array[String] = [
	"Feldbeförderung bestätigt: %s. Ich erwarte Ergebnisse.",
	"%s – Sie haben sich einen Namen verdient. Machen Sie ihn größer.",
	"Neuer Eintrag in der Kartei: %s. Kommandant Brakk, merken Sie sich das Gesicht.",
]

var o24: Order24
var spiel: Node
var personen: Array = []            # Datensätze (Dictionary), Benannte und die namenlosen Eliten dieses Laufs
var _naechste_id := 1
var _person_von := {}               # Einheit-ID -> Person
var _einheit_von := {}              # Person-ID -> Einheit
var _begegnung := {}                # Einheit-ID -> {"seit", "zuletzt", "an_brakk", "trupp", "trupp_n", "kontext", "rueckzug"}
var _lauf := {}                     # Einheit-ID -> {"schaden": float, "ueberlebt": int, "kontext": String}
var kampfunfaehig: Array = []       # je {"einheit": Einheit, "person": Dictionary, "bis": float}
var befoerderungen: Array = []      # dieses Laufs: je {"person": Dictionary, "grund": String, "zeit": float}
var feld_n := 0                     # Feldbeförderungen dieses Laufs (ohne letzten Treffer)
var elitewellen := 0
var erledigt_von: Dictionary = {}   # wer Brakk den letzten Treffer gab (Person; Deathscreen in Teil 7)
var erledigt_info: Dictionary = {}  # Lage, Waffe, Begegnung, vorher namenlos/Rang
var faehigkeiten: NemesisFaehigkeiten = null   # Fähigkeiten der Benannten
var gewohnheiten: NemesisGewohnheiten = null   # abgeschaute Angewohnheiten
var lernen: NemesisLernen = null               # Taktikwahl, Aufenthaltskarte, Spielstil
var _datei_zaehler := {}            # aus nemesis.json: wie oft Brakk was tat (über Läufe)
var _datei_gesehen := {}            # aus nemesis.json: schon erlebte Angewohnheiten (Lexikon)
static var gesehen_lauf := {}       # in diesem Lauf erlebte Angewohnheiten (das Lexikon liest sie mit)
var ausgeschaltet: Array = []       # endgültig ausgeschaltete Benannte dieses Laufs (Teil 6 füllt sie)
var _medkit_zeit := -99.0
var _ladung_zeit := -99.0
var _sichtungen := {}               # Trupp-Nr -> {"wer": Einheit, "bis": float}
var _rueckzug := {}                 # Einheit-ID -> bis (Zeit)
var _schilder := {}                 # Einheit-ID -> Label3D (Namensschild in der Ego-Sicht)
var _beam_bilder := {}              # Einheit-ID -> Lichtsäule während der Bergung
var rauchreste := 0                 # Prüfung
var _appell_gemeldet := false
# über Läufe hinweg
var erster_lauf := true             # noch keine nemesis.json mit den Drei vom Appell
var versetzt: Array = []            # dieses Laufs von Neuen verdrängte Benannte
var chronik_global: Array = []      # Ereignisse über alle Läufe (ausgeschaltet, versetzt)
var wiedersehen: Dictionary = {}    # laufende Einblendung {"name", "zeile", "bis", "farbe"}
var _halten: Dictionary = {}        # endgültig ausschalten: {"eintrag": kampfunfaehig-Eintrag, "t": float}
var _gespeichert := false


func einrichten(p_o24: Order24) -> void:
	o24 = p_o24
	spiel = o24.spiel
	laden()   # die Benannten aus user://nemesis.json
	for p: Dictionary in personen:
		p["lauf"] = _neuer_lauf(false)
	_lauf_trupp_ziehen()
	faehigkeiten = NemesisFaehigkeiten.new()
	faehigkeiten.nem = self
	add_child(faehigkeiten)
	gewohnheiten = NemesisGewohnheiten.new()
	gewohnheiten.nem = self
	gewohnheiten.zaehler = _datei_zaehler.duplicate()
	gewohnheiten.gesehen = _datei_gesehen.duplicate()
	add_child(gewohnheiten)
	lernen = NemesisLernen.new()
	lernen.nem = self
	add_child(lernen)


## `erlaubt`: darf in diesem Lauf in den Elitetrupp (aus der Liste gezogen, neu befördert oder vom Appell).
func _neuer_lauf(erlaubt: bool = true) -> Dictionary:
	return {"dabei": false, "schaden": 0.0, "geborgen": false, "rang_plus": false, "begegnungen": 0, "bergungen": 0, "erlaubt": erlaubt,
		"neu": false, "wiedersehen": false}


func zeit() -> float:
	return o24.zeit


# ------------------------------------------------------------------ Personen

func neue_person(art: String, rang: int = 0, eigenname: String = "", beiname: String = "") -> Dictionary:
	var p := {"id": _naechste_id, "art": art, "rang": rang, "name": eigenname, "beiname": beiname, "titel": [], "tat": "", "lage": "",
		"faehigkeit": "", "angewohnheit": "", "staerke": "", "schwaeche": "", "staerke_bekannt": false, "schwaeche_bekannt": false,
		"bilanz": {"er": 0, "brakk": 0}, "begegnungen": 0, "bergungen": 0, "narbe": 0, "geborgen": false,
		"taktik": {}, "chronik": [], "look": -1, "duell": {}, "vergeltung": "", "lauf": _neuer_lauf()}
	_naechste_id += 1
	personen.append(p)
	if rang > 0:
		look_geben(p, personen)
	return p


## Look 0–9 für eine Person, die noch keinen hat – möglichst einen, den in `liste` noch keiner trägt. Ohne Zufall:
## dieselbe Liste ergibt dieselben Looks.
static func look_geben(p: Dictionary, liste: Array) -> void:
	var n := Werte.NEMESIS_LOOK_FARBEN.size()
	if int(p.get("look", -1)) >= 0 and int(p["look"]) < n:
		return
	var belegt := {}
	for q: Dictionary in liste:
		if int(q.get("look", -1)) >= 0:
			belegt[int(q["look"])] = true
	var start := posmod(int(p.get("id", 0)) * 3, n)
	p["look"] = start
	for i in n:
		if not belegt.has((start + i) % n):
			p["look"] = (start + i) % n
			return


static func dienstgrad(p: Dictionary) -> String:
	return DIENSTGRADE[clampi(int(p.get("rang", 0)), 0, DIENSTGRADE.size() - 1)]


## „Gefreiter Vex ‚der Pünktliche‘“ (namenlos: leer)
static func voller_name(p: Dictionary) -> String:
	if bool(p.get("sonde", false)):
		return str(p["name"])   # C3: Sonde 7 selbst – kein Dienstgrad
	if p.is_empty() or int(p.get("rang", 0)) <= 0 or str(p.get("name", "")) == "":
		return ""
	var s := "%s %s" % [dienstgrad(p), str(p["name"])]
	if str(p.get("beiname", "")) != "":
		s += " ‚%s‘" % str(p["beiname"])
	return s


static func benannt(p: Dictionary) -> bool:
	return not p.is_empty() and int(p.get("rang", 0)) >= 1


## „Brakks Bezwinger · Unbelehrbar“ (ohne Titel: leer)
static func titel_text(p: Dictionary) -> String:
	var t: Variant = p.get("titel", [])
	return " · ".join(PackedStringArray(t as Array)) if t is Array else ""


static func hat_titel(p: Dictionary, titel: String) -> bool:
	var t: Variant = p.get("titel", [])
	return t is Array and (t as Array).has(titel)


static func titel_geben(p: Dictionary, titel: String) -> void:
	if not (p.get("titel", null) is Array):
		p["titel"] = []
	if not (p["titel"] as Array).has(titel):
		(p["titel"] as Array).append(titel)


## Anzeige in Bericht, Banner und Karte: „Gefreiter Pell ‚der Entschärfer‘ · Unbelehrbar“
static func name_mit_titel(p: Dictionary) -> String:
	var s := voller_name(p)
	var t := titel_text(p)
	return s if s == "" or t == "" else "%s · %s" % [s, t]


## Anzeige gespeicherter Sätze (Chronik, Namen, Bilanz): die Daten bleiben deutsch, übersetzt wird erst hier – als ganzer
## Satz aus der PO-Datei, sonst nach einem Muster aus SAETZE (die Teile in %s ebenso), sonst Dienstgrad und Beiname
## eines Namens („Gefreiter Vex ‚der Pünktliche‘“). Auf Deutsch kommt der Text unverändert zurück.
const SAETZE: Array[String] = [
	"Stand %d : %d %s", "%d : %d %s", "Feldbeförderung: %s", "Rang %d: %s", "%d. Bergung – Zusatztitel „%s“",
	"von Brakk kampfunfähig geschossen (Bergung %d)", "Schwäche gezeigt: %s", "%s degradiert – %s nimmt seinen Platz in der Liste",
	"hat sich etwas abgeschaut (%s): %s", "hat sich deine häufigste Angewohnheit abgeschaut: %s", "%s versetzt",
	"%s endgültig ausgeschaltet", "hat Brakk mehr als %d %% eines Lebensbalkens genommen", "%s degradiert", "kopiert %s",
]
static var _muster := {}


static func satz(text: String) -> String:
	if Sprache.wahl != "en" or text == "":
		return text
	var ganz := Sprache.t(text)
	if ganz != text:
		return ganz
	if text.contains(" · "):
		return " · ".join(PackedStringArray(Array(text.split(" · ")).map(func(t: String) -> String: return satz(t))))
	for m: String in SAETZE:
		if not _muster.has(m):
			_muster[m] = _muster_bauen(m)
		var t := (_muster[m][0] as RegEx).search(text)
		if t == null:
			continue
		var teile: Array = []
		for i in (_muster[m][1] as Array).size():
			teile.append(int(t.get_string(i + 1)) if _muster[m][1][i] == "d" else satz(t.get_string(i + 1)))
		return Sprache.t(m) % teile
	for grad: String in DIENSTGRADE:
		if grad != "" and text.begins_with(grad + " "):
			var rest := text.substr(grad.length() + 1)
			if rest.contains(" ‚") and rest.ends_with("‘"):
				return Sprache.t("%s %s ‚%s‘") % [Sprache.t(grad), rest.get_slice(" ‚", 0), Sprache.t(rest.get_slice(" ‚", 1).trim_suffix("‘"))]
			return "%s %s" % [Sprache.t(grad), rest]
	return text


## Muster als [RegEx, Arten], einmal gebaut; nutzt auch BrakkSieg für die gespeicherten Zeilen des Befehl-24-Berichts.
static func muster(m: String) -> Array:
	if not _muster.has(m):
		_muster[m] = _muster_bauen(m)
	return _muster[m]


## Muster „Rang %d: %s“ → [RegEx ^Rang (\d+): (.+?)$, ["d", "s"]]
static func _muster_bauen(m: String) -> Array:
	var re := "^"
	var arten: Array = []
	var i := 0
	while i < m.length():
		if m[i] == "%" and i + 1 < m.length():
			var a := m[i + 1]
			re += "(.+?)" if a == "s" else ("(\\d+)" if a == "d" else "%")
			if a == "s" or a == "d":
				arten.append(a)
			i += 2
			continue
		re += ("\\" + m[i]) if "\\.^$|?*+()[]{}".contains(m[i]) else m[i]
		i += 1
	return [RegEx.create_from_string(re + "$"), arten]


## Anzeige im Spiel (Befehl 24, Bossarena, Deathscreen, Hangar): „Morr ‚Turbo‘“ – ohne Dienstgrad, den zeigen die
## Rangwinkel. Gespeichert, verglichen und in der Boss-Ankündigung steht voller_name.
static func anzeige_name(p: Dictionary) -> String:
	if bool(p.get("sonde", false)):
		return str(p["name"])
	if not benannt(p) or str(p.get("name", "")) == "":
		return ""
	var b := str(p.get("beiname", ""))
	return str(p["name"]) if b == "" else Sprache.t("%s ‚%s‘") % [str(p["name"]), Sprache.t(b)]


## Wie anzeige_name, mit Zusatztiteln: „Morr ‚Turbo‘ · Unbelehrbar“.
static func anzeige_mit_titel(p: Dictionary) -> String:
	var s := anzeige_name(p)
	var t := titel_text(p)
	return s if s == "" or t == "" else "%s · %s" % [s, satz(t)]


## Lebt die Einheit noch (nicht gefallen, nicht kampfunfähig)? Auch im Bild, in dem sie fällt.
static func lebt(x: Variant) -> bool:
	return is_instance_valid(x) and x is Einheit and not (x as Einheit).is_queued_for_deletion() and not (x as Einheit).kampfunfaehig and (x as Einheit).leben > 0.0


## Reihenfolge für den Elitetrupp: wer im Schild wartet vor denen im Feld, dann Rang, dann Siege über Brakk.
func _vorrang(p: Dictionary) -> int:
	return (0 if einheit_von(p) != null else 10000) + int(p["rang"]) * 100 + int((p["bilanz"] as Dictionary)["er"])


func person_von(e: Einheit) -> Dictionary:
	if e == null or not is_instance_valid(e):
		return {}
	var p: Variant = _person_von.get(e.get_instance_id(), null)
	return p as Dictionary if p is Dictionary else {}


## die Einheit, mit der Sonde 7 gerade selbst im Duell steht – sie hat keinen Datensatz und wird nie
## befördert (sonst bekäme ein neuer Namenloser ihre Tat).
func ist_sonde_einheit(e: Einheit) -> bool:
	return e != null and o24 != null and o24.herausforderer != null and o24.herausforderer.ist_sonde() and o24.herausforderer.einheit == e


func einheit_von(p: Dictionary) -> Einheit:
	var e: Variant = _einheit_von.get(int(p.get("id", -1)), null)
	if is_instance_valid(e) and e is Einheit:
		return e as Einheit
	return null


func benannte() -> Array:
	return personen.filter(func(p: Dictionary) -> bool: return benannt(p))


func _zuordnen(e: Einheit, p: Dictionary) -> void:
	_person_von[e.get_instance_id()] = p
	_einheit_von[int(p["id"])] = e
	(p["lauf"] as Dictionary)["dabei"] = true


func _chronik(p: Dictionary, text: String) -> void:
	(p["chronik"] as Array).append({"zeit": zeit(), "text": text, "datum": Time.get_date_string_from_system()})
	print("NEMESIS %s: %s" % [voller_name(p) if benannt(p) else "Namenlose Elite #%d" % int(p["id"]), text])


## Truppenart einer Einheit (über den Namen in Werte.EINHEITEN)
static func art_von(e: Einheit) -> String:
	var n := str(e.daten.get("name", ""))
	for t: String in Werte.FABRIK_EINHEITEN:
		if str((Werte.EINHEITEN[t] as Dictionary).get("name", "")) == n:
			return t
	return "technogunner"


func _eigenname() -> String:
	var frei: Array = []
	var vergeben := {}
	for p: Dictionary in personen + versetzt + ausgeschaltet:   # Namen dieses Laufs nicht doppelt vergeben
		vergeben[str(p["name"])] = true
	for n: String in EIGENNAMEN:
		if not vergeben.has(n):
			frei.append(n)
	if frei.is_empty():
		return str(Zufall.waehle(EIGENNAMEN as Array))
	return str(Zufall.waehle(frei))


# ------------------------------------------------------------------ Die Drei vom Appell

## Verrat-Sequenz: die drei Technogunner werden Personen mit Namen (Rang 1) – nur im allerersten Lauf (22.11., Teil 6:
## danach stehen sie in der Liste oder sind ausgeschaltet bzw. versetzt). Stehen sie noch in der Liste, tragen die drei
## Technogunner der Sequenz ihre Namen.
func appell(einheiten: Array) -> void:
	var da := {}
	for p: Dictionary in personen:
		if bool(p.get("appell", false)):
			da[str(p["name"])] = p
	for i in APPELL.size():
		var a: Array = APPELL[i]
		var p: Dictionary = da.get(str(a[0]), {})
		if p.is_empty() and not erster_lauf:
			continue
		if p.is_empty():
			p = neue_person(str(a[2]), 1, str(a[0]), str(a[1]))
			p["appell"] = true
			p["staerke"] = ["nerven", "zaeh", "sprengfest"][i]
			p["schwaeche"] = ["nachtragend", "nachladen", "feuer"][i]
			p["faehigkeit"] = ["unterdrueckung", "markierung", "sperrbrand"][i]
			_chronik(p, "Beim Appell: hat auf Befehl 24 die Waffe auf Brakk gerichtet")
		if i >= einheiten.size():
			continue
		var e := einheiten[i] as Einheit
		if is_instance_valid(e) and benannt(p):
			_zuordnen(e, p)
			(p["lauf"] as Dictionary)["dabei"] = false   # die Sequenz zählt nicht als Einsatz
			_rang_bild(e, int(p["rang"]))
			NemesisLook.anziehen(e, int(p.get("look", -1)))
			e.set_meta("nemesis_umriss", umriss_farbe(p))


## Nach der Sequenz treten die Drei ab: Beam in den Schild – sie rüsten um und kommen mit dem ersten Elitetrupp wieder.
func appell_abtreten(einheiten: Array) -> void:
	for x: Variant in einheiten:
		if x is Einheit and is_instance_valid(x):
			_wegbeamen(x as Einheit)


# ------------------------------------------------------------------ Elitetrupp

## Elitetrupp aus NEMESIS_ELITE_GRUNDZAHL Personen, möglichst eine je Truppenart und immer mit einem Schildträger
## (Technogunner). Je Art zuerst Benannte, dann schon bekannte Namenlose dieses Laufs, dann neue. Wer noch lebend im Feld steht (Feldbeförderte), stößt dazu. Gibt die
## Mitglieder zurück (neu erzeugte und beigetretene).
func elitetrupp(quellen: Array[Vector2i]) -> Array:
	elitewellen += 1
	if elitewellen == Werte.NEMESIS_GARANTIE_WELLE and feld_n == 0:
		_garantie()
	var dabei: Array = []
	var namen := benannte().filter(func(p: Dictionary) -> bool: return bool((p["lauf"] as Dictionary).get("erlaubt", true)))   # Teil 6: aus der Liste gezogen oder neu
	namen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _vorrang(a) > _vorrang(b))
	namen = namen.filter(func(p: Dictionary) -> bool: return not _im_einsatz_elite(p))
	var bekannte := personen.filter(func(p: Dictionary) -> bool: return not benannt(p) and einheit_von(p) == null)
	for art: String in ["technogunner", "scharfschuetze", "plasmawerfer"]:
		var passend := (namen + (bekannte if art == "technogunner" else [])).filter(func(p: Dictionary) -> bool: return str(p["art"]) == art)
		if not passend.is_empty():
			dabei.append(passend[0])
		elif art == "technogunner":
			dabei.append(neue_person(art))
	for p: Dictionary in namen + bekannte:
		if dabei.size() < Werte.NEMESIS_ELITE_GRUNDZAHL and not dabei.has(p):
			dabei.append(p)
	for art: String in ["scharfschuetze", "plasmawerfer"]:
		if dabei.size() < Werte.NEMESIS_ELITE_GRUNDZAHL and dabei.all(func(p: Dictionary) -> bool: return str(p["art"]) != art):
			dabei.append(neue_person(art))
	var aus: Array = []
	var appell_dabei: Array[String] = []
	for nr in dabei.size():
		var p: Dictionary = dabei[nr]
		var lebt := einheit_von(p)
		if lebt != null:
			_aus_trupp(lebt)   # Feldbeförderte stoßen zum Elitetrupp
			aus.append(lebt)
			continue
		var e := o24._neue_truppe(str(p["art"]), quellen[nr % quellen.size()], 4)
		e.max_leben *= Werte.ELITE_WELLE_LEBEN
		e.leben = e.max_leben
		einkleiden(e, p)
		aus.append(e)
		var doppel := gewohnheiten.doppelgaenger(e, p, quellen[nr % quellen.size()]) if gewohnheiten != null else null
		if doppel != null:
			aus.append(doppel)   # Doppelgänger – flackert, kein Name
		if str(p.get("staerke", "")) == "verstaerkung":
			for j in 2:
				aus.append(o24._neue_truppe("technogunner", quellen[nr % quellen.size()], 1))
		if bool(p.get("appell", false)) and str(p["art"]) != "technogunner":
			appell_dabei.append(str(p["name"]))
	if not _appell_gemeldet and appell_dabei.size() >= 2:
		_appell_gemeldet = true   # zwei der Drei vom Appell haben bis zum ersten Elitetrupp umgerüstet
		_sonde(tr("%s und %s haben umgerüstet – Scharfschützengewehr und Plasmawerfer. Der Appell ist vollzählig, Kommandant.") % [appell_dabei[0], appell_dabei[1]])
	var namen_txt: PackedStringArray = []
	for p: Dictionary in dabei:
		if benannt(p):
			namen_txt.append(voller_name(p))
			_elite_tafel(p)   # je Benanntem eine Tafel, nacheinander
	print("NEMESIS Elitewelle %d: %d Personen (%s)" % [elitewellen, dabei.size(), ", ".join(namen_txt)])
	return aus


## Auftritt eines Benannten – Dienstgrad, Name und Beiname, darunter Truppenart und Fähigkeit, rechts
## der Stand gegen Brakk.
func _elite_tafel(p: Dictionary) -> void:
	var faehig := PackedStringArray(NemesisFaehigkeiten.von_person(p).map(func(f: Variant) -> String: return tr(NemesisFaehigkeiten.name_von(str(f)))))
	o24.tafeln.zeige({"art": "elite", "titel": anzeige_mit_titel(p), "zeilen": [tr(str(ART_TEXT.get(str(p["art"]), ""))),
		tr("Fähigkeit: %s") % (" · ".join(faehig) if not faehig.is_empty() else "—")], "rechts": satz(bilanz_text(p).trim_prefix("Stand ")),
		"farbe": umriss_farbe(p), "sek": Werte.NEMESIS_TAFEL_SEK, "pause": Werte.NEMESIS_TAFEL_PAUSE})


## Steht diese Person schon in einem Elitetrupp im Feld?
func _im_einsatz_elite(p: Dictionary) -> bool:
	var e := einheit_von(p)
	if e == null:
		return false
	var nr := int(o24.jaeger.get(e.get_instance_id(), -1))
	if nr < 0 or nr >= o24.trupps.size():
		return false
	if ((o24.trupps[nr] as Dictionary).get("eliten", []) as Array).has(e.get_instance_id()):
		return true
	for m: Variant in (o24.trupps[nr] as Dictionary)["mitglieder"]:
		if is_instance_valid(m) and m != e and bool((m as Einheit).daten.get("elite", false)) and not person_von(m as Einheit).is_empty():
			return true
	return false


## Einheit aus ihrem bisherigen Jagdtrupp nehmen.
func _aus_trupp(e: Einheit) -> void:
	var id := e.get_instance_id()
	var nr := int(o24.jaeger.get(id, -1))
	if nr >= 0 and nr < o24.trupps.size():
		((o24.trupps[nr] as Dictionary)["mitglieder"] as Array).erase(e)
	o24.jaeger.erase(id)


## Person auf eine frische Einheit: Rangbonus, Stärke und Schwäche, Narbe, nach einer Bergung −15 % Leben.
func einkleiden(e: Einheit, p: Dictionary) -> void:
	_zuordnen(e, p)
	if benannt(p) and str(p.get("faehigkeit", "")) == "":
		p["faehigkeit"] = NemesisFaehigkeiten.ziehen(str(p["art"]), "", false)   # ältere Einträge ohne Fähigkeit
	elif not benannt(p) and faehigkeiten != null:
		p["faehigkeit"] = faehigkeiten.naechste_fuer(str(p["art"]))   # auch Namenlose können eine Sache
	var rang := int(p["rang"])
	var leben_mal := 1.0 + Werte.NEMESIS_RANG_BONUS * rang
	e.daten = e.daten.duplicate()
	e.daten["schaden"] = float(e.daten["schaden"]) * (1.0 + Werte.NEMESIS_RANG_BONUS * rang)
	match str(p.get("staerke", "")):
		"zaeh":
			leben_mal *= Werte.NEMESIS_ZAEH
		"flink":
			e.daten["tempo"] = float(e.daten["tempo"]) * Werte.NEMESIS_FLINK
	if str(p.get("schwaeche", "")) == "nachladen":
		e.daten["abklingzeit"] = float(e.daten["abklingzeit"]) * Werte.NEMESIS_NACHLADEN
	if bool(p.get("geborgen", false)):
		leben_mal *= Werte.NEMESIS_VERTRIEBEN_LEBEN   # vertrieben: −15 %, dafür mit Erinnerung (Taktik, Teil 5)
		p["geborgen"] = false
	e.max_leben *= leben_mal
	e.leben = e.max_leben
	if benannt(p):
		_rang_bild(e, rang)
		look_geben(p, personen)
		NemesisLook.anziehen(e, int(p["look"]))
		e.set_meta("nemesis_umriss", umriss_farbe(p))
	elif int(p.get("narbe", 0)) > 0:
		e.set_meta("nemesis_umriss", umriss_farbe(p))
	var ag := NemesisGewohnheiten.von_person(p)
	if ag.has("klettern"):
		e.set_meta("wall_reichweite", Werte.NEMESIS_WALL_REICHWEITE)
	if ag.has("fern"):
		var schild := Sprite2D.new()
		schild.name = "Frontschild"   # sprache: fest (Knotenname)
		schild.texture = _frontschild_bild()
		schild.centered = false
		schild.offset = Vector2(6, -30)
		e.add_child(schild)


## Umriss: Benannte orange-golden, jede Narbe dunkler; Namenlose mit Narbe grau.
static func umriss_farbe(p: Dictionary) -> Color:
	var c: Color = Werte.NEMESIS_UMRISS if benannt(p) else Color("9a9aa8")
	return c.darkened(minf(0.6, 0.22 * float(p.get("narbe", 0))))


## Rangwinkel über dem Kopf (Sprite2D-Kind: die HD-Ansicht spiegelt es in die Ego-Sicht).
func _rang_bild(e: Einheit, rang: int) -> void:
	var alt := e.get_node_or_null("Rang")   # sprache: fest (Knotenname)
	if alt != null:
		alt.free()
	if rang <= 0:
		return
	var s := Sprite2D.new()
	s.name = "Rang"   # sprache: fest (Knotenname)
	s.texture = rangwinkel(rang)
	s.centered = false
	var hoehe := float(e._sprite.get("_zelle")) * e._sprite.scale.y * 0.8 + 14.0
	s.offset = Vector2(-7, -float(s.texture.get_height()) - hoehe)
	e.add_child(s)


static var _winkel_cache := {}

## Goldene Winkel übereinander (einer je Rang).
static func rangwinkel(rang: int) -> Texture2D:
	if _winkel_cache.has(rang):
		return _winkel_cache[rang]
	var h := 4 * rang + 3
	var img := Image.create(14, h, false, Image.FORMAT_RGBA8)
	for r in rang:
		var y0 := 4 * r + 1
		for x in 14:
			var y := y0 + floori(absf(float(x) - 6.5) / 3.0)
			for d in 2:
				if y + d < h:
					img.set_pixel(x, y + d, Color("ffd34d") if d == 0 else Color("b8862a"))
	_winkel_cache[rang] = ImageTexture.create_from_image(img)
	return _winkel_cache[rang]


# ------------------------------------------------------------------ Begegnungen und Taten

## Eine Einheit hat auf Brakk geschossen (Einheit._auf_brakk) – die Begegnung läuft (auch wenn er ausweicht).
func schuss(e: Einheit) -> void:
	_beg(e)["zuletzt"] = zeit()


## Begegnung der Einheit (wird angelegt, wenn keine läuft).
func _beg(e: Einheit) -> Dictionary:
	var id := e.get_instance_id()
	if not _begegnung.has(id):
		var nr := int(o24.jaeger.get(id, -1))
		var n := 0
		if nr >= 0 and nr < o24.trupps.size():
			n = ((o24.trupps[nr] as Dictionary)["mitglieder"] as Array).size()
		_begegnung[id] = {"seit": zeit(), "zuletzt": zeit(), "an_brakk": 0.0, "trupp": nr, "trupp_n": n, "kontext": "", "rueckzug": false, "erlitten": 0.0, "taktik": lernen.taktik_von(e) if lernen != null else ""}
	return _begegnung[id]


func _lauf_von(e: Einheit) -> Dictionary:
	var id := e.get_instance_id()
	if not _lauf.has(id):
		_lauf[id] = {"schaden": 0.0, "ueberlebt": 0, "kontext": "", "einheit": e}
	return _lauf[id]


## Treffer einer Einheit auf Brakk (BrakkZiel.nimm_schaden, `schaden` = was bei Brakk ankam).
func brakk_getroffen(id: int, schaden: float) -> void:
	var o: Object = instance_from_id(id)
	if not (o is Einheit) or not is_instance_valid(o):
		return
	var e := o as Einheit
	if e.kampfunfaehig:
		return
	var k: Kommandant = spiel.kommandant
	var b := _beg(e)
	b["zuletzt"] = zeit()
	b["an_brakk"] = float(b["an_brakk"]) + schaden
	var lage := _lage(e)
	b["kontext"] = lage
	var l := _lauf_von(e)
	l["schaden"] = float(l["schaden"]) + schaden
	l["kontext"] = lage
	var p := person_von(e)
	if not p.is_empty():
		var pl: Dictionary = p["lauf"]
		pl["schaden"] = float(pl["schaden"]) + schaden
	# Sichtung: ein anderer hat Brakk für diesen Trupp aufgedeckt
	var nr := int(o24.jaeger.get(id, -1))
	if _sichtungen.has(nr):
		var s: Dictionary = _sichtungen[nr]
		_sichtungen.erase(nr)
		if zeit() <= float(s["bis"]) and is_instance_valid(s["wer"]) and s["wer"] != e:
			befoerdern(s["wer"] as Einheit, "sichtung")
	# unterbrochen: beim Sabotieren, am Med-Kit oder beim Setzen einer Sprengladung
	if not o24.sabo.is_empty():
		befoerdern(e, "sabotage")
	elif zeit() - _medkit_zeit <= Werte.NEMESIS_UNTERBRECHUNG_SEK:
		befoerdern(e, "medkit")
	elif zeit() - _ladung_zeit <= Werte.NEMESIS_UNTERBRECHUNG_SEK:
		befoerdern(e, "ladung")
	elif k != null and float(b["an_brakk"]) > Werte.NEMESIS_BEGEGNUNG_ANTEIL * k.max_leben:
		befoerdern(e, "anteil", lage)


## Lage beim Treffer (für den Beinamen): hinterhalt, wall, brand, dach, luft, fern, nah oder "".
func _lage(e: Einheit) -> String:
	var k: Kommandant = spiel.kommandant
	if k == null:
		return ""
	var zu_e := e.position - k.position
	var ego: EgoModus = spiel.ego
	if ego != null and zu_e.length() > 1.0:
		var blick := Vector2(-sin(ego.gier), -cos(ego.gier))
		if blick.dot(zu_e.normalized()) < -0.5:
			return "hinterhalt"
	if e.in_stellung():
		return "wall"
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	if bg != null:
		for br: Dictionary in bg.braende:
			if k.position.distance_to(br["mitte"] as Vector2) <= float(br["r"]):
				return "brand"
	if k.oben:
		return "dach"
	if ego != null and ego.hoehe - ego._boden() > 0.3:
		return "luft"
	var d := zu_e.length() / Werte.ZELLE
	if d > Werte.NEMESIS_FERN:
		return "fern"
	if d < Werte.NEMESIS_NAH:
		return "nah"
	return ""


## Brakk hat eine Einheit getroffen (Order24.treffer) – auch das gehört zur Begegnung.
## Schaden, den die Einheit in der Begegnung genommen hat (für den Wert ihrer Taktik).
func erlitten(e: Einheit, menge: float) -> void:
	if menge > 0.0 and is_instance_valid(e) and not e.kampfunfaehig:
		var b := _beg(e)
		b["erlitten"] = float(b.get("erlitten", 0.0)) + menge


func von_brakk(e: Einheit) -> void:
	_beg(e)["zuletzt"] = zeit()
	if lernen != null:
		lernen.treffer_abstand(e)   # Brakks Lieblingsabstand
	var p := person_von(e)
	if benannt(p) and not bool((p["lauf"] as Dictionary).get("wiedersehen", false)):
		(p["lauf"] as Dictionary)["wiedersehen"] = true
		_wiedersehen(p)   # erster Treffer auf ihn in diesem Lauf


## Brakk ist gefallen – `id` gab den letzten Treffer: Beförderung (Rang 2) bzw. Rang +1 und „Brakks Bezwinger“.
func brakk_erledigt(id: int) -> void:
	var o: Object = instance_from_id(id)
	if not (o is Einheit) or not is_instance_valid(o) or not erledigt_von.is_empty():
		return
	var e := o as Einheit
	if ist_sonde_einheit(e):
		return   # Sonde 7 – der Herausforderer trägt sie in brakk_faellt ein
	var p := person_von(e)
	# für den Deathscreen – wie, womit, die wievielte Begegnung, vorher namenlos?
	erledigt_info = {"lage": _lage(e), "art": art_von(e), "namenlos": not benannt(p), "rang_vorher": int(p.get("rang", 0)),
		"begegnung": int(p.get("begegnungen", 0)) + 1, "faehigkeit": faehigkeiten.letzte_von(e) if faehigkeiten != null else "", "gewohnheit": gewohnheiten.womit(e) if gewohnheiten != null else "", "taktik": lernen.taktik_von(e) if lernen != null else ""}
	if benannt(p):
		var pl: Dictionary = p["lauf"]
		if not bool(pl["rang_plus"]) and int(p["rang"]) < Werte.NEMESIS_RANG_MAX:
			p["rang"] = int(p["rang"]) + 1
			pl["rang_plus"] = true
			_rang_bild(e, int(p["rang"]))
	else:
		befoerdern(e, "letzter_treffer")
		p = person_von(e)
	if p.is_empty():
		return
	titel_geben(p, TITEL_BEZWINGER)
	var bil: Dictionary = p["bilanz"]
	bil["er"] = int(bil["er"]) + 1
	erledigt_von = p
	_chronik(p, "hat Brakk erledigt – „Brakks Bezwinger“")


## Med-Kit genommen / Sprengladung gesetzt: Treffer kurz danach gelten als „unterbrochen“.
func medkit() -> void:
	_medkit_zeit = zeit()
	if gewohnheiten != null:
		gewohnheiten.zaehle("medkit")


func ladung() -> void:
	_ladung_zeit = zeit()
	if gewohnheiten != null:
		gewohnheiten.zaehle("sprengen")


static var _schild_tex: Texture2D = null

## Frontschild (Teil 4): schmale cyanfarbene Platte vor der Figur.
static func _frontschild_bild() -> Texture2D:
	if _schild_tex == null:
		var img := Image.create(6, 18, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.45, 0.85, 1.0, 0.85))
		for y in 18:
			img.set_pixel(0, y, Color(0.9, 1.0, 1.0))
			img.set_pixel(5, y, Color(0.2, 0.5, 0.7))
		_schild_tex = ImageTexture.create_from_image(img)
	return _schild_tex


## Eine Einheit hat Brakk für den Trupp `nr` aufgedeckt (Stellung meldet bzw. Jäger sieht ihn zuerst).
func sichtung(wer: Einheit, nr: int) -> void:
	if wer == null or not is_instance_valid(wer) or nr < 0:
		return
	_sichtungen[nr] = {"wer": wer, "bis": zeit() + Werte.NEMESIS_SICHTUNG_SEK}


## Sprengladung explodiert: Faktor auf ihren Schaden (sprengfest) …
func spreng_faktor(e: Einheit) -> float:
	var p := person_von(e)
	if str(p.get("staerke", "")) == "sprengfest":
		p["staerke_bekannt"] = true
		return Werte.NEMESIS_SPRENGFEST
	return 1.0


## … und wer im Umkreis stand und noch lebt, hat sie überlebt.
func sprengung_ueberlebt(e: Einheit) -> void:
	if is_instance_valid(e) and not e.kampfunfaehig and e.leben > 0.0:
		befoerdern(e, "sprengung")


## Eliten schießen genauer (Anteil der Streuung).
func genau(e: Einheit) -> float:
	var g := Werte.NEMESIS_GENAU if not person_von(e).is_empty() or bool(e.daten.get("elite", false)) else 1.0
	return g * (o24.taktik.streuung(e) if o24 != null and o24.taktik != null else 1.0)   # im Gehen etwas ungenauer


# ------------------------------------------------------------------ Feldbeförderung

## Befördert eine namenlose Einheit (Bedingung `grund`, Lage `lage` für den Beinamen). true = befördert.
func befoerdern(e: Einheit, grund: String, lage: String = "") -> bool:
	if e == null or not is_instance_valid(e) or e.kampfunfaehig or e.ist_pilot or ist_sonde_einheit(e):
		return false
	var p := person_von(e)
	if benannt(p):
		return false
	var letzter := grund == "letzter_treffer"
	if not letzter and feld_n >= Werte.NEMESIS_FELD_MAX:
		return false
	if p.is_empty():
		p = neue_person(art_von(e))
		_zuordnen(e, p)
	p["rang"] = 2 if letzter else 1
	(p["lauf"] as Dictionary)["rang_plus"] = true
	(p["lauf"] as Dictionary)["neu"] = true   # Teil 6: Neue verdrängen am Laufende, werden nicht selbst versetzt
	(p["lauf"] as Dictionary)["wiedersehen"] = true   # wer gerade befördert wurde, braucht keine Wiedersehens-Zeile
	p["name"] = _eigenname()
	p["lage"] = _befoerderungs_lage(grund, lage, e)
	p["beiname"] = spitzname()
	p["tat"] = grund   # die Tat wird gemerkt (für spätere Titel und die Anzeige)
	_staerke_schwaeche(p, grund)
	p["faehigkeit"] = NemesisFaehigkeiten.ziehen(str(p["art"]), lage if lage != "" else str(_lauf_von(e)["kontext"]), o24.in_deckung)   # passend zur Tat
	if not letzter:
		feld_n += 1
	befoerderungen.append({"person": p, "grund": grund, "zeit": zeit()})
	_chronik(p, "Feldbeförderung: %s" % str(TAT_TEXT.get(grund, grund)))
	# sichtbar: Rangwinkel, Umriss, Leben aufgefüllt (mit Rangbonus und Stärke), Einblendung, Sonde 7
	var mal := 1.0 + Werte.NEMESIS_RANG_BONUS * int(p["rang"])
	if str(p["staerke"]) == "zaeh":
		mal *= Werte.NEMESIS_ZAEH
	e.max_leben *= mal
	e.leben = e.max_leben
	_rang_bild(e, int(p["rang"]))
	look_geben(p, personen)
	NemesisLook.anziehen(e, int(p["look"]))
	e.set_meta("nemesis_umriss", umriss_farbe(p))
	var nm := anzeige_name(p)
	var ruf := tr(SONDE_BEFOERDERUNG[randi() % SONDE_BEFOERDERUNG.size()]) % nm
	if letzter:
		_sonde(ruf)   # Brakk ist gefallen: die Beförderung zeigt der Deathscreen
	else:
		# sichtbar – Zeitlupe, Tafel mit der Tat, leuchtender Rangwinkel; Sonde 7 erst nach der Tafel
		o24.tafeln.zeige({"art": "befoerderung", "titel": tr("Feldbeförderung: %s") % nm, "zeilen": [tr("%s %s.") % [str(p["name"]), tr(str(TAT_TEXT.get(grund, grund)))]],
			"farbe": Werte.NEMESIS_UMRISS, "sek": Werte.NEMESIS_BEFOERDERUNG_SEK, "pause": 0.4, "danach": _sonde.bind(ruf)})
		if spiel.ego != null:
			spiel.ego.befoerderungs_lupe(e)
		_winkel_leuchten(e)
	Ton.spiele(spiel, "boss_auftritt", -8.0, 0.0, "alert")
	return true


## „Vex hat Brakks Sprengladung überlebt.“
static func tat_satz(wer: String, grund: String) -> String:
	return "%s %s." % [wer, str(TAT_TEXT.get(grund, grund))]


## Der Rangwinkel über dem Kopf blitzt auf und pulst ein paar Mal.
func _winkel_leuchten(e: Einheit) -> void:
	var s := e.get_node_or_null("Rang") as Sprite2D   # sprache: fest (Knotenname)
	if s == null:
		return
	var tw := s.create_tween()
	for i in Werte.NEMESIS_WINKEL_LEUCHTEN:
		tw.tween_property(s, "modulate", Color(2.6, 2.4, 1.4), 0.08)
		tw.parallel().tween_property(s, "scale", Vector2(1.7, 1.7), 0.08)
		tw.tween_property(s, "modulate", Color.WHITE, 0.22)
		tw.parallel().tween_property(s, "scale", Vector2.ONE, 0.22)


## Lexikon (Reiter Brakk): die Auslöser einer Feldbeförderung – erzeugt aus TAT_TEXT.
static func lexikon_karte() -> Dictionary:
	var ausloeser := [["zwei_begegnungen"], ["anteil"], ["rest"], ["medkit", "sabotage", "ladung"], ["sprengung"], ["sichtung"], ["letzter_treffer"]]
	var zeilen: Array = []
	for i in ausloeser.size():
		var teile := PackedStringArray()
		for grund: String in ausloeser[i]:
			teile.append(Sprache.t(str(TAT_TEXT[grund])))
		zeilen.append(Sprache.t("%d. %sDie Einheit %s.") % [i + 1, Sprache.t("Brakk unterbrochen: ") if teile.size() > 1 else "", Sprache.t(" – oder ").join(teile)])
	return {"name": "Befehl 24 · Feldbeförderung", "unter": Sprache.t("wie sich eine Truppe einen Namen verdient"), "marke": Sprache.t("%d Auslöser") % ausloeser.size(),
		"marke_farbe": Color("ffb84d"), "bild": {"symbol": "buch", "farbe": Color("ffb84d")},
		"werte": [[Sprache.t("je Lauf"), Sprache.t("höchstens %d") % Werte.NEMESIS_FELD_MAX], [Sprache.t("Rang"), Sprache.t("1 · letzter Treffer 2")]],
		"abschnitte": [[Sprache.t("Die Auslöser"), Color("ffb84d"), zeilen],
			[Sprache.t("Garantie"), Color("7fe0ff"), [Sprache.t("Bis zur %d. Elitewelle noch niemand befördert: Die Einheit %s.") % [Werte.NEMESIS_GARANTIE_WELLE, Sprache.t(str(TAT_TEXT["garantie"]))]]],
			[Sprache.t("Gut zu wissen"), Color("8b95a3"), [Sprache.t("Der letzte Treffer zählt nicht zur Grenze je Lauf."), Sprache.t("Jeder Benannte bekommt einen eigenen Spitznamen – nie zweimal derselbe.")]]]}


## Lage bei der Beförderung (gespeichert; Regeln wie „Brandfeld: fürchtet kein Feuer“ hängen daran): bei Volltreffer,
## Wiedergänger und Garantie der Zustand („knapp“, „frueh“) oder die Lage beim Treffer, sonst "".
func _befoerderungs_lage(grund: String, lage: String, e: Einheit) -> String:
	if grund not in ["anteil", "zwei_begegnungen", "garantie"]:
		return ""
	if e.leben < e.max_leben * Werte.NEMESIS_KNAPP:
		return "knapp"
	if lage == "":
		lage = str(_lauf_von(e)["kontext"])
	if BEINAME_LAGE.has(lage):
		return lage
	return "frueh" if o24.phase() in ["flucht", "sabotage"] else ""


## Ein freier Spitzname aus SPITZNAMEN (Zufall), nie doppelt unter allen gespeicherten Personen – auch Degradierten
## und Ausgeschalteten aus der Chronik. "" = keiner mehr frei (dann ohne Beinamen).
func spitzname() -> String:
	var belegt := {}
	for p: Dictionary in personen:
		belegt[str(p.get("beiname", ""))] = true
	for c: Variant in chronik_global:
		if c is Dictionary and (c as Dictionary).get("person", null) is Dictionary:
			belegt[str(((c as Dictionary)["person"] as Dictionary).get("beiname", ""))] = true
	return _freier_spitzname(belegt)


static func _freier_spitzname(belegt: Dictionary) -> String:
	var frei: Array = SPITZNAMEN.filter(func(n: String) -> bool: return not belegt.has(n))
	return "" if frei.is_empty() else str(Zufall.waehle(frei))




## Stärke und Schwäche: meist passend zur Tat, sonst gezogen (ohne Widersprüche).
func _staerke_schwaeche(p: Dictionary, grund: String) -> void:
	var st := str(TAT_STAERKE.get(grund, ""))
	if st == "" or Zufall.f() < 0.25:
		st = str(Zufall.waehle(STAERKEN.keys()))
	p["staerke"] = st
	var sw := str(TAT_SCHWAECHE.get(grund, ""))
	if sw == "" or Zufall.f() < 0.25:
		var liste: Array = SCHWAECHEN.keys()
		if str(p.get("lage", "")) == "brand":
			liste.erase("feuer")   # befördert im Brandfeld: fürchtet kein Feuer
		if st == "nerven":
			liste.erase("nerven_letzter")
		sw = str(Zufall.waehle(liste))
	if st == "nerven" and sw == "nerven_letzter":
		sw = "nachtragend"
	p["schwaeche"] = sw


## Garantie: bis zur zweiten Elitewelle keine Feldbeförderung → die lebende Einheit mit dem meisten Schaden an Brakk.
func _garantie() -> void:
	var beste: Einheit = null
	var wert := -1.0
	for id: int in _lauf:
		var l: Dictionary = _lauf[id]
		var e: Variant = l["einheit"]
		if is_instance_valid(e) and not (e as Einheit).kampfunfaehig and not benannt(person_von(e as Einheit)) and not ist_sonde_einheit(e as Einheit) and float(l["schaden"]) > wert:
			wert = float(l["schaden"])
			beste = e as Einheit
	if beste == null:
		# niemand hat getroffen: die Truppe am nächsten an Brakk
		var k: Kommandant = spiel.kommandant
		var d := INF
		for x: Variant in o24._truppen():
			var u := x as Einheit
			if not u.kampfunfaehig and not benannt(person_von(u)) and not ist_sonde_einheit(u) and k != null and u.position.distance_to(k.position) < d:
				d = u.position.distance_to(k.position)
				beste = u
	if beste != null and befoerdern(beste, "garantie"):
		print("NEMESIS Garantie: %s (%.0f Schaden an Brakk)" % [voller_name(person_von(beste)), maxf(0.0, wert)])


# ------------------------------------------------------------------ Herausforderer (26.11., Paul)

## Aus den Benannten: die beste Bilanz gegen Brakk – bevorzugt, wer Brakk den letzten Treffer gab (Tat), oder wer mindestens
## HERAUSFORDERER_BEVORZUGT_RANG hat. {} = keiner.
static func bester_herausforderer(liste: Array) -> Dictionary:
	var bevorzugt := liste.filter(func(p: Dictionary) -> bool: return str(p.get("tat", "")) == "letzter_treffer" or int(p["rang"]) >= Werte.HERAUSFORDERER_BEVORZUGT_RANG)
	var wahl: Dictionary = {}
	for p: Dictionary in (bevorzugt if not bevorzugt.is_empty() else liste):
		if wahl.is_empty() or _guete(p) > _guete(wahl):
			wahl = p
	return wahl


## Wer tritt an? Der Beste aus der Liste. 26.11. (Paul, C1): `vorher` = der Herausforderer davor – er kommt im selben
## Lauf nicht wieder, und seine Truppenart auch nicht (Rotation; seine Lernwerte bleiben für spätere Läufe). Gibt es
## keinen passenden Benannten, wird die Truppe anderer Art mit dem meisten Schaden an Brakk auf der Stelle befördert.
## Er allein trägt danach den Titel.
func herausforderer_waehlen(vorher: Dictionary = {}) -> Dictionary:
	var ohne_art := "" if vorher.is_empty() else str(vorher.get("art", ""))
	var p := bester_herausforderer(benannte().filter(func(q: Dictionary) -> bool: return q != vorher and str(q["art"]) != ohne_art))
	if p.is_empty():
		p = _herausforderer_befoerdern(ohne_art)
	if p.is_empty():
		return {}
	for q: Dictionary in personen + versetzt + ausgeschaltet:
		if q.get("titel", null) is Array:
			(q["titel"] as Array).erase(TITEL_HERAUSFORDERER)
	titel_geben(p, TITEL_HERAUSFORDERER)
	(p["lauf"] as Dictionary)["erlaubt"] = true
	(p["lauf"] as Dictionary)["dabei"] = true
	return p


## C3 (26.11., Paul): Sonde 7 als Boss – ein eigener Datensatz, der in keiner Liste steht (kein Benannter, kein Hangar-
## Platz außer dem Podest im Bericht). Titel „Kommandantin“.
const TITEL_KOMMANDANTIN := "Kommandantin"

static func sonde_person() -> Dictionary:
	return {"id": -7, "sonde": true, "art": "technogunner", "rang": 4, "name": "Sonde 7", "beiname": "", "titel": [TITEL_KOMMANDANTIN],
		"tat": "", "faehigkeit": "", "angewohnheit": "", "staerke": "", "schwaeche": "", "staerke_bekannt": false, "schwaeche_bekannt": false,
		"bilanz": {"er": 0, "brakk": 0}, "begegnungen": 0, "bergungen": 0, "narbe": 0, "geborgen": false, "taktik": {}, "chronik": [],
		"look": -1, "duell": {}, "vergeltung": "", "lauf": {"dabei": true, "schaden": 0.0, "geborgen": false, "rang_plus": false,
		"begegnungen": 0, "bergungen": 0, "erlaubt": false, "neu": false, "wiedersehen": false}}


## Kein Benannter da: die lebende Truppe mit dem meisten Schaden an Brakk, sonst die nächste, sonst eine neue aus einer
## Fabrik – sofort Rang 2. `ohne_art`: diese Truppenart nicht (Rotation, C1).
func _herausforderer_befoerdern(ohne_art: String = "") -> Dictionary:
	var beste: Einheit = null
	var wert := -1.0
	for id: int in _lauf:
		var x: Variant = (_lauf[id] as Dictionary)["einheit"]
		if Nemesis.lebt(x) and not (x as Einheit).ist_pilot and art_von(x as Einheit) != ohne_art and float((_lauf[id] as Dictionary)["schaden"]) > wert:
			wert = float((_lauf[id] as Dictionary)["schaden"])
			beste = x as Einheit
	if beste == null:
		var k: Kommandant = spiel.kommandant
		var nah := INF
		for y: Variant in o24._truppen():
			var u := y as Einheit
			if Nemesis.lebt(u) and not u.ist_pilot and art_von(u) != ohne_art and k != null and u.position.distance_to(k.position) < nah:
				nah = u.position.distance_to(k.position)
				beste = u
	if beste == null:
		for z: Vector2i in spiel.fabriken:
			if str(spiel.fabriken[z]["typ"]) != "pilot" and str(spiel.fabriken[z]["typ"]) != ohne_art:
				beste = o24._neue_truppe(str(spiel.fabriken[z]["typ"]), z, 4)
				break
	if beste == null:
		return {}
	var p := person_von(beste)
	if p.is_empty():
		p = neue_person(art_von(beste))
		_zuordnen(beste, p)
	p["rang"] = 2
	p["name"] = _eigenname()
	p["lage"] = _befoerderungs_lage("garantie", "", beste)
	p["beiname"] = spitzname()
	p["tat"] = "garantie"
	_staerke_schwaeche(p, "garantie")
	p["faehigkeit"] = NemesisFaehigkeiten.ziehen(str(p["art"]), "", false)
	(p["lauf"] as Dictionary)["neu"] = true
	(p["lauf"] as Dictionary)["rang_plus"] = true
	look_geben(p, personen)
	befoerderungen.append({"person": p, "grund": "garantie", "zeit": zeit()})
	_chronik(p, "Feldbeförderung: %s" % str(TAT_TEXT["garantie"]))
	return p


# ------------------------------------------------------------------ Kampfunfähig und Bergung

## main.lazarett_rettet: Eine Person fällt nicht – sie wird kampfunfähig und nach NEMESIS_BERGUNG_SEK geborgen.
## Namenlose Truppen ohne Datensatz sterben wie bisher.
func rettet(e: Einheit) -> bool:
	var p := person_von(e)
	if p.is_empty() or not o24.laeuft:
		return false
	if e.kampfunfaehig:
		return true
	e.kampfunfaehig = true
	e.halt = false
	if faehigkeiten != null:
		faehigkeiten._zust.erase(e.get_instance_id())   # laufende Fähigkeit bricht ab
	e.leben = 0.0
	if e.posten_zelle != Karte.KEINE and o24.karte.posten.get(e.posten_zelle) == e:
		o24.karte.posten.erase(e.posten_zelle)
	e.posten_zelle = Karte.KEINE
	e.zustand = Einheit.Zustand.BODEN
	e._punkte.clear()
	e._ausstehend.clear()
	e._sprite.scale = Vector2(e._sprite.scale.x, e._sprite.scale.x * 0.45)   # sackt zusammen
	e._sprite.modulate = Color(0.55, 0.55, 0.62)
	var fs := e.get_node_or_null("Frontschild") as CanvasItem   # sprache: fest (Knotenname)
	if fs != null:
		fs.visible = false   # er hält nichts mehr
	_aus_trupp(e)
	o24.ladung_fallen_lassen(e.position)   # Sprengladung fällt trotzdem (Elitetrupp: sicher); 26.11.: liegt 20 s, höchstens 4
	p["bergungen"] = int(p["bergungen"]) + 1
	p["narbe"] = int(p["narbe"]) + 1
	p["geborgen"] = true
	(p["lauf"] as Dictionary)["geborgen"] = true
	(p["lauf"] as Dictionary)["bergungen"] = int((p["lauf"] as Dictionary).get("bergungen", 0)) + 1
	var bil: Dictionary = p["bilanz"]
	bil["brakk"] = int(bil["brakk"]) + 1
	_beg(e)["erlitten"] = e.max_leben   # kampfunfähig = das ganze Leben verloren (für die Taktik)
	_begegnung_ende(e, false)
	if benannt(p) and int(p["bergungen"]) >= Werte.NEMESIS_UNBELEHRBAR_AB and not hat_titel(p, TITEL_UNBELEHRBAR):
		titel_geben(p, TITEL_UNBELEHRBAR)
		_chronik(p, "%d. Bergung – Zusatztitel „%s“" % [int(p["bergungen"]), TITEL_UNBELEHRBAR])
	_chronik(p, "von Brakk kampfunfähig geschossen (Bergung %d)" % int(p["bergungen"]))
	if gewohnheiten != null:
		gewohnheiten.abschauen(p, "kampfunfähig geschossen")   # kommt mit dem zurück, womit Brakk ihn besiegt hat
	if benannt(p) and not (o24.herausforderer != null and o24.herausforderer.ist_er(e)):   # kurze Tafel statt der Meldungszeile; der Herausforderer hat eine eigene
		o24.tafeln.zeige({"art": "vertrieben", "titel": tr("%s vertrieben (%d.)") % [anzeige_name(p), int(p["bergungen"])], "zeilen": [],
			"farbe": Color("7fe0ff"), "sek": Werte.NEMESIS_VERTRIEBEN_TAFEL_SEK, "pause": 0.2})
	kampfunfaehig.append({"einheit": e, "person": p, "bis": zeit() + Werte.NEMESIS_BERGUNG_SEK, "groesse": e._sprite.scale})
	return true


## der Vorlauf der Bergung – Lichtsäule von unten, die Figur hebt ab und schrumpft. Solange Brakk [E]
## hält, wartet der Beam: die Figur bleibt unten.
func _beam_pflegen() -> void:
	var hd: HdAnsicht = spiel.hd if spiel != null else null
	var noch := {}
	for k: Dictionary in kampfunfaehig:
		var x: Variant = k["einheit"]
		if not is_instance_valid(x):
			continue
		var e := x as Einheit
		var id := e.get_instance_id()
		noch[id] = true
		var anteil := 0.0
		if _halten.is_empty() or _halten["eintrag"] != k:
			anteil = clampf(1.0 - (float(k["bis"]) - zeit()) / Werte.NEMESIS_BERGUNG_SEK, 0.0, 1.0)
		k["anteil"] = anteil
		var hoch := smoothstep(0.3, 1.0, anteil)
		e.set_meta("hebt_ab", hoch * Werte.NEMESIS_BEAM_HUB)
		e._sprite.scale = (k["groesse"] as Vector2) * lerpf(1.0, Werte.NEMESIS_BEAM_KLEIN, hoch)
		if hd == null:
			continue
		var saeule: Variant = _beam_bilder.get(id)
		if saeule == null or not is_instance_valid(saeule):
			saeule = o24._kasten3d(hd, Vector3(0.42, 1.0, 0.42), Order24.TECHNO_FARBE, Vector3.ZERO)
			_beam_bilder[id] = saeule
		var s := saeule as MeshInstance3D
		var h := 0.25 + 4.0 * anteil
		var breite := 1.0 + 0.15 * sin(zeit() * 18.0)
		s.scale = Vector3(breite, h, breite)
		s.position = Vector3(e.position.x / Werte.ZELLE, h / 2.0, (e.position.y - Werte.KARTE_OBEN) / Werte.ZELLE)
		(s.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.14, 0.32, anteil)   # durchsichtig: man sieht die Figur abheben (der Kompatibilitäts-Renderer kennt „transparency“ nicht)
	for id: int in _beam_bilder.keys():
		if not noch.has(id):
			if is_instance_valid(_beam_bilder[id]):
				(_beam_bilder[id] as Node).queue_free()
			_beam_bilder.erase(id)


## Nach dem Beam: ein Rest aus Rauch steigt auf und verzieht sich.
func _rauchrest(pos: Vector2) -> void:
	var hd: HdAnsicht = spiel.hd
	if hd == null:
		return
	var fuss := Vector3(pos.x / Werte.ZELLE, 0.15, (pos.y - Werte.KARTE_OBEN) / Werte.ZELLE)
	for i in 6:
		var wo := fuss + Vector3(randf_range(-0.25, 0.25), 0.12 * i, randf_range(-0.25, 0.25))
		var g := 0.24 + 0.04 * i
		var wolke := o24._kasten3d(hd, Vector3(g, g, g), Color("8d8d9c"), wo)
		var stoff := wolke.material_override as StandardMaterial3D
		stoff.albedo_color.a = 0.6
		var tw := wolke.create_tween()
		tw.set_parallel(true)
		tw.tween_property(wolke, "position:y", wo.y + 0.9 + 0.1 * i, Werte.NEMESIS_RAUCH_SEK)
		tw.tween_property(wolke, "scale", Vector3.ONE * 1.8, Werte.NEMESIS_RAUCH_SEK)
		tw.tween_property(stoff, "albedo_color:a", 0.0, Werte.NEMESIS_RAUCH_SEK)
		tw.chain().tween_callback(wolke.queue_free)
	rauchreste += 1


## kampfunfähige Benannte für den Hinweis neben der Figur (ohne den, neben dem Brakk gerade steht).
func bergung_hinweise() -> Array:
	var nah: Dictionary = _halten["eintrag"] if not _halten.is_empty() else _ausschalten_ziel()
	var aus: Array = []
	for k: Dictionary in kampfunfaehig:
		if k != nah and is_instance_valid(k["einheit"]) and benannt(k["person"] as Dictionary):
			aus.append({"einheit": k["einheit"], "name": anzeige_name(k["person"] as Dictionary), "farbe": umriss_farbe(k["person"] as Dictionary),
				"rest": maxf(0.0, float(k["bis"]) - zeit())})
	return aus


## Beam in den Schild: Lichtsäule, Ton, Einheit verschwindet (ohne Tod und ohne Drop).
func _wegbeamen(e: Einheit, beam: bool = true) -> void:
	var pos := e.position
	var hd: HdAnsicht = spiel.hd
	if hd != null and beam:
		var mitte := Vector3(pos.x / Werte.ZELLE, 2.5, (pos.y - Werte.KARTE_OBEN) / Werte.ZELLE)
		var saeule := o24._kasten3d(hd, Vector3(0.35, 5.0, 0.35), Order24.TECHNO_FARBE, mitte)
		var tw := saeule.create_tween()
		tw.tween_property(saeule.material_override, "albedo_color:a", 0.0, 0.6)
		tw.tween_callback(saeule.queue_free)
		Befehl24Objekte.funken(hd, Vector3(mitte.x, 0.1, mitte.z), Order24.TECHNO_FARBE)   # H6 (1.12.): Pixelfunken steigen mit auf
	if beam:
		spiel.effekte.flaeche(pos, Werte.ZELLE * 0.6, Order24.TECHNO_FARBE)
		Ton.am_ort(spiel, Befehl24Objekte.beam_klang(), pos)   # H6: Klang-Hook „beamen“ (bis die Datei da ist: tc-arc)
		_rauchrest(pos)
	_aus_trupp(e)
	var id := e.get_instance_id()
	var p := person_von(e)
	if not p.is_empty():
		_einheit_von.erase(int(p["id"]))
	_person_von.erase(id)
	_begegnung.erase(id)
	if _schilder.has(id):
		(_schilder[id] as Node).queue_free()
		_schilder.erase(id)
	spiel.einheiten.erase(e)
	if e.posten_zelle != Karte.KEINE and o24.karte.posten.get(e.posten_zelle) == e:
		o24.karte.posten.erase(e.posten_zelle)
	if spiel.fabriken.has(e.fabrik_zelle):
		(spiel.fabriken[e.fabrik_zelle]["einheiten"] as Array).erase(e)
	e.queue_free()


# ------------------------------------------------------------------ Stärken und Schwächen im Feld

## Order24.marschziel: Schwächen und Rückzug gehen vor (KEINE = wie sonst).
func marschziel(e: Einheit) -> Vector2i:
	var p := person_von(e)
	if p.is_empty() or e.kampfunfaehig:
		return Karte.KEINE
	var k: Kommandant = spiel.kommandant
	if k == null:
		return Karte.KEINE
	var id := e.get_instance_id()
	var hier := o24.karte.zelle_bei(e.position)
	var weg_von_brakk := (e.position - k.position).normalized() if e.position.distance_to(k.position) > 1.0 else Vector2.RIGHT
	var um: Dictionary = faehigkeiten.umstellen.get(id, {}) if faehigkeiten != null else {}
	if not um.is_empty():
		if zeit() < float(um["bis"]) and hier != (um["ziel"] as Vector2i):
			return o24._erreichbar_nahe(um["ziel"] as Vector2i, hier)   # Markierung – Stellungswechsel
		faehigkeiten.umstellen.erase(id)
	match str(p.get("schwaeche", "")):
		"feuer":
			for b: Variant in spiel.get("_braende"):
				var br := b as Array
				if br.size() > 5 and str(br[5]) != "" and e.position.distance_to(br[0] as Vector2) <= float(br[1]) + Werte.NEMESIS_FEUER_ABSTAND * Werte.ZELLE:
					_schwaeche_gesehen(p, e, "weicht dem Feuer aus")
					var weg := (e.position - (br[0] as Vector2)).normalized()
					return o24._erreichbar_nahe(o24._freies_feld_bei(e.position + weg * 3.0 * Werte.ZELLE, hier), hier)
		"nachtragend":
			# in einer Jagdwelle bleibt er bei seiner Rolle, bis nur noch wenige stehen
			var allein := not o24.speerspitze.in_welle(e) or (o24.taktik.trupp_von(e)["mitglieder"] as Array).filter(func(x: Variant) -> bool: return Nemesis.lebt(x)).size() <= Werte.NEMESIS_TRUPP_MIN
			if allein and (int((p["lauf"] as Dictionary)["begegnungen"]) > 0 or _begegnung.has(id)):
				if o24.jaeger.has(id):
					_aus_trupp(e)   # verlässt den Trupp
				_schwaeche_gesehen(p, e, "läuft dir allein hinterher")
				return o24._erreichbar_nahe(o24.karte.zelle_bei(k.position), hier)
		"nerven_letzter":
			var nr := int(o24.jaeger.get(id, -1))
			var b: Dictionary = _begegnung.get(id, {})
			if nr >= 0 and nr < o24.trupps.size() and not b.is_empty() and int(b["trupp_n"]) >= Werte.NEMESIS_TRUPP_MIN:
				var lebend := ((o24.trupps[nr] as Dictionary)["mitglieder"] as Array).filter(func(x: Variant) -> bool: return Nemesis.lebt(x))
				if lebend.size() == 1:
					_schwaeche_gesehen(p, e, "verliert die Nerven und flieht")
					return o24._erreichbar_nahe(e.fabrik_zelle, hier)
	# Rückzug unter NEMESIS_RUECKZUG_ANTEIL Leben, einmal je Begegnung (eiserne Nerven: nie)
	if float(_rueckzug.get(id, -1.0)) > zeit():
		return o24._erreichbar_nahe(o24._freies_feld_bei(e.position + weg_von_brakk * 3.0 * Werte.ZELLE, hier), hier)
	if _begegnung.has(id) and e.leben < e.max_leben * Werte.NEMESIS_RUECKZUG_ANTEIL:
		var b: Dictionary = _begegnung[id]
		if not bool(b["rueckzug"]):
			b["rueckzug"] = true
			if str(p.get("staerke", "")) == "nerven":
				p["staerke_bekannt"] = true
			else:
				_rueckzug[id] = zeit() + Werte.NEMESIS_RUECKZUG_SEK
	var gz := gewohnheiten.marschziel(e) if gewohnheiten != null else Karte.KEINE
	if gz != Karte.KEINE:
		return gz
	if o24.speerspitze.in_welle(e):
		return Karte.KEINE   # die Welle bestimmt den Weg
	return lernen.marschziel(e) if lernen != null else Karte.KEINE   # Taktik, Fabrikwache, Formation


## Eine Schwäche zeigt sich – sieht Brakk es (nah genug, freie Sicht), steht sie ab jetzt auf der Tafel.
func _schwaeche_gesehen(p: Dictionary, e: Einheit, text: String) -> void:
	if bool(p["schwaeche_bekannt"]):
		return
	var k: Kommandant = spiel.kommandant
	if k == null or e.position.distance_to(k.position) > 14.0 * Werte.ZELLE or not o24.karte.sicht_frei(e.position, k.position):
		return
	p["schwaeche_bekannt"] = true
	if benannt(p):
		spiel.melde(tr("Schwäche erkannt: %s %s.") % [anzeige_name(p), tr(text)], 4.0)
		_chronik(p, "Schwäche gezeigt: %s" % str(SCHWAECHEN.get(str(p["schwaeche"]), "")))


# ------------------------------------------------------------------ Ablauf

func _physics_process(_takt: float) -> void:
	if o24 == null or not o24.laeuft or o24.vorbei:
		return
	var t := zeit()
	_halten_weiter(Werte.sim_schritt() / Werte.BRAKK_TEMPO)   # [E] am Kampfunfähigen – der Beam wartet; 22.11.: sim_schritt(), im Brakk-Mode doppelt so lange Schritte
	if gewohnheiten != null:
		gewohnheiten.weiter(Werte.sim_schritt() / Werte.BRAKK_TEMPO)
		gesehen_lauf = gewohnheiten.gesehen
	if lernen != null:
		lernen.weiter(Werte.sim_schritt() / Werte.BRAKK_TEMPO)   # Aufenthaltskarte, Spielstil
	# Bergung nach NEMESIS_BERGUNG_SEK
	for k: Dictionary in kampfunfaehig.duplicate():
		var e: Variant = k["einheit"]
		if not is_instance_valid(e):
			kampfunfaehig.erase(k)
		elif t >= float(k["bis"]) and (_halten.is_empty() or _halten["eintrag"] != k):
			kampfunfaehig.erase(k)
			_chronik(k["person"] as Dictionary, "in den Schild geborgen")
			_wegbeamen(e as Einheit)
	# Begegnungen: NEMESIS_BEGEGNUNG_RUHE ohne Schuss = vorbei (überlebt)
	for id: int in _begegnung.keys():
		var b: Dictionary = _begegnung[id]
		if t - float(b["zuletzt"]) > Werte.NEMESIS_BEGEGNUNG_RUHE:
			var o: Object = instance_from_id(id)
			if o is Einheit and is_instance_valid(o) and not (o as Einheit).kampfunfaehig:
				_begegnung_ende(o as Einheit, true)
			else:
				_begegnung.erase(id)


## Begegnung vorbei – überlebt: Zähler, „Letzte ihres Trupps“ und „zwei Begegnungen“ prüfen.
func _begegnung_ende(e: Einheit, ueberlebt: bool) -> void:
	var id := e.get_instance_id()
	var b: Dictionary = _begegnung.get(id, {})
	_begegnung.erase(id)
	if b.is_empty():
		return
	var p := person_von(e)
	if not p.is_empty():
		p["begegnungen"] = int(p["begegnungen"]) + 1
		var pl: Dictionary = p["lauf"]
		pl["begegnungen"] = int(pl["begegnungen"]) + 1
		if lernen != null:
			lernen.begegnung_ende(e, p, b)   # Wert der Taktik nachführen, nächste wählen
	if not ueberlebt:
		return
	if benannt(p) and gewohnheiten != null and e.leben < e.max_leben * Werte.NEMESIS_KNAPP_VERTRIEBEN:
		gewohnheiten.abschauen(p, "knapp vertrieben")
	var l := _lauf_von(e)
	l["ueberlebt"] = int(l["ueberlebt"]) + 1
	var nr := int(b["trupp"])
	if nr >= 0 and nr < o24.trupps.size() and int(b["trupp_n"]) >= Werte.NEMESIS_TRUPP_MIN:
		var lebend := ((o24.trupps[nr] as Dictionary)["mitglieder"] as Array).filter(func(x: Variant) -> bool: return Nemesis.lebt(x))
		if lebend.size() == 1 and lebend[0] == e:
			if befoerdern(e, "rest"):
				return
	if int(l["ueberlebt"]) >= Werte.NEMESIS_BEGEGNUNGEN:
		befoerdern(e, "zwei_begegnungen")


## Lauf vorbei: Rang +1 für mehr als NEMESIS_LAUF_ANTEIL eines Lebensbalkens oder einen Lauf ohne Bergung (höchstens ein
## Rang je Lauf, Deckel NEMESIS_RANG_MAX). Namenlose dieses Laufs fallen aus der Liste.
## danach verdrängen Neue bei voller Liste den mit der schlechtesten Bilanz, und die Liste wird
## gespeichert. `abbruch` (Partie verlassen): kein Rangaufstieg, gespeichert wird trotzdem.
func lauf_ende(abbruch: bool = false) -> void:
	if _gespeichert:
		return
	_gespeichert = true
	var k: Kommandant = spiel.kommandant
	var balken := k.max_leben if k != null else 1.0
	for p: Dictionary in benannte():
		var pl: Dictionary = p["lauf"]
		if bool(pl["dabei"]):
			p["letzter_schaden"] = float(pl["schaden"])   # wer am härtesten getroffen hat, ist nächstes Mal dabei
		p["zuletzt_erledigt"] = not erledigt_von.is_empty() and erledigt_von == p
		if abbruch or not bool(pl["dabei"]) or bool(pl["rang_plus"]) or int(p["rang"]) >= Werte.NEMESIS_RANG_MAX:
			continue
		var grund := ""
		if float(pl["schaden"]) > Werte.NEMESIS_LAUF_ANTEIL * balken:
			grund = "hat Brakk mehr als %d %% eines Lebensbalkens genommen" % roundi(Werte.NEMESIS_LAUF_ANTEIL * 100.0)
		elif not bool(pl["geborgen"]):
			grund = "hat den Lauf ohne Bergung überstanden"
		if grund != "":
			p["rang"] = int(p["rang"]) + 1
			pl["rang_plus"] = true
			_chronik(p, "Rang %d: %s" % [int(p["rang"]), grund])
	personen = personen.filter(func(p: Dictionary) -> bool: return benannt(p))
	if gewohnheiten != null:
		gewohnheiten.lauf_ende()   # wer keine hat, übernimmt Brakks häufigste
	_verdraengen()
	speichern()


## Volle Liste: der Benannte mit der schlechtesten Bilanz (seine Siege minus Bergungen; dann niedrigerer Rang) wird
## „versetzt“ – Neue dieses Laufs sind davor geschützt, solange es Alte gibt.
func _verdraengen() -> void:
	var neue := personen.filter(func(p: Dictionary) -> bool: return bool((p.get("lauf", {}) as Dictionary).get("neu", false)))   # wer nachrückt
	var nachgerueckt := 0
	while personen.size() > Werte.NEMESIS_LISTE_MAX:
		var alte :=personen.filter(func(p: Dictionary) -> bool: return not bool((p.get("lauf", {}) as Dictionary).get("neu", false)))
		var wahl: Array = alte if not alte.is_empty() else personen
		var schlecht: Dictionary = wahl[0]
		for p: Dictionary in wahl:
			if _guete(p) < _guete(schlecht):
				schlecht = p
		personen.erase(schlecht)
		neue.erase(schlecht)
		versetzt.append(schlecht)
		var folgt: String = voller_name(neue[nachgerueckt % neue.size()] as Dictionary) if not neue.is_empty() else "ein Neuer"
		nachgerueckt += 1
		schlecht["nachfolger"] = folgt
		_chronik(schlecht, versetzt_satz(voller_name(schlecht), folgt))
		chronik_global.append({"datum": Time.get_date_string_from_system(), "text": "%s versetzt" % voller_name(schlecht), "person": abbild(schlecht)})


## „<Alt> degradiert – <Neu> nimmt seinen Platz in der Liste“ (9.12.: angezeigt „degradiert“, intern weiter „versetzt“)
static func versetzt_satz(alt: String, neu: String) -> String:
	return "%s degradiert – %s nimmt seinen Platz in der Liste" % [alt, neu]


## Bilanz für die Liste: Siege über Brakk zählen, Bergungen kosten; bei Gleichstand der höhere Rang.
static func _guete(p: Dictionary) -> float:
	var b: Dictionary = p.get("bilanz", {})
	return float(int(b.get("er", 0)) - int(b.get("brakk", 0))) * 10.0 + float(p.get("rang", 1))


# ------------------------------------------------------------------ Speicherung (22.11., Teil 6)

const VERSION := 1
static var datei := "user://nemesis.json"   # Tests setzen eine eigene Datei
var nur_arena := false              # Partie der Bossarena – schreibt nemesis.json nie, auch nicht beim Verlassen (der Hangar bleibt)
## gespeicherte Felder je Person und ihr Standard (fehlt ein Feld in einer alten Datei, gilt der Standard)
const FELDER := {
	"id": 0, "art": "technogunner", "rang": 1, "name": "?", "beiname": "", "titel": [], "tat": "", "lage": "", "faehigkeit": "", "angewohnheit": "",
	"staerke": "", "schwaeche": "", "staerke_bekannt": false, "schwaeche_bekannt": false, "bilanz": {"er": 0, "brakk": 0},
	"begegnungen": 0, "bergungen": 0, "narbe": 0, "geborgen": false, "taktik": {}, "chronik": [], "appell": false,
	"letzter_schaden": 0.0, "zuletzt_erledigt": false, "angewohnheit2": "", "look": -1, "duell": {}, "vergeltung": "",
}
const CHRONIK_MAX := 12


## Eine Person aus der Datei: fehlende oder falsch getippte Felder bekommen ihren Standard. {} = unbrauchbar.
static func person_aus(x: Variant) -> Dictionary:
	if not (x is Dictionary):
		return {}
	var d := x as Dictionary
	var p := {}
	for k: String in FELDER:
		var std: Variant = FELDER[k]
		var v: Variant = d.get(k, std)
		if typeof(std) == TYPE_INT and typeof(v) == TYPE_FLOAT:
			v = int(v)   # JSON kennt nur Kommazahlen
		if typeof(v) != typeof(std):
			v = std
		if v is Dictionary:
			v = (v as Dictionary).duplicate(true)   # nie die (schreibgeschützten) Standardwerte selbst weitergeben
		elif v is Array:
			v = (v as Array).duplicate(true)
		p[k] = v
	var b: Dictionary = p["bilanz"]
	p["bilanz"] = {"er": int(b.get("er", 0)), "brakk": int(b.get("brakk", 0))}
	p["rang"] = clampi(int(p["rang"]), 1, Werte.NEMESIS_RANG_MAX)
	if str(p["art"]) not in Werte.FABRIK_EINHEITEN:
		p["art"] = "technogunner"
	_alte_titel(p, d)
	return p


## Alte Dateien (bis 25.11.): der Titel war ein einzelner Text, und „der Unbelehrbare“ stand als Beiname da. Daraus wird
## der Zusatztitel; der Beiname kommt zurück – bei den Dreien vom Appell ihr alter, sonst aus der gespeicherten Tat bzw.
## der Chronik, sonst BEINAME_ERSATZ.
static func _alte_titel(p: Dictionary, d: Dictionary) -> void:
	var alt: Variant = d.get("titel", [])
	if alt is String and str(alt) != "":
		titel_geben(p, str(alt))
	if str(p["beiname"]) != ALT_UNBELEHRBAR:
		return
	titel_geben(p, TITEL_UNBELEHRBAR)
	var neu := ""
	if bool(p["appell"]):
		for a: Array in APPELL:
			if str(a[0]) == str(p["name"]):
				neu = str(a[1])
	if neu == "":
		var tat := str(p["tat"])
		if tat == "":
			tat = _tat_aus_chronik(p)
		p["tat"] = tat
		neu = str(BEINAME_TAT.get(tat, BEINAME_ERSATZ))
	p["beiname"] = neu


## „Feldbeförderung: <TAT_TEXT>“ in der Chronik → der Auslöser ("" = nicht mehr da, die Chronik ist gekürzt).
static func _tat_aus_chronik(p: Dictionary) -> String:
	for c: Variant in (p["chronik"] as Array):
		var text := str((c as Dictionary).get("text", "")) if c is Dictionary else str(c)
		if text.begins_with("Feldbeförderung: "):
			for tat: String in TAT_TEXT:
				if text == "Feldbeförderung: %s" % str(TAT_TEXT[tat]):
					return tat
	return ""


static func _datei_lesen() -> Dictionary:
	if BrakkBossarena.aktiv() or not FileAccess.file_exists(datei):   # G2: die Bossarena liest nichts
		return {}
	var f := FileAccess.open(datei, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (d is Dictionary):
		return {}
	if _alte_beinamen(d as Dictionary) and not Labor.aktiv:
		var w := FileAccess.open(datei, FileAccess.WRITE)   # einmal: die neuen Spitznamen bleiben
		if w != null:
			w.store_string(JSON.stringify(d, "\t"))
			w.close()
	return d as Dictionary


## Alte Dateien (bis 17.12.): wer noch einen Tat- oder Lage-Beinamen trägt, bekommt Tat und Lage daraus zurück und einmal
## einen Spitznamen (die Drei vom Appell behalten ihren; alte Chroniktexte bleiben). true = etwas geändert.
static func _alte_beinamen(d: Dictionary) -> bool:
	if not (d.get("personen", null) is Array):
		return false
	var alt := {BEINAME_ERSATZ: ["", ""], "der Neue": ["", ""]}
	for t: String in BEINAME_TAT:
		alt[str(BEINAME_TAT[t])] = ["tat", t]
	for l: String in BEINAME_LAGE:
		alt[str(BEINAME_LAGE[l])] = ["lage", l]
	for z: String in BEINAME_ZUSTAND:
		alt[str(BEINAME_ZUSTAND[z])] = ["lage", z]
	var belegt := {}
	var umstellen: Array = []
	for x: Variant in (d["personen"] as Array):
		var p := person_aus(x)   # wandelt auch „der Unbelehrbare“ um
		if p.is_empty():
			continue
		if not bool(p["appell"]) and alt.has(str(p["beiname"])):
			umstellen.append([x, p])
		else:
			belegt[str(p["beiname"])] = true
	if umstellen.is_empty():
		return false
	for c: Variant in (d.get("chronik", []) as Array if d.get("chronik", []) is Array else []):
		if c is Dictionary and (c as Dictionary).get("person", null) is Dictionary:
			belegt[str(((c as Dictionary)["person"] as Dictionary).get("beiname", ""))] = true
	for e: Array in umstellen:
		var x: Dictionary = e[0]
		var p: Dictionary = e[1]
		var was: Array = alt[str(p["beiname"])]
		if str(was[0]) == "tat" and str(p["tat"]) == "":
			p["tat"] = str(was[1])
		elif str(was[0]) == "lage" and str(p["lage"]) == "":
			p["lage"] = str(was[1])
		var neu := _freier_spitzname(belegt)
		belegt[neu] = true
		x["beiname"] = neu
		x["tat"] = p["tat"]
		x["lage"] = p["lage"]
		x["titel"] = p["titel"]
	return true


## Sonde 7 im Duell: {"begegnet", "besiegt"} über alle Läufe (fehlt in alten Dateien: 0).
static func sonde_zaehler() -> Dictionary:
	var z: Variant = _datei_lesen().get("sonde", {})
	var d: Dictionary = z if z is Dictionary else {}
	return {"begegnet": int(d.get("begegnet", 0)), "besiegt": int(d.get("besiegt", 0))}


## Ein Duell mit Sonde 7 ist vorbei (nemesis_herausforderer.ende) – sofort in die Datei, der Rest bleibt, wie er ist.
static func sonde_zaehlen(besiegt: bool) -> void:
	if Labor.aktiv or BrakkBossarena.aktiv():
		return
	var d := _datei_lesen()
	var z := sonde_zaehler()
	z["begegnet"] = int(z["begegnet"]) + 1
	if besiegt:
		z["besiegt"] = int(z["besiegt"]) + 1
	d["sonde"] = z
	var f := FileAccess.open(datei, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))
		f.close()


## Liste laden (beim Einrichten des Laufs).
func laden() -> void:
	var d := _datei_lesen()
	erster_lauf = not bool(d.get("appell_vergeben", false))
	personen = []
	for x: Variant in (d.get("personen", []) as Array if d.get("personen", []) is Array else []):
		var p := person_aus(x)
		if not p.is_empty() and str(p["name"]) not in ["?", ""]:
			personen.append(p)
	for p: Dictionary in personen:
		look_geben(p, personen)
	chronik_global = (d.get("chronik", []) as Array).duplicate() if d.get("chronik", []) is Array else []
	_datei_zaehler = {}
	var dz: Variant = d.get("zaehler", {})
	if dz is Dictionary:
		for a: String in NemesisGewohnheiten.ARTEN:
			_datei_zaehler[a] = int((dz as Dictionary).get(a, 0))
	_datei_gesehen = {}
	var dg: Variant = d.get("gesehen", [])
	if dg is Array:
		for a: Variant in (dg as Array):
			if str(a) in NemesisGewohnheiten.ARTEN:
				_datei_gesehen[str(a)] = true
	_naechste_id = 1
	for p: Dictionary in personen:
		_naechste_id = maxi(_naechste_id, int(p["id"]) + 1)


## Liste schreiben (Benannte, ohne die Laufdaten). Im Balance-Labor nie.
func speichern() -> void:
	if Labor.aktiv or BrakkBossarena.aktiv() or nur_arena:   # G2: die Bossarena schreibt nichts (27.11.: auch nicht, wenn sie beim Verlassen schon aus ist)
		return
	var liste: Array = []
	for p: Dictionary in benannte():
		var q := {}
		for k: String in FELDER:
			q[k] = p.get(k, FELDER[k])
		var ch: Array = q["chronik"]
		if ch.size() > CHRONIK_MAX:
			q["chronik"] = ch.slice(ch.size() - CHRONIK_MAX)
		liste.append(q)
	var gl := chronik_global.slice(maxi(0, chronik_global.size() - 30))
	var zaehler: Dictionary = gewohnheiten.zaehler if gewohnheiten != null else _datei_zaehler
	var gesehen: Array = (gewohnheiten.gesehen if gewohnheiten != null else _datei_gesehen).keys()
	var sonde := sonde_zaehler()   # vor dem Öffnen lesen: WRITE leert die Datei
	var f := FileAccess.open(datei, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": VERSION, "appell_vergeben": true, "personen": liste, "chronik": gl, "zaehler": zaehler, "gesehen": gesehen, "sonde": sonde}, "\t"))
	f.close()
	print("NEMESIS gespeichert: %d Benannte → %s" % [liste.size(), datei])


## Lexikon: erlebte Angewohnheiten aus der Datei und aus dem laufenden Lauf.
static func gesehen_gesamt() -> Dictionary:
	var aus := gesehen_lauf.duplicate()
	var dg: Variant = _datei_lesen().get("gesehen", [])
	if dg is Array:
		for a: Variant in (dg as Array):
			aus[str(a)] = true
	return aus


## das Bild einer Person für die Chronik – damit der Hangar Versetzte und Ausgeschaltete noch zeigen kann.
static func abbild(p: Dictionary) -> Dictionary:
	return {"name": str(p.get("name", "")), "beiname": str(p.get("beiname", "")), "rang": int(p.get("rang", 1)), "art": str(p.get("art", "")),
		"look": int(p.get("look", -1)), "titel": (p.get("titel", []) as Array).duplicate() if p.get("titel", []) is Array else []}


## Versetzte und Ausgeschaltete aller Läufe, die neuesten zuerst: je {"was", "datum", "person"}. Einträge von vor dem
## bestehen nur aus einem Satz – dann ist nur der Name bekannt (person["bekannt"] = false).
static func ehemalige() -> Array:
	var d := _datei_lesen()
	var liste: Array = d.get("chronik", []) as Array if d.get("chronik", []) is Array else []
	var aus: Array = []
	var gesehen := {}
	for i in range(liste.size() - 1, -1, -1):
		if not (liste[i] is Dictionary):
			continue
		var e := liste[i] as Dictionary
		var text := str(e.get("text", ""))
		var was := "versetzt" if text.ends_with(" versetzt") else ("ausgeschaltet" if text.ends_with(" endgültig ausgeschaltet") else "")   # sprache: fest (gespeicherter Satz)
		if was == "":
			continue
		var p: Dictionary
		if e.get("person", null) is Dictionary:
			p = (e["person"] as Dictionary).duplicate(true)
			p["rang"] = int(p.get("rang", 1))
			p["look"] = int(p.get("look", -1))
			p["bekannt"] = true
		else:
			var voll := text.trim_suffix(" versetzt").trim_suffix(" endgültig ausgeschaltet")   # sprache: fest (gespeicherter Satz)
			var teile := voll.get_slice(" ‚", 0).split(" ")   # „Gefreiter Vex ‚…‘“
			p = {"name": teile[teile.size() - 1], "beiname": "", "rang": 1, "art": "technogunner", "look": -1, "titel": [], "bekannt": false}
		if gesehen.has(str(p.get("name", ""))):
			continue
		gesehen[str(p.get("name", ""))] = true
		aus.append({"was": was, "datum": str(e.get("datum", "")), "person": p})
	return aus


## Einstellungen: „Meistgesuchte zurücksetzen“ – die Liste ist weg, der nächste Lauf beginnt wieder mit dem Appell.
static func zuruecksetzen() -> void:
	if FileAccess.file_exists(datei):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(datei))


## Laufbeginn: NEMESIS_LAUF_TRUPP aus der Liste dürfen in den Elitetrupp – wer Brakk zuletzt erledigt oder am härtesten
## getroffen hat, immer; dann möglichst eine je Truppenart, sonst gezogen. Neu Beförderte kommen im Lauf dazu.
func _lauf_trupp_ziehen() -> void:
	var wahl: Array = []
	var haertester: Dictionary = {}
	for p: Dictionary in personen:
		if bool(p.get("zuletzt_erledigt", false)):
			wahl.append(p)
		if float(p.get("letzter_schaden", 0.0)) > float(haertester.get("letzter_schaden", 0.0)):
			haertester = p
	if not haertester.is_empty() and not wahl.has(haertester):
		wahl.append(haertester)
	var rest := personen.filter(func(p: Dictionary) -> bool: return not wahl.has(p))
	Zufall.mische(rest)
	for p: Dictionary in rest.duplicate():   # erst Truppenarten, die noch fehlen
		if wahl.size() >= Werte.NEMESIS_LAUF_TRUPP:
			break
		if not wahl.any(func(q: Dictionary) -> bool: return str(q["art"]) == str(p["art"])):
			wahl.append(p)
			rest.erase(p)
	for p: Dictionary in rest:
		if wahl.size() >= Werte.NEMESIS_LAUF_TRUPP:
			break
		wahl.append(p)
	for p: Dictionary in wahl:
		(p["lauf"] as Dictionary)["erlaubt"] = true
	if not wahl.is_empty():
		print("NEMESIS Laufbeginn: %s" % ", ".join(PackedStringArray(wahl.map(func(p: Dictionary) -> String: return voller_name(p)))))


# ------------------------------------------------------------------ Wiedersehen (22.11., Teil 6)

const WIEDERSEHEN := {
	"vorn": [
		"Diesmal ohne Klonmaschine, Kommandant?",
		"Sie schon wieder. Ich hatte gehofft, Sie bleiben länger liegen.",
		"{stand}. Wollen Sie aufholen?",
		"In meiner Kartei ist noch Platz – für Sie.",
	],
	"hinten": [
		"Das Knie spüre ich bis heute.",
		"Letztes Mal hatten Sie Glück. Heute nicht.",
		"Ich habe den Schild von innen gesehen. Sie werden ihn nie sehen.",
		"Narben vergessen nicht, Kommandant.",
	],
	"gleich": [
		"Gleichstand. Das ändern wir jetzt.",
		"Einer von uns geht heute in Führung.",
		"Ich kenne Ihre Tricks. Sie kennen meine.",
	],
	"neu": [
		"Befehl 24, Kommandant. Nichts Persönliches.",
		"Sonde 7 sagt, Sie sind gefährlich. Ich will es selbst sehen.",
		"Merken Sie sich meinen Namen.",
		"Ein Name ist schnell verdient. Ihrer ist schnell vergessen.",
	],
}


## Erster Treffer auf einen Benannten in diesem Lauf: Namensschild und eine Zeile zur Bilanz (Hologramm, das Spiel läuft weiter).
func _wiedersehen(p: Dictionary) -> void:
	var b: Dictionary = p["bilanz"]
	var er := int(b["er"])
	var br := int(b["brakk"])
	var lage := "neu" if er + br == 0 else ("vorn" if er > br else ("hinten" if br > er else "gleich"))
	var zeilen: Array = WIEDERSEHEN[lage]
	var roh := str(zeilen[randi() % zeilen.size()])
	var zeile := roh.replace("{stand}", bilanz_text(p))
	wiedersehen = {"name": voller_name(p), "zeile": zeile, "bis": zeit() + Werte.NEMESIS_WIEDERSEHEN_SEK, "farbe": umriss_farbe(p), "lage": lage, "stand": bilanz_text(p)}
	o24.tafeln.zeige({"art": "wiedersehen", "titel": "%s · %s" % [anzeige_name(p), satz(bilanz_text(p))], "zeilen": [tr("„%s“") % tr(roh).replace("{stand}", satz(bilanz_text(p)))],
		"farbe": umriss_farbe(p), "sek": Werte.NEMESIS_WIEDERSEHEN_SEK, "pause": 0.2})
	print("NEMESIS Wiedersehen: %s – „%s“" % [voller_name(p), zeile])


# ------------------------------------------------------------------ Endgültig ausschalten (22.11., Teil 6)

## [E] gedrückt/losgelassen (Order24.ego_taste). true = gehört hierher (neben einem kampfunfähigen Benannten).
func ausschalten_taste(gedrueckt: bool) -> bool:
	if not gedrueckt:
		if _halten.is_empty():
			return false
		_halten = {}
		spiel.melde(tr("Losgelassen – er wird geborgen."), 1.5)
		return true
	var k := _ausschalten_ziel()
	if k.is_empty():
		return false
	_halten = {"eintrag": k, "t": 0.0}
	Ton.spiele(spiel, "ladestrahl_laden", -8.0, 0.0, "tc-arc")
	return true


## Der kampfunfähige Benannte, neben dem Brakk steht ({} = keiner).
func _ausschalten_ziel() -> Dictionary:
	var kd: Kommandant = spiel.kommandant
	if kd == null:
		return {}
	for k: Dictionary in kampfunfaehig:
		var e: Variant = k["einheit"]
		if is_instance_valid(e) and benannt(k["person"] as Dictionary) and (e as Einheit).position.distance_to(kd.position) <= Werte.NEMESIS_HALTEN_NAH * Werte.ZELLE:
			return k
	return {}


func halte_zeit(_p: Dictionary) -> float:
	return Werte.NEMESIS_HALTEN   # bei jedem Rang gleich


## Halten läuft: Brakk muss dranbleiben; der Beam wartet so lange. Voll → endgültig ausgeschaltet.
func _halten_weiter(dt: float) -> void:
	if _halten.is_empty():
		return
	var k: Dictionary = _halten["eintrag"]
	var kd: Kommandant = spiel.kommandant
	if not kampfunfaehig.has(k) or not is_instance_valid(k["einheit"]) or kd == null \
			or (k["einheit"] as Einheit).position.distance_to(kd.position) > (Werte.NEMESIS_HALTEN_NAH + 0.4) * Werte.ZELLE:
		_halten = {}
		return
	_halten["t"] = float(_halten["t"]) + dt
	k["bis"] = maxf(float(k["bis"]), zeit() + 0.3)   # die Bergung wartet, solange er festgehalten wird
	if float(_halten["t"]) >= halte_zeit(k["person"] as Dictionary):
		_halten = {}
		ausschalten(k)


## Anzeige für das HUD: {} oder {"text", "name", "farbe", "anteil"} (neben einem Kampfunfähigen bzw. beim Halten;
## anteil -1 = noch nicht gedrückt).
func ausschalten_hinweis() -> Dictionary:
	var k: Dictionary = _halten["eintrag"] if not _halten.is_empty() else _ausschalten_ziel()
	if k.is_empty():
		return {}
	var p: Dictionary = k["person"]
	return {"text": tr("[E] halten – endgültig ausschalten (%d Gold, Sprengladung)") % roundi(Werte.NEMESIS_BEUTE_GOLD * o24.wf("gold_faktor")), "name": anzeige_name(p),
		"farbe": umriss_farbe(p), "anteil": float(_halten["t"]) / halte_zeit(p) if not _halten.is_empty() else -1.0}


## Beute fürs endgültige Ausschalten – Gold, eine Sprengladung ins Gepäck (bis spreng_max; im
## Überläufer-Verlauf gibt es keine) und Erfahrung. Kein Ring mehr.
func _belohnung() -> String:
	var beute := o24.gold(Werte.NEMESIS_BEUTE_GOLD)   # F4 (26.11., Paul): gold_faktor
	var teile: PackedStringArray = [tr("%d Gold") % beute]
	spiel.budget += beute
	o24.sabotage["geld"] = int(o24.sabotage["geld"]) + beute
	if not o24.geheim:
		if o24.ladungen < int(o24.w("spreng_max")):
			o24.ladungen += 1
			teile.append(tr("Sprengladung"))
		else:
			teile.append(tr("Sprengladungen schon voll"))
	var kd: Kommandant = spiel.kommandant
	if kd != null and kd.fortschritt != null:
		kd.fortschritt.gib(Werte.NEMESIS_BEUTE_XP, kd)
		teile.append(tr("+%d Erfahrung") % Werte.NEMESIS_BEUTE_XP)
	return " · ".join(teile)


## Endgültig weg: eigener Ton, Chronik, Beute (_belohnung); der Eintrag verschwindet aus der Liste.
func ausschalten(k: Dictionary) -> void:
	var p: Dictionary = k["person"]
	var e: Variant = k["einheit"]
	kampfunfaehig.erase(k)
	_chronik(p, "von Brakk endgültig ausgeschaltet")
	chronik_global.append({"datum": Time.get_date_string_from_system(), "text": "%s endgültig ausgeschaltet" % voller_name(p), "person": abbild(p)})
	personen.erase(p)
	ausgeschaltet.append(p)
	if is_instance_valid(e):
		var pos := (e as Einheit).position
		if Werte.grafik_neu:
			spiel.effekte.fx("v_tod", pos + Vector2(0, -6), 0.6)
		spiel.effekte.flaeche(pos, Werte.ZELLE * 0.9, Color("ff5a6e"))
		_wegbeamen(e as Einheit, false)
	Ton.spiele(spiel, "death-tc", 2.0)   # eigener Ton: Fall und tiefer Schlag
	Ton.spiele(spiel, "hit-boom", -2.0)
	if spiel.get("_einblendung") != null:
		spiel._einblendung.banner(tr("AUSGESCHALTET"), anzeige_name(p), Color("ff5a6e"))
	spiel.melde(tr("%s ist endgültig ausgeschaltet. Beute: %s") % [anzeige_name(p), _belohnung()], 4.0)


## Ring als Beute – passend zu seiner Truppenart: neuer Ring (Finger frei) oder eine Stufe mehr; sonst Gold.
## in Befehl 24 ungenutzt, bleibt für später.
func _beute(art: String) -> String:
	var kd: Kommandant = spiel.kommandant
	if kd == null or kd.fortschritt == null:
		return ""
	var f: BrakkFortschritt = kd.fortschritt
	var passend: Array = []
	var andere: Array = []
	for r: String in BrakkFortschritt.RINGE:
		var st := f.ring_stufe(r)
		var geht := st < BrakkFortschritt.RING_PREISE.size() and (st > 0 or f.ringe.size() < f.finger())
		if not geht:
			continue
		if str((BrakkFortschritt.RINGE[r] as Dictionary).get("truppe", "")) == art:
			passend.append(r)
		else:
			andere.append(r)
	var liste := passend if not passend.is_empty() else andere
	if liste.is_empty():
		spiel.budget += int(BrakkFortschritt.RING_PREISE[0])
		return tr("%d Gold") % int(BrakkFortschritt.RING_PREISE[0])
	var ring := str(Zufall.waehle(liste))
	var st0 := f.ring_stufe(ring)
	spiel.budget += int(BrakkFortschritt.RING_PREISE[st0])   # geschenkt: der Preis kommt dazu und wird gleich bezahlt
	if f.kaufe(ring, spiel) != "":
		return ""
	return tr("%s (Stufe %d)") % [tr(str((BrakkFortschritt.RINGE[ring] as Dictionary).get("name", ring))), f.ring_stufe(ring)]


func _sonde(text: String) -> void:
	spiel.melde(tr("Sonde 7: „%s“") % text, 5.0)
	Ton.spiele(spiel, "funkspruch")


# ------------------------------------------------------------------ Bildschirme (Teil 7, 22.11.)

const ART_TEXT := {"technogunner": "Technogunner", "scharfschuetze": "Scharfschütze", "plasmawerfer": "Plasmawerfer"}
const WAFFE_TEXT := {"technogunner": "mit dem Lasergewehr", "scharfschuetze": "mit dem Scharfschützengewehr", "plasmawerfer": "mit dem Plasmawerfer"}
const LAGE_TEXT := {
	"hinterhalt": "aus dem Hinterhalt", "wall": "von einem Wall herab", "brand": "im Brandfeld", "dach": "oben auf dem Erdwall",
	"luft": "mitten im Sprung", "fern": "aus großer Entfernung", "nah": "aus nächster Nähe", "": "im offenen Feuergefecht",
}
## Was er zum Abschied sagt (3–4 Zeilen je Lage; Hologramm-Stil im Deathscreen)
const TOD_ZEILEN := {
	"erst": [
		"Befehl 24 ist Befehl 24, Kommandant. Nichts Persönliches.",
		"Ich habe nur gezielt. Den Rest haben Sie erledigt.",
		"Sonde 7 wird zufrieden sein. Ich bin es auch.",
		"Sie haben mich nicht kommen sehen. Das war der Plan.",
	],
	"rache": [
		"Das Knie spüre ich bis heute. Sie spüren jetzt gar nichts mehr.",
		"Sie haben mich in den Schild geschickt. Ich habe den Rückweg gefunden.",
		"Einmal Sie, einmal ich. Ich zähle mit, Kommandant.",
		"Narben verheilen. Ihre Bilanz nicht.",
	],
	"wieder": [
		"Schon wieder? Langsam wird es Routine.",
		"Ich kenne Ihre Wege inzwischen besser als Sie.",
		"Gleiche Stelle, gleiche Uhrzeit, gleiches Ergebnis.",
		"Soll ich es aufschreiben, Kommandant? Ach, ich habe ja eine Kartei.",
	],
	"befoerdert": [
		"Gestern ohne Namen. Heute mit Ihrem.",
		"Merken Sie sich mein Gesicht. Sie werden es wiedersehen.",
		"Die Beförderung widme ich Ihnen, Kommandant.",
		"Ein Name. Endlich. Danke für die Hilfe.",
	],
	"sonde": [   # Sonde 7 selbst hat Brakk im Duell erledigt
		"Befehl 24 gilt auch für Sie, Kommandant. Ich habe ihn nur selbst ausgeführt.",
		"Ich habe Ihnen jeden Weg angesagt. Diesen hier habe ich Ihnen verschwiegen.",
		"Kein Soldat, keine Kartei, kein Name an der Wand. Nur ich, Kommandant.",
	],
}


## „Stand 2 : 1 für ihn“ (er = seine Siege über Brakk, brakk = Bergungen durch Brakk)
static func bilanz_text(p: Dictionary) -> String:
	var b: Dictionary = p.get("bilanz", {})
	var er := int(b.get("er", 0))
	var br := int(b.get("brakk", 0))
	return "Stand %d : %d %s" % [er, br, "für ihn" if er > br else ("für dich" if br > er else "– ausgeglichen")]


## Deathscreen: wer Brakk erledigt hat ({} = keine Einheit – Turm, Batterie: der bisherige Schluss).
func tod_bericht() -> Dictionary:
	if erledigt_von.is_empty():
		return {}
	var p := erledigt_von
	var i := erledigt_info
	var art := str(i.get("art", p["art"]))
	var lage := str(i.get("lage", ""))
	var bil: Dictionary = p["bilanz"]
	var art_der_zeile := "befoerdert" if bool(i.get("namenlos", false)) else ("rache" if int(bil["brakk"]) > 0 else ("wieder" if int(bil["er"]) >= 2 else "erst"))
	var zeilen: Array = TOD_ZEILEN[art_der_zeile]
	# Nur für den Deathscreen (nicht gespeichert): Texte schon übersetzt; „art“ und „dienstgrad“ übersetzt brakk_sieg.gd
	var aus := {
		"name": anzeige_name(p), "art": str(ART_TEXT.get(art, art)), "rang": int(p["rang"]), "dienstgrad": dienstgrad(p),
		"begegnung": int(i.get("begegnung", 1)), "bilanz": satz(bilanz_text(p)),
		"womit": (tr("mit %s %s") % [tr(NemesisFaehigkeiten.name_von(str(i["faehigkeit"]))), tr(str(LAGE_TEXT.get(lage, LAGE_TEXT[""])))]) if str(i.get("faehigkeit", "")) != "" \
			else (tr("mit seinem %s (gelernt von dir) %s") % [tr(NemesisGewohnheiten.name_von(str(i["gewohnheit"]))), tr(str(LAGE_TEXT.get(lage, LAGE_TEXT[""])))]) if str(i.get("gewohnheit", "")) != "" \
			else (tr("%s %s") % [tr(str(NemesisLernen.TEXT.get(str(i.get("taktik", "")), ""))), tr(str(WAFFE_TEXT.get(art, "")))]) if str(i.get("taktik", "")) not in ["", "direkt"] \
			else tr("%s %s") % [tr(str(LAGE_TEXT.get(lage, LAGE_TEXT[""]))), tr(str(WAFFE_TEXT.get(art, "")))],
		"zeile": tr(str(zeilen[randi() % zeilen.size()])), "namenlos": bool(i.get("namenlos", false)),
		"art_dativ": tr("Scharfschützen", "dativ") if art == "scharfschuetze" else tr(str(ART_TEXT.get(art, art))),
		"grund": tr("Begründung: %s") % tr(str(TAT_TEXT["letzter_treffer"])),
		"duell": bool(i.get("duell", false)),
		"aufstieg": "" if bool(i.get("namenlos", false)) or int(p["rang"]) <= int(i.get("rang_vorher", 0)) else tr("Aufstieg: %s → %s") % [tr(DIENSTGRADE[int(i.get("rang_vorher", 0))]), tr(dienstgrad(p))],
	}
	if bool(p.get("sonde", false)):   # Sonde 7 selbst – kein Soldat, kein Dienstgrad, nichts gespeichert
		aus["art"] = TITEL_KOMMANDANTIN
		aus["dienstgrad"] = "–"
		aus["bilanz"] = satz("Stand 1 : 0 für sie")
		aus["womit"] = tr("im Duell mit MG und Lenkraketen")
		aus["zeile"] = tr(str(Zufall.waehle(TOD_ZEILEN["sonde"] as Array)))
		aus["aufstieg"] = ""
	return aus


## Siegbild/Bericht: was dieser Lauf mit den Eliten gemacht hat – je [Name, Art, Zusatz] (Art: befoerdert / vertrieben /
## ausgeschaltet).
func lauf_liste() -> Array:
	var aus: Array = []
	for b: Dictionary in befoerderungen:
		aus.append([anzeige_mit_titel(b["person"] as Dictionary), "befoerdert", str(TAT_TEXT.get(str(b["grund"]), ""))])
	for p: Dictionary in personen + versetzt:   # auch wer am Laufende versetzt wurde
		var n := int((p.get("lauf", {}) as Dictionary).get("bergungen", 0))
		if benannt(p) and n > 0:
			aus.append([anzeige_mit_titel(p), "vertrieben", "" if n == 1 else "%d×" % n])
	for p: Dictionary in ausgeschaltet:
		aus.append([anzeige_mit_titel(p), "ausgeschaltet", ""])
	for p: Dictionary in versetzt:
		aus.append([anzeige_mit_titel(p), "versetzt", str(p.get("nachfolger", ""))])   # von einem Neuen verdrängt
	return aus


## C1 (26.11., Paul): wer in diesem Lauf befördert wurde oder Rang gewonnen hat – Personen-ID -> Text fürs Namensschild
## im Hangar („befördert“ / „Rang 2 → 3“).
func aufstiege() -> Dictionary:
	var aus := {}
	for p: Dictionary in personen:
		var pl: Dictionary = p.get("lauf", {})
		if not benannt(p):
			continue
		if bool(pl.get("neu", false)):
			aus[int(p["id"])] = "befördert"   # sprache: fest (gespeicherter Bericht)
		elif bool(pl.get("rang_plus", false)):
			aus[int(p["id"])] = "Rang %d → %d" % [int(p["rang"]) - 1, int(p["rang"])]   # sprache: fest (gespeicherter Bericht)
	return aus


## Die Meistgesuchten aus user://nemesis.json (fehlt die Datei: leer). Verträgt fehlende und alte Felder.
static func meistgesuchte() -> Array:
	var d := _datei_lesen()
	var aus: Array = []
	for x: Variant in (d.get("personen", []) as Array if d.get("personen", []) is Array else []):
		var p := person_aus(x)
		if not p.is_empty() and str(p["name"]) not in ["?", ""]:
			aus.append(p)
	for p: Dictionary in aus:
		look_geben(p, aus)   # in der Reihenfolge der Datei, wie beim Laden
	aus.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rang"]) > int(b["rang"]) or (int(a["rang"]) == int(b["rang"]) and _guete(a) > _guete(b)))
	return aus


## Partie verlassen, bevor der Lauf endete: trotzdem speichern (ohne Rangaufstieg).
func _exit_tree() -> void:
	if o24 != null and o24.laeuft and not _gespeichert:
		lauf_ende(true)


## Namensschilder in der Ego-Sicht (rein optisch, im Bildtakt).
## Vorgabe Paul: „die Namen sind zu groß“, sie überlappten zu Textbrei – kleiner; nah (NEMESIS_SCHILD_NAH) Dienstgrad +
## Name und darunter der Beiname (und Titel), weiter weg nur der Eigenname, ab NEMESIS_SCHILD_FERN nichts. Eine
## laufende Fähigkeit wird immer angesagt. Stehen Benannte dicht beieinander, rücken ihre Schilder in der Höhe auseinander.
func _process(_delta: float) -> void:
	if o24 != null:
		_beam_pflegen()
	var hd: HdAnsicht = spiel.hd if spiel != null else null
	var noch := {}
	var k: Kommandant = spiel.kommandant if spiel != null else null
	if hd != null:
		var orte: Array = []   # [Einheit-ID, Position, Zeilen] der gezeigten Schilder, für die Staffelung
		# voll beschriftet nur der Benannte, auf den Brakk gerade zielt (kleinster Winkel zur Blickrichtung, höchstens 15°)
		var fokus := -1
		var ego: EgoModus = spiel.ego
		if ego != null and k != null:
			var blick := Vector2(-sin(ego.gier), -cos(ego.gier))
			var bester := deg_to_rad(15.0)
			for id: int in _person_von:
				var x: Variant = instance_from_id(id)
				if benannt(_person_von[id] as Dictionary) and is_instance_valid(x):
					var zu := (x as Einheit).position - k.position
					if zu.length() > 1.0 and absf(blick.angle_to(zu)) < bester:
						bester = absf(blick.angle_to(zu))
						fokus = id
		var reihe: Array = _person_von.keys()
		if reihe.has(fokus):
			reihe.erase(fokus)
			reihe.append(fokus)   # das volle Schild zuletzt: es landet oben auf dem Stapel
		if o24.szene_laeuft():
			reihe.clear()   # die Szenen schreiben die Namen selbst
		for id: int in reihe:
			var p: Dictionary = _person_von[id]
			var e: Variant = instance_from_id(id)
			if not is_instance_valid(e) or (not benannt(p) and (faehigkeiten == null or faehigkeiten.schild_zeile(e as Einheit) == "")) or not (e as Einheit).is_visible_in_tree() or not (e as Einheit)._sprite.visible:
				continue   # unsichtbar (Sniper im Dunkeln): kein Schild
			var u := e as Einheit
			var fs := u.get_node_or_null("Frontschild") as Sprite2D   # Frontschild immer zur Blickrichtung   (Knotenname; sprache: fest)
			if fs != null:
				fs.offset.x = -12.0 if u._sprite.flip_h else 6.0
			var d := u.position.distance_to(k.position) / Werte.ZELLE if k != null else 0.0
			var ansage := faehigkeiten.schild_zeile(u) if faehigkeiten != null else ""
			if d > Werte.NEMESIS_SCHILD_FERN and ansage == "":
				continue
			noch[id] = true
			var schild: Label3D = _schilder.get(id, null)
			if schild == null:
				schild = Label3D.new()
				schild.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				schild.font_size = 30
				schild.outline_size = 8
				schild.fixed_size = true   # gleich groß auf dem Bildschirm, egal wie weit (vorher wuchs es nah zu riesigem Text)
				schild.pixel_size = 0.0012   # ≈ 17 Bildpunkte je Zeile bei 720p
				schild.outline_modulate = Color(0.05, 0.03, 0.08, 0.9)
				hd.add_child(schild)
				_schilder[id] = schild
			var text := ""
			if o24.herausforderer != null and o24.herausforderer.ist_er(u):
				text = str(p["name"])   # Boss-Präsenz 1e (7.12., Paul): über dem Boss nur der Eigenname (mit Rangwinkel), der Angriff steht im Banner oben
			elif benannt(p) and d <= Werte.NEMESIS_SCHILD_NAH and (id == fokus or fokus < 0 and _person_von.size() == 1):
				text = "%s %s" % [tr(dienstgrad(p)), str(p["name"])]
				if str(p["beiname"]) != "":
					text += "\n" + tr("‚%s‘") % tr(str(p["beiname"]))
					if titel_text(p) != "":
						text += " · " + satz(titel_text(p))   # Zusatztitel neben dem Beinamen
				elif titel_text(p) != "":
					text += "\n" + satz(titel_text(p))
			elif d <= Werte.NEMESIS_SCHILD_FERN:
				text = str(p["name"])
			if ansage != "":
				text += ("\n" if text != "" else "") + ansage   # Fähigkeit angekündigt bzw. läuft
			if schild.text != text:
				schild.text = text
			schild.modulate = umriss_farbe(p).lightened(0.25)
			# Staffeln: Schilder, die sich auf dem Bildschirm überdecken würden (nah beieinander im Verhältnis zur
			# Entfernung), rücken um die Zeilen der schon gesetzten nach oben – feste Bildschirmgröße, also mit d skaliert
			var zeilen := text.count("\n") + 1
			var zeile_welt := 0.04 * maxf(1.0, d)   # Höhe einer Zeile in Feldern bei dieser Entfernung
			var breite := 0.018 * maxf(1.0, d) * float(maxi(8, text.get_slice("\n", 0).length()))   # Breite der ersten Zeile in Feldern (≈ 8 px je Zeichen)
			var hoch := 0
			for o: Array in orte:
				if (o[1] as Vector2).distance_to(u.position) / Werte.ZELLE < breite:
					hoch += int(o[2])
			orte.append([id, u.position, zeilen])
			var h := (1.75 if bool(u.daten.get("elite", false)) else 1.35) + (hd.H if u.in_stellung() else 0.0) + zeile_welt * (0.5 * float(zeilen - 1) + float(hoch))   # über der Krone der Eliten
			schild.position = Vector3(u.position.x / Werte.ZELLE, h, (u.position.y - Werte.KARTE_OBEN) / Werte.ZELLE)
	for id: int in _schilder.keys():
		if not noch.has(id):
			(_schilder[id] as Node).queue_free()
			_schilder.erase(id)
