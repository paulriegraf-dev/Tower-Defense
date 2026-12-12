class_name ShaderHalter
## 12.12. (Paul: im Browser hakt jeder Schuss und jeder Spell, Laufen ist flüssig): Godot gibt den Shader eines
## StandardMaterial3D frei, sobald das letzte Material mit derselben Merkmal-Kombination verschwindet. Effekte (Schuss,
## Einschlag, Lichtbauten) leben nur Bruchteile von Sekunden – beim nächsten Schuss musste der Shader neu übersetzt
## werden. Am PC hält der Grafiktreiber übersetzte Shader vor, im Browser kostet jede Übersetzung einen spürbaren Hänger.
## Darum bleibt je Merkmal-Kombination eine Kopie des Materials für die ganze Sitzung liegen – dann bleibt ihr Shader.

static var _halter := {}


## Für jeden neuen Knoten (SceneTree.node_added): Materialien der 3D-Geometrie merken – einen Schritt später, wenn
## sie fertig eingestellt sind.
static func neu(n: Node) -> void:
	if n is GeometryInstance3D:
		_pruefe.call_deferred(n)


static func _pruefe(n: Node) -> void:
	if not is_instance_valid(n):
		return
	var g := n as GeometryInstance3D
	halte(g.material_override)
	if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		var mi := g as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			halte(mi.get_surface_override_material(i))
			halte(mi.mesh.surface_get_material(i))


static func halte(m: Material) -> void:
	while m != null:
		if m is BaseMaterial3D:
			var b := m as BaseMaterial3D
			var k := _schluessel(b)
			if not _halter.has(k):
				_halter[k] = b   # das benutzte Material selbst (eine ungenutzte Kopie hielt den übersetzten Shader nicht)
		m = m.next_pass


static func anzahl() -> int:
	return _halter.size()


static func _schluessel(b: BaseMaterial3D) -> String:
	var f := []
	for i in BaseMaterial3D.FLAG_MAX:
		f.append(int(b.get_flag(i)))
	var t := []
	for i in BaseMaterial3D.TEXTURE_MAX:
		t.append(int(b.get_texture(i) != null))
	var feat := []
	for i in BaseMaterial3D.FEATURE_MAX:
		feat.append(int(b.get_feature(i)))
	return "%s|%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d.%d|%s|%s|%s|%d%d%d%d%d" % [b.get_class(), b.transparency, b.blend_mode, b.shading_mode,
		b.cull_mode, b.depth_draw_mode, b.billboard_mode, b.texture_filter, b.diffuse_mode, b.specular_mode, b.alpha_antialiasing_mode,
		b.distance_fade_mode, b.emission_operator, b.detail_blend_mode, "".join(f), "".join(t), "".join(feat), int(b.vertex_color_use_as_albedo),
		int(b.billboard_keep_scale), int(b.use_point_size), int(b.grow), int(b.use_particle_trails)]
