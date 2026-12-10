extends RefCounted
## Gemeinsame Teile der Sprachwerkzeuge: PO-Dateien lesen, Spieltexte im Code finden, Zuteilung der Blöcke lesen.
## Nur statisch; die Werkzeuge laden das mit preload().

const PO_ORDNER := "res://sprache/en"
const ZUTEILUNG := "res://sprache/ZUTEILUNG.md"
const GLOSSAR := "res://sprache/GLOSSAR.md"

## Aufrufe, deren erstes Argument ein Schlüssel ist: Name → [Index Mehrzahl (-1 = keine), Index Kontext].
const TR_AUFRUFE := {
	"tr": [-1, 1], "tr_n": [1, 3], "t": [-1, 1], "tn": [1, 3],
	"translate": [-1, 1], "translate_plural": [1, 3],
}
## Bei diesen Namen zählt nur der Aufruf über diese Klasse (t/tn heißen auch anderswo so).
const TR_NUR_MIT := {"t": "Sprache", "tn": "Sprache", "translate": "TranslationServer", "translate_plural": "TranslationServer"}

## Schlüssel in Tabellen, deren Werte Anzeigetext sind ("name": "Schildgenerator").
const TABELLEN_SCHLUESSEL := ["name", "text", "kurz", "art", "titel", "thema", "unter", "info", "saeule", "saeule_kurz",
	"beschreibung", "bedingung", "ansage", "einfuehrung", "hinweis", "zeile", "label", "marke", "lang", "untertitel",
	"stark", "schwach", "special_text", "boss_text", "rueck", "s3", "special_name", "boss", "form", "zeichen"]
## Felder der Karten-Dateien karten/*.json, die Anzeigetext sind.
const KARTEN_FELDER := ["name", "beschreibung", "ansage", "einfuehrung"]

## Aufrufe, deren Text-Argumente Kennungen, Pfade oder Entwicklerausgaben sind (nie „nackt“).
const KEIN_TEXT := ["print", "prints", "printt", "printerr", "print_rich", "print_debug", "push_error", "push_warning",
	"assert", "load", "preload", "exists", "get_node", "get_node_or_null", "has_node", "find_child", "find_children",
	"is_in_group", "add_to_group", "remove_from_group", "get_nodes_in_group", "call_group", "connect", "disconnect",
	"emit_signal", "has_signal", "call", "call_deferred", "callv", "get", "set", "has_method", "has", "erase",
	"get_value", "set_value", "has_section_key", "einstellung", "setze_einstellung", "get_environment", "set_environment",
	"has_environment", "eval", "is_action_pressed", "is_action_just_pressed", "is_action_just_released", "is_action",
	"get_meta", "set_meta", "has_meta", "spiele", "open", "file_exists", "dir_exists_absolute", "make_dir_recursive_absolute",
	"create_from_string", "compile", "search", "search_all", "sub", "begins_with", "ends_with", "get_slice", "split",
	"get_stylebox", "get_font", "get_color", "get_constant", "add_theme_color_override", "add_theme_font_size_override",
	"add_theme_stylebox_override", "add_theme_constant_override", "add_theme_font_override", "has_feature", "Color",
	"StringName", "NodePath", "type_exists", "is_class", "get_files_at", "path_join", "tween_property", "tween_method",
	"set_shader_parameter", "get_shader_parameter", "play", "travel", "has_animation", "action_has_event"]

const UMLAUTE := "äöüÄÖÜß"
const MARKE_FEST := "# sprache: fest"   # am Zeilenende: Text bleibt bewusst unübersetzt (Sprachname, Eigenname …)


# ------------------------------------------------------------------ PO-Dateien

## Liest eine PO-Datei. Ergebnis: {"kopf": String, "eintraege": Array of Dictionary, "fehler": Array[String]}.
## Eintrag: {"ctx", "id", "plural", "str" (Array[String]: msgstr bzw. msgstr[n]), "zeile"}.
static func lies_po(pfad: String) -> Dictionary:
	var aus := {"kopf": "", "eintraege": [], "fehler": []}
	var f := FileAccess.open(pfad, FileAccess.READ)
	if f == null:
		(aus["fehler"] as Array).append("%s: nicht lesbar" % pfad)
		return aus
	var zeilen := f.get_as_text().split("\n")
	var e := {}
	var feld := ""
	var feld_index := 0
	var nr := 0
	for roh in zeilen:
		nr += 1
		var z := roh.strip_edges()
		if z == "" or z.begins_with("#"):
			continue
		var wert_start := z.find("\"")
		if wert_start < 0:
			(aus["fehler"] as Array).append("%s:%d: Zeile ohne Text: %s" % [pfad, nr, z])
			continue
		var schluessel := z.substr(0, wert_start).strip_edges()
		var wert: Variant = _po_text(z.substr(wert_start))
		if wert == null:
			(aus["fehler"] as Array).append("%s:%d: Anführungszeichen stimmen nicht: %s" % [pfad, nr, z])
			continue
		if schluessel == "":
			_po_anhaengen(e, feld, feld_index, str(wert))
			continue
		if schluessel == "msgctxt":
			_po_fertig(e, aus)
			e = {"ctx": str(wert), "zeile": nr}
			feld = "ctx"
		elif schluessel == "msgid":
			if e.has("id"):
				_po_fertig(e, aus)
				e = {}
			if not e.has("zeile"):
				e["zeile"] = nr
			e["id"] = str(wert)
			e["plural"] = ""
			e["str"] = []
			feld = "id"
		elif schluessel == "msgid_plural":
			e["plural"] = str(wert)
			feld = "plural"
		elif schluessel == "msgstr":
			(e["str"] as Array).append(str(wert))
			feld = "msgstr"
			feld_index = 0
		elif schluessel.begins_with("msgstr["):
			feld_index = int(schluessel.trim_prefix("msgstr[").trim_suffix("]"))
			while (e["str"] as Array).size() <= feld_index:
				(e["str"] as Array).append("")
			(e["str"] as Array)[feld_index] = str(wert)
			feld = "msgstr"
		else:
			(aus["fehler"] as Array).append("%s:%d: unbekanntes Feld %s" % [pfad, nr, schluessel])
	_po_fertig(e, aus)
	return aus


static func _po_fertig(e: Dictionary, aus: Dictionary) -> void:
	if not e.has("id"):
		return
	if str(e["id"]) == "" and not e.has("ctx"):
		aus["kopf"] = "".join(e.get("str", []))
		return
	if not e.has("ctx"):
		e["ctx"] = ""
	(aus["eintraege"] as Array).append(e)


static func _po_anhaengen(e: Dictionary, feld: String, index: int, wert: String) -> void:
	match feld:
		"ctx":
			e["ctx"] = str(e["ctx"]) + wert
		"id":
			e["id"] = str(e["id"]) + wert
		"plural":
			e["plural"] = str(e["plural"]) + wert
		"msgstr":
			var s: Array = e["str"]
			s[index] = str(s[index]) + wert


## "…" einer PO-Zeile ohne Anführungszeichen, mit aufgelösten \n \t \" \\. null, wenn die Zeile kaputt ist.
static func _po_text(z: String) -> Variant:
	if z.length() < 2 or not z.begins_with("\"") or not z.ends_with("\""):
		return null
	var innen := z.substr(1, z.length() - 2)
	var aus := ""
	var i := 0
	while i < innen.length():
		var c := innen[i]
		if c == "\\" and i + 1 < innen.length():
			var n := innen[i + 1]
			aus += {"n": "\n", "t": "\t", "\"": "\"", "\\": "\\"}.get(n, "\\" + n)
			i += 2
			continue
		if c == "\"":
			return null
		aus += c
		i += 1
	return aus


## Alle PO-Dateien: {Dateiname: lies_po(…)}.
static func alle_po() -> Dictionary:
	var aus := {}
	for datei in DirAccess.get_files_at(PO_ORDNER):
		if datei.get_extension() == "po":
			aus[datei] = lies_po(PO_ORDNER.path_join(datei))
	return aus


## Schlüssel eines Eintrags: "kontext|text" (ohne Kontext nur "text").
static func schluessel(ctx: String, id: String) -> String:
	return id if ctx == "" else ctx + "|" + id


# ------------------------------------------------------------------ Zuteilung

## Liest sprache/ZUTEILUNG.md: {"B2": {"po": "uebersicht.po", "dateien": [res-Pfade], "karten": bool}, …}.
static func zuteilung() -> Dictionary:
	var aus := {}
	var f := FileAccess.open(ZUTEILUNG, FileAccess.READ)
	if f == null:
		return aus
	var block := ""
	var kopf := RegEx.create_from_string("^## (B\\d+)\\b.*`([^`]+\\.po)`")
	var punkt := RegEx.create_from_string("^- `([^`]+)`")
	for z in f.get_as_text().split("\n"):
		if z.begins_with("## "):
			var m := kopf.search(z)
			block = m.get_string(1) if m != null else ""
			if block != "":
				aus[block] = {"po": m.get_string(2), "dateien": [], "karten": false}
			continue
		if block == "":
			continue
		var p := punkt.search(z)
		if p == null:
			continue
		var name := p.get_string(1)
		if name.ends_with(".gd"):
			(aus[block]["dateien"] as Array).append("res://scripts/" + name)
		elif z.contains("karten/"):
			aus[block]["karten"] = true
	return aus


## Alle Skripte unter scripts/ (rekursiv), als res-Pfade.
static func alle_skripte(ordner: String = "res://scripts") -> Array[String]:
	var aus: Array[String] = []
	for datei in DirAccess.get_files_at(ordner):
		if datei.get_extension() == "gd":
			aus.append(ordner.path_join(datei))
	for unter in DirAccess.get_directories_at(ordner):
		aus.append_array(alle_skripte(ordner.path_join(unter)))
	return aus


## Dateien eines Blocks. B10 bekommt zusätzlich jedes Skript, das in keinem Block steht.
static func block_dateien(block: String, zt: Dictionary) -> Array[String]:
	var aus: Array[String] = []
	if not zt.has(block):
		return aus
	for d: String in zt[block]["dateien"]:
		aus.append(d)
	if block == "B10":
		var vergeben := {}
		for b: String in zt:
			for d: String in zt[b]["dateien"]:
				vergeben[d] = true
		for d in alle_skripte():
			if not vergeben.has(d) and not aus.has(d):
				aus.append(d)
	return aus


# ------------------------------------------------------------------ Texte im Code

## Sieht der Text wie Anzeigetext aus? (Leerzeichen, Umlaut oder großer Anfangsbuchstabe, und mindestens ein Buchstabe.)
static var _platzhalter: RegEx = null


static func wie_text(s: String) -> bool:
	if s.length() < 2 or s.begins_with("res://") or s.begins_with("user://") or s.begins_with("http"):
		return false
	if s.contains("void fragment()") or s.contains("void vertex()") or s.contains("shader_type "):
		return false   # Shader-Code
	if _platzhalter == null:
		_platzhalter = RegEx.create_from_string("%[-+0#]*\\d*(?:\\.\\d+)?[sdifxXcv%]|\\{\\w*\\}")
	var ohne := _platzhalter.sub(s, "", true).strip_edges()
	var buchstabe := false
	for c in ohne:
		if c.to_lower() != c.to_upper() or UMLAUTE.contains(c):
			buchstabe = true
			break
	if not buchstabe:
		return false
	if ohne.contains(" ") or ohne.contains("\n"):
		return true
	for c in UMLAUTE:
		if ohne.contains(c):
			return true
	var erster := ohne[0]
	return erster.to_upper() == erster and erster.to_lower() != erster


## Namen von Hilfsfunktionen, die nur TranslationServer.translate/tr/Sprache.t weiterreichen (z. B. tr_static, _tx).
static func uebersetzer_namen(dateien: Array[String]) -> Dictionary:
	var aus := {}
	var muster := RegEx.create_from_string(
		"func\\s+(\\w+)\\s*\\(\\s*(\\w+)\\s*(?::\\s*String)?\\s*\\)\\s*(?:->\\s*String)?\\s*:\\s*\\n\\s*return\\s+(?:String\\()?(?:TranslationServer\\.translate|tr|Sprache\\.t)\\(\\s*\\2\\s*\\)")
	var lambda := RegEx.create_from_string(
		"var\\s+(\\w+)\\s*:?=\\s*func\\s*\\(\\s*(\\w+)\\s*(?::\\s*String)?\\s*\\)\\s*(?:->\\s*String)?\\s*:\\s*return\\s+(?:TranslationServer\\.translate|tr|Sprache\\.t)\\(\\s*\\2\\s*\\)")
	for d in dateien:
		var text := FileAccess.get_file_as_string(d)
		for m in muster.search_all(text):
			aus[m.get_string(1)] = ""        # überall gültig (auch als Klasse.name)
		for m in lambda.search_all(text):
			aus[m.get_string(1)] = d         # nur in dieser Datei
	return aus


## Zerlegt ein Skript und meldet jeden Text darin:
## {"zeile", "text", "art": "schluessel"|"baustein"|"tabelle"|"nackt"|"anders", "ctx", "plural", "aufruf"}.
## schluessel = vollständiges erstes Argument eines tr-Aufrufs; baustein = Teil eines zusammengesetzten tr-Arguments;
## tabelle = Wert nach "name": usw.; nackt = sieht wie Anzeigetext aus und ist nicht angeschlossen; anders = alles andere.
static func scanne(pfad: String, helfer: Dictionary) -> Array:
	var quelle := FileAccess.get_file_as_string(pfad)
	var toks := _tokens(quelle)
	var aus: Array = []
	# Stapel offener Klammern: {"name", "mit" (Qualifier), "arg" (Index), "tr": bool}
	var stapel: Array = []
	var zeilen := quelle.split("\n")
	for i in toks.size():
		var t: Dictionary = toks[i]
		var art := str(t["art"])
		if art == "(" or art == "[" or art == "{":
			var name := ""
			var mit := ""
			if art == "(" and i > 0 and str(toks[i - 1]["art"]) == "name":
				name = str(toks[i - 1]["wert"])
				if i > 2 and str(toks[i - 2]["art"]) == "." and str(toks[i - 3]["art"]) == "name":
					mit = str(toks[i - 3]["wert"])
			stapel.append({"name": name, "mit": mit, "arg": 0, "tr": _ist_tr(name, mit, pfad, helfer), "klammer": art})
			continue
		if art == ")" or art == "]" or art == "}":
			if not stapel.is_empty():
				stapel.pop_back()
			continue
		if art == "," and not stapel.is_empty():
			stapel[-1]["arg"] = int(stapel[-1]["arg"]) + 1
			continue
		if art != "text":
			continue
		var wert := str(t["wert"])
		var zeile := int(t["zeile"])
		var code_zeile := zeilen[zeile - 1] if zeile - 1 < zeilen.size() else ""
		var e := {"zeile": zeile, "text": wert, "art": "anders", "ctx": "", "plural": "", "aufruf": ""}
		if bool(t["besonders"]):   # &"…" und ^"…"
			aus.append(e)
			continue
		var oben: Dictionary = stapel[-1] if not stapel.is_empty() else {}
		var vor := str(toks[i - 1]["art"]) if i > 0 else ""
		var vor_wert := str(toks[i - 1]["wert"]) if i > 0 else ""
		var nach := str(toks[i + 1]["art"]) if i + 1 < toks.size() else ""
		var nach_wert := str(toks[i + 1]["wert"]) if i + 1 < toks.size() else ""
		if bool(oben.get("tr", false)) and str(oben["klammer"]) == "(":
			var plan: Array = TR_AUFRUFE.get(str(oben["name"]), [-1, 1])
			var arg := int(oben["arg"])
			e["aufruf"] = str(oben["name"])
			if arg == 0 or arg == int(plan[0]):
				var allein_vor := vor in ["(", ","] or (vor == "name" and vor_wert in ["if", "else"])
				var allein_nach := nach in [")", ","] or (nach == "name" and nach_wert in ["if", "else"])
				if allein_vor and allein_nach:
					e["art"] = "schluessel"
					if arg == 0:
						e["ctx"] = _kontext(toks, i, int(plan[1]))
						e["plural"] = _mehrzahl(toks, i, int(plan[0]))
					else:
						e["art"] = "anders"   # die Mehrzahl gehört zum Eintrag der Einzahl
				else:
					e["art"] = "baustein"
			aus.append(e)
			continue
		# Tabellentext: "name": "…"
		if vor == ":" and i > 1 and str(toks[i - 2]["art"]) == "text" and str(toks[i - 2]["wert"]) in TABELLEN_SCHLUESSEL \
				and wie_text(wert):
			e["art"] = "tabelle"
			aus.append(e)
			continue
		if not wie_text(wert) or code_zeile.contains(MARKE_FEST):
			aus.append(e)
			continue
		if nach == ":" and str(oben.get("klammer", "")) == "{":   # Schlüssel einer Tabelle
			aus.append(e)
			continue
		var kennung := false
		for k: Dictionary in stapel:
			if str(k["name"]) in KEIN_TEXT:
				kennung = true
		if vor in ["==", "!="] or nach in ["==", "!="] or (vor == "name" and vor_wert in ["in", "match"]) \
				or (nach == "name" and nach_wert == "in"):
			kennung = true   # Vergleich: Kennung (Fahrplan Abschnitt 5), nicht nackt
		if not kennung and str(t["einrueck_match"]) == "ja":
			kennung = true
		if not kennung:
			e["art"] = "nackt"
		aus.append(e)
	return aus


static func _ist_tr(name: String, mit: String, pfad: String, helfer: Dictionary) -> bool:
	if TR_AUFRUFE.has(name):
		return not TR_NUR_MIT.has(name) or mit == str(TR_NUR_MIT[name])
	if helfer.has(name):
		return str(helfer[name]) == "" or str(helfer[name]) == pfad
	return false


## Kontext-Literal an Argument `index` desselben Aufrufs (sonst "").
static func _kontext(toks: Array, i: int, index: int) -> String:
	return _argument_text(toks, i, index)


static func _mehrzahl(toks: Array, i: int, index: int) -> String:
	return "" if index < 0 else _argument_text(toks, i, index)


## Ab dem Text an Stelle i (erstes Argument) das Argument Nummer `index` suchen; ein reiner Text → sein Wert.
static func _argument_text(toks: Array, i: int, index: int) -> String:
	var tiefe := 0
	var arg := 0
	var j := i
	while j < toks.size():
		var a := str(toks[j]["art"])
		if a in ["(", "[", "{"]:
			tiefe += 1
		elif a in [")", "]", "}"]:
			if tiefe == 0:
				return ""
			tiefe -= 1
		elif a == "," and tiefe == 0:
			arg += 1
			if arg == index and j + 2 < toks.size() and str(toks[j + 1]["art"]) == "text" and str(toks[j + 2]["art"]) in [")", ","]:
				return str(toks[j + 1]["wert"])
		j += 1
	return ""


## Sehr kleiner GDScript-Zerleger: Namen, Texte, Klammern, Kommas, Doppelpunkte, Vergleiche. Kommentare fallen weg.
static func _tokens(q: String) -> Array:
	var aus: Array = []
	var i := 0
	var zeile := 1
	var n := q.length()
	var match_tiefe := -1   # Einrückung einer offenen match-Anweisung (Muster darunter sind Kennungen)
	var zeilen_anfang := true
	var einrueck := 0
	var im_muster := false
	while i < n:
		var c := q[i]
		if c == "\n":
			zeile += 1
			i += 1
			zeilen_anfang = true
			einrueck = 0
			continue
		if zeilen_anfang and (c == "\t" or c == " "):
			einrueck += 1
			i += 1
			continue
		if zeilen_anfang:
			zeilen_anfang = false
			if match_tiefe >= 0 and einrueck <= match_tiefe:
				match_tiefe = -1
			# Muster einer match-Anweisung: Zeile eine Stufe tiefer als match, endet mit „:“
			im_muster = match_tiefe >= 0 and einrueck == match_tiefe + 1
		if c == " " or c == "\t" or c == "\r" or c == "\\":
			i += 1
			continue
		if c == "#":
			while i < n and q[i] != "\n":
				i += 1
			continue
		var besonders := false
		var roh := false
		if (c == "&" or c == "^" or c == "r") and i + 1 < n and (q[i + 1] == "\"" or q[i + 1] == "'"):
			besonders = c != "r"
			roh = c == "r"
			i += 1
			c = q[i]
		if c == "\"" or c == "'":
			var start_zeile := zeile
			var dreifach := i + 2 < n and q[i + 1] == c and q[i + 2] == c
			var ende := c.repeat(3) if dreifach else c
			i += 3 if dreifach else 1
			var wert := ""
			while i < n:
				if q.substr(i, ende.length()) == ende:
					i += ende.length()
					break
				var z := q[i]
				if z == "\\" and not roh and i + 1 < n:
					var e := q[i + 1]
					match e:
						"n": wert += "\n"
						"t": wert += "\t"
						"\"": wert += "\""
						"'": wert += "'"
						"\\": wert += "\\"
						"\n":
							zeile += 1
						_: wert += "\\" + e
					i += 2
					continue
				if z == "\n":
					zeile += 1
				wert += z
				i += 1
			aus.append({"art": "text", "wert": wert, "zeile": start_zeile, "besonders": besonders,
				"einrueck_match": "ja" if im_muster else "nein"})
			continue
		if c == "_" or c.to_lower() != c.to_upper() or (c >= "0" and c <= "9"):
			var s := i
			while i < n and (q[i] == "_" or q[i].to_lower() != q[i].to_upper() or (q[i] >= "0" and q[i] <= "9")):
				i += 1
			var wort := q.substr(s, i - s)
			if wort == "match":
				match_tiefe = einrueck
			aus.append({"art": "name", "wert": wort, "zeile": zeile})
			continue
		var zwei := q.substr(i, 2)
		if zwei == "==" or zwei == "!=":
			aus.append({"art": zwei, "wert": zwei, "zeile": zeile})
			i += 2
			continue
		if c in ["(", ")", "[", "]", "{", "}", ",", ":", "."]:
			aus.append({"art": c, "wert": c, "zeile": zeile})
		else:
			aus.append({"art": "zeichen", "wert": c, "zeile": zeile})
		i += 1
	return aus


## Texte aus karten/*.json (name, beschreibung, ansage, einfuehrung – auch verschachtelt).
static func karten_texte() -> Array:
	var aus: Array = []
	for datei in DirAccess.get_files_at("res://karten"):
		if datei.get_extension() != "json":
			continue
		var pfad := "res://karten".path_join(datei)
		var daten: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
		_karten_sammeln(daten, pfad, aus)
	return aus


static func _karten_sammeln(d: Variant, pfad: String, aus: Array) -> void:
	if d is Dictionary:
		for k: Variant in d:
			var v: Variant = d[k]
			if str(k) in KARTEN_FELDER and v is String and wie_text(str(v)):
				aus.append({"datei": pfad, "text": str(v)})
			else:
				_karten_sammeln(v, pfad, aus)
	elif d is Array:
		for v: Variant in d:
			_karten_sammeln(v, pfad, aus)


# ------------------------------------------------------------------ Glossar

## Eigennamen aus Glossar-Abschnitt 2 (bleiben in jeder Sprache gleich).
static func eigennamen() -> PackedStringArray:
	var aus := PackedStringArray()
	var f := FileAccess.open(GLOSSAR, FileAccess.READ)
	if f == null:
		return aus
	var drin := false
	for z in f.get_as_text().split("\n"):
		if z.begins_with("## "):
			drin = z.begins_with("## 2.")
			continue
		if not drin or not z.begins_with("| ") or z.begins_with("| Deutsch") or z.begins_with("|---"):
			continue
		for teil in z.split("|")[1].split(","):
			var name := teil.strip_edges()
			if name != "":
				aus.append(name)
	aus.append("Deutsch")   # Sprachname im Startmenü
	return aus
