/* TwinPanes: Paddle-Checkout.
   Paddle.js wird erst beim Klick auf einen Kaufknopf (a[data-buy]) geladen,
   vorher verbindet sich die Seite mit keinem fremden Server (siehe Datenschutz).
   Der Client-Token ist für Webseiten gedacht und darf öffentlich sein. */
(() => {
  const CONFIG = {
    // Platzhalter: scripts/website.sh setzt beim Bauen den Token aus ~/.config/twinpanes/paddle-client-token ein
    // (Sandbox "test_…", Live "live_…"). Für Live auch Preis- und Rabatt-IDs aus dem Live-Konto.
    token: '__PADDLE_CLIENT_TOKEN__',
    priceId: 'pri_01m93nh1frda12fscx45mz6hc4',
    // Feste Rabatte gelten nur in ihrer Währung, deshalb einer je Währung.
    discounts: { EUR: 'dsc_01m93nh74kcppmyz82fr4bf2mg', USD: 'dsc_01m93nme21pd9dm71fyf4jfpkf' },
    // Ende des Einführungspreises: 01.05.2027 00:00 Uhr Berlin (Sommerzeit). Danach kein Rabatt mehr.
    discountUntil: Date.parse('2027-04-30T22:00:00Z'),
    script: 'https://cdn.paddle.com/paddle/v2/paddle.js'
  };

  const lang = (document.documentElement.lang || 'en').slice(0, 2) === 'de' ? 'de' : 'en';
  const TEXT = {
    de: { loading: 'Bestellung wird geöffnet …',
          error: 'Der Bestellvorgang ließ sich nicht laden. Bitte versuche es später noch einmal oder schreib an support@twinpanes.com.',
          bought: (to) => `Danke für deinen Kauf. Der Lizenzschlüssel geht in den nächsten Minuten per E-Mail von lizenz@twinpanes.com ${to ? 'an ' + to : 'an dich'}. Liegt sie nicht im Posteingang, sieh im Werbung- oder Spam-Ordner nach. Kommt nach 30 Minuten nichts, schreib an support@twinpanes.com.` },
    en: { loading: 'Opening checkout …',
          error: 'The checkout could not be loaded. Please try again later or write to support@twinpanes.com.',
          bought: (to) => `Thank you for your purchase. Your licence key is on its way by email from lizenz@twinpanes.com${to ? ' to ' + to : ''} and should arrive within a few minutes. If it is not in your inbox, please check your junk or spam folder. Nothing after 30 minutes? Write to support@twinpanes.com.` }
  }[lang];

  const discountActive = () => Date.now() < CONFIG.discountUntil;

  // Wird gesetzt, wenn der Checkout ohne Rabatt geöffnet wurde, weil die
  // Preisvorschau fehlschlug. Der Rabatt wird dann nachgereicht, sobald
  // Paddle die Währung kennt.
  let discountPending = false;

  const onEvent = (ev) => {
    if (ev?.name === 'checkout.error') {
      console.error('Paddle-Checkout', ev);
      window.Paddle.Checkout.close();
      alert(TEXT.error);
      return;
    }
    if (ev?.name === 'checkout.completed') {
      // Hinweis auf der Seite, falls die Lizenzmail im Spam-Ordner landet (iCloud tut das bei neuen Domains).
      const box = document.getElementById('gekauft');
      if (box) {
        box.textContent = TEXT.bought(ev.data?.customer?.email);
        box.hidden = false;
      }
      return;
    }
    if (ev?.name !== 'checkout.loaded' || !discountPending) return;
    discountPending = false;
    const id = CONFIG.discounts[ev.data?.currency_code];
    if (id) window.Paddle.Checkout.updateCheckout({ discountId: id });
  };

  let ready = null;
  const loadPaddle = () => ready ??= new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = CONFIG.script;
    s.async = true;
    s.onload = () => {
      try {
        if (CONFIG.token.startsWith('__')) throw new Error('Paddle-Token fehlt (Platzhalter, mit scripts/website.sh bauen)');
        if (CONFIG.token.startsWith('test_')) window.Paddle.Environment.set('sandbox');
        window.Paddle.Initialize({ token: CONFIG.token, eventCallback: onEvent });
        resolve(window.Paddle);
      } catch (e) { ready = null; reject(e); }
    };
    s.onerror = () => { ready = null; s.remove(); reject(new Error('paddle.js nicht geladen')); };
    document.head.appendChild(s);
  });

  // Preis im Preisabschnitt in der Währung des Besuchers anzeigen.
  const showPrice = (full, now) => {
    const el = document.querySelector('#laden .price');
    if (!el || !full) return;
    el.textContent = (now || full) + ' ';
    if (now && now !== full) {
      const s = document.createElement('s');
      s.textContent = full;
      el.appendChild(s);
    }
  };

  // Betrag in der Schreibweise der Seite: "19 €" bzw. "€19", Cent nur wenn nötig.
  // Paddle liefert Beträge in der kleinsten Einheit (Cent) als Text.
  const total = (preview) => {
    const amount = preview?.data?.details?.lineItems?.[0]?.totals?.total;
    const currency = preview?.data?.currencyCode;
    if (amount == null || !currency) return undefined;
    try {
      const digits = new Intl.NumberFormat('en', { style: 'currency', currency })
        .resolvedOptions().maximumFractionDigits;
      const value = Number(amount) / 10 ** digits;
      return new Intl.NumberFormat(lang === 'de' ? 'de-DE' : 'en-US', {
        style: 'currency', currency,
        minimumFractionDigits: Number.isInteger(value) ? 0 : digits
      }).format(value);
    } catch {
      return preview.data.details.lineItems[0].formattedTotals?.total;
    }
  };

  const open = async (button) => {
    const label = button.textContent;
    button.setAttribute('aria-busy', 'true');
    button.textContent = TEXT.loading;
    try {
      const paddle = await loadPaddle();
      const items = [{ priceId: CONFIG.priceId, quantity: 1 }];
      let discountId;
      discountPending = false;
      try {
        // Paddle ermittelt Land und Währung über die IP-Adresse.
        const base = await paddle.PricePreview({ items });
        const currency = base?.data?.currencyCode;
        discountId = discountActive() ? CONFIG.discounts[currency] : undefined;
        const discounted = discountId ? await paddle.PricePreview({ items, discountId }) : null;
        showPrice(total(base), total(discounted));
      } catch (e) {
        console.warn('PricePreview fehlgeschlagen', e);
        discountId = undefined;
        discountPending = discountActive();
      }
      paddle.Checkout.open({
        items,
        ...(discountId ? { discountId } : {}),
        settings: { displayMode: 'overlay', locale: lang, theme: 'light' }
      });
    } catch (e) {
      console.error(e);
      alert(TEXT.error);
    } finally {
      button.textContent = label;
      button.removeAttribute('aria-busy');
    }
  };

  document.addEventListener('click', (e) => {
    const button = e.target.closest('a[data-buy]');
    if (!button) return;
    e.preventDefault();
    if (button.getAttribute('aria-busy') !== 'true') open(button);
  });
})();
