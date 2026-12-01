extends SceneTree
## Ampel-Bericht: Economy-Modelle × Spielarten aus einem UCB-Lauf (labor/laeufe/ucb-<name>.jsonl).
##   godot --headless --path . -s werkzeuge/labor_ampel.gd -- <name> [anfuehrer=brakk]
## Schreibt labor/berichte/<datum>-ampel-<name>.md. Nur Befunde – keine Werte im Spiel werden geändert.
## Aufbau: a) Raster und Ampeln, b) Kauf-Zeitplan (Meilensteine), c) Polster (Gold zu Beginn der Bauphase), d) Zinsen,
## e) Rangliste der Modelle, f) Verlauf je Runde, g) Listen.
##
## Spielart = Wallform:Kaufplan. Der Zufalls-Käufer (Z) und die nachgespielten Partien P1, P2 … (je Modell nur eine
## Partie) stehen im Raster, zählen aber in keiner Ampel mit.
## UCB gibt guten Armen mehr Partien. Damit das die Zahlen eines Modells nicht schönt, zählt in allen Werten „je
## Modell“ jede Spielart gleich viel (Mittel der Spielart-Mittel; beim Median hat jede Partie das Gewicht 1 / Partien
## ihrer Spielart). Abgebrochene Partien (kein_start, abbruch) zählen nirgends mit.

const GRUEN := "🟢"
const GELB := "🟡"
const ROT := "🔴"
const OHNE := "⚪ n. a."
const STUFE := {"🟢": 1, "🟡": 2, "🔴": 3}
const MEILENSTEIN_NAMEN := {"fabrik_3": "3. Fabrik", "fabrik_4": "4. Fabrik", "stufe1_erste": "erste Fabrik auf Stufe 1",
	"stufe2_erste": "erste Fabrik auf Stufe 2", "stufe3_erste": "erste Fabrik auf Stufe 3", "stufe3_zweite": "zweite Fabrik auf Stufe 3",
	"brakk": "Brakk gekauft", "batterie": "Batterie", "turm_erster": "erster Turm", "turmstufe2_erste": "erster Turm auf Stufe 2"}
const NIE := 9999.0   # Meilenstein nicht erreicht (zählt beim Median als „später als alles“)
const ZUFALL := "Z"
const KRITERIEN := [
	["K1", "R1–2 sicher", "Anteil Partien ohne Lebensverlust in R1–2: ≥ 95 % grün, ≥ 80 % gelb, darunter rot."],
	["K2", "jede Runde ein Zug", "Bauphasen ab R3 ohne Kauf je Partie (Median): ≤ 1 grün, ≤ 3 gelb, mehr rot. Auch ein Gratis-Wall oder eine Gratis-Stellung zählt als Zug."],
	["K3", "Breite lohnt R3–8", "Leben verloren in R3–8 (Mittel), W6:K7 + W6:K4 gegen W6:K5 + W2:K6: um mehr als 0,5 kleiner grün, ±0,5 gelb, größer rot."],
	["K4", "Rush = Wette", "W3:K8 und W6:K11 je einzeln: R5–8 ≤ 1 Leben UND R9–12 ≥ 2 Leben (Mittel; R9–12 nur Partien, die R9 erreichen) UND Siegquote ≥ 30 % grün, sonst gelb; Siegquote 0 oder nie ein Leben verloren rot. Es zählt die schlechtere der beiden."],
	["K5", "faules Sparen gewinnt nicht", "Siegquote W6:K7 minus W6:K5: ≥ 10 Punkte grün, darunter aber über 0 gelb, 0 oder weniger rot."],
	["K6", "drei Typen nötig", "Verschiedene Truppen-/Turmarten, die in R15 stehen (je Partie gezählt: Fabriken je Truppe, Türme je Art, Batterie, MG; je Spielart der Median, davon der Median der drei besten): ≥ 3 grün, 2 gelb, ≤ 1 rot."],
	["K7", "Klippe kündigt sich an", "Runden vom ersten verlorenen Leben bis zum Ausscheiden (Median, nur Niederlagen): ≥ 3 grün, 2 gelb, darunter rot."],
	["K8", "Terraforming früh", "Volle Weglänge von der Zone durch alle Checkpoints (Median über die drei besten Spielarten): R5 länger als R2 UND R10 länger als R5 grün, nur einer der beiden Schritte gelb, keiner rot."],
]

var daten := {}        # Modell -> Spielart -> Array der Partien
var modelle: Array = []
var spielarten: Array = []   # ohne Zufalls-Käufer und ohne P-Partien
var pauls: Array = []        # nachgespielte Partien (P1, P2 …)
var md: PackedStringArray = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var rest: PackedStringArray = []
	var anf := "brakk"
	for a in args:
		if a.begins_with("anfuehrer="):
			anf = a.get_slice("=", 1)
		else:
			rest.append(a)
	if rest.is_empty():
		print("Aufruf: ... -- <name des UCB-Laufs> [anfuehrer=brakk]")
		quit(1)
		return
	var name := rest[0]
	var datei := ProjectSettings.globalize_path("res://labor/laeufe/ucb-%s.jsonl" % name)
	if not FileAccess.file_exists(datei):
		print("Datei fehlt: ", datei)
		quit(1)
		return
	var gesamt := 0
	var anderer := 0
	var abbrueche := 0
	var gefunden := {}
	for zeile in FileAccess.get_file_as_string(datei).split("\n", false):
		var p: Variant = JSON.parse_string(zeile)
		if not (p is Dictionary):
			continue
		var wer := str(p.get("anfuehrer", "brakk")) + ("+figur" if bool(p.get("figur", false)) else "")
		gefunden[wer] = true
		if wer != anf:
			anderer += 1
			continue
		if str(p.get("ergebnis", "")) in ["kein_start", "abbruch"]:
			abbrueche += 1
			continue
		var m := str(p.get("modell", "E0"))
		var sa := ZUFALL if str(p.get("kaufplan", "?")) == ZUFALL else "%s:%s" % [str(p.get("wallform", "-")), str(p.get("kaufplan", "?"))]
		if str(p.get("wallform", "")) == "Paul":
			sa = str(p["kaufplan"])
		if not daten.has(m):
			daten[m] = {}
		if not daten[m].has(sa):
			daten[m][sa] = []
		daten[m][sa].append(p)
		gesamt += 1
		if Nachspiel.ist_spielart(sa):
			if not pauls.has(sa):
				pauls.append(sa)
		elif sa != ZUFALL and not spielarten.has(sa):
			spielarten.append(sa)
	if gesamt == 0:
		print("Keine Partien mit Anführer „%s“ in %s (vorhanden: %s)" % [anf, datei, ", ".join(PackedStringArray(gefunden.keys()))])
		quit(1)
		return
	modelle = daten.keys()
	modelle.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	spielarten.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	pauls.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var datum := Time.get_date_string_from_system()
	md.append("# Ampel: Economy-Modelle × Spielarten (%s)" % datum)
	md.append("")
	md.append("Lauf `ucb-%s`, Anführer **%s**, %d Partien.%s%s" % [name, anf, gesamt,
		(" %d Partien anderer Anführer-Varianten nicht ausgewertet." % anderer) if anderer > 0 else "",
		(" %d abgebrochene Partien nicht mitgezählt." % abbrueche) if abbrueche > 0 else ""])
	md.append("")
	md.append("Nur Befunde. In allen Werten je Modell zählt jede Spielart gleich viel (UCB gibt guten Armen mehr Partien). Zufalls-Käufer und P-Partien zählen in keiner Ampel mit. Jedes Modell spielt auf anderen Samen: kleine Unterschiede bei wenigen Partien sagen nichts.")
	md.append("")
	_modell_liste()
	_raster()
	_paul_linie()
	_ampeln()
	_kauf_zeitplan()
	_polster()
	_zins_verlauf()
	_einnahmen()
	_stufen_wahlen()
	_rangliste()
	_verlauf()
	_listen()
	var ordner := ProjectSettings.globalize_path("res://labor/berichte")
	DirAccess.make_dir_recursive_absolute(ordner)
	var ziel := ordner.path_join("%s-ampel-%s.md" % [datum, name])
	var f := FileAccess.open(ziel, FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f.close()
	print("Bericht: ", ziel, " (", gesamt, " Partien)")
	quit()


# ------------------------------------------------------------------ Hilfen

static func _mittel(werte: Array) -> float:
	if werte.is_empty():
		return NAN
	var s := 0.0
	for w in werte:
		s += float(w)
	return s / werte.size()


## Median über [[Wert, Gewicht], ...]; NAN, wenn leer.
static func _gew_median(paare: Array) -> float:
	if paare.is_empty():
		return NAN
	var p := paare.duplicate()
	p.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var summe := 0.0
	for x: Array in p:
		summe += float(x[1])
	var lauf := 0.0
	for i in p.size():
		lauf += float(p[i][1])
		if lauf > summe / 2.0 + 1e-9:
			return float(p[i][0])
		if absf(lauf - summe / 2.0) <= 1e-9 and i + 1 < p.size():
			return (float(p[i][0]) + float(p[i + 1][0])) / 2.0
	return float(p[p.size() - 1][0])


static func _median(werte: Array) -> float:
	return _gew_median(werte.map(func(w: Variant) -> Array: return [float(w), 1.0]))


static func _zahl(w: float, stellen: int = 1) -> String:
	if is_nan(w):
		return "–"
	if absf(w - roundf(w)) < 0.05:
		return str(int(roundf(w)))
	return ("%.*f" % [stellen, w]).replace(".", ",")


## JSON liest jede Zahl als Kommazahl: ganze wieder ohne „.0“ zeigen.
static func _ganz(v: Variant) -> Variant:
	if v is float and v == roundf(v):
		return int(v)
	if v is Array:
		return (v as Array).map(func(x: Variant) -> Variant: return _ganz(x))
	return v


static func _sieg(p: Dictionary) -> bool:
	return str(p.get("ergebnis", "")) == "sieg"


static func _siegquote(liste: Array) -> float:
	if liste.is_empty():
		return NAN
	return 100.0 * liste.filter(func(p: Dictionary) -> bool: return _sieg(p)).size() / liste.size()


static func _runde(p: Dictionary, nr: int) -> Dictionary:
	for r: Dictionary in p.get("runden", []):
		if int(r.get("runde", 0)) == nr:
			return r
	return {}


## Volle Weglänge (von der Zone durch alle Checkpoints). Ältere Läufe kennen nur den Weg der nächsten Welle – der wird
## kürzer, sobald er an einem verlorenen Checkpoint beginnt.
static func _weg(r: Dictionary) -> float:
	var bau: Dictionary = r.get("bau", {})
	return float(bau.get("weg_voll", bau.get("weglaenge", 0)))


static func _verlust(r: Dictionary) -> float:
	return float(r.get("leben_vorher", 0)) - float(r.get("leben_nachher", r.get("leben_vorher", 0)))


static func _verlust_von_bis(p: Dictionary, von: int, bis: int) -> float:
	var s := 0.0
	for r: Dictionary in p.get("runden", []):
		var nr := int(r.get("runde", 0))
		if nr >= von and nr <= bis:
			s += _verlust(r)
	return s


## Je Spielart eine Liste von Werten (messen gibt je Partie eine Liste zurück, leer = zählt nicht), ohne Zufall.
func _je_spielart(m: String, messen: Callable, nur: Array = []) -> Dictionary:
	var aus := {}
	for sa: String in (nur if not nur.is_empty() else spielarten):
		var werte: Array = []
		for p: Dictionary in (daten[m] as Dictionary).get(sa, []):
			werte.append_array(messen.call(p))
		if not werte.is_empty():
			aus[sa] = werte
	return aus


## Mittel der Spielart-Mittel.
func _gleich_mittel(m: String, messen: Callable, nur: Array = []) -> float:
	var je := _je_spielart(m, messen, nur)
	return _mittel(je.values().map(func(w: Array) -> float: return _mittel(w)))


## Median, jede Spielart mit gleichem Gewicht.
func _gleich_median(m: String, messen: Callable, nur: Array = []) -> float:
	var paare: Array = []
	var je := _je_spielart(m, messen, nur)
	for sa: String in je:
		var werte: Array = je[sa]
		for w in werte:
			paare.append([float(w), 1.0 / werte.size()])
	return _gew_median(paare)


func _liste(m: String, sa: String) -> Array:
	return (daten[m] as Dictionary).get(sa, [])


## Die drei besten Spielarten eines Modells: Siegquote, dann Median der erreichten Runde, dann Wert.
func _beste(m: String) -> Array:
	var reihe: Array = []
	for sa: String in spielarten:
		var l := _liste(m, sa)
		if l.is_empty():
			continue
		reihe.append([sa, _siegquote(l), _median(l.map(func(p: Dictionary) -> int: return int(p.get("runde", 0)))), _mittel(l.map(func(p: Dictionary) -> float: return float(p.get("wert", 0.0))))])
	reihe.sort_custom(func(a: Array, b: Array) -> bool:
		if a[1] != b[1]:
			return a[1] > b[1]
		if a[2] != b[2]:
			return a[2] > b[2]
		return a[3] > b[3])
	return reihe.slice(0, 3).map(func(t: Array) -> String: return t[0])


func _sa_name(sa: String) -> String:
	if sa == ZUFALL:
		return "Zufalls-Käufer"
	if Nachspiel.ist_spielart(sa):
		return "%s %s" % [sa, str(Nachspiel.lade(sa).get("name", "nachgespielte Partie"))]
	var wf: Dictionary = Bauweise.lade_json("wallformen.json")
	var kp: Dictionary = Bauweise.lade_json("kaufplaene.json")
	var w := sa.get_slice(":", 0)
	var k := sa.get_slice(":", 1)
	return "%s %s / %s" % [sa, str((wf.get(w, {}) as Dictionary).get("name", w)), str((kp.get(k, {}) as Dictionary).get("name", k))]


# ------------------------------------------------------------------ Teile des Berichts

func _modell_liste() -> void:
	md.append("| Modell | Name | Partien | Rundenbonus R1–19 | Änderungen gegen heute (Stand der Datei jetzt) |")
	md.append("|---|---|---:|---:|---|")
	for m: String in modelle:
		var n := 0
		for sa: String in daten[m]:
			n += (daten[m][sa] as Array).size()
		var inhalt: Variant = null
		var pfad: String = Werte.modell_pfad(m)
		if FileAccess.file_exists(pfad):
			inhalt = JSON.parse_string(FileAccess.get_file_as_string(pfad))
		var titel := "–"
		var teile: PackedStringArray = []
		if inhalt is Dictionary:
			titel = str(inhalt.get("_name", "heute" if (inhalt as Dictionary).is_empty() else "–"))
			for k: String in inhalt:
				if not k.begins_with("_"):
					teile.append("%s %s" % [k, _bloecke(inhalt[k]) if k == "BONUS_LISTE" else JSON.stringify(_ganz(inhalt[k]))])
		var summe := "–"
		if inhalt is Dictionary and Werte.lade_modell(pfad) == "":
			var s := 0
			for nr in range(1, 20):
				s += Werte.wellen_bonus(nr)
			summe = str(s)
			Werte.modell_zuruecksetzen()
		md.append("| %s | %s | %d | %s | %s |" % [m, titel, n, summe, ", ".join(teile) if not teile.is_empty() else "–"])
	md.append("")


## [120, 120, 150] → „120×2, 150“
static func _bloecke(liste: Array) -> String:
	var teile: PackedStringArray = []
	var i := 0
	while i < liste.size():
		var j := i
		while j + 1 < liste.size() and liste[j + 1] == liste[i]:
			j += 1
		teile.append("%d%s" % [int(liste[i]), "×%d" % (j - i + 1) if j > i else ""])
		i = j + 1
	return "(ab R1) " + ", ".join(teile)


func _raster() -> void:
	md.append("## a) Raster Modell × Spielart")
	md.append("")
	md.append("Je Feld: **Siegquote** · Median Runde des Ausscheidens (nur Niederlagen) · Partien · Restgold R19 (Median der Sieger: Geld, das in R19 nach dem Einkauf übrig ist).")
	md.append("")
	md.append("| Spielart | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---|%s" % "---|".repeat(modelle.size()))
	var zeilen: Array = spielarten + pauls
	zeilen.append(ZUFALL)
	for sa: String in zeilen:
		var zellen: PackedStringArray = []
		var da := false
		for m: String in modelle:
			var l := _liste(m, sa)
			if l.is_empty():
				zellen.append("–")
				continue
			da = true
			var aus: Array = []
			var gold: Array = []
			for p: Dictionary in l:
				if _sieg(p):
					var r := _runde(p, 19)
					if not r.is_empty():
						gold.append(float(r.get("geld_start", 0)))
				else:
					aus.append(int(p.get("runde", 0)))
			var raus := _median(aus)
			zellen.append("**%.0f %%** · %s · n=%d · %s" % [_siegquote(l), ("R" + _zahl(raus)) if not is_nan(raus) else "–", l.size(), _zahl(_median(gold), 0)])
		if da:
			md.append("| %s | %s |" % [_sa_name(sa), " | ".join(zellen)])
	md.append("")


## Was beim Nachspielen ging: in anderen Modellen fehlt manchmal das Geld, oder ein Feld ist anders belegt.
func _paul_linie() -> void:
	if pauls.is_empty():
		return
	md.append("**Nachgespielte Partien** (je Modell eine Partie – ein Sieg oder eine Niederlage ist hier ein Einzelfall):")
	md.append("")
	md.append("| Partie | Modell | Ergebnis | Leben | Züge gelungen | nicht möglich | erster gescheiterter Zug |")
	md.append("|---|---|---|---:|---:|---:|---|")
	for sa: String in pauls:
		for m: String in modelle:
			for p: Dictionary in _liste(m, sa):
				var a: Dictionary = p.get("aktionen", {})
				var g: Array = p.get("gescheitert", [])
				var erster := "–" if g.is_empty() else "R%d %s: %s" % [int(g[0]["runde"]), g[0]["zug"], g[0]["grund"]]
				md.append("| %s | %s | %s R%d | %d | %d/%d | %d | %s |" % [sa, m, "Sieg" if _sieg(p) else "Niederlage", int(p.get("runde", 0)), int(p.get("leben", 0)), int(a.get("gelungen", 0)), int(a.get("gesamt", 0)), int(p.get("nicht_moeglich", 0)), erster])
	md.append("")


func _ampeln() -> void:
	md.append("## a) Ampeln je Modell")
	md.append("")
	md.append("| Kriterium | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---|%s" % "---|".repeat(modelle.size()))
	var funktionen := _funktionen()
	for i in KRITERIEN.size():
		var zellen: PackedStringArray = []
		for m: String in modelle:
			var e: Array = funktionen[i].call(m)
			zellen.append("%s %s" % [e[0], e[1]] if e[1] != "" else str(e[0]))
		md.append("| %s „%s“ | %s |" % [KRITERIEN[i][0], KRITERIEN[i][1], " | ".join(zellen)])
	md.append("")
	md.append("Schwellen:")
	md.append("")
	for k: Array in KRITERIEN:
		md.append("- **%s %s** – %s" % [k[0], k[1], k[2]])
	md.append("")
	md.append("**K8 – volle Weglänge der Gegner in Feldern**, von der Zone durch alle Checkpoints (Median nach dem Einkauf der Runde, alle Spielarten; die Ampel K8 rechnet nur mit den drei besten):")
	md.append("")
	md.append("| Runde | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---:|%s" % "---:|".repeat(modelle.size()))
	for nr: int in [2, 5, 10, 15]:
		var zellen: PackedStringArray = []
		for m: String in modelle:
			zellen.append(_zahl(_gleich_median(m, func(p: Dictionary) -> Array:
				var r := _runde(p, nr)
				return [] if not r.has("bau") else [_weg(r)])))
		md.append("| %d | %s |" % [nr, " | ".join(zellen)])
	md.append("")
	md.append("**Erdwälle** (alle, auch mit Stellung, Turm oder Tor; Median nach dem Einkauf, jede Spielart gleich viel):")
	md.append("")
	md.append("| Runde | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---:|%s" % "---:|".repeat(modelle.size()))
	for nr: int in [2, 5, 10, 15]:
		var zellen: PackedStringArray = []
		for m: String in modelle:
			zellen.append(_zahl(_gleich_median(m, func(p: Dictionary) -> Array:
				var r := _runde(p, nr)
				return [float(r["bau"]["waelle"])] if (r.get("bau", {}) as Dictionary).has("waelle") else [])))
		md.append("| %d | %s |" % [nr, " | ".join(zellen)])
	md.append("")
	md.append("**Reaktionen je Partie** (Mittel; gezählt werden Bauphasen, in denen die Regel etwas tat; nur Spielarten mit Reaktionsregeln):")
	md.append("")
	md.append("| Regel | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---|%s" % "---:|".repeat(modelle.size()))
	for i in Reaktionen.NAMEN.size():
		var regel: String = Reaktionen.NAMEN[i]
		var zellen: PackedStringArray = []
		for m: String in modelle:
			var w := _gleich_mittel(m, func(p: Dictionary) -> Array:
				return [float(p["reaktionen"].get(regel, 0))] if p.has("reaktionen") else [])
			zellen.append("–" if is_nan(w) else ("%.2f" % w).replace(".", ","))
		md.append("| %s %s | %s |" % [["R1", "R2", "R4", "R3"][i], regel, " | ".join(zellen)])
	md.append("")


func _funktionen() -> Array[Callable]:
	return [_k1, _k2, _k3, _k4, _k5, _k6, _k7, _k8]


func _k1(m: String) -> Array:
	var w := _gleich_mittel(m, func(p: Dictionary) -> Array: return [100.0 if _verlust_von_bis(p, 1, 2) <= 0.0 else 0.0])
	if is_nan(w):
		return [OHNE, ""]
	return [GRUEN if w >= 95.0 else (GELB if w >= 80.0 else ROT), "%.0f %%" % w]


func _k2(m: String) -> Array:
	var w := _gleich_median(m, func(p: Dictionary) -> Array:
		var leer := 0
		var gezaehlt := false
		for r: Dictionary in p.get("runden", []):
			if int(r.get("runde", 0)) < 3:
				continue
			gezaehlt = true
			var zug := int(r.get("zuege", 0)) > 0
			if not r.has("zuege"):
				for art: String in (r.get("ausgaben", {}) as Dictionary):
					if float(r["ausgaben"][art]) > 0.0:
						zug = true
			if not zug:
				leer += 1
		return [leer] if gezaehlt else [])
	if is_nan(w):
		return [OHNE, ""]
	return [GRUEN if w <= 1.0 else (GELB if w <= 3.0 else ROT), _zahl(w)]


func _arm_verlust(m: String, sa: String, von: int, bis: int, ab_erreicht: bool = false) -> float:
	var werte: Array = []
	for p: Dictionary in _liste(m, sa):
		if ab_erreicht and _runde(p, von).is_empty():
			continue
		werte.append(_verlust_von_bis(p, von, bis))
	return _mittel(werte)


func _k3(m: String) -> Array:
	var breit: Array = []
	var sonst: Array = []
	for sa: String in ["W6:K7", "W6:K4"]:
		breit.append(_arm_verlust(m, sa, 3, 8))
	for sa: String in ["W6:K5", "W2:K6"]:
		sonst.append(_arm_verlust(m, sa, 3, 8))
	for w: float in breit + sonst:
		if is_nan(w):
			return [OHNE, "(Spielart fehlt)"]
	var a := _mittel(breit)
	var b := _mittel(sonst)
	var farbe := GRUEN if a - b < -0.5 else (GELB if a - b <= 0.5 else ROT)
	return [farbe, "%s gegen %s" % [_zahl(a), _zahl(b)]]


func _k4(m: String) -> Array:
	var schlechteste := ""
	var teile: PackedStringArray = []
	var fehlt := false
	for sa: String in ["W3:K8", "W6:K11"]:
		var l := _liste(m, sa)
		if l.is_empty():
			fehlt = true
			continue
		var frueh := _arm_verlust(m, sa, 5, 8, true)
		var spaet := _arm_verlust(m, sa, 9, 12, true)
		var q := _siegquote(l)
		var nie := l.all(func(p: Dictionary) -> bool: return _verlust_von_bis(p, 1, 99) <= 0.0)
		var farbe := GELB
		if q <= 0.0 or nie:
			farbe = ROT
		elif not is_nan(frueh) and not is_nan(spaet) and frueh <= 1.0 and spaet >= 2.0 and q >= 30.0:
			farbe = GRUEN
		teile.append("%s %s (R5–8 %s, R9–12 %s, %.0f %%)" % [sa, farbe, _zahl(frueh), _zahl(spaet), q])
		if schlechteste == "" or int(STUFE[farbe]) > int(STUFE[schlechteste]):
			schlechteste = farbe
	if schlechteste == "":
		return [OHNE, "(Spielarten fehlen)"]
	return [schlechteste, "<br>".join(teile) + ("<br>(eine Spielart fehlt)" if fehlt else "")]


func _k5(m: String) -> Array:
	var sparen := _siegquote(_liste(m, "W6:K5"))
	var breit := _siegquote(_liste(m, "W6:K7"))
	if is_nan(sparen) or is_nan(breit):
		return [OHNE, "(Spielart fehlt)"]
	var d := breit - sparen
	var farbe := GRUEN if d >= 10.0 else (GELB if d > 0.0 else ROT)
	return [farbe, "K5 %.0f %% / K7 %.0f %%%s" % [sparen, breit, " (beide ohne Sieg)" if sparen <= 0.0 and breit <= 0.0 else ""]]


static func _kampfarten(r: Dictionary) -> Array:
	var aus: Array = []
	for art: String in (r.get("bau", {}) as Dictionary).get("anzahl", {}):
		if art.begins_with("fabrik:") or art.begins_with("turm:") or art == "batterie" or art == "mg":
			aus.append(art)
	return aus


func _k6(m: String) -> Array:
	var je: Array = []
	var arten := {}
	for sa: String in _beste(m):
		var zahlen: Array = []
		for p: Dictionary in _liste(m, sa):
			var r := _runde(p, 15)
			if not r.has("bau"):
				continue
			var a := _kampfarten(r)
			zahlen.append(a.size())
			for art: String in a:
				arten[art] = true
		if not zahlen.is_empty():
			je.append(_median(zahlen))
	var w := _median(je)
	if is_nan(w):
		return [OHNE, "(niemand erreicht R15)"]
	var namen := arten.keys()
	namen.sort()
	return [GRUEN if w >= 3.0 else (GELB if w >= 2.0 else ROT), "%s (%s)" % [_zahl(w), ", ".join(PackedStringArray(namen))]]


func _k7(m: String) -> Array:
	var w := _gleich_median(m, func(p: Dictionary) -> Array:
		if _sieg(p) or str(p.get("ergebnis", "")).begins_with("bis_runde"):
			return []
		for r: Dictionary in p.get("runden", []):
			if _verlust(r) > 0.0:
				return [int(p.get("runde", 0)) - int(r.get("runde", 0))]
		return [])
	if is_nan(w):
		return [OHNE, "(keine Niederlage)"]
	return [GRUEN if w >= 3.0 else (GELB if w >= 2.0 else ROT), _zahl(w) + (" Runde" if _zahl(w) == "1" else " Runden")]


func _k8(m: String) -> Array:
	var beste := _beste(m)
	if beste.is_empty():
		return [OHNE, ""]
	var laengen: Array = []
	for nr: int in [2, 5, 10]:
		var w := _gleich_median(m, func(p: Dictionary) -> Array:
			var r := _runde(p, nr)
			return [] if not r.has("bau") else [_weg(r)], beste)
		if is_nan(w):
			return [OHNE, "(niemand erreicht R%d)" % nr]
		laengen.append(w)
	var schritte := int(laengen[1] > laengen[0]) + int(laengen[2] > laengen[1])
	return [GRUEN if schritte == 2 else (GELB if schritte == 1 else ROT), "R2 %s → R5 %s → R10 %s" % [_zahl(laengen[0]), _zahl(laengen[1]), _zahl(laengen[2])]]


# ------------------------------------------------------------------ b) Kauf-Zeitplan

static func _meilenstein(p: Dictionary, name: String) -> Array:
	if not p.has("meilensteine"):
		return []
	var r: Variant = (p["meilensteine"] as Dictionary).get(name)
	return [NIE if r == null else float(r)]


func _kauf_zeitplan() -> void:
	md.append("## b) Kauf-Zeitplan")
	md.append("")
	md.append("Runde, in der etwas **zum ersten Mal** da ist. Eine Partie, die es nie erreicht (auch weil sie vorher endet), zählt als „später als alles“; „nie“ heißt also: mindestens die Hälfte erreicht es nicht. In Klammern der Anteil der Partien, die es erreichen, wenn es nicht alle sind. Fabriken zählen ohne die Pilotenfabriken der Batterien. Ältere Läufe ohne Meilensteine: „–“.")
	md.append("")
	var beste := {}
	for m: String in modelle:
		beste[m] = _beste(m)
	for quelle: String in ["beste"] + pauls:
		md.append("**%s:**" % ("Median über die drei besten Spielarten je Modell (jede gleich viel)" if quelle == "beste" else _sa_name(quelle) + " (eine Partie je Modell)"))
		md.append("")
		md.append("| Meilenstein | %s |" % " | ".join(PackedStringArray(modelle)))
		md.append("|---|%s" % "---:|".repeat(modelle.size()))
		for name: String in MEILENSTEIN_NAMEN:
			var zellen: PackedStringArray = []
			for m: String in modelle:
				if quelle != "beste":
					var l := _liste(m, quelle)
					var w: Array = [] if l.is_empty() else _meilenstein(l[0], name)
					zellen.append("–" if w.is_empty() else ("nie" if w[0] >= NIE else "R%d" % int(w[0])))
					continue
				var nur: Array = beste[m]
				var messen := func(p: Dictionary) -> Array: return _meilenstein(p, name)
				var med := NAN if nur.is_empty() else _gleich_median(m, messen, nur)
				if is_nan(med):
					zellen.append("–")
					continue
				var anteil := _gleich_mittel(m, func(p: Dictionary) -> Array:
					return _meilenstein(p, name).map(func(w: float) -> float: return 100.0 if w < NIE else 0.0), nur)
				var text := "nie" if med > 100.0 else "R" + _zahl(med)
				zellen.append(text if anteil > 99.5 else "%s (%.0f %%)" % [text, anteil])
			md.append("| %s | %s |" % [MEILENSTEIN_NAMEN[name], " | ".join(zellen)])
		md.append("")


# ------------------------------------------------------------------ c) Polster

func _polster() -> void:
	md.append("## c) Polster: Gold zu Beginn der Bauphase")
	md.append("")
	md.append("Median der Partien, die die Runde erreichen (P1/P2: ihre eine Partie; „–“ = Runde nicht erreicht). Darunter je Modell seine drei besten Spielarten.")
	md.append("")
	md.append("| Modell | Wer | R5 | R10 | R15 |")
	md.append("|---|---|---:|---:|---:|")
	for m: String in modelle:
		for sa: String in pauls + _beste(m):
			var zellen: PackedStringArray = []
			for nr: int in [5, 10, 15]:
				var werte: Array = []
				for p: Dictionary in _liste(m, sa):
					var r := _runde(p, nr)
					if not r.is_empty():
						werte.append(float(r.get("geld_bauphase", 0)))
				zellen.append(_zahl(_median(werte), 0))
			md.append("| %s | %s | %s |" % [m, sa, " | ".join(zellen)])
	md.append("")


# ------------------------------------------------------------------ d) Zinsen

func _hat_leck_sperre(m: String) -> bool:
	var pfad: String = Werte.modell_pfad(m)
	if not FileAccess.file_exists(pfad):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	return d is Dictionary and bool(d.get("ZINS_LECK_SPERRE", false))


## Nur abgerechnete (überstandene) Runden: [Wert von `feld`], sonst [].
static func _abrechnung(p: Dictionary, nr: int, feld: String) -> Array:
	var r := _runde(p, nr)
	return [float(r.get(feld, 0))] if r.has("zins_leck") else []


func _zins_verlauf() -> void:
	md.append("## d) Gezahlte Zinsen")
	md.append("")
	md.append("Median je Runde über alle Spielarten (jede gleich viel, ohne Zufall und P-Partien); nur überstandene Runden, die abgerechnet wurden. Ältere Läufe ohne Zinsfeld: „–“.")
	md.append("")
	md.append("| Runde | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---:|%s" % "---:|".repeat(modelle.size()))
	for nr in range(1, 21):
		var zellen: PackedStringArray = []
		for m: String in modelle:
			zellen.append(_zahl(_gleich_median(m, func(p: Dictionary) -> Array: return _abrechnung(p, nr, "zins")), 0))
		md.append("| %d | %s |" % [nr, " | ".join(zellen)])
	var summen: PackedStringArray = []
	var sperren: PackedStringArray = []
	for m: String in modelle:
		summen.append(_zahl(_gleich_median(m, func(p: Dictionary) -> Array:
			if not _runde(p, 19).has("zins_leck"):
				return []
			var s := 0.0
			for nr in range(1, 20):
				s += float(_runde(p, nr).get("zins", 0))
			return [s]), 0))
		var anteil := _gleich_mittel(m, func(p: Dictionary) -> Array:
			var aus: Array = []
			for nr in range(1, 21):
				for w: float in _abrechnung(p, nr, "zins_leck"):
					aus.append(100.0 * w)
			return aus)
		sperren.append("–" if is_nan(anteil) else ("%.0f %%" % anteil if _hat_leck_sperre(m) else "keine Sperre"))
	md.append("| **Summe R1–19** (Partien, die R19 überstehen) | %s |" % " | ".join(summen))
	md.append("| **Runden mit Leck-Sperre** (Anteil der abgerechneten) | %s |" % " | ".join(sperren))
	md.append("")


# ------------------------------------------------------------------ e) Rangliste

func _rangliste() -> void:
	md.append("## e) Rangliste der Modelle")
	md.append("")
	var zeilen: Array = []
	var funktionen := _funktionen()
	for m: String in modelle:
		var beste := _beste(m)
		var quote := _mittel(beste.map(func(sa: String) -> float: return _siegquote(_liste(m, sa))))
		var farben := {GRUEN: 0, GELB: 0, ROT: 0, OHNE: 0}
		for i in 7:   # K1–K7
			var e: Array = funktionen[i].call(m)
			farben[e[0]] += 1
		zeilen.append({"m": m, "quote": -1.0 if is_nan(quote) else quote, "beste": beste, "f": farben})
	# Rang nach Ampeln: mehr Grün zuerst, bei Gleichstand weniger Rot
	var ampel_wert := func(z: Dictionary) -> int: return int(z["f"][GRUEN]) * 100 - int(z["f"][ROT])
	for z: Dictionary in zeilen:
		z["rang_ampel"] = 1 + zeilen.filter(func(o: Dictionary) -> bool: return ampel_wert.call(o) > ampel_wert.call(z)).size()
		z["rang_quote"] = 1 + zeilen.filter(func(o: Dictionary) -> bool: return o["quote"] > z["quote"] + 0.001).size()
	zeilen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["rang_quote"] != b["rang_quote"]:
			return a["rang_quote"] < b["rang_quote"]
		return a["rang_ampel"] < b["rang_ampel"])
	md.append("Sortiert nach der Siegquote der drei besten Spielarten; rechts der Rang nach den Ampeln K1–K7 (mehr Grün zuerst, dann weniger Rot; K8 zählt nicht). Die drei besten sind aus denselben Partien ausgesucht – ihre Quote ist eher zu hoch, und bei etwa 30 Partien je Spielart sagen wenige Punkte Abstand nichts.")
	md.append("")
	md.append("| Rang Siegquote | Modell | Siegquote der drei besten (Mittel) | die drei besten | 🟢 | 🟡 | 🔴 | n. a. | Rang Ampeln |")
	md.append("|---:|---|---:|---|---:|---:|---:|---:|---:|")
	for z: Dictionary in zeilen:
		md.append("| %d | %s | %s | %s | %d | %d | %d | %d | %d |" % [z["rang_quote"], z["m"], "–" if z["quote"] < 0.0 else "%.0f %%" % z["quote"], ", ".join(PackedStringArray(z["beste"])), z["f"][GRUEN], z["f"][GELB], z["f"][ROT], z["f"][OHNE], z["rang_ampel"]])
	md.append("")


func _verlauf() -> void:
	md.append("## f) Verlauf je Runde")
	md.append("")
	md.append("Die drei besten Spielarten je Modell (Siegquote, dann erreichte Runde):")
	md.append("")
	var beste := {}
	for m: String in modelle:
		beste[m] = _beste(m)
		md.append("- **%s:** %s" % [m, ", ".join(PackedStringArray((beste[m] as Array).map(func(sa: String) -> String: return "%s (%.0f %%)" % [sa, _siegquote(_liste(m, sa))])))])
	md.append("")
	md.append("**Gold zu Beginn der Bauphase** (Median über die drei besten Spielarten; nur Partien, die die Runde erreichen):")
	md.append("")
	md.append("| Runde | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---:|%s" % "---:|".repeat(modelle.size()))
	for nr in range(1, 20):
		var zellen: PackedStringArray = []
		for m: String in modelle:
			if (beste[m] as Array).is_empty():
				zellen.append("–")
				continue
			zellen.append(_zahl(_gleich_median(m, func(p: Dictionary) -> Array:
				var r := _runde(p, nr)
				return [] if r.is_empty() else [float(r.get("geld_bauphase", 0))], beste[m]), 0))
		md.append("| %d | %s |" % [nr, " | ".join(zellen)])
	md.append("")
	md.append("**Leben verloren je Runde** (Mittel über alle Spielarten; nur Partien, die die Runde erreichen – späte Runden beschreiben also die Überlebenden):")
	md.append("")
	md.append("| Runde | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---:|%s" % "---:|".repeat(modelle.size()))
	for nr in range(1, 20):
		var zellen: PackedStringArray = []
		for m: String in modelle:
			var w := _gleich_mittel(m, func(p: Dictionary) -> Array:
				var r := _runde(p, nr)
				return [] if r.is_empty() else [_verlust(r)])
			zellen.append("–" if is_nan(w) else ("%.2f" % w).replace(".", ","))
		md.append("| %d | %s |" % [nr, " | ".join(zellen)])
	md.append("")


# ------------------------------------------------------------------ Einnahmen (29.11., B2)

const EINNAHMEN: Array[String] = ["zins", "rundenwert", "beute"]


## Summe eines Einnahme-Felds über R1–19; [] = die Partie hat R19 nicht überstanden oder der Lauf kennt die Felder nicht.
static func _summe_19(p: Dictionary, feld: String) -> Array:
	var letzte := _runde(p, 19)
	if not letzte.has("zins_leck") or not letzte.has("rundenwert"):
		return []
	var s := 0.0
	for nr in range(1, 20):
		s += float(_runde(p, nr).get(feld, 0))
	return [s]


func _einnahmen() -> void:
	md.append("## d2) Einnahmen je Runde: Zinsen / Rundenwert / Beute")
	md.append("")
	md.append("Mittel je Runde über alle Spielarten (jede gleich viel, ohne Zufall und P-Partien); nur überstandene Runden. Beute = ausgezahlte Prämien nach Abzug, bei sofortiger Auszahlung die Prämien der Welle. Checkpoint-Gold und Erzadern stehen hier nicht. Ältere Läufe ohne diese Felder: „–“.")
	md.append("")
	md.append("| Runde | %s |" % " | ".join(PackedStringArray(modelle)))
	md.append("|---:|%s" % "---:|".repeat(modelle.size()))
	for nr in range(1, 21):
		var zellen: PackedStringArray = []
		for m: String in modelle:
			var teile: PackedStringArray = []
			for feld in EINNAHMEN:
				teile.append(_zahl(_gleich_mittel(m, func(p: Dictionary) -> Array:
					var r := _runde(p, nr)
					return [float(r.get(feld, 0))] if r.has("rundenwert") and r.has("zins_leck") else []), 0))
			zellen.append(" / ".join(teile))
		md.append("| %d | %s |" % [nr, " | ".join(zellen)])
	md.append("")
	md.append("**Summe R1–19** (Mittel über die Partien, die R19 überstehen):")
	md.append("")
	md.append("| Modell | Zinsen | Rundenwert | Beute | zusammen | davon Beute-Abzug |")
	md.append("|---|---:|---:|---:|---:|---:|")
	for m: String in modelle:
		var werte: Array = []
		for feld: String in EINNAHMEN + (["beute_abzug"] as Array[String]):
			werte.append(_gleich_mittel(m, func(p: Dictionary) -> Array: return _summe_19(p, feld)))
		md.append("| %s | %s | %s | %s | %s | %s |" % [m, _zahl(werte[0], 0), _zahl(werte[1], 0), _zahl(werte[2], 0), _zahl(werte[0] + werte[1] + werte[2], 0), _zahl(werte[3], 0)])
	md.append("")


# ------------------------------------------------------------------ Stufen v2 (29.11.)

const WAHL_TRUPPEN := {"technogunner": "Technogunner", "scharfschuetze": "Scharfschütze", "plasmawerfer": "Plasmawerfer"}


## Gold und Schaden einer Truppe in einer Partie: Ausbauten ihrer Fabriken plus ihr Anteil an den Fabrikkäufen (nach der
## Zahl ihrer Fabriken am Ende); Schaden nach quellen_der_welle (Quelle „fabrik:<truppe>“, auch aus dem Turm).
static func _truppe_in_partie(p: Dictionary, typ: String) -> Array:
	var schaden := 0.0
	var stufen_gold := 0.0
	var fabrik_gold := 0.0
	var eigene := 0.0
	var alle := 0.0
	for r: Dictionary in p.get("runden", []):
		schaden += float(((r.get("quellen", {}) as Dictionary).get("fabrik:" + typ, {}) as Dictionary).get("schaden", 0.0))
		var aus: Dictionary = r.get("ausgaben", {})
		stufen_gold += float(aus.get("stufe:fabrik:" + typ, 0.0))
		fabrik_gold += float(aus.get("fabrik", 0.0))
		var anzahl: Dictionary = (r.get("bau", {}) as Dictionary).get("anzahl", {})
		var jetzt := 0.0
		for art: String in anzahl:
			if art.begins_with("fabrik:"):
				jetzt += float(anzahl[art])
		if jetzt > 0.0:
			alle = jetzt
			eigene = float(anzahl.get("fabrik:" + typ, 0.0))
	return [schaden, stufen_gold + (fabrik_gold * eigene / alle if alle > 0.0 else 0.0)]


func _stufen_wahlen() -> void:
	var zeilen: PackedStringArray = []
	for m: String in modelle:
		var je := {}   # "typ|stufe|karte" -> [Partien, Siege, Schaden, Gold]
		for sa: String in spielarten:
			for p: Dictionary in _liste(m, sa):
				var wahlen: Dictionary = p.get("stufen_wahl", {})
				for typ: String in wahlen:
					var tp := _truppe_in_partie(p, typ)
					for nr: String in wahlen[typ]:
						var k := "%s|%s|%s" % [typ, nr, str(wahlen[typ][nr])]
						if not je.has(k):
							je[k] = [0, 0, 0.0, 0.0]
						je[k][0] += 1
						je[k][1] += 1 if _sieg(p) else 0
						je[k][2] += float(tp[0])
						je[k][3] += float(tp[1])
		var schluessel: Array = je.keys()
		schluessel.sort()
		for k: String in schluessel:
			var teile := k.split("|")
			var eintrag: Dictionary = Werte.STUFE_2_WAHL[teile[0]].get(teile[2], {}) if teile[1] == "2" else Werte.stufe_3_eintrag(teile[0], teile[2])
			var w: Array = je[k]
			zeilen.append("| %s | %s | %s | %s | %d | %.0f %% | %s |" % [m, WAHL_TRUPPEN.get(teile[0], teile[0]), teile[1], str(eintrag.get("name", teile[2])),
				w[0], 100.0 * w[1] / maxi(w[0], 1), _zahl(w[2] / w[3], 1) if w[3] > 0.0 else "–"])
	if zeilen.is_empty():
		return   # kein Lauf mit Stufen v2
	md.append("## Stufen v2: je Truppe und Karte")
	md.append("")
	md.append("Bauweisen ohne Zufalls-Käufer und P-Partien. Eine Partie zählt bei jeder Karte, die sie gekauft hat (je Truppe und Stufe eine, aus dem Samen gewürfelt; „Besatzung“ nur, wenn ein passender Turm frei stand). **Nur als Ausreißer-Suche lesen:** Der Bot stellt keine Kombinationen auf, und eine Partie mit mehreren Truppen zählt bei allen ihren Karten. Schaden je Gold = Schaden der Truppe / (ihre Ausbauten + ihr Anteil an den Fabrikkäufen). Pfützen und der Turm-Anteil von Feuerleitung und Späher zählen beim Turm, nicht bei der Truppe.")
	md.append("")
	md.append("| Modell | Truppe | Stufe | Karte | Partien | Siegquote | Schaden je Gold |")
	md.append("|---|---|---|---|---:|---:|---:|")
	md.append_array(zeilen)
	md.append("")


func _listen() -> void:
	md.append("## g) Listen")
	md.append("")
	md.append("**Spielart verliert in allen Modellen** (Siegquote unter 10 % in jedem Modell, in dem sie gespielt wurde):")
	md.append("")
	var treffer := 0
	for sa: String in spielarten:
		var teile: PackedStringArray = []
		var alle := true
		for m: String in modelle:
			var l := _liste(m, sa)
			if l.is_empty():
				continue
			teile.append("%s %.0f %% (n=%d)" % [m, _siegquote(l), l.size()])
			if _siegquote(l) >= 10.0:
				alle = false
		if alle and not teile.is_empty():
			md.append("- %s: %s%s" % [_sa_name(sa), ", ".join(teile), "" if teile.size() == modelle.size() else " – nicht in allen Modellen gespielt"])
			treffer += 1
	if treffer == 0:
		md.append("- keine")
	md.append("")
	md.append("**Modell verliert mit allen Spielarten** (jede Spielart unter 10 % Sieg):")
	md.append("")
	treffer = 0
	for m: String in modelle:
		var da := spielarten.filter(func(sa: String) -> bool: return not _liste(m, sa).is_empty())
		if not da.is_empty() and da.all(func(sa: String) -> bool: return _siegquote(_liste(m, sa)) < 10.0):
			md.append("- %s (%d Spielarten gespielt)" % [m, da.size()])
			treffer += 1
	if treffer == 0:
		md.append("- keines")
