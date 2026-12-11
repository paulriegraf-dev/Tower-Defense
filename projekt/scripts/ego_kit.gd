class_name EgoKit
extends RefCounted
## Grundgerüst für das Kit eines Anführers im Brakk-Mode (außer Brakk, der bleibt in ego_modus.gd).
## Die Steuerung liest ego_modus.gd; über die Tastenbelegung (Werte.ANFUEHRER_EGO) kommen hier nur Aktionen an.
## Bewegung, Leben, Stufen, Ringe, Respawn und Oberfläche gehören weiter der Ego-Sicht – das Kit hängt sich ein.

var ego: EgoModus


func _init(p_ego: EgoModus) -> void:
	ego = p_ego


## Eine Aktion aus der Tastenbelegung (gedrückt / losgelassen). true = erledigt, sonst versucht es die Ego-Sicht
## (gemeinsame Bewegungen wie Rolle, Sprung, Treppe, Ringfeld).
func aktion(_was: String, _gedrueckt: bool) -> bool:
	return false


## Jedes Bild (Echtzeit), nach der Bewegung.
func weiter(_echt: float, _frei: bool) -> void:
	pass


## Vor Schwere und Landung (z. B. Schweben). true = das Kit hat die Höhe selbst gesetzt.
func vor_fallen(_echt: float) -> bool:
	return false


## Linke Maustaste gehalten und der Takt ist um.
func schuss() -> void:
	pass


## Kamera – x: Felder höher als die Augenhöhe, y: Grad weniger Sichtfeld (z. B. Cockpit-Visier).
func kamera() -> Vector2:
	return Vector2.ZERO


## Faktor aufs Lauftempo (z. B. langsamer beim Halten).
func tempo_faktor() -> float:
	return 1.0


## Waffen und Hände unten im Bild (statt Brakks Pistolen).
func male_waffen(_g: Vector2, _wpx: float) -> void:
	pass


## Ringleiste und Zustände (die Fähigkeiten-Leiste zeichnet ego_modus.gd über leiste_info).
func male_leisten(_g: Vector2) -> void:
	pass


## Über allem (Strahlen, Zustandsanzeigen).
func male_oben(_g: Vector2) -> void:
	pass


## Fähigkeiten-Leiste (ego_modus._faehigkeiten) – je Aktion [Rest 0..1, Text darüber, läuft gerade].
func leiste_info(_was: String) -> Array:
	return [0.0, "", false]


## Farbe für „läuft gerade“ in der Leiste.
func leiste_farbe() -> Color:
	return EgoModus.LICHT


## Tasten der Fähigkeiten-Leiste in ihrer Reihenfolge (Belegung siehe Werte.ANFUEHRER_EGO).
func leiste_tasten() -> Array:
	return EgoModus.LEISTE_TASTEN


## Eigenes Symbol der Aktion `art` in die Leiste zeichnen (true = gezeichnet, sonst EgoModus.GLYPHEN).
func glyphe(_art: String, _mitte: Vector2, _px: float, _farbe: Color) -> bool:
	return false


## Hinweis unter dem Fadenkreuz ("" = keiner).
## Startpunkt einer Lichtgeste (Treppe, Holotor) – Standard `std` (EgoModus.licht_hand3d).
func licht_hand3d(std: Vector3) -> Vector3:
	return std


func hinweis() -> String:
	return ""


## Werte-Fenster: wie EgoModus._werte_zeilen.
func werte_zeilen() -> Dictionary:
	return {"zeilen": [], "zusatz": []}


## Stufe eines getragenen Rings (1–3; ohne Ring 1).
func ring_stufe(ring: String) -> int:
	return clampi(ego.brakk.fortschritt.ring_stufe(ring), 1, 3) if ring != "" else 1


## Wert aus der Brakk-Tabelle des Rings auf seiner Stufe (Schaden, Takt, Markierung …), sonst `std`.
func ring_wert(ring: String, schluessel: String, std: Variant) -> Variant:
	if ring == "":
		return std
	var d: Dictionary = BrakkFortschritt.RINGE[ring]["brakk_stufen"][ring_stufe(ring) - 1]
	if not d.has(schluessel):
		return std
	return BrakkFortschritt.verstaerkt(schluessel, d[schluessel], RingSynergie.familien_mal(ego.brakk.fortschritt, ring))   # Familienbonus


var _brand_zaehler := {}          # Schlüssel -> Treffer seit dem letzten Brandfeld (Brandring "brand_jeder")


## Ring-Effekt bei einem Treffer: Markierung, Bremse, Brand, Sprung – je nach Ring auf seiner Stufe (wie Brakks Ringe).
## `schluessel` trennt die Brand-Zähler (z. B. je Slot).
func ring_effekt(g: Gegner, schaden: float, ring: String, schluessel: String = "") -> void:
	if ring == "" or not is_instance_valid(g):
		return
	var mark_sek := float(ring_wert(ring, "mark_sek", 0.0))
	if mark_sek > 0.0 and not g._tot and (g.markiert <= 0.0 or g.markiert_brakk):
		g.markiert = maxf(g.markiert, mark_sek)
		g.markier_faktor = float(ring_wert(ring, "mark_bonus", 1.0))
		g.markiert_brakk = true
	var bremse := float(ring_wert(ring, "bremse", 0.0))
	if bremse > 0.0 and not g._tot:
		g.gebremst = maxf(g.gebremst, bremse)
	var sp := ego.spiel
	var vorher: String = sp.brakk_quelle
	sp.brakk_quelle = "ring"
	var brand_jeder := int(ring_wert(ring, "brand_jeder", 0))
	if brand_jeder > 0:
		var n := int(_brand_zaehler.get(schluessel, 0)) + 1   # jeder N-te Treffer statt Zeittakt
		_brand_zaehler[schluessel] = 0 if n >= brand_jeder else n
		if n >= brand_jeder:
			BrakkBrand.lege(sp, g.position, Werte.ZELLE * 0.5, schaden * float(ring_wert(ring, "brand_anteil", 0.2)), bool(ring_wert(ring, "brand_heilsperre", false)))
	var spruenge := int(ring_wert(ring, "spruenge", 0))
	if spruenge > 0:
		ego._brakk_sprung(g, spruenge, schaden * float(ring_wert(ring, "sprung_anteil", 0.6)))
	sp.brakk_quelle = vorher


## Ein Treffer des Anführers mit Quelle (Schaden nach Quelle), optional mit Ring-Effekt; ein Kill gibt Erfahrung.
func trifft(g: Gegner, schaden: float, quelle: String, ring: String = "") -> void:
	if not is_instance_valid(g) or g._tot:
		return
	var sp := ego.spiel
	sp.schadensquelle = "fabrik:-1,-1"
	sp.brakk_quelle = quelle
	sp.schuss_herkunft = ego.brakk.position
	var s := schaden * ego._gel_bonus(g)
	g.nimm_schaden(s)
	ego.treffer_zahl += 1
	ring_effekt(g, s, ring, quelle)
	sp.schadensquelle = ""
	sp.brakk_quelle = ""
	sp.schuss_herkunft = Vector2.INF
	if g._tot:
		ego._kill(g)


## Nach einem Treffer auf den Anführer, vor der Prüfung auf „gefallen“ (BrakkWall.nach_treffer):
## `verlust` = abgezogenes Leben. Das Kit darf `k.leben` wieder anheben (z. B. Schild der Sonde 7).
func nach_treffer(_k: Kommandant, _verlust: float) -> void:
	pass


## eigener Klang `neu` (Pegel in Ton.PEGEL); fehlt die Datei, der bisherige `alt` mit seinem alten
## Zusatz-dB `alt_db` – so klingt der Rückfall genau wie vorher.
func klang(neu: String, alt: String = "", alt_db: float = 0.0, ab: float = 0.0) -> void:
	if Ton.da(neu):
		Ton.spiele(ego.spiel, neu, 0.0, 0.0, String(), ab)   # ohne Ersatz
	elif alt != "":
		Ton.spiele(ego.spiel, alt, alt_db)


## Holo-Ring wie Brakks Hologramm im Startmenü – ein Strahl wächst vom Emitter `von` zum Punkt `zu`, dort
## entfaltet sich der Ring (Symbol, zwei kreisende Bahnen, Abtastzeilen, Name). `k` 0..1 = Auf- und Abbau.
func male_holo_ring(von: Vector2, zu: Vector2, k: float, ring: String, px: float) -> void:
	if k <= 0.0 or von == Vector2.INF:
		return
	var ci := ego._bild
	var farbe := ego._ring_farbe(ring) if ring != "" else EgoModus.LICHT
	var jetzt := Time.get_ticks_msec() / 1000.0
	var strahl := clampf(k / 0.45, 0.0, 1.0)
	var auf := clampf((k - 0.35) / 0.65, 0.0, 1.0)
	var spitze := von.lerp(zu, strahl)
	var breit := 9.0 * px * auf + 2.0 * px
	ci.draw_colored_polygon(PackedVector2Array([von, spitze + Vector2(-breit, 0), spitze + Vector2(breit, 0)]), Color(farbe, 0.16 * strahl))
	ci.draw_line(von, spitze, Color(farbe.lightened(0.4), 0.55 * strahl), maxf(1.0, px * 0.5))
	ci.draw_circle(von, 2.5 * px, Color(farbe.lightened(0.5), 0.8 * strahl))
	if auf <= 0.0:
		return
	var flackern := 0.85 + 0.15 * sin(jetzt * 23.0) * sin(jetzt * 7.0)
	var r := 11.0 * px * (0.3 + 0.7 * auf)
	for i in 2:
		var w := jetzt * (2.2 if i == 0 else -1.6)
		var pts := PackedVector2Array()
		for j in 25:
			var a := TAU * j / 24.0
			pts.append(zu + Vector2(cos(a) * r * 1.25, sin(a) * r * 0.42).rotated(w * 0.15) + Vector2(0, (i - 0.5) * 3.0 * px))
		ci.draw_polyline(pts, Color(farbe, 0.55 * auf * flackern), maxf(1.0, px * 0.5))
	ci.draw_circle(zu, r, Color(farbe, 0.12 * auf))
	if ring != "":
		ego._male_ring(ci, zu, 7.0 * px * (0.4 + 0.6 * auf), ring, auf * flackern)
	var y := zu.y - r
	while y < zu.y + r:   # Abtastzeilen
		var dx := sqrt(maxf(0.0, r * r - (y - zu.y) * (y - zu.y)))
		ci.draw_line(Vector2(zu.x - dx, y), Vector2(zu.x + dx, y), Color(farbe.lightened(0.6), 0.10 * auf), 1.0)
		y += 3.0 * px * 0.5 + 2.0
	if ring != "" and auf >= 1.0:
		_holo_schrift(ci, zu + Vector2(0, r + 9.0 * px * 0.6), EgoModus.ring_kurz(ring), farbe)


static func _holo_schrift(ci: CanvasItem, p: Vector2, t: String, farbe: Color) -> void:
	var stil := preload("res://scripts/ui/ui_stil.gd")
	stil.holo = true
	stil.schreibe_mittig(ci, p, t, 16, Color.WHITE.lerp(farbe, 0.4))
	stil.holo = false


## Ring-Wechsel erkannt (Mausrad) – seit wann (ms); `idx` = jetzt gewählter Ring des Held-Satzes.
var _ring_idx := -1
var _ring_ms := -100000


func ring_wechsel_ms() -> int:
	var f := ego.brakk.fortschritt
	if f == null:
		return -100000
	var idx := f.gewaehlt * 100 + f.ringe.size()
	if _ring_idx == -1:
		_ring_idx = idx
	elif idx != _ring_idx:
		_ring_idx = idx
		_ring_ms = Time.get_ticks_msec()
	return _ring_ms


func gefallen() -> void:
	pass


func wieder_da() -> void:
	pass


func neue_runde() -> void:
	pass


## Die Basis hat `n` Leben verloren (main.gd gegner_am_ziel).
func leben_verloren(_n: int) -> void:
	pass


func beenden() -> void:
	pass


# ------------------------------------------------------------------ Ring-Wirkung je Spell (20.11., Nachtrag)

var _glut: Array = []             # [Gegner, Schaden je Sekunde, Rest-Sekunden]
var _schutz_bis := 0              # ms: bis dahin „schutz_nach“
var _schutz_nach := 0.0


## Ring, der die Spells färbt (Irrtürmer: aktiver Ring des Helden, Sonde 7: aktiver Ring).
func spell_ring() -> String:
	return ""


## Stufe dieses Rings.
func spell_ring_stufe() -> int:
	return ring_stufe(spell_ring())


## Wirkung des aktiven Rings an diesem Spell ({} = keine) – Werte.RING_SPELLS.
func spell_eintrag(spell: String) -> Dictionary:
	var ring := spell_ring()
	if ring == "":
		return {}
	return Werte.ring_spell(ego.anfuehrer(), spell, ring)


func spell_hat(spell: String, art: String) -> bool:
	return str(spell_eintrag(spell).get("art", "")) == art


## Stärke der Wirkung `art` an `spell` auf der Ringstufe (0 = keine).
func spell_w(spell: String, art: String) -> float:
	var e := spell_eintrag(spell)
	if str(e.get("art", "")) != art:
		return 0.0
	return Werte.ring_spell_wert(e, spell_ring_stufe())


## Weniger Schaden für den Anführer (0..1) – Kommandant.nimm_schaden fragt das ab.
func schutz() -> float:
	return _schutz_nach if Time.get_ticks_msec() < _schutz_bis else 0.0


func schutz_fuer(sek: float, anteil: float) -> void:
	_schutz_bis = Time.get_ticks_msec() + int(sek * 1000.0)
	_schutz_nach = anteil


## Gegner im Umkreis (Felder) um p bremsen.
func bremse_umkreis(p: Vector2, radius_felder: float, sek: float) -> void:
	ego.spiel.effekte.welle(p, radius_felder * Werte.ZELLE, Color("9fe8ff"), "frost", 0.5)
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and g.position.distance_to(p) <= radius_felder * Werte.ZELLE:
			g.gebremst = maxf(g.gebremst, sek)


## Hitzestoß: Schaden im Umkreis (Quelle „ring“).
func hitzestoss(p: Vector2, radius_felder: float, schaden: float) -> void:
	ego.spiel.effekte.welle(p, radius_felder * Werte.ZELLE, Color("ff8a3d"), "funk", 0.6)
	ego.spiel.effekte.flaeche(p, radius_felder * Werte.ZELLE, Color("ff8a3d"))
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= radius_felder * Werte.ZELLE:
			trifft(g, schaden, "ring")
	Ton.spiele(ego.spiel, "hit-boom", -8.0)


## Brandfeld (Quelle „ring“).
func brand_bei(p: Vector2, radius_felder: float, schaden_je_sek: float) -> void:
	var sp := ego.spiel
	sp.schadensquelle = "fabrik:-1,-1"
	sp.brakk_quelle = "ring"
	sp.lege_brand(p, radius_felder * Werte.ZELLE, schaden_je_sek)
	sp.schadensquelle = ""
	sp.brakk_quelle = ""


## Nachglühen: `gesamt` Schaden über `sek` (Quelle „ring“).
func glut(g: Gegner, gesamt: float, sek: float) -> void:
	if is_instance_valid(g) and not g._tot and gesamt > 0.0:
		_glut.append([g, gesamt / sek, sek])


func glut_weiter(echt: float) -> void:
	pfuetzen_weiter(echt)   # Pfützen (Ringsynergien)
	var noch: Array = []
	for e: Array in _glut:
		var g: Gegner = e[0]
		if not is_instance_valid(g) or g._tot:
			continue
		var dt := minf(echt, float(e[2]))
		trifft(g, float(e[1]) * dt, "ring")
		e[2] = float(e[2]) - dt
		if float(e[2]) > 0.0:
			noch.append(e)
	_glut = noch


## Nächster Gegner hinter `g` in Schussrichtung (von `von` aus), höchstens 2 Felder weiter (null = keiner).
func dahinter(g: Gegner, von: Vector2) -> Gegner:
	var r := (g.position - von).normalized()
	var bester: Gegner = null
	var beste := 2.0 * Werte.ZELLE
	for h: Gegner in ego.spiel.ego_gegner():
		if h == g or not is_instance_valid(h) or h._tot or ego.spiel._geschuetzt(h):
			continue
		var d := h.position - g.position
		var t := d.dot(r)
		if t > 0.0 and t < beste and (g.position + r * t).distance_to(h.position) <= Werte.ZELLE * 0.6:
			beste = t
			bester = h
	return bester


## Blitz springt von `g` auf `n` weitere Gegner (Quelle „ring“, zählt als Schaden des Anführers).
func kette(g: Gegner, n: int, schaden: float) -> void:
	if not is_instance_valid(g) or n <= 0:
		return
	var sp := ego.spiel
	sp.schadensquelle = "fabrik:-1,-1"
	sp.brakk_quelle = "ring"
	ego._brakk_sprung(g, n, schaden)
	sp.schadensquelle = ""
	sp.brakk_quelle = ""


# ------------------------------------------------------------------ Ringsynergien (9.12.)
# Grundangriff je Ring (Werte.RING_GRUND), Paare, Signatur, Truppen
# (Werte.RING_SYNERGIE, RingSynergie) und Pfützen (Gel, Dampf, Teer, Plasma) – gemeinsam für Sonde 7 und Irrtürmer.

var _pfuetzen: Array = []         # {p, r (px), rest, bremse, dps, farbe, puls}


## Ringe, die den Grundangriff verändern (Sonde 7: der aktive, Irrtürmer: alle des Held-Satzes).
func grund_ringe() -> Array:
	return []


## Wert `schluessel` aus Werte.RING_GRUND (höchster unter grund_ringe(), auf seiner Stufe; 0 = keiner).
func grund_w(schluessel: String) -> float:
	var best := 0.0
	for r: String in grund_ringe():
		var e := Werte.ring_grund(ego.anfuehrer(), r)
		if e.has(schluessel):
			best = maxf(best, Werte.ring_grund_wert(e, schluessel, ring_stufe(r)))
	return best


## Verändert `ring` gerade den Grundangriff?
func grund_hat(ring: String) -> bool:
	return grund_ringe().has(ring)


## Paar `id` an (RingSynergie.paar)?
func syn(id: String) -> bool:
	return RingSynergie.paar(ego.brakk.fortschritt, id)


func syn_d(id: String) -> Dictionary:
	return RingSynergie.paar_daten(ego.anfuehrer(), id)


func signatur() -> bool:
	return RingSynergie.signatur(ego.brakk.fortschritt)


## Pfütze am Boden: bremst (`bremse` s, laufend aufgefrischt) und brennt optional (`dps`, Quelle „ring“).
func pfuetze(p: Vector2, radius_felder: float, sek: float, bremse: float, dps: float = 0.0, farbe: Color = Color("7cf2a8")) -> void:
	_pfuetzen.append({"p": p, "r": radius_felder * Werte.ZELLE, "rest": sek, "bremse": bremse, "dps": dps, "farbe": farbe, "puls": 1.0e9})
	ego.spiel.effekte.welle(p, radius_felder * Werte.ZELLE, farbe, "frost" if dps <= 0.0 else "funk", 0.5)
	# Vorgabe Paul: Bodeneffekte bleiben am Boden – die Lache liegt als Gel bzw. Glut auf der Bodenebene (wie Plasmagel
	# und Brandfeld) – kein pulsierender Kreis mehr über allem
	if dps > 0.0:
		ego.spiel.effekte.brand(p, radius_felder * Werte.ZELLE, sek)
	else:
		ego.spiel.effekte.gel(p, radius_felder * Werte.ZELLE, sek)
	if _pfuetzen.size() > 24:
		_pfuetzen.pop_front()


func pfuetzen_weiter(echt: float) -> void:
	if _pfuetzen.is_empty():
		return
	var noch: Array = []
	for pf: Dictionary in _pfuetzen:
		pf["rest"] = float(pf["rest"]) - echt
		pf["puls"] = float(pf["puls"]) - echt
		if float(pf["puls"]) <= 0.0:
			pf["puls"] = 0.45
			ego.spiel.effekte.flaeche(pf["p"], float(pf["r"]), Color(pf["farbe"], 0.55))
		for g: Gegner in ego.spiel.ego_gegner().duplicate():
			if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(pf["p"]) > float(pf["r"]):
				continue
			if float(pf["bremse"]) > 0.0:
				g.gebremst = maxf(g.gebremst, minf(float(pf["bremse"]), 0.6))
			if float(pf["dps"]) > 0.0:
				trifft(g, float(pf["dps"]) * echt, "ring")
		if float(pf["rest"]) > 0.0:
			noch.append(pf)
	_pfuetzen = noch


## Zahl der Pfützen (Prüfung).
func pfuetzen_zahl() -> int:
	return _pfuetzen.size()


## Truppenbezug (RING_SYNERGIE „truppen“): Faktor auf die Feuerpause einer eigenen Truppe (1 = keiner).
func truppen_takt(_e: Einheit) -> float:
	return 1.0


## Ein Blitz ist von einem Treffer des Helden gesprungen (EgoModus._brakk_sprung) – für Paare wie „Blitzschild“.
func blitz_gesprungen(_von: Vector2) -> void:
	pass


## Markieren wie der Zielring auf seiner Stufe (mindestens Stufe 1).
func markiere(g: Gegner, sek: float) -> void:
	if not is_instance_valid(g) or g._tot or sek <= 0.0:
		return
	if g.markiert <= 0.0 or g.markiert_brakk:
		var st := clampi(maxi(1, ego.brakk.fortschritt.ring_stufe("markierung")), 1, 3)
		g.markier_faktor = maxf(g.markier_faktor if g.markiert > 0.0 else 1.0, float(BrakkFortschritt.RINGE["markierung"]["brakk_stufen"][st - 1]["mark_bonus"]))
		g.markiert_brakk = true
	g.markiert = maxf(g.markiert, sek)


## Ein Turm hat getroffen (Turmfeuer) – Irrtürmer: Turm-Verbund am PliPlop.
func turm_treffer(_z: Vector2i, _g: Gegner, _schaden: float) -> void:
	pass
