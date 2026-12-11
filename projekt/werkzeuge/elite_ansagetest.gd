extends SceneTree
## Elitewellen: kurze Ansagen im „Neu“-Feld der Bauphase und die Karte „Eliten und Bosse“ in der Übersicht [I].
##   A Kurztexte: jeder Akt hat special_kurz und boss_kurz (höchstens 60 Zeichen, ohne Ziffern, mit Englisch).
##   B Neu-Feld R2–R8 und R12 (fester Samen), Deutsch und Englisch: Akt-Zeile nur zu Aktbeginn, Boss-Zeile allein,
##     Neuheiten aus Runden mit Ansage in der nächsten Bauphase ohne Ansage nachgeholt, keine Myriaden-Elite.
##   C Übersicht: Karte „Eliten und Bosse“ im Reiter Regeln, aufgedeckte Akte mit langem Text, künftige unbekannt.
## Mit Ausgabeordner (Fenster, nicht headless) dazu Bilder des Neu-Felds in R3 und R6 auf Deutsch und Englisch.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elite_ansagetest.gd
##   TD_OFFLINE=1 godot --path . --fixed-fps 60 --resolution 1280x720 -s werkzeuge/elite_ansagetest.gd -- <Ordner>

const RUNDEN: Array[int] = [2, 3, 4, 5, 6, 7, 8, 12]
const BILD_RUNDEN: Array[int] = [3, 6]
const BILD_WARTEN := 400   # Bilder: erst wenn das Akt-Banner (5,5 s) wieder weg ist

var spiel: Node
var aus := ""
var warte := 20
var fehler: Array[String] = []
var schritte: Array = []   # [sprache, runde]
var i := -1
var frames := 0
var texte := {"de": {}, "en": {}}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and DisplayServer.get_name() != "headless":
		aus = a[0]
	BrakkTutorial.erzwingen = false
	Online.gesperrt = true
	Zufall.gewuenscht = 4711
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("ohne_spuren", true)
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	current_scene = spiel   # die Übersicht fragt die laufende Szene nach den Akten
	spiel.protokoll_an = false
	for sp in ["de", "en"]:
		for r in RUNDEN:
			schritte.append([sp, r])


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var ew: EliteWellen = spiel.elitewellen
	if i < 0:
		spiel.herausforderung = "elitewellen"
		ew.ziehe()
		print("Akte (Samen 4711): ", ew.akte)
		_pruefe_kurztexte()
		i = 0
		_naechster()
		return false
	frames += 1
	var sp: String = schritte[i][0]
	var r: int = schritte[i][1]
	var bild := aus != "" and BILD_RUNDEN.has(r)
	if frames < (BILD_WARTEN if bild else 3):
		return false
	texte[sp][r] = str(spiel._hud._neu_text)
	if bild:
		root.get_viewport().get_texture().get_image().save_png(aus.path_join("neu_r%d_%s.png" % [r, sp]))
		print("BILD neu_r%d_%s.png" % [r, sp])
	i += 1
	if i < schritte.size():
		_naechster()
		return false
	_pruefe_texte(ew)
	_pruefe_uebersicht()
	Sprache.setze("de")
	print("TEST ELITE-ANSAGEN %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
	return true


func _naechster() -> void:
	frames = 0
	Sprache.setze(str(schritte[i][0]))
	spiel._setze_runde(int(schritte[i][1]))
	var hud: Node = spiel._hud
	hud._touch_tipp = hud._neu   # Tafel mit dem Text des Neu-Felds wie beim Überfahren
	hud._touch_tipp_bis = hud._jetzt() + 1000.0


func _pruefe_kurztexte() -> void:
	Sprache.setze("en")
	for typ: String in Werte.ELITE_AKTE:
		var info: Dictionary = Werte.ELITE_AKTE[typ]
		for k in ["special_kurz", "boss_kurz"]:
			var t := str(info.get(k, ""))
			var en := TranslationServer.translate(t)
			var ziffern := RegEx.create_from_string("[0-9]").search(t) != null
			pruefe(t != "" and t.length() <= 60 and not ziffern and en != t and en.length() <= 60, "A %s.%s: „%s“ / „%s“" % [typ, k, t, en])
	Sprache.setze("de")


func _pruefe_texte(ew: EliteWellen) -> void:
	for sp in ["de", "en"]:
		print("--- Neu-Feld (%s)" % sp)
		for r in RUNDEN:
			print("R%d: %s" % [r, str(texte[sp][r]).replace("\n", " ⏎ ")])
	var de: Dictionary = texte["de"]
	var en: Dictionary = texte["en"]
	var neu := func(n: int) -> String: return str(Werte.NEUHEITEN.get(n, "")).substr(0, 18)
	pruefe(de[2] == "", "B R2 ohne Ansage und ohne Neuheit")
	pruefe(str(de[3]).begins_with("Akt 1: ") and str(de[3]).contains("Runde 3–6, Boss in Runde 6") and not str(de[3]).contains("\n"), "B R3 nur die Akt-Zeile")
	pruefe(str(de[4]).begins_with(neu.call(3)) and not str(de[4]).contains("Akt"), "B R4 holt die Neuheit aus R3 nach (Battlesphäre)")
	pruefe(str(de[5]).begins_with(neu.call(5)) and not str(de[5]).contains("Akt"), "B R5 nur ihre Neuheiten")
	pruefe(str(de[6]).begins_with("Boss: ") and not str(de[6]).contains("\n") and not str(de[6]).contains(neu.call(6)), "B R6 nur die Boss-Zeile")
	pruefe(str(de[7]).begins_with("Akt 2: ") and not str(de[7]).contains("\n"), "B R7 nur die Akt-Zeile (Akt 2 beginnt)")
	pruefe(str(de[8]).begins_with(neu.call(6)) and str(de[8]).contains(neu.call(8)), "B R8 holt die Schildträger-Neuheit aus R6 nach, dann die eigene")
	pruefe(str(de[12]).begins_with(neu.call(10)) and str(de[12]).contains(neu.call(11)) and str(de[12]).contains(neu.call(12)), "B R12 holt R10 und R11 nach")
	var ohne_elite := true
	for sp in ["de", "en"]:
		for r in RUNDEN:
			var t := str(texte[sp][r])
			if t.contains("Springer") or t.contains("Leaper") or t.contains("Elite voraus") or t.contains("Elite ahead"):
				ohne_elite = false
	pruefe(ohne_elite, "B nirgends eine Myriaden-Elite (Springer)")
	pruefe(str(en[3]).begins_with("Act 1: ") and str(en[3]).contains("Details: [I]") and str(en[6]).begins_with("Boss: ") and str(en[6]).contains("match is lost"), "B Englisch: Akt- und Boss-Zeile")
	var deutsch_rest := false
	for r in RUNDEN:
		var t := str(en[r])
		if t.contains("Runde") or t.contains("Nachlesen") or t.contains("Kommt er"):
			deutsch_rest = true
	pruefe(not deutsch_rest, "B Englisch ohne deutsche Reste")
	pruefe(ew.ansage(3).length() < 110 and ew.ansage(6).length() < 110, "B Ansagen kurz: %d / %d Zeichen" % [ew.ansage(3).length(), ew.ansage(6).length()])


func _pruefe_uebersicht() -> void:
	Sprache.setze("de")
	spiel._setze_runde(7)
	var lex: Lexikon = spiel._lexikon
	lex.zeige_eliten()
	var e: Dictionary = lex._daten[lex._reiter][lex._wahl[lex._reiter]]
	pruefe(lex.visible and lex._reiter == 3 and str(e.get("kennung", "")) == "Eliten", "C Übersicht öffnet bei „Eliten und Bosse“")
	var abschnitte: Array = e.get("abschnitte", [])
	var alles := ""
	for a: Array in abschnitte:
		alles += str(a[0]) + "\n" + "\n".join(a[2]) + "\n"
	var akt2: String = spiel.elitewellen.akte[1]
	pruefe(abschnitte.size() == 5, "C ein Abschnitt Bosse und vier Akte")
	pruefe(alles.contains("nur der Spawner-Hund kämpft"), "C Satz zu Bossen und Bodentruppen")
	pruefe(alles.contains(str(Werte.ELITE_AKTE[akt2]["special_text"])) and alles.contains(str(Werte.ELITE_AKTE[akt2]["boss_text"])), "C Akt 2 mit langem Special- und Boss-Text")
	pruefe(str((abschnitte[3] as Array)[2][0]) == "noch unbekannt" and str((abschnitte[4] as Array)[2][0]) == "noch unbekannt", "C Akte 3 und 4 noch unbekannt")
	lex.visible = false
	spiel.herausforderung = ""
	lex.visible = true
	var hat := (lex._daten[3] as Array).any(func(k: Dictionary) -> bool: return str(k.get("kennung", "")) == "Eliten")
	pruefe(not hat, "C ohne Elitewellen keine Karte")
	lex.visible = false
	spiel.herausforderung = "elitewellen"
