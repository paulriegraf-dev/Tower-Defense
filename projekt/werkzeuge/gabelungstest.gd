extends SceneTree
## Gabelung bei Rang II als eigener Moment, headless: Rundenende mit dem sechsten Bau-Auftrag → Beförderung → Gabelung →
## Koffer. Schließen nur durch Wahl oder „Später wählen“, die Wahl wirkt auf Lohn und Ziele der Akten im Koffer, Laden
## verliert nichts, der Wellenstart räumt die Tafel weg. Dazu die Tonhöhen-Reihe beim Abhaken (PaulNachlauf).
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/gabelungstest.gd
## Am Ende „TEST GABELUNG OK“ oder die Fehler.

var spiel: Node
var warte := 8
var schritt := 0
var fehler: Array[String] = []
var bilder := 0


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("paul")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ende() -> void:
	print("TEST GABELUNG OK" if fehler.is_empty() else "TEST GABELUNG FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func p() -> PaulModus:
	return spiel.paul


func _akte(id: String) -> Dictionary:
	return Auftraege.lauf_neu(spiel, Auftraege.eintrag(id))


## Spielstand wie in der Datei: einmal durch JSON und zurück.
func _laden() -> void:
	p().laden(JSON.parse_string(JSON.stringify(p().speichern())))


func _runde(auftraege: Array) -> void:
	p().tafel.zu(false)
	p().angebot = []
	spiel.starte_welle(true)
	(spiel.get("_schlange") as Array).clear()
	for g: Variant in spiel.gegner.duplicate():
		spiel.gegner_entfernt(g)
	var a := Auftraege.paket(spiel)
	a.erase("bestand")
	a["liste"] = auftraege
	a["zaehler"] = {"bau:wall": 5}
	spiel.auftrag = a
	spiel._auftrag_pruefen("welle")


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if spiel.get("paul") == null:
		while int(spiel.welle) < 2:
			spiel._naechste_bauphase()
		return false
	var t: PaulTafel = p().tafel
	bilder += 1
	if bilder > 60 * 30:
		pruefe(false, "Schritt %d hängt (Tafel „%s“, Reihe „%s“)" % [schritt, t.modus, t.nachlauf.stufe])
		ende()
		return false
	match schritt:
		0:
			_reihe_pruefen()
			_liste_pruefen()
			spiel.welle = 6
			p().richtung_zahl = {"bau": 5}
			p().spezial = {}
			p().gabel_offen = []
			p().gabel_spaeter = []
			p().perk_offen = 1
			p().perk_angebot = ["trinkgeld", "zinseszins", "abrissprofi"]
			_runde([{"id": "mauerbau", "ziele": [1.0], "budget": 40, "welle_ok": false, "fertig": ""}])
			_weiter()
		1:
			if int(spiel.phase) != 0 or t.nachlauf.laeuft():
				return false
			pruefe(p().rang("bau") == 2 and p().gabel_offen == ["bau"], "sechster Bau-Auftrag: Rang II, Gabelung offen")
			pruefe(t.modus == "perks", "nach den Stempeln zuerst die Beförderung (%s)" % t.modus)
			p().perk_waehlen("zinseszins")
			t.zu()
			pruefe(t.modus == "gabel" and t.gabel.r == "bau", "nach der Beförderung die Gabelung (%s)" % t.modus)
			t.zu()
			pruefe(t.modus == "gabel", "schließt nicht ohne Wahl")
			p().angebot = [_akte("schraeglage"), _akte("mauerbau"), _akte("turmzwillinge")]
			t.gabel.auf("bau")
			pruefe(str(t.gabel.infos[0]["bringt"]).contains("2") and int(t.gabel.infos[0]["neu"]) > int(t.gabel.infos[0]["alt"]),
				"Karte Architekt: %s %s, %s → %s" % [t.gabel.infos[0]["bringt"], t.gabel.infos[0]["beispiel"], t.gabel.infos[0]["alt"], t.gabel.infos[0]["neu"]])
			_laden()
			pruefe(p().gabel_offen == ["bau"] and p().gabel_faellig() == "bau" and p().angebot.size() == 3, "Laden mitten in der Gabelung: Wahl und Koffer sind noch da")
			t.gabel_vertagen()
			pruefe(t.modus == "koffer" and p().gabel_offen == ["bau"] and p().gabel_faellig() == "", "„Später wählen“: der Koffer kommt, die Gabelung bleibt offen")
			_laden()
			pruefe(p().gabel_spaeter == ["bau"], "vertagt steht im Spielstand")
			p().tafel.zu(false)
			pruefe(p().koffer_zeile() != "" and t.modus == "", "zugeklappt: Zeile „%s“ in der Auftragsliste" % p().koffer_zeile())
			t.koffer_auf()
			t.gabel_aus_koffer()
			pruefe(t.modus == "gabel", "Hinweis im Koffer öffnet die Wahl")
			t.gabel.waehle(0)
			_weiter()
		2:
			if t.modus != "koffer":
				return false
			pruefe(p().spezial.get("bau", "") == "architekt" and p().gabel_offen.is_empty() and p().gabel_spaeter.is_empty(), "Wahl gebucht, danach wieder der Koffer")
			var form := Auftraege.eintrag("schraeglage")
			var mauer := Auftraege.eintrag("mauerbau")
			var lauf: Dictionary = p().angebot[0]
			pruefe(is_equal_approx(p().lohn_mal(form) - p().lohn_mal(form, false), 0.5) and is_equal_approx(p().lohn_mal(mauer), p().lohn_mal(mauer, false)),
				"Lohn Formation ×%.2f statt ×%.2f, Mauerbau gleich" % [p().lohn_mal(form), p().lohn_mal(form, false)])
			pruefe(p().lohn(lauf.duplicate(), form, 100) == roundi(100 * p().lohn_mal(form)), "gebuchter Lohn = Lohn auf der Akte")
			pruefe(str(p().spez_auf(lauf, form).get("id", "")) == "architekt" and p().spez_auf(p().angebot[1], mauer).is_empty(), "nur die passende Akte trägt das Zeichen")
			_laden()
			pruefe(p().spezial.get("bau", "") == "architekt" and p().lohn_mal(form) > p().lohn_mal(form, false), "Laden behält die Spezialisierung")
			# kleineres Ziel: die Akte liegt schon im Koffer
			p().richtung_zahl["kampf"] = 6
			p().gabel_offen = ["kampf"]
			p().angebot = [_akte("turmrekord"), _akte("turmschuetzen")]
			var alt := float(p().angebot[0]["ziele"][0])
			p().gabel_waehlen("kampf", 0)
			pruefe(float(p().angebot[0]["ziele"][0]) == roundf(alt * 0.8) and p().angebot[0].has("ziel_alt"), "Scharfschütze verkleinert das Ziel im offenen Koffer: %d → %d" % [int(alt), int(p().angebot[0]["ziele"][0])])
			# ohne Beförderung: die Gabelung kommt direkt, der Wellenstart räumt alles weg
			t.zu(false)
			p().perk_offen = 0
			p().perk_angebot = []
			p().marken = 0
			p().richtung_zahl["umbau"] = 6
			p().gabel_offen = ["umbau"]
			p().bauphase()
			pruefe(t.modus == "gabel" and t.gabel.r == "umbau", "ohne Beförderung kommt die Gabelung zuerst (%s)" % t.modus)
			p().welle_beginnt()
			pruefe(t.modus == "" and not t.koffer_danach, "Wellenstart schließt, kein Koffer in die Welle hinein")
			pruefe(p().gabel_faellig() == "umbau", "nicht gewählt: kommt in der nächsten Bauphase wieder")
			for r: String in Werte.PAUL_GABELUNG:
				for i in 2:
					var inf := PaulGabelBild.info(p(), r, i)
					print("     %s: %s | %s | %s: %s → %s" % [Werte.PAUL_GABELUNG[r][i]["name"], inf["zahl"], inf["bringt"], inf["beispiel"], inf["alt"], inf["neu"]])
					pruefe(inf["zahl"] != "" and inf["bringt"] != "" and inf["neu"] != "", "Karte %s vollständig" % Werte.PAUL_GABELUNG[r][i]["name"])
			ende()
	return false


func _weiter() -> void:
	schritt += 1
	bilder = 0


## Tonhöhen-Reihe: je erledigtem Auftrag ein Halbton, Deckel eine Oktave, Glocke ab dem vierten.
func _reihe_pruefen() -> void:
	var gut := is_equal_approx(PaulNachlauf.halbton(1), 1.0)
	for nr in range(1, 13):
		gut = gut and absf(PaulNachlauf.halbton(nr + 1) / PaulNachlauf.halbton(nr) - 1.0595) < 0.0001
	pruefe(gut, "je Auftrag ×1,0595: %s" % ", ".join(range(1, 8).map(func(n: int) -> String: return "%.3f" % PaulNachlauf.halbton(n))))
	pruefe(is_equal_approx(PaulNachlauf.halbton(13), 2.0) and is_equal_approx(PaulNachlauf.halbton(40), 2.0), "höchstens eine Oktave")
	pruefe(not PaulNachlauf.glocke(3) and PaulNachlauf.glocke(4), "Glocke ab dem vierten Auftrag")
	pruefe(Ton.da("paul_serie") and Ton.da("paul_serie_ende"), "Klänge der Reihe sind da")


## Lange Auftragsliste: bleibt über der Outfit-Leiste, gekürzte Aufträge findet die Maus.
func _liste_pruefen() -> void:
	var h: Node = spiel._hud
	var vorher: Array = h._auftrag_zeilen
	var koffer: String = h._koffer_zeile
	h._koffer_zeile = "[K] Koffer"
	for n: int in [2, 12]:
		h._auftrag_zeilen = range(n).map(func(i: int) -> Dictionary: return {"stufe": 0, "name": "Mauerbau", "stand": "", "pflicht": false, "lohn": "+40",
			"text": "Bau 5 Erdwälle", "zustand": "ja" if i == 1 else "", "teile": []})
		h._miss_auftraege()
		var kurz: Array = h._auftrag_zeilen.map(func(z: Dictionary) -> bool: return z["kurz"])
		pruefe(h.AUFTRAG_OBEN + h._auftrag_hoch <= h.AUFTRAG_UNTEN, "%d Aufträge: Liste endet bei %.0f" % [n, h.AUFTRAG_OBEN + h._auftrag_hoch])
		if n == 2:
			pruefe(not kurz.has(true), "kurze Liste bleibt ungekürzt")
			continue
		pruefe(kurz[1] and kurz[11] and not kurz[0], "erledigte und untere Aufträge sind gekürzt, der oberste nicht")
		h._auftraege.visible = true
		var modus: String = p().tafel.modus
		p().tafel.modus = ""
		pruefe(h._auftrag_bei(Vector2(50, h._auftrag_hoch - 12.0 - 5.0)) == 11 and h._auftrag_bei(Vector2(50, 10)) == -1 and h._auftrag_bei(Vector2(300, 100)) == -1,
			"Maus findet den gekürzten Auftrag")
		p().tafel.modus = modus
	h._auftrag_zeilen = vorher
	h._koffer_zeile = koffer
	h._miss_auftraege()
