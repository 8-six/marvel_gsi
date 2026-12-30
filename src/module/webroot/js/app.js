import { appearance, changeAppearance, colorOf, readWallpaperColors } from './appearance.js';
import { FIXES } from './fixes.js';
import { icon } from './icons.js';
import { logView } from './log.js';
import {
  changeSetting,
  checkUpdate,
  forgetLogs,
  installUpdate,
  isAvailable,
  load,
  parse,
  preload,
  readStatus,
  run,
} from './module.js';
import { PALETTES } from './palettes.js';
import { confirm, fade, goBack, openTab, push, quiet, start } from './router.js';
import {
  actionItem,
  chip,
  el,
  group,
  iconButton,
  item,
  itemText,
  segments,
  snackbar,
  subheader,
  switchButton,
  warning,
} from './ui.js';

const $ = (id) => document.getElementById(id);

const TABS = [
  { screen: 'home', name: 'Home', icon: 'home' },
  { screen: 'fixes', name: 'Fixes', icon: 'tune' },
  { screen: 'log', name: 'Log', icon: 'description' },
  { screen: 'settings', name: 'Settings', icon: 'settings' },
];

const SCREENS = {
  home: drawHome,
  fixes: drawFixes,
  fix: drawFix,
  log: drawLog,
  settings: drawSettings,
  report: drawReport,
};

let status;
let device;
let logOptions = { old: false, problemsOnly: false };
let statusListeners = [];
let update = { busy: false, text: '' };

/** Runs an action and shows its error, if any. */
async function attempt(action) {
  try {
    await action();
  } catch (error) {
    snackbar(error.message);
  }
}

/** Runs now and again whenever the status changes, until another screen opens. */
function onStatus(listener) {
  statusListeners.push(listener);
  listener();
}

const refreshStatus = async () => setStatus(await readStatus());

function setStatus(value) {
  status = value;
  statusListeners.forEach((listener) => listener());
  drawReboot();
}

function drawReboot() {
  $('reboot').hidden = status.changed.length === 0 && !status.firstBoot && !status.updated;
}

function draw(route) {
  statusListeners = [];
  const isTab = TABS.some(({ screen }) => screen === route.screen);

  document.body.classList.toggle('with-nav', isTab);
  document.body.classList.remove('small-title');
  for (const button of $('nav').children) {
    button.setAttribute('aria-current', button.dataset.screen === route.screen ? 'page' : 'false');
  }

  SCREENS[route.screen](route);
}

function drawPage({ title, actions = [] }, ...content) {
  const isTab = document.body.classList.contains('with-nav');
  const headline = el('h1', {}, title);

  $('app-bar').replaceChildren(
    ...(isTab ? [] : [iconButton('arrow_back', 'Back', goBack)]),
    el('span', { className: 'app-bar-title', 'aria-hidden': true }, title),
    ...actions,
  );
  $('page').replaceChildren(el('div', {}, el('div', { className: 'headline' }, headline), ...content));

  headlineObserver.disconnect();
  headlineObserver.observe(headline);
}

const headlineObserver = new IntersectionObserver(
  ([entry]) => $('app-bar').classList.toggle('scrolled', !entry.isIntersecting),
  { rootMargin: '-80px 0px 0px' },
);

const loading = () => el('div', { className: 'loading', role: 'progressbar', 'aria-label': 'Loading' });

function askReboot() {
  confirm({
    name: 'restart_alt',
    title: 'Reboot now?',
    text: 'Unsaved work in other apps will be lost.',
    action: 'Reboot',
    onconfirm: () => attempt(() => run('reboot')),
  });
}

const STATES = {
  active: 'Active',
  pending: 'Waiting',
  inactive: 'Not in use',
  error: 'Stopped',
  off: 'Off',
};

const isOn = (fix) => status.config(`${fix.id}.enabled`) === '1';

/** The module sets "auto" when it turns a fix off after failed boots. */
const isBroken = (fix) =>
  status.config(`${fix.id}.enabled`) === 'auto' || (isOn(fix) && status.fix(fix.id).state === 'error');

const hasChange = (fix) => status.changed.some((key) => key.startsWith(`${fix.id}.`));

function describe(fix) {
  if (status.changed.includes(`${fix.id}.enabled`)) return `${isOn(fix) ? 'On' : 'Off'} after reboot`;
  if (hasChange(fix)) return 'Options change after reboot';

  const { state, reason } = status.fix(fix.id);
  const name = STATES[state] ?? 'Starts after reboot';
  return reason ? `${name}: ${reason}` : name;
}

const needsAttention = (fix) =>
  hasChange(fix) || isBroken(fix) || ['pending', 'inactive'].includes(status.fix(fix.id).state);

const change = async (key, value) => setStatus(await changeSetting(key, value));

function drawFixes() {
  const fixes = FIXES.toSorted((a, b) => isBroken(b) - isBroken(a));
  drawPage({ title: 'Fixes' }, group(...fixes.map(fixItem)));
}

function fixItem(fix) {
  const detail = el('span', { className: 'item-detail' });
  const open = el(
    'button',
    { className: 'item-main', onclick: () => push({ screen: 'fix', id: fix.id }) },
    icon(fix.icon),
    el('span', { className: 'item-text' }, el('span', { className: 'item-title' }, fix.name), detail),
  );

  const toggle = switchButton('item-switch', isOn(fix), (value) => change(`${fix.id}.enabled`, value));
  toggle.setAttribute('aria-label', fix.name);

  onStatus(() => {
    detail.textContent = needsAttention(fix) ? describe(fix) : fix.about;
    detail.classList.toggle('error', isBroken(fix));
  });

  return el('div', { className: 'split-item' }, open, toggle);
}

function drawFix({ id }) {
  const fix = FIXES.find((candidate) => candidate.id === id);
  const log = el('div', {}, loading());
  const readLog = () => load(['log', fix.id], (text) => log.replaceChildren(logView(text)));

  const state = el('span', { className: 'hero-title' });
  const mainSwitch = switchButton(
    'hero',
    isOn(fix),
    (value) => change(`${fix.id}.enabled`, value),
    icon(fix.icon),
    el('span', { className: 'item-text' }, state, el('span', { className: 'hero-detail' }, fix.about)),
  );
  onStatus(() => {
    state.textContent = describe(fix);
    mainSwitch.classList.toggle('broken', isBroken(fix));
  });

  const options = fix.options.map(({ key, name, about }) =>
    switchButton('item', status.config(key) === '1', (value) => change(key, value), itemText(name, about)),
  );

  drawPage(
    { title: fix.name },
    mainSwitch,
    ...(options.length > 0 ? [subheader('Options'), group(...options)] : []),
    fix.action ? fixAction(fix, readLog) : null,
    subheader('Log'),
    log,
  );

  attempt(readLog);
}

function fixAction(fix, onfinish) {
  const act = () =>
    attempt(async () => {
      button.disabled = true;

      try {
        await run(fix.action.command);
        await refreshStatus();
        await onfinish();
      } finally {
        button.disabled = !isOn(fix);
      }
    });

  const button = el('button', { className: 'tonal-button', onclick: act }, icon(fix.action.icon), fix.action.name);
  onStatus(() => (button.disabled = !isOn(fix)));

  return el('div', { className: 'item-action' }, button);
}

async function copy(text) {
  try {
    await navigator.clipboard.writeText(text);
    snackbar('Copied');
  } catch {
    snackbar('Could not copy');
  }
}

const saveReport = () => attempt(async () => snackbar(`Saved to ${await run('export')}`));

function drawLog() {
  const chips = el('div', { className: 'chips' });
  const content = el('div');
  let text = '';

  const select = (options) => () => {
    const reload = options.old !== undefined && options.old !== logOptions.old;
    logOptions = { ...logOptions, ...options };
    drawChips();

    if (reload) {
      attempt(readLog);
    } else {
      drawLines();
    }
  };

  const drawChips = () => {
    const { old, problemsOnly } = logOptions;

    chips.replaceChildren(
      chip('This boot', !old, select({ old: false })),
      chip('Previous boot', old, select({ old: true })),
      chip('Problems', problemsOnly, select({ problemsOnly: !problemsOnly })),
    );
  };

  const drawLines = () =>
    content.replaceChildren(logView(text, { showSource: true, problemsOnly: logOptions.problemsOnly }));

  const readLog = () => {
    content.replaceChildren(loading());
    const { old } = logOptions;

    return load(['log', 'all', ...(old ? ['old'] : [])], (answer) => {
      if (old !== logOptions.old) return;
      text = answer;
      drawLines();
    });
  };

  drawPage(
    {
      title: 'Log',
      actions: [iconButton('content_copy', 'Copy', () => copy(text))],
    },
    chips,
    content,
  );

  drawChips();
  attempt(readLog);
}

function drawHome() {
  const content = el('div', {}, loading());
  drawPage(
    { title: 'Marvel GSI Fix', actions: [iconButton('restart_alt', 'Reboot', askReboot)] },
    moduleState(),
    content,
  );
  document.body.classList.add('small-title');

  attempt(() =>
    load(['device'], (text) => {
      device = parse(text);
      content.replaceChildren(deviceFacts());
    }),
  );
}

function moduleState() {
  const card = el('div', { className: 'hero' });

  onStatus(() => {
    const broken = FIXES.filter(isBroken);
    const title = status.firstBoot ? 'Reboot to start' : broken.length > 0 ? 'Needs attention' : 'Working';
    const detail =
      broken.length > 0
        ? `Stopped: ${broken.map(({ name }) => name).join(', ')}`
        : `${FIXES.filter(isOn).length} of ${FIXES.length} fixes on`;

    card.classList.toggle('broken', broken.length > 0);
    card.replaceChildren(
      icon(broken.length > 0 ? 'warning' : 'check_circle'),
      el(
        'span',
        { className: 'item-text' },
        el('span', { className: 'hero-title' }, title, el('span', { className: 'badge' }, status.version)),
        el('span', { className: 'hero-detail' }, detail),
      ),
    );
  });

  return card;
}

const GENERATIONS = { NR: '5G', LTE: '4G', UMTS: '3G', GSM: '2G' };

function simText(types) {
  const names = Object.keys(GENERATIONS).filter((type) => types.split('|').includes(type));
  return names.length > 0 ? names.map((type) => GENERATIONS[type]).join(', ') : 'No answer';
}

function imsText() {
  if (device.get('network.ims_qualcomm') === 'true') return 'Qualcomm';
  if (device.get('network.ims_rom') === 'true') return 'ROM';
  return 'Not set';
}

function deviceFacts() {
  const totalMemory = device.get('memory.total_mb');
  const usedMemory = totalMemory - device.get('memory.available_mb');
  const gigabytes = (megabytes) => (megabytes / 1024).toFixed(1);
  const battery = device.get('battery.level');
  const warnings = device.all('warning');
  const untested = device.get('device.firmware') === 'tested' ? '' : ' (not tested with this module)';

  return el(
    'div',
    {},
    ...(warnings.length > 0 ? [subheader('Warnings'), group(...warnings.map(warning))] : []),

    subheader('Device'),
    group(
      item(null, 'Model', device.get('device.model')),
      item(null, 'Battery', `${battery}%, ${device.get('battery.temperature')} °C`),
      item(null, 'Memory', `${gigabytes(usedMemory)} of ${gigabytes(totalMemory)} GB`),
      item(null, 'Android', `${device.get('device.android')}, security patch ${device.get('device.patch')}`),
      item(null, 'ROM', device.get('device.rom')),
      item(null, 'Firmware', device.get('device.vendor') + untested),
      item(null, 'Kernel', device.get('device.kernel')),
      item(null, 'Added to the boot time', `${device.get('module.post_fs_data_seconds') || 0} s`),
    ),

    subheader('Mobile network'),
    group(
      item(null, 'SIM 1', simText(device.get('network.sim1'))),
      item(null, 'SIM 2', simText(device.get('network.sim2'))),
      item(null, 'VoLTE service', imsText()),
    ),
  );
}

const THEMES = [
  ['system', 'System'],
  ['light', 'Light'],
  ['dark', 'Dark'],
];

function drawSettings() {
  const look = group();

  const change = (values) =>
    fade(() => {
      changeAppearance(values);
      drawLook();
    });

  const colorButton = (color, name) => {
    const selected = color === appearance.color;
    const style = `background: ${colorOf(color, 'primary')}; color: ${colorOf(color, 'onPrimary')}`;
    const mark = selected ? 'check' : color === 'wallpaper' ? 'wallpaper' : null;

    return el(
      'button',
      { className: 'color', role: 'radio', 'aria-checked': selected, onclick: () => change({ color }) },
      el('span', { className: 'color-sample', style }, mark ? icon(mark) : null),
      name,
    );
  };

  const drawLook = () =>
    look.replaceChildren(
      el(
        'div',
        { className: 'segments-item' },
        segments('Theme', THEMES, appearance.theme, (theme) => change({ theme })),
      ),
      el(
        'div',
        { className: 'colors', role: 'radiogroup', 'aria-label': 'Color' },
        colorButton('wallpaper', 'Material You'),
        ...Object.entries(PALETTES).map(([color, { name }]) => colorButton(color, name)),
      ),
      switchButton(
        'item',
        appearance.black,
        (black) => changeAppearance({ black }),
        itemText('Black background', 'In the dark theme'),
      ),
    );

  drawLook();
  drawPage(
    { title: 'Settings' },
    subheader('Appearance'),
    look,

    subheader('Module'),
    group(
      actionItem('description', 'Report', 'Copy or save it to ask for help', () => push({ screen: 'report' })),
      actionItem('delete_sweep', 'Clear logs', null, askClearLogs),
      actionItem('settings_backup_restore', 'Reset fixes', 'Back to the defaults', askReset),
    ),

    subheader('About'),
    group(
      actionItem('releases', 'Version', status.version, () => attempt(() => run('open', 'releases'))),
      updateItem(),
      actionItem('code', 'Source code', 'github.com/8-six/marvel_gsi_fix', () => attempt(() => run('open', 'source'))),
    ),
  );
}

/** The update continues if another screen opens, so its text is not kept in the item. */
function setUpdate(busy, text = '') {
  update = { busy, text };
  statusListeners.forEach((listener) => listener());
}

async function duringUpdate(text, action) {
  setUpdate(true, text);

  try {
    setUpdate(false, await action());
  } catch (error) {
    setUpdate(false);
    snackbar(error.message);
  }
}

function updateItem() {
  const detail = el('span', { className: 'item-detail' });

  const install = () =>
    duringUpdate('Downloading and installing', async () => {
      setStatus(await installUpdate());
    });

  const check = () =>
    duringUpdate('Checking', async () => {
      const version = await checkUpdate();
      if (!version) return 'Up to date';

      if (button.isConnected) {
        confirm({
          name: 'download',
          title: `Install ${version}?`,
          text: 'Downloads it from GitHub. The new version starts after a reboot.',
          action: 'Install',
          onconfirm: install,
        });
      }
      return `${version} is available`;
    });

  const button = el(
    'button',
    { className: 'item', onclick: check },
    icon('download'),
    el('span', { className: 'item-text' }, el('span', { className: 'item-title' }, 'Check for updates'), detail),
  );

  onStatus(() => {
    button.disabled = update.busy || status.updated;
    detail.textContent = status.updated ? 'Installed. Reboot to start it' : update.text;
  });

  return button;
}

function drawReport() {
  const content = el('div', {}, loading());
  let text = '';

  drawPage(
    {
      title: 'Report',
      actions: [iconButton('content_copy', 'Copy', () => copy(text)), iconButton('download', 'Save', saveReport)],
    },
    content,
  );

  attempt(() =>
    load(['report'], (answer) => {
      text = answer;
      content.replaceChildren(el('pre', { className: 'report' }, text));
    }),
  );
}

function askClearLogs() {
  confirm({
    name: 'delete_sweep',
    title: 'Clear logs?',
    text: 'Deletes the logs of this boot and the previous one.',
    action: 'Clear',
    onconfirm: () =>
      attempt(async () => {
        await run('clear-logs');
        forgetLogs();
        snackbar('Logs cleared');
      }),
  });
}

function askReset() {
  confirm({
    name: 'settings_backup_restore',
    title: 'Reset fixes?',
    text: 'Sets all fixes and options to their defaults.',
    action: 'Reset',
    onconfirm: () =>
      attempt(async () => {
        await run('restore-defaults');
        await refreshStatus();
        snackbar('Fixes reset');
      }),
  });
}

async function main() {
  $('nav').replaceChildren(
    ...TABS.map(({ screen, name, icon: iconName }) =>
      el(
        'button',
        { 'data-screen': screen, onclick: () => openTab(screen) },
        el('span', { className: 'nav-icon' }, icon(iconName)),
        el('span', { className: 'nav-name' }, name),
      ),
    ),
  );
  $('reboot').append(icon('restart_alt'), 'Reboot');
  $('reboot').addEventListener('click', askReboot);

  if (!isAvailable()) throw new Error('Open this from the KernelSU manager.');

  await refreshStatus();
  start(draw, { screen: 'home' });

  document.addEventListener('visibilitychange', () => {
    if (!document.hidden) attempt(refreshStatus);
  });
  await quiet();
  await readWallpaperColors();
  await preload();
}

main().catch((error) => $('page').replaceChildren(warning(error.message)));
