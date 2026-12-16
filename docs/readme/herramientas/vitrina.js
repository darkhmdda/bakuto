// Monta las capturas de build/readme/ y build/screenshots/ en marcos de
// teléfono con Playwright.
// Salida: build/readme/vitrina.png, mesas.png y nitidez.png (después se pasan
// a WebP).
//
// Uso (desde la raíz del repo, tras capturas_test.dart y las capturas de las
// mesas, que salen de tool/*_shots_test.dart):
//   for t in blackjack slots roulette video_poker scratch holdem chohan baccarat \
//       keno logros; do
//     flutter test tool/${t}_shots_test.dart; done
//   python3 -I docs/readme/herramientas/zoom.py
//   node docs/readme/herramientas/vitrina.js
//   python3 -I docs/readme/herramientas/webp.py
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '../../..');
const build = path.join(root, 'build/readme');
const shots = path.join(root, 'build/screenshots');
const font = path.join(root, 'assets/fonts/Silkscreen-Regular.ttf');

const css = `
@font-face { font-family: Silk; src: url('file://${font}'); }
* { box-sizing: border-box; margin: 0; }
body {
  width: 1600px; height: 900px; overflow: hidden; position: relative;
  font-family: Silk, monospace; color: #F2E6CF;
  background:
    radial-gradient(600px 420px at 18% 30%, rgba(255,79,163,.28), transparent 70%),
    radial-gradient(640px 460px at 85% 70%, rgba(79,227,255,.22), transparent 70%),
    radial-gradient(500px 360px at 50% 105%, rgba(232,178,58,.25), transparent 70%),
    linear-gradient(180deg, #0B0A14 0%, #161530 60%, #26234A 100%);
}
.stars { position: absolute; inset: 0; }
.stars i { position: absolute; width: 4px; height: 4px; background: #A8A4C0; opacity: .7; }
.phone {
  position: absolute; border-radius: 46px; padding: 14px; background: #0E0D16;
  border: 3px solid #2E2B45;
  box-shadow: 0 40px 80px rgba(0,0,0,.65), 0 0 60px var(--glow), inset 0 0 0 2px #000;
}
.phone img { display: block; width: 100%; height: 100%; border-radius: 34px; }
.phone::before {
  content: ''; position: absolute; top: 24px; left: 50%; width: 14px; height: 14px;
  margin-left: -7px; border-radius: 50%; background: #05040A; z-index: 2;
}
.label { position: absolute; font-size: 20px; letter-spacing: 2px; text-align: center; }
.title { position: absolute; left: 0; right: 0; text-align: center; letter-spacing: 4px; }
`;

function stars(n, seed, h = 900) {
  let s = seed;
  const r = () => ((s = (s * 9301 + 49297) % 233280) / 233280);
  return Array.from({ length: n }, () =>
    `<i style="left:${Math.floor(r() * 1600)}px;top:${Math.floor(r() * h)}px"></i>`).join('');
}

function phone({ img, x, y, w, rot = 0, glow = 'rgba(255,79,163,.45)', z = 1, dir = build }) {
  const h = Math.round(w * 2400 / 1080);
  return `<div class="phone" style="left:${x}px;top:${y}px;width:${w + 28}px;height:${h + 28}px;
    transform:rotate(${rot}deg);--glow:${glow};z-index:${z}"><img src="file://${dir}/${img}"></div>`;
}

const vitrina = `<style>${css}</style><div class="stars">${stars(60, 7)}</div>
${phone({ img: 'bj_1080x2400_consejo.png', dir: shots, x: 250, y: 150, w: 300, rot: -9, glow: 'rgba(255,79,163,.45)' })}
${phone({ img: 'logros_720x1604_lista.png', dir: shots, x: 1022, y: 150, w: 300, rot: 9, glow: 'rgba(79,227,255,.45)' })}
${phone({ img: 'vestibulo.png', x: 605, y: 70, w: 350, rot: 0, glow: 'rgba(232,178,58,.55)', z: 3 })}`;

// Las nueve mesas en dos filas (5 + 4), cada una con su nombre debajo.
const mesasLista = [
  ['bj_1080x2400_consejo.png', 'BLACKJACK', 'rgba(255,79,163,.40)'],
  ['slots_1080x2400_5_premio.png', 'TRAGAPERRAS', 'rgba(232,178,58,.45)'],
  ['roulette_1080x2400_resultado.png', 'RULETA', 'rgba(79,227,255,.40)'],
  ['vp_1080x2400_entrenador.png', 'VÍDEO PÓKER', 'rgba(255,79,163,.40)'],
  ['rasca_1080x2400_premio.png', 'RASCA Y GANA', 'rgba(232,178,58,.45)'],
  ['holdem_1080x2400_flop.png', "HOLD'EM", 'rgba(79,227,255,.40)'],
  ['chohan_1080x2400_gana.png', 'CHO-HAN', 'rgba(255,79,163,.40)'],
  ['baccarat_1080x2400_resultado.png', 'BACCARAT', 'rgba(232,178,58,.45)'],
  ['keno_1080x2400_resultado.png', 'KENO', 'rgba(79,227,255,.40)'],
];
const mw = 200, gap = 40, mh = Math.round(mw * 2400 / 1080);
const mesasFila = (lista, y) => {
  const x0 = Math.round((1600 - (lista.length * (mw + 28) + (lista.length - 1) * gap)) / 2);
  return lista.map(([img, name, glow], i) => {
    const x = x0 + i * (mw + 28 + gap);
    return phone({ img, dir: shots, x, y, w: mw, glow }) +
      `<div class="label" style="left:${x - 20}px;width:${mw + 68}px;top:${y + mh + 50}px">${name}</div>`;
  }).join('');
};
const mesas = `<style>${css.replace('height: 900px', 'height: 1300px')}</style><div class="stars">${stars(90, 11, 1300)}</div>
<div class="title" style="top:50px;font-size:40px;color:#FFE08A">LAS MESAS DEL GARITO</div>
${mesasFila(mesasLista.slice(0, 5), 130)}
${mesasFila(mesasLista.slice(5), 130 + mh + 110)}`;

// Mismo vestíbulo en tres resoluciones, con lupa sobre el cartel.
const tel = (img, x, label, sub) => {
  const w = 250;
  const h = Math.round(w * 2400 / 1080);
  return `<div class="phone" style="left:${x}px;top:200px;width:${w + 28}px;height:${h + 28}px;--glow:rgba(79,227,255,.35)">
    <img src="file://${build}/${img}" style="object-fit:cover"></div>
    <div class="label" style="left:${x - 20}px;width:${w + 68}px;top:${200 + h + 50}px">${label}<br>
    <span style="color:#A8A4C0;font-size:16px">${sub}</span></div>`;
};
const nitidez = `<style>${css}</style><div class="stars">${stars(50, 3)}</div>
<div class="title" style="top:50px;font-size:44px;color:#FFE08A">NÍTIDO EN CUALQUIER MÓVIL</div>
<div class="title" style="top:115px;font-size:18px;color:#A8A4C0">ESCALADO ENTERO: CADA PÍXEL DEL JUEGO OCUPA UN CUADRO EXACTO DE LA PANTALLA</div>
${tel('hd.png', 110, '720 × 1604', 'CADA PÍXEL = 3×3')}
${tel('fhd.png', 450, '1080 × 2400', 'CADA PÍXEL = 4×4')}
${tel('qhd.png', 790, '1440 × 3200', 'CADA PÍXEL = 6×6')}
<div style="position:absolute;left:1130px;top:230px;width:400px;height:400px;border-radius:50%;
  overflow:hidden;border:6px solid #E8B23A;box-shadow:0 0 70px rgba(232,178,58,.5),0 30px 60px rgba(0,0,0,.6);
  background:#0B0A14 url('file://${build}/zoom.png') center/cover no-repeat;image-rendering:pixelated"></div>
<div class="label" style="left:1080px;width:500px;top:665px">LUPA ×5 · 1080 × 2400<br>
<span style="color:#A8A4C0;font-size:16px">CADA PÍXEL DEL JUEGO = BLOQUE DE 4×4</span></div>`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1600, height: 900 } });
  for (const [name, html, h] of [['vitrina', vitrina, 900], ['mesas', mesas, 1300], ['nitidez', nitidez, 900]]) {
    await page.setViewportSize({ width: 1600, height: h });
    const file = path.join(build, `_${name}.html`);
    fs.writeFileSync(file, `<!doctype html><html><body>${html}</body></html>`);
    await page.goto('file://' + file);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(300);
    await page.screenshot({ path: path.join(build, `${name}.png`) });
    fs.unlinkSync(file);
    console.log(`${name}.png`);
  }
  await browser.close();
})();
