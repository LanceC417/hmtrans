// 一级页安全区计算与设置分组回归；用模拟 Area 坐标，不代替真机滑动验收。
import assert from 'node:assert/strict';
import { readFile, writeFile, mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
const root = resolve(import.meta.dirname, '..');
const load = (path) => readFile(join(root, 'entry/src/main/ets', path), 'utf8');
const temp = await mkdtemp(join(tmpdir(), 'hmtrans-safe-'));
try {
  const model = join(temp, 'EdgeToEdgeScroll.ts');
  await writeFile(model, await load('common/EdgeToEdgeScroll.ets'));
  const { EdgeToEdgeScroll, dockTailInset } = await import(pathToFileURL(model));
  const received = [];
  const measure = new EdgeToEdgeScroll((insets) => received.push(insets));
  const area = (y, height) => ({ globalPosition: { y }, height });
  measure.measureSafe(area(30, 746));
  measure.measureScroll(area(0, 800));
  assert.deepEqual(received.at(-1), { top: 30, bottom: 24 });
  // 中间帧异常不能把标题挤下去。
  measure.measureScroll(area(0, 1200));
  assert.equal(received.length, 1);
  measure.measureSafe(area(24, 760));
  measure.measureScroll(area(0, 800));
  assert.deepEqual(received.at(-1), { top: 24, bottom: 16 });
  measure.measureScroll(area(24, 760));
  assert.deepEqual(received.at(-1), { top: 0, bottom: 0 });
  assert.equal(dockTailInset(24, 24, 76, 20), 96);
  assert.equal(dockTailInset(0, 24, 76, 20), 72);
  assert.equal(dockTailInset(24, 0, 76, 20), 120);
  const page = await load('pages/Index.ets');
  assert.match(page, /Image\(\$r\('app\.media\.app_icon'\)\)\.width\(28\)\.height\(28\)\.objectFit\(ImageFit\.Contain\)\s*\.borderRadius\(7\)\.clip\(true\)/);
  assert.doesNotMatch(page, /app\.media\.startup_logo/);
  const app = JSON.parse(await readFile(join(root, 'AppScope/app.json5'), 'utf8')).app;
  assert.equal(app.icon, '$media:app_layered_icon');
  const media = join(root, 'AppScope/resources/base/media');
  const layers = JSON.parse(await readFile(join(media, 'app_layered_icon.json'), 'utf8'))['layered-image'];
  assert.deepEqual(layers, { background: '$media:app_icon_background', foreground: '$media:app_icon_foreground' });
  for (const [layer, expectedColorType] of [['background', 2], ['foreground', 6]]) {
    const png = await readFile(join(media, 'app_icon_' + layer + '.png'));
    assert.equal(png.readUInt32BE(16), 1024);
    assert.equal(png.readUInt32BE(20), 1024);
    assert.equal(png[25], expectedColorType);
  }
  const moduleConfig = await readFile(join(root, 'entry/src/main/module.json5'), 'utf8');
  assert.match(moduleConfig, /"icon"\s*:\s*"\$media:app_layered_icon"/);
  assert.match(moduleConfig, /"startWindowIcon"\s*:\s*"\$media:startup_logo"/);
  const entry = await load('entryability/EntryAbility.ets');
  const settings = await load('components/SettingsPage.ets');
  assert.doesNotMatch(entry, /setWindowLayoutFullScreen\(true\)/);
  assert.match(page, /this\.mainTitleHeight \+ this\.mainScrollInsets\.top \+ 8/);
  assert.match(page, /fontSize\(this\.activePage === 'connection' \? 22 : 20\)/);
  assert.match(page, /ScrollEffectType\.GRADUAL_BLUR/);
  assert.match(page, /LayoutSafeAreaEdge\.TOP, LayoutSafeAreaEdge\.BOTTOM/);
  assert.match(page, /this\.dockViewport\.measureScroll/);
  const groups = settings.slice(settings.indexOf('  build()'), settings.indexOf('  private resolutionLabel()'));
  assert.match(groups, /AppearanceCard\(\)[\s\S]*ui_settings_transfers[\s\S]*ui_settings_network_cast[\s\S]*ui_privacy_local_data/);
  assert.equal((groups.match(/\.borderRadius\(18\)/g) ?? []).length, 3);
  assert.doesNotMatch(groups, /\.border\(/);
  for (const callback of ['onReceiverChanged', 'onDiscoveryChanged', 'onBackgroundChanged', 'onAutoReceiveChanged',
    'onCheckDownload', 'onClearStaging', 'onOpenNetworkDiagnosis', 'onEditPorts', 'onEditCast', 'onOpenCastNetworkTest',
    'onCopyDiagnostics', 'onOpenPrivacy']) assert.equal(groups.split('this.' + callback).length, 2, callback);
  console.log('PASS main layout: safe/extended viewport, dock tail, title sizes, group order and all callbacks');
} finally {
  await rm(temp, { recursive: true, force: true });
}
