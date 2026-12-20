class_name MgBild
extends Node2D
## Bild der MG-Stellung (Sonde 7): Sockel je Ausbaustufe, darin die echte Grundfigur der Besatzung,
## davor Rand und Anbauteile je Wahl, ganz vorn das Geschütz. Nur Anzeige, keine Regeln (die stehen in mg_stellung.gd).
## Beim Schuss fährt das Geschütz zurück und wirft eine Hülse aus, die Truppe springt ins Nest, ein Ausbau federt nach.
## Fußpunkt = Position des Knotens (Feldmitte + 14). Das Blatt baut werkzeuge/mg_stellung_bild.py.

const BLATT := "tuerme/mg_stellung.png"   # sprache: fest
const ZELLE := Vector2(80, 72)
const SPALTEN := 4
const MASSSTAB := 1.5
const VERSATZ := Vector2(-42, -66)   # Fußpunkt im Blatt: (42, 66)
## Reihenfolge im Blatt: 0–3 Sockel je Stufe, danach diese Ausbaustände (Rand und Anbauteile), dann die Geschütze dazu.
const STAENDE: Array[String] = ["", "takt", "wucht", "takt+streuung", "takt+lafette", "wucht+streuung", "wucht+lafette",
	"sperrfeuer", "huelsenregen", "leuchtspur", "kuehlkreislauf", "splittergurt", "ladeschuss", "railgun", "ausguck"]
## Ausbau „Zweiter Platz“: breiterer Sockel auf eigenem Blatt (werkzeuge/mg_doppel_bild.py), Zellen 0–3 Sockel, dann wie oben.
const BLATT_DOPPEL := "tuerme/mg_doppel.png"   # sprache: fest
const ZELLE_DOPPEL := Vector2(96, 72)
const VERSATZ_DOPPEL := Vector2(-50, -66)
const DOPPEL: Array[String] = ["doppel", "doppel+streuung", "doppel+lafette", "doppel:sperrfeuer", "doppel:splittergurt",
	"doppel:leuchtspur", "gespann"]
const DOPPEL_LINKS := 12.0                # so viel weiter außen sitzt das Geschütz (Bildschirmpunkte)
const FIGUR_VERSATZ := Vector2(6, -5)     # Platz der Truppe hinter dem Geschütz (Bildpunkte der Figur, Maßstab 2)
const PLAETZE := [Vector2(-2, -5), Vector2(15, -4)]   # dasselbe mit zwei Plätzen: am Geschütz, dahinter
const MUENDUNG := Vector2(-46, -53)       # Laufende, Blick nach links
const MUENDUNG_LAFETTE := Vector2(-46, -59)
const HUELSE_AUS := Vector2(-4, -44)     # Auswurf am Verschluss
const MOERSER := Vector2(36, -62)         # Öffnung des Mörsers (Ladeschuss)
const ZEICHEN_HOCH := 9.0                 # Fabrikzeichen über dem Kopf (Bildpunkte der Figur, Oberkante ihrer Zelle = 0)
const DREHEN_AB := 12.0                   # erst ab so vielen Pixeln zur anderen Seite wendet das Nest
## HD-2D: Alle Ebenen stehen am selben Fußpunkt; so viele Felder rückt jede zur Kamera.
const HD_FIGUR := 0.05
const HD_FIGUR_2 := 0.07
const HD_VORN := 0.10
const HD_GESCHUETZ := 0.15
const RUECK_SEK := 0.11                   # Rückstoß: sofort hinten, dann nach vorn
const RUECK_WEG := {false: 2.0, true: 4.0}   # Bildpunkte im Blatt, true = schweres Geschütz
const SPRUNG_SEK := 0.34                  # Truppe springt ins Nest
const SPRUNG_VON := Vector2(-15, 0)       # von außen hinter dem Nest (Bildpunkte der Figur)
const SPRUNG_HOCH := 15.0
const FEDER_SEK := 0.2                    # Landung und Ausbau: kurz gestaucht
const HUELSE_SEK := 0.45

var spiel: Node
var zelle := Vector2i.ZERO
var rechts := false        # Geschütz zeigt nach rechts (das Blatt zeigt nach links)
var _sockel: Sprite2D
var _vorn: Sprite2D
var _geschuetz: Sprite2D
var _rueck := 0.0          # Restzeit des Rückstoßes
var _rueck_weg := 0.0
var _feder := 0.0          # Restzeit des Nachfederns
var _feder_tief := 0.0
var _stufe := -1           # gezeigte Ausbaustufe (-1 = noch keine)
var _huelsen: Array = []   # fliegende Hülsen: [Start, Flugrichtung x, Alter]
var _figur: Figur          # auf dem ersten Platz
var _plaetze: Array = [{}, {}]   # je Platz: "wer" (Objekt-Kennung der Truppe), "figur", "sprung" (Restzeit), "zeichen"
var _doppel := false


func richte_ein(s: Node, z: Vector2i) -> void:
	spiel = s
	zelle = z
	_sockel = _ebene(0.0)
	_vorn = _ebene(HD_VORN)
	_geschuetz = _ebene(HD_GESCHUETZ)
	if str(spiel.phantom_modus) == "angriff":
		var p := Sprite2D.new()   # Punkt über dem Nest: besetzt oder leer (main._mg_besetzt_zeigen)
		p.name = "Besetzt"   # sprache: fest
		p.centered = false
		p.scale = Vector2(3, 3)
		p.offset = Vector2(-3, -34)
		p.texture = Platzhalter.punkte(0, 1)
		add_child(p)
	_aktualisiere()


static func ausschnitt(nr: int, doppel: bool = false) -> Rect2:
	var zg := ZELLE_DOPPEL if doppel else ZELLE
	return Rect2(Vector2(nr % SPALTEN, nr / SPALTEN) * zg, zg)


## Die drei Ebenen eines Ausbaustands: Sockel, Vorderrand, Geschütz (Nummern im Blatt, für DOPPEL im zweiten Blatt).
static func ebenen(schluessel: String) -> Array[int]:
	var liste := DOPPEL if DOPPEL.has(schluessel) else STAENDE
	var nr := maxi(0, liste.find(schluessel))
	return [stufe_von(schluessel), 4 + nr, 4 + liste.size() + nr]


## Ausbaustand als Schlüssel aus STAENDE: "", "takt", "takt+streuung" oder die Sonderform.
static func stand(wahl: Array) -> String:
	if wahl.size() > 2 and str(wahl[0]) == "doppel" and str(wahl[2]) != "gespann":
		return "doppel:" + str(wahl[2])
	match wahl.size():
		0:
			return ""
		1:
			return str(wahl[0])
		2:
			return "%s+%s" % [wahl[0], wahl[1]]
	return str(wahl[2])


## Ausbaustufe (0–3) zu einem Schlüssel aus STAENDE.
static func stufe_von(schluessel: String) -> int:
	if DOPPEL.has(schluessel):
		return 1 if schluessel == "doppel" else (2 if schluessel.contains("+") else 3)
	var nr := STAENDE.find(schluessel)
	return 0 if nr <= 0 else (1 if nr <= 2 else (2 if nr <= 6 else 3))


func _ebene(vor: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(Werte.NEU + BLATT)
	s.centered = false
	s.region_enabled = true
	s.scale = Vector2(MASSSTAB, MASSSTAB)
	s.set_meta("hd_vor", vor)
	add_child(s)
	return s


func _process(delta: float) -> void:
	_rueck = maxf(0.0, _rueck - delta)
	_feder = maxf(0.0, _feder - delta)
	for p: Dictionary in _plaetze:
		if float(p.get("sprung", 0.0)) > 0.0:
			p["sprung"] = maxf(0.0, float(p["sprung"]) - delta)
			if p["sprung"] == 0.0:
				_federn(0.16)
				_staub(0.5)
	for h: Array in _huelsen:
		h[2] += delta
	_huelsen = _huelsen.filter(func(h: Array) -> bool: return h[2] < HUELSE_SEK)
	_aktualisiere()


func _aktualisiere() -> void:
	var wahl: Array = spiel.karte.mg_wahl.get(zelle, [])
	var nr := ebenen(stand(wahl))
	_doppel = not wahl.is_empty() and str(wahl[0]) == "doppel"
	if _stufe >= 0 and wahl.size() > _stufe:
		_federn(0.28)
		_staub(0.9)
		Ton.am_ort(spiel, "mg_ausbau", global_position)
	_stufe = wahl.size()
	_zeige(_sockel, nr[0])
	_zeige(_vorn, nr[1])
	_zeige(_geschuetz, nr[2], roundf(_rueck_weg * _rueck / RUECK_SEK))
	var tief := _feder_tief * sin(PI * _feder / FEDER_SEK)
	var gr := Vector2(1.0 + tief * 0.5, 1.0 - tief) * MASSSTAB
	for s: Sprite2D in [_sockel, _vorn, _geschuetz]:
		if s.scale != gr:
			s.scale = gr
	_zeige_besatzung()


## `rueck`: so viele Bildpunkte vom Ziel weg (Rückstoß).
func _zeige(s: Sprite2D, nr: int, rueck := 0.0) -> void:
	var r := ausschnitt(nr, _doppel)
	if s.region_rect != r:
		s.region_rect = r
		s.texture = load(Werte.NEU + (BLATT_DOPPEL if _doppel else BLATT))
	if s.flip_h != rechts:
		s.flip_h = rechts
	var v := VERSATZ_DOPPEL if _doppel else VERSATZ
	var o := Vector2(-r.size.x - v.x - rueck if rechts else v.x + rueck, v.y)
	if s.offset != o:
		s.offset = o


## Die Grundfigur der Truppenart, genau wie sie ohne Ausbau auf der Karte steht – mit „Zweiter Platz“ zwei nebeneinander.
## Wer sitzt, behält seinen Platz, auch wenn der andere fällt. Im Phantom-Angriff bleibt die gegnerische Besatzung
## verborgen (dort zeigt weiter der Punkt, ob jemand drin ist).
func _zeige_besatzung() -> void:
	var da: Array[Einheit] = []
	if str(spiel.phantom_modus) != "angriff":
		da = spiel.mg_stellung.besatzungen(zelle)
	for p: Dictionary in _plaetze:
		if p.has("wer") and not da.any(func(e: Einheit) -> bool: return e.get_instance_id() == p["wer"]):
			(p["figur"] as Node).queue_free()
			p.clear()
	for e in da:
		if _plaetze.any(func(p: Dictionary) -> bool: return p.get("wer", 0) == e.get_instance_id()):
			continue
		for i in 2:
			var art := MgStellung.truppe(e)
			if not _plaetze[i].has("wer") and art != "" and (i == 0 or _doppel):
				_setze_hin(i, e, art)
				break
	_figur = _plaetze[0].get("figur")
	for i in 2:
		if _plaetze[i].has("wer"):
			_stelle(i)


func _setze_hin(i: int, e: Einheit, art: String) -> void:
	var f := Figur.new()
	f.einrichten(Werte.EINHEITEN[art])
	f.position = Vector2.ZERO
	f.set_meta("hd_vor", HD_FIGUR if i == 0 else HD_FIGUR_2)
	add_child(f)
	move_child(f, _sockel.get_index() + 1 + (1 if i == 1 and _plaetze[0].has("wer") else 0))
	_plaetze[i] = {"wer": e.get_instance_id(), "figur": f, "sprung": SPRUNG_SEK, "fabrik": e.fabrik_zelle}
	Ton.am_ort(spiel, "mg_einstieg", global_position)


func _stelle(i: int) -> void:
	var f: Figur = _plaetze[i]["figur"]
	f.flip_h = not rechts   # Figuren sind nach rechts gezeichnet
	var t := 1.0 - float(_plaetze[i]["sprung"]) / SPRUNG_SEK
	var platz: Vector2 = PLAETZE[i] if _doppel else FIGUR_VERSATZ
	var weg := (platz - SPRUNG_VON * (1.0 - t)) * Vector2(-1.0 if rechts else 1.0, 1.0)
	f.offset = (Vector2(-24, -48) + weg + Vector2(0, -SPRUNG_HOCH * 4.0 * t * (1.0 - t))).round()
	# Zwei Plätze: ein Fähnchen in der Farbe der Fabrik zeigt, woher jeder kommt
	var z := f.get_node_or_null("Zeichen") as Sprite2D
	if z == null:
		z = Sprite2D.new()
		z.name = "Zeichen"   # sprache: fest
		z.texture = _zeichen_bild()
		z.centered = false
		f.add_child(z)
	z.visible = _doppel
	z.set_meta("hd_vor", HD_GESCHUETZ)
	z.modulate = TurmPfade.fabrik_farbe(spiel, _plaetze[i]["fabrik"])
	z.offset = f.offset + Vector2(24 - 3, ZEICHEN_HOCH)


## Kleine Raute mit dunklem Rand; weiß, die Farbe kommt über modulate.
static var _zeichen: ImageTexture

static func _zeichen_bild() -> ImageTexture:
	if _zeichen == null:
		var b := Image.create(7, 7, false, Image.FORMAT_RGBA8)
		for y in 7:
			for x in 7:
				var d := absi(x - 3) + absi(y - 3)
				if d <= 3:
					b.set_pixel(x, y, Color.WHITE if d < 3 else Color("150520"))
		_zeichen = ImageTexture.create_from_image(b)
	return _zeichen


## Das Nest schießt auf einen Punkt `dx` Pixel neben sich: bei Bedarf wenden.
func schaut(dx: float) -> void:
	if absf(dx) > DREHEN_AB:
		rechts = dx > 0.0


## Ein Schuss: Geschütz fährt zurück, die Truppe spielt ihre Schussbewegung, eine Hülse fliegt nach hinten weg.
func feuert(pause: float) -> void:
	var wahl: Array = spiel.karte.mg_wahl.get(zelle, [])
	_rueck = RUECK_SEK
	_rueck_weg = RUECK_WEG[schwer(wahl)]
	for p: Dictionary in _plaetze:
		if p.has("wer") and float(p["sprung"]) <= 0.0:
			(p["figur"] as Figur).angriff(pause)
	if stand(wahl) != "railgun":
		_huelsen.append([_punkt(HUELSE_AUS - _weiter_links()), 1.0 if not rechts else -1.0, 0.0])


## Schweres Geschütz (auf der Lafette, auch Railgun): mehr Rückstoß, tieferer Klang.
static func schwer(wahl: Array) -> bool:
	return wahl.size() > 1 and str(wahl[1]) == "lafette"


func _federn(tief: float) -> void:
	_feder = FEDER_SEK
	_feder_tief = tief


func _staub(groesse: float) -> void:
	HeldFx.zeige(spiel, "staub", global_position - Vector2(0, 14), Color.WHITE, 0.0, groesse)


## Fliegende Hülsen auf die Zeichenebene des Nests (mg_stellung.gd `_zeichne`).
func zeichne_huelsen(c: Node2D) -> void:
	for h: Array in _huelsen:
		var t: float = h[2] / HUELSE_SEK
		var p: Vector2 = ((h[0] as Vector2) - c.global_position + Vector2(float(h[1]) * 26.0 * t, 46.0 * t * t - 34.0 * t)).round()
		c.draw_rect(Rect2(p + Vector2(-2, -2), Vector2(5, 4)), Color("6b4a12"))
		c.draw_rect(Rect2(p + Vector2(-1, -1), Vector2(3, 2)), Color("ffd34d"))


## Laufende als Kartenpunkt, in HD-2D dort, wo es am aufrechten Bild erscheint.
func muendung() -> Vector2:
	var wahl: Array = spiel.karte.mg_wahl.get(zelle, [])
	var v := MUENDUNG_LAFETTE if wahl.size() > 1 and str(wahl[1]) == "lafette" else MUENDUNG
	return _punkt(v - _weiter_links())


func _weiter_links() -> Vector2:
	return Vector2(DOPPEL_LINKS, 0) if _doppel else Vector2.ZERO


func moerser() -> Vector2:
	return _punkt(MOERSER)


func _punkt(v: Vector2) -> Vector2:
	return spiel.bild_punkt(global_position, Vector2(-v.x, v.y) if rechts else v)
