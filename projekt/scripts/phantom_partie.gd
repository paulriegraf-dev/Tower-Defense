class_name PhantomPartie
extends Node
## Phantom-Modus einer Partie (27.11., Knoten-Umbau Schritt 1 – vorher ein Block in main.gd):
## Verteidigung gegen ein Angriffs-Phantom, Angriff auf ein Verteidigungs-Phantom, Ersatz-Phantome,
## Zwischenwertung „Geknackt“ und das Schlussbild des Angriffs.
## Die Spielregeln sind unverändert; der Code greift über `spiel` auf main.gd zu (wie Laufband, Hud, Tutorial).
## Kindknoten von main.gd (`spiel.phantom_partie`). Der Bau eines Stands (`_setze_stand`) bleibt in main.gd,
## weil ihn auch Szenario-Editor, Order 24 und der Zwischenstand nutzen.

const BAU := 0      # wie main.gd Phase.BAU / KAMPF / ENDE
const ENDE := 2

var spiel: Node

var angriff_phantom: Dictionary = {}   # Verteidigung: die 20 Wellen eines anderen Spielers
var phantom: Dictionary = {}           # das geladene Verteidigungs-Phantom
var plaene: Dictionary = {}            # Angriff: Runde -> Trupps im Format von Werte.WELLEN
var angriff_log: Array = []            # Angriff: je Runde, was der Plan gekostet und gebracht hat
var phantom_pfad := ""                 # Angriff: Datei des Phantoms, gegen das es gerade geht
var ersatz: Array = []                 # Angriff: Dateien weiterer Phantome, die übernehmen, wenn die Verteidigung fällt
var geknackt := 0                      # Angriff: so viele Verteidigungen sind schon gefallen
var aktiv_pfad := ""                   # Angriff: Datei der Verteidigung, die gerade steht (auch ein Ersatz-Phantom)
var angriff_pfad := ""                 # Verteidigung: Datei des Angriffs-Phantoms, gegen das es geht
var angriff_fertig := false            # Angriff gewertet oder aufgegeben – nichts mehr buchen
var funk: Funkfenster                  # Sonde 7 führt beim ersten Angriff durch den Taktikplaner
var elite: Dictionary = {}             # Angriff: Elite-Draft (Angebote und Wahl je Akt), im Zwischenstand gesichert


## Normales Spiel, aber die Wellen kommen von einem Angriffs-Phantom (alle Runden aus einer Hand).
## Runden, für die das Phantom keinen Plan hat, laufen mit der entworfenen Welle.
func starte_verteidigung(pfad: String) -> bool:
	angriff_phantom = Phantom.lade(pfad)
	if angriff_phantom.is_empty():
		spiel.melde(tr("Dieses Phantom lässt sich nicht laden."), 5.0)
		return false
	spiel.phantom_modus = "verteidigung"
	angriff_pfad = pfad
	spiel._gegner_name = str(angriff_phantom.get("spieler", ""))   # für „Revanche gegen …“
	Werte.setze_anfuehrer("brakk")   # gegen Angriffs-Phantome vorerst immer mit Brakk
	spiel._normales_spiel()
	spiel._protokoll["gegen_angriff"] = pfad.get_file()
	var wer := str(angriff_phantom.get("spieler", tr("einem Phantom")))
	var ab := Phantom.start_runde(angriff_phantom)   # neue Angriffe beginnen in Runde 8
	if ab > 1:
		spiel.melde(tr("Du verteidigst gegen den Angriff von %s. Runden 1–%d sind Standardwellen, ab Runde %d greift das Phantom an – seine Welle steht dann oben in der Ansage.") % [wer, ab - 1, ab], 9.0)
	else:
		spiel.melde(tr("Du verteidigst gegen den Angriff von %s. Seine Welle steht jede Runde oben in der Ansage.") % wer, 8.0)
	return true


## Verteidigung: Überschrift des Bands zu Beginn von Runde `nr` ("" = keins). 25.11. (Paul): nur noch in der ersten
## Phantom-Runde, danach zeigt das HUD das Portrait. (Ersatz-Phantome beim Angriff haben ihr eigenes Band.)
func banner(nr: int) -> String:
	var ab := Phantom.start_runde(angriff_phantom)
	if spiel.phantom_modus != "verteidigung" or nr != ab or trupps(nr).is_empty():
		return ""
	var wer := str(angriff_phantom.get("spieler", tr("EIN SPIELER"))).to_upper()
	if ab > 1:
		return tr("AB JETZT: ANGRIFF VON %s") % wer   # nach den Standardwellen
	return tr("DIESE WELLE HAT %s GEPLANT") % wer


## Für das HUD – wer steht gegenüber? {"name", "portrait"}, {} = niemand (kein Phantom-Lauf, oder noch Standardwellen).
func gegner_portrait() -> Dictionary:
	var wer: Dictionary = {}
	if spiel.phantom_modus == "angriff":
		wer = phantom
	elif spiel.phantom_modus == "verteidigung" and spiel.welle >= Phantom.start_runde(angriff_phantom):
		wer = angriff_phantom
	if wer.is_empty():
		return {}
	return {"name": str(wer.get("spieler", "Phantom")), "portrait": Profil.portrait_gueltig(wer.get("portrait", 0)), "profil": str(wer.get("profil", ""))}


## Verteidigung: die Trupps, die das Angriffs-Phantom in Runde `nr` schickt (leer = es hat dafür keinen Plan).
func trupps(nr: int) -> Array:
	for r: Dictionary in angriff_phantom.get("runden", []):
		if int(r.get("runde", 0)) == nr:
			return r.get("trupps", [])
	return []


## Verteidigung: Elite-Akt des Angriffs-Phantoms in Runde `nr` ({"typ", "boss"}; leer = keiner, auch bei alten Phantomen).
func elite_der_runde(nr: int) -> Dictionary:
	for r: Dictionary in angriff_phantom.get("runden", []):
		if int(r.get("runde", 0)) == nr:
			return r.get("elite", {}) if r.get("elite", {}) is Dictionary else {}
	return {}


## Angriff: Elite-Akt wählen (typ "" = kein Elite-Akt). Gilt für alle Runden des Akts und steht danach fest.
func elite_waehlen(typ: String) -> void:
	var a := Phantom.akt_beginn(spiel.welle)
	if a == 0 or spiel.welle != a or Phantom.elite_gewaehlt(elite, spiel.welle):
		return
	if typ != "" and not Phantom.elite_angebote(elite, a).has(typ):
		return
	if not elite.has("wahl"):
		elite["wahl"] = {}
	elite["wahl"][str(a)] = typ
	spiel._speichere_zwischenstand()   # die Wahl steht fest, auch nach dem Neuladen


## Wellenstart: Wer im Draft nichts gewählt hat, spielt den Akt ohne Elite.
func elite_festlegen(runde: int) -> void:
	if Phantom.akt_beginn(runde) == runde and not Phantom.elite_gewaehlt(elite, runde):
		if not elite.has("wahl"):
			elite["wahl"] = {}
		elite["wahl"][str(runde)] = ""


## Angriff: steht in Runde `nr` der Draft offen (erste Runde eines Akts, noch nichts gewählt)?
func elite_draft_offen() -> bool:
	var a := Phantom.akt_beginn(spiel.welle)
	return spiel.phantom_modus == "angriff" and a == spiel.welle and not Phantom.elite_gewaehlt(elite, a) and not angriff_fertig


func _neuer_draft() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()   # eigener Zufall: der Simulations-Zufall bleibt unberührt
	return Phantom.neuer_draft(rng)


## Seitenwechsel: Der aufgezeichnete Bau eines Spielers verteidigt, du planst die Wellen auf dem Laufband.
func starte_angriff(pfad: String) -> bool:
	phantom = Phantom.lade(pfad)
	if phantom.is_empty():
		spiel.melde(tr("Dieses Phantom lässt sich nicht laden."), 5.0)
		return false
	spiel.phantom_modus = "angriff"
	spiel.protokoll_an = false
	plaene = {}
	angriff_log = []
	elite = _neuer_draft()   # Angebote beider Akte stehen ab jetzt fest (neuer Lauf, Revanche: neu gemischt)
	phantom_pfad = pfad
	geknackt = 0
	spiel.nebel.vergiss()
	ersatz = []
	aktiv_pfad = pfad
	if not Online.ersatz_pfade.is_empty():
		ersatz = Online.ersatz_pfade.duplicate()   # online gezogen (das Startmenü hat sie schon geladen)
		Online.ersatz_pfade = []
	else:
		var pool := Phantom.liste("verteidigung")
		Zufall.mische(pool)   # Ersatz-Phantome zufällig aus dem Pool
		for f: Dictionary in pool:
			if str(f["pfad"]).get_file() != pfad.get_file() and ersatz.size() < 2:
				ersatz.append(f["pfad"])
	spiel._gegner_name = str(phantom.get("spieler", ""))   # für „Revanche gegen …“
	Werte.setze_anfuehrer(str(phantom.get("anfuehrer", "brakk")))   # das Phantom verteidigt mit den Regeln seines Anführers
	regeln_des_phantoms()
	spiel.leben = Werte.start_leben()
	spiel.setze_checkpoints(phantom["karte"]["checkpoints"])
	spiel._setze_runde(mini(Phantom.ANGRIFF_AB_RUNDE, maxi(runden(), 1)))   # ab Runde 8, mit dem Bau von dann
	spiel.nebel.frei_runde = spiel.welle   # „die Verteidigung steht dann schon“ – die erste Runde ohne Nebel, wie beim Ersatz-Phantom
	lade_stand()
	zeige_laufband()
	spiel._speichere_zwischenstand()   # schon die erste Bauphase (Runde 8) lässt sich fortsetzen
	_taktik_fuehrung.call_deferred()   # erster Angriff – Sonde 7 führt durch die erste Runde
	spiel.melde(tr("Angriff auf %s ab Runde %d: Plane jede Runde eine Welle im Taktikplaner. Ziel: die %d Leben der Verteidigung.") % [str(phantom.get("spieler", tr("ein Phantom"))), spiel.welle, spiel.leben], 8.0)
	return true


## Beim allerersten Angriff führt Sonde 7 durch die erste Runde im Taktikplaner:
## Vorlage/Einheiten aufs Band, Kärtchen anfassen, Budget, Welle starten. Kein Zwang – „Weiter“ geht immer, „Später“ schließt.
func _taktik_fuehrung() -> void:
	if spiel.phantom_modus != "angriff" or bool(Profil.einstellung("pe_taktik", false)) or spiel.tutorial != null:
		return
	Profil.setze_einstellung("pe_taktik", true)
	var lb: Laufband = spiel._laufband
	var hud = spiel._hud
	funk = Funkfenster.zeige(spiel, [
		{"text": "Du planst jetzt die Welle gegen diesen fremden Bau. „Vorlage“ füllt dir eine Runde vor – klick darauf.",
			"ziel": func() -> Rect2: return lb.knopf_bildschirm("Vorlage") if lb.visible else Rect2(),
			"fertig": func() -> bool: return not lb.plan.is_empty(),
			"hinweis": "Oder zieh selbst Einheiten aus der Leiste aufs Band."},
		{"text": "Jedes Kärtchen ist ein Trupp. Schieb es für Reihenfolge und Pausen, klick es an für Ausgang und Start.",
			"ziel": func() -> Rect2: return lb.bildschirm(Laufband.RAHMEN_R) if lb.visible else Rect2()},
		{"text": "Unten steht dein Budget für diese Runde – mehr Einheiten kosten mehr. Jede Runde planst du neu.",
			"ziel": func() -> Rect2: return lb.bildschirm(Laufband.KONSOLE_R) if lb.visible else Rect2()},
		{"text": "Bereit? Starte die Welle mit dem Emblem unten rechts oder [Leertaste]. Dein Ergebnis zählt für deine Elo.",
			"ziel": func() -> Rect2: return (hud.start.get_global_transform() * Rect2(Vector2.ZERO, hud.start.size)) if hud != null and hud.start != null else Rect2(),
			"fertig": func() -> bool: return spiel.phase != BAU},
	], tr("TAKTIKPLANER"))


## Angriff – der Bau verteidigt mit den Stufen-Regeln seiner Aufnahme (Stufe-2-Karte, Besatzung; alte Phantome
## ohne „regeln“ mit den alten Stufen). Die Economy zählt hier nicht: der Angreifer hat sein festes Budget je Runde.
func regeln_des_phantoms() -> void:
	var r: Variant = phantom.get("regeln", {})
	Werte.stufen_herstellen((r as Dictionary).get("stufen", []) if r is Dictionary else [])


## Angriff: so viele Runden hat das Verteidigungs-Phantom aufgezeichnet.
func runden() -> int:
	return (phantom.get("runden", []) as Array).size()


## Stellt den Bau des Phantoms für die laufende Runde hin – jede Runde frisch, ohne Schäden aus der Runde davor.
func lade_stand() -> void:
	var liste: Array = phantom["runden"]
	if spiel.welle > liste.size():
		return
	var stand: Dictionary = liste[spiel.welle - 1]["stand"]
	spiel._setze_stand(stand)


## Züge, die der Verteidiger damals mitten in der Runde gemacht hat, gelten ab Rundenbeginn.
func zuege_in_runde() -> void:
	var liste: Array = phantom["runden"]
	if spiel.welle > liste.size():
		return
	var karte: Karte = spiel.karte
	var fabriken: Dictionary = spiel.fabriken
	for a: Dictionary in liste[spiel.welle - 1].get("in_runde", []):
		var z := Vector2i(int(a["x"]), int(a["y"]))
		if a["a"] == "bau" and a.get("typ", "") == "stellung":
			if karte.inhalt(z) == Karte.WALL and not karte.ausbau.has(z):
				karte.baue_aus(z, Karte.STELLUNG)
		elif a["a"] == "einheit" and fabriken.has(z) and int(fabriken[z].get("stufe", 0)) == 0 and not karte.paar.has(z):
			fabriken[z]["typ"] = str(a["typ"])
			karte.fabrik_typ[z] = str(a["typ"])


func zeige_laufband() -> void:
	if not plaene.has(spiel.welle):
		plaene[spiel.welle] = []
	spiel._laufband.visible = true
	spiel._laufband.zeige(plaene[spiel.welle])


## Angriff: Runde vorbei. Festhalten, was sie gebracht hat; die nächste Runde beginnt mit frischem Bau und leerem Band.
func runde_fertig(ist_geknackt: bool = false) -> void:
	var welle: int = spiel.welle
	var genommen: int = spiel._leben_vor_runde - spiel.leben
	var trupps: Array = plaene.get(welle, [])
	var eintrag := {
		"runde": welle,
		"gegen_pfad": aktiv_pfad,
		"staerke": snappedf(_staerke_jetzt(), 0.01),   # Gegnerstärke für die Wertung
		"geknackt": ist_geknackt,
		"trupps": trupps.duplicate(true),
		"punkte": Phantom.plan_preis_im_lauf(trupps, welle, elite),   # mit Elite-Preis und Boss-Karte (was wirklich ausgegeben wurde)
		"budget": Phantom.budget(welle),
		"leben_genommen": genommen,
		"checkpoints_genommen": spiel._cp_verloren,
		"durchgaenge": spiel._durchgang,
		"sekunden": snappedf(spiel._kampf_sek, 0.1),
		"hq_sekunden": snappedf(hq_sekunden(), 0.1),
	}
	var typ := Phantom.elite_typ(welle, elite)
	if typ != "":
		eintrag["elite"] = {"typ": typ, "boss": Phantom.hat_boss(trupps)}   # die Verteidigung spielt Special und Boss nach
	angriff_log.append(eintrag)
	spiel.melde(tr("Runde %d: %d Leben genommen, die Verteidigung hat noch %d.") % [welle, genommen, spiel.leben], 5.0)


## So lange hält dein HQ in der letzten Runde schon dem Sturm stand (die Abwehrwelle davor zählt nicht).
func hq_sekunden() -> float:
	return spiel._kampf_sek - spiel._push_ab if spiel.endkampf and spiel._push_ab >= 0.0 else 0.0


## Angriff: Die Verteidigung hat ihr letztes Leben verloren. Steht ein Ersatz-Phantom bereit, übernimmt es ab der
## nächsten Runde mit vollen Leben und eigener Karte; sonst (oder in der letzten Runde) ist der Angriff gewonnen.
func gefallen() -> void:
	var neu := {}
	if not spiel.endkampf and spiel.welle < Werte.LETZTE_RUNDE:
		# Der Angriff läuft immer bis Runde 20 – fällt eine Verteidigung, übernimmt die nächste.
		# Erst die mitgebrachten (online gezogenen) Ersatz-Phantome, dann der eingebaute Pool; wer schon dran war,
		# kommt erst wieder, wenn alle einmal dran waren.
		for versuch in 2:
			if ersatz.is_empty():
				_ersatz_nachfuellen(versuch == 1)
			while not ersatz.is_empty() and neu.is_empty():
				var kpfad: String = ersatz.pop_front()
				var kandidat := Phantom.lade(kpfad)
				if (kandidat.get("runden", []) as Array).size() > spiel.welle:
					neu = kandidat
					neu["_pfad"] = kpfad
			if not neu.is_empty():
				break
	if neu.is_empty():
		runde_fertig(true)
		angriff_ende("durchbruch", true)
		return
	runde_fertig(true)
	_zeige_geknackt(neu)


## Ersatz aus dem eingebauten Pool – zuerst die, die in diesem Angriff noch nicht dran waren
## (`wiederholen` = auch die schon geknackten, nur nicht die aktuelle).
func _ersatz_nachfuellen(wiederholen: bool) -> void:
	var dran := {}
	for e: Dictionary in angriff_log:
		dran[str(e.get("gegen_pfad", "")).get_file()] = true
	dran[aktiv_pfad.get_file()] = true
	var pool := Phantom.liste("verteidigung")
	Zufall.mische(pool)
	for f: Dictionary in pool:
		var datei := str(f["pfad"]).get_file()
		if datei == aktiv_pfad.get_file():
			continue
		if wiederholen or not dran.has(datei):
			ersatz.append(f["pfad"])


## Stärke der gerade stehenden Verteidigung für die Wertung (aus ihrem Elo online; offline ×1).
func _staerke_jetzt() -> float:
	var id := Online.id_von(aktiv_pfad)
	if id == "":
		return 1.0
	for e: Dictionary in Online.listen["verteidigung"]:
		if str(e["id"]) == id:
			return Phantom.staerke(float(e.get("elo", 1000.0)))
	return 1.0


## Angriff mittendrin aufgegeben (Knopf nach dem Knacken, Neustart oder Hauptmenü): keine Wertung,
## nichts wird gespeichert oder hochgeladen – die Verteidigung, die gerade steht, bekommt den Sieg (Elo).
func aufgeben() -> void:
	if spiel.phantom_modus != "angriff" or angriff_fertig:
		return
	angriff_fertig = true
	melde_abbruch("angriff", Online.id_von(aktiv_pfad))   # zählt auch für die Spieler-Elo; 24.11. (72): als ein Lauf


## Angriff: Eine Verteidigung ist gefallen und ein Ersatz-Phantom steht bereit. Zwischenwertung zeigen (15.11.):
## Weiterspielen gegen das Ersatz-Phantom – oder hier aufhören und die Wertung sichern.
func _zeige_geknackt(neu: Dictionary) -> void:
	spiel.phase = ENDE
	spiel._laufband.visible = false
	Ton.spiele(spiel, "sieg")
	var probe: Array = angriff_log.duplicate(true)
	var wertung := Phantom.wertung(probe)
	# Endtafel statt Textzeilen
	var genommen := 0
	for e: Dictionary in probe:
		genommen += int(e["leben_genommen"])
	var gegner_name := str(neu.get("spieler", tr("das Ersatz-Phantom")))
	spiel.schlussbild.zeige_tafel({
		"kicker": tr("PHANTOM-ANGRIFF  ·  RUNDE %d") % spiel.welle, "titel": tr("GEKNACKT!"), "titel_farbe": spiel._F_KUPFER_HELL, "rahmen": spiel._F_KUPFER_HELL,
		"untertitel": tr("Die Verteidigung von %s ist gefallen.") % str(phantom.get("spieler", "?")), "effekt": "kupfer", "wackeln": true,
		"kacheln": [
			{"name": tr("ZWISCHENSTAND"), "zahl": int(wertung["gesamt"]), "farbe": spiel._F_GOLD},
			{"name": tr("LEBEN GENOMMEN"), "zahl": genommen, "farbe": spiel._F_ROT, "symbol": "herz"},
			{"name": tr("GEKNACKT"), "zahl": geknackt + 1, "farbe": spiel._F_KUPFER}],
		"kaesten": [{"titel": tr("NÄCHSTER GEGNER: %s") % gegner_name.to_upper(), "farbe": spiel._F_KUPFER_HELL,
			"text": tr("Neue Karte, volle %d Leben, eine Runde ohne Nebel. Der Angriff geht bis Runde %d – Punkte zählen nach der Stärke der Verteidigung. Aufgeben bringt keine Wertung.") % [Werte.START_LEBEN, Werte.LETZTE_RUNDE]}],
		"zeilen": ["  ·  ".join(wertung["zeilen"])],
		"knoepfe": [
			[tr("Weiter gegen %s") % gegner_name, func():
				spiel._tafel.visible = false
				_ersatz_uebernimmt(neu), spiel._F_KUPFER_HELL],
			[tr("Aufgeben · keine Wertung"), func():
				spiel._tafel.visible = false
				aktiv_pfad = str(neu.get("_pfad", ""))   # die nächste Verteidigung stand bereit – sie bekommt den Sieg
				aufgeben()
				spiel._zum_menue(), spiel._F_TEXT]],
	})


func _ersatz_uebernimmt(neu: Dictionary) -> void:
	geknackt += 1
	spiel.nebel.vergiss()
	spiel.nebel.frei_runde = spiel.welle + 1   # das neue Phantom zeigt sich eine Runde lang ohne Nebel
	for g in spiel.gegner:
		g.queue_free()
	spiel.gegner.clear()
	spiel._schlange = []
	spiel._pausen = []
	spiel._ausgaenge = []
	spiel._locker = []
	spiel._wurf_schlange = []
	spiel._wurf_aktiv = []
	spiel._im_flug = 0
	phantom = neu
	aktiv_pfad = str(neu.get("_pfad", ""))
	phantom.erase("_pfad")
	Werte.setze_anfuehrer(str(phantom.get("anfuehrer", "brakk")))   # Ersatz-Phantom mit seinem Anführer
	regeln_des_phantoms()
	spiel.leben = Werte.start_leben()
	spiel.setze_checkpoints(phantom["karte"]["checkpoints"])
	var b: Array = phantom["karte"].get("basis", [Werte.BASIS_ZELLE.x, Werte.BASIS_ZELLE.y])
	spiel.setze_basis(Vector2i(int(b[0]), int(b[1])))
	for i in spiel.karte.cp_feind.size():
		spiel.karte.cp_feind[i] = false
	spiel._naechste_bauphase()
	lade_stand()
	zeige_laufband()
	spiel._einblendung.banner(tr("NEUER GEGNER"), tr("%s übernimmt – volle %d Leben.") % [str(phantom.get("spieler", "?")), spiel.leben], spiel._F_KUPFER_HELL)
	spiel.melde(tr("Verteidigung geknackt! Ein Ersatz-Phantom (%s) übernimmt ab Runde %d – neue Karte, volle %d Leben.") % [str(phantom.get("spieler", "?")), spiel.welle, spiel.leben], 10.0)


## Angriff: Schlussbild mit Wertung; der Angriff wird als Angriffs-Phantom gespeichert.
func angriff_ende(grund: String, runde_gebucht: bool = false) -> void:
	if not runde_gebucht:
		runde_fertig()
	var welle: int = spiel.welle
	var endkampf: bool = spiel.endkampf
	spiel.phase = ENDE
	spiel._laufband.visible = false
	var genommen := 0
	var punkte := 0
	for e: Dictionary in angriff_log:
		punkte += int(e["punkte"])
		genommen += int(e["leben_genommen"])
	var wertung := Phantom.wertung(angriff_log)
	angriff_fertig = true
	spiel.loesche_zwischenstand()   # gewertet – kein „Fortsetzen“ mehr
	# Nur vollständige Angriffe (bis Runde 20) zählen für Rangliste, Profil und Online-Pool.
	var vollstaendig := welle >= Werte.LETZTE_RUNDE
	var daten := {
		"format": 1, "art": "angriff", "spieler": Profil.name(), "profil": Profil.id(), "begonnen": Time.get_datetime_string_from_system(),
		"gegen": str(phantom.get("quelle", "")),
		"portrait": Profil.portrait(),
		"start_runde": int(angriff_log[0]["runde"]) if not angriff_log.is_empty() else welle,   # erste Runde dieses Angriffs
		"ergebnis": {"ausgang": grund, "runde": welle, "leben_genommen": genommen, "punkte": punkte, "geknackt": geknackt + (1 if grund == "durchbruch" else 0),
			"durchgaenge_runde_20": spiel._durchgang if endkampf else 0, "wertung": wertung["gesamt"]},
		"runden": angriff_log,
	}
	var pfad := Phantom.speichere("angriff", daten) if vollstaendig else ""
	if vollstaendig:
		spiel.schlussbild.merke_export(daten, "angriff")
		Profil.angriff_ende(int(wertung["gesamt"]), geknackt + (1 if grund == "durchbruch" else 0))
	if geknackt + (1 if grund == "durchbruch" else 0) > 0:
		spiel.erfolg("einbrecher")
	if pfad != "":
		spiel._angriff_online.call_deferred(pfad, daten, int(wertung["gesamt"]))
	# Endtafel statt Textzeilen
	var geknackt_gesamt := geknackt + (1 if grund == "durchbruch" else 0)
	var titel := tr("DURCHBRUCH!")
	var farbe: Color = spiel._F_KUPFER_HELL
	var unter := tr("Die Verteidigung ist in Runde %d gefallen.") % welle if geknackt_gesamt <= 1 else tr("%d Verteidigungen geknackt, die letzte in Runde %d.") % [geknackt_gesamt, welle]
	if grund == "hq":
		titel = tr("HQ GEFALLEN")
		farbe = spiel._F_ROT
		unter = tr("Das Phantom hat den Gegenangriff gewonnen – aber jede Sekunde zählt.")
	elif grund == "patt":
		titel = tr("RUNDE 20 GEHALTEN")
		farbe = spiel._F_GOLD
		unter = tr("%d Sekunden lang hat sich nichts mehr bewegt.") % int(Phantom.PATT_SEK)
	elif grund == "abbruch":
		titel = tr("ANGRIFF BEENDET")
		farbe = spiel._F_GOLD
		unter = tr("Runde %d wurde abgebrochen – gewertet ist der Stand bis dahin.") % welle
	elif grund != "durchbruch":
		titel = tr("ANGRIFF BEENDET")
		farbe = spiel._F_GOLD
		unter = tr("Das Phantom hat keine weiteren Runden.")
	var zeilen: Array = ["  ·  ".join(wertung["zeilen"])]
	if endkampf:
		zeilen.append(tr("Runde 20: %d Durchgänge, %d Sekunden") % [spiel._durchgang, int(hq_sekunden())])
	if grund == "patt":
		zeilen.push_front(tr("Patt – Verteidigung hat gehalten"))
	if not vollstaendig:
		zeilen.append(tr("Kein Ersatz-Phantom mehr da – der Angriff endet vor Runde %d und zählt nicht für die Rangliste.") % Werte.LETZTE_RUNDE)
	elif pfad == "":
		zeilen.append(tr("(Speichern hat nicht geklappt.)"))
	var tafel_conf := {
		"kicker": tr("PHANTOM-ANGRIFF  ·  GEGEN %s") % str(phantom.get("spieler", "?")).to_upper(), "titel": titel, "titel_farbe": farbe, "rahmen": farbe,
		"untertitel": unter, "effekt": "kupfer" if grund != "hq" else "asche", "glitch": grund == "hq",
		"kacheln": [
			{"name": tr("PUNKTE"), "zahl": int(wertung["gesamt"]), "farbe": spiel._F_GOLD},
			{"name": tr("LEBEN GENOMMEN"), "zahl": genommen, "farbe": spiel._F_ROT, "symbol": "herz"},
			{"name": tr("GEKNACKT"), "zahl": geknackt_gesamt, "farbe": spiel._F_KUPFER},
			{"name": tr("BUDGET"), "zahl": punkte, "farbe": spiel._F_TEXT, "symbol": "muenze"}],
		"kaesten": [spiel.schlussbild.protokoll_kasten(tr("DEIN ANGRIFF IST JETZT EIN PHANTOM"), tr("Andere Spieler verteidigen ab jetzt gegen deine Wellen."))] if pfad != "" else [],
		"zeilen": zeilen,
		"knoepfe": spiel.schlussbild.revanche_knoepfe(spiel._F_KUPFER_HELL),
	}
	if pfad != "":
		var elo: Dictionary = spiel._elo_platz("angriff")   # Elo-Änderung zählt auf der Tafel
		if not elo.is_empty():
			tafel_conf["elo"] = elo
	Ton.spiele(spiel, "niederlage" if grund == "hq" else "sieg")
	spiel.schlussbild.zeige_tafel(tafel_conf)


# ------------------------------------------------------------ Fortsetzen nach geschlossenem Tab
# Angriff und Verteidigung stehen im Zwischenstand von main.gd: zu Beginn jeder Bauphase („laeuft“ false) und
# zu Beginn jeder Kampfphase („laeuft“ true, mit dem Bau und Plan dieser Runde). Die genommenen bzw. verlorenen
# Leben der laufenden Runde stehen billig in einer eigenen kleinen Datei (LAUF), nachgeschrieben bei jedem Leben.
# Fortsetzen mitten in einer Runde bucht die Runde mit diesem Stand und macht mit der nächsten Bauphase weiter –
# neu würfeln lässt sich eine Runde so nicht. Wer stattdessen etwas anderes startet, verliert den Lauf (Meldung
# wie beim Aufgeben-Knopf). Die Meldung steht so lange in ABBRUCH, bis sie angekommen ist.

const LAUF := "user://zwischenstand_lauf.json"
const ABBRUCH := "user://abbruch_offen.json"


## Angriff im Zwischenstand – alles, was zum Weiterspielen nötig ist (Daten, keine Knoten).
func speichern() -> Dictionary:
	var gesehen: Array = []
	for z: Vector2i in spiel.nebel.gesehen:
		gesehen.append([z.x, z.y])
	var p := {}
	for r: int in plaene:
		p[str(r)] = plaene[r]
	return {"phantom_pfad": phantom_pfad, "aktiv_pfad": aktiv_pfad, "aktiv_id": Online.id_von(aktiv_pfad),
		"ersatz": ersatz.duplicate(), "geknackt": geknackt, "plaene": p, "log": angriff_log.duplicate(true),
		"elite": elite.duplicate(true), "nebel": gesehen, "nebel_frei": spiel.nebel.frei_runde,
		"basis": [spiel.karte.basis.x, spiel.karte.basis.y], "cp_feind": Array(spiel.karte.cp_feind), "gegner_name": spiel._gegner_name}


## Startmenü → „Fortsetzen“ eines Angriffs: den gesicherten Stand herstellen (Bauphase der Runde). false = passt nicht.
func fortsetzen(d: Dictionary) -> bool:
	var a: Dictionary = Online._ganzzahlig(d.get("angriff", {}))   # JSON macht aus jeder Zahl eine Kommazahl
	var neu := Phantom.lade(str(a.get("aktiv_pfad", "")))
	if neu.is_empty() or (neu.get("runden", []) as Array).size() < int(d.get("welle", 0)):
		return false
	phantom = neu
	spiel.phantom_modus = "angriff"
	spiel.protokoll_an = false
	phantom_pfad = str(a.get("phantom_pfad", ""))
	aktiv_pfad = str(a.get("aktiv_pfad", ""))
	if str(a.get("aktiv_id", "")) != "" and not Online.pfad_id.has(aktiv_pfad):
		Online.pfad_id[aktiv_pfad] = str(a["aktiv_id"])   # die Liste ist nach dem Neuladen noch nicht da
	ersatz = (a.get("ersatz", []) as Array).duplicate()
	geknackt = int(a.get("geknackt", 0))
	plaene = {}
	for k: String in (a.get("plaene", {}) as Dictionary):
		plaene[int(k)] = a["plaene"][k]
	angriff_log = (a.get("log", []) as Array).duplicate(true)
	elite = (a.get("elite", {}) as Dictionary).duplicate(true)
	if not elite.has("folge"):
		elite = _neuer_draft()   # Stand von vor den Phantom-Eliten
	spiel._gegner_name = str(a.get("gegner_name", phantom.get("spieler", "")))
	Werte.setze_anfuehrer(str(phantom.get("anfuehrer", "brakk")))
	regeln_des_phantoms()
	spiel.setze_checkpoints(phantom["karte"]["checkpoints"])
	var b: Array = a.get("basis", phantom["karte"].get("basis", [Werte.BASIS_ZELLE.x, Werte.BASIS_ZELLE.y]))
	spiel.setze_basis(Vector2i(int(b[0]), int(b[1])))
	spiel._setze_runde(int(d["welle"]))
	spiel.leben = int(d["leben"])
	var feind: Array = a.get("cp_feind", [])
	for i in mini(feind.size(), spiel.karte.cp_feind.size()):
		spiel.karte.cp_feind[i] = bool(feind[i])
	spiel.nebel.vergiss()
	for z: Array in a.get("nebel", []):
		spiel.nebel.gesehen[Vector2i(int(z[0]), int(z[1]))] = true
	spiel.nebel.frei_runde = int(a.get("nebel_frei", -1))
	lade_stand()
	zeige_laufband()
	return true


## Startmenü → „Fortsetzen“ eines Angriffs (main.gd, _lade_zwischenstand). Lief die Runde schon, wird sie gebucht.
## false = passt nicht (Kartengröße, Phantom fehlt) – dann zählt der Lauf als verloren und der Stand ist weg.
func lade_angriff(d: Dictionary) -> bool:
	if int(d.get("spalten", 0)) != Werte.SPALTEN or int(d.get("zeilen", 0)) != Werte.ZEILEN or not fortsetzen(d):
		verwirf_offenen_lauf()
		return false
	spiel.melde(tr("Phantom-Angriff fortgesetzt: Runde %d.") % spiel.welle, 5.0)
	if bool(d.get("laeuft", false)):
		runde_abgebrochen(lauf_leben(spiel.welle))
	else:
		spiel._merke_sitzung("Bauphase")   # sprache: fest
		spiel._speichere_zwischenstand()
	return true


## Fortsetzen mitten in der Runde – Angriff: die Runde zählt mit den bis dahin genommenen Leben und wird wie ein
## Rundenende gebucht (Wertung, ggf. geknackt/Ersatz), dann geht es mit der nächsten Bauphase weiter.
## Runde 20 hat keine nächste Bauphase: der Angriff endet mit dem Stand bis dahin.
func runde_abgebrochen(genommen: int) -> void:
	var welle: int = spiel.welle
	spiel._leben_vor_runde = spiel.leben
	spiel.leben = maxi(spiel.leben - genommen, 0)
	spiel.melde(tr("Runde %d wurde abgebrochen und zählt mit %d genommenen Leben.") % [welle, genommen], 8.0)
	if spiel.leben <= 0:
		gefallen()
		return
	if welle >= Werte.LETZTE_RUNDE or welle >= runden():
		angriff_ende("abbruch" if welle >= Werte.LETZTE_RUNDE else "ende")
		return
	runde_fertig()
	spiel._naechste_bauphase()
	lade_stand()
	zeige_laufband()


## Fortsetzen mitten in der Runde – Phantom-Verteidigung: die Runde zählt mit den bis dahin verlorenen Leben
## (Beute dieser Runde gibt es nicht mehr), dann die nächste Bauphase. Runde 20: noch einmal von ihrer Bauphase an,
## die verlorenen Leben bleiben weg.
func verteidigung_runde_abgebrochen(verloren: int) -> void:
	spiel._leben_vor_runde = spiel.leben
	spiel._runde_start_ms = Time.get_ticks_msec()
	spiel.leben = maxi(spiel.leben - verloren, 0)
	spiel.melde(tr("Runde %d wurde abgebrochen und zählt mit %d verlorenen Leben.") % [spiel.welle, verloren], 8.0)
	if spiel.leben <= 0:
		spiel._verloren()
	elif spiel.welle >= Werte.LETZTE_RUNDE:
		spiel._speichere_zwischenstand()
	else:
		spiel._welle_geschafft()


## Bei jedem genommenen Leben (Angriff) bzw. verlorenen (Verteidigung): nur diese eine Zahl nachschreiben.
func merke_lauf() -> void:
	if spiel.ohne_spuren:
		return
	var f := FileAccess.open(LAUF, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"runde": spiel.welle, "leben": spiel._leben_vor_runde - spiel.leben}))
		f.close()


## Leben, die in der laufenden Runde `runde` schon weg waren (0 = keine Angabe zu dieser Runde).
static func lauf_leben(runde: int) -> int:
	if not FileAccess.file_exists(LAUF):
		return 0
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAUF))
	if not (d is Dictionary) or int((d as Dictionary).get("runde", 0)) != runde:
		return 0
	return maxi(int((d as Dictionary).get("leben", 0)), 0)


## Text für „Fortsetzen“ im Startmenü ("" = kein Phantom-Lauf).
static func fortsetzen_text(d: Dictionary) -> String:
	var wer := str(d.get("gegner", "?"))
	if str(d.get("phantom_modus", "")) == "angriff":
		return Sprache.t("Phantom-Angriff fortsetzen – Runde %d gegen %s.") % [int(d.get("welle", 0)), wer] + " " + Sprache.t("Etwas anderes starten zählt als Niederlage.")
	if str(d.get("phantom_modus", "")) == "verteidigung":
		return Sprache.t("Phantom-Verteidigung fortsetzen – Runde %d gegen %s.") % [int(d.get("welle", 0)), wer] + " " + Sprache.t("Etwas anderes starten zählt als Niederlage.")
	return ""


## Ein anderes Spiel startet, aber ein Phantom-Lauf steht noch offen: er zählt als verloren (wie der Aufgeben-Knopf),
## dann ist der Zwischenstand weg. Offline wird nur gelöscht.
func verwirf_offenen_lauf() -> void:
	var d: Dictionary = spiel.lies_zwischenstand()
	var art := str(d.get("phantom_modus", ""))
	if art == "angriff":
		var a: Dictionary = d.get("angriff", {})
		var id := str(a.get("aktiv_id", ""))
		melde_abbruch("angriff", id if id != "" else Online.id_von(str(a.get("aktiv_pfad", ""))))
	elif art == "verteidigung":
		var leben := int(d.get("leben", 0)) - (lauf_leben(int(d.get("welle", 0))) if bool(d.get("laeuft", false)) else 0)
		var protokoll: Variant = d.get("protokoll", {})
		if Anfuehrer.ranglistenfaehig(str(d.get("anfuehrer", "brakk"))) and not (protokoll is Dictionary and (protokoll as Dictionary).has("code")):
			var id := str(d.get("angriff_id", ""))
			melde_abbruch("verteidigung", id if id != "" else Online.id_von(str(d.get("angriff_pfad", ""))),
				Phantom.duell_ergebnis(Werte.START_LEBEN - leben, true, int(d.get("welle", 0))))
	else:
		return
	spiel.loesche_zwischenstand()


## Abbruch melden (Angriff: die stehende Verteidigung gewinnt; Verteidigung: Niederlage in dieser Runde). Bis die
## Meldung angekommen ist, steht sie in ABBRUCH – die Warteschlange in online.gd lebt nur im Speicher, ein
## geschlossener Tab verlöre sie sonst. Der nächste Programmstart sendet, was dort noch steht.
static var _unterwegs := {}   # Nummern der Meldungen, die gerade gesendet werden

static func melde_abbruch(art: String, id: String, ergebnis: float = 0.0) -> void:
	if id == "" or not Online.aktiv():
		return
	var e := {"art": art, "id": id, "ergebnis": ergebnis, "nr": Online.lauf_nummer()}
	var liste := _abbrueche()
	liste.append(e)
	_schreibe_abbrueche(liste)
	_sende_abbruch(e)


static func _sende_abbruch(e: Dictionary) -> void:
	var nr := str(e["nr"])
	if _unterwegs.has(nr):
		return
	_unterwegs[nr] = true
	var m: Dictionary
	if str(e["art"]) == "angriff":
		m = Online.angriff_abgebrochen(str(e["id"]), nr)
	else:
		m = Online.verteidigung_abgebrochen(str(e["id"]), float(e["ergebnis"]))
	var baum := Engine.get_main_loop() as SceneTree
	while not m.is_empty() and str(m["status"]) in ["offen", "laeuft"] and baum != null:
		await baum.process_frame
	_unterwegs.erase(nr)
	if m.is_empty() or str(m["status"]) == "fertig":
		_schreibe_abbrueche(_abbrueche().filter(func(x: Dictionary) -> bool: return str(x.get("nr", "")) != nr))
	else:
		Online.meldungen.erase(m)   # bleibt in ABBRUCH und geht beim nächsten Start neu hinaus


## Programmstart: was in ABBRUCH noch offen steht, noch einmal senden.
static func offene_abbrueche_senden() -> void:
	if not Online.aktiv():
		return
	for e: Dictionary in _abbrueche():
		_sende_abbruch(e)


static func _abbrueche() -> Array:
	if not FileAccess.file_exists(ABBRUCH):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ABBRUCH))
	return ((d as Dictionary).get("offen", []) as Array) if d is Dictionary else []


static func _schreibe_abbrueche(liste: Array) -> void:
	if liste.is_empty():
		if FileAccess.file_exists(ABBRUCH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ABBRUCH))
		return
	var f := FileAccess.open(ABBRUCH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"offen": liste}))
		f.close()
