const fs = require('fs');
const html = fs.readFileSync(require('path').join(__dirname, '..', 'ToolBox', 'Scanner.html'), 'utf8');
const s = html.indexOf('/* __PIXEL_START__ */');
const e = html.indexOf('/* __PIXEL_END__ */');
if (s < 0 || e < 0) { console.error('markers missing'); process.exit(1); }
const code = html.slice(s, e);
const fn = new Function(code + '\nreturn {Pixel: Pixel, Geo: Geo};');
const { Pixel, Geo } = fn();

let fails = 0;
function ok(name, cond, extra) {
  if (cond) { console.log('PASS ' + name + (extra ? ' ' + extra : '')); }
  else { fails++; console.log('FAIL ' + name + (extra ? ' ' + extra : '')); }
}

// 造一张 60x40 的"灰纸"图
function makeGray(w, h, base, noise) {
  const d = new Uint8ClampedArray(w * h * 4);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4;
      const v = Math.max(0, Math.min(255, base + (noise ? ((x * 13 + y * 7) % 17) - 8 : 0)));
      d[i] = v; d[i + 1] = v; d[i + 2] = v; d[i + 3] = 255;
    }
  }
  return { d, w, h };
}
function mean(d) { let sum = 0; for (let i = 0; i < d.length; i += 4) sum += d[i]; return sum / (d.length / 4); }

const NEUTRAL = { brightness: 0, contrast: 0, shadow: 0, whiten: 0, sharpen: 0, saturation: 0 };

// 1 原图 + 中性不改变像素
{
  const g = makeGray(60, 40, 150, false);
  const before = Array.from(g.d.slice(0, 40));
  Pixel.applyLook(g.d, g.w, g.h, 0, NEUTRAL);
  ok('原图+中性像素不变', before.every((v, i) => v === g.d[i]));
}
// 2 亮度提升
{
  const g = makeGray(60, 40, 120, false);
  const m0 = mean(g.d);
  Pixel.applyLook(g.d, g.w, g.h, 0, Object.assign({}, NEUTRAL, { brightness: 30 }));
  ok('亮度+30 变亮', mean(g.d) > m0 + 10, m0 + '->' + mean(g.d));
}
// 3 对比度
{
  const g = makeGray(60, 40, 140, true);
  const m0 = mean(g.d);
  Pixel.applyLook(g.d, g.w, g.h, 0, Object.assign({}, NEUTRAL, { contrast: 40 }));
  ok('对比度可运行且均值偏移小', Math.abs(mean(g.d) - m0) < 30);
}
// 4 黑白只剩 0/255
{
  const g = makeGray(80, 60, 200, true);
  Pixel.applyLook(g.d, g.w, g.h, 3, Object.assign({}, NEUTRAL, { brightness: 0, contrast: 0 }));
  let bw = true;
  for (let i = 0; i < g.d.length; i += 4) if (g.d[i] !== 0 && g.d[i] !== 255) { bw = false; break; }
  ok('黑白只输出 0/255', bw);
}
// 5 灰度三通道相等
{
  const g = makeGray(50, 50, 90, true);
  g.d[0] = 200; g.d[1] = 20; g.d[2] = 60;
  Pixel.applyLook(g.d, g.w, g.h, 2, NEUTRAL);
  let gray = true;
  for (let i = 0; i < g.d.length; i += 4) if (g.d[i] !== g.d[i + 1] || g.d[i] !== g.d[i + 2]) { gray = false; break; }
  ok('灰度三通道一致', gray);
}
// 6 去阴影不会溢出/变黑
{
  const g = makeGray(90, 70, 210, true);
  Pixel.applyLook(g.d, g.w, g.h, 1, Object.assign({}, NEUTRAL, { shadow: 60, whiten: 40, sharpen: 20, contrast: 8 }));
  ok('增强管线不崩且均值合理', isFinite(mean(g.d)) && mean(g.d) > 120, 'mean=' + mean(g.d).toFixed(1));
}
// 7 饱和度 -100 变灰
{
  const g = makeGray(40, 40, 120, false);
  for (let i = 0; i < g.d.length; i += 4) { g.d[i] = 220; g.d[i + 1] = 60; g.d[i + 2] = 40; }
  Pixel.applyLook(g.d, g.w, g.h, 0, Object.assign({}, NEUTRAL, { saturation: -100 }));
  ok('饱和度 -100 变灰', Math.abs(g.d[0] - g.d[1]) <= 1 && Math.abs(g.d[1] - g.d[2]) <= 1, [g.d[0], g.d[1], g.d[2]].join(','));
}
// 8 单应：正方形四角 → 单位正方形，映射应还原
{
  const quad = [[200, 100], [600, 160], [560, 800], [160, 740]];
  const H = Geo.solve(quad, [[0, 0], [1, 0], [1, 1], [0, 1]]);
  const Hi = Geo.invert(H);
  const checks = [[0, 0], [1, 0], [1, 1], [0, 1], [0.5, 0.5]];
  let good = true;
  checks.forEach(function (uv) {
    const p = Geo.map(Hi, uv[0], uv[1]);
    const q = Geo.map(H, p[0], p[1]);
    if (Math.abs(q[0] - uv[0]) > 1e-6 || Math.abs(q[1] - uv[1]) > 1e-6) good = false;
  });
  ok('单应往返误差 <1e-6', good);
  const c = Geo.map(Hi, 0, 0);
  ok('单位原点映射回左上角', Math.abs(c[0] - 200) < 1e-4 && Math.abs(c[1] - 100) < 1e-4, c.map(v => v.toFixed(2)).join(','));
}
// 9 退化四角不返回 NaN
{
  const H = Geo.solve([[0, 0], [0, 0], [0, 0], [0, 0]], [[0, 0], [1, 0], [1, 1], [0, 1]]);
  const Hi = Geo.invert(H);
  const p = Geo.map(Hi, 0.5, 0.5);
  ok('退化输入不出 NaN', isFinite(p[0]) && isFinite(p[1]));
}
// 10 大图性能（1000x1400 近似）
{
  const w = 1000, h = 1300;
  const g = makeGray(w, h, 190, true);
  const t0 = Date.now();
  Pixel.applyLook(g.d, w, h, 1, { brightness: 0, contrast: 8, shadow: 30, whiten: 35, sharpen: 15, saturation: 0 });
  const dt = Date.now() - t0;
  ok('130 万像素增强耗时 < 2000ms', dt < 2000, dt + 'ms');
}
console.log(fails ? 'FAILED ' + fails : 'ALL GREEN');
process.exit(fails ? 1 : 0);

