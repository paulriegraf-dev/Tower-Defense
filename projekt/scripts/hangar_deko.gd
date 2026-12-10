class_name HangarDeko
extends Node3D
## 02.12. (Block N4, Paul): Leben im Hangar – Wandmonitore mit den Gesuchten, laufende Bodenlichter, gelegentliche Funken
## und eine kleine Wartungsdrohne an der Rückwand. Alles steht hinter oder neben den Figuren; weiter() ruft hangar.gd auf.
## 9.12. (Paul): ohne Drohne; Requisiten im Stil der Waffenschränke (Munitions-, Scharfschützen-, Kartenschrank, Rüstung –
## PixelLab), die Monitore zeigen die ganze Figur mit Namen statt eines Kopfausschnitts.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const MONITORE: Array[Vector3] = [Vector3(-3.5, 4.75, -9.72), Vector3(3.5, 4.75, -9.72)]
const MONITOR := Vector2(1.36, 1.62)
const MONITOR_SEK := 3.6
const LICHTER := 11                          # Bodenlichter je Seite
const FUNKEN_ORTE: Array[Vector3] = [Vector3(-8.3, 4.4, -3.6), Vector3(8.3, 3.6, -7.1), Vector3(4.6, 5.5, -9.6)]
const SCHWEISS := Vector3(-6.8, 1.75, -8.3)  # dort arbeitet die Drohne (über der Werkbank)
const DROHNE_WEG: Array[Vector3] = [Vector3(-6.5, 2.5, -8.1), Vector3(-5.0, 4.9, -8.6), Vector3(5.2, 5.1, -8.6), Vector3(6.4, 2.9, -8.0), Vector3(2.4, 5.4, -8.8)]
const DROHNE_TEMPO := 1.5

var hangar: Node = null
var _lichter: Array = []                     # je [Stoff, Nummer]
var _monitore: Array = []                    # je {"bild": Sprite3D, "text": Label3D, "zeile": MeshInstance3D, "ort": Vector3, "ab": float, "i": int}
var _koepfe: Array = []                      # je [Texture2D, Rect2, Name]
var _drohne: Sprite3D = null
var _drohne_ziel := 0
var _drohne_rast := 3.0
var _schweiss_in := 0.4
var _funken_in := 2.5
var _t := 0.0


func einrichten(p_hangar: Node) -> void:
	hangar = p_hangar
	hangar._requisit("werkbank", Vector3(-7.0, 0.0, -8.6), 0.029, false)
	hangar._requisit("munition", Vector3(6.4, 0.0, -8.4), 0.032, false)        # 9.12.: statt Energiezellen
	hangar._requisit("scharfschrank", Vector3(8.0, 0.0, -8.9), 0.032, true)    # 9.12.: statt Kiste mit Helm
	hangar._requisit("ruestung", Vector3(-8.4, 0.0, -9.0), 0.032, false)
	hangar._requisit("staender", Vector3(-4.6, 0.0, -9.2), 0.032, false)
	hangar._requisit("staender", Vector3(4.6, 0.0, -9.2), 0.032, true)
	for seite: float in [-1.0, 1.0]:
		for i in LICHTER:
			var punkt: MeshInstance3D = hangar._kasten(Vector3(0.14, 0.03, 0.3), Color("3f7c86"), Vector3(5.98 * seite, 0.03, 4.4 - i * 1.05))
			_lichter.append([punkt.material_override, i])
	for ort: Vector3 in MONITORE:
		_monitor(ort)
	var tex: Texture2D = null   # 9.12. (Paul): keine Wartungsdrohne mehr
	if tex != null:
		_drohne = Sprite3D.new()
		_drohne.texture = tex
		_drohne.pixel_size = 0.026
		_drohne.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_drohne.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_drohne.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_drohne.position = DROHNE_WEG[0]
		add_child(_drohne)


func _monitor(ort: Vector3) -> void:
	hangar._kasten(Vector3(MONITOR.x + 0.22, MONITOR.y + 0.22, 0.12), Color("4e6571"), ort)
	hangar._kasten(Vector3(MONITOR.x + 0.12, MONITOR.y + 0.12, 0.14), Color("1b1a28"), ort)
	hangar._kasten(Vector3(MONITOR.x, MONITOR.y, 0.16), Color("28153e"), ort)
	var s := Sprite3D.new()
	s.pixel_size = 0.044
	s.region_enabled = true
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.modulate = Color(0.86, 0.8, 1.0)
	s.position = ort + Vector3(0, 0.16, 0.12)
	add_child(s)
	var l := Label3D.new()
	l.font = Stil.schrift()
	l.font_size = 25
	l.outline_size = 0
	l.pixel_size = 0.0125
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.modulate = Color("e8945a")
	l.position = ort + Vector3(0, -0.6, 0.12)
	add_child(l)
	var zeile: MeshInstance3D = hangar._kasten(Vector3(MONITOR.x, 0.04, 0.02), Color("856391"), ort + Vector3(0, 0, 0.14))
	_monitore.append({"bild": s, "text": l, "zeile": zeile, "ort": ort, "ab": -1.0, "i": _monitore.size() - 1})


## Die Figuren für die Monitore – 9.12. (Paul): der ganze Körper (Standbild), nicht nur der Kopf.
func besetzen(figuren: Array) -> void:
	_koepfe.clear()
	for f: Dictionary in figuren:
		if str(f["was"]) != "aktiv" or bool((f["p"] as Dictionary).get("sonde", false)):
			continue
		var b: Rect2i = f["benutzt"]
		_koepfe.append([f["blatt"], Rect2(b.position.x - 1, b.position.y - 1, b.size.x + 2, b.size.y + 2), str((f["p"] as Dictionary).get("name", ""))])


func weiter(dt: float) -> void:
	_t += dt
	for x: Array in _lichter:   # ein Lichtpunkt läuft von vorn zum Podest
		var d := fposmod(_t * 5.0 - float(x[1]), LICHTER + 4.0)
		(x[0] as StandardMaterial3D).albedo_color = Color("22424a").lerp(Color("c8f4ff"), clampf(1.0 - d * 0.4, 0.0, 1.0))
	for m: Dictionary in _monitore:
		_monitor_weiter(m)
	_drohne_weiter(dt)
	_funken_in -= dt
	if _funken_in <= 0.0:
		_funken_in = randf_range(3.5, 8.0)
		funken(FUNKEN_ORTE[randi() % FUNKEN_ORTE.size()], Color("f0c040"), 9)


func _monitor_weiter(m: Dictionary) -> void:
	var ort: Vector3 = m["ort"]
	(m["zeile"] as Node3D).position.y = ort.y + MONITOR.y * (0.5 - fposmod(_t * 0.35 + ort.x, 1.0))
	var s: Sprite3D = m["bild"]
	if _koepfe.is_empty():
		(m["text"] as Label3D).text = "…"
		s.visible = false
		return
	if float(m["ab"]) < 0.0 or _t - float(m["ab"]) >= MONITOR_SEK:
		m["ab"] = _t
		m["i"] = (int(m["i"]) + (2 if _koepfe.size() > 2 else 1)) % _koepfe.size()
		var k: Array = _koepfe[int(m["i"])]
		s.texture = k[0]
		s.region_rect = k[1]
		var r: Rect2 = k[1]   # 9.12.: so groß, dass die ganze Figur über dem Namen Platz hat
		s.pixel_size = minf((MONITOR.y - 0.5) / r.size.y, (MONITOR.x - 0.14) / r.size.x)
		s.position = (m["ort"] as Vector3) + Vector3(0, 0.2, 0.12)
		(m["text"] as Label3D).text = str(k[2])
	var seit := _t - float(m["ab"])
	s.visible = seit > 0.12 and fposmod(seit, 2.3) > 0.05   # Umschalten und kurzer Bildfehler


func _drohne_weiter(dt: float) -> void:
	if _drohne == null:
		return
	_drohne.offset.y = roundf(2.0 * sin(_t * 3.1))   # schwebt
	if _drohne_rast > 0.0:
		_drohne_rast -= dt
		if _drohne_ziel == 0:
			_schweiss_in -= dt
			if _schweiss_in <= 0.0:
				_schweiss_in = randf_range(0.15, 0.9)
				funken(SCHWEISS, Color("c8f4ff"), 3)
		if _drohne_rast <= 0.0:
			_drohne_ziel = (_drohne_ziel + 1) % DROHNE_WEG.size()
		return
	var ziel := DROHNE_WEG[_drohne_ziel]
	_drohne.flip_h = ziel.x < _drohne.position.x
	_drohne.position = _drohne.position.move_toward(ziel, DROHNE_TEMPO * dt)
	if _drohne.position.distance_to(ziel) < 0.02:
		_drohne_rast = 6.0 if _drohne_ziel == 0 else randf_range(0.8, 2.0)


## Kleine Pixelfunken, die im Bogen fallen.
func funken(ort: Vector3, farbe: Color, zahl: int) -> void:
	for i in zahl:
		var m: MeshInstance3D = hangar._kasten(Vector3.ONE * (0.07 if i % 3 else 0.1), farbe if i % 2 else Color.WHITE, ort)
		var weg := Vector3(randf_range(-0.7, 0.7), randf_range(0.1, 0.6), randf_range(0.0, 0.5))
		var tw := m.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_method(func(t: float) -> void: m.position = ort + weg * t + Vector3(0, -2.2 * t * t, 0), 0.0, 1.0, randf_range(0.35, 0.7))
		tw.tween_callback(m.queue_free)
