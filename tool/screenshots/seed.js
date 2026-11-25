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
const hoursAgo = (h) => Timestamp.fromDate(new Date(Date.now() - h * 3600000));
const dayKey = (offset) => new Date(Date.now() + offset * 86400000).toISOString().slice(0, 10);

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

  // Requests, booked days and a chat
  const req = (id, itemId, borrower, mode, start, end, status, message, extra = {}) => {
    const item = items.find((i) => i[0] === itemId);
    const owner = people[item[1]];
    return setDoc(doc(db, 'requests', id), {
      itemId, ownerId: item[1], ownerName: owner.displayName,
      borrowerId: borrower, borrowerName: people[borrower].displayName,
      itemTitle: item[2], itemCategory: item[4], itemPhoto: '', mode,
      startDay: start, endDay: end, message, status,
      createdAt: hoursAgo(30), updatedAt: hoursAgo(1), ...extra,
    });
  };
  await req('r-drill', 'drill', 'brian', 'lend', dayKey(3), dayKey(5), 'pending',
    'Hi Amina, could I borrow the drill to put up shelves this weekend?', { updatedAt: hoursAgo(2) });
  await req('r-tent', 'tent', 'wanjiru', 'lend', dayKey(7), dayKey(9), 'accepted',
    'We are going camping in Naivasha with the kids.', {
      lastMessageAt: hoursAgo(1), lastMessageBy: 'wanjiru', ownerSeenAt: hoursAgo(5),
    });
  await req('r-projector', 'projector', 'brian', 'lend', dayKey(-1), dayKey(2), 'active',
    'Movie night for my son\'s birthday!', { updatedAt: hoursAgo(20) });
  await req('r-novels', 'novels', 'otieno', 'give', '', '', 'completed', '', { updatedAt: daysAgo(2) });
  for (const d of [7, 8, 9]) await setDoc(doc(db, `items/tent/days/${dayKey(d)}`), { requestId: 'r-tent' });
  for (const d of [-1, 0, 1, 2]) await setDoc(doc(db, `items/projector/days/${dayKey(d)}`), { requestId: 'r-projector' });
  await setDoc(doc(db, 'users/amina/blocked/otieno'), { createdAt: daysAgo(3) });
  const chat = [
    ['amina', 'Sure! It sleeps four comfortably. Pegs and a mallet are in the bag.', 4],
    ['wanjiru', 'Perfect, thank you. Could I pick it up on Friday evening?', 3],
    ['amina', 'Friday after 6pm works. I\'m near the Section 9 shops.', 2],
    ['wanjiru', 'Great, see you then. I\'ll bring it back on Sunday night.', 1],
  ];
  for (const [i, [from, text, h]] of chat.entries()) {
    await setDoc(doc(db, `requests/r-tent/messages/m${i}`), { senderId: from, text, createdAt: hoursAgo(h) });
  }
});
await env.cleanup();
console.log(`Seeded ${Object.keys(people).length} people, ${items.length} items and 4 requests`);
