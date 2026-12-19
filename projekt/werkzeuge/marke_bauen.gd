extends SceneTree
## 07.12. (UI Block P2): Baut alles, was die Marke außerhalb der Godot-Schrift braucht, aus dem Code (scripts/marke.gd):
##   - Boot-Splash assets/neu/marke/splash.png (640×360, Marke hoch auf #140a22, exakt die Lage des Titelbilds)
##   - Web-Ladeseite web/shell.html: Siegel (voll/leer), Schriftzug, Lage (CSS) und Tipp-Liste (scripts/tipps.gd)
##     zwischen den Marken MARKE-CSS, MARKE-BILDER, MARKE-TIPPS
##   - Icons: icon.png, icon.svg, web/icon-192.png, web/icon-512.png (maskable: Sicherheitsrand auf #140a22),
##     web/index.apple-touch-icon.png, web/favicon-32.png, web/favicon-16.png (32/16 aus der Handfassung)
##   - web/manifest.json (Name, Kurzname, Beschreibung, Icons) und in export_presets.cfg (html/head_include) den
##     Homescreen-Namen und die Favicon-Verweise
## Namensänderung: project.godot application/config/name (und ggf. Marke.KURZNAME) ändern, dann einmal:
##   godot --path . --windowed --position 1920,0 -s werkzeuge/marke_bauen.gd
## Braucht ein Fenster (der Schriftzug wird gerendert), läuft offline und schreibt nichts nach user://.

const Stil := preload("res://scripts/ui/ui_stil.gd")

var _vp: SubViewport
var _flaeche: Control
var _was := ""
var _bilder := {}
var _schritt := 0


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_vp = SubViewport.new()
	_vp.size = Vector2i(Marke.RASTER)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_flaeche = Control.new()
	_flaeche.size = Marke.RASTER
	_flaeche.draw.connect(_male)
	_vp.add_child(_flaeche)
	root.add_child(_vp)


## Zeichnet im Raster 640×360, 1 UI-Pixel = 1 Bildpunkt.
func _male() -> void:
	Stil.zusatz = 1.0
	Stil.zusatz = 1.0 / Stil.skala()
	match _was:
		"splash":
			_flaeche.draw_rect(Rect2(Vector2.ZERO, Marke.RASTER), Marke.GRUND)
			Marke.hoch(_flaeche)
		"schriftzug":
			Marke.schriftzug(_flaeche, Vector2(Marke.RASTER.x / 2.0, Marke.HOCH_NAME_Y), Marke.HOCH_NAME_GROSS)
	Stil.zusatz = 1.0


func _process(_delta: float) -> bool:
	# je Bild: zeichnen lassen, zwei Bilder warten, abholen
	var folge := ["splash", "schriftzug"]
	var i := _schritt / 3
	if i < folge.size():
		if _schritt % 3 == 0:
			_was = folge[i]
			_flaeche.queue_redraw()
		elif _schritt % 3 == 2:
			_bilder[folge[i]] = _vp.get_texture().get_image()
		_schritt += 1
		return false
	_schreibe_alles()
	quit()
	return true


func _schreibe_alles() -> void:
	var splash: Image = _bilder["splash"]
	splash.convert(Image.FORMAT_RGB8)
	_speichere(splash, "res://assets/neu/marke/splash.png")
	var schriftzug: Image = _bilder["schriftzug"]
	schriftzug.convert(Image.FORMAT_RGBA8)
	_icons()
	_manifest()
	_presets()
	_shell(schriftzug)
	print("Marke gebaut: ", Marke.spielname(), " / ", Marke.KURZNAME)


func _bild(pfad: String) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path(pfad))
	im.convert(Image.FORMAT_RGBA8)
	return im


func _speichere(im: Image, pfad: String) -> void:
	var fehler := im.save_png(ProjectSettings.globalize_path(pfad))
	print(("  " if fehler == OK else "  FEHLER ") + pfad)


## Bild `quelle` ganzzahlig vergrößert (ohne Glättung) mittig auf eine Fläche `groesse` (Grund oder durchsichtig).
func _auf_flaeche(quelle: Image, faktor: int, groesse: int, grund: Color) -> Image:
	var gross := quelle.duplicate() as Image
	gross.resize(quelle.get_width() * faktor, quelle.get_height() * faktor, Image.INTERPOLATE_NEAREST)
	var aus := Image.create(groesse, groesse, false, Image.FORMAT_RGBA8)
	aus.fill(grund)
	var o := Vector2i((groesse - gross.get_width()) / 2, (groesse - gross.get_height()) / 2)
	aus.blend_rect(gross, Rect2i(Vector2i.ZERO, gross.get_size()), o)
	return aus


func _icons() -> void:
	var s128 := _bild(Marke.SIEGEL)
	var s64 := _bild(Marke.SIEGEL_64)
	var leer := Color(0, 0, 0, 0)
	_speichere(_auf_flaeche(s128, 4, 512, leer), "res://icon.png")
	# maskable: das Sechseck bleibt im sicheren Kreis (Radius 40 % der Kante)
	_speichere(_auf_flaeche(s128, 3, 512, Marke.GRUND), "res://web/icon-512.png")
	_speichere(_auf_flaeche(s64, 2, 192, Marke.GRUND), "res://web/icon-192.png")
	_speichere(_auf_flaeche(s64, 2, 180, Marke.GRUND), "res://web/index.apple-touch-icon.png")
	_speichere(_bild(Marke.SIEGEL_32), "res://web/favicon-32.png")
	_speichere(_bild(Marke.SIEGEL_16), "res://web/favicon-16.png")
	_svg(_bild(Marke.SIEGEL_32), "res://icon.svg")


## Pixelbild als SVG (je Zeile zusammenhängende gleiche Punkte als ein Rechteck), auf 128 Einheiten gezogen.
func _svg(im: Image, pfad: String) -> void:
	var n := im.get_width()
	var teile: PackedStringArray = ['<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 %d %d" shape-rendering="crispEdges">' % [n, n]]
	for y in n:
		var x := 0
		while x < n:
			var c := im.get_pixel(x, y)
			var l := 1
			while x + l < n and im.get_pixel(x + l, y) == c:
				l += 1
			if c.a > 0.0:
				teile.append('<rect x="%d" y="%d" width="%d" height="1" fill="#%s"/>' % [x, y, l, c.to_html(false)])
			x += l
	teile.append("</svg>")
	var f := FileAccess.open(pfad, FileAccess.WRITE)
	f.store_string("\n".join(teile) + "\n")
	f.close()
	print("  " + pfad)


func _manifest() -> void:
	var pfad := "res://web/manifest.json"
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	d["name"] = Marke.KURZNAME
	d["short_name"] = Marke.KURZNAME
	d["description"] = Marke.spielname() + " – " + Marke.BESCHREIBUNG
	d["icons"] = [
		{"src": "icon-192.png", "sizes": "192x192", "type": "image/png", "purpose": "any"},
		{"src": "icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any"},
		{"src": "icon-192.png", "sizes": "192x192", "type": "image/png", "purpose": "maskable"},
		{"src": "icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"},
	]
	var reihe := ["name", "short_name", "description", "start_url", "scope", "display", "display_override", "orientation",
		"background_color", "theme_color", "icons"]
	var zeilen: PackedStringArray = []
	for k: String in reihe:
		if not d.has(k):
			continue
		var wert := JSON.stringify(d[k])
		if k == "icons":
			var ic: PackedStringArray = []
			for e: Dictionary in d[k]:
				ic.append("    " + _json_reihe(e, ["src", "sizes", "type", "purpose"]))
			wert = "[\n" + ",\n".join(ic) + "\n  ]"
		zeilen.append('  "%s": %s' % [k, wert])
	var f := FileAccess.open(pfad, FileAccess.WRITE)
	f.store_string("{\n" + ",\n".join(zeilen) + "\n}\n")
	f.close()
	print("  " + pfad)


func _json_reihe(e: Dictionary, reihe: Array) -> String:
	var t: PackedStringArray = []
	for k: String in reihe:
		t.append('"%s": %s' % [k, JSON.stringify(e[k])])
	return "{" + ", ".join(t) + "}"


## export_presets.cfg: Homescreen-Name (apple-mobile-web-app-title) und Favicon-Verweise in html/head_include.
func _presets() -> void:
	var pfad := "res://export_presets.cfg"
	var text := FileAccess.get_file_as_string(pfad)
	var re := RegEx.create_from_string('apple-mobile-web-app-title\\\\" content=\\\\"[^\\\\]*\\\\"')
	var treffer := re.search(text)
	if treffer != null:
		text = text.replace(treffer.get_string(), 'apple-mobile-web-app-title\\" content=\\"%s\\"' % Marke.KURZNAME)
	var manifest := '<link rel=\\"manifest\\" href=\\"manifest.json\\">'
	if not text.contains("favicon-32.png") and text.contains(manifest):
		text = text.replace(manifest, manifest + '\n<link rel=\\"icon\\" type=\\"image/png\\" sizes=\\"32x32\\" href=\\"favicon-32.png\\">\n<link rel=\\"icon\\" type=\\"image/png\\" sizes=\\"16x16\\" href=\\"favicon-16.png\\">')
	var f := FileAccess.open(pfad, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("  " + pfad)


func _daten(im: Image) -> String:
	return "data:image/png;base64," + Marshalls.raw_to_base64(im.save_png_to_buffer())


func _prozent(wert: float, ganz: float) -> String:
	return "%.4f%%" % (100.0 * wert / ganz)


func _shell(schriftzug: Image) -> void:
	var pfad := "res://web/shell.html"
	var text := FileAccess.get_file_as_string(pfad)
	var r := Marke.RASTER
	var s := Marke.HOCH_SIEGEL
	var l := Marke.LINIE
	# Sechseck des Siegels als Umriss der Füllkante (Siegelpixel → Prozent)
	var h := Marke.HEX_SPITZE
	var m := Marke.HEX_MITTE_Y
	var hb := Marke.HEX_HALB
	var ecken := [Vector2(64, m - h), Vector2(64 + hb, m - h / 2.0), Vector2(64 + hb, m + h / 2.0), Vector2(64, m + h),
		Vector2(64 - hb, m + h / 2.0), Vector2(64 - hb, m - h / 2.0)]
	var poly: PackedStringArray = []
	for e: Vector2 in ecken:
		poly.append("%s %s" % [_prozent(e.x, 128.0), _prozent(e.y, 128.0)])
	var css := "#siegel { left: %s; top: %s; width: %s; height: %s; clip-path: polygon(%s); }\n" % [
		_prozent(s.position.x, r.x), _prozent(s.position.y, r.y), _prozent(s.size.x, r.x), _prozent(s.size.y, r.y), ", ".join(poly)]
	css += "#linie { left: %s; top: %s; width: %s; height: %s; }\n" % [
		_prozent(l.position.x, r.x), _prozent(l.position.y, r.y), _prozent(l.size.x, r.x), _prozent(l.size.y, r.y)]
	css += "#prozent { top: %s; }\n#tipps { position: absolute; left: 0; right: 0; top: %s; }\n" % [
		_prozent(Marke.PROZENT_Y, r.y), _prozent(Marke.TIPP_Y, r.y)]
	var bilder := "\t\t<div id=\"siegel\"><img id=\"siegel-leer\" alt=\"\" src=\"%s\"><img id=\"siegel-voll\" alt=\"\" src=\"%s\"><div id=\"kante\"></div></div>\n" % [
		_daten(_bild(Marke.SIEGEL_LEER)), _daten(_bild(Marke.SIEGEL))]
	bilder += "\t\t<img id=\"schriftzug\" alt=\"%s\" src=\"%s\">\n" % [Marke.spielname().xml_escape(true), _daten(schriftzug)]
	var tipps := tipps_js()
	text = _zwischen(text, "/*MARKE-CSS*/\n", "/*/MARKE-CSS*/", css)
	text = _zwischen(text, "<!--MARKE-BILDER-->\n", "<!--/MARKE-BILDER-->", bilder)
	text = _zwischen(text, "/*MARKE-TIPPS*/\n", "/*/MARKE-TIPPS*/", tipps)
	var f := FileAccess.open(pfad, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("  %s (%d Bytes)" % [pfad, text.to_utf8_buffer().size()])


## Die Tipp-Listen der Ladeseite: PC und Handy, deutsch und englisch.
static func tipps_js() -> String:
	var aus := ""
	for handy: bool in [false, true]:
		var name_ := "TIPPS_HANDY" if handy else "TIPPS"
		aus += "const %s = %s;\n" % [name_, JSON.stringify(Tipps.alle(handy))]
		Sprache.setze("en")
		aus += "const %s_EN = %s;\n" % [name_, JSON.stringify(Tipps.alle(handy).map(func(t: String) -> String: return Sprache.t(t)))]
		Sprache.setze("de")
	return aus


func _zwischen(text: String, von: String, bis: String, inhalt: String) -> String:
	var a := text.find(von)
	var b := text.find(bis)
	if a < 0 or b < a:
		push_error("Marke fehlt in shell.html: " + von)
		return text
	return text.substr(0, a + von.length()) + inhalt + text.substr(b)
