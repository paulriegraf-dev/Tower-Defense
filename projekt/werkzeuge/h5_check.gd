extends SceneTree
## H5 (Block H, nur Prüfung, headless): Herausforderer im Boss-Blatt, Atem-Bilder im Stehen, Lauf-Bilder beim Vortreten,
## Requisiten im Raum. Schreibt nur user://nemesis_h5_test.json (danach gelöscht).

const DATEI := "user://nemesis_h5_test.json"
var fehler := 0


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler += 1


func _initialize() -> void:
	Nemesis.datei = DATEI
	Werte.grafik_neu = OS.get_cmdline_user_args().has("neu")
	print("Grafik: ", "neu" if Werte.grafik_neu else "klassisch")
	var personen := [
		{"id": 1, "art": "technogunner", "rang": 2, "name": "Pell", "beiname": "", "look": 3, "bilanz": {"er": 1, "brakk": 0}, "chronik": []},
		{"id": 2, "art": "scharfschuetze", "rang": 4, "name": "Kord", "beiname": "", "look": 6, "titel": [Nemesis.TITEL_HERAUSFORDERER], "bilanz": {"er": 3, "brakk": 1}, "chronik": []},
	]
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "appell_vergeben": true, "personen": personen, "chronik": []}))
	f.close()
	var h := Hangar.new()
	root.add_child(h)
	await process_frame
	var pell: Dictionary = {}
	var kord: Dictionary = {}
	for x: Dictionary in h.figuren:
		if str(x["p"]["name"]) == "Pell":
			pell = x
		elif str(x["p"]["name"]) == "Kord":
			kord = x
	pruefe(not pell.is_empty() and not kord.is_empty(), "beide Figuren im Hangar")
	var boss := load(NemesisBossScharf.BLATT) as Texture2D
	pruefe((kord["blatt"] as Texture2D).get_size() == boss.get_size(), "Herausforderer Kord trägt das Boss-Blatt (%s)" % str((kord["blatt"] as Texture2D).get_size()))
	pruefe((pell["blatt"] as Texture2D).get_size() != boss.get_size(), "Pell (ohne Titel) trägt das Truppenblatt")
	pruefe(kord["stehen"] != null and (pell["stehen"] != null) == Werte.grafik_neu, "Atem-Bilder: Boss immer, Truppe in der neuen Grafik")
	# Stehen: Bilder wechseln
	var gesehen := {}
	for i in 90:
		await process_frame
		gesehen[(pell["sprite"] as Sprite3D).region_rect.position.x] = true
	pruefe(_steht(pell) and gesehen.size() >= 4, "im Stehen %d verschiedene Atem-Bilder" % gesehen.size())
	# Vortreten: Lauf-Zeile, danach wieder Stehen
	h.waehle(h.figuren.find(pell))
	var lauf := {}
	var zeile1 := false
	for i in 30:
		await process_frame
		var s: Sprite3D = pell["sprite"]
		if s.texture == pell["blatt"] and int(s.region_rect.position.y) == int(pell["zelle"]):
			zeile1 = true
			lauf[s.region_rect.position.x] = true
	pruefe(zeile1 and lauf.size() >= 4, "beim Vortreten %d Lauf-Bilder (Zeile 1)" % lauf.size())
	for i in 60:
		await process_frame
	var k: Node3D = pell["knoten"]
	pruefe(k.position.distance_to(pell["ziel"]) < 0.01 and _steht(pell), "vorn angekommen, steht wieder (atmet)")
	var requisiten := 0
	for n: Node in h._welt.get_children():
		if n is Sprite3D:
			requisiten += 1
	pruefe(requisiten == 11, "11 Requisiten im Raum (%d)" % requisiten)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DATEI))
	print("H5 CHECK %s" % ("OK" if fehler == 0 else "FEHLER (%d)" % fehler))
	quit()


func _steht(f: Dictionary) -> bool:
	var s: Sprite3D = f["sprite"]
	return int(s.region_rect.position.y) == 0 and (s.texture == f["stehen"] if f["stehen"] != null else s.texture == f["blatt"])
