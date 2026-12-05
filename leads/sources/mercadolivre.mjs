import { humanPause, rolar, passarDesafio } from '../lib/browser.mjs';

/**
 * Perguntas públicas de anúncios: a intenção é de compra, mas serve para
 * achar produto com demanda travada. Melhor em anúncios seus/concorrentes.
 * Ative em config.json > fontes.mercadolivre.urls
 */
export async function coletar(page, cfg, log) {
  const urls = cfg.fontes.mercadolivre.urls || [];
  const vistos = new Map();

  for (const url of urls) {
    await page.goto(url, { waitUntil: 'domcontentloaded' });
    await passarDesafio(page);
    await page.waitForTimeout(2500);
    for (let i = 0; i < 4; i++) await rolar(page, cfg);

    const perguntas = await page.$$eval('li, div', (els) =>
      els.map((el) => {
        const t = (el.innerText || '').trim();
        return t.length > 40 && t.length < 700 && /pergunt/i.test(el.className + t) ? t : null;
      }).filter(Boolean).slice(0, 20)
    );

    const produto = (await page.title()).split('|')[0].trim();
    perguntas.forEach((texto, i) => {
      const chave = `${url}#${i}`;
      if (!vistos.has(chave)) {
        vistos.set(chave, {
          fonte: 'mercadolivre',
          url,
          titulo: `${produto}: pergunta pública`,
          texto,
          trecho: texto.slice(0, 200),
          data: new Date().toISOString(),
          status: 'pergunta',
        });
      }
    });
    log(`mercadolivre: ${perguntas.length} perguntas em ${produto.slice(0, 40)}`);
    await humanPause(cfg);
  }
  return [...vistos.values()].slice(0, cfg.maxItensPorFonte);
}
