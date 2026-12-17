import glob, io, json, re, sys
# Erfüllungsquoten je Seltenheit aus paul_statistik.jsonl (Auftragsbot, werkzeuge/auftragsbot.gd).
# Aufruf: python werkzeuge/auftragsquote.py <Ordner mit appdata*/> scripts/auftraege.gd
ordner, quelle = sys.argv[1], sys.argv[2]
src = io.open(quelle, encoding='utf-8').read()
bed = {}
for m in re.finditer(r'\{"id": "([a-z_0-9]+)".*?"bed": \[(.*?)\]\],', src):
    bed[m.group(1)] = re.findall(r'\["([a-z_]+(?::[a-z_{}]+)?)"', m.group(2))
BAU = ("bau:", "anzahl:", "abriss:", "upgrade", "stufe:", "besetzt", "ausgaben", "budget", "weg")
def art(i):
    z = bed.get(i, [])
    if z and all(any(c.startswith(p) for p in BAU) for c in z):
        return "bau"   # nur Ziele, die der Bot verfolgt
    if any(c.startswith(("form:", "turmtausch", "kills_ort", "paul_da")) for c in z):
        return "nicht"  # Ziele, die der Bot nicht angeht
    return "welle"     # Kills, Leben, Checkpoints (entscheidet die Welle)
z = {}
for f in glob.glob(ordner + "/appdata*/Godot/app_userdata/*/paul_statistik.jsonl"):
    for l in io.open(f, encoding='utf-8'):
        d = json.loads(l)
        for k in ("erfuellt", "verfehlt"):
            for e in d[k]:
                i, st = e.rsplit(":", 1)
                for g in ("alle", art(i)):
                    t = z.setdefault((g, int(st)), [0, 0])
                    t[0 if k == "erfuellt" else 1] += 1
namen = ["Leicht", "Normal", "Schwer", "Wahnsinn"]
ziel = [85, 60, 35, 15]
print("| Gruppe | " + " | ".join(f"{n} (Ziel {q} %)" for n, q in zip(namen, ziel)) + " |")
print("|---|" + "---|" * 4)
for g, gn in (("alle", "alle Akten"), ("bau", "nur Bau-Ziele"), ("welle", "mit Welle (Kills/Leben/CP)"), ("nicht", "Formation/Ort/Turmtausch")):
    zellen = []
    for st in range(4):
        e, v = z.get((g, st), [0, 0])
        zellen.append(f"{round(100 * e / (e + v))} % ({e}/{e + v})" if e + v else "–")
    print(f"| {gn} | " + " | ".join(zellen) + " |")
