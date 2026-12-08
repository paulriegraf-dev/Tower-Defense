extends SceneTree
## 8.12.: Irrtürmer im Brakk-Mode headless prüfen – Fingerpistole als Dreischuss, Linksklick halten lädt den Fingerstrahl
## (loslassen: Schaden in der Linie), [Q] Dauerfeuer aus beiden Fingern im Wechsel.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/irrtest.gd
##
## Am Ende „TEST IRR OK“ oder die Fehler. Schreibt wie das Spiel in user:// – vorher sichern.

var spiel: Node
var ego: EgoModus
var kit: EgoIrrtuermer
var karte: Karte
var warte := 10
var schritt := 0
var t0 := 0
var fehler: Array[String] = []
var start_zelle := Vector2i.ZERO
var g: Gegner = null
var schuesse := 0
var links_schuesse := 0
var letzt := 0
var letzt_l := 0
var bilder := 0                 # Bilder im Schritt (60 je Sekunde Spielzeit)


func _initialize() -> void:
	Werte.anfuehrer = "irrtuermer"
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
	letzt = kit.hbild.schuss_ms
	letzt_l = kit.hfinger_l.schuss_ms
	schuesse = 0
	links_schuesse = 0
	bilder = 0


func ende() -> void:
	print("TEST IRR OK" if fehler.is_empty() else "TEST IRR FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _bahn() -> bool:
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 8):
			var ok := true
			for dx in 8:
				for dy in [-1, 0, 1]:
					var z := Vector2i(x + dx, y + dy)
					if not karte.ist_frei(z) or karte.ist_basis(z) or karte.checkpoints.has(z):
						ok = false
			if ok:
				start_zelle = Vector2i(x, y)
				return true
	return false


func _zaehle() -> void:
	bilder += 1
	if kit.hbild.schuss_ms != letzt:
		schuesse += 1
		letzt = kit.hbild.schuss_ms
	if kit.hfinger_l.schuss_ms != letzt_l:
		links_schuesse += 1
		letzt_l = kit.hfinger_l.schuss_ms


func _ziele() -> void:
	var von := ego.hd.kamera.global_position
	var d := ego._ziel_mitte(g) - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null or not (ego.kit is EgoIrrtuermer):
			ego = null
			return false
		kit = ego.kit
		karte = spiel.karte
		ego.brakk.fortschritt.stufe = 10
		t0 = Time.get_ticks_msec()
	ego.brakk.leben = ego.brakk.max_leben
	if g != null and is_instance_valid(g):
		_ziele()
	match schritt:
		0:
			if ego.landet():
				return false
			if not _bahn():
				pruefe(false, "keine freie Reihe")
				ende()
				return false
			spiel.starte_welle(true)
			ego.brakk.oben = false
			ego.hoehe = 0.0
			ego._setze_fuss(karte.mitte(start_zelle))
			g = Gegner.new()
			spiel.figuren.add_child(g)
			g.start(spiel, karte, "hund", 1.0, start_zelle, karte.erstes_ziel())
			spiel.gegner.append(g)
			g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0)
			g.set_process(false)
			g.set_physics_process(false)
			g.max_leben = 1e9
			g.leben = 1e9
			weiter()
			kit.aktion("prellbolzen", true)
		1:
			# Tippen: ein Dreischuss
			_zaehle()
			if ms() > 60 and kit._taste_l:
				kit.aktion("prellbolzen", false)
			if ms() >= 700:
				pruefe(schuesse == 3, "Tippen = Dreischuss (%d Schüsse in 0,7 s)" % schuesse)
				pruefe(kit._laden_s < 0.0, "Tippen lädt keinen Fingerstrahl")
				weiter()
				g.leben = 1e9
				kit.aktion("prellbolzen", true)
		2:
			# 8.12. (Paul): Linksklick halten = Salve um Salve (kein Laden mehr)
			_zaehle()
			if ms() >= 1700 and schritt == 2 and kit._taste_l:
				pruefe(schuesse >= 5, "Halten: Salve um Salve (%d Schüsse in 1,7 s)" % schuesse)
				pruefe(kit._laden_s < 0.0, "Linksklick halten lädt keinen Fingerstrahl")
				kit.aktion("prellbolzen", false)
				g.leben = 1e9
				kit.aktion("hack", true)   # kein Hack-Ziel im Blick: Rechtsklick lädt den Fingerstrahl
			if ms() >= 3100 and kit._taste_r:
				var fs: Dictionary = Werte.IRRTUERMER["fingerstrahl"]
				pruefe(not kit._hack and kit._laden_s >= float(fs["voll"]) * 0.9, "Rechtsklick ohne Hack-Ziel lädt den Fingerstrahl (%.2f s)" % kit._laden_s)
				g.leben = 1e9
				kit.aktion("hack", false)
				var schaden := 1e9 - g.leben
				pruefe(schaden >= float(fs["schaden"]) * 0.99, "Loslassen: Fingerstrahl trifft (%.0f Schaden)" % schaden)
				pruefe(kit._strahl_rest > 0.0 and kit._laden_s < 0.0, "Fingerstrahl: Abklingzeit läuft")
				weiter()
		3:
			if ms() >= 500:
				# [Q]: Überladen – Auslösung, dann Dauerfeuer aus beiden Fingern
				kit._ueberladen_rest = 0.0
				kit.aktion("ueberladen", true)
				pruefe(kit._doppel_bis > Time.get_ticks_msec(), "[Q] Überladen läuft (PliPlop da)")
				kit._strahl_rest = 0.0
				kit.aktion("prellbolzen", true)
				weiter()
		4:
			_zaehle()
			if OS.get_environment("IRR_DEBUG") != "" and bilder % 20 == 0:
				print("dbg ", bilder, " takt ", ego._takt, " df ", kit._dauerfeuer(), " aus ", kit._ausloesung(), " feuer ", ego._feuer, " frei ", ego._frei(), " lf ", kit._links_finger, " s ", schuesse)
			if ms() >= 1500:
				# Takt läuft in Echtzeit (EgoModus „echt“) – headless laufen die Bilder schneller als die Uhr
				var alle := schuesse + links_schuesse
				var soll := (ms() / 1000.0 - EgoIrrtuermer.AUSLOESE_SEK) / float(Werte.IRRTUERMER["ueberladen"]["dauerfeuer_takt"])
				pruefe(alle >= int(soll * 0.75) and kit._laden_s < 0.0, "[Q] Dauerfeuer statt Salve (%d Schüsse, soll ≈ %.0f), kein Laden" % [alle, soll])
				pruefe(links_schuesse >= int(alle * 0.3) and links_schuesse <= int(alle * 0.7) + 1, "beide Finger im Wechsel (links %d von %d)" % [links_schuesse, alle])
				kit.aktion("prellbolzen", false)
				ende()
	return false
