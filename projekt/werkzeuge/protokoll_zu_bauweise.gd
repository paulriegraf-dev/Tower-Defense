extends SceneTree
## Macht aus einer aufgezeichneten Partie eine Spielart fürs Balance-Labor.
##   godot --headless --path . -s werkzeuge/protokoll_zu_bauweise.gd -- <partie-*.json> <Pn>
## Schreibt labor/bauweisen/paul/<Pn>.json: Samen, Karte, Anführer, Checkpoints, Basis und je Runde die Züge in
## Protokoll-Reihenfolge (Typ, Feld, Richtung, Truppe, Stufe/Wahl; "t" = Simulationsschritt in der Welle) sowie zum
## Vergleich, wie die Runde damals ausging. Nur Partien ab Protokoll-Version 2 (mit Samen).
## Ein relativer Pfad gilt vom Projektordner aus. Die Partie-Datei wird nur gelesen.

const RICHTUNG := {Vector2i(1, 0): "rechts", Vector2i(0, 1): "unten", Vector2i(-1, 0): "links", Vector2i(0, -1): "oben"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not Nachspiel.ist_spielart(args[1]):
		print("Aufruf: ... -s werkzeuge/protokoll_zu_bauweise.gd -- <partie.json> <Pn, z. B. P1>")
		quit(1)
		return
	var pfad := args[0].replace("\\", "/")
	if not pfad.is_absolute_path():
		pfad = ProjectSettings.globalize_path("res://").path_join(pfad).simplify_path()
	if not FileAccess.file_exists(pfad):
		print("Datei fehlt: ", pfad)
		quit(1)
		return
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	if not (p is Dictionary) or int(p.get("version", 1)) < 2 or not p.has("samen") or not p.has("basis"):
		print("Keine Partie ab Protokoll-Version 2 mit Samen und Basis: ", pfad)
		quit(1)
		return
	var runden: Array = []
	var zahl := 0
	for r: Dictionary in p["runden"]:
		var zuege: Array = []
		for a: Dictionary in r["aktionen"]:
			zuege.append(_zug(a))
		zahl += zuege.size()
		var e: Dictionary = r.get("ergebnis", {})
		var alt := {}
		if not e.is_empty():
			alt = {"ausgang": e.get("ausgang", ""), "leben": int(e.get("leben", 0)), "budget_nachher": int(e.get("budget_nachher", 0))}
		runden.append({"runde": int(r["runde"]), "aktionen": zuege, "aufgezeichnet": alt})
	var d := {"name": "Partie vom %s" % str(p.get("begonnen", "?")).replace("T", " "), "quelle": pfad.get_file(), "samen": int(p["samen"]),
		"karte": str(p.get("karte", "paulland")), "anfuehrer": str(p.get("anfuehrer", "brakk")),
		"checkpoints": p["checkpoints"].map(func(c: Array) -> Array: return [int(c[0]), int(c[1])]),
		"basis": [int(p["basis"][0]), int(p["basis"][1])], "runden": runden}
	var ordner := ProjectSettings.globalize_path(Nachspiel.ORDNER)
	DirAccess.make_dir_recursive_absolute(ordner)
	var ziel := ordner.path_join(args[1] + ".json")
	var f := FileAccess.open(ziel, FileAccess.WRITE)
	f.store_string(_text(d))
	f.close()
	print("%s: %d Runden, %d Züge aus %s → %s" % [args[1], runden.size(), zahl, pfad.get_file(), ziel])
	quit()


## Ganze Zahlen bleiben ganz (JSON liest alles als Kommazahl); Richtungen werden zu Wörtern.
static func _zug(a: Dictionary) -> Dictionary:
	var aus := {"a": str(a["a"])}
	for k: String in ["typ", "art", "modus"]:
		if a.has(k) and str(a[k]) != "":
			aus[k] = str(a[k])
	for k: String in ["x", "y", "sx", "sy", "bx", "by", "x2", "y2", "stufe", "t"]:
		if a.has(k):
			aus[k] = int(a[k])
	if str(a["a"]) == "einheit":
		aus["truppe"] = str(a["typ"])
		aus.erase("typ")
	if a.has("stufe4") and str(a["stufe4"]) != "":
		aus["wahl"] = str(a["stufe4"])   # 7.12. (Paul 7.12., I1): Turm-Stufe-4-Verwandlung
	elif a.has("faehigkeit") and str(a["faehigkeit"]) != "":
		aus["wahl"] = str(a["faehigkeit"])
	elif a.has("wahl2"):
		aus["wahl"] = str(a["wahl2"])   # 29.11. Stufen v2: Karte der Stufe 2
	if a.has("px"):   # Batterie: Lage der Pilotenfabrik
		aus["richtung"] = RICHTUNG.get(Vector2i(int(a["px"]) - int(a["x"]), int(a["py"]) - int(a["y"])), "rechts")
	elif a.has("rx"):
		aus["richtung"] = RICHTUNG.get(Vector2i(int(a["rx"]), int(a["ry"])), "rechts")
	return aus


## Eine Runde je Zeile – die Datei bleibt so lesbar.
static func _text(d: Dictionary) -> String:
	var kopf := d.duplicate()
	kopf.erase("runden")
	var zeilen: PackedStringArray = []
	for r: Dictionary in d["runden"]:
		zeilen.append("\t\t" + JSON.stringify(r, "", false))
	var anfang := JSON.stringify(kopf, "", false)
	return anfang.substr(0, anfang.length() - 1) + ",\n\t\"runden\": [\n" + ",\n".join(zeilen) + "\n\t]}\n"
