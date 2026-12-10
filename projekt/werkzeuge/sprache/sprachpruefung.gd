extends SceneTree
## Sprachprüfung (Fahrplan Abschnitt 6.1): sammelt alle Spieltext-Schlüssel im Code und vergleicht sie mit den
## PO-Dateien in sprache/en/. Ohne Spielstart.
##
##   godot --headless --path . -s werkzeuge/sprache/sprachpruefung.gd [-- B3]
##
## Mit Blocknamen nur die Dateien dieses Blocks aus sprache/ZUTEILUNG.md und seine PO-Datei. Endet mit Fehlercode 1,
## wenn es Fehler gibt (2 bei falschem Aufruf). Listen:
##   FEHLER    Schlüssel ohne Übersetzung, Platzhalter ungleich, doppelte Schlüssel mit verschiedener Übersetzung,
##             verbotene Zeichen, kaputte PO-Datei
##   ZU BREIT  englischer Text in der Spielschrift (VT323 / Holo) breiter als der deutsche
##   NACKT     Zeichenketten, die wie Anzeigetext aussehen und nicht angeschlossen sind (Zeile mit „# sprache: fest“
##             zählt nicht); „Baustein“ = Teil eines zusammengesetzten tr()-Arguments
##   VERWAIST  PO-Einträge, deren deutscher Text nirgends mehr im Code oder in den Karten steht

const D := preload("res://werkzeuge/sprache/sprachdaten.gd")
const Stil := preload("res://scripts/ui/ui_stil.gd")

## Zeichen, die in englischen Texten verboten sind (fehlen in der Holo-Schrift oder sind keine geraden Anführungszeichen).
const VERBOTEN := ["—", "&", "”", "“", "„", "‘", "’", "<", ">", "#", "@", "€"]
## Klammern nur so oft wie im Deutschen (Tastenhinweise wie [I]).
const KLAMMERN := ["[", "]"]

var block := ""
var _fertig := false
var _fehler: PackedStringArray = []


func _process(_dt: float) -> bool:
	if _fertig:
		return true
	_fertig = true
	root.size = Vector2i(1920, 1080)   # headless ist das Fenster 64×64; gemessen wird wie am PC in 1080p
	var a := OS.get_cmdline_user_args()
	block = a[0].to_upper() if a.size() > 0 else ""
	var code: Variant = _pruefe()
	quit(code if code is int else 1)   # Laufzeitfehler im Werkzeug zählen als Fehler
	return true


func _pruefe() -> int:
	var zt := D.zuteilung()
	var alle_dateien := D.alle_skripte()
	var dateien: Array[String] = alle_dateien
	var po_eigen := ""
	var mit_karten := true
	if block != "":
		if not zt.has(block):
			printerr("Unbekannter Block „%s“. Bekannt: %s" % [block, ", ".join(PackedStringArray(zt.keys()))])
			return 2
		dateien = D.block_dateien(block, zt)
		po_eigen = str(zt[block]["po"])
		mit_karten = bool(zt[block]["karten"])
	var helfer := D.uebersetzer_namen(alle_dateien)

	# --- Code durchsuchen
	var schluessel := {}      # "ctx|id" -> {"ctx", "id", "plural", "orte": []}
	var alle_literale := {}   # jeder Text im ganzen Projekt (für „verwaist“)
	var nackt := {}           # Datei -> Array von Zeilen
	var im_block := {}
	for d in dateien:
		im_block[d] = true
	for d in alle_dateien:
		var funde := D.scanne(d, helfer)
		for f: Dictionary in funde:
			alle_literale[str(f["text"])] = true
		if not im_block.has(d):
			continue
		for f: Dictionary in funde:
			var art := str(f["art"])
			var ort := "%s:%d" % [d.trim_prefix("res://"), int(f["zeile"])]
			if art == "schluessel" or art == "tabelle":
				_merke(schluessel, str(f["ctx"]), str(f["text"]), str(f["plural"]), ort)
			elif art == "nackt" or art == "baustein":
				if not nackt.has(d):
					nackt[d] = []
				(nackt[d] as Array).append("%5d  %s%s" % [int(f["zeile"]), _zeige(str(f["text"])), "   (Baustein in %s)" % f["aufruf"] if art == "baustein" else ""])
	for k: Dictionary in D.karten_texte():
		alle_literale[str(k["text"])] = true
		if mit_karten:
			_merke(schluessel, "", str(k["text"]), "", str(k["datei"]).trim_prefix("res://"))

	# --- PO-Dateien
	var po := D.alle_po()
	var uebers := {}   # "ctx|id" -> Array von [datei, eintrag]
	for datei: String in po:
		var p: Dictionary = po[datei]
		var eigen := po_eigen == "" or datei == po_eigen
		if eigen:
			for f: String in p["fehler"]:
				_fehler.append("PO-Datei kaputt: " + f)
			var kopf := str(p["kopf"])
			for zeile in ["Language: en", "Content-Type: text/plain; charset=UTF-8", "Plural-Forms: nplurals=2; plural=(n != 1);"]:
				if not kopf.contains(zeile):
					_fehler.append("PO-Kopf ohne „%s“: sprache/en/%s" % [zeile, datei])
			if not load(D.PO_ORDNER.path_join(datei)) is Translation:
				_fehler.append("Godot lädt die PO-Datei nicht: sprache/en/" + datei)
		for e: Dictionary in p["eintraege"]:
			var k := D.schluessel(str(e["ctx"]), str(e["id"]))
			if not uebers.has(k):
				uebers[k] = []
			(uebers[k] as Array).append([datei, e])
			if eigen:
				_pruefe_eintrag(datei, e)
	if po_eigen != "" and not po.has(po_eigen):
		print("Hinweis: sprache/en/%s gibt es noch nicht." % po_eigen)

	# --- Schlüssel ohne Übersetzung
	var uebersetzt := 0
	var ohne: PackedStringArray = []
	for k: String in schluessel:
		var s: Dictionary = schluessel[k]
		if _hat_uebersetzung(uebers.get(k, []), str(s["plural"]) != ""):
			uebersetzt += 1
		else:
			ohne.append("ohne Übersetzung: %s  %s%s" % [(s["orte"] as Array)[0], _zeige(str(s["id"])), "  [Kontext %s]" % s["ctx"] if str(s["ctx"]) != "" else ""])
	ohne.sort()
	_fehler.append_array(ohne)

	# --- doppelte Schlüssel
	for k: String in uebers:
		var liste: Array = uebers[k]
		if liste.size() < 2:
			continue
		var beteiligt := po_eigen == ""
		var erste: Array = liste[0][1]["str"]
		var gleich := true
		for paar: Array in liste:
			if str(paar[0]) == po_eigen:
				beteiligt = true
			if paar[1]["str"] != erste:
				gleich = false
		if beteiligt and not gleich:
			var wo := PackedStringArray()
			for paar: Array in liste:
				wo.append("%s:%d → %s" % [paar[0], int(paar[1]["zeile"]), _zeige(" | ".join(PackedStringArray(paar[1]["str"])))])
			_fehler.append("doppelt, verschieden übersetzt: %s  (%s)" % [_zeige(k), "; ".join(wo)])

	# --- zu breit
	var breit: PackedStringArray = []
	var geprueft := {}
	for k: String in uebers:
		for paar: Array in uebers[k]:
			var e: Dictionary = paar[1]
			if not (schluessel.has(k) or str(paar[0]) == po_eigen or po_eigen == "") or geprueft.has(k):
				continue
			geprueft[k] = true
			var paare := [[str(e["id"]), str((e["str"] as Array)[0]) if (e["str"] as Array).size() > 0 else ""]]
			if str(e["plural"]) != "" and (e["str"] as Array).size() > 1:
				paare.append([str(e["plural"]), str(e["str"][1])])
			for de_en: Array in paare:
				if str(de_en[1]) == "":
					continue
				for holo in [false, true]:
					var b_de := _breite(str(de_en[0]), holo)
					var b_en := _breite(str(de_en[1]), holo)
					if b_en > b_de + 0.5:
						breit.append("%s  %.0f > %.0f  %s → %s  (%s:%d)" % ["Holo" if holo else "VT323", b_en, b_de, _zeige(str(de_en[0])), _zeige(str(de_en[1])), paar[0], int(e["zeile"])])
	breit.sort()

	# --- verwaist
	var verwaist: PackedStringArray = []
	for datei: String in po:
		if po_eigen != "" and datei != po_eigen:
			continue
		for e: Dictionary in po[datei]["eintraege"]:
			if not alle_literale.has(str(e["id"])):
				verwaist.append("%s:%d  %s" % [datei, int(e["zeile"]), _zeige(str(e["id"]))])

	# --- Ausgabe
	var titel := "ganzes Projekt" if block == "" else "Block %s (%s)" % [block, po_eigen]
	print("Sprachprüfung – %s – %d Dateien, %d PO-Dateien" % [titel, dateien.size(), po.size()])
	_liste("FEHLER", _fehler)
	_liste("ZU BREIT", breit)
	var nackt_zeilen: PackedStringArray = []
	var nackt_zahl := 0
	var nackt_dateien := nackt.keys()
	nackt_dateien.sort()
	for d: String in nackt_dateien:
		nackt_zeilen.append(d.trim_prefix("res://"))
		for z: String in nackt[d]:
			nackt_zeilen.append(z)
			nackt_zahl += 1
	print("")
	print("== NACKT (%d) ==" % nackt_zahl)
	for z in nackt_zeilen:
		print(("  " if z.begins_with(" ") else "") + z)
	_liste("VERWAIST", verwaist)
	print("")
	print("ZUSAMMEN: %d Schlüssel, %d übersetzt, %d ohne Übersetzung · %d Fehler · %d zu breit · %d nackt · %d verwaist" % [
		schluessel.size(), uebersetzt, schluessel.size() - uebersetzt, _fehler.size(), breit.size(), nackt_zahl, verwaist.size()])
	print("ERGEBNIS: " + ("FEHLER" if not _fehler.is_empty() else "OK"))
	return 1 if not _fehler.is_empty() else 0


func _merke(schluessel: Dictionary, ctx: String, id: String, plural: String, ort: String) -> void:
	var k := D.schluessel(ctx, id)
	if not schluessel.has(k):
		schluessel[k] = {"ctx": ctx, "id": id, "plural": plural, "orte": []}
	elif plural != "":
		schluessel[k]["plural"] = plural
	(schluessel[k]["orte"] as Array).append(ort)


func _hat_uebersetzung(liste: Array, mehrzahl: bool) -> bool:
	for paar: Array in liste:
		var s: Array = paar[1]["str"]
		if s.is_empty() or str(s[0]) == "":
			continue
		if mehrzahl and (s.size() < 2 or str(s[1]) == ""):
			continue
		return true
	return false


func _pruefe_eintrag(datei: String, e: Dictionary) -> void:
	var ort := "sprache/en/%s:%d" % [datei, int(e["zeile"])]
	var formen: Array = e["str"]
	var vorlagen := [str(e["id"]), str(e["plural"]) if str(e["plural"]) != "" else str(e["id"])]
	for i in formen.size():
		var en := str(formen[i])
		if en == "":
			continue
		var de: String = vorlagen[mini(i, 1)]
		var f_de := _platzhalter(de)
		var f_en := _platzhalter(en)
		if f_de != f_en:
			_fehler.append("Platzhalter ungleich: %s  %s → %s  (%s ≠ %s)" % [ort, _zeige(de), _zeige(en), _zeige(" ".join(f_de)), _zeige(" ".join(f_en))])
		for z: String in VERBOTEN:
			if en.contains(z):
				_fehler.append("verbotenes Zeichen %s: %s  %s" % [z, ort, _zeige(en)])
		for z: String in KLAMMERN:
			if en.count(z) > de.count(z):
				_fehler.append("verbotenes Zeichen %s: %s  %s" % [z, ort, _zeige(en)])


static var _re_platz: RegEx = null


## Folge der Platzhalter: %d, %s, %.1f, %%, {name} und Zeilenumbrüche.
static func _platzhalter(s: String) -> PackedStringArray:
	if _re_platz == null:
		_re_platz = RegEx.create_from_string("%[-+0#]*\\d*(?:\\.\\d+)?[sdifxXcv%]|\\{\\w*\\}|\\n")
	var aus := PackedStringArray()
	for m in _re_platz.search_all(s):
		aus.append(m.get_string())
	return aus


func _breite(text: String, holo: bool) -> float:
	Stil.holo = holo
	var w := 0.0
	for zeile in text.split("\n"):
		w = maxf(w, Stil.breite(zeile, Stil.NORMAL))
	Stil.holo = false
	return w


static func _zeige(s: String) -> String:
	return "\"" + s.replace("\n", "\\n") + "\""


func _liste(name: String, zeilen: PackedStringArray) -> void:
	print("")
	print("== %s (%d) ==" % [name, zeilen.size()])
	for z in zeilen:
		print("  " + z)
