class_name Tipps
extends RefCounted
## Tipps für das Ladebild (ein Tipp je Ladevorgang) und die Web-Ladeseite (wechseln alle ~4 s).
## Eine Quelle: werkzeuge/marke_bauen.gd schreibt dieselbe Liste in web/shell.html. Je Tipp höchstens 70 Zeichen,
## keine Kombinations-Tipps („X passt gut zu Y“). Grundlage: die Texte der Übersicht [I] und der Brakk-Hilfe.

## Grundlagen zuerst – Vollbild, Einstellungen, Tutorial, Freischaltungen. Ladebild und Titelbild ziehen sie
## bevorzugt (GRUNDLAGEN_ANTEIL), damit Neue sie früh sehen.
## Der Vollbild-Tipp bleibt der erste: Die Web-Ladeseite beginnt am PC im Fenster mit ihm (web/shell.html), das Ladebild
## erkennt ihn am Anfang „[F11]“ (11.12.).
const GRUNDLAGEN := [
	"[F11] schaltet Vollbild. Im Fenster wird es eng – Vollbild lohnt sich.",
	"Einstellungen im Hauptmenü: Vollbild, Lautstärke, Steuerung, Sprache.",
	"Neu hier? Das Tutorial steht im Hauptmenü, später unter „Spielen“.",
	"Neue Anführer schaltest du über Erfolge frei – Profil → Erfolge.",
	"Der Brakk-Modus öffnet sich, sobald du Brakk einmal aufstellst ([8]).",
	"Der Phantom-Modus öffnet sich nach deinem ersten Sieg in Runde 20.",
	"[I] öffnet im Spiel die Übersicht: Gegner, Truppen, Bauten, Regeln.",
]
const GRUNDLAGEN_ANTEIL := 0.6

const LISTE := [
	"Erdwälle lenken die Myriaden um – ein langer Weg kostet sie Zeit.",
	"Erdwälle ziehst du mit gehaltener Maustaste in einem Zug.",
	"Ein Erdwall wird zum Formturm: Die Wälle drumherum bestimmen ihn.",
	"Erdwall-Kreuzung: Der Funkturm lässt Stellungen schneller feuern.",
	"Auf Stufe 3 wählt jeder Turm eine von zwei Fähigkeiten.",
	"Eine Fabrik hält zwei Truppen. Stufe 1 legt sie auf eine Truppe fest.",
	"Klick auf eine Truppe oder einen Turm zeigt die Reichweite.",
	"Rot schraffiert heißt: in Reichweite, aber die Sicht ist versperrt.",
	"Leertaste startet die Welle, [F] schaltet das Tempo bis ×3.",
	"Halte [Tab] gedrückt: Die Schadensliste zeigt, wer wirklich trifft.",
	"Rechtsklick reißt ab. In derselben Bauphase gibt es alles zurück.",
	"[I] öffnet die Übersicht: alle Gegner mit ihren Gegenmitteln.",
	"Ab Welle 5 gibt es Checkpoints. Gegner müssen sie 3 s lang halten.",
	"Der letzte Checkpoint ist Pflicht: Zur Basis geht es nur über ihn.",
	"Brakk-Modus: [WASD] laufen, Leertaste springen, Klick schießen.",
	"Brakk-Modus: Schau eine Mauer an und drück [E] – eine Lichttreppe.",
	"Brakk-Modus: Während der Rolle gehen Schüsse durch dich hindurch.",
	"Brakk-Modus: [F] an der Basis öffnet das Lichtterminal.",
	"Brakk-Modus: Deine Ringe bestimmen, welche Truppe die Fabriken bauen.",
	"Brakk-Modus: [Enter] startet die Welle vor dem Ende des Countdowns.",
	"Befehl 24: [F] sabotiert, [C] legt eine Sprengladung.",
	"Befehl 24: Halte [E], um einen Benannten auszuschalten.",
]


static func zufall() -> String:
	if randf() < GRUNDLAGEN_ANTEIL:
		return str(GRUNDLAGEN[randi() % GRUNDLAGEN.size()])
	return str(LISTE[randi() % LISTE.size()])


## Alle Tipps (Web-Ladeseite: Grundlagen vorn).
static func alle() -> Array:
	return GRUNDLAGEN + LISTE
