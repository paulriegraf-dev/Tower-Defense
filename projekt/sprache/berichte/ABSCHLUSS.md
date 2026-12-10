# Englisch – Abschluss

## Zahlen
- 3707 Schlüssel im Code, 3707 übersetzt, 0 offen; 4686 Einträge in 9 PO-Dateien (`sprache/en/`).
- `sprachpruefung.gd`: 0 Fehler · 1685 „zu breit“ (meist umbrechende Sätze) · 1274 „nackt“ (Konstanten, beim Zeichnen
  übersetzt) · 3 „verwaist“, die dynamisch genutzt werden (`Vollbild`, `Geräusche`, `Panzer`).
- Tour: 25 Stationen, Deutsch gleich Referenz, Englisch ohne Spürhund-Fund; Handy-Ansicht ebenso.

## Bekannte Lücken (bleiben deutsch)
- Gespeicherte Texte: Namen und Beschreibungen eigener Szenario-Entwürfe, auch der aus einer Vorlage übernommene
  Name („ALARMSTART“, „BELAGERT“, „ZANGE“, „BEFEHL 24“ im Editor-Titel; die Vorlagen-Kachel selbst ist englisch).
- Spieler- und Phantomnamen, alles aus Supabase (Absicht).
- Bilder mit Schrift: `assets/neu/anfuehrer/paul_koffer/stempel/*.png` (angenommen, befördert, erledigt, geschafft,
  gewonnen, leicht, normal, schwer, verfehlt, wahnsinn) – auf Englisch zeichnet `paul_tafel` den Text selbst.
  `assets/neu/menue/logo.png`, `assets/neu/marke/splash.png`: Spieltitel (Eigenname).
- Ton: keine deutschen Sprachaufnahmen bekannt; `assets/ton/funkspruch.ogg` nicht angehört.
- Außerhalb des Spiels: `web/shell.html` (Ladetipps `TIPPS` aus `werkzeuge/marke_bauen.gd`, Canvas-/Noscript-Meldungen,
  „wird gestartet …“), `web/manifest.json` (Beschreibung), `td-web`, README/LIESMICH.

## Grenzfälle (Glossar, umentscheidbar)
| Deutsch | Englisch | Hinweis |
|---|---|---|
| Befehl 24 | Order 24 | Titel mit Bedeutung |
| Erdwall / Wall / Mauer | Wall | ein Wort für alle |
| Stellung | Post | Kachelbreite |
| Patt | Draw | einheitlich (B9 hatte Stalemate) |
| Panzerung | Armor (Gegnerwert) / Wall Armor (Bau) | Kontext `gegner` |
| Takt (MG-Ausbau) | Rate | „Beat“ wirkte fremd; Quote → Rate (B3) ebenfalls |
| Rangliste | Leaderboard; enger Tafeltitel RANKING | |
| Bilanz | Summary; Kachel RECORD | |
| Verbund | Link / Linked | je nach Stelle |
| Stufe | Lv (Brakk) · Tier/T (Ring, Turm) | „Wurf W%d“ darum → „Throw %d“ |

## Neue Begriffe (Auswahl; volle Listen in den Blockberichten B3, B4, B6, B7, B8, B9)
| Deutsch | Englisch | Deutsch | Englisch |
|---|---|---|---|
| Gelände Fels/Sumpf/Anhöhe/Wald | Rock/Bog/Hill/Woods | Lafette | Mount |
| Besatzung | Crew | Späher | Scout |
| Lichtterminal / -säule / -anker | Light Terminal / Pillar / Anchor | Ladestrahl | Charged Beam |
| Zeitlupe | Slow-Mo | Doppelsprung | Double Jump |
| Holotor | Hologate | Überladen (Brakk) / Überladung | Overcharge / Overload |
| Hauptgefreiter / Korporal | Lance Corporal / Corporal | DEGRADIERT | DEMOTED |
| Jagdanker | Hunt Anchor | Szenario-Bauer | Scenario Builder |
| Strang (Paul) | Saga | Leicht … Wahnsinn | Easy … Insane |
| Sparfuchs | Penny Pincher | Leben einer Figur | HP |

## Layout-Punkte (nicht sprachbedingt oder Deutsch gleich lang; nichts geändert)
- B2: Themen-Satz des gesperrten Paul läuft in „locked“; Untertitel einiger Übersichtskacheln stoßen an Preis/Stufe.
- B6: Strang-Banner – Büroklammer über „1/3“; manche deutsche Kartentexte zu lang.
- Startmenü im Fenster: Hinweis „[F11] …“ liegt über einem Knopf mit ↗ (nur im Fenstermodus).
- Editor-Statuszeile schneidet lange Werkzeugbeschreibungen ab; „Spielbar“-Leiste verdeckt untere Knöpfe.
- Einblendungen (Erfolgstafel, Funkbox) überdecken kurz Banner und Hinweise; „1 Truppen“/„1 troops“ ohne Einzahl.
- Handy: PliPlop- und Sonde-7-Elite-Menü reichen über die Schnellleiste; viele Kleintexte sehr klein.
- Schon vorher rot, ohne Sprachbezug: `elitetest`, `elitewellentest`, `szenariobauertest` (4), `musiktest`, `tontest`,
  `neuzeichnentest`, `werkzeuge/replay.gd` (Parse-Fehler).

## Pauls Prüfliste
- **Umschalten:** Startmenü → Einstellungen → „Sprache“/„Language“ (nur im Debug-Build, also im Editor; im Web erst mit
  `Werte.SPRACHWAHL_FREI`). Ohne gespeicherte Wahl folgt das Spiel der Windows-Sprache – bei en-US startet es im Editor
  englisch. Für Testläufe: Umgebungsvariable `TD_SPRACHE=de` oder `en`.
- **Ansehen:** Startmenü und Einstellungen · Normalmodus mit Tutorial bis Runde 3, Fabrik- und Turmmenü, Rundenabrechnung ·
  Brakk Classic mit Lichtterminal-Hilfe und Siegtafel · Befehl 24 bis zur Endtafel (Höhepunkte, Elitenliste) ·
  Hangar/Nemesis-Karten · ein Phantom-Angriff mit Ergebnis · Paul als Anführer (Laden, Aufträge, Strang) · Szenario-Bauer.
- **Achten auf:** deutsche Reste, abgeschnittene Knöpfe, Wortwitz bei Paul („Witz vor Wort“), ob Draw/Rate/Wall Armor passen.
- Godot-Editor lange offen? Nach dem Zusammenführen einmal „Project → Reload Current Project“, sonst markiert er
  `Sprache.t(…)` rot (neue Klasse noch nicht bekannt).
