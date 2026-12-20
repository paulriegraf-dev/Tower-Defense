class_name MenueBuehne
extends Node3D
## Bühne des Startmenüs (26.11., Paul). Zwei Szenen, umschaltbar (`szene`, vor add_child setzen; startmenue.gd: F3):
## „ausblick“: Vorn links ragt der Erdwall als Plattform ins Bild, darauf Brakk und die drei Technoclan-Truppen mit Blick
## ins Tal. Im Tal spielt sich eine kleine Partie selbst, winzig und ruhig: Weit hinten das Myriaden-HQ (Kupferlichter,
## Rauch), von dort ein gewundener Pfad zu einer kleinen Verteidigung (Erdwälle mit Stellungen, ein Formturm). Alle 8–15 s
## läuft eine einzelne Myriade los und fällt an der Verteidigung. Dahinter Berge, darüber Himmel mit zwei Wolkenschichten.
## „klippe“ (Bildaufbau nach Pauls Vorlage, eigene Bilder): Unten links eine hohe Felsklippe mit Erdwall-Krone, darauf
## Brakk und die Truppen; ein Baum ragt ins Bild, Blätter wehen. Die Klippe fällt steil ins dunstige Tal ab (Lichtstrahlen).
## Oben rechts, weit weg auf einer Anhöhe, eine größere Verteidigung (fünf Wälle, zwei Formtürme) gegen Myriaden-Trupps.
## „klippe2“ (30.11., Ansicht „Klippe 2“): dieselbe Klippe ohne Baum, Plattform und Figuren etwas größer, darunter der
## tragende Fels (klippe.png); das Tal in Terrassen mit Felshängen, ein Weg vom HQ über zwei Knicke zur ausgebauten
## Verteidigung im Mittelgrund (Wall-Linie mit Tor, Formtürme mit Lanzenstrahl, Batterie, Rauch); Wellen zu 3–6 Myriaden,
## einzelne Durchbrecher laufen bis unter die Plattform und fallen dort unter dem Feuer der vier Figuren. Bäume und Felsen
## in drei Tiefen, Himmel und Berge als Bilder. Eigene Bilder in szene/klippe2/ (fehlt eins, gilt das aus szene/).
## Bild: Tiefenschärfe – die Klippe scharf, das Tal weich, die Verteidigung nur leicht weich.
## Partikel: Blätter, Funken, Rauch. Alle 6–10 s eine kleine Bewegung auf der Plattform (eine Truppe wechselt den Stand).
## Zustände: `nacht_ziel` 0 = Abend, 1 = Nacht (Phantom-Menü: dunkelblau, Leuchtstreifen, Mündungsfeuer, Sterne);
## `unter_ziel` 1 = eine Unterseite ist offen (Tusche-Ton, Kamera rückt vor, weicher; mit `projektion` – Ansicht „Klippe 2“,
## bleibt das linke Drittel mit Brakk scharf und hell, die Kamera zoomt auf ihn, nur rechts wird es dunkler und
## weicher; `breit` = große Unterseite: Brakk steht klein am linken Rand); `arm_ziel` 1 = Brakk hebt den
## linken Arm (Hologramm-Tafeln, startmenue.gd), `hand_leuchten` 0..1 = sein Handschuh leuchtet, `hand_bildpunkt()` sagt,
## wo die Handfläche im Bild ist.
## Der Hintergrund ist eine gemalte Szene, kein Spielfeld: Boden ohne Kachelraster, frei gesetzte Hügel, Wälle als
## Silhouetten, Figuren als kleine Sprites.
## ALLE BILDER aus assets/neu/menue/szene/ (feste Namen, siehe LIESMICH.txt dort) – am 30.11. austauschbar. Größen in der
## Szene hängen nicht an den Pixeln der Bilder.
## Gezeigt wird die Bühne von startmenue.gd in einem eigenen SubViewport; `post` ist das Material für dieses Bild
## (Tilt-Shift bzw. Tiefenschärfe, Tusche, Abdunkeln, Vignette). `einfach` (Handy/Tablet): weniger Partikel, ohne
## Weichzeichnen.

const S := "res://assets/neu/menue/szene/"
const KAM_POS := Vector3(-2.6, 4.4, 15.5)
const KAM_BLICK := Vector3(9.0, 0.6, -6.0)
const KAM_FOV := 52.0
const VORRUECKEN := 1.2          # so weit fährt die Kamera bei einer Unterseite vor
const BODEN_Y := -2.4            # Talboden
## Hintergrundspiel: Orte als Bildanteile (x, y des 16:9-Bilds) – im freien Band links unter dem Logo, zwischen den
## Bergen und der Plattform; die Figuren (Bildmitte) und die Liste (ab x ≈ 0,64) bleiben frei.
const HQ_SCHIRM := Vector2(0.15, 0.392)
const PFAD_SCHIRM := [Vector2(0.15, 0.398), Vector2(0.29, 0.405), Vector2(0.1, 0.418), Vector2(0.3, 0.432)]
const VT_SCHIRM := Vector2(0.36, 0.44)
const BERGE_SCHIRM := Vector2(0.5, 0.378)
const GEGNER := [["gegner_hund", 1.3], ["gegner_schild", 1.45], ["gegner_fahne", 1.6]]   # [Bild, Höhe]
const GEGNER_TEMPO := 1.1        # Felder je Sekunde (weit weg – auf dem Schirm langsam)
const SCHUSS_WEITE := 9.0
const VT_GROESSE := 1.8          # Maßstab der kleinen Verteidigung (sie steht weit hinten)
## Brakk (brakk.png): Bilder 0–8 Ruhe, 9–10 Arm heben (10 = Pose 4, Arm an der Konsole; bleibt, solange eine Tafel offen
## ist), 11–12 unbenutzt.
const BRAKK_RUHE_FPS := 2.6      # eine Ruhe-Schleife ≈ 3,4 s
const BRAKK_HEBEN := [9, 10]
const BRAKK_HEBEN_STUFEN := 48   # so fein wird zwischen den Bildern überblendet (8.12.: vorher 24, jetzt mehr Bilder)
const ARM_SEK := 0.6             # so lange hebt Brakk den Arm (2.12.: vorher 0,15)
## Vorgabe Paul: „abgehackt“ beim Senken – Zwischenbilder des Arms (brakk_senken.png, PixelLab, 5 × 96 px: von der Konsole
## hinunter bis kurz vor die Ruhe) – sie stehen zwischen Ruhebild und Pose 4, überblendet wird nur noch zwischen
## Nachbarbildern. Senken langsamer als Heben und weich auslaufend.
const ARM_SEK_AB := 1.0
const BRAKK_SENKEN := "brakk_senken.png"
const HUEGEL := [[0.04, 0.392, 9.0, 3.0], [0.22, 0.388, 12.0, 4.0], [0.4, 0.398, 7.0, 2.2], [0.55, 0.39, 11.0, 3.2],
	[0.47, 0.42, 5.0, 1.4], [0.0, 0.452, 6.0, 1.8], [0.62, 0.405, 8.0, 2.4]]   # [Bild-x, Bild-y, Radius, Höhe]
## Szene „klippe“: Kamera höher und steiler, Talboden tief unten, die Verteidigung auf einer Anhöhe (Höhe KL_SPIEL_Y).
const KL_KAM_POS := Vector3(0.0, 8.0, 16.0)
const KL_KAM_BLICK := Vector3(7.0, 2.6, -4.0)
const KL_BODEN_Y := -16.0
const KL_OBEN := 2.4             # Krone der Klippe (Füße der Figuren)
const KL_SPIEL_Y := 4.5          # Anhöhe der Verteidigung
const KL_BRAKK := Vector2(0.24, 0.63)
const KL_VT := Vector2(0.68, 0.293)
## HQ und Pfad relativ zur Verteidigung (Welt x, z); die Höhe kommt von der Anhöhe (das HQ steht oben, der Pfad führt
## hinab zur Verteidigung).
const KL_HQ := Vector2(46.0, -22.0)    # rechts hinter der Verteidigung
const KL_PFAD := [Vector2(43.0, -20.0), Vector2(32.0, -27.0), Vector2(20.0, -18.0), Vector2(10.0, -22.0), Vector2(6.0, -14.0),
	Vector2(2.6, -7.5)]
## Anhöhe: Tafelberge mit flacher Kuppe und steilen Hängen [Mitte x, z relativ zur Verteidigung, Radius x, Radius z der
## Kuppe, Höhe der Kuppe]; der erste trägt die Verteidigung (Höhe KL_SPIEL_Y), der zweite steht höher dahinter.
const KL_ANHOEHE := [[14.0, -22.0, 40.0, 30.0, KL_SPIEL_Y], [66.0, -52.0, 42.0, 30.0, 10.0]]
const KL_HANG := 1.3             # Fußradius ÷ Kuppenradius
const KL_VT_GROESSE := 2.9
## Felsblöcke relativ zu Brakks Fuß: [x0, x1, z0, z1, y0, y1] (y absolut); Fels wird zerklüftet (FELS_SHADER)
const KL_FELS := [[-16.0, 1.4, -6.0, 2.0, -20.0, 1.6], [-16.0, -2.5, -9.0, -2.5, -20.0, 4.6],
	[1.4, 3.0, -3.5, 0.6, -20.0, 0.2], [-1.0, 2.2, 2.0, 3.6, -20.0, -2.2], [-6.0, -2.0, 2.0, 4.2, -20.0, -4.5]]
const KL_HUEGEL := [[0.36, 0.42, 14.0, 5.0], [0.5, 0.4, 18.0, 6.0], [0.3, 0.5, 10.0, 3.0], [0.62, 0.45, 16.0, 5.0],
	[0.45, 0.55, 9.0, 2.5], [0.75, 0.6, 14.0, 4.0]]
## Szene „klippe2“ (30.11.): Kamera wie „klippe“; Plattform und Figuren 15 % größer; das Tal in Stufen. Orte als Bildpunkt
## (x, y) der Grundstellung auf einer Höhe (z): Terrassen [Bildpunkt, Höhe, Radius x, Radius z]. Der Horizont liegt bei
## y ≈ 0,244; alle Höhen unter der Kamera (y = 8).
const K2_GROESSE := 1.15
const K2_BRAKK := Vector2(0.285, 0.64)
const K2_TERRASSEN := [[Vector2(0.86, 0.29), 4.5, 26.0, 16.0], [Vector2(0.66, 0.305), 3.0, 34.0, 18.0],
	[Vector2(0.48, 0.395), 1.0, 11.0, 8.0], [Vector2(0.42, 0.7), -9.0, 6.0, 4.5]]
const K2_HANG := 2.6       # Fußradius ÷ Kuppenradius der Terrassen (Tafelberge, _tafelberg)
const K2_PROFIL := 1.15    # Hang: der Radius wächst mit (Höhenanteil)^PROFIL – oben eine Felskante, unten Grashang
## Plattform (30.11., Paul „kein Block“): Felsvorsprung mit Grasdecke, relativ zu Brakks Fuß (× K2_GROESSE):
## Mitte x, z, Radius x, z; davor eine niedrige Brüstung in Stücken [x0, x1, Höhe].
## Plattform als gezeichnetes Bild (30.11., Paul: Stil wie Wandering Sword): plattform.png (PixelLab), Ankerpunkt = Brakks
## Fuß in Bildpixeln; ein Bildpixel ist PLATT_PIXEL × ein Figurenpixel groß (Figuren gröber als der Fels, bis es neue
## Menüfiguren gibt). Figuren K2_FIGUR × so groß wie vorher.
const K2_FIGUR := 1.5
const K2_PLATT_ANKER := Vector2(225.0, 50.0)
const K2_PLATT_PIXEL := 0.75
const K2_VORSPRUNG := [-7.0, -1.0, 9.5, 4.2]
const K2_BRUESTUNG := [[-11.0, -7.6, 0.55], [-7.1, -3.3, 0.7], [-2.8, 0.7, 0.6]]
const K2_BRUESTUNG_Z := [1.15, 1.55]
## Tal als gezeichnetes Bild (30.11., Paul: keine echten 3D-Berge, gezeichnete Ebenen wie im Spiel): tal.png (PixelLab,
## Himmel freigestellt) auf einer Fläche weit hinten quer zum Blick; Lage im Bild der Grundstellung (Anteile, darf über
## den Rand ragen). Die Orte unten folgen dem gemalten Weg: HQ auf dem Tafelberg rechts, Weg in Schleifen nach links,
## Verteidigung auf der hellen Lichtung links der Mitte.
const K2_TAL := Rect2(-0.156, 0.0667, 1.2375, 0.9333)   # rechts hängt eine gespiegelte Kopie an (Phantom-Ansicht)
const K2_TAL_WEITE := 200.0
## Eigene Grund-Ebenen (Bild, Ankerpunkt in Bildpixeln = Ort der Verteidigung bzw. des HQ)
const K2_VT_GRUND_ANKER := Vector2(200.0, 112.0)
const K2_HQ_GRUND_ANKER := Vector2(178.0, 62.0)
const K2_HQ_GROSS := 0.6
const K2_GRUND_EBENEN := false   # Vorgabe Paul: keine aufgelegten Grund-Platten – der Grund ist im Tal-Bild gemalt
## Tiefenschärfe mit tal.png (Wandering-Sword-Stil): scharf nur die Plattform vorn (Ellipse um Brakk), alles dahinter –
## Tal, Verteidigung, Myriaden, HQ – gleich weich, damit nichts aufgeklebt wirkt. K2_WEICH: 0 scharf, ~1 halb, ~2,4 weich.
const K2_WEICH := 1.0
const K2_FOKUS := Vector2(0.17, 0.74)
const K2_FOKUS_R := Vector2(0.3, 0.33)
const GESCHUETZ := "res://assets/neu/tuerme/gef_stufen.png"   # Geschütztürme der Verteidigung (8 Richtungen × 3 Stufen, 68 px)
## Ein Plateau in die Tiefe (30.11., Paul): Verteidigung und Myriaden-HQ auf EINER gezeichneten Felszunge (vt_berg.png,
## 458 px), die nach hinten rechts in die Ferne läuft – vorn die Verteidigung, am hinteren Ende das HQ auf verbrannter
## Erde; die Myriaden kommen ebenerdig nach vorn. Unten läuft der Fels in einen gemalten Grasrand aus (kein Code-Übergang).
## Beides kleiner und weiter weg als zuvor.
const K2_HQ := Vector3(0.64, 0.44, -2.6)
const K2_HQ_BERG_ANKER := Vector2(0.0, 0.0)   # unbenutzt (kein eigener HQ-Berg mehr)
const K2_HQ_BERG_BREITE := 0.0
const K2_PFAD := [Vector3(0.625, 0.447, -3.3), Vector3(0.6, 0.45, -3.7), Vector3(0.575, 0.452, -3.9)]
const K2_VT := Vector3(0.515, 0.453, -4.0)
## Durchbrecher (unbenutzt, K2_DURCH_MAX 0)
const K2_DURCH := [Vector3(0.52, 0.47, -5.0), Vector3(0.51, 0.482, -5.6), Vector3(0.5, 0.486, -5.8)]
## Plateau-Bild (kurze Zunge, biegt nach rechts ab und fällt leicht): Anker = Ort der Verteidigung (Bildpixel), Breite als
## Bildanteil
const K2_BERG_ANKER := Vector2(165.0, 95.0)
const K2_BERG_BREITE := 0.4
const K2_VT_KLEIN := 0.85      # Verteidigung etwas kleiner (weiter weg)
const K2_VORN_WEITE := 40.0
const K2_DURCH_MAX := 0   # im U-Schlauch keine Durchbrecher
const K2_FIGUR_WEITE := 9.0       # so nah am Ende seines Wegs muss ein Durchbrecher sein, damit die vier Figuren schießen

# „Klippe 2“ (27.11.): Bild bei offener Unterseite – Zoom um einen festen Bildpunkt (Anker, Anteile des Grundbilds; jeder
# Punkt P rückt nach Anker + (P − Anker) · Zoom), scharf bis `kante`
const PRJ_ANKER := Vector2(0.5, 0.35)      # schmale Tafel: Brakk rückt etwas nach links unten
const PRJ_ZOOM := 1.15
const PRJ_KANTE := 0.333
const BREIT_ZOOM := 0.85                   # große Unterseite: Brakks Fuß (KL_BRAKK) klein an den linken Rand …
const BREIT_ZIEL := Vector2(0.04, 0.75)    # … hierhin
const BREIT_KANTE := 0.1

var szene := "ausblick"
var _kl := false             # „klippe“ oder „klippe2“: Kamera, Tal und Dunst der Klippe
var projektion := false
var breit := false
var nacht_ziel := 0.0
var unter_ziel := 0.0
var arm_ziel := 0.0
var hand_leuchten := 0.0
var einfach := false
var post: ShaderMaterial

var kamera: Camera3D
var _kam_pos := KAM_POS
var _kam_blick := KAM_BLICK
var _boden_y := BODEN_Y
var _spiel_y := BODEN_Y      # Höhe, auf der das Hintergrundspiel steht
var _mass := 1.0             # Maßstab des Hintergrundspiels (Verteidigung, Myriaden)
var _trupp := Vector2i(1, 1)  # Myriaden je Trupp (von, bis)
var _takt := Vector2(8.0, 15.0)
var _nacht := 0.0
var _unter := 0.0
var _breit := 0.0
var _zeit := 0.0
var _env: Environment
var _sonne: DirectionalLight3D
var _himmel: ShaderMaterial
var _st := {}
var _figuren: Array = []    # {b, bilder, fuss, phase, flip, regung, art}
var _lichter: Array = []    # [Material, Phase] blinkende Kupferlichter
var _lampen: Array = []     # OmniLight3D, die nachts angehen
var _front_mat: StandardMaterial3D
var _fels_mat: ShaderMaterial
var _strahlen: Array = []   # StandardMaterial3D der Lichtstrahlen (nur Klippe)
var _berge: Array = []      # klippe2: Bergkette (nachts dunkler)
var _wolken: Array = []     # klippe2: ziehende Wolken [Sprite3D, Tempo, Start-x]
var _gluehen: CPUParticles3D   # klippe2: Glühwürmchen im Tal (nachts)
var _anh: Array = []        # Kuppen der Anhöhe (nur Klippe): [Mitte, Radien]
var _bilder := {}
var _regung_in := 3.0
var _hand: Vector3
var _hand_licht: OmniLight3D
var _hand_mat: StandardMaterial3D
var _hand_kugel: MeshInstance3D
var _mini_holo: Sprite3D          # kleines Hologramm über Brakks Konsole (Pose 4) – „was er sieht“
var _konsole_lila: Sprite3D       # die Konsole am Unterarm leuchtet lila statt cyan, solange die Tafel offen ist
var _mini_t := 0.0                # 0..1 aufgeploppt
var _brakk: Dictionary = {}
var _arm := 0.0
var _arm_bilder: Array = []    # Bilder des Arms (Image): Zwischenbild 9 (nur, wenn es von 10 abweicht), Pose 4
var _arm_blatt: Image
var _arm_tex: ImageTexture     # … und die Überblendung dazwischen
var _arm_stand := -1
var _boden_mat: ShaderMaterial
# Hintergrundspiel
var _pfad: Array = []       # Vector3-Punkte vom HQ zur Verteidigung
var _vt: Vector3
var _stellungen: Array = []  # {b, bilder, ort, flip, pause, schuss}
var _gegner: Array = []      # {b, bilder, weg, hp, tot, flip}
var _effekte: Array = []     # {knoten, t, dauer, art}
var _gegner_in := 2.0
var _vt_licht: OmniLight3D
var _plattform: Sprite3D     # klippe2: Plattform als Bild
var _neu_brakk := false      # klippe2: Menü-Brakk (96 px, Pose 4 im Untermenü, Hologramm an der Konsole)
var _tal := false            # klippe2: Tal als Bild (tal.png)
var _ebenen: Array = []      # klippe2: Grund-Ebenen (Verteidigung, HQ) – nachts abgedunkelt
var _tal_mat: StandardMaterial3D
var _tal_mats: Array = []
var _durch: Array = []       # klippe2: Weg der Durchbrecher ab der Verteidigung
var _tuerme: Array = []      # klippe2: Spitzen der Formtürme (Lanzenstrahl)
var _lanze_in := 2.0
var _feuer_in := 0.5         # klippe2: nächster Schuss der vier Figuren auf einen Durchbrecher
var _l_haupt := INF          # klippe2: Länge des Wegs bis zur Verteidigung
var _l_durch := 0.0          # klippe2: Länge des Durchbrecher-Wegs ab der Verteidigung


func _init() -> void:
	var sh := Shader.new()
	sh.code = POST_SHADER
	post = ShaderMaterial.new()
	post.shader = sh


func _ready() -> void:
	_kl = szene == "klippe" or szene == "klippe2"
	if _kl:
		_kam_pos = KL_KAM_POS
		_kam_blick = KL_KAM_BLICK
		_boden_y = KL_BODEN_Y
		_spiel_y = KL_SPIEL_Y
		_mass = KL_VT_GROESSE / VT_GROESSE
		_trupp = Vector2i(1, 3) if szene == "klippe2" else Vector2i(2, 4)
		_takt = Vector2(18.0, 28.0) if szene == "klippe2" else Vector2(6.0, 10.0)
		post.set_shader_parameter("tiefe", 2.4)
		post.set_shader_parameter("fokus", Vector2(0.2, 0.66))
		post.set_shader_parameter("fokus_r", Vector2(0.24, 0.3))
		post.set_shader_parameter("klar", Vector2(0.74, 0.25))
		post.set_shader_parameter("klar_r", Vector2(0.2, 0.09))
		if szene == "klippe2":   # Vorgabe Paul: die Bildmitte bleibt scharf – weich nur der Himmel oben und der Vordergrund unten
			post.set_shader_parameter("tiefe", 0.0)
			post.set_shader_parameter("scharf_oben", 0.27)
			post.set_shader_parameter("oben", 1.3)
			post.set_shader_parameter("scharf_unten", 0.9)
			post.set_shader_parameter("unten", 1.2)
	kamera = Camera3D.new()
	kamera.near = 0.2
	kamera.far = 1600.0   # bei 300 schnitt die Fernebene die Bergkette ab, sobald die Kamera (Phantom) schwenkt
	add_child(kamera)
	kamera.make_current()
	var umwelt := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("0b0e14")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_curve = 1.4
	_env.fog_density = 1.0
	_env.fog_depth_begin = 80.0
	_env.fog_depth_end = 420.0
	if _kl:   # dunstiger: das Tal verschwimmt, die Anhöhe bleibt erkennbar
		_env.fog_depth_curve = 1.0
		_env.fog_density = 0.82
		_env.fog_depth_begin = 18.0
		_env.fog_depth_end = 260.0
	_env.glow_enabled = not einfach
	_env.glow_intensity = 0.6
	_env.glow_bloom = 0.05
	_env.glow_hdr_threshold = 0.9
	umwelt.environment = _env
	add_child(umwelt)
	_sonne = DirectionalLight3D.new()
	_sonne.rotation_degrees = Vector3(-24.0, -125.0, 0.0)
	add_child(_sonne)
	if einfach:
		post.set_shader_parameter("weich", 0.0)
	if szene == "klippe2":
		_baue_klippe2()
	elif _kl:
		_baue_klippe()
	else:
		_baue()
	var l := _pfad_laenge()
	_neuer_gegner(maxf(0.0, l - SCHUSS_WEITE * _mass - 2.5 * _mass))   # gleich etwas zu sehen: eine kurz vor der Verteidigung …
	_neuer_gegner(l * 0.45)                                             # … eine auf halbem Weg
	_weiter(0.0)


func _tex(name: String) -> Texture2D:
	if not _bilder.has(name):
		var pfad := S + name
		if szene == "klippe2" and ResourceLoader.exists(S + "klippe2/" + name):   # eigene Bilder der Ansicht „Klippe 2“
			pfad = S + "klippe2/" + name
		_bilder[name] = load(pfad) if ResourceLoader.exists(pfad) else null
	return _bilder[name]


## Punkt auf der Höhe `y` (Standard: Talboden) unter einer Stelle des Bilds (Anteile 0..1 des 16:9-Bilds), für die feste
## Grundstellung der Kamera.
func am_schirm(s: Vector2, y: float = INF) -> Vector3:
	if is_inf(y):
		y = _boden_y
	var f := (_kam_blick - _kam_pos).normalized()
	var r := f.cross(Vector3.UP).normalized()
	var u := r.cross(f).normalized()
	var th := tan(deg_to_rad(KAM_FOV) / 2.0)
	var d := (f + r * ((s.x * 2.0 - 1.0) * th * 16.0 / 9.0) + u * ((1.0 - s.y * 2.0) * th)).normalized()
	return _kam_pos + d * ((y - _kam_pos.y) / d.y)


## Umkehrung von am_schirm: wo ein Punkt im Bild der Grundstellung liegt (Anteile 0..1).
func _bildpunkt(p: Vector3) -> Vector2:
	var f := (_kam_blick - _kam_pos).normalized()
	var r := f.cross(Vector3.UP).normalized()
	var u := r.cross(f).normalized()
	var th := tan(deg_to_rad(KAM_FOV) / 2.0)
	var d := p - _kam_pos
	var z := maxf(d.dot(f), 0.01)
	return Vector2(d.dot(r) / z / (th * 16.0 / 9.0) * 0.5 + 0.5, 0.5 - d.dot(u) / z / th * 0.5)


## Wo Brakks Handfläche gerade im Bild ist (Anteile 0..1).
func hand_bildpunkt() -> Vector2:
	var g := Vector2(get_viewport().size)
	if g.x <= 0.0 or kamera.is_position_behind(_hand):
		return Vector2(0.4, 0.55)
	return kamera.unproject_position(_hand) / g


## Mitte von Brakks Figur im Bild (Anteile 0..1) – dort wird es im Titelbild zuerst scharf.
func brakk_bildpunkt() -> Vector2:
	var g := Vector2(get_viewport().size)
	if _brakk.is_empty() or g.x <= 0.0:
		return K2_BRAKK - Vector2(0.0, 0.08)
	var b := _brakk["b"] as Sprite3D
	var p: Vector3 = _brakk["fuss"] + Vector3(0, b.pixel_size * float(_brakk["zelle"]) * 0.4, 0)
	if kamera.is_position_behind(p):
		return K2_BRAKK - Vector2(0.0, 0.08)
	return kamera.unproject_position(p) / g


# ------------------------------------------------------------------ Aufbau

func _baue() -> void:
	_himmel_und_berge()
	_boden(-200.0, 260.0, -420.0, 30.0, BODEN_Y)
	# Plattform: Wallblöcke, die vorn links ins Bild ragen und zur Spitze hin flacher werden
	for s: Array in [[-4.0, 0.0, 7.0, 12.0, 2.4], [0.0, 2.0, 7.4, 11.6, 2.4], [2.0, 3.4, 8.0, 11.2, 1.6], [-4.0, -1.0, 4.0, 7.0, 3.2]]:
		_klotz(s[0], s[1], s[2], s[3], BODEN_Y, s[4])
	# Figuren: Füße auf der Wallkrone; der Plasmawerfer rechts schaut nach links, keiner steht vor der Liste
	_brakk = _figur("brakk.png", Vector3(1.3, 2.4, 9.2), 1.2, true, "brakk")
	_figur("truppe_gun.png", Vector3(0.1, 2.4, 9.9), 1.8, false, "truppe")
	_figur("truppe_sni.png", Vector3(-0.9, 2.4, 8.6), 1.8, false, "truppe")
	_figur("truppe_pla.png", Vector3(1.75, 2.4, 9.9), 1.8, true, "truppe")
	_hand_bauen()
	_huegel(HUEGEL)
	_lampe(Vector3(1.0, 3.6, 8.6), Color("ffb070"), 4.0, 0.7)   # Laterne bei der Truppe: nur ein warmer Schein
	_hintergrundspiel()
	_waende_fertig()   # nach der Verteidigung: deren Wälle gehören ins selbe Netz
	_baeume(80, Rect2(4.0, -60.0, 42.0, 68.0), Vector2(1.5, 2.2))
	_blaetter(Vector3(8.0, 3.0, 6.0), Vector3(12.0, 3.0, 8.0), false)
	var f := _partikel(Vector3(-2.5, 3.4, 6.8), Vector3(0.2, 0.1, 0.2), Color(1.6, 0.9, 0.4), 6 if einfach else 14, 1.1, Vector3(0.3, 1.6, 0), 0.05)
	f.gravity = Vector3(0, -2.2, 0)


## Szene „klippe“: Fels unten links mit Erdwall-Krone, Tal tief unten, Verteidigung oben rechts auf einer Anhöhe.
func _baue_klippe() -> void:
	_himmel_und_berge()
	_boden(-200.0, 260.0, -420.0, 30.0, KL_BODEN_Y)
	var fuss := am_schirm(KL_BRAKK, KL_OBEN)
	for s: Array in KL_FELS:
		_fels(fuss.x + s[0], fuss.x + s[1], fuss.z + s[2], fuss.z + s[3], s[4], s[5])
	_klotz(fuss.x - 16.0, fuss.x + 1.4, fuss.z - 6.0, fuss.z + 2.0, 1.6, KL_OBEN)   # Erdwall-Krone (nachts Leuchtstreifen)
	_brakk = _figur("brakk.png", fuss, 1.2, true, "brakk")
	_figur("truppe_gun.png", fuss + Vector3(-1.2, 0, 0.7), 1.8, false, "truppe")
	_figur("truppe_sni.png", fuss + Vector3(-2.2, 0, -0.6), 1.8, false, "truppe")
	_figur("truppe_pla.png", fuss + Vector3(0.45, 0, 0.7), 1.8, true, "truppe")
	_hand_bauen()
	_huegel(KL_HUEGEL)
	_lampe(fuss + Vector3(-0.3, 1.2, -0.6), Color("ffb070"), 4.0, 0.7)
	_anhoehe_bauen(am_schirm(KL_VT, KL_SPIEL_Y))
	_hintergrundspiel()
	_waende_fertig()
	_baeume(170, Rect2(-40.0, -170.0, 150.0, 160.0), Vector2(3.0, 5.0))
	_baum_vorn(fuss + Vector3(-4.0, 4.6 - KL_OBEN, -5.0))
	_strahlen_bauen()
	_blaetter(fuss + Vector3(3.0, 4.0, -1.0), Vector3(8.0, 3.0, 3.0), true)
	var f := _partikel(fuss + Vector3(-3.2, 1.0, -1.0), Vector3(0.2, 0.1, 0.2), Color(1.6, 0.9, 0.4), 6 if einfach else 14, 1.1, Vector3(0.3, 1.6, 0), 0.05)
	f.gravity = Vector3(0, -2.2, 0)


## Szene „klippe2“ (30.11., Paul „Klippe 2 füllen“): Tiefe und Schichtung wie die Klippe, gefüllt – siehe Kopf der Datei.
## Brakk steht vorn an der Brüstung, die Truppen links hinter ihm; rechts von ihm bleibt alles frei (Arm, Hologramm).
func _baue_klippe2() -> void:
	_himmel_und_berge()
	_tal = _tal_bild()
	if _tal:   # Tiefenschärfe: vorn scharf, alles dahinter gleich weich
		post.set_shader_parameter("tiefe", K2_WEICH)
		post.set_shader_parameter("fokus", K2_FOKUS)
		post.set_shader_parameter("fokus_r", K2_FOKUS_R)
		post.set_shader_parameter("klar_r", Vector2(0.001, 0.001))
	if not _tal:
		_boden(-200.0, 260.0, -420.0, 30.0, KL_BODEN_Y)
	var g := K2_GROESSE * K2_FIGUR
	var fuss := am_schirm(K2_BRAKK, KL_OBEN)
	if not _plattform_bild(fuss, 1.2 * g / 32.0):   # Rückfall ohne Bild: Felsvorsprung aus Formen
		for s: Array in KL_FELS:
			_fels(fuss.x + float(s[0]) * K2_GROESSE, fuss.x + float(s[1]) * K2_GROESSE, fuss.z + float(s[2]) * K2_GROESSE,
				fuss.z + float(s[3]) * K2_GROESSE, s[4], s[5])
		_vorsprung(fuss)
	var bt96 := _tex("brakk.png")
	_neu_brakk = bt96 != null and bt96.get_height() >= 96   # Menü-Brakk (96 px, blickt nach rechts – nicht spiegeln)
	if _neu_brakk:   # steht im Gras: Fuß etwas tiefer, kein Tellerschatten, davor ein paar Halme
		_brakk = _figur("brakk.png", fuss + Vector3(0, -0.22, 0.15), 1.2 * g * 1.7, false, "brakk")
	else:
		_brakk = _figur("brakk.png", fuss, 1.2 * g, true, "brakk")
	if not _neu_brakk:   # Vorgabe Paul: die drei Truppen vorerst weg (Menüfiguren kommen später)
		var a := K2_GROESSE * 1.1   # Abstände: die Figuren rücken zusammen (größer, aber auf derselben Plattform)
		_figur("truppe_gun.png", fuss + Vector3(-1.4, 0, -0.5) * a, 1.8 * g, false, "truppe")
		_figur("truppe_pla.png", fuss + Vector3(-2.6, 0, 0.45) * a, 1.8 * g, false, "truppe")
		_figur("truppe_sni.png", fuss + Vector3(-3.7, 0, -0.8) * a, 1.8 * g, false, "truppe")
	_hand_bauen()
	_lampe(fuss + Vector3(-1.6, 1.2, -1.2), Color("ffb070"), 4.0, 0.7)
	if not _tal:
		_terrassen_bauen()
	_kampf2_bauen()
	_waende_fertig()
	_gruppen2()
	_strahlen_bauen()
	if _tal:
		_wolken_bauen()
		_gluehen_bauen(fuss)
	if not _tal:   # ohne die gelben Funken (Paul)
		var f := _partikel(fuss + Vector3(-4.0, 1.0, -1.0), Vector3(0.2, 0.1, 0.2), Color(1.6, 0.9, 0.4), 6 if einfach else 14, 1.1, Vector3(0.3, 1.6, 0), 0.05)
		f.gravity = Vector3(0, -2.2, 0)


## klippe2: der tragende Fels (klippe.png, nur der Felsteil unter dem Geländer) vor der Plattformfront, läuft nach unten aus
## dem Bild. x0..x1 Breite, z Front, oben = Unterkante der Plattform.
func _tragfels(x0: float, x1: float, z: float, oben: float) -> void:
	var tex := _tex("klippe.png")
	if tex == null:
		return
	var r := Rect2(0, 84, tex.get_width(), tex.get_height() - 84)
	var b := Sprite3D.new()
	b.texture = tex
	b.region_enabled = true
	b.region_rect = r
	b.pixel_size = (x1 - x0) / r.size.x
	b.centered = false
	b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	b.double_sided = true
	b.modulate = Color(0.62, 0.6, 0.68)
	b.position = Vector3(x0, oben - r.size.y * b.pixel_size, z)
	add_child(b)


## klippe2: ein Bild als Ebene quer zum Blick, deren Ankerpunkt (Bildpixel) im Bild auf `ort` liegt; die Fläche liegt `schub`
## hinter `ort` (auf dem Sehstrahl, entsprechend größer), damit alles, was auf ihr steht, davor bleibt. px = Weltgröße eines
## Bildpixels bei `ort`.
func _ebene(name: String, ort: Vector3, anker: Vector2, px: float, schub: float) -> Sprite3D:
	var tex := _tex(name)
	if tex == null:
		return null
	var strahl := ort - _kam_pos
	var d := strahl.length()
	var ps := px * (d + schub) / d
	var p := ort + strahl.normalized() * schub
	var b := Sprite3D.new()
	b.texture = tex
	b.pixel_size = ps
	b.centered = false
	b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	b.shaded = false
	b.double_sided = true
	var ba := Basis.looking_at(_kam_blick - _kam_pos, Vector3.UP)
	b.basis = ba
	b.position = p - ba.x * anker.x * ps - ba.y * (float(tex.get_height()) - anker.y) * ps
	add_child(b)
	_ebenen.append(b)
	return b


## klippe2: ziehende Wolken (wolken.png, drei Wolken) weit hinten vor dem Himmel, halb durchsichtig; nachts dunkel.
func _wolken_bauen() -> void:
	var tex := _tex("wolken.png")
	if tex == null:
		return
	var teile := _teile_streifen(tex)
	var vorn := Vector3(_kam_blick.x - _kam_pos.x, 0.0, _kam_blick.z - _kam_pos.z).normalized()
	var rechts := vorn.cross(Vector3.UP).normalized()
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 712
	for i in 5:
		var r: Rect2 = teile[i % teile.size()]
		var w := Sprite3D.new()
		w.texture = tex
		w.region_enabled = true
		w.region_rect = r
		w.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		w.shaded = false
		w.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		w.pixel_size = zufall.randf_range(0.55, 0.9)
		w.modulate = Color(1.0, 0.95, 0.9, zufall.randf_range(0.35, 0.55))
		var x0 := zufall.randf_range(-230.0, 230.0)
		w.position = _kam_pos + vorn * 240.0 + rechts * x0 + Vector3(0, zufall.randf_range(52.0, 78.0), 0)
		add_child(w)
		_wolken.append([w, zufall.randf_range(0.5, 1.2), rechts])


## klippe2: Glühwürmchen im Tal, nur nachts sichtbar (Alpha über _nacht).
func _gluehen_bauen(fuss: Vector3) -> void:
	if einfach:   # ohne Partikel nichts bauen (Amount muss größer als 0 sein)
		return
	_gluehen = _partikel(fuss + Vector3(10.0, 0.5, -8.0), Vector3(16.0, 1.5, 10.0), Color(1.3, 1.6, 0.6, 0.0), 36, 6.0, Vector3(0.2, 0.3, 0.0), 0.14)
	_gluehen.gravity = Vector3.ZERO
	var gm := (_gluehen.mesh as QuadMesh).material as StandardMaterial3D
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_gluehen.emitting = false
	_gluehen.lifetime_randomness = 0.6
	_gluehen.scale_amount_min = 0.5
	_gluehen.scale_amount_max = 1.2


## klippe2: das Tal als Bild (tal.png) auf einer Fläche K2_TAL_WEITE vor der Kamera, quer zum Blick, so groß, dass es im
## Bild der Grundstellung K2_TAL einnimmt; ohne Nebel und Licht (die Farben sind gemalt), nachts abgedunkelt (_tal_mat).
func _tal_bild(name: String = "tal.png", weite: float = K2_TAL_WEITE) -> bool:
	var tex := _tex(name)
	if tex == null:
		return false
	var ba := Basis.looking_at(_kam_blick - _kam_pos, Vector3.UP)
	var h := 2.0 * weite * tan(deg_to_rad(KAM_FOV) / 2.0)
	var w := h * 16.0 / 9.0
	var r := K2_TAL
	var q := QuadMesh.new()
	q.size = Vector2(r.size.x * w, r.size.y * h)
	_tal_mat = StandardMaterial3D.new()
	_tal_mat.albedo_texture = tex
	_tal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tal_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_tal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_tal_mat.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _tal_mat
	mi.basis = ba
	_tal_mats.append(_tal_mat)
	mi.position = _kam_pos - ba.z * weite + ba.x * ((r.position.x + r.size.x / 2.0 - 0.5) * w) \
		- ba.y * ((r.position.y + r.size.y / 2.0 - 0.5) * h)
	add_child(mi)
	if name == "tal.png":   # rechts daneben eine gespiegelte Kopie: füllt die Phantom-Ansicht (Kamera rückt nach links)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = q
		var m2 := _tal_mat.duplicate() as StandardMaterial3D
		m2.uv1_scale = Vector3(-1.0, 1.0, 1.0)   # gespiegelt: nahtlos an der Kante
		m2.uv1_offset = Vector3(1.0, 0.0, 0.0)
		_tal_mats.append(m2)
		mi2.material_override = m2
		mi2.basis = ba
		mi2.position = mi.position + ba.x * (r.size.x * w)
		add_child(mi2)
	return true


## klippe2: ein paar Grashalme vor Brakks Stiefeln (aus plattform.png geschnitten), damit er im Gras steht.
func _halme_vor(fuss: Vector3, g: float) -> void:
	var tex := _tex("plattform.png")
	if tex == null:
		return
	for i in 3:
		var r := Rect2(150 + i * 40, 24, 36, 16)   # Grasbüschel der Plattform-Oberkante (nur die Halme, kein Boden)
		var b := _sprite(tex, r, fuss + Vector3(-0.5 + float(i) * 0.5, -0.2, 0.4), 0.3 * g / 16.0)
		b.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		b.flip_h = i == 1
		b.offset = Vector2(-18.0, 0.0)


## klippe2: Plattform als Bild (plattform.png) – eine Fläche quer zum Blick, etwas hinter den Figuren (auf dem Sehstrahl durch
## Brakks Fuß nach hinten geschoben und entsprechend größer, damit der Ankerpunkt im Bild bleibt). fig_px = Weltgröße eines
## Figurenpixels. false, wenn das Bild fehlt.
func _plattform_bild(fuss: Vector3, fig_px: float) -> bool:
	var tex := _tex("plattform.png")
	if tex == null:
		return false
	var strahl := fuss - _kam_pos
	var d := strahl.length()
	var schub := 2.0 * K2_FIGUR
	var ps := fig_px * K2_PLATT_PIXEL * (d + schub) / d
	var ort := fuss + strahl.normalized() * schub
	var b := Sprite3D.new()
	b.texture = tex
	b.pixel_size = ps
	b.centered = false
	b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	b.shaded = false
	b.double_sided = true
	var ba := Basis.looking_at(_kam_blick - _kam_pos, Vector3.UP)
	b.basis = ba
	var h := float(tex.get_height())
	b.position = ort - ba.x * K2_PLATT_ANKER.x * ps - ba.y * (h - K2_PLATT_ANKER.y) * ps
	add_child(b)
	_plattform = b
	return true


## klippe2 (Rückfall): Plattform als Felsvorsprung – flache Grasdecke auf KL_OBEN, steile zerklüftete Felsseiten bis ins Tal, unregelmäßiger
## Rand; vorn eine niedrige Brüstung aus Wallstücken mit Lücken (Leuchtstreifen der Front).
func _vorsprung(fuss: Vector3) -> void:
	var g := K2_GROESSE
	var v: Array = K2_VORSPRUNG
	var stoff := _fels_stoff().duplicate() as ShaderMaterial
	stoff.set_shader_parameter("zerklueften", 0.25)
	var m := Vector3(fuss.x + float(v[0]) * g, KL_BODEN_Y - 4.0, fuss.z + float(v[1]) * g)
	_tafelberg(m, float(v[2]) * g, float(v[3]) * g, KL_OBEN, 11, stoff, 1.18, 1.0)
	for b: Array in K2_BRUESTUNG:
		_klotz(fuss.x + float(b[0]) * g, fuss.x + float(b[1]) * g, fuss.z + float(K2_BRUESTUNG_Z[0]) * g,
			fuss.z + float(K2_BRUESTUNG_Z[1]) * g, KL_OBEN - 0.3, KL_OBEN + float(b[2]))


## klippe2: Bildrahmen links unten – Sockel eines Formturms und ein Stück Brüstung, nah an der Kamera (Tiefenschärfe macht
## sie weich); nichts davon über Brakk.
func _vordergrund2(fuss: Vector3) -> void:
	var s := fuss + Vector3(-7.2, 0, 4.4)
	_klotz(s.x - 1.4, s.x + 1.4, s.z - 1.4, s.z + 1.4, -12.0, KL_OBEN + 1.6)
	_klotz(s.x - 1.6, s.x + 1.6, s.z - 1.6, s.z + 1.6, KL_OBEN + 1.6, KL_OBEN + 2.0)


## klippe2: Terrassen als Tafelberge wie die Anhöhe der Ansicht „Klippe“ – flache Kuppe, Hang oben steil und unten
## auslaufend (K2_HANG, K2_PROFIL), Rand unregelmäßig (_rand); Fels nur an den steilen Stellen, sonst Gras (FELS_SHADER).
## Kein Stapel aus Scheiben (30.11., Paul).
func _terrassen_bauen() -> void:
	var unten := KL_BODEN_Y - 2.0
	var hang := _fels_stoff().duplicate() as ShaderMaterial
	hang.set_shader_parameter("zerklueften", 0.5)
	hang.set_shader_parameter("gras_ab", 0.62)
	var i := 0
	for t: Array in K2_TERRASSEN:
		var top := float(t[1])
		var m := am_schirm(t[0], top)
		var rx := float(t[2]) * 1.25
		var rz := float(t[3]) * 1.25
		_anh.append([Vector3(m.x, unten, m.z), Vector3(rx, top, rz), K2_HANG, i * 37])
		_tafelberg(Vector3(m.x, unten, m.z), rx, rz, top, i * 37, hang)
		i += 1


## Unregelmäßiger Rand eines Tafelbergs: Faktor auf den Radius je Winkel `w`, nach unten (t → 1) runder.
func _rand(w: float, t: float, saat: int) -> float:
	var s := float(saat)
	var un := 1.0 + 0.09 * sin(w * 3.0 + s) + 0.06 * sin(w * 7.0 + s * 1.7) + 0.04 * sin(w * 11.0 - s * 0.6)
	return lerpf(un, 1.0, 0.5 * t)


## Tafelberg: Kuppe auf Höhe `oben` (Radien rx, rz), Hang bis m.y; Netz aus Ringen, Normalen je Dreieck.
func _tafelberg(m: Vector3, rx: float, rz: float, oben: float, saat: int, stoff: Material, hang: float = K2_HANG,
		profil: float = K2_PROFIL) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	var ringe := 10
	var p: Array = []
	for r in ringe + 1:
		var t := float(r) / ringe
		var y := lerpf(oben, m.y, t)
		var f := 1.0 + (hang - 1.0) * pow(t, profil)
		var ring: Array = []
		for i in n:
			var w := TAU * float(i) / n
			var un := _rand(w, t, saat)
			ring.append(Vector3(m.x + cos(w) * rx * f * un, y, m.z + sin(w) * rz * f * un))
		p.append(ring)
	var mitte := Vector3(m.x, oben, m.z)
	for i in n:
		var j := (i + 1) % n
		_dreieck(st, mitte, p[0][j], p[0][i])
		for r in ringe:
			_dreieck(st, p[r][i], p[r][j], p[r + 1][j])
			_dreieck(st, p[r][i], p[r + 1][j], p[r + 1][i])
	st.index()
	st.generate_normals()   # weiche Normalen: der Shader nimmt sie für den Übergang Gras/Fels
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = stoff
	add_child(mi)


func _dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for v: Vector3 in [a, b, c]:
		st.set_uv(Vector2.ZERO)
		st.add_vertex(v)


## Punkt unter einem Bildpunkt auf der Höhe `p.z`, aber nie unter dem Gelände.
func _k2_ort(p: Vector3) -> Vector3:
	var o := am_schirm(Vector2(p.x, p.y), p.z)
	return Vector3(o.x, maxf(o.y, _auf_boden(o).y), o.z)


## Linie aus Stützpunkten fein unterteilt (etwa ein Feld je Schritt), dem Gelände folgend.
func _k2_linie(stuetzen: Array) -> Array:
	var aus: Array = []
	for i in stuetzen.size() - 1:
		var a: Vector3 = stuetzen[i]
		var b: Vector3 = stuetzen[i + 1]
		var n := maxi(1, ceili(a.distance_to(b)))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			aus.append(Vector3(p.x, maxf(p.y, _auf_boden(p).y), p.z))
	aus.append(stuetzen[stuetzen.size() - 1])
	return aus


## klippe2: HQ, Weg mit zwei Knicken, ausgebaute Verteidigung (vordere Wall-Linie mit Tor und vier Stellungen, dahinter
## zwei Formtürme und eine Batterie), Rauch; der Weg der Durchbrecher führt durchs Tor hinab auf die vordere Terrasse.
func _kampf2_bauen() -> void:
	if _tal:   # HQ größer auf eigenem Grund (hq_grund.png, Myriaden-Lager auf dem Tafelberg)
		var hq_ort := _k2_ort(K2_HQ)
		_hq_fuss = hq_ort
		var m0 := _mass
		_mass *= K2_HQ_GROSS
		var hb := _tex("hq_berg.png")
		if hb != null:
			var tiefe_hq := (hq_ort - _kam_pos).dot((_kam_blick - _kam_pos).normalized())
			var breit_hq := 2.0 * tiefe_hq * tan(deg_to_rad(KAM_FOV) / 2.0) * 16.0 / 9.0
			_ebene("hq_berg.png", hq_ort, K2_HQ_BERG_ANKER, K2_HQ_BERG_BREITE * breit_hq / float(hb.get_width()), 3.0 * _mass)
		_hq_bauen(hq_ort, 1.2)
		_mass = m0
	else:
		_hq_bauen(_k2_ort(K2_HQ), 1.2)
	_vt = _k2_ort(K2_VT)
	var stuetzen: Array = []
	for p: Vector3 in K2_PFAD:
		stuetzen.append(_k2_ort(p))
	stuetzen.append(_vt)
	_pfad = _k2_linie(stuetzen)
	_pfad.pop_back()   # _vt ist der Endpunkt (wie in den anderen Szenen)
	var weiter: Array = [_vt]
	for p: Vector3 in K2_DURCH:
		weiter.append(_k2_ort(p))
	_durch = _k2_linie(weiter)
	_durch.pop_front()
	_l_haupt = _pfad_laenge()
	_l_durch = 0.0
	for i in _durch.size():
		_l_durch += (_vt if i == 0 else _durch[i - 1] as Vector3).distance_to(_durch[i])
	var ganz := _pfad.duplicate()
	ganz.append(_vt)
	if not _tal:   # mit tal.png ist der Weg gemalt
		_weg2(ganz, 2.0 * _mass)   # die Durchbrecher laufen querfeldein
	var g := VT_GROESSE * _mass
	var bt := _tex("vt_berg.png") if _tal else null
	if bt != null:
		var tiefe := (_vt - _kam_pos).dot((_kam_blick - _kam_pos).normalized())
		var breit_welt := 2.0 * tiefe * tan(deg_to_rad(KAM_FOV) / 2.0) * 16.0 / 9.0
		_ebene("vt_berg.png", _vt, K2_BERG_ANKER, K2_BERG_BREITE * breit_welt / float(bt.get_width()), 3.0 * g)
		post.set_shader_parameter("tiefe", 2.0)   # drei Stufen: Klippe scharf, Berg halb (klar), Tal und HQ weich
		post.set_shader_parameter("fokus_r", Vector2(0.36, 0.36))
		post.set_shader_parameter("klar", Vector2(0.585, 0.44))
		post.set_shader_parameter("klar_r", Vector2(0.2, 0.09))
		_tal_bild("tal_vorn.png", K2_VORN_WEITE)   # Vordergrund des Tals vor dem Berg
	if _tal and K2_GRUND_EBENEN:   # eigener Grund unter der Verteidigung (vt_grund.png: Erdterrasse mit Kratern)
		_ebene("vt_grund.png", _vt, K2_VT_GRUND_ANKER, 5.6 * g / 260.0, 3.2 * g)
	var von: Vector3 = _pfad[_pfad.size() - 1]
	var richtung := Vector3(von.x - _vt.x, 0, von.z - _vt.z).normalized()   # zum Feind hin
	var quer := richtung.cross(Vector3.UP).normalized()
	if _tal:   # Raster quer zum Bild, z zur Kamera
		_formation2(g * K2_VT_KLEIN, Vector3(0, 0, -1), Vector3(1, 0, 0))
		if not _pfad_neu.is_empty():   # Weg: vom HQ zum Raster, dann um die Wälle herum
			var neu: Array = [_hq_fuss + Vector3(-2.6 * _mass, 0, 0.3 * _mass)]   # Start links neben dem HQ (treten hervor)
			neu.append_array(_pfad_neu)
			_pfad = _k2_linie(neu)
			_vt = _pfad.pop_back()
			_durch.clear()
			_l_haupt = _pfad_laenge()
			_l_durch = 0.0
	else:
		_formation_alt(g, richtung, quer)
	_vt_licht = OmniLight3D.new()
	_vt_licht.light_color = Color("ffd890")
	_vt_licht.omni_range = 4.0 * g
	_vt_licht.light_energy = 0.0
	_vt_licht.position = _vt + Vector3(0, 1.0, 0)
	add_child(_vt_licht)


## klippe2 mit tal.png (30.11., Paul: Formation wie im Spiel): zusammenhängende Erdwall-Blöcke auf einem Raster in
## S-Form (K2_WAELLE, Rasterfelder x nach rechts, z zur Kamera), um die der Weg der Myriaden herumführt (K2_WEG_RASTER,
## vom HQ rechts hinten kommend, an den Wällen entlang, endet vorn). Auf einzelnen Wällen Stellungen und die beiden
## Geschütze (K2_BESATZUNG). Wenige Schützen, lange Pausen – nur eine Vorschau. Der Weg wird hier in Weltpunkten gesetzt
## (_pfad_neu), _kampf2_bauen übernimmt ihn.
const K2_WAELLE := [Vector2i(3, 0), Vector2i(2, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(3, 2), Vector2i(2, 2), Vector2i(1, 2),
	Vector2i(3, 3), Vector2i(3, 4)]
const K2_BESATZUNG := {Vector2i(2, 0): "vt_stellung_sni.png", Vector2i(1, 1): "vt_stellung_gun.png",
	Vector2i(2, 2): "vt_stellung_pla.png", Vector2i(3, 3): "vt_stellung_gun.png", Vector2i(3, 0): "geschuetz", Vector2i(3, 4): "geschuetz"}
const K2_STRICHE := [[Vector2(2.0, 0.0), 3], [Vector2(2.0, 2.0), 3]]   # Dreierreihen als ein Bild
const K2_WEG_RASTER := [Vector2(5.0, -1.0), Vector2(0.3, -1.0), Vector2(0.3, 5.0), Vector2(2.4, 5.0)]
var _pfad_neu: Array = []
var _hq_fuss: Vector3

func _formation2(g: float, richtung: Vector3, quer: Vector3) -> void:
	if _tex("vt_formation.png") != null:
		_formation_bild(g, richtung, quer)
		return
	var auf_wall := 0.4 * g
	var zelle := 0.92 * g
	var gesch: Texture2D = load(GESCHUETZ) if ResourceLoader.exists(GESCHUETZ) else null
	var o := _vt - quer * 2.2 * zelle + richtung * 3.2 * zelle   # Rasterursprung (Feld 0,0 hinten links)
	var ort := func(r: Vector2) -> Vector3:
		return _auf_boden(o + quer * r.x * zelle - richtung * r.y * zelle * 1.3)   # Reihen weiter auseinander (Bildtiefe)
	# Wälle: zusammenhängende Striche (K2_STRICHE: Mitte, Länge in Feldern → vt_wall_3.png), der Rest einzeln; von hinten
	# nach vorn gezeichnet, dann die Besatzung
	var sortiert := K2_WAELLE.duplicate()
	sortiert.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y)
	var im_strich := {}
	for st3: Array in K2_STRICHE:
		var m: Vector2 = st3[0]
		var n: int = st3[1]
		var c3: Vector3 = ort.call(m)
		_schatten(c3 + Vector3(0, 0, 0), 0.5 * g)
		var tex3 := _tex("vt_wall_%d.png" % n)
		if tex3 != null:
			_bild_breit("vt_wall_%d.png" % n, c3 - Vector3(0, 0.12 * g, 0), float(n) * zelle * 1.02)
		for i in n:
			im_strich[Vector2i(int(m.x - (n - 1) / 2.0 + i), int(m.y))] = true
	for z: Vector2i in sortiert:
		var c: Vector3 = ort.call(Vector2(z))
		if not im_strich.has(z):
			_wall2(c, g)
		if K2_BESATZUNG.has(z):
			var was: String = K2_BESATZUNG[z]
			if was == "geschuetz":
				if gesch != null:
					var zur_kamera := (_kam_pos - c).normalized() * 0.1 * g
					_sprite(gesch, Rect2(2 * 68, 136, 68, 68), c + Vector3(0, auf_wall, 0) + zur_kamera, 0.8 * g / 68.0)
					_tuerme.append(c + Vector3(0, auf_wall + 0.6 * g, 0))
			else:
				var st := _figur(was, c + Vector3(0, auf_wall, 0), 0.77 * g, false, "stellung")
				_stellungen.append({"f": st, "pause": randf_range(2.5, 6.0), "schuss": 0.0})
	_pfad_neu.clear()
	for r: Vector2 in K2_WEG_RASTER:
		_pfad_neu.append(ort.call(r))


## klippe2 (30.11., Paul „als zusammenhängender Strich“): die ganze Wall-Formation ist EIN gezeichnetes Bild
## (vt_formation.png, Z-Form aus verbundenen Blöcken, PixelLab nach dem Wallblock als Vorlage). Es steht als Ebene am
## Rasterort (2, 2); Stellungen und Geschütze werden an Bildpunkten (K2_F_BESATZUNG, Pixel von oben links) auf die Wälle
## gesetzt. Der Weg der Myriaden führt außen herum (K2_WEG_RASTER).
## U-Form (vt_formation.png, 256²): offene Seite rechts unten – durch die Lücke laufen die Myriaden in die Tasche und
## fallen dort. Bildpunkte: Besatzung auf den Wallkronen, Geschütze auf den vorderen Blockenden; Weg der Myriaden
## (K2_F_WEG) ebenfalls als Bildpunkte, von rechts außen durch die Lücke in die Tasche.
const K2_F_ANKER := Vector2(140.0, 120.0)
const K2_F_BREITE := 3.4   # Felder
const K2_F_BESATZUNG := [[Vector2(110.0, 76.0), "vt_stellung_sni.png"], [Vector2(190.0, 80.0), "vt_stellung_gun.png"],
	[Vector2(100.0, 143.0), "vt_stellung_pla.png"], [Vector2(60.0, 126.0), "geschuetz"], [Vector2(212.0, 114.0), "geschuetz"]]
const K2_F_WEG := [Vector2(310.0, 150.0), Vector2(205.0, 168.0), Vector2(166.0, 152.0), Vector2(142.0, 112.0)]

func _formation_bild(g: float, richtung: Vector3, quer: Vector3) -> void:
	var zelle := 0.92 * g
	var o := _vt - quer * 2.2 * zelle + richtung * 3.2 * zelle
	var ort := func(r: Vector2) -> Vector3:
		return _auf_boden(o + quer * r.x * zelle - richtung * r.y * zelle * 1.3)
	var tex := _tex("vt_formation.png")
	var mitte: Vector3 = ort.call(Vector2(2.0, 2.0))
	var ps := K2_F_BREITE * zelle / float(tex.get_width())
	var b := _ebene("vt_formation.png", mitte, K2_F_ANKER, ps, 0.4 * g)
	_ebenen.erase(b)   # nicht wie das Tal abdunkeln, sondern wie die Figuren
	var ba := b.basis
	var h := float(tex.get_height())
	var gesch: Texture2D = load(GESCHUETZ) if ResourceLoader.exists(GESCHUETZ) else null
	for e: Array in K2_F_BESATZUNG:
		var px: Vector2 = e[0]
		var punkt := b.position + ba.x * px.x * b.pixel_size + ba.y * (h - px.y) * b.pixel_size
		punkt += (_kam_pos - punkt).normalized() * 0.3 * g   # vor die Ebene
		var was: String = e[1]
		if was == "geschuetz":
			if gesch != null:
				_sprite(gesch, Rect2(1 * 68, 136, 68, 68), punkt, 0.75 * g / 68.0)   # Rohr nach rechts (zum HQ)
				_tuerme.append(punkt + Vector3(0, 0.6 * g, 0))
		else:
			var st := _figur(was, punkt, 0.72 * g, false, "stellung")
			_stellungen.append({"f": st, "pause": randf_range(2.5, 6.0), "schuss": 0.0})
	_pfad_neu.clear()
	for wp: Vector2 in K2_F_WEG:
		var punkt := b.position + ba.x * wp.x * b.pixel_size + ba.y * (h - wp.y) * b.pixel_size
		_pfad_neu.append(punkt + (_kam_pos - punkt).normalized() * 0.3 * g)


## klippe2: ein Erdwall-Stück (vt_wall.png) mit Schatten an Ort c.
func _wall2(c: Vector3, g: float) -> void:
	_schatten(c, 0.5 * g)
	_bild_breit("vt_wall.png", c - Vector3(0, 0.12 * g, 0), 0.92 * g)


## Klippe/Klippe 2 ohne Tal-Bild: die bisherige Formation (zwei Wälle je Seite, Tor, zwei Formtürme, Batterie).
func _formation_alt(g: float, richtung: Vector3, quer: Vector3) -> void:
	var linie := _vt + richtung * 0.9 * g
	for k: int in [-2, -1, 1, 2]:
		var c := _auf_boden(linie + quer * (float(k) * 1.0 * g + signf(k) * 0.15 * g))
		_silhouette(c, 0.95 * g, 0.6 * g, 0.55 * g)
		var art: String = ["vt_stellung_gun.png", "vt_stellung_sni.png", "vt_stellung_pla.png"][posmod(k + 2, 3)]
		var s := _figur(art, c + Vector3(0, 0.55 * g, 0), 0.8 * g, richtung.x < 0.0, "stellung")
		_stellungen.append({"f": s, "pause": randf_range(0.2, 0.9), "schuss": 0.0})
	var tor := _auf_boden(linie)
	for sei: float in [-1.0, 1.0]:
		_silhouette(tor + quer * sei * 0.5 * g, 0.28 * g, 0.7 * g, 1.05 * g)
	_silhouette(tor + Vector3(0, 0.85 * g, 0), 1.3 * g, 0.7 * g, 0.22 * g)
	var hinten := _vt - richtung * 0.9 * g
	for sei: float in [-1.0, 1.0]:
		var turm := _auf_boden(hinten + quer * sei * 2.2 * g)
		_silhouette(turm, 0.9 * g, 0.9 * g, 1.1 * g)
		_bild_breit("vt_turm.png", turm + Vector3(0, 1.1 * g, 0), 1.1 * g)
		_tuerme.append(turm + Vector3(0, 2.0 * g, 0))
		var rauch := _partikel(turm + Vector3(0, 2.4 * g, 0), Vector3(0.3, 0.2, 0.3) * g, Color(0.3, 0.29, 0.3, 0.55), 6 if einfach else 12, 6.0, Vector3(0.25, 1.3, 0) * g, 0.8 * g)
		rauch.scale_amount_min = 0.7
		rauch.scale_amount_max = 2.2
		_rauch_weich(rauch)
	var bat := _auf_boden(hinten + quer * 0.95 * g - richtung * 0.3 * g)
	_silhouette(bat, 1.9 * g, 0.6 * g, 0.4 * g)
	for i in 3:
		var s := _figur("vt_stellung_pla.png", bat + quer * (float(i) - 1.0) * 0.6 * g + Vector3(0, 0.4 * g, 0), 0.7 * g, richtung.x < 0.0, "stellung")
		_stellungen.append({"f": s, "pause": randf_range(0.4, 1.4), "schuss": 0.0})


## klippe2: Weg aus weg.png – ein Band entlang der Punkte, das Bild senkrecht gekachelt (längs des Wegs).
func _weg2(punkte: Array, breite: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex("weg.png")
	mat.albedo_color = Color(0.9, 0.88, 0.86)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.texture_repeat = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := 0.0
	for i in punkte.size() - 1:
		var a: Vector3 = punkte[i]
		var b: Vector3 = punkte[i + 1]
		var q := (b - a).cross(Vector3.UP).normalized() * breite * 0.5
		var l := a.distance_to(b) / breite
		var e := [a - q, a + q, b + q, b - q]
		var uv := [Vector2(0, v), Vector2(1, v), Vector2(1, v + l), Vector2(0, v + l)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[k])
			st.add_vertex(e[k] + Vector3(0, 0.08, 0))
		v += l
	var wm := MeshInstance3D.new()
	wm.mesh = st.commit()
	wm.material_override = mat
	add_child(wm)


## Bilder eines Streifens, an leeren Spalten getrennt (Bäume, Felsen verschieden breit).
func _teile_streifen(tex: Texture2D) -> Array:
	var b := tex.get_image()
	if b.is_compressed():
		b.decompress()
	var aus: Array = []
	var start := -1
	for x in b.get_width() + 1:
		var voll := false
		if x < b.get_width():
			for y in b.get_height():
				if b.get_pixel(x, y).a > 0.1:
					voll = true
					break
		if voll and start < 0:
			start = x
		elif not voll and start >= 0:
			aus.append(Rect2(start, 0, x - start, b.get_height()))
			start = -1
	return aus


## klippe2: Baum- und Felsgruppen in drei Tiefen (hinten 0,5×, Mitte 1×, vorn 1,5×) auf den Terrassen und im Tal;
## Weg, Verteidigung und Plattform bleiben frei.
func _gruppen2() -> void:
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 3011
	var bt := _tex("baeume.png")
	var ft := _tex("felsen.png")
	var baeume := _teile_streifen(bt)
	var felsen := _teile_streifen(ft)
	var frei := _pfad.duplicate()
	frei.append(_vt)
	frei.append_array(_durch)
	var um_brakk := Rect2(0.12, 0.38, 0.28, 0.4)   # Bildbereich um Brakk und seinen Arm bleibt frei
	var orte: Array = []   # [Mitte, Anzahl]
	for t: Array in _anh:   # Gruppen auf den Terrassen
		var m: Vector3 = t[0]
		var r: Vector3 = t[1]
		for i in int(clampf(r.x * r.z / 60.0, 2.0, 9.0)):
			var w := zufall.randf() * TAU
			var d := sqrt(zufall.randf()) * 0.85
			orte.append([Vector3(m.x + cos(w) * d * r.x, r.y, m.z + sin(w) * d * r.z), zufall.randi_range(3, 6)])
	var zunge := Rect2(0.38, 0.3, 0.42, 0.3)   # klippe2 mit Tal: Zunge und HQ bleiben frei
	# mit Tal nur noch wenige, kleine Haine auf dem ebenen Talboden (0,30–0,60 Bildhöhe); die gemalten
	# Terrassen unten rechts bleiben frei – dort schwebten die Bäume auf den Felswänden.
	for i in (14 if _tal else 40):   # Gruppen im Tal (nur, wo man den Boden sieht)
		var sp := Vector2(zufall.randf_range(0.28, 1.0), zufall.randf_range(0.3 if _tal else 0.42, 0.6 if _tal else 0.98))
		if _tal and (zunge.has_point(sp) or (sp.y < 0.42 and sp.x > 0.9) or (sp.x < 0.42 and sp.y > 0.6)):
			continue
		var p := am_schirm(sp)
		if _auf_boden(p).y <= _boden_y + 0.01:
			orte.append([p, zufall.randi_range(3 if _tal else 3, 5 if _tal else 7)])
	for o: Array in orte:
		var mitte: Vector3 = o[0]
		var tiefe := (mitte - _kam_pos).length()
		var mass := 0.5 if tiefe > 110.0 else (1.0 if tiefe > 55.0 else 1.5)
		for k in int(o[1]):
			var p := _auf_boden(mitte + Vector3(zufall.randf_range(-3.0, 3.0), 0, zufall.randf_range(-2.0, 2.0)) * mass * 1.6)
			var nah := um_brakk.has_point(_bildpunkt(p))
			for q: Vector3 in frei:
				if Vector2(p.x - q.x, p.z - q.z).length() < 3.2 * _mass:
					nah = true
					break
			if nah:
				continue
			var fels := zufall.randf() < (0.1 if _tal else 0.22)
			var teile: Array = felsen if fels else baeume
			var r: Rect2 = teile[zufall.randi() % teile.size()]
			var hoch := (zufall.randf_range(1.2, 1.8) if fels else zufall.randf_range(3.0, 4.4)) * mass
			var b := _sprite(ft if fels else bt, r, p, hoch / r.size.y)
			b.modulate = (Color(1.15, 1.25, 1.05) if _tal else Color(1.25, 1.3, 1.2)) if fels else Color(1.7, 1.85, 1.6)   # die reduzierten Bilder sind sehr dunkel
			b.flip_h = zufall.randf() < 0.5


## Klippe: die Anhöhe der Verteidigung aus Tafelbergen (gemalter Boden, flache Kuppe, steile Hänge).
func _anhoehe_bauen(vt: Vector3) -> void:
	var unten := KL_BODEN_Y - 2.0
	for a: Array in KL_ANHOEHE:
		var oben := float(a[4])
		var m := Vector3(vt.x + float(a[0]), unten, vt.z + float(a[1]))
		_anh.append([m, Vector3(float(a[2]), oben, float(a[3]))])
		var k := MeshInstance3D.new()
		var berg := CylinderMesh.new()
		berg.top_radius = 1.0
		berg.bottom_radius = KL_HANG
		berg.height = 1.0
		berg.radial_segments = 48
		berg.rings = 3
		k.mesh = berg
		k.material_override = _boden_mat
		k.position = Vector3(m.x, (unten + oben) / 2.0, m.z)
		k.scale = Vector3(float(a[2]), oben - unten, float(a[3]))
		add_child(k)


## Höhe der Anhöhe unter einem Punkt (Klippe: Kuppe flach, Hang linear); in „Ausblick“ bleibt der Punkt, wie er ist.
func _auf_boden(p: Vector3) -> Vector3:
	if _anh.is_empty():
		return p
	var y := _boden_y
	for a: Array in _anh:
		var m: Vector3 = a[0]
		var r: Vector3 = a[1]
		var dx := (p.x - m.x) / r.x
		var dz := (p.z - m.z) / r.z
		var d := Vector2(dx, dz).length()
		if a.size() > 2:   # klippe2: Tafelberg mit Profil und unregelmäßigem Rand (_tafelberg)
			var hang: float = a[2]
			var w := atan2(dz, dx)
			var t := pow(clampf((d - 1.0) / (hang - 1.0), 0.0, 1.0), 1.0 / K2_PROFIL)
			d /= _rand(w, t, int(a[3]))
			t = pow(clampf((d - 1.0) / (hang - 1.0), 0.0, 1.0), 1.0 / K2_PROFIL)
			if d <= hang:
				y = maxf(y, lerpf(r.y, m.y, t))
		elif d <= KL_HANG:
			y = maxf(y, lerpf(r.y, m.y, clampf((d - 1.0) / (KL_HANG - 1.0), 0.0, 1.0)))
	return Vector3(p.x, y, p.z)


## Zerklüfteter Fels: Quader mit unterteilten Flächen; FELS_SHADER schiebt die Punkte nach einem Rauschen (gleiche Punkte
## an den Kanten bewegen sich gleich – keine Risse).
func _fels(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var dx := Vector3(x1 - x0, 0, 0)
	var dy := Vector3(0, y1 - y0, 0)
	var dz := Vector3(0, 0, z1 - z0)
	_fels_flaeche(Vector3(x0, y1, z0), dx, dz, Vector3.UP)
	_fels_flaeche(Vector3(x0, y0, z1), dx, dy, Vector3.BACK)
	_fels_flaeche(Vector3(x0, y0, z0), dx, dy, Vector3.FORWARD)
	_fels_flaeche(Vector3(x0, y0, z0), dz, dy, Vector3.LEFT)
	_fels_flaeche(Vector3(x1, y0, z0), dz, dy, Vector3.RIGHT)


func _fels_flaeche(o: Vector3, a: Vector3, b: Vector3, n: Vector3) -> void:
	if not _st.has("fels"):
		var neu := SurfaceTool.new()
		neu.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st["fels"] = neu
	var st: SurfaceTool = _st["fels"]
	var na := maxi(1, ceili(a.length() / 1.1))
	var nb := maxi(1, ceili(b.length() / 1.1))
	for i in na:
		for k in nb:
			var e := [o + a * (float(i) / na) + b * (float(k) / nb), o + a * (float(i + 1) / na) + b * (float(k) / nb),
				o + a * (float(i + 1) / na) + b * (float(k + 1) / nb), o + a * (float(i) / na) + b * (float(k + 1) / nb)]
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(e[j])


## Handschuh: Licht und kleine Leuchtkugel an Brakks Handfläche (Hologramm-Tafeln).
func _hand_bauen() -> void:
	_hand = _hand_ort()
	_hand_licht = OmniLight3D.new()
	_hand_licht.light_color = Color("b07cff")
	_hand_licht.omni_range = 2.5
	_hand_licht.light_energy = 0.0
	_hand_licht.position = _hand
	add_child(_hand_licht)
	var hm := MeshInstance3D.new()
	var hk := SphereMesh.new()
	hk.radius = 0.06
	hk.height = 0.12
	hm.mesh = hk
	_hand_mat = StandardMaterial3D.new()
	_hand_mat.albedo_color = Color("c9a2ff")
	_hand_mat.emission_enabled = true
	_hand_mat.emission = Color("b07cff")
	_hand_mat.emission_energy_multiplier = 0.0
	_hand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hand_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.material_override = _hand_mat
	hm.position = _hand
	add_child(hm)
	_hand_kugel = hm
	if _neu_brakk:
		_hand_kugel.visible = false   # kein lila Punkt mehr; stattdessen Konsole + Mini-Hologramm
		var h := 1.2 * K2_GROESSE * K2_FIGUR * 1.7
		var px := h / 96.0   # ein Figurenpixel
		# kein aufgesetzter Block – die cyanfarbenen Pixel der Konsole aus Brakks eigenem Bild, lila umgefärbt,
		# liegen deckungsgleich über der Figur (gleiche Größe, gleicher Versatz)
		var bs := _brakk["b"] as Sprite3D
		_konsole_lila = _sprite(_konsole_bild(), Rect2(0, 0, 96, 96), _brakk["fuss"], bs.pixel_size)
		_konsole_lila.offset = bs.offset
		_konsole_lila.modulate = Color(1, 1, 1, 0)
		_konsole_lila.render_priority = 3
		_mini_holo = _sprite(_mini_bild(26, 16, false), Rect2(0, 0, 26, 16), _hand, px)
		_mini_holo.offset = Vector2(5.0, 10.0)   # ragt rechts über die Konsole hinaus, schwebt darüber
		_mini_holo.modulate = Color(1, 1, 1, 0)
		_mini_holo.render_priority = 3


## Blätter (Klippe: dazu orange Herbstblätter vom Baum), die quer durchs Bild wehen.
func _blaetter(ort: Vector3, kasten: Vector3, herbst: bool) -> void:
	var p := _partikel(ort, kasten, Color.WHITE, 20 if einfach else 46, 7.0, Vector3(0.9, -0.15, 0.1), 0.066)
	p.gravity = Vector3(0, -0.04, 0)
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	var g := Gradient.new()
	if herbst:
		g.colors = PackedColorArray([Color("d0702a"), Color("e8a040"), Color("9a7a3a"), Color("c04a2a")])
	else:
		g.colors = PackedColorArray([Color("6d8f3a"), Color("9a7a3a"), Color("5b6f2e"), Color("b08a4a")])
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	p.color_initial_ramp = g


## HQ, Pfad, Verteidigung (ohne Gegner – die kommen in _gegner_weiter).
func _hintergrundspiel() -> void:
	var klippe := szene == "klippe"
	_pfad.clear()
	if klippe:   # Verteidigung am Bildpunkt, HQ und Pfad relativ dazu auf der Anhöhe
		_vt = _auf_boden(am_schirm(KL_VT, KL_SPIEL_Y))
		for s: Vector2 in KL_PFAD:
			_pfad.append(_auf_boden(_vt + Vector3(s.x, 0, s.y)))
	else:
		_vt = am_schirm(VT_SCHIRM, _spiel_y)
		for s: Vector2 in PFAD_SCHIRM:
			_pfad.append(am_schirm(s, _spiel_y))
	_hq_bauen(_auf_boden(_vt + Vector3(KL_HQ.x, 0, KL_HQ.y)) if klippe else am_schirm(HQ_SCHIRM, _spiel_y), 3.6)
	# Pfad als Erdstreifen
	var weg := StandardMaterial3D.new()
	weg.albedo_color = Color("7a6040")
	weg.roughness = 1.0
	weg.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punkte := _pfad.duplicate()
	punkte.append(_vt)
	for i in punkte.size() - 1:
		var a: Vector3 = punkte[i]
		var b: Vector3 = punkte[i + 1]
		var q := (b - a).cross(Vector3.UP).normalized() * 0.8 * _mass
		var e := [a - q, a + q, b + q, b - q]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(e[k] + Vector3(0, 0.06, 0))
	var wm := MeshInstance3D.new()
	wm.mesh = st.commit()
	wm.material_override = weg
	add_child(wm)
	# Verteidigung: Erdwälle quer zum Weg (Ausblick 3, Klippe 5), dahinter Formtürme; auf den Wällen die Stellungen
	var von: Vector3 = _pfad[_pfad.size() - 1]
	var richtung := Vector3(von.x - _vt.x, 0, von.z - _vt.z).normalized()   # zum Feind hin
	var quer := richtung.cross(Vector3.UP).normalized()
	var g := VT_GROESSE * _mass
	var mitte := _vt - richtung * 0.6 * g
	var n := 2 if klippe else 1
	for k in range(-n, n + 1):   # Wälle quer zum Weg, leicht versetzt (frei gesetzt, kein Raster)
		var c: Vector3 = _auf_boden(mitte + quer * (k * 1.05 * g) + richtung * (0.25 * g * float(k * k)) * (-1.0 if k < 0 else 1.0) * (0.5 if n > 1 else 1.0))
		_silhouette(c, 0.95 * g, 0.7 * g, 0.55 * g)
		var art: String = ["vt_stellung_gun.png", "vt_stellung_sni.png", "vt_stellung_pla.png"][posmod(k + 1, 3)]
		var s := _figur(art, c + Vector3(0, 0.55 * g, 0), 0.8 * g, richtung.x < 0.0, "stellung")
		_stellungen.append({"f": s, "pause": randf_range(0.2, 0.9), "schuss": 0.0})
	for seite: float in ([1.0, -1.0] if klippe else [1.0]):   # Formtürme: hoher Wall, oben der Turm
		var turm := _auf_boden(mitte - richtung * 1.3 * g + quer * (1.6 + float(n - 1) * 1.1) * g * seite)
		_silhouette(turm, 0.9 * g, 0.9 * g, 1.1 * g)
		_bild_breit("vt_turm.png", turm + Vector3(0, 1.1 * g, 0), 1.1 * g)
	_vt_licht = OmniLight3D.new()
	_vt_licht.light_color = Color("ffd890")
	_vt_licht.omni_range = 4.0 * g
	_vt_licht.light_energy = 0.0
	_vt_licht.position = mitte + Vector3(0, 1.0, 0)
	add_child(_vt_licht)


## Myriaden-HQ mit Kupferlichtern (auf der Höhe `licht` × Maßstab), warmem Schein und Rauch.
func _hq_bauen(hq_ort: Vector3, licht: float) -> Sprite3D:
	var hq := _bild_breit("hq.png", hq_ort, 7.0 * _mass)
	if _tal:   # Menü-HQ (30.11.): blickt nach links zur Verteidigung, kein Lichterkranz, keine Lampe
		hq.flip_h = true
	else:
		_kupferlichter(hq.position + Vector3(0, licht, 0.5) * _mass, 3.6 * _mass)
		_lampe(hq.position + Vector3(0.0, 3.0, 3.0) * _mass, Color("ff9a4a"), 12.0 * _mass)
	var rauch := _partikel(hq.position + Vector3(0, 6.0, 0) * _mass, Vector3(1.0, 0.2, 0.5) * _mass, Color(0.45, 0.42, 0.42, 0.7), 8 if einfach else 16, 5.0, Vector3(0.3, 1.1, 0) * _mass, 0.9 * _mass)
	rauch.gravity = Vector3(0.05, 0.05, 0)
	rauch.scale_amount_min = 0.6
	rauch.scale_amount_max = 1.6
	((rauch.mesh as QuadMesh).material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if szene == "klippe2":
		_rauch_weich(rauch)
	return hq


## klippe2: Rauch als weiche, runde Wolken statt Quadrate.
func _rauch_weich(rauch: CPUParticles3D) -> void:
	var m := (rauch.mesh as QuadMesh).material as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var verlauf := Gradient.new()
	verlauf.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = verlauf
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	m.albedo_texture = tex


func _himmel_und_berge() -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(520, 190)
	q.mesh = qm
	var sh := Shader.new()
	sh.code = HIMMEL_SHADER
	_himmel = ShaderMaterial.new()
	_himmel.shader = sh
	var rauschen := NoiseTexture2D.new()
	rauschen.width = 256
	rauschen.height = 128
	rauschen.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	rauschen.noise = fn
	_himmel.set_shader_parameter("rauschen", rauschen)
	_himmel.set_shader_parameter("abend", _tex("himmel_abend.png"))
	_himmel.set_shader_parameter("nacht_bild", _tex("himmel_nacht.png"))
	q.material_override = _himmel
	# Himmel: große Fläche quer zur Blickrichtung, weit hinter den Bergen (deckt auch die Bildränder)
	var vorn := Vector3(_kam_blick.x - _kam_pos.x, 0.0, _kam_blick.z - _kam_pos.z).normalized()
	var fuss := am_schirm(BERGE_SCHIRM)
	if _kl:   # Berge weit hinter der Anhöhe, Fuß auf dem Talboden
		fuss = Vector3(_kam_pos.x, _boden_y, _kam_pos.z) + vorn * 200.0
	if szene == "klippe2":   # Himmel als Bild, fest zur Grundstellung der Kamera ausgerichtet (Seitenverhältnis bleibt)
		var f := (_kam_blick - _kam_pos).normalized()
		var r := f.cross(Vector3.UP).normalized()
		var th := tan(deg_to_rad(KAM_FOV) / 2.0) * 1.25   # Rand für den Zoom der Unterseiten
		_himmel.set_shader_parameter("bild", true)
		_himmel.set_shader_parameter("vorn_r", f)
		_himmel.set_shader_parameter("rechts_r", r)
		_himmel.set_shader_parameter("oben_r", r.cross(f).normalized())
		_himmel.set_shader_parameter("halb", Vector2(th * 16.0 / 9.0, th))
		var waag := Vector3(f.x, 0.0, f.z).normalized()
		_himmel.set_shader_parameter("horizont", waag.dot(r.cross(f).normalized()) / waag.dot(f))
		_himmel.set_shader_parameter("abend_bild", _tex("himmel_abend.png"))
		_himmel.set_shader_parameter("nacht_tafel", _tex("himmel_nacht.png"))
	qm.size = Vector2(1100, 420)
	q.position = _kam_pos + vorn * 280.0 + Vector3(0, 40.0, 0)
	add_child(q)
	q.look_at(_kam_pos + Vector3(0, 40.0, 0), Vector3.UP)
	q.rotate_object_local(Vector3.UP, PI)
	# Berge: zwei Lagen zu je fünf Bildern, die hintere blasser; Fuß auf der Linie BERGE_SCHIRM, über die ganze Breite
	var tex := _tex("berge.png")
	if szene == "klippe2" and tex.get_width() >= 700:   # eine breite Bergkette, zwei Lagen (hinten blass, vorn versetzt)
		for i in 2:
			var b := Sprite3D.new()
			b.texture = tex
			b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			b.shaded = false
			b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			b.centered = false
			var breite := (520.0 if i == 0 else 400.0) * float(tex.get_width()) / 768.0   # Bild 3× breit (gespiegelte Ränder); hinten breiter
			b.pixel_size = breite / float(tex.get_width())
			b.offset = Vector2(-tex.get_width() / 2.0, -_leer_unten(tex, Rect2(Vector2.ZERO, tex.get_size())) - 2.0)
			b.position = fuss + vorn.cross(Vector3.UP).normalized() * (20.0 if i == 0 else 70.0) + vorn * (40.0 if i == 0 else 2.0) + Vector3(0, 2.0 if i == 0 else -4.0, 0)
			b.modulate = Color(0.72, 0.74, 0.86) if i == 0 else Color(0.92, 0.9, 0.98)
			b.flip_h = i == 1
			b.render_priority = -2 + i
			# die Bildebene steht quer zur Blickrichtung (wie der Himmel). Vorher lag sie in der Welt-XY-Ebene,
			# lief nach rechts schräg hinter die Himmelsfläche und wurde dort verdeckt – das war das „Abbrechen“.
			b.basis = Basis.looking_at(vorn, Vector3.UP)
			_berge.append(b)
			add_child(b)
			# rechts hörte die Kette auf – je Lage eine gespiegelte Fortsetzung direkt anschließend (Ränder sind gespiegelt, kein Sprung)
			var f := b.duplicate() as Sprite3D
			f.position = b.position + vorn.cross(Vector3.UP).normalized() * (breite * 0.985)
			f.flip_h = not b.flip_h
			_berge.append(f)
			add_child(f)
		return
	for i in 2:
		for k in range(-2, 3):
			var b := Sprite3D.new()
			b.texture = tex
			b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			b.shaded = false
			b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			b.centered = false
			var breite := (80.0 if i == 0 else 110.0) * (1.6 if szene == "klippe2" else 1.0)
			b.pixel_size = breite / float(tex.get_width())
			b.offset = Vector2(-tex.get_width() / 2.0, -_leer_unten(tex, Rect2(Vector2.ZERO, tex.get_size())) - 3.0)
			b.position = fuss + vorn.cross(Vector3.UP).normalized() * (k * breite * 0.9 + i * 25.0) + vorn * (2.0 + 28.0 * i)
			b.modulate = Color(0.78, 0.8, 0.9) if i == 0 else Color(0.6, 0.64, 0.78)
			if szene == "klippe2":   # hinten das Bild, davor eine dunklere Kopie leicht versetzt
				b.modulate = Color(0.5, 0.56, 0.7) if i == 0 else Color(0.95, 0.95, 1.0)
			b.flip_h = (k + i) % 2 == 1
			b.render_priority = -2 + i
			add_child(b)


## Boden als gemalte Fläche: das Bodenbild groß gezogen und mit weichen Farbflecken überlagert – kein Kachelraster.
func _boden(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	if _boden_mat == null:
		var sh := Shader.new()
		sh.code = BODEN_SHADER
		_boden_mat = ShaderMaterial.new()
		_boden_mat.shader = sh
		_boden_mat.set_shader_parameter("boden", _tex("boden.png"))
		_boden_mat.set_shader_parameter("flecken", _flecken())
		var bb := _tex("boden.png")
		if bb != null:
			_boden_mat.set_shader_parameter("mass", 14.0 / float(bb.get_width()))   # 14 Pixel je Feld, egal wie groß das Bild ist
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(e[i].x, e[i].z))
		st.add_vertex(e[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _boden_mat
	add_child(mi)


func _flecken() -> NoiseTexture2D:
	var flecken := NoiseTexture2D.new()
	flecken.width = 256
	flecken.height = 256
	flecken.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.01
	fn.fractal_octaves = 3
	flecken.noise = fn
	return flecken


## Frei gesetzte Hügel im Tal (flache Kuppen mit demselben gemalten Boden).
func _huegel(liste: Array) -> void:
	for h: Array in liste:
		var m := MeshInstance3D.new()
		var k := SphereMesh.new()
		k.radius = 1.0
		k.height = 2.0
		k.radial_segments = 24
		k.rings = 12
		m.mesh = k
		m.material_override = _boden_mat
		var ort := am_schirm(Vector2(h[0], h[1]))
		m.position = ort
		m.scale = Vector3(float(h[2]), float(h[3]), float(h[2]) * 0.7)
		add_child(m)


## Wall der Hintergrund-Verteidigung als Silhouette: dunkler Block mit schmaler Leuchtkante (nachts heller).
var _kanten: Array = []

func _silhouette(c: Vector3, breite: float, tiefe: float, hoehe: float) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(breite, hoehe, tiefe)
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.17, 0.19, 0.25)
	mat.roughness = 1.0
	m.material_override = mat
	m.position = c + Vector3(0, hoehe / 2.0, 0)
	add_child(m)
	var k := MeshInstance3D.new()
	var kb := BoxMesh.new()
	kb.size = Vector3(breite * 1.01, hoehe * 0.12, tiefe * 1.01)
	k.mesh = kb
	var km := StandardMaterial3D.new()
	km.albedo_color = Color("3fb8d8")
	km.emission_enabled = true
	km.emission = Color("7fe0ff")
	km.emission_energy_multiplier = 0.2
	k.material_override = km
	k.position = c + Vector3(0, hoehe * 0.8, 0)
	add_child(k)
	_kanten.append(km)


## Bild für Konsole (lila Leuchtpixel) bzw. Mini-Hologramm (Rahmen, drei Zeilen, Abtastzeilen) – gezeichnet in Figurenpixeln.
func _mini_bild(w: int, h: int, konsole: bool) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var lila := Color("8a5cff")
	var hell := Color("e2d0ff")
	if konsole:
		img.fill(Color(lila, 0.9))
		img.set_pixel(w / 2, h / 2, hell)
		img.set_pixel(w / 2 - 1, h / 2, Color(hell, 0.8))
		img.set_pixel(w / 2 + 1, h / 2, Color(hell, 0.8))
	else:
		for y in h:
			for x in w:
				var rand := x == 0 or y == 0 or x == w - 1 or y == h - 1
				var c := Color(lila, 0.5 if y % 2 == 0 else 0.36)
				if rand:
					c = Color(hell, 0.85)
				elif (y == 4 or y == 8 or y == 12) and x >= 3 and x <= (w - 4 if y != 12 else w - 9):
					c = Color("c8f4ff")
				img.set_pixel(x, y, c)
		# Haltepunkte an den Ecken
		for e: Vector2i in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
			img.set_pixel(e.x, e.y, Color.WHITE)
	return ImageTexture.create_from_image(img)


## Konsole lila – nimmt Bild 10 (Pose 4) aus brakk.png und behält nur die Cyan-Pixel am Unterarm, lila gefärbt.
func _konsole_bild() -> ImageTexture:
	var quelle := _tex("brakk.png").get_image()
	if quelle.is_compressed():
		quelle.decompress()
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in range(28, 42):
		for x in range(55, 68):
			var c := quelle.get_pixel(10 * 96 + x, y)
			if c.a > 0.5 and c.b > 0.55 and c.r < 0.5 and c.b > c.r + 0.2:
				var hell := (c.r + c.g + c.b) / 3.0
				img.set_pixel(x, y, Color("8a5cff").lerp(Color("f0e4ff"), clampf((hell - 0.45) * 2.2, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## Bildpunkt (0..1) des Mini-Hologramms – von dort wächst die große Tafel.
func holo_bildpunkt() -> Vector2:
	if _mini_holo == null:
		return hand_bildpunkt()
	var g := Vector2(get_viewport().size)
	var h := 1.2 * K2_GROESSE * K2_FIGUR * 1.7
	var rechts := (_kam_blick - _kam_pos).cross(Vector3.UP).normalized()
	var m := _hand + rechts * (18.0 / 96.0 * h) + Vector3(0, 18.0 / 96.0 * h, 0)
	if g.x <= 0.0 or kamera.is_position_behind(m):
		return Vector2(0.4, 0.55)
	return kamera.unproject_position(m) / g


func _hand_ort() -> Vector3:
	var fuss: Vector3 = _brakk.get("fuss", Vector3.ZERO)
	var rechts := (_kam_blick - _kam_pos).cross(Vector3.UP).normalized()
	if _neu_brakk:   # Konsole am Unterarm in Pose 4 (Bild 10: Pixel 60/35 in der 96er-Zelle, Füße bei 87)
		var h := 1.2 * K2_GROESSE * K2_FIGUR * 1.7
		return fuss + rechts * (12.0 / 96.0 * h) + Vector3(0, 52.0 / 96.0 * h, 0.1)
	return fuss + rechts * lerpf(0.28, 0.42, _arm) + Vector3(0, lerpf(0.5, 0.78, _arm) * 1.2, 0.05)


func _vier(name: String, e: Array, uv: Array) -> void:
	if not _st.has(name):
		var neu := SurfaceTool.new()
		neu.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[name] = neu
	var st: SurfaceTool = _st[name]
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uv[i])
		st.add_vertex(e[i])


## Wallblock: Front, Seiten und Oberseite (je Feld bzw. 0,8 Höhe ein Bild).
func _klotz(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var h0 := y0 / 0.8
	var h1 := y1 / 0.8
	_vier("oben", [Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)],
		[Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])
	_vier("front", [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1)],
		[Vector2(x0, -h1), Vector2(x1, -h1), Vector2(x1, -h0), Vector2(x0, -h0)])
	_vier("seite", [Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0)],
		[Vector2(x1, -h1), Vector2(x0, -h1), Vector2(x0, -h0), Vector2(x1, -h0)])
	_vier("seite", [Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0)],
		[Vector2(z0, -h1), Vector2(z1, -h1), Vector2(z1, -h0), Vector2(z0, -h0)])
	_vier("seite", [Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1)],
		[Vector2(z1, -h1), Vector2(z0, -h1), Vector2(z0, -h0), Vector2(z1, -h0)])


func _waende_fertig() -> void:
	_front_mat = _wandstoff("wall_front.png", Color(0.78, 0.84, 0.96))
	_front_mat.emission_enabled = true
	_front_mat.emission_texture = _tex("wall_leucht.png")
	_front_mat.emission = Color.WHITE
	_front_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # nur die Streifen der Maske leuchten (nicht die ganze Front)
	_front_mat.emission_energy_multiplier = 0.0
	var mats := {"oben": _wandstoff("wall_oben.png", Color(0.66, 0.72, 0.84)), "front": _front_mat,
		"seite": _wandstoff("wall_seite.png", Color(0.78, 0.84, 0.96))}
	if _st.has("fels"):
		mats["fels"] = _fels_stoff()
	var mesh := ArrayMesh.new()
	var i := 0
	for name: String in _st:
		var st: SurfaceTool = _st[name]
		if name != "fels":   # Fels: Normalen je Fläche gesetzt, das Licht rechnet der Shader
			st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(i, mats[name])
		i += 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	_st.clear()


## Fels (FELS_SHADER): Klippe aus wall_seite.png, „Klippe 2“ aus fels_wand.png; oben Gras aus boden.png.
func _fels_stoff() -> ShaderMaterial:
	if _fels_mat == null:
		var sh := Shader.new()
		sh.code = FELS_SHADER
		_fels_mat = ShaderMaterial.new()
		_fels_mat.shader = sh
		_fels_mat.set_shader_parameter("fels", _tex("fels_wand.png" if szene == "klippe2" else "wall_seite.png"))
		_fels_mat.set_shader_parameter("gras", _tex("boden.png"))
		_fels_mat.set_shader_parameter("flecken", _flecken())
		_fels_mat.set_shader_parameter("unten", _boden_y)
		if szene == "klippe2":   # das neue Felsbild trägt seine Farbe selbst
			_fels_mat.set_shader_parameter("ton", Vector3(1.0, 1.0, 1.0))
			var gb := _tex("boden.png")
			if gb != null:
				_fels_mat.set_shader_parameter("gras_mass", 14.0 / float(gb.get_width()))
	return _fels_mat


func _wandstoff(name: String, farbe: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(name)
	m.albedo_color = farbe
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _sprite(tex: Texture2D, region: Rect2, fuss: Vector3, pixel: float) -> Sprite3D:
	var b := Sprite3D.new()
	b.texture = tex
	b.region_enabled = true
	b.region_rect = region
	b.pixel_size = pixel
	b.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	b.shaded = false
	b.double_sided = true
	b.centered = false
	b.offset = Vector2(-region.size.x / 2.0, -_leer_unten(tex, region))
	b.position = fuss
	add_child(b)
	return b


## Ein ganzes Bild mit fester Breite in der Szene (HQ, Turm) – Fuß unten in der Mitte.
func _bild_breit(name: String, fuss: Vector3, breite: float) -> Sprite3D:
	var tex := _tex(name)
	return _sprite(tex, Rect2(Vector2.ZERO, tex.get_size()), fuss, breite / float(tex.get_width()))


## Leere Zeilen unter den Füßen eines Bilds (damit Fuß und Schatten auf der Wallkrone sitzen).
func _leer_unten(tex: Texture2D, r: Rect2) -> int:
	var b := tex.get_image()
	if b == null:
		return 0
	if b.is_compressed():
		b.decompress()
	for y in range(int(r.end.y) - 1, int(r.position.y) - 1, -1):
		for x in range(int(r.position.x), int(r.end.x)):
			if b.get_pixel(x, y).a > 0.1:
				return int(r.end.y) - 1 - y
	return 0


## Figur aus einem Streifen quadratischer Bilder; `hoehe` in der Szene, unabhängig von der Auflösung.
func _figur(name: String, fuss: Vector3, hoehe: float, flip: bool, art: String) -> Dictionary:
	var tex := _tex(name)
	var z := tex.get_height()
	var b := _sprite(tex, Rect2(0, 0, z, z), fuss, hoehe / float(z))
	b.flip_h = flip
	var f := {"b": b, "bilder": maxi(1, tex.get_width() / z), "zelle": z, "fuss": fuss, "phase": randf() * TAU, "flip": flip, "regung": 0.0, "art": art}
	if art != "stellung":
		_figuren.append(f)
		if not (art == "brakk" and _neu_brakk):
			_schatten(fuss, hoehe * 0.32)
	return f


func _bild_setzen(f: Dictionary, i: int) -> void:
	var z: int = f["zelle"]
	var b: Sprite3D = f["b"]
	if f["art"] == "brakk" and b.texture == _arm_tex and _arm_tex != null:   # zurück aus der Überblendung (_arm_blende)
		b.texture = _tex("brakk.png")
		b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	b.region_rect = Rect2(posmod(i, int(f["bilder"])) * z, 0, z, z)


func _schatten(fuss: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.01
	m.mesh = c
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0, 0, 0, 0.38)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	m.scale = Vector3(1.0, 1.0, 0.45)
	m.position = fuss + Vector3(0, 0.012, 0)
	add_child(m)


## Bäume im Tal: `feld` = Bereich (x, z, Breite, Tiefe) auf dem Talboden, `groesse` = Höhe von/bis.
func _baeume(anzahl: int, feld: Rect2, groesse: Vector2) -> void:
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 79
	var tex: Texture2D = load("res://assets/neu/terrain/SHEET2.png")   # Bäume: wie im Spiel (Kulisse, kein Menü-Bild)
	var arten := [0, 1, 2, 4, 5, 7, 13, 14]
	var frei := _pfad.duplicate()
	frei.append(_vt)
	var n := 0
	while n < anzahl:
		var p := _auf_boden(Vector3(zufall.randf_range(feld.position.x, feld.end.x), _boden_y, zufall.randf_range(feld.position.y, feld.end.y)))   # Klippe: auch auf der Anhöhe
		n += 1
		var nah := false
		for q: Vector3 in frei:
			if Vector2(p.x - q.x, p.z - q.z).length() < 3.5 * (1.0 if _anh.is_empty() else 2.5 * _mass):
				nah = true
		if nah:
			continue   # Pfad und Verteidigung bleiben frei
		var b := _sprite(tex, Rect2(int(arten[zufall.randi() % arten.size()]) * 64, 32, 64, 64), p, zufall.randf_range(groesse.x, groesse.y) / 64.0)
		b.offset = Vector2(-32, -4)
		b.modulate = Color(0.86, 0.9, 0.84)
		b.flip_h = zufall.randf() < 0.5


## Klippe: der große Baum auf dem hinteren Fels, der von links oben ins Bild ragt (baum_vorn.png).
func _baum_vorn(fuss: Vector3) -> void:
	var tex := _tex("baum_vorn.png")
	if tex == null:
		return
	var b := _bild_breit("baum_vorn.png", fuss, 9.0)
	b.modulate = Color(0.92, 0.88, 0.86)
	_schatten(fuss, 1.6)


## Klippe: weiche Lichtstrahlen von links oben ins Tal (nur abends; nachts ausgeblendet).
func _strahlen_bauen() -> void:
	var verlauf := Gradient.new()
	verlauf.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	verlauf.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = verlauf
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 0)
	tex.width = 32
	tex.height = 4
	for s: Array in ([[0.26, 11.0], [0.36, 8.0], [0.47, 13.0], [0.58, 9.0]] if _tal else [[0.34, 7.0], [0.43, 4.5], [0.52, 9.0], [0.61, 5.5]]):
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(float(s[1]), 140.0)
		m.mesh = q
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_texture = tex
		mat.albedo_color = Color(1.0, 0.82, 0.6, 0.07 if _tal else 0.1)
		m.material_override = mat
		var ort := am_schirm(Vector2(float(s[0]), 0.5))
		m.position = ort + Vector3(0, 40.0, 0)
		add_child(m)
		m.look_at(_kam_pos, Vector3.UP)
		m.rotate_object_local(Vector3.FORWARD, -0.42)
		_strahlen.append(mat)


func _kupferlichter(mitte: Vector3, weite: float) -> void:
	for i in 5:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.05 * weite
		s.height = 0.1 * weite
		m.mesh = s
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("ff9a4a")
		mat.emission_enabled = true
		mat.emission = Color("ff9a4a")
		m.material_override = mat
		m.position = mitte + Vector3((i - 2) * 0.28 * weite, sin(i * 1.7) * 0.25 * weite, 0.05)
		add_child(m)
		_lichter.append([mat, i * 1.3])


func _lampe(ort: Vector3, farbe: Color, weite: float, staerke: float = 2.4) -> void:
	var l := OmniLight3D.new()
	l.light_color = farbe
	l.omni_range = weite
	l.light_energy = 0.0
	l.position = ort
	l.set_meta("staerke", staerke)
	add_child(l)
	_lampen.append(l)


func _partikel(ort: Vector3, kasten: Vector3, farbe: Color, anzahl: int, leben: float, richtung: Vector3, groesse: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = anzahl
	p.lifetime = leben
	p.preprocess = leben
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = kasten
	p.direction = richtung.normalized()
	p.spread = 25.0
	p.initial_velocity_min = richtung.length() * 0.6
	p.initial_velocity_max = richtung.length()
	var q := QuadMesh.new()
	q.size = Vector2(groesse, groesse)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	p.mesh = q
	p.color = farbe
	p.position = ort
	add_child(p)
	return p


# ------------------------------------------------------------------ Ablauf

func _process(delta: float) -> void:
	_weiter(delta / maxf(Engine.time_scale, 0.01))   # Echtzeit – das Spiel dahinter läuft mit Engine.time_scale


func _weiter(delta: float) -> void:
	_zeit += delta
	_nacht = UiBewegung.naeher(_nacht, nacht_ziel, delta, UiBewegung.NACHT)
	_unter = UiBewegung.naeher(_unter, unter_ziel, delta, UiBewegung.UEBERBLENDUNG)
	var e := UiBewegung.weich(_unter)
	_figuren_weiter(delta)
	_gegner_weiter(delta)
	_effekte_weiter(delta)
	# Licht und Himmel: Abend ↔ Nacht (dunkelblau, die Szene bleibt sichtbar)
	var horizont := Color("e89a6a").lerp(Color("2a3d6b"), _nacht)
	_himmel.set_shader_parameter("wolke", Color("f0bfa0").lerp(Color("34446e"), _nacht))
	_himmel.set_shader_parameter("nacht", _nacht)
	for wk: Array in _wolken:   # Wolken ziehen langsam nach links, am Rand wieder von rechts
		var w: Sprite3D = wk[0]
		var rechts: Vector3 = wk[2]
		w.position -= rechts * float(wk[1]) * delta
		if (w.position - _kam_pos).dot(rechts) < -260.0:
			w.position += rechts * 500.0
		w.modulate = Color(1.0, 0.95, 0.9, w.modulate.a).lerp(Color(0.35, 0.4, 0.6, w.modulate.a), _nacht)
	for bg: Sprite3D in _berge:
		bg.modulate = (Color(0.72, 0.74, 0.86) if bg.render_priority == -2 else Color(0.92, 0.9, 0.98)).lerp(Color(0.18, 0.22, 0.4), _nacht)
	if _gluehen != null:
		_gluehen.color = Color(1.3, 1.6, 0.6, 0.9 * _nacht)
		_gluehen.emitting = _nacht > 0.05
	if _tal_mat != null:
		for tm: StandardMaterial3D in _tal_mats:
			tm.albedo_color = Color.WHITE.lerp(Color(0.32, 0.38, 0.62), _nacht)
		for eb: Sprite3D in _ebenen:
			eb.modulate = Color.WHITE.lerp(Color(0.36, 0.42, 0.66), _nacht)
	if _kl:   # heller Dunst über dem Tal
		_env.fog_light_color = horizont.lerp(Color("f2d6b8"), 0.35 * (1.0 - _nacht)).darkened(0.08 + 0.15 * _nacht)
	else:
		_env.fog_light_color = horizont.darkened(0.25 + 0.1 * _nacht)
	for m: StandardMaterial3D in _strahlen:
		m.albedo_color.a = 0.1 * (1.0 - _nacht)
	_env.ambient_light_color = Color(1.0, 0.84, 0.74).lerp(Color(0.48, 0.6, 0.95), _nacht)
	_env.ambient_light_energy = lerpf(0.72, 0.48, _nacht)
	_sonne.light_color = Color("ffb27a").lerp(Color("6f88cc"), _nacht)
	_sonne.light_energy = lerpf(0.85, 0.22, _nacht)
	_front_mat.emission_energy_multiplier = 1.8 * _nacht
	for l: OmniLight3D in _lampen:
		l.light_energy = lerpf(0.0, float(l.get_meta("staerke")), _nacht) * (0.9 + 0.1 * sin(_zeit * 11.0))
	for li: Array in _lichter:
		var an := 0.5 + 0.5 * sin(_zeit * 2.6 + float(li[1]))
		(li[0] as StandardMaterial3D).emission_energy_multiplier = lerpf(0.4, 3.5, an * an) * lerpf(1.0, 2.0, _nacht)
	_hand = _hand_ort()
	_hand_licht.position = _hand
	_hand_kugel.position = _hand
	_hand_licht.light_energy = hand_leuchten * 4.0
	_hand_mat.emission_energy_multiplier = hand_leuchten * 6.0
	_hand_mat.albedo_color.a = clampf(hand_leuchten * 3.0, 0.0, 1.0)   # aus = unsichtbar
	if _mini_holo != null:
		var pose4 := _arm >= 1.0   # erst, wenn der Arm oben ist
		_mini_t = UiBewegung.naeher(_mini_t, 1.0 if hand_leuchten > 0.05 and pose4 else 0.0, delta, 0.12)
		var pop := UiBewegung.weich(_mini_t)
		var flackern := 0.86 + 0.14 * sin(_zeit * 19.0) * sin(_zeit * 6.1)
		_mini_holo.position = _hand
		_mini_holo.scale = Vector3(maxf(0.01, pop), maxf(0.01, 0.2 + 0.8 * pop), 1.0)
		_mini_holo.modulate = Color(1, 1, 1, pop * flackern)
		_konsole_lila.visible = pose4
		_konsole_lila.modulate = Color(1, 1, 1, clampf(hand_leuchten * 2.0, 0.0, 1.0))
		_hand_licht.light_energy = hand_leuchten * 1.2   # Licht bleibt, nur zarter
	for km: StandardMaterial3D in _kanten:
		km.emission_energy_multiplier = lerpf(0.2, 2.2, _nacht)
	# Kamera: wiegt leicht; bei einer Unterseite rückt sie etwas vor („Klippe 2“: schwenkt und zoomt auf Brakk)
	var pos := _kam_pos + Vector3(sin(_zeit * 0.13) * 0.18, sin(_zeit * 0.21) * 0.06, 0.0)
	_breit = UiBewegung.naeher(_breit, 1.0 if breit else 0.0, delta, UiBewegung.UEBERBLENDUNG)
	if not projektion:
		pos = pos.lerp(pos + (_kam_blick - pos).normalized() * VORRUECKEN, e)
	kamera.position = pos
	kamera.look_at(_kam_blick, Vector3.UP)
	if projektion:
		# Zoom um den Anker als verschobener Bildausschnitt (Frustum mit Versatz) – die Kamera selbst dreht nicht
		var b := UiBewegung.weich(_breit)
		var bk := BREIT_ZOOM
		var anker := PRJ_ANKER.lerp((BREIT_ZIEL - (K2_BRAKK if szene == "klippe2" else KL_BRAKK) * bk) / (1.0 - bk), b)
		var zoom := lerpf(1.0, lerpf(PRJ_ZOOM, bk, b), e)
		var g := Vector2(get_viewport().size)
		var t := tan(deg_to_rad(KAM_FOV) / 2.0) * kamera.near * _hoeher(g)
		kamera.projection = Camera3D.PROJECTION_FRUSTUM
		kamera.size = 2.0 * t / zoom
		kamera.frustum_offset = Vector2((0.5 - anker.x) * g.x / maxf(g.y, 1.0), anker.y - 0.5) * ((1.0 - zoom) * 2.0 * t / zoom)
		post.set_shader_parameter("kante", lerpf(PRJ_KANTE, BREIT_KANTE, b))
	else:
		kamera.projection = Camera3D.PROJECTION_PERSPECTIVE
		kamera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(KAM_FOV) / 2.0) * _hoeher(Vector2(get_viewport().size))))
	# Bild: Tilt-Shift oben/unten, Unterseite = Tusche, dunkler, weicher (nachts bleibt es blau und heller);
	# „Klippe 2“: nur rechts von der Kante
	var dunkel := 0.3 * e * (1.0 - 0.6 * _nacht)
	var tusche := e * (1.0 - 0.85 * _nacht)
	var s := 0.0 if projektion else 1.0
	post.set_shader_parameter("alles", 2.0 * e * s)
	post.set_shader_parameter("dunkel", dunkel * s)
	post.set_shader_parameter("tusche", tusche * s)
	post.set_shader_parameter("rechts", 2.4 * e * (1.0 - s))
	post.set_shader_parameter("dunkel_r", 1.4 * dunkel * (1.0 - s))
	post.set_shader_parameter("tusche_r", 0.8 * tusche * (1.0 - s))


func _figuren_weiter(delta: float) -> void:
	_regung_in -= delta
	if _regung_in <= 0.0 and not _figuren.is_empty():
		_regung_in = randf_range(10.0, 16.0) if _neu_brakk else randf_range(6.0, 10.0)
		var wer: Dictionary = _figuren[randi() % _figuren.size()]
		if wer["art"] != "brakk":   # Brakk bleibt ruhig stehen
			wer["regung"] = 1.4
	_arm = UiBewegung.naeher(_arm, arm_ziel, delta, ARM_SEK if arm_ziel > _arm else ARM_SEK_AB)
	for f: Dictionary in _figuren:
		var b: Sprite3D = f["b"]
		var r: float = f["regung"]
		f["regung"] = maxf(0.0, r - delta)
		var atem := 0.004 if (f["art"] == "brakk" and _neu_brakk) else 0.018   # Menü-Brakk: kaum sichtbares Atmen
		b.scale = Vector3(1.0, 1.0 + atem * sin(_zeit * 1.6 + float(f["phase"])), 1.0)
		if f["art"] == "brakk":
			# Ruhe: halb zum Horizont, Arm unten. Tafel offen: Arm an der Konsole – sonst nie (2.12., Block Q1).
			var n := int(f["bilder"])
			var ruhe := int(_zeit * BRAKK_RUHE_FPS) % mini(9, n)
			if _arm <= 0.0 or n <= BRAKK_HEBEN[-1]:
				_bild_setzen(f, ruhe)
			elif _arm >= 1.0:
				_bild_setzen(f, BRAKK_HEBEN[-1])
			else:
				_arm_blende(f, ruhe)
		else:
			var hop := 0.0
			if r > 0.0 and int(f["bilder"]) > 1:
				hop = sin((1.4 - r) / 1.4 * PI) * 0.12
				_bild_setzen(f, 1 + int(_zeit * 10.0) % (int(f["bilder"]) - 1))
			else:
				_bild_setzen(f, 0)
			b.position = (f["fuss"] as Vector3) + Vector3(0.0, hop, 0.0)


## Arm auf halbem Weg – Ruhebild → Zwischenbild → Pose 4 nach Anteil überblendet, weich an- und
## auslaufend. Das Bild wird gemischt statt zweimal übereinander gezeichnet: Der Körper bleibt deckend, nur der Arm blendet.
## Bild 9 gleicht derzeit Bild 10 (dann geht es direkt in Pose 4); ein eigenes Zwischenbild dort wird von selbst benutzt.
func _arm_blende(f: Dictionary, ruhe: int) -> void:
	var z: int = f["zelle"]
	var b: Sprite3D = f["b"]
	_arm_laden(z)
	var stufe := roundi(UiBewegung.weich(_arm) * BRAKK_HEBEN_STUFEN)
	if stufe * 100 + ruhe != _arm_stand:
		_arm_stand = stufe * 100 + ruhe
		var s := float(stufe) / BRAKK_HEBEN_STUFEN * _arm_bilder.size()
		var i := mini(int(s), _arm_bilder.size() - 1)
		_arm_tex.update(_mische(_arm_blatt.get_region(Rect2i(ruhe * z, 0, z, z)) if i == 0 else _arm_bilder[i - 1], _arm_bilder[i], s - i))
	b.texture = _arm_tex
	b.region_rect = Rect2(0, 0, z, z)
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED


## Die Bilder der Arm-Überblendung einmal bereitlegen (Blatt lesen, Zwischenbilder schneiden) – das kostet ein
## langes Bild. Das Titelbild ruft es deshalb vorab auf (20.12., Paul: „hakt nach dem Klick“), sonst beim ersten Heben.
func arm_vorbereiten() -> void:
	for f: Dictionary in _figuren:
		if f["art"] == "brakk" and int(f["bilder"]) > BRAKK_HEBEN[-1]:
			_arm_laden(int(f["zelle"]))
			return


func _arm_laden(z: int) -> void:
	if _arm_tex != null:
		return
	_arm_blatt = _tex("brakk.png").get_image()
	if _arm_blatt.is_compressed():
		_arm_blatt.decompress()
	_arm_blatt.convert(Image.FORMAT_RGBA8)
	_arm_tex = ImageTexture.create_from_image(Image.create(z, z, false, Image.FORMAT_RGBA8))
	for i: int in BRAKK_HEBEN:
		_arm_bilder.append(_arm_blatt.get_region(Rect2i(i * z, 0, z, z)))
	if (_arm_bilder[0] as Image).get_data() == (_arm_bilder[1] as Image).get_data():
		_arm_bilder.remove_at(0)
	var senken := _tex(BRAKK_SENKEN)   # Zwischenbilder (Ruhe-nah zuerst) vor Pose 4
	if senken != null:
		var sb := senken.get_image()
		if sb.is_compressed():
			sb.decompress()
		sb.convert(Image.FORMAT_RGBA8)
		var n := sb.get_width() / z
		for j in n:
			_arm_bilder.insert(j, sb.get_region(Rect2i((n - 1 - j) * z, 0, z, z)))


## Zwei gleich große Bilder nach Anteil t gemischt (nur Punkte, die sich unterscheiden).
static func _mische(a: Image, b: Image, t: float) -> Image:
	var aus := a.duplicate() as Image
	var feld := a.get_used_rect().merge(b.get_used_rect())
	for y in range(feld.position.y, feld.end.y):
		for x in range(feld.position.x, feld.end.x):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if ca == cb:
				continue
			if ca.a == 0.0:   # durchsichtige Punkte haben keine Farbe
				ca = Color(cb, 0.0)
			elif cb.a == 0.0:
				cb = Color(ca, 0.0)
			aus.set_pixel(x, y, ca.lerp(cb, t))
	return aus


## Hintergrundspiel: Myriaden (Ausblick einzeln, Klippe in Trupps) laufen den Pfad entlang; an der Verteidigung schießen
## die Stellungen.
func _gegner_weiter(delta: float) -> void:
	_gegner_in -= delta
	if _gegner_in <= 0.0:
		_gegner_in = randf_range(_takt.x, _takt.y)
		var n := randi_range(_trupp.x, _trupp.y)
		for i in n:
			var neu := _neuer_gegner(-1.1 * _mass * i)   # Trupp: einer hinter dem anderen (noch im HQ, bis weg ≥ 0)
			# klippe2: gelegentlich bricht der letzte eines Trupps durch (höchstens K2_DURCH_MAX zugleich)
			if szene == "klippe2" and i == n - 1 and randf() < 0.4 and _durchbrecher() < K2_DURCH_MAX:
				neu["durch"] = true
				neu["hp"] = 1000
	var naechster: Dictionary = {}
	var nah := INF
	for gg: Dictionary in _gegner.duplicate():
		var f: Dictionary = gg["f"]
		var b: Sprite3D = f["b"]
		if float(gg["tot"]) >= 0.0:
			gg["tot"] = float(gg["tot"]) + delta
			if _faellt_weiter(gg):
				b.queue_free()
				_gegner.erase(gg)
			continue
		var hast := 2.2 if gg.get("durch", false) and float(gg["weg"]) > _l_haupt else 1.0   # durchs Tor: er rennt
		gg["weg"] = float(gg["weg"]) + GEGNER_TEMPO * (0.6 if _tal else 1.0) * _mass * hast * delta
		b.visible = float(gg["weg"]) >= 0.0
		var lage := _auf_pfad(maxf(0.0, float(gg["weg"])), gg.get("durch", false))
		if gg.get("durch", false) and int(gg["hp"]) > 4 and float(gg["weg"]) > _l_haupt + _l_durch - K2_FIGUR_WEITE:
			gg["hp"] = 4   # unter der Plattform: jetzt treffen die vier Figuren
		b.position = lage[0]
		b.flip_h = (lage[1] as Vector3).x < 0.0
		_bild_setzen(f, int(_zeit * 8.0 + float(f["phase"])))
		var d := Vector2(b.position.x - _vt.x, b.position.z - _vt.z).length()
		if bool(lage[2]) or int(gg["hp"]) <= 0:
			_faellt(gg)
		elif b.visible and d < SCHUSS_WEITE * _mass and d < nah and float(gg["weg"]) <= _l_haupt + 2.0:   # hinter dem Tor nicht mehr
			nah = d
			naechster = gg
	# Stellungen: Schuss auf den nächsten Gegner, Treffer kurz danach
	var blitz := 0.0
	for s: Dictionary in _stellungen:
		var f: Dictionary = s["f"]
		s["pause"] = float(s["pause"]) - delta
		s["schuss"] = maxf(0.0, float(s["schuss"]) - delta)
		_bild_setzen(f, 1 + int((0.3 - float(s["schuss"])) * 30.0) if float(s["schuss"]) > 0.0 else 0)
		blitz = maxf(blitz, float(s["schuss"]))
		if not naechster.is_empty() and float(s["pause"]) <= 0.0:
			s["pause"] = randf_range(3.0, 6.0) if _tal else randf_range(0.7, 1.2)
			s["schuss"] = 0.3
			_effekt("muendung", (f["b"] as Sprite3D).position + Vector3(0, 0.45, 0) * _mass, 0.09)
			var ziel: Dictionary = naechster
			get_tree().create_timer(0.14, true, false, true).timeout.connect(func() -> void:
				if is_instance_valid((ziel["f"] as Dictionary)["b"]) and float(ziel["tot"]) < 0.0:
					ziel["hp"] = int(ziel["hp"]) - 1
					_effekt("treffer", ((ziel["f"] as Dictionary)["b"] as Sprite3D).position + Vector3(0, 0.4, 0) * _mass, 0.32))
	_vt_licht.light_energy = blitz * 6.0 * (0.25 + 0.75 * _nacht)
	if szene == "klippe2":
		_lanze_weiter(delta, naechster)
		_figuren_feuer(delta)


func _durchbrecher() -> int:
	var n := 0
	for gg: Dictionary in _gegner:
		if gg.get("durch", false) and float(gg["tot"]) < 0.0:
			n += 1
	return n


## klippe2: ein Formturm schießt alle 2–3,5 s einen Lanzenstrahl auf den nächsten Gegner an der Verteidigung.
func _lanze_weiter(delta: float, ziel: Dictionary) -> void:
	_lanze_in -= delta
	if _lanze_in > 0.0 or ziel.is_empty() or _tuerme.is_empty():
		return
	_lanze_in = randf_range(4.0, 7.0) if _tal else randf_range(2.0, 3.5)
	var b: Sprite3D = (ziel["f"] as Dictionary)["b"]
	var von: Vector3 = _tuerme[randi() % _tuerme.size()]
	var nach := b.position + Vector3(0, 0.4, 0) * _mass
	if _tal:   # Geschütz: Mündungsfeuer statt Lanzenstrahl
		_effekt("muendung", von, 0.12)
	else:
		_effekt("strahl", von, 0.22, nach)
	_effekt("treffer", nach, 0.32)
	ziel["hp"] = int(ziel["hp"]) - 2


## klippe2: Durchbrecher unter der Plattform – die vier Figuren schießen abwechselnd (Brakk nur mit gesenktem Arm).
func _figuren_feuer(delta: float) -> void:
	_feuer_in -= delta
	if _feuer_in > 0.0:
		return
	_feuer_in = randf_range(0.3, 0.55)
	var ziel: Dictionary = {}
	for gg: Dictionary in _gegner:
		if gg.get("durch", false) and float(gg["tot"]) < 0.0 and int(gg["hp"]) <= 4:
			ziel = gg
			break
	if ziel.is_empty():
		return
	var schuetzen: Array = []
	for f: Dictionary in _figuren:
		if f["art"] == "truppe" or (f["art"] == "brakk" and _arm < 0.01):
			schuetzen.append(f)
	if schuetzen.is_empty():
		return
	var f: Dictionary = schuetzen[randi() % schuetzen.size()]
	var fb: Sprite3D = f["b"]
	var hoehe: float = fb.pixel_size * float(f["zelle"])
	_effekt("muendung", fb.position + Vector3(0.25 * hoehe, 0.55 * hoehe, 0), 0.08)
	f["regung"] = maxf(float(f["regung"]), 0.3)
	get_tree().create_timer(0.12, true, false, true).timeout.connect(func() -> void:
		var zb: Sprite3D = (ziel["f"] as Dictionary)["b"]
		if is_instance_valid(zb) and float(ziel["tot"]) < 0.0:
			ziel["hp"] = int(ziel["hp"]) - 1
			_effekt("treffer", zb.position + Vector3(0, 0.4, 0) * _mass, 0.32))


## Eine Myriade aus dem HQ (bzw. schon `weg` Felder unterwegs – beim Öffnen ist der Pfad nicht leer).
func _neuer_gegner(weg: float) -> Dictionary:
	var g: Array = GEGNER[randi() % GEGNER.size()]
	var f := _figur(str(g[0]) + ".png", _auf_pfad(maxf(0.0, weg))[0], float(g[1]) * _mass * (0.6 if _tal else 1.0), false, "stellung")   # nicht in _figuren (eigener Ablauf)
	(f["b"] as Sprite3D).visible = weg >= 0.0
	var gg := {"f": f, "weg": weg, "hp": 7 if _tal else 3, "tot": -1.0}
	_gegner.append(gg)
	return gg


func _pfad_laenge() -> float:
	var l := 0.0
	var punkte := _pfad.duplicate()
	punkte.append(_vt)
	for i in punkte.size() - 1:
		l += (punkte[i] as Vector3).distance_to(punkte[i + 1])
	return l


## weich sterben – Treffer-Blitz, die Figur kippt um ihre Füße auf die Seite, Kupferfunken und ein
## Rauchwölkchen, das Wrack bleibt rußig liegen und blendet aus.
const TOD_BLITZ := 0.12
const TOD_KIPP := 0.75       # bis hierhin liegt sie
const TOD_LIEGT := 1.9       # ab hier blendet das Wrack aus
const TOD_WEG := 2.9
const TOD_WINKEL := 82.0

func _faellt(gg: Dictionary) -> void:
	gg["tot"] = 0.0
	var b: Sprite3D = (gg["f"] as Dictionary)["b"]
	b.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	b.transparent = true
	b.modulate = Color(2.6, 2.2, 1.7)
	b.billboard = BaseMaterial3D.BILLBOARD_DISABLED   # ab hier drehen wir selbst (Fuß = Drehpunkt)
	gg["seite"] = -1.0 if b.flip_h else 1.0           # rückwärts umfallen
	for i in 7:
		_effekt("funke", b.position + Vector3(0, 0.45, 0.05) * _mass, randf_range(0.45, 0.8))
	_effekt("rauch", b.position + Vector3(-0.1 * float(gg["seite"]), 0.2, 0.05) * _mass, 1.5)


## Ein Schritt des Fallens; true = Wrack ist weg.
func _faellt_weiter(gg: Dictionary) -> bool:
	var b: Sprite3D = (gg["f"] as Dictionary)["b"]
	var t := float(gg["tot"])
	var k := clampf((t - TOD_BLITZ) / (TOD_KIPP - TOD_BLITZ), 0.0, 1.0)
	var fall := k * k                                  # erst langsam, dann schwer
	if t > TOD_KIPP:
		fall -= 0.07 * sin(clampf((t - TOD_KIPP) / 0.22, 0.0, 1.0) * PI)   # kleiner Nachfederer
	b.basis = Basis(Vector3.UP, kamera.rotation.y) * Basis(Vector3.BACK, deg_to_rad(TOD_WINKEL) * fall * float(gg["seite"]))
	b.scale = Vector3(1.0, 1.0 - 0.12 * k, 1.0)
	var farbe := Color(2.6, 2.2, 1.7).lerp(Color.WHITE, clampf(t / TOD_BLITZ, 0.0, 1.0)).lerp(Color(0.5, 0.45, 0.46), k)
	farbe.a = 1.0 - smoothstep(TOD_LIEGT, TOD_WEG, t)
	b.modulate = farbe
	return t >= TOD_WEG


## Rauchwölkchen, im Code gemalt (kein eigenes Bild nötig).
static var _wolke_tex: ImageTexture

static func _wolke_bild() -> ImageTexture:
	if _wolke_tex == null:
		var muster := ["...aaa....", ".aaaaaaa..", "aaaaabbaaa", "aabaaaabba", "abbbaaabba", ".bbbbbbbb.", "..bbb.bb.."]
		var bild := Image.create(10, muster.size(), false, Image.FORMAT_RGBA8)
		for y in muster.size():
			for x in 10:
				var z: String = muster[y][x]
				if z != ".":
					bild.set_pixel(x, y, Color("6f8491") if z == "a" else Color("4e6571"))
		_wolke_tex = ImageTexture.create_from_image(bild)
	return _wolke_tex


## [Ort, Richtung, am Ende] nach `weg` Feldern auf dem Pfad (HQ → Verteidigung; Durchbrecher weiter bis unter die
## Plattform, klippe2).
func _auf_pfad(weg: float, durch: bool = false) -> Array:
	var punkte := _pfad.duplicate()
	punkte.append(_vt)
	if durch:
		punkte.append_array(_durch)
	for i in punkte.size() - 1:
		var a: Vector3 = punkte[i]
		var b: Vector3 = punkte[i + 1]
		var l := a.distance_to(b)
		if weg <= l:
			return [a.lerp(b, weg / l), b - a, false]
		weg -= l
	return [punkte[punkte.size() - 1], Vector3.RIGHT, true]


func _effekt(art: String, ort: Vector3, dauer: float, nach: Vector3 = Vector3.ZERO) -> void:
	var k: Node3D
	if art == "strahl":   # klippe2: Lanzenstrahl vom Formturm (dünner, leuchtender Balken)
		var m := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.09, 0.09, ort.distance_to(nach)) * Vector3(_mass, _mass, 1.0)
		m.mesh = bx
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.7, 1.8, 2.2)
		m.material_override = mat
		m.position = (ort + nach) / 2.0
		add_child(m)
		m.look_at(nach, Vector3.UP)
		k = m
	elif art == "treffer":
		var tex := _tex("treffer.png")
		var z := tex.get_height()
		var b := _sprite(tex, Rect2(0, 0, z, z), ort, 0.35 * _mass / float(z))
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.centered = true
		b.offset = Vector2.ZERO
		k = b
	elif art == "rauch":
		var wt := _wolke_bild()
		var wb := _sprite(wt, Rect2(Vector2.ZERO, wt.get_size()), ort, 0.055 * _mass)
		wb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		wb.centered = true
		wb.offset = Vector2.ZERO
		wb.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		wb.transparent = true
		wb.modulate.a = 0.0
		k = wb
	elif art == "funke":
		var fm := MeshInstance3D.new()
		var fq := QuadMesh.new()
		fq.size = Vector2(0.07, 0.07) * _mass
		fm.mesh = fq
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fmat.albedo_color = Color("e8945a") * 1.6
		fm.material_override = fmat
		fm.position = ort
		add_child(fm)
		k = fm
		nach = Vector3(randf_range(-1.1, 1.1), randf_range(1.2, 2.4), randf_range(-0.3, 0.3)) * _mass   # Flugrichtung
	else:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.22, 0.22) * _mass
		m.mesh = q
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_color = Color(2.2, 1.7, 0.9)
		m.material_override = mat
		m.position = ort
		add_child(m)
		k = m
	_effekte.append({"k": k, "t": 0.0, "dauer": dauer, "art": art, "v": nach, "ort": ort})


func _effekte_weiter(delta: float) -> void:
	for e: Dictionary in _effekte.duplicate():
		e["t"] = float(e["t"]) + delta
		var k: Node3D = e["k"]
		if float(e["t"]) >= float(e["dauer"]):
			k.queue_free()
			_effekte.erase(e)
		elif e["art"] == "strahl":
			var s := 1.0 - float(e["t"]) / float(e["dauer"])
			k.scale = Vector3(s, s, 1.0)
		elif e["art"] == "funke":   # Wurfbogen, am Ende kleiner
			var ft := float(e["t"])
			k.position = (e["ort"] as Vector3) + (e["v"] as Vector3) * ft + Vector3(0, -2.6 * _mass * ft * ft, 0)
			k.scale = Vector3.ONE * (1.0 if ft < float(e["dauer"]) * 0.6 else 0.6)
		elif e["art"] == "rauch":   # steigt, wächst, verfliegt
			var rt := float(e["t"]) / float(e["dauer"])
			k.position = (e["ort"] as Vector3) + Vector3(0.12 * rt, 0.75 * rt, 0) * _mass
			k.scale = Vector3.ONE * (0.5 + 0.8 * rt)
			(k as Sprite3D).modulate.a = 0.75 * smoothstep(0.0, 0.2, rt) * (1.0 - smoothstep(0.4, 1.0, rt))
		elif e["art"] == "treffer":
			var b := k as Sprite3D
			var z := b.texture.get_height()
			b.region_rect = Rect2(mini(3, int(float(e["t"]) / float(e["dauer"]) * 4.0)) * z, 0, z, z)


# ------------------------------------------------------------------ Shader

## Liest das Bild des SubViewports (TEXTURE), nicht den ganzen Bildschirm.
## `tiefe` > 0 (Klippe): Tiefenschärfe statt Tilt-Shift – scharf um `fokus` (Radien `fokus_r`), sonst weich; um `klar`
## (Radien `klar_r`, die ferne Verteidigung) nur leicht weich.
const POST_SHADER := """
shader_type canvas_item;
uniform float weich = 1.0;          // 0 = ohne Weichzeichnen (Handy/Tablet)
uniform float oben = 1.6;
uniform float unten = 1.4;
uniform float scharf_oben = 0.24;
uniform float scharf_unten = 0.9;
uniform float alles = 0.0;
uniform float dunkel = 0.0;
uniform float tusche = 0.0;
uniform float tiefe = 0.0;
uniform vec2 fokus = vec2(0.2, 0.66);
uniform vec2 fokus_r = vec2(0.24, 0.3);
uniform vec2 klar = vec2(0.8, 0.27);
uniform vec2 klar_r = vec2(0.22, 0.07);
uniform float rechts = 0.0;         // „Klippe 2“: rechts von `kante` weicher, dunkler, Tusche (weicher Übergang kante_b)
uniform float kante = 0.333;
uniform float kante_b = 0.0625;
uniform float dunkel_r = 0.0;
uniform float tusche_r = 0.0;
// 07.12. (UI Block P5): Titelbild – die Bühne stark weich (weich_bild: 1/16 der Größe, startmenue.gd), leicht dunkel.
// Brakk wird zuerst scharf (brakk_r um brakk_mitte), dann läuft von der Konsole (welle_mitte) eine Abtastwelle; innerhalb
// von welle_r ist das Bild wie sonst. Radien in Bildhöhen. Ohne Weichzeichnen (weich = 0, Handy): entsättigt und dunkel.
uniform float titel = 0.0;
uniform sampler2D weich_bild : filter_linear;
uniform vec2 welle_mitte = vec2(0.4, 0.55);
uniform float welle_r = -1.0;
uniform float welle_kante = 0.06;
uniform vec2 brakk_mitte = vec2(0.28, 0.55);
uniform float brakk_r = 0.0;
uniform float seiten = 1.7778;
// Handy: Bühne in halber Auflösung, „sharp bilinear“ hochgezogen (scharfe Pixel, nur die Kanten weich); 0 = aus.
uniform float scharf = 0.0;
vec2 scharf_uv(sampler2D tex, vec2 uv) {
	vec2 ts = vec2(textureSize(tex, 0));
	vec2 p = uv * ts;
	vec2 m = fract(p) - 0.5;
	float r = 0.5 - 0.5 / scharf;
	return (floor(p) + 0.5 + (m - clamp(m, -r, r)) * scharf) / ts;
}
// Das Bild der Bühne wie bisher: Tilt-Shift bzw. Tiefenschärfe, Tusche, Abdunkeln (Vignette danach in fragment).
vec3 bild(sampler2D tex, vec2 uv, vec2 tps) {
	float u;
	float m = smoothstep(kante - kante_b * 0.5, kante + kante_b * 0.5, uv.x);
	if (tiefe > 0.0) {
		float t = smoothstep(0.75, 1.6, length((uv - fokus) / fokus_r)) * tiefe;
		t *= mix(0.3, 1.0, smoothstep(0.6, 1.3, length((uv - klar) / klar_r)));
		u = (t + alles + rechts * m) * weich;
	} else {
		u = (smoothstep(scharf_oben, scharf_oben - 0.2, uv.y) * oben + smoothstep(scharf_unten, 1.0, uv.y) * unten + alles + rechts * m) * weich;
	}
	vec3 c = texture(tex, scharf > 1.0 ? scharf_uv(tex, uv) : uv).rgb;
	if (u > 0.05) {
		vec3 s = c;
		float n = 17.0;
		for (int i = 0; i < 8; i++) {
			float w = float(i) * 0.785398 + 0.39;
			vec2 o = vec2(cos(w), sin(w)) * tps * u;
			s += texture(tex, uv + o).rgb + texture(tex, uv + o * 2.0).rgb;
			if (tiefe > 0.0) {
				s += texture(tex, uv + o * 3.2 + o.yx * 0.6).rgb;
			}
		}
		if (tiefe > 0.0) {
			n = 25.0;
		}
		c = s / n;
		float g0 = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, vec3(g0) * vec3(0.92, 0.98, 1.04), clamp(u * 0.06, 0.0, 0.3));
	}
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	float tu = tusche + tusche_r * m;
	c = mix(c, vec3(g) * vec3(1.08, 0.97, 0.80), tu * 0.85);
	c = mix(c, c * c * 1.4, tu * 0.3);
	c *= 1.0 - (dunkel + dunkel_r * m);
	return c;
}

void fragment() {
	float tw = 0.0;
	float rand_w = 0.0;
	if (titel > 0.0) {
		vec2 a = vec2(seiten, 1.0);
		float dw = length((UV - welle_mitte) * a);
		float scharf_t = welle_r > 0.0 ? 1.0 - smoothstep(welle_r - welle_kante, welle_r, dw) : 0.0;
		if (brakk_r > 0.0) {
			scharf_t = max(scharf_t, 1.0 - smoothstep(brakk_r * 0.55, brakk_r, length((UV - brakk_mitte) * a)));
		}
		tw = titel * (1.0 - scharf_t);
		rand_w = welle_r > 0.0 ? (1.0 - smoothstep(0.0, 0.012, abs(dw - welle_r))) * titel : 0.0;
	}
	vec3 tb = vec3(0.0);
	if (tw > 0.0) {
		if (weich > 0.0) {
			// 3×3 über das kleine Bild (linear gefiltert): weich wie gemalte Farbflächen
			vec2 o = 1.0 / vec2(textureSize(weich_bild, 0));
			tb = texture(weich_bild, UV).rgb * 0.25;
			tb += (texture(weich_bild, UV + vec2(o.x, 0.0)).rgb + texture(weich_bild, UV - vec2(o.x, 0.0)).rgb
				+ texture(weich_bild, UV + vec2(0.0, o.y)).rgb + texture(weich_bild, UV - vec2(0.0, o.y)).rgb) * 0.125;
			tb += (texture(weich_bild, UV + o).rgb + texture(weich_bild, UV - o).rgb
				+ texture(weich_bild, UV + vec2(o.x, -o.y)).rgb + texture(weich_bild, UV + vec2(-o.x, o.y)).rgb) * 0.0625;
			tb = mix(tb, vec3(dot(tb, vec3(0.3, 0.59, 0.11))), 0.2) * 0.62;
		} else {
			float g = dot(texture(TEXTURE, UV).rgb, vec3(0.3, 0.59, 0.11));
			tb = vec3(g) * vec3(0.85, 0.78, 1.05) * 0.4;
		}
	}
	vec3 c;
	if (tw >= 0.999) {
		c = tb;   // ganz weich: das teure Bild wird nicht gerechnet
	} else {
		c = mix(bild(TEXTURE, UV, TEXTURE_PIXEL_SIZE), tb, tw);
	}
	if (rand_w > 0.0) {
		// Kante der Welle: feine lila Leuchtlinie mit Abtastzeilen, beim Durchlaufen ein kurzer Bildversatz
		float zeile = mod(floor(FRAGCOORD.y), 3.0) < 1.0 ? 1.0 : 0.45;
		float band = floor(UV.y * 70.0);
		float stoer = step(0.82, fract(sin(band * 12.9898 + floor(TIME * 18.0) * 7.31) * 43758.5453));
		vec3 versetzt = texture(TEXTURE, UV + vec2(stoer * 0.01, 0.0)).rgb;
		c = mix(c, versetzt, rand_w * stoer * 0.7);
		c += vec3(0.54, 0.36, 1.0) * rand_w * zeile * 0.55;
	}
	vec2 p = UV - vec2(0.5, 0.52);
	p.x *= 1.35;
	float r = smoothstep(0.32, 0.78, length(p));
	c = mix(c * vec3(1.02, 1.0, 0.97), vec3(0.02, 0.05, 0.08), r * r * 0.62);
	COLOR = vec4(c, 1.0);
}
"""

## Boden: boden.png groß gezogen (4 Felder je Bild), weiche Farbflecken darüber – wirkt gemalt, kein Kachelraster.
const BODEN_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D boden : filter_nearest, repeat_enable;
uniform sampler2D flecken : filter_linear, repeat_enable;
uniform float mass = 0.25;   // Bilder je Feld
varying vec3 welt;
void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 b = texture(boden, welt.xz * mass).rgb;
	float f1 = texture(flecken, welt.xz * 0.011).r;
	float f2 = texture(flecken, welt.xz * 0.047 + vec2(0.3, 0.7)).r;
	vec3 c = b * vec3(0.82, 0.86, 0.78) * mix(0.68, 1.2, f1) * mix(0.9, 1.08, f2);
	c = mix(c, c * vec3(1.06, 1.0, 0.82), smoothstep(0.55, 0.8, f1) * 0.5);   // trockene Flecken
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""

## Fels (Klippe, Anhöhe): Seiten aus wall_seite.png grob gezogen und gefleckt, oben Moos an der Kante, nach unten dunkler;
## Oberseiten aus boden.png. Weltkoordinaten – kein Kachelraster an den Blockgrenzen.
const FELS_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fels : filter_nearest, repeat_enable;
uniform sampler2D gras : filter_nearest, repeat_enable;
uniform sampler2D flecken : filter_linear, repeat_enable;
uniform float unten = -16.0;
uniform vec3 ton = vec3(0.78, 0.68, 0.58);   // Färbung des Felsbilds
uniform float gras_mass = 0.25;              // Bilder je Feld auf den Oberseiten
uniform float zerklueften = 1.0;             // 0 = glatte Hänge (Terrassen der Ansicht „Klippe 2“)
uniform float gras_ab = 0.7;                 // ab dieser Flachheit (Normale y) Gras statt Fels
varying vec3 welt;
varying vec3 glatt;   // Normale vor dem Zerklüften (weich) – für den Übergang Gras/Fels
void vertex() {
	glatt = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// zerklüften: Verschiebung nur nach dem Ort – an gemeinsamen Kanten gleich, also ohne Risse
	vec3 d = vec3(textureLod(flecken, w.zy * 0.05 + vec2(0.1, 0.3), 0.0).r - 0.5,
		textureLod(flecken, w.xz * 0.06 + vec2(0.7, 0.4), 0.0).r - 0.5,
		textureLod(flecken, w.xy * 0.05 + vec2(0.6, 0.2), 0.0).r - 0.5);
	vec3 d2 = vec3(textureLod(flecken, w.zy * 0.16 + vec2(0.5, 0.9), 0.0).r - 0.5, 0.0,
		textureLod(flecken, w.xy * 0.16 + vec2(0.2, 0.8), 0.0).r - 0.5);
	VERTEX += (d * vec3(3.2, 1.0, 3.2) + d2 * 1.2) * zerklueften;
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 wn = normalize(cross(dFdx(welt), dFdy(welt)));   // Facetten wie gehauener Stein
	vec3 nv = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	NORMAL = dot(nv, VIEW) < 0.0 ? -nv : nv;
	float f1 = texture(flecken, welt.xz * 0.02).r;
	vec3 gr = texture(gras, welt.xz * gras_mass).rgb * vec3(0.8, 0.88, 0.72) * mix(0.72, 1.15, f1);
	vec3 c = gr;
	// Übergang Gras/Fels weich nach der Steilheit (30.11.: keine gezackten Flecken an den Hängen)
	float steil = 1.0 - smoothstep(gras_ab - 0.1, gras_ab + 0.1, abs(normalize(glatt).y) + (f1 - 0.5) * 0.3);
	if (steil > 0.0) {
		vec2 uv = abs(wn.x) > abs(wn.z) ? welt.zy : welt.xy;
		vec3 r = texture(fels, uv * vec2(0.3, 0.45)).rgb;
		float f = texture(flecken, uv * 0.035).r;
		float f2 = texture(flecken, uv * vec2(0.02, 0.16) + vec2(0.4, 0.1)).r;   // senkrechte Rinnen
		c = r * ton * mix(0.55, 1.15, f) * mix(0.8, 1.1, f2);
		float moos = smoothstep(0.45, 0.7, texture(flecken, uv * 0.11).r) * smoothstep(-4.0, 1.5, welt.y);
		c = mix(c, vec3(0.3, 0.4, 0.2), moos * 0.55);
		c *= mix(0.4, 1.0, smoothstep(unten, unten + 18.0, welt.y));   // nach unten dunkler
		c = mix(gr, c, steil);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""

## Himmel: Verlauf aus den Bildern himmel_abend.png / himmel_nacht.png, Wolken und Sterne im Code.
const HIMMEL_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D abend : filter_linear;
uniform sampler2D nacht_bild : filter_linear;
uniform vec4 wolke : source_color = vec4(0.94, 0.75, 0.63, 1.0);
uniform float nacht = 0.0;
uniform sampler2D rauschen : repeat_enable, filter_linear;
// klippe2: Himmel als Bild (abend_bild, nacht_tafel), nach der Blickrichtung zur Grundstellung der Kamera gelegt
uniform bool bild = false;
uniform sampler2D abend_bild : filter_nearest;
uniform sampler2D nacht_tafel : filter_nearest;
uniform vec3 vorn_r = vec3(0.0, 0.0, -1.0);
uniform vec3 rechts_r = vec3(1.0, 0.0, 0.0);
uniform vec3 oben_r = vec3(0.0, 1.0, 0.0);
uniform vec2 halb = vec2(1.0, 0.6);
uniform float horizont = 0.25;   // Höhe des Horizonts (wie q.y); dort endet das Bild unten
varying vec3 welt;
void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = floor(UV * vec2(560.0, 200.0)) / vec2(560.0, 200.0);   // grob gepixelt wie die Sprites
	float v = uv.y;
	vec3 c = mix(texture(abend, vec2(0.5, v)).rgb, texture(nacht_bild, vec2(0.5, v)).rgb, nacht);
	if (bild) {
		vec3 d = normalize(welt - CAMERA_POSITION_WORLD);
		vec2 q = vec2(dot(d, rechts_r), dot(d, oben_r)) / max(dot(d, vorn_r), 0.05);
		float x = q.x / halb.x * 0.5 + 0.5;
		vec2 ga = vec2(textureSize(abend_bild, 0));
		vec2 gn = vec2(textureSize(nacht_tafel, 0));
		// Breite = Blickfeld, Höhe nach dem Seitenverhältnis des Bilds; die Unterkante knapp unter dem Horizont
		vec2 ua = vec2(x, 1.0 - (q.y - horizont + 0.03) / (2.0 * halb.x * ga.y / ga.x));
		vec2 un = vec2(x, 1.0 - (q.y - horizont + 0.03) / (2.0 * halb.x * gn.y / gn.x));
		c = mix(texture(abend_bild, clamp(ua, 0.001, 0.999)).rgb, texture(nacht_tafel, clamp(un, 0.001, 0.999)).rgb, nacht);
		uv = vec2(x, ua.y);
		v = uv.y;
	}
	float w1 = texture(rauschen, uv * vec2(1.6, 1.0) + vec2(TIME * 0.0035, 0.0)).r;
	float w2 = texture(rauschen, uv * vec2(3.2, 2.0) + vec2(TIME * 0.008, 0.37)).r;
	float m1 = smoothstep(0.52, 0.66, w1) * smoothstep(0.78, 0.3, v);
	float m2 = smoothstep(0.58, 0.7, w2) * smoothstep(0.85, 0.45, v);
	if (bild) {   // nur eine zweite, langsam ziehende Schicht, halb durchsichtig
		m1 = 0.0;
		m2 *= 0.45;
	}
	c = mix(c, wolke.rgb * 0.92, m1 * 0.6);
	c = mix(c, wolke.rgb * 1.08, m2 * 0.5);
	vec2 zelle = floor(UV * vec2(700.0, 250.0));
	float stern = step(0.996, fract(sin(dot(zelle, vec2(12.9898, 78.233))) * 43758.5453));
	c += vec3(stern) * nacht * smoothstep(0.75, 0.1, v) * (0.6 + 0.4 * sin(TIME * 3.0 + zelle.x)) * (bild ? 0.0 : 1.0);
	ALBEDO = c;
}
"""


## Höher als 16:9 (16:10, 4:3): senkrechten Bildwinkel so weiten, dass die Breite wie bei 16:9 bleibt (Brakk links
## wird nicht angeschnitten). Breiter als 16:9 bleibt die Höhe, das Bild zeigt seitlich mehr Tal – bis 2,25:1; noch
## breiter (21:9) rückt die Kamera näher, sonst sieht man links das Ende der Bühne.
const BREIT_MAX := 2.25

func _hoeher(g: Vector2) -> float:
	var v := g.x / maxf(1.0, g.y)
	return maxf(1.0, (16.0 / 9.0) / maxf(0.1, v)) * minf(1.0, BREIT_MAX / maxf(0.1, v))
