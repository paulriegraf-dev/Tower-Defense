class_name Befehl24Objekte
extends RefCounted
## H6 (1.12., Block H): Befehl-24-Objekte als stehende Pixelbilder (HD-2D, wie die Figuren) statt Kästen: Med-Kit (grünes
## Kreuz, pulsiert), Sprengladung am Boden, scharfe Ladung auf dem Wall mit blinkender Zündleuchte, Ringterminal (Konsole
## mit Ringleuchte). Fehlt ein Bild, geben die Funktionen false bzw. null zurück und order24.gd baut die alten Kästen.
## Dazu der Beam beim Verschwinden einer Einheit: Pixelfunken, die mit der Lichtsäule aufsteigen, und der Klang „beamen“.

const ORDNER := "res://assets/neu/befehl24/"
const FUNKEN := 14
const FUNKEN_SEK := 0.8

static var _aus_cache := {}   # Textur-ID -> Bild mit erloschener Zündleuchte


static func _bild(name: String) -> Texture2D:
	var pfad := ORDNER + name + ".png"
	return load(pfad) as Texture2D if ResourceLoader.exists(pfad) else null


## Stehendes Bild, `hoch` Welteinheiten hoch, Fuß auf dem Boden des Elternknotens.
static func _stehend(tex: Texture2D, hoch: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	var benutzt := Rect2i(0, 0, tex.get_width(), tex.get_height())
	var img := tex.get_image()
	if img != null:
		benutzt = img.get_used_rect()
	s.pixel_size = hoch / float(maxi(1, benutzt.size.y))
	s.offset = Vector2(0, benutzt.end.y - tex.get_height() / 2.0)   # wie die Figuren im Hangar: Fuß auf den Knoten
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s


## Med-Kit in den Knoten „Paket“ (pulsiert über order24.gd).
static func medkit(paket: Node3D) -> bool:
	var tex := _bild("medkit")
	if tex == null:
		return false
	paket.add_child(_stehend(tex, 0.42))
	return true


## Sprengladung am Boden.
static func ladung(kn: Node3D) -> bool:
	var tex := _bild("ladung")
	if tex == null:
		return false
	kn.add_child(_stehend(tex, 0.3))
	return true


## Scharfe Ladung auf dem Wall: zwei Bilder übereinander („An“ mit roter Zündleuchte, „Aus“ mit erloschener). null = Rückfall.
static func zuender(eltern: Node3D, pos: Vector3) -> Node3D:
	var tex := _bild("ladung_wand")
	if tex == null:
		return null
	var kn := Node3D.new()
	kn.position = pos
	eltern.add_child(kn)
	var an := _stehend(tex, 0.55)
	an.name = "An"
	kn.add_child(an)
	var aus := _stehend(_ohne_lampe(tex), 0.55)
	aus.name = "Aus"
	kn.add_child(aus)
	return kn


## Zündleuchte an/aus. false = alter Kasten (dann blinkt order24.gd den ganzen Knoten).
static func zuender_blinken(kn: Node3D, an: bool) -> bool:
	var a := kn.get_node_or_null("An") as Node3D
	var b := kn.get_node_or_null("Aus") as Node3D
	if a == null or b == null:
		return false
	a.visible = an
	b.visible = not an
	return true


## Die roten Lampenpunkte dunkel (Kupfer-Rampe), Rest unverändert.
static func _ohne_lampe(tex: Texture2D) -> Texture2D:
	var k := tex.get_rid().get_id()
	if _aus_cache.has(k):
		return _aus_cache[k]
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.s > 0.45 and c.v > 0.45 and (c.h < 0.05 or c.h > 0.95):
				img.set_pixel(x, y, Color("573626") if c.v > 0.8 else Color("331c15"))
	var aus := ImageTexture.create_from_image(img)
	_aus_cache[k] = aus
	return aus


## Ringterminal (2×2-Feld): Konsole mit Ringleuchte. null = Rückfall auf Sockel, Ring und Stein.
static func terminal(eltern: Node3D, mitte: Vector3) -> Node3D:
	var tex := _bild("terminal")
	if tex == null:
		return null
	var s := _stehend(tex, 2.1)
	s.position = mitte
	eltern.add_child(s)
	return s


## Beam: Pixelfunken steigen mit der Lichtsäule auf und verlöschen (die Säule selbst baut nemesis.gd bzw. brakk_landung.gd).
## `mal` (2.12., Block L3): wie weit um den Fuß sie stehen – Brakks Landung braucht sie außerhalb seiner Augen.
static func funken(eltern: Node3D, fuss: Vector3, farbe: Color, mal: float = 1.0) -> void:
	for i in FUNKEN:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * (0.06 if i % 3 else 0.09)
		m.mesh = box
		var stoff := StandardMaterial3D.new()
		stoff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		stoff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		stoff.albedo_color = Color.WHITE if i % 4 == 0 else farbe
		m.material_override = stoff
		var winkel := TAU * float(i) / FUNKEN + randf() * 0.4
		var weit := randf_range(0.12, 0.3) * mal
		m.position = fuss + Vector3(cos(winkel) * weit, randf_range(0.0, 0.6), sin(winkel) * weit)
		eltern.add_child(m)
		var tw := m.create_tween()
		tw.set_parallel(true)
		var sek := FUNKEN_SEK * randf_range(0.7, 1.0)
		tw.tween_property(m, "position:y", m.position.y + randf_range(1.6, 3.2), sek).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(stoff, "albedo_color:a", 0.0, sek).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(m.queue_free)


## Klang-Hook „beamen“: eigener Klang, sobald assets/ton/beamen.(ogg|wav) da ist, bis dahin der bisherige.
static func beam_klang() -> String:
	return "beamen" if ResourceLoader.exists("res://assets/ton/beamen.ogg") or ResourceLoader.exists("res://assets/ton/beamen.wav") else "tc-arc"
