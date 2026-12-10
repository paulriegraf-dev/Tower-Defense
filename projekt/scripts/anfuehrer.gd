class_name Anfuehrer
extends RefCounted
## 19.11.: Anführer (Schritt 2b). Vor jeder Partie wird einer gewählt (Startmenü → Spielen → Los, auch Herausforderungen);
## seine Perks gelten ab Runde 1. Hier stehen nur Liste und Texte – alle Zahlen liegen in werte.gd, Block „Anführer“
## (ANFUEHRER_STANDARD = Regeln wie bisher = Brakk, ANFUEHRER_WERTE je Anführer). Der laufende steht in Werte.anfuehrer.
## Freischalten: über den Erfolg in „erfolg“ (leer = immer frei). „rangliste“ false: keine Rangliste, keine Phantome.
## Figuren (Slot [8]): Brakk, seit 7.12. (Block F1) auch Sonde 7 und Irrtürmer (Werte.af("figur"), Werte.FIGUREN); Paul hat keine.
## Felder: id, name, initiale (Porträt-Platzhalter), farbe, kurz, perks, nachteile, genauer, erfolg, rangliste.
## 2.12. (Block K7): perks und nachteile je Punkt höchstens 34 Zeichen (eine Zeile in der Anführerwahl, vier Kacheln);
## „genauer“ (Zahlen dazu) steht nur in der Übersicht [I] → Anführer.
## 9.12. (Paul): In der Anführerwahl keine Preise und keine Tasten mehr (Figur, neue Türme, Stufen) – die erfährt man im
## Spiel. Brakk steht ausdrücklich für den Grundmodus.

const LISTE: Array[Dictionary] = [
	{"id": "brakk", "thema": "Der Grundmodus", "name": "Brakk", "initiale": "B", "farbe": Color("7fe0ff"), "portraet": "res://assets/neu/ui/portraet_brakk.png",   # 8.12. (Paul): modernisiert im Stil von Irrtürmer und Sonde 7 (PixelLab, 48 px; vorheriges als portraet_brakk_alt.png)
		"kurz": "Kommandant des Technoclans – der Grundmodus.",
		"perks": ["Figur Brakk mit Klonmaschine", "Alle Bauwerke, alle Türme", "Fabriken und Türme bis Stufe 3", "Gratis-Wälle, -Stellung je Runde", "Das Spiel ohne Sonderregeln"],
		"nachteile": ["Keine: der Allrounder"],
		"genauer": ["Die Figur Brakk gibt es einmal je Partie."],
		"erfolg": "", "rangliste": true},
	{"id": "irrtuermer", "thema": "Der Tüftler – lässt Türme die Arbeit machen und baut sie zu etwas Neuem um", "name": "Irrtürmer", "initiale": "I", "farbe": Color("ffd34d"), "portraet": "res://assets/neu/ui/portraet_irrtuermer.png",   # 7.12. (Paul): neues Porträt (48 px; altes als portraet_irrtuermer_alt.png)
		"kurz": "Ingenieur, der auf Türme setzt.",
		"perks": ["Figur Irrtürmer", "Stufe 4: Turm verwandeln", "Truppenturm und PliPlop 3cK", "Turm-Stufen 25 % billiger", "Türme schießen auch ohne Stütze", "7 Erdwälle je Runde"],   # 7.12. (Paul 7.12., I1); 9.12.: ohne Preise
		"nachteile": ["Höchstens 4 Fabriken"],   # 9.12. (Paul): 4 statt 3, Fabrik-Stufen ohne Aufschlag
		"genauer": ["Figur Irrtürmer (einmal je Partie): Fingerpistole, [Q] Überladung, [E] PliPlop rufen, [R] Großer Plop.",
			"Turm-Stufe 4: je Turmart eine von zwei Verwandlungen, höchstens zwei Stufe-4-Türme je Art.", "Truppenturm: je Gunner ein Lauf, Pilot repariert mit Werkstatt-Ausbau über die Erdwälle.", "Jede Bauphase 7 Gratis-Erdwälle (ungenutzte verfallen).", "PliPlop 3cK steht auf einem Einzelwall und hat drei Pfade. Der erste kostet 100, jeder weitere das Doppelte – ohne Obergrenze."],   # 7.12. (Paul 7.12., I1)
		"erfolg": "baumeister", "rangliste": true},
	{"id": "sonde7", "thema": "Der Frontsoldat – hält die Linie mit Infanterie und MG-Nestern, Seite an Seite mit seinen Leuten", "name": "Sonde 7", "initiale": "7", "farbe": Color("6ee6ff"), "portraet": "res://assets/neu/ui/portraet_sonde7.png",   # 7.12. (Paul): neues Porträt (48 px; altes als portraet_sonde7_alt.png)
		"kurz": "Setzt auf Infanterie und MG-Nester.",
		"perks": ["Figur Sonde 7", "Fabriken zum halben Preis", "Ausbau gleich auf Stufe 2", "Fabrik-Stufen 25 % billiger", "MG-Stellung mit Ausbau", "Elite-Truppen auf Stufe 4"],   # 9.12.: ohne Preise
		"nachteile": ["Nur 1 Truppe je Fabrik", "Türme: nur Funk und Heil (Stufe 3)", "Kein Schildgenerator", "Keine Gratis-Stellung"],   # 7.12. (Paul 7.12., S1); 9.12. (Paul): nur Funk- und Heilturm, dafür bis Stufe 3
		"genauer": ["Figur Sonde 7 (einmal je Partie): Maschinenpistole, [Q] Schrotflinte, [E] Heilpuls, [R] Schweben.",
			"Türme: nur Funkturm (Kreuzung) und Heilturm (Treppe), beide bis Stufe 3.",
			"MG-Ausbau: 50 / 100 / 225. Das Nest feuert in Stößen (6 s) und kühlt dann ab (8 s).",
			"Die Truppe im Nest bringt ihre Art und ihre Stufe-2-Karte mit.",
			"Kein Nachschub an Gratis-Stellungen: jede MG-Stellung kostet 50.",
			"Namhaft: 6 Marken (Verluste in der Nähe) geben einen Namen, höchstens 3 zugleich. Draußen +30 % Schaden und Leben, Truppen daneben feuern 10 % schneller.",
			"Truppen überleben die Runde und warten am HQ. Fällt eine, baut die Fabrik neu (ab 0 Marken).",
			"Elite nur mit namhafter Truppe: +50 % Leben, +40 % Schaden, draußen Bollwerk / Phantomschütze / Inferno.", "Auch eine spezialisierte Fabrik hält nur 1 Truppe."],
		"erfolg": "ausbilder", "rangliste": true},
	{"id": "paul", "thema": "Der Glücksritter – Koffer, Gold und Deals, die gut gehen. Meistens.", "name": "Paul", "initiale": "P", "farbe": Color("ffb070"), "portraet": "res://assets/neu/ui/portraet_paul.png",   # 30.11. (Paul): lila Hoodie, blond, breites Grinsen (PixelLab, paul_kandidaten/paul_3 – Oberkörper-Porträt, orangeblond); 8.12. (Paul): gespiegelt, blickt jetzt in die andere Richtung
		"kurz": "Zum Spaß: Koffer, Gold und Unsinn.",
		"perks": ["Figur Paul", "Aufträge und Beförderungen", "Zinsen steigen mit dem Konto", "Goldene Munition", "Pauls Laden: 5 Bauten", "Türme und Fabriken bis Stufe 4"],   # 9.12.: ohne Preise und Zusätze; 9.12. (Paul): Stufe 4, höchstens 9 Zeilen (sonst überlappt die Fußzeile)
		"nachteile": ["10 statt 15 Leben", "Durchbruch: −3 % Budget", "Deals mit Haken strafen"],
		"genauer": ["Koffer: je Bauphase 3 Auftragskarten, eine nehmen (ab Runde 10 zwei). Viel Geld lockt seltene Karten.",
			"Erfüllte Aufträge geben Marken; volle Leiste = Beförderung, 1 von 3 Perks.",
			"Zinsen: 2 % bis 100, 5 % bis 250, 8 % bis 500, 12 % bis 1000, darüber 16 %. Ein Leck kostet die Zinsen der Runde.",
			"Goldene Munition: +1 % eigener Schaden je 50 Gold beim Wellenstart.",
			"Plünderung: Jeder Gegner, der durchbricht, nimmt 3 % deines Budgets mit – bei 1000 Gold sind das 30, bei 2000 schon 60. Viel Geld horten lohnt sich also nur, wenn nichts durchkommt.",
			"Figur Paul (150): schnipst Goldmünzen, sammelt Kleingeld. [Q] Schmiergeld, [E] Koffer-Wurf, [R] Reality Shift (einmal je Partie).",
			"Laden ([8] oder Klick auf Pauls Bild, sobald die Figur steht): Kapselautomat, Kredithai, Sparschwein, Inkassobüro, Mautstelle – auf freien Erdwällen. Paul läuft hin und baut selbst. Sie steigen mit Pauls Titel.",
			"Türme bis Stufe 4 (wie Irrtürmer) und Fabriken bis Stufe 4 mit Elite-Truppe (wie Sonde 7, ohne Namhafte).",
			"Zählt nicht für Rangliste und Phantome."],
		"erfolg": "deutscher_sparer", "rangliste": false},
]


static var _portraets := {}

## 21.11. (Paul): Porträt eines Anführers (null = noch keins, dann zeigt die Kachel die Initiale). Einmal geladen und
## gemerkt – das Startmenü lädt alle beim Aufbau vor, damit das Bild beim ersten Zeichnen schon da ist.
static func portraet(id: String) -> Texture2D:
	if not _portraets.has(id):
		var pfad := str(eintrag(id).get("portraet", ""))
		_portraets[id] = load(pfad) if pfad != "" and ResourceLoader.exists(pfad) else null
	return _portraets[id]


## 9.12. (Paul: gesperrte Helden neugierig machen, nicht alles zeigen): verschlüsseltes Porträt – grob verpixelt (6×6),
## entsättigt, abgedunkelt und lila getönt, mit Abtastzeilen. Man ahnt eine Gestalt, erkennt aber niemanden.
static var _verdeckt := {}

static func verdeckt(id: String) -> Texture2D:
	if _verdeckt.has(id):
		return _verdeckt[id]
	var p := portraet(id)
	var tex: Texture2D = null
	if p != null:
		var b := p.get_image()
		if b.is_compressed():
			b.decompress()
		b.convert(Image.FORMAT_RGBA8)
		var w := b.get_width()
		var h := b.get_height()
		b.resize(6, 6, Image.INTERPOLATE_BILINEAR)
		b.resize(w, h, Image.INTERPOLATE_NEAREST)
		for y in h:
			for x in w:
				var c := b.get_pixel(x, y)
				var l := c.get_luminance() * 0.45
				var f := Color(0.16 + l * 0.6, 0.1 + l * 0.5, 0.3 + l * 0.9, c.a)
				if y % 3 == 0:
					f = f.darkened(0.35)
				b.set_pixel(x, y, f)
		tex = ImageTexture.create_from_image(b)
	_verdeckt[id] = tex
	return tex


## Grobes Thema eines Helden (für gesperrte: statt Perks und Nachteilen).
static func thema(id: String) -> String:
	return str(eintrag(id).get("thema", ""))


static func eintrag(id: String) -> Dictionary:
	for a: Dictionary in LISTE:
		if str(a["id"]) == id:
			return a
	return LISTE[0]


## Unbekannt oder leer (alte Phantome, alte Zwischenstände) = Brakk.
static func gueltig(id: String) -> String:
	for a: Dictionary in LISTE:
		if str(a["id"]) == id:
			return id
	return "brakk"


static func name(id: String) -> String:
	return str(eintrag(id)["name"])


## Freigeschaltet? Brakk immer; sonst über seinen Erfolg.
static func frei(id: String) -> bool:
	var e := str(eintrag(id)["erfolg"])
	return e == "" or Profil.hat_erfolg(e) or Profil.hat_code("allesfrei")   # 20.11.: Entwicklercode


## 20.11.: Nur per Code frei (Code „allesfrei“ oder Erfolg aus dem Code „erfolge“) – dann keine Rangliste, keine Phantome.
static func per_code(id: String) -> bool:
	var e := str(eintrag(id)["erfolg"])
	return e != "" and not Profil.erfolg_verdient(e)


static func ranglistenfaehig(id: String) -> bool:
	return bool(eintrag(id)["rangliste"])


## Wie der gesperrte Anführer freigeschaltet wird: Name des Erfolgs, beim versteckten nur als Tipp.
static func freischalt_text(id: String) -> String:
	var e := Erfolge.eintrag(str(eintrag(id)["erfolg"]))
	if e.is_empty():
		return ""
	return ("Tipp: " if bool(e["versteckt"]) else "Erfolg: ") + str(e["name"])
