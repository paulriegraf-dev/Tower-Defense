class_name BrakkKulisse
extends Node3D
## 2.12. (Block L1, Paul): Himmel und Kulisse der Ego-Sicht – gemalter Himmel (Verlauf, Sonne oder Mond mit Sternen,
## ziehende Wolken) und drei Panorama-Lagen hintereinander (Bergkette, bewaldete Hügel, nahe Baumlinie).
## Hängt an der HD-Ansicht, solange die Ego-Sicht läuft (ego_modus.gd); danach ist dort alles wie vorher. Die Draufsicht
## des Normalmodus kennt diese Datei nicht.
## Stimmung je Modus (STIMMUNG): Classic Abend · Befehl 24 Nacht mit Mond · Bossarena Glut · Übungsgelände heller Morgen.
## Leistung: alles unbeleuchtet, kein Schatten, ein Durchgang; harte Kanten statt Durchsicht (kein Übermalen).
## Am Handy nur Himmel und eine Lage (die Hügel), keine Wolken.
## Bilder: assets/neu/kulisse/ego/, gebaut mit werkzeuge/kulisse_bauen.gd.

const ORDNER := "kulisse/ego/"
## Lagen von hinten nach vorn: [Bild, Abstand hinter dem Rand der Landschaft, wie oft ringsum, Fuß (Felder), Anteil Dunst]
const LAGEN := [["ferne", 24.0, 3, 8.5, 0.42], ["huegel", 11.0, 3, 0.0, 0.2], ["wald", 1.5, 6, -4.0, 0.04]]
const LAGE_TOUCH := ["huegel", 4.0, 3, -4.0, 0.15]
const HIMMEL_RADIUS := 300.0
const WOLKEN_RADIUS := 240.0
const WOLKEN_PUNKT := 0.0029             # Bogenmaß je Bildpunkt
const WOLKEN_BILDER: Array[Rect2] = [Rect2(16, 20, 226, 40), Rect2(16, 70, 222, 52), Rect2(16, 140, 226, 34), Rect2(20, 186, 224, 54)]

## verlauf = vom Horizont nach oben · licht = Richtung von Sonne/Mond [Seite in Grad, Höhe in Grad]; Seite 0 = Westen
## (dorthin schaut Brakk am Anfang), positiv = rechts davon · toenung = Farbe der Panoramen · dunst = Farbe der Ferne
const STIMMUNG := {
	"classic": {   # Abend
		"verlauf": ["f2b06a", "e58c56", "c9705a", "9a5a68", "6f4d72", "4a3f68", "322f56", "232345"],
		"gestirn": "sonne", "licht": [11.0, 9.5], "lichtfarbe": "ffe9a8", "schein": "f7b060", "sterne": 0.12,
		"wolke": ["6f4b66", "a85f62", "f0a468"], "toenung": "e6c0b4", "dunst": "a86a68"},
	"befehl24": {   # Nacht
		"verlauf": ["3a4668", "2c3a5c", "222f50", "1a2543", "141c37", "0f162c", "0b1022", "080b19"],
		"gestirn": "mond", "licht": [28.0, 27.0], "lichtfarbe": "dfe8f2", "schein": "4a5c86", "sterne": 1.0,
		"wolke": ["4a5878", "2c3652", "1c2440"], "toenung": "667699", "dunst": "26324f"},
	"bossarena": {   # Glut
		"verlauf": ["c8562e", "a03f2c", "75302c", "50252a", "371c26", "251522", "180f1b", "0f0a14"],
		"gestirn": "", "licht": [0.0, -2.0], "lichtfarbe": "ffb060", "schein": "e8743a", "sterne": 0.0,
		"wolke": ["2a1a22", "43242a", "a0482e"], "toenung": "a0625a", "dunst": "642c2a"},
	"uebung": {   # heller Morgen
		"verlauf": ["e6e8d6", "cfe0dc", "b0d2de", "90bfdb", "74a9d2", "6299c9", "558bbd", "4c80b2"],
		"gestirn": "sonne", "licht": [70.0, 32.0], "lichtfarbe": "fff6d0", "schein": "e6eef0", "sterne": 0.0,
		"wolke": ["fbf8ee", "d6dde2", "a9b8c8"], "toenung": "f4f6f2", "dunst": "b4cbd4"},
}

var ego: EgoModus
var modus := ""
var _himmel: ShaderMaterial
var _lagen: Array[ShaderMaterial] = []
var _wolken: Array[MeshInstance3D] = []
var _wolken_mat: ShaderMaterial
var _versteckt: Array[Sprite3D] = []     # Bergbilder der Übersicht
var _env: Environment = null
var _nebel_alt: Array = []               # [Farbe, Anfang, Ende]


func _init(e: EgoModus) -> void:
	ego = e


func _ready() -> void:
	var berge: Texture2D = ego.karte.neu_bild("kulisse/berge.png")
	for c: Node in ego.hd.get_children():
		if c is Sprite3D and (c as Sprite3D).texture == berge and (c as Sprite3D).visible:
			(c as Sprite3D).visible = false
			_versteckt.append(c)
		elif c is WorldEnvironment:
			_env = (c as WorldEnvironment).environment
	if _env != null:
		_nebel_alt = [_env.fog_light_color, _env.fog_depth_begin, _env.fog_depth_end]
	position = Vector3(float(Werte.SPALTEN) / 2.0, 0.0, float(Werte.ZEILEN) / 2.0)
	var touch := Touch.ohne_maus()
	_baue_himmel()
	for l: Array in ([LAGE_TOUCH] if touch else LAGEN):
		_baue_lage(l)
	if not touch:
		_baue_wolken()
	_setze_stimmung(_soll())


func _process(delta: float) -> void:
	var soll := _soll()
	if soll != modus:
		_setze_stimmung(soll)
	var echt := delta / maxf(Engine.time_scale, 0.01)
	for i in _wolken.size():
		_wolken[i].rotation.y += echt * (0.0022 + 0.0016 * i)


## Alles zurück, wie es die HD-Ansicht ohne Ego-Sicht hatte.
func beenden() -> void:
	for b in _versteckt:
		if is_instance_valid(b):
			b.visible = true
	if _env != null:
		_env.fog_light_color = _nebel_alt[0]
		_env.fog_depth_begin = _nebel_alt[1]
		_env.fog_depth_end = _nebel_alt[2]
	queue_free()


func _soll() -> String:
	var spiel: Node = ego.spiel
	if spiel.order24 != null:
		return "bossarena" if BrakkBossarena.aktiv() else "befehl24"
	if BrakkTutorial.direkt or (spiel.tutorial is BrakkTutorial and not (spiel.tutorial as BrakkTutorial).braucht_maus()):
		return "uebung"
	return "classic"


func _setze_stimmung(m: String) -> void:
	modus = m
	var s: Dictionary = STIMMUNG[m]
	var stufen: Array = s["verlauf"]
	var bild := Image.create(stufen.size(), 1, false, Image.FORMAT_RGB8)
	for i in stufen.size():
		bild.set_pixel(i, 0, Color(str(stufen[i])))
	_himmel.set_shader_parameter("verlauf", ImageTexture.create_from_image(bild))
	var seite := deg_to_rad(float(s["licht"][0]))
	var hoch := deg_to_rad(float(s["licht"][1]))
	_himmel.set_shader_parameter("licht", Vector3(-cos(seite) * cos(hoch), sin(hoch), -sin(seite) * cos(hoch)))
	_himmel.set_shader_parameter("sonne", s["gestirn"] == "sonne")
	_himmel.set_shader_parameter("mond", s["gestirn"] == "mond")
	_himmel.set_shader_parameter("lichtfarbe", Color(str(s["lichtfarbe"])))
	_himmel.set_shader_parameter("schein", Color(str(s["schein"])))
	_himmel.set_shader_parameter("sterne", float(s["sterne"]))
	for mat in _lagen:
		mat.set_shader_parameter("toenung", Color(str(s["toenung"])))
		mat.set_shader_parameter("dunst", Color(str(s["dunst"])))
	if _wolken_mat != null:
		_wolken_mat.set_shader_parameter("hell", Color(str(s["wolke"][0])))
		_wolken_mat.set_shader_parameter("mittel", Color(str(s["wolke"][1])))
		_wolken_mat.set_shader_parameter("dunkel", Color(str(s["wolke"][2])))
	if _env != null:
		_env.fog_light_color = Color(str(s["dunst"])).darkened(0.25)
		_env.fog_depth_begin = 26.0
		_env.fog_depth_end = 110.0


# ------------------------------------------------------------------ Bau

func _netz(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _stoff(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _baue_himmel() -> void:
	var k := SphereMesh.new()
	k.radius = HIMMEL_RADIUS
	k.height = HIMMEL_RADIUS * 2.0
	k.radial_segments = 24
	k.rings = 12
	_himmel = _stoff(HIMMEL_SHADER)
	_himmel.set_shader_parameter("mond_bild", ego.karte.neu_bild(ORDNER + "mond.png"))
	_netz(k, _himmel)


func _baue_lage(l: Array) -> void:
	var tex: Texture2D = ego.karte.neu_bild(ORDNER + str(l[0]) + ".png")
	if tex == null:
		return
	# der Ring liegt hinter der Ecke der Landschaft – auch auf größeren Karten
	var rand := Vector2(Werte.SPALTEN / 2.0 + HdAnsicht.UMLAND, Werte.ZEILEN / 2.0 + HdAnsicht.UMLAND).length()
	var radius := rand + float(l[1])
	var hoch := TAU * radius / (float(l[2]) * tex.get_width()) * tex.get_height()   # quadratische Bildpunkte
	var zyl := CylinderMesh.new()
	zyl.top_radius = radius
	zyl.bottom_radius = radius
	zyl.height = hoch
	zyl.radial_segments = 96
	zyl.rings = 0
	zyl.cap_top = false
	zyl.cap_bottom = false
	var mat := _stoff(LAGE_SHADER)
	mat.set_shader_parameter("bild", tex)
	mat.set_shader_parameter("mal", float(l[2]))
	mat.set_shader_parameter("anteil", float(l[4]))
	_netz(zyl, mat).position.y = float(l[3]) + hoch / 2.0
	_lagen.append(mat)


## Zwei Wolkenringe (tief und hoch), jeder ein einziges Netz; sie drehen sich verschieden schnell.
func _baue_wolken() -> void:
	var tex: Texture2D = ego.karte.neu_bild(ORDNER + "wolken.png")
	if tex == null:
		return
	_wolken_mat = _stoff(WOLKEN_SHADER)
	_wolken_mat.set_shader_parameter("bild", tex)
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 24
	for ring: Array in [[9, 15.0, 26.0], [7, 33.0, 52.0]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var anzahl := int(ring[0])
		for i in anzahl:
			var r: Rect2 = WOLKEN_BILDER[(i * 3 + zufall.randi() % 2) % WOLKEN_BILDER.size()]
			var az := TAU * (i + zufall.randf_range(-0.25, 0.25)) / anzahl
			var el := deg_to_rad(zufall.randf_range(float(ring[1]), float(ring[2])))
			_wolke(st, r, Vector2(tex.get_size()), az, el, zufall.randf() < 0.5)
		_wolken.append(_netz(st.commit(), _wolken_mat))


## Eine Wolke als ebenes Bild quer zum Blick – so biegt sie sich auch hoch am Himmel nicht um den Zenit.
func _wolke(st: SurfaceTool, r: Rect2, bg: Vector2, az: float, el: float, spiegeln: bool) -> void:
	var mitte := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
	var quer := Vector3(-sin(az), 0.0, cos(az)) * r.size.x * WOLKEN_PUNKT
	var hoch := quer.cross(mitte).normalized() * r.size.y * WOLKEN_PUNKT
	if hoch.y < 0.0:
		hoch = -hoch
	for p: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv((r.position + Vector2(1.0 - p.x if spiegeln else p.x, p.y) * r.size) / bg)
		st.add_vertex((mitte + quer * (p.x - 0.5) + hoch * (0.5 - p.y)) * WOLKEN_RADIUS)


const LAGE_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
uniform sampler2D bild : source_color, filter_nearest, repeat_enable;
uniform float mal = 3.0;
uniform float anteil = 0.2;
uniform vec4 toenung : source_color = vec4(1.0);
uniform vec4 dunst : source_color = vec4(0.5, 0.5, 0.5, 1.0);
void fragment() {
	vec4 c = texture(bild, vec2(UV.x * mal, UV.y * 2.0));
	if (c.a < 0.5) {
		discard;
	}
	// nach unten (zum Fuß hin) mehr Dunst, in vier Stufen wie gemalt
	float tief = floor(UV.y * 2.0 * 4.0) / 4.0;
	ALBEDO = mix(c.rgb * toenung.rgb, dunst.rgb, clamp(anteil * (0.7 + 0.8 * tief), 0.0, 1.0));
}
"""

const WOLKEN_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
uniform sampler2D bild : source_color, filter_nearest;
uniform vec4 hell : source_color = vec4(1.0);
uniform vec4 mittel : source_color = vec4(0.8);
uniform vec4 dunkel : source_color = vec4(0.6);
void fragment() {
	vec4 c = texture(bild, UV);
	if (c.a < 0.5) {
		discard;
	}
	float l = sqrt(c.g);   // zurück auf die gemalte Helligkeit
	ALBEDO = l > 0.86 ? hell.rgb : (l > 0.7 ? mittel.rgb : dunkel.rgb);
}
"""

## Himmel in festen Bildpunkten der Kugel (PUNKT Bogenmaß; nach oben weniger je Zeile, damit nichts zusammenläuft).
## Verlauf in Stufen mit geordnetem Raster, Sonne mit Ringen, Mond als Bild, Sterne mit leichtem Flimmern.
const HIMMEL_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
const float PUNKT = 0.0029;
uniform sampler2D verlauf : source_color, filter_nearest;
uniform sampler2D mond_bild : source_color, filter_nearest;
uniform vec3 licht = vec3(-1.0, 0.1, 0.0);
uniform vec4 lichtfarbe : source_color = vec4(1.0);
uniform vec4 schein : source_color = vec4(1.0);
uniform bool sonne = false;
uniform bool mond = false;
uniform float sterne = 0.0;
varying vec3 welt;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float raster(vec2 p) {   // Bayer 4×4, 0..1
	vec2 q = mod(p, 4.0);
	vec2 b = floor(q / 2.0);
	vec2 a = mod(q, 2.0);
	float fein = abs(a.x - a.y) * 2.0 + a.y;
	float grob = abs(b.x - b.y) * 2.0 + b.y;
	return (fein * 4.0 + grob + 0.5) / 16.0;
}

void fragment() {
	vec3 d = normalize(welt - CAMERA_POSITION_WORLD);
	float zeile = floor(asin(clamp(d.y, -1.0, 1.0)) / PUNKT);
	float el = (zeile + 0.5) * PUNKT;
	float n = max(8.0, floor(TAU * cos(el) / PUNKT));
	float spalte = floor((atan(d.z, d.x) / TAU + 0.5) * n);
	float az = ((spalte + 0.5) / n - 0.5) * TAU;
	vec3 q = vec3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
	float r = raster(vec2(spalte, zeile + 1024.0));
	float stufen = float(textureSize(verlauf, 0).x);
	float h = pow(clamp(el / 1.35, 0.0, 1.0), 0.62) * (stufen - 1.0);
	float i = floor(h) + step(r, smoothstep(0.25, 0.75, fract(h)));   // nur der Übergang ist gerastert
	vec3 c = texture(verlauf, vec2((min(i, stufen - 1.0) + 0.5) / stufen, 0.5)).rgb;
	float a = acos(clamp(dot(q, licht), -1.0, 1.0));
	// Schein in vier Stufen, die Ränder gerastert
	float weit = sonne ? 0.42 : (mond ? 0.2 : 0.9);
	float s = clamp(1.0 - a / weit, 0.0, 1.0);
	s = (floor(s * 4.0) + step(r, smoothstep(0.25, 0.75, fract(s * 4.0)))) / 4.0;
	c = mix(c, schein.rgb, s * (sonne ? 0.6 : 0.45));
	if (sterne > 0.0 && el > 0.02) {
		vec2 zelle = floor(vec2(spalte, zeile) / 7.0);
		float z = zufall(zelle);
		vec2 wo = floor(vec2(zufall(zelle + 17.0), zufall(zelle + 41.0)) * 7.0);
		vec2 in_zelle = vec2(spalte, zeile) - zelle * 7.0;
		float nah = abs(in_zelle.x - wo.x) + abs(in_zelle.y - wo.y);
		float gross = z > 0.975 ? 1.5 : 0.5;   // wenige große mit Strahlen
		if (z > 0.62 && nah < gross) {
			float stark = (z > 0.86 ? 1.0 : 0.55) * (nah > 0.5 ? 0.5 : 1.0);
			float flimmern = 0.75 + 0.25 * sin(TIME * (1.0 + 2.0 * zufall(zelle + 5.0)) + z * 90.0);
			vec3 farbe = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.86, 0.66), step(0.8, zufall(zelle + 9.0)));
			c = mix(c, farbe, stark * flimmern * sterne * smoothstep(0.02, 0.35, el));
		}
	}
	if (sonne) {
		c = mix(c, mix(lichtfarbe.rgb, schein.rgb, 0.45), step(a, 0.066));
		c = mix(c, lichtfarbe.rgb, step(a, 0.052));
	}
	if (mond && a < 0.13) {
		vec3 rechts = normalize(cross(licht, vec3(0.0, 1.0, 0.0)));
		vec3 hoch = cross(rechts, licht);
		vec2 uv = floor(vec2(dot(q, rechts), -dot(q, hoch)) / PUNKT + 32.0);
		if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 64.0 && uv.y < 64.0) {
			vec4 m = texture(mond_bild, (uv + 0.5) / 64.0);
			c = m.a > 0.5 ? m.rgb * lichtfarbe.rgb : c;
		}
	}
	ALBEDO = c;
}
"""
