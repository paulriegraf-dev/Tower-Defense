class_name BefehlGegenangriff
extends RefCounted
## Überläufer in Befehl 24 – der Gegenangriff der Myriaden (`o24.ueberlaeufer.gegenangriff`): Neue Einheiten sammeln sich
## am Myriaden-HQ und kämpfen dort mit. Alle `myr_takt` Sekunden brechen die Gesammelten gemeinsam auf, laufen über alle
## Checkpoints zur Technoclan-Basis und lassen an jedem eingenommenen bis zu `myr_wache` Einheiten zurück.
## Hier steht auch, wie stark eine neue Einheit ist (`wachstum`).

const TAKT := 0.2
const SAMMEL_FELDER := 1.8        # so nah am Sammelfeld bleibt eine Einheit stehen
const WACHE_FELDER := 1.5         # wer so nah am Checkpoint ist, kann dort Wache werden
const HALT_SEK := 0.6             # Stehenbleiben (Gegner.angehalten), wird je Takt aufgefrischt
const OHNE_WACHE: Array[String] = ["fahne", "sprenger", "belagerung", "sani"]
const EIGENER_WEG: Array[String] = ["sprenger", "belagerung"]   # suchen sich ihr Ziel selbst: warten an der Fabrik

var o24: Order24
var sammler: Array = []           # stehen am HQ oder sind auf dem Weg dorthin
var wachen := {}                  # Checkpoint-Nummer -> Einheiten
var wellen := 0                   # so viele Gegenangriffe sind schon losgezogen
var _takt := 0.0


func _init(e: Order24) -> void:
	o24 = e


## Wie viel stärker eine Myriaden-Einheit ist, die zur Fahrplanzeit `sek` entsteht: dieselbe Kurve wie beim Technoclan
## (Order24.leben_mal/schaden_mal mit ihrem Deckel), dazu der feste Aufschlag. {"leben": Faktor, "schaden": Faktor}
static func wachstum(o: Order24, sek: float) -> Dictionary:
	return {"leben": o.leben_mal(sek, true) * o.wf("myr_leben_mal"), "schaden": o.schaden_mal(sek) * o.wf("myr_schaden_mal")}


## Eine Fabrik hat `g` gebaut: verstärken und zum Sammeln schicken.
func neu(g: Gegner) -> void:
	var m := wachstum(o24, o24.plan_zeit())
	g.max_leben *= float(m["leben"])
	g.leben = g.max_leben
	g.daten = g.daten.duplicate()
	for feld: String in ["schaden", "schaden_einheit"]:
		if g.daten.has(feld):
			g.daten[feld] = float(g.daten[feld]) * float(m["schaden"])
	g.alle_checkpoints = true
	sammler.append(g)
	if g.rolle in EIGENER_WEG:
		g.wartet = true
	else:
		_sammeln(g)


## Je Bild (echte Sekunden).
func weiter(echt: float) -> void:
	_takt -= echt
	if _takt > 0.0:
		return
	_takt = TAKT
	sammler = sammler.filter(_lebt)
	for g: Gegner in sammler:
		if not g.wartet:
			_sammeln(g)
	_wachen_pflegen()


## Die Gesammelten ziehen als eine Welle los. Zurück: wie viele.
func aufbruch() -> int:
	var los := sammler.filter(_lebt)
	sammler = []
	if los.is_empty():
		return 0
	wellen += 1
	for g: Gegner in los:
		g.trupp = los
		g.wartet = false
		g.angehalten = 0.0
		g._ziel = 0
		g.plane_neu()
	if wellen == 1:
		o24.spiel._einblendung.banner(Sprache.t("GEGENANGRIFF"), Sprache.t("Die Myriaden ziehen über die Checkpoints zur Technoclan-Basis"), Order24.MYR_FARBE)
		o24.funkwerk.melde("gegenangriff")
	else:
		o24.spiel.melde(Sprache.t("Gegenangriff: %d Myriaden ziehen los.") % los.size(), 2.5)
	print("ORDER24 Gegenangriff %d bei %.0f s: %d Einheiten" % [wellen, o24.zeit, los.size()])
	return los.size()


## Verteidigen gerade Myriaden das HQ? Dann kommt die Einnahme nicht voran.
func am_hq() -> bool:
	var hq := o24.karte.mitte(Werte.ANGRIFFS_ZELLE)
	return o24.spiel.gegner.any(func(g: Variant) -> bool: return _lebt(g) and g != o24.brakk_ziel and (g as Gegner).position.distance_to(hq) <= BefehlHqGang.BEREICH * Werte.ZELLE)


## Lebende Myriaden im Umkreis von `felder` um `p`.
func nah(p: Vector2, felder: float) -> int:
	return o24.spiel.gegner.filter(func(g: Variant) -> bool: return _lebt(g) and g != o24.brakk_ziel and (g as Gegner).position.distance_to(p) <= felder * Werte.ZELLE).size()


static func _lebt(x: Variant) -> bool:
	return is_instance_valid(x) and not (x as Gegner)._tot and (x as Gegner).leben > 0.0


func _sammeln(g: Gegner) -> void:
	var ziel := Werte.ANGRIFFS_ZELLE
	if g.position.distance_to(o24.karte.mitte(ziel)) > SAMMEL_FELDER * Werte.ZELLE:
		if g._weg.is_empty() or g._weg[-1] != ziel:
			g._weg = o24.karte.gegner_weg(g.typ, o24.karte.zelle_bei(g.position), ziel)
			g._index = 1
		if g._index < g._weg.size() - 1:
			return
	g.angehalten = HALT_SEK   # am Ziel oder kein Weg dorthin


## An jedem Checkpoint der Myriaden bleiben bis zu `myr_wache` Einheiten; geht er verloren, holen sie ihn zurück.
func _wachen_pflegen() -> void:
	for i in o24.karte.checkpoints.size():
		var da: Array = (wachen.get(i, []) as Array).filter(_lebt)
		var mitte := o24.karte.mitte(o24.karte.checkpoints[i])
		if not o24.karte.cp_feind[i]:
			for g: Gegner in da:
				g.angehalten = 0.0
				g._ziel = i
				g.plane_neu()
			wachen[i] = []
			continue
		for x: Variant in o24.spiel.gegner:
			if da.size() >= int(o24.w("myr_wache")):
				break
			if not _lebt(x) or x == o24.brakk_ziel or da.has(x) or sammler.has(x):
				continue
			var g := x as Gegner
			if g.alle_checkpoints and not g._auf_wall and not g.rolle in OHNE_WACHE and g.position.distance_to(mitte) <= WACHE_FELDER * Werte.ZELLE:
				da.append(g)
				g.trupp.erase(g)   # die Welle wartet nicht auf ihre Wache
				g.trupp = [g]
		for g: Gegner in da:
			g.angehalten = HALT_SEK
		wachen[i] = da
