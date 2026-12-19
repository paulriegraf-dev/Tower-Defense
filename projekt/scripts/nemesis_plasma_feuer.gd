class_name NemesisPlasmaFeuer
extends RefCounted
## Feuer des Plasmawerfers (Teil von nemesis_boss_plasma.gd):
##  - Brandwurf: Beim Losrennen wirft er gleichzeitig drei Brandgeschosse nach vorn und drei hinter sich. Vorn landet eins
##    auf Brakks Platz, zwei säumen die Bahn; offen bleiben Brakks Seiten und die Flanken des Bosses. Der Brandfächer
##    (Phase 2) schießt nach vorn und wirft dabei ebenso nach hinten.
##  - Gel brennt: Liegt ein Brandfeld an einer Gelfläche, glimmt sie kurz auf und brennt dann ganz.
##  - Kronenglut: Steht Brakk zu lange auf einer Krone, glühen die Wallfelder um ihn auf und brennen danach. Das läuft
##    neben seinen Angriffen her, oben ist deshalb immer nach BOSS_PLASMA_KRONE_SEK + BOSS_PLASMA_KRONENGLUT_ANSAGE Schluss.

const ORANGE := Color("ff8a3d")

var boss: NemesisBossPlasma
var oben_t := 0.0            # so lange war Brakk oben (s); läuft unten nur langsam zurück
var zellen: Array = []       # glühende und brennende Wallfelder {"z", "p", "glueht", "brennt", "bild", "stoff", "flamme"}
var spuren := 0              # Zählung: geworfene Brandgeschosse der Spur
var _glut_in := 0.0
var _flammen: Array = []     # Flammenbilder der Brandfelder {"brand", "bilder"}


func _init(b: NemesisBossPlasma) -> void:
	boss = b


func weiter(dt: float, k: Kommandant) -> void:
	_krone(dt, k)
	_gel_brennt(dt)
	_flammen_weiter()


# ------------------------------------------------------------------ Brandspur

## `vorn`: auch nach vorn werfen (der Brandfächer schießt dort schon selbst).
func spur(vorn: bool) -> void:
	var h := boss.h
	var e := h.einheit
	var k := boss._brakk()
	var d := e.position.distance_to(k.position)
	var zu := (k.position - e.position).normalized() if d > 1.0 else Vector2.LEFT
	var mitte := (Werte.BOSS_PLASMA_SPUR_ZAHL - 1) * 0.5
	var hinten: Array = []
	var voraus: Array = []
	for i in Werte.BOSS_PLASMA_SPUR_ZAHL:
		var seite := float(i) - mitte
		var p := _im_platz(e.position - zu.rotated(deg_to_rad(Werte.BOSS_PLASMA_SPUR_FAECHER * seite)) * Werte.BOSS_PLASMA_SPUR_WEIT * Werte.ZELLE)
		if p.distance_to(k.position) >= (Werte.BOSS_PLASMA_BRAND_RADIUS + Werte.BOSS_PLASMA_SPUR_FREI) * Werte.ZELLE:   # die hinteren nie neben Brakk
			hinten.append(p)
		if vorn:
			var weit := d if seite == 0.0 else minf(d, Werte.BOSS_PLASMA_VORN_WEIT * Werte.ZELLE)
			voraus.append(_im_platz(e.position + zu.rotated(deg_to_rad(Werte.BOSS_PLASMA_VORN_FAECHER * seite)) * weit))
	for p: Vector2 in hinten + voraus:
		boss.bg.wurf(e.position, p, boss._bg(Werte.BOSS_PLASMA_SPUR_FLUG), Werte.BOSS_PLASMA_BRAND_RADIUS * Werte.ZELLE, 0.0, 0.0, 0.0, h.quelle(), false)
		h._treffbereich(p, Werte.BOSS_PLASMA_BRAND_RADIUS, Werte.BOSS_PLASMA_SPUR_FLUG)
		boss.bg.spaeter(boss._bg(Werte.BOSS_PLASMA_SPUR_FLUG), lege.bind(p))
	spuren += hinten.size() + voraus.size()
	Ton.am_ort(boss.spiel, "tc-grenade", e.position, "tc-plasma")
	boss._protokoll("brandspur", {"orte": hinten, "vorn": voraus, "von": e.position, "brakk": k.position, "ansage": Werte.BOSS_PLASMA_SPUR_FLUG})


func _im_platz(p: Vector2) -> Vector2:
	if not boss.h.kampfplatz.aktiv():
		return p
	var platz := boss.h.kampfplatz.rechteck.grow(-0.6 * Werte.ZELLE)
	return p.clamp(platz.position, platz.end)


func brand() -> Dictionary:
	return {"r": Werte.BOSS_PLASMA_BRAND_RADIUS * Werte.ZELLE, "sek": boss._bg(Werte.BOSS_PLASMA_BRAND_SEK),
		"dps": boss.h.schaden() * Werte.BOSS_PLASMA_BRAND_JE_SEK / Werte.SPIELTEMPO, "max": Werte.BOSS_PLASMA_BRAND_MAX}


func lege(p: Vector2) -> void:
	if Nemesis.lebt(boss.h.einheit):
		boss.bg._brand_legen(p, brand(), boss.h.quelle())


# ------------------------------------------------------------------ Gel brennt

func _gel_brennt(dt: float) -> void:
	for g: Dictionary in boss.gele.duplicate():
		var mitte: Vector2 = g["mitte"]
		if not g.has("zuend"):
			g["alter"] = float(g.get("alter", 0.0)) + dt
			if float(g["alter"]) < Werte.BOSS_PLASMA_GEL_SCHON:
				continue   # frisches Gel bremst erst, auch wenn es schon im Feuer liegt
			for b: Dictionary in boss.bg.braende:
				if bool(b.get("boss", false)) and mitte.distance_to(b["mitte"]) <= Werte.BOSS_PLASMA_GEL_RADIUS * Werte.ZELLE:
					g["zuend"] = Werte.BOSS_PLASMA_GEL_ZUEND
					g["rest"] = maxf(float(g["rest"]), Werte.BOSS_PLASMA_GEL_ZUEND + 0.1)
					Ton.am_ort(boss.spiel, "tc-plasma", mitte)
					boss.h._treffbereich(mitte, Werte.BOSS_PLASMA_GEL_RADIUS, Werte.BOSS_PLASMA_GEL_ZUEND)
					break
			continue
		g["zuend"] = float(g["zuend"]) - dt
		if g.get("stoff") != null:
			(g["stoff"] as StandardMaterial3D).albedo_color = Color(ORANGE, 0.45 + 0.25 * sin(float(g["zuend"]) * 30.0))
		if float(g["zuend"]) <= 0.0:
			boss._gel_weg(g)
			boss.gele.erase(g)
			var b := brand()
			b["r"] = Werte.BOSS_PLASMA_GEL_RADIUS * Werte.ZELLE
			boss.bg._brand_legen(mitte, b, boss.h.quelle())
			boss._protokoll("gel_brennt", {"mitte": mitte, "ansage": Werte.BOSS_PLASMA_GEL_ZUEND})


# ------------------------------------------------------------------ Kronenglut

func _krone(dt: float, k: Kommandant) -> void:
	oben_t = oben_t + dt if k.oben else maxf(0.0, oben_t - dt * 0.5)
	_glut_in -= dt
	if k.oben and boss.h.zustand == "duell" and boss.h.kampfplatz.aktiv() and oben_t >= Werte.BOSS_PLASMA_KRONE_SEK and _glut_in <= 0.0:
		_glut_in = Werte.BOSS_PLASMA_KRONENGLUT_TAKT
		krone_an(k.position, Werte.BOSS_PLASMA_KRONENGLUT_ANSAGE)
		Ton.am_ort(boss.spiel, "boss_telegraph", k.position, "tc-plasma")
	var boden := boss.spiel.ego._boden() as float if boss.spiel.ego != null else 0.0
	var hier: Vector2i = boss.o24.karte.zelle_bei(k.position)
	for f: Dictionary in zellen.duplicate():
		if float(f["glueht"]) > 0.0:
			f["glueht"] = float(f["glueht"]) - dt
			_farbe(f, Color(ORANGE, 0.35 + 0.3 * absf(sin(float(f["glueht"]) * 9.0))))
			if float(f["glueht"]) <= 0.0:
				_farbe(f, Color("c8322e", 0.6))
				f["flamme"] = NemesisFx.spiele(boss.spiel, "flamme", f["p"], boss.h.boden_h(f["p"]) + 0.03, 1.0 + 0.25 * randf(), true)
			continue
		f["brennt"] = float(f["brennt"]) - dt
		if f["z"] == hier and boden > 0.0 and k.unverwundbar <= 0.0 and boss._brakk_sprung() <= Werte.BRAKK_SPRUNG_BODEN:
			boss.h.treffe_als("kronenbrand", boss.h.schaden() * Werte.BOSS_PLASMA_KRONENBRAND_JE_SEK * dt, f["p"], false)
		if float(f["brennt"]) <= 0.0:
			_zelle_weg(f)
			zellen.erase(f)


func glueht() -> bool:
	return zellen.any(func(f: Dictionary) -> bool: return float(f["glueht"]) > 0.0)


## Die Wallfelder um `p` glühen `ansage` Sekunden und brennen dann; ansage 0 = sie brennen gleich (nach dem Wallsprenger).
func krone_an(p: Vector2, ansage: float) -> void:
	var hd: HdAnsicht = boss.spiel.hd
	var karte: Karte = boss.o24.karte
	if hd == null:
		return
	var hier := karte.zelle_bei(p)
	var zahl := 0
	var n := ceili(Werte.BOSS_PLASMA_KRONENGLUT_RADIUS)
	for dy in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var z := hier + Vector2i(dx, dy)
			if not karte.in_karte(z) or not hd.ist_hoch(z) or karte.mitte(z).distance_to(p) > Werte.BOSS_PLASMA_KRONENGLUT_RADIUS * Werte.ZELLE:
				continue
			var schon := zellen.filter(func(f: Dictionary) -> bool: return f["z"] == z)
			if not schon.is_empty():
				if float(schon[0]["glueht"]) <= 0.0:
					schon[0]["brennt"] = Werte.BOSS_PLASMA_KRONENBRAND_SEK
				continue
			var m := MeshInstance3D.new()
			var form := BoxMesh.new()
			form.size = Vector3(0.94, 0.02, 0.94)
			m.mesh = form
			var stoff: StandardMaterial3D = boss.o24._leucht(ORANGE, 0.4)
			m.material_override = stoff
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hd.add_child(m)
			m.position = boss.bg._zu3d(karte.mitte(z), hd.H + 0.04)
			zellen.append({"z": z, "p": karte.mitte(z), "glueht": maxf(0.001, ansage), "brennt": Werte.BOSS_PLASMA_KRONENBRAND_SEK, "bild": m, "stoff": stoff, "flamme": null})
			zahl += 1
	boss._protokoll("kronenglut", {"ort": p, "ansage": ansage, "felder": zahl, "nach": oben_t})


func _farbe(f: Dictionary, c: Color) -> void:
	(f["stoff"] as StandardMaterial3D).albedo_color = c


func _zelle_weg(f: Dictionary) -> void:
	for was: String in ["bild", "flamme"]:
		if f[was] != null and is_instance_valid(f[was]):
			(f[was] as Node).queue_free()


# ------------------------------------------------------------------ Flammen auf den Brandfeldern

func _flammen_weiter() -> void:
	for b: Dictionary in boss.bg.braende:
		if bool(b.get("boss", false)) and not _flammen.any(func(f: Dictionary) -> bool: return is_same(f["brand"], b)):
			var bilder: Array = []
			var r := float(b["r"])
			var n := 3 if r < 1.2 * Werte.ZELLE else 6
			for i in n:
				var ab := Vector2.RIGHT.rotated(TAU * i / n + randf() * 0.5) * r * randf_range(0.4, 0.75)
				var s := NemesisFx.spiele(boss.spiel, "flamme", (b["mitte"] as Vector2) + ab, 0.02, randf_range(0.7, 1.0), true)
				if s != null:
					bilder.append(s)
			_flammen.append({"brand": b, "bilder": bilder})
	for f: Dictionary in _flammen.duplicate():
		if not boss.bg.braende.any(func(b: Dictionary) -> bool: return is_same(b, f["brand"])):
			_bilder_weg(f)
			_flammen.erase(f)
			continue
		var rest := float((f["brand"] as Dictionary)["rest"]) / maxf(0.01, boss._bg(0.8))
		if rest < 1.0:   # am Ende klein werden
			for s: Variant in f["bilder"]:
				if is_instance_valid(s):
					(s as Sprite3D).scale = Vector3.ONE * maxf(0.2, rest)


func _bilder_weg(f: Dictionary) -> void:
	for s: Variant in f["bilder"]:
		if is_instance_valid(s):
			(s as Node).queue_free()


func ende() -> void:
	for f: Dictionary in _flammen:
		_bilder_weg(f)
	_flammen.clear()
	for f: Dictionary in zellen:
		_zelle_weg(f)
	zellen.clear()
