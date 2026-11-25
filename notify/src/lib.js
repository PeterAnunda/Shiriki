// Pure helpers for the notification worker. No network access here, so they can be tested directly.

const enc = new TextEncoder();
const dec = new TextDecoder();

export function b64urlEncode(bytes) {
  const arr = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  let bin = '';
  for (const b of arr) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function b64urlDecode(s) {
  const b64 = s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4);
  const bin = atob(b64);
  return Uint8Array.from(bin, (c) => c.charCodeAt(0));
}

export function decodeJwt(token) {
  const parts = token.split('.');
  if (parts.length !== 3) throw new Error('malformed token');
  return {
    header: JSON.parse(dec.decode(b64urlDecode(parts[0]))),
    payload: JSON.parse(dec.decode(b64urlDecode(parts[1]))),
    signed: enc.encode(`${parts[0]}.${parts[1]}`),
    signature: b64urlDecode(parts[2]),
  };
}

/**
 * Verifies a Firebase ID token and returns the user's ID.
 * [jwks] is Google's public keys for securetoken@system.gserviceaccount.com.
 */
export async function verifyIdToken(token, { projectId, jwks, now = Date.now() / 1000 }) {
  const { header, payload, signed, signature } = decodeJwt(token);
  if (header.alg !== 'RS256') throw new Error('wrong algorithm');
  const jwk = jwks.keys.find((k) => k.kid === header.kid);
  if (!jwk) throw new Error('unknown key');
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  if (!(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, signature, signed))) throw new Error('bad signature');
  if (payload.aud !== projectId) throw new Error('wrong audience');
  if (payload.iss !== `https://securetoken.google.com/${projectId}`) throw new Error('wrong issuer');
  if (typeof payload.exp !== 'number' || payload.exp < now - 30) throw new Error('expired');
  if (typeof payload.iat !== 'number' || payload.iat > now + 300) throw new Error('issued in the future');
  if (typeof payload.sub !== 'string' || payload.sub.length === 0) throw new Error('no user');
  return payload.sub;
}

function pemToBytes(pem) {
  const body = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  return Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
}

/** A signed JWT that a service account exchanges for a Google access token. */
export async function serviceAccountAssertion(sa, scope, now = Math.floor(Date.now() / 1000)) {
  const header = { alg: 'RS256', typ: 'JWT', kid: sa.private_key_id };
  const claims = { iss: sa.client_email, scope, aud: 'https://oauth2.googleapis.com/token', iat: now, exp: now + 3600 };
  const unsigned = `${b64urlEncode(enc.encode(JSON.stringify(header)))}.${b64urlEncode(enc.encode(JSON.stringify(claims)))}`;
  const key = await crypto.subtle.importKey(
    'pkcs8', pemToBytes(sa.private_key), { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign'],
  );
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, enc.encode(unsigned));
  return `${unsigned}.${b64urlEncode(sig)}`;
}

/** Turns Firestore REST "fields" into plain values. */
export function decodeFields(fields = {}) {
  const out = {};
  for (const [k, v] of Object.entries(fields)) out[k] = decodeValue(v);
  return out;
}

function decodeValue(v) {
  if ('stringValue' in v) return v.stringValue;
  if ('integerValue' in v) return Number(v.integerValue);
  if ('doubleValue' in v) return v.doubleValue;
  if ('booleanValue' in v) return v.booleanValue;
  if ('timestampValue' in v) return new Date(v.timestampValue);
  if ('nullValue' in v) return null;
  if ('arrayValue' in v) return (v.arrayValue.values ?? []).map(decodeValue);
  if ('mapValue' in v) return decodeFields(v.mapValue.fields);
  return undefined;
}

export const EVENTS = ['requested', 'accepted', 'declined', 'cancelled', 'handedOver', 'completed', 'message'];

// Which status a request must be in for each event, and who may announce it
const RULES = {
  requested: { status: 'pending', by: 'borrower' },
  accepted: { status: 'accepted', by: 'owner' },
  declined: { status: 'declined', by: 'owner' },
  cancelled: { status: 'cancelled', by: 'borrower' },
  handedOver: { status: 'active', by: 'owner' },
  completed: { status: 'completed', by: 'owner' },
  message: { status: null, by: 'either' },
};

const RECENT_MS = 2 * 60 * 1000;

/**
 * Decides whether [callerUid] may send a notification for [event] on request [r], and what it says.
 * Notifications only describe what really happened in the database, and only very recently,
 * so the endpoint can't be used to send arbitrary or repeated messages.
 * Returns { recipient, title, body, route } or { error }.
 */
export function buildNotification(r, requestId, event, callerUid, now = Date.now()) {
  const rule = RULES[event];
  if (!rule) return { error: 'unknown event' };
  const isOwner = callerUid === r.ownerId;
  const isBorrower = callerUid === r.borrowerId;
  if (!isOwner && !isBorrower) return { error: 'not part of this request' };
  if (rule.by === 'owner' && !isOwner) return { error: 'only the owner can announce this' };
  if (rule.by === 'borrower' && !isBorrower) return { error: 'only the borrower can announce this' };
  if (rule.status && r.status !== rule.status) return { error: 'request is not in that state' };

  const changedAt = event === 'message' ? r.lastMessageAt : r.updatedAt;
  if (!(changedAt instanceof Date) || now - changedAt.getTime() > RECENT_MS) return { error: 'nothing new to announce' };
  if (event === 'message' && r.lastMessageBy !== callerUid) return { error: 'the last message is not yours' };

  const recipient = isOwner ? r.borrowerId : r.ownerId;
  const sender = isOwner ? r.ownerName : r.borrowerName;
  const item = r.itemTitle;
  const lend = r.mode === 'lend';
  const texts = {
    requested: ['New request', lend ? `${sender} would like to borrow your ${item}.` : `${sender} would like your ${item}.`],
    accepted: ['Request accepted', `${sender} accepted your request for the ${item}. Arrange the pickup in the chat.`],
    declined: ['Request declined', `${sender} can't share the ${item} this time.`],
    cancelled: ['Request cancelled', `${sender} cancelled their request for your ${item}.`],
    handedOver: ['Enjoy!', `${sender} marked the ${item} as handed over to you.`],
    completed: lend ? ['Returned', `${sender} marked the ${item} as returned. Thanks for borrowing.`]
      : ['All done', `${sender} marked the ${item} as given to you.`],
    message: [`Message from ${sender}`, `About the ${item}`],
  };
  const [title, body] = texts[event];
  return { recipient, title, body, route: `/requests/${requestId}` };
}

/** The FCM HTTP v1 message for one device. */
export function fcmMessage(token, n, webOrigin) {
  return {
    message: {
      token,
      notification: { title: n.title, body: n.body },
      data: { route: n.route },
      android: { priority: 'high', notification: { channel_id: 'requests', tag: n.route } },
      webpush: { fcm_options: { link: `${webOrigin}/#${n.route}` } },
    },
  };
}
