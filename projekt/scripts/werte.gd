class_name Werte
extends RefCounted
## Alle Stellschrauben des Prototyps an einer Stelle.
## Hier Zahlen ändern, speichern, in Godot F5 drücken.

# --- Karte -------------------------------------------------------------
const ZELLE: int = 64              # Kantenlänge eines Felds in Pixeln
# Kartengröße (16.11.): "Normal" 20×10 wie bisher oder "Groß" 28×14 (Startmenü, gespeichert in user://einstellungen.cfg).
# Alle Felder unten, die von der Größe abhängen, sind deshalb static var und werden in setze_karte() umgerechnet.
# Auf der großen Karte schwenkt die Kamera auch in der 2D-Ansicht (kamera_2d.gd). Balance ist auf "Normal" abgestimmt.
static var karte_gross := true   # nur noch die große Karte
static var KARTE_FAKTOR := 1.0         # Verhältnis Breite groß/normal (für Abstände)
static var SPALTEN: int = 20
static var ZEILEN: int = 10
const KARTE_OBEN: int = 40         # Platz für die Leiste oben
static var START_ZELLE := Vector2i(0, 4)    # HQ des Gegners; Mitte seiner Zone

# --- Zone des Gegners und letzte Runde -------------------------------------
# Die linken Spalten gehören dem Gegner: dort kann nicht gebaut werden, Gegner kommen verteilt über die ganze Höhe heraus.
# Bis zur letzten Runde liegt ein Schutzschild darüber: Was in der Zone steht, kann nicht beschossen werden.
const ZONE_SPALTEN: int = 3
const HQ_LEBEN: float = 1500.0   # vorher 2200 (Runde 20 war kaum zu gewinnen)
static var ANGRIFFS_ZELLE := Vector2i(1, 4) # dorthin marschieren die eigenen Truppen in der letzten Runde (Feld vor dem HQ)
## aus der Karte (Regelpaket „runden“: 10/15/20); ohne Angabe 20. Die letzte Runde ist immer der Gegenangriff.
static var LETZTE_RUNDE: int = 20      # ab dieser Runde: Gegenangriff. Gegner kommen ohne Ende, Sieg = HQ zerstört
const STANDARD_RUNDEN: int = 20
const ENDKAMPF_TRUPP_PAUSE: float = 2.0    # vorher 1,0 – weniger gebündelt; Sekunden zwischen zwei Trupps in der letzten Runde (sonst TRUPP_PAUSE)
const ENDKAMPF_PAUSE: float = 6.0     # vorher 3 – Sekunden, bis in der letzten Runde die nächste Reihe Trupps beginnt
## jede Schleife des Gegenangriffs braucht länger – ENDKAMPF_PAUSE und ENDKAMPF_TRUPP_PAUSE wachsen je
## Durchgang um diesen Anteil (Durchgang 1: ×1,0 · 2: ×1,25 · 3: ×1,5 · 4: ×1,75 …). Nicht im Brakk-Mode.
const ENDKAMPF_PAUSE_ZUWACHS: float = 0.25
const ENDKAMPF_LEBEN: float = 2.2      # vorher 2,6 (15.11.: 3,4) – Leben-Faktor der Gegner in der letzten Runde (sie kommen in Schleife)
const LEBEN_JE_RUNDE: float = 0.20     # so viel zäher werden die Gegner je Runde (Runde 19: ×4,6); Patch 16.11.: vorher 0,23 (×5,1)
const GEGNER_GRUND_LEBEN: float = 10.0  # ab GRUND_LEBEN_AB_RUNDE bekommt jeder Gegner so viel Leben dazu, vor dem Rundenfaktor (gegen zu starken Flächenschaden; hilft vor allem den kleinen). 15.11.: 20 ab R1 war zu hart
const GRUND_LEBEN_AB_RUNDE: int = 6
# Schleudern stehen in der Zone und werfen auf Truppen in Stellungen und auf Fabriken in Reichweite.
# art: "schleuder" wirft Steine auf Stellungen und Fabriken, "wurf" wirft Hunde über die ersten Wälle,
#      "laser" schießt flach auf Bodentruppen (Wälle geben Deckung).
static var ZONENBAUTEN: Array = [
	{"art": "schleuder", "zelle": Vector2i(1, 2), "ab_welle": 5},
	{"art": "schleuder", "zelle": Vector2i(1, 7), "ab_welle": 8},
	{"art": "wurf", "zelle": Vector2i(0, 7), "ab_welle": 10},
	{"art": "wurf", "zelle": Vector2i(0, 2), "ab_welle": 14},
	{"art": "laser", "zelle": Vector2i(2, 2), "ab_welle": 20},   # Laser gibt es nur zur Verteidigung in der letzten Runde
	{"art": "laser", "zelle": Vector2i(2, 5), "ab_welle": 20},
	{"art": "laser", "zelle": Vector2i(2, 7), "ab_welle": 20},
]
# Stein-Schleudern wechseln ihren Platz: vor jeder Runde (sichtbar in der Bauphase) und alle paar Sekunden während der Runde.
static var SCHLEUDER_PLAETZE: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 6), Vector2i(1, 7), Vector2i(1, 8), Vector2i(1, 9)]
const SCHLEUDER_UMZUG_SEK: float = 20.0
const SCHLEUDER_TEMPO: float = 0.8     # Felder pro Sekunde beim Umziehen (dabei wirft sie nicht)
const WURF := {
	"reichweite": 6.0,          # so weit (Felder) fliegt ein geworfener Hund höchstens
	"abklingzeit": 7.0,
	"wartet": 10.0,             # so lange (Sekunden nach Rundenbeginn) hält sie sich zurück, bis die eigenen Truppen vorgerückt sind
	"flugzeit": 1.5,
	"rudel": 4,                 # so viele Gegner wirft sie kurz hintereinander an dieselbe Stelle
	"abstand": 0.25,            # Sekunden zwischen zwei Würfen eines Rudels
	"weit": 10.0,               # so weit (Felder) darf ein Angreifer im Phantom-Modus sein Wurfziel wählen
	"tasche_weit": 8.0,         # ohne echte Mauer wirft sie von selbst höchstens so weit – in Taschen zwischen Erdwällen
}
const SCHLEUDER_ABWURF: float = 0.45   # Optik: so lange holt der Arm aus, bevor der Stein fliegt (Landezeit bleibt gleich)
const WURF_FARBE := Color(0.6, 0.85, 1.25)   # Wurf-Schleuder: kühl eingefärbt, damit sie sich von der Stein-Schleuder abhebt
const WURF_MAUER_MIN: float = 8.0      # ab so viel Umweg (Schritte) hinter einer Wallgruppe gilt sie als Mauer, die überworfen wird
const WURF_MAUER_EXTRA: float = 15.0   # ab so viel Umweg wirft die Schleuder zusätzlich ein Rudel Hunde je Welle
const NEBEL_SICHT: float = 2.5          # Phantom-Modus: so weit (Felder) sieht eine Einheit des Angreifers durch den Kriegsnebel
const WURF_TASCHE_MIN_ERSPART: float = 3.0   # ein Taschenwurf muss den Gegnern mindestens so viele Schritte Weg ersparen (sonst landet er vor der Mauer)
const WURF_CP_BONUS: float = 5.0       # Landefelder nahe einem Checkpoint, den der Gegner noch nicht hält, zählen so viel mehr
const FUNK_PULS_SEK: float = 2.7      # so oft sendet ein Funkturm seine sichtbare Welle samt Klang (vorher 0,9 s – zu dominant); nur Optik
## Myriaden-Eliten im Normalmodus – Aussehen wie im Brakk-Modus classic (mache_elite, Elite-Blatt),
## dazu je Gegnerart eine Fähigkeit mit Ankündigung und Konter. In diesen Runden ist der im Plan markierte Gegner die Elite.
const ELITE_RUNDEN: Array[int] = [6, 9, 10, 13, 14, 15, 16, 17, 18, 19]   # 19.12. Paul
const ELITE_PRAEMIE_MAL := 4.0
const ELITE_FAEHIGKEIT := {"hund": "springer", "schild": "rammbock", "sani": "feldlazarett", "sprenger": "bohrer"}
const ELITE_NAMEN := {"springer": "Springer", "rammbock": "Rammbock", "feldlazarett": "Feldlazarett", "bohrer": "Bohrer"}
## Kurzer Satz je Elite: Banner der Bauphase, „Neu“-Feld, Schild der wartenden Elite (EliteAnsage).
const ELITE_KURZ := {"springer": "Springt über einzelne Erdwälle.", "rammbock": "Stößt Truppen zwei Felder zurück.",
	"feldlazarett": "Heilt einmal alle Gegner um sich.", "bohrer": "Sprengt auch den Wallpanzer weg."}
## Langer Text je Elite mit Konter-Tipp – in der Übersicht [I], Karte „Eliten“ (Lexikon).
const ELITE_ANSAGE := {
	"springer": "Ein verstärkter Hund, der über einen einzelnen Erdwall springt. Doppelwall, Stellung oder Turm hält ihn auf.",
	"rammbock": "Ein verstärkter Schildträger – stehen zwei oder mehr Truppen vor ihm, stößt er sie einmal zwei Felder zurück. Truppen in Stellungen bleiben stehen; von der Seite trifft alles voll.",
	"feldlazarett": "Ein verstärkter Sanitäter, der einmal alle Gegner um sich herum kräftig heilt. Zuerst ausschalten!",
	"bohrer": "Ein verstärkter Sprenger – seine Sprengung reißt auch einen Wallpanzer mit weg. Tor-Umleitung oder Scharfschützen auf Reichweite.",
}
const SPRINGER_ABKLING := 8.0          # Sekunden zwischen zwei Sprüngen · Ducken davor: SPRINGER_DUCKEN, Flug: SPRINGER_FLUG
const SPRINGER_DUCKEN := 1.0
const SPRINGER_FLUG := 0.5
const RAMMBOCK_TRUPPEN := 2            # ab so vielen Bodentruppen vor ihm (innerhalb RAMMBOCK_WEIT Felder) stößt er
const RAMMBOCK_WEIT := 2.2
const RAMMBOCK_STOSS := 2.0            # Felder
const RAMMBOCK_ANSAGE := 1.0
const FELDLAZARETT_WEIT := 2.0         # Felder
const FELDLAZARETT_ANTEIL := 0.4       # vom höchsten Leben
const FELDLAZARETT_ANSAGE := 1.0
const SPARFUCHS_ZINSEN: int = 40      # Erfolg „Sparfuchs“ – so viele Zinsen in einer Runde (mit Staffel gibt es keine „vollen“ Zinsen mehr)
const WURF_STAU_SEK: float = 15.0      # steht die Welle so lange nur noch auf Würfen, die nicht fliegen, laufen diese Trupps zu Fuß
const WURF_BELAGERUNG_ABSTAND: float = 5.0  # dockt ein Belagerungsturm an, landet der nächste Wurf mindestens so weit (Felder) von ihm weg
const WELLEN_VARIANTEN_AB: int = 99    # Varianten sind abgeschaltet: jede Runde hat jetzt einen festen Plan (WELLEN)

const LASER := {
	"blatt": "res://assets/sprites/laser.webp",
	"zelle": 64,
	"bilder": [9, 13, 17],
	"angriff_dauer": 2.4,
	"massstab": 1.0,
	"leben": 350.0,       # 20.12. Paul (AA): vorher 250
	"reichweite": 5.5,    # 20.12. Paul (AA): vorher 5
	"schaden": 18.0,      # 20.12. Paul (AA): vorher 12
	"abklingzeit": 1.0,
	"ziele": 3,           # 20.12. Paul (AA): der Strahl geht durch bis zu drei Truppen in einer Linie
	"durchschlag": 0.25,  # 20.12. Paul (AA): so viel schwächer je weiterem Ziel
}

# --- Sonderregeln der Gegner ----------------------------------------------------
const RAUCH_RADIUS: float = 3.0        # Felder (17.11. abends: 2 → 3, die Karte ist größer)
const RAUCH_SEK: float = 5.0           # so lange können Truppen im Rauch nicht schießen (Türme schon)
const ANDOCK_SEK: float = 3.0          # so lange braucht ein Belagerungsturm am Wall, bevor Truppen herausspringen
const ANDOCK_NAH: int = 3            # Belagerungsturm dockt am liebsten dort an, wo eine Stellung/ein Turm höchstens so viele Wallschritte entfernt ist (außerhalb der Zone, am schnellsten erreichbar)
const ENTERER_ABSTAND: float = 4.0     # Sekunden zwischen zwei Myr-Drohnen – sie kommen nach, solange der Turm steht
const ENTERER_GLEICHZEITIG: int = 4    # mehr Myr-Drohnen eines Turms sind nie zugleich unterwegs
const BELAGERUNG_SEK: float = 40.0     # so lange hält ein angedockter Belagerungsturm höchstens durch, dann rückt er vor (Brakk-Mode: zerfällt)
## beim Vorstoß bekommt er so viel seines Maximums dazu (höchstens bis 1 + Bonus mal sein Maximum)
const BELAGERUNG_VORSTOSS_BONUS: float = 0.25
const ENTERER_LEERLAUF_SEK: float = 3.0 # findet eine Myr-Drohne so lange kein Ziel auf dem Wall, springt sie ab
const ENDKAMPF_ABSTAND: float = 1.5      # letzte Runde: erst wenn ein Gegner näher ist (Felder), bleiben vorrückende Truppen stehen
const WURF_SPRENGER_AB_WELLE: int = 12 # ab hier wird ein Sprenger der Welle von der Wurf-Schleuder geworfen
const FAHNE_EINNAHME_FAKTOR: float = 2.0   # Fahnenträger nehmen Checkpoints so viel schneller ein
const FAHNE_SPUR_SEK: float = 3.0          # so lange bleibt die Spur eines Fahnenträgers liegen
const FAHNE_SPUR_RADIUS: float = 1.3       # Gegner in diesem Umkreis (Felder) um die Spur bekommen den Fahnen-Bonus
const FAHNE_BONUS: float = 1.3             # Fahnenträger im Trupp oder Fahnenspur: so viel schneller als das eigene Tempo
const SPRENGER_AB_WELLE: int = 8       # ab hier kommen Sprenger (und die Schleudern wechseln den Platz)
const SPRENGER_WEG_GEWICHT: float = 0.3   # so stark zählt der Anmarsch: Abkürzung minus Gewicht x Weglänge. 0 = immer der Wall mit der größten Abkürzung
const SPRENGER_TIEFE: int = 4              # so viele Erdwälle hintereinander reißt eine Sprengung höchstens mit (in gerader Linie; ein Turm stoppt sie)
const SPRENGER_ZUENDZEIT: float = 1.7     # so lange (Sekunden) steht der Sprenger zündend an seinem Ziel; fällt er vorher, gibt es keine Sprengung
const SPRENGER_MIN_WEG: int = 6           # Erdwälle, die der Sprenger in weniger Schritten erreicht, lässt er aus: die vorderste Front bleibt stehen, und die Verteidigung hat Zeit zum Schießen

# Ansage in der Bauphase vor der Runde, in der etwas zum ersten Mal auftritt.
const NEUHEITEN := {
	3: "Neu: Battlesphäre. Fernkämpfer, schießt im Laufen auf Truppen in Stellungen und sichtbare Bodentruppen.",
	5: "Neu: Ab jetzt nehmen die Gegner die Checkpoints (Fahnen) ein, und in der Zone steht eine Schleuder (wirft auf Stellungen und Fabriken im pinken Kreis). Neu: Fahnenträger – macht die anderen in seinem Trupp 30 % schneller (selbst ohne Bonus), kämpft nicht, nimmt Checkpoints doppelt so schnell ein; fällt er, wird der Trupp wieder langsam.",
	8: "Neu: Sprenger. Sie kommen als Erste und sprengen nacheinander die Erdwälle, deren Wegfall eine große Abkürzung bringt. Dicke Riegel aus blanken Erdwällen fallen bis zu 4 Felder tief, sonst nur das getroffene Feld; Türme halten stand. Welche Wälle es trifft, siehst du erst in der Welle (Ziel blinkt). Dazu eine zweite Schleuder; beide wechseln ab jetzt ihren Platz.",
	10: "Neu in der Zone: Wurf-Schleuder. Sie wirft ein ganzes Rudel Hunde über die ersten Wälle (oranger Kreis). Ab Runde 13 steht dort eine zweite.",
	11: "Neu: Rauchwerfer. Sein Rauch nimmt Truppen für einige Sekunden die Sicht – am liebsten dort, wo viele Stellungen beieinander liegen. Türme schießen weiter.",
	6: "Neu: Schildträger. Sein Schild hält alles von vorn ab (nur 25 % Schaden) – Fläche und Strahlen auch für die, die direkt hinter ihm gehen. Truppen und Türme nehmen ihn zuerst ins Visier. Von der Seite und von hinten trifft alles voll.",
	14: "Neu: Sanitäter. Er kämpft nicht, heilt aber alle 1,5 Sekunden die Gegner um sich herum. Zuerst ausschalten!",
	12: "Neu: Schwarmgeist. Zäh und langsam – fällt er, zerfällt er in drei Myr-Drohnen.",
	13: "Neu: Belagerungsturm. Er dockt am ersten erreichbaren Erdwall nach der Zone an, an dem Stellungen oder Türme in der Nähe sind. Seine Truppen laufen auf den Wällen und greifen Stellungen im Nahkampf an.",
}
const SCHLEUDER := {
	"blatt": "res://assets/sprites/schleuder.webp",
	"zelle": 64,
	"bilder": [9, 13, 17],
	"angriff_dauer": 2.8,
	"massstab": 1.1,
	"leben": 250.0,
	"reichweite": 9.0,    # vorher 7 – noch aus der Zeit der 20 Spalten breiten Karte
	"abklingzeit": 6.0,
	"flugzeit": 1.3,
	"schaden_einheit": 35.0,
	"schaden_haufen": 28.0,     # vorher 22 – Flächentreffer auf einen Haufen Bodentruppen (jede Truppe im Umkreis)
	"schaden_fabrik": 60.0,
}
static var AUSGAENGE := {"": Vector2i(0, 4), "oben": Vector2i(1, 1), "unten": Vector2i(1, 8)}   # Phantom-Modus: hier kommt ein Trupp geschlossen aus der Zone
static var BASIS_ZELLE := Vector2i(18, 5)   # hier wollen sie hin (fester Platz: Tests, alte Partien, Sandbox „fest“)
const BASIS_ZUFALL: bool = true        # normales Spiel: Die Basis steht jede Partie woanders (mindestens 8 Felder vom HQ, 3 von den Checkpoints)
const CP_ROUTE_AB_START: bool = true   # der Gegnerweg führt schon ab Runde 1 durch die Checkpoints (eingenommen werden sie erst ab CHECKPOINTS_AB_WELLE)
static var STARTPAKET_WAELLE: int = 8       # so viele Erdwälle gibt es gratis, sobald sie freigeschaltet werden (Runde 2)

# --- Checkpoints ---------------------------------------------------------
# Der Gegnerweg führt der Reihe nach durch alle Checkpoints. Gegner bleiben auf einem Checkpoint stehen, bis sie ihn
# eingenommen haben; danach gehört er dem Gegner, und die nächste Welle startet dort. Eigene Bodentruppen holen ihn zurück, indem sie darauf stehen bleiben –
# das geht nur, solange die Welle läuft.
# Halb zufällig: Jeder Checkpoint liegt in jeder Partie auf einem zufälligen Feld seines Bereichs
# (Rect2i = linke obere Ecke x, y und Breite, Höhe in Feldern). Die Felder stehen ab Runde 1 fest und sind sichtbar.
static var CHECKPOINT_BEREICHE: Array[Rect2i] = [Rect2i(5, 1, 4, 8), Rect2i(11, 1, 5, 8)]
const CP_ABSTAND_ZUEINANDER: float = 3.0   # Felder zwischen den beiden Checkpoints (mindestens)
const CP_ABSTAND_SPAWN: float = 5.0        # Felder vom Gegner-Spawn (mindestens)
const CHECKPOINTS_ZUFAELLIG: bool = true   # false = immer die festen Felder der nächsten Zeile
static var CHECKPOINTS: Array[Vector2i] = [Vector2i(6, 4), Vector2i(13, 5)]
const CHECKPOINTS_AB_WELLE: int = 5    # vorher sind die Felder nur freigehalten (nicht bebaubar)
const EINNAHME_SEK: float = 3.0        # so lange muss der Gegner einen Checkpoint halten
const CHECKPOINT_RUHE: float = 1.5     # die zugeteilte Truppe geht einen Checkpoint zurückholen, solange in diesem Umkreis (Felder) kein Gegner ist
const RUECKEROBERUNG_SEK: float = 4.0  # so lange muss eine Bodentruppe den Checkpoint halten
const NACHSPIEL_MAX: float = 10.0     # so lange läuft die Runde nach dem letzten Gegner höchstens weiter, damit die zugeteilte Truppe den Checkpoint zurückholt
const STELLUNG_BAU_RUHE: float = 2.0   # während der Welle: Stellung nur bauen, wenn in diesem Umkreis (Felder) kein Gegner ist

# --- Tempo -------------------------------------------------------------
const SPIELTEMPO: float = 0.7      # 1.0 = volle Geschwindigkeit; gilt für alles (Laufen, Schießen, Produktion)
const SIM_SCHRITT: float = SPIELTEMPO / 60.0   # 9a: Spielsekunden je Simulationsschritt, bei jedem Tempo und jeder Bildrate gleich
## Vorgabe Paul: Brakk-Mode ab Runde 11 clunky – Im Brakk-Mode (Tempo ×2) doppelt so lange Schritte statt doppelt so vieler –
## 60 Simulationsschritte je Sekunde wie im Normalmodus. Normalmodus und Labor: sim_mal = 1, also unverändert.
const BRAKK_SIM_MAL: int = 2
const BRAKK_MAX_SCHRITTE: int = 3   # so viele Schritte holt ein langsames Bild im Brakk-Mode höchstens nach (sonst schaukelt es sich auf)
static var sim_mal: int = 1


static func sim_schritt() -> float:
	return SIM_SCHRITT * float(sim_mal)
const VERSION: int = 140   # Web-Version – je Veröffentlichung um 1 hochzählen (intern, z. B. für Caches)
const BALANCE_STAND: int = 3   # Stand der Helden- und Wellenwerte, steht in jeder Aufzeichnung und jedem Phantom (fehlt = davor); Elo und alte Phantome bleiben unberührt. 19.12. Paul
const VERSION_NAME := "Patch 1.18"   # Name der Veröffentlichung, steht unten im Startmenü   # sprache: fest
## Season 1 (Phantom.SEASON). Solange die Datenbank-Migration werkzeuge/supabase_season_30-11.sql nicht
## live ist, bleibt dieser Stand ganz offline (kein Laden, Hochladen oder Melden; Phantom-Dateien entstehen lokal weiter).
## Beim Veröffentlichen: Migration einspielen, dann hier auf true.
const ONLINE_SEASON_BEREIT := true   # Migration live (Version 89)
const BRAKK_TEMPO: float = 2.0     # Brakk-Mode läuft fest auf ×2 (nicht umschaltbar)
const TRUPP_PAUSE: float = 3.0     # Sekunden zwischen zwei Trupps einer Welle

# --- Wirtschaft --------------------------------------------------------
## Startbudget und -leben kommen aus der Karte (Regelpaket); ohne Angabe gelten die Standardwerte.
## „static var“ statt „const“ in diesem Block und weiter unten = ein Economy-Modell darf den Wert für das Labor
## überschreiben (MODELL_SCHLUESSEL, lade_modell). Die Zahlen hier bleiben der Standard; ohne Modell ändert sich nichts.
static var STANDARD_BUDGET: int = 120
const STANDARD_LEBEN: int = 15
static var START_BUDGET: int = STANDARD_BUDGET
static var START_LEBEN: int = STANDARD_LEBEN
static var KOSTEN_FABRIK: int = 50      # die erste Fabrik
static var KOSTEN_FABRIK_PROZENT: float = 25.0  # jede weitere Fabrik kostet so viel Prozent mehr als die vorige (auf 5 gerundet)
const ZONE_ABSTAND: int = 2        # so viele Felder halten eigene Truppen Abstand zur Zone (außer in der letzten Runde), damit die Gegner herauskommen
const HAUFEN_MIN: int = 3          # ab so vielen Bodentruppen dicht beieinander gilt das als Haufen: Ziel für Schleuder, Rauch und Sprenger
const HAUFEN_RADIUS: float = 1.3   # Felder
const SPRENGER_FABRIK_SCHADEN: float = 300.0   # Sprenger ohne lohnenden Erdwall sprengt eine Fabrik (fällt für die Runde aus) ...
const SPRENGER_FABRIK_SEK: float = 25.0        # ... aber nur so lange (Beschuss durch Sphären und Schleudern gilt weiter bis zum Rundenende)
const SPRENGER_TRUPP_SCHADEN: float = 45.0     # ... und trifft Bodentruppen im Umkreis
const SPRENGER_TRUPP_RADIUS: float = 1.6
const ERSTATTUNG: float = 0.75     # Anteil des Preises, den es beim Abreißen zurückgibt
static var KOSTEN_WALL: int = 10
static var KOSTEN_STELLUNG: int = 25    # Ausbau eines Erdwalls: Platz für eine Einheit
static var KOSTEN_TURM: int = 75        # Ausbau eines Erdwalls an einer Kreuzung
const KOSTEN_TOR: int = 40         # Ausbau eines Erdwalls: Durchgang nur für eigene Truppen
static var KOSTEN_BATTERIE: int = 250   # vorher 290 – die Grundbatterie ist schwächer, die Pfade machen sie aus. Railgun-Batterie samt angehängter Pilotenfabrik (drei Felder); feuert erst, wenn sie voll bemannt ist
const KOSTEN_BATTERIE_PROZENT: float = 20.0  # jede weitere Batterie kostet so viel Prozent mehr als die vorige (290, 350, 420, 500 …)
static var WAELLE_AB_WELLE: int = 2     # Runde 1: nur Fabriken, danach Erdwälle
# Einkommen nach dem Muster von Bloons TD 6: Der feste Bonus am Rundenende ist der größere, planbare Teil,
# Prämien für besiegte Gegner kommen obendrauf.
static var BONUS_JE_WELLE: int = 100    # Budget nach jeder überstandenen Welle
static var BONUS_JE_CHECKPOINT: int = 20    # zusätzlich je Checkpoint, der am Rundenende dir gehört (0 = aus); 29.11.: Modell-Wert (B1: 0)
# Zinsen wie in Teamfight Tactics: Für je ZINS_SCHRITT Budget, das am Rundenende noch da ist, gibt es ZINS_JE_SCHRITT dazu.
const ZINS_SCHRITT: int = 100
static var ZINS_JE_SCHRITT: int = 10
static var ZINS_STUFEN: int = 5         # höchstens so viele Schritte zählen (also höchstens 50 Zinsen)
static var BONUS_ZUWACHS: int = 5       # ... plus so viel je Wellennummer
const BONUS_MITTE_AB: int = 6      # ab dieser Runde wächst der Bonus schneller (Geld für Fabriken UND Upgrades)
const BONUS_MITTE_ZUWACHS: int = 0 # ... um so viel je Runde zusätzlich (0 = aus; war 8, am 14.11. gestrichen: zu viel Geld zum Sparen)
static var BONUS_EXTRA := {3: 2}       # Feinschliff je Runde – nach Runde 3 zwei mehr, damit Sparen (2 Fabriken, Stufe 1) in Runde 4 genau für Stufe 2 reicht
# nur für Economy-Modelle – Standard „aus“.
static var NACHSCHUB_WAELLE: int = 0                # so viele Erdwälle gratis zu Beginn jeder Bauphase ab WAELLE_AB_WELLE (Normalmodus)
static var NACHSCHUB_STELLUNGEN: int = 0            # so viele Stellungen dazu (werden angespart)
static var NACHSCHUB_WAELLE_VERFALLEN: bool = true  # ungenutzte Gratis-Wälle verfallen vor dem neuen Nachschub
static var ZINS_AB_RUNDE: int = 1                   # davor keine Zinsen
static var BONUS_SPAET_AB: int = 99                 # ab dieser Runde wächst der Rundenbonus ...
static var BONUS_SPAET_ZUWACHS: int = 0             # ... um so viel je Runde zusätzlich
static var BONUS_LISTE: Array[int] = []             # leer = Formel oben; sonst Rundenbonus je Runde 1–20 aus der Liste
static var ZINS_STAFFEL: Array = []                 # leer = Zinsen oben; sonst [[Obergrenze, Satz], …] – jeder Block des Kontostands bringt seinen Satz
static var ZINS_LECK_SPERRE: bool = false           # keine Zinsen in einer Runde, in der Leben verloren ging
static var ZINS_CP_FAKTOR: bool = false             # ab CHECKPOINTS_AB_WELLE nur der Anteil der eigenen Checkpoints
static var PRAEMIE_FAKTOR: float = 1.0              # Stufen v2, Platzhalter: Faktor auf alle Kill-Prämien (0 = keine)
static var PRAEMIE_AM_ENDE: bool = false            # Prämien werden in der Welle als Beute gesammelt und am Rundenende gezahlt
static var BEUTE_ABZUG_JE_LEBEN: float = 0.0        # Anteil der Beute, den jedes in der Runde verlorene Leben kostet ...
static var BEUTE_ABZUG_MAX: float = 0.0             # ... zusammen höchstens dieser Anteil

# --- Gebäude -----------------------------------------------------------
const LEBEN_WALL: float = 120.0
const LEBEN_FABRIK: float = 300.0
const PRODUKTION_SEK: float = 5.0  # Sekunden je Einheit
## Kleine Gegner (Myr-Drohnen) töteten frische Truppen, bevor sie einen Schuss abgaben. Frisch
## produzierte und im Feldlazarett aufgestandene Truppen sind darum so lange unverwundbar – längstens, bis ihr erster
## eigener Treffer sitzt. Nicht im Brakk-Mode, nicht für Klone und Brakk. Zu sehen ist davon nichts (2.12., Paul).
const SPAWNSCHUTZ_SEK: float = 1.5
const MAX_JE_FABRIK: int = 2       # so viele Einheiten hält eine Fabrik am Leben (Stufe 1 gibt die dritte)
const MAX_JE_FABRIK_ENDKAMPF: int = 5  # ... und so viele in der letzten Runde
const FABRIK_EINHEITEN: Array[String] = ["technogunner", "scharfschuetze", "plasmawerfer"]  # zur Wahl im Fabrikmenü (Piloten kommen aus der Pilotenfabrik der Batterie)

# --- Fabrik-Upgrades -------------------------------------------------------
# Stufe 0: Grundfabrik, Truppe frei umstellbar.
# Stufe 1: spezialisiert – bleibt bei ihrer Truppe und hält eine Truppe mehr.
# Stufe 2: Wertepaket je Truppe (siehe STUFE_2).
# Stufe 3: Sonderfähigkeit zur Wahl (siehe STUFE_3) – ändert, wie die Truppe kämpft.
static var KOSTEN_STUFE: Array[int] = [125, 200, 450]   # vorher 75/175/450 (14.11.: 50/150/400)      # Preis für Stufe 1, 2 und 3
const KOSTEN_BATTERIE_STUFE: Array[int] = [100, 200, 450]   # Hauptpfad der Batterie (vorher feste Stufen 125/175/450)
const KOSTEN_BATTERIE_NEBEN: Array[int] = [120, 240]        # Nebenpfad der Batterie bis Stufe 2 (wie beim PliPlop)
const HAUPTLINIE_BIS: int = 2        # bis zu dieser Runde kommen alle Gegner über die Hauptlinie, nicht verteilt aus der ganzen Zone
## Anzeige der Gegnerwege (karte.gd). Nebenwege mit diesem Anteil der Deckkraft des Hauptwegs (in der
## Welle mindestens WEG_NEBEN_MIN, sonst kaum zu sehen); alte Wege der laufenden Welle als Punkte mit dieser Deckkraft.
const WEG_NEBEN_ANTEIL: float = 0.45
const WEG_NEBEN_MIN: float = 0.22
const WEG_ALT_DECKKRAFT: float = 0.55
const REPARATUR_SEK: float = 5.0     # so lange braucht ein Reservepilot, um ein ausgefallenes Gebäude oder einen lahmen Turm zu reparieren
const HQ_WEGKOSTEN: float = 60.0              # so teuer ist ein HQ-Feld im Weg – niemand läuft mehr hindurch
const STELLUNG_DECKUNG: float = 0.4          # Patch 16.11.: Truppen oben in einer Stellung nehmen so viel weniger Schaden
# Patch 16.11. (Paul): Fahnenträger 190 → 160, Schildträger 150 → 135, Schwarmgeist 300 → 270 Leben (Werte unten bei den Gegnern)
const AUFRAEUM_STEHT_SEK: float = 3.0         # Aufräumen am Rundenende: Truppen steigen nur für Gegner ab, die so lange feststehen ...
const AUFRAEUM_OHNE_TREFFER_SEK: float = 8.0  # ... oder die so lange niemand mehr getroffen hat (außer Reichweite)
const AUFRAEUM_JAEGER_JE_GEGNER: int = 2      # höchstens so viele Truppen steigen je solchem Gegner ab
const AUFRAEUM_DRAUSSEN_SEK: float = 15.0     # ... und nur für Gegner, die schon so lange außerhalb der Zone unterwegs sind
const AUFRAEUM_HOECHSTENS_GEGNER: int = 3     # aufgeräumt wird erst, wenn nur noch so wenige Gegner übrig sind –
											  # vorher verließen alle schlagartig die Stellungen, obwohl noch ein Trupp unterwegs war
const PATT_SEK: float = 8.0                   # kämpft ein Gegner so lange ungetroffen, rückt er zur Feldmitte (gegen endlose Wellen)
const ABFANG_JE_FELD: int = 2        # höchstens so viele Bodentruppen fangen auf demselben Feld ab
const ABFANG_WEIT: int = 14          # so viele Felder voraus auf dem Gegnerweg wird ein Abfangfeld gesucht
const STUFE_1_TRUPPEN: int = 1                  # so viele Truppen hält eine spezialisierte Fabrik zusätzlich
# plus = wird addiert, mal = wird multipliziert
const STUFE_2 := {
	"scharfschuetze": {"text": "Klarsicht (schießt auch im Rauch), +30 % Schaden, feuert 20 % schneller",
		"plus": {}, "mal": {"schaden": 1.3, "abklingzeit": 0.8}, "setze": {"klarsicht": true}},
	"technogunner": {"text": "+50 % Leben, +30 % Schaden, +0,5 Reichweite",
		"plus": {"reichweite": 0.5}, "mal": {"leben": 1.5, "schaden": 1.3}},
	"plasmawerfer": {"text": "+0,2 Fläche, +30 % Schaden, läuft 25 % schneller",
		"plus": {"flaeche": 0.2}, "mal": {"schaden": 1.3, "tempo": 1.25}},
}


# Stufe 3: je Truppe mehrere Fähigkeiten, die Fabrik wählt eine. "stark" / "schwach" stehen im Fabrikmenü.
const STUFE_3 := {
	"scharfschuetze": {
		"durchschuss": {"name": "Durchschuss", "text": "Der Schuss geht in gerader Linie durch alle Gegner.",
			"stark": "Rudel in geraden Gängen", "schwach": "Einzelziele, verwinkelte Wege"},
		"laser": {"name": "Laserstrahl", "text": "Dauerstrahl auf ein Ziel; der Schaden wächst, solange er dranbleibt.",
			"stark": "zähe Einzelziele", "schwach": "viele kleine Gegner"},
		"markierung": {"name": "Zielmarkierung", "text": "Nur aus der Stellung: markiert das stärkste Ziel der ganzen Karte. Alle anderen machen daran mehr Schaden und treffen es auch aus dem Rauch.",
			"stark": "Belagerungsturm, Fahnenträger, Sprenger – überall", "schwach": "Rudel; eigener Schaden gering"},
	},
	"technogunner": {
		"bollwerk": {"name": "Bollwerk", "text": "Nahkämpfer mit sehr viel Leben, der Gegner im Gang festhält. Nimmt keine Stellung mehr.",
			"stark": "Engstellen, Checkpoints", "schwach": "Fernkämpfer, Schleuder"},
		"feuerteam": {"name": "Feuerteam", "text": "Je mehr Feuerteam-Schützen auf dieselbe Kachel schießen, desto schneller feuern sie, bis dreimal so schnell. Der Bonus braucht einige Sekunden Dauerfeuer.",
			"stark": "dicht stehende Truppen, Pulks auf einer Kachel", "schwach": "Rauch, verteilte Stellungen, kurze Gefechte"},
		"minigun": {"name": "Minigun", "text": "Nur in der Stellung: feuert immer schneller, solange sie ununterbrochen Ziele hat. Treffer und Rauch unterbrechen sie.",
			"stark": "durchlaufende Rudel", "schwach": "alles, was Stellungen stört"},
	},
	"plasmawerfer": {
		"abpraller": {"name": "Abpraller", "text": "Das Geschoss springt nach dem Einschlag bis zu zweimal zum nächsten Gegner weiter.",
			"stark": "enge Gänge, Trupps in Reihe", "schwach": "weit verteilte Gegner"},
		"brandfeld": {"name": "Brandfeld", "text": "Der Einschlag brennt einige Sekunden nach und schädigt, wer hindurchläuft.",
			"stark": "Checkpoints, Engstellen", "schwach": "schnelle Gegner"},
		"plasmagel": {"name": "Plasmagel", "text": "Nur aus der Stellung: kaum Schaden, aber alle Getroffenen werden einige Sekunden stark verlangsamt.",
			"stark": "Sturm hinter der Fahnenspur", "schwach": "tötet allein nichts"},
	},
}
const DURCHSCHUSS_BREITE: float = 0.3        # so nah (Felder) an der Schusslinie wird ein Gegner mitgetroffen
const LASER_ANSTIEG: float = 0.5             # je Sekunde am selben Ziel so viel mehr Schaden (1.0 = +100 %)
const LASER_HOECHST: float = 3.0             # höchstens das Dreifache
const MARKIERUNG_SEK: float = 5.0
const MARKIERUNG_FAKTOR: float = 1.4         # markierte Gegner nehmen so viel mehr Schaden
const MARKIERUNG_EIGENER_SCHADEN: float = 0.4
const MARKIERUNG_ABKLING: float = 0.45       # Pause mal ...: feuert gut doppelt so schnell wie normal (15.11.; vorher 1,5 = langsamer)
const BOLLWERK_LEBEN: float = 3.5
const BOLLWERK_SCHADEN: float = 1.5
const BOLLWERK_REICHWEITE: float = 0.95      # Felder: Nahkampf
const FEUERTEAM_JE_MITSCHUETZE: float = 0.2  # vorher 0,12 – so viel kürzer wird die Pause je Mitschütze am selben Ziel
const FEUERTEAM_HOECHST: float = 1.0 / 3.0   # höchstens ein Drittel der Pause = dreifaches Tempo (vorher halbe Pause); zählt Mitschützen je Kachel
const FEUERTEAM_ANLAUF_JE_SCHUSS: float = 0.2   # Anlauf je Schuss mit Mitschützen (voll nach 5 Schüssen, etwa 4–5 Sekunden)
const FEUERTEAM_PAUSE_VERFALL: float = 2.5      # so lange ohne Schuss, dann ist der Anlauf weg
const MINIGUN_JE_SCHUSS: float = 0.2         # Anlauf je Schuss (0..1); 15.11.: vorher 0,1 (voller Anlauf nach 5 statt 10 Schüssen)
const MINIGUN_TREFFER_VERLUST: float = 0.5   # ein Treffer kostet nur diesen Anteil des Anlaufs (vorher alles); Rauch stoppt ihn weiter ganz
const MINIGUN_SCHNELLSTE: float = 0.3        # bei vollem Anlauf nur noch dieser Anteil der Pause
const MINIGUN_ABKLING: float = 0.6           # Grundpause der Minigun (die alte Gunner-Pause); der Gunner selbst feuert jetzt alle 1,4 s im Zweierstoß
const MINIGUN_SCHADEN_FAKTOR: float = 0.86   # Minigun-Treffer = Schaden je Treffer × dies (8 / 9,3: wie vorher)
											 # Übergang: die Minigun zeigt nur den ersten Mündungsblitz, bis sie eine eigene Dauerfeuer-Animation hat
const ABPRALLER_SPRUENGE: int = 2
const ABPRALLER_WEITE: float = 2.5           # Felder bis zum nächsten Ziel
const ABPRALLER_SCHADEN: float = 0.7         # jeder Sprung richtet so viel vom vorigen an
const BRANDFELD_SEK: float = 3.0
const BRANDFELD_SCHADEN: float = 0.25        # vorher 0,35 – Anteil des Schusses je Sekunde im Feuer
const PLASMAGEL_SEK: float = 3.0
const PLASMAGEL_TEMPO: float = 0.45          # Gebremste laufen nur noch so schnell
const PLASMAGEL_SCHADEN: float = 0.25


# --- 29.11. Stufen v2, Platzhalter: Wahl aus vier -------------------------------------------------------------------
## Nur wenn Werte.v2(truppe): Stufe 2 ist statt des Wertepakets eine Wahl aus vier Karten, jede mit demselben
## Grundpaket. Stufe 3 bekommt als vierte Karte „Besatzung“. Die Wirkungen stehen in scripts/stufen_v2.gd.
## art: "ueberall" = am Boden und in der Stellung, "stellung" = nur in der Stellung, "verbund" = aus einer Stellung
## zusammen mit dem nächsten passenden Formturm höchstens VERBUND_FELDER entfernt (auch schräg).
const STUFE_2_GRUND := {"leben": 1.15, "schaden": 1.10}   # Stufen v2, Platzhalter
const STUFE_2_GRUND_TEXT := "Dazu immer: +15 % Leben, +10 % Schaden."
const STUFE_ART_NAMEN := {"ueberall": "überall", "stellung": "nur Stellung", "verbund": "Verbund (Stellung am Turm)"}
const STUFE_2_WAHL := {
	"technogunner": {
		"panzerknacker": {"name": "Panzerknacker", "art": "ueberall", "text": "Jeder Treffer senkt den Panzer des Ziels um 1, höchstens um 3, für 4 s. Das nützt allen Truppen und Türmen.",
			"stark": "Belagerungsturm, Sphären, Schwarmgeist", "schwach": "Hunde und Drohnen (ohne Panzer)", "zeichen": "Panzer-Splitter am Gegner mit −1 bis −3"},
		"sperrfeuer": {"name": "Sperrfeuer", "art": "ueberall", "text": "Bleibt er am selben Ziel: je Treffer +10 % Schaden, bis +50 %. Ein Zielwechsel setzt zurück.",
			"stark": "zähe Einzelziele", "schwach": "viele kleine Gegner", "zeichen": "wachsender Zähler über dem Schützen"},
		"lafette": {"name": "Lafette", "art": "stellung", "text": "Nur in der Stellung: +1 Reichweite, Treffer halten den Gegner 0,3 s an (denselben höchstens alle 1,5 s).",
			"stark": "Stellungen an Engstellen", "schwach": "am Boden wirkungslos (Bollwerk)", "zeichen": "kurzer Stopp-Funke"},
		"feuerleitung": {"name": "Feuerleitung", "art": "verbund", "text": "Stellung bis 2 Felder neben Geschütz-, Frost- oder Lanzenturm: beide schießen auf dasselbe Ziel, beide 15 % schneller. Frostturm: Gebremste nehmen 20 % mehr von ihm.",
			"stark": "neben Formtürmen", "schwach": "ohne Turm in der Nähe", "zeichen": "Linie zum Turm und gemeinsames Fadenkreuz"},
	},
	"scharfschuetze": {
		"rhythmus": {"name": "Rhythmus", "art": "ueberall", "text": "Klarsicht. Jeder 4. Angriff löst doppelt aus: Der zweite Schuss folgt sofort.",
			"stark": "alle Stufe-3-Fähigkeiten", "schwach": "nichts Neues gegen Panzer", "zeichen": "Doppelblitz"},
		"kaliber": {"name": "Kaliber", "art": "ueberall", "text": "Klarsicht. +40 % Schaden, Treffer werfen den Gegner 0,5 Felder zurück (große Gegner halb so weit).",
			"stark": "zähe Gegner, Linien", "schwach": "große Rudel", "zeichen": "Rückstoß-Ruck am Gegner"},
		"spaeher": {"name": "Späher", "art": "ueberall", "text": "Klarsicht. +1 Reichweite, jeder 5. Schuss betäubt 0,6 s (denselben Gegner höchstens alle 3 s, große halb so lang).",
			"stark": "Festnageln, Linien", "schwach": "kein Extra-Schaden", "zeichen": "Betäubungssterne"},
		"spaeher_turm": {"name": "Späher für den Turm", "art": "verbund", "text": "Klarsicht. Stellung bis 2 Felder neben einem Turm: Der Turm beschießt das Ziel des Schützen mit dessen Reichweite (Funkturm: sein Bonus gilt für alle Stellungen, die der Schütze sieht).",
			"stark": "Lanzenturm, Funkturm", "schwach": "ohne Turm in der Nähe", "zeichen": "Visier-Linie vom Turm zum Ziel"},
	},
	"plasmawerfer": {
		"rueckstoss": {"name": "Rückstoßdüse", "art": "ueberall", "text": "Mehr Tempo und Reichweite, jeder Schuss schiebt ihn zurück. Geht in keine Stellung.",
			"stark": "Gegner ins Feuer locken, weite Wege", "schwach": "rutscht aus Heil- und Funkreichweite, keine Deckung", "zeichen": "Rückstoß-Ruck nach jedem Schuss"},
		"ueberladung": {"name": "Überladung", "art": "ueberall", "text": "Schaden ×2,5, Pause ×2: seltener, dafür mit Wucht.",
			"stark": "Brandfeld, Abpraller, Besatzung", "schwach": "Plasmagel (macht kaum Schaden)", "zeichen": "aufglühender Lauf vor dem Schuss"},
		"ionisierung": {"name": "Ionisierung", "art": "ueberall", "text": "Getroffene nehmen 2 s lang 20 % mehr Schaden von allen anderen (nicht von ihm selbst; stapelt nicht).",
			"stark": "Team-Feuer auf einen Punkt", "schwach": "allein auf weiter Flur", "zeichen": "Ionen-Glimmen am Gegner"},
		"plasmaleitung": {"name": "Plasmaleitung", "art": "verbund", "text": "Stellung bis 2 Felder neben Geschütz-, Frost- oder Lanzenturm: Turmtreffer hinterlassen Plasmapfützen. Beim Frostturm bremsen sie, beim Lanzenturm bilden sie eine Linie.",
			"stark": "neben Formtürmen", "schwach": "ohne Turm in der Nähe", "zeichen": "Plasmapfützen"},
	},
}
const STUFE_3_BESATZUNG := {"name": "Besatzung", "text": "Gelber Pfeil auf Geschütz-, Frost- oder Lanzenturm (je ein Platz): Die Truppe steigt ein, ist unverwundbar und schießt nicht selbst – der Turm übernimmt ihre Eigenart und ihre Stufe-2-Wirkung (+10 % Schaden, +15 % Leben gegen Drohnen).",
	"stark": "Formtürme, Verbund", "schwach": "ohne Turm wirkungslos", "zeichen": "Figur im Turm mit Turm-Symbol in Fabrikfarbe"}
## Passt die Stufe-3-Karte zur Stufe-2-Wahl? 1 = gut, -1 = schlecht, fehlt = ohne Hinweis (Entwurf vom 29.11.).
const STUFEN_PARTNER := {
	"panzerknacker": {"bollwerk": 1, "feuerteam": 1, "minigun": 1, "besatzung": 1},
	"sperrfeuer": {"bollwerk": 1, "feuerteam": 1, "minigun": 1, "besatzung": 1},
	"lafette": {"bollwerk": -1, "feuerteam": 1, "minigun": 1, "besatzung": 1},
	"feuerleitung": {"feuerteam": 1, "minigun": 1, "besatzung": 1},
	"rhythmus": {"durchschuss": 1, "laser": 1, "markierung": 1, "besatzung": 1},
	"kaliber": {"durchschuss": 1, "laser": 1, "besatzung": 1},   # im Frostturm gilt Kaliber nicht (BESATZUNG_KARTE_TURM)
	"spaeher": {"durchschuss": 1, "laser": 1, "markierung": 1, "besatzung": 1},
	"spaeher_turm": {"durchschuss": 1, "markierung": 1, "besatzung": 1},
	"rueckstoss": {"brandfeld": 1, "abpraller": 1},   # 19.12. Paul; der Rest ist gesperrt (STUFEN_SPERRE)
	"ueberladung": {"brandfeld": 1, "abpraller": 1, "plasmagel": -1, "besatzung": 1},
	"ionisierung": {"brandfeld": 1, "abpraller": 1, "plasmagel": 1, "besatzung": 1},
	"plasmaleitung": {"brandfeld": 1, "plasmagel": 1, "besatzung": 1},
}
## Stufe-3-Karten, die es zu einer Stufe-2-Karte nicht gibt, mit Grund (Kauf, Fabrikmenü, Labor-Bot). 19.12. Paul
const STUFEN_SPERRE := {
	"rueckstoss": {"plasmagel": "Mit der Rückstoßdüse gesperrt: Plasmagel braucht eine Stellung.",
		"besatzung": "Mit der Rückstoßdüse gesperrt: Er steigt in keinen Turm."},
}
const VERBUND_FELDER: int = 2                 # Stufen v2, Platzhalter (ab hier alle)
const VERBUND_SCHIESSEND: Array[String] = ["geschuetz", "frost", "lanze"]   # Feuerleitung, Plasmaleitung
const VERBUND_SPAEHER: Array[String] = ["geschuetz", "frost", "lanze", "funk"]
const BESATZUNG_TUERME: Array[String] = ["geschuetz", "frost", "lanze"]
const PANZERKNACKER_JE: float = 1.0
const PANZERKNACKER_HOECHST: float = 3.0
const PANZERKNACKER_SEK: float = 4.0
const SPERRFEUER_JE: float = 0.10
const SPERRFEUER_HOECHST: float = 0.50
const LAFETTE_REICHWEITE: float = 1.0
const LAFETTE_HALT_SEK: float = 0.3
const LAFETTE_SPERRE_SEK: float = 1.5
const FEUERLEITUNG_TAKT: float = 1.15         # beide 15 % schneller (Pause durch diesen Faktor)
const FEUERLEITUNG_FROST: float = 1.2         # Frostturm: so viel mehr Schaden an Gebremsten
const RHYTHMUS_JEDER: int = 4
const RHYTHMUS_NACHSCHUSS_SEK: float = 0.18
const KALIBER_SCHADEN: float = 1.4
const KALIBER_RUECKSTOSS: float = 0.5         # Felder
const KALIBER_GROSS: float = 0.5              # große Gegner: so viel davon
const SPAEHER_REICHWEITE: float = 1.0
const SPAEHER_JEDER: int = 5
const SPAEHER_BETAEUBUNG_SEK: float = 0.6
const SPAEHER_SPERRE_SEK: float = 3.0
const SPAEHER_GROSS: float = 0.5              # große Gegner: halbe Dauer
const RUECKSTOSS_BODEN: float = 0.6           # Felder je Schuss, 19.12. Paul
const RUECKSTOSS_REICHWEITE: float = 1.0      # 19.12. Paul: immer, dafür geht er in keine Stellung
const RUECKSTOSS_TEMPO: float = 1.3           # Angriffstempo, 19.12. Paul
const UEBERLADUNG_SCHADEN: float = 2.5
const UEBERLADUNG_PAUSE: float = 2.0
const IONEN_SEK: float = 2.0
const IONEN_FAKTOR: float = 1.2
const PFUETZE_RADIUS: float = 0.6             # Felder
const PFUETZE_SEK: float = 2.0
const PFUETZE_ANTEIL: float = 0.2             # vom Turmtreffer, je Sekunde
const PFUETZE_BREMS_SEK: float = 0.4          # Frost-Pfütze: bremst wie ein Frostpuls, so lange nach dem Verlassen
const PFUETZE_ABSTAND: float = 1.2            # Lanze: Abstand der Pfützen auf der Linie (Felder), ohne Überlappung
const BESATZUNG_HOEHE_HD: float = 0.55        # HD-2D: so hoch (Felder) steht die Figur im Turm über der Wallkrone
const V2_BRANDFELD_SCHADEN: float = 0.30      # Plasmawerfer v2: je Sekunde vom Einschlag (3 s = 90 %; sonst BRANDFELD_SCHADEN)

# --- 06.12. (Paul, Patch-Liste P2): Besatzung überträgt ihre Wirkungen auf den Turm ----------------------------------
## Die Truppe im Turm schießt nicht mehr selbst. Ihr Turm bekommt drei Schichten (stufen_v2.gd `turm_mod`):
##   A Grundprägung aus der Truppenart · B ihre Stufe-2-Karte, für den Turmtyp übersetzt · C Werte aus dem Grundpaket.
## Alle Zahlen Platzhalter, Paul stimmt nach Partien. Übersicht der Zuordnung: BESATZUNG_KARTE_TURM.
const BESATZUNG_SCHADEN: float = 1.10          # C: +10 % Turmschaden (Frostturm: +10 % Bremsdauer)
const BESATZUNG_LEBEN: float = 1.15            # C: +15 % Turmleben gegen Myr-Drohnen
const TURM_LEBEN_JE_RUNDE: float = 0.08         # Turmleben gegen Drohnen wächst je Runde um so viel (R15 ≈ ×2,1)
const TURM_LAHM_SEK: float = 15.0               # lahmgelegt startet ein Turm nach so vielen Sekunden von selbst wieder …
const TURM_NEUSTART_LEBEN: float = 0.5          # … mit so viel seines Lebens
const TURM_STUETZE_LEBEN: float = 0.1           # je Stütze (Erdwall am Turm) so viel mehr Turmleben gegen Drohnen …
const TURM_STUETZE_MAX: float = 0.3             # … zusammen höchstens so viel
const BESATZUNG_TECHNO_TAKT: float = 1.2       # A Technogunner: Turm feuert/pulst/lädt 20 % schneller
const BESATZUNG_SCHARF_REICHWEITE: float = 1.0 # A Scharfschütze: +1 Reichweite (Frostturm: BESATZUNG_SCHARF_FROST)
const BESATZUNG_SCHARF_FROST: float = 0.5
const BESATZUNG_PLASMA_RADIUS: float = 0.8     # A Plasmawerfer am Geschützturm: Treffer streifen alle in diesem Umkreis (Felder) …
const BESATZUNG_PLASMA_ANTEIL: float = 0.5     # … mit so viel vom Schaden
const BESATZUNG_PLASMA_BREITE: float = 0.6     # A Plasmawerfer am Lanzenturm: Strahlbreite (Felder, sonst 0,35)
const FROSTBRAND_SCHADEN: Array[float] = [8.0, 12.0, 18.0, 24.0]   # A Plasmawerfer am Frostturm: Schaden je Puls, je Turmstufe
const BESATZUNG_SPERRFEUER_LANZE_JE: float = 0.20    # B Sperrfeuer am Lanzenturm: je Strahl auf dasselbe Hauptziel …
const BESATZUNG_SPERRFEUER_LANZE_HOECHST: float = 0.60
const BESATZUNG_SPERRFEUER_FROST_JE: float = 0.05    # B Sperrfeuer am Frostturm: je Puls auf denselben Gegner so viel weniger Tempo …
const BESATZUNG_SPERRFEUER_FROST_HOECHST: float = 0.15
const BESATZUNG_SPERRFEUER_FROST_SEK: float = 2.5    # … ohne Puls so lange, dann zählt er von vorn
const BESATZUNG_KALIBER_SPERRE: float = 1.0          # B Kaliber vom Turm: derselbe Gegner höchstens alle so viele Sekunden zurückgeworfen
const BESATZUNG_UEBERLADUNG_FROST_TEMPO: float = 0.30   # B Überladung am Frostturm: Puls halb so oft, bremst auf so viel …
const BESATZUNG_UEBERLADUNG_FROST_SEK: float = 2.0      # … und so viel länger
const BESATZUNG_RHYTHMUS_FROST_SEK: float = 2.0         # B Rhythmus am Frostturm: jeder 4. Puls bremst so viel länger
const BESATZUNG_SPAEHER_TURM_FROST: float = 1.5         # B Späher für den Turm am Frostturm: + Reichweite
const BESATZUNG_LEIT_FELDER: int = 2                     # B Feuerleitung/Späher für den Turm im Turm: Stellungen in diesem Umkreis
const BESATZUNG_PFUETZE_RADIUS: float = 0.9              # B Plasmaleitung im Turm: größere, längere Pfützen
const BESATZUNG_PFUETZE_SEK: float = 3.0
## B: Wirkung je Stufe-2-Karte und Turmtyp – "gilt", "abgew." (sinngemäß übersetzt), "–" (gilt nicht). Steht so im Turmmenü.
const BESATZUNG_KARTE_TURM := {
	"panzerknacker": {"geschuetz": ["gilt", "Treffer senken den Panzer um 1, höchstens 3"], "frost": ["abgew.", "jeder Puls senkt den Panzer aller in Reichweite um 1, höchstens 3"], "lanze": ["gilt", "die ganze Linie verliert je Strahl 1 Panzer, höchstens 3"]},
	"sperrfeuer": {"geschuetz": ["gilt", "am selben Ziel je Treffer +10 %, bis +50 %"], "frost": ["abgew.", "die Bremse wird je Puls auf denselben Gegnern stärker, bis 15 Punkte"], "lanze": ["abgew.", "trifft der Strahl dasselbe Hauptziel erneut: +20 %, bis +60 %"]},
	"lafette": {"geschuetz": ["gilt", "+1 Reichweite, Treffer halten 0,3 s an"], "frost": ["abgew.", "+1 Reichweite"], "lanze": ["gilt", "+1 Reichweite, die ganze Linie hält 0,3 s an"]},
	"feuerleitung": {"geschuetz": ["verstärkt", "15 % schneller, Stellungen bis 2 Felder schießen auf sein Ziel und 15 % schneller"], "frost": ["verstärkt", "15 % schneller, Gebremste nehmen 20 % mehr von Stellungen bis 2 Felder"], "lanze": ["verstärkt", "15 % schneller, Stellungen bis 2 Felder schießen auf sein Ziel und 15 % schneller"]},
	"rhythmus": {"geschuetz": ["gilt", "jeder 4. Schuss doppelt"], "frost": ["abgew.", "jeder 4. Puls bremst doppelt so lange"], "lanze": ["gilt", "jeder 4. Strahl doppelt"]},
	"kaliber": {"geschuetz": ["gilt", "+40 % Schaden, Treffer werfen 0,5 Felder zurück"], "frost": ["–", "Kaliber ist Wucht – der Frostturm macht keinen Schaden"], "lanze": ["gilt", "+40 % Schaden, die ganze Linie fliegt 0,5 Felder zurück"]},
	"spaeher": {"geschuetz": ["gilt", "+1 Reichweite, jeder 5. Schuss betäubt"], "frost": ["abgew.", "+1 Reichweite, jeder 5. Puls betäubt alle in Reichweite"], "lanze": ["gilt", "+1 Reichweite, jeder 5. Strahl betäubt die ganze Linie"]},
	"spaeher_turm": {"geschuetz": ["verstärkt", "Reichweite des Scharfschützen, Stellungen bis 2 Felder sehen durch Rauch"], "frost": ["abgew.", "+1,5 Reichweite"], "lanze": ["verstärkt", "Reichweite des Scharfschützen, Stellungen bis 2 Felder sehen durch Rauch"]},
	"ueberladung": {"geschuetz": ["gilt", "Schaden ×2,5, Pause ×2"], "frost": ["abgew.", "Puls halb so oft, bremst auf 30 % und doppelt so lange"], "lanze": ["gilt", "Schaden ×2,5, Pause ×2"]},
	"ionisierung": {"geschuetz": ["gilt", "Getroffene nehmen 2 s 20 % mehr von allen anderen"], "frost": ["abgew.", "alle im Puls nehmen 2 s 20 % mehr von allen anderen"], "lanze": ["gilt", "die ganze Linie nimmt 2 s 20 % mehr von allen anderen"]},
	"plasmaleitung": {"geschuetz": ["verstärkt", "Treffer hinterlassen größere Plasmapfützen (3 s)"], "frost": ["verstärkt", "größere Frost-Pfützen, die bremsen (3 s)"], "lanze": ["verstärkt", "eine Linie aus größeren Pfützen (3 s)"]},
}
## A: Grundprägung je Truppenart und Turmtyp (Text fürs Turmmenü).
const BESATZUNG_TRUPPE_TURM := {
	"technogunner": {"geschuetz": "feuert 20 % schneller", "frost": "pulst 20 % häufiger", "lanze": "lädt 20 % schneller"},
	"scharfschuetze": {"geschuetz": "+1 Reichweite", "frost": "+0,5 Reichweite", "lanze": "+1 Reichweite"},
	"plasmawerfer": {"geschuetz": "Treffer streifen alles im Umkreis 0,8 mit 50 %", "frost": "Frostbrand: der Puls macht Schaden", "lanze": "breiterer Strahl"},
}


## Die Stufe-3-Karten einer Truppe in der laufenden Partie (mit v2 kommt „Besatzung“ dazu).
static func stufe_3(typ: String) -> Dictionary:
	var d: Dictionary = STUFE_3.get(typ, {})
	if not v2(typ):
		return d
	var mit := d.duplicate()
	mit["besatzung"] = STUFE_3_BESATZUNG
	return mit


## Warum es die Stufe-3-Karte `faehigkeit` zur Stufe-2-Karte `wahl2` nicht gibt ("" = es gibt sie).
static func stufe_3_sperre(wahl2: String, faehigkeit: String) -> String:
	return str((STUFEN_SPERRE.get(wahl2, {}) as Dictionary).get(faehigkeit, ""))


## Eintrag einer Fähigkeit, auch „Besatzung“ ({} = unbekannt).
static func stufe_3_eintrag(typ: String, faehigkeit: String) -> Dictionary:
	if faehigkeit == "besatzung":
		return STUFE_3_BESATZUNG
	return (STUFE_3.get(typ, {}) as Dictionary).get(faehigkeit, {})


## Werte einer Truppe aus einer Fabrik der Stufe `stufe` (ab Stufe 2 mit dem Wertepaket, ab Stufe 3 mit Fähigkeit).
static func einheit_daten(typ: String, stufe: int, faehigkeit: String = "", wahl2: String = "") -> Dictionary:
	var d: Dictionary = (EINHEITEN[typ] as Dictionary).duplicate()
	d["faehigkeit"] = faehigkeit if stufe >= 3 else ""
	if stufe >= 2 and v2(typ):
		_stufe_2_v2(d, typ, wahl2)   # Stufen v2
	elif stufe >= 2 and STUFE_2.has(typ):
		var paket: Dictionary = STUFE_2[typ]
		for k: String in paket["plus"]:
			d[k] = float(d[k]) + float(paket["plus"][k])
		for k: String in paket["mal"]:
			d[k] = float(d[k]) * float(paket["mal"][k])
		for k: String in paket.get("setze", {}):
			d[k] = paket["setze"][k]
	if d["faehigkeit"] == "bollwerk":
		d["leben"] = float(d["leben"]) * BOLLWERK_LEBEN
		d["schaden"] = float(d["schaden"]) * BOLLWERK_SCHADEN
		d["reichweite"] = BOLLWERK_REICHWEITE
	if stufe >= 4:   # Elite (Fabrik-Stufe 4, Sonde 7)
		d["leben"] = float(d["leben"]) * float(ELITE["leben"])
		d["schaden"] = float(d["schaden"]) * float(ELITE["schaden"])
		d["elite"] = true
	# Werte-Mods einer eigenen Karte
	d["leben"] = float(d["leben"]) * mod_faktor("truppen_leben")
	d["schaden"] = float(d["schaden"]) * mod_faktor("truppen_schaden")
	if float(d["reichweite"]) > 0.0:
		d["reichweite"] = maxf(0.5, float(d["reichweite"]) + mod("truppen_reichweite"))
	return d


## Stufen v2: Grundpaket und die Werte der gewählten Karte (die übrigen Wirkungen: stufen_v2.gd).
static func _stufe_2_v2(d: Dictionary, typ: String, wahl2: String) -> void:
	d["leben"] = float(d["leben"]) * float(STUFE_2_GRUND["leben"])
	d["schaden"] = float(d["schaden"]) * float(STUFE_2_GRUND["schaden"])
	d["wahl2"] = wahl2
	if wahl2 == "":
		return
	if typ == "scharfschuetze":
		d["klarsicht"] = true   # jede seiner Karten
	match wahl2:
		"lafette":
			d["stellung_bonus"] = stellung_bonus(d) + LAFETTE_REICHWEITE
		"kaliber":
			d["schaden"] = float(d["schaden"]) * KALIBER_SCHADEN
		"spaeher":
			d["reichweite"] = float(d["reichweite"]) + SPAEHER_REICHWEITE
		"rueckstoss":
			d["reichweite"] = float(d["reichweite"]) + RUECKSTOSS_REICHWEITE
			d["abklingzeit"] = float(d["abklingzeit"]) / RUECKSTOSS_TEMPO
		"ueberladung":
			d["schaden"] = float(d["schaden"]) * UEBERLADUNG_SCHADEN
			d["abklingzeit"] = float(d["abklingzeit"]) * UEBERLADUNG_PAUSE


# Ausbau der Batterie in drei Pfaden wie beim PliPlop – ein Hauptpfad bis Stufe 3 (KOSTEN_BATTERIE_STUFE),
# ein zweiter Pfad als Nebenpfad bis Stufe 2 (KOSTEN_BATTERIE_NEBEN), der dritte bleibt zu. Gekauft an der Pilotenfabrik:
# fabriken[pz]["stufe"] = Stufe im Hauptpfad, ["faehigkeit"] = Hauptpfad, ["wahl2"] = Nebenpfad als „pfad:stufe“.
# Die Pfade verändern denselben Schuss an verschiedenen Stellen und multiplizieren sich: Kaliber = wie stark ein Einschlag,
# Feuerfolge = wie viele Einschläge, Bodenpersonal = was jeder Einschlag zusätzlich auslöst (und Unterstützung).
# Ein Nebenpfad gibt dieselben Stufen 1 und 2 wie der Hauptpfad.
const BATTERIE_PFADE := {
	"kaliber": {"name": "Kaliber", "farbe": "ff9a3c", "text": "Stärkere Einschläge.", "stark": "Panzer, Gruppen", "schwach": "Verstreute",
		"stufen": [
			{"name": "Schwere Ladung", "text": "+40 % Schaden, größere Fläche, bläst Rauch weg."},
			{"name": "Von oben", "text": "Ignoriert Panzer und Frontschild."},
			{"name": "Schwerstes Kaliber", "text": "Schaden ×1,8, größere Fläche, betäubt kurz."},
		]},
	"feuerfolge": {"name": "Feuerfolge", "farbe": "7fe0ff", "text": "Mehr Einschläge.", "stark": "Viele Trupps, lange Gänge", "schwach": "Einzelziele",
		"stufen": [
			{"name": "Schnelllader", "text": "25 % schneller."},
			{"name": "Ladesystem", "text": "Lädt 3 Schüsse vor, Salve bei Kontakt."},
			{"name": "Feuerwalze", "text": "3 Nachschläge den Weg entlang, Furche bremst."},
		]},
	"bodenpersonal": {"name": "Bodenpersonal", "farbe": "c8a8ff", "text": "Die Piloten unterstützen.", "stark": "Mit Türmen und Truppen", "schwach": "Allein",
		"stufen": [
			{"name": "Funker", "text": "Markiert: +15 % Schaden von allen. Reservepilot."},
			{"name": "Spähdrohne", "text": "Drohne späht bis 4 Felder voraus."},
			{"name": "Schildtrupp", "text": "Energieschild, lädt in der Welle nach."},
		]},
}
const BATTERIE_NEBEN_MAX := 2
const BATTERIE_RAND_FAKTOR: float = 0.5      # Batterie-Einschlag: in der Mitte voller Schaden, zum Rand hin abfallend bis auf diesen Anteil (15.11.)
const BATTERIE_RAUCH_SEK: float = 2.5        # alle so viele Sekunden bläst eine Batterie mit Schwerer Ladung eine Rauchwolke weg
## Rohrmündung je Batterie-Bild (Pixel in der 48er-Zelle, Blick nach rechts) – dort sitzt das Mündungsfeuer,
## das über den Zellrand hinausreicht (Effekte.batterie_schuss). Fehlt ein Bild: BATTERIE_MUENDUNG_STANDARD.
const BATTERIE_MUENDUNG := {"bat_0": Vector2i(46, 11), "bat_1": Vector2i(46, 11), "bat_2": Vector2i(47, 11), "bat_3": Vector2i(46, 12),
	"bat_k1": Vector2i(47, 11), "bat_k2": Vector2i(37, 2), "bat_k3": Vector2i(47, 14), "bat_f1": Vector2i(47, 10), "bat_f2": Vector2i(46, 11), "bat_f3": Vector2i(29, 9)}
const BATTERIE_MUENDUNG_STANDARD := Vector2i(46, 12)
## Zahlen der Pfade (Platzhalter zum Testen).
const BATTERIE_WERTE := {
	"k1_schaden": 1.4, "k1_flaeche": 0.25,                       # Schwere Ladung: Schaden ×, Fläche + Felder
	"k2_rand": 0.75,                                             # Von oben: Anteil am Rand (sonst BATTERIE_RAND_FAKTOR)
	"k3_schaden": 1.8, "k3_flaeche": 0.4, "k3_betaeubt": 0.4, "k3_sperre": 2.0,   # Schwerstes Kaliber
	"f1_takt": 0.75,                                             # Schnelllader: Abklingzeit ×
	"f2_takt": 0.9, "f2_ladungen": 3, "f2_abstand": 0.3,         # Ladesystem: Abklingzeit ×, Vorrat, Abstand der Salve (s)
	"f3_nach": 3, "f3_anteil": 0.6, "f3_radius": 0.85, "f3_takt": 0.15,   # Feuerwalze: Nachschläge, Schaden-/Radiusanteil, Abstand (s)
	"f3_furche_sek": 4.0, "f3_furche_tempo": 0.7, "f3_furche_radius": 0.55,   # Furche: Dauer, Tempo darauf, Radius (Felder)
	"c1_mark_sek": 3.0, "c1_mark": 1.15,                         # Funker: Markierung
	"c2_weite": 4.0, "c2_sicht": 3.0, "c2_tempo": 3.5,           # Spähdrohne: Felder vor der Reichweite, Sichtradius, Flugtempo (Felder/s)
	"c3_laden": 0.02,                                            # Schildtrupp: Anteil des Schilds je Sekunde in der Welle
}


## Alte Spielstände, Phantome und Protokolle kennen nur die festen Stufen 1–3 (Reservepilot, Schwere Ladung,
## Energieschild) – auf die Pfade umdeuten. Ändert `f` (Eintrag einer Pilotenfabrik) direkt.
static func batterie_umdeuten(f: Dictionary) -> void:
	if str(f.get("typ", f.get("einheit", ""))) != "pilot" or str(f.get("faehigkeit", "")) != "" or int(f.get("stufe", 0)) <= 0:
		return
	match int(f["stufe"]):
		1:
			f["faehigkeit"] = "bodenpersonal"
		2:
			f["stufe"] = 1
			f["faehigkeit"] = "kaliber"
			f["wahl2"] = "bodenpersonal:1"
		_:
			f["stufe"] = 3
			f["faehigkeit"] = "bodenpersonal"
			f["wahl2"] = "kaliber:1"


const SCHILD_LEBEN: float = 450.0            # so viel hält ein Energieschild über ein Feld aus (Engstelle)
const SCHILD_LAENGE_ABZUG: float = 0.25      # jedes weitere Feld: Schild hält insgesamt weniger aus (450 / (1 + 0,25 · (Felder − 1)))


## Energieschild von Erdwall zu Erdwall (16.11.): je länger, desto weniger hält er insgesamt aus.
static func schild_leben(felder: int) -> float:
	return SCHILD_LEBEN / (1.0 + SCHILD_LAENGE_ABZUG * float(maxi(felder, 1) - 1))
const SCHILD_MIN_SCHADEN: float = 6.0        # auch Gegner ohne Angriff (Fahnenträger ...) drücken mit so viel je Schlag dagegen
const SCHILD_SCHLAG_SEK: float = 1.0         # Schlagtakt gegen den Schild, falls der Gegner keinen eigenen hat

# --- Railgun-Batterie ------------------------------------------------------
# Eigenes Gebäude am Boden (versperrt den Weg wie eine Fabrik). Nur Piloten bemannen sie – immer den nächsten
# freien Platz nach Fußweg. Sie feuert nur, solange alle Plätze besetzt sind.
const BATTERIE := {
	"blatt": "res://assets/sprites/batterie.png",
	"zelle": 48,
	"plaetze": 3,
	"leben": 300.0,
	"reichweite": 8.0,          # weit, über Wälle hinweg
	"flaeche": 0.8,             # Radius des Einschlags in Feldern (15.11.: vorher 1,5; 10.12. (Paul): 1,2 → 0,8, die Pfade machen sie aus)
	"schaden": 40.0,            # vorher 45 (14.11.: 65; 10.12. (Paul): 40 – Kaliber ist der Standardpfad)
	"abklingzeit": 5.0,         # Patch 17.11.: 15 % seltener (vorher 3,5; davor 4); 10.12. (Paul): 4,1 → 5,0
}

# --- Weg zur Stellung ------------------------------------------------------
## Drang in die Stellung je Truppe (16.11., Paul): Technogunner kämpft bei Gegnern in der Nähe lieber am Boden,
## der Scharfschütze will fast immer hinauf (außer ein Gegner steht direkt vor ihm), der Plasmawerfer liegt dazwischen.
##   nahwehr  = auf dem Weg zur Stellung nur auf Gegner so nah (Felder) stehen bleiben und schießen
##   gefahr   = Felder so nah an Gegnern meidet die Truppe auf dem Weg (0 = geht trotzdem); sonst wartet sie am Boden
const STELLUNG_DRANG := {
	"technogunner": {"nahwehr": 99.0, "gefahr": 2.0},
	"plasmawerfer": {"nahwehr": 2.0, "gefahr": 1.0},
	"scharfschuetze": {"nahwehr": 1.2, "gefahr": 0.0},
}
const STELLUNG_NAHWEHR_FELDER: float = 2.5   # Rückfall für Truppen ohne Eintrag in STELLUNG_DRANG
const STELLUNG_TROTZDEM_FELDER: int = 4      # so nah an der Stellung wird auch durch die Gefahr hindurch gegangen
const STELLUNG_DURCHGEHEN_FELDER: int = 3     # so viele Felder vor der Stellung wird gar nicht mehr angehalten
const GEFAHR_RADIUS: float = 2.0   # Felder: Truppen auf dem Weg zu Stellung/Batterie meiden Felder so nah an Gegnern

# --- Stellungen und Türme ------------------------------------------------
const WACHPOSTEN_BONUS: float = 1.0  # Stellung auf einem einzelnen Erdwall ohne Nachbarwälle (Streubau): zusätzliche Reichweite
const POSTEN_REICHWEITE_BONUS: float = 1.0 # Extra-Reichweite von oben, falls eine Einheit keinen eigenen Wert hat ("stellung_bonus")
const TURM_NACHBARN: int = 3               # so viele angrenzende Erdwälle braucht ein Turm (T-Stück oder Kreuzung)
# Formtürme: Die Form der freien Nachbarwälle bestimmt, welcher Turm entsteht (Stützregel wie bisher).
#   Kreuzung (4) = Funkturm · T-Stück (3) = Geschützturm
#   lange Ecke (Ecke, beide Arme 2 Erdwälle lang) = Frostturm
#   Klammer (gerades Stück, an beiden Enden biegt die Mauer ab: ⊐) = Lanzenturm
#   Treppe (keine Nachbarwälle, nur schräg an zwei gegenüberliegenden Ecken) = Heilturm
const TURMARTEN := {
	"geschuetz": {"name": "Geschützturm", "form": "T-Stück", "nachbarn": 3, "farbe": "7fe0ff",
		"reichweite": 3.5, "schaden": 16.0, "abklingzeit": 0.9,
		"text": "Schießt schnell auf ein Ziel. Der Allrounder."},
	"frost": {"name": "Frostturm", "form": "Lange Ecke", "nachbarn": 4, "farbe": "bfefff",
		"reichweite": 3.0, "schaden": 0.0, "abklingzeit": 1.5, "bremse_sek": 1.6, "bremse_tempo": 0.65,   # gebufft (vorher 1,2 s auf 80 %)
		"text": "Kein Schaden, aber sein Frostpuls bremst alle Gegner in Reichweite und Sicht 1,6 Sekunden auf 65 % Tempo."},
	"funk": {"name": "Funkturm", "form": "Kreuzung", "nachbarn": 4, "farbe": "ffd34d",
		"reichweite": 2.5, "schaden": 0.0, "abklingzeit": 0.0, "feuer_faktor": 0.75,
		"text": "Schießt nicht selbst. Truppen in Stellungen im Umkreis feuern 25 % schneller."},
	"heil": {"name": "Heilturm", "form": "Treppe", "nachbarn": 2, "farbe": "7dff9a",
		"reichweite": 2.5, "schaden": 0.0, "abklingzeit": 2.0, "heilung": 8.0,
		"text": "Schießt nicht. Heilt alle 2 Sekunden eigene Truppen im Umkreis um 8 Leben."},
	"lanze": {"name": "Lanzenturm", "form": "Klammer", "nachbarn": 4, "farbe": "ff8a3d",
		"reichweite": 6.0, "schaden": 45.0, "abklingzeit": 4.0, "breite": 0.35,
		"text": "Langsamer, schwerer Strahl: trifft alles in gerader Linie."},
	# Truppenturm – nur der Irrtürmer (Werte.truppenturm()), auf einem Erdwall mit genau zwei
	# Nachbarwällen, wenn keine andere Form passt (oder über die eigene Baukachel). 21.11. (Paul): Die Besatzung schießt
	# aus dem Turm; heraus kommt sie nur zu einem bedrohten Checkpoint im Umkreis „ausfall_felder“. Hält bis zu „werkschutz“ Technogunner (Werkschutz), die
	# nachkommen, wenn einer fällt (PRODUKTION_SEK / „nachschub“). Ab Turmstufe 2 kommen sie mit dem Wertepaket.
	"truppen": {"name": "Truppenturm", "form": "Zwei Nachbarwälle", "nachbarn": 2, "farbe": "c9a6ff",
		"reichweite": 3.0, "schaden": 0.0, "abklingzeit": 0.0, "werkschutz": 2, "nachschub": 1.0, "leben_mal": 1.0,
		"ausfall_felder": 4.0, "ausfall_ruhe": 3.0,
		"gunner": 1, "pilot": 1,   # Besatzung im Normalmodus – Technogunner (= Läufe) und Pilot; „werkschutz“ gilt weiter im Brakk-Mode
		"text": "Nur Irrtürmer: Turm mit eigener Besatzung. Je Technogunner im Turm feuert ein Lauf, leer schweigt er. Wird ein Checkpoint im Umkreis von 4 Feldern bedroht, rücken sie aus. Drei Pfade: Sturmtrupp, Koloss, Werkstatt."},
	# PliPlop 3cK – nur der Irrtürmer (Werte.pliplop()), ohne Formvorschrift auf einem einzelnen Erdwall ohne
	# Nachbarn, mehrere erlaubt. Ab Stufe 2 ein Pfad (Werte.PLIPLOP_TURM).
	"pliplop": {"name": "PliPlop 3cK", "form": "Einzelwall", "nachbarn": 0, "farbe": "7fe0ff",
		"reichweite": 2.0, "schaden": 8.0, "abklingzeit": 0.8,
		"text": "Nur Irrtürmer: kleiner rollender Turm auf einem einzelnen Erdwall ohne Nachbarwälle, der erste für 100, jeder weitere doppelt so teuer, ohne Obergrenze. Schwacher Einzelschuss, ab Stufe 2 ein Hauptpfad (bis Stufe 3): Kampfgestell, Karussell oder Breitwalze – dazu ein zweiter Pfad bis Stufe 2."},
}
# Turmupgrades (Klick auf den Turm), wie bei den Fabriken: Stufe 2 fest (TURM_STUFE_2_WAHL: Wahl), auf Stufe 3 eine Fähigkeit.
const FORMTUERME_ZAHL := 5   # Baumeister und Formenlehre zählen die fünf Formtürme (ohne Truppenturm)
static var KOSTEN_TURM_STUFE: Array[int] = [125, 300]   # Patch 17.11.: vorher 175/450 (Upgrades lohnten sich für den Schaden kaum)
const TURM_STUFE_2 := {
	"geschuetz": {"abklingzeit": 0.65, "reichweite": 4.0, "schaden": 22.0, "text": "Starke Kanone: 22 statt 16 Schaden, alle 0,65 statt 0,9 Sekunden, 4 statt 3,5 Felder."},   # +6 Schaden (Paul: Stufe 2 zu schwach)
	"frost": {"bremse_sek": 2.4, "bremse_tempo": 0.55, "text": "Bremst länger und stärker: 2,4 statt 1,6 Sekunden, auf 55 statt 65 % Tempo."},
	"funk": {"reichweite": 3.5, "feuer_faktor": 0.7, "text": "Größerer Umkreis (3,5 statt 2,5 Felder), Stellungen feuern 30 % statt 25 % schneller."},
	"lanze": {"schaden": 80.0, "text": "Stärkerer Strahl: 80 statt 45 Schaden."},   # vorher 65
	"heil": {"heilung": 14.0, "text": "Heilt mehr: 14 statt 8 Leben."},   # vorher 12
	"truppen": {"werkschutz": 3, "gunner": 2, "reichweite": 3.5, "text": "2 Technogunner der Stufe 2 (2 Läufe, mehr Schaden), 3,5 Felder Reichweite."},   # „gunner“ 2
	"pliplop": {"text": "Pfad wählen: Kampfgestell, Karussell oder Breitwalze."},   # Werte stehen in PLIPLOP_TURM (8.12.: neue Pfade)
}
const TURM_STUFE_3 := {
	"pliplop": {},   # der PliPlop wählt seinen Pfad schon auf Stufe 2 (PLIPLOP_TURM)
	"truppen": {   # Truppenturm (Irrtürmer)
		"nachschub": {"name": "Schneller Nachschub", "nachschub": 2.0, "text": "Werkschutz kommt doppelt so schnell nach.",
			"stark": "lange Gefechte, viele Verluste", "schwach": "nicht stärker, solange keiner fällt"},
		"panzer": {"name": "Schwere Rüstung", "leben_mal": 1.6, "text": "Werkschutz hat beim Ausfall 60 % mehr Leben.",
			"stark": "Engstellen, Nahkämpfer", "schwach": "kommt nicht schneller nach"},
	},
	"geschuetz": {
		"doppelschuss": {"name": "Doppelschuss", "ziele": 2, "text": "Trifft zwei Gegner zugleich.",
			"stark": "gegen Rudel", "schwach": "nicht stärker gegen einzelne zähe Gegner"},
		"schwer": {"name": "Schwere Munition", "schaden": 55.0, "abklingzeit": 1.1, "neu": {"schaden_mal": 2.5, "abklingzeit_mal": 1.7}, "text": "55 statt 22 Schaden, dafür alle 1,1 Sekunden.",   # vorher 35 (sonst schwächer als Stufe 2)
			"stark": "gegen Belagerungsturm und Sphären", "schwach": "schwach gegen Hunderudel"},
	},
	"frost": {
		"schockfrost": {"name": "Schockfrost", "schock_sek": 0.5, "schock_alle": 6.0, "text": "Alle 6 Sekunden friert er die Gegner im Umkreis 0,5 Sekunden komplett ein.",
			"stark": "stoppt den Fahnensturm", "schwach": "dazwischen nur der normale Puls"},
		"sproede": {"name": "Sprödes Eis", "sproede": 1.15, "text": "Gegner, die er bremst, nehmen 15 % mehr Schaden von allem.",
			"stark": "stark neben Lanze und Stellungen", "schwach": "nutzlos ohne Schützen in der Nähe"},
	},
	"funk": {
		"verstaerker": {"name": "Verstärker", "feuer_faktor": 0.6, "neu": {"feuer_faktor_plus": -0.1, "boden_faktor_plus": -0.1}, "text": "Stellungen im Umkreis feuern 40 % statt 30 % schneller.",
			"stark": "reiner Schadensbonus", "schwach": "hilft nicht gegen Rauch"},
		"peilsender": {"name": "Peilsender", "peilung": true, "posten_weite": 0.5, "text": "Truppen in Stellungen im Umkreis sehen durch Rauch (Klarsicht) und schießen 0,5 Felder weiter.",
			"stark": "gegen Rauchwerfer, lange Gänge", "schwach": "kein zusätzliches Tempo"},
	},
	"lanze": {
		"durchschlag": {"name": "Durchschlag", "reichweite": 8.0, "abklingzeit": 5.0, "neu": {"reichweite_plus": 2.0, "abklingzeit_mal": 1.25}, "durch_waelle": true, "text": "Der Strahl geht durch Erdwälle und reicht 8 Felder, dafür alle 5 Sekunden.",
			"stark": "trifft auch den Gang dahinter", "schwach": "feuert seltener"},
		"doppelstrahl": {"name": "Doppelstrahl", "strahlen": 2, "text": "Zwei Strahlen kurz hintereinander.",
			"stark": "mehr Schaden im langen Gang", "schwach": "nicht breiter, nicht weiter"},
	},
	"heil": {
		"weitbereich": {"name": "Weitbereich", "reichweite": 4.5, "neu": {"reichweite_plus": 2.0}, "text": "Heilt 4,5 statt 2,5 Felder weit.",   # 19.12. Paul (S), Platzhalter
			"stark": "deckt eine ganze Front", "schwach": "hilft lahmen Türmen nicht"},
		"instand": {"name": "Instandsetzung", "instand_sek": 4.0, "reichweite": 3.5, "neu": {"reichweite_plus": 0.5, "turm_heilung": 1.0}, "befehl24": {"instand_sek": 8.0, "reichweite": 2.5},   # befehl24 = Werte der Technoclan-Türme dort
			"text": "Türme im Umkreis, die Myr-Drohnen lahmgelegt haben, laufen nach 4 Sekunden wieder. Heilt und repariert 3,5 statt 2,5 Felder weit.",
			"stark": "Antwort auf den Belagerungsturm", "schwach": "rettet keine gefallenen Truppen"},
	},
}
## Der Brakk-Mode behält das Feldlazarett des Heilturms, überall sonst gibt es den Weitbereich.
const HEIL_STUFE_3_BRAKK := {
	"lazarett": {"name": "Feldlazarett", "lazarett": 3, "text": "Fällt eine Truppe im Umkreis, steht sie mit halbem Leben wieder auf – dreimal pro Runde.",   # lazarett = Zahl je Runde und Turm
		"stark": "spart teure Truppen", "schwach": "nur dreimal pro Runde"},
	"instand": TURM_STUFE_3["heil"]["instand"],
}


# --- 20.12. Paul (U): Formtürme mit drei Wahlen je Stufe (Normalmodus, Sandbox, Phantom-Verteidigung) ----------------
## Stufe 2 ist eine Wahl aus drei. Grundpaket für alle drei, die Wahl kommt obendrauf: "<Wert>" setzt, "<Wert>_mal" und
## "<Wert>_plus" rechnen weiter – auch auf Stufe 3 und auf die Werte der Verwandlung (TurmPfade.wert). "s4" setzt Werte nur
## dort. Ein Turm ohne gespeicherte Wahl (alte Stände, Phantome, Brakk-Mode) behält das feste Paket TURM_STUFE_2.
const TURM_STUFE_2_GRUND := {   # 20.12. Paul (U), Platzhalter
	"geschuetz": {"schaden": 20.0, "abklingzeit": 0.75, "reichweite": 3.5},
	"lanze": {"schaden": 65.0},
	"frost": {"bremse_sek": 1.8, "bremse_tempo": 0.6},
	"heil": {"heilung": 11.0},
	"funk": {"reichweite": 3.0, "feuer_faktor": 0.73},
}
const TURM_STUFE_2_GRUND_TEXT := {
	"geschuetz": "Dazu immer: 20 Schaden alle 0,75 s.",
	"lanze": "Dazu immer: 65 Schaden.",
	"frost": "Dazu immer: bremst 1,8 s auf 60 % Tempo.",
	"heil": "Dazu immer: 11 Leben je Puls.",
	"funk": "Dazu immer: Umkreis 3 Felder, Stellungen feuern 27 % schneller.",
}
const TURM_STUFE_2_WAHL := {   # 20.12. Paul (U), alle Zahlen Platzhalter; "kenn" = Kennfarbe wie bei den Truppen (STIL.md §8)
	"geschuetz": {
		"kurz": {"name": "Kurzer Takt", "kenn": "takt", "abklingzeit_mal": 0.75, "text": "Feuert 25 % öfter nach.",
			"stark": "viele kleine Gegner", "schwach": "Panzer"},
		"hart": {"name": "Hartkern", "kenn": "wucht", "schaden_mal": 1.4, "text": "40 % mehr Schaden je Schuss.",
			"stark": "Panzer", "schwach": "Rudel"},
		"rohr": {"name": "Langes Rohr", "kenn": "lage", "reichweite_plus": 1.0, "text": "1 Feld mehr Reichweite.",
			"stark": "frühes Feuer, lange Gänge", "schwach": "kein Mehrschaden"},
	},
	"lanze": {
		"dicht": {"name": "Dichtstrahl", "kenn": "wucht", "schaden_mal": 1.35, "orbital_schaden_mal": 1.35, "zaun_dps_mal": 1.35, "fokus_dps_mal": 1.35, "fokus_knall_mal": 1.35,
			"text": "35 % mehr Schaden.", "stark": "zähe Ziele", "schwach": "verstreute Gegner"},
		"schnell": {"name": "Schnellladung", "kenn": "takt", "abklingzeit_mal": 0.75, "orbital_alle_mal": 0.75, "zaun_dps_mal": 1.25, "fokus_lade_mal": 0.75,
			"text": "Lädt in 3 statt 4 Sekunden.", "stark": "laufende Trupps", "schwach": "Panzer"},
		"breit": {"name": "Breitstrahl", "kenn": "lage", "breite": 0.6, "s4": {"zaun_breite": 0.6, "fokus_radius": 1.6},
			"text": "Der Strahl ist fast doppelt so breit.", "stark": "Rudel, Doppelkolonnen", "schwach": "Einzelziele"},
	},
	"frost": {
		"tief": {"name": "Tiefkälte", "kenn": "wucht", "bremse_tempo": 0.48, "eis_alle_mal": 0.8, "text": "Bremst auf 48 % Tempo.",
			"stark": "Feuer direkt am Turm", "schwach": "wirkt nur im Umkreis lange"},
		"nachfrost": {"name": "Nachfrost", "kenn": "takt", "bremse_sek": 3.6, "eis_sek_mal": 1.5, "text": "Die Bremse hält 3,6 Sekunden.",
			"stark": "Feuer weiter hinten im Gang", "schwach": "bremst nicht stärker"},
		"weitfrost": {"name": "Weitfrost", "kenn": "lage", "reichweite_plus": 1.0, "text": "1 Feld mehr Umkreis.",
			"stark": "breite Wege", "schwach": "bremst nicht stärker"},
	},
	"heil": {
		"dosis": {"name": "Starke Dosis", "kenn": "wucht", "heilung": 16.0, "entzug_mal": 1.45, "s4": {"muni_heilung": 16.0}, "text": "16 Leben je Puls.",
			"stark": "zähe Truppen", "schwach": "verschwendet an Leichtverletzte"},
		"puls": {"name": "Schneller Puls", "kenn": "takt", "abklingzeit": 1.4, "s4": {"muni_jeder": 3}, "text": "Pulst alle 1,4 statt 2 Sekunden.",
			"stark": "Dauerbeschuss", "schwach": "einzelne schwere Treffer"},
		"hilfe": {"name": "Erste Hilfe", "kenn": "verbund", "erste_mal": 2.5, "erste_unter": 0.4, "text": "Truppen unter 40 % Leben bekommen das 2,5-Fache.",
			"stark": "knapp Überlebende", "schwach": "Truppen mit viel Leben"},
	},
	"funk": {
		"sender": {"name": "Starker Sender", "kenn": "wucht", "feuer_faktor": 0.66, "stoer_sek_mal": 1.25, "text": "Stellungen feuern 34 % statt 27 % schneller.",
			"stark": "starke Stellungen dicht dran", "schwach": "verteilter Bau"},
		"mast": {"name": "Hoher Mast", "kenn": "lage", "reichweite_plus": 1.0, "text": "1 Feld mehr Umkreis.",
			"stark": "verteilte Stellungen", "schwach": "kein Tempo dazu"},
		"boden": {"name": "Bodenkanal", "kenn": "verbund", "boden_faktor": 0.85, "text": "Auch Truppen am Boden im Umkreis feuern 15 % schneller.",
			"stark": "Bollwerk, Feuerteam, Endkampf", "schwach": "wer nur Stellungen baut"},
	},
}
const TURM_KENNFARBE := {"wucht": "c87743", "takt": "70d0da", "lage": "b08fb0", "verbund": "b8c0c6"}
## Stufe 3 außerhalb des Brakk-Mode: die dritte Fähigkeit je Formturm, dazu neue Texte der beiden alten.
const TURM_STUFE_3_NEU := {   # 20.12. Paul (U), alle Zahlen Platzhalter
	"geschuetz": {
		"schwer": {"text": "2,5-facher Schaden, dafür 1,7-fache Pause."},
		"bresche": {"name": "Bresche", "bresche_jeder": 4, "bresche_sek": 3.0, "bresche_panzer": 3.0,
			"text": "Jeder 4. Treffer auf dasselbe Ziel reißt es 3 s auf: kein Panzer, kein Frontschild, für alle. Bosse und Eliten verlieren nur 3 Panzer.",
			"stark": "Schildträger, Belagerungsturm, Schwarmgeist", "schwach": "Hunde und Drohnen"},
	},
	"lanze": {
		"durchschlag": {"text": "Der Strahl geht durch Erdwälle und reicht 2 Felder weiter, dafür 25 % mehr Pause."},
		"thermo": {"name": "Thermoschock", "thermo_bremse": 1.6, "thermo_eis": 2.5,
			"text": "Gebremste nehmen 60 % mehr, Eingefrorene 150 % mehr vom Strahl. Der Treffer verbraucht Bremse und Eis.",
			"stark": "zähe Trupps in einer Frostzone", "schwach": "wirkungslos ohne Bremse"},
	},
	"frost": {
		"laehmung": {"name": "Frostlähmung", "laehm_tempo": 0.65, "laehm_heilung": 0.5,
			"text": "Gebremste greifen 35 % langsamer an, nehmen Checkpoints 35 % langsamer ein und werden nur halb geheilt.",
			"stark": "Sanitäter, Sturm auf den Checkpoint", "schwach": "Sprenger, Belagerungsturm"},
	},
	"heil": {
		"weitbereich": {"text": "Heilt 2 Felder weiter."},
		"instand": {"text": "Lahmgelegte Türme im Umkreis laufen nach 4 Sekunden wieder, beschädigte bekommen die Heilmenge. Ein halbes Feld mehr Umkreis."},
		"schutzpuls": {"name": "Schutzpuls", "schild_puls": 30.0, "schild_halt": 4.0,
			"text": "Überschüssige Heilung wird Schild, bis 30 je Truppe. Er verfällt 4 s nach dem letzten Puls.",
			"stark": "der erste Treffer, Sphären", "schwach": "Dauerfeuer"},
	},
	"funk": {
		"verstaerker": {"text": "Stellungen im Umkreis feuern noch einmal 10 % schneller."},
		"einsatz": {"name": "Einsatzfunk", "einsatz_sek": 2.0, "einsatz_tempo": 2.0,
			"text": "Fällt eine Truppe in einer Stellung im Umkreis, baut ihre Fabrik den Ersatz in 2 s. Er läuft doppelt so schnell auf den Platz.",
			"stark": "Schleuder, Sphären, Drohnen", "schwach": "solange niemand fällt"},
	},
}
## Ausbaubaum: welche Karte der nächsten Stufe gut zu einer Karte passt (leuchtet), alles andere ist gedämpft.
const TURM_PARTNER := {   # 20.12. Paul (U)
	"kurz": ["doppelschuss", "bresche"], "hart": ["doppelschuss", "schwer"], "rohr": ["doppelschuss", "schwer", "bresche"],
	"dicht": ["durchschlag", "doppelstrahl", "thermo"], "schnell": ["doppelstrahl", "thermo"], "breit": ["durchschlag", "doppelstrahl"],
	"tief": ["sproede", "laehmung"], "nachfrost": ["sproede", "laehmung"], "weitfrost": ["schockfrost", "sproede", "laehmung"],
	"dosis": ["instand", "schutzpuls"], "puls": ["weitbereich", "schutzpuls"], "hilfe": ["weitbereich", "instand"],
	"sender": ["verstaerker", "peilsender"], "mast": ["peilsender", "einsatz"], "boden": ["verstaerker", "einsatz"],
	"doppelschuss": ["krater", "salve"], "schwer": ["krater", "salve"], "bresche": ["gatling", "salve"],
	"durchschlag": ["laserzaun", "fokus"], "doppelstrahl": ["laserzaun", "fokus"], "thermo": ["orbital", "fokus"],
	"schockfrost": ["kryo", "speicher"], "sproede": ["kryo", "speicher"], "laehmung": ["gletscher", "speicher"],
	"weitbereich": ["wiederaufbereiter", "munition"], "instand": ["wiederaufbereiter", "entzug"], "schutzpuls": ["entzug", "munition"],
	"verstaerker": ["kommando", "netz"], "peilsender": ["kommando", "netz"], "einsatz": ["netz"],
}
## Deckel, nur Normalmodus, Sandbox und Phantom-Verteidigung (TurmPfade). Schaden- und Tempo-Verstärker haben keinen.
const TURM_DECKEL := {   # 20.12. Paul (U), Platzhalter
	"still_sek": 1.5, "still_fenster": 6.0, "still_gross": 0.5,   # Stillstand je Gegner und Fenster (Große: Anteil davon)
	"stoer_sperre": 9.0,     # Störsender: derselbe Gegner höchstens einmal in so vielen Sekunden
	"orbital_sperre": 8.0,   # Orbitallanze: dasselbe Ziel höchstens ein Schlag in so vielen Sekunden
	"eis_gesamt": 4,         # Gletscher: Blöcke auf der ganzen Karte
}

## Die Stufe-3-Fähigkeiten einer Turmart in der laufenden Partie.
static func turm_stufe_3(art: String) -> Dictionary:
	if bau_wie_brakk:
		return HEIL_STUFE_3_BRAKK if art == "heil" else TURM_STUFE_3[art]
	if not TURM_STUFE_3_NEU.has(art):
		return TURM_STUFE_3[art]
	if not _stufe_3_neu.has(art):
		var alle := {}
		for k: String in TURM_STUFE_3[art]:
			alle[k] = (TURM_STUFE_3[art][k] as Dictionary).merged(TURM_STUFE_3_NEU[art].get(k, {}), true)
		for k: String in TURM_STUFE_3_NEU[art]:
			if not alle.has(k):
				alle[k] = TURM_STUFE_3_NEU[art][k]
		_stufe_3_neu[art] = alle
	return _stufe_3_neu[art]


static var _stufe_3_neu := {}


## Eintrag der Stufe-2-Wahl eines Formturms ({} = keine, also das alte feste Paket).
static func turm_stufe_2_eintrag(art: String, wahl: String) -> Dictionary:
	return (TURM_STUFE_2_WAHL.get(art, {}) as Dictionary).get(wahl, {})


## Passt die Karte `b` der nächsten Stufe zur Karte `a` der vorigen (Ausbaubaum)?
static func turm_passt(a: String, b: String) -> bool:
	return (TURM_PARTNER.get(a, []) as Array).has(b)


## Stufe-3-Fähigkeit aus Spielständen, Phantomen und Protokollen: Das Feldlazarett ist außerhalb des Brakk-Mode der Weitbereich.
static func turm_faehigkeit(name: String) -> String:
	return "weitbereich" if name == "lazarett" and not bau_wie_brakk else name


const KOSTEN_SPIEGEL: int = 50     # Spiegel auf einem Erdwall: Bodentruppen schießen über ihn um die Ecke
const KOSTEN_MAGNET: int = 60      # Magnet auf einem Erdwall: zieht Gegner in einer Linie zu sich heran (Richtung mit [T])
const MAGNET := {
	"laenge": 4,                 # so viele Felder reicht die Linie vor dem Magneten (endet am ersten Hindernis)
	"abklingzeit": 6.0,          # Sekunden zwischen zwei Zügen
	"zug": 1.5,                  # so weit (Felder) zieht er die Gegner heran – höchstens bis vor den Magneten
}
# Schildgenerator: steht in einem Hof (freie Felder, rundum von Erdwällen eingeschlossen) auf einem Feld.
# Seine Kuppel deckt den ganzen Ring samt Rand: Truppen darunter nehmen weniger Schaden, Steine der Schleuder und Rauch prallen ab.
const KOSTEN_GENERATOR: int = 150
const HOF_MIN: int = 2             # so viele Felder muss ein Hof mindestens haben (der Generator braucht zwei)
const HOF_MAX: int = 36            # Zitadelle bis Stufe III (6×6 innen); größere eingeschlossene Flächen zählen nicht (vorher 12)
## Zitadelle (19.11., vorher „Hof“): Stufe nach Innenfläche – I bis 4 Felder (2×2), II bis 16 (4×4), III bis 36 (6×6).
const ZITADELLE_STUFEN: Array[int] = [4, 16, 36]
const ZITADELLE_III_AB_WELLE: int = 10   # Stufe III erst ab dieser Welle (sonst deckt die Kuppel zu früh zu viel Weg)


static func zitadelle_stufe(felder: int) -> int:
	for i in ZITADELLE_STUFEN.size():
		if felder <= ZITADELLE_STUFEN[i]:
			return i + 1
	return 0

const KUPPEL_SCHUTZ: float = 0.4   # Truppen unter der Kuppel nehmen so viel weniger Schaden
const KUPPEL_RAND: float = 1.0     # Felder: so weit reicht die Kuppel über den äußersten Wall des Rings hinaus
static var KOSTEN_PANZER: int = 30     # Panzerung eines Erdwalls: Die erste Sprengung nimmt nur die Panzerung
const TURM := {
	"leben": 90.0,               # so viel Schaden durch Myr-Drohnen, dann ist er für den Rest der Runde lahmgelegt
	"reichweite": 3.5,
	"schaden": 16.0,
	"abklingzeit": 0.9,
}

# --- Anführer (19.11.) --------------------------------------------------------------------------
## vier Anführer, einer wird vor der Partie gewählt (Liste und Texte: scripts/anfuehrer.gd).
## Der laufende steht in `anfuehrer` (beim Partiestart gesetzt; Zwischenstand, Protokoll und Phantome tragen ihn mit).
## ANFUEHRER_STANDARD sind die Regeln wie bisher (= Brakk). ANFUEHRER_WERTE überschreibt je Anführer einzelne
## Schlüssel; was fehlt, gilt wie Standard. Die Haken im Spiel fragen nur die Funktionen unten ab – für Brakk
## liefern sie genau die alten Zahlen.
static var anfuehrer := "brakk"
const ANFUEHRER_STANDARD := {
	"preis_wall": 1.0,             # Faktor auf KOSTEN_WALL
	"preis_fabrik": 1.0,           # Faktor auf KOSTEN_FABRIK (die erste; jede weitere wie gewohnt teurer)
	"preis_fabrik_stufe": 1.0,     # Faktor auf KOSTEN_STUFE (Fabrik-Stufen, nicht die Batterie)
	"preis_turm_stufe": 1.0,       # Faktor auf KOSTEN_TURM_STUFE
	"max_fabriken": 0,             # höchstens so viele Fabriken (0 = unbegrenzt; Pilotenfabriken zählen nicht)
	"turm_max_stufe": 3,           # höchste Turmstufe (mehr als 3 gibt es nicht)
	"truppen_je_fabrik": 0,        # so viele Truppen je Fabrik mehr (negativ = weniger, mindestens 1)
	"stuetze_legt_still": true,    # fehlt einem Turm eine Stütze, schweigt er
	"zins_stufen": null,           # Zinsdeckel: so viele Schritte zählen (je ZINS_JE_SCHRITT); Standard = ZINS_STUFEN, siehe af()
	"praemie_faktor": 1.0,         # Faktor auf die Prämie je besiegtem Gegner
	"erstattung": ERSTATTUNG,      # Anteil beim Abriss von Älterem
	"start_leben": 0,              # so viele Leben mehr zu Beginn (auf das Startleben der Karte)
	"startpaket_waelle": null,     # so viele Erdwälle gratis, sobald sie frei sind; Standard = STARTPAKET_WAELLE, siehe af()
	"gesperrt": [],                # Bauwerke, die dieser Anführer nicht hat (Schlüssel wie main.gd BAUTEN, z. B. "generator")
	"figur": "brakk",              # Figur auf Slot [8] ("" = folgt, Slot gesperrt); 7.12. (F1): "sonde7" / "irrtuermer" = FIGUREN
	"truppen_fest": 0,             # jede Fabrik hält genau so viele Truppen, auch spezialisiert und im Gegenangriff (0 = wie gewohnt)
	"fabrik_max_stufe": 3,         # höchste Fabrikstufe (4 = Elite, siehe ELITE)
	"auftraege": false,            # Pauls Aufträge (scripts/auftraege.gd)
	"mg_stellung": false,          # Stellungen sind MG-Stellungen (MG_NEST)
	"truppenturm": false,          # Formturm „Truppenturm“ auf geraden Wällen (TURMARTEN.truppen)
	"pliplop": false,              # PliPlop 3cK als Turm (Werte.PLIPLOP_TURM)
	"nachschub_stellungen": null,  # Gratis-Stellungen je Bauphase; Standard = NACHSCHUB_STELLUNGEN (Economy-Modell), siehe af()
	"zins_staffel": null,          # eigene Zinsstaffel des Anführers [[Obergrenze, Satz], …] (null = die des Economy-Modells)
	"namhafte": false,             # Truppen werden namhaft, überleben die Runde, Elite nur mit Namhaftem (namhaft.gd)
	"nachschub_waelle": null,      # Gratis-Erdwälle je Bauphase; Standard = NACHSCHUB_WAELLE (Economy-Modell), siehe af()
	"turmarten": [],               # nur diese Formtürme (Schlüssel aus TURMARTEN); leer = alle
}
## Perks der drei neuen Anführer. Brakk bleibt leer = alles wie bisher.
const ANFUEHRER_WERTE := {
	"brakk": {},
	"irrtuermer": {"figur": "irrtuermer", "max_fabriken": 4, "turm_max_stufe": 4, "preis_turm_stufe": 0.75, "stuetze_legt_still": false,
		"nachschub_waelle": 7, "startpaket_waelle_brakk": 12, "truppenturm": true, "pliplop": true},   # 7 Erdwälle je Runde statt 12 Gratis-Wällen; die 12 bleiben nur im Brakk-Mode (unverändert). 9.12. (Paul): höchstens 4 Fabriken (vorher 3), Fabrik-Stufen ohne Aufschlag (vorher ×1,2)
	"sonde7": {"figur": "sonde7", "preis_fabrik": 0.5, "truppen_fest": 1, "preis_fabrik_stufe": 0.75, "fabrik_max_stufe": 4, "mg_stellung": true,
		"turmarten": ["funk", "heil"], "gesperrt": ["generator"], "nachschub_stellungen": 0, "namhafte": true},   # keine Gratis-Stellung; S2: namhafte Truppen. 9.12. (Paul): nur Funk- und Heilturm, dafür bis Stufe 3 (vorher alle Türme bis Stufe 2)
	"paul": {"figur": "paul", "zins_stufen": 10, "praemie_faktor": 1.5, "erstattung": 0.75, "start_leben": -5,
		"auftraege": true, "zins_staffel": PAUL_ZINS_STAFFEL, "turm_max_stufe": 4, "fabrik_max_stufe": 4},   # Erdwälle normal, Figur Paul, umgedrehte Zinsstaffel. 9.12. (Paul): alle Stufen der anderen Helden – Turm Stufe 4 (wie Irrtürmer) und Fabrik Stufe 4 / Elite (wie Sonde 7, ohne Namhafte), zum normalen Preis
}
## Vorgabe Paul: „so what“ – umgedrehte Staffel – je mehr auf dem Konto, desto höher der Satz (Platzhalter, nach
## Playtest anpassen). Dazu PAUL_ZINS_PLUS aus dem Perk „Zinseszins“ (paul.gd) auf jeden Satz.
const PAUL_ZINS_STAFFEL := [[100, 0.02], [250, 0.05], [500, 0.08], [1000, 0.12], [999999, 0.16]]
static var PAUL_ZINS_PLUS := 0.0
## Goldene Munition – eigener Schaden +PAUL_GOLD_JE % je PAUL_GOLD_SCHRITT Gold beim Wellenstart, ohne Deckel.
const PAUL_GOLD_SCHRITT := 50
const PAUL_GOLD_JE := 0.01
## Horten wird bestraft – jeder Gegner, der durchkommt, plündert so viel vom Konto (zusätzlich zur Leck-Sperre).
const PAUL_PLUENDERUNG := 0.03
## Paul-Marken je erfülltem Auftrag (nach Stufe) und Marken bis zur nächsten Beförderung (wächst je Stufe)
const PAUL_MARKEN := [1, 2, 3, 5]
const PAUL_BEFOERDERUNG := [3, 5, 7, 9, 11, 13, 15]
## Draft – so viele Karten, so viele davon wählen (ab Runde PAUL_ZWEI_AB zwei), Neu mischen kostet.
const PAUL_KARTEN := 3
const PAUL_ZWEI_AB := 10
const PAUL_MISCHEN := [20, 10]          # Grundpreis + je Runde
## Kettenwette – Lohn-Faktor nach Zahl der zusammenhängenden Akten (Index = Anzahl); Stränge ab Runde, Chance je Koffer.
const PAUL_KETTE := [1.0, 1.0, 1.5, 2.0, 3.0]   # ab 5 Gliedern (Mischmeister): +PAUL_KETTE_PLUS je weiteres Glied
const PAUL_KETTE_PLUS := 0.5        # je Glied ab dem fünften
const PAUL_KETTE_MAX := 6.0         # höchste Quote – lange Ketten bleiben ein Risiko, aber keine Gelddruckmaschine
const PAUL_KETTE_PREIS := 0.5       # Verlängern: Mischpreis × (1 + 0,5 je schon gemischtem Mal)
## Aufträge wie „Volle Besatzung“ werden so viele Sekunden nach dem Wellenstart geprüft (die Truppen laufen erst hin).
const PAUL_AUFTRAG_FRIST := 20.0
const PAUL_STRANG_AB := 4
const PAUL_STRANG_CHANCE := 0.3
## Reichtum koppelt an Seltenheit – ab so viel Budget mehr Schwer- bzw. Wahnsinn-Karten (Gewicht +gross).
const PAUL_REICH := [[600, 2, 0.5], [1200, 3, 1.5], [2500, 4, 3.0]]   # [ab Budget, Gewicht Schwer +, Gewicht Wahnsinn +]
## Pauls Laden (Bauleiste [8], nach dem Kauf der Figur): Bauten auf Erdwällen, je einer.
const PAUL_LADEN := {
	"kapsel": {"name": "Kapselautomat", "preis": 120, "bild": "res://assets/neu/gebaeude/paul_kapselautomat.png",
		"text": "Je Bauphase ein Gratis-Zug, danach 40, 80, 160. Kapseln in drei Seltenheiten – keine Nieten."},
	"agentur": {"name": "Agentur", "preis": 100, "bild": "res://assets/neu/gebaeude/paul_agentur.png",
		"text": "Jede Bauphase ein Ortsauftrag im Kreis der Agentur – er zählt für Marken, Provision und Kettenwette."},
	"boerse": {"name": "Börse", "preis": 90, "bild": "res://assets/neu/gebaeude/paul_boerse.png",
		"text": "Kauf Anteile an einer eigenen Fabrik oder einem Turm: Jeder ihrer Kills zahlt Kurs-Gold, der Kurs steigt mit Kills und fällt bei Ausfall."},
	"inkasso": {"name": "Inkassobüro", "preis": 90, "bild": "res://assets/neu/gebaeude/paul_inkasso.png",
		"text": "Gegner im Umkreis sind gepfändet: fallen sie dort, gibt es mehr Prämie; kommen sie durch, plündern sie nichts."},
	"maut": {"name": "Mautstelle", "preis": 110, "bild": "res://assets/neu/gebaeude/paul_maut.png",
		"text": "Jeder Gegner, der vorbeiläuft, zahlt Maut (Eliten das Fünffache)."},
}
## Pauls Bauten werden einzeln ausgebaut (Klick auf den Bau): Preis für Stufe 2 und 3 = Ladenpreis × diese Faktoren.
const PAUL_AUSBAU := [1.5, 3.0]
const PAUL_BAU_NAMEN := {"kapsel": ["Kapselautomat", "Kapselturm", "Gacha-Palast"], "agentur": ["Agentur", "Vermittlung", "Konzernzentrale"],
	"boerse": ["Börse", "Handelssaal", "Weltbörse"], "inkasso": ["Inkassobüro", "Inkasso-Kanzlei", "Gerichtsvollzieher"], "maut": ["Mautstelle", "Schranke", "Zollstation"]}
## Kapselautomat: Preis ab dem zweiten Zug (verdoppelt sich), Gewichte [gewöhnlich, selten, sehr selten] je Bau-Stufe,
## nach so vielen gewöhnlichen in Folge ist die nächste mindestens selten; Gratis-Züge je Bau-Stufe.
const PAUL_KAPSEL_PREIS := 40
const PAUL_KAPSEL_GEWICHTE := [[60, 30, 10], [55, 33, 12], [45, 38, 17]]
const PAUL_KAPSEL_PECH := 3
const PAUL_KAPSEL_GRATIS := [1, 2, 2]
const PAUL_KAPSEL_INHALT := [
	[["waelle", 3], ["stellung", 2], ["kleingeld", 3], ["konfetti", 1]],
	[["turbo", 3], ["goldrausch", 3], ["marke", 2], ["glitzer", 3]],
	[["leben", 2], ["glitzer3", 3], ["marken2", 2]]]
## Glitzer (Shiny): Erdwall glitzert golden – die Truppe in der Stellung bzw. der Turm darauf macht so viel mehr Schaden.
const PAUL_GLITZER := 1.2
## Inkassobüro je Bau-Stufe: Umkreis (Felder), Prämien-Aufschlag.
const PAUL_INKASSO := [[2.0, 0.5], [2.5, 0.75], [3.0, 1.0]]
## Mautstelle je Bau-Stufe: Gold je Gegner; Umkreis; ab Stufe 2 bleibt jeder so-vielte kurz stehen.
const PAUL_MAUT := [1, 2, 3]
const PAUL_MAUT_WEITE := 1.6
const PAUL_MAUT_SCHRANKE := [0, 10, 6]
## Agentur je Bau-Stufe: Ortsaufträge je Bauphase, Weite des Kreises (Felder), Seltenheit (0 Leicht … 3 Wahnsinn).
## Abschaltbar: ohne Agentur und Börse gibt es die beiden nicht im Laden (alte Spielstände laden trotzdem).
const PAUL_AGENTUR_AN := true
const PAUL_AGENTUR := [[1, 3.0, [0, 1]], [1, 3.5, [1, 2]], [2, 4.0, [1, 2]]]
## Börse je Bau-Stufe: Depots, Dividende je Runde (Anteil am Depotwert). Ein Anteil kostet PAUL_BOERSE_ANTEIL,
## jeder Kill der Fabrik bzw. des Turms zahlt PAUL_BOERSE_KILL × Kurs und hebt den Kurs um PAUL_BOERSE_STEIGT
## (höchstens PAUL_BOERSE_KURS_MAX); eine Runde ohne Kill senkt ihn um PAUL_BOERSE_AUSFALL, ein abgerissener oder
## zerstörter Wert verliert die Hälfte. Verkauf jederzeit zum Wert Einsatz × Kurs.
const PAUL_BOERSE_AN := true
const PAUL_BOERSE := [[1, 0.0], [2, 0.03], [3, 0.06]]
const PAUL_BOERSE_ANTEIL := 60
const PAUL_BOERSE_KILL := 1.0
const PAUL_BOERSE_STEIGT := 0.02
const PAUL_BOERSE_KURS_MAX := 2.5
const PAUL_BOERSE_KURS_MIN := 0.3
const PAUL_BOERSE_AUSFALL := 0.2
## Outfit-Kombinationen – zwei Teile zusammen geben einen Zusatz. Partner kann ein Perk, eine Auftragskategorie
## („kat:bau“, wirkt auf jeden Auftrag dieser Art) oder einer von Pauls Bauten sein („bau:boerse“, solange er steht).
const PAUL_KOMBIS := {
	"bling": {"name": "Bling", "teile": ["goldkugeln", "zinseszins"], "text": "Goldene Munition zählt den Depotwert der Börse mit."},
	"bauloewe": {"name": "Baulöwe", "teile": ["schwarzarbeit", "grossbaustelle"], "text": "Jede Bauphase ein Glitzer-Staub."},
	"zocker": {"name": "Zocker", "teile": ["glueckspilz", "mischmeister"], "text": "Kapselautomat: ein Gratis-Zug mehr."},
	"hochstapler": {"name": "Hochstapler", "teile": ["grosskunde", "kettenwette"], "text": "Kettenwette: Faktor +0,5."},
	"abzocker": {"name": "Abzocker", "teile": ["trinkgeld", "steuertrick"], "text": "Mautstelle kassiert doppelt."},
	"vertreter": {"name": "Vertreter", "teile": ["werbedeal", "koffertraeger"], "text": "Neu mischen kostet die Hälfte."},
	"serientaeter": {"name": "Serientäter", "teile": ["provision", "kettenwette"], "text": "Kettenwette: Faktor +0,1 je Auftrag der Provisions-Serie."},
	"finanzhai": {"name": "Finanzhai", "teile": ["dividende", "zinseszins"], "text": "Die Dividende zählt den Depotwert der Börse mit."},
	"abrisskolonne": {"name": "Abrisskolonne", "teile": ["abrissprofi", "grossbaustelle"], "text": "Umbau-Aufträge zahlen doppelt."},
	"vorzugskunde": {"name": "Vorzugskunde", "teile": ["vorkasse", "trinkgeld"], "text": "Der Vorschuss wird nie vom Lohn abgezogen."},
	"franchise": {"name": "Franchise", "teile": ["trinkgeld", "grosskunde"], "text": "Leichte Aufträge zahlen 50 % mehr."},
	"pflichtversichert": {"name": "Pflichtversichert", "teile": ["versicherung", "kettenwette"], "text": "Eine verfehlte Police-Akte lässt die Kette nicht platzen."},
	# Perk × Auftragskategorie: jeder Auftrag dieser Art zahlt +50 % (paul.lohn_mal)
	"lobbyist": {"name": "Lobbyist", "teile": ["grossbaustelle", "kat:bau"], "text": "Bau-Aufträge zahlen 50 % mehr."},
	"kriegskasse": {"name": "Kriegskasse", "teile": ["goldkugeln", "kat:kampf"], "text": "Kampf-Aufträge zahlen 50 % mehr."},
	"abrissfest": {"name": "Abrissfest", "teile": ["abrissprofi", "kat:umbau"], "text": "Umbau-Aufträge zahlen 50 % mehr."},
	"taktiker": {"name": "Taktiker", "teile": ["steuertrick", "kat:taktik"], "text": "Taktik-Aufträge zahlen 50 % mehr."},
	"anleger": {"name": "Anleger", "teile": ["zinseszins", "kat:wirtschaft"], "text": "Wirtschafts-Aufträge zahlen 50 % mehr."},
	# Perk × Bau: wirkt, solange der Bau steht
	"makler": {"name": "Makler", "teile": ["koffertraeger", "bau:agentur"], "text": "Die Agentur legt einen Ortsauftrag mehr."},
	"insider": {"name": "Insider", "teile": ["dividende", "bau:boerse"], "text": "Börsen-Kurse steigen je Kill doppelt so schnell."},
	"kleinanleger": {"name": "Kleinanleger", "teile": ["trinkgeld", "bau:boerse"], "text": "Ein Depot mehr an der Börse."},
}
## Neue Perks: Provision (+Anteil Lohn je Auftrag der Serie und Stufe), Dividende (Anteil Budget je erfülltem Auftrag
## und Stufe), Abrissprofi (Prozentpunkte auf die Abriss-Erstattung je Stufe 0–3), Vorkasse (Vorschuss je Stufe 1–3).
const PAUL_PROVISION := 0.05
const PAUL_DIVIDENDE := [0.02, 0.03, 0.05]
const PAUL_ABRISS_PLUS := [0.0, 0.10, 0.15, 0.20]   # auf die 75 % des Anführers: höchstens 95 %
## Golduhr: Prozentpunkte auf jeden Zinssatz je Stufe 0–3; ab Stufe 3 verzinst sich der Auftragslohn der Runde mit.
const PAUL_ZINS_UHR := [0.0, 0.03, 0.05, 0.08]
## Kleinunternehmer (Bauchtasche): Akten mehr je Runde, nur Leicht und Normal; gleiche leichte stapeln sich.
const PAUL_KLEINUNTERNEHMER_AN := true
const PAUL_KLEIN := [2, 3, 5]
## Bauplan-Rucksack (Bau-Fokus): Gratis-Erdwälle je Stufe, und erfüllte Bau-/Umbau-Aufträge erstatten diesen Anteil
## der Bau-Ausgaben der Bauphase (einmal je Runde).
const PAUL_RUCKSACK_WAELLE := 3
const PAUL_RUCKSACK := [0.25, 0.5, 1.0]
## Außendienst (Goldkoffer): Ortsaufträge zahlen so viel mehr, wenn Pauls Figur beim Wellenstart im Zielkreis steht;
## dazu je Bauphase ein Ortstermin im Koffer.
const PAUL_AUSSENDIENST_AN := true
const PAUL_AUSSENDIENST := [0.5, 0.75, 1.0]
const PAUL_ORT_WEITE := 3.0
## Herz-Pflaster (Police): erfüllte Schwer- und Wahnsinn-Aufträge geben +1 Leben bis zur Obergrenze; schaltet die
## Police-Akten frei (Leben als Einsatz).
const PAUL_POLICE_AN := true

## Richtungen: jede erfüllte Akte zählt für ihre Richtung (Kategorie, Akten mit Haken = Zocker). Ränge bei
## PAUL_RAENGE erfüllten Akten geben Lohn-Bonus für Akten dieser Richtung, mehr Akten davon im Koffer, Rang III
## dazu eine feste Wirkung. Sichtbar erst nach der ersten erfüllten Akte.
const PAUL_RICHTUNGEN_AN := true
const PAUL_RICHTUNGEN := {
	"bau": {"name": "Bauherr", "farbe": "9be37b", "symbol": "wall", "rang3": "Je Bauphase 3 Gratis-Erdwälle."},
	"umbau": {"name": "Abrisskönig", "farbe": "ff9a4a", "symbol": "tor", "rang3": "Abriss erstattet 5 Prozentpunkte mehr."},
	"kampf": {"name": "Söldner", "farbe": "ff6b6b", "symbol": "turm", "rang3": "Erfüllte Kampfaufträge geben eine Marke mehr."},
	"taktik": {"name": "Stratege", "farbe": "7fe0ff", "symbol": "stellung", "rang3": "Erfüllte Taktikaufträge geben +1 Leben."},
	"wirtschaft": {"name": "Finanzier", "farbe": "ffd34d", "symbol": "muenze", "rang3": "Neu mischen kostet die Hälfte."},
	"risiko": {"name": "Zocker", "farbe": "d58cff", "symbol": "herz", "rang3": "Strafen verfehlter Akten halbiert."},
}
const PAUL_RAENGE := [3, 6, 10]                 # erfüllte Akten einer Richtung für Rang I, II, III
const PAUL_RANG_LOHN := [0.1, 0.2, 0.35]        # Lohn-Bonus für Akten der eigenen Richtung
const PAUL_RANG_GEWICHT := 0.5                  # Koffer: Gewicht der Kategorie +0,5 je Rang
const PAUL_RANG3_WAELLE := 3
const PAUL_RANG3_ABRISS := 0.05
## Mischrichtungen: zwei Richtungen ab Rang I zugleich – Name und +PAUL_MISCH_LOHN auf Akten beider Richtungen.
const PAUL_MISCH := [
	["bau", "taktik", "Festungsbauer"], ["bau", "umbau", "Sanierer"], ["kampf", "wirtschaft", "Kriegsgewinnler"],
	["kampf", "risiko", "Hasardeur"], ["wirtschaft", "risiko", "Spekulant"], ["umbau", "kampf", "Sprengmeister"],
	["bau", "wirtschaft", "Generalunternehmer"], ["taktik", "kampf", "Feldherr"],
]
const PAUL_MISCH_LOHN := 0.15
const PAUL_ALLROUNDER := [5, 2, 0.1]
## Gabelung bei Rang II: je Richtung zwei Spezialisierungen, eine wird gewählt (bleibt für den Lauf).
## "lohn" + "filter": Lohn-Bonus auf passende Akten; "ziel" + "filter": Mindest-Ziele passender Akten ×ziel;
## "waelle": Gratis-Erdwälle je Bauphase; "abriss": Abriss-Erstattung +Punkte; "gold_statt_leben": Strafe in Budget je Leben.
## Filter: form, abriss, kills:turm, kills:truppen, leben, weg, budget, ausgaben, pflicht.
const PAUL_GABELUNG_AN := true
const PAUL_GABELUNG := {
	"bau": [{"id": "architekt", "name": "Architekt", "text": "Formations-Aufträge zahlen 50 % mehr.", "lohn": 0.5, "filter": "form"},
		{"id": "massenbau", "name": "Massenbau", "text": "Je Bauphase 2 Gratis-Erdwälle mehr.", "waelle": 2}],
	"umbau": [{"id": "abrissexperte", "name": "Abrissexperte", "text": "Abriss-Ziele sind 20 % kleiner.", "ziel": 0.8, "filter": "abriss"},
		{"id": "recycling", "name": "Recycling", "text": "Abriss erstattet 5 Prozentpunkte mehr.", "abriss": 0.05}],
	"kampf": [{"id": "scharfschuetze", "name": "Scharfschütze", "text": "Turm-Kill-Ziele sind 20 % kleiner.", "ziel": 0.8, "filter": "kills:turm"},
		{"id": "drillmeister", "name": "Drillmeister", "text": "Truppen-Kill-Ziele sind 20 % kleiner.", "ziel": 0.8, "filter": "kills:truppen"}],
	"taktik": [{"id": "festung", "name": "Festung", "text": "Aufträge ohne Lebensverlust zahlen 50 % mehr.", "lohn": 0.5, "filter": "leben"},
		{"id": "wegebauer", "name": "Wegebauer", "text": "Weg- und Besatzungs-Aufträge zahlen 50 % mehr.", "lohn": 0.5, "filter": "weg"}],
	"wirtschaft": [{"id": "ruecklage", "name": "Rücklage", "text": "Budget-Aufträge zahlen 50 % mehr.", "lohn": 0.5, "filter": "budget"},
		{"id": "grosshandel", "name": "Großhandel", "text": "Ausgabe-Ziele sind 20 % kleiner.", "ziel": 0.8, "filter": "ausgaben"}],
	"risiko": [{"id": "gluecksritter", "name": "Glücksritter", "text": "Akten mit Haken zahlen 50 % mehr.", "lohn": 0.5, "filter": "pflicht"},
		{"id": "rueckversicherung", "name": "Rückversicherung", "text": "Verfehlte Akten mit Haken kosten Gold statt Leben (10 % je Leben).", "gold_statt_leben": 0.1}],
}
const PAUL_RANG_AKTEN_AB := 2    # Rang-Aufträge einer Richtung gibt es ab diesem Rang           # 5 Richtungen mit je ≥ 2 erfüllten Akten: +10 % auf alle Akten
## Akten für Gegnertyp, Elite, Boss, Tore und Kartendrittel (Auftraege.LISTE, Einträge mit "d4": true).
const PAUL_D4_AKTEN_AN := true
## Risiko sehr schwerer Akten: eine Wahnsinn-Akte trägt einen Risiko-Stempel. Erfüllt, kommt der Lohn erst nach der
## nächsten Runde – und diese Runde bringt das Risiko: "boss" (ein Gegner als Brocken: Elite, ×Leben, kein Verlust
## der Partie), "elite" (ein Elitetrupp aus PAUL_RISIKO_TRUPP Elite-Gegnern), "staerke" (alle Gegner +X % Leben).
const PAUL_RISIKO_AN := true
const PAUL_RISIKO := ["boss", "elite", "staerke"]
const PAUL_RISIKO_AB_GEGNER := 8         # der Risiko-Gegner bzw. -Trupp kommt als so vielter Gegner der Welle
const PAUL_RISIKO_BOSS_LEBEN := 5.0      # Brocken: Leben × (dazu Elite)
const PAUL_RISIKO_TRUPP := 3             # Elitetrupp: so viele Gegner hintereinander als Elite
const PAUL_RISIKO_STAERKE := 0.25        # +25 % Leben für alle Gegner der Runde
const PAUL_RISIKO_LOHN := 0.25           # dafür +25 % Lohn
const PAUL_VORKASSE := [0.2, 0.35, 0.5]
static var PAUL_ERSTATTUNG_PLUS := 0.0
## Späte Aufträge: ab dieser Runde wachsen Ziele doppelt so schnell und der Lohn je Runde um diesen Anteil.
const PAUL_SPAET := [15, 0.06]
## Stufe 4 (nur mit passendem Anführer). Preise vor dem Faktor des Anführers.
const KOSTEN_STUFE_4: int = 1065         # Fabrik Stufe 4: Elite-Truppe (Sonde 7) – 20.11. (Paul, Nachtrag): × 0,75 = 800 (vorher 600)
const KOSTEN_TURM_STUFE_4: int = 800     # Turm Stufe 4 (Irrtürmer) – 20.11. (Paul, Nachtrag): × 0,75 = 600 (vorher 450)
const ELITE := {"leben": 1.5, "schaden": 1.4, "groesse": 1.3, "farbe": Color(1.0, 0.86, 0.45)}   # Elite-Truppe: größer, golden – 20.11. (Paul, Nachtrag): +50 % Leben, +40 % Schaden (vorher ×2 / ×2)
const TURM_STUFE_4 := {"schaden": 1.2, "reichweite": 0.5, "leben": 2.0}   # ×Schaden, +Reichweite, ×Leben gegen Drohnen – 20.11. (Paul, Nachtrag): +20 %, +0,5 (vorher ×1,5, +1); dazu beide Stufe-3-Fähigkeiten. 06.12.: „leben“ ersetzt durch TURM_LEBEN_STUFE
## Leben eines Turms gegen Myr-Drohnen je Ausbaustufe (× TURM["leben"]); vorher nur Stufe 4 ×2.
## Mit Besatzung zusätzlich × BESATZUNG_LEBEN. Platzhalter.
const TURM_LEBEN_STUFE: Array[float] = [1.0, 1.5, 2.5, 3.5]


static func turm_leben_mal(stufe: int) -> float:
	return TURM_LEBEN_STUFE[clampi(stufe, 1, TURM_LEBEN_STUFE.size()) - 1]


## Turm-Stufe 4 im Normalmodus (Irrtürmer; auch Sandbox und Phantom) = Wahl zwischen zwei
## Verwandlungen je Turmart: A treibt die Funktion auf die Spitze, B macht den Turm zu etwas anderem. Ersetzt dort das
## Wertepaket TURM_STUFE_4 (das gilt weiter im Brakk-Mode und für Stufe-4-Türme ohne Wahl aus alten Ständen/Phantomen).
## Ein Eintrag überschreibt die Werte des Turms (Stufe 2 + gewählte Stufe-3-Fähigkeit) wie turm_wert sie liest;
## "mit": {Stufe-3-Fähigkeit: {Schlüssel: Wert, "<Schlüssel>_mal": Faktor}} gilt zusätzlich, wenn sie gewählt war.
## Gespeichert in Karte.turm_stufe4 (Zelle -> Schlüssel). ALLE ZAHLEN SIND PLATZHALTER (Paul 7.12.).
const STUFE_4_JE_ART: int = 0   # höchstens so viele Stufe-4-Türme je Turmart (0 = unbegrenzt) – 19.12. Paul
const TURM_STUFE_4_WAHL := {
	"geschuetz": {
		"gatling": {"name": "Gatling-Kranz", "schaden": 6.0, "abklingzeit": 0.3, "doppelt_ziele": 2, "mit": {"schwer": {"schaden_mal": 1.6, "abklingzeit": 0.45}},   # doppelt_ziele: mit Doppelschuss, 20.12. Paul (U)
			"text": "Alle 0,3 s auf jeden Gegner in Reichweite zugleich, 6 Schaden je Gegner.",
			"stark": "Rudel, Schwärme", "schwach": "zähe Einzelziele",
			"s3": "Doppelschuss trifft die zwei nächsten doppelt. Schwere Munition: ×1,6 Schaden, alle 0,45 s. Bresche reißt alle im Umkreis nach 1,2 s auf."},
		"krater": {"name": "Kratermacher", "schaden": 140.0, "abklingzeit": 8.0, "reichweite": 14.0, "flaeche": 1.5, "krater_sek": 10.0, "zweite_granate": 0.5, "mit": {"schwer": {"krater_sek": 14.0}},
			"text": "Alle 8 s ein Schuss auf die dichteste Gruppe bis 14 Felder, 140 Schaden in 1,5 Feldern. Der Einschlag wird 10 s zum Krater, wenn der Weg offen bleibt.",
			"stark": "Haufen, lange Wege", "schwach": "langsam, verstreute Gegner",
			"s3": "Doppelschuss: zweite Granate mit halbem Schaden. Schwere Munition: Krater hält 14 s. Bresche reißt alles im Einschlag auf."},
		"salve": {"name": "Salvenführer", "salve_alle": 6.0, "salve_felder": 4.0, "salve_sperre": 4.0, "mit": {"schwer": {"salve_eigen": 2.5}},   # 20.12. Paul (U), Platzhalter
			"text": "Schießt normal weiter. Alle 6 s ruft er eine Salve: Türme und Stellungen bis 4 Felder geben sofort einen Zusatzschuss auf sein Ziel ab.",
			"stark": "langsame, schwere Waffen ringsum", "schwach": "allein gebaut",
			"s3": "Doppelschuss teilt die Salve auf zwei Ziele auf. Schwere Munition: eigener Salvenschuss ×2,5. Bresche: das Salvenziel ist sofort offen."},
	},
	"frost": {
		"kryo": {"name": "Kryo-Kern", "kryo_radius": 1.0, "kryo_sek": 1.0, "kryo_sperre": 3.0,
			"text": "Stirbt ein gebremster Gegner in Reichweite, friert alles bis 1 Feld um ihn 1 s ein – das kettet weiter (je Gegner höchstens alle 3 s).",
			"stark": "dichte Trupps neben Schützen", "schwach": "ohne Abschüsse nur Frost",
			"s3": "Schockfrost und Sprödes Eis bleiben. Frostlähmung: Eingefrorene sind danach gelähmt."},
		"gletscher": {"name": "Gletscher", "eis_alle": 12.0, "eis_sek": 8.0, "eis_max": 2, "schock_alle": 0.0, "sproede": 0.0,
			"mit": {"schockfrost": {"eis_schock": 0.5}, "sproede": {"eis_sproede": 1.0}},   # 20.12. Paul (U)
			"text": "Bremst nicht mehr. Alle 12 s wächst vor der Spitze der Gegner ein Eisblock, der den Weg wie ein Erdwall lenkt (8 s, höchstens 2).",
			"stark": "Umwege erzwingen", "schwach": "kein Bremsen, nicht bei zugebautem Weg",
			"s3": "Schockfrost: ein wachsender Block friert Nachbarn 0,5 s ein. Sprödes Eis und Frostlähmung gelten bis 1 Feld um den Block."},
		"speicher": {"name": "Kältespeicher", "reichweite": 3.0,   # 20.12. Paul (U), Platzhalter
			"text": "Pulst nicht mehr. Türme, Stellungen und Batterien bis 3 Felder schießen mit Frostmunition: jeder Treffer bremst wie sein Puls.",
			"stark": "viele Waffen mit großer Reichweite", "schwach": "allein gebaut",
			"s3": "Schockfrost: alle 6 s friert der nächste Treffer ein. Sprödes Eis und Frostlähmung wirken bei jedem Frosttreffer."},
	},
	"lanze": {
		"orbital": {"name": "Orbitallanze", "orbital_alle": 15.0, "orbital_ansage": 0.6, "orbital_schaden": 300.0, "orbital_deckel": 0.2,
			"text": "Dazu alle 15 s ein Schlag von oben auf den Gegner mit dem meisten Leben (ganze Karte), 300 Schaden – Eliten und Bosse höchstens 20 %.",
			"stark": "zähe Einzelziele", "schwach": "Rudel",
			"s3": "Durchschlag und Doppelstrahl bleiben. Thermoschock: der Schlag nutzt Bremse und Eis, der Deckel bleibt."},
		"laserzaun": {"name": "Laserzaun", "zaun_dps": 200.0, "zaun_breite": 0.35, "zaun_zweiter": 0.6, "zaun_kalt": 1.3,   # zaun_dps 19.12. Paul: 200 statt 40
			"text": "Statt Strahlen ein Dauerstrahl zu einem Erdwall deiner Wahl quer über den Gegnerweg: 200 Schaden je Sekunde im Strahl, blockiert nicht.",
			"stark": "Engstellen, Rudel", "schwach": "braucht einen Erdwall in Reichweite",
			"s3": "Durchschlag: Zaun bis 8 Felder weit. Doppelstrahl: zweiter Zaun in Gegenrichtung, je 60 % Schaden. Thermoschock: +30 % an Gebremsten."},
		"fokus": {"name": "Fokusstrahl", "reichweite": 6.0, "fokus_dps": 30.0, "fokus_lade": 2.5, "fokus_knall": 90.0, "fokus_radius": 1.2,   # 20.12. Paul (U), Platzhalter
			"mit": {"durchschlag": {"reichweite": 8.0}, "doppelstrahl": {"fokus_dps_mal": 0.6, "fokus_knall_mal": 0.6}},
			"text": "Dauerstrahl auf ein Ziel, 30 Schaden je Sekunde. Nach 2,5 s am selben Ziel explodiert es: 90 Schaden in 1,2 Feldern.",
			"stark": "zähe Ziele vorn, Rudel dahinter", "schwach": "viele kleine Ziele",
			"s3": "Durchschlag: durch Erdwälle, 8 Felder. Doppelstrahl: zwei Ziele, je 60 %. Thermoschock: lädt an Gebremsten doppelt so schnell."},
	},
	"funk": {
		"kommando": {"name": "Kommandozentrale", "kommando_mal": 1.3,
			"text": "Türme im Umkreis zählen eine Stufe höher: Stufe 1 bekommt die Werte von Stufe 2, ab Stufe 2 +30 % Schaden bzw. Wirkung.",
			"stark": "viele Türme dicht beisammen", "schwach": "allein nichts",
			"s3": "Verstärker und Peilsender bleiben. Einsatzfunk gilt auch für Besatzungen in Türmen."},
		"stoersender": {"name": "Störsender", "feuer_faktor": 1.0, "peilung": false, "posten_weite": 0.0, "stoer_alle": 9.0, "stoer_sek": 2.0, "stoer_bremse": 0.5,
			"mit": {"verstaerker": {"stoer_sek": 3.0}, "peilsender": {"stoer_sicht": 1.0}},   # 20.12. Paul (U)
			"text": "Bufft nicht mehr. Alle 9 s laufen alle Gegner im Umkreis 2 s rückwärts; Bosse, Eliten, Belagerungsturm und Schwarmgeist nur auf 50 % gebremst.",
			"stark": "Zeit gewinnen, Checkpoints", "schwach": "kein Schaden, kein Buff",
			"s3": "Verstärker: 3 s rückwärts. Peilsender: Rückwärtslaufende sind auch im Rauch sichtbar. Einsatzfunk bleibt."},
		"netz": {"name": "Fabriknetz",   # 20.12. Paul (U)
			"text": "Sitzt eine Truppe einer Fabrik in einer Stellung im Umkreis, bekommen alle Truppen dieser Fabrik in Stellungen den ganzen Funkbonus, egal wie weit weg.",
			"stark": "verteilter Bau, Wachposten", "schwach": "Fabriken ohne Stellung im Umkreis",
			"s3": "Verstärker, Peilsender und Einsatzfunk gelten im ganzen Netz, Bodenkanal auch für Bodentruppen."},
	},
	"heil": {
		"wiederaufbereiter": {"name": "Wiederaufbereiter", "auf_leben": 0.5, "auf_sperre": 10.0,
			"mit": {"instand": {"neustart_sek": 5.0, "neustart_takt": 1.2}},   # 20.12. Paul (U)
			"text": "Fällt eine Truppe im Umkreis, steht sie sofort mit halbem Leben wieder auf (je Truppe alle 10 s). Lahmgelegte Türme im Umkreis laufen sofort wieder.",
			"stark": "zähe Gefechte, Belagerungsturm", "schwach": "hilft nur, wo gekämpft wird",
			"s3": "Weitbereich: größerer Umkreis. Instandsetzung: neu gestartete Türme feuern 5 s lang 20 % schneller. Schutzpuls: Aufgestandene bekommen 30 Schild."},
		"entzug": {"name": "Entzugspuls", "heilung": 0.0, "entzug": 12.0, "entzug_deckel": 0.01, "schild_max": 40.0,
			"mit": {"instand": {"turm_schild_mal": 2.0}, "schutzpuls": {"schild_max": 60.0}},   # 20.12. Paul (U)
			"text": "Heilt nicht mehr. Jeder Puls (2 s) nimmt allen Gegnern im Umkreis 12 Leben und verteilt sie als Schild auf Truppen und Türme (je bis 40, bis Rundenende).",
			"stark": "Rudel im Umkreis", "schwach": "Eliten und Bosse kaum (1 %)",
			"s3": "Weitbereich: größerer Umkreis. Instandsetzung: Türme bekommen doppelten Schild. Schutzpuls: Schild bis 60."},
		"munition": {"name": "Heilmunition", "muni_heilung": 12.0, "muni_jeder": 4, "muni_felder": 1.5, "muni_sperre": 1.0,   # 20.12. Paul (U), Platzhalter
			"text": "Heilt normal weiter. Truppen im Umkreis tragen Heilmunition: jeder 4. Treffer heilt eigene Truppen bis 1,5 Felder um das Ziel um 12 Leben.",
			"stark": "Truppen weit vorn, schnelle Waffen", "schwach": "ohne Truppen im Umkreis",
			"s3": "Weitbereich: mehr Truppen tragen sie. Instandsetzung: heilt auch Türme am Einschlag. Schutzpuls: Überschuss wird Schild."},
	},
	# Truppenturm (scripts/truppenturm.gd)
	"truppen": {
		"kaserne": {"name": "Kaserne",
			"text": "Dritte Stufe im Pfad Sturmtrupp: 5 Läufe, beim Ausfall rücken alle gemeinsam aus.",
			"stark": "Feuerkraft, Checkpoints halten", "schwach": "leer, wenn alle draußen sind",
			"s3": "Der Nebenpfad bleibt"},
		"wandel": {"name": "Koloss", "wandel_felder": 8.0, "wandel_tempo": 0.5,
			"text": "Dritte Stufe im Pfad Koloss: der Turm steigt vom Wall und kämpft an bedrohten Checkpoints.",
			"stark": "entfernte Checkpoints", "schwach": "langsam, auf dem Weg angreifbar",
			"s3": "Der Nebenpfad bleibt"},
		"leitwerk": {"name": "Leitwerk",
			"text": "Dritte Stufe im Pfad Werkstatt: zwei Piloten, sie reparieren und treiben Türme an.",
			"stark": "viele Türme in einer Mauer", "schwach": "kaum eigenes Feuer",
			"s3": "Der Nebenpfad bleibt"},
	},
}
## Stufe-4-Wandelturm – false = nur die Kaserne wählbar (Rückfall, falls der Koloss Ärger macht).
const WANDELTURM_AN := true
## Truppenturm im Normalmodus: drei Pfade wie Batterie und PliPlop – ein Hauptpfad bis Stufe 3 (Turmstufe 2 bis 4), dazu
## ein Nebenpfad bis TRUPPENTURM_NEBEN_MAX, der dritte bleibt zu. Haupt- und Nebenpfad wirken zusammen (truppenturm_wert).
## Je Stufe stehen alle Werte, die ab ihr gelten; „gunner“ zählt zur Grundbesatzung dazu. „s4“ = Verwandlung der dritten
## Stufe (TURM_STUFE_4_WAHL: Anzeige, Anzahl-Grenze). Mit der ersten Hauptstufe schießen die Läufe wie Truppenstufe 2.
const TRUPPENTURM_PFADE := {
	"sturm": {"name": "Sturmtrupp", "farbe": "ff9d6c", "s4": "kaserne", "text": "Mehr Läufe und ein Trupp, der Checkpoints freikämpft.",
		"stark": "Feuerkraft, Checkpoints", "schwach": "leer, solange der Trupp draußen ist",
		"stufen": [
			{"name": "Doppelwache", "gunner": 1, "text": "+1 Technogunner, also ein Lauf mehr."},
			{"name": "Nachschub", "gunner": 2, "nachschub": 2.0, "text": "+2 Technogunner. Gefallene kommen doppelt so schnell nach."},
			{"name": "Kaserne", "gunner": 4, "nachschub": 2.0, "ausfall_felder": 6.0, "text": "5 Technogunner. Als Sturmtrupp rücken sie bis 6 Felder weit aus."}]},
	"koloss": {"name": "Koloss", "farbe": "c9a6ff", "s4": "wandel", "text": "Der Turm bekommt Panzer, Beine und geht am Ende selbst los.",
		"stark": "Engstellen, entfernte Checkpoints", "schwach": "langsam, wenig Läufe",
		"stufen": [
			{"name": "Schwere Rüstung", "leben_mal": 1.6, "turm_leben_mal": 1.6, "text": "Turm und Technogunner halten 60 % mehr aus."},
			{"name": "Stampfwerk", "gunner": 1, "leben_mal": 1.6, "turm_leben_mal": 1.6,
				"stampf_alle": 5.0, "stampf_schaden": 40.0, "stampf_weite": 1.8, "stampf_sek": 1.2, "stampf_tempo": 0.5,
				"text": "+1 Technogunner. Stampft alle 5 s: 40 Schaden und kurz halbes Tempo bis 1,8 Felder."},
			{"name": "Koloss", "gunner": 2, "leben_mal": 1.6, "turm_leben_mal": 1.6,
				"stampf_alle": 4.0, "stampf_schaden": 70.0, "stampf_weite": 2.0, "stampf_sek": 1.5, "stampf_tempo": 0.5,
				"text": "Steigt vom Wall und stapft zu bedrohten Checkpoints bis 8 Felder. 3 Läufe, Stampfen alle 4 s mit 70 Schaden."}]},
	"werkstatt": {"name": "Werkstatt", "farbe": "7de0b0", "s4": "leitwerk", "text": "Piloten halten die Türme am Laufen.",
		"stark": "viele Türme in einer Mauer", "schwach": "kaum eigenes Feuer",
		"stufen": [
			{"name": "Werkstatt-Pilot", "piloten": 1, "weite": 4.0, "strahl": 1.5, "reparatur_sek": 5.0, "heilung": 10.0,
				"text": "Der Pilot geht über die Erdwälle zu Türmen bis 4 Felder. Lahme laufen nach 5 s wieder, sonst heilt er 10 Schaden je Sekunde."},
			{"name": "Reparaturstrahl", "piloten": 1, "weite": 6.0, "strahl": 3.0, "reparatur_sek": 3.0, "heilung": 18.0, "truppen_heilung": 5.0,
				"text": "Bis 6 Felder, repariert in 3 s. Draußen reicht sein Strahl 3 Felder weit, auch über den Weg, und heilt Truppen (5 je Sekunde)."},
			{"name": "Leitwerk", "piloten": 2, "weite": 8.0, "strahl": 3.0, "reparatur_sek": 3.0, "heilung": 18.0, "truppen_heilung": 5.0,
				"leit_takt": 1.25, "ueberholt_sek": 6.0, "ueberholt_takt": 1.3,
				"text": "Zwei Piloten, bis 8 Felder. Ist nichts kaputt, treibt jeder einen Turm an: 25 % schneller. Frisch reparierte feuern 6 s lang 30 % schneller."}]},
}
const TRUPPENTURM_NEBEN_MAX := 2

## 20.12. Paul (U): Haupt- und Nebenpfad wirken übers Kreuz (Platzhalterzahlen). Schlüssel „hauptpfad+nebenpfad“; steht nur eine
## Reihenfolge da, gilt sie für beide (pfad_kreuz). Nur Normalmodus, Sandbox und Phantom-Verteidigung (TurmPfade.kreuz).
const PFAD_KREUZ := {
	"truppen": {
		"koloss+sturm": {"je_gunner": 0.15, "text": "Stampfen +15 % je Technogunner im Turm. Unterwegs feuert jeder von ihnen mit."},
		"sturm+koloss": {"text": "Der Trupp trägt die Rüstung mit: +60 % Leben. Zieht er ab, bebt der Checkpoint noch einmal wie beim Stampfen."},
		"koloss+werkstatt": {"weite": 1.8, "strahl": 3.0, "text": "Der Pilot läuft mit dem Koloss mit und heilt ihn. Stampfen weckt lahme Türme bis 1,8 Felder."},
		"werkstatt+koloss": {"sek": 4.0, "haelt_mal": 1.3, "text": "Reparierte Türme halten 4 s lang 30 % mehr aus."},
		"sturm+werkstatt": {"strahl": 3.0, "heilung": 8.0, "text": "Der Pilot geht mit dem Trupp hinaus und heilt ihn am Checkpoint."},
		"werkstatt+sturm": {"je_gunner": 0.05, "hoechst": 0.25, "text": "Angetriebene Türme feuern je Technogunner im Turm 5 % schneller, höchstens 25 %."}},
	"pliplop": {
		"kampfgestell+karussell": {"reiter": 1, "text": "Jeder Lauf bekommt seinen Reiter: eine Truppe mehr wird übernommen."},
		"breitwalze+kampfgestell": {"sporn_mal": 2.0, "text": "Der Rammsporn trifft doppelt so hart und stößt niemanden mehr von der Walze weg."},
		"breitwalze+karussell": {"schutz": 0.25, "schutz_max": 0.5, "text": "Je übernommener Truppe hält die Walze 25 % mehr ab, höchstens die Hälfte."}},
	"batterie": {
		"feuerfolge+bodenpersonal": {"nachladen": 0.2, "text": "Trifft ein Schuss Markierte, kommt der nächste 20 % früher."},
		"kaliber+bodenpersonal": {"mark": 1.25, "text": "Die schwere Ladung markiert stärker: +25 % Schaden von allen."},
		"kaliber+feuerfolge": {"je": 0.15, "hoechst": 0.45, "weite": 1.0, "text": "Eingeschossen: jeder weitere Schuss auf dieselbe Stelle macht 15 % mehr, höchstens 45 %."}},
}


static func pfad_kreuz(art: String, haupt: String, neben: String) -> Dictionary:
	var t: Dictionary = PFAD_KREUZ.get(art, {})
	return t.get(haupt + "+" + neben, t.get(neben + "+" + haupt, {}))


const KOSTEN_TRUPPENTURM_NEBEN: Array[int] = [100, 180]
## Fähigkeiten und Verwandlungen älterer Stände und Phantome -> Hauptpfad
const TRUPPENTURM_UMDEUTUNG := {"nachschub": "sturm", "panzer": "koloss", "kaserne": "sturm", "wandel": "koloss", "leitwerk": "werkstatt"}


## Preise des Hauptpfads, auch wenn der Anführer selbst keine vierte Turmstufe hat (Übersicht).
static func kosten_truppenturm_stufen() -> Array[int]:
	return _af_preise(KOSTEN_TURM_STUFE + ([KOSTEN_TURM_STUFE_4] as Array[int]), "preis_turm_stufe")


static func kosten_truppenturm_neben() -> Array[int]:
	return _af_preise(KOSTEN_TRUPPENTURM_NEBEN, "preis_turm_stufe")


## Wert `schluessel` aus Haupt- und Nebenpfad zusammen ({Pfad: Stufe}); null = kein Pfad hat ihn. Technogunner zählen
## zusammen, sonst gilt der größere Wert (kein Schlüssel kommt in zwei Pfaden vor).
static func truppenturm_wert(stufen: Dictionary, schluessel: String) -> Variant:
	var wert: Variant = null
	for pfad: String in stufen:
		var liste: Array = TRUPPENTURM_PFADE[pfad]["stufen"]
		var e: Dictionary = liste[clampi(int(stufen[pfad]) - 1, 0, liste.size() - 1)]
		if e.has(schluessel):
			wert = e[schluessel] if wert == null else (int(wert) + int(e[schluessel]) if schluessel == "gunner" else maxf(float(wert), float(e[schluessel])))
	return wert


const STUFE_4_ANIM_SEK: float = 1.5      # Verwandlung beim Kauf
const STUFE_4_ZEITLUPE_SEK: float = 0.6  # … kurze Zeitlupe (echte Sekunden; nicht im Labor/headless)
const STUFE_4_ZEITLUPE_TEMPO: float = 0.35


## Eintrag einer Stufe-4-Verwandlung ({} = keine/unbekannt).
static func stufe4_eintrag(art: String, wahl: String) -> Dictionary:
	return (TURM_STUFE_4_WAHL.get(art, {}) as Dictionary).get(wahl, {})


## MG-Stellung (Sonde 7, Normalmodus) – jede Stellung ist ein MG-Nest. Sonst wie eine normale
## Stellung (die Truppe darf sie verlassen). Werte und Ausbau: MG_NEST, MG_AUSBAU, MG_SONDER (weiter unten).


static func mg_stellung() -> bool:
	return bool(af("mg_stellung"))


static func truppenturm() -> bool:
	return bool(af("truppenturm"))


## MG-Stellung ausbaubar (Sonde 7). Die Werte hängen am Nest, nicht an der Truppe: Wer darin sitzt, ist nur
## Besatzung – billige, nicht ausgebaute Truppen reichen. Stufe 1 eine von drei, Stufe 2 eine von zwei Richtungen, Stufe 3 eine
## Sonderform, die aus den beiden vorher gewählten folgt (Vorbild: BTD6-Crosspaths, Kingdom-Rush-Gimmicks, DRG-Overclocks).
const MG_NEST := {"schaden": 9.0, "abklingzeit": 0.55, "reichweite": 3.0, "farbe": "ffd34d"}   # Grund-Nest (Stufe 0)
const KOSTEN_MG_STUFE: Array[int] = [50, 100, 225]
const KOSTEN_MG_STELLUNG: int = 50   # die MG-Stellung selbst kostet 50 (normale Stellung: KOSTEN_STELLUNG)


static func kosten_stellung() -> int:
	return KOSTEN_MG_STELLUNG if mg_stellung() else KOSTEN_STELLUNG
const MG_AUSBAU := [
	{
		"takt": {"name": "Takt", "takt": 1.5, "text": "Feuert 50 % schneller.", "stark": "viele kleine Gegner", "schwach": "Schildträger, zähe Ziele"},
		"wucht": {"name": "Wucht", "schaden": 1.5, "text": "50 % mehr Schaden je Schuss.", "stark": "zähe Ziele", "schwach": "große Rudel"},
	},
	{
		"streuung": {"name": "Streuung", "splitter": 0.6, "splitter_anteil": 0.4, "text": "Treffer splittern: 40 % Schaden an alle im Umkreis von 0,6 Feldern.", "stark": "Trupps im Gang", "schwach": "einzelne Ziele"},
		"lafette": {"name": "Lafette", "reichweite": 1.5, "text": "+1,5 Felder Reichweite.", "stark": "lange Gänge, frühes Feuer", "schwach": "kein Mehrschaden"},
	},
]
## Stufe 3: je Kombination zwei Sonderformen. Schlüssel = "<Stufe 1>+<Stufe 2>".
const MG_SONDER := {
	"takt+streuung": {
		"sperrfeuer": {"name": "Sperrfeuer", "bremse_tempo": 0.6, "bremse_sek": 1.2, "text": "Jeder Treffer bremst alle im Splitterkreis 1,2 s auf 60 % Tempo.", "stark": "Rudel, Fahnensturm", "schwach": "kein Mehrschaden"},
		"huelsenregen": {"name": "Hülsenregen", "chance": 0.35, "sek": 6.0, "stolpern": 0.6, "hoechst": 8, "text": "Leere Hülsen bleiben 6 s liegen. Wer darüberläuft, rutscht aus und steht 0,6 s.", "stark": "Engstellen vor dem Nest", "schwach": "nur, wo das Nest hintrifft"},
	},
	"takt+lafette": {
		"leuchtspur": {"name": "Leuchtspur", "jeder": 5, "text": "Jeder 5. Schuss markiert sein Ziel: Alle Truppen treffen es härter.", "stark": "zusammen mit Truppen", "schwach": "allein wenig"},
		"kuehlkreislauf": {"name": "Kühlkreislauf", "takt": 1.25, "nachbar": 0.15, "funk": 2.0, "text": "Feuert 25 % schneller, MG-Nester bis 1,5 Felder daneben 15 % schneller (mit Funkturm in Reichweite doppelt).", "stark": "Nester in einer Reihe", "schwach": "einzelnes Nest"},
	},
	"wucht+streuung": {
		"splittergurt": {"name": "Splittergurt", "radius": 1.0, "anteil": 0.6, "text": "Wen das Nest tötet, zerplatzt: 60 % Schaden an alle im Umkreis von 1 Feld.", "stark": "dichte Trupps", "schwach": "zähe Einzelziele"},
		"ladeschuss": {"name": "Ladeschuss", "sek": 6.0, "radius": 1.1, "mal": 4.0, "text": "Alle 6 s ein Plasma-Mörser über die Mauer auf die dichteste Gruppe in Reichweite (vierfacher Schaden).", "stark": "Haufen hinter Wällen", "schwach": "langsam, verstreute Gegner"},
	},
	"wucht+lafette": {
		"railgun": {"name": "Railgun-Lauf", "breite": 0.3, "abpraller": 1, "text": "Schüsse durchschlagen alle in einer Linie und prallen einmal an einem Erdwall ab.", "stark": "lange gerade Gänge", "schwach": "verwinkelte Wege"},
		"ausguck": {"name": "Ausguck", "gross": 1.5, "text": "Sieht durch Rauch und trifft große Gegner (Belagerungsturm, Schwarmgeist …) 50 % härter.", "stark": "Rauchwerfer, große Ziele", "schwach": "Rudel"},
	},
}


# --- 7.12. (Paul 7.12., Block S1): MG-Stellung mit Feuerstoß und Abkühlen ------------------------------------------------
## Nur Normalmodus, Sandbox und Phantom-Verteidigung (MgStellung.stoss_an()); Brakk-Mode und Phantom-Angriff schießen
## weiter mit MG_NEST / MG_AUSBAU / MG_SONDER wie bisher (die bleiben dafür unverändert). Je Nest: bereit → Stoß →
## Abkühlen → bereit. ALLE ZAHLEN PLATZHALTER (Paul 7.12.).
## Namhafte Truppen (nur Sonde 7 im Normalmodus, scripts/namhaft.gd) – alles Platzhalter.
const NAMHAFT_MARKEN: int = 6               # so viele Marken (erlebte Verluste), dann wird die Truppe namhaft
const NAMHAFT_MAX_GLEICHZEITIG: int = 3     # höchstens so viele namhafte leben gleichzeitig
const NAMHAFT := {
	"marken_felder": 3.0,   # fällt eine eigene Truppe, bekommt jede Fabriktruppe bis so weit (Felder) eine Marke
	"schaden": 1.3,         # Frontbuff (außerhalb von Nest und Turm): Schaden ×
	"leben": 1.3,           # … und Maximalleben ×
	"takt_felder": 2.0,     # andere eigene Truppen außerhalb von Nestern bis so weit …
	"takt": 1.1,            # … feuern so viel schneller (kein Stapeln)
}
## Elite-Fähigkeit je Truppenart (Fabrik-Stufe 4, nur außerhalb eines Nests) – Platzhalter (Paul 7.12.).
## (Im Auftrag „ELITE_FAEHIGKEIT“ – der Name gehört schon den Gegner-Eliten oben.)
const ELITE_FAEHIGKEIT_TRUPPE := {
	"technogunner": {"name": "Bollwerk", "text": "Dauerfeuer; Truppen direkt hinter ihm nehmen 40 % weniger Schaden",
		"abkling": 0.5, "schutz": 0.4, "felder": 1.0},
	"scharfschuetze": {"name": "Phantomschütze", "text": "Schüsse durchschlagen die ganze Linie; nach einem Kill 2 s getarnt",
		"tarn_sek": 2.0},
	"plasmawerfer": {"name": "Inferno", "text": "alle 5 s ein Mörser über Wälle auf die dichteste Gruppe, 3 s Brandteppich",
		"sek": 5.0, "radius": 1.0, "mal": 2.0, "brand_sek": 3.0, "brand_mal": 0.6},
}


const MG_STOSS := {
	"stoss_sek": 6.0,       # so lange feuert ein Stoß …
	"kuehl_sek": 8.0,       # … dann so lange Abkühlen
	"takt": 0.24,           # Pause zwischen zwei Schüssen im Stoß (≈ 37 DPS, im Mittel etwa wie vorher 9 / 0,55)
	"schaden": 9.0,         # je Schuss
	"ohne_ziel_sek": 1.0,   # so lange kein Ziel: der Stoß endet vorzeitig …
	"kuehl_min": 1.0,       # … und kühlt anteilig ab, mindestens so lange
}
## Stufe 1 im Stoß-Modus: Schlüssel bleiben "takt"/"wucht" (Spielstände, Phantome, Bauprotokoll), Wirkung und Name neu.
const MG_AUSBAU_STOSS := {
	"takt": {"name": "Langer Gurt", "stoss": 1.5, "text": "Feuerstoß 50 % länger.", "stark": "dichte Wellen", "schwach": "lange Pause danach"},
	"wucht": {"name": "Schnellwechsel", "kuehl": 0.6, "text": "Abkühlen 40 % kürzer.", "stark": "viele kurze Gefechte", "schwach": "kurzer Stoß"},
	"doppel": {"name": "Zweiter Platz", "text": "Zwei Truppen im Nest. Jeder Schuss trägt Eigenart und Karte beider; sitzen beide, kühlt es 25 % schneller ab.", "stark": "gemischte Truppen, Dauerdruck", "schwach": "bringt allein besetzt nichts"},
}
## 20.12. Paul (U): Zweiter Platz – eine Mündung, ein Schuss. Alle Zahlen Platzhalter.
const MG_DOPPEL := {
	"kuehl": 0.75,        # Abkühlzeit, solange beide Plätze besetzt sind …
	"kuehl_min": 2.5,     # … ein volles Abkühlen dauert nie kürzer (Sekunden)
	"alt_takt": 1.2,      # Phantom-Angriff (ohne Feuerstoß, Besatzung verborgen): feuert dafür so viel schneller
}
## Sonderformen nach „Zweiter Platz“: zwei vorhandene je Stufe-2-Wahl, dazu das Gespann.
const MG_SONDER_DOPPEL := {"doppel+streuung": ["sperrfeuer", "splittergurt"], "doppel+lafette": ["leuchtspur", "gespann"]}
const MG_GESPANN := {"name": "Gespann", "eigenart": 1.5, "takt": 1.2, "text": "Die Eigenarten beider Truppen wirken eineinhalbmal so stark.",
	"stark": "zwei gleiche Truppen", "schwach": "Karten werden nicht stärker"}
## Sonderformen im Stoß-Modus: nur diese Einträge weichen ab (Rest wie MG_SONDER).
const MG_SONDER_STOSS := {
	"kuehlkreislauf": {"name": "Kühlkreislauf", "nachbar": 0.3, "funk": 2.0, "felder": 1.5,
		"text": "Dieses Nest und Nester bis 1,5 Felder daneben kühlen 30 % schneller ab (mit Funkturm in Reichweite doppelt).",
		"stark": "Nester in einer Reihe", "schwach": "kein Mehrschaden im Stoß"},
	"ladeschuss": {"text": "Alle 6 s ein Plasma-Mörser über die Mauer auf die dichteste Gruppe in Reichweite (vierfacher Schaden), auch beim Abkühlen.",
		"stark": "Haufen hinter Wällen, Abkühlpausen", "schwach": "verstreute Gegner"},
	"huelsenregen": {"stark": "Engstellen vor dem Nest, langer Stoß"},
	"leuchtspur": {"stark": "zusammen mit Truppen, Stoß markiert oft"},
}
## Besatzung bringt ihre Truppenart mit (Prinzip wie Patch P2 bei Türmen, das Nest bleibt eine Stellung).
const MG_BESATZUNG := {
	"techno_stoss": 2.0,       # Technogunner: Stoß so viele Sekunden länger
	"scharf_reichweite": 1.0,  # Scharfschütze: + Reichweite; im Stoß zuerst das Ziel mit dem höchsten Maximalleben
	"plasma_radius": 1.2,      # Plasmawerfer: Entladung am Ende jedes Stoßes um das letzte Ziel (Felder) …
	"plasma_mal": 3.0,         # … mit so viel × Nest-Schuss
}
## Text je Truppenart fürs Nest-Menü und die Übersicht.
const MG_BESATZUNG_TEXT := {
	"technogunner": "Stoß 2 s länger",
	"scharfschuetze": "+1 Reichweite, zielt im Stoß auf das zäheste Ziel",
	"plasmawerfer": "Stoßende: Plasma-Entladung um das letzte Ziel",
}
## Stufe-2-Karte der Besatzung am Nest (sinngemäß Spalte „Geschützturm“ in BESATZUNG_KARTE_TURM).
const MG_BESATZUNG_KARTE := {
	"panzerknacker": ["gilt", "Treffer senken den Panzer um 1, höchstens 3"],
	"sperrfeuer": ["gilt", "am selben Ziel je Treffer +10 %, bis +50 %"],
	"lafette": ["gilt", "+1 Reichweite, Treffer halten 0,3 s an"],
	"feuerleitung": ["Stellung", "wirkt wie bisher als Stellung"],
	"rhythmus": ["gilt", "jeder 4. Schuss doppelt"],
	"kaliber": ["gilt", "+40 % Schaden, Treffer werfen 0,5 Felder zurück"],
	"spaeher": ["gilt", "+1 Reichweite, jeder 5. Schuss betäubt"],
	"spaeher_turm": ["Stellung", "wirkt wie bisher als Stellung"],
	"ueberladung": ["gilt", "Schaden ×2,5, Pause ×2"],
	"ionisierung": ["gilt", "Getroffene nehmen 2 s 20 % mehr von allen anderen"],
	"plasmaleitung": ["Stellung", "wirkt wie bisher als Stellung"],
}


## Stufe-1- bzw. Stufe-2-Wahl eines MG-Nests (mit `stoss` die Stufe 1 im Stoß-Modus).
static func mg_ausbau(stufe: int, stoss: bool = false) -> Dictionary:
	if stufe == 0 and stoss:
		return MG_AUSBAU_STOSS
	return MG_AUSBAU[stufe]


## Werte eines MG-Nests auf Stufe `stufe` (0–3) mit den Wahlen `wahl` (Stufe 1, 2, 3).
## `stoss` = Stoß-Modus (MG_STOSS) – dann zusätzlich "stoss_sek", "kuehl_sek"; ohne bleibt alles wie bisher.
static func mg_werte(stufe: int, wahl: Array, stoss: bool = false) -> Dictionary:
	var d := {"schaden": float(MG_NEST["schaden"]), "abklingzeit": float(MG_NEST["abklingzeit"]), "reichweite": float(MG_NEST["reichweite"]),
		"splitter": 0.0, "splitter_anteil": 0.0, "sonder": "", "s": {}}
	if stoss:
		d["schaden"] = float(MG_STOSS["schaden"])
		d["abklingzeit"] = float(MG_STOSS["takt"])
		d["stoss_sek"] = float(MG_STOSS["stoss_sek"])
		d["kuehl_sek"] = float(MG_STOSS["kuehl_sek"])
		if stufe >= 1 and wahl.size() >= 1:
			var a1: Dictionary = MG_AUSBAU_STOSS.get(str(wahl[0]), {})
			d["stoss_sek"] = float(d["stoss_sek"]) * float(a1.get("stoss", 1.0))
			d["kuehl_sek"] = float(d["kuehl_sek"]) * float(a1.get("kuehl", 1.0))
		if stufe >= 2 and wahl.size() >= 2:
			var b1: Dictionary = MG_AUSBAU[1].get(str(wahl[1]), {})
			d["reichweite"] = float(d["reichweite"]) + float(b1.get("reichweite", 0.0))
			d["splitter"] = float(b1.get("splitter", 0.0))
			d["splitter_anteil"] = float(b1.get("splitter_anteil", 0.0))
		if stufe >= 3 and wahl.size() >= 3:
			d["sonder"] = str(wahl[2])
			d["s"] = mg_sonder_wahl(wahl, true).get(str(wahl[2]), {})
		return d
	if stufe >= 1 and wahl.size() >= 1:
		var a: Dictionary = MG_AUSBAU[0].get(str(wahl[0]), {"takt": MG_DOPPEL["alt_takt"]} if str(wahl[0]) == "doppel" else {})
		d["abklingzeit"] = float(d["abklingzeit"]) / float(a.get("takt", 1.0))
		d["schaden"] = float(d["schaden"]) * float(a.get("schaden", 1.0))
	if stufe >= 2 and wahl.size() >= 2:
		var b: Dictionary = MG_AUSBAU[1].get(str(wahl[1]), {})
		d["reichweite"] = float(d["reichweite"]) + float(b.get("reichweite", 0.0))
		d["splitter"] = float(b.get("splitter", 0.0))
		d["splitter_anteil"] = float(b.get("splitter_anteil", 0.0))
	if stufe >= 3 and wahl.size() >= 3:
		var s: Dictionary = mg_sonder_wahl(wahl).get(str(wahl[2]), {})
		d["sonder"] = str(wahl[2])
		d["s"] = s
		d["abklingzeit"] = float(d["abklingzeit"]) / float(s.get("takt", 1.0))
	return d


## Die zwei Sonderformen, die nach den Wahlen auf Stufe 1 und 2 offenstehen.
## mit `stoss` überschreibt MG_SONDER_STOSS einzelne Felder (Kühlkreislauf, Texte).
static func mg_sonder_wahl(wahl: Array, stoss: bool = false) -> Dictionary:
	if wahl.size() < 2:
		return {}
	var weg := "%s+%s" % [str(wahl[0]), str(wahl[1])]
	var d: Dictionary = MG_SONDER.get(weg, {})
	for k: String in MG_SONDER_DOPPEL.get(weg, []):
		d = d.merged({k: MG_GESPANN})
		for alle: Dictionary in MG_SONDER.values():
			if alle.has(k):
				d[k] = alle[k]
	if not stoss:
		return d
	var neu := {}
	for k: String in d:
		neu[k] = (d[k] as Dictionary).merged(MG_SONDER_STOSS.get(k, {}), true)
	return neu


## Sonde 7 – die Spezialisierung entfällt, die erste Ausbaustufe führt gleich auf Stufe 2 (etwas teurer).
const SONDE7_DIREKT_FAKTOR := 1.25
const SONDE7_PLUS_TRUPPE_PREIS := 50   # Ausbau „+1 Truppe“ einer Sonde-7-Fabrik (Limit 1 → 2)

static func fabrik_direkt_stufe_2() -> bool:
	return truppen_fest() > 0


static func preis_direkt_stufe_2() -> int:
	return roundi(kosten_stufen()[1] * SONDE7_DIREKT_FAKTOR / 5.0) * 5


## PliPlop 3cK als Turm im Normalmodus (Irrtürmer): ohne Formvorschrift auf einem einzelnen Erdwall ohne
## Nachbarn. Stufe 2 = Pfad wählen, Stufe 3 und 4 verstärken den Pfad.
## rollender Kleinturm – steigend teuer (Preis aus pliplop_preis(); beim
## Abriss zählt, was dieser gekostet hat). Neue Pfade Kampfgestell (Angriff), Karussell (Truppe kopieren), Breitwalze
## (Halten); alte Schlüssel aus Spielständen und Phantomen deutet PLIPLOP_UMDEUTUNG um. Alle Werte Platzhalter.
## kein Deckel mehr – der erste kostet KOSTEN_PLIPLOP, jeder weitere doppelt so viel wie der vorige
## (100 / 200 / 400 / 800 …). Vorher höchstens drei zu 100 / 500 / 1200.
const KOSTEN_PLIPLOP: int = 100
const PLIPLOP_MAX := 0                   # 0 = unbegrenzt
const KOSTEN_PLIPLOP_STUFE: Array[int] = [80, 160, 320]
## Vorgabe Paul: „übergreifende Upgrades“ – neben dem Hauptpfad (bis Stufe 3) ein zweiter Pfad bis Stufe 2 – der dritte
## bleibt zu. Der Nebenpfad bringt nur seine Fähigkeit mit (PLIPLOP_TURM.*.neben), keine Grundwerte (Schaden, Takt,
## Reichweite und Kanone kommen vom Hauptpfad). Preise Platzhalter.
const KOSTEN_PLIPLOP_NEBEN: Array[int] = [120, 240]
const PLIPLOP_NEBEN_MAX := 2
const PLIPLOP_ROLL_TEMPO := 2.0          # Felder je Sekunde beim Umsetzen ([E] der Figur), etwa wie eine Truppe
const PLIPLOP_ROLL_WEG_STRAFE := 8       # ein Feld auf dem Gegnerweg zählt beim Rollen so viel wie 8 andere
const PLIPLOP_UMDEUTUNG := {"flak": "kampfgestell", "schockwelle": "breitwalze", "nagler": "kampfgestell"}
## Je Pfad die Werte auf Stufe 2, 3, 4 (überschreiben TURMARTEN.pliplop). Jede Stufe bringt ihren Aufsatz mit
## (Bild aus Code, pliplop_bild.gd) und behält die der Stufen davor.
const PLIPLOP_TURM := {
	"kampfgestell": {"name": "Kampfgestell", "farbe": "7fe0ff", "text": "Angriff: Doppellauf, dann Rammsporn und Raketenkapsel.", "stark": "Einzelziele, Trupps am Rand", "schwach": "Massen auf Abstand",
		"neben": [
			{"schuesse": 2, "text": "Doppellauf: jeder Schuss geht doppelt – der zweite auf ein anderes Ziel."},
			{"schuesse": 2, "sporn_takt": 3.0, "sporn_schaden": 30.0, "sporn_stoss": 0.6, "text": "+ Rammsporn: alle 3 s 30 Schaden und Stoß an Nahkämpfern direkt daneben."}],
		"stufen": [
			{"schaden": 10.0, "abklingzeit": 0.5, "reichweite": 3.0, "schuesse": 2, "text": "Doppellauf: zwei Schüsse zu je 10 Schaden alle 0,5 s, Reichweite 3."},
			{"schaden": 11.0, "abklingzeit": 0.5, "reichweite": 3.0, "schuesse": 2, "sporn_takt": 3.0, "sporn_schaden": 30.0, "sporn_stoss": 0.6,
				"text": "+ Rammsporn: Nahkämpfer direkt neben ihm bekommen alle 3 s einen Stoß (30 Schaden, 0,6 Felder zurück)."},
			{"schaden": 12.0, "abklingzeit": 0.45, "reichweite": 3.0, "schuesse": 2, "sporn_takt": 3.0, "sporn_schaden": 30.0, "sporn_stoss": 0.6,
				"raketen_takt": 6.0, "raketen": 4, "raketen_schaden": 20.0, "raketen_flaeche": 0.5,
				"text": "+ Raketenkapsel: alle 6 s vier kleine Raketen auf verschiedene Ziele (je 20 Schaden, kleine Fläche)."}]},
	"karussell": {"name": "Karussell", "farbe": "c9a7ff", "text": "Übernahme: Der Holo-Reiter übernimmt die Eigenart der nächsten Truppe in einer Stellung (bis 3 Felder).", "stark": "neben besetzten Stellungen", "schwach": "ohne Stellung in der Nähe (nur Grundwerte)",
		"neben": [
			{"reiter": 1, "kopie_weite": 3.0, "text": "Holo-Reiter: dein Schuss übernimmt die Eigenart der nächsten Truppe in einer Stellung (bis 3 Felder)."},
			{"reiter": 1, "kopie_weite": 3.0, "karte": true, "text": "+ Projektor-Ring: auch die Stufe-2-Karte der gebundenen Truppe gilt für deinen Schuss."}],
		"stufen": [   # 19.12. Paul (S): Schaden 14 statt 8, Takt 0,6 statt 0,8 s, Übernahme statt 70-%-Kopie
			{"schaden": 14.0, "abklingzeit": 0.6, "reichweite": 3.0, "reiter": 1, "kopie_weite": 3.0,
				"text": "Sattel + Holo-Reiter: übernimmt die Eigenart der nächsten Truppe in einer Stellung bis 3 Felder. Technogunner: 20 % schneller · Scharfschütze: +1 Reichweite · Plasmawerfer: Treffer streifen alle daneben mit 50 %."},
			{"schaden": 14.0, "abklingzeit": 0.6, "reichweite": 3.0, "reiter": 1, "kopie_weite": 3.0, "karte": true,
				"text": "+ Projektor-Ring: auch die Stufe-2-Karte der gebundenen Truppe gilt, so wie am Geschützturm."},
			{"schaden": 14.0, "abklingzeit": 0.6, "reichweite": 3.0, "reiter": 2, "kopie_weite": 3.0, "karte": true,
				"text": "Doppelsattel: zwei Reiter, zwei Truppen – beide Eigenarten und beide Karten. Gleiche Eigenart oder Karte zählt einmal."}]},
	"breitwalze": {"name": "Breitwalze", "farbe": "ffd34d", "text": "Halten: Nahkämpfer bleiben an ihm hängen wie an einer Truppe.", "stark": "Nahkämpfer, Engstellen", "schwach": "Springer, Fernkämpfer",
		"neben": [
			{"halten": true, "leben": 300.0, "text": "Breite Achse: Nahkämpfer bleiben an ihm hängen (300 Leben, fällt er: K.o. bis Rundenende)."},
			{"halten": true, "leben": 400.0, "zahn_dps": 15.0, "text": "+ Zahnräder: 15 Schaden je Sekunde an Gegnern direkt daneben (400 Leben)."}],
		"stufen": [
			{"schaden": 8.0, "abklingzeit": 0.8, "reichweite": 2.0, "halten": true, "leben": 300.0,
				"text": "Breite Achse: Nahkämpfer bleiben an ihm hängen (300 Leben; fällt er, ist er bis Rundenende K.o.)."},
			{"schaden": 8.0, "abklingzeit": 0.8, "reichweite": 2.0, "halten": true, "leben": 400.0, "zahn_dps": 15.0,
				"text": "+ Profil-Zahnräder: 15 Schaden je Sekunde an Gegnern direkt neben ihm (400 Leben)."},
			{"schaden": 60.0, "abklingzeit": 2.5, "reichweite": 2.5, "halten": true, "leben": 500.0, "zahn_dps": 15.0, "flaeche": 0.6,
				"text": "+ schwere Kanone oben: alle 2,5 s ein Schuss mit 60 Schaden auf 0,6 Felder (500 Leben)."}]},
}


## Pfadname des PliPlop-Turms – alte Schlüssel (Flak, Schockwelle, Nagler) auf die neuen umgedeutet.
static func pp_pfad(name: String) -> String:
	return str(PLIPLOP_UMDEUTUNG.get(name, name))


const KARUSSELL_WARTEN_SEK: float = 8.0   # 19.12. Paul (S): so lange wartet ein Reiter auf den Nachrücker, dann sucht er eine andere Stellung


## Preis des nächsten PliPlop, wenn schon `zahl` stehen (-1 = keiner mehr erlaubt).
## verdoppelt sich je PliPlop auf dem Feld, ohne Obergrenze.
static func pliplop_preis(zahl: int) -> int:
	if PLIPLOP_MAX > 0 and zahl >= PLIPLOP_MAX:
		return -1
	return KOSTEN_PLIPLOP << clampi(zahl, 0, 20)


## Darf der laufende Anführer diese Turmart bauen? (Sonde 7: nur Funk- und Heilturm)
static func turmart_erlaubt(art: String) -> bool:
	var nur: Array = af("turmarten")
	return nur.is_empty() or nur.has(art)


static func pliplop() -> bool:
	return bool(af("pliplop"))


static func kosten_pliplop_stufen() -> Array[int]:
	return _af_preise(KOSTEN_PLIPLOP_STUFE, "preis_turm_stufe")


static func kosten_pliplop_neben() -> Array[int]:
	return _af_preise(KOSTEN_PLIPLOP_NEBEN, "preis_turm_stufe")


## Texte zu Stufe 4 aus den Werten (Fabrikmenü, Meldungen, Anführer-Perks).
static func turm4_text() -> String:
	return Sprache.t("+%d %% Schaden, +%s Reichweite, beide Stufe-3-Fähigkeiten") % [roundi((float(TURM_STUFE_4["schaden"]) - 1.0) * 100.0), Sprache.komma(str(TURM_STUFE_4["reichweite"]))]


static func elite_text() -> String:
	return Sprache.t("+%d %% Leben, +%d %% Schaden") % [roundi((float(ELITE["leben"]) - 1.0) * 100.0), roundi((float(ELITE["schaden"]) - 1.0) * 100.0)]


## Anführer festlegen; unbekannt oder leer (alte Dateien) = Brakk.
static func setze_anfuehrer(id: String) -> void:
	anfuehrer = id if ANFUEHRER_WERTE.has(id) else "brakk"


## Wert des laufenden Anführers (sonst Standard).
## im Brakk-Mode gelten für alle Helden Brakks Bauregeln (Truppen, Türme, Wälle, Fabriken, Kosten) –
## dort zählt das Helden-Kit, nicht der Bau. main setzt das beim Start des Brakk-Modes (und nimmt es sonst zurück).
static var bau_wie_brakk := false


static func af(schluessel: String) -> Variant:
	var eigen: Dictionary = {} if bau_wie_brakk else ANFUEHRER_WERTE.get(anfuehrer, {})
	if eigen.has(schluessel):
		return eigen[schluessel]
	# diese beiden Standardwerte darf ein Economy-Modell ändern, darum nicht im konstanten Wörterbuch
	if schluessel == "zins_stufen":
		return ZINS_STUFEN
	if schluessel == "startpaket_waelle":
		return STARTPAKET_WAELLE
	if schluessel == "nachschub_stellungen":
		return NACHSCHUB_STELLUNGEN
	if schluessel == "nachschub_waelle":
		return NACHSCHUB_WAELLE
	return ANFUEHRER_STANDARD[schluessel]


## Gratis-Stellungen je Bauphase (Nachschub) – Sonde 7 bekommt keine.
static func nachschub_stellungen() -> int:
	return int(af("nachschub_stellungen"))


static func _af_preis(preis: int, schluessel: String) -> int:
	var f := float(af(schluessel))
	return preis if f == 1.0 else roundi(preis * f)


static func _af_preise(preise: Array[int], schluessel: String) -> Array[int]:
	var f := float(af(schluessel))
	if f == 1.0:
		return preise
	var aus: Array[int] = []
	for p: int in preise:
		aus.append(roundi(p * f / 5.0) * 5)
	return aus


static func kosten_wall() -> int:
	return _af_preis(KOSTEN_WALL, "preis_wall")


static func kosten_fabrik() -> int:
	return _af_preis(KOSTEN_FABRIK, "preis_fabrik")


static func kosten_stufen() -> Array[int]:
	if fabrik_max_stufe() < 4:
		return _af_preise(KOSTEN_STUFE, "preis_fabrik_stufe")
	var mit_4: Array[int] = KOSTEN_STUFE.duplicate()   # Stufe 4 (Elite)
	mit_4.append(KOSTEN_STUFE_4)
	return _af_preise(mit_4, "preis_fabrik_stufe")


static func kosten_turm_stufen() -> Array[int]:
	if turm_max_stufe() < 4:
		return _af_preise(KOSTEN_TURM_STUFE, "preis_turm_stufe")
	var mit_4: Array[int] = KOSTEN_TURM_STUFE.duplicate()   # Stufe 4 (Wertepaket)
	mit_4.append(KOSTEN_TURM_STUFE_4)
	return _af_preise(mit_4, "preis_turm_stufe")


static func turm_max_stufe() -> int:
	return clampi(int(af("turm_max_stufe")), 1, 4)


static func fabrik_max_stufe() -> int:
	return clampi(int(af("fabrik_max_stufe")), 1, 4)


static func truppen_fest() -> int:
	return int(af("truppen_fest"))


static func auftraege_an() -> bool:
	return bool(af("auftraege"))


static func max_fabriken() -> int:
	return int(af("max_fabriken"))


static func truppen_je_fabrik() -> int:
	return int(af("truppen_je_fabrik"))


static func stuetze_legt_still() -> bool:
	return bool(af("stuetze_legt_still"))


static func zins_stufen() -> int:
	return int(af("zins_stufen"))


static func praemie(betrag: int) -> int:
	var f := float(af("praemie_faktor")) * PRAEMIE_FAKTOR
	return betrag if f == 1.0 else roundi(betrag * f)


static func erstattung() -> float:
	if af("auftraege") == true:   # Paul: Perk Abrissprofi
		return minf(1.0, float(af("erstattung")) + PAUL_ERSTATTUNG_PLUS)
	return float(af("erstattung"))


static func start_leben() -> int:
	return maxi(1, START_LEBEN + int(af("start_leben")))


## `brakk_mode` – im Brakk-Mode behält der Irrtürmer sein altes Startpaket (startpaket_waelle_brakk).
static func startpaket_waelle(brakk_mode: bool = false) -> int:
	if brakk_mode and not bau_wie_brakk and (ANFUEHRER_WERTE.get(anfuehrer, {}) as Dictionary).has("startpaket_waelle_brakk"):
		return int(ANFUEHRER_WERTE[anfuehrer]["startpaket_waelle_brakk"])
	return int(af("startpaket_waelle"))


## Gratis-Erdwälle je Bauphase (main._nachschub) – Standard aus dem Economy-Modell, Irrtürmer 7.
static func nachschub_waelle() -> int:
	return int(af("nachschub_waelle"))


static func af_gesperrt(bau: String) -> bool:
	return (af("gesperrt") as Array).has(bau)


static func figur() -> String:
	return str(af("figur"))


# --- Anführer Ego (20.11.) ----------------------------------------------------------------------
## Anführer im Brakk-Mode (Ego-Sicht). Gleicher Wert `anfuehrer` wie im Normalmodus, beim Start des
## Brakk-Mode gesetzt. Hier stehen nur die Ego-Daten; Name, Initiale, Farbe und Freischalt-Erfolg kommen aus anfuehrer.gd.
## Die Anführer werden nur ausgetauscht: keine Perks aus dem Normalmodus. Ringe sind für alle das Build-System.
##   tasten: Taste -> Aktion. Tasten: links, rechts (Maus), Q, E, R, V, X, C, shift, leertaste. Die Steuerung liest
##           ego_modus.gd einmal; je Anführer zählt nur diese Belegung (Brakk: genau wie bisher).
##   leben, tempo: Faktor auf Brakks Leben (Werte.KOMMANDANT) bzw. Lauftempo in der Ego-Sicht.
##   ab: 20.11. (Nachtrag) ab welcher Heldenstufe eine Aktion geht (nicht genannt = von Anfang an; Brakk: BrakkFortschritt.AB).
##       Grundangriff ab Stufe 1, [R] zuletzt. Brakks Bewegungen, die ein Anführer nicht in der Belegung hat, fehlen ihm.
##   kit: drei Zeilen für Auswahlbild und Übersicht.
## Alle Zahlen sind Startwerte (Paul spielt es).
const ANFUEHRER_EGO := {
	"brakk": {"leben": 1.0, "tempo": 1.0, "ab": {},
		"tasten": {"links": "pistolen", "rechts": "lanze", "Q": "anker", "E": "treppe", "R": "ulti", "V": "zeitlupe", "X": "saeule",
			"C": "feld", "shift": "tumble", "leertaste": "sprung"},
		"kit": ["Zwei Pistolen, Ladestrahl, Lichtsäule", "Lichttreppe, Anker, Rolle, Doppelsprung", "Ring-Signatur: Zeitlupe je Ring"]},
	"irrtuermer": {"leben": 0.9, "tempo": 1.0,
		"ab": {"tumble": 2, "hierher": 2, "hack": 3, "ueberladen": 4, "holotor": 6, "cockpit": 7},   # Cockpit statt Aufsatz; 9.12. (Paul): Holotor statt Ringtausch
		"tasten": {"links": "prellbolzen", "rechts": "hack", "Q": "ueberladen", "E": "treppe", "R": "cockpit", "V": "holotor", "X": "hierher",
			"C": "feld", "shift": "tumble", "leertaste": "sprung"},
		"kit": ["Prellbolzen und Hack auf Türme", "Begleitturm PliPlop rollt mit", "Ring-Signatur: zwei Ringsätze (je 4) + Verbund"]},
	"sonde7": {"leben": 0.8, "tempo": 1.05,
		"ab": {"schub": 2, "schild": 3, "teleport": 4, "schrot": 5, "schildpistole": 6, "luftschlag": 7},   # Schild ab Stufe 3 wie vorher das Doppel-Lasergewehr
		"tasten": {"links": "hand_links", "rechts": "hand_rechts", "Q": "teleport", "E": "schild", "R": "luftschlag", "V": "schrot", "X": "schildpistole",
			"C": "feld", "shift": "schub", "leertaste": "schweben"},
		"kit": ["Schwebt mit Düsen, Schub und Teleport", "MP und Laser, Schrotflinte, Schild und Pistole (frei wechselbar)", "Ring-Signatur: Maschinenpistole"]},
	# Paul spielt von hinten (Third-Person, HeldSchulter); „doppelsprung“ prüft ego_modus.gd selbst, automat/paulslot heben
	# den Multicast des Spielautomaten auf ×3/×4 (mit „walzen_timing“: Spielautomat und Paulslot; keine Taste)
	"paul": {"leben": 0.85, "tempo": 0.9,
		"ab": {"elem_x": 2, "blink": 2, "elem_v": 3, "dash": 4, "doppelsprung": 5, "automat": 6, "paulslot": 7},
		"tasten": {"links": "muenze", "rechts": "dash", "Q": "elem_q", "E": "treppe", "R": "zauber", "V": "elem_v", "X": "elem_x",
			"C": "feld", "shift": "blink", "leertaste": "sprung"},
		"kit": ["Münzwurf und Koffer-Zauber", "Ein bis drei Elemente, R zaubert; Spielautomat", "Blink lässt eine Silhouette zurück"]},
}
## Namen der Aktionen (Übersicht, Reiter „Anführer“).
const EGO_AKTIONEN := {
	"pistolen": "Pistolen", "lanze": "Ladestrahl (halten)", "anker": "Lichtanker", "treppe": "Lichttreppe / -brücke", "ulti": "Klonmaschine",
	"zeitlupe": "Zeitlupe", "saeule": "Lichtsäule", "feld": "Ringfeld (Bauphase)", "tumble": "Rolle", "sprung": "Springen",
	"prellbolzen": "Prellbolzen", "hack": "Hack (halten)", "ueberladen": "Überladen", "cockpit": "Cockpit (Turmwahl)", "holotor": "Holotor",
	"hierher": "Hierher! / Folgen",
	"hand_links": "Maschinenpistole", "hand_rechts": "Laser (halten)", "teleport": "Teleport", "schild": "Schild",
	"luftschlag": "Luftschlag", "schrot": "Schrotflinte", "schildpistole": "Schild und Pistole", "schildstoss": "Schildstoß", "schub": "Schub", "schweben": "Schweben (halten)",
	"muenze": "Münzwurf", "dash": "Dash (halten)", "elem_q": "Element Geld", "elem_x": "Element Chaos", "elem_v": "Element Zauber",
	"zauber": "Zaubern", "blink": "Blink", "doppelsprung": "Doppelsprung", "automat": "Multicast ×3", "paulslot": "Multicast ×4",
}
## Reihenfolge der Tasten in Übersicht und Auswahl.
const EGO_TASTEN: Array[String] = ["links", "rechts", "Q", "E", "R", "V", "X", "C", "shift", "leertaste"]
## Größe der Ego-Bilder je Held (HeldWaffenbild) – Faktor auf den Waffen-Bildpunkt der
## Ego-Sicht, auf ganze Bildschirmpunkte gerundet. Sonde 7: MP und Schrotflinte groß und wuchtig, etwa so viel Bild wie
## Brakks zwei Pistolen zusammen. Platzhalter, Paul stellt nach.
const EGO_HELD_MASSSTAB := {"sonde7": 0.95, "irrtuermer": 1.2}   # erst 1,15, dann „zu wuchtig, nimmt zu viel Raum“ – kleiner und tiefer (HeldWaffenbild.BILDER „unten“)
const EGO_TASTEN_NAME := {"links": "Linksklick", "rechts": "Rechtsklick", "shift": "Shift", "leertaste": "Leertaste"}


## Irrtürmer – Mauern und Gefährte (scripts/ego_irrtuermer.gd, scripts/pliplop.gd). Felder in Feldern, Zeiten in
## Sekunden (Echtzeit). Schaden des Prellbolzens und des PliPlop wächst mit der Stufe wie Brakks (BrakkFortschritt.schaden_faktor).
const IRRTUERMER := {
	# Fingerpistole als Dreischuss – „salve“ Bolzen im Abstand „salve_takt“, dann „takt“ Pause (≈ 30 Schaden/s
	# wie vorher); [Q] Überladen: Dauerfeuer im Takt „dauerfeuer_takt“ (IRRTUERMER.ueberladen), abwechselnd aus beiden Fingern.
	"bolzen": {"schaden": 10.0, "takt": 0.85, "salve": 3, "salve_takt": 0.08, "tempo": 15.0, "weite": 14.0, "abpraller": 2, "flaeche": 0.6,   # Schaden vorher 16 – Irrtürmer war in den Bot-Partien am stärksten
		"stoss_naehe": 1.0, "stoss_radius": 1.6, "stoss": 1.2},   # wieder das alte Tempo 0,42 s / 13 Schaden (0,6 / 18 fühlte sich zu träge an); platzt er so nah am PliPlop, stößt er Nahkämpfer im Umkreis so weit weg
	"hack": {"weite": 4.0, "tempo": 0.6, "mal": 1.0},   # Reichweite, Lauftempo beim Halten, Faktor auf den Schaden des gehackten Schusses
	"ueberladen": {"sek": 6.0, "abkling": 15.0, "mal": 2.0, "dauerfeuer_takt": 0.13},
	# Linksklick halten = geladener Fingerstrahl (Flächen-Laser): ab „ab“ s laden, voll nach „voll“ s;
	# Loslassen schießt einen Strahl durch alle Gegner der Linie (Breite „breite“ Felder) mit Explosion am Ende.
	# Schaden wächst mit der Ladung (mindestens „min“-Anteil). Platzhalter.
	"fingerstrahl": {"ab": 0.35, "min_laden": 0.2, "voll": 1.1, "min": 0.4, "schaden": 70.0, "breite": 0.45, "weite": 14.0, "flaeche": 1.2, "flaeche_schaden": 40.0, "abkling": 1.0},
	# [R] Cockpit – einmal je Runde ein Turm (EgoCockpit.waehle_art),
	# Irrtürmer steigt ein (steht still, dreht frei), „sek“ lang oder bis [R]; danach zerfällt der Turm. ALLES PLATZHALTER.
	# schutz: % weniger Schaden; augen: Blickhöhe über der normalen (Felder); visier: Sichtfeld −Anteil (Shift);
	# radar: Weite in Feldern. Schaden je Waffe × BrakkFortschritt.schaden_faktor × Ring-Schaden (wie Bolzen).
	"cockpit": {"sek": 12.0, "schutz": 50.0, "augen": 0.22, "visier": 0.15, "radar": 12.0,
		"geschuetz": {"takt": 0.1, "schaden": 14.0, "streuung": 1.2, "weite": 16.0, "salve": 6, "salve_schaden": 40.0, "salve_takt": 0.09, "abkling": 3.0},
		"lanze": {"takt": 2.5, "schaden": 120.0, "weite": 14.0, "stehen": 0.8, "schwenk": 12.0, "laden": 1.2, "durch_schaden": 250.0, "abkling": 6.0},
		"frost": {"takt": 0.6, "schaden": 30.0, "durch": 3, "bremse_sek": 2.0, "bremse": 0.5, "tempo": 12.0, "weite": 16.0,
			"frier_radius": 2.0, "frier_sek": 1.0, "abkling": 5.0},
		"moerser": {"takt": 1.2, "schaden": 90.0, "radius": 1.5, "weite": 16.0, "flug": 1.0, "salve": 3, "salve_takt": 0.18, "versatz": 1.0, "abkling": 6.0},
	},
	"verbund": {"fenster": 2.0, "bonus": 1.3},             # Effekte beider Ringe innerhalb des Fensters: +30 % Schaden
	"pliplop": {"leben": 0.6, "abstand": 1.5, "tempo": 3.4, "respawn": 10.0, "nah_schaden": 1.0},   # Leben: Anteil vom Irrtürmer
}
## Pfad des PliPlop je getragenem Ring (Stufe des Rings = Stufe des Pfads; je Stufe über 1 „je_stufe“ mehr Schaden).
## art: einzel (ein Ziel), mehr (mehrere Ziele), welle (alle im Umkreis um den PliPlop), flaeche (Einschlag am Ziel),
## linie (durch alle in einer Linie), sprung (springt weiter). Zusätze: bremse (s), brand (Brandfeld), schutz (PliPlop nimmt
## weniger Schaden), ziele, spruenge, radius. Der Ring-Effekt (BrakkFortschritt.RINGE brakk_stufen) kommt bei jedem Treffer dazu.
const PLIPLOP_JE_STUFE := 0.25
const PLIPLOP_PFADE := {
	"": {"name": "Grundschuss", "art": "einzel", "schaden": 12.0, "takt": 1.0, "weite": 4.0},
	"plasmagel": {"name": "Schockwelle", "art": "welle", "schaden": 9.0, "takt": 1.6, "weite": 2.0, "bremse": 1.0},
	"laser": {"name": "Flak", "art": "flaeche", "schaden": 8.0, "takt": 0.35, "weite": 5.0, "radius": 0.6},
	"markierung": {"name": "Nagler", "art": "einzel", "schaden": 38.0, "takt": 1.5, "weite": 6.0},
	"durchschuss": {"name": "Bohrer", "art": "linie", "schaden": 18.0, "takt": 1.2, "weite": 5.0},
	"feuerteam": {"name": "Repetierer", "art": "einzel", "schaden": 5.0, "takt": 0.2, "weite": 4.0},
	"minigun": {"name": "Kreisel", "art": "mehr", "schaden": 8.0, "takt": 0.5, "weite": 3.5, "ziele": 3},
	"bollwerk": {"name": "Prellschild", "art": "einzel", "schaden": 10.0, "takt": 1.0, "weite": 3.5, "schutz": 0.3},
	"abpraller": {"name": "Bogenblitz", "art": "sprung", "schaden": 12.0, "takt": 1.1, "weite": 4.0, "spruenge": 3},
	"brandfeld": {"name": "Brandmörser", "art": "flaeche", "schaden": 12.0, "takt": 2.0, "weite": 5.0, "radius": 1.0, "brand": true},
}


## Sonde 7 – Luft und Schützin (scripts/ego_sonde.gd). Felder in Feldern, Zeiten in Sekunden (Echtzeit).
## Schaden wächst mit der Stufe wie Brakks (BrakkFortschritt.schaden_faktor). Ring-Signatur: der aktive Ring (Mausrad)
## wirkt an der Maschinenpistole (Effekt und Schaden des Rings, Schweif in Ringfarbe); gerufene Waffen bekommen vom Ring
## nur ihr Geschossbild. Waffen: [Taste] ruft sie mit vollem Magazin, leer löst sie sich auf (dann Cooldown), dieselbe
## Taste steckt sie vorzeitig weg (Rest verfällt, Cooldown läuft).
## Linksklick Maschinenpistole (statt Farblaser), Rechtsklick halten Laser auf ein Ziel
## (statt Energiebündel/Zielerfassung), E Schild (statt Doppel-Lasergewehr). Neue Zahlen sind Platzhalter.
const SONDE7 := {
	"schweben": {"akku": 5.0, "laden": 4.0, "steigen": 2.6, "sinken": 1.4, "hoehe": 3.2, "doppel": 0.3},   # laden: leer → voll am Boden
	"schub": {"felder": 3.0, "dauer": 0.25, "akku": 1.0, "abkling": 1.2},
	"teleport": {"weite": 6.0, "abkling": 8.0, "mark_bonus": 1.2},   # mark_bonus – Zielring „markieren“ am Teleport
	# Laser – so viele Sekunden Dauerfeuer bis zur Überhitzung (ab Stufe „spaet_ab“ länger), dann
	# „pause“ gesperrt; ohne Feuern kühlt es „kuehl“-mal so schnell ab, wie es sich aufheizt. 7.12. (B1): gilt für den Laser rechts.
	"hitze": {"sek": 6.0, "sek_spaet": 8.0, "spaet_ab": 5, "pause": 1.5, "kuehl": 2.0},
	# Bezugsschaden der Ring-Wirkungen an Schub und Teleport (früher Schaden des Energiebündels).
	"hand": {"buendel_schaden": 34.0},
	# Platzhalter: Maschinenpistole links – Schaden je Schuss, Takt (s), Streuung (Grad),
	# Weite (Felder). Trägt den aktiven Ring (Effekt und „schaden“ der Ringstufe).
	# mit Magazin – „magazin“ Schuss, dann „nachladen“ s (leer von selbst, [R] gibt es nicht: R ist der
	# Luftschlag). Schaden vorher 8: mit der Ladepause bleibt der Schaden je Sekunde über ein Magazin gleich (≈ 65).
	"mp": {"schaden": 10.0, "takt": 0.12, "streuung": 1.5, "weite": 14.0, "magazin": 40, "nachladen": 1.4},
	# Platzhalter: Laser rechts (halten) – setzt sich auf den ersten Gegner unter dem
	# Fadenkreuz und folgt ihm, solange er sichtbar ist; Hitze siehe „hitze“.
	"laser": {"schaden": 7.0, "takt": 0.1, "weite": 12.0},
	# Platzhalter: Schild [E] – Sonde 7 bekommt „sek“ lang einen Schild „selbst“ (fängt
	# Schaden zuerst ab), eigene Truppen bis „radius“ Felder einen Schild „truppen“; Abklingzeit „abkling“. Ringe:
	# RING_SPELLS sonde7 „schild“ (Bruch-Blitz: „blitz_schaden“ je Gegner, Bruch-Bremse im Umkreis „bruch_radius“).
	"schild": {"selbst": 120.0, "truppen": 40.0, "radius": 2.5, "sek": 5.0, "abkling": 14.0, "blitz_schaden": 20.0, "bruch_radius": 2.0},
	# Waffen frei wechseln, sobald die Stufe erreicht ist (V Schrotflinte, X Schild und Pistole, dieselbe Taste
	# nochmal = zurück zur MP); zwischen zwei Wechseln „sek“ Abklingzeit, die neue Waffe hebt sich in „heben“ s und
	# feuert erst dann. Jede Waffe hat ihr Magazin und lädt leer von selbst nach. Der Luftschlag (R) bleibt die Ulti: einmal je
	# Runde, ohne Wechselsperre, danach die Waffe von vorher.
	"wechsel": {"sek": 1.0, "heben": 0.3},
	"schrot": {"magazin": 8, "schaden": 9.0, "kugeln": 8, "streuung": 14.0, "weite": 4.5, "takt": 0.7, "nachladen": 2.0,
		# Bild: Kugeln fliegen langsamer als Pistolenschüsse (lesbar als Pellets mit Schweif), Blitz und Rückstoß kräftiger
		"kugel_tempo": 24.0, "kugel_schweif": 0.2, "kugel_gross": 0.6, "blitz_gross": 2.4, "kick": 0.1, "trauma": 0.32, "rueck_sek": 0.35},
	# Schild und Pistole statt Sondengewehr – links ein Energieschild aus dem Arm, rechts eine Handpistole.
	# Rechtsklick halten: Schild hoch (fängt „schutz“ % des Schadens ab, solange Energie da ist; Sonde langsamer „tempo“),
	# Energie lädt „laden“ je s nach „pause“ s ohne Treffer, gebrochen „sperre“ s. Shift: Schildstoß wie der Schildträger –
	# Gegner im Kegel („weite“ Felder, „winkel“ Grad) nehmen „schaden“, werden „stoss“ Felder zurückgepresst und
	# „betaeubt“ s festgehalten (Große und Eliten nur Schaden). Platzhalter.
	# Vorgabe Paul: „Sonde 7 mehr Flächenschaden, die Pistole beim Schildtragen AOE-Kugeln“ – jede Kugel platzt am Ziel oder
	# an der Wand in einer kleinen Fläche (flaeche Felder, flaeche_anteil des Schadens an alle anderen darin)
	"schildpistole": {"magazin": 12, "nachladen": 1.1, "schaden": 16.0, "takt": 0.26, "streuung": 0.8, "weite": 12.0, "flaeche": 0.9, "flaeche_anteil": 0.6,
		"schild": {"energie": 160.0, "schutz": 70.0, "tempo": 0.6, "laden": 30.0, "pause": 1.2, "sperre": 2.5},
		"stoss": {"abkling": 5.0, "weite": 2.2, "winkel": 90.0, "schaden": 30.0, "stoss": 1.6, "betaeubt": 0.6}},
	"luftschlag": {"magazin": 10, "sek": 8.0, "schaden": 70.0, "radius": 1.5, "takt": 0.34, "tempo": 10.5, "hoehe": 2.4},   # hoehe: dorthin steigt sie; 8.12. (Paul: „mehr knallen“): Takt 0,5 → 0,34, Magazin 8 → 10, schneller
	"sondenblick_bonus": 1.25,   # früher Sondengewehr (Rechtsklick): so gesehene Gegner nehmen von Truppen mehr Schaden – ohne Auslöser, bleibt für alte Stände
}
## Welche Taste ruft welche Waffe (Reihenfolge = Anzeige); Belegung steht in ANFUEHRER_EGO.
const SONDE7_WAFFEN: Array[String] = ["schrot", "schildpistole", "luftschlag"]   # Schild und Pistole statt Sondengewehr
const SONDE7_WAFFEN_NAME := {"": "Maschinenpistole", "schrot": "Schrotflinte", "schildpistole": "Schild und Pistole", "luftschlag": "Luftschlag"}


## Paul – Münzen, Koffer-Zauber, Blink (scripts/ego_paul.gd, paul_zauber.gd, paul_silhouette.gd). Felder in Feldern,
## Zeiten in Sekunden (Echtzeit). Schaden wächst mit der Stufe wie Brakks (BrakkFortschritt.schaden_faktor) und mit der
## Goldenen Munition (PAUL_GOLD_SCHRITT/-JE, beim Wellenstart). Alles Platzhalter, Paul stellt nach dem Spielen nach.
##   muenze: je Klick ein Wurf (kein Dauerfeuer); „los“ s nach dem Klick verlässt die Münze die Hand (Armschwung).
##   jetons: +1 je „treffer_je“ Münztreffer, +„kill“ je eigenem Kill, ohne Obergrenze (nicht das Budget). Verlust:
##     „tod“ Anteil beim Fallen, „leben“ Anteil je Leben, das die Basis verliert (abgerundet, mindestens 1).
##   zauber: R wirkt, was in den Slots liegt (1, 2 oder 3 Elemente: klein, mittel, groß; Q Geld, X Chaos, V Zauber),
##     danach sind die Slots leer. „cast“ und „abkling“ je Größe (eigene Abklingzeit), ein Zauber darf eigenes „cast“
##     haben; „wirkt“ = Bild des Zauber-Streifens, bei dem er wirkt; „halb“ = Stärke einer noch nicht gelernten Mischung.
##     Spielautomat: beim Zaubern drehen drei Walzen zufällig (mindestens „walzen_min“ s, Spannung +„spannung“ s).
##     Zeigen alle ein Element des Zaubers: Jackpot = Multicast ×2 (ab Stufe „automat“ ×3, ab „paulslot“ ×4), je
##     Wiederholung „multi_pause“ s später. „chance“ = Jackpot-Chance [klein, mittel, groß gemischt, groß rein].
##     Zwei Treffer: kleiner_gewinn (Stärke, Jetons). „walzen_timing“ = true schaltet die stillgelegte Timing-Fassung
##     ein: eine Walze dreht („walzen_takt“ s je Symbol), jeder Zauber hält sie an, die dritte wirkt ihren großen Zauber
##     gratis; drei gleiche = Paulslot (alle „paulslot_takt“ s ein Zufallszauber bis Wellenende). Bis „sil_max“ Silhouetten;
##     jede wirft beim Münzwurf mit „mitwurf“ der Stärke mit, wenn ein Gegner in Wurfweite ist.
##   gluecksbombe.stufen: [Name, Anteil, Schaden, Radius, Rückstoß in Feldern] – gewürfelt beim Platzen.
##   silhouette: Relais im „radius“ um sie (+„relais_weite“ Felder), Echo mit „echo“ der Stärke, Band bis „band_max“ Felder.
##   Zauber (sortierte Kombination, PaulZauber.KOMBI): klein Q muenzfaecher, X wuerfelwurf, V doppelgaenger; mittel
##     QQ geldwirbel, XX gluecksbombe, VV bannkreis, QX schnellfeuer, QV falschgeld, VX zaubertrick; groß QQQ goldregen,
##     XXX inflation, VVV spiegel, QQX zahltag, QQV schmiergeld, QXX kurssturz, VXX sturmlauf, QVV pfaendung,
##     VVX echosturm, QVX jackpot.
##   kontakt: Dash oder Blink durch ein langsames Geschoss (Glücksbombe) im „abstand“ zur Strecke.
## Rückansicht je Held für die Schulterperspektive (HeldSchulter): Ordner, Dateipräfix der Streifen und Höhe der
## Figur in Feldern. Helden ohne Eintrag spielen nur in der Ego-Sicht.
const SCHULTER_BILDER := {
	"paul": {"ordner": "res://assets/neu/ego/paul/", "praefix": "paul_", "groesse": 1.05},
	"brakk": {"ordner": "res://assets/neu/ego/brakk_tp/", "praefix": "brakk_", "groesse": 1.12, "schritt": 1.0},
	"sonde7": {"ordner": "res://assets/neu/ego/sonde_tp/", "praefix": "sonde_", "groesse": 1.1, "hoehe_weich": 0.15},
	"irrtuermer": {"ordner": "res://assets/neu/ego/irrtuermer_tp/", "praefix": "irrtuermer_", "groesse": 1.15},
}

const PAUL_EGO := {
	"muenze": {"schaden": 16.0, "takt": 0.45, "weite": 11.0, "tempo": 26.0, "wurf": 0.35, "los": 0.1, "radius": 0.36},
	"jetons": {"treffer_je": 3, "kill": 2, "tod": 0.3, "leben": 0.1},
	"zauber": {"cast": [0.35, 0.7, 0.9], "wirkt": 5, "abkling": [2.0, 6.0, 12.0], "halb": 0.5, "walzen_takt": 0.8,
		"walzen_stehen": 1.6, "paulslot_takt": 4.0, "sil_max": 3, "mitwurf": 0.4,
		"walzen_timing": false, "chance": [0.12, 0.08, 0.06, 0.11], "walzen_min": 0.8, "spannung": 0.45, "multi_pause": 0.6},
	"kleiner_gewinn": {"jetons": 2, "staerke": 1.25},
	# klein: Münzfächer (Kegel aus „muenzen“ Münzen, je „schaden“ × Münzschaden), Würfelwurf (Linie, jeder getroffene
	# Gegner bekommt die gewürfelte Augenzahl: 1 Frost, 2 Betäubung, 3 Markierung, 4 Rückstoß, 5 doppelter Schaden,
	# 6 Jeton), Doppelgänger (Silhouette am Ziel)
	"muenzfaecher": {"muenzen": 7, "winkel": 50.0, "schaden": 0.8, "weite": 7.0},
	"wuerfelwurf": {"weite": 8.0, "tempo": 16.0, "breite": 0.55, "schaden": 30.0, "frost": 0.5, "sek": 2.5, "betaeubt": 1.0,
		"mark_sek": 4.0, "rueck": 1.5},
	"doppelgaenger": {"weite": 7.0, "sek": 8.0},
	# mittel: Geldwirbel lädt „cast“ s vor Paul und fährt dann die Linie entlang (hebt hoch, schiebt weiter),
	# Schnellfeuer: Wurftakt ×„faktor“ für „sek“ s
	"geldwirbel": {"cast": 1.2, "weite": 8.0, "tempo": 10.0, "breite": 0.8, "schaden": 45.0, "hoch_sek": 0.9, "stoss": 1.5},
	"schnellfeuer": {"sek": 5.0, "faktor": 2.0},
	# groß: Goldregen als Wolke (wenig Schaden, viele Jetons), Zahltag (Aura um Paul: Schaden und je „jeton_jeder“
	# Treffer ein Jeton), Kurssturz (Linie durch alles, „verwundbar“ s markiert), Sturmlauf („kanal“ s: Paul und die
	# Silhouetten dashen abwechselnd durch den nächsten Gegner in „weite“), Echo-Sturm (jede Silhouette wirkt den
	# letzten mittleren Zauber mit „staerke“)
	"goldregen": {"radius": 2.4, "weite": 9.0, "sek": 3.0, "schaden": 7.0, "takt": 0.25, "jeton_jeder": 2, "wolke": 2.8},
	"zahltag": {"sek": 6.0, "radius": 2.5, "takt": 0.5, "schaden": 14.0, "jeton_jeder": 3},
	"kurssturz": {"weite": 11.0, "breite": 0.7, "schaden": 70.0, "verwundbar": 5.0},
	"sturmlauf": {"kanal": 2.0, "weite": 6.0, "durch": 1.5, "schaden": 40.0, "stoss": 0.8, "breite": 0.6},
	"echosturm": {"staerke": 0.8},
	"gluecksbombe": {"tempo": 3.0, "sek": 1.2, "weite": 8.0, "flug": 0.7, "bogen": 1.6, "stufen": [
		["Rohrkrepierer", 0.2, 25.0, 0.8, 0.0], ["Volltreffer", 0.6, 80.0, 1.6, 0.0], ["Riesenknall", 0.2, 180.0, 2.6, 1.2]]},
	"bannkreis": {"radius": 2.0, "weite": 9.0, "sek": 5.0, "tempo": 0.6, "mark_sek": 1.0},
	"blink": {"felder": 3.0, "abkling": 5.0, "unverwundbar": 0.15, "silhouette_sek": 8.0, "kopien": 5, "kopien_sek": 0.3},
	"dash": {"laden": 0.8, "min": 2.0, "max": 5.0, "dauer": 0.25, "schaden": 30.0, "breite": 0.6, "mark_sek": 4.0, "abkling": 9.0, "spur_sek": 2.0},
	"doppelsprung": {"hoehe": 1.7},   # höchster Punkt über dem Boden – knapp über der Wallkrone (EgoModus.WAND_HOCH 1,6)
	"silhouette": {"radius": 0.8, "relais_weite": 4.0, "echo": 0.6, "band_schaden": 10.0, "band_takt": 0.5, "band_mark": 0.8,
		"band_max": 9.0, "band_breite": 0.4, "flackern": 2.0},
	"falschgeld": {"weite": 9.0, "liegt": 4.0, "leben": 400.0, "knall": 60.0, "knall_radius": 1.8},
	"schmiergeld": {"radius": 2.2, "weite": 9.0, "sek": 3.0, "drift": 0.4},
	# Inflation: Überlauf-Kette mit einem Schadens-Pool („pool“); jeder Treffer verbraucht so viel, wie der Gegner an
	# Leben verliert, der Rest springt weiter. Solange Sprünge übrig sind, trägt jeder mindestens „schaden“.
	"inflation": {"cast": 1.0, "pool": 240.0, "spruenge": 5, "je_jetons": 5, "max": 9, "schaden": 35.0, "weite": 2.5,
		"ziel_weite": 9.0, "sprung_takt": 0.35, "knall": 45.0, "knall_radius": 1.5},
	"zaubertrick": {"weite": 6.0, "riss_sek": 1.5, "schaden": 25.0, "rueck": 0.8, "breite": 0.5},
	# Pfändung (ersetzt den Einsatz): Siegel-Feld „sek“ s; wer darin steht, nimmt ×„aufschlag“ Schaden von allem (auch
	# Truppen und Türme) und lässt beim Tod „jetons“ Jetons fallen. Echo an Silhouetten.
	# Spiegelkabinett: bis die große Abklingzeit um ist, dazu „plus“ s.
	"pfaendung": {"radius": 2.5, "weite": 9.0, "sek": 6.0, "aufschlag": 1.3, "jetons": 2},
	"spiegel": {"plus": 4.0, "abstand": 2.0},
	"jackpot": {"walzen": 1.2, "takt": 0.4, "regen_radius": 1.2, "regen_sek": 1.2, "bombe": 50.0, "kreis_radius": 1.2,
		"kreis_sek": 2.5, "ringe_sek": 2.0, "ringe_radius": 3.0},
	"kontakt": {"abstand": 0.6, "dash_tempo": 2.0, "dash_weite": 4.0, "blink_staerke": 0.7},
	# Gacha-Automat an der Basis (PaulGacha): Einsatz in Schritten von „schritt“, ab „stufen“[i] Jetons Stufe i+1 (I–IV);
	# „nah“: so viele Felder darf Paul entfernt stehen, „versatz“: Felder vom Lichtterminal (Basismitte), „uebung“:
	# so viele Jetons hat Paul im Übungsgelände.
	"gacha": {"schritt": 5, "stufen": [5, 15, 30, 60], "nah": 2.0, "versatz": 1.5, "uebung": 40},
	# Beute aus dem Automaten (PaulTraenke, PaulBeute): Tränke, Runen und Leihwaffen wirken bis zum Ende der nächsten
	# Welle, Gegenstände liegen im Beutel (höchstens „beutel“) und wirken auf [T]. Reihenfolge = Felder in traenke.png
	# (die ersten 8) und beute.png (der Rest). „art“ und „bereich“ je Eintrag; „gewicht“: Ziehchance in %, so verteilt,
	# dass jeder Bereich (Schaden, Tempo, Kontrolle, Sicherheit, Geld, Chaos) etwa ein Sechstel bekommt. Ab Stufe III
	# gelten für die seltenen „selten_ab3“ (Rest anteilig).
	# Werte je Stufe I–IV: tempo/weite/kraft/sprint +Anteil, kasino: ×Chance auf Jackpot und Kleinen Gewinn (Jackpot
	# höchstens „jackpot_max“; mit „walzen_timing“: Walzen ×langsamer),
	# kuehl −Anteil der Abklingzeiten, glueck: Wiederholungen „wdh“ mit „staerke“ nach „verz“ s, granate: Magazin je
	# Welle und Schadensfaktor (Werte und Granate wie Sonde 7s Luftschlag).
	# Runen: doppel Schaden +Anteil (mal den Krafttrank), hast Wurf- und Lauftempo +Anteil, illusion „sil“ Silhouetten
	# für die ganze Welle, arkan Zauberstärke + und Abklingzeiten − je Anteil, schild Lebenspuffer je Welle,
	# regen Leben je s. Gegenstände: rauch „sek“ lang zielen Gegner nicht auf Paul, midas „sek“ lang je Kill „gold“,
	# auffrischer alle Abklingzeiten zurück, aegis (von selbst) ein Fallen ohne Jeton-Verlust.
	# Leihwaffen: ladestrahl (Brakk, Linksklick halten und loslassen, „laden“ s bis voll, Linie durch Gegner),
	# sondeschild (Schild lädt alle „abkling“ s, bricht mit „blitz“ Schaden im „radius“), pliplop (Begleiter schießt
	# alle „takt“ s auf den nächsten Gegner in „weite“).
	"traenke": {
		"reihe": ["tempo", "weite", "kasino", "kraft", "sprint", "kuehl", "glueck", "granate",
			"doppel", "hast", "illusion", "arkan", "schild", "regen", "auffrischer", "rauch", "aegis", "midas",
			"ladestrahl", "sondeschild", "pliplop"],
		"art": ["trank", "trank", "trank", "trank", "trank", "trank", "trank", "trank",
			"rune", "rune", "rune", "rune", "rune", "rune", "gegenstand", "gegenstand", "gegenstand", "gegenstand",
			"waffe", "waffe", "waffe"],
		"bereich": ["tempo", "kontrolle", "kontrolle", "schaden", "tempo", "tempo", "chaos", "schaden",
			"schaden", "tempo", "chaos", "kontrolle", "sicherheit", "sicherheit", "chaos", "sicherheit", "geld", "geld",
			"schaden", "sicherheit", "chaos"],
		"gewicht": [5.0, 6.0, 5.0, 7.0, 4.0, 4.0, 3.0, 3.0,
			5.0, 4.0, 6.0, 5.0, 5.0, 4.0, 5.0, 4.0, 7.0, 9.0,
			3.0, 3.0, 3.0],
		"selten": ["glueck", "granate", "ladestrahl", "sondeschild", "pliplop"], "selten_ab3": 5.0, "beutel": 3, "jackpot_max": 0.5,
		"doppel": [0.25, 0.5, 0.75, 1.0],
		"hast": [0.1, 0.15, 0.2, 0.3],
		"illusion": {"sil": [1, 2, 2, 2], "abstand": 2.0},
		"arkan": [0.1, 0.15, 0.2, 0.25],
		"schild": [60.0, 90.0, 120.0, 160.0],
		"regen": [2.0, 3.0, 4.0, 6.0],
		"auffrischer": [0, 0, 0, 0],
		"rauch": {"sek": [8.0, 8.0, 9.0, 10.0]},
		"aegis": [0, 0, 0, 0],
		"midas": {"sek": [15.0, 15.0, 18.0, 20.0], "gold": [2, 3, 4, 6]},
		"ladestrahl": {"laden": 1.0, "schaden": [80.0, 100.0, 125.0, 160.0], "weite": 10.0, "breite": 0.6},
		"sondeschild": {"schild": [100.0, 130.0, 160.0, 200.0], "abkling": 12.0, "blitz": [30.0, 40.0, 50.0, 70.0], "radius": 2.0},
		"pliplop": {"takt": [0.6, 0.5, 0.45, 0.35], "schaden": [14.0, 18.0, 22.0, 30.0], "weite": 6.0},
		"tempo": [0.15, 0.25, 0.35, 0.5],
		"weite": [0.15, 0.25, 0.4, 0.6],
		"kasino": [1.25, 1.5, 1.75, 2.0],
		"kraft": [0.15, 0.25, 0.4, 0.6],
		"sprint": [0.1, 0.15, 0.22, 0.3],
		"kuehl": [0.1, 0.18, 0.26, 0.35],
		"glueck": {"wdh": [1, 1, 2, 3], "staerke": 0.6, "verz": [0.8, 2.0]},
		"granate": {"magazin": [6, 8, 10, 12], "schaden": [1.0, 1.15, 1.3, 1.5]},
	},
}


## Ring-Wirkung je Fähigkeit („Spell“) – was der Ring an der Fähigkeit ändert. Es zählt der
## aktive Ring beim Auslösen (Irrtürmer: aktiver Ring des Helden, Sonde 7: aktiver Ring). Höchstens eine Wirkung je Ring
## und Spell; fehlt ein Ring, hat er an diesem Spell keine Wirkung (lieber nichts als etwas Erzwungenes). Keine Dopplung
## mit dem Grundschuss: beim Irrtürmer wirken Markierung, Bremse, Brand und Sprung schon auf jeden Hack-Treffer (über
## den Held-Satz) – dort steht deshalb nichts; die Waffen der Sonde 7 tragen sonst keinen Ring-Effekt.
## art: Schlüssel, den der Code abfragt (EgoKit.spell_w); wert: Stärke auf Ringstufe 1, je Stufe darüber +RING_SPELL_JE_STUFE
## (Einheiten im Text, {w} = Wert auf der aktuellen Stufe); vorbild: woran es sich orientiert. Auch die Übersicht [I]
## liest diese Tabelle.
const RING_SPELL_JE_STUFE := 0.25
## Holotor des Irrtürmers ([V], ersetzt den Ringtausch) – HoloTore. Der aktive Ring der Hand beim Setzen
## bestimmt Wirkung und Ziel: „gegner“ (wer durchläuft, bekommt einen Nachteil), „geschoss“ (Bolzen und PliPlop-Schüsse,
## die durchfliegen, werden stärker), „verbuendete“ (Irrtürmer, PliPlop, Truppen, die durchlaufen, bekommen einen Vorteil).
## Werte auf Ringstufe 1, je Stufe +RING_SPELL_JE_STUFE. Tore blockieren nichts und verschwinden nicht von selbst, nutzen
## sich aber ab (Ladung, „verschleiss“ je Auslösung). Paare: zwei Tore mit verschiedenen Ringen, mindestens „abstand“
## Felder auseinander, wenn ihre Zustände auf demselben Gegner, Geschoss oder Treffer zusammenkommen. Platzhalter.
const HOLOTOR := {
	"max": 3, "abkling": 4.0, "ladung": 30.0, "abstand": 3.0, "breite": 3, "weite": 8, "sperre": 1.5, "zustand_sek": 4.0,
	"verschleiss": {"gegner": 1.0, "geschoss": 0.25, "verbuendete": 0.5},
	"ringe": {
		"plasmagel": {"ziel": "gegner", "art": "bremse", "wert": 2.0, "text": "Gegner, die durchlaufen, sind {w} s gebremst."},
		"brandfeld": {"ziel": "gegner", "art": "brennt", "wert": 100.0, "text": "Gegner fangen Feuer: {w} % Bolzenschaden über 3 s."},
		"markierung": {"ziel": "gegner", "art": "mark", "wert": 4.0, "text": "Gegner sind {w} s markiert (nehmen mehr Schaden)."},
		"minigun": {"ziel": "gegner", "art": "schredder", "wert": 60.0, "text": "Schredder: Gegner nehmen beim Durchgang {w} % Bolzenschaden."},
		"laser": {"ziel": "geschoss", "art": "mal", "wert": 30.0, "text": "Bolzen und PliPlop-Schüsse, die durchfliegen: +{w} % Schaden."},
		"durchschuss": {"ziel": "geschoss", "art": "durch", "wert": 60.0, "text": "Geschosse, die durchfliegen, gehen durch einen Gegner mehr ({w} % Schaden)."},
		"abpraller": {"ziel": "geschoss", "art": "sprung", "wert": 50.0, "text": "Geschosse, die durchfliegen, springen nach dem Treffer einmal weiter ({w} % Schaden)."},
		"feuerteam": {"ziel": "verbuendete", "art": "takt", "wert": 25.0, "text": "Wer durchläuft (du, PliPlop, Truppen), feuert 4 s {w} % schneller."},
		"bollwerk": {"ziel": "verbuendete", "art": "schild", "wert": 30.0, "text": "Wer durchläuft, nimmt 4 s {w} % weniger Schaden (Truppen: {w} Schild)."},
	},
	"paare": {
		"brandfeld+plasmagel": {"name": "Dampf", "art": "dampf", "wert": 150.0, "text": "Gegner gebremst und brennend: Dampfstoß mit {w} % Bolzenschaden im Umkreis von 1 Feld."},
		"markierung+plasmagel": {"name": "Fangnetz", "art": "fangnetz", "wert": 2.0, "text": "Gegner markiert und gebremst: {w} s länger gebremst."},
		"brandfeld+minigun": {"name": "Funkenflug", "art": "funkenflug", "wert": 60.0, "text": "Brennt und geschreddert: das Feuer springt auf 2 Nachbarn über ({w} % Bolzenschaden)."},
		"markierung+minigun": {"name": "Zielschredder", "art": "schredder_mark", "wert": 100.0, "text": "Der Schredder trifft markierte Gegner {w} % härter."},
		"durchschuss+laser": {"name": "Glühbohrer", "art": "", "wert": 0.0, "text": "Geschoss durch beide Tore: der Durchschlag behält den vollen Schaden."},
		"abpraller+laser": {"name": "Kettenglut", "art": "", "wert": 0.0, "text": "Geschoss durch beide Tore: der Sprung trifft mit vollem Schaden."},
		"abpraller+durchschuss": {"name": "Querschläger", "art": "", "wert": 0.0, "text": "Geschoss durch beide Tore: springt zweimal weiter."},
		"brandfeld+laser": {"name": "Zündung", "art": "", "wert": 50.0, "text": "Laser-Geschoss auf einen Gegner aus dem Brandtor: +{w} % Schaden."},
		"abpraller+markierung": {"name": "Zielsprung", "art": "", "wert": 0.0, "text": "Sprung-Geschoss auf einen Gegner aus dem Zieltor: springt einmal mehr."},
		"feuerteam+markierung": {"name": "Treibjagd", "art": "", "wert": 25.0, "text": "Du oder PliPlop aus dem Feuerteam-Tor: Treffer auf markierte Gegner +{w} %."},
		"bollwerk+plasmagel": {"name": "Stellung", "art": "", "wert": 3.0, "text": "Du oder PliPlop aus dem Bollwerk-Tor: Treffer auf gebremste Gegner geben PliPlop {w} Leben."},
	},
}


static func holotor_text(ring: String, stufe: int = 1) -> String:
	var e: Dictionary = (HOLOTOR["ringe"] as Dictionary).get(ring, {})
	return ring_spell_text(e, stufe) if not e.is_empty() else ""


static func holotor_paar_text(schl: String) -> String:
	var e: Dictionary = (HOLOTOR["paare"] as Dictionary).get(schl, {})
	return ring_spell_text(e, 1) if not e.is_empty() else ""


const RING_SPELLS := {
	"irrtuermer": {
		"hack": {
			"laser": {"art": "turm_takt", "wert": 30.0, "text": "Der gehackte Turm glüht: er selbst feuert {w} % schneller, solange du hackst.", "vorbild": "Deep Rock Galactic (Overclock)"},
			"feuerteam": {"art": "echo", "wert": 40.0, "text": "Echo: jeder gehackte Schuss wiederholt sich kurz danach mit {w} % Schaden.", "vorbild": "Path of Exile (Spell Echo)"},
			"minigun": {"art": "anlauf", "wert": 50.0, "text": "Anlauf: je länger du hältst, desto mehr Schaden – bis +{w} % nach 4 s.", "vorbild": "Deep Rock Galactic (Minigun)"},
			"bollwerk": {"art": "schutz", "wert": 25.0, "text": "Solange du hackst, nimmst du {w} % weniger Schaden.", "vorbild": "Overwatch (Orisa: Festung)"},
			"plasmagel": {"art": "gelstrahl", "wert": 1.5, "text": "Der Hack-Strahl wird zäh: Gegner, die ihn kreuzen, sind {w} s gebremst.", "vorbild": "Overwatch (Symmetra-Strahl)"},
			"durchschuss": {"art": "durch", "wert": 50.0, "text": "Gehackte Schüsse treffen auch den nächsten Gegner dahinter ({w} % Schaden).", "vorbild": "Path of Exile (Pierce)"},
			"markierung": {"art": "zielsuche", "wert": 0.0, "text": "Zielsuche: gehackte Schüsse gehen von selbst an den stärksten Gegner in Reichweite.", "vorbild": "Risk of Rain 2 (ATG-Rakete)"},
		},
		"ueberladen": {
			# Brand und Durchschlag am Dauerfeuer
			"brandfeld": {"art": "brennende_bolzen", "wert": 20.0, "text": "Die Dauerfeuer-Bolzen setzen in Brand ({w} %/s).", "vorbild": "Binding of Isaac (Fire Mind)"},
			"durchschuss": {"art": "durch_bolzen", "wert": 50.0, "text": "Die Dauerfeuer-Bolzen gehen durch einen Gegner ({w} % Schaden).", "vorbild": "Path of Exile (Pierce)"},
			"laser": {"art": "hitzestoss", "wert": 200.0, "text": "Zum Schluss stößt der Turm eine Hitzewelle aus: {w} % Bolzenschaden im Umkreis von 1,5 Feldern.", "vorbild": "Hades (Gabe am Ende einer Wirkung)"},
			"feuerteam": {"art": "abkling", "wert": 30.0, "text": "Abklingzeit {w} % kürzer.", "vorbild": "Overwatch-Perks"},
			"minigun": {"art": "dauer", "wert": 50.0, "text": "Hält {w} % länger.", "vorbild": "Warframe (Dauer-Mod)"},
			"bollwerk": {"art": "truppenschild", "wert": 20.0, "text": "Truppen im Umkreis von 2 Feldern bekommen einen Schild ({w} % ihres Lebens, 8 s).", "vorbild": "Overwatch (Brigitte)"},
			"plasmagel": {"art": "bremswelle", "wert": 2.0, "text": "Beim Auslösen bremst eine Gelwelle alle Gegner im Umkreis von 2 Feldern {w} s.", "vorbild": "Hades (Demeter)"},
			"markierung": {"art": "markwelle", "wert": 4.0, "text": "Beim Auslösen werden alle Gegner im Umkreis von 2,5 Feldern {w} s markiert.", "vorbild": "Path of Exile (Mark-Fluch)"},
			"abpraller": {"art": "zweiter_turm", "wert": 50.0, "text": "Springt auf den nächsten Turm in 3 Feldern über ({w} % der Dauer).", "vorbild": "Risk of Rain 2 (Ukulele)"},
		},
		"hierher": {
			"abpraller": {"art": "springen", "wert": 0.0, "text": "PliPlop springt sofort zum Punkt, statt hinzurollen.", "vorbild": "Overwatch (Winston: Sprung)"},
			"bollwerk": {"art": "pp_schutz", "wert": 30.0, "text": "Am Haltepunkt gräbt sich PliPlop ein: {w} % weniger Schaden.", "vorbild": "Overwatch (Bastion, Torbjörn)"},
			"feuerteam": {"art": "pp_takt", "wert": 20.0, "text": "Am Haltepunkt feuert PliPlop {w} % schneller.", "vorbild": "Overwatch (Bastion: Geschützmodus)"},
			"markierung": {"art": "pp_weite", "wert": 1.0, "text": "Am Haltepunkt reicht PliPlop {w} Feld weiter.", "vorbild": "Team Fortress 2 (Sentry auf der Anhöhe)"},
			"plasmagel": {"art": "ankunft_bremse", "wert": 2.5, "text": "Bei der Ankunft platzt eine Gelpfütze: Gegner im Umkreis von 1,5 Feldern {w} s gebremst.", "vorbild": "Hades (Dionysos)"},
			"brandfeld": {"art": "ankunft_brand", "wert": 1.0, "text": "Bei der Ankunft brennt der Boden ({w} Feld Umkreis).", "vorbild": "Binding of Isaac (Brandspur)"},
		},
		"cockpit": {   # vorher „aufsatz“ – gilt sinngemäß für das Cockpit
			# Sprung, Brand, Gel
			"abpraller": {"art": "sprung", "wert": 40.0, "text": "Treffer der Turmwaffen springen einmal weiter ({w} % Schaden).", "vorbild": "Risk of Rain 2 (Ukulele)"},
			"brandfeld": {"art": "brand", "wert": 1.0, "text": "Mörser und Lanze hinterlassen Brandfelder ({w} Feld Umkreis).", "vorbild": "Worms (Napalm)"},
			"plasmagel": {"art": "frost_lang", "wert": 100.0, "text": "Frostscheiben bremsen {w} % länger.", "vorbild": "Hades (Demeter)"},
			"minigun": {"art": "dauer", "wert": 3.0, "text": "Hält {w} s länger.", "vorbild": "Warframe (Dauer-Mod)"},
			"bollwerk": {"art": "schutz", "wert": 30.0, "text": "Im Cockpit {w} % weniger Schaden (zusätzlich).", "vorbild": "Overwatch (Bastion)"},
			"feuerteam": {"art": "cockpit_takt", "wert": 25.0, "text": "Die Turmwaffen feuern {w} % schneller.", "vorbild": "Deep Rock Galactic (Overclock)"},
			"laser": {"art": "hitzestoss", "wert": 300.0, "text": "Beim Aussteigen Hitzestoß um dich: {w} % Bolzenschaden im Umkreis von 2 Feldern.", "vorbild": "Hades (Gabe am Ende einer Wirkung)"},
			"durchschuss": {"art": "durch", "wert": 50.0, "text": "Treffer der Turmwaffen treffen auch den Gegner dahinter ({w} % Schaden).", "vorbild": "Risk of Rain 2 (Durchschlag)"},
		},
	},
	"sonde7": {
		# Düsen (Schweben, Landen)
		"schweben": {
			"bollwerk": {"art": "schutz_luft", "wert": 15.0, "text": "In der Luft {w} % weniger Schaden.", "vorbild": "Overwatch (Pharah)"},
			"brandfeld": {"art": "lande_brand", "wert": 1.0, "text": "Beim Landen brennt der Boden ({w} Feld Umkreis).", "vorbild": "Overwatch (Pharah: Erschütterung)"},
			"plasmagel": {"art": "lande_bremse", "wert": 1.5, "text": "Die Landung bremst Gegner im Umkreis von 1,5 Feldern {w} s.", "vorbild": "Hades (Demeter)"},
		},
		"schub": {
			"minigun": {"art": "ladungen", "wert": 2.0, "text": "Zwei Schübe hintereinander (Ladungen), danach die Abklingzeit.", "vorbild": "Overwatch (Tracer: Blink)"},
			"bollwerk": {"art": "schutz_nach", "wert": 50.0, "text": "Nach dem Schub 1 s {w} % weniger Schaden.", "vorbild": "Hades (Dash-Gabe)"},
			"plasmagel": {"art": "spur_bremse", "wert": 2.0, "text": "Gelspur: Gegner auf dem Weg sind {w} s gebremst.", "vorbild": "Hades (Dionysos-Dash)"},
			"brandfeld": {"art": "spur_brand", "wert": 0.8, "text": "Start- und Zielpunkt brennen ({w} Feld Umkreis).", "vorbild": "Binding of Isaac (Brandspur)"},
			"feuerteam": {"art": "abkling", "wert": 35.0, "text": "Abklingzeit {w} % kürzer.", "vorbild": "Overwatch-Perks"},
		},
		"teleport": {
			"abpraller": {"art": "blitz", "wert": 3.0, "text": "Am Ziel springt ein Blitz auf bis zu {w} Gegner (je 17 Schaden).", "vorbild": "Risk of Rain 2 (Ukulele)"},
			"plasmagel": {"art": "bremse_ziel", "wert": 2.0, "text": "Die Ankunft bremst Gegner im Umkreis von 1,5 Feldern {w} s.", "vorbild": "Hades (Demeter)"},
			"laser": {"art": "hitzestoss", "wert": 150.0, "text": "Der Abflugort explodiert: {w} % von 34 Schaden im Umkreis von 1,5 Feldern.", "vorbild": "Overwatch (Tracer: Rückblende-Bombe)"},
			"bollwerk": {"art": "schutz_nach", "wert": 40.0, "text": "Nach dem Teleport 2 s {w} % weniger Schaden.", "vorbild": "Hades (Dash-Gabe)"},
			"feuerteam": {"art": "abkling", "wert": 30.0, "text": "Abklingzeit {w} % kürzer.", "vorbild": "Overwatch-Perks"},
			# vorher „erfassen“ fürs Doppel-Lasergewehr
			"markierung": {"art": "markieren", "wert": 4.0, "text": "Gegner am Ziel (2 Felder) sind {w} s markiert: +20 % Schaden.", "vorbild": "Overwatch (Soldier: Taktisches Visier)"},
		},
		# Schild [E] statt Doppel-Lasergewehr – Platzhalter nach Pauls Vorschlag.
		"schild": {
			"bollwerk": {"art": "schild_plus", "wert": 40.0, "text": "Schild {w} % stärker.", "vorbild": "Overwatch (Zarya: Barriere)"},
			"plasmagel": {"art": "bruch_bremse", "wert": 2.0, "text": "Bricht der Schild, sind Gegner im Umkreis von 2 Feldern {w} s gebremst.", "vorbild": "Hades (Demeter)"},
			"feuerteam": {"art": "abkling", "wert": 30.0, "text": "Abklingzeit {w} % kürzer.", "vorbild": "Overwatch-Perks"},
			"abpraller": {"art": "bruch_blitz", "wert": 3.0, "text": "Bricht der Schild, springt ein Blitz auf {w} Gegner.", "vorbild": "Risk of Rain 2 (Ukulele)"},
			"markierung": {"art": "schaden_plus", "wert": 15.0, "text": "Solange der Schild hält, machst du {w} % mehr Schaden.", "vorbild": "Overwatch (Soldier: Taktisches Visier)"},
		},
		"schrot": {
			"markierung": {"art": "streuung", "wert": 40.0, "text": "Engere Streuung: {w} % weniger.", "vorbild": "Deep Rock Galactic (Overclock „Compact Shells“)"},
			"feuerteam": {"art": "magazin", "wert": 40.0, "text": "Magazin {w} % größer.", "vorbild": "Warframe (Magazin-Mod)"},
			"plasmagel": {"art": "bremse_treffer", "wert": 1.0, "text": "Treffer bremsen {w} s.", "vorbild": "Hades (Demeter)"},
			"brandfeld": {"art": "treffer_brand", "wert": 0.8, "text": "Jede Salve setzt den Boden beim ersten Treffer in Brand ({w} Feld Umkreis).", "vorbild": "Binding of Isaac (Brandspur)"},
			"laser": {"art": "glut", "wert": 30.0, "text": "Glühende Schrote: Getroffene brennen nach – {w} % des Schadens über 3 s.", "vorbild": "Binding of Isaac (Fire Mind)"},
			"durchschuss": {"art": "durch", "wert": 50.0, "text": "Kugeln treffen auch den Gegner dahinter ({w} % Schaden).", "vorbild": "Risk of Rain 2 (Durchschlag)"},
		},
		# Schild und Pistole statt Sondengewehr – Pistole, Schild und Schildstoß
		"schildpistole": {
			"plasmagel": {"art": "bremse_treffer", "wert": 1.5, "text": "Pistolentreffer und Schildstoß bremsen {w} s.", "vorbild": "Hades (Demeter)"},
			"laser": {"art": "glut", "wert": 30.0, "text": "Getroffene glühen nach: {w} % des Schadens über 3 s.", "vorbild": "Binding of Isaac (Fire Mind)"},
			"durchschuss": {"art": "durch", "wert": 50.0, "text": "Pistolenschüsse treffen auch den Gegner dahinter ({w} % Schaden).", "vorbild": "Risk of Rain 2 (Durchschlag)"},
			"bollwerk": {"art": "schild_plus", "wert": 40.0, "text": "Schild-Energie {w} % größer.", "vorbild": "Overwatch (Reinhardt: Barriere)"},
			"feuerteam": {"art": "abkling", "wert": 30.0, "text": "Schildstoß-Abklingzeit {w} % kürzer.", "vorbild": "Overwatch-Perks"},
			"abpraller": {"art": "blitz", "wert": 2.0, "text": "Vom Schildstoß springt ein Blitz auf {w} weitere Gegner (30 % Schaden).", "vorbild": "Risk of Rain 2 (Ukulele)"},
			"markierung": {"art": "markieren", "wert": 4.0, "text": "Vom Schildstoß Getroffene sind {w} s markiert (+20 % Schaden).", "vorbild": "Overwatch (Soldier: Taktisches Visier)"},
		},
		"luftschlag": {
			# Ziel, Durchschlag, Glutstrahl
			"markierung": {"art": "lenken", "wert": 1.5, "text": "Granaten lenken leicht auf markierte Gegner (bis {w} Felder).", "vorbild": "Risk of Rain 2 (ATG-Rakete)"},
			"durchschuss": {"art": "durch_wall", "wert": 0.0, "text": "Granaten fliegen durch Erdwälle.", "vorbild": "Worms (Bohrrakete)"},
			"laser": {"art": "flaeche", "wert": 25.0, "text": "Einschläge {w} % größer.", "vorbild": "Worms (Holy Hand Grenade)"},
			"brandfeld": {"art": "treffer_brand", "wert": 1.0, "text": "Jede Granate hinterlässt ein Brandfeld ({w} Feld Umkreis).", "vorbild": "Worms (Napalm)"},
			"plasmagel": {"art": "bremse_treffer", "wert": 1.5, "text": "Einschläge bremsen {w} s.", "vorbild": "Hades (Demeter)"},
			"feuerteam": {"art": "magazin", "wert": 40.0, "text": "Magazin {w} % größer.", "vorbild": "Warframe (Magazin-Mod)"},
			"minigun": {"art": "dauer", "wert": 3.0, "text": "Hält {w} s länger.", "vorbild": "Warframe (Dauer-Mod)"},
			"bollwerk": {"art": "schutz", "wert": 30.0, "text": "Während des Luftschlags {w} % weniger Schaden.", "vorbild": "Overwatch (Pharah: Schwebeflug)"},
			"abpraller": {"art": "nachschlag", "wert": 50.0, "text": "Jede Granate springt einmal weiter: zweiter Einschlag 1 Feld dahinter mit {w} % Schaden.", "vorbild": "Worms (Clusterbombe)"},
		},
	},
}


## 2a: Jeder Ring verändert den Grundangriff des Helden,
## zusätzlich zu seiner Stufenwirkung auf jeden Treffer (wie Brakks Lichtsäule). Sonde 7: der aktive Ring (MP links,
## Laser rechts). Irrtürmer: alle Ringe seines Satzes (Dreischuss, Fingerstrahl), jeder auf seiner höchsten Stufe.
## Zahlen auf Ringstufe 1, je Stufe darüber +RING_SPELL_JE_STUFE (außer RING_GRUND_FEST); {schlüssel} im Text = Wert.
## „schon“: diese Wirkung kommt aus der Stufenwirkung (RINGE.brakk_stufen) und steht hier nur für die Übersicht.
const RING_GRUND_FEST: Array[String] = ["salve_plus", "verzweigt", "prall_plus", "laser_durch_n"]
const RING_GRUND := {
	"sonde7": {
		"durchschuss": {"laser_durch": 50.0, "text": "MP: jede Kugel trifft auch Gegner dahinter (Stufenwirkung). Laser: trifft auch den Gegner dahinter mit {laser_durch} %."},
		"laser": {"mp_glut": 25.0, "laser_hitze": 25.0, "laser_schaden": 15.0, "text": "MP: Getroffene glühen 2 s nach ({mp_glut} % des Schadens). Laser: heizt {laser_hitze} % langsamer, +{laser_schaden} % Schaden."},
		"markierung": {"mp_streuung": 50.0, "mp_mark": 15.0, "laser_mark": 1.0, "text": "MP: {mp_streuung} % weniger Streuung, auf Markierte +{mp_mark} % Schaden. Laser: markiert sein Ziel nach {laser_mark} s."},
		"feuerteam": {"laser_hitze": 25.0, "text": "MP: schneller, lädt schneller nach (Stufenwirkung). Laser: heizt {laser_hitze} % langsamer."},
		"minigun": {"laser_anlauf": 60.0, "text": "MP: Dauerfeuer läuft an (Stufenwirkung). Laser: bis +{laser_anlauf} % Schaden, solange er 3 s auf demselben Ziel sitzt."},
		"bollwerk": {"mp_schutz": 10.0, "laser_schild": 10.0, "text": "MP: solange du feuerst, {mp_schutz} % weniger Schaden. Laser: Truppen bis 1,5 Felder ums Ziel bekommen je Sekunde {laser_schild} Schild."},
		"abpraller": {"text": "MP: Treffer springen weiter (Stufenwirkung). Laser: jeder 10. Treffer springt auf einen Gegner daneben."},
		"brandfeld": {"text": "MP: jeder N-te Treffer setzt in Brand (Stufenwirkung). Laser: das Ziel brennt, solange er sitzt (Brandfeld alle 2 s)."},
		"plasmagel": {"text": "MP: Treffer bremsen (Stufenwirkung). Laser: sein Ziel bleibt gebremst."},
	},
	"irrtuermer": {
		"durchschuss": {"text": "Bolzen gehen durch weitere Gegner (Stufenwirkung). Fingerstrahl: geht auch durch Erdwälle."},
		"laser": {"glut_anteil": 30.0, "text": "Der letzte Bolzen der Salve platzt in einer Glutfläche ({glut_anteil} %/s, 1 Feld). Fingerstrahl: hinterlässt eine Glutlinie."},
		"markierung": {"lenken": 1.5, "text": "Bolzen lenken leicht zum nächsten Gegner ({lenken} Felder). Fingerstrahl: markiert alle Getroffenen."},
		"feuerteam": {"salve_plus": 1, "text": "Aus dem Dreischuss wird ein Vierschuss, Salven schneller (Stufenwirkung)."},
		"minigun": {"strahl_laden": 30.0, "text": "Gehaltene Salven folgen schneller (Stufenwirkung). Fingerstrahl lädt {strahl_laden} % schneller."},
		"bollwerk": {"pp_schild": 2.0, "text": "Jeder Bolzentreffer gibt dem PliPlop {pp_schild} Leben (Schild aus Licht)."},
		"abpraller": {"prall_plus": 1, "verzweigt": 3, "text": "Bolzen prallen auch von Gegnern ab (+1 Abpraller). Fingerstrahl: verzweigt sich am Ende auf 3 Gegner."},
		"brandfeld": {"brand_anteil": 30.0, "text": "Abpraller an Mauern lassen einen Brandfleck. Fingerstrahl: am Ende ein Brandfeld."},
		"plasmagel": {"pfuetze": 1.5, "text": "Abpraller an Mauern legen eine Gelpfütze (bremst {pfuetze} s). Fingerstrahl: zieht eine Gelspur."},
	},
}


static func ring_grund(af: String, ring: String) -> Dictionary:
	return (RING_GRUND.get(af, {}) as Dictionary).get(ring, {})


static func ring_grund_wert(e: Dictionary, schluessel: String, stufe: int) -> float:
	if not e.has(schluessel):
		return 0.0
	if RING_GRUND_FEST.has(schluessel):
		return float(e[schluessel])
	return float(e[schluessel]) * (1.0 + RING_SPELL_JE_STUFE * float(clampi(stufe, 1, 3) - 1))


static func ring_grund_text(e: Dictionary, stufe: int) -> String:
	var t := Sprache.t(str(e.get("text", "")))
	for k: String in e:
		if k == "text":
			continue
		var w := ring_grund_wert(e, k, stufe)
		var s := ("%d" % roundi(w)) if absf(w - roundf(w)) < 0.05 else Sprache.komma("%.1f" % w)
		t = t.replace("{%s}" % k, s)
	return t


## Ringe im Satz wirken zusammen (RingSynergie).
##  - Familienbonus: zwei Ringe derselben Truppenfamilie (RINGE „truppe“) im Satz → ihre Stufenwirkung +10 %.
##  - Signatur: drei Ringe der Familie des Helden → eine eigene Wirkung (einmal je Held).
##  - Paare: zwei bestimmte Ringe im Satz, einer davon aktiv → die Paar-Wirkung.
##  - Truppen: was der Held seinen Truppen in der Nähe gibt (immer, ohne Ringbedingung außer beim Irrtürmer-Turm).
## Alles Platzhalter.
const RING_SYNERGIE := {
	"familie_ab": 2, "familie_mal": 1.1, "signatur_ab": 3,
	"familien_name": {"scharfschuetze": "Scharfschützen", "technogunner": "Technogunner", "plasmawerfer": "Plasmawerfer"},
	"signatur": {
		"brakk": {"familie": "scharfschuetze", "name": "Lichtkimme", "jeder": 8, "mal": 2.0, "mark_sek": 3.0,
			"text": "Jeder 8. Pistolentreffer trifft doppelt und markiert 3 s."},
		"sonde7": {"familie": "technogunner", "name": "Feuerkraft", "jeder": 10, "mal": 3.0, "radius": 1.0,
			"text": "Nach je 10 MP-Treffern fliegt eine Mini-Granate mit: 3× MP-Schaden im Umkreis von 1 Feld."},
		"irrtuermer": {"familie": "plasmawerfer", "name": "Plasmapfütze", "sek": 6.0, "radius": 1.0, "bremse": 2.0, "brand_anteil": 0.3,
			"text": "Der PliPlop legt alle 6 s eine Plasmapfütze unter den nächsten Gegner – abwechselnd Gel (bremst 2 s) und Brand."},
	},
	"paare": {
		"brakk": [
			{"id": "kaltlauf", "ringe": ["feuerteam", "minigun"], "name": "Kaltlauf", "heizen": 0.5,
				"text": "Ist das Dauerfeuer angelaufen, heizen die Pistolen nur halb so stark."},
			{"id": "praezision", "ringe": ["markierung", "durchschuss"], "name": "Präzision",
				"text": "Markierte Gegner nehmen den Durchschuss voll statt anteilig."},
			{"id": "blitzschild", "ringe": ["bollwerk", "abpraller"], "name": "Blitzschild", "sek": 2.0, "schutz": 0.15,
				"text": "Jeder Sprung-Blitz gibt dir 2 s lang 15 % weniger Schaden."},
			{"id": "dampf", "ringe": ["brandfeld", "plasmagel"], "name": "Dampf", "radius": 1.0, "bremse": 1.5,
				"text": "Ein Brandfeld auf einem gebremsten Gegner wird zur Dampfwolke: alle im Umkreis von 1 Feld 1,5 s gebremst."},
		],
		"sonde7": [
			{"id": "ueberdruck", "ringe": ["feuerteam", "minigun"], "name": "Überdruck",
				"text": "Ist die MP angelaufen (2 s Dauerfeuer), kostet jeder zweite Schuss keine Kugel."},
			{"id": "praezision", "ringe": ["markierung", "durchschuss"], "name": "Präzision",
				"text": "Markierte Gegner nehmen den Durchschuss von MP, Laser, Pistole und Schrot voll."},
			{"id": "blitzschild", "ringe": ["bollwerk", "abpraller"], "name": "Blitzschild", "radius": 3.0, "sek": 3.0, "anteil": 0.15,
				"text": "Springt ein Blitz von dir, bekommen deine Truppen bis 3 Felder 3 s Schild (15 % ihres Lebens)."},
			{"id": "dampf", "ringe": ["brandfeld", "plasmagel"], "name": "Dampf", "radius": 1.0, "bremse": 1.5, "brand_anteil": 0.2,
				"text": "Luftschlag-Granaten hinterlassen eine Dampfwolke: bremst 1,5 s und brennt."},
		],
		"irrtuermer": [
			{"id": "querschlaeger", "ringe": ["abpraller", "durchschuss"], "name": "Querschläger", "anteil": 0.5,
				"text": "Jeder Abpraller an einer Mauer lässt den Bolzen durch einen weiteren Gegner gehen (50 %)."},
			{"id": "teer", "ringe": ["plasmagel", "brandfeld"], "name": "Teer", "sek": 3.0, "brand_anteil": 0.25,
				"text": "Gelpfützen fangen Feuer: sie brennen 3 s und bremsen weiter."},
			{"id": "rhythmus", "ringe": ["feuerteam", "minigun"], "name": "Werkstatt-Rhythmus", "sek": 2.0, "mal": 1.5,
				"text": "Lässt du einen Hack los, feuert das Ziel noch 2 s um 50 % schneller."},
			{"id": "wachturm", "ringe": ["bollwerk", "markierung"], "name": "Wachturm", "mark_sek": 1.5,
				"text": "Steht der PliPlop am Haltepunkt (Hierher!), markiert er jede Sekunde alles in seiner Reichweite."},
		],
	},
	"verbund_familie": 2.0,   # Irrtürmer: aktive Ringe von Hand und PliPlop aus derselben Familie → Verbund-Zuschlag doppelt
	"truppen": {
		"brakk": {"radius": 3.0, "takt": 0.10, "typ": "scharfschuetze",
			"text": "Scharfschützen bis 3 Felder um Brakk feuern 10 % schneller."},
		"sonde7": {"radius": 3.0, "takt": 0.10, "schild_typ": "technogunner", "schild": 0.15, "schild_sek": 5.0,
			"text": "Truppen bis 3 Felder um Sonde 7 feuern 10 % schneller, Technogunner dort bekommen alle 5 s einen Schild (15 % ihres Lebens)."},
		"irrtuermer": {"turm_radius": 2.0, "takt": 0.10, "typ": "plasmawerfer",
			"text": "Türme bis 2 Felder um den PliPlop tragen die Wirkung seines aktiven Rings auf ihre Treffer. Plasmawerfer feuern 10 % schneller."},
	},
}


## Ring-Wirkung an einem Spell ({} = keine). `stufe` = Ringstufe 1–3.
static func ring_spell(af: String, spell: String, ring: String) -> Dictionary:
	return ((RING_SPELLS.get(af, {}) as Dictionary).get(spell, {}) as Dictionary).get(ring, {})


## Wert auf Ringstufe `stufe` (je Stufe über 1 +RING_SPELL_JE_STUFE).
static func ring_spell_wert(e: Dictionary, stufe: int) -> float:
	return float(e.get("wert", 0.0)) * (1.0 + RING_SPELL_JE_STUFE * float(clampi(stufe, 1, 3) - 1))


## Text mit eingesetztem Wert („{w}“).
static func ring_spell_text(e: Dictionary, stufe: int) -> String:
	var w := ring_spell_wert(e, stufe)
	var s := ("%d" % roundi(w)) if absf(w - roundf(w)) < 0.05 else Sprache.komma("%.1f" % w)
	return Sprache.t(str(e.get("text", ""))).replace("{w}", s)


## Anführer, die es im Brakk-Mode gibt (Brakk, Irrtürmer, Sonde 7).
static func ego_hat(id: String) -> bool:
	return ANFUEHRER_EGO.has(id)


## Ego-Wert des laufenden Anführers (unbekannt = Brakk).
static func ego_af(schluessel: String) -> Variant:
	var d: Dictionary = ANFUEHRER_EGO.get(anfuehrer, ANFUEHRER_EGO["brakk"])
	return d[schluessel]


## Aktion auf einer Taste ("" = nicht belegt).
static func ego_taste(taste: String) -> String:
	return str((ego_af("tasten") as Dictionary).get(taste, ""))

# --- Grafik: Klassisch, Neu (2D) oder HD-2D (Startmenü, 16.11.) -------------------------------
# Neu = Stil der HD-2D-Stilprobe in der 2D-Ansicht: neue Türme mit Upgrade-Stufen, Tech-Mauer, Stellungs-Haltungen,
# Upgrade-Figuren mit Schuss-Animation, Gegner auf Truppen-Pixelgröße umgerechnet, PixelFX-Effekte und Todeseffekte.
# HD-2D = dieselben Bilder in einer 3D-Ansicht wie die Stilprobe (geneigte Kamera, Zoom, Mauerblöcke), siehe hd_ansicht.gd.
# Spielwerte und Regeln bleiben gleich. Die Wahl wird in user://einstellungen.cfg gespeichert.
static var grafik := "hd"   # "klassisch", "neu" (Vogelperspektive) oder "hd" (HD-2D, Standard seit 16.11.)
static var grafik_neu := false     # neue Bilder (bei "neu" und "hd")
static var grafik_hd := false      # 3D-Ansicht
static var vollbild := not OS.has_feature("web")   # Vollbild ([F11] oder Startmenü), gespeichert; 21.11.: im Web aus bis zur Nutzergeste
static var toene := 80              # Kampfgeräusche in Prozent (0 = aus), gespeichert
static var musik := 40              # Musik in Prozent (0 = aus); 16.11.: Grundlautstärke 60 % leiser, gespeichert
static var brakk_hud := "konsole"   # Brakk-HUD am PC – "konsole" (Layout A) oder "haende" (Layout C), gespeichert
static var wand_stil := "tech"     # HD-2D-Mauern: "tech" (Stilprobe), "block" (schlicht) oder "energie" – Taste [M] im Spiel
static var grafik_gefragt := false # Touchgerät – beim ersten Start einmal nach der Grafik gefragt (HD-2D braucht viel WebGL-Speicher)
const EINSTELLUNGEN := "user://einstellungen.cfg"
const SPRACHWAHL_FREI := true   # Sprachwahl im Startmenü auch im Release (Web); im Debug-Build ist sie immer da (sprache.gd)
const NEU := "res://assets/neu/"


static func lade_einstellungen() -> void:
	experimente_aus()   # Startmenü und neue Partie beginnen mit den alten Regeln (30.11.: der Standard kommt beim Partiestart)
	var c := ConfigFile.new()
	var sprache := ""
	if c.load(EINSTELLUNGEN) == OK:
		sprache = str(c.get_value("sprache", "wahl", ""))
		grafik = str(c.get_value("grafik", "modus", "hd"))
		wand_stil = "tech"   # Mauerstil fest Tech-Mauer, die gespeicherte Wahl gilt nicht mehr
		grafik_gefragt = bool(c.get_value("grafik", "touch_gefragt", false))
		karte_gross = bool(c.get_value("karte", "gross", true))
		karte_name = str(c.get_value("karte", "name", "paulland"))
		if not OS.has_feature("web"):   # Web – Vollbild nur per Nutzergeste (Knopf/Taste), nie beim Laden
			vollbild = bool(c.get_value("grafik", "vollbild", true))
		musik = clampi(int(c.get_value("ton", "musik_prozent", 40)), 0, 100)
		toene = clampi(int(c.get_value("ton", "effekte_prozent", 80)), 0, 100)
		brakk_hud = "haende" if str(c.get_value("brakk", "hud", "konsole")) == "haende" else "konsole"
	if OS.get_environment("TD_KARTE") != "":
		karte_gross = OS.get_environment("TD_KARTE") == "gross"   # für Testläufe: normal oder gross
	if OS.get_environment("TD_KARTE_NAME") != "":
		karte_name = OS.get_environment("TD_KARTE_NAME")   # für Testläufe: paulland, felsenpass …
	if OS.get_environment("TD_MODELL") != "":
		lade_modell(OS.get_environment("TD_MODELL"))   # Economy-Modell fürs Balance-Labor (vor der Karte: Startgeld)
	if OS.get_environment("TD_STUFEN") != "":
		stufen_vorgabe = stufen_liste(OS.get_environment("TD_STUFEN"))   # Balance-Labor, Option stufen=
		stufen_vorgabe_gesetzt = true   # auch „keine“ = Stufen v2 aus
	setze_karte(karte_gross)
	# Die große Karte kommt aus karten/<name>.json (Hauptkarte PaulLand); fehlt die Datei, gilt PaulLand.
	if karte_gross and not lade_karte(karte_name):
		lade_karte("paulland")
	if OS.get_environment("TD_GRAFIK") != "":
		grafik = OS.get_environment("TD_GRAFIK")   # für Testläufe: klassisch, neu oder hd
	setze_grafik(grafik)
	var td_sprache := OS.get_environment("TD_SPRACHE")   # für Testläufe: de oder en
	Sprache.setze(td_sprache if td_sprache != "" else Sprache.beim_laden(sprache))


## Vollbild an/aus. Das Bild skaliert mit (stretch canvas_items, Seitenverhältnis bleibt 16:9).
static func setze_vollbild(an: bool) -> void:
	vollbild = an
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if an else DisplayServer.WINDOW_MODE_WINDOWED)
	# Web – Keyboard Lock (nur Chrome/Edge): ein kurzes Esc geht ans Spiel, erst langes Halten verlässt das Vollbild.
	# Nur nach einer Nutzergeste aufrufen (Knopf, Taste, Klick auf „Weiter“ oder „Klicken zum Weiterspielen“) – nie beim Laden.
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (navigator.keyboard && navigator.keyboard.lock) { %s }" % \
			("navigator.keyboard.lock(['Escape']).catch(function(){});" if an else "navigator.keyboard.unlock();"))


static func setze_grafik(modus: String) -> void:
	grafik = modus if modus in ["klassisch", "neu", "hd"] else "klassisch"
	grafik_neu = grafik != "klassisch"
	grafik_hd = grafik == "hd"


static func speichere_einstellungen() -> void:
	var c := ConfigFile.new()
	c.load(EINSTELLUNGEN)
	c.set_value("grafik", "modus", grafik)
	c.set_value("grafik", "wand", wand_stil)
	c.set_value("grafik", "touch_gefragt", grafik_gefragt)
	c.set_value("karte", "gross", karte_gross)
	c.set_value("karte", "name", karte_name)
	c.set_value("grafik", "vollbild", vollbild)
	c.set_value("ton", "musik_prozent", musik)
	c.set_value("ton", "effekte_prozent", toene)
	c.set_value("brakk", "hud", brakk_hud)
	if Sprache.sichtbar():   # sonst bliebe ein „de“ stehen und die erste Wahl nach der Freigabe ginge verloren
		c.set_value("sprache", "wahl", Sprache.wahl)
	c.save(EINSTELLUNGEN)


## Stellt alle größenabhängigen Felder auf die normale (20×10) oder große (28×14) Karte.
## Groß: dieselbe Anordnung, Zeilen ×13/9 gestreckt (HQ in der Mitte der Zone), Bereiche und Basis nach rechts mitgewachsen.
static func setze_karte(gross: bool) -> void:
	karte_gross = gross
	GELAENDE = {}   # Gelände und vorgebaute Mauern kommen nur aus einer Karten-Datei (lade_karte)
	BODEN = {}
	MAUERN = []
	MAUERN_FEST = []
	KARTE_BASIS_FEST = false
	KARTE_CP_FEST = false
	_setze_regeln({})   # Standardregeln (Budget, Leben, 20 Runden), keine eigenen Wellen, nichts vorgebaut
	if not gross:
		SPALTEN = 20
		ZEILEN = 10
		KARTE_FAKTOR = 1.0
		START_ZELLE = Vector2i(0, 4)
		ANGRIFFS_ZELLE = Vector2i(1, 4)
		ZONENBAUTEN = _zonenbauten([2, 7, 7, 2, 2, 5, 7])
		SCHLEUDER_PLAETZE = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 6), Vector2i(1, 7), Vector2i(1, 8), Vector2i(1, 9)]
		AUSGAENGE = {"": Vector2i(0, 4), "oben": Vector2i(1, 1), "unten": Vector2i(1, 8)}
		BASIS_ZELLE = Vector2i(18, 5)   # Basis 3×2 Felder, darum eine Spalte nach innen (vorher 19)
		CHECKPOINT_BEREICHE = [Rect2i(4, 1, 7, 8), Rect2i(8, 1, 8, 8)]
		CHECKPOINTS = [Vector2i(6, 4), Vector2i(13, 5)]
		return
	SPALTEN = 28
	ZEILEN = 14
	KARTE_FAKTOR = 27.0 / 19.0
	START_ZELLE = Vector2i(0, 6)
	ANGRIFFS_ZELLE = Vector2i(1, 6)
	ZONENBAUTEN = _zonenbauten([3, 10, 10, 3, 3, 7, 10])
	SCHLEUDER_PLAETZE = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4),
		Vector2i(1, 9), Vector2i(1, 10), Vector2i(1, 11), Vector2i(1, 12), Vector2i(1, 13)]
	AUSGAENGE = {"": Vector2i(0, 6), "oben": Vector2i(1, 1), "unten": Vector2i(1, 12)}
	BASIS_ZELLE = Vector2i(26, 7)
	CHECKPOINT_BEREICHE = [Rect2i(6, 1, 9, 12), Rect2i(12, 1, 11, 12)]   # größer und überlappend
	CHECKPOINTS = [Vector2i(8, 6), Vector2i(18, 7)]


## Zonenbauten mit den Zeilen `zeilen` (Reihenfolge wie in der Liste oben, Spalten und Wellen bleiben).
## Karten als Daten. Eine Karte = karten/<name>.json mit Größe, HQ, Zonenbauten, Schleuderplätzen, Ausgängen
## (Phantom-Modus), Basis, Checkpoint-Bereichen, Gelände (Fels, Wasser) und vorgebauten Erdwällen.
## „paulland“ ist die Hauptkarte (dieselben Werte wie setze_karte(true)); nur auf ihr gibt es Phantome und Rangliste.
const KARTEN: Array[String] = ["paulland", "felsenpass"]
## mitgelieferte Szenarien (karten/<name>.json) – Spielen → Szenarien, im Editor „Neu aus Vorlage“.
## Zählen nicht für Rangliste und Phantome (wie jede Karte außer PaulLand).
const SZENARIEN: Array[String] = ["szenario_belagert", "szenario_zange", "szenario_alarmstart", "szenario_letzter_posten", "szenario_rueckeroberung"]
static var karte_name := "paulland"
static var KARTE_TITEL := "PaulLand"   # sprache: fest
static var KARTE_BASIS_FEST := false        # Basis immer auf BASIS_ZELLE statt zufällig
static var KARTE_CP_FEST := false           # Checkpoints immer auf CHECKPOINTS statt zufällig
static var GELAENDE: Dictionary = {}        # Feld -> "fels" (versperrt Weg, Bauen und Sicht) / "wasser" (Weg und Bauen)
static var MAUERN: Array[Vector2i] = []     # vorgebaute Erdwälle: ausbaubar, nicht abreißbar
## Eingänge (Karten-Datei „eingaenge“, 0–2 Randfelder, auch oben/unten/rechts): Gegner kommen nur dort heraus und
## teilen sich auf. Leer = wie bisher verteilt aus der ganzen Zone (PaulLand). Ein eingenommener Checkpoint geht weiter vor.
const EINGAENGE_MAX: int = 2
static var EINGAENGE: Array[Vector2i] = []
## zweite Gegnerzone (Rechteck in Feldern, leer = keine) und ihre Ausgänge. Aus ihr kommt je Trupp
## die zweite Hälfte; sie läuft nur über Checkpoint 2, die Hälfte aus der linken Zone nur über Checkpoint 1.
static var ZONE2 := Rect2i()
static var ZONE2_AUSGAENGE: Array[Vector2i] = []
static var MAUERN_FEST: Array[Vector2i] = []   # fertige Mauer für die Herausforderung „Mauern fest“

## Gelände mit Wirkung – begehbar, aber mit Regeln (nur auf eigenen Karten aus dem Szenario-Editor).
## In der Karten-Datei je Art eine Liste von Feldern (Schlüssel wie in BODEN_ARTEN). Gilt auch für Brakk (18.11.).
const BODEN_ARTEN: Array[String] = ["anhoehe", "sumpf", "bruecke", "ruine", "wald", "erz", "eis", "minen"]
const BODEN_NAMEN := {"anhoehe": "Anhöhe", "sumpf": "Sumpf", "bruecke": "Brücke", "ruine": "Ruine", "wald": "Wald", "erz": "Erzader", "eis": "Eis", "minen": "Minenfeld"}
const BODEN_UNBEBAUBAR: Array[String] = ["sumpf", "bruecke", "wald", "minen"]   # dort steht nichts; auf der Ruine nur Erdwälle
const ANHOEHE_BONUS: float = 1.0      # Anhöhe: +Reichweite (Felder) für Truppen, Stellungen, Türme und Gegner darauf (nicht Batterien)
const SUMPF_TEMPO: float = 0.7        # Sumpf: Tempo für Gegner und eigene Truppen ...
const SUMPF_MIN_TEMPO: float = 0.45   # ... zusammen mit Frost/Plasmagel nie unter diesen Anteil (schon Langsameres bleibt)
const RUINE_DECKUNG: float = 0.25     # Ruine: so viel weniger Schaden von Fernkämpfern (Battlesphäre, Schleuder, Laser)
const RUINE_KOSTEN_WALL: int = 5      # Ruine: ein Erdwall darauf kostet nur so viel (die Mauer steht schon halb)
const WALD_SICHT: float = 2.0         # Wald: versperrt die Sicht wie Fels; Truppen darin sieht eine Battlesphäre erst so nah (Felder)
const ERZ_BONUS: int = 10             # Erzader: eine Fabrik oder ein Turm darauf bringt so viel Budget je Runde
const EIS_TEMPO: float = 1.25         # Eis: Gegner und eigene Truppen rutschen schneller
const MINE_SCHADEN: float = 40.0      # Minenfeld: der erste Gegner darauf nimmt einmal so viel Schaden; zur nächsten Runde liegt die Mine wieder
static var BODEN: Dictionary = {}     # Feld -> Art aus BODEN_ARTEN


## Herausforderungen (Startmenü → Herausforderungen). Zählen nicht für Rangliste und Phantome.
## [Schlüssel, Name, Beschreibung] – "" = keine. Die gewählte steht in `herausforderung` (nicht gespeichert).
const HERAUSFORDERUNGEN: Array = [
	["", "keine", "normale Regeln"],
	["keine_fabriken", "Keine Fabriken", "Nur Türme, Batterien und Brakk – alles ab Runde 1, die Gratis-Erdwälle sofort."],
	["doppelt", "Doppelte Gegner, doppeltes Geld", "Jeder Trupp kommt zweimal; Prämien und Rundenbonus doppelt."],
	["mauern_fest", "Mauern fest", "Die Karte bringt eine fertige Mauer mit: keine Erdwälle bauen oder abreißen, nur darauf ausbauen."],
	["elitewellen", "Elitewellen", "Zwei Akte ab Runde 11 mit je einer Elite-Gegnerart: verstärkte Truppen, Zusatztrupps und am Aktende ein Boss. Kommt ein Boss durch, ist die Partie verloren."],
]
static var herausforderung := ""


# --- 9.12. (Paul): Elitewellen (scripts/elitewellen.gd, Entwurf claude/Elitewellen-Entwurf-04-12.md) ---------------------
## Zwei Akte: R11–14, 15–18 (12.12., Paul: Akte 1 und 2 gestrichen – keine Elite vor einer stehenden Basis), Boss in der letzten Runde jedes Akts. Die feste Welle bleibt, der Akt legt sich
## darüber (Special für alle des Typs, Zusatztrupps obendrauf, Boss). Alle Zahlen Platzhalter („Spice zuerst“).
const ELITE_AKT_START: Array[int] = [11, 15]
const ELITE_AKT_LAENGE: int = 4
## Frühere Akt-Lagen (R3, 7, 11, 15): Stufe 1–4 einer Runde – bestimmt Pool und Stärke (Zusatztrupps, Salven, Boss-Beute,
## Drohnenwurf) wie vorher, auch im Phantom-Modus. ELITE_POOLS bleibt je Stufe.
const ELITE_STUFEN_START: Array[int] = [3, 7, 11, 15]
## Pools je Akt (ohne Wiederholung in einer Partie). Leere Pools = alle noch freien Typen.
const ELITE_POOLS: Array = [
	["hund", "fahne", "sphaere", "sprenger"],
	["schild", "sani", "rauch", "sprenger", "fahne"],
	["schild", "sani", "rauch", "belagerung", "hund"],
	["schwarm", "belagerung", "sphaere", "hund"],
]
## Gebaute Akte (die übrigen kommen mit E2–E4; bis dahin zieht der Randomizer nur aus diesen).
static var ELITE_GEBAUT: Array[String] = ["hund", "schild", "sprenger", "sani", "sphaere", "fahne", "rauch", "belagerung", "schwarm"]   # E1: Hund; E2: Schild, Sprenger, Sani; E3: Sphäre, Fahne, Rauchwerfer; E4: Belagerung, Schwarm
const ELITE_AKTE := {
	"hund": {"name": "Rudel", "special": "galopp", "special_name": "Galopplauf",
		"special_text": "Hunde springen bis zu dreimal über Erdwälle.",
		"special_kurz": "Hunde springen über Erdwälle.", "boss_kurz": "Ruft laufend neue Hunde.",
		"boss": "Spawner-Hund", "boss_text": "Ein riesiger Hund ruft unablässig neue Hunde herbei, bis er fällt. Als einziger Boss bleibt er an Bodentruppen hängen; sein Biss trifft alles um ihn.",
		"boss_start": 0.0},
	# E2 (9.12.)
	"schild": {"name": "Schildwall", "special": "rammbock_l", "special_name": "Rammbock", "special_text": "Jeder Schildträger stößt einmal die Bodentruppen vor sich ein Feld zurück (Stellungen bleiben).",
		"special_kurz": "Schildträger stoßen Truppen zurück.", "boss_kurz": "Stößt alles vor sich weg.",
		"boss": "Wall", "boss_text": "Ein riesiger Schildträger mit Frontschild und schwerer Panzerung. Läuft an Bodentruppen vorbei; alle 12 s ein Sturmstoß: alles am Boden um ihn fliegt zurück, die Hunde dahinter sprinten.", "boss_start": 0.0},
	"sprenger": {"name": "Pioniere", "special": "pionier", "special_name": "Pionier", "special_text": "Sprenger überleben ihre Ladung (drei je Pionier); eine an einer Fabrik legt sie lahm. Ab Runde 2 wirft die Stein-Schleuder weiter auf Fabriken.",
		"special_kurz": "Sprenger überleben ihre Ladung.", "boss_kurz": "Sprengt Wälle auf seinem Weg.",
		"boss": "Bohrmeister", "boss_text": "Kommt zur Rundenmitte und sprengt alle 6 s die Wälle auf seinem Weg, auch gepanzerte, zwei Felder tief. Die Trümmer halten deine Truppen 10 s auf.", "boss_start": 45.0, "boss_mitte": true},
	"sani": {"name": "Lazarett", "special": "feldarzt", "special_name": "Feldarzt", "special_text": "Sanitäter heilen auf 4 Felder und tragen einen kleinen Schild, der sich nach 6 s ohne Treffer erneuert.",
		"special_kurz": "Sanitäter heilen weiter und tragen einen Schild.", "boss_kurz": "Heilt und holt Gefallene zurück.",
		"boss": "Chefarzt", "boss_text": "Kommt zur Rundenmitte: heilt alle 10 s die Gegner um sich und holt alle 20 s die letzten drei Gefallenen zurück – die vor ihm zuerst.", "boss_start": 45.0, "boss_mitte": true},
	# E3 (9.12.)
	"sphaere": {"name": "Feuerlinie", "special": "splitter", "special_name": "Splitterschuss", "special_text": "Treffer der Battlesphären auf Bodentruppen streifen alles im Umkreis; gegen Stellungen bleibt es ein Einzeltreffer.",
		"special_kurz": "Sphären-Treffer streuen auf Bodentruppen.", "boss_kurz": "Schießt nur auf Gebäude.",
		"boss": "Belagerer", "boss_text": "Eine riesige Battlesphäre hinter zwei Schildträgern: schießt nur auf Gebäude (Reichweite 5), ihre Splitter treffen die Gebäude daneben. Alle 15 s markiert sie ein Ziel – 3 s später schlagen alle Sphären dort ein.", "boss_start": 0.0},
	"fahne": {"name": "Rausch", "special": "banner", "special_name": "Kriegsbanner", "special_text": "Beim ersten Kontakt pflanzt der Fahnenträger sein Banner: 6 s laufen und schlagen die Gegner im Umkreis 3 schneller.",
		"special_kurz": "Fahnenträger pflanzen Banner: Gegner dort schneller.", "boss_kurz": "Gegner in seiner Nähe laufen schneller.",
		"boss": "Bannerträger", "boss_text": "Großbanner: alle Gegner um ihn sind schneller, alle 12 s ein Schlachtruf mit doppeltem Tempo. Erreicht er einen Checkpoint, fällt der sofort.", "boss_start": 4.0},
	"rauch": {"name": "Granaten", "special": "granaten", "special_name": "Granatgürtel", "special_text": "Jeder Rauchwerfer trägt eine Sorte: Rauch (grau), Gas (grün), Kleber (gelb), Schall (violett) oder Aufputsch (rot).",
		"special_kurz": "Rauchwerfer werfen fünf Granatsorten.", "boss_kurz": "Wirft Granaten im Dauerfeuer, dazu EMP.",
		"boss": "Grenadier", "boss_text": "Wirft alle 2,5 s eine Granate, alle Sorten im Wechsel, Reichweite 7. Alle 15 s eine EMP-Granate: Türme in der Fläche schweigen 3 s, Fabriken stehen 3 s.", "boss_start": 0.0},
	# E4 (9.12.)
	"belagerung": {"name": "Wallsturm", "special": "kapern", "special_name": "Kaperturm", "special_text": "Legen Myr-Drohnen einen Turm lahm, kapern sie ihn 8 s: er schießt kupfern auf deine Truppen (einmal je Turm und Runde).",
		"special_kurz": "Drohnen kapern lahmgelegte Türme.", "boss_kurz": "Dockt an jedem Wall an, setzt Drohnen ab.",
		"boss": "Festung", "boss_text": "Ein gepanzerter Riese, sehr langsam: dockt an jedem Wallstück mit Stellung oder Turm an und setzt sechs Drohnen ab, solange er lebt alle 20 s zwei weitere. Läuft an Bodentruppen vorbei und schlägt im Vorbeigehen nach denen in seiner Nähe.", "boss_start": 0.0},
	"schwarm": {"name": "Zerfall", "special": "drohnenwurf", "special_name": "Drohnenwurf", "special_text": "Stirbt ein Schwarmgeist, schleudert er seine Drohnen bis 3 Felder weit, auch über Wälle; die Landepunkte blinken kurz vorher.",
		"special_kurz": "Schwarmgeister schleudern Drohnen beim Tod.", "boss_kurz": "Wirft Drohnen, zerfällt zweimal.",
		"boss": "Schwarmmutter", "boss_text": "Wirft alle 15 s zwei Drohnen. Stirbt sie, fliegen sechs Drohnen nach hinten, und jede zerfällt noch einmal in zwei kleine (ohne Beute).", "boss_start": 0.0},
}
## Zusatztrupps je Akt-Runde: so viele Gegner mehr je Akt-Position (1–4).
const ELITE_ZUSATZ_JE_AKT: int = 1
## Boss
const ELITE_BOSS_LEBEN := {"hund": 30.0, "schild": 10.0, "sprenger": 28.0, "sani": 16.0, "sphaere": 11.0, "fahne": 8.0, "rauch": 15.0, "belagerung": 6.0, "schwarm": 7.0}          # × Grundleben des Typs (vor Rundenfaktor)
const ELITE_BOSS_PANZER := {"hund": 3.0, "schild": 6.0, "sprenger": 4.0, "sani": 3.0, "sphaere": 3.0, "fahne": 2.0, "rauch": 3.0, "belagerung": 6.0, "schwarm": 4.0}
## × Tempo des Typs. Bosse laufen an Truppen vorbei (ELITE_BOSS_KAEMPFT): die Schweren (Festung, Wall, Schwarmmutter) sind
## deshalb am langsamsten, Läufer (Bannerträger, Bohrmeister, Spawner-Hund) mit 0,9 Felder/s am flinksten.
const ELITE_BOSS_TEMPO := {"hund": 0.5, "schild": 0.65, "sprenger": 0.6, "sani": 0.9, "sphaere": 0.6, "fahne": 0.39, "rauch": 0.8, "belagerung": 0.6, "schwarm": 0.8}
const ELITE_BOSS_RAUSCH_MAX := 1.25   # Elite-Bosse: Rausch-Effekte (Banner, Aufputsch, Sprint) höchstens so schnell
const ELITE_BOSS_CC := 0.5   # Elite-Bosse: Betäubung, Halten, Rückwärts-Stören und Kaliber-Rückstoß wirken nur so stark (Frost/Schleim voll)
## Bleibt der Boss an Bodentruppen hängen und kämpft? Sonst läuft er an ihnen vorbei und wirkt nur über seine Fähigkeit
## (Wälle versperren weiter). Gilt auch für die Boss-Karte im Phantom-Angriff.
const ELITE_BOSS_KAEMPFT := {"hund": true, "schild": false, "sprenger": false, "sani": false, "sphaere": false, "fahne": false, "rauch": false, "belagerung": false, "schwarm": false}
const ELITE_BOSS_HELDEN := {"sprenger": 0.22}   # alle anderen ELITE_BOSS_HELDEN_SONST; der Bohrmeister läuft durch die gesprengten Wälle fast gerade zum HQ. 19.12. Paul
const ELITE_BOSS_HELDEN_SONST := 0.7   # Elitewellen: Boss-Leben passend zu den schwächeren Helden (nicht die Boss-Karte im Phantom-Modus). 19.12. Paul
## Geleit jedes Bosses (elitewellen.gd): läuft als Schildfront mit ihm. 19.12. Paul
const ELITE_BOSS_GELEIT := {"hund": ["schild", "sani"], "schild": ["hund", "hund", "sani"],
	"sprenger": ["schild"], "sani": ["schild", "hund", "hund"], "sphaere": ["schild", "schild"],
	"fahne": ["hund", "hund", "hund"], "rauch": ["schild", "sphaere"],
	"belagerung": ["sphaere", "sani"], "schwarm": ["schild", "sani"]}
const ELITE_BOSS_GROESSE: float = 1.75
const ELITE_BOSS_BEUTE_ANTEIL: float = 0.25        # Beute des Bosses = so viel der Prämien der festen Welle

# --- 11.12. Phantom-Eliten (Phantom-Angriff: Elite-Akt per Draft, Boss-Karte; scripts/phantom.gd, elitewellen.gd) ---------
## Zwei Akte im Phantom-Modus (Länge ELITE_AKT_LAENGE, Boss-Karte in der letzten Runde). Angebote aus den Pools der
## Elitewellen-Akte 3 und 4 (nur ELITE_GEBAUT), kein Typ zweimal im Lauf.
const PHANTOM_ELITE_AKTE: Array[int] = [11, 15]
const PHANTOM_ELITE_POOLS: Array[int] = [2, 3]    # Index in ELITE_POOLS je Phantom-Akt
## Preis je Einheit des gewählten Typs während seines Akts (statt des Grundpreises). Das Budget rechnet weiter mit Grundpreisen.
const PHANTOM_ELITE_PREIS := {"hund": 20, "sprenger": 90, "sani": 75, "rauch": 75, "sphaere": 50, "fahne": 100, "schild": 90, "schwarm": 145, "belagerung": 225}
const PHANTOM_BOSS_ANTEIL: float = 0.35           # Boss-Karte kostet so viel vom Budget der Runde (auf 5 gerundet)
const PHANTOM_BOSS_LEBEN: int = 10                # kommt der Boss durch, kostet das so viele Leben (statt 1)
## Hund
const GALOPP_SPRUENGE: int = 3
const GALOPP_DUCKEN: float = 0.45
const GALOPP_FLUG: float = 0.45
const GALOPP_ABKLING: float = 2.5
const SPAWNER_TAKT: float = 4.0                    # Spawner-Hund: alle so viele Sekunden …
const SPAWNER_MAX_LEBEND: int = 10   # höchstens so viele gerufene Hunde leben zugleich
const SPAWNER_ANZAHL: int = 2                      # … so viele Hunde (ohne Beute)
const SPAWNER_BISS_SCHADEN: float = 24.0
const SPAWNER_BISS_RADIUS: float = 1.0             # Felder: der Biss trifft alle Bodentruppen hier
const SPAWNER_BISS_ABKLING: float = 1.8
const SPAWNER_BISS_ANSAGE: float = 0.4
const KATAPULT_SALVE_ERST: float = 12.0            # Hunde-Akt V3: erste Salve nach so vielen Sekunden …
# E2 (9.12.): Schild, Sprenger, Sani
const RAMMBOCK_L_STOSS: float = 1.0               # Schild-Akt: Rammbock light stößt ein Feld (die Myriaden-Elite zwei)
const WALL_STOSS_TAKT: float = 12.0               # Boss Wall: Sturmstoß alle so viele Sekunden …
const WALL_STOSS_ANSAGE: float = 1.0              # … mit so langer Ansage …
const WALL_STOSS_WEIT: float = 2.0                # … alles am Boden in so vielen Feldern …
const WALL_STOSS_WEG: float = 2.0                 # … fliegt so weit zurück
const WALL_SPRINT_WEIT: float = 4.0               # Hunde in diesem Umkreis sprinten …
const WALL_SPRINT_SEK: float = 2.5
const WALL_SPRINT_TEMPO: float = 1.6
const PIONIER_LADUNGEN: int = 3
const PIONIER_ZUENDUNG: float = 2.0               # Zündschnur am Wall …
const PIONIER_ZUENDUNG_FABRIK: float = 4.0        # … an einer Fabrik
const PIONIER_RUECKZUG: float = 2.0               # Felder zurück nach der Ladung
const PIONIER_ABKLING: float = 8.0
const PIONIER_FABRIK_WEIT: float = 3.0            # eine Fabrik so nah an ihm: die nimmt er (höchstens eine je Pionier)
const STEIN_FABRIK_PLUS: float = 3.0              # Sprenger-Akt ab V2 und Boss-Runde: Stein-Schleuder reicht so viel weiter auf Fabriken …
const STEIN_FABRIK_ANSAGE: float = 2.0            # … und markiert das Landefeld so lange vorher
const BOHR_TAKT: float = 6.0
const BOHR_ANSAGE: float = 1.0
const BOHR_TIEFE: int = 2
const TRUEMMER_SEK: float = 10.0
const TRUEMMER_TEMPO: float = 0.35                # eigene Truppen auf Trümmern
const FELDARZT_WEIT: float = 4.0
const FELDARZT_SCHILD: float = 40.0
const FELDARZT_ERNEUERN: float = 6.0
const CHEFARZT_LAZARETT_TAKT: float = 10.0
const CHEFARZT_BELEBEN_TAKT: float = 20.0
const CHEFARZT_BELEBEN_ANZAHL: int = 3
const CHEFARZT_BELEBEN_ANSAGE: float = 1.5
const CHEFARZT_BELEBEN_WEIT: float = 6.0
# E3 (9.12.): Sphäre, Fahne, Rauchwerfer
const SPLITTER_RADIUS: float = 0.8                # Felder um die getroffene Bodentruppe …
const SPLITTER_ANTEIL: float = 0.5                # … so viel des Treffers für die anderen
const BELAGERER_WEIT: float = 5.0
const BELAGERER_MARKE_TAKT: float = 15.0
const BELAGERER_MARKE_ANSAGE: float = 3.0
const BELAGERER_EINSCHLAG: float = 40.0           # je lebender Sphäre beim Einschlag auf der Marke
const BANNER_WEIT: float = 3.0
const BANNER_SEK: float = 6.0
const BANNER_PLUS: float = 0.3                    # +30 % Lauf- und Angriffstempo
const BANNER_HALT: float = 1.0
const TEMPO_DECKEL: float = 2.0                   # Rausch (Banner, Schlachtruf, Sprint, Aufputsch) höchstens × so schnell wie die Art
const AURA_WEIT: float = 4.0                      # Bannerträger
const AURA_PLUS: float = 0.2
const SCHLACHTRUF_TAKT: float = 12.0
const SCHLACHTRUF_ANSAGE: float = 1.0
const SCHLACHTRUF_SEK: float = 4.0
const SCHLACHTRUF_MAL: float = 2.0
const GRANATE_RADIUS: float = 1.2
const GRANATE_SEK: float = 5.0
const ELITE_GRANATE_ABKLING: float = 6.0          # Rauchwerfer-Elite mit Granatgürtel: höchstens so lange zwischen zwei Würfen (vorher 9 s) …
const ELITE_GRANATE_WEITE: float = 6.5            # … und mindestens so weit (Felder; vorher 5)
const GRANATE_ANSAGE: float = 0.7                 # Landefeld so lange vorher in der Farbe der Sorte
const GRANATE_FARBEN := {"rauch": Color(0.75, 0.75, 0.78), "gas": Color(0.35, 0.95, 0.35), "kleber": Color(1.0, 0.85, 0.2), "schall": Color(0.7, 0.4, 1.0), "aufputsch": Color(1.0, 0.3, 0.3), "emp": Color(0.35, 0.7, 1.0)}
const GAS_DPS: float = 6.0
const KLEBER_SEK: float = 3.0
const SCHALL_TAKT: float = 0.75                   # Verteidiger im Schall feuern so viel so oft …
const SCHALL_SCHADEN: float = 0.85                # … und treffen so stark
const AUFPUTSCH_TEMPO: float = 1.25
const AUFPUTSCH_SCHADEN: float = 1.15
const GRENADIER_WEIT: float = 7.0
const GRENADIER_TAKT: float = 2.5
const GRENADIER_RADIUS: float = 1.0               # höchstens 2×2 Felder
const EMP_TAKT: float = 15.0
const EMP_ANSAGE: float = 1.5
const EMP_SEK: float = 3.0
const EMP_RADIUS: float = 1.5
# E4 (9.12.): Belagerung, Schwarm
const KAPER_SEK: float = 8.0
const KAPER_TAKT: float = 1.0
const KAPER_SCHADEN: float = 0.6                  # × Schaden des Turms
const FESTUNG_DOCK_SEK: float = 2.0
const FESTUNG_DOCK_DROHNEN: int = 6
const FESTUNG_NACH_TAKT: float = 20.0
const FESTUNG_NACH_DROHNEN: int = 2
const FESTUNG_SCHLAG_WEIT: float = 1.2
const FESTUNG_SCHLAG_ANSAGE: float = 1.0
const FESTUNG_SCHLAG_SCHADEN: float = 30.0
const FESTUNG_SCHLAG_TAKT: float = 4.0
const DROHNENWURF_WEIT: float = 3.0
const DROHNENWURF_ANZAHL: int = 5                 # so viele Drohnen wirft ein Schwarmgeist beim Tod (Special; vorher 3) …
const DROHNENWURF_AKT4: int = 6                   # … im vierten Akt so viele
const ELITE_SCHWARM_LEBEN: float = 1.25           # Schwarmgeister im Schwarm-Akt (Special) haben so viel mehr Leben
const DROHNENWURF_ANSAGE: float = 0.5
const MUTTER_PULS_TAKT: float = 15.0
const MUTTER_PULS: int = 2
const MUTTER_TOD: int = 6
const MUTTER_TEILT: int = 2
const KLEIN_LEBEN: float = 0.5
const KATAPULT_SALVE_SPAET: float = 45.0           # … die zweite bei Einnahme eines Checkpoints, sonst spätestens hier


static func herausforderung_name(schluessel: String) -> String:
	for h: Array in HERAUSFORDERUNGEN:
		if h[0] == schluessel:
			return Sprache.t(str(h[1]))
	return schluessel


static func herausforderung_text(schluessel: String) -> String:
	for h: Array in HERAUSFORDERUNGEN:
		if h[0] == schluessel:
			return Sprache.t(str(h[2]))
	return ""


## liegt das Feld in der zweiten Gegnerzone?
static func in_zone2(z: Vector2i) -> bool:
	return ZONE2.size != Vector2i.ZERO and ZONE2.has_point(z)


static func ist_hauptkarte() -> bool:
	return karte_gross and karte_name == "paulland"


## Eigene Karten aus dem Szenario-Editor liegen in user://karten/<name>.json (Name beginnt mit "eigen_",
## damit er nie mit einer mitgelieferten Karte zusammenfällt).
const EIGENE_KARTEN := "user://karten/"
static var KARTE_REGELN: Dictionary = {}    # Regelpaket der Karte (siehe _setze_regeln); leer = Standard
static var KARTE_WELLEN: Dictionary = {}    # eigene Wellen: Runde (int) -> Trupps im Format von WELLEN
## Wellen eines Szenarios aus dem Wellenpool: Runde (int) -> {"plan": Nummer in WELLEN, "name", "ansage",
## "leben" (Leben-Faktor)}. Die Gegner kommen dann wie im normalen Spiel (verteilt), nicht geschlossen wie bei eigenen Wellen.
static var KARTE_PLAN_WELLEN: Dictionary = {}
static var KARTE_STAND: Dictionary = {}     # vorgebaute Türme/Fabriken im Format von Phantom._stand (leer = nichts)


static func karten_daten(name: String) -> Dictionary:
	if name == ORDER24_KARTE_NAME:
		return BrakkGebiete.karte_daten()   # E (26.11.): Befehl 24 – eigene große Karte, im Code (brakk_gebiete.gd)
	var pfad := "res://karten/%s.json" % name
	if not FileAccess.file_exists(pfad):
		pfad = EIGENE_KARTEN + name + ".json"
	if not FileAccess.file_exists(pfad):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	if d is Dictionary and karte_gueltig(d) == "":
		return d
	return {}


static func ist_eigene_karte(name: String) -> bool:
	return not KARTEN.has(name) and FileAccess.file_exists(EIGENE_KARTEN + name + ".json")


## Namen aller eigenen Karten (ohne Endung), alphabetisch.
static func eigene_karten() -> Array[String]:
	var aus: Array[String] = []
	var d := DirAccess.open(EIGENE_KARTEN)
	if d == null:
		return aus
	for f in d.get_files():
		if f.ends_with(".json"):
			aus.append(f.get_basename())
	aus.sort()
	return aus


## Prüft, ob ein Wörterbuch eine ladbare Karte ist ("" = ja, sonst der Grund). Für Import und eigene Dateien.
static func karte_gueltig(k: Dictionary) -> String:
	for s: String in ["spalten", "zeilen", "hq", "angriff", "zonenbauten_zeilen", "schleuder_plaetze", "ausgaenge", "basis", "checkpoint_bereiche", "checkpoints"]:
		if not k.has(s):
			return Sprache.t("Es fehlt „%s“.") % s
	if not (k["spalten"] is float or k["spalten"] is int) or not (k["zeilen"] is float or k["zeilen"] is int):
		return Sprache.t("Größe ist keine Zahl.")
	var sp := int(k["spalten"])
	var ze := int(k["zeilen"])
	if sp < 12 or sp > 60 or ze < 6 or ze > 30:
		return Sprache.t("Größe %d×%d geht nicht.") % [sp, ze]
	if not (k["zonenbauten_zeilen"] is Array) or (k["zonenbauten_zeilen"] as Array).size() != 7:
		return Sprache.t("Zonenbauten passen nicht.")
	if not (k["ausgaenge"] is Dictionary) or not (k["ausgaenge"] as Dictionary).has_all(["mitte", "oben", "unten"]):
		return Sprache.t("Ausgänge passen nicht.")
	if not (k["checkpoints"] is Array) or (k["checkpoints"] as Array).size() != 2 or not (k["checkpoint_bereiche"] is Array) or (k["checkpoint_bereiche"] as Array).size() != 2:
		return Sprache.t("Es braucht genau zwei Checkpoints.")
	for liste: String in ["schleuder_plaetze", "checkpoints", "fels", "wasser", "mauern", "mauern_fest"] + BODEN_ARTEN:
		if not k.has(liste):
			continue
		if not (k[liste] is Array):
			return Sprache.t("„%s“ ist keine Liste.") % liste
		for p: Variant in k[liste]:
			if not (p is Array) or (p as Array).size() < 2:
				return Sprache.t("„%s“ enthält ein ungültiges Feld.") % liste
	for r: Variant in k["checkpoint_bereiche"]:
		if not (r is Array) or (r as Array).size() != 4:
			return Sprache.t("Checkpoint-Bereich ungültig.")
	var rg: Variant = k.get("regeln", {})
	if not (rg is Dictionary):
		return Sprache.t("Regeln ungültig.")
	if (rg as Dictionary).has("mods") and not ((rg as Dictionary)["mods"] is Dictionary):
		return Sprache.t("Werte-Mods ungültig.")
	return ""


static func lade_karte(name: String) -> bool:
	var k := karten_daten(name)
	if k.is_empty():
		return false
	uebernimm_karte(name, k)
	return true


## Stellt alle Kartenwerte aus einem Karten-Wörterbuch ein (Datei oder Entwurf im Szenario-Editor).
static func uebernimm_karte(name: String, k: Dictionary) -> void:
	karte_name = name
	KARTE_TITEL = str(k.get("name", name))
	SPALTEN = int(k["spalten"])
	ZEILEN = int(k["zeilen"])
	KARTE_FAKTOR = (SPALTEN - 1) / 19.0
	START_ZELLE = _feld(k["hq"])
	ANGRIFFS_ZELLE = _feld(k["angriff"])
	_setze_regeln(k)   # vor den Zonenbauten: die Laser stehen in der letzten Runde
	ZONENBAUTEN = _zonenbauten(k["zonenbauten_zeilen"])
	SCHLEUDER_PLAETZE = _felder(k["schleuder_plaetze"])
	var a: Dictionary = k["ausgaenge"]
	AUSGAENGE = {"": _feld(a["mitte"]), "oben": _feld(a["oben"]), "unten": _feld(a["unten"])}
	BASIS_ZELLE = _feld(k["basis"])
	KARTE_BASIS_FEST = bool(k.get("basis_fest", false))
	var bereiche: Array[Rect2i] = []
	for r: Array in k["checkpoint_bereiche"]:
		bereiche.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	CHECKPOINT_BEREICHE = bereiche
	CHECKPOINTS = _felder(k["checkpoints"])
	KARTE_CP_FEST = bool(k.get("checkpoints_fest", false))
	GELAENDE = {}
	for art: String in ["fels", "wasser"]:
		for z: Vector2i in _felder(k.get(art, [])):
			GELAENDE[z] = art
	EINGAENGE = _felder(k.get("eingaenge", []))   # Eingänge der Gegner (leer = aus der ganzen Zone wie bisher)
	ZONE2 = Rect2i()
	ZONE2_AUSGAENGE = []
	var z2: Variant = k.get("zone2", {})
	if z2 is Dictionary and ((z2 as Dictionary).get("rechteck", []) as Array).size() == 4:
		var r: Array = (z2 as Dictionary)["rechteck"]
		ZONE2 = Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))   # zweite Gegnerzone
		ZONE2_AUSGAENGE = _felder((z2 as Dictionary).get("ausgaenge", []))
		if ZONE2_AUSGAENGE.is_empty():
			ZONE2_AUSGAENGE = [ZONE2.position]
	MAUERN = _felder(k.get("mauern", []))
	MAUERN_FEST = _felder(k.get("mauern_fest", []))
	BODEN = {}
	for art: String in BODEN_ARTEN:
		for z: Vector2i in _felder(k.get(art, [])):
			if not GELAENDE.has(z):
				BODEN[z] = art


## Regelpaket einer Karte (Szenario-Editor). `k` = ganze Karte; fehlt "regeln", gilt alles wie gewohnt.
## regeln: {"start_budget", "start_leben", "runden" (10/15/20), "bauten" {Name: false = gesperrt}, "herausforderung", "einfuehrung"}
## wellen: {"<Runde>": [Trupps wie in WELLEN]}, stand: vorgebaute Türme/Fabriken im Format von Phantom._stand.
static func _setze_regeln(k: Dictionary) -> void:
	var r: Variant = k.get("regeln", {})
	KARTE_REGELN = (r as Dictionary).duplicate(true) if r is Dictionary else {}
	START_BUDGET = clampi(int(KARTE_REGELN.get("start_budget", STANDARD_BUDGET)), 0, 99999)
	START_LEBEN = clampi(int(KARTE_REGELN.get("start_leben", STANDARD_LEBEN)), 1, 999)
	LETZTE_RUNDE = clampi(int(KARTE_REGELN.get("runden", STANDARD_RUNDEN)), 2, STANDARD_RUNDEN)
	if ziel() == "endlos":
		LETZTE_RUNDE = ENDLOS_RUNDEN   # endlos – es gibt keine letzte Runde
	KARTE_WELLEN = {}
	KARTE_PLAN_WELLEN = {}
	var w: Variant = k.get("wellen", {})
	if w is Dictionary:
		for nr: Variant in w:
			if w[nr] is Array and not (w[nr] as Array).is_empty():
				KARTE_WELLEN[int(nr)] = (w[nr] as Array).duplicate(true)
			elif w[nr] is Dictionary and WELLEN.has(int((w[nr] as Dictionary).get("plan", 0))):
				KARTE_PLAN_WELLEN[int(nr)] = (w[nr] as Dictionary).duplicate(true)   # Welle aus dem Pool
	var s: Variant = k.get("stand", {})
	KARTE_STAND = (s as Dictionary).duplicate(true) if s is Dictionary else {}


## Ist dieses Bauwerk auf der Karte erlaubt? `name` wie in BAUTEN_NAMEN (main.gd), z. B. "fabrik".
static func baut_erlaubt(name: String) -> bool:
	var b: Variant = KARTE_REGELN.get("bauten", {})
	return not (b is Dictionary) or bool((b as Dictionary).get(name, true))


## Grundgerüst einer neuen Karte der Größe spalten×zeilen für den Szenario-Editor: Zone (HQ, Zonenbauten,
## Schleuderplätze, Ausgänge), Basis und Checkpoint-Bereiche aus der Größe berechnet. Bei 28×14 genau wie PaulLand.
static func karten_vorlage(spalten: int, zeilen: int) -> Dictionary:
	var mitte := floori(zeilen / 2.0) - 1                    # 14 -> 6, 10 -> 4, 16 -> 7
	var oben := floori((zeilen - 2) / 4.0)                   # Zeile der oberen Zonenbauten: 14 -> 3
	var unten := zeilen - 1 - oben                 # ... und der unteren: 14 -> 10
	var n := floori((zeilen + 6) / 4.0)                      # Schleuderplätze je Seite: 14 -> 5, 10 -> 4
	var plaetze: Array = []
	for y in n:
		plaetze.append([1, y])
	for y in range(zeilen - n, zeilen):
		plaetze.append([1, y])
	var b := float(spalten - 1)
	var x1 := roundi(0.22 * b)
	var b1 := roundi(0.33 * b)
	var x2 := roundi(0.44 * b)
	var b2 := roundi(0.41 * b)
	var halb := floori(zeilen / 2.0)
	var bereiche := [[x1, 1, b1, zeilen - 2], [x2, 1, b2, zeilen - 2]]
	var cp1: Array = [x1 + floori(b1 / 4.0), mitte]
	var cp2: Array = [x2 + floori(b2 / 2.0), halb]
	return {
		"name": "Neues Szenario", "beschreibung": "",
		"spalten": spalten, "zeilen": zeilen,
		"hq": [0, mitte], "angriff": [1, mitte],
		"zonenbauten_zeilen": [oben, unten, unten, oben, oben, halb, unten],
		"schleuder_plaetze": plaetze,
		"ausgaenge": {"mitte": [0, mitte], "oben": [1, 1], "unten": [1, zeilen - 2]},
		"basis": [spalten - 2, halb], "basis_fest": false,
		"checkpoint_bereiche": bereiche, "checkpoints": [cp1, cp2], "checkpoints_fest": false,
		"fels": [], "wasser": [], "mauern": [], "mauern_fest": [],
	}


## Laser verteidigen die Zone nur im Gegenangriff – ohne Gegenangriff (andere Spielziele) kommen sie nie.
static func _laser_ab() -> int:
	return LETZTE_RUNDE if ziel() == "gegenangriff" else ENDLOS_RUNDEN + 1


## Spielziel eines Szenarios (Regelpaket „ziel“). [Schlüssel, Name, Erklärung]
const ZIELE: Array = [
	["gegenangriff", "Gegenangriff", "Standard: In der letzten Runde fällt der Schild – das HQ des Gegners muss fallen."],
	["ueberleben", "Überleben", "Übersteh alle Runden – nach der letzten ist die Partie gewonnen (kein Gegenangriff)."],
	["endlos", "Endlos", "Runden ohne Ende, die Gegner werden immer zäher. Wie weit kommst du?"],
	["checkpoints", "Checkpoints halten", "Übersteh alle Runden. Gehören am Rundenende beide Checkpoints dem Gegner, ist die Partie verloren."],
]
const ENDLOS_RUNDEN: int = 9999
const BAUZEITEN: Array[int] = [0, 30, 60, 90]   # Sekunden Bauphase, dann startet die Welle von selbst (0 = unbegrenzt)


static func ziel() -> String:
	return str(KARTE_REGELN.get("ziel", "gegenangriff"))


static func ziel_name(schluessel: String) -> String:
	for z: Array in ZIELE:
		if z[0] == schluessel:
			return Sprache.t(str(z[1]))
	return schluessel


static func ziel_text(schluessel: String) -> String:
	for z: Array in ZIELE:
		if z[0] == schluessel:
			return Sprache.t(str(z[2]))
	return ""


## Startlage und Modus aus dem Regelpaket (fehlt ein Schlüssel, gilt das Gewohnte).
## regeln: {"modus": "normal"/"brakk", "einkommen": true/false, "mauer_leben": Prozent der vorgebauten Erdwälle,
##          "cp_feind": beide Checkpoints schon beim Gegner, "sofort": die erste Welle läuft gleich los}
const MODI: Array = [["normal", "Normal"], ["brakk", "Brakk-Ego"]]
## nur die vollen, gut ausgebauten Formationen aus [H] (Nachschlag.PLAENE_GROSS)
const ALARM_FORMATIONEN: Array[String] = ["2-kamm", "3-zitadelle", "7-kamm-mit-kern", "8-riegel-und-schlauch", "9-dicker-schlauch"]
const ALARM_TRUPPEN: Array[String] = ["technogunner", "scharfschuetze", "plasmawerfer"]   # Fabriken reihum spezialisiert
const STELLUNG_ABDECKUNG: float = 3.5   # so weit (Felder) zählt ein Wegfeld zur Abdeckung einer Stellung (Wahl der Felder)
const MAUER_LEBEN_STUFEN: Array[int] = [100, 75, 50, 25]


static func modus() -> String:
	return str(KARTE_REGELN.get("modus", "normal"))


static func einkommen_an() -> bool:
	return bool(KARTE_REGELN.get("einkommen", true))


static func bauzeit() -> int:
	return maxi(0, int(KARTE_REGELN.get("bauzeit", 0)))


## Werte-Mods einer eigenen Karte (Regelpaket „mods“). Nur diese Schlüssel, je
## [Schlüssel, Name, Art ("%" = Prozent, "+" = dazu), Standard, kleinster, größter, Schritt]. Fehlt einer, gilt der Standard.
const MODS: Array = [
	["gegner_leben", "Gegner: Leben", "%", 100.0, 25.0, 400.0, 10.0],
	["gegner_tempo", "Gegner: Tempo", "%", 100.0, 50.0, 200.0, 10.0],
	["gegner_schaden", "Gegner: Schaden", "%", 100.0, 25.0, 400.0, 10.0],
	["truppen_leben", "Truppen: Leben", "%", 100.0, 25.0, 400.0, 10.0],
	["truppen_schaden", "Truppen: Schaden", "%", 100.0, 25.0, 400.0, 10.0],
	["truppen_reichweite", "Truppen: Reichweite", "+", 0.0, -2.0, 3.0, 0.5],
	["turm_schaden", "Türme: Schaden", "%", 100.0, 25.0, 400.0, 10.0],
	["turm_reichweite", "Türme: Reichweite", "+", 0.0, -2.0, 3.0, 0.5],
	["einkommen", "Einkommen", "%", 100.0, 0.0, 400.0, 10.0],
	["fabrik_truppen", "Truppen je Fabrik", "+", 0.0, -2.0, 5.0, 1.0],
]


static func _mod_eintrag(schluessel: String) -> Array:
	for m: Array in MODS:
		if m[0] == schluessel:
			return m
	return []


## Wert eines Mods (Prozent oder Zuschlag), begrenzt auf seinen Bereich.
static func mod(schluessel: String) -> float:
	var m := _mod_eintrag(schluessel)
	if m.is_empty():
		return 0.0
	var mods: Variant = KARTE_REGELN.get("mods", {})
	var wert: float = float((mods as Dictionary).get(schluessel, m[3])) if mods is Dictionary else float(m[3])
	return clampf(wert, float(m[4]), float(m[5]))


## Prozent-Mod als Faktor (100 % = 1).
static func mod_faktor(schluessel: String) -> float:
	return mod(schluessel) / 100.0


## Gegner-Werte mit den Mods der Karte (ohne Mods: die Werte aus GEGNER selbst, keine Kopie).
static func gegner_daten(typ: String) -> Dictionary:
	var d: Dictionary = GEGNER[typ]
	var l := mod_faktor("gegner_leben")
	var t := mod_faktor("gegner_tempo")
	var s := mod_faktor("gegner_schaden")
	if l == 1.0 and t == 1.0 and s == 1.0:
		return d
	d = d.duplicate()
	d["leben"] = float(d["leben"]) * l
	d["tempo"] = float(d["tempo"]) * t
	for k: String in ["schaden", "schaden_einheit"]:
		if d.has(k):
			d[k] = float(d[k]) * s
	return d


static func _feld(p: Array) -> Vector2i:
	return Vector2i(int(p[0]), int(p[1]))


static func _felder(liste: Array) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	for p: Array in liste:
		aus.append(_feld(p))
	return aus


static func _zonenbauten(zeilen: Array) -> Array:
	var vorlage := [["schleuder", 1, 5], ["schleuder", 1, 8], ["wurf", 0, 10], ["wurf", 0, 14], ["laser", 2, _laser_ab()], ["laser", 2, _laser_ab()], ["laser", 2, _laser_ab()]]   # Laser in der letzten Runde der Karte
	var liste: Array = []
	for i in vorlage.size():
		liste.append({"art": vorlage[i][0], "zelle": Vector2i(vorlage[i][1], zeilen[i]), "ab_welle": vorlage[i][2]})
	return liste


## Gegner-Blätter der neuen Grafik: auf die Pixelgröße der Truppen umgerechnet, gezeigt mit Maßstab 2 wie die Truppen.
const NEU_BLAETTER := {
	"res://assets/sprites/hund.webp": {"blatt": "res://assets/neu/gegner/hund.png", "zelle": 36},
	"res://assets/sprites/sphaere.webp": {"blatt": "res://assets/neu/gegner/sphaere.png", "zelle": 40},
	"res://assets/sprites/fahnentraeger.webp": {"blatt": "res://assets/neu/gegner/fahne.png", "zelle": 40},
	"res://assets/sprites/sprenger.webp": {"blatt": "res://assets/neu/gegner/sprenger.png", "zelle": 36},
	"res://assets/sprites/rauchwerfer_neu.png": {"blatt": "res://assets/neu/gegner/rauch.png", "zelle": 36},
	"res://assets/sprites/belagerungsturm.webp": {"blatt": "res://assets/neu/gegner/belagerung.png", "zelle": 48},
	"res://assets/sprites/enterer.webp": {"blatt": "res://assets/neu/gegner/enterer.png", "zelle": 30},
	"res://assets/sprites/drohne.webp": {"blatt": "res://assets/neu/gegner/enterer.png", "zelle": 30},
	"res://assets/sprites/schildtraeger.png": {"blatt": "res://assets/neu/gegner/schild.png", "zelle": 36},
	"res://assets/sprites/sanitaeter.png": {"blatt": "res://assets/neu/gegner/sani.png", "zelle": 36},
	"res://assets/sprites/schwarmgeist.webp": {"blatt": "res://assets/neu/gegner/schwarm.png", "zelle": 40},
	"res://assets/sprites/schleuder.webp": {"blatt": "res://assets/neu/gegner/schleuder.png", "zelle": 40},
	"res://assets/sprites/laser.webp": {"blatt": "res://assets/neu/gegner/laser.png", "zelle": 40},
	"res://assets/sprites/brakk_klein.png": {"blatt": "res://assets/neu/truppen/brakk.png", "zelle": 48, "bilder": [9, 8, 17]},
	"res://assets/sprites/batterie.png": {"blatt": "res://assets/neu/batterie/bat_0.png", "zelle": 48},
}
const NEU_WURF := "res://assets/neu/gegner/wurf.png"   # eigenes Blatt der Wurf-Schleuder, Raster wie die Stein-Schleuder
const NEU_TRUPPEN := {"technogunner": "gun", "scharfschuetze": "sni", "plasmawerfer": "pla"}
const NEU_STUFE_3 := {"bollwerk": "gun_bollwerk", "feuerteam": "gun_feuerteam", "minigun": "gun_minigun",
	"durchschuss": "sni_durchschuss", "laser": "sni_laser", "markierung": "sni_markierung",
	"abpraller": "pla_abpraller", "brandfeld": "pla_brandfeld", "plasmagel": "pla_gel"}
const NEU_SCHUSS_BILDER := {"gun": [3, 6], "sni": [3], "pla": [2, 5]}   # Bilder der neuen Angriffsanimation (9 Bilder), in denen ein Treffer fällt
## je Variante aus den hellsten Bildern (Mündungsblitz) der Animation gemessen; Anzahl wie bei Stufe 1 (Gunner/Plasma 2, Scharfschütze 1)
const NEU_SCHUSS_VARIANTE := {"gun_s2": [4, 6], "gun_bollwerk": [2, 6], "gun_feuerteam": [2, 4], "gun_minigun": [2, 6],
	"sni_s2": [3], "sni_durchschuss": [1], "sni_laser": [2], "sni_markierung": [3],
	"pla_s2": [3, 5], "pla_abpraller": [1, 4], "pla_brandfeld": [1, 3], "pla_gel": [4, 6]}
## Stellungs-Haltung (kniend bzw. liegend): Blatt mit Zeile 0/1 Warten und Zeile 2 Schuss; y = Fußpunkt der Figur
const NEU_HALTUNG := {
	"technogunner": {"blatt": "res://assets/neu/truppen/technogunner_stellung.png", "y": 34.0},
	"plasmawerfer": {"blatt": "res://assets/neu/truppen/plasmawerfer_stellung.png", "y": 32.0},
	"scharfschuetze": {"blatt": "res://assets/neu/truppen/scharfschuetze_stellung.png", "y": 32.0},
}


## Blattdaten je nach gewählter Grafik (für Gegner und Zonenbauten; die Truppen siehe grafik_einheit).
static func grafik_daten(d: Dictionary) -> Dictionary:
	if not grafik_neu or not NEU_BLAETTER.has(str(d.get("blatt", ""))):
		return d
	var n := d.duplicate()
	n.merge(NEU_BLAETTER[str(d["blatt"])], true)
	n["massstab"] = 2.0
	return n


## Wurf-Schleuder: Blattdaten der Schleuder mit eigenem Bild (klassische Grafik: dasselbe Blatt, kühl eingefärbt).
static func wurf_figur() -> Dictionary:
	if not grafik_neu:
		return SCHLEUDER
	var n := grafik_daten(SCHLEUDER).duplicate()
	n["blatt"] = NEU_WURF
	return n


## Truppen ab Stufe 2 in der neuen Grafik: eigenes Blatt je Stufe bzw. Fähigkeit
## (Zeile 0 Stand = Upgrade-Bild, Zeile 1 Laufen wie Stufe 1, Zeile 2 die neue Schuss-Animation).
static func grafik_einheit(d: Dictionary, typ: String, stufe: int) -> Dictionary:
	if not grafik_neu or not NEU_TRUPPEN.has(typ) or stufe < 2:
		return d
	var kurz: String = NEU_TRUPPEN[typ]
	var n := d.duplicate()
	var variante := str(NEU_STUFE_3.get(str(d.get("faehigkeit", "")), kurz + "_s2"))
	n["blatt"] = "res://assets/neu/truppen/%s.png" % variante
	n["zelle"] = 48
	n["bilder"] = [1, 8, 9]
	n["schuss_bilder"] = NEU_SCHUSS_VARIANTE.get(variante, NEU_SCHUSS_BILDER[kurz])
	TruppenGrafik.einheit(n, stufe)   # Blatt je Stufe-2-Wahl, Kennfarbe der Stufe 3 (nur mit wahl2)
	return n


# --- Einheiten (eigene) --------------------------------------------------
# tempo = Felder pro Sekunde, reichweite = Felder
# blatt = Animationsblatt aus Terrain-Conquester: Zeilen Stehen / Laufen / Angriff
const EINHEITEN := {
	"technogunner": {
		"name": "Technogunner",
		"blatt": "res://assets/sprites/technogunner.png",
		"zelle": 48,                # Pixel je Bild im Blatt
		"bilder": [4, 8, 9],        # Bilder je Zeile
		"angriff_dauer": 1.4,       # Sekunden (wird auf die Abklingzeit gekürzt)
		"schuss_bilder": [1, 7],    # Feuerstoß mit zwei Mündungsblitzen – in diesen Bildern fällt je ein Treffer
		"massstab": 2.0,
		"schussfarbe": "7fe0ff",
		"leben": 75.0,   # Patch 16.11.: vorher 60.0
		"tempo": 1.6,
		"reichweite": 3.0,
		"schaden": 9.3,             # je Treffer; 15.11.: vorher 8 alle 0,6 s – jetzt 2 Treffer alle 1,4 s (gleicher Schaden je Sekunde)
		"abklingzeit": 1.4,         # vorher 0,6 – die Animation kam nicht hinterher
	},
	"plasmawerfer": {
		"name": "Plasmawerfer",
		"blatt": "res://assets/sprites/plasmawerfer.png",
		"zelle": 48,
		"bilder": [4, 8, 9],
		"angriff_dauer": 1.4,
		"schuss_bilder": [1, 6],    # zwei Plasmaschüsse je Angriff, wie in der Animation
		"massstab": 2.0,
		"schussfarbe": "ff8ad8",
		"leben": 85.0,   # Patch 16.11.: vorher 70.0
		"tempo": 1.4,
		"reichweite": 2.6,
		"stellung_bonus": 0.0,      # Plasma fliegt von oben nicht weiter: in der Stellung nur der Schuss über Wälle
		"schaden": 6.5,             # je Treffer; 15.11.: vorher einmal 13 – jetzt zwei Treffer im Takt der Animation
		"flaeche": 1.2,             # trifft alle Gegner in diesem Radius (Felder) um das Ziel
		"abklingzeit": 1.4,
	},
	"pilot": {
		"name": "Pilot",
		"pilot": true,              # kämpft nicht, bemannt Batterien
		"info": "Pilot: kämpft nicht. Bemannt die nächste Batterie mit freiem Platz und wartet sonst an der Fabrik.",
		"blatt": "res://assets/sprites/pilot.png",
		"zelle": 48,
		"bilder": [4, 8, 9],
		"angriff_dauer": 1.6,
		"massstab": 2.0,
		"schussfarbe": "7fe0ff",
		"leben": 50.0,
		"tempo": 1.5,
		"reichweite": 0.0,
		"schaden": 0.0,
		"abklingzeit": 1.0,
	},
	"scharfschuetze": {
		"name": "Scharfschütze",
		"blatt": "res://assets/sprites/scharfschuetze.png",
		"zelle": 48,
		"bilder": [4, 8, 9],
		"angriff_dauer": 1.4,
		"schuss_bilder": [3],       # der Treffer fällt mit dem Strahl, nicht schon beim Anlegen
		"massstab": 2.0,
		"schussfarbe": "9dff8a",
		"leben": 65.0,   # Patch 17.11.: vorher 55 (16.11.: 40)
		"tempo": 1.3,
		"reichweite": 5.0,
		"stellung_bonus": 1.5,      # der Scharfschütze profitiert am meisten von der Höhe
		"schaden": 38.0,            # Patch 17.11.: vorher 30
		"abklingzeit": 2.2,
	},
}

# --- Gegner --------------------------------------------------------------
# wall_kosten: Ein Wall "kostet" den Gegner so viel wie so viele Felder Umweg. 1000 = praktisch nie: eingerissen wird nur, wenn es gar keinen Weg mehr gibt.
# Ist der Umweg länger (oder gibt es keinen Weg), reißt er den Wall ein.
# fernkampf: schießt auf Truppen in Stellungen und auf sichtbare Bodentruppen (Türme sind vorerst unangreifbar).
const GEGNER := {
	"hund": {
		"name": "Hund",
		"kurz": "Hund",
		"art": "Nahkampf",
		"rolle": "",
		"fernkampf": false,
		"blatt": "res://assets/sprites/hund.webp",
		"zelle": 48,
		"bilder": [9, 13, 17],
		"angriff_dauer": 2.2,
		"massstab": 1.4,            # feine Figur auf 70 %
		"leben": 40.0,
		"tempo": 1.8,
		"reichweite": 1.1,
		"schaden": 10.0,
		"abklingzeit": 0.8,
		"wall_kosten": 1000.0,
		"fabrik_kosten": 2000.0,
		"praemie": 2,
	},
	"sphaere": {
		"name": "Battlesphäre",
		"kurz": "Sphäre",
		"art": "Fernkampf",
		"rolle": "",
		"fernkampf": true,
		"blatt": "res://assets/sprites/sphaere.webp",
		"zelle": 64,
		"bilder": [9, 13, 17],
		"angriff_dauer": 2.4,
		"massstab": 1.1,
		"leben": 95.0,   # Patch 16.11.: vorher 110.0
		"tempo": 1.0,
		"reichweite": 3.5,
		"schaden": 16.0,            # an Gebäuden; Ziele: erst Stellungen, dann Fabriken und Batterien, dann Bodentruppen
		"schaden_einheit": 15.0,   # Patch 16.11.: vorher 22.0    # an Truppen
		"abklingzeit": 1.2,
		"wall_kosten": 1000.0,
		"fabrik_kosten": 2000.0,
		"praemie": 8,
	},
	# rolle = Sonderregel (siehe gegner.gd). schaden 0 = kämpft nicht selbst.
	"fahne": {
		"name": "Fahnenträger", "kurz": "Fahne", "art": "führt den Trupp", "rolle": "fahne", "fernkampf": false,
		"blatt": "res://assets/sprites/fahnentraeger.webp", "zelle": 64, "bilder": [9, 13, 17], "angriff_dauer": 1.8, "massstab": 1.1,
		"leben": 160.0, "tempo": 2.3, "reichweite": 0.0, "schaden": 0.0, "abklingzeit": 1.0,
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 8,
	},
	"sprenger": {
		"name": "Sprenger", "kurz": "Sprenger", "art": "sprengt Erdwälle", "rolle": "sprenger", "fernkampf": false,
		"blatt": "res://assets/sprites/sprenger.webp", "zelle": 48, "bilder": [9, 13, 17], "angriff_dauer": 2.2, "massstab": 1.3,
		"leben": 45.0, "tempo": 1.5, "reichweite": 0.0, "schaden": 0.0, "abklingzeit": 1.0,
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 6,
	},
	"rauch": {
		"name": "Rauchwerfer", "kurz": "Rauch", "art": "nimmt die Sicht", "rolle": "rauch", "fernkampf": false,
		"blatt": "res://assets/sprites/rauchwerfer_neu.png", "zelle": 48, "bilder": [9, 13, 17], "angriff_dauer": 2.0, "massstab": 1.4,
		"leben": 80.0, "tempo": 1.0, "reichweite": 5.0, "schaden": 0.0, "abklingzeit": 9.0,
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 8,
	},
	"belagerung": {
		"name": "Belagerungsturm", "kurz": "Bel.-Turm", "art": "entert Wälle", "rolle": "belagerung", "fernkampf": false, "gross": true,   # großer Gegner (Tumble-Schuss, Doppellanze)
		"blatt": "res://assets/sprites/belagerungsturm.webp", "zelle": 64, "bilder": [9, 13, 17], "angriff_dauer": 2.6, "massstab": 1.4,
		"panzerung": 4.0, "leben": 450.0, "tempo": 0.6, "reichweite": 0.0, "schaden": 0.0, "abklingzeit": 1.0,
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 15,
		# Phase 2 „Vorstoß“ – ausgebrannt rückt er im Nahkampf vor (Werte stimmt Paul nach)
		"vorstoss_schaden": 18.0, "vorstoss_abklingzeit": 1.4, "vorstoss_reichweite": 0.9,   # 21.12. Paul: unter BOLLWERK_REICHWEITE (0,95), sonst Patt
	},
	"enterer": {
		"name": "Myr-Drohne", "kurz": "Drohne", "art": "Nahkampf, auf Wällen und am Boden", "rolle": "enterer", "fernkampf": false,
		"blatt": "res://assets/sprites/enterer.webp", "zelle": 48, "bilder": [9, 9, 9], "angriff_dauer": 0.9, "massstab": 1.2,
		"leben": 60.0, "tempo": 1.6, "reichweite": 1.1, "schaden": 10.0, "abklingzeit": 0.8,
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 2,
	},
	"schild": {
		"name": "Schildträger", "kurz": "Schild", "art": "Frontschild", "rolle": "schild", "fernkampf": false,
		"blatt": "res://assets/sprites/schildtraeger.png", "zelle": 48, "bilder": [9, 13, 17], "angriff_dauer": 1.6, "massstab": 1.4,
		"panzerung": 3.0, "leben": 135.0, "tempo": 0.9, "reichweite": 1.1, "schaden": 12.0, "abklingzeit": 1.0,
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 10,
	},
	"sani": {
		"name": "Sanitäter", "kurz": "Sani", "art": "heilt Gegner", "rolle": "sani", "fernkampf": false,
		"blatt": "res://assets/sprites/sanitaeter.png", "zelle": 48, "bilder": [9, 13, 17], "angriff_dauer": 1.2, "massstab": 1.3,
		"leben": 70.0, "tempo": 0.9, "reichweite": 2.5, "schaden": 0.0, "abklingzeit": 1.5, "heilung": 8.0,   # Tempo 1,1 → 0,9, er hält sich hinter der Spitze (gegner.gd _sani_bremse)
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 10,
	},
	"schwarm": {
		"name": "Schwarmgeist", "kurz": "Schwarm", "art": "zerfällt in Drohnen", "rolle": "schwarm", "fernkampf": false, "gross": true,   # großer Gegner – die Einheit mit der Krone
		"blatt": "res://assets/sprites/schwarmgeist.webp", "zelle": 64, "bilder": [9, 13, 17], "angriff_dauer": 2.0, "massstab": 1.1,
		"panzerung": 3.0, "leben": 270.0, "tempo": 0.8, "reichweite": 1.1, "schaden": 14.0, "abklingzeit": 1.2, "zerfall": 3,   # vorher 200 (14.11.)
		"wall_kosten": 1000.0, "fabrik_kosten": 2000.0, "praemie": 12,
	},
}
# Kommandant Brakk (einmal pro Partie, Taste [8]): WASD, [Q] Sammeln/Losschlagen, [E] Klettern, [R] Klonmaschine
static var KOSTEN_KOMMANDANT: int = 500
const KOMMANDANT := {
	"name": "Kommandant Brakk", "blatt": "res://assets/sprites/brakk_klein.png", "zelle": 32, "bilder": [9, 13, 17],
	"angriff_dauer": 1.2, "massstab": 2.0, "schussfarbe": "8ff0ff", "faehigkeit": "",   # halb so fein wie das Original, doppelt gezeigt: Pixelgröße wie die Technoclan-Truppen
	"leben": 500.0, "tempo": 2.2, "reichweite": 3.5, "schaden": 18.0, "abklingzeit": 1.2,
	"schuss_bilder": [10, 14],    # in diesen Bildern der Angriffsanimation blitzt der Laser: dann fällt je ein Schuss
	"muendung": Vector2(28, -20), # Laseraustritt relativ zu den Füßen (Blick nach rechts)
	"wall_bonus": 1.5,            # oben auf dem Erdwall: mehr Reichweite
	"sammel_radius": 4.0, "sammel_abklingzeit": 4.0,
	"sturm_sek": 8.0, "sturm_abklingzeit": 12.0, "sturm_tempo": 1.3, "sturm_feuer": 0.6,
	"kletter_abklingzeit": 3.0,
	"cp_faktor": 4.0,             # holt verlorene Checkpoints so viel schneller zurück
}
## Klone jede Runde waren zu stark. Nach dem Einsatz der Klonmaschine ist sie erst in der dritten Runde
## danach wieder frei (in Runde 5 benutzt → ab Runde 8). Nur außerhalb des Brakk-Modes; dort wie bisher jede Runde.
const KLON_ABKLINGZEIT_RUNDEN: int = 3
## Figuren von Sonde 7 und Irrtürmer auf Slot [8] im Normalmodus (Sandbox, Phantom-
## Verteidigung). Grundverhalten wie Brakk (Kommandant), die Fähigkeiten stecken in scripts/figur_sonde.gd bzw.
## scripts/figur_irrtuermer.gd. ALLE ZAHLEN SIND PLATZHALTER (Paul 7.12.). Felder in Feldern, Zeiten in Spielsekunden.
## Blatt: assets/neu/anfuehrer/<figur>.png (werkzeuge/figurblatt.gd), Zelle 56, Zeilen Stehen, Laufen, Angriff, Q, E, R.
## „schaden“/„abklingzeit“: Normalwaffe (ein Schuss je Abklingzeit). „muendung“: Geschoss-Austritt relativ zu den Füßen.
const FIGUR_SONDE7 := {
	"name": "Sonde 7", "blatt": "res://assets/neu/anfuehrer/sonde7.png", "zelle": 56, "bilder": [3, 9, 7, 9, 9, 2],
	"angriff_dauer": 0.6, "massstab": 1.5, "schussfarbe": "e5e8e7", "kernfarbe": "b08fb0", "faehigkeit": "",
	"leben": 500.0, "tempo": 2.2, "reichweite": 3.5, "schaden": 6.0, "abklingzeit": 0.15,   # Maschinenpistole
	"muendung": Vector2(28, -10), "wall_bonus": 0.0, "atmen": 0.02,
	"faehigkeit_sek": [0.9, 0.9, 0.9],   # Q/E/R-Animation einmal so lang (R danach Düsen-Schleife)
	"q": {"sek": 6.0, "takt": 0.8, "weite": 3.0, "winkel": 60.0, "schaden": 25.0, "stoss": 0.8, "abkling": 30.0},   # Schrotflinte, 19.12. Paul
	"e": {"radius": 2.5, "heilung": 35.0, "schild": 45.0, "schild_sek": 6.0, "abkling": 20.0},   # Heilpuls, 19.12. Paul: Schutz darf öfter; Schild 30 → 45 als Ausgleich für die lange Pause der Schrotflinte
	"r": {"sek": 10.0, "takt": 0.9, "weite": 4.0, "flaeche": 1.2, "schaden": 45.0, "hoehe": 16.0, "flug": 0.7},   # Schweben + Granatwerfer, einmal je Runde
	# „normal“ gilt nur im Normalmodus (kommandant.gd): eigenes Blatt mit Angriff, Tod und Aufstieg; die Werte oben nutzt auch der Brakk-Modus. 18.12. Paul
	"normal": {"blatt": "res://assets/neu/anfuehrer/sonde7_held.png", "zelle": 88, "bilder": [3, 9, 4, 9, 9, 2, 8, 8], "reihen": {"tod": 6, "aufstieg": 7},
		"fuss": 1, "angriff_dauer": 0.3, "schuss_bilder": [0], "muendung": Vector2(26, -9)},
}
const FIGUR_IRRTUERMER := {
	"name": "Irrtürmer", "blatt": "res://assets/neu/anfuehrer/irrtuermer.png", "zelle": 56, "bilder": [4, 8, 4, 9, 9, 9],
	"angriff_dauer": 0.6, "massstab": 1.6, "schussfarbe": "856391", "kernfarbe": "70d0da", "faehigkeit": "",
	"leben": 500.0, "tempo": 2.2, "reichweite": 4.0, "schaden": 18.0, "abklingzeit": 0.7,   # Fingerpistole
	"muendung": Vector2(26, -20), "wall_bonus": 0.0, "atmen": 0.0,
	"faehigkeit_sek": [0.6, 0.9, 1.0],
	"q": {"weite": 5.0, "sek": 8.0, "mal": 2.0, "abkling": 22.0},   # 18.12. Paul: Überladung auf einen Turm, er feuert so lange schneller; 19.12. Paul: 22 s, Unterstützung darf öfter
	"e": {"abkling": 20.0},   # PliPlop rufen und abstellen (in der Bauphase ohne Pause), 19.12. Paul
	"r": {"sek": 10.0, "takt": 2.0, "weite": 1.5, "groesse": 1.15},   # Großer Plop: alle PliPlops, einmal je Runde
	"normal": {"blatt": "res://assets/neu/anfuehrer/irrtuermer_held.png", "zelle": 88, "bilder": [4, 8, 6, 8, 9, 9, 8, 8], "reihen": {"tod": 6, "aufstieg": 7},   # 18.12. Paul
		"fuss": 1, "schuss_bilder": [2], "muendung": Vector2(28, -17), "stehen_sek": 2.4},
}
## Paul als Figur, kostet nur PAUL_FIGUR_PREIS. 9.12. (Paul): kämpft jetzt (Münzschnipsen, Schmiergeld,
## Koffer-Wurf), langsamer (vorher 2,6 – bei Tempo ×3 kaum zu steuern), ruhiges Stehen (Blatt, keine Höhen-Atmung).
## "je_titel": Münzschaden je Beförderung. "bauzeit": so lange baut er einen Laden-Bau (Spielsekunden).
const FIGUR_PAUL := {
	"name": "Paul", "blatt": "res://assets/neu/anfuehrer/paul.png", "zelle": 56, "bilder": [4, 8, 7, 8, 8, 8, 8],
	"angriff_dauer": 0.55, "massstab": 1.5, "schussfarbe": "ffd34d", "kernfarbe": "856391", "faehigkeit": "",
	"leben": 300.0, "tempo": 1.8, "reichweite": 3.0, "schaden": 8.0, "abklingzeit": 0.9, "je_titel": 0.15,
	"muendung": Vector2(11, -32), "wall_bonus": 0.0, "atmen": 0.0, "stehen_sek": 2.8, "bauzeit": 1.5,
	"faehigkeit_sek": [0.9, 0.8, 0.8],
	"kleingeld": {"sek": 6.0, "anteil": 0.5, "greifen": 0.7},   # Münze liegt 6 s, halbe Prämie, aufheben im Umkreis 0,7 Felder
	"q": {"sek": 6.0, "mal": 1.9, "tempo": 1.6, "abkling": 30.0},   # 18.12. Paul: Tempo-Boost (Schussrate, Lauftempo); 19.12. Paul: 30 s
	"e": {"weite": 5.0, "ruf": 0.4, "sek": 4.0, "takt": 0.4, "radius": 1.4, "schaden": 12.0, "abkling": 40.0},   # 18.12. Paul: Geldregen; 19.12. Paul: 40 s
	"r": {"halten": 0.8, "runden": 5},                           # 18.12. Paul: Reality Shift (Taste halten, alle 5 Runden)
	"normal": {"blatt": "res://assets/neu/anfuehrer/paul_held.png", "zelle": 88, "bilder": [4, 8, 7, 8, 8, 8, 8, 8, 8, 8, 8],   # 18.12. Paul
		"reihen": {"tod": 7, "aufstieg": 8, "schmiergeld": 9, "koffer": 10}, "fuss": 1, "schuss_bilder": [3], "muendung": Vector2(30, -8)},
}
const PAUL_FIGUR_PREIS := 150
## Vorgabe Paul: „Eliten- und Bossankündigungen nicht blitzschnell, ruhig ein paar Sekunden mit Klang und Anzeige“
## so lange steht das Banner (echte Sekunden, mit „ACHTUNG“-Vorlauf).
const ELITE_BANNER_SEK := 5.5
const FIGUREN := {"sonde7": FIGUR_SONDE7, "irrtuermer": FIGUR_IRRTUERMER, "paul": FIGUR_PAUL}
## Brakk als Held im Normalmodus (18.12. Paul): eigene Fähigkeiten in scripts/figur_brakk.gd. Der Brakk-Modus nutzt weiter
## KOMMANDANT. Alle Zahlen sind Platzhalter; Felder in Feldern, Zeiten in Spielsekunden.
const FIGUR_BRAKK := {   # 18.12. Paul
	"blatt": "res://assets/neu/anfuehrer/brakk.png", "blatt_links": "res://assets/neu/anfuehrer/brakk_links.png",
	"zelle": 88, "bilder": [5, 8, 8, 8, 8, 8, 8, 8], "reihen": {"tod": 6, "aufstieg": 7}, "fuss": 1,   # Füße so viele Bildpunkte über dem Zellenrand
	"angriff_dauer": 0.6, "schuss_bilder": [2], "massstab": 1.5, "muendung": Vector2(31, -9), "stehen_sek": 2.4,
	"schaden": 15.0, "abklingzeit": 0.6,   # 19.12. Paul: 18 → 15, sonst macht er allein ein Drittel des Schadens der frühen Runden
	"faehigkeit_sek": [1.0, 0.8, 0.8],
	"q": {"laden": 0.55, "schaden": 80.0, "weite": 7.0, "breite": 0.35, "abkling": 30.0},   # Ladeschuss, 19.12. Paul: 90 → 80; Pausen laufen nur in der Welle (figur_kit.gd)
	"e": {"weite": 5.5, "radius": 1.1, "sek": 3.0, "takt": 0.25, "schaden": 14.0, "ruf": 0.45, "abkling": 40.0},   # Lichtsäule, 19.12. Paul
	"r": {"weite": 5.0},   # Klonmaschine (Pause: KLON_ABKLINGZEIT_RUNDEN)
}
## Stufen 1–10 der Helden im Normalmodus (scripts/held_stufen.gd), 18.12. Paul.
##   grund: Grundschaden aller Helden (+20 %); schaden_je / leben_je: Zuwachs je Stufe auf den Grundwert.
##   frei: ab welcher Stufe ein Platz offen ist (n = Normalangriff). exp: von Stufe i+1 zur nächsten.
##   EXP je überlebter Runde: runde_grund + runde_je × Rundennummer, egal wie viel der Held trifft. Verpasste Runden werden
##   nicht nachgezahlt. Dazu je eigenem Kill kill_exp, mit Q/E/R (Irrtürmer: auch der Turm, den er überlädt) ×kill_taste, je
##   Runde höchstens kill_hoechst der Runden-EXP: Aktiv spielen lohnt sich, ohne dass der Held davonzieht. 19.12. Paul
##   gold: voller Preis der nächsten Stufe, sinkt mit der schon gesammelten EXP (mindestens gold_min davon).
##   exp_alt: Bedarf vor dem 19.12.; Stände ohne "kurve" werden anteilig umgerechnet (HeldStufen.lade).
const HELD_STUFEN := {   # 18.12. Paul
	"max": 10, "grund": 1.2, "schaden_je": 0.08, "leben_je": 0.08,   # 19.12. Paul: Schaden je Stufe 10 → 8 %
	"frei": {"n": 1, "q": 3, "e": 3, "aura": 5, "r": 7},
	"karte": {"n": 2, "q": 4, "e": 6, "aura": 8, "r": 9, "finale": 10},   # Helden-Karten auf den Stufen ohne Freischaltung, zuletzt das Meisterstück
	"exp": [14, 36, 48, 64, 79, 95, 107, 118, 130], "kurve": 2,   # 19.12. Paul: Kauf in Runde 3, aktiv gespielt → Stufe 3 in R6, 5 in R10, 7 in R14, 10 in R20; ohne Kills etwa eine Runde später
	"exp_alt": [12, 26, 42, 58, 74, 88, 92, 98, 104],
	"runde_grund": 4.0, "runde_je": 3.0, "kill_exp": 0.25, "kill_taste": 2.0, "kill_hoechst": 0.15,   # 19.12. Paul
	"gold": [240, 340, 460, 600, 760, 960, 1200, 1500, 1900], "gold_min": 0.1,   # 19.12. Paul: so teuer wie eine Aufwertung derselben Phase
}
## Aura je Held (ab Stufe 5, scripts/held_aura.gd), 18.12. Paul. radius in Feldern.
const HELD_AURA := {   # 18.12. Paul
	"brakk": {"name": "Kommando", "text": "Truppen in der Aura feuern und laufen schneller.", "farbe": "a66bff", "radius": 3.0, "tempo": 1.15},
	"sonde7": {"name": "Sondennetz", "text": "Truppen in der Aura nehmen weniger Schaden.", "farbe": "70d0da", "radius": 3.0, "schutz": 0.15},
	"irrtuermer": {"name": "Wartung", "text": "Türme und PliPlops in der Aura schießen weiter und reparieren sich.", "farbe": "8fa8ff", "radius": 3.0, "reichweite": 0.6, "reparatur": 0.02},
	"paul": {"name": "Kleingeld", "text": "Gegner, die in der Aura sterben, geben mehr Beute.", "farbe": "ffb347", "radius": 3.0, "beute": 0.2},
}
## Helden-Karten (ab HELD_STUFEN["karte"]): je Platz zwei Karten, eine zählt für die Partie. id → Wirkung in figur_*.gd, held_aura.gd.
const HELD_MEISTER := {   # 18.12. Paul
	"brakk": {
		"n": [{"id": "querschlaeger", "name": "Querschläger", "text": "Jeder 5. Schuss springt auf 2 weitere Gegner.", "jeder": 5, "weitere": 2, "weite": 2.5},
			{"id": "hitzestau", "name": "Hitzestau", "text": "Dauerfeuer wird bis 35 % schneller. Nach 8 s überhitzt der Blaster 2 s.", "mehr": 0.35, "sek": 8.0, "pause": 2.0}],
		"q": [{"id": "durchschlag", "name": "Durchschlag", "text": "Der Ladeschuss geht durch alles bis zum Kartenrand, mit 70 % Schaden.", "mal": 0.7},
			{"id": "splitterladung", "name": "Splitterladung", "text": "Der Ladeschuss platzt am Ziel in 6 Splitter.", "splitter": 6, "anteil": 0.35, "weite": 2.2}],
		"e": [{"id": "wandersaeule", "name": "Wandernde Säule", "text": "Die Lichtsäule kriecht 3 Felder den Gegnerweg zurück.", "felder": 3, "sek_mal": 1.4},
			{"id": "spiegelsaeule", "name": "Spiegelsäule", "text": "Am nächsten Erdwall gespiegelt steht eine zweite Säule mit halber Kraft.", "weite": 4.0, "anteil": 0.5}],
		"aura": [{"id": "letzte_order", "name": "Letzte Order", "text": "Fallende Truppen feuern 3 s als Hologramm weiter.", "sek": 3.0},
			{"id": "sammelruf", "name": "Sammelruf", "text": "Truppen in der Aura folgen Brakk und stürmen mit, wenn er den Ladeschuss zündet."}],
		"r": [{"id": "fehlkopie", "name": "Fehlkopie", "text": "Geklonte Gegner kämpfen 8 s für dich, dann zerfallen sie.", "sek": 8.0, "schaden": 14.0, "takt": 0.8, "weite": 1.6},
			{"id": "fliessband", "name": "Fließband", "text": "Die Klonmaschine klont deine Truppen doppelt, Klone haben 60 % Leben.", "leben": 0.6}],
		"finale": [{"id": "doppelgaenger", "name": "Doppelgänger", "text": "Ein Holo-Brakk kämpft die ganze Welle neben ihm und macht Blaster, Ladeschuss und Lichtsäule mit 30 % Kraft nach.", "anteil": 0.3},
			{"id": "oberbefehl", "name": "Oberbefehl", "text": "Die Aura Kommando gilt auf der ganzen Karte, egal wo Brakk steht."}],
	},
	"sonde7": {
		"n": [{"id": "leuchtspur", "name": "Leuchtspur", "text": "Jeder 10. Schuss markiert: 3 s lang +20 % Schaden.", "jeder": 10, "sek": 3.0, "mal": 1.2},
			{"id": "querfeuer", "name": "Querfeuer", "text": "Schießt auf zwei Ziele zugleich, je 60 % Schaden.", "anteil": 0.6}],
		"q": [{"id": "rueckstosssprung", "name": "Rückstoßsprung", "text": "Jeder Schuss stößt sie 1 Feld zurück und macht 50 % mehr Schaden.", "mal": 1.5, "felder": 1.0},
			{"id": "magnetschrot", "name": "Magnetschrot", "text": "Die Schrotflinte zieht Gegner heran, statt sie wegzustoßen.", "zug": 0.9}],
		"e": [{"id": "ueberheilung", "name": "Überheilung", "text": "Überschüssige Heilung wird zur Schockwelle.", "mal": 1.5, "mindest": 20.0},
			{"id": "notfallsender", "name": "Notfallsender", "text": "Der Heilpuls löst selbst aus, wenn eine Truppe in der Aura unter 20 % fällt.", "anteil": 0.2}],
		"aura": [{"id": "kettennetz", "name": "Kettennetz", "text": "Schaden an einer Truppe verteilt sich auf alle in der Aura."},
			{"id": "zweites_leben", "name": "Zweites Leben", "text": "Die erste gefallene Truppe je Runde in der Aura steht mit halbem Leben auf.", "anteil": 0.5}],
		"r": [{"id": "bombenteppich", "name": "Bombenteppich", "text": "Sie fliegt den Gegnerweg entlang und legt Granaten in Linie.", "takt": 0.45, "tempo": 1.6},
			{"id": "orbit", "name": "Orbit", "text": "Sie landet die ganze Runde nicht, wirft aber nur halb so oft.", "takt_mal": 2.0}],
		"finale": [{"id": "feuersturm", "name": "Feuersturm", "text": "Beim Schweben schießt sie doppelt so schnell, und jede Granate heilt Truppen am Einschlag.", "takt": 2.0, "heilung": 20.0, "radius": 1.8},
			{"id": "schutzengel", "name": "Schutzengel", "text": "Einmal je Runde: Ihr Heilpuls lässt alle gefallenen Truppen mit vollem Leben wieder aufstehen."}],
	},
	"irrtuermer": {
		"n": [{"id": "zweihaender", "name": "Zweihänder", "text": "Schießt abwechselnd mit beiden Zeigefingern, 40 % schneller.", "mal": 1.4},
			{"id": "rueckkopplung", "name": "Rückkopplung", "text": "Jeder Treffer lädt den nächsten Turm in der Aura 0,1 s vor.", "sek": 0.1}],
		"q": [{"id": "ueberspannung", "name": "Überspannung", "text": "Die Überladung springt am Ende auf den nächsten Turm, bis zu 3-mal.", "spruenge": 3, "weite": 4.0},
			{"id": "sicherung_raus", "name": "Sicherung raus", "text": "Der Turm feuert 3-mal so schnell, knallt danach durch und ist 5 s aus.", "mal": 3.0, "aus": 5.0, "schaden": 120.0, "radius": 2.0}],
		"e": [{"id": "huckepack", "name": "Huckepack", "text": "PliPlop trägt ihn: Er schießt von oben und 1 Feld weiter.", "reichweite": 1.0, "tempo": 1.25},
			{"id": "schleuderplop", "name": "Schleuderplop", "text": "PliPlop fliegt über Wälle und landet mit einem Einschlag.", "flug": 0.8, "schaden": 80.0, "radius": 1.4}],
		"aura": [{"id": "selbstbau", "name": "Selbstbau", "text": "Zerstörte Erdwälle in der Aura wachsen nach 10 s nach.", "sek": 10.0},
			{"id": "turmfluesterer", "name": "Turmflüsterer", "text": "Türme in der Aura nehmen das Ziel des stärksten Turms."}],
		"r": [{"id": "riesenplop", "name": "Riesenplop", "text": "Nur ein PliPlop, dafür riesig: Er trifft eine Fläche von 3 × 3 Feldern.", "groesse": 1.9, "mal": 1.5, "radius": 1.5},
			{"id": "formwandel", "name": "Formwandel", "text": "PliPlops nehmen die Form des nächsten Turms an.", "weite": 6.0}],
		"finale": [{"id": "plop_armee", "name": "Plop-Armee", "text": "Jeder PliPlop bekommt einen kleinen Zwilling, der mit halber Kraft auf ein eigenes Ziel schießt.", "anteil": 0.5, "groesse": 0.6},
			{"id": "ueberlast", "name": "Überlast", "text": "Die Überladung trifft alle Türme in der Aura zugleich."}],
	},
	"paul": {
		"n": [{"id": "wechselkurs", "name": "Wechselkurs", "text": "Volles Konto, harte Münzen: bis +100 % Schaden.", "je": 1500.0, "mehr": 1.0},
			{"id": "kopf_oder_zahl", "name": "Kopf oder Zahl", "text": "Jede Münze trifft doppelt oder nur halb.", "gut": 2.0, "schlecht": 0.5}],
		"q": [{"id": "happy_hour", "name": "Happy Hour", "text": "Der Tempo-Boost wirkt auch auf Truppen in der Aura.", "truppen": 1.35},
			{"id": "schmiergeld", "name": "Schmiergeld", "text": "Von Münzen Getroffene bleiben während des Boosts kurz bestochen stehen.", "sek": 1.0, "pause": 4.0}],
		"e": [{"id": "inflation", "name": "Inflation", "text": "Jeder Treffer macht den nächsten Geldregen der Runde 5 % stärker.", "je": 0.05, "hoechst": 2.0},
			{"id": "kofferwurf", "name": "Koffer-Wurf", "text": "Der Regen startet mit dem Koffer, die Wolke folgt dem vordersten Gegner.", "schaden": 45.0, "tempo": 2.4}],
		"aura": [{"id": "trinkgeld", "name": "Trinkgeld", "text": "Truppen in der Aura bringen je Kill 1 Budget.", "gold": 1},
			{"id": "schwarzmarkt", "name": "Schwarzmarkt", "text": "Gegner in der Aura verlieren Panzerung, je voller das Konto.", "je": 200.0, "hoechst": 12.0}],
		"r": [{"id": "zweite_chance", "name": "Zweite Chance", "text": "Holt die verlorenen Leben der Runde zurück."},
			{"id": "umzug", "name": "Umzug", "text": "Reality Shift setzt alle Gegner 5 Felder zurück.", "felder": 5}],
		"finale": [{"id": "jackpot", "name": "Jackpot", "text": "Jede 10. Münze explodiert und trifft alles im Umkreis mit fünffachem Schaden.", "jeder": 10, "mal": 5.0, "radius": 1.5},
			{"id": "goldene_runde", "name": "Goldene Runde", "text": "Einmal je Partie: Die Beute einer Runde zählt dreifach. Wann, entscheidest du in der Bauphase im Heldenmenü.", "mal": 3.0}],
	},
}
## Brakk-Mode nach dem Playtest (19.11., Paul): Gegner kommen gegen Bodentruppen besser durch.
## Truppenschaden im Brakk-Modus: Pauls Partien (136 Runden) zeigten in R10–R15 rund 40 % Truppenanteil, R5 18 %;
## ×1,3 zielt auf 45–50 % in R10–R15 (schnellere Kills nehmen dem Helden zusätzlich Anteil).
const BRAKK_TRUPPEN_SCHADEN := 1.3
## Einstieg in den Brakk-Modus (brakk_landung.gd): Landungssequenz mit Blick von außen und, in Befehl 24, Auftakt-Flug.
## Aus: nur die kurze Landung (wie nach einem Fortsetzen).
const ROGUE_INTRO := "ego_ganz"           # 19.12. Paul: Auftakt von Befehl 24: "film" (von außen) / "ego" (Brakks Augen, Blink) = Sonde 7 als Büste, "film_ganz" / "ego_ganz" = in voller Gestalt, "wechsel" = reihum
const ROGUE_GANG := 4.5                  # 19.12. Paul: Befehl 24 – so viele Felder geht Brakk zum Appell
const ROGUE_GANG_TEMPO := 1.3            # Felder je Sekunde dabei
const ROGUE_UEBERGABE := 1.6             # Sekunden vom letzten Bild der Szene in die Sicht des Spielers
static var BRAKK_EINSTIEG_SEQUENZ := true
const UEBUNG_CHALLENGE_SEK := 30.0      # Übungsgelände: Dauer der Schießstand-Challenge
## Schießstand im Übungsgelände: drei Startfelder Leicht / Normal / Schwer (aus: nur Normal).
static var SCHIESSSTAND_STUFEN := true
# Ego-/Schultersicht, Bewegungsgefühl (ego_gefuehl.gd; Schalter „Bewegungsglättung“ aus = sofort volle Geschwindigkeit)
const EGO_BESCHLEUNIGUNG := 20.0        # Felder/s²: von 0 auf Lauftempo 3 in 0,15 s
const EGO_BREMSEN := 30.0               # Felder/s²: steht nach 0,1 s
const EGO_LUFT_STEUERUNG := 0.45        # Anteil davon in der Luft (Schwung bleibt, Lenken geht noch)
const EGO_COYOTE := 0.1                 # s: so lange nach dem Verlassen einer Kante gilt ein Sprung noch vom Boden
const EGO_SPRUNG_PUFFER := 0.12         # s: so früh vor der Landung gedrückt, springt er beim Aufsetzen
const EGO_ZIEL_REIBUNG := 0.7           # Mausempfindlichkeit, solange das Fadenkreuz auf einem Gegner liegt (nur Maus)
const EGO_ZIEL_REIBUNG_RAND := 1.4      # … Trefferradius dafür etwas größer
const EGO_ALTE_WEGE_MAX := 2           # Ego/Schulter: so viele alte Gegnerwege bleiben gepunktet (jede Wegänderung, z. B. der
										# Kampfplatz der Bossarena, legte sonst einen dazu – der Boden zeichnete sich immer teurer)
const SCHULTER_TRAEGHEIT := 12.0        # 1/s: so schnell holt die Schulterkamera die Figur ein (Zeitkonstante 0,08 s)
const SCHULTER_ROLLE_KIPP := 0.0        # Schulter: Anteil des Kamera-Kippens bei der Rolle (Ego: 1)
## Helden lebendig: jeder Teil einzeln abschaltbar.
const HL_BEINE := true      # Schulter: Beine laufen unter Aktionen weiter, Schrittphase aus der Strecke, Luft-/Landebilder
const HL_LUFT := true       # Schulter: Stauchen/Strecken (höchstens HL_STAUCH), Neigung (höchstens HL_NEIGUNG Grad), Staub
const HL_EGO := true        # Ego: Gesten je Aktion, Atmen, Landung nach Fallhöhe, Eingabepuffer vor Abklingende
const HL_ZAUBERPOSEN := true   # Paul: Körperpose je Zauber (Schulter) bzw. Koffer-Geste (Ego)
const HL_STAUCH := 0.08
## Spielgefühl Ego/Schulter, zweite Runde (ego_gefuehl.gd): jeder Teil einzeln abschaltbar.
const GEFUEHL_SPRUNG_KURZ := 1.0     # Leertaste im Steigen losgelassen: Steiggeschwindigkeit × dieser Wert (1 = aus;
									 # aus, weil ein kurz getippter Sprung sonst nicht mehr auf die Wallkrone reicht)
const GEFUEHL_KREUZ := true          # Fadenkreuz öffnet sich beim Laufen, Springen und nach dem Schuss
const GEFUEHL_ZOOM := 4.0            # Schulter: Grad engeres Sichtfeld beim Zielen (0 = aus)
const GEFUEHL_STOP_JE_SEK := 0.0     # höchstens so viele Sekunden Treffer-Stopp je Sekunde (0 = unbegrenzt; aus: bei
									 # vielen Kills läuft die Szene sonst ohne Stopps durch, Bossarena über 33 ms)
const HL_NEIGUNG := 4.0
const TUMBLE_PROFIL := 1.5              # Rolle: Tempo am Anfang (× Mittel), am Ende 2 − 1,5 = 0,5
const BRAKK_BODEN_SCHADEN := 1.5       # Gegner machen gegen Truppen am Boden so viel mehr Schaden (Stellungen, Bauten, Brakk: normal)
const BRAKK_DURCHBRUCH_SEK := 3.0      # so lange von Bodentruppen aufgehalten, dann bricht ein Nahkämpfer durch:
const BRAKK_DURCHBRUCH_SCHUB := 0.5    # ... stößt die Truppe so viele Felder zur Seite ...
const BRAKK_DURCHBRUCH_STARK := 1.5    # ... und macht so lange so viel mehr Schaden
const BRAKK_DURCHBRUCH_DAUER := 4.0
const BRAKK_SPRUNG_SEK := 0.8          # Hunde: so lange aufgehalten, dann springen sie über die Truppe hinweg
const BRAKK_SPRUNG_ABKLING := 4.0
## Hunde-Sprung in Phasen (Auslösezeit, Abklingzeit, Reichweite und Schaden bleiben): Ducken – Flug – Erholung
const BRAKK_SPRUNG_ANLAUF := 0.3       # Ducken vor dem Absprung (Telegrafieren; bricht ab, wenn die Truppe davor stirbt)
const BRAKK_SPRUNG_FLUG := 0.35        # Parabel von Absprung- zu Landepunkt
const BRAKK_SPRUNG_ERHOLUNG := 0.25    # nach der Landung: kein Angriff, kein Laufen
const BRAKK_SPRUNG_HOEHE_PX := 28.0    # Scheitelhöhe im 2D (26–32 Bildpunkte)
const BRAKK_SPRUNG_HOEHE_FELD := 1.0   # Scheitelhöhe in der Ego-Sicht (Felder)
const BRAKK_SPRUNG_LANDESTAUCH := 0.12 # kurz gestaucht bei der Landung
## Brakk-Mode Classic – die eigene Basis steht ganz im letzten Drittel (ihre linke Spalte ab diesem Anteil
## der Kartenbreite; PaulLand: Mitte in Spalte 20–26), damit die Gegner nicht zu schnell durchkommen.
const BRAKK_BASIS_AB_ANTEIL := 2.0 / 3.0
## Elite-Trupps in genau diesen Runden (vorher „ab Runde 3 jede Runde“ – kam auch in Runde 4). Ein Trupp
## der Welle (nicht der erste) wird zur Elite, in Runde 20 nur im ersten Durchgang.
const BRAKK_ELITE_RUNDEN: Array[int] = [8, 13, 19]
const BRAKK_ELITE_LEBEN := 2.5
const BRAKK_ELITE_SCHADEN := 1.5
const BRAKK_ELITE_FLAECHE := 0.9       # Felder: Elite-Treffer streifen Truppen in diesem Umkreis ...
const BRAKK_ELITE_FLAECHE_ANTEIL := 0.4  # ... mit so viel vom Schaden
const BRAKK_ELITE_PRAEMIE := 2.0
## Rogue (Befehl 24) – Elitetrupps mit 200 % Leben (statt ELITE["leben"]); Classic bleibt bei BRAKK_ELITE_LEBEN.
const ROGUE_ELITE_LEBEN := 2.0
## Nemesis-System in Befehl 24 (scripts/nemesis.gd) – Eliten sind Personen, werden geborgen statt zu sterben
## und verdienen sich Namen. Alle Zeiten in echten Sekunden (wie im Regelpaket von Befehl 24).
const NEMESIS_BEGEGNUNG_RUHE := 8.0      # so lange kein Schuss zwischen Einheit und Brakk = Begegnung vorbei
const NEMESIS_BEGEGNUNGEN := 2           # Feldbeförderung: so viele Begegnungen überlebt …
const NEMESIS_BEGEGNUNG_ANTEIL := 0.25   # … oder in einer Begegnung mehr als diesen Anteil von Brakks Leben genommen …
const NEMESIS_UNTERBRECHUNG_SEK := 1.5   # … oder ihn so kurz nach Med-Kit/Sprengladung (bzw. beim Sabotieren) getroffen …
const NEMESIS_SICHTUNG_SEK := 12.0       # … oder ihn gesichtet, und der Trupp traf ihn binnen so vieler Sekunden
const NEMESIS_TRUPP_MIN := 2             # „Letzte ihres Trupps“: der Trupp war beim Beginn der Begegnung mindestens so groß
const NEMESIS_FELD_MAX := 3              # höchstens so viele Feldbeförderungen je Lauf (der letzte Treffer zählt nicht mit)
const NEMESIS_GARANTIE_WELLE := 2        # bis zu dieser Elitewelle keine Feldbeförderung → die Einheit mit dem meisten Schaden
const NEMESIS_ELITE_GRUNDZAHL := 3       # Elitetrupp: so viele Personen
## Eliten als Speerspitze einer Jagdwelle (befehl24_speerspitze.gd)
const ELITE_WELLE_LEBEN := 0.85          # Leben im Elitetrupp gegenüber ROGUE_ELITE_LEBEN (200 → 170 %)   # 19.12. Paul
const ELITE_SCHILD_AB := 8.0             # Felder: ab hier hält der Schildträger sein Frontschild vor die Welle …   # 19.12. Paul
const ELITE_SCHILD_SPAET := 5.0          # … wenn er schon vor den anderen läuft, sonst erst ab hier …   # 19.12. Paul
const ELITE_SCHILD_TEMPO := 0.7          # Tempo des Trägers, solange der Schild steht   # 19.12. Paul
const ELITE_SCHILD_SEK := 4.0            # … so lange …   # 19.12. Paul
const ELITE_SCHILD_LEBEN := 300.0        # … oder bis so viel Schaden (wächst mit leben_je_min) …   # 19.12. Paul
const ELITE_SCHILD_PAUSE := 15.0         # … danach so lange keiner   # 19.12. Paul
const ELITE_SCHILD_DREHEN := 50.0        # Grad je Sekunde, mit denen er Brakk nachdreht   # 19.12. Paul
const ELITE_SCHILD_AUFHOLEN := 1.4       # Tempo, bis der Träger vor seiner Welle und die Welle hinter seinem Schild ist   # 19.12. Paul
const ELITE_ABSTECHER := 5.0             # Felder: so nah am Weg darf eine Elite ihrer Angewohnheit nachgehen (Med-Kit, Falle)   # 19.12. Paul
const ELITE_DECKUNG_AB := 10.0           # Felder: ab hier legt der Plasmawerfer Brandfelder quer vor Brakk …   # 19.12. Paul
const ELITE_DECKUNG_VOR := 3.5           # … so viele Felder vor ihm …   # 19.12. Paul
const ELITE_DECKUNG_BREIT := 1.7         # … im Abstand von so vielen Feldern   # 19.12. Paul
const ELITE_DECKUNG_WARNUNG := 1.2       # Sekunden Ansage   # 19.12. Paul
const ELITE_DECKUNG_RADIUS := 1.0        # 19.12. Paul
const ELITE_DECKUNG_BRAND := 4.0         # Sekunden   # 19.12. Paul
const ELITE_DECKUNG_DPS := 0.6           # Anteil des Truppenschadens je Sekunde   # 19.12. Paul
const ELITE_DECKUNG_PAUSE := 20.0        # 19.12. Paul
const NEMESIS_BERGUNG_SEK := 2.0         # kampfunfähig: so lange bis zum Beam in den Schild
const NEMESIS_UNBELEHRBAR_AB := 3        # ab so vielen Bergungen der Zusatztitel „Unbelehrbar“ (ersetzt den Beinamen nicht)
const NEMESIS_VERTRIEBEN_LEBEN := 0.85   # wer geborgen wurde, kommt mit so viel Leben zurück (−15 %)
const NEMESIS_RANG_BONUS := 0.08         # je Rang so viel mehr Leben und Schaden
const NEMESIS_RANG_MAX := 4
const NEMESIS_LAUF_ANTEIL := 0.6         # Rang +1 nach einem Lauf, in dem die Person Brakk so viel eines Lebensbalkens nahm
const NEMESIS_GENAU := 0.5               # Eliten streuen nur so viel (Anteil von BRAKK_STREUUNG) – treffsicherer
const NEMESIS_ZAEH := 1.3                # Stärke „zäh“: Leben
const NEMESIS_FLINK := 1.25              # Stärke „flink“: Tempo
const NEMESIS_SPRENGFEST := 0.2          # Stärke „sprengfest“: Anteil des Schadens einer Sprengladung
const NEMESIS_NACHLADEN := 1.4           # Schwäche „langsam beim Nachladen“: Abklingzeit
const NEMESIS_RUECKZUG_ANTEIL := 0.3     # unter so viel Leben weicht eine Elite einmal je Begegnung zurück (nicht mit eisernen Nerven) …
const NEMESIS_RUECKZUG_SEK := 3.0        # … so lange
const NEMESIS_FEUER_ABSTAND := 3.0       # Schwäche „fürchtet Feuer“: so viele Felder Abstand zu Brandfeldern
const NEMESIS_FERN := 9.0                # Beiname „Weitblick“: Treffer aus mehr als so vielen Feldern …
const NEMESIS_NAH := 1.5                 # … „Tuchfühlung“: aus weniger als so vielen
const NEMESIS_KNAPP := 0.15              # „Haaresbreite“: bei der Beförderung weniger Leben als dieser Anteil
const NEMESIS_UMRISS := Color("ffb84d")  # Umriss der Benannten (mit Narben dunkler)
## Look-Platzhalter der Benannten (nemesis_look.gd) – Akzentfarbe an Visier und Schulter, von Technoclan-Lila
## bis Kupfer, und je Look ein Detail aus Code. „look“ 0–9 gehört zur Person und bleibt über die Läufe.
const NEMESIS_LOOK_FARBEN: Array[Color] = [
	Color("b46bff"), Color("ff6bd0"), Color("ff4d6d"), Color("ff8a3d"), Color("ffd23f"),
	Color("9be34a"), Color("38d9c0"), Color("4da8ff"), Color("e8ecf5"), Color("c8743a"),
]
const NEMESIS_LOOK_DETAILS: Array[String] = ["", "narbe", "antenne", "platte", "narbe", "antenne", "platte", "", "narbe", "antenne"]
const NEMESIS_SCHILD_NAH := 8.0          # Namensschild voll (Dienstgrad, Name, Beiname) bis so viele Felder …
const NEMESIS_SCHILD_FERN := 14.0        # … nur der Eigenname bis so viele, dahinter keins (Fähigkeits-Ansagen immer)
## Fähigkeiten der Benannten – Startwerte (Sekunden echt, Felder; Schaden als Anteil des
## Truppenschadens). Abklingzeit sinkt je Rang um NEMESIS_CD_JE_RANG, ab Rang NEMESIS_BEIDE_AB hat die Person beide.
const NEMESIS_FAEHIGKEITEN := {
	"unterdrueckung": {"cd": 12.0, "anlegen": 0.6, "dauer": 3.0, "takt": 0.15, "winkel": 14.0, "streuung": 3.0, "weite_plus": 2.0, "schaden": 0.5, "bremse": 0.7},
	"sturmlauf": {"cd": 14.0, "ruf": 0.5, "dauer": 2.0, "tempo": 2.0, "nah": 1.6, "schaden": 2.0, "taumel": 1.5, "weite": 8.0},
	"markierung": {"dauer": 5.0, "umstellen": 3.0},
	"durchschuss": {"cd": 10.0, "laden": 1.2, "schaden": 1.6, "breite": 1.6},
	"sperrbrand": {"cd": 11.0, "warnung": 1.0, "radius": 1.0, "brand": 4.0, "vorlauf": 2.0, "dps": 0.6, "weite_plus": 2.0},
	"ausraeuchern": {"cd": 12.0, "flug": 1.6, "radius": 1.2, "brand": 4.0, "dps": 0.6, "weite_plus": 3.0},
}
## über Läufe hinweg (user://nemesis.json)
const NEMESIS_LISTE_MAX := 6             # so viele Benannte hält die Liste (ein Neuer verdrängt den mit der schlechtesten Bilanz)
const NEMESIS_LAUF_TRUPP := 3            # zu Beginn eines Laufs so viele aus der Liste als Elitetrupp
const NEMESIS_HALTEN := 1.0              # endgültig ausschalten: so lange [E] am Kampfunfähigen halten, bei jedem Rang – 25.11. (Paul): vorher 1,5 bzw. ab Rang 3 2,5
const NEMESIS_HALTEN_NAH := 1.3          # Felder: so nah muss Brakk an ihm stehen
const NEMESIS_BEUTE_GOLD := 50           # Beute fürs Ausschalten – Gold, dazu eine Sprengladung (kein Ring mehr) …
const NEMESIS_BEUTE_XP := 10             # … und diese Erfahrung (ein normaler Kill bringt unter 1)
const NEMESIS_WIEDERSEHEN_SEK := 3.5     # Einblendung beim ersten Treffer auf einen Benannten im Lauf
## abgeschaute Angewohnheiten
const NEMESIS_GEWOHNHEIT_ZWEI_AB := 4    # ab diesem Rang zwei Angewohnheiten
const NEMESIS_GEWOHNHEIT_MIN := 3        # Laufende: Brakks häufigste Angewohnheit zählt erst ab so vielen Malen (und über dem Schnitt)
const NEMESIS_KNAPP_VERTRIEBEN := 0.3    # Begegnung mit weniger Leben überstanden = knapp vertrieben
const NEMESIS_FERN_LANZE := 6.0          # Ladestrahl-Treffer aus mehr als so vielen Feldern = Kampf aus der Ferne
const NEMESIS_WALL_REICHWEITE := 1.5     # Mauerkletterer: so viel mehr Reichweite oben
const NEMESIS_FALLE_ZUENDER := 3.0       # Fallensteller: Zünder (piept) …
const NEMESIS_FALLE_RADIUS := 1.5        # … Umkreis in Feldern …
const NEMESIS_FALLE_SCHADEN := 3.0       # … Schaden (× Truppenschaden) …
const NEMESIS_FALLE_ABSTAND := 25.0      # … und so viele Sekunden bis zur nächsten Falle derselben Person
const NEMESIS_DOPPELBLITZ := 0.35        # Doppelblitz: so viel später fällt der Schuss
const NEMESIS_FRONTSCHILD := 0.25        # Frontschild: Anteil des Schadens von vorn
## Lernen (Sutton/Barto 2.4/2.6 – feste Schrittweite, UCB)
const NEMESIS_TAKTIKEN: Array[String] = ["direkt", "flanke", "hinterhalt", "sperrfeuer"]
const NEMESIS_ALPHA := 0.2               # feste Schrittweite: Q ← Q + α (R − Q)
const NEMESIS_UCB_C := 8.0               # UCB-Aufschlag c · √(ln t / N) (Belohnung in Prozentpunkten)
const NEMESIS_STIL_BONUS := 6.0          # Antwort auf den Spielstil: so viel Aufschlag für die passende Taktik
const NEMESIS_FLANKE := 4.0              # Felder seitlich für die Flanke
const NEMESIS_HINTERHALT_LOS := 6.0      # aus dem Hinterhalt los, sobald Brakk so nah ist (und zu sehen)
const NEMESIS_SUCH_FELDER := 12.0        # Eliten suchen an Brakks häufigsten Orten in so vielen Feldern um den letzten Punkt …
const NEMESIS_KILL_ORT := 2              # … und meiden Felder, von denen aus er so oft getötet hat
const NEMESIS_STIL_TAKT := 15.0          # so oft wird Brakks Spielstil neu eingeordnet
const NEMESIS_ANSAGE_ABSTAND := 15.0     # höchstens eine Sonde-7-Ansage zum Lernen in so vielen Sekunden
const NEMESIS_EROEFFNUNG := 6.0          # Zusammenspiel: so lange nach Markierung/Unterdrückungsfeuer darf der Trupp nachsetzen
const NEMESIS_CD_JE_RANG := 0.1
const NEMESIS_BEIDE_AB := 3
const NEMESIS_FAEHIGKEIT_ABSTAND := 1.0  # so viele Sekunden zwischen zwei Fähigkeiten desselben Elitetrupps (nicht alles auf einmal)
## Hologramm-Tafeln (nemesis_tafeln.gd)
const NEMESIS_TAFEL_SEK := 2.5           # Elite-Auftritt: so lange steht die Tafel je Benanntem …
const NEMESIS_TAFEL_PAUSE := NEMESIS_FAEHIGKEIT_ABSTAND   # … und so lange ist Pause bis zur nächsten
const NEMESIS_ELITE_ZEILE_SEK := 6.0     # so lange steht „Elitetrupp“ in der Phasenzeile
const NEMESIS_BEFOERDERUNG_SEK := 3.2    # Feldbeförderung: Tafel mit der Tat; erst danach meldet sich Sonde 7
const NEMESIS_LUPE_SEK := 0.6            # … dazu so lange Zeitlupe (echte Sekunden) …
const NEMESIS_LUPE_TEMPO := 0.35         # … mit so viel vom Spieltempo …
const NEMESIS_LUPE_ZOOM := 9.0           # … und, wenn er im Blick ist, ein Zoom-Ruck (Grad; die Zielrichtung bleibt)
const NEMESIS_WINKEL_LEUCHTEN := 4       # so oft leuchtet der Rangwinkel über dem Kopf auf
## Vertreibung und Bergung sichtbar – in den NEMESIS_BERGUNG_SEK wächst eine Lichtsäule von unten, die Figur
## hebt ab und schrumpft; danach bleibt kurz Rauch.
const NEMESIS_VERTRIEBEN_TAFEL_SEK := 2.0
const NEMESIS_BEAM_HUB := 1.4            # so viele Felder hebt die Figur ab …
const NEMESIS_BEAM_KLEIN := 0.45         # … und so klein wird sie dabei
const NEMESIS_RAUCH_SEK := 3.0           # Rauchrest nach dem Beam
const NEMESIS_HINWEIS_WEIT := 14.0       # bis so viele Felder steht der Ausschalten-Hinweis neben der Figur
## der Herausforderer – ein Benannter allein gegen Brakk (nemesis_herausforderer.gd)
const HERAUSFORDERER_ZEITEN: Array[float] = [540.0, 840.0]   # Minute 9 und 14 auf der Überlebens-Uhr
const HERAUSFORDERER_BEVORZUGT_RANG := 3   # bevorzugt: Brakkbrecher oder mindestens dieser Rang
const SONDE_BOSS_CHANCE := 0.35           # C1: zu Minute 14 tritt mit dieser Chance Sonde 7 selbst an (statt eines Benannten)
const HERAUSFORDERER_ANSAGE_SEK := 12.0   # so lange vorher meldet sich Sonde 7 (Räumen, Wälle und Kuppel passen hinein)   # 19.12. Paul (Q)
const HERAUSFORDERER_ABSTAND := Vector2(10.0, 12.0)   # so weit vor Brakk kommt er an (Felder, von-bis)
const HERAUSFORDERER_TAFEL_SEK := 5.0   # Bossankündigung ruhiger (vorher 3,5)
const HERAUSFORDERER_MUSIK_DB := -80.0    # C1: die Musik ist während der Herausforderung aus (vorher -9); dafür die Erscheinungsmusik
static var HERAUSFORDERER_LEBEN_MAL := 6.0     # sein Leben: so oft Brakks Maximalleben beim Auftritt
static var BOSS_LEBEN_ERSTER := 1.33           # … dazu mal so viel beim ersten Termin, egal wer kommt …   # 19.12. Paul (Q)
static var BOSS_LEBEN_ZWEITER := 1.5           # … und beim zweiten   # 19.12. Paul (Q)
static var HERAUSFORDERER_TREFFER_ANTEIL := 0.182   # jeder seiner Treffer: so viel von Brakks Maximalleben – der 6. fällt ihn (ohne Wallring)
static var HERAUSFORDERER_TEMPO_MAL := 1.05    # sein Tempo gegen Brakks Lauftempo
## Er spielt wie Brakk (Punkt 4)
const HERAUSFORDERER_MERKEN := 300        # so viele Treffer-Entfernungen merkt sich das Spiel
const HERAUSFORDERER_ABSTAND_SONST := 7.0   # Lieblingsabstand, solange zu wenig bekannt ist (Felder)
const HERAUSFORDERER_AKTION_TAKT := Vector2(1.6, 8.0)   # Sekunden zwischen zwei Sprüngen/Tumble (aus Brakks Takt, von-bis)
const HERAUSFORDERER_WALL_ANTEIL := 0.15  # ab diesem Anteil der Kampfzeit auf Wällen kämpft er auch oben
const HERAUSFORDERER_SPRUNG_SEK := 0.75   # sein Sprung: so lange in der Luft …
const HERAUSFORDERER_TUMBLE_SEK := 0.28   # … sein Tumble: so schnell …
const HERAUSFORDERER_TUMBLE_WEIT := 2.0   # … so weit (Felder)
const HERAUSFORDERER_WALL_SEK := Vector2(3.0, 5.0)   # so lange bleibt er auf einer Wallkrone
const HERAUSFORDERER_AUSWEICH_PAUSE := 3.0   # so oft höchstens weicht er dem Ladestrahl aus
## Drei Angriffe (Punkt 5) – Ankündigungen mindestens 0,5 s
const HERAUSFORDERER_ERSTER_ANGRIFF := 3.0   # so lange nach der Ankunft erst der erste
const HERAUSFORDERER_BEWEGEN := Vector2(0.8, 1.6)    # nach dem Fenster so lange Bewegung bis zum nächsten Angriff
const HERAUSFORDERER_ANGRIFF_WEITE := 14.0  # nur mit Sicht und höchstens so weit (Felder)
const HERAUSFORDERER_FENSTER := Vector2(1.0, 1.5)    # nach jedem Angriff steht er so lange verwundbar da …
const HERAUSFORDERER_WUT_ANTEIL := 0.5    # … unter diesem Anteil seines Lebens …
const HERAUSFORDERER_WUT_FENSTER := 0.7   # … nur noch so viel davon, und seine Angewohnheiten kommen dazu
const HERAUSFORDERER_SALVE_ANSAGE := 0.7
const HERAUSFORDERER_SALVE_FAECHER := 14.0  # Grad zwischen den drei Schüssen
const HERAUSFORDERER_KUGEL_ANSAGE := 1.2
const HERAUSFORDERER_STURM_TEMPO := 1.7   # Anlauf: so viel schneller als sein Lauftempo …
const HERAUSFORDERER_STURM_NAH := 1.4     # … bis er so nah ist (Felder) …
const HERAUSFORDERER_STURM_ANLAUF := 3.0  # … oder so lange
const HERAUSFORDERER_STURM_ANSAGE := 0.8  # der Kreis am Boden so lange vor dem Schlag
const HERAUSFORDERER_STURM_RADIUS := 1.6  # Treffbereich (Felder)
const HERAUSFORDERER_STURM_SPRUNG := 0.9  # so hoch gesprungen geht der Schlag ins Leere
const HERAUSFORDERER_ENDE_LUPE_SEK := 1.0  # geht er zu Boden: so lange Zeitlupe
## Vergeltung (Punkt 6): er kopiert Brakks meistgenutzte Waffe bzw. den am längsten aktiven Ring
const HERAUSFORDERER_VERGELTUNG_ERSTE := 12.0     # so lange nach der Ankunft das erste Mal …
const HERAUSFORDERER_VERGELTUNG_ABKLING := 20.0   # … dann alle so viele Sekunden (von Beginn zu Beginn; C1: 20 statt 25) …
const HERAUSFORDERER_VERGELTUNG_SEK := 10.0       # … für so lange
const HERAUSFORDERER_VERGELTUNG_TAFEL_SEK := 2.5
## H-7 (27.11., Paul): Vergeltung = immer die Lichtsäule (alle Bosse); HERAUSFORDERER_VERGELTUNG_SEK gilt nur noch für den Test (vergeltung_an)
static var BOSS_SAEULE_ANSAGE := 1.5                # Vorschau wie bei Brakks Lichtsäule auf Brakks vorausberechneter Position …
static var BOSS_SAEULE_VORHALT_MAX := 2.0           # … höchstens so viele Felder voraus (H-Setzung) …
static var BOSS_SAEULE_SEK := 3.5                   # … dann steht sie so lange …
static var BOSS_SAEULE_JE_SEK := 0.4                # … so stark je Sekunde im Kreis (Anteil eines Treffers) …
static var BOSS_SAEULE_VERZUG := 5.0                # … sie wartet auf freien Boden höchstens so lange, dann geht sie dem nächsten Schritt vor …
static var BOSS_SAEULE_SPERRE := 0.5                # … Technogunner und Plasmawerfer: als Wegsperre so viele Felder hinter dem Kreisrand vor Brakk (H-Setzung)
const HERAUSFORDERER_DOPPEL_ANSAGE := 0.55        # Pistolen: Ankündigung, dann …
const HERAUSFORDERER_DOPPEL_PAARE := 3            # … so viele Doppelschüsse (zusammen höchstens ein Treffer) …
const HERAUSFORDERER_DOPPEL_TAKT := 0.28          # … in diesem Abstand (Sekunden wie in brakk_geschosse) …
const HERAUSFORDERER_DOPPEL_VERSATZ := 0.2        # … so weit links und rechts (Felder)
const HERAUSFORDERER_STRAHL_ANSAGE := 0.9         # Ladestrahl: so lange die Ziellinie …
const HERAUSFORDERER_STRAHL_BREITE := 0.3         # … halbe Breite des Strahls (Felder); die Lichtsäule nimmt Brakks Werte
## … und die Ringe
const HERAUSFORDERER_RING_GLUT := 1.3             # Glutstrahlring: Schaden je Treffer
const HERAUSFORDERER_RING_MARKE_SEK := 3.0        # Zielring: so lange markiert …
const HERAUSFORDERER_RING_MARKE_MAL := 1.25       # … der nächste Treffer so viel stärker
const HERAUSFORDERER_RING_TAKT_FENSTER := 0.7     # Taktring: Anteil der verwundbaren Fenster
const HERAUSFORDERER_RING_WALL_SCHUTZ := 0.8      # Wallring: so viel Schaden kommt bei ihm an
const HERAUSFORDERER_RING_SPRUNG_WEIT := 2.5      # Sprungring: so weit springt die Kugel (Felder)
const HERAUSFORDERER_RING_BRAND_SEK := 2.0        # Brandring: so lange brennt es …
const HERAUSFORDERER_RING_BRAND_ANTEIL := 0.125   # … zusammen etwa ein halber Treffer, wenn man stehen bleibt
const HERAUSFORDERER_RING_GEL_SEK := 1.5          # Gelring: so lange gebremst …
const HERAUSFORDERER_RING_GEL_TEMPO := 0.55       # … auf so viel Lauftempo
## C1 (26.11., Paul): Kampfplatz des Herausforderers (brakk_kampfplatz.gd). Felder relativ zur Mitte, x nach Osten, y nach
## Süden; der Platz reicht von -8 bis 7 und von -6 bis 5.
const KAMPFPLATZ_GROESSE := Vector2i(16, 12)   # Außenmaß in Feldern; der Rand ist ein Ring aus Erdwällen …
const KAMPFPLATZ_LUECKE := 2                   # … mit einer Lücke je Seite, so breit (Felder, mittig)
const KAMPFPLATZ_INNEN: Array[Vector2i] = []   # F2 (26.11., Paul): innen neutral – nur der Randring; nur die Bosse stellen etwas hinein (vorher zwei 2×1-Blöcke, ein L, eine Krone 2×2)
const KAMPFPLATZ_ABSTAND := 1                  # so viele Felder rund um den Platz werden mit geräumt (und dürfen nicht im Schild liegen)
const KAMPFPLATZ_RAEUM_VERZUG := 1.0           # so lange nach der Ansage merkt sich das Spiel den Bereich und räumt ihn …
const KAMPFPLATZ_RAEUM_TAKT := 0.04            # … alle so viele Sekunden ein Feld (spätestens, wenn die Wälle fallen, ist alles weg)
const KAMPFPLATZ_FALL_VERZUG := 3.0            # so lange nach der Ansage fällt der erste Wall
const KAMPFPLATZ_SCHATTEN_SEK := 0.5           # der Schatten am Boden wächst so lange, dann schlägt der Wall auf
const KAMPFPLATZ_FALL_TAKT := 0.25             # Abstand zwischen zwei Aufschlägen …
const KAMPFPLATZ_FALL_JE := 4                  # … mit so vielen Wällen zugleich (einer je Seite; einzeln dauerte es fast 14 s)
const KAMPFPLATZ_FALL_HOEHE := 9.0             # aus dieser Höhe (Felder) fällt er
const KAMPFPLATZ_ERSATZ_SEK := 2.0             # … und so lange nach der Sprengung fällt ein Ersatzwall
const KAMPFPLATZ_LICHT_SEK := 2.0              # so lange schließt sich die Kuppel, von unten nach oben …   # 19.12. Paul (Q)
const KAMPFPLATZ_HINAUS_TAKT := 0.12           # … und alle so viele Sekunden beamt dabei eine Truppe hinaus   # 19.12. Paul (Q)
const KAMPFPLATZ_BERGUNG_MAX := 12.0           # nach dem Sieg: so lange höchstens warten, bis der Herausforderer geborgen (oder ausgeschaltet) ist …
const KAMPFPLATZ_STEIG_TAKT := 0.05            # … dann steigt alle so viele Sekunden ein Wall des Platzes auf, danach fällt das Alte zurück
## E (26.11., Paul): Befehl 24 – eigene große Karte mit Gebieten und Zufluchten (brakk_gebiete.gd); nur dieser Modus
const ORDER24_KARTE_NAME := "befehl24_gross"   # so heißt sie im Startmenü und in den Einstellungen
const ORDER24_KARTE := Vector2i(36, 18)        # Spalten × Zeilen – Rückfall: Vector2i(32, 16), wenn die Wege zu lang werden
## Gebiete als Rechtecke (x, y, Breite, Höhe) auf 36×18; bei einer anderen Größe gestreckt. Myriaden im Westen, Schild im Osten.
## Die Außenposten liegen oben und unten im Niemandsland (abseits der Hauptachse) und gehen vor.
const ORDER24_GEBIETE := {
	"aussen_oben": Rect2i(7, 0, 9, 5),
	"aussen_unten": Rect2i(7, 13, 9, 5),
	"myriaden": Rect2i(0, 0, 7, 18),
	"niemandsland": Rect2i(7, 0, 9, 18),
	"guertel": Rect2i(16, 0, 14, 18),
	"schild": Rect2i(30, 0, 6, 18),
}
## Lager je Gebiet: [Anzahl, Stellungen, Streife]; Türme je Lager wie lager_tuerme, Formtürme nur im Gürtel
const ORDER24_LAGER := {"guertel": [2, 4, 2], "aussen_oben": [1, 3, 1], "aussen_unten": [1, 3, 1]}
## E4: Zufluchten (brakk_zuflucht.gd) – Felder innen auf 36×18, für alle Formationen gleich; Felsen rundum, ein Eingang
## nach Westen (zur Myriaden-Seite, vom Außenposten weg). Die Absätze liegen am Kartenrand hinter den Außenposten.
const ZUFLUCHTEN := {
	"hoehle": Rect2i(10, 8, 3, 3),
	"absatz_oben": Rect2i(8, 0, 3, 2),
	"absatz_unten": Rect2i(8, 16, 3, 2),
}
const ZUFLUCHT_WARNUNG_SEK := 25.0             # so lange in einer Zuflucht: Sonde 7 warnt, das Kreuz blinkt …
const ZUFLUCHT_VERLUST_SEK := 40.0             # … so lange: die Verteidiger formen den Ort um (er ist verloren)
const ZUFLUCHT_RUECKLAUF := 0.5                # draußen läuft die Uhr so schnell zurück
const ZUFLUCHT_LADUNG_SEK := 90.0              # Sprengstoffkasten: eine Ladung je so viele Sekunden (bis spreng_max im Gepäck)
const ZUFLUCHT_FALL_TAKT := 0.4                # Umformen: so weit versetzt fallen Fabrik, Turm und Stellungen
const ZUFLUCHT_SCHIEBEN := 2.0                 # … Brakk wird so weit zum Eingang geschoben
## C2 (26.11., Paul): Bosstypen nach Truppenart (nemesis_boss*.gd). Zeiten in echten Sekunden, Weiten in Feldern, Schaden
## als Anteil eines vollen Treffers (HERAUSFORDERER_TREFFER_ANTEIL).
const BOSS_SEITSCHRITT_SEK := 0.5              # wer nicht tumbelt, macht so langsam einen Seitschritt
## G2 (27.11., Paul): feste Abfolgen (nemesis_boss*.gd → abfolge) – Grundwerte je Schritt, Paul justiert in der Bossarena
static var BOSS_ABFOLGE_FENSTER := 1.25             # verwundbares Fenster nach einem Schritt (s; vorher 1,0–1,5 zufällig)
static var BOSS_ABFOLGE_BEWEGUNG := 1.2             # Bewegung danach bis zum nächsten Angriff (s; vorher 0,8–1,6 zufällig)
static var BOSS_ABFOLGE_P2_FENSTER := 0.7           # Phase 2: Fenster × so viel (wie bisher HERAUSFORDERER_WUT_FENSTER)
## G2-3 (27.11., Paul): Druckphasen – 2–3 Schritte je Abfolge („druck“), die direkt aufeinander folgen
static var BOSS_DRUCK_FENSTER := 0.4                # Fenster in der Druckphase (s; sonst BOSS_ABFOLGE_FENSTER) …
static var BOSS_DRUCK_BEWEGUNG := 0.0               # … keine Bewegung dazwischen …
static var BOSS_DRUCK_ABSTAND_MAL := 0.7            # … er hält Brakks Lieblingsabstand × so viel …
static var BOSS_DRUCK_BELOHNUNG := 2.25             # … danach ein langes Fenster als Belohnung (s)
static var BOSS_DRUCK_HUD_SEK := 1.0                # HUD-Zeile „DRUCK“ so lange beim Start
## H3 (1.12., Paul): Ablauf eines Boss-Hauptangriffs – Klang (und Ausholen), nach so vielen Sekunden tippt der Angriffsname
## ins HUD (so viele Zeichen je Sekunde) und die Bodenmarkierung beginnt; der Name verschwindet mit dem Treffer.
static var BOSS_ANSAGE_VORLAUF := 0.3
static var BOSS_ANSAGE_TIPPEN := 40.0
## Boss-Präsenz 1 (7.12., Paul): die Boss-Figur aus der Nähe lesbar. Ansage = pulsierender Umriss in der Telegraph-Farbe
## (fest in Bildschirmpunkten bei 1080 Zeilen) und ein kurzes Aufleuchten nur an der Mündung – der Körper behält seine Farben.
## Ab BOSS_FIGUR_MAX_PX Bildschirmhöhe der sichtbaren Figur (Stehbild, bei 1080 Zeilen) wächst das Billboard nicht weiter. Nur für den Boss direkt vor der Kamera (unter einem Feld): kleiner schrumpfte er beim Stürmen neben Boden und Wällen.
static var BOSS_FIGUR_MAX_PX := 800.0   # 19.12. Paul: vorher 360 – der Boss schrumpfte ab zwei Feldern Nähe
static var BOSS_UMRISS_PX := 1.5                    # Nemesis-Umriss (alle Benannten) so breit auf dem Bildschirm
static var BOSS_TELEGRAPH_UMRISS_PX := 2.0          # … in der Ansage so breit, pulsierend in der Telegraph-Farbe
static var BOSS_STURM_NEIGUNG := 0.0                # Sturm ohne Front-Blatt: die Lauf-Zeile, so viele Grad vorgebeugt (0: aufrecht, der Boden reagiert – nemesis_sturmspur.gd)
static var BRAKK_KLINGE_SCHWUNG := true            # Brakk V: false = die Klinge bleibt beim Schlag in der Haltung (kein Armschwung, keine Spur); der Schaden bleibt
static var BRAKK_SONDE_SCHILD_BILD := true         # Sonde 7: false = Schild und Pistole ohne gezeichneten Energieschild (Schutzwirkung bleibt)
static var BOSS_FRONT_WINKEL := 50.0               # Boss-Präsenz 2 (7.12., Paul): Front-Blatt, wenn Blickrichtung und Richtung zu Brakk weniger als so viele Grad trennen
static var BOSS_AUSHOLEN_HALT := 0.1               # Ausholen: Bild 1 so viele Sekunden, dann Bild 2 bis zum Schuss
static var BOSS_RUECKSTOSS_SEK := 0.1              # Rückstoß beim Abfeuern: so lange …
static var BOSS_RUECKSTOSS_FELDER := 0.05          # … und so weit (Felder, nur Bild) gegen die Blickrichtung
const BOSS_TELEGRAPH_ROT := Color("ff3b3b")         # Telegraph-Farben: Rot = ausweichen (Linie, Kreis) …
const BOSS_TELEGRAPH_ORANGE := Color("ff9a3d")      # … Orange = springen (Bodenwelle, Platzimpuls) …
const BOSS_TELEGRAPH_BLAU := Color("6aa8ff")        # … Blau = er lädt auf (Anlauf der Minigun), noch kein Schaden
## H7 (1.12., Paul): Ruhe am Chokepoint – in der Ego-Sicht nur so viele verdeckte Figuren mit Umriss (die nächsten), der Rest als Punkt;
## schnelle Trupp-Mitglieder laufen im Brakk-Modus höchstens so viele Felder vor dem langsamsten (statt in seinem Tempo).
const BRAKK_UMRISSE_MAX := 3
const BRAKK_TRUPP_LEINE := 2.0
## H-1 (27.11., Paul): Reihenwelle (Anker-Zwang des Scharfschützen und von Sonde 7, ersetzt das Bodenfeuer BOSS_DRUCK_BODEN_*)
static var BOSS_REIHE_ANSAGE := 1.0                 # er rammt den Gewehrkolben in den Boden (Ton, HUD „Boden bricht“) …
static var BOSS_REIHE_TAKT := 0.35                  # … dann bricht vom Boss weg alle so viele Sekunden die nächste Bodenreihe auf …
static var BOSS_REIHE_WARNUNG := 0.9                # … jede ist so lange rot umrandet, dann explodiert sie (danach frei) …
static var BOSS_REIHE_SCHADEN := 0.45               # … so stark für alles am Boden (Anteil eines Treffers); Krone oder Sprung: nichts
static var BOSS_WELLE_STOSS := 0.35                 # Boss-Präsenz 3 (7.12., Paul): Bodenwelle – Kamerastoß (Trauma) bei der Explosion …
static var BOSS_WELLE_STOSS_FELDER := 2.0          # … wenn Brakk höchstens so viele Felder vom Band entfernt ist
## H-8 (27.11., Paul): Klonmaschine (Scharfschütze, Technogunner, Plasmawerfer; nicht Sonde 7) – nemesis_klon.gd
static var BOSS_KLON_CHANCE := 0.25                 # je Duell einmal mit dieser Chance …
static var BOSS_KLON_AB := 20.0                     # … frühestens so lange nach der Ankunft (s) …
static var BOSS_KLON_ANSAGE := 1.2                  # … Ansage („Klonmaschine!“, Funkton), dann fällt die Maschine …
static var BOSS_KLON_MASCHINE := 2.0                # … so lange danach tritt die Kopie heraus …
static var BOSS_KLON_LEBEN := 0.35                  # … mit so viel seines Lebens …
static var BOSS_KLON_SEK := 25.0                    # … und beamt nach so vielen Sekunden weg (oder bei 0 Leben) …
static var BOSS_KLON_SALVE_ANSAGE := 0.5            # … ihre Salve: graue Linien so lange, eine Welle …
static var BOSS_KLON_SALVE_ANTEIL := 0.5            # … trifft höchstens einmal, so stark …
static var BOSS_KLON_STURM_ANTEIL := 0.7            # … ihr Sturm so stark …
static var BOSS_KLON_FENSTER := 1.2                 # … danach steht sie so lange …
static var BOSS_KLON_BEWEGUNG := 1.0                # … und bewegt sich so lange bis zum nächsten Angriff
## Scharfschütze – Distanz und Wälle
static var BOSS_SNIPER_ABSTAND_MAL := 1.3           # Lieblingsabstand × …
static var BOSS_SNIPER_ABSTAND_MIN := 8.0           # … mindestens so weit
static var BOSS_SNIPER_KRONE_SEK := 7.0             # so oft wechselt er die Wallkrone (F5, 26.11., Paul: 7 statt 4; nur zwischen zwei Angriffen, auf der Krone mindestens einer – höchstens so lange wartet er dort darauf) …
static var BOSS_SNIPER_ANKER_ANSAGE := 0.5          # … mit Brakks Anker: so lange steht das Seil …
static var BOSS_SNIPER_ANKER_ZUG := 0.35            # … dann zieht es ihn hinauf
## Phase 2 des Scharfschützen: „Jagd im Dunkeln“ (nemesis_sniper_dunkel.gd)
static var BOSS_SNIPER_DUNKEL_SEK := 15.0          # so lange unsichtbar …
static var BOSS_SNIPER_HELL_SEK := 10.0            # … dann so lange sichtbar, im Wechsel
static var BOSS_SNIPER_LICHT := 0.65               # Helligkeit des Bilds im Dunkeln (1 = normal)
static var BOSS_SNIPER_BLENDE := 0.3               # Ein-/Ausblenden (s)
static var BOSS_SNIPER_NACHGLUEHEN := 0.5          # nach einem Angriff noch so lange sichtbar (s)
## Tarnung in der Dunkelphase (nemesis_sniper_dunkel.gd): unsichtbar auch beim Ausholen, Linsenblitz als Ansage,
## Stellungswechsel zur Seite. Aus: der Scharfschütze wird beim Ausholen sichtbar wie bisher.
static var SNIPER_TARNUNG_AN := true
# 19.12. Paul: Pirsch – im Dunkeln abtauchen, umsetzen, Linsenblitz, schneller Angriff, wieder abtauchen
static var SNIPER_PIRSCH_ABTAUCHEN := 0.4        # so lange flimmert er, dann ist er weg (kein Angriff dabei)
static var SNIPER_PIRSCH_UMSETZEN_MIN := 1.5     # so lange ist er unsichtbar unterwegs, mindestens …
static var SNIPER_PIRSCH_UMSETZEN_MAX := 2.5     # … und höchstens
static var SNIPER_PIRSCH_ABSTAND := 5.0          # die neue Schussposition liegt so viele Felder vom alten Ort und von Brakk
static var SNIPER_PIRSCH_ANSAGE_MAL := 0.6       # Auftauch-Angriff: Faktor auf seine Ansagen …
static var SNIPER_PIRSCH_BLITZ_MIN := 0.5        # … der Linsenblitz steht aber mindestens so lange vor dem Schuss (s)
static var SNIPER_PIRSCH_RUECKEN_PLUS := 0.25    # … und hinter Brakks Rücken so viel länger (dazu ein Extra-Klang)
static var SNIPER_PIRSCH_WELLEN := 3             # Wellen der Salve beim Auftauchen (im Hellen BOSS_SNIPER_SALVE_WELLEN)
static var SNIPER_PIRSCH_SICHT := 0.9            # nach dem Schuss so lange sichtbar (Mündungsfeuer), dann taucht er ab
static var BOSS_SNIPER_TREFFER_SEK := 1.0          # je Treffer von Brakk so lange als Umriss sichtbar …
static var BOSS_SNIPER_TREFFER_MAX := 3.0          # … höchstens so lange gestapelt
static var BOSS_SNIPER_FENSTER := 1.0              # H-4 (27.11., Paul): sein verwundbares Fenster je Schritt (s; vorher BOSS_ABFOLGE_FENSTER 1,25) …
static var BOSS_SNIPER_BEWEGUNG := 0.7             # … und die Bewegung danach (s; vorher BOSS_ABFOLGE_BEWEGUNG 1,2)
static var BOSS_SNIPER_DOPPEL_FENSTER := 0.5       # H-3: Doppelsturm – Fenster zwischen den beiden Stürmen (er dreht und setzt nach; in der Druckphase gilt BOSS_DRUCK_FENSTER)
static var BOSS_SNIPER_RUECKZUG_MAX := 2.5         # H-3: nach einem Sturm wartet der nächste Schritt höchstens so lange, bis er wieder auf Abstand ist
static var BOSS_SNIPER_SALVE_ANSAGE := 0.5          # Salve in Wellen (H-2, 27.11., Paul: vorher 0,6; H3 1.12.: 0,35 → 0,5, Markierung 0,5–0,8 s vor dem Treffer): drei dünne rote Linien am Boden so lange vor der ersten Welle …
static var BOSS_SNIPER_SALVE_WELLEN := 5            # … so viele Wellen (Boss-Präsenz 8, 7.12.: 4 → 5; je BOSS_SNIPER_SALVE_SCHUESSE Schüsse) exakt entlang ihrer Linien …
static var BOSS_SNIPER_SALVE_TAKT := 0.32           # … in diesem Abstand (Boss-Präsenz 8: × 0,8); jede weitere Welle kündigt ihre Linien neu berechnet an …
static var BOSS_SNIPER_SALVE_LINIEN_VOR := 0.3      # … so lange vor ihrem Schuss (kein Drehen, kein Kegel mehr) …
static var BOSS_SNIPER_SALVE_WINKEL := 14.0         # … die äußeren Linien so viele Grad neben Brakks aktueller Position, die mittlere durch seine vorausberechnete …
static var BOSS_SNIPER_SALVE_VORHALT_MAX := 3.0     # … (Position + Geschwindigkeit × (Ansage + Flug), höchstens so viele Felder voraus; H-Setzung: 3 statt 2,5, sonst verfehlt sie einen quer laufenden Brakk) …
static var BOSS_SNIPER_SALVE_FLUG := 0.6            # … Flugzeit für 8 Felder (s; vorher etwa 1,3) …
static var BOSS_SNIPER_SALVE_SCHUESSE := 4          # Boss-Präsenz 8 (7.12., Paul): Schüsse je Welle (vorher 3; der vierte auf der Gegenseite, Fächer × BOSS_SNIPER_SALVE_BREITER)
static var BOSS_SNIPER_SALVE_BREITER := 1.25        # … die äußeren Linien so viel weiter außen
static var BOSS_SNIPER_SALVE_ANTEIL := 0.4          # … ein Fächer trifft höchstens einmal, so stark (Boss-Präsenz 8: 0,5 × 4/5 Wellen)
static var BOSS_SNIPER_LASER_WEITE := 10.0          # Laservisier: Reichweite (Ring am Boden, H-6) …
static var BOSS_SNIPER_LASER_MIN := 4.0             # … H-3: erst ab so vielen Feldern Abstand (nach einem Sturm läuft er erst weg – aus der Nähe wäre das Zielen nicht zu brechen) …
static var BOSS_SNIPER_LASER_ANLAUF := 2.0          # … so lange läuft er höchstens in Reichweite (H-4: vorher 3,0) …
static var BOSS_SNIPER_LASER_ZIELEN := 0.8          # … zielt so lange (rote Linie, „ANVISIERT“; H-4: vorher 1,5; H3 1.12.: 1,0 → 0,8) …
static var BOSS_SNIPER_LASER_SEK := 2.0             # … dann höchstens so lange der Strahl (H-4: vorher 2,5) …
static var BOSS_SNIPER_LASER_JE_SEK := 0.35         # 19.12. Paul: 0,35 statt 0,5 (der volle Strahl zählt wie ein mittlerer Treffer) – so stark je Sekunde, nur in Reichweite und Sicht
static var BOSS_SNIPER_LASER_ZERFALL := 0.2       # Boss-Präsenz 4 (7.12., Paul): „Ziel verloren“ – der Strahl zerfällt in so vielen Sekunden
static var BOSS_SNIPER_MARKE_ANSAGE := 1.2          # Zielmarkierung (Phase 2, einmal): er greift ans Ohr, Funkton …
const BOSS_SNIPER_STELLUNGEN: Array[Vector2i] = [   # … sechs Erdwälle mit Stellung am Rand des Kampfplatzes (relativ zur Mitte)
	Vector2i(-7, -4), Vector2i(6, -4), Vector2i(-7, 3), Vector2i(6, 3), Vector2i(-4, -5), Vector2i(3, 4),
]
static var BOSS_SNIPER_STELLUNG_FALL := 0.3         # … sie fallen so weit versetzt …
static var BOSS_SNIPER_STELLUNG_TAKT := 3.2         # … ungeschützte Elite-Schützen schießen so oft auf Brakks Stelle (nur mit Sicht, nicht während er stürmt) …
static var BOSS_SNIPER_STELLUNG_VERSATZ := 0.65     # … gestaffelt um so viel je Stellung …
static var BOSS_SNIPER_STELLUNG_ANSAGE := 0.6       # … zielen so lange vorher (Laserpunkt, Linie am Boden) …
static var BOSS_SNIPER_STELLUNG_ANTEIL := 0.35      # … so stark (sichtbare Geschosse, nichts wird ersetzt)
static var BOSS_SNIPER_STELLUNG_LEBEN := 3.0        # 19.12. Paul: Elite-Schützen – so viel Mal das Leben eines Scharfschützen Stufe 1 …
static var BOSS_SNIPER_STELLUNG_SCHILD_SEK := 6.0   # 19.12. Paul: … nach dem Landen so lange alle unter der Waben-Kuppel (unverwundbar) …
static var BOSS_SNIPER_STELLUNG_WECHSEL := 5.0      # 19.12. Paul: … danach wandert der Schild in diesem Takt …
static var BOSS_SNIPER_STELLUNG_AUFBAU := 0.5       # 19.12. Paul: … so lange baut sich die neue Kuppel sichtbar auf (die alte schützt bis dahin) …
static var BOSS_SNIPER_STELLUNG_SCHILDE := 2        # 19.12. Paul: … höchstens so viele tragen ihn zugleich …
static var BOSS_SNIPER_STELLUNG_SCHNELL := 0.6      # 19.12. Paul: … Geschützte schießen im Takt × so viel, mit Vorhalt …
static var BOSS_SNIPER_STELLUNG_VORHALT := 3.0      # 19.12. Paul: … höchstens so viele Felder voraus …
static var BOSS_SNIPER_STELLUNG_TEMPO := 14.0       # 19.12. Paul: … Geschosse fliegen so schnell (Felder/s) …
static var BOSS_SNIPER_STELLUNG_ZUGLEICH := 2       # 19.12. Paul: … nie zielen mehr als so viele gleichzeitig
static var BOSS_SNIPER_STELLUNG_TARN_TAKT := 5.0    # 19.12. Paul: … so oft wird ein zufälliger Ungeschützter unsichtbar …
static var BOSS_SNIPER_STELLUNG_TARN_SEK := 3.0     # 19.12. Paul: … so lange (er schießt dann nicht, ein Treffer enttarnt ihn) …
static var BOSS_SNIPER_STELLUNG_BLENDE := 0.3       # 19.12. Paul: … so lange blendet er aus und ein …
static var BOSS_SNIPER_STELLUNG_SPRUNG_AB := 2      # 19.12. Paul: … ab so vielen Gefallenen springen sie stattdessen auf freie Stellungen …
static var BOSS_SNIPER_STELLUNG_SPRUNG_TAKT := 3.0  # 19.12. Paul: … so oft einer …
static var BOSS_SNIPER_STELLUNG_SPRUNG_ANSAGE := 0.6   # 19.12. Paul: … das Ziel leuchtet so lange vorher
## Technogunner – agil, Boden, Nahdruck
static var BOSS_GUNNER_ABSTAND_MAL := 0.8           # Lieblingsabstand × …
static var BOSS_GUNNER_FENSTER := 0.72              # I-7 (27.11., Paul): sein verwundbares Fenster je Schritt (vorher BOSS_ABFOLGE_FENSTER 1,25) … (19.12. Paul: vorher 0.9)
static var BOSS_GUNNER_BEWEGUNG := 0.6             # … und die Bewegung danach (vorher 1,2)
static var BOSS_GUNNER_SPRUNG_ANTEIL := 0.5         # Seitwärts-Sprung oder Tumble (Takt am unteren Ende), nie auf Wälle
static var BOSS_GUNNER_AKTION_TAKT := 1.0          # G2-4 (27.11., Paul): so oft (s) ein Sprung oder Tumble – vorher HERAUSFORDERER_AKTION_TAKT.x 1,6
static var BOSS_GUNNER_SPRINT_ANSAGE := 0.4        # G2-4: Sprint-Salve – Anlauf-Ducken (Ansage) …
static var BOSS_GUNNER_SPRINT_SEK := 1.2           # … so lange sprintet er quer zu Brakk …
static var BOSS_GUNNER_SPRINT_TEMPO := 1.8         # … so schnell (× sein Tempo) …
static var BOSS_GUNNER_SPRINT_SCHUESSE := 3        # … und schießt dabei so oft auf Brakk …
static var BOSS_GUNNER_SPRINT_ANTEIL := 0.3        # … je Schuss so stark
static var BOSS_GUNNER_KRONE_AB := 8.0              # I-5 (27.11., Paul): auf Rand-Kronen höchstens alle so viele Sekunden (nur in der Bewegung) …
static var BOSS_GUNNER_KRONE_PLUS := 2.0            # … von oben reicht der Jagdanker so viel weiter …
static var BOSS_GUNNER_KRONE_MAX := 6.0             # … oben höchstens so lange …
static var BOSS_GUNNER_KRONE_ANGRIFFE := 2          # … oder so viele Angriffe, dann Sturmring herunter …
static var BOSS_GUNNER_KRONE_SICHT := 1.5           # … ohne Sicht auf Brakk so lange: sofort herunter
static var BOSS_GUNNER_SAEULE_AB := 3               # ab Brakks dritter Lichtsäule im Lauf …
static var BOSS_GUNNER_SAEULE_CHANCE := 0.5         # … weicht er ihr so oft aus („Den Trick kenne ich.“ einmal je Duell)
static var BOSS_GUNNER_STURM_TEMPO := 2.0          # Sturmring (I-2, 27.11., Paul; ersetzt die einzelne Ringsalve): Anlauf mit Tempo × so viel …
static var BOSS_GUNNER_STURM_ANSAGE := 0.8         # … dann so lange der Kreis an Brakks vorausberechneter Position, Schlag wie beim Sturm …
static var BOSS_GUNNER_STURM_FERN := 10.0          # … steht Brakk beim Start weiter weg, holt ihn erst der Jagdanker …
static var BOSS_GUNNER_RING_ERSTER := 0.5          # … so lange nach dem Schlag der erste Schussring …
static var BOSS_GUNNER_RING_ANSAGE := 0.3           # … ein Ring am Boden so lange vor jedem Schussring (I-2: vorher 0,6) …
static var BOSS_GUNNER_RING_ZAHL := 3               # … so viele Schussringe …
static var BOSS_GUNNER_RING_TAKT := 0.8             # … in diesem Abstand (Boss-Präsenz 8: × 0,8; I-2: vorher 2,0) …
static var BOSS_GUNNER_RING_SCHUESSE := 30          # … je so viele (Boss-Präsenz 8: 24 → 30; ein Ring trifft höchstens einmal – Anteil bleibt) flache Schüsse rundum (Sprung darüber, Tumble hindurch) …
static var BOSS_GUNNER_RING_WEITE := 7.0            # … so weit (I-2: vorher 9 – man kann hinaussprinten) …
static var BOSS_GUNNER_RING_ANTEIL := 0.5           # … ein Ring trifft höchstens einmal, so stark
static var BOSS_GUNNER_ANKER_ANSAGE := 0.6          # Jagdanker (I-1, 27.11., Paul; ersetzt den Ankerwurf): er holt aus, das Seil zeigt die Richtung …
static var BOSS_GUNNER_ANKER_TEMPO := 12.0          # … der Anker fliegt so schnell (Felder/s; vorher 16 – aus 5 Feldern ≥ 0,42 s zum Reagieren) …
static var BOSS_GUNNER_ANKER_WEITE := 14.0          # … so weit (vorher 9); Tumble, solange er fliegt, reißt das Seil …
static var BOSS_GUNNER_ANKER_MIN := 5.0             # … näher als so viele Felder wird der Schritt zum Sturmring …
static var BOSS_GUNNER_ANKER_ANLAUF := 1.5          # … weiter weg als die Reichweite: so lange läuft er erst auf Brakk zu, dann wirft er …
static var BOSS_GUNNER_ANKER_STRAFF := 0.2          # … trifft er, strafft sich das Seil so lange sichtbar …
static var BOSS_GUNNER_ANKER_ZUGTEMPO := 12.0       # … dann zieht es Brakk so schnell heran (Felder/s; er kann dabei zielen und schießen) …
static var BOSS_GUNNER_P2_ANKER_WEITE := 22.0       # G2-3: in Phase 2 (aus dem hinteren Drittel, jede vierte Position) so weit – über den ganzen Platz
static var BOSS_GUNNER_ANKER_NAH := 1.5             # … bis so nah …
static var BOSS_GUNNER_ANKER_STARR := 0.4           # … und Brakk kann sich so lange nicht bewegen
static var BOSS_GUNNER_MINIGUN_WEITE := 8.0         # Minigun-Verfolgung: Reichweite (I-4, 27.11., Paul: vorher 6; Ring am Boden gestrichelt, sobald sie der nächste Schritt ist, beim Anlaufen breit, in Reichweite rot gefüllt) …
static var BOSS_GUNNER_MINIGUN_ANLAUF := 0.6        # … sie läuft so lange an, dabei wandern die Linien des ersten Schwenks über den Boden (19.12. Paul: vorher 0,5) …
static var BOSS_GUNNER_SCHWENK_ZAHL := 2            # 19.12. Paul: … dann so viele tiefe Schwenks (Phase 2: einer mehr), abwechselnd von links und rechts …
static var BOSS_GUNNER_SCHWENK_BOGEN := 110.0       # 19.12. Paul: … über so viel Grad, Brakk in der Mitte …
static var BOSS_GUNNER_SCHWENK_SEK := 0.8           # 19.12. Paul: … in dieser Zeit …
static var BOSS_GUNNER_SCHWENK_ANSAGE := 0.45       # 19.12. Paul: … jeder weitere so lange vorher angesagt …
static var BOSS_GUNNER_SCHWENK_TAKT := 0.04         # 19.12. Paul: … ein Geschoss je so viele Sekunden …
static var BOSS_GUNNER_SCHWENK_ANTEIL := 0.35       # 19.12. Paul: … ein Schwenk trifft höchstens einmal, so stark; springen hilft …
static var BOSS_GUNNER_MINIGUN_SEK := 0.9           # … zum Schluss folgt der Strom Brakk so lange (19.12. Paul: vorher 3,0 bzw. 1,0 nach dem Jagdanker) …
static var BOSS_GUNNER_MINIGUN_RUECK := 0.6         # 19.12. Paul: … danach weicht er im verwundbaren Fenster mit Tempo × so viel zurück
static var BOSS_GUNNER_MINIGUN_TEMPO := 0.65        # … dabei so schnell (× sein Tempo; I-4: vorher 0,35 – 0,65 × 1,05 ≈ 0,68 von Brakks Tempo, man kommt raus) …
static var BOSS_GUNNER_MINIGUN_TAKT := 0.0833      # … Boss-Präsenz 5 (7.12., Paul): ein sichtbares Geschoss je so viele Sekunden (1/12 s; vorher Schaden je Sekunde) …
static var BOSS_GUNNER_MINIGUN_DREH := 90.0         # … der Strom schwenkt höchstens so viele Grad je Sekunde auf Brakk nach (quer laufen schlägt ihn) …
static var BOSS_GUNNER_MINIGUN_STREU := 3.0         # … Streuung (Grad, ganze Breite) …
static var BOSS_GUNNER_MINIGUN_FLUG := 0.5          # … Flugzeit für 8 Felder (s) …
static var BOSS_GUNNER_MINIGUN_ANTEIL := 0.07       # … je Geschoss so stark (3 s bei 50 % Treffern ≈ 1,26 – der alte Schaden 0,25/s bis aufs Doppelte)
static var BOSS_GUNNER_BUNKER_ABSTAND := 3.0       # Boss-Präsenz 9 (7.12., Paul): Phase 2 – zwei 2×1-Erdwälle fallen quer zur Linie Boss→Brakk so viele Felder vor ihm …
static var BOSS_GUNNER_BUNKER_LUECKE := 1          # … mit so vielen Feldern Lücke dazwischen …
static var BOSS_GUNNER_BUNKER_TRITT := 0.45        # … aus der Deckung tritt er in so vielen Sekunden an eine Wallkante … (19.12. Paul: vorher 0.25)
static var BOSS_GUNNER_BUNKER_SALVEN := 3          # … so viele 5er-Salven je Sequenz (wechselnde Kante) …
static var BOSS_GUNNER_BUNKER_PAUSE := 0.6         # … mit so vielen Sekunden dazwischen …
static var BOSS_GUNNER_BUNKER_NAH := 4.0           # … kommt Brakk näher als so viele Felder: Sturmring oder Jagdanker, er verlässt den Bunker
## 19.12. Paul: mehr Kiten aus den Stellungen, Doppelsturm
static var BOSS_GUNNER_BUNKER_SALVEN_P1 := 2   # Technogunner: so viele Salven je Stellung in Phase 1 (Phase 2: BOSS_GUNNER_BUNKER_SALVEN)
static var BOSS_GUNNER_BUNKER_TEMPO := 2.0   # … in die Deckung läuft er mit Tempo × so viel …
static var BOSS_GUNNER_BUNKER_WUNSCH := 7.0   # … am liebsten so viele Felder von Brakk entfernt …
static var BOSS_GUNNER_BUNKER_WEG := 5.0   # … die zweite Stellung liegt mindestens so viele Felder von der ersten …
static var BOSS_GUNNER_BUNKER_PAARE := 3   # … so viele Stellungen höchstens, wenn keine ihn gegen Brakks Standort deckt
static var BOSS_GUNNER_BUNKER_MAX := 3   # … höchstens so viele Treffer je Salve aus der Deckung
static var BOSS_GUNNER_DOPPEL_FENSTER := 0.35   # Doppelsturm: so lange steht er nach dem ersten Schlag, dann stürmt er wieder
static var BOSS_GUNNER_SALVE4_ANSAGE := 0.5         # 4er-Salve (I-3, 27.11., Paul; ersetzt Sprint-Salve und das Kiting; H3 1.12.: 0,4 → 0,5, Markierung 0,5–0,8 s): Ansage, eine Linie am Boden …
static var BOSS_GUNNER_SALVE4_ZAHL := 5             # … so viele Schüsse (Boss-Präsenz 8: 4 → 5; höchstens SALVE4_MAX Treffer – voller Treffer bleibt 2 × Anteil) entlang der Linie …
static var BOSS_GUNNER_SALVE4_TAKT := 0.08          # … in diesem Abstand (Boss-Präsenz 8: × 0,8) …
static var BOSS_GUNNER_SALVE4_FLUG := 0.5           # … Flugzeit für 8 Felder …
static var BOSS_GUNNER_SALVE4_ANTEIL := 0.25        # … je Schuss so stark …
static var BOSS_GUNNER_SALVE4_MAX := 2              # … höchstens so viele Treffer je Salve …
static var BOSS_GUNNER_SALVE4_VORHALT_MAX := 2.5    # … die Linie zielt höchstens so viele Felder voraus …
static var BOSS_GUNNER_SALVE4_SEIT := 2.0           # … folgt sie auf eine 4er-Salve: vorher so weit seitwärts (neuer Winkel) …
static var BOSS_GUNNER_SALVE4_SEIT_SEK := 0.3       # … in dieser Zeit …
static var BOSS_GUNNER_SALVE4_NACHLADEN := 0.4      # … danach so lange sichtbar nachladen (das Fenster beginnt)
## 19.12. Paul: Technogunner – mehr Schussmuster (nemesis_gunner_muster.gd)
static var BOSS_GUNNER_KEGEL_ANSAGE := 0.6          # Kegelsalve: so lange liegen die ersten Linien …
static var BOSS_GUNNER_KEGEL_WELLEN := 3            # … so viele Wellen (Phase 2: eine mehr), jede durch die Lücken der vorigen …
static var BOSS_GUNNER_KEGEL_TAKT := 0.55           # … jede weitere so lange nach der vorigen, so lange liegen auch ihre Linien …
static var BOSS_GUNNER_KEGEL_GRAD := 36.0           # … so breit ist der Fächer (Grad) …
static var BOSS_GUNNER_KEGEL_ZAHL := 5              # … so viele Linien (versetzt eine weniger) …
static var BOSS_GUNNER_KEGEL_TEMPO := 12.0          # … so schnell (Felder/s) …
static var BOSS_GUNNER_KEGEL_RUECK := 0.45          # … dabei weicht er mit Tempo × so viel zurück …
static var BOSS_GUNNER_KEGEL_ANTEIL := 0.3          # … eine Welle trifft höchstens einmal, so stark
static var BOSS_GUNNER_LAUF_TAKT := 0.9             # Lauffeuer: unterwegs alle so viele Sekunden ein kleiner Kegel …
static var BOSS_GUNNER_LAUF_ANSAGE := 0.4           # … so lange vorher angesagt …
static var BOSS_GUNNER_LAUF_GRAD := 20.0            # … so breit …
static var BOSS_GUNNER_LAUF_ZAHL := 3               # … so viele Schüsse …
static var BOSS_GUNNER_LAUF_VORHALT := 2.5          # … zielt höchstens so viele Felder voraus …
static var BOSS_GUNNER_LAUF_ANTEIL := 0.2           # … höchstens ein Treffer, so stark
static var BOSS_GUNNER_LADUNG_WEIT := 2.5           # Streuladungen: so weit um Brakk (Felder) …
static var BOSS_GUNNER_LADUNG_FLUG := 0.45          # … so lange fliegen sie …
static var BOSS_GUNNER_LADUNG_ZUENDER := 1.0        # … dann blinkt die erste so lange …
static var BOSS_GUNNER_LADUNG_NACH := 0.3           # … jede weitere so viel länger …
static var BOSS_GUNNER_LADUNG_RADIUS := 1.05        # … so groß ist der Knall (Felder) …
static var BOSS_GUNNER_LADUNG_ANTEIL := 0.35        # … so stark
## Wallhöhen (20.12. Paul (V)): Deckung an der Kante und zwei Angriffe gegen Brakk auf der Krone
static var BOSS_GUNNER_KRONE_DECKUNG := 0.5         # 20.12. Paul (V): so weit (Felder) hinter der vorderen Wallkante treffen Schüsse von unten noch, dahinter fängt sie die Kante
static var BOSS_GUNNER_STEIL_ANSAGE := 0.8          # 20.12. Paul (V): Steilfeuer – so lange steht jeder Kreis vor dem Abschuss …
static var BOSS_GUNNER_STEIL_FLUG := 0.7            # 20.12. Paul (V): … so lange fliegt die Granate …
static var BOSS_GUNNER_STEIL_ZAHL := 3              # 20.12. Paul (V): … so viele …
static var BOSS_GUNNER_STEIL_TAKT := 0.45           # 20.12. Paul (V): … im Abstand …
static var BOSS_GUNNER_STEIL_WEIT := 1.6            # 20.12. Paul (V): … die späteren so weit neben oder vor ihm (Felder) …
static var BOSS_GUNNER_STEIL_RADIUS := 1.0          # 20.12. Paul (V): … platzt so groß (Felder) …
static var BOSS_GUNNER_STEIL_ANTEIL := 0.45         # 20.12. Paul (V): … so stark
static var BOSS_GUNNER_RAMME_LAUF := 2.5            # 20.12. Paul (V): Wallramme – höchstens so lange läuft er zum Wallfuß …
static var BOSS_GUNNER_RAMME_ANSAGE := 0.9          # 20.12. Paul (V): … so lange bebt der Wall …
static var BOSS_GUNNER_RAMME_RADIUS := 1.3          # 20.12. Paul (V): … so weit um Brakks Stelle auf der Krone (Felder) …
static var BOSS_GUNNER_RAMME_ANTEIL := 0.5          # 20.12. Paul (V): … so stark, dazu der Stoß vom Wall
static var BOSS_GUNNER_TREFFER_MITTE := 0.62        # 20.12. Paul (V): Trefferkugel auf der Figur: Mitte über dem Boden …
static var BOSS_GUNNER_TREFFER_RADIUS := 0.5        # 20.12. Paul (V): … und Radius (Felder)
static var BOSS_GUNNER_SALVE5_ANSAGE := 0.4         # Phase 2: 5er-Salve – Ansage (G2-4, 27.11., Paul: vorher 0,5) …
static var BOSS_GUNNER_SALVE5_TAKT := 0.064         # … Schussabstand (Boss-Präsenz 8: × 0,8; G2-4: vorher 0,12) …
static var BOSS_GUNNER_SALVE5_ANTEIL := 0.2         # … je Schuss so stark
## Plasmawerfer – sperrig, zäh, Zonen
static var BOSS_PLASMA_LEBEN_MAL := 1.3             # Leben × …
static var BOSS_PLASMA_TEMPO_MAL := 0.85            # Tempo × …
static var BOSS_PLASMA_SCHILD_ANTEIL := 0.25        # G2-5 (27.11., Paul): Sturmschild – von vorn kommt nur so viel Schaden an (bis zum Aufprall) …
static var BOSS_PLASMA_SCHILD_WINKEL := 60.0        # … „vorn“ heißt: bis so viele Grad neben seiner Laufrichtung
static var BOSS_PLASMA_SCHILD_SPLITTER_SEK := 0.55  # … beim Aufprall zerspringt er in so vielen Sekunden (6 Bilder Splitter) (19.12. Paul: vorher 0.4)
static var BOSS_PLASMA_SPRUNG_ANTEIL := 0.25        # Sprung selten (Takt am oberen Ende), kein Tumble – nur Seitschritt
static var BOSS_PLASMA_MOERSER_ANSAGE := 0.35       # Mörser: er schießt steil nach oben (J-3, 27.11., Paul: vorher 0,5) …
const BOSS_PLASMA_MOERSER_ZAHL := Vector2i(4, 5)   # … so viele Einschläge (Boss-Präsenz 8: +1; jeder Kreis trifft für sich, Brakk steht nur in einem – Anteil bleibt) (rote Kreise; einer liegt auf Brakk) …
static var BOSS_PLASMA_KRONE_SEK := 1.5             # J-1 (27.11., Paul): steht Brakk so lange auf einer Krone, wird jeder Schritt zum Wallsprenger (Sturm-Schritte sofort) … (19.12. Paul: vorher 3.0)
static var BOSS_PLASMA_WALL_ANSAGE := 1.0           # … Wallsprenger: hoher Bogenwurf, Kreis und Pfeil auf der Krone so lange …
static var BOSS_PLASMA_WALL_FLUG := 0.6             # … dann so lange im Flug …
static var BOSS_PLASMA_WALL_RADIUS := 1.2           # … platzt so groß …
static var BOSS_PLASMA_WALL_ANTEIL := 0.6           # … so stark …
static var BOSS_PLASMA_STOSS := 2.0                 # … und stößt Brakk so weit vom Wall (immer zur Platzmitte) …
static var BOSS_PLASMA_STOSS_SEK := 0.3             # … in dieser Zeit
static var BOSS_PLASMA_STOSS_HOCH := 4.5      # … er fliegt dabei im Bogen (Startgeschwindigkeit nach oben, Felder/s; Paul: „Stoß nachbessern“)
static var BOSS_PLASMA_MOERSER_SPALT := 0.6         # J-1/J-3: zwischen zwei Mörserkreisen bleibt mindestens so viel Platz (Felder)
static var BOSS_PLASMA_MOERSER_RADIUS := 1.2        # … so groß …
static var BOSS_PLASMA_MOERSER_STREU := 2.8         # … die übrigen so weit um Brakk …
static var BOSS_PLASMA_MOERSER_FLUG := 0.8          # … Treffer so viel später (H3 1.12.: 1,1 → 0,8, Markierung 0,5–0,8 s; J-3: vorher 1,4; nicht im Sprung, nicht im Tumble) …
static var BOSS_PLASMA_MOERSER_ANTEIL := 0.6        # … je so stark
static var BOSS_PLASMA_KLON_PRALL := 2             # J-6 (27.11., Paul): der Klon des Plasmawerfers schießt so viele Abpraller (Boss: BOSS_PLASMA_PRALL_ZAHL)
static var BOSS_PLASMA_GLUT_SEK := 1.5              # J-4 (27.11., Paul): die Mörserkreise glühen nach dem Einschlag so lange sichtbar nach …
static var BOSS_PLASMA_GLUT_JE_SEK := 0.1           # … so stark je Sekunde für den, der darin stehen bleibt
static var BOSS_PLASMA_FENSTER := 1.0               # J-4: sein verwundbares Fenster je Schritt (vorher BOSS_ABFOLGE_FENSTER 1,25) …
static var BOSS_PLASMA_FENSTER_MOERSER := 0.9       # … nach dem Mörser (nach dem Sturm mit Gel × BOSS_PLASMA_GEL_FENSTER)
static var BOSS_PLASMA_GEL_RADIUS := 1.5            # Sturm mit Gel: am Treffpunkt eine Gelfläche …
static var BOSS_PLASMA_GEL_SEK := 20.0              # … so lange (J-2, 27.11., Paul: vorher 8 – das Spielfeld soll sich einschränken) …
static var BOSS_PLASMA_GEL_MAX := 4                 # … höchstens so viele zugleich, Boss und Klon zusammen (vorher 3; neues ersetzt das älteste) …
static var BOSS_PLASMA_GEL_SCHWACH := 3.0           # … in den letzten so vielen Sekunden leuchtet es schwächer …
static var BOSS_PLASMA_GEL_TEMPO := 0.5             # … darin so viel Lauftempo, bis Brakk …
static var BOSS_PLASMA_GEL_SPRUENGE := 2            # … so oft gesprungen ist …
static var BOSS_PLASMA_GEL_FENSTER := 0.56          # … und das Fenster danach ist kurz (× 1,0–1,5 s ≈ 0,7 s)
static var BOSS_PLASMA_PRALL_ANSAGE := 0.5          # Abpraller: Ansage (die erste Bahn am Boden; J-3: vorher 0,6; H3 1.12.: 0,4 → 0,5) …
static var BOSS_PLASMA_PRALL_ZAHL := 5              # … so viele einzelne Schüsse (Boss-Präsenz 8: 4 → 5) …
static var BOSS_PLASMA_PRALL_TAKT := 0.16           # … in diesem Abstand (Boss-Präsenz 8: × 0,8; J-3: vorher 0,3) …
static var BOSS_PLASMA_PRALL_SEK := 6.0             # … jeder lebt höchstens so lange, dann verglüht er (J-3) …
static var BOSS_PLASMA_PRALL_MAL := 3               # … prallen so oft von Erdwällen und Lichtwand ab …
static var BOSS_PLASMA_PRALL_ANTEIL := 0.32         # … je so stark (Boss-Präsenz 8: 0,4 × 4/5)
static var BOSS_PLASMA_BRAND_ANSAGE := 0.7          # Brandfächer (Phase 2): Ansage (J-3: vorher 1,0) …
const BOSS_PLASMA_BRAND_ZAHL := Vector2i(4, 5) # … so viele Geschosse (Boss-Präsenz 8: vorher 3–4) …
static var BOSS_PLASMA_BRAND_ANTEIL := 0.23         # … je so stark (Boss-Präsenz 8: vorher Mörser-Anteil × 0,5 = 0,3; × 3,5/4,5) …
static var BOSS_PLASMA_BRAND_FAECHER := 16.0        # … so viele Grad auseinander, prallen einmal ab …
static var BOSS_PLASMA_BRAND_RADIUS := 1.0          # … und legen je ein Brandfeld, so groß …
static var BOSS_PLASMA_BRAND_SEK := 9.0             # … so lange … (19.12. Paul: vorher 6.0)
static var BOSS_PLASMA_BRAND_JE_SEK := 0.15         # … so stark je Sekunde darin …
static var BOSS_PLASMA_BRAND_MAX := 12               # … höchstens so viele zugleich (19.12. Paul: vorher 4)
## 19.12. Paul: mehr Sturm, Feuer hinter ihm und auf den Kronen
static var BOSS_PLASMA_DOPPEL_FENSTER := 0.35   # Plasmawerfer: zwischen zwei Stürmen hintereinander nur so lange …
static var BOSS_PLASMA_SCHILD_AUFBAU := 0.35   # das Hex-Feld vor ihm wächst in so vielen Sekunden auf
static var BOSS_PLASMA_SPUR_ZAHL := 3   # Brandspur: beim Losrennen wirft er so viele Brandgeschosse hinter sich …
static var BOSS_PLASMA_SPUR_FAECHER := 55.0   # … so viele Grad auseinander …
static var BOSS_PLASMA_SPUR_WEIT := 2.2   # … so weit nach hinten (Felder) …
static var BOSS_PLASMA_SPUR_FLUG := 0.7   # … so lange im Flug, so lange steht die Markierung …
static var BOSS_PLASMA_VORN_FAECHER := 35.0   # … gleichzeitig ebenso viele nach vorn: eins auf Brakks Platz, die anderen so viele Grad daneben …
static var BOSS_PLASMA_VORN_WEIT := 3.5   # … und so weit voraus (Felder) …
static var BOSS_PLASMA_SPUR_FREI := 1.0   # … und nie näher an Brakk als so viele Felder neben dem Feuer
static var BOSS_PLASMA_GEL_SCHON := 2.0   # 19.12. Paul: frisches Gel bremst erst so lange, bevor Feuer es anzünden kann …
static var BOSS_PLASMA_GEL_ZUEND := 0.6   # Gel neben einem Brandfeld glimmt so lange auf, dann brennt es ganz
static var BOSS_PLASMA_KRONE_MOERSER_PLUS := 2   # steht Brakk auf einer Krone: so viele Mörserkreise mehr
static var BOSS_PLASMA_KRONENGLUT_ANSAGE := 1.0   # Kronenglut: nach BOSS_PLASMA_KRONE_SEK glühen die Wallfelder um Brakk so lange auf …
static var BOSS_PLASMA_KRONENGLUT_RADIUS := 1.6   # … so weit um ihn (Felder) …
static var BOSS_PLASMA_KRONENGLUT_TAKT := 2.0   # … bleibt er oben, alle so viele Sekunden von Neuem um ihn …
static var BOSS_PLASMA_KRONENBRAND_SEK := 4.0   # … und brennen dann so lange …
static var BOSS_PLASMA_KRONENBRAND_JE_SEK := 0.45   # … so stark je Sekunde
## C3 (26.11., Paul): Sonde 7 selbst (nemesis_boss_sonde.gd) – Kommandantin, kein Benannter. Flächen als Durchmesser.
static var BOSS_SONDE_FENSTER := 0.95               # 19.12. Paul: ihr Fenster je Schritt (s; vorher BOSS_ABFOLGE_FENSTER 1,25) …
static var BOSS_SONDE_BEWEGUNG := 0.65              # 19.12. Paul: … und die Bewegung danach (s; vorher BOSS_ABFOLGE_BEWEGUNG 1,2)
static var BOSS_SONDE_TEMPO_MAL := 1.25             # Tempo × …
static var BOSS_SONDE_LEBEN_MAL := 1.8              # Leben × … (zu HERAUSFORDERER_LEBEN_MAL und BOSS_LEBEN_*)   # 20.12. Paul (AB)
static var BOSS_SONDE_LUFT_SEK := 6.0               # Akku: so lange schwebt sie …
static var BOSS_SONDE_BODEN_SEK := 2.0              # … dann so lange zwangsweise am Boden (ihr Fenster)
static var BOSS_SONDE_SCHWEBE := 1.6                # so hoch schwebt sie (Felder)
static var BOSS_SONDE_GRUND_TEMPO := 4.0            # so schnell folgt ihre Höhe einer Wallkante (Felder/s)
static var BOSS_SONDE_WALL_ABSTAND := 0.6           # in der Luft hält sie so viel Abstand zur Wallkrone daneben (Felder)
static var BOSS_SONDE_TREFFER_R := 0.7              # Trefferradius (vorher 0,55)
static var BOSS_SONDE_TREFFER_MITTE := 0.62         # Trefferhöhe über dem Fuß (Bildmitte; vorher 0,42 wie Truppen)
static var BOSS_SONDE_KRONE_SEK := 5.0              # so oft stößt sie sich von einer Wallkrone ab
static var BOSS_SONDE_STOSS := 3.0                  # Rückstoß: so weit fliegt Brakk (Felder) …
static var BOSS_SONDE_STOSS_SEK := 0.3              # … in dieser Zeit
static var BOSS_SONDE_SCHROT_NAH := 2.0             # Schrotstoß: näher als so (Felder) …
static var BOSS_SONDE_SCHROT_PUMPE := 0.5           # … pumpt sie so lange hörbar …
static var BOSS_SONDE_SCHROT_ANTEIL := 0.5          # … so stark, Brakk fliegt zurück …
static var BOSS_SONDE_SCHROT_ZURUECK := 2.0         # … sie so weit, danach gleich das Sturzfeuer …
static var BOSS_SONDE_SCHROT_PAUSE := 6.0           # … und frühestens nach so langer Pause wieder
static var BOSS_SONDE_HEIL_SEK := 2.0               # Heil-Impuls (Phase 2, einmal): Kanal so lange …
static var BOSS_SONDE_HEIL_ANTEIL := 0.15           # … heilt so viel ihres Lebens …
static var BOSS_SONDE_HEIL_BRUCH := 0.08            # … nimmt sie im Kanal so viel ihres Lebens Schaden, bricht er ab
static var BOSS_SONDE_SCHEUCH_SEK := 10.0           # Scheuchfeld: so lange …
static var BOSS_SONDE_SCHEUCH_TAKT := 1.5           # … in diesem Takt eine Sprengung …
static var BOSS_SONDE_SCHEUCH_MARKE := 0.7          # … so lange vorher rot markiert …
static var BOSS_SONDE_SCHEUCH_RADIUS := 0.8         # … so groß (Radius in Feldern) …
static var BOSS_SONDE_SCHEUCH_ANTEIL := 0.35        # … so stark
static var BOSS_SONDE_RUF_ANSAGE := 1.0             # Verstärkungsruf (Phase 2, einmal, als letzter der Reihe) …
static var BOSS_SONDE_RUF_NACH := 3                 # … nach so vielen Angriffen in Phase 2 …
static var BOSS_SONDE_RUF_ZAHL := 3            # … so viele Eliten beamen in den Platz (bis zu so viele und eine mehr) …
## 19.12. Paul: Eliten der Sonde 7 – je Rolle (nemesis_sonde_eliten.gd)
static var BOSS_SONDE_VORHUT_LEBEN := 0.1           # Technogunner, Vorhut: Leben (Anteil ihres Lebens) …
static var BOSS_SONDE_VORHUT_SOLL := 4.5            # … sucht diesen Abstand (Felder) …
static var BOSS_SONDE_VORHUT_TEMPO := 2.4           # … läuft so schnell (Felder/s) …
static var BOSS_SONDE_VORHUT_ANSAGE := 0.65         # … sagt so lange vorher an (s) …
static var BOSS_SONDE_VORHUT_TAKT := 2.2            # … Pause nach einem Angriff (s) …
static var BOSS_SONDE_VORHUT_ANTEIL := 0.3          # … so stark je Welle, Granate, Schuss
static var BOSS_SONDE_SPERR_LEBEN := 0.075          # Plasmawerfer, Sperrfeuer: Leben (Anteil ihres Lebens) …
static var BOSS_SONDE_SPERR_SOLL := 6.5             # … sucht diesen Abstand (Felder) …
static var BOSS_SONDE_SPERR_TEMPO := 2.0            # … läuft so schnell (Felder/s) …
static var BOSS_SONDE_SPERR_ANSAGE := 0.4           # … sagt so lange vorher an (s) …
static var BOSS_SONDE_SPERR_TAKT := 3.2             # … Pause nach einem Angriff (s) …
static var BOSS_SONDE_SPERR_ANTEIL := 0.35          # … so stark je Welle, Granate, Schuss
static var BOSS_SONDE_WACHE_LEBEN := 0.055          # Scharfschütze, Wache: Leben (Anteil ihres Lebens) …
static var BOSS_SONDE_WACHE_SOLL := 9.0             # … sucht diesen Abstand (Felder) …
static var BOSS_SONDE_WACHE_TEMPO := 3.0            # … läuft so schnell (Felder/s) …
static var BOSS_SONDE_WACHE_ANSAGE := 0.8           # … sagt so lange vorher an (s) …
static var BOSS_SONDE_WACHE_TAKT := 2.6             # … Pause nach einem Angriff (s) …
static var BOSS_SONDE_WACHE_ANTEIL := 0.5           # … so stark je Welle, Granate, Schuss
static var BOSS_SONDE_ELITE_ERST := 0.9             # erster Angriff frühestens so lange nach dem Beamen …
static var BOSS_SONDE_ELITE_ZUGLEICH := 2           # … höchstens so viele zielen gleichzeitig (während die Sonde angreift: einer)
static var BOSS_SONDE_ELITE_KEGEL_GRAD := 34.0      # Vorhut: so breit ist der Kegel …
static var BOSS_SONDE_ELITE_KEGEL_ZAHL := 4         # … so viele Linien (die versetzte Welle eine weniger) …
static var BOSS_SONDE_ELITE_KEGEL_WELLEN := 3       # … so viele Wellen …
static var BOSS_SONDE_ELITE_KEGEL_NACH := 0.6      # … jede weitere so lange vorher angesagt …
static var BOSS_SONDE_ELITE_KEGEL_TEMPO := 10.0     # … so schnell (Felder/s)
static var BOSS_SONDE_ELITE_GRANATE_FLUG := 1.1     # Sperrfeuer: so lange fliegt die Granate, so lange liegt ihr Kreis …
static var BOSS_SONDE_ELITE_GRANATE_RADIUS := 1.0   # … so groß …
static var BOSS_SONDE_ELITE_BRAND_SEK := 3.5        # … danach brennt es so lange …
static var BOSS_SONDE_ELITE_BRAND_JE_SEK := 0.15    # … so stark je Sekunde
## 19.12. Paul: Sonde 7 – Schweben, Luftsturz, Strafing, Granaten, Tiefflug
static var BOSS_SONDE_WIPPEN := 0.07                # so weit hebt und senkt sie sich im Schweben (Felder) …
static var BOSS_SONDE_WIPPEN_SEK := 2.6             # … so lange dauert ein Auf und Ab
static var BOSS_SONDE_NEIGUNG := 11.0               # so weit neigt sie sich in Flugrichtung (Grad)
static var BOSS_SONDE_SCHUB_ANSAGE := 0.95          # Luftsturz: sie steigt, Kreis und wachsender Schatten am Ziel so lange …
static var BOSS_SONDE_SCHUB_ANSAGE_2 := 0.85        # … beim zweiten Sturz (Phase 2) so lange …
static var BOSS_SONDE_SCHUB_HOEHE := 3.0            # … so hoch steigt sie …
static var BOSS_SONDE_SCHUB_FLUG := 0.22            # … dann stürzt sie in dieser Zeit auf das Ziel …
static var BOSS_SONDE_SCHUB_RADIUS := 1.45          # … Radius des Kreises (Felder) …
static var BOSS_SONDE_SCHUB_ANTEIL := 1.0           # … so stark, mit Rückstoß …
static var BOSS_SONDE_SCHUB_VORHALT := 1.5          # … der zweite Sturz zielt höchstens so weit vor Brakk (Felder) …
static var BOSS_SONDE_SCHUB_BODEN := 1.6            # … und danach kniet sie so lange am Boden (ihr Fenster)
static var BOSS_SONDE_MG_ANSAGE := 0.8              # Strafing: die Linie am Boden liegt so lange …
static var BOSS_SONDE_MG_ANSAGE_2 := 0.7            # … die zweite, quer dazu (Phase 2), so lange …
static var BOSS_SONDE_MG_VOR := 3.5                 # … sie beginnt so weit vor Brakk (Felder) …
static var BOSS_SONDE_MG_HINTER := 4.0              # … endet so weit hinter ihm …
static var BOSS_SONDE_MG_BREITE := 0.9              # … ist so breit …
static var BOSS_SONDE_MG_TEMPO := 12.0              # … und die Einschläge laufen so schnell darüber (Felder/s) …
static var BOSS_SONDE_MG_ANTEIL := 0.7              # … so stark (je Linie höchstens ein Treffer)
static var BOSS_SONDE_STURZ_STEIGEN := 0.5          # Granaten: sie steigt so lange …
static var BOSS_SONDE_STURZ_HOEHE := 2.6            # … so hoch …
static var BOSS_SONDE_STURZ_ZAHL := 4               # … wirft so viele Granaten …
static var BOSS_SONDE_STURZ_ZAHL_WUT := 6           # … in Phase 2 so viele …
static var BOSS_SONDE_STURZ_TAKT := 0.26            # … in diesem Abstand, jede auf Brakks Stelle (Phase 2: jede zweite vor ihn) …
static var BOSS_SONDE_STURZ_FLUG := 0.85            # … der Bogen dauert so lange, so lange liegt der Zielkreis …
static var BOSS_SONDE_STURZ_RADIUS := 0.95          # … so groß (Felder) …
static var BOSS_SONDE_STURZ_ANTEIL := 0.45          # … je so stark …
static var BOSS_SONDE_STURZ_RUECK := 4.0            # … und der letzte Rückstoß trägt sie so weit zurück (auf die nächste Krone)
static var BOSS_SONDE_FLUG_ANSAGE := 1.0            # Tiefflug: die Bahn quer über den Platz liegt so lange …
static var BOSS_SONDE_FLUG_ANSAGE_2 := 0.85         # … beim Rückflug (Phase 2) so lange …
static var BOSS_SONDE_FLUG_TEMPO := 13.0            # … so schnell fliegt sie darüber (Felder/s) …
static var BOSS_SONDE_FLUG_HOEHE := 2.2             # … so hoch …
static var BOSS_SONDE_FLUG_BREITE := 2.4            # … so breit ist der Teppich …
static var BOSS_SONDE_FLUG_ABSTAND := 1.3           # … alle so viele Felder fällt eine Granate …
static var BOSS_SONDE_FLUG_FALL := 0.45             # … die so lange fällt …
static var BOSS_SONDE_FLUG_ANTEIL := 0.8            # … so stark (je Flug höchstens ein Treffer)
## Brakks Pistolen teilen sich EINEN Hitzewert. Voll = beide gesperrt (EgoModus.HITZE_SPERRE).
## Je Schuss die halbe Hitze, gekühlt wird je ruhender Pistole halb – wer im Wechsel feuert, kommt so weit wie vorher.
## false = vorher (jede Pistole eigene Hitze). static var, damit Messläufe beides vergleichen können.
static var BRAKK_HITZE_GETEILT := true
## Ausweichen (Classic und Rogue). Schüsse auf Brakk sind echte Geschosse (brakk_geschosse.gd); die
## 2D-Logik für alle anderen Figuren bleibt. Tempo in Feldern je Sekunde Echtzeit (Brakk läuft 3), Radien in Feldern.
const BRAKK_AUSWEICH_SCHADEN := {   # Schaden je Treffer auf Brakk – die Trefferquote sinkt, darum mehr (Paul 20.11.)
	"technogunner": 1.5, "sphaere": 1.5, "plasmawerfer": 2.0, "scharfschuetze": 1.5,
	"geschuetz": 1.5, "lanze": 1.5,
}   # alles andere (Batterie, Nahkampf, Schleudersteine): ×1
const BRAKK_GESCHOSS := {
	"laser": {"tempo": 14.0, "radius": 0.06, "dicke": 9.0},     # Technogunner
	"sph": {"tempo": 11.0, "radius": 0.08, "dicke": 11.0},      # Battlesphäre (Classic)
	"plasma": {"tempo": 4.5, "radius": 0.22, "dicke": 30.0, "einschlag": 0.6, "brand_sek": 2.0, "brand_anteil": 0.2},
	# Herausforderer – aus 8 Feldern mindestens 0,9 s unterwegs (Salve 0,94 s, Kugel 1,6 s)
	"hf_salve": {"tempo": 8.5, "radius": 0.12, "dicke": 15.0},
	"hf_bolzen": {"tempo": 8.5, "radius": 0.12, "dicke": 15.0},   # Boss-Präsenz 7: Salve des Scharfschützen (eigener Kopf, sonst wie hf_salve)
	"hf_leucht": {"tempo": 8.5, "radius": 0.12, "dicke": 15.0},   # Boss-Präsenz 7: Technogunner – Leuchtspur-Kugel (Minigun, Salven, Ringe)
	"hf_kugel": {"tempo": 5.0, "radius": 0.34, "dicke": 42.0, "einschlag": 1.5, "brand_sek": 0.0, "brand_anteil": 0.0},
	"hf_doppel": {"tempo": 8.5, "radius": 0.12, "dicke": 12.0},   # Vergeltung mit Brakks Pistolen
	"hf_plasma": {"tempo": 4.0, "radius": 0.22, "dicke": 26.0},   # C2: Plasmawerfer – Abpraller und Brandfächer (langsam, leuchtend)
}
const BRAKK_RUMPF := 0.18              # Brakks Trefferbereich (Radius in Feldern) – kleiner als sein Bild
const BRAKK_STREUUNG := 0.27           # seitliche Streuung des Zielpunkts (Felder, gleichverteilt ±) – stehend etwa 90 % Treffer
const BRAKK_VORHALT := 0.5             # Anteil, um den fliegende Geschosse Brakks Laufweg vorhalten (0 = auf die Stelle von jetzt); 20.11. (Paul): 50 %, sonst weicht Seitwärtslaufen allem aus
const BRAKK_SCHARF_ZIEL_SEK := 0.6     # Scharfschütze: so lange steht der rote Zielstrahl, dann Hitscan entlang der Linie
const BRAKK_SCHARF_BREITE := 0.12
const BRAKK_TURM_GLUEHEN := 0.3        # Geschütz- und Lanzenturm: Aufglühen, dann Schuss auf Brakks Position von davor
const BRAKK_TURM_BREITE := 0.1         # Geschützturm: halbe Breite des Schusses
const BRAKK_TUMBLE_DURCHLASS := 0.25   # Tumble: so lange (s) gehen Geschosse durch ihn hindurch (und er nimmt keinen Schaden)
const BRAKK_SPRUNG_BODEN := 0.45       # Sprung: Füße höher als das (Felder) – Bodengeschosse (Plasmaball, Brandfeld) verfehlen

## Battlesphäre schießt sich ein (19.11., Paul): Jeder Treffer auf ein Feld lässt Sphären, die auf dieses Feld schießen,
## schneller feuern – bis zu EINSCHUSS_MAX mehr Schüsse je Sekunde (also bis +50 % Schaden). Ohne Treffer kühlt das Feld ab.
const EINSCHUSS_JE_TREFFER := 0.08
const EINSCHUSS_MAX := 0.5
const EINSCHUSS_SEK := 2.0             # so lange ohne Sphärentreffer, dann ist das Feld wieder kalt
## Schildträger im Trupp mit Battlesphären (19.11.): bleibt so weit vor der nächsten Sphäre und läuft nicht davon.
const SCHILD_VORSPRUNG := 0.8          # Felder
# Spieler-Portraits für den Phantom-Modus (32×32). Der Index steht im Profil und in jedem Phantom –
# für neue Bilder nur die Dateien tauschen (oder hinten anhängen), die Reihenfolge bleibt.
const PORTRAITS: Array[String] = ["res://portraits/portrait_0.png", "res://portraits/portrait_1.png",
	"res://portraits/portrait_2.png", "res://portraits/portrait_3.png",
	# 12 weitere im selben Stil (PixelLab, Stil der ersten vier) – Soldaten, Aliens, Roboter
	"res://portraits/portrait_4.png", "res://portraits/portrait_5.png", "res://portraits/portrait_6.png",
	"res://portraits/portrait_7.png", "res://portraits/portrait_8.png", "res://portraits/portrait_9.png",
	"res://portraits/portrait_10.png", "res://portraits/portrait_11.png", "res://portraits/portrait_12.png",
	"res://portraits/portrait_13.png", "res://portraits/portrait_14.png", "res://portraits/portrait_15.png"]
# Mehrere Sanitäter auf demselben Ziel – Anteil des Heilwerts für den 1., 2., 3. … nach Abstand zum Ziel
# (die nächsten zuerst). Der letzte Eintrag gilt für alle weiteren. Gilt in allen Modi.
const SANITAETER_STAPEL: Array[float] = [1.0, 0.5, 0.25, 0.0]   # Anteil je Rang nach Abstand (vorher 1, 1, 1, 1, 0,5, 0,25, 0)
const SANI_HEIL_DECKEL := 0.03   # je Ziel höchstens so viel Maxleben je Sekunde aus allen Sanitätern (Feldlazarett, Chefarzt ausgenommen)
const FERNKAMPF_GEFECHT_TEMPO := 0.35   # Battlesphäre: solange sie schießt, läuft sie nur mit diesem Anteil ihres Tempos
# Platz auf dem Feld (15.11.): Felder sind nur das Wegraster. Einheiten stehen frei darin und halten Abstand nach ihrem Radius
# (Anteil einer Feldbreite). 16.11.: enger gepackt, damit in den schmalen Gängen viele Einheiten in ein Feld passen und sich
# darin verteilen (vorher 0,2 / 0,28 / 0,42 / 0,38, Truppen 0,2, Versatz 0,24): etwa 8 kleine, 4 mittlere oder 2 große je Feld.
const RADIUS_KLEIN := 0.13
const GEGNER_RADIUS := {"schild": 0.2, "sphaere": 0.2, "belagerung": 0.32, "schwarm": 0.28}   # alle anderen: RADIUS_KLEIN
const TRUPPE_RADIUS := 0.15              # eigene Bodentruppen
const ABSTAND_HAERTE := 10.0             # wie schnell Überlappungen aufgelöst werden (je Sekunde)
const ANKUNFT := 0.22                    # so nah (Felder) an einem Wegpunkt gilt ein Gegner als angekommen
const VERSATZ := 0.33                    # Zielpunkte je Gegner bis zu so weit (Felder) neben der Feldmitte (vorher 0,24)
const TRUPP_STAFFEL_SEK := 0.3        # ein Trupp aus der Zone geht als Kolonne los: alle so viele Sekunden einer (16.11.)
const DICHT_STAFFEL_SEK := 0.1         # "dicht": true – der Trupp läuft gemeinsam los
const LOCKER_STAFFEL_SEK := 0.9       # lockere Formation ("locker": true im Trupp) – mit so viel Abstand gehen sie los (gegen Flächenschaden)
# Panzerung (17.11.): "panzerung" bei einem Gegner = so viel weniger Schaden je Treffer, aber höchstens die Hälfte weg.
# Gilt nicht für Dauerschaden (Laser, Brandfeld). Große Treffer (Scharfschütze, Lanze, Batterie) merken sie kaum.
const PANZERUNG_MIN_ANTEIL := 0.5
const LOCKER_RADIUS := 0.6            # lockere Formation: Abstandsradius in Feldern (zwei Lockere halten gut 1 Feld Abstand)
const SCHILD_VORLAUF_SEK := 1.5         # gestaffelt: Schildträger gehen so viele Sekunden vor dem Rest ihres Trupps los
const SCHILD_FRONT_FAKTOR := 0.25   # Schildträger: Schüsse von vorn (innerhalb SCHILD_FRONT_WINKEL zur Laufrichtung) machen nur so viel Schaden
const SCHILD_FRONT_WINKEL := 60.0
const SCHILD_DECKUNG_BREITE := 0.6   # Schildabfangen: Fläche/Strahl von vorn trifft auch die, die direkt hinter ihm stehen, nur mit SCHILD_FRONT_FAKTOR – so viele Felder seitlich der Schusslinie ...
const SCHILD_DECKUNG_TIEFE := 2.0    # ... und bis zu so vielen Feldern hinter ihm


## Entworfene Runden: Zusammensetzung der Welle Nummer `nr` (ab 1).
## Ein Trupp läuft gemeinsam im Tempo seines langsamsten Mitglieds; ein Fahnenträger macht ihn um FAHNE_BONUS schneller.
# Die 20 Wellen als Pläne: je Runde ein Name und die Trupps in der Reihenfolge, in der sie kommen.
#   weg "l" = läuft, "w" = wird von der Wurf-Schleuder geworfen (immer 4)
#   pause = Sekunden mehr (oder weniger) als TRUPP_PAUSE vor diesem Trupp; −TRUPP_PAUSE = „Zange“: der Trupp kommt sofort
#           hinterher und der vorige wartet in der Zone, bis beide vollständig sind, dann laufen sie gemeinsam los (3.12.)
#   ausgang = "oben"/"unten": aus diesem Zonenausgang (seit 3.12. auch im normalen Spiel, nicht nur im Phantom-Modus)
#   dicht = der Trupp geht praktisch gleichzeitig los (DICHT_STAFFEL_SEK statt TRUPP_STAFFEL_SEK) · locker = weit gestaffelt
#   elite = dieser Typ kommt in dem Trupp einmal als Myriaden-Elite (Werte.ELITE_RUNDEN, Fähigkeit ELITE_FAEHIGKEIT)
#   konst = Name der Konstellation (nur Doku, Labor-Bericht) – Wellen v2 vom 3.12. (Paul), R1, R2, R7, R19, R20 unverändert
#   wenn  = "dock": Wurf, sobald ein Belagerungsturm andockt (weit weg von ihm) · "drohnen": sobald er 2 Myr-Drohnen abgesetzt hat (auf die Verteidiger am Turm)
#   jeder = nur in jedem n-ten Durchgang der letzten Runde
# Quelle: wellen-entwurf-20.xlsx (Blatt Trupps).
const WELLEN := {
	1: {"name": "Erste Rudel", "stufe": "Einführung", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund"]},
	]},
	2: {"name": "Rudel", "stufe": "Einführung", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund"]},
	]},
	3: {"name": "Zange", "stufe": "Kombination", "konst": "K2", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "ausgang": "unten", "pause": -3.0, "dicht": true},
		{"weg": "l", "typen": ["sphaere"]},
	]},
	4: {"name": "Rudel unter Feuer", "stufe": "Kombination", "konst": "K1", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "dicht": true},
		{"weg": "l", "typen": ["sphaere", "sphaere"], "pause": 2.0},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund"]},
	]},
	5: {"name": "Zange mit Fahne", "stufe": "Kombination", "konst": "K2", "trupps": [
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "ausgang": "unten", "pause": -3.0, "dicht": true},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "sphaere", "sphaere"]},
	]},
	6: {"name": "Schildwall", "stufe": "Einführung", "konst": "K3", "trupps": [
		{"weg": "l", "typen": ["schild", "hund", "hund", "hund", "hund"], "dicht": true},
		{"weg": "l", "typen": ["sphaere", "sphaere"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "elite": "hund"},
	]},
	7: {"name": "Kleiner Fahnensturm", "stufe": "Kombination", "trupps": [
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"], "pause": -2.0},
		{"weg": "l", "typen": ["sphaere", "sphaere"]},   # Balance: vorher 3 Sphären (Runde 7 war der häufigste frühe Abbruch), eine wandert nach Runde 8
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"]},
	]},
	8: {"name": "Sprengkommando", "stufe": "Einführung", "konst": "K6", "trupps": [
		{"weg": "l", "typen": ["fahne", "sprenger", "sprenger", "sprenger"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"]},
	]},
	9: {"name": "Schildwall und Zange", "stufe": "Kombination", "konst": "K3+K2", "trupps": [
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "hund"], "dicht": true},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "ausgang": "unten", "pause": -3.0, "dicht": true},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"]},
	]},
	10: {"name": "Über die Mauer", "stufe": "Einführung", "konst": "K1", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "dicht": true},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere", "sphaere"]},
		{"weg": "l", "typen": ["sprenger", "sprenger", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "hund", "hund", "hund", "hund"], "elite": "schild"},
	]},
	11: {"name": "Rauchvorhang", "stufe": "Einführung", "konst": "K5", "trupps": [
		{"weg": "l", "typen": ["rauch", "rauch"]},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["rauch", "sprenger", "sprenger"]},
		{"weg": "l", "typen": ["schild", "hund", "hund", "hund", "hund"]},
	]},
	12: {"name": "Schwarm", "stufe": "Einführung", "konst": "K8", "trupps": [
		{"weg": "l", "typen": ["schwarm", "sani", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"], "dicht": true},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "w", "typen": ["sprenger", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["rauch", "rauch", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund"]},
	]},
	13: {"name": "Belagerung", "stufe": "Einführung", "konst": "K7", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"], "wenn": "drohnen"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "hund", "hund", "hund", "hund", "hund", "hund"]},
	]},   # Trupp „Schild + 2 Sphären“ nach Runde 14 verschoben (Runde 13 Spitze, Runde 14 Atempause zu tief)
	14: {"name": "Lazarett", "stufe": "Einführung", "konst": "K4", "trupps": [
		{"weg": "l", "typen": ["schild", "hund", "hund", "hund", "sani", "sphaere", "sphaere"], "elite": "sani"},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "sani"]},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["rauch", "sprenger", "sprenger", "sprenger"]},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund"]},
	]},
	15: {"name": "Schildwall mit Lazarett", "stufe": "Prüfung", "konst": "K3+K4", "trupps": [
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "hund", "sani"], "dicht": true},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "sani", "hund", "hund", "hund"], "dicht": true},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["rauch"]},
	]},
	16: {"name": "Zange und Sprengung", "stufe": "Prüfung", "konst": "K2+K6", "trupps": [
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true},
		{"weg": "l", "typen": ["fahne", "sprenger", "sprenger", "sprenger", "hund", "hund"], "ausgang": "unten", "pause": -3.0},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung"]},
		{"weg": "w", "typen": ["hund", "hund", "hund"], "wenn": "drohnen"},
	]},
	17: {"name": "Rauch vor dem Schwarm", "stufe": "Prüfung", "konst": "K5+K8", "trupps": [
		{"weg": "l", "typen": ["rauch", "rauch", "schwarm", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "schild", "sani", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["sprenger", "sprenger", "sprenger", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund", "hund"]},
	]},
	18: {"name": "Belagerung mit Lazarett", "stufe": "Prüfung", "konst": "K7+K4", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung", "sani", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"], "wenn": "drohnen"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["schild", "schild", "sani", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung", "sprenger", "sprenger"], "elite": "sprenger"},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"], "wenn": "dock"},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund"]},
	]},
	19: {"name": "Generalprobe", "stufe": "Prüfung", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "locker": true},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["rauch", "sprenger", "sprenger"], "pause": -2.0},
		{"weg": "w", "typen": ["rauch", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["fahne", "hund", "hund", "hund"], "wenn": "dock"},
		{"weg": "l", "typen": ["rauch", "rauch", "sphaere", "sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["sprenger", "sprenger", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung"]},
		{"weg": "l", "typen": ["schild", "schild", "sani", "schwarm", "schwarm"]},
	]},
	# Runde 20 war deutlich leichter als die Generalprobe (Preis 1295 statt 2025). Aufgestockt um einen
	# Belagerungsturm, 6 Sphären und 3 Schwarmgeister auf 2015 – in jedem Durchgang, die Pausen wachsen dafür je Schleife
	# (ENDKAMPF_PAUSE_ZUWACHS). „nicht_brakk“: das Brakk-Finale bleibt beim alten Stand (main.naechste_welle).
	20: {"name": "Gegenangriff", "stufe": "Finale", "trupps": [
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["rauch", "sprenger", "sprenger"], "pause": -2.0},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere"]},
		{"weg": "l", "typen": ["belagerung"], "nicht_brakk": true},
		{"weg": "w", "typen": ["fahne", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["rauch", "rauch", "sphaere", "sphaere", "sphaere"]},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "locker": true, "nicht_brakk": true},
		{"weg": "w", "typen": ["sprenger", "sprenger", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "sani", "schwarm"]},
		{"weg": "l", "typen": ["schwarm", "schwarm", "schwarm"], "nicht_brakk": true},
		{"weg": "l", "typen": ["belagerung", "belagerung"], "jeder": 3},
	]},
}


## Runden des Normalmodus (samt Sandbox, Szenarien und Elitewellen), die von WELLEN abweichen; die übrigen kommen aus
## WELLEN. WELLEN bleibt die Grundtabelle für den Brakk-Modus und die Budgets des Phantom-Modus.
##   form = Aufstellung des Trupps (formation.gd: front, keil, kolonne) · elite: darf in mehreren Trupps einer Runde stehen
## Lernkurve: Jede Aufstellung und jede Elite kommt zuerst allein (Springer R6, Rammbock R10, Feldlazarett R14, Bohrer R18),
## danach im Verbund. 19.12. Paul
const WELLEN_NORMAL := {   # 19.12. Paul
	6: {"name": "Schildwall", "stufe": "Einführung", "trupps": [   # Schildfront allein, danach der Springer allein
		{"weg": "l", "typen": ["schild", "hund", "hund", "hund", "hund", "sphaere", "sphaere"], "form": "front"},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "elite": "hund"},
		{"weg": "l", "typen": ["hund", "hund"]},
	]},
	7: {"name": "Fahnensturm", "stufe": "Kombination", "trupps": [   # zwei Keile hintereinander
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil", "pause": -2.0},
		{"weg": "l", "typen": ["sphaere", "sphaere"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"]},
	]},
	8: {"name": "Abrisskommando", "stufe": "Einführung", "trupps": [   # Sprenger zuerst, die Kolonne läuft durch die Bresche
		{"weg": "l", "typen": ["fahne", "sprenger", "sprenger", "sprenger"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "form": "kolonne"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund"]},
	]},
	9: {"name": "Schildwall und Zange", "stufe": "Kombination", "trupps": [   # Front bindet, der Springer kommt über die Flanke
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "sphaere", "sphaere"], "form": "front"},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true, "elite": "hund"},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund"], "ausgang": "unten", "pause": -3.0, "dicht": true},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
	]},
	10: {"name": "Über die Mauer", "stufe": "Einführung", "trupps": [   # Rammbock allein, dazu die ersten Würfe
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "form": "kolonne"},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["schild", "hund", "hund", "hund", "hund", "hund"], "form": "front", "elite": "schild"},
		{"weg": "l", "typen": ["sprenger", "sprenger", "hund", "hund"]},
	]},
	11: {"name": "Nebelwand", "stufe": "Einführung", "trupps": [   # Rauch vorweg, dahinter die Front mit den Sphären
		{"weg": "l", "typen": ["rauch", "rauch"]},
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "hund", "sphaere", "sphaere", "sphaere", "sphaere"], "form": "front"},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "l", "typen": ["rauch", "sprenger", "sprenger", "hund", "hund"]},
	]},
	12: {"name": "Köder", "stufe": "Einführung", "trupps": [   # Ein Rudel lockt, der Schwarm kommt von der anderen Seite
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true},
		{"weg": "l", "typen": ["schwarm", "sani", "hund", "hund", "hund", "hund"], "ausgang": "unten"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "w", "typen": ["sprenger", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "hund"], "form": "front"},
		{"weg": "l", "typen": ["rauch", "rauch", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund"], "form": "keil"},
	]},
	13: {"name": "Belagerung", "stufe": "Einführung", "trupps": [   # Rammbock räumt den Weg für die Sprenger
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"], "form": "kolonne"},
		{"weg": "l", "typen": ["belagerung", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"], "wenn": "drohnen"},
		{"weg": "l", "typen": ["schild", "sprenger", "sprenger", "sprenger", "hund", "hund"], "form": "front", "elite": "schild"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
	]},
	14: {"name": "Lazarett", "stufe": "Einführung", "trupps": [   # Feldlazarett allein, hinter der Schildfront
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "sphaere", "sphaere", "sani"], "form": "front", "elite": "sani"},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "form": "kolonne"},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund", "sani"], "form": "keil"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["rauch", "sprenger", "sprenger", "sprenger"]},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund"]},
	]},
	15: {"name": "Schildwall mit Lazarett", "stufe": "Prüfung", "trupps": [   # Vorhut, Hauptmacht mit Lazarett, Nachhut über die Flanke
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "l", "typen": ["schild", "schild", "schild", "hund", "hund", "hund", "hund", "hund", "sani"], "form": "front", "elite": "sani"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true, "elite": "hund"},
		{"weg": "l", "typen": ["schild", "sphaere", "sphaere", "sphaere", "sani"], "form": "front"},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["rauch", "hund", "hund", "hund"]},
	]},
	16: {"name": "Zange und Sprengung", "stufe": "Prüfung", "trupps": [   # Abrisskommando in der Zange: Kolonne oben, Rammbock mit Sprengern unten
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "form": "kolonne", "ausgang": "oben"},
		{"weg": "l", "typen": ["schild", "sprenger", "sprenger", "sprenger", "hund", "hund"], "form": "front", "ausgang": "unten", "pause": -3.0, "elite": "schild"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "hund"], "form": "front"},
		{"weg": "l", "typen": ["belagerung", "sani"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"], "wenn": "drohnen"},
	]},
	17: {"name": "Nebelwand vor dem Schwarm", "stufe": "Prüfung", "trupps": [   # Rauch deckt Schwarm und Front, der Springer geht über die Flanke
		{"weg": "l", "typen": ["rauch", "rauch", "schwarm", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "sphaere", "sphaere", "sphaere", "sani"], "form": "front", "elite": "sani"},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true, "elite": "hund"},
		{"weg": "l", "typen": ["sprenger", "sprenger", "hund", "hund", "hund", "hund"], "form": "kolonne"},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund", "hund"]},
	]},
	18: {"name": "Belagerung mit Lazarett", "stufe": "Prüfung", "trupps": [   # Bohrer allein unter den Eliten, zwei Belagerungstürme
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "l", "typen": ["belagerung", "sani", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"], "wenn": "drohnen"},
		{"weg": "l", "typen": ["sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "locker": true},
		{"weg": "l", "typen": ["schild", "schild", "schild", "hund", "hund", "hund", "sani"], "form": "front"},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "l", "typen": ["belagerung", "sprenger", "sprenger"], "elite": "sprenger"},
		{"weg": "w", "typen": ["hund", "hund", "hund", "hund"], "wenn": "dock"},
		{"weg": "l", "typen": ["schwarm", "hund", "hund", "hund", "hund"]},
	]},
	19: {"name": "Generalprobe", "stufe": "Prüfung", "trupps": [   # alle Aufstellungen und alle vier Eliten
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund", "hund", "hund"], "locker": true},
		{"weg": "l", "typen": ["fahne", "hund", "hund", "hund", "hund", "hund"], "form": "keil"},
		{"weg": "l", "typen": ["schild", "sprenger", "sprenger", "hund", "hund"], "form": "front", "elite": "schild"},
		{"weg": "w", "typen": ["rauch", "hund", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung", "hund", "hund", "hund", "hund"]},
		{"weg": "w", "typen": ["fahne", "hund", "hund", "hund"], "wenn": "dock"},
		{"weg": "l", "typen": ["schild", "schild", "rauch", "rauch", "sphaere", "sphaere", "sphaere", "sphaere", "sani"], "form": "front", "elite": "sani"},
		{"weg": "l", "typen": ["hund", "hund", "hund", "hund", "hund", "hund"], "ausgang": "oben", "dicht": true, "elite": "hund"},
		{"weg": "w", "typen": ["sprenger", "sprenger", "hund", "hund"]},
		{"weg": "l", "typen": ["belagerung", "sprenger"], "elite": "sprenger"},
		{"weg": "l", "typen": ["schild", "sani", "schwarm", "schwarm"], "form": "front"},
	]},
}
const FORM_REIHE := 0.95     # Felder zwischen zwei Reihen einer Aufstellung, 19.12. Paul
const FORM_QUER := 0.42     # Felder von der Mitte zum Rand der Reihe, 19.12. Paul


## Eine Welle: was kommt, in welcher Reihenfolge, was wird geworfen. `variante` und `wurf_nr` gibt es nur noch der alten Aufrufe wegen.
static func welle(nr: int, _variante: int = 0, _wurf_nr: int = -1) -> Dictionary:
	var w := welle_aus_plan(wellen_plan(nr), plan_runde(nr))
	var p: Dictionary = KARTE_PLAN_WELLEN.get(nr, {})
	if p.has("leben"):
		w["leben_faktor"] = clampf(float(p["leben"]), 0.1, 20.0)   # das Szenario setzt die Zähigkeit selbst
	return w


## Zu welcher Runde des normalen Spiels gehört Runde `nr`? Bei einer Welle aus dem Pool die Nummer ihres
## Plans – danach richten sich Checkpoints, Schleudern, Wurf-Schleuder, Sprenger und Grund-Leben. Sonst `nr` selbst.
static func plan_runde(nr: int) -> int:
	var p: Dictionary = KARTE_PLAN_WELLEN.get(nr, {})
	return maxi(nr, int(p.get("plan", nr))) if not p.is_empty() else nr


## Ansage in der Bauphase vor Runde `nr`: Text der Szenario-Welle, sonst die neuen Gegner des normalen Spiels.
static func ansage(nr: int) -> String:
	if KARTE_PLAN_WELLEN.has(nr):
		return Sprache.t(str((KARTE_PLAN_WELLEN[nr] as Dictionary).get("ansage", "")))
	var text := Sprache.t(str(NEUHEITEN.get(nr, "")))
	var formen := Formation.namen(wellen_plan(nr))
	if not formen.is_empty():
		text = (text + "\n" if text != "" else "") + Sprache.t("Aufstellung: %s") % ", ".join(formen)
	for typ in elite_typen(nr):   # Myriaden-Elite: Name und kurzer Satz, der lange Text steht in [I]
		var f := str(ELITE_FAEHIGKEIT[typ])
		text = (text + "\n" if text != "" else "") + Sprache.t("Elite: %s – %s Nachlesen: [I]") % [Sprache.t(str(ELITE_NAMEN[f])), Sprache.t(str(ELITE_KURZ[f]))]
	return text


## Gegnertyp, der in Runde `nr` als Myriaden-Elite kommt ("" = keiner) – laut Plan der Runde, nur in ELITE_RUNDEN.
static func elite_typ(nr: int) -> String:
	var alle := elite_typen(nr)
	return "" if alle.is_empty() else alle[0]


## Alle Gegnertypen, die in Runde `nr` als Elite kommen, in der Reihenfolge der Trupps.
static func elite_typen(nr: int) -> Array[String]:
	var aus: Array[String] = []
	if plan_runde(nr) in ELITE_RUNDEN:
		for t: Dictionary in wellen_plan(nr).get("trupps", []):
			var typ := str(t.get("elite", ""))
			if ELITE_FAEHIGKEIT.has(typ) and not aus.has(typ):
				aus.append(typ)
	return aus


## Ein Plan aus der Grundtabelle (`grund`: Brakk-Modus, Phantom-Budgets) oder mit den Runden des Normalmodus.
static func _tabelle(nr: int, grund: bool) -> Dictionary:
	return WELLEN[nr] if grund or not WELLEN_NORMAL.has(nr) else WELLEN_NORMAL[nr]


## Entworfener Plan der Runde. Die letzte Runde der Karte ist immer der Gegenangriff (Plan 20), auch bei 10 oder 15 Runden.
static func wellen_plan(nr: int, grund: bool = false) -> Dictionary:
	if KARTE_PLAN_WELLEN.has(nr):
		var p: Dictionary = KARTE_PLAN_WELLEN[nr]
		var plan: Dictionary = _tabelle(int(p["plan"]), grund).duplicate()
		if str(p.get("name", "")) != "":
			plan["name"] = str(p["name"])   # das Szenario gibt der Welle einen eigenen Namen
		return plan
	if ziel() != "gegenangriff":
		# ohne Gegenangriff keine Schleifen-Welle – nach Runde 19 kehren die späten Pläne 10–19 wieder
		if nr <= STANDARD_RUNDEN - 1:
			return _tabelle(clampi(nr, 1, STANDARD_RUNDEN - 1), grund)
		return _tabelle(10 + (nr - STANDARD_RUNDEN) % 10, grund)
	if nr >= LETZTE_RUNDE:
		return WELLEN[STANDARD_RUNDEN]
	return _tabelle(clampi(nr, 1, STANDARD_RUNDEN), grund)


## Wellenstil eines Szenarios (Regelpaket „wellenstil“) – ändert die Zusammensetzung der
## entworfenen Wellen, nicht die Zahlen (die stellt die Härte). Eigene Wellen je Runde bleiben unberührt.
## [Schlüssel, Name, Text, Gewicht für die geschätzte Schwierigkeit]
const WELLENSTILE: Array = [
	["", "Wie im Spiel", "Die entworfenen Wellen des normalen Spiels.", 0.0],
	["schwaerme", "Schwärme", "Mehr, aber leichtere Gegner: jeder Trupp bekommt Hunde dazu, alle etwas weniger Leben.", 0.3],
	["gepanzert", "Gepanzert", "Jeder dritte Gegner kommt als Schildträger, alle etwas zäher.", 0.5],
	["belagerung", "Belagerung", "Sprenger in jedem Trupp, ab Runde 4 jede vierte Runde ein Belagerungsturm.", 0.5],
	["steigend", "Steigend", "Beginnt sanft und wird jede Runde zäher; jede fünfte Runde ein Gegner mehr je Trupp.", 0.5],
]


static func _wellenstil_eintrag(schluessel: String) -> Array:
	for st: Array in WELLENSTILE:
		if st[0] == schluessel:
			return st
	return WELLENSTILE[0]


static func wellenstil_name(schluessel: String) -> String:
	return Sprache.t(str(_wellenstil_eintrag(schluessel)[1]))


static func wellenstil_text(schluessel: String) -> String:
	return Sprache.t(str(_wellenstil_eintrag(schluessel)[2]))


static func wellenstil_gewicht(schluessel: String) -> float:
	return float(_wellenstil_eintrag(schluessel)[3])


## Welle (Format von welle_aus_plan) im Wellenstil der Karte; ohne Stil unverändert.
static func wellenstil_anwenden(w: Dictionary, nr: int) -> Dictionary:
	var stil := str(KARTE_REGELN.get("wellenstil", ""))
	if stil == "" or not w.has("trupps"):
		return w
	var d: Dictionary = w.duplicate(true)
	var trupps: Array = d["trupps"]
	var lf := float(d.get("leben_faktor", 1.0))
	match stil:
		"schwaerme":
			for t: Array in trupps:
				for i in maxi(1, t.size() / 2):
					t.append("hund")
			lf *= 0.85
		"gepanzert":
			for t: Array in trupps:
				for i in t.size():
					if i % 3 == 2 and str(t[i]) not in ["belagerung", "schild"]:
						t[i] = "schild"
			lf *= 1.1
		"belagerung":
			for t: Array in trupps:
				t.append("sprenger")
			if nr >= 4 and nr % 4 == 0 and not trupps.is_empty():
				(trupps[0] as Array).append("belagerung")
		"steigend":
			lf *= 0.8 + 0.03 * float(nr - 1)
			if nr % 5 == 0:
				for t: Array in trupps:
					if not t.is_empty():
						t.append(t[0])
	d["leben_faktor"] = snappedf(lf, 0.05)
	# Gruppen (Anzeige der nächsten Welle) aus den Trupps neu zählen
	var anzahl := {}
	for t: Array in trupps:
		for typ: Variant in t:
			anzahl[str(typ)] = int(anzahl.get(str(typ), 0)) + 1
	for t: Array in d.get("wurf", []):
		for typ: Variant in t:
			anzahl[str(typ)] = int(anzahl.get(str(typ), 0)) + 1
	var gruppen: Array = []
	for typ: String in ["hund", "sphaere", "fahne", "sprenger", "rauch", "belagerung", "schild", "sani", "schwarm"]:
		if anzahl.has(typ):
			gruppen.append({"typ": typ, "anzahl": anzahl[typ]})
	d["gruppen"] = gruppen
	return d


## Plan ohne die Trupps, die `schluessel` tragen (z. B. „nicht_brakk“).
static func plan_ohne(plan: Dictionary, schluessel: String) -> Dictionary:
	var p := plan.duplicate()
	p["trupps"] = (plan["trupps"] as Array).filter(func(t: Dictionary) -> bool: return not bool(t.get(schluessel, false)))
	return p


## Dasselbe für einen beliebigen Plan im Format von WELLEN (Phantom-Modus: der Plan eines Spielers).
static func welle_aus_plan(plan: Dictionary, nr: int) -> Dictionary:
	var anzahl := {}
	var trupps: Array = []     # zu Fuß: je Trupp die Typen
	var pausen: Array = []     # Sekunden mehr/weniger als TRUPP_PAUSE vor dem Trupp
	var ausgaenge: Array = []  # Phantom-Modus: wo der Trupp aus der Zone kommt
	var jeder: Array = []      # nur in jedem n-ten Durchgang (letzte Runde)
	var wurf: Array = []       # geworfen: je Trupp die Typen
	var locker: Array = []     # lockere Formation je Trupp
	var dicht: Array = []      # gemeinsam losgehen
	var formen: Array = []     # Aufstellung (formation.gd)
	var eliten: Array = []     # Typ, der in diesem Trupp als Elite kommt ("" = keiner)
	var wurf_info: Array = []  # dazu: nach wie vielen Lauf-Trupps frühestens, und der Auslöser
	var ohne_wurf := OS.get_environment("TD_OHNE_WURF") != ""   # nur für Testläufe
	var start := 1.0           # Sekunde, ab der der erste Trupp zu Fuß erscheint
	for t: Dictionary in plan["trupps"]:
		var typen: Array = (t["typen"] as Array).duplicate()
		if typen.is_empty():
			continue
		for typ: String in typen:
			anzahl[typ] = int(anzahl.get(typ, 0)) + 1
		if t["weg"] == "w" and not ohne_wurf:
			wurf.append(typen)
			var info := {"nach": trupps.size(), "wenn": t.get("wenn", "")}
			if t.has("zeit") and str(t.get("wenn", "")) == "":
				# Phantom-Modus: der Angreifer hat den Wurf auf eine feste Sekunde gelegt
				info["nach"] = 0
				info["zeit"] = float(t["zeit"])
			if t.has("ziel"):
				info["ziel"] = t["ziel"]   # Phantom-Modus: der Angreifer hat das Landefeld selbst gewählt
			wurf_info.append(info)
		else:
			if trupps.is_empty() and t.has("start"):
				start = maxf(0.0, float(t["start"]))
			trupps.append(typen)
			pausen.append(float(t.get("pause", 0.0)))
			ausgaenge.append(str(t.get("ausgang", "")))
			jeder.append(int(t.get("jeder", 1)))
			locker.append(bool(t.get("locker", false)))
			dicht.append(bool(t.get("dicht", false)))
			formen.append(str(t.get("form", "")))
			eliten.append("boss:" + str(t["boss"]) if str(t.get("boss", "")) != "" else str(t.get("elite", "")))   # Phantom: Boss-Karte
	var gruppen: Array = []
	for typ: String in ["hund", "sphaere", "fahne", "sprenger", "rauch", "belagerung", "schild", "sani", "schwarm"]:
		if anzahl.has(typ):
			gruppen.append({"typ": typ, "anzahl": anzahl[typ]})
	return {
		"name": plan["name"],
		"gruppen": gruppen,
		"trupps": trupps,
		"pausen": pausen,
		"ausgaenge": ausgaenge,   # Phantom-Modus: Ausgang je Trupp ("" = Hauptlinie, "oben", "unten")
		"jeder": jeder,
		"locker": locker,
		"dicht": dicht,
		"formen": formen,
		"eliten": eliten,
		"konst": str(plan.get("konst", "")),
		"wurf": wurf,
		"wurf_info": wurf_info,
		"wurf_frei": bool(plan.get("wurf_frei", false)),   # Phantom-Modus: die Wurf-Schleuder wartet am Rundenanfang nicht
		"leben_faktor": snappedf(1.0 + LEBEN_JE_RUNDE * (mini(nr, LETZTE_RUNDE - 1) - 1), 0.1),   # Runde 20 erst wie 19; Endkampf setzt main.gd
		"abstand": 0.7,            # Sekunden zwischen zwei Gegnern
		"start": start,            # erster Trupp zu Fuß ab dieser Sekunde (Taktikplaner; sonst 1)
	}


## Balance: Gegenangriff und HQ wachsen mit der Rundenzahl der Karte. Bei 20 Runden genau ENDKAMPF_LEBEN und HQ_LEBEN;
## bei 10/15 Runden im Verhältnis des Leben-Faktors der vorletzten Runde (10 Runden: ×1,2 statt ×2,2 und 850 HQ-Leben).
static func endkampf_anteil() -> float:
	return (1.0 + LEBEN_JE_RUNDE * (LETZTE_RUNDE - 2)) / (1.0 + LEBEN_JE_RUNDE * (STANDARD_RUNDEN - 2))


static func endkampf_leben() -> float:
	if KARTE_REGELN.has("endkampf_leben"):
		return clampf(float(KARTE_REGELN["endkampf_leben"]), 0.1, 20.0)   # vom Szenario vorgegeben
	return snappedf(ENDKAMPF_LEBEN * endkampf_anteil(), 0.1)


static func hq_leben() -> float:
	if KARTE_REGELN.has("hq_leben"):
		return clampf(float(KARTE_REGELN["hq_leben"]), 50.0, 99999.0)   # vom Szenario vorgegeben
	return snappedf(HQ_LEBEN * endkampf_anteil(), 50.0)


## Extra-Reichweite einer Einheit in der Stellung (je Einheit verschieden).
static func stellung_bonus(daten: Dictionary) -> float:
	return daten.get("stellung_bonus", POSTEN_REICHWEITE_BONUS)


## `nr` = Runde, an deren Ende verzinst wird (28.11.: Economy-Modelle können Zinsen erst später freigeben).
static func zinsen(budget: int, nr: int) -> int:
	if nr < ZINS_AB_RUNDE:
		return 0
	var eigen: Variant = af("zins_staffel")
	if eigen is Array:
		return _staffel_zins(budget, eigen as Array, PAUL_ZINS_PLUS)   # eigene Staffel des Anführers
	if not ZINS_STAFFEL.is_empty():
		return _staffel_zins(budget)
	return mini(int(budget / float(ZINS_SCHRITT)), zins_stufen()) * ZINS_JE_SCHRITT   # Zinsdeckel je Anführer


## Gestaffelte Zinsen – für jeden Block des Kontostands sein Satz, die Summe abgerundet.
static func _staffel_zins(budget: int, staffel: Array = [], plus: float = 0.0) -> int:
	var summe := 0.0
	var unten := 0
	for block: Array in (staffel if not staffel.is_empty() else ZINS_STAFFEL):
		var oben := int(block[0])
		summe += maxi(0, mini(budget, oben) - unten) * (float(block[1]) + plus)
		unten = oben
	return floori(summe + 0.000001)   # 0,05 · 100 darf nicht als 4,999… enden


## Was am Ende von Runde `nr` wirklich gezahlt wird – mit Leck-Sperre und Checkpoint-Anteil eines Modells.
## `leck` = in dieser Runde ging ein Leben verloren; `eigene` / `alle` = Checkpoints am Rundenende. Ohne Modell = zinsen().
static func zins_ende(budget: int, nr: int, leck: bool, eigene: int, alle: int) -> int:
	if ZINS_LECK_SPERRE and leck:
		return 0
	var z := zinsen(budget, nr)
	if ZINS_CP_FAKTOR and alle > 0 and plan_runde(nr) >= CHECKPOINTS_AB_WELLE:
		z = z * clampi(eigene, 0, alle) / alle   # abgerundet
	return z


## Gelten neue Zinsregeln eines Modells? (dann sagt das Spiel am Rundenende, woraus die Zinsen entstanden)
static func zins_regeln_neu() -> bool:
	return not ZINS_STAFFEL.is_empty() or ZINS_LECK_SPERRE or ZINS_CP_FAKTOR


## Abrechnung der gesammelten Beute am Rundenende. `verloren` = in dieser Runde verlorene Leben.
## Ergebnis: {"zahlt": ausgezahlt (abgerundet), "abzug": nicht ausgezahlt, "prozent": Abzug in Prozent}.
static func beute_abrechnung(gesammelt: int, verloren: int) -> Dictionary:
	var anteil := clampf(minf(maxi(verloren, 0) * BEUTE_ABZUG_JE_LEBEN, BEUTE_ABZUG_MAX), 0.0, 1.0)
	var zahlt := floori(gesammelt * (1.0 - anteil) + 0.000001)
	return {"zahlt": zahlt, "abzug": gesammelt - zahlt, "prozent": roundi(anteil * 100.0)}


static func wellen_bonus(nr: int) -> int:
	if not BONUS_LISTE.is_empty():
		return BONUS_LISTE[clampi(nr, 1, BONUS_LISTE.size()) - 1]
	return BONUS_JE_WELLE + BONUS_ZUWACHS * nr + BONUS_MITTE_ZUWACHS * maxi(0, nr - BONUS_MITTE_AB + 1) + int(BONUS_EXTRA.get(nr, 0)) \
			+ BONUS_SPAET_ZUWACHS * maxi(0, nr - BONUS_SPAET_AB + 1)


# --- 29.11. Stufen v2 / 30.11. Standardregeln des Normalmodus -----------------------------------------------------
## Seit 30.11. Standard in Normalspiel, Sandbox und Phantom-Modus (alle Anführer): Economy B2 (STANDARD_MODELL) und
## Stufen v2 für alle drei Truppen. Die Grundwerte in dieser Datei bleiben das alte Spiel – es gilt weiter im
## Brakk-Mode Classic und in Befehl 24 (dort ruft main experimente_ein() nie auf). 07.12.: das Tutorial läuft seitdem
## mit den Regeln des Normalmodus.
## Gefragt wird immer Werte.v2(truppe): das gilt nur für die laufende Partie. Abweichen können nur das Labor
## (modelle=, stufen=tg,sc,pw oder stufen=keine; Umgebung TD_MODELL/TD_STUFEN) und Modell-Dateien mit STUFEN_V2 –
## dann ist es ein Experiment (experiment_aktiv()): kein Phantom, keine Rangliste, kein Profil, keine Erfolge.
const STUFEN_TRUPPEN: Array[String] = ["technogunner", "scharfschuetze", "plasmawerfer"]
const STUFEN_KURZ := {"tg": "technogunner", "sc": "scharfschuetze", "pw": "plasmawerfer"}
const STANDARD_MODELL := "B2"   # Economy des Normalmodus (labor/modelle/B2.json)   # sprache: fest
static var STUFEN_V2 := {"technogunner": false, "scharfschuetze": false, "plasmawerfer": false}
static var stufen_vorgabe: Array[String] = []
static var stufen_vorgabe_gesetzt := false   # Labor/Test gibt stufen= vor (auch „keine“) – sonst gelten alle drei
static var _v2 := {}                 # in der laufenden Partie eingeschaltete Truppen
static var _modell_vom_standard := false   # das Standardmodell hat experimente_ein() geladen (wird wieder zurückgenommen)
static var _modell_stufen_gesetzt := false # das geladene Modell gibt STUFEN_V2 selbst vor
static var _standard_partie := false       # die Partie läuft mit den Regeln des Normalmodus (Standard oder Abweichung)
static var _abweichung := false            # … und weicht vom Standard ab (= Experiment)


## Gilt die neue Stufen-Regel für diese Truppe in der laufenden Partie?
static func v2(typ: String) -> bool:
	return _v2.has(typ)


## Ist in der laufenden Partie für irgendeine Truppe Stufen v2 an?
static func stufen_aktiv() -> bool:
	return not _v2.is_empty()


## Läuft die Partie mit Regeln, die vom Standard abweichen (30.11.: Standard = B2 + Stufen v2 im Normalspiel, alte Regeln
## im Brakk-Mode/Befehl 24/Tutorial)? Dann hinterlässt sie keine Spuren (Phantom, Rangliste, Profil, Erfolge).
static func experiment_aktiv() -> bool:
	return _abweichung or (not _standard_partie and modell_name != "")


## "tg,sc", "alle" oder "keine" → Truppen-Namen; Unbekanntes wird überlesen.
static func stufen_liste(text: String) -> Array[String]:
	var aus: Array[String] = []
	for teil in text.split(",", false):
		var t := teil.strip_edges()
		if t == "alle":
			aus.assign(STUFEN_TRUPPEN)
			return aus
		var typ := str(STUFEN_KURZ.get(t, t))
		if STUFEN_TRUPPEN.has(typ) and not aus.has(typ):
			aus.append(typ)
	return aus


## Zurück zu den alten Regeln (Brakk-Mode, Befehl 24, Tutorial, Startmenü); ein vom Standard geladenes Modell wird
## wieder zurückgenommen, ein vom Labor geladenes (TD_MODELL) bleibt.
static func experimente_aus() -> void:
	_v2 = {}
	_standard_partie = false
	_abweichung = false
	if _modell_vom_standard:
		_modell_vom_standard = false
		modell_zuruecksetzen()
	if _brakk_zins:
		_brakk_zins = false
		var standard := modell_standard()
		var s: GDScript = Werte
		for n in BRAKK_ZINS_SCHLUESSEL:
			var v: Variant = standard[n]
			s.set(n, v.duplicate(true) if v is Array else v)


## Brakk-Modus Classic: Zinsen wie im Normalmodus (Staffel, Leck-Sperre, Checkpoint-Anteil aus STANDARD_MODELL),
## alles andere bleibt bei den Brakk-Regeln. Ein Labor-Modell (TD_MODELL) hat Vorrang.
const BRAKK_ZINS_SCHLUESSEL: Array[String] = ["ZINS_STAFFEL", "ZINS_AB_RUNDE", "ZINS_LECK_SPERRE", "ZINS_CP_FAKTOR"]
static var _brakk_zins := false

static func brakk_zins_ein() -> void:
	if modell_name != "" or _brakk_zins:
		return
	var gelesen := _lies_modell(STANDARD_MODELL)
	if gelesen.has("fehler"):
		return
	modell_standard()   # Standardwerte merken, bevor etwas geändert wird
	var s: GDScript = Werte
	for n in BRAKK_ZINS_SCHLUESSEL:
		if (gelesen["werte"] as Dictionary).has(n):
			var v: Variant = gelesen["werte"][n]
			s.set(n, v.duplicate(true) if v is Array else v)
	_brakk_zins = true


## Beginn einer Partie mit den Regeln des Normalmodus (Normalspiel, Sandbox, Phantom-Verteidigung): Standard, außer das
## Labor gibt Modell (TD_MODELL) oder Stufen (TD_STUFEN, auch „keine“) vor oder das Modell setzt STUFEN_V2.
static func experimente_ein() -> void:
	experimente_aus()
	if modell_name == "":
		_modell_vom_standard = lade_modell(STANDARD_MODELL) == ""
	for typ in STUFEN_TRUPPEN:
		var an := true
		if stufen_vorgabe_gesetzt:
			an = stufen_vorgabe.has(typ)
		elif _modell_stufen_gesetzt:
			an = bool(STUFEN_V2.get(typ, false))
		if an:
			_v2[typ] = true
	_standard_partie = true
	_abweichung = _weicht_ab()


static func _weicht_ab() -> bool:
	return modell_name != STANDARD_MODELL or _v2.size() != STUFEN_TRUPPEN.size()


## Regeln der laufenden Partie für Zwischenstand, Bauprotokoll und Phantom ({"stufen": [], "modell": ""} = alte Regeln).
static func regeln_stand() -> Dictionary:
	return {"stufen": _v2.keys(), "modell": modell_name, "balance": BALANCE_STAND}


## Stand für das Bauprotokoll (Schlüssel „experiment“); {} = ohne Abweichung vom Standard.
static func experimente_stand() -> Dictionary:
	if not experiment_aktiv():
		return {}
	return regeln_stand()


## Zwischenstand fortsetzen oder Phantom nachspielen: genau die Regeln von damals ({} oder leer = alte Regeln).
static func experimente_herstellen(stand: Dictionary) -> void:
	experimente_aus()
	var m := str(stand.get("modell", ""))
	if m != "" and modell_name == "":
		_modell_vom_standard = lade_modell(m) == ""
	for typ: Variant in stand.get("stufen", []):
		if STUFEN_TRUPPEN.has(str(typ)):
			_v2[str(typ)] = true
	_standard_partie = m != "" or not _v2.is_empty()
	_abweichung = _standard_partie and _weicht_ab()


## Phantom-Angriff – nur die Stufen-Regeln des aufgenommenen Baus, alte Economy, kein Experiment (der Angreifer
## hat sein festes Budget; Erfolge wie „Einbrecher“ zählen).
static func stufen_herstellen(stufen: Array) -> void:
	experimente_aus()
	for typ: Variant in stufen:
		if STUFEN_TRUPPEN.has(str(typ)):
			_v2[str(typ)] = true


# --- Economy-Modelle (28.11., Balance-Labor) ---------------------------------------------------------------------
## Eine Modell-Datei (labor/modelle/<name>.json) überschreibt einzelne Werte aus dieser festen Liste; was fehlt, bleibt
## Standard. Schlüssel mit „_“ davor sind Notizen. Geladen wird mit Werte.lade_modell(name oder Pfad) oder beim Start
## über die Umgebungsvariable TD_MODELL (wie TD_KARTE_NAME). Anführer mit eigenem Wert (Irrtürmer: Startpaket, Paul:
## Zinsdeckel) behalten ihren.
const MODELL_ORDNER := "res://labor/modelle/"
const MODELL_SCHLUESSEL: Array[String] = ["STANDARD_BUDGET", "WAELLE_AB_WELLE", "STARTPAKET_WAELLE", "BONUS_JE_WELLE", "BONUS_ZUWACHS", "BONUS_EXTRA", "ZINS_STUFEN", "ZINS_JE_SCHRITT", "KOSTEN_FABRIK", "KOSTEN_FABRIK_PROZENT", "KOSTEN_WALL", "KOSTEN_STELLUNG", "KOSTEN_STUFE", "KOSTEN_TURM", "KOSTEN_TURM_STUFE", "KOSTEN_BATTERIE", "KOSTEN_KOMMANDANT", "KOSTEN_PANZER", "NACHSCHUB_WAELLE", "NACHSCHUB_STELLUNGEN", "NACHSCHUB_WAELLE_VERFALLEN", "ZINS_AB_RUNDE", "BONUS_SPAET_AB", "BONUS_SPAET_ZUWACHS", "BONUS_LISTE", "ZINS_STAFFEL", "ZINS_LECK_SPERRE", "ZINS_CP_FAKTOR", "BONUS_JE_CHECKPOINT", "PRAEMIE_FAKTOR", "STUFEN_V2", "PRAEMIE_AM_ENDE", "BEUTE_ABZUG_JE_LEBEN", "BEUTE_ABZUG_MAX"]   # sprache: fest
static var modell_name := ""        # "" = kein Modell geladen
static var _modell_standard := {}


static func modell_pfad(name_oder_pfad: String) -> String:
	if name_oder_pfad.ends_with(".json"):
		return name_oder_pfad
	return MODELL_ORDNER + name_oder_pfad + ".json"


## Die Werte ohne Modell (beim ersten Aufruf gemerkt – vor jeder Änderung).
static func modell_standard() -> Dictionary:
	if _modell_standard.is_empty():
		var s: GDScript = Werte
		for n: String in MODELL_SCHLUESSEL:
			var v: Variant = s.get(n)
			_modell_standard[n] = v.duplicate(true) if v is Array or v is Dictionary else v
	return _modell_standard


## Datei lesen und prüfen, ohne etwas zu ändern: {"werte": {...}} oder {"fehler": "Datei, Schlüssel, Grund"}.
static func _lies_modell(name_oder_pfad: String) -> Dictionary:
	var pfad := modell_pfad(name_oder_pfad)
	if not FileAccess.file_exists(pfad):
		return {"fehler": "Modell-Datei fehlt: %s" % pfad}   # sprache: fest
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(pfad)) != OK or not (json.data is Dictionary):
		return {"fehler": "%s: kein gültiges JSON-Objekt (Zeile %d: %s)" % [pfad, json.get_error_line(), json.get_error_message()]}   # sprache: fest
	var standard := modell_standard()
	var werte := {}
	for schluessel: String in json.data:
		if schluessel.begins_with("_"):
			continue
		if not MODELL_SCHLUESSEL.has(schluessel):
			return {"fehler": "%s: unbekannter Schlüssel „%s“" % [pfad, schluessel]}   # sprache: fest
		var wert: Variant
		match schluessel:   # diese beiden Listen sind im Standard leer – ihre Form wird eigens geprüft
			"BONUS_LISTE":
				wert = _modell_bonus_liste(json.data[schluessel])
			"ZINS_STAFFEL":
				wert = _modell_staffel(json.data[schluessel])
			"STUFEN_V2":
				wert = _modell_stufen(json.data[schluessel])
			_:
				wert = _modell_wert(json.data[schluessel], standard[schluessel])
		if wert == null:
			var erwartet := str(standard[schluessel])
			if schluessel == "BONUS_LISTE":
				erwartet = "leer oder %d ganze Zahlen ab 0" % STANDARD_RUNDEN   # sprache: fest
			elif schluessel == "ZINS_STAFFEL":
				erwartet = "leer oder [[Obergrenze, Satz], …] mit steigenden Obergrenzen und Sätzen ab 0"   # sprache: fest
			elif schluessel == "STUFEN_V2":
				erwartet = "{Truppe: true/false} mit technogunner, scharfschuetze, plasmawerfer"   # sprache: fest
			return {"fehler": "%s: Schlüssel „%s“ hat den falschen Typ (Standard: %s)" % [pfad, schluessel, erwartet]}   # sprache: fest
		werte[schluessel] = wert
	return {"werte": werte}


## JSON-Wert in den Typ des Standards bringen (JSON kennt nur Kommazahlen und Text-Schlüssel); null = passt nicht.
static func _modell_wert(roh: Variant, vorbild: Variant) -> Variant:
	var zahl := typeof(roh) == TYPE_FLOAT or typeof(roh) == TYPE_INT
	match typeof(vorbild):
		TYPE_BOOL:
			return roh if typeof(roh) == TYPE_BOOL else null
		TYPE_INT:
			return int(roh) if zahl and float(roh) == roundf(float(roh)) else null
		TYPE_FLOAT:
			return float(roh) if zahl else null
		TYPE_ARRAY:   # Preisliste: gleiche Länge wie der Standard, nur ganze Zahlen
			if not (roh is Array) or (roh as Array).size() != (vorbild as Array).size():
				return null
			var liste: Array[int] = []
			for x: Variant in roh:
				var g: Variant = _modell_wert(x, 0)
				if g == null:
					return null
				liste.append(g)
			return liste
		TYPE_DICTIONARY:   # BONUS_EXTRA: {Runde: Betrag}
			if not (roh is Dictionary):
				return null
			var d := {}
			for k: Variant in roh:
				var g: Variant = _modell_wert(roh[k], 0)
				if g == null or not str(k).is_valid_int():
					return null
				d[int(str(k))] = g
			return d
	return null


static func _modell_bonus_liste(roh: Variant) -> Variant:
	if not (roh is Array) or not ((roh as Array).size() in [0, STANDARD_RUNDEN]):
		return null
	var liste: Array[int] = []
	for x: Variant in roh:
		var g: Variant = _modell_wert(x, 0)
		if g == null or g < 0:
			return null
		liste.append(g)
	return liste


static func _modell_staffel(roh: Variant) -> Variant:
	if not (roh is Array):
		return null
	var aus: Array = []
	var unten := 0
	for block: Variant in roh:
		if not (block is Array) or (block as Array).size() != 2:
			return null
		var oben: Variant = _modell_wert(block[0], 0)
		var satz: Variant = _modell_wert(block[1], 0.0)
		if oben == null or satz == null or oben <= unten or satz < 0.0:
			return null
		unten = oben
		aus.append([oben, satz])
	return aus


## STUFEN_V2 einer Modell-Datei – nur bekannte Truppen mit true/false; was fehlt, bleibt aus.
static func _modell_stufen(roh: Variant) -> Variant:
	if not (roh is Dictionary):
		return null
	var d := {}
	for k: String in STUFEN_TRUPPEN:
		d[k] = false
	for k: Variant in roh:
		if not d.has(str(k)) or typeof(roh[k]) != TYPE_BOOL:
			return null
		d[str(k)] = bool(roh[k])
	return d


## "" = die Datei ist in Ordnung, sonst die Fehlermeldung.
static func pruefe_modell(name_oder_pfad: String) -> String:
	return str(_lies_modell(name_oder_pfad).get("fehler", ""))


## Modell laden: erst alle Werte auf Standard, dann die der Datei. Bei einem Fehler bleibt alles, wie es war, und die
## Meldung kommt zurück ("" = geklappt).
static func lade_modell(name_oder_pfad: String) -> String:
	var gelesen := _lies_modell(name_oder_pfad)
	if gelesen.has("fehler"):
		push_error(gelesen["fehler"])
		return str(gelesen["fehler"])
	modell_zuruecksetzen()
	var s: GDScript = Werte
	var werte: Dictionary = gelesen["werte"]
	for n: String in werte:
		var v: Variant = werte[n]
		s.set(n, v.duplicate(true) if v is Array or v is Dictionary else v)
	modell_name = modell_pfad(name_oder_pfad).get_file().get_basename()
	_modell_stufen_gesetzt = werte.has("STUFEN_V2")
	_modell_startgeld()
	return ""


static func modell_zuruecksetzen() -> void:
	var standard := modell_standard()
	var s: GDScript = Werte
	for n: String in standard:
		var v: Variant = standard[n]
		s.set(n, v.duplicate(true) if v is Array or v is Dictionary else v)
	modell_name = ""
	_modell_stufen_gesetzt = false
	_modell_startgeld()


## Das Startgeld hängt an STANDARD_BUDGET, außer die Karte (Szenario) gibt selbst eins vor.
static func _modell_startgeld() -> void:
	START_BUDGET = clampi(int(KARTE_REGELN.get("start_budget", STANDARD_BUDGET)), 0, 99999)


# --- H-10 (27.11., Paul): Werte-Tafel der Bossarena ----------------------------------------------------------------
## Diese Bosswerte sind static var (Standard = der Wert oben) und lassen sich in der Bossarena mit [F2] zur Laufzeit
## ändern (brakk_bosswerte.gd, gespeichert in user://bossarena.cfg). Jeder Start von Befehl 24 setzt sie zurück
## (Order24.einrichten), erst die Bossarena lädt danach ihre Änderungen – im echten Lauf gelten immer die Standardwerte.
const BOSS_TAFEL: Array[String] = ["HERAUSFORDERER_LEBEN_MAL", "BOSS_LEBEN_ERSTER", "BOSS_LEBEN_ZWEITER", "HERAUSFORDERER_TREFFER_ANTEIL", "HERAUSFORDERER_TEMPO_MAL", "BOSS_SAEULE_ANSAGE", "BOSS_SAEULE_VORHALT_MAX", "BOSS_SAEULE_SEK", "BOSS_SAEULE_JE_SEK", "BOSS_SAEULE_VERZUG", "BOSS_SAEULE_SPERRE", "BOSS_ABFOLGE_FENSTER", "BOSS_ABFOLGE_BEWEGUNG", "BOSS_ABFOLGE_P2_FENSTER", "BOSS_FIGUR_MAX_PX", "BOSS_UMRISS_PX", "BOSS_TELEGRAPH_UMRISS_PX", "BOSS_STURM_NEIGUNG", "BOSS_FRONT_WINKEL", "BOSS_AUSHOLEN_HALT", "BOSS_RUECKSTOSS_SEK", "BOSS_RUECKSTOSS_FELDER", "BOSS_DRUCK_FENSTER", "BOSS_DRUCK_BEWEGUNG", "BOSS_DRUCK_ABSTAND_MAL", "BOSS_DRUCK_BELOHNUNG", "BOSS_DRUCK_HUD_SEK", "BOSS_REIHE_ANSAGE", "BOSS_REIHE_TAKT", "BOSS_REIHE_WARNUNG", "BOSS_REIHE_SCHADEN", "BOSS_WELLE_STOSS", "BOSS_WELLE_STOSS_FELDER", "BOSS_KLON_CHANCE", "BOSS_KLON_AB", "BOSS_KLON_ANSAGE", "BOSS_KLON_MASCHINE", "BOSS_KLON_LEBEN", "BOSS_KLON_SEK", "BOSS_KLON_SALVE_ANSAGE", "BOSS_KLON_SALVE_ANTEIL", "BOSS_KLON_STURM_ANTEIL", "BOSS_KLON_FENSTER", "BOSS_KLON_BEWEGUNG", "BOSS_SNIPER_ABSTAND_MAL", "BOSS_SNIPER_ABSTAND_MIN", "BOSS_SNIPER_KRONE_SEK", "BOSS_SNIPER_ANKER_ANSAGE", "BOSS_SNIPER_ANKER_ZUG", "BOSS_SNIPER_FENSTER", "BOSS_SNIPER_BEWEGUNG", "BOSS_SNIPER_DOPPEL_FENSTER", "BOSS_SNIPER_RUECKZUG_MAX", "BOSS_SNIPER_SALVE_ANSAGE", "BOSS_SNIPER_SALVE_WELLEN", "BOSS_SNIPER_SALVE_TAKT", "BOSS_SNIPER_SALVE_LINIEN_VOR", "BOSS_SNIPER_SALVE_WINKEL", "BOSS_SNIPER_SALVE_VORHALT_MAX", "BOSS_SNIPER_SALVE_FLUG", "BOSS_SNIPER_SALVE_SCHUESSE", "BOSS_SNIPER_SALVE_BREITER", "BOSS_SNIPER_SALVE_ANTEIL", "BOSS_SNIPER_LASER_WEITE", "BOSS_SNIPER_LASER_MIN", "BOSS_SNIPER_LASER_ANLAUF", "BOSS_SNIPER_LASER_ZIELEN", "BOSS_SNIPER_LASER_SEK", "BOSS_SNIPER_LASER_JE_SEK", "BOSS_SNIPER_LASER_ZERFALL", "BOSS_SNIPER_MARKE_ANSAGE", "BOSS_SNIPER_STELLUNG_FALL", "BOSS_SNIPER_STELLUNG_TAKT", "BOSS_SNIPER_STELLUNG_VERSATZ", "BOSS_SNIPER_STELLUNG_ANSAGE", "BOSS_SNIPER_STELLUNG_ANTEIL", "BOSS_SNIPER_STELLUNG_LEBEN", "BOSS_SNIPER_STELLUNG_SCHILD_SEK", "BOSS_SNIPER_STELLUNG_WECHSEL", "BOSS_SNIPER_STELLUNG_AUFBAU", "BOSS_SNIPER_STELLUNG_SCHILDE", "BOSS_SNIPER_STELLUNG_SCHNELL", "BOSS_SNIPER_STELLUNG_VORHALT", "BOSS_SNIPER_STELLUNG_TEMPO", "BOSS_SNIPER_STELLUNG_ZUGLEICH", "SNIPER_PIRSCH_ABTAUCHEN", "SNIPER_PIRSCH_UMSETZEN_MIN", "SNIPER_PIRSCH_UMSETZEN_MAX", "SNIPER_PIRSCH_ABSTAND", "SNIPER_PIRSCH_ANSAGE_MAL", "SNIPER_PIRSCH_BLITZ_MIN", "SNIPER_PIRSCH_RUECKEN_PLUS", "SNIPER_PIRSCH_WELLEN", "SNIPER_PIRSCH_SICHT", "BOSS_GUNNER_ABSTAND_MAL", "BOSS_GUNNER_FENSTER", "BOSS_GUNNER_BEWEGUNG", "BOSS_GUNNER_SPRUNG_ANTEIL", "BOSS_GUNNER_AKTION_TAKT", "BOSS_GUNNER_SPRINT_ANSAGE", "BOSS_GUNNER_SPRINT_SEK", "BOSS_GUNNER_SPRINT_TEMPO", "BOSS_GUNNER_SPRINT_SCHUESSE", "BOSS_GUNNER_SPRINT_ANTEIL", "BOSS_GUNNER_KRONE_AB", "BOSS_GUNNER_KRONE_PLUS", "BOSS_GUNNER_KRONE_MAX", "BOSS_GUNNER_KRONE_ANGRIFFE", "BOSS_GUNNER_KRONE_SICHT", "BOSS_GUNNER_SAEULE_AB", "BOSS_GUNNER_SAEULE_CHANCE", "BOSS_GUNNER_STURM_TEMPO", "BOSS_GUNNER_STURM_ANSAGE", "BOSS_GUNNER_STURM_FERN", "BOSS_GUNNER_RING_ERSTER", "BOSS_GUNNER_RING_ANSAGE", "BOSS_GUNNER_RING_ZAHL", "BOSS_GUNNER_RING_TAKT", "BOSS_GUNNER_RING_SCHUESSE", "BOSS_GUNNER_RING_WEITE", "BOSS_GUNNER_RING_ANTEIL", "BOSS_GUNNER_ANKER_ANSAGE", "BOSS_GUNNER_ANKER_TEMPO", "BOSS_GUNNER_ANKER_WEITE", "BOSS_GUNNER_ANKER_MIN", "BOSS_GUNNER_ANKER_ANLAUF", "BOSS_GUNNER_ANKER_STRAFF", "BOSS_GUNNER_ANKER_ZUGTEMPO", "BOSS_GUNNER_P2_ANKER_WEITE", "BOSS_GUNNER_ANKER_NAH", "BOSS_GUNNER_ANKER_STARR", "BOSS_GUNNER_MINIGUN_WEITE", "BOSS_GUNNER_MINIGUN_ANLAUF", "BOSS_GUNNER_MINIGUN_SEK", "BOSS_GUNNER_MINIGUN_TEMPO", "BOSS_GUNNER_MINIGUN_TAKT", "BOSS_GUNNER_MINIGUN_DREH", "BOSS_GUNNER_MINIGUN_STREU", "BOSS_GUNNER_MINIGUN_FLUG", "BOSS_GUNNER_MINIGUN_ANTEIL", "BOSS_GUNNER_SCHWENK_ZAHL", "BOSS_GUNNER_SCHWENK_BOGEN", "BOSS_GUNNER_SCHWENK_SEK", "BOSS_GUNNER_SCHWENK_ANSAGE", "BOSS_GUNNER_SCHWENK_ANTEIL", "BOSS_GUNNER_MINIGUN_RUECK", "BOSS_GUNNER_SALVE4_ANSAGE", "BOSS_GUNNER_SALVE4_ZAHL", "BOSS_GUNNER_SALVE4_TAKT", "BOSS_GUNNER_SALVE4_FLUG", "BOSS_GUNNER_SALVE4_ANTEIL", "BOSS_GUNNER_SALVE4_MAX", "BOSS_GUNNER_SALVE4_VORHALT_MAX", "BOSS_GUNNER_SALVE4_SEIT", "BOSS_GUNNER_SALVE4_SEIT_SEK", "BOSS_GUNNER_SALVE4_NACHLADEN", "BOSS_GUNNER_KEGEL_ANSAGE", "BOSS_GUNNER_KEGEL_WELLEN", "BOSS_GUNNER_KEGEL_TAKT", "BOSS_GUNNER_KEGEL_GRAD", "BOSS_GUNNER_KEGEL_ZAHL", "BOSS_GUNNER_KEGEL_TEMPO", "BOSS_GUNNER_KEGEL_RUECK", "BOSS_GUNNER_KEGEL_ANTEIL", "BOSS_GUNNER_LAUF_TAKT", "BOSS_GUNNER_LAUF_ANSAGE", "BOSS_GUNNER_LAUF_GRAD", "BOSS_GUNNER_LAUF_ZAHL", "BOSS_GUNNER_LAUF_VORHALT", "BOSS_GUNNER_LAUF_ANTEIL", "BOSS_GUNNER_LADUNG_WEIT", "BOSS_GUNNER_LADUNG_FLUG", "BOSS_GUNNER_LADUNG_ZUENDER", "BOSS_GUNNER_LADUNG_NACH", "BOSS_GUNNER_LADUNG_RADIUS", "BOSS_GUNNER_LADUNG_ANTEIL", "BOSS_GUNNER_KRONE_DECKUNG", "BOSS_GUNNER_STEIL_ANSAGE", "BOSS_GUNNER_STEIL_FLUG", "BOSS_GUNNER_STEIL_ZAHL", "BOSS_GUNNER_STEIL_TAKT", "BOSS_GUNNER_STEIL_WEIT", "BOSS_GUNNER_STEIL_RADIUS", "BOSS_GUNNER_STEIL_ANTEIL", "BOSS_GUNNER_RAMME_LAUF", "BOSS_GUNNER_RAMME_ANSAGE", "BOSS_GUNNER_RAMME_RADIUS", "BOSS_GUNNER_RAMME_ANTEIL", "BOSS_GUNNER_TREFFER_MITTE", "BOSS_GUNNER_TREFFER_RADIUS", "BOSS_GUNNER_SALVE5_ANSAGE", "BOSS_GUNNER_SALVE5_TAKT", "BOSS_GUNNER_SALVE5_ANTEIL", "BOSS_GUNNER_BUNKER_ABSTAND", "BOSS_GUNNER_BUNKER_LUECKE", "BOSS_GUNNER_BUNKER_TRITT", "BOSS_GUNNER_BUNKER_SALVEN", "BOSS_GUNNER_BUNKER_PAUSE", "BOSS_GUNNER_BUNKER_NAH", "BOSS_PLASMA_LEBEN_MAL", "BOSS_PLASMA_TEMPO_MAL", "BOSS_PLASMA_SCHILD_ANTEIL", "BOSS_PLASMA_SCHILD_WINKEL", "BOSS_PLASMA_SCHILD_SPLITTER_SEK", "BOSS_PLASMA_SPRUNG_ANTEIL", "BOSS_PLASMA_MOERSER_ANSAGE", "BOSS_PLASMA_KRONE_SEK", "BOSS_PLASMA_WALL_ANSAGE", "BOSS_PLASMA_WALL_FLUG", "BOSS_PLASMA_WALL_RADIUS", "BOSS_PLASMA_WALL_ANTEIL", "BOSS_PLASMA_STOSS", "BOSS_PLASMA_STOSS_SEK", "BOSS_PLASMA_MOERSER_SPALT", "BOSS_PLASMA_MOERSER_RADIUS", "BOSS_PLASMA_MOERSER_STREU", "BOSS_PLASMA_MOERSER_FLUG", "BOSS_PLASMA_MOERSER_ANTEIL", "BOSS_PLASMA_KLON_PRALL", "BOSS_PLASMA_GLUT_SEK", "BOSS_PLASMA_GLUT_JE_SEK", "BOSS_PLASMA_FENSTER", "BOSS_PLASMA_FENSTER_MOERSER", "BOSS_PLASMA_GEL_RADIUS", "BOSS_PLASMA_GEL_SEK", "BOSS_PLASMA_GEL_MAX", "BOSS_PLASMA_GEL_SCHWACH", "BOSS_PLASMA_GEL_TEMPO", "BOSS_PLASMA_GEL_SPRUENGE", "BOSS_PLASMA_GEL_FENSTER", "BOSS_PLASMA_PRALL_ANSAGE", "BOSS_PLASMA_PRALL_ZAHL", "BOSS_PLASMA_PRALL_TAKT", "BOSS_PLASMA_PRALL_SEK", "BOSS_PLASMA_PRALL_MAL", "BOSS_PLASMA_PRALL_ANTEIL", "BOSS_PLASMA_BRAND_ANSAGE", "BOSS_PLASMA_BRAND_FAECHER", "BOSS_PLASMA_BRAND_ANTEIL", "BOSS_PLASMA_BRAND_RADIUS", "BOSS_PLASMA_BRAND_SEK", "BOSS_PLASMA_BRAND_JE_SEK", "BOSS_PLASMA_BRAND_MAX", "BOSS_PLASMA_STOSS_HOCH", "BOSS_SONDE_FENSTER", "BOSS_SONDE_BEWEGUNG", "BOSS_SONDE_TEMPO_MAL", "BOSS_SONDE_LEBEN_MAL", "BOSS_SONDE_LUFT_SEK", "BOSS_SONDE_BODEN_SEK", "BOSS_SONDE_SCHWEBE", "BOSS_SONDE_GRUND_TEMPO", "BOSS_SONDE_WALL_ABSTAND", "BOSS_SONDE_TREFFER_R", "BOSS_SONDE_TREFFER_MITTE", "BOSS_SONDE_KRONE_SEK", "BOSS_SONDE_STOSS", "BOSS_SONDE_STOSS_SEK", "BOSS_SONDE_SCHROT_NAH", "BOSS_SONDE_SCHROT_PUMPE", "BOSS_SONDE_SCHROT_ANTEIL", "BOSS_SONDE_SCHROT_ZURUECK", "BOSS_SONDE_SCHROT_PAUSE", "BOSS_SONDE_HEIL_SEK", "BOSS_SONDE_HEIL_ANTEIL", "BOSS_SONDE_HEIL_BRUCH", "BOSS_SONDE_SCHEUCH_SEK", "BOSS_SONDE_SCHEUCH_TAKT", "BOSS_SONDE_SCHEUCH_MARKE", "BOSS_SONDE_SCHEUCH_RADIUS", "BOSS_SONDE_SCHEUCH_ANTEIL", "BOSS_SONDE_RUF_ANSAGE", "BOSS_SONDE_RUF_NACH", "BOSS_SONDE_RUF_ZAHL", "BOSS_SONDE_VORHUT_LEBEN", "BOSS_SONDE_VORHUT_SOLL", "BOSS_SONDE_VORHUT_TEMPO", "BOSS_SONDE_VORHUT_ANSAGE", "BOSS_SONDE_VORHUT_TAKT", "BOSS_SONDE_VORHUT_ANTEIL", "BOSS_SONDE_SPERR_LEBEN", "BOSS_SONDE_SPERR_SOLL", "BOSS_SONDE_SPERR_TEMPO", "BOSS_SONDE_SPERR_ANSAGE", "BOSS_SONDE_SPERR_TAKT", "BOSS_SONDE_SPERR_ANTEIL", "BOSS_SONDE_WACHE_LEBEN", "BOSS_SONDE_WACHE_SOLL", "BOSS_SONDE_WACHE_TEMPO", "BOSS_SONDE_WACHE_ANSAGE", "BOSS_SONDE_WACHE_TAKT", "BOSS_SONDE_WACHE_ANTEIL", "BOSS_SONDE_ELITE_ERST", "BOSS_SONDE_ELITE_ZUGLEICH", "BOSS_SONDE_ELITE_KEGEL_GRAD", "BOSS_SONDE_ELITE_KEGEL_ZAHL", "BOSS_SONDE_ELITE_KEGEL_WELLEN", "BOSS_SONDE_ELITE_KEGEL_NACH", "BOSS_SONDE_ELITE_KEGEL_TEMPO", "BOSS_SONDE_ELITE_GRANATE_FLUG", "BOSS_SONDE_ELITE_GRANATE_RADIUS", "BOSS_SONDE_ELITE_BRAND_SEK", "BOSS_SONDE_ELITE_BRAND_JE_SEK", "BOSS_SONDE_WIPPEN", "BOSS_SONDE_WIPPEN_SEK", "BOSS_SONDE_NEIGUNG", "BOSS_SONDE_SCHUB_ANSAGE", "BOSS_SONDE_SCHUB_ANSAGE_2", "BOSS_SONDE_SCHUB_HOEHE", "BOSS_SONDE_SCHUB_FLUG", "BOSS_SONDE_SCHUB_RADIUS", "BOSS_SONDE_SCHUB_ANTEIL", "BOSS_SONDE_SCHUB_VORHALT", "BOSS_SONDE_SCHUB_BODEN", "BOSS_SONDE_MG_ANSAGE", "BOSS_SONDE_MG_ANSAGE_2", "BOSS_SONDE_MG_VOR", "BOSS_SONDE_MG_HINTER", "BOSS_SONDE_MG_BREITE", "BOSS_SONDE_MG_TEMPO", "BOSS_SONDE_MG_ANTEIL", "BOSS_SONDE_STURZ_STEIGEN", "BOSS_SONDE_STURZ_HOEHE", "BOSS_SONDE_STURZ_ZAHL", "BOSS_SONDE_STURZ_ZAHL_WUT", "BOSS_SONDE_STURZ_TAKT", "BOSS_SONDE_STURZ_FLUG", "BOSS_SONDE_STURZ_RADIUS", "BOSS_SONDE_STURZ_ANTEIL", "BOSS_SONDE_STURZ_RUECK", "BOSS_SONDE_FLUG_ANSAGE", "BOSS_SONDE_FLUG_ANSAGE_2", "BOSS_SONDE_FLUG_TEMPO", "BOSS_SONDE_FLUG_HOEHE", "BOSS_SONDE_FLUG_BREITE", "BOSS_SONDE_FLUG_ABSTAND", "BOSS_SONDE_FLUG_FALL", "BOSS_SONDE_FLUG_ANTEIL", "BOSS_PLASMA_DOPPEL_FENSTER", "BOSS_PLASMA_SCHILD_AUFBAU", "BOSS_PLASMA_SPUR_ZAHL", "BOSS_PLASMA_SPUR_FAECHER", "BOSS_PLASMA_SPUR_WEIT", "BOSS_PLASMA_SPUR_FLUG", "BOSS_PLASMA_VORN_FAECHER", "BOSS_PLASMA_VORN_WEIT", "BOSS_PLASMA_SPUR_FREI", "BOSS_PLASMA_GEL_SCHON", "BOSS_PLASMA_GEL_ZUEND", "BOSS_PLASMA_KRONE_MOERSER_PLUS", "BOSS_PLASMA_KRONENGLUT_ANSAGE", "BOSS_PLASMA_KRONENGLUT_RADIUS", "BOSS_PLASMA_KRONENGLUT_TAKT", "BOSS_PLASMA_KRONENBRAND_SEK", "BOSS_PLASMA_KRONENBRAND_JE_SEK", "BOSS_GUNNER_BUNKER_SALVEN_P1", "BOSS_GUNNER_BUNKER_TEMPO", "BOSS_GUNNER_BUNKER_WUNSCH", "BOSS_GUNNER_BUNKER_WEG", "BOSS_GUNNER_BUNKER_MAX", "BOSS_GUNNER_BUNKER_PAARE", "BOSS_GUNNER_DOPPEL_FENSTER"]   # sprache: fest
static var _boss_standard := {}


## Die Standardwerte (beim ersten Aufruf gemerkt – vor jeder Änderung, Order24.einrichten ruft das als Erstes).
static func boss_standard() -> Dictionary:
	if _boss_standard.is_empty():
		var s: GDScript = Werte
		for n: String in BOSS_TAFEL:
			_boss_standard[n] = s.get(n)
	return _boss_standard


static func boss_wert(n: String) -> Variant:
	var s: GDScript = Werte
	return s.get(n)


static func boss_setzen(n: String, wert: Variant) -> void:
	boss_standard()
	var s: GDScript = Werte
	s.set(n, int(round(float(wert))) if typeof(boss_standard()[n]) == TYPE_INT else float(wert))


## Alle Bosswerte auf Standard.
static func boss_zuruecksetzen() -> void:
	for n: String in boss_standard():
		boss_setzen(n, _boss_standard[n])
