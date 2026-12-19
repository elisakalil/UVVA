# Firebase

A app lê o `GoogleService-Info.plist` daqui, não da pasta `UVVA/` (PLANO-ANALYTICS §9.2). A fase de build
"Firebase config" do target UVVA copia o certo para dentro da app:

| Configuração | Pasta | Projeto Firebase |
| --- | --- | --- |
| Debug (▶ no Xcode, simulador) | `Dev/GoogleService-Info.plist` | UVVA Dev |
| Release (TestFlight, App Store) | `Prod/GoogleService-Info.plist` | UVVA |

Sem o plist, a build avisa e a app corre sem Firebase (os eventos vão para a consola em Debug).
