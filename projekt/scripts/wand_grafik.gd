class_name WandGrafik
## 30.11. (Einheiten-Grafik E4): feinere Bilder für Erdwall und Stellung (`wand/<name>_v2.png`, gleiches Design).
## Umschalten mit V2 für den Vorher/Nachher-Vergleich; fehlt ein v2-Bild, gilt das alte.

const V2 := true


static func pfad(name: String) -> String:
	if V2 and ResourceLoader.exists(Werte.NEU + "wand/" + name + "_v2.png"):
		return "wand/" + name + "_v2.png"
	return "wand/" + name + ".png"


## Stellung: dasselbe Frontbild, nur das Leuchtband eine Lichtstufe heller (Cyan → Hellgrau/Weiß), damit man die
## Stellung auch ohne Truppe vom Wall unterscheidet (Paul 1.12.). Einmal je Bild umgefärbt.
const BAND_HELL := {"3f7c86": "74b3bb", "74b3bb": "70d0da", "70d0da": "e5e8e7", "6fe6ff": "e5e8e7", "e5e8e7": "ffffff"}
static var _hell := {}

static func hell(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var id := tex.get_instance_id()
	if not _hell.has(id):
		var b := tex.get_image()
		if b.is_compressed():
			b.decompress()
		b.convert(Image.FORMAT_RGBA8)
		for y in b.get_height():
			for x in b.get_width():
				var c := b.get_pixel(x, y)
				if c.a8 > 0 and BAND_HELL.has(c.to_html(false)):
					b.set_pixel(x, y, Color(str(BAND_HELL[c.to_html(false)]), c.a))
		_hell[id] = ImageTexture.create_from_image(b)
	return _hell[id]
