extends SceneTree
## 1.12. (Block E6): Bild auf assets/neu/palette.png reduzieren (STIL.md), ohne PixelLab – jeder sichtbare Bildpunkt
## bekommt die nächstliegende Palettenfarbe, die Deckkraft bleibt (durchscheinender Staub bleibt durchscheinend).
##   godot --headless --path . -s werkzeuge/palette_reduzieren.gd -- <ein.png> <aus.png>

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 2:
		print("Aufruf: -- <ein.png> <aus.png>")
		quit(1)
		return
	var pal := Image.load_from_file(ProjectSettings.globalize_path("res://assets/neu/palette.png"))
	var farben: Array[Color] = []
	for y in pal.get_height():
		for x in pal.get_width():
			var c := pal.get_pixel(x, y)
			if c.a > 0.5 and not farben.has(Color(c, 1.0)):
				farben.append(Color(c, 1.0))
	var bild := Image.load_from_file(str(a[0]))
	bild.convert(Image.FORMAT_RGBA8)
	var merk := {}
	for y in bild.get_height():
		for x in bild.get_width():
			var c := bild.get_pixel(x, y)
			if c.a8 == 0:
				continue
			var key := c.to_rgba32() | 0xff
			if not merk.has(key):
				var beste := farben[0]
				var abstand := INF
				for f: Color in farben:
					var d := (c.r - f.r) * (c.r - f.r) * 0.3 + (c.g - f.g) * (c.g - f.g) * 0.59 + (c.b - f.b) * (c.b - f.b) * 0.11
					if d < abstand:
						abstand = d
						beste = f
				merk[key] = beste
			var n: Color = merk[key]
			bild.set_pixel(x, y, Color(n, c.a))
	bild.save_png(str(a[1]))
	print("%d Palettenfarben, %d Töne ersetzt -> %s" % [farben.size(), merk.size(), a[1]])
	quit()
