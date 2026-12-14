// The plain-HTML front page (2026-12-10, web/index.html): fills in what the
// admin set on the Landing page (settings/landing: notices, hero texts,
// class times, phone, address, Instagram) and the Price list
// (settings/pricing). Both documents are public; they are read through the
// Firestore REST API so no Firebase library loads here. The page shows the
// built-in wording (or the copy saved from the last visit) until they arrive.
// Mirrors lib/models/landing_content.dart and lib/models/pricing_settings.dart.
(function () {
  // tool/web_postbuild.mjs points this at the emulator for emulator bundles.
  var FIRESTORE = 'https://firestore.googleapis.com/v1/projects/chinese-tracker/databases/(default)/documents/';
  var CACHE_KEY = 'es.landing.v1';
  var GREETING = 'Halo Easy Study, saya ingin bertanya tentang kursus Mandarin.';
  var DEFAULTS = {
    heroChip: 'HSK 1–6 · teens (13+) and adults',
    heroText: 'Face-to-face classes at our centre, exercises written to the HSK standard, and progress parents can see in the app.',
    classTimes: 'Tue, Wed, Fri 15:00–16:30 · Sat 10:00–11:30 and 11:30–13:00.',
    phone: '0823-3383-6362',
    address: 'Jl. Manyar Tirtomoyo 7/11, Surabaya',
    instagram: 'easystudy.sby'
  };
  var PRICE_DEFAULTS = { registration: 100000, package8: 2450000, package16: 3950000, book: 250000 };
  var MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  var MONTHS_ID = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

  // ── language (review 2026-12-14) ──
  // The page is written in English; Indonesian comes from landing_id.js.
  // The choice is shared with the app (its LocaleController saves it here;
  // web/index.html reads it first, as window.esLang).
  var LANG_KEY = 'flutter.app_locale';
  var lang = window.esLang;
  var META_EN = document.querySelector('meta[name=description]').content;
  var words = [];
  function tr(en) {
    if (lang !== 'id') return en;
    var key = en.trim().replace(/\s+/g, ' ');
    var hit = (window.ES_ID || {})[key];
    return hit == null ? en : en.match(/^\s*/)[0] + hit + en.match(/\s*$/)[0];
  }
  // Remembers the English of every text on the page, once.
  function collect() {
    var skip = { SCRIPT: 1, STYLE: 1 };
    var walk = document.createTreeWalker(document.getElementById('landing'), NodeFilter.SHOW_TEXT, {
      acceptNode: function (n) {
        var p = n.parentElement;
        return !n.nodeValue.trim() || skip[p.tagName] || p.closest('[data-es],[data-price],[translate=no],#notice-list')
          ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT;
      }
    });
    while (walk.nextNode()) words.push([walk.currentNode, walk.currentNode.nodeValue]);
  }
  function speak() {
    document.documentElement.lang = lang;
    document.title = lang === 'id'
      ? 'Easy Study · Kursus Mandarin di Surabaya, HSK 1–6'
      : 'Easy Study · Mandarin classes in Surabaya, HSK 1–6';
    document.querySelector('meta[name=description]').content = lang === 'id'
      ? 'Easy Study (易华文教中心), Surabaya: Kelas Mandarin tatap muka di Surabaya untuk HSK 1–6, latihan sesuai standar HSK, dan kemajuan belajar yang bisa dilihat orang tua di aplikasi.'
      : META_EN;
    words.forEach(function (w) { w[0].nodeValue = tr(w[1]); });
    var fab = document.querySelector('#landing .fab');
    if (fab) { fab.title = tr('Chat with us on WhatsApp'); fab.setAttribute('aria-label', fab.title); }
    document.querySelectorAll('#landing [data-lang]').forEach(function (b) {
      b.setAttribute('aria-pressed', String(b.getAttribute('data-lang') === lang));
    });
  }
  // The page has <base href="/">, so "#prices" would leave /id.
  function inPageLinks() {
    var here = location.pathname;
    document.querySelectorAll('#landing a[href*="#"]').forEach(function (a) {
      a.setAttribute('href', here + '#' + a.getAttribute('href').split('#')[1]);
    });
  }
  var content = null;
  function setLang(next) {
    lang = next;
    if (window.history && history.replaceState) history.replaceState(null, '', (next === 'id' ? '/id' : '/') + location.hash);
    inPageLinks();
    try { localStorage.setItem(LANG_KEY, JSON.stringify(next)); } catch (e) {}
    speak();
    applyContent(content);
  }

  // ── Firestore REST values → plain JS ──
  function plain(v) {
    if (!v || typeof v !== 'object') return null;
    if ('stringValue' in v) return v.stringValue;
    if ('integerValue' in v) return Number(v.integerValue);
    if ('doubleValue' in v) return Number(v.doubleValue);
    if ('booleanValue' in v) return v.booleanValue;
    if ('nullValue' in v) return null;
    if ('timestampValue' in v) return v.timestampValue;
    if ('arrayValue' in v) return (v.arrayValue.values || []).map(plain);
    if ('mapValue' in v) return fields(v.mapValue.fields || {});
    return null;
  }
  function fields(f) {
    var o = {};
    for (var k in f) o[k] = plain(f[k]);
    return o;
  }
  function read(path) {
    return fetch(FIRESTORE + path, { credentials: 'omit' })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (doc) { return doc && doc.fields ? fields(doc.fields) : {}; })
      .catch(function () { return null; });
  }

  // ── helpers ──
  function text(v, d) { v = (v == null ? '' : String(v)).trim(); return v || d; }
  function waNumber(phone) {
    var d = String(phone).replace(/\D/g, '');
    return d.charAt(0) === '0' ? '62' + d.slice(1) : d;
  }
  function rupiah(n) { return 'Rp ' + Math.round(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, '.'); }
  function jakartaToday() {
    try {
      return new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date());
    } catch (e) {
      return new Date(Date.now() + 7 * 3600e3).toISOString().slice(0, 10);
    }
  }
  function day(iso) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso || '');
    return m ? Number(m[3]) + ' ' + (lang === 'id' ? MONTHS_ID : MONTHS)[Number(m[2]) - 1] + ' ' + m[1] : iso;
  }
  function el(tag, cls, txt) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (txt != null) e.textContent = txt;
    return e;
  }
  function icon(id) {
    var ns = 'http://www.w3.org/2000/svg';
    var s = document.createElementNS(ns, 'svg');
    s.setAttribute('class', 'i');
    s.setAttribute('aria-hidden', 'true');
    var u = document.createElementNS(ns, 'use');
    u.setAttribute('href', '#i-' + id);
    s.appendChild(u);
    return s;
  }

  // ── content ──
  function applyContent(c) {
    c = c || {};
    content = c;
    var set = {
      heroChip: text(c.heroChip, DEFAULTS.heroChip),
      heroText: text(c.heroText, DEFAULTS.heroText),
      classTimes: text(c.classTimes, DEFAULTS.classTimes),
      phone: text(c.phone, DEFAULTS.phone),
      address: text(c.address, DEFAULTS.address),
      instagram: text(String(c.instagram || '').replace(/^@+/, ''), DEFAULTS.instagram)
    };
    document.querySelectorAll('#landing [data-es]').forEach(function (n) {
      n.textContent = tr(set[n.getAttribute('data-es')]);
    });
    var href = 'https://wa.me/' + waNumber(set.phone) + '?text=' + encodeURIComponent(GREETING);
    function link(cls, to) { document.querySelectorAll('#landing .' + cls).forEach(function (a) { a.href = to; }); }
    var map = 'https://www.google.com/maps/search/?api=1&query=' + encodeURIComponent(set.address);
    var ig = 'https://www.instagram.com/' + encodeURIComponent(set.instagram) + '/';
    link('js-wa', href);
    link('js-tel', 'tel:+' + waNumber(set.phone));
    link('js-map', map);
    link('js-ig', ig);
    forSearch(set, ig);
    renderNotices(Array.isArray(c.notices) ? c.notices : []);
  }

  // What Google may show next to the page: the centre's address and phone.
  function forSearch(set, ig) {
    var s = document.getElementById('es-org');
    if (!s) {
      s = document.createElement('script');
      s.id = 'es-org';
      s.type = 'application/ld+json';
      document.head.appendChild(s);
    }
    s.textContent = JSON.stringify({
      '@context': 'https://schema.org',
      '@type': 'EducationalOrganization',
      name: 'Easy Study',
      alternateName: '易华文教中心',
      url: 'https://easy-study.id/',
      logo: 'https://easy-study.id/icons/Icon-512.png',
      telephone: '+' + waNumber(set.phone),
      address: { '@type': 'PostalAddress', streetAddress: set.address, addressCountry: 'ID' },
      sameAs: [ig]
    });
  }

  // Opened on a phone; kept when the list is drawn again.
  var openNotices = {};
  function renderNotices(all) {
    var today = jakartaToday();
    var list = all.filter(function (n) {
      if (!n || !String(n.title || '').trim()) return false;
      var from = String(n.fromDate || ''), to = String(n.toDate || '');
      return (!from || from <= today) && (!to || to >= today);
    }).sort(function (a, b) { return String(b.fromDate || '') < String(a.fromDate || '') ? -1 : 1; });
    var box = document.getElementById('notices');
    var holder = document.getElementById('notice-list');
    holder.textContent = '';
    box.hidden = list.length === 0;
    list.forEach(function (n) {
      var tone = n.tone === 'holiday' || n.tone === 'important' ? n.tone : 'info';
      var tag = tone === 'holiday' ? 'Holiday' : tone === 'important' ? 'Important' : 'Info';
      var from = String(n.fromDate || ''), to = String(n.toDate || '');
      var dates = !to ? (from ? tr('From') + ' ' + day(from) : '')
        : (from && from !== to ? day(from) + ' – ' + day(to) : day(to));
      var card = el('article', 'notice ' + tone);
      var big = el('span', 'nicon'); big.appendChild(icon(tone)); card.appendChild(big);
      // Phones: one row with the title; a tap opens the rest.
      var body = String(n.body || '').trim();
      var title = String(n.title).trim();
      var more = !!(body || dates);
      var row = el(more ? 'button' : 'div', 'nrow');
      row.appendChild(icon(tone));
      row.appendChild(el('span', null, title));
      if (more) {
        var key = String(n.id || title);
        var turn = icon('down');
        turn.setAttribute('class', 'i turn');
        row.appendChild(turn);
        row.type = 'button';
        row.setAttribute('aria-expanded', String(!!openNotices[key]));
        row.addEventListener('click', function () {
          openNotices[key] = !openNotices[key];
          row.setAttribute('aria-expanded', String(openNotices[key]));
        });
      }
      card.appendChild(row);
      var col = el('div', 'nmore');
      col.style.flex = '1';
      var chips = el('div', 'nchips');
      var small = el('span', 'nicon'); small.appendChild(icon(tone)); chips.appendChild(small);
      chips.appendChild(el('span', 'nchip fill', tr(tag)));
      if (dates) chips.appendChild(el('span', 'nchip', dates));
      col.appendChild(chips);
      col.appendChild(el('h3', 'display', title));
      if (body) col.appendChild(el('p', null, String(n.body)));
      card.appendChild(col);
      holder.appendChild(card);
    });
  }

  function applyPrices(p) {
    var prices = Object.assign({}, PRICE_DEFAULTS);
    p = p || {};
    var items = Array.isArray(p.items) ? p.items.filter(function (i) { return i && i.id && i.price > 0; }) : [];
    if (items.length) {
      items.forEach(function (i) {
        if (i.kind === 'registration' && prices._reg == null) prices._reg = prices.registration = i.price;
        else if (i.kind === 'book' && prices._book == null) prices._book = prices.book = i.price;
        else if ((i.kind || 'sessions') === 'sessions' && i.sessions === 8 && prices._p8 == null) prices._p8 = prices.package8 = i.price;
        else if ((i.kind || 'sessions') === 'sessions' && i.sessions === 16 && prices._p16 == null) prices._p16 = prices.package16 = i.price;
      });
    } else {
      ['registration', 'package8', 'package16', 'book'].forEach(function (k) {
        if (typeof p[k] === 'number' && p[k] > 0) prices[k] = p[k];
      });
    }
    document.querySelectorAll('#landing [data-price]').forEach(function (n) {
      n.textContent = rupiah(prices[n.getAttribute('data-price')]);
    });
  }

  function save(key, value) {
    try {
      var all = JSON.parse(localStorage.getItem(CACHE_KEY) || '{}');
      all[key] = value;
      localStorage.setItem(CACHE_KEY, JSON.stringify(all));
    } catch (e) {}
  }
  function cached() {
    try { return JSON.parse(localStorage.getItem(CACHE_KEY) || '{}'); } catch (e) { return {}; }
  }

  // The app's code (about 2 MB), fetched once someone points at or taps a
  // link into the app, so the next page opens faster. Visitors who only read
  // the front page never download it.
  var warmed = false;
  function warmUpApp() {
    if (warmed) return;
    warmed = true;
    var c = navigator.connection;
    if (c && (c.saveData || /2g/.test(c.effectiveType || ''))) return;
    ['flutter_bootstrap.js', 'main.dart.js'].forEach(function (href) {
      var l = document.createElement('link');
      l.rel = 'prefetch';
      l.href = href;
      document.head.appendChild(l);
    });
  }

  window.esShowLanding = function () {
    collect();
    speak();
    inPageLinks();
    document.querySelectorAll('#landing [data-lang]').forEach(function (b) {
      b.addEventListener('click', function () { setLang(b.getAttribute('data-lang')); });
    });
    var memo = cached();
    applyContent(memo.landing);
    applyPrices(memo.pricing);
    document.getElementById('year').textContent = String(new Date().getFullYear());
    // The notices sit above the hero: on a first visit wait (briefly) for
    // them and the fonts, so the page does not jump when they arrive.
    // Later visits show the copy saved last time at once.
    var shown = false;
    function show() {
      if (shown) return;
      shown = true;
      document.documentElement.classList.remove('es-pending');
    }
    if (memo.landing) show();
    else setTimeout(show, 1500);

    var fonts = window.esFonts;
    Promise.all([
      read('settings/landing').then(function (c) {
        if (c != null) {
          applyContent(c);
          save('landing', c);
        }
      }),
      fonts
    ]).then(show, show);
    read('settings/pricing').then(function (p) {
      if (p == null) return;
      applyPrices(p);
      save('pricing', p);
    });

    var contact = document.getElementById('contact');
    var fab = document.querySelector('#landing .fab');
    if (window.IntersectionObserver) new IntersectionObserver(function (seen) {
      fab.classList.toggle('away', seen[0].isIntersecting);
    }, { rootMargin: '0px 0px -120px 0px' }).observe(contact);

    var dlg = document.getElementById('ios-steps');
    document.getElementById('ios-open').addEventListener('click', function () {
      if (dlg && dlg.showModal) dlg.showModal();
      else alert('Open this page in Safari, then tap Share → "Add to Home Screen".');
    });

    document.querySelectorAll('#landing a[href="/login"], #landing a[href="/register"], #landing a[href="/placement"]')
      .forEach(function (a) {
        ['pointerenter', 'touchstart', 'focus'].forEach(function (ev) {
          a.addEventListener(ev, warmUpApp, { passive: true, once: true });
        });
      });
  };
})();
