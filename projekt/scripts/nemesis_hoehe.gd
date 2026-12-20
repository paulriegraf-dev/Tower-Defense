class_name NemesisHoehe
## Schusshöhen eines Bosses, der mit Wällen rechnet (NemesisBoss.hoehen()): Jeder Schuss fliegt sichtbar von der Mündung
## auf Brakks Brust, auch hinauf zur Krone und hinunter zum Boden. Er endet dort, wo seine Bahn eine Wand, den Boden oder
## die Wallfront trifft. Die angesagte Linie liegt auf der Fläche unter der Bahn und endet an derselben Stelle.
## Deckung: Steht Brakk weiter als BOSS_GUNNER_KRONE_DECKUNG hinter der vorderen Wallkante, fängt die Kante Schüsse von unten.
## Alles statisch; h ist der Herausforderer, Längen in Bildpunkten, Höhen in Feldern.

const SCHRITT := 0.05 * Werte.ZELLE
const BRUST := 0.5          # Trefferpunkt über Brakks Füßen
const KOERPER := 1.1        # so hoch ist Brakk …
const FUSS := 0.1           # … und so viel unter den Füßen zählt noch (Boden unter ihm)


static func _hoch(h: NemesisHerausforderer, p: Vector2) -> bool:
	return h.boden_h(p) > 0.0


static func wand_h(h: NemesisHerausforderer) -> float:
	return (h.spiel.hd as HdAnsicht).H if h.spiel.hd != null else 0.0


## Brakks Fußpunkt, wie seine Figur steht (auf der Krone liegt `position` etwas nördlich davon).
static func brakk_ort(h: NemesisHerausforderer) -> Vector2:
	var ego: EgoModus = h.spiel.ego
	return ego._fuss2d() if ego != null else (h.spiel.kommandant as Kommandant).position


## Abstand (Bildpunkte) von der Wallkante, über die ein Schuss aus `von` in Richtung `r` kommt, bis zur Stelle `d`;
## -1 = dort ist keine Krone oder der Schütze steht auf derselben.
static func hinter_kante(h: NemesisHerausforderer, von: Vector2, r: Vector2, d: float) -> float:
	var s := d
	if not _hoch(h, von + r * s):
		return -1.0
	while s > 0.0 and _hoch(h, von + r * s):
		s -= SCHRITT
	return d - s if s > 0.0 else -1.0


## Bahn eines Schusses: {"h1": Höhe bei d, "lang": Ende, "luft": endet er frei in der Luft?}. `eben`: er fliegt waagerecht.
static func bahn(h: NemesisHerausforderer, von: Vector2, r: Vector2, h0: float, d: float, weit: float, eben: bool = false) -> Dictionary:
	var wand := wand_h(h)
	var h1 := h0 if eben else h.ziel_h()
	if not eben and h0 < wand:
		var tief := hinter_kante(h, von, r, d)
		if tief > 0.0 and d - tief > 1.0:
			var zur_kante := d / (d - tief)
			if tief > Werte.BOSS_GUNNER_KRONE_DECKUNG * Werte.ZELLE:
				h1 = h0 + (wand - 0.08 - h0) * zur_kante   # schlägt knapp unter der Kante ein
			else:
				h1 = minf(maxf(h1, h0 + (wand + 0.05 - h0) * zur_kante), wand + KOERPER - 0.05)   # streift gerade über die Kante
	var karte: Karte = h.o24.karte
	var am_start := _hoch(h, von) and h0 >= wand   # das Wallstück, auf dem der Schütze steht, hält ihn nicht auf
	var s := 0.0
	while s < weit:
		s = minf(s + SCHRITT, weit)
		var p := von + r * s
		var hh := lerpf(h0, h1, s / d)
		if hh <= 0.05 and h0 > 0.05:
			return {"h1": h1, "lang": s, "luft": false}
		var z := karte.zelle_bei(p)
		if _hoch(h, p):
			if not am_start and hh < wand:
				return {"h1": h1, "lang": s, "luft": false}
		else:
			am_start = false
			if not karte.in_karte(z) or not karte.ist_frei(z):
				return {"h1": h1, "lang": s, "luft": false}
	return {"h1": h1, "lang": weit, "luft": lerpf(h0, h1, weit / d) - h.boden_h(von + r * weit) > 0.3}


## Ein fertiges Geschoss bekommt seine Bahn. `sperrt` = false: es geht durch Mauern (Durchschlagring).
static func anwenden(h: NemesisHerausforderer, g: Dictionary, sperrt: bool = true) -> void:
	g["hoehen"] = true
	g.erase("harmlos")   # die Lichtwand hinter Brakk begrenzt nur die Bahn – davor trifft der Schuss
	var von: Vector2 = g["von"]
	var r: Vector2 = g["r"]
	if bool(g.get("eben", false)):
		g["h1"] = g["h0"]
	if not sperrt:
		return
	var b := bahn(h, von, r, float(g["h0"]), float(g["d_ziel"]), float(g["lang"]), bool(g.get("eben", false)))
	g["h1"] = b["h1"]
	g["lang"] = maxf(1.0, float(b["lang"]))
	g["luft"] = bool(b["luft"]) and (h.spiel.brakk_geschosse as BrakkGeschosse)._lichtwand(von, von + r * (float(g["lang"]) + 0.2 * Werte.ZELLE)) == Vector2.INF


## Trifft ein Geschoss in Höhe `hoehe` Brakks Körper? Springen hilft wie bisher nur gegen flache Schüsse.
static func trifft(z: Dictionary, hoehe: float) -> bool:
	var unten := minf(float(z.get("boden", 0.0)), float(z.get("fuss", 0.0)))
	return hoehe >= unten - FUSS and hoehe <= float(z.get("fuss", 0.0)) + KOERPER


## Angesagte Linie eines Schusses, den jemand aus `ort` (Mündung `m`) abgibt: je Höhe ein Stück auf Boden oder Krone,
## so weit, wie der Schuss dort Brakk erreichen kann. Gibt die Länge der Bahn zurück.
static func linie(h: NemesisHerausforderer, ort: Vector2, m: Vector2, r: Vector2, weit: float, farbe: Color, dicke: float, sek: float, h0_plus: float = 0.0) -> float:
	var bg: BrakkGeschosse = h.spiel.brakk_geschosse
	var d := maxf(1.0, m.distance_to(brakk_ort(h)))
	var h0 := 0.5 + h.boden_h(ort) + h0_plus
	var b := bahn(h, m, r, h0, d, weit)
	var lang := float(b["lang"])
	var ab := 0.0
	var ebene := h.boden_h(m)
	var s := 0.0
	while s < lang:
		s = minf(s + SCHRITT, lang)
		var hier := h.boden_h(m + r * s)
		var zu_hoch := s > d and lerpf(h0, float(b["h1"]), s / d) - hier > KOERPER + 0.3   # hinter Brakk über alles hinweg
		if hier != ebene or zu_hoch or s >= lang:
			var bis := s if hier == ebene or s < lang else s - SCHRITT
			bg._balken(bg._zu3d(m + r * ab, ebene + 0.05), bg._zu3d(m + r * bis, ebene + 0.05), farbe, dicke, sek)
			if zu_hoch:
				break
			ab = s
			ebene = hier
	return lang
