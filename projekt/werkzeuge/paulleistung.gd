extends SceneTree
## Leistung im Normalspiel mit Paul und zum Vergleich mit einem anderen Anführer: voll bebautes Feld, Pauls Bauten,
## Perks und viele Akten, Runde für Runde im selben Spiel (so fallen auch wachsende Listen auf).
## Je Runde eine Zeile: Bildzeit (Median, 95 %), Skriptzeit je Bild (_process aller Knoten), Zeit je Simulationsschritt,
## Spieltempo (1,00 = die Simulation kommt nach), Knoten, Listenlängen. Danach Einzelkosten der Verdächtigen.
##
##   $env:TD_OFFLINE = "1"
##   godot --path . --windowed --resolution 1920x1080 --position 1920,0 --audio-driver Dummy -s werkzeuge/paulleistung.gd -- <held> [runden=16,17,18,19,20] [sek=12] [tempo=1] [akten=10] [aus=1|bau]
## aus=1: am Ende der letzten Welle (aus=bau: in der Bauphase) die Verdächtigen nacheinander abschalten (je 2,5 s) und die Bildzeit vergleichen.
## Wie aus dem Editor (F5): dazu --remote-debug tcp://127.0.0.1:<port> mit einem offenen Debugger-Port.

class Uhr extends Node:
	## Erster bzw. letzter Knoten je Bild und je Simulationsschritt: misst die Skripte dazwischen.
	var von: Uhr = null
	var t_bild := 0
	var t_schritt := 0
	var bild := PackedFloat64Array()
	var schritt := PackedFloat64Array()
	func _process(_d: float) -> void:
		t_bild = Time.get_ticks_usec()
		if von != null:
			bild.append((t_bild - von.t_bild) / 1000.0)
	func _physics_process(_d: float) -> void:
		t_schritt = Time.get_ticks_usec()
		if von != null:
			schritt.append((t_schritt - von.t_schritt) / 1000.0)

const AKTEN := ["mauerbau", "fundament", "turmfieber", "neuordnung", "aufruestung", "turmpark", "panzertausch", "unterschrift",
	"frontabschnitt", "truppendienst", "stellungsnetz", "schraeglage", "hochhaus", "grossbaustelle", "kopfjagd", "stellungswechsel"]
const PERKS := {"trinkgeld": 3, "kettenwette": 2, "provision": 1, "goldkugeln": 2, "grossbaustelle": 1, "dividende": 1}

var held := "paul"
var runden: Array = [16, 17, 18, 19, 20]
var sek := 12.0
var tempo := 1.0
var akten := 10
var aus := false
var aus_bau := false
var aus_nr := -1
var s: Node
var vorn: Uhr
var hinten: Uhr
var zeiten := PackedFloat64Array()
var letzte := 0
var nr := -1
var phase := "start"
var rest := 2.0
var kampf0 := 0.0
var echt0 := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var w := a.get_slice("=", 1)
		if a.begins_with("runden="):
			runden = Array(w.split(",")).map(func(x: String) -> int: return int(x))
		elif a.begins_with("sek="):
			sek = float(w)
		elif a.begins_with("tempo="):
			tempo = float(w)
		elif a.begins_with("akten="):
			akten = int(w)
		elif a.begins_with("aus="):
			aus = w != "0"
			aus_bau = w == "bau"
		else:
			held = a
	Nemesis.datei = "user://nemesis_test.json"
	BrakkTutorial.erzwingen = false
	BrakkTutorial.ohne_neustart = true
	OS.low_processor_usage_mode_sleep_usec = 0
	Werte.vollbild = false
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	if not Profil.hat_code("allesfrei"):
		Profil.loese_code("allesfrei")
	seed(7)
	Zufall.gewuenscht = 4242
	OS.set_environment("TD_KARTE_NAME", "paulland")
	OS.set_environment("TD_GRAFIK", "hd")
	Werte.setze_grafik("hd")
	Werte.lade_karte("paulland")
	Werte.setze_anfuehrer(held)
	Werte.herausforderung = ""
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	current_scene = s
	s.protokoll_an = false
	vorn = Uhr.new()
	vorn.process_priority = -100000
	vorn.process_physics_priority = -100000
	hinten = Uhr.new()
	hinten.process_priority = 100000
	hinten.process_physics_priority = 100000
	hinten.von = vorn
	root.add_child(vorn)
	root.add_child(hinten)


## Schlangenweg aus Erdwällen mit Türmen, Stellungen und Panzern, dahinter Fabriken (wie leistungslauf.gd).
func _baue() -> void:
	s.budget = 900000
	s.welle = 15
	var k: Karte = s.karte
	var n := 0
	for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 6, 3):
		for y in range(1, Werte.ZEILEN - 1):
			var z := Vector2i(x, y)
			if (n % 2 == 0 and y >= Werte.ZEILEN - 3) or (n % 2 == 1 and y <= 2) or s.bau_hindernis(z, Karte.WALL) != "":
				continue
			s.baue(z, Karte.WALL, true)
			match y % 4:
				0: s.baue(z, Karte.TURM, true)
				1: s.baue(z, Karte.PANZER, true)
				2: s.baue(z, Karte.STELLUNG, true)
		n += 1
	var typen := ["technogunner", "scharfschuetze", "plasmawerfer"]
	var f := 0
	for x in range(Werte.SPALTEN - 5, Werte.SPALTEN - 1):
		for y in range(2, Werte.ZEILEN - 1, 2):
			var z := Vector2i(x, y)
			if f < 10 and s.bau_hindernis(z, Karte.FABRIK) == "":
				s.baue(z, Karte.FABRIK, true)
				if s.fabriken.has(z):
					s.stelle_um(z, typen[f % 3])
					f += 1
	print("BEBAUUNG: %d Felder, %d Fabriken, %d Ausbauten" % [k.feld.size(), s.fabriken.size(), k.ausbau.size()])


func _pauls_bauten() -> void:
	var p: PaulModus = s.paul
	p.perks = PERKS.duplicate()
	for art: String in Werte.PAUL_LADEN:
		if p.bauten.values().has(art):
			continue
		for z: Vector2i in s.karte.pfad + s.karte.feld.keys():
			var gebaut := false
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.ZERO]:
				if z.x > Werte.ZONE_SPALTEN + 2 and p.bau_grund(z + d, art) == "":
					p.bau_fertig(z + d, art)
					gebaut = p.bauten.has(z + d)
					break
			if gebaut:
				break
		p.bau_stufen[art] = 2
	p._bilder_neu()
	print("PAULS BAUTEN: %s" % [p.bauten])


func _akten_legen() -> void:
	var a := Auftraege.paket(s)
	var liste: Array = []
	for i in akten:
		liste.append(Auftraege.lauf_neu(s, Auftraege.eintrag(AKTEN[i % AKTEN.size()])))
	a["liste"] = liste
	a["kette"] = true
	s.auftrag = a
	s.paul.risiko_offen = [{"name": "Probe", "lohn": 10, "sach": {}, "risiko": "staerke"}, {"name": "Probe", "lohn": 10, "sach": {}, "risiko": "boss"}]


func _messen(los: bool) -> void:
	if los:
		zeiten.clear()
		hinten.bild.clear()
		hinten.schritt.clear()
		kampf0 = float(s._kampf_sek)
		echt0 = Time.get_ticks_usec()
		return
	var kampf := float(s._kampf_sek) - kampf0
	var echt := (Time.get_ticks_usec() - echt0) / 1000000.0
	zeiten.sort()
	hinten.bild.sort()
	hinten.schritt.sort()
	var m := func(a: PackedFloat64Array, q: float) -> float: return a[int((a.size() - 1) * q)] if not a.is_empty() else 0.0
	var listen := ""
	if s.paul != null:
		var p: PaulModus = s.paul
		listen = "Münzen %d Flug %d Siegel %d Zahlen %d Teilchen %d gepf. %d maut %d" % [p.muenzen.size(), p.feld_bild._flug.size(),
			p.feld_bild._siegel.size(), p.feld_bild._zahlen.size(), p.tafel._teilchen.size(), p._gepfaendet.size(), p._maut.size()]
	print("MESS | %s | R%d %s | %.2f | %.2f | %.2f | %.2f | %.2f | %.2f | %s | %d | %d | %s" % [held, runden[nr], phase, m.call(zeiten, 0.5), m.call(zeiten, 0.95),
		m.call(hinten.bild, 0.5), m.call(hinten.bild, 0.95), m.call(hinten.schritt, 0.5), m.call(hinten.schritt, 0.95),
		"%.2f" % (kampf / (echt * Werte.SPIELTEMPO * tempo)) if phase == "welle" else "-", s.gegner.size(),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), listen])


func _kosten(name_: String, was: Callable) -> void:
	var t := Time.get_ticks_usec()
	for i in 20:
		was.call()
	print("KOSTEN | %s | %.3f ms" % [name_, (Time.get_ticks_usec() - t) / 20000.0])


func _einzeln() -> void:
	_kosten("hud.aktualisiere", func() -> void: s._hud.aktualisiere(0.0))
	if s.paul == null:
		return
	var p: PaulModus = s.paul
	_kosten("Auftraege.zeilen (je Bild im HUD)", func() -> void: Auftraege.zeilen(s, s.auftrag))
	_kosten("Auftraege.bestand", func() -> void: Auftraege.bestand(s))
	_kosten("Auftraege.pruefe sofort (4× je Sekunde)", func() -> void: Auftraege.pruefe(s, s.auftrag, "sofort"))
	_kosten("paul._physics_process", func() -> void: p._physics_process(0.0))
	_kosten("paul._bauten_pruefen", func() -> void: p._bauten_pruefen())
	_kosten("paul_bauten._process", func() -> void: p.feld_bild._process(0.0))
	_kosten("paul_tafel._process", func() -> void: p.tafel._process(0.0))
	if p.leiste != null:
		_kosten("paul_leiste._process", func() -> void: p.leiste._process(0.0))


func _process(_d: float) -> bool:
	Engine.max_fps = 0
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if paused:
		s._hud.pause_aus()
		paused = false
	var jetzt := Time.get_ticks_usec()
	var ms := (jetzt - letzte) / 1000.0 if letzte > 0 else 0.0
	letzte = jetzt
	zeiten.append(ms)
	s.leben = 999
	if s.kommandant != null:
		s.kommandant.leben = s.kommandant.max_leben
	Engine.time_scale = Werte.SPIELTEMPO * tempo
	rest -= ms / 1000.0
	if rest > 0.0:
		return false
	match phase:
		"start":
			_baue()
			print("MESS | Held | Runde | Bild Median | Bild 95 % | Skripte je Bild | 95 % | Simulationsschritt | 95 % | Spieltempo | Gegner | Knoten | Listen")
			_naechste()
		"aufbau":
			phase = "bau"
			_messen(true)
			rest = 4.0
		"bau":
			_messen(false)
			if aus_bau and s.paul != null:
				phase = "aus"
				return false
			s.starte_welle(true)
			phase = "anlauf"
			rest = 6.0 / tempo
		"anlauf":
			phase = "welle"
			_messen(true)
			rest = sek
		"welle":
			_messen(false)
			if OS.get_environment("TD_BILD") != "":
				root.get_texture().get_image().save_png(OS.get_environment("TD_BILD"))
			if nr == 0 or nr == runden.size() - 1:
				_einzeln()
			if nr == runden.size() - 1 and aus and s.paul != null:
				phase = "aus"
				rest = 0.0
				return false
			if nr == runden.size() - 1:
				print("PAULLEISTUNG FERTIG")
				quit()
				return false
			phase = "ende"
			rest = 0.1
		"aus":
			zeiten.sort()
			if aus_nr >= 0:
				print("OHNE | %s | Bild Median %.2f" % [_abschalten(aus_nr, false), zeiten[zeiten.size() / 2]])
			aus_nr += 1
			if _abschalten(aus_nr, true) == "":
				print("PAULLEISTUNG FERTIG")
				quit()
			zeiten.clear()
			rest = 2.5
		"ende":   # Welle abräumen, bis die nächste Bauphase da ist
			(s.get("_schlange") as Array).clear()
			for g: Variant in s.gegner.duplicate():
				s.gegner_entfernt(g)
			rest = 0.1
			if int(s.phase) == 0:
				rest = 0.0
				_naechste()
	return false


## Verdächtigen Nr. `i` abschalten (bleibt aus); "" = keiner mehr.
func _abschalten(i: int, tun: bool) -> String:
	var p: PaulModus = s.paul
	var weg := func(c: CanvasItem) -> void:
		for v: Dictionary in c.draw.get_connections():
			c.draw.disconnect(v["callable"])
	match i:
		0:
			return "nichts abgeschaltet"
		1:
			if tun:
				weg.call(p.feld_bild._unten)
			return "Bauten unten (Kreise, Zonen)"
		2:
			if tun:
				weg.call(p.feld_bild._oben)
			return "Bauten oben (Münzen, Siegel)"
		3:
			if tun:
				weg.call(p.tafel._flaeche)
			return "Tafel zeichnen"
		4:
			if tun:
				s._hud._auftraege.malen = func(_ci: Control) -> void: pass
			return "Auftragsliste zeichnen"
		5:
			if tun:
				s.auftrag = {}
			return "Aufträge ganz weg"
		6:
			if tun:
				p.set_process(false)
				p.set_physics_process(false)
				p.feld_bild.set_process(false)
				p.tafel.set_process(false)
			return "Paul-Teile ganz still"
		7:
			if tun:
				for z: Vector2i in p._bilder:
					(p._bilder[z] as Node2D).visible = false
			return "Bilder der Bauten unsichtbar"
		8:
			if tun:
				s.paul.leiste.set_process(false)
				s.paul.leiste.visible = false
			return "Kärtchenleiste weg"
	return ""


func _naechste() -> void:
	nr += 1
	s.budget = 900000
	s.welle = int(runden[nr]) - 1
	s._naechste_bauphase()
	if s.paul != null:
		if nr == 0:
			_pauls_bauten()
		s.paul.tafel.nachlauf._ende()
		s.paul.tafel.zu()
		s.paul.angebot = []
		s.paul.perk_offen = 0
		s.paul.perk_angebot = []
		s.paul.marken = 0
		_akten_legen()
	phase = "aufbau"
	rest = 1.5
