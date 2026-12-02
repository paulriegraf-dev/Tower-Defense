extends Control
## Schadensliste: [Tab] (oder der Knopf oben rechts) schaltet sie an und aus. Sie zeigt, wer in dieser Runde wie viel Schaden gemacht hat –
## je Fabrik (alle ihre Truppen zusammen), je Turmart und je Batterie. Balken im Verhältnis zum Spitzenreiter.

const Stil := preload("res://scripts/ui/ui_stil.gd")

var spiel: Node
var per_knopf := false   # Liste an/aus ([Tab] oder Knopf oben rechts)
var _blaetter := {}

const ZEILE := 22.0
const BREITE := 280.0
const BALKEN_MAX := 110.0   # so lang wird der Balken des Spitzenreiters – Verhältnis, nicht volle Breite


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)   # UI-Raster 640×360 wie die übrige Oberfläche


var _tab_vorher := false

func _process(_delta: float) -> void:
	# [Tab] schaltet um (16.11.): einmal drücken = an, nochmal = aus – wie der Knopf oben rechts
	var tab := Input.is_physical_key_pressed(KEY_TAB)
	if tab and not _tab_vorher:
		per_knopf = not per_knopf
	_tab_vorher = tab
	var an: bool = per_knopf and spiel._menue == null
	if spiel.get("order24") != null and spiel.order24 != null and not spiel.order24.geheim:
		an = false   # 20.11. (Paul): Befehl 24 – keine Schadensliste (erst im geheimen Verlauf wieder)
	if spiel.brakk_modus and spiel.get("ego") != null and spiel.ego != null and spiel.ego.anzeige.holo.aktiv():
		an = false   # 1.12. (Block C5, Paul): Brakk-HUD – [Tab] blendet stattdessen das Schadensfeld ein (brakk_holo.gd)
	var handy: bool = spiel.brakk_modus and spiel.get("ego") != null and spiel.ego != null and spiel.ego.touch != null
	scale = Vector2.ONE * Stil.UI_SKALA * (B_HANDY if handy else 1.0)
	if an != visible:
		visible = an
	if visible:
		queue_redraw()


func _draw() -> void:
	if spiel.brakk_modus and spiel.kommandant != null and spiel.kommandant.fortschritt != null:
		_male_brakk()   # 19.11.
		return
	var eintraege: Array = []   # [Quelle, Eintrag]
	for q: String in spiel.runde_stats:
		var e: Dictionary = spiel.runde_stats[q]
		if float(e.get("schaden", 0.0)) > 0.0:
			eintraege.append([q, e])
	eintraege.sort_custom(func(a, b): return float(a[1]["schaden"]) > float(b[1]["schaden"]))
	var n := maxi(eintraege.size(), 1)
	var hoehe := 28.0 + n * ZEILE + 5.0
	var o := Vector2(20, roundf((Werte.KARTE_OBEN + 64) / 2.0))
	var zeit := Time.get_ticks_msec() / 1000.0
	# 01.12. (Block A4): Holo-Rahmen statt Metallplatte – das Fenster ist „aus Brakks Sicht“ eingeblendet
	draw_colored_polygon(Stil.holo_umriss(Rect2(o, Vector2(BREITE, hoehe)), 12.0), Color(0.04, 0.02, 0.1, 0.55))
	Stil.holo_tafel(self, Rect2(o, Vector2(BREITE, hoehe)), 1.0, zeit, false)
	var gesamt := 0.0
	for e: Array in eintraege:
		gesamt += float(e[1]["schaden"])
	Stil.holo = true
	Stil.schreibe(self, o + Vector2(10, 12), "Schaden in Runde %d" % maxi(spiel.runde_stats_welle, 1), Stil.GROSS, Color.WHITE)
	Stil.holo = false
	var rechts := "gesamt %d · [Tab] schließt" % roundi(gesamt)
	Stil.schreibe(self, o + Vector2(BREITE - 8.0 - Stil.breite(rechts, Stil.KLEIN), 12), rechts, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
	if eintraege.is_empty():
		Stil.schreibe(self, o + Vector2(10, 35), "Noch kein Schaden in dieser Runde.", Stil.NORMAL, Color(Stil.HOLO_TEXT, 0.6))
		return
	var spitze := float(eintraege[0][1]["schaden"])
	var puls := UiBewegung.puls(zeit)
	for i in eintraege.size():
		var e: Dictionary = eintraege[i][1]
		var y := o.y + 24.0 + i * ZEILE
		var farbe := _balkenfarbe(str(eintraege[i][0]), e)
		if i == 0:   # Spitzenreiter: Zeile pulsiert ruhig (Lila-Schein nach rechts auslaufend)
			var r := Rect2(o.x + 3.0, y, BREITE - 6.0, ZEILE - 1.0)
			var c0 := Color(Stil.HOLO, 0.10 + 0.14 * puls)
			var c1 := Color(Stil.HOLO, 0.0)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))
			draw_rect(Rect2(r.position, Vector2(1.0, r.size.y)), Color(Stil.HOLO_TEXT, 0.5 + 0.5 * puls))
		_bild(e, Vector2(o.x + 6, y + 1))
		Stil.schreibe(self, Vector2(o.x + 30, y + 6), str(e.get("name", "?")), Stil.NORMAL, Color.WHITE if i == 0 else Stil.HOLO_TEXT)
		Stil.schreibe(self, Vector2(o.x + 30, y + 15), "%d Kills" % int(e.get("kills", 0)), Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.55))
		var wert := float(e["schaden"])
		var bx := o.x + 158.0
		var zahl := str(roundi(wert))
		Stil.schreibe(self, Vector2(bx - 6.0 - Stil.breite(zahl, Stil.NORMAL), y + 11), zahl, Stil.NORMAL, Color.WHITE if i == 0 else Stil.HOLO_TEXT)
		var laenge := roundf(maxf(2.0, BALKEN_MAX * 0.85 * wert / maxf(spitze, 1.0)))   # Spitzenreiter bei 85 %: es geht ums Verhältnis
		_leuchtstreifen(Rect2(bx, y + 7, laenge, 6), farbe, 1.0 + (0.35 * puls if i == 0 else 0.0))


## 01.12. (Block A4): Farbe des Balkens – Truppen in der Kennfarbe ihrer Stufe-2-Wahl (TruppenGrafik.KENNFARBE),
## Türme in ihrer Turmfarbe (TURMARTEN.farbe), sonst (ohne Wahl, Brakk, Batterie) Lila.
func _balkenfarbe(quelle: String, e: Dictionary) -> Color:
	if quelle.begins_with("turm:"):
		return Color(str(e.get("farbe", "c9a8ff")))
	if quelle.begins_with("fabrik:"):
		var xy := quelle.substr(7).split(",")
		var f: Variant = spiel.fabriken.get(Vector2i(int(xy[0]), int(xy[1])))
		if f is Dictionary:
			var kenn: Array = TruppenGrafik.KENNFARBE.get(str((f as Dictionary).get("wahl2", "")), [])
			if kenn.size() > 2:
				return Color(str(kenn[2]))
	return Stil.HOLO_HELL


## 01.12. (Block A4): Leuchtstreifen – schwache Spur über die volle Länge, Füllung mit heller Oberkante und weißem
## Kopf; `hell` > 1 lässt ihn aufleuchten (Spitzenreiter).
func _leuchtstreifen(r: Rect2, farbe: Color, hell: float = 1.0) -> void:
	draw_rect(Rect2(r.position, Vector2(BALKEN_MAX, r.size.y)), Color(Stil.HOLO, 0.12))
	draw_rect(Rect2(r.position.x, r.end.y, BALKEN_MAX, 1.0), Color(Stil.HOLO_HELL, 0.18))
	draw_rect(Rect2(r.position - Vector2(0, 1), Vector2(r.size.x, r.size.y + 2.0)), Color(farbe, 0.12 * hell))   # Schein
	draw_rect(r, Color(farbe, minf(1.0, 0.55 * hell)))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), Color(farbe.lightened(0.35), minf(1.0, 0.9 * hell)))
	draw_rect(Rect2(r.end.x - 1.0, r.position.y, 1.0, r.size.y), Color(Color.WHITE, minf(1.0, 0.7 * hell)))

## Kleines Bild der Quelle: erstes Bild aus dem Animationsblatt, sonst ein Farbfeld (Türme).
func _bild(e: Dictionary, ecke: Vector2) -> void:
	if e.has("blatt"):
		var pfad: String = e["blatt"]
		if not _blaetter.has(pfad):
			_blaetter[pfad] = load(pfad)
		var k: int = int(e.get("zelle", 48))
		draw_texture_rect_region(_blaetter[pfad], Rect2(ecke + Vector2(-2, -2), Vector2(20, 20)), Rect2(0, 0, k, k))
	else:
		var farbe := Color(str(e.get("farbe", "7fe0ff")))
		draw_rect(Rect2(ecke + Vector2(2, 2), Vector2(14, 14)), Color("2a2038"))
		draw_rect(Rect2(ecke + Vector2(5, 5), Vector2(8, 8)), farbe)


## 19.11. (Paul): [Tab] im Brakk-Mode – dezent am linken Rand, damit man es offen lassen mag: Brakk mit seinem Anteil
## am Schaden der Runde und Balken je Quelle (die stärksten vier), darunter klein die stärksten drei Truppen und Türme.
const B_BREITE := 120.0
const B_ZEILE := 8.0
const B_QUELLEN := 4
const B_ANDERE := 3
const B_HANDY := 1.6      # 19.11. (Paul): am Handy größer (die Bauliste ist dort ohnehin weg, solange die Liste offen ist)


## Text auf eine Breite kürzen (mit „…“).
func _kurz(text: String, weite: float) -> String:
	if Stil.breite(text, Stil.KLEIN) <= weite:
		return text
	while text.length() > 2 and Stil.breite(text + "…", Stil.KLEIN) > weite:
		text = text.substr(0, text.length() - 1)
	return text.strip_edges() + "…"


func _male_brakk() -> void:
	Stil.zusatz = scale.x / Stil.UI_SKALA   # 19.11.: am Handy größer – Schrift in echter Größe
	_male_brakk_inhalt()
	Stil.zusatz = 1.0


func _male_brakk_inhalt() -> void:
	var f: BrakkFortschritt = spiel.kommandant.fortschritt
	var runde := maxi(spiel.runde_stats_welle, 1)
	var quellen: Dictionary = f.schaden_runden.get(str(runde), {})
	var brakk := 0.0
	var andere: Array = []
	var gesamt := 0.0
	for q: String in spiel.runde_stats:
		var e: Dictionary = spiel.runde_stats[q]
		var s := float(e.get("schaden", 0.0))
		gesamt += s
		if q == "fabrik:-1,-1":
			brakk += s
		elif s > 0.0:
			andere.append(e)
	andere.sort_custom(func(a, b): return float(a["schaden"]) > float(b["schaden"]))
	andere = andere.slice(0, B_ANDERE)
	var liste: Array = []
	for q: String in BrakkFortschritt.quellen(f.anfuehrer):   # 20.11.: Quellen je Anführer
		if float(quellen.get(q, 0.0)) > 0.0:
			liste.append([q, float(quellen[q])])
	liste.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	liste = liste.slice(0, B_QUELLEN)
	var hoehe := 9.0 + 12.0 + 9.0 + maxi(liste.size(), 1) * B_ZEILE + (5.0 + andere.size() * B_ZEILE if not andere.is_empty() else 0.0) + 4.0
	var o := Vector2(6.0, 46.0)   # links unter der Statusleiste; die Bauliste der Ego-Sicht rückt darunter
	# 01.12. (Block A4): Holo-Rahmen (dezent), Brakk in Weiß/Lila statt Gold (Gold = Geld)
	draw_colored_polygon(Stil.holo_umriss(Rect2(o, Vector2(B_BREITE, hoehe)), 6.0), Color(0.04, 0.02, 0.1, 0.5))
	Stil.holo_tafel(self, Rect2(o, Vector2(B_BREITE, hoehe)), 0.75, Time.get_ticks_msec() / 1000.0, false)
	var rechts := o.x + B_BREITE - 5.0
	Stil.schreibe(self, o + Vector2(6, 6), "Runde %d" % runde, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
	var summe := "gesamt %d" % roundi(gesamt)
	Stil.schreibe(self, Vector2(rechts - Stil.breite(summe, Stil.KLEIN), o.y + 6), summe, Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.6))
	# Brakk: erste Zeile sein Schaden je Sekunde (gemessen), darunter sein Anteil an der Runde
	var y := o.y + 11.0
	Stil.schreibe(self, Vector2(o.x + 6, y + 5), "Brakk" if f.anfuehrer == "brakk" else _kurz(Anfuehrer.name(f.anfuehrer), 30.0), Stil.NORMAL, Color.WHITE)   # 20.11.
	var dps := "%d Schaden/s" % roundi(f.dps_gemessen())
	Stil.schreibe(self, Vector2(rechts - Stil.breite(dps, Stil.NORMAL), y + 5), dps, Stil.NORMAL, Color.WHITE)
	y += 9.0
	Stil.schreibe(self, Vector2(o.x + 10, y + 5), "Anteil", Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))
	var anteil := "%d %%" % roundi(100.0 * brakk / maxf(1.0, gesamt))
	Stil.schreibe(self, Vector2(rechts - Stil.breite(anteil, Stil.NORMAL), y + 5), anteil, Stil.NORMAL, Stil.HOLO_TEXT)
	draw_rect(Rect2(o.x + 36, y + 3, 52, 4), Color(Stil.HOLO, 0.15))
	draw_rect(Rect2(o.x + 36, y + 3, 52.0 * brakk / maxf(1.0, gesamt), 4), Color(Stil.HOLO_HELL, 0.8))
	y += 12.0
	if liste.is_empty():
		Stil.schreibe(self, Vector2(o.x + 10, y + 4), "noch kein Schaden", Stil.KLEIN, Stil.TEXT_BLASS)
	for i in liste.size():
		var e: Array = liste[i]
		var yy := y + i * B_ZEILE
		Stil.schreibe(self, Vector2(o.x + 10, yy + 4), _kurz(str(BrakkFortschritt.QUELLEN[e[0]]), 50.0), Stil.KLEIN, Stil.TEXT)
		draw_rect(Rect2(o.x + 62, yy + 2, 30, 3), Color(Stil.HOLO, 0.15))
		draw_rect(Rect2(o.x + 62, yy + 2, 30.0 * float(e[1]) / maxf(1.0, brakk), 3), Color(Stil.HOLO_HELL, 0.7))
		var zahl := "%d %%" % roundi(100.0 * float(e[1]) / maxf(1.0, brakk))
		Stil.schreibe(self, Vector2(rechts - Stil.breite(zahl, Stil.KLEIN), yy + 4), zahl, Stil.KLEIN, Stil.TEXT_BLASS)
	y += maxi(liste.size(), 1) * B_ZEILE
	if andere.is_empty():
		return
	y += 2.0
	draw_rect(Rect2(o.x + 6, y, B_BREITE - 11.0, 0.5), Color(1, 1, 1, 0.14))
	y += 3.0
	for i in andere.size():
		var e: Dictionary = andere[i]
		var yy := y + i * B_ZEILE
		var zahl := "%d %%" % roundi(100.0 * float(e["schaden"]) / maxf(1.0, gesamt))
		Stil.schreibe(self, Vector2(o.x + 10, yy + 4), _kurz(str(e.get("name", "?")), B_BREITE - 42.0), Stil.KLEIN, Stil.TEXT_BLASS)
		Stil.schreibe(self, Vector2(rechts - Stil.breite(zahl, Stil.KLEIN), yy + 4), zahl, Stil.KLEIN, Stil.TEXT_BLASS)
