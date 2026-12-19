# Plano · Rede má e sem rede

> Status: proposta · 2026-12-13
> Backend: [`ARCHITECTURE.md`](../../Architecture/ARCHITECTURE.md) §2.2, §4.1. Arranque: `AppCoordinator.start()` / `prepareTabs(after:)`, `ContentLoader`, `AppRootView`.
> Regra que guia tudo: **a rede nunca decide quando o usuário vê a tela.** A Splash cobre só trabalho local; a rede atualiza o que já está na tela.

## 1. O que existe hoje

| Peça | O que faz no arranque | Espera na Splash |
| --- | --- | --- |
| Perfil, contas duplicadas, mapa | SwiftData local | Local, rápido |
| `isStillAuthorized` | `ASAuthorizationAppleIDProvider.credentialState` | Sem limite (costuma ser rápido) |
| `LoadHomeUseCase` | Tudo local (paladar, vinhos, amigos em cache, aulas) | Local |
| Cellar, You, Friends `prefetch()` | Friends lê pedidos e perfis no CloudKit | Até 8 s (`networkWaitLimit`) |
| `waitForDailySync()` | Mudanças do dia no catálogo (CloudKit) | Até 8 s |
| `contributions()`, `republishIfStale()` | Envia leituras e perfil público | Até 8 s |
| `home?.refreshNotifications()` (`AppCoordinator.swift:384`) | `friendRequests(from:)`, `friendRequests(to:)`, depois `profiles(ids:)`, e `sharedWines(to:)` | **Sem limite** |
| `content.waitUntilReady()` (`AppCoordinator.swift:267`) | Sem catálogo no aparelho: descarrega o `CatalogSnapshot` (~3 MB) | **Sem limite** |
| `CloudKitSocialService`, `CloudKitCatalogService` | `database.records(...)` etc. | Sem `CKOperation.Configuration`: timeout de request de 60 s e CloudKit tentando de novo |

### Cenários

| Cenário | Sem rede | Rede má (liga, mas quase não passa nada) |
| --- | --- | --- |
| Usuário que já tem catálogo | Abre em ≤ 8 s | **Pode ficar minutos na Splash** (notificações) |
| Primeira instalação (Onboarding → Quiz → Home) | Erro "Could not open UVVA" ao sair do Quiz | O snapshot começou durante o Onboarding; se não acabou, **Splash longa** |
| Reinstalação ou telefone novo com conta no iCloud (direto para a Home) | **Erro "Could not open UVVA"** | **Splash de minutos**, sem feedback |

## 2. Decisões a tomar

| # | Decisão | Opções | Recomendação |
| --- | --- | --- | --- |
| N1 | Como a Home abre sem catálogo | **a)** Semente do catálogo no bundle + delta pelo CloudKit. **b)** Home abre sem os cards de vinhos, que entram quando o snapshot chegar | **a)**. Ver §5. Muda a ARCHITECTURE §2.2 ("os vinhos não vêm no bundle") |
| N2 | Quanto a Splash espera pela rede | **a)** Mantém 8 s. **b)** Baixa para ~1,5 s. **c)** Zero | **b)**. A ONB-R01 quer as abas completas na primeira visita, mas 8 s de Splash com rede má é pior que uma aba que se completa sozinha. Com cache local, quase todas já abrem completas |
| N3 | Banner de rede | **a)** Banner discreto global ("Sem conexão") quando o caminho não está `satisfied`. **b)** Só nas telas que precisam de rede (Friends, scan de rótulo fora do aparelho) | **b)**. A maior parte do app funciona offline; um banner global assusta sem motivo |

## 3. Parte A · Nada de rede sem limite na Splash (rápido, maior alívio)

1. **Notificações fora da Splash.** Em `prepareTabs`, trocar `await home?.refreshNotifications()` por uma `Task` solta (como o `readHome` já faz). O sino atualiza quando a resposta chegar.
2. **`networkWaitLimit` = 1,5 s** (se N2 = b). As leituras seguem por trás e as abas atualizam-se ao chegar. Verificar que o `warmTabs` continua a construir as abas: ele já constrói uma aba quando o limite acaba, mesmo sem dados.
3. **Teto de segurança no arranque inteiro.** Um `wait(for:atMost:)` à volta de `isStillAuthorized` (2 s; se não responder, considera autorizado e verifica outra vez depois).
4. **Testes** (`OnboardingTests` / novo `LaunchTests`): um `SocialService` e um `WineSharingService` que nunca respondem; a rota chega a `.tabs` dentro do limite.

## 4. Parte B · Timeouts do CloudKit

Uma política central em `Storage/Cloud`, usada por `CloudKitSocialService`, `CloudKitCatalogService` e `CloudKitAccountLookup`:

```swift
enum CloudRequest {
    /// Algo que o usuário está esperando na tela (scan, abrir perfil, aceitar pedido).
    static let visible: CKOperation.Configuration  // timeoutIntervalForRequest 15 s, resource 30 s, QoS .userInitiated
    /// Sync de fundo (delta do catálogo, contribuições, republicar, notificações).
    static let background: CKOperation.Configuration  // request 30 s, resource 5 min, QoS .utility
}
```

- Cada chamada passa por `database.configuredWith(configuration:)`. Os serviços recebem a política (ou têm métodos por tipo) em vez de decidir sozinhos.
- Erros `networkUnavailable`, `networkFailure`, `requestRateLimited`, `serviceUnavailable` → um único `CloudError.offline`/`.retryLater(after:)`, para a UI tratar tudo igual. Respeitar `CKErrorRetryAfterKey`.
- O snapshot do catálogo (Parte C, se N1 = b) usa `background` com `resource` maior, nunca `visible`.

## 5. Parte C · Catálogo na primeira abertura (N1 = a)

**Ideia:** o mesmo `CatalogWinesFile` (JSON zlib) que o robô publica como snapshot vai também dentro da app. Sem catálogo no aparelho, a app importa a semente do bundle (local, segundos) e o CloudKit só manda o que mudou desde então.

1. **`pack_content.py --catalog-seed`** escreve `UVVA/Resources/Content/catalog-seed.zlib` com `builtAt`, `version` e `prevalence`, no mesmo formato de `CloudKitCatalogService.snapshotWines()`. Gerado a partir do último snapshot publicado (ou do `UVVAWines.json` pelo mesmo caminho do robô), para que as `wineKey` sejam as mesmas.
2. **`ContentLoader`**: quando `hasCatalog() == false`, primeiro `CatalogSync.importSeed(url:)` e grava no `CatalogState` `lastChange = seed.builtAt`. O `catalogTask` deixa de depender da rede.
3. **Delta normal** (`dailySyncTask`) traz o que mudou depois do `builtAt`, incluindo os `removed`. Se a semente for velha demais (ex.: mais de 90 dias, ou se o CloudKit disser que já não tem histórico até lá), descarrega o snapshot inteiro **por trás**, sem segurar nada.
4. **Tamanho:** ~3 MB comprimido. As receitas e aulas já são 6 MB no bundle.
5. **ARCHITECTURE §2.2 e §4.1:** "vinhos: semente no bundle + base pública"; o passo 1 de §4.1 passa a ser "importa a semente; o snapshot só se a semente for velha". O `source = bundle` já existe para isso.

**Se N1 = b (sem semente):** `prepareTabs` não espera pelo catálogo; a Home mostra os cards de vinhos em estado de carregamento ("Trazendo os vinhos…") e o `HomeViewModel.reload()` corre quando o `catalogTask` terminar. Sem rede: os cards mostram "Os vinhos chegam quando houver conexão", e o resto da Home funciona.

## 6. Parte D · Saber quando a rede volta

1. **`Connectivity`** (target da app, `@Observable`, `NWPathMonitor`): `isOnline`, `isConstrained` (Modo Pouco Dados), `isExpensive`. Serve **só** para tentar de novo e para a UI; nunca para decidir se um pedido é feito (com rede má o monitor diz `satisfied` e o pedido falha na mesma).
2. **Quando volta a `satisfied`:** o `AppCoordinator` corre outra vez o que falhou offline: delta do catálogo, `contributions()`, `republishIfStale()`, `friends.reload()`, `refreshNotifications()`. Com debounce de ~2 s, para não disparar em oscilações.
3. **Backoff:** cada uma destas tarefas tenta no máximo de 30 s em 30 s, com jitter, e para depois de 3 tentativas até à próxima mudança de rede ou abertura.
4. **Modo Pouco Dados:** com `isConstrained`, o snapshot inteiro (só no caminho de semente velha) espera por Wi-Fi.

## 7. Parte E · O que o usuário vê (N3 = b)

| Tela | Sem rede / rede má |
| --- | --- |
| Home | Tudo do cache. Sino com o último estado conhecido. Nada de erro |
| Friends | Amigos em cache (`FriendEntity`). Linha discreta "Sem conexão · os pedidos atualizam quando voltar". Pull to refresh mostra o erro só se falhar |
| Scan de rótulo que o aparelho não tem (§4.1 passo 5) | Guarda a leitura como contribuição pendente e diz "Vamos procurar este vinho quando houver conexão" |
| Enviar vinho a amigo, aceitar pedido | Escrita otimista: aparece feito, vai para a fila (já existe padrão em `republishIfStale`) |
| "Could not open UVVA" | Só para erros locais (loja corrompida, sem espaço). Nunca por rede |

## 8. Como testar

- **Network Link Conditioner** (Ajustes › Developer no iPhone): perfis *100% Loss*, *Very Bad Network*, *Edge*. Testar os três cenários do §1 em cada um.
- **Modo avião** com Wi-Fi ligado a um hotspot sem internet (o caso "liga mas não passa nada").
- **Testes automáticos:** dobles de `SocialService`, `WineSharingService` e `CatalogCloudService` que nunca respondem ou demoram 30 s; asserção de que a rota chega a `.tabs` em ≤ limite + margem.

### Critérios de aceite

| Cenário | Meta |
| --- | --- |
| Qualquer usuário, qualquer rede | Splash ≤ ~2 s além do trabalho local |
| Reinstalação sem rede | Abre na Home com os vinhos da semente; nada de tela de erro |
| A rede volta | Dados atualizam sozinhos em ≤ ~5 s, sem o usuário fazer nada |

## 9. Ordem

| Parte | Esforço | Impacto |
| --- | --- | --- |
| A · nada sem limite na Splash | Pequeno | Alto: acaba a Splash de minutos para quem já usa o app |
| B · timeouts do CloudKit | Pequeno/médio | Médio: pedidos falham em segundos, não em minutos |
| C · semente do catálogo | Médio (script + import + docs) | Alto: primeira abertura e reinstalação sem rede |
| D · rede volta | Médio | Médio: dados frescos sem reabrir o app |
| E · estados na UI | Pequeno por tela | Médio: o usuário entende o que está acontecendo |

Fora deste plano: o login e a procura da conta no Onboarding (`CloudKitAccountLookup`) com rede má, e um `BGAppRefreshTask` para o delta diário.
