class_name BrakkAnzeige
extends RefCounted
## Anzeige der Ego-Sicht (18./19.11.; 27.11. Knoten-Umbau 7d – vorher in ego_modus.gd): Waffen, Fadenkreuz,
## Minikarte, Fähigkeiten-Leiste, Werte-Fenster (2.12.: statt Einsatz-Tafel und Einflug brakk_landung.gd). Regeln und Aussehen unverändert; Zahlen und
## Mündung/Mündungsblitz (nutzen Kits und Bosse) bleiben in ego_modus.gd. Teil der Ego-Sicht wie EgoKit (`ego.anzeige`,
## angelegt in EgoModus._init).

const Stil := preload("res://scripts/ui/ui_stil.gd")

var ego: EgoModus
var holo: BrakkHolo   # Holo-HUD, nur Brakk am PC (scripts/brakk_holo.gd)


func _init(e: EgoModus) -> void:
	ego = e
	holo = BrakkHolo.new(e)


var _muendung_rechts := Vector2(-1, -1)   # Mündung der rechten Pistole, falls anders (-1 = wie links)
var _waffen_teiler := 150.0         # Bildhöhe / Teiler = Bildschirmpunkte je Waffen-Bildpunkt
var _neigung := EgoModus.NEIGUNG

func _baue_oberflaeche() -> void:
	if ResourceLoader.exists(EgoModus.PISTOLE_BILD):
		ego._tex_pistole = load(EgoModus.PISTOLE_BILD)
		ego._tex_pistole_links = ego._tex_pistole   # links das Original in Technoclan-Farben
		ego._muendung = Vector2(11, 11)   # leuchtender Emitter oben links
		if ResourceLoader.exists(EgoModus.PISTOLE_RECHTS_BILD):
			ego._tex_pistole = load(EgoModus.PISTOLE_RECHTS_BILD)
			_muendung_rechts = Vector2(44, 43)   # Augen-Linse der Handkanone
		_waffen_teiler = 200.0        # das Bild ist größer (64×96) als der Platzhalter
		_neigung = 0.0                # schon schräg zur Bildmitte gezeichnet
	else:
		ego._tex_pistole = ImageTexture.create_from_image(ego._male_pistole())
		ego._tex_pistole_links = ego._tex_pistole   # links das Original in Technoclan-Farben
	if ResourceLoader.exists(EgoModus.RINGHAND_BILD):
		ego._tex_ring = load(EgoModus.RINGHAND_BILD)
		ego._ring_licht = Vector2(22, 5)  # Holoscheibe über den Knöcheln
	else:
		ego._tex_ring = ImageTexture.create_from_image(ego._male_ringhand())
	ego._ebene = CanvasLayer.new()
	ego._ebene.layer = 2
	ego.add_child(ego._ebene)
	ego._bild = Control.new()
	ego._bild.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ego._bild.set_anchors_preset(Control.PRESET_FULL_RECT)
	ego._bild.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ego._bild.draw.connect(_male_bild)
	ego._ebene.add_child(ego._bild)
	for malen: Callable in [_male_leisten, _male_darueber, _male_faehigkeiten]:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.draw.connect(_male_lage.bind(c, malen))
		ego._ebene.add_child(c)
		_lagen.append(c)
	ego._karte_klein = Control.new()
	ego._karte_klein.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ego._karte_klein.set_anchors_preset(Control.PRESET_FULL_RECT)
	ego._karte_klein.draw.connect(_male_minikarte)
	ego._ebene.add_child(ego._karte_klein)


## Im Holo-HUD „Konsole“ (Brakk am PC) liegen Waffen und Fadenkreuz wie bisher auf `ego._bild` und kommen jedes
## Bild; die Leisten und Felder haben eigene Flächen darüber und zeichnen sich mit 30 Bildern/s (sie kosteten je Bild mehr als die
## Waffen). Reihenfolge wie vorher: Leisten – Klinge, Warnungen, Zeitlupe (jedes Bild) – Fähigkeiten und Ringe. In allen anderen
## Fällen (an den Händen, Handy, andere Anführer) zeichnet `_male_bild` alles selbst.
const LEISTEN_MS := 33
var _lagen: Array[Control] = []
var _leisten_ms := 0
var _lagen_stand := ""


func _geteilt() -> bool:
	return holo.aktiv() and not holo.haende() and ego.kit == null and ego.touch == null and ego._sieg_t < 0.0 and not ego._hud_aus()


func _lagen_pflegen() -> void:
	var ms := Time.get_ticks_msec()
	var stand := "%s%s%s" % [_geteilt(), ego._hud_aus(), ego._frei()]
	if stand != _lagen_stand or ms >= _leisten_ms:
		_lagen_stand = stand
		_leisten_ms = ms + LEISTEN_MS
		_lagen[0].queue_redraw()
		_lagen[2].queue_redraw()
	_lagen[1].queue_redraw()


func _male_lage(c: Control, malen: Callable) -> void:
	if not _geteilt():
		return
	var vorher := ego._bild
	ego._bild = c   # alle Teile zeichnen auf ego._bild
	malen.call()
	ego._bild = vorher


func _male_bild() -> void:
	_lagen_pflegen()
	if ego._sieg_t >= 0.0:
		ego._sieg_bild(ego._bild.get_viewport_rect().size)
		return
	if ego._hud_aus():
		return   # Übersicht, Pause, Menüs – nur die Tafel, keine Waffen und Leisten davor
	var g := ego._bild.get_viewport_rect().size
	var px := maxf(2.0, floorf(g.y / 150.0))          # Bildpunkt für Fadenkreuz und Anzeigen
	var wpx := maxf(2.0, floorf(g.y / _waffen_teiler))   # ein Bildpunkt der Waffe in Bildschirmpunkten
	var ts := Vector2(ego._tex_pistole.get_size()) * wpx
	var wipp := Vector2(cos(ego._gang * 0.5) * 3.0, absf(sin(ego._gang * 0.5)) * 4.0) if ego._geht else Vector2.ZERO
	if ego.spiel.order24 != null and ego.spiel.order24.geschuetze.bild.male(ego, g, wpx):
		pass   # Befehl 24: Brakk sitzt im Myriaden-Geschütz
	elif ego.schulter_an():
		pass   # Schulterperspektive: der Held steht selbst im Bild, keine Ego-Waffen, kein Handschuh, keine Ringhand
	elif ego.kit != null:
		ego.kit.male_waffen(g, wpx)   # Waffen des Anführers statt Brakks Pistolen
	else:
		# neue Pistolen (nur Brakk am PC) – Bewegung je Hand aus ego.waffen (Rollen, Luft, Tumble, Laden)
		var neu := ego.touch == null and ego.waffen.da()
		var bew_r: Array = ego.waffen.bewegung(1) if neu else [Vector2.ZERO, 0.0]
		var bew_l: Array = ego.waffen.bewegung(0) if neu else [Vector2.ZERO, 0.0]
		var bv_l: Vector2 = bew_l[0]
		# rechte Pistole
		var r_rueck := float(ego._rueckstoss[1])
		var r_pos := Vector2(g.x * 0.80 - ts.x * 0.5, g.y - ts.y + 12.0 * wpx) + wipp + Vector2(r_rueck * 2.0, r_rueck * 6.0) * wpx + (ego._sway + Vector2(0, 7.0 * ego._delle)) * wpx   # Sway und Landungsdelle
		r_pos += (bew_r[0] as Vector2) * wpx
		r_pos.y += ts.y * 1.1 * ego.ringwerk._klinge_auf   # Ringklinge – die rechte Pistole steckt weg
		_waffe(ego._tex_pistole, r_pos, ts, -_neigung + float(bew_r[1]), float(ego._blitz[1]) > 0.0, wpx, false, ego._glut(), float(ego._gesperrt[1]) > 0.0, 1 if neu else -1)
		# linke Hand: Pistole (gespiegelt) oder Ring – beim Wechsel taucht die eine ab und die andere auf
		var l_rueck := float(ego._rueckstoss[0])
		var ab := clampf(ego._ring * 2.0, 0.0, 1.0)              # Pistole sinkt
		var auf := clampf(ego._ring * 2.0 - 1.0, 0.0, 1.0)       # Ring kommt
		var l_basis := Vector2(g.x * 0.20 - ts.x * 0.5, g.y - ts.y + 12.0 * wpx) + Vector2(-wipp.x, wipp.y) + (ego._sway * 0.8 + Vector2(0, 7.0 * ego._delle)) * wpx + Vector2(-bv_l.x, bv_l.y) * wpx
		# Lage beider Hände für das HUD „an den Händen“ (links ohne das Absinken beim Ringwechsel)
		holo.haende_merken(r_pos, l_basis + Vector2(-l_rueck * 2.0, l_rueck * 6.0) * wpx, ts, wpx, _neigung, float(bew_r[1]), -float(bew_l[1]))
		if ab < 1.0:
			var lp := l_basis + Vector2(-l_rueck * 2.0, l_rueck * 6.0) * wpx + Vector2(0, ab * ts.y)
			_waffe(ego._tex_pistole_links, lp, ts, _neigung - float(bew_l[1]), float(ego._blitz[0]) > 0.0, wpx, true, ego._glut(), float(ego._gesperrt[0]) > 0.0, 0 if neu else -1)
		if auf > 0.0 and ego.touch == null and ego.hand.da():
			# Handschuh nach dem neuen Brakk-Design, Zustand je Fähigkeit, Ringe auf den Fingern
			var hs := BrakkHandbild.ZELLE * wpx
			var hp := Vector2(g.x * 0.22 - hs.x * 0.5, g.y - hs.y + 6.0 * wpx) + Vector2(-wipp.x, wipp.y) + (ego._sway * 0.8 + Vector2(0, 7.0 * ego._delle)) * wpx + Vector2(0, (1.0 - auf) * hs.y)
			if ego.brakk.fortschritt != null and ego.brakk.fortschritt.wechsel_rest > 0.0:
				var w := ego.brakk.fortschritt.wechsel_rest / BrakkFortschritt.WECHSEL_SEK   # Rütteln wie bisher
				var tt := Time.get_ticks_msec() / 1000.0
				hp += Vector2(sin(tt * 47.0) * 3.0, cos(tt * 39.0) * 2.0 - 4.0 * w) * wpx * w
			ego.hand.zeichnen(hp, wpx, auf)
			ego._finger_wirbel(hp, wpx, auf)
		elif auf > 0.0:
			var rs := Vector2(ego._tex_ring.get_size()) * wpx
			var rp := Vector2(g.x * 0.22 - rs.x * 0.5, g.y - rs.y + 4.0 * wpx) + Vector2(-wipp.x, wipp.y) + Vector2(0, (1.0 - auf) * rs.y)
			if ego.saeule._saeule_ziel != Vector2.INF or ego.saeule._saeule_zielt:
				var tw := Time.get_ticks_msec() / 1000.0 * 9.0
				rp += Vector2(cos(tw), sin(tw)) * 2.0 * wpx   # die Hand kreist mit
			if ego.brakk.fortschritt != null and ego.brakk.fortschritt.wechsel_rest > 0.0:
				# Ringwechsel – die Hand rüttelt kurz (abklingend), solange schießt nur rechts
				var w := ego.brakk.fortschritt.wechsel_rest / BrakkFortschritt.WECHSEL_SEK
				var tt := Time.get_ticks_msec() / 1000.0
				rp += Vector2(sin(tt * 47.0) * 3.0, cos(tt * 39.0) * 2.0 - 4.0 * w) * wpx * w
			ego._bild.draw_texture_rect(ego._tex_ring, Rect2(rp.round(), rs), false)
			# Ring leuchtet (pulsiert)
			var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 120.0)
			var mitte := rp + ego._ring_licht * wpx
			ego._bild.draw_circle(mitte, 5.0 * wpx, Color(EgoModus.LICHT, 0.18 * puls * auf))
			ego._bild.draw_circle(mitte, 2.5 * wpx, Color(EgoModus.LICHT, 0.35 * puls * auf))
			ego.ringwerk._ringe_auf_hand(rp, wpx, auf)
			ego._finger_wirbel(rp, wpx, auf)   # Lichtsäule
	if ego._frei():   # bei offenem Menü kein Fadenkreuz und kein Hinweis darüber
		_fadenkreuz(g, px)
	if _geteilt():
		return
	_male_leisten()
	_male_darueber()
	if ego.touch != null:
		ego.touch.male(ego._bild)   # Handy – Stick und Knöpfe statt Leisten
		return
	_male_faehigkeiten()


## Leisten und Felder unter der Klinge.
func _male_leisten() -> void:
	var g := SichererRand.sicher().size / SichererRand.faktor()   # sichtbare Fläche ohne Notch (am PC = Bild)
	_rand_an()   # Leisten in die sichere Fläche (iPhone: Notch, Home-Balken) – Fadenkreuz und Waffen nicht
	# Die [Tab]-Liste ist im Brakk-Mode klein und darf offen bleiben – am PC rückt die Bauliste darunter,
	# am Handy (wenig Platz) bleibt sie solange weg.
	var liste_offen: bool = ego.spiel._hud != null and ego.spiel._hud.schadensliste != null and ego.spiel._hud.schadensliste.visible
	if ego.touch == null or (ego.touch.bau_offen and not liste_offen):
		_bauliste(g, liste_offen)
	# Zustandszeile unten in der Mitte
	if ego._klettern >= 0.0:
		Stil.schreibe_mittig(ego._bild, Vector2(g.x / 2.0, g.y * 0.62), Sprache.t("Lichttreppe"), 18, EgoModus.LICHT)
	if holo.aktiv() and holo.haende() and not ego.schulter_an():   # Schulter: Werte nur im HUD, nicht am Körper
		# Layout C „an den Händen“ – Leben/EXP/Stufe an der linken Hand, Schaden/s am rechten Handgelenk
		holo.haende_zeichnen(g)
		holo.lage(g)
		if _schadensfeld_an():
			holo.schadensfeld(g, g.y - 10.0 - (172.0 if ego.spiel.order24 != null else 120.0))   # B24: über Sprengladungen und Deckung
	elif holo.aktiv():
		# Layout A „Konsole“ – Leben/EXP/Stufe unten Mitte, Schaden/s und Schadensfeld unten links
		holo.konsole(g)
		holo.ladungen_feld(g)   # Befehl 24 – [C]-Feld
		holo.lage(g)
		var d := holo.dps(g)
		if _schadensfeld_an():
			holo.schadensfeld(g, d.position.y - 10.0 - (86.0 if ego.spiel.order24 != null else 0.0))   # B24: über Sprengladungen und Deckung
	elif ego.touch != null:
		ego.touch.male_leben(g)   # Handy: schmale Lebensleiste oben, keine Schadenszeile
	else:
		ego._brakk_leiste(g)   # Leben, Stufe, Erfahrung
		_werte_fenster(g)
	ego._countdown_anzeige(g)   # nächste Welle
	_rand_aus()


## Was jedes Bild neu kommt und über den Leisten liegt.
func _male_darueber() -> void:
	var g := ego._bild.get_viewport_rect().size
	var wpx := maxf(2.0, floorf(g.y / _waffen_teiler))
	if not ego.schulter_an():
		ego.ringwerk._klinge_bild(g, wpx)   # Ringklinge über den Leisten (nur während der Zeitlupe mit Durchschlagring)
	ego._respawn_bild(g)   # Countdown, solange Brakk liegt
	ego.saeule._zeitlupe_bild(g)
	if ego.kit != null:
		ego.kit.male_oben(g)
	if ego.brakk.fortschritt != null:
		ego._wurf_warnung()   # Steine auf Brakk
		ego._gefahr_bild(g)
	ego._einbruch_bild(g)


## Fähigkeiten und Ringe, ganz oben.
func _male_faehigkeiten() -> void:
	var g := SichererRand.sicher().size / SichererRand.faktor()   # sichtbare Fläche ohne Notch (am PC = Bild)
	_rand_an()
	if holo.aktiv() and holo.haende():
		holo.glyphen(_leiste_eintraege(), ego.spiel.order24 != null and ego.spiel.order24.flucht_sperre())   # über der linken Hand
	else:
		_faehigkeiten(g)   # Symbole mit Abklingzeit (20.11., Nachtrag: für jeden Anführer dieselbe Leiste)
	if ego.kit != null:
		ego.kit.male_leisten(g)   # Ringe und Zustand des Anführers
	else:
		ego.ringwerk._ringleiste(g)   # getragene Ringe
	_rand_aus()


## Zeichnen in der sicheren Fläche an/aus (am PC Identität). Texte über Stil.ebene mit.
func _rand_an() -> void:
	var t := Transform2D(0.0, Vector2.ONE * SichererRand.faktor(), 0.0, SichererRand.sicher().position.floor())
	Stil.ebene = t
	ego._bild.draw_set_transform_matrix(t)


func _rand_aus() -> void:
	Stil.ebene = Transform2D.IDENTITY
	ego._bild.draw_set_transform_matrix(Transform2D.IDENTITY)


## Eine Pistole zeichnen: um ihre untere Mitte geneigt, links gespiegelt; Mündungsblitz an der Spitze.
## `seite` 0/1 = neues Pistolenbild aus ego.waffen (Bild je Zustand, Anker aus der Tabelle,
## Hochreißen beim Schuss, Mündungslicht auf der Hand, Glut in Ringfarbe); -1 = altes Bild wie bisher.
func _waffe(tex: Texture2D, pos: Vector2, ts: Vector2, winkel: float, blitz: bool, px: float, spiegeln: bool, glut: float = 0.0, heiss: bool = false, seite: int = -1) -> void:
	var mund := ego._muendung if spiegeln or _muendung_rechts.x < 0.0 else _muendung_rechts   # die rechte Handkanone hat ihre Linse woanders
	var wb := ego.waffen
	if seite >= 0:
		mund = wb.anker(seite == 1, "muendung")
		winkel += 0.13 * wb.rueck(seite) * (1.0 if seite == 1 else -1.0)   # Lauf reißt hoch
	var dreh := pos.round() + Vector2(ts.x / 2.0, ts.y)
	ego._bild.draw_set_transform(dreh, winkel, Vector2(-1.0 if spiegeln else 1.0, 1.0))
	if seite >= 0:
		var quelle := Rect2(Vector2(wb.bild(seite, glut, heiss) * BrakkWaffenbild.ZELLE.x, 0), BrakkWaffenbild.ZELLE)
		var ziel := Rect2(Vector2(-ts.x / 2.0, -ts.y), ts)
		wb.arm_zeichnen("rechts" if seite == 1 else "links", ziel.position, px)   # Unterarm bis aus dem Bild
		if glut > 0.0:
			wb.ladelicht(ziel.position + (wb.anker(seite == 1, "spitze") as Vector2) * px, px, glut, ego._licht_farbe())   # hinter der Laufspitze
		ego._bild.draw_texture_rect_region(wb.textur(seite == 1), ziel, quelle)
		if holo.aktiv():
			wb.hitze_zeichnen(seite == 1, ziel, quelle, px, float(ego._hitze[seite]), heiss)
		var r := wb.rueck(seite)
		if r > 0.3:
			# Mündungslicht färbt kurz Waffe und Hand
			ego._bild.draw_texture_rect_region(wb.textur(seite == 1), ziel, quelle, Color(EgoModus.LASER_LINKS if spiegeln else EgoModus.SCHUSS, 0.45 * (r - 0.3) / 0.7))
		var xf := Transform2D(winkel, Vector2(-1.0 if spiegeln else 1.0, 1.0), 0.0, dreh)
		wb.muendung_bild[seite] = xf * (Vector2(-ts.x / 2.0, -ts.y) + mund * px)
		# G4b/G7: Mündungsblitz aus dem Sheet (radialer Stern in Waffenfarbe, ungedreht)
		var seit := wb.seit_schuss(seite)
		if seit < BrakkFx.sheet_dauer("muendung"):
			var farbe := (EgoModus.LASER_LINKS if spiegeln else EgoModus.SCHUSS).lightened(0.3)
			if BrakkFx.sheet_zeichnen(ego._bild, "muendung", BrakkFx.sheet_bild("muendung", seit), wb.muendung_bild[seite], 0.0, px * 0.9, farbe):
				blitz = false
				ego._bild.draw_set_transform(dreh, winkel, Vector2(-1.0 if spiegeln else 1.0, 1.0))
	else:
		ego._bild.draw_texture_rect(tex, Rect2(Vector2(-ts.x / 2.0, -ts.y), ts), false)
	if blitz:
		# an der echten Laufmündung des Bilds (Platzhalter: oben Mitte)
		var m := mund if mund.x >= 0.0 else Vector2(ts.x / 2.0 / px - 1.0, 1.0)
		ego._muendungsblitz(Vector2(-ts.x / 2.0, -ts.y) + m * px, px, EgoModus.LASER_LINKS if spiegeln else EgoModus.SCHUSS)
	if heiss and seite < 0:   # neue Pistolen glühen selbst (hitze_zeichnen)
		# überhitzt – Mündung glüht rot, Dampf steigt auf
		var mh := mund if mund.x >= 0.0 else Vector2(ts.x / 2.0 / px - 1.0, 1.0)
		var ph := Vector2(-ts.x / 2.0, -ts.y) + mh * px
		var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 70.0)
		ego._bild.draw_circle(ph, 7.0 * px, Color(1.0, 0.2, 0.1, 0.3 * puls))
		ego._bild.draw_circle(ph, 3.0 * px, Color(1.0, 0.45, 0.2, 0.8))
		var t := Time.get_ticks_msec() / 1000.0
		for k in 4:
			var a := fmod(t * 1.3 + k * 0.25, 1.0)
			ego._bild.draw_rect(Rect2(ph + Vector2(sin(t * 3.0 + k) * 3.0, -a * 18.0) * px, Vector2(2, 2) * px), Color(0.85, 0.85, 0.9, 0.5 * (1.0 - a)))
	if glut > 0.0 and seite < 0:   # neue Pistolen: BrakkWaffenbild.ladelicht
		# Ladestrahl lädt – die Mündung glüht an, voll geladen flackert sie weiß
		var mg := mund if mund.x >= 0.0 else Vector2(ts.x / 2.0 / px - 1.0, 1.0)
		var p := Vector2(-ts.x / 2.0, -ts.y) + mg * px
		var voll := glut >= 1.0
		var gf := EgoModus.SCHUSS
		ego._bild.draw_circle(p, (3.0 + 6.0 * glut) * px, Color(gf, 0.25 * glut))
		ego._bild.draw_circle(p, (1.5 + 3.0 * glut) * px, Color.WHITE if voll and Time.get_ticks_msec() % 160 < 80 else Color(gf, 0.8))
		# Lichtfunken strömen zur Mündung, je voller, desto dichter
		var tt := Time.get_ticks_msec() / 1000.0
		for k in 6:
			var a := fmod(tt * 2.2 + k / 6.0, 1.0)
			var w := k * TAU / 6.0 + tt * 1.5
			var q := p + Vector2(cos(w), sin(w)) * (1.0 - a) * 16.0 * px * (0.4 + 0.6 * glut)
			ego._bild.draw_rect(Rect2(q - Vector2(px, px) * 0.5, Vector2(px, px)), Color(gf.lightened(0.4), 0.9 * a))
	ego._bild.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Steht links die Bauliste? (Befehl 24 nie, im Kampf nur mit Werkzeug in der Hand)
func _bauliste_an() -> bool:
	if ego.spiel.order24 != null:
		return false   # Befehl 24 – Brakk baut nicht
	return not (ego.spiel.phase != 0 and ego.spiel.werkzeug == Karte.FREI)   # im Kampf freie Sicht


## Schadensfeld im Holo-HUD – im Kampf und in Befehl 24 von selbst, sonst mit [Tab] (oder dem
## Knopf oben rechts), auch in der Bauphase; die [Tab]-Liste zeichnet im Holo-HUD nicht.
func _schadensfeld_an() -> bool:
	return not _bauliste_an() or _tab_an()


func _tab_an() -> bool:
	return ego.spiel._hud != null and ego.spiel._hud.schadensliste != null and bool(ego.spiel._hud.schadensliste.per_knopf)


## Schmale Bauliste am linken Rand (statt der Leiste unten): Taste, Name, Preis; das gewählte Werkzeug leuchtet.
func _bauliste(g: Vector2, unter_liste: bool = false) -> void:
	if not _bauliste_an():
		return
	var zeile := 34.0
	var breite := 210.0
	var eintraege: Array = []
	for k: Array in ego.spiel._hud.KACHELN:
		if int(k[0]) != Karte.KOMMANDANT:
			eintraege.append(k)
	var oben := (g.y - zeile * eintraege.size()) / 2.0
	if unter_liste:
		oben = maxf(oben, 282.0)   # unter der [Tab]-Liste (links oben)
	if holo.aktiv() and _tab_an():
		oben = minf(oben, 170.0)   # über dem Schadensfeld unten links
	var x := 14.0
	var hinter := Rect2(x - 6.0, oben - 8.0, breite + 12.0, zeile * eintraege.size() + 16.0)
	var neu := holo.aktiv()
	if neu:
		holo.tafel(hinter, "rechts")
	else:
		ego._bild.draw_rect(hinter, Color(0.04, 0.05, 0.08, 0.55))
	var bau: bool = ego.spiel.phase == 0 or ego.spiel.endkampf
	for i in eintraege.size():
		var k: Array = eintraege[i]
		var typ := int(k[0])
		var preis: int = ego.spiel.kosten(typ)
		var geht: bool = (bau or ego.spiel.darf_in_welle(typ)) and (typ == Karte.FABRIK or ego.spiel.alles_frei()) and ego.spiel.herausforderung_sperrt(typ) == ""
		var r := Rect2(x, oben + i * zeile, breite, zeile - 4.0)
		var gewaehlt: bool = ego.spiel.werkzeug == typ
		if gewaehlt and neu:
			holo.feld(r, true)
		elif gewaehlt:
			ego._bild.draw_rect(r, Color(EgoModus.LICHT, 0.18))
			ego._bild.draw_rect(r, EgoModus.LICHT, false, 2.0)
		var farbe := Color.WHITE if gewaehlt else (Stil.TEXT if geht else Stil.TEXT_BLASS)
		var m := r.get_center().y
		Stil.schreibe(ego._bild, Vector2(r.position.x + 8.0, m), str(k[2]), 18, EgoModus.LICHT if geht else Stil.TEXT_BLASS)
		Stil.schreibe(ego._bild, Vector2(r.position.x + 32.0, m), Sprache.t(str(k[3])), 18, farbe)
		var p := "" if typ == Karte.TURM else str(preis)
		if typ == Karte.TURM and ego.spiel.brakk_turmwahl_an():
			p = _turm_kurz(ego.spiel.brakk_turm_wahl)   # gewählte Turmart statt „die Form entscheidet“
		if typ == Karte.WALL and ego.spiel.freie_waelle > 0:
			p = "×%d" % ego.spiel.freie_waelle
		if typ == Karte.STELLUNG and ego.spiel.freie_stellungen > 0:
			p = "×%d" % ego.spiel.freie_stellungen   # gratis Stellung
		var pf := Stil.GOLD if ego.spiel.budget >= preis else Stil.WARN
		Stil.schreibe(ego._bild, Vector2(r.end.x - 8.0 - Stil.breite(p, 18), m), p, 18, pf if geht else Stil.TEXT_BLASS)
	Stil.schreibe(ego._bild, Vector2(x, hinter.end.y + 14.0), Sprache.t("Rechtsklick: weglegen") if ego.touch == null else Sprache.t("nochmal tippen: weglegen"), 16, Stil.TEXT_BLASS)
	if ego.spiel.werkzeug == Karte.TURM and ego.spiel.brakk_turmwahl_an():
		var i_turm := 0
		for i in eintraege.size():
			if int((eintraege[i] as Array)[0]) == Karte.TURM:
				i_turm = i
		_turm_wahl_liste(Vector2(x + breite + 18.0, oben + i_turm * zeile - 8.0), neu)


## Brakk-Modus – Turmwahl neben der Bauliste: alle Turmarten mit ihrer Form, die gewählte hell;
## das Mausrad wechselt (EgoModus), gebaut wird nur sie.
static func _turm_kurz(art: String) -> String:
	return Sprache.t(str({"geschuetz": "Geschütz", "funk": "Funk", "frost": "Frost", "lanze": "Lanze", "heil": "Heil", "generator": "Generator",
		"pliplop": "PliPlop", "truppen": "Truppen"}.get(art, art)), "turm")


static func _turm_form(art: String) -> String:
	if art == "generator":
		return Sprache.t("in einer Zitadelle")
	if art == "pliplop":
		return Sprache.t("freies Feld, allein")
	if art == "truppen":
		return Sprache.t("Wall mit 2 Nachbarn")
	return Sprache.t(str(Werte.TURMARTEN[art]["form"])) if Werte.TURMARTEN.has(art) else ""


func _turm_wahl_liste(lo: Vector2, neu: bool) -> void:
	var liste: Array = ego.spiel.brakk_turm_liste()
	var zeile := 30.0
	var breite := 250.0
	var hinter := Rect2(lo - Vector2(6.0, 6.0), Vector2(breite + 12.0, zeile * liste.size() + 40.0))
	if neu:
		holo.tafel(hinter, "rechts")
	else:
		ego._bild.draw_rect(hinter, Color(0.04, 0.05, 0.08, 0.6))
	for i in liste.size():
		var art := str(liste[i])
		var r := Rect2(lo + Vector2(0.0, i * zeile), Vector2(breite, zeile - 3.0))
		var an: bool = art == ego.spiel.brakk_turm_wahl
		var farbe := Color(str(Werte.TURMARTEN[art]["farbe"])) if Werte.TURMARTEN.has(art) else Color("b48cff")
		if an and neu:
			holo.feld(r, true)
		elif an:
			ego._bild.draw_rect(r, Color(EgoModus.LICHT, 0.18))
			ego._bild.draw_rect(r, EgoModus.LICHT, false, 2.0)
		var m := r.get_center().y
		ego._bild.draw_rect(Rect2(r.position + Vector2(6.0, zeile * 0.5 - 7.0), Vector2(10.0, 10.0)), farbe if an else Color(farbe, 0.5))
		Stil.schreibe(ego._bild, Vector2(r.position.x + 24.0, m), _turm_kurz(art), 17, Color.WHITE if an else Stil.TEXT)
		var f := _turm_form(art)
		Stil.schreibe(ego._bild, Vector2(r.end.x - 6.0 - Stil.breite(f, 14), m), f, 14, Stil.TEXT if an else Stil.TEXT_BLASS)
	Stil.schreibe(ego._bild, Vector2(lo.x, lo.y + zeile * liste.size() + 14.0), Sprache.t("Mausrad: Turm wählen · [4] weglegen"), 15, Stil.TEXT_BLASS)


func _fadenkreuz(g: Vector2, px: float) -> void:
	var m := (g / 2.0).round()
	var geschuetz: int = ego.spiel.order24.geschuetze.bild.fadenkreuz(ego, g, m, px) if ego.spiel.order24 != null else 0
	if geschuetz == 2:
		return
	# Ladering um das Fadenkreuz – füllt sich beim Aufladen, voll geladen blitzt er auf und pulsiert weiß
	var ladung := ego._glut()
	if ladung > 0.0:
		var rr := 13.0 * px
		var seit := Time.get_ticks_msec() - ego._lade_voll_ms
		var voll := ladung >= 1.0
		ego._bild.draw_arc(m, rr, 0.0, TAU, 48, Color(1, 1, 1, 0.14), px)
		ego._bild.draw_arc(m, rr, -PI / 2.0, -PI / 2.0 + TAU * ladung, 48, Color.WHITE if voll and Time.get_ticks_msec() % 240 < 120 else EgoModus.SCHUSS, 1.5 * px)
		if voll and seit < 300:
			ego._bild.draw_arc(m, rr + seit / 300.0 * 12.0 * px, 0.0, TAU, 48, Color(1, 1, 1, 1.0 - seit / 300.0), px)
		if voll:
			Stil.schreibe_mittig(ego._bild, m - Vector2(0, rr + 6.0 * px), Sprache.t("loslassen"), 16, Color.WHITE)
	if ego.ringwerk._feld_zielt and ego.brakk.fortschritt != null and not ego.brakk.fortschritt.ringe.is_empty():
		var fr := ego.brakk.fortschritt.ringe[clampi(ego.brakk.fortschritt.gewaehlt, 0, ego.brakk.fortschritt.ringe.size() - 1)]
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 26.0 * px), (Sprache.t("%s-Feld: %d/4 Fabriken · „Setzen“ tippen · „Abbruch“") if ego.touch != null else Sprache.t("%s-Feld: %d/4 Fabriken · [C] / Linksklick setzen · Rechtsklick / Esc abbrechen")) % [Sprache.t(str(BrakkFortschritt.RINGE[fr]["name"])), ego.ringwerk._feld_fabriken(ego.ringwerk._feld_ecke).size()], 18, ego._ring_farbe(fr))
	if ego.saeule._saeule_zielt:
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 26.0 * px), Sprache.t("Linksklick: Lichtsäule setzen · [X] / Rechtsklick: abbrechen"), 18, ego.saeule._saeule_farbe)
	if ego.spiel.werkzeug != Karte.FREI:
		var ziel := ego.ziel_welt()
		var nah := ziel.x > -9000.0 and ego._in_reichweite(ego.karte.zelle_bei(ziel))
		var f := EgoModus.LICHT if nah else Color("ff5a6e")
		var s := 6.0 * px
		ego._bild.draw_rect(Rect2(m - Vector2(s, s), Vector2(s * 2.0, s * 2.0)), f, false, px * 0.5)
		if not nah:
			Stil.schreibe_mittig(ego._bild, m + Vector2(0, s + 10.0 * px), Sprache.t("zu weit"), 18, f)
		elif ego.spiel.werkzeug == Karte.TURM and ego.spiel.brakk_turmwahl_an():
			# welche Turmart gebaut wird und ob die Wallform dafür passt
			var z := ego.karte.zelle_bei(ziel)
			var grund: String = ego.spiel.bau_hindernis(z, Karte.TURM)
			var name := Sprache.t(str(ego.spiel.brakk_turm_name(ego.spiel.brakk_turm_wahl)))
			Stil.schreibe_mittig(ego._bild, m + Vector2(0, s + 10.0 * px), Sprache.t("%s – Klick baut") % name if grund == "" else name, 18, EgoModus.LICHT if grund == "" else Stil.TEXT)
			if grund != "":
				Stil.schreibe_mittig(ego._bild, m + Vector2(0, s + 10.0 * px + 20.0), grund, 15, Stil.WARN)
		return
	if ego.kit == null and not holo.aktiv():
		ego._hitze_anzeige(m, px)   # andere Anführer zeigen ihre eigene Hitze; 2.12. (Block Q): Holo-HUD – die Waffe selbst zeigt sie
	var treppe_an := ego.hat_aktion("treppe")   # nur wer die Lichttreppe hat
	var gb := ego.gebaeude_im_blick()   # Hinweis zum Ausbauen
	if geschuetz == 1:
		pass   # Hinweis steht schon
	elif gb != Karte.KEINE:
		var gb_text := Sprache.t("[F] %s ausbauen") % ego._gebaeude_name(gb)
		if ego.spiel.brakk_modus and ego.spiel.order24 == null:
			gb_text = Sprache.t("[F] %s · [Entf] halten: abbauen · [Z] zurück") % ego._gebaeude_name(gb)
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 12.0 * px), ego._t(gb_text), 18, EgoModus.LICHT)
		if holo.aktiv():
			holo.fabrik_info(m + Vector2(0, 12.0 * px + 18.0), gb)   # Truppe und Takt der Fabrik
		if ego._abbau_t > 0.0:
			ego._bild.draw_arc(m, 11.0 * px, -PI / 2.0, -PI / 2.0 + TAU * clampf(ego._abbau_t / EgoModus.ABBAU_HALTEN, 0.0, 1.0), 32, Stil.WARN, 2.0 * px)   # Fortschrittsring
	elif treppe_an and not ego.brakk.oben and ego._klettern < 0.0 and ego.brakk.e_rest <= 0.0 and not ego.lichtwerk._treppe_ziel().is_empty():
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 12.0 * px), ego._t(Sprache.t("[E] Lichttreppe")), 18, EgoModus.LICHT)
	elif treppe_an and ego.brakk.oben and ego._klettern < 0.0 and ego.lichtwerk._bruecke == null and not ego.lichtwerk._bruecke_ziel().is_empty():
		var bt := Sprache.t("[E] Lichtbrücke") if ego.lichtwerk._bruecke_cd <= 0.0 else Sprache.t("Lichtbrücke in %.0f s") % ceilf(ego.lichtwerk._bruecke_cd)
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 12.0 * px), ego._t(bt), 18, EgoModus.LICHT if ego.lichtwerk._bruecke_cd <= 0.0 else Stil.TEXT_BLASS)
	elif treppe_an and ego.brakk.oben and ego._klettern < 0.0 and ego.lichtwerk._bruecke == null and ego.brakk.e_rest <= 0.0:
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 12.0 * px), ego._t(Sprache.t("[E] Lichttreppe hinunter")), 18, EgoModus.LICHT)   # statt der Vorschau-Bahn nur der Hinweis
	elif ego.kit != null and ego.kit.hinweis() != "":
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 12.0 * px), ego.kit.hinweis(), 18, EgoModus.LICHT)
	elif ego.ringwerk._am_terminal():
		Stil.schreibe_mittig(ego._bild, m + Vector2(0, 12.0 * px), ego._t(Sprache.t("[F] Lichtterminal – Hilfe und Ringe") if ego.spiel.tutorial is BrakkTutorial else Sprache.t("[F] Lichtterminal – Ringe kaufen")), 18, EgoModus.LICHT)
	var l := 3.0 * px
	var lucke := (2.0 + ego.gefuehl.kreuz_luecke()) * px   # öffnet sich beim Laufen, Springen, nach dem Schuss
	var d := px * 0.6
	var farbe := Color(EgoModus.LICHT, 0.9)
	ego._bild.draw_rect(Rect2(m.x - lucke - l, m.y - d / 2.0, l, d), farbe)
	ego._bild.draw_rect(Rect2(m.x + lucke, m.y - d / 2.0, l, d), farbe)
	ego._bild.draw_rect(Rect2(m.x - d / 2.0, m.y - lucke - l, d, l), farbe)
	ego._bild.draw_rect(Rect2(m.x - d / 2.0, m.y + lucke, d, l), farbe)
	if holo.aktiv():
		holo.sabotage_ring(m, px)   # Befehl 24 – [F] halten
	# Trefferkreuz – weiß bei Treffer, rot und größer beim Kill
	if ego._kreuz > 0.0:
		var kf := Color("ff4a5a") if ego._kreuz_kill else Color.WHITE
		kf.a = clampf(ego._kreuz / 0.12, 0.0, 1.0)
		var a := (4.0 if ego._kreuz_kill else 3.0) * px
		var b := a + (4.0 if ego._kreuz_kill else 3.0) * px
		for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			ego._bild.draw_line(m + s * a, m + s * b, kf, px * (0.9 if ego._kreuz_kill else 0.7))


func _male_minikarte() -> void:
	if ego._hud_aus() or ego._sieg_t >= 0.0:
		return
	var g := SichererRand.sicher().size / SichererRand.faktor()   # sichtbare Fläche ohne Notch
	var zelle := floorf(minf(g.x * 0.16 / Werte.SPALTEN, 7.0))
	zelle = maxf(zelle, 3.0)
	var gross := Vector2(Werte.SPALTEN, Werte.ZEILEN) * zelle
	var o := Vector2(g.x - gross.x - 16.0, 64.0).round()
	var ci := ego._karte_klein
	var neu := holo.aktiv()
	if neu:
		holo.tafel(Rect2(o - Vector2(8, 8), gross + Vector2(16, 16)), "links", 1.0, ci)
		ci.draw_rect(Rect2(o - Vector2(1, 1), gross + Vector2(2, 2)), Color(0.03, 0.02, 0.08, 0.85))
	else:
		ci.draw_rect(Rect2(o - Vector2(4, 4), gross + Vector2(8, 8)), Color(0.04, 0.05, 0.08, 0.95))
		ci.draw_rect(Rect2(o - Vector2(4, 4), gross + Vector2(8, 8)), Color(EgoModus.LICHT, 0.35), false, 1.0)
	for z: Vector2i in ego.karte.feld:
		var typ: int = ego.karte.feld[z]
		var f := Color("8b95a3")
		if typ == Karte.FABRIK:
			f = Color("e08a4f")
		elif typ != Karte.WALL:
			f = Color("5d6573")
		if ego.karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
			f = Color("c9a6ff")
		ci.draw_rect(Rect2(o + Vector2(z) * zelle, Vector2(zelle, zelle)), f)
	if ego.karte.basis != Karte.KEINE:
		ci.draw_rect(Rect2(o + Vector2(ego.karte.basis) * zelle, Vector2(zelle, zelle)), EgoModus.LICHT)
	if ego.spiel.order24 != null:
		ego.spiel.order24.minikarte(ci, o, zelle)   # E4 (26.11.): Felsen und Zufluchten
	var unter := holo.minikarte_zusatz(ci, o, zelle, gross) if neu else 0.0   # CP, Ringfelder, Med-Kits
	var k := zelle / float(Werte.ZELLE)
	for gg: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(gg) and not gg._tot and not bool(gg.get_meta("getarnt", false)):   # getarnter Scharfschütze
			var p := o + Vector2(gg.position.x, gg.position.y - Werte.KARTE_OBEN) * k
			ci.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color("ff5a6e"))
	# Brakk: Pfeil in Blickrichtung, beim Bauen der Reichweitenkreis
	var b := o + Vector2(ego._fuss2d().x, ego._fuss2d().y - Werte.KARTE_OBEN) * k
	if ego.spiel.werkzeug != Karte.FREI:
		ci.draw_arc(b, EgoModus.BAU_REICHWEITE * zelle, 0.0, TAU, 40, Color(EgoModus.LICHT, 0.5), 1.0)
	var v := Vector2(ego._vorne().x, ego._vorne().z)
	var q := Vector2(-v.y, v.x)
	ci.draw_colored_polygon(PackedVector2Array([b + v * 6.0, b - v * 3.0 + q * 3.5, b - v * 3.0 - q * 3.5]), EgoModus.LICHT)
	# Brakks Leben unter der Karte (1.12., Block C2: im Holo-HUD nicht – es steht in der Konsole)
	if not neu:
		var anteil := clampf(ego.brakk.leben / maxf(1.0, ego.brakk.max_leben), 0.0, 1.0)
		var bal := Rect2(o + Vector2(0, gross.y + 10.0), Vector2(gross.x, 5.0))
		ci.draw_rect(bal, Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(bal.position, Vector2(bal.size.x * anteil, bal.size.y)), Color("8fe39a") if anteil > 0.35 else Color("ff5a6e"))
	if ego.brakk.e_rest > 0.0:
		var t := Sprache.t("Treppe %.0f s") % ceilf(ego.brakk.e_rest)
		ci.draw_string(ThemeDB.fallback_font, o + Vector2(0, gross.y + 30.0 + unter), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(EgoModus.LICHT, 0.8))


func _glyphe(art: String, mitte: Vector2, px: float, farbe: Color) -> void:
	if ego.kit != null and ego.kit.glyphe(art, mitte, px, farbe):
		return   # eigene Symbole des Kits (Paul)
	if not EgoModus.GLYPHEN.has(art):
		return
	var b: Array = EgoModus.GLYPHEN[art]
	var o := (mitte - Vector2((b[0] as String).length(), b.size()) * px / 2.0).round()
	for y in b.size():
		var z: String = b[y]
		for x in z.length():
			if z[x] != ".":
				ego._bild.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), farbe if z[x] == "#" else farbe.darkened(0.4))


## Sitzt Brakk im Myriaden-Geschütz (Befehl 24)? Dann ruhen seine Fähigkeiten, die Leiste macht der Waffe Platz.
func am_geschuetz() -> bool:
	return ego.spiel.order24 != null and ego.spiel.order24.geschuetze.bemannt()


## Über der Lebensleiste: je Fähigkeit ein Kästchen mit Taste; Abklingzeit als dunkle Füllung, gesperrt grau mit Stufe.
## bei Irrtürmer und Sonde 7 liefert das Kit je Aktion [Rest 0..1, Text darüber, läuft gerade].
func _faehigkeiten(g: Vector2) -> void:
	var f := ego.brakk.fortschritt
	if f == null or am_geschuetz():
		return
	var liste := _leiste_eintraege()
	var flucht: bool = ego.spiel.order24 != null and ego.spiel.order24.flucht_sperre()   # Befehl 24 – Q/E/R gesperrt bis zum Myriaden-HQ
	_faehigkeiten_kaestchen(g, f, liste, flucht)


## Einträge der Fähigkeiten-Leiste [Art, Taste, Rest 0..1, Text darüber, läuft gerade] – für die
## Leiste (Konsole) und die Glyphen an der Hand.
func _leiste_eintraege() -> Array:
	var liste: Array = []
	if ego.kit == null:
		liste = [
			["tumble", "Shift", ego._tumble_rest / EgoModus.TUMBLE_ABKLING, "", false],   # sprache: fest (Tastenname)
			["anker", "Q", ego.lichtwerk._anker_rest / (EgoModus.ANKER_ABKLING * ego.lichtwerk._mobil()), "", false],
			["lanze", "RMB", ego._lanze_rest / EgoModus.LANZE_ABKLING, "", false],   # sprache: fest (Tastenname)
			["ulti", "R", _ulti_rest(), "", false],
			["saeule", "X", ego.saeule._saeule_rest / EgoModus.SAEULE_ABKLING, "", false],
			["zeitlupe", "V", ego.saeule._zeitlupe_rest / EgoModus.ZEITLUPE_ABKLING, "", false],
			["treppe", "E", ego.brakk.e_rest / maxf(1.0, float(ego.brakk.daten["kletter_abklingzeit"])), "", false],
		]
		var f := ego.brakk.fortschritt
		if ego.spiel.phase == 0 and ego.spiel.order24 == null and f != null and not f.ringe.is_empty():
			liste.append(["ringfeld", "C", 0.0, "", ego.ringwerk._feld_zielt])   # G7 (Paul): Ringfeld nur in der Bauphase in der Leiste
	else:
		var tasten: Dictionary = Werte.ANFUEHRER_EGO[ego.anfuehrer()]["tasten"]
		for t: String in ego.kit.leiste_tasten():
			var was := str(tasten.get(t, ""))
			if was == "":
				continue
			var info := ego.kit.leiste_info(was) if was != "treppe" else [ego.brakk.e_rest / maxf(1.0, float(ego.brakk.daten["kletter_abklingzeit"])), "", false]
			if was == "tumble":
				info = [ego._tumble_rest / EgoModus.TUMBLE_ABKLING, "", false]
			liste.append([was, str(EgoModus.LEISTE_NAME.get(t, t)), info[0], info[1], info[2]])
	return liste


func _faehigkeiten_kaestchen(g: Vector2, f: BrakkFortschritt, liste: Array, flucht: bool) -> void:
	var neu := holo.aktiv()   # Kästchen im Fähigkeiten-Feld über der Konsole
	var s := BrakkHolo.SLOT if neu else 46.0
	var abst := BrakkHolo.SLOT_ABSTAND if neu else 10.0
	var breite := liste.size() * s + (liste.size() - 1) * abst
	var y := holo.slot_y(g) if neu else roundf(g.y * 0.86) - 34.0 - 16.0 - s
	var x := roundf((g.x - breite) / 2.0)
	var an_farbe := ego.kit.leiste_farbe() if ego.kit != null else EgoModus.LICHT
	for i in liste.size():
		var e: Array = liste[i]
		var art: String = e[0]
		var hl := ego.lebendig.kaestchen(art)   # [Aufblitzen, Wackeln] (ego_lebendig.gd)
		var r := Rect2(x + i * (s + abst) + float(hl[1]), y, s, s)
		var offen := art == "treppe" or f.frei(art)
		var rest := clampf(float(e[2]), 0.0, 1.0)
		var an := bool(e[4]) and offen
		var farbe := EgoModus.LICHT if offen and rest <= 0.0 else (Stil.TEXT_BLASS if offen else Color(0.35, 0.37, 0.42))
		if neu and offen and rest <= 0.0:
			farbe = BrakkHolo.HOLO_TEXT
		if art == "ulti" and offen and rest <= 0.0:
			farbe = Color("c9a6ff")
		if neu:
			holo.feld(r, false, BrakkHolo.HOLO, Color(farbe, 0.85) if offen else Color(0.3, 0.3, 0.4, 0.6))
		else:
			ego._bild.draw_rect(r, Color(0.04, 0.05, 0.08, 0.75))
		if an:
			farbe = an_farbe
			ego._bild.draw_rect(r, Color(an_farbe, 0.18))
		if neu and ego.kit == null and ego.touch == null and BrakkSymbole.hat(art):
			# Brakks Symbol (gewählter Satz), getönt nach Zustand
			var ton := Color.WHITE if offen and rest <= 0.0 else (Color(0.72, 0.72, 0.8) if offen else Color(0.4, 0.4, 0.46, 0.85))
			if an:
				ton = an_farbe.lightened(0.5)
			BrakkSymbole.zeichne(ego._bild, art, r.get_center() - Vector2(0, 4), 1.0, ton)
		elif ego.kit != null and ego.touch == null and HeldSymbole.zeichne(ego._bild, art, r.get_center() - Vector2(0, 4), 1.0,
				(an_farbe.lightened(0.5) if an else (Color.WHITE if offen and rest <= 0.0 else (Color(0.72, 0.72, 0.8) if offen else Color(0.4, 0.4, 0.46, 0.85))))):
			pass   # Symbole von Sonde 7 und Irrtürmer (symbole_helden.png), getönt wie Brakks
		elif ego.kit != null and HeldSymbole.glyphe(ego._bild, art, r.get_center() - Vector2(0, 4), 3.0, farbe):
			pass   # ohne Bild die 13×12-Glyphe
		else:
			_glyphe(art, r.get_center() - Vector2(0, 4), 4.0, farbe)
		if offen and rest > 0.0:
			ego._bild.draw_rect(Rect2(r.position + Vector2(0, s * (1.0 - rest)), Vector2(s, s * rest)), Color(0, 0, 0, 0.55))
		if not neu:
			ego._bild.draw_rect(r, farbe if offen else Color(0.3, 0.32, 0.36), false, 2.0)
		if art == "ulti" and offen and rest > 0.0:
			var txt := "%d/%d" % [f.ulti_ladung, BrakkFortschritt.ULTI_KILLS] if ego.spiel.welle >= f.ulti_ab_welle else Sprache.t("ab R.%d") % f.ulti_ab_welle
			Stil.schreibe_mittig(ego._bild, Vector2(r.get_center().x, r.position.y - (15.0 if neu else 9.0)), txt, 14, Color("c9a6ff"))   # über der Holo-Leiste
		elif offen and str(e[3]) != "":
			Stil.schreibe_mittig(ego._bild, Vector2(r.get_center().x, r.position.y - 9.0), str(e[3]), 14, an_farbe if an else Stil.TEXT_BLASS)
		if offen:
			Stil.schreibe_mittig(ego._bild, Vector2(r.get_center().x, r.end.y - 7.0), str(e[1]), 14, Color.WHITE)
		else:
			Stil.schreibe_mittig(ego._bild, Vector2(r.get_center().x, r.end.y - 7.0), Sprache.t("St.%d", "erfahrung") % int(BrakkFortschritt.ab_tabelle(f.anfuehrer)[art]), 14, Stil.TEXT_BLASS)
		if float(hl[0]) > 0.0:
			ego._bild.draw_rect(r.grow(2.0 * float(hl[0])), Color(1, 1, 1, 0.55 * float(hl[0])), false, 3.0)   # bereit: blitzt auf
		if flucht and str(e[1]) in Order24.FLUCHT_GESPERRT:
			ego._bild.draw_rect(r, Color(0.02, 0.02, 0.04, 0.7))   # in der Flucht gedimmt
	if flucht:
		Stil.schreibe_mittig(ego._bild, Vector2(g.x / 2.0, y - 26.0), Sprache.t("Weg hier!"), 18, Color("ff8a6a"))


## Ulti [R]: Anteil, der noch fehlt (0 = bereit).
func _ulti_rest() -> float:
	if ego.brakk.fortschritt == null:
		return 0.0 if not ego.brakk.klon_genutzt else 1.0
	return ego.brakk.fortschritt.ulti_rest(ego.spiel.welle)


## [R] im Brakk-Mode: die Klonmaschine ist die Ulti – ab Stufe 7, geladen durch eigene Kills, danach eine Runde Pause.
func _ulti() -> void:
	var f := ego.brakk.fortschritt
	var grund := f.ulti_grund(ego.spiel.welle)
	if grund != "":
		ego.spiel.melde(grund, 2.5)
		return
	var text: String = ego.spiel.stelle_klonmaschine(ego.karte.zelle_bei(ego.ziel_welt(true)))
	ego.spiel._kommandant_meldung(text)
	if ego.spiel.klonmaschine != null and ego.brakk.klon_genutzt:
		f.ulti_benutzt(ego.spiel.welle)
		ego._trauma = minf(1.0, ego._trauma + 0.3)
		Ton.spiele(ego.spiel, "beamen", 0.0, 0.0, "alert")


var _werte_alt := {}
var _werte_blink := {}


func _prozent(faktor: float) -> String:
	return Sprache.t("%+d %%") % roundi((faktor - 1.0) * 100.0)


## {"zeilen": [[Schlüssel, Name, Zahl, [[Bonus, Farbe], …]], …], "zusatz": [[Text, Farbe, Ring], …]} (1.12.: Ring für die [Alt]-Ansicht im Holo-HUD)
func _werte_zeilen() -> Dictionary:
	if ego.kit != null:
		return ego.kit.werte_zeilen()   # Werte-Fenster des Anführers
	var f := ego.brakk.fortschritt
	var schuss := EgoModus.SCHUSS_SCHADEN * f.schuss_schaden()
	var her: Array = []
	var takt_her: Array = []
	var zusatz: Array = []
	for r: String in f.ringe:
		var d: Dictionary = BrakkFortschritt.RINGE[r]["brakk_stufen"][clampi(f.ring_stufe(r), 1, 3) - 1]
		var farbe := ego._ring_farbe(r)
		if d.has("schaden"):
			zusatz.append([Sprache.t("Schaden %s") % _prozent(float(d["schaden"])), farbe, r])
		if d.has("takt"):
			zusatz.append([Sprache.t("Tempo %s") % _prozent(1.0 / float(d["takt"])), farbe, r])
		if d.has("anlauf"):
			zusatz.append([Sprache.t("Anlauf bis %s") % _prozent(float(d["anlauf"])), farbe, r])
		if d.has("weitere"):
			zusatz.append([Sprache.t("Durchschlag %d") % (d["weitere"] as Array).size(), farbe, r])
			if ego.spiel.order24 != null:   # Befehl 24 – was der Abschlag gerade übrig lässt
				zusatz.append([ego.spiel.order24.ringdaempfer.stand(r, d), farbe, r])
		if d.has("mark_bonus"):
			zusatz.append([Sprache.t("Ziel %s") % _prozent(float(d["mark_bonus"])), farbe, r])
		if d.has("gel_bonus"):
			zusatz.append([Sprache.t("Gebremste %s") % _prozent(float(d["gel_bonus"])), farbe, r])
		if d.has("brand_jeder"):
			zusatz.append([Sprache.t("Brand jeder %d. Treffer") % int(d["brand_jeder"]), farbe, r])
		if d.has("spruenge"):
			zusatz.append([Sprache.t("Sprung %d× %d %%") % [int(d["spruenge"]), roundi(float(d["sprung_anteil"]) * 100.0)], farbe, r])
			if ego.spiel.order24 != null:
				zusatz.append([ego.spiel.order24.ringdaempfer.stand(r, d), farbe, r])
		if d.has("schutz"):
			zusatz.append([Sprache.t("Schutz %d %%") % roundi(float(d["schutz"]) * 100.0), farbe, r])
	var pro_sek := 1.0 / maxf(0.01, EgoModus.SCHUSS_TAKT * ego._takt_faktor())
	return {"zeilen": [
		["schaden", Sprache.t("Schaden"), "%.0f" % schuss, her],
		["takt", Sprache.t("Schüsse/s"), Sprache.komma("%.1f" % pro_sek), takt_her],
		["dps", Sprache.t("Schaden/s"), "%.0f" % (schuss * pro_sek), []],
	], "zusatz": zusatz}


func _werte_fenster(g: Vector2) -> void:
	var f := ego.brakk.fortschritt
	if f == null:
		return
	var werte := _werte_zeilen()
	var zeilen: Array = werte["zeilen"]
	var zusatz: Array = werte["zusatz"]
	var jetzt := Time.get_ticks_msec()
	for z: Array in zeilen:
		var k: String = z[0]
		if _werte_alt.has(k) and _werte_alt[k] != z[2]:
			_werte_blink[k] = jetzt + EgoModus.WERTE_BLINK_MS
		_werte_alt[k] = z[2]
	var gruen := Color("7dffa0")
	var w := 146.0   # die linke Waffe beginnt bei etwa 160
	var zh := 23.0
	var kh := 16.0
	var n := mini(zusatz.size(), 5)
	var h := 6.0 + zh * zeilen.size() + (5.0 + kh * n if n > 0 else 0.0) + 4.0
	var o := Vector2(10.0, g.y - 10.0 - h)
	ego._bild.draw_rect(Rect2(o, Vector2(w, h)), Color(0.04, 0.05, 0.08, 0.72))
	ego._bild.draw_rect(Rect2(o, Vector2(w, h)), Color(1, 1, 1, 0.14), false, 1.0)
	ego._bild.draw_rect(Rect2(o, Vector2(2.0, h)), Color(Stil.GOLD, 0.8))
	for i in zeilen.size():
		var z: Array = zeilen[i]
		var my := o.y + 6.0 + zh * (i + 0.5)
		if i > 0:
			ego._bild.draw_rect(Rect2(o.x + 8.0, o.y + 6.0 + zh * i, w - 16.0, 1.0), Color(1, 1, 1, 0.07))
		var x := o.x + 11.0
		x += Stil.schreibe(ego._bild, Vector2(x, my), str(z[1]), 16, Stil.TEXT_BLASS) + 7.0
		for b: Array in (z[3] as Array):
			x += Stil.schreibe(ego._bild, Vector2(x, my), str(b[0]), 13, b[1]) + 5.0
		var blink := int(_werte_blink.get(z[0], 0)) > jetzt
		var zahl := str(z[2])
		Stil.schreibe(ego._bild, Vector2(o.x + w - 9.0 - Stil.breite(zahl, 20), my), zahl, 20, gruen if blink else Stil.GOLD)
	if n > 0:
		var y0 := o.y + 6.0 + zh * zeilen.size() + 3.0
		ego._bild.draw_rect(Rect2(o.x + 8.0, y0 - 2.0, w - 16.0, 1.0), Color(1, 1, 1, 0.14))
		for i in n:
			var e: Array = zusatz[i]
			var my2 := y0 + 2.0 + kh * (i + 0.5)
			ego._bild.draw_rect(Rect2(o.x + 11.0, my2 - 3.0, 6.0, 6.0), e[1])
			var t := str(e[0]) if i < 4 or zusatz.size() <= 5 else Sprache.t("+ %d weitere") % (zusatz.size() - 4)
			Stil.schreibe(ego._bild, Vector2(o.x + 23.0, my2), t, 14, Stil.TEXT)
