/* Aplica a marca (brand.json) em qualquer página. Basta editar docs/brand.json ou usar marca.html. */
(function () {
  const DEFAULTS = {
    name: 'Suporte Técnico',
    tagline: 'Seu atendimento, ao vivo e seguro',
    subtitle: 'Atendimento remoto e seguro',
    logo: '🛟',
    accent: '#3483FA',
    dark: '#0B2447',
    soft: '#EAF1FE',
    footer: 'projeto de @dudunike',
    whatsapp: '',
    logoUrl: '',
    heroTitle: '',
    heroText: '',
    about: ''
  };

  function shade(hex, pct) {
    const n = parseInt(hex.replace('#', ''), 16);
    const r = Math.max(0, Math.min(255, ((n >> 16) & 255) + pct));
    const g = Math.max(0, Math.min(255, ((n >> 8) & 255) + pct));
    const b = Math.max(0, Math.min(255, (n & 255) + pct));
    return '#' + ((1 << 24) + (r << 16) + (g << 8) + b).toString(16).slice(1);
  }

  function apply(b) {
    b = Object.assign({}, DEFAULTS, b || {});
    const root = document.documentElement;
    root.style.setProperty('--accent', b.accent);
    root.style.setProperty('--dark', b.dark);
    root.style.setProperty('--soft', b.soft);
    root.style.setProperty('--accent-dark', shade(b.accent, -35));
    document.title = document.title.replace(/^[^·]*/, b.name + ' ');

    document.querySelectorAll('[data-brand="name"]').forEach(el => el.textContent = b.name);
    document.querySelectorAll('[data-brand="tagline"]').forEach(el => el.textContent = b.tagline);
    document.querySelectorAll('[data-brand="subtitle"]').forEach(el => el.textContent = b.subtitle);
    document.querySelectorAll('[data-brand="logo"]').forEach(el => {
      if (b.logoUrl) {
        el.innerHTML = '<img alt="" style="width:100%;height:100%;object-fit:contain" src="' + b.logoUrl + '">';
        el.style.background = 'transparent';
      } else {
        el.textContent = b.logo;
      }
    });
    document.querySelectorAll('[data-brand="heroTitle"]').forEach(el => el.textContent = b.heroTitle || b.tagline);
    document.querySelectorAll('[data-brand="heroText"]').forEach(el => el.textContent = b.heroText || '');
    document.querySelectorAll('[data-brand="about"]').forEach(el => el.textContent = b.about || '');
    document.querySelectorAll('[data-brand="footer"]').forEach(el => el.innerHTML = b.footer);

    const setIcon = (href) => {
      let link = document.querySelector('link[rel="icon"]');
      if (!link) { link = document.createElement('link'); link.rel = 'icon'; document.head.appendChild(link); }
      link.href = href;
    };
    if (b.logoUrl) {
      setIcon(b.logoUrl);
    } else if (b.logo) {
      setIcon('data:image/svg+xml,' + encodeURIComponent(
        `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" rx="24" fill="${b.accent}"/><text x="50" y="50" font-size="52" text-anchor="middle" dominant-baseline="central">${b.logo}</text></svg>`
      ));
    }

    if (b.whatsapp) {
      document.querySelectorAll('[data-brand="whatsapp"]').forEach(el => {
        el.href = 'https://wa.me/' + String(b.whatsapp).replace(/\D/g, '');
        el.style.display = '';
      });
    }
  }

  function decodeBrand(v) {
    try {
      let s = String(v).replace(/-/g, '+').replace(/_/g, '/');
      while (s.length % 4) s += '=';
      return JSON.parse(decodeURIComponent(escape(atob(s))));
    } catch (e) { return null; }
  }

  let local = null;
  try { local = JSON.parse(localStorage.getItem('brand_override') || 'null'); } catch (e) {}
  const qb = decodeBrand(new URLSearchParams(location.search).get('b') || '');
  if (qb) {
    apply(qb);
    window.Brand = { current: Object.assign({}, DEFAULTS, qb), apply };
    return;
  }
  apply(local || DEFAULTS);
  window.Brand = { current: Object.assign({}, DEFAULTS, local || {}), apply };
  if (local) return;
  fetch('brand.json?ts=' + Date.now(), { cache: 'no-store' })
    .then(r => r.ok ? r.json() : null)
    .then(b => { if (b) { window.Brand.current = Object.assign({}, DEFAULTS, b); apply(b); } })
    .catch(() => {});
})();
