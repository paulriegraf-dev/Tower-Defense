class_name HdKuppel
extends RefCounted
## 2.12. (Block BE3): Schildkuppel als halbe Kuppel im Raum (HD-2D und Ego-Sicht, alle Modi außer der Draufsicht [V];
## Paul 2.12.). Dieselben Waben, dasselbe Treffer-Flackern mit kleiner Welle und derselbe Bruch-Zerfall wie die
## 2D-Kuppel aus Block E (kuppel_waben.gd) – deren Listen (Treffer, Brüche) werden hier nur gelesen.
## Ein Shader, halb durchsichtig, von innen und außen sichtbar (cull_disabled), ein Durchgang ohne Tiefenpuffer-Tricks.
## Solange die 3D-Kuppel steht, zeichnet karte.gd die 2D-Kuppel nicht (`karte.waben_raum`).
## Teil von hd_ansicht.gd (`hd._kuppel`); die Regeln der Kuppeln bleiben in karte.gd.

const HOEHE := 0.75                   # Höhe der Kuppel im Verhältnis zum Radius (flache Halbkugel)
const WABE_FELDER := KuppelWaben.WABE * KuppelWaben.PX / Werte.ZELLE   # Mitte bis Ecke einer Wabe in Feldern (wie 2D)
const PX_FELDER := KuppelWaben.PX / Werte.ZELLE                       # ein Bildpunkt der Kuppel in Feldern
const TREFFER_MAX := 24               # wie KuppelWaben.TREFFER_MAX (Uniform-Array)
const TREFFER_HOEHE := deg_to_rad(50.0)   # Treffer höchstens so hoch auf der Kuppel (Lesbarkeit von der Seite)
## Farbe nach Besitzer: Schildgeneratoren baut nur der Technoclan – Cyan-Rampe wie die 2D-Kuppel (KuppelWaben.EIS).

static var an := true                 # false = 2D-Kuppel wie vorher (für Vergleichsbilder)
static var _shader: Shader
var hd: Node3D
var _meshes := {}                     # Schlüssel (Mitte der Kuppel) -> MeshInstance3D


func _init(besitzer: Node3D) -> void:
	hd = besitzer


static func shader() -> Shader:
	if _shader != null:
		return _shader
	_shader = Shader.new()
	_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float radius = 2.0;        // Felder (Kugel vor der Höhen-Stauchung)
uniform float wabe = 0.25;         // Mitte bis Ecke, Felder
uniform float px = 0.03125;        // Bildpunkt, Felder
uniform float spalten = 40.0;      // Waben rundum (ganzzahlig: keine Naht)
uniform float puls = 1.0;
uniform float bruch = -1.0;        // < 0: steht; 0..1: zerfällt
uniform float zeit_treffer = 0.35;
uniform int zahl = 0;
uniform vec2 treffer[24];          // Trefferpunkt in Waben-Koordinaten
uniform float alter[24];           // Sekunden seit dem Treffer
uniform vec4 eis0 : source_color = vec4(0.247, 0.486, 0.525, 1.0);
uniform vec4 eis1 : source_color = vec4(0.455, 0.702, 0.733, 1.0);
uniform vec4 eis2 : source_color = vec4(0.439, 0.816, 0.855, 1.0);
uniform vec4 eis3 : source_color = vec4(0.898, 0.910, 0.906, 1.0);
uniform vec4 kontur : source_color = vec4(0.082, 0.020, 0.125, 1.0);
varying vec3 lokal;

void vertex() {
	lokal = VERTEX;
}

// Wabe (Sechseck, Spitze oben), in der p liegt – wie KuppelWaben.wabe_bei.
vec2 wabe_bei(vec2 p) {
	float q = (sqrt(3.0) / 3.0 * p.x - p.y / 3.0) / wabe;
	float r = (2.0 / 3.0 * p.y) / wabe;
	float x = q; float z = r; float y = -x - z;
	float rx = round(x); float ry = round(y); float rz = round(z);
	float dx = abs(rx - x); float dy = abs(ry - y); float dz = abs(rz - z);
	if (dx > dy && dx > dz) { rx = -ry - rz; } else if (dy > dz) { ry = -rx - rz; } else { rz = -rx - ry; }
	return vec2(wabe * sqrt(3.0) * (rx + rz * 0.5), wabe * 1.5 * rz);
}

float sechseck(vec2 v) {
	float d = abs(v.x);
	d = max(d, abs(dot(v, vec2(0.5, 0.8660254))));
	d = max(d, abs(dot(v, vec2(0.5, -0.8660254))));
	return d;
}

void fragment() {
	if (lokal.y < -0.0005) { discard; }
	vec3 d = normalize(lokal);
	float az = atan(d.z, d.x);
	float el = asin(clamp(d.y, 0.0, 1.0));
	float periode = spalten * sqrt(3.0) * wabe;
	vec2 uv = vec2((az / 6.2831853 + 0.5) * periode, el * radius);
	uv = floor(uv / px) * px + px * 0.5;                    // Pixelstufen
	vec2 mitte = wabe_bei(uv);
	vec2 w = uv - mitte;
	float innen = wabe * 0.8660254;
	float kd = sechseck(w);
	float f = clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);   // Rand der Kuppel im Bild
	float licht = dot(d, normalize(vec3(-0.6, 0.7, -0.4)));
	vec3 farbe;
	float a;
	if (bruch >= 0.0) {
		// Bruch: unten (außen) zuerst, jede Wabe schrumpft und verblasst (wie KuppelWaben.zeichne)
		float fa = 1.0 - (mitte.y / radius) / 1.5707963;
		float eigen = clamp((bruch - (1.0 - fa) * 0.35) / 0.65, 0.0, 1.0);
		float s = innen * (1.0 - 0.6 * eigen);
		if (eigen >= 1.0 || kd > s) { discard; }
		bool rand = kd > s - px;
		farbe = rand ? eis2.rgb : eis1.rgb;
		a = (rand ? 0.95 : 0.35) * (1.0 - eigen);
	} else {
		bool kante = kd > innen - px;
		if (kante) {
			farbe = (licht > 0.55 && f > 0.6) ? eis3.rgb : eis2.rgb;
			a = 0.26 + 0.55 * f * f * f * f;
		} else {
			farbe = eis1.rgb;
			a = 0.06 + 0.12 * f * f;
		}
		if (uv.y < px) { farbe = eis2.rgb; a = 0.6; }          // Fuß der Kuppel: ein Bildpunkt heller Saum
		if (f > 0.985) { farbe = kontur.rgb; a = 0.7; }        // Umriss
		a *= puls;
		// Treffer: die getroffene Wabe flackert, eine kleine Welle läuft vom Trefferpunkt aus
		for (int i = 0; i < zahl; i++) {
			float al = alter[i];
			float k = al / zeit_treffer;
			if (k >= 1.0) { continue; }
			vec2 tw = wabe_bei(treffer[i]);
			vec2 dd = mitte - tw;
			dd.x = mod(dd.x + periode * 0.5, periode) - periode * 0.5;
			// getroffene Wabe voll, ihre Nachbarn schwächer (aus der Ego-Sicht ist eine einzelne Wabe zu klein)
			float nah = length(dd) < wabe * 0.5 ? 1.0 : (length(dd) < wabe * 1.9 ? 0.55 : 0.0);
			if (nah > 0.0 && fract(al * 24.0) < 0.65) {
				bool rand = kd > innen - px;
				farbe = rand ? eis3.rgb : eis2.rgb;
				a = max(a, 0.92 * nah * (1.0 - k));
			}
			vec2 dr = uv - treffer[i];
			dr.x = mod(dr.x + periode * 0.5, periode) - periode * 0.5;
			float wr = (8.0 + 50.0 * (1.0 - (1.0 - k) * (1.0 - k))) * px * 0.5;
			float ld = length(dr);
			if (abs(ld - wr) < px * 1.1) {
				farbe = eis3.rgb;
				a = max(a, 0.9 * (1.0 - k));
			} else if (ld < wr) {
				farbe = mix(farbe, eis2.rgb, 0.5);
				a = max(a, 0.22 * (1.0 - k));                       // die Welle hellt die Fläche kurz auf
			}
		}
	}
	ALBEDO = farbe;
	ALPHA = clamp(a, 0.0, 0.95);
}
"""
	return _shader


## Waben-Koordinaten eines Punkts auf der Kugel (Richtung `d`, Kugel ungestaucht) – wie im Shader.
static func waben_uv(d: Vector3, radius: float, spalten: float) -> Vector2:
	d = d.normalized()
	var az := atan2(d.z, d.x)
	var el := asin(clampf(d.y, 0.0, 1.0))
	return Vector2((az / TAU + 0.5) * spalten * sqrt(3.0) * WABE_FELDER, el * radius)


static func spalten_fuer(radius: float) -> float:
	return maxf(6.0, roundf(TAU * radius / (sqrt(3.0) * WABE_FELDER)))


func _mesh(schluessel: String) -> MeshInstance3D:
	if _meshes.has(schluessel):
		return _meshes[schluessel]
	var mi := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 1.0
	kugel.height = 2.0
	kugel.radial_segments = 48
	kugel.rings = 24
	mi.mesh = kugel
	var mat := ShaderMaterial.new()
	mat.shader = shader()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd.add_child(mi)
	_meshes[schluessel] = mi
	return mi


## Je Bild aus hd_ansicht.gd.
func weiter() -> void:
	var karte: Karte = hd.get("karte")
	if karte == null:
		return
	var zeigen: bool = an and not bool(hd.call("ist_draufsicht"))
	karte.waben_raum = zeigen
	var benutzt := {}
	if zeigen:
		var zeit: float = karte._zeit
		var w: KuppelWaben = karte.waben
		for k: Array in karte.kuppeln:
			var s := str(k[0])
			_zeige(_mesh(s), k[0], float(k[1]), -1.0, w._treffer, zeit)
			benutzt[s] = true
		for b: Array in w._brueche:
			var kb := (zeit - float(b[2])) / KuppelWaben.BRUCH_SEK
			var s := str(b[0])
			if kb < 0.0 or kb >= 1.0 or benutzt.has(s):
				continue
			_zeige(_mesh(s), b[0], float(b[1]), kb, [], zeit)
			benutzt[s] = true
	for s: String in _meshes.keys():
		if not benutzt.has(s):
			(_meshes[s] as Node3D).visible = false


func _zeige(mi: MeshInstance3D, mitte: Vector2, r_px: float, bruch: float, treffer: Array, zeit: float) -> void:
	var r := r_px / Werte.ZELLE
	mi.visible = true
	mi.position = Vector3(mitte.x / Werte.ZELLE, 0.0, (mitte.y - Werte.KARTE_OBEN) / Werte.ZELLE)
	mi.scale = Vector3(r, r * HOEHE, r)
	var m := mi.material_override as ShaderMaterial
	var spalten := spalten_fuer(r)
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("wabe", WABE_FELDER)
	m.set_shader_parameter("px", PX_FELDER)
	m.set_shader_parameter("spalten", spalten)
	m.set_shader_parameter("puls", 0.9 + 0.1 * sin(zeit * 2.0))
	m.set_shader_parameter("bruch", bruch)
	m.set_shader_parameter("zeit_treffer", KuppelWaben.TREFFER_SEK)
	var uvs := PackedVector2Array()
	var alter := PackedFloat32Array()
	for t: Array in treffer:
		var al := zeit - float(t[2])
		var p: Vector2 = t[1]
		if al < 0.0 or al >= KuppelWaben.TREFFER_SEK or p.distance_to(mitte) > r_px or uvs.size() >= TREFFER_MAX:
			continue
		# Punkt auf der Kugel über dem Treffer, höchstens TREFFER_HOEHE hoch: am Scheitel sieht man ihn von der Seite
		# kaum (streifender Blick), auf der Flanke gut. Von oben bleibt die Richtung wie in 2D.
		var flach := Vector2(p.x - mitte.x, p.y - mitte.y) / Werte.ZELLE
		var el := maxf(acos(clampf(flach.length() / r, 0.0, 1.0)), 0.0)
		el = minf(el, TREFFER_HOEHE)
		var richtung := flach.normalized() if flach.length() > 0.01 else Vector2(0, 1)
		uvs.append(waben_uv(Vector3(richtung.x * cos(el), sin(el), richtung.y * cos(el)), r, spalten))
		alter.append(al)
	m.set_shader_parameter("zahl", uvs.size())
	uvs.resize(TREFFER_MAX)
	alter.resize(TREFFER_MAX)
	m.set_shader_parameter("treffer", uvs)
	m.set_shader_parameter("alter", alter)
