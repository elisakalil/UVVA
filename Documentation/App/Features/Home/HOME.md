# UVVA · Home

> Status: rascunho v0.2 · 2026-10-31
> Depende de: [`SHARED.md`](../Shared/SHARED.md), [`QUIZZ.md`](../Quizz/QUIZZ.md)
> Fonte: canvas UVVA App, artboards Home e Home · Guided tour.

## 1. Objetivo

A Home é a primeira aba da app. Ela junta, numa lista fixa de cards, o que é mais útil para o usuário hoje: um vinho com prato, os amigos, a lição em andamento, o efeito do último vinho no paladar, atalhos para aprender e vinhos para avaliar.

Cada card decide sozinho se aparece e em que variante, a partir do seu próprio estado. Não existe um modo "primeiro uso" da Home inteira.

A Home também é dona do **tour guiado** (seção 5): uma camada por cima da Home que aparece uma única vez, depois do primeiro mapa, e mostra onde fica cada coisa. O tour não muda os cards; só os destaca.

## 2. Dados que a Home lê

| Dado | De onde vem | Usado por |
| --- | --- | --- |
| `user.firstName` | Onboarding | Header, Tour guiado |
| `palateMap` | Quiz | Vinhos para o paladar |
| `seenTours` (por conta; o tour da Home é `"home"`) | Home | Tour guiado |
| `quizExit` (`.homeWithTour`) | Quiz (QUIZ-R25) | Tour guiado |
| `friends: [Friend]` (com `hasMap`, `compatibility`) | Friends | Card de amigos |
| `moduleProgress: [ModuleProgress]` (com `lastOpenedAt`, lição e passo atuais) | Learn | Continuar lição |
| `lastRating: Rating?` (com variação por eixo) | Cellar / Home | Eixo que mudou |
| `ratedWineIDs: Set<WineID>` | Cellar / Home | Vinhos para o paladar |
| `wineCatalog: [Wine]` | Catálogo | Vinhos para o paladar, Escolha o seu vinho |
| `tasted: [CellarEntry]` (os do Cellar com veredito) | Cellar | Por onde sua taça passou |
| `certificates: [Certificate]` | Learn | Por onde sua taça passou (regiões) |
| `notifications: [Notification]` (com `isRead`) | Notificações | Header |
| `clock` | Aparelho | Learn (sugestões do dia) |

**Para TDD:** a montagem dos cards é uma função pura, sem UI:

```swift
HomeCardsBuilder.build(from: HomeState, now: Date, calendar: Calendar) -> [HomeCard]
```

`HomeCard` é um enum com um caso por card e variante (por exemplo `.friends(.invite)`, `.friends(.match(friend))`, `.friends(.setTable)`). Os testes montam um `HomeState` e verificam a lista que sai.

## 3. Ordem dos cards

**HOME-R01 · Ordem fixa.** Os cards aparecem sempre nesta ordem. Um card que não aparece não deixa espaço vazio; os seguintes sobem.

| # | Card | Pode não aparecer? |
| --- | --- | --- |
| 1 | Header (saudação, `+`, sino) | Não |
| 2 | Por onde sua taça passou (mapa) | Não |
| 3 | Amigos | Não (muda de variante) |
| 4 | Continuar lição | Sim |
| 5 | O eixo que mudou | Sim |
| 6 | Learn (A region, A grape, A lesson) | Não |
| 7 | Vinhos para o seu paladar | Sim |
| 8 | Escolha o seu vinho | Não |

**Critérios**
- Dado um estado em que todos os cards aparecem, quando a Home é montada, então a lista tem os 8 cards na ordem da tabela.
- Dado um estado sem lição em andamento e sem avaliações, quando a Home é montada, então "Continuar lição" e "O eixo que mudou" não estão na lista, e a ordem dos outros se mantém.

---

## 4. Regras por card

### 4.1 Header

**HOME-R02 · Saudação.** Mostra "Welcome back, [primeiro nome]".

**HOME-R03 · Scan (2026-12-13).** O scan nunca sai da tela: é o primeiro item da lista, entre a saudação e "Where your glass has been", um botão branco da largura da página, "Scan a label" (pt-BR "Escanear rótulo"), com o ícone de scan (os quatro cantos de um visor e uma linha de leitura, em traço fino, como o sino). Quando ele passa por baixo do header, aparece no header um círculo creme com o mesmo ícone, alinhado ao logo, e some de novo quando o botão volta. Substitui o `+`. Abre o scan com dois modos no topo: **Label**, o fluxo de nova nota do Cellar (câmera: frente, contrarrótulo, leitura; ver `CELLAR.md`), e **Wine list**, a carta de vinhos do restaurante (ver [`WINELIST.md`](WINELIST.md)).

**HOME-R04 · Sino.**
- O sino está sempre visível.
- Mostra um ponto quando existe pelo menos uma notificação não lida.
- Tocar no sino abre a lista de notificações.
- Uma notificação passa a lida quando o usuário a abre (toca nela). Abrir a lista não marca nada como lido.
- A lista cobre a tela, sobre a Home desfocada: "Notifications" e "Close" no topo; cada linha tem um ponto (cheio se não lida), o texto e quando aconteceu ("Just now", "2 hours ago", "Yesterday"). Sem notificações, uma frase diz o que vai aparecer ali.

**HOME-R04a · O que gera as notificações.** Nada é escrito à mão nem por um servidor: a lista é calculada no aparelho a cada carga da Home, a partir do que já aconteceu. Fica guardado só quais foram lidas (store Personal, sincronizado pelo iCloud).

| Notificação | Vem de | Texto |
| --- | --- | --- |
| Pedido de amizade | Pedidos recebidos e não respondidos, como na aba Friends (FRI-R08a) | "[nome] wants to compare palates with you" |
| Novo amigo | Amigos, pela data em que a amizade se fez | "[nome] is now your friend. You are a [n]% match." |
| Vinho recebido | Vinhos enviados ao usuário (FRI-R11c) | "[nome] sent you a wine: [vinho]" |
| Mapa mexeu | A última avaliação, pelo eixo que mais mexeu (HOME-R15) | "Your palate map moved: more/less [eixo]" |
| Lição à espera | A lição do card Continuar (HOME-R13), um dia depois de aberta pela última vez | "[curso], lesson [n] is waiting" |

- Mostra só os últimos 30 dias, até 30 notificações, as mais recentes primeiro.
- Cada notificação tem um id do acontecimento (ex.: o pedido e a sua data). Um vinho enviado de novo, ou outra lição do mesmo curso, é uma notificação nova.
- Os pedidos e os vinhos vêm da base pública: são lidos depois da Home aparecer, ao voltar à Home e ao tocar no sino. Sem rede, a lista mostra o resto.

**HOME-R04b · Para onde leva.** Pedido de amizade: aba Friends. Novo amigo: a mesa com esse amigo (FRI-R13). Vinho recebido: o vinho, sobre a aba Friends. Mapa mexeu: You › Map, em "Over time" (YOU-R03). Lição à espera: o curso.

**HOME-R05 · Scroll.** Ao rolar, o logo encolhe e a saudação desaparece. O `+` e o sino ficam visíveis.

**Critérios**
- Dadas 0 notificações não lidas, então o sino não tem ponto.
- Dadas 2 não lidas, quando o usuário abre a lista sem tocar em nenhuma, então o ponto continua.
- Dadas 2 não lidas, quando o usuário abre uma delas, então resta 1 não lida e o ponto continua.
- Dada 1 não lida, quando o usuário a abre, então o ponto some.
- Dado um pedido de amizade recebido há 1 hora, quando a Home carrega, então a lista mostra "[nome] wants to compare palates with you" e o sino tem ponto.
- Dados dois cursos começados, quando a Home carrega, então só a lição do curso aberto por último aparece como à espera.
- Dada uma notificação lida, quando a app abre de novo, então continua lida.

### 4.2 Por onde sua taça passou (2026-11-29)

**HOME-R06 · O mapa no topo (2026-11-29; só vinhos provados desde 2026-11-30).** O primeiro card depois do header é "Where your glass has been" (pt-BR "Por onde sua taça passou"), que saiu de You › Progress (antes YOU-R07a). Substitui o melhor match (vinho e prato), que saiu da app.
- **Título:** "Where your glass has been", numa fonte simples e de peso médio, que se destaca pelo peso e não pelo tamanho (2026-11-29).
- **Subtítulo:** de quantas regiões e de quantos países vieram os vinhos provados (os do Cellar com veredito): "8 regions · 5 countries" (pt-BR "8 regiões · 5 países"). Cada nome conta uma vez, sem diferença entre maiúsculas e minúsculas; um vinho sem região conta só no país. 1 região e 1 país vão no singular.
- **Miniatura:** o mapa-múndi parado, sem legenda. Só os vinhos provados contam: eles aparecem pintados na terra em **branco**, numa mancha que esmaece a partir do lugar; quanto mais garrafas de um lugar, maior a mancha. No card, o desenho é mais forte que na tela cheia, para ler de relance sobre o vidro: terra mais preenchida, contorno quase opaco e mais grosso, e a mancha já branca cheia com 1 garrafa, mais larga e esmaecendo mais devagar (2026-11-29). A mancha de um lugar nunca sai do continente dele: um vinho de Portugal pinta no máximo a Europa, nunca o norte da África. Como o atlas tem Europa, África e Ásia num bloco só de terra (e as Américas noutro), os continentes são separados por linhas pelo mar: Gibraltar, Mediterrâneo, Suez e mar Vermelho, Bósforo, Cáucaso, Urais, Panamá e Timor. Chipre, a Geórgia e a Turquia ficam na Ásia. A miniatura é desenhada uma vez e não se mexe, para não pesar na rolagem da Home.
- **Toque:** tocar em qualquer parte do card abre o mapa em tela cheia (HOME-R06a).
- **Vazio:** sem nenhum vinho provado, o card continua lá, com o mundo em branco, o texto "Your first wine shows up here, at the place it was made." (pt-BR "Seu primeiro vinho aparece aqui, no lugar onde foi feito."). Tocar no card abre o scan (HOME-R03). Tocar no card também abre o scan.
- **Quando muda:** com a Home inteira, sob a cortina, depois de uma nota nova, avaliada, editada ou apagada (HOME-R10c). A miniatura fica sob a cortina até o mapa novo estar desenhado: o mapa antigo nunca aparece sem cortina depois da leitura (2026-12-08).

**HOME-R06a · O mapa em tela cheia (2026-11-29).** O mapa ocupa a tela, sobre a foto das colinas, com as manchas em burgundy (o vinho das lições), com "Back" à esquerda e o título à direita, por cima do mapa. A legenda fica no pé, direto sobre o mapa, sem fundo: "BOTTLES 1 ━━ 8+", do vinho transparente (1 garrafa) ao cheio (8 ou mais).
- **Mover:** o mapa abre no zoom mínimo, com o mundo inteiro no quadro, e "Reset" volta a ele. Pinçar aproxima onde estão os dedos; ampliado, arrastar move o mapa para qualquer lado, e ao soltar ele desliza e desacelera. Cada duplo toque aproxima mais um passo e, no máximo, volta ao mundo inteiro. De perto aparecem os nomes dos lugares.
- **Um lugar:** tocar num lugar pintado abre uma folha com o nome do lugar, quantas garrafas e os vinhos provados dali (nome, produtor e safra). Tocar num vinho fecha a folha e o mapa, vai para a Adega e abre a nota desse vinho (CELLAR-R26).
- **Onde cada vinho cai:** na sua região, se ela estiver no atlas; senão, no meio do país, e o lugar leva o nome do país. Sem região nem país conhecidos, o vinho não aparece no mapa nem conta no subtítulo. Vinhos do mesmo lugar dividem a mancha.

**Critérios**
- Dados 3 vinhos provados, 2 do Douro e 1 de Mendoza, quando a Home é montada, então o card 2 é o mapa, com "2 regions · 2 countries".
- Dado um vinho no Cellar como Not yet, então ele não aparece no mapa nem conta no subtítulo.
- Dado um curso de região concluído, então ele não aparece no mapa: só os vinhos provados contam.
- Dado nenhum vinho provado, então o card mostra o mundo em branco, o convite e "Scan a label".
- Dado o mapa em tela cheia, quando o usuário toca num lugar e depois num vinho, então o mapa fecha e a nota do vinho abre na Adega.
- Dada uma nota apagada no Cellar, quando a Home volta a aparecer, então o vinho sai do mapa sem cortina e sem a Home ser lida toda de novo.

**HOME-R07 · Topo do match.** Removida (2026-11-29): o melhor match saiu da Home (HOME-R06).

**HOME-R08 · Pode repetir o Cellar.** Substituída pela HOME-R08a (2026-11-12).

**HOME-R08a · Só vinhos novos (2026-11-12).** Os cards que sugerem vinhos ("A wine for each strong trait" e "Choose yourself") só sugerem vinhos novos: vinhos que não estão no Cellar do usuário, provados ou Not yet. Um vinho avaliado que não está no Cellar (avaliado na Home antes da HOME-R24 atual) continua novo.
- **Uma lista só:** o catálogo é ordenado pelo mapa (SHARED-R07) e os vinhos do Cellar saem dessa lista; os dois cards leem a mesma lista. A Home não lê receitas (2026-11-29: o prato era só do melhor match).
- **Um vinho entra no Cellar:** sai dos dois cards sem ranking novo e sem cortina, porque o mapa não mexeu (HOME-R23). Depois de uma nota nova, a Home é lida toda de novo (HOME-R10c).
- **Um vinho sai do Cellar** (a nota apagada, CELLAR-R29): volta a ser novo, e o catálogo é ordenado de novo para ele voltar ao lugar dele, com a Home inteira sob a cortina (HOME-R10c).
- **Sem travar a app:** o ranking dos vinhos do catálogo é lido na fila do catálogo, fora da main thread; tirar os vinhos do Cellar, montar os cards e a busca de "Find my wine" correm em tarefas em segundo plano. A main thread só publica o resultado, e a Home mostra o que já tinha até lá.

**Critérios**
- Dado o primeiro vinho de "Choose yourself" A, quando A vai para o Cellar, então A sai de "Choose yourself" sem o catálogo ser ordenado de novo.
- Dado um vinho no Cellar como Not yet, então ele não aparece em nenhum dos dois cards.
- Dado um vinho do Cellar cuja nota é apagada, quando a Home volta a aparecer, então ele pode voltar a ser sugerido.
- Dada uma Home aberta, quando um vinho entra no Cellar, então o catálogo não é ordenado de novo.

**HOME-R09 · Receita.** Removida (2026-11-29), com o melhor match.

**HOME-R09a · Find the wine.** Na folha do vinho (HOME-R24, HOME-R28a), abre, dentro da app (Safari em folha), uma pesquisa na internet com o produtor, o nome e o ano do vinho; sem ano, só produtor e nome. O produtor não se repete quando já está no nome (2026-10-31).

**HOME-R10 · Ausência.** Removida (2026-11-29): o mapa do topo aparece sempre, vazio ou não (HOME-R06).

**HOME-R10c · Quando o mapa muda (2026-11-10; todos os cards desde 2026-12-08).** Uma nota nova, avaliada, editada ou apagada pode mover o mapa, e todos os cards da Home seguem o mapa: o match de cada vinho, "A wine for each strong trait", o eixo que mudou, o match com os amigos e o mapa do topo. Por isso a Home é lida toda de novo, sob a cortina de todos os cards.
- **Com a Home na tela** (a nota aberta sobre a Home): a Home é lida na hora.
- **Com a Home fora da tela** (a nota guardada, avaliada ou apagada no Cellar, CELLAR-R29): os cards entram na cortina na hora, para a Home nunca aparecer com os cards antigos como se fossem os de agora. Nada é lido até a Home aparecer de novo; aí ela é lida uma vez só, por mais notas que tenham mudado, e o usuário vê os cards carregarem e voltarem com o estado novo. Uma mudança que chega durante uma leitura mantém a cortina até ser lida também.
- **Loading:** cada card mostra a cortina de uvinhas, em vários tamanhos e opacidades, que escorre devagar de cima para baixo, com o seu tamanho e cantos. O conteúdo some por baixo da cortina e não responde a toques. A Home fica onde estava. Com Reduce Motion, as uvas ficam paradas.
- **Fim:** quando a leitura traz cards diferentes, eles chegam primeiro, ainda sob a cortina, e a página se reacomoda ali (2026-12-08): um card que sai (o eixo que mudou, depois de apagar o último vinho) some num fade rápido (0,15 s) antes de os vizinhos ocuparem o lugar dele; um card que entra aparece num fade (0,3 s) só depois de os vizinhos abrirem espaço (0,2 s); um card que muda de altura cresce ou encolhe. Os outros cards deslizam até o lugar novo num movimento suave (0,45 s), cada um com o seu vidro, nunca o conteúdo antes do fundo. Só depois a cortina sai, num fade lento (1,4 s), sobre cards que já não se mexem. Sem cards diferentes, a cortina sai logo. A cortina fica pelo menos 1,8 s, contados a partir da volta à Home, para ser vista a correr e não como um piscar. O mapa do topo só sai da cortina quando o mapa novo está desenhado (HOME-R06).
- **Só o Cellar mudou** (um vinho que foi para o Cellar pela folha do vinho, HOME-R23): o mapa não mexeu, e a Home lê só o que segue o mapa (o mapa, as avaliações, as chaves do Cellar, os vinhos provados e o ranking do catálogo), sem cortina. Antes de ler o catálogo, a Home compara isso com o que tem: um vinho que entrou no Cellar sai das sugestões sem ranking novo, um que saiu dele obriga a ordenar o catálogo de novo (HOME-R08a), e o mapa do topo é refeito com os vinhos provados de agora (HOME-R06).

**HOME-R10a · Por que foi escolhido.** Removida (2026-11-29), com o melhor match.

**HOME-R10b · With your palate (2026-11-01).** O match em % (QUIZ-R21) e duas linhas, na folha do vinho (HOME-R28a), com "match with your map" (2026-11-25).
- **Em comum:**
  - "High in [a] and [b], like your map." / "High in [a], like your map.";
  - sem eixo alto no mapa: "Bolder than your map, which has no high axis." se o vinho tem algum eixo alto, ou então "Quiet on every axis, like your map.";
  - mapa com um eixo alto só, que o vinho não tem: "Not high in [eixo], the strongest axis on your map.";
  - mapa com vários eixos altos, nenhum no vinho: "Different from the strongest axes on your map."
- **Diferença:** o eixo de maior distância entre vinho e mapa, se for de pelo menos 1.8: "More [eixo] than you usually drink." ou "Less [eixo] than you usually drink."; senão, "Close to your map on every axis."
- Todos os textos estão no catálogo de strings da Home.

**Critérios**
- Dado o vinho A no topo de "Choose yourself", quando o usuário guarda uma nota que avalia um vinho e o mapa passa a estar mais perto do vinho B, então B vai para o topo sem a Home ser reaberta.
- Dada uma nota cujo veredito mudou no Cellar, quando a Home volta a aparecer, então só "Wines for your palate" mostra a cortina, e o resto da Home não é lido.
- Dadas três notas editadas no Cellar, quando a Home volta a aparecer, então o que segue o mapa é lido uma vez.
- Dada uma nota que só mudou o texto, quando a Home volta a aparecer, então não há cortina e o catálogo não é ordenado de novo.
- Dado um mapa todo em 3 e um vinho alto em Fruit (8) e Acidity (7), então os eixos mostrados são Fruit e Acidity primeiro, a frase do card não aparece e a linha em comum é "Bolder than your map, which has no high axis."
- Dado um mapa com sete eixos em 2 e Acidity em 7, e um vinho alto em Floral, então o card nunca diz que o mapa gosta de Floral, e a linha em comum é "Not high in acidity, the strongest axis on your map."
- Dado um mapa com sete eixos em 7 e Oak em 2, e um vinho com Fruit 8 e Acidity 7, então a frase é "Your map likes fruit and acidity, and this wine is high on both."
- Dado que o vinho sugerido já está no Cellar, então ele continua elegível.

### 4.3 Amigos

**HOME-R11 · Três variantes, um card.** O card de amigos sempre aparece, numa das três variantes, conforme o número de amigos (SHARED-R12):

| Amigos | Variante | Texto | Ação |
| --- | --- | --- | --- |
| 0 | Convite | "Invite friends to discover their taste and find the wine you'll both love" | Abre o convite: mapa do paladar e o link `uvva.app/invite/[id do usuário]`, com Story, WhatsApp e Save image (SHARED-R20), ou "Not now" |
| 1 | Match | "X% match with [nome do amigo]" (a % vem de `match.md`) | Abre o perfil do amigo com o scanner por cima (HOME-R11a) |
| 2 ou mais | Mesa | "Set a table with your friends" | Abre Friends em modo de seleção |

**Critérios**
- Dados 0 amigos, então aparece `.friends(.invite)`.
- Dado 1 amigo, Marina, com 82% de compatibilidade, então aparece `.friends(.match)` com "82% match with Marina".
- Dados 2 amigos, então aparece `.friends(.setTable)`.
- Dado um amigo fixado (FRI-R10a), então o match é com ele, mesmo que outro amigo tenha mais compatibilidade; sem amigo fixado, ou se ele já não é amigo, o match é com o amigo de maior compatibilidade.
- Dados 0 amigos, quando o usuário toca no card, então abre a folha de convite com o link `uvva.app/invite/[id do usuário]`.

**HOME-R11a · Scan para os dois (2026-12-13).** Na variante Match, tocar no card abre o perfil do amigo, sem mesa, e logo que ele está na tela o scanner sobe por cima (o mesmo do `+` do perfil, FRI-R12a); o vinho lido abre em Friend Wine, nos dois mapas. Fechar o scanner deixa o perfil; "Back" volta à Home. O card não tem botão: VoiceOver diz "Scan a wine for you and [nome]" como dica.

### 4.4 Continuar lição

**HOME-R12 · Quando aparece.** Aparece quando existe pelo menos um curso em andamento, seja um módulo do curriculum ou um curso de região ou de casta (SHARED-R16, LEARN-R01, LEARN-R02).

**HOME-R13 · Qual curso.** Se houver mais de um curso em andamento, mostra o de `lastOpenedAt` mais recente.

**HOME-R14 · Conteúdo e ação.** Mostra o curso, a lição atual e o progresso. "Continue" abre essa lição no passo onde o usuário parou (SHARED-R17).

**Critérios**
- Dado um módulo com 2 de 5 lições concluídas, então o card aparece e aponta para a lição 3, no passo guardado.
- Dado um módulo com 0 lições concluídas, mas com a lição 1 aberta e parada no passo 2, então o card aparece e aponta para a lição 1, passo 2.
- Dados os módulos A (aberto ontem) e B (aberto hoje), ambos em andamento, então o card aponta para B.
- Dado que todos os módulos iniciados estão concluídos, então o card não aparece.
- Dado que nenhum módulo foi iniciado, então o card não aparece.

### 4.5 O eixo que mudou

**HOME-R15 · Quando aparece.** Aparece a partir da primeira avaliação de um vinho no mapa atual (SHARED-R08) e mostra a avaliação mais recente desse mapa. Ao guardar um novo mapa em “Redo My Map”, o card desaparece até à primeira avaliação do novo mapa.

**HOME-R16 · Conteúdo.** Mostra o mini mapa e o eixo que mais mudou na última avaliação (SHARED-R10), por exemplo "Your last wine raised your tannin". Se for empate, mostra o primeiro eixo na ordem definida em `QUIZZ.md` (QUIZ-R02).

**HOME-R17 · Ação.** Tocar abre You › Map › Over time (YOU-R03).

**Critérios**
- Dadas 0 avaliações, então o card não aparece.
- Dada uma avaliação ontem que subiu o tanino em +0.3 e a acidez em +0.1, então o card diz que o tanino subiu.
- Dada uma nova avaliação hoje que desceu a fruta, então o card passa a falar da fruta.
- Dada uma avaliação há 30 dias e nenhuma depois, então o card continua aparecendo.

### 4.6 Learn

**HOME-R18 · Sempre visível.** Três atalhos:
- "A region" abre Learn › By region.
- "A grape" abre Learn › By grape.
- "A lesson" abre Learn › The path, no módulo em andamento; sem módulo em andamento, abre no primeiro módulo não concluído.

**HOME-R18a · De onde vem a casta (2026-11-29).** No atalho "Learn a grape" (pt-BR "Conheça uma casta"), o subtítulo diz de onde a uva vem: "A grape from Rioja, in Spain" (pt-BR "Uma uva de Rioja, na Espanha").
- **A região:** o curso de região do Learn que lista a casta (pelo nome ou por um dos outros nomes dela) mais acima entre as suas uvas, no primeiro país da casta que tenha um; entre regiões empatadas, a que vem primeiro no catálogo. Por exemplo: Touriga Nacional, do Douro, em Portugal; Malbec, de Mendoza, na Argentina; Pinot Noir, da Borgonha, na França.
- **Sem região:** quando nenhum curso de região lista a casta, só o país: "A grape from Italy" (pt-BR "Uma uva da Itália").
- **As preposições:** em pt-BR cada região e cada país tem a sua frase no catálogo de textos, para contrair certo: "do Douro", "da Toscana", "de Rioja"; "em Portugal", "na França", "no Chile", "nos Estados Unidos". Um lugar sem frase usa "de" e "em".
- Substitui o subtítulo antigo, que era o nome da lição.

**Critérios**
- Dada a casta Tempranillo (Espanha, Portugal) e os cursos Rioja e Ribera del Duero, que a listam em primeiro, então o subtítulo é "A grape from Rioja, in Spain".
- Dada uma casta que nenhum curso de região lista, só de Itália, então o subtítulo é "A grape from Italy".

**HOME-R18b · Um módulo da trilha (2026-11-29).** O atalho "Learn a lesson" (pt-BR "Faça uma lição") sugere um módulo da trilha, não uma lição solta: o card mostra só o resumo do módulo, sem o nome dele, no formato "Aprenda x e y", com no máximo duas coisas que o módulo ensina, ditas de forma concreta ("Aprenda a reconhecer defeitos e a avaliar a qualidade", não "Defeitos e qualidade"). O resumo ocupa o lugar e o tamanho do título (2026-11-30). O resumo é o campo `summary` de cada módulo da trilha (`Data/Learn/Path/*/module.json`, e `Data/Localizations/pt-BR/learn.json` em pt-BR); a descrição longa continua só no Learn, porque no card ela ocupava linhas demais (2026-11-30). Tocar continua abrindo o módulo na lição onde o usuário está. Sem resumo, o subtítulo é a descrição do módulo; sem descrição, o da lição. Substitui o título e o subtítulo da lição ("Gosto de rolha / A falha do musty"), que sozinhos não diziam do que a lição tratava.

**Critérios**
- Dado o módulo "Defeitos e qualidade" sugerido, então o card mostra só "Aprenda a reconhecer defeitos e a avaliar a qualidade", sem o nome do módulo nem o da lição.

### 4.7 Vinhos para o seu paladar

**HOME-R22 · Lista.** Mostra uma sugestão para cada eixo do mapa com valor alto (≥ 7) ou baixo (≤ 4) que tenha um vinho elegível no catálogo. O vinho precisa estar na mesma faixa naquele eixo. Quando o mapa está abaixo de 4, o vinho também precisa estar abaixo de 4. A menor distância no eixo tem prioridade, seguida pela similaridade geral (SHARED-R07). As linhas seguem a ordem canônica dos eixos e um vinho pode aparecer em mais de um eixo. Cada linha mostra nome e produtor e o ícone com o nível do eixo, sem safra nem frase sobre o encaixe (2026-11-10). À direita, antes da seta, cada linha mostra o match do vinho com o mapa do usuário ("82%"), o mesmo número da folha do vinho (SHARED-R07); o VoiceOver lê "82% match with your map" (pt-BR "82% de match com seu mapa") (2026-11-30). O card não tem título de seção: o título fica dentro do card, em Red Grapes, e diz o que a lista é: "A wine for each strong trait of your map" (2026-11-10).

**HOME-R23 · Exclusão (2026-11-10).** Vinhos que estão no Cellar, provados ou não, ficam fora da seleção (HOME-R08a, que vale para os três cards que sugerem vinhos). Quando um vinho vai para o Cellar, os eixos que ele representava passam a usar os próximos vinhos elegíveis, quando houver; a lista é refeita sem cortina (HOME-R10c), porque o mapa não mexeu. Um vinho avaliado que não foi para o Cellar continua na lista. Substitui a exclusão por avaliação.

**HOME-R24 · Detalhes (2026-11-12).** Tocar num vinho abre a folha do vinho (HOME-R28a). A folha não avalia: no rodapé, fixos, ficam "Find the wine" (HOME-R09a) e, logo abaixo, "Add to cellar".
- **Add to cellar** fecha a folha e abre a nota nova do Cellar já no vinho em papel, a mesma que aparece depois de ler um rótulo (CELLAR-R14a). É na nota que o usuário diz se já provou o vinho e o avalia; o vinho só entra no Cellar, e o mapa só muda, quando a nota é guardada. Fechar a nota sem guardar não guarda nada;
- um vinho avaliado antes leva o veredito que tem: a nota pergunta "Rate it again?" em vez de "Have you had this wine?" (CELLAR-R14a);
- um vinho que já está no Cellar mostra o botão como "In your cellar", inativo;
- não há aviso no topo da Home sobre o mapa: depois de guardar a nota, a Home é lida de novo sob a cortina (HOME-R10c).

Substitui a pergunta da folha ("Have you had this wine?" e "Would you drink it again?"), que avaliava o vinho e mexia o mapa na hora, e o aviso "Map updated · Acidity ↑ · Fruit ↑" que ela mostrava (2026-11-12). Avaliar passou a acontecer num lugar só, a nota do Cellar.

**HOME-R25 · Ausência.** O card aparece quando pelo menos um eixo encontra uma sugestão elegível.

**Critérios**
- Dado um mapa com floral 7 e tanino 4, então as sugestões de floral alto e tanino baixo têm, respectivamente, floral ≥ 7 e tanino ≤ 4.
- Dado um eixo alto sem vinhos elegíveis naquela faixa, então a lista omite esse eixo.
- Dado que o vinho #1 já tinha sido avaliado no Cellar, então ele não aparece na Home.
- Dada uma nota nova guardada com um veredito que muda o mapa, então a lista é recalculada com o mapa novo.
- Dada a folha de um vinho, então o rodapé mostra "Find the wine" e "Add to cellar", sem pergunta.

### 4.8 Escolha o seu vinho

**HOME-R26 · Sempre visível.** Um formulário no fim da Home com direção, tipo, região, harmonização opcional e até 3 notas. A harmonização usa as categorias de pratos registradas no catálogo. Tocar novamente no prato selecionado limpa esse filtro.

A direção é a primeira escolha do formulário. **Para o meu paladar** vem selecionada e prioriza os mapas mais parecidos. **Me surpreenda** prioriza perfis diferentes que ainda tenham pelo menos metade dos eixos próximos do mapa da pessoa. Ambas as direções respeitam os filtros do formulário.

**HOME-R27 · Limite de notas.** É possível escolher no máximo 3 notas; com 3 escolhidas, as outras ficam inativas até uma ser desmarcada.

**HOME-R28 · Resultado.** "Find my wine" abre a folha do vinho (HOME-R28a) com o vinho novo (HOME-R08a) que melhor corresponde aos filtros e ao paladar. A busca corre em segundo plano, e um segundo toque enquanto ela corre não começa outra. "Show another ›" mostra o seguinte do mesmo tipo. O vinho vai para o Cellar, e é avaliado, pela nota que "Add to cellar" abre (HOME-R24).

**HOME-R28a · Folha do vinho (2026-11-07).** A mesma folha serve a "Vinhos para o seu paladar" e a "Escolha o seu vinho" (tela "Beberia outra vez?" no design). Papel creme, tinta escura, cantos de 28. Abre quase até ao topo, com a Home escurecida atrás. Mostra, de cima para baixo:
- o nome do vinho em maiúsculas desenhadas, menor quanto mais longo;
- por baixo, o produtor; num resultado do formulário, "Your pick · [produtor]";
- num resultado, "2 of 5 red wines for your choices" e "Show another ›", que mostra o seguinte e volta ao primeiro no fim;
- o match (HOME-R10b), sem título, "match with your map"; em "Surprise me" também, o match real, mesmo baixo, nunca invertido (2026-11-16);
- os factos, sem título, em duas colunas onde há par: Origin | Vintage ("2023 · 3 years", ou "Non-vintage"); Style | Grape & notes; Pairings. Os que o vinho não tem ficam fora;
- How to serve: a temperatura de servir ("8–10 °C") e, por baixo, a frase sobre como servir; aparece com uma das duas. Não há campo "Serve at" (2026-11-11);
- a lista dos eixos do vinho em pontos (2026-11-11);
- os dois mapas, com a legenda This wine, Your map e In common;
- no rodapé, fixos, "Find the wine" (HOME-R09a) e "Add to cellar" (HOME-R24) (2026-11-12).

**Critérios**
- Dadas 3 notas escolhidas, quando o usuário tenta escolher a quarta, então ela não é selecionada.
- Dados filtros sem nenhum vinho correspondente, a folha informa que nenhum vinho combina e orienta a mudar um filtro.

---

## 5. Tour guiado

Uma camada escura por cima da Home, com um recorte de luz sobre a área de cada passo e um cartão com o texto. A Home por baixo é a Home real da conta naquele momento (normalmente sem amigos, sem lições e sem avaliações).

**Para TDD:** o tour é uma máquina de estados pura, sem UI:

```swift
struct GuidedTour {
    var step: Int            // 0 = intro, 1...6 = passos
    mutating func next()     // no passo 6, termina
    mutating func back()     // no passo 1, volta à intro
    mutating func pick(_ step: Int)
    var isFinished: Bool
}

func shouldShowTour(quizExit: QuizExit?, seenTours: Set<String>) -> Bool
```

**HOME-R29 · Quando aparece.** O tour abre por cima da Home quando o usuário chega a ela pela saída do Quiz na entrada "primeiro mapa" (QUIZ-R25) e a conta ainda não viu o tour. Ele é mostrado uma única vez por conta. Não aparece depois de refazer o Quiz (QUIZ-R18a), nem ao entrar numa conta que já o viu (ONB-R27).

**HOME-R30 · Intro.** "Your map is ready", "Welcome in, [primeiro nome]", "Where to find everything in UVVA.", "A quick look around" e o botão "Show me", que abre o passo 1.

**HOME-R31 · Passos.** São 4 passos, cada um destacando uma área da Home (2026-11-23: saiu o passo "Choose your wine", sobre o card "Choose yourself", e os textos foram reescritos; 2026-12-08: textos encurtados, o passo 1 não fala mais dos cursos, que não aparecem no mapa, o Scan cita o menu de vinhos e saiu o passo "Your cellar", que a aba já explica):

| # | Passo | Título | Texto | Área destacada |
| --- | --- | --- | --- | --- |
| 1 | Mapa | Where your glass has been | Every wine you rate shows up here, where it was made. | Por onde sua taça passou (4.2) |
| 2 | Scan | Scan a label or wine list | Tap Scan and photograph a label or a wine list. | Botão "Scan a label" no topo da lista (HOME-R03) |
| 3 | Learn | Learn about wine | Short lessons on regions, grapes and tasting. | Aba Learn |
| 4 | Friends | Set a table | Compare palates with friends. UVVA picks the wines for dinner. | Aba Friends |

O card do mapa aparece sempre (HOME-R06), então o passo 1 sempre tem o que destacar (2026-11-29).

**HOME-R32 · Navegação.** O contador mostra "N of 4" (na intro, "Tour"). "Next" avança; no passo 4, o botão diz "Start". `‹` volta um passo; no passo 1, volta à intro. Tocar num dos 4 pontos de progresso abre esse passo. Durante o tour, a Home por baixo não responde a toques.

**HOME-R33 · Fim.** "Start" fecha o tour, mostra a Home no topo e marca o tour como visto na conta (acrescenta `"home"` a `seenTours`).

**Critérios**
- Dada a saída do Quiz na entrada "primeiro mapa" e `seenTours` sem `"home"`, então a Home abre com a intro do tour.
- Dada a saída do Quiz na entrada "refazer", então o tour não aparece.
- Dado `seenTours` com `"home"`, quando a Home abre, então o tour não aparece.
- Dada a intro, quando o usuário toca em "Show me", então abre o passo 1 e o contador mostra "1 of 4".
- Dado o passo 1, então o botão diz "Next"; quando o usuário toca em `‹`, então volta à intro.
- Dado o passo 4, então o botão diz "Start".
- Dado o passo 4, quando o usuário toca no ponto 2, então abre o passo 2.
- Quando o usuário toca em "Start", então o tour fecha, abre a Home e `seenTours` passa a ter `"home"`.

---

## 6. Fora de escopo

- Planos, paywall e limites (SHARED-R01).
- O fluxo de câmera e de nota (ver `CELLAR.md`).
- O Quiz e a folha de partilha do mapa, que vêm antes do tour (ver `QUIZZ.md`).

## 7. Dúvidas em aberto

- [x] **Amigos pelos contatos.** Contam só os contatos adicionados como amigos pelo Quick add (FRI-R08).
- [x] **Sugestão do dia.** Saiu da Home em 2026-11-29: o topo passou a ser "Por onde sua taça passou" (HOME-R06).
- [ ] **Eixo que mudou.** Se uma avaliação não mudar nenhum eixo (por exemplo, Maybe num vinho já muito próximo do mapa), o card mostra o quê?
- [ ] **Escolha o seu vinho.** O que aparece quando nenhum vinho corresponde aos filtros? E "Another one" quando acabam os vinhos do tipo?
- [ ] **Saudação.** É sempre "Welcome back", ou "Welcome" na primeira abertura depois do Onboarding (logo depois do tour, que já diz "Welcome in")?
- [ ] **Pular o tour.** O tour pode ser pulado (por exemplo, um "Skip" na intro)? Pular conta como visto?
- [ ] **Rever o tour.** O tour pode ser visto de novo depois (por exemplo, em You › Settings)?
- [ ] **Tour interrompido.** Se a app fechar no meio do tour, ele aparece de novo na próxima abertura, ou só conta como visto ao tocar em "Start"?
- [x] **Passo 1 sem sugestão.** Não se aplica mais: o card do mapa aparece sempre (HOME-R06, 2026-11-29).
