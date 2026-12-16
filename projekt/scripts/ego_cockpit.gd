class_name EgoCockpit
extends RefCounted
## [R] Cockpit des Irrtürmers – ersetzt den Aufsatz. Einmal je Runde entsteht an seinem Fuß
## ein Turm (zuerst Geschütz, danach nach dem häufigsten Turm auf dem Feld – waehle_art), er steigt ein: steht still,
## dreht frei, sieht etwas höher. Nach Werte.IRRTUERMER.cockpit.sek oder [R] steigt er aus, der Turm zerfällt sofort.
## Im Cockpit 50 % weniger Schaden; Treffer zeigen Risse in der Scheibe. Shift halten = Visier (Rahmen blasst aus, Zoom).
## Bilder: assets/neu/ego/cockpit/ (Rahmen 344×192 vor, Turm 128×128 hinter dem Rahmen). Projektile, Strahlen, Radar,
## Risse, Zerfall aus Code. Schaden × BrakkFortschritt.schaden_faktor × Ring-Schaden; Ringblock RING_SPELLS.irrtuermer.cockpit.
## Teil des Irrtürmer-Kits (`kit.cockpit`).

const ARTEN := ["geschuetz", "lanze", "frost", "moerser"]
const NAMEN := {"geschuetz": "Geschütz", "lanze": "Lanze", "frost": "Frost", "moerser": "Mörser"}
const ORDNER := "res://assets/neu/ego/cockpit/"
const RAHMEN_MASSSTAB := 1.4          # Rahmen im Waffen-Pixelraster (Paul 7.12.)
const TURM_ANTEIL := 0.7              # Turm in Rahmen-Bildpunkten: so mittig, dass etwa ein Drittel übers Pult ragt
const RAHMEN_GROESSE := Vector2(344, 192)
const PULT_OBEN := 139                # Zeile der Pult-Oberkante im Rahmen
const RADAR := Vector2(172, 168)      # Mitte der Radarfläche im Rahmen
const RADAR_R := 16.0
const FENSTER := Rect2(76, 42, 192, 92)   # Scheibe im Rahmen (für Risse)
## Mündung je Turm (Bildpunkte im 128er-Bild) – liegt am Fadenkreuz
const MUENDUNG := {"geschuetz": Vector2(64, 24), "lanze": Vector2(64, 12), "frost": Vector2(64, 34), "moerser": Vector2(72, 26)}
## Doppellauf: Mündungslicht abwechselnd links und rechts der Mitte (Bildpunkte im 128er-Bild)
const LAEUFE := {"geschuetz": Vector2(12, -3)}
## Bild von außen (Karte): [Datei, Bereich, Anker, Tönung]
const AUSSEN := {
	"geschuetz": ["tuerme/gef_frames.png", Rect2(0, 0, 68, 68), Vector2(33, 55), Color.WHITE],
	"lanze": ["tuerme/lanze.png", Rect2(0, 0, 64, 64), Vector2(28, 61), Color.WHITE],
	"frost": ["tuerme/frost.png", Rect2(0, 0, 64, 64), Vector2(30, 59), Color.WHITE],
	"moerser": ["tuerme/gef_frames.png", Rect2(0, 0, 68, 68), Vector2(33, 55), Color(0.55, 0.5, 0.62)],
}
const CYAN := Color("6ee6ff")
const FROST := Color("9fe8ff")
const KUPFER := Color("c98a52")       # Gegner im Radar (Paul: Kupfer)
const LANZE_FARBE := Color("b6f3ff")
const SCHWERE := 9.0
const BLENDE_MS := 150                # Schwarzblende beim Einstieg

var kit: EgoIrrtuermer
var ego: EgoModus
var art := ""                     # "" = nicht im Cockpit
var letzte := ""                  # Turm des letzten Cockpits (nie zweimal hintereinander)
var bis := 0                      # ms
var start_ms := -100000
var welle := -1                   # in dieser Runde schon benutzt
var ring := ""                    # Ring beim Einstieg (wirkt bis zum Aussteigen)
var st := 1
var links := false
var visier := false
var visier_t := 0.0               # 0..1 (Blende 0,15 s)
var takt := 0.0                   # bis zum nächsten Linksklick-Schuss (s)
var abkling := 0.0                # Rechtsklick (s)
var schuss_ms := -100000          # letzter Schuss (Rückstoß, Mündungslicht)
var riss_ms := -100000            # letzter Treffer (Risse in der Scheibe)
var riss_saat := 0
var getroffen := 0                # Treffer gesamt (Test)
var _lauf := 1                    # Doppellauf: welcher Lauf zuletzt (±1)
var _salve: Array = []            # [fällig ms, was]
var _strahl := {}                 # Lanzenstrahl: {t, getroffen}
var _laden := -1.0                # Lanze rechts: lädt (s), -1 = nicht
var _geschosse: Array = []        # Frostscheiben und Granaten
var _truemmer: Array = []         # Zerfall: {knoten, v, dreh, t}
var _funken_ms: Array = []        # Zerfall: Funken fällig (ms)
var _ziel_ring: MeshInstance3D = null
var _aussen: Sprite2D = null
var _tex := {}                    # Name -> Texture2D (fehlt = null)


func _init(p_kit: EgoIrrtuermer) -> void:
	kit = p_kit
	ego = p_kit.ego
	for n: String in ["cockpit_rahmen"] + ARTEN.map(func(a: String) -> String: return "turm_" + a):
		var pfad := ORDNER + n + ".png"
		_tex[n] = load(pfad) if ResourceLoader.exists(pfad) else null


func an() -> bool:
	return art != ""


func f() -> BrakkFortschritt:
	return kit.f()


func _w() -> Dictionary:
	return Werte.IRRTUERMER["cockpit"][art]


func _rw(was: String) -> float:
	return kit._gemerkt_w("cockpit", was, ring, st)


## Schaden wie die übrigen Ego-Waffen: Stufe × Ring-Schaden des Helden.
func _sf() -> float:
	return f().schaden_faktor() * float(kit.ring_wert("@held", "schaden", 1.0))


func _takt(t: float) -> float:
	return t / (1.0 + _rw("cockpit_takt") / 100.0)


# ------------------------------------------------------------------ Ein- und Aussteigen

## Welcher Turm: das erste Cockpit der Partie ist ein Geschütz, danach folgt es dem häufigsten Turm auf dem Feld
## (Geschütz → Geschütz, Lanze → Laser, Frost → Frostscheiben); nur Funk/Heil oder gar keiner → Mörser.
const NACH_TURM := {"geschuetz": "geschuetz", "lanze": "lanze", "frost": "frost"}

static func waehle_art(vorige: String, turm_arten: Array) -> String:
	if vorige == "":
		return "geschuetz"
	var zahl := {}
	for t: Variant in turm_arten:
		if NACH_TURM.has(str(t)):
			zahl[str(t)] = int(zahl.get(str(t), 0)) + 1
	var beste := ""
	for t: String in ["geschuetz", "lanze", "frost"]:   # bei Gleichstand gewinnt die frühere Art
		if zahl.has(t) and (beste == "" or int(zahl[t]) > int(zahl[beste])):
			beste = t
	return str(NACH_TURM[beste]) if beste != "" else "moerser"


func einsteigen() -> void:
	if welle == int(ego.spiel.welle):
		ego.spiel.melde(tr("Das Cockpit geht einmal je Runde."), 1.5)
		return
	art = waehle_art(letzte, ego.karte.turm_art.values())
	letzte = art
	welle = int(ego.spiel.welle)
	ring = kit.spell_ring()
	st = kit.spell_ring_stufe()
	var d: Dictionary = Werte.IRRTUERMER["cockpit"]
	start_ms = Time.get_ticks_msec()
	bis = start_ms + int((float(d["sek"]) + kit.spell_w("cockpit", "dauer")) * 1000.0)
	links = false
	visier = false
	visier_t = 0.0
	takt = 0.0
	abkling = 0.0
	_salve.clear()
	_strahl = {}
	_laden = -1.0
	ego._feuer = false
	kit._zaehle("cockpit")
	ego._trauma = minf(1.0, ego._trauma + 0.15)
	kit.klang("cockpit_einstieg", "hit-thud", -4.0)
	ego.spiel.melde(tr("Cockpit: %s – %d s") % [tr(NAMEN[art]), roundi(float(bis - start_ms) / 1000.0)], 2.0)
	_aussen_zeigen()


## Aussteigen (oder Ablauf, Fallen): der Turm zerfällt sofort.
func aussteigen() -> void:
	if not an():
		return
	var w := _rw("hitzestoss")
	if w > 0.0:
		kit.hitzestoss(ego._fuss2d(), 2.0, float(Werte.IRRTUERMER["bolzen"]["schaden"]) * f().schaden_faktor() * w / 100.0)
	art = ""
	links = false
	visier = false
	visier_t = 0.0
	_salve.clear()
	_strahl = {}
	_laden = -1.0
	if _ziel_ring != null:
		_ziel_ring.visible = false
	if _aussen != null and is_instance_valid(_aussen):
		_aussen.queue_free()
	_aussen = null
	_zerfall()


func _aussen_zeigen() -> void:
	var a: Array = AUSSEN[art]
	var pfad: String = Werte.NEU + str(a[0])
	if not ResourceLoader.exists(pfad):
		return
	_aussen = Sprite2D.new()
	_aussen.texture = load(pfad)
	_aussen.centered = false
	_aussen.region_enabled = true
	_aussen.region_rect = a[1]
	_aussen.offset = -(a[2] as Vector2)
	_aussen.scale = Vector2(2, 2)
	_aussen.modulate = a[3]
	_aussen.z_index = 2
	ego.brakk.add_child(_aussen)   # in der Ego-Sicht wie Irrtürmer selbst ausgeblendet, auf der Karte zu sehen


## Bröckeln: Teile fallen, Staub, kurzes Funkenflackern.
func _zerfall() -> void:
	# Der Turm stand um die Kamera herum: Teile vor ihr (wo man ihn zuletzt sah), sie fliegen nicht auf sie zu.
	var vorne := Vector3(ego._vorne().x, 0.0, ego._vorne().z).normalized()
	var fuss := ego._fuss3d() + vorne * 0.9
	var farben := [Color("5b4470"), Color("3c4250"), Color("6a7486"), Color("2d3140"), CYAN.darkened(0.3)]
	for i in 16:
		var k := MeshInstance3D.new()
		var b := BoxMesh.new()
		var gr := randf_range(0.04, 0.1)
		b.size = Vector3(gr, gr * randf_range(0.5, 1.2), gr * randf_range(0.6, 1.3))
		k.mesh = b
		var m := StandardMaterial3D.new()
		m.albedo_color = farben[i % farben.size()]
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		k.material_override = m
		ego.hd.add_child(k)
		var wink := randf() * TAU
		var r := randf_range(0.15, 0.45)
		var aus := Vector3(cos(wink), 0.0, sin(wink))
		if aus.dot(vorne) < 0.0:
			aus = aus - vorne * 2.0 * aus.dot(vorne)   # nach vorn gespiegelt
		k.position = fuss + aus * r + Vector3(0, randf_range(0.2, 0.9), 0)
		var v := aus * randf_range(0.4, 1.4) + Vector3(0, randf_range(0.2, 1.2), 0)
		_truemmer.append({"knoten": k, "v": v, "dreh": Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)), "t": 0.0})
	var p := ego._fuss2d()
	ego.spiel.effekte.rauch(p, Werte.ZELLE * 0.8, 1.2)
	ego.spiel.effekte.welle(p, Werte.ZELLE * 1.2, Color("8a8f99"), "funk", 0.6)
	ego.spiel.effekte.funken(p, 1.0)
	var jetzt := Time.get_ticks_msec()
	_funken_ms = [jetzt, jetzt + 120, jetzt + 260]
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	kit.klang("cockpit_turm_zerfall", "hit-boom", -8.0)


func _truemmer_weiter(echt: float) -> void:
	var noch: Array = []
	for t: Dictionary in _truemmer:
		var k: MeshInstance3D = t["knoten"]
		t["t"] = float(t["t"]) + echt
		var v: Vector3 = t["v"]
		v.y -= SCHWERE * echt
		t["v"] = v
		k.position += v * echt
		if k.position.y <= 0.03:
			k.position.y = 0.03
			t["v"] = Vector3.ZERO
		else:
			k.rotation += (t["dreh"] as Vector3) * echt
		var rest := 1.4 - float(t["t"])
		(k.material_override as StandardMaterial3D).albedo_color.a = clampf(rest / 0.4, 0.0, 1.0)
		if rest <= 0.0:
			k.queue_free()
		else:
			noch.append(t)
	_truemmer = noch
	var jetzt := Time.get_ticks_msec()
	while not _funken_ms.is_empty() and jetzt >= int(_funken_ms[0]):
		_funken_ms.pop_front()
		var w := randf() * TAU
		ego._funke(ego._fuss3d() + Vector3(cos(w) * 0.4, randf_range(0.2, 0.9), sin(w) * 0.4), 0.08)


# ------------------------------------------------------------------ Steuerung (aus EgoIrrtuermer.aktion)

## true = erledigt. Im Cockpit gehören Maus, Shift und R dem Turm; Sprung, Treppe, Ringfeld und Überladen ruhen.
func aktion(was: String, gedrueckt: bool) -> bool:
	match was:
		"prellbolzen":
			links = gedrueckt
			ego._feuer = false
		"hack":
			if gedrueckt:
				_rechts()
		"tumble":
			visier = gedrueckt
		"cockpit":
			if gedrueckt:
				aussteigen()
		"hierher", "holotor":
			return false
	return true


func _rechts() -> void:
	if abkling > 0.0:
		ego.spiel.melde(tr("%s: wieder in %d s") % [tr(NAMEN[art]), ceili(abkling)], 1.0)
		return
	var d := _w()
	match art:
		"geschuetz":
			var jetzt := Time.get_ticks_msec()
			for i in int(d["salve"]):
				_salve.append([jetzt + int(float(d["salve_takt"]) * 1000.0 * i), "salve"])
		"lanze":
			if _laden >= 0.0:
				return
			_laden = 0.0
			Ton.spiele(ego.spiel, "tc-arc", -10.0)
		"frost":
			_frost(true)
		"moerser":
			var jetzt := Time.get_ticks_msec()
			for i in int(d["salve"]):
				_salve.append([jetzt + int(float(d["salve_takt"]) * 1000.0 * i), "granate_salve"])
	abkling = float(d["abkling"])


# ------------------------------------------------------------------ Ablauf

func kamera() -> Vector2:
	if not an():
		return Vector2.ZERO
	var d: Dictionary = Werte.IRRTUERMER["cockpit"]
	return Vector2(float(d["augen"]), EgoModus.SICHTWINKEL * float(d["visier"]) * visier_t)


func weiter(echt: float, frei: bool) -> void:
	_geschosse_weiter(echt)
	_truemmer_weiter(echt)
	if not an():
		return
	if Time.get_ticks_msec() >= bis:
		aussteigen()
		return
	visier_t = move_toward(visier_t, 1.0 if visier else 0.0, echt / 0.15)
	takt = maxf(0.0, takt - echt)
	abkling = maxf(0.0, abkling - echt)
	_ziel_zeigen()
	if not frei:
		return
	var d := _w()
	if links and takt <= 0.0:
		takt = _takt(float(d["takt"]))
		match art:
			"geschuetz":
				_geschuetz(false)
			"lanze":
				_lanze()
			"frost":
				_frost(false)
			"moerser":
				_granate(_ziel_punkt(), false)
	var jetzt := Time.get_ticks_msec()
	while not _salve.is_empty() and jetzt >= int(_salve[0][0]):
		var was: String = _salve.pop_front()[1]
		if was == "salve":
			_geschuetz(true)
		else:
			var v := float(d["versatz"])
			_granate(_ziel_punkt() + Vector3(randf_range(-v, v), 0.0, randf_range(-v, v)), true)
	if _laden >= 0.0:
		_laden += echt
		ego._fov_puls = maxf(ego._fov_puls, 4.0 * clampf(_laden / float(d["laden"]), 0.0, 1.0))
		if _laden >= float(d["laden"]):
			_laden = -1.0
			_durchschlag()
	if not _strahl.is_empty():
		_strahl_weiter(echt)


## Im Cockpit getroffen: Risse und Funken auf der Scheibe.
func getroffen_bild() -> void:
	riss_ms = Time.get_ticks_msec()
	riss_saat = randi()


# ------------------------------------------------------------------ Treffer

func _mitte3d(g: Gegner) -> Vector3:
	return ego._ziel_mitte(g)


func _muendung3d() -> Vector3:
	var k := ego.hd.kamera
	return k.global_position + ego._schuss_blick() * 0.7 + k.global_transform.basis.y * -0.06


func _treffe(g: Gegner, schaden: float, gefuehl: bool = true) -> bool:
	if not is_instance_valid(g) or g._tot:
		return false
	var wo := _mitte3d(g)
	kit.treffer(g, schaden * _sf(), "cockpit", "hand")
	getroffen += 1
	var sp := _rw("sprung")   # Sprungring – Treffer springen einmal weiter
	if sp > 0.0 and is_instance_valid(g) and not g._tot:
		kit.kette(g, 1, schaden * _sf() * sp / 100.0)
	var kill := not is_instance_valid(g) or g._tot
	if gefuehl or kill:
		ego._treffer_gefuehl(wo, kill)
	else:
		ego._kreuz = maxf(ego._kreuz, 0.1)
		ego._funke(wo, 0.06)
	return kill


## Erster Gegner auf der Linie (Wände halten auf): [Gegner oder null, Weite bis zum Ende].
func _erster(von: Vector3, r: Vector3, weite: float) -> Array:
	var bis_wand := ego._strahl_bis(von, r, weite)
	var bester: Gegner = null
	var beste := bis_wand
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot:
			continue
		var c := _mitte3d(g)
		var t := (c - von).dot(r)
		if t > 0.0 and t < beste and (von + r * t).distance_to(c) <= 0.45:
			bester = g
			beste = t
	return [bester, beste]


## Alle Gegner auf der Linie bis `weite` (Abstand ≤ breite).
func _auf_linie(von: Vector3, r: Vector3, weite: float, breite: float) -> Array:
	var aus: Array = []
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		var c := _mitte3d(g)
		var t := (c - von).dot(r)
		if t > 0.0 and t <= weite and (von + r * t).distance_to(c) <= breite:
			aus.append(g)
	return aus


func _gross(g: Gegner) -> bool:
	return g.elite or BrakkFortschritt.gross(g)


func _geschossen(staerke: float) -> void:
	schuss_ms = Time.get_ticks_msec()
	_lauf = -_lauf
	ego._kick += 0.01 * staerke
	ego._trauma = minf(1.0, ego._trauma + 0.05 * staerke)


# ------------------------------------------------------------------ Geschütz

func _geschuetz(schwer: bool) -> void:
	var d := _w()
	var von := ego.hd.kamera.global_position
	var s := float(d["streuung"]) * (0.4 if schwer else 1.0)
	var r := ego._schuss_blick().rotated(Vector3.UP, deg_to_rad(randf_range(-s, s))).rotated(ego._rechts(), deg_to_rad(randf_range(-s, s) * 0.6))
	var e := _erster(von, r, float(d["weite"]))
	var ende := von + r * float(e[1])
	ego.fx.schuss(_muendung3d(), ende, CYAN if not schwer else CYAN.lightened(0.3), e[0] != null, Color.WHITE)
	if e[0] != null:
		_treffe(e[0], float(d["salve_schaden"] if schwer else d["schaden"]), schwer)
	if schwer:
		_geschossen(2.5)
		ego._fov_puls = maxf(ego._fov_puls, 2.0)
		kit.klang("cockpit_geschuetz_kurz", "brakk-schuss-b", 0.0)   # kurzer Einzelschuss im Takt der Salve
	else:
		_geschossen(0.5)
		kit.klang("cockpit_geschuetz_kurz", "brakk-schuss-b", -6.0)   # kurz – Dauerfeuer alle 0,1 s


# ------------------------------------------------------------------ Lanze

## Linksklick: dicker Strahl, steht `stehen` s und schwingt dabei ±`schwenk` Grad; jeder Gegner einmal.
func _lanze() -> void:
	_strahl = {"t": 0.0, "getroffen": {}}
	_geschossen(3.0)
	ego._fov_puls = maxf(ego._fov_puls, 5.0)
	kit.klang("cockpit_lanze_kurz", "tc-rail", -4.0)
	_strahl_weiter(0.0)


func _strahl_weiter(echt: float) -> void:
	var d := _w()
	_strahl["t"] = float(_strahl["t"]) + echt
	var t := float(_strahl["t"])
	var dauer := float(d["stehen"])
	if t >= dauer:
		_strahl = {}
		return
	var wink := deg_to_rad(float(d["schwenk"])) * sin(t / dauer * TAU)
	var von := ego.hd.kamera.global_position
	var r := ego._schuss_blick().rotated(Vector3.UP, wink)
	var weite := ego._strahl_bis(von, r, float(d["weite"]))
	var a := _muendung3d()
	var b := von + r * weite
	var blass := 1.0 - t / dauer * 0.5
	ego.fx.strahl(a, b, Color(LANZE_FARBE, blass), 0.16, 0.05)
	ego.fx.strahl(a, b, Color(Color.WHITE, blass), 0.05, 0.05)
	var schon: Dictionary = _strahl["getroffen"]
	for g: Gegner in _auf_linie(von, r, weite, 0.55):
		if schon.has(g):
			continue
		schon[g] = true
		_treffe(g, float(d["schaden"]))


## Rechtsklick: nach dem Laden ein Durchschlag auch durch Wälle.
func _durchschlag() -> void:
	var d := _w()
	var von := ego.hd.kamera.global_position
	var r := ego._schuss_blick()
	var weite := float(d["weite"])
	ego.fx.lanze(_muendung3d(), von + r * weite, LANZE_FARBE, kit.hand_farbe())
	for g: Gegner in _auf_linie(von, r, weite, 0.6):
		_treffe(g, float(d["durch_schaden"]))
	if _rw("brand") > 0.0:
		for k in 3:   # Brandring – Brandfelder entlang der Lanze
			kit.brand_bei(ego._zu2d(von + r * weite * (0.35 + 0.3 * k)), _rw("brand") * 0.6, float(d["durch_schaden"]) * _sf() * 0.05)
	_geschossen(5.0)
	ego._fov_puls = maxf(ego._fov_puls, 8.0)
	kit.klang("cockpit_lanze_strahl", "tc-rail", 0.0)


# ------------------------------------------------------------------ Frost und Mörser (Geschosse)

func _frost(platzt: bool) -> void:
	var d := _w()
	var k := MeshInstance3D.new()
	var scheibe := CylinderMesh.new()
	scheibe.top_radius = 0.17
	scheibe.bottom_radius = 0.17
	scheibe.height = 0.03
	k.mesh = scheibe
	k.material_override = ego._leucht(FROST, 0.85, 2.5)
	var steg := MeshInstance3D.new()   # heller Steg: so sieht man, dass sich die Scheibe dreht
	var box := BoxMesh.new()
	box.size = Vector3(0.36, 0.035, 0.05)
	steg.mesh = box
	steg.material_override = ego._leucht(Color.WHITE, 0.95, 3.0)
	k.add_child(steg)
	ego.hd.add_child(k)
	var p := _muendung3d() + ego._schuss_blick() * 0.5
	k.position = p
	_geschosse.append({"art": "frost", "p": p, "v": ego._schuss_blick() * float(d["tempo"]), "knoten": k, "weg": 0.0,
		"getroffen": {}, "platzt": platzt})
	_geschossen(1.2)
	kit.klang("cockpit_frost_kurz", "frost", -4.0 if not platzt else 0.0)


func _granate(ziel: Vector3, salve: bool) -> void:
	var d := _w()
	var k := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 0.06
	kugel.height = 0.12
	k.mesh = kugel
	k.material_override = ego._leucht(CYAN, 0.95, 3.0)
	ego.hd.add_child(k)
	var p := _muendung3d() + ego._schuss_blick() * 0.8   # vor der Scheibe, sonst füllt sie das Bild
	k.position = p
	var flug := float(d["flug"])
	var v := (ziel - p) / flug + Vector3(0, 0.5 * SCHWERE * flug, 0)
	_geschosse.append({"art": "granate", "p": p, "v": v, "knoten": k, "t": 0.0, "flug": flug, "ziel": ziel, "start": p, "spur": p})
	_geschossen(2.0 if not salve else 1.5)
	kit.klang("cockpit_moerser_kurz", "hit-thud", -2.0)


func _geschosse_weiter(echt: float) -> void:
	var noch: Array = []
	for gs: Dictionary in _geschosse:
		var weg := false
		if str(gs["art"]) == "granate":
			gs["t"] = float(gs["t"]) + echt
			var t := minf(float(gs["t"]), float(gs["flug"]))
			var p: Vector3 = (gs["start"] as Vector3) + (gs["v"] as Vector3) * t - Vector3(0, 0.5 * SCHWERE * t * t, 0)
			ego.fx.strahl(gs["spur"], p, CYAN, 0.05, 0.35)   # sichtbare Flugbahn
			gs["spur"] = p
			gs["p"] = p
			if float(gs["t"]) >= float(gs["flug"]):
				_einschlag(gs["ziel"])
				weg = true
		else:
			weg = _scheibe_weiter(gs, echt)
		var k: Node3D = gs["knoten"]
		if weg:
			k.queue_free()
		else:
			k.position = gs["p"]
			noch.append(gs)
	_geschosse = noch


## Frostscheibe: fliegt gerade, schlägt durch bis zu „durch“ Gegner (bremst), oder platzt (Rechtsklick) am ersten.
func _scheibe_weiter(gs: Dictionary, echt: float) -> bool:
	var d: Dictionary = Werte.IRRTUERMER["cockpit"]["frost"]
	var k: Node3D = gs["knoten"]
	k.rotation.y += echt * 18.0
	var v: Vector3 = gs["v"]
	var schritte := maxi(1, ceili(v.length() * echt / 0.1))
	for i in schritte:
		var p: Vector3 = (gs["p"] as Vector3) + v * echt / float(schritte)
		gs["weg"] = float(gs["weg"]) + v.length() * echt / float(schritte)
		gs["p"] = p
		var z := Vector2i(floori(p.x), floori(p.z))
		if p.y <= 0.02 or (ego.hd.ist_hoch(z) and p.y <= ego.hd.H) or float(gs["weg"]) > float(d["weite"]):
			if bool(gs["platzt"]):
				_frost_platzt(p)
			return true
		var schon: Dictionary = gs["getroffen"]
		for g: Gegner in ego.spiel.ego_gegner():
			if not is_instance_valid(g) or g._tot or schon.has(g) or _mitte3d(g).distance_to(p) > 0.45:
				continue
			if bool(gs["platzt"]):
				_frost_platzt(p)
				return true
			schon[g] = true
			g.gefroren = maxf(g.gefroren, float(d["bremse_sek"]) * (1.0 + _rw("frost_lang") / 100.0))   # Gelring – länger
			g.frost_tempo = float(d["bremse"])
			_treffe(g, float(d["schaden"]))
			ego.spiel.effekte.welle(g.position, Werte.ZELLE * 0.4, FROST, "frost", 0.3)   # Splitter
			ego._funke(p, 0.07)
			if schon.size() >= int(d["durch"]):
				return true
	return false


func _frost_platzt(p: Vector3) -> void:
	var d: Dictionary = Werte.IRRTUERMER["cockpit"]["frost"]
	var mitte := ego._zu2d(p)
	var r := float(d["frier_radius"]) * Werte.ZELLE
	var getr: Array = []
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(mitte) > r:
			continue
		if _gross(g):
			g.gefroren = maxf(g.gefroren, float(d["frier_sek"]))   # Bosse und Eliten nur gebremst
			g.frost_tempo = float(d["bremse"])
		else:
			g.eingefroren = maxf(g.eingefroren, float(d["frier_sek"]))
		getr.append(g)
		_treffe(g, float(d["schaden"]), false)
	ego.spiel.effekte.schockfrost(mitte, r, getr, float(d["frier_sek"]))
	ego._funke(p, 0.2)


## Zielkreis des Mörsers: dort, wohin das Fadenkreuz am Boden zeigt (höchstens „weite“ Felder).
func _ziel_punkt() -> Vector3:
	var d: Dictionary = Werte.IRRTUERMER["cockpit"]["moerser"]
	var von := ego.hd.kamera.global_position
	var r := ego._schuss_blick()
	var weite := float(d["weite"])
	var t := weite * 2.0
	if r.y < -0.01:
		t = von.y / -r.y
	var p := von + r * t
	var flach := Vector2(p.x - von.x, p.z - von.z)
	if flach.length() > weite:
		flach = flach.normalized() * weite
	var z := Vector2i(floori(von.x + flach.x), floori(von.z + flach.y))
	return Vector3(von.x + flach.x, ego.hd.H if ego.hd.ist_hoch(z) else 0.0, von.z + flach.y)


func _ziel_zeigen() -> void:
	if art != "moerser":
		if _ziel_ring != null:
			_ziel_ring.visible = false
		return
	if _ziel_ring == null:
		_ziel_ring = MeshInstance3D.new()
		var ringm := TorusMesh.new()
		var rad := float(Werte.IRRTUERMER["cockpit"]["moerser"]["radius"])
		ringm.inner_radius = rad - 0.06
		ringm.outer_radius = rad
		ringm.rings = 48
		_ziel_ring.mesh = ringm
		_ziel_ring.scale = Vector3(1.0, 0.15, 1.0)
		_ziel_ring.material_override = ego._leucht(CYAN, 0.8, 2.0)
		ego.hd.add_child(_ziel_ring)
	_ziel_ring.visible = true
	_ziel_ring.position = _ziel_punkt() + Vector3(0, 0.04, 0)


func _einschlag(p3: Vector3) -> void:
	var d: Dictionary = Werte.IRRTUERMER["cockpit"]["moerser"]
	var p := ego._zu2d(p3)
	var r := float(d["radius"]) * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= r:
			_treffe(g, float(d["schaden"]), false)
	ego.spiel.effekte.flaeche(p, r, CYAN)
	if _rw("brand") > 0.0:
		kit.brand_bei(p, _rw("brand"), float(d["schaden"]) * _sf() * 0.2)   # Brandring – Brandfeld am Einschlag
	ego.spiel.effekte.rauch(p, r * 0.8, 1.4)   # Staubpilz
	ego.spiel.effekte.welle(p, r, Color("9a9aa6"), "funk", 0.5)
	ego._funke(p3 + Vector3(0, 0.2, 0), 0.25)
	var ab := p.distance_to(ego._fuss2d()) / Werte.ZELLE
	ego._trauma = minf(1.0, ego._trauma + clampf(0.5 - ab * 0.03, 0.1, 0.5))
	ego._fov_puls = maxf(ego._fov_puls, 3.0)
	Ton.spiele(ego.spiel, "cockpit_moerser_einschlag", -clampf(ab * 0.6, 0.0, 12.0), 0.0, "hit-boom")   # nach Entfernung leiser


# ------------------------------------------------------------------ Bild

## Turm hinter dem Rahmen, Rahmen (Visier: blass), Radar, Risse, Zeit; Schwarzblende beim Einstieg.
func male(g: Vector2, wpx: float) -> void:
	var bild := ego._bild
	var s := maxf(1.0, roundf(RAHMEN_MASSSTAB * wpx))
	var ts := maxf(1.0, roundf(s * TURM_ANTEIL))
	var rahmen := Vector2(roundf(g.x / 2.0 - RAHMEN_GROESSE.x * s / 2.0), g.y - RAHMEN_GROESSE.y * s)
	var jetzt := Time.get_ticks_msec()
	# Turm: Mündung am Fadenkreuz; beim Schuss kurz hoch und zurück
	var tex: Texture2D = _tex.get("turm_" + art)
	var seit := float(jetzt - schuss_ms) / 1000.0
	var ruck := sin(clampf(seit / 0.14, 0.0, 1.0) * PI) * 3.0 * ts if seit < 0.14 else 0.0
	var m: Vector2 = MUENDUNG[art]
	var tp := (g / 2.0 - m * ts + Vector2(0, -ruck)).round()
	if tex != null:
		bild.draw_texture_rect(tex, Rect2(tp, Vector2(128, 128) * ts), false)
	if seit < 0.07:
		var mund := tp + m * ts
		if LAEUFE.has(art):
			var l: Vector2 = LAEUFE[art]
			mund += Vector2(l.x * _lauf, l.y) * ts
		var farbe := FROST if art == "frost" else (LANZE_FARBE if art == "lanze" else CYAN)
		bild.draw_circle(mund, 9.0 * ts, Color(farbe, 0.35))
		bild.draw_circle(mund, 4.0 * ts, Color(Color.WHITE, 0.85))
	if _laden >= 0.0:
		var k := clampf(_laden / float(_w()["laden"]), 0.0, 1.0)
		bild.draw_circle(tp + m * ts, (3.0 + 6.0 * k) * ts, Color(LANZE_FARBE, 0.3 + 0.5 * k))
	# Rahmen
	var rt: Texture2D = _tex.get("cockpit_rahmen")
	var deck := lerpf(1.0, 0.25, visier_t)
	if rt != null:
		bild.draw_texture_rect(rt, Rect2(rahmen, RAHMEN_GROESSE * s), false, Color(1, 1, 1, deck))
	_radar(rahmen + RADAR * s, RADAR_R * s, s, deck)
	_risse(rahmen, s, jetzt)
	var rest := maxi(0, ceili(float(bis - jetzt) / 1000.0))
	var text := "%s  %d s" % [tr(NAMEN[art]), rest]
	if abkling > 0.0:
		text += "  ·  " + tr("Rechtsklick %d s") % ceili(abkling)
	EgoIrrtuermer.Stil.schreibe_mittig(bild, rahmen + Vector2(RADAR.x, PULT_OBEN - 6) * s, text, 16, Color(CYAN, deck))
	var blende := 1.0 - float(jetzt - start_ms) / float(BLENDE_MS)
	if blende > 0.0:
		bild.draw_rect(Rect2(Vector2.ZERO, g), Color(0, 0, 0, blende))


## Radar im Pult: Gegner rundum (Kupfer), eigene Truppen (Cyan), Blickrichtung als Kegel. Blick zeigt nach oben.
func _radar(mitte: Vector2, r: float, s: float, deck: float) -> void:
	var bild := ego._bild
	var weite := float(Werte.IRRTUERMER["cockpit"]["radar"]) * Werte.ZELLE
	var halb := deg_to_rad(EgoModus.SICHTWINKEL * 0.5)
	var kegel := PackedVector2Array([mitte])
	for i in 9:
		var w := -PI / 2.0 - halb + 2.0 * halb * float(i) / 8.0
		kegel.append(mitte + Vector2(cos(w), sin(w)) * r)
	bild.draw_colored_polygon(kegel, Color(CYAN, 0.18 * deck))
	var fuss := ego._fuss2d()
	var vor := Vector2(-sin(ego.gier), -cos(ego.gier))
	var rechts := Vector2(cos(ego.gier), -sin(ego.gier))
	var punkt := func(p: Vector2, farbe: Color) -> void:
		var dd := p - fuss
		if dd.length() > weite:
			return
		var q := mitte + Vector2(dd.dot(rechts), -dd.dot(vor)) / weite * r
		bild.draw_rect(Rect2((q - Vector2(s, s) * 0.5).round(), Vector2(s, s)), Color(farbe, deck))
	for e: Einheit in ego.spiel.einheiten:
		if is_instance_valid(e):
			punkt.call(e.position, CYAN)
	for gg: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(gg) and not gg._tot:
			punkt.call(gg.position, KUPFER)
	bild.draw_rect(Rect2((mitte - Vector2(s, s) * 0.5).round(), Vector2(s, s)), Color(Color.WHITE, deck))


## Risse und Funken auf der Scheibe nach einem Treffer (0,45 s).
func _risse(rahmen: Vector2, s: float, jetzt: int) -> void:
	var t := float(jetzt - riss_ms) / 450.0
	if t >= 1.0:
		return
	var bild := ego._bild
	var rng := RandomNumberGenerator.new()
	rng.seed = riss_saat
	var a := 1.0 - t
	for i in 3:
		var p := rahmen + (FENSTER.position + Vector2(rng.randf() * FENSTER.size.x, rng.randf() * FENSTER.size.y)) * s
		for j in 4:
			var w := rng.randf() * TAU
			var q := p
			for k in 3:
				var n := q + Vector2(cos(w), sin(w)) * rng.randf_range(4.0, 10.0) * s
				bild.draw_line(q, n, Color(0.85, 0.95, 1.0, 0.8 * a), maxf(1.0, s * 0.4))
				q = n
				w += rng.randf_range(-0.6, 0.6)
		for j in 5:
			var f := p + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12)) * s * (1.0 + t)
			bild.draw_rect(Rect2(f, Vector2(s, s) * 0.6), Color(CYAN.lightened(0.5), a))


func beenden() -> void:
	for gs: Dictionary in _geschosse:
		(gs["knoten"] as Node).queue_free()
	_geschosse.clear()
	for t: Dictionary in _truemmer:
		(t["knoten"] as Node).queue_free()
	_truemmer.clear()
	if _ziel_ring != null:
		_ziel_ring.queue_free()
		_ziel_ring = null
	if _aussen != null and is_instance_valid(_aussen):
		_aussen.queue_free()
