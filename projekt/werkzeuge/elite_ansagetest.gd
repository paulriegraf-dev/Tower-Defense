extends SceneTree
## Elitewellen: kurze Ansagen im „Neu“-Feld der Bauphase und die Karte „Eliten und Bosse“ in der Übersicht [I].
##   A Kurztexte: jeder Akt hat special_kurz und boss_kurz (höchstens 60 Zeichen, ohne Ziffern, mit Englisch).
##   B Neu-Feld (fester Samen, Akte R11–14 und R15–18), Deutsch und Englisch: vor R11 kein Akt, Akt-Zeile nur zu Aktbeginn, Boss-Zeile allein,
##     Neuheiten aus Runden mit Ansage in der nächsten Bauphase ohne Ansage nachgeholt, keine Myriaden-Elite.
##   C Übersicht: Karte „Eliten und Bosse“ im Reiter Regeln, aufgedeckte Akte mit langem Text, künftige unbekannt.
##   D Normales Spiel (Myriaden-Eliten, EliteAnsage): Bauphase vor R6 – Banner genau einmal, erst nach einem anderen
##     Banner und einer Sekunde Ruhe, Elite wartet mit Schild, „Neu“-Feld kurz, Englisch in R14; R6-Spawn ohne großes
##     Banner, nur der kurze Hinweis; Zwischenstand nach dem Banner, Fortsetzen ohne zweites Banner; Paul-Partie:
##     Rundenende R9 mit Abrechnung und Nachlauf, Banner erst danach; Rundenleiste und Übersicht mit den Eliten.
## Mit Ausgabeordner (Fenster, nicht headless) dazu Bilder des Neu-Felds in R11 und R14 auf Deutsch und Englisch.
## Mit Ausgabeordner und Sprache (de/en) nur Teil D mit Bildern in dieser Sprache.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elite_ansagetest.gd
##   TD_OFFLINE=1 godot --path . --fixed-fps 60 --resolution 1280x720 -s werkzeuge/elite_ansagetest.gd -- <Ordner> [de|en]

const RUNDEN: Array[int] = [2, 3, 6, 7, 10, 11, 12, 13, 14, 15, 16, 18]
const BILD_RUNDEN: Array[int] = [11, 14]
const BILD_WARTEN := 400   # Bilder: erst wenn das Akt-Banner (5,5 s) wieder weg ist

var spiel: Node
var aus := ""
var warte := 20
var fehler: Array[String] = []
var schritte: Array = []   # [sprache, runde]
var i := -1
var frames := 0
var texte := {"de": {}, "en": {}}
var nur_normal := false
var bild_sprache := "de"
var teil_d := ""                  # "" = noch nicht, "laeuft", "fertig"
var banner_bilder: Array = []     # Elite-Banner des laufenden Spiels: [Bild-Nr., Titel, Untertitel]
var bild_nr := 0
var _banner_t := -1.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and DisplayServer.get_name() != "headless":
		aus = a[0]
		if a.size() > 1:
			nur_normal = true
			bild_sprache = a[1]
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
	if teil_d != "":
		return _teil_d_takt()
	if nur_normal:
		teil_d = "laeuft"
		_teil_d()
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
	teil_d = "laeuft"
	_teil_d()
	return false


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
	var vor_akten := true
	for r: int in [3, 6, 7, 10]:
		var t := str(de[r])
		if t.contains("Akt ") or t.contains("Boss: ") or not t.begins_with(neu.call(r)):
			vor_akten = false
	pruefe(vor_akten, "B R3, R6, R7, R10 vor den Akten nur die eigene Neuheit")
	pruefe(str(de[11]).begins_with("Akt 1: ") and str(de[11]).contains("Runde 11–14, Boss in Runde 14") and not str(de[11]).contains("\n"), "B R11 nur die Akt-Zeile")
	pruefe(str(de[12]).begins_with(neu.call(11)) and str(de[12]).contains(neu.call(12)) and not str(de[12]).contains("Akt "), "B R12 holt die Neuheit aus R11 nach, dann die eigene")
	pruefe(str(de[13]).begins_with(neu.call(13)) and not str(de[13]).contains("\n"), "B R13 nur ihre Neuheit")
	pruefe(str(de[14]).begins_with("Boss: ") and not str(de[14]).contains("\n") and not str(de[14]).contains(neu.call(14)), "B R14 nur die Boss-Zeile")
	pruefe(str(de[15]).begins_with("Akt 2: ") and str(de[15]).contains("Runde 15–18, Boss in Runde 18") and not str(de[15]).contains("\n"), "B R15 nur die Akt-Zeile (Akt 2 beginnt)")
	pruefe(str(de[16]).begins_with(neu.call(14)) and not str(de[16]).contains("\n"), "B R16 holt die Neuheit aus R14 nach (Sanitäter)")
	pruefe(str(de[18]).begins_with("Boss: ") and not str(de[18]).contains("\n"), "B R18 nur die Boss-Zeile")
	var ohne_elite := true
	for sp in ["de", "en"]:
		for r in RUNDEN:
			var t := str(texte[sp][r])
			if t.contains("Springer") or t.contains("Leaper") or t.contains("Elite voraus") or t.contains("Elite ahead"):
				ohne_elite = false
	pruefe(ohne_elite, "B nirgends eine Myriaden-Elite (Springer)")
	pruefe(str(en[11]).begins_with("Act 1: ") and str(en[11]).contains("Details: [I]") and str(en[14]).begins_with("Boss: ") and str(en[14]).contains("match is lost"), "B Englisch: Akt- und Boss-Zeile")
	var deutsch_rest := false
	for r in RUNDEN:
		var t := str(en[r])
		if t.contains("Runde") or t.contains("Nachlesen") or t.contains("Kommt er"):
			deutsch_rest = true
	pruefe(not deutsch_rest, "B Englisch ohne deutsche Reste")
	pruefe(ew.ansage(11) != "" and ew.ansage(14) != "" and ew.ansage(11).length() < 110 and ew.ansage(14).length() < 110, "B Ansagen kurz: %d / %d Zeichen" % [ew.ansage(11).length(), ew.ansage(14).length()])


func _text(abschnitte: Array) -> String:
	var alles := ""
	for a: Array in abschnitte:
		alles += str(a[0]) + "\n" + "\n".join(a[2]) + "\n"
	return alles


## Stehen Special und Boss des gezogenen Akts `nr` (ab 0) mit den langen Texten da?
func _akt_lang(abschnitte: Array, nr: int) -> bool:
	var info: Dictionary = Werte.ELITE_AKTE[spiel.elitewellen.akte[nr]]
	var alles := _text(abschnitte)
	return alles.contains(str(info["special_text"])) and alles.contains(str(info["boss_text"]))


func _pruefe_uebersicht() -> void:
	Sprache.setze("de")
	spiel._setze_runde(11)
	var lex: Lexikon = spiel._lexikon
	lex.zeige_eliten()
	var e: Dictionary = lex._daten[lex._reiter][lex._wahl[lex._reiter]]
	pruefe(lex.visible and lex._reiter == 3 and str(e.get("kennung", "")) == "Eliten", "C Übersicht öffnet bei „Eliten und Bosse“")
	var abschnitte: Array = e.get("abschnitte", [])
	pruefe(abschnitte.size() == 3, "C ein Abschnitt Bosse und zwei Akte")
	pruefe(_text(abschnitte).contains("nur der Spawner-Hund kämpft"), "C Satz zu Bossen und Bodentruppen")
	pruefe(_akt_lang(abschnitte, 0) and not _akt_lang(abschnitte, 1), "C R11: nur Akt 1 mit langem Special- und Boss-Text")
	pruefe(abschnitte.size() == 3 and str((abschnitte[2] as Array)[2][0]) == "noch unbekannt", "C R11: Akt 2 noch unbekannt")
	lex.visible = false
	spiel._setze_runde(15)
	lex.zeige_eliten()
	abschnitte = lex._daten[lex._reiter][lex._wahl[lex._reiter]].get("abschnitte", [])
	pruefe(_akt_lang(abschnitte, 0) and _akt_lang(abschnitte, 1) and not _text(abschnitte).contains("noch unbekannt"), "C R15: beide Akte mit langem Special- und Boss-Text")
	lex.visible = false
	spiel.herausforderung = ""
	lex.visible = true
	var karten := (lex._daten[3] as Array).filter(func(k: Dictionary) -> bool: return str(k.get("kennung", "")) == "Eliten")
	var lang := ""
	for k: Dictionary in karten:
		for ab: Array in k.get("abschnitte", []):
			lang += str(ab[0]) + ": " + "\n".join(ab[2]) + "\n"
	pruefe(karten.size() == 1 and str(karten[0]["name"]) == "Eliten" and lang.contains("Runde 6, 9, 15, 17, 19: Springer") and lang.contains("Doppelwall") and lang.contains("Runde 18, 19: Bohrer"), "C ohne Elitewellen die Karte „Eliten“ mit den langen Texten der Eliterunden")
	lex.visible = false
	spiel.herausforderung = "elitewellen"


# ------------------------------------------------------------------ D: normales Spiel

## Jedes Bild: Elite-Banner der Einblendung mitschreiben (neu, sobald seine Zeit von vorn beginnt).
func _teil_d_takt() -> bool:
	bild_nr += 1
	if spiel != null and is_instance_valid(spiel):
		var e: Einblendung = spiel._einblendung
		if e._banner_t >= 0.0 and (e._banner_t < _banner_t or _banner_t < 0.0) and e._banner.begins_with("ELITE"):
			banner_bilder.append([bild_nr, e._banner, e._banner_unter])
			print("  Banner (Bild %d): %s – %s" % [bild_nr, e._banner, e._banner_unter])
		_banner_t = e._banner_t
		if aus != "" and spiel._hud.has_method("pause_aus"):
			spiel._hud.pause_aus()   # ohne Fokus öffnet sich das Pausenmenü
	if teil_d != "fertig":
		return false
	Sprache.setze("de")
	print("TEST ELITE-ANSAGEN %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
	return true


func _warte(n: int) -> void:
	for k in n:
		await process_frame


func _bild(name: String) -> void:
	if aus == "":
		return
	await _warte(2)
	root.get_viewport().get_texture().get_image().save_png(aus.path_join("%s_%s.png" % [name, bild_sprache]))
	print("BILD %s_%s.png" % [name, bild_sprache])


## Neues Spiel aus der Szene (Start wie aus dem Menü bzw. Fortsetzen).
func _neues_spiel(start: String, anfuehrer: String) -> void:
	if spiel != null and is_instance_valid(spiel):
		spiel.queue_free()
		await _warte(2)
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", start)
	Werte.setze_anfuehrer(anfuehrer)
	Werte.herausforderung = ""
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	current_scene = spiel
	spiel.protokoll_an = false
	_banner_t = -1.0
	banner_bilder.clear()
	await _warte(20)
	Sprache.setze(bild_sprache)   # der Start liest die Sprache aus den Einstellungen


## In die Bauphase vor Runde `r` (Banner und Wartende von vorn).
func _bauphase(r: int) -> void:
	spiel._setze_runde(r)
	spiel.eliteansage.angesagt = -1
	spiel._einblendung._banner_t = -1.0
	spiel._einblendung._karte_t = -1.0
	banner_bilder.clear()
	_banner_t = -1.0


func _teil_d() -> void:
	var de := bild_sprache == "de"
	Sprache.setze(bild_sprache)
	if nur_normal:
		await _neues_spiel("sandbox", "brakk")
	spiel.herausforderung = ""
	spiel._lexikon.visible = false
	# D1 Bauphase vor R6: erst ein anderes Banner (3,2 s), dann eine Sekunde Ruhe, dann das Elite-Banner – einmal
	_bauphase(6)
	spiel._einblendung.banner("TEST", "anderes Banner", Color.WHITE)   # sprache: fest (Test)
	var ab := bild_nr
	await _warte(150)
	pruefe(banner_bilder.is_empty(), "D1 kein Elite-Banner, solange ein anderes steht")
	var ea: EliteAnsage = spiel.eliteansage
	for k in 300:
		if not banner_bilder.is_empty():
			break
		await process_frame
	await _warte(200)   # das Banner tippt sich erst ein
	if is_instance_valid(ea._wartend):
		ea._wartend._fest = true
	await _bild("d1_bauphase_r6")
	if is_instance_valid(ea._wartend):
		ea._wartend._fest = false
	await _warte(280)
	pruefe(banner_bilder.size() == 1, "D1 Bauphase R6: genau ein Elite-Banner (%d)" % banner_bilder.size())
	if not banner_bilder.is_empty():
		var nach := int(banner_bilder[0][0]) - ab
		pruefe(nach >= int((Einblendung.BANNER_SEK + 0.9) * 60.0), "D1 erst nach dem anderen Banner und einer Sekunde Ruhe (Bild %d)" % nach)
		pruefe(str(banner_bilder[0][1]) == ("ELITE: SPRINGER" if de else "ELITE: LEAPER") and str(banner_bilder[0][2]).split(" ").size() <= 8, "D1 Titel und kurzer Satz: %s – %s" % banner_bilder[0].slice(1))
	var w: Variant = ea._wartend
	pruefe(is_instance_valid(w) and str(w.titel) == ("SPRINGER" if de else "LEAPER") and str(w.unter) == ("ELITE · Runde 6" if de else "ELITE · Round 6") and str(w.info) != "", "D1 Elite wartet in der Zone mit Schild und Erklärung")
	var neu := str(spiel._hud._neu_text)
	print("  Neu-Feld R6: ", neu.replace("\n", " ⏎ "))
	var zeile := neu.get_slice("\n", neu.count("\n"))   # die Elite steht in der letzten Zeile
	pruefe(zeile.begins_with("Elite: " + ("Springer" if de else "Leaper")) and zeile.length() < 80 and not neu.contains("Doppelwall") and not neu.contains("double wall"), "D1 Neu-Feld: Elite kurz (%d Zeichen)" % zeile.length())
	var st: Dictionary = spiel._hud._akte_stand
	pruefe(not st.is_empty() and (st["akte"] as Array).map(func(x: Dictionary) -> int: return int(x["start"])) == Array(Werte.ELITE_RUNDEN), "D1 Rundenleiste mit allen Eliterunden")
	# D2 Bauphase vor R14 (Englisch bzw. Bildsprache)
	_bauphase(14)
	await _warte(260)
	pruefe(banner_bilder.size() == 1 and str(banner_bilder[0][1]) == ("ELITE: FELDLAZARETT" if de else "ELITE: FIELD HOSPITAL"), "D2 Bauphase R14: Banner Feldlazarett")
	await _bild("d2_bauphase_r14")
	if de:
		Sprache.setze("en")
		_bauphase(14)
		await _warte(150)
		pruefe(banner_bilder.size() == 1 and str(banner_bilder[0][1]) == "ELITE: FIELD HOSPITAL" and str(banner_bilder[0][2]) == "Heals all nearby enemies once.", "D2 Englisch: Banner und Satz")
		pruefe(str(spiel._hud._neu_text).contains("Field Hospital") and not str(spiel._hud._neu_text).contains("Feldlazarett"), "D2 Englisch: Neu-Feld")
		Sprache.setze("de")
	# D3 Spawn in R6: kein großes Banner, nur der Hinweis „… rückt aus“
	_bauphase(6)
	await _warte(150)
	banner_bilder.clear()
	spiel.starte_welle(true)
	var elite: Gegner = null
	for k in 4000:
		await process_frame
		for g: Gegner in spiel.gegner:
			if is_instance_valid(g) and g.elite and g.faehigkeit != "":
				elite = g
		if elite != null:
			break
	pruefe(elite != null and elite.faehigkeit == "springer", "D3 Elite Springer in R6 erschienen")
	pruefe(banner_bilder.is_empty(), "D3 beim Spawn kein großes Elite-Banner")
	pruefe(str(spiel._meldung) == ("Springer rückt aus" if de else "Leaper moves out"), "D3 kurzer Hinweis: %s" % spiel._meldung)
	await _warte(20)
	await _bild("d3_spawn_r6")
	# D4 Zwischenstand nach dem Banner, Fortsetzen ohne zweites Banner
	if not nur_normal:
		var skript: GDScript = load("res://scripts/main.gd")
		await _neues_spiel("normal", "brakk")
		skript.set("ohne_spuren", false)
		_bauphase(6)
		await _warte(150)
		pruefe(banner_bilder.size() == 1, "D4 normales Spiel R6: Banner (%d)" % banner_bilder.size())
		var d: Dictionary = skript.call("lies_zwischenstand")
		pruefe(int(d.get("welle", 0)) == 6 and int(d.get("eliteansage", -1)) == 6, "D4 Zwischenstand merkt das Banner (%s)" % str(d.get("eliteansage", "–")))
		await _neues_spiel("fortsetzen", "brakk")
		await _warte(400)
		pruefe(spiel.welle == 6 and spiel.eliteansage.angesagt == 6, "D4 fortgesetzt in R6, Banner gilt als gezeigt")
		pruefe(banner_bilder.is_empty(), "D4 nach dem Fortsetzen kein zweites Banner")
		pruefe(is_instance_valid(spiel.eliteansage._wartend), "D4 die Elite wartet wieder in der Zone")
		skript.call("loesche_zwischenstand")
		skript.set("ohne_spuren", true)
	# D5 Paul: Rundenende R9 mit Abrechnung, Stempeln und Koffer – das Banner erst danach
	await _neues_spiel("normal", "paul")
	spiel._paul_da()   # sonst erst mit dem ersten Koffer
	pruefe(spiel.paul != null, "D5 Paul-Partie (%s)" % Werte.anfuehrer)
	if spiel.paul != null:
		_bauphase(9)
		spiel.phase = spiel.Phase.KAMPF
		spiel._welle_geschafft()
		var tafel: PaulTafel = spiel.paul.tafel
		if not tafel.nachlauf.laeuft():
			tafel.nachlauf.beginn()   # ohne angenommene Akte gibt es keine Stempel – die Reihe trotzdem zeigen
		pruefe(spiel.welle == 10 and tafel.nachlauf.laeuft(), "D5 Runde 9 überstanden, Pauls Nachlauf läuft")
		await _warte(40)
		await _bild("d5_paul_abrechnung")
		var frei_ab := -1
		var verletzt := false
		for k in 2400:
			await process_frame
			if k == 900 and tafel.nachlauf.laeuft():
				tafel.nachlauf.ueberspringen()
			if tafel.offen() and k % 300 == 299:
				await _bild("d5_paul_koffer")
				tafel.zu()
			var e: Einblendung = spiel._einblendung
			var belegt: bool = tafel.nachlauf.laeuft() or tafel.offen() or e._karte_t >= 0.0 or (e._banner_t >= 0.0 and not e._banner.begins_with("ELITE"))
			if belegt:
				frei_ab = -1
				if not banner_bilder.is_empty():
					verletzt = true
					print("  belegt bei Bild %d: Nachlauf %s (%s), Tafel %s, Einblendung %s" % [k, tafel.nachlauf.laeuft(), tafel.nachlauf.stufe, tafel.modus, spiel._einblendung.belegt()])
					break
			elif frei_ab < 0:
				frei_ab = bild_nr
			if not banner_bilder.is_empty():
				break
		pruefe(not verletzt, "D5 kein Elite-Banner während Nachlauf, Koffer und Abrechnung")
		pruefe(banner_bilder.size() == 1 and frei_ab > 0 and int(banner_bilder[0][0]) - frei_ab >= 55, "D5 Banner nach dem Nachlauf und einer Sekunde Ruhe")
		await _warte(200)
		await _bild("d5_paul_banner_r10")
	teil_d = "fertig"
