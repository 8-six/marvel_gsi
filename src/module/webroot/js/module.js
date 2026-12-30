// Runs cli.sh as root through the "ksu" object that the manager adds to the page.

const CLI = '/data/adb/modules/marvel_gsi_fix/cli.sh';

let calls = 0;

export const isAvailable = () => typeof window.ksu?.exec === 'function';

/** Every argument is a fixed name from this app, never free text. */
export function run(...args) {
  if (args.some((arg) => !/^[a-z0-9._-]+$/.test(arg))) {
    return Promise.reject(new Error(`Invalid argument: ${args.join(' ')}`));
  }

  return new Promise((resolve, reject) => {
    const callback = `marvel_callback_${calls++}`;

    window[callback] = (code, stdout, stderr) => {
      delete window[callback];

      if (code === 0) {
        resolve(stdout.trimEnd());
      } else {
        reject(new Error(stderr.trim() || `Exit code ${code}`));
      }
    };

    window.ksu.exec(`sh ${CLI} ${args.join(' ')}`, '{}', callback);
  });
}

/** Reads key=value lines. A key can repeat, so every value is a list. */
function parse(text) {
  const values = {};

  for (const line of text.split('\n')) {
    const separator = line.indexOf('=');
    if (separator < 0) continue;

    const key = line.slice(0, separator);
    (values[key] ??= []).push(line.slice(separator + 1));
  }

  return {
    get: (key) => values[key]?.[0] ?? '',
    all: (key) => values[key] ?? [],
  };
}

export async function readStatus() {
  const values = parse(await run('status'));

  return {
    version: values.get('version'),
    firstBoot: values.get('first_boot') === '1',
    changed: values.all('changed'),
    config: (key) => values.get(`config.${key}`),

    fix(id) {
      const [state, ...reason] = values.get(`status.${id}`).split(': ');
      return { state, reason: reason.join(': ') };
    },
  };
}

export async function readDevice() {
  return parse(await run('device'));
}
