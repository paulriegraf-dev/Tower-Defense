class_name RingBilder
extends RefCounted
## Brakk-Mode – Pixelbilder der Ringe (16×16), aus Zeichenrastern gebaut. Platzhalter bis zu den PixelLab-Bildern;
## jede Form folgt einem Entwurf von Paul (Auge in Klauen, Drache, Tech-Band, Blockturm, Pyramiden, Goldrüstung, Zielscheibe).
## Zeichen: . leer, o Umriss, m Metall, M Metall hell, d Metall dunkel, k schwarz, g Gold, G Gold hell, w weiß,
##          s Stein (Ringfarbe), S Stein hell, r Stein dunkel.

const RASTER := {
	"durchschuss": [   # Auge in Klauen
		"..o..........o..",
		".oMo..oooo..oMo.",
		".omMooMwwMooMmo.",
		"..omowwwwwwomo..",
		".omowwSsswwwomo.",
		"omMowwsrkswwoMmo",
		".omowwssrswwomo.",
		"..omowwwwwwomo..",
		".omMooMwwMooMmo.",
		".oMmo.oooo.omMo.",
		".om..........mo.",
		"om............mo",
		"om............mo",
		".om..........mo.",
		"..ommmmmmmmmmo..",
		"...oooooooooo...",
	],
	"laser": [   # schwarzer Drache mit rotem Kristall
		"o..o........o..o",
		"ok.ko.oooo.ok.ko",
		".okkookSSkookko.",
		"..okkkSsssskko..",
		".okkkssSsssskko.",
		"okkkrssssssrkkko",
		".okkkrssssrkkko.",
		"..okkkrrrrkkko..",
		".okkkkkkkkkkkko.",
		".okso.oooo.oskko",
		".ok..........ko.",
		"ok............ko",
		"os............so",
		".ok..........ko.",
		"..okksskksskko..",
		"...oooooooooo...",
	],
	"feuerteam": [   # Tech-Band mit Lichtleiste und rundem Emitter
		"................",
		"................",
		"....oooooooo....",
		"..ooMMMMMMMMoo..",
		".oMMssssssssMMo.",
		"oMMMMMMMMMoooMMo",
		"omdddddddmoSSomo",
		"omo......omSSomo",
		"omo.......oooMmo",
		"omo..........omo",
		"omo..........omo",
		"oMo..........oMo",
		".oMoo......ooMo.",
		".oMssoooooossMo.",
		"..ooMMMMMMMMoo..",
		"....oooooooo....",
	],
	"minigun": [   # gestapelte Blöcke mit Gitter
		"................",
		".oooo.oooo.oooo.",
		".osdo.osdo.osdo.",
		".odso.odso.odso.",
		".oddoooddoooddo.",
		".odmmdddmmdddmo.",
		".oddmmdddmmdddo.",
		".odddddddddddddo",
		"..odo......odo..",
		".odo........odo.",
		"od............do",
		"od............do",
		"od............do",
		".od..........do.",
		"..odddddddddddo.",
		"...oooooooooooo.",
	],
	"abpraller": [   # zwei Pyramiden
		"..........o.....",
		".........oMo....",
		"...o....oMmdo...",
		"..oMo..oMmmddo..",
		".oMmdooMmmmdddo.",
		"oMmmddoMmmsdddo.",
		"oMmsddooMsdddo..",
		".ooooooooooooo..",
		"..odo......odo..",
		".odo........odo.",
		"od............do",
		"od............do",
		"od............do",
		".od..........do.",
		"..oddddddddddo..",
		"...oooooooooo...",
	],
	"brandfeld": [   # Goldrüstung mit Rubin
		"....oooooooo....",
		"..ooGggggggGoo..",
		".oGgoooooooogGo.",
		".ogorsSSsssrogo.",
		"oGgorssSsssrogGo",
		"oggorssssssrogg.",
		".oGgoorrrrrogGo.",
		"..ogwggggggwgo..",
		"..oogggggggggo..",
		".ogo........ogo.",
		"og............go",
		"og............go",
		"oG............Go",
		".og..........go.",
		"..oggggggggggo..",
		"...oooooooooo...",
	],
	"markierung": [   # Zielring – oranges Fadenkreuz in silberner Fassung
		"......oo........",
		"....oossoo......",
		"...osMsoSso.....",
		"..osoooMooso....",
		"..ssoMMsMMoss...",
		"..oMMoSSSoMMo...",
		"..ssoMMsMMoss...",
		"..osoooMooso....",
		"...osMsoSso.....",
		"....oossoo......",
		".om...oo.....mo.",
		"om............mo",
		"om............mo",
		".om..........mo.",
		"..ommmmmmmmmmo..",
		"...oooooooooo...",
	],
	"bollwerk": [   # Wallring – blauer Mauerschild mit Zinnen
		"..oo.oo.oo.oo...",
		"..os.os.os.os...",
		".ossossossosso..",
		".oSSSSSSSSSSso..",
		".osddsddsddsso..",
		".osssssssssss o.",   # sprache: fest (Pixelbild)
		".osdsddsddsdso..",
		"..osssssssssso..",
		"...osssssssso...",
		"....oooooooo....",
		".od..........do.",
		"od............do",
		"od............do",
		".od..........do.",
		"..oddddddddddo..",
		"...oooooooooo...",
	],
	"plasmagel": [   # grüne Zielscheibe mit Goldkreuz
		"......oGGo......",
		"....ooogGooo....",
		"...osssogosss o.",   # sprache: fest (Pixelbild)
		"..osSoooooossso.",
		".oGosoSSSSoosGo.",
		"oGGgoSoooSogGGGo",
		".oGosoSSSSoosGo.",
		"..ossoooooosso..",
		"...osssogossso..",
		"....ooogGooo....",
		".om...oGGo...mo.",
		"om............mo",
		"om............mo",
		".om..........mo.",
		"..ommmmmmmmmmo..",
		"...oooooooooo...",
	],
}

static var _cache := {}


## Ringsymbole 24×24 aus PixelLab nach denselben Entwürfen (Form und Ringfarbe im Bild). Fehlt die
## Datei, liefert `symbol` das alte 16×16-Raster (Rückfall). `bild` bleibt das Raster (Lexikon, 3D-Marken rechnen mit 16).
const SYMBOL_PFAD := "res://assets/neu/ego/g/ring_%s.png"
static var _symbole := {}


static func symbol(ring: String, farbe: Color) -> Texture2D:
	if not _symbole.has(ring):
		var pfad := SYMBOL_PFAD % ring
		_symbole[ring] = load(pfad) if ResourceLoader.exists(pfad) else null
	var t: Texture2D = _symbole[ring]
	return t if t != null else bild(ring, farbe)


## G7 (Paul 2.12.): EINE Darstellung für Ringe in Listen – der ganze Ring (Band, Fassung, Stein) aus `symbol`, überall gleich
## groß: Ringleiste, Lichtterminal (Finger und Kaufliste), Übersicht. LISTE ist in UI-Einheiten (720p 32 px, 1080p 48 px).
const LISTE := 32.0


static func zeichne_liste(ci: CanvasItem, ring: String, mitte: Vector2, hell: float = 1.0, groesse: float = LISTE) -> void:
	var t := symbol(ring, Einheit.ABZEICHEN.get(ring, Color.WHITE))
	ci.draw_circle(mitte, groesse * 0.5, Color(1, 1, 1, 0.10))   # schwache Unterlage: dunkle Ringe (Glutstrahl, Wall) behalten ihre Silhouette
	var k := 0.55 + 0.45 * hell   # weniger hell = abgedunkelt, aber deckend (durchsichtig verschwimmen dunkle Ringe mit dem Hintergrund)
	ci.draw_texture_rect(t, Rect2((mitte - Vector2(groesse, groesse) / 2.0).round(), Vector2(groesse, groesse)), false, Color(k, k, k, 1.0))


## Fassung als Finger-Overlay für den neuen Handschuh (7×6, per Hand gezeichnet; Band über den Finger,
## darüber die Form des Rings im Kleinen). Zeichen wie oben, dazu g/G Gold, w weiß, k schwarz.
## Zustände: 0 leuchtend (Stein hell, Glanzpunkt), 1 glimmend (Stein in Ringfarbe), 2 aus (Stein dunkel).
const FINGER_MITTE := Vector2(3.5, 3.5)   # Mitte des Bands im Overlay
const FINGER := {
	"durchschuss": [".M...M.", "oMowoMo", ".owswo.", "oMMMMMo", "omdddmo", "ooooooo"],   # Auge in Klauen
	"laser": [".k.S.k.", "okksKko", ".okrko.", "okkkkko", "oksksko", "ooooooo"],         # Drache mit Kristall
	"feuerteam": ["....oo.", "...oSso", "oMMMMMo", "oSSSSSo", "omdddmo", "ooooooo"],     # Tech-Band mit Lichtleiste
	"minigun": ["..oso..", ".osSso.", ".osrso.", "odddddo", "omsmsmo", "ooooooo"],       # Blockturm
	"abpraller": ["....o..", ".o.oSo.", "oSooSso", "odddddo", "omdmdmo", "ooooooo"],     # zwei Pyramiden
	"brandfeld": [".oGGGo.", "oGsSsGo", "oGrsrGo", "ogggggo", "oGgggGo", "ooooooo"],     # Goldrüstung mit Rubin
	"markierung": ["..oso..", ".ssSss.", "..oso..", "oMMMMMo", "ommmmmo", "ooooooo"],    # Fadenkreuz
	"bollwerk": ["oSoSoSo", "ossssso", "osdsdso", "odddddo", "omdmdmo", "ooooooo"],      # Mauerschild mit Zinnen
	"plasmagel": ["...G...", ".osGso.", "oGGGGGo", ".osGso.", "oMMMMMo", "ooooooo"],     # Zielscheibe mit Goldkreuz
}
static var _finger_cache := {}


static func finger(ring: String, farbe: Color, zustand: int) -> Texture2D:
	var schluessel := "%s:%d" % [ring, zustand]
	if _finger_cache.has(schluessel):
		return _finger_cache[schluessel] as Texture2D
	var raster: Array = FINGER.get(ring, FINGER["feuerteam"])
	var img := Image.create(7, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var stein := farbe if zustand == 1 else (farbe.lightened(0.3) if zustand == 0 else farbe.darkened(0.55))
	var pal := {
		"o": Color("000000"), "m": Color("8a949f"), "M": Color("b8c0c6"), "d": Color("4e6571"), "k": Color("1b1a28"),
		"g": Color("c9952e"), "G": Color("ffd66b"), "w": Color("e5e8e7"),
		"s": stein, "S": stein.lightened(0.45) if zustand != 2 else stein, "r": stein.darkened(0.4), "K": Color.WHITE if zustand == 0 else stein.lightened(0.45),
	}
	for y in mini(6, raster.size()):
		var z: String = raster[y]
		for x in mini(7, z.length()):
			if pal.has(z[x]):
				img.set_pixel(x, y, pal[z[x]] as Color)
	if zustand == 0:
		# Glanzpunkt auf dem hellsten Steinpixel der obersten Zeilen
		for y in 3:
			var z: String = raster[y]
			var x := z.find("S")
			if x >= 0:
				img.set_pixel(x, y, Color.WHITE)
				break
	var tex := ImageTexture.create_from_image(img)
	_finger_cache[schluessel] = tex
	return tex


static func bild(ring: String, farbe: Color) -> Texture2D:
	if _cache.has(ring):
		return _cache[ring] as Texture2D
	var raster: Array = RASTER.get(ring, RASTER["feuerteam"])
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pal := {
		"o": Color("15121b"), "m": Color("8a93a6"), "M": Color("d0d6e2"), "d": Color("3a3f4c"), "k": Color("232029"),
		"g": Color("c9952e"), "G": Color("ffd66b"), "w": Color("f2f2f2"),
		"s": farbe, "S": farbe.lightened(0.45), "r": farbe.darkened(0.45),
	}
	for y in mini(16, raster.size()):
		var z: String = raster[y]
		for x in mini(16, z.length()):
			var c := z[x]
			if pal.has(c):
				img.set_pixel(x, y, pal[c] as Color)
	var tex := ImageTexture.create_from_image(img)
	_cache[ring] = tex
	return tex
