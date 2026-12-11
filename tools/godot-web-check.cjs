const assert = require('node:assert/strict');
const { mkdir, writeFile } = require('node:fs/promises');
const { join } = require('node:path');
const { chromium } = require('playwright');

const screens = [[3, 'tap'], [7, 'upgrades'], [1, 'cities'], [2, 'quests'], [8, 'shop']];
const navButton = (state, tab) => state.navigation.find(button => button.tab === tab);
const sizes = [{ width: 360, height: 640 }, { width: 412, height: 915 }];
const output = process.env.PREVIEW_REPORT || '.preview/report';

async function snapshot(page) {
  return page.evaluate(() => window.vozPreviewSnapshot());
}

async function waitFor(page, predicate) {
  try {
    await page.waitForFunction(
      source => Function('state', 'return (' + source + ')(state)')(
        window.vozPreviewSnapshot()
      ),
      predicate.toString(),
      { timeout: 8000 },
    );
  } catch (error) {
    throw new Error('Timed out waiting for preview state: ' + predicate.toString());
  }
}

async function click(page, rect, name) {
  assert.ok(rect, name + ' is missing from the preview snapshot');
  const canvas = await page.locator('#canvas').boundingBox();
  assert.ok(canvas, 'Godot canvas is missing');
  assert.ok(rect.width > 0 && rect.height > 0, name + ' has no visible area');
  const { x, y, width, height } = rect;
  assert.ok(x >= -0.005 && y >= -0.005 && x + width <= 1.005 && y + height <= 1.005,
    name + ' is clipped: ' + JSON.stringify(rect));
  await page.touchscreen.tap(canvas.x + (x + width / 2) * canvas.width,
    canvas.y + (y + height / 2) * canvas.height);
}

async function openTapper(page, context = '') {
  await click(page, navButton(await snapshot(page), 3), 'Тапалка');
  try {
    await waitFor(page, state => state.tab === 3 && state.tap.width > 0);
  } catch (error) {
    const state = await snapshot(page);
    throw new Error('Opening tapper before ' + context + ' failed: ' +
      JSON.stringify({ tab: state.tab, tap: state.tap, shortcuts: Object.keys(state.shortcuts || {}) }));
  }
}

async function expectHeading(page, heading) {
  await page.waitForFunction(text => window.vozPreviewSnapshot().labels.includes(text),
    heading, { timeout: 8000 });
}

async function checkShop(page) {
  await waitFor(page, state => state.shopOpen);
  const groups = [
    ['world', 'Фоны', 'night_grozny'], ['tap', 'Медальоны', 'classic'],
    ['chat', 'Эффекты текста', 'chat_gold'], ['name', 'Цвет текста', 'gold_name'],
    ['frame', 'Рамки', 'ruby'],
  ];
  for (const [group, caption, sample] of groups) {
    await click(page, (await snapshot(page)).storeButtons['CosmeticGroup_' + group], caption);
    await page.waitForFunction(id => window.vozPreviewSnapshot().storeButtons['ShopPrice_' + id]?.width > 0,
      sample, { timeout: 8000 });
  }
}

async function checkTapAndEnergy(page) {
  await openTapper(page);
  const before = await snapshot(page);
  await click(page, before.tap, 'Начисление монет');
  await page.waitForFunction(taps => window.vozPreviewSnapshot().taps === taps + 1,
    before.taps, { timeout: 8000 });
  const after = await snapshot(page);
  assert.ok(after.coins > before.coins, 'Tap did not credit coins');
  assert.equal(after.superCoins, before.superCoins + 1);
  assert.equal(after.cityContribution, before.cityContribution);

  await click(page, after.energyButton, 'Энергия');
  await waitFor(page, state => state.capacityButton?.width > 0);
  const energy = await snapshot(page);
  await click(page, energy.capacityButton, 'Увеличение запаса энергии');
  await page.waitForFunction(capacity => window.vozPreviewSnapshot().capacity > capacity,
    energy.capacity, { timeout: 8000 });
}

async function capture(page, path) {
  // Let Godot finish layout and the existing screen fade before capturing.
  await page.evaluate(() => new Promise(resolve => setTimeout(resolve, 230)));
  const image = await page.screenshot({ path });
  const colors = await page.evaluate(async base64 => {
    const bitmap = new Image();
    bitmap.src = 'data:image/png;base64,' + base64;
    await bitmap.decode();
    const sample = document.createElement('canvas');
    sample.width = 32;
    sample.height = 48;
    const context = sample.getContext('2d');
    context.drawImage(bitmap, 0, 0, 32, 48);
    const pixels = context.getImageData(0, 0, 32, 48).data;
    const palette = new Set();
    for (let i = 0; i < pixels.length; i += 4) {
      palette.add([pixels[i] >> 4, pixels[i + 1] >> 4, pixels[i + 2] >> 4].join('/'));
    }
    return palette.size;
  }, image.toString('base64'));
  assert.ok(colors >= 12, path + ' appears blank (sampled colors: ' + colors + ')');
  return colors;
}

async function check(browser, viewport) {
  const prefix = viewport.width + 'x' + viewport.height;
  const page = await browser.newPage({ viewport, isMobile: true, hasTouch: true });
  const errors = [];
  const requests = [];
  const result = { viewport, screens: [], errors, errorStates: [], externalRequests: requests };
  const url = process.env.PREVIEW_URL || 'http://127.0.0.1:8765';
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', async message => {
    if (message.type() === 'error' || /SCRIPT ERROR|Parse Error/.test(message.text())) {
      errors.push(message.text());
      try {
        const state = await snapshot(page);
        result.errorStates.push({ tab: state.tab, chatOpen: state.chatOpen,
          labels: state.labels.slice(0, 8) });
      } catch (_) {}
    }
  });
  await page.route('**/*', route => {
    const requested = new URL(route.request().url());
    if (requested.origin === new URL(url).origin || requested.protocol === 'blob:') {
      return route.continue();
    }
    requests.push(requested.href);
    return route.abort();
  });
  try {
    await page.goto(url);
    await page.waitForFunction(() => typeof window.vozReadPreview === 'function', null,
      { timeout: 45000 });
    await waitFor(page, state => state.tab === 3 && navButton(state, 8)?.width > 0);
    const canvas = await page.locator('#canvas').boundingBox();
    assert.deepEqual(canvas, { x: 0, y: 0, ...viewport }, 'Canvas must fill the portrait viewport');
    assert.equal((await snapshot(page)).navigation.length, 5);
    for (const [tab, name] of screens) {
      await openTapper(page);
      const before = await snapshot(page);
      assert.ok(navButton(before, tab).textFits, name + " label is clipped");
      await click(page, navButton(before, tab), name);
      await page.waitForFunction(index => window.vozPreviewSnapshot().tab === index,
        tab, { timeout: 8000 });
      const path = join(output, prefix + '-' + name + '.png');
      result.screens.push({ tab: name, path, sampledColors: await capture(page, path) });
      if (tab === 1) await expectHeading(page, 'Раздел временно закрыт');
      if (tab === 8) await checkShop(page);
    }
    await openTapper(page);
    await click(page, (await snapshot(page)).shortcuts['Профиль'][0], 'Профиль');
    await expectHeading(page, 'Профиль');
    const profilePath = join(output, prefix + '-profile.png');
    result.screens.push({ tab: 'profile', path: profilePath,
      sampledColors: await capture(page, profilePath) });
    await checkTapAndEnergy(page);
    const energyPath = join(output, prefix + '-energy.png');
    result.screens.push({ tab: 'energy', path: energyPath,
      sampledColors: await capture(page, energyPath) });
    assert.deepEqual(requests, [], 'Preview attempted external requests');
    assert.deepEqual(errors, [], 'Browser or Godot reported errors');
    result.passed = true;
  } catch (error) {
    result.failure = error.message;
    await page.screenshot({ path: join(output, prefix + '-failure.png') }).catch(() => {});
  } finally {
    await page.close();
  }
  return result;
}

async function main() {
  await mkdir(output, { recursive: true });
  const browser = await chromium.launch({
    ...(process.env.PREVIEW_CHROMIUM && { executablePath: process.env.PREVIEW_CHROMIUM }),
    args: ['--enable-webgl', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
  });
  try {
    const results = [];
    for (const size of sizes) results.push(await check(browser, size));
    const report = JSON.stringify(results, null, 2);
    await writeFile(join(output, 'results.json'), report + '\n');
    console.log(report);
    if (results.some(result => !result.passed)) process.exitCode = 1;
  } finally {
    await browser.close();
  }
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
