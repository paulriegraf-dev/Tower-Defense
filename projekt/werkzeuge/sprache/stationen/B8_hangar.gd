extends RefCounted
## Station B8: Hangar des Technoclan mit Testdaten (wie werkzeuge/hangarbilder.gd) – Übersicht, Steckbriefe mit
## Chronik, jedes Erklärfenster, Akten (alle Blätter), die Schau nach einer Runde und der leere Hangar.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const DATEI := "user://nemesis_sprachtour_hangar.json"


func ablauf(tour: Tour) -> void:
	var alt := Nemesis.datei
	Nemesis.datei = DATEI
	tour.ignoriere("^\\d\\d\\.\\d\\d\\.$")   # Datum der Chronik
	var ch: Array = [{"text": "Feldbeförderung: hat Brakks Sprengladung überlebt", "datum": "2026-11-24"},
		{"text": "hat Brakk erledigt – „Brakks Bezwinger“", "datum": "2026-11-26"}]
	for i in 3:
		ch.append({"text": "von Brakk kampfunfähig geschossen (Bergung %d)" % (i + 1), "datum": "2026-11-27"})
		ch.append({"text": "in den Schild geborgen", "datum": "2026-11-27"})
	ch.append({"text": "3. Bergung – Zusatztitel „Unbelehrbar“", "datum": "2026-11-27"})
	ch.append({"text": "hat sich etwas abgeschaut (kampfunfähig geschossen): Doppelblitz", "datum": "2026-11-28"})
	ch.append({"text": "Schwäche gezeigt: fürchtet Feuer (weicht Brandfeldern weit aus)", "datum": "2026-11-29"})
	ch.append({"text": "Rang 3: hat den Lauf ohne Bergung überstanden", "datum": "2026-11-30"})
	ch.append({"text": "fordert Brakk heraus", "datum": "2026-12-01"})
	ch.append({"text": "hat Brakk im Duell geschlagen", "datum": "2026-12-01"})
	var quill := _person(6, "Quill", "Weitblick", "scharfschuetze", 3, {"titel": ["Brakks Bezwinger", "Unbelehrbar", "Herausforderer"],
		"angewohnheit": "tumble", "angewohnheit2": "fern", "vergeltung": "Lichtsäule", "duell": {"abstand": 7.0, "seite": "links", "je_min": 12.0, "wall": true},
		"staerke_bekannt": true, "schwaeche_bekannt": true, "bilanz": {"er": 3, "brakk": 1}, "chronik": ch})
	var vex := _person(1, "Vex", "der Pünktliche", "technogunner", 1)
	var pell := _person(2, "Pell", "der Entschärfer", "technogunner", 2, {"titel": ["Unbelehrbar"], "angewohnheit": "klettern",
		"chronik": [{"text": "Beim Appell: hat auf Befehl 24 die Waffe auf Brakk gerichtet", "datum": "2026-11-20"},
			{"text": "Hauptgefreiter Rho ‚der Rest‘ degradiert – Gefreiter Pell ‚der Entschärfer‘ nimmt seinen Platz in der Liste", "datum": "2026-11-22"}]})
	var kord := _person(3, "Kord", "Falkenauge", "scharfschuetze", 1, {"vergeltung": "Gelring"})
	var zed := _person(4, "Zed", "der Zähe", "plasmawerfer", 3, {"staerke": "flink", "schwaeche": "nachladen", "staerke_bekannt": true, "schwaeche_bekannt": true})
	var taln := _person(5, "Taln", "Befehl ist Befehl", "plasmawerfer", 1)
	var alt_ch: Array = [{"datum": "2026-11-23", "text": "Korporal Brix ‚Aschefuß‘ versetzt", "person": Nemesis.abbild(_person(8, "Brix", "Aschefuß", "plasmawerfer", 3))}]
	_schreiben([vex, pell, kord, zed, taln, quill], alt_ch)
	var h := _hangar(tour)
	await tour.warte(1.0)
	await tour.aufnehmen("uebersicht")
	for n: String in ["Pell", "Zed", "Quill"]:
		_waehle(h, n)
		await tour.warte(2.2)
		await tour.aufnehmen("nah_" + n.to_lower())
		for x: Array in h.tafeln.hilfe_rects.duplicate():
			h._maus = (x[0] as Rect2).get_center()
			await tour.warte(0.1)
			await tour.aufnehmen("hilfe_%s_%s" % [n.to_lower(), str(x[1]).to_lower().replace(" ", "_")])
		h._maus = Vector2(-100, -100)
	for i in h.figuren.size():
		if str(h.figuren[i]["was"]) == "versetzt":
			h.waehle(i)
	await tour.warte(2.2)
	await tour.aufnehmen("nah_versetzt")
	h.akten(true)
	await tour.warte(0.4)
	for i in 8:
		h.tafeln.akten_wahl = i
		await tour.warte(0.1)
		await tour.aufnehmen("akten_%d" % i)
	h.akten(false)
	h.zu()
	await tour.warte(0.2)
	# nach einer Runde: Vex versetzt, Taln ausgeschaltet, Oxa neu, Pell befördert
	alt_ch.append({"datum": "2026-12-02", "text": "Gefreiter Vex ‚der Pünktliche‘ versetzt", "person": Nemesis.abbild(vex)})
	alt_ch.append({"datum": "2026-12-02", "text": "Gefreiter Taln ‚Befehl ist Befehl‘ endgültig ausgeschaltet", "person": Nemesis.abbild(taln)})
	pell["rang"] = 3
	_schreiben([pell, kord, zed, quill, _person(7, "Oxa", "der Wiedergänger", "technogunner", 1)], alt_ch)
	h = _hangar(tour)
	var n := 0
	await tour.warte(0.1)
	while h.schau.laeuft() and n < 6:
		await tour.warte(1.5)
		await tour.aufnehmen("schau_%d" % n)
		n += 1
	h.zu()
	_schreiben([], [])
	h = _hangar(tour)
	await tour.warte(0.5)
	await tour.aufnehmen("leer")
	h.zu()
	for d: String in [DATEI, HangarSchau.datei()]:
		if FileAccess.file_exists(d):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(d))
	Nemesis.datei = alt


func _person(id: int, name: String, beiname: String, art: String, rang: int, mehr: Dictionary = {}) -> Dictionary:
	var p := {"id": id, "name": name, "beiname": beiname, "art": art, "rang": rang, "look": (id * 3) % 10,
		"faehigkeit": str(NemesisFaehigkeiten.JE_ART[art][id % 2]), "staerke": "zaeh", "schwaeche": "feuer", "bilanz": {"er": id % 3, "brakk": (id + 1) % 3},
		"chronik": [{"text": "Feldbeförderung: hat Brakks Sprengladung überlebt", "datum": "2026-11-24"}]}
	p.merge(mehr, true)
	return p


func _schreiben(personen: Array, chronik: Array) -> void:
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "appell_vergeben": true, "personen": personen, "chronik": chronik,
		"gesehen": ["tumble", "fern", "klettern", "sprengen"]}))
	f.close()


func _hangar(tour: Tour) -> Hangar:
	var h := Hangar.new()
	tour.root.add_child(h)
	return h


func _waehle(h: Hangar, name: String) -> void:
	for i in h.figuren.size():
		if str(h.figuren[i]["p"]["name"]) == name:
			h.waehle(i)
