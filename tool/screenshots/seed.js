// Seeds the Firestore emulator with demo neighbours and items for screenshots.
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, doc, setDoc } from 'firebase/firestore';

const BASE32 = '0123456789bcdefghjkmnpqrstuvwxyz';

function encode(lat, lng, precision) {
  let la = [-90, 90], lo = [-180, 180], out = '', bit = 0, ch = 0, even = true;
  while (out.length < precision) {
    const r = even ? lo : la, v = even ? lng : lat, mid = (r[0] + r[1]) / 2;
    if (v >= mid) { ch = ch * 2 + 1; r[0] = mid; } else { ch = ch * 2; r[1] = mid; }
    even = !even;
    if (++bit === 5) { out += BASE32[ch]; bit = 0; ch = 0; }
  }
  return out;
}

function decodeCentre(hash) {
  let la = [-90, 90], lo = [-180, 180], even = true;
  for (const c of hash) {
    const idx = BASE32.indexOf(c);
    for (let n = 4; n >= 0; n--) {
      const r = even ? lo : la, mid = (r[0] + r[1]) / 2;
      if ((idx >> n) & 1) r[0] = mid; else r[1] = mid;
      even = !even;
    }
  }
  return [(la[0] + la[1]) / 2, (lo[0] + lo[1]) / 2];
}

const place = (lat, lng) => {
  const geohash = encode(lat, lng, 6);
  const [clat, clng] = decodeCentre(geohash);
  return { geohash, lat: clat, lng: clng };
};

const daysAgo = (d) => Timestamp.fromDate(new Date(Date.now() - d * 86400000));

const people = {
  amina: { displayName: 'Amina', areaName: 'Thika, Section 9', ...place(-1.0388, 37.0834) },
  brian: { displayName: 'Brian', areaName: 'Thika, Landless', ...place(-1.0560, 37.0950) },
  wanjiru: { displayName: 'Wanjiru', areaName: 'Thika, Makongeni', ...place(-1.0300, 37.0650) },
  otieno: { displayName: 'Otieno', areaName: 'Juja, Gachororo', ...place(-1.1027, 37.0144) },
};

const items = [
  ['drill', 'amina', 'Cordless drill with two batteries', 'Bosch 18V. Comes with a set of wood and masonry bits.', 'tools', 'lend', 1],
  ['tent', 'amina', 'Camping tent for four', 'Used twice. Easy to pitch, fits in a car boot.', 'outdoor', 'lend', 3],
  ['novels', 'amina', 'Box of novels', 'About 20 paperbacks, mostly thrillers and African fiction. Take the lot.', 'books', 'give', 5],
  ['ladder', 'wanjiru', 'Aluminium step ladder, 6 steps', 'Good for ceilings and gutters.', 'tools', 'lend', 0],
  ['projector', 'wanjiru', 'Mini projector', 'HDMI and USB. Great for movie nights. Bring your own screen or a white wall.', 'electronics', 'lend', 2],
  ['chairs', 'wanjiru', 'Party chairs (set of 20)', 'Plastic, stackable. For weekend events nearby.', 'events', 'lend', 4],
  ['cooker', 'brian', 'Pressure cooker, 7 litres', 'Saves gas on githeri and beans.', 'kitchen', 'lend', 6],
  ['bike', 'otieno', 'Kids\' bicycle', 'For ages 5 to 8. Needs a new bell.', 'sports', 'give', 1],
  ['cot', 'otieno', 'Baby cot with mattress', 'Our youngest has outgrown it.', 'baby', 'give', 8],
];

const env = await initializeTestEnvironment({ projectId: 'demo-shiriki' });
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  for (const [uid, p] of Object.entries(people)) {
    await setDoc(doc(db, 'users', uid), { ...p, createdAt: daysAgo(40), updatedAt: daysAgo(40) });
  }
  for (const [id, owner, title, description, category, mode, age] of items) {
    const p = people[owner];
    await setDoc(doc(db, 'items', id), {
      ownerId: owner,
      ownerName: p.displayName,
      title,
      description,
      category,
      mode,
      photoUrls: [],
      geohash: p.geohash,
      lat: p.lat,
      lng: p.lng,
      areaName: p.areaName,
      status: 'available',
      createdAt: daysAgo(age),
      updatedAt: daysAgo(age),
    });
  }
});
await env.cleanup();
console.log(`Seeded ${Object.keys(people).length} people and ${items.length} items`);
