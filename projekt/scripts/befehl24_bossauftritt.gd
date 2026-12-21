class_name BefehlBossauftritt
extends CanvasLayer
## Befehl 24 – der Auftritt eines Bosses als geführte Szene (`o24.herausforderer.auftritt`). Der Kampfplatz steht, die
## Kuppel ist zu. Dann: Brakk blinkt an seinen festen Punkt, die Kamera löst sich aus seiner Sicht und zeigt, wie der
## Boss hereinkommt (jeder Typ anders), er landet, nimmt eine Pose ein und sagt einen Satz. Die Kamera gleitet zurück,
## „KAMPF“ – erst dann beginnt seine Abfolge.
## Solange die Szene läuft, ist Brakk unverwundbar und ohne Steuerung; Order24 hält Uhr und Fahrplan an, die Truppen
## stehen still. Die Zeit zählt NemesisHerausforderer.schritt (echte Sekunden), die Kamera stellt ego_modus.gd.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const FOV := 48.0
const BALKEN := 0.075             # Filmbalken oben und unten (Anteil der Bildhöhe)
## Zeitplan (echte Sekunden ab Beginn)
const BLITZ_SEK := 0.4            # Lichtblink zu Beginn
const HIN_SEK := 1.1              # so lange löst sich die Kamera aus Brakks Sicht
const KOMMT_AB := 0.8             # der Boss kommt herein …
const LANDUNG := 2.4              # … und steht
const SPRUCH_AB := 2.8
const ZURUECK_AB := 6.9           # die Kamera gleitet zurück …
const ENDE := 8.0                 # … und der Kampf beginnt
const KAMPF_VOR := 0.35           # so lange vorher steht das Signal …
const KAMPF_SEK := 1.1            # … und so lange insgesamt

const GESICHT := {"technogunner": "res://assets/neu/ui/portraet_technogunner.png", "plasmawerfer": "res://assets/neu/ui/portraet_plasmawerfer.png",
	"scharfschuetze": "res://assets/neu/ui/portraet_scharfschuetze.png", "sonde": Verrat24.SONDE}
## Pose nach der Landung: diese Zeile seines Boss-Blatts (Sonde 7: SondeBossBild.RUF)
const POSE := {"technogunner": "salve4", "plasmawerfer": "moerser", "scharfschuetze": "reihe"}
const SPRUECHE := {
	"technogunner": ["Achtzig Kilo Kanone, ein Auftrag. Rate, wer der Auftrag ist.",
		"Lauf ruhig. Ich habe den Haken mitgebracht.",
		"Ich habe deine Mauern gezählt. Für jede habe ich eine Kugel."],
	"plasmawerfer": ["Zwei Tanks, beide voll. Du bekommst den ersten.",
		"Mauern halten mich nicht auf. Sie brennen nur langsamer.",
		"Riechst du das? Gleich bist du das."],
	"scharfschuetze": ["Ich hatte dich schon dreimal im Visier. Heute drücke ich ab.",
		"Such dir eine Deckung aus. Ich warte so lange.",
		"Ein Schuss reicht. Ich habe trotzdem mehr mitgebracht."],
	"sonde": ["Meine Jäger waren zu langsam für dich, Brakk. Ich bin es nicht.",
		"Du störst meinen Zeitplan. Das beende ich jetzt persönlich.",
		"Meine Berechnung gibt dir vier Prozent. Ich habe großzügig gerundet."],
}

static var _arena_gesehen := {}   # Bossarena: zählt nur in dieser Sitzung, nichts wird gespeichert

var h: NemesisHerausforderer
var o24: Order24
var art := ""                     # Bosstyp ("sonde" für Sonde 7)
var spruch := ""                  # sein Satz (übersetzt)
var ueberspringbar := false
var protokoll: Array = []         # Prüfung: {"was", "t"} in der Reihenfolge der Szene
var _an := false
var _t := 0.0
var _steht := Vector2.ZERO        # hier kämpft er nach der Szene
var _von := Vector2.ZERO          # von hier kommt er
var _wall := Karte.KEINE          # Plasmawerfer: dieses Randstück sprengt er; Scharfschütze: auf dieser Krone steht er
var _gesprengt := false
var _gelandet := false
var _takt := 0.0
var _fenster: Verrat24 = null
var _starr: Array[Node] = []      # Truppen, die so lange stillstehen
var _flaeche: Control
var _weg0 := 1.0                  # so weit war die Kamera draußen, als es zurückging
var _blickziel := Vector3.INF
var _stoss := 0.0
var _kampf := -1.0                # >= 0: das Signal steht seit so vielen Sekunden


func _init(p_h: NemesisHerausforderer) -> void:
	h = p_h
	o24 = h.o24


func _ready() -> void:
	process_priority = 10            # nach der Kamera der HD-Ansicht
	layer = 28                       # unter dem Textfenster (31)
	HinterMenue.an(self)             # nicht vor Pause und Übersicht
	_flaeche = Control.new()
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flaeche.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flaeche.draw.connect(_malen)
	add_child(_flaeche)


## Spielt die Szene überhaupt? Im Lauf immer, in der Bossarena nach Wahl.
func gewuenscht() -> bool:
	return o24.arena == null or bool(BrakkBossarena.wahl.get("auftritt", false))


func laeuft() -> bool:
	return _an


## Schon bei der Ansage laden, damit der Auftritt nichts mehr nachlädt.
var _geladen: Array[Texture2D] = []

func vorladen() -> void:
	if _geladen.is_empty():
		for pfad: String in GESICHT.values():
			_geladen.append(load(pfad) as Texture2D)


# ------------------------------------------------------------------ Ablauf

## Der Boss ist da (noch unsichtbar bzw. draußen). `steht`: sein Platz nach der Szene.
func beginnen(p_art: String, steht: Vector2) -> void:
	_an = true
	_t = 0.0
	art = p_art
	_steht = steht
	_gesprengt = false
	_gelandet = false
	_takt = 0.0
	_weg0 = 1.0
	_blickziel = Vector3.INF
	protokoll = []
	ueberspringbar = _gesehen() > 0
	spruch = spruch_fuer(h.person, art)
	(o24.spiel.brakk_geschosse as BrakkGeschosse).leeren()
	_brakk_stellen()
	_aufstellen()
	_rangzeichen(false)
	_merke("beginn")


## Brakk an die Südseite, Blick zur Mitte (ohne Kampfplatz: er bleibt stehen und schaut zum Boss).
func _brakk_stellen() -> void:
	var kp := h.kampfplatz
	var ego: EgoModus = o24.spiel.ego
	if kp.aktiv():
		var z := kp.mitte + Vector2i(0, Werte.KAMPFPLATZ_GROESSE.y / 2 - 3)
		if not o24.karte.ist_frei(z) or not o24.karte.ist_begehbar(z):
			z = kp._frei_innen(z)
		kp._brakk_versetzen(o24.karte.mitte(z), true)
	if ego != null:
		var d := _steht - ego._fuss2d()
		ego.gier = atan2(-d.x, -d.y)
		ego.nick = 0.0


## Woher er kommt. Höhen zählen ab dem Boden (Meta `grund_bezug`), sonst spränge das Bild über den Wällen.
func _aufstellen() -> void:
	var e := h.einheit
	var kp := h.kampfplatz
	_von = _steht
	_wall = Karte.KEINE
	if kp.aktiv():
		var lu := BrakkKampfplatz.luecke("oben")
		_wall = kp.mitte + lu[0] + Vector2i.LEFT
		if art != "sonde":
			_von = o24.karte.mitte(_wall + Vector2i(0, -2))
	elif art != "sonde":
		_von = _steht + (_steht - (o24.spiel.kommandant as Kommandant).position).normalized() * 3.0 * Werte.ZELLE
	if art != "sonde":
		e.set_meta("grund_bezug", 0.0)
	if art == "scharfschuetze":
		_von = o24.karte.mitte(_wall) if _wall != Karte.KEINE else _steht
		e._sprite.self_modulate.a = 0.0
	e.position = _von
	_hebe(0.0)
	if art == "sonde":
		h.typ._hoehe = BrakkArenaKuppel.HOCH
		Ton.spiele(o24.spiel, "boss_duesenstart", -2.0)


## Ein Schritt in echten Sekunden.
func schritt(dt: float) -> void:
	_t += dt
	_truppen_halten()
	(o24.spiel.kommandant as Kommandant).unverwundbar = maxf((o24.spiel.kommandant as Kommandant).unverwundbar, 0.3)
	if _t >= KOMMT_AB and not _gelandet:
		_kommt(clampf((_t - KOMMT_AB) / (LANDUNG - KOMMT_AB), 0.0, 1.0), dt)
		if _t >= LANDUNG:
			_landen()
	elif _gelandet:
		_posieren(dt)
	if _t >= SPRUCH_AB and _t < ZURUECK_AB and _fenster == null and not protokoll.any(func(x: Dictionary) -> bool: return x["was"] == "spruch"):
		_sprechen()
	if _t >= ENDE - KAMPF_VOR and _kampf < 0.0:
		_kampf = 0.0
		Ton.spiele(o24.spiel, "alert", -3.0)
		_merke("kampf")
	if _t >= ENDE:
		_schluss()
		h._drin()


## [Leertaste]: er steht sofort, die Kamera gleitet zurück.
func ueberspringen() -> void:
	if not _an or not ueberspringbar or _t >= ZURUECK_AB:
		return
	_merke("uebersprungen")
	if not _gelandet:
		_kommt(1.0, 0.0)
		_landen()
	_fenster_zu()
	_weg0 = _draussen()
	_t = ZURUECK_AB


func _input(event: InputEvent) -> void:
	if not _an:
		return
	var t := event as InputEventKey
	var taste := t != null and t.pressed and not t.echo and t.keycode == KEY_SPACE
	if taste or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
		ueberspringen()
		get_viewport().set_input_as_handled()


## Das Duell endet, bevor die Szene fertig ist (Neustart der Bossarena).
func abbrechen() -> void:
	if _an:
		_schluss()


## Die Winkel über seinem Kopf: in der Szene aus, sonst kleben sie am oberen Balken.
func _rangzeichen(an: bool) -> void:
	var e := h.einheit
	var s := (e.get_node_or_null("Rang") if e != null and is_instance_valid(e) else null) as Sprite2D   # sprache: fest (Knotenname)
	if s != null:
		s.visible = an


func _schluss() -> void:
	_merke("ende")
	_an = false
	_fenster_zu()
	for n: Node in _starr:
		if is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_INHERIT
	_starr.clear()
	_rangzeichen(true)
	var e := h.einheit
	if e != null and is_instance_valid(e):
		if art == "sonde":
			h.typ._hoehe = Werte.BOSS_SONDE_SCHWEBE
		else:
			e.remove_meta("grund_bezug")
			e._sprite.self_modulate.a = 1.0
			if h.typ.get("bild") is NemesisBossbild:
				(h.typ.get("bild") as NemesisBossbild).ende()
		e.position = _steht
	_gesehen(1)


## Die übrigen Truppen ruhen (auch, wer gerade erst aus einer Fabrik kommt).
func _truppen_halten() -> void:
	for x: Variant in o24.spiel.einheiten:
		if is_instance_valid(x) and x != h.einheit and x != o24.spiel.kommandant and (x as Node).process_mode != Node.PROCESS_MODE_DISABLED:
			(x as Node).process_mode = Node.PROCESS_MODE_DISABLED
			_starr.append(x as Node)


## Wie oft kam dieser Bosstyp schon (Profil)? `plus` zählt weiter.
func _gesehen(plus: int = 0) -> int:
	var arena := o24.arena != null
	var zahl: Dictionary = (Profil.einstellung("boss_auftritte", {}) as Dictionary).duplicate()   # sprache: fest
	if arena:
		zahl[art] = int(zahl.get(art, 0)) + int(_arena_gesehen.get(art, 0))
	if plus > 0:
		if arena:
			_arena_gesehen[art] = int(_arena_gesehen.get(art, 0)) + plus
		else:
			zahl[art] = int(zahl.get(art, 0)) + plus
			Profil.setze_einstellung("boss_auftritte", zahl)   # sprache: fest
	return int(zahl.get(art, 0))


func _merke(was: String) -> void:
	protokoll.append({"was": was, "t": _t})


# ------------------------------------------------------------------ Der Boss

func _hebe(hoch: float) -> void:
	h.einheit.set_meta("hebt_ab", hoch)


## Hereinkommen, `a` 0..1.
func _kommt(a: float, dt: float) -> void:
	var e := h.einheit
	_takt -= dt
	match art:
		"plasmawerfer":
			const KNALL := 0.45       # davor blinkt die Ladung am Randwall
			if a < KNALL:
				if _takt <= 0.0 and _wall != Karte.KEINE:
					_takt = 0.16
					(o24.spiel.brakk_geschosse as BrakkGeschosse).aufblitzen(o24.karte.mitte(_wall), Color("ff3b3b"))
				return
			if not _gesprengt:
				_gesprengt = true
				_stoss = 1.0
				if _wall != Karte.KEINE:
					h.kampfplatz.sprengen(_wall)
					o24.spiel.effekte.rauch(o24.karte.mitte(_wall), Werte.ZELLE * 1.1, 1.6)
				_merke("gesprengt")
			e.position = _von.lerp(_steht, (a - KNALL) / (1.0 - KNALL))
			e._sprite.bewegt(true)
		"scharfschuetze":
			if _takt <= 0.0 and a < 0.2:
				_takt = 10.0
				Ton.spiele(o24.spiel, "tarnen", 0.0)
			e._sprite.self_modulate.a = a * a
			_hebe(_krone())
		"sonde":
			h.typ._wippen += dt
			h.typ._hoehe = lerpf(BrakkArenaKuppel.HOCH, Werte.BOSS_SONDE_SCHWEBE, 1.0 - pow(1.0 - a, 3.0))
			h.typ.sbild.weiter(dt, o24.spiel.kommandant)
			_hebe(h.typ.schwebe())
			if _takt <= 0.0 and o24.spiel.hd != null:
				_takt = 0.5
				Befehl24Objekte.funken(o24.spiel.hd, _ort(e.position), NemesisBossSonde.CYAN, 2.0)
		_:                            # Technogunner: in hohem Bogen über den Randwall
			e.position = _von.lerp(_steht, a)
			_hebe(4.0 * a * (1.0 - a) * 3.2)


## Höhe, auf der er nach dem Hereinkommen steht (Krone des Randwalls).
func _krone() -> float:
	return float(o24.spiel.hd.H) if o24.spiel.hd != null and _wall != Karte.KEINE and o24.karte.inhalt(_wall) == Karte.WALL else 0.0


## Staub, Bodenwelle, Ruck – und seine Namenstafel.
func _landen() -> void:
	_gelandet = true
	var e := h.einheit
	_takt = 0.0
	if art == "scharfschuetze":
		e._sprite.self_modulate.a = 1.0
	else:
		e.position = _steht
		e._sprite.bewegt(false)
		_bodenwelle()
	if h.typ.get("bild") is NemesisBossbild:
		(h.typ.get("bild") as NemesisBossbild).ausholen(str(POSE.get(art, "")))
	elif art == "sonde":
		h.typ.sbild._spiele(SondeBossBild.RUF, 1.4)
	h.namenstafel()
	_merke("landung")


func _bodenwelle() -> void:
	var p := h.einheit.position
	_stoss = maxf(_stoss, 0.9)
	NemesisSturmspur.schritt(h.einheit, true)
	NemesisSturmspur.schritt(h.einheit, false)
	o24.spiel.effekte.welle(p, 2.6 * Werte.ZELLE, BrakkKampfplatz.STAUB, "staub", 0.6)
	Ton.spiele(o24.spiel, "tf-stone", 2.0)


func _posieren(dt: float) -> void:
	var e := h.einheit
	if art == "sonde":
		h.typ._wippen += dt
		h.typ.sbild.weiter(dt, o24.spiel.kommandant)
		_hebe(h.typ.schwebe())
		return
	var bild: Variant = h.typ.get("bild")
	if _t < ZURUECK_AB:
		if bild is NemesisBossbild:
			(bild as NemesisBossbild).weiter(dt)
	elif _takt == 0.0:
		_takt = 1.0
		if bild is NemesisBossbild:
			(bild as NemesisBossbild).ende()
	if art == "scharfschuetze" and _t >= ZURUECK_AB:   # von der Krone hinunter in den Platz
		var a := clampf((_t - ZURUECK_AB) / (ENDE - ZURUECK_AB - 0.2), 0.0, 1.0)
		var davor := e.position != _steht
		e.position = _von.lerp(_steht, a)
		_hebe(lerpf(_krone(), 0.0, a) + 4.0 * a * (1.0 - a) * 0.8)
		if a >= 1.0 and davor:
			_bodenwelle()


# ------------------------------------------------------------------ Sein Satz

## Ein Benannter, der Brakk schon kennt, spricht über ihre Bilanz; sonst einer der drei Sätze seines Typs.
static func spruch_fuer(p: Dictionary, p_art: String) -> String:
	var b: Dictionary = p.get("bilanz", {})
	var er := int(b.get("er", 0))
	var brakk := int(b.get("brakk", 0))
	if p_art != "sonde" and er + brakk > 0:
		if er > brakk:
			return (Sprache.t("Es steht %d : %d für mich. Heute erhöhe ich.") % [er, brakk]) if randf() < 0.5 else Sprache.t("Beim letzten Mal lagst du am Ende unten. Gewöhn dich daran.")
		if brakk > er:
			return (Sprache.t("%d-mal hast du mich weggeschickt. Dieses Mal bleibe ich.") % brakk) if brakk > 1 else Sprache.t("Einmal hast du mich weggeschickt. Dieses Mal bleibe ich.")
		return Sprache.t("Es steht %d : %d. Heute wird nicht geteilt.") % [er, brakk]
	return Sprache.t(str((SPRUECHE.get(p_art, SPRUECHE["technogunner"]) as Array).pick_random()))


func _sprechen() -> void:
	var name := "SONDE 7" if art == "sonde" else Nemesis.voller_name(h.person)   # sprache: fest
	_fenster = Verrat24.new()
	_fenster.sperrt = false
	_fenster.lage = "unten"   # sprache: fest
	_fenster.gesichter = {name: [load(str(GESICHT.get(art, GESICHT["technogunner"]))), NemesisBossSonde.CYAN if art == "sonde" else Order24.TECHNO_FARBE]}
	_fenster.zeilen = [[name, spruch, "", ""]]
	_fenster.fertig.connect(_fenster_zu)
	o24.add_child(_fenster)
	_fenster.process_mode = Node.PROCESS_MODE_PAUSABLE
	_merke("spruch")


func _fenster_zu() -> void:
	if _fenster != null and is_instance_valid(_fenster):
		_fenster.queue_free()
	_fenster = null


# ------------------------------------------------------------------ Kamera und Bild

func _ort(p: Vector2, y: float = 0.0) -> Vector3:
	return h.kampfplatz._zu3d(p, y)


## Wie weit ist die Kamera aus Brakks Sicht heraus (0..1)?
func _draussen() -> float:
	if _t >= ZURUECK_AB:
		return _weg0 * (1.0 - BrakkLandung._glatt((_t - ZURUECK_AB) / (ENDE - ZURUECK_AB)))
	return BrakkLandung._glatt(clampf((_t - BLITZ_SEK * 0.5) / HIN_SEK, 0.0, 1.0))


## Nach der Kamera der Ansicht (Ego-Sicht: ego_modus.gd, Draufsicht: _process): von ihrer Lage hinaus zum Boss und wieder zurück (auch über die Schulter).
func kamera(k: Camera3D, echt: float) -> void:
	_stoss = maxf(0.0, _stoss - echt * 2.2)
	if not _an or h.einheit == null or not is_instance_valid(h.einheit):
		return
	var w := _draussen()
	if w <= 0.0:
		return
	var ego: EgoModus = o24.spiel.ego
	if w > 0.15 and ego != null and ego.schulter != null:
		ego.schulter.verbergen(maxf(0.05, echt * 1.5))
	var e := h.einheit
	var buehne := _ort(_von if art == "scharfschuetze" else _steht)   # hier spielt die Szene
	var vor := _ort(h.kampfplatz._fuss()) - buehne
	vor.y = 0.0
	vor = vor.normalized()
	var quer := Vector3(-vor.z, 0.0, vor.x)
	var ran := clampf(_t / ZURUECK_AB, 0.0, 1.0)      # langsam heran
	var ort := buehne + vor * lerpf(4.4, 2.9, ran) + quer * lerpf(1.8, 0.9, ran) + Vector3(0, lerpf(1.7, 0.75, ran), 0)
	var ziel := _ort(e.position, float(e.get_meta("hebt_ab", 0.0)) + 0.5)
	ziel.y -= ort.distance_to(ziel) * 0.06            # etwas tiefer zielen: er steht über dem Textfenster
	_blickziel = ziel if _blickziel == Vector3.INF else _blickziel.lerp(ziel, 1.0 - exp(-7.0 * echt))
	var soll := Transform3D.IDENTITY.translated(ort).looking_at(_blickziel, Vector3.UP)
	k.global_transform = _zwischen(k.global_transform, soll, w)
	if _stoss > 0.0:
		var m := _stoss * _stoss * EgoLebendig.wackeln() * 0.12
		var z := Time.get_ticks_msec() * 0.001
		k.global_position += Vector3(sin(z * 61.0), sin(z * 47.0 + 1.3), sin(z * 53.0 + 2.1)) * m
	k.fov = lerpf(k.fov, FOV, w)


## Zwischen zwei Kameras ohne Schräglage: Ort gerade, Drehung und Neigung einzeln.
static func _zwischen(a: Transform3D, b: Transform3D, f: float) -> Transform3D:
	var wa := a.basis.get_euler()
	var wb := b.basis.get_euler()
	return Transform3D(Basis.from_euler(Vector3(lerpf(wa.x, wb.x, f), lerp_angle(wa.y, wb.y, f), lerp_angle(wa.z, 0.0, f))), a.origin.lerp(b.origin, f))


func _process(delta: float) -> void:
	if _an and o24.spiel.ego == null and o24.spiel.hd != null:
		kamera(o24.spiel.hd.kamera, delta / maxf(Engine.time_scale, 0.01))
	if _kampf >= 0.0:
		_kampf += delta / maxf(Engine.time_scale, 0.01)
		if _kampf >= KAMPF_SEK:
			_kampf = -1.0
		_flaeche.queue_redraw()
	elif _an or _bild_da:
		_flaeche.queue_redraw()


var _bild_da := false   # steht noch etwas auf der Fläche, das ein letztes Mal geleert werden muss

func _malen() -> void:
	_bild_da = _an
	var g := _flaeche.size
	if _an:
		var b := g.y * BALKEN * _draussen()
		_flaeche.draw_rect(Rect2(0, 0, g.x, b), Color.BLACK)
		_flaeche.draw_rect(Rect2(0, g.y - b, g.x, b), Color.BLACK)
		var blitz := 1.0 - _t / BLITZ_SEK
		if blitz > 0.0:
			_flaeche.draw_rect(Rect2(Vector2.ZERO, g), Color(0.8, 0.95, 1.0, 0.75 * blitz * blitz))
		if _gelandet and _t < ENDE - KAMPF_VOR:
			o24.tafeln.male(_flaeche, g.x * 0.5, g.y * BALKEN + 14.0)   # das HUD mit den Tafeln ist aus
		if ueberspringbar and _t < ZURUECK_AB:
			Stil.schreibe_mittig(_flaeche, Vector2(g.x * 0.5, g.y - b * 0.5 + 5.0), tr("[Leertaste] überspringen"), 15, Color("7f98a6"))
	if _kampf >= 0.0:
		var auf := clampf(_kampf / 0.14, 0.0, 1.0)
		var deck := clampf((KAMPF_SEK - _kampf) / 0.35, 0.0, 1.0)
		var m := Vector2(g.x * 0.5, g.y * 0.36)
		_flaeche.draw_rect(Rect2(m.x - g.x * 0.5 * auf, m.y - 34.0, g.x * auf, 48.0), Color(0.03, 0.02, 0.06, 0.55 * deck))
		Stil.schreibe_mittig(_flaeche, m, tr("KAMPF"), 44, Color(NemesisHerausforderer.SAEULE_FARBE.lightened(0.15), deck))
