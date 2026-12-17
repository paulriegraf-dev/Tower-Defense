class_name PaulHaende
extends RefCounted
## Pauls Hände in der Ego-Sicht (Teil von EgoPaul): rechts unten die Münzhand, links unten die Kofferhand; beim Zaubern
## hebt die linke Hand den Koffer am unteren Rand leicht an, Licht dringt aus dem Spalt, die rechte Hand macht eine
## kurze Geste – erkennbar, aber kein Sichtblock. Bewegt wie Brakks Pistolen (Sway,
## Wippen beim Gehen, Landungsdelle). Münzwurf: ausholen (2 Bildpunkte zurück und runter), werfen (6 nach vorn und
## oben), zurück. Die Hände sind kleiner gezeichnet als Brakks Pistole und werden auf dieselbe sichtbare Höhe skaliert
## (ganze Bildschirmpunkte je Bildpunkt). Ohne Bilddatei zeichnet der Code einen Platzhalter.

const PFAD := "res://assets/neu/ego/paul/ego/"
const HOEHE := 90.0                    # sichtbare Höhe von Brakks Pistole (Bildpunkte)
const MUENZE := Vector2(20, 29)        # Münze zwischen den Fingern (muenzhand.png)
const SPALT_A := Vector2(29, 41)       # Kofferspalt (kofferhand.png): von hier …
const SPALT_B := Vector2(47, 37)       # … bis hier dringt beim Zaubern Licht heraus
const HEBEN := 0.15                    # Sekunden, bis der Koffer angehoben ist
const HEBEN_PX := Vector2(5, -12)      # so weit hebt die linke Hand den Koffer (Bildpunkte, zur Mitte und hoch)
const GESTE_PX := Vector2(-7, -9)      # kurze Geste der rechten Hand beim Zaubern (Bildpunkte)
const KOFFER_OBEN_SEK := 0.4           # Zauberposen: so lange (inkl. Absenken) ist der Koffer oben
const KOFFER_HOECHST := 0.35           # Zauberposen: höchstens so weit (Anteil der Bildhöhe) ragt der Koffer ins Bild
const AUSBRUCH := 0.35                 # Sekunden Lichtausbruch beim Wirken
const GOLD := Color("ffd66b")

var kit: EgoPaul
var ego: EgoModus
var _tex := {}
var _sichtbar := {}                    # Name -> Rect2i der deckenden Bildpunkte
var _wurf_t := -1.0                    # läuft: Sekunden seit Beginn des Ausholens
var _licht_t := -1.0                   # läuft: Sekunden seit dem Wirken
var _gewirkt := false


func _init(p_kit: EgoPaul) -> void:
	kit = p_kit
	ego = p_kit.ego


func bild(name: String) -> Texture2D:
	if not _tex.has(name):
		var pfad := PFAD + name + ".png"
		var t: Texture2D = load(pfad) as Texture2D if ResourceLoader.exists(pfad) else _platzhalter(name)
		_tex[name] = t
		var img := t.get_image()
		_sichtbar[name] = img.get_used_rect() if img != null else Rect2i(Vector2i.ZERO, Vector2i(t.get_size()))
	return _tex[name]


## Ohne Bild: Hand aus Code-Pixeln (Ärmel, Hand, Münze bzw. Koffer).
static func _platzhalter(name: String) -> Texture2D:
	var breit := 128 if name == "koffer_zauber" else 64
	var img := Image.create(breit, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var haut := Color("e0a37a")
	var aermel := Color("5a3a6e")
	if name == "koffer_zauber":
		img.fill_rect(Rect2i(24, 30, 80, 46), Color("6b4a2e"))
		img.fill_rect(Rect2i(30, 22, 68, 12), GOLD)
		for x: int in [10, 96]:
			img.fill_rect(Rect2i(x, 60, 22, 36), aermel)
			img.fill_rect(Rect2i(x + 4, 52, 16, 14), haut)
	else:
		img.fill_rect(Rect2i(18, 60, 34, 36), aermel)
		img.fill_rect(Rect2i(20, 34, 28, 30), haut)
		if name == "muenzhand":
			img.fill_rect(Rect2i(15, 23, 11, 12), GOLD)
		else:
			img.fill_rect(Rect2i(30, 16, 24, 28), Color("6b4a2e"))
	return ImageTexture.create_from_image(img)


func wurf() -> void:
	_wurf_t = 0.0


func weiter(dt: float) -> void:
	if _wurf_t >= 0.0:
		_wurf_t += dt
		if _wurf_t > float(kit.w("muenze")["los"]) + 0.3:
			_wurf_t = -1.0
	var z := kit.zauber
	if not z.zaubert():
		_gewirkt = false
	elif z._gewirkt and not _gewirkt:
		_gewirkt = true
		_licht_t = 0.0
	if _licht_t >= 0.0:
		_licht_t += dt
		if _licht_t > AUSBRUCH:
			_licht_t = -1.0


## Bildschirmpunkte je Bildpunkt, damit die sichtbare Höhe Brakks Pistole entspricht.
func _hpx(name: String, wpx: float) -> float:
	bild(name)
	var h := maxf(1.0, float((_sichtbar[name] as Rect2i).size.y))
	return maxf(wpx, roundf(wpx * HOEHE / h))


func _wpx(g: Vector2) -> float:
	return maxf(2.0, floorf(g.y / ego.anzeige._waffen_teiler))


## Gemeinsame Bewegung wie Brakks Pistolen (Bildschirmpunkte). `seite` -1 links (Sway gedämpft, Wippen gespiegelt).
func _bewegung(wpx: float, seite: float) -> Vector2:
	var wipp := Vector2(cos(ego._gang * 0.5) * 3.0 * seite, absf(sin(ego._gang * 0.5)) * 4.0) if ego._geht else Vector2.ZERO
	return wipp + (ego._sway * (1.0 if seite > 0.0 else 0.8) + Vector2(0, 7.0 * ego._delle) + ego.lebendig.hand() * Vector2(seite, 1.0)) * wpx


## Anteil, um den der Koffer im Bild ist (0 = unten, 1 = ganz oben).
func koffer_auf() -> float:
	var z := kit.zauber
	if not z.zaubert():
		return 0.0
	var wirkt := z._wirkt_t()
	var auf := clampf(z._cast / HEBEN, 0.0, 1.0) if z._cast <= wirkt else clampf(1.0 - (z._cast - wirkt) / maxf(0.05, z._cast_dauer - wirkt), 0.0, 1.0)
	if Werte.HL_ZAUBERPOSEN:
		auf = minf(auf, clampf((KOFFER_OBEN_SEK - z._cast) / HEBEN, 0.0, 1.0))   # höchstens so lange oben, dann sinkt er
	return auf


## Wurfversatz der Münzhand in Bildpunkten: ausholen, werfen, zurück.
func _wurf_versatz() -> Vector2:
	if _wurf_t < 0.0:
		return Vector2.ZERO
	var los := float(kit.w("muenze")["los"])
	if _wurf_t < los:
		return Vector2(2, 2) * (_wurf_t / los)
	var k := (_wurf_t - los) / 0.3
	if k < 0.25:
		return Vector2(2, 2).lerp(Vector2(-3, -6), k / 0.25)
	return Vector2(-3, -6).lerp(Vector2.ZERO, 1.0 - pow(1.0 - (k - 0.25) / 0.75, 2.0))


## Linke obere Ecke der Münzhand auf dem Bildschirm.
func _muenzhand_pos(g: Vector2, wpx: float) -> Vector2:
	var hpx := _hpx("muenzhand", wpx)
	var ts := Vector2(bild("muenzhand").get_size()) * hpx
	var unten := float((_sichtbar["muenzhand"] as Rect2i).end.y)
	var p := Vector2(g.x * 0.80 - ts.x * 0.5, g.y + 4.0 * hpx - unten * hpx) + _bewegung(wpx, 1.0) + _wurf_versatz() * hpx
	return p + GESTE_PX * hpx * sin(koffer_auf() * PI * 0.5)


## Münze an der Fingerspitze auf dem Bildschirm (INF in der Schultersicht).
func finger_bild() -> Vector2:
	if ego.schulter_an() or ego._bild == null:
		return Vector2.INF
	var g := ego._bild.get_viewport_rect().size
	var wpx := _wpx(g)
	return _muenzhand_pos(g, wpx) + MUENZE * _hpx("muenzhand", wpx)


## Mitte des Kofferspalts auf dem Bildschirm (Lichtausbruch, Wirkblitz).
func koffer_bild() -> Vector2:
	if ego._bild == null:
		return Vector2.INF
	var g := ego._bild.get_viewport_rect().size
	var wpx := _wpx(g)
	return _kofferhand_pos(g, wpx) + (SPALT_A + SPALT_B) * 0.5 * _hpx("kofferhand", wpx)


## Linke obere Ecke der Kofferhand; beim Zaubern angehoben.
func _kofferhand_pos(g: Vector2, wpx: float) -> Vector2:
	var lpx := _hpx("kofferhand", wpx)
	var lt := Vector2(bild("kofferhand").get_size()) * lpx
	var unten := float((_sichtbar["kofferhand"] as Rect2i).end.y)
	var p := Vector2(g.x * 0.20 - lt.x * 0.5, g.y + 4.0 * lpx - unten * lpx) + _bewegung(wpx, -1.0) + HEBEN_PX * lpx * koffer_auf()
	if Werte.HL_ZAUBERPOSEN:   # angehoben nie höher als KOFFER_HOECHST, in Ruhe bleibt er, wo er ist
		var ruhe := g.y + 4.0 * lpx - unten * lpx + _bewegung(wpx, -1.0).y
		p.y = maxf(p.y, minf(ruhe, g.y * (1.0 - KOFFER_HOECHST)))
	return p


func male(ci: CanvasItem, g: Vector2, wpx: float) -> void:
	var hpx := _hpx("muenzhand", wpx)
	ci.draw_texture_rect(bild("muenzhand"), Rect2(_muenzhand_pos(g, wpx).round(), Vector2(bild("muenzhand").get_size()) * hpx), false)
	var lpx := _hpx("kofferhand", wpx)
	var lp := _kofferhand_pos(g, wpx)
	ci.draw_texture_rect(bild("kofferhand"), Rect2(lp.round(), Vector2(bild("kofferhand").get_size()) * lpx), false)
	var auf := koffer_auf()
	if auf > 0.0:
		_spalt(ci, lp, lpx, auf)
		_ausbruch(ci, lp + (SPALT_A + SPALT_B) * 0.5 * lpx, lpx)


## Licht aus dem Kofferspalt: heller Saum entlang der Kante, kurze Strahlen nach oben, flackert leicht.
func _spalt(ci: CanvasItem, lp: Vector2, px: float, auf: float) -> void:
	var farbe: Color = PaulZauber.FARBE.get(kit.zauber._element, GOLD)
	var fl := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.03)
	var n := 10
	for i in n + 1:
		var q := lp + SPALT_A.lerp(SPALT_B, float(i) / n) * px
		ci.draw_rect(Rect2(q.round(), Vector2(px, px)), Color(Color.WHITE, auf * fl))
		var lang := (3.0 + 5.0 * auf * (0.6 + 0.4 * sin(i * 1.7 + Time.get_ticks_msec() * 0.01))) if i % 2 == 0 else 2.0 * auf
		for j in int(lang):
			ci.draw_rect(Rect2((q + Vector2(j * 0.3, -1.0 - j) * px).round(), Vector2(px, px)), Color(farbe, auf * fl * (1.0 - j / maxf(1.0, lang))))


## Lichtausbruch vor dem Koffer: Strahlen aus Bildpunkten fliegen auseinander und verblassen.
func _ausbruch(ci: CanvasItem, m: Vector2, px: float) -> void:
	if _licht_t < 0.0:
		return
	var k := _licht_t / AUSBRUCH
	var farbe: Color = PaulZauber.FARBE.get(kit.zauber._element, GOLD)
	ci.draw_circle(m, (4.0 + 6.0 * k) * px, Color(Color.WHITE, 0.3 * (1.0 - k)))
	for i in 12:
		var w := PI + TAU * i / 24.0 + 0.13   # nur nach oben aus dem Spalt
		var r := Vector2(cos(w), sin(w) * 0.8)
		for j in 3:
			var d := (3.0 + k * 14.0 + j * 3.0) * px
			var c := (Color.WHITE if j == 0 else farbe) if i % 2 == 0 else GOLD
			ci.draw_rect(Rect2((m + r * d).round(), Vector2(px, px)), Color(c, (1.0 - k) * (1.0 - j * 0.2)))
