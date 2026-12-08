class_name HeldWaffenbild
extends RefCounted
## 7.12. (Block B1, Paul): Ego-Bilder der Anführer Sonde 7 und Irrtürmer im Brakk-Mode – nach dem Muster von
## BrakkWaffenbild. Je Bild ein Streifen gleich großer Zellen (BILDER), dazu die Anker (Mündung, Griff = Drehpunkt,
## Handkanten) in Bildpunkten der Zelle. Bewegung per Code wie bei Brakk: Laufen wippt, in der Luft sinken die Hände,
## Tumble schwingt mit, Schuss = Hochreißen (Drehung um den Griff) und kleiner Bildstoß.
## Ärmel: Die Bilder enden mit den Ärmeln am Zellrand (Sonde 7) oder mit einer geraden Schnittkante (Irrtürmer). Beim
## Laden werden die Randpunkte der Ärmel in Armrichtung verlängert (AERMEL), damit beim Wippen nichts abgeschnitten
## wirkt; die Zelle bekommt dafür links, rechts und unten PAD Bildpunkte Rand.
## Größe: Werte.EGO_HELD_MASSSTAB je Anführer (ganze Bildschirmpunkte je Bildpunkt). Fehlt eine Datei, zeichnet das Kit
## seine alten Platzhalter (Rückfall). Teil des Kits (`kit.bild`), nur Sonde 7 und Irrtürmer.

const PAD := 48

## zelle: Kantenlänge, n: Bilder, mitte_x: Bildmitte als Anteil der Bildschirmbreite, unten: diese Bildzeile sitzt am
## unteren Bildschirmrand. anker: Bildpunkte der Zelle. aermel: [Kante, von, bis, Richtung, innen, ab] – Kante "unten"
## (unterster Bildpunkt je Spalte ab Zeile `ab`), "links"/"rechts" (Bildpunkte am Zellrand); Richtung = Armrichtung;
## innen: so viele Schritte gegen die Armrichtung holt die Farbe, wenn der Randpunkt Kontur einer Schnittkante ist.
const BILDER := {
	# 0 Ruhe · 1 Schuss mit Mündungsblitz · 2–4 Rückstoß · 5–7 Nachladen (Zelle leer, Schacht leer, neue Zelle) · 8 Laser
	# 8.12. (Paul): neue Haltung im Boomer-Shooter-Stil – rechts unten, Mündung zur Bildmitte (vorher quer, mp_alt.png)
	# 8.12. (Paul, zweiter Blick): „fuellung“ = Energiezelle im Bild (Bereich); sie leert sich sichtbar mit dem Magazin
	# 8.12. (Paul: „Design zu einfach“): neue MP im Stil der Vanu-Waffen (dunkel, kantig, Cyan-Lichtleisten, Energiekern;
	# PixelLab aus der alten, alte als mp_v1.png). „fuellung“ = die Lichtschlitze am Lauf: sie erlöschen mit dem Magazin.
	"mp": {"pfad": "res://assets/neu/ego/sonde/mp.png", "zelle": 128, "n": 9, "mitte_x": 0.7, "unten": 112, "fuellung": Rect2i(20, 14, 76, 50),
		"anker": {"muendung": Vector2(22, 22), "griff": Vector2(92, 100), "hand": Vector2(30, 80), "dps": Vector2(110, 104)},
		"aermel": [["links", 108, 127, Vector2(-0.8, 1.0), 0, 0], ["unten", 0, 40, Vector2(-0.8, 1.0), 0, 120],
			["unten", 104, 127, Vector2(0.5, 1.0), 0, 120], ["rechts", 100, 127, Vector2(0.5, 1.0), 0, 0]]},
	# 8.12. (Paul): linker Handschuh von Sonde 7 – hebt sich beim Ringwechsel, aus dem Emitter steigt der Holo-Ring
	"hand_holo": {"pfad": "res://assets/neu/ego/sonde/hand_holo.png", "zelle": 128, "n": 1, "mitte_x": 0.32, "unten": 119,
		"anker": {"emitter": Vector2(33, 75), "holo": Vector2(42, 34), "griff": Vector2(30, 110)},
		# 8.12. (Paul: „linker Arm beim Schild heben unsauber, abgeschnitten“): der Unterarm endet links senkrecht
		# (x 8, Zeilen 90–118) – auch diese Kante schräg nach links unten verlängern
		"aermel": [["unten", 4, 80, Vector2(-0.6, 1.0), 2, 100], ["links", 88, 119, Vector2(-1.0, 0.75), 2, 0]]},
	# 0 Ruhe · 1 Schuss · 2–4 Rückstoß · 5–7 Nachladen · 8 Rauch
	# 8.12. (Paul): Schrot, Sondengewehr und Luftschlag neu im Stil der MP (rechts unten, Mündung zur Mitte; alte als *_alt.png)
	"schrot": {"pfad": "res://assets/neu/ego/sonde/schrot.png", "zelle": 128, "n": 9, "mitte_x": 0.7, "unten": 98,
		"anker": {"muendung": Vector2(26, 28), "griff": Vector2(88, 96), "hand": Vector2(40, 80), "dps": Vector2(110, 104)},
		"aermel": [["unten", 10, 58, Vector2(-0.8, 1.0), 2, 95], ["unten", 90, 125, Vector2(0.5, 1.0), 2, 95]]},
	# 8.12. (dritte Runde, Paul: „ausgefallener, nicht zu realistisch, zwei Varianten“): gleiche Haltung, PixelLab –
	# Paul wählte den rotierenden Energiekern mit vier Läufen (nicht den Nadelwerfer). Welches Bild gilt:
	# EgoSonde.SCHROT_BILD. 5–7 Nachladen: die Leuchtteile erlöschen und laufen von unten wieder voll.
	"schrot_kern": {"pfad": "res://assets/neu/ego/sonde/schrot_kern.png", "zelle": 128, "n": 9, "mitte_x": 0.7, "unten": 98,
		"anker": {"muendung": Vector2(18, 26), "griff": Vector2(88, 96), "hand": Vector2(40, 80), "dps": Vector2(110, 104), "kern": Vector2(63, 53)},
		"aermel": [["unten", 10, 58, Vector2(-0.8, 1.0), 2, 95], ["unten", 90, 125, Vector2(0.5, 1.0), 2, 95]]},
	# 7.12. (B2): 0 Ruhe · 1 Schuss · 2–4 Rückstoß · 5–7 Kern lädt auf · 8 voll geladen
	"sondengewehr": {"pfad": "res://assets/neu/ego/sonde/sondengewehr.png", "zelle": 128, "n": 9, "mitte_x": 0.66, "unten": 117,
		"anker": {"muendung": Vector2(8, 19), "griff": Vector2(92, 100), "hand": Vector2(40, 85), "dps": Vector2(110, 108)},
		"aermel": [["unten", 4, 58, Vector2(-0.8, 1.0), 2, 100], ["unten", 86, 127, Vector2(0.5, 1.0), 2, 100],
			["rechts", 100, 127, Vector2(0.5, 1.0), 0, 0]]},
	# 7.12. (B2): 0 Ruhe · 1 Schuss · 2–4 Rückstoß · 5–7 Trommel lädt · 8 bereit
	# 8.12. (Paul: „darf beidhändig sein, die Ausrichtung war das Problem“): beidhändiger Trommelwerfer in der Haltung der MP
	# (Rohr nach vorn zur Bildmitte; PixelLab aus der neuen MP; Vorgänger luftschlag_v2.png und luftschlag_seite.png).
	# 0 Ruhe · 1 Schuss · 2–4 Rückstoß · 5–7 Trommel lädt (Zellen glimmen auf) · 8 bereit
	"luftschlag": {"pfad": "res://assets/neu/ego/sonde/luftschlag.png", "zelle": 128, "n": 9, "mitte_x": 0.7, "unten": 112,
		"anker": {"muendung": Vector2(16, 18), "griff": Vector2(92, 100), "hand": Vector2(30, 80), "dps": Vector2(110, 104)},
		"aermel": [["links", 118, 127, Vector2(-0.8, 1.0), 0, 0], ["unten", 0, 39, Vector2(-0.8, 1.0), 0, 120],
			["unten", 105, 127, Vector2(0.5, 1.0), 0, 120], ["rechts", 106, 127, Vector2(0.5, 1.0), 0, 0]]},
	# 8.12. (Paul: „Schild halten wie auf den Bildern“): linker Unterarm mit großem Energieschild (Rahmen dunkel-violett,
	# Cyan-Kern, hellblaue Energiefläche; PixelLab aus dem Handschuh). Ein Bild; Heben, Größe und Treffer aus Code.
	# 8.12. (Paul: „links wie eine Falte“, dann „Stil wie vorher, als Projektion aus dem Unterarm“): flacher, eckiger
	# Energieschild mit Panzerplatten am Rand, vom Emitter am Unterarm projiziert (PixelLab, 192er Zelle)
	"schild": {"pfad": "res://assets/neu/ego/sonde/schild.png", "zelle": 192, "n": 1, "mitte_x": 0.24, "unten": 186,
		"anker": {"griff": Vector2(50, 118), "mitte": Vector2(100, 90), "emitter": Vector2(68, 108)},
		"aermel": [["links", 148, 191, Vector2(-0.9, 1.0), 2, 0], ["unten", 0, 36, Vector2(-0.9, 1.0), 2, 160]]},
	# 8.12. (Paul): Handpistole von Sonde 7 (Schild und Pistole; PixelLab aus dem MP-Bild): 0 Ruhe · 1 Schuss ·
	# 2–4 Rückstoß · 5–7 Nachladen (sackt weg) · 8 Ruhe
	"pistole": {"pfad": "res://assets/neu/ego/sonde/pistole.png", "zelle": 128, "n": 9, "mitte_x": 0.7, "unten": 116,
		"anker": {"muendung": Vector2(54, 44), "griff": Vector2(84, 98), "hand": Vector2(76, 100), "dps": Vector2(110, 112)},   # 8.12.: neues Design (alte als pistole_v1.png)
		"aermel": [["unten", 84, 127, Vector2(0.6, 1.0), 2, 100], ["rechts", 96, 127, Vector2(0.6, 1.0), 0, 0]]},
	# 0 Ruhe · 1 Schuss-Stern · 2–4 Rückstoß · 5–8 Aufladen (Schaltkreise glühen bis weiß)
	# 8.12. (Paul): nur noch der rechte Arm (kommt von rechts unten, zeigt zur Mitte); die linke Hand ist eigenes Bild
	"finger": {"pfad": "res://assets/neu/ego/irrtuermer/finger.png", "zelle": 128, "n": 9, "mitte_x": 0.73, "unten": 106,   # 8.12. (Paul: „Arm wirkt sehr lang“): tiefer und weiter rechts
		"anker": {"muendung": Vector2(52, 33), "griff": Vector2(92, 92), "hand": Vector2(62, 62), "dps": Vector2(110, 110)},
		"aermel": [["unten", 70, 121, Vector2(0.75, 1.0), 2, 90], ["rechts", 78, 121, Vector2(0.75, 1.0), 2, 0]]},
	# 8.12. (Paul): linke Hand mit Armband – vier Fassungen = Held-Satz (Ringe), hebt sich beim Ringwechsel und beim Hack
	"hand_links": {"pfad": "res://assets/neu/ego/irrtuermer/hand_links.png", "zelle": 128, "n": 1, "mitte_x": 0.27, "unten": 121,
		"anker": {"s0": Vector2(33.5, 72.5), "s1": Vector2(37.5, 73.5), "s2": Vector2(41.5, 75.5), "s3": Vector2(44.5, 77.0),
			"holo": Vector2(50, 18), "handflaeche": Vector2(50, 48), "griff": Vector2(30, 110)},
		"aermel": [["unten", 4, 50, Vector2(-0.5, 1.0), 2, 100]]},
	# beide Fingerpistolen (Überladen): links der Hautfinger, rechts der Handschuh
	"doppel": {"pfad": "res://assets/neu/ego/irrtuermer/doppel.png", "zelle": 96, "n": 1, "mitte_x": 0.6, "unten": 88,
		"anker": {"muendung": Vector2(43, 33), "muendung2": Vector2(60, 23), "griff": Vector2(48, 60), "hand": Vector2(12, 84), "dps": Vector2(84, 84)},
		"aermel": [["unten", 4, 40, Vector2(-0.8, 1.0), 2, 80], ["unten", 56, 94, Vector2(0.5, 1.0), 2, 80]]},
	# 8.12. (Paul: „links bei Q die reguläre Hand“): linke Hautfinger-Hand aus „doppel“ (gleiche Lage), mit Armband
	"finger_links": {"pfad": "res://assets/neu/ego/irrtuermer/finger_links.png", "zelle": 96, "n": 1, "mitte_x": 0.4, "unten": 90,
		"anker": {"muendung": Vector2(43, 31), "griff": Vector2(20, 80)},
		"aermel": [["unten", 4, 40, Vector2(-0.8, 1.0), 2, 80]]},
	# Schnippen + Zeigen (Hierher)
	"schnipp": {"pfad": "res://assets/neu/ego/irrtuermer/schnipp.png", "zelle": 96, "n": 1, "mitte_x": 0.6, "unten": 88,
		"anker": {"muendung": Vector2(63, 30), "griff": Vector2(48, 62), "hand": Vector2(12, 84), "dps": Vector2(84, 84)},
		"aermel": [["unten", 4, 30, Vector2(-0.8, 1.0), 2, 80], ["unten", 62, 94, Vector2(0.4, 1.0), 2, 80]]},
}

static var _bilder := {}          # Name -> Array[ImageTexture] ([] = Datei fehlt)
static var _fuell := {}           # Name -> je Bild die Bildpunkte der Energiezelle (von oben nach unten), siehe „fuellung“

var ego: EgoModus
var af := ""
var schuss_ms := -100000
var _letzt := {}                  # zuletzt gezeichnet: {"name", "o", "dreh", "winkel", "px"}


func _init(e: EgoModus, p_af: String) -> void:
	ego = e
	af = p_af


static func da(name: String) -> bool:
	return not bilder(name).is_empty()


static func anzahl(name: String) -> int:
	return int(BILDER[name]["n"])


static func zelle(name: String) -> int:
	return int(BILDER[name]["zelle"])


static func anker(name: String, was: String) -> Vector2:
	return (BILDER[name]["anker"] as Dictionary).get(was, Vector2.ZERO)


## Alle Bilder eines Streifens mit Ärmelverlängerung (einmal gebaut).
static func bilder(name: String) -> Array:
	if not _bilder.has(name):
		_bilder[name] = _baue(name)
	return _bilder[name]


static func _baue(name: String) -> Array:
	var d: Dictionary = BILDER[name]
	var pfad: String = d["pfad"]
	if not ResourceLoader.exists(pfad):
		return []
	var src := (load(pfad) as Texture2D).get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var c := int(d["zelle"])
	var aus: Array = []
	for i in int(d["n"]):
		var img := Image.create(c + 2 * PAD, c + PAD, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var feld := Rect2i(i * c, 0, c, c)
		img.blit_rect(src, feld, Vector2i(PAD, 0))
		for a: Array in d.get("aermel", []):
			_aermel(img, src, feld, a)
		aus.append(ImageTexture.create_from_image(img))
		if d.has("fuellung"):
			var r: Rect2i = d["fuellung"]
			var punkte := PackedVector2Array()
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var f := src.get_pixel(feld.position.x + x, y)
					if f.a > 0.0 and f.b > 0.58 and f.g > 0.58 and f.r < 0.63:   # die cyanfarbene Zelle
						punkte.append(Vector2(x, y))
			if not _fuell.has(name):
				_fuell[name] = []
			(_fuell[name] as Array).append(punkte)
	return aus


## Ärmel verlängern: Randpunkte der Kante in Armrichtung bis an den Rand der vergrößerten Zelle ziehen.
static func _aermel(img: Image, src: Image, feld: Rect2i, a: Array) -> void:
	var kante: String = a[0]
	var r: Vector2 = a[3]
	r /= maxf(absf(r.x), absf(r.y))   # Hauptachse = 1 Bildpunkt je Schritt
	var innen := int(a[4])
	var ab := int(a[5])
	var c := feld.size.x
	var starts: Array[Vector2i] = []
	for k in range(int(a[1]), int(a[2]) + 1):
		if k < 0 or k >= c:
			continue
		match kante:
			"unten":
				for y in range(c - 1, ab - 1, -1):
					if src.get_pixel(feld.position.x + k, y).a > 0.0:
						starts.append(Vector2i(k, y))
						break
			# 8.12. (Paul: „rechter Arm vollständig“): äußerster Bildpunkt der Zeile, nicht nur am Zellrand – endet der Arm
			# ein paar Bildpunkte vor dem Rand mit einer senkrechten Schnittkante, wird auch die verlängert
			"links":
				for x in range(0, 16):
					if src.get_pixel(feld.position.x + x, k).a > 0.0:
						starts.append(Vector2i(x, k))
						break
			"rechts":
				for x in range(c - 1, c - 17, -1):
					if src.get_pixel(feld.position.x + x, k).a > 0.0:
						starts.append(Vector2i(x, k))
						break
	for s: Vector2i in starts:
		var farbe := src.get_pixel(feld.position.x + s.x, s.y)
		if innen > 0 and farbe.get_luminance() < 0.15 and s.y > 0:
			# Kontur der Schnittkante (darüber heller Stoff): Farbe von innen holen; Seitenkontur bleibt dunkel
			var drueber := src.get_pixel(feld.position.x + s.x, s.y - 1)
			if drueber.a > 0.0 and drueber.get_luminance() >= 0.15:
				var q := s - Vector2i((r * innen).round())
				if q.x >= 0 and q.x < c and q.y >= 0 and q.y < c and src.get_pixel(feld.position.x + q.x, q.y).a > 0.0:
					farbe = src.get_pixel(feld.position.x + q.x, q.y)
		for t in range(1, PAD * 3):
			var p := Vector2i((Vector2(s) + r * t).round()) + Vector2i(PAD, 0)
			if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
				break
			if img.get_pixelv(p).a <= 0.0:
				img.set_pixelv(p, farbe)


## Ganze Bildschirmpunkte je Bildpunkt (Werte.EGO_HELD_MASSSTAB je Anführer). 8.12.: aus der Bildhöhe gerechnet (Höhe/200
## × Maßstab, gerundet) statt aus dem schon abgerundeten `wpx` – sonst blieb ein größerer Maßstab bei 720p ohne Wirkung.
func px(wpx: float) -> float:
	var f := float(Werte.EGO_HELD_MASSSTAB.get(af, 1.0))
	var h := ego._bild.size.y if ego != null and is_instance_valid(ego._bild) else 0.0
	if h <= 0.0:
		return maxf(1.0, roundf(wpx * f))
	return maxf(1.0, roundf(h / 200.0 * f))


func schuss() -> void:
	schuss_ms = Time.get_ticks_msec()


func seit_schuss() -> float:
	return float(Time.get_ticks_msec() - schuss_ms) / 1000.0


## Rückstoß 1..0 über `dauer` Sekunden nach dem letzten Schuss.
func rueck(dauer: float) -> float:
	return clampf(1.0 - seit_schuss() / maxf(0.01, dauer), 0.0, 1.0)


## Bewegung in Bildpunkten und Drehung: [Versatz, Winkel]. Wie BrakkWaffenbild.bewegung für eine Hand; `rueck` 0..1
## reißt die Waffe hoch (Drehung um den Griff) und stößt das Bild kurz.
func bewegung(r: float) -> Array:
	var versatz := Vector2.ZERO
	var winkel := 0.0
	if ego._geht:
		var stark := 1.6 if ego._schwung > 0.0 else 1.0
		var ph := ego._gang * 0.5
		winkel += sin(ph) * 0.025 * stark
		versatz.x += sin(ph) * 1.5 * stark
		versatz.y += (1.0 - cos(ph * 2.0)) * 0.9 * stark
	if ego.hoehe > ego._boden() + 0.01:
		versatz.y += clampf(ego.steig * 1.2, -4.0, 9.0)
		versatz.y += sin(Time.get_ticks_msec() / 260.0) * 1.0   # schwebt leicht
	if ego._tumble >= 0.0:
		var tw := sin(clampf(ego._tumble / EgoModus.TUMBLE_DAUER, 0.0, 1.0) * PI)
		versatz += Vector2(-ego._tumble_seite * 16.0, 22.0) * tw
		winkel += -ego._tumble_seite * 0.3 * tw
	if r > 0.0:
		winkel += 0.07 * r                       # Mündung hoch (Mündung liegt links oben vom Griff)
		versatz += Vector2(2.0, 3.0) * r
		versatz += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * r * 0.5   # Bildstoß
	versatz += ego._sway + Vector2(0, 7.0 * ego._delle) * 0.6
	return [versatz, winkel]


## Bild `nr` des Streifens `name` zeichnen; `p` = Bildschirmpunkte je Bildpunkt, `r` = Rückstoß 0..1, `extra` =
## zusätzlicher Versatz in Bildpunkten (z. B. Zittern). Merkt sich die Lage für punkt().
func zeichne(name: String, nr: int, g: Vector2, p: float, r: float, extra: Vector2 = Vector2.ZERO, farbe: Color = Color.WHITE, spiegel: bool = false) -> void:
	var liste := bilder(name)
	if liste.is_empty():
		return
	var d: Dictionary = BILDER[name]
	var c := float(d["zelle"])
	var bew := bewegung(r)
	var versatz: Vector2 = bew[0]
	var winkel: float = bew[1]
	var mx := float(d["mitte_x"])
	if spiegel:   # 8.12. (Paul): gespiegelt = dieselbe Hand auf der anderen Seite (Irrtürmers zweite Fingerpistole)
		mx = 1.0 - mx
		versatz.x = -versatz.x
		winkel = -winkel
	var o := Vector2(g.x * mx - c * p * 0.5, g.y - (float(d["unten"]) + 1.0) * p) + (versatz + extra) * p
	o = o.round()
	var griff := anker(name, "griff")
	var dreh := (o + (Vector2(c - griff.x, griff.y) if spiegel else griff) * p).round()
	_letzt = {"name": name, "o": o, "dreh": dreh, "winkel": winkel, "px": p, "spiegel": spiegel, "c": c}
	var ci := ego._bild
	var tex: Texture2D = liste[clampi(nr, 0, liste.size() - 1)]
	if spiegel:
		ci.draw_set_transform(dreh, winkel, Vector2(-1.0, 1.0))
		ci.draw_texture_rect(tex, Rect2(Vector2(dreh.x - o.x - c * p - PAD * p, o.y - dreh.y), Vector2(c + 2.0 * PAD, c + PAD) * p), false, farbe)
	else:
		ci.draw_set_transform(dreh, winkel, Vector2.ONE)
		ci.draw_texture_rect(tex, Rect2(o - dreh - Vector2(PAD, 0) * p, Vector2(c + 2.0 * PAD, c + PAD) * p), false, farbe)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 8.12. (Paul): Energiezelle des zuletzt gezeichneten Bilds leeren – von oben her `1 - anteil` der Zellpunkte dunkel.
func fuellung(nr: int, anteil: float, leer: Color) -> void:
	if _letzt.is_empty():
		return
	var name: String = _letzt["name"]
	var liste: Array = _fuell.get(name, [])
	if liste.is_empty():
		return
	var punkte: PackedVector2Array = liste[clampi(nr, 0, liste.size() - 1)]
	var n := roundi(punkte.size() * clampf(1.0 - anteil, 0.0, 1.0))
	if n <= 0:
		return
	var p: float = _letzt["px"]
	var dreh: Vector2 = _letzt["dreh"]
	var o: Vector2 = _letzt["o"]
	var ci := ego._bild
	ci.draw_set_transform(dreh, float(_letzt["winkel"]), Vector2.ONE)
	for i in n:
		ci.draw_rect(Rect2(o - dreh + punkte[i] * p, Vector2(p, p)), leer)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 8.12. (Paul: Überhitzung in der Waffe): alle Zellpunkte des zuletzt gezeichneten Bilds in `farbe` übermalen.
func zelle_faerben(nr: int, farbe: Color) -> void:
	if _letzt.is_empty() or farbe.a <= 0.01:
		return
	var liste: Array = _fuell.get(str(_letzt["name"]), [])
	if liste.is_empty():
		return
	var punkte: PackedVector2Array = liste[clampi(nr, 0, liste.size() - 1)]
	var p: float = _letzt["px"]
	var dreh: Vector2 = _letzt["dreh"]
	var o: Vector2 = _letzt["o"]
	var ci := ego._bild
	ci.draw_set_transform(dreh, float(_letzt["winkel"]), Vector2.ONE)
	for q: Vector2 in punkte:
		ci.draw_rect(Rect2(o - dreh + q * p, Vector2(p, p)), farbe)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Anker `was` des zuletzt gezeichneten Bilds auf dem Bildschirm (INF = noch nichts gezeichnet).
func punkt(was: String) -> Vector2:
	if _letzt.is_empty():
		return Vector2.INF
	var name: String = _letzt["name"]
	var p: float = _letzt["px"]
	var dreh: Vector2 = _letzt["dreh"]
	var a := anker(name, was)
	if bool(_letzt.get("spiegel", false)):
		a.x = float(_letzt["c"]) - a.x
	return dreh + ((_letzt["o"] as Vector2) + a * p - dreh).rotated(float(_letzt["winkel"]))


func gezeichnet() -> String:
	return str(_letzt.get("name", ""))


## Startpunkt eines Schusses in 3D aus dem Anker im Bild (0,5 Felder vor der Kamera), sonst `sonst`.
func welt(was: String, sonst: Vector3) -> Vector3:
	var p := punkt(was)
	if p == Vector2.INF or ego.hd == null or ego.hd.kamera == null:
		return sonst
	return ego.hd.kamera.project_position(p, 0.5)


## Mündungslicht aus Code (weich, in Pixelstufen) an Bildschirmpunkt `m`.
func licht(m: Vector2, p: float, staerke: float, farbe: Color) -> void:
	if staerke <= 0.0 or m == Vector2.INF:
		return
	var ci := ego._bild
	for i in 3:
		ci.draw_circle(m, (3.0 + i * 3.0) * p * (0.6 + 0.4 * staerke), Color(farbe, 0.12 * staerke))
	ci.draw_rect(Rect2(m - Vector2(p, p), Vector2(2.0 * p, 2.0 * p)), Color(1, 1, 1, staerke))
