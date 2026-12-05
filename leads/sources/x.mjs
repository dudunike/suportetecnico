import { humanPause, rolar, passarDesafio } from '../lib/browser.mjs';

const busca = (termo) =>
  `https://x.com/search?q=${encodeURIComponent(`${termo} (ajuda OR urgente OR problema OR golpe) lang:pt`)}&src=typed_query&f=live`;

const extrairTweets = (page) =>
  page.$$eval('article[data-testid="tweet"]', (arts) =>
    arts.map((a) => {
      const handle = a.querySelector('[data-testid="User-Name"] a[href^="/"]')?.getAttribute('href') || '';
      const texto = (a.querySelector('[data-testid="tweetText"]')?.innerText || '').trim();
      const time = a.querySelector('time');
      if (!texto) return null;
      return {
        url: a.querySelector('a[href*="/status/"]')?.href || `https://x.com${handle}`,
        autor: handle.replace('/', ''),
        titulo: texto.slice(0, 120),
        texto,
        trecho: texto.slice(0, 200),
        data: time?.getAttribute('datetime') || '',
        idade: time?.innerText || '',
        status: '',
      };
    }).filter(Boolean)
  );

export async function coletar(page, cfg, log) {
  const vistos = new Map();

  for (const termo of cfg.fontes.x.termos) {
    await page.goto(busca(termo), { waitUntil: 'domcontentloaded' });
    await passarDesafio(page);
    await page.waitForTimeout(3000);

    const logado = await page.$('article[data-testid="tweet"]');
    if (!logado) {
      log('x: sem tweets na tela — entre na sua conta na janela aberta e rode de novo');
      return [...vistos.values()];
    }

    for (let volta = 0; volta < cfg.maxPaginas; volta++) {
      for (const t of await extrairTweets(page)) {
        if (!vistos.has(t.url)) vistos.set(t.url, { ...t, fonte: 'x', autor: `@${t.autor}`, pagina: volta + 1 });
      }
      log(`x "${termo}" volta ${volta + 1}: ${vistos.size}`);
      await rolar(page, cfg);
      await humanPause(cfg, 0.8);
    }
  }
  return [...vistos.values()].slice(0, cfg.maxItensPorFonte);
}
