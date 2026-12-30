// Opens the settings screen in Chromium, connected to the real cli.sh in a fake Android, checks
// every action and saves a screenshot of each screen.
//
// Usage: node tests/webui.js <module.zip> <screenshots folder>    Needs playwright and busybox.

const assert = require('node:assert');
const { execFile, spawn } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { chromium } = require('playwright');

const [zip, output] = process.argv.slice(2).map((file) => path.resolve(file));
const ORIGIN = 'https://mui.kernelsu.org';

// The fake Android must not run as root: 65534 is the user "nobody".
const user = process.getuid() === 0 ? { uid: 65534, gid: 65534 } : {};

const TYPES = { '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript' };

function startBackend() {
  const backend = spawn(path.join(__dirname, 'webui-backend.sh'), [zip], {
    ...user,
    stdio: ['pipe', 'pipe', 'inherit'],
  });

  return new Promise((resolve, reject) => {
    backend.stdout.once('data', (data) => resolve({ backend, root: data.toString().trim() }));
    backend.once('exit', (code) => reject(new Error(`The backend exited with code ${code}`)));
  });
}

async function openPage(browser, root, { colorScheme = 'dark', colors = '', width = 412 } = {}) {
  const context = await browser.newContext({
    viewport: { width, height: 892 },
    deviceScaleFactor: 2,
    hasTouch: true,
    colorScheme,
  });
  context.setDefaultTimeout(8000);
  await context.grantPermissions(['clipboard-read', 'clipboard-write']);

  const page = await context.newPage();
  page.on('pageerror', (error) => assert.fail(error));

  const webroot = path.join(root, 'data/adb/modules/marvel_gsi_fix/webroot');
  await page.route(`${ORIGIN}/**`, (route) => {
    const { pathname } = new URL(route.request().url());

    if (pathname === '/internal/insets.css') {
      const body = ':root { --window-inset-top: 36px; --window-inset-bottom: 48px; }';
      return route.fulfill({ contentType: 'text/css', body });
    }
    if (pathname === '/internal/colors.css') {
      return route.fulfill({ contentType: 'text/css', body: colors });
    }

    const file = path.join(webroot, pathname);
    return route.fulfill({ contentType: TYPES[path.extname(file)], body: fs.readFileSync(file) });
  });

  // Same interface as the manager: the name of a global object, which receives the output by lines.
  await page.exposeFunction('runInFakeAndroid', (command, callback) => {
    const env = { PATH: path.join(root, 'bin') };
    const args = ['sh', '-c', command.replace('/data/adb', `${root}/data/adb`)];

    execFile('/usr/bin/busybox', args, { ...user, env, cwd: '/' }, (error, stdout, stderr) => {
      const text = stdout.replaceAll(root, '').replaceAll(os.release(), '6.1.157-android14-BakaSU');
      const lines = (output) => output.split('\n').slice(0, output.endsWith('\n') ? -1 : undefined);
      const calls = [
        ...lines(text).map((line) => `stdout.emit('data', ${JSON.stringify(line)})`),
        ...lines(stderr).map((line) => `stderr.emit('data', ${JSON.stringify(line)})`),
        ...(error ? ["emit('error', new Error())"] : []),
        `emit('exit', ${error ? error.code : 0})`,
      ];
      page.evaluate(calls.map((call) => `${callback}.${call};`).join('\n'));
    });
  });
  await page.addInitScript(() => {
    window.ksu = {
      spawn(command, args, options, callback) {
        const animating = document
          .getAnimations()
          .some(({ effect }) => effect.pseudoElement?.startsWith('::view-transition'));
        if (animating) throw new Error('A command ran during a transition, which would stutter');

        // The manager also stops the page while it opens the root shell.
        const end = performance.now() + 150;
        while (performance.now() < end);

        window.runInFakeAndroid([command, ...JSON.parse(args)].join(' '), callback);
      },
    };
  });

  await page.goto(`${ORIGIN}/index.html`);
  await page.locator('.hero').waitFor();
  return page;
}

async function main() {
  fs.mkdirSync(output, { recursive: true });

  const { backend, root } = await startBackend();
  const browser = await chromium.launch();
  const read = (file) => fs.readFileSync(path.join(root, file), 'utf8').trim();
  const config = (key) => read(`data/adb/marvel_gsi_fix/config/${key}`);

  let shots = 0;
  const shoot = async (page, name) => {
    await page.waitForTimeout(700);

    const overflow = await page.evaluate(
      () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
    );
    assert.equal(overflow, 0, `${name} scrolls sideways`);

    const text = await page.locator('body').innerText();
    assert.doesNotMatch(text, /null|undefined|NaN/, `${name} shows a missing value`);

    shots++;
    const file = `${String(shots).padStart(2, '0')}-${name}.png`;
    await page.screenshot({ path: path.join(output, file) });
    console.log(`ok      ${name}`);
  };

  try {
    const page = await openPage(browser, root);
    const tap = (name) => page.getByRole('button', { name, exact: typeof name === 'string' }).click();
    const toggle = (name) => page.getByRole('switch', { name, exact: typeof name === 'string' }).click();
    const title = (name) => page.getByRole('heading', { name, level: 1, exact: true }).waitFor();
    const dialog = page.locator('#dialog');
    const reboot = page.locator('#reboot');
    const dialogClosed = () => page.waitForFunction(() => !document.getElementById('dialog').open);

    const cssVariable = (name, value) =>
      page.waitForFunction(
        ([key, expected]) => getComputedStyle(document.documentElement).getPropertyValue(key) === expected,
        [name, value],
      );

    await cssVariable('--primary', '#81d3dd');
    await page.getByText(/security patch/).waitFor();
    await page.getByText('Stopped: SMS').waitFor();
    await shoot(page, 'home');
    await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
    await shoot(page, 'home-bottom');

    await tap('Fixes');
    await title('Fixes');
    await shoot(page, 'fixes');

    await tap(/^Tap to wake/);
    await title('Tap to wake');
    await page.getByText('gesture=4').waitFor();
    await shoot(page, 'fix');
    await toggle(/Double tap to sleep/);
    await reboot.waitFor();
    assert.equal(config('tap-wake.double_tap_sleep'), '0');
    await shoot(page, 'option-changed');
    await tap('Back');
    await title('Fixes');

    await toggle('Display');
    await page.getByText('Off after reboot').waitFor();
    assert.equal(config('display.enabled'), '0');
    await shoot(page, 'fix-turned-off');

    await tap(/^SMS/);
    await page.getByText('gave up', { exact: true }).waitFor();
    await shoot(page, 'fix-stopped');
    await page.goBack();
    await title('Fixes');

    await tap(/^Mobile network/);
    await tap('Allow 4G and 5G now');
    await page.getByText(/was GSM/).waitFor();
    assert.match(read('calls'), /set-allowed-network-types-for-users -s 0/);
    await shoot(page, 'network-allowed');
    await tap('Back');
    await title('Fixes');

    await tap('Log');
    await page.getByText('gave up', { exact: true }).waitFor();
    const messages = await page.locator('.log-message').allTextContents();
    const inOrder = ['driver mounted', 'driver patched', 'exited with code 139', 'gave up'];
    assert.deepEqual(
      messages.filter((text) => inOrder.includes(text)),
      inOrder,
    );
    await shoot(page, 'log');
    await tap('Problems');
    assert.equal(await page.locator('.log-line').count(), 2);
    await shoot(page, 'log-problems');
    await tap('Problems');
    await tap('Previous boot');
    await page.getByText('08:02:10').waitFor();
    await shoot(page, 'log-previous-boot');
    await tap('Copy');
    await page.getByText('Copied').waitFor();
    assert.match(await page.evaluate(() => navigator.clipboard.readText()), /12-28 08:02:10 I\/sms: starting/);

    await tap('Fixes');
    await tap(/^Moto gestures/);
    await toggle(/Moto gestures|Off/);
    await page.getByText(/^Active/).waitFor();
    await toggle(/Tap the back/);
    await page.waitForFunction(() => !document.querySelector('[role=switch]:disabled'));
    assert.equal(config('gestures.back-tap'), '1');
    await shoot(page, 'gestures');
    await tap('Back');
    await title('Fixes');

    await tap('Settings');
    await title('Settings');
    await shoot(page, 'settings');
    await page.getByRole('radio', { name: 'Light' }).click();
    await cssVariable('--primary', '#006971');
    await shoot(page, 'theme-light');
    await page.getByRole('radio', { name: 'Purple' }).click();
    await cssVariable('--primary', '#6c538b');
    await shoot(page, 'color-purple');
    await page.getByRole('radio', { name: 'Dark' }).click();
    await toggle(/Black background/);
    await cssVariable('--surface', '#000000');
    await shoot(page, 'theme-black');
    await page.reload();
    await title('Marvel GSI Fix');
    await cssVariable('--surface', '#000000');
    await tap('Settings');
    await toggle(/Black background/);
    await page.getByRole('radio', { name: 'Material You' }).click();
    await page.getByRole('radio', { name: 'System' }).click();
    await cssVariable('--primary', '#81d3dd');

    await tap(/^Report/);
    await page.locator('.report').waitFor();
    await shoot(page, 'report');
    await tap('Save');
    await page.getByText(/Saved to .sdcard.Download/).waitFor();
    const [saved] = fs.readdirSync(path.join(root, 'sdcard/Download'));
    assert.match(read(`sdcard/Download/${saved}`), /===== sms\.log\.old/);
    await shoot(page, 'report-saved');
    await tap('Back');
    await title('Settings');

    await tap(/Clear logs/);
    await shoot(page, 'clear-logs-dialog');
    await dialog.getByRole('button', { name: 'Clear' }).click();
    await page.getByText('Logs cleared').waitFor();
    assert.equal(read('data/adb/marvel_gsi_fix/logs/sms.log'), '');

    await reboot.click();
    await shoot(page, 'reboot-dialog');
    await page.goBack();
    await dialogClosed();
    await title('Settings');
    assert.doesNotMatch(read('calls'), /svc power reboot/, 'the back gesture must cancel');

    await tap(/Reset fixes/);
    await shoot(page, 'reset-dialog');
    await dialog.getByRole('button', { name: 'Reset' }).click();
    await page.getByText('Fixes reset').waitFor();
    assert.deepEqual(fs.readdirSync(path.join(root, 'data/adb/marvel_gsi_fix/config')), []);
    await reboot.waitFor({ state: 'hidden' });
    await shoot(page, 'fixes-reset');

    await tap(/Source code/);
    await page.waitForTimeout(300);
    assert.match(read('calls'), /am start .*github\.com\/8-six\/marvel_gsi_fix/);

    await tap(/^Check for updates/);
    await dialog.getByRole('heading', { name: 'Install v9.1?' }).waitFor();
    await shoot(page, 'update-dialog');
    await page.goBack();
    await dialogClosed();
    assert.doesNotMatch(read('calls'), /ksud module install/, 'the back gesture must cancel the update');
    await tap(/^Check for updates/);
    await dialog.getByRole('button', { name: 'Install' }).click();
    await page.getByText('Installed. Reboot to start it').waitFor();
    await reboot.waitFor();
    assert.match(read('calls'), /ksud module install/);
    await shoot(page, 'update-installed');

    await tap('Fixes');
    await toggle('Camera');
    await reboot.click();
    await dialog.getByRole('button', { name: 'Reboot' }).click();
    await page.waitForTimeout(300);
    assert.match(read('calls'), /svc power reboot/);

    // Raw taps: Playwright would wait for the animations before a click.
    const quick = await openPage(browser, root);
    const tabs = quick.locator('#nav button');
    const points = await tabs.evaluateAll((buttons) =>
      buttons.map((button) => {
        const { x, y, width, height } = button.getBoundingClientRect();
        return [x + width / 2, y + height / 2];
      }),
    );
    const tapTab = async (index, when) => {
      await quick.touchscreen.tap(...points[index]);
      await quick.waitForTimeout(80);
      assert.equal(await tabs.nth(index).getAttribute('aria-current'), 'page', `a tap was lost ${when}`);
    };

    for (const index of [1, 2, 0, 2, 1, 0]) await tapTab(index, 'during a tab change');
    const animations = await quick.evaluate(() => document.getAnimations().map((a) => a.animationName));
    assert.ok(animations.includes('tab-in'), 'a tab change is animated');

    await quick.locator('#nav').getByText('Fixes').click();
    await quick.getByRole('button', { name: /^Camera/ }).click();
    await quick.waitForTimeout(500);
    await quick.goBack();
    await quick.waitForTimeout(80);
    await tapTab(1, 'while a screen closes');
    await quick.close();
    console.log('ok      quick-taps');

    const data = path.join(root, 'data/adb/marvel_gsi_fix');
    fs.writeFileSync(path.join(data, 'config/fingerprint.enabled'), 'auto\n');
    fs.writeFileSync(path.join(data, 'state/booted/fingerprint.enabled'), 'auto\n');
    fs.writeFileSync(path.join(data, 'state/fingerprint.status'), 'off: 2 boots did not finish\n');

    const light = await openPage(browser, root, { colorScheme: 'light' });
    await shoot(light, 'light-theme-home');
    await light.getByRole('button', { name: 'Fixes' }).click();
    await light.getByRole('button', { name: /^Fingerprint/ }).click();
    await light.getByText('Off: 2 boots did not finish').waitFor();
    await shoot(light, 'light-theme-safety-switch');

    fs.writeFileSync(path.join(root, 'colors'), '');
    const managerColors = ':root { --primary: #ffb59d; --surface: #140c0a; --onSurface: #f1dfd9; }';
    const fallback = await openPage(browser, root, { colors: managerColors, width: 360 });
    const primary = await fallback.evaluate(() =>
      getComputedStyle(document.documentElement).getPropertyValue('--primary'),
    );
    assert.equal(primary.trim(), '#ffb59d', 'without colors from Android, use the ones from the manager');

    const green = await openPage(browser, root, { width: 360 });
    await shoot(green, 'no-wallpaper-colors-360px');
  } finally {
    await browser.close();
    backend.removeAllListeners('exit');
    backend.stdin.end();
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
