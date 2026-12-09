class_name BodenFeuer
extends Node2D
## 2.12. (Block R): Flammenteppich und Plasmagel der neuen Grafik auf der Grafikkarte. Dieselbe Rechnung wie vorher in
## effekte.gd (Zellen zu 4 Weltpixeln, Hitze 1 − Abstand/Radius, überlappende Felder verschmelzen, Flammenzungen über dem
## Rand, Waffenglut- bzw. Plasmagel-Rampe) – auf dem Prozessor kosteten 20 Brandfelder rund 50 ms je Bild.
## Je Feld ein Rechteck; jede Zelle zeichnet nur das erste Feld, das sie trifft, und summiert dabei alle Felder. Felder mit
## Erdwall oder Bau bleiben frei (kleines Bild der Karte, `belegt`).

const HOECHSTENS := 64      # so viele Felder kennt der Shader; bei mehr gelten die jüngsten

const GEMEINSAM := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 felder[64];        // Mitte, Radius, Deckkraft
uniform int anzahl = 0;
uniform float takt = 0.0;
uniform float zeit = 0.0;
uniform sampler2D belegt : filter_nearest, repeat_disable;
uniform vec2 ecke;              // Weltpunkt der linken oberen Karten-Ecke
uniform vec2 zellen;            // Größe der Karte in Feldern
uniform float zelle = 64.0;
varying vec2 welt;
varying flat int nr;

void vertex() {
	welt = VERTEX;
	nr = int(round(COLOR.r * 255.0));
}

float rausch(float x, float y) {
	return fract(sin(x * 12.9898 + y * 78.233) * 43758.5453);
}

float glatt(float x, float y) {
	float ix = floor(x);
	float iy = floor(y);
	float fx = x - ix;
	float fy = y - iy;
	fx = fx * fx * (3.0 - 2.0 * fx);
	fy = fy * fy * (3.0 - 2.0 * fy);
	return mix(mix(rausch(ix, iy), rausch(ix + 1.0, iy), fx), mix(rausch(ix, iy + 1.0), rausch(ix + 1.0, iy + 1.0), fx), fy);
}

bool verdeckt(vec2 p) {
	vec2 f = floor((p - ecke) / zelle);
	if (f.x < 0.0 || f.y < 0.0 || f.x >= zellen.x || f.y >= zellen.y) { return false; }
	return texelFetch(belegt, ivec2(f), 0).r > 0.5;
}
"""

const FEUER := """
void fragment() {
	vec2 p = floor(welt / 4.0) * 4.0 + 2.0;
	float auf = glatt(p.x / 16.0, (p.y + takt * 6.0) / 12.0);
	float fein = rausch(floor(p.x / 4.0), floor(p.y / 4.0) + takt * 7.0);
	float summe = 0.0;
	float stark = 0.0;
	float a = 0.0;
	int stufe = -1;
	bool meins = true;
	for (int j = 0; j < anzahl; j++) {
		vec4 f = felder[j];
		float d = distance(p, f.xy) / f.z;
		float grenze = 1.0 + (p.y < f.y ? 0.32 * (f.y - p.y) / f.z : 0.0);
		if (d > grenze) { continue; }
		if (j < nr) { meins = false; break; }
		if (d <= 1.0) {
			summe += 1.0 - d;
			stark = max(stark, 1.0 - d);
			a = max(a, f.w);
		} else if (auf > 0.62 + (d - 1.0) * 1.6 && fein > 0.25) {
			stufe = max(stufe, auf > 0.8 ? 1 : 0);
			a = max(a, f.w);
		}
	}
	if (!meins || verdeckt(p)) { discard; }
	float w = min(1.0, stark + min(0.2, (summe - stark) * 0.5));
	if (w > 0.0) {
		float d = 1.0 - w;
		float hitze = w * 0.6 + auf * 0.62 + fein * 0.12 - 0.08;
		float rand = smoothstep(0.78, 1.0, d);
		if (hitze > rand * 0.85 && !(rand > 0.0 && fein < rand * 0.55)) {
			stufe = max(stufe, clamp(int(hitze * 3.4), 0, 3));
		}
	}
	if (stufe < 0) { discard; }
	vec3 c = stufe == 0 ? vec3(0.478, 0.290, 0.184) : (stufe == 1 ? vec3(0.816, 0.314, 0.227) : (stufe == 2 ? vec3(0.910, 0.580, 0.353) : vec3(0.933, 0.843, 0.820)));
	COLOR = vec4(c, a);
}
"""

const GEL := """
uniform vec3 rampe[6];          // 9.12.: Farbrampe (BodenFeuer.GEL_RAMPE oder eigene)
void fragment() {
	vec2 p = floor(welt / 4.0) * 4.0 + 2.0;
	float summe = 0.0;
	float a = 0.0;
	bool meins = true;
	for (int j = 0; j < anzahl; j++) {
		vec4 f = felder[j];
		float d = distance(p, f.xy) / f.z;
		if (d > 1.0) { continue; }
		if (j < nr) { meins = false; break; }
		summe += 1.0 - d;
		a = max(a, f.w);
	}
	if (!meins || summe <= 0.0 || verdeckt(p)) { discard; }
	float kante = min(1.0, summe) - 0.06 - glatt(p.x / 20.0 + takt * 0.15, p.y / 20.0) * 0.18;
	if (kante <= 0.0) { discard; }
	int stufe = 1;
	if (kante > 0.1) {
		float glanz = glatt(p.x / 24.0 - takt * 0.12, p.y / 24.0 + takt * 0.06);
		stufe = glanz < 0.55 ? 2 : (glanz < 0.78 ? 3 : 4);
		float blase = rausch(floor(p.x / 12.0), floor(p.y / 12.0));
		float phase = fract(zeit * 0.7 + blase * 3.0);
		if (blase > 0.86 && phase < 0.25) { stufe = phase < 0.12 ? 5 : 4; }
	} else if (kante < 0.05) {
		stufe = 0;
	}
	COLOR = vec4(rampe[stufe], a);
}
"""

## Plasmagel-Rampe (vorher fest im Shader).
const GEL_RAMPE := [Color(0.082, 0.020, 0.125), Color(0.157, 0.082, 0.243), Color(0.392, 0.255, 0.439), Color(0.522, 0.388, 0.569),
	Color(0.690, 0.561, 0.690), Color(0.933, 0.843, 0.820)]

static var _shader := {}
static var _belegt: ImageTexture = null
static var _belegt_stand := 0

var feuer := true
var _felder: Array = []      # [Mitte, Radius, Deckkraft]


## 9.12. (Paul: Bodeneffekte auf den Boden): `rampe` = 6 Farben dunkel → hell für Lachen (Plasmagel-Standard; Plasma-
## und Eis-Pfützen der Plasmaleitung nehmen ihre eigenen).
func _init(ist_feuer: bool, rampe: Array = []) -> void:
	feuer = ist_feuer
	if not _shader.has(feuer):
		var s := Shader.new()
		s.code = GEMEINSAM + (FEUER if feuer else GEL)
		_shader[feuer] = s
	var m := ShaderMaterial.new()
	m.shader = _shader[feuer]
	if not feuer:
		var v := PackedVector3Array()
		for c: Color in (rampe if rampe.size() == 6 else GEL_RAMPE):
			v.append(Vector3(c.r, c.g, c.b))
		m.set_shader_parameter("rampe", v)
	material = m


## Felder dieses Bilds setzen (leer = nichts zu sehen).
func setze(felder: Array, karte: Karte, t: float) -> void:
	if felder.is_empty() and _felder.is_empty():
		return
	_felder = felder.slice(maxi(0, felder.size() - HOECHSTENS))
	var m := material as ShaderMaterial
	var v := PackedVector4Array()
	for f: Array in _felder:
		v.append(Vector4((f[0] as Vector2).x, (f[0] as Vector2).y, f[1], f[2]))
	m.set_shader_parameter("anzahl", v.size())
	v.resize(HOECHSTENS)
	m.set_shader_parameter("felder", v)
	m.set_shader_parameter("takt", fmod(floorf(t * (12.0 if feuer else 8.0)), 2048.0))
	m.set_shader_parameter("zeit", fmod(t, 1000.0))
	m.set_shader_parameter("ecke", karte.position if karte != null else Vector2.ZERO)
	m.set_shader_parameter("zellen", Vector2(Werte.SPALTEN, Werte.ZEILEN))
	m.set_shader_parameter("zelle", float(Werte.ZELLE))
	m.set_shader_parameter("belegt", _belegt_bild(karte))
	queue_redraw()


static func _belegt_bild(karte: Karte) -> ImageTexture:
	var stand := [karte.feld.keys(), Werte.SPALTEN, Werte.ZEILEN].hash() if karte != null else 1
	if _belegt == null or stand != _belegt_stand:
		_belegt_stand = stand
		var img := Image.create(Werte.SPALTEN, Werte.ZEILEN, false, Image.FORMAT_R8)
		if karte != null:
			for z: Vector2i in karte.feld:
				if karte.in_karte(z):
					img.set_pixelv(z, Color.WHITE)
		_belegt = ImageTexture.create_from_image(img)
	return _belegt


func _draw() -> void:
	for i in _felder.size():
		var m: Vector2 = _felder[i][0]
		var r: float = _felder[i][1]
		var oben := r * (1.5 if feuer else 1.0)   # Flammenzungen reichen oben über den Radius hinaus
		var von := Vector2(m.x - r, m.y - oben).snapped(Vector2(4, 4)) - Vector2(4, 4)
		var bis := (m + Vector2(r, r)).snapped(Vector2(4, 4)) + Vector2(4, 4)
		draw_rect(Rect2(von, bis - von), Color(i / 255.0, 0.0, 0.0, 1.0))
