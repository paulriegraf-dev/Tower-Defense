class_name Trockenlauf
extends Node
## Trockenlauf beim Einstieg: Die Bilder der Fähigkeiten werden einmal wirklich gezeichnet, solange das Ladebild steht
## (bzw. beim Heldenwechsel im Übungsgelände hinter einer kurzen Blende) – Schuss, Kugel, Mündungsblitz, Treffer- und
## Wandfunken, Ladestrahl, Strahl, Seil mit Haken, Lichtbauten (Plattform, Treppe, Brücke, Säule als Kasten, Fläche und
## Stab), Staubwolke der Schulter-Figur. Rein bildlich: keine Wirkung aufs Spiel, kein Abklingen, kein Klang hörbar.
## So entstehen die Shader-Varianten mit dem endgültigen Licht und Nebel der Szene, als Einzel- und als Mehrfach-Bild
## (zwei gleiche Teile nebeneinander). Klänge werden einmal stumm angespielt (Dekodierung, im Browser Sample-Anmeldung).
## Ladebild und Landung warten über EinstiegBereit auf fortschritt().

const ABSTAND := 2.6          # Felder vor der Kamera
const BLICKE: Array[Vector3] = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3(0.3, 1, 0), Vector3(0.3, -1, 0),
	Vector3(1, 0.5, 1), Vector3(-1, 0.5, -1)]
const BILDER := 8             # so viele Bilder bleibt der Trockenlauf stehen (je Bild ein Blick aus BLICKE)
const RUNDUM_HOCH := 3.0      # Felder über dem Kopf: von oben ist mehr Kulisse (Himmel, Ferne) im Bild
const KLAENGE_JE_BILD := 6
const BLENDE_MAX := 2.5       # Sekunden: so lange bleibt die Blende beim Heldenwechsel höchstens schwarz

static var _laeuft: Trockenlauf = null

var ego: EgoModus
var _schritt := 0
var _bilder := 0
var _teile: Array[Node] = []
var _klaenge: Array[String] = []
var _klaenge_gesamt := 0
var _blende: CanvasLayer = null
var _zeit := 0.0


## Beim Einstieg (VorwaermenHelden) und beim Heldenwechsel (`blende` = true: kurz schwarz, da kein Ladebild steht).
static func starten(e: EgoModus, blende: bool = false) -> void:
	if e == null or e.hd == null or e.fx == null:
		return
	if is_instance_valid(_laeuft):
		_laeuft.queue_free()
	var t := Trockenlauf.new()
	t.ego = e
	t.name = "Trockenlauf"
	if blende:
		t._blende_an()
	_laeuft = t
	e.add_child(t)
	EinstiegBereit.anmelden(Trockenlauf.fortschritt)


## 0..1 (1 = nichts offen) – für EinstiegBereit.
static func fortschritt() -> float:
	if not is_instance_valid(_laeuft):
		return 1.0
	return clampf(float(_laeuft._schritt) / 3.0, 0.0, 0.99)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100   # nach der Ego-Sicht (50): sie setzt die Kamera jedes Bild, der Rundumblick danach
	var d := DirAccess.open("res://assets/ton")
	if d != null:
		for datei in d.get_files():
			var f := datei.trim_suffix(".import").trim_suffix(".remap")
			if f.ends_with(".ogg") or f.ends_with(".wav"):
				_klaenge.append(f.get_basename())
	_klaenge_gesamt = _klaenge.size()


func _process(d: float) -> void:
	_zeit += d
	var warten := ShaderHalter.laeuft() and (_blende == null or _zeit < BLENDE_MAX)
	match _schritt:
		0:
			# erst wenn das Shader-Vorwärmen durch ist: dann zeigt der Trockenlauf nur noch, was ihm fehlte
			if warten:
				return
			_zeichnen()
			_schritt = 1
		1:
			_bilder += 1
			_klaenge_anspielen()
			_rundum()
			if _bilder >= BILDER and _klaenge.is_empty():
				for n: Node in _teile:
					if is_instance_valid(n):
						n.queue_free()
				_teile.clear()
				_abdunkeln(false)
				ego.fx.leeren()   # Schüsse, Funken, Strahlen des Trockenlaufs nicht nach dem Ladebild weiterzeigen
				_schritt = 2
		2:
			if warten:
				return   # Heldenwechsel: ein neues Vorwärmen (andere Lichter) abwarten, höchstens BLENDE_MAX
			_schritt = 3
			if _blende != null:
				var tw := create_tween()
				tw.tween_property(_blende.get_child(0), "modulate:a", 0.0, 0.15)
				tw.tween_callback(_blende.queue_free)
			if _laeuft == self:
				_laeuft = null
			queue_free()


func _zeichnen() -> void:
	var k := ego.hd.kamera
	var vorn := -k.global_transform.basis.z
	var rechts := k.global_transform.basis.x
	var hoch := k.global_transform.basis.y
	var mitte := k.global_position + vorn * ABSTAND
	var fx := ego.fx
	var farbe := Color(0.55, 0.9, 1.0)
	for seite: float in [-0.25, 0.25]:   # je zweimal: Einzel- und Mehrfach-Variante
		var a := mitte + rechts * seite - hoch * 0.2
		var b := a + vorn * 0.6 + hoch * 0.1
		fx.schuss(a, b, farbe, true)
		fx.kugel(a, b, farbe, true, Color.WHITE, 30.0, 0.1, 1.0)
		fx.muendung(a, farbe, 1.0)
		fx._einschlag(b, farbe, 1.0, "einschlag")
		fx._einschlag(b, farbe, 1.0, "funken")
		fx.lanze(a, b, Color.WHITE, farbe)
		fx.strahl(a, b, farbe)
		var seil := fx.seil()
		fx.seil_setze(seil, a, b, farbe, 0.5)
		_teile.append(seil)
		# Lichtbauten: Kasten (Plattform, Stufe, Säule), Fläche (Planke) und Stab, je mit Kanten-Durchgang
		var meshes: Array = [BoxMesh.new(), QuadMesh.new(), CylinderMesh.new()]
		(meshes[0] as BoxMesh).size = Vector3(0.12, 0.04, 0.12)
		(meshes[1] as QuadMesh).size = Vector2(0.12, 0.12)
		(meshes[2] as CylinderMesh).top_radius = 0.02
		(meshes[2] as CylinderMesh).bottom_radius = 0.02
		(meshes[2] as CylinderMesh).height = 0.15
		for i in meshes.size():
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[i]
			mi.material_override = fx.licht(farbe, 0.8, 1.0, i == 0, i != 2)
			ego.hd.add_child(mi)
			mi.global_position = mitte + rechts * (seite + 0.08 * float(i - 1)) + hoch * 0.15
			_teile.append(mi)
	if ego.spiel.order24 != null:   # Effekte der Bosse
		_teile.append_array(NemesisFx.vorwaermen(ego.hd, mitte - hoch * 0.1, rechts))
		var schild := NemesisEliteSchuetzen.kuppel(ego.hd)
		schild.scale *= 0.1
		schild.position = mitte
		_teile.append(schild)
		var wabenschild := NemesisPlasmaSchild.neu(ego.hd).knoten
		wabenschild.scale *= 0.1
		wabenschild.position = mitte
		_teile.append(wabenschild)
		_teile.append(BrakkArenaKuppel.vorwaermen(ego.hd, mitte))
		_teile.append_array(BefehlSabotage.vorwaermen(ego.hd, mitte))
		_teile.append_array(BefehlGeschuetzBild.vorwaermen(ego, mitte))
		_teile.append_array(BefehlWegweiser.vorwaermen(ego.hd, mitte))
		_abdunkeln(true)
	if ego.schulter_an():
		ego.schulter.staub(1.0)


## Rundumblick (nur hinter Ladebild oder Blende): Was nie im Bild war (Himmel, Ferne, Kulisse hinter dem Helden), wird
## sonst erst beim ersten Blick dorthin übersetzt – etwa beim Sprung auf den Wall. Die Ego-Sicht setzt die Kamera im
## nächsten Bild wieder selbst.
func _rundum() -> void:
	if _bilder > BLICKE.size():
		return
	var k := ego.hd.kamera
	var von := k.global_position + Vector3(0, RUNDUM_HOCH, 0)
	var r := BLICKE[_bilder - 1].normalized()
	k.global_transform = Transform3D(Basis.looking_at(r, Vector3.UP if absf(r.y) < 0.95 else Vector3.BACK), von)
	# Effekte stehen vor der ursprünglichen Kamera; sie sind in den ersten Bildern schon gezeichnet


## Jeden Klang einmal stumm anspielen – einige je Bild.
func _klaenge_anspielen() -> void:
	var n := 0
	while n < KLAENGE_JE_BILD and not _klaenge.is_empty():
		var s := Ton._strom(_klaenge.pop_back())
		n += 1
		if s == null:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_teile.append(p)


## Der Scharfschütze dunkelt den Kampfplatz ab (NemesisSniperDunkel): dafür braucht der Bildabschluss eine eigene
## Shader-Variante. Einmal mit voller Helligkeit einschalten, dann liegt sie bereit.
func _abdunkeln(an: bool) -> void:
	var env: Environment = ego.hd.get("_umgebung")
	if env != null and ego.spiel.order24 != null:
		env.adjustment_brightness = 1.0
		env.adjustment_enabled = an


func _blende_an() -> void:
	_blende = CanvasLayer.new()
	_blende.layer = 120
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blende.add_child(r)
	add_child(_blende)
