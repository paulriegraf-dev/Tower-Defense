class_name RingSynergie
extends RefCounted
## 9.12. (Paul: Ringvorschlag 2c/2d freigegeben, „auch für Brakk – Prinzip anwenden“): Ringe im Satz wirken zusammen.
## Werte und Texte in Werte.RING_SYNERGIE. Satz = getragene Ringe (Brakk, Sonde 7) bzw. Held-Satz des Irrtürmers;
## aktiv = aktiver Ring (Mausrad) bzw. aktiver Ring des Held-Satzes.
##  - Familienbonus (familien_mal): zwei verschiedene Ringe derselben Truppenfamilie → ihre Stufenwirkung +10 %
##    (BrakkFortschritt.verstaerkt, an allen Stellen, die RINGE.brakk_stufen lesen).
##  - Signatur (signatur): drei verschiedene Ringe der Familie des Helden.
##  - Paare (paar): beide Ringe im Satz, einer davon aktiv.


static func familie(ring: String) -> String:
	return str((BrakkFortschritt.RINGE.get(ring, {}) as Dictionary).get("truppe", ""))


static func satz(f: BrakkFortschritt, name: String = "held") -> Array:
	if f == null:
		return []
	return f.satz_ringe(name) if f.irr() else f.ringe


static func aktiv(f: BrakkFortschritt, name: String = "held") -> String:
	if f == null:
		return ""
	return f.satz_aktiv(name) if f.irr() else f.aktiv()


## Verschiedene Ringe der Familie `fam` im Satz.
static func familie_zahl(f: BrakkFortschritt, fam: String, name: String = "held") -> int:
	if fam == "":
		return 0
	var schon := {}
	for r: String in satz(f, name):
		if familie(r) == fam:
			schon[r] = true
	return schon.size()


## Faktor auf die Stufenwirkung von `ring` (1 = kein Familienbonus).
static func familien_mal(f: BrakkFortschritt, ring: String, name: String = "held") -> float:
	var S: Dictionary = Werte.RING_SYNERGIE
	if familie_zahl(f, familie(ring), name) >= int(S["familie_ab"]):
		return float(S["familie_mal"])
	return 1.0


static func signatur_daten(af: String) -> Dictionary:
	return (Werte.RING_SYNERGIE["signatur"] as Dictionary).get(af, {})


## Signatur des Helden an?
static func signatur(f: BrakkFortschritt) -> bool:
	if f == null:
		return false
	var d := signatur_daten(f.anfuehrer)
	return not d.is_empty() and familie_zahl(f, str(d["familie"])) >= int(Werte.RING_SYNERGIE["signatur_ab"])


static func paare(af: String) -> Array:
	return (Werte.RING_SYNERGIE["paare"] as Dictionary).get(af, [])


static func paar_daten(af: String, id: String) -> Dictionary:
	for p: Dictionary in paare(af):
		if str(p["id"]) == id:
			return p
	return {}


## Paar `id` an? Beide Ringe im Satz, einer davon aktiv.
static func paar(f: BrakkFortschritt, id: String) -> bool:
	if f == null:
		return false
	var p := paar_daten(f.anfuehrer, id)
	if p.is_empty():
		return false
	var s := satz(f)
	var a := aktiv(f)
	var rr: Array = p["ringe"]
	return s.has(rr[0]) and s.has(rr[1]) and (a == rr[0] or a == rr[1])


## Für Anzeigen: was gerade wirkt (Namen).
static func aktive(f: BrakkFortschritt) -> Array[String]:
	var aus: Array[String] = []
	if f == null:
		return aus
	if signatur(f):
		aus.append(str(signatur_daten(f.anfuehrer)["name"]))
	for p: Dictionary in paare(f.anfuehrer):
		if paar(f, str(p["id"])):
			aus.append(str(p["name"]))
	var S: Dictionary = Werte.RING_SYNERGIE
	for fam: String in S["familien_name"]:
		if familie_zahl(f, fam) >= int(S["familie_ab"]):
			aus.append("%s +%d %%" % [str(S["familien_name"][fam]), roundi((float(S["familie_mal"]) - 1.0) * 100.0)])
	return aus


## Truppenbezug des Helden.
static func truppen(af: String) -> Dictionary:
	return (Werte.RING_SYNERGIE["truppen"] as Dictionary).get(af, {})


## Zeilen für die Übersicht [I] (Karte „Ringsynergien“).
static func zeilen(af: String) -> Dictionary:
	var S: Dictionary = Werte.RING_SYNERGIE
	var fam: Array[String] = []
	for k: String in S["familien_name"]:
		var namen: Array[String] = []
		for r: String in BrakkFortschritt.RINGE:
			if familie(r) == k:
				namen.append(str(BrakkFortschritt.RINGE[r]["name"]).trim_suffix("ring"))
		fam.append("%s: %s" % [str(S["familien_name"][k]), ", ".join(namen)])
	var sig := signatur_daten(af)
	var paar_z: Array[String] = []
	for p: Dictionary in paare(af):
		var rr: Array = p["ringe"]
		paar_z.append("%s (%s + %s): %s" % [str(p["name"]), str(BrakkFortschritt.RINGE[rr[0]]["name"]).trim_suffix("ring"), str(BrakkFortschritt.RINGE[rr[1]]["name"]).trim_suffix("ring"), str(p["text"])])
	paar_z.append("Ein Paar wirkt, wenn beide Ringe im Satz sind und einer davon aktiv ist.")
	return {
		"familie": ["Zwei Ringe derselben Familie im Satz: ihre Stufenwirkung +%d %%." % roundi((float(S["familie_mal"]) - 1.0) * 100.0)] + fam,
		"signatur": ["%s – drei %s-Ringe: %s" % [str(sig.get("name", "")), str(S["familien_name"].get(str(sig.get("familie", "")), "")), str(sig.get("text", ""))]] if not sig.is_empty() else [],
		"paare": paar_z,
		"truppen": [str(truppen(af).get("text", ""))],
	}
