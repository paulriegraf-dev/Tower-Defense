class_name NemesisBodenwelle
extends RefCounted
## Boss-Präsenz 3 (7.12., Paul): das Bild einer Bodenwelle – Band für Band über den Boden, ORANGE = springen. Nur Bild und
## Klang; Takt und Schaden bestimmt der Aufrufer (heute die Reihenwelle, wiederverwendbar für den Platzimpuls).
##  - Vorwarnung: das Band füllt sich von außen nach innen mit wachsender Helligkeit, an der Vorderkante wachsen Risse
##    (Blatt „bodenriss“, 5 Bilder), ein Pfeil-Glanz läuft in Laufrichtung; je Band ein Tick, von leise nach laut.
##  - Explosion: Säulen aus Staub und Glut in Sprunghöhe; Kamerastoß, wenn Brakk höchstens BOSS_WELLE_STOSS_FELDER entfernt ist.
##  - Randmarker: randmarker() nennt das nächste warnende Band (das Holo-HUD zeigt einen Pfeil, wenn es nicht im Bild ist).

const RISS_BLATT := "res://assets/neu/fx/brakk/bodenriss.png"   # PixelLab, auf die Waffenglut-Rampe gebracht
const RISS_BILDER := 5
const STAUB := Color(0.62, 0.52, 0.38)
const GLUT := Color("e8945a")
const TICK_LEISE := -20.0    # dB des ersten Ticks …
const TICK_LAUT := -6.0      # … und des letzten

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec4 farbe : source_color = vec4(1.0, 0.6, 0.24, 1.0);
uniform float fortschritt = 0.0;
uniform float zellen = 8.0;
uniform bool laengs_u = true;
uniform float vorwaerts = 1.0;
void fragment() {
	float t = laengs_u ? UV.x : UV.y;   // quer über das Band (Laufrichtung)
	float s = laengs_u ? UV.y : UV.x;   // die Reihe entlang
	if (vorwaerts < 0.0) { t = 1.0 - t; }
	float rand = abs(s - 0.5) * 2.0;
	float voll = step(1.0 - fortschritt, rand);   // von außen nach innen
	float c = fract(s * zellen);
	float chev = fract(t - abs(c - 0.5) * 0.8 - TIME * 1.6);
	float glanz = smoothstep(0.0, 0.12, chev) * (1.0 - smoothstep(0.12, 0.28, chev));
	float kante = step(0.9, t);   // Vorderkante heller
	ALBEDO = farbe.rgb * (0.55 + 0.8 * fortschritt) + vec3(1.0) * glanz * 0.45 + farbe.rgb * kante * 0.3;
	ALPHA = clamp(voll * (0.12 + 0.43 * fortschritt) + glanz * 0.32 + kante * 0.15 * fortschritt, 0.0, 0.9);
}
"""

var spiel: Node
var baender: Array = []   # je {"rect", "richtung", "sek", "t", "flaeche", "stoff", "risse": Array[Sprite3D]}
static var _shader: Shader = null


func _init(p_spiel: Node) -> void:
	spiel = p_spiel


func _hd() -> Node3D:
	return spiel.hd if spiel != null and "hd" in spiel else null


## Ein Band warnt `sek` echte Sekunden; `richtung` = Laufrichtung der Welle (ein Feldschritt), `nr` von `zahl` (für den Tick).
func vorwarnen(rect: Rect2, richtung: Vector2i, sek: float, nr: int, zahl: int) -> void:
	var b := {"rect": rect, "richtung": richtung, "sek": maxf(0.05, sek), "t": 0.0, "flaeche": null, "stoff": null, "risse": []}
	baender.append(b)
	var a := float(nr) / float(maxi(1, zahl - 1))
	Ton.spiele(spiel, "sprengladung_ticken", lerpf(TICK_LEISE, TICK_LAUT, a), 0.0, "ui-klick")
	var hd := _hd()
	if hd == null:
		return
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	var ecken := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for k in 4:
		bg._balken(bg._zu3d(ecken[k], 0.07), bg._zu3d(ecken[(k + 1) % 4], 0.07), Werte.BOSS_TELEGRAPH_ORANGE, 0.06, NemesisHerausforderer._bg(sek))
	var laengs_u := richtung.x != 0   # Welle läuft in x: quer über das Band ist u
	var flaeche := MeshInstance3D.new()
	var ebene := PlaneMesh.new()
	ebene.size = Vector2(rect.size.x / Werte.ZELLE, rect.size.y / Werte.ZELLE)
	flaeche.mesh = ebene
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var stoff := ShaderMaterial.new()
	stoff.shader = _shader
	stoff.set_shader_parameter("farbe", Werte.BOSS_TELEGRAPH_ORANGE)
	stoff.set_shader_parameter("zellen", (rect.size.y if laengs_u else rect.size.x) / Werte.ZELLE)
	stoff.set_shader_parameter("laengs_u", laengs_u)
	stoff.set_shader_parameter("vorwaerts", float(richtung.x + richtung.y))
	flaeche.material_override = stoff
	flaeche.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd.add_child(flaeche)
	flaeche.position = bg._zu3d(rect.get_center(), 0.045)
	b["flaeche"] = flaeche
	b["stoff"] = stoff
	# Risse an der Vorderkante: je Feld der Reihe einer, flach am Boden, quer zur Laufrichtung
	if not ResourceLoader.exists(RISS_BLATT):
		return
	var tex: Texture2D = load(RISS_BLATT)
	var vorn := rect.get_center() + Vector2(richtung) * (rect.size.x if laengs_u else rect.size.y) * 0.45
	var n := int(round((rect.size.y if laengs_u else rect.size.x) / Werte.ZELLE))
	for i in n:
		var versatz := (float(i) + 0.5 - float(n) * 0.5) * Werte.ZELLE
		var p := vorn + (Vector2(0.0, versatz) if laengs_u else Vector2(versatz, 0.0))
		var s := Sprite3D.new()
		s.texture = tex
		s.hframes = RISS_BILDER
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		s.shaded = false
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.pixel_size = 1.0 / float(tex.get_width() / RISS_BILDER)
		s.render_priority = 3
		hd.add_child(s)
		s.position = bg._zu3d(p, 0.06)
		s.rotation = Vector3(-PI * 0.5, PI * 0.5 if laengs_u else 0.0, 0.0)   # flach; der Riss läuft die Reihe entlang
		s.rotate_object_local(Vector3.FORWARD, randf_range(-0.3, 0.3))
		(b["risse"] as Array).append(s)


## Das Band explodiert: Säulen aus Staub und Glut in Sprunghöhe, Staub am Boden, Knall; Kamerastoß in der Nähe.
func explodieren(rect: Rect2, zellen: Array) -> void:
	for b: Dictionary in baender:
		if (b["rect"] as Rect2) == rect:
			b["t"] = float(b["sek"])   # weiter() räumt es weg
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	var hoch := Werte.BRAKK_SPRUNG_HOEHE_FELD
	for j in range(0, zellen.size()):
		var p: Vector2 = spiel.order24.karte.mitte(zellen[j])
		if j % 2 == 0:
			spiel.effekte.flaeche(p, Werte.ZELLE * 0.55, STAUB)
		if _hd() != null:
			var fuss := bg._zu3d(p, 0.05)
			bg._balken(fuss, fuss + Vector3(0.0, hoch * randf_range(0.8, 1.1), 0.0), STAUB, 0.34, NemesisHerausforderer._bg(0.35))
			bg._balken(fuss, fuss + Vector3(0.0, hoch * randf_range(0.6, 0.9), 0.0), GLUT, 0.12, NemesisHerausforderer._bg(0.25))
	Ton.am_ort(spiel, "hit-boom", rect.get_center())
	var k: Kommandant = spiel.kommandant
	var ego: EgoModus = spiel.ego
	if k != null and ego != null and rect.grow(Werte.BOSS_WELLE_STOSS_FELDER * Werte.ZELLE).has_point(k.position):
		ego._trauma = minf(1.0, maxf(ego._trauma, Werte.BOSS_WELLE_STOSS))


func weiter(dt: float) -> void:
	var noch: Array = []
	for b: Dictionary in baender:
		b["t"] = float(b["t"]) + dt
		var f := clampf(float(b["t"]) / float(b["sek"]), 0.0, 1.0)
		if f >= 1.0:
			_weg(b)
			continue
		if b["stoff"] != null:
			(b["stoff"] as ShaderMaterial).set_shader_parameter("fortschritt", f)
		for s: Variant in (b["risse"] as Array):
			if is_instance_valid(s):
				(s as Sprite3D).frame = mini(RISS_BILDER - 1, int(f * RISS_BILDER))
		noch.append(b)
	baender = noch


## Mitte des warnenden Bands, das Brakk am nächsten ist (INF = keins) – für den Randmarker.
func randmarker(brakk: Vector2) -> Vector2:
	var beste := Vector2.INF
	for b: Dictionary in baender:
		var m := (b["rect"] as Rect2).get_center()
		if beste == Vector2.INF or m.distance_to(brakk) < beste.distance_to(brakk):
			beste = m
	return beste


func _weg(b: Dictionary) -> void:
	if b["flaeche"] != null and is_instance_valid(b["flaeche"]):
		(b["flaeche"] as Node).queue_free()
	for s: Variant in (b["risse"] as Array):
		if is_instance_valid(s):
			(s as Node).queue_free()


func leeren() -> void:
	for b: Dictionary in baender:
		_weg(b)
	baender.clear()
