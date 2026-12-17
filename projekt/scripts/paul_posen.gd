class_name PaulPosen
extends RefCounted
## Pauls Zauberposen in der Schultersicht (Werte.HL_ZAUBERPOSEN): je Zauber eine von sechs Posen statt der einen
## Zaubergeste, getönt in der Elementfarbe, mit eigenem Klang. Die Pose dauert so lange wie das Zaubern
## (Werte.PAUL_EGO.zauber.cast); ihr Höhepunkt (Bild 4 von 7) fällt wie beim alten Streifen auf _wirkt_t.
## Ausnahmen: Geldwirbel wirkt sofort (kurze Stoßpose), Inflation hält die Himmelspose länger, Sturmlauf zeigt keine
## Ganzkörperpose (Paul rennt los, nur der Oberkörper stößt). Gratiszauber der Walzen zeigen keine Pose.

const POSE := {
	"muenzfaecher": "wurf", "wuerfelwurf": "wurf", "gluecksbombe": "wurf", "falschgeld": "wurf", "kurssturz": "wurf",
	"bannkreis": "aufstellen", "schmiergeld": "aufstellen", "pfaendung": "aufstellen", "spiegel": "aufstellen",
	"goldregen": "himmel", "inflation": "himmel", "echosturm": "himmel",
	"geldwirbel": "stoss", "schnellfeuer": "stoss", "sturmlauf": "stoss",
	"doppelgaenger": "selbst", "zaubertrick": "selbst", "zahltag": "selbst",
	"jackpot": "automat",
}
const LAENGER := {"inflation": 1.3}   # Faktor auf die Zauberdauer
const SOFORT_DAUER := 0.35            # Geldwirbel: wirkt gleich, kurze Pose


## Pose für `spell` (Element `element`, Dauer `dauer`) an der Schulterfigur; false = keine Pose (alte Geste nutzen).
static func zeige(ego: EgoModus, spell: String, element: String, dauer: float) -> bool:
	if not Werte.HL_ZAUBERPOSEN or ego.schulter == null or not POSE.has(spell):
		return false
	var name := "pose_" + str(POSE[spell])
	if not ego.schulter.hat(name):
		return false
	var d := SOFORT_DAUER if PaulZauber.SOFORT.has(spell) else dauer * float(LAENGER.get(spell, 1.0))
	if spell == "sturmlauf":
		ego.schulter.aktion("geste", d)   # Oberkörper stößt, die Beine rennen weiter
	else:
		ego.schulter.aktion(name, d)
	ego.schulter.toenen(PaulZauber.FARBE.get(element, PaulZauber.GOLD), d)
	Ton.spiele(ego.spiel, name, -6.0)
	return true
