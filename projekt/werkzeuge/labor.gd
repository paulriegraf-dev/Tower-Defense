extends SceneTree
## Balance-Labor, Schnelllauf (Schritt 9a, Teil 3). Bot-Partien headless, so schnell wie möglich, mit fester
## Schrittweite – das Ergebnis ist dasselbe wie im normalen Lauf (gleiche Samen, gleiche Züge).
##
## Partien in diesem Prozess spielen, Ergebnis als JSON-Zeilen anhängen:
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/labor.gd -- spiele <ausgabe.jsonl> <erster Samen> <Anzahl> <Anführer> <Kaufplan> [tempo=8] [grafik=neu] [runden=20]
## N Partien auf K Prozesse verteilen, Ergebnis nach labor/laeufe/<datum>-<name>.jsonl:
##   godot --headless --path . -s werkzeuge/labor.gd -- verteile <name> <Anzahl> <Prozesse> <Anführer|alle> <Kaufplan> [erster Samen] [tempo=8]
## UCB-Messung über alle Bauweisen (Schritt 9b), abbrechbar und fortsetzbar (gleicher Name):
##   godot --headless --path . -s werkzeuge/labor.gd -- ucb <name> <gesamt> [Prozesse=14] [n_start=5] [n_min=30] [c=0.5] [anfuehrer=alle] [spielarten=W6:K7,W6:K4,…]
## Anführer: brakk, irrtuermer, sonde7, paul (oder "alle" beim Verteilen). Kaufplan: einfach, zufall.
## ucb anfuehrer=brakk misst nur Brakk ohne Figur; die Arme mit gekauftem Brakk heißen anfuehrer=brakk+figur.
## modelle=E0,E1,… (spiele, verteile, ucb; Standard: TD_MODELL, sonst B2 = Standard seit 30.11.): Economy-Modelle aus labor/modelle/ (Name oder
## Pfad zu einer .json). spiele und verteile spielen die Anzahl je Modell mit denselben Samen; Kinder bekommen TD_MODELL.
## spielarten=… (ucb): nur diese Paare Wallform:Kaufplan statt aller; den Zufalls-Käufer gibt es je Modell trotzdem.
## Spielart P1, P2 … (auch als Kaufplan bei spiele und verteile): aufgezeichnete Partie aus labor/bauweisen/paul/. Samen,
## Karte, Checkpoints und Basis kommen aus der Datei (der Samen des Aufrufs wird ignoriert); im ucb darum genau 1 Partie
## je Modell – weitere wären dieselbe.
## stufen=tg,sc,pw, alle oder keine: Stufen v2 nur für diese Truppen (29.11.; auch eine Modell-Datei darf STUFEN_V2 setzen).
## 30.11.: Ohne stufen= gilt der Standard (alle drei). Das alte Spiel = modelle=E0 stufen=keine.
## auftragsbot=1 (Paul): Koffer zufällig, die genommenen Akten werden gezielt verfolgt (werkzeuge/auftragsbot.gd);
## je Runde schreibt Paul gewählt/erfüllt/verfehlt nach user://paul_statistik.jsonl.
## reaktiv=0 (Kontrolle): die Reaktionsregeln leck, sprenger, konter, fabrik_bedraengt der Kaufpläne bleiben aus.
## held=schaden|stuetze (spiele): kauft und führt den Helden des Anführers (scripts/labor/held_bot.gd) ab Runde held_ab=3;
## ausbilden=1 kauft Stufen dazu. Je Runde steht sein Beitrag unter "held".
## schub=<Geld> (spiele): Haltbarkeitstest, keine Balance – je Runde so viel Geld dazu und volle Leben, damit die Partie bis
## zum Ende läuft. wahl=0|1|2: welche Ausbauwahl der Bot zuerst nimmt (2 = die dritte).
## tempo = Simulationsschritte je Bild (Ergebnis unabhängig davon), grafik = neu (Standard, rechnet wie HD, ohne 3D) oder hd; klassisch rechnet anders (Trefferzeiten ab Stufe 2 hängen an den Bildern).
##
## Je Partie: Samen, Anführer, Kaufplan, je Runde Leben vorher/nachher, verlorene Checkpoints, Geld zu Beginn der
## Bauphase / beim Start / nach der Welle, Ausgaben nach Art, Schaden und Kills je Bauwerksart, Rundendauer (Spielzeit);
## am Ende Sieg/Niederlage und Runde. Online, Profil, Zwischenstand und partien/ sind dabei hart aus (Labor.sperren()).
## "meilensteine": je Meilenstein (MEILENSTEINE) die Runde, in der er zum ersten Mal erreicht war, sonst null.
## Je Runde "zins" (am Rundenende gezahlt, 0 ohne Abrechnung); "zins_leck" steht da, wenn abgerechnet wurde, und sagt,
## ob die Leck-Sperre griff. Je Runde "beute" (Prämien: am Rundenende ausgezahlt nach Abzug, bei sofortiger Auszahlung
## die Summe der Welle), "beute_abzug" und "rundenwert" (29.11.).

const ANFUEHRER: Array[String] = ["brakk", "irrtuermer", "sonde7", "paul"]
const WELLE_MAX_SEK := 900.0   # Spielzeit; länger = Abbruch (hängt fest)
## Reihenfolge = Reihenfolge im Bericht. Fabriken und Stufen zählen ohne die Pilotenfabriken der Batterien.
const MEILENSTEINE: Array[String] = ["fabrik_3", "fabrik_4", "stufe1_erste", "stufe2_erste", "stufe3_erste", "stufe3_zweite", "brakk", "batterie", "turm_erster", "turmstufe2_erste"]

var modus := ""
var args: PackedStringArray
var optionen := {}
var held_bot: HeldBot
var auftragsbot: Auftragsbot   # auftragsbot=1 (nur Paul): verfolgt die genommenen Akten

# --- spiele
var ausgabe := ""
var samen := 0
var anzahl := 1
var anfuehrer := "brakk"
var kaufplan_name := "einfach"
var tempo := 8.0
var runden_max := 20
var modelle: Array[String] = []   # Kurznamen (E0 …) in der Reihenfolge des Aufrufs
var modell_quelle := {}           # Kurzname -> Name oder Pfad, wie ihn TD_MODELL bekommt
var nr := 0
var bot: BotApi
var plan: Variant   # Kaufplan (einfach/zufall), Bauweise ("W1:K3") oder Nachspiel ("P1")
var reaktiv := true
var schritt := "neu"
var partie: Dictionary
var runde: Dictionary
var t_partie := 0
var _naechster_kauf := 0
var t_alle := 0
var zeiten := {"physik": 0.0, "bild": 0.0, "kauf": 0.0, "bilder": 0}   # Option messen=1: wohin geht die Rechenzeit?

# --- verteile
var kinder: Array = []   # [{"pid", "datei"}]
var ziel_datei := ""
var t_verteilen := 0


func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	var rest: PackedStringArray = []
	for a in args:
		if "=" in a:
			optionen[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			rest.append(a)
	args = rest
	if optionen.get("auftragsbot", "") == "1":   # Kinder erben die Umgebung: Koffer zufällig, Statistik je Runde
		OS.set_environment("TD_PAUL_AUTOWAHL", "1")
		OS.set_environment("TD_STATISTIK", "1")
	if args.is_empty():
		print("Aufruf: siehe Kopf von werkzeuge/labor.gd")
		quit(1)
		return
	modus = args[0]
	tempo = float(optionen.get("tempo", "8"))
	runden_max = int(optionen.get("runden", "20"))
	reaktiv = str(optionen.get("reaktiv", "1")) != "0"
	Labor.sperren()
	if optionen.has("stufen"):
		OS.set_environment("TD_STUFEN", str(optionen["stufen"]))   # 29.11.: Kinder erben die Umgebung, main liest sie beim Partiestart
		print("LABOR: Stufen v2 für %s" % ", ".join(PackedStringArray(Werte.stufen_liste(str(optionen["stufen"])))))
	if not _lies_modelle():
		modus = ""
		quit(1)
		return
	if modus == "spiele":
		ausgabe = args[1]
		samen = int(args[2])
		anzahl = int(args[3])
		anfuehrer = args[4]
		kaufplan_name = args[5]
		OS.set_environment("TD_GRAFIK", str(optionen.get("grafik", "neu")))   # "neu" rechnet wie HD (klassisch nicht: andere Trefferzeiten ab Stufe 2)
		Engine.max_physics_steps_per_frame = maxi(8, ceili(tempo) + 2)
		t_alle = Time.get_ticks_msec()
	elif modus == "verteile":
		_verteile()
	elif modus == "ucb":
		_ucb_start()
	else:
		print("Unbekannter Modus: ", modus)
		quit(1)


## Option modelle= lesen und jede Datei prüfen, bevor irgendetwas startet (sonst liefe ein Kind still mit Standardwerten).
func _lies_modelle() -> bool:
	var roh := str(optionen.get("modelle", ""))
	if roh == "":
		roh = OS.get_environment("TD_MODELL") if OS.get_environment("TD_MODELL") != "" else Werte.STANDARD_MODELL   # 30.11.: Standard B2 statt E0
	for m in roh.split(",", false):
		var fehler: String = Werte.pruefe_modell(m)
		if fehler != "":
			print("LABOR: Modell-Fehler – ", fehler)
			return false
		var kurz: String = Werte.modell_pfad(m).get_file().get_basename()
		if modell_quelle.has(kurz):
			print("LABOR: Modell „%s“ steht doppelt in der Liste." % kurz)
			return false
		modelle.append(kurz)
		modell_quelle[kurz] = m
	return not modelle.is_empty()


func _process(_delta: float) -> bool:
	if modus == "":
		return true
	if optionen.has("messen"):
		zeiten["physik"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		zeiten["bild"] += Performance.get_monitor(Performance.TIME_PROCESS)
		zeiten["bilder"] += 1
	if modus == "verteile":
		return _warte_auf_kinder()
	if modus == "ucb":
		return _ucb_schritt()
	return _spiele_schritt()


# ------------------------------------------------------------------ spiele

func _spiele_schritt() -> bool:
	match schritt:
		"neu":
			var alle := anzahl * modelle.size()
			if nr >= alle:
				print("LABOR: %d Partien in %.1f s (%.2f s je Partie)" % [alle, (Time.get_ticks_msec() - t_alle) / 1000.0, (Time.get_ticks_msec() - t_alle) / 1000.0 / maxf(alle, 1)])
				if optionen.has("messen"):
					print("MESSUNG: Simulation (Physik) %.1f s, Bild-Verarbeitung (_process) %.1f s, Einkauf %.1f s, %d Bilder" % [zeiten["physik"], zeiten["bild"], zeiten["kauf"], zeiten["bilder"]])
				return true
			if bot != null:
				bot.spiel.queue_free()
			var s := samen + nr % anzahl
			var modell: String = modelle[nr / anzahl]
			OS.set_environment("TD_MODELL", str(modell_quelle[modell]))   # main.gd lädt es beim Start der Partie
			Werte.lade_modell(str(modell_quelle[modell]))
			var karte := "paulland"
			var aufzeichnung := {}
			if Nachspiel.ist_spielart(kaufplan_name):
				aufzeichnung = Nachspiel.lade(kaufplan_name)
				if aufzeichnung.is_empty() or str(aufzeichnung["anfuehrer"]) != anfuehrer:
					print("LABOR: %s%s" % [kaufplan_name, " fehlt in " + Nachspiel.ORDNER if aufzeichnung.is_empty() else " wurde mit Anführer „%s“ gespielt, nicht „%s“." % [aufzeichnung["anfuehrer"], anfuehrer]])
					quit(1)
					return true
				if nr == 0:
					print("Hinweis: %s hat einen festen Samen (%d) – der Samen aus dem Aufruf wird ignoriert." % [kaufplan_name, int(aufzeichnung["samen"])])
				s = int(aufzeichnung["samen"])
				karte = str(aufzeichnung["karte"])
			bot = BotApi.neue_partie(root, anfuehrer, s, karte)
			partie = {"samen": s, "anfuehrer": anfuehrer, "kaufplan": kaufplan_name, "modell": modell, "karte": Werte.karte_name if Werte.karte_name != "" else "paulland", "runden": []}
			if not aufzeichnung.is_empty():
				plan = Nachspiel.new(aufzeichnung)
				partie["wallform"] = "Paul"
				partie["figur"] = false
			elif ":" in kaufplan_name:
				plan = _bauweise(kaufplan_name, s)
				partie["wallform"] = kaufplan_name.get_slice(":", 0)
				partie["kaufplan"] = kaufplan_name.get_slice(":", 1)
				partie["variante"] = plan.variante
				partie["wahl"] = ["A", "B", "C"][plan.wahl]
				partie["figur"] = plan.mit_figur
			else:
				plan = Kaufplan.new(kaufplan_name, s)
			auftragsbot = Auftragsbot.new(s) if anfuehrer == "paul" and optionen.get("auftragsbot", "") == "1" else null
			held_bot = null
			partie["held"] = str(optionen.get("held", ""))
			partie["meilensteine"] = {}
			for m: String in MEILENSTEINE:
				partie["meilensteine"][m] = null
			t_partie = Time.get_ticks_msec()
			schritt = "warten"
		"warten":
			if bot.bereit():
				bot.spiel._tempo_faktor = tempo
				Engine.time_scale = Werte.SPIELTEMPO * tempo
				if plan is Nachspiel:
					plan.richte_ein(bot)
				if str(optionen.get("held", "")) != "":
					held_bot = HeldBot.new(bot, anfuehrer, str(optionen["held"]), int(optionen.get("held_ab", "3")), str(optionen.get("ausbilden", "0")) == "1")
				schritt = "bauen"
		"bauen":
			var s: Node = bot.spiel
			if s.phase == 2 or s.welle > runden_max:
				return _partie_fertig()
			if optionen.has("schub"):
				s.budget += int(optionen["schub"])
				s.leben = Werte.start_leben()
			runde = {"runde": s.welle, "leben_vorher": s.leben, "geld_bauphase": s.budget}
			bot.ausgaben_abholen()
			bot.zuege_abholen()
			var t_kauf := Time.get_ticks_usec()
			var ruecklage := mini(auftragsbot.vor_kauf(bot), int(s.budget)) if auftragsbot != null else 0
			if held_bot != null:
				ruecklage += held_bot.vor_kauf()
			s.budget -= ruecklage   # Budget-Ziel der Akten: der Kaufplan sieht dieses Geld nicht
			plan.kaufe(bot)
			s.budget += ruecklage
			if auftragsbot != null:
				auftragsbot.nach_kauf(bot)
			if held_bot != null:
				held_bot.nach_kauf()
			if not plan is Nachspiel:
				bot.besatzung_zuweisen()   # 29.11. Stufen v2: Pfeile auf freie Tuerme
			zeiten["kauf"] += (Time.get_ticks_usec() - t_kauf) / 1000000.0
			runde["ausgaben"] = bot.ausgaben_abholen()
			runde["zuege"] = bot.zuege_abholen()
			if plan is Bauweise and not plan.reaktionen.phase.is_empty():
				runde["reaktionen"] = plan.reaktionen.phase.duplicate()
			runde["geld_start"] = s.budget
			runde["bau"] = _bau_kurz()
			_merke_meilensteine(int(runde["runde"]))
			var r := bot.welle_starten()
			if not r["ok"]:
				runde["fehler"] = "Welle startet nicht: " + str(r["grund"])
				partie["runden"].append(runde)
				partie["ergebnis"] = "kein_start"
				return _partie_fertig()
			schritt = "welle"
		"welle":
			var s: Node = bot.spiel
			bot.beobachter.tick()
			if held_bot != null:
				held_bot.tick()
			if s.phase == 1:
				# Gegenangriff (Runde 20): keine Bauphase, aber alles außer Erdwällen darf gebaut werden – nachkaufen
				if s.endkampf:
					if not runde.has("angriffsweg"):
						runde["angriffsweg"] = s.karte.angriffs_pfad.size()   # 0 = die Truppen haben keinen Fußweg zum HQ
						runde["geld_gegenangriff"] = s.budget
						_naechster_kauf = s._kampf_tick
					if s._kampf_tick >= _naechster_kauf and plan is Bauweise:
						_naechster_kauf = s._kampf_tick + roundi(10.0 / Werte.SIM_SCHRITT)
						plan.kaufe(bot)
						bot.besatzung_zuweisen()
				if s._kampf_tick * Werte.SIM_SCHRITT > WELLE_MAX_SEK * (3.0 if s.endkampf else 1.0):
					runde["fehler"] = "Welle zu lang"
					partie["ergebnis"] = "abbruch"
					_runde_schliessen()
					return _partie_fertig()
				return false
			_runde_schliessen()
			schritt = "bauen"
	return false


## Züge einer nachgespielten Partie mitten in der Welle: vor dem Simulationsschritt, nach dem sie im Spiel kamen.
func _physics_process(_takt: float) -> bool:
	if modus == "spiele" and schritt == "welle" and plan is Nachspiel:
		plan.welle_tick(bot)
	return false


func _runde_schliessen() -> void:
	bot.beobachter.welle_endet()
	var s: Node = bot.spiel
	var cps: Array = []
	for f: bool in s.karte.cp_feind:
		cps.append(f)
	runde["leben_nachher"] = s.leben
	if held_bot != null and s.kommandant != null:
		runde["held"] = held_bot.beitrag()
	runde["checkpoints_verloren"] = int(s._cp_verloren)
	runde["checkpoints_beim_gegner"] = cps
	runde["geld_ende"] = s.budget
	runde["quellen"] = bot.quellen_der_welle()
	runde["sek"] = snappedf(s._kampf_tick * Werte.SIM_SCHRITT, 0.1)
	runde["zins"] = int(s.zins_runde.get("zins", 0))
	runde["beute"] = int(s.runde_geld["beute"])               # 29.11. B2: ausgezahlt bzw. sofort gutgeschrieben
	runde["beute_abzug"] = int(s.runde_geld["beute_abzug"])
	runde["rundenwert"] = int(s.runde_geld["rundenwert"])
	if not s.zins_runde.is_empty():
		runde["zins_leck"] = bool(s.zins_runde["leck"])
	_merke_meilensteine(int(runde["runde"]))   # auch, was mitten in der Welle gekauft wurde
	partie["runden"].append(runde)


## Was ist jetzt erreicht? Jeder Meilenstein behält die erste Runde.
func _merke_meilensteine(nr_runde: int) -> void:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	var fabriken := 0
	var ab_stufe := [0, 0, 0, 0]   # so viele Fabriken haben mindestens Stufe 1, 2, 3
	var batterie := false
	for z: Vector2i in s.fabriken:
		if k.paar.has(z):
			batterie = true   # Pilotenfabrik: gehört zur Batterie
			continue
		fabriken += 1
		for stufe in range(1, 4):
			if int(s.fabriken[z].get("stufe", 0)) >= stufe:
				ab_stufe[stufe] += 1
	var tuerme: Array = k.ausbau.keys().filter(func(z: Vector2i) -> bool: return k.ausbau[z] == Karte.TURM)
	var erreicht := {"fabrik_3": fabriken >= 3, "fabrik_4": fabriken >= 4, "stufe1_erste": ab_stufe[1] >= 1, "stufe2_erste": ab_stufe[2] >= 1,
		"stufe3_erste": ab_stufe[3] >= 1, "stufe3_zweite": ab_stufe[3] >= 2, "brakk": s.kommandant != null, "batterie": batterie,
		"turm_erster": not tuerme.is_empty(), "turmstufe2_erste": tuerme.any(func(z: Vector2i) -> bool: return int(k.turm_stufe.get(z, 1)) >= 2)}
	for m: String in MEILENSTEINE:
		if partie["meilensteine"][m] == null and erreicht[m]:
			partie["meilensteine"][m] = nr_runde


func _bau_kurz() -> Dictionary:
	var s: Node = bot.spiel
	var zahl := {}
	for z: Vector2i in s.karte.feld:
		var art := bot._bauwerksart(z)
		zahl[art] = int(zahl.get(art, 0)) + 1
	# "weglaenge": der Weg der nächsten Welle (kürzer, wenn er an einem verlorenen Checkpoint beginnt); "weg_voll": von der
	# Zone durch alle Checkpoints (nur die Wälle ändern ihn); "waelle": alle Erdwälle samt Ausbauten;
	# "durch_waelle": wie oft ein Gegnerweg von irgendeinem Start durch einen Wall muss (0 = offen)
	var wege := Wegbau.wege(s.karte)
	var durch := 0
	for w: Array in wege:
		durch += Wegbau.durch(s.karte, w)
	var voll: int = (wege[1] as Array).size() if wege.size() > 1 else s.karte.pfad.size()
	return {"anzahl": zahl, "weglaenge": s.karte.pfad.size(), "weg_voll": voll, "waelle": s.karte.feld.values().count(Karte.WALL), "durch_waelle": durch}


func _partie_fertig() -> bool:
	var s: Node = bot.spiel
	if not partie.has("ergebnis"):
		if s.phase == 2:
			partie["ergebnis"] = s.ausgang if s.ausgang != "" else "niederlage"
		else:
			partie["ergebnis"] = "bis_runde_%d" % runden_max
	partie["runde"] = s.welle
	partie["leben_start"] = Werte.start_leben()
	if plan is Bauweise:
		partie["plan"] = plan.zaehler
		if plan.hat_reaktionen():
			partie["reaktiv"] = reaktiv
			if reaktiv:
				partie["reaktionen"] = plan.reaktionen.zaehler
	elif plan is Nachspiel:
		plan.abschluss()
		partie["aktionen"] = {"gesamt": plan.gesamt, "gelungen": plan.gelungen}
		partie["nicht_moeglich"] = plan.gescheitert.size()
		partie["gescheitert"] = plan.gescheitert
	partie["leben"] = s.leben
	if Werte.stufen_aktiv():
		# 29.11. Stufen v2: welche Karten diese Partie je Truppe gekauft hat
		var an: Array = []
		for typ: String in Werte.STUFEN_TRUPPEN:
			if Werte.v2(typ):
				an.append(typ)
		partie["stufen"] = an
		partie["stufen_wahl"] = bot.stufen_wahl
	partie["sek_echt"] = snappedf((Time.get_ticks_msec() - t_partie) / 1000.0, 0.1)
	var f := FileAccess.open(ausgabe, FileAccess.READ_WRITE if FileAccess.file_exists(ausgabe) else FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(partie))
	f.close()
	print("Partie Samen %d: %s in Runde %d, Leben %d, %.1f s" % [partie["samen"], partie["ergebnis"], partie["runde"], partie["leben"], partie["sek_echt"]])
	nr += 1
	schritt = "neu"
	return false


## Bauweise "W1:K3" für eine Partie: Abwandlung (0–3) und Stufe-3-Wahl (A/B) aus dem Samen gewürfelt (Zuschnitt B),
## mit variante=/wahl= fest einstellbar. figur=1: Brakk wird gekauft.
func _bauweise(name: String, s: int) -> Bauweise:
	var wf: Dictionary = Bauweise.lade_json("wallformen.json")
	var kp: Dictionary = Bauweise.lade_json("kaufplaene.json")
	var w := name.get_slice(":", 0)
	var k := name.get_slice(":", 1)
	var plan_k: Dictionary = (kp[k] as Dictionary).duplicate(true)
	plan_k["anfuehrer"] = kp.get("_anfuehrer", {})
	plan_k["anfuehrer_reserve"] = kp.get("_anfuehrer_reserve", {})
	var variante := int(optionen.get("variante", str(absi(hash([s, "variante"])) % 4)))
	var wahl := int(optionen.get("wahl", str(absi(hash([s, "wahl"])) % 2)))
	var bw := Bauweise.new(wf.get(w, {"art": "keine"}), plan_k, variante, wahl, anfuehrer, str(optionen.get("figur", "0")) == "1", s)
	bw.reaktiv = reaktiv
	return bw


# ------------------------------------------------------------------ verteile

func _verteile() -> void:
	var name := args[1]
	var n := int(args[2])
	var k := maxi(1, int(args[3]))
	var wer := args[4]
	var kp := args[5]
	var erster := int(args[6]) if args.size() > 6 else 1
	var ordner := Labor.ordner_anlegen()
	var datum := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	ziel_datei = ordner.path_join("%s-%s.jsonl" % [datum, name])
	var liste: Array[String] = ANFUEHRER if wer == "alle" else ([wer] as Array[String])
	# Aufträge: je Modell und Anführer n Partien (gleiche Samen je Modell), in Blöcke für die Prozesse geschnitten
	var auftraege: Array = []
	for modell: String in modelle:
		for a: String in liste:
			var je := ceili(float(n) / k)
			var start := erster
			var rest := n
			while rest > 0:
				var m := mini(je, rest)
				auftraege.append([a, start, m, modell])
				start += m
				rest -= m
	var exe := OS.get_executable_path()
	var projekt := ProjectSettings.globalize_path("res://")
	var i := 0
	for auf: Array in auftraege:
		var datei := ordner.path_join(".teil-%s-%d.jsonl" % [datum, i])
		var p := ["--headless", "--path", projekt, "--fixed-fps", "60", "--audio-driver", "Dummy", "-s", "werkzeuge/labor.gd", "--",
				"spiele", datei, str(auf[1]), str(auf[2]), auf[0], kp, "tempo=" + str(optionen.get("tempo", "8")), "runden=" + str(runden_max), "reaktiv=" + ("1" if reaktiv else "0")]
		OS.set_environment("TD_MODELL", str(modell_quelle[auf[3]]))   # das Kind erbt die Umgebung
		var pid := OS.create_process(exe, p)
		kinder.append({"pid": pid, "datei": datei, "auftrag": auf})
		i += 1
	t_verteilen = Time.get_ticks_msec()
	print("LABOR: %d Prozesse für %d Partien gestartet (%s; Modelle %s), Ziel %s" % [kinder.size(), n * liste.size() * modelle.size(), ", ".join(PackedStringArray(liste)), ", ".join(PackedStringArray(modelle)), ziel_datei])
	print("Hinweis: %d Kerne. Mehr Prozesse als Kerne bringen nichts." % OS.get_processor_count())


func _warte_auf_kinder() -> bool:
	for kind: Dictionary in kinder:
		if OS.is_process_running(int(kind["pid"])):
			return false
	var aus := FileAccess.open(ziel_datei, FileAccess.WRITE)
	var zahl := 0
	var siege := 0
	for kind: Dictionary in kinder:
		if not FileAccess.file_exists(kind["datei"]):
			print("FEHLT: Ergebnis von ", kind["auftrag"])
			continue
		for zeile in FileAccess.get_file_as_string(kind["datei"]).split("\n", false):
			aus.store_line(zeile)
			zahl += 1
			var p: Variant = JSON.parse_string(zeile)
			if p is Dictionary and str(p.get("ergebnis", "")) == "sieg":
				siege += 1
		DirAccess.remove_absolute(kind["datei"])
	aus.close()
	var sek := (Time.get_ticks_msec() - t_verteilen) / 1000.0
	print("LABOR: %d Partien in %.1f s gesammelt (%.2f s je Partie über alle Prozesse), %d Siege → %s" % [zahl, sek, sek / maxf(zahl, 1), siege, ziel_datei])
	return true



# ------------------------------------------------------------------ ucb (Schritt 9b)
## Arme = Anführer × Modell × Wallform × Kaufplan, Name "<anfuehrer>|<modell>|<W>|<K>" (Zuschnitt B: Abwandlung und
## Stufe-3-Wahl je Partie gewürfelt), dazu je Anführer und Modell der Zufalls-Käufer. Erst n_start Partien je Arm, dann
## UCB (Mittelwert + c * sqrt(ln t / n)) bis gesamt vergeben ist, zuletzt jeder Arm auf mindestens n_min. Ein Arm ohne
## einen einzigen Sieg bekommt in der UCB-Phase nach n_min nichts mehr (UCB allein tut das nicht: sein Wert zählt auch
## die erreichte Runde, ein Arm, der immer in R18 scheitert, sieht gut aus). Wert einer Partie = erreichte Runde / 20,
## bei Sieg dazu Restleben / Startleben. Jede fertige Partie wird sofort angehängt (labor/laeufe/ucb-<name>.jsonl); ein Neustart
## mit demselben Namen liest die Datei, sammelt liegengebliebene Teilergebnisse ein und macht weiter.

const UCB_ANFUEHRER: Array[String] = ["brakk", "brakk+figur", "irrtuermer", "sonde7", "paul"]
var ucb_datei := ""
var ucb_tmp := ""
var ucb_arme: Array[String] = []
var ucb_stat := {}          # Arm -> {"n", "summe", "siege", "laufend"}
var ucb_kinder: Array = []  # [{"pid", "datei", "arm", "samen"}]
var ucb_samen := 100000
var ucb_gesamt := 0
var ucb_vergeben := 0
var ucb_fertig_neu := 0
var ucb_n_start := 5
var ucb_n_min := 30
var ucb_c := 0.5
var ucb_prozesse := 14
var ucb_t0 := 0
var ucb_bekannt := {}       # Samen, die schon in der Datei stehen


func _ucb_start() -> void:
	var name := args[1]
	ucb_gesamt = int(args[2])
	ucb_prozesse = int(args[3]) if args.size() > 3 else 14
	ucb_n_start = int(optionen.get("n_start", "5"))
	ucb_n_min = int(optionen.get("n_min", "30"))
	ucb_c = float(optionen.get("c", "0.5"))
	var nur := str(optionen.get("anfuehrer", "alle"))
	var ordner := Labor.ordner_anlegen()
	ucb_datei = ordner.path_join("ucb-%s.jsonl" % name)
	ucb_tmp = ordner.path_join(".tmp-" + name)
	DirAccess.make_dir_recursive_absolute(ucb_tmp)
	var wallformen: Array = (Bauweise.lade_json("wallformen.json") as Dictionary).keys()
	var kaufplaene: Array = (Bauweise.lade_json("kaufplaene.json") as Dictionary).keys().filter(func(k: String) -> bool: return not k.begins_with("_") and k != "Z")
	wallformen.sort()
	kaufplaene.sort()
	# Spielarten: alle Wallform × Kaufplan oder nur die genannten Paare
	var paare: Array[String] = []
	var pauls := {}   # "P1" -> Anführer der Aufzeichnung
	for sa in str(optionen.get("spielarten", "")).split(",", false):
		if Nachspiel.ist_spielart(sa) and not Nachspiel.lade(sa).is_empty():
			var d := Nachspiel.lade(sa)
			pauls[sa] = str(d["anfuehrer"])
			print("Hinweis: %s hat einen festen Samen (%d) – 1 Partie je Modell (weitere wären dieselbe)." % [sa, int(d["samen"])])
			continue
		if sa.get_slice_count(":") != 2 or not wallformen.has(sa.get_slice(":", 0)) or not kaufplaene.has(sa.get_slice(":", 1)):
			print("UCB: unbekannte Spielart „%s“ (Wallformen %s, Kaufpläne %s)" % [sa, ", ".join(PackedStringArray(wallformen)), ", ".join(PackedStringArray(kaufplaene))])
			modus = ""
			quit(1)
			return
		if not paare.has(sa):
			paare.append(sa)
	if paare.is_empty() and pauls.is_empty():
		for w: String in wallformen:
			for k: String in kaufplaene:
				paare.append("%s:%s" % [w, k])
	for a: String in UCB_ANFUEHRER:
		if nur != "alle" and a != nur:
			continue
		for modell: String in modelle:
			for sa: String in paare:
				ucb_arme.append("%s|%s|%s|%s" % [a, modell, sa.get_slice(":", 0), sa.get_slice(":", 1)])
			for pn: String in pauls:
				if pauls[pn] == a:
					ucb_arme.append("%s|%s|Paul|%s" % [a, modell, pn])
			ucb_arme.append("%s|%s|-|Z" % [a, modell])
	if optionen.has("filter"):
		ucb_arme = ucb_arme.filter(func(arm: String) -> bool: return str(optionen["filter"]) in arm)   # zum Testen: nur Arme mit diesem Text
	if ucb_arme.is_empty():
		print("UCB: keine Arme (anfuehrer=%s; möglich: %s)" % [nur, ", ".join(PackedStringArray(UCB_ANFUEHRER))])
		modus = ""
		quit(1)
		return
	for arm in ucb_arme:
		ucb_stat[arm] = {"n": 0, "summe": 0.0, "siege": 0, "laufend": 0}
	# Fortsetzen: vorhandene Ergebnisse und liegengebliebene Teilergebnisse
	if FileAccess.file_exists(ucb_datei):
		for zeile in FileAccess.get_file_as_string(ucb_datei).split("\n", false):
			_ucb_zaehle(JSON.parse_string(zeile), false)
	for f in DirAccess.get_files_at(ucb_tmp):
		var pfad := ucb_tmp.path_join(f)
		for zeile in FileAccess.get_file_as_string(pfad).split("\n", false):
			_ucb_zaehle(JSON.parse_string(zeile), true)
		DirAccess.remove_absolute(pfad)
	var n := 0
	for arm in ucb_stat:
		n += int(ucb_stat[arm]["n"])
	ucb_vergeben = n
	ucb_t0 = Time.get_ticks_msec()
	print("UCB: %d Arme, %d Partien schon da, zu Beginn %d je Arm, UCB bis %d vergeben, dann jeder Arm mindestens %d; %d Prozesse -> %s" % [ucb_arme.size(), n, ucb_n_start, ucb_gesamt, ucb_n_min, ucb_prozesse, ucb_datei])


static func _arm_von(p: Dictionary) -> String:
	var a := str(p.get("anfuehrer", "brakk")) + ("+figur" if bool(p.get("figur", false)) else "")
	return "%s|%s|%s|%s" % [a, str(p.get("modell", "E0")), str(p.get("wallform", "-")), str(p.get("kaufplan", "?"))]   # alte Zeilen ohne Modell = E0


static func wert(p: Dictionary) -> float:
	var w := float(mini(int(p.get("runde", 0)), 20)) / 20.0
	if str(p.get("ergebnis", "")) == "sieg":
		w += float(p.get("leben", 0)) / maxf(float(p.get("leben_start", 15)), 1.0)
	return w


func _ucb_zaehle(p: Variant, neu: bool) -> void:
	if not (p is Dictionary):
		return
	var s := int(p.get("samen", 0))
	var arm := _arm_von(p)
	var paul := _ist_paul(arm)
	if not paul:
		ucb_samen = maxi(ucb_samen, s + 1)
	var schluessel: Variant = "%s#%d" % [arm, s] if paul else s   # P-Partien teilen sich den Samen über die Modelle
	if ucb_bekannt.has(schluessel):
		return
	ucb_bekannt[schluessel] = true
	if not ucb_stat.has(arm):
		ucb_stat[arm] = {"n": 0, "summe": 0.0, "siege": 0, "laufend": 0}
	ucb_stat[arm]["n"] = int(ucb_stat[arm]["n"]) + 1
	ucb_stat[arm]["summe"] = float(ucb_stat[arm]["summe"]) + wert(p)
	if str(p.get("ergebnis", "")) == "sieg":
		ucb_stat[arm]["siege"] = int(ucb_stat[arm]["siege"]) + 1
	if neu:
		p["arm"] = arm
		p["wert"] = snappedf(wert(p), 0.001)
		var f := FileAccess.open(ucb_datei, FileAccess.READ_WRITE if FileAccess.file_exists(ucb_datei) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify(p))
		f.close()


static func _ist_paul(arm: String) -> bool:
	return "|Paul|" in arm


## So viele Partien braucht ein Arm: `n`, eine nachgespielte Partie aber nur eine.
static func _soll(arm: String, n: int) -> int:
	return mini(n, 1) if _ist_paul(arm) else n


func _ucb_naechster_arm() -> String:
	var bester := ""
	var beste := -INF
	# 1) jeder Arm n_start Partien
	for arm in ucb_arme:
		var n := int(ucb_stat[arm]["n"]) + int(ucb_stat[arm]["laufend"])
		if n < _soll(arm, ucb_n_start) and -n > beste:
			beste = -n
			bester = arm
	if bester != "":
		return bester
	# 2) UCB, bis gesamt vergeben ist
	if ucb_vergeben < ucb_gesamt:
		var t := 0
		for arm in ucb_arme:
			t += int(ucb_stat[arm]["n"])
		for arm in ucb_arme:
			var st: Dictionary = ucb_stat[arm]
			var n := maxi(int(st["n"]), 1)
			var n_eff := int(st["n"]) + int(st["laufend"])
			if _ist_paul(arm) and n_eff >= 1:
				continue
			if n_eff >= ucb_n_min and int(st["siege"]) == 0:
				continue   # dauerhaft 0 %: nach n_min keine weiteren Partien
			var mittel := float(st["summe"]) / n
			var u := mittel + ucb_c * sqrt(log(maxf(t, 2.0)) / maxf(n_eff, 1.0))
			if u > beste:
				beste = u
				bester = arm
		if bester != "":
			return bester
	# 3) jeder Arm mindestens n_min
	for arm in ucb_arme:
		var n := int(ucb_stat[arm]["n"]) + int(ucb_stat[arm]["laufend"])
		if n < _soll(arm, ucb_n_min) and -n > beste:
			beste = -n
			bester = arm
	return bester


func _ucb_schritt() -> bool:
	# fertige Kinder einsammeln
	for i in range(ucb_kinder.size() - 1, -1, -1):
		var kind: Dictionary = ucb_kinder[i]
		if OS.is_process_running(int(kind["pid"])):
			continue
		ucb_kinder.remove_at(i)
		ucb_stat[kind["arm"]]["laufend"] = int(ucb_stat[kind["arm"]]["laufend"]) - 1
		if FileAccess.file_exists(kind["datei"]):
			for zeile in FileAccess.get_file_as_string(kind["datei"]).split("\n", false):
				_ucb_zaehle(JSON.parse_string(zeile), true)
			DirAccess.remove_absolute(kind["datei"])
			ucb_fertig_neu += 1
			if ucb_fertig_neu % 25 == 0:
				_ucb_stand()
		else:
			print("UCB: keine Ausgabe von Samen %d (%s) - Partie zählt nicht" % [kind["samen"], kind["arm"]])
	# neue starten
	while ucb_kinder.size() < ucb_prozesse:
		var arm := _ucb_naechster_arm()
		if arm == "":
			break
		var teile := arm.split("|")
		var a := teile[0].get_slice("+", 0)
		var figur := "1" if teile[0].ends_with("+figur") else "0"
		var samen_jetzt := ucb_samen
		ucb_samen += 1
		var datei := ucb_tmp.path_join("%d.jsonl" % samen_jetzt)
		var p := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--audio-driver", "Dummy", "-s", "werkzeuge/labor.gd", "--",
				"spiele", datei, str(samen_jetzt), "1", a, teile[3] if teile[2] == "Paul" else "%s:%s" % [teile[2], teile[3]], "figur=" + figur, "tempo=8", "runden=20", "reaktiv=" + ("1" if reaktiv else "0")]
		OS.set_environment("TD_MODELL", str(modell_quelle[teile[1]]))   # das Kind erbt die Umgebung
		var pid := OS.create_process(OS.get_executable_path(), p)
		ucb_kinder.append({"pid": pid, "datei": datei, "arm": arm, "samen": samen_jetzt})
		ucb_stat[arm]["laufend"] = int(ucb_stat[arm]["laufend"]) + 1
		ucb_vergeben += 1
	if ucb_kinder.is_empty():
		_ucb_stand()
		print("UCB: fertig.")
		return true
	return false


func _ucb_stand() -> void:
	var n := 0
	var fehlend := 0
	for arm in ucb_arme:
		n += int(ucb_stat[arm]["n"])
		fehlend += maxi(0, _soll(arm, ucb_n_min) - int(ucb_stat[arm]["n"]))
	var sek := (Time.get_ticks_msec() - ucb_t0) / 1000.0
	var je := sek / maxf(ucb_fertig_neu, 1)
	var rest := maxi(ucb_gesamt - ucb_vergeben, 0) + fehlend
	print("UCB: %d Partien (%d neu in %.0f min, %.1f s je Partie), noch etwa %d -> %.1f h" % [n, ucb_fertig_neu, sek / 60.0, je, rest, rest * je / 3600.0])
