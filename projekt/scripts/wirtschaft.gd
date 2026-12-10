class_name Wirtschaft
extends Node
## Wirtschaft des Spiels (Knoten-Umbau, vorher in main.gd): Zinsen, Beute und Prämien, Rundenabrechnung, Nachschub.
## Regeln unverändert. Kindknoten von main.gd (`spiel.wirtschaft`). Die Kontostände (budget, beute, zins_runde,
## runde_geld, beute_zahlen, freie_waelle, freie_stellungen) bleiben in main, weil HUD, Labor, Paul, Tests und
## andere Modi sie lesen; Funktionen, die andere Dateien über `spiel.` aufrufen, leitet main hierher weiter.

const KAMPF := 1   # wie main.gd Phase.KAMPF

var spiel: Node


func richte_ein(s: Node) -> void:
	spiel = s


# ------------------------------------------------------------ Zinsen (Economy-Modelle können sie ändern)

func _eigene_checkpoints() -> int:
	var karte: Karte = spiel.karte
	return karte.checkpoints.size() - karte.cp_feind.count(true)


## Was gezahlt würde, endete die Runde jetzt mit diesem Budget (Anzeige im HUD). Eine Leck-Sperre zählt erst, wenn in
## der laufenden Welle schon ein Leben weg ist.
func zins_jetzt() -> int:
	var karte: Karte = spiel.karte
	var budget: int = spiel.budget
	var welle: int = spiel.welle
	var leben: int = spiel.leben
	var leben_vorher: int = spiel._leben_vor_runde
	var im_kampf: bool = spiel.phase == KAMPF
	return Werte.zins_ende(budget, welle, im_kampf and leben < leben_vorher, _eigene_checkpoints(), karte.checkpoints.size())


## Tipp über Budget/Zinsen – wie viel, nach welchem Satz, was sie kostet.
func zins_erklaerung() -> String:
	var budget: int = spiel.budget
	var welle: int = spiel.welle
	var z := zins_jetzt()
	var satz := roundi(100.0 * float(Werte.zinsen(budget, welle)) / maxf(1.0, float(budget)))
	var t := tr("Am Ende jeder überstandenen Runde gibt es Zinsen auf dein Budget: jetzt +%d (etwa %d %%).") % [z, satz]
	if Werte.ZINS_LECK_SPERRE:
		t += " " + tr("Kommt ein Gegner durch, fallen die Zinsen dieser Runde weg.")
	if Werte.ZINS_CP_FAKTOR:
		t += " " + tr("Verlorene Checkpoints kürzen sie anteilig.")
	if Werte.anfuehrer == "paul":
		t += " " + tr("Bei Paul steigt der Satz mit dem Konto.")
	else:
		t += " " + tr("Mehr Budget, mehr Zinsen – bis zum Deckel.")
	return t


## Zinsen am Rundenende; spiel.zins_runde merkt, woraus sie entstanden.
func _rechne_zinsen() -> int:
	var karte: Karte = spiel.karte
	var budget: int = spiel.budget
	var welle: int = spiel.welle
	var leben: int = spiel.leben
	var leben_vorher: int = spiel._leben_vor_runde
	var leck := leben < leben_vorher
	var zins := Werte.zins_ende(budget, welle, leck, _eigene_checkpoints(), karte.checkpoints.size())
	spiel.zins_runde = {"zins": zins, "leck": leck and Werte.ZINS_LECK_SPERRE, "eigene": _eigene_checkpoints(), "alle": karte.checkpoints.size()}
	return zins


## Die gesammelte Beute aufs Konto (mit Abzug für verlorene Leben dieser Runde) – die erste Buchung am
## Rundenende, noch vor den Zinsen. {} = ohne PRAEMIE_AM_ENDE.
func _zahle_beute() -> Dictionary:
	if not Werte.PRAEMIE_AM_ENDE:
		return {}
	var leben: int = spiel.leben
	var leben_vorher: int = spiel._leben_vor_runde
	var gesammelt: int = spiel.beute
	var verloren := maxi(0, leben_vorher - leben)
	var a := Werte.beute_abrechnung(gesammelt, verloren)
	spiel.beute = 0
	spiel.budget += int(a["zahlt"])
	var geld: Dictionary = spiel.runde_geld
	geld["beute"] = int(a["zahlt"])
	geld["beute_abzug"] = int(a["abzug"])
	a["verloren"] = verloren
	return a


## Nach Zinsen und Rundenwert festhalten, was gebucht wurde (Meldung und Labor).
func _merke_abrechnung(beute_teil: Dictionary, rundenwert: int) -> void:
	var geld: Dictionary = spiel.runde_geld
	var abrechnung: Dictionary = spiel.zins_runde
	geld["rundenwert"] = rundenwert
	if not beute_teil.is_empty() and not abrechnung.is_empty():
		abrechnung.merge({"rundenwert": rundenwert, "beute": beute_teil["zahlt"], "beute_abzug": beute_teil["abzug"],
			"prozent": beute_teil["prozent"], "verloren": beute_teil["verloren"]}, true)


## Prämie eines besiegten Gegners – sofort gutgeschrieben oder (PRAEMIE_AM_ENDE) als Beute gesammelt.
## Im Gegenangriff immer sofort.
func _praemie_gutschreiben(betrag: int, wo: Vector2) -> void:
	var endkampf: bool = spiel.endkampf
	if Werte.PRAEMIE_AM_ENDE and not endkampf:
		spiel.beute += betrag
		if betrag > 0:
			var zahlen: BeuteZahlen = spiel.beute_zahlen
			if zahlen == null:
				zahlen = BeuteZahlen.new()
				spiel.beute_zahlen = zahlen
				zahlen.richte_ein(spiel)
			zahlen.zeige(wo, betrag)
		return
	spiel.budget += betrag
	var geld: Dictionary = spiel.runde_geld
	geld["beute"] = int(geld["beute"]) + betrag


## „Beute bis …“ – die Prämien aller Gegner einer Welle samt Würfen, ohne die Drohnen, die erst entstehen.
func beute_hoechstens(w: Dictionary) -> int:
	var summe := 0
	for g: Dictionary in w.get("gruppen", []):
		var je_gegner: int = spiel.einkommen(Werte.praemie(int(Werte.gegner_daten(str(g["typ"]))["praemie"])))
		summe += int(g["anzahl"]) * je_gegner
	return summe


## Meldung zum Rundenende – nur mit neuen Zinsregeln eines Modells, sonst "".
func zins_meldung() -> String:
	var abrechnung: Dictionary = spiel.zins_runde
	if abrechnung.is_empty():
		return ""
	if Werte.PRAEMIE_AM_ENDE and abrechnung.has("rundenwert"):
		var text: String = tr("Beute %d") % abrechnung["beute"]   # in der Reihenfolge der Buchung
		if int(abrechnung["prozent"]) > 0:
			text += tr(" (−%d %%: %d Leben)") % [abrechnung["prozent"], abrechnung["verloren"]]
		text += " · " + (tr("Zinsen 0 – Leck") if abrechnung["leck"] else tr("Zinsen %d (Checkpoints %d/%d)") % [abrechnung["zins"], abrechnung["eigene"], abrechnung["alle"]])
		return text + tr(" · Rundenwert %d") % abrechnung["rundenwert"]
	if not Werte.zins_regeln_neu():
		return ""
	if abrechnung["leck"]:
		return tr("Zinsen 0 – Leck in dieser Runde")
	return tr("Zinsen %d · Checkpoints %d/%d") % [abrechnung["zins"], abrechnung["eigene"], abrechnung["alle"]]


# ------------------------------------------------------------ Nachschub (Balance-Labor, Economy-Modelle)

## Nachschub zu Beginn jeder Bauphase ab Runde WAELLE_AB_WELLE – nur, wenn ein Modell ihn einschaltet (Standard: aus).
## Der Brakk-Mode behält seine eigene Regel (brakk_fortschritt.gd), Phantom-Angriff und Tutorial bleiben, wie sie
## sind; Sandbox und Phantom-Verteidigung gelten wie das normale Spiel.
func _nachschub_an() -> bool:
	var brakk_modus: bool = spiel.brakk_modus
	var phantom_modus: String = spiel.phantom_modus
	var herausforderung: String = spiel.herausforderung
	return (Werte.NACHSCHUB_WAELLE > 0 or Werte.nachschub_stellungen() > 0) and not brakk_modus and phantom_modus != "angriff" \
			and not (spiel.tutorial != null and is_instance_valid(spiel.tutorial)) and herausforderung in ["", "doppelt", "elitewellen"]


func _nachschub() -> void:
	var welle: int = spiel.welle
	if not _nachschub_an() or welle < Werte.WAELLE_AB_WELLE:
		return
	if Werte.NACHSCHUB_WAELLE_VERFALLEN and welle > Werte.WAELLE_AB_WELLE:   # in der ersten Runde bleibt ein Startpaket stehen
		spiel.freie_waelle = 0
	spiel.freie_waelle += Werte.nachschub_waelle()   # je Anführer (Irrtürmer 7)
	var stellungen := Werte.nachschub_stellungen()   # je Anführer (Sonde 7: 0)
	spiel.freie_stellungen += stellungen   # angespart, dürfen leer stehen
	if stellungen > 0:
		spiel.melde(tr("Nachschub: %d Erdwälle · %d Stellung") % [Werte.nachschub_waelle(), stellungen], 5.0)
	else:
		spiel.melde(tr("Nachschub: %d Erdwälle") % Werte.nachschub_waelle(), 5.0)
