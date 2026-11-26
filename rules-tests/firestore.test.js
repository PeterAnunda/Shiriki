import { after, before, beforeEach, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

let env;

const profile = (overrides = {}) => ({
  displayName: 'Amina',
  areaName: 'Thika, Section 9',
  geohash: 'kzf0bt',
  lat: -1.03,
  lng: 37.07,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...overrides,
});

const item = (ownerId, overrides = {}) => ({
  ownerId,
  ownerName: 'Amina',
  title: 'Cordless drill',
  description: 'Comes with two batteries.',
  category: 'tools',
  mode: 'lend',
  photoUrls: [],
  geohash: 'kzf0bt',
  lat: -1.03,
  lng: 37.07,
  areaName: 'Thika, Section 9',
  status: 'available',
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...overrides,
});

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

async function seedItem(id, ownerId) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'items', id), item(ownerId));
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-shiriki',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
});

after(async () => {
  await env.cleanup();
});

describe('profiles', () => {
  test('a user can create their own profile', async () => {
    await assertSucceeds(setDoc(doc(db('amina'), 'users', 'amina'), profile()));
  });

  test("a user cannot create someone else's profile", async () => {
    await assertFails(setDoc(doc(db('amina'), 'users', 'brian'), profile()));
  });

  test('a profile with unknown fields is refused', async () => {
    await assertFails(setDoc(doc(db('amina'), 'users', 'amina'), profile({ phone: '+254700000000' })));
  });

  test('an exact location is refused', async () => {
    await assertFails(setDoc(doc(db('amina'), 'users', 'amina'), profile({ geohash: 'kzf0btq9x' })));
  });

  test('signed-out visitors cannot read profiles', async () => {
    await assertFails(getDoc(doc(db(null), 'users', 'amina')));
  });

  test('only the owner can delete a profile (when deleting their account)', async () => {
    await setDoc(doc(db('amina'), 'users', 'amina'), profile());
    await assertFails(deleteDoc(doc(db('brian'), 'users', 'amina')));
    await assertSucceeds(deleteDoc(doc(db('amina'), 'users', 'amina')));
  });
});

describe('items', () => {
  test('a user can post an item they own', async () => {
    await assertSucceeds(setDoc(doc(db('amina'), 'items', 'i1'), item('amina')));
  });

  test('a user cannot post an item as someone else', async () => {
    await assertFails(setDoc(doc(db('amina'), 'items', 'i1'), item('brian')));
  });

  test('new items must start as available', async () => {
    await assertFails(setDoc(doc(db('amina'), 'items', 'i1'), item('amina', { status: 'given' })));
  });

  test('titles must be 3 to 60 characters', async () => {
    await assertFails(setDoc(doc(db('amina'), 'items', 'i1'), item('amina', { title: 'ab' })));
    await assertFails(setDoc(doc(db('amina'), 'items', 'i2'), item('amina', { title: 'x'.repeat(61) })));
  });

  test('unknown categories are refused', async () => {
    await assertFails(setDoc(doc(db('amina'), 'items', 'i1'), item('amina', { category: 'cars' })));
  });

  const photo = (n) => `https://res.cloudinary.com/emlk9dsy/image/upload/v1/shiriki/items/${n}.jpg`;

  test('up to four Cloudinary photos are accepted', async () => {
    const urls = [photo(1), photo(2), photo(3), photo(4)];
    await assertSucceeds(setDoc(doc(db('amina'), 'items', 'i1'), item('amina', { photoUrls: urls })));
  });

  test('a fifth photo is refused', async () => {
    const urls = [photo(1), photo(2), photo(3), photo(4), photo(5)];
    await assertFails(setDoc(doc(db('amina'), 'items', 'i1'), item('amina', { photoUrls: urls })));
  });

  test('photos from anywhere else are refused', async () => {
    const urls = [photo(1), 'https://evil.example.com/track.gif'];
    await assertFails(setDoc(doc(db('amina'), 'items', 'i1'), item('amina', { photoUrls: urls })));
    await assertFails(setDoc(doc(db('amina'), 'items', 'i2'),
      item('amina', { photoUrls: ['https://res.cloudinary.com/someone-else/image/upload/a.jpg'] })));
  });

  test('signed-in users can read items, visitors cannot', async () => {
    await seedItem('i1', 'amina');
    await assertSucceeds(getDoc(doc(db('brian'), 'items', 'i1')));
    await assertFails(getDoc(doc(db(null), 'items', 'i1')));
  });

  test('the owner can update an item', async () => {
    await seedItem('i1', 'amina');
    await assertSucceeds(updateDoc(doc(db('amina'), 'items', 'i1'), {
      status: 'paused',
      updatedAt: serverTimestamp(),
    }));
  });

  test('updates must refresh updatedAt', async () => {
    await seedItem('i1', 'amina');
    await assertFails(updateDoc(doc(db('amina'), 'items', 'i1'), { status: 'paused' }));
  });

  test('nobody else can update or delete an item', async () => {
    await seedItem('i1', 'amina');
    await assertFails(updateDoc(doc(db('brian'), 'items', 'i1'), {
      status: 'paused',
      updatedAt: serverTimestamp(),
    }));
    await assertFails(deleteDoc(doc(db('brian'), 'items', 'i1')));
  });

  test('the owner cannot hand an item to someone else', async () => {
    await seedItem('i1', 'amina');
    await assertFails(updateDoc(doc(db('amina'), 'items', 'i1'), {
      ownerId: 'brian',
      updatedAt: serverTimestamp(),
    }));
  });

  test('the owner can delete an item', async () => {
    await seedItem('i1', 'amina');
    await assertSucceeds(deleteDoc(doc(db('amina'), 'items', 'i1')));
  });
});
