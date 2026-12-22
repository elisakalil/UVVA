# UVVA · Friends

> Status: rascunho v0.3 · 2026-10-31 · amigos por pedido de amizade; Quick add pelos contatos sem SMS (ARCHITECTURE §4.4)
> Depende de: [`_shared.md`](_shared.md), [`quiz.md`](quiz.md), `match.md` (a escrever)
> Fonte: canvas UVVA App, artboard Friends (telas 01 a 12 e 11 fluxos).

## 1. Objetivo

A aba Friends junta o mapa do paladar do usuário com o dos amigos. Ela mostra a compatibilidade com cada amigo e monta mesas: uma **mesa para dois**, com um amigo, e uma **mesa de grupo**, com vários. Cada mesa traz três garrafas e um menu de jantar, que podem ser partilhados.

Pela SHARED-R01, não há limites de mesas nem desbloqueio pago. As telas "Table locked" (05 e 06), "Unlock this table · €1,99" e "Go Premium" estão fora de escopo.

## 2. Modelo

```swift
struct Friend { id; name; avatar; palateMap: PalateMap }    // sempre presente
struct ContactSuggestion { contactName; uvvaUserId }
struct Table { members: [Friend] /* + o usuário */; bottles: [TableBottle]; menu: [Course] }
```

**FRI-R01 · Todo amigo tem mapa.** Só se usa a UVVA depois de concluir o Quiz (ONB-R02). Um usuário que ainda não concluiu o Quiz não aparece no Quick add nem pode ser amigo. Portanto todo amigo tem mapa, compatibilidade e pode entrar numa mesa (SHARED-R13).

**Critérios**
- Dado um contato que criou conta mas ainda não concluiu o Quiz, então ele não aparece no Quick add.
- Quando esse contato conclui o Quiz, então ele passa a aparecer no Quick add.

**FRI-R01a · O mapa publicado acompanha o aparelho.** Cada celular lê a compatibilidade com o próprio mapa, lido no aparelho, e o do amigo como está publicado no perfil público. Para que os dois vejam a mesma %, o perfil público é publicado de novo a cada mudança do mapa: ao concluir o Quiz, ao salvar uma nota e ao avaliar, editar ou apagar uma nota na Adega (CELLAR-R29). Ao abrir o app, o perfil público é lido e, se for diferente do aparelho (uma publicação que falhou, sem rede ou sem iCloud), é publicado de novo. Com o mapa privado, publica-se só o nome. (2026-12-02: avaliar ou apagar pela Adega não publicava, e o mesmo par via 57 % num celular e 61 % no outro.)

**Critérios**
- Dado que o usuário avalia, edita ou apaga uma nota na Adega e o mapa muda, então o perfil público passa a ter o mapa novo.
- Dado um perfil público com um mapa diferente do aparelho, quando o app abre, então ele é publicado de novo; igual, nada é escrito.
- Dados dois amigos com os perfis públicos em dia, então os dois veem a mesma compatibilidade.

## 3. Compatibilidade e mesas: `match.md`

Os cálculos de compatibilidade e das mesas ficam num arquivo próprio, `match.md` (a escrever). O Friends só usa o que ele devolve:

| Função (em `match.md`) | Usada em |
| --- | --- |
| `compatibility(mapaA, mapaB) -> Int` (0 a 100 %) | Lista (FRI-R04), Compatibility (FRI-R12), card da Home (HOME-R11) |
| `tableCompatibility(mapas) -> Int` | Mesa de grupo (FRI-R19) |
| `sharedAxes(mapas) -> [Axis]` (até 3) | O eixo de cada garrafa de Open this together (FRI-R14) |
| `agreements(mapas) -> [AxisAgreement]` e `widestAxis(mapas) -> Axis?` | Frases de Compatibility (FRI-R12) e da mesa de grupo (FRI-R19) |
| `axisSpread(mapas, eixo) -> Etiqueta` (Same, Closest, Some give, Widest) | Reading by reading (FRI-R19) |
| `tableBottles(mapas) -> [TableBottle]` e o menu | Open this together, The perfect table (FRI-R14, R15) |

Os testes do Friends usam versões falsas destas funções, com valores fixos. Os testes dos cálculos ficam em `match.md`.

## 4. Lista de amigos

**FRI-R04 · Lista.** O topo mostra "Your Friends" e o botão da mesa (FRI-R18), sem subtítulo. Por baixo vêm o Quick add (uma faixa horizontal), os pedidos recebidos e os amigos. Os amigos aparecem por ordem alfabética. Cada um mostra o nome, o avatar, a assinatura do paladar (a frase dominante da QUIZ-R15 em caixa alta, por exemplo "ACIDITY · FRUIT · BODY"), a compatibilidade em % e `›`. "[n] friends" fica só para o VoiceOver.

**FRI-R04a · Search by name.** Ao rolar a lista aparece "Search by name or @handle" (o handle: FRI-R07c), como no Cellar; a lupa à esquerda do botão da mesa abre a busca já com o teclado (2026-11-25). Com a busca aberta (o teclado aberto ou algo digitado), ela toma o lugar da lista: a primeira linha é "Add from contacts", com o ícone de um contato no lugar do avatar, e abre a lista de contatos do Onboarding, como o "Invite friends" da FRI-R06 (com o acesso aos contatos recusado, abre os Ajustes). Por baixo vêm os amigos: todos, até algo ser digitado; depois, só os amigos cujo nome contém o texto, sem diferença de maiúsculas nem acentos; sem nenhum, "No friend by that name." Entrar no modo de escolha (FRI-R18) limpa a busca.

**FRI-R04b · Adicionados e convidados.** No fim da lista, por baixo dos amigos, aparecem esbatidos quem o usuário adicionou e quem convidou, ainda sem amizade. Cada linha mostra o avatar, o nome e, no lugar da assinatura, "ADDED" (pedido enviado, ainda sem resposta, FRI-R08) ou "INVITED" (contato convidado pela lista de contatos, ONB-R37a, que ainda não está na UVVA). Primeiro os adicionados, depois os convidados, cada grupo por ordem alfabética. Um adicionado usa o nome da agenda quando o Quick add o conhece; senão, o primeiro nome da conta. As linhas não abrem nada (ainda não há paladar para ver), não entram na busca nem na escolha de quem vem (FRI-R18). Um adicionado sai quando o pedido é aceite ou retirado; um convidado sai quando entra na UVVA (reconhecido pela chave de contato, como no Quick add) e passa a ser sugestão, pedido ou amigo. Os convites ficam guardados no aparelho. Sem amigos, as linhas aparecem sozinhas na lista: com alguém adicionado ou convidado, a aba já não está vazia (FRI-R06).

**Critérios**
- Dado que o usuário tocou em Sofia no Quick add, então "Sofia Reis · ADDED" aparece esbatida no fim da lista e Sofia não está entre os amigos.
- Dado que o usuário convidou Carla pela lista de contatos, então "Carla Souza · INVITED" aparece depois dos adicionados; quando Carla cria conta, a linha some.

**FRI-R06 · Vazio.** A lista está vazia quando não há ninguém nela: nenhum amigo, nenhum pedido recebido e ninguém adicionado ou convidado (FRI-R04b). Com pelo menos uma dessas pessoas, a aba mostra a lista, sem o convite abaixo (2026-12-05: antes, alguém adicionado ainda mostrava o convite). Sugestões no Quick add não enchem a lista: com elas e a lista vazia, o Quick add aparece em cima e o convite no meio do espaço que sobra por baixo (2026-12-08: antes, uma sugestão escondia o convite e deixava a lista em branco). Vazia:
- O topo é o mesmo ("Your Friends" e o botão da mesa, esbatido e inativo, FRI-R06a), sem subtítulo, como com amigos.
- Sem acesso aos contatos, o Quick add não aparece.
- Por baixo, as uvas gravadas, "Find out what your friends like to drink" em RedGrapes e o botão "Invite friends", pequeno e só com contorno, como o "Allow contacts" do Quick add (2026-12-08: antes era o botão principal, cheio e da largura da tela). Ele abre a lista de contatos do Onboarding (ONB-R37: quem está na UVVA, com Add, e quem convidar, com Invite), que fecha com `‹` ou "Done"; ao fechar, a aba lê os amigos de novo.
- Se o iOS ainda não perguntou pelos contatos, o botão pergunta primeiro e só abre a lista com o acesso dado. Recusado, o botão passa a "Open Settings", com a frase de acesso recusado por baixo.

**FRI-R06a · Mesa inativa.** Com menos de 2 amigos, o botão da mesa está esbatido e não responde; o VoiceOver diz "Add at least two friends to set a table."

**Critérios**
- Dados Marina, Bia e Rui, então a ordem é Bia, Marina, Rui.
- Dado um amigo com Acidity, Fruit e Body como líderes (QUIZ-R14a) e `compatibility` = 82, então a linha mostra "ACIDITY · FRUIT · BODY" e "82%".

### 4.1 Quick add

**FRI-R07 · Sugestões.** Cada sugestão é um cartão com o avatar, um `+` e o nome. Quick add sugere contatos da agenda do aparelho que já usam a UVVA (com o Quiz concluído, FRI-R01) e ainda não são amigos. Um contato é reconhecido pelo telefone que a pessoa digitou no cadastro (ONB-R07), comparado por uma chave de contato sem que os números da agenda saiam do aparelho (ARCHITECTURE §4.4). Quem pulou o Telefone no cadastro não aparece no Quick add, mas pode ser adicionado pelo link ou pelo QR de convite.

**FRI-R07a · Acesso aos contatos.** O acesso é pedido em Find friends, no Onboarding (ONB-R36a). Se foi recusado, o Quick add mostra o pedido de novo; se o iOS já não deixa pedir, mostra um botão para os Ajustes. O link e o QR de convite funcionam sem acesso.

**FRI-R07b · Ninguém para adicionar.** Com acesso aos contatos, mas sem nenhum contato para sugerir (inclusive depois de adicionar o último), o Quick add some, e a lista de amigos sobe para o lugar dele. Para adicionar contatos fica o "Add from contacts" da busca (FRI-R04a). (2026-11-30: o card bege de convite que ocupava esse lugar saiu.)

**FRI-R07c · Achar pelo handle.** A busca (FRI-R04a) também acha pessoas pelo handle (YOU-R14b), escrito com o `@`: "Search by name or @handle". Entre os amigos, o handle conta como o nome, com ou sem `@`. Com um handle válido escrito por inteiro e o `@` à frente, a busca espera a digitação parar e pergunta à base pública. Enquanto isso: "Looking for @marina…". Achou alguém com mapa (FRI-R01) que ainda não é amigo: uma linha com o avatar, o nome, o handle mais claro ao lado e a assinatura, e "Add" (FRI-R08), que passa a "Added" e, tocado de novo, retira o pedido (D11); se a pessoa já pediu, "Accept". Quem foi adicionado assim espera no fim da lista, como "ADDED" (FRI-R04b), com o nome da conta. Não achou: "No one goes by @marina on UVVA." Um amigo achado pelo handle aparece entre os amigos, sem a linha. Só o handle exato é procurado, nunca um pedaço, para ninguém conseguir listar quem está na UVVA. Sem `@`, a busca só olha para os nomes. O handle aparece também nos pedidos recebidos, ao lado do nome (FRI-R08a), e no perfil do amigo, por baixo do nome (FRI-R10).

**FRI-R08 · Add envia um pedido.** Tocar no cartão envia um pedido de amizade ao contato. O cartão sai do Quick add (com um fade) e o contato passa a aparecer só no fim da lista, esmaecido, como "ADDED" (FRI-R04b), até o pedido ser respondido. Se o pedido não for enviado, o cartão volta. Enquanto o pedido não for aceito, o contato não aparece entre os amigos, e nenhum dos dois vê o paladar do outro.

**FRI-R08a · Receber um pedido.** Quem recebe um pedido vê-o na aba Friends (e numa notificação, ver D10), com o nome, a foto e a assinatura do paladar de quem o enviou, e dois botões:
- **Accept:** os dois passam a ser amigos, e aparece "[nome] is now your friend." Os dois veem o paladar um do outro e podem montar mesas (secção 6).
- **Decline:** o pedido some, sem aviso a quem o enviou.

**FRI-R08b · Os dois enviaram.** Se A envia um pedido a B e B envia um pedido a A, os dois passam a ser amigos sem precisar de aceitar.

**FRI-R09 · Not now.** "Not now", ao manter o cartão premido (ou nas ações do VoiceOver), tira a sugestão da lista sem enviar pedido. Ela não volta a ser sugerida (ver D4).

**Critérios**
- Dado o contato Sofia, que usa a UVVA, quando o usuário toca no cartão dela, então Sofia sai do Quick add, aparece como "Sofia Reis · ADDED" no fim da lista e ainda não está entre os amigos.
- Dado um pedido de Marina, quando o usuário toca em Accept, então Marina passa a estar na lista de amigos dos dois e aparece "Marina Alves is now your friend."
- Dado um pedido de Marina, quando o usuário toca em Decline, então o pedido some e Marina não é avisada.
- Dado um pedido de A para B e outro de B para A, então A e B passam a ser amigos.
- Dado um contato que não usa a UVVA, então ele não aparece no Quick add.
- Dado um contato que usa a UVVA mas pulou o Telefone, então ele não aparece no Quick add.
- Dado um contato já amigo, então ele não aparece no Quick add.

## 5. Um amigo

**FRI-R10 · Duas tabs.** Tocar num amigo abre o perfil, na tab Compatibility. No topo, "Back" numa cápsula com contorno fino (o mesmo desenho do "Expand" da mesa de grupo) e, à direita, o pin para fixar o amigo no Início (FRI-R10a); por baixo, ao centro, o avatar, o nome e a assinatura, o botão "Scan a wine for you two" (FRI-R12a) e as tabs Compatibility e Map, nessa ordem. Tudo isso fica fixo, como no You: só a página da tab rola, e cada tab abre no seu topo. "Remove friend" fica no fim da tab Map (D4), a meio entre o último cartão e o fundo do ecrã.

**FRI-R10a · Fixar no Início.** O pin, à esquerda do `+`, fixa o amigo no card de match do Início (HOME-R11), no lugar do amigo de maior compatibilidade. Só um amigo fica fixado por vez: fixar outro desafixa o anterior. Um toast no topo diz o que aconteceu: "[nome] now stays pinned to the Home" (pt-BR "[nome] agora fica fixo na home") ou, quando havia outro fixado, "[nome] now stays pinned to the Home, in place of [anterior]" (pt-BR "[nome] agora fica fixo na home, no lugar de [anterior]"). Tocar de novo desafixa: "Unpinned. Your Home shows your best match again." O pin fica cheio no amigo fixado. O amigo fixado fica guardado no Personal store; remover esse amigo (D4) desafixa (2026-12-04).

**FRI-R11 · Map.** Três cartões de vidro fosco, os mesmos da Home, com o título em RedGrapes:
- **O mapa**, sem título: o mapa do paladar do amigo ocupando toda a largura do cartão; por baixo, a frase curta. Depois, "Each axis" (pt-BR "Cada eixo") com o botão "Expand" em cápsula à direita, como em "Reading by reading" (FRI-R12): a tela abre com os eixos escondidos, e o botão mostra e esconde as leituras de cada eixo (como na QUIZ-R16) (2026-12-04: o título "[Nome] Map" saiu e o mapa cresceu).
- **Uvas e regiões de que gosta** (FRI-R11d).
- **"Picks for [nome]":** um cartão de vinhos. As 3 garrafas do catálogo mais próximas do mapa do amigo, cada uma com o nome e o produtor e, por baixo, só a leitura forte do mapa dele em que mais se destaca e a intensidade do vinho nela ("High acidity", "Full body", "Medium fruit"), num texto leve, e `›`. Tocar numa garrafa abre o **Friend Wine** (FRI-R11a). Sem garrafas, o cartão não aparece.

**FRI-R11d · Uvas e regiões de que gosta.** Logo abaixo do cartão do mapa, um cartão com duas partes, cada uma com o título em RedGrapes e os nomes em chips:
- **"Grapes [nome] likes"** (pt-BR "Uvas que [nome] gosta"): as uvas dos vinhos que o amigo provou e avaliou com Sim ou Talvez.
- **"[nome] likes wines from this region"** (pt-BR "[nome] gosta de vinhos desta região"): as regiões desses mesmos vinhos.

Em cada parte, primeiro os nomes que aparecem em mais vinhos, depois os mais recentes, até 6. Uma parte sem nomes não aparece; sem nenhuma das duas, o cartão não aparece. As uvas e regiões vêm do perfil público, publicadas com o mapa e só quando o mapa é público (2026-12-05: Talvez passou a contar, e as regiões saíram do cartão do mapa para este).

**FRI-R11a · Friend Wine.** A ficha de um vinho visto pelo mapa do amigo. É uma tela do Friends, diferente do Wine Detail da Home (HOME-R28a), montada com os mesmos componentes do app (o corpo da ficha do CoreUI e os botões do DesignSystem). Tudo o que compara é lido no mapa do amigo, não no do usuário: "[X]% match with [nome]'s map", "High in [a] and [b], like [nome]'s map." (e as outras frases da HOME-R10b, com o nome dele), "More [eixo] than [nome] usually drinks." e os dois mapas, "This wine and [nome]", com a legenda "[nome]'s map". Ao pé, "Find the wine" e "Send to [nome]" (FRI-R11b).

**FRI-R11b · Send to [nome].** O botão do pé da Friend Wine (um vinho do Map do amigo ou um escaneado, FRI-R12a) envia o vinho ao amigo pela base pública (um registo `SharedWine` por quem envia, amigo e vinho). A ficha verifica o registo antes de mostrar o botão. O botão some assim que o envio começa e permanece oculto após o sucesso, inclusive ao reabrir a app. Uma tentativa repetida conserva o registo original. Se falhar, "It did not send. Try again." por cima, e o botão volta a "Send to [nome]". O registo leva o vinho como quem enviou o viu, para o amigo cujo catálogo não o tem (um rótulo acabado de ler). Apagar a conta (YOU-R27) apaga os vinhos que ela enviou.

**FRI-R11c · Vinhos recebidos.** O amigo é avisado por uma notificação push: "[nome] sent you a wine: [vinho]". Ela vem de uma subscrição da base pública aos vinhos enviados ao usuário, criada quando ele passa a ter um amigo, que é também quando a app pede para mandar notificações. Tocar nela abre a aba Friends e o vinho na mesma folha grande, por cima do que estava aberto. Na aba, "Sent to you" fica entre os pedidos e os amigos. O título vem no pincel dos cards, sem o número de vinhos. Os vinhos aparecem numa faixa horizontal de bilhetes de vidro, do mais recente ao mais antigo. O vidro os separa das linhas dos amigos (2026-12-05). Cada bilhete começa pelo match do vinho com o mapa do usuário, em grande à esquerda ("87%" sobre "MATCH"), o mesmo percentual que a folha mostra ao abrir. Ao lado vêm o nome do vinho, na fonte comum da app, e "from [nome]" por baixo. O nome aparece inteiro: passada uma largura, quebra a linha em vez de ser cortado. Todos os bilhetes têm a altura do mais alto. Tocar num bilhete abre uma folha grande, que se fecha puxando para baixo (2026-12-05: antes abria em ecrã inteiro). A folha é a Friend Wine lida no mapa do próprio usuário, como na Home ("match with your map", "This wine and you"), com "[NOME] SENT YOU THIS WINE" no topo e, ao pé, "Find the wine" e "Add to cellar" ("In your cellar" se já está na adega); "Add to cellar" fecha a folha e abre a nota nova da adega (CELLAR-R14a). O vinho vem do catálogo do telemóvel e, se ele não o tem, de como quem enviou o viu.

> **Falta no CloudKit (2026-11-20).** Enviar um vinho a um amigo (FRI-R11b, R11c) e o aviso "[nome] sent you a wine" no sino da Home (HOME-R04a) só funcionam depois de configurar a tabela `SharedWine` no CloudKit Console (`iCloud.app.uvva`, base pública). Sem isso, o envio falha e nem a lista "Sent to you" nem a push aparecem. Passos, também em ARCHITECTURE §4, "Configurar uma vez":
> - [ ] **Tabela** `SharedWine` em Development, com `from`, `fromName`, `to`, `wineID`, `wineName`, `snapshot` (String) e `sentAt` (Date/Time). Ou nasce sozinha com o primeiro vinho enviado num build de Debug com iCloud.
> - [ ] **Índices:** `recordName`, `to` e `from` *queryable*; `sentAt` *sortable*.
> - [ ] **Permissões:** `_icloud` *create* e *read*; `_creator` *write*.
> - [ ] **Deploy Schema Changes** para Production, antes do TestFlight.

**FRI-R12 · Compatibility.**
Por esta ordem, com bastante espaço entre as partes e o título de cada uma em RedGrapes:
- "[X]%" em grande e fino e, alinhados à direita dele, "of your palate map matches [nome]" e a frase:
- **Frase**, a partir de `agreements` e `widestAxis` (`match.md`). Cada eixo de cada mapa cai numa faixa pelo nível mostrado (0 a 9): pouco (0–3), na medida (4–6) ou bem marcado (7–9). Um eixo é **em comum** quando os dois mapas estão a no máximo 1,5 na régua (o "Same"/"Close" de "Reading by reading"); a faixa é a da média dos dois. Entram no máximo 2: primeiro os bem marcados, depois os mais próximos, empates na ordem canônica dos eixos. Cada eixo e faixa tem um trecho para leigos (`AxisLikes`: "tanino na medida", "fruta bem marcada no copo", "vinhos secos"…).
  - Com eixos em comum: "You both like [a] and [b]." (ou só "[a]"), seguido, quando algum eixo está a mais de 1,5, de "The biggest difference is in [eixo]." (o eixo mais distante).
  - Sem eixos em comum: "You split on [eixo]: [nome] likes [trecho dele], and you like [trecho seu]." no eixo mais distante; se os dois caírem na mesma faixa nesse eixo, "No axis lines up between you. The biggest difference is in [eixo]."
  - Em pt-BR, "Vocês gostam de…", sem "Vocês dois", neutro para qualquer par. (2026-12-02: a frase antiga só via eixos altos e dizia "pouco em comum" com 85 % de match.)
- **Reading by reading**, num cartão de vidro com o título em RedGrapes: primeiro os dois mapas sobrepostos (o do usuário a cheio, o do amigo tracejado, e o que os dois têm em comum preenchido); depois, para cada eixo, o nome e a distância entre os dois (Same, Close, Apart ou Opposed, `axisSpread` dos dois mapas), e por baixo as duas leituras em dez pontos, como no Map: "YOU" e o primeiro nome do amigo, o dele um pouco mais esbatido.
- **Open this together:** o mesmo cartão de "Picks for [nome]" (FRI-R11): 3 garrafas, cada uma com o nome e o produtor e, por baixo, só o eixo (FRI-R14) e a intensidade do vinho nele, e `›`. Tocar numa garrafa abre o Friend Wine lido nos dois mapas, como um vinho escaneado (FRI-R12a), com "Send to [nome]" ao pé.
- **Set the perfect dinner** (FRI-R13a), cujo botão abre a mesa numa sheet (FRI-R13, R15a).

**FRI-R12a · Scan a wine (2026-12-19).** O botão "Scan a wine for you two" (pt-BR "Escanear um vinho para vocês"), por baixo da assinatura do amigo, com o mesmo desenho do scan da Home (HOME-R03: cápsula branca com o ícone de scan), abre a câmara e a leitura do rótulo da nota nova da adega (CELLAR-R16, R17, R21, R23), só para identificar o vinho: nada é guardado na adega. Lido o vinho, a câmara fecha e o vinho abre no Friend Wine, lido nos dois mapas: o match com o meio dos dois mapas (`crossed`), "match with your two maps", as frases da HOME-R10b com "your two maps" e "than you two usually drink", "This wine and you two" e, por baixo do produtor, o match de cada um ("YOU 68%", "MARINA 81%").

**FRI-R13 · Set a table.** "Set the perfect dinner" (FRI-R13a) abre a mesa para dois com esse amigo (secção 6) numa sheet: o menu, como fazer cada prato e os botões de partilha (FRI-R15a). Pôr a mesa guarda-a como a última mesa (FRI-R17). O cartão de match da Home (HOME-R11) abre o amigo na Compatibility, com a sheet da mesa já aberta.

**FRI-R13a · Set the perfect dinner.** Uma secção da Compatibility, "Set the perfect dinner", com "Choose how the evening goes. The dishes follow your choices; the bottles, both your maps." e escolhas em chips:
- **Courses:** Starter, Main, Cheese, Dessert, em ordem de serviço. Por omissão Starter, Main e Dessert; pelo menos um fica sempre escolhido.
- **On the table:** Anything, Vegetarian, Vegan, Pasta, Risotto, Fish, Seafood, Poultry, Meat ou Pork.
  - Vegetarian (receitas `vegetarian` ou `vegan`) e Vegan (receitas `vegan`) valem para todos os pratos. Um prato sem receita que caiba fica fora da mesa (Vegan não tem queijo).
  - As outras escolhas dizem de que é feito o prato principal; sem Main, o Starter. Os outros pratos ficam com as suas receitas, para um jantar de massa não ser massa três vezes. Se nenhuma receita desse prato couber, ele fica com as outras.
  - Fish é o ingrediente principal `fish`; Seafood, `shellfish`; Poultry, `poultry`; Meat, `red meat` ou `game`; Pork, `pork`.
  - As receitas não têm um campo de massa nem de arroz: Pasta é uma receita cuja base (ingrediente `base`) é uma massa (pasta, linguine, pappardelle, lasagne, gnocchi, noodles…); Risotto, uma cuja base é arroz de risoto ou de paella (arborio, carnaroli, bomba…).
- **When:** "In season · [estação]" (as receitas da estação de hoje, no hemisfério norte) e "No rush" ou "Under 45 min" (pratos de até 45 minutos).
- O botão "Set the perfect dinner" monta a mesa com essas escolhas: os pratos vêm só das receitas que cabem, e as garrafas continuam a vir dos dois mapas (FRI-R14). Se a estação ou o tempo deixarem um prato sem receita, esse prato esquece primeiro a estação, depois o tempo; o que vai à mesa nunca se perde. Mudar as escolhas depois de posta a mesa troca o botão para "Set it again". "Open this together" mostra as garrafas da última mesa montada.

**Critérios**
- Dados fruta em 8 e 7,5, tanino em 5 e 5 e o resto a mais de 1,5, com carvalho o mais distante, então a frase é "You both like fruit that stands out in the glass and tannin in measure. The biggest difference is in oak."
- Dados mapas sem nenhum eixo a menos de 1,5, com Marina em carvalho 8 e o usuário em 0, então a frase é "You split on oak: Marina likes pronounced oak, with vanilla and toast, and you like little oak."
- Dados três ou mais eixos em comum, então só os dois primeiros entram na frase.
- Dados todos os eixos a no máximo 1,5, então não há frase de diferença.

## 6. Mesas

### 6.1 Garrafas

**FRI-R14 · Escolha das garrafas.** As garrafas e o menu de uma mesa vêm de `tableBottles` (`match.md`), a partir de todos os mapas à mesa.

### 6.2 Mesa para dois

**FRI-R15 · Menu.** "The perfect dinner for You & [nome]": uma linha por prato escolhido (FRI-R13a), por ordem de serviço: o curso à esquerda, numa coluna da largura do nome mais longo, sem quebrar linha ("PRATO PRINCIPAL"); à direita, o prato em destaque e, por baixo, menor, o vinho que o acompanha (2026-12-02). Rodapé: "Read from both palate maps · UVVA".

**FRI-R15a · Sheet da mesa.** A mesa para dois abre numa sheet a 82% do ecrã (puxada, vai até cima), com o fundo das colinas do amigo. Por ordem:
- **The perfect table:** o título, sem subtítulo, e o cartão do menu (FRI-R15).
- **Share** e, abaixo, **Save for later** (FRI-R15b): fixos no pé da sheet, sobre um fundo esmaecido do tom da sheet, com o conteúdo rolando por baixo. Share abre o ecrã de partilha por cima da sheet, no convite de WhatsApp, com a Story e Save image (FRI-R21) (2026-12-03).
- **How to make it:** o título com a cápsula "Expand" ao lado, como em "Reading by reading" da mesa de grupo. Os pratos ficam escondidos até tocar em "Expand" (que vira "Collapse"); a sheet abre sempre com eles escondidos (2026-12-02). Abertos, sem cartão, os pratos separados por uma linha fina. Cada um com o prato e a garrafa ("MAIN · CHIANTI CLASSICO, ISOLE E OLENA"), o nome da receita, porque funciona, "Serves 4 · 40 min", "You'll need" (os ingredientes com quantidade) e "Method" (os passos numerados). É a receita como a Home a escreve (HOME-R09, `Pairing.dish`).
- **Selected wines:** logo abaixo, igual a "How to make it": o título com a cápsula "Expand", fechado ao abrir a sheet. Aberto, sem cartão, as garrafas separadas por uma linha fina. Cada uma com o prato e o curso ("MAIN · RISOTTO…"), o vinho e o produtor, o eixo que a garrafa representa e a intensidade do vinho nele ("TANNIN · MEDIUM GRIP", QUIZ-R05) e o porquê, nas palavras de `AxisLikes` (FRI-R12): se a mesa tem o eixo em comum e o vinho está na mesma faixa, "You both like tannin in measure, and this wine brings it." (na mesa de grupo, "Everyone at the table likes…"); senão, "This wine leans toward firm tannin that dries the mouth, one of the table's strongest pulls." (2026-12-02)
Fechar a sheet volta à Compatibility com as escolhas como estavam; tocar outra vez no botão reabre a mesma mesa, ou monta outra se as escolhas mudaram.

**Ordem da sheet (2026-12-03).** Depois do cartão do menu vem primeiro **Selected wines**, fechado ao abrir a sheet e sem linhas entre os vinhos (só espaço). Em seguida vem **How to make it**, já aberto. Atrás dos botões do pé há um fundo bem esmaecido, do mesmo tom da sheet, para o conteúdo que rola por baixo sumir aos poucos (2026-12-03). Cada receita segue o estilo dos vinhos, sem linhas entre elas: a etapa ("ENTRADA") acima do nome da receita, depois "You'll need", com os ingredientes em chips (quantidade e ingrediente, sem o modo de cortar, que já está nos passos), e "Method".

**Carregando o cartão do menu (2026-12-03).** Enquanto a mesa é lida, o cartão do menu fica vazio, com o espaço de uns três pratos, e a cortina de uvas da Home (HOME-R10c, `GrapeCurtain`) desce por ele. Quando a mesa chega, a cortina some devagar e o menu aparece. Até lá, Share e Save for later ficam apagados; eles acendem no mesmo ritmo em que a cortina sai. O VoiceOver lê "Reading the maps at the table…".

**Selected wines, o porquê (2026-12-03).** Uma frase única por vinho, para quem está começando no vinho, a partir dos mesmos critérios que escolheram a mesa (`TableMatch.tableBottles`: a receita mais próxima do paladar da mesa, e o vinho mais próximo dos dois). A frase diz três coisas:
- **O jeito do vinho que o paladar da mesa pede**, como "fresco", "encorpado" ou "macio": uma leitura em que a mesa concorda e o vinho está na mesma faixa (primeiro o que a mesa procura, depois o que ela só aceita). Cada leitura aparece uma vez por mesa.
- **O que no vinho conversa com o prato**: a leitura em que vinho e receita são mais fortes juntos, fora a já dita.
- **Dois ou três ingredientes do prato**: os principais, o de destaque e o que o tempera, sem o que toda cozinha tem (azeite, manteiga, farinha, sal, ovos, arroz, batata).

O app escreve a frase num de três moldes, um por curso, para os cursos não começarem iguais. Onde há Apple Intelligence (iOS 26), o modelo do aparelho escreve a frase no idioma do aparelho, com esses mesmos dados e exemplos de tom (`PairingExplaining`). A frase do modelo só é usada se for uma frase única, citar o vinho e pelo menos dois dos ingredientes. Se não for, fica a do molde.

**FRI-R15b · Salvar para depois.** "Save for later" guarda a mesa como foi mostrada: o menu, por que cada vinho foi escolhido e as receitas, no idioma em que estava (`SavedTable`, no Personal store). Depois de salva, o botão some e "Saved" aparece do lado oposto do título "The perfect dinner", até a mesa ser montada de novo (2026-12-03). Se o modelo do aparelho terminar a frase depois de a mesa ter sido salva, a mesa salva é atualizada. As mesas salvas aparecem:
- na Compatibility do amigo, em "Saved dinners", como miniaturas (as mesas para dois com esse amigo), antes de "Set the perfect dinner";
- em You › Settings › Tables, que conta as mesas e abre a galeria em miniaturas, como os certificados (YOU-R23).
Tocar numa miniatura reabre a mesa na sheet, só para leitura, sem os botões do pé. Pela galeria de You, ela abre por cima da aba Friends.

**FRI-R16 · Sempre aberta.** A mesa para dois existe para qualquer amigo, sem limite.

**FRI-R17 · Última mesa.** A última mesa aberta fica guardada. É ela que o card de match da Home abre (HOME-R11).

### 6.3 Mesa de grupo

**FRI-R18 · Escolher quem vem.** O botão da mesa (as três figuras, ao lado de "Your Friends") entra em modo de escolha. Durante a escolha, as três figuras dão lugar a "Cancel", em azul e com o mesmo contorno azul, que sai da escolha (2026-11-30: o ícone azul sozinho não deixava claro como sair); e "Pick who’s coming. We’ll set the perfect table: the bottles and the dinner everyone will love." (em RedGrapes, no mesmo azul) aparece com um fade no lugar do Quick add, que some, com a mesma altura e centrado nela, para a lista por baixo não se mexer; sem Quick add, aparece por cima da lista. Os pedidos somem; a barra de abas dá lugar ao botão da mesa, e cada amigo mostra um círculo à esquerda em vez da compatibilidade:
- Tocar num amigo escolhe-o ou desfaz a escolha.
- Com menos de 2 escolhidos, o botão diz "Pick at least two friends" e está inativo.
- Com 2 ou mais, diz "Find a bottle for these [n]" e abre a mesa.
- Há um máximo de pessoas por mesa [ver D6].

**FRI-R19 · Resultado.** A mesa de grupo mostra:
- **Cabeçalho** (2026-12-19): os rostos de quem está à mesa, "[n] maps · one bottle" e o scan (FRI-R12b), sem título: "The table" saiu, porque a feature agora é achar o vinho para todos (FRI-R18a).
- **Compatibilidade da mesa** (`tableCompatibility`): "[X]% match across all [n] palate maps at the table".
- **Frase**, como na FRI-R12, a partir de `agreements` e `widestAxis` de todos os mapas da mesa: "Everyone at the table likes [a] and [b]." (pt-BR: "Todos à mesa gostam de…"), seguido de "The biggest difference is in [eixo]." quando houver; sem eixos em comum, "Nothing lines up across all [n] — the menu is built on compromise."
- **"Where the table lands":** o radar com a média de cada eixo, preenchido e em linha cheia, e "The boldest reading" (o valor mais alto de cada eixo) a tracejado.
- **"Reading by reading":** começa recolhida e "Expand"/"Collapse" abre e fecha. Cada eixo tem a etiqueta de `axisSpread` (Same, Closest, Some give ou Widest), uma frase e o intervalo à mesa (do menor ao maior valor).
- "Open this together" (FRI-R14) e "The perfect table" (o menu, como na FRI-R15), com o título "The perfect dinner for The [n] of you".

**FRI-R20 · Entrada pela Home.** "Find the perfect wine for everyone", na Home, abre esta escolha (HOME-R11). Aberta assim, "Cancel" sai da escolha e volta para a Home; aberta pelo botão da mesa na própria Friends, "Cancel" só sai da escolha. Montar a mesa ("Find the wine for these [n]") fica na Friends: fechar a mesa volta para a lista.

**Critérios**
- Dado o modo de escolha com 1 amigo escolhido, então o botão diz "Pick at least two friends" e está inativo.
- Dados 3 amigos escolhidos, então o botão diz "Find a bottle for these 3".
- Dado um amigo escolhido, quando o usuário toca nele de novo, então ele deixa de estar escolhido.
- Dados 4 mapas com Acidity 6, 7, 7 e 8, então o intervalo de Acidity mostrado vai de 6 a 8.
- Dada uma mesa de 4 sem nenhum eixo em que todos estejam a no máximo 1,5, então a frase é "Nothing lines up across all 4 — the menu is built on compromise."

## 7. Partilhar uma mesa

**FRI-R21 · Três formatos.** Por baixo do menu ficam três botões, WhatsApp e Instagram em contorno e Save image cheio, tanto na mesa para dois como na de grupo. Cada um abre a partilha da app (SHARED-R20) já nesse formato (Instagram e Save image no Story, onde fica "Save image"):

| Formato | Conteúdo |
| --- | --- |
| WhatsApp | Convite "You're invited to dinner" com os nomes, o menu, a mensagem "Dinner at mine? I built the menu from both our palate maps. Three courses, three bottles." e o link da mesa `uvva.app/t/[mesa]` |
| Story | Imagem 9:16, "Tonight's table", com o menu. Quem tocar abre o menu completo na UVVA |
| Save image | Guia de compras: para cada garrafa, o curso, "Ask for: …" e o prato. Fica guardado nas fotos |

**FRI-R22 · Texto do grupo.** Na mesa de grupo, o convite usa os nomes de todos, e a mensagem fala em "all our palate maps" no lugar de "both".

**Critérios**
- Dada a mesa para dois com Marina, então o convite tem "Marina & Elisa" e o link `uvva.app/t/marina-elisa`.
- Quando o usuário toca em Save image, então a imagem do guia de compras é guardada nas fotos.

## 8. Fora de escopo

- Limites de mesas, desbloqueio por €1,99 e paywall (SHARED-R01).
- O convite para a UVVA de quem ainda não tem conta (está na Home, HOME-R11).
- Os cálculos de compatibilidade, eixos em comum, etiquetas e garrafas: `match.md`.
- Como o catálogo associa um prato a cada garrafa.

## 9. Dúvidas em aberto

- [x] **D2 · Lista vazia.** Sem amigos, a aba convida a adicionar amigos pela lista de contatos do Onboarding, que também convida quem não está na UVVA (FRI-R06).
- [x] **D3 · Acesso aos contatos.** Pedido em Find friends, no Onboarding; sem acesso, o Quick add volta a pedir (FRI-R07a).
- [ ] **D4 · Sugestão recusada.** Um contato tirado com × volta a ser sugerido algum dia? Dá para remover um amigo depois de adicionado? Remover avisa o outro?
- [ ] **D10 · Notificação do pedido.** Os vinhos enviados já chegam por push (FRI-R11c, subscrição CloudKit). Os pedidos de amizade aparecem também no sino da Home (HOME-R04a), sem push. Falta decidir se também devem chegar por push.
- [ ] **D11 · Pedido sem resposta.** Um pedido que ninguém responde expira? Quem enviou pode cancelá-lo?
- [ ] **D6 · Tamanho da mesa.** Qual é o máximo de pessoas numa mesa de grupo? O protótipo usa sempre quatro.
- [ ] **D9 · Link da mesa.** Quem recebe `uvva.app/t/[mesa]` sem ter a app vê o quê?

### Para o `match.md`

Estas dúvidas saíram daqui e ficam para quando o `match.md` for escrito:

- Fórmula da compatibilidade: a mesma distância do vinho (QUIZ-R21) ou a média das diferenças do protótipo?
- Como se escolhem as garrafas e o menu de uma mesa (mapa médio? regras por curso?).
- Limites de "perto", "alto" e das etiquetas Same, Closest, Some give e Widest, agora na escala 0–9.
- Quando um amigo refaz o Quiz, as mesas antigas com ele são recalculadas?

**FRI-R12c · Amigos no scanner (2026-12-19).** O scanner é o mesmo da Home (CELLAR-R16c): aberto num amigo ou numa mesa, eles já vêm escolhidos, e dá para juntar ou tirar amigos sem sair da câmara. O vinho é lido para quem foi escolhido e enviado a essas pessoas. Na Home ninguém vem escolhido.

**FRI-R12b · Um toque para escanear (2026-12-19).** O scan deixa de ser um `+` no topo, no amigo e na mesa de grupo: passa a ser o botão da HOME-R03, fixo por baixo de quem está à mesa, visível em qualquer tab, com um texto que diz para quem o vinho é lido. No amigo, "Scan a wine for you two" (pt-BR "Escanear um vinho para vocês"); na mesa de grupo, "Scan a wine for everyone" (pt-BR "Escanear um vinho para todos"), por baixo de "[n] maps · one bottle". O `+` sai do topo dos dois (no amigo fica só o pin).

**FRI-R18a · O vinho perfeito para todos (2026-12-19).** A escolha de quem vem serve para achar o vinho que agrada a todos; o jantar vem depois, na mesa. Os textos seguem essa ideia do card da Home até a mesa:
- Card da Home (HOME-R11): "Find the perfect wine for everyone" (pt-BR "Ache o vinho perfeito para todos").
- Escolha: "Who’s drinking? Pick your friends and we’ll find the wine everyone will love." (pt-BR "Quem vai beber? Escolha seus amigos e a UVVA acha o vinho que agrada a todos.").
- Botão: "Find the wine for these [n]" (pt-BR "Achar o vinho para essas [n] pessoas").
- VoiceOver do botão da mesa: "Find a wine for everyone"; abaixo de dois amigos, "Add at least two friends to find a wine for everyone."
