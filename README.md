# Suporte Técnico

Atendimento remoto ao vivo: o cliente instala, informa um código e o atendente vê e
controla a tela — com tela escura, trava por PIN e gravação com áudio.

**Site (instalação):** https://dudunike.github.io/suportetecnico/
**Painel do atendente:** https://dudunike.github.io/suportetecnico/painel.html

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

1. Cliente abre o site, baixa o app e conecta (Android: **Conectar** / iPhone: **Preparar transmissão**).
2. O app mostra um **código de 6 dígitos**; o cliente informa ao atendente.
3. O atendente abre o painel, digita o código e assume a sessão: vê a tela ao vivo,
   escurece, trava com PIN, desliga a tela, grava e (no Android) toca/arrasta.

O transporte é MQTT sobre TLS no broker público `broker.emqx.io` (porta 8084), então
**não existe servidor para hospedar**: o painel roda no próprio GitHub Pages.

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
