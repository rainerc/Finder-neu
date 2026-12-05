// Lokaler Test des Lizenz-Workers ohne Netz: Paddle, Brevo und KV sind Attrappen,
// das Schlüsselpaar wird für jeden Lauf neu erzeugt.
// Aufruf: node test/run.mjs [Ausgabeordner für den Swift-Test]
import worker, { verifyPaddleSignature, compactKey } from '../src/index.js';
import { webcrypto as crypto } from 'node:crypto';
import { writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';

const b64 = buf => Buffer.from(buf).toString('base64');
const b64urlDecode = s => Buffer.from(s.replace(/-/g, '+').replace(/_/g, '/'), 'base64');

const pair = await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify']);
const privB64 = b64(await crypto.subtle.exportKey('pkcs8', pair.privateKey));
const pubRaw = new Uint8Array(await crypto.subtle.exportKey('raw', pair.publicKey));

const kv = new Map();
const env = {
  PADDLE_ENV: 'sandbox',
  PRICE_IDS: 'pri_test',
  MAIL_FROM: 'lizenz@twinpanes.com', MAIL_FROM_NAME: 'TwinPanes',
  MAIL_REPLY_TO: 'support@twinpanes.com', NOTIFY_TO: 'support@twinpanes.com',
  LICENSE_LINK: 'https://twinpanes.com/license#', LICENSE_LINK_DE: 'https://twinpanes.com/lizenz#',
  PADDLE_WEBHOOK_SECRET: 'pdl_ntfset_test_secret',
  PADDLE_API_KEY: 'test_api_key',
  LICENSE_PRIVATE_KEY: privB64,
  BREVO_API_KEY: 'test_brevo',
  LICENSES: { get: async k => kv.get(k) ?? null, put: async (k, v) => { kv.set(k, v); } }
};

const mails = [];
let customer = { id: 'ctm_1', email: 'käufer@example.com', name: 'Erika <Muster>', locale: 'de' };
globalThis.fetch = async (url, init = {}) => {
  if (url.startsWith('https://sandbox-api.paddle.com/customers/')) {
    assert.equal(init.headers.Authorization, 'Bearer test_api_key');
    return new Response(JSON.stringify({ data: customer }), { status: 200 });
  }
  if (url === 'https://api.brevo.com/v3/smtp/email') {
    assert.equal(init.headers['api-key'], 'test_brevo');
    mails.push(JSON.parse(init.body));
    return new Response('{"messageId":"x"}', { status: 201 });
  }
  throw new Error('Unerwarteter Aufruf: ' + url);
};

async function sign(body, secret = env.PADDLE_WEBHOOK_SECRET, ts = Math.floor(Date.now() / 1000)) {
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const mac = Buffer.from(await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(`${ts}:${body}`))).toString('hex');
  return `ts=${ts};h1=${mac}`;
}
async function post(event, header) {
  const body = JSON.stringify(event);
  const req = new Request('https://twinpanes.com/api/paddle-webhook', {
    method: 'POST', body, headers: { 'Paddle-Signature': header ?? await sign(body) }
  });
  return worker.fetch(req, env);
}

const txn = (id, priceId = 'pri_test') => ({
  event_type: 'transaction.completed',
  data: { id, status: 'completed', customer_id: 'ctm_1', billed_at: '2027-01-15T10:00:00Z', items: [{ price: { id: priceId }, quantity: 1 }] }
});

const results = [];
const check = (name, fn) => results.push([name, fn]);

check('ungültige Signatur -> 401', async () => {
  assert.equal((await post(txn('txn_a'), 'ts=1;h1=00')).status, 401);
  const body = JSON.stringify(txn('txn_a'));
  assert.equal((await post(txn('txn_a'), await sign(body, 'falsch'))).status, 401);
  assert.equal(mails.length, 0);
});
check('alter Zeitstempel -> 401', async () => {
  const body = JSON.stringify(txn('txn_a'));
  assert.equal((await post(txn('txn_a'), await sign(body, undefined, Math.floor(Date.now() / 1000) - 3600))).status, 401);
});
check('Signatur mit zwei h1 (Secret-Wechsel)', async () => {
  const h = await sign('x');
  assert.equal(await verifyPaddleSignature('x', h.replace(';h1=', ';h1=deadbeef;h1='), env.PADDLE_WEBHOOK_SECRET), true);
});
check('anderes Produkt -> keine Mail', async () => {
  assert.equal((await post(txn('txn_other', 'pri_fremd'))).status, 200);
  assert.equal(mails.length, 0);
});
check('Kauf -> Mail mit gültigem Schlüssel (DE)', async () => {
  const res = await post(txn('txn_01abc'));
  assert.equal(res.status, 200);
  assert.equal(mails.length, 1);
  const m = mails[0];
  assert.equal(m.to[0].email, 'käufer@example.com');
  assert.equal(m.sender.email, 'lizenz@twinpanes.com');
  assert.equal(m.replyTo.email, 'support@twinpanes.com');
  assert.equal(m.subject, 'Dein Lizenzschlüssel für TwinPanes');
  assert.equal(m.htmlContent, undefined, 'nur Textmail');
  assert.ok(m.textContent.startsWith('Hallo Erika <Muster>,'));
  assert.ok(!/[—–]/.test(m.textContent), 'Gedankenstrich im Text');
  const key = m.textContent.match(/-----BEGIN TWINPANES LICENSE-----[\s\S]+?-----END TWINPANES LICENSE-----/)[0];
  const [p, s] = compactKey(key).split('.');
  const payload = b64urlDecode(p);
  assert.ok(await crypto.subtle.verify({ name: 'Ed25519' }, pair.publicKey, b64urlDecode(s), payload));
  const lic = JSON.parse(payload.toString('utf8'));
  assert.deepEqual(lic, { v: 1, id: 'txn_01abc', e: 'käufer@example.com', n: 'Erika <Muster>', d: '2027-01-15', m: 1 });
  assert.ok(m.textContent.includes('\nhttps://twinpanes.com/lizenz#' + compactKey(key) + '\n'), 'Link auf eigener Zeile');
  if (process.argv[2]) {
    writeFileSync(process.argv[2] + '/key.txt', key);
    writeFileSync(process.argv[2] + '/pub.txt', b64(pubRaw));
    writeFileSync(process.argv[2] + '/mail.txt', m.textContent);
  }
});
check('Wiederholter Webhook -> keine zweite Mail', async () => {
  assert.equal((await post(txn('txn_01abc'))).status, 200);
  assert.equal(mails.length, 1);
});
check('Kauf ohne Namen, englisch', async () => {
  customer = { id: 'ctm_1', email: 'buyer@example.com', name: null, locale: 'en' };
  assert.equal((await post(txn('txn_02'))).status, 200);
  const m = mails.at(-1);
  assert.equal(m.subject, 'Your TwinPanes licence key');
  assert.ok(m.textContent.startsWith('Hello,'));
  assert.equal(m.to[0].name, undefined);
  assert.ok(m.textContent.includes('\nhttps://twinpanes.com/license#'), 'englischer Link');
});
check('Brevo-Fehler -> 500 und nicht als erledigt markiert', async () => {
  const orig = globalThis.fetch;
  globalThis.fetch = async (url, init) => url.includes('brevo') ? new Response('nope', { status: 401 }) : orig(url, init);
  const origErr = console.error; console.error = () => {};
  assert.equal((await post(txn('txn_03'))).status, 500);
  console.error = origErr;
  globalThis.fetch = orig;
  assert.equal(kv.has('txn:txn_03'), false);
});
check('Rückerstattung genehmigt -> Hinweis an Verkäufer, einmal', async () => {
  const n = mails.length;
  const adj = { event_type: 'adjustment.updated', data: { id: 'adj_1', action: 'refund', status: 'approved', transaction_id: 'txn_01abc', reason: 'test' } };
  assert.equal((await post(adj)).status, 200);
  assert.equal((await post(adj)).status, 200);
  assert.equal(mails.length, n + 1);
  assert.equal(mails.at(-1).to[0].email, 'support@twinpanes.com');
  assert.ok(mails.at(-1).textContent.includes('txn_01abc'));
  assert.equal(mails.at(-1).htmlContent, undefined);
});
check('Rückerstattung offen -> ignoriert', async () => {
  const n = mails.length;
  await post({ event_type: 'adjustment.created', data: { id: 'adj_2', action: 'refund', status: 'pending_approval', transaction_id: 'txn_02' } });
  assert.equal(mails.length, n);
});

check('Wöchentliche Brevo-Abfrage', async () => {
  const orig = globalThis.fetch; let seen;
  globalThis.fetch = async (url, init) => { seen = [url, init.headers['api-key']]; return new Response('{}', { status: 200 }); };
  const log = console.log; console.log = () => {};
  await worker.scheduled({}, env);
  globalThis.fetch = async () => new Response('', { status: 401 });
  await assert.rejects(worker.scheduled({}, env));
  console.log = log; globalThis.fetch = orig;
  assert.ok(seen[0].startsWith('https://api.brevo.com/v3/smtp/statistics/'));
  assert.equal(seen[1], 'test_brevo');
});

let failed = 0;
for (const [name, fn] of results) {
  try { await fn(); console.log('ok    ', name); }
  catch (e) { failed++; console.log('FEHLER', name, '\n      ', e.message); }
}
process.exit(failed ? 1 : 0);
