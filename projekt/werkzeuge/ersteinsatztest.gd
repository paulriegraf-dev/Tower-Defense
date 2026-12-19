extends SceneTree
## Erst-Einsatz-Test: Hakt eine Fähigkeit beim ERSTEN Einsatz? Startet eine frische Partie mit einem Helden, wartet
## das Vorwärmen ab und löst dann jede Fähigkeit einzeln zum ersten Mal aus (jede Taste aus Werte.ANFUEHRER_EGO, bei
## Paul jede Element-Kombination), dazu Ringwechsel, Perspektivwechsel, Übersicht [I], Welle mit Treffern und Kills.
## Je Auslöser: längstes Bild in den folgenden FENSTER_SEK, neue Shader-Merkmale (fehlen im Vorwärm-Katalog), neue
## Knoten, Zuwachs an Texturspeicher. Ein Bild über GRENZE_MS ist ein Fehler. Kein Bildspeichern.
##
##   TD_OFFLINE=1 TD_KEIN_MAUSFANG=1 godot --path . -s werkzeuge/ersteinsatztest.gd -- <held> <ego|schulter> <classic|uebung|befehl24|bossarena> [protokoll]
##
## Nur mit Fenster sinnvoll (headless zeichnet nichts, also auch keine Shader-Übersetzung). Echte Hänger wie im Browser
## zeigt ein Lauf ohne Shader-Cache des Treibers (NVIDIA: __GL_SHADER_DISK_CACHE=0). Mit TD_KATALOG=1 schreibt der
## Lauf jedes neu gesehene Merkmal in assets/vorwaermen/ (ShaderHalter) – so bleibt der Katalog vollständig.
## Reihe über alle Helden: werkzeuge/ersteinsatz_reihe.ps1. Am Ende „ERSTEINSATZ OK|FEHL …“.

const GRENZE_MS := 33.0
const FENSTER_SEK := 0.6        # so lange nach einem Auslöser zählt ein Bild zu ihm
const RUHE_SEK := 2.0           # nach dem Vorwärmen und der Landung, bevor der erste Auslöser kommt

var spiel: Node
var ego: EgoModus
var held := "brakk"
var boss := ""
var sicht := "ego"
var modus := "classic"
var protokoll := ""
var _schritte: Array = []       # [Name, Callable] – Callable gibt die Wartezeit danach zurück (Sekunden)
var _i := -1
var _warte := 0.0
var _bereit_ab := -1.0
var _bereit_nach := 0.0          # Sekunden vom Start bis spielbereit (Ladebild, Vorwärmen, Landung)
var _start_ms := 0
var _letzte := 0
var _label := "Einstieg"
var _label_bis := 0.0
var _erg := {}                  # Auslöser -> {ms, fehl, shader:[], knoten, tex}
var _bekannt := {}
var _knoten := 0
var _knoten_namen: Array[String] = []
var _tex := 0.0
var _fehler := 0
var _max := 0.0
var _zeilen: Array[String] = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1: held = a[0]
	if a.size() >= 2: sicht = a[1]
	if a.size() >= 3: modus = a[2]
	if a.size() >= 4: protokoll = a[3]
	var gr := OS.get_environment("TD_FENSTER")
	DisplayServer.window_set_size(Vector2i(int(gr.split("x")[0]), int(gr.split("x")[1])) if gr.contains("x") else Vector2i(1280, 720))
	if DisplayServer.get_screen_count() > 1:
		DisplayServer.window_set_current_screen(1)   # rechter Bildschirm: Paul spielt nebenbei
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Nemesis.datei = "user://nemesis_test.json"
	BrakkTutorial.erzwingen = false
	BrakkTutorial.direkt = modus == "uebung"
	BrakkBossarena.laeuft = modus == "bossarena"
	if BossAblauf.BOSSE.has(held):   # Bossarena: statt des Helden der Boss („scharf ego bossarena“) – seine Angriffe einzeln
		boss = held
		held = "brakk"
		BossAblauf.waehle(boss)
	Werte.setze_anfuehrer(held)
	var art := "brakk"
	if modus in ["befehl24", "bossarena"]:
		Werte.setze_anfuehrer("brakk")
		held = "brakk"
		OS.set_environment("TD_KARTE_NAME", "szenario_order24")
		Werte.lade_karte("szenario_order24")
		art = "normal"
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", art)
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	node_added.connect(_neuer_knoten)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_start_ms = Time.get_ticks_msec()


func _neuer_knoten(n: Node) -> void:
	_knoten += 1
	if _knoten_namen.size() < 6:
		_knoten_namen.append("%s:%s" % [n.get_class(), n.name])


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused and not _pause_gewollt():
		var h: Variant = spiel.get("_hud")
		if h != null and h.has_method("pause_aus"):
			h.pause_aus()
		paused = false
	var jetzt := Time.get_ticks_usec()
	var ms := (jetzt - _letzte) / 1000.0 if _letzte > 0 else 0.0
	_letzte = jetzt
	var s := (Time.get_ticks_msec() - _start_ms) / 1000.0
	if s > 240.0:
		_ende("Zeit überschritten")
		return false
	if ego == null:
		ego = spiel.get("ego")
		return false
	if _bereit_ab < 0.0:
		if _wartet_noch():
			return false
		_bereit_ab = s + RUHE_SEK
		_bereit_nach = s
		_vorbereiten()
		return false
	if s < _bereit_ab:
		_bekannt_merken()
		_messen_zuruecksetzen()
		return false
	_werten(ms, s)
	if boss != "":
		ego.brakk.leben = ego.brakk.max_leben
	_halten()
	if _warte > 0.0:
		_warte -= dt
		return false
	_i += 1
	if _i >= _schritte.size():
		_ende("")
		return false
	_label = str(_schritte[_i][0])
	_label_bis = s + FENSTER_SEK
	_messen_zuruecksetzen()
	_warte = float((_schritte[_i][1] as Callable).call())
	return false


## Noch nicht bereit: Ladebild, Vorwärmen, Helden-Vorwärmen, Landung.
func _wartet_noch() -> bool:
	var grund := ""
	var vh := ego.get_node_or_null("VorwaermenHelden")
	if Ladebild._aktiv != null:
		grund = "Ladebild"
	elif ShaderHalter.laeuft():
		grund = "Vorwärmen %.0f %%" % (ShaderHalter.fortschritt() * 100.0)
	elif vh != null and not (vh.get("_aufgaben") as Array).is_empty():
		grund = "Helden-Vorwärmen"
	elif ego.brakk == null or not ego.brakk.is_inside_tree():
		grund = "kein Held"
	elif ego.landet():
		grund = "Landung"
	elif boss != "" and not BossAblauf.bereit(spiel):
		grund = "Duell"
	if ego.landet():
		var tut: Variant = spiel.get("tutorial")
		if tut is BrakkTutorial and modus != "uebung" and (tut as BrakkTutorial).braucht_maus():
			(tut as BrakkTutorial)._ablehnen()   # Frage „Tutorial?“ – nein
	if grund != "" and Engine.get_process_frames() % 300 == 0:
		print("warte: ", grund)
	return grund != ""


func _pause_gewollt() -> bool:
	return false


func _vorbereiten() -> void:
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial and modus != "uebung":
			(nd as BrakkTutorial)._ablehnen()
	var f := ego.brakk.fortschritt
	if f != null:
		f.stufe = 9
		f.alle_frei = true
	ego.brakk.max_leben = maxf(ego.brakk.max_leben, 5000.0)
	spiel.budget = 50000
	if ego.schulter != null and (ego.schulter.an != (sicht == "schulter")):
		ego.schulter.umschalten()
	ego.nick = -0.2
	_plan()


func _bekannt_merken() -> void:
	for k in ShaderHalter.schluessel():
		_bekannt[k] = true


func _messen_zuruecksetzen() -> void:
	_knoten = 0
	_knoten_namen.clear()
	_tex = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)


func _werten(ms: float, s: float) -> void:
	var neu: Array = []
	for k in ShaderHalter.schluessel():
		if not _bekannt.has(k):
			_bekannt[k] = true
			neu.append(k)
	var e: Dictionary = _erg.get(_label, {"ms": 0.0, "fehl": 0, "shader": [], "knoten": 0, "tex": 0.0, "namen": []})
	e["ms"] = maxf(float(e["ms"]), ms)
	(e["shader"] as Array).append_array(neu)
	e["knoten"] = int(e["knoten"]) + _knoten
	if (e["namen"] as Array).size() < 6:
		(e["namen"] as Array).append_array(_knoten_namen)
	var tex := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	e["tex"] = float(e["tex"]) + (tex - _tex) / 1048576.0
	_tex = tex
	_knoten = 0
	_knoten_namen.clear()
	_max = maxf(_max, ms)
	if ms > GRENZE_MS:
		e["fehl"] = int(e["fehl"]) + 1
		_fehler += 1
		var vp := root.get_viewport_rid()
		_zeilen.append("FEHL %.1f ms bei %.1f s nach „%s“ | Zeichnen CPU %.1f / GPU %.1f ms | neue Shader %d" % [ms, s, _label,
			RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp), neu.size()])
	_erg[_label] = e
	if s > _label_bis and _label != "Laufen":
		_label = "(danach)"


# ------------------------------------------------------------------ Ablauf

var _gehalten := ""
var _halten_bis := 0.0


func _halten() -> void:
	if _gehalten != "" and Time.get_ticks_msec() / 1000.0 >= _halten_bis:
		ego._aktion(_gehalten, false)
		_gehalten = ""


func _taste(t: String, halten: float = 0.15) -> Callable:
	return func() -> float:
		ego._aktion(t, true)
		_gehalten = t
		_halten_bis = Time.get_ticks_msec() / 1000.0 + halten
		return halten + 0.3


func _bestaetigen() -> float:
	# offener Zielmodus (Lichtsäule, Ringfeld, Pauls R, Teleport-Vorschau): Linksklick setzt ihn
	var zielt := bool(ego.saeule._saeule_zielt) or bool(ego.ringwerk._feld_zielt)
	if ego.kit != null and "zielt" in ego.kit and bool(ego.kit.get("zielt")):
		zielt = true
	if zielt:
		ego._aktion("links", true)
		ego._aktion("links", false)
	return 1.0


func _aufraeumen() -> float:
	if ego.saeule._saeule_zielt:
		ego.saeule._saeule_abbrechen()
	if ego.ringwerk._feld_zielt:
		ego.ringwerk._feld_abbrechen()
	if ego.kit is EgoPaul:
		(ego.kit as EgoPaul).ziel_abbrechen()
	return 0.6


func _plan() -> void:
	_schritte.clear()
	if boss != "":
		_schritte = BossAblauf.plan(spiel)
		return
	var tasten: Dictionary = Werte.ANFUEHRER_EGO[held]["tasten"]
	for t: String in Werte.EGO_TASTEN:
		var was := str(tasten.get(t, ""))
		if was == "" or (held == "paul" and was in ["elem_q", "elem_x", "elem_v", "zauber"]):
			continue
		var halten := 1.3 if t == "rechts" else (0.6 if t == "links" else 0.15)
		_schritte.append([was, _taste(t, halten)])
		_schritte.append([was + " (setzen)", _bestaetigen])
		_schritte.append([was + " (aufräumen)", _aufraeumen])
	if held == "paul":
		for k: String in PaulZauber.KOMBI:
			_schritte.append(["Zauber " + k, _paul_zauber.bind(k)])
		_schritte.append(["Kleiner Gewinn", _paul_gewinn.bind("QQX", 2)])
		_schritte.append(["Jackpot (Multicast)", _paul_gewinn.bind("QQQ", 3)])
	_schritte.append(["Ringwechsel", func() -> float:
		ego.ringwerk._ring_waehlen(1)
		return 1.0])
	_schritte.append(["Perspektive", func() -> float:
		if ego.schulter != null: ego.schulter.umschalten()
		return 1.2])
	_schritte.append(["Perspektive zurück", func() -> float:
		if ego.schulter != null: ego.schulter.umschalten()
		return 1.2])
	_schritte.append(["Übersicht [I]", func() -> float:
		_taste_druecken(KEY_I)
		return 1.0])
	_schritte.append(["Übersicht zu", func() -> float:
		_taste_druecken(KEY_I)
		return 0.8])
	if modus in ["classic", "uebung"]:
		_schritte.append(["Welle", func() -> float:
			spiel.starte_welle()
			return 2.0])
	var o24: Variant = spiel.get("order24")
	if o24 is Order24 and not BrakkBossarena.laeuft:
		_schritte.append(["Jagd (Befehl 24)", func() -> float:
			if not (o24 as Order24).jagd:
				(o24 as Order24)._jagd_eroeffnen(spiel.kommandant)
			return 3.0])
	_schritte.append(["Gefecht", _gefecht])


func _paul_zauber(kombi: String) -> float:
	var kit := ego.kit as EgoPaul
	if kit == null:
		return 0.1
	var z := kit.zauber
	z._ab = [0.0, 0.0, 0.0]
	z.slots.clear()
	for c in kombi:
		z.element(c)
	kit.r_taste()
	if kit.zielt:
		kit.zauber_setzen()
	return 2.2


## Zauber mit festgelegtem Walzen-Ausgang (Zufalls-Spielautomat): sucht einen Startwert für PaulZauber.rng, bei dem
## die drei Walzen `treffer` Treffer zeigen (3 = Jackpot mit Multicast, 2 = Kleiner Gewinn), dann normal zaubern.
func _paul_gewinn(kombi: String, treffer: int) -> float:
	var kit := ego.kit as EgoPaul
	if kit == null:
		return 0.1
	var z := kit.zauber
	var el := PaulZauber.treffer_elemente(3, kombi, kombi[0])
	var chance := z.jackpot_chance(3, kombi)
	var alt := z.rng
	for saat in 2000:
		z.rng = RandomNumberGenerator.new()
		z.rng.seed = saat
		var hits := 0
		for e: String in z.rolle_walzen(el, chance):
			if el.contains(e):
				hits += 1
		if hits == treffer:
			z.rng = RandomNumberGenerator.new()
			z.rng.seed = saat
			break
	var warte := _paul_zauber(kombi)
	if (treffer == 3 and not z.jackpot) or (treffer == 2 and not z.kleiner):
		_zeilen.append("HINWEIS: Walzen-Ausgang %d bei %s nicht erreicht" % [treffer, kombi])
	z.rng = alt
	return warte + 3.0


var _gefecht_t := 0.0


## 12 s Gefecht: Blick auf den nächsten Gegner, Dauerfeuer – erste Treffer, Kills, Gegnertypen.
func _gefecht() -> float:
	_gefecht_t = 12.0
	ego._aktion("links", true)
	_gehalten = "links"
	_halten_bis = Time.get_ticks_msec() / 1000.0 + 12.0
	_zielen.call_deferred()
	return 12.0


func _zielen() -> void:
	while _gehalten == "links" and is_instance_valid(ego):
		var g: Variant = _naechster_gegner()
		if g != null:
			var r := ego.hd.kamera.global_position.direction_to(g)
			ego.gier = atan2(-r.x, -r.z)
			ego.nick = asin(clampf(r.y, -1.0, 1.0))
		await process_frame


func _naechster_gegner() -> Variant:
	var beste: Variant = null
	var d := INF
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g):
			continue
		var p3: Vector3 = ego._zu3d(g.position, 0.0)
		var dd := ego.hd.kamera.global_position.distance_to(p3)
		if dd < d:
			d = dd
			beste = p3 + Vector3(0, 0.4, 0)
	return beste


func _taste_druecken(kc: Key) -> void:
	for gedrueckt in [true, false]:
		var e := InputEventKey.new()
		e.keycode = kc
		e.physical_keycode = kc
		e.pressed = gedrueckt
		Input.parse_input_event(e)


# ------------------------------------------------------------------ Ergebnis

func _ende(grund: String) -> void:
	var neu := 0
	for k: String in _erg:
		neu += (_erg[k]["shader"] as Array).size()
	# Gleicher Shader-Text in einem zweiten Objekt: der Browser übersetzt ihn noch einmal, auch wenn der Text-Hash
	# „bekannt“ meldet (Shader.new() statt ShaderHalter.shader()).
	var doppelt := ShaderHalter.doppelte()
	var ok := _fehler == 0 and neu == 0 and doppelt.is_empty() and grund == ""
	var kopf := "ERSTEINSATZ %s %s/%s/%s: %d Bilder über %.0f ms, längstes %.1f ms, %d Shader fehlen im Katalog, %d doppelte Shader-Objekte, gehalten %d, bereit nach %.1f s%s" % [
		"OK" if ok else "FEHL", boss if boss != "" else held, sicht, modus, _fehler, GRENZE_MS, _max, neu, doppelt.size(), ShaderHalter.anzahl(), _bereit_nach,
		(" – " + grund) if grund != "" else ""]
	var aus: Array[String] = [kopf]
	for d: String in doppelt:
		aus.append("  DOPPELT %s" % d)
	var namen := _erg.keys()
	namen.sort_custom(func(x: String, y: String) -> bool: return float(_erg[x]["ms"]) > float(_erg[y]["ms"]))
	for k: String in namen:
		var e: Dictionary = _erg[k]
		var sh: Array = e["shader"]
		if true:
			aus.append("  %-26s %6.1f ms  fehl %d  Shader neu %d  Knoten %d  Tex %+.1f MB  %s%s" % [k, float(e["ms"]), int(e["fehl"]), sh.size(),
				int(e["knoten"]), float(e["tex"]), str(sh.slice(0, 3)) if not sh.is_empty() else "", "  " + ", ".join(e["namen"]) if float(e["ms"]) > GRENZE_MS else ""])
	aus.append_array(_zeilen)
	for z in aus:
		print(z)
	if protokoll != "":
		var f := FileAccess.open(protokoll, FileAccess.READ_WRITE if FileAccess.file_exists(protokoll) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			for z in aus:
				f.store_line(z)
	quit(0 if ok else 1)
