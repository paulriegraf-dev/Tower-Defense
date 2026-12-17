class_name PaulFx
extends RefCounted
## Pauls Zauber-Effekte aus Sprite-Sheets (Teil von PaulZauber, `z.fx`). Die Sheets liegen in `assets/neu/fx/paul/`,
## mit pixelfx gerendert (Gold- bzw. Violett-Rampe) und auf palette.png + Gold-Rampe reduziert. Alle Texturen sind
## vorab geladen (preload) und die Flächen kommen aus einem Vorrat: kein Laden und kein Anlegen beim ersten Zauber.
##   bombe_knall  Glücksbombe platzt         goldregen  Sternenregen beim Goldregen    wirbel  Geldwirbel (Schleife)
##   kegel        Münzfächer (am Boden)       linie      Würfelwurf (am Boden)          aura    Paul selbst (Schleife)
##   holo         Falschgeld baut sich auf    spiegel    Spiegel-Silhouetten erscheinen  funke   Sprung der Inflation

## Je Sheet: Zelle, Bilder, Spalten, Bilder je Sekunde, Wirkpunkt in der Zelle, Schleife, Textur.
const SHEETS := {
	"bombe_knall": {"zelle": Vector2(224, 200), "bilder": 18, "spalten": 18, "fps": 15.0, "anker": Vector2(112, 100), "schleife": false, "tex": preload("res://assets/neu/fx/paul/bombe_knall.png")},
	"goldregen": {"zelle": Vector2(232, 172), "bilder": 32, "spalten": 32, "fps": 15.0, "anker": Vector2(124, 150), "schleife": false, "tex": preload("res://assets/neu/fx/paul/goldregen.png")},
	"wirbel": {"zelle": Vector2(196, 168), "bilder": 30, "spalten": 30, "fps": 15.0, "anker": Vector2(98, 152), "schleife": true, "tex": preload("res://assets/neu/fx/paul/wirbel.png")},
	"kegel": {"zelle": Vector2(184, 104), "bilder": 18, "spalten": 18, "fps": 15.0, "anker": Vector2(12, 50), "schleife": true, "tex": preload("res://assets/neu/fx/paul/kegel.png")},
	"aura": {"zelle": Vector2(88, 84), "bilder": 24, "spalten": 24, "fps": 10.0, "anker": Vector2(44, 68), "schleife": true, "tex": preload("res://assets/neu/fx/paul/aura.png")},
	"holo": {"zelle": Vector2(128, 150), "bilder": 20, "spalten": 20, "fps": 15.0, "anker": Vector2(64, 136), "schleife": false, "tex": preload("res://assets/neu/fx/paul/holo.png")},
	"funke": {"zelle": Vector2(136, 80), "bilder": 16, "spalten": 16, "fps": 30.0, "anker": Vector2(44, 64), "schleife": false, "tex": preload("res://assets/neu/fx/paul/funke.png")},
	"linie": {"zelle": Vector2(128, 32), "bilder": 15, "spalten": 15, "fps": 30.0, "anker": Vector2(108, 16), "schleife": true, "tex": preload("res://assets/neu/fx/paul/linie.png")},
	"spiegel": {"zelle": Vector2(128, 150), "bilder": 20, "spalten": 20, "fps": 15.0, "anker": Vector2(64, 136), "schleife": false, "tex": preload("res://assets/neu/fx/paul/spiegel.png")},
}
const PIXEL := 0.0125   # Weltgröße eines Sheet-Bildpunkts (Felder), wie BrakkFx.SHEET_PIXEL
const VORRAT := 24

var ego: EgoModus
var _laufend: Array = []   # {mi, name, t, dauer, folgt: Node3D oder null, hoehe}
var _frei: Array = []      # MeshInstance3D, versteckt
var gespielt := 0          # Prüfung: so viele Effekte sind gestartet


func _init(e: EgoModus) -> void:
	ego = e


## Alle Texturen, fürs Vorwärmen.
static func alle_texturen() -> Array:
	var aus: Array = []
	for n: String in SHEETS:
		aus.append(SHEETS[n]["tex"])
	return aus


## Spielt ein Sheet bei `wo` (Wirkpunkt). `gross` skaliert, `dauer` > 0 hält eine Schleife so lange, `boden_r` != ZERO
## legt das Bild flach auf den Boden in Richtung `boden_r` (Kegel, Linie). `folgt`: Callable -> Vector3, dem der
## Wirkpunkt jedes Bild folgt. Gibt den Eintrag zurück (für stopp), leer ohne Bild.
func spiele(name: String, wo: Vector3, gross: float = 1.0, farbe: Color = Color.WHITE, dauer: float = -1.0,
		boden_r: Vector2 = Vector2.ZERO, folgt: Callable = Callable()) -> Dictionary:
	if ego == null or ego.hd == null or not SHEETS.has(name):
		return {}
	var d: Dictionary = SHEETS[name]
	var z: Vector2 = d["zelle"]
	var mi := _flaeche()
	var q := mi.mesh as QuadMesh
	q.size = z * PIXEL * gross
	var off := (z * 0.5 - (d["anker"] as Vector2)) * PIXEL * gross
	q.center_offset = Vector3(off.x, -off.y, 0.0)
	var m := mi.material_override as StandardMaterial3D
	m.albedo_texture = d["tex"]
	m.albedo_color = farbe
	m.uv1_scale = Vector3(1.0 / float(d["spalten"]), 1.0 / ceilf(float(d["bilder"]) / float(d["spalten"])), 1)
	var flach := boden_r != Vector2.ZERO
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED if flach else BaseMaterial3D.BILLBOARD_ENABLED
	mi.rotation = Vector3.ZERO
	if flach:   # das Bild liegt am Boden, seine x-Achse zeigt in Richtung boden_r
		mi.rotation = Vector3(-PI / 2.0, -boden_r.angle(), 0.0)
	mi.global_position = wo
	mi.visible = true
	var lang := dauer if dauer > 0.0 else float(d["bilder"]) / float(d["fps"])
	var e := {"mi": mi, "name": name, "t": 0.0, "dauer": lang, "folgt": folgt, "alpha": farbe.a}
	_laufend.append(e)
	_bild(mi, d, 0)
	gespielt += 1
	return e


## Eine Schleife ausblenden lassen (0,3 s).
func stopp(e: Dictionary) -> void:
	if not e.is_empty():
		e["dauer"] = minf(float(e["dauer"]), float(e["t"]) + 0.3)


func weiter(dt: float) -> void:
	var noch: Array = []
	for e: Dictionary in _laufend:
		e["t"] = float(e["t"]) + dt
		var mi: MeshInstance3D = e["mi"]
		var d: Dictionary = SHEETS[e["name"]]
		if float(e["t"]) >= float(e["dauer"]) or not is_instance_valid(mi):
			_zurueck(mi)
			continue
		var n := int(d["bilder"])
		var i := int(float(e["t"]) * float(d["fps"]))
		_bild(mi, d, posmod(i, n) if bool(d["schleife"]) else mini(i, n - 1))
		var f: Callable = e["folgt"]
		if f.is_valid():
			mi.global_position = f.call()
		var rest := float(e["dauer"]) - float(e["t"])
		if bool(d["schleife"]) and rest < 0.3:   # Schleifen blenden aus
			var m := mi.material_override as StandardMaterial3D
			m.albedo_color.a = float(e["alpha"]) * rest / 0.3
		noch.append(e)
	_laufend = noch


func leeren() -> void:
	for e: Dictionary in _laufend:
		_zurueck(e["mi"])
	_laufend.clear()


func _bild(mi: MeshInstance3D, d: Dictionary, i: int) -> void:
	var sp := int(d["spalten"])
	var m := mi.material_override as StandardMaterial3D
	m.uv1_offset = Vector3(float(i % sp) / float(sp), float(i / sp) / ceilf(float(d["bilder"]) / float(sp)), 0)


func _flaeche() -> MeshInstance3D:
	while not _frei.is_empty():
		var mi: MeshInstance3D = _frei.pop_back()
		if is_instance_valid(mi):
			return mi
	var neu := MeshInstance3D.new()
	neu.mesh = QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD   # Licht: über dunklem Grund leuchtend, wie die Sheets gedacht sind
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	neu.material_override = m
	neu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(neu)
	return neu


func _zurueck(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi):
		return
	mi.visible = false
	if _frei.size() < VORRAT:
		_frei.append(mi)
	else:
		mi.queue_free()


## Legt den Vorrat an (beim Start des Helden), damit der erste Zauber nichts anlegen muss.
func vorwaermen() -> void:
	if ego == null or ego.hd == null:
		return
	var neu: Array = []
	for i in 8:
		var mi := _flaeche()
		mi.visible = false
		neu.append(mi)
	_frei.append_array(neu)
