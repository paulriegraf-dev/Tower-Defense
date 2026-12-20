class_name Phantom
extends RefCounted
## Phantom-Modus: Dateien, Preise und Budgets.
## Ein Verteidigungs-Phantom ist der aufgezeichnete Bau eines Spielers (je Runde), ein Angriffs-Phantom seine 20 Wellen.
## Die Dateien liegen im Projektordner unter „Phantom Dateien“, getrennt nach Angreifer und Verteidiger.
## Was dort liegt, wird mit dem Spiel ausgeliefert (der Pool für alle Spieler); eigene Läufe im fertigen Spiel
## landen im Benutzerordner unter demselben Namen.

const WURZELN: Array[String] = ["res://Phantom Dateien", "user://Phantom Dateien"]
const UNTERORDNER := {"verteidigung": "Verteidiger", "angriff": "Angreifer"}   # sprache: fest (Ordnernamen)
## Version der Phantom-Dateien (16.11.): Ändern sich die Regeln so, dass alte Aufzeichnungen nicht mehr passen, wird sie
## hochgezählt – ältere Dateien werden dann weder gezählt noch gezogen, egal ob im Pool oder im Benutzerordner.
## Dateien ohne Eintrag gelten als Version 1.
const PHANTOM_VERSION: int = 2
## Season. Season 0 = alte Regeln (bis Version 88), Season 1 = Standard B2 + Stufen v2. Pool, Rangliste
## und Elo gelten nur innerhalb einer Season; Dateien ohne Eintrag sind Season 0 und werden nicht mehr gezogen (sie
## bleiben liegen = Archiv). Online zählt die Season erst, wenn die Datenbank sie kennt (Werte.ONLINE_SEASON_BEREIT).
const SEASON: int = 1


## Season einer Phantom-Datei (fehlt der Eintrag: 0).
static func season(daten: Dictionary) -> int:
	return int(daten.get("season", 0))


## Die Ordner einer Art ("verteidigung" oder "angriff"): erst der Pool im Projekt, dann der Benutzerordner.
static func ordner(art: String) -> Array:
	var liste_: Array = []
	for w: String in WURZELN:
		liste_.append(w + "/" + str(UNTERORDNER[art]))
	return liste_
# Startwerte, falls „Phantom Dateien/preise.json“ fehlt. Anker: Hund = 10.
## Balance: Schild 45 → 70, Schwarm 70 → 110, Belagerung 150 → 180, Fahne 60 → 75 (in den Angriffs-Phantomen
## liefen Schildträger ab Runde 3, 8 Schwarmgeister oder 10–16 Fahnenträger je Runde – zu viel Wirkung je Budget).
const PREISE := {"hund": 10, "sphaere": 35, "fahne": 75, "sprenger": 55, "rauch": 50, "belagerung": 180, "schild": 70, "sani": 50, "schwarm": 110}
## Der Angriff beginnt in dieser Runde – davor passiert zu wenig, und kürzere Läufe bringen mehr Läufe.
## Die Budgets der Runden davor verfallen. Verteidiger- und Normalmodus spielen weiter ab Runde 1.
const ANGRIFF_AB_RUNDE := 8
## Patt in Runde 20 – so viele Sekunden Echtzeit ohne Treffer am HQ und ohne genommenes Leben, dann
## gilt die Verteidigung als gehalten. Ab PATT_WARNUNG_SEK vorher läuft sichtbar ein Countdown.
const PATT_SEK := 60.0
const PATT_WARNUNG_SEK := 15.0
const WURF_AUFSCHLAG: int = 40
const WURF_HOECHSTENS: int = 4          # so viele Einheiten fasst ein Wurf
const NICHT_WERFBAR: Array[String] = ["belagerung"]
const TYPEN: Array[String] = ["hund", "sphaere", "fahne", "sprenger", "rauch", "belagerung", "schild", "sani", "schwarm"]

static var _preise: Dictionary = {}
static var _wurf: int = -1

## Revanche gegen dasselbe Phantom – höchstens so oft je Phantom und Sitzung. Der Zähler lebt nur im
## Speicher (statisch: übersteht den Szenenwechsel, ein Neustart des Spiels setzt ihn zurück).
const REVANCHEN_JE_PHANTOM := 2
static var revanchen: Dictionary = {}   # Phantom (Dateiname ohne Endung, bei Online-Phantomen die ID) -> verbraucht


static func revanche_frei(pfad: String) -> bool:
	return int(revanchen.get(pfad.get_file().get_basename(), 0)) < REVANCHEN_JE_PHANTOM


static func revanche_zaehlen(pfad: String) -> void:
	var k := pfad.get_file().get_basename()
	revanchen[k] = int(revanchen.get(k, 0)) + 1


static func _lade_preise() -> void:
	if _wurf >= 0:
		return
	_preise = PREISE.duplicate()
	_wurf = WURF_AUFSCHLAG
	for wurzel: String in WURZELN:
		var pfad := wurzel + "/preise.json"
		if not FileAccess.file_exists(pfad):
			continue
		var daten: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
		if daten is Dictionary:
			for typ: String in (daten.get("preise", {}) as Dictionary):
				if _preise.has(typ):
					_preise[typ] = int(daten["preise"][typ])
			_wurf = int(daten.get("wurf_aufschlag", _wurf))
		return


static func preis(typ: String) -> int:
	_lade_preise()
	return int(_preise.get(typ, 0))


static func wurf_aufschlag() -> int:
	_lade_preise()
	return _wurf


## Preis eines Trupps im Format von Werte.WELLEN ({"weg", "typen", ...}).
static func trupp_preis(trupp: Dictionary) -> int:
	var summe := 0
	for typ: String in trupp["typen"]:
		summe += preis(typ)
	if trupp.get("weg", "l") == "w" and not (trupp["typen"] as Array).is_empty():
		summe += wurf_aufschlag()
	return summe


static func plan_preis(trupps: Array) -> int:
	var summe := 0
	for t: Dictionary in trupps:
		summe += trupp_preis(t)
	return summe


# --- Phantom-Eliten: Elite-Akt per Draft, Elite-Preise, Boss-Karte (Werte, Block „Phantom-Eliten“) ---
# `elite` (PhantomPartie.elite): {"folge": {"11": [Typen gemischt], "15": [...]}, "wahl": {"11": "hund", "15": ""}}.
# "folge" wird beim Start des Laufs gemischt (Fortsetzen würfelt nicht neu); die Angebote eines Akts sind die ersten
# beiden Typen seiner Folge, die in einem früheren Akt nicht gewählt wurden. Wahl "" = kein Elite-Akt.

const ELITE_ANGEBOTE := 2


## Index des Phantom-Akts, in dem Runde `runde` liegt (-1 = keiner).
static func elite_akt(runde: int) -> int:
	for i in Werte.PHANTOM_ELITE_AKTE.size():
		var a: int = Werte.PHANTOM_ELITE_AKTE[i]
		if runde >= a and runde < a + Werte.ELITE_AKT_LAENGE:
			return i
	return -1


## Erste Runde des Akts von `runde` (0 = kein Akt).
static func akt_beginn(runde: int) -> int:
	var i := elite_akt(runde)
	return 0 if i < 0 else int(Werte.PHANTOM_ELITE_AKTE[i])


static func ist_boss_runde(runde: int) -> bool:
	var a := akt_beginn(runde)
	return a > 0 and runde == a + Werte.ELITE_AKT_LAENGE - 1


## Neuer Draft für einen Lauf: je Akt die Typen seines Pools in eigener Zufallsfolge (nicht der Simulations-Zufall).
static func neuer_draft(rng: RandomNumberGenerator) -> Dictionary:
	var folge := {}
	for i in Werte.PHANTOM_ELITE_AKTE.size():
		var pool: Array = (Werte.ELITE_POOLS[Werte.PHANTOM_ELITE_POOLS[i]] as Array).filter(func(t: String) -> bool: return Werte.ELITE_GEBAUT.has(t))
		for k in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var x: Variant = pool[k]
			pool[k] = pool[j]
			pool[j] = x
		folge[str(Werte.PHANTOM_ELITE_AKTE[i])] = pool
	return {"folge": folge, "wahl": {}}


## Die Angebote des Akts, der in Runde `beginn` anfängt: die ersten Typen seiner Folge ohne frühere Wahl.
static func elite_angebote(elite: Dictionary, beginn: int) -> Array:
	var frueher: Array = []
	for k: String in (elite.get("wahl", {}) as Dictionary):
		if int(k) < beginn:
			frueher.append(str(elite["wahl"][k]))
	var aus: Array = []
	for t: Variant in (elite.get("folge", {}) as Dictionary).get(str(beginn), []):
		if not frueher.has(str(t)) and aus.size() < ELITE_ANGEBOTE:
			aus.append(str(t))
	return aus


## Ist für den Akt von `runde` schon gewählt (auch „kein Elite-Akt“)?
static func elite_gewaehlt(elite: Dictionary, runde: int) -> bool:
	var a := akt_beginn(runde)
	return a > 0 and (elite.get("wahl", {}) as Dictionary).has(str(a))


## Elite-Typ der Runde ("" = kein Akt oder keine Elite gewählt).
static func elite_typ(runde: int, elite: Dictionary) -> String:
	var a := akt_beginn(runde)
	if a == 0:
		return ""
	return str((elite.get("wahl", {}) as Dictionary).get(str(a), ""))


## Preis einer Einheit in Runde `runde` des Laufs: im Akt des gewählten Typs sein Elite-Preis, sonst der Grundpreis.
## (Budget und `preis()` bleiben beim Grundpreis.)
static func preis_im_lauf(typ: String, runde: int, elite: Dictionary) -> int:
	if typ != "" and elite_typ(runde, elite) == typ:
		return int(Werte.PHANTOM_ELITE_PREIS.get(typ, preis(typ)))
	return preis(typ)


## Boss-Karte: ein fester Anteil des Budgets der Runde, auf 5 gerundet.
static func boss_preis(runde: int) -> int:
	return roundi(budget(runde) * Werte.PHANTOM_BOSS_ANTEIL / 5.0) * 5


## Der Trupp der Boss-Karte (die Battlesphäre kommt wie bei den Elitewellen hinter zwei Schildträgern).
static func boss_trupp(typ: String) -> Dictionary:
	return {"weg": "l", "typen": ["schild", "schild", typ] if typ == "sphaere" else [typ], "pause": 0.0, "boss": typ}


static func trupp_preis_im_lauf(trupp: Dictionary, runde: int, elite: Dictionary) -> int:
	if str(trupp.get("boss", "")) != "":
		return boss_preis(runde)
	var summe := 0
	for typ: String in trupp["typen"]:
		summe += preis_im_lauf(typ, runde, elite)
	if trupp.get("weg", "l") == "w" and not (trupp["typen"] as Array).is_empty():
		summe += wurf_aufschlag()
	return summe


static func plan_preis_im_lauf(trupps: Array, runde: int, elite: Dictionary) -> int:
	var summe := 0
	for t: Dictionary in trupps:
		summe += trupp_preis_im_lauf(t, runde, elite)
	return summe


static func hat_boss(trupps: Array) -> bool:
	for t: Dictionary in trupps:
		if str(t.get("boss", "")) != "":
			return true
	return false


## Budget des Angreifers in Runde `nr`: 18.11. geglättet – Preis der entworfenen Welle dieser Runde doppelt,
## der Nachbarrunden einfach (vorher sprang es z. B. von Runde 8 auf 9 um 41 %). Die letzte Runde bleibt ungeglättet.
static func budget(nr: int) -> int:
	if nr >= Werte.LETZTE_RUNDE:
		return _wellen_preis(nr)
	var vorher := _wellen_preis(maxi(nr - 1, 1))
	var nachher := _wellen_preis(mini(nr + 1, Werte.LETZTE_RUNDE - 1))
	return roundi((vorher + 2 * _wellen_preis(nr) + nachher) / 20.0) * 5


## Preis der entworfenen Welle einer Runde.
## (Trupps, die in der letzten Runde nur in jedem n-ten Durchgang kommen, zählen anteilig.)
static func _wellen_preis(nr: int) -> int:
	var summe := 0
	for t: Dictionary in Werte.wellen_plan(nr, true)["trupps"]:   # Grundtabelle: Budgets und alte Phantome bleiben vergleichbar; letzte Runde = Gegenangriff
		# Trupps, die in der letzten Runde nur in jedem n-ten Durchgang kommen, zählen anteilig (ein Drittel je Durchgang)
		summe += roundi(trupp_preis(t) / float(maxi(1, int(t.get("jeder", 1)))))
	return summe


# --- Wertung eines Angriffs (alles Startwerte) ---
const PUNKTE_JE_LEBEN: int = 100        # je genommenes Leben ...
const SPAR_FAKTOR: float = 1.0          # ... mal (1 + Anteil des nicht genutzten Budgets): wer mit halbem Budget trifft, bekommt das 1,5-Fache
const PUNKTE_GEKNACKT: int = 1000       # je Verteidigung, die fällt
const PUNKTE_FRUEH: int = 0             # gestrichen (war 50 je Runde vor Runde 20) – frühes Knacken lohnt sich schon durch den nächsten Gegner
## Punkte gegen eine Verteidigung zählen nach ihrer Stärke (Elo): (Elo / 1000)², begrenzt auf 0,5 bis 2.
## Gegen schwache Bauten gibt es weniger, gegen starke mehr. Ohne Elo (offline) zählt ×1.
const STAERKE_MIN: float = 0.5
const STAERKE_MAX: float = 2.0


static func staerke(elo: float) -> float:
	if elo <= 0.0:
		return 1.0
	return clampf(pow(elo / 1000.0, 2.0), STAERKE_MIN, STAERKE_MAX)
const PUNKTE_JE_SEKUNDE_20: int = 10    # letzte Runde: je Sekunde, die das eigene HQ hält


## Rechnet die Wertung aus dem Rundenprotokoll eines Angriffs: {"gesamt", "leben", "geknackt", "runde20", "zeilen"}.
static func wertung(runden: Array) -> Dictionary:
	var leben := 0
	var geknackt := 0
	var runde20 := 0
	var genommen := 0
	var gefallen := 0
	var faktoren := {}
	for r: Dictionary in runden:
		var n := int(r.get("leben_genommen", 0))
		var f := float(r.get("staerke", 1.0))
		faktoren[snappedf(f, 0.01)] = true
		genommen += n
		if n > 0:
			var frei := clampf(1.0 - float(r.get("punkte", 0)) / maxf(1.0, float(r.get("budget", 1))), 0.0, 1.0)
			leben += roundi(n * PUNKTE_JE_LEBEN * (1.0 + SPAR_FAKTOR * frei) * f)
		if r.get("geknackt", false):
			gefallen += 1
			geknackt += roundi((PUNKTE_GEKNACKT + PUNKTE_FRUEH * maxi(0, Werte.LETZTE_RUNDE - int(r["runde"]))) * f)
		if int(r["runde"]) >= Werte.LETZTE_RUNDE:
			runde20 += roundi(float(r.get("hq_sekunden", r.get("sekunden", 0.0))) * PUNKTE_JE_SEKUNDE_20)   # ab dem Sturm
	var zeilen: PackedStringArray = []
	zeilen.append(Sprache.t("%d Leben genommen: %d") % [genommen, leben])
	if gefallen > 0:
		zeilen.append(Sprache.tn("%d Verteidigung geknackt: %d", "%d Verteidigungen geknackt: %d", gefallen) % [gefallen, geknackt])
	if runde20 > 0:
		zeilen.append(Sprache.t("Runde 20 gehalten: %d") % runde20)
	if faktoren.size() > 1 or not faktoren.has(1.0):
		var fs: Array = faktoren.keys()
		fs.sort()
		zeilen.append(Sprache.t("Gegnerstärke %s") % Sprache.komma(", ".join(fs.map(func(x): return "×%.2f" % float(x)))))
	return {"gesamt": leben + geknackt + runde20, "leben": leben, "geknackt": geknackt, "runde20": runde20, "zeilen": zeilen}


# --- Wertung einer Verteidigung gegen ein Angriffs-Phantom (18.11., Startwerte) ---
const V_PUNKTE_JE_RUNDE: int = 100      # je überstandene Runde
const V_PUNKTE_JE_LEBEN: int = 150      # je Leben, das am Ende noch steht
const V_PUNKTE_SIEG: int = 1500         # das HQ des Angreifers zerstört


## Wertung des Verteidigers: {"gesamt", "zeilen"}. `runden` = überstandene Runden, `leben` = am Ende übrig.
## `hq_zerstoert` false = durch Patt gehalten (Runden und Leben zählen, der Bonus fürs zerstörte HQ nicht).
static func verteidigungs_wertung(runden: int, leben: int, sieg: bool, hq_zerstoert: bool = true) -> Dictionary:
	var r := maxi(0, runden) * V_PUNKTE_JE_RUNDE
	var l := maxi(0, leben) * V_PUNKTE_JE_LEBEN if sieg else 0
	var s := V_PUNKTE_SIEG if sieg and hq_zerstoert else 0
	var zeilen: PackedStringArray = [Sprache.t("%d Runden gehalten: %d") % [runden, r]]
	if sieg:
		zeilen.append(Sprache.t("%d Leben übrig: %d") % [leben, l])
	if s > 0:
		zeilen.append(Sprache.t("Sieg: %d") % s)
	return {"gesamt": r + l + s, "zeilen": zeilen}


## Elo-Ergebnis für den Angreifer gegen eine Verteidigung: Anteil der genommenen Leben, geknackt = 1.
## Ergebnis für den Angreifer, 0..1 (Elo, `duell_melden` online).
##   geknackt vor Runde 20: 0,85–1,0 – je früher, desto mehr (die Runden, die die Verteidigung gehalten hat, zählen mild)
##   erst in Runde 20 gefallen (Jagd aufs HQ): DUELL_RUNDE20 – sie hat das reguläre Spiel gehalten
##   nicht geknackt: genommene Leben × DUELL_LEBEN (höchstens knapp unter Runde 20)
## `runden` = so viele Runden lief dieses Duell (Ersatz-Phantom: nur der Rest). Weniger als alle eines Angriffs
## (25.11.: ab Runde ANGRIFF_AB_RUNDE, also 13) und nicht geknackt:
## Ergebnis zur Mitte hin gedämpft – ein Ersatz-Phantom, das nur die letzten Runden hält, ist kein voller Sieg.
const DUELL_RUNDE20: float = 0.75
const DUELL_LEBEN: float = 0.7
const DUELL_GEKNACKT_MIN: float = 0.85
## Ab diesem Ergebnis zählt ein Duell online als Sieg des Angreifers (sonst „gehalten“, siehe duell_melden).
const DUELL_SIEG_AB: float = 0.749

static func duell_ergebnis(leben_genommen: int, geknackt: bool, runde: int = 0, runden: int = 0) -> float:
	var letzte := Werte.LETZTE_RUNDE
	if geknackt:
		if runde >= letzte:
			return DUELL_RUNDE20
		if runde <= 0:
			return 1.0
		return clampf(DUELL_GEKNACKT_MIN + (1.0 - DUELL_GEKNACKT_MIN) * float(letzte - runde) / float(maxi(1, letzte - 1)), DUELL_GEKNACKT_MIN, 1.0)
	var s := DUELL_LEBEN * clampf(float(leben_genommen) / float(Werte.START_LEBEN), 0.0, 1.0)
	var voll := letzte - ANGRIFF_AB_RUNDE + 1
	if runden > 0 and runden < voll:
		s = 0.5 + (s - 0.5) * float(runden) / float(voll)
	return s


## Erste aufgezeichnete Runde eines Angriffs-Phantoms – neue beginnen in Runde 8, ältere in Runde 1.
static func start_runde(daten: Dictionary) -> int:
	var erste := 0
	for r: Dictionary in daten.get("runden", []):
		var n := int(r.get("runde", 0))
		if n > 0 and (erste == 0 or n < erste):
			erste = n
	return maxi(erste, 1)


## Ergebnis eines Angriffs gegen EINE Verteidigung für die Spieler-Angriffs-Elo – ohne weiche
## Faktoren (kein Früh-Bonus, keine Dämpfung bei Ersatz-Phantomen): geknackt vor Runde 20 = 1,0 · erst in Runde 20 gefallen
## = 0,75 · nicht geknackt = 0,7 × genommene Leben / 15. (Die Phantom-Elo rechnet weiter mit `duell_ergebnis`.)
static func spieler_ergebnis(leben_genommen: int, geknackt: bool, runde: int = 0) -> float:
	if geknackt:
		return DUELL_RUNDE20 if runde >= Werte.LETZTE_RUNDE else 1.0
	return DUELL_LEBEN * clampf(float(leben_genommen) / float(Werte.START_LEBEN), 0.0, 1.0)


## Alle Phantome einer Art ("verteidigung" oder "angriff"), neueste zuerst: [{"pfad", "titel"}].
## nur die laufende Season; `aus_season` >= 0 wählt eine andere (Befehl 24 baut seine Karte weiter aus Season 0).
static func liste(art: String, alle_groessen: bool = false, aus_season: int = -1) -> Array:
	var funde: Array = []
	var gesehen := {}
	for o: String in ordner(art):
		var dir := DirAccess.open(o)
		if dir == null:
			continue
		for datei: String in dir.get_files():
			if not datei.ends_with(".json") or gesehen.has(datei):
				continue
			var daten := lade(o + "/" + datei)
			if daten.is_empty() or str(daten.get("art", "")) != art:
				continue
			if int(daten.get("phantom_version", 1)) < PHANTOM_VERSION:
				continue   # veraltet
			if season(daten) != (SEASON if aus_season < 0 else aus_season):
				continue   # andere Season (alte Regeln) – bleibt als Archiv liegen
			# Verteidigungs-Phantome sind ein Bau auf einer bestimmten Kartengröße: nur passende ziehen
			var spalten := int((daten.get("karte", {}) as Dictionary).get("spalten", 20))
			if art == "verteidigung" and spalten != Werte.SPALTEN and not alle_groessen:
				continue
			gesehen[datei] = true
			var e: Dictionary = daten.get("ergebnis", {})
			var titel := "%s · %s" % [str(daten.get("spieler", "?")), str(daten.get("begonnen", datei)).replace("T", " ").left(16)]
			if art == "verteidigung":
				titel += " · %s in Runde %d, %d Leben" % [str(e.get("ausgang", "?")), int(e.get("runde", 0)), int(e.get("leben", 0))]   # sprache: fest (titel wird nicht angezeigt)
			else:
				titel += " · %d Leben genommen" % int(e.get("leben_genommen", 0))   # sprache: fest (titel wird nicht angezeigt)
			# Stärke für die Wahl „Stärkste“ ohne Verbindung: Angriff nach Wertung, Verteidigung nach übrigen Leben
			var wert := int(e.get("wertung", 0)) if art == "angriff" else int(e.get("leben", 0)) * 100 + int(e.get("runde", 0))
			funde.append({"pfad": o + "/" + datei, "titel": titel, "datei": datei, "begonnen": str(daten.get("begonnen", "")), "spalten": spalten,
				"spieler": str(daten.get("spieler", "?")), "wert": wert})
	funde.sort_custom(func(a, b): return str(a["begonnen"]) > str(b["begonnen"]))
	return funde


static func lade(pfad: String) -> Dictionary:
	if not FileAccess.file_exists(pfad):
		return {}
	var daten: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	if daten is Dictionary and (daten as Dictionary).has("runden"):
		return daten
	return {}


## Speichert ein Phantom und gibt den Pfad zurück ("" = hat nicht geklappt).
static func speichere(art: String, daten: Dictionary) -> String:
	daten["phantom_version"] = PHANTOM_VERSION
	if not daten.has("season"):
		daten["season"] = SEASON   # Angriffe entstehen immer in der laufenden Season
	var name := "%s-%s.json" % [art, Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")]
	for o: String in ordner(art):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(o))
		var datei := FileAccess.open(o + "/" + name, FileAccess.WRITE)
		if datei != null:
			datei.store_string(JSON.stringify(daten, "\t"))
			datei.close()
			return o + "/" + name
	return ""


## Macht aus einer aufgezeichneten Partie (Bauprotokoll) ein Verteidigungs-Phantom: je Runde der Bau zu Wellenbeginn.
## Dauerschaden steckt nicht drin – der Bau steht jede Runde so, wie er geplant war.
static func aus_partie(partie: Dictionary, quelle: String = "") -> Dictionary:
	if partie.has("experiment"):
		return {}   # Partien mit Experiment-Regeln werden nie zum Phantom
	var zellen := {}     # Vector2i -> {"typ", ...}
	var schilde := {}    # Batterie -> [Erdwall, Erdwall]
	var runden: Array = []
	for r: Dictionary in partie.get("runden", []):
		if not r.has("ergebnis"):
			continue
		var vorher: Array = []
		var mittendrin: Array = []
		for a: Dictionary in r["aktionen"]:
			if a.has("t"):
				mittendrin.append(a)
			else:
				vorher.append(a)
				_wende_an(zellen, schilde, a)
		var stand := _stand(zellen, schilde)
		for a: Dictionary in mittendrin:
			_wende_an(zellen, schilde, a)
		var e: Dictionary = r["ergebnis"]
		runden.append({"runde": int(r["runde"]), "budget_vorher": int(r.get("budget_vorher", 0)), "aktionen": vorher, "in_runde": mittendrin, "stand": stand,
			"original": {"ausgang": e["ausgang"], "leben": e["leben"], "leben_verloren": e["leben_verloren"], "checkpoints_verloren": e["checkpoints_verloren"], "sekunden": e["sekunden"], "waelle": e["waelle"]}})
	if runden.is_empty():
		return {}
	var letzte: Dictionary = runden[runden.size() - 1]
	return {
		"format": 1, "phantom_version": PHANTOM_VERSION, "art": "verteidigung", "quelle": quelle, "begonnen": str(partie.get("begonnen", "")), "spieler": Profil.name(), "profil": Profil.id(),
		"portrait": Profil.portrait(),
		"anfuehrer": str(partie.get("anfuehrer", "brakk")),   # das Phantom verteidigt mit den Regeln seines Anführers
		# Regeln der Aufnahme (Stufen v2, Modell) – nachgespielt wird damit. Alte Partien ohne Regeln = Season 0.
		"regeln": partie.get("regeln", {}), "season": SEASON if partie.get("regeln") is Dictionary else 0,
		"karte": {"spalten": Werte.SPALTEN, "zeilen": Werte.ZEILEN, "checkpoints": partie.get("checkpoints", []), "basis": partie.get("basis", [Werte.BASIS_ZELLE.x, Werte.BASIS_ZELLE.y])},
		"ergebnis": {"ausgang": letzte["original"]["ausgang"], "runde": letzte["runde"], "leben": letzte["original"]["leben"]},
		"runden": runden,
	}


static func _wende_an(zellen: Dictionary, schilde: Dictionary, a: Dictionary) -> void:
	var z := Vector2i(int(a["x"]), int(a["y"]))
	match str(a["a"]):
		"bau":
			var typ := str(a["typ"])
			if typ == "panzer":
				if zellen.has(z) and zellen[z]["typ"] == "wall":
					zellen[z]["panzer"] = true
			elif typ == "stellung" or typ == "turm" or typ == "tor" or typ == "spiegel" or typ == "magnet":
				if not zellen.has(z) or zellen[z]["typ"] != "wall":
					zellen[z] = {"typ": "wall"}
				zellen[z]["ausbau"] = typ
				if typ == "turm":
					zellen[z]["art"] = str(a.get("art", ""))   # ältere Protokolle ohne Turmart: ""
				if typ == "magnet":
					zellen[z]["richtung"] = [int(a.get("rx", 1)), int(a.get("ry", 0))]
			elif typ == "wall":
				zellen[z] = {"typ": "wall"}
			elif typ == "fabrik":
				zellen[z] = {"typ": "fabrik", "einheit": Werte.FABRIK_EINHEITEN[0], "stufe": 0}
			elif typ == "generator":
				var gp := Vector2i(int(a["px"]), int(a["py"])) if a.has("px") else z
				zellen[z] = {"typ": "generator", "partner": gp}
				if gp != z:
					zellen[gp] = {"typ": "generator_teil", "partner": z}
			elif typ == "batterie":
				var pz := Vector2i(int(a["px"]), int(a["py"]))
				zellen[z] = {"typ": "batterie", "partner": pz}
				zellen[pz] = {"typ": "fabrik", "einheit": "pilot", "stufe": 0, "partner": z}
				if a.has("tx"):   # zweites Batteriefeld (ältere Protokolle ohne)
					zellen[z]["teil"] = Vector2i(int(a["tx"]), int(a["ty"]))
		"abriss":
			if zellen.has(z):
				if zellen[z].has("partner"):
					var p: Vector2i = zellen[z]["partner"]
					zellen.erase(p)
					schilde.erase(p)
				zellen.erase(z)
				schilde.erase(z)
		"einheit":
			if zellen.has(z):
				zellen[z]["einheit"] = str(a["typ"])
		"upgrade":
			if zellen.has(z):
				zellen[z]["stufe"] = int(a["stufe"])
				if str(a.get("faehigkeit", "")) != "":
					zellen[z]["faehigkeit"] = str(a["faehigkeit"])
				if str(a.get("wahl2", "")) != "":
					zellen[z]["wahl2"] = str(a["wahl2"])   # Stufe-2-Karte (Stufen v2)
				if str(a.get("stufe4", "")) != "":
					zellen[z]["stufe4"] = str(a["stufe4"])   # Turm-Stufe-4-Verwandlung
				if str(a.get("turm2", "")) != "":
					zellen[z]["turm2"] = str(a["turm2"])   # Stufe-2-Wahl eines Formturms
				if str(a.get("neben", "")) != "":
					zellen[z]["pp_neben"] = "%s:%d" % [str(a["neben"]), int(a.get("neben_stufe", 1))]   # PliPlop-Nebenpfad
		"plus_truppe":   # Sonde 7: Fabrik hält eine Truppe mehr
			if zellen.has(z):
				zellen[z]["plus_truppe"] = true
		"zaun":   # Laserzaun: gewählter Erdwall
			if zellen.has(z):
				zellen[z]["zaun"] = [int(a["zx"]), int(a["zy"])]
		"werkstatt":   # Truppenturm-Ausbau „Werkstatt-Pilot“
			if zellen.has(z):
				zellen[z]["werkstatt"] = int(a.get("stufe", int(zellen[z].get("werkstatt", 0)) + 1))   # Werkstatt-Stufe
		"schild":
			if a.has("x2"):   # Schild von Erdwall zu Erdwall
				schilde[Vector2i(int(a["bx"]), int(a["by"]))] = [z, Vector2i(int(a["x2"]), int(a["y2"]))]
		"ziel":
			if zellen.has(z):
				zellen[z]["ziel"] = str(a["modus"])
		"figur":   # die Figur Irrtürmer stellt einen PliPlop um; die übrigen Fähigkeiten ändern den Bau nicht
			var v := Vector2i(int(a.get("vx", -1)), int(a.get("vy", -1)))
			if str(a.get("taste", "")) == "pp" and zellen.has(v):
				if not zellen.has(z):
					zellen[z] = zellen[v]   # freies Feld: der Erdwall zieht mit
					zellen.erase(v)
				else:
					for s: String in ["ausbau", "art", "stufe", "faehigkeit", "ziel"]:   # einzelner Erdwall: der alte bleibt leer stehen
						if (zellen[v] as Dictionary).has(s):
							zellen[z][s] = zellen[v][s]
							(zellen[v] as Dictionary).erase(s)
		"zuweisung":
			if zellen.has(z):
				var liste: Array = zellen[z].get("stellungen", [])
				var s := [int(a["sx"]), int(a["sy"])]
				if liste.has(s):
					liste.erase(s)
				else:
					liste.append(s)
				zellen[z]["stellungen"] = liste
		"turmzuweisung":   # Pfeil einer Besatzungs-Fabrik auf einen Formturm (an/aus wie in StufenV2.schalte_turm)
			if zellen.has(z):
				var tl: Array = zellen[z].get("tuerme", [])
				var t := [int(a["sx"]), int(a["sy"])]
				if tl.has(t):
					tl.erase(t)
				else:
					tl.append(t)
				zellen[z]["tuerme"] = tl


static func _stand(zellen: Dictionary, schilde: Dictionary) -> Dictionary:
	var waelle: Array = []
	var fabriken: Array = []
	var batterien: Array = []
	var generatoren: Array = []
	var felder: Array = zellen.keys()
	felder.sort_custom(func(a: Vector2i, b: Vector2i): return a.x < b.x or (a.x == b.x and a.y < b.y))
	for z: Vector2i in felder:
		var c: Dictionary = zellen[z]
		match str(c["typ"]):
			"wall":
				waelle.append([z.x, z.y, str(c.get("ausbau", "")), bool(c.get("panzer", false)), c.get("richtung", []), int(c.get("stufe", 1)), str(c.get("faehigkeit", ""))])
				if str(c.get("ausbau", "")) == "turm" and str(c.get("art", "")) != "":
					(waelle[waelle.size() - 1] as Array).append(str(c["art"]))   # Feld 8 = Turmart
				if str(c.get("ausbau", "")) == "turm" and str(c.get("stufe4", "")) != "":
					if (waelle[waelle.size() - 1] as Array).size() < 8:
						(waelle[waelle.size() - 1] as Array).append("")   # Feld 8 frei lassen (Turmart unbekannt)
					(waelle[waelle.size() - 1] as Array).append(str(c["stufe4"]))   # Feld 9 = Stufe-4-Verwandlung
				if str(c.get("ausbau", "")) == "turm" and bool(c.get("werkstatt", false)):
					var wl: Array = waelle[waelle.size() - 1]
					while wl.size() < 9:
						wl.append("")   # Felder 8 und 9 frei lassen
					wl.append(int(c["werkstatt"]) if not (c["werkstatt"] is bool) else 1)   # Feld 10 = Werkstatt-Pilot (8.12.: Stufe)
				if str(c.get("ausbau", "")) == "turm" and (str(c.get("pp_neben", "")) != "" or int(c.get("pp_preis", 0)) > 0):
					var wp: Array = waelle[waelle.size() - 1]
					while wp.size() < 9:
						wp.append("")
					if wp.size() < 10:
						wp.append(false)
					wp.append(str(c.get("pp_neben", "")))   # Feld 11 = PliPlop-Nebenpfad
					wp.append(int(c.get("pp_preis", 0)))     # Feld 12 = Preis des PliPlop
				if str(c.get("ausbau", "")) == "turm" and c.has("zaun"):
					var wz: Array = waelle[waelle.size() - 1]
					for leer: Variant in ["", "", false, "", 0].slice(wz.size() - 7):
						wz.append(leer)
					wz.append(c["zaun"])   # Feld 13 = Ziel des Laserzauns [x, y]
				if str(c.get("ausbau", "")) == "turm" and str(c.get("turm2", "")) != "":
					var w2: Array = waelle[waelle.size() - 1]
					for leer: Variant in ["", "", false, "", 0, []].slice(w2.size() - 7):
						w2.append(leer)
					w2.append(str(c["turm2"]))   # Feld 14 = Stufe-2-Wahl des Formturms
			"fabrik":
				var f := {"x": z.x, "y": z.y, "einheit": c["einheit"], "stufe": c["stufe"]}
				if c.has("faehigkeit"):
					f["faehigkeit"] = c["faehigkeit"]
				if c.has("ziel"):
					f["ziel"] = c["ziel"]
				if c.has("stellungen"):
					f["stellungen"] = c["stellungen"]
				for schluessel: String in ["wahl2", "tuerme", "plus_truppe"]:   # Stufen v2 (30.11.: auch im Phantom); Sonde 7: +1 Truppe
					if c.has(schluessel):
						f[schluessel] = c[schluessel]
				if c.has("partner"):
					f["batterie"] = [c["partner"].x, c["partner"].y]
				fabriken.append(f)
			"generator":
				var gp: Vector2i = c["partner"]
				generatoren.append([z.x, z.y, gp.x, gp.y])
			"batterie":
				var pz: Vector2i = c["partner"]
				var b := {"x": z.x, "y": z.y, "px": pz.x, "py": pz.y, "stufe": int(zellen[pz]["stufe"]) if zellen.has(pz) else 0}
				if schilde.has(z):
					b["schild"] = [schilde[z][0].x, schilde[z][0].y, schilde[z][1].x, schilde[z][1].y]
				if c.has("teil"):
					b["tx"] = c["teil"].x
					b["ty"] = c["teil"].y
				batterien.append(b)
	return {"waelle": waelle, "fabriken": fabriken, "batterien": batterien, "generatoren": generatoren}


## Kurzfassung eines Plans für die Vorschau des Verteidigers: Trupps in Reihenfolge.
static func plan_text(trupps: Array) -> String:
	var teile: PackedStringArray = []
	for t: Dictionary in trupps:
		var anzahl := {}
		var folge: Array = []
		for typ: String in t["typen"]:
			if not anzahl.has(typ):
				folge.append(typ)
			anzahl[typ] = int(anzahl.get(typ, 0)) + 1
		if folge.is_empty():
			continue
		var worte: PackedStringArray = []
		for typ: String in folge:
			worte.append("%d %s" % [anzahl[typ], Sprache.t(str(Werte.GEGNER[typ]["kurz"]))])
		var text := " + ".join(worte)
		if str(t.get("boss", "")) != "":
			text = Sprache.t("BOSS: %s") % Sprache.t(str(Werte.ELITE_AKTE.get(str(t["boss"]), {}).get("boss", "Boss")))
		if t.get("weg", "l") == "w":
			text = Sprache.t("Wurf (%s)") % text
		elif float(t.get("pause", 0.0)) >= 5.0:
			text = "… " + text
		teile.append(text)
	return "  →  ".join(teile)


## Nimmt eine erhaltene Datei in den Pool auf: ein fertiges Phantom (Verteidigung oder Angriff) oder eine Partie,
## aus der ein Verteidigungs-Phantom gemacht wird. Gibt {"ok": bool, "text": Meldung} zurück.
static func importiere(text: String, herkunft: String = "") -> Dictionary:
	var leser := JSON.new()
	var daten: Variant = leser.data if leser.parse(text) == OK else null
	if not (daten is Dictionary) or not (daten as Dictionary).has("runden"):
		return {"ok": false, "text": Sprache.t("Das ist keine Partie- oder Phantom-Datei.")}
	var d: Dictionary = daten
	var art := str(d.get("art", ""))
	if art == "":
		# eine aufgezeichnete Partie: daraus wird ein Verteidigungs-Phantom
		d = aus_partie(d, herkunft.get_file())
		art = "verteidigung"
		if d.is_empty():
			return {"ok": false, "text": Sprache.t("In dieser Partie ist keine Runde abgeschlossen.")}
	if art != "verteidigung" and art != "angriff":
		return {"ok": false, "text": Sprache.t("Unbekannte Art von Phantom: %s") % art}
	if (d["runden"] as Array).is_empty():
		return {"ok": false, "text": Sprache.t("Dieses Phantom hat keine Runden.")}
	if art == "verteidigung" and not (d["runden"][0] as Dictionary).has("stand"):
		return {"ok": false, "text": Sprache.t("Diesem Verteidigungs-Phantom fehlt der Bau je Runde.")}
	# Dateiname aus dem Beginn der Partie: dieselbe Datei zweimal hochgeladen ergibt kein Doppel
	var stempel := str(d.get("begonnen", "")).replace(":", "").replace("-", "").replace("T", "-")
	if stempel == "":
		stempel = Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	var name := "%s-%s.json" % [art, stempel]
	for o: String in ordner(art):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(o))
		var datei := FileAccess.open(o + "/" + name, FileAccess.WRITE)
		if datei != null:
			datei.store_string(JSON.stringify(d, "\t"))
			datei.close()
			return {"ok": true, "art": art, "text": Sprache.t("Aufgenommen: %s von %s, %d Runden. Zu finden unter „Phantom: %s“.") % [Sprache.t("Verteidigung") if art == "verteidigung" else Sprache.t("Angriff"), str(d.get("spieler", "?")), (d["runden"] as Array).size(), Sprache.t("Angriff [3]") if art == "verteidigung" else Sprache.t("Verteidigung [4]")]}
	return {"ok": false, "text": Sprache.t("Die Datei ließ sich nicht speichern.")}
