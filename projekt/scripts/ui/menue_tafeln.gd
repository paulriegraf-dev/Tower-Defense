class_name MenueTafeln
## Tafeln und Zeichen des Startmenüs, die nicht in startmenue.gd wohnen: Rangabzeichen (je Dienstgrad, aus Code
## gezeichnet), Rangleiter und die Steuerungstafel. Alles im UI-Raster 640×360; startmenue.gd ruft die Funktionen auf
## und kümmert sich um Öffnen, Schließen und Eingabe.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const GELB := Color("f0c040")   # Signalgelb wie die Rang-Pille
const GRUND := Color(0.05, 0.03, 0.12, 0.92)

## Dienstgrade: [nötige Siege, Name]. Name bleibt deutsch als Schlüssel (tr beim Zeichnen).
const DIENSTGRADE := [[0, "Rekrut"], [1, "Gefreiter"], [3, "Feldwebel"], [5, "Leutnant"], [10, "Hauptmann"], [20, "Oberst"], [40, "General"]]   # sprache: fest (übersetzt beim Zeichnen)

## Abzeichen als Pixelbilder ("X" = Bildpunkt). Steigend lesbar: Winkel → Doppelwinkel → Balken → Stern → zwei Sterne →
## drei Sterne → Krone.
const _WINKEL := ["X.......X", "XX.....XX", ".XX...XX.", "..XX.XX..", "...XXX...", "....X...."]
const _STERN := ["..X..", ".XXX.", "XXXXX", ".XXX.", ".X.X."]
const _BALKEN := ["XXXXXXXXX", ".........", "XXXXXXXXX", ".........", "XXXXXXXXX"]
const _KRONE := ["X...X...X", "X..XXX..X", "XX.XXX.XX", "XXXXXXXXX", "XXXXXXXXX", ".........", "XXXXXXXXX"]


## Teile eines Abzeichens: [[Bild, Versatz in Bildpunkten], …], mittig um (0, 0) gedacht.
static func _teile(stufe: int) -> Array:
	match stufe:
		0: return [[_WINKEL, Vector2(-4, -3)]]
		1: return [[_WINKEL, Vector2(-4, -5)], [_WINKEL, Vector2(-4, -1)]]
		2: return [[_BALKEN, Vector2(-4, -2)]]
		3: return [[_STERN, Vector2(-2, -2)]]
		4: return [[_STERN, Vector2(-6, -2)], [_STERN, Vector2(2, -2)]]
		5: return [[_STERN, Vector2(-6, 0)], [_STERN, Vector2(-2, -5)], [_STERN, Vector2(2, 0)]]
		_: return [[_KRONE, Vector2(-4, -3)]]


## Abzeichen der Stufe `stufe` (Index in DIENSTGRADE) mittig um `mitte`. `zustand`: 2 erreicht, 1 aktuell (leuchtet),
## 0 noch nicht (nur Umriss).
static func abzeichen(ci: CanvasItem, stufe: int, mitte: Vector2, zustand: int = 2, zeit: float = 0.0, px: int = 1) -> void:
	var m := mitte.round()
	var farbe := GELB
	if zustand == 1:
		farbe = GELB.lightened(0.25 * (0.5 + 0.5 * sin(zeit * 4.0)))
	for t: Array in _teile(stufe):
		var bild: Array = t[0]
		var o: Vector2 = m + (t[1] as Vector2) * px
		for y in bild.size():
			var zeile := str(bild[y])
			for x in zeile.length():
				if zeile[x] != "X":
					continue
				var p := o + Vector2(x, y) * px
				if zustand == 0:
					# Umriss: nur Bildpunkte am Rand des Motivs, blass
					var rand := x == 0 or y == 0 or x == zeile.length() - 1 or y == bild.size() - 1 \
						or zeile[x - 1] != "X" or zeile[x + 1] != "X" or str(bild[y - 1])[x] != "X" or str(bild[y + 1])[x] != "X"
					if rand:
						ci.draw_rect(Rect2(p, Vector2.ONE * px), Color(Stil.HOLO_TEXT, 0.3))
				else:
					ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2.ONE * px), Color(0.1, 0.05, 0.0, 0.8))   # Schatten für Lesbarkeit
					ci.draw_rect(Rect2(p, Vector2.ONE * px), farbe)


## Abzeichen als Bild einer Tafel-Aufzählung (EndTafel „punkte“ mit Callable): (ci, r, t) + gebundene Stufe.
static func abzeichen_punkt(ci: CanvasItem, r: Rect2, t: float, stufe: int) -> void:
	ci.draw_rect(r.grow(-3.0), GRUND)
	abzeichen(ci, stufe, r.get_center(), 1, t, 2)


## Beförderung für eine Siegtafel abholen (nur einmal): [Abzeichen-Callable, Text] oder [].
static func befoerderung_punkt() -> Array:
	var i := Profil.befoerdert
	if i < 0:
		return []
	Profil.befoerdert = -1
	return [abzeichen_punkt.bind(i), TranslationServer.translate("Beförderung: %s") % rang_name(i)]


## Index des Dienstgrads für `siege`.
static func rang(siege: int) -> int:
	var i := 0
	for n in DIENSTGRADE.size():
		if siege >= int(DIENSTGRADE[n][0]):
			i = n
	return i


## Name des Dienstgrads (übersetzt, groß).
static func rang_name(i: int) -> String:
	return TranslationServer.translate(str(DIENSTGRADE[i][1])).to_upper()


## Dienstgrad, der bei `neu` Siegen erreicht ist, wenn er bei `alt` Siegen noch nicht galt (sonst -1).
static func befoerderung(alt: int, neu: int) -> int:
	var a := rang(alt)
	var b := rang(neu)
	return b if b > a else -1


# ------------------------------------------------------------------ Rangleiter

const RANG_TAFEL := Rect2(196, 30, 248, 300)


## Holo-Tafel mit allen Dienstgraden von unten (Rekrut) nach oben (General), Zustand je Rang und welche Siege zählen.
static func male_rangleiter(ci: CanvasItem, siege: int, zeit: float, auf: float) -> void:
	ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.62))
	var r := RANG_TAFEL
	Stil.holo_insel(ci, r, zeit, maxf(auf, 0.3))
	Stil.schreibe(ci, Vector2(r.position.x + 14.0, r.position.y + 12.0), TranslationServer.translate("RANGLEITER"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.55))
	var tw := Stil.titel(ci, Vector2(r.position.x + 14.0, r.position.y + 28.0), rang_name(rang(siege)), Stil.GROSS, GELB)
	ci.draw_rect(Rect2(r.position.x + 14.0, r.position.y + 36.0, tw + 14.0, 1.0), Color(GELB, 0.8))
	var jetzt := rang(siege)
	var zy := r.position.y + 46.0
	for k in DIENSTGRADE.size():
		var i := DIENSTGRADE.size() - 1 - k   # General oben
		var zr := Rect2(r.position.x + 12.0, zy + k * 26.0, r.size.x - 24.0, 23.0)
		var zustand := 1 if i == jetzt else (2 if i < jetzt else 0)
		Stil.holo_feld(ci, zr, zustand == 1, Stil.HOLO, GELB if zustand == 1 else Color(0, 0, 0, 0))
		ci.draw_rect(Rect2(zr.position + Vector2(3, 1), Vector2(30, 21)), GRUND)
		abzeichen(ci, i, zr.position + Vector2(18, 11), zustand, zeit, 2)
		var name_farbe := GELB if zustand == 1 else (Color.WHITE if zustand == 2 else Color(Stil.HOLO_TEXT, 0.45))
		Stil.schreibe(ci, Vector2(zr.position.x + 40.0, zr.get_center().y), rang_name(i), Stil.NORMAL, name_farbe)
		var n := int(DIENSTGRADE[i][0])
		var bedingung := TranslationServer.translate("Start")
		if n > 0:
			bedingung = Sprache.tn("%d Sieg", "%d Siege", n) % n
		var bw := Stil.breite(bedingung, Stil.KLEIN)
		Stil.schreibe(ci, Vector2(zr.end.x - 6.0 - bw, zr.get_center().y), bedingung, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))
	var ty := zy + DIENSTGRADE.size() * 26.0 + 4.0
	Stil.absatz(ci, Vector2(r.position.x + 14.0, ty), TranslationServer.translate("Es zählen gewonnene Partien im Normal- und Brakk-Modus (Classic), in Herausforderungen und Szenarien sowie gehaltene Phantom-Verteidigungen. Nicht: Sandbox, Phantom-Angriff, Befehl 24."), r.size.x - 28.0, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.75))
	Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.end.y - 8.0), TranslationServer.translate("[Esc] schließen"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.45))


# ------------------------------------------------------------------ Steuerung

const STEUER_TAFEL := Rect2(120, 34, 400, 292)
const STEUER_REITER := [{"titel": "Menü"}, {"titel": "Spiel"}, {"titel": "Brakk-Modus"}]

## Die eine Tabelle der Steuerung: je Reiter {tasten, text}. Tasten: Tastenkappen-Beschriftung (bleibt, wie sie ist),
## {"zeichen": …} für eine Kappe mit übersetztem Wort oder Maus-Zeichen "@maus" (bewegen), "@links", "@rechts", "@rad".
## Am Handy gelten die Einträge unter "touch", wo es welche gibt.
const STEUERUNG := {
	"Menü": [
		{"tasten": ["@maus", "↑", "↓"], "text": "Eintrag wählen"},
		{"tasten": ["@links", "Enter"], "text": "Bestätigen"},
		{"tasten": ["←", "→"], "text": "Knöpfe und Reiter auf Tafeln wechseln"},
		{"tasten": ["Esc"], "text": "Zurück"},
		{"tasten": ["F11"], "text": "Vollbild an oder aus"},
	],
	"Spiel": [
		{"tasten": ["@links"], "text": "Bauen und auswählen"},
		{"tasten": ["@rechts"], "text": "Abwählen, abreißen (teure Bauten zweimal)"},
		{"tasten": ["1–7", "8"], "text": "Bauwerke wählen, 8 den Helden"},
		{"tasten": [{"zeichen": "Leertaste"}], "text": "Welle starten"},
		{"tasten": ["F"], "text": "Tempo ×2 oder ×3"},
		{"tasten": ["@rad"], "text": "Zoomen"},
		{"tasten": ["I", "H", "Tab"], "text": "Übersicht, Formationen, Schadensliste"},
		{"tasten": ["B"], "text": "Bauleiste ein- oder ausklappen"},
		{"tasten": ["Esc"], "text": "Abwählen, sonst Pausenmenü (im Browser [P])"},
		{"tasten": ["G"], "text": "Ego-Sicht mit Brakk"},
	],
	"Brakk-Modus": [
		{"tasten": ["W", "A", "S", "D"], "text": "Laufen"},
		{"tasten": ["@maus"], "text": "Zielen"},
		{"tasten": ["@links"], "text": "Schießen"},
		{"tasten": ["@rechts"], "text": "Halten: Ladestrahl"},
		{"tasten": [{"zeichen": "Leertaste"}], "text": "Springen, in der Luft noch einmal"},
		{"tasten": ["Shift"], "text": "Tumble (Ausweichrolle)"},
		{"tasten": ["Q", "E", "R", "X"], "text": "Fähigkeiten des Helden"},
		{"tasten": ["@rad", "C"], "text": "Ring wechseln, Ringfeld werfen"},
		{"tasten": ["F9", "I"], "text": "Perspektive wechseln, Übersicht"},
	],
	"touch": {
		"Spiel": [
			{"tasten": [{"zeichen": "Tippen"}], "text": "Bauen und auswählen"},
			{"tasten": [{"zeichen": "Lange drücken"}], "text": "Abwählen, abreißen, zurück"},
			{"tasten": [{"zeichen": "Ziehen"}], "text": "Karte schwenken"},
			{"tasten": [{"zeichen": "Zwei Finger"}], "text": "Zoomen"},
			{"tasten": [{"zeichen": "Leiste unten"}], "text": "Bauwerke wählen"},
			{"tasten": [{"zeichen": "Start-Knopf"}], "text": "Welle starten"},
		],
		"Brakk-Modus": [
			{"tasten": [{"zeichen": "Stick links"}], "text": "Laufen"},
			{"tasten": [{"zeichen": "Wischen rechts"}], "text": "Blick drehen"},
			{"tasten": [{"zeichen": "Fadenkreuz"}], "text": "Liegt es auf einem Gegner, schießt der Held selbst"},
			{"tasten": [{"zeichen": "Knöpfe rechts"}], "text": "Ladestrahl (halten), Rolle, Fähigkeiten"},
			{"tasten": [{"zeichen": "Halten und ziehen"}], "text": "Fähigkeit zielen, auf ✕ abbrechen"},
		]},
}


## Einträge eines Reiters (am Handy die Gesten, wo es welche gibt).
static func steuer_zeilen(reiter: Variant, touch: bool) -> Array:
	if reiter is Dictionary:
		reiter = str(reiter["titel"])
	if touch and (STEUERUNG["touch"] as Dictionary).has(reiter):
		return STEUERUNG["touch"][reiter]
	return STEUERUNG[reiter]


static func reiter_rect(i: int) -> Rect2:
	var w := 110.0
	return Rect2(STEUER_TAFEL.position.x + 14.0 + i * (w + 6.0), STEUER_TAFEL.position.y + 38.0, w, 16.0)


static func male_steuerung(ci: CanvasItem, reiter: int, maus: Vector2, zeit: float, touch: bool) -> void:
	ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.62))
	var r := STEUER_TAFEL
	Stil.holo_insel(ci, r, zeit, 1.0)
	Stil.schreibe(ci, Vector2(r.position.x + 14.0, r.position.y + 12.0), TranslationServer.translate("INFO"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.55))
	var tw := Stil.titel(ci, Vector2(r.position.x + 14.0, r.position.y + 26.0), TranslationServer.translate("STEUERUNG"), Stil.GROSS, Color.WHITE)
	ci.draw_rect(Rect2(r.position.x + 14.0, r.position.y + 33.0, tw + 14.0, 1.0), Color(Stil.HOLO_TEXT, 0.9))
	for i in STEUER_REITER.size():
		var rr := reiter_rect(i)
		var an := i == reiter or rr.has_point(maus)
		Stil.holo_feld(ci, rr, an, Stil.HOLO, Stil.HOLO_TEXT if i == reiter else Color(0, 0, 0, 0))
		Stil.schreibe_mittig(ci, rr.get_center(), TranslationServer.translate(str(STEUER_REITER[i]["titel"])), Stil.NORMAL, Color.WHITE if i == reiter else Color(Stil.HOLO_TEXT, 0.7))
	var y := r.position.y + 64.0
	for z: Dictionary in steuer_zeilen(STEUER_REITER[reiter], touch):
		var x := r.position.x + 16.0
		for t: Variant in z["tasten"]:
			x += _kappe(ci, Vector2(x, y), TranslationServer.translate(str(t["zeichen"])) if t is Dictionary else str(t)) + 3.0
		Stil.schreibe(ci, Vector2(maxf(x + 6.0, r.position.x + 120.0), y + 6.0), TranslationServer.translate(str(z["text"])), Stil.NORMAL, Stil.HOLO_TEXT)
		y += 19.0
	Stil.absatz(ci, Vector2(r.position.x + 16.0, r.end.y - 30.0), TranslationServer.translate("Alles zu Helden, Ringen und Bauten: Übersicht [I] im Spiel"), r.size.x - 32.0, Stil.KLEIN, Color(Stil.GOLD, 0.85))
	Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.end.y - 9.0), TranslationServer.translate("[←] [→] Reiter  ·  [Esc] schließen"), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.45))


## Tastenkappe bzw. Maus-Zeichen an `o` (oben links, 12 hoch); gibt die Breite zurück.
static func _kappe(ci: CanvasItem, o: Vector2, t: String) -> float:
	if t.begins_with("@"):
		var m := Rect2(o + Vector2(1, -1), Vector2(10, 14))
		var linie := Color(Stil.HOLO_TEXT, 0.85)
		ci.draw_rect(m, Color(0.1, 0.08, 0.2, 0.95))
		ci.draw_rect(m, linie, false, 1.0)
		ci.draw_rect(Rect2(m.position.x, m.position.y + 5, m.size.x, 1), linie)   # Tasten oben, Körper unten
		ci.draw_rect(Rect2(m.position.x + 5, m.position.y, 1, 5), linie)
		var hell := Color(Stil.GOLD, 1.0)
		match t:
			"@links": ci.draw_rect(Rect2(m.position + Vector2(1, 1), Vector2(4, 4)), hell)
			"@rechts": ci.draw_rect(Rect2(m.position + Vector2(6, 1), Vector2(3, 4)), hell)
			"@rad": ci.draw_rect(Rect2(m.position + Vector2(4, 1), Vector2(3, 5)), hell)
			"@maus": ci.draw_rect(Rect2(m.position + Vector2(3, 8), Vector2(4, 3)), hell)   # ganze Maus bewegen
		return 12.0
	var text := t
	var w := ceilf(Stil.breite(text, Stil.KLEIN)) + 8.0
	var k := Rect2(o, Vector2(maxf(w, 12.0), 12.0))
	ci.draw_rect(k, Color(0.1, 0.08, 0.2, 0.95))
	ci.draw_rect(Rect2(k.position.x, k.end.y - 2.0, k.size.x, 2.0), Color(0.0, 0.0, 0.0, 0.5))   # Kante unten: Taste hat Tiefe
	ci.draw_rect(k, Color(Stil.HOLO_TEXT, 0.7), false, 1.0)
	Stil.schreibe_mittig(ci, k.get_center() + Vector2(0, -1), text, Stil.KLEIN, Color.WHITE)
	return k.size.x
