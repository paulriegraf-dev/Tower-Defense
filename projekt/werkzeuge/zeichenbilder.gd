extends SceneTree
## 1.12. (Einheiten-Grafik E6 Paket D): alle Pixel-Zeichen aus stufen_zeichen.gd einzeln ansehen (Fenster, ohne Spiel):
##
##   godot --path . --windowed --resolution 1280x720 --position 2020,60 -s werkzeuge/zeichenbilder.gd -- <Bildordner>
##
## Drei Reihen in drei Maßstäben (_s = 0,75 / 1 / 1,5): Betäubungsstern, Panzer-Splitter, Pixelzahlen (−2, +30%, ×2),
## Fadenkreuz, Ionen-Ring, Peilsender, Warndreieck. Speichert ein Bild.

class Tafel extends StufenZeichen:
	func _process(_d: float) -> void:
		_t += _d
		queue_redraw()

	func _draw() -> void:
		var y := 90.0
		for s: float in [0.75, 1.0, 1.5]:
			_s = s
			var x := 70.0
			_stern(Vector2(x, y), 5.0 * _s, GELB); x += 110
			for i in 3:
				_glyphe(Vector2(x - 16 * _s + i * 6 * _s, y - 2 * _s + (i % 2) * 5 * _s), ["..#", ".o#", "###", "##.", "#.."], Color("b8c0c6"), _px(), Color("e5e8e7"))
			x += 110
			_text(Vector2(x, y), "−2", 14, Color("e8eef6")); x += 110
			_text(Vector2(x, y), "+30%", 14, GELB); x += 140
			_text(Vector2(x, y), "×2", 13, Color(1.0, 0.9, 0.4)); x += 110
			_fadenkreuz(Vector2(x, y), 11.0 * _s, GELB); x += 110
			_pixelring(Vector2(x, y), 15.0 * _s, Color(PINK, 0.9))
			_pixelring(Vector2(x, y), 15.0 * _s - _px(), Color(Color("eed7d1"), 0.7)); x += 110
			_pixelring(Vector2(x, y), 9.0 * _s, ROT)
			_glyphe(Vector2(x, y), ["#"], ROT, _px()); x += 110
			_glyphe(Vector2(x, y), WARNUNG, Color("f0c040"), roundf(_px() * 1.6 * 2.0) / 2.0, KONTUR)
			y += 150.0


var ordner := "user://zeichenbilder"
var _n := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		ordner = str(a[0])
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var grund := ColorRect.new()
	grund.color = Color("5a7d3a")
	grund.size = Vector2(1280, 720)
	root.add_child(grund)
	root.add_child(Tafel.new())


func _process(_d: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_n += 1
	if _n == 20:
		root.get_texture().get_image().save_png(ordner + "/zeichen.png")
		quit()
	return false
