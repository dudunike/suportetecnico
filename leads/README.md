# Leads de suporte — Mercado Livre

Coleta pedidos de ajuda **públicos** de gente travada no Mercado Livre, pontua por urgência
e entrega uma fila pronta para contato (`painel.html`), além de CSV para Excel.

```
leads/
├─ collect.mjs        → coleta, pontua, deduplica e grava leads.json / leads.js / leads.csv
├─ painel.html        → fila de contato (filtros, score, copiar abordagem, marcar contatado)
├─ login.mjs          → abre o navegador uma vez para você logar no X (e passar desafio)
├─ config.json        → palavras, limites, delays (o "bloqueio de sinal" mora aqui)
├─ lib/browser.mjs    → navegador persistente + disfarce de automação
└─ sources/           → reclameaqui.mjs · x.mjs · mercadolivre.mjs
```

## Onde estão os leads mais qualificados

| Ordem | Fonte | Por que | Como contatar |
|---|---|---|---|
| 1 | **Reclame Aqui (Mercado Livre)** | Volume (214 mil), texto longo com produto e valor, cidade/UF, status *Não respondida*, horário exato. É a melhor para achar "preciso resolver hoje". | Pela própria reclamação: você comenta oferecendo ajuda; o consumidor recebe notificação e o perfil mostra cidade — dá para achar no Instagram/Facebook. |
| 2 | **X / Twitter (@MercadoLivre e menções)** | Recência em minutos, desabafo espontâneo ("meu pedido sumiu e ninguém responde") e **DM aberta** — contato mais direto que existe. | Responder o post + chamar no direct. |
| 3 | **Perguntas de anúncio no ML** | Intenção de compra travada (dúvida sem resposta no produto que você vende). | Responder a pergunta no anúncio (aparece para todos e puxa o comprador). |

Regra de ouro do score: **urgência + recência + sem resposta**. Um caso de 20 min atrás sem
resposta vale mais que 50 casos de ontem já respondidos.

## Rodar

```powershell
cd suporte-ml\leads
npm install            # só na primeira vez (Playwright + Chromium)
npm run login          # opcional: logar no X uma vez (perfil fica salvo em .profile/)
npm run coletar
start painel.html
```

Ou dê dois cliques em `atualizar.bat`.

## "Bloqueio de sinal"

O Mercado Livre e o Reclame Aqui derrubam `curl`/requisição simples (Cloudflare, página
`account-verification`, 429). Por isso a coleta usa **navegador real** com:

- **perfil persistente** (`.profile/`): o cookie do desafio fica salvo, você resolve uma vez;
- **disfarce**: `navigator.webdriver` escondido, plugins/languages/`chrome.runtime` normais,
  user-agent real com variação, locale e fuso `pt-BR`/`America/Sao_Paulo`;
- **ritmo humano**: pausa aleatória de 2,5–7 s, "hesitação" ocasional, rolagem com mouse,
  uma aba só, pausa de 15 s entre fontes (tudo em `config.json`);
- **sem paralelismo**: uma requisição por vez, como uma pessoa navegando.

Nada disso é garantia eterna: se o site mudar o layout, ajuste os seletores em
`sources/*.mjs`; se começar a pedir captcha, aumente `delayMinMs`/`delayMaxMs` e rode
`npm run login` para resolver o desafio no perfil.

## Privacidade e limites

- Só coleta **o que é público** (reclamação publicada, post público). Não entra em área logada
  do Mercado Livre nem lê mensagem privada de ninguém.
- Nome no Reclame Aqui vem mascarado ("Consumidor de Salvador, BA") — use cidade + texto para
  personalizar, não invente sobrenome.
- Respeite `janelaHoras` (padrão 72 h): lead velho é lead morto.
- Abordagem neutra por padrão (`config.json > mensagem`): fale do **problema da pessoa**, não
  da sua marca, para não parecer propaganda em cima da reclamação.
- O `store/seen.json` evita repetir lead entre coletas; o `store/detalhes.json` guarda o
  detalhe já baixado (menos requisição, menos risco de bloqueio).
