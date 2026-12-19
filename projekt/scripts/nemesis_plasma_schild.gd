class_name NemesisPlasmaSchild
extends RefCounted
## Sturmschild des Plasmawerfers: ein Hex-Energiefeld vor ihm im Stil des Schilds von Sonde 7 (ego_sonde._schild_bild).
## Waben wachsen von der Mitte nach außen auf, in der Mitte zart und zum Rand kräftiger; ein Treffer läuft als helle Welle
## vom Trefferpunkt aus; beim Aufprall treiben die Waben auseinander und schrumpfen. Ein Shader für alles, nur Bild – die
## Mechanik (Winkel, Anteil) steht in nemesis_boss_plasma.gd.

const FARBE := Color("70d0da")
const HELL := Color("e5e8e7")
const WELLE_SEK := 0.4
const RADIUS := Vector2(0.95, 0.85)   # halbe Breite und Höhe des Felds (Felder)
const FLAECHE := 1.9                  # die Fläche ist so viel größer: dort hinein fliegen die Splitter

static var _shader: Shader
static var _form: QuadMesh
var knoten: MeshInstance3D = null
var stoff: ShaderMaterial = null
var bruch := -1.0                     # < 0: steht; sonst Sekunden seit dem Aufprall
var _t := 0.0
var _treffer_t := 9.0


static func shader() -> Shader:
	if _shader == null:
		_shader = ShaderHalter.shader("""
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec2 radius = vec2(0.95, 0.85);
uniform float wabe = 0.15;         // Mitte bis Ecke, Felder
uniform float px = 0.025;          // Bildpunkt, Felder
uniform float aufbau = 1.0;        // 0..1: von der Mitte nach außen
uniform float welle = 1.0;         // 0..1: Trefferwelle, 1 = keine
uniform vec2 treffer = vec2(0.0);
uniform float bruch = -1.0;        // < 0: steht; 0..1: zerspringt
uniform float puls = 0.5;
uniform vec4 farbe : source_color = vec4(0.439, 0.816, 0.855, 1.0);
uniform vec4 hell : source_color = vec4(0.898, 0.910, 0.906, 1.0);
varying vec2 lokal;

void vertex() {
	lokal = VERTEX.xy;
	VERTEX.z -= 0.28 * VERTEX.x * VERTEX.x;      // leicht um ihn herum gewölbt
}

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
	return max(d, abs(dot(v, vec2(0.5, -0.8660254))));
}

void fragment() {
	vec2 uv = floor(lokal / px) * px + px * 0.5;
	float weit = bruch < 0.0 ? 1.0 : 1.0 + 0.85 * (1.0 - (1.0 - bruch) * (1.0 - bruch));   // die Waben treiben auseinander
	vec2 mitte = wabe_bei(uv / weit);
	float kd = sechseck(uv - mitte * weit);
	float innen = wabe * 0.8660254 - px * 0.5;
	float d = length(mitte / radius);                                      // 0 Mitte .. 1 Rand
	if (d > 1.0) { discard; }
	float a;
	vec3 f = farbe.rgb;
	if (bruch >= 0.0) {
		float zufall = fract(sin(dot(mitte, vec2(127.1, 311.7))) * 43758.5453);
		float eigen = clamp((bruch - 0.25 * zufall) / 0.75, 0.0, 1.0);
		float s = innen * (1.0 - 0.75 * eigen);
		if (kd > s || eigen >= 1.0) { discard; }
		bool rand = kd > s - px;
		f = rand || bruch < 0.2 ? hell.rgb : farbe.rgb;
		a = (rand ? 0.95 : 0.5) * (1.0 - eigen * eigen);
	} else {
		if (d > aufbau * 1.05 || kd > innen) { discard; }
		bool kante = kd > innen - px;
		a = kante ? (0.34 + 0.16 * puls) + 0.42 * d * d : 0.07 + 0.11 * d * d;
		if (aufbau < 1.0) {
			float k = max(0.0, 1.0 - abs(d - aufbau) * 6.0);
			a += (kante ? 0.6 : 0.35) * k;
			f = mix(f, hell.rgb, k);
		}
		if (welle < 1.0) {
			float w = max(0.0, 1.0 - abs(length(mitte - treffer) - welle * 1.5) * 5.0) * (1.0 - welle);
			float nah = length(mitte - treffer) < wabe * 1.9 ? (1.0 - welle) : 0.0;
			a += (kante ? 0.7 : 0.45) * max(w, nah);
			f = mix(f, hell.rgb, max(w, nah));
		}
	}
	ALBEDO = f;
	a *= mix(0.25, 1.0, smoothstep(0.4, 2.0, -VERTEX.z));   // dicht vor der Kamera zart: Brakk sieht weiter den Boden
	ALPHA = clamp(a, 0.0, 0.92);
}
""")
	return _shader


static func neu(hd: Node3D) -> NemesisPlasmaSchild:
	var s := NemesisPlasmaSchild.new()
	if _form == null:
		_form = QuadMesh.new()
		_form.size = RADIUS * 2.0 * FLAECHE
		_form.subdivide_width = 12   # für die Wölbung
	s.stoff = ShaderMaterial.new()
	s.stoff.shader = shader()
	s.stoff.render_priority = 4
	s.stoff.set_shader_parameter("radius", RADIUS)
	s.stoff.set_shader_parameter("farbe", FARBE)
	s.stoff.set_shader_parameter("hell", HELL)
	s.stoff.set_shader_parameter("aufbau", 0.0)
	s.knoten = MeshInstance3D.new()
	s.knoten.mesh = _form
	s.knoten.material_override = s.stoff
	s.knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd.add_child(s.knoten)
	return s


## Ort (Mitte) und Laufrichtung.
func setze(wo: Vector3, r: Vector2) -> void:
	knoten.position = wo
	knoten.rotation.y = atan2(r.x, r.y)


## Treffer von außen am Ort `wo` (Welt): die Welle startet dort.
func getroffen(wo: Vector3) -> void:
	_treffer_t = 0.0
	var p := knoten.to_local(wo)
	stoff.set_shader_parameter("treffer", Vector2(clampf(p.x, -0.6, 0.6), clampf(p.y, -0.5, 0.5)))


## false = ausgeblendet, kann weg.
func weiter(dt: float) -> bool:
	if not is_instance_valid(knoten):
		return false
	_t += dt
	_treffer_t += dt
	stoff.set_shader_parameter("puls", 0.5 + 0.5 * sin(_t * 5.5))
	stoff.set_shader_parameter("welle", clampf(_treffer_t / WELLE_SEK, 0.0, 1.0))
	stoff.set_shader_parameter("aufbau", clampf(_t / Werte.BOSS_PLASMA_SCHILD_AUFBAU, 0.0, 1.0))
	if bruch >= 0.0:
		bruch += dt
		stoff.set_shader_parameter("bruch", clampf(bruch / Werte.BOSS_PLASMA_SCHILD_SPLITTER_SEK, 0.0, 1.0))
		if bruch >= Werte.BOSS_PLASMA_SCHILD_SPLITTER_SEK:
			weg()
			return false
	return true


func weg() -> void:
	if is_instance_valid(knoten):
		knoten.queue_free()
	knoten = null
