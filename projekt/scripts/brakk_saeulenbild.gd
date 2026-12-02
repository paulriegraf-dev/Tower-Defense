class_name BrakkSaeulenbild
extends Node3D
## 2.12. (Block M2): Bild der Lichtsäule [X] – nur Darstellung, Schaden und Zeiten stehen in brakk_saeule.gd.
## Vorlauf: der Bodenring baut sich auf (Bogen schließt sich, Glyphen erscheinen), ein dünner Strahl wächst.
## Einschlag: die Säule schießt hoch, Lichtbänder und kleine Glyphen ziehen hinauf, bei Treffern pulst sie; am Ende
## zerfällt sie in Funken. Alles Shader und ein MultiMesh, Farbe von außen (aktiver Ring; Vergeltung der Bosse: Rot).
## Der Knoten steht mit dem Fuß auf dem Boden. Wer ihn anlegt, ruft `weiter(dt)`, oder setzt `selbst` (dann läuft und
## verschwindet er allein).

const HOEHE := 14.0           # Felder
const WACHSEN := 0.16         # Sekunden bis ganz oben
const ZERFALL := 0.55         # Sekunden: zerfällt in Funken
const WELLE := 0.4            # Sekunden: Druckring am Boden nach dem Einschlag
const PULS_SEK := 0.22
const PULS_ABSTAND := 0.4     # nie öfter: höchstens 2,5 Aufhellungen je Sekunde
const FUNKEN := 70

var selbst := false
var _alter := 0.0
var _dauer := 0.45            # so lange steht sie, danach der Zerfall
var _weg := -1.0              # Sekunden im Zerfall (-1 = steht)
var _puls := 0.0
var _puls_sperre := 0.0
var _vorlauf := false
var _boden: ShaderMaterial
var _mantel: ShaderMaterial
var _kern: ShaderMaterial
var _funken: ShaderMaterial = null
var _saeule := Node3D.new()

static var _shader := {}


static func _stoff(name: String, code: String) -> ShaderMaterial:
	if not _shader.has(name):
		var s := Shader.new()
		s.code = code
		_shader[name] = s
	var m := ShaderMaterial.new()
	m.shader = _shader[name]
	return m


func _netz(mesh: Mesh, stoff: ShaderMaterial, eltern: Node3D, pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = stoff
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	eltern.add_child(m)


## `wirkung` = Radius des Bodenrings (Wirkbereich), `breite` = Radius der Säule, beides in Feldern. `breite` 0 = nur der
## Bodenring mit Druckwelle (Landung nach dem Absprung).
func bauen(farbe: Color, wirkung: float, breite: float, dauer: float) -> void:
	_dauer = dauer
	_boden = _stoff("boden", BODEN_CODE)
	_boden.set_shader_parameter("farbe", farbe)
	_boden.set_shader_parameter("radius", wirkung)
	_boden.set_shader_parameter("aufbau", 1.0)
	var platte := PlaneMesh.new()
	platte.size = Vector2.ONE * wirkung * 2.7
	_netz(platte, _boden, self, Vector3(0, 0.06, 0))
	add_child(_saeule)
	if breite <= 0.0:
		return
	_mantel = _rohr(farbe, breite, 0.34, 1.0)
	_mantel.render_priority = 1   # immer über dem Kern
	_kern = _rohr(farbe.lightened(0.6), breite * 0.36, 0.7, 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var korn := BoxMesh.new()
	korn.size = Vector3.ONE * 0.075
	mm.mesh = korn
	mm.instance_count = FUNKEN
	var wuerfel := RandomNumberGenerator.new()   # eigener Zufall: die Spielsimulation bleibt unberührt
	for i in FUNKEN:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(wuerfel.randf(), wuerfel.randf(), wuerfel.randf(), wuerfel.randf()))
	mm.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 12, 8))
	_funken = _stoff("funken", FUNKEN_CODE)
	_funken.set_shader_parameter("farbe", farbe)
	_funken.set_shader_parameter("radius", breite)
	var f := MultiMeshInstance3D.new()
	f.multimesh = mm
	f.material_override = _funken
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)


func _rohr(farbe: Color, radius: float, deckung: float, muster: float) -> ShaderMaterial:
	var stoff := _stoff("mantel", MANTEL_CODE)
	stoff.set_shader_parameter("farbe", farbe)
	stoff.set_shader_parameter("radius", radius)
	stoff.set_shader_parameter("hoehe", HOEHE)
	stoff.set_shader_parameter("deckung", deckung)
	stoff.set_shader_parameter("muster", muster)
	var zyl := CylinderMesh.new()
	zyl.top_radius = radius * 0.8
	zyl.bottom_radius = radius
	zyl.height = HOEHE
	zyl.radial_segments = 24
	zyl.rings = 0
	zyl.cap_top = false
	zyl.cap_bottom = false
	_netz(zyl, stoff, _saeule, Vector3(0, HOEHE / 2.0, 0))
	return stoff


## Vorlauf zwischen Bestätigen und Einschlag, `f` 0..1: Ring baut sich auf, in der zweiten Hälfte wächst der Strahl.
func vorlauf(f: float, dt: float) -> void:
	_vorlauf = true
	_alter += dt
	_boden.set_shader_parameter("aufbau", f)
	_boden.set_shader_parameter("lauf", _alter * (1.0 + 2.0 * f))
	if _kern != null:
		_kern.set_shader_parameter("wuchs", 0.5 * pow(clampf((f - 0.45) / 0.55, 0.0, 1.0), 2.0))
		_kern.set_shader_parameter("lauf", _alter)
		_mantel.set_shader_parameter("wuchs", 0.0)


## Treffer: kurz breiter und heller.
func puls() -> void:
	if _puls_sperre <= 0.0:
		_puls = 1.0
		_puls_sperre = PULS_ABSTAND


## Ab jetzt zerfällt sie (sonst von selbst nach `dauer`).
func ende() -> void:
	if _weg < 0.0:
		_weg = 0.0


func fertig() -> bool:
	return _weg >= ZERFALL


func weiter(dt: float) -> void:
	_alter += dt
	_puls = maxf(0.0, _puls - dt / PULS_SEK)
	_puls_sperre -= dt
	if _weg >= 0.0:
		_weg += dt
	elif _alter >= _dauer:
		_weg = 0.0
	var weg := clampf(_weg / ZERFALL, 0.0, 1.0)
	var x := clampf(_alter / WACHSEN, 0.0, 1.0)
	_boden.set_shader_parameter("lauf", _alter * 2.0)
	_boden.set_shader_parameter("welle", clampf(_alter / WELLE, 0.0, 1.0))
	_boden.set_shader_parameter("weg", weg)
	_boden.set_shader_parameter("puls", _puls)
	if _mantel == null:
		return
	var breit := (0.45 + 0.55 * (1.0 + 2.70158 * pow(x - 1.0, 3) + 1.70158 * pow(x - 1.0, 2))) * (1.0 + 0.16 * _puls)   # Ease-out-back, dann Treffer-Puls
	_saeule.scale = Vector3(breit, 1.0, breit)
	for stoff: ShaderMaterial in [_mantel, _kern]:
		stoff.set_shader_parameter("wuchs", 1.0 - pow(1.0 - x, 2.0))
		stoff.set_shader_parameter("lauf", _alter)
		stoff.set_shader_parameter("puls", _puls)
		stoff.set_shader_parameter("weg", weg)
	_funken.set_shader_parameter("weg", weg)


func _process(delta: float) -> void:
	if not selbst:
		return
	weiter(delta)
	if fertig():
		queue_free()


## Glyphen: 8 Zeichen zu 5×5 Bildpunkten, je Zeile 5 Bit (oben zuerst).
const GLYPHEN_CODE := """
const int ZEICHEN[8] = {15259182, 4539716, 33054271, 18157727, 4674692, 28873275, 29523079, 22740100};
float glyphe(int nr, vec2 p) {   // p in Bildpunkten, (0,0) oben links
	ivec2 q = ivec2(floor(p));
	if (q.x < 0 || q.x > 4 || q.y < 0 || q.y > 4) {
		return 0.0;
	}
	return float((ZEICHEN[nr & 7] >> (24 - q.y * 5 - q.x)) & 1);
}
float zufall(float x) {
	return fract(sin(x * 91.17) * 43758.5453);
}
"""

## Bodenring in Pixeln: Außenring (Wirkbereich), Glyphenkranz, gegenläufiger Innenring, Schein, Druckwelle.
const BODEN_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float radius = 1.5;
uniform float aufbau = 1.0;
uniform float lauf = 0.0;
uniform float welle = 0.0;
uniform float weg = 0.0;
uniform float puls = 0.0;
varying vec2 ort;
""" + GLYPHEN_CODE + """
void vertex() {
	ort = VERTEX.xz;
}
void fragment() {
	vec2 q = (floor(ort / 0.04) + 0.5) * 0.04;
	float d = length(q);
	float w = atan(q.y, q.x) / 6.2831853 + 0.5;
	float da = step(w, aufbau);
	float dick = min(0.09, radius * 0.1);
	float hell = 0.0;
	float a = 0.0;
	// Schein, in Stufen nach innen dunkler
	float innen = step(d, radius);
	a = max(a, innen * (0.08 + 0.18 * floor(d / radius * 4.0) / 4.0) * aufbau);
	// Außenring schließt sich, sein Kopf ist heller
	float ring = step(abs(d - radius + dick * 0.5), dick * 0.5) * da;
	hell = max(hell, ring * (0.5 + step(aufbau - w, 0.04) * step(aufbau, 0.999)));
	a = max(a, ring * 0.95);
	// Glyphenkranz
	float band = min(0.36, radius * 0.3);
	float r0 = radius - dick - band;
	float n = max(6.0, floor(6.2831853 * r0 / (band * 1.3)));
	float gw = fract(w + lauf * 0.02) * n;
	vec2 g = vec2((fract(gw) - 0.5) * 6.2831853 * (r0 + band * 0.5) / n, (radius - dick - d) - band * 0.5) / (band / 7.0) + 2.5;
	float z = glyphe(int(floor(gw)), g) * step(fract(floor(gw) / n - lauf * 0.02), aufbau);
	hell = max(hell, z * 0.75);
	a = max(a, z * 0.9);
	// Innenring gegenläufig, gestrichelt
	float ri = radius * 0.45;
	float strich = step(abs(d - ri), dick * 0.3) * step(fract(w * 10.0 + lauf * 0.5), 0.6) * step(1.0 - w, aufbau);
	hell = max(hell, strich * 0.4);
	a = max(a, strich * 0.85);
	// Druckwelle läuft über den Ring hinaus und verblasst
	float dw = radius * (0.2 + 1.1 * (1.0 - (1.0 - welle) * (1.0 - welle)));
	float stoss = step(abs(d - dw), 0.09) * step(0.001, welle) * (1.0 - welle);
	hell = max(hell, stoss);
	a = max(a, stoss);
	// Zerfall: Bildpunkte fallen aus
	float korn = fract(sin(dot(floor(ort / 0.12), vec2(12.9898, 78.233))) * 43758.5453);
	a *= step(weg, korn * 0.999) * (1.0 - weg * 0.5);
	ALBEDO = mix(farbe.rgb * 0.85, mix(farbe.rgb, vec3(1.0), 0.65), clamp(hell + puls * 0.5, 0.0, 1.0));
	ALPHA = clamp(a * (1.0 + 0.3 * puls), 0.0, 1.0);
}
"""

## Mantel und Kern: Höhe `wuchs`, Bänder und Glyphen laufen hinauf, `weg` löst sie von unten in Klötzchen auf.
const MANTEL_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float radius = 1.0;
uniform float hoehe = 14.0;
uniform float deckung = 0.34;
uniform float muster = 1.0;
uniform float wuchs = 0.0;
uniform float lauf = 0.0;
uniform float puls = 0.0;
uniform float weg = 0.0;
varying vec3 ort;
varying vec3 welt;
""" + GLYPHEN_CODE + """
void vertex() {
	ort = VERTEX;
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float h = ort.y + hoehe * 0.5;
	float oben = wuchs * hoehe;
	if (h > oben) {
		discard;
	}
	float w = atan(ort.z, ort.x) / 6.2831853 + 0.5;
	float px = 0.06;
	float umfang = 6.2831853 * radius;
	float spalten = max(8.0, floor(umfang / px));
	float sp = floor(w * spalten);
	float hp = floor(h / px) * px;
	float korn = fract(sin(dot(vec2(floor(sp / 2.0), floor(h / (px * 2.0))), vec2(12.9898, 78.233))) * 43758.5453);
	if (korn < weg * 1.6 - h / hoehe * 0.6) {
		discard;
	}
	float hell = 0.0;
	float a = deckung;
	// senkrechte Lichtfäden
	float faden = step(0.7, zufall(sp)) * step(fract(hp * 0.22 - lauf * (0.8 + zufall(sp + 3.0))), 0.4);
	hell = max(hell, faden * 0.35);
	a = max(a, faden * (deckung + 0.2));
	if (muster > 0.5) {
		// zwei Lichtbänder wendeln sich hinauf
		float b1 = step(fract(hp * 0.3 - lauf * 1.5 + w), 0.1);
		float b2 = step(fract(hp * 0.3 - lauf * 1.5 + w + 0.5), 0.035);
		hell = max(hell, max(b1 * 0.8, b2 * 0.6));
		a = max(a, max(b1 * 0.85, b2 * 0.8));
		// kleine Glyphen ziehen hinauf
		float n = max(4.0, floor(umfang / 0.7));
		float gi = floor(w * n);
		float takt = 1.2;
		float hh = h - lauf * 2.2 - zufall(gi + 1.0) * takt;
		float zeile = floor(hh / takt);
		vec2 g = vec2((fract(w * n) - 0.5) * umfang / n, (0.5 - fract(hh / takt)) * takt) / px + 2.5;
		float z = glyphe(int(mod(zeile * 3.0 + gi * 5.0, 8.0)), g) * step(0.35, zufall(gi + zeile * 7.0));
		hell = max(hell, z);
		a = max(a, z * 0.95);
	}
	// Kopf beim Wachsen, Fuß
	float kopf = step(oben - h, 0.4) * step(wuchs, 0.995);
	float fuss = step(h, 0.14);
	hell = max(hell, max(kopf, fuss * 0.6));
	a = max(a, max(kopf, fuss * 0.8) * 0.9);
	// nah dran und drinnen nur ein Farbschleier: Bänder und Glyphen nähmen die Sicht
	float fern = smoothstep(0.9, 3.0, length(welt - CAMERA_POSITION_WORLD));
	hell *= fern;
	a = mix(deckung * 0.5, a, fern);
	a *= 1.0 - smoothstep(0.55, 1.0, h / hoehe);
	ALBEDO = mix(farbe.rgb, mix(farbe.rgb, vec3(1.0), 0.85), clamp(hell + puls * 0.45, 0.0, 1.0));
	ALPHA = clamp(a * (1.0 + 0.5 * puls), 0.0, 1.0);
}
"""

## Funken des Zerfalls: Würfel lösen sich vom Mantel, steigen und treiben nach außen. Zufall je Funke in INSTANCE_CUSTOM.
const FUNKEN_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float radius = 1.0;
uniform float weg = 0.0;
varying vec4 z;
void vertex() {
	z = INSTANCE_CUSTOM;
	float t = clamp(weg * 1.25 - z.y * 0.25, 0.0, 1.0);
	float w = z.x * 6.2831853;
	float r = radius * (1.0 + t * (0.4 + 1.3 * z.z));
	vec3 p = vec3(cos(w) * r, z.y * 5.0 + t * (0.5 + 2.0 * z.w) - t * t * 1.2, sin(w) * r);
	VERTEX = VERTEX * (0.5 + z.z) * step(0.001, t) * (1.0 - t * t) + p;
}
void fragment() {
	ALBEDO = mix(farbe.rgb, vec3(1.0), z.w > 0.65 ? 0.75 : 0.15);
}
"""
