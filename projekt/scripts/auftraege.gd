class_name Auftraege
extends RefCounted
## Aufträge für Anführer Paul – neu als Pool. Ab Runde AB_RUNDE bekommt er zu jeder Bauphase 1 bis 4
## Aufträge zugleich, halb zufällig gezogen aus vier Stufen: Leicht, Normal, Schwer, Wahnsinn. Alle laufen nebeneinander,
## jeder zahlt für sich. Je höher die Stufe, desto höher die Belohnung – und ab „Schwer“ gibt es auch Sachpreise
## (Gratis-Fabrik, Gratis-Erdwälle, ein Leben).
##
## Maßstab ist das Einkommen der Runde: Die Belohnung ist ein Anteil des Rundenbonus (Werte.wellen_bonus), ebenso die
## Geldziele („gib X aus“). So wachsen Aufträge und Lohn mit den Runden mit:
##   Runde 2: Bonus 110 -> Leicht 30, Normal 55            Runde 10: Bonus 150 -> 40 / 75 / 150 / 300
##   Runde 6: Bonus 130 -> 35 / 65 / 130                   Runde 20: Bonus 200 -> 50 / 100 / 200 / 400
##
## Zwei Arten:  angebot – erfüllt = Belohnung, sonst nichts
##              pflicht – erfüllt = Belohnung, verfehlt = Strafe (Leben oder ein Teil des Budgets); höchstens eine je Runde
## Geprüft wird je Bedingung beim Start der Welle oder am Rundenende (ENDE_ZAEHLER). Gezählt wird in main.gd über zaehle():
## "bau:<typ>", "abriss:<typ>" (typ wie main.BAU_NAMEN, ein Turm zählt als "turm"), "upgrade", "ausgaben".
##
## Felder eines Auftrags: id, name, stufe (0–3), text (mit {0}, {1} für die Ziele), bed = [[zaehler, ziel, "min"|"max"]],
## optional art ("pflicht"), lohn (Faktor auf die Stufen-Belohnung), sach ({"fabrik": n, "waelle": n, "stellungen": n,
## "leben": n}), strafe_leben, strafe_anteil, ab (Runde), braucht (siehe _moeglich), gruppe (nie zwei aus einer Gruppe).
## Ein Ziel ist eine Zahl, {"bonus": f} (f × Rundenbonus, auf 25 gerundet) oder {"basis": n, "je": r} (n + 1 je r Runden).

const AB_RUNDE := 2
const LEBEN_MIN := 1   # eine Strafe nimmt nie das letzte Leben
const ENDE_ZAEHLER := ["leben_verloren", "cp_feind", "cp_verloren"]   # dazu alles mit "kills:" (siehe _am_ende)
## Geprüft Werte.PAUL_AUFTRAG_FRIST Sekunden nach dem Wellenstart (Truppen laufen erst in ihre Stellungen).
const FRIST_ZAEHLER := ["besetzt"]

## Stufen: Anteil des Rundenbonus als Belohnung, ab welcher Runde, Gewicht beim Ziehen (wächst ab `mehr_ab` auf `mehr`).
const STUFEN: Array[Dictionary] = [
	{"name": "Leicht", "faktor": 0.25, "ab": 2, "gewicht": 4, "farbe": "9be37b"},
	{"name": "Normal", "faktor": 0.5, "ab": 3, "gewicht": 3, "farbe": "7fe0ff"},
	{"name": "Schwer", "faktor": 1.0, "ab": 6, "gewicht": 2, "mehr_ab": 12, "mehr": 3, "farbe": "ffd34d"},
	{"name": "Wahnsinn", "faktor": 2.0, "ab": 10, "gewicht": 1, "mehr_ab": 15, "mehr": 2, "farbe": "ff8a7a"},
]
## Wie viele Aufträge je Runde: [ab Runde, Gewichte für 1, 2, 3, 4 Aufträge]
const ANZAHL := [[2, [3, 2, 0, 0]], [4, [2, 3, 2, 0]], [6, [1, 3, 3, 1]], [10, [1, 2, 3, 2]]]

const LISTE: Array[Dictionary] = [
	# ---------------- Leicht: nebenbei zu schaffen
	{"id": "mauerbau", "name": "Mauerbau", "stufe": 0, "text": "Bau {0} Erdwälle.", "bed": [["bau:wall", {"basis": 4, "je": 5}, "min"]]},
	{"id": "postenbau", "name": "Wachdienst", "stufe": 0, "text": "Bau 2 Stellungen.", "bed": [["bau:stellung", 2, "min"]]},
	{"id": "kleiner_einkauf", "name": "Kleiner Einkauf", "stufe": 0, "text": "Gib mindestens ein Viertel deines Budgets aus.", "bed": [["ausgaben_anteil", 0.25, "min"]], "gruppe": "geld"},   # vorher fester Betrag („meh“)
	{"id": "modernisierung", "name": "Modernisierung", "stufe": 0, "text": "Werte eine Fabrik oder einen Turm auf.", "bed": [["upgrade", 1, "min"]], "ab": 3},
	{"id": "notgroschen", "name": "Notgroschen", "stufe": 0, "text": "Starte die Welle mit mindestens {0} Budget (vier Fünftel von jetzt).", "bed": [["budget", {"budget_anteil": 0.8}, "min"]], "gruppe": "geld"},   # vorher fester Betrag – mit 450 in Runde 3 geschenkt
	{"id": "saubere_arbeit", "name": "Saubere Arbeit", "stufe": 0, "text": "Verlier in dieser Runde kein Leben.", "bed": [["leben_verloren", 0, "max"]], "gruppe": "leben"},   # jetzt Leicht
	# ---------------- Normal: kostet eine Entscheidung
	{"id": "gruenderzeit", "name": "Gründerzeit", "stufe": 1, "text": "Bau eine neue Fabrik.", "bed": [["bau:fabrik", 1, "min"]]},
	{"id": "turmfieber", "name": "Turmfieber", "stufe": 1, "text": "Bau einen neuen Turm.", "bed": [["bau:turm", 1, "min"]]},
	{"id": "panzerpflicht", "name": "Gut gepanzert", "stufe": 1, "text": "Panzere {0} Erdwälle.", "bed": [["bau:panzer", {"basis": 2, "je": 6}, "min"]]},
	{"id": "grosseinkauf", "name": "Großeinkauf", "stufe": 1, "text": "Gib mindestens {0} aus.", "bed": [["ausgaben", {"bonus": 2.0}, "min"]], "gruppe": "geld"},
	{"id": "abrissbirne", "name": "Abrissbirne", "stufe": 1, "art": "pflicht", "text": "Reiß {0} Erdwälle ab – sonst 1 Leben weg.", "bed": [["abriss:wall", {"basis": 4, "je": 8}, "min"]], "strafe_leben": 1, "braucht": "waelle", "gruppe": "abriss"},
	{"id": "sparverbot", "name": "Sparverbot", "stufe": 1, "art": "pflicht", "text": "Starte die Welle mit höchstens {0} Budget – sonst ein Viertel weg.", "bed": [["budget", {"bonus": 0.75}, "max"]], "strafe_anteil": 0.25, "braucht": "geld", "gruppe": "geld"},
	# ---------------- Schwer: verlangt Umbau oder eine starke Runde; Lohn = ein ganzer Rundenbonus oder ein Sachpreis
	{"id": "umzug", "name": "Umzug", "stufe": 2, "text": "Reiß eine Fabrik ab und bau eine neue.", "bed": [["abriss:fabrik", 1, "min"], ["bau:fabrik", 1, "min"]], "braucht": "fabrik", "gruppe": "abriss"},
	{"id": "aufruestung", "name": "Aufrüstung", "stufe": 2, "text": "Kauf {0} Ausbaustufen in einer Bauphase.", "bed": [["upgrade", 3, "min"]]},
	{"id": "grundbesitz", "name": "Grundbesitz", "stufe": 2, "text": "Am Rundenende gehören dir beide Checkpoints und du hast kein Leben verloren.", "bed": [["cp_feind", 0, "max"], ["leben_verloren", 0, "max"]], "lohn": 0.5, "sach": {"fabrik": 1}, "gruppe": "leben"},
	{"id": "turmbau", "name": "Turmbau zu Paul", "stufe": 2, "text": "Bau 2 neue Türme.", "bed": [["bau:turm", 2, "min"]], "lohn": 0.75, "sach": {"waelle": 6}},
	{"id": "nullrunde", "name": "Nullrunde", "stufe": 2, "text": "Gib in dieser Bauphase nichts aus und verlier kein Leben.", "bed": [["ausgaben", 0, "max"], ["leben_verloren", 0, "max"]], "gruppe": "geld"},
	{"id": "steuerpruefung", "name": "Steuerprüfung", "stufe": 2, "art": "pflicht", "text": "Gib mindestens die Hälfte deines Budgets aus – sonst ein Drittel weg.", "bed": [["ausgaben_anteil", 0.5, "min"]], "strafe_anteil": 0.33, "braucht": "geld", "gruppe": "geld"},
	{"id": "turmtausch", "name": "Turmtausch", "stufe": 2, "art": "pflicht", "text": "Reiß einen Turm ab und bau einen neuen – sonst 1 Leben weg.", "bed": [["turmtausch", 1, "min"]], "strafe_leben": 1, "braucht": "turm", "gruppe": "abriss"},
	{"id": "fabrikschliessung", "name": "Werksschließung", "stufe": 2, "art": "pflicht", "text": "Reiß eine Fabrik ab – sonst 2 Leben weg.", "bed": [["abriss:fabrik", 1, "min"]], "strafe_leben": 2, "braucht": "zwei_fabriken", "lohn": 0.5, "sach": {"fabrik": 1}, "gruppe": "abriss"},
	# ---------------- Wahnsinn: kaum möglich oder sehr aufwendig; Lohn = zwei Rundenboni plus Sachpreis
	{"id": "kaufrausch", "name": "Kaufrausch", "stufe": 3, "text": "Gib in einer Bauphase mindestens {0} aus.", "bed": [["ausgaben", {"bonus": 5.0}, "min"]], "lohn": 0.5, "sach": {"leben": 1}, "gruppe": "geld"},
	{"id": "eiserne_reserve", "name": "Eiserne Reserve", "stufe": 3, "text": "Starte die Welle mit mindestens {0} Budget und verlier kein Leben.", "bed": [["budget", {"bonus": 6.0}, "min"], ["leben_verloren", 0, "max"]], "gruppe": "geld"},
	{"id": "grossbaustelle", "name": "Mammutprojekt", "stufe": 3, "text": "Bau {0} Erdwälle, {1} Stellungen und 2 Türme in einer Bauphase.", "bed": [["bau:wall", {"basis": 14, "je": 2}, "min"], ["bau:stellung", 4, "min"], ["bau:turm", 2, "min"]], "sach": {"fabrik": 1}},
	{"id": "kahlschlag", "name": "Kahlschlag", "stufe": 3, "text": "Reiß {0} Fabriken und {1} Erdwälle ab und verlier trotzdem kein Leben.", "bed": [["abriss:fabrik", 2, "min"], ["abriss:wall", 10, "min"], ["leben_verloren", 0, "max"]], "sach": {"fabrik": 2, "waelle": 10}, "braucht": "drei_fabriken", "gruppe": "abriss"},
	# ---------------- 9.12. (Paul, Generator v2): Kampf und Taktik; geprüft am Rundenende bzw. beim Wellenstart.
	# „{typ}“ = eine Truppenart, die gerade eine Fabrik baut (beim Ziehen gewählt, steht im laufenden Auftrag).
	# Späte Umbau-Aufträge (ab Runde 15, Ziele wachsen mit der Runde)
	{"id": "abrisskommando", "name": "Abrisskommando", "stufe": 2, "kategorie": "umbau", "text": "Reiß {0} Erdwälle ab.", "bed": [["abriss:wall", {"basis": 5, "je": 1}, "min"]], "braucht": "waelle_20", "gruppe": "abriss", "ab": 15, "lohn": 1.25},
	{"id": "werksabriss", "name": "Werksabriss", "stufe": 3, "kategorie": "umbau", "text": "Reiß eine Fabrik ab, die mindestens auf Stufe 3 steht (Stufe wie oben im Fabrikmenü).", "bed": [["abriss:fabrik3", 1, "min"]], "braucht": "fabrik3", "gruppe": "abriss", "ab": 15},
	{"id": "rueckbau", "name": "Rückbau", "stufe": 2, "kategorie": "umbau", "text": "Reiß {0} Stellungen ab.", "bed": [["abriss:stellung", {"basis": 0, "je": 4}, "min"]], "braucht": "stellungen_3", "gruppe": "abriss", "ab": 15},
	{"id": "neuordnung", "name": "Neuordnung", "stufe": 1, "kategorie": "umbau", "text": "Reiß {0} alte Erdwälle ab und bau {1} neue.", "bed": [["abriss:wall", {"basis": 4, "je": 6}, "min"], ["bau:wall", {"basis": 4, "je": 6}, "min"]], "braucht": "waelle", "gruppe": "abriss", "ab": 3},   # ersetzt „Platz schaffen“ (zu leicht, Gratis-Wälle decken es ab)
	{"id": "umleitung", "name": "Umleitung", "stufe": 0, "kategorie": "taktik", "text": "Starte die Welle mit einem Gegnerweg von mindestens {0} Feldern.", "bed": [["weg", {"weg_plus": 4}, "min"]], "gruppe": "weg", "ab": 3},
	{"id": "turmschuetzen", "name": "Feuerschutz", "stufe": 0, "kategorie": "kampf", "text": "Deine Türme besiegen {0} Gegner.", "bed": [["kills:turm", {"basis": 4, "je": 2}, "min"]], "braucht": "turm", "ab": 3},
	{"id": "truppenlob", "name": "Mitarbeiter des Monats", "stufe": 1, "kategorie": "kampf", "text": "Deine {typ} besiegen {0} Gegner.", "bed": [["kills:{typ}", {"basis": 5, "je": 2}, "min"]], "braucht": "truppen", "nur_koffer": true, "ab": 3},
	{"id": "besatzung", "name": "Volle Besatzung", "stufe": 1, "kategorie": "taktik", "text": "{frist} s nach dem Wellenstart sind {0} Stellungen besetzt.", "bed": [["besetzt", {"besetzt_plus": 2}, "min"]], "braucht": "fabrik", "ab": 4},
	{"id": "standhaft", "name": "Standhaft", "stufe": 1, "kategorie": "taktik", "text": "Kein Checkpoint fällt in dieser Runde.", "bed": [["cp_verloren", 0, "max"]], "gruppe": "leben", "ab": 5},
	{"id": "doppelschlag", "name": "Doppelschlag", "stufe": 2, "kategorie": "kampf", "text": "Truppen und Türme besiegen je mindestens {0} Gegner.", "bed": [["kills:truppen", {"basis": 6, "je": 2}, "min"], ["kills:turm", {"basis": 6, "je": 2}, "min"]], "braucht": "turm_und_truppen", "ab": 6},
	{"id": "irrgarten", "name": "Irrgarten", "stufe": 2, "kategorie": "taktik", "text": "Starte die Welle mit einem Gegnerweg von mindestens {0} Feldern.", "bed": [["weg", {"weg_plus": 12}, "min"]], "sach": {"waelle": 6}, "lohn": 0.75, "gruppe": "weg", "ab": 6},
	{"id": "truppensturm", "name": "Truppensturm", "stufe": 3, "kategorie": "kampf", "text": "Deine Truppen besiegen {0} Gegner, und kein Checkpoint fällt.", "bed": [["kills:truppen", {"basis": 20, "je": 1}, "min"], ["cp_verloren", 0, "max"]], "sach": {"stellungen": 2}, "braucht": "fabrik", "gruppe": "leben", "ab": 10},
	# ---------------- 9.12. (Paul: „konkrete Aufstellungen, gern weird und lustig“): Formationen, geprüft beim Wellenstart.
	# Erdwall-Muster gelten überall auf der Karte (auch mit Stellung/Turm darauf); Fabrikstufen wie im Fabrikmenü (1–4).
	{"id": "schraeglage", "name": "Schräglage", "stufe": 0, "kategorie": "bau", "text": "Bau 5 Erdwälle in einer schrägen Linie (Ecke an Ecke).", "bed": [["form:schraeg", 1, "min"]], "ab": 3},
	{"id": "turmzwillinge", "name": "Turmzwillinge", "stufe": 1, "kategorie": "bau", "text": "Stell zwei Türme direkt nebeneinander.", "bed": [["form:zwilling", 1, "min"]], "ab": 4},
	{"id": "kuschelecke", "name": "Kuschelecke", "stufe": 1, "kategorie": "bau", "text": "Umschließ eine Fabrik ganz mit Erdwällen (alle 8 Felder drumherum).", "bed": [["form:ring", 1, "min"]], "braucht": "fabrik", "ab": 4},
	{"id": "monokultur", "name": "Monokultur", "stufe": 1, "kategorie": "bau", "text": "Mindestens 3 Fabriken – und alle bauen dieselbe Truppenart.", "bed": [["form:monokultur", 1, "min"]], "braucht": "zwei_fabriken", "ab": 5},
	{"id": "karriereleiter", "name": "Karriereleiter", "stufe": 2, "kategorie": "bau", "text": "Habe je mindestens eine Fabrik auf Stufe 1, 2 und 3 (Stufe wie oben im Fabrikmenü, Truppenart egal).", "bed": [["form:treppe", 1, "min"]], "braucht": "zwei_fabriken", "ab": 6},
	{"id": "gleichschritt", "name": "Gleichschritt", "stufe": 2, "kategorie": "bau", "text": "Mindestens 3 Fabriken, alle auf derselben Stufe, und die ist mindestens Stufe 2 (Stufe wie oben im Fabrikmenü, Truppenart egal).", "bed": [["form:gleich", 1, "min"]], "braucht": "zwei_fabriken", "ab": 6},
	{"id": "unterschrift", "name": "Unterschrift", "stufe": 2, "kategorie": "bau", "text": "Schreib ein großes P aus Erdwällen (3 breit, 5 hoch: oben ein Kasten, links der Strich).", "bed": [["form:P", 1, "min"]], "sach": {"waelle": 6}, "lohn": 0.75, "ab": 5},
	{"id": "firmenlogo", "name": "Firmenlogo", "stufe": 3, "kategorie": "bau", "text": "Schreib PAUL aus Erdwällen – vier Buchstaben, je 3 breit und 5 hoch, eine Lücke dazwischen.", "bed": [["form:PAUL", 1, "min"]], "sach": {"fabrik": 1, "waelle": 10}, "ab": 10},
	{"id": "mit_leeren_haenden", "name": "Mit leeren Händen", "stufe": 3, "text": "Starte die Welle mit höchstens 25 Budget, halte beide Checkpoints und verlier kein Leben.", "bed": [["budget", 25, "max"], ["cp_feind", 0, "max"], ["leben_verloren", 0, "max"]], "sach": {"leben": 1}, "braucht": "geld", "gruppe": "geld"},
]


## Auftragsstränge – Kapitel nacheinander, je Kapitel die erste machbare Karte; erfüllt = das nächste
## Kapitel liegt im nächsten Koffer sicher dabei (ohne Wahl), verfehlt = der Strang reißt ab. Das Finale zahlt extra.
const STRAENGE := {
	"bauimperium": {"name": "Bauimperium", "kapitel": [["gruenderzeit", "mauerbau"], ["turmbau", "turmfieber"], ["grossbaustelle", "aufruestung"]],
		"finale": {"sach": {"fabrik": 1}, "marken": 4}},
	"abriss": {"name": "Abrissunternehmen", "kapitel": [["neuordnung", "mauerbau"], ["umzug", "aufruestung"], ["kahlschlag", "irrgarten"]],
		"finale": {"sach": {"waelle": 12}, "marken": 4}},
	"krieg": {"name": "Kriegsgewinnler", "kapitel": [["truppenlob", "turmschuetzen"], ["doppelschlag", "standhaft"], ["truppensturm", "eiserne_reserve"]],
		"finale": {"sach": {"leben": 1}, "marken": 4}},
}


## Kategorien (Holo-Schirm im Koffer: Symbol und Name). Vorläufig aus der Bedingung abgeleitet.
## "kurz" steht auf der Akte neben dem Seltenheits-Stempel.
const KATEGORIEN := {"bau": {"name": "Bauauftrag", "kurz": "Bau", "symbol": "wall"}, "umbau": {"name": "Umbauauftrag", "kurz": "Umbau", "symbol": "tor"},
	"kampf": {"name": "Kampfauftrag", "kurz": "Kampf", "symbol": "turm"}, "taktik": {"name": "Taktikauftrag", "kurz": "Taktik", "symbol": "stellung"},
	"wirtschaft": {"name": "Wirtschaftsauftrag", "kurz": "Wirtschaft", "symbol": "muenze"}}


static func kategorie(a: Dictionary) -> String:
	if a.has("kategorie"):
		return str(a["kategorie"])
	var b0 := str((a["bed"] as Array)[0][0])
	if b0.begins_with("abriss") or b0 == "turmtausch":
		return "umbau"
	if b0.begins_with("bau:") or b0 == "upgrade":
		return "bau"
	if b0 in ["leben_verloren", "cp_feind", "cp_verloren", "weg", "besetzt"]:
		return "taktik"
	if b0.begins_with("kills:"):
		return "kampf"
	return "wirtschaft"


static func eintrag(id: String) -> Dictionary:
	for a: Dictionary in LISTE:
		if str(a["id"]) == id:
			return a
	return {}


static func _runde5(v: float) -> int:
	return maxi(5, roundi(v / 5.0) * 5)


## Belohnung in Budget für einen Auftrag in Runde `welle`.
static func lohn(a: Dictionary, welle: int) -> int:
	var spaet := 1.0 + float(Werte.PAUL_SPAET[1]) * maxi(0, welle - int(Werte.PAUL_SPAET[0]) + 1)
	return _runde5(float(STUFEN[int(a["stufe"])]["faktor"]) * float(a.get("lohn", 1.0)) * Werte.wellen_bonus(welle) * spaet)


## Ein Ziel in eine Zahl für Runde `welle` auflösen.
static func _ziel(z: Variant, welle: int, spiel: Node = null) -> float:
	if z is Dictionary:
		if (z as Dictionary).has("weg_plus"):   # vom heutigen Gegnerweg aus
			return float(int((spiel.weg_info as Array)[0]) if spiel != null else 30) + float(z["weg_plus"])
		if (z as Dictionary).has("budget_anteil"):   # vom heutigen Budget aus
			return maxf(25.0, roundf(float(spiel.budget if spiel != null else 500) * float(z["budget_anteil"]) / 5.0) * 5.0)
		if (z as Dictionary).has("besetzt_plus"):
			return float(besetzt(spiel) if spiel != null else 0) + float(z["besetzt_plus"])
		if (z as Dictionary).has("bonus"):
			return maxf(25.0, roundf(float(z["bonus"]) * Werte.wellen_bonus(welle) / 25.0) * 25.0)
		var steil := floorf(float(maxi(0, welle - int(Werte.PAUL_SPAET[0]) + 1)) / float(z["je"]))   # ab Runde 15 doppelt so schnell
		return float(z["basis"]) + floorf(float(welle) / float(z["je"])) + steil
	return float(z)


static func _gewichtet(gewichte: Array) -> int:
	var summe := 0.0
	for g: Variant in gewichte:
		summe += float(g)
	var r := Zufall.f() * summe
	for i in gewichte.size():
		r -= float(gewichte[i])
		if r < 0.0:
			return i
	return gewichte.size() - 1


## Neue Bauphase: 1–4 Aufträge ziehen (nur Paul, nicht in Sandbox/Phantom). {} = keine.
static func neuer(spiel: Node) -> Dictionary:
	if not Werte.auftraege_an() or spiel.sandbox or spiel.phantom_modus != "" or int(spiel.welle) < AB_RUNDE:
		return {}
	var welle := int(spiel.welle)
	var vorher: PackedStringArray = str(spiel.get("auftrag_letzter")).split(",", false)
	var anzahl_gewichte: Array = ANZAHL[0][1]
	for e: Array in ANZAHL:
		if welle >= int(e[0]):
			anzahl_gewichte = e[1]
	var anzahl := _gewichtet(anzahl_gewichte) + 1
	var liste: Array = []
	var gruppen: Array = []
	var hat_pflicht := false
	var hat_wahnsinn := false
	for i in anzahl:
		# Stufe ziehen: der erste Auftrag ist immer leicht oder normal, damit jede Runde etwas Machbares dabei ist
		var gewichte: Array = []
		for s in STUFEN.size():
			var st: Dictionary = STUFEN[s]
			var g := 0.0
			if welle >= int(st["ab"]) and not (i == 0 and s >= 2) and not (s == 3 and hat_wahnsinn):
				g = float(st["mehr"]) if st.has("mehr_ab") and welle >= int(st["mehr_ab"]) else float(st["gewicht"])
			gewichte.append(g)
		var stufe := _gewichtet(gewichte)
		var moeglich: Array[Dictionary] = []
		for a: Dictionary in LISTE:
			if int(a["stufe"]) != stufe or vorher.has(str(a["id"])) or welle < int(a.get("ab", 0)) or a.has("kategorie"):
				continue
			if a.has("gruppe") and gruppen.has(str(a["gruppe"])):
				continue
			if str(a.get("art", "angebot")) == "pflicht" and (hat_pflicht or i == 0):
				continue
			if liste.any(func(l: Dictionary) -> bool: return str(l["id"]) == str(a["id"])):
				continue
			if not _moeglich(spiel, str(a.get("braucht", ""))):
				continue
			moeglich.append(a)
		if moeglich.is_empty():
			continue
		var a: Dictionary = Zufall.waehle(moeglich)
		var ziele: Array = []
		for b: Array in a["bed"]:
			ziele.append(_ziel(b[1], welle))
		liste.append({"id": a["id"], "ziele": ziele, "budget": lohn(a, welle), "welle_ok": false, "fertig": ""})
		if a.has("gruppe"):
			gruppen.append(str(a["gruppe"]))
		hat_pflicht = hat_pflicht or str(a.get("art", "")) == "pflicht"
		hat_wahnsinn = hat_wahnsinn or stufe == 3
	if liste.is_empty():
		return {}
	liste.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(eintrag(str(x["id"]))["stufe"]) < int(eintrag(str(y["id"]))["stufe"]))
	return {"liste": liste, "budget_start": int(spiel.budget), "leben_start": int(spiel.leben), "zaehler": {"durch": 0}, "runde": welle}


## leeres Auftragspaket der Bauphase – die Karten wählt Paul in der Koffer-Tafel (paul.gd).
static func paket(spiel: Node) -> Dictionary:
	if not Werte.auftraege_an() or spiel.sandbox or spiel.phantom_modus != "" or int(spiel.welle) < AB_RUNDE:
		return {}
	return {"liste": [], "budget_start": int(spiel.budget), "leben_start": int(spiel.leben), "zaehler": {"durch": 0}, "runde": int(spiel.welle),
		"bestand": bestand(spiel)}


## Bauen und Abreißen zählen netto gegen den Stand zu Beginn der Bauphase – was in derselben
## Bauphase gebaut und wieder abgerissen wird (100 % zurück), zählt nicht; verbindlich ist der Stand beim Wellenstart.
## Bestand: "x,y" -> {Gruppe ("wall", "turm", "fabrik", "stellung", "panzer" …): Kennung (Turm mit Art), "stufe": Ausbau}.
static func bestand(spiel: Node) -> Dictionary:
	var k: Karte = spiel.karte
	var namen: Dictionary = (spiel.get_script() as GDScript).get_script_constant_map().get("BAU_NAMEN", {})
	var aus := {}
	for z: Vector2i in k.feld:
		if k.haupt(z) != z:
			continue
		var inhalt: int = k.inhalt(z)
		if inhalt == Karte.FREI:
			continue
		var e := {}
		if not k.fest.has(z):   # vorgebaute Erdwälle zählen nicht, ihre Ausbauten schon
			e[str(namen.get(inhalt, "x"))] = str(namen.get(inhalt, "x"))
		var ausbau: int = k.ausbau.get(z, Karte.FREI)
		if ausbau == Karte.TURM:
			e["turm"] = "turm:" + str(k.turm_art.get(z, ""))
		elif ausbau != Karte.FREI:
			e[str(namen.get(ausbau, "x"))] = str(namen.get(ausbau, "x"))
		if k.panzer.has(z):
			e["panzer"] = "panzer"
		var stufe := maxi(0, int(k.turm_stufe.get(z, 1)) - 1) + int(k.mg_stufe.get(z, 0)) + int(k.fabrik_stufe.get(z, 0))
		if k.pp_neben.has(z):
			stufe += int(k.pp_neben[z].get("stufe", 0))
		if k.turm_stufe4.has(z):
			stufe += 1
		if k.paar.has(z) and spiel.fabriken.has(z):
			stufe += int(spiel.batterie_neben_stufe(z))   # Nebenpfad der Batterie
		e["stufe"] = stufe
		aus["%d,%d" % [z.x, z.y]] = e
	return aus


## Netto-Zähler gegen den Bestand zu Bauphasenbeginn: "bau:<g>", "abriss:<g>", "upgrade".
static func _netto_zaehler(spiel: Node, auftrag: Dictionary) -> Dictionary:
	var vorher: Dictionary = auftrag.get("bestand", {})
	var jetzt := bestand(spiel)
	var n := {}
	for key: String in jetzt:
		var e: Dictionary = jetzt[key]
		var alt: Dictionary = vorher.get(key, {})
		for g: String in e:
			if g == "stufe":
				continue
			if str(alt.get(g, "")) != str(e[g]):
				n["bau:" + g] = int(n.get("bau:" + g, 0)) + 1
		var gleich := not alt.is_empty() and e.keys().all(func(g: String) -> bool: return g == "stufe" or str(alt.get(g, "")) == str(e[g]))
		var basis := int(alt.get("stufe", 0)) if gleich else 0
		n["upgrade"] = int(n.get("upgrade", 0)) + maxi(0, int(e["stufe"]) - basis)
	for key: String in vorher:
		var alt: Dictionary = vorher[key]
		var e: Dictionary = jetzt.get(key, {})
		for g: String in alt:
			if g != "stufe" and str(e.get(g, "")) != str(alt[g]):
				n["abriss:" + g] = int(n.get("abriss:" + g, 0)) + 1
				if g == "fabrik" and int(alt.get("stufe", 0)) >= 3:
					n["abriss:fabrik3"] = int(n.get("abriss:fabrik3", 0)) + 1
	var paul: Node = spiel.get("paul")
	if paul != null and int(paul.perks.get("abrissprofi", 0)) >= 3:   # Abrissprofi III: jeder Abriss zählt doppelt
		for k: String in n.keys():
			if k.begins_with("abriss:"):
				n[k] = int(n[k]) * 2
	return n


## `n` Karten zur Wahl (Format wie ein laufender Auftrag), in fünf
## Schritten: 1. machbar (braucht, ab Runde, Truppenart vorhanden), 2. Schwierigkeit (Runde und Reichtum, `glueck` vom
## Perk schiebt nach oben – Werte.PAUL_REICH), 3. Spielstand (Kategorien, die gerade passen, wiegen mehr: _kat_gewichte),
## 4. Kombination (je Kategorie höchstens eine Karte – erst wenn keine Kategorie mehr frei ist, eine doppelt –, höchstens ein „Deal mit Haken“, nie zwei aus einer Gruppe, nie eine
## aus `ohne`), 5. Angebot (bei drei und mehr Karten mindestens eine leichte oder normale ohne Haken).
static func angebot(spiel: Node, n: int, ohne: Array, glueck: float = 0.0, nur_stufe: int = -1) -> Array:
	var welle := int(spiel.welle)
	var budget := int(spiel.budget)
	var plus_schwer := glueck
	var plus_wahn := glueck * 0.5
	for r: Array in Werte.PAUL_REICH:
		if budget >= int(r[0]):
			plus_schwer = float(r[1]) + glueck
			plus_wahn = float(r[2]) + glueck * 0.5
	var kat_gewicht := _kat_gewichte(spiel)
	var liste: Array = []
	var gruppen: Array = []
	var kategorien: Array = []
	var hat_pflicht := false
	for i in n:
		var gewichte: Array = []
		for st_i in STUFEN.size():
			var st: Dictionary = STUFEN[st_i]
			var g := 0.0
			var frei := welle >= int(st["ab"]) or (st_i == 2 and plus_schwer >= 2.0 and welle >= 3) or (st_i == 3 and plus_wahn >= 1.5 and welle >= 5)
			if frei:
				g = float(st["mehr"]) if st.has("mehr_ab") and welle >= int(st["mehr_ab"]) else float(st["gewicht"])
				g += plus_schwer if st_i == 2 else (plus_wahn if st_i == 3 else 0.0)
			gewichte.append(g)
		var stufe := _gewichtet(gewichte) if nur_stufe < 0 else nur_stufe   # Steuertrick III wählt die Seltenheit
		var moeglich := _kandidaten(spiel, stufe, ohne, liste, gruppen, kategorien, hat_pflicht)
		if moeglich.is_empty():   # Stufe leer: eine Stufe leichter, zuletzt irgendeine leichte
			for st2 in range(stufe - 1, -1, -1):
				moeglich = _kandidaten(spiel, st2, ohne, liste, gruppen, kategorien, hat_pflicht)
				if not moeglich.is_empty():
					break
		if moeglich.is_empty():
			moeglich = _kandidaten(spiel, 0, ohne, liste, gruppen, [], hat_pflicht)
		if moeglich.is_empty():
			continue
		var g_liste: Array = []
		for a: Dictionary in moeglich:
			g_liste.append(float(kat_gewicht.get(kategorie(a), 1.0)))
		var a: Dictionary = moeglich[_gewichtet(g_liste)]
		liste.append(lauf_neu(spiel, a))
		if a.has("gruppe"):
			gruppen.append(str(a["gruppe"]))
		kategorien.append(kategorie(a))
		hat_pflicht = hat_pflicht or str(a.get("art", "")) == "pflicht"
	# 5. mindestens eine leichte oder normale Karte ohne Haken
	if nur_stufe < 0 and liste.size() >= 3 and not liste.any(func(l: Dictionary) -> bool:
			var e := eintrag(str(l["id"]))
			return int(e["stufe"]) <= 1 and str(e.get("art", "")) != "pflicht"):
		var rest := liste.slice(0, liste.size() - 1)
		var rest_kat: Array = rest.map(func(l: Dictionary) -> String: return kategorie(eintrag(str(l["id"]))))
		var ersatz := _kandidaten(spiel, 0, ohne, rest, [], rest_kat, true)
		if ersatz.is_empty():
			ersatz = _kandidaten(spiel, 0, ohne, rest, [], [], true)
		if not ersatz.is_empty():
			liste[liste.size() - 1] = lauf_neu(spiel, Zufall.waehle(ersatz))
	return liste


## Laufender Auftrag für Kapitel `k` von Strang `id` (erste machbare Karte des Kapitels), sonst {}.
static func strang_karte(spiel: Node, id: String, k: int) -> Dictionary:
	var st: Dictionary = STRAENGE.get(id, {})
	if st.is_empty() or k >= (st["kapitel"] as Array).size():
		return {}
	for kid: String in st["kapitel"][k]:
		var a := eintrag(kid)
		if a.is_empty() or int(spiel.welle) < int(a.get("ab", 0)) or not _moeglich(spiel, str(a.get("braucht", ""))):
			continue
		var lauf := lauf_neu(spiel, a)
		lauf["strang"] = id
		lauf["kapitel"] = k
		return lauf
	return {}


## Karten einer Stufe, die jetzt gehen und zum bisherigen Angebot passen.
static func _kandidaten(spiel: Node, stufe: int, ohne: Array, liste: Array, gruppen: Array, kategorien: Array, hat_pflicht: bool) -> Array[Dictionary]:
	var welle := int(spiel.welle)
	var aus: Array[Dictionary] = []
	for a: Dictionary in LISTE:
		if int(a["stufe"]) != stufe or ohne.has(str(a["id"])) or welle < int(a.get("ab", 0)):
			continue
		if a.has("gruppe") and gruppen.has(str(a["gruppe"])):
			continue
		if kategorien.has(kategorie(a)):
			continue
		if str(a.get("art", "angebot")) == "pflicht" and hat_pflicht:
			continue
		if liste.any(func(l: Dictionary) -> bool: return str(l["id"]) == str(a["id"])):
			continue
		if not _moeglich(spiel, str(a.get("braucht", ""))):
			continue
		aus.append(a)
	return aus


## 3. Spielstand: Gewicht je Kategorie – was gerade passt, kommt öfter.
static func _kat_gewichte(spiel: Node) -> Dictionary:
	var g := {"bau": 1.0, "umbau": 1.0, "kampf": 1.0, "taktik": 1.0, "wirtschaft": 1.0}
	var welle := int(spiel.welle)
	if int(spiel._normale_fabriken()) < 2:
		g["bau"] += 0.6   # wenig gebaut: Aufbau-Aufträge
	var waelle := 0
	for z: Vector2i in spiel.karte.feld:
		if spiel.karte.feld[z] == Karte.WALL:
			waelle += 1
	if waelle >= 20:
		g["umbau"] += 0.6   # viel Masse auf dem Feld: umbauen lohnt
	if (spiel.karte.cp_feind as Array).has(true):
		g["taktik"] += 0.8   # Checkpoint verloren: zurück in die Linie
	if welle >= 6:
		g["kampf"] += 0.4
	if int(spiel.budget) >= 500:
		g["wirtschaft"] += 0.6
	return g


## Laufender Auftrag zu Karte `a` (Ziele aufgelöst, bei „{typ}“ eine vorhandene Truppenart).
static func lauf_neu(spiel: Node, a: Dictionary) -> Dictionary:
	var welle := int(spiel.welle)
	var ziele: Array = []
	for b: Array in a["bed"]:
		ziele.append(_ziel(b[1], welle, spiel))
	var lauf := {"id": a["id"], "ziele": ziele, "budget": lohn(a, welle), "welle_ok": false, "fertig": ""}
	if str(a.get("text", "")).contains("{typ}"):
		var typen := truppen_typen(spiel)
		lauf["typ"] = Zufall.waehle(typen) if not typen.is_empty() else "technogunner"
	return lauf


static func _moeglich(spiel: Node, braucht: String) -> bool:
	match braucht:
		"fabrik":
			return int(spiel._normale_fabriken()) >= 1
		"zwei_fabriken":
			return int(spiel._normale_fabriken()) >= 2
		"drei_fabriken":
			return int(spiel._normale_fabriken()) >= 3
		"turm":
			return not (spiel.karte.turm_art as Dictionary).is_empty()
		"waelle":
			var n := 0
			for z: Vector2i in spiel.karte.feld:
				if spiel.karte.feld[z] == Karte.WALL and not spiel.karte.fest.has(z) and not spiel.karte.ausbau.has(z):
					n += 1
			return n >= 8
		"geld":
			return int(spiel.budget) >= 200
		"truppen":
			return not truppen_typen(spiel).is_empty()
		"waelle_20", "stellungen_3":
			var art := Karte.WALL if braucht == "waelle_20" else Karte.STELLUNG
			var n := 0
			for z: Vector2i in spiel.karte.feld:
				if spiel.karte.inhalt(z) == art or spiel.karte.ausbau.get(z, Karte.FREI) == art:
					if art != Karte.WALL or not spiel.karte.fest.has(z):
						n += 1
			return n >= (20 if braucht == "waelle_20" else 3)
		"fabrik3":
			for z: Vector2i in spiel.fabriken:
				if int(spiel.fabriken[z].get("stufe", 0)) >= 3:
					return true
			return false
		"turm_und_truppen":
			return not (spiel.karte.turm_art as Dictionary).is_empty() and not truppen_typen(spiel).is_empty()
	return true


## Truppenarten, die gerade eine Fabrik baut.
static func truppen_typen(spiel: Node) -> Array:
	var aus: Array = []
	for z: Vector2i in spiel.fabriken:
		var t := str(spiel.fabriken[z].get("typ", ""))
		if t != "" and Werte.EINHEITEN.has(t) and not aus.has(t):
			aus.append(t)
	return aus


## Stellungen, in denen gerade eine Truppe steht.
static func besetzt(spiel: Node) -> int:
	var n := 0
	for e: Einheit in spiel.einheiten:
		if is_instance_valid(e) and e.in_stellung():
			n += 1
	return n


## Kills bzw. Schaden dieser Runde aus der Schadensliste (main.runde_stats): "turm", "truppen", "batterie" oder
## eine Truppenart. Truppen zählen über ihre Fabrik; eine in der Runde abgerissene Fabrik zählt nicht mehr mit.
static func kampf(spiel: Node, wer: String, feld: String = "kills") -> float:
	var n := 0.0
	var stats: Dictionary = spiel.runde_stats
	for q: String in stats:
		var passt := false
		if wer == "turm":
			passt = q.begins_with("turm:")
		elif wer == "batterie":
			passt = q.begins_with("batterie")
		elif q == "turm:truppen":   # Werkschutz: die Besatzung im Turm sind Truppen und zählt für beide
			passt = wer == "truppen"
		elif q.begins_with("fabrik:") and q != "fabrik:-1,-1":
			var xy := q.trim_prefix("fabrik:").split(",")
			var z := Vector2i(int(xy[0]), int(xy[1]))
			if spiel.fabriken.has(z):
				passt = wer == "truppen" or str(spiel.fabriken[z]["typ"]) == wer
		if passt:
			n += float((stats[q] as Dictionary).get(feld, 0))
	return n


static func _am_ende(zaehler: String) -> bool:
	return ENDE_ZAEHLER.has(zaehler) or zaehler.begins_with("kills:")


## Wann eine Bedingung entschieden wird: "welle" (Wellenstart), "frist" (AUFTRAG_FRIST s danach) oder "ende".
static func _zeit(zaehler: String) -> String:
	if _am_ende(zaehler):
		return "ende"
	return "frist" if FRIST_ZAEHLER.has(zaehler) else "welle"


## Während der Welle (main ruft das je Bild): einmal die Frist-Bedingungen prüfen, und alle SOFORT_TAKT Sekunden
## schauen, ob ein Kill-Ziel erreicht ist – dann zahlt der Auftrag sofort, nicht erst am Rundenende.
static func takt(spiel: Node) -> void:
	var auftrag: Dictionary = spiel.auftrag
	if auftrag.is_empty():
		return
	var t := float(spiel._kampf_sek)
	if not bool(auftrag.get("frist_fertig", false)) and t >= Werte.PAUL_AUFTRAG_FRIST:
		auftrag["frist_fertig"] = true
		spiel._auftrag_pruefen("frist")
		return
	if t - float(auftrag.get("sofort_t", -1.0)) >= SOFORT_TAKT:
		auftrag["sofort_t"] = t
		spiel._auftrag_pruefen("sofort")


const SOFORT_TAKT := 0.25


## Kann Bedingung `b` vor dem Rundenende als erfüllt gelten? Nur Ziele, die einmal erreicht nicht mehr fallen (Kills).
static func _sofort_entscheidbar(zaehler: String, art: String) -> bool:
	return art == "min" and zaehler.begins_with("kills:")


## Die laufenden Aufträge (leer, wenn keine oder ein alter Spielstand im früheren Format).
static func _liste(auftrag: Dictionary) -> Array:
	var l: Variant = auftrag.get("liste", [])
	return l if l is Array else []


## Zählt eine Handlung für die laufenden Aufträge.
static func zaehle(auftrag: Dictionary, schluessel: String, n: int = 1) -> void:
	if auftrag.is_empty() or not auftrag.has("zaehler"):
		return
	var z: Dictionary = auftrag["zaehler"]
	z[schluessel] = int(z.get(schluessel, 0)) + n


## Stand eines Zählers.
static func _wert(spiel: Node, auftrag: Dictionary, zaehler: String) -> float:
	var z: Dictionary = auftrag.get("zaehler", {})
	if auftrag.has("bestand") and (zaehler.begins_with("bau:") or zaehler.begins_with("abriss:") or zaehler == "upgrade" or zaehler == "turmtausch"):
		var n := _netto_zaehler(spiel, auftrag)   # netto gegen den Stand zu Bauphasenbeginn
		if zaehler == "turmtausch":
			return float(mini(int(n.get("abriss:turm", 0)), int(n.get("bau:turm", 0))))
		return float(n.get(zaehler, 0))
	var netto_aus := maxf(0.0, float(z.get("ausgaben", 0)) - float(z.get("erstattet", 0)))   # Abriss-Erstattung abgezogen
	match zaehler:
		"budget":
			return float(spiel.budget)
		"ausgaben":
			return netto_aus
		"ausgaben_anteil":
			return netto_aus / maxf(1.0, float(auftrag.get("budget_start", 1)))
		"leben_verloren":   # nur Gegner, die durchkommen (main.gegner_am_ziel) – keine Strafen, Kredite, Gewinne
			if z.has("durch"):
				return float(z["durch"])
			return float(int(auftrag.get("leben_start", 0)) - int(spiel.leben))   # alte Spielstände
		"cp_feind":
			var n := 0
			for f: bool in spiel.karte.cp_feind:
				if f:
					n += 1
			return float(n)
		"turmtausch":
			return float(mini(int(z.get("abriss:turm", 0)), int(z.get("bau:turm", 0))))
		"cp_verloren":
			return float(spiel.get("_cp_verloren"))
		"weg":
			return float(int((spiel.weg_info as Array)[0]))
		"besetzt":
			return float(besetzt(spiel))
	if zaehler.begins_with("kills:"):
		return kampf(spiel, zaehler.trim_prefix("kills:"))
	if zaehler.begins_with("form:"):
		return 1.0 if formation(spiel, zaehler.trim_prefix("form:")) else 0.0
	return float(z.get(zaehler, 0))


# ------------------------------------------------------------------ 9.12. (Paul): Formationen

const BUCHSTABEN := {
	"P": ["###", "#.#", "###", "#..", "#.."],
	"A": ["###", "#.#", "###", "#.#", "#.#"],
	"U": ["#.#", "#.#", "#.#", "#.#", "###"],
	"L": ["#..", "#..", "#..", "#..", "###"],
}


## Ein Wort aus Buchstaben (3×5, eine Spalte Lücke) als Muster.
static func wort_muster(wort: String) -> Array:
	var zeilen := ["", "", "", "", ""]
	for i in wort.length():
		var b: Array = BUCHSTABEN.get(wort[i], BUCHSTABEN["P"])
		for y in 5:
			zeilen[y] += ("." if i > 0 else "") + str(b[y])
	return zeilen


static func _wall(k: Karte, z: Vector2i) -> bool:
	return k.in_karte(z) and k.inhalt(z) == Karte.WALL


## Steht das Muster (Zeilen aus "#" = Erdwall, "." = egal) irgendwo auf der Karte?
static func muster_da(k: Karte, muster: Array) -> bool:
	var punkte: Array[Vector2i] = []
	for y in muster.size():
		var zeile := str(muster[y])
		for x in zeile.length():
			if zeile[x] == "#":
				punkte.append(Vector2i(x, y))
	if punkte.is_empty():
		return true
	var erster := punkte[0]
	for z: Vector2i in k.feld:
		if k.feld[z] != Karte.WALL:
			continue
		var ok := true
		for p: Vector2i in punkte:
			if not _wall(k, z + p - erster):
				ok = false
				break
		if ok:
			return true
	return false


static func formation(spiel: Node, art: String) -> bool:
	var k: Karte = spiel.karte
	match art:
		"P", "PAUL":
			return muster_da(k, wort_muster(art))
		"schraeg":
			for z: Vector2i in k.feld:
				if k.feld[z] != Karte.WALL:
					continue
				for r: Vector2i in [Vector2i(1, 1), Vector2i(1, -1)]:
					if range(1, 5).all(func(i: int) -> bool: return _wall(k, z + r * i)):
						return true
			return false
		"zwilling":
			for z: Vector2i in k.turm_art:
				for n: Vector2i in [z + Vector2i.RIGHT, z + Vector2i.DOWN]:
					if k.turm_art.has(n) and k.haupt(n) != k.haupt(z):
						return true
			return false
		"ring":
			for f: Vector2i in spiel.fabriken:
				if k.paar.has(f):
					continue
				var ok := true
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var n := f + Vector2i(dx, dy)
						if (dx != 0 or dy != 0) and k.haupt(n) != k.haupt(f) and not _wall(k, n):
							ok = false
				if ok:
					return true
			return false
	# Fabriken (ohne Pilotenfabriken)
	var stufen: Array = []
	var typen := {}
	for f: Vector2i in spiel.fabriken:
		if not k.paar.has(f):
			stufen.append(int(spiel.fabriken[f].get("stufe", 0)))   # dieselbe Zahl wie oben im Fabrikmenü („Stufe n“)
			typen[str(spiel.fabriken[f].get("typ", ""))] = true
	match art:
		"monokultur":
			return stufen.size() >= 3 and typen.size() == 1
		"treppe":
			return stufen.has(1) and stufen.has(2) and stufen.has(3)
		"gleich":
			return stufen.size() >= 3 and int(stufen.min()) >= 2 and stufen.min() == stufen.max()
	return false


## Bedingung `i` von Auftrag `lauf` steht gerade?
static func _bed_ok(spiel: Node, auftrag: Dictionary, lauf: Dictionary, a: Dictionary, i: int) -> bool:
	var b: Array = a["bed"][i]
	var wert := _wert(spiel, auftrag, _zaehler(lauf, b))
	var ziel := float((lauf["ziele"] as Array)[i])
	return not ((wert > ziel + 0.0001) if str(b[2]) == "max" else (wert < ziel - 0.0001))


static func _zaehler(lauf: Dictionary, b: Array) -> String:
	return str(b[0]).replace("{typ}", str(lauf.get("typ", "")))


## Stehen alle Bedingungen, die zum Zeitpunkt `wann` entschieden werden?
static func _erfuellt(spiel: Node, auftrag: Dictionary, lauf: Dictionary, a: Dictionary, wann: String) -> bool:
	for i in (a["bed"] as Array).size():
		if _zeit(_zaehler(lauf, a["bed"][i])) == wann and not _bed_ok(spiel, auftrag, lauf, a, i):
			return false
	return true


## Teilziele eines Auftrags: je Bedingung "" (offen), "ja" oder "nein". Alte Spielstände ohne Liste: aus welle_ok.
static func _teile(lauf: Dictionary, a: Dictionary) -> Array:
	var n := (a["bed"] as Array).size()
	var t: Variant = lauf.get("teile", null)
	if t is Array and (t as Array).size() == n:
		return t
	var aus: Array = []
	for i in n:
		aus.append("ja" if bool(lauf.get("welle_ok", false)) and _zeit(_zaehler(lauf, a["bed"][i])) == "welle" else "")
	return aus


## Sachpreise als Text (schon übersetzt).
static func sach_text(a: Dictionary) -> String:
	var s: Dictionary = a.get("sach", {})
	var teile: Array = []
	if s.has("fabrik"):
		teile.append(Sprache.t("Gratis-Fabrik") if int(s["fabrik"]) == 1 else Sprache.t("%d Gratis-Fabriken") % int(s["fabrik"]))
	if s.has("waelle"):
		teile.append(Sprache.t("%d Erdwälle") % int(s["waelle"]))
	if s.has("stellungen"):
		teile.append(Sprache.t("%d Stellungen") % int(s["stellungen"]))
	if s.has("leben"):
		teile.append(Sprache.t("+%d Leben") % int(s["leben"]))
	return " + ".join(PackedStringArray(teile))


## Lohn-Faktor der Kettenwette für `n` zusammenhängende Akten.
static func kette_faktor(n: int) -> float:
	var letzt := Werte.PAUL_KETTE.size() - 1
	return float(Werte.PAUL_KETTE[clampi(n, 0, letzt)]) + maxf(0.0, float(n - letzt))   # Mischmeister verlängert: +1 je Glied


## Zahl der Kettenglieder, die schon im Paket liegen (ohne Strang-Kapitel).
static func kette_glieder(auftrag: Dictionary) -> int:
	return _liste(auftrag).filter(func(l: Dictionary) -> bool: return not l.has("strang")).size()


static func _zahle(spiel: Node, lauf: Dictionary, a: Dictionary, faktor: float = 1.0) -> String:
	var b := roundi(int(lauf["budget"]) * faktor)
	var paul: Node = spiel.get("paul")
	if paul != null:
		b = int(paul.lohn(lauf, a, b))   # Perks und Kombis (paul.gd)
		paul.erfuellt(a)   # Paul-Marken und Stempel
	spiel.budget += b
	PaulGeldflug.zeige(spiel, b)   # Münzen fliegen ins Budget, „+n“ daneben
	var s: Dictionary = a.get("sach", {})
	if s.has("fabrik"):
		spiel.gratis_fabriken += int(s["fabrik"])
	if s.has("waelle"):
		spiel.freie_waelle += int(s["waelle"])
	if s.has("stellungen"):
		spiel.freie_stellungen += int(s["stellungen"])
	if s.has("leben"):
		spiel.leben = mini(spiel.paul.max_leben() if spiel.get("paul") != null else Werte.START_LEBEN, int(spiel.leben) + int(s["leben"]))   # Pauls Höchstwert
	var sach := sach_text(a)
	return "%s +%d%s" % [Sprache.t(str(a["name"])), b, (" + " + sach) if sach != "" else ""]


static func _strafe(spiel: Node, a: Dictionary) -> String:
	var text := ""
	if a.has("strafe_leben"):
		var weg := mini(int(a["strafe_leben"]), maxi(0, int(spiel.leben) - LEBEN_MIN))
		spiel.leben -= weg
		text = Sprache.t("%d Leben weg") % weg
	if a.has("strafe_anteil"):
		var weg2 := roundi(int(spiel.budget) * float(a["strafe_anteil"]))
		spiel.budget -= weg2
		text = Sprache.t("%d Budget weg") % weg2
	return Sprache.t("%s verfehlt (%s)") % [Sprache.t(str(a["name"])), text]


## Prüft alle Aufträge zum Zeitpunkt `wann` ("welle", "frist", "sofort" = erreichte Kill-Ziele während der Welle, "ende"): entscheidet die Teilziele dieses Zeitpunkts
## (am Ende auch eine noch offene Frist). Ein verfehltes Teilziel entscheidet den Auftrag sofort, sonst erst das letzte.
## Zahlt aus oder straft und meldet es in einer Zeile. Gibt true zurück, wenn damit alle erledigt sind (main.gd löscht sie dann).
static func pruefe(spiel: Node, auftrag: Dictionary, wann: String) -> bool:
	var liste := _liste(auftrag)
	if liste.is_empty():
		return true
	var am_ende := wann == "ende"
	var gut: Array = []
	var schlecht: Array = []
	var offen := 0
	for lauf: Dictionary in liste:
		if str(lauf.get("fertig", "")) != "":
			continue
		var a := eintrag(str(lauf["id"]))
		if a.is_empty():
			lauf["fertig"] = "nein"
			continue
		var teile := _teile(lauf, a)
		for i in teile.size():
			var zt := _zeit(_zaehler(lauf, a["bed"][i]))
			if wann == "sofort":
				if teile[i] == "" and _sofort_entscheidbar(_zaehler(lauf, a["bed"][i]), str(a["bed"][i][2])) and _bed_ok(spiel, auftrag, lauf, a, i):
					teile[i] = "ja"
			elif teile[i] == "" and (zt == wann or (am_ende and zt == "frist")):
				teile[i] = "ja" if _bed_ok(spiel, auftrag, lauf, a, i) else "nein"
			elif teile[i] == "" and am_ende:
				teile[i] = "nein"   # Wellenstart nie geprüft (nur alte Stände)
		lauf["teile"] = teile
		var ok := not teile.has("nein")
		if ok and teile.has(""):
			lauf["welle_ok"] = true   # der Rest entscheidet sich später
			offen += 1
			continue
		var kette := bool(auftrag.get("kette", false)) and not lauf.has("strang")
		if ok:
			lauf["fertig"] = "ja"
			if not kette:
				gut.append(_zahle(spiel, lauf, a))
		else:
			lauf["fertig"] = "nein"
			if spiel.get("paul") != null:
				spiel.paul.verfehlt(a)   # die Karte verbrennt
			schlecht.append(_strafe(spiel, a) if str(a.get("art", "")) == "pflicht" else Sprache.t("%s nicht erfüllt") % Sprache.t(str(a["name"])))
		if spiel.get("paul") != null and lauf.has("strang"):
			var extra: String = spiel.paul.strang_kapitel(lauf, ok)   # Strang weiter, reißt ab oder ist geschafft
			if extra != "":
				gut.append(extra)
	if bool(auftrag.get("kette", false)) and not bool(auftrag.get("kette_fertig", false)):   # Kettenwette
		var glieder := liste.filter(func(l: Dictionary) -> bool: return not l.has("strang"))
		if not glieder.is_empty() and glieder.all(func(l: Dictionary) -> bool: return str(l.get("fertig", "")) != ""):
			auftrag["kette_fertig"] = true
			if glieder.all(func(l: Dictionary) -> bool: return str(l["fertig"]) == "ja"):
				var faktor := kette_faktor(glieder.size())
				if spiel.get("paul") != null and spiel.paul.kombi("hochstapler"):
					faktor += 0.5
				if spiel.get("paul") != null and spiel.paul.kombi("serientaeter"):
					faktor += 0.1 * int(spiel.paul.serie)
				for l: Dictionary in glieder:
					gut.append(_zahle(spiel, l, eintrag(str(l["id"])), faktor))
				gut.append(Sprache.t("Kettenwette ×%s") % Sprache.komma(String.num(faktor, 1)))
			else:
				schlecht.append(Sprache.t("Kettenwette geplatzt"))
	if not gut.is_empty() or not schlecht.is_empty():
		spiel.melde(Sprache.t("Aufträge: %s.") % " · ".join(PackedStringArray(gut + schlecht)), 7.0, "geld" if not gut.is_empty() else "")
	return offen == 0 and liste.all(func(l: Dictionary) -> bool: return str(l.get("fertig", "")) != "")


## Kennungen der Aufträge dieser Runde (für „nicht gleich noch einmal“).
static func kennungen(auftrag: Dictionary) -> String:
	var ids: Array = []
	for lauf: Dictionary in _liste(auftrag):
		ids.append(str(lauf["id"]))
	return ",".join(PackedStringArray(ids))


## Auftragstext mit eingesetzten Zielen (schon übersetzt).
static func text(lauf: Dictionary) -> String:
	var a := eintrag(str(lauf["id"]))
	var t := Sprache.t(str(a.get("text", "")))
	var ziele: Array = lauf.get("ziele", [])
	for i in ziele.size():
		t = t.replace("{%d}" % i, str(roundi(float(ziele[i]))))
	t = t.replace("{frist}", str(roundi(Werte.PAUL_AUFTRAG_FRIST)))
	if lauf.has("typ"):
		t = t.replace("{typ}", Sprache.t(str(Werte.EINHEITEN.get(str(lauf["typ"]), {}).get("name", lauf["typ"]))))
	return t


## Für die Anzeige im HUD: je Auftrag Stufe, Name, Text, Fortschritt, Lohn, Zustand ("", "ja", "nein", "halb").
## "name" bleibt deutsch (das HUD übersetzt ihn), die übrigen Texte sind schon übersetzt.
static func zeilen(spiel: Node, auftrag: Dictionary) -> Array:
	var aus: Array = []
	for lauf: Dictionary in _liste(auftrag):
		var a := eintrag(str(lauf["id"]))
		if a.is_empty():
			continue
		var stand := ""
		var b0: Array = a["bed"][0]
		var z0 := str(b0[0]).replace("{typ}", str(lauf.get("typ", "")))
		if z0.begins_with("form:"):   # Formation steht oder nicht
			stand = tr_static("steht") if _wert(spiel, auftrag, z0) >= 1.0 else tr_static("fehlt")
		elif str(b0[2]) == "min" and (not ENDE_ZAEHLER.has(z0)) and str(b0[0]) != "ausgaben_anteil":   # Kills zählen sichtbar mit
			stand = "%d/%d" % [mini(roundi(_wert(spiel, auftrag, z0)), roundi(float(lauf["ziele"][0]))), roundi(float(lauf["ziele"][0]))]
		elif str(b0[0]) == "ausgaben_anteil":
			stand = Sprache.t("%d %%") % roundi(_wert(spiel, auftrag, "ausgaben_anteil") * 100.0)
		var sach := sach_text(a)
		var zustand := str(lauf.get("fertig", ""))
		if zustand == "" and bool(lauf.get("welle_ok", false)):
			zustand = "halb"
		elif zustand == "" and spiel.phase == 0 and _erfuellt(spiel, auftrag, lauf, a, "welle") and not _nur_ende(a):
			zustand = "bereit"
		aus.append({"stufe": int(a["stufe"]), "name": str(a["name"]), "text": text(lauf), "stand": stand, "pflicht": str(a.get("art", "")) == "pflicht",
			"lohn": "+%d" % int(lauf["budget"]) + ((" + " + sach) if sach != "" else ""), "zustand": zustand, "teile": teil_zeilen(spiel, auftrag, lauf, a)})
	return aus


## Zusammengesetzte Aufträge: je Teilziel [Text mit Stand, Zustand "ja" | "nein" | "" (offen)]. Ein Teilziel ist „ja“,
## sobald es entschieden ist; ein noch offenes „min“-Ziel, das schon erreicht ist, zeigt der Stand.
static func teil_zeilen(spiel: Node, auftrag: Dictionary, lauf: Dictionary, a: Dictionary) -> Array:
	var bed: Array = a["bed"]
	if bed.size() < 2:
		return []
	var teile := _teile(lauf, a)
	var aus: Array = []
	for i in bed.size():
		var b: Array = bed[i]
		var zaehler := _zaehler(lauf, b)
		var ziel := roundi(float(lauf["ziele"][i]))
		var wert := roundi(_wert(spiel, auftrag, zaehler))
		aus.append([_teil_text(zaehler, str(b[2]), wert, ziel, lauf), str(teile[i])])
	return aus


## Kurzer Text eines Teilziels mit Stand (schon übersetzt).
static func _teil_text(zaehler: String, art: String, wert: int, ziel: int, lauf: Dictionary) -> String:
	var stand := "%d/%d" % [mini(wert, ziel), ziel]
	var namen := {"wall": "Erdwälle", "fabrik": "Fabriken", "turm": "Türme", "stellung": "Stellungen", "panzer": "Panzerungen", "fabrik3": "Fabriken ab Stufe 3"}
	if zaehler.begins_with("bau:"):
		return Sprache.t("%s gebaut %s") % [Sprache.t(str(namen.get(zaehler.trim_prefix("bau:"), zaehler))), stand]
	if zaehler.begins_with("abriss:"):
		return Sprache.t("%s abgerissen %s") % [Sprache.t(str(namen.get(zaehler.trim_prefix("abriss:"), zaehler))), stand]
	if zaehler.begins_with("kills:"):
		var wer := zaehler.trim_prefix("kills:")
		var wer_name := Sprache.t("Türme") if wer == "turm" else (Sprache.t("Truppen") if wer == "truppen" else Sprache.t(str(Werte.EINHEITEN.get(str(lauf.get("typ", wer)), {}).get("name", wer))))
		return Sprache.t("%s besiegen %s") % [wer_name, stand]
	match zaehler:
		"leben_verloren":
			return Sprache.t("kein Leben verloren") if ziel == 0 else Sprache.t("höchstens %d Leben verloren") % ziel
		"cp_verloren":
			return Sprache.t("kein Checkpoint fällt")
		"cp_feind":
			return Sprache.t("beide Checkpoints gehören dir")
		"budget":
			return (Sprache.t("Budget beim Wellenstart höchstens %d") if art == "max" else Sprache.t("Budget beim Wellenstart mindestens %d")) % ziel
		"ausgaben":
			return Sprache.t("nichts ausgegeben") if art == "max" and ziel == 0 else Sprache.t("ausgegeben %s") % stand
		"besetzt":
			return Sprache.t("Stellungen besetzt %s") % stand
		"upgrade":
			return Sprache.t("Ausbaustufen %s") % stand
	return zaehler


static func tr_static(t: String) -> String:
	return TranslationServer.translate(t)


## Wird nichts davon zum Wellenstart entschieden (also kein „bereit“ in der Bauphase)?
static func _nur_ende(a: Dictionary) -> bool:
	return a["bed"].all(func(b: Array) -> bool: return _zeit(str(b[0])) != "welle")


## Kurz für die Rundenanzeige (schon übersetzt).
static func titel(auftrag: Dictionary) -> String:
	var n := _liste(auftrag).size()
	return "" if n == 0 else Sprache.tn("%d Auftrag", "%d Aufträge", n) % n


## Für die Übersicht [I]: je Stufe eine Zeile mit Lohn-Regel und den Aufträgen (schon übersetzt).
static func uebersicht() -> Array[String]:
	var aus: Array[String] = [Sprache.t("Je Bauphase 1 bis 4 Aufträge zugleich, jeder zahlt für sich und gilt nur für seine Runde. Der Lohn ist ein Anteil des Rundenbonus und wächst mit den Runden. Zusammengesetzte Aufträge zeigen jedes Teilziel einzeln in der Liste oben links.")]
	for s in STUFEN.size():
		var st: Dictionary = STUFEN[s]
		var namen: Array = []
		for a: Dictionary in LISTE:
			if int(a["stufe"]) == s:
				var sach := sach_text(a)
				var name_ := Sprache.t("%s (Pflicht)") % Sprache.t(str(a["name"])) if str(a.get("art", "")) == "pflicht" else Sprache.t(str(a["name"]))
				namen.append(name_ + ((" [" + sach + "]") if sach != "" else ""))
		aus.append(Sprache.t("%s (ab Runde %d, Lohn %d %% des Rundenbonus): %s") % [Sprache.t(str(st["name"])), int(st["ab"]), roundi(float(st["faktor"]) * 100.0), ", ".join(PackedStringArray(namen))])
	aus.append(Sprache.t("Ab Runde %d wachsen die Ziele doppelt so schnell und der Lohn um %d %% je Runde; dann kommen auch große Abriss-Aufträge.") % [int(Werte.PAUL_SPAET[0]), roundi(float(Werte.PAUL_SPAET[1]) * 100.0)])
	aus.append(Sprache.t("Erfüllter Lohn wird sofort ausgezahlt. Mit Kettenwette und Mischmeister verlängert Neu mischen die Kette beliebig oft (ab 5 Gliedern +1 je Glied)."))
	aus.append(Sprache.t("Beförderung kommt am Rundenbeginn vor dem Koffer. Kombis stehen beim Hovern über einem Teil und als Zeile über der Outfit-Leiste."))
	return aus
