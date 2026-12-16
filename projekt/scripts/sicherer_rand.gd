class_name SichererRand
## Sichere Ränder (iPhone im Querformat: Notch seitlich, Home-Balken unten). Die Web-App läuft mit
## viewport-fit=cover bis an den Rand; HUD, Ego-Oberfläche, Touch-Knöpfe und Startmenü werden in die sichere Fläche
## eingepasst (gleichmäßig etwas kleiner, mittig). Am PC sind alle Ränder 0 – dort ändert sich nichts.
## Gerechnet wird in der sichtbaren Spielfläche (Bildflaeche, aspect expand – kurze Seite 1280 bzw. 720): Was in
## Balken fällt (nur jenseits von 21:9 bzw. 4:3), zählt nicht. Zum Ausprobieren: TD_RAND="links,oben,rechts,unten" in Spielpixeln.

const BREITE := 1280.0
const HOEHE := 720.0

static var _fenster := Vector2i(-1, -1)
static var _raender := Vector4.ZERO   # links, oben, rechts, unten (Spielpixel)
static var _bild := -1
static var _wieder_ms := 0


## Ränder in Spielpixeln (je Bild höchstens einmal berechnet; im Browser nur neu, wenn sich die Fenstergröße ändert).
static func raender() -> Vector4:
	var n := Engine.get_process_frames()
	if n == _bild:
		return _raender
	_bild = n
	var ms := Time.get_ticks_msec()   # Umgebung und Fenstergröße höchstens fünfmal je Sekunde fragen (~0,07 ms je Aufruf)
	if ms < _wieder_ms:
		return _raender
	_wieder_ms = ms + 200
	var sim := OS.get_environment("TD_RAND")
	if sim != "":
		var w := sim.split(",")
		if w.size() == 4:
			_raender = Vector4(float(w[0]), float(w[1]), float(w[2]), float(w[3]))
		return _raender
	var fenster := DisplayServer.window_get_size()
	if fenster == _fenster:
		return _raender
	_fenster = fenster
	_raender = _berechne(Vector2(fenster))
	return _raender


static func _berechne(fenster: Vector2) -> Vector4:
	if fenster.x <= 0.0 or fenster.y <= 0.0:
		return Vector4.ZERO
	var phys := Vector4.ZERO   # Ränder in Fensterpixeln
	if OS.has_feature("web"):
		var js: Variant = JavaScriptBridge.eval("""(function(){var d=document.createElement('div');
d.style.cssText='position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
document.body.appendChild(d);var c=getComputedStyle(d);
var r=[parseFloat(c.paddingLeft)||0,parseFloat(c.paddingTop)||0,parseFloat(c.paddingRight)||0,parseFloat(c.paddingBottom)||0,window.innerWidth||1];
d.remove();return JSON.stringify(r);})()""", true)
		var r: Variant = JSON.parse_string(str(js)) if js != null else null
		if r is Array and (r as Array).size() == 5:
			var a: Array = r
			var css_zu_fenster := fenster.x / maxf(1.0, float(a[4]))   # Canvas-Pixel je CSS-Pixel
			phys = Vector4(float(a[0]), float(a[1]), float(a[2]), float(a[3])) * css_zu_fenster
	elif OS.has_feature("mobile"):
		# nur Handy/Tablet – am PC meldet Windows die Taskleiste als Rand, dort soll sich nichts ändern
		var sicher := DisplayServer.get_display_safe_area()
		var bild := DisplayServer.screen_get_size()
		if sicher.size.x > 0 and sicher.size != bild:
			phys = Vector4(sicher.position.x, sicher.position.y, bild.x - sicher.end.x, bild.y - sicher.end.y)
	if phys == Vector4.ZERO:
		return Vector4.ZERO
	# Spielfläche im Fenster: Maßstab und Balken (gibt es nur jenseits von 21:9 bzw. 4:3)
	var g := Bildflaeche.groesse()
	var s := minf(fenster.x / g.x, fenster.y / g.y)
	var bx := (fenster.x - g.x * s) / 2.0
	var by := (fenster.y - g.y * s) / 2.0
	return Vector4(maxf(0.0, phys.x - bx) / s, maxf(0.0, phys.y - by) / s, maxf(0.0, phys.z - bx) / s, maxf(0.0, phys.w - by) / s)


## Sichere Fläche in Spielpixeln (sichtbare Fläche ohne Notch und Home-Balken).
static func sicher() -> Rect2:
	var r := raender()
	var g := Bildflaeche.groesse()
	return Rect2(Vector2(r.x, r.y), g - Vector2(r.x + r.z, r.y + r.w))


## Maßstab (≤ 1), mit dem eine 1280×720-Oberfläche in die sichere Fläche passt.
static func faktor() -> float:
	var f := sicher().size
	return minf(1.0, minf(f.x / BREITE, f.y / HOEHE))


## Linke obere Ecke der eingepassten 1280×720-Oberfläche (mittig in der sicheren Fläche).
static func versatz() -> Vector2:
	var f := sicher()
	var k := faktor()
	return (f.position + (f.size - Vector2(BREITE, HOEHE) * k) / 2.0).floor()


## Control, dessen Inhalt 1280×720 bei Maßstab `grund` füllt, mittig in die sichere Fläche setzen.
static func einpassen(c: Control, grund: float = 1.0) -> void:
	var k := faktor()
	c.scale = Vector2(grund * k, grund * k)
	c.position = versatz()


## Control über die ganze sichere Fläche legen (Inseln an die echten Kanten). Gibt die Fläche in den eigenen
## Einheiten zurück (bei grund 2 am PC z. B. 640×400 auf 16:10); 1280×720 → 640×360 wie bisher.
static func einpassen_voll(c: Control, grund: float = 1.0) -> Vector2:
	var f := sicher()
	var k := faktor()
	c.scale = Vector2(grund * k, grund * k)
	c.position = f.position.floor()
	return (f.size / (grund * k)).floor()


## Bildpunkt (Spielfläche) -> Koordinaten der eingepassten Oberfläche, und zurück.
static func nach_innen(p: Vector2) -> Vector2:
	return (p - versatz()) / faktor()


static func nach_aussen(p: Vector2) -> Vector2:
	return p * faktor() + versatz()


## Wie oben, für Oberflächen aus einpassen_voll (Ursprung an der Ecke der sicheren Fläche).
static func nach_innen_voll(p: Vector2) -> Vector2:
	return (p - sicher().position.floor()) / faktor()


static func nach_aussen_voll(p: Vector2) -> Vector2:
	return p * faktor() + sicher().position.floor()
