class_name NemesisSondeLuft
extends RefCounted
## Bilder zu Sonde 7 in der Luft: Lichtfleck, Staub und Hitzeflimmern unter ihr, Neigung in Flugrichtung, die roten
## Bahnen am Boden, der wachsende Schatten, Düsenstrahl, Leuchtspur, Hülsen, fallende Granaten. Nur Bild – Treffer und
## Ablauf stehen in nemesis_boss_sonde.gd. Ohne 3D-Sicht passiert nichts.

const CYAN := Color("6ee6ff")
const STAHL := Color("3a3d55")
const MESSING := Color("e8b84a")

var typ: NemesisBossSonde
var _fleck: MeshInstance3D = null    # Lichtfleck der Düsen am Boden
var _fleck_stoff: StandardMaterial3D = null
var _hitze: Sprite3D = null
var _flamme: Sprite3D = null         # Mündungsfeuer, solange sie feuert
var _staub_in := 0.0
var _neigung := 0.0
var _v := Vector2.ZERO
var _alt := Vector2.INF
var _bahnen: Array = []              # {"knoten", "stoff", "laeufer", "von", "nach", "t", "sek", "steht"}
var _granaten: Array = []            # {"knoten", "von": Vector3, "nach": Vector3, "hoch", "t", "flug", "spur": Vector3}
var _huelsen: Array = []             # {"knoten", "v": Vector3, "boden", "rest"}


func _init(p_typ: NemesisBossSonde) -> void:
	typ = p_typ


func _hd() -> HdAnsicht:
	return typ.spiel.get("hd") as HdAnsicht


# ------------------------------------------------------------------ Schweben

func weiter(dt: float) -> void:
	_bahnen_weiter(dt)
	_granaten_weiter(dt)
	_huelsen_weiter(dt)
	var e := typ.h.einheit
	var hd := _hd()
	if hd == null or e == null or not is_instance_valid(e) or dt <= 0.0:
		return
	if _alt != Vector2.INF:
		_v = _v.lerp((e.position - _alt) / dt / Werte.ZELLE, minf(1.0, dt * 8.0))
	_alt = e.position
	var hoch := typ._hoehe
	_neigen(dt, e, hd, hoch)
	_boden(dt, e, hd, hoch)


## Neigung in Flugrichtung, weich. In der Luft nie genau 0: Bei 0 wechselt die HD-Ansicht die Billboard-Art, das ruckte.
func _neigen(dt: float, e: Einheit, hd: HdAnsicht, hoch: float) -> void:
	var rechts := Vector2(hd.kamera.global_basis.x.x, hd.kamera.global_basis.x.z).normalized()
	var quer := _v.dot(rechts) * (-1.0 if e._sprite.flip_h else 1.0)
	var soll := clampf(quer / 5.0, -1.0, 1.0) * Werte.BOSS_SONDE_NEIGUNG if hoch > 0.3 else 0.0
	var tempo := 5.0
	if typ.neigung_fest != 0.0:
		soll = 0.0 if typ.sbild.front else typ.neigung_fest
		tempo = 22.0
	_neigung = lerpf(_neigung, soll, minf(1.0, dt * tempo))
	if hoch > 0.02:
		e.set_meta("neigung", _neigung if absf(_neigung) > 0.02 else 0.02)
	elif e.has_meta("neigung"):
		e.remove_meta("neigung")


func _boden(dt: float, e: Einheit, hd: HdAnsicht, hoch: float) -> void:
	if _fleck == null or not is_instance_valid(_fleck):
		_fleck = MeshInstance3D.new()
		var form := CylinderMesh.new()
		form.top_radius = 0.5
		form.bottom_radius = 0.5
		form.height = 0.01
		form.radial_segments = 12
		_fleck.mesh = form
		_fleck_stoff = typ.o24._leucht(CYAN, 0.3)
		_fleck.material_override = _fleck_stoff
		hd.add_child(_fleck)
		_hitze = NemesisFx._setze(hd, "hitze", Vector3.ZERO, 1.0, true, Color.WHITE)
	var an := hoch > 0.08 and e.visible
	_fleck.visible = an
	if _hitze != null and is_instance_valid(_hitze):
		_hitze.visible = an and hoch > 0.5
		_hitze.position = typ.bg._zu3d(e.position, typ.hoehe_welt() + 0.12)
	if not an:
		return
	var grund := typ.h.boden_h(e.position)
	var ueber := maxf(0.0, typ.hoehe_welt() - grund)
	_fleck.position = typ.bg._zu3d(e.position, grund + 0.03)
	_fleck.scale = Vector3.ONE * (0.75 + 0.35 * ueber)
	_fleck_stoff.albedo_color.a = 0.34 / (1.0 + ueber * 0.8)
	_staub_in -= dt
	if _staub_in <= 0.0 and ueber < 2.2:
		_staub_in = 0.55
		NemesisFx.spiele(typ.spiel, "landung", e.position, grund, 0.45, false, Color(1, 1, 1, 0.55))


# ------------------------------------------------------------------ Bahnen und Schatten am Boden

## Rote Bahn von `von` nach `nach` (Breite in Feldern), je halbes Feld in Höhe von Boden oder Krone. Sie wird über
## `sek` kräftiger, ein heller Läufer zeigt die Richtung; danach steht sie noch `steht` Sekunden.
func bahn(von: Vector2, nach: Vector2, breite: float, sek: float, steht: float) -> void:
	var hd := _hd()
	if hd == null or von.distance_to(nach) < 1.0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := (nach - von).normalized()
	var quer := Vector2(-r.y, r.x) * breite * 0.5 * Werte.ZELLE
	var n := maxi(1, int(ceil(von.distance_to(nach) / (0.5 * Werte.ZELLE))))
	for i in n:
		var a := von.lerp(nach, float(i) / n)
		var b := von.lerp(nach, float(i + 1) / n)
		var y := typ.h.boden_h((a + b) * 0.5) + 0.045
		var ecken: Array[Vector3] = [typ.bg._zu3d(a - quer, y), typ.bg._zu3d(b - quer, y), typ.bg._zu3d(b + quer, y), typ.bg._zu3d(a + quer, y)]
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(ecken[j])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var stoff := typ.o24._leucht(Color("ff2a2a"), 0.16)
	m.material_override = stoff
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd.add_child(m)
	var l := MeshInstance3D.new()
	var kasten := BoxMesh.new()
	kasten.size = Vector3(breite, 0.015, 0.16)
	l.mesh = kasten
	l.material_override = typ.o24._leucht(Color("ff8a5a"), 0.85)
	hd.add_child(l)
	l.rotation.y = atan2(r.x, r.y)
	_bahnen.append({"knoten": m, "stoff": stoff, "laeufer": l, "von": von, "nach": nach, "t": 0.0, "sek": sek, "steht": steht})


func _bahnen_weiter(dt: float) -> void:
	for b: Dictionary in _bahnen.duplicate():
		b["t"] = float(b["t"]) + dt
		var t := float(b["t"])
		var sek := float(b["sek"])
		if t >= sek + float(b["steht"]) or not is_instance_valid(b["knoten"]):
			for n: String in ["knoten", "laeufer"]:
				if is_instance_valid(b[n]):
					(b[n] as Node).queue_free()
			_bahnen.erase(b)
			continue
		(b["stoff"] as StandardMaterial3D).albedo_color.a = lerpf(0.16, 0.46, clampf(t / sek, 0.0, 1.0)) if t < sek else 0.3
		var l: MeshInstance3D = b["laeufer"]
		l.visible = t < sek
		var p := (b["von"] as Vector2).lerp(b["nach"], fposmod(t * 2.4 / maxf(0.2, sek), 1.0))
		l.position = typ.bg._zu3d(p, typ.h.boden_h(p) + 0.06)


## Ihr Schatten am Ziel wächst über `sek` auf `radius` Felder.
func schatten(p: Vector2, radius: float, sek: float) -> void:
	var hd := _hd()
	if hd == null:
		return
	var m := MeshInstance3D.new()
	var form := CylinderMesh.new()
	form.top_radius = radius
	form.bottom_radius = radius
	form.height = 0.01
	m.mesh = form
	m.material_override = typ.o24._leucht(Color("150520"), 0.6)
	hd.add_child(m)
	m.position = typ.bg._zu3d(p, typ.h.boden_h(p) + 0.055)
	m.scale = Vector3(0.12, 1.0, 0.12)
	var tw := m.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(m, "scale", Vector3(0.8, 1.0, 0.8), sek).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(m.queue_free)


# ------------------------------------------------------------------ Sturz

## Ein Stück Düsenstrahl und Bewegungsschlieren zwischen zwei Orten ihres Flugs.
func strahl(a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) < 0.02:
		return
	var bg := typ.bg
	var quer := (b - a).cross(Vector3.UP).normalized() * 0.22
	bg._balken(a, b, Color.WHITE, 0.1, typ._bg(0.22))
	for s: float in [-1.0, 1.0]:
		bg._balken(a + quer * s, b + quer * s, CYAN, 0.05, typ._bg(0.34))


## Einschlag: Krater, Schockring bis zum Rand des Kreises, Staub, Kameraruck je nach Abstand.
func einschlag(p: Vector2, radius: float) -> void:
	var y := typ.h.boden_h(p)
	var hd := _hd()
	var ego: EgoModus = typ.spiel.ego
	var k: Kommandant = typ.spiel.kommandant
	var vorn := p
	if k != null and k.position.distance_to(p) < 1.8 * Werte.ZELLE:
		vorn = k.position + (typ.h.einheit.position - k.position).normalized() * 1.8 * Werte.ZELLE   # nicht direkt vor der Kamera
	NemesisFx.spiele(typ.spiel, "krater", vorn, y, 1.0)
	NemesisFx.spiele(typ.spiel, "bodenschlag", vorn, y, 1.0)
	if hd != null:
		var ring := MeshInstance3D.new()
		var form := TorusMesh.new()
		form.inner_radius = 0.86
		form.outer_radius = 1.0
		form.rings = 24
		form.ring_segments = 4
		ring.mesh = form
		var stoff := typ.o24._leucht(Color("e3d4b6"), 0.9)
		ring.material_override = stoff
		hd.add_child(ring)
		ring.position = typ.bg._zu3d(p, y + 0.12)
		ring.scale = Vector3(0.2, 1.0, 0.2)
		var tw := ring.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(ring, "scale", Vector3(radius, 1.0, radius), 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(stoff, "albedo_color:a", 0.0, 0.34)
		tw.tween_callback(ring.queue_free)
	if ego != null and k != null:
		var nah := clampf(1.0 - k.position.distance_to(p) / (9.0 * Werte.ZELLE), 0.0, 1.0)
		ego._trauma = minf(1.0, maxf(ego._trauma, 0.25 + 0.5 * nah))


# ------------------------------------------------------------------ Feuerstoß

func muendung(ziel: Vector2) -> Vector3:
	var e := typ.h.einheit
	var r := (ziel - e.position).normalized()
	return typ.bg._zu3d(e.position + r * 0.55 * Werte.ZELLE, typ.hoehe_welt() + 0.62)


## Ein Schuss des Feuerstoßes: Mündungsfeuer, Leuchtspur, Einschlag mit Staub, eine Hülse.
func schuss(ziel: Vector2) -> void:
	var hd := _hd()
	if hd == null:
		return
	var m := muendung(ziel)
	var y := typ.h.boden_h(ziel)
	typ.bg._balken(m, typ.bg._zu3d(ziel, y + 0.05), Color("fff2c0"), 0.035, typ._bg(0.07))
	NemesisFx.spiele(typ.spiel, "kugeleinschlag", ziel, y, 0.8)
	if _flamme == null or not is_instance_valid(_flamme):
		_flamme = NemesisFx._setze(hd, "mg_feuer", m, 0.75, true, Color.WHITE)
	if _flamme != null:
		_flamme.position = m + (hd.kamera.global_position - m).normalized() * 0.15
		_flamme.flip_h = typ.h.einheit._sprite.flip_h
	if _huelsen.size() < 14:
		var k := MeshInstance3D.new()
		var kasten := BoxMesh.new()
		kasten.size = Vector3(0.035, 0.035, 0.09)
		k.mesh = kasten
		k.material_override = typ.o24._leucht(MESSING, 1.0)
		hd.add_child(k)
		k.position = m
		_huelsen.append({"knoten": k, "v": Vector3(randf_range(-1.2, 1.2), randf_range(1.4, 2.2), randf_range(-1.2, 1.2)),
			"boden": typ.h.boden_h(typ.h.einheit.position) + 0.03, "rest": 1.1})


func feuer_aus() -> void:
	if _flamme != null and is_instance_valid(_flamme):
		_flamme.queue_free()
	_flamme = null


func _huelsen_weiter(dt: float) -> void:
	for x: Dictionary in _huelsen.duplicate():
		x["rest"] = float(x["rest"]) - dt
		if float(x["rest"]) <= 0.0 or not is_instance_valid(x["knoten"]):
			if is_instance_valid(x["knoten"]):
				(x["knoten"] as Node).queue_free()
			_huelsen.erase(x)
			continue
		var k: MeshInstance3D = x["knoten"]
		var v: Vector3 = x["v"]
		if k.position.y > float(x["boden"]):
			v.y -= 9.0 * dt
			k.position += v * dt
			k.rotation += Vector3(9.0, 5.0, 0.0) * dt
			x["v"] = v


# ------------------------------------------------------------------ Granaten

## Eine Granate fliegt im Bogen (Scheitel `hoch` Felder über der Geraden) nach `ziel`.
func granate(ziel: Vector2, flug: float, hoch: float) -> void:
	var hd := _hd()
	if hd == null:
		return
	var k := MeshInstance3D.new()
	var form := SphereMesh.new()
	form.radius = 0.11
	form.height = 0.26
	form.radial_segments = 8
	form.rings = 4
	k.mesh = form
	k.material_override = typ.o24._leucht(STAHL, 1.0)
	hd.add_child(k)
	var m := muendung(ziel)
	k.position = m
	_granaten.append({"knoten": k, "von": m, "nach": typ.bg._zu3d(ziel, typ.h.boden_h(ziel) + 0.1), "hoch": hoch, "t": 0.0, "flug": flug, "spur": m})


func _granaten_weiter(dt: float) -> void:
	for g: Dictionary in _granaten.duplicate():
		g["t"] = float(g["t"]) + dt
		var f := clampf(float(g["t"]) / float(g["flug"]), 0.0, 1.0)
		if f >= 1.0 or not is_instance_valid(g["knoten"]):
			if is_instance_valid(g["knoten"]):
				(g["knoten"] as Node).queue_free()
			_granaten.erase(g)
			continue
		var k: MeshInstance3D = g["knoten"]
		k.position = (g["von"] as Vector3).lerp(g["nach"], f) + Vector3.UP * 4.0 * f * (1.0 - f) * float(g["hoch"])
		k.rotation.x += 10.0 * dt
		if (g["spur"] as Vector3).distance_to(k.position) > 0.22:
			typ.bg._balken(g["spur"], k.position, CYAN, 0.045, typ._bg(0.24))
			g["spur"] = k.position


func knall(p: Vector2, gross: float) -> void:
	NemesisFx.spiele(typ.spiel, "explosion", p, typ.h.boden_h(p), gross)
	Ton.am_ort(typ.spiel, "hit-boom", p)


func ende() -> void:
	feuer_aus()
	for x: Variant in [_fleck, _hitze]:
		if is_instance_valid(x):
			(x as Node).queue_free()
	_fleck = null
	_hitze = null
	for liste: Array in [_granaten, _huelsen, _bahnen]:
		for d: Dictionary in liste:
			for n: String in ["knoten", "laeufer"]:
				if d.has(n) and is_instance_valid(d[n]):
					(d[n] as Node).queue_free()
		liste.clear()
	if typ.h.einheit != null and is_instance_valid(typ.h.einheit) and typ.h.einheit.has_meta("neigung"):
		typ.h.einheit.remove_meta("neigung")
