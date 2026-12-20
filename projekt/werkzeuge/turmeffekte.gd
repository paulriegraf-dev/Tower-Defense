extends SceneTree
## 1.12. (Block E): Turm-Effekte im echten Spiel ansehen – baut in der Sandbox die Türme eines Teils nah am Gegnerweg,
## startet Wellen, wartet, bis Gegner im Umkreis sind, und nimmt dann in Zeitlupe eine Bildfolge auf (nah gezoomt).
## Offline, Fenster ohne Fokus auf dem rechten Bildschirm:
##   set TD_OFFLINE=1
##   godot --path . --windowed --resolution 1280x720 --position 2020,60 -s werkzeuge/turmeffekte.gd -- <Ordner> [grafik=neu|hd] [teil=frost]
## Bilder: <Ordner>/<teil>_<grafik>_NN.png

var aus := "user://turmeffekte"
var grafik := "neu"
var teil := "frost"
var bot: BotApi
var schritt := 0
var warte := 0
var _seit := 0
var _bilder := 0
var _tuerme: Array = []   # [Zelle, Art]
const BILDER := 10
const ABSTAND := 2        # Bilder zwischen zwei Aufnahmen


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("grafik="):
			grafik = a.get_slice("=", 1)
		elif a.begins_with("teil="):
			teil = a.get_slice("=", 1)
		else:
			aus = a
	DirAccess.make_dir_recursive_absolute(aus)
	OS.set_environment("TD_GRAFIK", grafik)
	OS.set_environment("TD_MODELL", "")
	Labor.sperren()
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "sandbox")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Zufall.gewuenscht = 4242
	var s: Node = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)


func _entpausen() -> void:
	if paused:
		var s: Node = bot.spiel
		if s._hud.has_method("pause_aus"):
			s._hud.pause_aus()
		paused = false


func _frei(c: Vector2i, felder: Array) -> bool:
	for d: Vector2i in felder:
		if not bot.spiel.karte.ist_bebaubar(c + d) or bot.spiel.karte.pfad.has(c + d):
			return false
	return true


## Freier Platz für die Form `felder`, möglichst nah am Gegnerweg und an `nahe` (nicht näher als `meide_r` an den Türmen).
func _platz(felder: Array, nahe: Vector2i) -> Vector2i:
	var k: Karte = bot.spiel.karte
	var beste := Karte.KEINE
	var wert := INF
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 4):
			var c := Vector2i(x, y)
			var zu_nah := false
			for t: Array in _tuerme:
				if Vector2(c - (t[0] as Vector2i)).length() < 4.0:
					zu_nah = true
			if zu_nah or not _frei(c, felder):
				continue
			var nah := INF
			for w: Vector2i in k.pfad:
				nah = minf(nah, Vector2(w - c).length())
			var v := nah * 10.0 + Vector2(c - nahe).length()
			if v < wert:
				wert = v
				beste = c
	return beste


const FORMEN := {
	"frost": [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2)],
	"funk": [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)],
	"heil": [Vector2i.ZERO, Vector2i(1, 1), Vector2i(-1, -1)],
	"geschuetz": [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)],
}


func _turm(art: String, stufen: Array, nahe: Vector2i) -> Vector2i:
	var form: Array = FORMEN[art]
	var z := _platz(form, nahe)
	if z == Karte.KEINE:
		print("kein Platz für ", art)
		return z
	for d: Vector2i in form:
		bot.baue(z + d, "wall")
	var r := bot.baue(z, "turm")
	for w: String in stufen:
		bot.aufwerten(z, w)
	print("Turm %s auf %s: %s, Stufe %d %s" % [art, z, r, int(bot.spiel.karte.turm_stufe.get(z, 1)), str(bot.spiel.karte.turm_faehigkeit.get(z, ""))])
	_tuerme.append([z, art])
	return z


func _aufbau() -> void:
	var s: Node = bot.spiel
	s.welle = 9
	var mitte := Vector2i(Werte.SPALTEN / 2, Werte.ZEILEN / 2)
	# ohne Fabrik startet keine Welle: eine weit hinten am rechten Rand
	for y in range(Werte.ZEILEN - 2, 1, -1):
		var f := Vector2i(Werte.SPALTEN - 2, y)
		if s.karte.ist_bebaubar(f) and not s.karte.pfad.has(f) and bot.baue(f, "fabrik")["ok"]:
			_fabrik = f
			break
	match teil:
		"frost":
			var a := _turm("frost", [""], mitte)
			_turm("frost", ["", "schockfrost"], a)
		"funk":
			# einfach, mit Peilsender, mit Verstärker – je zwei Stellungen im Umkreis
			var a := _turm("funk", [], mitte)
			_stellungen(a)
			var b := _turm("funk", ["", "peilsender"], a)
			_stellungen(b)
			_stellungen(_turm("funk", ["", "verstaerker"], b))
		"kuppel":
			_zitadelle(mitte)
		"einschlag":
			# Geschützturm (T-Stück) und eine Batterie mit Pilotenfabrik nah am Weg
			var a := _turm("geschuetz", [""], mitte)
			for y in range(2, Werte.ZEILEN - 2):
				var fertig := false
				for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 4):
					var c := Vector2i(x, y)
					if a != Karte.KEINE and Vector2(c - a).length() >= 3.0 and Vector2(c - a).length() < 5.0 and _frei(c, [Vector2i.ZERO, Vector2i(1, 0)]):
						var r := bot.baue(c, "batterie", "rechts")
						print("Batterie: ", r)
						if r["ok"]:
							_tuerme.append([c, "batterie"])
							fertig = true
							break
				if fertig:
					break
		"heil":
			# Heilturm mit Weitbereich und besetzten Stellungen (die Truppen werden laufend verwundet, siehe _verwunden);
			# daneben ein Instandsetzungs-Turm und ein lahmgelegter Turm in seinem Umkreis
			_heiler = _turm("heil", ["", "weitbereich"], mitte)
			for c: Vector2i in _stellungen(_heiler):
				print("Zuweisung: ", bot.zuweisung(_fabrik, c))
			var b := _turm("heil", ["", "instand"], _heiler)
			# lahmer Turm (Treppe) 1,5 bis 2,5 Felder neben der Instandsetzung
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var d := Vector2i(dx, dy)
					if b == Karte.KEINE or _lahm != Karte.KEINE or Vector2(d).length() < 1.9 or Vector2(d).length() > 2.5 or not _frei(b + d, FORMEN["heil"]):
						continue
					for f: Vector2i in FORMEN["heil"]:
						bot.baue(b + d + f, "wall")
					print("lahmer Turm: ", bot.baue(b + d, "turm"))
					_lahm = b + d
					_tuerme.append([_lahm, "heil"])   # Kamera nimmt ihn mit ins Bild


## Kuppel-Teil: Zitadelle aus 4×4 Erdwällen um einen Hof von 2×2 Feldern, Generator auf den oberen zwei.
func _zitadelle(nahe: Vector2i) -> void:
	var k: Karte = bot.spiel.karte
	var beste := Karte.KEINE
	var wert := INF
	var block: Array = []
	for dy in 4:
		for dx in 4:
			block.append(Vector2i(dx, dy))
	for y in range(1, Werte.ZEILEN - 4):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - 5):
			var c := Vector2i(x, y)
			if _frei(c, block) and Vector2(c - nahe).length() < wert:
				wert = Vector2(c - nahe).length()
				beste = c
	if beste == Karte.KEINE:
		print("kein Platz für die Zitadelle")
		return
	for d: Vector2i in block:
		if d.x in [0, 3] or d.y in [0, 3]:
			bot.baue(beste + d, "wall")
	_ringmauer = beste + Vector2i(0, 1)
	print("Generator: ", bot.baue(beste + Vector2i(1, 1), "turm"), " Kuppeln: ", k.kuppeln.size())
	_tuerme.append([beste + Vector2i(1, 1), "kuppel"])
	_tuerme.append([beste + Vector2i(2, 2), "kuppel"])


var _traeger_start := Vector2.ZERO
var _traeger = null           # Fahne: der Gegner, der zum Fahnenträger gemacht wird (Rolle "fahne")
var _ringmauer := Karte.KEINE
var _fabrik := Karte.KEINE
var _heiler := Karte.KEINE
var _lahm := Karte.KEINE


## Heil-Teil: Truppen am Heilturm verwunden und den Turm neben der Instandsetzung lahm halten.
func _verwunden() -> void:
	var s: Node = bot.spiel
	if _lahm != Karte.KEINE and s.karte.ausbau.get(_lahm, -1) == Karte.TURM and not s.karte.turm_lahm(_lahm):
		s.karte.turm_schaden[_lahm] = 99999.0
	if _heiler == Karte.KEINE:
		return
	for e in s.einheiten:
		if is_instance_valid(e) and e.leben >= e.max_leben and e.position.distance_to(s.karte.mitte(_heiler)) < 2.4 * Werte.ZELLE:
			e.leben = e.max_leben * 0.5


func _einheiten_nah() -> int:
	var s: Node = bot.spiel
	var n := 0
	for e in s.einheiten:
		if is_instance_valid(e) and _heiler != Karte.KEINE and e.position.distance_to(s.karte.mitte(_heiler)) < 2.4 * Werte.ZELLE:
			n += 1
	return n


## Zwei Stellungen 1,5 bis 2,3 Felder um den Turm `z` (Erdwall + Stellung); gibt ihre Zellen zurück.
func _stellungen(z: Vector2i) -> Array:
	var neu: Array = []
	if z == Karte.KEINE:
		return neu
	for d: Vector2i in [Vector2i(2, 1), Vector2i(-2, -1), Vector2i(1, -2), Vector2i(-1, 2), Vector2i(2, -1), Vector2i(-2, 1)]:
		if neu.size() >= 2:
			break
		if _frei(z + d, [Vector2i.ZERO]):
			bot.baue(z + d, "wall")
			if bot.baue(z + d, "stellung")["ok"]:
				neu.append(z + d)
	return neu


func _ziel() -> Vector2:
	var s: Node = bot.spiel
	var summe := Vector2.ZERO
	for t: Array in _tuerme:
		summe += s.karte.mitte(t[0])
	return summe / maxf(1.0, _tuerme.size())


func _kamera_nah() -> void:
	var s: Node = bot.spiel
	var p := _ziel()
	if teil == "fahne":
		if _traeger == null or not is_instance_valid(_traeger):
			return
		p = _traeger.position + Vector2(-60, 0)
	if s.hd != null:
		s.hd._tcx = p.x / Werte.ZELLE
		s.hd._tcz = p.y / Werte.ZELLE + 0.5
		s.hd.setze_zoom_anteil(0.85 if _tuerme.size() < 3 else 0.6)
	elif s.kamera_2d != null:
		s.kamera_2d._ziel_zoom = 1.3 if _tuerme.size() < 3 else 0.9
		s.kamera_2d.position = p


func _gegner_nah() -> int:
	var s: Node = bot.spiel
	var n := 0
	for g: Gegner in s.gegner:
		if not is_instance_valid(g):
			continue
		for t: Array in _tuerme:
			if g.position.distance_to(s.karte.mitte(t[0])) < 2.6 * Werte.ZELLE:
				n += 1
				break
	return n


func _process(_delta: float) -> bool:
	if not bot.bereit() and schritt == 0:
		return false
	_entpausen()
	if bot.spiel._sandbox_leiste != null:
		bot.spiel._sandbox_leiste.modulate.a = 0.0
	var s: Node = bot.spiel
	s.leben = 9999
	if teil == "heil" and schritt > 0:
		_verwunden()
	if warte > 0:
		warte -= 1
		return false
	match schritt:
		0:
			_aufbau()
			s.melde("", 0.0)
			_kamera_nah()
			warte = 20
			schritt = 10 if teil == "kuppel" else 1   # Kuppel braucht keine Welle
		10, 11:
			# Kuppel: 10 = Treffer (alle 3 Bilder ein abprallender Stein über main._prallt_ab), 11 = Bruch (Mauer weg)
			_kamera_nah()
			Engine.time_scale = Werte.SPIELTEMPO * 0.3
			var k: Array = s.karte.kuppeln[0] if not s.karte.kuppeln.is_empty() else []
			if schritt == 10 and not k.is_empty() and _folge % 2 == 0:
				var p: Vector2 = k[0] + Vector2.from_angle(randf() * TAU) * float(k[1]) * randf_range(0.2, 0.9)
				s._prallt_ab(p)
			var art := "treffer" if schritt == 10 else "bruch"
			root.get_viewport().get_texture().get_image().save_png(aus.path_join("kuppel_%s_%s_%02d.png" % [grafik, art, _folge]))
			_bilder += 1
			_folge += 1
			warte = 1
			if _folge >= BILDER:
				_folge = 0
				if schritt == 11:
					print("FERTIG %d Bilder in %s" % [_bilder, aus])
					quit()
					return false
				print("Mauer weg: ", bot.abreissen(_ringmauer), " Kuppeln: ", s.karte.kuppeln.size())
				schritt = 11
		1:
			print("Welle starten: ", bot.welle_starten())
			s._tempo_faktor = 2.0
			Engine.time_scale = Werte.SPIELTEMPO * 2.0
			if _seit == 0:
				_seit = Time.get_ticks_msec()
			schritt = 2
			warte = 30
		2:
			_kamera_nah()
			if Engine.get_process_frames() % 60 == 0:
				print("Phase %d, Welle %d, Gegner %d, nah %d, %.0f s" % [s.phase, s.welle, s.gegner.size(), _gegner_nah(), (Time.get_ticks_msec() - _seit) / 1000.0])
			var genug: bool = _gegner_nah() >= 4
			if teil == "funk":
				genug = s.phase != 0   # Funk braucht nur eine laufende Welle (Türme ticken nur dann)
			elif teil == "heil":
				genug = s.phase != 0 and _einheiten_nah() > 0
			elif teil == "fahne":
				# der zweite Gegner einer Welle wird Fahnenträger (Optik und Spur wie echt, nur das Bild bleibt)
				genug = false
				if s.phase != 0 and s.gegner.size() >= 4 and _traeger == null:
					_traeger = s.gegner[1]
					_traeger.rolle = "fahne"
					_traeger.leben = 99999.0
					_traeger_start = _traeger.position
					print("Fahnenträger: ", _traeger.name)
				if _traeger != null and is_instance_valid(_traeger) and _traeger.position.distance_to(_traeger_start) > 5.0 * Werte.ZELLE:
					genug = true
			if not genug and Time.get_ticks_msec() - _seit < 90000:
				if s.phase == 0:
					schritt = 1
				return false
			s._tempo_faktor = 1.0
			Engine.time_scale = Werte.SPIELTEMPO
			print("Gegner nah: ", _gegner_nah())
			_seit = Time.get_ticks_msec()
			schritt = 3
		3:
			# auf eine frische Welle der nächsten Art warten, dann in Zeitlupe eine Bildfolge
			_kamera_nah()
			var arten: Array = ARTEN.get(teil, [])
			if _art >= arten.size():
				print("FERTIG %d Bilder in %s" % [_bilder, aus])
				quit()
				return false
			var frisch := teil == "fahne"
			for r: Array in s.effekte._ringe:
				if str(r[5]) == arten[_art] and float(r[3]) < 0.1:
					frisch = true
			print("Aufnahme %s: %s" % [arten[_art], "frisch" if frisch else "warte"]) if frisch else null
			if not frisch and Time.get_ticks_msec() - _seit < 60000:
				return false
			Engine.time_scale = Werte.SPIELTEMPO * 0.3
			_folge = 0
			schritt = 4
		4:
			var pfad := aus.path_join("%s_%s_%s_%02d.png" % [teil, grafik, ARTEN[teil][_art], _folge])
			root.get_viewport().get_texture().get_image().save_png(pfad)
			_bilder += 1
			_folge += 1
			warte = ABSTAND
			if _folge >= BILDER:
				_art += 1
				Engine.time_scale = Werte.SPIELTEMPO
				_seit = Time.get_ticks_msec()
				schritt = 3
	return false


const ARTEN := {"frost": ["frostpuls", "schockfrost"], "funk": ["funkpuls"], "heil": ["heilaura", "funken"], "fahne": ["spur"], "einschlag": ["splitter", "druckring"]}
var _art := 0
var _folge := 0
