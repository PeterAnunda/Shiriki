// Shiriki notification worker (Cloudflare Workers).
//
// POST /notify with the caller's Firebase ID token and { requestId, event }.
// The worker reads the request itself, checks the caller may announce that event,
// and sends a push notification to the other person's devices.

import { EVENTS, buildNotification, decodeFields, fcmMessage, serviceAccountAssertion, verifyIdToken } from './lib.js';

const JWKS_URL = 'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const SCOPE = 'https://www.googleapis.com/auth/cloud-platform';
const WEB_ORIGIN = 'https://shiriki-app-c28a7.web.app';

// Kept between requests while the worker instance stays warm
let jwksCache = { keys: null, until: 0 };
let tokenCache = { token: null, until: 0 };

async function googleKeys() {
  if (jwksCache.keys && Date.now() < jwksCache.until) return jwksCache.keys;
  const res = await fetch(JWKS_URL);
  if (!res.ok) throw new Error('could not load Google keys');
  const maxAge = Number(/max-age=(\d+)/.exec(res.headers.get('cache-control') ?? '')?.[1] ?? 3600);
  jwksCache = { keys: await res.json(), until: Date.now() + maxAge * 1000 };
  return jwksCache.keys;
}

async function accessToken(env) {
  if (tokenCache.token && Date.now() < tokenCache.until) return tokenCache.token;
  const sa = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
  const assertion = await serviceAccountAssertion(sa, SCOPE);
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
  });
  if (!res.ok) throw new Error(`token exchange failed: ${res.status}`);
  const json = await res.json();
  tokenCache = { token: json.access_token, until: Date.now() + (json.expires_in - 120) * 1000 };
  return tokenCache.token;
}

function firestoreUrl(env, path) {
  return `https://firestore.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/databases/(default)/documents/${path}`;
}

async function getDoc(env, token, path) {
  const res = await fetch(firestoreUrl(env, path), { headers: { authorization: `Bearer ${token}` } });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`read ${path} failed: ${res.status}`);
  return res.json();
}

async function listDocs(env, token, path) {
  const res = await fetch(`${firestoreUrl(env, path)}?pageSize=20`, { headers: { authorization: `Bearer ${token}` } });
  if (!res.ok) throw new Error(`list ${path} failed: ${res.status}`);
  return (await res.json()).documents ?? [];
}

function cors(request, env) {
  const origin = request.headers.get('origin') ?? '';
  const allowed = env.ALLOWED_ORIGINS.split(',').some((o) => origin === o || origin.startsWith(`${o}:`));
  return allowed
    ? {
        'access-control-allow-origin': origin,
        'access-control-allow-methods': 'POST, OPTIONS',
        'access-control-allow-headers': 'authorization, content-type',
        'access-control-max-age': '86400',
        vary: 'origin',
      }
    : {};
}

function reply(status, body, headers) {
  return new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', ...headers } });
}

export default {
  async fetch(request, env) {
    const headers = cors(request, env);
    const url = new URL(request.url);
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
    if (request.method !== 'POST' || url.pathname !== '/notify') return reply(404, { error: 'not found' }, headers);

    let uid;
    try {
      const bearer = (request.headers.get('authorization') ?? '').replace(/^Bearer\s+/i, '');
      uid = await verifyIdToken(bearer, { projectId: env.FIREBASE_PROJECT_ID, jwks: await googleKeys() });
    } catch {
      return reply(401, { error: 'sign in first' }, headers);
    }

    let input;
    try {
      input = await request.json();
    } catch {
      return reply(400, { error: 'bad body' }, headers);
    }
    const { requestId, event } = input ?? {};
    if (typeof requestId !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(requestId) || !EVENTS.includes(event)) {
      return reply(400, { error: 'bad request' }, headers);
    }

    try {
      const token = await accessToken(env);
      const doc = await getDoc(env, token, `requests/${requestId}`);
      if (!doc) return reply(404, { error: 'no such request' }, headers);
      const n = buildNotification(decodeFields(doc.fields), requestId, event, uid);
      if (n.error) return reply(403, { error: n.error }, headers);

      // Respect blocks: no notifications from someone the recipient blocked
      if (await getDoc(env, token, `users/${n.recipient}/blocked/${uid}`)) return reply(200, { sent: 0 }, headers);

      const devices = await listDocs(env, token, `users/${n.recipient}/devices`);
      let sent = 0;
      for (const device of devices) {
        const fcmToken = decodeFields(device.fields).token;
        const res = await fetch(`https://fcm.googleapis.com/v1/projects/${env.FIREBASE_PROJECT_ID}/messages:send`, {
          method: 'POST',
          headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
          body: JSON.stringify(fcmMessage(fcmToken, n, WEB_ORIGIN)),
        });
        if (res.ok) {
          sent++;
        } else if (res.status === 404 || res.status === 400) {
          // The app was uninstalled or the token expired: forget this device
          await fetch(`https://firestore.googleapis.com/v1/${device.name}`, {
            method: 'DELETE',
            headers: { authorization: `Bearer ${token}` },
          });
        }
      }
      return reply(200, { sent }, headers);
    } catch (e) {
      console.error(e);
      return reply(502, { error: 'could not send' }, headers);
    }
  },
};
