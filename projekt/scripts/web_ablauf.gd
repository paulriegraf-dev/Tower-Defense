class_name WebAblauf
extends Node
## Erst-Einsatz im Browser: löst nach dem Ladebild jede Aktion des Helden einmal aus, jede zum ersten Mal, und meldet
## Anfang und Ende jedes Schritts an die Seite (window.tdAblauf, Liste von {n, art, t, nachweis}). Gemessen wird
## draußen (werkzeuge/web_ersteinsatz.mjs: längstes Bild, linkProgram-Aufrufe je Schritt).
## Start: Seite mit ?mess=<brakktut|brakk|befehl24|bossarena>&held=<held, in der Bossarena der Boss>&ablauf[=schulter]. Nur zum Messen, nie im Spiel.
## Q, E und Brücke stehen vor einer Wand, geschossen wird auf Boden, Wand und Gegner, Doppelsprung vom Boden und vom Wall.
## Nachweis je Schritt: neue 3D-Knoten in dieser Zeit (0 = es ist nichts zu sehen gewesen) und die größte Höhe.

const RUHE_SEK := 2.0
const NACH_SEK := 0.8          # nach jedem Schritt: Aufräumen, dann Ruhe bis zum nächsten

var spiel: Node
var ego: EgoModus
var sicht := "ego"
var _schritte: Array = []      # [Name, Callable -> Sekunden]
var _i := -1
var _warte := 0.0
var _bereit_ab := -1.0
var _gehalten := ""
var _halten_bis := 0.0
var _p0 := Vector2.ZERO
var _v := Vector2.RIGHT
var _waende: Array[Vector2i] = []
var _weg: Array = []
var _knoten := 0
var _hoehe_max := 0.0
var _im_schritt := false
var _bekannt := {}             # Material-Schlüssel (ShaderHalter) vor dem ersten Schritt


static func pruefe(baum: SceneTree, spiel_knoten: Node) -> void:
	var a := WebMess.parameter("ablauf")
	if a == "":
		return
	if WebMess.parameter() == "normal":
		baum.root.add_child.call_deferred(WebAblaufHelden.new())
		return
	var n := WebAblauf.new()
	n.spiel = spiel_knoten
	n.sicht = "schulter" if a == "schulter" else "ego"
	baum.root.add_child.call_deferred(n)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(func(k: Node) -> void:
		if _im_schritt and k is GeometryInstance3D:
			_knoten += 1)
	WebMess.ohne_fang = true
	_melde({"n": "start", "art": "start"})


func _melde(d: Dictionary) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(window.tdAblauf=window.tdAblauf||[]).push(Object.assign(%s,{t:performance.now()}))" % JSON.stringify(d), true)
	else:
		print("ABLAUF ", JSON.stringify(d))


func _process(dt: float) -> void:
	if not is_instance_valid(spiel):
		spiel = get_tree().current_scene
		return
	var tut: Variant = spiel.get("tutorial")
	if _bereit_ab < 0.0 and tut is BrakkTutorial and not BrakkTutorial.direkt and (tut as BrakkTutorial).braucht_maus():
		(tut as BrakkTutorial)._ablehnen()   # Frage „Tutorial?“ – nein (sonst wartet der Einstieg darauf)
	if ego == null or not is_instance_valid(ego):
		ego = spiel.get("ego") as EgoModus
		return
	get_tree().paused = false
	if ego.brakk != null:
		ego.brakk.max_leben = maxf(ego.brakk.max_leben, 5000.0)   # Befehl 24: die Gunner schießen schon bei der Landung
		ego.brakk.leben = ego.brakk.max_leben
		ego.brakk.unverwundbar = 9999.0
	var h: Variant = spiel.get("_hud")
	if h != null and h.has_method("pause_aus") and h.pausiert():
		h.pause_aus()
	var s := Time.get_ticks_msec() / 1000.0
	if _bereit_ab < 0.0:
		_phasen()
		if BrakkBossarena.laeuft and not _ladebild() and EinstiegBereit.bereit() and not ego.landet():
			_boss_auftritt()
		if _ladebild() or not EinstiegBereit.bereit() or ego.landet() or ego.brakk == null or (BrakkBossarena.laeuft and not BossAblauf.bereit(spiel)):
			return
		if _intro(dt):
			return
		_vorbereiten()
		_bereit_ab = s + RUHE_SEK
		return
	if s < _bereit_ab:
		return
	if _im_schritt:
		_hoehe_max = maxf(_hoehe_max, ego.hoehe)
	if _gehalten != "" and s >= _halten_bis:
		ego._aktion(_gehalten, false)
		_gehalten = ""
	if _warte > 0.0:
		_warte -= dt
		return
	if _im_schritt:
		_im_schritt = false
		var neu: Array = []
		for k: String in ShaderHalter.schluessel():
			if not _bekannt.has(k):
				_bekannt[k] = true
				neu.append(k.substr(0, 160))
		_melde({"n": str(_schritte[_i][0]), "art": "ende", "nachweis": {"knoten": _knoten, "hoehe": snappedf(_hoehe_max, 0.01)}, "neu": neu})
		if not BrakkBossarena.laeuft:
			_aufraeumen()
		_warte = NACH_SEK
		return
	_i += 1
	if _i >= _schritte.size():
		_melde({"n": "fertig", "art": "fertig", "sparen": HdAnsicht.sparen})
		set_process(false)
		return
	var schritt: Array = _schritte[_i]
	if schritt.size() > 2:
		(schritt[2] as Callable).call()   # Aufbau (Wand, Gegner) – vor dem Messfenster
		_schritte[_i] = [schritt[0], schritt[1]]
		_warte = 0.6
		_i -= 1
		return
	if _bekannt.is_empty():
		for k: String in ShaderHalter.schluessel():
			_bekannt[k] = true
	_knoten = 0
	_hoehe_max = 0.0
	_im_schritt = true
	_melde({"n": str(schritt[0]), "art": "anfang"})
	_warte = float((schritt[1] as Callable).call())


## Einstieg in Abschnitten (für die Messung): Ego da, vorbereitet (EinstiegBereit), Ladebild weg, Landung vorbei.
var _gemeldet := {}

func _phasen() -> void:
	var stand := {"ego da": true, "vorbereitet": EinstiegBereit.bereit(), "ladebild weg": not _ladebild(),
		"landung vorbei": not ego.landet()}
	for k: String in stand:
		if bool(stand[k]) and not _gemeldet.has(k):
			_gemeldet[k] = true
			_melde({"n": k, "art": "phase"})


## Bossarena: Kuppel und Auftritts-Szene laufen von selbst, je Abschnitt ein Messschritt.
var _auftritt_teil := ""

func _boss_auftritt() -> void:
	var teil := BossAblauf.auftritt_teil(spiel)
	if teil == _auftritt_teil:
		return
	if _auftritt_teil != "":
		_melde({"n": _auftritt_teil, "art": "ende", "nachweis": {"knoten": 1, "hoehe": 0.0}, "neu": []})
	_auftritt_teil = teil
	if teil != "":
		_melde({"n": teil, "art": "anfang"})


## Befehl 24: den Auftakt durchblättern, je Abschnitt ein Messschritt; true, solange er läuft.
var _intro_teil := ""
var _intro_in := 1.5

func _intro(dt: float) -> bool:
	var o: Order24 = spiel.get("order24")
	var laeuft := o != null and o.auftakt.laeuft()
	var teil := ""
	if laeuft:
		teil = "Intro " + ("Einsturz" if o.auftakt._bild == "einsturz" else o.auftakt.zustand)   # sprache: fest
	if teil != _intro_teil:
		if _intro_teil != "":
			_melde({"n": _intro_teil, "art": "ende", "nachweis": {"knoten": 1, "hoehe": 0.0}, "neu": []})
		_intro_teil = teil
		if teil != "":
			_melde({"n": teil, "art": "anfang"})
		_intro_in = 6.0 if teil == "Intro Einsturz" else 1.5   # sprache: fest
	_intro_in -= dt
	if laeuft and o.auftakt.zustand == "gespraech" and o.verrat != null and _intro_in <= 0.0:
		_intro_in = 0.8
		o.verrat.weiter()
	return laeuft


func _ladebild() -> bool:
	# sichtbar? (Befehl 24 lässt das Ladebild-Objekt stehen, ausgeblendet)
	var l := Ladebild._aktiv
	return l != null and is_instance_valid(l) and l._phase < 3 and l._flaeche.is_visible_in_tree() and l._flaeche.modulate.a > 0.01


func _vorbereiten() -> void:
	for nd: Node in get_tree().root.find_children("*", "BrakkTutorial", true, false):
		if (nd as BrakkTutorial).braucht_maus():
			(nd as BrakkTutorial)._ablehnen()
	var f := ego.brakk.fortschritt
	if f != null:
		f.stufe = 10
		f.alle_frei = true
	ego.brakk.max_leben = maxf(ego.brakk.max_leben, 5000.0)
	ego.brakk.leben = ego.brakk.max_leben
	spiel.set("budget", 50000)
	if ego.schulter != null and ego.schulter.an != (sicht == "schulter"):
		ego.schulter.umschalten()
	if not BrakkBossarena.laeuft:
		_platz(spiel.karte.zelle_bei(ego._fuss2d()))
		_aufraeumen()
	_plan()
	var liste: Variant = JSON.parse_string(FileAccess.get_file_as_string(ShaderHalter.LISTE))
	var fehlen: Array = []   # gehaltene Merkmale ohne Katalog-Eintrag (beim Sammeln übersehen)
	for k: String in ShaderHalter.schluessel():
		var datei := "m_%s.tres" % str(k.hash()).replace("-", "n")
		if liste is Dictionary and not (liste as Dictionary).has(datei) and not (liste as Dictionary).has(k):
			fehlen.append(k.substr(0, 120))
	_melde({"n": "bereit", "art": "bereit", "held": ego.anfuehrer(), "sicht": sicht, "fehlen": fehlen, "gewaermt": ShaderHalter._gewaermt.keys(), "jetzt": ShaderHalter._umgebung(ego.hd.kamera),
		"kamera": str(get_viewport().get_camera_3d().get_path()) if get_viewport().get_camera_3d() != null else "-"})


# ------------------------------------------------------------------ Plan

func _plan() -> void:
	if BrakkBossarena.laeuft:
		_schritte = BossAblauf.plan(spiel)
		return
	var held := ego.anfuehrer()
	var tasten: Dictionary = Werte.ANFUEHRER_EGO[held]["tasten"]
	_schritte.append(["Sprung", _taste("leertaste", 0.15, 1.0)])
	_schritte.append(["Doppelsprung (Boden)", _doppelsprung])
	for t: String in ["Q", "E"]:
		_schritte.append(["%s %s (Wand)" % [t, tasten[t]], _taste(t, 0.15, 1.6), _wand_vorn.bind(4.0)])
	if str(tasten["E"]) == "treppe":
		_schritte.append(["E Brücke", _taste("E", 0.15, 1.8), _auf_wall])
	_schritte.append(["Doppelsprung (Wall)", _doppelsprung, _auf_wall])
	for t: String in ["X", "V", "C", "R"]:
		_schritte.append(["%s %s" % [t, tasten[t]], _taste_setzen.bind(t)])
	_schritte.append(["%s Boden" % tasten["links"], _taste("links", 0.6, 1.0), func() -> void: ego.nick = -0.6])
	_schritte.append(["%s Wand" % tasten["links"], _taste("links", 0.6, 1.0), _wand_vorn.bind(3.0, 0.4)])
	_schritte.append(["%s Gegner" % tasten["links"], _taste("links", 0.8, 1.2), _gegner_vorn])
	_schritte.append(["%s (halten)" % tasten["rechts"], _taste("rechts", 1.3, 1.8)])
	_schritte.append(["Shift %s" % tasten["shift"], _taste("shift", 0.15, 1.2)])
	if held == "paul":
		for k: String in PaulZauber.KOMBI:
			_schritte.append(["Zauber " + k, _paul_zauber.bind(k)])
	if spiel.get("order24") != null:
		_schritte.append(["Funk", func() -> float:
			spiel.order24.funkwerk._takt = 4.0   # so lange bricht ihn kein Kontakt ab
			spiel.order24.funkwerk._zeige("leerlauf", BefehlFunkzeilen.ANLAESSE["leerlauf"][5][1])   # sprache: fest
			return 3.0])
		_schritte.append(["Geschütze landen", _geschuetz.bind("landen")])
		_schritte.append(["Geschütz Hinweis", _geschuetz.bind("hin")])
		_schritte.append(["Geschütz bemannen", _geschuetz.bind("rein")])
		_schritte.append(["Geschütz Dauerfeuer", _geschuetz.bind("feuer")])
		_schritte.append(["Geschütz Schildtreffer", _geschuetz.bind("treffer")])
		_schritte.append(["Geschütz überhitzt", _geschuetz.bind("heiss")])
		_schritte.append(["Geschütz Ausfall", _geschuetz.bind("aus")])
		_schritte.append(["Geschütz unbemannt", _geschuetz.bind("selbst")])
		_schritte.append(["Schildträger", _schild_auf])
		_schritte.append(["Schild bricht", _schild_bricht])
		_schritte.append(["Zündring", _zuendring])
		_schritte.append(["Lager explodiert", _lager_explodiert])
		_schritte.append(["Jagdwelle kommt", _welle])
		_schritte.append(["Jagdwelle bis zum Deckel", _welle])
		_schritte.append(["Spitzenlast", func() -> float: return 6.0])


# ------------------------------------------------------------------ Befehl 24: Speerspitze, Sabotage, Spitzenlast

var _traeger: Einheit
var _lager := Karte.KEINE

## Myriaden-Geschütz (sonst erst als Überläufer): landen, bemannen, feuern, Treffer, Überhitzen, Ausfall. Je Schritt ein Bild.
var _gesch: Dictionary = {}

func _geschuetz(was: String) -> float:
	var w: BefehlGeschuetze = (spiel.order24 as Order24).geschuetze
	if was != "landen" and (w.liste.is_empty() or _gesch.is_empty()):
		return 0.1
	if was in ["landen", "hin", "selbst"] and not _gesch.is_empty():
		_hinter_geschuetz()
	match was:
		"landen":
			w.fabrik_gebaut()
			if w.liste.is_empty():
				return 0.1
			_gesch = w.liste[0]
			_hinter_geschuetz(3.5)
			get_tree().process_frame.connect(_geschuetz_takt)   # die Regeln laufen sonst nur als Überläufer
			return 3.0
		"rein":
			_hinter_geschuetz()
			w.einsteigen(0)
			return 1.2
		"feuer", "treffer", "heiss":
			if not w.bemannt():
				w.einsteigen(0)
			ego.gier = BefehlGeschuetze._gier(float(_gesch["basis"]))
			ego.nick = -0.05
			if was == "feuer":
				_traeger = (spiel.order24 as Order24)._neue_truppe("technogunner", _gesch["zelle"], 2)
				_traeger.halt = true
				_traeger.max_leben = 99999.0
				_traeger.leben = 99999.0
				_traeger.position = _gesch["ort"] + Vector2.from_angle(float(_gesch["basis"]) + 0.12) * 4.0 * Werte.ZELLE
			elif was == "treffer":
				for i in 12:
					get_tree().create_timer(0.1 + i * 0.16, true, false, true).timeout.connect(func() -> void:
						w.treffer(30.0, "technogunner", _gesch["ort"] + Vector2.from_angle(float(_gesch["basis"]) + 0.35 * sin(i)) * 5.0 * Werte.ZELLE, false))
			else:
				w.hitze = maxf(w.hitze, 0.8)
			if was != "feuer":
				w.anlauf = 1.0   # läuft noch: gleich Dauerfeuer
			return _taste("links", 2.4, 2.5).call()
		"aus":
			if not w.bemannt():
				w.einsteigen(0)
			_gesch["leben"] = 1.0
			get_tree().create_timer(0.4, true, false, true).timeout.connect(func() -> void:
				w.treffer(60.0, "plasmawerfer", _gesch["ort"] + Vector2.from_angle(float(_gesch["basis"])) * 200.0, false))
			return 1.6
		"selbst":
			_gesch["zustand"] = "steht"
			_gesch["leben"] = _gesch["max"]
			return 2.5
	return 1.5


func _geschuetz_takt() -> void:
	(spiel.order24 as Order24).geschuetze.weiter(get_process_delta_time() / maxf(Engine.time_scale, 0.01))


func _hinter_geschuetz(weg: float = 1.2) -> void:
	for d: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var p: Vector2 = _gesch["ort"] - Vector2.from_angle(float(_gesch["basis"]) + d) * weg * Werte.ZELLE
		if ego._passt_unten(p):
			ego._setze_fuss(p)
			ego.gier = BefehlGeschuetze._gier(float(_gesch["basis"]) + d)
			ego.nick = -0.15
			return


func _schild_auf() -> float:
	var o: Order24 = spiel.order24
	ego.nick = -0.05
	_traeger = o._neue_truppe("technogunner", spiel.karte.zelle_bei(_vor(5.0)), 4)
	_traeger.halt = true
	_traeger.position = _vor(5.0)
	o._neuer_trupp([_traeger], "jagd")["eliten"] = [_traeger.get_instance_id()]
	o.speerspitze._schild_auf(_traeger, spiel.kommandant)
	return 1.5


func _schild_bricht() -> float:
	if is_instance_valid(_traeger):
		(spiel.order24 as Order24).speerspitze.schild_treffer(_traeger.get_instance_id(), 99999.0)
	return 1.2


## Vor die Rückseite des nächsten Lagers stellen und hinsehen.
func _ans_lager() -> void:
	var o: Order24 = spiel.order24
	if _lager == Karte.KEINE:
		for z: Vector2i in o.fabrik_hp:
			if o.rueckseite.get(z, Karte.KEINE) != Karte.KEINE and (_lager == Karte.KEINE or Vector2(z).distance_to(_p0 / Werte.ZELLE) < Vector2(_lager).distance_to(_p0 / Werte.ZELLE)):
				_lager = z
	if _lager == Karte.KEINE:
		return
	var p: Vector2 = spiel.karte.mitte(o.rueckseite[_lager])
	var d: Vector2 = spiel.karte.mitte(_lager) - p
	ego._setze_fuss(p)
	ego.gier = atan2(-d.x, -d.y)
	ego.nick = 0.15


func _zuendring() -> float:
	_ans_lager()
	if _lager != Karte.KEINE:
		(spiel.order24 as Order24).sabotieren(_lager)
	return 1.5


func _lager_explodiert() -> float:
	_ans_lager()
	if _lager != Karte.KEINE:
		(spiel.order24 as Order24).lahm_zuender[_lager] = 0.05
	return 2.5


## Eine echte Welle in später Größe; mit der zweiten ist der Deckel (jaeger_max) erreicht.
func _welle() -> float:
	var o: Order24 = spiel.order24
	o.werte["welle_groesse"] = 16
	ego.nick = -0.05
	o._jagdwelle(true)
	print("ABLAUF Jäger frei: ", o.jagdplatz())
	return 4.0


func _taste(t: String, halten: float, dauer: float) -> Callable:
	return func() -> float:
		ego._aktion(t, true)
		_gehalten = t
		_halten_bis = Time.get_ticks_msec() / 1000.0 + halten
		return dauer


## Taste, dann den offenen Zielmodus (Säule, Ringfeld, Pauls R, Teleport) mit Linksklick setzen.
func _taste_setzen(t: String) -> float:
	ego._aktion(t, true)
	ego._aktion(t, false)
	get_tree().create_timer(0.5, true, false, true).timeout.connect(func() -> void:
		var zielt := bool(ego.saeule._saeule_zielt) or bool(ego.ringwerk._feld_zielt)
		if ego.kit != null and "zielt" in ego.kit and bool(ego.kit.get("zielt")):
			zielt = true
		if zielt:
			ego._aktion("links", true)
			ego._aktion("links", false))
	return 1.8


func _doppelsprung() -> float:
	ego._aktion("leertaste", true)
	get_tree().create_timer(0.12, true, false, true).timeout.connect(func() -> void: ego._aktion("leertaste", false))
	get_tree().create_timer(0.3, true, false, true).timeout.connect(func() -> void: ego._aktion("leertaste", true))
	get_tree().create_timer(0.45, true, false, true).timeout.connect(func() -> void: ego._aktion("leertaste", false))
	return 1.4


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


# ------------------------------------------------------------------ Aufbau (vor dem Messfenster)

func _vor(felder: float, quer: float = 0.0) -> Vector2:
	return _p0 + (_v * felder + Vector2(-_v.y, _v.x) * quer) * Werte.ZELLE


func _wand(felder: float, quer: float = 0.0) -> void:
	var z: Vector2i = spiel.karte.zelle_bei(_vor(felder, quer))
	if spiel.karte.inhalt(z) != Karte.WALL:
		spiel.karte.setze(z, Karte.WALL)
		_waende.append(z)


## Drei Mauerfelder `felder` vor dem Helden, Blick auf die Krone (bzw. auf Höhe `h`).
func _wand_vorn(felder: float, h: float = -1.0) -> void:
	for q in [-1, 0, 1]:
		_wand(felder, q)
	var hoch := ego.hd.H - 0.06 if h < 0.0 else h
	ego.nick = atan2(hoch - ego.hd.kamera.global_position.y, felder - 0.5)


## Auf einem Wall stehen, ein zweiter Wall 5 Felder voraus (Brücke, Doppelsprung vom Wall).
func _auf_wall() -> void:
	_wand(0)
	for q in [-1, 0, 1]:
		_wand(5, q)
	var k: Kommandant = spiel.kommandant
	k.oben = true
	k.zustand = Einheit.Zustand.AUF_POSTEN
	k.posten_zelle = spiel.karte.zelle_bei(_p0)
	ego._setze_fuss(_p0)
	ego.hoehe = ego.hd.H
	ego.nick = -0.35


func _gegner_vorn() -> void:
	ego.nick = atan2(0.4 - ego.hd.kamera.global_position.y, 4.5)
	if spiel.get("order24") != null:
		return   # Befehl 24: dort stehen Technoclan-Gegner, keine Myriaden
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, "hund", 30.0, spiel.karte.zelle_bei(_vor(5.0)), 0)
	g.set_physics_process(false)
	g.position = _vor(5.0)
	spiel.gegner.append(g)
	_weg.append(g)


func _aufraeumen() -> void:
	if ego.saeule._saeule_zielt:
		ego.saeule._saeule_abbrechen()
	if ego.ringwerk._feld_zielt:
		ego.ringwerk._feld_abbrechen()
	if ego.kit is EgoPaul:
		(ego.kit as EgoPaul).ziel_abbrechen()
	for z: Vector2i in _waende:
		spiel.karte.entferne(z)
	_waende.clear()
	for n: Variant in _weg:
		if is_instance_valid(n):
			spiel.gegner.erase(n)
			(n as Node).queue_free()
	_weg.clear()
	ego._treppe_rest = 0.0
	ego.lichtwerk._bruecke_rest = 0.0
	ego.lichtwerk._haken_los()
	ego._flug = Vector2.ZERO
	ego.steig = 0.0
	ego.hoehe = 0.0
	var k: Kommandant = spiel.kommandant
	k.oben = false
	k.zustand = Einheit.Zustand.BODEN
	k.posten_zelle = Karte.KEINE
	if ego.saeule._zeitlupe > 0.0:
		ego.saeule._zeitlupe_aus()
	ego.saeule._saeule_rest = 0.0
	ego.saeule._zeitlupe_rest = 0.0
	ego.lichtwerk._anker_rest = 0.0
	ego.lichtwerk._bruecke_cd = 0.0
	ego._tumble_rest = 0.0
	ego.brakk.e_rest = 0.0
	ego._setze_fuss(_p0)
	ego.gier = atan2(-_v.x, -_v.y)
	ego.nick = -0.2


## Nächster freier Platz: 8 Felder voraus frei, je ein Feld zu beiden Seiten.
func _platz(start: Vector2i) -> void:
	var beste := 9999.0
	for x in range(2, Werte.SPALTEN - 2):
		for y in range(2, Werte.ZEILEN - 2):
			var z := Vector2i(x, y)
			var d := Vector2(z - start).length()
			if d >= beste:
				continue
			for r: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				if _frei(z, r):
					beste = d
					_p0 = spiel.karte.mitte(z)
					_v = Vector2(r)
					break


func _frei(z: Vector2i, r: Vector2i) -> bool:
	for i in range(0, 8):
		for q in [-1, 0, 1]:
			var c: Vector2i = z + r * i + Vector2i(-r.y, r.x) * q
			if not spiel.karte.in_karte(c) or not spiel.karte.ist_begehbar(c) or ego.hd.ist_hoch(c):
				return false
	return true
