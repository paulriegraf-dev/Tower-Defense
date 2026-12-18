class_name PaulGabelBild
extends RefCounted
## Gabelung bei Rang II als eigener Moment der Bauphase (nach der Beförderung, vor dem Koffer): Holo-Band mit einem Satz,
## darunter zwei große Karten – Zeichen, Name, Wirkung als Zahl, was sie bringt (welche Akten, wie viele davon gerade im
## Koffer liegen) und ein Beispiel mit echtem Betrag. Schließen nur durch Wahl oder „Später wählen“ (paul.gabel_spaeter).
## Gehört zu PaulTafel (modus "gabel"); dazu das kleine Zeichen der Spezialisierung auf den Akten und die Übersicht.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const KARTE := Vector2(216, 168)
const T_KARTEN := 0.35          # das Band steht, die Karten kommen
const WAHL_SEK := 0.6           # Stempel auf der gewählten Karte, dann weiter
const GOLD := Color("ffd66b")

## Zeichen je Spezialisierung: Bild aus PaulTafel._zeichen oder ein Outfit-Teil (_teil_bild).
const BILDER := {
	"architekt": "kat_bau", "massenbau": "sach_waelle", "abrissexperte": "kat_umbau", "recycling": "kat_wirtschaft",
	"scharfschuetze": "kat_kampf", "drillmeister": "sach_fabrik", "festung": "sach_leben", "wegebauer": "kat_taktik",
	"ruecklage": "kat_wirtschaft", "grosshandel": "vorkasse", "gluecksritter": "mischmeister", "rueckversicherung": "versicherung",
}
## Welche Akten ein Filter aus Werte.PAUL_GABELUNG meint.
const AKTEN := {
	"form": "Formations-Akten", "abriss": "Abriss-Akten", "kills:turm": "Turm-Kill-Akten", "kills:truppen": "Truppen-Kill-Akten",
	"leben": "Akten ohne Lebensverlust", "weg": "Weg- und Besatzungs-Akten", "budget": "Budget-Akten", "ausgaben": "Ausgabe-Akten",
	"pflicht": "Akten mit Haken",
}

var tafel: PaulTafel
var r := ""                     # Richtung, deren Gabelung gerade offen ist
var infos: Array = []           # je Karte info()
var wahl := -1                  # gewählte Karte (Stempel läuft)
var _wahl_t := 0.0


func _init(t: PaulTafel) -> void:
	tafel = t


func auf(richtung: String) -> void:
	r = richtung
	wahl = -1
	infos = [info(tafel.paul, r, 0), info(tafel.paul, r, 1)]


func waehle(i: int) -> void:
	if wahl >= 0:
		return
	wahl = i
	_wahl_t = 0.0
	Ton.spiele(tafel.paul.spiel, "paul_stempel", -2.0, 0.0, "hit-thud")


func takt(delta: float) -> void:
	if wahl < 0:
		return
	_wahl_t += delta
	if _wahl_t >= WAHL_SEK:
		tafel.paul.gabel_waehlen(r, wahl)
		wahl = -1
		tafel.zu()


# ------------------------------------------------------------------ Was die Wahl bringt

## {"zahl", "bringt", "beispiel", "alt", "neu", "muenze"} für Spezialisierung `i` der Richtung `ri`, alles schon übersetzt.
## Gerechnet wird mit dem aktuellen Angebot; liegt keine passende Akte darin, mit einer aus der Liste.
static func info(p: PaulModus, ri: String, i: int) -> Dictionary:
	var s: Dictionary = Werte.PAUL_GABELUNG[ri][i]
	var filter := str(s.get("filter", ""))
	var vorher := p.spezial.duplicate()
	var aus := {"zahl": "", "bringt": "", "beispiel": "", "alt": "", "neu": "", "muenze": true}
	var akten := Sprache.t(str(AKTEN.get(filter, "")))
	if s.has("lohn"):
		var prozent := roundi(float(s["lohn"]) * 100.0)
		var passend: Array = p.angebot.filter(func(l: Dictionary) -> bool: return PaulModus._passt(Auftraege.eintrag(str(l["id"])), filter))
		aus["zahl"] = Sprache.t("+%d %% Lohn") % prozent
		aus["bringt"] = Sprache.t("%s zahlen +%d %% Lohn") % [akten, prozent] + _im_koffer(p, passend.size())
		var a := _beispiel_akte(passend, func(e: Dictionary) -> bool: return PaulModus._passt(e, filter))
		var grund := int(passend[0]["budget"]) if not passend.is_empty() else Auftraege.lohn(a, int(p.spiel.welle))
		aus["beispiel"] = _beispiel_zeile(a, not passend.is_empty())
		aus["alt"] = str(roundi(grund * p.lohn_mal(a)))
		p.spezial[ri] = str(s["id"])
		aus["neu"] = str(roundi(grund * p.lohn_mal(a)))
	elif s.has("ziel"):
		var prozent := roundi((1.0 - float(s["ziel"])) * 100.0)
		var passend: Array = p.angebot.filter(func(l: Dictionary) -> bool: return not _kleineres_ziel(l, s).is_empty())
		aus["zahl"] = Sprache.t("-%d %% Ziel") % prozent
		aus["bringt"] = Sprache.t("%s haben ein %d %% kleineres Ziel bei gleichem Lohn") % [akten, prozent] + _im_koffer(p, passend.size())
		aus["muenze"] = false
		var als_lauf := func(e: Dictionary) -> Dictionary:
			return {"id": e["id"], "ziele": (e["bed"] as Array).map(func(b: Array) -> float: return Auftraege._ziel(b[1], int(p.spiel.welle), p.spiel))}
		var a := _beispiel_akte(passend, func(e: Dictionary) -> bool: return not _kleineres_ziel(als_lauf.call(e), s).is_empty())
		var z := _kleineres_ziel(passend[0] if not passend.is_empty() else als_lauf.call(a), s)
		aus["beispiel"] = _beispiel_zeile(a, not passend.is_empty())
		if not z.is_empty():
			aus["alt"] = str(z[1])
			aus["neu"] = str(z[2])
	elif s.has("waelle"):
		aus["zahl"] = Sprache.t("+%d Erdwälle") % int(s["waelle"])
		aus["bringt"] = Sprache.t("Ab der nächsten Bauphase liegen jedes Mal %d Erdwälle mehr gratis bereit.") % int(s["waelle"])
		aus["beispiel"] = Sprache.t("Das spart dir je Bauphase")
		aus["neu"] = str(int(s["waelle"]) * Werte.kosten_wall())
	elif s.has("abriss"):
		var preis := int(Werte.KOSTEN_TURM)
		var fest := float(Werte.af("erstattung"))
		aus["zahl"] = Sprache.t("+%d Punkte Abriss") % roundi(float(s["abriss"]) * 100.0)
		aus["bringt"] = Sprache.t("Jeder Abriss zahlt ab sofort mehr vom Baupreis zurück.")
		aus["beispiel"] = Sprache.t("Zurück für einen Turm (%d)") % preis
		aus["alt"] = str(roundi(preis * minf(1.0, fest + p.abriss_plus())))
		p.spezial[ri] = str(s["id"])
		aus["neu"] = str(roundi(preis * minf(1.0, fest + p.abriss_plus())))
	else:
		var haken: Array = p.angebot.filter(func(l: Dictionary) -> bool: return Auftraege.eintrag(str(l["id"])).has("strafe_leben"))
		aus["zahl"] = Sprache.t("Gold statt Leben")
		aus["bringt"] = Sprache.t("Akten mit Haken kosten dich nie mehr Leben") + _im_koffer(p, haken.size())
		aus["beispiel"] = Sprache.t("1 Leben kostet dich heute")
		aus["neu"] = str(roundi(int(p.spiel.budget) * float(s["gold_statt_leben"])))
	p.spezial = vorher
	return aus


## Anhang „– 2 davon liegen gerade im Koffer.“; ohne Koffer nur der Punkt.
static func _im_koffer(p: PaulModus, n: int) -> String:
	if p.angebot.is_empty():
		return "."
	if n == 0:
		return Sprache.t(" – gerade liegt keine im Koffer.")
	return Sprache.t(" – 1 davon liegt gerade im Koffer.") if n == 1 else Sprache.t(" – %d davon liegen gerade im Koffer.") % n


static func _beispiel_zeile(a: Dictionary, im_koffer: bool) -> String:
	return (Sprache.t("Im Koffer: %s") if im_koffer else Sprache.t("Zum Beispiel: %s")) % Sprache.t(str(a.get("name", "")))


## Erste passende Akte des Angebots, sonst die leichteste passende der Liste.
static func _beispiel_akte(passend: Array, gut: Callable) -> Dictionary:
	if not passend.is_empty():
		return Auftraege.eintrag(str(passend[0]["id"]))
	for st in 4:
		for a: Dictionary in Auftraege.LISTE:
			if int(a["stufe"]) == st and not a.has("police") and gut.call(a):
				return a
	return {}


## [Stelle, altes Ziel, neues Ziel] der ersten Bedingung von `lauf`, die Spezialisierung `s` verkleinert; sonst leer.
static func _kleineres_ziel(lauf: Dictionary, s: Dictionary) -> Array:
	var bed: Array = Auftraege.eintrag(str(lauf["id"])).get("bed", [])
	for i in mini(bed.size(), (lauf["ziele"] as Array).size()):
		var alt := float(lauf["ziele"][i])
		if str(bed[i][2]) != "min" or alt <= 1.0 or not PaulModus._passt({"bed": [bed[i]]}, str(s.get("filter", ""))):
			continue
		var neu := maxf(1.0, roundf(alt * float(s["ziel"])))
		if neu < alt:
			return [i, roundi(alt), roundi(neu)]
	return []


## Abschnitt der Übersicht [I]: Richtungen, Ränge und Gabelung kurz erklärt.
static func uebersicht() -> Array[String]:
	var aus: Array[String] = []
	var rn: Array = []
	for ri: String in Werte.PAUL_RICHTUNGEN:
		rn.append("%s (%s)" % [Sprache.t(str(Werte.PAUL_RICHTUNGEN[ri]["name"])), Sprache.t(str(Werte.PAUL_RICHTUNGEN[ri]["rang3"]))])
	aus.append(Sprache.t("Richtungen: jede erfüllte Akte zählt für ihre Richtung; Rang I/II/III bei %d/%d/%d Akten gibt +%d/%d/%d %% Lohn darauf und mehr solche Akten im Koffer. Rang III: %s") % [
		int(Werte.PAUL_RAENGE[0]), int(Werte.PAUL_RAENGE[1]), int(Werte.PAUL_RAENGE[2]), roundi(float(Werte.PAUL_RANG_LOHN[0]) * 100.0), roundi(float(Werte.PAUL_RANG_LOHN[1]) * 100.0), roundi(float(Werte.PAUL_RANG_LOHN[2]) * 100.0), ", ".join(PackedStringArray(rn))])
	if Werte.PAUL_GABELUNG_AN:
		aus.append(Sprache.t("Gabelung: Bei Rang II wählst du vor dem Koffer eine von zwei Spezialisierungen dieser Richtung. Sie gilt für den Rest der Partie; passende Akten tragen im Koffer ihr Zeichen. Dazu kommen die Rang-Aufträge der Richtung."))
		for ri: String in Werte.PAUL_GABELUNG:
			var g: Array = Werte.PAUL_GABELUNG[ri]
			aus.append(Sprache.t("%s II: %s (%s) oder %s (%s)") % [Sprache.t(str(Werte.PAUL_RICHTUNGEN[ri]["name"])),
				Sprache.t(str(g[0]["name"])), Sprache.t(str(g[0]["text"])), Sprache.t(str(g[1]["name"])), Sprache.t(str(g[1]["text"]))])
	var mn: Array = Werte.PAUL_MISCH.map(func(m: Array) -> String: return "%s = %s + %s" % [Sprache.t(str(m[2])), Sprache.t(str(Werte.PAUL_RICHTUNGEN[m[0]]["name"])), Sprache.t(str(Werte.PAUL_RICHTUNGEN[m[1]]["name"]))])
	aus.append(Sprache.t("Mischrichtungen (beide ab Rang I, +%d %% auf beide): %s. Allrounder: %d Richtungen mit je %d Akten, +%d %% auf alles.") % [roundi(Werte.PAUL_MISCH_LOHN * 100.0), ", ".join(PackedStringArray(mn)), int(Werte.PAUL_ALLROUNDER[0]), int(Werte.PAUL_ALLROUNDER[1]), roundi(float(Werte.PAUL_ALLROUNDER[2]) * 100.0)])
	return aus


# ------------------------------------------------------------------ Zeichnen

## Zeichen der Spezialisierung `id`, rund `gross` UI-Einheiten groß (ganze Bildpunkte, damit es scharf bleibt).
func zeichen(ci: Control, id: String, mitte: Vector2, gross: float) -> void:
	var bild := str(BILDER.get(id, ""))
	var tex: Texture2D = tafel._zeichen.get(bild, tafel._teil_bild.get(bild))
	if tex != null:
		Stil.bild(ci, tex, mitte, maxi(1, roundi(gross * Stil.skala() / tex.get_size().x)))


func rect(i: int, k: float = 1.0) -> Rect2:
	var m := Vector2(320, 190).lerp(Vector2(320 + (i * 2 - 1) * 116, 190), tafel._aus_ruck(k))
	if i == tafel._hover and wahl < 0:
		m.y -= 5.0
	var g := KARTE * lerpf(0.25, 1.0, ease(k, 0.4))
	return Rect2(m - g / 2.0, g)


func male(ci: Control, t: float) -> void:
	if t < 0.0 or r == "":
		return
	var rw: Dictionary = Werte.PAUL_RICHTUNGEN[r]
	var k := clampf(t / 0.3, 0.0, 1.0)
	tafel._male_band_grund(ci, k, tafel.tr("SPEZIALISIERUNG"))
	Stil.schreibe_mittig(ci, Vector2(320, 78), tafel.tr("%s Rang II: Wähle deine Spezialisierung – sie gilt für den Rest der Partie.") % tafel.tr(str(rw["name"])),
		Stil.NORMAL, Color(Color.WHITE, k))
	for i in 2:
		_male_karte(ci, i, clampf((t - T_KARTEN + 0.15 - i * 0.1) / 0.3, 0.0, 1.0), Color(rw["farbe"]))
	if t > T_KARTEN + 0.3 and wahl < 0:
		ci.draw_rect(Rect2(Vector2(252, 287), Vector2(136, 14)), Color("150520"))   # darunter laufen Meldungen durch
		tafel._knopf(ci, Rect2(Vector2(250, 286), Vector2(140, 16)), tafel.tr("Später wählen  [Esc]"), tafel.gabel_vertagen, Stil.HOLO_TEXT)


func _male_karte(ci: Control, i: int, k: float, farbe: Color) -> void:
	if k <= 0.0:
		return
	var s: Dictionary = Werte.PAUL_GABELUNG[r][i]
	var inf: Dictionary = infos[i]
	var f := rect(i, k)
	var hell := (i == tafel._hover and wahl < 0) or i == wahl
	ci.draw_colored_polygon(Stil.fase(f, 5.0), Color("150520"))
	ci.draw_colored_polygon(Stil.fase(f.grow(-1.0), 4.0), Color(GOLD, 0.9) if hell else Color("644170"))
	ci.draw_colored_polygon(Stil.fase(f.grow(-2.0), 3.0), Color("1b1a28"))
	if k < 0.97:   # wird noch ausgeteilt
		return
	var x := f.position.x + 12.0
	var y := f.position.y
	var w := f.size.x - 24.0
	# Kopf: Zeichen mit Schein, daneben Name und die Wirkung als Zahl
	var puls := 0.5 + 0.5 * sin(tafel._zeit * 3.0 + i)
	var zm := Vector2(x + 22.0, y + 34.0)
	for g in 4:
		ci.draw_circle(zm, 25.0 - g * 5.0, Color(farbe, 0.05 + 0.03 * puls))
	zeichen(ci, str(s["id"]), zm + Vector2(0, roundf(1.5 * sin(tafel._zeit * 2.2 + i))), 32.0)
	var name_: Array = Stil.passend(tafel.tr(str(s["name"])), w - 52.0, Stil.GROSS, Stil.NORMAL)
	Stil.titel(ci, Vector2(x + 52.0, y + 24.0), str(name_[1]), int(name_[0]), GOLD)
	Stil.schreibe_passend(ci, Vector2(x + 52.0, y + 43.0), str(inf["zahl"]), w - 52.0, Stil.GROSS, Color.WHITE, Stil.NORMAL)
	ci.draw_line(Vector2(x, y + 64.0), Vector2(x + w, y + 64.0), Color("4a3150"))
	# Was sie bringt
	Stil.schreibe(ci, Vector2(x, y + 73.0), tafel.tr("WAS SIE BRINGT"), Stil.KLEIN, Color("b08fb0"))
	Stil.absatz_passend(ci, Vector2(x, y + 81.0), str(inf["bringt"]), w, 36.0, Stil.NORMAL, Color.WHITE, Stil.KLEIN)
	# Beispiel mit echtem Betrag
	var b := Rect2(Vector2(x - 4.0, f.end.y - 46.0), Vector2(w + 8.0, 37.0))
	ci.draw_rect(b, Color(GOLD, 0.12))
	Stil.schreibe_passend(ci, b.position + Vector2(5, 9), str(inf["beispiel"]), b.size.x - 10.0, Stil.KLEIN, GOLD, Stil.KLEIN - 2)
	var bx := b.position.x + 5.0
	var by := b.position.y + 25.0
	if bool(inf["muenze"]):
		Stil.symbol(ci, "muenze", Vector2(bx + 5.0, by), 1.5, Stil.GOLD)
		bx += 15.0
	else:
		bx += Stil.schreibe(ci, Vector2(bx, by), tafel.tr("Ziel:") + " ", Stil.NORMAL, Stil.HOLO_TEXT)
	if str(inf["alt"]) != "":
		bx += Stil.schreibe(ci, Vector2(bx, by), str(inf["alt"]) + " → ", Stil.GROSS, Color(Stil.HOLO_TEXT, 0.7))
	Stil.titel(ci, Vector2(bx, by - 2.0), str(inf["neu"]), Stil.GROSS, Color("9be37b"))
	if i == wahl:   # GEWÄHLT knallt darauf
		var sk := clampf(_wahl_t / 0.12, 0.0, 1.0)
		ci.draw_rect(f.grow(-3.0), Color(0.05, 0.03, 0.1, 0.65 * sk))
		tafel._abdruck(ci, "gewaehlt", f.get_center(), -0.12, 3.0, Color(GOLD, sk), lerpf(3.4, 2.0, sk), tafel.tr("GEWÄHLT"))
	elif wahl >= 0:
		ci.draw_rect(f, Color(0.05, 0.03, 0.1, 0.6))
	tafel._knoepfe.append([f, waehle.bind(i)])


## Kleines Zeichen der Spezialisierung auf einer passenden Akte im Koffer, unten auf dem Rand der Mappe.
func male_marke(ci: Control, mitte: Vector2, s: Dictionary, lauf: Dictionary, weite: float) -> void:
	var text := tafel.tr("Ziel %d → %d") % [int(lauf["ziel_alt"]), int(lauf["ziel_neu"])] if s.has("ziel") else tafel.tr(str(s["name"]))
	var pt: Array = Stil.passend(text, weite - 16.0, Stil.KLEIN, Stil.KLEIN - 2)
	var w := Stil.breite(str(pt[1]), int(pt[0])) + 16.0
	var f := Rect2((mitte - Vector2(w / 2.0, 6)).round(), Vector2(w, 12))
	ci.draw_rect(f, Color("7a5418"))
	ci.draw_rect(f.grow(-1.0), Color("ffe9a8"))
	zeichen(ci, str(s["id"]), f.position + Vector2(7, 6), 9.0)
	Stil.schreibe(ci, f.position + Vector2(13, 6), str(pt[1]), int(pt[0]), Color("5a3a10"))


## Hinweis im Koffer, solange eine Gabelung vertagt ist: Lederstreifen, Klick öffnet die Wahl.
func male_hinweis(ci: Control, f: Rect2) -> void:
	var p := tafel.paul
	var ueber := f.has_point(tafel._flaeche.get_local_mouse_position())
	tafel._leder(ci, f, ueber, 0.6 + 0.4 * sin(tafel._zeit * 4.0))
	var text := tafel.tr("%s II: Spezialisierung offen") % tafel.tr(str(Werte.PAUL_RICHTUNGEN[p.gabel_offen[0]]["name"]))
	var pt: Array = Stil.passend(text, f.size.x - 14.0, Stil.KLEIN, Stil.KLEIN - 2)
	Stil.schreibe_mittig(ci, f.get_center() - Vector2(0, 4), str(pt[1]), int(pt[0]), Color.WHITE if ueber else Color("fff2d0"))
	Stil.schreibe_mittig(ci, f.get_center() + Vector2(0, 5), tafel.tr("Jetzt wählen"), Stil.KLEIN, GOLD)
	tafel._knoepfe.append([f, tafel.gabel_aus_koffer])
