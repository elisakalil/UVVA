# UVVA · Cellar

> Status: rascunho v0.2 · 2026-10-27 · D1, D5, D9, D10 e D11 respondidas
> Depende de: [`_shared.md`](_shared.md), [`quiz.md`](quiz.md)
> Fonte: canvas UVVA App, artboard Cellar (telas 01 a 09 e 13 fluxos).

## 1. Objetivo

O Cellar é o caderno de provas do usuário. Ele guarda os vinhos que o usuário provou, com o veredito e a nota, e os vinhos que quer provar. Um vinho entra no Cellar fotografando o rótulo (a UVVA lê o rótulo) ou preenchendo à mão.

Cada vinho provado e avaliado move o mapa do paladar (SHARED-R09). Pela SHARED-R01, não há limite de notas; a tela "Notes limit" está fora de escopo.

## 2. Modelo

```swift
struct CellarEntry {
    id
    wine: WineFacts            // nome (obrigatório), produtor, região, país, casta, ano, tipo, álcool, denominação
    status: .tasted | .wantToTry
    verdict: Verdict?          // .yes | .maybe | .no — só quando status == .tasted
    noteText: String?          // "Your note"
    photos: (front, back)?     // ausentes quando preenchido à mão
    reading: UvvaReading?      // texto, estrutura (body, tannin, acidity, sweetness) e aromas
    createdAt, updatedAt
}
```

**CELLAR-R01 · Dois tipos de entrada.** "Tasted" é um vinho já provado: tem veredito e conta para o mapa. "Want to try" ainda não foi provado: não tem veredito e não conta para o mapa.

**CELLAR-R01a · Tag.** Toda entrada tem exatamente uma tag, derivada do estado e do veredito:

| Tag | Condição |
| --- | --- |
| Yes | Tasted, veredito Yes |
| Maybe | Tasted, veredito Maybe |
| No | Tasted, veredito No |
| Not yet | Want to try |

**CELLAR-R01b · De Not yet a provado.** Abrir uma entrada Not yet mostra o link "Rate this wine" (CELLAR-R18). Escolher o veredito na folha transforma a entrada em Tasted, com essa tag, e cria a avaliação. A entrada mantém o `createdAt` (não sobe para o topo).

**CELLAR-R02 · Ordem.** As entradas aparecem da mais recente para a mais antiga, por `createdAt`. Uma entrada nova entra no topo. Na grade, o encaixe dos cards vem antes da data (CELLAR-R06).

**Critérios**
- Dada uma entrada Tasted, então ela tem veredito.
- Dada uma entrada Want to try, então ela não tem veredito e não gera avaliação.
- Dadas entradas criadas em 01/10 e 15/10, então a de 15/10 aparece primeiro.
- Dada uma entrada Tasted com veredito Maybe, então a tag é Maybe.
- Dada uma entrada Not yet, quando o usuário responde Yes e escolhe No, então a entrada passa a Tasted, a tag passa a No e é criada 1 avaliação No.

## 3. A aba Cellar

### 3.1 Header e números

**CELLAR-R03 · Header.** "UVVA | Cellar", o título "Your Cellar" e o botão `+`. Ao rolar, o header ganha véu e blur (até 160 px).

**CELLAR-R04 · Números.** Três números no topo:

| Número | Cálculo |
| --- | --- |
| Cellar | Total de entradas |
| Regions | Número de regiões diferentes entre as entradas |
| Most tasted | A região com mais entradas; "—" se não houver nenhuma |

**Critérios**
- Dadas 3 entradas do Douro e 1 do Dão, então os números são 4, 2 e Douro.
- Dado o Cellar vazio, então os números são 0, 0 e "—".
- Dado um empate entre Douro e Dão, então Most tasted é [ver D3].

### 3.2 Vazio

**CELLAR-R05 · Estado vazio.** Sem entradas, mostra a ilustração de uva, "Your cellar is empty" e "Tap + to photograph your first bottle and add it to your cellar." Os filtros aparecem inativos.

### 3.3 Grade e lista

**CELLAR-R06 · Duas vistas.**
- **Grade (padrão):** grade bento de cards com cantos arredondados. O card é a foto da frente do rótulo, sob um véu que escurece para baixo. Toda capa mostra, sempre no canto inferior esquerdo, o nome do vinho e logo acima dele o match em grande, só "82%" (sem "match"); sem mapa, só o nome. O veredito fica no canto superior direito, em RedGrapes, no amarelo das legendas do scanner, direto sobre a foto, sem chip (2026-12-20).
  - **Cada match tem a sua largura (2026-12-22):** acima de 77%, 100% da linha; de 70% a 77%, 70%; de 60% a 69%, 60%; de 45% a 59%, ou sem match, 50%; de 30% a 44%, 40%; abaixo de 30%, 30%. Só acima de 77% o card ocupa a linha toda.
  - **Encaixe antes da data:** toda linha tem um card de 100% ou dois cards. Primeiro formam-se os pares que somam 100% (70+30, 60+40, 50+50); os que sobram juntam-se ao mais próximo disso e dividem a linha na mesma proporção, sem deixar buraco. Entre encaixes iguais vence o vinho mais recente, e cada linha fica no lugar do seu vinho mais recente.
  - **Última linha:** é a única que pode ter um só card menor que 100%, na sua própria largura.
- **Lista:** cada linha tem o nome, o ano, a origem, o veredito e um chevron.

**CELLAR-R07 · Vista guardada.** A escolha entre grade e lista fica guardada e é a vista com que o Cellar abre da próxima vez.

**CELLAR-R08 · Entrada sem foto.** Uma entrada preenchida à mão não tem foto. Na grade, ela aparece com [ver D4].

**CELLAR-R09 · Want to try.** Uma entrada Want to try aparece com a tag "Not yet" no lugar do veredito, tanto na grade como na lista.

**Critérios**
- Dada a primeira abertura, então a vista é a grade.
- Dada a vista lista escolhida, quando o Cellar é fechado e aberto de novo, então abre em lista.

### 3.4 Filtros

**CELLAR-R10 · Filtros.** Cinco filtros: Tag (CELLAR-R01a), Type, Grape, Region e Producer. Cada um mostra os valores que existem nas entradas do usuário; Tag mostra sempre os quatro valores. Se um filtro aceitar vários valores, uma entrada aparece se tiver qualquer um deles (OU) (ver D2). Filtros diferentes combinam-se: uma entrada aparece se satisfaz todos (E).

**Critérios**
- Dados Type = Red e Region = Douro, então só aparecem tintos do Douro.
- Dados Tag = Not yet e Region = Douro, então aparecem só as entradas Not yet do Douro.
- Dado o Cellar sem nenhum vinho do Alentejo, então Alentejo não aparece como opção de Region.

### 3.5 Pesquisa

**CELLAR-R11 · Pesquisa.** "Search your cellar" aparece ao rolar o Cellar, ou ao tocar na lupa à esquerda do + no cabeçalho, que abre a pesquisa já com o teclado (2026-11-25). A pesquisa procura no nome do vinho, na casta, na região e no produtor, sem diferenciar maiúsculas, minúsculas ou acentos. Os resultados mostram "[n] notes" e as linhas encontradas. Tocar num resultado abre a nota.

**CELLAR-R12 · Sem resultados.** Sem resultados, mostra o estado vazio da pesquisa. "Cancel" fecha a pesquisa e volta ao Cellar.

**Critérios**
- Dado o vinho "Ponto Forte" da casta Syrah, quando o usuário procura "syrah", então ele aparece.
- Dada uma entrada da região "Dão", quando o usuário procura "dao", então ela aparece.
- Dada uma pesquisa sem resultados, quando o usuário toca em Cancel, então volta ao Cellar sem filtro de pesquisa.

### 3.6 Abrir uma nota

**CELLAR-R13 · Abrir e voltar.** Tocar numa capa ou numa linha abre a nota numa folha sobre o Cellar, sem barra, logo nem título. Arrastar a folha para baixo fecha-a, e o Cellar fica na mesma posição de scroll.

## 4. Nova nota

### 4.1 Caminho principal

```
+ → [pedido de câmara, só na 1.ª vez] → Foto da frente → Foto do contrarrótulo → A ler o rótulo
  → o vinho em papel → [opcional] "Rate this wine" → folha: Yes / Maybe / No (CELLAR-R18)
  → Your note → Add to cellar        (sem veredito, entra como Want to try)
```

**CELLAR-R13a · O mesmo vinho.** Dois vinhos são o mesmo quando têm o mesmo nome, produtor e ano, ignorando maiúsculas, minúsculas e acentos (ver D12). Cada vinho tem no máximo uma entrada no Cellar.
- Ano só de um lado não faz outro vinho (2026-11-30): um rótulo lido sem o ano, ou uma nota guardada sem ele, continua sendo o mesmo vinho. Anos diferentes são vinhos diferentes, mas a nota nova pergunta antes (CELLAR-R13d).
- Na leitura do rótulo e no preenchimento à mão, um vinho do catálogo com exatamente o mesmo nome e produtor lidos conta como encontrado, mesmo quando as palavras sozinhas não bastam (um nome de uma palavra só, o produtor dentro do nome). A nota nova traz então os dados do catálogo: castas, notas, harmonizações, o mapa. Um tipo lido diferente (tinto e branco com o mesmo nome) é outro vinho.

**CELLAR-R13b · Atualizar em vez de duplicar.** Quando um fluxo vai guardar um vinho que já está no Cellar, ele atualiza a entrada existente em vez de criar outra:
- As fotos, a leitura e a nota novas substituem as anteriores (um campo vazio no fluxo novo não apaga o que existia).
- Um veredito novo substitui o anterior e a tag muda.
- Uma entrada Tasted não volta a Not yet.
- `updatedAt` muda; `createdAt` fica igual.

**Nota nova de um vinho que já está no Cellar (2026-11-30).** Assim que a nota nova tem o vinho (lido no rótulo, preenchido à mão ou vindo da Home, de um amigo ou de uma carta de vinhos), ela procura esse vinho no Cellar (CELLAR-R13a). Se estiver lá, a nota abre como a nota guardada em edição (CELLAR-R27): o veredito, a nota de 0 a 5 e "Your note" de antes, os dados da entrada com o que a leitura trouxe preenchendo o que faltar, e as fotos que acabaram de ser tiradas no lugar das antigas (sem foto nova, ficam as antigas). O botão é "Save note" e guarda por cima da mesma entrada. O "só escanear" dos Amigos (FRI-R12a) não consulta o Cellar.

**Critérios**
- Dado "Ponto Forte, Ravasqueira, 2024" no Cellar com Yes 4/5, quando o usuário fotografa o mesmo vinho, então a nota abre com "Your rating: Yes · 4/5", a nota antiga e as fotos novas; ao guardar, o Cellar continua com 1 entrada.
- Dado o mesmo vinho no Cellar, quando o rótulo é lido sem o ano, então a nota abre a entrada existente.
- Dado "Ponto Forte, Ravasqueira, 2024" no Cellar com Maybe, quando o usuário fotografa o mesmo vinho e escolhe Yes, então o Cellar continua com 1 entrada desse vinho, agora com tag Yes.
- Dado "Ponto Forte 2024" e "Ponto Forte 2023", então são 2 vinhos diferentes.
- Dada uma entrada Tasted, quando o mesmo vinho é guardado com "Not yet · Add to cellar", então a entrada continua Tasted.

**CELLAR-R13d · Outra safra na adega (2026-11-30).** Quando a nota nova tem um vinho que não está no Cellar, mas o Cellar tem o mesmo nome e produtor com outro ano (os dois anos conhecidos), a nota pergunta no rodapé, acima do botão de avaliação: "Your cellar already has Ponto Forte 2022. Is it the same wine?" ("Sua adega já tem Ponto Forte 2022. É o mesmo vinho?"), com "Yes" e "No, it’s 2024" ("Não, é de 2024"). O ano lido no rótulo pode estar errado, e só a pessoa sabe se a garrafa é a mesma.
- "Yes" abre a nota guardada em edição, como na CELLAR-R13b, com o ano que estava guardado e as fotos novas.
- "No" mantém a nota nova, que guarda outra entrada para essa safra (CELLAR-R13a).
- Guardar sem responder é o mesmo que "No". Com várias safras no Cellar, a pergunta é sobre a guardada por último.

**Critérios**
- Dado "Ponto Forte, Ravasqueira, 2024" no Cellar, quando o rótulo é lido como 2022, então a nota pergunta "Sua adega já tem Ponto Forte 2024. É o mesmo vinho?"; com "Sim", abre a nota de 2024 em edição e, ao guardar, o Cellar continua com 1 entrada.
- Com "Não, é de 2022", a nota guarda uma entrada nova de Ponto Forte 2022.

**CELLAR-R13c · Entradas vindas da Home (2026-11-10).**
- "Add to cellar" na folha do vinho (HOME-R24) abre a nota nova (CELLAR-R14a); a entrada é a que essa nota guardar.
- Em todos vale a CELLAR-R13b. A entrada não tem fotos, e os dados e a leitura vêm do catálogo.

**Critérios**
- Quando o usuário toca em "Add to cellar" na folha de um vinho da Home, responde Yes e Maybe na nota e a guarda, então aparece no Cellar uma entrada com tag Maybe e o mapa é recalculado uma única vez.

**CELLAR-R14 · O botão +.** O `+` do Cellar e o da Home (HOME-R03) abrem este mesmo fluxo. A nota aparece como uma folha sobre a aba de origem e volta a essa aba ao fechar ou guardar. Nenhum passo tem barra, logo, título nem botão de fechar: a folha fecha-se arrastando para baixo (CELLAR-R25).

**CELLAR-R14a · Vinho vindo da Home (2026-11-12).** "Add to cellar" na folha do vinho da Home (HOME-R24) abre este fluxo já no vinho em papel (CELLAR-R18), sem câmara nem fotos, com o vinho do catálogo. A folha não avalia: a nota é o único lugar onde um vinho é avaliado.
- Um vinho ainda não avaliado abre com o link "Rate this wine" (CELLAR-R18).
- Um vinho avaliado antes (na Home, antes desta regra, ou numa nota) abre com o link mostrando o veredito que tinha ("Your rating: Maybe"). Escolher outro na folha substitui o anterior (CELLAR-R13b). Guardada sem mexer, a nota mantém esse veredito: a entrada entra como Tasted (2026-11-14).
- Sem fotos, o topo mostra "ADD PHOTO +" (CELLAR-R24). Guardar e fechar seguem a CELLAR-R19, R20 e R25.
- Um vinho guardado com o mesmo veredito que já tinha não é avaliado outra vez: o mapa fica como está. Um veredito diferente substitui a avaliação (CELLAR-R13b).

**Critérios**
- Dado um vinho da Home nunca avaliado, quando a nota abre, então mostra "Rate this wine".
- Dado um vinho avaliado antes com Maybe, quando a nota abre, então mostra "Your rating: Maybe"; com "Save note" sem abrir a folha, a entrada fica Tasted com Maybe e o mapa não muda.
- Dado o mesmo vinho, quando o usuário responde Yes e escolhe No, então a entrada fica com No e a avaliação é substituída.

**CELLAR-R15 · Câmara.** A primeira vez, o iOS pede acesso à câmara com o texto "UVVA photographs the front and back label to read the wine." Com acesso dado, o fluxo segue.

**CELLAR-R16 · Fotos.** (Os dois passos com toques separados foram substituídos pela gravação única da CELLAR-R16b; a leitura do contrarrótulo e o fim automático continuam como descritos aqui.)
- Primeiro passo: "Photograph the front", "Fit the whole label inside the frame."
- Segundo passo: "Now scan the back label", "Tap the button, then turn the bottle slowly." O contrarrótulo é escaneado (2026-11-13): o primeiro toque no disparador ("Start scanning") começa o scan; a moldura passa a pulsar, o disparador vira um quadrado de parar e o texto muda para "Turn the bottle slowly until the whole label has passed. Tap again when the count stops growing." Enquanto a garrafa gira, o texto é lido quadro a quadro, e por baixo dos passos aparece quantas linhas já estão confirmadas ("Hold the label inside the frame", depois "12 lines read"). O segundo toque ("Finish scanning") termina o scan e tira a foto que a nota guarda. O scan também termina sozinho, o mais cedo possível (2026-12-01). O sinal de que o rótulo passou é a câmera não ler nenhuma palavra nova: são contadas as palavras diferentes (de 3 letras ou mais) lidas em 2 quadros ou mais, e não as linhas, porque uma linha lida em pedaços que não se juntaram contaria duas vezes e a contagem nunca parava. As palavras do rótulo da frente (já lido) não contam como novas: quando a garrafa dá a volta e a frente entra na moldura, o contrarrótulo já passou. A pausa só vale se a câmera tiver lido pelo menos 2 quadros nítidos desde a última palavra nova, para um intervalo entre dois quadros não parecer uma pausa. Se o que já foi lido (a frente e as linhas confirmadas do contrarrótulo) já traz o álcool e as castas, a denominação ou a região, basta 0,5 s sem palavra nova para o scan terminar. Senão, depois de 1 s sem palavra nova (com pelo menos 6 linhas), o celular vibra e aparece "Tap to finish"; 0,5 s depois, se nenhuma palavra nova chegar, ele termina como o segundo toque. Uma palavra nova recomeça a espera, para quem só parou para ajeitar a garrafa. Um scan que nunca estabiliza (pouco texto, pouca luz) termina aos 8 s com o que já leu. O vídeo é lido com o reconhecimento rápido do Vision, sem correção de idioma, para ler vários quadros por segundo; o preciso lia cerca de um quadro por segundo num quadro do tamanho da foto, e o scan continuava muito depois de o rótulo ter passado. A foto final do contrarrótulo continua sendo lida com o preciso e conta como mais um quadro: é ela que lê a letra miúda. A frente continua a ser uma foto: as letras grandes leem-se bem numa só. Sem câmara (simulador) ou com uma foto da galeria, o contrarrótulo é lido só da foto, como antes.
- O topo mostra os dois passos ("01 Front", "02 Back label"), com o passo concluído marcado.

**CELLAR-R16b · Uma gravação só (2026-12-19).** Substitui os dois passos da CELLAR-R16 ("01 Front", "02 Back label"): a câmara não tem passos nem barra de progresso, e (2026-12-19) também não tem botão: começa a ler assim que abre, e uma linha no topo diz o que fazer a cada momento. Grava até o rótulo estar lido:
- **Antes do toque:** "Point at the front label" (pt-BR "Aponte para o rótulo da frente").
- **Frente:** "Reading… hold steady" ("Lendo… segure firme"). Cada quadro do vídeo é lido (o mesmo leitor do contrarrótulo, CELLAR-R17) e um ponto amarelo-manteiga claro (#F9E79F) marca cada linha de texto encontrada. A câmara ocupa o ecrã inteiro, sem moldura desenhada nem escurecimento à volta (2026-12-19); a leitura continua a usar só a zona central onde ficava a moldura. Sem nenhuma linha lida em 3 s, "Move closer to the label" ("Chegue mais perto do rótulo"). O que já foi lido aparece em chips por baixo da moldura, com um visto dourado, na ordem do rótulo: nome, produtor, denominação ou região, safra, até duas castas e o álcool.
- **Nome achado:** quando as linhas da frente dão o nome do vinho, o telemóvel vibra e a linha diz "Got it! Now turn the bottle slowly" ("Achei! Agora gire a garrafa devagar"), num fluxo contínuo: não há foto visível, flash, som nem miniatura (2026-12-19). A imagem da frente sai do próprio vídeo (o quadro onde mais texto foi lido) e fica guardada em silêncio para a nota e para a leitura; só sem nenhum quadro com texto é tirada uma foto. Sem nome em 7 s, mas com pelo menos 2 linhas lidas, passa ao verso assim mesmo: a leitura da imagem pode achar o que o vídeo não achou.
- **Verso:** a mesma gravação passa ao contrarrótulo, sem toque: "Turn slowly" ("Gire devagar"), e termina sozinha como na CELLAR-R16 (`LabelScanSettling`), com "Tap to finish" quando oferece o fim. Os chips crescem com o que o verso diz.
- **Um toque durante a gravação** termina na hora o lado que está a ser lido: passa da frente ao verso, ou termina o contrarrótulo.
- O VoiceOver lê cada nova linha do topo. O "REC" e o seu tempo saíram da tela (2026-12-22).
- Só se lê uma garrafa ao vivo: não há galeria no scanner (substitui a CELLAR-R16a). A galeria fica só para trocar a foto da capa da nota (CELLAR-R24).
- **Sem fim manual (2026-12-19):** não há "Done" nem outro botão para terminar a leitura: é a app que decide quando tem o que precisa. Quando o verso assenta, a linha diz "Almost there…" ("Quase lá…") e termina sozinha logo depois.
- **"Fill in by hand" ("Preencher à mão"):** aparece na frente quando, ao fim de 6 s, o nome não foi achado e quase nada foi lido (menos de 2 linhas); abre o preenchimento à mão (CELLAR-R23).
- **Um fim suave (2026-12-19):** não há linha a varrer o ecrã, nem disparador, flash, som ou foto congelada. O único sinal visual de leitura são os pontos dourados sobre o rótulo. Ao terminar o verso, a imagem de trás sai do próprio vídeo (o quadro onde mais texto foi lido), como a da frente; a câmara continua ao vivo enquanto passam os três passos de "Reading your label", e os pontos apagam-se devagar. Só sem nenhum quadro com texto é tirada uma foto.

**CELLAR-R16e · Só um rótulo de vinho segue (2026-12-20).** O scan só avança quando há de facto um rótulo de vinho na câmara; um ecrã, uma página ou um texto que fala de vinho ("Let's find the wines you'll love") não basta. A frente é "achada" quando dá um nome **e** o catálogo do aparelho conhece o vinho com certeza, ou o próprio texto prova que é um rótulo (`WineEvidence.isLabel`): uma casta da lista fixa, ou o teor escrito como num vinho ("13% vol"), ou dois destes sinais: safra, denominação ou região, categoria (DOC, IGP), palavra de produtor de vinho ("Quinta", "Château"), ou a palavra vinho numa linha curta ("VINHO VERDE"). A palavra "vinho"/"wine" sozinha num texto não conta. Também prova o rótulo o nome exato de um vinho do catálogo, sem as palavras que todos partilham (cor, "Reserva", ano): "POUCA ROUPA" prova o "Pouca Roupa Tinto". Um nome que fica numa só palavra curta, ou em nada, não conta. A frente achada assim ainda pede o verso, porque sem o produtor o vinho não é "conhecido" (2026-12-20).

**Leitura precisa na frente (2026-12-20).** A leitura rápida do vídeo perde letra pequena. Na frente, um quadro por segundo passa também pelo reconhecimento preciso, numa fila à parte, e as linhas novas juntam-se às confirmadas: assim "Vinho Regional Alentejano" e o produtor chegam à validação.

**O loading nunca é pulado (2026-12-20; retirado em 2026-12-22 com a CELLAR-R16d).** Um vinho já conhecido (CELLAR-R16d) não lê o verso nem o texto de novo, mas mostra o mesmo passo de leitura com o loading por pelo menos 1,4 s antes de abrir a nota.

**Processando (2026-12-20).** Enquanto o vinho é montado, o loading do pull to refresh (`RefreshDots`) aparece no centro da tela, em amarelo-manteiga, sobre a câmera ao vivo. Os três passos do pé saíram (2026-12-20): só o loading.

**O que foi lido aponta para o rótulo (2026-12-20).** No lugar dos chips sob o quadro, cada valor lido (nome, produtor, lugar, safra, castas, teor) aparece onde está no rótulo: do ponto da linha lida sai uma linha reta horizontal, desenhada até a lateral mais próxima, e o valor surge no fim dela, como legenda. Acompanha a garrafa; some quando o texto fica 2 s fora da câmara. Valores próximos do mesmo lado ficam a pelo menos 32 pt um do outro. Para o VoiceOver, os valores continuam lidos como antes.

**Velocidade da frente (2026-12-20).** O catálogo preparado (índice e vocabulário de ~10 000 vinhos) é um só por catálogo, guardado entre scanners, começa a ser montado quando o scanner abre e é relido depois de uma nota guardada ou a cada 10 minutos. Cada rodada das linhas da frente é lida uma vez para todas as checagens (factos, sinal de rótulo, vinho conhecido, rótulo). A gravação começa assim que o quadro está na tela, sem espera fixa, e a frente achada vira "Achei!" na hora.

**Tempos da frente (2026-12-20).** "Lendo… segure firme" só aparece com texto na câmara que já mostra um sinal de rótulo de vinho (`WineEvidence.hasLabelSign`: uma casta, o teor, uma safra, um lugar, uma categoria, uma palavra de produtor, a palavra vinho, ou o nome de um vinho do catálogo); sem isso, mesmo com texto qualquer à vista, "Aponte para o rótulo da frente". Com texto há 3 s e quase nada lido, "Aproxime do rótulo". "Não encontrei um rótulo de vinho" conta a partir do texto visto, não da abertura da câmara: 6 s com texto e 2 s sem linha nova (ou 10 s sem texto nenhum). Dito uma vez, fica até um rótulo ser achado. Se o quadro guardado não der foto, tira uma foto, sem voltar a ler a frente.

**O verso espera o giro (CELLAR-R17, 2026-12-20).** As palavras da frente lidas no vídeo ficam de fora do verso desde o primeiro quadro, sem esperar a leitura da foto da frente. O verso só termina sozinho com pelo menos 6 palavras novas e 1,5 s de leitura; sem nenhuma palavra nova (garrafa por girar), espera até 15 s.
- Antes de achado, só aparecem os pontos amarelos (a câmara está a ler); os chips só aparecem depois.
- Sem rótulo achado, o scan nunca avança sozinho (saiu a regra que seguia ao fim de 7 s com 2 linhas). Aos 3 s sem texto: "Move closer to the label" ("Aproxime do rótulo"); aos 6 s sem rótulo: "No wine label found" ("Não encontrei um rótulo de vinho"), com "Fill in by hand" logo abaixo dessa linha, alinhado à esquerda. O "REC" fica no canto superior direito, acima da linha, na mesma faixa dos amigos (que ficam à esquerda).
- A leitura final exige o mesmo: o que não é um rótulo dá "isto não parece um vinho" (CELLAR-R21a), não o preenchimento à mão.
- Textos da câmara: "Point at the front label" ("Aponte para o rótulo da frente"), "Reading… hold steady" ("Lendo… segure firme"), "Got it! Now the back" ("Achei! Agora o verso"), "Turn slowly to read the back" ("Gire devagar para ler o verso"), "Almost there…" ("Quase lá…"), "[Vinho safra]. I know this wine" ("Pássaros 2025. Já conheço esse vinho"), e na leitura "Building the wine’s profile" ("Montando o perfil do vinho").
- Os pontos, os chips e os passos da leitura (o progresso) são amarelo-manteiga (#F9E79F), como a barra de progresso da carta.

**As etapas da câmera (2026-12-20).** Substituem os textos e tempos das regras acima ("Aponte…", "Aproxime do rótulo", "Achei! Agora o verso", "Gire devagar…", "Quase lá…"):
1. **Sem vinho na câmera:** "Looking for a wine" ("Procurando um vinho"), com três pontinhos amarelos, sem brilho, a correr rápido e sem padrão pela tela inteira (cada um vai de um ponto ao acaso a outro, em 0,3 a 0,65 s), como quem procura. Ainda sem os pontos de texto.
2. **12 s sem o nome e uma prova** (desde a abertura, com ou sem um vinho à vista, CELLAR-R16f): "Preencher à mão" no centro exato da tela, onde fica o loading; a linha diz "No wine found yet" ("Nenhum vinho encontrado ainda"), ou segue em 3 se há um rótulo na câmera. A câmera continua a ler: assim que obtém os dois, o botão sai.
3. **Vinho na câmera** (texto com sinal de rótulo de vinho, `WineEvidence.hasLabelSign`): "Reading… hold steady" ("Lendo… segure firme"). Os três pontinhos somem e aparecem os pontos onde há texto. Com o nome e uma prova, cada texto identificado ganha a sua linha até a lateral, com o valor no fim.
4. **Frente lida:** "Turn the bottle, let’s read the label" ("Vire a garrafa, vamos ler o rótulo"). Os pontos, as linhas e os textos somem; no centro da tela fica só "Now the back" ("Agora o verso"), do tamanho dos valores lidos, até a garrafa girar. A frente está lida quando o mesmo nome se repete em leituras com 0,8 s de distância; ainda tem até 4 leituras precisas (~2 s, no máximo 3 s) para dar o resto (produtor, safra, região), que aparece também; acaba antes quando já tem tudo isso, ou quando duas seguidas não trazem nada novo. Os textos ficam à vista pelo menos 1,5 s.
5. **Verso:** o mesmo texto, enquanto a garrafa gira. Quando o giro é percebido, "Agora o verso" sai e voltam os pontos, as linhas e os textos. Só texto novo, de uma garrafa de facto girada (6 palavras novas, reais, que não sejam as da frente mal lidas), faz o verso avançar; sem isso espera até 20 s, sem cortar aos 8 s. Os 8 s contam a partir do giro. Depois do giro, o verso tem até 6 leituras precisas (duas a três por segundo, ~3 s): acaba quando já leu o álcool e as castas ou o lugar e duas leituras seguidas não trazem palavra nova, ou quando as 6 se gastam.
6. **Leitura** (relê a frente com leitura precisa, junta com o verso e procura no catálogo): só o loading no centro da tela.
7. **Resultado:** abre a nota.

**CELLAR-R16f · Nome e uma prova (2026-12-22).** A frente fecha com duas coisas, e só elas: o **nome** e **um campo que prove que é vinho** (`WineEvidence.hasProof`). O catálogo não conta: nem fecha o scanner, nem prova o rótulo; todo vinho pede o verso.
- **Prova:** uma casta, o álcool escrito como no vinho ("13,5% vol"), uma região ou denominação, uma categoria (DOC, IGP), uma palavra de produtor numa linha curta ("Quinta do Vale") ou a palavra vinho numa linha curta ("VINHO VERDE"). A safra sozinha não prova (qualquer página tem um ano), mas aparece. Cerveja, destilados e azeite não passam sem uma casta.
- **Pelo menos dois textos:** o nome e a prova têm de ser textos diferentes; "Quinta do Vale" sozinho não basta, com "2019" sim.
- **O que se mostra:** tudo o que a frente disse: nome, produtor, lugar, safra, até quatro castas, álcool, menção e as linhas que provam o vinho. Um nome em várias linhas aponta para a maior; um valor que o rótulo escreve de outra forma ("Toscana") aponta para a linha impressa.
- A leitura final aceita como vinho o que a frente aceitou.
- Substitui, na CELLAR-R16e, os dois sinais e o nome do catálogo como prova na frente.

**CELLAR-R16g · A tela abre na hora (2026-12-22).** O scanner aparece logo ao toque, já com a cortina de uvas (`SteadyGrapeCurtain`), e abre com a primeira imagem da câmera (`CameraGate`). Vale para o rótulo e para a carta de vinhos.
- **Loading de 1 s:** a cortina fica 1 s a contar da abertura do scanner, uma vez por abertura, e mais só se a imagem ainda não chegou. Sai aos poucos: o fundo escuro abre para a imagem em 0,9 s e as uvas, ainda a cair, somem por cima dela em 1,4 s; a leitura já corre por baixo. Uma câmera ligada que não manda imagem abre a tela ao fim de 1,5 s.
- **Uma câmera só (`SharedLabelCamera`):** é montada uma vez, fora da main thread, e guardada desligada entre um scanner e outro: não gasta bateria nem acende o sinal da câmera. Se deixar de ligar, é montada de novo. Do rótulo à carta ela continua ligada, e a troca não tem loading; quem sai não para a leitura de quem entra. Ao fechar, nada da última garrafa fica para a próxima.
- A cortina é movida pelo Core Animation, no processo de desenho do sistema: não para quando a main thread está ocupada. A `GrapeCurtain` dos cards é desenhada a partir da main thread.
- A camada da prévia é ligada à sessão fora da main thread, antes de a câmera começar.
- **Dicionários do corretor (CELLAR-R17):** o sistema só os deixa usar na main thread. Abrem com a app na Home, um de cada vez, com pausas e nunca durante uma rolagem. Se o scanner for aberto antes, abrem sob a cortina.
- A gravação e os 12 s da CELLAR-R16f só começam com a câmera ligada.
- Ao abrir a app, as câmeras do telefone são consultadas em segundo plano, sem ligar nenhuma nem pedir permissão.
- O registro `camera` diz, em cada abertura, quanto levou o vídeo a ligar e a primeira imagem a chegar.

**CELLAR-R16h · A imagem que atrapalha (2026-12-22).** Quando a imagem está ruim **e** nada de novo é lido há 3 s, a linha do topo diz o que fazer: "It’s dark here. Try somewhere brighter" ("Está escuro. Vá para um lugar mais iluminado") ou "Hold steady, the picture is blurry" ("Segure firme, a imagem está tremida"). Some assim que algo é lido, ou com 1 s de imagem boa. A leitura nunca para por isso.
- **Escuro:** a luz medida pela câmera (brilho EXIF abaixo de -2) ou a exposição mais de 1 ponto abaixo do que a câmera queria. **Tremido:** pouca nitidez no meio do quadro, só com texto à vista.
- Um rótulo escuro que se lê bem não dá aviso. Com o nome e a prova já lidos, também não; no verso, antes do giro, só o de escuro.
- Os limites são um primeiro palpite: a linha "Imagem" da tabela de depuração mostra o medido em cada lado, para os acertar com garrafas reais.

**CELLAR-R17 · O título fica como o rótulo o escreve (2026-12-22).** Uma palavra do título da frente que só perdeu acentos recebe a do dicionário ("Passaros" → "Pássaros"). A palavra parecida do catálogo só a substitui quando outra palavra do mesmo vinho (nome ou produtor, sem contar casta, cor e menção) também está no rótulo: "ARRAIOLQS" com "CONDE" é Arraiolos; "Passaros" não vira o "Pájaros" de outro produtor.

**CELLAR-R17c · Quem fez o vinho (2026-12-22).** O produtor é procurado por provas, da mais forte para a mais fraca; a primeira que houver decide (`ProducerFinder`):
1. **"Engarrafado por…"**, na frente ou no verso, sem a forma jurídica ("Lda"). Um código ("EX-81354") não conta.
2. **Um produtor do catálogo escrito no rótulo**, também em linhas empilhadas ("ANSELMO / MENDES") ou com uma ou duas letras erradas. Um de uma só palavra ("Niepoort") precisa de estar sozinho na linha e de uma palavra de um vinho seu no rótulo, ou de se repetir no verso.
3. **O site ou e-mail** ("anselmomendes.pt").
4. **Marca de um só produtor** no catálogo ("Conde de Arraiolos"), se nenhum texto da frente se destacar como produtor. Também pede confirmação: o produtor não está escrito no rótulo.
5. **O nome da empresa** no verso ("Vinhos do Vale Escuro, Lda").

Sem prova, cada texto da frente ganha pontos: o quanto parece um produtor e não um nome (`ProducerStyle`, aprendido dos produtores e nomes do catálogo), mais os de se repetir no verso e de ser um produtor conhecido. O melhor só é aceite se se destacar do texto que ficaria como nome, e então é um **palpite**: a nota mostra-o com "Is this the producer?" ("É este o produtor?"), "Yes" e "Correct it". Se nenhum se destaca, fica vazio.
- O produtor do modelo do iPhone só entra se o rótulo o disser, e como palpite; igual ao da app, confirma-o.
- Corrigir muda a chave do vinho, que é procurado de novo na adega. Guardar sem responder mantém o palpite.
- Um vinho do catálogo traz o seu produtor e nunca pergunta. Um scan que entrega o vinho a outra tela não pergunta.

**CELLAR-R17d · O nome é o do rótulo (2026-12-22).** O nome de um vinho é individual e pode ser novo: sai sempre do rótulo, nunca do catálogo (`NameFinder`).
1. **Exclusão.** Da frente saem o produtor, a casta, o lugar, a menção, a cor, os números, as frases legais e as da casa ("Desde 1920", "Edição limitada"). O que sobra é candidato.
2. **Bloco.** Linhas seguidas, na mesma coluna e de letra parecida são um nome só. Uma linha só de casta, lugar ou menção entra se estiver colada e tiver pelo menos 60% da altura; menor, fica só no seu campo.
3. **Pontos.** A altura da letra vale mais (3); depois estar ao centro, ser curto, repetir-se no verso e ler-se igual várias vezes. Uma frase perde pontos.
4. **Sem nome próprio** (cerca de 1 em 3 vinhos): casta com menção, lugar com menção, e por fim o produtor; nunca enquanto houver na frente um texto maior mal lido. Para fechar a frente, um nome destes precisa do produtor lido.
5. **Dúvida.** Dois textos com quase os mesmos pontos: a nota pergunta "Is this the name?" ("É este o nome?"), antes da do produtor. Enquanto o produtor não é conhecido a margem é maior, e um texto que parece produtor perde pontos: em letra grande, passaria por nome.

O catálogo só **reconhece o mesmo vinho** (`LabelMatch.recognized`): as palavras próprias do nome iguais nos dois sentidos (uma letra errada aceite), o mesmo produtor, a mesma menção e o mesmo tipo. Sem nome próprio, também a mesma casta e lugar. Sem produtor lido, só um nome de duas palavras próprias ou mais que um único produtor tenha. Se o mesmo nome existe em tinto e em branco e a cor não foi lida, nenhum. O mesmo produtor com a mesma casta e região e outro nome é outro vinho. Reconhecido, o vinho traz a grafia e a chave do catálogo.
- As palavras da frente já não são trocadas pelas do catálogo: recuperam acentos, e só castas, lugares e menções se corrigem. Substitui a regra do título de 2026-12-22 acima.
- O nome dado pelo modelo do iPhone só conta se o rótulo o disser.

**CELLAR-R16d · Vinho já conhecido (retirada em 2026-12-22, ver CELLAR-R16f).** O que segue é histórico. **(2026-12-19)** A app tenta ter tudo o mais depressa possível. Quando a frente dá o nome, a app procura logo esse vinho no catálogo do aparelho (os vinhos da UVVA e os que já foram lidos antes, que entram no catálogo). Se o encontra com certeza (`LabelMatch.isConfident`), não pede para virar a garrafa: a linha diz "Got it! I know this wine" ("Achei! Já conheço esse vinho") e a nota abre direto com esse vinho, sem verso e sem "Reading your label". A imagem da frente fica como foto da nota. Se o vinho já está na Adega, abre a nota guardada (CELLAR-R13b). Sem certeza, segue para o verso como antes.

**CELLAR-R16c · Para quem é o vinho (2026-12-19).** Todo scanner de rótulo é o mesmo: no topo da câmara, "FOR" ("PARA"), o avatar do usuário ("You"), os dos amigos escolhidos e um `+`. Tocar abre, por cima da câmara (que continua a gravar), "Who’s the wine for?" ("Para quem é o vinho?"), com "You and [n] friends" por baixo, e a lista de todos os amigos: os escolhidos primeiro, pela ordem em que foram escolhidos, depois os outros por nome, cada um com um círculo para escolher ou tirar; "Done" fecha. Com a lista aberta a câmara continua a ler, mas nada termina: a foto da frente não é tirada e o verso não fecha; ao fechar a lista, o scan segue de onde estava. A única diferença é de onde se abre:
- **Num amigo ou numa mesa de grupo (FRI-R12a):** o amigo, ou todos os da mesa, já vêm escolhidos, e fica sempre pelo menos um (o último não sai). O vinho lido abre no Friend Wine nos mapas dos escolhidos.
- **Na Home (o `+`):** ninguém vem escolhido. Sem amigos escolhidos, o vinho lido abre em papel, como uma nota nova (CELLAR-R18). Com amigos escolhidos, o scanner fecha e a leitura do vinho (Friend Wine) abre direto por cima da Home: nos dois mapas com um amigo, em todos com mais. Não passa pela aba Friends nem pelo perfil do amigo (2026-12-20). "Add to cellar" abre a nota nova também por cima da Home, com as fotos do rótulo.
- **Regra geral:** a leitura abre sempre por cima da tela onde o scanner foi aberto: na Home, sobre a Home; no amigo, sobre o perfil dele; na mesa de grupo, sobre a mesa.
- **Esperando a escolha (2026-12-20):** com a lista de amigos aberta, a linha do topo diz "Esperando você escolher quem vai beber", os pontinhos somem e nada termina. Ao fechar a lista, os tempos da frente (o "Não encontrei…") e o silêncio do verso recomeçam a contar.
- Com um amigo, o Friend Wine lê os dois mapas (FRI-R12a); com mais, todos, como numa mesa (FRI-R19). "Send" envia aos escolhidos.
- **Carregando os amigos (2026-12-22):** na Home, a linha aparece logo ao abrir, com "PARA", o usuário e um arco a girar no lugar do `+`, do mesmo tamanho; quando os amigos chegam, o arco dá lugar ao `+` e nada muda de sítio. Até lá não se toca. Com "Reduzir movimento", o arco fica parado. No amigo e na mesa de grupo os amigos já estão lidos: não há espera.
- Sem nenhum amigo na conta, a linha some depois de carregar.
- Com mais de um amigo escolhido, a palavra "PARA" sai e ficam só os avatares e o `+` (2026-12-22). O VoiceOver continua a dizer "Para".

**CELLAR-R16a · Foto da galeria (retirada em 2026-12-19, ver CELLAR-R16b).** Em cada um dos dois passos, ao lado do disparador, um botão abre a galeria do iOS para escolher uma foto já tirada em vez de fotografar na hora. A foto escolhida conta como a desse passo e o fluxo segue igual. O seletor é o do sistema e não pede acesso à galeria.

**CELLAR-R17 · Leitura.** Depois das duas fotos, "Reading your label" ("This takes a few seconds"). A leitura é feita no aparelho, sem internet e sem serviço na nuvem:
1. O texto do rótulo é lido nas duas fotos.
2. A UVVA procura o vinho no catálogo. Se o encontrar, os dados e a leitura vêm do catálogo, somados ao que o rótulo trouxe de novo: as castas, as notas e as harmonizações que o catálogo ainda não tinha entram depois das dele, sem repetir. A temperatura de servir e o álcool do catálogo ficam; os do rótulo só entram quando o catálogo não os tem.
3. Se não o encontrar, os dados vêm do texto lido, e o mapa do vinho é a média dos vinhos do catálogo mais parecidos (mesma casta e tipo; depois região e tipo; depois só tipo). Basta ter lido o nome: a nota abre logo, preenchida com o que foi lido, sem passar pelo preenchimento à mão.
4. Quando a leitura não dá para uma nota (nenhum nome lido, nada de onde tirar o mapa, CELLAR-R23a, nada lido, ou não é um vinho), a app nunca abre o preenchimento à mão sozinha: volta ao scanner com o aviso da CELLAR-R21. O botão abre o preenchimento à mão com o que tiver sido lido (2026-12-20).

O resultado preenche os dados do vinho (WineFacts) e a leitura da UVVA (UvvaReading).

**Só palavras reais e o nome como o rótulo o escreve (2026-12-20).**
- **O nome é o bloco do título:** a maior linha da frente e as linhas empilhadas na mesma coluna, logo acima ou abaixo, em letra de pelo menos 40% do tamanho, até 4 linhas, lidas de cima para baixo ("CONDE DE / ARRAIOLOS / Superior" → "CONDE DE ARRAIOLOS Superior"). A linha da denominação no meio ("VINHO REGIONAL ALENTEJANO") é saltada, sem quebrar o bloco; o álcool, um número, uma linha pequena, outra coluna ou a linha do produtor ("RAVASQUEIRA" sobre "Ponto Forte") quebram. Menções de qualidade e castas no bloco ficam no nome e também preenchem os seus campos ("Superior" é a menção).
- **Produtor pela marca:** sem produtor escrito, um nome cuja marca o catálogo tem de um só produtor traz esse produtor ("Conde de Arraiolos" → Herdade das Mouras). Uma marca de dois produtores não traz nenhum.
- **Lugares:** "Alentejano", "Duriense"… são a região (Alentejo, Douro). Uma denominação só conta numa linha com categoria ou numa linha curta que não começa como uma frase: "Na boca é cheio" não é a DOC Boca. Nomes de lugar que também são palavras comuns (Boca, Sol, Monte…) só contam ao lado da categoria.
- **Palavras reais:** cada palavra lida tem de existir no catálogo (nomes, produtores, castas, lugares, aromas, termos do rótulo), no dicionário do iPhone de um dos idiomas dos rótulos (pt, es, fr, it, en, de), ou ser um número. Uma palavra que não existe é trocada pela do catálogo mais próxima (uma letra de diferença até 6 letras, duas acima, mesma inicial; empate não troca). Uma linha com menos de 60% de palavras reais, ou com caracteres que nenhum rótulo imprime (¥ £ ¢…), sai. Ficam como lidas as linhas que duas leituras precisas leram iguais (um nome de fantasia) e os títulos da frente.
- O reconhecimento preciso recebe os nomes do catálogo (`customWords`) e dá três candidatos por linha; fica o que tem mais palavras reais.
- As tabelas de depuração da nota mostram, em "Palavras", o que foi trocado ("ARRAIOLQS → ARRAIOLOS") e as linhas tiradas ("✕ …").

**Como a leitura lê (2026-11-11).**
- **Sem esperas desnecessárias (2026-12-01).** A foto da frente é lida assim que é tirada, enquanto o contrarrótulo é escaneado, e o catálogo é preparado ao mesmo tempo; depois do scan só falta ler a foto de trás. "Reading your label" tem três passos (o texto, o vinho, o catálogo): a nota abre sem esperar os pratos do modelo, que entram nas harmonizações logo depois, sem repetir os que já estão (nem um escrito entretanto). Contam como lidos, não como uma mudança da pessoa. Numa nota guardada que reabre (CELLAR-R13b) e no scan só para comparar (FRI-R12a), o modelo não é chamado.
- O texto é lido de uma cópia da foto em tamanho cheio (até 4032 px no lado maior); a nota guarda uma cópia leve (1800 px). Reduzida antes de ler, a letra miúda do contrarrótulo ficava com poucos pixels e não era lida.
- Além de nome, produtor, ano, tipo, região, país, castas e álcool, a leitura procura no contrarrótulo as notas de prova, as harmonizações e a temperatura de servir. O modelo no aparelho (com Apple Intelligence) lê as três; sem ele, o parser ainda lê a temperatura ("Serve at 16-18°C", "Servir a 16 – 18 ºC"; só entre 4 e 22 °C). Num vinho fora do catálogo, vão para Notes, Pairings e How to serve.
- **As fontes somam-se (2026-11-13).** As harmonizações são as do catálogo mais as do rótulo, e o modelo no aparelho acrescenta mais três, a partir de tudo o que se sabe do vinho (tipo, castas, região, idade, álcool, aromas, a estrutura do mapa) e das harmonizações que ele já tem, sem as repetir. O modelo deixa de ser chamado quando o vinho já tem 10 harmonizações; as do rótulo nunca são cortadas. O mesmo vale para o preenchimento à mão (CELLAR-R23). Sem Apple Intelligence, ficam as do catálogo e do rótulo.
- Um vinho escaneado fica no catálogo do aparelho e acumula a cada nova leitura: as castas, as notas e as harmonizações novas somam-se às que ele tinha; o nome, o produtor e o mapa ficam como na primeira leitura. Os vinhos do catálogo da UVVA não são alterados: neles, a soma fica na entrada da Adega.
- **O scan do contrarrótulo (2026-11-13).** Só se lê o que aparece dentro da moldura (com 6% de folga), não a mão nem o que está atrás da garrafa. Um quadro em que menos de um terço das linhas foi lido com confiança de 0,5 ou mais está tremido (a garrafa girou rápido demais) e fica de fora. Como o rótulo é curvo, cada quadro lê um pedaço diferente de cada linha: os pedaços encaixam-se pelas palavras em comum (pelo menos 3 palavras ou 12 letras, com 70% das palavras sobrepostas iguais; uma palavra cortada na ponta do pedaço não conta contra) e cada palavra da linha é votada por todos os quadros que a leram, ficando a grafia mais lida (a mais longa, em empate). Linhas de uma ou duas palavras só se juntam palavra por palavra. Numa linha confirmada, uma palavra numa ponta lida por um só quadro foi cortada pela borda e sai. A foto final conta como mais um quadro; duas linhas do mesmo quadro nunca se juntam. Num scan (3 quadros ou mais), uma linha lida em 2 quadros ou mais fica confirmada, com confiança de pelo menos 0,5 + 0,1 por voto (0,7 com dois, 0,8 com três); uma lida num só quadro fica com 40% da confiança do OCR, abaixo do que uma medalha precisa (CELLAR-R30). A grafia que fica é a mais lida. O ruído do OCR, lido diferente a cada quadro, não junta votos.
- **O que se tira do texto (2026-11-13).** Antes do parser e do modelo saem as linhas que não falam do vinho: as que repetem a mesma coisa em várias línguas (duas barras ou mais, como os alérgenos), as de alérgenos, declaração nutricional, ingredientes, kJ/kcal e "por 100 ml" (também mal lidas, como "Beclaration"), códigos de lote e de barras (até 3 letras e 5 algarismos ou mais), restos com menos de 3 letras ou algarismos, e uma linha que outra já diz por inteiro (fica a mais longa, com a confiança da mais segura). O modelo no aparelho tem uma janela curta: recebe a frente inteira e, do contrarrótulo, as linhas mais seguras até 1.800 caracteres, na ordem do rótulo.
- **CELLAR-R17b · O rótulo primeiro (2026-12-19).** O que o rótulo imprime, como a câmara o leu (o parser), vale primeiro em todos os campos: nome, produtor, castas, denominação, região, país, safra, teor, tipo. O modelo do aparelho só preenche o que o parser não conseguiu dizer (na prática, notas, harmonizações, temperatura de servir, carvalho). Antes era ao contrário, e o modelo trocava um nome ou um produtor bem lido por um errado.
- **Só castas que são castas (2026-12-19).** As castas vêm de uma lista fixa no código (`GrapeVocabulary`, algumas centenas de uvas de Portugal, Espanha, França, Itália, Europa Central, Grécia e Balcãs, e do Novo Mundo), nunca dos vinhos do aparelho: um vinho lido que guardou "var" como casta não o ensina. Cada casta é escrita como na lista ("ALVARINHO" é Alvarinho), com uma ou duas letras mal lidas aceitas e algumas outras grafias ("Xarello", "Gruener Veltliner"). Nomes de outra língua ficam como o rótulo os escreve (Tinta Roriz continua Tinta Roriz). Palavras que também são palavras comuns ou lugares (País, Síria, Amaral…) ficam de fora. Uma casta do modelo que não está na lista ("var") nunca entra.
- **O que uma leitura pode acrescentar (2026-11-13).** Uma nota só entra se for um aroma de uma lista fixa no código: os das notas do catálogo da UVVA e aromas comuns que ele ainda não tem (Cocoa, Coffee, Tobacco…), com os adjetivos lidos como o aroma ("Spicy" é Spice, "Smoky" é Smoke, "Ripe red fruit" é Red fruit) e o plural como o singular; "Firate", "Pe", "Ripe" ou uma cor sozinha ("Red", "Black") não entram. A lista não vem dos vinhos do aparelho, para um vinho escaneado com ruído não a ensinar. O modelo é instruído a dar só nomes de coisas que cheiram ou sabem, nunca uma cor ou um adjetivo sozinho. A temperatura de servir que o modelo dá só entra se o rótulo a imprimir: os dois números numa linha que fala de temperatura (°, ºC, servir, temperatura…). Um produtor lido a uma ou duas letras de um produtor do catálogo é esse produtor, escrito como o catálogo o escreve ("CASA SANTOS LEIA" é Casa Santos Lima). O vinho que o catálogo reconhece passa pela mesma limpeza, por isso um vinho escaneado antes perde o ruído que leituras antigas lhe deixaram.
- Nas builds de debug, o fim da nota (e o preenchimento à mão) mostra "Label reading · debug": as linhas lidas em cada lado (no contrarrótulo, com a confiança de cada uma, o número de quadros do scan, quanto tempo durou, quantos quadros leu por segundo e quantos saíram tremidos, e quantas linhas foram tiradas), o que o parser e o modelo tiraram delas e se o catálogo reconheceu o vinho. "Export scan" partilha a leitura como a câmara a deu (as linhas da frente, da foto de trás e de cada quadro, em JSON), para a repetir num teste. Serve para ver porque um rótulo deu pouco; não aparece na app publicada.

**CELLAR-R30 · Certificação (2026-11-13).** O card com o selo, na folha do vinho (Home), na nova nota e na nota guardada, mostra o que certifica o vinho. Num vinho sem denominação reconhecida, sem menção legal com valor e sem medalha, o card não aparece.
- **Leitura.** O modelo no aparelho lê no rótulo a denominação com a sua categoria, como impressa ("Douro DOC", "Vinho Regional Lisboa"), a menção legal (Reserva, Grande Reserva, Gran Reserva, Riserva, Crianza) e as medalhas e pontuações de críticos (concurso ou crítico, medalha ou pontos, ano). Sem o modelo, o parser procura as mesmas coisas: as categorias, também por extenso ("Denominação de Origem Controlada"); as menções; e uma medalha só quando o nome de um concurso conhecido está na mesma linha ou ao lado. Uma menção só conta se estiver na lista: "Reservado" não é uma.
- **Somam-se, como as harmonizações (CELLAR-R17).** No vinho do catálogo, as medalhas lidas juntam-se às que ele tinha, sem repetir; a menção lida entra quando o catálogo não a tem, e a denominação lida entra quando ele não tem nenhuma ou quando nomeia o mesmo lugar com a categoria ("Lisboa" passa a "Vinho Regional Lisboa"). Um vinho escaneado acumula-as a cada leitura. A explicação da denominação vem do catálogo (o mesmo texto que a Home mostra) e, quando ele não a tem, de uma linha por categoria.
- **A denominação sem categoria (2026-11-13).** Quando o rótulo só diz o lugar ("Lisboa") e o catálogo escreve essa denominação sempre com a mesma categoria ("Vinho Regional Lisboa"), o vinho fica com a do catálogo e é classificado por ela. Quando o catálogo tem o mesmo lugar em categorias de níveis diferentes ("Tejo DOC" e "Vinho Regional Tejo"), não dá para saber qual é: o vinho fica sem explicação e sem nível. Só uma denominação que o catálogo escreve sem categoria nenhuma ("Napa Valley") e explica conta como protegida, como no `pack_content.py`.
- **Medalhas com prova (2026-11-13).** O catálogo não tem medalhas, por isso um concurso desconhecido continua a contar, mas só se o nome parecer de um concurso: escrito com letras (sem "@", "|"…) e com uma palavra de concurso ("Concurso", "Concours", "Awards", "Feira", "Vinhos", "Internacional", "Sélection"…). "Trophy · SENTENA COM." não conta. A medalha que o modelo no aparelho dá só entra se o nome do concurso e a medalha (ou os pontos) estiverem no texto que o OCR leu com confiança de pelo menos 0,5: o modelo organiza o texto, não acrescenta. Prémios guardados antes por leituras com ruído deixam de aparecer, e uma nota guardada com "Top X%" deixa de o mostrar quando, sem eles, o vinho já não chega ao top 10%.
- **Classificação**, sem IA. Denominação: de topo (DOCG, DOCa, Grand Cru, Premier Cru, Cru Classé, ou uma denominação que o catálogo marca como notável), protegida (DOC, AOC, DO, DAC, AVA…) ou regional (IGT, IGP, Vinho Regional…). Menção: forte (Grande Reserva e Gran Reserva em Portugal e Espanha, Riserva em Itália), com envelhecimento (Reserva e Crianza em Portugal e Espanha) ou fraca (a mesma palavra noutro país, onde a lei não a define). Reconhecimento: 4 (troféu, platina ou duplo ouro num grande concurso, ou 95+ pontos), 3 (ouro num grande concurso, ou 92–94), 2 (prata num grande concurso, ouro noutro conhecido, ou 90–91), 1 (outra medalha ou pontuação).
- **"Among the top X% of the world's wines".** É a parte estimada dos vinhos do mundo com sinais pelo menos tão fortes quanto os deste vinho nos três critérios, tomados como independentes: P(denominação) × P(menção) × P(reconhecimento). P da denominação e da menção é medida nos 10.000 vinhos do catálogo, a nossa amostra do mundo (`pack_content.py` escreve-a como código, `QualityPrevalence+Packed.swift`, a cada empacotamento, para que nenhum build a deixe de fora: topo 20%, Grande/Gran Reserva/Riserva 2,2%). O catálogo não tem medalhas, por isso P do reconhecimento é uma premissa, escrita no mesmo ficheiro: nível 4 = 0,5%, 3 = 2%, 2 = 5%, 1 = 10%. Arredondamento: abaixo de 1% é "Top 1%"; até 10%, inteiro; acima, de 5 em 5. Só aparece até 20% (2026-11-14): uma denominação de topo sozinha chega lá. Ex.: Colossal (Vinho Regional Lisboa, Grande Reserva) → Top 2%.
- **O card (2026-11-14).** Dois casos:
  - **No top 20%** ("Among the top 2% of the world's wines" / "Entre os 2% melhores vinhos do mundo"): selo, título e, por baixo, o que o põe lá ("DOCG · Grande Reserva · Gold · Decanter…"). Aberto, uma secção por motivo, com o que é e quão raro é: "O topo da Itália: regras rígidas e prova oficial antes de sair." + "Só 1 em cada 5 vinhos chega a esse nível."; "Grande Reserva" + a nota da lei + "Só 2% dos vinhos têm."; os prémios, um por linha.
  - **Fora do top 20%**: sem selo. Título sobre a denominação: protegida, "Authentic Bordeaux Supérieur" ("Bordeaux Supérieur autêntico"); regional, "Regional wine from Lisboa" ("Vinho regional de Lisboa"), que já diz o que "Vinho Regional Lisboa" diria; sem lugar conhecido, só "Regional wine" ("Vinho regional"). Por baixo, a denominação como escrita, a menção e o número de prémios. Aberto, o que o selo exige:
    - Selo de origem (DOC, DOP, DO, AOC, AOP, DAC, Qualitätswein, Prädikatswein): a seção mostra a denominação como escrita ("Bordeaux Supérieur AOC") e, aberta, até três linhas para quem não entende de vinho, cada uma com a palavra-guia em negrito: **Região:** o lugar e por que ganhou o selo; **Uva:** as uvas da região; **Método:** como o vinho tem de ser feito. Região e Uva vêm do guia de denominações (`Appellations-*.json`, no CoreUI); o Método vem do guia ou, sem ele, da regra da categoria naquele país (um DOC de Portugal não é o mesmo que um DOC da Itália) (2026-11-28).
    - Regional (IGT, IGP, Vinho Regional, Vin de Pays, Vino de la Tierra, Landwein): uma linha só, **Região:** do guia seguida de "O selo regional existe para quem quer misturar livremente as uvas da região com as de fora, com menos regras que o selo mais alto do país." Sem o lugar no guia, só essa frase (2026-11-28).
    - AVA, VQA e WO têm uma linha curta própria; uma denominação sem categoria usa a explicação do catálogo.
    - Textos curtos e diretos (2026-11-15): no top, cada motivo numa linha ("O topo da Itália, com prova oficial." + "Só 1 em cada 5 vinhos."; a menção com a regra da lei em poucas palavras + "Só 2% dos vinhos.").
  - Sem denominação, o título é a menção ou o prémio. Não há mais a secção "How UVVA estimates it".
- **Limites.** O OCR lê mal os selos redondos; só se conhecem as medalhas que estão na garrafa. Quando houver avaliações de utilizadores da UVVA em número, as premissas podem ser recalibradas.

**CELLAR-R18 · Avaliar (2026-11-14).** A avaliação abre-se numa folha própria, pelo botão fixo no pé: acima de "Add to cellar" na nota nova, e acima de "Edit" na nota guardada (CELLAR-R26).
- O link diz "Rate this wine" ("Avaliar este vinho") enquanto não há veredito, e "Your rating: Yes · 4/5" ("Sua avaliação: Yes · 4/5") quando há; sem nota, só "Your rating: Yes". Um vinho avaliado antes mostra o veredito que mantém (CELLAR-R14a).
- A folha sobe do pé, em papel: a pergunta "Would you drink it again?" na letra desenhada, sem subtítulo; Yes, Maybe ou No (SHARED-R08); a nota ("Score") de 0 a 5; "Your note" (duas linhas pautadas, "What stood out in the glass?"); e "Save rating". Ao tocar em "Your note", a folha abre por inteiro, para o teclado não cobrir o botão. Na nota guardada, "Save rating" guarda também a nota escrita; apagada, ela sai (2026-11-14). O veredito e a nota atuais vêm marcados. "Save rating" só fica ativo com um veredito; a nota é opcional.
- **A nota de 0 a 5.** Seis pontos pequenos ligados por uma linha fina, como os eixos da intensidade: o primeiro é 0, marcados com um toque ou deslizando o dedo para o lado, e o ponto atual pulsa. Sem nota, todos ficam vazios. Ao lado, o número ("4/5", ou "–" sem nota). A nota fica na entrada do Cellar (`score`) e **não mexe no mapa do paladar**: só o veredito mexe (SHARED-R09).
- Abrir o link já é dizer que provou: não há mais o passo "Have you had this wine?".
- Na nota nova, veredito e nota só valem ao guardar (CELLAR-R19). Com veredito dado ali, a folha mostra também "Not tasted yet" ("Ainda não provei"), que tira os dois; num vinho avaliado antes esse link não aparece.
- Na nota guardada (CELLAR-R26), "Save rating" guarda na hora e recalcula o mapa pelo veredito. Se falhar, a folha fica aberta com "The rating wasn't saved. Try again.".
- **Ordem da nota nova (2026-11-14):** nome e produtor; fotos; card da certificação (CELLAR-R30); "X% match with your map"; os mapas; as frases ("High in body, like your map.", "Close to your map on every axis."); os factos; os chips (Grapes, Notes, Pairings); e a intensidade, com menos espaço entre as secções que antes. "Your note" não fica mais na página: está na folha de avaliação. No pé, fixos e sempre visíveis, com o papel a desvanecer por baixo: o botão de avaliação (contorno, fundo transparente, letra desenhada: "Rate this wine" ou "Your rating: Yes · 4/5"), que abre a folha, e "Add to cellar" por baixo ("Save note" ao editar, CELLAR-R27); a nota nova não tem "Find the wine".

**CELLAR-R18a · Escrever um chip (2026-11-25).** As folhas de chips (castas, notas e harmonizações na nota nova; região, denominação, castas e notas no preenchimento à mão) aceitam uma palavra escrita pelo usuário. O que se escreve não filtra as sugestões; "Add" ("Adicionar") verifica a palavra antes de a aceitar:
- **Não é um nome:** com algarismos, símbolos ou uma letra só, conta como palavra inválida (ver abaixo).
- **Está nas listas da UVVA:** as do catálogo, as do vocabulário de aromas e as palavras aceitas antes no telefone. A comparação ignora maiúsculas e acentos e também aceita o nome na língua do telefone ("goiaba" é Guava). A palavra entra escrita como a lista a escreve.
- **Quase igual a uma palavra da lista** (1 letra de diferença até 6 letras, 2 acima disso): aparece "Did you mean" ("Você quis dizer") com a palavra da lista; tocar nela adiciona-a.
- **Fora das listas:** quem decide é o modelo da Apple no telefone (iOS 26 com Apple Intelligence), que responde se é uma casta, um aroma, um prato, uma região de vinho ou uma denominação reais. Há três erros (2026-11-25):
  - **Palavra inválida** (o modelo diz que não): "This doesn’t look like a valid grape. Try another." ("Esse termo não parece ser nenhuma casta válida, tente outro."), com o nome de cada campo: aroma, prato, região de vinho, denominação.
  - **Modelo indisponível** (iOS anterior ao 26, Apple Intelligence desligado ou ainda a descarregar, iPhone sem suporte, idioma que o modelo não tem): "We couldn’t read it on this iPhone. Turn on Apple Intelligence and try again." ("Não conseguimos ler neste iPhone, ative o Apple Intelligence e tente novamente.").
  - **Erro desconhecido** (o modelo funciona mas não respondeu desta vez): "Something went wrong checking this word. Try again." ("Algo deu errado ao verificar esse termo. Tente novamente.").
  - Em builds de debug, os dois últimos mostram por baixo o motivo exato e o contexto do modelo ("iOS 26.1 · pt-PT · language supported"), que também vai para o log.
- **Aceita:** a palavra entra na nota (numa escolha única, substitui a anterior) e a folha fecha. Se só o modelo a conhecia, fica guardada no telefone e passa a aparecer primeiro nas sugestões das notas seguintes. Chega ao catálogo público com o vinho. Lá, a regra do robô é a mesma de sempre: uma casta, região ou denominação que o catálogo não conhece só entra num vinho quando dois leitores a dão.
- As listas fixas (termo legal, madeiras) só se escolhem: não têm campo de escrita.

**CELLAR-R19 · Guardar.** "Add to cellar" ("Adicionar na adega"; 2026-11-30, antes "Save note") é o único botão no fim da nota e está sempre ativo (2026-11-11). Guarda a entrada no topo do Cellar e mostra "Note saved": Tasted com o veredito, que gera uma avaliação e recalcula o mapa (SHARED-R09, QUIZ-R22); Want to try sem veredito (2026-11-14: a folha de avaliação dá o veredito junto com o "provei", então não existe mais "Yes" sem veredito).

**CELLAR-R20 · Nota livre opcional.** O veredito é obrigatório ("Required"); "Your note" é opcional ("What stood out in the glass?"). A nota não é só para o usuário: poderá ser mostrada a outras pessoas no futuro, por isso o texto de ajuda não promete privacidade (2026-11-11). Dá para guardar só com o veredito.

**Critérios**
- Dado um acesso à câmara nunca pedido, quando o usuário toca em +, então aparece o pedido do iOS.
- Dado o acesso já dado, quando o usuário toca em +, então abre direto a foto da frente.
- Dada uma leitura concluída, quando o usuário escolhe Yes e depois Maybe e guarda, então é criada 1 entrada Tasted com veredito Maybe, no topo, e 1 avaliação Maybe.
- Dada uma leitura concluída, quando o usuário escolhe Not yet e Add to cellar, então é criada 1 entrada Want to try e nenhuma avaliação.

### 4.2 Desvios

**CELLAR-R21 · Vinho não identificado (2026-12-20).** Substitui a tela "We couldn't read your label" e a de "This doesn't look like a wine": não há página de erro. Se a leitura não identificar um vinho (falhou, não é um vinho, ou não dá para uma nota), o scanner volta, ao vivo, sem as fotos de antes, e a linha do topo diz "I couldn’t identify this wine" ("Não consegui identificar esse vinho"), com "Fill in by hand" ("Preencher à mão") no centro da tela. Nunca abre o preenchimento à mão sozinho.
- O botão abre o preenchimento à mão com o que a leitura conseguiu (produtor, safra, castas…), ou vazio se nada.
- Apontar de novo para um vinho lê como da primeira vez: enquanto há um rótulo na câmara, a linha diz "Lendo… segure firme" e o botão sai; a frente achada apaga o aviso.

**CELLAR-R21a · Não é um vinho.** (2026-11-25) Se houver texto, mas nada nele disser vinho, a leitura para depois do parser: não pergunta ao modelo nem procura no catálogo (que cresce com os scans), e volta ao scanner com o aviso da CELLAR-R21 (2026-12-20; antes, uma página "This doesn't look like a wine"). Só conta o que foi lido nas fotos, nunca a leitura do modelo (`WineEvidence`):
- Basta um sinal forte: uma casta, uma palavra para vinho ("vinho", "vin", "espumante"…) ou o álcool escrito como no vinho ("13,5% vol", entre 4,5 e 23%).
- Sem sinal forte, são precisos três fracos: denominação ou região, categoria (DOC, IGP), cor ("branco"), palavra de produtor de vinho ("Quinta", "Château"), sulfitos, termo de envelhecimento, medalha.
- Cerveja, destilados, sidra, vinagre e sumo também têm "% vol" ou "tinto": com uma dessas palavras, só uma casta ou uma palavra para vinho fazem dele um vinho.

**CELLAR-R22 · Câmara recusada.** Se o usuário recusar a câmara, o `+` passa a abrir "The camera is off", "UVVA needs the camera to read labels. Turn it on in Settings, or add the wine by hand." "Open Settings" abre os Ajustes do iOS. "Fill in by hand" abre o preenchimento à mão.

**CELLAR-R23 · Preencher à mão.** (revisto em 2026-11-25) "Type the name and choose the rest from the lists. The type and one more detail draw the map."
- **Escritos:** nome, produtor, ano e álcool. O ano vai de 1900 ao ano corrente e o álcool de 4,5 a 23% vol; fora disso, o campo diz o intervalo e "Continue" fica desativado.
- **Escolhidos em listas (chips):** tipo; região, denominação, castas e notas de prova, com as palavras aceitas antes no telefone e depois os valores do próprio catálogo, os mais frequentes primeiro; nestes quatro também se pode escrever uma palavra, verificada como na CELLAR-R18a; termo legal (Reserva, Grande Reserva…); tempo em madeira (sem madeira, até 6, 6–12, 12–24, mais de 24 meses); madeiras (carvalho francês, americano…), só com tempo em madeira; prémios (concurso ou crítico da lista da CELLAR-R30, medalha ou pontos, ano opcional).
- O rótulo lido preenche o que trouxer, incluindo o tempo em madeira e as madeiras ("18 meses em barricas de carvalho francês").
- A UVVA faz a leitura a partir dos dados, e o fluxo segue no vinho em papel (CELLAR-R18). Ao guardar, o vinho vai para o catálogo público como qualquer leitura; o robô trata do resto. O tempo em madeira e as madeiras aparecem nos factos da nota ("Time in oak").

**CELLAR-R23a · Sem base, não há mapa.** (2026-11-25) O mapa de um vinho fora do catálogo só é desenhado com o tipo e pelo menos uma destas coisas que o catálogo conheça: casta, região ou denominação, nota de prova, tempo em madeira. Nunca é a média do catálogo inteiro nem a média só do tipo. Por ordem: vinhos do tipo com mais castas em comum (da região, se forem pelo menos 3), depois os da região, depois os com mais notas em comum. O tempo em madeira define o eixo Madeira (0,5 / 3 / 5 / 6,5 / 8); sozinho com o tipo, aplica-se à média do tipo.
- No preenchimento à mão, "Continue" fica desativado sem essa base, com a dica "To draw the map, choose the type and at least a grape, region, appellation, tasting note or time in oak." Se o que foi escolhido não encontra nenhum vinho do tipo, a mesma frase aparece como erro.
- Num rótulo lido, um vinho com nome mas sem base abre o preenchimento à mão com o que foi lido.
- O robô aplica a mesma regra a um vinho novo do catálogo público: sem base, espera.

**CELLAR-R24 · A foto da nota (2026-11-11).** O topo da nova nota mostra a foto da frente do rótulo. Sem foto (um vinho vindo da Home, ou preenchido à mão), mostra a imagem de fundo da Home com "ADD PHOTO +". Tocar na foto, ou na imagem, abre a câmara para uma foto nova, com a galeria ao lado; a foto nova substitui a do topo e o resto da nota (leitura, respostas e nota) fica como estava. Não há "Redo": substitui o botão que apagava as fotos e a leitura.

**CELLAR-R25 · Descartar.** Arrastar a folha da nova nota para baixo, em qualquer passo antes de guardar, fecha-a sem guardar nada e sem pedir confirmação. Enquanto a nota está a ser guardada, a folha não se fecha.

**Critérios**
- Dado um erro de leitura, quando o usuário toca em Try again, então abre a foto da frente.
- Dada a câmara recusada, quando o usuário toca em +, então abre "The camera is off", e não o pedido do iOS.
- Dado o preenchimento à mão com o nome vazio, então Continue está inativo; com "Ponto Forte", fica ativo.
- Dada uma nota com foto, quando o usuário toca na foto e tira outra, então a nota mostra a foto nova e mantém o vinho, as respostas e a nota escrita.
- Dado um vinho vindo da Home, então o topo da nota mostra a imagem de fundo com "ADD PHOTO +".
- Dada uma nova nota, quando o usuário arrasta a folha para baixo, então o Cellar não muda e nenhuma avaliação é criada.
- Dado um rótulo fora do catálogo com o nome lido, então abre a nota com esse nome, sem o preenchimento à mão.
- Dado um rótulo em que só se leu a casta, então abre o preenchimento à mão com a casta preenchida e Continue inativo.
- Dado o passo da foto da frente, quando o usuário escolhe uma foto da galeria, então abre o passo do contrarrótulo.

## 5. A nota guardada

**CELLAR-R26 · Conteúdo (2026-11-15).** A nota guardada mostra o vinho só para ler. Não há chips, nem as linhas de intensidade de deslizar (esses são da edição, CELLAR-R27). A ordem depende de a nota ter fotos.

Com fotos, de cima para baixo:
- o nome em maiúsculas desenhadas e, na linha de baixo, o produtor à esquerda e "Added 29 Aug" à direita;
- a capa, com o veredito na frente; só as fotos que a nota tem: uma sozinha ocupa a largura toda;
- o card da certificação (CELLAR-R30);
- os factos: Origin | Producer, Style | Vintage ("2023 · 3 years"), depois Grapes, Notes, Pairings e How to serve (temperatura e frase), quando há;
- só "X% match with your map", sem as frases;
- os dois mapas;
- os eixos em pontos juntos, sem título, como na folha do vinho da Home;
- "Your note", quando há.

Sem fotos, não há capa nem a imagem padrão, e o match vem primeiro:
- o nome, o produtor e "Added 29 Aug", como acima;
- "X% match with your map" e, por baixo, as frases ("High in oak and body, like your map.");
- o card da certificação;
- os factos, Pairings e How to serve;
- os eixos em pontos;
- os dois mapas;
- "Your note", quando há.

Enquanto as fotos são lidas, a nota usa a ordem com fotos só se a Adega já mostrava a miniatura dela; assim a ordem não muda quando as fotos chegam.

No pé, fixos e sempre visíveis, com o papel a desvanecer por baixo: o botão de avaliação (contorno, letra desenhada, "Rate this wine" ou "Your rating: Yes · 4/5"), que abre a folha de avaliação; e por baixo, numa linha, a lupa ("Find the wine", HOME-R09a), "Edit" e a lixeira ("Delete", CELLAR-R28), as duas em botões redondos só com ícone.

Os dados vêm da cópia guardada na entrada e, por trás, do catálogo (How to serve só existe lá).

**CELLAR-R27 · Editar (2026-11-11).** "Edit" fecha a nota e abre a nova nota (CELLAR-R18) já nesse vinho, com tudo editável: a foto, os chips, a intensidade, "Your note" e o link de avaliação ("Your rating: Yes · 4/5", ou "Rate this wine" num vinho Not yet, CELLAR-R18). "Save note" guarda por cima da mesma entrada: um veredito diferente substitui a avaliação (CELLAR-R13b, D8), e a nota fica como foi escrita, mesmo apagada. Fechar a nova nota sem guardar não muda nada.

**CELLAR-R28 · Apagar.** "Delete" pede confirmação: "Delete this note?", "It leaves your cellar and stops counting towards your palate map. This can't be undone." "Delete" apaga a entrada e retira a sua avaliação do mapa. Um vinho que só existia por causa do scan dessa nota sai também do catálogo do aparelho, com tudo o que as leituras lhe juntaram, e a leitura dele que ainda esperava para ir ao catálogo público deixa de ser enviada; assim um scan ruim não volta no próximo. Um vinho do catálogo da UVVA fica (2026-11-13). "Cancel" fecha a folha e mantém a nota.

**CELLAR-R29 · Recalcular o mapa.** Para cumprir as regras CELLAR-R27 e CELLAR-R28, o mapa é recalculado: parte do mapa do último Quiz (QUIZ-R18a) e reaplica, por ordem de data, as avaliações feitas depois dele que ainda existem (ver D8).

**Critérios**
- Dado um vinho do catálogo com temperatura de servir, então a nota guardada mostra How to serve com a temperatura.
- Dada uma nota guardada, quando o usuário toca em Edit, então abre a nova nota nesse vinho com o veredito e a nota preenchidos.
- Dada uma nota editada de Yes para No, quando o usuário toca em Save note, então o veredito guardado é No e o mapa é recalculado.
- Dada uma nota aberta para editar, quando o usuário fecha a nova nota sem guardar, então nada muda.
- Dada uma nota com avaliação Yes, quando o usuário a apaga, então ela sai do Cellar e o mapa fica igual ao que seria sem essa avaliação.
- Dado o pedido de apagar, quando o usuário toca em Cancel, então a nota continua.

## 6. Fora de escopo

- O limite de notas e o paywall (SHARED-R01).
- Os detalhes técnicos da leitura do rótulo (ver `Plans/PLANO-CELLAR-NOVA-NOTA.md`); aqui só entram o sucesso, a falha e os dados devolvidos.

## 7. Decisões

| # | Pergunta | Decisão (2026-10-27) | Regra |
| --- | --- | --- | --- |
| D1 | O que é Tag | Yes, Maybe, No e Not yet | CELLAR-R01a |
| D5 | Not yet passa a provado | Sim, ao responder Yes e dar o veredito | CELLAR-R01b |
| D9 | O mesmo vinho duas vezes | Atualiza a entrada existente | CELLAR-R13a, R13b |
| D10 | Add to cellar do melhor match | Saiu com o melhor match (2026-11-29); a folha do vinho faz o mesmo | CELLAR-R13c, R14a |
| D11 | Add to cellar da folha do vinho (2026-11-10) | Abre a nota nova no vinho; entra o que a nota guardar | CELLAR-R13c, R14a |
| D7 | Nota livre | Opcional; o veredito é obrigatório | CELLAR-R20 |

## 8. Dúvidas em aberto

- [ ] **D2 · Vários valores num filtro.** Dentro do mesmo filtro, dá para escolher mais de um valor (por exemplo, Red e White ao mesmo tempo)?
- [ ] **D3 · Empate em Most tasted.** Com um empate, qual região aparece: a mais recente, ou a primeira por ordem alfabética?
- [ ] **D4 · Capa sem foto.** Na grade, como aparece uma entrada sem foto (preenchida à mão ou vinda da Home)?
- [ ] **D6 · "Find it".** O que faz "find it" em "Not yet · add to cellar or find it"? Mostra onde comprar?
- [ ] **D8 · Editar e apagar no mapa.** Confirma que mudar ou apagar um veredito recalcula o mapa como na CELLAR-R29? Isso obriga a guardar o mapa do último Quiz e o histórico de avaliações. Atualizar o mesmo vinho (CELLAR-R13b) também troca a avaliação antiga pela nova?
- [ ] **D12 · Como saber que é o mesmo vinho.** Nome + produtor + ano chega? E um vinho sem ano ou sem produtor (preenchido à mão)?
