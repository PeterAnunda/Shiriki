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
} from 'firebase/firestore';

let env;
const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const day = (offset) => new Date(Date.now() + offset * 86400000).toISOString().slice(0, 10);

async function seed(path, data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), path), data);
  });
}

const request = {
  itemId: 'drill', ownerId: 'amina', ownerName: 'Amina', borrowerId: 'brian', borrowerName: 'Brian',
  itemTitle: 'Cordless drill', itemCategory: 'tools', itemPhoto: '', mode: 'lend',
  startDay: day(2), endDay: day(3), message: '', status: 'pending',
};

const report = (overrides = {}) => ({
  reporterId: 'brian', targetType: 'item', targetId: 'drill', reason: 'scam', details: 'Asked me to pay a deposit by M-Pesa',
  createdAt: serverTimestamp(), ...overrides,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-shiriki',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await seed('items/drill', {
    ownerId: 'amina', ownerName: 'Amina', title: 'Cordless drill', description: '', category: 'tools', mode: 'lend',
    photoUrls: [], geohash: 'kzf65f', lat: -1.04, lng: 37.08, areaName: 'Thika', status: 'available',
    createdAt: new Date(), updatedAt: new Date(),
  });
});

after(async () => {
  await env.cleanup();
});

describe('reports', () => {
  test('anyone signed in can report an item or a person', async () => {
    await assertSucceeds(addDoc(collection(db('brian'), 'reports'), report()));
    await assertSucceeds(addDoc(collection(db('brian'), 'reports'), report({ targetType: 'user', targetId: 'amina' })));
  });

  test('reports cannot be read back, edited or deleted from the app', async () => {
    await seed('reports/x', { ...report(), createdAt: new Date() });
    await assertFails(getDoc(doc(db('brian'), 'reports/x')));
    await assertFails(deleteDoc(doc(db('brian'), 'reports/x')));
  });

  test('reports must be honest about who sent them', async () => {
    await assertFails(addDoc(collection(db('brian'), 'reports'), report({ reporterId: 'carol' })));
    await assertFails(addDoc(collection(db(null), 'reports'), report()));
  });

  test('reasons come from a fixed list; you cannot report yourself', async () => {
    await assertFails(addDoc(collection(db('brian'), 'reports'), report({ reason: 'dislike' })));
    await assertFails(addDoc(collection(db('brian'), 'reports'), report({ targetType: 'user', targetId: 'brian' })));
  });
});

describe('blocking', () => {
  const block = (by, other) => setDoc(doc(db(by), `users/${by}/blocked/${other}`), { createdAt: serverTimestamp() });

  test('people manage their own block list, privately', async () => {
    await assertSucceeds(block('amina', 'brian'));
    await assertSucceeds(getDoc(doc(db('amina'), 'users/amina/blocked/brian')));
    await assertFails(getDoc(doc(db('brian'), 'users/amina/blocked/brian')));
    await assertFails(block('brian', 'brian'));
    await assertFails(setDoc(doc(db('brian'), 'users/amina/blocked/carol'), { createdAt: serverTimestamp() }));
    await assertSucceeds(deleteDoc(doc(db('amina'), 'users/amina/blocked/brian')));
  });

  test('a blocked person cannot request your items', async () => {
    await seed('users/amina/blocked/brian', { createdAt: new Date() });
    await assertFails(setDoc(doc(db('brian'), 'requests/r1'), {
      ...request, createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    }));
  });

  test('you cannot request items from someone you blocked', async () => {
    await seed('users/brian/blocked/amina', { createdAt: new Date() });
    await assertFails(setDoc(doc(db('brian'), 'requests/r1'), {
      ...request, createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    }));
  });

  test('blocking stops messages in both directions', async () => {
    await seed('requests/r1', { ...request, createdAt: new Date(), updatedAt: new Date() });
    const msg = (uid) => ({ senderId: uid, text: 'Hello', createdAt: serverTimestamp() });
    await assertSucceeds(addDoc(collection(db('brian'), 'requests/r1/messages'), msg('brian')));
    await seed('users/amina/blocked/brian', { createdAt: new Date() });
    await assertFails(addDoc(collection(db('brian'), 'requests/r1/messages'), msg('brian')));
    await assertFails(addDoc(collection(db('amina'), 'requests/r1/messages'), msg('amina')));
  });
});

describe('devices and account deletion', () => {
  test('people register their own devices for notifications', async () => {
    const device = { token: 'f'.repeat(140), platform: 'android', updatedAt: serverTimestamp() };
    await assertSucceeds(setDoc(doc(db('amina'), 'users/amina/devices/d1'), device));
    await assertFails(setDoc(doc(db('brian'), 'users/amina/devices/d2'), device));
    await assertFails(getDoc(doc(db('brian'), 'users/amina/devices/d1')));
    await assertFails(setDoc(doc(db('amina'), 'users/amina/devices/d3'), { ...device, platform: 'ios' }));
  });

  test('people can delete their own profile, not anyone else\'s', async () => {
    await seed('users/amina', {
      displayName: 'Amina', areaName: 'Thika', geohash: 'kzf65f', lat: -1.04, lng: 37.08,
      createdAt: new Date(), updatedAt: new Date(),
    });
    await assertFails(deleteDoc(doc(db('brian'), 'users/amina')));
    await assertSucceeds(deleteDoc(doc(db('amina'), 'users/amina')));
  });
});
