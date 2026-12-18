extends SceneTree
## 22.11.; 2.12. (Block L4) neu: Übungsgelände des Brakk-Modus (scripts/brakk_tutorial.gd) und Hilfe-Fenster
## (scripts/brakk_hilfe.gd) headless prüfen.
##
##   godot --headless --path . -s werkzeuge/brakktutorialtest.gd
##
## Partie 1: Frage kommt beim ersten Brakk-Mode, „Später“ lässt den Merker offen. Partie 2: „Nein, danke“ → Partie 3 ohne
## Frage. Partie 4: [Enter] startet das Übungsgelände – erst nach der Antwort landet Brakk; Funkspruch, Parkour,
## Schießstand, Hilfe-Fenster am Terminal, Kapitel Buchstabe für Buchstabe, „Alles erklären“, Schalter, Probewelle,
## Pausenmenü, Übersicht, „Einsatz starten“. Partie 5: keine Frage mehr, echter Einsatz.
## Schreibt wie das Spiel in user:// – eigenen APPDATA setzen.
## Handy (TD_TOUCH=1): Partie 1 ohne Frage (am Handy wird nie gefragt), das Übungsgelände kommt wie aus dem Startmenü
## (BrakkTutorial.direkt); Pult und Lichtterminal über den Kontextknopf, Hilfe mit Tippen statt Tasten.

const ZAEHLEN_REST := 3.1                # länger als der Countdown 3-2-1

var spiel: Node
var ego: EgoModus
var tut: BrakkTutorial
var partie := 0
var schritt := 0
var warte := 0
var t0 := 0
var fehler: Array[String] = []
var geprueft := 0
var merk := {}
var touch := Touch.ohne_maus()


func _initialize() -> void:
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	Profil.setze_einstellung(BrakkTutorial.MERKER, "")
	_neue_partie()


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _neue_partie() -> void:
	if spiel != null:
		spiel.queue_free()
		spiel = null
	partie += 1
	tut = null
	ego = null
	schritt = 0
	Werte.setze_anfuehrer("brakk")
	if Werte.karte_name != "paulland" or not Werte.karte_gross:
		Werte.karte_name = "paulland"
		Werte.setze_karte(true)
		Werte.speichere_einstellungen()
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	warte = 20
	t0 = Time.get_ticks_msec()
	print("--- Partie %d" % partie)


func merker() -> String:
	return str(Profil.einstellung(BrakkTutorial.MERKER, ""))


func taste(k: Key) -> void:
	for an: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = an
		Input.parse_input_event(e)


## Brakk vor das Pult stellen und die Taste anschauen (die Kamera folgt ein Bild später: mehrmals aufrufen).
func zielen(p: BrakkPult, id: String) -> void:
	var i := 0
	for j in p.tasten.size():
		if str(p.tasten[j]["id"]) == id:
			i = j
	var vor := p.to_global(Vector3(0, 0, 1.1))
	spiel.kommandant.position = spiel.karte.position + Vector2(vor.x, vor.z) * float(Werte.ZELLE)
	var kam: Camera3D = spiel.hd.get("kamera")
	var zu := p.ort_von(i) - kam.global_position
	ego.gier = atan2(-zu.x, -zu.z)
	ego.nick = atan2(zu.y, Vector2(zu.x, zu.z).length())


func weiter(bilder: int = 3) -> void:
	schritt += 1
	warte = bilder
	t0 = Time.get_ticks_msec()


func ende() -> void:
	print("TEST BRAKKTUTORIAL OK (%d Prüfungen)" % geprueft if fehler.is_empty() else "TEST BRAKKTUTORIAL FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if Time.get_ticks_msec() - t0 > 60000:
		pruefe(false, "Partie %d, Schritt %d: hängt" % [partie, schritt])
		ende()
		return true
	if ego == null:
		ego = spiel.ego
		warte = 10
		return false
	match partie:
		1:
			if touch:
				_handy_ohne_frage()
			else:
				_frage("spaeter")
		2:
			_frage("abgelehnt")
		3:
			pruefe(spiel.tutorial == null, "Partie 3: keine Frage (Merker \"%s\")" % merker())
			Profil.setze_einstellung(BrakkTutorial.MERKER, "")
			_neue_partie()
		4:
			_uebung()
		5:
			if ego.landet():
				return false
			pruefe(spiel.tutorial == null and int(spiel.budget) < 1000 and ego.brakk.fortschritt.stufe == 1 and not ego.brakk.fortschritt.alle_frei,
				"Partie 5: echter Einsatz – keine Frage, Startbudget, Stufe 1")
			pruefe(ego.kulisse.modus == "classic", "Partie 5: Abendhimmel")
			ende()
	return false


func _frage(antwort: String) -> void:
	tut = spiel.tutorial as BrakkTutorial
	pruefe(tut != null and tut._frage, "Partie %d: die Frage kommt (Merker \"%s\")" % [partie, merker()])
	if tut == null:
		ende()
		return
	pruefe(not ego._frei() and ego.landet() and not ego.landung._schritte.has("saeule"), "Partie %d: solange gefragt wird, ist die Maus frei und Brakk noch nicht gelandet" % partie)
	if antwort == "spaeter":
		tut._btn_nein.pressed.emit()
		pruefe(merker() == "" and BrakkTutorial.letzter_ausgang == "spaeter", "„Später“: Merker bleibt leer")
	else:
		tut._btn_ablehnen.pressed.emit()
		pruefe(merker() == "abgelehnt", "„Nein, danke“: Merker \"abgelehnt\"")
	pruefe(spiel.tutorial == null, "nach der Antwort läuft kein Tutorial")
	_neue_partie()


## Handy: keine Frage beim ersten Brakk-Mode; weiter mit dem Übungsgelände wie aus dem Startmenü.
func _handy_ohne_frage() -> void:
	pruefe(spiel.tutorial == null and merker() == "", "Handy: keine Frage beim ersten Brakk-Mode (Merker \"%s\")" % merker())
	BrakkTutorial.direkt = true
	partie = 3
	_neue_partie()


## Handy: den goldenen Kontextknopf antippen (statt [F]).
func _kontext() -> void:
	pruefe(ego.touch._aktion_text() != "", "Handy: Kontextknopf zeigt „%s“" % ego.touch._aktion_text())
	ego.touch._tippen("aktion")


func _uebung() -> void:
	var f: BrakkFortschritt = ego.brakk.fortschritt
	var h: BrakkHilfe = ego.hilfe
	match schritt:
		0:
			tut = spiel.tutorial as BrakkTutorial
			if touch:
				pruefe(tut != null and not tut._frage, "Handy: Übungsgelände wie aus dem Startmenü, ohne Frage")
			else:
				pruefe(tut != null and tut._frage, "Partie 4: die Frage kommt wieder nach dem Leeren des Merkers")
				taste(KEY_ENTER)   # Ja ist der Standard
			weiter()
		1:
			pruefe(not tut._frage and merker() == "gespielt", "Übungsgelände gestartet, Merker \"gespielt\"")
			pruefe(int(spiel.budget) >= BrakkTutorial.UEBUNG_BUDGET / 2, "Übungsbudget")
			pruefe(tut._wall_a.size() == 3 and tut._wall_b.size() == 3, "Parkour gebaut")
			pruefe(f.stufe == BrakkFortschritt.STUFE_HOECHST and f.finger() == 5 and f.frei("zeitlupe"), "alle Stufen frei: Stufe %d, %d Finger" % [f.stufe, f.finger()])
			pruefe(ego.landet() and not tut._wurzel.visible, "erst die Landung, dann der Funkspruch")
			weiter()
		2:
			if tut.funk != "spricht":
				return
			pruefe(not ego.landet() and ego.kulisse.modus == "uebung", "gelandet, Morgenhimmel über dem Übungsgelände")
			merk["zeichen"] = tut._text.visible_characters
			weiter(15)
		3:
			pruefe(tut._text.visible_characters > int(merk["zeichen"]) and tut._text.visible_characters < tut._text.text.length(), "Funkspruch erscheint Buchstabe für Buchstabe")
			tut._gezeigt = 10000.0
			tut._funk_rest = 0.05
			weiter(20)
		4:
			pruefe(tut.funk == "vorbei" and not tut._wurzel.visible, "danach kein Tutorial-Fenster mehr")
			pruefe(not tut.sperrt_welle() and ego._countdown < 0.0, "keine Sperre, kein Countdown")
			weiter()
		5:
			if tut._ziele_uebrig() == 0:
				return
			pruefe(tut._ziele_uebrig() >= 3, "Schießstand: %d Zielscheiben" % tut._ziele_uebrig())
			tut._ziele_weg()
			weiter(5)
		6:
			if tut._ziele_uebrig() == 0:
				return
			var ue := tut._ue
			var n := int(merk.get("pult", 0))
			if n == 0:
				pruefe(true, "abgeräumte Scheiben stehen wieder (%d)" % tut._ziele_uebrig())
				# Hangar und Schießstand-Challenge: am Pult [F] auf START, 3-2-1, 30 s, Rekord im Profil
				pruefe(tut._hangar != null and tut._hangar.visible and ue != null and ue.stand_pult != null
					and ue.boegen.has("stand") and ue.boegen.has("parkour"), "Hangar mit Pult und Torbögen")
				merk["vorher"] = spiel.kommandant.position
				Profil.setze_einstellung(tut._rekord_name(tut._stufe), 0)
			var fz: Array = ue.f_ziel()
			if n < 3 or (n < 60 and (fz.is_empty() or str(fz[1]) != "start")):   # bis die Kamera wirklich auf START steht
				zielen(ue.stand_pult, "start")
				merk["pult"] = n + 1
				warte = 2
				return
			var b: Kommandant = spiel.kommandant
			if touch:
				_kontext()
				pruefe(tut._zaehlen > 0.0, "Kontextknopf auf START: Countdown (%.1f s)" % tut._zaehlen)
			else:
				pruefe(tut.pult_f() and tut._zaehlen > 0.0, "[F] auf START: Countdown (%.1f s)" % tut._zaehlen)
			tut._hangar_weiter(ZAEHLEN_REST)
			pruefe(tut._challenge > 0.0, "nach 3-2-1 läuft die Challenge (%.1f s)" % tut._challenge)
			b.position = merk["vorher"]
			tut._punkte = 7
			tut._challenge = 0.001
			tut._hangar_weiter(0.016)
			pruefe(tut._challenge <= 0.0 and tut._ergebnis == 7 and int(Profil.einstellung(tut._rekord_name(tut._stufe), 0)) == 7,
				"Challenge endet, Ergebnis 7 am Pult, Rekord gespeichert")
			Profil.setze_einstellung(tut._rekord_name(tut._stufe), 0)
			# an das Terminal: [F] öffnet die Hilfe
			ego.gier = PI / 2.0
			pruefe(ego.ringwerk._am_terminal(), "Brakk steht am Lichtterminal (Start an der Basis)")
			if touch:
				_kontext()
			else:
				ego.ringwerk.am_terminal_f()
			weiter()
		7:
			pruefe(h != null and h.am_terminal and paused, "[F] am Terminal: Hilfe-Fenster offen, das Spiel steht")
			if touch:
				var ohne_tasten := true
				for k: Dictionary in h._liste:
					ohne_tasten = ohne_tasten and not str(k.get("text", "")).contains("[F]")
				pruefe(h._liste.size() >= 5 and ohne_tasten, "Handy: %d Kapitel ohne Tastennamen" % h._liste.size())
			else:
				pruefe(h._liste.size() == 8, "%d Kapitel (7 + Übungsgelände)" % h._liste.size())
			pruefe(not ego._frei() and ego._hud_aus(), "Ego-Sicht wartet")
			merk["kapitel"] = h.kapitel
			h._waehle(4)
			weiter(12)
		8:
			pruefe(h._text.visible_characters > 0 and h._text.visible_characters < h._text.text.length(), "Kapitel „%s“ tippt sich (%d Zeichen)" % [h._liste[h.kapitel]["name"], h._text.visible_characters])
			h._alles_erklaeren()
			h._gezeigt = 10000.0
			h._fertig_seit = 1000.0
			weiter(4)
		9:
			pruefe(h.alles and h.kapitel == 1, "„Alles erklären“ geht zum nächsten Kapitel (%d)" % h.kapitel)
			if touch:
				h.alles = false
				h._waehle(2)   # Kapitel angetippt
			else:
				taste(KEY_DOWN)
			weiter()
		10:
			pruefe(not h.alles and h.kapitel == 2, "[↓] wählt selbst, die Erklärung hält an")
			# Schalter
			f.ringe.assign(["laser", "durchschuss", "feuerteam"])
			for r: String in f.ringe:
				f.ring_stufen[r] = 1
			tut.schalte_stufen()
			pruefe(f.stufe == 1 and not f.alle_frei and not f.stufen_fest and f.ringe.size() == f.finger() and not f.frei("zeitlupe"), "„Alle Stufen frei“ aus: Stufe 1 wie im Einsatz, überzählige Ringe zurück (%d)" % f.ringe.size())
			tut.schalte_stufen()
			pruefe(f.stufe == BrakkFortschritt.STUFE_HOECHST and f.alle_frei, "… und wieder an")
			tut.schalte_schnell()
			pruefe(tut.schnell, "„Abklingzeiten −80 %“ an")
			if touch:
				h.schliessen()   # „Schließen“ angetippt
			else:
				taste(KEY_F)
			weiter()
		11:
			pruefe(ego.hilfe == null and not paused, "[F] schließt, das Spiel läuft weiter")
			ego.saeule._saeule_rest = 10.0
			merk["t"] = Time.get_ticks_msec()
			weiter(40)
		12:
			var sek := (Time.get_ticks_msec() - int(merk["t"])) / 1000.0
			var weg := 10.0 - ego.saeule._saeule_rest
			pruefe(weg > sek * 3.5, "Lichtsäule lädt schneller: %.1f s Abklingzeit in %.1f s" % [weg, sek])
			tut.schalte_schnell()
			ego.ringwerk._terminal_auf()
			if touch:
				ego.ringwerk.hilfe_auf()   # Reiter „Hilfe“ angetippt
			else:
				taste(KEY_H)
			weiter()
		13:
			pruefe(h != null and not ego._terminal.visible, "[H] im Lichtterminal: Hilfe")
			h._zu_den_ringen()
			pruefe(ego._terminal.visible and ego.hilfe == null, "Reiter „Ringe“ führt zurück")
			ego._terminal.visible = false
			spiel._hud.pause_an()
			var namen: Array = spiel._hud._pause_knoepfe.map(func(k: Variant) -> String: return str(k.beschriftung))
			pruefe(namen.has("Steuerung"), "Pausenmenü: Eintrag „Steuerung“ (%s)" % ", ".join(PackedStringArray(namen)))
			BrakkHilfe.oeffne(spiel)
			weiter()
		14:
			pruefe(h != null and not h.am_terminal, "Hilfe aus dem Pausenmenü")
			h.schliessen()
			pruefe(paused and spiel._hud.pausiert(), "geschlossen: das Pausenmenü steht noch")
			spiel._hud.pause_aus()
			var karte := BrakkHilfe.lexikon_karte()
			pruefe((karte["abschnitte"] as Array).size() >= (1 if touch else 5), "Übersicht: Karte „Steuerung“ mit %d Abschnitten" % (karte["abschnitte"] as Array).size())   # Handy: Kapitel ohne Tastenzeilen
			spiel.starte_welle()
			weiter(5)
		15:
			if schritt == 15 and not merk.has("welle"):
				merk["welle"] = true
				pruefe(spiel.phase == 1 and tut._ziele_uebrig() == 0, "Probewelle läuft, die Scheiben sind weg")
				Engine.time_scale = 8.0
			pruefe_still(int(spiel.leben) > 0 and int(spiel.phase) != 2, "Übungsgelände geht nicht verloren")
			if spiel.phase != 0:
				if Time.get_ticks_msec() - t0 > 8000:
					for g: Variant in spiel.gegner.duplicate():   # niemand schießt: nach 8 s selbst aufräumen
						spiel.gegner_entfernt(g as Gegner)
				return
			Engine.time_scale = 1.0
			pruefe(int(spiel.welle) == 2, "nach der Probewelle wieder Bauphase (Runde %d)" % int(spiel.welle))
			spiel.welle = BrakkTutorial.RUNDEN + 1
			weiter()
		16:
			pruefe(int(spiel.welle) == 1, "nach Runde %d geht es wieder bei 1 los" % BrakkTutorial.RUNDEN)
			pruefe(spiel._protokoll.has("sandbox_sprung"), "keine Erfolge aus dem Übungsgelände")
			if touch:
				_kontext()
			else:
				ego.ringwerk.am_terminal_f()
			weiter()
		17:
			h._einsatz()
			pruefe(BrakkTutorial.letzter_ausgang == "einsatz" and spiel.tutorial == null and not paused, "„Einsatz starten“ beendet das Übungsgelände")
			_neue_partie()


func pruefe_still(ok: bool, text: String) -> void:
	if not ok:
		pruefe(false, text)
		ende()
