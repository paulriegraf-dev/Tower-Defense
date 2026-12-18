# Englisch – Zuteilung der Dateien (Stand 10.12.2026)

Jede Datei unter `scripts/` gehört genau einem Block (Fahrplan Abschnitt 7). Ein Block ändert nur seine Dateien,
seine PO-Datei `sprache/en/<po>`, seine Stationen `werkzeuge/sprache/stationen/<block>_*.gd`, seine Referenzen
und seinen Bericht `sprache/berichte/<block>.md`. Pfade ohne Ordner meinen `scripts/`.

Beim Start (10.12.) arbeitete keine fremde Sitzung offen an Dateien unter `scripts/`; als „später“ ist daher
nichts markiert. Die offene fremde Änderung an `project.godot` bleibt unberührt.

B1 (Grundgerüst, zuerst und allein) ändert zusätzlich: neu `sprache.gd`, in `werte.gd` nur den Sprach-Anschluss,
in `startmenue.gd` nur den Eintrag „Sprache“, `sprache/en/gemeinsam.po`, `werkzeuge/sprache/`, `CLAUDE.md`,
`LIESMICH.md`. Danach gehören `werte.gd` B4 und `startmenue.gd` B3; `sprache.gd` bleibt bei B1 (Änderungen
daran nur über den Hauptchat).

## B1 Grundgerüst – `gemeinsam.po`
- `sprache.gd` (neu)

## B2 Übersicht – `uebersicht.po`
- `lexikon.gd`
- `nachschlag.gd`

## B3 Menü und HUD – `menue.po`
- `startmenue.gd`
- `ui/einblendung.gd`
- `ui/end_tafel.gd`
- `ui/formation_vorschau.gd`
- `ui/hud.gd`
- `ui/menue_buehne.gd`
- `ui/modleiste.gd`
- `ui/ui_bewegung.gd`
- `ui/ui_stil.gd`
- `ui/zoomregler.gd`
- `fabrikmenue.gd`
- `schadensliste.gd`
- `touch.gd`
- `sicherer_rand.gd`
- `ladebild.gd`
- `funkfenster.gd`
- `hd_ansicht.gd`
- `marke.gd`
- `tipps.gd`
- `erfolge.gd`
- `sandboxleiste.gd`

## B4 Werte – `werte.po`
- `werte.gd`
- `name` und `beschreibung` in `karten/*.json` (Dateien selbst bleiben unverändert)

## B5 Normalmodus – `normal.po`
- `main.gd`
- `einheit.gd`
- `gegner.gd`
- `karte.gd`
- `zonenbau.gd`
- `turmbild.gd`
- `kommandant.gd`
- `klonmaschine.gd`
- `tutorial.gd`
- `partie_start.gd`
- `turmfeuer.gd`
- `schlussbild.gd`
- `mg_stellung.gd`
- `energieschild.gd`
- `wurf_schleuder.gd`
- `elitewellen.gd`
- `eliteansage.gd`
- `wirtschaft.gd`
- `stufen_v2.gd`
- `stufen_zeichen.gd`
- `effekte.gd`
- `beute_zahlen.gd`
- `labor/bauweise.gd`
- `labor/beobachter.gd`
- `labor/bot_api.gd`
- `labor/kaufplan.gd`
- `labor/labor.gd`
- `labor/nachspiel.gd`
- `labor/reaktionen.gd`
- `labor/stufen.gd`
- `labor/wegbau.gd`

## B6 Anführer – `anfuehrer.po`
- `anfuehrer.gd`
- `paul.gd`
- `paul_tafel.gd`
- `figur_irrtuermer.gd`
- `figur_kit.gd`
- `figur_paul.gd`
- `figur_sonde.gd`
- `auftraege.gd`
- `namhaft.gd`
- `truppenturm.gd`
- `turm_stufe4.gd`

## B7 Brakk-Modus – `brakk.po`
- `ego_cockpit.gd`
- `ego_irrtuermer.gd`
- `ego_kit.gd`
- `ego_modus.gd`
- `ego_sonde.gd`
- `ego_touch.gd`
- `brakk_anzeige.gd`
- `brakk_bossarena.gd`
- `brakk_bosswerte.gd`
- `brakk_brand.gd`
- `brakk_elitebild.gd`
- `brakk_fortschritt.gd`
- `brakk_fx.gd`
- `brakk_gebiete.gd`
- `brakk_geschossbild.gd`
- `brakk_geschosse.gd`
- `brakk_handbild.gd`
- `brakk_hilfe.gd`
- `brakk_holo.gd`
- `brakk_jagdtaktik.gd`
- `brakk_kampfplatz.gd`
- `brakk_kulisse.gd`
- `brakk_landung.gd`
- `brakk_licht.gd`
- `brakk_protokoll.gd`
- `brakk_ringe.gd`
- `brakk_saeule.gd`
- `brakk_saeulenbild.gd`
- `brakk_schildwache.gd`
- `brakk_sicht.gd`
- `brakk_sieg.gd`
- `brakk_symbole.gd`
- `brakk_tutorial.gd`
- `brakk_waffenbild.gd`
- `brakk_wall.gd`
- `brakk_zuflucht.gd`
- `pliplop.gd`
- `pliplop_bild.gd`
- `ring_bilder.gd`
- `ring_synergie.gd`
- `holotor.gd`

## B8 Order 24 und Nemesis – `order24.po`
- `order24.gd`
- `befehl24_beute.gd`
- `befehl24_feindbild.gd`
- `befehl24_objekte.gd`
- `befehl24_ueberlaeufer.gd`
- `befehl24_zange.gd`
- `verrat24.gd`
- `nemesis.gd`
- `nemesis_bodenwelle.gd`
- `nemesis_boss.gd`
- `nemesis_boss_gunner.gd`
- `nemesis_boss_plasma.gd`
- `nemesis_boss_scharf.gd`
- `nemesis_boss_sonde.gd`
- `nemesis_bossbild.gd`
- `nemesis_faehigkeiten.gd`
- `nemesis_gewohnheiten.gd`
- `nemesis_herausforderer.gd`
- `nemesis_klon.gd`
- `nemesis_laserbild.gd`
- `nemesis_lernen.gd`
- `nemesis_look.gd`
- `nemesis_reihenwelle.gd`
- `nemesis_sonde_bild.gd`
- `nemesis_tafeln.gd`
- `hangar.gd`
- `hangar_deko.gd`
- `hangar_schau.gd`
- `hangar_sonde.gd`
- `hangar_tafeln.gd`

## B9 Phantom, Ranked, Editor – `phantom.po`
- `phantom.gd`
- `phantom_partie.gd`
- `online.gd`
- `laufband.gd`
- `profil.gd`
- `ui/elo_anzeige.gd`
- `szenario_editor.gd`

## B10 Abschluss – `rest.po`
- `bodenfeuer.gd`
- `figur.gd`
- `grafik/stapel.gd`
- `grafik/turm_scheiben.gd`
- `hd_kuppel.gd`
- `held_symbole.gd`
- `held_waffenbild.gd`
- `kamera_2d.gd`
- `kuppel_waben.gd`
- `leistung.gd`
- `musik.gd`
- `platzhalter.gd`
- `schatten.gd`
- `ton.gd`
- `truppen_grafik.gd`
- `wand_grafik.gd`
- `zufall.gd`
- alles, was ein Block als „offen“ meldet

## Später (an B10)
- keine
