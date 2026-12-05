// TwinPanes-Lizenz-Worker
//
// Nimmt Paddle-Webhooks entgegen:
//   transaction.completed  -> Lizenzschlüssel (Ed25519) erzeugen und per Brevo an den Käufer schicken
//   adjustment.created/updated (Rückerstattung genehmigt) -> Hinweis-Mail an den Verkäufer
//
// Secrets (wrangler secret put …), nie im Repo:
//   PADDLE_WEBHOOK_SECRET   Secret der Paddle-Benachrichtigung (pdl_ntfset_…)
//   PADDLE_API_KEY          Paddle-API-Schlüssel, nur Lesen: Customers, Transactions, Adjustments
//   LICENSE_PRIVATE_KEY     Ed25519, PKCS#8 DER als Base64
//   BREVO_API_KEY           Brevo-API-Schlüssel (Transaktionsmails)
// Variablen und KV-Bindung: siehe wrangler.toml

const LICENSE_FORMAT = 1;
const MAX_SIGNATURE_AGE = 5 * 60; // Sekunden

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname !== '/api/paddle-webhook') return new Response('Not found', { status: 404 });
    if (request.method !== 'POST') return new Response('Method not allowed', { status: 405 });

    const raw = await request.text();
    const ok = await verifyPaddleSignature(raw, request.headers.get('Paddle-Signature'), env.PADDLE_WEBHOOK_SECRET);
    if (!ok) return new Response('Invalid signature', { status: 401 });

    let event;
    try { event = JSON.parse(raw); } catch { return new Response('Bad JSON', { status: 400 }); }

    try {
      let res;
      switch (event.event_type) {
        case 'transaction.completed':
          res = await handleTransaction(event.data, env); break;
        case 'adjustment.created':
        case 'adjustment.updated':
          res = await handleAdjustment(event.data, env); break;
        default:
          res = new Response('Ignored', { status: 200 });
      }
      // Protokoll ohne Personendaten: Ereignis, Paddle-ID, Ergebnis.
      console.log(event.event_type, event.data?.id, res.status, await res.clone().text());
      return res;
    } catch (e) {
      // 5xx: Paddle versucht es später noch einmal.
      console.error(event.event_type, event.data?.id, e?.message ?? e);
      return new Response('Error', { status: 500 });
    }
  },

  // Wöchentlicher Zeitauslöser (wrangler.toml [triggers]): Ein Brevo-API-Schlüssel
  // verfällt nach 90 Tagen ohne Benutzung. Eine kleine Statistik-Abfrage hält ihn aktiv;
  // schlägt sie fehl, erscheint das als Fehler im Cloudflare-Protokoll.
  async scheduled(controller, env) {
    await brevoKeepAlive(env);
  }
};

export async function brevoKeepAlive(env) {
  const res = await fetch('https://api.brevo.com/v3/smtp/statistics/aggregatedReport?days=7', {
    headers: { 'api-key': env.BREVO_API_KEY, accept: 'application/json' }
  });
  if (!res.ok) throw new Error(`Brevo-Abfrage fehlgeschlagen: HTTP ${res.status}`);
  console.log('Brevo-Schlüssel aktiv');
}

// ---------- Paddle-Signatur ----------
// Header: "ts=1671552777;h1=<hex>" (bei Secret-Wechsel auch mehrere h1).
// Signiert wird "<ts>:<roher Body>" mit HMAC-SHA256.
export async function verifyPaddleSignature(raw, header, secret, now = Date.now() / 1000) {
  if (!header || !secret) return false;
  const parts = header.split(';').map(p => p.trim().split('='));
  const ts = parts.find(([k]) => k === 'ts')?.[1];
  const sigs = parts.filter(([k]) => k === 'h1').map(([, v]) => v);
  if (!ts || !sigs.length || !/^\d+$/.test(ts)) return false;
  if (Math.abs(now - Number(ts)) > MAX_SIGNATURE_AGE) return false;
  const key = await crypto.subtle.importKey('raw', enc(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const mac = hex(await crypto.subtle.sign('HMAC', key, enc(`${ts}:${raw}`)));
  return sigs.some(s => timingSafeEqual(s.toLowerCase(), mac));
}

// ---------- Kauf ----------
async function handleTransaction(txn, env) {
  const priceIds = (env.PRICE_IDS || '').split(',').map(s => s.trim()).filter(Boolean);
  const item = txn.items?.find(i => priceIds.includes(i.price?.id ?? i.price_id));
  if (!item) return new Response(`No TwinPanes item (${(txn.items || []).map(i => i.price?.id ?? i.price_id).join(',')})`, { status: 200 });

  const doneKey = `txn:${txn.id}`;
  if (await env.LICENSES.get(doneKey)) return new Response('Already sent', { status: 200 });

  const customer = await paddleGet(env, `/customers/${txn.customer_id}`);
  const email = customer.email;
  if (!email) throw new Error('Kunde ohne E-Mail');
  const name = (customer.name || '').trim();
  const locale = (customer.locale || '').toLowerCase().startsWith('de') ? 'de' : 'en';

  const license = {
    v: LICENSE_FORMAT,
    id: txn.id,
    e: email,
    ...(name ? { n: name } : {}),
    d: (txn.billed_at || txn.created_at || new Date().toISOString()).slice(0, 10),
    m: 1
  };
  const key = await signLicense(license, env.LICENSE_PRIVATE_KEY);
  const mail = licenseMail({ locale, name, email, license, key, linkBase: (locale === 'de' && env.LICENSE_LINK_DE) || env.LICENSE_LINK });

  await sendMail(env, { to: email, toName: name || undefined, ...mail });
  await env.LICENSES.put(doneKey, JSON.stringify({ sent: new Date().toISOString() }));
  return new Response('Sent', { status: 200 });
}

// ---------- Rückerstattung ----------
async function handleAdjustment(adj, env) {
  if (adj.action !== 'refund' || adj.status !== 'approved') return new Response('Ignored', { status: 200 });
  const doneKey = `adj:${adj.id}`;
  if (await env.LICENSES.get(doneKey)) return new Response('Already notified', { status: 200 });

  const text = [
    'Paddle hat eine Rückerstattung genehmigt.',
    '',
    `Lizenz-ID (Transaktion): ${adj.transaction_id}`,
    `Erstattung: ${adj.id}`,
    `Grund: ${adj.reason || '(keiner angegeben)'}`,
    '',
    'Zum Sperren die Lizenz-ID in die Sperrliste der App aufnehmen (wirkt ab der nächsten Version).'
  ].join('\n');
  await sendMail(env, {
    to: env.NOTIFY_TO,
    subject: `TwinPanes: Rückerstattung ${adj.transaction_id}`,
    text
  });
  await env.LICENSES.put(doneKey, JSON.stringify({ notified: new Date().toISOString(), txn: adj.transaction_id }));
  return new Response('Notified', { status: 200 });
}

// ---------- Lizenzschlüssel ----------
// Format: base64url(JSON) "." base64url(Ed25519-Signatur über die JSON-Bytes),
// zu 64 Zeichen umbrochen zwischen BEGIN- und END-Zeile.
export async function signLicense(license, privateKeyB64) {
  const payload = enc(JSON.stringify(license));
  const key = await crypto.subtle.importKey('pkcs8', b64decode(privateKeyB64), { name: 'Ed25519' }, false, ['sign']);
  const sig = new Uint8Array(await crypto.subtle.sign({ name: 'Ed25519' }, key, payload));
  const body = `${b64url(payload)}.${b64url(sig)}`;
  return ['-----BEGIN TWINPANES LICENSE-----', ...body.match(/.{1,64}/g), '-----END TWINPANES LICENSE-----'].join('\n');
}

export function compactKey(key) {
  return key.replace(/-----[A-Z ]+-----/g, '').replace(/\s+/g, '');
}

// ---------- Mail-Texte ----------
export function licenseMail({ locale, name, email, license, key, linkBase }) {
  const link = `${linkBase}${compactKey(key)}`;
  const de = locale === 'de';
  const hello = de ? (name ? `Hallo ${name},` : 'Hallo,') : (name ? `Hello ${name},` : 'Hello,');
  const t = de ? {
    subject: 'Dein Lizenzschlüssel für TwinPanes',
    intro: 'danke für deinen Kauf. Hier ist dein Lizenzschlüssel für TwinPanes.',
    linkText: 'Lizenz in TwinPanes eintragen',
    howTo: 'Der Link öffnet TwinPanes und trägt den Schlüssel ein. Alternativ kopierst du den ganzen Block unten, einschließlich der Zeilen BEGIN und END, und fügst ihn in TwinPanes unter „TwinPanes > Lizenz …“ ein.',
    facts: [
      ['Lizenziert für', email],
      ['Lizenz-ID', license.id],
      ['Kaufdatum', license.d.split('-').reverse().join('.')],
      ['Gültig für', 'alle Versionen 1.x, eine Person, alle eigenen Macs']
    ],
    keep: 'Bewahre diese Mail auf. Den Schlüssel brauchst du wieder, wenn du TwinPanes auf einem anderen Mac einrichtest.',
    invoice: 'Die Rechnung schickt dir Paddle, unser Händler, in einer eigenen Mail.',
    help: 'Fragen? Antworte einfach auf diese Mail oder schreib an support@twinpanes.com.',
    bye: 'Viele Grüße\nRainer Clodius'
  } : {
    subject: 'Your TwinPanes licence key',
    intro: 'thank you for your purchase. Here is your TwinPanes licence key.',
    linkText: 'Add licence to TwinPanes',
    howTo: 'The link opens TwinPanes and enters the key. Alternatively, copy the whole block below, including the BEGIN and END lines, and paste it in TwinPanes under “TwinPanes > Licence …”.',
    facts: [
      ['Licensed to', email],
      ['Licence ID', license.id],
      ['Purchase date', license.d],
      ['Valid for', 'all 1.x versions, one person, all of your own Macs']
    ],
    keep: 'Please keep this email. You will need the key again when you set up TwinPanes on another Mac.',
    invoice: 'Paddle, our reseller, sends your invoice in a separate email.',
    help: 'Questions? Just reply to this email or write to support@twinpanes.com.',
    bye: 'Best regards\nRainer Clodius'
  };

  const text = [
    hello, '', t.intro, '', `${t.linkText}:`, link, '', t.howTo, '', key, '',
    ...t.facts.map(([k, v]) => `${k}: ${v}`), '', t.keep, t.invoice, t.help, '', t.bye
  ].join('\n');

  return { subject: t.subject, text };
}

// ---------- Paddle-API ----------
async function paddleGet(env, path) {
  const base = env.PADDLE_ENV === 'live' ? 'https://api.paddle.com' : 'https://sandbox-api.paddle.com';
  const res = await fetch(base + path, { headers: { Authorization: `Bearer ${env.PADDLE_API_KEY}` } });
  if (!res.ok) throw new Error(`Paddle ${path}: HTTP ${res.status}`);
  return (await res.json()).data;
}

// ---------- Brevo ----------
// Nur Text, kein HTML: Brevo schreibt in HTML-Mails Links auf seinen Weiterleitungsserver um,
// der Lizenzschlüssel im Link liefe dann über Brevo. Links im Text bleiben unverändert
// (geprüft 05.12.2026). Brevo setzt trotzdem ein Zählpixel ein, solange der Support das
// Tracking nicht abschaltet.
async function sendMail(env, { to, toName, subject, text }) {
  const res = await fetch('https://api.brevo.com/v3/smtp/email', {
    method: 'POST',
    headers: { 'api-key': env.BREVO_API_KEY, 'content-type': 'application/json', accept: 'application/json' },
    body: JSON.stringify({
      sender: { email: env.MAIL_FROM, name: env.MAIL_FROM_NAME },
      to: [{ email: to, ...(toName ? { name: toName } : {}) }],
      replyTo: { email: env.MAIL_REPLY_TO },
      subject,
      textContent: text
    })
  });
  if (!res.ok) throw new Error(`Brevo: HTTP ${res.status} ${await res.text()}`);
}

// ---------- Hilfen ----------
function enc(s) { return new TextEncoder().encode(s); }
function hex(buf) { return [...new Uint8Array(buf)].map(b => b.toString(16).padStart(2, '0')).join(''); }
function timingSafeEqual(a, b) {
  if (a.length !== b.length) return false;
  let r = 0;
  for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}
function b64decode(s) { return Uint8Array.from(atob(s.replace(/\s+/g, '')), c => c.charCodeAt(0)); }
function b64url(bytes) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
