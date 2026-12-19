class_name NemesisFx
## Effektblätter der Bosse (assets/neu/fx/boss/, gebacken von werkzeuge/boss_fx_backen.py aus pixelfx, MIT): spielt ein
## Blatt als stehendes Bild in der 3D-Sicht ab. Nur Bild, keine Wirkung aufs Spiel. Ohne 3D-Sicht passiert nichts.

const PFAD := "res://assets/neu/fx/boss/%s.png"
const PIXEL := 1.0 / 40.0   # Felder je Bildpunkt (wie die Figuren)
## fuss = Bildpunkt, der auf dem Ort steht
const BLAETTER := {
	"tarnen": {"spalten": 3, "zeilen": 5, "bilder": 14, "fps": 18.0, "fuss": Vector2(54, 63)},
	"beamen": {"spalten": 5, "zeilen": 3, "bilder": 14, "fps": 15.0, "fuss": Vector2(43, 136)},
	"krater": {"spalten": 4, "zeilen": 5, "bilder": 19, "fps": 10.0, "fuss": Vector2(127, 172)},
	"bodenschlag": {"spalten": 4, "zeilen": 5, "bilder": 19, "fps": 12.0, "fuss": Vector2(115, 115)},
	"landung": {"spalten": 3, "zeilen": 7, "bilder": 19, "fps": 15.0, "fuss": Vector2(69, 27)},
	"mg_feuer": {"spalten": 3, "zeilen": 5, "bilder": 15, "fps": 15.0, "fuss": Vector2(26, 18)},
	"kugeleinschlag": {"spalten": 4, "zeilen": 2, "bilder": 8, "fps": 20.0, "fuss": Vector2(25, 72)},
	"explosion": {"spalten": 5, "zeilen": 4, "bilder": 19, "fps": 12.0, "fuss": Vector2(98, 155)},
	"plasmaknall": {"spalten": 4, "zeilen": 4, "bilder": 15, "fps": 18.0, "fuss": Vector2(101, 92)},
	"hitze": {"spalten": 6, "zeilen": 1, "bilder": 6, "fps": 10.0, "fuss": Vector2(16, 0)},
	"flamme": {"spalten": 4, "zeilen": 3, "bilder": 12, "fps": 11.0, "fuss": Vector2(22, 44)},
	"linse": {"spalten": 4, "zeilen": 1, "bilder": 4, "fps": 14.0, "fuss": Vector2(30, 18)},
}

static var _tex := {}


static func blatt(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(PFAD % name) if ResourceLoader.exists(PFAD % name) else null
	return _tex[name]


## Spielt das Blatt `name` am 2D-Ort `p` in Höhe `hoehe` (Felder) ab und räumt sich weg. `schleife`: läuft, bis der
## Aufrufer es entfernt. `gross` = Faktor auf die natürliche Größe. null = keine 3D-Sicht.
static func spiele(spiel: Node, name: String, p: Vector2, hoehe: float = 0.0, gross: float = 1.0, schleife: bool = false, farbe: Color = Color.WHITE) -> Sprite3D:
	var bg: BrakkGeschosse = spiel.get("brakk_geschosse") if spiel != null else null
	if bg == null:
		return null
	return _setze(spiel.get("hd") as Node3D, name, bg._zu3d(p, hoehe), gross, schleife, farbe)


static func _setze(hd: Node3D, name: String, wo: Vector3, gross: float, schleife: bool, farbe: Color) -> Sprite3D:
	var tex := blatt(name)
	if hd == null or tex == null:
		return null
	var d: Dictionary = BLAETTER[name]
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = int(d["spalten"])
	s.vframes = int(d["zeilen"])
	var zelle := Vector2(tex.get_width() / float(s.hframes), tex.get_height() / float(s.vframes))
	var fuss: Vector2 = d["fuss"]
	s.offset = Vector2(zelle.x * 0.5 - fuss.x, fuss.y - zelle.y * 0.5)
	s.pixel_size = PIXEL * gross
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.modulate = farbe
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.render_priority = 4
	hd.add_child(s)
	s.position = wo
	var n := int(d["bilder"])
	var tw := s.create_tween()
	tw.tween_method(func(i: float) -> void: s.frame = mini(int(i), n - 1), 0.0, float(n), float(n) / float(d["fps"]))
	if schleife:
		tw.set_loops()
	else:
		tw.tween_callback(s.queue_free)
	return s


## Trockenlauf: jedes Blatt einmal klein vor die Kamera.
static func vorwaermen(hd: Node3D, mitte: Vector3, rechts: Vector3) -> Array:
	var aus: Array = []
	var i := 0
	for name: String in BLAETTER:
		var s := _setze(hd, name, mitte + rechts * (0.06 * i - 0.3), 0.05, true, Color.WHITE)
		i += 1
		if s != null:
			aus.append(s)
	return aus
