class_name HeldSchulter
extends RefCounted
## Schulterperspektive im Brakk-Modus: der Held von hinten, die Kamera über seiner rechten Schulter wie in Smite. Die
## Kamera dreht mit der Maus mit und bleibt immer hinter der Figur (kein freies Kreisen), deshalb braucht jeder Held nur
## Rückansichten. Die Figur ist ein Billboard wie die Gegner („Paper Mario“): beim Wechsel der Seitwärtsrichtung klappt
## sie kurz wie ein Pappaufsteller um. Welche Bilder ein Held hat, steht in Werte.SCHULTER_BILDER; Helden ohne Eintrag
## spielen nur in der Ego-Sicht. Die gewählte Perspektive steht je Held in Profil.einstellung("perspektive_<held>").
## Steuerung und Fähigkeiten bleiben die des gewählten Anführers. Einmal-Bewegungen (Wurf, Zauber, Schuss, Geste …)
## spielt aktion() ab (Streifen <praefix><name>_<n|ne|nw>, Bild 0 = Ruhe).

const ABSTAND := 2.1        # Felder hinter dem Kopf
const HOEHE := 0.45         # Felder über Augenhöhe
const SEITE := 0.6          # Felder nach rechts – die Figur steht links im Bild, das Fadenkreuz bleibt frei
const MIN_ABSTAND := 0.45   # näher rückt die Kamera auch vor einer Mauer nicht
const GROESSE := 1.05       # Paul ist so viele Felder hoch (andere Helden: Werte.SCHULTER_BILDER)
const KLAPP_DAUER := 0.16   # Sekunden für das Umklappen der Pappe
const BILD_TAKT := 0.11     # Sekunden je Laufbild
const AKTIONEN := ["wurf", "zauber", "schuss", "lade", "geste", "rolle", "klinge", "mp", "schrot", "schweben", "schild", "schub",
	"hack", "ueberladen"]
const HAND_SEITE := 0.22    # Felder von der Figurmitte zur Hand
const HAND_HOEHE := 0.7
const HAND_VORN := 0.15

var ego: EgoModus
var an := false
var _held := ""              # für wen die Bilder geladen sind
var _groesse := GROESSE
var _bild: Sprite3D
var _schatten: MeshInstance3D
var _streifen := {}          # Name → Texture2D (waagrechter Streifen quadratischer Bilder)
var _fuss_px := 0.0          # wie weit die Füße unter der Bildmitte liegen (Bildpunkte)
var _zeit := 0.0
var _anim := ""
var _seite := 0              # -1 links, 0 geradeaus, 1 rechts (was gerade gezeigt wird)
var _klapp := -1.0           # läuft: Sekunden seit Beginn des Umklappens
var _klapp_nach := 0
var _abstand_jetzt := ABSTAND
var _aktion := ""            # läuft: Name des Streifens (einmal über _aktion_dauer)
var _aktion_t := 0.0
var _aktion_dauer := 1.0
var _aktion_von := 0
var _aktion_bis := -1        # -1 = bis zum letzten Bild
var _aktion_halten := false
var _aktion_sanft := false   # am Ende weich auf Bild 0 zurück statt harter Schnitt
# Dauerfeuer: der Streifen startet nicht je Schuss neu. Solange gefeuert wird (letzter Schuss jünger als `nach`), läuft
# er als ruhige Schleife im eigenen Takt (Mündungsbilder nur jeden zweiten Durchlauf) oder hält eine Zielpose. Den Schuss
# selbst zeigt der Code: kleiner Rückstoß der Figur, Mündungsblitz und Geschoss aus der Hand. Danach geht die Figur in
# UEBERGANG auf Bild 0 zurück statt hart zu schneiden. Einzelschüsse mit eigener Wucht spielen aktion() einmal ganz.
const FEUER_NACH := 0.4       # so lange nach dem letzten Schuss gilt noch Dauerfeuer
const FEUER_TAKT := 0.13      # Sekunden je Bild der Feuerschleife
const UEBERGANG := 0.25       # Sekunden zurück zu Stehen/Laufen
const RUECK_PX := 1.5         # Rückstoß der Figur je Schuss in Bildpunkten
const RUECK_DAUER := 0.06
const ZIEL_OBEN := 3          # Brakk: Bild „Waffen oben“ im Schuss-Streifen (Zielpose)
const ZIEL_HEBEN := 0.12      # Sekunden zum Hochnehmen in die Zielpose
const ZIEL_HALTEN := 1.2      # Brakk: so lange bleiben die Waffen nach dem letzten Schuss oben
var neustarts := 0            # wie oft ein Streifen von vorn begann (Prüfung: ruhiges Dauerfeuer)
var _feuer := ""              # Streifen der laufenden Feuerschleife bzw. Zielpose ("" = keine)
var _feuer_bis := 0.0
var _feuer_t := 0.0
var _feuer_pose := -1         # >= 0: dieses Bild als Zielpose halten statt Schleife
var _feuer_auf := 0.0         # 0..1: in die Zielpose hochgenommen
var _rueck := 0.0
var _ab := 0.0                # läuft: Rest des Übergangs zurück auf Bild 0
var _ab_name := ""
var _ab_bild := 0
var _schleife := ""           # Zustands-Schleife (Schweben), solange schleife() jedes Bild kommt
var _schleife_frist := 0.0
var _weg := 0.0               # so lange ist die Figur ausgeblendet (Teleport)
var _muendung := {}           # Streifen → Array[bool]: Bilder mit Mündungsblitz
var _kopf_y := INF            # geglättete Kopfhöhe der Kamera (Helden mit "hoehe_weich")


func _init(e: EgoModus) -> void:
	ego = e


## Hat dieser Held eine Rückansicht? Am Handy gibt es nur die Ego-Sicht.
static func moeglich(held: String) -> bool:
	return Werte.SCHULTER_BILDER.has(held) and not Touch.ohne_maus()


## Gespeicherte Perspektive des Helden: true = Schulter. Vorgabe: Paul Schulter, alle anderen Ego.
static func gewaehlt(held: String) -> bool:
	return str(Profil.einstellung("perspektive_" + held, "schulter" if held == "paul" else "ego")) == "schulter"


static func speichere(held: String, schulter: bool) -> void:
	Profil.setze_einstellung("perspektive_" + held, "schulter" if schulter else "ego")


## [F9] bzw. Pausenmenü: Perspektive des aktuellen Helden umschalten und speichern.
func umschalten() -> void:
	var held := ego.anfuehrer()
	if Touch.ohne_maus():
		return
	if not moeglich(held):
		ego.spiel.melde(Sprache.t("Für diesen Helden gibt es noch keine Rückansicht."), 3.0)
		return
	setze(not an)
	speichere(held, an)
	ego.spiel.melde(Sprache.t("Perspektive: Schulter ([F9]: Ego)") if an else Sprache.t("Perspektive: Ego ([F9]: Schulter)"), 3.0)


## Die gespeicherte Perspektive des aktuellen Helden setzen (Start des Brakk-Modus, Heldwechsel).
func waehle() -> void:
	var held := ego.anfuehrer()
	if ego.spiel.get("order24") != null:
		setze(false)   # Befehl 24 (auch Bossarena) beginnt immer in der Ego-Sicht; [F9] wechselt danach wie gewohnt
		return
	setze(moeglich(held) and gewaehlt(held))


## An oder aus ohne Meldung und ohne zu speichern.
func setze(neu: bool) -> void:
	an = neu and moeglich(ego.anfuehrer())
	if an and (_bild == null or _held != ego.anfuehrer()):
		_abbauen()
		_aufbauen()
	if _bild != null:
		_bild.visible = an
		_schatten.visible = an
	if not an:
		_blass_zurueck({})
		_aktion = ""
		_feuer = ""


## Einmal-Bewegung `name` über `dauer` Sekunden abspielen (Bilder `von` bis `bis`, -1 = letztes), Richtung wie beim
## Laufen; danach wieder Stehen bzw. Laufen. `halten` friert auf dem letzten Bild ein, bis aktion_aus() oder die
## nächste Aktion kommt (Ladestrahl).
func aktion(name: String, dauer: float, halten := false, von := 0, bis := -1) -> void:
	_aktion = name
	_aktion_t = 0.0
	_aktion_dauer = maxf(0.05, dauer)
	_aktion_halten = halten
	_aktion_von = von
	_aktion_bis = bis
	_aktion_sanft = false
	_ab = 0.0
	neustarts += 1


## Wie aktion(), aber ruhig: läuft derselbe Streifen schon kürzer als `mindest` Sekunden (-1 = ganze Dauer), startet er
## nicht neu; am Ende geht die Figur in UEBERGANG weich auf Bild 0 zurück (z. B. Pauls Münzwurf im schnellen Takt).
func aktion_sanft(name: String, dauer: float, mindest := -1.0, von := 0, bis := -1) -> void:
	if _aktion == name and _aktion_t < (_aktion_dauer if mindest < 0.0 else mindest):
		return
	aktion(name, dauer, false, von, bis)
	_aktion_sanft = true


## Ein Schuss im Dauerfeuer: Streifen `name` als ruhige Schleife bzw. mit `pose` >= 0 als Zielpose (Bild `pose`), dazu
## ein kleiner Rückstoß (`ruck`; gehaltene Strahlen ohne). Die Schleife läuft weiter, solange der letzte Schuss jünger als `nach` Sekunden ist.
func feuer(name: String, pose := -1, nach := FEUER_NACH, ruck := true) -> void:
	if ruck:
		_rueck = RUECK_DAUER
	if _aktion == name:
		_aktion = ""
	if _feuer != name or _feuer_pose != pose:
		if _ab > 0.0 and _ab_name.begins_with(name) and pose >= 0:
			_feuer_auf = float(_ab_bild) / maxf(1.0, float(pose)) * _ab / UEBERGANG   # aus dem Absenken wieder hoch
		else:
			_feuer_auf = 0.0
			neustarts += 1
		_feuer = name
		_feuer_pose = pose
		_feuer_t = 0.0
		_ab = 0.0
	_feuer_bis = maxf(_feuer_bis, nach)


## Brakks Pistolenschuss: Zielpose (Bild ZIEL_OBEN), bleibt ZIEL_HALTEN nach dem letzten Schuss oben.
func schuss() -> void:
	feuer("schuss", ZIEL_OBEN, ZIEL_HALTEN)


## Steht die Figur gerade in der Zielhaltung (Zielpose ganz oben)?
func zielt() -> bool:
	return an and _feuer != "" and _feuer_pose >= 0 and _feuer_auf >= 1.0


## Läuft gerade eine Feuerschleife bzw. Zielpose mit diesem Streifen?
func feuert(name: String) -> bool:
	return an and _feuer == name


## Zustands-Schleife (z. B. Schweben): jedes Bild aufrufen, solange sie laufen soll.
func schleife(name: String) -> void:
	_schleife = name
	_schleife_frist = 0.1


## Irrtürmers Cockpit: dessen eigene Kamera und Ego-Bild gelten, die Schulter ruht bis zum Aussteigen.
func ausgesetzt() -> bool:
	return ego.kit is EgoIrrtuermer and (ego.kit as EgoIrrtuermer).cockpit.an()


## Figur kurz ausblenden (Teleport: verschwindet am Start, erscheint am Ziel).
func verbergen(sek: float) -> void:
	_weg = maxf(_weg, sek)


func aktion_aus() -> void:
	_aktion = ""


## Läuft gerade diese Aktion (auch gehalten)?
func zeigt(name: String) -> bool:
	return an and _aktion == name


## Bild, das die Figur gerade zeigt: [Textur, Bilder im Streifen, Bild] (Blink-Kopien); leer ohne Figur.
func jetzt_bild() -> Array:
	if _bild == null or _bild.texture == null:
		return []
	return [_bild.texture, _bild.hframes, _bild.frame]


## Erstes Bild des Stehens als eigenes Bild (Silhouette), null ohne Datei.
func steh_bild() -> Image:
	var t: Texture2D = _streifen.get("stehen_n", _lade(_pfad(ego.anfuehrer(), "stehen_n")))
	if t == null:
		return null
	var z := t.get_height()
	return t.get_image().get_region(Rect2i(0, 0, z, z))


## Pixelgröße und Fußversatz der Figur (Silhouette und Blink-Kopien stehen gleich groß).
func mass() -> Vector2:
	if _bild == null:
		return Vector2(GROESSE / 48.0, 0.0)
	return Vector2(_bild.pixel_size, _fuss_px)


## Linke (0) oder rechte (1) Hand der Figur in 3D: seitlich der Mitte, in Brusthöhe, etwas vor dem Körper.
func hand3d(seite: int) -> Vector3:
	var vorn := ego._vorne()
	vorn.y = 0.0
	vorn = vorn.normalized() if vorn.length() > 0.001 else Vector3.FORWARD
	return ego._fuss3d() + Vector3(0, HAND_HOEHE, 0) + ego._rechts() * (HAND_SEITE if seite == 1 else -HAND_SEITE) + vorn * HAND_VORN


## Punkt unter dem Fadenkreuz: erste Mauer, erster Gegner (Abstand `radius` zur Blicklinie) oder Boden auf dem
## Kamerastrahl, höchstens `weite` Felder hinter der Figur. Der Strahl beginnt erst auf Höhe der Figur: was zwischen
## Kamera und Figur liegt (Mauer im Rücken, Schild der Gegnerzone), hält nicht auf.
func zielpunkt(weite: float, radius: float) -> Vector3:
	var kam := ego.hd.kamera.global_position
	var r := ego._schuss_blick()
	var t0 := maxf(0.0, (hand3d(1) - kam).dot(r) - 0.2)
	var von := kam + r * t0
	var bis := ego._strahl_bis(von, r, weite)
	var beste := bis
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot:
			continue
		var t := ego._treffer_weite(g, von, r, bis, weite, radius)
		if t > 0.0 and t < beste:
			beste = t
	return von + r * beste


func weg() -> void:
	_abbauen()
	an = false


func _abbauen() -> void:
	_blass_zurueck({})
	for n: Node in [_bild, _schatten]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_bild = null
	_schatten = null
	_streifen.clear()
	_anim = ""
	_held = ""


static func _pfad(held: String, name: String) -> String:
	var b: Dictionary = Werte.SCHULTER_BILDER.get(held, Werte.SCHULTER_BILDER["paul"])
	return str(b["ordner"]) + str(b["praefix"]) + name + ".png"


## Alle Streifen eines Helden, die _aufbauen lädt (VorwaermenHelden lädt sie vorab).
static func streifen_pfade(held: String) -> Array[String]:
	var aus: Array[String] = []
	if not Werte.SCHULTER_BILDER.has(held):
		return aus
	var namen: Array[String] = ["stehen_n", "laufen_n", "laufen_ne", "laufen_nw"]
	for a: String in AKTIONEN:
		for r: String in ["_n", "_ne", "_nw"]:
			namen.append(a + r)
	for n: String in namen:
		var p := _pfad(held, n)
		if ResourceLoader.exists(p):
			aus.append(p)
	return aus


func _aufbauen() -> void:
	_held = ego.anfuehrer()
	_groesse = float((Werte.SCHULTER_BILDER.get(_held, {}) as Dictionary).get("groesse", GROESSE))
	var namen: Array[String] = ["stehen_n", "laufen_n", "laufen_ne", "laufen_nw"]
	for a: String in AKTIONEN:
		for r: String in ["_n", "_ne", "_nw"]:
			namen.append(a + r)
	for name: String in namen:
		var t := _lade(_pfad(_held, name))
		if t != null:
			_streifen[name] = t
	_bild = Sprite3D.new()
	_bild.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y   # steht aufrecht, dreht sich zur Kamera
	_bild.shaded = false
	_bild.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_bild.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bild.double_sided = true
	_bild.render_priority = 1
	_setze("stehen_n")
	# Pixelgröße aus dem Bild: die Figur soll _groesse Felder hoch sein, die Füße auf dem Boden. Die Zelle ist so hoch
	# wie der Streifen (Paul 64, Brakk 84 Bildpunkte).
	var probe: Texture2D = _streifen.get("stehen_n", _streifen.get("laufen_n"))
	if probe != null:
		var z := probe.get_height()
		var r := probe.get_image().get_region(Rect2i(0, 0, z, z)).get_used_rect()
		_bild.pixel_size = _groesse / maxf(1.0, float(r.size.y))
		_fuss_px = float(r.end.y) - z / 2.0
		_bild.offset = Vector2(0, _fuss_px)
	ego.hd.add_child(_bild)
	# Schatten – weicher Fleck unter den Füßen, sonst schwebt die Pappe
	_schatten = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.4)
	q.orientation = PlaneMesh.FACE_Y
	_schatten.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var verlauf := Gradient.new()
	verlauf.set_color(0, Color(0, 0, 0, 0.45))
	verlauf.set_color(1, Color(0, 0, 0, 0.0))
	g.gradient = verlauf
	m.albedo_texture = g
	_schatten.material_override = m
	ego.hd.add_child(_schatten)


## PNG laden – importiert (Editor, Export) oder roh von der Platte, falls Godot das Bild noch nicht importiert hat.
func _lade(pfad: String) -> Texture2D:
	if ResourceLoader.exists(pfad):
		return load(pfad) as Texture2D
	if not FileAccess.file_exists(pfad):
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(pfad))
	return ImageTexture.create_from_image(img) if img != null else null


func _setze(name: String) -> void:
	if name == _anim or not _streifen.has(name):
		return
	_anim = name
	var t: Texture2D = _streifen[name]
	_bild.texture = t
	_bild.hframes = maxi(1, t.get_width() / maxi(1, t.get_height()))
	_bild.frame = 0


## Jedes Bild nach EgoModus._kamera(): Kamera hinter die Figur setzen (vor Mauern heranrücken).
const LINKS := "schulter_links"
var _kopf_glatt := Vector3.INF

func kamera(k: Camera3D) -> void:
	var kopf := ego._fuss3d() + Vector3(0, EgoModus.AUGE, 0)
	var weich := float((Werte.SCHULTER_BILDER.get(_held, {}) as Dictionary).get("hoehe_weich", 0.0))
	if weich > 0.0 and _kopf_y != INF:
		_kopf_y = lerpf(_kopf_y, kopf.y, 1.0 - exp(-ego.get_process_delta_time() / weich))   # Schweben: Höhe weich folgen
		kopf.y = _kopf_y
	else:
		_kopf_y = kopf.y
	var blick := Vector3(-sin(ego.gier) * cos(ego.nick), sin(ego.nick), -cos(ego.gier) * cos(ego.nick))
	if EgoGefuehl.glatt() and _kopf_glatt != Vector3.INF:   # leichte Trägheit: die Figur läuft der Kamera etwas voraus
		_kopf_glatt = _kopf_glatt.lerp(kopf, 1.0 - exp(-Werte.SCHULTER_TRAEGHEIT * ego.get_process_delta_time()))
		kopf = Vector3(_kopf_glatt.x, kopf.y, _kopf_glatt.z)
	_kopf_glatt = kopf if _kopf_glatt == Vector3.INF or not EgoGefuehl.glatt() else _kopf_glatt
	var seite := -SEITE if bool(Profil.einstellung(LINKS, false)) else SEITE   # Schulter wechseln (Pausenmenü)
	var ziel := kopf - blick * ABSTAND + Vector3(0, HOEHE, 0) + ego._rechts() * seite
	var weg := ziel - kopf
	var lang := weg.length()
	var r := weg / lang
	var frei := _frei_bis(kopf, r, lang + 0.25)   # erste Mauer, erstes Gebäude oder Boden zwischen Kopf und Kamera
	var soll := clampf(frei - 0.25, MIN_ABSTAND, lang)
	# heranrücken sofort, zurückweichen weich (sonst springt die Sicht an Mauerkanten)
	_abstand_jetzt = soll if soll < _abstand_jetzt else lerpf(_abstand_jetzt, soll, 0.12)
	k.position = kopf + r * _abstand_jetzt
	k.near = 0.05
	_verdecker_blass(k.position)


## Bilder zwischen Kamera und Figur (HQ, Fabriken, Türme, Figuren) werden blass – wie die Türme, hinter denen eine
## Figur steht (HdAnsicht._tuerme_durchsichtig). Mauern sind keine Bilder: an ihnen rückt die Kamera heran.
const BLASS := 0.15
var _blass := {}   # Sprite3D → [modulate.a, alpha_cut] vor dem Blassmachen


func _verdecker_blass(kam: Vector3) -> void:
	var a := Vector2(kam.x, kam.z)
	var fuss := ego._fuss3d()
	var ab := Vector2(fuss.x, fuss.z) - a
	var l2 := maxf(ab.length_squared(), 0.001)
	var jetzt := {}
	for liste: Dictionary in [ego.hd._bilder, ego.hd._bauten]:
		for s: Variant in liste.values():
			if not (s is Sprite3D) or not is_instance_valid(s) or s == _bild or not (s as Sprite3D).visible:
				continue
			var sp := s as Sprite3D
			var p := Vector2(sp.global_position.x, sp.global_position.z)
			var t := (p - a).dot(ab) / l2   # 0 = Kamera, 1 = Figur
			if t < -0.2 or t > 0.95:
				continue
			var rad := maxf(0.35, sp.get_aabb().size.x * 0.5 * absf(sp.scale.x))
			if p.distance_to(a + ab * clampf(t, 0.0, 1.0)) < rad:
				jetzt[sp] = true
	_blass_zurueck(jetzt)
	for sp: Sprite3D in jetzt:
		if not _blass.has(sp):
			_blass[sp] = [sp.modulate.a, sp.alpha_cut]
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.modulate.a = BLASS


## Blass gemachte Bilder, die nicht mehr im Weg stehen (`bleiben` = noch im Weg), wieder herstellen.
func _blass_zurueck(bleiben: Dictionary) -> void:
	for sp: Variant in _blass.keys():
		if bleiben.has(sp):
			continue
		if is_instance_valid(sp):
			(sp as Sprite3D).modulate.a = float(_blass[sp][0])
			(sp as Sprite3D).alpha_cut = int(_blass[sp][1])
		_blass.erase(sp)


## Wie EgoModus._strahl_bis, aber für die Kamera: nur Mauern und Boden halten sie auf. HQ, Fabriken und Türme
## werden stattdessen blass (_verdecker_blass), damit die Figur an der Basis nicht hinter der Kamera verschwindet.
func _frei_bis(von: Vector3, r: Vector3, weite: float) -> float:
	var eigene := ego.karte.zelle_bei(ego._fuss2d())
	var t := 0.0
	while t < weite:
		var p := von + r * t
		if p.y <= 0.05:
			return t
		var z := Vector2i(floori(p.x), floori(p.z))
		if z != eigene and ego.hd.ist_hoch(z) and p.y <= ego.hd.H:
			return t
		t += 0.04
	return weite


func weiter(dt: float) -> void:
	if not an or _bild == null:
		return
	if ausgesetzt():
		_bild.visible = false
		_schatten.visible = false
		_blass_zurueck({})
		return
	_schatten.visible = true
	_zeit += dt
	var fuss := ego._fuss3d()
	_bild.position = fuss
	_schatten.position = Vector3(fuss.x, ego._boden() + 0.02, fuss.z)
	_bild.visible = not ego._liegt
	# zu nah an der Kamera (Mauer im Rücken): die Figur wird durchsichtig, damit sie nicht das Bild füllt
	_bild.modulate.a = clampf((_abstand_jetzt - MIN_ABSTAND) / 0.7, 0.35, 1.0)
	# Richtung: vorwärts/rückwärts = Rücken, seitwärts = schräg (Pappe klappt beim Wechsel um)
	var s := 0
	if ego._geht and absf(ego._seit) > 0.35:
		s = 1 if ego._seit > 0.0 else -1
	if s != _klapp_nach:
		_klapp_nach = s
		_klapp = 0.0
	var breite := 1.0
	if _klapp >= 0.0:
		_klapp += dt
		var t := clampf(_klapp / KLAPP_DAUER, 0.0, 1.0)
		breite = maxf(0.08, absf(cos(t * PI)))   # klappt auf die Kante und wieder auf
		if t >= 0.5:
			_seite = _klapp_nach
		if t >= 1.0:
			_klapp = -1.0
	_bild.scale = Vector3(breite, 1.0, 1.0)
	_weg -= dt
	if _weg > 0.0:
		_bild.visible = false
	# Rückstoß: die Figur ruckt kurz zur Kamera und hoch, der Streifen läuft ungestört weiter
	_rueck -= dt
	var ruck := RUECK_PX if _rueck > 0.0 else 0.0
	var vorn := ego._vorne()
	vorn.y = 0.0
	_bild.position = fuss - vorn.normalized() * _bild.pixel_size * ruck if vorn.length() > 0.001 else fuss
	_bild.offset = Vector2(0, _fuss_px + ruck * 0.7)
	if _aktion == "lade" and _aktion_halten and ego._lanze < 0.0:
		_aktion = ""   # Laden abgebrochen
	if _aktion != "":
		_aktion_t += dt
		var name := _richtung(_aktion)
		if (_aktion_t < _aktion_dauer or _aktion_halten) and _streifen.has(name):
			_setze(name)
			var bis := _aktion_bis if _aktion_bis >= 0 else _bild.hframes - 1
			var von := mini(_aktion_von, bis)
			var n := bis - von + 1
			_bild.frame = clampi(von + int(_aktion_t / _aktion_dauer * n), von, mini(bis, _bild.hframes - 1))
			return
		if _aktion_sanft and _streifen.has(name):
			_ab_beginnen(name, _bild.frame if _anim == name else 0)
		_aktion = ""
	if _feuer != "":
		_feuer_bis -= dt
		var name := _richtung(_feuer)
		if _feuer_bis > 0.0 and _streifen.has(name):
			_setze(name)
			if _feuer_pose >= 0:
				_feuer_auf = move_toward(_feuer_auf, 1.0, dt / ZIEL_HEBEN)
				_bild.frame = clampi(int(roundf(_feuer_auf * _feuer_pose)), 0, _bild.hframes - 1)
			else:
				_feuer_t += dt
				_bild.frame = _schleifen_bild(name, _feuer_t)
			return
		if _streifen.has(name):
			_ab_beginnen(name, _bild.frame if _anim == name else 0)
		_feuer = ""
		_feuer_auf = 0.0
	if _ab > 0.0:
		_ab -= dt
		if _ab > 0.0 and _streifen.has(_ab_name):
			_setze(_ab_name)
			_bild.frame = clampi(int(roundf(_ab_bild * _ab / UEBERGANG)), 0, _bild.hframes - 1)
			return
		_ab = 0.0
	_schleife_frist -= dt
	if _schleife_frist > 0.0 and _streifen.has(_richtung(_schleife)):
		_setze(_richtung(_schleife))
		_bild.frame = int(_zeit / FEUER_TAKT) % _bild.hframes
		return
	if ego._geht:
		_setze("laufen_n" if _seite == 0 else ("laufen_ne" if _seite > 0 else "laufen_nw"))
		var n := _bild.hframes
		var i := int(_zeit / BILD_TAKT) % n
		if Input.is_physical_key_pressed(KEY_S) and not Input.is_physical_key_pressed(KEY_W):
			i = n - 1 - i   # rückwärts: Laufbilder rückwärts abspielen
		_bild.frame = i
	else:
		_setze("stehen_n")
		_bild.frame = int(_zeit / (BILD_TAKT * 1.6)) % _bild.hframes


## Streifenname in der gezeigten Richtung; ohne Schrägbild von hinten.
func _richtung(name: String) -> String:
	var r := name + ("_n" if _seite == 0 else ("_ne" if _seite > 0 else "_nw"))
	return r if _streifen.has(r) else name + "_n"


## Übergang: vom Bild `bild` des Streifens `name` in UEBERGANG zurück auf Bild 0.
func _ab_beginnen(name: String, bild: int) -> void:
	_ab_name = name
	_ab_bild = bild
	_ab = UEBERGANG if bild > 0 else 0.0


## Bild der Feuerschleife nach `t` Sekunden: der erste Durchlauf zeigt den ganzen Streifen, danach kreist er über die
## Bilder ab 1 (Bild 0 ist die Ruhe). Jeden zweiten Durchlauf fallen die Mündungsbilder weg (das Bild davor bleibt).
func _schleifen_bild(name: String, t: float) -> int:
	var n := _bild.hframes
	var i := int(t / FEUER_TAKT)
	if i < n or n < 3:
		return mini(i, n - 1) if n < 3 else i
	var k := i - n
	var bild := 1 + k % (n - 1)
	if (k / (n - 1)) % 2 == 0:
		var m: Array = _muendungs_bilder(name)
		while bild > 1 and bool(m[bild]):
			bild -= 1
	return bild


## Welche Bilder des Streifens einen Mündungsblitz zeigen: deutlich mehr fast weiße Bildpunkte als Bild 0.
func _muendungs_bilder(name: String) -> Array:
	if _muendung.has(name):
		return _muendung[name]
	var t: Texture2D = _streifen[name]
	var z := t.get_height()
	var img := t.get_image()
	var zahl: Array[int] = []
	for b in maxi(1, t.get_width() / z):
		var c := 0
		for y in z:
			for x in range(b * z, b * z + z):
				var p := img.get_pixel(x, y)
				if p.a > 0.5 and p.r + p.g + p.b > 2.55:
					c += 1
		zahl.append(c)
	var m: Array = []
	for c: int in zahl:
		m.append(c > zahl[0] + 3)
	_muendung[name] = m
	return m
