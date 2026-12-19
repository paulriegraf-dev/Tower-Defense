class_name NemesisKlonBild
extends RefCounted
## Aussehen des Klons: ein blaues Hologramm des Bosses. Er trägt dessen Boss-Blatt (gleiche Größe, gleiche Posen beim
## Ausholen, Schießen und Stürmen) in Hologramm-Farben (werkzeuge/boss_blatt_faerben.py), flackert leicht und reißt ab und zu
## kurz auf. Die Klonmaschine ist ein Projektor: Stahlsockel, vier Pfeiler, Lichtkegel und ein Abtastring, der den Klon
## Schicht für Schicht aufbaut. Alles in Blau – so ist er auf einen Blick vom roten Boss zu trennen. Nur Bild, keine Regeln.

const BLAETTER := {"scharfschuetze": "res://assets/neu/truppen/sni_klon.png", "technogunner": "res://assets/neu/truppen/gun_klon.png",
	"plasmawerfer": "res://assets/neu/truppen/pla_klon.png"}
const STAHL := Color("333e48")
const KANTE := Color("6f8491")
const HOCH := 1.7              # so hoch ist der Lichtkegel (Felder)
const RISS_TAKT := 1.7         # s zwischen zwei kurzen Bildstörungen …
const RISS_SEK := 0.12         # … und ihre Dauer

var klon: NemesisKlon
var bild := NemesisBossbild.new()
var _maschine: Node3D = null
var _ring: MeshInstance3D = null
var _kegel: MeshInstance3D = null
var _t := 0.0
var _blaetter: Array = []


func _init(p_klon: NemesisKlon) -> void:
	klon = p_klon


func vorladen(art: String) -> void:
	_blaetter = NemesisBossbild.vorladen(klon.spiel.hd, [str(BLAETTER.get(art, ""))])


## Der Klon bekommt Blatt und Posen des Bosses.
func anziehen(e: Einheit, art: String) -> void:
	var zeilen: Dictionary = {"technogunner": NemesisBossGunner.MOVE_ZEILEN, "plasmawerfer": NemesisBossPlasma.MOVE_ZEILEN}.get(art, NemesisBossScharf.MOVE_ZEILEN)
	bild.anziehen(e, str(BLAETTER.get(art, "")), zeilen, -1)
	e.set_meta("figur_max_px", Werte.BOSS_FIGUR_MAX_PX)   # aus der Nähe so groß wie der Boss
	_aufblitzen(e.position, "beamen")


func ausholen(angriff: String, art: String) -> void:
	bild.ausholen(_zeile(angriff, art))


func abfeuern(angriff: String, art: String) -> void:
	bild.abfeuern(_zeile(angriff, art))


static func _zeile(angriff: String, art: String) -> String:
	if angriff == "sturm":
		return "sturm"
	return str({"technogunner": "salve4", "plasmawerfer": "abpraller"}.get(art, "salve"))


## Jeden Schritt: Posen, Flackern, Bildstörung.
func weiter(dt: float, e: Einheit) -> void:
	_t += dt
	bild.weiter(dt)
	var licht := 1.06 + 0.06 * sin(_t * 23.0)
	var riss := fmod(_t, RISS_TAKT) < RISS_SEK
	e._sprite.self_modulate = Color(licht, licht, licht) * (Color(1.5, 1.5, 1.5) if riss else Color.WHITE)
	if riss:
		e.set_meta("rueckstoss", Vector2(0.06 * Werte.ZELLE * (1.0 if int(_t * 40.0) % 2 == 0 else -1.0), 0.0))
	elif e.has_meta("rueckstoss") and bild._rueck < 0.0:
		e.remove_meta("rueckstoss")


## Er löst sich auf.
func weg(e: Einheit) -> void:
	bild.ende()
	_aufblitzen(e.position, "tarnen")
	var hd: HdAnsicht = klon.spiel.hd
	if hd != null:   # der Strahl, mit dem auch andere verschwinden – hier in Blau
		var m := Vector3(e.position.x / Werte.ZELLE, 2.5, (e.position.y - Werte.KARTE_OBEN) / Werte.ZELLE)
		var saeule := klon.o24._kasten3d(hd, Vector3(0.3, 5.0, 0.3), NemesisKlon.BLAU, m)
		var tw := saeule.create_tween()
		tw.tween_property(saeule.material_override, "albedo_color:a", 0.0, 0.5)
		tw.tween_callback(saeule.queue_free)
		Befehl24Objekte.funken(hd, Vector3(m.x, 0.1, m.z), NemesisKlon.BLAU)
	Ton.am_ort(klon.spiel, Befehl24Objekte.beam_klang(), e.position)


func _aufblitzen(p: Vector2, blatt: String) -> void:
	NemesisFx.spiele(klon.spiel, blatt, p, klon.h.boden_h(p), 1.0, false, NemesisKlon.BLAU.lightened(0.25))


# ------------------------------------------------------------------ Klonmaschine

func maschine(ort: Vector2) -> void:
	var hd: HdAnsicht = klon.spiel.hd
	if hd == null:
		return
	_maschine = Node3D.new()
	_scheibe(0.62, 0.14, STAHL, 1.0, 0.07)
	_scheibe(0.5, 0.05, KANTE, 1.0, 0.16)
	_scheibe(0.4, 0.03, NemesisKlon.BLAU, 0.9, 0.19)
	for i in 4:
		var w := TAU * (float(i) + 0.5) / 4.0
		var p := Vector3(cos(w), 0.0, sin(w)) * 0.55
		klon.o24._kasten3d(_maschine, Vector3(0.12, 0.5, 0.12), STAHL, p + Vector3(0, 0.25, 0))
		klon.o24._kasten3d(_maschine, Vector3(0.14, 0.07, 0.14), NemesisKlon.BLAU, p + Vector3(0, 0.53, 0))
	_kegel = _walze(0.5, 0.36, HOCH, NemesisKlon.BLAU, 0.16)
	_kegel.position.y = 0.2 + HOCH * 0.5
	_ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.4
	t.outer_radius = 0.46
	t.rings = 24
	t.ring_segments = 6
	_ring.mesh = t
	_ring.material_override = klon.o24._leucht(NemesisKlon.BLAU.lightened(0.5), 0.95)
	_maschine.add_child(_ring)
	hd.add_child(_maschine)
	var ziel := Vector3(ort.x / Werte.ZELLE, 0.0, (ort.y - Werte.KARTE_OBEN) / Werte.ZELLE)
	_maschine.position = ziel + Vector3(0, 9.0, 0)
	_kegel.visible = false
	_ring.visible = false
	var tw := _maschine.create_tween()
	tw.tween_property(_maschine, "position", ziel, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:   # gelandet: Staub, der Kegel geht an, der Ring tastet ab
		NemesisFx.spiele(klon.spiel, "landung", ort, 0.0)
		_kegel.visible = true
		_ring.visible = true)
	var auf := _ring.create_tween().set_loops()
	auf.tween_property(_ring, "position:y", HOCH, 0.55).from(0.25)
	auf.tween_property(_ring, "position:y", 0.25, 0.55)


func _scheibe(radius: float, hoch: float, farbe: Color, deckend: float, y: float) -> void:
	_walze(radius, radius, hoch, farbe, deckend).position.y = y


func _walze(unten: float, oben: float, hoch: float, farbe: Color, deckend: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = unten
	c.top_radius = oben
	c.height = hoch
	c.radial_segments = 8
	c.rings = 1
	m.mesh = c
	m.material_override = klon.o24._leucht(farbe, deckend)
	_maschine.add_child(m)
	return m


## Die Maschine zerfällt: der Kegel geht aus, der Sockel sackt zusammen.
func maschine_weg(ort: Vector2) -> void:
	if _maschine == null or not is_instance_valid(_maschine):
		return
	_kegel.visible = false
	_ring.visible = false
	NemesisFx.spiele(klon.spiel, "plasmaknall", ort, 0.5, 0.6, false, NemesisKlon.BLAU.lightened(0.3))
	var tw := _maschine.create_tween()
	tw.tween_property(_maschine, "scale", Vector3(1.4, 0.01, 1.4), 0.5)
	tw.tween_callback(_maschine.queue_free)
	_maschine = null
