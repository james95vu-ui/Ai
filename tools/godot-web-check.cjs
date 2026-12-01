const assert = require('node:assert/strict');
const { mkdir, writeFile } = require('node:fs/promises');
const { join } = require('node:path');
const { chromium } = require('playwright');

const screens = [[3, 'tap'], [7, 'upgrades'], [0, 'map'], [2, 'quests'], [8, 'profile']];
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

async function openCityChat(page) {
  await click(page, navButton(await snapshot(page), 0), 'Карта для открытия чата');
  await waitFor(page, state => state.tab === 0);
  await waitFor(page, state => state.chatButton?.width > 0);
  await click(page, (await snapshot(page)).chatButton, 'Чат города');
}

async function expectHeading(page, heading) {
  await page.waitForFunction(text => window.vozPreviewSnapshot().labels.some(value =>
    String(value).replace(/\s+/g, ' ').trim() === text),
    heading, { timeout: 8000 });
}

async function checkTapperShortcuts(page) {
  for (const [part, offset, width] of [['аватар', 0, 0.34], ['имя', 0.34, 0.66]]) {
    await openTapper(page);
    const profile = (await snapshot(page)).shortcuts['Профиль'][0];
    await click(page, { ...profile, x: profile.x + profile.width * offset, width: profile.width * width }, part);
    await expectHeading(page, 'Баланс');
    const back = (await snapshot(page)).backButton;
    if (back.y + back.height > 0.91) {
      await page.mouse.move(120, 460);
      await page.mouse.wheel(0, 1800);
      await page.waitForFunction(() => {
        const rect = window.vozPreviewSnapshot().backButton;
        return rect.y + rect.height < 0.91;
      }, null, { timeout: 8000 });
    }
    await click(page, (await snapshot(page)).backButton, 'Назад из профиля');
    await waitFor(page, state => state.tab === 3 && state.tap.width > 0);
  }
  const routes = [
    ['Личный кошелёк', 0, 'Личные монеты'],
    ['Статистика нажатий', 0, 'Всего нажатий'],
    ['Уведомления', 0, 'Уведомления'],
    ['Ежедневные задания', 0, 'Ежедневный подарок', 0],
    ['Достижения', 0, 'Мастер нажатий', 2],
    ['События', 0, 'События'],
    ['Запас энергии', 0, 'Запас энергии'],
    ['Улучшения', 0, 'Критический удар'],
    ['Менеджеры', 0, 'Менеджеры закрыты'],
    ['Доход в секунду', 0, 'Доход города'],
    ['Энергия', 0, 'Запас энергии'],
    ['Доход в секунду', 0, 'Доход города'],
    ['Менеджеры', 0, 'Менеджеры закрыты'],
    ['Бусты', 0, 'Ускорители'],
  ];
  for (const [name, index, heading, filter] of routes) {
    await openTapper(page, name);
    const state = await snapshot(page);
    const rect = state.shortcuts[name]?.[index];
    assert.ok(rect, name + ' is missing; found: ' + Object.keys(state.shortcuts).join(', '));
    assert.ok(rect, name + ' is missing');
    await click(page, rect, name);
    await expectHeading(page, heading);
    if (filter !== undefined) assert.equal((await snapshot(page)).questFilter, filter);
  }
  const boost = await snapshot(page);
  await click(page, boost.activateBoost, 'Активировать ×2');
  await waitFor(page, state => state.boostUntil > 0);
  assert.equal((await snapshot(page)).coins, boost.coins - 500);
  await openTapper(page);
  const before = await snapshot(page);
  await click(page, before.shortcuts['Улучшить нажатие'][0], 'Улучшить нажатие');
  await page.waitForFunction(power => window.vozPreviewSnapshot().power === power + 1,
    before.power, { timeout: 8000 });
  assert.equal((await snapshot(page)).coins, before.coins - before.power * 100);
  return routes.length + 1;
}

async function checkCosmetics(page, result, prefix) {
  await openTapper(page);
  await click(page, (await snapshot(page)).shortcuts['Профиль'][0], 'Профиль');
  await waitFor(page, state => state.storeButtons.CosmeticsShop?.width > 0);
  await click(page, (await snapshot(page)).storeButtons.CosmeticsShop, 'Магазин оформления');
  await expectHeading(page, 'Магазин оформления');
  const before = await snapshot(page);
  assert.ok(before.shopFairness?.width > 0 && before.shopFairness.height > 0,
    'The fairness note collapsed in the cosmetics shop');
  assert.ok(before.shopFairness.width > before.shopFairness.height,
    'The fairness note is wrapped vertically');
  assert.equal(before.cosmetics.frame, 'emerald');
  assert.ok(before.storeButtons.Cosmetic_lunar_crescent && before.storeButtons.Cosmetic_tower_keeper
    && before.storeButtons.Cosmetic_aurora && before.storeButtons.Cosmetic_fire_vortex,
  'Generated frames are missing from the shop catalogue');
  await page.mouse.move(190, 470);
  let lowerFrameVisible = false;
  for (let i = 0; i < 12 && !lowerFrameVisible; i += 1) {
    await page.mouse.wheel(0, 900);
    await page.waitForTimeout(120);
    const lower = (await snapshot(page)).storeButtons.Cosmetic_fire_vortex;
    lowerFrameVisible = Boolean(lower && lower.y > 0.02 && lower.y + lower.height < 0.88);
  }
  assert.ok(lowerFrameVisible, 'The final generated frame cannot be reached by scrolling');
  const lowerPath = join(output, prefix + '-all-frames-scrolled.png');
  result.screens.push({ tab: 'all frames, scrolled', path: lowerPath,
    sampledColors: await capture(page, lowerPath) });
  await page.mouse.wheel(0, -4500);
  await page.waitForFunction(() => window.vozPreviewSnapshot().storeButtons.Cosmetic_emerald?.y < 0.9,
    null, { timeout: 8000 });
  await click(page, (await snapshot(page)).storeButtons.Cosmetic_ruby, 'Купить рубиновую рамку');
  await waitFor(page, state => state.cosmetics.frame === 'ruby');
  const bought = await snapshot(page);
  assert.equal(bought.coins, before.coins - 2500);
  assert.deepEqual(bought.economy, before.economy, 'Frame changed gameplay or quest progress');
  await click(page, bought.storeButtons.Cosmetic_emerald, 'Применить бесплатную рамку');
  await waitFor(page, state => state.cosmetics.frame === 'emerald');
  await click(page, (await snapshot(page)).storeButtons.Cosmetic_ruby, 'Снова применить купленную рамку');
  await waitFor(page, state => state.cosmetics.frame === 'ruby');
  assert.equal((await snapshot(page)).coins, bought.coins, 'Equipping a purchase charged twice');
  await click(page, (await snapshot(page)).storeButtons.CosmeticGroup_tap, 'Эффекты');
  await waitFor(page, state => state.storeButtons.Cosmetic_comet?.width > 0);
  await click(page, (await snapshot(page)).storeButtons.Cosmetic_comet, 'Купить эффект');
  await waitFor(page, state => state.cosmetics.tap === 'comet');
  const effect = await snapshot(page);
  assert.equal(effect.coins, bought.coins - 4000);
  assert.deepEqual(effect.economy, before.economy, 'Effect changed gameplay or quest progress');
  await click(page, effect.storeButtons.CosmeticGroup_name, 'Имя');
  await waitFor(page, state => state.storeButtons.Cosmetic_gold_name?.width > 0);
  assert.ok((await snapshot(page)).storeButtons.Cosmetic_gold_name.disabled, 'Shop allowed buying without enough coins');
  await click(page, (await snapshot(page)).storeButtons.CosmeticGroup_frame, 'Рамки');
  await waitFor(page, state => state.storeButtons.Cosmetic_ruby?.disabled === true);
}

async function checkChatStyles(page, result, prefix) {
  await page.reload();
  await page.waitForFunction(() => typeof window.vozReadPreview === 'function', null,
    { timeout: 45000 });
  await waitFor(page, state => state.tab === 3 && state.tap.width > 0);
  await click(page, (await snapshot(page)).shortcuts['Профиль'][0], 'Профиль');
  await waitFor(page, state => state.storeButtons.CosmeticsShop?.width > 0);
  await click(page, (await snapshot(page)).storeButtons.CosmeticsShop, 'Магазин оформления');
  await expectHeading(page, 'Магазин оформления');
  await click(page, (await snapshot(page)).storeButtons.CosmeticGroup_tap, 'Эффекты магазина');
  await waitFor(page, state => state.storeButtons.CosmeticSubgroup_chat?.width > 0);
  await click(page, (await snapshot(page)).storeButtons.CosmeticSubgroup_chat, 'Текст чата');
  await waitFor(page, state => state.storeButtons.Cosmetic_chat_gold?.width > 0);
  const before = await snapshot(page);
  assert.equal(before.cosmetics.chat, 'chat_plain');
  assert.deepEqual(new Set(Object.values(before.chatStyles)), new Set([
    'chat_gold', 'chat_ice', 'chat_tower', 'chat_fire',
  ]));
  await click(page, before.storeButtons.Cosmetic_chat_gold, 'Купить «Золотую нить»');
  await waitFor(page, state => state.cosmetics.chat === 'chat_gold');
  const purchased = await snapshot(page);
  assert.equal(purchased.coins, before.coins - 2500);
  assert.deepEqual(purchased.economy, before.economy, 'Chat style changed gameplay or quest progress');
  assert.ok(purchased.storeButtons.Cosmetic_chat_fire.disabled, 'Unaffordable chat style enabled');
  await click(page, purchased.storeButtons.Cosmetic_chat_plain, 'Применить «Изумруд»');
  await waitFor(page, state => state.cosmetics.chat === 'chat_plain');
  await click(page, (await snapshot(page)).storeButtons.Cosmetic_chat_gold, 'Применить «Золотую нить»');
  await waitFor(page, state => state.cosmetics.chat === 'chat_gold');
  assert.equal((await snapshot(page)).coins, purchased.coins, 'Re-equipping a chat style charged twice');
  await click(page, (await snapshot(page)).storeButtons.CosmeticSubgroup_chat_bg, 'Фоны чата');
  await waitFor(page, state => state.storeButtons.Cosmetic_chat_bg_sunset?.width > 0);
  const backgroundBefore = await snapshot(page);
  assert.equal(backgroundBefore.cosmetics.chat_bg, 'chat_bg_plain');
  await click(page, backgroundBefore.storeButtons.Cosmetic_chat_bg_sunset, 'Купить «Башни на закате»');
  await waitFor(page, state => state.cosmetics.chat_bg === 'chat_bg_sunset');
  const backgroundBought = await snapshot(page);
  assert.equal(backgroundBought.coins, backgroundBefore.coins - 2500);
  assert.deepEqual(backgroundBought.economy, backgroundBefore.economy,
    'Chat background changed gameplay or quest progress');
  await click(page, backgroundBought.storeButtons.Cosmetic_chat_bg_plain, 'Вернуть бесплатный фон');
  await waitFor(page, state => state.cosmetics.chat_bg === 'chat_bg_plain');
  await click(page, (await snapshot(page)).storeButtons.Cosmetic_chat_bg_sunset,
    'Повторно применить купленный фон');
  await waitFor(page, state => state.cosmetics.chat_bg === 'chat_bg_sunset');
  assert.equal((await snapshot(page)).coins, backgroundBought.coins,
    'Re-equipping a chat background charged twice');
  const backgroundShop = join(output, prefix + '-chat-background-shop.png');
  result.screens.push({ tab: 'chat backgrounds shop', path: backgroundShop,
    sampledColors: await capture(page, backgroundShop) });
  await click(page, (await snapshot(page)).storeButtons.CosmeticSubgroup_chat, 'Вернуться к эффектам текста');
  await waitFor(page, state => state.storeButtons.Cosmetic_chat_gold?.width > 0);
  const shop = join(output, prefix + '-chat-shop.png');
  result.screens.push({ tab: 'chat shop', path: shop, sampledColors: await capture(page, shop) });
  await openCityChat(page);
  await waitFor(page, state => state.chatOpen && state.chatInput?.width > 0);
  await click(page, (await snapshot(page)).chatInput, 'Поле сообщения');
  await page.keyboard.type('Chat style test');
  await click(page, (await snapshot(page)).chatSend, 'Отправить сообщение');
  await waitFor(page, state => state.chatStyles['Chat style test'] === 'chat_gold');
  assert.deepEqual(Object.keys((await snapshot(page)).chatStyles), ['Chat style test']);
  await openCityChat(page);
  await waitFor(page, state => state.chatBackgrounds.chat_bg_sunset === true);
  const backgroundChat = join(output, prefix + '-chat-background.png');
  result.screens.push({ tab: 'chat with selected background', path: backgroundChat,
    sampledColors: await capture(page, backgroundChat) });
  const chat = join(output, prefix + '-chat-style.png');
  result.screens.push({ tab: 'styled chat', path: chat, sampledColors: await capture(page, chat) });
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
      if (tab === 0) {
        let map = await snapshot(page);
        assert.deepEqual(map.mapZoomControls, {}, 'Map still exposes zoom controls');
        await page.evaluate(level => window.vozSetPreviewCityLevel(level), 6);
        await waitFor(page, state => state.cityMapLevel >= 5);
        map = await snapshot(page);
        assert.ok(map.cityMapTexture.endsWith('_05.webp') || map.cityMapTexture.endsWith('_06.webp'),
          'City marker artwork did not switch to the selected level');
        await click(page, map.activeMapCity, 'Открыть город с карты');
        await waitFor(page, state => state.cityDetailLandscape?.width > 0
          && state.cityDetailStats?.width > 0);
        const detail = await snapshot(page);
        const detailLevel = detail.cityDetailStageText.match(/ЭТАПА?\s*(\d+)\s*\/\s*20/i);
        assert.ok(detailLevel,
          'City detail stage is missing: ' + JSON.stringify(detail.cityDetailStageText));
        assert.equal(Number(detailLevel[1]), map.cityMapLevel,
          'City detail did not use the city level shown on the map');
        assert.ok(detail.cityDetailLandscape.y >= 0 &&
          detail.cityDetailLandscape.y + detail.cityDetailLandscape.height <= 1,
        'City landscape is clipped');
        assert.ok(detail.cityDetailBack?.width > 0, 'City detail navigation is missing');
        const detailPath = join(output, prefix + '-city-detail.png');
        result.screens.push({ tab: 'city detail', path: detailPath,
          sampledColors: await capture(page, detailPath) });
        let detailBack = detail.cityDetailBack;
        if (detailBack.y + detailBack.height > 0.93) {
          await page.mouse.move(180, 500);
          await page.mouse.wheel(0, 1500);
          await page.waitForFunction(() => {
            const rect = window.vozPreviewSnapshot().cityDetailBack;
            return rect.y + rect.height <= 0.93;
          }, null, { timeout: 8000 });
          detailBack = (await snapshot(page)).cityDetailBack;
        }
        await click(page, detailBack, 'Назад к карте');
        await waitFor(page, state => state.activeMapCity?.width > 0);
      }
    }
    result.tapperShortcuts = await checkTapperShortcuts(page);
    await checkCosmetics(page, result, prefix);
    const shopPath = join(output, prefix + '-cosmetics.png');
    result.screens.push({ tab: 'cosmetics', path: shopPath, sampledColors: await capture(page, shopPath) });
    await openTapper(page);
    await click(page, navButton(await snapshot(page), 0), 'Города');
    await waitFor(page, state => state.myCity?.width > 0);
    await click(page, (await snapshot(page)).myCity, 'Мой город');
    await waitFor(page, state => state.picker.width > 0);
    await click(page, (await snapshot(page)).picker, 'Выбрать стройку');
    await waitFor(page, state => state.firstBuilding.width > 0);
    const buildingPickerPath = join(output, prefix + '-building-picker.png');
    result.screens.push({ tab: 'building picker', path: buildingPickerPath,
      sampledColors: await capture(page, buildingPickerPath) });
    await click(page, (await snapshot(page)).firstBuilding, 'Выбрать жилой дом');
    await waitFor(page, state => state.tab === 3 && state.selectedBuilding === '0');
    await waitFor(page, state => state.tab === 3 && state.tap.width > 0);
    const before = await snapshot(page);
    const tapShortcut = before.shortcuts['Улучшить нажатие']?.[0];
    assert.ok(tapShortcut?.height > 0, 'Tapper shortcuts are missing');
    const navigationTop = Math.min(...before.navigation.map(button => button.y));
    assert.ok(tapShortcut.y + tapShortcut.height <= navigationTop, 'Tapper shortcuts overlap navigation');
    await click(page, before.tap, 'Начисление монет');
    await page.waitForFunction(taps => window.vozPreviewSnapshot().taps === taps + 1,
      before.taps, { timeout: 8000 });
    const afterTap = await snapshot(page);
    assert.equal(afterTap.coins, before.coins + before.power * 2, 'Tap did not credit the boosted reward');
    assert.equal(afterTap.cityContribution, before.cityContribution, 'Tap changed the city contribution');
    assert.equal(afterTap.buildingPercent, before.buildingPercent, 'Tap funded construction automatically');
    await click(page, afterTap.contribute, 'Внести монеты в стройку');
    await waitFor(page, state => state.buildingPercent === 4);
    const afterPayment = await snapshot(page);
    assert.equal(afterPayment.taps, before.taps + 1, 'One touch must credit exactly one tap');
    assert.equal(afterPayment.coins, afterTap.coins - 100, 'Payment did not debit the personal wallet');
    assert.equal(afterPayment.cityContribution, afterTap.cityContribution + 100, 'City contribution did not record the payment');
    const constructionPath = join(output, prefix + '-construction.png');
    result.screens.push({ tab: 'construction', path: constructionPath, sampledColors: await capture(page, constructionPath) });
    await click(page, afterPayment.contribute, 'Второй взнос');
    await waitFor(page, state => state.buildingPercent === 8);
    await click(page, (await snapshot(page)).contribute, 'Завершить первый уровень');
    await waitFor(page, state => state.buildingPercent === 10);
    await click(page, (await snapshot(page)).shortcuts['Выбрать другую стройку'][0], 'Сменить стройку');
    await waitFor(page, state => state.tab === 1 && state.firstBuilding.width > 0);
    await click(page, (await snapshot(page)).firstBuilding, 'Вернуться к жилому дому');
    await waitFor(page, state => state.tab === 3 && state.buildingPercent === 10);
    await click(page, (await snapshot(page)).energyButton, 'Энергия');
    await waitFor(page, state => state.capacityButton.width > 0);
    const beforePurchase = await snapshot(page);
    await click(page, beforePurchase.capacityButton, 'Увеличение запаса энергии');
    await page.waitForFunction(capacity => window.vozPreviewSnapshot().capacity === capacity + 50,
      beforePurchase.capacity, { timeout: 8000 });
    const energyPath = join(output, prefix + '-energy.png');
    result.screens.push({ tab: 'energy', path: energyPath, sampledColors: await capture(page, energyPath) });
    await click(page, (await snapshot(page)).chatButton, 'Чат города');
    await waitFor(page, state => state.chatOpen);
    const chatPath = join(output, prefix + '-chat.png');
    result.screens.push({ tab: 'chat', path: chatPath, sampledColors: await capture(page, chatPath) });
    await checkChatStyles(page, result, prefix);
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
