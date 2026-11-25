import { after, before, beforeEach, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

let env;

// Day keys relative to today (UTC), e.g. day(3) is three days from now
const day = (offset) => new Date(Date.now() + offset * 86400000).toISOString().slice(0, 10);

const daysBetween = (start, end) => {
  const out = [];
  for (let t = Date.parse(start); t <= Date.parse(end); t += 86400000) out.push(new Date(t).toISOString().slice(0, 10));
  return out;
};

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const lendItem = {
  ownerId: 'amina',
  ownerName: 'Amina',
  title: 'Cordless drill',
  description: '',
  category: 'tools',
  mode: 'lend',
  photoUrls: [],
  geohash: 'kzf65f',
  lat: -1.04,
  lng: 37.08,
  areaName: 'Thika',
  status: 'available',
};

const request = (overrides = {}) => ({
  itemId: 'drill',
  ownerId: 'amina',
  ownerName: 'Amina',
  borrowerId: 'brian',
  borrowerName: 'Brian',
  itemTitle: 'Cordless drill',
  itemCategory: 'tools',
  itemPhoto: '',
  mode: 'lend',
  startDay: day(2),
  endDay: day(4),
  message: 'Could I borrow it for the weekend?',
  status: 'pending',
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...overrides,
});

async function seed(path, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), path), data);
  });
}

async function seedRequest(id, overrides = {}) {
  await seed(`requests/${id}`, { ...request(overrides), createdAt: new Date(), updatedAt: new Date() });
}

/** The owner's accept: claim every day and mark the request accepted, in one batch. */
function acceptBatch(uid, id, start, end) {
  const store = db(uid);
  const batch = writeBatch(store);
  for (const d of daysBetween(start, end)) batch.set(doc(store, `items/drill/days/${d}`), { requestId: id });
  batch.update(doc(store, `requests/${id}`), { status: 'accepted', updatedAt: serverTimestamp() });
  return batch.commit();
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-shiriki',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await seed('items/drill', { ...lendItem, createdAt: new Date(), updatedAt: new Date() });
  await seed('items/novels', {
    ...lendItem, title: 'Box of novels', category: 'books', mode: 'give', createdAt: new Date(), updatedAt: new Date(),
  });
  await seed('items/paused', { ...lendItem, status: 'paused', createdAt: new Date(), updatedAt: new Date() });
});

after(async () => {
  await env.cleanup();
});

describe('creating requests', () => {
  test('a neighbour can ask to borrow an available item', async () => {
    await assertSucceeds(setDoc(doc(db('brian'), 'requests', 'r1'), request()));
  });

  test('a free item is requested without dates', async () => {
    await assertSucceeds(setDoc(doc(db('brian'), 'requests', 'r1'), request({
      itemId: 'novels', itemTitle: 'Box of novels', itemCategory: 'books', mode: 'give', startDay: '', endDay: '',
    })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r2'), request({
      itemId: 'novels', itemTitle: 'Box of novels', itemCategory: 'books', mode: 'give',
    })));
  });

  test('owners cannot request their own items', async () => {
    await assertFails(setDoc(doc(db('amina'), 'requests', 'r1'), request({ borrowerId: 'amina', borrowerName: 'Amina' })));
  });

  test('nobody can request on behalf of someone else', async () => {
    await assertFails(setDoc(doc(db('carol'), 'requests', 'r1'), request()));
  });

  test('paused items cannot be requested', async () => {
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r1'), request({ itemId: 'paused' })));
  });

  test('the request must match the item', async () => {
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r1'), request({ ownerId: 'carol' })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r2'), request({ itemTitle: 'Free car' })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r4'), request({ itemCategory: 'books' })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r3'), request({ mode: 'give', startDay: '', endDay: '' })));
  });

  test('lending is 1 to 14 days, in the near future', async () => {
    await assertSucceeds(setDoc(doc(db('brian'), 'requests', 'r1'), request({ startDay: day(1), endDay: day(14) })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r2'), request({ startDay: day(1), endDay: day(15) })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r3'), request({ startDay: day(5), endDay: day(4) })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r4'), request({ startDay: day(-5), endDay: day(-3) })));
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r5'), request({ startDay: day(120), endDay: day(121) })));
  });

  test('requests must start as pending', async () => {
    await assertFails(setDoc(doc(db('brian'), 'requests', 'r1'), request({ status: 'accepted' })));
  });
});

describe('reading requests', () => {
  test('only the owner and the borrower can read a request', async () => {
    await seedRequest('r1');
    await assertSucceeds(getDoc(doc(db('amina'), 'requests', 'r1')));
    await assertSucceeds(getDoc(doc(db('brian'), 'requests', 'r1')));
    await assertFails(getDoc(doc(db('carol'), 'requests', 'r1')));
  });
});

describe('accepting and booking days', () => {
  test('the owner accepts by claiming every day in the same batch', async () => {
    await seedRequest('r1');
    await assertSucceeds(acceptBatch('amina', 'r1', day(2), day(4)));
  });

  test('accepting without claiming the days is refused', async () => {
    await seedRequest('r1');
    await assertFails(updateDoc(doc(db('amina'), 'requests', 'r1'), { status: 'accepted', updatedAt: serverTimestamp() }));
  });

  test('two overlapping bookings cannot both be accepted', async () => {
    await seedRequest('r1', { startDay: day(2), endDay: day(4) });
    await seedRequest('r2', { borrowerId: 'carol', borrowerName: 'Carol', startDay: day(4), endDay: day(6) });
    await assertSucceeds(acceptBatch('amina', 'r1', day(2), day(4)));
    await assertFails(acceptBatch('amina', 'r2', day(4), day(6)));
  });

  test('bookings that do not overlap can both be accepted', async () => {
    await seedRequest('r1', { startDay: day(2), endDay: day(4) });
    await seedRequest('r2', { borrowerId: 'carol', borrowerName: 'Carol', startDay: day(5), endDay: day(6) });
    await assertSucceeds(acceptBatch('amina', 'r1', day(2), day(4)));
    await assertSucceeds(acceptBatch('amina', 'r2', day(5), day(6)));
  });

  test('borrowers cannot accept their own requests', async () => {
    await seedRequest('r1');
    await assertFails(acceptBatch('brian', 'r1', day(2), day(4)));
  });

  test('days outside the request cannot be claimed', async () => {
    await seedRequest('r1');
    const store = db('amina');
    const batch = writeBatch(store);
    for (const d of daysBetween(day(2), day(5))) batch.set(doc(store, `items/drill/days/${d}`), { requestId: 'r1' });
    batch.update(doc(store, 'requests/r1'), { status: 'accepted', updatedAt: serverTimestamp() });
    await assertFails(batch.commit());
  });

  test('strangers cannot claim days', async () => {
    await seedRequest('r1', { status: 'accepted' });
    await assertFails(setDoc(doc(db('carol'), `items/drill/days/${day(2)}`), { requestId: 'r1' }));
  });

  test('anyone signed in can see which days are booked', async () => {
    await seed(`items/drill/days/${day(2)}`, { requestId: 'r1' });
    await assertSucceeds(getDoc(doc(db('carol'), `items/drill/days/${day(2)}`)));
  });

  test('declining frees the days; strangers cannot free them', async () => {
    await seedRequest('r1', { status: 'accepted' });
    await seed(`items/drill/days/${day(2)}`, { requestId: 'r1' });
    await assertFails(deleteDoc(doc(db('carol'), `items/drill/days/${day(2)}`)));
    const store = db('amina');
    const batch = writeBatch(store);
    batch.delete(doc(store, `items/drill/days/${day(2)}`));
    batch.update(doc(store, 'requests/r1'), { status: 'declined', updatedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());
  });
});

describe('moving a request along', () => {
  const move = (uid, id, status) => updateDoc(doc(db(uid), 'requests', id), { status, updatedAt: serverTimestamp() });

  test('owner: accepted, handed over, returned', async () => {
    await seedRequest('r1', { status: 'accepted' });
    await assertSucceeds(move('amina', 'r1', 'active'));
    await seedRequest('r2', { status: 'active' });
    await assertSucceeds(move('amina', 'r2', 'completed'));
  });

  test('a free item goes from accepted straight to completed', async () => {
    await seedRequest('r1', { itemId: 'novels', mode: 'give', startDay: '', endDay: '', status: 'accepted' });
    await assertSucceeds(move('amina', 'r1', 'completed'));
    await assertFails(move('amina', 'r1', 'active'));
  });

  test('borrowers can cancel before handover, not after', async () => {
    await seedRequest('r1');
    await assertSucceeds(move('brian', 'r1', 'cancelled'));
    await seedRequest('r2', { status: 'accepted' });
    await assertSucceeds(move('brian', 'r2', 'cancelled'));
    await seedRequest('r3', { status: 'active' });
    await assertFails(move('brian', 'r3', 'cancelled'));
  });

  test('borrowers cannot mark items as returned', async () => {
    await seedRequest('r1', { status: 'active' });
    await assertFails(move('brian', 'r1', 'completed'));
  });

  test('finished requests stay finished', async () => {
    await seedRequest('r1', { status: 'declined' });
    await assertFails(move('amina', 'r1', 'pending'));
    await assertFails(move('amina', 'r1', 'accepted'));
  });

  test('dates and other details cannot be changed after asking', async () => {
    await seedRequest('r1');
    await assertFails(updateDoc(doc(db('brian'), 'requests', 'r1'), { endDay: day(10) }));
    await assertFails(updateDoc(doc(db('amina'), 'requests', 'r1'), { borrowerId: 'carol' }));
  });

  test('each side can only mark its own messages as seen', async () => {
    await seedRequest('r1');
    await assertSucceeds(updateDoc(doc(db('brian'), 'requests', 'r1'), { borrowerSeenAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db('brian'), 'requests', 'r1'), { ownerSeenAt: serverTimestamp() }));
  });
});

describe('messages', () => {
  test('the owner and borrower can chat', async () => {
    await seedRequest('r1');
    const msg = (uid) => ({ senderId: uid, text: 'Is Saturday morning OK?', createdAt: serverTimestamp() });
    await assertSucceeds(addDoc(collection(db('brian'), 'requests/r1/messages'), msg('brian')));
    await assertSucceeds(addDoc(collection(db('amina'), 'requests/r1/messages'), msg('amina')));
  });

  test('sending a message can update the request preview', async () => {
    await seedRequest('r1');
    const store = db('brian');
    const batch = writeBatch(store);
    batch.set(doc(collection(store, 'requests/r1/messages')), {
      senderId: 'brian', text: 'Hello', createdAt: serverTimestamp(),
    });
    batch.update(doc(store, 'requests/r1'), {
      lastMessageAt: serverTimestamp(), lastMessageBy: 'brian', updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  test('strangers cannot read or send messages', async () => {
    await seedRequest('r1');
    await seed('requests/r1/messages/m1', { senderId: 'brian', text: 'Hi', createdAt: new Date() });
    await assertFails(getDoc(doc(db('carol'), 'requests/r1/messages/m1')));
    await assertFails(addDoc(collection(db('carol'), 'requests/r1/messages'), {
      senderId: 'carol', text: 'Hi', createdAt: serverTimestamp(),
    }));
  });

  test('messages cannot pretend to be from someone else, or be edited', async () => {
    await seedRequest('r1');
    await assertFails(addDoc(collection(db('brian'), 'requests/r1/messages'), {
      senderId: 'amina', text: 'Sure, keep it', createdAt: serverTimestamp(),
    }));
    await seed('requests/r1/messages/m1', { senderId: 'brian', text: 'Hi', createdAt: new Date() });
    await assertFails(updateDoc(doc(db('brian'), 'requests/r1/messages/m1'), { text: 'Edited' }));
  });

  test('empty messages are refused', async () => {
    await seedRequest('r1');
    await assertFails(addDoc(collection(db('brian'), 'requests/r1/messages'), {
      senderId: 'brian', text: '', createdAt: serverTimestamp(),
    }));
  });
});
