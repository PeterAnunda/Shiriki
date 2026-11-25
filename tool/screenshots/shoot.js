// Opens the web build (running against the emulators) and saves screenshots of each screen.
import { mkdirSync } from 'node:fs';
import { chromium } from 'playwright';

const base = process.env.APP_URL ?? 'http://localhost:8000';
const out = process.env.OUT_DIR ?? 'shots';
mkdirSync(out, { recursive: true });

// [file name, signed-in user (or none), route]
const screens = [
  ['01-sign-in', null, '/sign-in'],
  ['02-setup', 'newcomer', '/setup'],
  ['03-nearby', 'brian', '/'],
  ['04-item', 'brian', '/items/projector'],
  ['05-item-owner', 'amina', '/items/drill'],
  ['06-my-items', 'amina', '/mine'],
  ['07-post-item', 'amina', '/items/new'],
  ['08-profile', 'amina', '/profile'],
  ['09-requests-received', 'amina', '/requests'],
  ['10-request-new', 'amina', '/requests/r-drill'],
  ['11-request-chat', 'amina', '/requests/r-tent'],
  ['12-item-booked', 'brian', '/items/tent'],
  ['13-ask-to-borrow', 'brian', '/items/tent/request'],
  ['14-item-requested', 'brian', '/items/drill'],
  ['15-privacy', null, '/privacy'],
  ['16-blocked', 'amina', '/profile/blocked'],
];

const sizes = { phone: { width: 390, height: 844 }, desktop: { width: 1280, height: 800 } };

const browser = await chromium.launch();
for (const [size, viewport] of Object.entries(sizes)) {
  for (const [name, user, route] of screens) {
    // A fresh context per screen, so sign-in state never carries over
    const context = await browser.newContext({ viewport, deviceScaleFactor: 2 });
    const page = await context.newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message));
    const query = user ? `?as=${user}` : '';
    try {
      // Firestore keeps a connection open, so wait for load plus time to render rather than network idle
      await page.goto(`${base}/${query}#${route}`, { waitUntil: 'load', timeout: 60000 });
      await page.waitForSelector('flt-glass-pane, flutter-view', { state: 'attached', timeout: 30000 });
      await page.waitForTimeout(6000);
      await page.screenshot({ path: `${out}/${size}-${name}.png` });
    } catch (e) {
      errors.push(`screenshot failed: ${e.message.split('\n')[0]}`);
    }
    if (errors.length) console.log(`${size}-${name}: ${errors.join(' | ')}`);
    await context.close();
  }
}
await browser.close();
console.log('Screenshots saved to', out);
