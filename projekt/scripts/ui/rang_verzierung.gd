class_name RangVerzierung
## Kriegsverzierung für Platz 1 der Online-Ranglisten (Online.listen, je erster Eintrag): Angriff → gekreuzte goldene
## Klingen über dem Portrait, Verteidigung → cyanes Schildwappen darunter; wer beides hält, zeigt beides. Offline oder
## ohne Liste: nichts. Bilder (PixelLab, Palette): assets/neu/ui/rang1_angriff.png, rang1_verteidigung.png (48×24).

const PFAD := "res://assets/neu/ui/rang1_%s.png"
const ARTEN: Array[String] = ["angriff", "verteidigung"]
static var _bilder := {}


## Welche Plätze 1 hält dieses Profil? ("angriff", "verteidigung")
static func plaetze(profil_id: String) -> Array[String]:
	var aus: Array[String] = []
	if profil_id == "" or profil_id == "pool" or Online.zustand != "online":
		return aus
	for art: String in ARTEN:
		var l: Array = Online.listen.get(art, [])
		if not l.is_empty() and l[0] is Dictionary and str((l[0] as Dictionary).get("profil", "")) == profil_id:
			aus.append(art)
	return aus


static func bild(art: String) -> Texture2D:
	if not _bilder.has(art):
		var p := PFAD % art
		_bilder[art] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _bilder[art]


## Verzierung um ein Portrait (`portrait` = sein Rechteck, meist 32×32). Leichtes Glimmen über `zeit`.
static func male(ci: CanvasItem, portrait: Rect2, profil_id: String, zeit: float) -> void:
	for art: String in plaetze(profil_id):
		var tex := bild(art)
		if tex == null:
			continue
		var gr := Vector2(roundf(portrait.size.x * 1.5), roundf(portrait.size.x * 0.75))
		var y := portrait.position.y - gr.y * 0.55 if art == "angriff" else portrait.end.y - gr.y * 0.45
		var r := Rect2(Vector2(roundf(portrait.get_center().x - gr.x / 2.0), roundf(y)), gr)
		ci.draw_texture_rect(tex, r, false, _glimmen(art, zeit))


## Kleine Fassung hinter einem Namen (Ranglistenzeile, Spielerkarte): nebeneinander ab `links`, mittig auf `mitte_y`.
## Gibt die belegte Breite zurück.
static func male_klein(ci: CanvasItem, links: float, mitte_y: float, profil_id: String, zeit: float, hoehe := 8.0) -> float:
	var x := links
	for art: String in plaetze(profil_id):
		var tex := bild(art)
		if tex == null:
			continue
		ci.draw_texture_rect(tex, Rect2(roundf(x), roundf(mitte_y - hoehe / 2.0), hoehe * 2.0, hoehe), false, _glimmen(art, zeit))
		x += hoehe * 2.0 + 2.0
	return x - links


## Kurzer Hinweis, wenn `maus` auf der Verzierung bzw. dem Portrait liegt ("" = keiner).
static func tipp(bereich: Rect2, maus: Vector2, profil_id: String) -> String:
	if not bereich.has_point(maus):
		return ""
	var teile: Array[String] = []
	for art: String in plaetze(profil_id):
		teile.append(Sprache.t("Platz 1 – Angriff") if art == "angriff" else Sprache.t("Platz 1 – Verteidigung"))
	return " · ".join(teile)


static func _glimmen(art: String, zeit: float) -> Color:
	var s := 1.0 + 0.18 * (0.5 + 0.5 * sin(zeit * 2.4 + (0.0 if art == "angriff" else PI)))
	return Color(s, s, s, 1.0)
