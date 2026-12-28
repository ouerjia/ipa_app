const fs = require('fs');
const { JSDOM } = require('jsdom');

const html = fs.readFileSync(require('path').join(__dirname, '..', 'ToolBox', 'Scanner.html'), 'utf8');
const messages = [];
let fails = 0;
function ok(name, cond, extra) {
  if (cond) console.log('PASS ' + name + (extra ? ' ' + extra : ''));
  else { fails++; console.log('FAIL ' + name + (extra ? ' ' + extra : '')); }
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const dom = new JSDOM(html, { runScripts: 'dangerously', pretendToBeVisual: true, url: 'file:///Scanner.html' });
const { window } = dom;
const doc = window.document;

// ---- 假 canvas 上下文（jsdom 无真渲染） ----
function fakeContext(canvas) {
  const ctx = {
    canvas,
    imageSmoothingQuality: 'high',
    setTransform() {}, save() {}, restore() {}, translate() {}, rotate() {}, scale() {},
    fillRect() {}, clearRect() {}, beginPath() {}, closePath() {}, moveTo() {}, lineTo() {},
    rect() {}, arc() {}, fill() {}, stroke() {}, setLineDash() {},
    drawImage() {},
    createImageData(w, h) {
      const d = new Uint8ClampedArray(w * h * 4);
      for (let i = 0; i < d.length; i += 4) { d[i] = 200; d[i + 1] = 200; d[i + 2] = 200; d[i + 3] = 255; }
      return { width: w, height: h, data: d };
    },
    getImageData(x, y, w, h) { return ctx.createImageData(w, h); },
    putImageData() {}
  };
  return ctx;
}
window.HTMLCanvasElement.prototype.getContext = function () { return fakeContext(this); };
window.HTMLCanvasElement.prototype.toDataURL = function () { return 'data:image/jpeg;base64,AAAA'; };

// ---- 假 Image ----
class FakeImage {
  constructor() { this.width = 900; this.height = 1200; this.naturalWidth = 900; this.naturalHeight = 1200; }
  set src(v) { this._src = v; setTimeout(() => { if (this.onload) this.onload(); }, 0); }
  get src() { return this._src; }
}
window.Image = FakeImage;
window.URL.createObjectURL = () => 'blob:fake';
window.URL.revokeObjectURL = () => {};

// ---- 假 webkit bridge ----
window.webkit = { messageHandlers: { scan: { postMessage: (m) => messages.push(m) } } };

const $ = (id) => doc.getElementById(id);
const click = (el) => el.dispatchEvent(new window.MouseEvent('click', { bubbles: true }));
const visible = (id) => !$(id).classList.contains('hidden');

(async function run() {
  ok('初始空态可见', visible('empty'));
  ok('列表页顶部有虚线加图框', visible('dropZone') || !!$('dropZone'));
  ok('列表页不再有底部按钮条', !$('addBtn') && !$('listActions'));
  ok('导出按钮留在编辑页底部', !!$('exportBtn') && !!$('editBar'));

  click($('dropZone'));
  ok('点虚线框会请原生层出面（走中文拍照/相册菜单）', messages.some((m) => m.type === 'pick'));
  // 模拟用户选图
  const input = $('fileInput');
  const file = { name: 'a.jpg', type: 'image/jpeg' };
  Object.defineProperty(input, 'files', { value: [file], configurable: true });
  input.dispatchEvent(new window.Event('change', { bubbles: true }));
  await sleep(60);

  ok('添加后生成 1 张页面卡', doc.querySelectorAll('.card').length === 1, 'cards=' + doc.querySelectorAll('.card').length);
  ok('空态已隐藏', !visible('empty'));
  ok('有页面时虚线框还在（方便继续加）', !!$('dropZone'));

  // 打开编辑
  click(doc.querySelector('.card'));
  ok('编辑页打开', visible('editView') && !visible('listView'));
  ok('标题显示页数', $('title').textContent.indexOf('第 1 页') >= 0, $('title').textContent);
  ok('默认滤镜为增强', doc.querySelector('[data-filter="enhance"]').classList.contains('on'));
  ok('滑杆渲染 6 个', doc.querySelectorAll('#sliders input[type=range]').length === 6);

  // 滤镜切换必须有响应（这正是用户说点了没反应的地方）
  const grayChip = doc.querySelector('[data-filter="gray"]');
  click(grayChip);
  await sleep(150);
  ok('点灰度后选中态切换', grayChip.classList.contains('on')
    && !doc.querySelector('[data-filter="enhance"]').classList.contains('on'));

  const bwChip = doc.querySelector('[data-filter="bw"]');
  click(bwChip);
  await sleep(150);
  ok('点黑白后选中态切换', bwChip.classList.contains('on'));

  // 旋转
  click($('rotR'));
  await sleep(150);
  ok('右转无异常且按钮仍在', !!$('rotR'));
  click($('rotL'));
  await sleep(150);
  click($('flipH'));
  await sleep(120);
  ok('翻转按钮进入选中态', $('flipH').classList.contains('on'));

  // 滑杆
  const slider = $('s_contrast');
  slider.value = '30';
  slider.dispatchEvent(new window.Event('input', { bubbles: true }));
  await sleep(160);
  ok('滑杆数值回显', $('v_contrast').textContent === '30', $('v_contrast').textContent);

  // 归零
  const zeroBtn = $('v_contrast').parentNode.querySelector('button.zero');
  click(zeroBtn);
  await sleep(160);
  ok('归零按钮生效', $('v_contrast').textContent === '0', $('v_contrast').textContent);

  // 调边框
  click($('cropBtn'));
  ok('调边框层打开', visible('cropView'));
  click($('cropDone'));
  await sleep(60);
  ok('完成调边框后回到编辑页', !visible('cropView') && visible('editView'));

  // 应用到本页
  click($('applyPageBtn'));
  await sleep(120);
  ok('应用到本页有提示', $('toast').textContent.indexOf('本页') >= 0, $('toast').textContent);
  ok('忙碌遮罩已收起', !visible('busy'));

  // 应用到全部
  click($('applyAllBtn'));
  await sleep(150);
  ok('应用到全部有提示', $('toast').textContent.indexOf('全部') >= 0 || $('toast').textContent.indexOf('套用') >= 0, $('toast').textContent);

  // 重置
  click($('resetBtn'));
  await sleep(120);
  ok('重置后滤镜回增强', doc.querySelector('[data-filter="enhance"]').classList.contains('on'));

  // 返回列表 + 换页顺序菜单
  click($('backBtn'));
  await sleep(30);
  ok('返回列表', visible('listView') && !visible('editView'));

  click(doc.querySelector('.card .more'));
  ok('页面菜单弹出', !!$('sheet'));
  const menuButtons = $('sheet').querySelectorAll('button');
  ok('菜单含删除项', Array.prototype.some.call(menuButtons, (b) => b.textContent === '删除这页'));
  click(Array.prototype.find.call(menuButtons, (b) => b.className === 'cancel'));
  ok('菜单可取消', !$('sheet'));

  // 导出：从列表点进编辑页，按钮在编辑页底部
  click(doc.querySelector('.card'));
  await sleep(40);
  ok('编辑页底部有导出按钮', visible('editView') && !!$('exportBtn'));
  click($('exportBtn'));
  await sleep(400);
  const exp = messages.find((m) => m.type === 'export');
  ok('导出事件已发到原生层', !!exp);
  ok('导出包含 1 张图', exp && exp.images && exp.images.length === 1);
  ok('导出图片为 dataURL', exp && /^data:image\/jpeg;base64,/.test(exp.images[0]));
  ok('导出文件名带扫描前缀', exp && exp.name && exp.name.indexOf('扫描-') === 0, exp && exp.name);

  click($('backBtn'));
  await sleep(40);

  // 再删一页，确认列表回到空态
  click(doc.querySelector('.card .more'));
  const delBtn = Array.prototype.find.call($('sheet').querySelectorAll('button'), (b) => b.textContent === '删除这页');
  click(delBtn);
  await sleep(30);
  ok('删除后列表回空态', doc.querySelectorAll('.card').length === 0 && visible('empty'));

  // ---- 页库存档与还原 ----
  ok('新页已写入存档（含原图与参数）',
    messages.some((m) => m.type === 'persist' && !!m.source && !!m.settings));
  ok('删页已通知原生层', messages.some((m) => m.type === 'delete'));
  ok('页序已同步', messages.some((m) => m.type === 'order'));

  window.__scanRestore({
    id: 'pRestore1',
    order: 0,
    settings: JSON.stringify({
      corners: [{ x: 0.1, y: 0.1 }, { x: 0.9, y: 0.1 }, { x: 0.9, y: 0.9 }, { x: 0.1, y: 0.9 }],
      filter: 'gray',
      adjust: { contrast: 20 },
      turns: 1,
      flipped: false
    }),
    source: 'data:image/jpeg;base64,AAAA'
  });
  await sleep(80);
  ok('存档页带回来了', doc.querySelectorAll('.card').length === 1, 'cards=' + doc.querySelectorAll('.card').length);
  ok('存档页参数还原（灰度 + 右转标记）',
    (doc.querySelector('.card .tag') || {}).textContent === '灰度 ↻',
    (doc.querySelector('.card .tag') || {}).textContent);

  // ---- 原生层回灌（拍完照 / 选完相册） ----
  const before = messages.length;
  window.__scanAdd('data:image/jpeg;base64,BBBB');
  await sleep(60);
  ok('原生回灌的照片能加进来', doc.querySelectorAll('.card').length === 2,
    'cards=' + doc.querySelectorAll('.card').length);
  const added = messages.slice(before).filter((m) => m.type === 'persist');
  ok('回灌的照片也写了存档', added.length > 0 && !!added[0].source);

  // 默认参数应是「文档扫描」风格，不是原图裸样
  const p = JSON.parse(added[0].settings);
  ok('默认带文档扫描参数（增强 + 去阴影/纸白/锐化）',
    p.filter === 'enhance' && p.adjust.shadow >= 50 && p.adjust.whiten >= 50 && p.adjust.sharpen >= 20,
    JSON.stringify(p.adjust));

  // ---- 重置要把四角也还原成自动找边 ----
  window.__scanRestore({
    id: 'pReset',
    order: 0,
    settings: JSON.stringify({
      corners: [{ x: 0.1, y: 0.12 }, { x: 0.88, y: 0.1 }, { x: 0.9, y: 0.9 }, { x: 0.12, y: 0.92 }],
      filter: 'bw',
      adjust: { contrast: 40, shadow: 10 },
      turns: 2,
      flipped: true
    }),
    source: 'data:image/jpeg;base64,CCCC'
  });
  await sleep(80);
  click(Array.prototype.find.call(doc.querySelectorAll('.card'), (c) => true));
  await sleep(40);
  const byId = (id) => window.__scanPeek().filter((p) => p.id === id)[0];
  const peeked = byId('pReset');
  ok('存档页带回了手调过的四角', peeked && peeked.corners[0].x === 0.1, peeked && JSON.stringify(peeked.corners));
  click($('resetBtn'));
  await sleep(150);
  const after = byId('pReset');
  ok('重置把四角还原成自动找边（不再是手调的 0.1/0.9）',
    after && after.corners[0].x !== 0.1 && after.corners[0].x > 0.02 && after.filter === 'enhance'
      && after.turns === 0 && !after.flipped,
    after ? JSON.stringify({ c: after.corners[0], f: after.filter, t: after.turns }) : 'no page');
  click($('backBtn'));
  await sleep(40);

  // ---- 单页渲染失败不能卡住导出 ----
  const realToDataURL = window.HTMLCanvasElement.prototype.toDataURL;
  let thrown = 0;
  window.HTMLCanvasElement.prototype.toDataURL = function () {
    if (thrown === 0) { thrown++; throw new Error('boom'); }
    return realToDataURL.apply(this, arguments);
  };
  const beforeExport = messages.length;
  click(doc.querySelector('.card'));
  await sleep(40);
  click($('exportBtn'));
  await sleep(600);
  window.HTMLCanvasElement.prototype.toDataURL = realToDataURL;
  const exps = messages.slice(beforeExport).filter((m) => m.type === 'export');
  ok('有一页渲染失败时导出仍继续（跳过坏页）', thrown > 0 && exps.length > 0, 'thrown=' + thrown + ' export=' + exps.length);
  ok('渲染失败后忙碌遮罩已收起', !visible('busy'));

  console.log(fails ? 'FAILED ' + fails : 'ALL GREEN');
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error('EXCEPTION', e); process.exit(1); });

