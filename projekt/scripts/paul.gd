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
	"zinseszins": {"name": "Zinseszins", "text": "Jeder Zinssatz +3 / +5 / +8 Prozentpunkte; auf Stufe III verzinst sich auch der Auftragslohn der Runde.", "symbol": "%"},
	"goldkugeln": {"name": "Goldene Kugeln", "text": "Goldene Munition wirkt anderthalbfach.", "symbol": "$"},
	"grosskunde": {"name": "Großkunde", "text": "Aufträge zahlen 25 % mehr Gold.", "symbol": "+"},
	"werbedeal": {"name": "Werbedeal", "text": "Eine Karte mehr im Koffer.", "symbol": "K"},
	"glueckspilz": {"name": "Glückspilz", "text": "Schwere und Wahnsinn-Karten kommen öfter.", "symbol": "*"},
	"schwarzarbeit": {"name": "Schwarzarbeit", "text": "Ohne Rechnung: 10 % jedes Baupreises kommen sofort bar zurück.", "symbol": "S"},
	"grossbaustelle": {"name": "Bau-Fokus", "text": "Gratis-Erdwälle je Bauphase; erfüllte Bau- und Umbau-Aufträge erstatten einen Teil der Bauausgaben.", "symbol": "W"},
	"mischmeister": {"name": "Mischmeister", "text": "Einmal je Bauphase gratis neu mischen – und neu Gemischtes ist öfter selten.", "symbol": "M"},
	"trinkgeld": {"name": "Kleinunternehmer", "text": "Mehr Akten je Runde, nur leichte und normale – gleiche leichte stapeln sich.", "symbol": "c"},
	"koffertraeger": {"name": "Außendienst", "text": "Ein Ortstermin im Koffer; steht Paul beim Wellenstart im Zielkreis, zahlt ein Ortsauftrag mehr.", "symbol": "P"},
	"steuertrick": {"name": "Durchblick", "text": "Du siehst im Koffer, was das nächste Mischen bringt.", "symbol": "T"},
	"versicherung": {"name": "Police", "text": "Erfüllte schwere Aufträge geben +1 Leben, Paul darf 2 Leben mehr haben. Police-Akten setzen Leben als Einsatz.", "symbol": "L"},
	"kettenwette": {"name": "Kettenwette", "text": "Eine Akte mehr. Alle Akten der Runde hängen zusammen: Lohn ×1,5 / ×2 / ×3 – nur, wenn alle klappen.", "symbol": "&"},
	"provision": {"name": "Provision", "text": "Jeder erfüllte Auftrag hebt den Lohn aller folgenden um 5 % – bis einer verfehlt wird.", "symbol": "v"},
	"dividende": {"name": "Dividende", "text": "Am Rundenende +2 % deines Budgets je erfülltem Auftrag der Runde, nach der Auszahlung.", "symbol": "D"},
	"abrissprofi": {"name": "Abrissprofi", "text": "Abriss erstattet 10 Prozentpunkte mehr (höchstens 95 %).", "symbol": "A"},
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
var vorschau: Array = []        # Durchblick: was das nächste Mischen bringt
var perk_offen := 0             # noch zu wählende Beförderungen
var perk_angebot: Array = []    # drei Perk-Kennungen zur Wahl
var angebot: Array = []         # Auftragskarten (Format wie Auftraege-Liste)
var depots: Array = []          # Börse: [{"z": Vector2i, "einsatz": Gold, "kurs": Faktor, "kills": Kills der Runde}]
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
var klein_rest := 0             # Kleinunternehmer: so viele leichte oder normale Akten noch dazu
var fest_id := ""               # Durchblick II: diese Akte bleibt beim Neu mischen liegen
var runde_lohn := 0             # Auftragslohn dieser Runde (Golduhr III verzinst ihn)
var richtung_zahl := {}         # Richtung -> erfüllte Akten (Ränge, Mischrichtungen)
var spezial := {}               # Gabelung: Richtung -> gewählte Spezialisierung (id)
var gabel_offen: Array = []     # Richtungen auf Rang II, deren Gabelung noch nicht gewählt ist
var gabel_spaeter: Array = []   # davon vertagt („Später wählen“): kommen nicht mehr von selbst, der Koffer erinnert
var risiko_offen: Array = []    # erfüllte Wahnsinn-Akten mit Risiko: {name, lohn, sach, risiko} – wirken in der nächsten Welle
var risiko_aktiv: Array = []    # … in dieser Welle; Lohn am Rundenende
var _risiko_spawn := 0          # Gegner dieser Welle bisher (für Brocken und Elitetrupp)
var _stat := {"gewaehlt": [], "erfuellt": [], "verfehlt": []}   # TD_STATISTIK: diese Runde
var rucksack_erstattet := false # Bau-Fokus: in dieser Runde schon erstattet
var misch_zahl := 0             # so oft in dieser Bauphase neu gemischt
var gold_faktor := 1.0          # Goldene Munition dieser Welle (Faktor auf eigenen Schaden)
var bauten := {}                # Wall-Zelle -> Laden-Art
var _bilder := {}               # Wall-Zelle -> Sprite2D
var kapsel_gratis := true
var wette := {}                 # {"id", "einsatz", "quote", "text"}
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
	_geguckt.clear()
	_gepfaendet.clear()
	_maut.clear()
	_konfetti.clear()
	runde_erfuellt = 0
	runde_lohn = 0
	rucksack_erstattet = false
	fest_id = ""
	klein_rest = 0
	vorschau = []
	if kombi("bauloewe"):
		glitzer_frei += 1
		spiel.melde(tr("Baulöwe: ein Glitzer-Staub ([8] → Kapselautomat oder Klick im Laden)."), 4.0)
	if int(perks.get("grossbaustelle", 0)) > 0:
		spiel.freie_waelle += Werte.PAUL_RUCKSACK_WAELLE * int(perks["grossbaustelle"])
	if rang("bau") >= 3:
		spiel.freie_waelle += Werte.PAUL_RANG3_WAELLE
	spiel.freie_waelle += int(spez_wert("waelle"))
	_bauten_pruefen()
	angebot = []
	wahl_rest = 0
	_agentur_auftraege()
	if not (spiel.auftrag as Dictionary).is_empty():
		wahl_rest = 2 if int(spiel.welle) >= Werte.PAUL_ZWEI_AB else 1
		var kl := int(perks.get("trinkgeld", 0))
		if kl > 0 and Werte.PAUL_KLEINUNTERNEHMER_AN:   # Kleinunternehmer: mehr leichte und normale Akten
			klein_rest = int(Werte.PAUL_KLEIN[mini(kl, 3) - 1])
		if int(perks.get("kettenwette", 0)) > 0:   # eine Akte mehr je Stufe, alle hängen zusammen
			wahl_rest += int(perks["kettenwette"])
			spiel.auftrag["kette"] = true
		_mischen()
		_strang_weiter()
		if OS.get_environment("TD_PAUL_AUTOWAHL") != "":   # Messläufe (Labor): wählt selbst, ohne Tafel
			_autowahl()
			return
	var erster := "koffer" if not angebot.is_empty() else ""   # Reihenfolge: Beförderung, Gabelung, Koffer (PaulTafel.zu)
	if perk_offen > 0 and not perk_angebot.is_empty():
		erster = "perks"
	elif gabel_faellig() != "":
		erster = "gabel"
	if erster == "":
		return
	if tafel.nachlauf.laeuft():   # erst die Stempel der letzten Runde zu Ende zeigen
		tafel.nachlauf.danach(erster)
	else:
		tafel.moment(erster)


## Spielstand geladen: der Koffer kommt nicht neu (die Wahl ist im gesicherten Auftrag).
func nach_laden() -> void:
	_bauten_zeigen()


func welle_beginnt() -> void:
	tafel.zu(false)
	risiko_aktiv = risiko_offen   # das Risiko der erfüllten Wahnsinn-Akten gilt in dieser Welle
	risiko_offen = []
	_risiko_spawn = 0
	for r: Dictionary in risiko_aktiv:
		spiel.melde(tr("Risiko: %s – %s") % [tr(str(r["name"])), tr(str(Auftraege.RISIKO_NAMEN.get(str(r["risiko"]), "")))], 5.0)
	var fig := figur()
	for lauf: Dictionary in ((spiel.auftrag as Dictionary).get("liste", []) as Array):   # Außendienst: steht Paul im Zielkreis?
		if lauf.has("ort") and fig != null:
			lauf["paul_da"] = Auftraege.im_ort(karte, lauf, spiel.kommandant.position)
	platzieren = ""
	wahl = false
	bilanz.clear()
	var schritte := floorf(float(int(spiel.budget) + (depots_wert() if kombi("bling") else 0)) / float(Werte.PAUL_GOLD_SCHRITT))
	gold_faktor = 1.0 + schritte * Werte.PAUL_GOLD_JE * (1.0 + 0.5 * int(perks.get("goldkugeln", 0)))
	if bool(buff.get("turbo", false)):
		gold_faktor *= 1.25
	if gold_faktor > 1.005:
		spiel.melde(tr("Goldene Munition: +%d %% Schaden diese Welle.") % roundi((gold_faktor - 1.0) * 100.0), 4.0, "geld")


## Rundenende (überstanden): Börse, Buffs, Dividende.
func runde_ende(verloren: int, kampf_sek: float) -> void:
	var zeilen: Array = []
	bilanz_alt = bilanz.duplicate(true)
	var b := _boerse_runde()
	if b != "":
		zeilen.append(b)
	buff.clear()
	var div := int(perks.get("dividende", 0))
	if div > 0 and runde_erfuellt > 0:
		var basis := int(spiel.budget) + (depots_wert() if kombi("finanzhai") else 0)
		var d := roundi(basis * float(Werte.PAUL_DIVIDENDE[mini(div, 3) - 1]) * runde_erfuellt)
		spiel.budget += d
		zeilen.append(tr("Dividende +%d (%d Aufträge)") % [d, runde_erfuellt])
	_statistik()
	for r: Dictionary in risiko_aktiv:   # Risiko überstanden: jetzt der Lohn
		spiel.budget += int(r["lohn"])
		Auftraege.sach_geben(spiel, r["sach"])
		zeilen.append(tr("%s +%d (Risiko überstanden)") % [tr(str(r["name"])), int(r["lohn"])])
	risiko_aktiv = []
	if int(perks.get("zinseszins", 0)) >= 3 and runde_lohn > 0 and int(spiel.budget) > 0:   # Golduhr III
		var zl := roundi(runde_lohn * float(Werte.zinsen(int(spiel.budget), int(spiel.welle))) / float(spiel.budget))
		if zl > 0:
			spiel.budget += zl
			zeilen.append(tr("Golduhr: Zins auf den Auftragslohn +%d") % zl)
	if not zeilen.is_empty():
		spiel.melde(tr("Paul: %s.") % " · ".join(PackedStringArray(zeilen)), 6.0, "geld")


## Ein Gegner ist durch: das Konto wird geplündert.
func einbruch(g: Gegner = null) -> void:
	if g != null and _gepfaendet.has(g.get_instance_id()):
		spiel.melde(tr("Gepfändet: keine Plünderung."), 2.0)
		return
	var anteil := Werte.PAUL_PLUENDERUNG
	var weg := roundi(int(spiel.budget) * anteil)
	if weg > 0:
		spiel.budget -= weg
		spiel.melde(tr("Plünderung: Der Durchbruch nimmt %d %% deines Budgets mit (−%d Gold).") % [roundi(anteil * 100.0), weg], 3.0)


## Ein Gegner fällt: eine Münze bleibt liegen (nur mit der Figur auf dem Feld).
func gegner_besiegt(g: Gegner, praemie: int) -> void:
	Auftraege.gegner_tot(spiel, g)   # Zähler je Gegnerart, Elite, Boss, Kartendrittel
	_depot_kill()
	_ort_kill(g.position)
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
			Ton.am_ort(spiel, "paul_inkasso", karte.mitte(ink), "paul_kasse")
	if spiel.kommandant == null or not (spiel.kommandant.kit is FigurPaul) or praemie <= 0:
		return
	var kg: Dictionary = Werte.FIGUR_PAUL["kleingeld"]
	muenze_ablegen(g.position + Vector2(randf_range(-6, 6), randf_range(-4, 4)), maxi(1, roundi(praemie * float(kg["anteil"]) * (2.0 if bool(buff.get("muenzregen", false)) else 1.0))))


## Eine Münze Kleingeld an `p` (besiegter Gegner, Koffer-Wurf).
func muenze_ablegen(p: Vector2, wert: int) -> void:
	var kg: Dictionary = Werte.FIGUR_PAUL["kleingeld"]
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
	Ton.spiele(spiel, "paul_aufstieg", 0.0, 0.0, "ui-fenster-auf")
	for z: Vector2i in bauten:
		if str(bauten[z]) == art:
			feld_bild.ausgebaut(z)
	return tr("Ausgebaut: %s (Stufe %d).") % [bau_name(art), bau_stufe(art)]


## Outfit-Kombination aktiv (beide Teile getragen)?
func kombi(id: String) -> bool:
	for teil: String in Werte.PAUL_KOMBIS[id]["teile"]:
		if teil.begins_with("kat:"):   # Partner ist eine Auftragskategorie: wirkt auf jeden Auftrag dieser Art
			continue
		if teil.begins_with("bau:"):   # Partner ist einer von Pauls Bauten: wirkt, solange er steht
			if not bauten.values().has(teil.trim_prefix("bau:")):
				return false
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
	if t.begins_with("bau:"):
		return Sprache.t(str(Werte.PAUL_LADEN.get(t.trim_prefix("bau:"), {}).get("name", t)))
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


## `mit_spezial` = false: ohne den Bonus der Spezialisierung (Grundlohn auf der Akte).
func lohn_mal(a: Dictionary = {}, mit_spezial: bool = true) -> float:
	var f := 1.0 + 0.25 * int(perks.get("grosskunde", 0))
	f += Werte.PAUL_PROVISION * int(perks.get("provision", 0)) * serie
	if not a.is_empty():
		var kat := Auftraege.kategorie(a)
		for kid: String in Werte.PAUL_KOMBIS:
			var teile: Array = Werte.PAUL_KOMBIS[kid]["teile"]
			if teile.has("kat:" + kat) and int(perks.get(str(teile[0]), 0)) > 0:
				f += 0.5   # Kombi Perk × Kategorie
		if int(a.get("stufe", 0)) == 0 and kombi("franchise"):
			f += 0.5
		f += richtung_bonus(a)
		for s: Dictionary in _spezialisierungen() if mit_spezial else []:   # Gabelung: Lohn-Bonus auf passende Akten
			if s.has("lohn") and _passt(a, str(s.get("filter", ""))):
				f += float(s["lohn"])
		if kat == "umbau" and kombi("abrisskolonne"):
			f *= 2.0
	return f


## Lohn eines erfüllten Auftrags (aus Auftraege._zahle): Perks und Kombis, Außendienst (Paul stand im Zielkreis),
## Vorschuss abziehen, Bau-Fokus erstattet beim ersten Bau- oder Umbau-Auftrag der Runde einen Teil der Bauausgaben.
func lohn(lauf: Dictionary, a: Dictionary, b: int) -> int:
	b = roundi(b * lohn_mal(a))
	var ad := int(perks.get("koffertraeger", 0))
	if ad > 0 and Werte.PAUL_AUSSENDIENST_AN and bool(lauf.get("paul_da", false)):
		b = roundi(b * (1.0 + float(Werte.PAUL_AUSSENDIENST[mini(ad, 3) - 1])))
	if lauf.has("vorschuss") and int(perks.get("vorkasse", 0)) < 3 and not kombi("vorzugskunde"):
		b = maxi(0, b - int(lauf["vorschuss"]))
	var rs := int(perks.get("grossbaustelle", 0))
	var auftrag: Dictionary = spiel.auftrag
	if rs > 0 and Auftraege.kategorie(a) in ["bau", "umbau"] and not rucksack_erstattet:
		var aus := int((auftrag.get("zaehler", {}) as Dictionary).get("ausgaben", 0))
		var zurueck := roundi(aus * float(Werte.PAUL_RUCKSACK[mini(rs, 3) - 1]))
		if zurueck > 0:
			rucksack_erstattet = true
			b += zurueck
			spiel.melde(tr("Bau-Fokus: %d der Bauausgaben zurück.") % zurueck, 4.0, "geld")
	runde_lohn += b
	return b


## Ein Auftrag ist erfüllt: Marken, Stempel, ggf. Beförderung.
func erfuellt(a: Dictionary) -> void:
	marken += int(Werte.PAUL_MARKEN[clampi(int(a["stufe"]), 0, 3)])
	_richtung_zaehlen(a)
	_stat["erfuellt"].append("%s:%d" % [str(a.get("id", "")), int(a.get("stufe", 0))])
	serie += 1
	runde_erfuellt += 1
	if serie >= Erfolge.SERIE_AUFTRAEGE:
		spiel.erfolg("auftragsserie")
	if int(perks.get("versicherung", 0)) > 0 and int(a.get("stufe", 0)) >= 2 and int(spiel.leben) < max_leben():   # Police
		spiel.leben += 1
		spiel.melde(tr("Police: +1 Leben."), 3.0, "geld")
	tafel.stempel(tr("ERLEDIGT"), Color("257c4e"), false, int(a["stufe"]), tr(str(a.get("name", ""))))
	_befoerdern()


# ------------------------------------------------------------------ Richtungen und Ränge

static func richtung(a: Dictionary) -> String:
	if not a.has("bed"):
		return ""
	return "risiko" if str(a.get("art", "")) == "pflicht" else Auftraege.kategorie(a)


## Rang 0–3 in Richtung `r`.
func rang(r: String) -> int:
	if not Werte.PAUL_RICHTUNGEN_AN:
		return 0
	var n := int(richtung_zahl.get(r, 0))
	var rg := 0
	for grenze: int in Werte.PAUL_RAENGE:
		if n >= grenze:
			rg += 1
	return rg


## Richtung mit dem höchsten Rang (bei Gleichstand die mit mehr erfüllten Akten), "" ohne Rang.
func haupt_richtung() -> String:
	var best := ""
	for r: String in Werte.PAUL_RICHTUNGEN:
		if rang(r) > 0 and (best == "" or rang(r) > rang(best) or (rang(r) == rang(best) and int(richtung_zahl.get(r, 0)) > int(richtung_zahl.get(best, 0)))):
			best = r
	return best


## Laufende Mischrichtungen: [[r1, r2, Name], …].
func misch_richtungen() -> Array:
	return Werte.PAUL_MISCH.filter(func(m: Array) -> bool: return rang(str(m[0])) > 0 and rang(str(m[1])) > 0)


func allrounder() -> bool:
	var n := 0
	for r: String in Werte.PAUL_RICHTUNGEN:
		if int(richtung_zahl.get(r, 0)) >= int(Werte.PAUL_ALLROUNDER[1]):
			n += 1
	return Werte.PAUL_RICHTUNGEN_AN and n >= int(Werte.PAUL_ALLROUNDER[0])


## Lohn-Bonus aus Rang, Mischrichtung und Allrounder für Akte `a`.
func richtung_bonus(a: Dictionary) -> float:
	if not Werte.PAUL_RICHTUNGEN_AN:
		return 0.0
	var r := richtung(a)
	var f := 0.0
	if rang(r) > 0:
		f += float(Werte.PAUL_RANG_LOHN[rang(r) - 1])
	if misch_richtungen().any(func(m: Array) -> bool: return m.has(r)):
		f += Werte.PAUL_MISCH_LOHN
	if allrounder():
		f += float(Werte.PAUL_ALLROUNDER[2])
	return f


func _richtung_zaehlen(a: Dictionary) -> void:
	if not Werte.PAUL_RICHTUNGEN_AN:
		return
	var r := richtung(a)
	if r == "":
		return
	var vorher := rang(r)
	var misch_vorher := misch_richtungen().size()
	richtung_zahl[r] = int(richtung_zahl.get(r, 0)) + 1
	if rang(r) > vorher:
		Ton.spiele(spiel, "paul_rang", 0.0, 0.0, "paul_befoerderung")
		spiel.melde(tr("Rang aufgestiegen: %s %s") % [tr(str(Werte.PAUL_RICHTUNGEN[r]["name"])), ["I", "II", "III"][rang(r) - 1]], 4.0, "geld")
	if misch_richtungen().size() > misch_vorher:
		spiel.melde(tr("Mischrichtung: %s") % tr(str(misch_richtungen()[-1][2])), 4.0, "geld")
	if Werte.PAUL_GABELUNG_AN and rang(r) >= 2 and not spezial.has(r) and not gabel_offen.has(r):   # Rang II: Gabelung
		gabel_offen.append(r)
		spiel.melde(tr("%s Rang II: gleich wählst du deine Spezialisierung.") % tr(str(Werte.PAUL_RICHTUNGEN[r]["name"])), 5.0, "geld")
	if rang(r) >= 3:   # Rang III: feste Wirkung beim Erfüllen
		if r == "kampf":
			marken += 1
		elif r == "umbau":
			Werte.PAUL_ERSTATTUNG_PLUS = abriss_plus()
		elif r == "taktik" and int(spiel.leben) < max_leben():
			spiel.leben += 1


## Wahnsinn-Akte mit Risiko erfüllt: Lohn `b` und Sachpreise warten bis nach der nächsten Runde.
func risiko_merken(lauf: Dictionary, a: Dictionary, b: int) -> void:
	risiko_offen.append({"name": str(a["name"]), "lohn": b, "sach": (a.get("sach", {}) as Dictionary).duplicate(), "risiko": str(lauf["risiko"])})


## Ein Gegner der Welle erscheint (main._neuer_gegner): Risiko der Welle anwenden.
func gegner_neu(g: Gegner) -> void:
	if risiko_aktiv.is_empty() or g.klon:
		return
	_risiko_spawn += 1
	var n := _risiko_spawn - Werte.PAUL_RISIKO_AB_GEGNER
	for r: Dictionary in risiko_aktiv:
		match str(r["risiko"]):
			"staerke":
				g.max_leben *= 1.0 + Werte.PAUL_RISIKO_STAERKE
				g.leben = g.max_leben
			"elite":
				if n >= 0 and n < Werte.PAUL_RISIKO_TRUPP and not g.elite:
					g.mache_elite()
			"boss":
				if n == 0:
					if not g.elite:
						g.mache_elite()
					g.max_leben *= Werte.PAUL_RISIKO_BOSS_LEBEN
					g.leben = g.max_leben
					g.scale *= 1.3
					g.set_meta("paul_brocken", true)   # zählt für Boss-Akten, kostet aber nicht die Partie
					spiel.melde(tr("Risiko: Ein Brocken kommt!"), 4.0)


## Gabelung wählen: Spezialisierung `i` (0 oder 1) für Richtung `r`.
func gabel_waehlen(r: String, i: int) -> void:
	if not gabel_offen.has(r) or not Werte.PAUL_GABELUNG.has(r):
		return
	var s: Dictionary = Werte.PAUL_GABELUNG[r][clampi(i, 0, 1)]
	spezial[r] = str(s["id"])
	gabel_offen.erase(r)
	gabel_spaeter.erase(r)
	if s.has("ziel"):   # der Koffer ist schon gemischt: seine Akten bekommen das kleinere Ziel auch
		for lauf: Dictionary in angebot + vorschau:
			var z := PaulGabelBild._kleineres_ziel(lauf, s)
			if not z.is_empty():
				lauf["ziele"][int(z[0])] = float(z[2])
				lauf["ziel_alt"] = z[1]
				lauf["ziel_neu"] = z[2]
	if s.has("abriss"):
		Werte.PAUL_ERSTATTUNG_PLUS = abriss_plus()
	Ton.spiele(spiel, "paul_rang", 0.0, 0.0, "paul_befoerderung")
	spiel.melde(tr("Spezialisierung: %s – %s") % [tr(str(s["name"])), tr(str(s["text"]))], 5.0, "geld")


## Erste offene Gabelung, die noch nicht vertagt ist; sonst "".
func gabel_faellig() -> String:
	for r: String in gabel_offen:
		if not gabel_spaeter.has(r):
			return r
	return ""


## Spezialisierung, die auf Akte `a` (Lauf `lauf`) wirkt – mehr Lohn oder kleineres Ziel; sonst leer.
func spez_auf(lauf: Dictionary, a: Dictionary) -> Dictionary:
	for s: Dictionary in _spezialisierungen():
		if not _passt(a, str(s.get("filter", "-"))):
			continue
		if s.has("lohn") or (s.has("ziel") and lauf.has("ziel_alt")):
			return s
	return {}


## Gewählte Spezialisierungen (Einträge aus PAUL_GABELUNG).
func _spezialisierungen() -> Array:
	var aus: Array = []
	if not Werte.PAUL_GABELUNG_AN:
		return aus
	for r: String in spezial:
		for s: Dictionary in Werte.PAUL_GABELUNG.get(r, []):
			if str(s["id"]) == str(spezial[r]):
				aus.append(s)
	return aus


## Summe eines Spezialisierungs-Werts ("waelle", "abriss", "gold_statt_leben").
func spez_wert(schluessel: String) -> float:
	var n := 0.0
	for s: Dictionary in _spezialisierungen():
		n += float(s.get(schluessel, 0.0))
	return n


## Passt Akte `a` zum Filter einer Spezialisierung?
static func _passt(a: Dictionary, filter: String) -> bool:
	if filter == "pflicht":
		return str(a.get("art", "")) == "pflicht"
	for b: Array in a.get("bed", []):
		var z := str(b[0])
		match filter:
			"leben":
				if z == "leben_verloren":
					return true
			"weg":
				if z == "weg" or z == "besetzt":
					return true
			"budget", "ausgaben":
				if z == filter:
					return true
			_:
				if z.begins_with(filter):
					return true
	return false


## Mindest-Ziel `ziel` von Bedingung `zaehler` in Akte `a` nach den Spezialisierungen (nie unter 1).
func ziel_mal(a: Dictionary, zaehler: String, ziel: float) -> float:
	if ziel <= 1.0:
		return ziel
	for s: Dictionary in _spezialisierungen():
		if s.has("ziel") and _passt({"bed": [[zaehler, 0, "min"]]}, str(s.get("filter", ""))):
			ziel = maxf(1.0, roundf(ziel * float(s["ziel"])))
	return ziel


## Eine Zeile für Koffer und Übersicht: Ränge und Mischrichtung; leer vor der ersten erfüllten Akte.
func rang_zeile() -> String:
	if not Werte.PAUL_RICHTUNGEN_AN or richtung_zahl.is_empty():
		return ""
	var teile: Array = []
	for r: String in Werte.PAUL_RICHTUNGEN:
		var n := int(richtung_zahl.get(r, 0))
		if n > 0:
			var rg := rang(r)
			teile.append("%s %s" % [tr(str(Werte.PAUL_RICHTUNGEN[r]["name"])), ["%d/%d" % [n, int(Werte.PAUL_RAENGE[0])], "I", "II", "III"][rg]])
	var t := " · ".join(PackedStringArray(teile))
	for m: Array in misch_richtungen():
		t += " · " + tr(str(m[2]))
	if allrounder():
		t += " · " + tr("Allrounder")
	return t


func verfehlt(a: Dictionary) -> void:
	_stat["verfehlt"].append("%s:%d" % [str(a.get("id", "")), int(a.get("stufe", 0))])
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
	var alle: Array = PERKS.keys().filter(func(id: String) -> bool: return perk_an(id))
	perk_angebot = []
	while perk_angebot.size() < 3 and not alle.is_empty():
		perk_angebot.append(alle.pop_at(Zufall.ganz_von_bis(0, alle.size() - 1)))


## Abschaltbare Perks (Werte): ausgeschaltet kommen sie nicht mehr in die Wahl; wer sie hat, behält sie.
static func perk_an(id: String) -> bool:
	match id:
		"trinkgeld":
			return Werte.PAUL_KLEINUNTERNEHMER_AN
		"koffertraeger":
			return Werte.PAUL_AUSSENDIENST_AN
		"versicherung":
			return Werte.PAUL_POLICE_AN
	return true


func perk_waehlen(id: String) -> void:
	if not perk_angebot.has(id) or perk_offen <= 0:
		return
	var kombis_vorher := _kombis_an()
	perks[id] = int(perks.get(id, 0)) + 1
	perk_offen -= 1
	perk_angebot = []
	match id:
		"zinseszins":
			Werte.PAUL_ZINS_PLUS = float(Werte.PAUL_ZINS_UHR[mini(int(perks[id]), 3)])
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
	var plus := float(Werte.PAUL_ABRISS_PLUS[clampi(int(perks.get("abrissprofi", 0)), 0, 3)])
	if rang("umbau") >= 3:
		plus += Werte.PAUL_RANG3_ABRISS
	plus += spez_wert("abriss")
	return minf(float(Werte.PAUL_ABRISS_PLUS[3]), plus)   # zusammen höchstens 95 %


## Höchstwert der Leben – Start-Leben, Police hebt ihn je Stufe um 2.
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
			if n >= 3:
				return tr("Stufe %s: Zinssätze +%d Punkte, und der Auftragslohn der Runde verzinst sich mit.") % [r, roundi(float(Werte.PAUL_ZINS_UHR[3]) * 100.0)]
			return tr("Stufe %s: Zinssätze +%d Punkte.") % [r, roundi(float(Werte.PAUL_ZINS_UHR[n]) * 100.0)]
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
				return tr("Stufe %s: %d Gratis-Erdwälle, und der erste erfüllte Bau- oder Umbau-Auftrag der Runde erstattet alle Bauausgaben.") % [r, Werte.PAUL_RUCKSACK_WAELLE * n]
			return tr("Stufe %s: %d Gratis-Erdwälle, der erste erfüllte Bau- oder Umbau-Auftrag erstattet %d %% der Bauausgaben.") % [r, Werte.PAUL_RUCKSACK_WAELLE * n, roundi(float(Werte.PAUL_RUCKSACK[mini(n, 3) - 1]) * 100.0)]
		"mischmeister":
			return tr("Stufe %s: gratis mischen, neu Gemischtes noch öfter selten.") % r
		"trinkgeld":
			return tr("Stufe %s: %d Akten mehr je Runde, nur Leicht und Normal.") % [r, int(Werte.PAUL_KLEIN[mini(n, 3) - 1])]
		"koffertraeger":
			return tr("Stufe %s: Ortsauftrag +%d %%, wenn Paul beim Wellenstart im Zielkreis steht.") % [r, roundi(float(Werte.PAUL_AUSSENDIENST[mini(n, 3) - 1]) * 100.0)]
		"steuertrick":
			if n >= 3:
				return tr("Stufe %s: Beim Neu mischen wählst du Seltenheit oder Kategorie der ersten Akte.") % r
			if n == 2:
				return tr("Stufe %s: eine Akte festhalten – sie bleibt beim Neu mischen liegen.") % r
			return tr("Stufe %s: du siehst, was das nächste Mischen bringt.") % r
		"versicherung":
			return tr("Stufe %s: schwere Aufträge +1 Leben, Höchstwert %d.") % [r, Werte.start_leben() + 2 * n]
		"kettenwette":
			return tr("Stufe %s: %d Akten mehr in der Kette.") % [r, n]
		"provision":
			if n >= 3:
				return tr("Stufe %s: +%d %% je Auftrag der Serie; ein verfehlter halbiert die Serie nur.") % [r, roundi(Werte.PAUL_PROVISION * n * 100.0)]
			return tr("Stufe %s: +%d %% je Auftrag der Serie.") % [r, roundi(Werte.PAUL_PROVISION * n * 100.0)]
		"dividende":
			return tr("Stufe %s: +%d %% des Budgets je erfülltem Auftrag.") % [r, roundi(float(Werte.PAUL_DIVIDENDE[mini(n, 3) - 1]) * 100.0)]
		"abrissprofi":
			if n >= 3:
				return tr("Stufe %s: Abriss erstattet %d %%, und jeder Abriss zählt für Aufträge doppelt.") % [r, roundi((float(Werte.ANFUEHRER_WERTE["paul"]["erstattung"]) + float(Werte.PAUL_ABRISS_PLUS[3])) * 100.0)]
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
	if wahl_offen() <= 0 and kette_offen():   # Kette verlängern: jedes Glied teurer
		preis = roundi(preis * (1.0 + Werte.PAUL_KETTE_PREIS * misch_zahl))
	if rang("wirtschaft") >= 3:
		preis /= 2
	return preis / 2 if kombi("vertreter") else preis


## Kettenwette mit Mischmeister: nach der letzten Akte verlängert Neu mischen die Kette um ein Glied, beliebig oft.
func kette_offen() -> bool:
	return bool((spiel.auftrag as Dictionary).get("kette", false)) and int(perks.get("kettenwette", 0)) > 0 and int(perks.get("mischmeister", 0)) > 0


## Noch zu nehmende Akten (Wahl und Kleinunternehmer zusammen).
func wahl_offen() -> int:
	return wahl_rest + klein_rest


func _mischen(nur_stufe: int = -1, nur_kat: String = "") -> void:
	var fest: Dictionary = {}
	for l: Dictionary in angebot:   # Durchblick II: die festgehaltene Akte bleibt liegen
		if fest_id != "" and str(l["id"]) == fest_id:
			fest = l
	var ohne: Array = str(spiel.auftrag_letzter).split(",", false)
	for l: Dictionary in (spiel.auftrag["liste"] as Array):
		ohne.append(str(l["id"]))
	var glueck := float(perks.get("glueckspilz", 0)) + (0.5 * int(perks.get("mischmeister", 0)) if misch_zahl > 0 else 0.0)   # Mischmeister
	if nur_stufe < 0 and nur_kat == "" and misch_zahl > 0 and not vorschau.is_empty():   # es kommt, was die Sonnenbrille zeigte
		angebot = vorschau
	else:
		angebot = Auftraege.angebot(spiel, karten_zahl(), ohne, glueck, nur_stufe, nur_kat)
	if not fest.is_empty():
		angebot = angebot.filter(func(l: Dictionary) -> bool: return str(l["id"]) != fest_id)
		angebot.insert(0, fest)
		angebot = angebot.slice(0, karten_zahl())
	else:
		fest_id = ""
	if wahl_rest <= 0 and klein_rest > 0:   # nur noch Kleinunternehmer-Akten: schwere raus
		_nur_leichte()
	_hauptrichtung_sichern()
	_ortstermin(ohne)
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
				var platz := angebot.size() - 1
				if angebot[platz].has("aussendienst") and platz > 0:   # der Ortstermin des Außendiensts bleibt liegen
					platz -= 1
				angebot[platz] = lauf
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


## Ab Rang I liegt mindestens eine Akte der Hauptrichtung im Koffer (sonst ersetzt sie die letzte, nicht festgehaltene).
func _hauptrichtung_sichern() -> void:
	var hr := haupt_richtung()
	if hr == "" or angebot.is_empty() or angebot.any(func(l: Dictionary) -> bool: return richtung(Auftraege.eintrag(str(l["id"]))) == hr):
		return
	var ohne: Array = angebot.map(func(l: Dictionary) -> String: return str(l["id"]))
	var neu := Auftraege.richtung_karte(spiel, hr, ohne)
	if neu.is_empty():
		return
	var i := angebot.size() - 1
	if str(angebot[i]["id"]) == fest_id and i > 0:
		i -= 1
	angebot[i] = neu


## Außendienst: ein Ortstermin im Koffer (Zielkreis an einer zufälligen Stelle am Gegnerweg).
func _ortstermin(ohne: Array) -> void:
	if int(perks.get("koffertraeger", 0)) <= 0 or not Werte.PAUL_AUSSENDIENST_AN or angebot.is_empty() or karte.pfad.size() < 6:
		return
	var lauf := {}
	for versuch in 5:   # an manchen Stellen passt kein Ortsauftrag: weitere Stellen am Weg probieren
		var z: Vector2i = karte.pfad[Zufall.ganz_von_bis(2, karte.pfad.size() - 3)]
		lauf = Auftraege.ort_karte(spiel, z, Werte.PAUL_ORT_WEITE, [0, 1, 2], ohne, true)
		if not lauf.is_empty():
			break
	if lauf.is_empty():
		return
	lauf["aussendienst"] = true
	angebot[angebot.size() - 1] = lauf


## Schwere und Wahnsinn-Akten im Koffer gegen leichte und normale tauschen (nur noch Kleinunternehmer-Wahl offen).
func _nur_leichte() -> void:
	var ohne: Array = angebot.map(func(l: Dictionary) -> String: return str(l["id"]))
	for i in angebot.size():
		if int(Auftraege.eintrag(str(angebot[i]["id"])).get("stufe", 0)) >= 2:
			var neu := Auftraege.angebot(spiel, 1, ohne, 0.0, Zufall.ganz_von_bis(0, 1))
			if not neu.is_empty():
				angebot[i] = neu[0]
				ohne.append(str(neu[0]["id"]))


## `nur_stufe` ≥ 0 bzw. `nur_kat`: Durchblick III wählt Seltenheit bzw. Kategorie (erste Akte).
func neu_mischen(nur_stufe: int = -1, nur_kat: String = "") -> String:
	if (angebot.is_empty() and not kette_offen()) or (wahl_offen() <= 0 and not kette_offen()):
		return ""
	var preis := misch_preis()
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget zum Mischen.")
	spiel.budget -= preis
	if wahl_offen() <= 0:   # Kette verlängert
		wahl_rest = 1
		Ton.spiele(spiel, "paul_kette", 0.0, 0.0, "paul_klammer")
		spiel.melde(tr("Kette verlängert: ein Glied mehr (×%s, wenn alle klappen).") % Sprache.komma(String.num(Auftraege.kette_faktor(Auftraege.kette_glieder(spiel.auftrag) + 1), 1)), 3.0, "geld")
	misch_zahl += 1
	_mischen(nur_stufe, nur_kat)
	_strang_weiter(true)   # das Strang-Kapitel bleibt im Koffer
	return ""


## Kann Akte `i` jetzt genommen werden? "" = ja, sonst der Grund (Kleinunternehmer nimmt nur Leicht und Normal).
func nehmen_grund(i: int) -> String:
	if i < 0 or i >= angebot.size():
		return "-"
	if wahl_rest <= 0 and int(Auftraege.eintrag(str(angebot[i]["id"])).get("stufe", 0)) >= 2:
		return tr("Kleinunternehmer nimmt nur leichte und normale Akten.")
	return ""


## Karte `i` aus dem Koffer nehmen. Kleinunternehmer: leichte und normale zählen zuerst auf seine Akten, eine neue
## rückt nach; nimmt er eine leichte, die schon läuft, stapelt sie sich (Ziele und Lohn zusammen).
func karte_nehmen(i: int) -> void:
	if i < 0 or i >= angebot.size() or wahl_offen() <= 0 or (spiel.auftrag as Dictionary).is_empty() or nehmen_grund(i) != "":
		return
	var lauf: Dictionary = angebot[i]
	var a := Auftraege.eintrag(str(lauf["id"]))
	var st := int(a.get("stufe", 0))
	var klein := st <= 1 and klein_rest > 0
	var liste: Array = spiel.auftrag["liste"]
	var gleich: Array = liste.filter(func(l: Dictionary) -> bool: return str(l["id"]) == str(lauf["id"]) and str(l.get("fertig", "")) == "" and not l.has("ort"))
	if klein and st == 0 and not gleich.is_empty() and (a["bed"] as Array).all(func(b: Array) -> bool: return str(b[2]) == "min"):
		var alt: Dictionary = gleich[0]
		for k in (alt["ziele"] as Array).size():
			alt["ziele"][k] = float(alt["ziele"][k]) + float(lauf["ziele"][k])
		alt["budget"] = int(alt["budget"]) + int(lauf["budget"])
		alt["stapel"] = int(alt.get("stapel", 1)) + 1
	else:
		liste.append(lauf)
	_stat["gewaehlt"].append("%s:%d" % [str(lauf["id"]), st])
	if lauf.has("strang"):   # Strang beginnt bzw. das nächste Kapitel ist genommen
		strang = {"id": str(lauf["strang"]), "kapitel": int(lauf.get("kapitel", 0)), "weiter": false}
	angebot.remove_at(i)
	if klein:
		klein_rest -= 1
	else:
		wahl_rest -= 1
	if fest_id == str(lauf["id"]):
		fest_id = ""
	var vk := int(perks.get("vorkasse", 0))
	if vk > 0:   # Vorkasse: ein Teil des Lohns sofort
		var v := roundi(int(lauf["budget"]) * lohn_mal(a) * float(Werte.PAUL_VORKASSE[mini(vk, 3) - 1]))
		lauf["vorschuss"] = int(lauf.get("vorschuss", 0)) + v
		spiel.budget += v
		PaulGeldflug.zeige(spiel, v)
	if klein_rest > 0:   # eine neue leichte oder normale rückt nach (gleiche leichte erlaubt: sie stapeln sich)
		var ohne: Array = angebot.map(func(l: Dictionary) -> String: return str(l["id"]))
		var neu := Auftraege.angebot(spiel, 1, ohne, 0.0, Zufall.ganz_von_bis(0, 1))
		if not neu.is_empty():
			angebot.insert(mini(i, angebot.size()), neu[0])
		if wahl_rest <= 0:
			_nur_leichte()
	if wahl_offen() <= 0 and not kette_offen():
		angebot.clear()
	elif angebot.is_empty() and wahl_offen() > 0:   # Koffer leer, aber noch Akten offen: neue Akten rücken nach
		_mischen()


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
			spiel.beute += int(m["wert"]) * spiel.held_aura.gold_mal()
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
	return wahl or (platzieren != "" and platzieren not in ["glitzer", "aktie"])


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
	if platzieren == "aktie":
		return _aktie_setzen(z)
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


## Wirkkreis eines Baus in Pixeln (0 = keiner): Inkasso-Umkreis, Maut-Weite, Kreis der Agentur.
func wirk_weite(art: String) -> float:
	match art:
		"inkasso":
			return float(Werte.PAUL_INKASSO[bau_stufe("inkasso") - 1][0]) * Werte.ZELLE
		"maut":
			return Werte.PAUL_MAUT_WEITE * Werte.ZELLE
		"agentur":
			return float(Werte.PAUL_AGENTUR[bau_stufe("agentur") - 1][1]) * Werte.ZELLE
	return 0.0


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


## Wall weg (Sprenger, Abriss): der Bau ist verloren.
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
	if art == "boerse" and not depots.is_empty():   # die Börse schließt: alles wird zum Kurs verkauft
		var erloes := depots_wert()
		spiel.budget += erloes
		depots.clear()
		spiel.melde(tr("Börse geschlossen: Anteile verkauft (+%d).") % erloes, 4.0, "geld")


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
## die Wirkungszeile über der Konsole, nochmal = abwählen. Kapsel, Agentur, Börse (Bauphase): ihre kleine Tafel
## am Bau, bei der Agentur dazu ihr Kreis.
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
var kapsel_karte := {}   # letzte Kapsel als Karte: art, titel, satz (Tafel)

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
	var titel := ""
	var satz := ""
	match art:
		"waelle":
			spiel.freie_waelle += 4
			titel = tr("4 Gratis-Erdwälle")
			satz = tr("Die nächsten 4 Erdwälle kosten nichts.")
		"stellung":
			spiel.freie_stellungen += 1
			titel = tr("Gratis-Stellung")
			satz = tr("Die nächste Stellung kostet nichts.")
		"kleingeld":
			var g := maxi(20, roundi(bonus * Zufall.von_bis(0.3, 0.6) / 5.0) * 5)
			spiel.budget += g
			titel = tr("%d Gold") % g
			satz = tr("Sofort aufs Konto.")
		"konfetti":
			buff["konfetti"] = true
			titel = tr("Konfetti")
			satz = tr("Die ersten Gegner der nächsten Welle tanzen 2,5 s.")
		"turbo":
			buff["turbo"] = true
			titel = tr("Turbo")
			satz = tr("Nächste Welle +25 % Schaden.")
		"goldrausch":
			buff["goldrausch"] = true
			titel = tr("Goldrausch")
			satz = tr("Nächste Welle doppelte Prämien.")
		"marke", "marken2":
			var n := 1 if art == "marke" else 2
			marken += n
			_befoerdern()
			titel = tr("Eine Paul-Marke") if n == 1 else tr("Zwei Paul-Marken")
			satz = tr("Mehr Marken auf der Stempelkarte – näher an der Beförderung.")
		"glitzer", "glitzer3":
			var n := 1 if art == "glitzer" else 3
			glitzer_frei += n
			titel = tr("Glitzer-Staub") if n == 1 else tr("Dreimal Glitzer-Staub")
			satz = tr("Streu ihn auf Erdwälle: Was darauf steht, macht +%d %% Schaden.") % roundi((Werte.PAUL_GLITZER - 1.0) * 100.0)
		"leben":
			spiel.leben = mini(max_leben(), int(spiel.leben) + 1)
			titel = tr("+1 Leben")
			satz = tr("Ein Leben zurück, bis zu Pauls Obergrenze.")
	kapsel_karte = {"art": art, "titel": titel, "satz": satz}
	return titel + " – " + satz


func _gewichtet(gew: Array) -> int:
	var summe := 0.0
	for g: Variant in gew:
		summe += float(g)
	var r := Zufall.f() * summe
	for i in gew.size():
		r -= float(gew[i])
		if r < 0.0:
			return i
	return gew.size() - 1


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


## [K] oder Klick auf die Zeile in der Auftragsliste: öffnet, was noch wartet.
func koffer_holen() -> void:
	if not angebot.is_empty():
		if gabel_faellig() != "":
			tafel.moment("gabel", true, false)
		else:
			tafel.koffer_auf()
	elif perk_offen > 0:
		tafel.perks_auf(false)
	elif not gabel_offen.is_empty():
		tafel.gabel_aus_koffer()


## Wartet in der Bauphase noch etwas auf [K]?
func koffer_wartet() -> bool:
	return spiel.phase == BAU and not (angebot.is_empty() and perk_offen <= 0 and gabel_offen.is_empty())


## Letzte Zeile der Auftragsliste, solange Koffer, Beförderung oder Gabelung zugeklappt warten; sonst leer.
func koffer_zeile() -> String:
	if not koffer_wartet() or tafel.offen() or tafel.nachlauf.laeuft():
		return ""
	if not angebot.is_empty():
		return tr("[K] Koffer")
	return tr("[K] Beförderung") if perk_offen > 0 else tr("[K] Spezialisierung")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE and (tafel.offen() or platzieren != "" or wahl or gewaehlt != Karte.KEINE):
			if tafel.modus == "gabel":
				tafel.gabel_vertagen()
			else:
				tafel.zu()
			werkzeug_aus()
			gewaehlt = Karte.KEINE
			get_viewport().set_input_as_handled()
		elif k == KEY_K and koffer_wartet():
			if tafel.offen():
				tafel.zu()
			else:
				koffer_holen()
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
	return {"marken": marken, "stufe": stufe, "perks": perks.duplicate(), "perk_offen": perk_offen, "bauten": b, "depots": depots.map(func(d: Dictionary) -> Array: return [d["z"].x, d["z"].y, int(d["einsatz"]), float(d["kurs"])]),
		"shift": spiel.kommandant != null and spiel.kommandant.kit is FigurPaul and (spiel.kommandant.kit as FigurPaul).shift_genutzt,
		"angebot": angebot.duplicate(true), "wahl_rest": wahl_rest, "klein_rest": klein_rest, "richtungen": richtung_zahl.duplicate(), "spezial": spezial.duplicate(), "gabel_offen": gabel_offen.duplicate(), "gabel_spaeter": gabel_spaeter.duplicate(), "risiko_offen": risiko_offen.duplicate(true), "risiko_aktiv": risiko_aktiv.duplicate(true), "strang": strang.duplicate(),
		"glitzer": glitzer.keys().map(func(z: Vector2i) -> Array: return [z.x, z.y]), "glitzer_frei": glitzer_frei, "kapsel_pech": kapsel_pech,
		"bau_stufen": bau_stufen.duplicate(), "serie": serie, "runde_erfuellt": runde_erfuellt}


func laden(d: Dictionary) -> void:
	marken = int(d.get("marken", 0))
	stufe = int(d.get("stufe", 0))
	perks = (d.get("perks", {}) as Dictionary).duplicate() if d.get("perks", {}) is Dictionary else {}
	for id: String in perks.keys():
		perks[id] = int(perks[id])
	perk_offen = int(d.get("perk_offen", 0))
	Werte.PAUL_ZINS_PLUS = float(Werte.PAUL_ZINS_UHR[mini(int(perks.get("zinseszins", 0)), 3)])
	var alt_schwein := int(d.get("schwein", 0))   # alte Stände: Sparschwein-Gold zurück aufs Konto, Kredit erlassen
	if alt_schwein > 0:
		spiel.budget += alt_schwein
	depots.clear()
	for e: Variant in d.get("depots", []):
		depots.append({"z": Vector2i(int(e[0]), int(e[1])), "einsatz": int(e[2]), "kurs": float(e[3]), "kills": 0})
	serie = int(d.get("serie", 0))
	runde_erfuellt = int(d.get("runde_erfuellt", 0))
	Werte.PAUL_ERSTATTUNG_PLUS = abriss_plus()
	bau_stufen.clear()
	for art: String in (d.get("bau_stufen", {}) as Dictionary):
		bau_stufen[str(UMSCHLUESSEL.get(art, art))] = int(d["bau_stufen"][art])
	for z: Vector2i in boden:
		karte.setze_sperre(z, false)
	bauten.clear()
	boden.clear()
	for e: Variant in d.get("bauten", []):
		bauten[Vector2i(int(e[0]), int(e[1]))] = str(UMSCHLUESSEL.get(str(e[2]), str(e[2])))
		if (e as Array).size() > 3 and int(e[3]) == 1:   # alte Stände: alles auf Erdwällen
			boden[Vector2i(int(e[0]), int(e[1]))] = true
	angebot = d.get("angebot", []) as Array if d.get("angebot", []) is Array else []
	wahl_rest = int(d.get("wahl_rest", 0))
	klein_rest = int(d.get("klein_rest", 0))
	richtung_zahl = (d.get("richtungen", {}) as Dictionary).duplicate()
	spezial = (d.get("spezial", {}) as Dictionary).duplicate()
	gabel_offen = (d.get("gabel_offen", []) as Array).duplicate()
	gabel_spaeter = (d.get("gabel_spaeter", []) as Array).duplicate()
	risiko_offen = (d.get("risiko_offen", []) as Array).duplicate(true)
	risiko_aktiv = (d.get("risiko_aktiv", []) as Array).duplicate(true)
	Werte.PAUL_ERSTATTUNG_PLUS = abriss_plus()   # Rang III und Recycling hängen an Richtungen und Spezialisierung
	strang = (d.get("strang", {}) as Dictionary).duplicate() if d.get("strang", {}) is Dictionary else {}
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


## Alte Bauten, die es nicht mehr gibt, stehen nach dem Laden als ihr Nachfolger am selben Platz.
const UMSCHLUESSEL := {"kredit": "agentur", "schwein": "boerse"}


# ------------------------------------------------------------------ Agentur

## Neue Bauphase: die Agentur legt ihre Ortsaufträge gleich ins Paket (ohne Wahl) – Ziel ist ihr Kreis.
func _agentur_auftraege() -> void:
	if (spiel.auftrag as Dictionary).is_empty():
		return
	for z: Vector2i in bauten:
		if str(bauten[z]) != "agentur":
			continue
		var w: Array = Werte.PAUL_AGENTUR[bau_stufe("agentur") - 1]
		var ohne: Array = []
		for i in int(w[0]) + (1 if kombi("makler") else 0):
			var lauf := Auftraege.ort_karte(spiel, z, float(w[1]), w[2], ohne)
			if lauf.is_empty():
				continue
			lauf["agentur"] = true
			ohne.append(str(lauf["id"]))
			(spiel.auftrag["liste"] as Array).append(lauf)
		if not ohne.is_empty():
			Ton.spiele(spiel, "paul_agentur", 0.0, 0.0, "paul_akten")
			spiel.melde(tr("Agentur: %d Ortsauftrag im Kreis.") % ohne.size() if ohne.size() == 1 else tr("Agentur: %d Ortsaufträge im Kreis.") % ohne.size(), 4.0, "geld")


## Ein Gegner fällt bei `p`: zählt für jeden laufenden Ortsauftrag, in dessen Kreis er liegt.
func _ort_kill(p: Vector2) -> void:
	for lauf: Dictionary in ((spiel.auftrag as Dictionary).get("liste", []) as Array):
		if lauf.has("ort") and str(lauf.get("fertig", "")) == "" and Auftraege.im_ort(karte, lauf, p):
			lauf["ort_kills"] = int(lauf.get("ort_kills", 0)) + 1


# ------------------------------------------------------------------ Börse

func depots_max() -> int:
	if not bauten.values().has("boerse"):
		return 0
	return int(Werte.PAUL_BOERSE[bau_stufe("boerse") - 1][0]) + (1 if kombi("kleinanleger") else 0)


static func depot_wert(d: Dictionary) -> int:
	return roundi(int(d["einsatz"]) * float(d["kurs"]))


func depots_wert() -> int:
	var n := 0
	for d: Dictionary in depots:
		n += depot_wert(d)
	return n


## Name eines Werts an `z`: Truppenart der Fabrik bzw. „Turm“.
func depot_name(z: Vector2i) -> String:
	if spiel.fabriken.has(z):
		return tr(str(Werte.EINHEITEN.get(str(spiel.fabriken[z].get("typ", "")), {}).get("name", "Fabrik")))
	return tr("Turm")


func aktie_kaufen() -> String:
	if depots.size() >= depots_max():
		return tr("Alle Depots sind voll – erst einen Anteil verkaufen oder die Börse ausbauen.")
	if int(spiel.budget) < Werte.PAUL_BOERSE_ANTEIL:
		return tr("Nicht genug Budget.")
	platzieren = "aktie"
	wahl = false
	tafel.zu()
	spiel.melde(tr("Börse: auf eine eigene Fabrik oder einen Turm klicken (Rechtsklick bricht ab)."), 5.0)
	return ""


## Ein Feld einer Fabrik bzw. eines Turms auf seine Hauptzelle (die Schadensquelle zählt dort).
func _wert_zelle(z: Vector2i) -> Vector2i:
	var h := karte.haupt(z)
	if spiel.fabriken.has(h) and not karte.paar.has(h):
		return h
	if karte.turm_art.has(h):
		return h
	return Karte.KEINE


func _aktie_setzen(z: Vector2i) -> String:
	var h := _wert_zelle(z)
	if h == Karte.KEINE:
		return tr("Anteile gibt es nur an eigenen Fabriken und Türmen.")
	if depots.any(func(d: Dictionary) -> bool: return d["z"] == h):
		return tr("Daran hältst du schon Anteile.")
	if int(spiel.budget) < Werte.PAUL_BOERSE_ANTEIL:
		platzieren = ""
		return tr("Nicht genug Budget.")
	spiel.budget -= Werte.PAUL_BOERSE_ANTEIL
	depots.append({"z": h, "einsatz": Werte.PAUL_BOERSE_ANTEIL, "kurs": 1.0, "kills": 0})
	platzieren = ""
	Ton.am_ort(spiel, "paul_boerse", karte.mitte(h), "paul_kasse")
	spiel.effekte.flaeche(karte.mitte(h), Werte.ZELLE * 0.7, Color("ffd34d"))
	return tr("Anteil gekauft: %s, Kurs 1,00.") % depot_name(h)


func aktie_verkaufen(i: int) -> String:
	if i < 0 or i >= depots.size():
		return ""
	var w := depot_wert(depots[i])
	spiel.budget += w
	depots.remove_at(i)
	Ton.spiele(spiel, "paul_kasse", -2.0, 0.0, "ui-klick")
	return tr("Verkauft: +%d Gold.") % w


## Kill eines Werts mit Anteilen: Kurs-Gold sofort, Kurs steigt.
func _depot_kill() -> void:
	if depots.is_empty():
		return
	var z := Karte.KEINE
	var q := str(spiel.schadensquelle)
	if q.begins_with("fabrik:") and q != "fabrik:-1,-1":
		var xy := q.trim_prefix("fabrik:").split(",")
		z = Vector2i(int(xy[0]), int(xy[1]))
	elif q.begins_with("turm:"):
		z = spiel.schadensobjekt
	if z == Karte.KEINE:
		return
	for d: Dictionary in depots:
		if d["z"] == karte.haupt(z):
			var gold := maxi(1, roundi(Werte.PAUL_BOERSE_KILL * float(d["kurs"])))
			spiel._praemie_gutschreiben(gold, karte.mitte(d["z"]))
			d["kurs"] = minf(Werte.PAUL_BOERSE_KURS_MAX, float(d["kurs"]) + Werte.PAUL_BOERSE_STEIGT * (2.0 if kombi("insider") else 1.0))
			d["kills"] = int(d["kills"]) + 1
			_bilanz(d["z"], 1, gold)


## Rundenende: Ausfall senkt den Kurs (keine Kills, Wert weg), dann Dividende. Gibt die Meldung zurück.
func _boerse_runde() -> String:
	if depots.is_empty():
		return ""
	for d: Dictionary in depots:
		if _wert_zelle(d["z"]) == Karte.KEINE:
			d["kurs"] = float(d["kurs"]) * 0.5   # abgerissen oder zerstört
		elif int(d["kills"]) == 0:
			d["kurs"] = float(d["kurs"]) - Werte.PAUL_BOERSE_AUSFALL
		d["kurs"] = clampf(float(d["kurs"]), Werte.PAUL_BOERSE_KURS_MIN, Werte.PAUL_BOERSE_KURS_MAX)
		d["kills"] = 0
	var div := float(Werte.PAUL_BOERSE[bau_stufe("boerse") - 1][1]) if bauten.values().has("boerse") else 0.0
	if div <= 0.0:
		return ""
	var g := roundi(depots_wert() * div)
	spiel.budget += g
	Ton.spiele(spiel, "paul_boerse", 0.0, 0.0, "paul_kasse")
	return tr("Börsen-Dividende +%d") % g


## TD_STATISTIK gesetzt: je Runde eine Zeile in user://paul_statistik.jsonl (gewählte und erfüllte Akten, Perks, Ränge).
func _statistik() -> void:
	if OS.get_environment("TD_STATISTIK") == "":
		return
	var zeile := {"runde": int(spiel.welle), "budget": int(spiel.budget), "gewaehlt": _stat["gewaehlt"], "erfuellt": _stat["erfuellt"],
		"verfehlt": _stat["verfehlt"], "perks": perks.duplicate(), "richtungen": richtung_zahl.duplicate(), "raenge": rang_zeile()}
	_stat = {"gewaehlt": [], "erfuellt": [], "verfehlt": []}
	var f := FileAccess.open("user://paul_statistik.jsonl", FileAccess.READ_WRITE if FileAccess.file_exists("user://paul_statistik.jsonl") else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(JSON.stringify(zeile))


## TD_PAUL_AUTOWAHL (Labor-Messung): Perks und Akten zufällig nehmen, wie ein Spieler ohne Plan.
func _autowahl() -> void:
	var n := 0
	while perk_offen > 0 and not perk_angebot.is_empty() and n < 10:
		n += 1
		perk_waehlen(str(Zufall.waehle(perk_angebot)))
	for r: String in gabel_offen.duplicate():
		gabel_waehlen(r, Zufall.ganz_von_bis(0, 1))
	n = 0
	while wahl_offen() > 0 and not angebot.is_empty() and n < 30:
		n += 1
		var frei: Array = range(angebot.size()).filter(func(i: int) -> bool: return nehmen_grund(i) == "")
		if frei.is_empty():
			break
		karte_nehmen(int(Zufall.waehle(frei)))
	angebot.clear()
	wahl_rest = 0
	klein_rest = 0
