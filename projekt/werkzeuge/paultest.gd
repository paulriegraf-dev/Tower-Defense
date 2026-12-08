extends SceneTree
## 8.12. (Paul, „so what“-Held): Anführer Paul im Normalmodus.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/paultest.gd
##
##   Zinsstaffel umgedreht, Erdwall-Preis normal, Figur 150 mit Kit; Koffer: Karten, Nehmen, Mischen, Reichtum macht
##   Karten seltener; Marken → Beförderung → Perk; Goldene Munition ohne Deckel; Plünderung; Laden: Bau auf Erdwall,
##   Kapsel, Wette, Sparschwein; Reality Shift; Kleingeld; Spielstand. Am Ende „TEST PAUL OK“ oder die Fehler.

const KOMMANDANT := Karte.KOMMANDANT

var bot: BotApi = null
var warte := 0
var schritt := 0
var fehler: Array[String] = []


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("paul")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var sp: Node = load("res://main.tscn").instantiate()
	root.add_child(sp)
	bot = BotApi.new(sp)
	warte = 8


func s() -> Node:
	return bot.spiel


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var jetzt := schritt
	schritt += 1
	match jetzt:
		0: _regeln()
		1: _koffer()
		2: _figur()
		3: _laden()
		4: _gold()
		5: _stand()
		6:
			print("TEST PAUL OK" if fehler.is_empty() else "TEST PAUL FEHLER: %s" % ", ".join(fehler))
			quit(0 if fehler.is_empty() else 1)
	return false


func _frei() -> Vector2i:
	var k: Karte = s().karte
	for x in range(Werte.ZONE_SPALTEN + 4, Werte.SPALTEN - 3):
		for y in range(2, Werte.ZEILEN - 2):
			var z := Vector2i(x, y)
			var ok := true
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					if not k.ist_bebaubar(z + Vector2i(dx, dy)):
						ok = false
			if ok:
				return z
	return Karte.KEINE


func _regeln() -> void:
	pruefe(Werte.anfuehrer == "paul", "Anführer Paul")
	pruefe(Werte.zinsen(100, 5) == 2 and Werte.zinsen(1000, 5) == 2 + 7 + 20 + 60, "Zinsen umgedreht: 100 → %d, 1000 → %d" % [Werte.zinsen(100, 5), Werte.zinsen(1000, 5)])
	pruefe(Werte.zinsen(2000, 5) > Werte.zinsen(1000, 5) + 150, "Zinsen über 1000 mit 16 %%: %d" % Werte.zinsen(2000, 5))
	pruefe(Werte.kosten_wall() == Werte.KOSTEN_WALL, "Erdwall normal (%d)" % Werte.kosten_wall())
	pruefe(Erfolge.SPARER_BUDGET == 1250, "Sparer: 1250")


func _koffer() -> void:
	while s().welle < 2:
		s()._naechste_bauphase()
	var p: PaulModus = s().paul
	pruefe(p != null, "Paul-Teil angelegt")
	if p == null:
		return
	pruefe(p.angebot.size() == Werte.PAUL_KARTEN and p.wahl_rest == 1 and p.tafel.modus == "koffer", "Koffer offen mit %d Karten" % p.angebot.size())
	var id := str(p.angebot[0]["id"])
	s().budget = 500
	var preis := p.misch_preis()
	pruefe(p.neu_mischen() == "" and int(s().budget) == 500 - preis, "Neu mischen kostet %d" % preis)
	p.karte_nehmen(0)
	pruefe((s().auftrag["liste"] as Array).size() == 1 and p.angebot.is_empty() and p.wahl_rest == 0, "Karte genommen, Koffer leer")
	# Reichtum: viel Geld → mehr seltene Karten
	s().welle = 8
	var arm := 0
	var reich := 0
	for i in 200:
		s().budget = 100
		for l: Dictionary in Auftraege.angebot(s(), 3, []):
			if int(Auftraege.eintrag(str(l["id"]))["stufe"]) >= 2:
				arm += 1
		s().budget = 3000
		for l: Dictionary in Auftraege.angebot(s(), 3, []):
			if int(Auftraege.eintrag(str(l["id"]))["stufe"]) >= 2:
				reich += 1
	pruefe(reich > arm * 1.3, "Reichtum: seltene Karten %d (reich) vs. %d (arm)" % [reich, arm])
	s().welle = 2
	# Marken → Beförderung
	p.marken = 0
	for i in 3:
		p.erfuellt(Auftraege.eintrag("mauerbau"))
	pruefe(p.stufe == 1 and p.perk_offen == 1 and p.perk_angebot.size() == 3, "3 Marken → Beförderung, 3 Perks zur Wahl")
	var perk := str(p.perk_angebot[0])
	p.perk_waehlen(perk)
	pruefe(int(p.perks.get(perk, 0)) == 1 and p.perk_offen == 0, "Perk %s gewählt" % perk)
	p.perk_waehlen("zinseszins")   # nicht im Angebot: nichts
	p.perks["zinseszins"] = 1
	Werte.PAUL_ZINS_PLUS = 0.03
	pruefe(Werte.zinsen(100, 5) == 5, "Zinseszins: 100 → %d" % Werte.zinsen(100, 5))
	Werte.PAUL_ZINS_PLUS = 0.0
	p.perks.erase("zinseszins")


func _figur() -> void:
	s().budget = 1000
	var z := _frei()
	pruefe(s().kosten(KOMMANDANT) == 150, "Figur 150")
	pruefe(s().baue(z, KOMMANDANT, true) and s().kommandant != null and s().kommandant.kit is FigurPaul, "Figur Paul gekauft, Kit FigurPaul")
	pruefe(int(s().budget) == 850, "150 bezahlt")
	var k: Kommandant = s().kommandant
	var kit: FigurPaul = k.kit
	pruefe(k._sprite._bilder.size() == 6 and k._sprite.texture != null, "Blatt mit 6 Zeilen")
	var t0 := float(k.daten["tempo"])
	k.taste_q(k.position)
	pruefe(is_equal_approx(float(k.daten["tempo"]), t0 * 2.0), "Q: Sprint doppelt")
	kit.weiter(3.5)
	pruefe(is_equal_approx(float(k.daten["tempo"]), t0), "Q: Sprint endet")
	# Kleingeld
	var p: PaulModus = s().paul
	s()._welle["leben_faktor"] = 1.0
	var g: Gegner = s()._neuer_gegner("hund", s().karte.zelle_bei(k.position), 0)
	g.position = k.position + Vector2(10, 0)
	p.gegner_besiegt(g, 10)
	pruefe(p.muenzen.size() == 1, "Kleingeld: Münze liegt")
	var b0: int = s().beute
	pruefe(p.muenze_aufheben(k.position, Werte.ZELLE) and int(s().beute) == b0 + 5, "Kleingeld: aufgehoben, +5 Beute")
	# Reality Shift
	s().karte.cp_feind[0] = true
	s().beute = 40
	var t := k.taste_r(k.position)
	pruefe(not s().karte.cp_feind[0] and int(s().beute) == 0 and kit.shift_genutzt, "R: Reality Shift („%s“)" % t)
	pruefe(k.taste_r(k.position).contains("einmal je Partie"), "R: nur einmal je Partie")
	g.queue_free()
	s().gegner.erase(g)


func _laden() -> void:
	var p: PaulModus = s().paul
	pruefe(p.taste_8() and p.tafel.modus == "laden", "[8] mit Figur öffnet den Laden")
	p.tafel.zu()
	# ein freier Erdwall
	s().budget = 2000
	var w := _frei() + Vector2i(4, 0)
	s().freie_waelle = 5
	pruefe(s().baue(w, Karte.WALL, true), "Erdwall gebaut")
	p.laden_waehlen("kapsel")
	pruefe(p.platzieren == "kapsel", "Kapselautomat wird gesetzt")
	var b0: int = s().budget
	var t := p._setzen(w)
	pruefe(p.bauten.get(w, "") == "kapsel" and int(s().budget) == b0 - 120, "Kapselautomat auf dem Wall („%s“)" % t)
	pruefe(s().bau_hindernis(w, Karte.STELLUNG) != "", "Keine Stellung auf dem Laden-Bau")
	b0 = s().budget
	var k1 := p.kapsel_ziehen()
	var k2 := p.kapsel_ziehen()
	pruefe(k1 != "" and k2 != "" and int(s().budget) <= b0 - Werte.PAUL_KAPSEL_PREIS + 150, "Kapsel: gratis, dann 40 („%s“ / „%s“)" % [k1, k2])
	b0 = s().budget
	var tw := p.wette_setzen(0)
	pruefe(not p.wette.is_empty() and int(s().budget) < b0, "Wette gesetzt („%s“)" % tw)
	var einsatz := int(p.wette["einsatz"])
	b0 = s().budget
	p.runde_ende(0, 60.0)
	pruefe(int(s().budget) == b0 + roundi(einsatz * 1.8) and p.wette.is_empty(), "Wette gewonnen: × 1,8")
	p.bauten[w + Vector2i(0, 1)] = "schwein"
	s().budget = 400
	p.schwein_einzahlen()
	pruefe(p.schwein == 100 and int(s().budget) == 300, "Sparschwein: Viertel eingezahlt")
	p.runde_ende(0, 60.0)
	pruefe(p.schwein == 112, "Sparschwein: +12 %%")
	p.bauten.erase(w + Vector2i(0, 1))
	p.schwein = 0


func _gold() -> void:
	var p: PaulModus = s().paul
	s().budget = 5000
	p.welle_beginnt()
	pruefe(is_equal_approx(p.gold_faktor, 2.0), "Goldene Munition: 5000 Gold → ×%.2f (ohne Deckel)" % p.gold_faktor)
	s().budget = 1000
	p.einbruch()
	pruefe(int(s().budget) == 970, "Plünderung: −3 %% (%d)" % s().budget)


func _stand() -> void:
	var p: PaulModus = s().paul
	p.marken = 2
	p.perks["trinkgeld"] = 1
	var d := p.speichern()
	p.marken = 0
	p.perks.clear()
	p.laden(d)
	pruefe(p.marken == 2 and int(p.perks.get("trinkgeld", 0)) == 1 and p.bauten.size() >= 1, "Spielstand: Marken, Perks, Bauten")
