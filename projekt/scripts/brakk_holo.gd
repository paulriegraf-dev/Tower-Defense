class_name BrakkHolo
extends RefCounted
## Block C (1.12.): Holo-HUD der Ego-Sicht – nur Brakk am PC. Irrtürmer, Sonde 7 und das Handy behalten ihr HUD
## (aktiv() = false). Teil von BrakkAnzeige (`ego.anzeige.holo`).
## Layout A „Konsole“: unten Mitte angeheftet Leben (Lila, wenig Leben Rot) und EXP (Cyan), Stufe links, darüber
## verbunden die Fähigkeiten; unten links der theoretische Schaden/s groß, darüber das Schadensfeld der Runde.
## Hologramm-Sprache über Stil.holo_tafel (Block A; Bildfehler höchstens alle 3,7 s, nie über dem Fadenkreuz).

const Stil := preload("res://scripts/ui/ui_stil.gd")

const HOLO := Color("8a5cff")          # wie Stil.HOLO (Block A)
const HOLO_HELL := Color("c9a8ff")
const HOLO_TEXT := Color("c8f4ff")
const LEBEN := Color("9b6bff")         # eigen: Lila
const LEBEN_HELL := Color("c9a8ff")
const EXP := Color("70d0da")           # eigen: Cyan (Palette Technoclan-Akzent)
const ROT := Color("c8322e")           # Signal Rot (STIL.md)
const ROT_HELL := Color("ff5a6e")

const KONSOLE_B := 460.0               # Leisten-Feld unten Mitte
const KONSOLE_H := 58.0
const LEISTE_H := 60.0                 # Fähigkeiten-Feld darüber
const SLOT := 46.0
const SLOT_ABSTAND := 8.0
const LADUNG_ZAHL := 41.0              # Befehl 24: Platz für „1/3“ rechts neben dem Sprengladungs-Kästchen
const DPS_B := 140.0
const DPS_H := 78.0
const FELD_B := 165.0
const RAND := 10.0
const WENIG_LEBEN := 0.35
const DPS_PULS := 0.45                 # Sekunden: der Schaden/s leuchtet nach einer Änderung auf

var ego: EgoModus
var _dps_text := ""
var _dps_ms := -100000


func _init(e: EgoModus) -> void:
	ego = e


## Neues HUD nur für Brakk am PC (classic und Befehl 24).
func aktiv() -> bool:
	return ego.kit == null and ego.touch == null and ego.brakk != null and ego.brakk.fortschritt != null


## Einstellung „HUD: Konsole / an den Händen“ (Werte.brakk_hud, gespeichert).
static func hud_text() -> String:
	return TranslationServer.translate("HUD") + ": " + (TranslationServer.translate("an den Händen") if Werte.brakk_hud == "haende" else TranslationServer.translate("Konsole"))


static func hud_wechseln() -> void:
	Werte.brakk_hud = "konsole" if Werte.brakk_hud == "haende" else "haende"
	Werte.speichere_einstellungen()


func haende() -> bool:
	return Werte.brakk_hud == "haende"


func _zeit() -> float:
	return Time.get_ticks_msec() / 1000.0


# ------------------------------------------------------------------ Holo-Bausteine

## Umriss: Schräge `c` oben links und unten rechts (wie Stil.holo_umriss).
static func umriss(r: Rect2, c: float) -> PackedVector2Array:
	var p0 := r.position
	var p1 := r.end
	return PackedVector2Array([Vector2(p0.x + c, p0.y), Vector2(p1.x, p0.y), Vector2(p1.x, p1.y - c),
		Vector2(p1.x - c, p1.y), Vector2(p0.x, p1.y), Vector2(p0.x, p0.y + c)])


## Holo-Tafel (C5, Paul: gleiches Aussehen → Block As Stil.holo_tafel; Vergleichsbild c5_vergleich_holotafel.png).
## Anschlussknoten links zeichnet Stil.holo_tafel selbst; "rechts", "oben", "unten" kommen hier dazu.
func tafel(r: Rect2, knoten: String = "", alpha: float = 1.0, ziel: CanvasItem = null) -> void:
	var ci: CanvasItem = ziel if ziel != null else ego._bild
	if r.size.x < 8.0 or r.size.y < 8.0:
		return
	Stil.holo_tafel(ci, r, alpha, _zeit(), knoten == "links")
	if knoten != "" and knoten != "links":
		_knoten(ci, r, knoten, alpha)


## Anschlussknoten: kleiner Ring mit kurzer Leitung an die Tafel.
func _knoten(ci: CanvasItem, r: Rect2, seite: String, a: float) -> void:
	var auf := Vector2.ZERO
	var ort := Vector2.ZERO
	match seite:
		"links":
			auf = Vector2(r.position.x, r.position.y + minf(r.size.y * 0.5, 30.0))
			ort = auf - Vector2(9.0, 0.0)
		"rechts":
			auf = Vector2(r.end.x, r.position.y + minf(r.size.y * 0.5, 30.0))
			ort = auf + Vector2(9.0, 0.0)
		"oben":
			auf = Vector2(r.get_center().x, r.position.y)
			ort = auf - Vector2(0.0, 9.0)
		_:
			auf = Vector2(r.get_center().x, r.end.y)
			ort = auf + Vector2(0.0, 9.0)
	auf = auf.round()
	ort = ort.round()
	ci.draw_line(ort + (auf - ort).normalized() * 3.0, auf, Color(HOLO_HELL, 0.7 * a), 1.0)
	ci.draw_arc(ort, 2.5, 0.0, TAU, 12, Color(HOLO_TEXT, 0.9 * a), 1.0)
	ci.draw_rect(Rect2(ort - Vector2(0.5, 0.5), Vector2.ONE), Color(Color.WHITE, a))


## Kleines Holo-Feld (Kästchen, Zeile): lila Grund, feine Kante, Schräge, heller Eckpunkt. `an` = markiert.
func feld(r: Rect2, an: bool = false, farbe: Color = HOLO, kante: Color = Color(0, 0, 0, 0)) -> void:
	var ci := ego._bild
	if r.size.x < 4.0 or r.size.y < 4.0:
		return
	var c := minf(5.0, minf(r.size.x, r.size.y) * 0.3)
	var u := umriss(r, c)
	ci.draw_colored_polygon(u, Color(farbe, 0.30 if an else 0.16))
	var k := u.duplicate()
	k.append(u[0])
	var kf := kante if kante.a > 0.0 else (Color(HOLO_TEXT, 0.9) if an else Color(HOLO_HELL, 0.5))
	ci.draw_polyline(k, kf, 2.0 if an else 1.0)
	ci.draw_rect(Rect2(r.position.x + c - 1.0, r.position.y - 1.0, 2.0, 2.0), Color(Color.WHITE, 0.9 if an else 0.5))


## Titel in der Holo-Schrift („Brakk Holo Hoch“); Zahlen bleiben VT323 (Stil.schreibe ohne holo).
func titel(p: Vector2, text: String, groesse: int, farbe: Color = HOLO_TEXT) -> float:
	Stil.holo = true
	var w := Stil.schreibe(ego._bild, p, text, groesse, farbe)
	Stil.holo = false
	return w


func titel_breite(text: String, groesse: int) -> float:
	Stil.holo = true
	var w := Stil.breite(text, groesse)
	Stil.holo = false
	return w


# ------------------------------------------------------------------ C3: Überhitzen

const HITZE_FARBEN := [Color("4aa8ff"), Color("9b6bff"), Color("ff9a3d"), Color("e8322e")]   # blau → lila → orange → rot


static func hitze_farbe(h: float) -> Color:
	var t := clampf(h, 0.0, 1.0) * 3.0
	var i := mini(int(t), 2)
	return (HITZE_FARBEN[i] as Color).lerp(HITZE_FARBEN[i + 1], t - i)


# ------------------------------------------------------------------ Layout A: Konsole

func konsole_rect(g: Vector2) -> Rect2:
	return Rect2(roundf((g.x - KONSOLE_B) / 2.0), g.y - KONSOLE_H, KONSOLE_B, KONSOLE_H + 4.0)   # unten angeheftet


## Fähigkeiten-Feld über der Konsole (verbunden).
func leiste_rect(g: Vector2, n: int) -> Rect2:
	var w := n * SLOT + (n - 1) * SLOT_ABSTAND + 24.0
	return Rect2(roundf((g.x - w) / 2.0), g.y - KONSOLE_H - LEISTE_H + 2.0, w, LEISTE_H)


## Schräger Balken aus `n` gleich breiten Stücken mit Lücken (Leben, EXP): Verlauf von hell (oben) nach dunkel, die
## leeren Stücke bleiben als feiner Umriss stehen. `spur` = blasser Rest nach einem Treffer.
const SCHRAEGE := 0.45                 # Versatz oben gegen unten je Höhe

func _stueckbalken(r: Rect2, n: int, anteil: float, farbe: Color, spur: float = 0.0) -> void:
	var ci := ego._bild
	var s := r.size.y * SCHRAEGE
	var luecke := 3.0
	var b := (r.size.x - s - luecke * (n - 1)) / n
	for i in n:
		var x := r.position.x + i * (b + luecke)
		ci.draw_colored_polygon(_schraeg(x, r, b, s), Color(farbe.darkened(0.72), 0.75))
		var sp := clampf(spur * n - i, 0.0, 1.0)
		if spur > anteil and sp * b >= 1.0:
			ci.draw_colored_polygon(_schraeg(x, r, b * sp, s), Color(1.0, 0.92, 0.85, 0.75))
		var voll := clampf(anteil * n - i, 0.0, 1.0)
		if voll * b >= 1.0:
			var v := _schraeg(x, r, b * voll, s)
			ci.draw_polygon(v, PackedColorArray([farbe.lightened(0.38), farbe.lightened(0.38), farbe.darkened(0.28), farbe.darkened(0.28)]))
			ci.draw_line(v[0] + Vector2(0, 1), v[1] + Vector2(0, 1), Color(1, 1, 1, 0.5), 1.0)   # Glanzkante
			if voll < 1.0:
				ci.draw_line(v[1], v[2], Color.WHITE, 2.0)   # Ende des Balkens leuchtet
		var u := _schraeg(x, r, b, s)
		u.append(u[0])
		ci.draw_polyline(u, Color(farbe.lightened(0.45), 0.35), 1.0)


func _schraeg(x: float, r: Rect2, b: float, s: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x + s, r.position.y), Vector2(x + b + s, r.position.y), Vector2(x + b, r.end.y), Vector2(x, r.end.y)])


## Oberkante der Fähigkeiten-Kästchen (für BrakkAnzeige._faehigkeiten).
func slot_y(g: Vector2) -> float:
	return leiste_rect(g, 7).position.y + (LEISTE_H - SLOT) / 2.0


## Leben, EXP, Stufe unten Mitte; dahinter beide Felder (die Kästchen zeichnet danach _faehigkeiten).
func konsole(g: Vector2) -> void:
	var f := ego.brakk.fortschritt
	var k := konsole_rect(g)
	var l := leiste_rect(g, ego.anzeige._leiste_eintraege().size())   # so breit wie die Kästchen (mit [C] sind es acht)
	var frei := ego.anzeige.am_geschuetz()   # ohne Fähigkeiten-Feld
	if not frei:
		tafel(l)
	tafel(k)
	# Verbindung: zwei Anschlussknoten mit Leitung zwischen den Feldern
	for sx: float in [] if frei else [l.position.x + 18.0, l.end.x - 18.0]:
		var p := Vector2(sx, k.position.y).round()
		ego._bild.draw_line(p + Vector2(0, -6), p + Vector2(0, 3), Color(HOLO_HELL, 0.7), 1.0)
		ego._bild.draw_arc(p + Vector2(0, -2), 2.5, 0.0, TAU, 12, HOLO_TEXT, 1.0)
	# Stufe links: kleine Holo-Beschriftung, Zahl groß
	var st := Rect2(k.position.x + 12.0, k.position.y + 8.0, 46.0, KONSOLE_H - 16.0)
	feld(st, false, HOLO)
	titel(Vector2(st.position.x + 6.0, st.position.y + 9.0), Sprache.t("ST", "erfahrung"), 12, Color(HOLO_HELL, 0.9))
	Stil.schreibe_mittig(ego._bild, Vector2(st.get_center().x, st.end.y - 13.0), str(f.stufe), 26, HOLO_TEXT)
	# Leben
	var anteil := clampf(ego.brakk.leben / maxf(1.0, ego.brakk.max_leben), 0.0, 1.0)
	var wenig := anteil <= WENIG_LEBEN
	var x0 := st.end.x + 12.0
	# zehn schräge Stücke statt einer flachen Fläche; die Zahl steht daneben im freien Feld
	var zahl := Rect2(k.end.x - 14.0 - 92.0, k.position.y + 8.0, 92.0, 24.0)
	var lb := Rect2(x0, zahl.position.y, zahl.position.x - 8.0 - x0, zahl.size.y)
	var lf := LEBEN
	if wenig:
		lf = ROT.lerp(ROT_HELL, 0.5 + 0.5 * sin(_zeit() * 7.0))
	if ego._treffer_rot > 0.05:
		var aussen := lb.grow(3.0)
		var s := aussen.size.y * SCHRAEGE
		ego._bild.draw_colored_polygon(_schraeg(aussen.position.x, aussen, aussen.size.x - s, s), Color(ROT_HELL, 0.5 * ego._treffer_rot))
	_stueckbalken(lb, 10, anteil, lf, clampf(ego._leben_spur / maxf(1.0, ego.brakk.max_leben), 0.0, 1.0))
	var jetzt := str(ceili(maxf(ego.brakk.leben, 0.0)))
	var von := " / %d" % roundi(ego.brakk.max_leben)
	var zx := zahl.end.x - Stil.breite(jetzt, 26) - Stil.breite(von, 16)
	Stil.schreibe(ego._bild, Vector2(zx, zahl.get_center().y - 1.0), jetzt, 26, Color.WHITE if not wenig else ROT_HELL)
	Stil.schreibe(ego._bild, Vector2(zx + Stil.breite(jetzt, 26), zahl.get_center().y + 2.0), von, 16, Color(HOLO_HELL, 0.9))
	# EXP (schmal, Cyan)
	_stueckbalken(Rect2(x0, lb.end.y + 6.0, k.end.x - 14.0 - x0, 7.0), 20, f.anteil(), EXP)
	ego._aufstieg_banner(g)


# ------------------------------------------------------------------ Layout A: Schaden/s und Schadensfeld

## Unten links: theoretischer Schaden/s wie im Werte-Fenster (Schaden je Schuss × Schüsse je Sekunde mit Ringen und
## Stufe). Ändert er sich (Stufe, Ring, Buff), leuchtet er kurz auf.
# ------------------------------------------------------------------ C5: Lage-Anzeigen (Classic und Befehl 24)

const KUPFER := Color("e08a4f")        # Gegner (wie Stil.KUPFER)
const GOLD := Color("ffd34d")          # Geld
const GRUEN := Color("257c4e")         # Signal Heilung – nur mit Kreuz
const GELB := Color("f0c040")          # Signal Ziel/Interaktion
const BASIS_BLINK_MS := 2000
const CP_PFEIL_MS := 3000
const GEGNER_NACHLAUF_MS := 400
const MEDKIT_NAH := 5.0                # Felder: „Med-Kit bereit“
const KOMPASS_SICHT := PI / 2.0        # ±90° passen aufs Band

var _welle_gesamt := 0
var _phase_vorher := -1
var _leben_vorher := -1
var _basis_treffer_ms := -100000
var _cp_feind_vorher: Array = []
var _cp_pfeil := {}                    # Checkpoint-Index -> bis (ms)
var _ziel_gegner: Node2D = null
var _ziel_bis_ms := 0


## Winkel einer Kartenposition zur Blickrichtung (0 = geradeaus, positiv = rechts), wie order24.gd hud().
func _winkel_zu(p: Vector2) -> float:
	return Vector2(-sin(ego.gier), -cos(ego.gier)).angle_to(p - ego._fuss2d())


## Liegt eine Kartenposition im Bild (ohne Sichtlinie)? Wie EgoModus.im_blick für einen Punkt.
func _im_bild(p: Vector2) -> bool:
	var hd = ego.spiel.hd
	if hd == null or hd.kamera == null:
		return false
	var p3: Vector3 = ego._zu3d(p, 0.8)
	if hd.kamera.is_position_behind(p3):
		return false
	return hd.kamera.get_viewport().get_visible_rect().has_point(hd.kamera.unproject_position(p3))


## Pfeil am Bildrand in Richtung einer Kartenposition (Ellipse um die Bildmitte).
func randpfeil(g: Vector2, p: Vector2, farbe: Color, groesse: float = 1.0) -> void:
	var dir := Vector2(0.0, -1.0).rotated(_winkel_zu(p))
	var spitze := g / 2.0 + Vector2(dir.x * g.x * 0.42, dir.y * g.y * 0.40)
	spitze.y = clampf(spitze.y, 74.0, g.y - 150.0)   # nicht in die Felder oben Mitte und unten (Konsole, Hände)
	var quer := Vector2(-dir.y, dir.x)
	var s := 12.0 * groesse
	var form := PackedVector2Array([spitze + dir * s, spitze - dir * s + quer * s * 0.85, spitze - dir * s * 0.35, spitze - dir * s - quer * s * 0.85])
	ego._bild.draw_colored_polygon(form, Color(farbe, 0.9))
	var k := form.duplicate()
	k.append(form[0])
	ego._bild.draw_polyline(k, Color(0.05, 0.02, 0.1, 0.8), 1.0)


## Jedes Bild (Holo-HUD): Basis-Feld, Pfeile zu verlorenen Checkpoints bzw. Jagdtrupps, Balken großer Gegner.
func lage(g: Vector2) -> void:
	basisfeld(g)
	var s = ego.spiel
	if s.order24 == null:
		_cp_wache(g)
	else:
		jagdpfeile(g)
		wellenpfeil(g)
	if ego._frei():
		gegner_balken(g)


## 1 (Classic): Holo-Feld oben Mitte – Runde, nächste Gegner (höchstens 3 Arten) und Countdown; im Kampf „noch N“.
func wellenfeld(g: Vector2) -> void:
	var s = ego.spiel
	var phase := int(s.phase)
	if phase == 1 and _phase_vorher != 1:
		_welle_gesamt = 0
	_phase_vorher = phase
	if phase == 2:
		return
	var r := Rect2(roundf(g.x / 2.0 - 210.0), 10.0, 420.0, 50.0)
	tafel(r)
	var runde := (tr_("RUNDE %d · ENDLOS") % int(s.welle)) if Werte.ziel() == "endlos" else (tr_("RUNDE %d/%d") % [int(s.welle), Werte.LETZTE_RUNDE])
	var x := r.position.x + 12.0
	var y := r.position.y + 16.0
	x += titel(Vector2(x, y), runde, 16) + 10.0
	var balken := Rect2(r.position.x + 12.0, r.end.y - 12.0, r.size.x - 24.0, 4.0)
	ego._bild.draw_rect(balken, Color(1, 1, 1, 0.08))
	if bool(s.endkampf):
		Stil.schreibe(ego._bild, Vector2(x, y), tr_("Endkampf – zerstöre das HQ"), 16, KUPFER)
		return
	if phase == 1:
		var noch := int(s._noch_offen()) + (s.gegner as Array).size()
		_welle_gesamt = maxi(_welle_gesamt, noch)
		Stil.schreibe(ego._bild, Vector2(x, y), tr_("noch %d") % noch, 18, KUPFER)
		ego._bild.draw_rect(Rect2(balken.position, Vector2(balken.size.x * float(noch) / maxf(1.0, _welle_gesamt), balken.size.y)), KUPFER)
		return
	var gruppen: Array = (s.naechste_welle() as Dictionary).get("gruppen", []).duplicate()
	gruppen.sort_custom(func(a, b): return int(a["anzahl"]) > int(b["anzahl"]))
	var teile: Array = []
	for gr: Dictionary in gruppen.slice(0, 3):
		var d: Dictionary = Werte.GEGNER.get(str(gr["typ"]), {})
		teile.append("%s ×%d" % [tr_(str(d.get("kurz", d.get("name", gr["typ"])))), int(gr["anzahl"])])
	var text := tr_("nächste: %s") % " · ".join(teile) if not teile.is_empty() else tr_("nächste Welle")
	Stil.schreibe(ego._bild, Vector2(x, y), _kurz_auf(text, r.end.x - 12.0 - x, 16), 16, Color(KUPFER, 0.95))
	var cd: float = ego._countdown
	if cd >= 0.0:
		var voll: float = EgoModus.COUNTDOWN_ERSTE if int(s.welle) <= 1 else EgoModus.COUNTDOWN
		var rest := ceili(cd)
		var f := ROT_HELL if rest <= 5 else EXP
		ego._bild.draw_rect(Rect2(balken.position, Vector2(balken.size.x * clampf(cd / voll, 0.0, 1.0), balken.size.y)), f)
		var t := tr_("%d s · [Enter] jetzt") % rest
		Stil.schreibe(ego._bild, Vector2(r.end.x - 12.0 - Stil.breite(t, 14), r.end.y - 22.0), t, 14, f if rest <= 5 else Stil.TEXT_BLASS)


## 2: Holo-Feld oben links – Basis-Leben und Budget; Treffer an der Basis: Herz blinkt 2 s rot (der Randpfeil zur
## Basis kommt vom Einbruch-Hinweis der Ego-Sicht).
func basisfeld(g: Vector2) -> void:
	var s = ego.spiel
	var leben := int(s.leben)
	var jetzt := Time.get_ticks_msec()
	if _leben_vorher >= 0 and leben < _leben_vorher:
		_basis_treffer_ms = jetzt
	_leben_vorher = leben
	var r := Rect2(10.0, 10.0, 236.0, 40.0)
	var treffer := jetzt - _basis_treffer_ms < BASIS_BLINK_MS
	tafel(r)
	var herz := ROT_HELL if not treffer or (jetzt / 150) % 2 == 0 else Color.WHITE
	if treffer:
		ego._bild.draw_rect(r.grow(-2.0), Color(ROT, 0.18 * (1.0 - float(jetzt - _basis_treffer_ms) / BASIS_BLINK_MS)))
	var y := r.get_center().y
	Stil.symbol(ego._bild, "herz", Vector2(r.position.x + 20.0, y), 3.0, herz)
	var x := r.position.x + 36.0
	x += Stil.schreibe(ego._bild, Vector2(x, y), str(leben), 26, Color.WHITE if not treffer else herz) + 14.0
	Stil.symbol(ego._bild, "muenze", Vector2(x + 8.0, y), 3.0, GOLD)
	x += 22.0
	x += Stil.schreibe(ego._bild, Vector2(x, y), "∞" if bool(s.sandbox) else str(int(s.budget)), 26, GOLD) + 8.0
	if int(s.phase) == 0 and s.order24 == null:
		Stil.schreibe(ego._bild, Vector2(x, y + 2.0), "+%d" % int(s.zins_jetzt()), 14, Color(GOLD, 0.8))
	elif Werte.PRAEMIE_AM_ENDE and int(s.phase) == 1 and s.order24 == null:
		Stil.schreibe(ego._bild, Vector2(x, y + 2.0), tr_("Beute %d") % int(s.beute), 14, KUPFER)


## 3: fällt ein Checkpoint, kurze Meldung und 3 s ein Randpfeil.
func _cp_wache(g: Vector2) -> void:
	var k: Karte = ego.karte
	var jetzt := Time.get_ticks_msec()
	if _cp_feind_vorher.size() != k.cp_feind.size():
		_cp_feind_vorher = k.cp_feind.duplicate()
	for i in k.cp_feind.size():
		if bool(k.cp_feind[i]) and not bool(_cp_feind_vorher[i]):
			_cp_pfeil[i] = jetzt + CP_PFEIL_MS
			ego.spiel.melde(tr_("Checkpoint %d verloren!") % (i + 1), 2.5)
	_cp_feind_vorher = k.cp_feind.duplicate()
	for i: int in _cp_pfeil.keys():
		if jetzt > int(_cp_pfeil[i]) or i >= k.checkpoints.size():
			_cp_pfeil.erase(i)
			continue
		randpfeil(g, k.mitte(k.checkpoints[i]), KUPFER, 1.2)


## Minikarte: Checkpoints (Rauten), Ringfelder (Rahmen), Med-Kits (Kreuze); darunter „CP n/m“ bzw. „Med-Kit bereit“.
## Gibt die Höhe der Zeilen unter der Karte zurück.
func minikarte_zusatz(ci: CanvasItem, o: Vector2, zelle: float, gross: Vector2) -> float:
	var k: Karte = ego.karte
	var s = ego.spiel
	var f := ego.brakk.fortschritt
	for ring: String in f.felder:   # 5: Ringfelder
		var ecke: Vector2i = f.felder[ring]
		ci.draw_rect(Rect2(o + Vector2(ecke) * zelle, Vector2.ONE * zelle * BrakkFortschritt.FELD_GROESSE), ego._ring_farbe(ring), false, 1.0)
	var unten := 0.0
	if s.order24 == null and not k.checkpoints.is_empty():   # 3: Checkpoints
		var gehalten := 0
		for i in k.checkpoints.size():
			var feind: bool = i < k.cp_feind.size() and bool(k.cp_feind[i])
			if not feind:
				gehalten += 1
			var m := o + (Vector2(k.checkpoints[i]) + Vector2(0.5, 0.5)) * zelle
			var h := maxf(3.0, zelle * 0.9)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -h), m + Vector2(h, 0), m + Vector2(0, h), m + Vector2(-h, 0)]), KUPFER if feind else EXP)
		var t := "CP %d/%d" % [gehalten, k.checkpoints.size()]   # sprache: fest (Abkürzung, auch englisch)
		ci.draw_string(Stil.schrift(), o + Vector2(0, gross.y + 20.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, EXP if gehalten == k.checkpoints.size() else KUPFER)
		unten = 18.0
	if s.order24 != null:   # 11: Med-Kits
		var nah := false
		for mk: Dictionary in (s.order24.medkits as Array):
			var z: Vector2i = mk["zelle"]
			var da := bool(mk.get("da", false))
			var m := o + (Vector2(z) + Vector2(0.5, 0.5)) * zelle
			var a := 1.0 if da else 0.35
			var arm := maxf(2.0, zelle * 0.8)
			ci.draw_rect(Rect2(m - Vector2(arm, 1.0), Vector2(arm * 2.0, 2.0)), Color(GRUEN.lightened(0.25), a))
			ci.draw_rect(Rect2(m - Vector2(1.0, arm), Vector2(2.0, arm * 2.0)), Color(GRUEN.lightened(0.25), a))
			ci.draw_arc(m, arm + 2.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 if da else _medkit_anteil(mk)), 16, Color(GRUEN.lightened(0.35), 0.9 * a), 1.0)
			if da and ego._fuss2d().distance_to(k.mitte(z)) <= MEDKIT_NAH * Werte.ZELLE:
				nah = true
		if nah:
			var p := o + Vector2(0, gross.y + 20.0)
			ci.draw_rect(Rect2(p + Vector2(0, -7), Vector2(10, 2)) , GRUEN.lightened(0.25))
			ci.draw_rect(Rect2(p + Vector2(4, -11), Vector2(2, 10)), GRUEN.lightened(0.25))
			ci.draw_string(Stil.schrift(), p + Vector2(16, 0), tr_("Med-Kit bereit"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GRUEN.lightened(0.4))
			unten = 18.0
	return unten


## Bereitschaft eines fehlenden Med-Kits 0..1 (HQ-Kits: gemeinsamer Takt; Zuflucht: eigene Uhr).
func _medkit_anteil(mk: Dictionary) -> float:
	var o = ego.spiel.order24
	var takt := maxf(1.0, float(o.wf("zuflucht_medkit_takt" if mk.has("zuflucht") else "medkit_takt")))
	if mk.has("zuflucht") and o.zuflucht != null:
		for ort: Dictionary in o.zuflucht.orte:
			if str(ort.get("name", "")) == str(mk["zuflucht"]):
				return clampf(float(ort.get("medkit_uhr", 0.0)) / takt, 0.0, 1.0)
	return clampf(float(o._medkit_uhr) / takt, 0.0, 1.0)


## 4: Zeile unter der Ringleiste – Truppen, Fabriken, nächste Truppe in N s (Classic).
func truppen_zeile(rechts: float, y: float) -> void:
	var s = ego.spiel
	var truppen := 0
	for e in s.einheiten:
		if is_instance_valid(e) and not (e is Kommandant) and not (e.get("ist_pilot") == true):
			truppen += 1
	var fabriken := 0
	var naechste := INF
	var takt: float = s.produktion_sek()
	for z: Vector2i in s.fabriken:
		var fb: Dictionary = s.fabriken[z]
		if str(fb.get("typ", "")) == "pilot":
			continue
		fabriken += 1
		if (fb["einheiten"] as Array).size() >= int(s.truppen_limit(z)) or ego.karte.ausgefallen.has(z):
			continue
		naechste = minf(naechste, maxf(0.0, takt - float(fb["timer"])))
	var t := tr_("Truppen %d · Fabriken %d") % [truppen, fabriken] + (tr_(" · nächste in %d s") % ceili(naechste) if naechste < INF else "")
	Stil.schreibe(ego._bild, Vector2(rechts - Stil.breite(t, 14), y), t, 14, Stil.TEXT)


## 4: Fabrik im Blick – klein unter dem Hinweis am Fadenkreuz ihre Truppe und ihr Takt.
func fabrik_info(unter: Vector2, z: Vector2i) -> void:
	var s = ego.spiel
	if s.order24 != null or not s.fabriken.has(z):
		return
	var fb: Dictionary = s.fabriken[z]
	var name := tr_(str((Werte.EINHEITEN.get(str(fb.get("typ", "")), {}) as Dictionary).get("name", fb.get("typ", ""))))
	var voll: bool = (fb["einheiten"] as Array).size() >= int(s.truppen_limit(z))
	var t := tr_("%s · alle %d s") % [name, roundi(float(s.produktion_sek()))] + (tr_(" · voll") if voll else "")
	Stil.schreibe_mittig(ego._bild, unter, t, 14, Color(HOLO_TEXT, 0.85))


## 6: große Gegner und Eliten im Blick – schmaler Kupfer-Balken mit Namen ÜBER dem Fadenkreuz (nicht darauf).
func gegner_balken(g: Vector2) -> void:
	var jetzt := Time.get_ticks_msec()
	var ziel := _gegner_im_blick()
	if ziel != null:
		_ziel_gegner = ziel
		_ziel_bis_ms = jetzt + GEGNER_NACHLAUF_MS
	if _ziel_gegner == null or not is_instance_valid(_ziel_gegner) or jetzt > _ziel_bis_ms or (_ziel_gegner.get("_tot") == true) or (_ziel_gegner.get("kampfunfaehig") == true):
		_ziel_gegner = null
		return
	var e = _echt(_ziel_gegner)
	if e == null or e is Einheit and not (e as Einheit)._sprite.visible:
		return   # unsichtbar geworden: der Balken darf ihn nicht nachträglich verraten
	var anteil := clampf(float(e.leben) / maxf(1.0, float(e.max_leben)), 0.0, 1.0)
	var m := g / 2.0
	var b := Rect2(m.x - 80.0, m.y - 74.0, 160.0, 5.0)
	ego._bild.draw_rect(b.grow(1.0), Color(0.06, 0.02, 0.02, 0.8))
	ego._bild.draw_rect(Rect2(b.position, Vector2(b.size.x * anteil, b.size.y)), KUPFER)
	Stil.schreibe_mittig(ego._bild, Vector2(m.x, b.position.y - 10.0), _gegner_name(e), 14, KUPFER)


func _gegner_im_blick() -> Node2D:
	var s = ego.spiel
	var hd = s.hd
	if hd == null or hd.kamera == null:
		return null
	var von: Vector3 = hd.kamera.global_position
	var r: Vector3 = ego._blick()
	var bis: float = ego._strahl_bis(von, r, EgoModus.SCHUSS_WEITE)
	var bester: Node2D = null
	var naechst := INF
	for e in s.ego_gegner():
		if not is_instance_valid(e) or (e.get("_tot") == true) or (e.get("kampfunfaehig") == true):
			continue
		if not _wichtig(e):
			continue
		if e is Einheit and not (e as Einheit)._sprite.visible:
			continue   # unsichtbar (Sniper im Dunkeln): kein Name, kein Balken
		var t: float = ego._treffer_weite(e, von, r, bis, EgoModus.SCHUSS_WEITE, 0.5)
		if t > 0.0 and t < naechst:
			naechst = t
			bester = e
	return bester


## Befehl 24: Brakk zielt auf Stellvertreter (Order24.TechnoZiel) – gemeint ist die Einheit dahinter.
func _echt(e: Node) -> Node:
	if e is Order24.TechnoZiel:
		var ein: Variant = (e as Order24.TechnoZiel).get("einheit")   # kann schon freigegeben sein – erst prüfen
		return ein as Node if is_instance_valid(ein) else null
	return e


func _wichtig(e: Node) -> bool:
	e = _echt(e)
	if e == null:
		return false
	if e is Gegner:
		return bool((e as Gegner).elite) or BrakkFortschritt.gross(e)
	var d = e.get("daten")
	if d is Dictionary and bool((d as Dictionary).get("elite", false)):
		return true
	var o = ego.spiel.order24
	return o != null and o.nemesis != null and Nemesis.voller_name(o.nemesis.person_von(e)) != ""


func _gegner_name(e: Node) -> String:
	if e is Order24.TechnoZiel:
		e = _echt(e)
	if e is Gegner:
		var d: Dictionary = Werte.GEGNER.get((e as Gegner).typ, {})
		return tr_(str(d.get("name", (e as Gegner).typ))) + (tr_(" · Elite") if (e as Gegner).elite else "")
	var o = ego.spiel.order24
	if o != null and o.nemesis != null:
		var n := Nemesis.anzeige_name(o.nemesis.person_von(e))
		if n == "" and o.herausforderer != null and e == o.herausforderer.einheit:
			n = Nemesis.voller_name(o.herausforderer.person)   # Sonde 7: eigener Datensatz, in keiner Liste
		if n != "":
			return n
	return tr_(str((e.get("daten") as Dictionary).get("name", ""))) + tr_(" · Elite")


## 9 (Befehl 24): Kupfer-Randpfeile zu den nächsten bis zu 3 Jagdtrupps außerhalb der Sicht, größer = näher.
func jagdpfeile(g: Vector2) -> void:
	var o = ego.spiel.order24
	var fuss: Vector2 = ego._fuss2d()
	var liste: Array = []   # [Abstand, Mitte]
	for t: Dictionary in (o.trupps as Array):
		if str(t.get("modus", "")) == "vorstoss":
			continue   # der Vorstoß bleibt verdeckt
		var summe := Vector2.ZERO
		var n := 0
		var gesehen := false
		for e in (t.get("mitglieder", []) as Array):
			if not is_instance_valid(e) or (e.get("kampfunfaehig") == true):
				continue
			summe += (e as Node2D).position
			n += 1
			if ego.im_blick(e):
				gesehen = true
		if n == 0 or gesehen:
			continue
		var mitte := summe / n
		liste.append([fuss.distance_to(mitte), mitte])
	liste.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for e: Array in liste.slice(0, 3):
		var felder := float(e[0]) / Werte.ZELLE
		randpfeil(g, e[1], KUPFER, clampf(1.8 - felder / 20.0, 0.8, 1.8))


## Boss-Präsenz 3 (7.12., Paul): Randmarker der Bodenwelle – warnt ein Band außerhalb des Bilds (hinter Brakk), ein
## oranger Pfeil am Bildrand dorthin.
func wellenpfeil(g: Vector2) -> void:
	var hf = ego.spiel.order24.herausforderer
	if hf == null or hf.reihe == null or hf.reihe.bild == null:
		return
	var p: Vector2 = hf.reihe.bild.randmarker(ego._fuss2d())
	if p != Vector2.INF and not _im_bild(p):
		randpfeil(g, p, Werte.BOSS_TELEGRAPH_ORANGE, 1.5)


## 10 (Befehl 24): Sprengladungen als [C]-Feld rechts an der Fähigkeiten-Leiste (Konsole).
func ladungen_feld(g: Vector2) -> void:
	var o = ego.spiel.order24
	if o == null:
		return
	# Kästchen wie in der Leiste, der Zähler steht rechts daneben im Feld (nicht mehr über dem Rahmen)
	var l := leiste_rect(g, 7)
	var t := Rect2(l.end.x + 6.0, l.position.y, 7.0 + SLOT + LADUNG_ZAHL, l.size.y)
	tafel(t)
	_ladung_kaestchen(Rect2(l.end.x + 13.0, slot_y(g), SLOT, SLOT), int(o.ladungen), int(o.w("spreng_max")))
	if bool(o.geheim):   # Überläufer: [C] tippen = Ringfeld, halten = Ladung
		Stil.schreibe(ego._bild, t.position + Vector2(2.0, -6.0), tr_("[C] Ringfeld · halten: Ladung"), 12, HOLO_TEXT)


## Kästchen mit der Sprengladung, [C] wie bei den Fähigkeiten daneben, „n/max“ rechts neben dem Kästchen. Die kleine
## Fassung an der Hand (30 statt 46 hoch) zeigt die Holo-Glyphe wie die Felder daneben.
func _ladung_kaestchen(r: Rect2, n: int, n_max: int) -> void:
	var da := n > 0
	var gross := r.size.y >= SLOT
	feld(r, false, HOLO, Color(HOLO_TEXT if da else Stil.TEXT_BLASS, 0.85))
	if gross:
		BrakkSymbole.zeichne_ladung(ego._bild, r.get_center() - Vector2(0, 4), 1.0, Color.WHITE if da else Color(0.5, 0.5, 0.56))
	else:
		BrakkSymbole.glyphe(ego._bild, "ladung", r.get_center(), 2.0, HOLO_TEXT if da else Stil.TEXT_BLASS)
	Stil.schreibe_mittig(ego._bild, Vector2(r.get_center().x, r.end.y + (-7.0 if gross else 7.0)), "C", 14 if gross else 10, Color.WHITE)
	Stil.schreibe_mittig(ego._bild, Vector2(r.end.x + (LADUNG_ZAHL * 0.5 if gross else 16.0), r.get_center().y), "%d/%d" % [n, n_max], 22 if gross else 16, HOLO_TEXT if da else Stil.TEXT_BLASS)


## 8, 12, 14 (Befehl 24): Uhr-Feld mit Phasen-Reiter (Symbol, Name, Zeit bis zur nächsten Phase), HQ-Einnahme als
## Kupfer-Balken (ab 50 % blinkend) und darunter ein schmales Kompassband. Gibt die Unterkante zurück.
func uhrfeld(g: Vector2) -> float:
	var o = ego.spiel.order24
	var m := Vector2(g.x / 2.0, 116.0)
	var breit := maxf(340.0, Stil.breite(str(o.phase_text()), 14) + 24.0)   # die Zeile vor dem Boss ist länger
	var r := Rect2(m.x - breit * 0.5, m.y - 18.0, breit, 50.0)
	var jagd := bool(o.jagd)
	tafel(r)
	var rest := ceili(o.uhr_sek())
	var farbe := ROT_HELL if jagd else HOLO_TEXT
	Stil.schreibe_mittig(ego._bild, Vector2(m.x, r.position.y + 14.0), tr_("Befehl 24 · %d:%02d") % [rest / 60, rest % 60], 20, farbe)
	Stil.schreibe_mittig(ego._bild, Vector2(m.x, r.position.y + 31.0), str(o.phase_text()), 14, Stil.TEXT_BLASS)
	var bal := Rect2(r.position.x + 10.0, r.end.y - 9.0, r.size.x - 20.0, 3.0)
	ego._bild.draw_rect(Rect2(bal.position, Vector2(bal.size.x * clampf(float(o.balken_anteil()), 0.0, 1.0), bal.size.y)), farbe)
	if bool(o.einnahme_sichtbar()):   # 14: HQ-Einnahme
		var a := float(o.vorstoss_anteil)
		var hb := Rect2(r.position.x + 10.0, r.end.y - 4.0, r.size.x - 20.0, 3.0)
		var blink := a >= 0.5 and (Time.get_ticks_msec() / 200) % 2 == 0
		var hf: Color = o.hqgang.farbe()
		ego._bild.draw_rect(hb, Color(hf, 0.2))
		ego._bild.draw_rect(Rect2(hb.position, Vector2(hb.size.x * a, hb.size.y)), Color.WHITE if blink else hf)
	_phasen_reiter(r)
	_kompass(Rect2(r.position.x + 20.0, r.end.y + 5.0, r.size.x - 40.0, 14.0))
	return r.end.y + 20.0


## 8: Reiter oben links am Uhr-Feld – Symbol und Name der Phase; rechts die Zeit bis zur nächsten Phase.
func _phasen_reiter(uhr: Rect2) -> void:
	var o = ego.spiel.order24
	var name := ""
	var art := ""
	var naechste := ""
	var bis := -1.0
	var pz: float = o.plan_zeit()
	if o.herausforderer != null and o.herausforderer.laeuft():
		name = tr_("Herausforderung")
		art = "duell"
	elif bool(o.geheim):
		name = tr_("Überläufer")
		art = "jagd"
	else:
		var ph := str(o.phase())
		name = str(o._phase_name()).get_slice(" · ", 0)   # nur der Kurzname – der ganze Satz steht unter der Uhr und lief hier in die Zeit rechts
		art = ph
		if ph == "flucht":
			naechste = tr_("Sabotage")
			bis = float(o.wf("flucht_sek")) - pz
		elif ph == "sabotage":
			naechste = tr_("Jagd")
			bis = float(o.wf("jagd_start")) - pz
		elif bool(o.w("vorstoss")) and pz < float(o.wf("vorstoss_start")):
			naechste = tr_("Vorstoß")
			bis = float(o.wf("vorstoss_start")) - pz
	var w := titel_breite(name.to_upper(), 12) + 34.0
	var r := Rect2(uhr.position.x + 8.0, uhr.position.y - 18.0, w, 17.0)
	feld(r, true, HOLO)
	_phasen_glyphe(art, Vector2(r.position.x + 11.0, r.get_center().y), ROT_HELL if bool(o.jagd) else HOLO_TEXT)
	titel(Vector2(r.position.x + 22.0, r.get_center().y), name.to_upper(), 12, Color.WHITE)
	if bis > 0.0:
		var t := tr_("%s in %d:%02d") % [naechste, int(bis) / 60, int(bis) % 60]
		Stil.schreibe(ego._bild, Vector2(uhr.end.x - 8.0 - Stil.breite(t, 14), r.get_center().y), t, 14, Color(HOLO_TEXT, 0.85))


const PHASEN_GLYPHEN := {
	"flucht": ["..#..", "...#.", "#####", "...#.", "..#.."],
	"sabotage": ["..#..", ".###.", "#####", ".###.", "..#.."],
	"jagd": [".#.#.", "#...#", "..#..", "#...#", ".#.#."],
	"vorstoss": ["#....", "####.", "#####", "#....", "#...."],
	"duell": ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
}


func _phasen_glyphe(art: String, mitte: Vector2, farbe: Color) -> void:
	var b: Array = PHASEN_GLYPHEN.get(art, PHASEN_GLYPHEN["jagd"])
	var px := 2.0
	var o := (mitte - Vector2(5, 5) * px / 2.0).round()
	for y in b.size():
		for x in (b[y] as String).length():
			if (b[y] as String)[x] == "#":
				ego._bild.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), farbe)


## 12: schmales Kompassband – Myriaden-HQ (Kupfer), Zufluchten (Cyan), Lichtterminal (Gelb); ±90° um den Blick.
func _kompass(r: Rect2) -> void:
	var o = ego.spiel.order24
	var ci := ego._bild
	ci.draw_rect(r, Color(0.06, 0.03, 0.15, 0.55))
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), Color(HOLO_HELL, 0.5))
	for i in range(-6, 7):   # Striche alle 15°
		var x := r.get_center().x + float(i) / 6.0 * r.size.x / 2.0
		ci.draw_rect(Rect2(x, r.end.y - (5.0 if i % 2 == 0 else 3.0), 1.0, 5.0 if i % 2 == 0 else 3.0), Color(HOLO_HELL, 0.45))
	ci.draw_rect(Rect2(r.get_center().x - 1.0, r.position.y, 2.0, 4.0), HOLO_TEXT)   # Blickrichtung
	var hq: Vector2 = o.hq_mitte()
	if not bool(o.hq_eingenommen):
		_kompass_marke(r, hq, KUPFER, "HQ")   # sprache: fest (auch englisch)
		if o.am_terminal(hq):
			_kompass_marke(r, hq + Vector2(0.01, 0.0), GELB, "", true)
	if o.zuflucht != null:
		for ort: Dictionary in o.zuflucht.orte:
			var felder: Array = ort.get("felder", [])
			if felder.is_empty() or bool(ort.get("verloren", false)):
				continue
			var mitte := Vector2.ZERO
			for z: Vector2i in felder:
				mitte += ego.karte.mitte(z)
			_kompass_marke(r, mitte / felder.size(), EXP, str(ort.get("name", "Z")).left(1))


func _kompass_marke(r: Rect2, p: Vector2, farbe: Color, text: String, raute: bool = false) -> void:
	var w := _winkel_zu(p)
	var ausserhalb := absf(w) > KOMPASS_SICHT
	var x := r.get_center().x + clampf(w / KOMPASS_SICHT, -1.0, 1.0) * (r.size.x / 2.0 - 4.0)
	var m := Vector2(roundf(x), r.get_center().y)
	var a := 0.55 if ausserhalb else 1.0
	if raute:
		ego._bild.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -5), m + Vector2(5, 0), m + Vector2(0, 5), m + Vector2(-5, 0)]), Color(farbe, a))
		return
	ego._bild.draw_rect(Rect2(m - Vector2(2, 4), Vector2(4, 8)), Color(farbe, a))
	if text != "":
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, -10), text, 10, Color(farbe, a))


## 13: Fortschrittsring um das Fadenkreuz beim Sabotieren (wie beim Abbauen).
func sabotage_ring(m: Vector2, px: float) -> void:
	var o = ego.spiel.order24
	if o == null or (o.sabo as Dictionary).is_empty():
		return
	var anteil := clampf(float(o.sabo["t"]) / maxf(0.01, float(o.wf("sabotage_halten"))), 0.0, 1.0)
	ego._bild.draw_arc(m, 11.0 * px, -PI / 2.0, -PI / 2.0 + TAU * anteil, 32, Stil.WARN, 2.0 * px)


## Übersetzen in einer RefCounted-Klasse (tr() gibt es nur an Objekten mit Übersetzung im Baum).
static func tr_(t: String) -> String:
	return TranslationServer.translate(t)


func _kurz_auf(text: String, weite: float, groesse: int) -> String:
	if Stil.breite(text, groesse) <= weite:
		return text
	while text.length() > 1 and Stil.breite(text + "…", groesse) > weite:
		text = text.left(text.length() - 1)
	return text.strip_edges() + "…"


# ------------------------------------------------------------------ Layout C: an den Händen (Block C4)

## Punkte in Bildpunkten der Waffenbilder (wie BALKEN_*): Leben läuft an der Außenkante der linken Hand vom Handgelenk
## zum Handrücken; DPS sitzt neben dem rechten Handgelenk; die Glyphen hängen über der linken Laufspitze.
const HAND_LEBEN := [Vector2(62, 79), Vector2(59, 43)]      # pistole.png (links gespiegelt → Außenkante links)
const HAND_DPS := Vector2(64, 58)                           # pistole_rechts.png
const HAND_GLYPHEN := Vector2(8, 2)                         # pistole.png: Laufspitze
const GLYPHE := 26.0
const GLYPHE_ABSTAND := 4.0

var _xf_links := Transform2D.IDENTITY
var _xf_rechts := Transform2D.IDENTITY
var _waffe_px := 3.0
var _waffe_groesse := Vector2(192, 288)


## Von BrakkAnzeige._male_bild: wo die Pistolen gerade stehen (mit Gang, Sway, Rückstoß), wie in _waffe gedreht.
## `w_r`/`w_l` = zusätzliche Drehung der Hände (Rollen beim Laufen, Tumble), damit die Anzeigen mitgehen.
func haende_merken(r_pos: Vector2, l_pos: Vector2, ts: Vector2, wpx: float, neigung: float, w_r: float = 0.0, w_l: float = 0.0) -> void:
	_waffe_px = wpx
	_waffe_groesse = ts
	_xf_rechts = Transform2D(-neigung + w_r, Vector2.ONE, 0.0, r_pos.round() + Vector2(ts.x / 2.0, ts.y))
	_xf_links = Transform2D(neigung + w_l, Vector2(-1.0, 1.0), 0.0, l_pos.round() + Vector2(ts.x / 2.0, ts.y))


## Anker der Hand-Anzeigen aus dem neuen Pistolenbild (BrakkWaffenbild.ANKER), sonst die alten Werte.
func _anker_hand(was: String) -> Variant:
	var w := ego.waffen
	if ego.touch == null and w.da():
		match was:
			"leben": return w.anker(false, "hand")
			"dps": return w.anker(true, "dps")
			"glyphen": return w.anker(false, "glyphen")
	match was:
		"leben": return HAND_LEBEN
		"dps": return HAND_DPS
	return HAND_GLYPHEN


func _hand(rechts: bool, p: Vector2) -> Vector2:
	var lokal := Vector2(-_waffe_groesse.x / 2.0, -_waffe_groesse.y) + p * _waffe_px
	return (_xf_rechts if rechts else _xf_links) * lokal


## Leben (Lila, wenig Leben Rot pulsierend) als Leuchtstreifen an der linken Hand, EXP als dünner Cyan-Streifen
## daneben, Stufe als kleine Zahl am Handgelenk; Schaden/s klein am rechten Handgelenk.
func haende_zeichnen(g: Vector2) -> void:
	var ci := ego._bild
	var f := ego.brakk.fortschritt
	var hl: Array = _anker_hand("leben")
	var a := _hand(false, hl[0])
	var b := _hand(false, hl[1])
	var n := (b - a).orthogonal().normalized()
	if n.x > 0.0:
		n = -n   # nach außen (links)
	a += n * 8.0
	b += n * 8.0
	var anteil := clampf(ego.brakk.leben / maxf(1.0, ego.brakk.max_leben), 0.0, 1.0)
	var wenig := anteil <= WENIG_LEBEN
	var puls := 0.5 + 0.5 * sin(_zeit() * 7.0)
	var lf := ROT.lerp(ROT_HELL, puls) if wenig else LEBEN
	var dicke := 7.0
	if ego._treffer_rot > 0.05:
		ci.draw_line(a, b, Color(ROT_HELL, ego._treffer_rot), dicke + 8.0)
	ci.draw_line(a, b, Color(lf, 0.22 if not wenig else 0.22 + 0.2 * puls), dicke + 10.0)   # Schein
	ci.draw_line(a, b, Color(0.05, 0.02, 0.12, 0.85), dicke + 2.0)
	if ego._leben_spur > ego.brakk.leben:
		ci.draw_line(a, a.lerp(b, clampf(ego._leben_spur / maxf(1.0, ego.brakk.max_leben), 0.0, 1.0)), Color(1.0, 0.92, 0.85, 0.8), dicke)
	ci.draw_line(a, a.lerp(b, anteil), lf, dicke)
	ci.draw_line(a + n * 2.0, (a + n * 2.0).lerp(b + n * 2.0, anteil), Color(LEBEN_HELL if not wenig else ROT_HELL, 0.9), 2.0)   # Glanzkante
	# EXP: dünn, auf der Innenseite
	var ea := a - n * 9.0
	var eb := b - n * 9.0
	ci.draw_line(ea, eb, Color(0.02, 0.08, 0.1, 0.8), 4.0)
	ci.draw_line(ea, ea.lerp(eb, f.anteil()), EXP, 2.0)
	# Lebenszahl klein am oberen Ende, Stufe am Handgelenk
	Stil.schreibe(ci, b + n * 10.0 + Vector2(-Stil.breite("%d" % ceili(maxf(ego.brakk.leben, 0.0)), 16), -6.0), "%d" % ceili(maxf(ego.brakk.leben, 0.0)), 16, Color.WHITE if not wenig else ROT_HELL)
	var st := a + n * 12.0 + Vector2(0.0, -16.0)
	var sr := Rect2(st - Vector2(17, 11), Vector2(22, 22))
	feld(sr, false, HOLO)
	Stil.schreibe_mittig(ci, sr.get_center() + Vector2(0, 1), str(f.stufe), 18, HOLO_TEXT)
	titel(sr.position + Vector2(-1.0, -8.0), Sprache.t("ST", "erfahrung"), 10, Color(HOLO_HELL, 0.9))
	# Schaden/s am rechten Handgelenk
	var stand := _dps_stand()
	var d := _hand(true, _anker_hand("dps")) + Vector2(10.0, -10.0)
	var dp: float = stand[2]
	if dp > 0.0:
		ci.draw_rect(Rect2(d + Vector2(-4, -14), Vector2(Stil.breite(str(stand[0]), 26) + 8.0, 28.0)), Color(EXP, 0.22 * dp))
	Stil.schreibe(ci, d, str(stand[0]), 26 if dp < 0.5 else 28, HOLO_TEXT.lerp(Color.WHITE, dp))
	titel(d + Vector2(0.0, 18.0), tr_("SCHADEN/S"), 10, Color(HOLO_HELL, 0.95))
	ringboni(Rect2(d - Vector2(4.0, 14.0), Vector2(60.0, 40.0)), true)   # C5: [Alt]
	ego._aufstieg_banner(g)


## Fähigkeiten als kleine Holo-Glyphen über der linken Hand; Abklingzeit füllt das Feld von oben dunkel.
func glyphen(liste: Array, flucht: bool) -> void:
	var f := ego.brakk.fortschritt
	if f == null:
		return
	var ci := ego._bild
	var anker := _hand(false, _anker_hand("glyphen"))
	var o := (anker + Vector2(-60.0, -42.0)).round()
	o.x = maxf(o.x, 240.0)   # nicht in die Bauliste
	var neu_sym := ego.kit == null and ego.touch == null and BrakkSymbole.textur() != null   # 13×12-Glyphen
	var gs := 30.0 if neu_sym else GLYPHE
	if neu_sym:
		o.y -= 4.0
	for i in liste.size():
		var e: Array = liste[i]
		var art: String = e[0]
		var r := Rect2(o + Vector2(i * (gs + GLYPHE_ABSTAND), 0.0), Vector2(gs, gs))
		var offen := art == "treppe" or f.frei(art)
		var rest := clampf(float(e[2]), 0.0, 1.0)
		var farbe := HOLO_TEXT if offen and rest <= 0.0 else (Stil.TEXT_BLASS if offen else Color(0.35, 0.37, 0.42))
		if art == "ulti" and offen and rest <= 0.0:
			farbe = Color("c9a6ff")
		feld(r, false, HOLO, Color(farbe, 0.8) if offen else Color(0.3, 0.3, 0.4, 0.5))
		if not (neu_sym and BrakkSymbole.glyphe(ci, art, r.get_center(), 2.0, farbe)):
			ego.anzeige._glyphe(art, r.get_center() - Vector2(0, 3), 2.0, farbe)
		if offen and rest > 0.0:
			ci.draw_rect(Rect2(r.position, Vector2(gs, gs * rest)), Color(0, 0, 0, 0.55))
		Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.end.y + 7.0), str(e[1]) if offen else Sprache.t("St.%d", "erfahrung") % int(BrakkFortschritt.ab_tabelle(f.anfuehrer)[art]), 10, Color.WHITE if offen else Stil.TEXT_BLASS)
		if art == "ulti" and offen and rest > 0.0:
			var txt := "%d/%d" % [f.ulti_ladung, BrakkFortschritt.ULTI_KILLS] if ego.spiel.welle >= f.ulti_ab_welle else tr_("R.%d") % f.ulti_ab_welle
			Stil.schreibe_mittig(ci, Vector2(r.get_center().x, r.position.y - 7.0), txt, 10, Color("c9a6ff"))
		if flucht and str(e[1]) in Order24.FLUCHT_GESPERRT:
			ci.draw_rect(r, Color(0.02, 0.02, 0.04, 0.7))
	var o24 = ego.spiel.order24
	if o24 != null:   # C5 (10): Sprengladungen als Glyphe mit Zahl
		var rl := Rect2(o + Vector2(liste.size() * (gs + GLYPHE_ABSTAND), 0.0), Vector2(gs, gs))
		_ladung_kaestchen(rl, int(o24.ladungen), int(o24.w("spreng_max")))
		if bool(o24.geheim):   # Überläufer: [C] halten
			Stil.schreibe_mittig(ci, Vector2(rl.get_center().x, rl.position.y - 7.0), Sprache.t("halten", "taste"), 10, HOLO_TEXT)
	if flucht:
		Stil.schreibe(ci, o + Vector2(0.0, -16.0), tr_("Weg hier!"), 16, Color("ff8a6a"))


## C5 (Paul): [Alt] gehalten – Ring-Boni (Ringname + Wirkung wie im alten Werte-Fenster) neben dem Schaden/s.
## `neben` = Feld des Schadens/s; `links` = links davon (Hände: rechtes Handgelenk), sonst rechts (Konsole).
func ringboni(neben: Rect2, links: bool) -> void:
	if not Input.is_key_pressed(KEY_ALT):
		return
	var f := ego.brakk.fortschritt
	var zusatz: Array = ego.anzeige._werte_zeilen()["zusatz"]
	var zeilen: Array = []   # [Text, Farbe, Einzug]
	for ring: String in f.ringe:
		var wirkung: Array = []
		for e: Array in zusatz:
			if e.size() > 2 and str(e[2]) == ring:
				wirkung.append(e)
		if wirkung.is_empty():
			continue
		zeilen.append([tr_("%s · St.%d") % [tr_(str(BrakkFortschritt.RINGE[ring]["name"])), f.ring_stufe(ring)], ego._ring_farbe(ring), false])
		for e: Array in wirkung:
			zeilen.append([str(e[0]), Stil.TEXT, true])
	if zeilen.is_empty():
		zeilen.append([tr_("keine Ring-Boni"), Stil.TEXT_BLASS, false])
	var w := 214.0
	var h := 26.0 + zeilen.size() * 16.0
	var x := neben.position.x - w - 10.0 if links else maxf(neben.end.x + 10.0, RAND + FELD_B + 12.0)   # rechts neben dem Schadensfeld
	var r := Rect2(x, neben.end.y - h, w, h)
	tafel(r)
	titel(r.position + Vector2(10.0, 11.0), tr_("RINGE [ALT]"), 12, Color(HOLO_HELL, 0.9))
	for i in zeilen.size():
		var z: Array = zeilen[i]
		var p := r.position + Vector2(18.0 if bool(z[2]) else 10.0, 28.0 + i * 16.0)
		if not bool(z[2]):
			ego._bild.draw_rect(Rect2(p + Vector2(0, -3), Vector2(6, 6)), z[1])
			p.x += 10.0
		Stil.schreibe(ego._bild, p, str(z[0]), 14, z[1])


## Theoretischer Schaden/s [Text, Zeilen des Werte-Fensters, Puls 0..1 nach einer Änderung].
func _dps_stand() -> Array:
	var zeilen: Array = ego.anzeige._werte_zeilen()["zeilen"]
	var text := str(zeilen[2][2])
	var jetzt := Time.get_ticks_msec()
	if _dps_text != "" and text != _dps_text:
		_dps_ms = jetzt
	_dps_text = text
	var t := clampf((jetzt - _dps_ms) / 1000.0 / DPS_PULS, 0.0, 1.0)
	return [text, zeilen, 1.0 - UiBewegung.weich(t)]


func dps(g: Vector2) -> Rect2:
	var stand := _dps_stand()
	var text: String = stand[0]
	var zeilen: Array = stand[1]
	var puls: float = stand[2]
	var r := Rect2(RAND, g.y - RAND - DPS_H, DPS_B, DPS_H)
	tafel(r)
	var farbe := HOLO_TEXT.lerp(Color.WHITE, puls)
	if puls > 0.0:
		ego._bild.draw_rect(Rect2(r.position + Vector2(6, 8), Vector2(r.size.x - 12.0, 34.0)), Color(EXP, 0.22 * puls))
	Stil.schreibe(ego._bild, Vector2(r.position.x + 12.0, r.position.y + 25.0), text, 40 if puls < 0.5 else 44, farbe)
	titel(Vector2(r.position.x + 12.0, r.position.y + 52.0), tr_("SCHADEN/S"), 14, Color(HOLO_HELL, 0.95))
	var klein := "%s × %s/s" % [str(zeilen[0][2]), str(zeilen[1][2])]   # sprache: fest (nur Zahlen)
	Stil.schreibe(ego._bild, Vector2(r.position.x + 12.0, r.position.y + 68.0), klein, 14, Stil.TEXT_BLASS)
	ringboni(r, false)   # C5: [Alt]
	return r


## Schadensfeld der Runde (Inhalt wie die [Tab]-Liste im Brakk-Mode): Anteil Brakks, seine Quellen, die anderen.
## `unten` = Unterkante. Zeichnet nur, wenn links die Bauliste nicht steht.
func schadensfeld(g: Vector2, unten: float) -> void:
	var spiel := ego.spiel
	var f := ego.brakk.fortschritt
	var runde := maxi(int(spiel.runde_stats_welle), 1)
	var quellen: Dictionary = f.schaden_runden.get(str(runde), {})
	var brakk := 0.0
	var gesamt := 0.0
	var andere: Array = []
	for q: String in spiel.runde_stats:
		var e: Dictionary = spiel.runde_stats[q]
		var s := float(e.get("schaden", 0.0))
		gesamt += s
		if q == "fabrik:-1,-1":
			brakk += s
		elif s > 0.0:
			andere.append(e)
	andere.sort_custom(func(a, b): return float(a["schaden"]) > float(b["schaden"]))
	andere = andere.slice(0, 2)
	var liste: Array = []
	for q: String in BrakkFortschritt.quellen(f.anfuehrer):
		if float(quellen.get(q, 0.0)) > 0.0:
			liste.append([q, float(quellen[q])])
	liste.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	liste = liste.slice(0, 3)
	var zeile := 16.0
	var h := 24.0 + 20.0 + maxi(liste.size(), 1) * zeile + (6.0 + andere.size() * zeile if not andere.is_empty() else 0.0) + 6.0
	var r := Rect2(RAND, unten - h, FELD_B, h)
	tafel(r)
	var rechts := r.end.x - 8.0
	titel(Vector2(r.position.x + 10.0, r.position.y + 11.0), tr_("RUNDE %d") % runde, 14)
	var summe := "%d" % roundi(gesamt)
	Stil.schreibe(ego._bild, Vector2(rechts - Stil.breite(summe, 14), r.position.y + 11.0), summe, 14, Stil.TEXT_BLASS)
	var y := r.position.y + 24.0
	var anteil := brakk / maxf(1.0, gesamt)
	Stil.schreibe(ego._bild, Vector2(r.position.x + 10.0, y + 9.0), "Brakk", 18, HOLO_TEXT)   # sprache: fest (Eigenname)
	var pz := "%d %%" % roundi(100.0 * anteil)
	Stil.schreibe(ego._bild, Vector2(rechts - Stil.breite(pz, 18), y + 9.0), pz, 18, HOLO_TEXT)
	var bal := Rect2(r.position.x + 56.0, y + 6.0, 46.0, 6.0)
	ego._bild.draw_rect(bal, Color(1, 1, 1, 0.07))
	ego._bild.draw_rect(Rect2(bal.position, Vector2(bal.size.x * anteil, bal.size.y)), LEBEN)
	y += 20.0
	if liste.is_empty():
		Stil.schreibe(ego._bild, Vector2(r.position.x + 12.0, y + 7.0), tr_("noch kein Schaden"), 14, Stil.TEXT_BLASS)
	for i in liste.size():
		var e: Array = liste[i]
		var yy := y + i * zeile + 7.0
		var teil := float(e[1]) / maxf(1.0, brakk)
		Stil.schreibe(ego._bild, Vector2(r.position.x + 12.0, yy), _kurz(str(BrakkFortschritt.QUELLEN[e[0]]), 80.0), 14, Stil.TEXT)
		ego._bild.draw_rect(Rect2(r.position.x + 98.0, yy - 2.0, 24.0, 4.0), Color(1, 1, 1, 0.07))
		ego._bild.draw_rect(Rect2(r.position.x + 98.0, yy - 2.0, 24.0 * teil, 4.0), Color(EXP, 0.8))
		var z := "%d %%" % roundi(100.0 * teil)
		Stil.schreibe(ego._bild, Vector2(rechts - Stil.breite(z, 14), yy), z, 14, Stil.TEXT_BLASS)
	y += maxi(liste.size(), 1) * zeile
	if andere.is_empty():
		return
	ego._bild.draw_rect(Rect2(r.position.x + 8.0, y + 2.0, r.size.x - 16.0, 1.0), Color(HOLO_HELL, 0.25))
	y += 6.0
	for i in andere.size():
		var e: Dictionary = andere[i]
		var yy := y + i * zeile + 7.0
		var z := "%d %%" % roundi(100.0 * float(e["schaden"]) / maxf(1.0, gesamt))
		Stil.schreibe(ego._bild, Vector2(r.position.x + 12.0, yy), _kurz(str(e.get("name", "?")), FELD_B - 56.0), 14, Stil.TEXT_BLASS)
		Stil.schreibe(ego._bild, Vector2(rechts - Stil.breite(z, 14), yy), z, 14, Stil.TEXT_BLASS)


func _kurz(text: String, weite: float) -> String:
	if Stil.breite(text, 14) <= weite:
		return text
	while text.length() > 1 and Stil.breite(text + "…", 14) > weite:
		text = text.left(text.length() - 1)
	return text.strip_edges() + "…"
