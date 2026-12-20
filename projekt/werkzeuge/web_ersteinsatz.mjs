// Erst-Einsatz-Test im Browser: je Held × Sicht × Szene eine frische Seite (frisches Browserprofil, echte Grafikkarte),
// das Spiel löst nach dem Ladebild jede Aktion einmal aus (scripts/web_ablauf.gd, ?ablauf). Je Aktion: längstes Bild
// und Zahl der linkProgram-Aufrufe (= Shader-Übersetzungen), dazu Textur-Uploads und Puffer. Bestanden: nach dem
// Ladebild 0 linkProgram und kein Bild über 33 ms.
//
//   node werkzeuge/web_ersteinsatz.mjs --dir <Web-Export> [--faelle "brakk ego brakktut,paul schulter brakk"] [--aus ergebnis.json]
//   node werkzeuge/web_ersteinsatz.mjs --url https://…/spiel/ …          (fremde Seite, z. B. Live – braucht ?ablauf im Spiel)
// Playwright: `npm i playwright-core` in einem Ordner AUSSERHALB des Projekts (Godot liest sonst node_modules ein),
// dann PLAYWRIGHT=<Ordner>/node_modules/playwright-core. Benutzt das installierte Google Chrome (Kanal "chrome").
// Das Fenster geht auf den rechten Bildschirm (--x, Standard 1920), Paul spielt nebenbei.
// --headless: ohne Fenster und ohne Ton.
// --groesse 1920x1080: Fenstergröße (Standard 1280x720).
// --bilder <ordner>: je Schritt ein Bildschirmfoto (Bildvergleich vorher/nachher; Zeiten dann nicht werten).
import { createServer } from "node:http";
import { readFile, stat, mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join, extname } from "node:path";
import { createRequire } from "node:module";

const arg = (name, vor) => {
	const i = process.argv.indexOf("--" + name);
	return i > 0 ? process.argv[i + 1] : vor;
};
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || "playwright-core");

// Bildabstand aus requestAnimationFrame: bei 60 Hz in Stufen von 16,7 ms – 33,3 ms ist ein ausgelassenes Bild und zählt noch
// als bestanden (Grenze + 1 ms), alles darüber nicht.
const GRENZE_MS = 33;
const ALLE = [
	"brakk ego brakktut", "brakk schulter brakktut", "sonde7 ego brakktut", "irrtuermer ego brakktut", "paul schulter brakktut",
	"brakk ego brakk", "brakk schulter brakk", "sonde7 ego brakk", "sonde7 schulter brakk", "irrtuermer ego brakk",
	"irrtuermer schulter brakk", "paul schulter brakk", "brakk ego befehl24", "brakk schulter befehl24",
	"scharf ego bossarena", "gunner ego bossarena", "plasma schulter bossarena", "sonde ego bossarena",
	"brakk hd normal", "sonde7 hd normal", "irrtuermer hd normal", "paul hd normal", "brakk neu normal",
];
const faelle = (arg("faelle", "") || ALLE.join(",")).split(",").map((f) => f.trim()).filter(Boolean);
const aus = arg("aus", "");
const xpos = arg("x", "1920");
const [breite, hoehe] = arg("groesse", "1280x720").split("x").map(Number);

// ------------------------------------------------------------------ Seite ausliefern (COOP/COEP wie im Netz)
let basis = arg("url", "");
let server = null;
if (!basis) {
	const dir = arg("dir", "");
	if (!dir) throw new Error("--dir <Web-Export> oder --url angeben");
	const typen = { ".html": "text/html", ".js": "application/javascript", ".wasm": "application/wasm", ".pck": "application/octet-stream", ".png": "image/png" };
	server = createServer(async (req, res) => {
		const pfad = join(dir, decodeURIComponent(new URL(req.url, "http://x").pathname).replace(/^\/+/, "") || "index.html");
		try {
			await stat(pfad);
			res.writeHead(200, { "Content-Type": typen[extname(pfad)] || "application/octet-stream",
				"Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp", "Cache-Control": "no-store" });
			res.end(await readFile(pfad));
		} catch { res.writeHead(404); res.end(); }
	});
	await new Promise((ok) => server.listen(0, "127.0.0.1", ok));
	basis = `http://127.0.0.1:${server.address().port}/index.html`;
}

// ------------------------------------------------------------------ Mitschnitt in der Seite
const MITSCHNITT = () => {
	const m = (window.tdMit = { bilder: [], gl: [] });
	let letzt = 0;
	const takt = (t) => { if (letzt) m.bilder.push([t, t - letzt]); letzt = t; requestAnimationFrame(takt); };
	requestAnimationFrame(takt);
	const hake = (proto, name) => {
		const alt = proto[name];
		proto[name] = function (...a) {
			const t0 = performance.now();
			const r = alt.apply(this, a);
			m.gl.push([name, t0, performance.now() - t0]);
			return r;
		};
	};
	// Welche Shader: Quelltext je Shader, je Programm die angehängten (für --quellen)
	m.quelle = new WeakMap(); m.prog = new WeakMap(); m.links = [];
	const P = WebGL2RenderingContext.prototype;
	const ss = P.shaderSource; P.shaderSource = function (sh, src) { m.quelle.set(sh, src); return ss.call(this, sh, src); };
	const at = P.attachShader; P.attachShader = function (pr, sh) { (m.prog.get(pr) || m.prog.set(pr, []).get(pr)).push(sh); return at.call(this, pr, sh); };
	const lp = P.linkProgram; P.linkProgram = function (pr) { m.links.push([performance.now(), (m.prog.get(pr) || []).map((s) => m.quelle.get(s) || "")]); return lp.call(this, pr); };
	for (const p of [WebGL2RenderingContext.prototype, WebGLRenderingContext.prototype])
		for (const n of ["linkProgram", "compileShader", "texImage2D", "texImage3D", "texStorage2D", "bufferData"]) if (p[n]) hake(p, n);
};

function werten(mit, ablauf) {
	const bereit = ablauf.find((e) => e.art === "bereit");
	const start = ablauf.find((e) => e.art === "start");
	const schritte = [];
	for (const a of ablauf.filter((e) => e.art === "anfang")) {
		const e = ablauf.find((x) => x.art === "ende" && x.n === a.n && x.t >= a.t);
		const bis = e ? e.t : a.t + 2000;
		const bild = mit.bilder.filter(([t]) => t >= a.t && t <= bis + 100).reduce((m, [, d]) => Math.max(m, d), 0);
		const gl = mit.gl.filter(([, t]) => t >= a.t && t <= bis + 100);
		const zahl = (n) => gl.filter((g) => g[0] === n).length;
		const dauer = (n) => gl.filter((g) => g[0] === n).reduce((s, g) => s + g[2], 0);
		const alle = mit.bilder.filter(([t]) => t >= a.t && t <= bis);
		schritte.push({ n: a.n, ms: Math.round(bild), roh: bild, mittel: alle.length ? +(alle.reduce((m, [, d]) => m + d, 0) / alle.length).toFixed(1) : 0, link: zahl("linkProgram"), link_ms: Math.round(dauer("linkProgram")),
			tex: zahl("texImage2D") + zahl("texImage3D") + zahl("texStorage2D"), tex_ms: Math.round(dauer("texImage2D") + dauer("texImage3D")),
			buf: zahl("bufferData"), nachweis: e ? e.nachweis : null, neu: e && e.neu && e.neu.length ? e.neu : undefined });
	}
	const nach = bereit ? mit.gl.filter(([n, t]) => n === "linkProgram" && t >= bereit.t).length : -1;
	const fertig = ablauf.find((e) => e.art === "fertig");
	const phasen = {};
	for (const e of ablauf.filter((x) => x.art === "phase" || x.art === "bereit")) phasen[e.n] = start ? +((e.t - start.t) / 1000).toFixed(1) : null;
	return { sparen: fertig ? fertig.sparen : null, phasen, bereit: bereit ? { fehlen: bereit.fehlen, gewaermt: bereit.gewaermt, jetzt: bereit.jetzt, kamera: bereit.kamera } : null, einstieg_s: bereit && start ? +((bereit.t - start.t) / 1000).toFixed(1) : null, link_nach_ladebild: nach, schritte };
}

// ------------------------------------------------------------------ Lauf
const ergebnis = {};
let fehl = 0;
for (const fall of faelle) {
	const [held, sicht, szene] = fall.split(" ");
	const profil = await mkdtemp(join(tmpdir(), "td_web_"));
	const ctx = await chromium.launchPersistentContext(profil, {
		channel: "chrome", headless: process.argv.includes("--headless"), viewport: { width: breite, height: hoehe },
		args: [...(process.argv.includes("--headless") ? ["--mute-audio"] : []), `--window-position=${xpos},0`, "--autoplay-policy=no-user-gesture-required", "--ignore-gpu-blocklist", "--disable-background-timer-throttling",
			"--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows"],
	});
	const seite = ctx.pages()[0] || (await ctx.newPage());
	await seite.addInitScript(MITSCHNITT);
	// Szene „normal“ (Helden im Normalmodus, web_ablauf_helden.gd): statt der Sicht steht die Grafik (hd oder neu)
	const url = `${basis}?mess=${szene}&held=${held}&ablauf${sicht === "schulter" ? "=schulter" : ""}${szene === "normal" ? "&ansicht=" + sicht : ""}`;
	const t0 = Date.now();
	let r;
	try {
		await seite.goto(url);
		const bilder = arg("bilder", "");
		if (bilder) {
			// Bildvergleich: je Schritt ein Foto 0,35 s nach dem Anfang (verfälscht die Zeiten – nur für Bilder)
			const gesehen = new Set();
			const ende = Date.now() + 200000;
			while (Date.now() < ende) {
				const ab = (await seite.evaluate(() => window.tdAblauf || [])) || [];
				if (ab.some((e) => e.art === "fertig")) break;
				for (const e of ab.filter((x) => (x.art === "anfang" || x.art === "phase") && !gesehen.has(x.n))) {
					gesehen.add(e.n);
					await seite.waitForTimeout(e.art === "phase" ? 0 : 350);   // Abschnitte des Einstiegs sofort (Trockenlauf unsichtbar?)
					await seite.screenshot({ path: join(bilder, `${fall.replace(/ /g, "_")}_${String(gesehen.size).padStart(2, "0")}_${e.n.replace(/[^\wäöü]+/gi, "_")}.png`) });
				}
				// zwischen Ego-Sicht und Landung (Vorwärmen, Trockenlauf): alle 1,5 s ein Foto – es darf nur Schwarz/Ladebild zeigen
				if (ab.some((x) => x.n === "ego da") && !ab.some((x) => x.n === "landung vorbei") && Date.now() - (globalThis._ladeFoto || 0) > 1500) {
					globalThis._ladeFoto = Date.now();
					globalThis._ladeNr = (globalThis._ladeNr || 0) + 1;
					await seite.screenshot({ path: join(bilder, `${fall.replace(/ /g, "_")}_lade_${String(globalThis._ladeNr).padStart(2, "0")}.png`) });
				}
				await seite.waitForTimeout(100);
			}
		}
		await seite.waitForFunction(() => (window.tdAblauf || []).some((e) => e.art === "fertig"), null, { timeout: 260000, polling: 1000 });
		const [mit, ablauf, gpu] = await seite.evaluate(() => {
			const gl = document.createElement("canvas").getContext("webgl2");
			const ext = gl && gl.getExtension("WEBGL_debug_renderer_info");
			const m = window.tdMit, bereit = (window.tdAblauf || []).find((e) => e.art === "bereit");
			const links = m.links.map(([t, q]) => [t, q, bereit && t >= bereit.t]);
			return [{ bilder: m.bilder, gl: m.gl, links }, window.tdAblauf, ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : "?"];
		});
		r = werten(mit, ablauf);
		r.texte = ablauf.filter((e) => e.art === "text").map((e) => `${e.n}: ${e.text}`);
		r.gpu = gpu;
		if (arg("quellen", "")) {
			// je Übersetzung nach dem Ladebild: Zeitpunkt, Schritt, Quelltexte (Vertex + Fragment)
			const schritt = (t) => (ablauf.filter((e) => e.art === "anfang" && e.t <= t).pop() || { n: "?" }).n;
			await writeFile(join(arg("quellen"), `${fall.replace(/ /g, "_")}.json`), JSON.stringify(mit.links.map(([t, q, nach]) => ({ t, schritt: nach ? schritt(t) : "vorher", q })), null, 1));
		}
	} catch (e) {
		r = { fehler: String(e).split("\n")[0], ablauf: await seite.evaluate(() => window.tdAblauf).catch(() => null) };
		if (arg("quellen", "")) await seite.screenshot({ path: join(arg("quellen"), `${fall.replace(/ /g, "_")}_haengt.png`) }).catch(() => {});
	}
	r.gesamt_s = Math.round((Date.now() - t0) / 1000);
	await ctx.close();
	await rm(profil, { recursive: true, force: true }).catch(() => {});
	const zuviel = (r.schritte || []).filter((s) => s.roh > GRENZE_MS + 1 || s.link > 0);
	const ok = !r.fehler && r.link_nach_ladebild === 0 && zuviel.length === 0;
	if (!ok) fehl++;
	ergebnis[fall] = r;
	console.log(`${ok ? "OK  " : "FEHL"} ${fall}: Einstieg ${r.einstieg_s} s, linkProgram nach Ladebild ${r.link_nach_ladebild}${r.sparen ? " (Sparstufe an)" : ""}${r.fehler ? " – " + r.fehler : ""}`);
	if (r.phasen) console.log("     Einstieg (s ab Spielstart): " + Object.entries(r.phasen).map(([k, v]) => `${k} ${v}`).join(" · "));
	if (r.texte && r.texte.length) console.log("     Meldungen: " + r.texte.join(" | "));
	for (const s of r.schritte || [])
		console.log(`     ${s.roh > GRENZE_MS + 1 || s.link ? "!" : " "} ${s.n.padEnd(28)} ${String(s.ms).padStart(4)} ms  link ${s.link} (${s.link_ms} ms)  tex ${s.tex} (${s.tex_ms} ms)  buf ${s.buf}  ${JSON.stringify(s.nachweis)}${s.neu ? "  NEU " + s.neu.join(" ; ") : ""}`);
}
if (aus) await writeFile(aus, JSON.stringify(ergebnis, null, "\t"));
if (server) server.close();
console.log(fehl === 0 ? `WEB ERSTEINSATZ OK (${faelle.length} Fälle)` : `WEB ERSTEINSATZ FEHL (${fehl} von ${faelle.length})`);
process.exit(fehl === 0 ? 0 : 1);
