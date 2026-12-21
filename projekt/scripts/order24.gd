class_name Order24
extends Node
## Order 24 – Brakk-Mode „Rogue“. Der Technoclan hat sich gegen Brakk gewandt: Brakk ist allein auf der
## Karte, die Technoclan-Verteidigung (Truppen, Stellungen, Türme, Batterien) ist der Gegner. Ziel: eine Zeit lang überstehen.
##
## So funktioniert es, ohne die Verteidigung neu zu schreiben:
##  - Brakk steht für die Verteidigung als unsichtbarer Gegner in spiel.gegner (BrakkZiel). Zielwahl, Sichtregel und das
##    Schießen über Wälle laufen dadurch genau wie in Runde 20 gegen die Myriaden; der Schaden geht an Brakk.
##  - Für Brakks Waffen gibt es Stellvertreter der Technoclan-Truppen, Fabriken und Turmkerne (TechnoZiel). Die Ego-Sicht
##    schießt über spiel.ego_gegner() auf sie; Treffer gehen an die Truppe bzw. das Gebäude.
##  - Phase 1 „Streifzug“: Truppen bleiben in Stellungen und an ihren Fabriken, geschossen wird nur auf Sicht.
##  - Phase 2 „Jagd“ (ab jagd_start): ein Anteil jagt Brakk in Gruppen über verschiedene Wege, der Vorstoß läuft zum
##    Myriaden-HQ. Nach der Einnahme steht dort ein zweites Technoclan-HQ mit Schild und zwei Fabriken.
## Alle Zahlen kommen aus dem Regelpaket der Karte (Schlüssel siehe STANDARD), der Editor stellt sie ein.
##
## Regeln nur in diesem Modus:
##  - Sichtlinie: Eine Stellung sieht nur über ihr eigenes Feld hinaus (karte.sicht_eigenes_feld), die einer Fabrik auch
##    über die Wälle ihres Lagers (befehl24_stellungen.gd). „In Deckung“, solange
##    keine Stellung Brakk sieht.
##  - Erdwälle nehmen von Schüssen keinen Schaden; nur Sprengladungen ([C], 3 s Zünder) räumen sie weg. Ladungen lassen
##    gefallene Truppen fallen. Der Technoclan baut gesprengte Wälle ab der Jagd nach, wenn Brakk nicht in der Nähe ist.
##  - Türme: Stütze sprengen (schweigt bis zum Nachbau) oder Kern leer schießen (20 s Ausfall).
##  - Stellungen bleiben, nur die Truppe darauf fällt; die Fabrik liefert Ersatz (Produktionszyklus produktion_sek).
##  - Fabriken außerhalb des Schilds: Sabotage ([F] an der Rückseite halten), Zerstörung über fabrik_leben, Alarm im Umkreis,
##    Pilot aus der Batterie repariert Sabotagen. Schafft er es nicht, explodiert das Lager (befehl24_sabotage.gd).

const STANDARD := {
	# Ablauf Flucht → Sabotage → Jagd → Vorstoß, alle Zeiten in echten Sekunden
	"ueberleben_sek": 0,        # 0 = endlos (Paul, 20.11.: kein Sieg nach Zeit – die Wertung ist, wie lange Brakk durchhält); sonst Sieg nach so vielen Sekunden
	"geheim_ab": 900,           # hält Brakk das Myriaden-HQ bis hierhin, beginnt der geheime Verlauf „Überläufer“ (0 = aus)   # 20.11. (Paul): doch wieder ab 15:00
	"myr_takt": 20,             # Überläufer: Wellenzyklus der Myriaden-Fabriken
	"myr_wert": 60,             # Wert der Einheiten je Fabrik und Zyklus (Hund 10 → 6 Hunde, Fahne 75 → 1)
	"myr_bau_mal": 4,           # (alt: Baupreis = Einheitenpreis × so viel – seit dem Ringfeld-Umbau unbenutzt)
	"myr_fabrik_preis": 50,     # es gibt nur noch EINE Myriaden-Fabrik zu diesem Preis – was sie baut, bestimmt das Ringfeld
	"myr_ohne_ring": 50,        # Prozent des Werts, solange die Fabrik in keinem Ringfeld steht (dann Hunde)
	"myr_ring_stufe": 30,       # Prozent mehr Wert je Ringstufe über 1 (Stufe 3: +60 %)
	"myr_leben_mal": 1.5,       # Myriaden wachsen mit leben_je_min/staerke_je_min wie der Technoclan, dazu so viel × Leben …   # 20.12. Paul (Z)
	"myr_schaden_mal": 1.3,     # … und so viel × Schaden   # 20.12. Paul (Z)
	"myr_fabrik_leben_mal": 2.5,  # mit Myriaden-Fabriken dauert die Einnahme ihres HQ so viel länger   # 20.12. Paul (Z)
	"myr_wache": 3,             # so viele Myriaden bleiben an jedem eingenommenen Checkpoint   # 20.12. Paul (Z)
	"cp_je_technoclan": 25,     # Checkpoint mit [F]: Prozent langsamer je Technoclan in der Nähe (ab 4 gesperrt) …   # 20.12. Paul (Z)
	"cp_je_myriade": 25,        # … Prozent schneller je Myriade in der Nähe …   # 20.12. Paul (Z)
	"cp_tempo_max": 2.0,        # … höchstens so viel mal so schnell   # 20.12. Paul (Z)
	"geschuetz_schaden": 8,     # Myriaden-Geschütz, bemannt: Schaden je Schuss (wächst wie die Myriaden) …   # 20.12. Paul (AA)
	"geschuetz_takt": 10,       # … so viele Schüsse je Sekunde …   # 20.12. Paul (AA)
	"geschuetz_durchschlag": 60,  # … und so viel Prozent für das Ziel dahinter   # 20.12. Paul (AA)
	"geschuetz_feuer_sek": 6,   # Dauerfeuer bis zum Überhitzen …   # 20.12. Paul (AA)
	"geschuetz_pause_sek": 2.5,  # … und so lange kühlt es ganz ab   # 20.12. Paul (AA)
	"geschuetz_unbemannt": 50,  # unbemannt: so viel Prozent der Wirkung des Myriaden-Lasers (Werte.LASER)   # 20.12. Paul (AA)
	"geschuetz_leben": 1200,    # Leben des Geschützes (wächst wie die Myriaden)   # 20.12. Paul (AA)
	"geschuetz_schild": 85,     # so viel Prozent fängt das Holo-Schild von vorn ab …   # 20.12. Paul (AA)
	"geschuetz_abfang": 50,     # … und so viel Prozent davon kosten das Geschütz Leben   # 20.12. Paul (AA)
	"geschuetz_neu_sek": 45,    # nach dem Ausfall steht es so lange später wieder   # 20.12. Paul (AA)
	"myr_kosten_anteil": 0,     # Prozent des Einheitenpreises kostet die Produktion je Zyklus   # 21.12. Paul: 0 – nur der Bau der Fabrik (myr_fabrik_preis) kostet, die Truppen kommen gratis
	"geheim_einkommen": 60,     # Gold je Zyklus
	"geheim_cp_sek": 30,        # beide Checkpoints so lange halten → Schild des Technoclan-HQ fällt
	"geheim_hq_leben": 3000,    # Leben des Technoclan-HQ
	"myr_rueck_sek": 10,        # so lange am besetzten Myriaden-HQ stehen (ohne Technoclan in der Nähe) = zurückerobert
	"flucht_sek": 45,           # Flucht: niemand jagt, die Truppen gehen in Stellung
	"jagd_start": 120,          # Sabotage bis hier (Verteidiger statisch), dann Jagd …   # 19.12. Paul: 120 statt 60, nach der Flucht bleiben 75 s zum Sabotieren
	"sabotage_ende_fabriken": 2,  # … oder schon, sobald so viele Fabriken zerstört sind
	"jagd_anteil": 80,          # Prozent der Truppen, die Jagdtrupps bilden (der Rest bleibt in den Nestern)
	"trupp_min": 3,             # Jagdtrupps zu 3–5
	"trupp_max": 5,
	"sicht_verlust": 8,         # so lange aus der Sicht, dann sucht der Trupp …
	"such_sek": 20,             # … so lange um den letzten Punkt, dann wieder Streife
	"welle_takt": 45,           # in der Jagd alle so viele Sekunden ein neuer Trupp aus den Schild-Fabriken – F4 (26.11., Paul): 45 statt 60 (Gegnerfrequenz +25 %)
	"welle_takt_min": 19,       # 25 statt 40 s; F4 (26.11.): 19 statt 25 – Eskalation – der Takt sinkt bis hierhin …
	"eskalation_sek": 600,      # … über so viele Sekunden ab Jagdbeginn
	"welle_wachsen_sek": 120,   # alle so viele Sekunden ein Mann mehr je Welle
	"welle_raster_min": 30,     # Wellen nie dichter als so viele Sekunden (muss elite_takt glatt teilen) – mehr Truppen je Welle, dafür Pausen   # 21.12. Paul: Wellenabwehr, Stellungen und Fabriken im Wechsel statt alles zugleich
	"welle_wachsen_spaet_ab": 600,  # ab dieser Fahrplanzeit wächst die Welle langsamer …   # 20.12. Paul (AB)
	"welle_wachsen_spaet_sek": 180, # … nur noch ein Mann je so viele Sekunden (der Zuwachs bis dahin bleibt)   # 20.12. Paul (AB)
	"stufe2_ab": 300,           # ab hier kommen Wellen auf Fabrik-Stufe 2 …
	"faehigkeit_ab": 750,       # … ab hier auf Stufe 3 mit Fähigkeit (Minigun, Brandfeld …) – 25.11. (Paul): ab 12:30 (vorher 9:00)
	"staerke_je_min": 4,        # Prozent mehr Schaden je Minute für neue Truppen
	"staerke_deckel_ab": 600,   # … bis zu dieser Fahrplanzeit (= +40 %) …   # 19.12. Paul (P)
	"staerke_spaet": 1,         # … danach nur noch so viel Prozent je Minute   # 19.12. Paul (P)
	"staerke_stufe3_max": 25,   # ab faehigkeit_ab höchstens so viel Prozent Schadensaufschlag (Stufe-3-Fähigkeiten bringen selbst Schaden)   # 20.12. Paul (AB)
	"tempo_je_min": 2,          # Prozent schneller je Minute …
	"tempo_max": 20,            # … höchstens so viel Prozent   # 20.12. Paul (AB)
	"leben_je_min": 6,          # Prozent mehr Leben je Minute   # 19.12. Paul: 6 statt 10
	"frueh_leben": 30,          # Prozent mehr Leben bei 0:00 (Lager, Streife, Jagd – nicht Elite, Pilot, Boss) …   # 19.12. Paul (P)
	"frueh_leben_bis": 420,     # … läuft bis zu dieser Fahrplanzeit gleichmäßig auf 0 aus   # 19.12. Paul (P)
	"daempf_ab": 480,          # Sprung- und Durchschlagring: ab dieser Fahrplanzeit werden die zusätzlichen Treffer schwächer …   # 20.12. Paul (Z)
	"daempf_voll": 840,        # … ab hier gilt der volle Abschlag   # 20.12. Paul (Z)
	"b24_sprung_max": 3,       # Sprungring: höchstens so viele Ziele je Treffer …   # 20.12. Paul (Z)
	"b24_sprung_mal": [60, 40, 25],  # … Prozent des normalen Sprungschadens für den 1., 2. und jeden weiteren Sprung   # 20.12. Paul (Z)
	"b24_durch_abfall": 25,    # Durchschlagring: Prozent weniger Schaden je weiterem durchschlagenen Gegner   # 20.12. Paul (Z)
	"lager_neu_ab": 360,        # ab hier baut der Technoclan neue Lager (außer Brakks Sicht) …
	"lager_neu_takt": 150,      # … so oft …
	"lager_max": 8,             # … bis so viele Lager stehen
	"umbau_ab": 330,            # ab hier baut Sonde 7 das vordere Drittel neu, sobald dort …   # 20.12. Paul (X)
	"umbau_anteil": 75,         # … so viel Prozent der Fabriken gefallen sind …   # 20.12. Paul (X)
	"umbau_spaet": 450,         # … spätestens hier, auch wenn noch etwas steht   # 20.12. Paul (X)
	"umbau_treffer": 5,         # so viel Prozent seines Lebens kostet Brakk ein Teil, das auf ihn fällt (nie tödlich)   # 20.12. Paul (X)
	"tore_ab": 480,             # ab hier setzt er Tore in seine Wälle Richtung Myriaden-HQ …
	"tore_takt": 60,            # … so oft …
	"tore_max": 4,              # … höchstens so viele
	"welle_groesse": 8,         # so groß (dazu +1 je welle_wachsen_sek)   # 20.11. (Paul): +2
	"welle_minus_je_fabrik": 0, # so viele Mann weniger je zerstörter Fabrik draußen, dauerhaft – 26.11. (Paul): 0 (vorher 1); die Fabriken geben dafür Ringe als Beute, die Wellen bleiben planbar
	"elite_jede": 0,            # nur für Szenarien: jede so vielte Welle bringt einen Elitetrupp mit (0 = nach Zeit)   # 19.12. Paul: 0 statt 2
	"elite_ab": 180,            # ab dieser Fahrplanzeit zieht der erste Elitetrupp mit einer Welle los …   # 19.12. Paul
	"elite_takt": 120,          # … danach alle so viele Sekunden der nächste (0 = keiner)   # 19.12. Paul
	"jaeger_max": 28,           # höchstens so viele lebende Jäger (Trupps und Eliten) – der Rest wartet im Schild   # 19.12. Paul
	# Angriffstaktiken der Jagdwellen (brakk_jagdtaktik.gd)
	"taktik_an": true,          # false = altes Verhalten (jagen nur bei Sicht oder Meldung), für Vergleiche
	"ortung_takt": 15,          # Funkortung: so oft kennt eine Welle Brakks Ort neu …
	"ortung_ungenau": 3,        # … bis zu so viele Felder daneben
	"taktik_tempo_sturm": 1.25,       # Tempo je Taktik als Faktor auf die Einheit, bis zum Kontakt (Sturm: immer)   # 19.12. Paul
	"taktik_tempo_zange": 1.0,        # 19.12. Paul
	"taktik_tempo_feuerschutz": 0.85, # 19.12. Paul
	"taktik_tempo_hinterhalt": 1.1,   # 19.12. Paul
	"taktik_gewicht_sturm": 2.0,   # Wahl gewichtet zufällig – Paul: Sturm bevorzugt
	"taktik_gewicht_zange": 1.0,
	"taktik_gewicht_feuerschutz": 1.0,
	"taktik_gewicht_hinterhalt": 1.0,
	"zange_min": 6,             # Mindestgrößen, sonst Sturm
	"feuerschutz_min": 4,       # (dazu zwei Fernkämpfer)
	"sturm_streuung": 130,      # Prozent Streuung beim Schießen im Gehen
	"feuerschutz_abstand_min": 7,  # Feuergruppe: so weit weg von Brakk – gekappt auf die eigene Reichweite
	"feuerschutz_abstand_max": 9,
	"feuerschutz_sprung": 3.5,  # Sturmgruppe: so viele Felder je Sprung …
	"feuerschutz_halten": 2.0,  # … dann so lange halten und schießen
	"feuerschutz_nah": 4,       # geht Brakk so nah an die Feuergruppe, stürmen alle
	"hinterhalt_warten": 25,    # Hinterhalt: so lange wartet er höchstens …
	"hinterhalt_abstand": 6,    # … und eröffnet, sobald Brakk so nah ist
	"vorstoss": true,           # Technoclan darf das Myriaden-HQ einnehmen
	"vorstoss_start": 360,      # ab dann geht ein Teil jeder Welle darauf
	"vorstoss_sek": 35,         # so lange müssen sie es ungestört halten   # 19.12. Paul (P)
	"hq_anteil": 30,            # Prozent jeder Welle ab vorstoss_start, die aufs Myriaden-HQ gehen (mindestens 2, nie Eliten)   # 19.12. Paul (P)
	"hq_max": 5,                # höchstens so viele HQ-Gänger leben zugleich   # 19.12. Paul (P)
	"vorstoss_rueckgang": 0.35, # ohne Truppen am HQ sinkt der Ring mit so viel × Fülltempo
	"brakk_schaden": 45,        # Prozent: so viel Schaden der Verteidigung kommt bei Brakk an – 20.11. (Paul): 45 statt 25, Sabotieren war ohne Gefahr
	"sabotage_schaden": 120,    # Prozent: Schaden an Brakk, solange er sabotiert (ungeschützt an der Fabrik)   # 19.12. Paul: 120 statt 150
	"hq_aggro_radius": 10,      # Felder um den Schild des Technoclan-HQ, in denen die KI aggressiver wird …
	"hq_aggro_schaden": 50,     # … bis zu so viel Prozent mehr Schaden an Brakk direkt am Schild; ab halber Nähe rücken auch die Verteidiger aus
	"zuflucht_medkit_takt": 60, # … und in einer Zuflucht so lange nach dem Aufheben   # 20.12. Paul (X)
	"medkit_takt": 45,          # Med-Kit am Myriaden-HQ liegt so oft wieder, nach dessen Fall so oft eins verstreut   # 20.12. Paul (X): 45 statt 60
	"heilturm_prozent": 1,      # Heilturm am Myriaden-HQ – so viel Prozent von Brakks Leben je Sekunde (E5, 26.11.: 1 statt 2, das HQ ist nicht mehr der einzige Ort zum Heilen) …
	"heilturm_radius": 2,       # … in so vielen Feldern Umkreis, solange kein Technoclan in 3 Feldern ist
	"heil_ruhe_felder": 8,      # kein Technoclan in so vielen Feldern …   # 20.12. Paul (X)
	"heilturm_ruhe_prozent": 2.5, # … dann heilt er so viel Prozent je Sekunde (nicht im Duell)   # 20.12. Paul (X)
	"medkit_heilung": 15,       # Prozent von Brakks Leben – 20.11. (Paul): deutlich weniger (vorher 40)
	"fabriken_aussen": 4,       # Lager über die Karte verteilt (Fabrik, Stellungen, Turm)
	"fabriken_innen": 3,        # im Schild, für Brakk nicht erreichbar
	"stufe_innen": 2,           # Fabriken im Schild ausgebaut wie im normalen Spiel
	"besatzung_innen": 3,       # so viele Truppen hält jede Fabrik im Schild zur Verteidigung
	"ausfall_sicht": 8,         # sieht die Schildbesatzung (Streife zu zweit) Brakk so nah, macht ein Paar einen Ausfall …
	"ausfall_sek": 15,          # … höchstens so lange, dann zurück in den Schild …
	"ausfall_pause": 20,        # … und erst danach der nächste (je Schild höchstens einer zugleich)
	"abstand_min": 0.6,         # Felder – so weit halten Technoclan-Truppen am Boden mindestens auseinander
	"praemie_kill": 7,          # Kopfgeld je Kill (Elite ×3) – 7 statt 12, sonst kommen die Ringe zu schnell
	"kill_stufe": 2,            # … je so vielen Kills an derselben Stellung (am Boden: derselben Fabrik) sinkt es um 1 …
	"kill_frist": 30,           # … und ist nach so vielen Sekunden ohne Kill dort wieder voll (gegen stumpfes Abfarmen)
	"praemie_fabrik": 200,      # wenig Geld, dafür Erfahrung
	"gold_faktor": 0.8,         # F4 (26.11., Paul): jedes Gold-Einkommen × so viel (Kills, Fabriken, Sabotage, Beute-Gold, Kopfgeld beim Ausschalten, geheimes Einkommen; vorher 1,0); Erfahrung bleibt
	"praemie_stellung": 0,
	"praemie_wall": 0,
	"xp_fabrik": 15,            # Erfahrung für Brakk: zerschossene Fabrik …   # 19.12. Paul: 15 statt 25
	"xp_sabotage": 30,          # … nach Sabotage gesprengtes Lager …   # 19.12. Paul: 30 statt 12
	"xp_pilot": 10,             # … abgefangener Pilot   # 19.12. Paul
	"xp_kill": 0,               # zusätzliche Erfahrung je Kill (Elite ×3) – 0: Stufe 8 nach 3:32 war viel zu schnell
	"kill_xp_prozent": 88,      # Prozent der normalen Kill-Erfahrung – 25.11. (Paul): +10 % (vorher 80)
	"truppen_leben": 90,        # Prozent: Leben der Technoclan-Truppen – 20.11. (Paul): 90 statt 70, Brakk wird mit mehr Ringen stärker
	"turm_wall_bonus": 2,       # Felder mehr Reichweite der Türme, solange Brakk auf den Erdwällen läuft
	"karte": "",                # "" = Zufall unter den Formationen aus [H], sonst eine Formation oder "phantom" (Verteidigungs-Phantom)
	"gebiete": false,           # E (26.11.): große Karte mit Gebieten und Zufluchten (setzt die Karte befehl24_gross)
	# Regeln nur in diesem Modus
	"stellungen_je_fabrik": 4,  # Stellungen um jede Fabrik außerhalb des Schilds
	"stellung_weite_plus": 2,   # Felder mehr Reichweite für die Besatzung dieser Stellungen   # 20.12. Paul (W)
	"stellung_scharf_vor": 1,   # der Scharfschütze dort reicht mindestens so viele Felder weiter als Brakks Grundschuss   # 20.12. Paul (W)
	"stellung_leben_mal": 1.6,  # Leben der Besatzung, solange sie oben steht (frueh_leben steckt schon in jeder Truppe)   # 20.12. Paul (W)
	"stellung_schaden_mal": 1.0, # … und ihr Schaden   # 20.12. Paul (W); 21.12. Paul: 1,0 – kein Extraschaden aus der Stellung
	"stellung_melde_sek": 4,    # so lange kennt ein Lager den Schützen, der eine seiner Stellungen getroffen hat   # 20.12. Paul (W)
	"besetz_verzug": 8,         # so viele Sekunden nach dem Tod der Besatzung schickt die Fabrik einen Läufer   # 20.12. Paul (W)
	"patrouille": 2,            # so viele Truppen je Fabrik außerhalb gehen Streife
	"produktion_sek": 12,       # Produktionszyklus: so oft liefert eine Fabrik Ersatz (normal 5)
	"tuerme": 6,                # Formtürme auf der Formation
	"lager_tuerme": 1,          # dazu je Lager ein Geschützturm
	"heiltuerme": 1,            # dazu Heiltürme mit Instandsetzung
	"fabrik_leben": 1930,       # Fabrik außerhalb: so viel Schaden bis zu Trümmern (Ladestrahl zählt mit 10 % davon)   # 19.12. Paul: × 1,4 (vorher 1380) – Kaputtschießen ist der rohe Weg
	"sabotage_halten": 3,       # Sekunden [F] an der Rückseite halten (Treffer brechen nicht ab)   # 19.12. Paul: 3 statt 5
	"sabotage_zuender": 30,     # … dann fliegt die Fabrik nach so vielen Sekunden in die Luft, wenn der Pilot sie nicht repariert (0 = nie)   # 19.12. Paul
	"sabotage_verzug": 15,      # … und die nächste Jagdwelle kommt so viel später   # 19.12. Paul
	"sabotage_radius": 2,       # Felder: Truppen am Boden so nah an der Explosion nehmen Schaden   # 19.12. Paul
	"sabotage_lahm": 0,         # so lange liefert eine sabotierte Fabrik nichts – 0 = bis der Pilot sie repariert (20.11., Paul)
	"praemie_sabotage": 100,    # Gold zusätzlich zu praemie_fabrik, sobald das Lager gesprengt ist
	"praemie_pilot": 60,        # 19.12. Paul
	"alarm_radius": 6,          # Felder: bei Angriff auf eine Fabrik laufen Truppen im Umkreis hin
	"pilot_verzug": 6,          # Sekunden nach einer Sabotage geht ein Pilot mit zwei Begleitern los   # 19.12. Paul: 6 statt 25
	"pilot_verzug_turm": 25,    # … und nach einem zerschossenen Turmkern   # 19.12. Paul
	"turm_nachbau": 90,         # … und nach einem Turm, den ein gesprengtes Lager mitgerissen hat   # 19.12. Paul
	"pilot_leben_mal": 5,       # Leben des Piloten × so viel – ein Zwischenziel, kein Zufallstreffer   # 19.12. Paul (P)
	"pilot_lanze_max": 60,      # Prozent seines Lebens, die ein Ladestrahl höchstens nimmt: einen hält er immer aus   # 19.12. Paul (P)
	"pilot_neu": 30,            # F4: 30 statt 45 – fällt der Pilot, dauert der nächste so lange
	"pilot_reparatur": 5,       # Sekunden Reparatur vor Ort
	"kern_leben": 400,          # Turmkern: leer geschossen fällt der Turm aus, bis ein Pilot ihn repariert (20.11., Paul)
	"spreng_drop": 5,           # Prozent: gefallene Truppe lässt eine Sprengladung fallen – 20.11. (Paul): vorher 12
	"spreng_drop_elite": 50,    # Prozent: gefallene Elite lässt eine Sprengladung fallen – 26.11. (Paul): 50 statt immer
	"spreng_max": 3,            # höchstens so viele im Gepäck
	"spreng_zuender": 3,        # Sekunden Zünder
	"ladung_liegt_sek": 20,     # eine gefallene Sprengladung liegt so lange, dann blendet sie aus …
	"ladung_liegt_max": 4,      # … und höchstens so viele liegen zugleich (die älteste verschwindet)
	"mobil_abkling": 125,       # Prozent Abklingzeit von Q und E (Anker, Lichttreppe, Lichtbrücke) – eher eingekesselt
	"geschoss_tempo": 75,       # Prozent Tempo von Laser und Battlesphären-Schüssen auf Brakk (Plasma bleibt) – reagierbar bei vielen Schützen
	"herausforderer": true,     # zu Minute 9 und 14 tritt ein Benannter allein an (nemesis_herausforderer.gd)
	"boss_bereit_vor": 60,      # so viele Sekunden vor jedem Termin: keine Wellen mehr, alle Jäger ziehen sich kämpfend zurück   # 20.12. Paul (Y)
	"boss_rueckzug_min": 10,    # die Ansage kommt, sobald kein Jäger mehr Kontakt zu Brakk hat, frühestens so viele Sekunden nach Beginn …   # 20.12. Paul (Y)
	"boss_rueckzug_max": 30,    # … und spätestens nach so vielen   # 20.12. Paul (Y)
	"boss_abstand_min": 180,    # der Rückzug vor dem nächsten Boss beginnt frühestens so lange nach dem Duellende   # 20.12. Paul (Y)
	"arena_rest_sek": 5,        # so lange kämpfen Truppen im Kampfplatz weiter, nachdem er geräumt wird; dann schließt sich die Kuppel   # 19.12. Paul (Q)
	"boss_ruhe_sek": 25,        # so lange nach dem Duell keine neue Welle, dann läuft der Fahrplan weiter   # 19.12. Paul (Q)
	"funk_abstand": 50,         # Wortwechsel ohne Anlass höchstens alle so viele Sekunden (befehl24_funk.gd)   # 20.12. Paul (V)
	"funk_ruhe_felder": 12,     # … und nur, wenn kein Technoclan so nah an Brakk ist (Felder)   # 19.12. Paul (Q)
	"funk_mindest": 15,         # zwischen zwei Wortwechseln liegen immer so viele Sekunden   # 20.12. Paul (V)
	"funk_reaktion_ab": 3,      # eine Reaktion kommt frühestens so viele Sekunden nach dem Ereignis …   # 20.12. Paul (V)
	"funk_reaktion_sek": 10,    # … und spätestens nach so vielen, sonst gar nicht   # 20.12. Paul (V)
	"funk_reaktion_felder": 6,  # dafür reicht weniger Ruhe: kein Technoclan so nah (Felder) …   # 20.12. Paul (V)
	"funk_reaktion_treffer": 2, # … und so viele Sekunden kein Treffer   # 20.12. Paul (V)
}
const SCHILD_RADIUS := 3.2       # Felder um das Technoclan-HQ, in die Brakk nicht hineinkommt
const WEITER_START_ABSTAND := 7.0   # Felder – nach dem Classic-Sieg startet Brakk möglichst so weit von jeder Fabrik
const SICHT_JAEGER := 7.0        # Felder: so weit sieht ein Jäger Brakk (mit freier Sicht)
# Zange – Jagdtrupps kommen über eigene Seiten und schlagen gleichzeitig zu; im Angriff fächern sie auf,
# und wer am Ziel keine Sicht hat, sucht sich ein Schussfeld.
const ZANGE_AB := 7.0            # Felder: ist ein Trupp weiter weg, marschiert er erst zu einem eigenen Anmarschpunkt
const ZANGE_ABSTAND := 5         # Felder: so weit von Brakks letztem Ort liegt der Anmarschpunkt
const ZANGE_WARTE := 8.0         # Sekunden: so lange warten die Bereiten höchstens auf die anderen Trupps
const ZANGE_NAH := 4.0           # Felder: sieht ein Trupp Brakk so nah, schlägt er sofort zu
const ZANGE_NEU := 4.0           # Felder: so weit muss Brakk sich bewegen, damit die Zange neu angesetzt wird
const ZANGE_MAX_SEK := 25.0      # nach so viel Anmarsch schlägt ein Trupp auf jeden Fall zu
const ZANGE_UMWEG := 2.5         # Anmarschweg höchstens so viel länger als der direkte Weg (sonst andere Seite)
const WEG_STRAFE := 6.0          # Wegkosten auf Feldern, die schon ein anderer Trupp nimmt (getrennte Anmarschwege)
const FAECHER_RADIUS := 1.6      # Felder: so weit vor Brakk verteilen sich die Mitglieder im Halbkreis
const SCHUSSFELD_SEK := 2.0      # so lange ohne Sicht am Ziel, dann sucht ein Jäger ein Feld mit Sicht
const SCHUSSFELD_WEITE := 5      # Felder: so weit sucht er
const OHNE_FAEHIGKEIT := "laser"          # kein Laserstrahl-Scharfschütze in Befehl 24 – nicht ausweichbar
const FAEHIGKEIT_ERSATZ := "durchschuss"  # … geladene Laser-Fabriken und -Truppen bekommen stattdessen diese
const BAU_SCHADEN := 0.6         # Brakks Schüsse auf Gebäude wirken mit diesem Anteil
const LANZE_FABRIK := 0.10       # der Ladestrahl nimmt einer Fabrik mindestens 10 % ihres Lebens
const ELITE_TON := "elite_ankuendigung"   # vorher tc-grenade als Platzhalter; 9.12. (Paul): eigener Klang statt boss_auftritt
const ELITE_TON_DB := 0.0
const LAGER_RADIUS := 3         # Felder – so weit liegen die Stellungen eines Lagers höchstens von seiner Fabrik
const FABRIK_BALKEN_SEK := 4.0  # Lebensbalken über einer angeschossenen Fabrik – so lange nach dem letzten Treffer
const BEUTE_NAH := 0.7           # Felder – so nah muss Brakk an der Beute einer Fabrik sein
const BEUTE_GOLD_ANTEIL := 0.5   # trägt Brakk alle Ringarten, liegt Gold: dieser Anteil von praemie_fabrik
const BEUTE_GOLD_FARBE := Color("ffd66b")
const LADUNG_REICHWEITE := 1.8   # Felder – so weit vor Brakk darf der Erdwall für die Sprengladung liegen
const LADUNG_SCHADEN := 120.0    # Truppen dicht an der Sprengung
const LADUNG_AUSBLENDEN := 0.8   # Sekunden – so lange blendet eine liegende Sprengladung vor dem Verschwinden aus
const ALARM_SEK := 20.0          # so lange bleiben alarmierte Truppen an der Fabrik
const BRAKK_NAH := 5.0            # Felder – so nah an Brakk geht keine Truppe in eine Stellung
const TECHNO_FARBE := Color("b46cff")
const ABSTAND_SCHUB := 2.0        # Felder je Sekunde – so schnell schiebt der Mindestabstand höchstens
const VORSTOSS_BRAKK_NAH := 3.0   # Felder – steht Brakk so nah am Myriaden-HQ, füllt sich der Einnahme-Ring …
const VORSTOSS_BRAKK_TEMPO := 0.5 # … nur mit diesem Anteil des Tempos
const VORSTOSS_RING_HOEHE := 3.0  # 3D-Höhe des Einnahme-Rings über dem HQ

var spiel: Node
var karte: Karte
var werte := {}
var zeit := 0.0                  # echte Sekunden seit dem Start
var jagd := false
var laeuft := false
var vorbei := false
var brakk_ziel: BrakkZiel = null
var _ziele := {}                 # Schlüssel (Einheit-ID oder "z:x,y") -> TechnoZiel
var _ziel_takt := 0.0
var trupps: Array = []           # Jagdtrupps {"mitglieder", "modus" (jagd/suche/streife/vorstoss), "zuletzt", "gesehen", "suche_bis", "mitte"}
var jaeger := {}                 # Einheit-ID -> Nummer des Trupps
var bekannt := Karte.KEINE       # Brakks letzter bekannter Ort …
var bekannt_zeit := -99.0        # … und wann
var wellen := 0
var _naechste_welle := 0.0
var _welle_verzug := 0.0         # Aufschub aus Sprengungen vor der Jagd
var _elite_nr := 0               # so viele Elitetermine sind schon abgelaufen
var _wartend := 0                # Jäger, die wegen jaeger_max im Schild auf die nächste Welle warten
var beutewerk: BefehlBeute   # Beute aus zerstörten Fabriken (scripts/befehl24_beute.gd)
var zangenwerk: BefehlZange   # Zange der Jagdtrupps (scripts/befehl24_zange.gd)
var ringdaempfer: BefehlRinge   # Sprung- und Durchschlagring spät schwächer (scripts/befehl24_ringe.gd)
var ueberlaeufer: BefehlUeberlaeufer   # Überläufer – geheimer Verlauf (scripts/befehl24_ueberlaeufer.gd)
var taktik: BrakkJagdtaktik = null   # Angriffstaktiken der Jagdwellen
var schildwache: BrakkSchildwache = null   # Streife und Ausfall der Schildbesatzung
var zuflucht: BrakkZuflucht = null    # E4 (26.11., Paul): Zufluchtsorte der großen Karte (nur mit Regel gebiete)
var tafeln := NemesisTafeln.new()   # Hologramm-Tafeln (Elite-Auftritt, Beförderung, Vertreibung, Wiedersehen)
var _elite_zeile_bis := -1.0     # so lange steht „Elitetrupp“ in der Phasenzeile
var _suchziel := {}              # Einheit-ID -> {"z", "bis"} beim Suchen
var _flucht_gemeldet := false
var _phase_vorher := ""
var _terminal_erklaert := false
var heilturm := Karte.KEINE       # Heilturm am Myriaden-HQ (Platzhalter am Boden)
var heilt := false               # heilt gerade
var heilt_ruhig := false         # … ohne Technoclan weit und breit, also stärker
var _heilwelle := 0.0
var _heil3d: Node3D = null
var _lichtmenue_bis := -1.0       # Überläufer: kleines Lichtmenü mit dem Neuen (bis zu dieser Zeit)
var _takt := 0.0
var _druck_naechster := 0.0
var geheim := false              # geheimer Verlauf „Überläufer“ läuft
var _lager_naechst := 0.0
var _tore_naechst := 0.0
var tore_gesetzt := 0
var tor_versuche := 0             # Prüfung: so oft wurde nach einem Tor gesucht
var _brakk_ahnt := false
var _sonde_hq_gemeldet := false   # Sonde 7 bei 50 % Einnahme
var _ring3d: Sprite3D = null      # Einnahme-Ring über dem Myriaden-HQ
var _ring_prozent := -1
var funk: Verrat24 = null         # Funkspruch im Spiel (Steuerung frei)
var funkwerk: BefehlFunk           # Wortwechsel mit Sonde 7 in ruhigen Momenten, Befehle beim Wellenstart
var vorstoss_anteil := 0.0       # 0..1 Einnahme des Myriaden-HQ
var hq_eingenommen := false
var schild_mitten: Array[Vector2] = []
var terminal := Karte.KEINE      # linke obere Zelle des 2×2-Ringterminals
var medkits: Array = []          # je {"zelle": Vector2i, "da": bool, "knoten": Node3D}
var _medkit_uhr := 0.0
var sabotage := {"fabriken": 0, "stellungen": 0, "waelle": 0, "truppen": 0, "geld": 0, "sabotiert": 0, "explosionen": 0, "pilot": 0}
var log_wege: Array = []         # für die Prüfung: je Gruppe die Felder ihres Wegs
var schaden_an_brakk := {}       # Quelle (spiel.schadensquelle, gekürzt auf die Art) -> Schaden an Brakk (Balance)
var _knoten3d: Array = []
var _terminal_ring: MeshInstance3D = null   # Ring über dem Ringterminal
var _terminal_mat: StandardMaterial3D = null
var _schild3d: Array = []
var in_deckung := true           # keine Stellung sieht Brakk
var deckung_sek := 0.0           # Zeit in Deckung (Spielstil)
var ladungen := 0                # Sprengladungen im Gepäck
var ladungen_boden: Array = []   # je {"pos": Vector2, "knoten": Node3D}
var zuender: Array = []          # je {"zelle": Vector2i, "rest": float, "knoten": Node3D}
var beute_boden: Array = []      # aus zerstörten Fabriken, je {"pos": Vector2, "ring": String ("" = Gold), "knoten": Node3D, "hinweis": float}
var gesprengt := {}              # Wallfeld -> {"ausbau": int, "stufe": int, "faehigkeit": String, "rest": float}
var kern := {}                   # Turmfeld -> Leben des Kerns
var kern_aus := {}               # Turmfeld -> Sekunden bis er wieder läuft
var fabrik_hp := {}              # Fabrik außerhalb -> Leben
var rueckseite := {}             # Fabrik außerhalb -> Feld an ihrer Rückseite (Sabotage)
var routen := {}                 # Fabrik außerhalb -> Streifenweg (Felder)
var _streife := {}               # Einheit-ID -> Index im Streifenweg
var lahm := {}                   # sabotierte Fabrik -> Sekunden, bis sie von selbst wieder läuft
var lahm_zuender := {}           # … und bis sie in die Luft fliegt (befehl24_sabotage.gd)
var ueberlast: BefehlSabotage
var _lager_namen := {}           # Fabrik draußen -> „Fabrik A“ …
var _rauch3d := {}               # sabotierte Fabrik -> Rauchsäule und dunkle Leuchtleiste
var truemmer: Array[Vector2i] = []
var alarm := {}                  # Einheit-ID -> {"ziel": Vector2i, "bis": float}
var _alarm_zuletzt := {}         # Fabrik -> Zeitpunkt des letzten Alarms
var sabo := {}                   # laufende Sabotage {"zelle", "t", "leben"} oder leer
var pilot: Einheit = null        # Pilot, der gerade eine Sabotage repariert
var eskorte: Array = []
var pilot_auftraege: Array = []  # je {"z": Vector2i, "ab": float}
var _pilot_ab := 0.0             # frühester Zeitpunkt für einen neuen Piloten (nach einem gefallenen)
var _hatte_pilot := false
var _pilot_ziel := Karte.KEINE   # Feld, zu dem der Pilot unterwegs ist
var _schnellstart := false       # Besatzung der Fabriken steht gleich zu Beginn
var kills := 0
var verrat_ueberspringen := false   # Test: ohne Verrat-Sequenz
var arena: BrakkBossarena = null   # G2 (27.11., Paul): Bossarena – nur der Kampfplatz, kein Lauf
var weiter := false                # nach dem Classic-Sieg weitergespielt – die eigene Verteidigung ist der Gegner
static var test_werte := {}       # Tests: überschreiben das Regelpaket (main lädt die Karte beim Start neu)
var verrat: Verrat24 = null       # läuft gerade die Verrat-Sequenz?
var verrat_fertig := false
var auftakt: Befehl24Auftakt = null   # die Szene davor (Landeplatz, Gang, Kamera, Hologramme)
var _verraeter: Array = []        # die drei Technogunner der Sequenz
var schild_auf := 1.0             # 0..1 Stärke des Schilds (0 = ruhig vor dem Verrat, dann fährt er hoch)
var nemesis: Nemesis = null       # Nemesis-System – Eliten sind Personen (scripts/nemesis.gd)
var herausforderer: NemesisHerausforderer = null   # der Boss zu Minute 9 und 14
var plan_pause := 0.0             # so lange ruhte der Fahrplan schon (Herausforderung)
var _war_gesperrt := false        # F1: ruhte der Fahrplan im letzten Bild (danach die Schonfrist)
var sichter: Einheit = null       # Stellung, die Brakk zuletzt gesehen hat (Nemesis: Sichtung)
var markiert_bis := -1.0          # bis hier kennen alle Trupps Brakks Ort (Markierung)
var hqgang: BefehlHqGang             # wer aufs Myriaden-HQ geht, Einnahme
var stellungen: BefehlStellungen     # Werte, Sicht und Nachbesetzung der Fabrik-Stellungen (scripts/befehl24_stellungen.gd)
var front: BefehlFrontumbau           # Umbau der gefallenen Front, neue Lager fallen vom Himmel (scripts/befehl24_frontumbau.gd)
var wegweiser: BefehlWegweiser       # Kennzeichen und Randpfeile der Zwischenziele
var geschuetze: BefehlGeschuetze     # zwei bemannbare Myriaden-Geschütze am HQ (Überläufer)
var ladung_halten: BefehlLadungHalten   # Überläufer: [C] halten = Sprengladung (befehl24_ladung_halten.gd)
var speerspitze: BefehlSpeerspitze   # Rollen der Eliten in der Jagdwelle
var _zange := {}                 # {"ziel": Vector2i, "erst_bereit": float, "los": bool}
var _ohne_sicht := {}            # Einheit-ID -> Zeit, seit der sie am Ziel nichts sieht
var _schussfeld := {}            # Einheit-ID -> {"z", "bis"}


## Teile von Befehl 24, angelegt bevor das Spiel startet (auch für Tests ohne starten()).
func _init() -> void:
	beutewerk = BefehlBeute.new(self)
	zangenwerk = BefehlZange.new(self)
	speerspitze = BefehlSpeerspitze.new(self)
	wegweiser = BefehlWegweiser.new(self)
	stellungen = BefehlStellungen.new(self)
	front = BefehlFrontumbau.new(self)
	hqgang = BefehlHqGang.new(self)
	funkwerk = BefehlFunk.new(self)
	ueberlast = BefehlSabotage.new(self)
	auftakt = Befehl24Auftakt.new(self)
	add_child(auftakt)
	ueberlaeufer = BefehlUeberlaeufer.new(self)
	ringdaempfer = BefehlRinge.new(self)
	geschuetze = BefehlGeschuetze.new(self)
	ladung_halten = BefehlLadungHalten.new(self)


## Brakk tut etwas, das sich die Benannten abschauen können (Tumble, Klonmaschine …).
func brakk_gewohnheit(a: String) -> void:
	if nemesis == null or nemesis.gewohnheiten == null or not laeuft:
		return
	if a == "tumble":
		nemesis.gewohnheiten.tumble()
	else:
		nemesis.gewohnheiten.zaehle(a)


## Elite im Gehen schießen lassen (direkt und Flanke rücken nach, Sperrfeuer weicht zurück).
func drueckt(e: Einheit) -> bool:
	return (nemesis != null and nemesis.lernen != null and not speerspitze.in_welle(e) and nemesis.lernen.drueckt(e)) or speerspitze.drueckt(e) or (taktik != null and taktik.drueckt(e)) or (schildwache != null and schildwache.drueckt(e))   # Sturm schießt im Gehen; Rückweg nach dem Ausfall


## einheit.gd: Lauftempo einer Technoclan-Truppe als Faktor (Profil der Angriffstaktik).
func truppen_tempo(e: Einheit) -> float:
	if zieht_zurueck(e):
		return wf("taktik_tempo_sturm")
	return taktik.tempo(e) if taktik != null else 1.0


## einheit.gd: Zieht sich die Truppe gerade vor dem Auftritt eines Bosses kämpfend zurück?
func zieht_zurueck(e: Einheit) -> bool:
	return herausforderer != null and herausforderer.plan.zieht_zurueck(e)


## Brakks Lauftempo (Ego-Sicht) – im Kegel eines Unterdrückungsfeuers langsamer.
func brakk_tempo_faktor() -> float:
	var mal := nemesis.faehigkeiten.tempo_faktor() if nemesis != null and nemesis.faehigkeiten != null else 1.0
	return mal * (herausforderer.brakk_bremse() if herausforderer != null else 1.0)   # Vergeltung mit dem Gelring


func w(schluessel: String) -> Variant:
	return werte.get(schluessel, STANDARD[schluessel])


func wf(schluessel: String) -> float:
	return float(w(schluessel))


# ------------------------------------------------------------------ Aufbau

func einrichten(p_spiel: Node) -> void:
	spiel = p_spiel
	karte = spiel.karte
	karte.befehl24 = true
	werte = STANDARD.duplicate()
	var o: Variant = Werte.KARTE_REGELN.get("order24", {})
	if o is Dictionary:
		for k: String in (o as Dictionary):
			werte[k] = (o as Dictionary)[k]
	for k: String in test_werte:
		werte[k] = test_werte[k]
	if BrakkBossarena.aktiv():
		for k: String in BrakkBossarena.REGELN:
			werte[k] = BrakkBossarena.REGELN[k]   # G2: Bossarena – nichts läuft von selbst
		verrat_ueberspringen = true
	# keine Myriaden-Bauten außer dem HQ (Schleudern und Laser zielen sonst auf den Technoclan)
	for b: Zonenbau in spiel.zonenbauten.duplicate():
		if b.art != "hq":
			spiel.zonenbauten.erase(b)
			b.queue_free()
	for nr in Werte.ZONENBAUTEN.size():
		spiel._zone_gebaut[nr] = true
	var sperren: Variant = Werte.KARTE_REGELN.get("bauten", {})
	Werte.KARTE_REGELN["bauten"] = {}   # der Aufbau darf alles; Brakk selbst baut danach nichts (Sperren der Karte)
	_karte_aufbauen()
	_ohne_laser()
	_lager_benennen()
	Werte.KARTE_REGELN["bauten"] = sperren
	karte.sicht_eigenes_feld = true   # Stellungen sehen nur über ihr eigenes Feld hinaus …
	karte.stellung_sicht = stellungen.sicht   # … die der Fabriken auch über die Wälle ihres Lagers
	karte.ziel_wall_sichtbar = true   # Bodentruppen sehen (und treffen) Brakk auch oben auf einem Erdwall
	brakk_ziel = BrakkZiel.new()
	brakk_ziel.o24 = self
	brakk_ziel.spiel = spiel
	brakk_ziel.karte = karte
	brakk_ziel.typ = "hund"
	brakk_ziel.daten = Werte.GEGNER["hund"]
	brakk_ziel.rolle = "hund"
	brakk_ziel.visible = false
	_zuflucht_legen()
	if zuflucht != null:
		zuflucht.einrichten()   # E4: Medkit-Depot und Sprengstoffkasten in jedem Zufluchtsort
	nemesis = Nemesis.new()
	add_child(nemesis)
	nemesis.einrichten(self)
	taktik = BrakkJagdtaktik.new(self)
	schildwache = BrakkSchildwache.new(self)
	Werte.boss_standard()   # H-10: Standard merken (vor jeder Änderung) …
	Werte.boss_zuruecksetzen()   # … und im echten Lauf immer die Standardwerte (die Bossarena lädt danach ihre)
	herausforderer = NemesisHerausforderer.new()
	add_child(herausforderer)
	herausforderer.einrichten(nemesis)
	if BrakkBossarena.aktiv():
		arena = BrakkBossarena.new()   # G2
		add_child(arena)
		arena.einrichten(self)


func _karte_aufbauen() -> void:
	if weiter:
		_karte_uebernehmen()
		return
	var wahl := str(w("karte"))
	var formationen: Array[String] = BrakkGebiete.formationen_b24() if bool(w("gebiete")) else Werte.ALARM_FORMATIONEN   # E3: die _b24-Fassungen
	var phantome: Array = Phantom.liste("verteidigung", false, 0) if Werte.SPALTEN == 28 else []   # Season 0 (alte Regeln) – Befehl 24 bleibt, wie er war
	if wahl == "":
		wahl = formationen.pick_random()   # eine Formation aus [H] wie in Runde 20 (Phantom nur, wenn gewählt)
	var stellungen: Array[Vector2i] = []
	var phantom_ok := false
	if wahl.begins_with("phantom") and not phantome.is_empty():
		var p: Dictionary = phantome.pick_random()
		var d := Phantom.lade(str(p["pfad"]))
		var runden: Array = d.get("runden", [])
		if not runden.is_empty():
			var k: Dictionary = d.get("karte", {})
			var b: Variant = k.get("basis", [])
			if b is Array and (b as Array).size() == 2:
				spiel.setze_basis(Vector2i(int(b[0]), int(b[1])))
			var cps: Variant = k.get("checkpoints", [])
			if cps is Array and (cps as Array).size() == 2:
				spiel.setze_checkpoints(cps)
			spiel._setze_stand((runden[runden.size() - 1] as Dictionary)["stand"])
			wahl = "Phantom %s" % str(p.get("spieler", "?"))   # sprache: fest (Kennung)
			phantom_ok = true
	if not phantom_ok:
		if not Nachschlag.PLAENE_GROSS.has(wahl):
			wahl = formationen.pick_random()
		if bool(w("gebiete")):
			var form := BrakkGebiete.formation(wahl)   # E3/E4: _b24-Plan mit Zufluchten
			spiel._setze_stand({"waelle": form["waelle"], "fabriken": [], "batterien": []})   # G: samt den Erdwall-Ringen der Zufluchten
			if BrakkBossarena.aktiv():
				_arena_karte()   # G2: nur die Wälle
				return
			zuflucht = BrakkZuflucht.new(self, form["zufluchten"])
		else:
			stellungen = spiel.partie_start.formation_aufbauen(wahl, 0, 0, 0)   # Fabriken und Stellungen setzt Order24 (Lager)
	front.waelle_merken()
	print("ORDER24 Karte: %s" % wahl)
	# Schild um das HQ, darin Fabriken (20.11., Paul: mindestens drei, ausgebaut wie im normalen Spiel)
	var basis_mitte: Vector2 = karte.mitte(karte.basis) + Vector2(0, -Werte.ZELLE * 0.5)
	schild_mitten = [basis_mitte]
	var innen := 0
	var innen_felder: Array[Vector2i] = []
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var z := karte.basis + Vector2i(dx, dy)
			if karte.ist_bebaubar(z) and karte.mitte(z).distance_to(basis_mitte) < (SCHILD_RADIUS - 0.5) * Werte.ZELLE:
				innen_felder.append(z)
	innen_felder.shuffle()
	for z: Vector2i in innen_felder:
		if innen >= int(w("fabriken_innen")):
			break
		var nah := false
		for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if karte.inhalt(z + n) == Karte.FABRIK:
				nah = true
		if not nah and _setze_fabrik(z, Werte.ALARM_TRUPPEN[innen % Werte.ALARM_TRUPPEN.size()], int(w("stufe_innen"))):
			innen += 1
	# eine Batterie mit Pilotenfabrik im Schild (20.11., Paul): reicht über die Fabriken draußen, von hier kommt der Pilot
	var b_feld := karte.basis + Vector2i(-2, 0)
	for versuch: Vector2i in [Vector2i(-2, 0), Vector2i(-2, 1), Vector2i(-2, -1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-3, 0), Vector2i(-3, 2), Vector2i(-3, -2)]:
		b_feld = karte.basis + versuch
		if karte.ist_bebaubar(b_feld) and karte.ist_bebaubar(spiel.partner_feld(b_feld)) and spiel.baue(b_feld, Karte.BATTERIE, true):
			_batterie_ausbauen(b_feld)
			break
	# Lager auf der Karte verteilt – je eine Fabrik mit Stellungen und Türmen als Abwehr
	if not phantom_ok:
		_lager_verteilen()
	# Stellungen ringsum jede Fabrik außerhalb (2 Felder entfernt, reicht der Platz nicht, 3); Leben, Rückseite, Streifenweg
	var richtungen: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]
	for z: Vector2i in spiel.fabriken.keys():
		if _im_schild(karte.mitte(z)) or str(spiel.fabriken[z]["typ"]) == "pilot":
			continue
		var gebaut := 0
		for weite: int in [2, 3]:
			for d: Vector2i in richtungen:
				var n := z + d * weite
				if gebaut >= _lager_stellungen(z):   # E: je Gebiet
					break
				if karte.inhalt(n) == Karte.WALL and not karte.ausbau.has(n) and not karte.stuetze_von.has(n):
					karte.baue_aus(n, Karte.STELLUNG)
					gebaut += 1
				elif karte.ist_bebaubar(n) and not _im_schild(karte.mitte(n)) and not karte.ist_basis(n) and not (zuflucht != null and zuflucht.bereich(n)):
					karte.setze(n, Karte.WALL)
					karte.baue_aus(n, Karte.STELLUNG)
					gebaut += 1
		fabrik_hp[z] = wf("fabrik_leben")
		for i in int(w("lager_tuerme")):
			var turm := _lager_turm(z)
			for n: Vector2i in turm:
				if karte.inhalt(n) != Karte.WALL:
					karte.setze(n, Karte.WALL)
			if not turm.is_empty() and karte.freie_stuetzen(turm[0]).size() >= 3:
				karte.baue_aus(turm[0], Karte.TURM)
				kern[turm[0]] = wf("kern_leben")
	_tuerme_setzen()
	_wege_freimachen()
	for z: Vector2i in karte.feld:
		karte.fest[z] = true
	karte.cp_aktiv = false
	karte.cp_route = false
	karte.aktualisiere_pfad()
	for z: Vector2i in fabrik_hp:
		rueckseite[z] = _rueck_feld(z)
		routen[z] = _streifenweg(z)
	print("ORDER24 Fabriken %d (im Schild %d) · Stellungen %d · Türme %d (Heiltürme %d) · Batterie %s" % [spiel.fabriken.size(), innen, _zaehle_ausbau(Karte.STELLUNG), _zaehle_ausbau(Karte.TURM), karte.turm_art.values().count("heil"), str(b_feld)])


## Die Grundbatterie ist seit den Batterie-Pfaden schwächer – in Befehl 24 kommt sie fest ausgebaut:
## Hauptpfad Kaliber Stufe 2 (Schwere Ladung, Von oben), Nebenpfad Feuerfolge 1 (Schnelllader).
func _batterie_ausbauen(b: Vector2i) -> void:
	var pz: Vector2i = karte.paar.get(b, Karte.KEINE)
	if not spiel.fabriken.has(pz):
		return
	spiel.fabriken[pz]["stufe"] = 2
	spiel.fabriken[pz]["faehigkeit"] = "kaliber"
	spiel.fabriken[pz]["wahl2"] = "feuerfolge:1"
	karte.fabrik_stufe[pz] = 2
	karte.fabrik_stufe[b] = 2


## G2 (27.11., Paul): Bossarena – die Wälle der großen Karte stehen, sonst nichts (keine Fabriken, Batterie, Lager, Türme,
## Zufluchten). Der Schild ums HQ bleibt als Kulisse.
func _arena_karte() -> void:
	schild_mitten = [karte.mitte(karte.basis) + Vector2(0, -Werte.ZELLE * 0.5)]
	for z: Vector2i in karte.feld:
		karte.fest[z] = true
	karte.cp_aktiv = false
	karte.cp_route = false
	karte.aktualisiere_pfad()
	print("ORDER24 Bossarena: nur Wälle (%d)" % karte.feld.size())


## Welche Stufe-3-Fähigkeiten eine Truppenart in Befehl 24 haben darf (ohne OHNE_FAEHIGKEIT).
static func faehigkeiten_stufe3(typ: String) -> Array:
	return (Werte.STUFE_3.get(typ, {}) as Dictionary).keys().filter(func(f: String) -> bool: return f != OHNE_FAEHIGKEIT)


## Geladene Karten (Verteidigungs-Phantom, Weiterspielen nach Classic) bringen eigene Fähigkeiten mit –
## Fabriken und schon stehende Truppen mit OHNE_FAEHIGKEIT bekommen FAEHIGKEIT_ERSATZ.
func _ohne_laser() -> void:
	for z: Vector2i in spiel.fabriken:
		if str(spiel.fabriken[z].get("faehigkeit", "")) == OHNE_FAEHIGKEIT:
			spiel.fabriken[z]["faehigkeit"] = FAEHIGKEIT_ERSATZ
	for x: Variant in spiel.einheiten:
		if is_instance_valid(x) and x != spiel.kommandant and str((x as Einheit).faehigkeit) == OHNE_FAEHIGKEIT:
			var e := x as Einheit
			e.daten = e.daten.duplicate()
			e.daten["faehigkeit"] = FAEHIGKEIT_ERSATZ
			e.faehigkeit = FAEHIGKEIT_ERSATZ


## Weiterspielen nach dem Classic-Sieg – nichts neu bauen: die Verteidigung des Spielers ist die Karte.
## Schild ums HQ; fehlen Fabriken darin, kommen welche dazu (von dort kommen die Jagdwellen). Alle Fabriken draußen sind
## Lager (Leben, Sabotage, Streife), alle Türme haben einen Kern. Wege aus Taschen werden geöffnet, die Zuflucht liegt am
## Myriaden-HQ.
func _karte_uebernehmen() -> void:
	var basis_mitte: Vector2 = karte.mitte(karte.basis) + Vector2(0, -Werte.ZELLE * 0.5)
	schild_mitten = [basis_mitte]
	var innen := 0
	for z: Vector2i in spiel.fabriken:
		if _im_schild(karte.mitte(z)) and str(spiel.fabriken[z]["typ"]) != "pilot":
			innen += 1
	var innen_felder: Array[Vector2i] = []
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var z := karte.basis + Vector2i(dx, dy)
			if karte.ist_bebaubar(z) and karte.mitte(z).distance_to(basis_mitte) < (SCHILD_RADIUS - 0.5) * Werte.ZELLE:
				innen_felder.append(z)
	innen_felder.shuffle()
	for z: Vector2i in innen_felder:
		if innen >= int(w("fabriken_innen")):
			break
		if _setze_fabrik(z, Werte.ALARM_TRUPPEN[innen % Werte.ALARM_TRUPPEN.size()], int(w("stufe_innen"))):
			innen += 1
	for z: Vector2i in spiel.fabriken:
		if not _im_schild(karte.mitte(z)) and str(spiel.fabriken[z]["typ"]) != "pilot":
			fabrik_hp[z] = wf("fabrik_leben")
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM:
			kern[z] = wf("kern_leben")
	karte.turm_schaden.clear()
	karte.ausgefallen.clear()
	_wege_freimachen()
	for z: Vector2i in karte.feld:
		karte.fest[z] = true
	karte.cp_aktiv = false
	karte.cp_route = false
	karte.aktualisiere_pfad()
	for z: Vector2i in fabrik_hp:
		rueckseite[z] = _rueck_feld(z)
		routen[z] = _streifenweg(z)
	print("ORDER24 Übernahme der eigenen Verteidigung: Fabriken %d (im Schild %d) · Stellungen %d · Türme %d" % [spiel.fabriken.size(), innen, _zaehle_ausbau(Karte.STELLUNG), kern.size()])


## Schockimpuls in der Verrat-Sequenz nach dem Classic-Sieg – Brakk verliert Erfahrung und Ringe und
## fängt auf der Startstufe von Befehl 24 neu an (Regelpaket brakk_stufe, sonst 4). Ringfelder der Fabriken erlöschen.
func _schock() -> void:
	var k: Kommandant = spiel.kommandant
	if k == null:
		return
	for z: Vector2i in spiel.fabriken:
		(spiel.fabriken[z] as Dictionary).erase("ring")
	var vorher := k.fortschritt.stufe if k.fortschritt != null else 1
	var ringe := k.fortschritt.ringe.size() if k.fortschritt != null else 0
	k.max_leben = float(k.daten["leben"])
	k.leben = k.max_leben
	k.fortschritt = BrakkFortschritt.new(k)
	spiel.budget = 300
	if spiel.ego != null:
		spiel.ego.set("_trauma", 1.0)
	Ton.spiele(spiel, "schild_bruch", 0.0, 0.0, "tc-arc")
	auftakt.stoss(1.0)
	auftakt.melde_danach(tr("Schockimpuls: %d Ringe und alle Erfahrung verloren – zurück von Stufe %d auf Stufe %d.") % [ringe, vorher, k.fortschritt.stufe], 6.0)
	print("ORDER24 Schock: Stufe %d → %d, %d Ringe weg" % [vorher, k.fortschritt.stufe, ringe])


## Fabrik direkt auf die Karte (ohne Bauregeln und Wegprüfung – im Aufbau gilt der Gegnerweg nicht).
func _setze_fabrik(z: Vector2i, typ: String, stufe: int) -> bool:
	if not karte.ist_bebaubar(z) or karte.ist_basis(z):
		return false
	karte.setze(z, Karte.FABRIK)
	spiel.fabriken[z] = {"timer": 0.0, "einheiten": [], "typ": typ, "stufe": stufe}
	karte.fabrik_typ[z] = typ
	karte.fabrik_stufe[z] = stufe
	return true


## E (26.11., Paul): große Karte – die Lager kommen in ihre Gebiete (ORDER24_LAGER: zwei im Gürtel, je eins in den
## Außenposten), auf das bebaubare Feld nahe dem Wunschfeld, mindestens 4 Felder von anderen Fabriken.
func _lager_nach_gebieten() -> void:
	var i := 0
	for platz: Array in BrakkGebiete.lager_plaetze():
		var r := BrakkGebiete.rechteck(str(platz[0]))
		var soll: Vector2i = platz[1]
		var bestes := Karte.KEINE
		var beste := INF
		for y in range(maxi(1, r.position.y), mini(Werte.ZEILEN - 1, r.end.y)):
			for x in range(r.position.x, r.end.x):
				var z := Vector2i(x, y)
				if not karte.ist_bebaubar(z) or _im_schild(karte.mitte(z)) or karte.ist_basis(z) or BrakkGebiete.gebiet(z) != str(platz[0]) or (zuflucht != null and zuflucht.bereich(z)):
					continue
				if spiel.fabriken.keys().any(func(f: Vector2i) -> bool: return Vector2(f - z).length() < 4.0):
					continue
				var d := Vector2(z - soll).length()
				if d < beste:
					beste = d
					bestes = z
		if bestes != Karte.KEINE:
			_setze_fabrik(bestes, Werte.ALARM_TRUPPEN[i % Werte.ALARM_TRUPPEN.size()], 1)
			i += 1


## Stellungen und Streife eines Lagers: auf der großen Karte je Gebiet, sonst die Regeln.
func _lager_stellungen(z: Vector2i) -> int:
	var n := BrakkGebiete.stellungen(BrakkGebiete.gebiet(z)) if bool(w("gebiete")) else -1
	return n if n >= 0 else int(w("stellungen_je_fabrik"))


func _lager_streife(z: Vector2i) -> int:
	var n := BrakkGebiete.streife(BrakkGebiete.gebiet(z)) if bool(w("gebiete")) else -1
	return n if n >= 0 else int(w("patrouille"))


## E: Kills und Schaden an Brakk je Gebiet (wo Brakk stand) – für den Bericht und das Protokoll.
var gebiet_zahlen := {}

func gebiet_zaehlen(art: String, menge: float) -> void:
	if not bool(w("gebiete")) or spiel.kommandant == null:
		return
	var g := BrakkGebiete.gebiet(karte.zelle_bei((spiel.kommandant as Kommandant).position))
	var z: Dictionary = gebiet_zahlen.get(g, {"kills": 0.0, "schaden": 0.0, "treffer": 0.0})
	z[art] = float(z.get(art, 0.0)) + menge
	if art == "schaden":
		z["treffer"] = float(z["treffer"]) + 1.0
	gebiet_zahlen[g] = z
	var f: BrakkFortschritt = (spiel.kommandant as Kommandant).fortschritt
	if f != null:
		f.protokoll.ereignis(spiel, "kill" if art == "kills" else "treffer", {"gebiet": g})


## `fabriken_aussen` Lager über die Karte verteilt – zwischen Myriaden-Zone und Schild, abwechselnd oben,
## unten und in der Mitte, mindestens 4 Felder auseinander.
func _lager_verteilen() -> void:
	if bool(w("gebiete")):
		_lager_nach_gebieten()
		return
	var n := int(w("fabriken_aussen"))
	var x0 := float(Werte.ZONE_SPALTEN + 5)
	var x1 := float(karte.basis.x - 5)
	var reihen: Array[float] = [0.25, 0.75, 0.5]
	for i in n:
		var soll := Vector2(lerpf(x0, x1, (float(i) + 0.5) / float(n)), float(Werte.ZEILEN - 1) * reihen[i % reihen.size()])
		var bestes := Karte.KEINE
		var beste := INF
		for y in range(1, Werte.ZEILEN - 1):
			for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 1):
				var z := Vector2i(x, y)
				if not karte.ist_bebaubar(z) or _im_schild(karte.mitte(z)) or karte.ist_basis(z):
					continue
				var frei := true
				for f: Vector2i in spiel.fabriken:
					if Vector2(f - z).length() < 4.0:
						frei = false
				if not frei:
					continue
				var d := Vector2(z).distance_to(soll)
				if d < beste:
					beste = d
					bestes = z
		if bestes != Karte.KEINE:
			_setze_fabrik(bestes, Werte.ALARM_TRUPPEN[i % Werte.ALARM_TRUPPEN.size()], 1)


## Platz für den Turm eines Lagers – ein T-Stück aus vier Erdwällen 2–3 Felder neben der Fabrik: [Turm, drei Stützen], leer = keiner.
## `belegt`: Felder, auf die noch etwas fällt.
func _lager_turm(f: Vector2i, belegt: Array[Vector2i] = []) -> Array[Vector2i]:
	var arme: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for r: int in [2, 3]:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := f + Vector2i(dx, dy)
				if not (karte.ist_bebaubar(c) or (karte.inhalt(c) == Karte.WALL and not karte.ausbau.has(c) and not karte.stuetze_von.has(c))) or _im_schild(karte.mitte(c)) or karte.ist_basis(c) or (bool(w("gebiete")) and (BrakkGebiete.gebiet(c) != BrakkGebiete.gebiet(f) or (zuflucht != null and zuflucht.bereich(c)))) or belegt.has(c):   # E: im Gebiet des Lagers, nicht an den Zufluchten
					continue
				var nah := false
				for t: Vector2i in karte.ausbau:
					if karte.ausbau[t] == Karte.TURM and Vector2(t - c).length() < 3.0:
						nah = true
				if nah:
					continue
				var dazu: Array[Vector2i] = []
				for a: Vector2i in arme:
					var n := c + a
					if belegt.has(n):
						continue
					if karte.inhalt(n) == Karte.WALL and not karte.ausbau.has(n) and not karte.stuetze_von.has(n):
						dazu.append(n)
					elif karte.ist_bebaubar(n) and not karte.ist_basis(n) and n.distance_squared_to(f) > 1:
						dazu.append(n)
				if dazu.size() < 3:
					continue
				var felder: Array[Vector2i] = [c]
				felder.append_array(dazu.slice(0, 3))
				return felder
	return []


## Die KI darf sich nicht selbst einmauern – vom Schild führen mindestens drei Wege hinaus (nach oben, zur
## Mitte und nach unten Richtung Myriaden-Zone). Blanke Erdwälle auf dem günstigsten Weg werden entfernt; schon benutzte
## Felder kosten mehr, damit die Wege verschieden laufen. Ein kleines Labyrinth bleibt.
func _wege_freimachen() -> void:
	var m: Vector2 = schild_mitten[0]
	var extra := {}
	var geoeffnet := 0
	var schild: Array[Vector2i] = []
	for y in Werte.ZEILEN:
		for x in Werte.SPALTEN:
			var z := Vector2i(x, y)
			if karte.mitte(z).distance_to(m) < (SCHILD_RADIUS - 0.3) * Werte.ZELLE and karte.ist_begehbar(z) and karte.ist_frei(z):
				schild.append(z)
	for ziel_y: float in [0.15, 0.5, 0.85]:
		var ziel := Vector2i(Werte.ZONE_SPALTEN + 1, clampi(roundi(float(Werte.ZEILEN - 1) * ziel_y), 1, Werte.ZEILEN - 2))
		geoeffnet += _oeffne_weg(schild, ziel, extra)
	# auch jedes Lager hat einen Weg zum Schild (sonst stehen seine Truppen in einer Tasche fest)
	if not schild.is_empty():
		for f: Vector2i in fabrik_hp:
			var raus: Array[Vector2i] = []
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if karte.ist_begehbar(f + d) and karte.ist_frei(f + d):
					raus.append(f + d)
			if raus.is_empty():
				continue
			if not karte.einheiten_weg(raus[0], schild[0]).is_empty():
				continue
			geoeffnet += _oeffne_weg(raus, schild[0], extra)
		# jede abgeschlossene Fläche (Tasche in der Formation) bekommt einen Durchbruch
		for runde in 12:
			var tasche := _tasche(schild[0])
			if tasche.is_empty():
				break
			var n := _oeffne_weg(tasche, schild[0], extra)
			if n == 0:
				break
			geoeffnet += n
			karte.aktualisiere_pfad()
	karte.pruefe_stuetzen()
	karte.aktualisiere_pfad()
	print("ORDER24 Wege aus dem Schild: %d Erdwälle geöffnet" % geoeffnet)


## Eine begehbare Fläche, von der aus `ziel` nicht erreichbar ist (leer = keine). Nachbarschaft wie die Truppen: 4 Richtungen.
func _tasche(ziel: Vector2i) -> Array[Vector2i]:
	var gesehen := {}
	for y in Werte.ZEILEN:
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN):
			var s := Vector2i(x, y)
			if gesehen.has(s) or not karte.ist_begehbar(s) or not karte.ist_frei(s):
				continue
			var flaeche: Array[Vector2i] = [s]
			gesehen[s] = true
			var i := 0
			while i < flaeche.size():
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n := flaeche[i] + d
					if karte.in_karte(n) and not gesehen.has(n) and karte.ist_begehbar(n) and karte.ist_frei(n):
						gesehen[n] = true
						flaeche.append(n)
				i += 1
			if not flaeche.has(ziel) and karte.einheiten_weg(s, ziel).is_empty():
				return flaeche
	return []


## Günstigster Weg von einem der Felder `von` nach `ziel` (frei 1, blanker Erdwall 6, schon benutzte Felder teurer);
## Erdwälle darauf werden entfernt. Gibt zurück, wie viele.
func _oeffne_weg(von: Array[Vector2i], ziel: Vector2i, extra: Dictionary) -> int:
	var kosten := {}
	var vorher := {}
	var offen: Array[Vector2i] = []
	for z: Vector2i in von:
		kosten[z] = 0.0
		offen.append(z)
	while not offen.is_empty():
		var bi := 0
		for i in offen.size():
			if float(kosten[offen[i]]) < float(kosten[offen[bi]]):
				bi = i
		var z: Vector2i = offen[bi]
		offen.remove_at(bi)
		if z == ziel:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := z + d
			var k := _durchgang_kosten(n)
			if k >= INF:
				continue
			var neu := float(kosten[z]) + k + float(extra.get(n, 0.0))
			if neu < float(kosten.get(n, INF)):
				if not kosten.has(n):
					offen.append(n)
				kosten[n] = neu
				vorher[n] = z
	if not vorher.has(ziel):
		return 0
	var geoeffnet := 0
	var z2: Vector2i = ziel
	while vorher.has(z2):
		extra[z2] = 3.0
		if karte.inhalt(z2) == Karte.WALL:
			karte.entferne(z2)
			geoeffnet += 1
		z2 = vorher[z2]
	return geoeffnet


## Kosten eines Felds für _wege_freimachen: frei 1, blanker Erdwall 6 (wird geöffnet), sonst unpassierbar.
func _durchgang_kosten(z: Vector2i) -> float:
	if not karte.in_karte(z):
		return INF
	if zuflucht != null and zuflucht.im_ring(z):
		return INF   # G: der Erdwall-Ring einer Zuflucht bleibt zu (sie hat ihren Eingang)
	if karte.inhalt(z) == Karte.WALL:
		return 6.0 if not karte.ausbau.has(z) and not karte.stuetze_von.has(z) else INF
	if karte.ist_begehbar(z) and karte.ist_frei(z):
		return 1.0
	return INF


func _zaehle_ausbau(typ: int) -> int:
	var n := 0
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == typ:
			n += 1
	return n


## Formtürme auf Erdwällen der Formation, die schon eine Form bilden (Geschütz, Lanze, Frost), dazu Heiltürme mit
## Instandsetzung – bis insgesamt `tuerme` bzw. `heiltuerme` stehen (eine Phantom-Verteidigung bringt eigene mit). Außerhalb des
## Schilds, mindestens 4 Felder auseinander, bevorzugt nahe den Fabriken draußen. Alle Türme bekommen einen Kern.
func _tuerme_setzen() -> void:
	var kandidaten: Array = []
	for z: Vector2i in karte.feld:
		if karte.feld[z] != Karte.WALL or karte.ausbau.has(z) or karte.stuetze_von.has(z) or _im_schild(karte.mitte(z)) or (bool(w("gebiete")) and BrakkGebiete.gebiet(z) != "guertel"):   # E: Formtürme nur im Gürtel
			continue
		var form := karte.turm_form(z)
		if form == "" or form == "funk":
			continue
		var naehe := 99.0
		for f: Vector2i in fabrik_hp:
			naehe = minf(naehe, Vector2(f - z).length())
		kandidaten.append([naehe + randf() * 2.0, z, form])
	kandidaten.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var gesetzt: Array[Vector2i] = []
	var heil := 0
	var andere := 0
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM:   # schon da (Phantom-Verteidigung): zählen mit
			gesetzt.append(z)
			if bool(w("gebiete")):
				continue   # E: auf der großen Karte sind das Lagertürme – die Formtürme kommen dazu
			if karte.turm_art.get(z, "") == "heil":
				heil += 1
			else:
				andere += 1
	# E (26.11., Paul): auf der großen Karte kommt der Heilturm zuerst (erst eine fertige Treppe, sonst eine angebaute),
	# sonst ist im engen Gürtel nach den Formtürmen oft kein Wallende mit 4 Feldern Abstand mehr frei
	var nur_heil := bool(w("gebiete"))
	var reihe: Array = (kandidaten + [[]] + kandidaten) if nur_heil else kandidaten   # zwei Durchgänge, dazwischen die Treppe
	for k: Array in reihe:
		if k.is_empty():
			heil = _heil_treppe(gesetzt, heil)
			nur_heil = false
			continue
		var z: Vector2i = k[1]
		var form := str(k[2])
		var ist_heil := form == "heil"
		if (ist_heil and heil >= int(w("heiltuerme"))) or (not ist_heil and andere >= int(w("tuerme"))) or (nur_heil and not ist_heil):
			continue
		if karte.turm_form(z) != form or karte.stuetze_von.has(z):
			continue   # ein schon gesetzter Turm hat die Stützen genommen
		var zu_nah := false
		for g: Vector2i in gesetzt:
			if Vector2(g - z).length() < 4.0:
				zu_nah = true
		if zu_nah:
			continue
		karte.baue_aus(z, Karte.TURM)
		if ist_heil:
			karte.turm_stufe[z] = 3
			karte.turm_faehigkeit[z] = "instand"
			heil += 1
		else:
			andere += 1
		gesetzt.append(z)
	# zu wenige Formen auf der Formation: an gerade Wallstücke einen Erdwall quer anbauen (T-Stück = Geschützturm)
	for z: Vector2i in karte.feld.keys():
		if andere >= int(w("tuerme")):
			break
		if karte.feld.get(z, Karte.FREI) != Karte.WALL or karte.ausbau.has(z) or karte.stuetze_von.has(z) or _im_schild(karte.mitte(z)) or (bool(w("gebiete")) and BrakkGebiete.gebiet(z) != "guertel"):
			continue
		var zu_nah := false
		for g: Vector2i in gesetzt:
			if Vector2(g - z).length() < 4.0:
				zu_nah = true
		if zu_nah or karte.freie_stuetzen(z).size() != 2:
			continue
		var a: Vector2i = karte.freie_stuetzen(z)[0]
		var quer := Vector2i((a - z).y, (a - z).x)
		for n: Vector2i in [z + quer, z - quer]:
			if karte.freie_stuetzen(z).size() == 2 and karte.ist_bebaubar(n) and not karte.ist_basis(n):
				karte.setze(n, Karte.WALL)
				break
		if karte.turm_form(z) == "geschuetz":
			karte.baue_aus(z, Karte.TURM)
			andere += 1
			gesetzt.append(z)
	heil = _heil_treppe(gesetzt, heil)
	for z: Vector2i in gesetzt:
		kern[z] = wf("kern_leben")


## Heilturm mit Instandsetzung: fehlt eine Treppe, zwei Erdwälle schräg an einen Wall setzen (bis `heiltuerme` stehen).
## Hängt die neuen Türme an `gesetzt` an und gibt die neue Zahl der Heiltürme zurück.
## E (26.11., Paul): auf der großen Karte jeder Wall im Gürtel, nicht nur Wallenden – dicke Formationen haben vor den
## Formtürmen gar keine; der Turm wird dort ausdrücklich ein Heilturm (Stützen = das schräge Paar).
func _heil_treppe(gesetzt: Array[Vector2i], heil: int) -> int:
	var gebiete := bool(w("gebiete"))
	for z: Vector2i in karte.feld.keys():
		if heil >= int(w("heiltuerme")):
			break
		if karte.feld.get(z, Karte.FREI) != Karte.WALL or karte.ausbau.has(z) or karte.stuetze_von.has(z) or _im_schild(karte.mitte(z)) or (karte.freie_stuetzen(z).size() > 1 and not gebiete) or (gebiete and BrakkGebiete.gebiet(z) != "guertel"):
			continue
		var zu_nah := false
		for g: Vector2i in gesetzt:
			if Vector2(g - z).length() < 4.0:
				zu_nah = true
		if zu_nah:
			continue
		for d: Vector2i in [Vector2i(1, 1), Vector2i(1, -1)]:
			var ok := true
			for n: Vector2i in [z + d, z - d]:
				if not (karte.ist_bebaubar(n) and not karte.ist_basis(n)) and not (karte.inhalt(n) == Karte.WALL and not karte.ausbau.has(n) and not karte.stuetze_von.has(n)):
					ok = false
			if ok:
				for n: Vector2i in [z + d, z - d]:
					if karte.inhalt(n) != Karte.WALL:
						karte.setze(n, Karte.WALL)
				break
		if karte.turm_form(z) == "heil" or (gebiete and karte._diagonal_paar(z).size() == 2):
			karte.baue_aus(z, Karte.TURM, "heil")
			karte.turm_stufe[z] = 3
			karte.turm_faehigkeit[z] = "instand"
			heil += 1
			gesetzt.append(z)
	return heil


## Rückseite einer Fabrik = freies Nachbarfeld, möglichst zum Technoclan-HQ hin (dort wird sabotiert).
func _rueck_feld(z: Vector2i) -> Vector2i:
	var zum_hq := Vector2(karte.basis - z).normalized()
	var bestes := Karte.KEINE
	var wert := -INF
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := z + d
		if not karte.in_karte(n) or not karte.ist_begehbar(n) or not karte.ist_frei(n):
			continue
		var v := Vector2(d).dot(zum_hq)
		if v > wert:
			wert = v
			bestes = n
	return bestes


## Streifenweg um eine Fabrik: vier erreichbare Felder etwa 3 Felder entfernt (Ecken eines Quadrats).
func _streifenweg(z: Vector2i) -> Array[Vector2i]:
	var weg: Array[Vector2i] = []
	for ecke: Vector2i in [Vector2i(-3, -3), Vector2i(3, -3), Vector2i(3, 3), Vector2i(-3, 3)]:
		var bestes := Karte.KEINE
		var beste := INF
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var n := z + ecke + Vector2i(dx, dy)
				if not karte.in_karte(n) or n.x < Werte.ZONE_SPALTEN or not karte.ist_begehbar(n) or not karte.ist_frei(n) or _im_schild(karte.mitte(n)):
					continue
				var d := Vector2(dx, dy).length()
				if d < beste and not karte.einheiten_weg(z, n).is_empty():
					beste = d
					bestes = n
		if bestes != Karte.KEINE:
			weg.append(bestes)
	return weg


func _frei_2x2(e: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if not karte.ist_bebaubar(e + d):
			return false
	return true


func _im_schild(p: Vector2) -> bool:
	for m: Vector2 in schild_mitten:
		if p.distance_to(m) < SCHILD_RADIUS * Werte.ZELLE:
			return true
	return false


## Brakk startet am Technoclan-HQ – vor dem Schild auf der Seite zum Myriaden-HQ, mit Platz für die drei
## Technogunner zwischen ihm und dem Schild. Findet sich nichts, gilt das freie Feld vor dem Myriaden-HQ.
## Nach dem Classic-Sieg (weiter) steht dort die eigene Verteidigung – dann zuerst Plätze mit möglichst
## wenigen Fabriken im Umkreis von WEITER_START_ABSTAND (sonst fiel Brakk neben seiner alten Frontreihe in Sekunden).
func brakk_start() -> Vector2i:
	var m := schild_mitten[0] if not schild_mitten.is_empty() else karte.mitte(karte.basis)
	var zum_myr := (karte.mitte(Werte.ANGRIFFS_ZELLE) - m).normalized()
	var soll := m + zum_myr * (SCHILD_RADIUS + 2.8) * Werte.ZELLE
	var kandidaten: Array = []
	for y in Werte.ZEILEN:
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN):
			var z := Vector2i(x, y)
			var p := karte.mitte(z)
			var d := p.distance_to(m)
			if not karte.ist_begehbar(z) or not karte.ist_frei(z) or d < (SCHILD_RADIUS + 1.8) * Werte.ZELLE or d > (SCHILD_RADIUS + 7.0) * Werte.ZELLE:
				continue
			var nah := 0
			if weiter:
				for f: Vector2i in spiel.fabriken:
					if karte.mitte(f).distance_to(p) < WEITER_START_ABSTAND * Werte.ZELLE:
						nah += 1
			kandidaten.append([p.distance_to(soll) + nah * 1000.0 * Werte.ZELLE, z])
	kandidaten.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for k: Array in kandidaten:
		if _klare_sicht(karte.mitte(k[1] as Vector2i)):
			return k[1]
	return kandidaten[0][1] if not kandidaten.is_empty() else _start_vor_myriaden()


## Wo die drei Technogunner der Verrat-Sequenz stehen – in Reihe zwischen Brakk (`p`) und dem Schild.
func _verraeter_pos(p: Vector2) -> Array[Vector2]:
	var m := schild_mitten[0] if not schild_mitten.is_empty() else karte.mitte(karte.basis)
	var zum_hq := (m - p).normalized()
	var quer := zum_hq.orthogonal()
	var aus: Array[Vector2] = []
	for i in 3:
		aus.append(p + zum_hq * 2.1 * Werte.ZELLE + quer * (float(i) - 1.0) * 0.8 * Werte.ZELLE)
	return aus


## Klare Sicht am Start – die drei Technogunner stehen frei, kein Erdwall zwischen Brakk, ihnen und dem HQ.
func _klare_sicht(p: Vector2) -> bool:
	var m := schild_mitten[0] if not schild_mitten.is_empty() else karte.mitte(karte.basis)
	for q: Vector2 in _verraeter_pos(p):
		var z := karte.zelle_bei(q)
		if not karte.ist_begehbar(z) or not karte.ist_frei(z) or not karte.sicht_frei(p, q):
			return false
	var rand := m + (p - m).normalized() * (SCHILD_RADIUS - 0.5) * Werte.ZELLE
	if not karte.sicht_frei(p, rand):
		return false
	# auch seitlich nicht an einem Wall kleben (der verdeckt die halbe Sicht)
	var hier := karte.zelle_bei(p)
	for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if karte.inhalt(hier + n) == Karte.WALL:
			return false
	return true


## Freies Feld in den ersten Spalten mit dem größten Abstand zu Stellungen und Türmen (nicht gleich unter Beschuss).
func _start_vor_myriaden() -> Vector2i:
	var bestes := Werte.START_ZELLE + Vector2i(Werte.ZONE_SPALTEN, 0)
	var weiteste := -1.0
	for x in range(Werte.ZONE_SPALTEN, Werte.ZONE_SPALTEN + 4):
		for y in range(1, Werte.ZEILEN - 1):
			var z := Vector2i(x, y)
			if not karte.ist_begehbar(z) or not karte.ist_frei(z):
				continue
			var naechste := 99.0
			for a: Vector2i in karte.ausbau:
				if karte.ausbau[a] == Karte.STELLUNG or karte.ausbau[a] == Karte.TURM:
					naechste = minf(naechste, Vector2(a - z).length())
			if naechste > weiteste:
				weiteste = naechste
				bestes = z
	return bestes


var _warte := 0.0

## Los geht es, sobald Brakk gelandet ist (2.12., Block L – vorher: die Einsatz-Tafel zu; ohne Ego-Sicht nach einer Sekunde).
func _bereit(echt: float) -> bool:
	if spiel.kommandant == null:
		return false
	_warte += echt
	if spiel.ego == null:
		return _warte >= 1.0
	return _warte >= 0.5 and not (spiel.ego as EgoModus).landet()


func starten() -> void:
	laeuft = true
	var k: Kommandant = spiel.kommandant
	if k != null:
		k.daten = k.daten.duplicate()
		k.daten["kletter_abklingzeit"] = float(k.daten["kletter_abklingzeit"]) * wf("mobil_abkling") / 100.0   # Lichttreppe langsamer
	_schnellstart = true
	if not spiel.gegner.has(brakk_ziel):
		spiel.gegner.append(brakk_ziel)
	nemesis.appell([])   # die Drei vom Appell gibt es auch ohne Sequenz (übersprungen, Test)
	spiel.melde(tr("Befehl 24: Der Technoclan hat sich gegen dich gewandt. Übersteh %d Minuten.") % roundi(wf("ueberleben_sek") / 60.0), 10.0)


# ------------------------------------------------------------------ Verrat-Sequenz (20.11.)

## Brakk am Technoclan-HQ, drei Technogunner in Reihe zwischen ihm und dem (noch offenen) Schild, Blick zum HQ.
## Verrat24 tippt die Zeilen; die Ereignisse hier: anlegen (drehen, Anziel-Pose), verrat (roter Rand, Schild schließt sich),
## schuss (Einschlag neben Brakk), ueberspringen ([Esc]: alles auf einmal).
func _verrat_beginnen() -> void:
	verrat = Verrat24.new()
	if weiter:
		verrat.zeilen = Verrat24.ZEILEN_WEITER   # nach dem Sieg – mit Schockimpuls
	add_child(verrat)
	auftakt.beginnen(verrat)
	verrat.ereignis.connect(_verrat_ereignis)
	verrat.fertig.connect(_verrat_ende)
	print("ORDER24 Verrat: Brakk geht von %s nach %s, drei Technoclan-Soldaten vor dem Schild" % [str(karte.zelle_bei(auftakt.start)), str(karte.zelle_bei(auftakt.platz))])


## Die Drei vom Appell, jeder in seiner Truppenart, in Reihe vor dem offenen Schild, Blick zu Brakk (`p`).
func appell_stellen(p: Vector2) -> Array[Einheit]:
	var von := karte.basis
	for z: Vector2i in spiel.fabriken:
		if not fabrik_hp.has(z) and str(spiel.fabriken[z]["typ"]) != "pilot":
			von = z
	_verraeter.clear()
	for q: Vector2 in _verraeter_pos(p):
		var e := _neue_truppe(str(Nemesis.APPELL[_verraeter.size()][2]), von, 0)
		e.position = q
		e._sprite.flip_h = p.x < e.position.x
		_verraeter.append(e)
	nemesis.appell(_verraeter)   # die Drei vom Appell sind von Anfang an Personen mit Namen
	schild_auf = 0.0
	var aus: Array[Einheit] = []
	aus.assign(_verraeter)
	return aus


## Steuerung gesperrt, solange die Sequenz läuft (ego_modus._frei).
func sperrt_steuerung() -> bool:
	return verrat != null or szene_laeuft() or (arena != null and arena.werte_offen())   # H-10: Werte-Tafel der Bossarena offen


## Läuft eine geführte Szene (Auftakt oder Auftritt eines Bosses)? Dann sind HUD und Namensschilder aus.
func szene_laeuft() -> bool:
	return auftakt.laeuft() or (herausforderer != null and herausforderer.auftritt.laeuft())


func _verrat_ereignis(was: String) -> void:
	var k: Kommandant = spiel.kommandant
	match was:
		"anlegen", "ueberspringen":
			for e: Einheit in _verraeter:
				if is_instance_valid(e):
					e._sprite.flip_h = k.position.x < e.position.x
					e.zustand = Einheit.Zustand.AUF_POSTEN   # nur für die Anziel-Pose (die Haltung aus der Stellung)
			if was == "ueberspringen":
				_verrat_schnell = true
				schild_auf = 1.0
				if weiter:
					_schock()   # auch übersprungen: Erfahrung und Ringe sind weg
			else:
				Ton.spiele(spiel, "boss_telegraph", -2.0, 0.0, "tc-arc")
		"schock":
			_schock()
		"verrat":
			Ton.spiele(spiel, "boss_auftritt", -3.0, 0.0, "alert")
			var tw := create_tween()
			tw.tween_property(self, "schild_auf", 1.0, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"schuss":
			var schuetze: Einheit = _verraeter[1] if _verraeter.size() > 1 and is_instance_valid(_verraeter[1]) else null
			var neben := k.position + (k.position - (schuetze.position if schuetze != null else k.position)).orthogonal().normalized() * 0.55 * Werte.ZELLE
			_schuss3d(schuetze.position if schuetze != null else neben, neben)
			Ton.spiele(spiel, "tc-rail", -2.0)
			if spiel.ego != null:
				auftakt.stoss(1.0)


var _verrat_schnell := false

func _verrat_ende() -> void:
	for e: Einheit in _verraeter:
		if is_instance_valid(e):
			e.zustand = Einheit.Zustand.BODEN
	nemesis.appell_abtreten(_verraeter)   # Beam in den Schild – sie rüsten um und kommen mit dem ersten Elitetrupp
	_verraeter.clear()
	schild_auf = 1.0
	auftakt.uebergeben(_verrat_schnell)
	verrat_fertig = true
	spiel.erfolg("befehl24")   # Erfolg – die Flucht beginnt
	if verrat != null:
		verrat.queue_free()
	verrat = null
	print("ORDER24 Verrat vorbei – die Uhr läuft")


## Laserstrahl vom Verräter auf den Boden neben Brakk, mit Einschlag (Platzhalter aus Kästen).
func _schuss3d(von: Vector2, nach: Vector2) -> void:
	var hd: HdAnsicht = spiel.hd
	if hd == null:
		return
	var a := Vector3(von.x / Werte.ZELLE, 0.55, (von.y - Werte.KARTE_OBEN) / Werte.ZELLE)
	var b := Vector3(nach.x / Werte.ZELLE, 0.05, (nach.y - Werte.KARTE_OBEN) / Werte.ZELLE)
	var strahl := _kasten3d(hd, Vector3(0.05, 0.05, a.distance_to(b)), Color("9dff8a"), (a + b) / 2.0)
	strahl.look_at_from_position((a + b) / 2.0, b, Vector3.UP)
	var blitz := _kasten3d(hd, Vector3(0.5, 0.08, 0.5), Color("ffe14d"), b)
	for kn: MeshInstance3D in [strahl, blitz]:
		var tw := kn.create_tween()
		tw.tween_property(kn, "transparency", 1.0, 0.45)
		tw.tween_callback(kn.queue_free)


# ------------------------------------------------------------------ Ablauf

func _process(delta: float) -> void:
	var echt := delta / maxf(Engine.time_scale, 0.01)
	auftakt.weiter(echt)
	speerspitze.waechter()
	if not laeuft and not vorbei and spiel.phase == 0 and _bereit(echt) and not (verrat_fertig and auftakt.laeuft()):
		if verrat_ueberspringen:
			auftakt.abbrechen()
		if verrat_fertig or verrat_ueberspringen or spiel.ego == null:
			starten()
			spiel.starte_welle(true)   # Kampf ohne Myriaden-Welle: die Fabriken produzieren, die Uhr läuft
		elif verrat == null:
			_verrat_beginnen()   # erst die Verrat-Sequenz, die Uhr startet danach
	if verrat != null or auftakt.laeuft():
		_3d_pflegen()
	if not laeuft or vorbei or spiel.phase != 1:
		return
	if herausforderer.auftritt.laeuft():   # Auftritt eines Bosses: alles andere ruht
		tafeln.weiter(echt)
		_3d_pflegen()
		return
	zeit += echt
	_musik_pflegen()
	var k: Kommandant = spiel.kommandant
	if k == null:
		return
	if k.gefallen:
		_ende(false)
		return
	brakk_ziel.position = k.position
	brakk_ziel.leben = k.leben
	brakk_ziel.max_leben = k.max_leben
	_schild_halten(k)
	if _schnellstart:
		_schnellstart_pruefen()
	stellungen.weiter(echt)
	_ziel_takt -= delta
	if _ziel_takt <= 0.0:
		_ziel_takt = 0.25
		_ziele_pflegen()
		_deckung_pruefen(k)
	if in_deckung:
		deckung_sek += echt
	_ladungen_pflegen(k, echt)
	ladung_halten.weiter(echt)
	beutewerk._beute_pflegen(k)
	tafeln.weiter(echt)
	herausforderer.weiter(echt)
	funkwerk.weiter(echt)
	var gesperrt := herausforderer.sperrt()
	if gesperrt:
		_fahrplan_ruht(echt)
		herausforderer.plan.heimwaerts(echt)
	elif _war_gesperrt:
		_naechste_welle = maxf(_naechste_welle, zeit + wf("boss_ruhe_sek"))
	_war_gesperrt = gesperrt
	speerspitze.weiter(echt, k)
	_tuerme_pflegen(echt)
	_fabriken_pflegen(k, echt)
	if not gesperrt:
		ueberlast.weiter(echt)
		wegweiser.weiter()
	_abstand_halten(echt)
	_takt -= echt
	if _takt <= 0.0:
		_takt = 1.0
		_ablauf(k)   # Phasen, Jagdtrupps, Wellen, Vorstoß
	if jagd:
		if phase() == "vorstoss" and not hq_eingenommen and not herausforderer.sperrt():
			_vorstoss(echt)
	_medkits_pflegen(k, echt)
	if zuflucht != null and not gesperrt:
		zuflucht.weiter(echt, k)   # E4: Aufenthaltsuhr, Depot, Kasten, Umformen (F1: ruht im Duell)
	front.weiter(echt, gesperrt)
	_3d_pflegen()
	if wf("ueberleben_sek") > 0.0 and zeit >= wf("ueberleben_sek") and not geheim:
		_ende(true)
	# hält Brakk das Myriaden-HQ bis geheim_ab, beginnt der geheime Verlauf
	if not geheim and wf("geheim_ab") > 0.0 and plan_zeit() >= wf("geheim_ab") and not hq_eingenommen and not herausforderer.plan.haelt_wellen():
		ueberlaeufer._geheim_starten()
	if geheim:
		ueberlaeufer._geheim_pflegen(k, echt)
		geschuetze.weiter(echt)


## Brakk kommt nicht in den Schild des HQ (am Rand wird er hinausgeschoben).
func _schild_halten(k: Kommandant) -> void:
	for i in schild_mitten.size():
		if i == 0 and hq_schild_aus:
			continue   # Überläufer – Schild des Technoclan-HQ gefallen
		var m: Vector2 = schild_mitten[i]
		var r := SCHILD_RADIUS * Werte.ZELLE
		var d := k.position - m
		if d.length() < r:
			k.position = m + (d.normalized() if d.length() > 0.1 else Vector2.LEFT) * r
			k.anker = k.position


func restzeit() -> float:
	return maxf(0.0, wf("ueberleben_sek") - zeit)


## Uhr oben – endlos (ueberleben_sek 0) zählt sie die überstandene Zeit hoch, sonst herunter.
func uhr_sek() -> float:
	return zeit if wf("ueberleben_sek") <= 0.0 else restzeit()


# ------------------------------------------------------------------ Truppen der Fabriken (20.11.)

## So viele Truppen hält eine Fabrik am Leben (-1 = wie im normalen Spiel). Draußen Stellungen plus Streife, im Schild
## keine (von dort kommen nur die Jagdtrupps), die Pilotenfabrik der Batterie wie immer.
func truppen_limit(z: Vector2i) -> int:
	if not spiel.fabriken.has(z) or str(spiel.fabriken[z]["typ"]) == "pilot":
		return -1
	if not fabrik_hp.has(z):
		return int(w("besatzung_innen"))   # Verteidiger im Schild
	return _lager_stellungen(z) + _lager_streife(z)   # E: auf der großen Karte je Gebiet


## Mindestabstand – Technoclan-Truppen am Boden halten in jedem Zustand abstand_min Felder zueinander
## (Trennkraft wie bei Boids, ohne den Weg zu ändern; Stellungen ausgenommen). Nachbarn über Feld-Eimer statt aller Paare.
## Ursache der Stapel: Streife und Ersatz eines Lagers laufen dieselben vier Eckfelder ab und stehen auf der Feldmitte, nur
## ±10 px Zufallsversatz auseinander; Alarm-Ziele (_freies_feld_nahe) fallen oft auf dasselbe Feld.
func _abstand_halten(echt: float) -> void:
	var min_abstand := wf("abstand_min") * Werte.ZELLE
	if min_abstand <= 0.0 or echt <= 0.0:
		return
	var eimer := {}
	var alle: Array = []
	for x in _truppen():
		var u := x as Einheit
		if u.zustand != Einheit.Zustand.BODEN or u.leben <= 0.0:
			continue
		alle.append(u)
		var z := karte.zelle_bei(u.position)
		if not eimer.has(z):
			eimer[z] = []
		(eimer[z] as Array).append(u)
	var max_schub := ABSTAND_SCHUB * Werte.ZELLE * echt
	for u: Einheit in alle:
		var z := karte.zelle_bei(u.position)
		var schub := Vector2.ZERO
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				for v: Einheit in eimer.get(z + Vector2i(dx, dy), []):
					if v == u:
						continue
					var d := u.position - v.position
					var l := d.length()
					if l >= min_abstand:
						continue
					if l < 0.01:   # genau aufeinander: feste Richtung je Paar
						d = Vector2.RIGHT.rotated(float(u.get_instance_id() % 628) / 100.0)
						l = 0.01
					schub += d / l * (min_abstand - l) * 0.5
		if schub == Vector2.ZERO:
			continue
		var neu := u.position + schub.limit_length(max_schub)
		if not karte.ist_begehbar(karte.zelle_bei(neu)):
			continue
		u.position = neu
		# am letzten Wegpunkt weggeschoben: gilt als angekommen (sonst tritt er dort auf der Stelle)
		if u._punkte.size() == 1 and u.position.distance_to(u._punkte[0]) <= min_abstand:
			u._punkte.clear()


## Truppe einer Fabrik im Schild (Verteidiger der Basis, keine Jäger aus der Besatzung).
func _ist_innen(e: Einheit) -> bool:
	return spiel.fabriken.has(e.fabrik_zelle) and not fabrik_hp.has(e.fabrik_zelle) and str(spiel.fabriken[e.fabrik_zelle]["typ"]) != "pilot"


## Jede neue Technoclan-Truppe in Befehl 24 ist schwächer (truppen_leben), es gibt dafür mehr Fabriken.
func neue_einheit(e: Einheit) -> void:
	var minuten := plan_zeit() / 60.0   # Eskalation – nicht nur Leben, auch Schaden und Tempo wachsen mit der Zeit
	var truppe := not bool(e.daten.get("elite", false)) and not e.ist_pilot and not (herausforderer != null and herausforderer.laeuft())
	e.max_leben *= wf("truppen_leben") / 100.0 * leben_mal(plan_zeit(), truppe)
	e.leben = e.max_leben
	e.daten = e.daten.duplicate()
	e.daten["schaden"] = float(e.daten["schaden"]) * schaden_mal(plan_zeit())
	e.daten["tempo"] = float(e.daten["tempo"]) * minf(1.0 + wf("tempo_max") / 100.0, 1.0 + wf("tempo_je_min") / 100.0 * minuten)
	Befehl24Feindbild.anziehen(e)   # H4 (1.12., Paul): Feind-Kennung – das Visier glüht


## Leben einer neuen Truppe nach Fahrplanzeit; einfache Truppen bekommen am Anfang frueh_leben dazu.
func leben_mal(sek: float, truppe: bool) -> float:
	var frueh := wf("frueh_leben") * clampf(1.0 - sek / maxf(1.0, wf("frueh_leben_bis")), 0.0, 1.0) if truppe else 0.0
	return 1.0 + (frueh + wf("leben_je_min") * sek / 60.0) / 100.0


## Schaden einer neuen Truppe nach Fahrplanzeit: steigt bis staerke_deckel_ab, danach nur noch langsam;
## ab Stufe 3 (faehigkeit_ab) höchstens staerke_stufe3_max.
func schaden_mal(sek: float) -> float:
	var deckel := wf("staerke_deckel_ab")
	var mal := 1.0 + (wf("staerke_je_min") * minf(sek, deckel) + wf("staerke_spaet") * maxf(0.0, sek - deckel)) / 6000.0
	if sek >= wf("faehigkeit_ab"):
		mal = minf(mal, 1.0 + wf("staerke_stufe3_max") / 100.0)
	return mal


## Zusätzliche Männer je Jagdwelle nach Fahrplanzeit: bis welle_wachsen_spaet_ab einer je welle_wachsen_sek,
## danach einer je welle_wachsen_spaet_sek.
func welle_wachsen(sek: float) -> int:
	var spaet := wf("welle_wachsen_spaet_ab")
	var frueh := floori(maxf(0.0, minf(sek, spaet) - wf("jagd_start")) / maxf(10.0, wf("welle_wachsen_sek")))
	return frueh + floori(maxf(0.0, sek - maxf(spaet, wf("jagd_start"))) / maxf(10.0, wf("welle_wachsen_spaet_sek")))


## Läuft Brakk auf den Erdwällen, reichen die Türme weiter (und er ist ihr einziges Ziel).
func turm_bonus() -> float:
	var k: Kommandant = spiel.kommandant
	return wf("turm_wall_bonus") if laeuft and k != null and k.oben else 0.0


## Produktionszyklus – zu Beginn steht die Besatzung sofort (Schnellstart), danach Ersatz alle produktion_sek.
func produktion_sek() -> float:
	return 0.01 if _schnellstart else maxf(0.5, wf("produktion_sek"))


## Anfangsbesatzung im Browser: je Takt nur eine Truppe statt einer je Fabrik (elf auf einmal halten das Bild an).
func eins_je_takt() -> bool:
	return _schnellstart and OS.has_feature("web")


func _schnellstart_pruefen() -> void:
	for z: Vector2i in spiel.fabriken:
		if truppen_limit(z) >= 0 and (spiel.fabriken[z]["einheiten"] as Array).size() < truppen_limit(z):
			return
	_schnellstart = false


## Eine Technoclan-Truppe ist gefallen (main.einheit_gefallen): vielleicht bleibt eine Sprengladung liegen.
func gefallen(e: Einheit) -> void:
	if e.ist_pilot or not laeuft:
		return
	stellungen.gefallen(e)
	var chance := wf("spreng_drop_elite") if bool(e.daten.get("elite", false)) else wf("spreng_drop")   # Elite 50 % statt immer
	if randf() * 100.0 < chance:
		ladung_fallen_lassen(e.position)


## Sprengladung fällt zu Boden. Sie liegt ladung_liegt_sek; liegen schon ladung_liegt_max gefallene,
## verschwindet die älteste sofort. Die Ladung am Myriaden-HQ („bleibt“) zählt nicht mit und verschwindet nicht.
func ladung_fallen_lassen(p: Vector2) -> void:
	var gefallen := ladungen_boden.filter(func(l: Dictionary) -> bool: return not bool(l.get("bleibt", false)))
	while gefallen.size() >= int(w("ladung_liegt_max")):
		var alt: Dictionary = gefallen.pop_front()
		_ladung_weg(alt)
	ladungen_boden.append({"pos": p, "knoten": null, "bis": zeit + wf("ladung_liegt_sek")})


func _ladung_weg(l: Dictionary) -> void:
	ladungen_boden.erase(l)
	if l["knoten"] != null and is_instance_valid(l["knoten"]):
		(l["knoten"] as Node3D).queue_free()


# ------------------------------------------------------------------ Sicht und Deckung (20.11.)

## Keine Stellung sieht Brakk (in ihrer Reichweite und mit der Sichtregel von oben) = in Deckung.
func _deckung_pruefen(k: Kommandant) -> void:
	in_deckung = true
	for x in spiel.einheiten:
		if not is_instance_valid(x) or x == k:
			continue
		var e := x as Einheit
		if e.zustand != Einheit.Zustand.AUF_POSTEN or karte.inhalt(e.posten_zelle) != Karte.WALL:
			continue
		if e.position.distance_to(k.position) <= e.reichweite_jetzt() * Werte.ZELLE and karte.sicht_von_wall(e.posten_zelle, e.position, k.position):
			in_deckung = false
			sichter = e   # Nemesis – wer ihn gesichtet hat
			return


# ------------------------------------------------------------------ Ziele für Brakk (Stellvertreter)

func ego_ziele() -> Array:
	var aus: Array = []
	for t: TechnoZiel in _ziele.values():
		if not t._tot:
			if t.art == "schild" and not speerspitze.schilde.has(t.traeger):
				continue
			t.ablauf()   # Markierung und Bremse laufen ab
			aus.append(t)
	return aus


## Ein Ziel sofort aus der Liste (sonst erst im nächsten Takt von _ziele_pflegen).
func ziel_weg(schluessel: String) -> void:
	var t: TechnoZiel = _ziele.get(schluessel, null)
	if t != null:
		t._tot = true


func _ziele_pflegen() -> void:
	var noch := {}
	var bp: Vector2 = spiel.kommandant.position
	for e in spiel.einheiten:
		if not is_instance_valid(e) or e == spiel.kommandant or not (e as Einheit).visible or (e as Einheit).in_batterie() or (e as Einheit).kampfunfaehig:
			continue   # kampfunfähige Personen sind kein Ziel mehr
		if (e as Einheit).has_meta("weg"):
			continue   # Scharfschützen-Boss setzt unsichtbar um
		var schl := "e%d" % e.get_instance_id()
		noch[schl] = true
		var t: TechnoZiel = _ziele.get(schl, null)
		if t == null:
			t = _neues_ziel(schl)
			t.einheit = e
			t.art = "stellung" if (e as Einheit).in_stellung() else "truppe"
		t.position = (e as Einheit).position
		t.leben = (e as Einheit).leben
		t.max_leben = (e as Einheit).max_leben
		if herausforderer != null and herausforderer.ist_er(e):
			t.set_meta("treffer_hoehe", float((e as Einheit).get_meta("treffer_mitte", 0.42)) + float((e as Einheit).get_meta("hebt_ab", 0.0)))   # C3: Sonde 7 schwebt – Brakk trifft sie dort
			if (e as Einheit).has_meta("treffer_radius"):
				t.set_meta("treffer_radius", float((e as Einheit).get_meta("treffer_radius")))   # Sonde 7 als Figur – größere Trefferfläche
		t.art = "stellung" if (e as Einheit).in_stellung() else "truppe"
	# Fabriken außerhalb (Leben fabrik_leben) und Turmkerne; Erdwälle sind kein Ziel mehr (nur Sprengladungen)
	for z: Vector2i in fabrik_hp:
		var p := karte.mitte(z)
		if karte.inhalt(z) != Karte.FABRIK or p.distance_to(bp) > 14.0 * Werte.ZELLE:
			continue
		var schl := "f%d,%d" % [z.x, z.y]
		noch[schl] = true
		var t: TechnoZiel = _ziele.get(schl, null)
		if t == null:
			t = _neues_ziel(schl)
			t.zelle = z
			t.art = "fabrik"
			t.set_meta("treffer_hoehe", 0.5)
			t.set_meta("treffer_radius", 0.7)
		t.position = p
		t.leben = float(fabrik_hp[z])
		t.max_leben = wf("fabrik_leben")
	for z: Vector2i in kern:
		if karte.ausbau.get(z, Karte.FREI) != Karte.TURM or karte.turm_lahm(z) or karte.mitte(z).distance_to(bp) > 14.0 * Werte.ZELLE:
			continue
		var schl := "k%d,%d" % [z.x, z.y]
		noch[schl] = true
		var t: TechnoZiel = _ziele.get(schl, null)
		if t == null:
			t = _neues_ziel(schl)
			t.zelle = z
			t.art = "kern"
		t.position = karte.mitte(z)
		t.set_meta("treffer_hoehe", 0.9)   # der Kern sitzt oben im Turm und ist gut zu treffen
		t.set_meta("treffer_radius", 0.6)
		t.leben = float(kern[z])
		t.max_leben = wf("kern_leben")
	for id: int in speerspitze.schilde:   # Frontschilde der Schildträger
		var s: Dictionary = speerspitze.schilde[id]
		if not is_instance_valid(s["e"]):
			continue
		var schl := "s%d" % id
		noch[schl] = true
		var t: TechnoZiel = _ziele.get(schl, null)
		if t == null:
			t = _neues_ziel(schl)
			t.traeger = id
			t.art = "schild"
			t.set_meta("treffer_hoehe", 0.9)
		t._tot = false
		t.position = speerspitze._mitte(s)
		t.leben = float(s["leben"])
		t.max_leben = float(s["max"])
	# Überläufer – ohne Schild ist das Technoclan-HQ ein Ziel für Brakks Waffen
	if geheim and hq_schild_aus and tc_hq_leben > 0.0:
		noch["hq"] = true
		var th: TechnoZiel = _ziele.get("hq", null)
		if th == null:
			th = _neues_ziel("hq")
			th.zelle = karte.basis
			th.art = "hq"
			th.set_meta("treffer_hoehe", 0.8)
			th.set_meta("treffer_radius", 1.0)
		th.position = karte.mitte(karte.basis) + Vector2(0, -Werte.ZELLE * 0.5)
		th.leben = tc_hq_leben
		th.max_leben = wf("geheim_hq_leben")
	for schl: String in _ziele.keys():
		if not noch.has(schl):
			var t: TechnoZiel = _ziele[schl]
			t._tot = true
			if is_instance_valid(t.einheit):
				t.einheit.remove_meta("brakk_gebremst")
			_ziele.erase(schl)
			t.free()
	for t: TechnoZiel in _ziele.values():
		t.ablauf()   # auch wenn Brakk gerade nicht zielt


func _neues_ziel(schl: String) -> TechnoZiel:
	var t := TechnoZiel.new()
	t.o24 = self
	t.spiel = spiel
	t.karte = karte
	t.typ = "hund"
	t.daten = Werte.GEGNER["hund"]
	t.rolle = "hund"
	t.visible = false
	_ziele[schl] = t
	return t


## Ego-Sicht – Brakk springt oder tumbelt (der Herausforderer schaut es sich ab).
func brakk_bewegung(art: String, r: Vector2 = Vector2.ZERO) -> void:
	if laeuft and not vorbei and nemesis != null and nemesis.lernen != null:
		nemesis.lernen.bewegung(art, r)
	brakk_aktion(art)


## C2 (26.11.): Brakk springt, tumbelt oder setzt eine Lichtsäule – der Bosstyp reagiert (Ankerwurf reißen, Gel lösen,
## Lichtsäulen zählen).
func brakk_aktion(art: String) -> void:
	if not laeuft or vorbei or herausforderer == null:
		return
	if art == "saeule":
		herausforderer.saeulen += 1
	if herausforderer.zustand == "duell" and herausforderer.typ != null:
		herausforderer.typ.brakk_aktion(art)


## E4 (26.11., Paul): Steht Brakk in einer Zuflucht? Dann zielen Türme und Stellungen nicht auf ihn (Bodentruppen schon).
func brakk_in_zuflucht() -> bool:
	return zuflucht != null and zuflucht.brakk_drin()


## E4: Minikarte der Ego-Sicht – Felsen, Zufluchten (Kreuz) und verlorene Zufluchten (Lager).
func minikarte(ci: CanvasItem, o: Vector2, zelle: float) -> void:
	if zuflucht != null:
		zuflucht.minikarte(ci, o, zelle)
	geschuetze.bild.minikarte(ci, o, zelle)


## C1 (26.11., Paul): Trennt die Lichtwand des Kampfplatzes die Strecke a → b (Bildpunkte)? Dann der Punkt an der Wand,
## sonst Vector2.INF. Für Schüsse von draußen hinein und von drinnen hinaus.
func lichtwand_schnitt(a: Vector2, b: Vector2) -> Vector2:
	return herausforderer.kampfplatz.schnitt(a, b) if herausforderer != null else Vector2.INF


## Ist dieses Ziel der Herausforderer? (Der Ladestrahl nimmt ihm so viel wie einem großen Gegner.)
func ist_herausforderer_ziel(g: Gegner) -> bool:
	return g is TechnoZiel and herausforderer != null and herausforderer.ist_er((g as TechnoZiel).einheit)


## Brakk hat einen Stellvertreter getroffen.
func treffer(t: TechnoZiel, menge: float) -> void:
	if t.einheit != null:
		if not is_instance_valid(t.einheit):
			t._tot = true
			return
		var e: Einheit = t.einheit
		if e.kampfunfaehig:
			t._tot = true   # Nemesis – liegt schon am Boden (zählt nicht noch einmal als Kill)
			return
		if herausforderer.typ != null and herausforderer.typ.blockt(e):
			return   # unter dem Schild seines Bosses
		if spiel.schuss_herkunft != Vector2.INF and not (spiel.kommandant as Kommandant).oben:
			var schild := speerspitze.deckt(spiel.schuss_herkunft, e.position)
			if schild != 0:
				speerspitze.schild_treffer(schild, menge)   # direkter Schuss von vorn; Flächenschaden geht durch
				return
		nemesis.von_brakk(e)   # Begegnung läuft
		nemesis.faehigkeiten.von_brakk(e, str(spiel.brakk_quelle) == "lanze")   # Ladestrahl stoppt den Sturmlauf
		if str(spiel.brakk_quelle) == "lanze":
			nemesis.gewohnheiten.fernschuss(e)   # Kampf aus der Ferne zählt
		menge *= nemesis.gewohnheiten.schild_faktor(e)   # Frontschild – von vorn nur 25 %
		if herausforderer.ist_er(e):
			menge *= herausforderer.schutz_faktor()   # Vergeltung mit dem Wallring
			if herausforderer.typ != null:
				menge = herausforderer.typ.vor_treffer(menge)   # C3: Sonde 7 – Heil-Impuls brechen, geborgen statt gefallen
			herausforderer.zaehle_boss_schaden(menge)   # G2: Zählung (Fenster genutzt)
		if e == pilot and str(spiel.brakk_quelle) == "lanze":
			menge = minf(menge, e.max_leben * wf("pilot_lanze_max") / 100.0)
		herausforderer.plan.schuss(e.get_instance_id())
		funkwerk.treffer()
		var war_stellung := e.in_stellung()
		var kg_ort := ("s:%s" % str(e.posten_zelle)) if war_stellung else ("f:%s" % str(e.fabrik_zelle))
		var elite := bool(e.daten.get("elite", false))
		_alarm_auf_brakk(spiel.kommandant)   # wer angegriffen wird, ruft Hilfe
		stellungen.beschossen(e)
		var vor := e.leben
		e.nimm_schaden(menge)
		hqgang.getroffen(e)
		nemesis.erlitten(e, vor - maxf(e.leben, 0.0))   # eigener Schaden in der Begegnung
		t.leben = e.leben
		if e.leben <= 0.0 or not is_instance_valid(e):
			nemesis.lernen.kill()   # Aufenthaltskarte – von hier aus hat Brakk getötet
			t._tot = true
			sabotage["truppen"] = int(sabotage["truppen"]) + 1
			kills += 1
			gebiet_zaehlen("kills", 1.0)   # E: wo Brakk stand
			beutewerk._kopfgeld(kg_ort, 3 if elite else 1)   # Elite bringt dreifaches Kopfgeld
			var kk: Kommandant = spiel.kommandant
			if kk != null and kk.fortschritt != null and int(w("xp_kill")) > 0:
				kk.fortschritt.gib(int(w("xp_kill")) * (3 if elite else 1), kk)   # mehr Erfahrung je Kill
			if war_stellung and int(w("praemie_stellung")) > 0:
				beutewerk._praemie("stellungen", int(w("praemie_stellung")), tr("Stellung geleert"))
			elif war_stellung:
				sabotage["stellungen"] = int(sabotage["stellungen"]) + 1
		return
	if t.art == "schild":
		speerspitze.schild_treffer(t.traeger, menge)
		t.leben = float((speerspitze.schilde.get(t.traeger, {}) as Dictionary).get("leben", 0.0))
		return
	if t.art == "hq":
		ueberlaeufer._tc_hq_treffer(menge * BAU_SCHADEN)
		t.leben = tc_hq_leben
		return
	var z := t.zelle
	if t.art == "kern":
		kern_treffer(z, menge)
		t.leben = float(kern.get(z, 0.0))
		if karte.turm_lahm(z):
			t._tot = true
		return
	if t.art == "fabrik":
		var schaden := menge * BAU_SCHADEN
		if str(spiel.brakk_quelle) == "lanze":
			schaden = maxf(schaden, wf("fabrik_leben") * LANZE_FABRIK)   # der Ladestrahl zählt mit 10 % Max-Leben
		fabrik_treffer(z, schaden)
		t.leben = float(fabrik_hp.get(z, 0.0))
		if not fabrik_hp.has(z):
			t._tot = true


## Schaden an einer Fabrik außerhalb; leer = Trümmer (kommt nicht wieder).
func fabrik_treffer(z: Vector2i, schaden: float) -> void:
	if not fabrik_hp.has(z) or karte.inhalt(z) != Karte.FABRIK:
		return
	_alarm(z)
	_fabrik_getroffen[z] = zeit
	fabrik_hp[z] = float(fabrik_hp[z]) - schaden
	if float(fabrik_hp[z]) <= 0.0:
		fabrik_faellt(z, tr("Fabrik zerstört"), int(w("praemie_fabrik")), int(w("xp_fabrik")))


## Trümmer statt Fabrik, ein Ring als Beute (zerschossen oder nach Sabotage gesprengt).
func fabrik_faellt(z: Vector2i, text: String, betrag: int, xp: int) -> void:
	fabrik_hp.erase(z)
	lahm.erase(z)
	if spiel.fabriken.has(z):
		for e: Variant in (spiel.fabriken[z]["einheiten"] as Array):
			if is_instance_valid(e):
				(e as Einheit).fabrik_zelle = Karte.KEINE
		spiel.fabriken.erase(z)
	karte.fest.erase(z)
	karte.entferne(z)
	karte.aktualisiere_pfad()
	truemmer.append(z)
	if Werte.grafik_neu:
		spiel.effekte.fx("g_tod", karte.mitte(z) + Vector2(0, 16), 1.0)
	beutewerk._praemie("fabriken", betrag, text, xp)
	beute_legen(z)
	print("ORDER24 Fabrik %s zerstört bei %.0f s" % [str(z), zeit])


# ------------------------------------------------------------------ Beute aus zerstörten Fabriken (25.11., Paul)
# wohnt in scripts/befehl24_beute.gd (`beutewerk`).
# Hier bleiben, weil Kits, Touch, Lexikon oder Tests sie direkt nutzen:

## Ringarten, die als Beute infrage kommen: Brakk trägt sie nicht, und sie liegt noch nirgends.
func beute_arten() -> Array:
	var k: Kommandant = spiel.kommandant
	if k == null or k.fortschritt == null:
		return []
	var liegt: Array = beute_boden.map(func(b: Dictionary) -> String: return str(b["ring"]))
	return BrakkFortschritt.RINGE.keys().filter(func(r: String) -> bool: return k.fortschritt.ring_stufe(r) == 0 and not liegt.has(r))


## Auf dem Trümmerfeld liegt ein Ring einer neuen Art – nie eine Stufe auf einen vorhandenen. Hat Brakk alle Arten,
## liegt stattdessen Gold (BEUTE_GOLD_ANTEIL der Fabrik-Prämie). Sie bleibt liegen, bis Brakk sie aufhebt.
func beute_legen(z: Vector2i) -> void:
	var arten := beute_arten()
	beute_boden.append({"pos": karte.mitte(z), "ring": str(arten.pick_random()) if not arten.is_empty() else "", "knoten": null, "hinweis": -99.0})
	Ton.spiele(spiel, "ui-achievement", -4.0, 0.0, "alert")


## Der Herausforderer lässt sofort einen Ring fallen – eine neue Art. Trägt Brakk schon so viele Ringe,
## wie er je tragen kann, ist es eine Stufe für einen davon (das gibt es nur hier). Sind alle auf der höchsten: Gold.
func beute_legen_herausforderer(pos: Vector2) -> void:
	var ort := pos
	if not karte.ist_frei(karte.zelle_bei(pos)):
		ort = karte.mitte(_freies_feld_bei(pos, karte.zelle_bei(spiel.kommandant.position)))
	var b := {"pos": ort, "ring": "", "knoten": null, "hinweis": -99.0, "herausforderer": true, "stufe": false}
	beutewerk._beute_waehlen(b)
	beute_boden.append(b)
	Ton.spiele(spiel, "ui-achievement", -4.0, 0.0, "alert")


const RING_BILD := 64   # Kantenlänge des Ringbilds in Pixeln


## Ringbild: dunkler Grundring, darauf der gefüllte Teil in Technoclan-Lila ab 12 Uhr im Uhrzeigersinn.
static func ring_bild(anteil: float, farbe: Color = TECHNO_FARBE) -> Image:
	var img := Image.create(RING_BILD, RING_BILD, false, Image.FORMAT_RGBA8)
	var m := RING_BILD / 2.0
	for y in RING_BILD:
		for x in RING_BILD:
			var d := Vector2(x + 0.5 - m, y + 0.5 - m)
			var r := d.length()
			if r < m * 0.62 or r > m * 0.98:
				continue
			var winkel := fposmod(atan2(d.x, -d.y), TAU)   # 0 oben, wächst im Uhrzeigersinn
			var voll := winkel <= anteil * TAU
			img.set_pixel(x, y, farbe if voll else Color(0.1, 0.06, 0.16, 0.7))
	return img


## F4 (26.11., Paul): Gold-Einkommen × gold_faktor. Der Rest hinter dem Komma wird mitgeführt – so stimmt auch die
## Summe vieler kleiner Kopfgelder (7 × 0,8 gibt abwechselnd 5 und 6). `gold_roh`: was es ohne Faktor gewesen wäre.
var gold_roh := 0


func gold(betrag: int) -> int:
	if betrag <= 0:
		return betrag
	gold_roh += betrag
	var g := float(betrag) * wf("gold_faktor") + beutewerk._gold_rest
	var ganz := floori(g + 0.0001)
	beutewerk._gold_rest = g - float(ganz)
	return ganz


## Flächenschaden von Brakk (Druckwelle, Lichtsäule, Sprung, 7.12.: auch seine Brandfelder) trifft auch die Stellvertreter.
func flaeche(mitte: Vector2, radius: float, schaden: float) -> void:
	for t: TechnoZiel in ego_ziele():
		if mitte.distance_to(t.position) <= radius:
			t.nimm_schaden(schaden)   # über das Ziel – die Markierung zählt wie bei Gegnern


# ------------------------------------------------------------------ Türme: Kern und Stütze (20.11.)

## Kern getroffen: leer geschossen fällt der Turm aus (lahm wie nach Myr-Drohnen), bis der Pilot kommt.
func kern_treffer(z: Vector2i, menge: float) -> void:
	if not kern.has(z) or karte.turm_lahm(z):
		return
	kern[z] = float(kern[z]) - menge
	if float(kern[z]) > 0.0:
		return
	kern[z] = 0.0
	karte.turm_schaden[z] = 1.0e9
	kern_aus[z] = 0.0
	pilot_auftraege.append({"z": z, "ab": zeit + wf("pilot_verzug_turm")})   # der Pilot repariert ihn, er kommt nicht von selbst wieder
	karte.queue_redraw()
	spiel.melde(tr("Turmkern zerschossen – der Turm schweigt, bis ein Pilot ihn repariert."), 2.5)
	print("ORDER24 Turmkern %s leer bei %.0f s" % [str(z), zeit])


## Ein ausgefallener Turm läuft wieder, sobald der Pilot (oder ein Heilturm mit Instandsetzung) ihn repariert hat –
## dann ist der Kern wieder voll.
func _tuerme_pflegen(_echt: float) -> void:
	for z: Vector2i in kern_aus.keys():
		if not karte.turm_schaden.has(z) or karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
			kern_aus.erase(z)
			kern[z] = wf("kern_leben")
			karte.queue_redraw()


## Steht ein Heilturm mit Instandsetzung in Reichweite? (Nachbau und Kern laufen dann schneller)
func _instand_nah(z: Vector2i) -> bool:
	for t: Vector2i in karte.ausbau:
		if karte.ausbau[t] == Karte.TURM and karte.turm_art.get(t, "") == "heil" and karte.turm_aktiv(t) and float(karte.turm_wert(t, "instand_sek", 0.0)) > 0.0:
			if Vector2(t - z).length() <= float(karte.turm_wert(t, "reichweite")):
				return true
	return false


# ------------------------------------------------------------------ Sprengladungen (20.11.)

## Aufheben (Gepäck höchstens spreng_max), Zünder herunterzählen.
func _ladungen_pflegen(k: Kommandant, echt: float) -> void:
	for l: Dictionary in ladungen_boden.duplicate():
		if l.has("bis") and zeit >= float(l["bis"]):
			_ladung_weg(l)   # liegt nach ladung_liegt_sek nicht mehr
			continue
		if ladungen < int(w("spreng_max")) and k.position.distance_to(l["pos"] as Vector2) <= 0.7 * Werte.ZELLE:
			ladungen += 1
			ladungen_boden.erase(l)
			if l["knoten"] != null:
				(l["knoten"] as Node3D).queue_free()
			spiel.melde(tr("Sprengladung aufgenommen (%d/%d) – [C] auf einen Erdwall.") % [ladungen, int(w("spreng_max"))], 2.5)
			Ton.spiele(spiel, "ui-klick-neu", 2.0, 0.0, "ui-klick")
	for zu: Dictionary in zuender.duplicate():
		if ceili(float(zu["rest"])) != ceili(float(zu["rest"]) - echt) and float(zu["rest"]) > echt:
			Ton.am_ort(spiel, "sprengladung_ticken", karte.mitte(zu["zelle"] as Vector2i))
		zu["rest"] = float(zu["rest"]) - echt
		if float(zu["rest"]) <= 0.0:
			zuender.erase(zu)
			if zu["knoten"] != null:
				(zu["knoten"] as Node3D).queue_free()
			sprengen(zu["zelle"] as Vector2i)


## [C]: Sprengladung auf den Erdwall vor Brakk setzen. Gibt einen Grund zurück, wenn es nicht geht ("" = gesetzt).
func ladung_setzen(z: Vector2i) -> String:
	if ladungen <= 0:
		return tr("Keine Sprengladung – gefallene Truppen lassen manchmal eine fallen.")
	if z == Karte.KEINE or karte.inhalt(z) != Karte.WALL:
		return tr("Kein Erdwall vor dir – stell dich direkt davor.")
	if _im_schild(karte.mitte(z)):
		return tr("Der Schild schützt diesen Erdwall.")
	if herausforderer != null and herausforderer.kampfplatz.ist_rand(z):
		return tr("Die Lichtwand hält diesen Wall – im Kampfplatz wird nicht gesprengt.")   # F2 (26.11., Paul)
	for zu: Dictionary in zuender:
		if zu["zelle"] == z:
			return tr("Hier tickt schon eine Ladung.")
	ladungen -= 1
	nemesis.ladung()   # Treffer gleich danach = „unterbrochen“
	zuender.append({"zelle": z, "rest": wf("spreng_zuender"), "knoten": null})
	spiel.melde(tr("Sprengladung gesetzt – %d s!") % int(w("spreng_zuender")), 2.0)
	Ton.spiele(spiel, "sprengladung_an", 0.0, 0.0, "ui-klick")
	return ""


## Welcher Erdwall bekommt die Ladung? Der unter dem Fadenkreuz (nah genug), sonst der Nachbarwall in Blickrichtung.
func wall_fuer_ladung(fuss: Vector2, ziel: Vector2, blick: Vector2) -> Vector2i:
	var zz := karte.zelle_bei(ziel)
	if karte.inhalt(zz) == Karte.WALL and karte.mitte(zz).distance_to(fuss) <= LADUNG_REICHWEITE * Werte.ZELLE:
		return zz
	var hier := karte.zelle_bei(fuss)
	var bestes := Karte.KEINE
	var wert := -INF
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := hier + Vector2i(dx, dy)
			if karte.inhalt(n) != Karte.WALL:
				continue
			var d := karte.mitte(n) - fuss
			var v := 1.0 if d.length() < 1.0 else d.normalized().dot(blick.normalized())
			if v > wert:
				wert = v
				bestes = n
	return bestes if wert > -0.2 else Karte.KEINE


## Der Wall ist weg (seine Stellung bzw. sein Turm mit ihm), Türme ohne Stütze schweigen, Truppen dicht daneben nehmen Schaden.
func sprengen(z: Vector2i) -> void:
	if karte.inhalt(z) != Karte.WALL:
		return
	gesprengt[z] = {"ausbau": int(karte.ausbau.get(z, Karte.FREI)), "stufe": int(karte.turm_stufe.get(z, 1)), "faehigkeit": str(karte.turm_faehigkeit.get(z, ""))}
	kern.erase(z)
	kern_aus.erase(z)
	karte.turm_schaden.erase(z)
	karte.fest.erase(z)
	karte.entferne(z)
	karte.zerstoert.emit(z, Karte.WALL)   # main: Stellung räumen, „Turm hat eine Stütze verloren“
	var p := karte.mitte(z)
	spiel.schadensquelle = "fabrik:-1,-1"
	for x in spiel.einheiten.duplicate():
		if is_instance_valid(x) and x != spiel.kommandant and (x as Einheit).position.distance_to(p) <= 1.3 * Werte.ZELLE and not (x as Einheit).kampfunfaehig:
			(x as Einheit).nimm_schaden(LADUNG_SCHADEN * nemesis.spreng_faktor(x as Einheit))   # Nemesis – sprengfest
			if not is_instance_valid(x) or (x as Einheit).leben <= 0.0:
				kills += 1
				gebiet_zaehlen("kills", 1.0)   # E: wo Brakk stand
				sabotage["truppen"] = int(sabotage["truppen"]) + 1
			else:
				nemesis.sprengung_ueberlebt(x as Einheit)   # Feldbeförderung „Taubes Ohr“
	spiel.schadensquelle = ""
	spiel.effekte.flaeche(p, Werte.ZELLE * 1.3, Color("ff9a3d"))
	if Werte.grafik_neu:
		spiel.effekte.fx("g_tod", p + Vector2(0, 16), 1.0)
	Ton.spiele(spiel, "sprengladung_zuenden", 9.0, 0.0, "hit-boom")   # Sprengung mit Knall …
	Ton.spiele(spiel, "tf-stone", 4.0)   # … und Geröll
	_explosion3d(z)
	if spiel.ego != null:
		spiel.ego.set("_trauma", minf(1.0, float(spiel.ego.get("_trauma")) + 0.35))
	beutewerk._praemie("waelle", int(w("praemie_wall")), tr("Erdwall gesprengt"))
	print("ORDER24 Erdwall %s gesprengt bei %.0f s" % [str(z), zeit])


# ------------------------------------------------------------------ Fabriken: Sabotage, Alarm, Pilot (20.11.)

## Steht Brakk an der Rückseite einer Fabrik draußen (die läuft)? Dann deren Feld, sonst KEINE.
func fabrik_an_rueckseite(fuss: Vector2) -> Vector2i:
	for z: Vector2i in rueckseite:
		var r: Vector2i = rueckseite[z]
		if r != Karte.KEINE and fabrik_hp.has(z) and not lahm.has(z) and fuss.distance_to(karte.mitte(r)) <= 1.0 * Werte.ZELLE:
			return z
	return Karte.KEINE


## [F] gedrückt: Sabotage beginnen. false = keine Fabrik-Rückseite hier (dann gilt [F] wie sonst: Ringterminal).
func sabotage_start() -> bool:
	var k: Kommandant = spiel.kommandant
	var z := fabrik_an_rueckseite(k.position)
	if z == Karte.KEINE:
		return false
	sabo = {"zelle": z, "t": 0.0, "leben": k.leben}
	_alarm(z)
	return true


func sabotage_abbruch(grund: String) -> void:
	if sabo.is_empty():
		return
	sabo = {}
	if grund != "":
		spiel.melde(tr("Sabotage abgebrochen – %s.") % tr(grund), 2.0)


func _fabriken_pflegen(k: Kommandant, echt: float) -> void:
	if not sabo.is_empty():
		var z: Vector2i = sabo["zelle"]
		# Treffer brechen die Sabotage nicht mehr ab – riskant, aber möglich. Solange Brakk dran ist,
		# stockt die Produktion dieser Fabrik (kein Ersatz rückt nach).
		if spiel.fabriken.has(z):
			spiel.fabriken[z]["timer"] = 0.0
		if fabrik_an_rueckseite(k.position) != z:
			sabotage_abbruch("zu weit weg")   # sprache: fest (übersetzt in sabotage_abbruch)
		else:
			sabo["t"] = float(sabo["t"]) + echt
			if float(sabo["t"]) >= wf("sabotage_halten"):
				sabo = {}
				sabotieren(z)
	for z: Vector2i in lahm.keys():
		if not karte.ausgefallen.has(z):
			lahm.erase(z)   # der Pilot hat repariert
			continue
		lahm[z] = float(lahm[z]) - echt
		if float(lahm[z]) <= 0.0 and wf("sabotage_lahm") > 0.0:   # 0 = nur der Pilot repariert
			lahm.erase(z)
			spiel.repariere(z, true)
	for id: int in alarm.keys():
		if float((alarm[id] as Dictionary)["bis"]) < zeit or not is_instance_valid(instance_from_id(id)):
			alarm.erase(id)
	_piloten()


## Fabrik sabotiert: kein Ersatz mehr, der Zünder läuft; pilot_verzug Sekunden später macht sich ein Pilot auf den Weg.
## Den Lohn gibt es erst mit der Explosion – sonst brächte jede Reparatur eine neue Prämie.
func sabotieren(z: Vector2i) -> void:
	brakk_gewohnheit("sabotage")
	karte.ausgefallen[z] = true
	karte.fortschritt.erase(z)
	lahm[z] = wf("sabotage_lahm")
	pilot_auftraege.append({"z": z, "ab": zeit + wf("pilot_verzug")})
	var mit_zuender := wf("sabotage_zuender") > 0.0
	var satz := tr("Fabrik sabotiert – lahm, bis ein Pilot sie repariert")
	if mit_zuender:
		satz = tr("Zünder läuft: Explosion in %d s") % int(w("sabotage_zuender"))
	elif wf("sabotage_lahm") > 0.0:
		satz = tr("Fabrik sabotiert (%d s lahm)") % int(w("sabotage_lahm"))
	beutewerk._praemie("sabotiert", 0 if mit_zuender else int(w("praemie_sabotage")), satz, 0 if mit_zuender else int(w("xp_sabotage")))
	if spiel.get("_einblendung") != null:
		spiel._einblendung.banner(tr("FABRIK LAHMGELEGT"), tr("%s: kein Nachschub") % lager_name(z).replace("Fabrik", tr("Fabrik")), Color("ffb03a"))
	Ton.spiele(spiel, "schild_bruch", -4.0, 0.0, "tc-arc")
	if wf("sabotage_zuender") > 0.0:
		ueberlast.zuenden(z)
	karte.queue_redraw()
	print("ORDER24 Fabrik %s sabotiert bei %.0f s" % [str(z), zeit])


## Name einer Fabrik außerhalb: „Fabrik A“, „Fabrik B“ … in der Reihenfolge der Vergabe.
func lager_name(z: Vector2i) -> String:
	if not _lager_namen.has(z):
		_lager_namen[z] = "Fabrik %s" % char(65 + _lager_namen.size() % 26)   # sprache: fest (gespeichert; übersetzt beim Zeigen)
	return _lager_namen[z]


## Die Namen zum Start von West (nahe am Myriaden-HQ) nach Ost vergeben; neue Lager bekommen den nächsten Buchstaben.
func _lager_benennen() -> void:
	var liste: Array = fabrik_hp.keys()
	liste.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	for z: Vector2i in liste:
		lager_name(z)


## Zu welchem Lager gehört die Stellung `s`? Die nächste Fabrik draußen im Umkreis von LAGER_RADIUS Feldern, sonst KEINE.
func lager_von(s: Vector2i) -> Vector2i:
	var beste := Karte.KEINE
	var d := INF
	for z: Vector2i in fabrik_hp:
		if maxi(absi(s.x - z.x), absi(s.y - z.y)) <= LAGER_RADIUS and Vector2(s - z).length() < d:
			d = Vector2(s - z).length()
			beste = z
	return beste


## karte.finde_posten: In die Stellungen eines sabotierten Lagers rückt niemand nach, bis der Pilot repariert hat.
## Wer schon oben steht, bleibt.
func stellung_gesperrt(s: Vector2i) -> bool:
	if lahm.is_empty():
		return false
	var z := lager_von(s)
	return z != Karte.KEINE and lahm.has(z)


## Angriff auf eine Fabrik: Truppen am Boden im Umkreis laufen hin (Stellungen bleiben besetzt).
func _alarm(z: Vector2i) -> void:
	if float(_alarm_zuletzt.get(z, -99.0)) > zeit - 5.0:
		return
	_alarm_zuletzt[z] = zeit
	var p := karte.mitte(z)
	var ziel: Vector2i = rueckseite.get(z, Karte.KEINE)
	if ziel == Karte.KEINE:
		ziel = _freies_feld_nahe(z, 1)
	var n := 0
	for e in _truppen():
		var u := e as Einheit
		if u.zustand != Einheit.Zustand.BODEN or u == pilot or eskorte.has(u):
			continue
		if u.position.distance_to(p) <= wf("alarm_radius") * Werte.ZELLE:
			alarm[u.get_instance_id()] = {"ziel": _freies_feld_nahe(ziel, 1), "bis": zeit + ALARM_SEK}
			n += 1
	if n > 0:
		print("ORDER24 Alarm an %s: %d Truppen" % [str(z), n])


## Druck – Truppen am Boden im Umkreis (alarm_radius × 1,5) laufen zu Brakks Ort (höchstens alle 5 s).
## Jäger, Pilot, Begleiter und die Verteidiger im Schild bleiben bei ihrer Aufgabe.
func _alarm_auf_brakk(k: Kommandant) -> void:
	if k == null or zeit < _druck_naechster or herausforderer.sperrt():
		return
	_druck_naechster = zeit + 5.0
	var ziel := karte.zelle_bei(k.position)
	for x in _truppen():
		var u := x as Einheit
		if u.zustand != Einheit.Zustand.BODEN or u == pilot or eskorte.has(u) or jaeger.has(u.get_instance_id()) or _ist_innen(u):
			continue
		if u.position.distance_to(k.position) <= wf("alarm_radius") * 1.5 * Werte.ZELLE:
			alarm[u.get_instance_id()] = {"ziel": _freies_feld_nahe(ziel, 1), "bis": zeit + 10.0}


## Pilot mit zwei Begleitern aus der Batterie (im Schild) zur nächsten sabotierten Fabrik. Fällt er, kommt der nächste erst
## nach pilot_neu Sekunden. Zerstörte Fabriken repariert er nicht.
func _piloten() -> void:
	pilot_auftraege = pilot_auftraege.filter(func(a: Dictionary) -> bool: return lahm.has(a["z"] as Vector2i) or karte.turm_lahm(a["z"] as Vector2i))
	pilot_auftraege.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:   # erst die Zünder, dann nach der Zeit
		var za := lahm_zuender.has(a["z"])
		return za if za != lahm_zuender.has(b["z"]) else float(a["ab"]) < float(b["ab"]))
	if _hatte_pilot and not is_instance_valid(pilot):
		pilot = null
		_hatte_pilot = false
		_pilot_ab = zeit + wf("pilot_neu")
		eskorte.clear()
		ueberlast.pilot_gefallen(_pilot_ziel)
		print("ORDER24 Pilot gefallen bei %.0f s – der nächste in %d s" % [zeit, int(w("pilot_neu"))])
	if pilot != null or pilot_auftraege.is_empty() or herausforderer.plan.haelt_wellen():
		return
	var a: Dictionary = pilot_auftraege[0]
	if zeit < maxf(float(a["ab"]), _pilot_ab):
		return
	var von := karte.basis
	for z: Vector2i in spiel.fabriken:
		if str(spiel.fabriken[z]["typ"]) == "pilot":
			von = z
	pilot = _neue_truppe("pilot", von, 0)
	wegweiser.pilot_los(pilot)
	_hatte_pilot = true
	_pilot_ziel = a["z"]
	eskorte.clear()
	for i in 2:
		eskorte.append(_neue_truppe(Werte.ALARM_TRUPPEN[0], von, 1))
	print("ORDER24 Pilot los bei %.0f s zu %s" % [zeit, str(a["z"])])


## Truppe ohne Fabrik-Kontingent (Pilot, Begleiter, Jagdtrupp, Verräter in der Sequenz).
func _neue_truppe(typ: String, von: Vector2i, stufe: int, faehigkeit: String = "") -> Einheit:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, karte, typ, von, stufe, faehigkeit)
	if stufe >= 4:   # Elitetrupp – 200 % Leben statt des Elite-Aufschlags der Fabrik-Stufe 4
		e.max_leben *= Werte.ROGUE_ELITE_LEBEN / float(Werte.ELITE["leben"])
		e.leben = e.max_leben
	neue_einheit(e)
	spiel.einheiten.append(e)
	return e


## main.reparaturziel: In Befehl 24 repariert nur der eigene Pilot, und nur sabotierte Fabriken.
func reparaturziel(p: Einheit) -> Dictionary:
	if p != pilot or pilot_auftraege.is_empty():
		return {}
	if zeit < float((pilot_auftraege[0] as Dictionary)["ab"]):
		return {}   # auch ein Pilot, der schon draußen ist, wartet pilot_verzug ab
	var z: Vector2i = (pilot_auftraege[0] as Dictionary)["z"]
	_pilot_ziel = z
	var neben: Vector2i = rueckseite.get(z, Karte.KEINE)
	if neben == Karte.KEINE:
		# Turm – das nächste freie Feld daneben, das der Pilot zu Fuß erreicht
		var hier := karte.zelle_bei(p.position)
		var beste := 1 << 20
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n := z + d
			if not karte.ist_begehbar(n) or not karte.ist_frei(n):
				continue
			var weg := karte.einheiten_weg(hier, n)
			if (not weg.is_empty() or hier == n) and weg.size() < beste:
				beste = weg.size()
				neben = n
	if neben == Karte.KEINE:
		return {}
	return {"z": z, "neben": neben}


# ------------------------------------------------------------------ Truppen

## Darf diese Truppe in eine Stellung? Jäger, Pilot und Begleiter nie.
func darf_in_stellung(e: Einheit) -> bool:
	if zieht_zurueck(e):
		return false
	if nemesis != null and nemesis.gewohnheiten != null and nemesis.gewohnheiten.darf_auf_wall(e):
		return true   # der Mauerkletterer steigt auf einen Erdwall – auch als Jäger, auch nah an Brakk
	var k: Kommandant = spiel.kommandant
	if laeuft and k != null and not k.gefallen and e.position.distance_to(k.position) <= BRAKK_NAH * Werte.ZELLE:
		return false   # ist Brakk nah, bleibt die Truppe unten und kämpft (wie sonst auch) statt in die Stellung zu laufen
	return not jaeger.has(e.get_instance_id()) and e != pilot and not eskorte.has(e) and not _ist_innen(e)


## Marschziel einer Truppe (KEINE = stehen bleiben): Begleiter folgen dem Piloten, Alarm geht vor, dann der Jagdtrupp,
## sonst ab der Sabotage-Phase die Streife um die eigene Fabrik (in der Flucht gehen alle nur in Stellung).
func marschziel(e: Einheit) -> Vector2i:
	if eskorte.has(e):
		return karte.zelle_bei(pilot.position) if is_instance_valid(pilot) else Karte.KEINE
	if zieht_zurueck(e):
		return herausforderer.plan.ziel(e)
	var id := e.get_instance_id()
	var nz := nemesis.marschziel(e)   # Nemesis – Schwächen und Rückzug gehen vor
	if nz != Karte.KEINE:
		return nz
	if herausforderer.sperrt() and (jaeger.has(id) or alarm.has(id)):
		return _erreichbar_nahe(e.fabrik_zelle, karte.zelle_bei(e.position))   # die Jagdtrupps ziehen sich zurück
	var tnr := int(jaeger.get(id, -1))
	if tnr >= 0 and tnr < trupps.size() and (trupps[tnr] as Dictionary).has("taktik") and taktik.an():
		return _trupp_ziel(e, trupps[tnr] as Dictionary)   # Taktik geht vor dem Alarm (der Hinterhalt bleibt liegen)
	if alarm.has(id):
		return (alarm[id] as Dictionary)["ziel"]
	var nr := int(jaeger.get(id, -1))
	if nr >= 0 and nr < trupps.size():
		return _trupp_ziel(e, trupps[nr] as Dictionary)
	if _ist_innen(e):
		return schildwache.ziel(e) if schildwache != null else Karte.KEINE   # Streife zu zweit im Schild, Ausfall bei Sicht
	if phase() == "flucht":
		return Karte.KEINE
	return _streifenziel(e)


## Streife – reihum die Felder des Streifenwegs der eigenen Fabrik (ohne eigene: der nächsten Fabrik draußen).
func _streifenziel(e: Einheit) -> Vector2i:
	var weg: Array = routen.get(e.fabrik_zelle, [])
	if weg.is_empty():
		var beste := INF
		for f: Vector2i in routen:
			var d := e.position.distance_to(karte.mitte(f))
			if d < beste and not (routen[f] as Array).is_empty():
				beste = d
				weg = routen[f]
	if weg.is_empty():
		return Karte.KEINE
	var id := e.get_instance_id()
	var i := int(_streife.get(id, randi() % weg.size()))
	if karte.zelle_bei(e.position).distance_to(weg[i % weg.size()] as Vector2i) <= 1.0:
		i += 1
	_streife[id] = i % weg.size()
	return weg[i % weg.size()]


# ------------------------------------------------------------------ Ablauf-Phasen (20.11.)

## Phase zur Zeit `t` (Sekunden) mit `zerstoert` zerstörten Fabriken: flucht → sabotage → jagd → vorstoss.
## Die Sabotage endet nach jagd_start oder sobald sabotage_ende_fabriken Fabriken zerstört sind.
## 21.12. (Paul): eigene Musik je Lage – Flucht und Sabotage leise, ab der Jagd treibend, als Überläufer der Gegenschlag.
## Die Bossmusik spielt nemesis_herausforderer.gd selbst (die hier wird dabei leise, Musik.duell). Nicht in der Bossarena.
## Wechsel: erst Funkklick und Brakks Satz (funkwerk.brakk_musik), MUSIK_NACH Sekunden später blendet die Musik über.
const MUSIK_NACH := 1.2
var _musik_art := ""
var _musik_neu := ""
var _musik_um := 0.0

func _musik_pflegen() -> void:
	if arena != null:
		return
	var art := "b24_gegenschlag" if geheim else ("b24_flucht" if phase() in ["flucht", "sabotage"] else "b24_jagd")
	if art != _musik_art and art != _musik_neu:
		_musik_neu = art
		_musik_um = zeit + MUSIK_NACH
		funkwerk.brakk_musik(art)
	if _musik_neu != "" and zeit >= _musik_um:
		_musik_art = _musik_neu
		_musik_neu = ""
		Musik.spiele(spiel.get_tree(), _musik_art)


func phase_bei(t: float, zerstoert: int) -> String:
	if t < wf("flucht_sek"):
		return "flucht"
	if bool(w("vorstoss")) and t >= wf("vorstoss_start"):
		return "vorstoss"
	if t >= wf("jagd_start") or zerstoert >= int(w("sabotage_ende_fabriken")):
		return "jagd"
	return "sabotage"


## die Uhr des Technoclan. Sie steht, solange ein Herausforderer allein kämpft – die Überlebens-Uhr (zeit)
## läuft weiter. Alles, was mit der Zeit kommt oder stärker wird, richtet sich nach dieser.
func plan_zeit() -> float:
	return zeit - plan_pause


## Der Fahrplan ruht: seine Uhr und alle schon gesetzten Termine rücken mit.
func _fahrplan_ruht(dt: float) -> void:
	plan_pause += dt
	_naechste_welle += dt
	_lager_naechst += dt
	_tore_naechst += dt
	_pilot_ab += dt   # F1 (26.11., Paul): auch der Pilot wartet
	for a: Dictionary in pilot_auftraege:
		a["ab"] = float(a["ab"]) + dt


## einheit.gd: Hält eine Truppe am Boden das Feuer auf Brakk zurück? (Herausforderung – nur er, Türme und Stellungen)
func haelt_feuer(ziel: Node2D) -> bool:
	return herausforderer != null and herausforderer.sperrt() and ziel == brakk_ziel


func phase() -> String:
	if not laeuft:
		return "flucht"
	var p := phase_bei(plan_zeit(), int(sabotage["fabriken"]))
	if jagd and (p == "flucht" or p == "sabotage"):
		return "jagd"
	return p


## unter der Uhr nur noch die Phase – wann es weitergeht, zeigt der Balken (balken_anteil).
## kommt ein Elitetrupp, steht kurz „Elitetrupp“ dabei.
func phase_text() -> String:
	if herausforderer != null and herausforderer.plan.zeigt():
		return herausforderer.plan.zeile()
	if herausforderer != null and herausforderer.laeuft():
		return tr("Herausforderung")
	var hq := " · " + tr("HQ %d %%") % floori(100.0 * vorstoss_anteil) if einnahme_sichtbar() else ""   # Einnahme-Ring
	if zeit < _elite_zeile_bis:
		return _phase_name() + hq + " · " + tr("Elitetrupp")
	if taktik != null and zeit < taktik.zeile_bis:
		return _phase_name() + hq + " · " + taktik.zeile   # Taktik der Jagdwelle
	return _phase_name() + hq


## Einnahme des Myriaden-HQ läuft (Ring über dem HQ und „HQ 45 %“ in der Phasenzeile) – bis voll oder 0.
func einnahme_sichtbar() -> bool:
	return vorstoss_anteil > 0.0 and vorstoss_anteil < 1.0 and not hq_eingenommen and not ueberlaeufer.myr_hq_besetzt


func _phase_name() -> String:
	match phase():
		"flucht":
			return tr("Flucht · zum Myriaden-HQ im Westen")
		"sabotage":
			return tr("Sabotage")
	if geheim:
		return tr("Überläufer")
	# der Vorstoß aufs Myriaden-HQ bleibt geheim – angezeigt wird nur die Jagd
	return tr("Jagd · Myriaden-HQ gefallen") if hq_eingenommen else tr("Jagd")


## Balken unter der Uhr – läuft bis zum nächsten Ereignis: in Flucht und Sabotage bis zum Jagdbeginn,
## in der Jagd bis zur nächsten Welle aus dem Schild, im Überläufer-Verlauf bis zur nächsten Myriaden-Welle.
func balken_anteil() -> float:
	if geheim:
		return clampf(ueberlaeufer._myr_uhr / maxf(1.0, wf("myr_takt")), 0.0, 1.0)
	if herausforderer != null and herausforderer.plan.zeigt():
		return herausforderer.plan.anteil()
	if not jagd:
		return clampf(plan_zeit() / maxf(1.0, wf("jagd_start")), 0.0, 1.0)
	var takt := maxf(1.0, _wellenraster())
	return clampf(1.0 - (_naechste_welle - zeit) / takt, 0.0, 1.0)


static func _uhr(sek: float) -> String:
	var s := maxi(0, ceili(sek))
	return "%d:%02d" % [s / 60, s % 60]


## Jede Sekunde: Phasenwechsel, Trupps lenken, Wellen aus dem Schild, Vorstoß wählen.
func _ablauf(k: Kommandant) -> void:
	if not _flucht_gemeldet:
		_flucht_gemeldet = true
		spiel.melde(tr("Flucht: Lauf zum Myriaden-HQ im Westen – dort warten Ringterminal, Med-Kit und eine Sprengladung."), 8.0)
	var p := phase()
	if p != _phase_vorher:
		_phase_vorher = p
		if p == "sabotage":
			spiel._einblendung.banner(tr("BEFEHL 24"), tr("Die Verteidigung steht – sabotiere Fabriken"), Color("ffb84d"))
			spiel.melde(tr("Sabotage: [F] an der Rückseite einer Fabrik halten (roter Streifen am Boden), dann den Piloten aufhalten, bis sie explodiert."), 7.0)
		elif p == "jagd" and not jagd:
			_jagd_eroeffnen(k)
		elif p == "vorstoss" and not jagd:
			_jagd_eroeffnen(k)   # der Vorstoß selbst wird nicht angesagt
	if herausforderer.sperrt():
		return   # Herausforderung – keine Wellen, keine Trupps zu Brakk, kein Vorstoß
	_hq_aggro(k)
	if schildwache != null:
		schildwache.weiter(k)   # Schildbesatzung – Paare, Ausfall
	if not jagd and not in_deckung:
		_alarm_auf_brakk(k)   # schon vor der Jagd Druck – wer ihn sieht, ruft die Truppen in der Nähe
	if not jagd:
		return
	_bekannt_pflegen(k)
	if not herausforderer.plan.rueckzug:
		_trupps_lenken(k)
	if zeit >= _naechste_welle and not herausforderer.plan.haelt_wellen():
		_jagdwelle(OS.has_feature("web"))
		_naechste_welle = _wellentermin(_naechste_welle + _wellenraster())
	_eskalation()


## 0..1 – wie nah Brakk am Schild des Technoclan-HQ ist (1 = direkt am Schild, 0 = weiter als hq_aggro_radius).
func hq_naehe() -> float:
	var k: Kommandant = spiel.kommandant
	if k == null or schild_mitten.is_empty():
		return 0.0
	var d := k.position.distance_to(schild_mitten[0]) / Werte.ZELLE - SCHILD_RADIUS
	return clampf(1.0 - d / maxf(1.0, wf("hq_aggro_radius")), 0.0, 1.0)


## Kommt Brakk dem Technoclan-HQ nahe, weiß die ganze Basis, wo er ist: alle Trupps in der Nähe jagen ihn,
## ab halber Nähe rücken auch die Verteidiger aus dem Schild aus.
func _hq_aggro(k: Kommandant) -> void:
	var n := hq_naehe()
	if n <= 0.0:
		return
	bekannt = karte.zelle_bei(k.position)
	bekannt_zeit = zeit
	for t: Dictionary in trupps:
		if str(t["modus"]) != "vorstoss":
			t["modus"] = "jagd"
			t["zuletzt"] = bekannt
			t["gesehen"] = zeit
	if n >= 0.5:
		for x in _truppen():
			var u := x as Einheit
			if _ist_innen(u) and u.zustand == Einheit.Zustand.BODEN:
				alarm[u.get_instance_id()] = {"ziel": _freies_feld_nahe(bekannt, 1), "bis": zeit + 6.0}


## Brakk gesehen: von einer Stellung (nicht in Deckung) oder von einem Jäger in Sichtweite – dann ist sein Ort bekannt.
func _bekannt_pflegen(k: Kommandant) -> void:
	if not in_deckung or zeit < markiert_bis:   # Markierung – Ort bekannt, auch hinter Wällen
		bekannt = karte.zelle_bei(k.position)
		bekannt_zeit = zeit


## Nachschub gestört: die nächste Jagdwelle kommt `sek` später – vor der Jagd zählt es für die erste.
func verzoegere_welle(sek: float) -> void:
	if jagd:
		_naechste_welle += sek
	else:
		_welle_verzug += sek


## Stufe 2: Zwei Drittel der Truppen bilden Jagdtrupps zu trupp_min–trupp_max, der Rest bleibt in den Nestern.
func _jagd_eroeffnen(k: Kommandant) -> void:
	jagd = true
	_naechste_welle = _wellentermin(zeit + wf("welle_takt") + _welle_verzug)
	spiel._einblendung.banner(tr("BEFEHL 24 · STUFE 2"), tr("„Findet ihn.“"), Color("ff5a6e"))
	spiel.melde(tr("Sonde 7: „Befehl 24, Stufe 2. Findet ihn.“"), 6.0)
	Ton.spiele(spiel, "wellenstart", 0.0, 0.0, "alert")
	if bekannt == Karte.KEINE:
		bekannt = karte.zelle_bei(k.position)   # Sonde 7 weiß, wo er zuletzt war
		bekannt_zeit = zeit
	var alle := _truppen().filter(func(x: Variant) -> bool: return x != pilot and not eskorte.has(x) and not jaeger.has((x as Node).get_instance_id()) and not _ist_innen(x as Einheit))
	var bp := karte.mitte(bekannt)
	alle.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.distance_squared_to(bp) < b.position.distance_squared_to(bp))
	var soll := mini(roundi(float(alle.size()) * wf("jagd_anteil") / 100.0), jagdplatz())
	var gewaehlt: Array = alle.slice(0, soll)
	# zu Trupps zusammenfassen: nach Lage sortiert (wer nah beieinander steht, jagt zusammen)
	var mitte := karte.mitte(karte.basis)
	gewaehlt.sort_custom(func(a: Node2D, b: Node2D) -> bool: return (a.position - mitte).angle() < (b.position - mitte).angle())
	var groesse := clampi(roundi((wf("trupp_min") + wf("trupp_max")) / 2.0), 1, 12)
	var i := 0
	while i < gewaehlt.size():
		var n := groesse
		if gewaehlt.size() - (i + n) < int(w("trupp_min")) and gewaehlt.size() - i <= int(w("trupp_max")):
			n = gewaehlt.size() - i   # Rest passt noch in diesen Trupp
		_neuer_trupp(gewaehlt.slice(i, i + n), "jagd")
		i += n
	print("ORDER24 Jagd bei %.0f s: %d Jäger in %d Trupps, %d bleiben in den Nestern" % [zeit, gewaehlt.size(), trupps.size(), alle.size() - gewaehlt.size()])
	zangenwerk._wege_loggen()


## In Trupps zu trupp_min..trupp_max teilen (der Rest geht im letzten Trupp mit, wenn er sonst zu klein wäre).
func _aufteilen(liste: Array) -> Array:
	var aus: Array = []
	var groesse := clampi(roundi((wf("trupp_min") + wf("trupp_max")) / 2.0), 1, 12)
	var i := 0
	while i < liste.size():
		var n := groesse
		if liste.size() - (i + n) < int(w("trupp_min")) and liste.size() - i <= int(w("trupp_max")):
			n = liste.size() - i
		aus.append(liste.slice(i, i + n))
		i += n
	return aus


func _neuer_trupp(mitglieder: Array, modus: String) -> Dictionary:
	var t := {"mitglieder": mitglieder, "modus": modus, "zuletzt": bekannt, "gesehen": zeit, "suche_bis": 0.0}
	trupps.append(t)
	for e: Variant in mitglieder:
		jaeger[(e as Node).get_instance_id()] = trupps.size() - 1
		zangenwerk._losschicken(e as Einheit)
	return t


## So viele Jäger dürfen noch dazukommen, bis jaeger_max lebende unterwegs sind.
func jagdplatz() -> int:
	var da := 0
	for t: Dictionary in trupps:
		for x: Variant in t["mitglieder"]:
			if is_instance_valid(x) and (x as Einheit).leben > 0.0:
				da += 1
	return maxi(0, int(w("jaeger_max")) - da)


## Fahrplanzeit, zu der der nächste Elitetrupp fällig ist (INF = keiner).
func elite_termin() -> float:
	return wf("elite_ab") + wf("elite_takt") * float(_elite_nr) if wf("elite_takt") > 0.0 else INF


## Abstand der Wellen im Raster: elite_takt geteilt durch die gerade Zahl, die welle_takt_jetzt am nächsten kommt. So
## liegt jeder Elitetermin genau auf einer Welle, und in jede Minute fallen gleich viele Wellen.
func _wellenraster() -> float:
	if wf("elite_takt") <= 0.0 or welle_takt_jetzt() >= wf("elite_takt"):
		return welle_takt_jetzt()
	var raster := wf("elite_takt") / (2.0 * maxf(1.0, roundf(wf("elite_takt") / welle_takt_jetzt() * 0.5)))
	return maxf(raster, wf("welle_raster_min"))   # 21.12. Paul: kein 20-s-Raster mehr; anteil (Raster / Takt) macht die Welle dafür größer


## Nächster Wellentermin: der Rasterpunkt, der `soll` am nächsten liegt.
func _wellentermin(soll: float) -> float:
	if wf("elite_takt") <= 0.0:
		return soll
	var elite := elite_termin() + plan_pause
	var termin := elite + ceilf((soll - elite) / _wellenraster() - 0.5) * _wellenraster()
	return termin if termin > zeit + 1.0 else termin + _wellenraster()


## Neue Jagdwelle aus den Fabriken im Schild: welle_groesse (minus zerstörte Fabriken draußen, dauerhaft). Ist ein
## Elitetrupp fällig, zieht er mit ihr los. Über jaeger_max wartet der Rest im Schild, höchstens eine Wellengröße.
## `verteilt` (Browser): die Truppen entstehen über mehrere Bilder, der Trupp bildet sich danach – 16 auf einmal
## halten das Bild im Browser über 30 ms an.
func _jagdwelle(verteilt: bool = false) -> void:
	var quellen: Array[Vector2i] = []
	for z: Vector2i in spiel.fabriken:
		if not fabrik_hp.has(z) and str(spiel.fabriken[z]["typ"]) != "pilot":
			quellen.append(z)
	if quellen.is_empty():
		return
	var platz := jagdplatz()
	var anteil := _wellenraster() / welle_takt_jetzt()   # kürzerer Abstand, kleinere Welle: gleich viele Truppen je Minute
	var wachsen := welle_wachsen(plan_zeit())   # Eskalation
	var groesse := maxi(mini(1, int(w("welle_groesse"))), roundi(anteil * (int(w("welle_groesse")) + wachsen - floori(float(sabotage["fabriken"]) * wf("welle_minus_je_fabrik")))))
	if platz < mini(3, int(w("jaeger_max"))):
		_wartend = groesse   # kein Platz: die ganze Welle (und ein fälliger Elitetrupp) wartet auf den nächsten Termin
		print("ORDER24 Welle wartet im Schild bei %.0f s (%d Jäger unterwegs)" % [zeit, int(w("jaeger_max")) - platz])
		return
	wellen += 1
	var elite := plan_zeit() >= elite_termin() - 0.5 or (int(w("elite_jede")) > 0 and wellen % int(w("elite_jede")) == 0)
	var eliten: Array = []
	if elite:
		while elite_termin() <= plan_zeit() + 0.5:
			_elite_nr += 1
		eliten = nemesis.elitetrupp(quellen)   # der Elitetrupp sind Personen (Benannte zuerst)
		_elite_ton()
		_elite_zeile_bis = zeit + Werte.NEMESIS_ELITE_ZEILE_SEK
	var will := groesse + _wartend
	var personen: Array = eliten.filter(func(e: Variant) -> bool: return not nemesis.person_von(e as Einheit).is_empty())
	var n := clampi(platz - eliten.size(), 0, will)
	_wartend = mini(will - n, groesse)
	var stufe := 3 if plan_zeit() >= wf("faehigkeit_ab") else (2 if plan_zeit() >= wf("stufe2_ab") else 1)
	var neu: Array = []
	for i in n:
		var z: Vector2i = quellen[i % quellen.size()]
		var typ := str(spiel.fabriken[z]["typ"])
		var faehig := ""
		if stufe == 3:
			var liste: Array = faehigkeiten_stufe3(typ)
			if not liste.is_empty():
				faehig = str(liste.pick_random())
		neu.append(_neue_truppe(typ, z, stufe, faehig))
		if verteilt and i % 2 == 1:
			await get_tree().process_frame
	if verteilt:
		await get_tree().process_frame
		neu = neu.filter(func(e: Variant) -> bool: return is_instance_valid(e))
		eliten = eliten.filter(func(e: Variant) -> bool: return is_instance_valid(e))
		personen = personen.filter(func(e: Variant) -> bool: return is_instance_valid(e))
		if not laeuft or neu.size() + eliten.size() == 0:
			return
	n = neu.size() + eliten.size()
	neu = hqgang.abzweigen(neu, n)
	neu.append_array(eliten.filter(func(e: Variant) -> bool: return not personen.has(e)))   # Doppelgänger, Verstärkung
	var anzahl := 0
	if taktik != null and taktik.an() and spiel.kommandant != null:
		anzahl = taktik.welle(neu, wellen, "", personen)   # Funkortung und Angriffstaktik
		funkwerk.welle(taktik.letzte, wellen)
	else:
		neu.append_array(personen)
		for teil: Array in _aufteilen(neu):   # mehrere kleine Trupps statt eines großen Pulks
			_neuer_trupp(teil, "jagd")
			anzahl += 1
	var text := tr("Jagdtrupps verlassen den Schild (%d in %d Trupps).") % [n, anzahl] if anzahl > 1 else tr("Ein Jagdtrupp verlässt den Schild (%d).") % n
	spiel.melde(tr("Elitetrupp mit Jagdtruppen verlässt den Schild (%d).") % n if elite else text, 3.0)
	if spiel.has_method("befehl24_protokoll"):
		spiel.befehl24_protokoll("welle", {"welle": wellen, "n": n, "elite": elite, "trupps": anzahl, "stufe": stufe, "wartend": _wartend, "taktik": taktik.letzte if taktik != null and taktik.an() else ""})
	print("ORDER24 Welle %d bei %.0f s: %d%s · Stufe %d · Takt %.0f s%s" % [wellen, zeit, n, " mit %d Eliten" % eliten.size() if elite else "", stufe, welle_takt_jetzt(), " · %d warten" % _wartend if _wartend > 0 else ""])


## Der Elitetrupp meldet sich beim Erscheinen mit genau einem eigenen Ton. Er soll nicht in der
## Stimmengrenze (Ton.STIMMEN) des Gefechts untergehen – dafür macht er sich einen Platz frei.
func _elite_ton() -> void:
	while Ton._stimmen.size() >= Ton.STIMMEN:
		Ton._stimmen.pop_front()
	Ton.spiele(spiel, ELITE_TON, ELITE_TON_DB)


## Ein Trupp: sieht er Brakk, jagt er; verliert er ihn sicht_verlust Sekunden, sucht er such_sek um den letzten Punkt,
## dann geht er wieder Streife. Auf Streife hört er auf Meldungen der Stellungen in der Nähe.
func _trupps_lenken(k: Kommandant) -> void:
	var bz := karte.zelle_bei(k.position)
	for t: Dictionary in trupps:
		t["mitglieder"] = (t["mitglieder"] as Array).filter(func(x: Variant) -> bool: return is_instance_valid(x))
		if (t["mitglieder"] as Array).is_empty() and t.has("taktik"):
			taktik.ende(t)   # Bilanz des Trupps ins Protokoll
		if (t["mitglieder"] as Array).is_empty() or str(t["modus"]) == "vorstoss":
			continue
		var sieht := false
		var erster: Einheit = null   # Nemesis – wer ihn für den Trupp aufdeckt
		var schwerpunkt := Vector2.ZERO
		for e: Variant in t["mitglieder"]:
			var p: Vector2 = (e as Node2D).position
			schwerpunkt += p
			if p.distance_to(k.position) <= SICHT_JAEGER * Werte.ZELLE and karte.sicht_frei(p, k.position):
				sieht = true
				if erster == null:
					erster = e as Einheit
		schwerpunkt /= float((t["mitglieder"] as Array).size())
		t["mitte"] = schwerpunkt
		if zeit < markiert_bis and str(t["modus"]) != "jagd":
			sieht = true   # markiert – alle Trupps kennen Brakks Ort
		if sieht:
			if str(t["modus"]) != "jagd":
				nemesis.sichtung(erster, trupps.find(t))
			bekannt = bz
			bekannt_zeit = zeit
			t["zuletzt"] = bz
			t["gesehen"] = zeit
			t["modus"] = "jagd"
		elif str(t["modus"]) != "jagd" and zeit - bekannt_zeit < 1.5 and schwerpunkt.distance_to(karte.mitte(bekannt)) <= 10.0 * Werte.ZELLE:
			if not in_deckung and is_instance_valid(sichter):
				nemesis.sichtung(sichter, trupps.find(t))
			t["zuletzt"] = bekannt   # eine Stellung hat ihn gemeldet
			t["gesehen"] = zeit
			t["modus"] = "jagd"
		if t.has("taktik") and taktik.an():
			taktik.lenken(t, sieht, k)   # Funkortung, Auslöser, Übergänge
			t["ziel_ok"] = _erreichbar_nahe(t["zuletzt"] as Vector2i, karte.zelle_bei(((t["mitglieder"] as Array)[0] as Node2D).position))
			continue
		# Ziel, das die Truppen zu Fuß erreichen (Brakk oben auf einem Wall oder in einer Tasche: das nächste Feld daneben)
		t["ziel_ok"] = _erreichbar_nahe(t["zuletzt"] as Vector2i, karte.zelle_bei(((t["mitglieder"] as Array)[0] as Node2D).position))
		match str(t["modus"]):
			"jagd":
				if zeit - float(t["gesehen"]) > wf("sicht_verlust"):
					t["modus"] = "suche"
					t["suche_bis"] = zeit + wf("such_sek")
			"suche":
				if zeit > float(t["suche_bis"]):
					t["modus"] = "streife"
		if str(t["modus"]) != "jagd":
			t.erase("anflug")
			t.erase("zu")
		elif sieht and erster != null and erster.position.distance_to(k.position) <= ZANGE_NAH * Werte.ZELLE:
			t["zu"] = true   # so nah dran – nicht mehr auf die anderen warten
	zangenwerk._zange_pflegen(k)


## Ziel eines Jägers je nach Modus des Trupps: auffächern auf den letzten bekannten Ort (einer direkt, zwei über die Flanken),
## suchen um diesen Ort, Streife oder Vorstoß zum Myriaden-HQ.
func _trupp_ziel(e: Einheit, t: Dictionary) -> Vector2i:
	match str(t["modus"]):
		"vorstoss":
			return hqgang.ziel(e)
		"streife":
			return _streifenziel(e)
		"suche":
			var nz := nemesis.lernen.suchziel(e, t) if nemesis != null and nemesis.lernen != null else Karte.KEINE
			if nz != Karte.KEINE:
				return nz   # Eliten suchen an Brakks häufigsten Orten
			var id := e.get_instance_id()
			var s: Dictionary = _suchziel.get(id, {})
			if s.is_empty() or zeit >= float(s["bis"]) or karte.zelle_bei(e.position) == (s["z"] as Vector2i):
				s = {"z": _freies_feld_nahe(t["zuletzt"] as Vector2i, 4), "bis": zeit + 5.0}
				_suchziel[id] = s
			return s["z"]
	if t.has("taktik") and taktik.an():
		var sz := speerspitze.ziel(e, t)   # Schildträger voran, die Welle dahinter
		if sz != Karte.KEINE:
			return sz
		var ez := zangenwerk.etappe(e, t)   # erst durch den eigenen Ausgang und auf die eigene Seite
		if ez != Karte.KEINE:
			return ez
		var tz := taktik.ziel(e, t)   # Feuerschutz, Hinterhalt
		if tz != Karte.KEINE:
			return tz
	return zangenwerk._jagd_ziel(e, t)


# ------------------------------------------------------------------ Zange (23.11.)
# wohnt in scripts/befehl24_zange.gd (`zangenwerk`).
# Hier bleiben, weil Kits, Touch, Lexikon oder Tests sie direkt nutzen:

## Feld, von dem aus eine Truppe ihren Weg sucht – steht sie noch in der Fabrik (nicht begehbar), deren Ausgang.
func startfeld(p: Vector2) -> Vector2i:
	var z := karte.zelle_bei(p)
	if karte.ist_begehbar(z):
		return z
	for c: Vector2i in karte.ausgang(z):
		return c
	return z


## `ziel` selbst, wenn es von `von` zu Fuß erreichbar ist – sonst das nächste erreichbare Feld bis 4 Felder daneben.
func _erreichbar_nahe(ziel: Vector2i, von: Vector2i) -> Vector2i:
	if von == ziel or not karte.einheiten_weg(von, ziel).is_empty():
		return ziel
	for r in range(1, 5):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var z := ziel + Vector2i(dx, dy)
				if karte.in_karte(z) and karte.ist_begehbar(z) and karte.ist_frei(z) and not karte.einheiten_weg(von, z).is_empty():
					return z
	return ziel


## Nächstes freie, begehbare Feld bei einem Punkt (sonst `sonst`).
func _freies_feld_bei(p: Vector2, sonst: Vector2i) -> Vector2i:
	var mitte := karte.zelle_bei(p)
	var bestes := sonst
	var beste := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var z := mitte + Vector2i(dx, dy)
			if not karte.in_karte(z) or z.x < Werte.ZONE_SPALTEN or not karte.ist_begehbar(z) or not karte.ist_frei(z):
				continue
			var d := karte.mitte(z).distance_to(p)
			if d < beste:
				beste = d
				bestes = z
	return bestes


func _truppen() -> Array:
	var aus: Array = []
	for e in spiel.einheiten:
		if is_instance_valid(e) and e != spiel.kommandant and not (e as Einheit).ist_pilot and not (e as Einheit).in_batterie() and not bool((e as Einheit).daten.get("pilot", false)):
			aus.append(e)
	return aus


func _freies_feld_nahe(um: Vector2i, r: int) -> Vector2i:
	for versuch in 12:
		var z := um + Vector2i(randi_range(-r, r), randi_range(-r, r))
		if karte.in_karte(z) and z.x >= Werte.ZONE_SPALTEN and karte.ist_begehbar(z) and karte.ist_frei(z):
			return z
	return um


# ------------------------------------------------------------------ Eskalation (20.11., Paul)

## Wie stark der Druck gerade ist (1 = Jagdbeginn) – für die Anzeige.
func druck() -> float:
	return 1.0 + maxf(0.0, plan_zeit() - wf("jagd_start")) / maxf(60.0, wf("eskalation_sek"))


## Abstand der Jagdwellen: von welle_takt zum Jagdbeginn auf welle_takt_min nach eskalation_sek.
func welle_takt_jetzt() -> float:
	var t := clampf(maxf(0.0, plan_zeit() - wf("jagd_start")) / maxf(1.0, wf("eskalation_sek")), 0.0, 1.0)
	var takt := lerpf(wf("welle_takt"), wf("welle_takt_min"), t)
	return takt * (1.5 if geheim else 1.0)


## Neue Lager außer Brakks Sicht und Tore in den Wällen Richtung Myriaden-HQ.
func _eskalation() -> void:
	if plan_zeit() >= wf("lager_neu_ab") and zeit >= _lager_naechst and fabrik_hp.size() < int(w("lager_max")) and front.frei():
		_lager_naechst = zeit + wf("lager_neu_takt")
		_neues_lager()
	if plan_zeit() >= wf("tore_ab") and zeit >= _tore_naechst and tore_gesetzt < int(w("tore_max")):
		_tore_naechst = zeit + wf("tore_takt")
		_tor_setzen()


## Ein neues Lager (Fabrik, Stellungen, Turm) auf einem freien Feld, das Brakk gerade nicht sieht, nicht zu nah an ihm.
## Es fällt Teil für Teil vom Himmel (`front`).
func _neues_lager() -> void:
	var k: Kommandant = spiel.kommandant
	var kandidaten: Array[Vector2i] = []
	for y in range(1, Werte.ZEILEN - 1):
		for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 1):
			var z := Vector2i(x, y)
			if not karte.ist_bebaubar(z) or _im_schild(karte.mitte(z)) or karte.ist_basis(z) or _terminal_feld(z) or (zuflucht != null and zuflucht.bereich(z)):
				continue
			if karte.mitte(z).distance_to(k.position) < 7.0 * Werte.ZELLE or karte.sicht_frei(k.position, karte.mitte(z)):
				continue
			var frei := true
			for f: Vector2i in spiel.fabriken:
				if Vector2(f - z).length() < 4.0:
					frei = false
			for e in spiel.einheiten:
				if is_instance_valid(e) and karte.zelle_bei((e as Node2D).position) == z:
					frei = false
			if frei:
				kandidaten.append(z)
	if kandidaten.is_empty():
		return
	var z: Vector2i = kandidaten.pick_random()
	var belegt: Array[Vector2i] = [z]
	var teile: Array = [["fabrik", [z]]]
	for d: Vector2i in [Vector2i(-2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, -2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(2, 2)]:
		var n := z + d
		if teile.size() > int(w("stellungen_je_fabrik")):
			break
		if karte.ist_bebaubar(n) and not _im_schild(karte.mitte(n)) and not karte.ist_basis(n) and not _terminal_feld(n) and karte.zelle_bei(k.position) != n:
			belegt.append(n)
			teile.append(["stellung", [n]])
	print("ORDER24 Neues Lager %s bei %.0f s (%d Stellungen)" % [str(z), zeit, teile.size() - 1])
	var turm := _lager_turm(z, belegt)
	if not turm.is_empty():
		teile.append(["turm", turm])
	front.lager_abwerfen(teile)


## Ein Tor in den Wall, der auf dem Weg vom Schild zum Myriaden-HQ am meisten Umweg kostet (die Truppen gehen hindurch).
func _tor_setzen() -> void:
	tor_versuche += 1
	var start := _freies_feld_bei(karte.mitte(karte.basis) + Vector2(-(SCHILD_RADIUS + 1.0) * Werte.ZELLE, 0), karte.basis)
	var ziel := _freies_feld_bei(karte.mitte(Werte.ANGRIFFS_ZELLE + Vector2i(Werte.ZONE_SPALTEN + 1, 0)), Werte.ANGRIFFS_ZELLE)
	var bestes := Karte.KEINE
	var gewinn := 0
	var vorher := karte.einheiten_weg(start, ziel).size()
	if vorher == 0:
		vorher = 999
	for z: Vector2i in karte.feld.keys():
		if karte.feld[z] != Karte.WALL or karte.ausbau.has(z) or karte.stuetze_von.has(z) or _im_schild(karte.mitte(z)) or (zuflucht != null and zuflucht.im_ring(z)):   # G: kein Tor in den Ring einer Zuflucht
			continue
		var quer := (karte.inhalt(z + Vector2i(0, 1)) == Karte.WALL and karte.inhalt(z - Vector2i(0, 1)) == Karte.WALL) or (karte.inhalt(z + Vector2i(1, 0)) == Karte.WALL and karte.inhalt(z - Vector2i(1, 0)) == Karte.WALL)
		if not quer:
			continue
		karte._astar_einheiten.set_point_solid(z, false)   # zur Probe: wäre hier ein Tor
		var nach := karte.einheiten_weg(start, ziel).size()
		karte._astar_einheiten.set_point_solid(z, true)
		if nach > 0 and vorher - nach > gewinn:
			gewinn = vorher - nach
			bestes = z
	if bestes == Karte.KEINE:
		print("ORDER24 Kein Tor nötig bei %.0f s (Weg %d Felder)" % [zeit, vorher])
		return
	karte.baue_aus(bestes, Karte.TOR)
	karte.aktualisiere_pfad()
	tore_gesetzt += 1
	print("ORDER24 Tor %s bei %.0f s (Weg %d Felder kürzer)" % [str(bestes), zeit, gewinn])


func _vorstoss(echt: float) -> void:
	if ueberlaeufer.myr_hq_besetzt:
		return
	var hq: Vector2 = karte.mitte(Werte.ANGRIFFS_ZELLE)
	var da := 0
	for t: Dictionary in trupps:
		if str(t["modus"]) != "vorstoss":
			continue
		for e: Variant in t["mitglieder"]:
			if is_instance_valid(e) and (e as Node2D).position.distance_to(hq) <= BefehlHqGang.KREIS * Werte.ZELLE:
				da += 1
	if da > 0:
		if not _brakk_ahnt:
			_brakk_ahnt = true   # Brakk merkt, dass am Myriaden-HQ etwas vorgeht
			ueberlaeufer.funken([["BRAKK", "Moment … was treiben die da am Myriaden-HQ?", ""], ["BRAKK", "Nehmen die es ein, ist meine letzte Zuflucht weg. Das lasse ich nicht zu.", ""]])   # sprache: fest (Funk; Verrat24 übersetzt beim Zeigen)
			print("ORDER24 Brakk ahnt den Vorstoß bei %.0f s" % zeit)
		var gefallen := hqgang.einnahme(echt, da)
		if vorstoss_anteil >= 0.5 and not _sonde_hq_gemeldet:
			_sonde_hq_gemeldet = true
			spiel.melde(tr("Sonde 7: „Sie nehmen dein HQ. Beweg dich.“"), 4.0)
			Ton.spiele(spiel, "alert")
		if gefallen:
			if geheim:
				ueberlaeufer.myr_hq_besetzt = true   # im Überläufer-Verlauf: kein zweiter Schild, Brakk kann es zurückholen
				spiel.melde(tr("Der Technoclan hat das Myriaden-HQ besetzt – die Fabriken stehen still. Stell dich hin und hol es zurück!"), 6.0)
			else:
				_zweites_hq()
	else:
		hqgang.einnahme(echt, 0)


## Das Myriaden-HQ fällt: zweiter Schild (Ringterminal darin unerreichbar), Med-Kits dort weg, zwei Fabriken.
func _zweites_hq() -> void:
	hq_eingenommen = true
	vorstoss_anteil = 1.0
	var mitte: Vector2 = karte.mitte(Werte.START_ZELLE) + Vector2(Werte.ZELLE * 1.0, 0)
	schild_mitten.append(mitte)
	if is_instance_valid(spiel.hq):
		spiel.hq.modulate = TECHNO_FARBE   # Platzhalter: das Myriaden-HQ in Technoclan-Farbe
	var gebaut := 0
	for d: Vector2i in [Vector2i(1, -2), Vector2i(1, 2), Vector2i(2, -1), Vector2i(2, 1), Vector2i(0, -2), Vector2i(0, 2)]:
		if gebaut >= 2:
			break
		var z := Werte.START_ZELLE + d
		if karte.in_karte(z) and karte.ist_frei(z) and not karte.ist_basis(z) and not _terminal_feld(z):
			karte.setze(z, Karte.FABRIK)
			var typ: String = Werte.ALARM_TRUPPEN[gebaut % Werte.ALARM_TRUPPEN.size()]
			spiel.fabriken[z] = {"timer": 0.0, "einheiten": [], "typ": typ, "stufe": 1}
			karte.fabrik_typ[z] = typ
			karte.fabrik_stufe[z] = 1
			karte.fest[z] = true
			gebaut += 1
	karte.aktualisiere_pfad()
	for m: Dictionary in medkits.duplicate():
		if _im_schild(karte.mitte(m["zelle"] as Vector2i)) or bool(m.get("hq", false)):
			if m["knoten"] != null:
				(m["knoten"] as Node3D).queue_free()
			medkits.erase(m)
	hqgang.aufloesen()
	_medkit_uhr = 0.0
	spiel._einblendung.banner(tr("MYRIADEN-HQ GEFALLEN"), tr("Zweiter Schild – Ringterminal und Med-Kits verloren"), TECHNO_FARBE)
	spiel.melde(tr("Das Myriaden-HQ ist gefallen: zweiter Schild, das Ringterminal ist unerreichbar. Med-Kits gibt es nur noch verstreut."), 8.0)
	print("ORDER24 Vorstoß: Myriaden-HQ eingenommen bei %.0f s · zweites HQ mit %d Fabriken" % [zeit, gebaut])


# ------------------------------------------------------------------ Zuflucht: Ringterminal, Med-Kits (20.11.)

func _terminal_feld(z: Vector2i) -> bool:
	return terminal != Karte.KEINE and z.x >= terminal.x and z.x <= terminal.x + 1 and z.y >= terminal.y and z.y <= terminal.y + 1


## Am Myriaden-HQ: Ringterminal (2×2) möglichst nah am HQ, ein Med-Kit und eine Sprengladung daneben.
func _zuflucht_legen() -> void:
	var hq := karte.mitte(Werte.ANGRIFFS_ZELLE) + Vector2(Werte.ZELLE * 1.0, 0)
	# das Lichtterminal steckt im Myriaden-HQ selbst (wie früher am Technoclan-HQ) – keine eigene Plattform
	terminal = Karte.KEINE
	var frei: Array[Vector2i] = []
	for y in range(1, Werte.ZEILEN - 1):
		for x in range(Werte.ZONE_SPALTEN, int(Werte.SPALTEN / 2.0)):
			var z := Vector2i(x, y)
			if karte.ist_begehbar(z) and karte.ist_frei(z) and not _terminal_feld(z):
				frei.append(z)
	frei.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return karte.mitte(a).distance_to(hq) < karte.mitte(b).distance_to(hq))
	if frei.size() > 0:
		medkits.append({"zelle": frei[0], "da": true, "knoten": null, "hq": true})
	if frei.size() > 1:
		ladungen_boden.append({"pos": karte.mitte(frei[1]), "knoten": null, "bleibt": true})   # wartet auf Brakk, verfällt nicht
	# der Heilturm steht in der Myriaden-Zone (innerhalb ihres Schilds), nah am HQ – nicht am Rand
	var zone_beste := INF
	for y in range(1, Werte.ZEILEN - 1):
		for x in Werte.ZONE_SPALTEN:
			var z := Vector2i(x, y)
			var d := karte.mitte(z).distance_to(hq_mitte())
			if d < 1.5 * Werte.ZELLE or not karte.in_karte(z) or karte.feld.has(z):
				continue
			if d < zone_beste:
				zone_beste = d
				heilturm = z
	if heilturm == Karte.KEINE and frei.size() > 2:
		heilturm = frei[2]
	print("ORDER24 Zuflucht am Myriaden-HQ: Lichtterminal im HQ · Med-Kit %s · Heilturm %s" % [str(frei[0] if frei.size() > 0 else Karte.KEINE), str(heilturm)])


## Versteckte Felder für zufällige Med-Kits: in Winkeln zwischen Erdwällen, außerhalb der Schilde.
func _medkit_feld() -> Vector2i:
	var kandidaten: Array[Vector2i] = []
	for y in range(1, Werte.ZEILEN - 1):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 1):
			var z := Vector2i(x, y)
			if karte.ist_begehbar(z) and karte.ist_frei(z) and karte.wall_nachbarn(z) >= 2 and not _im_schild(karte.mitte(z)):
				kandidaten.append(z)
	for m: Dictionary in medkits:
		kandidaten.erase(m["zelle"] as Vector2i)
	return kandidaten.pick_random() if not kandidaten.is_empty() else Karte.KEINE


## Vor dem Fall liegt das Med-Kit am HQ alle medkit_takt Sekunden wieder; danach erscheint so oft eins verstreut (höchstens 2).
func _medkits_pflegen(k: Kommandant, echt: float) -> void:
	_medkit_uhr += echt
	if _medkit_uhr >= wf("medkit_takt"):
		_medkit_uhr = 0.0
		if not hq_eingenommen:
			for m: Dictionary in medkits:
				if not m.has("zuflucht"):   # dort läuft die eigene Uhr
					m["da"] = true
		else:
			var liegen := 0
			for m: Dictionary in medkits:
				if bool(m["da"]):
					liegen += 1
			var z := _medkit_feld()
			if liegen < 2 and z != Karte.KEINE:
				medkits.append({"zelle": z, "da": true, "knoten": null})
				spiel.melde(tr("Irgendwo hinter den Wällen liegt ein Med-Kit."), 2.5)
	for m: Dictionary in medkits:
		if bool(m["da"]) and k.leben < k.max_leben and k.position.distance_to(karte.mitte(m["zelle"] as Vector2i)) <= 0.7 * Werte.ZELLE:
			m["da"] = false
			nemesis.medkit()   # Treffer gleich danach = „am Med-Kit erwischt“
			k.leben = minf(k.max_leben, k.leben + k.max_leben * wf("medkit_heilung") / 100.0)
			spiel.melde(tr("Med-Kit: +%d %% Leben") % int(w("medkit_heilung")), 2.0)
			Ton.spiele(spiel, "medkit", 0.0, 0.0, "ui-klick")
	if not _terminal_erklaert and k.position.distance_to(hq_mitte()) <= 3.5 * Werte.ZELLE:
		_terminal_erklaert = true   # Ankunft an der Zuflucht
		ueberlaeufer.funken([
			["BRAKK", "Das Lichtterminal im Myriaden-HQ läuft noch – gerade so. Mit Gold hole ich mir hier Ringe: [F] am HQ.", ""],   # sprache: fest (Funk; Verrat24 übersetzt beim Zeigen)
			["BRAKK", "Und der Heilturm daneben hat auch noch nicht den Geist aufgegeben. Hier kann ich kurz durchatmen.", ""],   # sprache: fest (Funk; Verrat24 übersetzt beim Zeigen)
		])
	# Heilturm – heilt Brakk im Umkreis, solange kein Technoclan in der Nähe ist
	heilt = false
	heilt_ruhig = false
	if heilturm != Karte.KEINE and not hq_eingenommen and not ueberlaeufer.myr_hq_besetzt and k.leben < k.max_leben:
		if k.position.distance_to(karte.mitte(heilturm)) <= wf("heilturm_radius") * Werte.ZELLE and not ueberlaeufer._technoclan_nah(k.position, 3.0):
			heilt = true
			heilt_ruhig = not herausforderer.laeuft() and not herausforderer.sperrt() and not ueberlaeufer._technoclan_nah(k.position, wf("heil_ruhe_felder"))
			k.leben = minf(k.max_leben, k.leben + k.max_leben * wf("heilturm_ruhe_prozent" if heilt_ruhig else "heilturm_prozent") / 100.0 * echt)
			_heilwelle -= echt
			if heilt_ruhig and _heilwelle <= 0.0:   # weit und breit niemand: ruhige, kräftige Wellen
				_heilwelle = 1.6
				spiel.effekte.welle(karte.mitte(heilturm), 2.5 * Werte.ZELLE, Color("6dff9a"), "heil", 1.4)


## Ringterminal: steht Brakk darauf, öffnet [F] das Lichtterminal (Ringe kaufen und aufwerten) – auch im Kampf.
## Nach dem Fall des Myriaden-HQ liegt es im zweiten Schild.
func am_terminal(fuss: Vector2) -> bool:
	if hq_eingenommen or ueberlaeufer.myr_hq_besetzt:
		return false
	return fuss.distance_to(hq_mitte()) <= 2.5 * Werte.ZELLE   # am Myriaden-HQ selbst


## Mitte des Myriaden-HQ (Lichtterminal, Ankunft).
func hq_mitte() -> Vector2:
	if is_instance_valid(spiel.hq):
		return (spiel.hq as Node2D).position
	return karte.mitte(Werte.ANGRIFFS_ZELLE)


# ------------------------------------------------------------------ Überläufer – geheimer Verlauf (20.11., Paul)
# wohnt in scripts/befehl24_ueberlaeufer.gd (`ueberlaeufer`).
# Hier bleiben, weil Kits, Touch, Lexikon oder Tests sie direkt nutzen:

const MYR_TYPEN: Array[String] = ["hund", "sphaere", "schild", "sprenger", "rauch", "sani", "fahne"]


## Welche Myriaden-Einheit eine Fabrik im Feld des Rings baut. Wie viele je Zyklus, folgt aus dem Preis der
## Einheit (Phantom.PREISE): myr_wert 60 → 6 Hunde, aber nur alle drei Zyklen ein Belagerungsturm.
const MYR_RING := {
	"feuerteam": "hund",         # Taktring: viele, schnell
	"minigun": "sphaere",        # Wirbelring: Battlesphären
	"bollwerk": "schild",        # Wallring: Schildträger
	"durchschuss": "sprenger",   # Durchschlagring: bricht Erdwälle
	"brandfeld": "rauch",        # Brandring: Rauchwerfer
	"plasmagel": "sani",         # Gelring: Sanitäter
	"markierung": "fahne",       # Zielring: Fahnenträger führt den Trupp
	"abpraller": "schwarm",      # Sprungring: Schwarmgeist
	"laser": "belagerung",       # Glutstrahlring: Belagerungsturm
}


const MYR_FARBE := Color("ff7ad9")


const LICHT_MENUE := Color("6ee6ff")


var myr_fabriken := {}            # Zonenfeld -> {"typ": String, "knoten": Node3D}


var hq_schild_aus := false


var tc_hq_leben := 0.0


var geheim_sieg := false


const CP_HALTEN_SEK := 3.0        # so lange [F] am Checkpoint halten
const CP_WEITE := 1.5             # Felder: so nah muss Brakk stehen (auch schräg daneben)   # 20.12. Paul (Z)
const CP_UMKREIS := 2.0           # Felder: so nah bremsen Technoclan und helfen Myriaden


const CP_FARBE := Color("ff9a3d") # Orange wie die Myriaden-Flagge am Checkpoint


## Checkpoint, den Brakk im Überläufer-Verlauf gerade mit [F] einnehmen kann (-1 = keiner nah genug).
func cp_vor_brakk(k: Kommandant) -> int:
	if not geheim or k == null or k.gefallen:
		return -1
	var hier := karte.zelle_bei(k.position)
	for i in karte.checkpoints.size():
		if not karte.cp_feind[i] and hier.distance_to(karte.checkpoints[i]) <= CP_WEITE:
			return i
	return -1


## main.fernziel / naechste_bodeneinheit: im Überläufer-Verlauf ist Brakk kein Ziel der Myriaden.
func kein_gegner_ziel(e: Einheit) -> bool:
	return geheim and e == spiel.kommandant


## Kurz für Anzeigen: „6 Hunde je Zyklus“ bzw. „1 Belagerungsturm alle 3 Zyklen“.
func myr_takt_text(typ: String, wert: float) -> String:
	var preis := float(maxi(1, Phantom.preis(typ)))
	var name := str(Werte.GEGNER[typ]["name"])
	var je := wert / preis
	if je >= 0.95:
		return tr("%s × %s je Zyklus") % [Sprache.komma(str(snappedf(je, 0.1)).trim_suffix(".0")), tr(name)]
	return tr("1 %s alle %s Zyklen") % [tr(name), Sprache.komma(str(snappedf(1.0 / je, 0.1)).trim_suffix(".0"))]


## [1] im Überläufer-Verlauf: Myriaden-Fabrik auf dem Feld unter dem Fadenkreuz bauen (nur in der Zone am HQ).
func ego_zahl(ego: EgoModus, taste: int) -> bool:
	if not geheim or vorbei:
		return false
	if taste != KEY_1:
		return false
	var grund := myr_bauen("", karte.zelle_bei(ego.ziel_welt()), ego._fuss2d())
	if grund != "":
		spiel.melde(grund, 2.5)
	return true


## Baut eine Myriaden-Fabrik; gibt den Grund zurück, wenn es nicht geht ("" = gebaut).
func myr_bauen(typ: String, z: Vector2i, fuss: Vector2) -> String:
	if ueberlaeufer.myr_hq_besetzt:
		return tr("Das Myriaden-HQ ist besetzt – erst zurückerobern.")
	if not karte.in_karte(z) or z.x >= Werte.ZONE_SPALTEN:
		return tr("Myriaden-Fabriken nur in der Zone am Myriaden-HQ (ganz links).")
	if myr_fabriken.has(z) or geschuetze.belegt(z) or z == Werte.START_ZELLE or z == Werte.ANGRIFFS_ZELLE or _terminal_feld(z) or not karte.ist_frei(z):
		return tr("Hier ist kein Platz.")
	if karte.mitte(z).distance_to(fuss) > 7.0 * Werte.ZELLE:
		return tr("Zu weit weg – geh näher heran.")
	var preis := ueberlaeufer.myr_preis(typ)
	if spiel.budget < preis:
		return tr("Zu wenig Gold: %d nötig.") % preis
	spiel.budget -= preis
	typ = ueberlaeufer.myr_typ(z)
	myr_fabriken[z] = {"typ": typ, "knoten": null, "guthaben": 0.0, "gezeigt": ""}
	Ton.spiele(spiel, "ui-klick-neu", 0.0, 0.0, "ui-klick")
	spiel.melde(tr("Myriaden-Fabrik gebaut (−%d): %s.%s") % [preis, myr_takt_text(typ, ueberlaeufer.myr_wert_von(z)), "" if ueberlaeufer.myr_ring(z) != "" else tr(" Mit [C] ein Ringfeld darüber werfen, dann baut sie die Einheit des Rings.")], 4.0)
	print("ORDER24 Myriaden-Fabrik %s bei %s" % [typ, str(z)])
	geschuetze.fabrik_gebaut()
	return ""


## Myriaden an der Technoclan-Basis (main.gegner_am_ziel): ohne Schild treffen sie das HQ, mit Schild verpuffen sie.
func gegner_am_ziel(g: Gegner) -> bool:
	if not geheim:
		return false
	g.trupp.erase(g)
	spiel.gegner.erase(g)
	g.queue_free()
	if hq_schild_aus:
		ueberlaeufer._tc_hq_treffer(float(maxi(20, Phantom.preis(g.typ))) * 3.0)
	return true


# ------------------------------------------------------------------ Ego-Sicht: Tasten und Anzeige (20.11.)

## Aus ego_modus._aktion: [C] ist in Befehl 24 nur die Sprengladung (Brakk baut nicht), [F] an der Rückseite einer Fabrik
## sabotiert (gehalten; 20.11., Paul: vorher [E] – das war zugleich die Lichttreppe). true = erledigt.
## Fluchtphase – vom Ende der Verrat-Sequenz bis zur Ankunft am Myriaden-HQ (Funkspruch dort) sind
## Q, E und R gesperrt; nur Laufen, Springen und Tumble. Verfolgung und Beschuss bleiben dabei unverändert.
const FLUCHT_GESPERRT: Array[String] = ["Q", "E", "R"]


func flucht_sperre() -> bool:
	return laeuft and not vorbei and not _terminal_erklaert


func ego_taste(ego: EgoModus, taste: String, gedrueckt: bool) -> bool:
	if not laeuft or vorbei:
		return false
	if taste in FLUCHT_GESPERRT and flucht_sperre():
		if gedrueckt:
			spiel.melde(tr("Weg hier! Erst zum Myriaden-HQ im Westen."), 1.5)
		return true
	if geschuetze.taste(ego, taste, gedrueckt):
		return true   # am Myriaden-Geschütz: ein- und aussteigen
	if taste == "E" and nemesis != null and nemesis.ausschalten_taste(gedrueckt):
		return true   # [E] halten am kampfunfähigen Benannten – endgültig ausschalten
	match taste:
		"C":
			if geheim:
				return ladung_halten.taste(ego, gedrueckt)   # Überläufer: tippen = Ringfeld, halten = Sprengladung
			if gedrueckt:
				var v: Vector3 = ego._vorne()
				var grund := ladung_setzen(wall_fuer_ladung(ego._fuss2d(), ego.ziel_welt(), Vector2(v.x, v.z)))
				if grund != "":
					spiel.melde(grund, 2.0)
			return true
		"F":
			if geheim and ueberlaeufer.cp_taste(gedrueckt):
				return true   # Checkpoint für die Myriaden einnehmen
			if gedrueckt:
				return sabotage_start()
			if not sabo.is_empty():
				sabotage_abbruch("[F] losgelassen")   # sprache: fest (übersetzt in sabotage_abbruch)
				return true
	return false


## Überläufer – kleines Lichtmenü, das nach dem Schwarm-Funk zeigt, was jetzt neu geht (25 s).
func _male_lichtmenue(bild: Control, g: Vector2, Stil: GDScript) -> void:
	var zeilen: Array = [
		["[1]", tr("Myriaden-Fabrik bauen (%d) – nur in der Zone am Myriaden-HQ") % ueberlaeufer.myr_preis()],
		["[C]", tr("Ringfeld werfen – der Ring bestimmt, welche Myriaden die Fabrik schickt")],
		["[C]", tr("halten vor Erdwall: Sprengladung")],
		["W", tr("alle %d s zieht eine Welle über die Checkpoints zur Technoclan-Basis") % int(w("myr_takt"))],
		["CP", tr("[F] am Checkpoint halten, dann beide %d s halten – der Schild des Technoclan-HQ fällt") % int(w("geheim_cp_sek"))],   # sprache: fest („CP“ wie im Englischen)
	]
	var breite := minf(g.x - 32.0, 620.0)
	var r := Rect2((g.x - breite) / 2.0, g.y * 0.22, breite, 34.0 + zeilen.size() * 24.0)
	var a := clampf((_lichtmenue_bis - zeit) / 2.0, 0.0, 1.0)
	bild.draw_rect(r, Color(0.04, 0.08, 0.12, 0.88 * a))
	bild.draw_rect(r, Color(LICHT_MENUE, a), false, 2.0)
	Stil.schreibe(bild, r.position + Vector2(14, 20), tr("LICHTMENÜ · NEU FÜR DEN ÜBERLÄUFER"), 16, Color(LICHT_MENUE, a))
	for i in zeilen.size():
		var y := r.position.y + 44.0 + i * 24.0
		Stil.schreibe(bild, Vector2(r.position.x + 14, y), str(zeilen[i][0]), 16, Color(Stil.GOLD, a))
		Stil.schreibe(bild, Vector2(r.position.x + 58, y), str(zeilen[i][1]), 15, Color(Stil.TEXT, a))


## Anzeige unter der Uhr: Sprengladungen, „In Deckung“, Sabotage-Fortschritt und Hinweise.
## Wird ein Benannter geborgen und steht Brakk noch nicht bei ihm, steht der Ausschalten-Hinweis groß
## neben der Figur – mit der Zeit, die noch bleibt. (Steht er bei ihm, gilt der Hinweis mit Ring in der Bildmitte.)
func _male_bergungen(bild: Control, g: Vector2, ego: EgoModus, Stil: GDScript) -> void:
	if nemesis == null or spiel.hd == null or spiel.hd.kamera == null or spiel.kommandant == null:
		return
	for h: Dictionary in nemesis.bergung_hinweise():
		var e := h["einheit"] as Einheit
		if e.position.distance_to(spiel.kommandant.position) > Werte.NEMESIS_HINWEIS_WEIT * Werte.ZELLE or not ego.im_blick(e):
			continue
		var s: Vector2 = spiel.hd.kamera.unproject_position(ego._zu3d(e.position, 0.9 + float(e.get_meta("hebt_ab", 0.0))))
		var farbe: Color = (h["farbe"] as Color).lightened(0.2)
		var oben := tr("[E] halten – endgültig ausschalten")
		var unten := tr("%s · Bergung in %s s – heran!") % [str(h["name"]), Sprache.komma("%.1f" % float(h["rest"]))]
		var breit := maxf(Stil.breite(oben, 20), Stil.breite(unten, 14)) + 24.0
		var links := s.x + 46.0
		if links + breit > g.x * 0.8:
			links = s.x - 46.0 - breit   # rechts läge es auf der Ring-Anzeige: links neben die Figur
		var r := Rect2(clampf(links, 12.0, maxf(12.0, g.x - breit - 12.0)), clampf(s.y - 28.0, 12.0, g.y - 68.0), breit, 56.0)
		bild.draw_line(s, Vector2(r.position.x if r.position.x > s.x else r.end.x, r.get_center().y), Color(farbe, 0.8), 2.0)
		bild.draw_rect(r, Color(0.03, 0.03, 0.07, 0.88))
		bild.draw_rect(r, farbe, false, 2.0)
		Stil.schreibe(bild, r.position + Vector2(12.0, 19.0), oben, 20, farbe)
		Stil.schreibe(bild, r.position + Vector2(12.0, 42.0), unten, 14, Color(0.86, 0.93, 1.0))


func hud(bild: Control, g: Vector2, ego: EgoModus) -> void:
	var Stil := preload("res://scripts/ui/ui_stil.gd")
	if geheim:
		# Überläufer – Bauliste der Myriaden-Fabriken links
		var by := roundf(g.y * 0.3)
		Stil.schreibe(bild, Vector2(24, by), tr("MYRIADEN · Zone links"), 14, MYR_FARBE)
		Stil.schreibe(bild, Vector2(24, by + 18.0), tr("[1] Fabrik  %d   (%d stehen)") % [ueberlaeufer.myr_preis(), myr_fabriken.size()], 14, Stil.TEXT if spiel.budget >= ueberlaeufer.myr_preis() else Stil.TEXT_BLASS)
		Stil.schreibe(bild, Vector2(24, by + 35.0), tr("[C] Ringfeld: der Ring bestimmt die Einheit"), 14, Stil.TEXT_BLASS)
		var zeile := 0
		var kf: BrakkFortschritt = spiel.kommandant.fortschritt if spiel.kommandant != null else null
		if kf != null:
			for ring: String in kf.ringe:
				var typ := str(MYR_RING.get(ring, "hund"))
				var wert := wf("myr_wert") * (1.0 + wf("myr_ring_stufe") / 100.0 * float(maxi(0, kf.ring_stufe(ring) - 1)))
				Stil.schreibe(bild, Vector2(24, by + 54.0 + zeile * 17.0), "%s → %s" % [tr(str(BrakkFortschritt.RINGE[ring]["name"])), myr_takt_text(typ, wert)],
					13, Einheit.ABZEICHEN.get(ring, Stil.TEXT) if kf.felder.has(ring) else Stil.TEXT_BLASS)
				zeile += 1
		Stil.schreibe(bild, Vector2(24, by + 54.0 + zeile * 17.0), tr("ohne Feld → %s") % myr_takt_text("hund", wf("myr_wert") * wf("myr_ohne_ring") / 100.0), 13, Stil.TEXT_BLASS)
	if geheim and zeit < _lichtmenue_bis:
		_male_lichtmenue(bild, g, Stil)
	var y := 116.0 + 52.0
	var m := Vector2(g.x / 2.0, y)
	if am_terminal(ego._fuss2d()):
		y += 22.0
	# Sprengladungen: Kästchen links unten über der Lebensanzeige
	var lx := 24.0
	var ly := g.y - 128.0
	var kaestchen := not ego.anzeige.holo.aktiv()   # im Holo-HUD als [C]-Feld (brakk_holo.gd)
	if kaestchen:   # im Überläufer-Verlauf liegt [C] auf dem Ringfeld, die Ladung auf langem Drücken
		Stil.schreibe(bild, Vector2(lx, ly - 10.0), tr("[C] Ringfeld · halten: Ladung") if geheim else tr("SPRENGLADUNGEN [C]"), 13, Stil.TEXT_BLASS)
	for i in (int(w("spreng_max")) if kaestchen else 0):
		var r := Rect2(lx + i * 26.0, ly, 20.0, 14.0)
		bild.draw_rect(r, Color(0.04, 0.05, 0.08, 0.75))
		if i < ladungen:
			bild.draw_rect(r.grow(-2.0), Color("ff9a3d"))
			bild.draw_rect(Rect2(r.position + Vector2(8, -4), Vector2(4, 4)), Color("ffe14d"))
		bild.draw_rect(r, Stil.GOLD if i < ladungen else Stil.RAHMEN, false, 1.5)
	# In Deckung: Schild-Symbol
	if in_deckung:
		var s := Vector2(lx + 10.0, ly - 40.0)
		var pts := PackedVector2Array([s + Vector2(-9, -10), s + Vector2(9, -10), s + Vector2(9, 0), s + Vector2(0, 11), s + Vector2(-9, 0)])
		bild.draw_colored_polygon(pts, Color("6ee6ff", 0.35))
		pts.append(pts[0])
		bild.draw_polyline(pts, Color("6ee6ff"), 2.0)
		Stil.schreibe(bild, s + Vector2(16, 0), tr("In Deckung"), 16, Color("6ee6ff"))
	# markiert (alle Trupps kennen deinen Ort) bzw. im Feuerkegel (langsamer)
	if zeit < markiert_bis:
		var blink := 0.6 + 0.4 * sin(zeit * 10.0)
		Stil.schreibe_mittig(bild, Vector2(m.x, y), tr("MARKIERT – alle Trupps wissen, wo du bist (%d s)") % ceili(markiert_bis - zeit), 16, Color(Color("ffa21c"), blink))
		y += 20.0
	if nemesis != null and nemesis.faehigkeiten != null and nemesis.faehigkeiten.tempo_faktor() < 1.0:
		Stil.schreibe_mittig(bild, Vector2(m.x, y), tr("Unterdrückungsfeuer – raus aus dem Kegel!"), 16, Color("ff9a3d"))
		y += 20.0
	ladung_halten.male(bild, g, Stil)   # Überläufer: [C] vor einem Erdwall gehalten
	# [E] halten am Kampfunfähigen – Hinweis bzw. Fortschritt
	var aus: Dictionary = nemesis.ausschalten_hinweis() if nemesis != null else {}
	if not aus.is_empty():
		# groß unter dem Fadenkreuz, Fortschrittsring darum, in der Farbe der Benannten
		var farbe: Color = (aus["farbe"] as Color).lightened(0.2)
		var mitte := g / 2.0
		var anteil := clampf(float(aus["anteil"]), 0.0, 1.0)
		bild.draw_arc(mitte, 44.0, 0.0, TAU, 48, Color(0.02, 0.02, 0.05, 0.65), 9.0, true)
		bild.draw_arc(mitte, 44.0, 0.0, TAU, 48, Color(farbe, 0.35), 3.0, true)
		if anteil > 0.0:
			bild.draw_arc(mitte, 44.0, -PI / 2.0, -PI / 2.0 + TAU * anteil, 48, farbe, 7.0, true)
		var tafel_breit := Stil.breite(str(aus["text"]), 24) + 32.0
		var tafel := Rect2(mitte.x - tafel_breit / 2.0, mitte.y + 64.0, tafel_breit, 68.0)
		bild.draw_rect(tafel, Color(0.03, 0.03, 0.07, 0.9))   # dunkler Grund: der Umriss des Benannten liegt oft genau dahinter
		bild.draw_rect(tafel, farbe, false, 2.0)
		for zeile: Array in [[str(aus["text"]), 84.0, 24], [str(aus["name"]), 114.0, 18]]:
			var ort := mitte + Vector2(0, float(zeile[1]))
			Stil.schreibe_mittig(bild, ort + Vector2(2, 2), str(zeile[0]), int(zeile[2]), Color(0, 0, 0, 0.85))
			Stil.schreibe_mittig(bild, ort, str(zeile[0]), int(zeile[2]), farbe)
	# Hologramm-Tafeln – Elite-Auftritt, Feldbeförderung, Vertreibung, Wiedersehen (das Spiel läuft weiter)
	y += tafeln.male(bild, m.x, y)
	wegweiser.male(g, ego)
	y = hqgang.male(bild, g, ego, m.x, y)
	_male_bergungen(bild, g, ego, Stil)
	if herausforderer != null and herausforderer.ansage_jetzt() != "":
		# H3 (1.12., Paul): der Boss-Angriff tippt ein, verschwindet mit dem Treffer. Boss-Präsenz 1e (7.12., Paul): als kurze
		# Zeile im Banner oben (gleiche Stelle in der Reihenfolge), nicht mehr unter dem Fadenkreuz quer über der Figur
		var ansage := herausforderer.ansage_jetzt()
		var ort := Vector2(m.x, y + 6.0)
		Stil.schreibe_mittig(bild, ort + Vector2(2, 2), ansage, 24, Color(0, 0, 0, 0.85))
		Stil.schreibe_mittig(bild, ort, ansage, 24, Color("ff8a6a"))
		y += 30.0
	if herausforderer != null and herausforderer.anvisiert != Vector2.INF and ego != null:
		# C2: er zielt auf Brakk – Warnung mit Pfeil, der in seine Richtung zeigt (oben = vor Brakk)
		var zu := herausforderer.anvisiert - ego._fuss2d()
		var w := Vector2(-sin(ego.gier), -cos(ego.gier)).angle_to(zu)
		var puls := Color(Color("ff3b3b"), 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) / 60.0))
		Stil.schreibe_mittig(bild, Vector2(m.x, y + 4.0), herausforderer.anvisiert_text if herausforderer.anvisiert_text != "" else tr("ANVISIERT"), 26, puls)
		var p := Vector2(m.x, y + 40.0)
		var spitze := Vector2(0, -16).rotated(w)
		bild.draw_colored_polygon(PackedVector2Array([p + spitze, p + spitze.rotated(2.5) * 0.7, p + spitze.rotated(-2.5) * 0.7]), puls)
		y += 62.0
		if herausforderer.anvisiert_balken >= 0.0:
			# H-6 (27.11., Paul): Balken (Zielen füllt sich, Strahl läuft ab) und roter Bildrand
			var balken := Rect2(m.x - 90.0, y - 6.0, 180.0, 8.0)
			bild.draw_rect(balken, Color(0.05, 0.02, 0.03, 0.8))
			bild.draw_rect(Rect2(balken.position, Vector2(balken.size.x * herausforderer.anvisiert_balken, balken.size.y)), puls)
			bild.draw_rect(balken, Color("ff3b3b"), false, 1.5)
			y += 14.0
			var gross: Vector2 = bild.size
			var rand := Color(Color("ff2a2a"), 0.18 + 0.22 * herausforderer.anvisiert_balken)
			for r: Rect2 in [Rect2(0, 0, gross.x, 14), Rect2(0, gross.y - 14, gross.x, 14), Rect2(0, 0, 14, gross.y), Rect2(gross.x - 14, 0, 14, gross.y)]:
				bild.draw_rect(r, rand)
	if herausforderer != null and herausforderer.saeule_ueber_brakk():
		Stil.schreibe_mittig(bild, Vector2(m.x, y + 4.0), tr("Lichtsäule über dir – raus aus dem Kreis!"), 22, Color(Color("d6b3ff"), 0.7 + 0.3 * sin(float(Time.get_ticks_msec()) / 70.0)))
		y += 28.0
	if zuflucht != null and zuflucht.hud_zeile() != "":
		Stil.schreibe_mittig(bild, Vector2(m.x, y), zuflucht.hud_zeile(), 18, BrakkZuflucht.KREUZ)   # E4
		y += 22.0
	if herausforderer != null and herausforderer.typ != null and herausforderer.zustand == "duell" and herausforderer.hud_zeile() != "":
		Stil.schreibe_mittig(bild, Vector2(m.x, y), herausforderer.hud_zeile(), 18, NemesisHerausforderer.DRUCK_UMRISS if herausforderer.druck else Color("9dff8a"))   # C2: z. B. im Gel; G2-3: DRUCK, Boden brennt
		y += 22.0
	if herausforderer != null and herausforderer.gel_rest > 0.0:
		Stil.schreibe_mittig(bild, Vector2(m.x, y), tr("Gebremst – Vergeltung mit dem Gelring"), 16, Color("c9a2ff"))
		y += 20.0
	if herausforderer != null and herausforderer.marke_rest > 0.0:
		Stil.schreibe_mittig(bild, Vector2(m.x, y), tr("Markiert – sein nächster Treffer sitzt härter"), 16, Color("c9a2ff"))
		y += 20.0
	# Zünder
	for zu: Dictionary in zuender:
		Stil.schreibe_mittig(bild, Vector2(m.x, y), tr("Sprengladung: %d s") % ceili(float(zu["rest"])), 16, Color("ff9a3d"))
		y += 20.0
	for zeile: Array in ueberlast.hud_zeilen():
		Stil.schreibe_mittig(bild, Vector2(m.x, y), str(zeile[0]), 16, zeile[1])
		y += 20.0
	# Sabotage
	var k: Kommandant = spiel.kommandant
	if not sabo.is_empty():
		var anteil := clampf(float(sabo["t"]) / maxf(0.1, wf("sabotage_halten")), 0.0, 1.0)
		var r := Rect2(m.x - 120.0, y - 8.0, 240.0, 16.0)
		bild.draw_rect(r, Color(0.04, 0.05, 0.08, 0.8))
		bild.draw_rect(Rect2(r.position, Vector2(r.size.x * anteil, r.size.y)), Color("ff5a6e", 0.8))
		bild.draw_rect(r, Color("ff5a6e"), false, 1.5)
		Stil.schreibe_mittig(bild, r.get_center() + Vector2(0, -1), tr("Sabotage – [F] halten"), 14, Color.WHITE)
		y += 24.0
	elif cp_vor_brakk(k) >= 0:   # Überläufer – Checkpoint mit [F] einnehmen
		y = ueberlaeufer.cp_hud(bild, cp_vor_brakk(k), m.x, y)
	elif k != null and fabrik_an_rueckseite(k.position) != Karte.KEINE:
		Stil.schreibe_mittig(bild, Vector2(m.x, y), tr("[F] halten: Fabrik sabotieren"), 16, Stil.GOLD)
		y += 20.0
	elif ladungen > 0 and k != null:
		var v: Vector3 = ego._vorne()
		if wall_fuer_ladung(ego._fuss2d(), ego.ziel_welt(), Vector2(v.x, v.z)) != Karte.KEINE:
			Stil.schreibe_mittig(bild, Vector2(m.x, y), tr("[C] Sprengladung setzen"), 16, Stil.GOLD)


# ------------------------------------------------------------------ Darstellung (HD, Platzhalter)

func _3d_pflegen() -> void:
	var hd: HdAnsicht = spiel.hd
	if hd == null:
		return
	if _knoten3d.is_empty():
		if terminal != Karte.KEINE:
			# Ringterminal – 2×2-Sockel in Magenta, darüber ein stehender goldener Ring, der sich dreht
			# und heller leuchtet, je näher der Anführer kommt
			var mitte := Vector3(float(terminal.x) + 1.0, 0.0, float(terminal.y) + 1.0)
			var konsole := Befehl24Objekte.terminal(hd, mitte)   # H6 (1.12.): Konsole mit Ringleuchte als Bild; fehlt es, die Kästen
			if konsole != null:
				_knoten3d.append(konsole)
			else:
				_knoten3d.append(_kasten3d(hd, Vector3(1.9, 0.3, 1.9), Color("ff3df2"), mitte + Vector3(0, 0.15, 0)))
				_knoten3d.append(_kasten3d(hd, Vector3(1.5, 0.12, 1.5), Color("2a1640"), mitte + Vector3(0, 0.36, 0)))
				for ecke: Vector2 in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]:
					_knoten3d.append(_kasten3d(hd, Vector3(0.18, 0.7, 0.18), Color("ff3df2"), mitte + Vector3(ecke.x, 0.35, ecke.y)))
				_terminal_ring = MeshInstance3D.new()
				var t := TorusMesh.new()
				t.inner_radius = 0.42
				t.outer_radius = 0.6
				_terminal_ring.mesh = t
				_terminal_mat = _leucht(Color("ffe14d"), 0.95)
				_terminal_ring.material_override = _terminal_mat
				_terminal_ring.position = mitte + Vector3(0, 1.25, 0)
				_terminal_ring.rotation = Vector3(PI / 2.0, 0, 0)   # steht aufrecht
				hd.add_child(_terminal_ring)
				_knoten3d.append(_terminal_ring)
				var stein := MeshInstance3D.new()
				var kugel := SphereMesh.new()
				kugel.radius = 0.16
				kugel.height = 0.32
				stein.mesh = kugel
				stein.material_override = _leucht(Color("7fe0ff"), 0.95)
				stein.position = mitte + Vector3(0, 1.25, 0)
				hd.add_child(stein)
				_knoten3d.append(stein)
	for m: Dictionary in medkits:
		if m["knoten"] == null:   # auch später verstreute Med-Kits; Med-Kit – weißes Paket mit rotem Kreuz, Schatten, pulsiert
			var z: Vector2i = m["zelle"]
			var kn := Node3D.new()
			hd.add_child(kn)
			kn.position = Vector3(float(z.x) + 0.5, 0.0, float(z.y) + 0.5)
			var schatten := MeshInstance3D.new()
			var scheibe := CylinderMesh.new()
			scheibe.top_radius = 0.34
			scheibe.bottom_radius = 0.34
			scheibe.height = 0.01
			schatten.mesh = scheibe
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(0, 0, 0, 0.35)
			schatten.material_override = sm
			schatten.position = Vector3(0, 0.01, 0)
			kn.add_child(schatten)
			var paket := Node3D.new()
			paket.name = "Paket"   # sprache: fest (Knotenname)
			kn.add_child(paket)
			if not Befehl24Objekte.medkit(paket):   # H6 (1.12.): Bild mit grünem Kreuz; fehlt es, die Kästen
				_kasten3d(paket, Vector3(0.42, 0.28, 0.42), Color("f2f2f2"), Vector3(0, 0.14, 0))
				_kasten3d(paket, Vector3(0.32, 0.03, 0.09), Color("ff3030"), Vector3(0, 0.295, 0))
				_kasten3d(paket, Vector3(0.09, 0.03, 0.32), Color("ff3030"), Vector3(0, 0.295, 0))
				_kasten3d(paket, Vector3(0.24, 0.07, 0.02), Color("ff3030"), Vector3(0, 0.14, 0.215))
				_kasten3d(paket, Vector3(0.07, 0.2, 0.02), Color("ff3030"), Vector3(0, 0.14, 0.215))
			m["knoten"] = kn
			_knoten3d.append(kn)
	var t_ms := Time.get_ticks_msec()
	for m: Dictionary in medkits:
		if m["knoten"] != null:
			var kn: Node3D = m["knoten"]
			kn.visible = bool(m["da"])
			var paket := kn.get_node_or_null("Paket") as Node3D
			if paket != null:
				var puls := 1.0 + 0.12 * sin(float(t_ms) / 180.0)
				paket.scale = Vector3(puls, puls, puls)
				paket.position.y = 0.06 + 0.04 * sin(float(t_ms) / 180.0)
	if _terminal_ring != null:
		_terminal_ring.rotation.y = float(t_ms) / 900.0
		var nah := 1.0
		if spiel.ego != null:
			var mitte2 := karte.mitte(terminal) + Vector2(Werte.ZELLE, Werte.ZELLE) * 0.5
			nah = clampf(1.0 - (spiel.ego._fuss2d().distance_to(mitte2) / Werte.ZELLE - 1.0) / 5.0, 0.0, 1.0)
		_terminal_mat.emission_energy_multiplier = 0.6 + 3.4 * nah + 0.4 * sin(float(t_ms) / 250.0) * nah
	while _schild3d.size() < schild_mitten.size():
		var p: Vector2 = schild_mitten[_schild3d.size()]
		_schild3d.append(BefehlSchild.bauen(hd, Vector3(p.x / Werte.ZELLE, 0.0, (p.y - Werte.KARTE_OBEN) / Werte.ZELLE), SCHILD_RADIUS))
	if not _schild3d.is_empty():
		BefehlSchild.pflegen(_schild3d[0] as MeshInstance3D, schild_auf)   # Verrat – der Schild fährt hoch
		(_schild3d[0] as Node3D).visible = not hq_schild_aus
	ueberlaeufer._myr_3d(hd)
	ueberlaeufer.cp_3d(hd)
	# Heilturm am Myriaden-HQ – der echte Heilturm am Boden, pulsiert beim Heilen
	if heilturm != Karte.KEINE:
		if _heil3d == null:
			_heil3d = Node3D.new()
			hd.add_child(_heil3d)
			_heil3d.position = Vector3(float(heilturm.x) + 0.5, 0.0, float(heilturm.y) + 0.5)
			# der echte Heilturm (Bild aus TurmBild), am Boden aufgestellt
			var s := Sprite3D.new()
			s.texture = load(Werte.NEU + "tuerme/heil.png")
			s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			s.pixel_size = 1.4 / 64.0
			s.position = Vector3(0, (64.0 - 61.0 + 32.0 - 3.0) * s.pixel_size, 0)   # Fußpunkt (Pixel 61) auf den Boden
			_heil3d.add_child(s)
			_knoten3d.append(_heil3d)
		_heil3d.visible = not hq_eingenommen and not ueberlaeufer.myr_hq_besetzt
		var sp := _heil3d.get_child(0) as Sprite3D
		if sp != null:
			sp.modulate = Color(0.75, 1.0, 0.8).lerp(Color.WHITE, 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / (320.0 if heilt_ruhig else 120.0))) if heilt else Color.WHITE   # pulsiert beim Heilen
	# Rückseiten der Fabriken draußen sichtbar machen – dort sabotiert [F]
	for z: Vector2i in rueckseite:
		var r: Vector2i = rueckseite[z]
		if r == Karte.KEINE:
			continue
		if not _rueck3d.has(z):
			_rueck3d[z] = _kasten3d(hd, Vector3(0.8, 0.03, 0.8), Color("ff5a6e"), Vector3(float(r.x) + 0.5, 0.02, float(r.y) + 0.5))
		var rm: MeshInstance3D = _rueck3d[z]
		rm.visible = fabrik_hp.has(z) and not lahm.has(z) and not karte.verborgen.has(z)
		rm.transparency = 0.45 + 0.35 * sin(float(Time.get_ticks_msec()) / 300.0)
	# Sprengladungen am Boden (rot-gelbe Kästen), tickende Ladungen auf dem Wall (blinken), Trümmer, qualmende Türme
	# t_ms von oben
	for l: Dictionary in ladungen_boden:
		if l["knoten"] == null:
			var kn := Node3D.new()
			hd.add_child(kn)
			var p: Vector2 = l["pos"]
			kn.position = Vector3(p.x / Werte.ZELLE, 0.0, (p.y - Werte.KARTE_OBEN) / Werte.ZELLE)
			if not Befehl24Objekte.ladung(kn):   # H6 (1.12.): Bild; fehlt es, die Kästen
				_kasten3d(kn, Vector3(0.3, 0.18, 0.22), Color("c8322a"), Vector3(0, 0.09, 0))
				_kasten3d(kn, Vector3(0.32, 0.04, 0.06), Color("ffe14d"), Vector3(0, 0.19, 0))
			l["knoten"] = kn
		(l["knoten"] as Node3D).rotation.y = float(t_ms % 4000) / 4000.0 * TAU
		if l.has("bis"):   # in der letzten LADUNG_AUSBLENDEN-Sekunde ausblenden
			var a := clampf((float(l["bis"]) - zeit) / LADUNG_AUSBLENDEN, 0.0, 1.0)
			for m: Node in (l["knoten"] as Node3D).get_children():
				if m is GeometryInstance3D:
					(m as GeometryInstance3D).transparency = 1.0 - a
	var hoch: float = hd.H
	for zu: Dictionary in zuender:
		if zu["knoten"] == null:
			var z: Vector2i = zu["zelle"]
			zu["knoten"] = Befehl24Objekte.zuender(hd, Vector3(float(z.x) + 0.5, hoch, float(z.y) + 0.5))   # H6 (1.12.): Ladung mit Zündleuchte
			if zu["knoten"] == null:
				zu["knoten"] = _kasten3d(hd, Vector3(0.35, 0.2, 0.35), Color("ff3030"), Vector3(float(z.x) + 0.5, hoch + 0.1, float(z.y) + 0.5))
		var an := int(float(t_ms) / (120.0 if float(zu["rest"]) < 1.0 else 250.0)) % 2 == 0
		if not Befehl24Objekte.zuender_blinken(zu["knoten"] as Node3D, an):   # H6: nur die Leuchte blinkt, die Ladung bleibt sichtbar
			(zu["knoten"] as Node3D).visible = an
	while _truemmer3d.size() < truemmer.size():
		var z: Vector2i = truemmer[_truemmer3d.size()]
		_truemmer3d.append(_kasten3d(hd, Vector3(0.9, 0.25, 0.8), Color("3a3440"), Vector3(float(z.x) + 0.5, 0.12, float(z.y) + 0.5)))
	_fabrik_balken_pflegen(hd)
	beutewerk._beute_3d(hd)
	beutewerk._sabotage_3d(hd)
	ueberlast.bild_3d(hd)
	beutewerk._einnahme_3d(hd)
	for z: Vector2i in kern_aus:
		if not _qualm3d.has(z):
			_qualm3d[z] = _kasten3d(hd, Vector3(0.5, 0.5, 0.5), Color("50505a"), Vector3(float(z.x) + 0.5, hoch + 1.0, float(z.y) + 0.5))
		var q: Node3D = _qualm3d[z]
		q.position.y = hoch + 0.9 + 0.4 * sin(float(t_ms) / 300.0)
		q.rotation.y = float(t_ms % 2000) / 2000.0 * TAU
	for z: Vector2i in _qualm3d.keys():
		if not kern_aus.has(z):
			(_qualm3d[z] as Node3D).queue_free()
			_qualm3d.erase(z)


var _truemmer3d: Array = []
var _fabrik_getroffen := {}      # Fabrik -> Zeit des letzten Treffers
var _fabrik_balken := {}         # Fabrik -> [Grund, Füllung]
var _balken_bild: ImageTexture = null


## Lebensbalken über einer beschädigten Fabrik, im Stil der Truppenbalken (HdAnsicht._lebensbalken);
## FABRIK_BALKEN_SEK nach dem letzten Treffer blendet er aus.
func _fabrik_balken_pflegen(hd: HdAnsicht) -> void:
	for z: Vector2i in _fabrik_getroffen.keys():
		var zeigen := fabrik_hp.has(z) and zeit - float(_fabrik_getroffen[z]) < FABRIK_BALKEN_SEK
		if not _fabrik_balken.has(z):
			if not zeigen:
				continue
			if _balken_bild == null:
				var img := Image.create(48, 4, false, Image.FORMAT_RGBA8)
				img.fill(Color.WHITE)
				_balken_bild = ImageTexture.create_from_image(img)
			var neu: Array = []
			for i in 2:
				var s := Sprite3D.new()
				s.texture = _balken_bild
				s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				s.shaded = false
				s.no_depth_test = true
				s.centered = false
				s.region_enabled = true
				s.pixel_size = 1.0 / 40.0
				s.render_priority = 20 + i
				s.modulate = Color(0, 0, 0, 0.7) if i == 0 else Color("7fe0ff")
				hd.add_child(s)
				neu.append(s)
			_fabrik_balken[z] = neu
		var paar: Array = _fabrik_balken[z]
		if not zeigen:
			for s: Node in paar:
				s.queue_free()
			_fabrik_balken.erase(z)
			_fabrik_getroffen.erase(z)
			continue
		var anteil := clampf(float(fabrik_hp[z]) / maxf(1.0, wf("fabrik_leben")), 0.0, 1.0)
		var oben: float = spiel.ego.fabrik_flaeche(z).end.y if spiel.ego != null else 1.45
		var ort := Vector3(float(z.x) + 0.5, oben + 0.08, float(z.y) + 0.5)
		var grund: Sprite3D = paar[0]
		var fuell: Sprite3D = paar[1]
		grund.position = ort
		fuell.position = ort
		grund.region_rect = Rect2(0, 0, 40, 4)
		grund.offset = Vector2(-20, 0)
		fuell.region_rect = Rect2(0, 0, maxf(1.0, 38.0 * anteil), 2)
		fuell.offset = Vector2(-19, 1)

var _rueck3d := {}               # Fabrik -> roter Streifen an ihrer Rückseite (hier [F] halten)
var _qualm3d := {}


func _explosion3d(z: Vector2i) -> void:
	var hd: HdAnsicht = spiel.hd
	if hd == null:
		return
	var mi := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 0.6
	kugel.height = 1.2
	mi.mesh = kugel
	mi.material_override = _leucht(Color("ff9a3d"), 0.8)
	mi.position = Vector3(float(z.x) + 0.5, 0.6, float(z.y) + 0.5)
	hd.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 2.4, 0.35)
	tw.parallel().tween_property(mi, "transparency", 1.0, 0.35)
	tw.tween_callback(mi.queue_free)


func _leucht(farbe: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(farbe, alpha)
	m.emission_enabled = true
	m.emission = farbe
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _kasten3d(eltern: Node3D, groesse: Vector3, farbe: Color, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = groesse
	m.mesh = box
	m.material_override = _leucht(farbe, 0.95)
	m.position = pos
	eltern.add_child(m)
	return m


# ------------------------------------------------------------------ Ende

## 15 Minuten überlebt → Sieg (Kameraflug der Ego-Sicht, dann die Übersicht); Brakk fällt → dieselbe Übersicht
## als Wertung. Darin Minuten, zerstörte Fabriken, Kills, Ringe und der Spielstil-Titel (Saboteur / Geist / Berserker).
func _ende(sieg: bool) -> void:
	if vorbei:
		return
	vorbei = true
	sabo = {}
	herausforderer.brakk_faellt()   # stand er noch, hat er das Duell gewonnen
	if arena != null:
		arena.brakk_gefallen()   # G2: Bossarena – keine Wertung, kein Bericht, nichts gespeichert
		return
	for t: Dictionary in trupps:
		taktik.ende(t)   # Bilanz der Trupps, die noch stehen
	speerspitze.ende()
	nemesis.lauf_ende()   # Rang +1 für die, die Brakk hart zugesetzt oder ohne Bergung überstanden haben
	print("ORDER24 Ende: %s nach %.0f s · Sabotage %s · Kills %d · Deckung %d %% · Schaden an Brakk %s" % ["Sieg" if sieg else "Niederlage", zeit, str(sabotage), kills, roundi(100.0 * deckung_sek / maxf(1.0, zeit)), str(schaden_an_brakk)])
	spiel.befehl24_protokoll("ende", {"sieg": sieg, "sabotage": sabotage.duplicate(), "kills": kills, "wellen": wellen, "deckung_prozent": roundi(100.0 * deckung_sek / maxf(1.0, zeit))})
	spiel.phase = 2
	spiel.loesche_sitzung()
	if sieg and spiel.ego != null:
		spiel.ego.sieg(zeit)
		var b: Dictionary = spiel.ego._sieg_bericht
		b.merge(bericht(true), true)
		return
	if not sieg:
		spiel.loesche_zwischenstand()
	var ebene := CanvasLayer.new()
	ebene.layer = 40
	add_child(ebene)
	var tafel := BrakkSieg.new()
	tafel.spiel = spiel
	tafel.bericht = bericht(sieg)
	ebene.add_child(tafel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Ton.spiele(spiel, "sieg" if sieg else "niederlage", 0.0, 0.0, "alert")


## Spielstil nach der Partie: viel Sabotage → Saboteur, viel in Deckung und wenig Kills → Geist, sonst Berserker.
func spielstil() -> Array:
	var fabriken := int(sabotage["fabriken"]) + int(sabotage["sabotiert"]) - int(sabotage["explosionen"])   # gesprengte zählen einmal
	var deckung := deckung_sek / maxf(1.0, zeit)
	if fabriken + int(int(sabotage["waelle"]) / 2.0) >= 3:
		return ["Saboteur", "%d Fabriken zerstört oder sabotiert, %d Erdwälle gesprengt" % [fabriken, int(sabotage["waelle"])]]   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
	if deckung >= 0.6 and kills < 25:
		return ["Geist", "%d %% der Zeit in Deckung, nur %d Kills" % [roundi(deckung * 100.0), kills]]   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
	return ["Berserker", "%d Technoclan-Truppen ausgeschaltet" % kills]   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)


## Bericht für BrakkSieg (gleiches Format wie BrakkFortschritt.sieg_bericht, Kopf und Höhepunkte für Befehl 24).
func bericht(sieg: bool) -> Dictionary:
	var k: Kommandant = spiel.kommandant
	var b: Dictionary = {"anfuehrer": "brakk", "stufe": 1, "ringe": [], "anteile": {}, "quellen": {}, "datum": Time.get_date_string_from_system()}
	if k != null and k.fortschritt != null:
		b = k.fortschritt.sieg_bericht(spiel, zeit)
	var stil := spielstil()
	b["kopf"] = ("ÜBERLÄUFER · BEFEHL 24 GEBROCHEN" if geheim_sieg else "BEFEHL 24 ÜBERSTANDEN") if sieg else "GEFALLEN · %s ÜBERLEBT" % _uhr(zeit)   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
	b["unterzeile"] = "Das Technoclan-HQ ist gefallen – nach %s." % _uhr(zeit) if geheim_sieg else "%s gegen den Technoclan überstanden." % _uhr(zeit)   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
	b["titel"] = stil[0]
	b["titel_grund"] = stil[1]
	b["sekunden"] = zeit
	b["leben"] = int(k.leben) if k != null else 0
	b["max_leben"] = int(k.max_leben) if k != null else 0
	var an: Dictionary = b.get("anteile", {})
	b["anteile"] = {"brakk": float(an.get("brakk", 0.0)), "truppen": 0.0, "tuerme": 0.0}   # Truppen und Türme sind hier der Gegner
	b["ohne_anteile"] = true   # die Anteile-Balken braucht es hier nicht
	b["hoehepunkte"] = [
		["Überlebt", _uhr(zeit) if wf("ueberleben_sek") <= 0.0 else "%s von %s" % [_uhr(zeit), _uhr(wf("ueberleben_sek"))]],   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
		["Fabriken zerstört / sabotiert", "%d / %d" % [int(sabotage["fabriken"]), int(sabotage["sabotiert"])]],   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
		["Kills", str(kills)],   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
		["Ringe", str((b.get("ringe", []) as Array).size())],   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
		["Erdwälle gesprengt · in Deckung", "%d · %d %%" % [int(sabotage["waelle"]), roundi(100.0 * deckung_sek / maxf(1.0, zeit))]],   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
	]
	if geheim:
		(b["hoehepunkte"] as Array).append(["Überläufer: Myriaden-Fabriken", str(myr_fabriken.size())])   # sprache: fest (gespeicherter Bericht, BrakkSieg übersetzt)
	if herausforderer != null and (not herausforderer.zeiten.is_empty() or not herausforderer.ergebnisse.is_empty()):
		b["herausforderer"] = herausforderer.ergebnisse.duplicate()   # je Duell [Name, Ausgang]; leer = nicht gestellt
		b["sonde"] = herausforderer.sonde_vertrieben   # C3: Sonde 7 steht im Hangar auf dem Podest
	if nemesis != null:
		b["nemesis"] = nemesis.lauf_liste()   # Feldbeförderungen, Vertriebene, Ausgeschaltete
		b["aufstiege"] = nemesis.aufstiege()   # C1: im Hangar treten sie vor
		if not sieg:
			b["nemesis_tod"] = nemesis.tod_bericht()   # Deathscreen „Erledigt von …“ (leer: kein Soldat – bisheriger Schluss)
	if bool(w("gebiete")):
		b["gebiete"] = gebiet_zahlen.duplicate(true)   # E: Kills und Schaden je Gebiet
	return b


func _exit_tree() -> void:
	for t: TechnoZiel in _ziele.values():
		t.free()
	_ziele.clear()
	if is_instance_valid(karte):
		karte.sicht_eigenes_feld = false
		karte.stellung_sicht = Callable()
		karte.ziel_wall_sichtbar = false
	if brakk_ziel != null:
		spiel.gegner.erase(brakk_ziel)
		brakk_ziel.free()
		brakk_ziel = null


# ------------------------------------------------------------------ Stellvertreter

## Brakk aus Sicht der Verteidigung: steht in spiel.gegner, läuft nicht selbst, Schaden geht an Brakk.
class BrakkZiel extends Gegner:
	var o24: Order24

	func nimm_schaden(menge: float, _dauer: bool = false) -> void:
		if spiel.schadensquelle == "fabrik:-1,-1" or str(spiel.brakk_quelle) != "":
			return   # Brakks eigene Treffer (Druckwelle, Säule …)
		var k: Kommandant = spiel.kommandant
		if k != null and not k.gefallen:
			var quelle := str(spiel.schadensquelle).get_slice(":", 0)
			var anteil := o24.wf("brakk_schaden") / 100.0 * (o24.wf("sabotage_schaden") / 100.0 if not o24.sabo.is_empty() else 1.0)   # beim Sabotieren verwundbarer
			anteil *= 1.0 + o24.wf("hq_aggro_schaden") / 100.0 * o24.hq_naehe()   # je näher am Technoclan-HQ, desto gefährlicher
			if quelle.begins_with("herausforderer"):
				anteil = 1.0   # seine Treffer sind fest – keine Regeln der Verteidigung
				if o24.herausforderer != null:
					anteil *= o24.herausforderer.treffer_mal(menge)   # Vergeltung mit einem Ring
			o24.schaden_an_brakk[quelle] = float(o24.schaden_an_brakk.get(quelle, 0.0)) + menge * anteil
			if quelle.begins_with("herausforderer"):
				o24.herausforderer.zaehle_treffer(menge * anteil)   # G2: Zählung je Angriffsart
			o24.gebiet_zaehlen("schaden", menge * anteil)   # E: je Gebiet
			if menge * anteil > 0.0:
				o24.funkwerk.treffer()
			var vor := k.leben
			k.nimm_schaden(menge * anteil)
			# Nemesis – der Schütze steht hinter „#“ in der Quelle (Einheit._auf_brakk)
			var q := str(spiel.schadensquelle)
			if o24.nemesis != null and q.contains("#"):
				var id := int(q.get_slice("#", 1))
				o24.herausforderer.plan.schuss(id)
				o24.nemesis.brakk_getroffen(id, maxf(0.0, vor - maxf(k.leben, 0.0)))
				if k.gefallen or k.leben <= 0.0:
					o24.nemesis.brakk_erledigt(id)

	func kommender_weg(_hoechstens: int) -> Array[Vector2i]:
		return []

	func rest_weg() -> int:
		return 1 << 20

	func plane_neu() -> void:
		pass


## Technoclan-Truppe, Fabrik oder Turmkern aus Sicht von Brakks Waffen.
class TechnoZiel extends Gegner:
	var o24: Order24
	var einheit: Einheit = null
	var zelle := Karte.KEINE
	var traeger := 0   # Einheit, deren Frontschild dieses Ziel ist
	var art := ""
	var _ablauf_ms := -1

	func nimm_schaden(menge: float, _dauer: bool = false) -> void:
		if not _tot:
			# Markierung des Zielrings wie in Gegner.nimm_schaden (Brakks eigene Treffer nur in der Zeitlupe)
			if markiert > 0.0 and not (markiert_brakk and spiel.schadensquelle == "fabrik:-1,-1" and not spiel.brakk_mark_selbst):
				menge *= markier_faktor
			o24.treffer(self, menge)

	## Das Ziel steht nicht im Baum – Markierung und Bremse laufen hier ab, im selben Maß wie bei einem
	## Gegner (je Physikschritt Werte.sim_schritt()). Die Bremse geht als Meta „brakk_gebremst“ an die Einheit (Einheit._gehe).
	func ablauf() -> void:
		var jetzt := Time.get_ticks_msec()
		if _ablauf_ms >= 0 and (markiert > 0.0 or gebremst > 0.0):
			var d := (jetzt - _ablauf_ms) / 1000.0 * Engine.time_scale * Engine.physics_ticks_per_second * Werte.sim_schritt()
			markiert -= d
			gebremst -= d
		_ablauf_ms = jetzt
		if is_instance_valid(einheit):
			if heilsperre_bis > int(einheit.get_meta("heilsperre_bis", 0)):
				einheit.set_meta("heilsperre_bis", heilsperre_bis)   # Zeitlupe mit Brandring: Heilturm (Turmfeuer) heilt nicht
			if gebremst > 0.0:
				einheit.set_meta("brakk_gebremst", true)
			elif einheit.has_meta("brakk_gebremst"):
				einheit.remove_meta("brakk_gebremst")

	func kommender_weg(_hoechstens: int) -> Array[Vector2i]:
		return []

	func plane_neu() -> void:
		pass
