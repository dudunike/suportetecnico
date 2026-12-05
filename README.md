# Suporte Técnico

Atendimento remoto ao vivo: o cliente instala, informa um código e o atendente vê e
controla a tela — com tela escura, trava por PIN e gravação com áudio.

**Site (instalação):** https://dudunike.github.io/suportetecnico/
**Painel do atendente:** https://dudunike.github.io/suportetecnico/painel.html

## Fila de leads (`leads/`)

Coletor que acha, em fontes públicas, quem está pedindo ajuda com o Mercado Livre agora —
Reclame Aqui e X — pontua por urgência e abre uma fila de contato em `leads/painel.html`.
Detalhes em [`leads/README.md`](leads/README.md).

```
docs/                      → site público (GitHub Pages) + APK
├─ index.html               → escolha Android / iPhone
├─ painel.html              → painel do atendente
├─ iphone.html              → instruções de instalação no iPhone
└─ SuporteML.apk            → app Android assinado
android/                   → fonte Android (Java) + build-apk.ps1
ios/                       → fonte iOS (SwiftUI + extensão ReplayKit)
```

## Como funciona

1. No painel, clique em **Novo atendimento** → um link com código é gerado (ou digite o código que o cliente passar no campo **Código do cliente**).
2. O link abre a página do atendimento, que **detecta Android ou iPhone** e mostra o download certo. O cliente instala e toca em **Abrir o aplicativo** (o código já vai preenchido).
3. O atendimento aparece na lista lateral com miniatura, status **aguardando / ao vivo / offline** e bateria.
   Ao abrir uma conversa, você vê a tela, escurece, trava com PIN, desliga a tela, grava e (no Android) toca/arrasta.

O transporte é MQTT no broker público `broker.emqx.io` (painel em WSS/8084, app em TCP/1883), então
**não existe servidor para hospedar**: o painel roda no próprio GitHub Pages.

## Personalização (nome, ícone e marca)

- **App com sua marca:** execute `personalizar.bat`, informe nome, logo (1–2 letras/emoji) e cores — ele gera o ícone, o nome do app e publica sozinho.
- **Marca no site/app sem recompilar:** `docs/brand.json` ou o editor `marca.html`.
- O app baixa a marca do site na abertura; o ícone do launcher vem do APK gerado.

## Marca personalizável

- Edite **`docs/brand.json`** (nome, slogan, subtítulo, logo em emoji/letras, cores, rodapé, WhatsApp) — vale para o site, o link do cliente e o app (ele baixa a marca sozinha).
- Ou use o editor visual: `https://dudunike.github.io/suportetecnico/marca.html` (preview ao vivo, download do JSON e publicação direta com um token do GitHub).
- O ícone na tela inicial do celular só muda com uma nova versão do APK (`ic_launcher`).

## Recursos por plataforma

| Recurso | Android | iPhone |
|---|---|---|
| Ver tela ao vivo | ✅ | ✅ |
| Gravar vídeo + áudio | ✅ | ✅ |
| Tela escura / desligar | ✅ | ✅ (brilho 0) |
| Travar com PIN | ✅ | ✅ (bloqueio do app) |
| Tocar/arrastar remoto | ✅ | ❌ (limite do iOS) |
| Enviar texto | ✅ direto | ✅ via área de transferência |

## Privacidade

- Só quem tem o código entra na sessão; a sessão fica em um canal próprio (`supml/<código>`).
- Nada é enviado além dos quadros da tela durante a sessão.
- O Android exige notificação de serviço para capturar tela (e ícone de transmissão no 14+);
  o iOS mostra o indicador vermelho — mas nenhum dos dois mostra “gravando”.

## Recompilar o APK

```powershell
cd android
powershell -ExecutionPolicy Bypass -File .\build-apk.ps1
```
Saída: `dist\SuporteML.apk` (assinado com `android/app/suporte-ml.jks`).
Depois copie para `docs/SuporteML.apk`.

## iPhone

```bash
cd ios
brew install xcodegen
xcodegen generate
open SuporteML.xcodeproj   # configure seu time em Signing
```
Distribuição: TestFlight (conta de desenvolvedor) ou AltStore/Sideloadly com o IPA gerado
pelo workflow `.github/workflows/ios.yml` (Actions → *iOS build (IPA)*).

## Limitações

- Streaming JPEG (~6–10 fps), ideal para suporte e não para vídeo fluido.
- Áudio vai apenas para a gravação salva no aparelho.
- 1 aparelho ↔ 1 atendente por código; broker público (sem conta).
