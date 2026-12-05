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
  let bloqueios = 0;

  for (let pag = 1; pag <= cfg.maxPaginas; pag++) {
    const url = pag === 1 ? LISTA : `${LISTA}?pagina=${pag}`;
    try {
      await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 45000 });
      if (!(await passarDesafio(page))) {
        bloqueios++;
        log(`reclameaqui pág ${pag}: desafio do Cloudflare (${bloqueios}/3)`);
        await humanPause(cfg, 2);
        if (bloqueios >= 3) break;
        pag--;
        continue;
      }
      await page.waitForSelector('article', { timeout: 20000 });
    } catch (e) {
      log(`reclameaqui pág ${pag}: ${e.message.split('\n')[0]}`);
      continue;
    }

    // rolagem leve para hidratar os cards lazy
    for (let i = 0; i < 3; i++) await rolar(page, cfg);

    let novos = 0;
    for (const card of await extrairCards(page)) {
      if (!vistos.has(card.url)) {
        vistos.set(card.url, { ...card, fonte: 'reclameaqui', pagina: pag });
        novos++;
      }
    }
    log(`reclameaqui pág ${pag}: +${novos} (${vistos.size} acumulados)`);

    if (vistos.size >= cfg.maxItensPorFonte) break;
    await humanPause(cfg);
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
