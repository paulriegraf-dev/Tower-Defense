class_name Tipps
extends RefCounted
## Tipps für das Ladebild (ein Tipp je Ladevorgang) und die Web-Ladeseite (wechseln alle ~4 s).
## Eine Quelle: werkzeuge/marke_bauen.gd schreibt dieselbe Liste in web/shell.html. Je Tipp höchstens 70 Zeichen,
## keine Kombinations-Tipps („X passt gut zu Y“). Grundlage: die Texte der Übersicht [I] und der Brakk-Hilfe.

## Ein Eintrag gilt überall; als Paar [am PC, am Handy] hat er dort eine eigene Fassung („“ = am Handy weglassen).

## Grundlagen zuerst – Vollbild, Einstellungen, Tutorial, Freischaltungen. Ladebild und Titelbild ziehen sie
## bevorzugt (GRUNDLAGEN_ANTEIL), damit Neue sie früh sehen.
## Der Vollbild-Tipp bleibt der erste: Die Web-Ladeseite beginnt am PC im Fenster mit ihm (web/shell.html), das Ladebild
## erkennt ihn am Anfang „[F11]“ (11.12.).
const GRUNDLAGEN := [
	["[F11] schaltet Vollbild. Im Fenster wird es eng – Vollbild lohnt sich.", ""],
	"Einstellungen im Hauptmenü: Vollbild, Lautstärke, Steuerung, Sprache.",
	"Neu hier? Das Tutorial steht im Hauptmenü, später unter „Spielen“.",
	"Neue Anführer schaltest du über Erfolge frei – Profil → Erfolge.",
	["Der Brakk-Modus öffnet sich, sobald du Brakk einmal aufstellst ([8]).", "Der Brakk-Modus öffnet sich, sobald du Brakk einmal aufstellst."],
	"Der Phantom-Modus öffnet sich nach deinem ersten Sieg in Runde 20.",
	["[I] öffnet im Spiel die Übersicht: Gegner, Truppen, Bauten, Regeln.", "Das Buch oben rechts öffnet die Übersicht: Gegner, Truppen, Bauten."],
]
const GRUNDLAGEN_ANTEIL := 0.6

const LISTE := [
	"Erdwälle lenken die Myriaden um – ein langer Weg kostet sie Zeit.",
	["Erdwälle ziehst du mit gehaltener Maustaste in einem Zug.", "Erdwälle ziehst du vom gelben Feld aus, der Haken baut die Linie."],
	"Ein Erdwall wird zum Formturm: Die Wälle drumherum bestimmen ihn.",
	"Erdwall-Kreuzung: Der Funkturm lässt Stellungen schneller feuern.",
	"Auf Stufe 2 und 3 wählt jeder Turm eine von drei Fähigkeiten.",
	"Eine Fabrik hält zwei Truppen. Stufe 1 legt sie auf eine Truppe fest.",
	["Klick auf eine Truppe oder einen Turm zeigt die Reichweite.", "Tippe eine Truppe oder einen Turm an und du siehst die Reichweite."],
	"Rot schraffiert heißt: in Reichweite, aber die Sicht ist versperrt.",
	["Leertaste startet die Welle, [F] schaltet das Tempo bis ×3.", ""],
	["Halte [Tab] gedrückt: Die Schadensliste zeigt, wer wirklich trifft.", "Die Schadensliste oben rechts zeigt, wer wirklich trifft."],
	["Rechtsklick reißt ab. In derselben Bauphase gibt es alles zurück.", "Langes Drücken reißt ab. In derselben Bauphase gibt es alles zurück."],
	["[I] öffnet die Übersicht: alle Gegner mit ihren Gegenmitteln.", ""],
	"Ab Welle 5 gibt es Checkpoints. Gegner müssen sie 3 s lang halten.",
	"Der letzte Checkpoint ist Pflicht: Zur Basis geht es nur über ihn.",
	["Brakk-Modus: [WASD] laufen, Leertaste springen, Klick schießen.", ""],
	["Brakk-Modus: Schau eine Mauer an und drück [E] – eine Lichttreppe.", ""],
	"Brakk-Modus: Während der Rolle gehen Schüsse durch dich hindurch.",
	["Brakk-Modus: [F] an der Basis öffnet das Lichtterminal.", ""],
	"Brakk-Modus: Deine Ringe bestimmen, welche Truppe die Fabriken bauen.",
	["Brakk-Modus: [Enter] startet die Welle vor dem Ende des Countdowns.", ""],
	["Befehl 24: [F] sabotiert, [C] legt eine Sprengladung.", ""],
	["Befehl 24: Halte [E], um einen Benannten auszuschalten.", ""],
]


static func zufall() -> String:
	return str((grundlagen() if randf() < GRUNDLAGEN_ANTEIL else fassung(LISTE, Touch.ohne_maus())).pick_random())


static func grundlagen() -> Array:
	return fassung(GRUNDLAGEN, Touch.ohne_maus())


## Die Tipps einer Liste für PC oder Handy.
static func fassung(liste: Array, handy: bool) -> Array:
	var aus: Array = []
	for e: Variant in liste:
		var t := str(e[1 if handy else 0]) if e is Array else str(e)
		if t != "":
			aus.append(t)
	return aus


## Alle Tipps (Web-Ladeseite: Grundlagen vorn).
static func alle(handy: bool = false) -> Array:
	return fassung(GRUNDLAGEN + LISTE, handy)
