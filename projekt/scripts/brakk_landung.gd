class_name BrakkLandung
extends CanvasLayer
## 2.12. (Block L2/L3, Paul): Einstieg in den Brakk-Modus ohne Einsatz-Tafel und ohne Kameraflug – aus dem Schwarzen
## steht Brakk an seinem Startpunkt im Beam: Lichtsäule von oben, Funken, kurzer Schein, dann federt er ein.
## Funken und Klang sind die der Bergung (Befehl24Objekte.funken / beam_klang); die Säule steht um Brakks Augen und ist
## deshalb eine eigene Wand aus Lichtstreifen.
## Was früher auf das Schließen der Tafel wartete (Countdown, Verrat-Sequenz, Steuerung), wartet auf `laeuft()`.
## Solange Sonde 7 fragt (brakk_tutorial.gd), bleibt das Bild schwarz: erst die Antwort, dann die Landung.

const SCHWARZ := 0.3                     # Sekunden: aus dem Schwarzen
const BEAM_AB := 0.1                     # Lichtsäule, Funken und Klang
const DA := 0.6                          # Brakk steht: Schein, Waffen, Nachfedern
const SEK := 1.15                        # fertig
const BILDER_VORLAUF := 3                # so viele Bilder bleibt es schwarz (die HD-Ansicht baut noch)

var ego: EgoModus
var _t := -1.0                           # Sekunden seit dem Start (-1 = keine Landung)
var _bilder := 0
var _gebeamt := false
var _steht := false
var _schwarz: ColorRect
var _schein: ColorRect
var _wand: MeshInstance3D = null
var _wand_mat: ShaderMaterial = null


func _init(e: EgoModus) -> void:
	ego = e


func _ready() -> void:
	layer = 29                           # über der Ego-Sicht und den Inseln, unter Sonde 7 (30) und dem Pausenmenü
	_schwarz = _flaeche(Color.BLACK)
	_schein = _flaeche(Color(EgoModus.LICHT.lightened(0.35), 0.0))
	visible = false


func _flaeche(farbe: Color) -> ColorRect:
	var c := ColorRect.new()
	c.color = farbe
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c


func starten() -> void:
	_t = 0.0
	_bilder = 0
	_gebeamt = false
	_steht = false
	visible = true
	_schwarz.color.a = 1.0
	_schein.color.a = 0.0
	var o: Order24 = ego.spiel.order24
	if o != null and o.arena == null and not o.schild_mitten.is_empty():
		var zum_hq := (o.schild_mitten[0] as Vector2) - ego.brakk.position   # wie in der Verrat-Sequenz: kein Ruck danach
		ego.gier = atan2(-zum_hq.x, -zum_hq.y)


func laeuft() -> bool:
	return _t >= 0.0


## Anzeigen und Waffen der Ego-Sicht erst, wenn Brakk steht.
func verdeckt() -> bool:
	return _t >= 0.0 and not _steht


## Jedes Bild (Echtzeit), von der Ego-Sicht aus.
func weiter(echt: float) -> void:
	if _t < 0.0:
		return
	var tut: Variant = ego.spiel.tutorial
	if tut is BrakkTutorial and (tut as BrakkTutorial).braucht_maus():
		Ladebild.schwarz_weg()           # darunter liegt das eigene Schwarz
		return
	_bilder += 1
	if _bilder <= BILDER_VORLAUF:
		return
	Ladebild.schwarz_weg()
	_t += echt
	_schwarz.color.a = 1.0 - clampf(_t / SCHWARZ, 0.0, 1.0)
	if not _gebeamt and _t >= BEAM_AB:
		_gebeamt = true
		_beam()
	if not _steht and _t >= DA:
		_steht = true
		ego._delle = 1.0
		ego._trauma = minf(1.0, ego._trauma + 0.3)
		ego._rueckstoss[0] = 0.9
		ego._rueckstoss[1] = 0.9
	# Schein: steigt bis DA steil an und fällt danach weich ab
	var schein := (_t - BEAM_AB) / (DA - BEAM_AB) if _t < DA else (SEK - _t) / (SEK - DA)
	_schein.color.a = 0.7 * pow(clampf(schein, 0.0, 1.0), 2.5)
	if _wand != null:
		_wand.position = ego._fuss3d() + Vector3(0, 3.0, 0)
		_wand_mat.set_shader_parameter("lauf", _t)
		_wand_mat.set_shader_parameter("staerke", clampf((_t - BEAM_AB) / 0.15, 0.0, 1.0))
		_wand_mat.set_shader_parameter("offen", clampf((_t - DA) / (SEK - DA), 0.0, 1.0))
	if _t >= SEK:
		_t = -1.0
		visible = false
		if _wand != null:
			_wand.queue_free()
			_wand = null


func _beam() -> void:
	var fuss := ego._fuss3d()
	for i in 3:
		Befehl24Objekte.funken(ego.hd, fuss, EgoModus.LICHT if i % 2 == 0 else Order24.TECHNO_FARBE, 4.0 + i)
	Ton.spiele(ego.spiel, Befehl24Objekte.beam_klang())
	var zyl := CylinderMesh.new()
	zyl.top_radius = 0.75
	zyl.bottom_radius = 0.75
	zyl.height = 7.0
	zyl.radial_segments = 24
	zyl.rings = 0
	zyl.cap_top = false
	zyl.cap_bottom = false
	var sh := Shader.new()
	sh.code = WAND_SHADER
	_wand_mat = ShaderMaterial.new()
	_wand_mat.shader = sh
	_wand_mat.set_shader_parameter("farbe", EgoModus.LICHT)
	_wand_mat.set_shader_parameter("farbe2", Order24.TECHNO_FARBE)
	_wand = MeshInstance3D.new()
	_wand.mesh = zyl
	_wand.material_override = _wand_mat
	_wand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(_wand)
	_wand.position = fuss + Vector3(0, 3.0, 0)


## Das Innere der Säule: grobe Lichtstreifen laufen von oben herab; nach der Ankunft öffnet sie sich von unten nach oben.
const WAND_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform vec4 farbe2 : source_color = vec4(1.0);
uniform float lauf = 0.0;
uniform float staerke = 0.0;
uniform float offen = 0.0;
float zufall(float x) {
	return fract(sin(x * 91.17) * 43758.5453);
}
void fragment() {
	float spalte = floor(UV.x * 220.0);
	float y = UV.y * 2.0;   // 0 oben, 1 unten
	float tempo = 0.9 + 1.5 * zufall(spalte);
	float lang = 5.0 + 14.0 * zufall(spalte + 2.0);
	float zeile = floor((y - lauf * tempo) * lang);
	float an = step(0.6, zufall(zeile * 7.0 + spalte * 3.0));
	float rand = step(y, 1.0 - offen * 1.05);
	vec3 c = mix(farbe2.rgb, farbe.rgb, step(0.45, zufall(spalte + 4.0)));
	ALBEDO = c * (0.1 + 0.75 * an * (0.35 + 0.65 * zufall(spalte + 8.0))) * staerke * rand * (1.0 - 0.6 * offen);
}
"""
