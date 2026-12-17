class_name ShaderHalter
## Browser ohne Hänger bei Effekten:
## 1. Halten – Godot gibt den Shader eines Materials frei, sobald das letzte Material mit derselben Merkmal-Kombination
##    verschwindet. Kurzlebige Effekte (Schuss, Einschlag, Lichtbau) ließen ihn sonst bei JEDEM Einsatz neu übersetzen;
##    am PC hält der Grafiktreiber übersetzte Shader vor, im Browser kostet jede Übersetzung einen spürbaren Hänger.
##    Je Kombination bleibt deshalb das erste benutzte Material für die ganze Sitzung liegen (eine ungenutzte Kopie
##    reicht nicht – gemessen).
## 2. Vorwärmen – damit auch der ERSTE Einsatz nicht hakt: Der Katalog (assets/vorwaermen/, liste.json) enthält je
##    Kombination ein Material aus allen Modi und Helden, dazu die Merkmale von Sprite3D/Label3D (deren Material baut
##    Godot selbst) und Mehrfach-Meshes (Partikel zeichnen mit einer eigenen Shader-Variante). vorwaermen() zeichnet
##    jedes davon ein paar Bilder lang winzig vor der Kamera – verteilt über mehrere Bilder, damit kein einzelnes Bild
##    lange steht (das Ladebild zeigt den Fortschritt, fortschritt()).
##    Die Shader-Varianten hängen auch von der Umgebung ab (Nebel, Glühen, Tonwert, Lichter mit Schatten); deshalb
##    wird je Umgebung einmal vorgewärmt, nicht einmal je Sitzung.
##    Katalog neu erzeugen: Fenster-Werkzeuge mit TD_KATALOG=1 laufen lassen (`doku/browser-leistung.md` → „Vorwärm-Katalog neu sammeln“).

const ORDNER := "res://assets/vorwaermen/"
const LISTE := ORDNER + "liste.json"
const BILDER := 3                    # so viele Bilder bleibt jede Vorwärm-Fläche stehen
const JE_BILD := 6                   # so viele Katalog-Einträge kommen je Bild dazu (Browser: jede Übersetzung kostet)
const SAMMEL_TAKT := 1.0             # Sekunden: beim Sammeln den Baum nach später gesetzten Materialien absuchen

static var _halter := {}
static var _je_text := {}            # Shader-Text -> das eine Shader-Objekt dazu (dauerhaft gehalten)
static var _objekt_je_text := {}     # Hash des Texts -> Instanz-ID des ersten gesehenen Shader-Objekts
static var _doppelt: Array[String] = []
static var _gewaermt := {}           # Umgebungs-Merkmal -> true
static var _sammeln := OS.get_environment("TD_KATALOG") != ""
static var _platzhalter: ImageTexture
static var _offen := 0               # Einträge, die gerade noch vorgewärmt werden
static var _gesamt := 0
static var _suche_laeuft := false


## Das eine Shader-Objekt zu diesem Text. Godot übersetzt je Shader-OBJEKT, nicht je Text: ein zweites Objekt mit
## gleichem Text wird im Browser noch einmal übersetzt (gemessen: 106 ms statt 4 ms), und das Vorwärmen des
## Katalogs nützt ihm nichts. Deshalb bauen Spiel, Ego-Sicht und Katalog ihre Shader nur hierüber.
## Den Text eines so geholten Shaders nie nachträglich ändern (er gehört allen).
static func shader(code: String) -> Shader:
	var s: Shader = _je_text.get(code)
	if s == null:
		s = Shader.new()
		s.code = code
		_je_text[code] = s
	return s


## Hänger-Test: Shader, die mit gleichem Text in einem zweiten Objekt auftauchten (je Fundstelle ein Eintrag).
static func doppelte() -> Array[String]:
	return _doppelt


## Für jeden neuen Knoten (SceneTree.node_added): Materialien merken – einen Schritt später, wenn sie fertig eingestellt
## sind (Material und Merkmale werden oft erst nach add_child gesetzt).
static func neu(n: Node) -> void:
	if n is GeometryInstance3D or n is CanvasItem:
		_pruefe.call_deferred(n)
	if _sammeln and not _suche_laeuft and n.is_inside_tree():
		_suche_laeuft = true
		_suchen(n.get_tree())


static func _pruefe(n: Node) -> void:
	if not is_instance_valid(n):
		return
	if n is CanvasItem:
		var m := (n as CanvasItem).material
		if m != null:
			halte(m, "2d", n)
		return
	var g := n as GeometryInstance3D
	halte(g.material_override, "3d", n)
	if g is SpriteBase3D or g is Label3D:
		_merkmal_bild(g)
	var mesh: Mesh = null
	var art := "3d"
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
		if mesh != null:
			for i in mesh.get_surface_count():
				halte((g as MeshInstance3D).get_surface_override_material(i), "3d", n)
	elif g is CPUParticles3D:
		mesh = (g as CPUParticles3D).mesh
		art = "3dm"
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
		art = "3dm"
	if art == "3dm":
		halte(g.material_override, art, n)
	if mesh != null:
		for i in mesh.get_surface_count():
			halte(mesh.surface_get_material(i), art, n)


## Beim Sammeln: regelmäßig den ganzen Baum ansehen – Materialien, die erst später gesetzt werden, fängt node_added nicht.
static func _suchen(baum: SceneTree) -> void:
	while is_instance_valid(baum) and baum.root != null:
		for n: Node in baum.root.find_children("*", "", true, false):
			if n is GeometryInstance3D or (n is CanvasItem and (n as CanvasItem).material != null):
				_pruefe(n)
		await baum.create_timer(SAMMEL_TAKT, true, false, true).timeout


static func halte(m: Material, art: String = "3d", wo: Node = null) -> void:
	while m != null:
		var k := ""
		if m is BaseMaterial3D:
			k = _schluessel(m as BaseMaterial3D)
		elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			var sh := (m as ShaderMaterial).shader
			k = "SM|%s|%d" % [art, sh.code.hash()]
			_objekt_pruefen(sh, wo)
		elif m is CanvasItemMaterial:
			var c := m as CanvasItemMaterial
			k = "CIM|%d|%d|%d" % [c.blend_mode, c.light_mode, int(c.particles_animation)]
		if art == "3dm" and k != "":
			k = "M|" + k   # Mehrfach-Mesh: eigene Variante desselben Materials
		if k != "" and not _halter.has(k):
			_halter[k] = m   # das benutzte Material selbst
			if _sammeln:
				_in_katalog(k, m, art)
		m = m.next_pass


## Gleicher Text, anderes Objekt: würde im Browser ein zweites Mal übersetzt. Fundstelle = Knotenpfad und Kopf des Texts.
static func _objekt_pruefen(sh: Shader, wo: Node) -> void:
	var h := sh.code.hash()
	var id: int = _objekt_je_text.get(h, 0)
	if id == 0:
		_objekt_je_text[h] = sh.get_instance_id()
		if not _je_text.has(sh.code) and sh.resource_path == "":
			_je_text[sh.code] = sh   # ab jetzt das eine Objekt für diesen Text (hält ihn auch fest)
		return
	if id == sh.get_instance_id() or not is_instance_valid(instance_from_id(id)):
		return
	var kopf := sh.code.strip_edges().replace("\n", " ").substr(0, 90)
	var pfad := str(wo.get_path()) if wo != null and wo.is_inside_tree() else "?"
	var eintrag := "%s – %s" % [pfad, kopf]
	if not _doppelt.has(eintrag):
		_doppelt.append(eintrag)


static func anzahl() -> int:
	return _halter.size()


## Alle gehaltenen Schlüssel (Hänger-Test: was nach dem Vorwärmen neu dazukommt, fehlt im Katalog).
static func schluessel() -> Array:
	return _halter.keys()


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


## Sprite3D/Label3D ohne eigenes Material: Godot baut eins aus diesen Merkmalen (je Kombination ein Shader).
static func _merkmale(g: GeometryInstance3D) -> Dictionary:
	var d := {}
	for p: String in ["shaded", "double_sided", "no_depth_test", "fixed_size", "alpha_cut", "billboard", "texture_filter",
			"alpha_antialiasing_mode", "transparent"]:
		if p in g:
			var w: Variant = g.get(p)
			d[p] = int(w) if (w is bool or w is int) else 0
	return d


static func _merkmal_bild(g: GeometryInstance3D) -> void:
	if g.material_override != null:
		return
	var art := "l3d" if g is Label3D else "s3d"
	var d := _merkmale(g)
	var k := art + "|" + JSON.stringify(d)
	if _halter.has(k):
		return
	_halter[k] = g.get_instance_id()   # Godot hält diese Materialien selbst; hier nur merken, dass es sie gibt
	if _sammeln:
		_liste_setzen(k, art)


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
		# Godot speichert bei unbeleuchteten Materialien Leuchten u. a. nicht mit (Eigenschaft ausgeblendet) – der
		# Katalog wärmte sonst eine andere Shader-Variante vor. Die Merkmale stehen deshalb zusätzlich in den Metadaten.
		var feat: Array[int] = []
		for i in BaseMaterial3D.FEATURE_MAX:
			feat.append(int(b.get_feature(i)))
		b.set_meta("merkmale", feat)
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
	_liste_setzen(datei, art)


static func _liste_setzen(eintrag: String, art: String) -> void:
	var liste: Dictionary = {}
	if FileAccess.file_exists(LISTE):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(LISTE))
		if j is Dictionary:
			liste = j
	liste[eintrag] = art
	var f := FileAccess.open(LISTE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(liste, "\t", true))


# ------------------------------------------------------------------ Vorwärmen

## Läuft gerade ein Vorwärmen? (Ladebild wartet darauf.)
static func laeuft() -> bool:
	return _offen > 0


## 0..1 des laufenden Vorwärmens (1 = nichts offen).
static func fortschritt() -> float:
	return 1.0 if _gesamt <= 0 or _offen <= 0 else 1.0 - float(_offen) / float(_gesamt)


## Merkmal der Umgebung, von dem die Shader-Varianten abhängen (Nebel, Glühen, Tonwert, Hintergrund, Lichter).
static func _umgebung(kamera: Camera3D) -> String:
	var env: Environment = kamera.environment
	var w := kamera.get_world_3d()
	if env == null and w != null:
		env = w.environment
	var teile := ["-"]
	if env != null:
		teile = [int(env.fog_enabled), int(env.glow_enabled), env.tonemap_mode, env.background_mode, env.ambient_light_source,
			env.reflected_light_source, int(env.adjustment_enabled), int(env.ssao_enabled)]
	var licht := {"d": 0, "ds": 0, "o": 0, "s": 0}
	var vp := kamera.get_viewport()
	if vp != null:
		for l: Node in vp.find_children("*", "Light3D", true, false):
			if not (l as Light3D).visible:
				continue
			if l is DirectionalLight3D:
				licht["ds" if (l as Light3D).shadow_enabled else "d"] = 1
			elif l is OmniLight3D:
				licht["o"] = 1
			elif l is SpotLight3D:
				licht["s"] = 1
	return "%s|%s|%d" % [str(teile), str(licht), vp.get_instance_id() if vp != null else 0]


## Beim Einstieg (HD-Ansicht, 2D-Ansicht, Befehl 24/Bossarena über die HD-Ansicht): jeden Katalog-Eintrag ein paar
## Bilder lang winzig vor `kamera` (3D) bzw. in einer Ecke (2D) zeichnen. Ohne Kamera nur die 2D-Einträge unter
## `halter`. Je Umgebung einmal; danach hält Teil 1 die übersetzten Shader fest.
static func vorwaermen(halter: Node, kamera: Camera3D = null, texturen: Array = []) -> void:
	if halter == null or not halter.is_inside_tree() or not FileAccess.file_exists(LISTE):
		return
	var sig := "2d" if kamera == null else _umgebung(kamera)
	if _gewaermt.has(sig):
		return
	_gewaermt[sig] = true
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(LISTE))
	if not (j is Dictionary):
		return
	var auftraege: Array = []   # je Eintrag ein Callable, das den Vorwärm-Knoten baut
	var flaeche := QuadMesh.new()
	flaeche.size = Vector2(0.02, 0.02)
	var ebene := CanvasLayer.new()
	ebene.layer = -100
	halter.add_child(ebene)
	var traeger: Node3D = null
	if kamera != null:
		traeger = Node3D.new()
		traeger.name = "Vorwaermen"
		kamera.add_child(traeger)
	var tief := -((kamera.near if kamera != null else 0.05) + 0.6)
	var ort := func(i: int) -> Vector3:
		return Vector3(-0.3 + float(i % 20) * 0.03, -0.2 + float(i / 20 % 14) * 0.03, tief)
	# Punktlichter in der Szene (Pauls Spielautomat): was in ihrem Schein liegt, zeichnet Godot mit einer eigenen
	# Variante. Jeder 3D-Eintrag kommt dann ein zweites Mal dazu – weiter hinten, im Schein eines eigenen Punktlichts,
	# das die vordere Reihe nicht erreicht.
	var ort_licht := func(i: int) -> Vector3:
		return (ort.call(i) as Vector3) * 1.5
	var mit_licht := kamera != null and sig.contains("\"o\": 1")
	if mit_licht:
		var l := OmniLight3D.new()
		l.omni_range = 0.7
		l.light_energy = 0.01
		l.position = Vector3(0, 0, tief * 1.5 - 0.25)
		traeger.add_child(l)
	for eintrag: String in (j as Dictionary).keys():
		var art := str(j[eintrag])
		if art == "2d":
			auftraege.append(_auftrag_2d.bind(eintrag, ebene))
		elif kamera == null:
			continue
		elif art == "s3d" or art == "l3d":
			auftraege.append(_auftrag_bild.bind(eintrag, art, traeger, ort))
		else:
			auftraege.append(_auftrag_3d.bind(eintrag, art, flaeche, traeger, ort))
			if mit_licht:
				auftraege.append(_auftrag_3d.bind(eintrag, art, flaeche, traeger, ort_licht))
	# Effekt-Bilder hochladen (wie BrakkFx._mat: unbeleuchtet, additiv, Billboard – derselbe Shader wie die Effekte)
	if kamera != null:
		for t: Texture2D in texturen:
			auftraege.append(_auftrag_textur.bind(t, flaeche, traeger, ort))
	_offen += auftraege.size()
	_gesamt += auftraege.size()
	Ton.alle_laden()
	_abarbeiten(halter.get_tree(), auftraege, [traeger, ebene])


static func _abarbeiten(baum: SceneTree, auftraege: Array, behaelter: Array) -> void:
	var lebend: Array = []   # [Knoten, übrige Bilder]
	var i := 0
	while i < auftraege.size() or not lebend.is_empty():
		if not behaelter.all(func(b: Variant) -> bool: return b == null or is_instance_valid(b)):
			_offen = maxi(0, _offen - (auftraege.size() - i))   # Szene gewechselt: Rest verwerfen
			return
		var n := 0
		while n < JE_BILD and i < auftraege.size():
			var k: Variant = (auftraege[i] as Callable).call(i)
			if k is Node:
				lebend.append([k, BILDER])
			_offen = maxi(0, _offen - 1)
			i += 1
			n += 1
		await baum.process_frame
		for e: Array in lebend:
			e[1] = int(e[1]) - 1
			if int(e[1]) <= 0 and is_instance_valid(e[0]):
				(e[0] as Node).queue_free()
		lebend = lebend.filter(func(e: Array) -> bool: return int(e[1]) > 0)
	if _offen == 0:
		_gesamt = 0
	for b: Variant in behaelter:
		if b != null and is_instance_valid(b):
			(b as Node).queue_free()


## Katalog-Material bekommt das Shader-Objekt, das später auch das Spiel benutzt (sonst wärmt es ein fremdes vor).
static func _gemeinsamer_shader(m: Material) -> void:
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		var sh := (m as ShaderMaterial).shader
		(m as ShaderMaterial).shader = shader(sh.code)


static func _auftrag_2d(_i: int, datei: String, ebene: Variant) -> Node:
	var m: Material = load(ORDNER + datei) if ResourceLoader.exists(ORDNER + datei) else null
	if m == null or not is_instance_valid(ebene):
		return null
	_gemeinsamer_shader(m)
	var r := ColorRect.new()
	r.size = Vector2(2, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = m
	(ebene as Node).add_child(r)
	return r


static func _auftrag_3d(i: int, datei: String, art: String, flaeche: QuadMesh, traeger: Variant, ort: Callable) -> Node:
	var m: Material = load(ORDNER + datei) if ResourceLoader.exists(ORDNER + datei) else null
	if m == null or not is_instance_valid(traeger):
		return null
	_gemeinsamer_shader(m)
	if m is BaseMaterial3D and m.has_meta("merkmale"):
		var feat: Array = m.get_meta("merkmale")
		for f in mini(feat.size(), BaseMaterial3D.FEATURE_MAX):
			(m as BaseMaterial3D).set_feature(f, bool(feat[f]))
	var g: GeometryInstance3D
	if art == "3dm":
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = flaeche
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_color(0, Color.WHITE)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		g = mmi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = flaeche
		g = mi
	g.material_override = m
	g.position = ort.call(i)
	(traeger as Node).add_child(g)
	return g


static func _auftrag_bild(i: int, eintrag: String, art: String, traeger: Variant, ort: Callable) -> Node:
	if not is_instance_valid(traeger):
		return null
	var d: Variant = JSON.parse_string(eintrag.substr(art.length() + 1))
	if not (d is Dictionary):
		return null
	var g: GeometryInstance3D
	if art == "l3d":
		var l := Label3D.new()
		l.text = "0"
		l.pixel_size = 0.0005
		g = l
	else:
		if _platzhalter == null:
			_platzhalter = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
		var s := Sprite3D.new()
		s.texture = _platzhalter
		s.pixel_size = 0.01
		g = s
	for p: String in (d as Dictionary):
		if p in g:
			g.set(p, (d as Dictionary)[p])
	g.position = ort.call(i)
	(traeger as Node).add_child(g)
	return g


static func _auftrag_textur(i: int, t: Texture2D, flaeche: QuadMesh, traeger: Variant, ort: Callable) -> Node:
	if not is_instance_valid(traeger) or t == null:
		return null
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
	mi.position = ort.call(i)
	(traeger as Node).add_child(mi)
	return mi
