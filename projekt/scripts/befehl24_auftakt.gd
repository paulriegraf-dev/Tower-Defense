class_name Befehl24Auftakt
extends CanvasLayer
## Befehl 24 – der Auftakt als Szene: Brakk landet ein Stück vor dem Appellplatz, auf dem die Drei schon stehen, geht
## sichtbar zu ihnen hin, spricht mit Sonde 7 (Hologramm) und wird verraten. Danach dreht er sich in Fluchtrichtung und
## die Kamera gleitet in die Sicht des Spielers.
## Den Text führt Verrat24 (Fenster unten), die Regeln (Schild, Schuss, Schock) Order24; hier liegen Weg, Kamera,
## Hologramme, Namen und Filmbalken. Einstellungen je Zeile: viertes Feld in Verrat24.ZEILEN.
## Zwei Fassungen (Werte.ROGUE_INTRO): „film“ zeigt alles von außen – Landung, Gang, ein ruhiges Bild für das ganze
## Gespräch; „ego“ bleibt in Brakks Augen – er blinkt in Sprüngen über das leere Feld zum Appell, Sonde 7 steht als
## riesiges Hologramm über den Dreien; nur zum Einsturz fährt die Kamera nach außen (`_hinaus`).
## Bis zum Verrat ist die Bühne leer (Befehl24Einsturz), die Sicht also frei.
## Die Kamera bleibt die ganze Szene auf einer Seite der Linie Brakk – Appell, auf der freieren (`_seite_waehlen`); die
## Seitenbilder der Figuren werden passend zur Kamera gespiegelt (`_spiegeln`).

const Stil := preload("res://scripts/ui/ui_stil.gd")
const BLENDE_SEK := 1.3           # Gleiten von einer Einstellung zur nächsten
const FOV := 48.0
const BALKEN := 0.075             # Filmbalken oben und unten (Anteil der Bildhöhe)
const BLINK_SEK := 4.4            # Dauer der Ankunft in der Ego-Fassung
const BLINK := [[0.0, 15.0, 5.5], [1.5, 9.5, 0.82], [2.4, 4.5, 0.82], [3.3, 0.0, 0.82]]   # [Beginn, Felder vor dem Platz, Augenhöhe]
const HINAUS_AB := 0.9            # Ego-Fassung, Einsturz: so lange dreht er sich noch mit eigenen Augen um …
const HINAUS_SEK := 1.5           # … dann so lange hinaus (und später wieder hinein)
const BLINK_FLUG := 0.16          # so lange dauert ein Sprung
const MERKER := "user://rogue_intro.cfg"
## „wechsel“: diese vier reihum, bei jedem Start die nächste. Namen mit „_ganz“: Sonde 7 in voller Gestalt statt als Büste.
const FASSUNGEN: Array[String] = ["film_ganz", "ego", "film", "ego_ganz"]
## Brakks Spielfigur aus dem Normalmodus mit nachgezeichnetem Gesicht (rechts sein Auge, links das künstliche).
const BRAKK_BILD := {"blatt": "res://assets/neu/anfuehrer/brakk_auftakt.png", "blatt_links": "res://assets/neu/anfuehrer/brakk_auftakt_links.png",
	"zelle": 88, "bilder": [5, 8], "fuss": 1, "angriff_dauer": 0.6, "massstab": 1.5}
const HOLO_GANZ := "res://assets/neu/truppen/sonde_holo_%s.png"
const PROBEN := [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]   # Winkel (Bogenmaß), unter denen ein Weg zum Appellplatz gesucht wird

var o24: Order24
var verrat: Verrat24 = null
var aus_augen := false            # Ego-Fassung
var _aussen := Transform3D.IDENTITY   # Außensicht beim Einsturz
var _aussen_w := 0.0              # 0 = in seinen Augen, 1 = außen
var ganz := false                 # Sonde 7 in voller Gestalt
var _gewaehlt := false
var zustand := ""                 # "" aus · bereit (Landung) · gang · gespraech · uebergabe
var platz := Vector2.ZERO         # hier steht Brakk im Gespräch (Order24.brakk_start)
var start := Vector2.ZERO         # hier landet er
var leute: Array[Einheit] = []
var _t := 0.0                     # Sekunden im Zustand
var _bild := "gang"               # laufende Einstellung
var _bild_t := 0.0
var _von := Transform3D.IDENTITY  # Kamera beim Wechsel der Einstellung
var _jetzt := Transform3D.IDENTITY
var _ohne_blende := true
var _gier_flucht := 0.0
var _dauer := 1.0
var _balken := 0.0
var _namen := 0.0
var _schritt := 0.0
var _flaeche: Control
var _holo: BefehlHologramm = null
var _spricht := ""
var _blitz := 0.0                 # Blink: Lichtblitz 0..1
var _sprung := 0                  # so viele Sprünge sind getan
var _papiere: Sprite3D = null
var _papier_an := 0.0
var _papier_soll := 0.0
var _stoss := 0.0
var _meldung: Array = []          # [Text, Sekunden] für danach
var _bogen := false               # große Drehung: um Brakk herum statt geradeaus
var _einsturz: Befehl24Einsturz = null   # leere Bühne bis zum Verrat
var _kulisse: Array[Sprite3D] = []       # Bäume und Findlinge am Kartenrand, die ins Bild ragen können
var _seite := 1.0                # Kameraseite: 1 = quer rechts der Blickrichtung zum Appell, -1 = links


func _init(e: Order24) -> void:
	o24 = e


func _ready() -> void:
	layer = 28                       # unter der Landung (29) und dem Textfenster (31)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flaeche = Control.new()
	_flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flaeche.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flaeche.draw.connect(_malen)
	add_child(_flaeche)


## Welche Fassung läuft diesmal? „wechsel“: bei jedem Start die andere. Vor `aufstellen` (Landung).
func waehlen() -> void:
	_gewaehlt = true
	var wahl := OS.get_environment("TD_INTRO") if OS.get_environment("TD_INTRO") != "" else Werte.ROGUE_INTRO
	if wahl == "wechsel":
		var c := ConfigFile.new()
		c.load(MERKER)
		var n := int(c.get_value("intro", "naechste", 0)) % FASSUNGEN.size()
		wahl = FASSUNGEN[n]
		c.set_value("intro", "naechste", n + 1)
		c.save(MERKER)
	aus_augen = wahl.begins_with("ego")
	ganz = wahl.ends_with("_ganz")


func _brakk_bild(an: bool) -> void:
	var b: Kommandant = o24.spiel.kommandant
	if b == null or not is_instance_valid(b) or b._sprite == null:
		return
	b._sprite._blatt = {}
	b._sprite.einrichten(BRAKK_BILD if an else b.daten)
	b._sprite.stehen_sek = 2.4 if an else float(b.daten.get("stehen_sek", 0.0))


func laeuft() -> bool:
	return zustand != ""


# ------------------------------------------------------------------ Aufstellung und Weg

## Vor der Landung bzw. vor dem Gespräch: die Drei stellen sich auf, Brakk kommt ein Stück davor an.
func aufstellen() -> void:
	if laeuft() or o24.verrat_fertig or o24.verrat_ueberspringen:
		return
	if not _gewaehlt:
		waehlen()
	var k: Kommandant = o24.spiel.kommandant
	platz = k.position
	start = platz if aus_augen else _startplatz()
	_seite = _seite_waehlen()
	leute = o24.appell_stellen(platz)
	_einsturz = Befehl24Einsturz.new(o24, platz, HINAUS_AB + HINAUS_SEK * 0.8 if aus_augen else Befehl24Einsturz.VORLAUF)
	_kulisse.clear()
	var feld := Rect2(0, 0, Werte.SPALTEN, Werte.ZEILEN)
	for n: Node in (o24.spiel.hd as HdAnsicht).get_children():
		if n is Sprite3D and (n as Sprite3D).visible and not feld.has_point(Vector2((n as Sprite3D).position.x, (n as Sprite3D).position.z)):
			_kulisse.append(n)
	var ego: EgoModus = o24.spiel.ego
	ego._setze_fuss(start)
	var d := platz - start if start != platz else _zum_hq()
	ego.gier = atan2(-d.x, -d.y)
	ego.nick = -0.08
	_gier_flucht = _flucht_gier()
	_brakk_bild(true)
	_wechsel("bereit")
	_einstellung("gang", true)


func _zum_hq() -> Vector2:
	var m: Vector2 = o24.schild_mitten[0] if not o24.schild_mitten.is_empty() else o24.karte.mitte(o24.karte.basis)
	return (m - platz).normalized()


## So weit wie möglich vom Schild weg, höchstens ROGUE_GANG Felder, auf freier gerader Strecke (sonst bleibt er am Platz).
func _startplatz() -> Vector2:
	var weg := -_zum_hq()
	var bester := platz
	var wenigste := INF
	for kurz: float in [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0]:
		for w: float in PROBEN:
			var p := platz + weg.rotated(w) * (Werte.ROGUE_GANG - kurz) * Werte.ZELLE
			if not _strecke_frei(p):
				continue
			var wert := kurz * 2.0 + absf(w) * 2.0
			if wert < wenigste:
				wenigste = wert
				bester = p
	return bester


## Auf welcher Seite stehen weniger Wälle und Fabriken? Dort fährt die Kamera.
func _seite_waehlen() -> float:
	var q := _zum_hq()
	var zahl := {1.0: 0.0, -1.0: 0.0}
	for s: float in zahl:
		for laengs: float in [-4.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0]:
			for quer: float in [0.7, 1.4, 2.1, 2.8, 3.5]:
				var z: Vector2i = o24.karte.zelle_bei(platz + (q * laengs + q.orthogonal() * -s * quer) * Werte.ZELLE)
				if (o24.spiel.hd as HdAnsicht).ist_hoch(z) or o24.spiel.fabriken.has(z):
					zahl[s] += 1.0
	return -1.0 if zahl[-1.0] < zahl[1.0] else 1.0


func _strecke_frei(p: Vector2) -> bool:
	var karte: Karte = o24.karte
	var n := ceili(p.distance_to(platz) / (0.25 * Werte.ZELLE))
	for i in n + 1:
		var z := karte.zelle_bei(platz.lerp(p, float(i) / n))
		if not karte.in_karte(z) or not karte.ist_begehbar(z) or not karte.ist_frei(z):
			return false
	return karte.sicht_frei(p, platz)


## Blick in Fluchtrichtung: die ersten Felder des Wegs zum Myriaden-HQ.
func _flucht_gier() -> float:
	var karte: Karte = o24.karte
	var weg: Array = o24.karte.einheiten_weg(karte.zelle_bei(platz), o24._erreichbar_nahe(Werte.ANGRIFFS_ZELLE, karte.zelle_bei(platz)))
	var d := -_zum_hq()
	for i in range(2, mini(weg.size(), 9)):   # so weit voraus, wie er den Weg von hier aus sieht
		if karte.sicht_frei(platz, karte.mitte(weg[i] as Vector2i)):
			d = (karte.mitte(weg[i] as Vector2i) - platz).normalized()
	return atan2(-d.x, -d.y)


# ------------------------------------------------------------------ Ablauf

func _wechsel(neu: String) -> void:
	zustand = neu
	_t = 0.0


## Nach der Landung: der Gang zum Appell. Das Textfenster wartet, bis er da ist.
func beginnen(v: Verrat24) -> void:
	aufstellen()                     # ohne Landung (Weiterspielen nach Classic): hier
	verrat = v
	verrat.wartet = true
	verrat.zeile_beginnt.connect(_zeile)
	_dauer = 0.6 if aus_augen else maxf(0.4, start.distance_to(platz) / Werte.ZELLE / Werte.ROGUE_GANG_TEMPO)
	_wechsel("gang")


func _zeile(z: Array) -> void:
	_spricht = str(z[0])
	if _holo != null and _spricht == "SONDE 7":
		_holo.geste(str(z[2]))
	if z.size() > 3 and str(z[3]) != "":
		_einstellung(str(z[3]))
	if str(z[2]) == "akte":
		_papier_soll = 1.0
		Ton.spiele(o24.spiel, "ui-fenster-auf", -4.0)
	elif str(z[2]) == "anlegen":
		_papier_soll = 0.0
	elif str(z[2]) == "einsturz" and _einsturz != null:
		_einsturz.fallen()


## Eine Meldung, die sonst hinter dem Textfenster läge: erst zeigen, wenn die Szene vorbei ist.
func melde_danach(text: String, sek: float) -> void:
	if laeuft():
		_meldung = [text, sek]
	else:
		o24.spiel.melde(text, sek)


func stoss(k: float) -> void:
	_stoss = k


## Das Gespräch ist vorbei (oder übersprungen): in die Sicht des Spielers gleiten, Blick in Fluchtrichtung.
func uebergeben(schnell: bool) -> void:
	if not laeuft():
		return
	var ego: EgoModus = o24.spiel.ego
	ego._setze_fuss(platz)
	ego.gier = _gier_flucht
	ego.nick = -0.08
	ego.brakk._sprite.bewegt(false)
	_von = _jetzt
	_dauer = 0.6 if schnell or aus_augen else Werte.ROGUE_UEBERGABE
	_papier_soll = 0.0
	if _einsturz != null:
		_einsturz.fallen()
		_einsturz.tempo = 8.0 if schnell else 2.0
	verrat = null
	_wechsel("uebergabe")


## Ohne Szene (Test, Schnellstart): alles zurück auf Anfang.
func abbrechen() -> void:
	if not laeuft():
		return
	(o24.spiel.ego as EgoModus)._setze_fuss(platz)
	_schluss()


func _schluss() -> void:
	_brakk_bild(false)
	for n: Node3D in [_holo, _papiere]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_holo = null
	_papiere = null
	leute.clear()
	if _einsturz != null:
		_einsturz.ende()
		_einsturz = null
	_sicht_frei(Vector3.ZERO, Vector3.ZERO, false)
	_kulisse.clear()
	_balken = 0.0
	_flaeche.queue_redraw()
	zustand = ""
	if not _meldung.is_empty():
		o24.get_tree().create_timer(6.0).timeout.connect(o24.spiel.melde.bind(_meldung[0], _meldung[1]))   # erst nach dem Fluchthinweis
		_meldung = []


## Jedes Bild in Echtzeit (von Order24._process).
func weiter(echt: float) -> void:
	if not laeuft():
		return
	_t += echt
	_stoss = maxf(0.0, _stoss - echt * 2.2)
	if _einsturz != null:
		_einsturz.weiter(echt)
		_stoss = maxf(_stoss, _einsturz.stoesse)
		_einsturz.stoesse = 0.0
	var ego: EgoModus = o24.spiel.ego
	match zustand:
		"gang":
			var a := clampf(_t / _dauer, 0.0, 1.0)
			if verrat == null or not verrat.wartet:
				a = 1.0              # weitergeblättert
			var p := start.lerp(platz, a)
			ego._setze_fuss(p)
			_spiegeln()
			_schritte(echt)
			if a >= 1.0:
				_wechsel("gespraech")
				if verrat != null:
					verrat.wartet = false
		"uebergabe":
			if _t >= _dauer:
				_schluss()
				return
	var balken_soll := 0.0 if zustand == "uebergabe" or ego.landet() else 1.0
	_balken = move_toward(_balken, balken_soll, echt * 2.0)
	_namen = move_toward(_namen, 1.0 if _bild == "trio" and zustand == "gespraech" else 0.0, echt * 2.5)
	_hologramme(echt)
	_flaeche.queue_redraw()


func _schritte(echt: float) -> void:
	_schritt -= echt
	if _schritt <= 0.0:
		_schritt = 0.36
		Ton.spiele(o24.spiel, "hit-thud", -22.0)


# ------------------------------------------------------------------ Kamera

func _einstellung(name: String, sofort := false) -> void:
	if name == _bild and not sofort:
		return
	_bogen = "einsturz" in [_bild, name]
	_bild = name
	_bild_t = 0.0
	_von = _jetzt
	_ohne_blende = sofort or (name == "runde" and not aus_augen)   # harter Schnitt ins Gespräch, kein Schwenk


func _ort(p: Vector2, y: float = 0.0) -> Vector3:
	return (o24.spiel.ego as EgoModus)._zu3d(p, y)


## Nach der Ego-Kamera und vor der Landung: die Landung gleitet dadurch von selbst in die erste Einstellung.
func kamera(k: Camera3D, echt: float) -> void:
	if not laeuft():
		return
	var ego: EgoModus = o24.spiel.ego
	var figur: Node3D = ego.hd._bilder.get(ego.brakk._sprite.get_instance_id())
	if figur != null:
		figur.visible = zeigt_brakk()
	ego.brakk._sprite.bewegt(zustand == "gang")
	_spiegeln()
	if ego.schulter != null and zustand != "uebergabe":
		ego.schulter.verbergen(maxf(0.05, echt * 1.5))
	_bild_t += echt
	var soll := _augen(k) if aus_augen else _blick(_bild, _bild_t)
	if aus_augen:
		if zustand == "uebergabe":
			k.global_transform = _von.interpolate_with(k.global_transform, BrakkLandung._glatt(_t / _dauer))
			return
		var w := _hinaus(echt)
		if w > 0.0:
			soll = _zwischen(soll, _aussen, w)
		_jetzt = soll
		_sicht_frei(soll.origin, ego._fuss3d(), w > 0.0)
		k.global_transform = soll
		_ruetteln(k)
		k.fov = lerpf(k.fov + 45.0 * _blitz, FOV, w)
		return
	if zustand == "uebergabe":
		var f := BrakkLandung._glatt(_t / _dauer)
		k.fov = lerpf(FOV, k.fov, f)
		k.global_transform = _um_brakk(_von, k.global_transform, f)
		return
	var e := 1.0 if _ohne_blende else BrakkLandung._glatt(_bild_t / BLENDE_SEK)
	if e >= 1.0:
		_jetzt = soll
	elif _bogen:
		_jetzt = _um_brakk(_von, soll, e)
		_jetzt = _jetzt.looking_at(_blickpunkt(_von, soll, e), Vector3.UP)
	else:
		_jetzt = _von.interpolate_with(soll, e)
	var landet := ego.landung != null and ego.landung.laeuft() and not ego.landung.figur_fertig()
	_sicht_frei(_jetzt.origin, ego._fuss3d(), not landet)
	k.global_transform = _jetzt
	_ruetteln(k)
	k.fov = FOV


## Ego-Fassung beim Einsturz: er dreht sich zum Feld um, dann fährt die Kamera aus seinem Kopf zurück und hoch in die
## Außensicht, damit man die Wälle fallen sieht; mit der nächsten Zeile gleitet sie wieder hinein. 0 = Augen, 1 = außen.
func _hinaus(echt: float) -> float:
	var an := _bild == "einsturz" and zustand == "gespraech"
	if an:
		_aussen = _blick("einsturz", maxf(0.0, _bild_t - HINAUS_AB))
	if not an or _bild_t >= HINAUS_AB:
		_aussen_w = move_toward(_aussen_w, 1.0 if an else 0.0, echt / HINAUS_SEK)
	return BrakkLandung._glatt(_aussen_w)


## Zwischen zwei Kameras ohne Schräglage: Ort gerade, Drehung und Neigung einzeln.
func _zwischen(a: Transform3D, b: Transform3D, f: float) -> Transform3D:
	var wa := a.basis.get_euler()
	var wb := b.basis.get_euler()
	return Transform3D(Basis.from_euler(Vector3(lerpf(wa.x, wb.x, f), lerp_angle(wa.y, wb.y, f), 0.0)), a.origin.lerp(b.origin, f))


func _ruetteln(k: Camera3D) -> void:
	if _stoss > 0.0:
		var w := _stoss * _stoss * EgoLebendig.wackeln() * 0.12
		var z := Time.get_ticks_msec() * 0.001
		k.global_position += Vector3(sin(z * 61.0), sin(z * 47.0 + 1.3), sin(z * 53.0 + 2.1)) * w


## Ego-Fassung: Brakks Augen. Erst die Sprünge über das Feld, dann ruhiger Blick auf die Drei und Sonde 7; mit dem
## Verrat dreht er sich einmal zum Feld um, zuletzt in Fluchtrichtung.
func _augen(k: Camera3D) -> Transform3D:
	var q := _zum_hq()
	var vorn := atan2(-q.x, -q.y)
	var gier := vorn
	var nick := 0.0
	var ort := _ort(platz, EgoModus.AUGE)
	_blitz = 0.0
	if zustand == "bereit":
		var i := 0
		while i + 1 < BLINK.size() and _t >= float(BLINK[i + 1][0]):
			i += 1
		var f := clampf((_t - float(BLINK[i][0])) / BLINK_FLUG, 0.0, 1.0) if i > 0 else 1.0
		var von: Array = BLINK[maxi(i - 1, 0)]
		var weg := lerpf(float(von[1]), float(BLINK[i][1]), f)
		ort = _ort(platz - q * minf(weg, _platz_hinten()) * Werte.ZELLE, lerpf(float(von[2]), float(BLINK[i][2]), f))
		nick = -0.16 if i == 0 else 0.03
		_blitz = 1.0 - clampf((_t - float(BLINK[i][0])) / 0.4, 0.0, 1.0) if i > 0 else 0.0
		if i > _sprung:
			_sprung = i
			_stoss = 0.5
			Ton.spiele(o24.spiel, Befehl24Objekte.beam_klang(), -6.0)
			for n in 2:
				Befehl24Objekte.funken(o24.spiel.hd, _ort(platz - q * (float(BLINK[i][1]) - 1.2) * Werte.ZELLE), Order24.TECHNO_FARBE if n == 0 else EgoModus.LICHT, 3.0)
	elif _bild == "einsturz":
		var d := _zum_feld()
		gier = atan2(-d.x, -d.z)
		nick = 0.06
	elif _bild == "flucht":
		gier = _gier_flucht
		nick = -0.08
	var ego: EgoModus = o24.spiel.ego
	if zustand == "bereit":
		ego.gier = gier
		ego.nick = nick
	else:                            # weich nachführen, eine große Drehung dauert gut eine Sekunde
		var a := 1.0 - exp(-k.get_process_delta_time() / maxf(Engine.time_scale, 0.01) * 2.6)
		ego.gier = lerp_angle(ego.gier, gier, a)
		ego.nick = lerpf(ego.nick, nick, a)
	ort.y += 0.012 * sin(Time.get_ticks_msec() * 0.0016)   # Atmen
	return Transform3D(Basis.from_euler(Vector3(ego.nick, ego.gier, 0.0)), ort)


## So viele Felder Platz sind hinter Brakk bis zum Kartenrand.
func _platz_hinten() -> float:
	var q := -_zum_hq()
	var z := o24.karte.zelle_bei(platz)
	var n := 0.0
	while n < 20.0 and o24.karte.in_karte(z + Vector2i((q * (n + 1.5)).round())):
		n += 0.5
	return n


func _zum_feld() -> Vector3:
	var b := (o24.spiel.ego as EgoModus)._fuss3d()
	return Vector3(Werte.SPALTEN * 0.45 - b.x, 0.0, Werte.ZEILEN * 0.5 - b.z).normalized()


## Nichts vom Kartenrand steht zwischen Kamera und Brakk oder direkt vor der Linse.
func _sicht_frei(kam: Vector3, ziel: Vector3, an: bool) -> void:
	var a := Vector2(kam.x, kam.z)
	var ab := Vector2(ziel.x, ziel.z) - a
	for s: Sprite3D in _kulisse:
		var p := Vector2(s.position.x, s.position.z)
		var f := clampf((p - a).dot(ab) / maxf(0.01, ab.length_squared()), 0.0, 1.0)
		s.visible = not an or p.distance_to(a + ab * f) > 2.0


## Alle schauen einander an, von welcher Seite auch gefilmt wird (die Bilder zeigen nach rechts).
func _spiegeln() -> void:
	var b: Kommandant = o24.spiel.kommandant
	var hier := _ort(b.position)
	var hin := _ort(platz + _zum_hq() * 2.1 * Werte.ZELLE)
	if zustand == "uebergabe" or _bild == "flucht":
		hin = hier + Vector3(-sin(_gier_flucht), 0.0, -cos(_gier_flucht))
	b._sprite.flip_h = _bild_x(hin) < _bild_x(hier)
	for e: Variant in leute:
		if is_instance_valid(e):
			(e as Einheit)._sprite.flip_h = _bild_x(hier) < _bild_x(_ort((e as Einheit).position))


## Wie weit rechts im Bild liegt `p`?
func _bild_x(p: Vector3) -> float:
	var l := _jetzt.affine_inverse() * p
	return l.x / maxf(0.1, -l.z)


## Brakks Figur von außen: nicht, solange ihn die Landung noch zusammensetzt, und nicht mehr kurz vor seinen Augen.
func zeigt_brakk() -> bool:
	var l: BrakkLandung = (o24.spiel.ego as EgoModus).landung
	if l != null and l.laeuft():
		return l.figur_fertig()
	if aus_augen:                    # erst, wenn die Kamera aus seinem Kopf heraus ist
		return _aussen_w > 0.0 and zustand == "gespraech" and _jetzt.origin.distance_to(_ort(platz, EgoModus.AUGE)) > 1.2
	if zustand == "gespraech":
		return _bild != "trio" or _bild_t < BLENDE_SEK * 0.5   # bei „trio“ schaut man auf die Drei, sonst steht er im Bild
	return zustand != "uebergabe" or _t < _dauer * 0.6


## Einstellungen. Achsen: `v` = von Brakk zum Appell, `s` = quer dazu auf die Kameraseite.
func _blick(name: String, t: float) -> Transform3D:
	var ego: EgoModus = o24.spiel.ego
	var b := ego._fuss3d()
	var q := _zum_hq()
	var v := Vector3(q.x, 0.0, q.y)
	var s := _quer()
	var appell := _ort(platz + q * 2.1 * Werte.ZELLE)
	var zug := minf(t * 0.05, 0.5)   # langsames Ziehen, damit das Bild lebt
	var ort := b
	var ziel := b
	match name:
		"gang":                      # schräg hinter ihm, der Appell und der Schild vor ihm
			ort = b - v * 3.0 + s * 2.4 + Vector3(0, 1.9, 0)
			ziel = b + v * 1.8 + Vector3(0, 0.5, 0)
		"trio":                      # langsam an den Dreien entlang
			ort = appell - v * 2.5 + s * (1.6 - zug * 1.6) + Vector3(0, 0.95, 0)
			ziel = appell + s * 0.1 + Vector3(0, 0.45, 0)
		"runde":                     # das ganze Gespräch in einem Bild: die Drei, Sonde 7 über ihnen, Brakk
			ort = b.lerp(appell, 0.42) - v * 0.5 + s * (3.8 - minf(t * 0.012, 0.4)) + Vector3(0, 0.95, 0)
			ziel = b.lerp(appell, 0.42) + Vector3(0, 0.6, 0)
		"schild":                    # tief hinter Brakk, die Kuppel schließt sich über dem HQ
			ort = b - v * (3.2 + zug) + s * 1.9 + Vector3(0, 1.3, 0)
			ziel = appell + v * 1.6 + Vector3(0, 0.45, 0)
		"einsturz":                  # hoch hinter Brakk, Blick über das ganze Feld: dort fällt die Verteidigung herab
			var feld := _zum_feld()
			ort = b - feld * (3.4 + minf(t * 0.3, 1.5)) + Vector3(0, 3.2 + minf(t * 0.5, 2.5), 0)
			ziel = b + feld * 2.5
		"flucht":                    # von der Appellseite auf Brakk, hinter ihm der Weg hinaus
			var f := Vector3(-sin(_gier_flucht), 0.0, -cos(_gier_flucht))
			ort = b - f * (2.6 + zug) + s * 1.2 + Vector3(0, 1.5, 0)
			ziel = b + f * 2.0 + Vector3(0, 0.5, 0)
	if _einsturz == null or _einsturz.t >= 0.0:
		ort = _frei(ziel, ort)
	ziel.y -= ort.distance_to(ziel) * 0.06   # etwas tiefer zielen: die Figuren stehen über dem Textfenster
	return Transform3D.IDENTITY.translated(ort).looking_at(ziel, Vector3.UP)


## Steht ein Wall zwischen Kamera und Ziel (oder sie selbst darin), hebt sie sich darüber.
func _frei(ziel: Vector3, ort: Vector3) -> Vector3:
	var hd: HdAnsicht = o24.spiel.hd
	var hoch := ort.y
	for i in range(3, 13):
		var a := float(i) / 12.0
		var p := ziel.lerp(ort, a)
		var z := Vector2i(floori(p.x), floori(p.z))
		if not o24.karte.in_karte(z):
			continue
		var blockt: float = hd.H + 0.25 if hd.ist_hoch(z) else (1.5 if o24.spiel.fabriken.has(z) else 0.0)
		if blockt > p.y:
			hoch = maxf(hoch, ziel.y + (blockt - ziel.y) / a)
	for ecke: Vector2 in [Vector2(0.4, 0.0), Vector2(-0.4, 0.0), Vector2(0.0, 0.4), Vector2(0.0, -0.4)]:
		if hd.ist_hoch(Vector2i(floori(ort.x + ecke.x), floori(ort.z + ecke.y))):
			hoch = maxf(hoch, hd.H + 0.4)   # nicht mit der Nase an der Mauer
	return Vector3(ort.x, minf(hoch, 5.0), ort.z)


## Im Bogen schaut die Kamera in der Mitte der Fahrt auf Brakk, an beiden Enden dorthin, wohin die Einstellung zeigt.
func _blickpunkt(von: Transform3D, nach: Transform3D, f: float) -> Vector3:
	var b := (o24.spiel.ego as EgoModus)._fuss3d() + Vector3(0, 0.3, 0)
	var p0 := von.origin - von.basis.z * von.origin.distance_to(b)
	var p1 := nach.origin - nach.basis.z * nach.origin.distance_to(b)
	return p0.lerp(b, f * 2.0) if f < 0.5 else b.lerp(p1, f * 2.0 - 1.0)


## Übergabe als Bogen um Brakk statt mitten durch ihn.
func _um_brakk(von: Transform3D, nach: Transform3D, f: float) -> Transform3D:
	var b := (o24.spiel.ego as EgoModus)._fuss3d()
	var x := von.interpolate_with(nach, f)
	var r0 := Vector2(von.origin.x - b.x, von.origin.z - b.z)
	var r1 := Vector2(nach.origin.x - b.x, nach.origin.z - b.z)
	var w := lerp_angle(r0.angle(), r1.angle() if r1.length() > 0.2 else r0.angle(), f)
	var r := lerpf(r0.length(), r1.length(), f)
	x.origin = Vector3(b.x + cos(w) * r, lerpf(von.origin.y, nach.origin.y, f), b.z + sin(w) * r)
	return x


# ------------------------------------------------------------------ Hologramme

## Von außen hinter der Linie Brakk – Appell, aus seinen Augen riesig über den Dreien.
func _holo_ort() -> Vector3:
	var q := _zum_hq()
	if aus_augen:
		return _ort(platz + q * 3.0 * Werte.ZELLE)
	return _ort(platz + q * 1.15 * Werte.ZELLE) - _quer() * 0.9


func _quer() -> Vector3:
	var q := _zum_hq()
	return Vector3(-q.y, 0.0, q.x) * _seite


func _papier_ort() -> Vector3:
	if aus_augen:
		return _ort(platz + _zum_hq() * 1.1 * Werte.ZELLE) + _quer() * 0.42 + Vector3(0, 0.86, 0)
	return _ort(platz + _zum_hq() * 0.48 * Werte.ZELLE) + Vector3(0, 0.72, 0)


func _hologramme(echt: float) -> void:
	var da := zustand == "gespraech" and (not _bild in ["einsturz", "flucht"] if aus_augen else _bild != "trio")   # in der Ego-Fassung stünde sie der Außensicht im Weg
	if da and _holo == null:
		_holo_bauen()
	if _holo == null:
		return
	_holo.weiter(echt, 1.0 if da else 0.0, _spricht == "SONDE 7", not aus_augen and _bild_x(_ort(platz)) < _bild_x(_holo.position))
	_papier_an = move_toward(_papier_an, _papier_soll if da and _bild == "runde" else 0.0, echt * 1.4)
	var lauf := float(Time.get_ticks_msec()) * 0.001
	_papiere.visible = _papier_an > 0.01
	_papiere.position.y = _papier_ort().y + 0.02 * sin(lauf * 2.3)
	var m := _papiere.material_override as ShaderMaterial
	m.set_shader_parameter("da", _papier_an * 0.97)
	m.set_shader_parameter("lauf", lauf * 0.4)


func _holo_bauen() -> void:
	var hd: HdAnsicht = o24.spiel.hd
	if ganz:                         # die Zelle ist höher als die Figur darin
		_holo = BefehlHologramm.new(3.1 if aus_augen else 2.0, -0.1 if aus_augen else -0.12, HOLO_GANZ % ("front" if aus_augen else "seite"))
	else:
		_holo = BefehlHologramm.new(2.0, 0.85) if aus_augen else BefehlHologramm.new(1.35, 0.3)
	hd.add_child(_holo)
	_holo.position = _holo_ort()
	var bild := _papier_bild()
	_papiere = Sprite3D.new()
	_papiere.texture = bild
	_papiere.pixel_size = (0.3 if aus_augen else 0.4) / 28.0
	_papiere.modulate = Color(0.62, 0.95, 1.0)
	_papiere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := BefehlHologramm._stoff(BrakkLandung.FIGUR_SHADER)
	m.set_shader_parameter("bild", bild)
	m.set_shader_parameter("da", 0.0)
	_papiere.material_override = m
	_papiere.visible = false
	hd.add_child(_papiere)
	_papiere.position = _papier_ort()
	Ton.spiele(o24.spiel, "ladestrahl_laden", -12.0)


## Zwei Blätter übereinander: Kopfzeile, Textzeilen, Unterschrift und das rote Siegel des Rats.
static func _papier_bild() -> ImageTexture:
	var b := Image.create(26, 28, false, Image.FORMAT_RGBA8)
	b.fill_rect(Rect2i(5, 0, 20, 25), Color("7fa8b8"))
	b.fill_rect(Rect2i(1, 3, 20, 25), Color("16323f"))
	b.fill_rect(Rect2i(2, 4, 18, 23), Color("d8f6ff"))
	b.fill_rect(Rect2i(4, 6, 10, 2), Color("16323f"))
	for i in 5:
		b.fill_rect(Rect2i(4, 10 + i * 2, [13, 11, 14, 9, 12][i], 1), Color("5f8ea0"))
	b.fill_rect(Rect2i(4, 23, 7, 1), Color("16323f"))
	b.fill_rect(Rect2i(13, 20, 5, 5), Color("ff4a5e"))
	b.fill_rect(Rect2i(15, 22, 1, 1), Color("ffe0e4"))
	return ImageTexture.create_from_image(b)


# ------------------------------------------------------------------ Filmbalken und Namen

func _malen() -> void:
	var g := _flaeche.size
	if _blitz > 0.0:                 # Blink: heller Schein und Lichtstreifen, die aus der Bildmitte schießen
		_flaeche.draw_rect(Rect2(Vector2.ZERO, g), Color(Order24.TECHNO_FARBE.lightened(0.5), 0.55 * _blitz * _blitz))
		for i in 40:
			var r := Vector2.from_angle(TAU * float(i) / 40.0 + float(hash(i) % 10) * 0.02)
			var ab := g.y * (0.28 + 0.1 * float(hash(i * 7) % 5) + 0.5 * (1.0 - _blitz))
			_flaeche.draw_line(g / 2.0 + r * ab, g / 2.0 + r * (ab + g.y * 0.45 * _blitz), Color(EgoModus.LICHT, 0.8 * _blitz), 3.0)
	if _balken <= 0.0 and _namen <= 0.0:
		return
	var h := g.y * BALKEN * BrakkLandung._glatt(_balken)
	_flaeche.draw_rect(Rect2(0, 0, g.x, h), Color.BLACK)
	_flaeche.draw_rect(Rect2(0, g.y - h, g.x, h), Color.BLACK)
	if _namen <= 0.0:
		return
	var k: Camera3D = (o24.spiel.hd as HdAnsicht).kamera
	for i in leute.size():
		var e: Variant = leute[i]
		if not is_instance_valid(e):
			continue
		var name := Nemesis.voller_name(o24.nemesis.person_von(e as Einheit))
		var p := _ort((e as Einheit).position, 0.95)
		var da := clampf(_namen * 2.0 - 0.4 * i, 0.0, 1.0)   # einer nach dem anderen
		if name == "" or da <= 0.0 or k.is_position_behind(p):
			continue
		var m := k.unproject_position(p)
		m.y -= 34.0 * (i % 2)            # versetzt, damit sich lange Namen nicht überdecken
		var b := Stil.breite(name, 24) + 20.0
		_flaeche.draw_rect(Rect2(m.x - b / 2.0, m.y - 22.0, b, 30.0), Color(0.03, 0.06, 0.1, 0.72 * da))
		Stil.schreibe_mittig(_flaeche, m, name, 24, Color(Werte.NEMESIS_UMRISS.lightened(0.3), da))
