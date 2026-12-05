import { humanPause, rolar, passarDesafio } from '../lib/browser.mjs';

const LISTA = 'https://www.reclameaqui.com.br/empresa/mercado-livre/lista-reclamacoes/';

const extrairCards = (page) =>
  page.$$eval('article', (arts) =>
    arts.map((a) => {
      const link = a.querySelector('h3 a');
      if (!link) return null;
      const href = link.getAttribute('href');
      if (!href || !/_[A-Za-z0-9]{12,}\/?$/.test(href)) return null;
      const time = a.querySelector('time');
      return {
        url: new URL(href, location.origin).href,
        titulo: (link.innerText || '').trim(),
        trecho: (a.querySelector('p')?.innerText || '').trim(),
        status: (a.querySelector('[data-slot="badge"]')?.innerText || '').trim(),
        idade: (time?.innerText || '').trim(),
        data: time?.getAttribute('datetime') || '',
      };
    }).filter(Boolean)
  );

/** Enriquecimento: cidade/UF, texto completo e data exata da reclamação. */
async function detalhe(page, item) {
  if (!item.url) return item;
  await page.goto(item.url, { waitUntil: 'domcontentloaded' });
  if (!(await passarDesafio(page))) return item;
  await page.waitForTimeout(900);
  const dados = await page.evaluate(() => {
    const ld = [...document.querySelectorAll('script[type="application/ld+json"]')]
      .map((s) => {
        try { return JSON.parse(s.textContent); } catch { return null; }
      })
      .find((j) => j?.['@graph'] || j?.author);
    const node = ld?.['@graph']?.find((n) => n.author) || (ld?.author ? ld : null);
    return node
      ? {
          nome: node.author?.name || '',
          cidade: node.author?.address?.addressLocality || '',
          uf: node.author?.address?.addressRegion || '',
          texto: node.reviewBody || '',
          data: node.datePublished || '',
        }
      : null;
  });
  if (dados) {
    item.nome = dados.nome;
    item.cidade = dados.cidade;
    item.uf = dados.uf;
    item.texto = dados.texto || item.trecho;
    item.data = dados.data || item.data;
  }
  return item;
}

export async function coletar(page, cfg, log) {
  const vistos = new Map();
  await page.goto(LISTA, { waitUntil: 'domcontentloaded' });
  if (!(await passarDesafio(page))) log('reclameaqui: desafio do Cloudflare não passou');

  for (let pag = 1; pag <= cfg.maxPaginas; pag++) {
    await page.waitForSelector('article', { timeout: 20000 }).catch(() => {});
    await rolar(page, cfg);

    for (const card of await extrairCards(page)) {
      if (!vistos.has(card.url)) vistos.set(card.url, { ...card, fonte: 'reclameaqui', pagina: pag });
    }
    log(`reclameaqui pág ${pag}: ${vistos.size} acumulados`);

    const proximo = page.getByRole('button', { name: /próximo|proximo/i }).last();
    if (!(await proximo.count()) || pag === cfg.maxPaginas) break;
    await humanPause(cfg);
    await proximo.click({ timeout: 10000 }).catch(async () => {
      await rolar(page, cfg);
      await proximo.click({ timeout: 10000 }).catch(() => {});
    });
    await page.waitForTimeout(2500);
  }

  const itens = [...vistos.values()].slice(0, cfg.maxItensPorFonte);
  if (!cfg.enriquecerDetalhe) return itens;

  const enriquecidos = [];
  for (const item of itens) {
    try {
      enriquecidos.push(await detalhe(page, item));
    } catch {
      enriquecidos.push(item);
    }
    await humanPause(cfg, 0.7);
  }
  return enriquecidos;
}
