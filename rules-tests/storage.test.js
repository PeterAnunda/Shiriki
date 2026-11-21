import { after, before, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { ref, uploadBytes } from 'firebase/storage';

let env;
const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0]);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-shiriki',
    storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8') },
  });
});

after(async () => {
  await env.cleanup();
});

const storage = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).storage();

describe('item photos', () => {
  test('owners can upload photos to their own folder', async () => {
    await assertSucceeds(uploadBytes(ref(storage('amina'), 'items/amina/i1/0.jpg'), jpeg, { contentType: 'image/jpeg' }));
  });

  test("nobody can upload into someone else's folder", async () => {
    await assertFails(uploadBytes(ref(storage('brian'), 'items/amina/i1/0.jpg'), jpeg, { contentType: 'image/jpeg' }));
  });

  test('only images are accepted', async () => {
    await assertFails(uploadBytes(ref(storage('amina'), 'items/amina/i1/0.pdf'), jpeg, { contentType: 'application/pdf' }));
  });

  test('files of 5 MB or more are refused', async () => {
    const big = new Uint8Array(5 * 1024 * 1024);
    await assertFails(uploadBytes(ref(storage('amina'), 'items/amina/i1/1.jpg'), big, { contentType: 'image/jpeg' }));
  });

  test('signed-out visitors cannot upload', async () => {
    await assertFails(uploadBytes(ref(storage(null), 'items/amina/i1/2.jpg'), jpeg, { contentType: 'image/jpeg' }));
  });
});
