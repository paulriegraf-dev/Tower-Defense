extends SceneTree
## Boss-Tempo messen (nur messen, ändert nichts). Der Boss ist unverwundbar (Leben jedes Bild voll) und läuft bis zur Basis.
##   leer:  Sandbox-Karte ohne Bauten, Checkpoints aus – Tempo (Werte), gemessenes Tempo, Weglänge, Laufzeit Start → Basis.
##          Zeile „TEMPO leer <typ> tempo=… gemessen=… felder=… sek=…“.
##   <verteidigung.json>: Phantom-Angriff mit nur der Boss-Karte (wie phantom_bossprobe.gd) in Runde R – Laufzeit, Sekunden
##          unter Beschuss (ein Treffer in der letzten halben Sekunde), Schaden auf dem ganzen Weg ÷ Boss-Leben
##          („quote“ > 1: die Verteidigung hätte ihn unterwegs getötet). Zeile „TEMPO <bau> R<runde> <typ> …“.
## Sekunden sind Spielsekunden (Kampfzeit); in echter Zeit ÷ Werte.SPIELTEMPO.
## TD_BOSS_TEMPO='{"schild":0.8,…}' ersetzt die Tempo-Faktoren (× Grundtempo der Art) für Vergleichsläufe.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/elitebosstempo.gd -- leer|<datei.json> [Typen,…] [Runde]
## Eigener Benutzerordner (APPDATA) nötig.

const ALLE := ["schild", "sprenger", "sani", "sphaere", "fahne", "rauch", "belagerung", "schwarm", "hund"]
const PHANTOM_TYPEN := ["schild", "sani", "rauch", "belagerung", "hund", "schwarm", "sphaere"]
const DECKEL := 400.0   # Spielsekunden

var M: GDScript
var spiel: Node
var _treffer := {"zuletzt": -10.0, "summe": 0.0}
var _boss: Gegner = null


func _initialize() -> void:
	M = load("res://scripts/main.gd")
	_los()


func _ersatz_tempo() -> Dictionary:
	var s := OS.get_environment("TD_BOSS_TEMPO")
	if s == "":
		return {}
	var d: Variant = JSON.parse_string(s)
	return d if d is Dictionary else {}


## Tempo-Faktor ersetzen (nach mache_boss): daten["tempo"] = Grundtempo der Art × Faktor.
func _setze_tempo(b: Gegner, ersatz: Dictionary) -> void:
	if ersatz.has(b.typ):
		b.daten["tempo"] = float(Werte.gegner_daten(b.typ)["tempo"]) * float(ersatz[b.typ])


func _horch(g: Gegner, wirksam: float) -> void:
	if g == _boss and wirksam > 0.0:
		_treffer["zuletzt"] = float(spiel._kampf_sek)
		_treffer["summe"] = float(_treffer["summe"]) + wirksam


func _neu_sandbox() -> void:
	if spiel != null:
		spiel.queue_free()
		await process_frame
		await process_frame
	BrakkTutorial.erzwingen = false
	Zufall.gewuenscht = 4711
	M.set("ohne_spuren", true)
	M.naechster_start = "sandbox"
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	for i in 20:
		await process_frame


func _leer(typ: String, runde: int, ersatz: Dictionary) -> String:
	await _neu_sandbox()
	var ew: EliteWellen = spiel.elitewellen
	ew.sandbox_typ = typ
	ew.sandbox_form = 4
	spiel.phase = 0
	spiel._setze_runde(runde)
	spiel.karte.cp_aktiv = false
	for b in spiel.zonenbauten:
		if b.art == "wurf" or b.art == "schleuder":
			b._abkling = 1.0e9
	spiel.starte_welle(true)
	spiel._schlange = []
	spiel._wurf_schlange = []
	ew._boss_in = 0.0
	var k: Karte = spiel.karte
	var basis: Vector2 = k.mitte(k.basis)
	var t0 := -1.0
	var start := Vector2.ZERO
	var weg := 0.0
	var vorher := Vector2.ZERO
	var b: Gegner = null
	for i in 60 * 900:
		await process_frame
		if b == null:
			if ew.boss == null:
				continue
			b = ew.boss
			_setze_tempo(b, ersatz)
			for x in b.trupp.duplicate():
				if x != b and is_instance_valid(x):
					spiel.gegner_entfernt(x)
			b.trupp = [b]
			t0 = spiel._kampf_sek
			start = b.position
			vorher = b.position
			continue
		if not is_instance_valid(b) or ew.boss != b:
			return "TEMPO leer %s FEHLER: Boss weg" % typ
		b.leben = b.max_leben
		for g in spiel.gegner.duplicate():
			if g != b and is_instance_valid(g):
				spiel.gegner_entfernt(g)   # Gerufene/Drohnen: nur der Boss läuft
		weg += b.position.distance_to(vorher)
		vorher = b.position
		var t: float = spiel._kampf_sek - t0
		if b.position.distance_to(basis) <= Werte.ZELLE * 1.2 or t > DECKEL:
			var felder := weg / float(Werte.ZELLE)
			var zeile := "TEMPO leer %s tempo=%.2f gemessen=%.2f felder=%.1f sek=%.1f echt=%.1f%s" % [typ, float(b.daten["tempo"]), felder / maxf(t, 0.01), felder, t, t / Werte.SPIELTEMPO, " DECKEL" if t > DECKEL else ""]
			spiel.gegner_entfernt(b)
			return zeile
	return "TEMPO leer %s FEHLER: Zeit" % typ


func _neu_phantom(phantom: String, samen: int) -> void:
	if spiel != null:
		spiel.queue_free()
		await process_frame
		await process_frame
	OS.set_environment("TD_PHANTOM", phantom)
	var gross := int(Phantom.lade(phantom).get("karte", {}).get("spalten", Werte.SPALTEN)) == 28
	if Werte.karte_gross != gross:
		Werte.setze_karte(gross)
	M.naechster_start = ""
	Zufall.gewuenscht = samen
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	for i in 3:
		await process_frame


func _phantom(datei: String, runde: int, typ: String, ersatz: Dictionary) -> String:
	await _neu_phantom(datei, 1)
	var name := datei.get_file().left(8)
	if spiel.phantom_modus != "angriff":
		return "TEMPO %s R%d %s FEHLER: Phantom nicht geladen" % [name, runde, typ]
	var pp: PhantomPartie = spiel.phantom_partie
	var akt := Phantom.akt_beginn(runde)
	pp.elite = {"folge": {}, "wahl": {str(akt): typ}}
	spiel._setze_runde(runde)
	Zufall.samen = 1
	Zufall.runde(runde)
	pp.lade_stand()
	pp.plaene[runde] = [Phantom.boss_trupp(typ)]
	pp.zeige_laufband()
	spiel.schaden_horcher = _horch
	_treffer = {"zuletzt": -10.0, "summe": 0.0}
	_boss = null
	spiel.starte_welle()
	var ew: EliteWellen = spiel.elitewellen
	var k: Karte = spiel.karte
	var basis: Vector2 = k.mitte(k.basis)
	var t0 := -1.0
	var beschuss := 0.0
	var max_leben := 0.0
	var letzte := 0.0
	for i in 60 * 1800:
		await process_frame
		if _boss == null:
			if ew.boss == null:
				if spiel.phase != 1:
					return "TEMPO %s R%d %s FEHLER: kein Boss" % [name, runde, typ]
				continue
			_boss = ew.boss
			_setze_tempo(_boss, ersatz)
			t0 = spiel._kampf_sek
			letzte = t0
			max_leben = _boss.max_leben
			continue
		var jetzt: float = spiel._kampf_sek
		var t := jetzt - t0
		if not is_instance_valid(_boss) or ew.boss != _boss or _boss.position.distance_to(basis) <= Werte.ZELLE * 1.2 or t > DECKEL or spiel.phase != 1:
			return "TEMPO %s R%d %s tempo=%.2f sek=%.1f beschuss=%.1f quote=%.2f%s" % [name, runde, typ, float(_boss.daten["tempo"]) if is_instance_valid(_boss) else -1.0, t, beschuss, float(_treffer["summe"]) / maxf(max_leben, 1.0), " DECKEL" if t > DECKEL else ""]
		_boss.leben = _boss.max_leben
		if jetzt - float(_treffer["zuletzt"]) <= 0.5:
			beschuss += jetzt - letzte
		letzte = jetzt
	return "TEMPO %s R%d %s FEHLER: Zeit" % [name, runde, typ]


func _los() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("Aufruf: ... -- leer|<verteidigung.json> [Typen,…] [Runde]")
		quit(1)
		return
	var leer: bool = args[0] == "leer"
	var typen: Array = ALLE if leer else PHANTOM_TYPEN
	if args.size() > 1 and args[1] != "":
		typen = Array(args[1].split(","))
	var runde := 18
	if args.size() > 2:
		runde = int(args[2])
	var ersatz := _ersatz_tempo()
	for t: String in typen:
		if leer:
			print(await _leer(t, runde, ersatz))
		else:
			print(await _phantom(args[0], runde, t, ersatz))
	M.loesche_zwischenstand()
	print("TEMPO ENDE")
	quit(0)
