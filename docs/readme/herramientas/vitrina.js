// Monta las capturas de build/readme/ en marcos de teléfono con Playwright.
// Salida: build/readme/vitrina.png y nitidez.png (después se pasan a WebP).
//
// Uso (desde la raíz del repo, tras capturas_test.dart):
//   python3 -I docs/readme/herramientas/zoom.py
//   node docs/readme/herramientas/vitrina.js
//   python3 -I docs/readme/herramientas/webp.py
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '../../..');
const build = path.join(root, 'build/readme');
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

function stars(n, seed) {
  let s = seed;
  const r = () => ((s = (s * 9301 + 49297) % 233280) / 233280);
  return Array.from({ length: n }, () =>
    `<i style="left:${Math.floor(r() * 1600)}px;top:${Math.floor(r() * 900)}px"></i>`).join('');
}

function phone({ img, x, y, w, rot = 0, glow = 'rgba(255,79,163,.45)', z = 1 }) {
  const h = Math.round(w * 2400 / 1080);
  return `<div class="phone" style="left:${x}px;top:${y}px;width:${w + 28}px;height:${h + 28}px;
    transform:rotate(${rot}deg);--glow:${glow};z-index:${z}"><img src="file://${build}/${img}"></div>`;
}

const vitrina = `<style>${css}</style><div class="stars">${stars(60, 7)}</div>
${phone({ img: 'aviso.png', x: 250, y: 150, w: 300, rot: -9, glow: 'rgba(255,79,163,.45)' })}
${phone({ img: 'ajustes.png', x: 1022, y: 150, w: 300, rot: 9, glow: 'rgba(79,227,255,.45)' })}
${phone({ img: 'vestibulo.png', x: 605, y: 70, w: 350, rot: 0, glow: 'rgba(232,178,58,.55)', z: 3 })}`;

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
  for (const [name, html] of [['vitrina', vitrina], ['nitidez', nitidez]]) {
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
