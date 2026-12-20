class_name BefehlFrontumbau
extends RefCounted
## Befehl 24 – Sonde 7 baut die gefallene Front neu (`o24.front`), einmal je Lauf. Dazu fällt hier jedes neue Lager des
## Technoclan sichtbar vom Himmel.
##
## Vorderes Drittel: die Strecke vom Myriaden-HQ bis zum Rand des Schilds in drei gleiche Teile, der Teil am HQ ist vorn.
## Eine Fabrik gehört dazu, wenn ihr Lager (Order24.LAGER_RADIUS) hineinreicht.
##
## Ablauf: Reste der alten Lager und Trümmer verschwinden → alle Erdwälle der Front fallen neu, vom Schild her nach vorn →
## ein kompakter Block aus zwei Fabriken (BLOCK) fällt Teil für Teil, seine Besatzung beamt auf die Stellungen. Jeder
## Einschlagsort ist MARKE_SEK vorher markiert. Die Zufluchten im vorderen Drittel gehen dabei verloren.

## f Fabrik · s Stellung · g Geschützturm mit drei Stützen t · h Heilturm mit zwei Stützen d (schräg). Links ist vorn.
## Wege hinein: das Tor in der Mitte der Vorderseite, oben und unten neben den Türmen, hinten.
const BLOCK: Array[String] = [
	"t...s.s.",
	"gt.f....",
	"t......d",
	"..ss..h.",
	"t....d..",
	"gt.f..s.",
	"t...s.s.",
]
const MARKE_SEK := 1.6           # so lange vorher liegt der Ring am Boden …
const RAEUM_TAKT := 0.05         # alle so viele Sekunden verschwindet ein Rest
const WALL_AB := 1.2             # ab hier werden die ersten Wälle markiert …
const WALL_SEK := 4.0            # … so lange läuft ihre Welle von hinten nach vorn
const TEIL_TAKT := 0.45          # Abstand zwischen zwei Teilen des Blocks bzw. eines neuen Lagers
const BESATZUNG_SEK := 0.5       # so lange nach ihrer Stellung beamt die Besatzung hinein
const DAUER := 16.0              # so viel Zeit muss vor dem Rückzug zum nächsten Boss bleiben
const BRAKK_ABSTAND := 6.0       # Felder zwischen Brakk und dem Block
const HQ_ABSTAND := 5.0          # … und zwischen Myriaden-HQ und Block
const FABRIK_ABSTAND := 4.0      # … und zwischen zwei Fabriken
const PLATZ_WARTEN := 20.0       # so lange wartet der Umbau auf BRAKK_ABSTAND, dann nimmt er den fernsten Platz
const FARBE := Color("ff9a3d")

var o24: Order24
var spiel: Node
var fertig := false               # der Umbau dieses Laufs ist durch
var begonnen := -1.0              # o24.zeit beim Beginn (-1 = noch nicht)
var block := Rect2i()             # Lage des neuen Blocks
var fabriken: Array[Vector2i] = []# seine Fabriken
var waelle := {}                  # Erdwälle der Front, wie sie zu Beginn standen
var geoeffnet: Array[Vector2i] = []# davon nach dem Umbau wieder geöffnet, weil sonst eine Tasche bliebe
var start_fabriken: Array[Vector2i] = []
var protokoll: Array = []         # Prüfung: {"was", "t", …}
var _reste := {}                  # Fabrik der Front -> Felder ihrer Stellungen und Türme
var _gemerkt := false
var _bereit := false
var _raeumen: Array[Vector2i] = []
var _plan: Array = []             # fällt: {"art", "zellen", "ab" (Beginn der Marke), "lager", "gemeldet"}
var _besatzung: Array = []        # {"z", "ab"}
var _danach: Array[Callable] = [] # am Ende, je Bild eines (Wege rechnen)
var _umzug: Array = []            # Fabriken, die im Block aufgehen: {"fabrik", "leben", "name"}
var _marken := {}                 # Feld -> Node3D (null ohne 3D-Ansicht)
var _t := 0.0
var _takt := 0.0
var _raeum_takt := 0.0
var _platz_t := 0.0
var _ruhe_bis := -1.0
static var _ring: TorusMesh = null
static var _scheibe: CylinderMesh = null


func _init(e: Order24) -> void:
	o24 = e


func _karte() -> Karte:
	return o24.karte


func _kp() -> BrakkKampfplatz:
	return o24.herausforderer.kampfplatz


# ------------------------------------------------------------------ Drittel

## Länge der Strecke vom Myriaden-HQ bis zum Rand des Schilds (Felder).
func laenge() -> float:
	return o24.schild_mitten[0].distance_to(_karte().mitte(Werte.ANGRIFFS_ZELLE)) / Werte.ZELLE - Order24.SCHILD_RADIUS


## Wie weit liegt der Punkt auf dieser Strecke (Felder ab dem HQ)?
func strecke(p: Vector2) -> float:
	var a := _karte().mitte(Werte.ANGRIFFS_ZELLE)
	return (p - a).dot((o24.schild_mitten[0] - a).normalized()) / Werte.ZELLE


## 0 = vorderes, 1 = mittleres, 2 = hinteres Drittel.
func drittel(p: Vector2) -> int:
	return clampi(floori(strecke(p) * 3.0 / laenge()), 0, 2)


## Gehört das Feld zur Front (vorderes Drittel samt den Lagern, die hineinreichen)?
func in_front(z: Vector2i) -> bool:
	return drittel(_karte().mitte(z)) == 0 or start_fabriken.any(func(f: Vector2i) -> bool: return _nah(f, z))


func _nah(f: Vector2i, z: Vector2i) -> bool:
	return maxi(absi(f.x - z.x), absi(f.y - z.y)) <= Order24.LAGER_RADIUS


## Beim Aufbau der Karte, bevor die Lager kommen: welche Erdwälle gehören zur Formation?
func waelle_merken() -> void:
	_gemerkt = true
	for z: Vector2i in _karte().feld:
		if _karte().feld[z] == Karte.WALL:
			waelle[z] = true


## Im ersten Bild des Laufs: Fabriken der Front und was zu ihren Lagern gehört.
func _anfang() -> void:
	_bereit = true
	spiel = o24.spiel
	var karte := _karte()
	for f: Vector2i in o24.fabrik_hp:
		if strecke(karte.mitte(f)) - Order24.LAGER_RADIUS < laenge() / 3.0:
			start_fabriken.append(f)
			_reste[f] = []
	if not _gemerkt:
		waelle_merken()
	for z: Vector2i in waelle.keys():
		if karte.inhalt(z) != Karte.WALL or not in_front(z):   # beim Aufbau wieder geöffnet oder nicht vorn
			waelle.erase(z)
	for s: Vector2i in karte.ausbau:
		if karte.ausbau[s] != Karte.STELLUNG and karte.ausbau[s] != Karte.TURM:
			continue
		for f: Vector2i in start_fabriken:
			if _nah(f, s):
				(_reste[f] as Array).append(s)
				(_reste[f] as Array).append_array(karte.stuetzen.get(s, []))
				break


# ------------------------------------------------------------------ Auslöser

## Je Bild. `gesperrt`: der Fahrplan ruht (Duell).
func weiter(dt: float, gesperrt: bool) -> void:
	if o24.arena != null:
		return
	if not _bereit:
		_anfang()
	if gesperrt or o24.herausforderer.laeuft():
		_ruhe_bis = o24.zeit + o24.wf("boss_ruhe_sek")
		return
	if not _laeuft():
		if begonnen >= 0.0:
			return
		_takt -= dt
		if _takt > 0.0:
			return
		_takt = 0.5
		if faellig():
			_platz_t += 0.5
			var platz := platz_suchen(BRAKK_ABSTAND)
			if platz == Karte.KEINE and _platz_t > PLATZ_WARTEN:
				platz = platz_suchen(0.0)
			if platz != Karte.KEINE:
				beginnen(platz)
			elif _platz_t > PLATZ_WARTEN:
				_takt = 3.0   # kein Platz auf dieser Karte: selten nachsehen
		return
	_schritt(dt)


func _laeuft() -> bool:
	return not (_raeumen.is_empty() and _plan.is_empty() and _besatzung.is_empty() and _danach.is_empty())


## Darf jetzt etwas fallen? Nicht im Duell, nicht in der Ruhe danach, nicht beim Rückzug vor einem Boss oder so knapp
## davor, dass er hineinfiele.
func frei() -> bool:
	var h := o24.herausforderer
	var bis := h.plan.bereit_ab() - o24.zeit
	return not _laeuft() and (o24.zuflucht == null or o24.zuflucht._fall.is_empty()) and not h.laeuft() and not h.sperrt() and not h.plan.bereit and _kp().zustand == "aus" \
		and o24.zeit >= _ruhe_bis and not (bis >= 0.0 and bis < DAUER)


## Anteil der Fabriken, die zu Beginn in der Front standen und gefallen sind (0..1).
func gefallen() -> float:
	return float(start_fabriken.filter(func(f: Vector2i) -> bool: return not o24.fabrik_hp.has(f)).size()) / maxf(1.0, start_fabriken.size())


func faellig() -> bool:
	if begonnen >= 0.0 or o24.zeit < o24.wf("umbau_ab") or not frei():
		return false
	return o24.zeit >= o24.wf("umbau_spaet") or (not start_fabriken.is_empty() and gefallen() * 100.0 >= o24.wf("umbau_anteil"))


# ------------------------------------------------------------------ Lage des Blocks

## Die Teile des Blocks mit der linken oberen Ecke `ecke`: [Art, Felder], je Fabrik erst sie, dann was bei ihr steht.
func teile(ecke: Vector2i) -> Array:
	var gespiegelt := _karte().basis.x < Werte.ANGRIFFS_ZELLE.x
	var punkte := {}
	for y in BLOCK.size():
		for x in BLOCK[y].length():
			if BLOCK[y][x] != ".":
				punkte[ecke + Vector2i(BLOCK[y].length() - 1 - x if gespiegelt else x, y)] = BLOCK[y][x]
	var aus: Array = []
	for z: Vector2i in punkte:
		match str(punkte[z]):
			"f":
				aus.append(["fabrik", [z]])
			"s":
				aus.append(["stellung", [z]])
			"g":
				aus.append(["turm", [z] + [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].map(func(d: Vector2i) -> Vector2i: return z + d).filter(func(n: Vector2i) -> bool: return punkte.get(n, "") == "t")])
			"h":
				aus.append(["heil", [z] + [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)].map(func(d: Vector2i) -> Vector2i: return z + d).filter(func(n: Vector2i) -> bool: return punkte.get(n, "") == "d")])
	var mitte := ecke.y + BLOCK.size() / 2
	var rang := func(t: Array) -> int:
		return (0 if (t[1][0] as Vector2i).y < mitte else 100) + ["fabrik", "turm", "stellung", "heil"].find(t[0]) * 10
	aus.sort_custom(func(a: Array, b: Array) -> bool: return rang.call(a) < rang.call(b))
	return aus


## Beste Ecke für den Block, KEINE = kein Platz mit diesem Abstand zu Brakk. Gesucht: um die Grenze zum mittleren
## Drittel, auf dem Weg vom Myriaden-HQ zum Schild. Bei `abstand` 0 zählt nur noch, dass er weit von Brakk liegt.
func platz_suchen(abstand: float) -> Vector2i:
	var karte := _karte()
	var groesse := Vector2i(BLOCK[0].length(), BLOCK.size())
	var hq := o24.hq_mitte()
	var brakk := _kp()._fuss()
	var weg := karte.einheiten_weg(o24._freies_feld_bei(hq + Vector2(2 * Werte.ZELLE, 0), Werte.ANGRIFFS_ZELLE), _feld_im_schild())
	var beste := INF
	var ecke := Karte.KEINE
	for y in Werte.ZEILEN - groesse.y + 1:
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN - groesse.x + 1):
			var r := Rect2i(Vector2i(x, y), groesse)
			var weit := _abstand(r, brakk)
			if weit < abstand or _abstand(r, hq) < HQ_ABSTAND or not _passt(r):
				continue
			var m := karte.mitte(r.position) + Vector2(r.size - Vector2i.ONE) * 0.5 * Werte.ZELLE
			var wert := absf(strecke(m) - laenge() / 3.0)
			wert -= 0.5 * minf(8.0, weg.filter(func(z: Vector2i) -> bool: return r.grow(2).has_point(z)).size())
			if abstand <= 0.0:
				wert -= 10.0 * weit
			if wert < beste:
				beste = wert
				ecke = r.position
	return ecke


func _abstand(r: Rect2i, p: Vector2) -> float:
	var a := _karte().mitte(r.position)
	var b := _karte().mitte(r.end - Vector2i.ONE)
	return p.distance_to(p.clamp(a, b)) / Werte.ZELLE


func _passt(r: Rect2i) -> bool:
	var karte := _karte()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var z := Vector2i(x, y)
			if o24._im_schild(karte.mitte(z)) or karte.ist_basis(z) or _bleibt_zuflucht(z) or (o24.fabrik_hp.has(z) and (o24.lahm.has(z) or not start_fabriken.has(z))):
				return false
			if karte.ausbau.get(z, Karte.FREI) != Karte.FREI:   # ein Lager, das außerhalb weiterbesteht, wird nicht zerschnitten
				var f := o24.lager_von(z)
				if f != Karte.KEINE and not r.has_point(f):
					return false
	for t: Array in teile(r.position):
		for z: Vector2i in t[1]:
			if karte.gelaende.has(z) or karte.sperre.has(z) or karte.checkpoints.has(z) or Werte.BODEN_UNBEBAUBAR.has(str(karte.boden.get(z, ""))):
				return false
		if t[0] == "fabrik" and o24.spiel.fabriken.keys().any(func(f: Vector2i) -> bool: return not r.has_point(f) and Vector2(f - (t[1][0] as Vector2i)).length() < FABRIK_ABSTAND):
			return false
	return true


## Feld (oder Ring) einer Zuflucht, die stehen bleibt?
func _bleibt_zuflucht(z: Vector2i) -> bool:
	if o24.zuflucht == null:
		return false
	return o24.zuflucht.orte.any(func(ort: Dictionary) -> bool:
		return not zuflucht_vorn(ort) and ((ort["rechteck"] as Rect2i).grow(1).has_point(z) or (ort["eingang"] as Vector2i).distance_to(z) < 1.5))


func zuflucht_vorn(ort: Dictionary) -> bool:
	var r: Rect2i = ort["rechteck"]
	return not bool(ort["verloren"]) and drittel(_karte().mitte(r.position) + Vector2(r.size - Vector2i.ONE) * 0.5 * Werte.ZELLE) == 0


# ------------------------------------------------------------------ Umbau

func beginnen(ecke: Vector2i) -> void:
	var karte := _karte()
	begonnen = o24.zeit
	_t = 0.0
	_raeum_takt = 0.0
	block = Rect2i(ecke, Vector2i(BLOCK[0].length(), BLOCK.size()))
	protokoll.append({"was": "beginn", "t": o24.zeit, "block": block, "gefallen": gefallen()})
	# räumen: Trümmer, Reste gefallener Lager, alles im Feld des Blocks
	var weg := {}
	for f: Vector2i in start_fabriken:
		if not o24.fabrik_hp.has(f):
			for z: Vector2i in _reste[f]:
				if karte.feld.has(z) and o24.lager_von(z) == Karte.KEINE:
					weg[z] = true
	for z: Vector2i in karte.feld:
		if block.has_point(z):
			weg[z] = true
	_raeumen.assign(weg.keys())
	_truemmer_weg()
	# Erdwälle: was zu Beginn stand, dazu die geschlossenen Zufluchten
	var neu := {}
	for z: Vector2i in waelle:
		if block.has_point(z):
			continue
		if karte.inhalt(z) == Karte.WALL and not weg.has(z):
			karte.leben[z] = karte.max_leben(Karte.WALL)
		else:
			neu[z] = true
	if o24.zuflucht != null:
		for ort: Dictionary in o24.zuflucht.schliessen(zuflucht_vorn):
			for z: Vector2i in (ort["felder"] as Array) + [ort["eingang"]]:
				if not block.has_point(z):
					neu[z] = true
	for z: Vector2i in o24.gesprengt.keys():
		if in_front(z) or block.has_point(z):
			o24.gesprengt.erase(z)
	var reihe: Array = neu.keys()
	reihe.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return strecke(karte.mitte(a)) > strecke(karte.mitte(b)))   # vom Schild her
	for i in reihe.size():
		_plan.append({"art": "wall", "zellen": [reihe[i]], "ab": WALL_AB + WALL_SEK * i / maxf(1.0, reihe.size())})
	var ab := WALL_AB + WALL_SEK
	for t: Array in teile(ecke):
		_plan.append({"art": t[0], "zellen": t[1], "ab": ab})
		ab += TEIL_TAKT
		if t[0] == "fabrik":
			fabriken.append(t[1][0])
	spiel._einblendung.banner(Sprache.t("SONDE 7 BAUT DIE FRONT NEU"), Sprache.t("Zuflucht nur noch in der Mitte") if o24.zuflucht != null and o24.zuflucht.orte.any(func(ort: Dictionary) -> bool: return not bool(ort["verloren"])) else Sprache.t("Achte auf die Ringe am Boden"), FARBE)
	Ton.spiele(spiel, "funkspruch")
	if gefallen() > 0.0:
		o24.funkwerk.melde("front")
	print("ORDER24 Umbau der Front bei %.0f s: Block %s, %d Reste, %d Erdwälle" % [o24.zeit, str(block), _raeumen.size(), reihe.size()])


## Trümmer gefallener Fabriken beamen fort.
func _truemmer_weg() -> void:
	for i in range(o24.truemmer.size() - 1, -1, -1):
		var z: Vector2i = o24.truemmer[i]
		if not in_front(z) and not block.has_point(z):
			continue
		beam(_karte().mitte(z))
		o24.truemmer.remove_at(i)
		if i < o24._truemmer3d.size():
			(o24._truemmer3d[i] as Node).queue_free()
			o24._truemmer3d.remove_at(i)


func beam(p: Vector2) -> void:
	var hd: HdAnsicht = o24.spiel.hd
	o24.spiel.effekte.flaeche(p, Werte.ZELLE * 0.6, Order24.TECHNO_FARBE)
	Ton.am_ort(o24.spiel, Befehl24Objekte.beam_klang(), p)
	if hd == null:
		return
	var saeule := o24._kasten3d(hd, Vector3(0.35, 5.0, 0.35), Order24.TECHNO_FARBE, _kp()._zu3d(p, 2.5))
	var tw := saeule.create_tween()
	tw.tween_property(saeule.material_override, "albedo_color:a", 0.0, 0.6)
	tw.tween_callback(saeule.queue_free)


func _raeume(z: Vector2i) -> void:
	var karte := _karte()
	if o24.fabrik_hp.has(z):   # steht noch: sie geht im Block auf
		_umzug.append({"fabrik": spiel.fabriken[z], "leben": o24.fabrik_hp[z], "name": o24.lager_name(z)})
		if o24._rueck3d.has(z):
			(o24._rueck3d[z] as Node).queue_free()
			o24._rueck3d.erase(z)
	if karte.feld.has(z):
		_kp()._raeume({"z": z, "fabrik": spiel.fabriken.get(z, null)}, true)


# ------------------------------------------------------------------ Neues Lager

## Ein einzelnes Lager fällt: `felder` = [[Art, Felder], …], die Fabrik zuerst.
func lager_abwerfen(felder: Array) -> void:
	_t = 0.0
	for i in felder.size():
		_plan.append({"art": felder[i][0], "zellen": felder[i][1], "ab": TEIL_TAKT * i, "lager": true})


# ------------------------------------------------------------------ Ablauf

func _schritt(dt: float) -> void:
	_t += dt
	var karte := _karte()
	karte.weg_sammeln(true)
	var gebaut := false
	_raeum_takt -= dt
	while not _raeumen.is_empty() and _raeum_takt <= 0.0:
		_raeum_takt += RAEUM_TAKT
		_raeume(_raeumen.pop_front())
		gebaut = true
	var noch: Array = []
	for f: Dictionary in _plan:
		var s := _t - float(f["ab"])
		if s < 0.0 or (s >= MARKE_SEK and _raeumen.has((f["zellen"] as Array)[0])):
			noch.append(f)
			continue
		if not f.has("gemeldet"):
			f["gemeldet"] = true
			protokoll.append({"was": "marke", "t": _t, "zellen": f["zellen"]})
		if s < MARKE_SEK:
			_marke(f, s)
			noch.append(f)
			continue
		_einschlag(f)
		gebaut = true
	_plan = noch
	if gebaut:
		karte.pruefe_stuetzen()
		karte.weg_sammeln(false)
	else:
		karte._weg_gesammelt = false
	for b: Dictionary in _besatzung.duplicate():
		if _t >= float(b["ab"]):
			_besatzung.erase(b)
			_besetzen(b["z"])
	if _raeumen.is_empty() and _plan.is_empty() and _besatzung.is_empty() and not _danach.is_empty():
		(_danach.pop_front() as Callable).call()


## Ring und wachsender Schatten am Boden, zuletzt der fallende Block selbst.
func _marke(f: Dictionary, s: float) -> void:
	var hd: HdAnsicht = spiel.hd
	var rest := MARKE_SEK - s
	for z: Vector2i in f["zellen"]:
		if not _marken.has(z):
			_marken[z] = _marke_neu(hd, z) if hd != null else null
		var m: Node3D = _marken[z]
		if m != null:
			(m.get_child(0) as Node3D).scale = Vector3.ONE * (1.0 + 0.5 * rest / MARKE_SEK)
			(m.get_child(1) as Node3D).scale = Vector3.ONE * maxf(0.05, s / MARKE_SEK)
		if rest <= Werte.KAMPFPLATZ_SCHATTEN_SEK:
			_kp()._fallen_bild(z, 1.0 - rest / Werte.KAMPFPLATZ_SCHATTEN_SEK, f["art"] == "fabrik")
	if f["art"] == "fabrik" and hd != null and rest <= 0.3 and not f.has("duese"):
		f["duese"] = true   # Landedüse
		Befehl24Objekte.funken(hd, _kp()._zu3d(_karte().mitte((f["zellen"] as Array)[0]), 0.2), FARBE, 2.5)


func _marke_neu(hd: HdAnsicht, z: Vector2i) -> Node3D:
	if _ring == null:
		_ring = TorusMesh.new()
		_ring.inner_radius = 0.46
		_ring.outer_radius = 0.54
		_ring.rings = 24
		_ring.ring_segments = 4
		_scheibe = CylinderMesh.new()
		_scheibe.top_radius = 0.45
		_scheibe.bottom_radius = 0.45
		_scheibe.height = 0.02
	var kn := Node3D.new()
	hd.add_child(kn)
	kn.position = _kp()._zu3d(_karte().mitte(z), 0.05)
	for teil: Array in [[_ring, FARBE, 0.9], [_scheibe, Color.BLACK, 0.45]]:
		var m := MeshInstance3D.new()
		m.mesh = teil[0]
		m.material_override = o24._leucht(teil[1], teil[2])
		kn.add_child(m)
	return kn


func _einschlag(f: Dictionary) -> void:
	var karte := _karte()
	var zellen: Array = f["zellen"]
	var haupt: Vector2i = zellen[0]
	var p := karte.mitte(haupt)
	protokoll.append({"was": "einschlag", "t": _t, "art": f["art"], "zellen": zellen})
	for z: Vector2i in zellen:
		_platz_machen(z, zellen)
	for z: Vector2i in zellen:
		if _marken.get(z) != null:
			(_marken[z] as Node).queue_free()
		_marken.erase(z)
		_kp()._fallend_weg(z, true)
		if f["art"] != "fabrik" and karte.ist_frei(z) and not karte.ist_basis(z) and not karte.checkpoints.has(z):
			karte.setze(z, Karte.WALL)
	match str(f["art"]):
		"fabrik":
			_fabrik(haupt, f.has("lager"))
		"turm":
			if karte.inhalt(haupt) == Karte.WALL and karte.freie_stuetzen(haupt).size() >= 3:
				karte.baue_aus(haupt, Karte.TURM, "geschuetz")
				o24.kern[haupt] = o24.wf("kern_leben")
		"heil":
			if karte.inhalt(haupt) == Karte.WALL and karte._diagonal_paar(haupt).size() == 2:
				karte.baue_aus(haupt, Karte.TURM, "heil")
				karte.turm_stufe[haupt] = 3
				karte.turm_faehigkeit[haupt] = "instand"
				o24.kern[haupt] = o24.wf("kern_leben")
		"stellung":
			if karte.inhalt(haupt) == Karte.WALL:
				karte.baue_aus(haupt, Karte.STELLUNG)
				_besatzung.append({"z": haupt, "ab": _t + BESATZUNG_SEK})
	for z: Vector2i in zellen:
		if karte.feld.has(z):
			karte.fest[z] = true
	spiel.effekte.flaeche(p, Werte.ZELLE * 0.8, BrakkKampfplatz.STAUB)
	Ton.am_ort(spiel, "tf-earth", p)
	_kp()._ruetteln(p, 0.08)
	if f["art"] == "fabrik":
		spiel.effekte.welle(p, Werte.ZELLE * 2.0, BrakkKampfplatz.STAUB, "staub", 0.7)
		Ton.am_ort(spiel, "hit-boom", p)
		_kp()._ruetteln(p, 0.2)


func _fabrik(z: Vector2i, einzeln: bool) -> void:
	var stufe := 2 if o24.plan_zeit() >= o24.wf("stufe2_ab") else 1
	if not o24._setze_fabrik(z, Werte.ALARM_TRUPPEN.pick_random(), stufe):
		return
	o24.fabrik_hp[z] = o24.wf("fabrik_leben")
	if not _umzug.is_empty():   # eine stehende Fabrik zieht hierher um, so wie sie war
		var u: Dictionary = _umzug.pop_front()
		spiel.fabriken[z] = u["fabrik"]
		_karte().fabrik_typ[z] = str((u["fabrik"] as Dictionary)["typ"])
		_karte().fabrik_stufe[z] = int((u["fabrik"] as Dictionary)["stufe"])
		o24.fabrik_hp[z] = u["leben"]
		o24._lager_namen[z] = u["name"]
		for e: Variant in (u["fabrik"] as Dictionary)["einheiten"]:
			if is_instance_valid(e):
				(e as Einheit).fabrik_zelle = z
	else:
		o24.lager_name(z)
	o24.rueckseite[z] = o24._rueck_feld(z)
	if _danach.is_empty():
		_danach.append(_wege_oeffnen.bind(einzeln))
	_danach.append(func() -> void:
		if o24.fabrik_hp.has(z):
			o24.rueckseite[z] = o24._rueck_feld(z)
			o24.routen[z] = o24._streifenweg(z))


## Die Besatzung beamt auf ihre Stellung.
func _besetzen(s: Vector2i) -> void:
	var karte := _karte()
	var f := o24.lager_von(s)
	if f == Karte.KEINE or not spiel.fabriken.has(f) or o24.lahm.has(f) or karte.ausbau.get(s, Karte.FREI) != Karte.STELLUNG or is_instance_valid(karte.posten.get(s)):
		return
	var fb: Dictionary = spiel.fabriken[f]
	if (fb["einheiten"] as Array).size() >= o24.truppen_limit(f):
		return
	var e := o24._neue_truppe(str(fb["typ"]), f, int(fb["stufe"]))
	if e.posten_zelle != Karte.KEINE and karte.posten.get(e.posten_zelle) == e:
		karte.posten.erase(e.posten_zelle)   # start() hat ihr schon eine Stellung gesucht
	(fb["einheiten"] as Array).append(e)
	e._punkte.clear()
	e.zustand = Einheit.Zustand.AUF_POSTEN
	e.posten_zelle = s
	karte.posten[s] = e
	e.position = karte.mitte(s) + Vector2(0, -12)
	beam(karte.mitte(s))


## Alles steht: Die Truppen des neuen Aufbaus kommen zum Schild, und keine Fläche bleibt abgeschlossen. Ein neues Lager
## öffnet Wege wie beim Aufbau der Karte, nach dem Umbau fallen dafür nur Erdwälle, ohne die eine Tasche bliebe.
func _wege_oeffnen(einzeln: bool) -> void:
	var karte := _karte()
	if einzeln:
		o24._wege_freimachen()
		spiel.melde(Sprache.t("Der Technoclan hat eine neue Fabrik errichtet."), 3.0)
		return
	var ziel := _feld_im_schild()
	for runde in 12:
		var tasche := o24._tasche(ziel)
		if tasche.is_empty():
			break
		var vorher: Array = karte.feld.keys()
		if o24._oeffne_weg(tasche, ziel, {}) == 0:
			break
		for z: Vector2i in vorher:
			if not karte.feld.has(z):
				geoeffnet.append(z)
		karte.aktualisiere_pfad()
	fertig = true
	protokoll.append({"was": "fertig", "t": _t})


func _feld_im_schild() -> Vector2i:
	return o24.startfeld(o24.schild_mitten[0])


# ------------------------------------------------------------------ Wer darunter steht

## Brakk wird weggestoßen und nimmt etwas Schaden (nie tödlich), Truppen treten beiseite, was dort liegt, rutscht mit.
func _platz_machen(z: Vector2i, zellen: Array) -> void:
	var karte := _karte()
	var k: Kommandant = spiel.kommandant
	if k != null and not k.gefallen and not (k.oben and karte.feld.has(z)) and karte.zelle_bei(_kp()._fuss()) == z:
		var schaden := minf(k.max_leben * o24.wf("umbau_treffer") / 100.0, k.leben - 1.0)
		k.leben = maxf(1.0, k.leben - maxf(0.0, schaden))
		k._treffer = 0.08
		_kp()._brakk_versetzen(karte.mitte(_frei_nahe(z, zellen)), false)
		_kp()._ruetteln(karte.mitte(z), 0.4)
		protokoll.append({"was": "brakk_getroffen", "t": _t, "schaden": schaden})
	for x: Variant in spiel.einheiten:
		if is_instance_valid(x) and x != k and (x as Einheit).zustand == Einheit.Zustand.BODEN and karte.zelle_bei((x as Einheit).position) == z:
			(x as Einheit).position = karte.mitte(_frei_nahe(z, zellen))
			(x as Einheit)._punkte.clear()
	for l: Dictionary in o24.beute_boden + o24.ladungen_boden:
		if karte.zelle_bei(l["pos"]) == z:
			l["pos"] = karte.mitte(_frei_nahe(z, zellen))
			_knoten_neu(l)
	for m: Dictionary in o24.medkits:
		if m["zelle"] == z:
			m["zelle"] = _frei_nahe(z, zellen)
			_knoten_neu(m)


func _knoten_neu(d: Dictionary) -> void:
	if d["knoten"] != null and is_instance_valid(d["knoten"]):
		(d["knoten"] as Node).queue_free()
	d["knoten"] = null


## Das nächste freie Feld, auf das gerade nichts fällt.
func _frei_nahe(z: Vector2i, zellen: Array) -> Vector2i:
	var karte := _karte()
	var bestes := Karte.KEINE
	var weit := INF
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var n := z + Vector2i(dx, dy)
			var d := Vector2(dx, dy).length()
			if d < weit and not zellen.has(n) and not _marken.has(n) and karte.in_karte(n) and n.x >= Werte.ZONE_SPALTEN and karte.ist_begehbar(n) and karte.ist_frei(n):
				weit = d
				bestes = n
	return bestes if bestes != Karte.KEINE else o24._freies_feld_bei(karte.mitte(z), z)
