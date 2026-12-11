extends SceneTree
## Boss-Probe der Phantom-Eliten (nur messen): jeder Boss allein (nur seine Karte im Plan) in Runde 14 und 18 gegen
## Verteidigungs-Phantome, mehrere Samen. Je Lauf eine Zeile „PROBE …“: fällt er, nach wie vielen Sekunden (ab Auftritt),
## wie weit kam er (Anteil des Hauptwegs), wie viele Leben nahm die Runde.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/phantom_bossprobe.gd -- <verteidigung.json> [Samen,…] [Typen,…] [Runden,…]
## Eigener Benutzerordner (APPDATA) nötig.

const TYPEN := ["schild", "sani", "rauch", "belagerung", "hund", "schwarm", "sphaere"]

var M: GDScript
var spiel: Node


func _initialize() -> void:
	M = load("res://scripts/main.gd")
	_los()


func _neu(phantom: String, samen: int) -> void:
	if spiel != null:
		spiel.queue_free()
		await process_frame
		await process_frame
	OS.set_environment("TD_PHANTOM", phantom)
	var gross := int(Phantom.lade(phantom).get("karte", {}).get("spalten", Werte.SPALTEN)) == 28
	if Werte.karte_gross != gross:
		Werte.setze_karte(gross)   # Kartengröße des Phantoms (wie beim Start aus dem Menü)
	M.naechster_start = ""
	Zufall.gewuenscht = samen
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	for i in 3:
		await process_frame


## Anteil des Hauptwegs (0 = Start, 1 = Basis), den der Gegner erreicht hat.
func _weg_anteil(g: Gegner) -> float:
	var pfad: Array = spiel.karte.pfad
	if pfad.size() < 2:
		return 0.0
	var z: Vector2i = spiel.karte.zelle_bei(g.position)
	var best := 0
	var nah := INF
	for i in pfad.size():
		var d := Vector2(pfad[i] - z).length_squared()
		if d < nah:
			nah = d
			best = i
	return float(best) / float(pfad.size() - 1)


func _lauf(datei: String, runde: int, typ: String, samen: int) -> String:
	await _neu(datei, samen)
	if spiel.phantom_modus != "angriff":
		return "PROBE %s R%d %s s%d FEHLER: Phantom nicht geladen" % [datei.get_file().left(8), runde, typ, samen]
	var pp: PhantomPartie = spiel.phantom_partie
	var akt := Phantom.akt_beginn(runde)
	pp.elite = {"folge": {}, "wahl": {str(akt): typ}}
	spiel._setze_runde(runde)
	Zufall.samen = samen
	Zufall.runde(runde)
	pp.lade_stand()
	pp.plaene[runde] = [Phantom.boss_trupp(typ)]
	pp.zeige_laufband()
	var leben0: int = spiel.leben
	spiel.starte_welle()
	var ew: EliteWellen = spiel.elitewellen
	var boss: Gegner = null
	var auftritt := -1.0
	var zuletzt := -1.0          # letzte Kampfsekunde, in der er noch lebte
	var anteil := 0.0
	var weg := false             # tot oder durch
	var da := false              # Boss erschienen (eine freigegebene Variable gilt als null)
	var weg_t := 0.0
	for i in 60 * 600:
		await process_frame
		if not da and ew.boss != null:
			da = true
			boss = ew.boss
			auftritt = spiel._kampf_sek
		if da and not weg:
			if is_instance_valid(boss) and not boss.is_queued_for_deletion() and ew.boss == boss:
				zuletzt = spiel._kampf_sek
				anteil = maxf(anteil, _weg_anteil(boss))
			else:
				weg = true
				weg_t = spiel._kampf_sek
		if i % 600 == 0 and OS.get_environment("TD_PROBE_LOG") != "":
			print("  t=%.1f phase=%d boss=%s leben=%d gegner=%d" % [spiel._kampf_sek, spiel.phase, str(ew.boss), spiel.leben, spiel.gegner.size()])
		if spiel.phase != 1 or (weg and spiel._kampf_sek - weg_t > 3.0):   # der Boss ist erledigt: Rest der Runde zählt nicht
			break
	var faellt: bool = ew._special_aus   # boss_gefallen: nur, wenn er besiegt wurde (durch: gegner_am_ziel)
	var genommen: int = leben0 - spiel.leben
	if not pp.angriff_log.is_empty() and int(pp.angriff_log.back()["runde"]) == runde:
		genommen = int(pp.angriff_log.back()["leben_genommen"])
	if not da:
		return "PROBE %s R%d %s s%d FEHLER: kein Boss" % [datei.get_file().left(8), runde, typ, samen]
	return "PROBE %s R%d %s s%d faellt=%s sek=%.1f weg=%.2f leben=%d" % [datei.get_file().left(8), runde, typ, samen, "ja" if faellt else "nein", zuletzt - auftritt, anteil if faellt else 1.0, genommen]


func _los() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("Aufruf: ... -- <verteidigung.json> [Samen,…] [Typen,…] [Runden,…]")
		quit(1)
		return
	var samen: Array = [1, 2, 3]
	if args.size() > 1:
		samen = Array(args[1].split(",")).map(func(s: String) -> int: return int(s))
	var typen: Array = TYPEN
	if args.size() > 2:
		typen = Array(args[2].split(","))
	var runden: Array = [14, 18]
	if args.size() > 3:
		runden = Array(args[3].split(",")).map(func(s: String) -> int: return int(s))
	for r: int in runden:
		for t: String in typen:
			for s: int in samen:
				print(await _lauf(args[0], r, t, s))
	M.loesche_zwischenstand()
	print("PROBE ENDE")
	quit(0)
