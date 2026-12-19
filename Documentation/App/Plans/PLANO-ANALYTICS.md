# UVVA · Plano de Analytics

> Estado (2026-12-14): ferramenta escolhida, Firebase. **F0 em curso**, ver §11. A app está na versão 0.1, ainda sem analytics nem compras.

## 1. Para que serve

Duas perguntas guiam tudo o que se mede:

1. **Onde a UVVA cria valor?** Que features trazem as pessoas de volta, o que elas usam em cada semana, onde desistem.
2. **Onde e como cobrar?** Que momentos têm intenção suficiente para uma assinatura, quanto se usa cada um, e que limite toca só quem já tira muito valor da app.

Hoje vale a **SHARED-R01** (app 100% gratuita, sem paywall). Este plano não a muda: mede primeiro, com a app gratuita, e só depois propõe onde cobrar (§7). As telas de paywall que o canvas já desenhou (Lesson limit, "Buy the course · €9", Notes limit, "Unlock this table · €1,99", "Go Premium", "Premium lifetime") são as hipóteses de partida que os dados vão confirmar ou descartar.

## 2. Princípios

- **Sem dados pessoais.** Nunca nome, telefone, handle, foto, texto de notas, nome de amigos ou contatos. Vinhos entram pela `wineKey` (catálogo público), nunca o texto lido de um rótulo.
- **Sem ATT, com consentimento.** A app não liga o `AdSupport` nem lê o IDFA, por isso não pede "Allow UVVA to track you". Mas o Firebase guarda um identificador no aparelho e envia dados para a Google, e na Europa isso pede consentimento (RGPD). A recolha só começa depois de a pessoa aceitar (§9.3). Um toggle "Share usage data" em Settings (YOU) liga e desliga.
- **Sem servidor próprio**, como o resto da arquitetura (ARCHITECTURE §1): o SDK envia direto para o Firebase.
- **Dev e produção separados.** Dois projetos Firebase: `UVVA Dev` (builds Debug, simulador, `-UVVADemoAccount`) e `UVVA` (TestFlight e App Store). Os testes de desenvolvimento nunca sujam os números reais.
- **Poucos eventos, bem nomeados.** Cada evento responde a uma pergunta da §4. Evento sem pergunta não entra.

## 3. Ferramentas

| Para quê | Recomendação | Porquê |
| --- | --- | --- |
| Uso da app (eventos, funis, retenção, coortes) | **Firebase Analytics** (Google Analytics 4) | Decidido em 2026-12-14. Grátis e sem limite prático de eventos, o mais usado no mercado iOS, tem funis e coortes (Explorations do GA4), DebugView para ver os eventos ao vivo, e exportação para **BigQuery** para perguntas que o painel não responde. Serve também o Android, se vier. |
| Crashes | **Firebase Crashlytics** | Vem no mesmo SDK e no mesmo projeto, grátis. Um crash numa lição ou no scan explica abandonos que os eventos sozinhos não explicam. |
| Testes A/B e valores remotos (F2/F3) | **Firebase Remote Config + A/B Testing** | Mudar o limite gratuito, o texto ou o momento do paywall sem uma versão nova da app, e comparar variantes. |
| Instalações, origem, conversão da App Store | **App Store Connect Analytics** | Já existe e é grátis: impressões, página do produto → download, fontes (pesquisa, referral, web). |
| Compras e assinaturas (só na fase F3) | **StoreKit 2 + RevenueCat** | Sem servidor, a app não recebe renovações, cancelamentos e reembolsos (App Store Server Notifications). O RevenueCat recebe-os, dá MRR, churn e trial → pago, e envia esses eventos para o Firebase, para os funis ficarem completos. Grátis até um volume de receita mensal. |

Alternativas consideradas: **TelemetryDeck** (privacidade por desenho, sem consentimento, servidores na UE, mas menos usado e menos poderoso) e **PostHog** (feature flags e replays, mais pesado). Ficou o Firebase por ser o padrão do mercado.

## 4. Perguntas e métricas

### 4.1 North Star

**Decisões de vinho por semana**: utilizadores que, numa semana, tomaram pelo menos uma decisão de vinho com a UVVA — avaliaram um vinho no Cellar, abriram um resultado de "Find my wine", escolheram um vinho na carta de um restaurante (WINELIST) ou montaram uma mesa (Friends). É o momento em que o mapa de paladar serve para alguma coisa real, e é onde a assinatura terá de estar.

### 4.2 Ativação

Um utilizador está **ativado** quando, nos primeiros 7 dias: terminou o Quiz (tem mapa) **e** tomou a primeira decisão de vinho. Métrica: % de instalações ativadas, e tempo até à ativação.

### 4.3 Perguntas por área

| Área | Perguntas |
| --- | --- |
| Onboarding + Quiz | Onde se perde gente entre o Splash e o mapa? Quem dá o telefone e os contatos traz mais amigos? Quanto tempo leva o Quiz? Quantos o refazem? |
| Home | Que card é tocado (vinhos para o paladar, Find my wine, curso, mesa, amigo fixado)? "Show another" é usado quantas vezes até "Add to cellar"? |
| Scan / Carta (WINELIST) | Quantas leituras de carta por utilizador por mês? Quantas dão sugestões? Quantas acabam num vinho escolhido? Em que dia da semana e hora? |
| Cellar | Notas por utilizador por mês (distribuição p50/p75/p90). Câmara vs. preencher à mão. Taxa de rótulo não lido. Yes/Maybe/No. |
| Learn | Lições começadas vs. terminadas, por módulo e tipo (path, grape, region). Em que passo se abandona. Certificados. Lembrete diário liga? |
| Friends | Convites enviados → instalações pelo link → amizades. Mesas montadas, "Perfect dinner" partilhado, vinhos enviados. |
| Partilha | Que formato (Story, WhatsApp, imagem) e de onde (mapa, certificado, mesa, lição). Partilhas que trazem instalações. |
| Retenção | D1, D7, D30 por coorte de semana de instalação, e por feature usada na primeira semana (quem usa X volta mais?). |

## 5. Eventos

### 5.1 Convenção

- Nome: `area_objeto_acao`, minúsculas, verbo no passado: `cellar_note_saved`, `learn_lesson_completed`. O Firebase só aceita letras, números e `_`, até 40 caracteres, começando por letra.
- Nunca usar nomes reservados do Firebase (`first_open`, `session_start`, `screen_view`, `notification_open`, `app_update`, `in_app_purchase`…) nem os prefixos `firebase_`, `google_` e `ga_`.
- Onde o Firebase tem um **evento recomendado**, usá-lo, porque entra nos relatórios prontos: `login` (`method`: `apple`, `google`), `tutorial_begin` / `tutorial_complete` (o tour). As partilhas da tabela continuam com nomes próprios e enviam também `share` (`content_type`: `map`, `certificate`, `lesson`, `table`, `invite`; `method`: `story`, `whatsapp`, `image`, `link`).
- Parâmetros em `snake_case`, até 25 por evento, só valores de listas fechadas ou números. Contagens vão em **faixas** (`0`, `1`, `2-5`, `6-20`, `21+`) para não identificar ninguém.
- Telas: o Firebase regista `screen_view` sozinho com o UIKit, mas não com SwiftUI. Enviamos `screen_view` à mão (`screen_name`) nas telas principais, com um modificador `.analyticsScreen("cellar")`.
- Cada evento leva a regra de negócio que o define (coluna "Regra").

### 5.2 Propriedades do utilizador (user properties)

O Firebase já junta a todos os eventos a versão da app, o sistema, o modelo, a língua e o país, e sabe a data da instalação (`first_open`). O resto vai como **user property** (máximo 25), atualizada quando muda: `has_map`, `friends_count` (faixa), `cellar_count` (faixa), `lessons_completed` (faixa), `reminder_on`. Na F3: `plan` (`free`, `trial`, `premium`).

### 5.3 Catálogo

**App e sessão**

| Evento | Parâmetros | Regra |
| --- | --- | --- |
| `app_launched` | `cold_start`, `from` (`icon`, `notification`, `invite_link`, `share_link`) | — |
| `app_tab_opened` | `tab` (`home`, `learn`, `cellar`, `friends`, `you`) | — |
| `notification_opened` | `kind` (`friend_request`, `shared_wine`, `announcement`, `reminder`) | HOME-R04a, YOU-R20 |

**Onboarding e Quiz** (funil completo, um evento por passo)

| Evento | Parâmetros | Regra |
| --- | --- | --- |
| `onboarding_step_viewed` | `step` (`splash`, `welcome`, `name`, `phone`, `legal`, `contacts`, `find_friends`) | ONB-R00… |
| `login` (recomendado) / `onboarding_login_failed` | `method` (`apple`, `google`), `is_returning` | ONB-R30, ONB-R38, ONB-R27 |
| `onboarding_phone_saved` / `_skipped` | — | ONB-R07 |
| `onboarding_contacts_answered` | `granted` | ONB-R36a |
| `onboarding_invite_sent` | `channel` (`sms`) | ONB-R37a |
| `quiz_started` | `entry` (`onboarding`, `you_redo`…) | QUIZ-R24 |
| `quiz_question_changed` | `axis` | QUIZ-R09 |
| `quiz_abandoned` | `last_axis_index` | QUIZ-R13a, QUIZ-R26 |
| `quiz_completed` | `duration_s` (faixa), `is_redo` | QUIZ-R18, QUIZ-R18a |
| `map_shared` | `from` (`quiz`, `you`), `format` | QUIZ-R20, YOU-R12 |
| `tutorial_begin` / `tutorial_complete` (recomendados) / `tour_skipped` | `tour`, `step` | HOME-R29…R33 |

**Home**

| Evento | Parâmetros | Regra |
| --- | --- | --- |
| `home_card_tapped` | `card` (`palate_wines`, `find_my_wine`, `course`, `table`, `pinned_friend`, `map`) | HOME-R01 |
| `home_wine_sheet_opened` | `source` (`palate`, `find_my_wine`), `match` (faixa %) | HOME-R28a |
| `home_find_my_wine_searched` | `notes_count`, `type` | HOME-R27, HOME-R28 |
| `home_find_my_wine_another` | `index` | HOME-R28 |
| `home_wine_added_to_cellar` | `source` | HOME-R24 |

**Scan e carta de vinhos**

| Evento | Parâmetros | Regra |
| --- | --- | --- |
| `scan_opened` | `from` (`home`, `cellar`, `friend`), `mode` (`label`, `wine_list`) | HOME-R03, WINELIST-R01 |
| `winelist_read` | `pages`, `wines_found` (faixa), `recognized` (faixa) | WINELIST-R03…R05 |
| `winelist_read_failed` | `reason` (`not_a_list`, `unreadable`) | WINELIST-R04a |
| `winelist_suggestions_shown` | `count`, `for_two` | WINELIST-R07, HOME-R11a |
| `winelist_wine_chosen` | `rank` (posição na sugestão), `match` (faixa) | WINELIST-R07 |

**Cellar**

| Evento | Parâmetros | Regra |
| --- | --- | --- |
| `cellar_label_read` | `result` (`ok`, `unreadable`, `not_a_wine`), `in_catalog` | CELLAR-R17, R21, R21a |
| `cellar_note_started` | `from` (`camera`, `gallery`, `manual`, `home`, `friend`) | CELLAR-R14, R16a, R23 |
| `cellar_note_saved` | `verdict` (`yes`, `maybe`, `no`, `none`), `has_photo`, `has_text`, `chips_count`, `is_update` | CELLAR-R18, R19, R13b |
| `cellar_note_discarded` | `step` | CELLAR-R25 |
| `cellar_note_deleted` | — | CELLAR-R28 |
| `cellar_filter_used` | `filter` (`tag`, `type`, `grape`, `region`, `producer`, `search`) | CELLAR-R10, R11 |
| `map_changed` | `cause` (`rating`, `quiz`, `recalc`) | CELLAR-R29, QUIZ-R17 |

**Learn**

| Evento | Parâmetros | Regra |
| --- | --- | --- |
| `learn_course_opened` | `module_type` (`path`, `grape`, `region`), `module_id`, `from` | LEARN-R01, R04 |
| `learn_lesson_started` | `lesson_id`, `is_resume` | LEARN-R14 |
| `learn_lesson_step_answered` | `step_kind`, `correct` | LEARN-R17 |
| `learn_lesson_abandoned` | `lesson_id`, `step_index` | LEARN-R14 |
| `learn_lesson_completed` | `lesson_id`, `score` (faixa), `xp` | LEARN-R19, R20 |
| `learn_certificate_earned` | `module_id` | YOU-R23 |
| `learn_shared` | `what` (`lesson`, `certificate`), `format` | LEARN-R23, R24, YOU-R25 |
| `reminder_saved` / `_turned_off` | `weekdays_count`, `hour` (faixa) | YOU-R16…R19 |

**Friends**

| Evento | Parâmetros | Regra |
| --- | --- | --- |
| `friends_invite_shared` | `from` (`friends`, `map`, `onboarding`), `channel` | FRI-R06, YOU-R12 |
| `friends_request_sent` | `via` (`quick_add`, `handle`, `invite_link`) | FRI-R07, R07c, R08 |
| `friends_request_answered` | `accepted` | FRI-R08a |
| `friends_profile_opened` | `tab` | FRI-R10 |
| `friends_wine_sent` | — | FRI-R11b |
| `table_created` | `kind` (`two`, `group`), `size` | FRI-R13, R18 |
| `table_dinner_generated` | `kind` | FRI-R13a, R15 |
| `table_saved` / `table_shared` | `format` | FRI-R15b, R21 |

**Instalação por convite** — o link `uvva.app/invite/<id>` leva `?src=map|table|certificate|friends`, e o primeiro `app_launched` depois da instalação regista `from: invite_link` e `src`. Assim cada partilha tem uma taxa de instalação. (Atribuição exata entre o clique e a instalação não é possível sem fingerprinting; aceitamos a aproximação.)

**Monetização** (só na F2/F3, §7)

| Evento | Parâmetros |
| --- | --- |
| `paywall_viewed` | `trigger` (`winelist_limit`, `notes_limit`, `course_locked`, `table_locked`, `you`, `onboarding`), `variant` |
| `paywall_plan_selected` | `plan` (`monthly`, `yearly`, `lifetime`) |
| `paywall_dismissed` | `trigger`, `seconds` (faixa) |
| `purchase_started` / `_completed` / `_failed` / `_restored` | `plan`, `is_trial` |
| Renovações, cancelamentos, reembolsos | vêm do RevenueCat, não da app |

## 6. Painéis

1. **Semana** — North Star, utilizadores ativos (DAU/WAU/MAU), instalações, % ativados.
2. **Onboarding** — funil Splash → login → nome → telefone → legal → contatos → Quiz começado → Quiz terminado → mapa partilhado → primeira decisão.
3. **Retenção** — D1/D7/D30 por coorte; e a mesma curva separada por "usou X na primeira semana" (Cellar, carta, Learn, mesa). A feature que mais levanta a retenção é a que tem de ficar gratuita ou ser o gancho do trial.
4. **Features** — alcance (% de WAU que usa) × frequência (vezes por utilizador por semana) por feature.
5. **Viral** — convites → instalações → amizades; coeficiente K aproximado.
6. **Monetização (F2+)** — paywall vista → plano → compra por gatilho; trial → pago; MRR, churn, LTV (RevenueCat).

## 7. Monetização: como os dados escolhem onde cobrar

### 7.1 Os candidatos

| Candidato | Hipótese | O que tem de ser verdade para cobrar |
| --- | --- | --- |
| **Carta do restaurante** (WINELIST) | Momento de maior intenção: a pessoa vai gastar dinheiro num vinho agora. | Uso recorrente (≥ 1×/mês em quem usa), alta taxa de `winelist_wine_chosen`, retenção maior em quem usa. |
| **Cellar ilimitado** (Notes limit) | Quem guarda muitas notas é o utilizador mais comprometido. | O limite (ex.: N notas) só toca os ~10–20% de cima da distribuição, e esses retêm bem. |
| **Cursos avançados + certificados** (Lesson limit, "Buy the course") | Aprender tem valor percebido claro; cursos são conteúdo "premium" natural. | Taxa de conclusão alta nos primeiros módulos; abandono baixo; certificados partilhados. |
| **Mesas de grupo** (Table locked) | Uso social e ocasional (jantares). | Frequência suficiente; senão é melhor compra avulsa ou gratuita como motor viral. |
| **Mapa ao longo do tempo / insights** | "Para onde o meu paladar está a ir" (YOU-R10, R11). | Uso de You › Map › Over time por quem avalia muitos vinhos. |

### 7.2 O critério

Para cada candidato, durante a fase gratuita (F1), calcular:

- **Alcance:** % dos ativos semanais que usa.
- **Frequência:** usos por utilizador por mês (p50, p75, p90).
- **Ligação à retenção:** D30 de quem usou vs. quem não usou na primeira semana.
- **Intenção:** a ação acontece num momento de compra ou decisão (carta, Find my wine) ou de investimento pessoal (Cellar, cursos)?
- **Papel viral:** a feature traz instalações? (mesas, partilha do mapa)

Regras de decisão:

- **Fica gratuito** o que ativa e o que é viral: Quiz, mapa, Home, primeiras lições, convites e mesas para dois. Cobrar aqui corta o topo do funil.
- **Entra no Premium** o que tem alta intenção e alta frequência nos utilizadores de cima. O limite gratuito põe-se onde o **p75** de uso mensal fica confortável, para que só ~25% bata nele, e esses sejam os que mais retêm.
- **Compra avulsa** (se fizer sentido) para uso raro e de valor claro (um curso, uma mesa de grupo especial).

### 7.3 Onde mostrar o paywall

No momento do valor, nunca antes: depois de uma leitura de carta com sugestões boas, ao guardar a nota N+1, ao terminar o último módulo gratuito com certificado. E um ponto calmo e sempre disponível em You. O onboarding pode mostrar a oferta de trial **depois** do mapa pronto (o "aha"), nunca antes. Medir `paywall.viewed → purchase.completed` por gatilho dirá qual converte.

### 7.4 Modelo de preço a testar

Assinatura anual como opção principal (com trial de 7 dias), mensal como âncora, e talvez "Premium lifetime" (já desenhado) para os mais entusiastas no lançamento. O preço testa-se no RevenueCat (Experiments) com dois ou três valores; o momento e o texto do paywall, no Firebase A/B Testing (Remote Config), medindo receita por utilizador exposto, não só conversão.

## 8. Fases

| Fase | Quando | O quê | Sai quando |
| --- | --- | --- | --- |
| **F0 · Instrumentar** | Antes do primeiro TestFlight público | Firebase (Dev e produção) com Analytics e Crashlytics, camada `Analytics` (§9), eventos da §5 menos monetização, consentimento no Legal e em Settings, rótulo de privacidade da App Store, painéis 1–5 (Explorations do GA4). | Eventos chegam e batem com o uso real em TestFlight. |
| **F1 · Aprender** | Primeiras 6–8 semanas, ou ~1.000 ativos semanais | App 100% gratuita (SHARED-R01). Ler funis, retenção, distribuições de uso dos candidatos da §7.1. Entrevistar 5–10 utilizadores de cima. | Escolhidos 1–2 candidatos e o limite gratuito. |
| **F2 · Validar** | 2–4 semanas | Sem cobrar ainda: um "Go Premium" em You com lista de benefícios e "Notify me" (mede interesse real), ou um questionário de preço curto. Precisa de mudar a SHARED-R01. | Interesse claro num pacote e numa faixa de preço. |
| **F3 · Cobrar** | Lançamento do Premium | StoreKit 2 + RevenueCat, paywall nos gatilhos escolhidos, eventos de monetização, painel 6. Teste A/B de preço/paywall. | — (contínuo) |

## 9. Implementação

### 9.1 Camadas

O Firebase fica **só no target da app**. Os packages (`Core`, `Features`) não o conhecem, como hoje não conhecem o CloudKit diretamente: assim os testes dos packages não arrastam o SDK, e trocar de ferramenta um dia só mexe num arquivo.

- **`Core`**: `protocol Analytics: Sendable { func track(_ event: AnalyticsEvent); func set(_ property: AnalyticsUserProperty) }` e `enum AnalyticsEvent` com um caso por evento da §5 e parâmetros tipados. Nenhum `String` livre: o compilador garante o catálogo e os limites do Firebase. Um `NoopAnalytics` para previews.
- **App (`UVVA/App/Services`)**: `FirebaseAnalyticsService`, que traduz cada `AnalyticsEvent` para `Analytics.logEvent(name, parameters:)` e cada propriedade para `Analytics.setUserProperty(_:forName:)`.
- **Injeção**: como os outros serviços (`AppStores`), passado aos módulos de feature; os view models chamam `analytics.track(...)` na ação, não na view.
- **Testes**: `RecordingAnalytics` nos `*Tests` para verificar que as ações principais (Quiz terminado, nota guardada, lição terminada, carta lida) emitem o evento certo.

### 9.2 Montagem do Firebase

- Swift Package Manager: `https://github.com/firebase/firebase-ios-sdk`, produtos `FirebaseAnalytics` e `FirebaseCrashlytics` (mais tarde `FirebaseRemoteConfig`). Não ligar o `AdSupport`.
- Dois `GoogleService-Info.plist` (Dev e produção, §2), escolhidos pela configuração de build; nenhum dos dois vai para o repositório público se o repositório for aberto.
- `FirebaseApp.configure()` no arranque da app (`UVVAApp`), fora do caminho crítico do Splash.
- Crashlytics: a fase de build que envia os dSYMs ao Firebase, para os crashes virem com nomes de funções.
- Ver eventos ao vivo: argumento de lançamento `-FIRDebugEnabled` no esquema Debug e a **DebugView** da consola Firebase.
- ID do utilizador: não usar `setUserID` com o `Profile.id`. Se quisermos ligar os aparelhos da mesma pessoa (decisão 2 da §10), usar um hash do `Profile.id`, nunca o `id` cru.

### 9.3 Consentimento

- Por padrão a recolha fica desligada (`FIREBASE_ANALYTICS_COLLECTION_ENABLED = NO` e Consent Mode com `analytics_storage` negado no `Info.plist`). `ad_storage`, `ad_user_data` e `ad_personalization` ficam sempre negados: a UVVA não faz publicidade.
- Na tela Legal do onboarding (ONB-R08, texto já provisório) entra uma linha "Share usage data to improve UVVA", desmarcada, que a pessoa pode marcar. Ao aceitar: `Analytics.setAnalyticsCollectionEnabled(true)` e `analytics_storage` concedido.
- Em YOU › Settings, "Share usage data" (nova regra YOU) mostra e muda a mesma escolha. Guardada em `UserDefaults` (é do aparelho).
- Crashlytics segue a mesma escolha.
- A taxa de aceitação é ela própria uma métrica: se for baixa, os números da §6 são uma amostra, e é preciso lê-los como tal.

### 9.4 Privacidade e documentação

- **Rótulo da App Store**: "Identifiers › Device ID" (o ID de instância do Firebase), "Usage Data › Product Interaction" e "Diagnostics › Crash Data"; não ligados à identidade, sem tracking. Atualizar o texto Legal (ONB-R08a) e a política de privacidade a dizer que se usa o Google Analytics for Firebase.
- **Documentação**: depois de aprovado, a §5 passa para `Documentation/App/Features/Shared/ANALYTICS.md` como fonte de verdade do catálogo, e cada regra nova que mexa numa ação lembra o evento.

## 10. Decisões em aberto

1. ~~TelemetryDeck ou PostHog?~~ Decidido em 2026-12-14: **Firebase** (§3).
2. O ID anonimizado deve ligar aparelhos do mesmo utilizador (hash do `Profile.id`) ou ser por aparelho?
3. A F2 ("Go Premium" com "Notify me") muda a SHARED-R01 — quando?
4. Compra avulsa (curso, mesa) entra no modelo ou só assinatura?
5. Qual o volume mínimo de utilizadores para confiar nas decisões da F1?

## 11. Estado da F0

Feito (2026-12-14 e 15):

- `Core/Analytics`: o protocolo `Analytics`, o catálogo `AnalyticsEvent` (toda a §5 menos monetização), as user properties, as faixas, `NoopAnalytics`, `RecordingAnalytics`, `AnalyticsConsent`, e `\.analytics` no environment do SwiftUI com `.analyticsScreen(_:)`. `AnalyticsEventTests` verifica as regras de nomes do Firebase em todo o catálogo.
- App: `UVVA/App/Analytics/AppAnalytics.swift` — o serviço Firebase (só ativo com o `GoogleService-Info.plist`; sem ele, a consola em Debug), o consentimento em `UserDefaults` e o arranque no `AppDelegate`. `Info.plist` com a recolha desligada por padrão.
- Xcode: o package `firebase-ios-sdk` 13.x (FirebaseAnalytics, FirebaseCrashlytics), `-ObjC`, e as fases "Firebase config" (copia `Application/Firebase/Dev` ou `Prod`, ver o README da pasta) e "Crashlytics dSYMs".
- Consentimento: na Welcome (ONB-R31a) e em YOU › Settings (YOU-R22a).
- Eventos ligados: abas, cada passo do onboarding, `login`, falha de login, telefone, contatos, Quiz (começado, terminado, abandonado), tour, cards da Home, Find my wine e "Show another", scan, carta (lida, falhada, sugestões, vinho escolhido com a posição), rótulo lido, nota (começada, guardada, descartada, apagada), filtros do Cellar, cursos, lições, certificados, lembrete, pedidos de amizade, vinho enviado, mesas, jantares, mesas guardadas, e `share` em todas as partilhas (SHARED-R20, pelo environment `shareContent` / `shareTracker` do DesignSystem).
- `screen_view`: lição, Settings, perfil do amigo, mesa de grupo, carta, nova nota.
- User properties: `has_map`, `cellar_count`, `friends_count`, `lessons_completed`, `reminder_on`.
- Testes com `RecordingAnalytics` no Quiz.

Limites conhecidos:

- `tutorial_complete` conta também quem salta o tour (o tour tem uma só saída).
- `app_launched` e `notification_opened` só para os vinhos recebidos: o Firebase já regista as sessões (`session_start`) e a abertura das notificações dele.
- Os testes compilam, mas não foram corridos fora do Xcode (o runner do simulador não arrancou neste ambiente).

Falta (manual): os dois projetos na consola Firebase e os dois `GoogleService-Info.plist`; ver os eventos na DebugView; o rótulo de privacidade da App Store; o texto Legal e a política de privacidade.
