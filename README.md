<div align="center">

<img src=".github/bilder/titel.png" alt="Pauls TD Battler – Titelbild" width="100%">

# Pauls TD Battler

**Tower Defense mit Erdwällen, Truppenfabriken und einem Kommandanten, den du auch selbst steuerst.**

### [▶ Jetzt im Browser spielen](https://paulriegraf-dev.github.io/Tower-Defense/)

Läuft direkt im Browser, am besten am PC mit Maus und Tastatur, im Vollbild (F11).
Stand: **Patch 1.18** · Dezember 2026 · Hobby-Projekt, gebaut mit Godot 4.7

</div>

---

## Inhalt

- [Worum geht es?](#worum-geht-es)
- [Spielmodi](#spielmodi)
- [Anführer](#anführer)
- [Aktueller Stand](#aktueller-stand)
- [Steuerung (Kurzfassung)](#steuerung-kurzfassung)
- [Aufbau dieses Repos](#aufbau-dieses-repos)
- [Selbst starten und mitlesen](#selbst-starten-und-mitlesen)
- [Credits](#credits)

---

## Worum geht es?

Die Gegner wollen dein Hauptquartier erreichen, und du entscheidest, welchen Weg sie nehmen.
**Erdwälle** lenken den Gegnerweg, **Fabriken** bilden Truppen aus, die in **Stellungen** einrücken,
und aus bestimmten Wallformen entstehen **Türme**. Dazu kommen Batterien, Tore und Panzerungen.
Unterwegs gibt es umkämpfte **Checkpoints**, und nach **20 Runden** geht es zum Gegenangriff auf das gegnerische HQ.

Zwischen den Runden wird gebaut und aufgerüstet, in der Welle wird gekämpft: Eliten und Bosse kündigen sich an,
Truppen steigen auf, und jede Runde zahlt Zinsen auf das, was du sparst.

<img src=".github/bilder/kampf.png" alt="Eine Welle trifft auf Wallketten, Fabriken und Stellungen" width="100%">

---

## Spielmodi

<img src=".github/bilder/menue.png" alt="Startmenü" width="100%">

| Modus | Worum es geht |
|---|---|
| **Spielen** (Normalmodus) | 20 Runden verteidigen, mit einem Anführer deiner Wahl. Optional mit **Elitewellen (Beta)**: Akte mit eigenen Eliten und Bossrunden. |
| **Tutorial** | Sonde 7 erklärt in einer echten Partie Schritt für Schritt, wie alles funktioniert. |
| **Brakk-Modus** | Der Krieg aus Brakks Augen, in der Ego-Sicht. **Classic:** 20 Runden mit Fähigkeiten, Ringen und Ulti. **Befehl 24:** Der Technoclan hat sich gegen Brakk gewandt, er muss allein überleben. Dazu eine Boss-Arena (Beta). |
| **Phantom-Modus** | Deine Verteidigung kämpft als Phantom online gegen andere Spieler, oder du greifst ihre Phantome an. Mit Rangliste (Elo). |
| **Sandbox** | Alles frei, nichts zählt. Mit Szenario-Editor für eigene Karten und Wellen. |
| **Herausforderungen** | Andere Karten, Modifikatoren und besondere Lagen. |

Phantom- und Brakk-Modus werden im Spiel freigeschaltet: Brakk-Modus nach dem ersten Aufstellen von Brakk,
Phantom-Modus nach dem ersten Sieg. Dazu kommen rund 30 Erfolge.

<img src=".github/bilder/brakk.png" alt="Brakk-Modus: Ego-Sicht mit Lichtsäule" width="100%">

---

## Anführer

Vor jeder Partie wählst du einen Anführer. Jeder spielt sich anders und bringt eine eigene Figur mit, die du im Feld steuerst.

| Anführer | Spielweise |
|---|---|
| **Brakk** | Der Kommandant. Alles im Gleichgewicht, Brakk selbst kämpft mit Laser, Klon und Gegenangriff. |
| **Sonde 7** | Infanterie: günstige Fabriken, MG-Stellungen mit Feuerstoß, Elite-Truppen auf Stufe 4. |
| **Irrtürmer** | Türme: Turm-Stufe 4 als Verwandlung, Truppenturm, PliPlops als rollende Mini-Türme. |
| **Paul** | Wirtschaft und Aufträge aus dem Aktenkoffer, Beförderungen, ein eigener Laden. Versteckt – und nicht ganz ernst gemeint. |

---

## Aktueller Stand

Das Spiel ist ein **wachsender Prototyp**: Es wird laufend weitergebaut, Werte und Balance ändern sich noch.
Welche Version gerade läuft, steht unten im Startmenü.

**Neu in Patch 1.18:**

- Belagerungsturm im Vorstoß: bleibt erst so nah stehen, dass auch Nahkämpfer (Bollwerk) ihn treffen – kein Patt mehr, wenn nur Nahkämpfer neben ihm stehen
- Eigene Truppen zielen an Mauerkanten großzügiger: ein Gegner direkt daneben oder knapp an der Kante wird jetzt beschossen; zwei Wälle, die sich nur schräg berühren, sperren weiter
- Batterie platzieren: Die Wegvorschau rechnet jetzt alle drei Felder ein (Batterie, zweites Feld, Pilotenfabrik) und passt sich beim Drehen an

**Neu in Patch 1.17.1:**

- Browser, Ego-Sicht: Nach Esc kommt man zuverlässig zurück ins Spiel – ein Klick ins Bild fängt die Maus wieder, kein Hin und Her mehr zwischen Pause und Spiel

**Neu in Patch 1.17:**

- Turm-, Batterie- und MG-Menü sehen jetzt aus wie das Fabrikmenü: oben die Stufenleiste, gewählte Stufen als kurze Plaketten, darunter nur die Wahl, die gerade dran ist, als Kacheln mit Schlagwort (der volle Text steht im Tooltip)
- Batterie, PliPlop und Truppenturm: erst den Hauptpfad aus drei Kacheln wählen, danach Haupt- und Nebenpfad als Plaketten mit Stufenfeldern und die nächste Stufe als Karte
- Ansagen wie Elite-Banner, Rundenabrechnung, Funksprüche und Erfolge liegen nicht mehr über Pausenmenü, Übersicht [I] und Formationen [H] – sie warten dahinter und laufen danach weiter
- Tutorial: Im Schritt „Fabrik auf Stufe 1“ lässt sich nur die Fabrik ausbauen

**Neu in Patch 1.16:**

- Befehl 24: Wellen kommen höchstens alle 30 s – gleich viele Truppen, aber mit Pausen dazwischen für Stellungen und Fabriken
- Befehl 24: Stellungen machen keinen Extraschaden mehr (Reichweite und Leben bleiben)
- Befehl 24, Überläufer: Myriaden-Fabriken kosten nur noch beim Bau Gold, die Truppen kommen danach gratis
- Befehl 24: eigene Musik für Flucht, Jagd und Gegenschlag – Brakk dreht dafür kurz an seiner Ausrüstung und sagt es per Funk dazu
- Befehl 24: Funksprüche bleiben ihre Lesezeit stehen und verschwinden nicht mehr, sobald geschossen wird
- Myriaden-Geschütz: Dauerfeuer und Einschläge mit deutlich mehr Wucht

**Neu in Patch 1.15:**

- Befehl 24: Die Spätphase ist fairer – ab 12:30 wachsen Schaden und Tempo neuer Truppen nicht mehr so stark, ab 10:00 wachsen die Wellen langsamer; Anfang und Mitte bleiben gleich
- Befehl 24: Brakk bekommt dort +45 Leben je Stufe (sonst +30); Sonde 7 hält als Boss deutlich mehr aus
- Befehl 24, Überläufer: Sprengladungen gehen wieder – [C] tippen wirft das Ringfeld, [C] vor einem Erdwall halten setzt eine Ladung
- Erfolge neu geordnet: 23 Erfolge quer durch alle Modi, Editor und Herausforderungen, mit neuen Abzeichen; was du schon geschafft hast, wird nachgetragen
- Platz 1 der Online-Rangliste bekommt eine Kriegsverzierung am Portrait: goldene Klingen für Angriff, Schildwappen für Verteidigung

**Neu in Patch 1.14:**

- Befehl 24, Bosse: Vor dem Herausforderer zieht sich der Technoclan kämpfend zurück, dann folgen ohne Wartezeit Arena, Kuppel und ein eigener Auftritt
- Befehl 24: Fabrik-Stellungen schießen weiter, halten mehr aus und werden neu besetzt – das frühe Spiel ist deutlich schwerer
- Befehl 24: alle Funksprüche neu, passend zu dem, was gerade passiert; Piloten und Truppen auf dem Weg zum Myriaden-HQ
- Befehl 24, Überläufer: Myriaden wachsen mit und greifen gemeinsam an, Checkpoints lassen sich auch unter Druck einnehmen; Sprung- und Durchschlagring ab Minute 8 schwächer gegen Gruppen
- Befehl 24: Fällt die vordere Front, baut Sonde 7 sie sichtbar aus der Luft neu und dichter auf; Zuflucht gibt es danach nur noch in der Mitte
- Befehl 24, Überläufer: Mit der ersten Myriaden-Fabrik landen zwei Geschütze, die Brakk mit [E] bemannt, geschützt von einem Holo-Schild
- Am Myriaden-HQ heilt der Heilturm stärker, solange kein Technoclan in der Nähe ist, und Med-Kits kommen öfter
- Technogunner: rechnet mit Wallhöhen, neu sind Steilfeuer und Wallramme gegen Brakk auf der Krone
- Türme aus Wallformen: drei Wahlen je Stufe und Kombinationen über die Pfade hinweg; MG-Stellung mit zweitem Platz
- Myriaden-Laser trifft im Normalmodus härter, weiter und bis zu drei Truppen auf einmal
- Laserzaun lässt sich ausrichten, PliPlop-Karussell überarbeitet
- Startmenü erscheint nach dem Titelbild ohne Aufblitzen

**Neu in Patch 1.13.1:**

- Befehl 24 läuft im Browser deutlich flüssiger, vor allem bei großen Jagdwellen und Lagerexplosionen
- Weniger Hänger beim ersten Abspielen von Klängen und beim Wechsel in die Schultersicht

**Neu in Patch 1.13:**

- Helden im Normalmodus: Fähigkeiten mit längeren Pausen und deutlichem „bereit“, etwas weniger Schaden; Erfahrung vor allem für überlebte Runden
- Wellen 6 bis 19 kommen als Aufstellungen: Schildfront, Keil und Doppelkolonne; Eliten erst allein, dann im Verbund
- Befehl 24: neues Intro mit Sonde 7 als Hologramm, bei dem die Verteidigung vom Himmel fällt; Jagdwellen mit Eliten an der Spitze
- Laserzaun: 200 statt 40 Schaden je Sekunde; Feldlazarett, Instandsetzung, Peilsender und Kommandozentrale verbessert
- Scharfschützen-Eliten flackern nicht mehr beim Tarnen; der Minigun des Technogunners kann man ausweichen
- Brakk läuft in der Schultersicht richtig, statt zu schweben

**Neu in Patch 1.12:**

- Sonde 7: kämpft weiter, wenn sie ihre Eliten ruft; die Eliten haben mehr Leben und eigene Rollen mit Kegelsalven, Granaten und gezielten Schüssen
- Technogunner: neue Kegelsalve, schießt auch im Laufen und wirft Sprengladungen um Brakk
- Scharfschütze: beim Umsetzen wirklich unsichtbar; sein Laser macht weniger Schaden
- Klon: blaues Hologramm des Bosses, neue Klonmaschine
- Behoben: Geschosse des Plasmawerfers wurden mit jedem Wurf größer; Geschosse direkt vor der Kamera füllen nicht mehr das halbe Bild

**Neu in Patch 1.11:**

- Scharfschütze: taucht im Dunkeln ab, setzt um und verrät sich durch den Linsenblitz; seine Elite-Schützen tragen einen wandernden Schild
- Sonde 7: neuer Kampf aus der Luft mit Luftsturz, Feuerstoß, Granaten und Tiefflug
- Plasmawerfer: wirft Feuer gleichzeitig nach vorn und hinten, stürmt doppelt, neuer Waben-Schild; wer zu lange auf dem Wall steht, steht im Feuer
- Technogunner: schießt aus Stellungen hinter Deckung und stürmt doppelt
- Tutorial: „Tutorial beenden“ steht jetzt unten rechts statt im Funkfenster
- Behoben: Bosse wirken aus der Nähe nicht mehr winzig

**Neu in Patch 1.10:**

- Behoben: In der Übersicht [I] überlappen am Handy keine Texte mehr, zum Beispiel bei der MG-Stellung, dem Truppenturm und den Anführern

**Neu in Patch 1.9:**

- Handy: größere Schrift und fingerhohe Zeilen in Menüs, Übersicht [I], Formationen [H] und Pausenmenü; Knöpfe oben rechts mit mehr Abstand und größerer Tippfläche
- Handy: Tippen auf das × einer Tafel löst nicht mehr den Knopf dahinter aus, Hinweise erscheinen nur bei langem Drücken, Tipps und Hinweiszeilen ohne Tastennamen
- Truppenturm mit drei Pfaden: Sturmtrupp, Koloss und Werkstatt, mit eigenen Bildern und Klängen
- Übersicht [I]: Abschnitte einzeln klappbar, gesperrte Ausbauten stehen als eine Zeile mit Grund
- MG-Nester und Verteidiger sind im Normalmodus deutlich besser zu hören
- Behoben: Das Infofeld im Menü liegt im Fenster nicht mehr unter dem Vollbild-Hinweis

**Neu in Patch 1.8:**

- Sonde 7: MG-Stellung mit neuem Aussehen; das Nest wächst je Stufe, jede Wahl hat eigene Anbauteile, die echte Truppe sitzt darin, dazu Rückstoß, Hülsen und eigene Klänge
- Batterie und PliPlop: klares Ausbaumenü mit einer Zeile je Pfad (Hauptpfad, Nebenpfad, gesperrt); die Batterie steht auf einer gemeinsamen Bodenplatte
- Übersicht [I]: kürzere Texte, Ausbauten als Baum mit eigenem Bild je Stufe
- Helden lassen sich mit gehaltener Maus führen, Helden-Karten sammeln sich und werden gewählt, wann du willst
- Behoben: PliPlop mit der Breitwalze als Nebenpfad startete ohne Leben

**Neu in Patch 1.7:**

- Helden-Karten kommen jetzt Schritt für Schritt auf Stufe 2, 4, 6, 8 und 9 statt erst am Ende
- Meisterstücke auf Stufe 10: je Held eins von zweien, zum Beispiel Brakks Hologramm-Doppelgänger, ein Zwilling für jeden PliPlop oder Pauls Goldene Runde mit dreifacher Beute
- Heldenanzeige und Heldenmenü im neuen Metall-Stil mit eigenen Symbolen, ohne die Bauleiste zu verdecken
- Klickmarke am Boden zeigt jeden Laufbefehl, Helden lassen sich leichter anklicken

**Neu in Patch 1.6:**

- Helden im Normalmodus neu: anklicken und per Klick laufen lassen, im Kampf und beim Ausbilden von Stufe 1 bis 10 aufsteigen, am Ende eine Meister-Karte wählen
- Jeder Held mit eigener Aura und neuen Fähigkeiten auf Q, E und R, dazu Heldenmenü und Emblem mit Stufe und Abklingzeiten
- Neue Angriffs-, Aufstiegs- und Sterbebewegungen für alle vier Helden, Zielhilfen am Boden
- Irrtürmer: PliPlop zeigt beim Abstellen, welches Feld erlaubt ist, und rollt mit Neigung, Nachfedern und Staub

**Neu in Patch 1.5:**

- Paul im Normalmodus: ab Runde 16 wieder flüssig; Aufträge werden erst nach dem Kampf abgerechnet, einer nach dem anderen, mit steigender Klangreihe
- Paul: Spezialisierung bei Rang II als eigener Moment mit zwei großen Karten; passende Akten im Koffer sind markiert und zeigen den neuen Lohn; neue Bau-Tafeln
- Ankunft der Helden im Brakk-Modus neu, mit kurzer Fassung; nach dem Tod Bergung per Beam
- Myriaden-Eliten kündigen sich schon in der Bauphase an, in der Welle bleibt es ruhig
- Handy: schlankere Steuerung für alle Helden, Normalspiel mit dem Finger (Mauerlinie ziehen, Haken und Kreuz)
- Truppen holen Checkpoints auch dann zurück, wenn ein Held näher steht; Sonde 7: Laser-Fehler behoben

**Neu in Patch 1.4:**

- Helden lebendiger: Schulterfigur mit eigenen Posen je Zauber, Ego-Gesten, neue Lauf-Streifen; Fadenkreuz öffnet sich beim Laufen und Schießen, Zoom beim Zielen
- Brakk-Modus: Bauen mit Z rückgängig machen; Benannte Gegner tragen zufällige Spitznamen
- Übungshalle: Schießstand, Parkour und Pult in getrennten Bereichen, Kameras bleiben in der Halle
- Browser: keine Hänger mehr beim ersten Einsatz einer Fähigkeit (Doppelsprung, Treppe, Ulti, Schüsse); Bossmusik ohne Ruckler

**Neu in Patch 1.3:**

- Paul im Brakk-Modus: Spielautomat wieder mit Zufall und Multicast, Pfändung statt Einsatz, Inflation als Überlauf-Kette, kräftigere Zauber-Effekte, Gacha-Automat neu
- Paul im Normalmodus: Agentur und Börse statt Sparschwein und Kredithai, überarbeitete Perks, Aufträge mit Richtungen und Rängen, Zonen- und Risiko-Aufträge, neue Tafeln
- Übungsgelände: Hangar mit Schießstand, Parkour und Bestwerten; Ladebild und Beam-Landung beim Einstieg
- Weniger Hänger beim ersten Einsatz von Fähigkeiten; Sniper-Boss mit echter Tarnung

**Neu in Patch 1.2:**

- Bildfläche: keine schwarzen Balken mehr auf Laptop, Browserfenster, Tablet und Handy; Menü pixelsauber
- Esc öffnet in jedem Modus das Pausenmenü (vorher schließt es, was offen ist); Vollbild und Maus kommen per Klick zurück
- Browser: Web-Paket halb so groß (22 statt 42 MB), alle Helden und Modi vorgewärmt, Effekte werden wiederverwendet – weniger Ruckler
- Handy: feste Bildrate, leichteres HD-2D, schärfere Menübühne; Brakk mit deutlich weniger Knöpfen
- Paul im Normalmodus: Perks mit Stufen und Kombis, neue Perks, Kettenwette ohne Grenze, Bauten einzeln ausbauen, Aufträge korrigiert
- Paul im Brakk-Modus: Zauber neu (klein/mittel/groß mit eigenen Abklingzeiten), Spielautomat mit Walzen und „Paulslot“, Gacha-Automat ausgebaut
- Brakk-Modus: Zinsen und Erdwälle wie im Normalmodus, stärkere Truppen, Übungsgelände als Hangar mit Parkour und Schießstand, besseres Bewegungsgefühl
- Befehl 24: Sniper-Boss mit „Jagd im Dunkeln“, Bossmusik im ganzen Kampf, Start in der Ego-Sicht, Myriaden-Ansturm ab 6:00
- Elitewellen: Bosse weniger anfällig für Rückstoß und Betäubung, Rauchwerfer und Schwarmgeist stärker, Belagerer fairer, Sanitäter gedeckelt
- Türme halten länger und starten nach 15 s von selbst wieder; Sonde 7: MG-Besatzung wartet am Nest, Fabrik-Ausbau +1 Truppe
- Profil: Gesamtspielzeit zählt richtig, Rangabzeichen und Rangleiter, Steuerungstafel; Sonde 7 im Hangar anklickbar; Holo-Tippton

**Neu in Patch 1.1:**

- Browser: alle Effekte werden beim Spielstart vorbereitet (auch der erste Schuss hakt nicht mehr); nach Esc im Vollbild fängt „Klicken zum Fortsetzen“ die Maus zuverlässig wieder ein
- Browser: kein Hänger mehr bei jedem Schuss und jeder Fähigkeit (Effekt-Shader werden nur noch einmal übersetzt)
- Browser: Ego- und Schulter-Sicht zeichnen das Spielfeld darunter nur noch 30-mal je Sekunde neu (weniger Last); auf großen Bildschirmen ohne Glühen, damit der Brakk-Modus flüssig bleibt; bei Ruckeln schaltet das Spiel früher auf „Leistung sparen“
- Elitewellen: nur noch zwei Akte ab Runde 11 (Boss in Runde 14 und 18) – erst die Basis, dann die Eliten; Sonde 7: Laser lässt das Spiel nicht mehr hängen
- Paul: Zauber kosten keine Jetons mehr; Jetons füttern einen Gacha-Automaten an der Basis mit acht Tränken bis zum Ende der nächsten Welle
- Sonde 7 und Irrtürmer auch über die Schulter spielbar, ruhigere Schussanimationen; Paul: R zielt erst, Symbole, Spielautomat mit Zaubersymbolen, eigene Kapitel im Übungsgelände
- Perspektive je Held (Ego oder Schulter, [F9] oder Pausenmenü); Brakk spielbar über die Schulter; Paul mit Zielvorschau, Zaubername und Händen in der Ego-Sicht
- Paul im Brakk-Modus: Schulteransicht, Münzwurf, drei Elemente und zehn Zauber, Spielautomaten-Walzen, Blink mit Silhouette
- Elitewellen: kurze Ansagen, Übersicht „Eliten und Bosse“ unter [I]; Bosse laufen an Bodentruppen vorbei (nur der Spawner-Hund kämpft), mehrere Bosse etwas langsamer
- Pauls Bauten: Auswahl über [8] wie bei den Türmen, auch auf freiem Boden, Wirkkreis per Klick, Mautstelle mit Schranke
- Mauern im Verbund: durchlaufende Oberseiten, neue Stellung
- Phantom-Modus: Elite-Akte in Runde 11–14 und 15–18 – ein Elite-Special auswählen und in der Bossrunde den Boss dazukaufen
- Phantom-Angriff lässt sich nach geschlossenem Tab fortsetzen; wer stattdessen neu startet, verliert den Lauf
- Englisch wählbar: Einstellungen → Sprache (Deutsch bleibt Standard)
- Paul als kämpfender Held: Münzschnipsen, Schmiergeld, Koffer-Wurf; seinen Laden baut er selbst
- Elitewellen (Beta) mit Akten, Elite- und Bossrunden, Rundenanzeige mit Elite- und Boss-Marke
- Neue Bauleiste aus Metall, mit Knopfgefühl, Statuslampe und Radar
- Startmenü und Anführerwahl im Holo-Stil, gesperrte Helden verschlüsselt
- Batterie mit drei Ausbaupfaden (Kaliber, Feuerfolge, Bodenpersonal) und neuen Schussanimationen
- Neuer Taktikplaner für eigene Angriffswellen: Echtzeit-Achse, Sammeln und Abmarsch
- Szenario-Bauer in fünf Schritten: Härte, Wellenstil, Test ab einer Runde, Vorschau, Medaillen
- Boss-Arena (Beta) und Hangar im Brakk-Modus
- Neue Klänge für Türme, Truppen, Eliten und Bosse, eigene Bosskampf-Musik

---

## Steuerung (Kurzfassung)

| Taste | Wirkung |
|---|---|
| **1–8** | Bauen: Fabrik, Erdwall, Stellung, Turm, Batterie, Tor, Panzerung, Anführer-Figur |
| **Linksklick** | Bauen (Erdwälle: halten und ziehen); auf ein Gebäude: Menü oder Reichweite |
| **Rechtsklick** | Abreißen (in derselben Bauphase volle Erstattung) |
| **Leertaste** | Welle starten |
| **F** | Tempo ×1 / ×2 / ×3 |
| **Tab** (halten) | Schadensliste der Runde |
| **Esc** | Abwählen, Menü |

Alles Weitere erklärt das Tutorial, und die vollständigen Regeln stehen in [`projekt/LIESMICH.md`](projekt/LIESMICH.md).

---

## Aufbau dieses Repos

```
├── spiel/         Das spielbare Spiel (Web-Export für GitHub Pages)
├── projekt/       Das Godot-Projekt: Skripte, Grafik, Klänge, Karten
├── entwicklung/   Alte Adresse, leitet zum Spiel weiter
└── index.html     Startseite, leitet sofort ins Spiel
```

---

## Selbst starten und mitlesen

1. [Godot 4.7](https://godotengine.org/) herunterladen.
2. In Godot **Importieren** wählen und `projekt/project.godot` öffnen.
3. **F5** startet das Spiel.

Spielregeln, Aufbau und Technik stehen in [`projekt/LIESMICH.md`](projekt/LIESMICH.md).

---

## Credits

- Figuren und Klänge zum Teil aus dem eigenen Projekt [Terrain-Conquester](https://github.com/paulriegraf-dev/Terrain-Conquester)
- Musik, viele Grafiken und Klänge mit [PixelLab](https://www.pixellab.ai/) erzeugt
- Gebaut mit [Godot Engine](https://godotengine.org/)

Privates, nicht-kommerzielles Projekt.
