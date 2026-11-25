import { before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  b64urlEncode, buildNotification, decodeFields, decodeJwt, fcmMessage, serviceAccountAssertion, verifyIdToken,
} from '../src/lib.js';

const enc = new TextEncoder();
const PROJECT = 'shiriki-app-c28a7';
let keys, jwks;

async function sign(payload, { kid = 'k1', privateKey = keys.privateKey, alg = 'RS256' } = {}) {
  const head = b64urlEncode(enc.encode(JSON.stringify({ alg, kid, typ: 'JWT' })));
  const body = b64urlEncode(enc.encode(JSON.stringify(payload)));
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', privateKey, enc.encode(`${head}.${body}`));
  return `${head}.${body}.${b64urlEncode(sig)}`;
}

const now = () => Math.floor(Date.now() / 1000);
const claims = (o = {}) => ({
  aud: PROJECT, iss: `https://securetoken.google.com/${PROJECT}`, sub: 'brian', iat: now() - 10, exp: now() + 3600, ...o,
});

before(async () => {
  keys = await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true, ['sign', 'verify'],
  );
  jwks = { keys: [{ ...(await crypto.subtle.exportKey('jwk', keys.publicKey)), kid: 'k1', alg: 'RS256', use: 'sig' }] };
});

describe('verifyIdToken', () => {
  test('accepts a valid Firebase ID token', async () => {
    assert.equal(await verifyIdToken(await sign(claims()), { projectId: PROJECT, jwks }), 'brian');
  });

  test('rejects tampering, other projects, expiry and unknown keys', async () => {
    const good = await sign(claims());
    const [h, , s] = good.split('.');
    const forged = `${h}.${b64urlEncode(enc.encode(JSON.stringify(claims({ sub: 'amina' }))))}.${s}`;
    await assert.rejects(verifyIdToken(forged, { projectId: PROJECT, jwks }), /bad signature/);
    await assert.rejects(verifyIdToken(await sign(claims({ aud: 'other' })), { projectId: PROJECT, jwks }), /audience/);
    await assert.rejects(verifyIdToken(await sign(claims({ iss: 'https://evil' })), { projectId: PROJECT, jwks }), /issuer/);
    await assert.rejects(verifyIdToken(await sign(claims({ exp: now() - 600 })), { projectId: PROJECT, jwks }), /expired/);
    await assert.rejects(verifyIdToken(await sign(claims(), { kid: 'nope' }), { projectId: PROJECT, jwks }), /unknown key/);
    await assert.rejects(verifyIdToken(await sign(claims({ sub: '' })), { projectId: PROJECT, jwks }), /no user/);
    await assert.rejects(verifyIdToken('not.a-token', { projectId: PROJECT, jwks }));
  });
});

test('serviceAccountAssertion is a valid RS256 JWT for the token endpoint', async () => {
  const pkcs8 = new Uint8Array(await crypto.subtle.exportKey('pkcs8', keys.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(String.fromCharCode(...pkcs8)).match(/.{1,64}/g).join('\n')}\n-----END PRIVATE KEY-----\n`;
  const jwt = await serviceAccountAssertion(
    { client_email: 'sa@x.iam.gserviceaccount.com', private_key: pem, private_key_id: 'abc' }, 'scope-x', 1000,
  );
  const { header, payload, signed, signature } = decodeJwt(jwt);
  assert.equal(header.alg, 'RS256');
  assert.equal(payload.iss, 'sa@x.iam.gserviceaccount.com');
  assert.equal(payload.aud, 'https://oauth2.googleapis.com/token');
  assert.equal(payload.exp, 4600);
  assert.ok(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', keys.publicKey, signature, signed));
});

test('decodeFields reads Firestore REST values', () => {
  const d = decodeFields({
    s: { stringValue: 'x' }, i: { integerValue: '3' }, b: { booleanValue: true },
    t: { timestampValue: '2026-12-01T10:00:00Z' }, a: { arrayValue: { values: [{ stringValue: 'y' }] } },
    m: { mapValue: { fields: { k: { nullValue: null } } } },
  });
  assert.deepEqual({ ...d, t: d.t.toISOString() }, { s: 'x', i: 3, b: true, t: '2026-12-01T10:00:00.000Z', a: ['y'], m: { k: null } });
});

describe('buildNotification', () => {
  const T = Date.parse('2026-12-01T10:00:00Z');
  const req = (o = {}) => ({
    ownerId: 'amina', ownerName: 'Amina', borrowerId: 'brian', borrowerName: 'Brian', itemTitle: 'Cordless drill',
    mode: 'lend', status: 'pending', updatedAt: new Date(T - 5000), ...o,
  });

  test('a new request notifies the owner', () => {
    const n = buildNotification(req(), 'r1', 'requested', 'brian', T);
    assert.deepEqual(n, {
      recipient: 'amina', title: 'New request', body: 'Brian would like to borrow your Cordless drill.', route: '/requests/r1',
    });
  });

  test('an accept notifies the borrower', () => {
    const n = buildNotification(req({ status: 'accepted' }), 'r1', 'accepted', 'amina', T);
    assert.equal(n.recipient, 'brian');
    assert.match(n.body, /Amina accepted/);
  });

  test('only the right person can announce each event', () => {
    assert.ok(buildNotification(req({ status: 'accepted' }), 'r1', 'accepted', 'brian', T).error);
    assert.ok(buildNotification(req(), 'r1', 'requested', 'amina', T).error);
    assert.ok(buildNotification(req(), 'r1', 'requested', 'carol', T).error);
  });

  test('the request must really be in that state, and recently changed', () => {
    assert.ok(buildNotification(req(), 'r1', 'accepted', 'amina', T).error);
    assert.ok(buildNotification(req({ updatedAt: new Date(T - 10 * 60000) }), 'r1', 'requested', 'brian', T).error);
    assert.ok(buildNotification(req({ updatedAt: undefined }), 'r1', 'requested', 'brian', T).error);
  });

  test('messages: only the sender of the latest message, never the text itself', () => {
    const r = req({ lastMessageAt: new Date(T - 1000), lastMessageBy: 'amina' });
    const n = buildNotification(r, 'r1', 'message', 'amina', T);
    assert.equal(n.recipient, 'brian');
    assert.equal(n.title, 'Message from Amina');
    assert.ok(buildNotification(r, 'r1', 'message', 'brian', T).error);
  });

  test('unknown events are refused', () => {
    assert.ok(buildNotification(req(), 'r1', 'hacked', 'brian', T).error);
  });
});

test('fcmMessage links to the request on web and Android', () => {
  const m = fcmMessage('tok', { title: 'T', body: 'B', route: '/requests/r1' }, 'https://shiriki-app-c28a7.web.app');
  assert.equal(m.message.token, 'tok');
  assert.equal(m.message.data.route, '/requests/r1');
  assert.equal(m.message.webpush.fcm_options.link, 'https://shiriki-app-c28a7.web.app/#/requests/r1');
});
