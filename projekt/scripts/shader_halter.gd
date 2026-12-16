class_name ShaderHalter
## Browser ohne Hänger bei Effekten (12./16.12., Paul):
## 1. Halten – Godot gibt den Shader eines Materials frei, sobald das letzte Material mit derselben Merkmal-Kombination
##    verschwindet. Kurzlebige Effekte (Schuss, Einschlag, Lichtbau) ließen ihn sonst bei JEDEM Einsatz neu übersetzen;
##    am PC hält der Grafiktreiber übersetzte Shader vor, im Browser kostet jede Übersetzung einen spürbaren Hänger.
##    Je Kombination bleibt deshalb das erste benutzte Material für die ganze Sitzung liegen (eine ungenutzte Kopie
##    reicht nicht – gemessen).
## 2. Vorwärmen – damit auch der ERSTE Einsatz nicht hakt: Der Katalog (assets/vorwaermen/, liste.json) enthält je
##    Kombination ein Material aus allen Modi und Helden. Beim Spielstart (hinter Ladebild bzw. Landung) zeichnet
##    vorwaermen() jedes davon ein paar Bilder lang winzig vor der Kamera – danach ist alles übersetzt.
##    Katalog neu erzeugen: Tests/Fenster mit TD_KATALOG=1 laufen lassen (werkzeuge/katalog_sammeln.gd, LIESMICH).

const ORDNER := "res://assets/vorwaermen/"
const LISTE := ORDNER + "liste.json"
const BILDER := 3                    # so viele Bilder bleiben die Vorwärm-Flächen stehen

static var _halter := {}
static var _gewaermt := false
static var _sammeln := OS.get_environment("TD_KATALOG") != ""
static var _platzhalter: ImageTexture


## Für jeden neuen Knoten (SceneTree.node_added): Materialien merken – einen Schritt später, wenn sie fertig eingestellt sind.
static func neu(n: Node) -> void:
	if n is GeometryInstance3D or (n is CanvasItem and (n as CanvasItem).material is ShaderMaterial):
		_pruefe.call_deferred(n)


static func _pruefe(n: Node) -> void:
	if not is_instance_valid(n):
		return
	if n is CanvasItem:
		halte((n as CanvasItem).material, "2d")
		return
	var g := n as GeometryInstance3D
	halte(g.material_override)
	if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		var mi := g as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			halte(mi.get_surface_override_material(i))
			halte(mi.mesh.surface_get_material(i))


static func halte(m: Material, art: String = "3d") -> void:
	while m != null:
		var k := ""
		if m is BaseMaterial3D:
			k = _schluessel(m as BaseMaterial3D)
		elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			k = "SM|%s|%d" % [art, (m as ShaderMaterial).shader.code.hash()]
		if k != "" and not _halter.has(k):
			_halter[k] = m   # das benutzte Material selbst
			if _sammeln:
				_in_katalog(k, m, art)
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


# ------------------------------------------------------------------ Katalog (nur beim Sammeln, TD_KATALOG=1)

static func _textur_ersatz(t: Texture) -> Texture:
	if t == null or (t.resource_path != "" and not t.resource_path.contains("::")):
		return t   # Datei-Textur: als Verweis speichern
	if _platzhalter == null:
		_platzhalter = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	return _platzhalter


static func _in_katalog(k: String, m: Material, art: String) -> void:
	var kopie: Material = m.duplicate()
	kopie.next_pass = null
	if kopie is BaseMaterial3D:
		var b := kopie as BaseMaterial3D
		for i in BaseMaterial3D.TEXTURE_MAX:
			b.set_texture(i, _textur_ersatz(b.get_texture(i)))
	elif kopie is ShaderMaterial:
		var s := kopie as ShaderMaterial
		s.shader = s.shader.duplicate()   # Code einbetten
		for u: Dictionary in s.shader.get_shader_uniform_list():
			var w: Variant = s.get_shader_parameter(u["name"])
			if w is Texture:
				s.set_shader_parameter(u["name"], _textur_ersatz(w))
	var datei := "m_%s.tres" % str(k.hash()).replace("-", "n")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ORDNER))
	ResourceSaver.save(kopie, ORDNER + datei)
	var liste: Dictionary = {}
	if FileAccess.file_exists(LISTE):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(LISTE))
		if j is Dictionary:
			liste = j
	liste[datei] = art
	var f := FileAccess.open(LISTE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(liste, "\t", true))


# ------------------------------------------------------------------ Vorwärmen

## Einmal je Sitzung beim Spielstart: jedes Katalog-Material ein paar Bilder lang winzig vor `kamera` (3D) bzw. in
## einer Ecke (2D) zeichnen. Danach hält Teil 1 die übersetzten Shader fest.
static func vorwaermen(kamera: Camera3D, texturen: Array = []) -> void:
	if _gewaermt or kamera == null or not FileAccess.file_exists(LISTE):
		return
	_gewaermt = true
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(LISTE))
	if not (j is Dictionary):
		return
	var traeger := Node3D.new()
	traeger.name = "Vorwaermen"
	kamera.add_child(traeger)
	var ebene := CanvasLayer.new()
	ebene.layer = -100
	kamera.add_child(ebene)
	var flaeche := QuadMesh.new()
	flaeche.size = Vector2(0.02, 0.02)
	var i := 0
	for datei: String in (j as Dictionary).keys():
		var m: Material = load(ORDNER + datei) if ResourceLoader.exists(ORDNER + datei) else null
		if m == null:
			continue
		if str(j[datei]) == "2d":
			var r := ColorRect.new()
			r.size = Vector2(2, 2)
			r.material = m
			ebene.add_child(r)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = flaeche
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(-0.3 + float(i % 20) * 0.03, -0.2 + float(i / 20) * 0.03, -(kamera.near + 0.6))
			traeger.add_child(mi)
		i += 1
	# Effekt-Bilder hochladen (wie BrakkFx._mat: unbeleuchtet, additiv, Billboard – derselbe Shader wie die Effekte)
	for t: Texture2D in texturen:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = t
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var mi := MeshInstance3D.new()
		mi.mesh = flaeche
		mi.material_override = m
		mi.position = Vector3(-0.3 + float(i % 20) * 0.03, -0.2 + float(i / 20) * 0.03, -(kamera.near + 0.6))
		traeger.add_child(mi)
		i += 1
	Ton.alle_laden()
	_wegraeumen(kamera.get_tree(), [traeger, ebene])


static func _wegraeumen(baum: SceneTree, knoten: Array) -> void:
	for n in BILDER:
		await baum.process_frame
	for k in knoten:
		if is_instance_valid(k):
			(k as Node).queue_free()
