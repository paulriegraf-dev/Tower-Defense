class_name HangarSchau
extends RefCounted
## 02.12. (Block N5, Paul): Was sich seit dem letzten Besuch im Hangar geändert hat, zeigt er einmal: Abgänge werden
## durchgestrichen (Versetzte gehen an den Rand, Ausgeschaltete verlöschen), Neue treten per Beam ein („NEU GESUCHT“),
## Beförderte bekommen ihr Rangabzeichen angeheftet. Die Änderungen ergeben sich aus dem Vergleich von nemesis.json mit dem
## Stand des letzten Besuchs (eigene kleine Datei daneben: nemesis_hangar.json); nemesis.json wird nur gelesen. Gibt es noch
## keinen Stand (erster Besuch), gelten die Aufstiege aus dem Bericht. Klick oder Taste überspringt.

const WARTEN := 0.6                          # erst kommt die Kamera zur Ruhe
const SEK := {"weg": 1.9, "neu": 1.9, "rang": 1.7}
const MARKE := {"weg": 0.45, "neu": 0.85, "rang": 0.5}   # dann fällt der Stempel bzw. sitzt das Abzeichen
const ZURUECK := 1.35                        # ab hier geht die Figur an ihren Platz
const WEG_MAX := 4
const GOLD := Color("ffd27a")
const ROT := Color("ff5a6e")

var hangar: Node = null
var schritte: Array = []                     # je {"art", "f", "text"}
var protokoll: Array = []                    # Prüfung: je {"art", "name", "text"}
var t := -WARTEN
var stempel := {}                            # {"f", "text", "farbe", "t", "strich", "schlicht"} – zeichnet hangar_tafeln.gd


static func datei() -> String:
	return Nemesis.datei.get_basename() + "_hangar.json"


static func _schluessel(p: Dictionary) -> String:
	return "%d:%s" % [int(p.get("id", 0)), str(p.get("name", ""))]   # Nummern werden nach einem Abgang neu vergeben


## Stand des letzten Besuchs: Schlüssel -> Rang; null = noch keiner.
static func stand_lesen() -> Variant:
	if not FileAccess.file_exists(datei()):
		return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(datei()))
	return (d as Dictionary).get("personen", null) if d is Dictionary else null


static func stand_schreiben(personen: Array) -> void:
	if BrakkBossarena.aktiv():
		return
	var aus := {}
	for p: Dictionary in personen:
		aus[_schluessel(p)] = int(p.get("rang", 1))
	var f := FileAccess.open(datei(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"version": 1, "personen": aus}))
		f.close()


## {"neu": [Personen-ID], "rang": {ID: alter Rang}, "weg": [Einträge aus Nemesis.ehemalige()]}
static func aenderungen(personen: Array, ehemalige: Array, stand: Variant, aufstiege: Dictionary) -> Dictionary:
	var neu: Array = []
	var rang := {}
	var weg: Array = []
	if not (stand is Dictionary):
		for p: Dictionary in personen:
			var id := int(p.get("id", -1))
			if aufstiege.has(id) and str(aufstiege[id]).contains("→"):
				rang[id] = maxi(1, int(p["rang"]) - 1)
			elif aufstiege.has(id):
				neu.append(id)
		return {"neu": neu, "rang": rang, "weg": weg}
	var alt: Dictionary = stand
	var da := {}
	for p: Dictionary in personen:
		var k := _schluessel(p)
		da[k] = true
		if not alt.has(k):
			neu.append(int(p["id"]))
		elif int(alt[k]) < int(p["rang"]):
			rang[int(p["id"])] = int(alt[k])
	var fehlt := {}
	for k: String in alt:
		if not da.has(k):
			fehlt[k.get_slice(":", 1)] = true
	for e: Dictionary in ehemalige:
		if fehlt.has(str((e["person"] as Dictionary).get("name", ""))) and weg.size() < WEG_MAX:
			weg.append(e)
	return {"neu": neu, "rang": rang, "weg": weg}


## Schritte aufstellen: zuerst die Abgänge, dann die Neuen, dann die Beförderten. Setzt die Ausgangslage der Figuren.
func einrichten(p_hangar: Node, aend: Dictionary) -> void:
	hangar = p_hangar
	var links := 0
	var rechts := 0
	var weg: Array = (aend["weg"] as Array).filter(func(e: Dictionary) -> bool: return str(e["was"]) == "versetzt")   # sie haben eine feste Seite
	weg.append_array((aend["weg"] as Array).filter(func(e: Dictionary) -> bool: return str(e["was"]) != "versetzt"))
	for e: Dictionary in weg:
		var seite := -1.0 if links <= rechts else 1.0
		var f := {}
		if str(e["was"]) == "versetzt":
			for x: Dictionary in hangar.figuren:
				if str(x["was"]) == "versetzt" and str((x["p"] as Dictionary).get("name", "")) == str((e["person"] as Dictionary).get("name", "")):
					f = x
					seite = signf((f["ort"] as Vector3).x)   # er geht gleich auf dieser Seite an den Rand
		else:
			f = hangar._figur(e["person"] as Dictionary, "ausgeschaltet", str(e["datum"]), 1, Vector3.ZERO)
			hangar.figuren.erase(f)   # steht nicht in der Liste (nicht wählbar) und verschwindet am Ende
			hangar.gaeste.append(f)
		if f.is_empty():
			continue
		var n := links if seite < 0.0 else rechts
		var platz := Vector3(seite * (5.0 + 0.7 * n), 0.0, 2.0 - 1.6 * n)
		if seite < 0.0:
			links += 1
		else:
			rechts += 1
		if str(f["was"]) == "ausgeschaltet":
			f["ort"] = platz
		(f["knoten"] as Node3D).position = platz
		(f["knoten"] as Node3D).scale = Vector3.ONE
		f["ziel"] = platz
		f["ton"] = Color.WHITE
		schritte.append({"art": "weg", "f": f, "text": hangar.tr("DEGRADIERT") if str(e["was"]) == "versetzt" else hangar.tr("AUSGESCHALTET")})
	for f: Dictionary in hangar.figuren:
		if str(f["was"]) == "aktiv" and (aend["neu"] as Array).has(int((f["p"] as Dictionary).get("id", -1))):
			f["auftauchen"] = 0.0
			(f["knoten"] as Node3D).visible = false
			f["neu"] = true
			schritte.append({"art": "neu", "f": f, "text": hangar.tr("NEU GESUCHT")})
	for f: Dictionary in hangar.figuren:
		var id := int((f["p"] as Dictionary).get("id", -1))
		if str(f["was"]) == "aktiv" and (aend["rang"] as Dictionary).has(id):
			var vorher := int(aend["rang"][id])
			(f["winkel"] as Sprite3D).texture = Nemesis.rangwinkel(vorher)
			schritte.append({"art": "rang", "f": f, "text": hangar.tr("Rang %d → %d") % [vorher, int((f["p"] as Dictionary)["rang"])]})


func laeuft() -> bool:
	return not schritte.is_empty()


## Um wen geht es gerade? ({} = keiner)
func figur() -> Dictionary:
	return (schritte[0] as Dictionary)["f"] if laeuft() and t >= 0.0 else {}


func weiter(dt: float) -> void:
	if not laeuft():
		return
	if not stempel.is_empty():
		stempel["t"] = float(stempel["t"]) + dt
	var vorher := t
	t += dt
	if t < 0.0:
		return
	var s: Dictionary = schritte[0]
	var f: Dictionary = s["f"]
	var art := str(s["art"])
	var marke := float(MARKE[art])
	if vorher <= 0.0:
		if art == "neu":
			(f["knoten"] as Node3D).visible = true
			(f["winkel"] as Sprite3D).visible = false
			hangar.beam(f["ort"] as Vector3)
		elif art == "rang":
			f["ziel"] = (f["ort"] as Vector3) + Vector3(0, 0, hangar.SCHRITTE)
	if art == "neu":
		f["auftauchen"] = clampf(t / 0.5, 0.0, 1.0)
		f["weiss"] = clampf(1.0 - (t - 0.3) / 0.45, 0.0, 1.0)
		if vorher < 0.5 and t >= 0.5:
			(f["winkel"] as Sprite3D).visible = true
			f["ziel"] = (f["ort"] as Vector3) + Vector3(0, 0, hangar.SCHRITTE)
	elif art == "rang" and t >= marke:   # das neue Abzeichen fällt von oben und sitzt
		f["winkel_hub"] = 1.3 * (1.0 - UiBewegung.schwer(t - marke))
	if vorher < marke and t >= marke:
		_marke(s)
	if art == "weg" and t >= marke + 0.6:
		if str(f["was"]) == "versetzt":
			_grau(f)
		else:
			f["auftauchen"] = clampf(1.0 - (t - marke - 0.6) / 0.5, 0.0, 1.0)
	if art != "weg" and vorher < ZURUECK and t >= ZURUECK:
		f["ziel"] = f["ort"]
	if t >= float(SEK[art]):
		_fertig(f)
		schritte.pop_front()
		t = 0.0
		stempel = {}


func _marke(s: Dictionary) -> void:
	var f: Dictionary = s["f"]
	var art := str(s["art"])
	protokoll.append({"art": art, "name": str((f["p"] as Dictionary).get("name", "")), "text": str(s["text"])})
	stempel = {"f": f, "text": s["text"], "farbe": GOLD if art == "rang" else ROT, "t": 0.0, "strich": art == "weg", "schlicht": art == "rang"}
	Ton.spiele(hangar, "ui-achievement" if art != "weg" else "hit-boom", -6.0, 0.0, "alert")
	if art == "rang":
		var w: Sprite3D = f["winkel"]
		w.texture = Nemesis.rangwinkel(int((f["p"] as Dictionary)["rang"]))
		w.modulate = GOLD * 1.8
		var tw := w.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_interval(UiBewegung.SCHWER * 0.6)
		tw.tween_callback(func() -> void: hangar.deko.funken(w.global_position, GOLD, 8))
		tw.tween_property(w, "modulate", Color.WHITE, 0.6)


func _grau(f: Dictionary) -> void:
	f["ton"] = hangar.GRAU
	(f["knoten"] as Node3D).scale = Vector3.ONE * hangar.VERSETZT_GROESSE
	f["ziel"] = f["ort"]


## Endzustand einer Figur – auch beim Überspringen.
func _fertig(f: Dictionary) -> void:
	if str(f["was"]) == "ausgeschaltet":
		hangar.gaeste.erase(f)
		(f["knoten"] as Node3D).queue_free()
		return
	if str(f["was"]) == "versetzt":
		_grau(f)
		return
	(f["knoten"] as Node3D).visible = true
	f["ziel"] = f["ort"]
	f["auftauchen"] = 1.0
	f["weiss"] = 0.0
	f["winkel_hub"] = 0.0
	var w: Sprite3D = f["winkel"]
	w.visible = true
	w.texture = Nemesis.rangwinkel(int((f["p"] as Dictionary).get("rang", 1)))


func ueberspringen() -> void:
	for s: Dictionary in schritte:
		_fertig(s["f"] as Dictionary)
	schritte.clear()
	stempel = {}
