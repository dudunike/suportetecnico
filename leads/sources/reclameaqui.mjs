import fs from 'node:fs';
import { humanPause, rolar, passarDesafio } from '../lib/browser.mjs';

const LISTA = 'https://www.reclameaqui.com.br/empresa/mercado-livre/lista-reclamacoes/';
const CACHE = 'store/detalhes.json';
const cache = fs.existsSync(CACHE) ? JSON.parse(fs.readFileSync(CACHE, 'utf8')) : {};
const salvarCache = () => {
  fs.mkdirSync('store', { recursive: true });
  fs.writeFileSync(CACHE, JSON.stringify(cache, null, 2));
};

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

const lerDetalhe = (page) =>
  page.evaluate(() => {
    const scripts = [...document.querySelectorAll('script[type="application/ld+json"]')];
    for (const s of scripts) {
      let j;
      try { j = JSON.parse(s.textContent); } catch { continue; }
      const nodes = j['@graph'] || [j];
      const node = nodes.find((n) => n && n.author);
      if (node) {
        return {
          nome: node.author?.name || '',
          cidade: node.author?.address?.addressLocality || '',
          uf: node.author?.address?.addressRegion || '',
          texto: node.reviewBody || '',
          data: node.datePublished || '',
        };
      }
    }
    return null;
  });

/** Enriquecimento com 1 retry; resultado fica em store/detalhes.json para não repetir. */
async function detalhe(page, item, cfg, log) {
  if (!item.url) return item;
  if (cache[item.url]) return { ...item, ...cache[item.url] };

  for (let tentativa = 1; tentativa <= 2; tentativa++) {
    try {
      await page.goto(item.url, { waitUntil: 'domcontentloaded', timeout: 45000 });
      const passou = await passarDesafio(page);
      if (passou) {
        let dados = null;
        for (let i = 0; i < 5 && !(dados?.texto); i++) {
          dados = await lerDetalhe(page).catch(() => null);
          if (!dados?.texto) await new Promise((r) => setTimeout(r, 700));
        }
        if (dados && (dados.texto || dados.cidade)) {
          cache[item.url] = dados;
          return { ...item, ...dados };
        }
      }
      log(`detalhe ${tentativa}: sem dados (desafio=${!passou}) — ${item.url.slice(-12)}`);
    } catch (e) {
      log(`detalhe ${tentativa}: ${e.message.split('\n')[0]}`);
    }
    await humanPause(cfg, 1.5);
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
      const temLista = await page.waitForSelector('article', { timeout: 25000 }).then(() => true).catch(() => false);
      if (!temLista) {
        log(`reclameaqui pág ${pag}: lista vazia, recarregando`);
        await page.reload({ waitUntil: 'domcontentloaded' });
        await passarDesafio(page);
        await page.waitForSelector('article', { timeout: 20000 });
      }
    } catch (e) {
      log(`reclameaqui pág ${pag}: ${e.message.split('\n')[0]}`);
      continue;
    }

    for (let i = 0; i < 6; i++) await rolar(page, cfg);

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
    enriquecidos.push(await detalhe(page, item, cfg, log));
    await humanPause(cfg, 0.9);
  }
  salvarCache();
  return enriquecidos;
}
