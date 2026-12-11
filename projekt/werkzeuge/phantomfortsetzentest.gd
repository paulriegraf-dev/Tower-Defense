extends SceneTree
## PE1: Phantom-Angriff und -Verteidigung nach geschlossenem Tab fortsetzen; anderes Spiel = Abbruch-Meldung.
##   (a) Angriff: Bauphase R8 und R9 gesichert, neu geladen -> Runde, Pläne, Verteidigung, Leben, elite gleich
##   (b) Angriff: in R10 zwei Leben genommen, „Tab zu“ -> R10 mit 2 Leben gebucht, weiter in Bauphase 11
##   (c) offener Angriff + „Spielen“ -> genau eine Abbruch-Meldung, Zwischenstand weg; Meldung übersteht Fehlschlag
##   (d) Verteidigung: Abbruch mitten in R2 -> R2 gebucht, Bauphase 3; verworfen -> Abbruch-Meldung mit Ergebnis
## Eigener Benutzerordner (APPDATA) nötig – der Test schreibt Zwischenstand und Abbruch-Datei.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/phantomfortsetzentest.gd
## Legt Partie-Protokolle in partien/ an (Verteidigung) – danach löschen.

const BAU := "res://Phantom Dateien/Verteidiger/verteidigung-20261124-143910.json"
const ANGRIFF := "res://Phantom Dateien/Angreifer/angriff-20261124-225311.json"
const VID := "11111111-aaaa-bbbb-cccc-000000000001"
const AID := "22222222-aaaa-bbbb-cccc-000000000002"

var M: GDScript
var spiel: Node
var fehler: Array[String] = []
var rufe: Array = []
var netz_ok := true


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _netz(_methode: int, pfad: String, koerper: Variant) -> Array:
	rufe.append([pfad.get_file().get_slice("?", 0), koerper])
	return [HTTPRequest.RESULT_SUCCESS, 200, ""] if netz_ok else [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]


func _initialize() -> void:
	M = load("res://scripts/main.gd")
	_los()


func _neu(start: String, phantom: String = "", verteidigung: String = "", warten: bool = true) -> void:
	if spiel != null:
		spiel.queue_free()   # „Tab zu“: nichts aufräumen, nichts melden
		await process_frame
		await process_frame
	OS.set_environment("TD_PHANTOM", phantom)
	OS.set_environment("TD_PHANTOM_V", verteidigung)
	M.naechster_start = start
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	if warten:
		for i in 3:
			await process_frame


## Angriff: Vorlage aufs Band, Welle los, warten bis zur nächsten Bauphase.
func _runde_spielen() -> bool:
	var w: int = spiel.welle
	spiel._laufband._vorlage()
	spiel.starte_welle()
	for i in 60 * 900:
		await process_frame
		if spiel.phase == 2 or (spiel.phase == 0 and spiel.welle > w):
			return spiel.phase == 0
	return false


## Welle läuft: zwei Gegner „kommen durch“.
func _zwei_durch() -> bool:
	for i in 60 * 120:
		await process_frame
		var da: Array = spiel.gegner.filter(func(g: Node) -> bool: return is_instance_valid(g) and not g.boss)
		if da.size() >= 2:
			spiel.gegner_am_ziel(da[0])
			spiel.gegner_am_ziel(da[1])
			return true
	return false


func _plan_kurz(p: Dictionary) -> Dictionary:
	var aus := {}
	for k: Variant in p:
		aus[int(k)] = [(p[k] as Array).size(), Phantom.plan_preis(p[k])]
	return aus


func _los() -> void:
	await process_frame
	M.loesche_zwischenstand()
	PhantomPartie._schreibe_abbrueche([])

	# ---------------------------------------------------------------- (a) Bauphase sichern und laden
	Online.pfad_id[BAU] = VID
	await _neu("", BAU)
	var d: Dictionary = M.lies_zwischenstand()
	pruefe(str(d.get("phantom_modus", "")) == "angriff" and int(d.get("welle", 0)) == 8 and not bool(d.get("laeuft", true)), "a: erste Bauphase (R8) gesichert")
	spiel.phantom_partie.elite["probe"] = {"angebote": ["hund", "schild"], "wahl": "hund"}
	pruefe(await _runde_spielen() and spiel.welle == 9, "a: Runde 8 gespielt, Bauphase 9")
	var plaene_vor := _plan_kurz(spiel.phantom_partie.plaene)
	var log_vor: int = spiel.phantom_partie.angriff_log.size()
	var leben_vor: int = spiel.leben
	var pfad_vor: String = spiel.phantom_partie.aktiv_pfad
	d = M.lies_zwischenstand()
	pruefe(int(d.get("welle", 0)) == 9 and not bool(d.get("laeuft", true)) and str(d["angriff"].get("aktiv_id", "")) == VID, "a: Bauphase 9 gesichert (mit Online-ID)")
	await _neu("fortsetzen")
	var pp: PhantomPartie = spiel.phantom_partie
	pruefe(spiel.phantom_modus == "angriff" and spiel.welle == 9 and spiel.phase == 0, "a: fortgesetzt in Bauphase 9 (Welle %d, Phase %d)" % [spiel.welle, spiel.phase])
	pruefe(_plan_kurz(pp.plaene) == plaene_vor, "a: Pläne gleich %s / %s" % [str(_plan_kurz(pp.plaene)), str(plaene_vor)])
	pruefe(pp.angriff_log.size() == log_vor and spiel.leben == leben_vor and pp.aktiv_pfad == pfad_vor, "a: Wertung bis hier, Leben, Verteidigung gleich")
	pruefe(str(pp.elite.get("probe", {}).get("wahl", "")) == "hund", "a: Feld elite gesichert und geladen")
	pruefe(spiel._laufband.visible and pp.phantom.get("spieler", "") != "", "a: Laufband offen, Phantom geladen")

	# ---------------------------------------------------------------- (b) Abbruch mitten in Runde 10
	pruefe(await _runde_spielen() and spiel.welle == 10, "b: Runde 9 gespielt, Bauphase 10")
	spiel._laufband._vorlage()
	spiel.starte_welle()
	d = M.lies_zwischenstand()
	pruefe(bool(d.get("laeuft", false)) and int(d.get("welle", 0)) == 10, "b: Kampfphase R10 gesichert (laeuft)")
	var leben_r10: int = spiel.leben
	pruefe(await _zwei_durch(), "b: zwei Gegner durch")
	pruefe(PhantomPartie.lauf_leben(10) == 2, "b: Lauf-Datei hat 2 Leben (%d)" % PhantomPartie.lauf_leben(10))
	var log_r10: int = spiel.phantom_partie.angriff_log.size()
	await _neu("fortsetzen")
	pp = spiel.phantom_partie
	var letzte: Dictionary = pp.angriff_log.back() if not pp.angriff_log.is_empty() else {}
	pruefe(pp.angriff_log.size() == log_r10 + 1 and int(letzte.get("runde", 0)) == 10 and int(letzte.get("leben_genommen", -1)) == 2, "b: Runde 10 mit 2 Leben gebucht (%s)" % str(letzte.get("leben_genommen", "?")))
	pruefe(spiel.welle == 11 and spiel.phase == 0 and spiel.leben == leben_r10 - 2, "b: weiter in Bauphase 11, Leben %d (soll %d)" % [spiel.leben, leben_r10 - 2])
	d = M.lies_zwischenstand()
	pruefe(int(d.get("welle", 0)) == 11 and not bool(d.get("laeuft", true)), "b: Zwischenstand jetzt Bauphase 11")
	pruefe((pp.plaene.get(10, []) as Array).size() > 0, "b: Plan von Runde 10 bleibt für die Aufzeichnung")

	# ---------------------------------------------------------------- (c) offener Angriff + „Spielen“
	Online.attrappe = _netz
	netz_ok = true
	rufe.clear()
	Online.meldungen.clear()
	await _neu("normal", "", "", false)   # gleich nach dem Start prüfen, bevor die Meldung hinaus ist
	var abbr: Array = Online.meldungen.filter(func(m: Dictionary) -> bool: return str(m["art"]) == "angriff")
	pruefe(Online.meldungen.size() == 1 and abbr.size() == 1, "c: genau eine Abbruch-Meldung (%d)" % Online.meldungen.size())
	if abbr.size() == 1:
		pruefe(str(abbr[0]["schritte"][0]["verteidigung"]) == VID and float(abbr[0]["schritte"][0]["ergebnis"]) == 0.0, "c: Sieg für die stehende Verteidigung")
	pruefe(M.lies_zwischenstand().is_empty(), "c: Zwischenstand weg")
	pruefe(PhantomPartie._abbrueche().size() == 1, "c: Abbruch steht in der Datei, bis er angekommen ist")
	for i in 40:
		await process_frame
	var namen: Array = rufe.map(func(r: Array) -> String: return str(r[0]))
	pruefe(namen.count("duell_melden") == 1 and namen.count("angriff_lauf_melden") == 1, "c: gesendet %s" % str(namen))
	pruefe(PhantomPartie._abbrueche().is_empty() and Online.meldungen.is_empty(), "c: angekommen -> Datei leer")
	# Netz weg: der Abbruch bleibt in der Datei und geht beim nächsten Start mit derselben Lauf-Nummer hinaus
	netz_ok = false
	rufe.clear()
	PhantomPartie.melde_abbruch("angriff", VID)
	for i in 40:
		await process_frame
	pruefe(PhantomPartie._abbrueche().size() == 1 and Online.meldungen.is_empty(), "c: Fehlschlag -> bleibt in der Datei, nicht doppelt in der Warteschlange")
	var nr := str(PhantomPartie._abbrueche()[0]["nr"]) if not PhantomPartie._abbrueche().is_empty() else ""
	netz_ok = true
	rufe.clear()
	await _neu("", "", "", true)   # Programmstart (Menü): sendet, was offen ist
	for i in 40:
		await process_frame
	var lauf: Array = rufe.filter(func(r: Array) -> bool: return str(r[0]) == "angriff_lauf_melden")
	pruefe(PhantomPartie._abbrueche().is_empty() and lauf.size() == 1 and str(lauf[0][1]["p_lauf"]) == nr, "c: beim nächsten Start nachgesendet (gleiche Lauf-Nummer)")
	Online.attrappe = Callable()

	# ---------------------------------------------------------------- (d) Verteidigung: Abbruch mitten in Runde 2
	await _neu("", "", ANGRIFF)
	pruefe(spiel.phantom_modus == "verteidigung", "d: Verteidigung gestartet")
	spiel._naechste_bauphase()   # Runde 1 überspringen (Zwischenstand gibt es ab Runde 2)
	spiel.starte_welle(true)
	d = M.lies_zwischenstand()
	pruefe(bool(d.get("laeuft", false)) and int(d.get("welle", 0)) == 2, "d: Kampfphase R2 gesichert")
	var leben_v: int = spiel.leben
	pruefe(await _zwei_durch(), "d: zwei Gegner durch")
	await _neu("fortsetzen")
	pruefe(spiel.phantom_modus == "verteidigung" and spiel.welle == 3 and spiel.phase == 0, "d: weiter in Bauphase 3 (Welle %d, Phase %d)" % [spiel.welle, spiel.phase])
	pruefe(spiel.leben == leben_v - 2, "d: R2 mit 2 verlorenen Leben gebucht (Leben %d, soll %d)" % [spiel.leben, leben_v - 2])
	var r2: Array = (spiel._protokoll["runden"] as Array).filter(func(r: Dictionary) -> bool: return int(r.get("runde", 0)) == 2 and r.has("ergebnis"))
	pruefe(r2.size() == 1 and int(r2[0]["ergebnis"]["leben_verloren"]) == 2, "d: Protokoll R2: 2 Leben verloren")
	# Verteidigung verworfen -> Abbruch-Meldung mit dem Ergebnis wie beim Verlassen mittendrin
	var leben_d: int = spiel.leben
	Online.attrappe = _netz
	Online.pfad_id[ANGRIFF] = AID
	Online.meldungen.clear()
	rufe.clear()
	await _neu("normal", "", "", false)
	var vm: Array = Online.meldungen.filter(func(m: Dictionary) -> bool: return str(m["art"]) == "verteidigung")
	pruefe(vm.size() == 1, "d: eine Abbruch-Meldung der Verteidigung")
	if vm.size() == 1:
		var soll := Phantom.duell_ergebnis(Werte.START_LEBEN - leben_d, true, 3)
		pruefe(str(vm[0]["schritte"][0]["angriff"]) == AID and is_equal_approx(float(vm[0]["schritte"][0]["ergebnis"]), soll), "d: Duell gegen das Angriffs-Phantom, Ergebnis %.2f" % soll)
	pruefe(M.lies_zwischenstand().is_empty(), "d: Zwischenstand weg")
	for i in 40:
		await process_frame
	Online.attrappe = Callable()

	M.loesche_zwischenstand()
	PhantomPartie._schreibe_abbrueche([])
	print("TEST PHANTOMFORTSETZEN OK" if fehler.is_empty() else "TEST PHANTOMFORTSETZEN FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)
