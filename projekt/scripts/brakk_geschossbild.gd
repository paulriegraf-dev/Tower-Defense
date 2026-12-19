class_name BrakkGeschossbild
extends RefCounted
## Bilder der Geschosse, die auf Brakk zufliegen – „man sieht es kommen“. Teil von
## brakk_geschosse.gd (`bg.bild`), nur Ego-Sicht/HD-2D. Logik, Treffer und Zeiten bleiben in brakk_geschosse.gd.
## - Kopf: Pixel-Billboard (Kontur, Saum, Hülle, heller Kern, Farben aus palette.png) und vier kleiner werdende
##   Glutpunkte als kurzer Schweif; nie kleiner als KOPF_MIN_PX Bildpunkte. Farbe nach Besitzer (SCHEMA).
## - Aufblitzen: kräftiger Pixel-Stern (weißer Kern, breite Arme in Besitzerfarbe, schwarze Kontur), 0,25 s – vorher
##   eine kaum sichtbare Kugel. (Der G4b-Stern `muendung` ist für Brakks eigene Waffe aus der Nähe gezeichnet, mit
##   1-px-Strahlen – auf 7–10 Felder Entfernung verschwindet er.)
## - Einschlag an Wand (`funken`) und Boden (`einschlag`) aus den G4b-Sheets, getönt.
## - Leuchtspur (Minigun): heller Kopf läuft die Spur entlang.
## Obergrenzen je Art (KOEPFE_MAX …); darüber und ohne Sheet zeichnet brakk_geschosse.gd wie vorher (Rückfall).
## Boss-Präsenz 7 (7.12., Paul): eigene, größere Köpfe der Bosse (13×13 statt 9×9, eigene Silhouette, BOSS_KOPF): Scharfschütze
## ein länglicher Bolzen in Flugrichtung (Quad längs der Bahn statt Billboard), Technogunner eine gelb-weiße Leuchtspur-Kugel
## (Minigun und Salven), Plasmawerfer eine Plasma-Kugel mit pulsierendem Rand. Boss-Arten × 1,3 groß, Schweif BOSS_SCHWEIF Punkte.

const KOEPFE_MAX := 96
const BOSS_SCHWEIF := 6              # Glutpunkte hinter einem Boss-Kopf
const BOSS_KOPF := {"hf_bolzen": "bolzen", "hf_leucht": "leucht", "hf_plasma": "plasmakugel", "hf_salve": "rund"}   # Art -> Form 13×13
const PULS_HZ := 3.0                 # Plasma-Kugel: so oft je Sekunde pulst der Rand
const PULS := 0.14                   # … um so viel der Größe
static var alt_zum_vergleich := false   # nur für die Bildraten-Messung (Bericht): alte Köpfe 9×9, Schweif 4, höchstens 48
const BLITZE_MAX := 12
const EINSCHLAEGE_MAX := 16
const SPUREN_MAX := 12
const HUELSEN_MAX := 24        # Boss-Präsenz 5: fallende Hülsen der Minigun
const VORRAT_TEILE := 24       # so viele ausgediente Blitze/Einschläge/Spuren/Hülsen je Art warten versteckt auf den nächsten Einsatz
const HUELSE_SEK := 1.6        # so lange fliegt und liegt eine Hülse
const KOPF_MIN_PX := 12.0            # ein Kopf ist auf dem Bildschirm (1080 Zeilen) mindestens so groß
const NAH_MAX_PX := 150.0            # … und dicht vor der Kamera höchstens so groß (auch Trefferblitze)
const BLITZ_MIN_PX := 44.0
const BLITZ_SEK := 0.25
const SCHWEIF := 4                   # Glutpunkte hinter dem Kopf
const SCHWEIF_ABSTAND := 0.11        # Felder zwischen zwei Glutpunkten
const SHEET_PIXEL := 0.0125          # wie BrakkFx

## Farben je Art von außen nach innen: Kontur, Saum, Hülle, Kern (palette.png, STIL.md).
## Technoclan Lila mit rotem Saum (Paul 2.12.: kein Cyan – das sind Brakks eigene Schüsse), Myriaden Kupfer,
## Boss-Salven rot (Gefahr).
const SCHEMA := {
	"technoclan": [Color("000000"), Color("c8322e"), Color("b08fb0"), Color("ffffff")],
	"myriaden": [Color("0c0103"), Color("a17045"), Color("e8945a"), Color("eed7d1")],
	"gefahr": [Color("000000"), Color("c8322e"), Color("d0503a"), Color("ffffff")],
	"plasma": [Color("000000"), Color("c8322e"), Color("b08fb0"), Color("eed7d1")],
	"spur": [Color("000000"), Color("c87743"), Color("d2a866"), Color("ffffff")],
	"bolzen": [Color("000000"), Color("c8322e"), Color("d0503a"), Color("ffffff")],
}
## auch der Plasmaball der normalen Plasmawerfer, die Würfe (Mörser, Wallsprenger, Brandwurf; laufen über
## "plasma") und die schwere Kugel des Herausforderers – vorher die alte Leuchtkugel aus Code.
const ART_SCHEMA := {"laser": "technoclan", "sph": "myriaden", "hf_salve": "gefahr", "hf_doppel": "technoclan", "hf_plasma": "plasma",
	"plasma": "plasma", "hf_kugel": "gefahr", "hf_bolzen": "bolzen", "hf_leucht": "spur"}
const ART_GROESSE := {"laser": 0.15, "sph": 0.17, "hf_salve": 0.26, "hf_doppel": 0.18, "hf_plasma": 0.34, "plasma": 0.28, "hf_kugel": 0.38,
	"hf_bolzen": 0.34, "hf_leucht": 0.26}   # Felder (Boss-Präsenz 7: Boss-Arten × 1,3 – hf_salve 0,2, hf_plasma 0,26; Bolzen = Länge)

static var _tex := {}
var bg: Node                          # BrakkGeschosse
var _koepfe: Array = []               # Node3D der neuen Köpfe (zum Zählen)
var _teile: Array = []                # {"knoten", "art", "t", "dauer", …}
## Wiederverwenden statt je Schuss neu bauen (Browser: Knoten und Materialien anlegen kostet im dichten Gefecht viele ms):
## ausgediente Köpfe und Teile bleiben versteckt unter der HD-Ansicht liegen, je Art eine Liste.
var _frei_koepfe := {}                # Art -> Array[Node3D]
var _frei_teile := {}                 # "blitz"/"einschlag"/"spur"/"huelse" -> Array[Node3D]


func _init(besitzer: Node) -> void:
	bg = besitzer


func _hd() -> Node3D:
	return bg.call("_hd") as Node3D


## Schema-Name einer Geschossart ("" = keine neue Darstellung).
static func schema_von(art: String) -> String:
	return str(ART_SCHEMA.get(art, ""))


## Farbe des Besitzers (Hülle) – für Aufblitzen, Einschlag und den Landekreis-Hinweis.
static func farbe(schema: String) -> Color:
	return (SCHEMA[schema] as Array)[2] if SCHEMA.has(schema) else Color.WHITE


## Vorblitz in der Farbe des Besitzers: Technoclan rot (Gefahr), Myriaden Kupfer-Glut.
static func blitzfarbe(schema: String) -> Color:
	return Color("e8945a") if schema == "myriaden" else Color("c8322e")


static func saum(schema: String) -> Color:
	return (SCHEMA[schema] as Array)[1] if SCHEMA.has(schema) else Color.WHITE


## Pixel-Kopf 9×9: Kern, Hülle, Saum, Kontur als Ringe um die Mitte.
static func kopf_textur(schema: String) -> Texture2D:
	var k := "kopf_" + schema
	if _tex.has(k):
		return _tex[k]
	var f: Array = SCHEMA[schema]
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 9:
		for x in 9:
			var d := Vector2(x - 4, y - 4).length()
			if d <= 1.2:
				img.set_pixel(x, y, f[3])
			elif d <= 2.3:
				img.set_pixel(x, y, f[2])
			elif d <= 3.3:
				img.set_pixel(x, y, f[1])
			elif d <= 4.4:
				img.set_pixel(x, y, f[0])
	_tex[k] = ImageTexture.create_from_image(img)
	return _tex[k]


func _sprite(tex: Texture2D, groesse: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.double_sided = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.pixel_size = groesse / float(tex.get_width())
	s.render_priority = 5
	return s


## Bildschirm-Mindestgröße: Weltgröße, damit etwas in Abstand `d` mindestens `px` Bildpunkte (bei 1080 Zeilen) hat.
func _mindestens(wo: Vector3, groesse: float, px: float) -> float:
	var hd := _hd()
	if hd == null or not ("kamera" in hd):
		return groesse
	var kam: Camera3D = hd.get("kamera")
	if kam == null:
		return groesse
	var d := kam.global_position.distance_to(wo)
	return maxf(groesse, px * 2.0 * d * tan(deg_to_rad(kam.fov) * 0.5) / 1080.0)


## Gegenstück: dicht vor der Kamera nie größer als `px` – sonst füllt ein vorbeifliegender Kopf das halbe Bild.
func hoechstens(wo: Vector3, groesse: float, px: float = NAH_MAX_PX) -> float:
	var grenze := _mindestens(wo, 0.0, px)
	return minf(groesse, grenze) if grenze > 0.0 else groesse   # 0: keine Kamera


# ------------------------------------------------------------------ Kopf mit Schweif

func kann(art: String) -> bool:
	if schema_von(art) == "" or _hd() == null:
		return false
	_koepfe = _koepfe.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	return _koepfe.size() < (48 if alt_zum_vergleich else KOEPFE_MAX)


## Neuer Kopf (Kind 0) mit Schweif (Kinder 1..SCHWEIF); Markierung `neu` für brakk_geschosse.
func kopf(art: String) -> Node3D:
	var hd := _hd()
	var alt := _aus_vorrat(_frei_koepfe, art)
	if alt != null:
		alt.set_meta("groesse", float(ART_GROESSE.get(art, 0.16)))   # ein hoher Wurf hatte ihn vergrößert – sonst wächst er mit jedem Einsatz
		for i in alt.get_child_count():
			var c := alt.get_child(i) as Sprite3D
			c.visible = false   # setzen() zeigt, was schon geflogen ist
			c.modulate = Color(1, 1, 1, 1.0 if i == 0 else 0.85 - 0.15 * (i - 1))
		_koepfe.append(alt)
		return alt
	var schema := schema_von(art)
	var tex := kopf_textur(schema)
	var n := Node3D.new()
	n.set_meta("neu", true)
	n.set_meta("art", art)
	n.set_meta("groesse", float(ART_GROESSE.get(art, 0.16)))
	var schweif := SCHWEIF
	var vorn := tex
	if BOSS_KOPF.has(art) and not alt_zum_vergleich:   # Boss-Präsenz 7
		schweif = BOSS_SCHWEIF
		vorn = boss_textur(str(BOSS_KOPF[art]), schema)
		n.set_meta("form", str(BOSS_KOPF[art]))
	n.set_meta("schweif", schweif)
	var k := _sprite(vorn, 1.0)
	if n.get_meta("form", "") == "bolzen":
		k.billboard = BaseMaterial3D.BILLBOARD_DISABLED   # längs der Bahn ausgerichtet (setzen)
	n.add_child(k)
	for i in schweif:
		var s := _sprite(tex, 1.0)
		s.modulate = Color(1, 1, 1, 0.85 - 0.15 * i)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		s.render_priority = 4
		n.add_child(s)
	hd.add_child(n)
	_koepfe.append(n)
	return n


## Kopf ausgedient (Treffer, Ende, Phasenwechsel): versteckt in den Vorrat statt freigeben.
func zurueck(n: Node3D) -> void:
	_koepfe.erase(n)
	_in_vorrat(_frei_koepfe, str(n.get_meta("art", "")), n, KOEPFE_MAX)


func _aus_vorrat(vorrat: Dictionary, art: String) -> Node3D:
	var liste: Array = vorrat.get(art, [])
	var hd := _hd()
	while not liste.is_empty():
		var n: Variant = liste.pop_back()
		if is_instance_valid(n) and (n as Node).get_parent() == hd:
			(n as Node3D).visible = true
			return n as Node3D
	return null


func _in_vorrat(vorrat: Dictionary, art: String, n: Node3D, hoechstens: int) -> void:
	if not is_instance_valid(n):
		return
	var liste: Array = vorrat.get_or_add(art, [])
	if art == "" or liste.size() >= hoechstens or n.get_parent() != _hd():
		n.queue_free()
		return
	n.visible = false
	liste.append(n)


## Lage setzen: `punkte[0]` = Kopf, danach die Schweifpunkte (älteste Lage zuletzt).
func setzen(n: Node3D, punkte: Array) -> void:
	var gr := float(n.get_meta("groesse", 0.16))
	for i in n.get_child_count():
		var s := n.get_child(i) as Sprite3D
		if i >= punkte.size():
			s.visible = false
			continue
		var p: Vector3 = punkte[i]
		s.visible = true
		s.position = p
		var n_schweif := int(n.get_meta("schweif", SCHWEIF))
		var g := hoechstens(p, _mindestens(p, gr, KOPF_MIN_PX)) * (1.0 if i == 0 else (0.8 - 0.52 / float(n_schweif) * i))
		if i == 0 and n.has_meta("form"):
			var form := str(n.get_meta("form"))
			if form == "plasmakugel":
				g *= 1.0 + PULS * sin(float(Time.get_ticks_msec()) / 1000.0 * TAU * PULS_HZ)   # pulsierender Rand
			s.pixel_size = g / float(KOPF_BOSS)
			if form == "bolzen" and punkte.size() > 1:
				_laengs(s, p, p - (punkte[1] as Vector3))
			continue
		s.pixel_size = g / 9.0


## Bolzen: Quad zur Kamera gedreht, seine Längsachse (Bild-x) entlang der Flugrichtung `r` (Bildschirmprojektion).
func _laengs(s: Sprite3D, p: Vector3, r: Vector3) -> void:
	var hd := _hd()
	var kam: Camera3D = hd.get("kamera") if hd != null and "kamera" in hd else null
	if kam == null or r.length() < 0.0001:
		return
	var z := (kam.global_position - p).normalized()
	var x := (r - z * r.dot(z))
	if x.length() < 0.0001:
		x = kam.global_transform.basis.x   # fliegt genau auf die Kamera zu: quer liegen lassen
	x = x.normalized()
	s.basis = Basis(x, z.cross(x), z)


## Boss-Präsenz 7: Kopf 13×13 mit eigener Silhouette – „bolzen“ (länglich, Spitze vorn = rechts), „leucht“ (Leuchtspur-Kugel
## mit hellem Kern, nach hinten ausgezogen), „plasmakugel“ (runde Kugel, breiter heller Rand), „rund“ (große runde Kugel).
const KOPF_BOSS := 13


static func boss_textur(form: String, schema: String) -> Texture2D:
	var k := "boss_%s_%s" % [form, schema]
	if _tex.has(k):
		return _tex[k]
	var f: Array = SCHEMA[schema]
	var n := KOPF_BOSS
	var c := (n - 1) / 2.0
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if form == "bolzen":   # von Hand: Spitze rechts (Flugrichtung), heller Kern längs
		var farbe := {"K": f[0], "S": f[1], "H": f[2], "C": f[3]}
		var muster := ["...KKKKKKK...", "..KSSHHHHHKK.", ".KSHHCCCCCCHK", "..KSSHHHHHKK.", "...KKKKKKK..."]
		for y in muster.size():
			for x in n:
				var z := str(muster[y])[x]
				if farbe.has(z):
					img.set_pixel(x, y + 4, farbe[z])
	else:
		for y in n:
			for x in n:
				var dx := float(x) - c
				var dy := float(y) - c
				var r := Vector2(dx * (0.75 if form == "leucht" and dx < 0.0 else 1.0), dy).length()   # Leuchtspur nach hinten ausgezogen
				var ringe: Array = [1.6, 3.1, 4.6, 6.1]   # Kern, Hülle, Saum, Kontur
				var farben: Array = [f[3], f[2], f[1], f[0]]
				if form == "plasmakugel":   # Kern, Hülle, heller Rand, Saum, Kontur
					ringe = [1.5, 3.2, 4.3, 5.3, 6.2]
					farben = [f[3], f[2], f[3].lerp(f[2], 0.25), f[1], f[0]]
				for i in ringe.size():
					if r < float(ringe[i]):
						img.set_pixel(x, y, farben[i])
						break
	_tex[k] = ImageTexture.create_from_image(img)
	return _tex[k]


## Klon: Kopf und Schweif umfärben (Kern bleibt hell).
func faerben(n: Node3D, f: Color) -> void:
	for i in n.get_child_count():
		var s := n.get_child(i) as Sprite3D
		s.modulate = Color(f.lightened(0.35), s.modulate.a)


# ------------------------------------------------------------------ Aufblitzen und Einschlag (G4b-Sheets)

func _zaehle(art: String) -> int:
	var z := 0
	for t: Dictionary in _teile:
		if str(t["art"]) == art:
			z += 1
	return z


func _sheet_quad(name: String, wo: Vector3, f: Color, groesse: float, additiv: bool) -> MeshInstance3D:
	var tex := BrakkFx.sheet(name)
	var d: Dictionary = BrakkFx.SHEETS[name]
	var z: Vector2 = d["zelle"]
	var an: Vector2 = d["anker"]
	var n := int(d["bilder"])
	var k := groesse / maxf(z.x, z.y)   # Welt je Sheet-Punkt
	var off := (z * 0.5 - an) * k
	var alt := _aus_vorrat(_frei_teile, "einschlag" if additiv else "quad") as MeshInstance3D
	if alt != null:   # Mesh und Material gehören nur diesem Knoten: neu einstellen
		var aq := alt.mesh as QuadMesh
		aq.size = z * k
		aq.center_offset = Vector3(off.x, -off.y, 0.0)
		var am := alt.material_override as StandardMaterial3D
		am.albedo_texture = tex
		am.albedo_color = f
		am.uv1_scale = Vector3(1.0 / float(n), 1, 1)
		am.uv1_offset = Vector3.ZERO
		alt.global_position = wo
		return alt
	var q := QuadMesh.new()
	q.size = z * k
	q.center_offset = Vector3(off.x, -off.y, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additiv:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.albedo_color = f
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.uv1_scale = Vector3(1.0 / float(n), 1, 1)
	m.render_priority = 6
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hd().add_child(mi)
	mi.global_position = wo
	return mi


## Vorwarn-Stern 17×17: weißer Kern, Arme innen hell, außen in der Farbe `f`, kurze Diagonalen, Kontur schwarz.
static func stern_textur(f: Color) -> Texture2D:
	var k := "stern_" + f.to_html(false)
	if _tex.has(k):
		return _tex[k]
	var n := 17
	var c := 8
	var form := {}
	for y in n:
		for x in n:
			var dx := absi(x - c)
			var dy := absi(y - c)
			var arm := (dy <= 1 and dx <= 7 and (dx <= 4 or dy == 0)) or (dx <= 1 and dy <= 7 and (dy <= 4 or dx == 0))
			var diag := dx == dy and dx <= 3
			if maxi(dx, dy) <= 1:
				form[Vector2i(x, y)] = Color("ffffff")
			elif arm or diag:
				form[Vector2i(x, y)] = Color("eed7d1") if maxi(dx, dy) <= 3 else f
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p: Vector2i in form:
		img.set_pixelv(p, form[p])
	for y in n:
		for x in n:
			if form.has(Vector2i(x, y)):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if form.has(Vector2i(x, y) + d):
					img.set_pixel(x, y, Color("000000"))
					break
	_tex[k] = ImageTexture.create_from_image(img)
	return _tex[k]


## Vorwarn-Stern an `wo` (3D): springt auf, hält und verglimmt in BLITZ_SEK; nie kleiner als BLITZ_MIN_PX. false = zu viele.
func blitz(wo: Vector3, f: Color, gross: float = 1.0) -> bool:
	if _hd() == null or _zaehle("blitz") >= BLITZE_MAX:
		return false
	var s := _aus_vorrat(_frei_teile, "blitz") as Sprite3D
	if s != null:
		s.texture = stern_textur(f)
		s.modulate = Color.WHITE
	else:
		s = _sprite(stern_textur(f), 1.0)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		s.render_priority = 7
		_hd().add_child(s)
	var kam: Camera3D = _hd().get("kamera") if "kamera" in _hd() else null
	if kam != null:
		wo += (kam.global_position - wo).normalized() * 0.25   # vor die Figur des Schützen, nicht halb in ihr
	s.global_position = wo
	s.pixel_size = _mindestens(wo, 0.6 * gross, BLITZ_MIN_PX * gross) * 0.55 / 17.0
	_teile.append({"knoten": s, "art": "blitz", "t": 0.0, "dauer": BLITZ_SEK, "g": 0.6 * gross, "px": BLITZ_MIN_PX * gross})
	return true


## Einschlag verfehlter Geschosse: `wand` = Funken an Mauer/Gebäude, sonst Einschlag am Boden. false = Rückfall.
func einschlag(wo: Vector3, f: Color, wand: bool) -> bool:
	var name := "funken" if wand else "einschlag"
	if _hd() == null or BrakkFx.sheet(name) == null or _zaehle("einschlag") >= EINSCHLAEGE_MAX:
		return false
	var hd := _hd()
	var kam: Camera3D = hd.get("kamera") if "kamera" in hd else null
	var vor := wo
	if kam != null:
		vor = wo + (kam.global_position - wo).normalized() * 0.18   # nicht halb in der Wand stecken
	var mi := _sheet_quad(name, vor, Color(f.lightened(0.15), 1.0), _mindestens(vor, 0.9, 40.0), true)
	_teile.append({"knoten": mi, "art": "einschlag", "t": 0.0, "dauer": BrakkFx.sheet_dauer(name), "name": name,
		"n": int((BrakkFx.SHEETS[name] as Dictionary)["bilder"])})
	return true


## Leuchtspur: heller Kopf läuft in `dauer` von a nach b (die Linie selbst zeichnet der Aufrufer).
func spur(a: Vector3, b: Vector3, dauer: float) -> void:
	if _hd() == null or _zaehle("spur") >= SPUREN_MAX:
		return
	var s := _aus_vorrat(_frei_teile, "spur") as Sprite3D
	if s == null:
		s = _sprite(kopf_textur("spur"), 0.12)
		_hd().add_child(s)
	s.global_position = a
	_teile.append({"knoten": s, "art": "spur", "t": 0.0, "dauer": maxf(0.03, dauer), "a": a, "b": b})


## Boss-Präsenz 5: Hülse springt bei `von` (3D) seitlich (`seite`, waagrecht) heraus, fällt im Bogen und bleibt kurz liegen.
func huelse(von: Vector3, seite: Vector3) -> void:
	if _hd() == null or _zaehle("huelse") >= HUELSEN_MAX:
		return
	if not _tex.has("huelse"):
		var img := Image.create(3, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color("d2a866"))
		img.set_pixel(2, 0, Color("6b4a12"))
		img.set_pixel(2, 1, Color("6b4a12"))
		_tex["huelse"] = ImageTexture.create_from_image(img)
	var s := _aus_vorrat(_frei_teile, "huelse") as Sprite3D
	if s != null:
		s.modulate = Color.WHITE
	else:
		s = _sprite(_tex["huelse"], 0.07)
		_hd().add_child(s)
	s.global_position = von
	var v := seite.normalized() * randf_range(1.2, 2.0) + Vector3(0.0, randf_range(1.4, 2.2), 0.0)
	_teile.append({"knoten": s, "art": "huelse", "t": 0.0, "dauer": HUELSE_SEK, "v": v, "boden": von.y - 0.9})


func weiter(dt: float) -> void:
	var noch: Array = []
	for t: Dictionary in _teile:
		t["t"] = float(t["t"]) + dt
		var n: Node3D = t["knoten"]
		if not is_instance_valid(n):
			continue
		var k := float(t["t"]) / float(t["dauer"])
		if k >= 1.0:
			_in_vorrat(_frei_teile, str(t["art"]), n, VORRAT_TEILE)
			continue
		match str(t["art"]):
			"blitz":
				var st := n as Sprite3D
				var auf := 0.55 + 0.6 * minf(1.0, k * 4.0) - 0.15 * maxf(0.0, k * 4.0 - 1.0) / 3.0   # springt auf, setzt sich
				st.pixel_size = _mindestens(st.global_position, float(t["g"]), float(t["px"])) * auf / 17.0
				st.modulate.a = clampf((1.0 - k) * 2.5, 0.0, 1.0)
			"einschlag":
				var m := (n as MeshInstance3D).material_override as StandardMaterial3D
				m.uv1_offset.x = float(BrakkFx.sheet_bild(str(t["name"]), float(t["t"]))) / float(t["n"])
			"spur":
				var p := (t["a"] as Vector3).lerp(t["b"] as Vector3, k)
				n.global_position = p
				(n as Sprite3D).pixel_size = _mindestens(p, 0.12, 9.0) / 9.0
			"huelse":
				var v: Vector3 = t["v"]
				if n.global_position.y > float(t["boden"]):
					v.y -= 9.8 * dt
					n.global_position += v * dt
					n.global_position.y = maxf(n.global_position.y, float(t["boden"]))
					t["v"] = v
				(n as Sprite3D).modulate.a = clampf((1.0 - k) * 4.0, 0.0, 1.0)
		noch.append(t)
	_teile = noch


func leeren() -> void:
	for t: Dictionary in _teile:
		if is_instance_valid(t["knoten"]):
			(t["knoten"] as Node).queue_free()
	_teile.clear()
