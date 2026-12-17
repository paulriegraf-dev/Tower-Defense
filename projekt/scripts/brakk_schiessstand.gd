class_name BrakkSchiessstand
extends RefCounted
## Schießstand im Übungsgelände (Brakk-Tutorial): eine Theke vor dem Standplatz (BrakkUebungsplan), dahinter bis zu drei Bahnen in die Tiefe
## mit Holo-Raster und ein Kugelfang. Zielfiguren (Myriaden-Attrappen auf Ständern, PixelLab) klappen hoch, fahren
## seitlich auf ihrer Bahn und klappen bei einem Treffer nach hinten um; über dem Ziel steigen die Punkte auf.
## Getroffen wird ein unsichtbarer Gegner, der mit der Figur fährt (Trefferhöhe und -radius über seine Metadaten,
## ego_modus.gd _ziel_mitte/_ziel_radius) – so zählen alle Waffen und Fähigkeiten wie im Spiel.
## Frei: je Bahn eine Figur, sind alle gefallen, stehen sie nach BrakkTutorial.STAND_NEU wieder.
## Challenge: laufend neue Figuren an zufälligen Stellen, jede steht nur STEHT_SEK; tiefere Bahnen zählen mehr,
## Schildträger doppelt. Findet sich vor dem Standplatz kein Platz für Bahnen, stehen die Figuren fest (alte Aufstellung).
## Schwierigkeit (Werte.SCHIESSSTAND_STUFEN, drei Stufentasten am Pult, BrakkUebung): Leicht – langsam, lange stehend;
## Normal; Schwer – schnell, kurz, mit Zickzack, flinken Krabblern (Bonus) und Geiseln (Treffer kostet Punkte).
## Vier Bahnen mit halbhohen Barrieren davor, die Figuren fahren auf Schienen. Attrappen eigener Gegner: Hund,
## Schildträger, Sprenger (robust, mehr Punkte), Battlesphäre (klein, Bonus), Flinke. In der Challenge ducken sich
## Figuren kurz hinter die Barriere (nicht zu treffen). Serie: jeder Treffer ohne entkommene Figur erhöht den
## Multiplikator (×1 … ×4), eine entkommene Figur oder eine getroffene Geisel setzt ihn zurück.

const BAHN_ABSTAND: Array[float] = [4.0, 6.0, 8.0, 10.0]   # Felder vor dem Standplatz
const BAHN_HALB := 2                    # Bahnbreite: so viele Felder zu jeder Seite
const THEKE := 1.6                      # Theke so weit vor dem Startfeld
const PUNKTE: Array[int] = [1, 2, 3, 4] # je Bahn (vorn → hinten)
const TEMPO: Array[float] = [0.6, 0.9, 1.2, 1.4]   # Felder/s seitlich
const AUF_SEK := 0.25                   # Hochklappen
const FALL_SEK := 0.3                   # Umklappen
const STEHT_SEK := 2.6                  # Challenge Normal: so lange steht eine Figur, dann klappt sie ungetroffen weg
const GLEICHZEITIG := 3                 # Challenge Normal: so viele Figuren stehen höchstens zugleich
## Je Stufe: Tempo-Faktor, Standzeit, gleichzeitig, Anteile Schildträger / Flinke / Geiseln, Richtungswechsel je s
## Anteile Sprenger / Battlesphären, Ducken je s.
const STUFEN := {
	"leicht": {"tempo": 0.6, "steht": 3.4, "zugleich": 2, "schild": 0.25, "flink": 0.0, "geisel": 0.0, "zickzack": 0.0,
		"sprenger": 0.15, "sphaere": 0.0, "ducken": 0.0},
	"normal": {"tempo": 1.0, "steht": STEHT_SEK, "zugleich": GLEICHZEITIG, "schild": 0.2, "flink": 0.15, "geisel": 0.0, "zickzack": 0.0,
		"sprenger": 0.15, "sphaere": 0.1, "ducken": 0.25},
	"schwer": {"tempo": 1.8, "steht": 1.7, "zugleich": 4, "schild": 0.15, "flink": 0.25, "geisel": 0.2, "zickzack": 0.7,
		"sprenger": 0.1, "sphaere": 0.15, "ducken": 0.5},
}
const SPRENGER_BONUS := 1               # Sprenger: robuster, so viel mehr
const SPHAERE_BONUS := 3                # Battlesphäre: klein, so viel mehr
const DUCK_SEK := 0.7                   # so lange bleibt eine Figur hinter der Barriere
const SERIE_JE := 3                     # so viele Treffer in Folge je Stufe des Multiplikators
const SERIE_MAX := 4
const FLINK_TEMPO := 2.5                # Flinke fahren so viel schneller …
const FLINK_BONUS := 2                  # … und bringen so viel mehr
const GEISEL_STRAFE := 5                # Geisel getroffen: so viele Punkte weg
const BILDER := {"hund": "res://assets/neu/ego/schiessstand/ziel_hund.png",
	"schild": "res://assets/neu/ego/schiessstand/ziel_schild.png",
	"flink": "res://assets/neu/ego/schiessstand/ziel_flink.png",
	"geisel": "res://assets/neu/ego/schiessstand/ziel_geisel.png",
	"sprenger": "res://assets/neu/ego/schiessstand/ziel_sprenger.png",
	"sphaere": "res://assets/neu/ego/schiessstand/ziel_sphaere.png"}
const GEGNER_TYP := {"hund": "hund", "schild": "schild", "flink": "hund", "geisel": "hund", "sprenger": "schild", "sphaere": "hund"}
const GROESSE := {"schild": 1.25, "flink": 0.85, "sprenger": 1.1, "sphaere": 0.7}
const PIXEL := 0.0125                   # Felder je Bildpunkt (Figur 96 px ≈ 1,2 Felder)
const FUSS_PX := 44.0                   # Fuß des Ständers unter der Bildmitte
const MITTE_PX := {"hund": 60.0, "schild": 40.0, "flink": 47.0, "geisel": 52.0, "sprenger": 55.0, "sphaere": 54.0}   # Trefferpunkt über dem Fuß
const RADIUS_PX := {"hund": 15.0, "schild": 20.0, "flink": 12.0, "geisel": 15.0, "sprenger": 18.0, "sphaere": 22.0}
const BARRIERE := 0.32                  # Höhe der halbhohen Barriere vor jeder Bahn
const HOLO_HOEHE := 3.2                 # Holo-Deck: Höhe der Gitterwände und -decke
const BRUECKE := 2.5                    # Lichtbrücke über den Bahnen: Höhe des Trägers
const PANEEL := "res://assets/neu/ego/hangar/wand_paneel.png"
const WARN := Color("f0c040")
const KISTE := Color("6f8491")
const LICHT := Color("70d0da")
const METALL := Color("4e6571")
const METALL_DUNKEL := Color("333e48")

var tut: BrakkTutorial
var spiel: Node
var bahnen: Array = []                  # {mitte: Vector2 (Felder), quer: Vector2, halb: float, nr: int}
var richtung := Vector2.LEFT            # vom Standplatz zu den Bahnen
var stand := Vector2i.ZERO              # Standplatz des Schützen hinter der Theke
var stufe := "normal"                   # Schwierigkeit der laufenden Challenge
var ziele: Array = []                   # {g, bahn, s, v, typ, pivot, sprite, phase, t, leben, blitz, gross}
var _schilder: Array = []               # aufsteigende Punkte: [Label3D, Rest]
var _wurzel: Node3D
var _rest := 0.0
var _satz := 0                          # Figuren der freien Aufstellung (für „Alle getroffen“)
var _satz_zeit := 0.0
var serie := 0                          # Treffer in Folge (Challenge)


func _init(t: BrakkTutorial) -> void:
	tut = t
	spiel = t.spiel


## Bahnen vor dem Standplatz `b` suchen (Richtung, in der die meisten und breitesten Bahnen frei sind; Blickrichtung
## bevorzugt; `fest`: nur in Blickrichtung, die Übungshalle hat den Platz geplant). Gibt die Bahnmitten als Felder
## zurück (leer: kein Platz).
func einrichten(b: Vector2i, blick: Vector2, fest := false) -> Array[Vector2i]:
	var beste: Array = []
	var bester := -1.0
	stand = b
	for d: Vector2 in ([blick] if fest else [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]):
		var liste := _bahnen_fuer(b, d)
		var wert := 0.0
		for l: Dictionary in liste:
			wert += 1.0 + float(l["halb"])
		wert += 0.5 * blick.dot(d)
		if not liste.is_empty() and wert > bester:
			bester = wert
			beste = liste
			richtung = d
	bahnen = beste
	var aus: Array[Vector2i] = []
	for l: Dictionary in bahnen:
		aus.append(Vector2i((l["mitte"] as Vector2).floor()))
	if not bahnen.is_empty():
		_bauen(b)
	return aus


func _bahnen_fuer(b: Vector2i, d: Vector2) -> Array:
	var quer := Vector2(-d.y, d.x)
	var start := Vector2(b) + Vector2(0.5, 0.5)
	var liste: Array = []
	for i in BAHN_ABSTAND.size():
		var m := start + d * BAHN_ABSTAND[i]
		var halb := -1
		for h in range(BAHN_HALB, -1, -1):
			var frei := true
			for k in range(-h, h + 1):
				var z := Vector2i((m + quer * float(k)).floor())
				frei = frei and tut._ziel_platz(z) and tut._sicht_frei(b, z)
			if frei:
				halb = h
				break
		if halb >= 0:
			liste.append({"mitte": m, "quer": quer, "halb": float(halb), "nr": i})
	return liste


## Kein Platz für Bahnen: feste Figuren auf einzelnen Feldern (wie die alte Aufstellung), ohne Theke und Raster.
func statisch(plaetze: Array[Vector2i], blick: Vector2) -> void:
	richtung = blick
	bahnen.clear()
	for z: Vector2i in plaetze:
		bahnen.append({"mitte": Vector2(z) + Vector2(0.5, 0.5), "quer": Vector2.UP, "halb": 0.0, "nr": 0})
	if spiel.hd != null and _wurzel == null:
		_wurzel = Node3D.new()
		(spiel.hd as Node).add_child(_wurzel)


# ------------------------------------------------------------------ Aufbau (Theke, Bahnen, Kugelfang)

func _bauen(b: Vector2i) -> void:
	if spiel.hd == null:
		return
	_wurzel = Node3D.new()
	_wurzel.name = "Schiessstand"   # sprache: fest (Knotenname)
	(spiel.hd as Node).add_child(_wurzel)
	var start := Vector2(b) + Vector2(0.5, 0.5)
	var quer := Vector2(-richtung.y, richtung.x)
	var breite := 2.0 * float(BAHN_HALB) + 1.0
	# Theke: Metallblock mit Leuchtkante, quer vor dem Startfeld
	var t := start + richtung * THEKE
	var paneel: Texture2D = load(PANEEL) if ResourceLoader.exists(PANEEL) else null
	_kasten(_quer_groesse(breite, 0.55, 0.3), Vector3(t.x, 0.275, t.y), METALL_DUNKEL, paneel)
	_kasten(_quer_groesse(breite + 0.1, 0.06, 0.36), Vector3(t.x, 0.58, t.y), METALL)
	var kante := t + richtung * 0.19
	_kasten(_quer_groesse(breite, 0.03, 0.02), Vector3(kante.x, 0.5, kante.y), LICHT)
	# Schusslinie am Boden vor der Theke (gelb-schwarz), Holo-Anzeigen an beiden Enden, Kisten daneben
	var linie := t - richtung * 0.32
	for k in range(-int(breite * 2.0), int(breite * 2.0) + 1):
		var p := linie + quer * (float(k) * 0.25)
		_kasten(_quer_groesse(0.25, 0.012, 0.08), Vector3(p.x, 0.008, p.y), WARN if k % 2 == 0 else Color("0b0a10"))
	for sd: float in [-1.0, 1.0]:
		var e := t + quer * sd * (breite / 2.0 - 0.3)
		_kasten(_quer_groesse(0.06, 0.22, 0.04), Vector3(e.x, 0.72, e.y), METALL_DUNKEL)
		_kasten(_quer_groesse(0.4, 0.22, 0.02), Vector3(e.x, 0.88, e.y) + Vector3(richtung.x, 0, richtung.y) * 0.02, Color(LICHT, 0.45), null, true)
		var kiste := t + quer * sd * (breite / 2.0 + 0.55)
		_kasten(Vector3(0.6, 0.45, 0.6), Vector3(kiste.x, 0.225, kiste.y), KISTE, paneel)
		_kasten(Vector3(0.45, 0.3, 0.45), Vector3(kiste.x, 0.6, kiste.y), KISTE.darkened(0.15))
		_kasten(Vector3(0.47, 0.04, 0.47), Vector3(kiste.x, 0.62, kiste.y), WARN)
	# Bahnen: Holo-Raster am Boden, Nummer = Punkte
	var mat := ShaderMaterial.new()
	mat.shader = _raster_shader()
	for l: Dictionary in bahnen:
		var m: Vector2 = l["mitte"]
		var mi := MeshInstance3D.new()
		var q := PlaneMesh.new()
		var lang := 2.0 * float(l["halb"]) + 1.0
		q.size = Vector2(0.9, lang) if richtung.x != 0.0 else Vector2(lang, 0.9)
		mi.mesh = q
		mi.material_override = mat
		mi.position = Vector3(m.x, 0.012, m.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wurzel.add_child(mi)
		# Schiene, auf der die Figuren fahren, und die halbhohe Barriere davor (mit Leuchtkante und Warnfeldern)
		_kasten(_quer_groesse(lang, 0.04, 0.12), Vector3(m.x, 0.02, m.y), METALL_DUNKEL)
		_kasten(_quer_groesse(lang, 0.012, 0.03), Vector3(m.x, 0.045, m.y), LICHT.darkened(0.3))
		var bar := m - richtung * 0.45
		_kasten(_quer_groesse(lang + 0.4, BARRIERE, 0.14), Vector3(bar.x, BARRIERE / 2.0, bar.y), METALL)
		_kasten(_quer_groesse(lang + 0.44, 0.03, 0.17), Vector3(bar.x, BARRIERE + 0.015, bar.y), METALL_DUNKEL)
		var vorn := bar - richtung * 0.075
		_kasten(_quer_groesse(lang + 0.4, 0.02, 0.01), Vector3(vorn.x, BARRIERE - 0.04, vorn.y), LICHT)
		for k in range(-int(l["halb"]), int(l["halb"]) + 1):
			var w := vorn + quer * float(k)
			_kasten(_quer_groesse(0.3, 0.08, 0.012), Vector3(w.x, 0.1, w.y), Color("f0c040"))
		var ende := m - quer * (float(l["halb"]) + 0.75)
		var nr := Label3D.new()
		nr.text = "+%d" % PUNKTE[int(l["nr"])]
		nr.font = BrakkHangar.Stil.schrift()
		nr.font_size = 40
		nr.pixel_size = 0.008
		nr.modulate = LICHT
		nr.outline_size = 6
		nr.outline_modulate = Color.BLACK
		nr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		nr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		nr.position = Vector3(ende.x, 0.35, ende.y)
		_wurzel.add_child(nr)
	# Kugelfang hinter der letzten Bahn
	var letzte: Dictionary = bahnen[bahnen.size() - 1]
	var f: Vector2 = (letzte["mitte"] as Vector2) + richtung * 1.2
	_kasten(_quer_groesse(breite + 1.0, 1.8, 0.2), Vector3(f.x, 0.9, f.y), METALL_DUNKEL, paneel)
	_kasten(_quer_groesse(breite + 1.0, 0.05, 0.24), Vector3(f.x, 1.78, f.y), LICHT)
	for k in range(-2, 3):   # senkrechte Leuchtstreifen auf dem Kugelfang, oben ein Warnband
		var p := f - richtung * 0.11 + quer * (float(k) * (breite + 1.0) / 5.0)
		_kasten(_quer_groesse(0.05, 1.4, 0.02), Vector3(p.x, 0.95, p.y), LICHT.darkened(0.2))
	var w := f - richtung * 0.11
	for k in range(-int(breite * 2.0) - 2, int(breite * 2.0) + 3):
		var p := w + quer * (float(k) * 0.25)
		_kasten(_quer_groesse(0.25, 0.1, 0.02), Vector3(p.x, 1.66, p.y), WARN if k % 2 == 0 else Color("0b0a10"))
	# Lichtbrücke über der Bahnmitte: zwei Stützen, Träger, über jeder Bahn ein Strahler
	var mitte_bahn := (start + richtung * THEKE + f) / 2.0
	var br := breite + 1.6
	for sd: float in [-1.0, 1.0]:
		var p := mitte_bahn + quer * sd * br / 2.0
		_kasten(Vector3(0.14, BRUECKE, 0.14), Vector3(p.x, BRUECKE / 2.0, p.y), METALL_DUNKEL)
	_kasten(_quer_groesse(br + 0.14, 0.16, 0.2), Vector3(mitte_bahn.x, BRUECKE, mitte_bahn.y), METALL)
	_kasten(_quer_groesse(br, 0.03, 0.22), Vector3(mitte_bahn.x, BRUECKE - 0.09, mitte_bahn.y), LICHT)
	for l: Dictionary in bahnen:
		var m: Vector2 = l["mitte"]
		var a := mitte_bahn + quer * quer.dot(m - mitte_bahn)
		_kasten(Vector3(0.2, 0.12, 0.2), Vector3(a.x, BRUECKE - 0.14, a.y), METALL_DUNKEL)
		_kasten(Vector3(0.14, 0.02, 0.14), Vector3(a.x, BRUECKE - 0.21, a.y), Color("e5e8e7"))
	_holodeck(t, f, quer, breite + 1.0)


## Holo-Trainingsdeck: Cyan-Gitter als Seitenwände und Decke über den Bahnen (von der Theke bis zum Kugelfang),
## additiv und durchscheinend – der Raum bleibt sichtbar, nur die Bahnen sind eingerahmt; dicht an der Kamera blendet
## das Gitter aus (sonst laufen Linien quer durchs Bild, wenn Brakk an der Theke steht).
func _holodeck(vorn: Vector2, hinten: Vector2, quer: Vector2, breite: float) -> void:
	var lang := vorn.distance_to(hinten)
	var mat := _holo_mat(Vector2(lang, HOLO_HOEHE))
	var mitte := (vorn + hinten) / 2.0
	var dreh := atan2(richtung.x, richtung.y)
	for s: float in [-1.0, 1.0]:
		var p := mitte + quer * s * breite / 2.0
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(lang, HOLO_HOEHE)
		mi.mesh = q
		mi.material_override = mat
		mi.position = Vector3(p.x, HOLO_HOEHE / 2.0, p.y)
		mi.rotation = Vector3(0, dreh + PI / 2.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wurzel.add_child(mi)
	var d := MeshInstance3D.new()
	var dq := PlaneMesh.new()
	dq.size = Vector2(breite, lang) if richtung.x == 0.0 else Vector2(lang, breite)
	d.mesh = dq
	d.material_override = _holo_mat(dq.size)
	d.position = Vector3(mitte.x, HOLO_HOEHE, mitte.y)
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wurzel.add_child(d)


## Gitter mit Linien alle halbe Felder (Größe der Fläche in Feldern), Rand heller.
static func _holo_mat(groesse: Vector2) -> ShaderMaterial:
	var s := ShaderHalter.shader("""shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec2 groesse;
varying vec3 welt;
void vertex() { welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 f = abs(fract(UV * groesse * 2.0) - 0.5);
	float linie = step(0.45, max(f.x, f.y));
	vec2 r = min(UV, 1.0 - UV) * groesse;
	float rand = step(min(r.x, r.y), 0.04);
	float puls = 0.8 + 0.2 * sin(TIME * 2.0 + UV.x * 8.0);
	ALBEDO = vec3(0.3, 0.85, 0.9);
	float nah = smoothstep(0.8, 2.6, distance(welt, CAMERA_POSITION_WORLD));   // dicht vor dem Kopf ausblenden
	ALPHA = (0.015 + 0.3 * linie + 0.6 * rand) * puls * nah;
}
""")
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("groesse", groesse)
	return m


## Größe eines Kastens, der quer zur Schussrichtung liegt.
func _quer_groesse(breite: float, hoehe: float, tiefe: float) -> Vector3:
	return Vector3(tiefe, hoehe, breite) if richtung.x != 0.0 else Vector3(breite, hoehe, tiefe)


## Kasten, unbeleuchtet; mit `tex` als Plattenmuster (ein Bild je Feld, triplanar), `glas`: durchscheinend.
func _kasten(groesse: Vector3, pos: Vector3, farbe: Color, tex: Texture2D = null, glas := false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = groesse
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = farbe.lightened(0.6) if tex != null else farbe
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
	if glas:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wurzel.add_child(mi)


static func _raster_shader() -> Shader:
	var s := ShaderHalter.shader("""shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void fragment() {
	vec2 f = abs(fract(UV * vec2(8.0, 4.0)) - 0.5);
	float linie = step(0.44, max(f.x, f.y));
	vec2 r = min(UV, 1.0 - UV);
	float rand = step(min(r.x, r.y), 0.03);
	float puls = 0.75 + 0.25 * sin(TIME * 3.0 + UV.x * 6.0);
	ALBEDO = vec3(0.44, 0.82, 0.85);
	ALPHA = (0.1 + 0.6 * linie + 1.0 * rand) * puls;
}
""")
	return s


# ------------------------------------------------------------------ Figuren

func _stelle(bahn: int, typ: String, s: float, tempo: float = 1.0) -> void:
	var l: Dictionary = bahnen[bahn]
	var p: Vector2 = (l["mitte"] as Vector2) + (l["quer"] as Vector2) * s
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, str(GEGNER_TYP[typ]), 1.0, Vector2i(p.floor()), 0)
	spiel.gegner.append(g)
	g.visible = false   # nur Trefferziel – zu sehen ist die Figur
	var gross := float(GROESSE.get(typ, 1.0))
	g.set_meta("treffer_hoehe", float(MITTE_PX[typ]) * PIXEL * gross)
	g.set_meta("treffer_radius", float(RADIUS_PX[typ]) * PIXEL * gross)
	var v := TEMPO[int(l["nr"])] * tempo * (1.0 if randf() < 0.5 else -1.0) if float(l["halb"]) > 0.0 else 0.0
	if typ == "flink":
		v *= FLINK_TEMPO
	if typ == "sprenger":   # robuster: braucht mehr als einen schwachen Treffer
		g.leben *= 1.8
		g.max_leben = g.leben
	var z := {"g": g, "bahn": bahn, "s": s, "v": v, "typ": typ, "phase": "auf", "t": 0.0, "leben": g.leben, "blitz": 0.0,
		"gross": gross, "pivot": null, "sprite": null, "duck": 0.0}
	if _wurzel != null:
		var pv := Node3D.new()
		var sp := Sprite3D.new()
		sp.texture = load(str(BILDER[typ]))
		sp.pixel_size = PIXEL * gross
		sp.position = Vector3(0, FUSS_PX * PIXEL * gross, 0)
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = false
		sp.double_sided = true
		pv.add_child(sp)
		if typ == "geisel":
			_verbuendet(pv, gross)
		_wurzel.add_child(pv)
		z["pivot"] = pv
		z["sprite"] = sp
	ziele.append(z)
	_setzen(z)


## Geisel = Verbündeter: violett-cyanes „Nicht schießen“-Zeichen (durchgestrichenes Fadenkreuz) und Schrift über dem
## Kopf, ein Leuchtring am Fuß. Ein Treffer kostet weiterhin Punkte.
func _verbuendet(pv: Node3D, gross: float) -> void:
	var zeichen := Sprite3D.new()
	zeichen.texture = _zeichen_bild()
	zeichen.pixel_size = 0.022
	zeichen.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	zeichen.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	zeichen.shaded = false
	zeichen.position = Vector3(0, 1.55 * gross, 0)
	pv.add_child(zeichen)
	var l := Label3D.new()
	l.text = tut.tr("NICHT SCHIESSEN")
	l.font = BrakkHangar.Stil.schrift()
	l.font_size = 22
	l.pixel_size = 0.006
	l.modulate = LICHT
	l.outline_size = 6
	l.outline_modulate = Color("5a2a8a")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.position = Vector3(0, 1.95 * gross, 0)
	pv.add_child(l)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.32 * gross
	t.outer_radius = 0.4 * gross
	t.rings = 16
	ring.mesh = t
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("9a5ad8")
	ring.material_override = m
	ring.position = Vector3(0, 0.03, 0)
	ring.scale = Vector3(1, 0.15, 1)
	pv.add_child(ring)


static var _zeichen: ImageTexture = null

## 24×24: violette Scheibe, cyaner Ring, Fadenkreuz, cyan durchgestrichen.
static func _zeichen_bild() -> ImageTexture:
	if _zeichen != null:
		return _zeichen
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(11.5, 11.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c)
			if d <= 11.5:
				img.set_pixel(x, y, Color("5a2a8a") if d < 9.5 else LICHT)
			if d < 9.5 and (x == 11 or x == 12 or y == 11 or y == 12) and d > 2.5:
				img.set_pixel(x, y, Color("d8b8ff"))
			if d < 10.0 and absi(x - (n - 1 - y)) <= 1:
				img.set_pixel(x, y, LICHT)
	_zeichen = ImageTexture.create_from_image(img)
	return _zeichen


func _setzen(z: Dictionary) -> void:
	var l: Dictionary = bahnen[int(z["bahn"])]
	var p: Vector2 = (l["mitte"] as Vector2) + (l["quer"] as Vector2) * float(z["s"])
	var g: Variant = z["g"]
	if is_instance_valid(g):
		(g as Gegner).position = Vector2(p.x * Werte.ZELLE, p.y * Werte.ZELLE + Werte.KARTE_OBEN)
	if z["pivot"] == null:
		return
	var k := 0.0   # 0 = steht, 1 = liegt
	match str(z["phase"]):
		"auf":
			k = 1.0 - clampf(float(z["t"]) / AUF_SEK, 0.0, 1.0)
		"faellt":
			k = clampf(float(z["t"]) / FALL_SEK, 0.0, 1.0)
		_:
			if float(z["duck"]) > 0.0:   # duckt: kippt hinter die Barriere und wieder hoch
				var d := float(z["duck"]) / DUCK_SEK
				k = 0.8 * clampf(minf(d, 1.0 - d) * 5.0, 0.0, 1.0)
	var pv: Node3D = z["pivot"]
	pv.position = Vector3(p.x, 0.0, p.y)
	pv.rotation = Vector3(-k * k * PI * 0.49, atan2(-richtung.x, -richtung.y), 0.0)   # Gelenk am Fuß, kippt nach hinten
	var sp: Sprite3D = z["sprite"]
	sp.modulate = Color(2.2, 2.2, 2.2) if float(z["blitz"]) > 0.0 else Color.WHITE
	if str(z["phase"]) == "auf":   # Holo-Aufbau: kommt cyan leuchtend hoch
		sp.modulate = Color(1.0, 1.0, 1.0).lerp(Color(0.6, 1.7, 1.9), 1.0 - clampf(float(z["t"]) / AUF_SEK, 0.0, 1.0))
	if str(z["phase"]) == "faellt":
		sp.modulate.a = 1.0 - clampf((float(z["t"]) - FALL_SEK) / 0.4, 0.0, 1.0)


func _lebt(z: Dictionary) -> bool:
	return is_instance_valid(z["g"]) and spiel.gegner.has(z["g"])


## Je Bild: Figuren bewegen, Treffer erkennen, neue aufstellen. Gibt die Punkte zurück, die in diesem Bild fielen
## (nur in der Challenge).
func weiter(echt: float, challenge: bool) -> int:
	var punkte := 0
	_satz_zeit += echt
	for z: Dictionary in ziele.duplicate():
		z["t"] = float(z["t"]) + echt
		if str(z["phase"]) == "auf" and float(z["t"]) >= AUF_SEK:
			z["phase"] = "steht"
			z["t"] = 0.0
		var lebt := _lebt(z)
		if str(z["phase"]) != "faellt":
			var halb := float((bahnen[int(z["bahn"])] as Dictionary)["halb"])
			z["s"] = float(z["s"]) + float(z["v"]) * echt
			if absf(float(z["s"])) > halb:
				z["s"] = clampf(float(z["s"]), -halb, halb)
				z["v"] = -float(z["v"])
			if challenge and randf() < float(STUFEN[stufe]["zickzack"]) * echt:
				z["v"] = -float(z["v"])   # Zickzack: unerwartet umdrehen
			_ducken(z, echt, challenge)
			if not lebt:   # getroffen
				var wert := wert_von(z)
				if challenge:
					wert = _serie_wert(wert)
					punkte += wert
				_punkte_zeigen(z, wert)
				_umklappen(z)
				Ton.spiele(spiel, "stand-treffer", -4.0, 0.0, "ui-klick")
				if wert < 0:
					spiel.melde(tut.tr("Geisel getroffen! −%d") % GEISEL_STRAFE, 1.5)
					Ton.spiele(spiel, "ui-gesperrt", 0.0, 0.0, "ui-klick")
				_meldung_frei(challenge)
			elif challenge and str(z["phase"]) == "steht" and float(z["t"]) > float(STUFEN[stufe]["steht"]):
				spiel.gegner_entfernt(z["g"] as Gegner)   # nicht getroffen: klappt weg, ohne Punkte
				_umklappen(z)
				if str(z["typ"]) != "geisel":
					serie = 0   # entkommen: Serie vorbei
			elif lebt:
				var g: Gegner = z["g"]
				if g.leben < float(z["leben"]):
					z["blitz"] = 0.12
				z["leben"] = g.leben
		z["blitz"] = maxf(0.0, float(z["blitz"]) - echt)
		_setzen(z)
		if str(z["phase"]) == "faellt" and float(z["t"]) > FALL_SEK + 0.4:
			if z["pivot"] != null:
				(z["pivot"] as Node).queue_free()
			ziele.erase(z)
	_schilder_weiter(echt)
	_aufstellen(echt, challenge)
	return punkte


## Punkte einer gefallenen Figur: Bahn (tiefer = mehr), Schildträger doppelt, Flinke, Sprenger und Battlesphären
## (klein) mit Bonus, Geisel kostet.
func wert_von(z: Dictionary) -> int:
	var basis := PUNKTE[int((bahnen[int(z["bahn"])] as Dictionary)["nr"])]
	match str(z["typ"]):
		"schild":
			return basis * 2
		"flink":
			return basis + FLINK_BONUS
		"sprenger":
			return basis + SPRENGER_BONUS
		"sphaere":
			return basis + SPHAERE_BONUS
		"geisel":
			return -GEISEL_STRAFE
	return basis


## Multiplikator der laufenden Serie (×1 … ×SERIE_MAX).
func faktor() -> int:
	return mini(SERIE_MAX, 1 + serie / SERIE_JE)


## Wert mit Serie: positive Treffer zählen mal Multiplikator und verlängern die Serie, eine Geisel setzt sie zurück.
func _serie_wert(wert: int) -> int:
	if wert < 0:
		serie = 0
		return wert
	var vorher := faktor()
	var aus := wert * vorher
	serie += 1
	if faktor() > vorher:
		Ton.spiele(spiel, "stand-serie", -2.0, 0.0, "ui-klick-neu")
		spiel.melde(tut.tr("Serie ×%d!") % faktor(), 1.2)
	return aus


## Ducken (Challenge): Figur kippt kurz hinter die Barriere; so lange liegt ihr Trefferpunkt unter dem Boden.
func _ducken(z: Dictionary, echt: float, challenge: bool) -> void:
	if float(z["duck"]) > 0.0:
		z["duck"] = float(z["duck"]) + echt
		if float(z["duck"]) >= DUCK_SEK:
			z["duck"] = 0.0
	elif challenge and str(z["phase"]) == "steht" and str(z["typ"]) != "geisel" \
			and randf() < float(STUFEN[stufe]["ducken"]) * echt:
		z["duck"] = 0.001
	var g: Variant = z["g"]
	if is_instance_valid(g):
		var unten := float(z["duck"]) > DUCK_SEK * 0.2 and float(z["duck"]) < DUCK_SEK * 0.8
		(g as Gegner).set_meta("treffer_hoehe", -3.0 if unten else float(MITTE_PX[str(z["typ"])]) * PIXEL * float(z["gross"]))


func _umklappen(z: Dictionary) -> void:
	z["phase"] = "faellt"
	z["t"] = 0.0


func _aufstellen(echt: float, challenge: bool) -> void:
	var stehen := uebrig()
	_rest -= echt
	if challenge:
		var st: Dictionary = STUFEN[stufe]
		if stehen < int(st["zugleich"]) and _rest <= 0.0:
			var b := randi() % bahnen.size()
			var halb := float((bahnen[b] as Dictionary)["halb"])
			var w := randf()
			var typ := "hund"
			for e: Array in [["geisel", true], ["flink", halb > 0.0], ["sprenger", true], ["sphaere", true], ["schild", true]]:
				var a := float(st[e[0]])
				if w < a and e[1]:
					typ = e[0]
					break
				w -= a
			_stelle(b, typ, randf_range(-halb, halb), float(st["tempo"]))
			Ton.spiele(spiel, "stand-ziel-hoch", -10.0, 0.0, "")
			_rest = randf_range(0.35, 0.8) / sqrt(float(st["tempo"]))
		return
	if stehen > 0:
		_rest = BrakkTutorial.STAND_NEU
		return
	if _rest > 0.0:
		return
	var n := 0
	var frei: Array[String] = ["hund", "sprenger", "sphaere", "schild"]
	for b in bahnen.size():
		_stelle(b, frei[mini(b, frei.size() - 1)] if bahnen.size() > 1 else "hund", 0.0)
		n += 1
	var halb0 := float((bahnen[0] as Dictionary)["halb"])
	while n < 3 and halb0 >= 1.0:   # wenige Bahnen: vorn eine zweite Figur
		_stelle(0, "hund", -halb0 if n % 2 == 1 else halb0)
		n += 1
	_satz = n
	_satz_zeit = 0.0
	_rest = BrakkTutorial.STAND_NEU


func _meldung_frei(challenge: bool) -> void:
	if challenge or _satz <= 1:
		return
	var getroffen := _satz - uebrig()
	if getroffen == _satz:
		spiel.melde(tut.tr("Alle %d getroffen in %.1f s.") % [_satz, _satz_zeit], 2.5)
	elif getroffen > 0:
		spiel.melde(tut.tr("Treffer! %d / %d") % [getroffen, _satz], 1.5)


func _punkte_zeigen(z: Dictionary, wert: int) -> void:
	if _wurzel == null or z["pivot"] == null:
		return
	var l := Label3D.new()
	l.text = "%+d" % wert
	l.font = BrakkHangar.Stil.schrift()
	l.font_size = 44
	l.pixel_size = 0.009
	l.modulate = Color("f0c040") if wert > 0 else Color("c8322e")
	l.outline_size = 8
	l.outline_modulate = Color.BLACK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.position = (z["pivot"] as Node3D).position + Vector3(0, 1.4 * float(z["gross"]), 0)
	_wurzel.add_child(l)
	_schilder.append([l, 0.9])


func _schilder_weiter(echt: float) -> void:
	for e: Array in _schilder.duplicate():
		var l: Label3D = e[0]
		e[1] = float(e[1]) - echt
		l.position.y += echt * 0.8
		l.modulate.a = clampf(float(e[1]) / 0.4, 0.0, 1.0)
		if float(e[1]) <= 0.0:
			l.queue_free()
			_schilder.erase(e)


func uebrig() -> int:
	var n := 0
	for z: Dictionary in ziele:
		if str(z["phase"]) != "faellt" and _lebt(z):
			n += 1
	return n


## Alle Figuren weg (Welle beginnt, Challenge startet, Tutorial endet) – ohne Punkte.
func weg(sofort_neu: bool = false) -> void:
	for z: Dictionary in ziele:
		if _lebt(z):
			spiel.gegner_entfernt(z["g"] as Gegner)
		if str(z["phase"]) != "faellt":
			_umklappen(z)
	_rest = 0.0 if sofort_neu else BrakkTutorial.STAND_NEU
	serie = 0


func aufraeumen() -> void:
	weg()
	if is_instance_valid(_wurzel):
		_wurzel.queue_free()
	ziele.clear()
	_schilder.clear()
