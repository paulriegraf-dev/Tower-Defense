class_name BefehlFunk
extends RefCounted
## Befehl 24 – Funk zwischen Sonde 7 und Brakk (`o24.funkwerk`): kurze Wortwechsel, in drei Stufen der Ungeduld nach
## Spielzeit. Fast jeder gehört zu einem Anlass (Welle abgewehrt, Fabrik gesprengt, Boss bereit …) und kommt wenige
## Sekunden danach oder gar nicht; dazwischen selten einer ohne Anlass. Beim Start einer Welle gibt Sonde 7 ihrer Truppe
## einen Befehl. Alles läuft in einem kleinen Fenster am linken Rand von selbst. Ein Kampf verhindert nur den Beginn: Ein
## offenes Fenster bleibt seine Lesezeit stehen (21.12., Paul: Schießen darf es nicht wegklicken). Dazu Brakks Satz beim Musikwechsel.
## Die Zeilen stehen in befehl24_funkzeilen.gd.

const STUFE_2_AB := 300.0         # Spielzeit: ab hier gereizt …
const STUFE_3_AB := 600.0         # … und ab hier ungeduldig
const TREFFER_SEK := 5.0          # ohne Anlass: so lange kein Treffer zwischen Brakk und dem Technoclan
const TAKT := 0.2
const SCHWER_AB := 0.3            # Anteil Leben: darunter ist Brakk schwer getroffen …
const SCHWER_WIEDER := 0.5        # … und erst darüber zählt das nächste Mal
const KETTE_AB := 3               # so viele Stellungen und Türme gehen mit der Fabrik hoch: Kettenreaktion
## Vorrang der Anlässe (klein = wichtiger). Es wartet immer nur einer; ein gleich wichtiger oder wichtigerer ersetzt ihn.
const RANG := {
	"boss_bereit": 0, "boss_bereit_sonde": 0,
	"boss_besiegt": 1, "boss_geflohen": 1, "boss_sonde": 1, "boss_knapp": 1,
	"ueberlaeufer": 2, "gegenangriff": 2, "front": 2, "geschuetze": 2, "hq_verloren": 3, "hq_zurueck": 3, "hq_weg": 4,
	"kette": 5, "gesprengt": 5, "zerstoert": 6, "sabotiert": 7,
	"benannt_aus": 8, "benannt_geborgen": 8, "elite_aus": 9, "elite_geborgen": 9,
	"pilot": 10, "schwer": 11, "medkit": 12,
	"welle_sturm": 13, "welle_zange": 13, "welle_feuerschutz": 13, "welle_hinterhalt": 13,
}

var o24: Order24
var protokoll: Array = []         # Prüfung: {"was": "start"|"abbruch"|"ende"|"befehl"|"anlass"|"verfallen", "bei", "pool", "nr"}
var fenster: Verrat24 = null
var _art := ""                    # was gerade läuft: "leerlauf", "anlass" oder "befehl"
var _boss_zeile := false          # „Boss bereit“ läuft: kommt auch unter Beschuss und in der Ansage, bis die Kuppel sich schließt
var _letzter := -INF              # Beginn des letzten Wortwechsels
var _treffer := -INF              # letzter Treffer in einer der beiden Richtungen
var _welle_befehl := -9           # Nummer der letzten Welle mit Befehl
var _gesagt := {}                 # "Anlass:Nummer" -> true
var _offen := {}                  # der wartende Anlass: {"art", "bei", "name"} ({} = keiner)
var _stand := {}                  # Zählerstände der Ereignisse
var _wellen := {}                 # laufende Wellen: Nummer -> {"taktik", "ids"}
var _liegend := {}                # Einheit-ID -> Person, die gerade kampfunfähig liegt
var _elite_nr := 0
var _schwer := false
var _bereit := false
var _siege := 0                   # gewonnene Duelle
var _boss_ende := {}              # Duell gewonnen, der Platz ist noch zu: {"knapp": bool}
var _ring := 0.0                  # so voll war der Einnahme-Ring
var _takt := 0.0
var musik_saetze := true         # Brakks Sätze zum Musikwechsel (Prüfskripte schalten sie ab)
var _brakk_warte: Array = []      # Brakks Sätze zum Musikwechsel, die noch kommen (nach dem Funkklick)
var _brakk_ab := 0.0


func _init(p_o24: Order24) -> void:
	o24 = p_o24


## Schaden zwischen Brakk und dem Technoclan.
func treffer() -> void:
	_treffer = o24.zeit


func laeuft() -> bool:
	return fenster != null


## Je Bild (echte Sekunden).
func weiter(echt: float) -> void:
	_takt -= echt
	if _takt > 0.0:
		return
	_takt = TAKT
	_ereignisse()
	if fenster != null:
		if _art == "brakk":
			if _hart_gesperrt():
				abbrechen()
			return
		if gesperrt(_boss_zeile):   # 21.12. Paul: nicht mehr bei Kampf/Treffern – das Fenster bleibt seine Lesezeit stehen
			abbrechen()
		return
	if not musik_saetze:
		_brakk_warte.clear()
	if not _brakk_warte.is_empty() and o24.zeit >= _brakk_ab and not _hart_gesperrt() and o24.funk == null:
		_letzter = o24.zeit
		_zeige("brakk", [[BefehlFunkzeilen.B, str(_brakk_warte.pop_front())]])   # sprache: fest
		return
	var boss := str(_offen.get("art", "")).begins_with("boss_bereit")
	if gesperrt(boss) or _banner():
		return
	var seit := o24.zeit - _letzter
	if seit < o24.wf("funk_mindest"):
		return
	var wahl := {}
	if not _offen.is_empty():
		if o24.zeit - float(_offen["bei"]) < o24.wf("funk_reaktion_ab") or (not boss and kampf(true)):
			return
		wahl = _aus(str(_offen["art"]))
		wahl["name"] = _offen["name"]
		_offen = {}
	elif seit >= o24.wf("funk_abstand") and not kampf():
		wahl = _leerlauf()
	if wahl.has("pool"):
		_starten(wahl)


func _starten(wahl: Dictionary) -> void:
	_letzter = o24.zeit
	_gesagt["%s:%d" % [wahl["pool"], wahl["nr"]]] = true
	protokoll.append({"was": "start", "bei": o24.zeit, "pool": wahl["pool"], "nr": wahl["nr"]})
	var name := str(wahl.get("name", ""))
	_zeige("anlass" if wahl.has("name") else "leerlauf", (wahl["zeilen"] as Array).map(func(z: Array) -> Array:
		return [z[0], Sprache.t(str(z[1])) % name if str(z[1]).contains("%s") else z[1]]), str(wahl["pool"]).begins_with("boss_bereit"))


## Eine Welle zieht los: Sie zählt ab jetzt als laufend; höchstens jede zweite bekommt einen Befehl über Funk.
func welle(taktik: String, nr: int) -> void:
	var ids: Array = []
	for t: Dictionary in o24.trupps:
		if int(t.get("welle", -1)) == nr:
			ids.append_array(t["ids"] as Array)
	if not ids.is_empty():
		_wellen[nr] = {"taktik": taktik, "ids": ids}
	if not BefehlFunkzeilen.BEFEHLE.has(taktik) or nr - _welle_befehl < 2 or fenster != null or kampf() or gesperrt():
		return
	_welle_befehl = nr
	protokoll.append({"was": "befehl", "bei": o24.zeit, "pool": taktik, "nr": nr})
	_zeige("befehl", [[BefehlFunkzeilen.S, str((BefehlFunkzeilen.BEFEHLE[taktik] as Array).pick_random())]])


## Boss, Szene, anderer Funkspruch oder Ende des Laufs: kein Funk. `boss`: „Boss bereit“ darf auch in die Ansage hinein.
func gesperrt(boss: bool = false) -> bool:
	return o24.vorbei or o24.arena != null or o24.verrat != null or o24.funk != null or o24.szene_laeuft() or (o24.herausforderer.sperrt() if boss else _boss())


## Szene, Verrat, Ende oder Bossarena: auch Brakks Musiksatz kommt dann nicht (ein Boss dagegen hält ihn nicht auf).
func _hart_gesperrt() -> bool:
	return o24.vorbei or o24.arena != null or o24.verrat != null or o24.szene_laeuft()


## 21.12. (Paul): Die Musik wechselt – Brakk dreht kurz an seiner Ausrüstung und sagt es dazu. Erst der Funkklick, dann der
## Satz im Fenster am Rand; er kommt auch im Kampf und im Duell. `art`: Schlüssel aus BefehlFunkzeilen.MUSIK.
func brakk_musik(art: String) -> void:
	var liste: Array = BefehlFunkzeilen.MUSIK.get(art, [])
	if not musik_saetze or liste.is_empty() or o24.vorbei or o24.arena != null:
		return   # eine laufende Szene (Bossauftritt) hält ihn nur auf – er kommt danach
	_brakk_warte = [liste.pick_random()]   # nur der neueste zählt
	_brakk_ab = o24.zeit + 0.5
	protokoll.append({"was": "musik", "bei": o24.zeit, "pool": art, "nr": 0})
	Ton.spiele(o24.spiel, "funkspruch")   # Funkklick vorweg


func _boss() -> bool:
	return o24.herausforderer != null and (o24.herausforderer.laeuft() or o24.herausforderer.sperrt())


## Technoclan in der Nähe oder vor Kurzem ein Treffer. `anlass`: die kürzere Ruhe für Reaktionen.
func kampf(anlass: bool = false) -> bool:
	var k: Kommandant = o24.spiel.kommandant
	if k == null or k.gefallen or o24.zeit - _treffer < (o24.wf("funk_reaktion_treffer") if anlass else TREFFER_SEK):
		return true
	var weit := o24.wf("funk_reaktion_felder" if anlass else "funk_ruhe_felder") * Werte.ZELLE
	for e: Einheit in o24._truppen():
		if not e.kampfunfaehig and e.position.distance_to(k.position) < weit:
			return true
	return false


func _banner() -> bool:
	return not o24.tafeln.aktuell.is_empty() or not o24.tafeln.warten.is_empty() or o24.phase() == "flucht"


func abbrechen() -> void:
	if fenster == null:
		return
	protokoll.append({"was": "abbruch", "bei": o24.zeit, "pool": _art, "nr": 0})
	_zu()


# ------------------------------------------------------------------ Was gesagt wird

func stufe() -> int:
	return 0 if o24.zeit < STUFE_2_AB else (1 if o24.zeit < STUFE_3_AB else 2)


## Ein Wortwechsel ohne Anlass. Steht die Ansage des Herausforderers bevor, hebt der Funk sich dafür auf.
func _leerlauf() -> Dictionary:
	if o24.geheim:
		return _aus("ueberlaeufer")   # sprache: fest
	var plan := o24.herausforderer.plan
	if plan.bereit or plan.bereit_ab() - o24.zeit < o24.wf("funk_abstand") * 0.5:
		return {}
	return _aus("leerlauf")   # sprache: fest


## Ein noch nicht gesagter Wortwechsel des Anlasses, der zur Stufe passt; {} = alle gesagt.
func _aus(pool: String) -> Dictionary:
	var liste: Array = BefehlFunkzeilen.ANLAESSE[pool]
	var st := str(stufe() + 1)
	var frei := range(liste.size()).filter(func(i: int) -> bool: return str(liste[i][0]).contains(st) and not _gesagt.has("%s:%d" % [pool, i]))
	if frei.is_empty():
		return {}
	var nr: int = frei.pick_random()
	return {"pool": pool, "nr": nr, "zeilen": liste[nr][1]}


# ------------------------------------------------------------------ Anlässe

## Etwas ist geschehen. `name`: um wen es geht.
func melde(art: String, name: String = "") -> void:
	protokoll.append({"was": "anlass", "bei": o24.zeit, "pool": art, "nr": 0})
	if _offen.is_empty() or int(RANG[art]) <= int(RANG[_offen["art"]]):
		_offen = {"art": art, "bei": o24.zeit, "name": name}


## Was ist seit dem letzten Mal geschehen?
func _ereignisse() -> void:
	if not _offen.is_empty() and o24.zeit - float(_offen["bei"]) > o24.wf("funk_reaktion_sek"):
		protokoll.append({"was": "verfallen", "bei": o24.zeit, "pool": _offen["art"], "nr": 0})
		_offen = {}
	_brakks_lage()
	_wellen_pruefen()
	_personen_pruefen()
	_zaehler()
	_boss_pruefen()


func _zaehler() -> void:
	var neu := {
		"sabotiert": int(o24.sabotage["sabotiert"]),
		"gesprengt": int(o24.sabotage["explosionen"]),
		"zerstoert": int(o24.sabotage["fabriken"]) - int(o24.sabotage["explosionen"]),
		"pilot": int(o24.sabotage["pilot"]),
		"hq_weg": int(o24.hqgang.zaehl["geschickt"]),
		"hq_verloren": int(o24.hq_eingenommen or o24.ueberlaeufer.myr_hq_besetzt),
		"ueberlaeufer": int(o24.geheim and o24.funk == null),
		"medkit": o24.nemesis._medkit_zeit,
	}
	for art: String in neu:
		if neu[art] > _stand.get(art, neu[art]):
			melde("kette" if art == "gesprengt" and o24.ueberlast.letzte_kette >= KETTE_AB else art)
	# zurück: das besetzte HQ ist wieder frei, oder eine weit gefüllte Einnahme fiel auf 0
	_ring = 0.0 if _boss() or int(neu["hq_verloren"]) > 0 else maxf(_ring, o24.vorstoss_anteil)
	if int(neu["hq_verloren"]) < int(_stand.get("hq_verloren", 0)) or (_ring >= 0.3 and o24.vorstoss_anteil <= 0.0):
		melde("hq_zurueck")
		_ring = 0.0
	_stand = neu


func _brakks_lage() -> void:
	var k: Kommandant = o24.spiel.kommandant
	if k == null or k.gefallen:
		return
	var anteil := k.leben / maxf(1.0, k.max_leben)
	if not _schwer and anteil < SCHWER_AB:
		_schwer = true
		melde("schwer")
	elif anteil > SCHWER_WIEDER:
		_schwer = false


## Eine Welle ist abgewehrt, wenn keiner von ihr mehr kämpft. Vor einem Boss gehen die Jäger heim: das zählt nicht.
func _wellen_pruefen() -> void:
	if _boss() or o24.herausforderer.plan.bereit:
		_wellen.clear()
		return
	for nr: int in _wellen.keys():
		var w: Dictionary = _wellen[nr]
		w["ids"] = (w["ids"] as Array).filter(func(id: int) -> bool: return Nemesis.lebt(instance_from_id(id)))
		if (w["ids"] as Array).is_empty():
			_wellen.erase(nr)
			if RANG.has("welle_" + str(w["taktik"])):
				melde("welle_" + str(w["taktik"]))


## Elite und Benannte: zu Boden gegangen, geborgen oder endgültig ausgeschaltet. Der Boss zählt hier nicht. Von einer
## namenlosen Elite wird nur eines von beidem erzählt, abwechselnd.
func _personen_pruefen() -> void:
	var jetzt := {}
	for e: Dictionary in o24.nemesis.kampfunfaehig:
		if is_instance_valid(e["einheit"]):
			jetzt[(e["einheit"] as Einheit).get_instance_id()] = e["person"]
	var still := _boss()
	for id: int in jetzt:
		if not _liegend.has(id) and not still and not Nemesis.benannt(jetzt[id]):
			_elite_nr += 1
			if _elite_nr % 2 == 1:
				melde("elite_aus")
	for id: int in _liegend:
		if jetzt.has(id) or still:
			continue
		var p: Dictionary = _liegend[id]
		if Nemesis.benannt(p):
			var weg: bool = o24.nemesis.ausgeschaltet.any(func(q: Dictionary) -> bool: return is_same(p, q))
			melde("benannt_aus" if weg else "benannt_geborgen", Nemesis.anzeige_name(p))
		elif _elite_nr % 2 == 0:
			melde("elite_geborgen")
	_liegend = jetzt


## Vor dem Boss: wer kommt. Danach, sobald er geborgen oder ausgeschaltet und der Platz wieder offen ist: wie es ausging.
func _boss_pruefen() -> void:
	var h := o24.herausforderer
	var bereit := h.plan.bereit
	if bereit and not _bereit and not h.vorgemerkt.is_empty():
		melde("boss_bereit_sonde" if bool(h.vorgemerkt.get("sonde", false)) else "boss_bereit", Nemesis.anzeige_name(h.vorgemerkt))
	_bereit = bereit
	var siege := h.ergebnisse.filter(func(x: Array) -> bool: return str(x[1]) == "vertrieben").size()
	if siege > _siege:
		var k: Kommandant = o24.spiel.kommandant
		_boss_ende = {"knapp": k != null and k.leben < k.max_leben * SCHWER_AB}
	_siege = siege
	if _boss_ende.is_empty() or _boss():
		return
	var p := h.vorher
	var art := "boss_geflohen"   # sprache: fest
	if bool(p.get("sonde", false)):
		art = "boss_sonde"   # sprache: fest
	elif bool(_boss_ende["knapp"]):
		art = "boss_knapp"   # sprache: fest
	elif o24.nemesis.ausgeschaltet.any(func(q: Dictionary) -> bool: return is_same(p, q)):
		art = "boss_besiegt"   # sprache: fest
	melde(art, Nemesis.anzeige_name(p))
	_boss_ende = {}


# ------------------------------------------------------------------ Das Fenster

func _zeige(art: String, gesagtes: Array, boss: bool = false) -> void:
	_art = art
	_boss_zeile = boss
	if o24.spiel.ego == null:
		return   # nur in Brakks Sicht, wie die übrigen Funksprüche
	fenster = Verrat24.new()
	fenster.sperrt = false
	fenster.lage = "rand"   # sprache: fest
	fenster.zeilen = gesagtes.map(func(z: Array) -> Array: return [z[0], z[1], ""])
	fenster.fertig.connect(func() -> void:
		protokoll.append({"was": "ende", "bei": o24.zeit, "pool": _art, "nr": 0})
		_zu())
	o24.add_child(fenster)
	fenster.process_mode = Node.PROCESS_MODE_PAUSABLE
	if art != "brakk":   # Brakks Musiksatz hat seinen Funkklick schon (brakk_musik)
		Ton.spiele(o24.spiel, "funkrauschen", 0.0, 0.0, "funkspruch")


func _zu() -> void:
	if fenster != null and is_instance_valid(fenster):
		fenster.queue_free()
	fenster = null
