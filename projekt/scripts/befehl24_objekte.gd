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
	an.name = "An"   # sprache: fest (Knotenname)
	kn.add_child(an)
	var aus := _stehend(_ohne_lampe(tex), 0.55)
	aus.name = "Aus"   # sprache: fest (Knotenname)
	kn.add_child(aus)
	return kn


## Zündleuchte an/aus. false = alter Kasten (dann blinkt order24.gd den ganzen Knoten).
static func zuender_blinken(kn: Node3D, an: bool) -> bool:
	var a := kn.get_node_or_null("An") as Node3D   # sprache: fest (Knotenname)
	var b := kn.get_node_or_null("Aus") as Node3D   # sprache: fest (Knotenname)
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


# ------------------------------------------------------------------ Brutschmiede (Myriaden-Fabrik, Überläufer-Verlauf)
## EIN Bild für alle Myriaden-Fabriken. Was sie baut, zeigen Ringfarbe und Symbol: Grundbild (bzw. „Tor offen“),
## darüber die Leuchtmaske in Teilen – Kern (füllt sich über den Zyklus) und drei Stufenringe, in der Ringfarbe getönt – und
## über dem Tor klein das erste Bild des Gegner-Blatts. Größe wie die Fabriken in HD (HdAnsicht.FABRIK_MASSSTAB).

const SCHMIEDE := "res://assets/neu/gebaeude/myr_schmiede"
const SCHMIEDE_FUSS := 60.0                     # unterste Bildzeile = Boden
const SCHMIEDE_KERN := Rect2(31, 19, 2, 12)     # Kernschlitz in der Maske, füllt sich von unten
const SCHMIEDE_RINGE := [Rect2(18, 34, 8, 2), Rect2(27, 34, 9, 2), Rect2(37, 34, 8, 2)]
const SCHMIEDE_SYMBOL_Y := 38.0                 # Mitte des Symbols (Bildzeile), über dem Tor
const SCHMIEDE_SYMBOL_PX := 9.0                 # Symbolhöhe in Bildpixeln
const SCHMIEDE_BAU_SEK := 1.0
const SCHMIEDE_GLUT := Color("e8945a")

static var _symbole := {}   # Gegnertyp -> erstes Bild des Blatts


static func schmiede_da() -> bool:
	return ResourceLoader.exists(SCHMIEDE + ".png") and ResourceLoader.exists(SCHMIEDE + "_offen.png") \
		and ResourceLoader.exists(SCHMIEDE + "_maske.png")


## Ein Ausschnitt des 64er-Bilds, so versetzt, dass er an seiner Stelle im ganzen Bild sitzt (Fuß auf dem Knoten).
static func _schmiede_teil(tex: Texture2D, quelle: Rect2) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.region_enabled = true
	s.pixel_size = HdAnsicht.FABRIK_MASSSTAB / Werte.ZELLE
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_schmiede_quelle(s, quelle)
	return s


static func _schmiede_quelle(s: Sprite3D, quelle: Rect2) -> void:
	s.region_rect = quelle
	s.offset = Vector2(quelle.get_center().x - 32.0, SCHMIEDE_FUSS - quelle.get_center().y)


## Erstes Bild des Gegner-Blatts (eigene Icons gibt es nicht).
static func gegner_symbol(typ: String) -> Texture2D:
	if _symbole.has(typ):
		return _symbole[typ]
	var bild: Texture2D = null
	if Werte.GEGNER.has(typ):
		var d: Dictionary = Werte.grafik_daten(Werte.GEGNER[typ])
		if d.has("blatt") and d.has("zelle") and ResourceLoader.exists(str(d["blatt"])):
			var a := AtlasTexture.new()
			a.atlas = load(str(d["blatt"]))
			a.region = Rect2(0, 0, float(d["zelle"]), float(d["zelle"]))
			bild = a
	_symbole[typ] = bild
	return bild


## Brutschmiede bei `pos` (Boden) in `eltern`. null = Bilder fehlen (dann der alte Kasten).
static func myr_schmiede(eltern: Node3D, pos: Vector3) -> Node3D:
	if not schmiede_da():
		return null
	var zu: Texture2D = load(SCHMIEDE + ".png")
	var maske: Texture2D = load(SCHMIEDE + "_maske.png")
	var kn := Node3D.new()
	kn.position = pos
	kn.set_meta("zu", zu)
	kn.set_meta("offen", load(SCHMIEDE + "_offen.png"))
	eltern.add_child(kn)
	var grund := _schmiede_teil(zu, Rect2(0, 0, 64, 64))
	grund.name = "Grund"   # sprache: fest (Knotenname)
	kn.add_child(grund)
	var auf := Node3D.new()   # Maske und Symbol, ein Stück zur Kamera hin (sonst kämpfen gleiche Ebenen um die Tiefe)
	auf.name = "Auf"   # sprache: fest (Knotenname)
	kn.add_child(auf)
	var kern := _schmiede_teil(maske, SCHMIEDE_KERN)
	kern.name = "Kern"   # sprache: fest (Knotenname)
	auf.add_child(kern)
	for i in SCHMIEDE_RINGE.size():
		var r := _schmiede_teil(maske, SCHMIEDE_RINGE[i])
		r.name = "Ring%d" % i   # sprache: fest (Knotenname)
		auf.add_child(r)
	var sym := Sprite3D.new()
	sym.name = "Symbol"   # sprache: fest (Knotenname)
	sym.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sym.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sym.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sym.position = Vector3(0, (SCHMIEDE_FUSS - SCHMIEDE_SYMBOL_Y) * HdAnsicht.FABRIK_MASSSTAB / Werte.ZELLE, 0)
	auf.add_child(sym)
	return kn


## Zustand zeigen (jedes Bild): `farbe` Ringfarbe (ohne Feld gedimmte Glut), `stufe` leuchtende Stufenringe (0–3),
## `typ` Einheit fürs Symbol, `fuell` Zyklus 0–1 (Kern), `still` Myriaden-HQ besetzt, `offen` Tor offen, `seit` Sekunden seit dem Bau.
static func myr_schmiede_zeigen(kn: Node3D, farbe: Color, stufe: int, typ: String, fuell: float, still: bool, offen: bool, seit: float) -> void:
	var grund := kn.get_node("Grund") as Sprite3D   # sprache: fest (Knotenname)
	grund.texture = kn.get_meta("offen") if offen and not still else kn.get_meta("zu")
	# Bau: wächst in SCHMIEDE_BAU_SEK aus dem Boden
	var b := clampf(seit / SCHMIEDE_BAU_SEK, 0.0, 1.0)
	kn.scale = Vector3(1.0, maxf(0.02, 1.0 - pow(1.0 - b, 3.0)), 1.0)
	var auf := kn.get_node("Auf") as Node3D   # sprache: fest (Knotenname)
	var cam := kn.get_viewport().get_camera_3d() if kn.is_inside_tree() else null
	if cam != null:
		var d := cam.global_position - kn.global_position
		d.y = 0.0
		auf.position = d.normalized() * 0.03 if d.length() > 0.01 else Vector3.ZERO
	# Kern füllt sich über den Zyklus; stillgelegt dunkel
	var kern := auf.get_node("Kern") as Sprite3D   # sprache: fest (Knotenname)
	var n := roundi(clampf(fuell, 0.0, 1.0) * SCHMIEDE_KERN.size.y)
	kern.visible = not still and n > 0 and b >= 1.0
	if kern.visible:
		_schmiede_quelle(kern, Rect2(SCHMIEDE_KERN.position.x, SCHMIEDE_KERN.end.y - n, SCHMIEDE_KERN.size.x, n))
		kern.modulate = farbe
	for i in SCHMIEDE_RINGE.size():
		var r := auf.get_node("Ring%d" % i) as Sprite3D   # sprache: fest (Knotenname)
		r.visible = i < stufe and b >= 1.0
		r.modulate = farbe.darkened(0.6) if still else farbe
	var sym := auf.get_node("Symbol") as Sprite3D   # sprache: fest (Knotenname)
	var tex := gegner_symbol(typ)
	if sym.texture != tex:
		sym.texture = tex
		if tex != null:
			sym.pixel_size = SCHMIEDE_SYMBOL_PX * HdAnsicht.FABRIK_MASSSTAB / Werte.ZELLE / float(tex.get_height())
	sym.visible = tex != null and b >= 1.0
	sym.modulate = Color(0.45, 0.4, 0.4) if still else Color.WHITE
	# stillgelegt: gelegentlich Funken
	if still and b >= 1.0 and kn.get_parent() is Node3D:
		var jetzt := Time.get_ticks_msec() / 1000.0
		if jetzt >= float(kn.get_meta("funke", 0.0)):
			kn.set_meta("funke", jetzt + randf_range(1.2, 3.0))
			funken(kn.get_parent() as Node3D, kn.position + Vector3(0, 0.5, 0), SCHMIEDE_GLUT, 0.6)
