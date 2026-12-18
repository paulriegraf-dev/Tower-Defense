class_name PaulAutomatBild
extends RefCounted
## Pauls großer Kapselautomat zum Zeichnen, gemeinsam für die Gacha-Tafel im Brakk-Modus (PaulGacha: echte Pixel,
## sk 2) und den Kapselautomaten im Normalspiel (PaulTafel: Raster, sk je nach Bildschirm). `sk` = Bildpunkte je Pixel
## des 192-px-Automaten; alle Verzierungen wachsen mit sk / 2, bei sk 2 also genau in den Maßen der Brakk-Tafel.
## Ablauf eines Zugs (Sekunden seit „Ziehen“): Münze fliegt in den Schlitz (0–0,35), Kurbel dreht (–0,6), Kapsel rollt
## heraus (+0–0,5), fällt und wackelt (–0,85), springt auf (–1,0), Strahlen (–1,6), Karte wächst (+1,0–1,3).

const AUTOMAT := preload("res://assets/neu/gebaeude/paul_gachaautomat.png")   # 192 px (PixelLab)
const KAPSEL := preload("res://assets/neu/gebaeude/paul_kapsel.png")           # 32 px, oben getönt
const GOLD := Color("ffd66b")
const RAHMEN := Color("150520")
const FLAECHE := Color("28153e")
const EINWURF := 0.6
const ZUG_SEK := EINWURF + 1.3
const SCHLITZ := Vector2(140, 155)  # im 192-px-Bild: Münzschlitz, Ausgabe, Kurbel, Mitte und Radius der Kuppel
const AUSGABE := Vector2(96, 137)
const KURBEL := Vector2(96, 155)
const KUPPEL := Vector2(96, 77)
const KUPPEL_R := 50.0
const UNTEN := 183.0                # Unterkante des Automaten im Bild


## Rahmen im Pixel-Stil: Fläche, Kante, heller Lichtrand oben links, dunkler unten rechts. `px` = Größe eines Pixels.
static func rahmen(ci: CanvasItem, r: Rect2, flaeche: Color, kante: Color, px: float = 1.0) -> void:
	var d := 2.0 * px
	ci.draw_rect(r.grow(d), RAHMEN)
	ci.draw_rect(r, flaeche)
	ci.draw_rect(r, kante, false, d)
	var i := r.grow(-3.0 * px)
	ci.draw_rect(Rect2(i.position, Vector2(i.size.x, d)), Color(1, 1, 1, 0.10))
	ci.draw_rect(Rect2(i.position, Vector2(d, i.size.y)), Color(1, 1, 1, 0.10))
	ci.draw_rect(Rect2(i.position + Vector2(0, i.size.y - d), Vector2(i.size.x, d)), Color(0, 0, 0, 0.3))
	ci.draw_rect(Rect2(i.position + Vector2(i.size.x - d, 0), Vector2(d, i.size.y)), Color(0, 0, 0, 0.3))


## Der Automat oben mittig in `r`: Schein und Kuppel in `licht`, beim Drehen springen Kapseln in den `farben` in der
## Kuppel, eine Münze fliegt von `von` in den Schlitz (Bild `muenze`, ohne Bild eine Goldmünze), die Kurbel dreht, die
## Kuppel rüttelt. `zug` = Sekunden seit dem Ziehen (< 0: ruht), `t` = laufende Zeit. Rückgabe: Bildrechteck.
static func automat(ci: CanvasItem, r: Rect2, sk: float, zug: float, t: float, licht: Color, farben: Array, muenze: Texture2D, von: Vector2) -> Rect2:
	var f := sk / 2.0
	var dreht := zug >= 0.35 and zug < EINWURF
	var ruck := Vector2(sin(zug * 70.0) * 2.0 * f, 0.0) if dreht else Vector2.ZERO
	var ar := Rect2(Vector2(r.get_center().x - 96.0 * sk, r.position.y), Vector2(192, 192) * sk)
	ar.position = (ar.position + ruck).round()
	var kup := ar.position + KUPPEL * sk
	ci.draw_circle(kup, KUPPEL_R * sk + 26.0 * f, Color(licht, 0.08 + 0.04 * sin(t * 3.0)))   # Schein
	ci.draw_texture_rect(AUTOMAT, ar, false)
	ci.draw_circle(kup, KUPPEL_R * sk * 0.9, Color(licht, 0.10 + (0.12 if dreht else 0.04) * absf(sin(t * 6.0))))   # Kuppel leuchtet
	if dreht:   # Kapseln springen in der Kuppel
		for i in 5:
			var a := float(i) * 1.3 + zug * 9.0
			var p := kup + Vector2(cos(a) * 40.0 * f, 30.0 * f - absf(sin(zug * 25.0 + i)) * 26.0 * f)
			ci.draw_texture_rect(KAPSEL, Rect2(p - Vector2(16, 16) * f, Vector2(32, 32) * f), false, farben[i % farben.size()])
	# Kurbel: Griff auf dem goldenen Knauf, dreht beim Ziehen eine Runde
	var kurbel := ar.position + KURBEL * sk
	var winkel := -PI / 2.0 + (clampf((zug - 0.35) / (EINWURF - 0.35), 0.0, 1.0) * TAU if zug >= 0.35 else 0.0)
	var griff := kurbel + Vector2(cos(winkel), sin(winkel)) * 18.0 * f
	ci.draw_line(kurbel, griff, RAHMEN, 8.0 * f)
	ci.draw_line(kurbel, griff, Color("c9952e"), 4.0 * f)
	ci.draw_rect(Rect2((griff - Vector2(6, 6) * f).round(), Vector2(12, 12) * f), RAHMEN)
	ci.draw_rect(Rect2((griff - Vector2(4, 4) * f).round(), Vector2(8, 8) * f), GOLD)
	if zug >= 0.0 and zug < 0.35:   # die Münze fliegt im Bogen in den Schlitz und dreht sich
		var k := zug / 0.35
		var bis := ar.position + SCHLITZ * sk
		var p := von.lerp(bis, k) + Vector2(0, -80.0 * f * sin(k * PI))
		var b := maxf(0.15, absf(cos(zug * 30.0))) * 36.0 * f
		if muenze != null:
			ci.draw_texture_rect(muenze, Rect2(p - Vector2(b, 36.0 * f) / 2.0, Vector2(b, 36.0 * f)), false)
		else:
			ci.draw_set_transform(p, 0.0, Vector2(b / (36.0 * f), 1.0))
			ci.draw_circle(Vector2.ZERO, 18.0 * f, Color("7a5418"))
			ci.draw_circle(Vector2.ZERO, 14.0 * f, Color("c9952e"))
			ci.draw_circle(Vector2(-4, -4) * f, 6.0 * f, GOLD)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return ar


## Kapsel nach dem Zug in `kr`: rollt aus der Ausgabe des Automaten (Bild `ar`) herüber, fällt, wackelt, springt auf
## (Lichtblitz, `strahlen` Strahlen in `farbe`), dann wächst die Karte (`karte` groß, Rand in `farbe`) mit Nachfedern;
## `inhalt.call(ci, karte_rect, s)` malt hinein. `zug` < 0: fertig (Karte steht). Rahmenpixel `px`.
static func kapsel_lauf(ci: CanvasItem, kr: Rect2, ar: Rect2, sk: float, zug: float, t: float, farbe: Color, strahlen: int, karte: Vector2, px: float, inhalt: Callable) -> void:
	var f := sk / 2.0
	var m := kr.get_center()
	var u := zug - EINWURF if zug >= 0.0 else ZUG_SEK - EINWURF
	if u < 0.5:   # aus der Ausgabe herüber (im Bogen)
		var k := u / 0.5
		var von := ar.position + AUSGABE * sk
		var bis := Vector2(m.x, kr.position.y + kr.size.y * 0.62)
		var p := von.lerp(bis, k) + Vector2(0, -90.0 * f * sin(k * PI))
		kapsel(ci, p, 1.5 * f, k * TAU * 1.5, 0.0, farbe)   # rollt
		return
	if u < 1.0:
		var boden := kr.position.y + kr.size.y * 0.62
		var y := boden
		if u < 0.5:
			var k := u / 0.5
			y = lerpf(kr.position.y + 20.0 * f, boden, k * k)   # fällt (beschleunigt)
		var wack := sin(u * 40.0) * 4.0 if u >= 0.5 and u < 0.85 else 0.0
		var auf := clampf((u - 0.85) / 0.15, 0.0, 1.0)
		var rr := 34.0 * f
		var c := Vector2(m.x + wack * f, y)
		kapsel(ci, c, 2.5 * f, wack * 0.04, auf, farbe)
		if auf > 0.0:
			ci.draw_circle(c, rr * (1.0 + auf * 1.5), Color(1, 1, 1, 0.5 * (1.0 - auf)))   # Lichtblitz
		return
	if u < 1.6:   # Strahlen
		var a0 := t * 1.5
		var lang := (70.0 + 50.0 * (u - 1.0) / 0.6) * f
		for i in strahlen:
			var a := a0 + TAU * float(i) / float(strahlen)
			ci.draw_line(m + Vector2(cos(a), sin(a)) * 30.0 * f, m + Vector2(cos(a), sin(a)) * lang, Color(farbe, 0.6 * (1.6 - u) / 0.6), 3.0 * f)
	var k := clampf((u - 1.0) / 0.3, 0.0, 1.0)
	var s := 1.0 + 2.70158 * pow(k - 1.0, 3.0) + 1.70158 * pow(k - 1.0, 2.0)   # easeOutBack
	var kw := karte.x * s
	var kh := karte.y * s
	var kart := Rect2(m - Vector2(kw, kh) / 2.0, Vector2(kw, kh))
	if kw < 10.0 * f:
		return
	rahmen(ci, kart, Color(0.07, 0.05, 0.12, 0.97), farbe, px)
	inhalt.call(ci, kart, s)


## Kapsel-Bild (32 px) bei `c`: `gross` fach, gedreht, `auf` 0–1 hebt die obere Hälfte ab; oben in `farbe`.
static func kapsel(ci: CanvasItem, c: Vector2, gross: float, dreh: float, auf: float, farbe: Color) -> void:
	ci.draw_set_transform(c, dreh, Vector2(gross, gross))
	ci.draw_texture_rect_region(KAPSEL, Rect2(Vector2(-16, 0 + auf * 3.0), Vector2(32, 16)), Rect2(0, 16, 32, 16))
	ci.draw_texture_rect_region(KAPSEL, Rect2(Vector2(-16, -16 - auf * 10.0), Vector2(32, 16)), Rect2(0, 0, 32, 16), farbe)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
