class_name BefehlHqGang
extends RefCounted
## Befehl 24 – wer geht auf das Myriaden-HQ (`o24.hqgang`): Ab `vorstoss_start` zweigt jede Jagdwelle einen Teil dorthin
## ab, der Rest jagt Brakk. HQ-Gänger tragen ein Haus-Zeichen, lassen sich von Brakk ablenken (Treffer, Nähe) und füllen
## im Kreis um das HQ den Einnahme-Ring. Trifft Brakk dort jemanden, auch aus der Ferne, hält der Ring an und sinkt.

const MINDESTENS := 2          # so viele je Welle mindestens
const KREIS := 1.6             # Felder um das HQ: wer hier steht, füllt den Ring
const BEREICH := 3.0           # Felder um das HQ: ein Treffer hier stört die Einnahme …
const STOER_SEK := 3.0         # … so lange
const NAH := 4.0               # Felder – kommt Brakk so nah, greifen sie ihn an
const ZORN_SEK := 6.0          # so lange lassen sie nach einem Treffer vom HQ ab
const FARBEN := {"fuellt": Color("ff5a4d"), "haelt": Color("ffd34d"), "sinkt": Color("6ee6a0")}

var o24: Order24
var stand := "sinkt"           # Einnahme-Ring: fuellt, haelt (Gegner im Kreis, Brakk trifft sie), sinkt
var zaehl := {"geschickt": 0, "hoechstens": 0, "einnahmen": 0}
var _zorn := {}                # Einheit -> bis
var _ziele := {}               # Einheit -> {"z", "bis"}: Feld bei Brakk, jede Sekunde neu
var _gestoert_bis := -1.0


func _init(e: Order24) -> void:
	o24 = e


func lebende() -> int:
	var n := 0
	for t: Dictionary in o24.trupps:
		if str(t["modus"]) == "vorstoss":
			n += (t["mitglieder"] as Array).filter(func(x: Variant) -> bool: return Nemesis.lebt(x)).size()
	return n


## Aus der neuen Welle (`neu` ohne Eliten, `gesamt` mit) die HQ-Gänger abzweigen. Zurück: wer weiter Brakk jagt.
func abzweigen(neu: Array, gesamt: int) -> Array:
	if o24.phase() != "vorstoss" or o24.hq_eingenommen or o24.ueberlaeufer.myr_hq_besetzt:
		return neu
	var n := maxi(MINDESTENS, roundi(gesamt * o24.wf("hq_anteil") / 100.0))
	n = mini(mini(n, neu.size()), int(o24.w("hq_max")) - lebende())
	if n <= 0:
		return neu
	var hq := neu.slice(0, n)
	for e: Einheit in hq:
		BefehlWegweiser.marke(e, "hq")
	o24._neuer_trupp(hq, "vorstoss")
	zaehl["geschickt"] = int(zaehl["geschickt"]) + n
	zaehl["hoechstens"] = maxi(int(zaehl["hoechstens"]), lebende())
	print("ORDER24 %d von %d gehen zum Myriaden-HQ" % [n, gesamt])
	return neu.slice(n)


## Wohin läuft ein HQ-Gänger: zum HQ, gereizt zu Brakk.
func ziel(e: Einheit) -> Vector2i:
	var k: Kommandant = o24.spiel.kommandant
	var id := e.get_instance_id()
	if k == null or k.gefallen \
			or (o24.zeit >= float(_zorn.get(id, -1.0)) and e.position.distance_to(k.position) > NAH * Werte.ZELLE):
		return Werte.ANGRIFFS_ZELLE
	var s: Dictionary = _ziele.get(id, {})
	if s.is_empty() or o24.zeit >= float(s["bis"]):
		s = {"z": o24._erreichbar_nahe(o24.karte.zelle_bei(k.position), o24.karte.zelle_bei(e.position)), "bis": o24.zeit + 1.0}
		_ziele[id] = s
	return s["z"]


## Brakk hat eine Truppe getroffen.
func getroffen(e: Einheit) -> void:
	if o24.phase() != "vorstoss":
		return
	_zorn[e.get_instance_id()] = o24.zeit + ZORN_SEK
	if e.position.distance_to(o24.karte.mitte(Werte.ANGRIFFS_ZELLE)) <= BEREICH * Werte.ZELLE:
		_gestoert_bis = o24.zeit + STOER_SEK


## Füllt bzw. senkt den Ring. true = das HQ ist gefallen.
func einnahme(echt: float, da: int) -> bool:
	var tempo := 1.0 / maxf(1.0, o24.wf("vorstoss_sek"))
	if o24.geheim:
		if not o24.myr_fabriken.is_empty():
			tempo /= maxf(1.0, o24.wf("myr_fabrik_leben_mal"))   # mit den Fabriken fällt das HQ deutlich später
		if da > 0 and o24.ueberlaeufer.gegenangriff.am_hq():
			stand = "haelt"   # erst die Myriaden am HQ, dann der Ring
			return false
	if da == 0 or o24.zeit < _gestoert_bis:
		stand = "sinkt" if da == 0 else "haelt"
		o24.vorstoss_anteil = maxf(0.0, o24.vorstoss_anteil - echt * tempo * o24.wf("vorstoss_rueckgang"))
		return false
	stand = "fuellt"
	var k: Kommandant = o24.spiel.kommandant
	if k != null and not k.gefallen and k.position.distance_to(o24.karte.mitte(Werte.ANGRIFFS_ZELLE)) <= Order24.VORSTOSS_BRAKK_NAH * Werte.ZELLE:
		tempo *= Order24.VORSTOSS_BRAKK_TEMPO   # Brakk am HQ drosselt die Einnahme
	o24.vorstoss_anteil = minf(1.0, o24.vorstoss_anteil + echt * tempo)
	if o24.vorstoss_anteil < 1.0:
		return false
	zaehl["einnahmen"] = int(zaehl["einnahmen"]) + 1
	return true


## Das HQ ist gefallen: alle jagen wieder Brakk.
func aufloesen() -> void:
	for t: Dictionary in o24.trupps:
		if str(t["modus"]) != "vorstoss":
			continue
		t["modus"] = "jagd"
		t["gesehen"] = o24.zeit
		for e: Variant in t["mitglieder"]:
			if is_instance_valid(e) and (e as Node).has_node("Marke"):
				(e as Node).get_node("Marke").queue_free()


func farbe() -> Color:
	return FARBEN[stand]


## HUD: Balken der Einnahme, dazu ein Pfeil am Bildrand zum HQ. Zurück: die nächste freie Zeile.
func male(bild: Control, g: Vector2, ego: EgoModus, x: float, y: float) -> float:
	if not o24.einnahme_sichtbar():
		return y
	var Stil := preload("res://scripts/ui/ui_stil.gd")
	var f := farbe()
	var text: String = {"fuellt": Sprache.t("Myriaden-HQ wird eingenommen: %d %%"), "haelt": Sprache.t("Einnahme angehalten: %d %%"),
		"sinkt": Sprache.t("Myriaden-HQ frei, Einnahme sinkt: %d %%")}[stand]
	var r := Rect2(x - 150.0, y + 10.0, 300.0, 10.0)
	Stil.schreibe_mittig(bild, Vector2(x, y), text % floori(100.0 * o24.vorstoss_anteil), 16, f)
	bild.draw_rect(r, Color(0.04, 0.05, 0.08, 0.8))
	bild.draw_rect(Rect2(r.position, Vector2(r.size.x * o24.vorstoss_anteil, r.size.y)), f)
	bild.draw_rect(r, f, false, 1.5)
	var hq := o24.karte.mitte(Werte.ANGRIFFS_ZELLE)
	if not ego.anzeige.holo._im_bild(hq):
		ego.anzeige.holo.randpfeil(g, hq, f, 1.7)
	return y + 34.0
