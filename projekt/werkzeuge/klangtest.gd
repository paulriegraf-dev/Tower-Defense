extends SceneTree
## 7.12. (Block B2): neue Klänge von Sonde 7, Irrtürmer, PliPlop und Cockpit headless prüfen.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/klangtest.gd -- sonde
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/klangtest.gd -- irr
##
## Beide: alle 27 Dateien laden, jede hat einen Pegel in Ton.PEGEL, die vier Schleifen sind als Schleife importiert.
## sonde: Laser, Schweben und Laden des Sondengewehrs halten ihren Klang genau so lange wie die Aktion (Schleifen laufen
## über ihre Dateilänge hinaus weiter, Ende sofort); Fallen beendet alles; Sondengewehr-Kugel und Granaten-Leuchtspur.
## irr: Hack auf den PliPlop hält die Hack-Schleife, Hack aus → still; Ende des Modus → still.
## Am Ende „TEST KLANG OK“ oder die Fehler. Schreibt wie das Spiel in user:// – eigenes APPDATA setzen.

const NEU := ["cockpit_einstieg", "cockpit_frost_disk", "cockpit_geschuetz_schuss", "cockpit_lanze_strahl",
	"cockpit_moerser_abschuss", "cockpit_moerser_einschlag", "cockpit_turm_zerfall", "irr_fingerpistole",
	"irr_grosser_plop", "irr_hack_schleife", "irr_schnipp_plop", "irr_ueberladung", "pliplop_rollen", "pliplop_schuss",
	"pliplop_stuetzen", "sonde_granate_einschlag", "sonde_granatwerfer", "sonde_heilpuls", "sonde_laser_schleife",
	"sonde_mp_salve", "sonde_mp_schuss", "sonde_schild_auf", "sonde_schrot", "sonde_schub", "sonde_schweben_schleife",
	"sonde_sondengewehr", "sonde_teleport"]
const SCHLEIFEN := ["irr_hack_schleife", "pliplop_rollen", "sonde_laser_schleife", "sonde_schweben_schleife"]

var spiel: Node
var ego: EgoModus
var art := "sonde"
var warte := 10
var schritt := 0
var t0 := 0
var fehler: Array[String] = []
var merk := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		art = a[0]
	if Werte.toene <= 0:
		Werte.toene = 80
	_dateien()
	Werte.anfuehrer = "sonde7" if art == "sonde" else "irrtuermer"
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ms() -> int:
	return Time.get_ticks_msec() - t0


func weiter() -> void:
	schritt += 1
	t0 = Time.get_ticks_msec()


func ende() -> void:
	print("TEST KLANG OK" if fehler.is_empty() else "TEST KLANG FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _dateien() -> void:
	var fehlt: Array[String] = []
	var ohne_pegel: Array[String] = []
	for n: String in NEU:
		var s: Variant = load("res://assets/ton/%s.wav" % n)
		if not (s is AudioStreamWAV) or (s as AudioStreamWAV).get_length() <= 0.0:
			fehlt.append(n)
		if not Ton.PEGEL.has(n):
			ohne_pegel.append(n)
	pruefe(fehlt.is_empty(), "%d neue Klänge laden (fehlen: %s)" % [NEU.size(), str(fehlt)])
	pruefe(ohne_pegel.is_empty(), "jeder hat einen Pegel in Ton.PEGEL (ohne: %s)" % str(ohne_pegel))
	for n: String in NEU:
		var s: AudioStreamWAV = load("res://assets/ton/%s.wav" % n)
		if s == null:
			continue
		var soll := AudioStreamWAV.LOOP_FORWARD if n in SCHLEIFEN else AudioStreamWAV.LOOP_DISABLED
		if s.loop_mode != soll:
			pruefe(false, "%s: Schleife %d (soll %d)" % [n, s.loop_mode, soll])
	pruefe(true, "Schleifen-Import geprüft (%s)" % ", ".join(SCHLEIFEN))


## Läuft der gehaltene Klang hörbar (Spieler im Baum und spielt)?
func spielt(k: String) -> bool:
	if not Ton.haelt(k):
		return false
	var p: AudioStreamPlayer = Ton._gehalten[k]
	return p.is_inside_tree() and p.playing


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null or ego.kit == null or ego.landet():
			ego = null
			return false
		ego.brakk.fortschritt.stufe = 10
		spiel.starte_welle(true)
		t0 = Time.get_ticks_msec()
	ego.brakk.leben = ego.brakk.max_leben
	if art == "sonde":
		_sonde()
	else:
		_irr()
	return false


func _sonde() -> void:
	var kit: EgoSonde = ego.kit
	match schritt:
		0:
			ego._aktion("rechts", true)   # Laser (feuert auch ohne Ziel)
			weiter()
		1:
			if ms() < 300:
				return
			if merk == 0:
				merk = 1
				pruefe(spielt("sonde_laser_schleife"), "Laser an: Laser-Schleife spielt")
			if ms() < 2200:
				return
			pruefe(spielt("sonde_laser_schleife") and kit._laser_an, "Laser 2,2 s gehalten: Schleife läuft über die Dateilänge (1,43 s) hinaus")
			ego._aktion("rechts", false)
			weiter()
		2:
			if ms() < 20:
				return
			pruefe(not Ton.haelt("sonde_laser_schleife"), "Laser los: Schleife sofort aus")
			kit._sperre = 0.0
			kit._hitze = 0.0
			kit._schwebt_bild = Engine.get_process_frames()   # steigt (wie vor_fallen beim Halten der Leertaste)
			weiter()
		3:
			kit._schwebt_bild = Engine.get_process_frames()
			if ms() < 300:
				return
			pruefe(spielt("sonde_schweben_schleife"), "steigt/schwebt: Düsen-Schleife spielt")
			weiter()
		4:
			# nicht mehr steigen → im übernächsten Bild still
			if ms() < 60:
				return
			pruefe(not Ton.haelt("sonde_schweben_schleife"), "sinkt: Düsen-Schleife aus")
			kit._rufe("sondengewehr")
			ego._aktion("links", true)
			weiter()
		5:
			if ms() < 200:
				return
			if merk == 1:
				merk = 2
				pruefe(Ton.haelt(EgoSonde.LADE_KLANG), "Sondengewehr lädt: Ladeklang läuft")
			if kit._laden < kit._ladezeit():
				return
			if ms() < int(kit._ladezeit() * 1000.0) + 100:
				return
			pruefe(not Ton.haelt(EgoSonde.LADE_KLANG), "voll geladen: Ladeklang aus")
			merk = ego.fx._teile.size()
			ego._aktion("links", false)
			weiter()
		6:
			var kopf := ego.fx._teile.filter(func(t: Dictionary) -> bool: return str(t["art"]) == "kopf").size()
			pruefe(kit.hbild.seit_schuss() < 0.5 and kopf >= 1, "Sondengewehr-Schuss: Schussbild und Kugel (%d Köpfe)" % kopf)
			ego._aktion("links", true)
			weiter()
		7:
			if ms() < 150:
				return
			ego._aktion("links", false)   # zu früh losgelassen: Laden bricht ab
			weiter()
		8:
			if ms() < 30:
				return
			pruefe(not Ton.haelt(EgoSonde.LADE_KLANG), "Laden abgebrochen: Ladeklang sofort aus")
			kit._wegstecken()
			kit._luft_welle = -1
			kit._rufe("luftschlag")
			weiter()
		9:
			if ms() < 400:
				return
			pruefe(kit.luftschlag_an() and spielt("sonde_schweben_schleife"), "Luftschlag: steigt, Düsen-Schleife spielt")
			merk = ego.fx._teile.size()
			kit._granate()
			weiter()
		10:
			if ms() < 150:
				return
			var spur := ego.fx._teile.filter(func(t: Dictionary) -> bool: return str(t["art"]) == "strahl").size()
			pruefe(spur >= 2, "Granate fliegt mit Leuchtspur (%d Stücke)" % spur)
			kit._wegstecken()
			ego._aktion("rechts", true)
			weiter()
		11:
			if ms() < 200:
				return
			pruefe(spielt("sonde_laser_schleife"), "Laser wieder an")
			kit.gefallen()
			pruefe(not Ton.haelt("sonde_laser_schleife") and not Ton.haelt("sonde_schweben_schleife") and not Ton.haelt(EgoSonde.LADE_KLANG), "gefallen: alle gehaltenen Klänge aus")
			ego._aktion("rechts", false)
			ende()


func _irr() -> void:
	var kit: EgoIrrtuermer = ego.kit
	match schritt:
		0:
			if not kit.pp.einsatzbereit():
				return
			kit._hack = true
			kit._hack_ziel = {"art": "pliplop", "zelle": Vector2i.ZERO}
			weiter()
		1:
			if ms() < 300:
				return
			if merk == 0:
				merk = 1
				pruefe(kit._hack and spielt("irr_hack_schleife"), "Hack auf den PliPlop: Hack-Schleife spielt")
			if ms() < 2000:
				return
			pruefe(kit._hack and spielt("irr_hack_schleife"), "Hack 2 s: Schleife läuft weiter")
			kit._hack_aus()
			pruefe(not Ton.haelt("irr_hack_schleife"), "Hack aus: Schleife sofort aus")
			kit._hack = true
			kit._hack_ziel = {"art": "pliplop", "zelle": Vector2i.ZERO}
			weiter()
		2:
			if ms() < 200:
				return
			pruefe(Ton.haelt("irr_hack_schleife"), "Hack wieder an")
			kit.gefallen()
			pruefe(not Ton.haelt("irr_hack_schleife"), "gefallen: Hack-Schleife aus")
			ende()
