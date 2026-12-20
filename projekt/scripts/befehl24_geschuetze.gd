class_name BefehlGeschuetze
extends RefCounted
## Überläufer in Befehl 24 – die zwei Myriaden-Geschütze am Myriaden-HQ (`o24.geschuetze`): Mit der ersten Myriaden-Fabrik
## fallen sie links und rechts des HQ vom Himmel. Unbemannt schießen sie selbst auf den Technoclan (wie der
## Myriaden-Laser, halbe Wirkung). Brakk setzt sich mit [E] hinein und feuert Dauerfeuer mit Hitze, vorn gedeckt von einem
## Holo-Schild. Schaden und Leben wachsen wie die Myriaden (BefehlGegenangriff.wachstum). Alles Sichtbare steht in
## befehl24_geschuetz_bild.gd (`bild`), die Zahlen in Order24.STANDARD („geschuetz_…“).

const E_FELDER := 1.7              # so nah muss Brakk stehen
const SITZ := 0.55                 # Felder: so weit hinter der Geschützmitte sitzt Brakk
const SPERRE_FELDER := 0.6         # so nah kommt er zu Fuß an die Mitte heran
const BOGEN := deg_to_rad(70.0)    # Schwenkbogen nach jeder Seite
const BOGEN_WEICH := deg_to_rad(14.0)   # auf diesem letzten Stück wird der Schwenk immer zäher
const ANLAUF_SEK := 0.4
const WEITE := 14.0                # Felder
const STREUUNG := 0.012
const SCHATTEN_SEK := 1.0          # Landung: erst der Schatten …
const FALL_SEK := 0.55             # … dann der Sturz
const TYP_FAKTOR := {"plasmawerfer": 1.6}   # Plasma und Ausräuchern setzen dem Geschütz stärker zu

var o24: Order24
var bild: BefehlGeschuetzBild
var liste: Array[Dictionary] = []  # je {"zelle", "ort", "basis" (Mitte des Schwenkbogens), "blick", "leben", "max", "zustand":
                                   #  "kommt"|"steht"|"kaputt", "bis" (Landung bzw. Neuaufbau, o24.zeit), "abkling", "feuer_bis"}
var sitzt := -1                    # in diesem Geschütz sitzt Brakk (-1 = keins)
var anlauf := 0.0                  # 0..1 Drehzahl der Läufe
var hitze := 0.0                   # 0..1
var ueberhitzt := false
var feuert := false
var schuesse := 0                  # für Prüfung und Bild
var erschienen := false
var unbemannt_schaden := 0.0       # Prüfung: so viel haben die Geschütze von selbst gemacht
var _schuss_rest := 0.0
var _gier_vor := 0.0
var _treffer_ton := 0


func _init(e: Order24) -> void:
	o24 = e
	bild = BefehlGeschuetzBild.new(self)


func bemannt() -> bool:
	return sitzt >= 0


## Läuft gerade ein Duell (oder die Bossarena)? Dann ruhen die Geschütze; liegt eins im Kampfplatz, ist es ausgeblendet.
func duell() -> bool:
	return o24.arena != null or (o24.herausforderer != null and o24.herausforderer.kampfplatz != null and o24.herausforderer.kampfplatz.aktiv())


func versteckt(g: Dictionary) -> bool:
	return duell() and o24.herausforderer.kampfplatz.innen_px(g["ort"])


## Fällt das Myriaden-HQ, schweigen sie bis zur Rückeroberung.
func schweigt() -> bool:
	return o24.ueberlaeufer.myr_hq_besetzt


func steht(g: Dictionary) -> bool:
	return str(g["zustand"]) == "steht"


func _wachstum() -> Dictionary:
	return BefehlGegenangriff.wachstum(o24, o24.plan_zeit())


# ------------------------------------------------------------------ Ankunft

## Nach jedem Bau einer Myriaden-Fabrik: die erste ruft die Geschütze.
func fabrik_gebaut() -> void:
	if erschienen:
		return
	erschienen = true
	for seite: int in [-1, 1]:
		var platz := _platz_suchen(seite)
		if platz.is_empty():
			print("ORDER24 Geschütz: kein Platz auf Seite %d" % seite)
			continue
		var leben := o24.wf("geschuetz_leben") * float(_wachstum()["leben"])
		var z: Vector2i = platz["zelle"]
		liste.append({"zelle": z, "ort": o24.karte.mitte(z), "basis": float(platz["winkel"]), "blick": float(platz["winkel"]), "leben": leben, "max": leben,
			"zustand": "kommt", "bis": o24.zeit + SCHATTEN_SEK + FALL_SEK + 0.7 * liste.size(), "abkling": 1.0, "feuer_bis": -1.0})
		print("ORDER24 Myriaden-Geschütz bei %s, Blick %.0f° (HQ %s)" % [str(z), rad_to_deg(float(platz["winkel"])), str(o24.karte.zelle_bei(o24.hq_mitte()))])
	if not liste.is_empty():
		o24.spiel.melde(Sprache.t("Der Schwarm schickt zwei Geschütze ans Myriaden-HQ – [E] zum Bemannen."), 5.0)
		o24.funkwerk.melde("geschuetze")


## Auf diesem Feld steht (oder landet) ein Geschütz – keine Myriaden-Fabrik darauf.
func belegt(z: Vector2i) -> bool:
	return liste.any(func(g: Dictionary) -> bool: return g["zelle"] == z)


## Bester Platz über (-1) bzw. unter (+1) dem HQ: freies Feld abseits der Wege, kein Erdwall in [E]-Reichweite, weites
## Schussfeld nach Osten. {"zelle", "winkel" (2D, 0 = Osten)} oder {}.
func _platz_suchen(seite: int) -> Dictionary:
	var karte := o24.karte
	var hq := karte.zelle_bei(o24.hq_mitte())
	var brakk: Vector2 = o24.spiel.kommandant.position
	var wege := {}
	for w: Array in [karte.pfad] + karte.neben_pfade:
		for z: Vector2i in w:
			wege[z] = true
	var bester := {}
	var beste := -INF
	for streng: bool in [true, false]:
		for x in range(0, Werte.ZONE_SPALTEN + 4):
			for dy in range(2, 7):
				var z := Vector2i(x, hq.y + seite * dy)
				if not karte.in_karte(z) or not _frei(z) or wege.has(z) or karte.mitte(z).distance_to(brakk) < 2.5 * Werte.ZELLE:
					continue
				if o24.heilturm != Karte.KEINE and Vector2(z).distance_to(Vector2(o24.heilturm)) < (2.5 if streng else 1.5):
					continue   # der Heilturm stünde im Bild
				var wall := _wall_abstand(z)
				if wall < (2.6 if streng else 1.5):
					continue
				var f := _schussfeld(z)
				var wert := float(f["wert"]) + minf(wall, 5.5) * 0.6 - absf(float(dy) - 3.0) * 0.5 - absf(float(x - hq.x) - 2.0) * 0.9
				if wert > beste:
					beste = wert
					bester = {"zelle": z, "winkel": f["winkel"]}
		if not bester.is_empty():
			return bester
	return bester


func _frei(z: Vector2i) -> bool:
	if not o24.karte.ist_frei(z) or o24.myr_fabriken.has(z) or z == Werte.START_ZELLE or z == Werte.ANGRIFFS_ZELLE or z == o24.heilturm or o24._terminal_feld(z):
		return false
	return not belegt(z) and not o24.medkits.any(func(m: Dictionary) -> bool: return m["zelle"] == z)


## Abstand (Felder) zum nächsten Erdwall, höchstens 6.
func _wall_abstand(z: Vector2i) -> float:
	var nah := 6.0
	for x in range(z.x - 6, z.x + 7):
		for y in range(z.y - 6, z.y + 7):
			if o24.karte.feld.has(Vector2i(x, y)):
				nah = minf(nah, Vector2(z).distance_to(Vector2(x, y)))
	return nah


## Wie weit man von `z` aus nach Osten sieht (±60°): mittlere Sichtweite und die Richtung mit dem meisten Platz.
func _schussfeld(z: Vector2i) -> Dictionary:
	var summe := 0.0
	var richtung := Vector2.ZERO
	for i in range(-4, 5):
		var r := Vector2.RIGHT.rotated(deg_to_rad(15.0 * i))
		var weit := 0.0
		while weit < 9.0 and _durchsicht(z + Vector2i((r * (weit + 1.0)).round())):
			weit += 1.0
		summe += weit
		richtung += r * weit * weit
	return {"wert": summe / 9.0 * 2.0, "winkel": richtung.angle() if richtung != Vector2.ZERO else 0.0}


func _durchsicht(z: Vector2i) -> bool:
	return o24.karte.ist_frei(z) and z != o24.heilturm and not o24.myr_fabriken.has(z)


# ------------------------------------------------------------------ je Bild

## Je Bild (echte Sekunden), auch im Duell.
func weiter(echt: float) -> void:
	for i in liste.size():
		var g := liste[i]
		match str(g["zustand"]):
			"kommt":
				if o24.zeit >= float(g["bis"]):
					g["zustand"] = "steht"
					_aufschlag(g)
			"kaputt":
				if o24.zeit >= float(g["bis"]):
					g["zustand"] = "steht"
					g["max"] = o24.wf("geschuetz_leben") * float(_wachstum()["leben"])
					g["leben"] = g["max"]
					Ton.am_ort(o24.spiel, "myr_holo_auf", g["ort"])
					bild.staub(g["ort"], 0.6)
			"steht":
				if i == sitzt:
					if duell() or schweigt():
						aussteigen()
						o24.spiel.melde(Sprache.t("Das Myriaden-HQ ist besetzt – die Geschütze schweigen.") if schweigt() else Sprache.t("Duell – die Geschütze ruhen."), 3.0)
				elif not duell() and not schweigt():
					_selbst_feuern(g, echt)
	if not bemannt():
		_abkuehlen(echt)


func _aufschlag(g: Dictionary) -> void:
	bild.staub(g["ort"], 1.0)
	var ego: EgoModus = o24.spiel.ego
	if ego != null:
		var d := ego._fuss2d().distance_to(g["ort"]) / Werte.ZELLE
		ego._trauma = minf(1.0, ego._trauma + clampf(1.0 - d / 12.0, 0.15, 0.7))
		if d < SPERRE_FELDER + 0.4:
			_hinaus(g)   # unter dem Schatten stehen geblieben: zur Seite geschoben, kein Schaden


## Unbemannt: nächster Technoclan in Reichweite mit freier Sicht, Strahllinie und Takt des Myriaden-Lasers, Wirkung
## `geschuetz_unbemannt` Prozent. Bosse lassen sie in Ruhe.
func _selbst_feuern(g: Dictionary, echt: float) -> void:
	g["abkling"] = float(g["abkling"]) - echt
	var ort: Vector2 = g["ort"]
	var weite: float = Werte.LASER["reichweite"] * Werte.ZELLE
	if float(g["abkling"]) > 0.0:
		return
	var opfer: Einheit = null
	var nah := weite
	var truppen := o24._truppen().filter(func(e: Einheit) -> bool: return e.am_boden() and not e.kampfunfaehig and not e.has_meta("herausforderer"))
	for e: Einheit in truppen:
		var d := ort.distance_to(e.position)
		if d <= nah and o24.karte.sicht_frei(ort, e.position):
			nah = d
			opfer = e
	if opfer == null:
		g["abkling"] = 0.2
		return
	g["abkling"] = float(Werte.LASER["abklingzeit"])
	g["blick"] = (opfer.position - ort).angle()
	g["feuer_bis"] = o24.zeit + 0.35
	var schaden := float(Werte.LASER["schaden"]) * o24.wf("geschuetz_unbemannt") / 100.0 * float(_wachstum()["schaden"])
	var treffer := Zonenbau.laser_linie(truppen, o24.karte, ort, opfer, weite, int(Werte.LASER["ziele"]), float(Werte.LASER["durchschlag"]))
	bild.salve(g, treffer[-1][0].position)
	Ton.am_ort(o24.spiel, "myr_mg_einschlag", ort)
	for t: Array in treffer:
		var e: Einheit = t[0]
		var vor := e.leben
		e.nimm_fernschaden(schaden * float(t[1]))
		unbemannt_schaden += vor - maxf(e.leben, 0.0)


# ------------------------------------------------------------------ Ein- und Aussteigen

## Das Geschütz, das Brakk jetzt bemannen könnte: in Reichweite und im Blick (-1 = keins).
func im_blick(ego: EgoModus) -> int:
	if bemannt() or liste.is_empty() or ego.brakk.oben or ego._klettern >= 0.0 or duell():
		return -1
	var fuss := ego._fuss2d()
	for i in liste.size():
		var g := liste[i]
		if str(g["zustand"]) == "kommt" or fuss.distance_to(g["ort"]) > E_FELDER * Werte.ZELLE:
			continue
		var zu: Vector3 = ego._zu3d(g["ort"], 0.55) - ego.hd.kamera.global_position
		if zu.normalized().dot(ego._blick()) >= 0.86:
			return i
	return -1


## Hinweis am Geschütz ("" = keiner).
func hinweis(i: int) -> String:
	if i < 0:
		return ""
	var g := liste[i]
	if not steht(g):
		return Sprache.t("Geschütz baut sich wieder auf: %d s") % ceili(float(g["bis"]) - o24.zeit)
	if schweigt():
		return Sprache.t("Geschütz schweigt – erst das Myriaden-HQ zurückerobern")
	return Sprache.t("[E] Geschütz bemannen")


## Aus Order24.ego_taste. Im Geschütz gehören alle Tasten ihm (nur der Abzug geht durch). true = erledigt.
func taste(ego: EgoModus, was: String, gedrueckt: bool) -> bool:
	if bemannt():
		if was == "links":
			return false
		if gedrueckt and was in ["E", "leertaste"]:
			aussteigen()
		return gedrueckt
	if was != "E" or not gedrueckt:
		return false
	var i := im_blick(ego)
	if i < 0:
		return false
	if steht(liste[i]) and not schweigt():
		einsteigen(i)
	return true


func einsteigen(i: int) -> void:
	var ego: EgoModus = o24.spiel.ego
	var g := liste[i]
	sitzt = i
	anlauf = 0.0
	feuert = false
	_schuss_rest = 0.0
	bild.wechsel(ego)
	ego._lanze = -1.0
	ego.steig = 0.0
	ego._tumble = -1.0
	ego.hoehe = 0.0
	ego._geht = false
	var ab := clampf(wrapf(_winkel(ego.gier) - float(g["basis"]), -PI, PI), -BOGEN + BOGEN_WEICH, BOGEN - BOGEN_WEICH)
	ego.gier = _gier(float(g["basis"]) + ab)
	ego.nick = clampf(ego.nick, -0.4, 0.35)
	_gier_vor = ego.gier
	_hinsetzen(ego, g)
	Ton.spiele(o24.spiel, "myr_holo_auf")


func aussteigen() -> void:
	if not bemannt():
		return
	var g := liste[sitzt]
	var ego: EgoModus = o24.spiel.ego
	_abzug_los()
	bild.wechsel(ego)
	sitzt = -1
	if ego != null:
		ego._takt = 0.25
		_hinaus(g)


## Brakk neben das Geschütz stellen: hinter den Sitz, sonst auf die nächste freie Seite.
func _hinaus(g: Dictionary) -> void:
	var ego: EgoModus = o24.spiel.ego
	for ring: float in [1.0, 1.3, 1.7]:
		for dreh: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, PI]:
			var p: Vector2 = g["ort"] - Vector2.from_angle(float(g["blick"]) + dreh) * ring * Werte.ZELLE
			if ego._passt_unten(p):
				ego._setze_fuss(p)
				return


## 2D-Winkel (0 = Osten, im Uhrzeigersinn) <-> Drehung der Ego-Kamera.
static func _winkel(gier: float) -> float:
	return Vector2(-sin(gier), -cos(gier)).angle()


static func _gier(winkel: float) -> float:
	return atan2(-cos(winkel), -sin(winkel))


func _hinsetzen(ego: EgoModus, g: Dictionary) -> void:
	g["blick"] = _winkel(ego.gier)
	ego._setze_fuss(g["ort"] - Vector2.from_angle(float(g["blick"])) * SITZ * Werte.ZELLE)


## Verstellt das Geschütz Brakks Schritt von `a` nach `b`?
func im_weg(a: Vector2, b: Vector2) -> bool:
	for g in liste:
		if str(g["zustand"]) != "kommt" and not versteckt(g):
			var ort: Vector2 = g["ort"]
			if b.distance_to(ort) < SPERRE_FELDER * Werte.ZELLE and b.distance_to(ort) < a.distance_to(ort):
				return true
	return false


# ------------------------------------------------------------------ am Geschütz

## Aus EgoModus._process statt Gehen und Schießen. false = nicht bemannt.
func ego_weiter(ego: EgoModus, echt: float, frei: bool) -> bool:
	if not bemannt():
		return false
	var g := liste[sitzt]
	ego._takt = 0.1          # die eigenen Waffen ruhen
	ego._lanze = -1.0
	ego._geht = false
	ego.hoehe = 0.0
	ego.steig = 0.0
	_schwenk_grenze(ego, g)
	_hinsetzen(ego, g)
	var will: bool = ego._feuer and frei and not ueberhitzt
	if will:
		if not feuert:
			feuert = true
			Ton.spiele(o24.spiel, "myr_mg_anlauf")
			ego._trauma = minf(1.0, ego._trauma + 0.18)   # kleiner Ruck, wenn der Motor greift
		anlauf = minf(1.0, anlauf + echt / ANLAUF_SEK)
		if anlauf >= 1.0:
			hitze = minf(1.0, hitze + echt / o24.wf("geschuetz_feuer_sek"))
			_schuss_rest += echt * o24.wf("geschuetz_takt")
			while _schuss_rest >= 1.0:
				_schuss_rest -= 1.0
				_schuss(ego, g)
			g["feuer_bis"] = o24.zeit + 0.08
			if hitze >= 1.0:
				ueberhitzt = true
				_abzug_los()
				Ton.spiele(o24.spiel, "myr_mg_ueberhitzt")
	else:
		if feuert:
			_abzug_los()
		_abkuehlen(echt)
	Ton.halte(o24.spiel, "myr_mg_schleife", feuert and anlauf >= 1.0)
	return true


func _abzug_los() -> void:
	if feuert and anlauf >= 0.6:
		Ton.spiele(o24.spiel, "myr_mg_auslauf")
	feuert = false
	_schuss_rest = 0.0
	Ton.halte(o24.spiel, "myr_mg_schleife", false)


func _abkuehlen(echt: float) -> void:
	anlauf = maxf(0.0, anlauf - echt / 0.8)
	hitze = maxf(0.0, hitze - echt / o24.wf("geschuetz_pause_sek"))
	if hitze <= 0.0:
		ueberhitzt = false


## Der Blick bleibt im Schwenkbogen: am Rand wird die Bewegung nach außen immer zäher, zurück geht es ohne Widerstand.
func _schwenk_grenze(ego: EgoModus, g: Dictionary) -> void:
	var ab := wrapf(_winkel(_gier_vor) - float(g["basis"]), -PI, PI)
	var schritt := wrapf(_winkel(ego.gier) - _winkel(_gier_vor), -PI, PI)
	if schritt * ab > 0.0:
		schritt *= clampf((BOGEN - absf(ab)) / BOGEN_WEICH, 0.0, 1.0)
	ego.gier = _gier(float(g["basis"]) + clampf(ab + schritt, -BOGEN, BOGEN))
	ego.nick = clampf(ego.nick, -0.55, 0.5)
	_gier_vor = ego.gier


## Wie weit ist geschwenkt: -1 (linker Rand) … 1 (rechter Rand).
func schwenk() -> float:
	return wrapf(float(liste[sitzt]["blick"]) - float(liste[sitzt]["basis"]), -PI, PI) / BOGEN if bemannt() else 0.0


func _schuss(ego: EgoModus, g: Dictionary) -> void:
	schuesse += 1
	var von := ego.hd.kamera.global_position
	var r := ego._schuss_blick()
	if ego.schulter_an():   # vom Geschütz zum Punkt unter dem Fadenkreuz
		var ziel := ego.schulter.zielpunkt(WEITE, 0.34)
		von = bild.muendung3d(g)
		r = (ziel - von).normalized()
	var quer := r.cross(Vector3.UP).normalized()
	r = (r + quer * randf_range(-STREUUNG, STREUUNG) + Vector3.UP * randf_range(-STREUUNG, STREUUNG)).normalized()
	var bis := ego._strahl_bis(von, r, WEITE)
	var linie: Array = []
	for x: Gegner in o24.spiel.ego_gegner():
		if not x._tot:
			var t := ego._treffer_weite(x, von, r, bis, WEITE, 0.36)
			if t > 0.0:
				linie.append([t, x])
	linie.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var durch := o24.wf("geschuetz_durchschlag") / 100.0
	var getroffen := linie.slice(0, 2 if durch > 0.0 else 1)
	var ende := von + r * (float(getroffen[0][0]) if getroffen.size() == 1 else bis)
	bild.schuss(ego, g, ende, getroffen.is_empty() and bis < WEITE - 0.01)
	ego._kick += 0.006 + 0.004 * float(schuesse % 2)   # ruhiger Takt statt Dauer-Schütteln
	if getroffen.is_empty():
		return
	var spiel: Node = o24.spiel
	spiel.schadensquelle = "fabrik:-1,-1"
	spiel.schuss_herkunft = g["ort"]
	var schaden := o24.wf("geschuetz_schaden") * float(_wachstum()["schaden"])
	var kill := false
	for i in getroffen.size():
		var x: Gegner = getroffen[i][1]
		if not is_instance_valid(x) or x._tot:
			continue
		spiel.brakk_quelle = "geschuetz"
		x.nimm_schaden(schaden * (1.0 if i == 0 else durch))
		ego._funke(von + r * float(getroffen[i][0]), 0.12, BefehlGeschuetzBild.GLUT)
		if x._tot:
			kill = true
			ego._kill(x)
	spiel.schadensquelle = ""
	spiel.brakk_quelle = ""
	spiel.schuss_herkunft = Vector2.INF
	ego.treffer_zahl += 1
	if kill:
		ego._treffer_gefuehl(von + r * float(getroffen[0][0]), true)
	else:
		ego._kreuz = 0.12
		ego._kreuz_kill = false
		if Time.get_ticks_msec() - _treffer_ton > 180:
			_treffer_ton = Time.get_ticks_msec()
			Ton.spiele(spiel, "myr_mg_einschlag")


# ------------------------------------------------------------------ Holo-Schild

## Deckt das Holo-Schild einen Treffer aus Richtung `von`? Nur direkte Schüsse in den Schwenkbogen; was von oben oder als
## Fläche kommt, geht daran vorbei.
func deckt(von: Vector2, von_oben: bool) -> bool:
	if not bemannt() or von_oben or von == Vector2.INF:
		return false
	var g := liste[sitzt]
	return absf(wrapf((von - (g["ort"] as Vector2)).angle() - float(g["basis"]), -PI, PI)) <= BOGEN


## Ein Treffer auf den sitzenden Brakk (BrakkGeschosse._treffe_brakk): zurück, was davon bei ihm ankommt. Was das Schild
## abfängt, geht zum Teil ans Geschütz; Flächen treffen Brakk voll und das Geschütz dazu.
func treffer(menge: float, typ: String, von: Vector2, von_oben: bool) -> float:
	if not bemannt():
		return menge
	var g := liste[sitzt]
	var gedeckt := deckt(von, von_oben)
	var fang := menge * o24.wf("geschuetz_schild") / 100.0 if gedeckt else 0.0
	var ans_geschuetz := fang if gedeckt else (menge if von_oben else 0.0)
	ans_geschuetz *= o24.wf("geschuetz_abfang") / 100.0 * float(TYP_FAKTOR.get(typ, 1.0))
	g["leben"] = float(g["leben"]) - ans_geschuetz
	if gedeckt:
		bild.treffer(g, von, menge)
		if menge > 60.0:
			o24.spiel.ego._trauma = minf(1.0, o24.spiel.ego._trauma + 0.2)   # schwerer Einschlag auf das Schild
	if float(g["leben"]) <= 0.0:
		_ausfall(g)
	return menge - fang


## Das Geschütz fällt: Schild zerspringt, Brakk wird herausgeschleudert (ohne Schaden), Neuaufbau nach geschuetz_neu_sek.
func _ausfall(g: Dictionary) -> void:
	g["leben"] = 0.0
	g["zustand"] = "kaputt"
	g["bis"] = o24.zeit + o24.wf("geschuetz_neu_sek")
	bild.bruch(g)
	var ego: EgoModus = o24.spiel.ego
	aussteigen()
	hitze = 0.0
	ueberhitzt = false
	if ego != null:
		ego._trauma = 0.8
		ego.steig = 3.2   # kleiner Satz nach hinten
		ego.hoehe = 0.05
		o24.spiel.kommandant.unverwundbar = maxf(o24.spiel.kommandant.unverwundbar, 0.8)
	Ton.spiele(o24.spiel, "myr_holo_bruch")
	o24.spiel.melde(Sprache.t("Geschütz ausgefallen – es baut sich in %d s wieder auf.") % int(o24.w("geschuetz_neu_sek")), 4.0)
