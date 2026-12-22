/**
 * Telas cruas (936x1680) para os prints das lojas, jogando de verdade o build
 * de demonstração. Depois, `python tool/loja/montar.py` põe as legendas.
 *
 *   flutter build web --release --no-web-resources-cdn --dart-define=CAPI_DEMO=true
 *   [ALTURA=846] node tool/loja/capturar.cjs <pasta do playwright-core> <saida> [pt-BR en-US es-ES]
 */
const http = require('http'), fs = require('fs'), path = require('path');
const [pw, saida, ...ids] = process.argv.slice(2);
const { chromium } = require(path.resolve(pw));
const { PNG } = require(path.resolve(pw, 'lib/utilsBundle'));
const raiz = path.resolve(__dirname, '../../build/web');
const tipos = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png' };
const servidor = http.createServer((q, r) => {
  let p = path.join(raiz, decodeURIComponent(q.url.split('?')[0]));
  if (!path.extname(p)) p = path.join(raiz, 'index.html');
  fs.readFile(p, (e, b) => {
    if (e) { r.writeHead(404); return r.end(); }
    r.writeHead(200, { 'content-type': tipos[path.extname(p)] || 'application/octet-stream' });
    r.end(b);
  });
}).listen(0);
// ALTURA=846 captura na proporção do iPhone 6,9" (App Store); 700 é a da Play.
const ALTURA = Number(process.env.ALTURA || 700), APPLE = ALTURA > 800;
const D = 2.4, espera = (ms) => new Promise((f) => setTimeout(f, ms));

// Lê a fruta de cada casa pela cor (r acerola, o caju, g limão, p jabuticaba, w coco).
function le(png, q) {
  const g = [];
  for (let r = 0; r < 8; r++) {
    g.push([]);
    for (let c = 0; c < 7; c++) {
      const h = { r: 0, g: 0, o: 0, p: 0, w: 0 };
      for (let dy = -9; dy <= 13; dy += 2) for (let dx = -13; dx <= 13; dx += 2) {
        const i = (Math.round((q.y + q.p * r + dy) * D) * png.width + Math.round((q.x + q.p * c + dx) * D)) * 4;
        const a = png.data[i], b = png.data[i + 1], z = png.data[i + 2];
        if (a > 205 && b > 205 && z > 200) h.w++;
        else if (a > 170 && b < 70 && z < 80) h.r++;
        else if (a > 200 && b > 90 && b < 190 && z < 90) h.o++;
        else if (b > a + 25 && b > z + 50) h.g++;
        else if (z > b + 25 && a > b + 15 && a < 150) h.p++;
      }
      const e = Object.entries(h).sort((a, b) => b[1] - a[1])[0];
      g[r].push(e[1] > 14 ? e[0] : '?');
    }
  }
  return g;
}
function trio(g, r, c) {
  const t = g[r][c];
  let m = 0;
  for (const [a, b] of [[0, 1], [1, 0]]) {
    let n = 1;
    for (const s of [1, -1]) for (let k = 1; g[r + a * k * s]?.[c + b * k * s] === t; k++) n++;
    if (n >= 3) m += n;
  }
  return m;
}
function melhor(g) {
  const l = [];
  for (let r = 0; r < 8; r++) for (let c = 0; c < 7; c++) for (const [a, b] of [[0, 1], [1, 0]]) {
    const r2 = r + a, c2 = c + b;
    if (r2 > 7 || c2 > 6 || g[r][c] === '?' || g[r2][c2] === '?' || g[r][c] === g[r2][c2]) continue;
    const q = g.map((x) => x.slice());
    [q[r][c], q[r2][c2]] = [q[r2][c2], q[r][c]];
    const v = trio(q, r, c) + trio(q, r2, c2);
    if (v) l.push([v + r * 0.05, r, c, r2, c2]);
  }
  return l.sort((a, b) => b[0] - a[0])[0];
}

const CENAS = {
  menu: { rota: '/#/demo/menu' },
  mapa: { rota: '/#/demo/mapa' },
  vitoria: { rota: '/#/demo/vitoria' },
  colheita: { rota: '/#/demo/mapa', toque: [230, 88] },
  duelo: { rota: '/duelo?s=2026&p=12400' },
  combo: { rota: '/#/demo/fase-5', grade: APPLE ? { x: 44, y: 272, p: 50.4 } : { x: 49, y: 215, p: 48.65 } },
  desafios: { rota: '/#/demo/fase-160', grade: APPLE ? { x: 44, y: 282, p: 50.4 } : { x: 56, y: 232, p: 46.3 } },
};

(async () => {
  const base = `http://localhost:${servidor.address().port}`;
  const nav = await chromium.launch({ args: ['--use-gl=angle', '--enable-gpu', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader'] });
  for (const id of ids.length ? ids : ['pt-BR', 'en-US', 'es-ES']) {
    const pasta = path.join(saida, id);
    fs.mkdirSync(pasta, { recursive: true });
    const roda = async ([nome, c]) => {
      const ctx = await nav.newContext({ viewport: { width: 390, height: ALTURA }, deviceScaleFactor: D, locale: id });
      const p = await ctx.newPage();
      p.on('pageerror', (e) => console.log(id, nome, 'ERRO', e.message.slice(0, 200)));
      await p.goto(base + c.rota);
      await espera(7000);
      const foto = (s) => p.screenshot({ path: path.join(pasta, `${nome}${s}.png`) });
      if (c.toque) { await p.mouse.click(...c.toque); await espera(1500); }
      if (!c.grade) await foto('');
      // A primeira volta só gasta o aviso "Missão concluída!", que cobre a meta.
      else for (let j = -1; j < 3; j++) {
        if (j === 0) {
          await p.goto('about:blank'); // o jogo troca a rota: recarregar abriria o menu
          await p.goto(base + c.rota);
          await espera(7000);
          await foto('-inicio');
        }
        const q = c.grade, m = melhor(le(PNG.sync.read(await p.screenshot()), q));
        if (!m) { console.log(id, nome, j, 'sem jogada'); break; }
        const [, r, k, r2, k2] = m;
        await p.mouse.move(q.x + q.p * k, q.y + q.p * r);
        await p.mouse.down();
        await p.mouse.move(q.x + q.p * k2, q.y + q.p * r2, { steps: 4 });
        await p.mouse.up();
        if (j < 0) { await espera(4000); continue; }
        for (let n = 0; n < 16; n++) await foto(`-${j}-${String(n).padStart(2, '0')}`);
        await espera(1200);
      }
      await ctx.close();
    };
    const so = process.env.CENAS?.split(','); // CENAS=combo,desafios refaz só essas
    const t = Object.entries(CENAS).filter(([n]) => !so || so.includes(n));
    await Promise.all(t.filter(([, c]) => !c.grade).map(roda));
    // Uma por vez: em paralelo os quadros saem espaçados e perdem o combo.
    for (const x of t.filter(([, c]) => c.grade)) await roda(x);
  }
  await nav.close();
  servidor.close();
})();
