class_name PaulModus
extends Node
## 8.12. (Paul, „so what“-Held): alles, was den Anführer Paul ausmacht, außer der Figur (figur_paul.gd) und den
## Auftrags-Vorlagen (auftraege.gd). Läuft nur, wenn Paul der Anführer ist (main.paul, sonst null). Werte: werte.gd,
## Block „8.12. (Paul …)“. Oberfläche (Koffer, Perks, Laden, Stempel): paul_tafel.gd.
##
##  Koffer-Draft   Zu Beginn jeder Bauphase ab Runde 2 klappt Pauls Koffer auf: Werte.PAUL_KARTEN Auftragskarten,
##                 eine wählen (ab Runde PAUL_ZWEI_AB zwei). Neu mischen kostet. Reichtum macht die Karten seltener.
##  Beförderung    Erfüllte Aufträge geben Paul-Marken; ist die Leiste voll, wählt man 1 von 3 Perks (stapelbar).
##  Goldrausch     Umgedrehte Zinsstaffel (werte.gd), Goldene Munition: eigener Schaden wächst mit dem Konto beim
##                 Wellenstart (ohne Deckel). Horten kostet: jeder Durchbruch plündert das Konto, Lecks kosten Zinsen.
##  Kleingeld      Besiegte Gegner lassen Münzen liegen, die Figur Paul hebt sie auf (halbe Prämie in die Beute).
##  Pauls Laden    Nach dem Kauf der Figur öffnet [8] den Laden: fünf Bauten auf Erdwällen (je einer).

const PERKS := {
	"zinseszins": {"name": "Zinseszins", "text": "Jeder Zinssatz +3 Prozentpunkte.", "symbol": "%"},
	"goldkugeln": {"name": "Goldene Kugeln", "text": "Goldene Munition wirkt anderthalbfach.", "symbol": "$"},
	"grosskunde": {"name": "Großkunde", "text": "Aufträge zahlen 25 % mehr Gold.", "symbol": "+"},
	"werbedeal": {"name": "Werbedeal", "text": "Eine Karte mehr im Koffer.", "symbol": "K"},
	"glueckspilz": {"name": "Glückspilz", "text": "Schwere und Wahnsinn-Karten kommen öfter.", "symbol": "*"},
	"schwarzarbeit": {"name": "Schwarzarbeit", "text": "Jede Bauphase eine Gratis-Stellung mehr.", "symbol": "S"},
	"grossbaustelle": {"name": "Großbaustelle", "text": "Jede Bauphase 3 Gratis-Erdwälle mehr.", "symbol": "W"},
	"mischmeister": {"name": "Mischmeister", "text": "Einmal je Bauphase gratis neu mischen.", "symbol": "M"},
	"trinkgeld": {"name": "Trinkgeld", "text": "Kleingeld ist doppelt so viel wert.", "symbol": "c"},
	"koffertraeger": {"name": "Kofferträger", "text": "Der Push-Koffer schiebt weiter und breiter.", "symbol": "P"},
	"steuertrick": {"name": "Steuertrick", "text": "Plünderung bei Durchbrüchen nur halb so stark.", "symbol": "T"},
	"versicherung": {"name": "Lebensversicherung", "text": "Sofort +2 Leben (bis zum Start-Leben).", "symbol": "L"},
}
const KAPSELN := [
	["waelle", 4], ["stellung", 3], ["gold", 4], ["turbo", 3], ["muenzregen", 3], ["marke", 2], ["niete", 2], ["konfetti", 2],
]

const BAU := 0                  # main.Phase.BAU
const KAMPF := 1                # main.Phase.KAMPF

var spiel: Node
var karte: Karte
var marken := 0                 # gesammelt seit der letzten Beförderung
var stufe := 0                  # Beförderungen bisher
var perks := {}                 # id -> Anzahl
var perk_offen := 0             # noch zu wählende Beförderungen
var perk_angebot: Array = []    # drei Perk-Kennungen zur Wahl
var angebot: Array = []         # Auftragskarten (Format wie Auftraege-Liste)
var wahl_rest := 0              # so viele Karten darf Paul in dieser Bauphase noch nehmen
var misch_zahl := 0             # so oft in dieser Bauphase neu gemischt
var gold_faktor := 1.0          # Goldene Munition dieser Welle (Faktor auf eigenen Schaden)
var bauten := {}                # Wall-Zelle -> Laden-Art
var _bilder := {}               # Wall-Zelle -> Sprite2D
var kapsel_gratis := true
var wette := {}                 # {"id", "einsatz", "quote", "text"}
var schwein := 0                # Gold im Sparschwein
var _gepluendert := {}          # Gegner-ID -> true (Sparschwein, je Gegner einmal)
var _geguckt := {}              # Gegner-ID -> true (Werbetafel, je Gegner einmal)
var buff := {}                  # Kapsel-Buffs für die nächste/laufende Welle: {"turbo": true, "muenzregen": true, "konfetti": true}
var muenzen: Array = []         # [{"p": Vector2, "rest": s, "wert": int, "bild": Sprite2D}]
var platzieren := ""            # Laden-Art, die gerade gesetzt wird ("" = keine)
var tafel: PaulTafel = null
var _muenz_tex: Texture2D = null


## Nur mit Paul als Anführer, nicht im Brakk-Mode und nicht im Phantom-Modus.
static func passt(p_spiel: Node) -> bool:
	return Werte.anfuehrer == "paul" and not bool(p_spiel.brakk_modus) and str(p_spiel.phantom_modus) == ""


func richte_ein(p_spiel: Node) -> void:
	spiel = p_spiel
	karte = spiel.karte
	name = "Paul"
	Werte.PAUL_ZINS_PLUS = 0.0
	tafel = PaulTafel.new()
	tafel.paul = self
	add_child(tafel)


# ------------------------------------------------------------------ Aufrufe aus main.gd

## Neue Bauphase (statt Auftraege.neuer): leeres Paket, Koffer mit Karten, Perk-Wahl, Gratis-Zug, Perk-Nachschub.
func bauphase() -> void:
	spiel.auftrag = Auftraege.paket(spiel)
	misch_zahl = 0
	kapsel_gratis = true
	_gepluendert.clear()
	_geguckt.clear()
	if int(perks.get("schwarzarbeit", 0)) > 0:
		spiel.freie_stellungen += int(perks["schwarzarbeit"])
	if int(perks.get("grossbaustelle", 0)) > 0:
		spiel.freie_waelle += 3 * int(perks["grossbaustelle"])
	_bauten_pruefen()
	angebot = []
	wahl_rest = 0
	if not (spiel.auftrag as Dictionary).is_empty():
		wahl_rest = 2 if int(spiel.welle) >= Werte.PAUL_ZWEI_AB else 1
		_mischen()
		tafel.koffer_auf()
	elif perk_offen > 0:
		tafel.perks_auf()


## Spielstand geladen: der Koffer kommt nicht neu (die Wahl ist im gesicherten Auftrag).
func nach_laden() -> void:
	_bauten_zeigen()


func welle_beginnt() -> void:
	tafel.zu()
	platzieren = ""
	var schritte := floorf(float(spiel.budget) / float(Werte.PAUL_GOLD_SCHRITT))
	gold_faktor = 1.0 + schritte * Werte.PAUL_GOLD_JE * (1.0 + 0.5 * int(perks.get("goldkugeln", 0)))
	if bool(buff.get("turbo", false)):
		gold_faktor *= 1.25
	if gold_faktor > 1.005:
		spiel.melde(tr("Goldene Munition: +%d %% Schaden diese Welle.") % roundi((gold_faktor - 1.0) * 100.0), 4.0, "geld")


## Rundenende (überstanden): Wette, Sparschwein, Buffs, Beförderung.
func runde_ende(verloren: int, kampf_sek: float) -> void:
	var zeilen: Array = []
	if not wette.is_empty():
		var gewonnen := false
		match str(wette["id"]):
			"leben":
				gewonnen = verloren == 0
			"cp":
				gewonnen = not karte.cp_feind.has(true)
			"schnell":
				gewonnen = kampf_sek < 75.0
		if gewonnen:
			var aus := roundi(float(wette["einsatz"]) * float(wette["quote"]))
			spiel.budget += aus
			zeilen.append(tr("Wette gewonnen: +%d") % aus)
			tafel.stempel(tr("GEWONNEN"), Color("ffd34d"))
		else:
			zeilen.append(tr("Wette verloren (−%d)") % int(wette["einsatz"]))
		wette = {}
	if bauten.values().has("schwein") and schwein > 0:
		var z := roundi(schwein * Werte.PAUL_SCHWEIN_ZINS)
		schwein += z
		zeilen.append(tr("Sparschwein +%d (jetzt %d)") % [z, schwein])
	buff.clear()
	if not zeilen.is_empty():
		spiel.melde("Paul: " + " · ".join(PackedStringArray(zeilen)) + ".", 6.0, "geld")


## Ein Gegner ist durch: das Konto wird geplündert.
func einbruch() -> void:
	var anteil := Werte.PAUL_PLUENDERUNG * (0.5 if int(perks.get("steuertrick", 0)) > 0 else 1.0)
	var weg := roundi(int(spiel.budget) * anteil)
	if weg > 0:
		spiel.budget -= weg
		spiel.melde(tr("Plünderung: −%d Gold.") % weg, 2.5)


## Ein Gegner fällt: eine Münze bleibt liegen (nur mit der Figur auf dem Feld).
func gegner_besiegt(g: Gegner, praemie: int) -> void:
	if bool(buff.get("konfetti", false)):
		spiel.effekte.flaeche(g.position, Werte.ZELLE * 0.5, [Color("c21dc1"), Color("70d0da"), Color("f0c040")][randi() % 3])
	if spiel.kommandant == null or not (spiel.kommandant.kit is FigurPaul) or praemie <= 0:
		return
	var kg: Dictionary = Werte.FIGUR_PAUL["kleingeld"]
	var wert := maxi(1, roundi(praemie * float(kg["anteil"]) * (2.0 if int(perks.get("trinkgeld", 0)) > 0 else 1.0) * (2.0 if bool(buff.get("muenzregen", false)) else 1.0)))
	var traeger := Node2D.new()   # eigener Träger: die HD-Ansicht nimmt Ort und Höhe vom Elternknoten des Bilds
	traeger.position = g.position + Vector2(randf_range(-6, 6), randf_range(-4, 4))
	var s := Sprite2D.new()
	s.texture = _muenze()
	s.offset = Vector2(0, -6)
	s.scale = Vector2(2, 2)
	traeger.add_child(s)
	spiel.figuren.add_child(traeger)
	muenzen.append({"p": traeger.position, "rest": float(kg["sek"]), "wert": wert, "bild": s, "traeger": traeger})


## Faktor auf eigenen Schaden (gegner.gd, nimm_schaden).
func faktor() -> float:
	return gold_faktor if spiel.phase == KAMPF else 1.0


func lohn_mal() -> float:
	return 1.0 + 0.25 * int(perks.get("grosskunde", 0))


## Ein Auftrag ist erfüllt: Marken, Stempel, ggf. Beförderung.
func erfuellt(a: Dictionary) -> void:
	marken += int(Werte.PAUL_MARKEN[clampi(int(a["stufe"]), 0, 3)])
	tafel.stempel(tr("ERLEDIGT"), Color(str(Auftraege.STUFEN[int(a["stufe"])]["farbe"])))
	_befoerdern()


func verfehlt(_a: Dictionary) -> void:
	tafel.stempel(tr("VERFEHLT"), Color("ff5a6e"), true)


func marken_ziel() -> int:
	return int(Werte.PAUL_BEFOERDERUNG[mini(stufe, Werte.PAUL_BEFOERDERUNG.size() - 1)]) + 2 * maxi(0, stufe - Werte.PAUL_BEFOERDERUNG.size() + 1)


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
	perks[id] = int(perks.get(id, 0)) + 1
	perk_offen -= 1
	perk_angebot = []
	match id:
		"zinseszins":
			Werte.PAUL_ZINS_PLUS = 0.03 * int(perks[id])
		"versicherung":
			spiel.leben = mini(Werte.start_leben(), int(spiel.leben) + 2)
		"koffertraeger":
			if spiel.kommandant != null and spiel.kommandant.kit is FigurPaul:
				var e: Dictionary = spiel.kommandant.kit.d["e"]
				e["weite"] = float(e["weite"]) * 1.5
	spiel.melde(tr("Beförderung: %s.") % tr(str(PERKS[id]["name"])), 4.0, "geld")
	if perk_offen > 0:
		_perks_ziehen()


func karten_zahl() -> int:
	return Werte.PAUL_KARTEN + int(perks.get("werbedeal", 0))


func misch_preis() -> int:
	if int(perks.get("mischmeister", 0)) > 0 and misch_zahl == 0:
		return 0
	return int(Werte.PAUL_MISCHEN[0]) + int(Werte.PAUL_MISCHEN[1]) * int(spiel.welle)


func _mischen() -> void:
	var ohne: Array = str(spiel.auftrag_letzter).split(",", false)
	for l: Dictionary in (spiel.auftrag["liste"] as Array):
		ohne.append(str(l["id"]))
	angebot = Auftraege.angebot(spiel, karten_zahl(), ohne, float(perks.get("glueckspilz", 0)))


func neu_mischen() -> String:
	if angebot.is_empty() or wahl_rest <= 0:
		return ""
	var preis := misch_preis()
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget zum Mischen.")
	spiel.budget -= preis
	misch_zahl += 1
	_mischen()
	return ""


## Karte `i` aus dem Koffer nehmen.
func karte_nehmen(i: int) -> void:
	if i < 0 or i >= angebot.size() or wahl_rest <= 0 or (spiel.auftrag as Dictionary).is_empty():
		return
	(spiel.auftrag["liste"] as Array).append(angebot[i])
	angebot.remove_at(i)
	wahl_rest -= 1
	if wahl_rest <= 0:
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
			Ton.am_ort(spiel, "ui-klick", p)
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


## [8], wenn die Figur schon da ist: Laden-Tafel. true = übernommen.
func taste_8() -> bool:
	if not laden_offen():
		return false
	if spiel.phase != BAU:
		spiel.melde(tr("Pauls Laden hat nur in der Bauphase offen."), 3.0)
		return true
	tafel.laden_auf()
	return true


func laden_waehlen(art: String) -> void:
	if bauten.values().has(art):
		spiel.melde(tr("%s steht schon – je Bau nur einer.") % tr(str(Werte.PAUL_LADEN[art]["name"])), 3.0)
		return
	if int(spiel.budget) < int(Werte.PAUL_LADEN[art]["preis"]):
		spiel.melde(tr("Nicht genug Budget."), 2.5)
		return
	platzieren = art
	tafel.zu()
	spiel.melde(tr("%s: auf einen freien Erdwall klicken (Rechtsklick bricht ab).") % tr(str(Werte.PAUL_LADEN[art]["name"])), 5.0)


func belegt(z: Vector2i) -> bool:
	return bauten.has(z)


func _setzen(z: Vector2i) -> String:
	if karte.inhalt(z) != Karte.WALL or karte.ausbau.has(z) or karte.posten.has(z) or bauten.has(z):
		return tr("Pauls Bauten stehen auf einem freien Erdwall (ohne Stellung, Turm, Tor).")
	var preis := int(Werte.PAUL_LADEN[platzieren]["preis"])
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget.")
	spiel.budget -= preis
	bauten[z] = platzieren
	_bild(z)
	Ton.am_ort(spiel, "ui-klick", karte.mitte(z))
	spiel.effekte.flaeche(karte.mitte(z), Werte.ZELLE * 0.6, Color("ffd34d"))
	var name_ := tr(str(Werte.PAUL_LADEN[platzieren]["name"]))
	platzieren = ""
	return tr("%s gebaut.") % name_


func _bild(z: Vector2i) -> void:
	if _bilder.has(z) and is_instance_valid(_bilder[z]):
		return
	var traeger := Node2D.new()   # Ort und Wall-Höhe für die HD-Ansicht
	traeger.position = karte.mitte(z) + Vector2(0, 8)
	var s := Sprite2D.new()
	s.texture = load(str(Werte.PAUL_LADEN[bauten[z]]["bild"]))
	s.offset = Vector2(0, -24)
	s.scale = Vector2.ONE * 1.3
	traeger.add_child(s)
	spiel.figuren.add_child(traeger)
	_bilder[z] = traeger


func _bauten_zeigen() -> void:
	for z: Vector2i in bauten:
		_bild(z)


## Wall weg (Sprenger, Abriss): der Bau ist verloren; das Sparschwein zahlt dann aus.
func _bauten_pruefen() -> void:
	for z: Vector2i in bauten.keys():
		if karte.inhalt(z) != Karte.WALL or karte.ausbau.has(z):
			_entfernen(z, true)


func _entfernen(z: Vector2i, zerstoert: bool) -> void:
	var art: String = bauten[z]
	bauten.erase(z)
	if _bilder.has(z) and is_instance_valid(_bilder[z]):
		(_bilder[z] as Node).queue_free()
	_bilder.erase(z)
	if art == "schwein" and schwein > 0:
		var zurueck := schwein / 2 if zerstoert else schwein
		spiel.budget += zurueck
		spiel.melde(tr("Sparschwein zerbrochen: %d zurück.") % zurueck, 4.0)
		schwein = 0


## Rechtsklick-Abriss eines Laden-Baus (Bauphase): halber Preis zurück. true = übernommen.
func abriss(z: Vector2i) -> bool:
	if not bauten.has(z) or spiel.phase != BAU:
		return false
	spiel.budget += int(Werte.PAUL_LADEN[bauten[z]]["preis"]) / 2
	_entfernen(z, false)
	return true


## Klick auf einen Laden-Bau in der Bauphase: seine Tafel.
func bau_klick(z: Vector2i) -> bool:
	if not bauten.has(z) or spiel.phase != BAU:
		return false
	tafel.bau_auf(str(bauten[z]))
	return true


func kapsel_ziehen() -> String:
	var preis := 0 if kapsel_gratis else Werte.PAUL_KAPSEL_PREIS
	if int(spiel.budget) < preis:
		return tr("Nicht genug Budget.")
	spiel.budget -= preis
	kapsel_gratis = false
	var gew: Array = []
	for k: Array in KAPSELN:
		gew.append(k[1])
	var summe := 0.0
	for g: Variant in gew:
		summe += float(g)
	var r := randf() * summe
	var art := "niete"
	for k: Array in KAPSELN:
		r -= float(k[1])
		if r < 0.0:
			art = str(k[0])
			break
	var text := ""
	match art:
		"waelle":
			spiel.freie_waelle += 4
			text = tr("4 Gratis-Erdwälle!")
		"stellung":
			spiel.freie_stellungen += 1
			text = tr("Eine Gratis-Stellung!")
		"gold":
			var g := randi_range(3, 15) * 10
			spiel.budget += g
			text = tr("%d Gold!") % g
		"turbo":
			buff["turbo"] = true
			text = tr("Turbo: nächste Welle +25 % Schaden!")
		"muenzregen":
			buff["muenzregen"] = true
			text = tr("Münzregen: nächste Welle doppeltes Kleingeld!")
		"marke":
			marken += 1
			_befoerdern()
			text = tr("Eine Paul-Marke!")
		"konfetti":
			buff["konfetti"] = true
			text = tr("Konfetti: Gegner platzen nächste Welle bunt. Sonst nichts.")
		_:
			text = tr("Ein Gummi-Entchen. Es quietscht.")
	return text


func wette_setzen(i: int) -> String:
	if not wette.is_empty():
		return tr("Diese Runde läuft schon eine Wette.")
	var w: Array = Werte.PAUL_WETTEN[i]
	var einsatz := maxi(20, roundi(int(spiel.budget) * Werte.PAUL_EINSATZ))
	if int(spiel.budget) < einsatz:
		return tr("Nicht genug Budget.")
	spiel.budget -= einsatz
	wette = {"id": w[0], "text": w[1], "quote": w[2], "einsatz": einsatz}
	return tr("Wette: %s – Einsatz %d, Quote %.1f.") % [tr(str(w[1])), einsatz, float(w[2])]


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
	if bauten.is_empty() or spiel.phase != KAMPF:
		return
	_bauten_pruefen()
	for z: Vector2i in bauten:
		var mitte := karte.mitte(z)
		match str(bauten[z]):
			"imbiss":
				for e: Einheit in spiel.einheiten:
					if is_instance_valid(e) and e.leben < e.max_leben and e.position.distance_to(mitte) <= 2.0 * Werte.ZELLE:
						e.leben = minf(e.max_leben, e.leben + Werte.PAUL_IMBISS_HEIL * dt)
			"tafel":
				for g: Gegner in spiel.gegner:
					if is_instance_valid(g) and not g._tot and not _geguckt.has(g.get_instance_id()) and g.position.distance_to(mitte) <= 2.0 * Werte.ZELLE \
							and not g.elite and not BrakkFortschritt.gross(g):
						_geguckt[g.get_instance_id()] = true
						g.betaeubt = maxf(g.betaeubt, Werte.PAUL_TAFEL_SEK)
			"schwein":
				if schwein <= 0:
					continue
				for g: Gegner in spiel.gegner:
					if is_instance_valid(g) and not g._tot and not _gepluendert.has(g.get_instance_id()) and g.position.distance_to(mitte) <= 1.5 * Werte.ZELLE:
						_gepluendert[g.get_instance_id()] = true
						var weg := maxi(1, roundi(schwein * 0.08))
						schwein -= weg
						spiel.melde(tr("Das Sparschwein wird geplündert: −%d.") % weg, 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE and (tafel.offen() or platzieren != ""):
			tafel.zu()
			platzieren = ""
			get_viewport().set_input_as_handled()
		elif k == KEY_K and spiel.phase == BAU and (not angebot.is_empty() or perk_offen > 0):
			if tafel.offen():
				tafel.zu()
			elif not angebot.is_empty():
				tafel.koffer_auf()
			else:
				tafel.perks_auf()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	var z := karte.zelle_bei(spiel.maus_welt())
	if platzieren == "":   # Klick auf einen Laden-Bau: links seine Tafel, rechts abreißen
		var mb := event as InputEventMouseButton
		if bauten.has(z) and spiel.phase == BAU and int(spiel.werkzeug) == Karte.FREI:
			if mb.button_index == MOUSE_BUTTON_LEFT and bau_klick(z):
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and abriss(z):
				spiel.melde(tr("Abgerissen – halber Preis zurück."), 2.5)
				get_viewport().set_input_as_handled()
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
		b.append([z.x, z.y, bauten[z]])
	return {"marken": marken, "stufe": stufe, "perks": perks.duplicate(), "perk_offen": perk_offen, "bauten": b, "schwein": schwein,
		"shift": spiel.kommandant != null and spiel.kommandant.kit is FigurPaul and (spiel.kommandant.kit as FigurPaul).shift_genutzt,
		"angebot": angebot.duplicate(true), "wahl_rest": wahl_rest}


func laden(d: Dictionary) -> void:
	marken = int(d.get("marken", 0))
	stufe = int(d.get("stufe", 0))
	perks = (d.get("perks", {}) as Dictionary).duplicate() if d.get("perks", {}) is Dictionary else {}
	for id: String in perks.keys():
		perks[id] = int(perks[id])
	perk_offen = int(d.get("perk_offen", 0))
	Werte.PAUL_ZINS_PLUS = 0.03 * int(perks.get("zinseszins", 0))
	schwein = int(d.get("schwein", 0))
	bauten.clear()
	for e: Variant in d.get("bauten", []):
		bauten[Vector2i(int(e[0]), int(e[1]))] = str(e[2])
	angebot = d.get("angebot", []) as Array if d.get("angebot", []) is Array else []
	wahl_rest = int(d.get("wahl_rest", 0))
	if bool(d.get("shift", false)) and spiel.kommandant != null and spiel.kommandant.kit is FigurPaul:
		(spiel.kommandant.kit as FigurPaul).shift_genutzt = true
	_bauten_zeigen()
	if perk_offen > 0:
		_perks_ziehen()
