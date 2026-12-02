class_name Befehl24Feindbild
extends RefCounted
## H4 (1.12., Paul: „Visierglut + roter Umriss“): In Befehl 24 sind die Technoclan-Truppen Brakks Gegner, sehen aber aus wie
## eigene Leute. Kennung: das Visier glüht orange (#e8945a, Kern #eed7d1) – gemalt in eine Kopie des Blatts, wie NemesisLook.
## Der Körper bleibt Technoclan. Benannte (Look, goldener Umriss) und Bosse (eigenes Blatt) bekommen die Glut nicht.
## Der rote Umriss hinter Wänden steht in hd_ansicht.gd (_spiegle).

const GLUT := Color("e8945a")
const GLUT_HELL := Color("eed7d1")

static var _cache := {}   # Textur-ID -> Textur mit Glut


## Visier der Figur glühen lassen (Stand/Lauf und Stellungs-Haltung). Merkt sich die Originale (zuruecknehmen()).
static func anziehen(e: Einheit) -> void:
	if e == null or not is_instance_valid(e) or e._sprite == null or e._sprite.has_meta("feind_glut"):
		return
	var s: Figur = e._sprite
	var orig := {}
	var jetzt := s.texture
	for teil: String in ["normal", "haltung"]:
		var d: Dictionary = s._normal if teil == "normal" else s._haltung
		if not d.has("tex") or d["tex"] == null:
			continue
		var alt: Texture2D = d["tex"]
		orig[teil] = alt
		var neu := _bild(alt, int(d.get("zelle", 48)))
		d["tex"] = neu
		if jetzt == alt:
			s.texture = neu
	s.set_meta("feind_glut", orig)


## Glut wieder weg (vor dem Look eines Benannten – NemesisLook erkennt das Visier an seiner grünen/türkisen Farbe).
static func zuruecknehmen(e: Einheit) -> void:
	if e == null or not is_instance_valid(e) or e._sprite == null or not e._sprite.has_meta("feind_glut"):
		return
	var s: Figur = e._sprite
	var orig: Dictionary = s.get_meta("feind_glut")
	var jetzt := s.texture
	for teil: String in orig:
		var d: Dictionary = s._normal if teil == "normal" else s._haltung
		var mit: Texture2D = d.get("tex")
		d["tex"] = orig[teil]
		if jetzt == mit:
			s.texture = orig[teil]
	s.remove_meta("feind_glut")


static func _bild(tex: Texture2D, z: int) -> Texture2D:
	var k := [tex.get_rid().get_id(), z]
	if _cache.has(k):
		return _cache[k]
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var punkte := _visier(img, z)
	if punkte.size() < 8 and tex.resource_path.ends_with("_elite.png"):
		# 1.12. (Paul): Elite ohne leuchtendes Visier (Plasmawerfer: silberne Glaskuppel) – die Kuppel liegt, wo das Grundblatt
		# sein Visier hat (gleiches Raster); dort glüht sie, damit jeder Feind eine Kennung trägt
		var grund_pfad := tex.resource_path.replace("_elite.png", ".png")
		var grund := (load(grund_pfad) as Texture2D).get_image() if ResourceLoader.exists(grund_pfad) else null
		if grund != null and grund.get_size() == img.get_size():
			if grund.is_compressed():
				grund.decompress()
			grund.convert(Image.FORMAT_RGBA8)
			for p: Vector2i in _visier(grund, z):
				var c := img.get_pixel(p.x, p.y)
				if c.a > 0.5 and c.v > 0.3:
					punkte.append(p)
	for p: Vector2i in punkte:
		var c := img.get_pixel(p.x, p.y)
		img.set_pixel(p.x, p.y, Color(GLUT_HELL if c.v > 0.97 and c.s < 0.45 else GLUT, c.a))
	var aus := ImageTexture.create_from_image(img)
	_cache[k] = aus
	return aus


## Visierpunkte je Zelle (quadratisch, Höhe = Zellgröße), nur in der Kopfzone: unter dem Helmkamm (obere 12 %) bis zur
## Hälfte der Figur – so bleiben Kamm (Kennfarbe), Ärmel und Effekte, wie sie sind.
static func _visier(img: Image, z: int) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	for zy in range(0, img.get_height() - z + 1, z):
		for zx in range(0, img.get_width() - z + 1, z):
			var u := img.get_region(Rect2i(zx, zy, z, z)).get_used_rect()
			if u.size.y < 6:
				continue
			for y in range(zy + u.position.y + int(u.size.y * 0.12), zy + u.position.y + int(u.size.y * 0.5)):
				for x in range(zx + u.position.x, zx + u.end.x):
					if NemesisLook._ist_visier(img.get_pixel(x, y)):
						aus.append(Vector2i(x, y))
	return aus
