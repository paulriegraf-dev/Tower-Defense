class_name PaulModus
extends Node
## Vorgabe Paul: „so what“-Held – alles, was den Anführer Paul ausmacht, außer der Figur (figur_paul.gd) und den
## Auftrags-Vorlagen (auftraege.gd). Läuft nur, wenn Paul der Anführer ist (main.paul, sonst null). Werte: werte.gd,
## Block „8.12. (Paul …)“. Oberfläche (Koffer, Perks, Laden, Stempel): paul_tafel.gd.
##
##  Koffer-Draft   Zu Beginn jeder Bauphase ab Runde 2 klappt Pauls Koffer auf: Werte.PAUL_KARTEN Auftragskarten,
##                 eine wählen (ab Runde PAUL_ZWEI_AB zwei). Neu mischen kostet. Reichtum macht die Karten seltener.
##  Beförderung    Erfüllte Aufträge geben Paul-Marken; ist die Leiste voll, wählt man 1 von 3 Perks (stapelbar).
##  Goldrausch     Umgedrehte Zinsstaffel (werte.gd), Goldene Munition: eigener Schaden wächst mit dem Konto beim
##                 Wellenstart (ohne Deckel). Horten kostet: jeder Durchbruch plündert das Konto, Lecks kosten Zinsen.
##  Kleingeld      Besiegte Gegner lassen Münzen liegen, die Figur Paul hebt sie auf (halbe Prämie in die Beute).
##  Pauls Bauten   Nach dem Kauf der Figur wählt [8] das Werkzeug „Pauls Bauten“: Kärtchenleiste über der Konsole
##                 (paul_leiste.gd), fünf Bauten (je einer), Paul läuft hin und baut selbst.

const PERKS := {
	"zinseszins": {"name": "Zinseszins", "text": "Jeder Zinssatz +3 Prozentpunkte.", "symbol": "%"},
	"goldkugeln": {"name": "Goldene Kugeln", "text": "Goldene Munition wirkt anderthalbfach.", "symbol": "$"},
	"grosskunde": {"name": "Großkunde", "text": "Aufträge zahlen 25 % mehr Gold.", "symbol": "+"},
	"werbedeal": {"name": "Werbedeal", "text": "Eine Karte mehr im Koffer.", "symbol": "K"},
	"glueckspilz": {"name": "Glückspilz", "text": "Schwere und Wahnsinn-Karten kommen öfter.", "symbol": "*"},
	"schwarzarbeit": {"name": "Schwarzarbeit", "text": "Ohne Rechnung: 10 % jedes Baupreises kommen sofort bar zurück.", "symbol": "S"},
	"grossbaustelle": {"name": "Großbaustelle", "text": "Jede Bauphase 3 Gratis-Erdwälle mehr und ein Auftrag mehr zur Wahl.", "symbol": "W"},
	"mischmeister": {"name": "Mischmeister", "text": "Einmal je Bauphase gratis neu mischen – und neu Gemischtes ist öfter selten.", "symbol": "M"},
	"trinkgeld": {"name": "Trinkgeld", "text": "Aufträge zahlen 20 % mehr. Kleingeld ist doppelt so viel wert, Paul greift es von weiter weg.", "symbol": "c"},
	"koffertraeger": {"name": "Kofferträger", "text": "Koffer-Wurf: 30 % größerer Münzregen und 2 Münzen mehr.", "symbol": "P"},
	"steuertrick": {"name": "Steuertrick", "text": "Du siehst im Koffer, was das nächste Mischen bringt. Plünderung nur halb so stark, die Hälfte davon kommt am Rundenende zurück.", "symbol": "T"},
	"versicherung": {"name": "Lebensversicherung", "text": "Sofort +2 Leben, und Paul darf 2 Leben mehr haben.", "symbol": "L"},
	"kettenwette": {"name": "Kettenwette", "text": "Eine Akte mehr. Alle Akten der Runde hängen zusammen: Lohn ×1,5 / ×2 / ×3 – nur, wenn alle klappen.", "symbol": "&"},
	"provision": {"name": "Provision", "text": "Jeder erfüllte Auftrag hebt den Lohn aller folgenden um 5 % – bis einer verfehlt wird.", "symbol": "v"},
	"dividende": {"name": "Dividende", "text": "Am Rundenende +2 % deines Budgets je Auftrag, den du in der Runde erfüllt hast.", "symbol": "D"},
	"abrissprofi": {"name": "Abrissprofi", "text": "Abriss erstattet 10 Prozentpunkte mehr.", "symbol": "A"},
	"vorkasse": {"name": "Vorkasse", "text": "Beim Annehmen gibt es 20 % des Lohns sofort, den Rest bei Erfolg.", "symbol": "V"},
}
## jeder Perk ist ein Teil von Pauls Outfit (Gegenstand assets/neu/anfuehrer/paul_teile/<id>.png).
## Reihenfolge = Zeichenreihenfolge (hinten nach vorn).
const TEIL_REIHE: Array[String] = ["grossbaustelle", "grosskunde", "schwarzarbeit", "goldkugeln", "glueckspilz", "trinkgeld",
	"zinseszins", "koffertraeger", "versicherung", "steuertrick", "mischmeister", "werbedeal", "kettenwette", "abrissprofi", "dividende",
	"provision", "vorkasse"]
const TEIL_NAMEN := {"werbedeal": "Sponsor-Cap", "mischmeister": "Karte hinterm Ohr", "steuertrick": "Sonnenbrille",
	"versicherung": "Herz-Pflaster", "grosskunde": "Goldkrawatte", "glueckspilz": "Pilz-Anstecker", "goldkugeln": "Patronengurt",
	"schwarzarbeit": "Warnweste", "zinseszins": "Golduhr", "trinkgeld": "Bauchtasche", "grossbaustelle": "Bauplan-Rucksack",
	"koffertraeger": "Goldkoffer", "kettenwette": "Wettschein-Bündel", "provision": "Kugelschreiber", "dividende": "Aktienmappe",
	"abrissprofi": "Bauhelm", "vorkasse": "Geldklammer"}
const BAU := 0                  # main.Phase.BAU
const KAMPF := 1                # main.Phase.KAMPF

var spiel: Node
var karte: Karte
var marken := 0                 # gesammelt seit der letzten Beförderung
var stufe := 0                  # Beförderungen bisher
var perks := {}                 # id -> Anzahl
var bau_stufen := {}            # Bauart -> Stufe 1–3 (einzeln ausgebaut; fehlt = 1)
var serie := 0                  # Provision: erfüllte Aufträge in Folge
var runde_erfuellt := 0         # Dividende: in dieser Runde erfüllte Aufträge
var vorschau: Array = []        # Steuertrick: was das nächste Mischen bringt
var perk_offen := 0             # noch zu wählende Beförderungen
var perk_angebot: Array = []    # drei Perk-Kennungen zur Wahl
var angebot: Array = []         # Auftragskarten (Format wie Auftraege-Liste)
var kredit := {}                # laufender Kredit {"schuld": Gold, "faellig": Runde} ({} = keiner)
var kredit_genommen := false    # in dieser Bauphase schon geliehen
var glitzer := {}               # Zelle -> Träger (glitzernder Erdwall; Truppe/Turm darauf macht mehr Schaden)
var glitzer_frei := 0           # Glitzer-Staub, der noch verteilt werden darf
var kapsel_zahl := 0            # Züge in dieser Bauphase
var kapsel_pech := 0            # gewöhnliche Kapseln in Folge
var _gepfaendet := {}           # Gegner-ID -> true (Inkassobüro)
var _maut := {}                 # Gegner-ID -> true (hat schon gezahlt)
var _maut_zahl := 0
var _konfetti := {}             # Gegner-ID -> true (hat schon getanzt)
var _glitzer_tex: Texture2D = null
var strang := {}                # laufender Auftragsstrang {"id", "kapitel", "weiter"} ({} = keiner)
var wahl_rest := 0              # so viele Karten darf Paul in dieser Bauphase noch nehmen
var misch_zahl := 0             # so oft in dieser Bauphase neu gemischt
var gold_faktor := 1.0          # Goldene Munition dieser Welle (Faktor auf eigenen Schaden)
var bauten := {}                # Wall-Zelle -> Laden-Art
var _bilder := {}               # Wall-Zelle -> Sprite2D
var kapsel_gratis := true
var steuer_zurueck := 0         # Steuertrick – so viel der Plünderung kommt am Rundenende zurück
var wette := {}                 # {"id", "einsatz", "quote", "text"}
var schwein := 0                # Gold im Sparschwein
var _gepluendert := {}          # Gegner-ID -> true (Sparschwein, je Gegner einmal)
var _geguckt := {}              # Gegner-ID -> true (Werbetafel, je Gegner einmal)
var buff := {}                  # Kapsel-Buffs für die nächste/laufende Welle: {"turbo": true, "muenzregen": true, "konfetti": true}
var muenzen: Array = []         # [{"p": Vector2, "rest": s, "wert": int, "bild": Sprite2D}]
var platzieren := ""            # Laden-Art, die gerade gesetzt wird ("" = keine)
var wahl := false               # [8]: Kärtchenleiste der Bauten ist offen (noch nichts gewählt)
var gewaehlt := Karte.KEINE     # angeklickter Bau (Inkasso, Maut): Wirkkreis und Wirkungszeile
var tafel: PaulTafel = null
var leiste: PaulLeiste = null
var feld_bild: PaulBauten = null  # Vorschau, Wirkkreise und Bewegtes der Bauten auf dem Feld
var bilanz := {}                # Zelle -> {"n": Gegner, "gold": Gold} der laufenden Runde (Maut, Inkasso)
var bilanz_alt := {}            # dasselbe für die letzte überstandene Runde
var boden := {}                 # Zelle -> true: der Bau steht auf dem Boden (sonst auf einem Erdwall)
const BILD_VERSATZ := Vector2(0, -24)   # Bild eines Baus über seinem Träger (mitte + 8 nach unten)
const BILD_GROESSE := 1.3
var _muenz_tex: Texture2D = null


## Nur mit Paul als Anführer, nicht im Brakk-Mode und nicht im Phantom-Modus.
static func passt(p_spiel: Node) -> bool:
	return Werte.anfuehrer == "paul" and not bool(p_spiel.brakk_modus) and str(p_spiel.phantom_modus) == ""


func richte_ein(p_spiel: Node) -> void:
	spiel = p_spiel
	karte = spiel.karte
	name = "Paul"   # sprache: fest (Knotenname)
	Werte.PAUL_ZINS_PLUS = 0.0
	Werte.PAUL_ERSTATTUNG_PLUS = 0.0
	tafel = PaulTafel.new()
	tafel.paul = self
	add_child(tafel)
	feld_bild = PaulBauten.new()
	add_child(feld_bild)
	feld_bild.richte_ein(self)


# ------------------------------------------------------------------ Aufrufe aus main.gd

## Neue Bauphase (statt Auftraege.neuer): leeres Paket, Koffer mit Karten, Perk-Wahl, Gratis-Zug, Perk-Nachschub.
func bauphase() -> void:
	spiel.auftrag = Auftraege.paket(spiel)
	misch_zahl = 0
	kapsel_gratis = true
	kapsel_zahl = 0
	kredit_genommen = false
	_gepluendert.clear()
	_geguckt.clear()
	_gepfaendet.clear()
	_maut.clear()
	_konfetti.clear()
	runde_erfuellt = 0
	vorschau = []
	if kombi("bauloewe"):
		glitzer_frei += 1
		spiel.melde(tr("Baulöwe: ein Glitzer-Staub ([8] → Kapselautomat oder Klick im Laden)."), 4.0)
	if int(perks.get("grossbaustelle", 0)) > 0:
		spiel.freie_waelle += 3 * int(perks["grossbaustelle"])
	_bauten_pruefen()
	angebot = []
	wahl_rest = 0
	if not (spiel.auftrag as Dictionary).is_empty():
		wahl_rest = 2 if int(spiel.welle) >= Werte.PAUL_ZWEI_AB else 1
		if int(perks.get("grossbaustelle", 0)) > 0:   # Bauplan-Rucksack: ein Auftrag mehr
			wahl_rest += 1
		if int(perks.get("kettenwette", 0)) > 0:   # eine Akte mehr je Stufe, alle hängen zusammen
			wahl_rest += int(perks["kettenwette"])
			spiel.auftrag["kette"] = true
		_mischen()
		_strang_weiter()
		if perk_offen > 0 and not perk_angebot.is_empty():   # erst die Beförderung, dann der Koffer
			tafel.koffer_danach = true
			tafel.perks_auf()
		else:
			tafel.koffer_auf(true)   # Paul wirft den Koffer
	elif perk_offen > 0:
		tafel.perks_auf()


## Spielstand geladen: der Koffer kommt nicht neu (die Wahl ist im gesicherten Auftrag).
func nach_laden() -> void:
	_bauten_zeigen()


func welle_beginnt() -> void:
	tafel.zu()
	platzieren = ""
	wahl = false
	bilanz.clear()
	var schritte := floorf(float(int(spiel.budget) + (schwein if kombi("bling") else 0)) / float(Werte.PAUL_GOLD_SCHRITT))
	gold_faktor = 1.0 + schritte * Werte.PAUL_GOLD_JE * (1.0 + 0.5 * int(perks.get("goldkugeln", 0)))
	if bool(buff.get("turbo", false)):
		gold_faktor *= 1.25
	if gold_faktor > 1.005:
		spiel.melde(tr("Goldene Munition: +%d %% Schaden diese Welle.") % roundi((gold_faktor - 1.0) * 100.0), 4.0, "geld")


## Rundenende (überstanden): Wette, Sparschwein, Buffs, Beförderung.
func runde_ende(verloren: int, kampf_sek: float) -> void:
	var zeilen: Array = []
	bilanz_alt = bilanz.duplicate(true)
	if bauten.values().has("schwein") and schwein > 0:
		var z := roundi(schwein * schwein_zins())
		schwein += z
		zeilen.append(tr("Sparschwein +%d (jetzt %d)") % [z, schwein])
	if not kredit.is_empty() and int(spiel.welle) >= int(kredit["faellig"]):
		zeilen.append(_kredit_faellig())
	buff.clear()
	var div := int(perks.get("dividende", 0))
	if div > 0 and runde_erfuellt > 0:
		var basis := int(spiel.budget) + (schwein if kombi("finanzhai") else 0)
		var d := roundi(basis * Werte.PAUL_DIVIDENDE * div * runde_erfuellt)
		spiel.budget += d
		zeilen.append(tr("Dividende +%d (%d Aufträge)") % [d, runde_erfuellt])
	if steuer_zurueck > 0:   # Steuertrick
		spiel.budget += steuer_zurueck
		zeilen.append(tr("Steuerrückzahlung +%d") % steuer_zurueck)
		steuer_zurueck = 0
	if not zeilen.is_empty():
		spiel.melde(tr("Paul: %s.") % " · ".join(PackedStringArray(zeilen)), 6.0, "geld")


## Ein Gegner ist durch: das Konto wird geplündert.
func einbruch(g: Gegner = null) -> void:
	if g != null and _gepfaendet.has(g.get_instance_id()):
		spiel.melde(tr("Gepfändet: keine Plünderung."), 2.0)
		return
	var anteil := Werte.PAUL_PLUENDERUNG * (0.5 if int(perks.get("steuertrick", 0)) > 0 else 1.0)
	var weg := roundi(int(spiel.budget) * anteil)
	if weg > 0:
		spiel.budget -= weg
		if int(perks.get("steuertrick", 0)) > 0:
			var n := int(perks["steuertrick"])
			steuer_zurueck += roundi(weg * minf(1.0, 0.5 * n))
			spiel.melde(tr("Plünderung: −%d Gold (%s kommt am Rundenende zurück).") % [weg, tr("alles") if n >= 2 else tr("die Hälfte")], 2.5)
		else:
			spiel.melde(tr("Plünderung: Der Durchbruch nimmt %d %% deines Budgets mit (−%d Gold).") % [roundi(anteil * 100.0), weg], 3.0)


## Ein Gegner fällt: eine Münze bleibt liegen (nur mit der Figur auf dem Feld).
func gegner_besiegt(g: Gegner, praemie: int) -> void:
	if bool(buff.get("konfetti", false)):
		spiel.effekte.flaeche(g.position, Werte.ZELLE * 0.5, [Color("c21dc1"), Color("70d0da"), Color("f0c040")][randi() % 3])
	var mehr := 0.0
	if bool(buff.get("goldrausch", false)):
		mehr += 1.0
	var ink := _inkasso_bei(g.position)
	if ink != Karte.KEINE:
		mehr += float(Werte.PAUL_INKASSO[bau_stufe("inkasso") - 1][1])
	if mehr > 0.0 and praemie > 0:
		spiel._praemie_gutschreiben(roundi(praemie * mehr), g.position)
		if ink != Karte.KEINE:   # Bilanz des Büros und die Extra-Prämie fliegt sichtbar hin
			var extra := roundi(praemie * float(Werte.PAUL_INKASSO[bau_stufe("inkasso") - 1][1]))
			_bilanz(ink, 0, extra)
			feld_bild.praemie_flug(g.position, ink, extra)
	if spiel.kommandant == null or not (spiel.kommandant.kit is FigurPaul) or praemie <= 0:
		return
	var kg: Dictionary = Werte.FIGUR_PAUL["kleingeld"]
	muenze_ablegen(g.position + Vector2(randf_range(-6, 6), randf_range(-4, 4)), maxi(1, roundi(praemie * float(kg["anteil"]) * (2.0 if bool(buff.get("muenzregen", false)) else 1.0))))


## Eine Münze Kleingeld an `p` (besiegter Gegner, Koffer-Wurf). Trinkgeld verdoppelt.
func muenze_ablegen(p: Vector2, wert: int) -> void:
	var kg: Dictionary = Werte.FIGUR_PAUL["kleingeld"]
	wert *= 2 if int(perks.get("trinkgeld", 0)) > 0 else 1
	var traeger := Node2D.new()   # eigener Träger: die HD-Ansicht nimmt Ort und Höhe vom Elternknoten des Bilds
	traeger.position = p
	var s := Sprite2D.new()
	s.texture = _muenze()
	s.offset = Vector2(0, -6)
	s.scale = Vector2(2, 2)
	traeger.add_child(s)
	spiel.figuren.add_child(traeger)
	muenzen.append({"p": traeger.position, "rest": float(kg["sek"]), "wert": wert, "bild": s, "traeger": traeger})


## Faktor auf eigenen Schaden (gegner.gd, nimm_schaden).
func faktor() -> float:
	if spiel.phase != KAMPF:
		return 1.0
	var f := gold_faktor
	if not glitzer.is_empty():   # Shiny – Turm auf dem Wall bzw. Truppe in der Stellung darauf
		var z: Vector2i = spiel.schadensobjekt if str(spiel.schadensquelle).begins_with("turm:") else Karte.KEINE
		if z == Karte.KEINE and spiel.schuetze is Einheit and is_instance_valid(spiel.schuetze) and (spiel.schuetze as Einheit).in_stellung():
			z = (spiel.schuetze as Einheit).posten_zelle
		if z != Karte.KEINE and glitzer.has(karte.haupt(z)):
			f *= Werte.PAUL_GLITZER
	return f


## Bau-Stufe 1–3 eines Baus: jeder wird einzeln ausgebaut (Klick auf den Bau, PAUL_AUSBAU), nicht mehr mit dem Titel.
func bau_stufe(art: String) -> int:
	return clampi(int(bau_stufen.get(art, 1)), 1, 3)


func bau_name(art: String) -> String:
	return tr(str(Werte.PAUL_BAU_NAMEN[art][bau_stufe(art) - 1]))


## Preis für die nächste Stufe (0 = schon Stufe 3).
func ausbau_preis(art: String) -> int:
	var st := bau_stufe(art)
	if st >= 3:
		return 0
	return roundi(int(Werte.PAUL_LADEN[art]["preis"]) * float(Werte.PAUL_AUSBAU[st - 1]) / 5.0) * 5


func ausbauen(art: String) -> String:
	var preis := ausbau_preis(art)
	if preis <= 0 or not bauten.values().has(art):
		return ""
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget.")
	spiel.budget -= preis
	bau_stufen[art] = bau_stufe(art) + 1
	_bilder_neu()
	feld_bild.aufstieg = bau_stufe(art)
	Ton.spiele(spiel, "paul_befoerderung", -4.0)
	for z: Vector2i in bauten:
		if str(bauten[z]) == art:
			spiel.effekte.flaeche(karte.mitte(z), Werte.ZELLE * 0.8, Color("ffd34d"))
	return tr("Ausgebaut: %s (Stufe %d).") % [bau_name(art), bau_stufe(art)]


## Outfit-Kombination aktiv (beide Teile getragen)?
func kombi(id: String) -> bool:
	for teil: String in Werte.PAUL_KOMBIS[id]["teile"]:
		if teil.begins_with("kat:"):   # Partner ist eine Auftragskategorie: wirkt auf jeden Auftrag dieser Art
			continue
		if int(perks.get(teil, 0)) <= 0:
			return false
	return true


## Kombinationen, zu denen `perk` gehört: [[id, Partner-Teil], …].
static func kombis_mit(perk: String) -> Array:
	var aus: Array = []
	for id: String in Werte.PAUL_KOMBIS:
		var teile: Array = Werte.PAUL_KOMBIS[id]["teile"]
		if teile.has(perk):
			aus.append([id, str(teile[1 - teile.find(perk)])])
	return aus


## Anzeigename eines Kombi-Partners: das Outfit-Teil eines Perks oder eine Auftragskategorie („kat:bau“ → Bau-Aufträge).
static func partner_name(t: String) -> String:
	if t.begins_with("kat:"):
		return Sprache.t("%s-Aufträge") % Sprache.t(str(Auftraege.KATEGORIEN[t.trim_prefix("kat:")]["kurz"]))
	return Sprache.t(str(TEIL_NAMEN.get(t, t)))


## Inkassobüro, in dessen Kreis `p` liegt (KEINE = keins). Derselbe Radius wie der gezeichnete Wirkkreis.
func _inkasso_bei(p: Vector2) -> Vector2i:
	for z: Vector2i in bauten:
		if str(bauten[z]) == "inkasso" and p.distance_to(karte.mitte(z)) <= wirk_weite("inkasso"):
			return z
	return Karte.KEINE


func _bilanz(z: Vector2i, n: int, gold: int) -> void:
	var b: Dictionary = bilanz.get(z, {"n": 0, "gold": 0})
	b["n"] = int(b["n"]) + n
	b["gold"] = int(b["gold"]) + gold
	bilanz[z] = b


## Sparschwein: Zins nach Lage – Anteil des Wegs vom eigenen HQ zum Gegner-HQ (Luftlinie), dazu die Bau-Stufe.
## Ganz von Erdwällen eingemauert (kein Gegner kommt in den Plünderkreis) gilt der Satz von hinten.
func schwein_zins() -> float:
	for z: Vector2i in bauten:
		if str(bauten[z]) == "schwein":
			if schwein_eingemauert():
				return float(Werte.PAUL_SCHWEIN_ZINS[0]) + float(Werte.PAUL_SCHWEIN_STUFE[bau_stufe("schwein") - 1])
			var hinten := Vector2(z - karte.basis).length()
			var vorn := Vector2(z - Werte.ANGRIFFS_ZELLE).length()
			var f := hinten / maxf(1.0, hinten + vorn)
			f = clampf((f - 0.15) / 0.7, 0.0, 1.0)
			return lerpf(float(Werte.PAUL_SCHWEIN_ZINS[0]), float(Werte.PAUL_SCHWEIN_ZINS[1]), f) + float(Werte.PAUL_SCHWEIN_STUFE[bau_stufe("schwein") - 1])
	return 0.0


## Kommt ein Gegner an das Sparschwein heran? Flutfüllung vom Gegnerweg über freie Felder; erreicht sie ein Feld
## im Plünderkreis (die 8 Nachbarn bzw. das Feld selbst), ist es nicht eingemauert. Ohne Schwein: false.
func schwein_eingemauert() -> bool:
	var sz := Karte.KEINE
	for z: Vector2i in bauten:
		if str(bauten[z]) == "schwein":
			sz = z
	if sz == Karte.KEINE or karte.pfad.is_empty():
		return false
	var ziel := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			ziel[sz + Vector2i(dx, dy)] = true
	var offen: Array[Vector2i] = []
	var gesehen := {}
	for z: Vector2i in karte.pfad:
		if not gesehen.has(z):
			gesehen[z] = true
			offen.append(z)
	while not offen.is_empty():
		var z: Vector2i = offen.pop_back()
		if ziel.has(z):
			return false
		for n: Vector2i in [z + Vector2i.LEFT, z + Vector2i.RIGHT, z + Vector2i.UP, z + Vector2i.DOWN]:
			if not gesehen.has(n) and karte.ist_frei(n):
				gesehen[n] = true
				offen.append(n)
	return true


## Was das Sparschwein am nächsten Rundenende an Zins bringt (beim heutigen Betrag).
func schwein_naechste() -> int:
	return roundi(schwein * schwein_zins())


func lohn_mal(a: Dictionary = {}) -> float:
	var f := 1.0 + 0.25 * int(perks.get("grosskunde", 0)) + 0.2 * mini(2, int(perks.get("trinkgeld", 0)))
	f += Werte.PAUL_PROVISION * int(perks.get("provision", 0)) * serie
	if not a.is_empty():
		var kat := Auftraege.kategorie(a)
		for kid: String in Werte.PAUL_KOMBIS:
			var teile: Array = Werte.PAUL_KOMBIS[kid]["teile"]
			if teile.has("kat:" + kat) and int(perks.get(str(teile[0]), 0)) > 0:
				f += 0.5   # Kombi Perk × Kategorie
		if kat == "umbau" and kombi("abrisskolonne"):
			f *= 2.0
	return f


## Lohn eines erfüllten Auftrags (aus Auftraege._zahle): Perks und Kombis, Vorschuss abziehen, Bauchtasche III verzinst,
## Bauplan-Rucksack III erstattet beim ersten Bau-Auftrag der Runde die Ausgaben der Bauphase.
func lohn(lauf: Dictionary, a: Dictionary, b: int) -> int:
	b = roundi(b * lohn_mal(a))
	if int(perks.get("trinkgeld", 0)) >= 3 and int(spiel.budget) > 0:
		b += roundi(b * float(Werte.zinsen(int(spiel.budget), int(spiel.welle))) / float(spiel.budget))
	if lauf.has("vorschuss") and int(perks.get("vorkasse", 0)) < 3 and not kombi("vorzugskunde"):
		b = maxi(0, b - int(lauf["vorschuss"]))
	var auftrag: Dictionary = spiel.auftrag
	if int(perks.get("grossbaustelle", 0)) >= 3 and Auftraege.kategorie(a) == "bau" and not bool(auftrag.get("erstattet", false)):
		auftrag["erstattet"] = true
		var aus := int((auftrag.get("zaehler", {}) as Dictionary).get("ausgaben", 0))
		if aus > 0:
			b += aus
			spiel.melde(tr("Bauplan-Rucksack: die Bauphase ist erstattet (+%d).") % aus, 4.0, "geld")
	return b


## Ein Auftrag ist erfüllt: Marken, Stempel, ggf. Beförderung.
func erfuellt(a: Dictionary) -> void:
	marken += int(Werte.PAUL_MARKEN[clampi(int(a["stufe"]), 0, 3)])
	serie += 1
	runde_erfuellt += 1
	tafel.stempel(tr("ERLEDIGT"), Color("257c4e"), false, int(a["stufe"]), tr(str(a.get("name", ""))))
	_befoerdern()


func verfehlt(a: Dictionary) -> void:
	serie = serie / 2 if int(perks.get("provision", 0)) >= 3 else 0
	tafel.stempel(tr("VERFEHLT"), Color("c8322e"), true, int(a.get("stufe", 0)), tr(str(a.get("name", ""))))


func marken_ziel() -> int:
	return marken_ziel_fuer(stufe)


static func marken_ziel_fuer(s: int) -> int:
	return int(Werte.PAUL_BEFOERDERUNG[mini(s, Werte.PAUL_BEFOERDERUNG.size() - 1)]) + 2 * maxi(0, s - Werte.PAUL_BEFOERDERUNG.size() + 1)


## Marken insgesamt seit Rundenbeginn der Partie (für die Stempelkarte).
func marken_gesamt() -> int:
	var n := marken
	for i in stufe:
		n += marken_ziel_fuer(i)
	return n


## Karriere-Titel je Stufe (nur Anzeige). Nach dem letzten zählt er weiter („Großinvestor 2“ …).
const TITEL := ["Praktikant", "Azubi", "Werkstudent", "Sachbearbeiter", "Teamleiter", "Abteilungsleiter", "Bereichsleiter",
	"Direktor", "Vorstand", "CEO", "Aufsichtsrat", "Großinvestor"]


static func titel(s: int) -> String:
	if s < TITEL.size():
		return TranslationServer.translate(TITEL[s])
	return "%s %d" % [TranslationServer.translate(TITEL[-1]), s - TITEL.size() + 2]


func _befoerdern() -> void:
	while marken >= marken_ziel():
		marken -= marken_ziel()
		stufe += 1
		perk_offen += 1
	if perk_offen > 0 and perk_angebot.is_empty():
		_perks_ziehen()
		if spiel.phase == BAU and not tafel.offen():
			tafel.perks_auf()


func _perks_ziehen() -> void:
	var alle := PERKS.keys()
	alle.shuffle()
	perk_angebot = alle.slice(0, 3)


func perk_waehlen(id: String) -> void:
	if not perk_angebot.has(id) or perk_offen <= 0:
		return
	var kombis_vorher := _kombis_an()
	perks[id] = int(perks.get(id, 0)) + 1
	perk_offen -= 1
	perk_angebot = []
	match id:
		"zinseszins":
			Werte.PAUL_ZINS_PLUS = 0.03 * int(perks[id])
		"versicherung":
			spiel.leben = mini(max_leben(), int(spiel.leben) + 2)   # hebt auch den Höchstwert (10 → 12)
		"abrissprofi":
			Werte.PAUL_ERSTATTUNG_PLUS = abriss_plus()
	spiel.melde(tr("Beförderung: %s.") % tr(str(PERKS[id]["name"])), 4.0, "geld")
	for kid: String in _kombis_an():   # Kombinationen werden entdeckt, nicht vorher verraten
		if not kombis_vorher.has(kid):
			var kd: Dictionary = Werte.PAUL_KOMBIS[kid]
			tafel.stempel(tr("KOMBI!"), Color("c9952e"), false, 2, tr(str(kd["name"])))
			spiel.melde(tr("Kombi entdeckt – %s: %s") % [tr(str(kd["name"])), tr(str(kd["text"]))], 7.0, "geld")
	if perk_offen > 0:
		_perks_ziehen()


func _kombis_an() -> Array:
	return Werte.PAUL_KOMBIS.keys().filter(func(kid: String) -> bool: return kombi(kid))


## Abrissprofi: Prozentpunkte auf die Abriss-Erstattung (Werte.erstattung), höchstens bis 100 %.
func abriss_plus() -> float:
	return float(Werte.PAUL_ABRISS_PLUS[clampi(int(perks.get("abrissprofi", 0)), 0, 3)])


## Höchstwert der Leben – Start-Leben, Lebensversicherung hebt ihn je Stufe um 2.
func max_leben() -> int:
	return Werte.start_leben() + 2 * int(perks.get("versicherung", 0))


## Schwarzarbeit – von jedem Baupreis kommt ein Teil sofort bar zurück (main._merke_bezahlt). Gibt den
## Rabatt zurück (zählt nicht als bezahlt: Abriss erstattet nur, was wirklich gezahlt wurde).
func schwarz_rabatt(betrag: int) -> int:
	var n := int(perks.get("schwarzarbeit", 0))
	if n <= 0 or betrag <= 0:
		return 0
	var r := roundi(betrag * 0.1 * n)
	spiel.budget += r
	return r


## Was ein Teil auf Stufe `n` genau bringt (Perk-Karte, Outfit-Leiste) – statt „trägt er schon – stärker“.
func stufen_text(id: String, n: int) -> String:
	var r := "I".repeat(n)
	match id:
		"zinseszins":
			return tr("Stufe %s: Zinssätze +%d Punkte (statt +%d).") % [r, 3 * n, 3 * (n - 1)]
		"goldkugeln":
			return tr("Stufe %s: Goldene Munition ×%s.") % [r, Sprache.komma(String.num(1.0 + 0.5 * n, 1))]
		"grosskunde":
			return tr("Stufe %s: Aufträge zahlen +%d %% Gold.") % [r, 25 * n]
		"werbedeal":
			return tr("Stufe %s: %d Karten mehr im Koffer.") % [r, n]
		"glueckspilz":
			return tr("Stufe %s: seltene Karten noch öfter.") % r
		"schwarzarbeit":
			return tr("Stufe %s: %d %% jedes Baupreises zurück.") % [r, 10 * n]
		"grossbaustelle":
			if n >= 3:
				return tr("Stufe %s: %d Gratis-Erdwälle, ein Auftrag mehr, und der erste erfüllte Bau-Auftrag der Runde erstattet alle Ausgaben der Bauphase.") % [r, 3 * n]
			return tr("Stufe %s: %d Gratis-Erdwälle je Bauphase, ein Auftrag mehr zur Wahl.") % [r, 3 * n]
		"mischmeister":
			return tr("Stufe %s: gratis mischen, neu Gemischtes noch öfter selten.") % r
		"trinkgeld":
			if n >= 3:
				return tr("Stufe %s: Aufträge +40 %%, und jeder Lohn verzinst sich sofort mit deinem Zinssatz.") % r
			return tr("Stufe %s: Aufträge zahlen +%d %%, Kleingeld doppelt.") % [r, 20 * n]
		"koffertraeger":
			return tr("Stufe %s: Münzregen +%d %%, %d Münzen mehr.") % [r, 30 * n, 2 * n]
		"steuertrick":
			if n >= 3:
				return tr("Stufe %s: Beim Neu mischen wählst du die Seltenheit der Akten.") % r
			return tr("Stufe %s: die ganze Plünderung kommt am Rundenende zurück.") % r
		"versicherung":
			return tr("Stufe %s: noch einmal +2 Leben, Höchstwert dann %d.") % [r, Werte.start_leben() + 2 * n]
		"kettenwette":
			return tr("Stufe %s: %d Akten mehr in der Kette.") % [r, n]
		"provision":
			if n >= 3:
				return tr("Stufe %s: +%d %% je Auftrag der Serie; ein verfehlter halbiert die Serie nur.") % [r, roundi(Werte.PAUL_PROVISION * n * 100.0)]
			return tr("Stufe %s: +%d %% je Auftrag der Serie.") % [r, roundi(Werte.PAUL_PROVISION * n * 100.0)]
		"dividende":
			return tr("Stufe %s: +%d %% des Budgets je erfülltem Auftrag.") % [r, roundi(Werte.PAUL_DIVIDENDE * n * 100.0)]
		"abrissprofi":
			if n >= 3:
				return tr("Stufe %s: Abriss erstattet alles, und jeder Abriss zählt für Aufträge doppelt.") % r
			return tr("Stufe %s: Abriss erstattet +%d Prozentpunkte.") % [r, roundi(float(Werte.PAUL_ABRISS_PLUS[n]) * 100.0)]
		"vorkasse":
			if n >= 3:
				return tr("Stufe %s: %d %% Vorschuss, und er wird vom Lohn nicht abgezogen.") % [r, roundi(float(Werte.PAUL_VORKASSE[n - 1]) * 100.0)]
			return tr("Stufe %s: %d %% des Lohns als Vorschuss.") % [r, roundi(float(Werte.PAUL_VORKASSE[n - 1]) * 100.0)]
	return tr("Stufe %s.") % r


func karten_zahl() -> int:
	return Werte.PAUL_KARTEN + int(perks.get("werbedeal", 0))


func misch_preis() -> int:
	if int(perks.get("mischmeister", 0)) > 0 and misch_zahl == 0:
		return 0
	var preis := int(Werte.PAUL_MISCHEN[0]) + int(Werte.PAUL_MISCHEN[1]) * int(spiel.welle)
	if wahl_rest <= 0 and kette_offen():   # Kette verlängern: jedes Glied teurer
		preis *= 1 + misch_zahl
	return preis / 2 if kombi("vertreter") else preis


## Kettenwette mit Mischmeister: nach der letzten Akte verlängert Neu mischen die Kette um ein Glied, beliebig oft.
func kette_offen() -> bool:
	return bool((spiel.auftrag as Dictionary).get("kette", false)) and int(perks.get("kettenwette", 0)) > 0 and int(perks.get("mischmeister", 0)) > 0


func _mischen(nur_stufe: int = -1) -> void:
	var ohne: Array = str(spiel.auftrag_letzter).split(",", false)
	for l: Dictionary in (spiel.auftrag["liste"] as Array):
		ohne.append(str(l["id"]))
	var glueck := float(perks.get("glueckspilz", 0)) + (0.5 * int(perks.get("mischmeister", 0)) if misch_zahl > 0 else 0.0)   # Mischmeister
	if nur_stufe < 0 and misch_zahl > 0 and not vorschau.is_empty():   # Steuertrick: es kommt, was die Sonnenbrille zeigte
		angebot = vorschau
	else:
		angebot = Auftraege.angebot(spiel, karten_zahl(), ohne, glueck, nur_stufe)
	vorschau = []
	if int(perks.get("steuertrick", 0)) > 0:
		var ohne2 := ohne.duplicate()
		for l: Dictionary in angebot:
			ohne2.append(str(l["id"]))
		vorschau = Auftraege.angebot(spiel, karten_zahl(), ohne2, float(perks.get("glueckspilz", 0)) + 0.5 * int(perks.get("mischmeister", 0)))
	# Ab und zu liegt der Anfang eines Strangs im Koffer (nur, wenn keiner läuft; nur beim ersten Mischen der
	# Bauphase – Neu mischen würfelt keinen Strang herbei)
	if strang.is_empty() and misch_zahl == 0 and int(spiel.welle) >= Werte.PAUL_STRANG_AB and not angebot.is_empty() and Zufall.f() < Werte.PAUL_STRANG_CHANCE:
		var ids := Auftraege.STRAENGE.keys()
		ids.shuffle()
		for id: String in ids:
			var lauf := Auftraege.strang_karte(spiel, id, 0)
			if not lauf.is_empty() and not ohne.has(str(lauf["id"])) and not angebot.any(func(l: Dictionary) -> bool: return str(l["id"]) == str(lauf["id"])):
				angebot[angebot.size() - 1] = lauf
				break


## Läuft ein Strang und ist das letzte Kapitel erfüllt, liegt das nächste als Akte mit Band im Koffer – zur Wahl
## wie die anderen (9.12., Paul: vorher lag es ohne Wahl bei und verwirrte). Aufträge gelten nur für ihre Runde:
## bleibt das Kapitel liegen, reißt der Strang ab.
func _strang_weiter(neu_gemischt: bool = false) -> void:
	if strang.is_empty() or not bool(strang.get("weiter", false)) or angebot.is_empty():
		return
	var name_ := tr(str(Auftraege.STRAENGE[str(strang["id"])]["name"]))
	if not neu_gemischt:
		if int(strang.get("warten", 0)) >= 1:
			spiel.melde(tr("Strang %s abgerissen – das Kapitel blieb zu lange liegen.") % name_, 5.0)
			strang = {}
			return
		strang["warten"] = int(strang.get("warten", 0)) + 1
	var lauf := Auftraege.strang_karte(spiel, str(strang["id"]), int(strang["kapitel"]))
	if lauf.is_empty():
		spiel.melde(tr("Strang %s: das nächste Kapitel wartet, bis es machbar ist.") % name_, 5.0)
		strang["warten"] = maxi(0, int(strang.get("warten", 0)) - 1)
		return
	angebot = angebot.filter(func(l: Dictionary) -> bool: return str(l["id"]) != str(lauf["id"]))
	if angebot.size() >= karten_zahl():
		angebot[angebot.size() - 1] = lauf
	else:
		angebot.append(lauf)
	if not neu_gemischt:
		spiel.melde(tr("Strang %s – Kapitel %d/%d liegt im Koffer.") % [name_, int(strang["kapitel"]) + 1, strang_laenge()], 5.0, "geld")


func strang_laenge() -> int:
	return (Auftraege.STRAENGE.get(str(strang.get("id", "")), {"kapitel": []})["kapitel"] as Array).size()


## Ein Strang-Kapitel ist entschieden (aus Auftraege.pruefe). Gibt einen Zusatz für die Meldung zurück.
func strang_kapitel(lauf: Dictionary, ok: bool) -> String:
	var id := str(lauf.get("strang", ""))
	var st: Dictionary = Auftraege.STRAENGE.get(id, {})
	if st.is_empty():
		return ""
	var k := int(lauf.get("kapitel", 0))
	var name_ := tr(str(st["name"]))
	if not ok:
		strang = {}
		spiel.melde(tr("Strang %s abgerissen.") % name_, 5.0)
		return ""
	if k + 1 < (st["kapitel"] as Array).size():
		strang = {"id": id, "kapitel": k + 1, "weiter": true}
		return tr("Strang %s: Kapitel %d/%d geschafft") % [name_, k + 1, (st["kapitel"] as Array).size()]
	# Finale
	strang = {}
	var f: Dictionary = st["finale"]
	var s: Dictionary = f.get("sach", {})
	if s.has("fabrik"):
		spiel.gratis_fabriken += int(s["fabrik"])
	if s.has("waelle"):
		spiel.freie_waelle += int(s["waelle"])
	if s.has("leben"):
		spiel.leben = mini(max_leben(), int(spiel.leben) + int(s["leben"]))
	marken += int(f.get("marken", 0))
	tafel.stempel(tr("GESCHAFFT"), Color("c9952e"), false, 3, name_)
	_befoerdern()
	return tr("Strang %s geschafft: %s, +%d Marken") % [name_, Auftraege.sach_text({"sach": s}), int(f.get("marken", 0))]


## `nur_stufe` ≥ 0: Steuertrick III wählt die Seltenheit (0 Leicht … 3 Wahnsinn).
func neu_mischen(nur_stufe: int = -1) -> String:
	if angebot.is_empty() or (wahl_rest <= 0 and not kette_offen()):
		return ""
	var preis := misch_preis()
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget zum Mischen.")
	spiel.budget -= preis
	if wahl_rest <= 0:   # Kette verlängert
		wahl_rest = 1
		spiel.melde(tr("Kette verlängert: ein Glied mehr (×%s, wenn alle klappen).") % Sprache.komma(String.num(Auftraege.kette_faktor(Auftraege.kette_glieder(spiel.auftrag) + 1), 1)), 3.0, "geld")
	misch_zahl += 1
	_mischen(nur_stufe)
	_strang_weiter(true)   # das Strang-Kapitel bleibt im Koffer
	return ""


## Karte `i` aus dem Koffer nehmen.
func karte_nehmen(i: int) -> void:
	if i < 0 or i >= angebot.size() or wahl_rest <= 0 or (spiel.auftrag as Dictionary).is_empty():
		return
	var lauf: Dictionary = angebot[i]
	(spiel.auftrag["liste"] as Array).append(lauf)
	if lauf.has("strang"):   # Strang beginnt bzw. das nächste Kapitel ist genommen
		strang = {"id": str(lauf["strang"]), "kapitel": int(lauf.get("kapitel", 0)), "weiter": false}
	angebot.remove_at(i)
	wahl_rest -= 1
	var vk := int(perks.get("vorkasse", 0))
	if vk > 0:   # Vorkasse: ein Teil des Lohns sofort
		var v := roundi(int(lauf["budget"]) * lohn_mal(Auftraege.eintrag(str(lauf["id"]))) * float(Werte.PAUL_VORKASSE[mini(vk, 3) - 1]))
		lauf["vorschuss"] = v
		spiel.budget += v
		PaulGeldflug.zeige(spiel, v)
	if wahl_rest <= 0 and not kette_offen():
		angebot.clear()


## Koffer zu, ohne die Kette weiter zu verlängern.
func kette_schliessen() -> void:
	angebot.clear()


## [R] der Figur: beide Checkpoints wieder eigen, die Beute der Runde ist weg. Gibt die Zahl der geholten zurück.
func reality_shift() -> int:
	var n := 0
	for i in karte.cp_feind.size():
		if karte.cp_feind[i]:
			karte.cp_feind[i] = false
			karte.cp_fortschritt[i] = 0.0
			n += 1
	if n > 0:
		karte.aktualisiere_pfad()
	spiel.beute = 0
	spiel.effekte.flaeche(spiel.kommandant.position, Werte.ZELLE * 3.0, Color("c21dc1"))
	return n


# ------------------------------------------------------------------ Kleingeld

func muenze_aufheben(p: Vector2, weite: float) -> bool:
	var genommen := false
	for m: Dictionary in muenzen:
		if float(m["rest"]) > 0.0 and (m["p"] as Vector2).distance_to(p) <= weite:
			m["rest"] = 0.0
			spiel.beute += int(m["wert"])
			Ton.am_ort(spiel, "paul_muenzen", p, "ui-klick")
			genommen = true
	return genommen


func naechste_muenze(p: Vector2, weite: float) -> Vector2:
	var beste := Vector2.INF
	for m: Dictionary in muenzen:
		var q: Vector2 = m["p"]
		if float(m["rest"]) > 0.0 and q.distance_to(p) <= weite and q.distance_to(p) < beste.distance_to(p):
			beste = q
	return beste


func _muenze() -> Texture2D:
	if _muenz_tex == null:
		var im := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		for y in 8:
			for x in 8:
				var d := Vector2(x - 3.5, y - 3.5).length()
				if d <= 3.6:
					im.set_pixel(x, y, Color("7a5418") if d > 2.8 else (Color("ffd66b") if x + y < 6 else Color("c9952e")))
		_muenz_tex = ImageTexture.create_from_image(im)
	return _muenz_tex


# ------------------------------------------------------------------ Pauls Laden

func laden_offen() -> bool:
	return spiel.kommandant != null and spiel.kommandant.kit is FigurPaul


## [8] bzw. Klick auf Pauls Bild, wenn die Figur schon da ist: Werkzeug „Pauls Bauten“ – die Kärtchenleiste geht auf
## (ist ein Bau gewählt: neu wählen; ist sie offen: weg). true = übernommen.
func taste_8() -> bool:
	if not laden_offen():
		return false
	if spiel.phase != BAU:
		spiel.melde(tr("Pauls Laden hat nur in der Bauphase offen."), 3.0)
		return true
	if wahl:
		werkzeug_aus()
		return true
	spiel.werkzeug = Karte.FREI
	tafel.zu()
	gewaehlt = Karte.KEINE
	platzieren = ""
	wahl = true
	return true


## Werkzeug „Pauls Bauten“ ablegen (Rechtsklick, Esc, anderes Werkzeug).
func werkzeug_aus() -> void:
	wahl = false
	platzieren = ""


## Ist das Werkzeug „Pauls Bauten“ gerade in der Hand (Leiste offen oder ein Bau an der Maus)?
func bauten_werkzeug() -> bool:
	return wahl or (platzieren != "" and platzieren != "glitzer")


## Was die Leiste über der Konsole zeigt: "wahl" (Kärtchen), "wirkung" (angeklickter Bau) oder "".
func leiste_modus() -> String:
	if wahl and spiel.phase == BAU:
		return "wahl"
	if str(bauten.get(gewaehlt, "")) in ["inkasso", "maut"]:
		return "wirkung"
	return ""


## Zeilen der Wirkung eines angeklickten Baus: Name und Stufe, eine Zeile Wirkung (Werte aus den Tabellen), die
## Bilanz der Runde (im Kampf die laufende, sonst die letzte) und in der Bauphase der Abriss-Hinweis.
func wirkung_zeilen(z: Vector2i) -> Array:
	var art := str(bauten.get(z, ""))
	if art == "":
		return []
	var bs := bau_stufe(art)
	var zeilen: Array = ["%s  ·  %s" % [bau_name(art), tr("Stufe %d von 3") % bs]]
	if art == "inkasso":
		zeilen.append(tr("Prämie +%d %% für Gegner, die hier fallen · wer hier durchlief, plündert nichts") % roundi(float(Werte.PAUL_INKASSO[bs - 1][1]) * 100.0))
	elif art == "maut":
		var gold := int(Werte.PAUL_MAUT[bs - 1]) * (2 if kombi("abzocker") else 1)
		var jeder := int(Werte.PAUL_MAUT_SCHRANKE[bs - 1])
		zeilen.append(tr("%d Gold je Gegner (Elite ×5) · jeder %d. bleibt 1 s stehen") % [gold, jeder] if jeder > 0 else tr("%d Gold je Gegner (Elite ×5)") % gold)
	var kampf: bool = spiel.phase == KAMPF
	var b: Dictionary = (bilanz if kampf else bilanz_alt).get(z, {})
	if not kampf and not bilanz_alt.has(z) and bilanz_alt.is_empty():
		zeilen.append(tr("Bilanz: nach der nächsten Runde"))
	elif art == "maut":
		zeilen.append((tr("diese Runde: %d Gegner, +%d Gold") if kampf else tr("letzte Runde: %d Gegner, +%d Gold")) % [int(b.get("n", 0)), int(b.get("gold", 0))])
	else:
		zeilen.append((tr("diese Runde: %d gepfändet, +%d Prämie") if kampf else tr("letzte Runde: %d gepfändet, +%d Prämie")) % [int(b.get("n", 0)), int(b.get("gold", 0))])
	if not kampf:
		zeilen.append(tr("Rechtsklick auf den Bau: abreißen (halber Preis)."))
	return zeilen


func laden_waehlen(art: String) -> void:
	if bauten.values().has(art):
		spiel.melde(tr("%s steht schon – je Bau nur einer.") % tr(str(Werte.PAUL_LADEN[art]["name"])), 3.0)
		return
	if int(spiel.budget) < int(Werte.PAUL_LADEN[art]["preis"]):
		spiel.melde(tr("Nicht genug Budget."), 2.5)
		return
	platzieren = art
	wahl = false
	tafel.zu()
	spiel.melde(tr("%s: auf ein freies Feld oder einen freien Erdwall klicken – Paul läuft hin und baut selbst (Rechtsklick bricht ab).") % tr(str(Werte.PAUL_LADEN[art]["name"])), 5.0)


func belegt(z: Vector2i) -> bool:
	return bauten.has(z)


func _setzen(z: Vector2i) -> String:
	if platzieren == "glitzer":
		return _glitzer_setzen(z)
	var grund := bau_grund(z, platzieren)
	if grund != "":
		return grund
	var preis := int(Werte.PAUL_LADEN[platzieren]["preis"])
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget.")
	# Pauls Bauten baut nur Paul selbst – er läuft hin; bezahlt wird, wenn der Bau steht
	var fig := figur()
	if fig == null:
		return tr("Pauls Bauten baut nur Paul selbst – erst die Figur aufstellen ([8]).")
	grund = fig.bau_auftrag(z, platzieren)
	if grund != "":
		return grund
	var name_ := tr(str(Werte.PAUL_LADEN[platzieren]["name"]))
	platzieren = ""
	return tr("Paul macht sich auf den Weg: %s.") % name_


## Darf `art` auf `z` stehen? "" = ja, sonst der Grund. Ein freier Erdwall (ohne Stellung, Turm, Tor) oder ein freies
## Bodenfeld – dort wie eine Fabrik (bebaubar, nicht in Zone, Checkpoint, HQ), und der Gegnerweg darf nicht ganz zu sein.
func bau_grund(z: Vector2i, _art: String) -> String:
	if not karte.in_karte(z):
		return tr("Hier ist kein Platz.")
	if bauten.has(z):
		return tr("Dort steht ein Bau aus Pauls Laden.")
	if karte.inhalt(z) == Karte.WALL:
		if karte.ausbau.has(z) or karte.posten.has(z):
			return tr("Pauls Bauten brauchen ein freies Feld oder einen freien Erdwall (ohne Stellung, Turm, Tor).")
		return ""
	if not karte.ist_bebaubar(z) or karte.hindernis.has(z):
		return tr("Pauls Bauten brauchen ein freies Feld oder einen freien Erdwall (ohne Stellung, Turm, Tor).")
	if not _weg_bleibt(z):
		return tr("Hier würde der Bau den Gegnerweg ganz versperren.")
	return ""


## Bleibt der Weg der Gegner (und jeder Nebenweg) bis zum HQ offen, wenn `z` gesperrt ist? Ein unerreichbarer
## Abschnitt fehlt in der Route (sie springt zum nächsten Checkpoint) – darum lückenlos prüfen, nicht nur das Ende.
func _weg_bleibt(z: Vector2i) -> bool:
	karte.setze_sperre(z, true)
	var ziel := karte.ziel_zelle(karte.checkpoints.size())
	var ok := true
	for weg: Array in [karte.pfad] + karte.neben_pfade:
		if weg.is_empty() or weg[-1] != ziel:
			ok = false
		for i in range(1, weg.size()):
			if (weg[i] - weg[i - 1]).length_squared() != 1:
				ok = false
	karte.setze_sperre(z, false)
	return ok


## Ort des Bild-Trägers eines Baus (die HD-Ansicht nimmt Ort und Höhe – Wall oder Boden – von ihm).
func bild_ort(z: Vector2i) -> Vector2:
	return karte.mitte(z) + Vector2(0, 8)


## Wirkkreis eines Baus in Pixeln (0 = keiner): Inkasso-Umkreis, Maut-Weite, Plünderkreis des Sparschweins.
func wirk_weite(art: String) -> float:
	match art:
		"inkasso":
			return float(Werte.PAUL_INKASSO[bau_stufe("inkasso") - 1][0]) * Werte.ZELLE
		"maut":
			return Werte.PAUL_MAUT_WEITE * Werte.ZELLE
		"schwein":
			return SCHWEIN_WEITE * Werte.ZELLE
	return 0.0


const SCHWEIN_WEITE := 1.5   # Felder: so nah plündern Gegner das Sparschwein


func figur() -> FigurPaul:
	if spiel.kommandant != null and is_instance_valid(spiel.kommandant) and spiel.kommandant.kit is FigurPaul:
		return spiel.kommandant.kit as FigurPaul
	return null


## Paul ist am Erdwall angekommen und hat gebaut (figur_paul.gd).
func bau_fertig(z: Vector2i, art: String) -> String:
	if bau_grund(z, art) != "":
		return tr("Der Platz ist nicht mehr frei – Paul packt wieder ein.")
	if bauten.values().has(art):
		return tr("%s steht schon – je Bau nur einer.") % tr(str(Werte.PAUL_LADEN[art]["name"]))
	var preis := int(Werte.PAUL_LADEN[art]["preis"])
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget – Paul packt wieder ein.")
	spiel.budget -= preis
	bauten[z] = art
	if karte.inhalt(z) == Karte.FREI:   # auf dem Boden: ein Hindernis wie eine Fabrik, aber niemand greift es an
		boden[z] = true
		karte.setze_sperre(z, true)
	_bild(z)
	Ton.am_ort(spiel, "paul_kasse", karte.mitte(z), "ui-klick")
	spiel.effekte.flaeche(karte.mitte(z), Werte.ZELLE * 0.6, Color("ffd34d"))
	return tr("%s gebaut.") % tr(str(Werte.PAUL_LADEN[art]["name"]))


func _bild(z: Vector2i) -> void:
	if _bilder.has(z) and is_instance_valid(_bilder[z]):
		return
	var traeger := Node2D.new()   # Ort und Höhe (Wall oder Boden) für die HD-Ansicht
	traeger.position = bild_ort(z)
	var s := Sprite2D.new()
	s.texture = bau_bild(str(bauten[z]))
	s.offset = BILD_VERSATZ
	s.scale = Vector2.ONE * BILD_GROESSE
	traeger.add_child(s)
	spiel.figuren.add_child(traeger)
	_bilder[z] = traeger
	feld_bild.bau_steht(z, traeger, s)


## Bild eines Baus auf der aktuellen Bau-Stufe (paul_x.png, paul_x_2.png, paul_x_3.png; fehlt eins, das darunter).
## Vorgabe Paul: „weiße Flecken“ im Laden – Die Bilder bleiben im Cache – nur in einer lokalen Variable gezeichnet, war die
## Textur beim Zeichnen schon wieder freigegeben, und der Laden zeigte weiße Quadrate.
var _bild_cache := {}

func bau_bild(art: String) -> Texture2D:
	var grund := str(Werte.PAUL_LADEN[art]["bild"])
	var pfad := grund
	for n in range(bau_stufe(art), 1, -1):
		var p := grund.replace(".png", "_%d.png" % n)
		if ResourceLoader.exists(p):
			pfad = p
			break
	if not _bild_cache.has(pfad):
		_bild_cache[pfad] = load(pfad)
	return _bild_cache[pfad]


func _bilder_neu() -> void:
	for z: Vector2i in _bilder.keys():
		if is_instance_valid(_bilder[z]):
			(_bilder[z] as Node).queue_free()
	_bilder.clear()
	_bauten_zeigen()
	for z: Vector2i in bauten:
		spiel.effekte.flaeche(karte.mitte(z), Werte.ZELLE * 0.8, Color("ffd34d"))


func _bauten_zeigen() -> void:
	for z: Vector2i in bauten:
		_bild(z)
	for z: Vector2i in glitzer.keys():
		_glitzer_bild(z)


# ------------------------------------------------------------------ Glitzer (Shiny)

func glitzer_verteilen() -> void:
	if glitzer_frei <= 0:
		return
	platzieren = "glitzer"
	wahl = false
	tafel.zu()
	spiel.melde(tr("Glitzer-Staub (%d): auf einen eigenen Erdwall, eine Stellung oder einen Turm klicken. Rechtsklick: später.") % glitzer_frei, 6.0)


func _glitzer_setzen(z: Vector2i) -> String:
	z = karte.haupt(z)
	if karte.inhalt(z) != Karte.WALL or bauten.has(z):
		return tr("Glitzer-Staub wirkt auf Erdwälle (mit oder ohne Stellung oder Turm).")
	if glitzer.has(z):
		return tr("Der glitzert schon.")
	glitzer[z] = null
	_glitzer_bild(z)
	glitzer_frei -= 1
	Ton.am_ort(spiel, "paul_glitzer", karte.mitte(z), "ui-achievement")
	spiel.effekte.flaeche(karte.mitte(z), Werte.ZELLE * 0.7, Color("ffd66b"))
	if glitzer_frei <= 0:
		platzieren = ""
	return tr("Glitzert! Was darauf steht, macht +%d %% Schaden.") % roundi((Werte.PAUL_GLITZER - 1.0) * 100.0)


func _glitzer_bild(z: Vector2i) -> void:
	if glitzer.get(z) != null and is_instance_valid(glitzer[z]):
		return
	if _glitzer_tex == null:   # kleiner Stern
		var im := Image.create(5, 5, false, Image.FORMAT_RGBA8)
		for i in 5:
			im.set_pixel(2, i, Color("ffd66b"))
			im.set_pixel(i, 2, Color("ffd66b"))
		im.set_pixel(2, 2, Color.WHITE)
		_glitzer_tex = ImageTexture.create_from_image(im)
	var traeger := Node2D.new()
	traeger.position = karte.mitte(z) + Vector2(0, 9)
	for i in 5:
		var s := Sprite2D.new()
		s.texture = _glitzer_tex
		s.offset = [Vector2(-10, -6), Vector2(9, -12), Vector2(-3, -18), Vector2(12, -2), Vector2(-14, -16)][i]
		s.scale = Vector2(3, 3) if i < 2 else Vector2(2, 2)
		traeger.add_child(s)
	spiel.figuren.add_child(traeger)
	glitzer[z] = traeger


# ------------------------------------------------------------------ Kredithai

func kredit_betrag() -> int:
	return maxi(50, roundi(Werte.wellen_bonus(int(spiel.welle)) * float(Werte.PAUL_KREDIT[bau_stufe("kredit") - 1][0]) / 25.0) * 25)


func kredit_nehmen() -> String:
	if not kredit.is_empty():
		return tr("Erst den laufenden Kredit zurückzahlen.")
	if kredit_genommen:
		return tr("Heute schon geliehen.")
	var b := kredit_betrag()
	var schuld := roundi(b * float(Werte.PAUL_KREDIT[bau_stufe("kredit") - 1][1]) / 5.0) * 5
	spiel.budget += b
	kredit = {"schuld": schuld, "faellig": int(spiel.welle) + Werte.PAUL_KREDIT_RUNDEN - 1}
	kredit_genommen = true
	Ton.spiele(spiel, "paul_kasse", 0.0, 0.0, "ui-klick")
	return tr("+%d Gold. Nach Runde %d sind %d fällig – sonst %d Leben weg.") % [b, int(kredit["faellig"]), schuld, Werte.PAUL_KREDIT_STRAFE]


func kredit_zurueck() -> String:
	if kredit.is_empty():
		return ""
	if int(spiel.budget) < int(kredit["schuld"]):
		return tr("Dafür reicht das Budget nicht.")
	spiel.budget -= int(kredit["schuld"])
	kredit = {}
	Ton.spiele(spiel, "paul_kasse", -2.0, 0.0, "ui-klick")
	return tr("Kredit getilgt.")


func _kredit_faellig() -> String:
	var schuld := int(kredit["schuld"])
	kredit = {}
	if int(spiel.budget) >= schuld:
		spiel.budget -= schuld
		return tr("Kredit zurückgezahlt (−%d)") % schuld
	var rest := schuld - int(spiel.budget)
	spiel.budget = 0
	var weg := mini(Werte.PAUL_KREDIT_STRAFE, maxi(0, int(spiel.leben) - 1))
	spiel.leben -= weg
	tafel.stempel(tr("VERFEHLT"), Color("c8322e"), true, 3, tr("Kredithai"))
	return tr("Kredit geplatzt (%d fehlten): Konto leer, %d Leben weg") % [rest, weg]


## Wall weg (Sprenger, Abriss): der Bau ist verloren; das Sparschwein zahlt dann aus.
func _bauten_pruefen() -> void:
	for z: Vector2i in bauten.keys():
		if not boden.has(z) and (karte.inhalt(z) != Karte.WALL or karte.ausbau.has(z)):
			_entfernen(z, true)
	for z: Vector2i in glitzer.keys():
		if karte.inhalt(z) != Karte.WALL:
			if glitzer[z] != null and is_instance_valid(glitzer[z]):
				(glitzer[z] as Node).queue_free()
			glitzer.erase(z)


func _entfernen(z: Vector2i, zerstoert: bool) -> void:
	var art: String = bauten[z]
	bauten.erase(z)
	bau_stufen.erase(art)
	if boden.has(z):
		boden.erase(z)
		karte.setze_sperre(z, false)
	if _bilder.has(z) and is_instance_valid(_bilder[z]):
		(_bilder[z] as Node).queue_free()
	_bilder.erase(z)
	if art == "schwein" and schwein > 0:
		var zurueck := schwein / 2 if zerstoert else schwein
		spiel.budget += zurueck
		spiel.melde(tr("Sparschwein zerbrochen: %d zurück.") % zurueck, 4.0)
		schwein = 0


## Rechtsklick-Abriss eines Laden-Baus (Bauphase): halber Preis zurück. true = übernommen.
## Was in einem Bau steckt: Ladenpreis und die bezahlten Ausbauten.
func bezahlt(art: String) -> int:
	var n := int(Werte.PAUL_LADEN[art]["preis"])
	for st in range(1, bau_stufe(art)):
		n += roundi(int(Werte.PAUL_LADEN[art]["preis"]) * float(Werte.PAUL_AUSBAU[st - 1]) / 5.0) * 5
	return n


func abriss(z: Vector2i) -> bool:
	if not bauten.has(z) or spiel.phase != BAU:
		return false
	spiel.budget += bezahlt(str(bauten[z])) / 2
	_entfernen(z, false)
	return true


## Klick auf einen Laden-Bau. Inkasso und Maut (auch im Kampf): gewählt wie ein Turm – Wirkkreis auf dem Feld und
## die Wirkungszeile über der Konsole, nochmal = abwählen. Kapsel, Kredit, Sparschwein (Bauphase): ihre kleine Tafel
## am Bau, beim Sparschwein dazu der Plünderkreis.
func bau_klick(z: Vector2i) -> bool:
	if not bauten.has(z):
		return false
	var art := str(bauten[z])
	if art in ["inkasso", "maut"]:
		gewaehlt = Karte.KEINE if gewaehlt == z else z
		if spiel.phase == BAU and gewaehlt == z:   # in der Bauphase dazu die Tafel mit dem Ausbau
			tafel.bau_auf(art, z)
		else:
			tafel.zu()
		Ton.spiele(spiel, "ui-klick", -4.0)
		return true
	if spiel.phase != BAU:
		return false
	gewaehlt = z
	tafel.bau_auf(art, z)
	return true


## Kapselautomat – Gratis-Züge je Bauphase (Bau-Stufe, Kombi „Zocker“), danach 40, 80, 160 …; drei Seltenheiten,
## keine Nieten; nach PAUL_KAPSEL_PECH gewöhnlichen in Folge mindestens selten.
func kapsel_gratis_rest() -> int:
	return maxi(0, int(Werte.PAUL_KAPSEL_GRATIS[bau_stufe("kapsel") - 1]) + (1 if kombi("zocker") else 0) - kapsel_zahl)


func kapsel_preis() -> int:
	if kapsel_gratis_rest() > 0:
		return 0
	var bezahlt := kapsel_zahl - int(Werte.PAUL_KAPSEL_GRATIS[bau_stufe("kapsel") - 1]) - (1 if kombi("zocker") else 0)
	return Werte.PAUL_KAPSEL_PREIS * int(pow(2.0, bezahlt))


var kapsel_letzte := 0   # Seltenheit der letzten Kapsel (für die Tafel)

func kapsel_ziehen() -> String:
	var preis := kapsel_preis()
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget.")
	spiel.budget -= preis
	kapsel_zahl += 1
	kapsel_gratis = false
	var gew: Array = (Werte.PAUL_KAPSEL_GEWICHTE[bau_stufe("kapsel") - 1] as Array).duplicate()
	if kapsel_pech >= Werte.PAUL_KAPSEL_PECH:
		gew[0] = 0
	var selten := _gewichtet(gew)
	kapsel_pech = kapsel_pech + 1 if selten == 0 else 0
	kapsel_letzte = selten
	var inhalt: Array = Werte.PAUL_KAPSEL_INHALT[selten]
	var art := str(inhalt[_gewichtet(inhalt.map(func(k: Array) -> int: return int(k[1])))][0])
	var bonus := Werte.wellen_bonus(int(spiel.welle))
	match art:
		"waelle":
			spiel.freie_waelle += 4
			return tr("4 Gratis-Erdwälle!")
		"stellung":
			spiel.freie_stellungen += 1
			return tr("Eine Gratis-Stellung!")
		"kleingeld":
			var g := maxi(20, roundi(bonus * randf_range(0.3, 0.6) / 5.0) * 5)
			spiel.budget += g
			return tr("%d Gold!") % g
		"konfetti":
			buff["konfetti"] = true
			return tr("Konfetti: Die ersten Gegner der nächsten Welle tanzen 2,5 s.")
		"turbo":
			buff["turbo"] = true
			return tr("Turbo: nächste Welle +25 % Schaden!")
		"goldrausch":
			buff["goldrausch"] = true
			return tr("Goldrausch: nächste Welle doppelte Prämien!")
		"marke":
			marken += 1
			_befoerdern()
			return tr("Eine Paul-Marke!")
		"marken2":
			marken += 2
			_befoerdern()
			return tr("Zwei Paul-Marken!")
		"glitzer":
			glitzer_frei += 1
			return tr("Glitzer-Staub! Ein Erdwall glitzert – was darauf steht, macht +%d %% Schaden.") % roundi((Werte.PAUL_GLITZER - 1.0) * 100.0)
		"glitzer3":
			glitzer_frei += 3
			return tr("Dreimal Glitzer-Staub!")
		"leben":
			spiel.leben = mini(max_leben(), int(spiel.leben) + 1)
			return tr("+1 Leben!")
	return ""


func _gewichtet(gew: Array) -> int:
	var summe := 0.0
	for g: Variant in gew:
		summe += float(g)
	var r := randf() * summe
	for i in gew.size():
		r -= float(gew[i])
		if r < 0.0:
			return i
	return gew.size() - 1


func schwein_einzahlen() -> String:
	var rein := int(spiel.budget) / 4
	if rein <= 0:
		return ""
	spiel.budget -= rein
	schwein += rein
	return tr("%d eingezahlt, im Schwein: %d.") % [rein, schwein]


func schwein_abheben() -> String:
	var raus := schwein
	spiel.budget += raus
	schwein = 0
	return tr("%d abgehoben.") % raus


# ------------------------------------------------------------------ jeden Schritt

func _exit_tree() -> void:
	if leiste != null and is_instance_valid(leiste):
		leiste.queue_free()


func _process(_d: float) -> void:
	if leiste == null and spiel.get("_hud") != null:   # Kärtchenleiste im HUD, über der Konsole
		leiste = PaulLeiste.new()
		leiste.paul = self
		leiste.hud = spiel._hud
		spiel._hud.wurzel.add_child(leiste)
	if (wahl or platzieren != "") and int(spiel.werkzeug) != Karte.FREI:
		werkzeug_aus()   # ein anderes Werkzeug ist gewählt
	if gewaehlt != Karte.KEINE and (not bauten.has(gewaehlt) or (not str(bauten[gewaehlt]) in ["inkasso", "maut"] and not tafel.offen())):
		gewaehlt = Karte.KEINE   # Bau weg bzw. seine Tafel zu


func _physics_process(_takt: float) -> void:
	var dt := Werte.sim_schritt()
	for m: Dictionary in muenzen:
		m["rest"] = float(m["rest"]) - dt
		var s: Sprite2D = m["bild"]
		if is_instance_valid(s):
			s.visible = float(m["rest"]) > 1.0 or int(float(m["rest"]) * 8.0) % 2 == 0
			s.offset.y = -6.0 - 2.0 * sin(float(m["rest"]) * 5.0)
			if float(m["rest"]) <= 0.0:
				(m["traeger"] as Node).queue_free()
	muenzen = muenzen.filter(func(m: Dictionary) -> bool: return float(m["rest"]) > 0.0)
	if spiel.phase == KAMPF and bool(buff.get("konfetti", false)) and float(spiel._kampf_sek) < 20.0:   # Konfetti: die ersten Gegner tanzen
		for g: Gegner in spiel.gegner:
			if is_instance_valid(g) and not g._tot and not _konfetti.has(g.get_instance_id()) and not g.elite and not BrakkFortschritt.gross(g):
				_konfetti[g.get_instance_id()] = true
				g.betaeubt = maxf(g.betaeubt, 2.5)
	var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 220.0)
	for z: Vector2i in glitzer:
		if glitzer[z] != null and is_instance_valid(glitzer[z]):
			var i := 0
			for s: Node in (glitzer[z] as Node).get_children():
				(s as Sprite2D).modulate.a = clampf(0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0 + i * 2.1), 0.15, 1.0) * (0.7 + 0.3 * puls)
				i += 1
	if (bauten.is_empty() and glitzer.is_empty()) or spiel.phase != KAMPF:
		return
	_bauten_pruefen()
	for z: Vector2i in bauten:
		var mitte := karte.mitte(z)
		match str(bauten[z]):
			"inkasso":
				var weite := float(Werte.PAUL_INKASSO[bau_stufe("inkasso") - 1][0]) * Werte.ZELLE
				for g: Gegner in spiel.gegner:
					if is_instance_valid(g) and not g._tot and not _gepfaendet.has(g.get_instance_id()) and g.position.distance_to(mitte) <= weite:
						_gepfaendet[g.get_instance_id()] = true
						_bilanz(z, 1, 0)
						feld_bild.pfand(g)
			"maut":
				for g: Gegner in spiel.gegner:
					if is_instance_valid(g) and not g._tot and not g.klon and not _maut.has(g.get_instance_id()) and g.position.distance_to(mitte) <= Werte.PAUL_MAUT_WEITE * Werte.ZELLE:
						_maut[g.get_instance_id()] = true
						_maut_zahl += 1
						var gold := int(Werte.PAUL_MAUT[bau_stufe("maut") - 1]) * (5 if g.elite else 1) * (2 if kombi("abzocker") else 1)
						spiel._praemie_gutschreiben(gold, g.position)
						spiel.effekte.flaeche(g.position, Werte.ZELLE * 0.3, Color("ffd34d"))
						Ton.am_ort(spiel, "paul_muenzen", g.position, "ui-klick")
						_bilanz(z, 1, gold)
						feld_bild.maut_zahlt(z, g.position, gold, g.elite)
						var jeder := int(Werte.PAUL_MAUT_SCHRANKE[bau_stufe("maut") - 1])
						if jeder > 0 and _maut_zahl % jeder == 0 and not g.elite and not BrakkFortschritt.gross(g):
							g.betaeubt = maxf(g.betaeubt, 1.0)   # Schranke
							feld_bild.maut_haelt(z, g)
			"schwein":
				if schwein <= 0:
					continue
				for g: Gegner in spiel.gegner:
					if is_instance_valid(g) and not g._tot and not _gepluendert.has(g.get_instance_id()) and g.position.distance_to(mitte) <= SCHWEIN_WEITE * Werte.ZELLE:
						_gepluendert[g.get_instance_id()] = true
						var weg := maxi(1, roundi(schwein * 0.08))
						schwein -= weg
						spiel.melde(tr("Das Sparschwein wird geplündert: −%d.") % weg, 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE and (tafel.offen() or platzieren != "" or wahl or gewaehlt != Karte.KEINE):
			tafel.zu()
			werkzeug_aus()
			gewaehlt = Karte.KEINE
			get_viewport().set_input_as_handled()
		elif k == KEY_K and spiel.phase == BAU and (not angebot.is_empty() or perk_offen > 0):
			if tafel.offen():
				tafel.zu()
			elif not angebot.is_empty():
				tafel.koffer_auf()
			else:
				tafel.perks_auf(false)
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	var z := karte.zelle_bei(spiel.maus_welt())
	if wahl:   # Leiste offen, aber nichts gewählt: ein Klick ins Feld legt das Werkzeug weg
		werkzeug_aus()
		get_viewport().set_input_as_handled()
		return
	if platzieren == "":   # Klick auf einen Laden-Bau: links Wirkung bzw. Tafel, rechts abreißen
		var mb := event as InputEventMouseButton
		if bauten.has(z) and int(spiel.werkzeug) == Karte.FREI:
			if mb.button_index == MOUSE_BUTTON_LEFT and bau_klick(z):
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and abriss(z):
				spiel.melde(tr("Abgerissen – halber Preis zurück."), 2.5)
				get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			gewaehlt = Karte.KEINE   # Klick woandershin wählt ab (und wirkt sonst wie immer)
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var t := _setzen(z)
		spiel.melde(t, 3.0)
	else:
		platzieren = ""
	get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ Spielstand

func speichern() -> Dictionary:
	var b: Array = []
	for z: Vector2i in bauten:
		b.append([z.x, z.y, bauten[z], 1] if boden.has(z) else [z.x, z.y, bauten[z]])   # 1 = auf dem Boden
	return {"marken": marken, "stufe": stufe, "perks": perks.duplicate(), "perk_offen": perk_offen, "bauten": b, "schwein": schwein,
		"shift": spiel.kommandant != null and spiel.kommandant.kit is FigurPaul and (spiel.kommandant.kit as FigurPaul).shift_genutzt,
		"angebot": angebot.duplicate(true), "wahl_rest": wahl_rest, "strang": strang.duplicate(),
		"kredit": kredit.duplicate(), "glitzer": glitzer.keys().map(func(z: Vector2i) -> Array: return [z.x, z.y]), "glitzer_frei": glitzer_frei, "kapsel_pech": kapsel_pech,
		"bau_stufen": bau_stufen.duplicate(), "serie": serie, "runde_erfuellt": runde_erfuellt}


func laden(d: Dictionary) -> void:
	marken = int(d.get("marken", 0))
	stufe = int(d.get("stufe", 0))
	perks = (d.get("perks", {}) as Dictionary).duplicate() if d.get("perks", {}) is Dictionary else {}
	for id: String in perks.keys():
		perks[id] = int(perks[id])
	perk_offen = int(d.get("perk_offen", 0))
	Werte.PAUL_ZINS_PLUS = 0.03 * int(perks.get("zinseszins", 0))
	schwein = int(d.get("schwein", 0))
	serie = int(d.get("serie", 0))
	runde_erfuellt = int(d.get("runde_erfuellt", 0))
	Werte.PAUL_ERSTATTUNG_PLUS = abriss_plus()
	bau_stufen.clear()
	for art: String in (d.get("bau_stufen", {}) as Dictionary):
		bau_stufen[art] = int(d["bau_stufen"][art])
	for z: Vector2i in boden:
		karte.setze_sperre(z, false)
	bauten.clear()
	boden.clear()
	for e: Variant in d.get("bauten", []):
		bauten[Vector2i(int(e[0]), int(e[1]))] = str(e[2])
		if (e as Array).size() > 3 and int(e[3]) == 1:   # alte Stände: alles auf Erdwällen
			boden[Vector2i(int(e[0]), int(e[1]))] = true
	angebot = d.get("angebot", []) as Array if d.get("angebot", []) is Array else []
	wahl_rest = int(d.get("wahl_rest", 0))
	strang = (d.get("strang", {}) as Dictionary).duplicate() if d.get("strang", {}) is Dictionary else {}
	kredit = (d.get("kredit", {}) as Dictionary).duplicate() if d.get("kredit", {}) is Dictionary else {}
	glitzer.clear()
	for e: Variant in d.get("glitzer", []):
		glitzer[Vector2i(int(e[0]), int(e[1]))] = null
	glitzer_frei = int(d.get("glitzer_frei", 0))
	kapsel_pech = int(d.get("kapsel_pech", 0))
	for z: Vector2i in bauten.keys():   # alte Stände: Bauten, die es nicht mehr gibt
		if not Werte.PAUL_LADEN.has(str(bauten[z])):
			bauten.erase(z)
			boden.erase(z)
	for z: Vector2i in boden:
		karte.setze_sperre(z, true)
	if bool(d.get("shift", false)) and spiel.kommandant != null and spiel.kommandant.kit is FigurPaul:
		(spiel.kommandant.kit as FigurPaul).shift_genutzt = true
	_bauten_zeigen()
	if perk_offen > 0:
		_perks_ziehen()
