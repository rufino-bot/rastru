# 05 - Rascunho de Endpoints da API (REST)

Convenção: recursos no plural, verbos HTTP padrão. Ajustar nomes conforme convenção
de time, se houver uma já estabelecida.

## Prefixo: todas as rotas abaixo são servidas sob `/api`

Os caminhos deste documento são escritos **sem** o prefixo por legibilidade, mas a URL real é
`/api` + o caminho listado — `POST /pedidos` é `POST /api/pedidos`. O front nunca escreve o
prefixo à mão: quem o aplica é o `rota()` de `web/src/api/client.ts`, num lugar só.

**Por que existe:** as rotas do SPA (`/setores`, `/materiais`, `/pedidos`, `/pedidos/:id`) têm os
mesmos caminhos dos endpoints. Sem prefixo, dar F5 numa dessas telas faz o navegador pedir o
**documento** naquela URL e a API responde 401, porque navegação de documento não carrega
`Authorization: Bearer`. Isso aconteceu de verdade no e2e da Fase 1A. Mesma origem, aliás, não é
escolha livre: o cookie de refresh é `SameSite=Strict`, que bloqueia cross-site.

**Fechado em 2026-08-04.** O prefixo entra por `UsePathBase`, que retira `/api` quando presente e
deixaria passar quando ausente — sozinho ele faria a API responder também nos caminhos nus. Por
isso há uma guarda **logo antes** dele: requisição cujo `Request.Path` não começa por `/api`
(comparação ordinal) recebe **404**. A guarda testa `Path`, não `PathBase` — sob sub-application
do IIS o host já entrega `PathBase` preenchido em toda requisição, e testar `PathBase` deixaria
`/setores` passar sem prefixo nenhum; ler o `Path` antes do `UsePathBase` tirar o prefixo dele
cobre esse caso. Os caminhos nus (`/setores`, `/auth/login`, `/me`) **não respondem**, e é isso que
fecha a colisão com as rotas do SPA. Provado por `AuthEndpointsTests.PrefixoDeApi.cs`.

Restrição de ordem que decorre disso: se o SPA vier a ser servido como estáticos pela própria API
(`UseStaticFiles` / `MapFallbackToFile` — ver hospedagem, abaixo), o registro deles precisa vir
**antes** da guarda, senão ela devolve 404 para `index.html`, os assets e toda rota do SPA.

O `Path` do cookie de refresh é derivado do `PathBase` (`/api/auth`), e não literal: o cookie
precisa ser gravado sob o mesmo prefixo em que `/auth/refresh` atende, senão o navegador não o
reenvia e a sessão morre no primeiro refresh.

## Autenticação e Usuários

- `POST /auth/login` — usuário/senha → retorna JWT. Falha sempre em **401** genérico (usuário
  inexistente, inativo, senha errada e conta trancada são indistinguíveis). Excesso de tentativas
  do mesmo IP → **429** com `Retry-After`.
- `POST /auth/refresh` — troca o refresh token (cookie httpOnly) por um par novo de tokens.
  Deliberadamente **fora** do rate limit do login: é legítimo e frequente (a cada ~15 min por
  usuário, mais retries), e o refresh token é opaco de 256 bits, então força bruta nele é inviável
  (ver `CLAUDE.md`, seção de defesas de autenticação). Consequência que essa isenção carrega, ainda
  **em aberto e pendente de decisão** (não resolvida por este documento): é a premissa que
  permitiria a quem roubasse um refresh token válido rodar a rotação em loop sem limite de taxa.
- `GET /saude` — **anônima**, sem rate limit. Confere que o banco responde: **200**
  `{"status":"ok","versao":"…"}` com o banco alcançável; **503** `{"status":"indisponivel","versao":"…"}`
  quando não é, ou quando a conferência lança. `versao` é a configuração `RASTRU_VERSAO` (na imagem, o
  SHA do commit, pelo `--build-arg VERSAO`); ausente ou vazia, é `"dev"`. É por ela que o deploy prova,
  de fora, qual versão subiu. O corpo **nunca** traz detalhe (nome de servidor, exceção, string de conexão): quem chama
  sem sessão não tem de aprender nada sobre a infraestrutura, e o detalhe vai só para o log. Quem a
  chama é o orquestrador e a verificação do deploy (Compose), que não têm sessão.
- `GET/POST /usuarios` *(Administrador)*
- `GET/POST /perfis` *(Administrador)*

## Catálogo

- `GET /setores` — `?incluirInativos=false` por padrão *(qualquer perfil autenticado)*. Cada item
  ganha `atividade` (spec da Fase 3D, §2.3): substantivo que nomeia os botões da fila
  ("montagem" → "Iniciar montagem"/"Terminar montagem"); `null` quando o Setor não tem uma. Cada
  item ganha também `utilizaKit` (booleano, Fase 3B): marca o Setor onde o Kit é montado (regra 25).
- `POST /setores` *(Administrador)* — `{ nome, atividade?, utilizaKit? }`. `atividade` é opcional: ausente ou
  só espaços grava `null`; espaços são aparados, mas o texto não é forçado a minúscula (desvio D5
  do plano da Fase 3D — siglas como "CNC" são legítimas). `utilizaKit` é opcional e o padrão é falso
  (marca o Setor onde o Kit é montado, regra 25). A resposta ganha `atividade` e `utilizaKit`.
- `PUT /setores/{id}` *(Administrador)* — `{ nome, atividade?, utilizaKit? }`; substituição inteira — sem
  `atividade` no corpo, ela é limpa, e sem `utilizaKit` ele volta a falso. A resposta ganha `atividade` e
  `utilizaKit`.
- `PATCH /setores/{id}/ativo` *(Administrador)* — `{ ativo }`; cobre inativar **e** reativar.
  Não existe `DELETE`: catálogo se inativa, não se exclui (ver a política de exclusão na spec da
  Fase 1).
  **`ativo` é obrigatório nos três `PATCH /{recurso}/{id}/ativo`** (`Setor`, `Material`,
  `Componente` — os três compartilham o mesmo `DefinirAtivoDto`): corpo `{}` responde **400**, não
  204. Até 2026-08-05 o campo era `bool` não-anulável sem `[Required]`, então corpo sem `ativo`
  vinculava `false` e **inativava a linha em silêncio** — o oposto de "catálogo se inativa, não se
  exclui", que só faz sentido se a inativação for sempre pedida explicitamente
- `GET /materiais` — `?incluirInativos=false` por padrão *(qualquer perfil autenticado)*. Cada item
  traz `ficaEm` (Fase 4, D6): `null` quando o Material fica no almoxarifado, ou `{ setorId, nome }` do
  Setor onde ele é estocado — o nome do Setor sai mesmo que o Setor tenha sido inativado depois.
- `POST /materiais` *(Administrador)* — `{ codigo, descricao, unidadeMedida, setorDeEstoqueId? }`.
  `setorDeEstoqueId` é opcional: ausente ou `null` grava o almoxarifado. Setor inexistente ou inativo →
  **400** `{ "erro": "SetorDeEstoqueInvalido" }` (sem `mensagem`, no formato dos cadastros)
- `PUT /materiais/{id}` *(Administrador)* — idem; substituição inteira, então sem `setorDeEstoqueId` no
  corpo o Material volta ao almoxarifado, e quem edita manda o valor atual. **O `PUT` aceita o Setor
  que o Material já tem mesmo que ele esteja inativo** (editar a descrição não pode ser recusado por
  isso); só um Setor **novo** inexistente ou inativo dá `SetorDeEstoqueInvalido`
- `PATCH /materiais/{id}/ativo` *(Administrador)* — `{ ativo }`
- `GET /componentes` — `?busca=` (casa em código **ou** descrição), `?incluirInativos=false`,
  `?ordem=recentes|codigo|descricao`, `?pagina=1`, `?tamanho=20` (teto 100) *(qualquer perfil
  autenticado)*. Responde `{ itens, total, pagina, tamanho }`; `total` é contado com os mesmos
  filtros da página. Faixa fora do permitido responde 400; página além do fim responde 200 com
  `itens` vazio.
  - `ordem`: `recentes` (a padrão — também quando ausente, vazia ou só espaços) é `Id`
    decrescente; `codigo` é `Codigo` crescente (único); `descricao` é `Descricao` crescente e, no
    empate, `Id` decrescente. Toda opção termina em ordem total, o que faz `Skip/Take` não repetir
    nem pular linha entre páginas. A comparação é ordinal: `Codigo` (com maiúscula) é valor
    desconhecido e responde **400** `{ "erro": "Ordem 'Codigo' desconhecida. Aceitas: recentes,
    codigo, descricao." }` — a faixa inválida é validada antes e ganha da ordem inválida.
  - **A padrão é `recentes` desde a Fase 1F** (decisão 9 da spec da 1F; antes era `Codigo`
    crescente), e vale para **todo** consumidor da listagem, inclusive o seletor de catálogo
    (`SeletorComBusca`), que não manda `ordem`. Quem precisa da ordem por código a pede com
    `?ordem=codigo`.
  **Este documento não detalha os campos de cada item de `itens`** (nem detalhava antes da Fase
  2B) — só o envelope da paginação; por isso `temSolido`, que o item de listagem carrega desde a
  Fase 2B, não ganha bullet próprio aqui. O mesmo vale para **`miniaturaVersao`**, que o item da
  listagem e o detalhe carregam desde a miniatura do sólido: o `Sha256` da miniatura em
  hexadecimal minúsculo (64 dígitos), ou `null` quando o Componente não tem miniatura. É versão,
  não endereço (serve de cache-busting, igual ao `ETag` de `GET /componentes/{id}/miniatura`); a
  listagem a calcula com **uma** consulta de hashes por página.
- `GET /componentes/{id}` *(qualquer perfil autenticado)* — detalhe do Componente:
  `{ id, codigo, descricao, tipo, ativo, temSolido, nomeDoSolido, tamanhoDoSolidoEmBytes,
  miniaturaVersao }` (os três antes do último entraram na Fase 2B; antes só havia os cinco
  primeiros; `miniaturaVersao`, acima, é nulo sem miniatura). `nomeDoSolido` e
  `tamanhoDoSolidoEmBytes` são nulos **juntos** quando o Componente não tem sólido enviado, e
  preenchidos **juntos** quando tem — nunca um só. `404` se o Componente não existir.
- `POST /componentes` *(Administrador, PCP)* — `{ codigo, descricao, tipo }`, `tipo` em
  `Bruto | Fabricado | Montagem`
- `PUT /componentes/{id}` *(Administrador, PCP)* — idem
- `PATCH /componentes/{id}/ativo` *(Administrador, PCP)* — `{ ativo }`
  Não existe `DELETE`: catálogo se inativa, não se exclui.
- `POST /componentes/{id}/solido` *(Administrador, PCP)* — envia (ou **substitui**) o sólido 3D do
  Componente. `multipart/form-data`, campo `arquivo` e, **opcional**, o campo `miniatura`: o PNG
  isométrico de 320 × 240 que o navegador desenhou do STL (spec
  `docs/superpowers/specs/2026-11-17-miniatura-do-solido-design.md`, seção 5.1). Os dois são gravados
  na mesma transação. **Sem o campo `miniatura`, o Componente fica sem miniatura**, mesmo que o
  sólido anterior tivesse uma: nunca fica a miniatura do sólido antigo ao lado do sólido novo. A
  miniatura anterior, como o sólido anterior, continua na tabela sem ninguém apontando. Resposta
  **204**, sem corpo — o front busca
  o detalhe de novo via `GET /componentes/{id}` para mostrar nome e tamanho. Falhas: `400`
  (arquivo inválido — extensão, tamanho acima de 16 MiB ou estrutura de STL inválida; ver §5.1 de
  `docs/superpowers/specs/2026-09-12-fase-2b-solido-3d-design.md`), `400` da miniatura inválida,
  com frase própria no `{ erro }` («A miniatura esta vazia.», «A miniatura passa de 512 KiB.», «A
  miniatura nao e um PNG.» ou «A miniatura precisa ter 320 x 240 pixels.»), `404` (Componente
  inexistente), `403` (perfil sem escrita). O STL é validado primeiro, e a miniatura inválida
  **recusa o envio inteiro**: o sólido também não é gravado. **Corpo acima do limite do endpoint**
  (16 MiB do STL mais 512 KiB da miniatura mais uma
  margem de 4 KiB para o overhead do multipart) **não tem uma resposta garantida**: o servidor
  recusa, mas o que chega depende do cliente — com `curl` chega um 400 (medido em 2026-09-13); com
  o `fetch` do Chromium e o `HttpClient` do .NET a conexão cai com o corpo ainda subindo e não
  chega resposta nenhuma (medido em 2026-09-18); Firefox, Safari e o navegador do Android não
  foram medidos. Por isso o front recusa o arquivo acima de 16 MiB antes de enviar — é essa
  checagem, e não a resposta do servidor, que explica o tamanho ao usuário.
- `GET /componentes/{id}/solido` *(qualquer perfil autenticado)* — `application/octet-stream`, com
  `Content-Disposition` carregando o nome original do arquivo enviado. Serve o download **e** o
  viewer 3D — um endpoint, dois consumidores. `404` quando o Componente não existe **ou** quando
  existe mas não tem sólido enviado.
- `GET /componentes/{id}/miniatura` *(qualquer perfil autenticado)* — a miniatura do sólido,
  `image/png`. Traz `ETag: "<versão>"`, em que a versão é o SHA-256 do PNG em hexadecimal minúsculo
  (64 dígitos), e `Cache-Control: private, no-cache`. Com `If-None-Match` igual ao `ETag`, responde
  **304** sem corpo. `404` quando o Componente não existe **ou** quando existe mas não tem miniatura
  (o sólido foi enviado sem ela).
- `POST /componentes/{id}/miniatura` *(Administrador, PCP)* — "Gerar miniatura": grava **só** a miniatura de um
  Componente que já tem sólido, sem tocar no sólido (spec
  `docs/superpowers/specs/2026-11-17-miniatura-do-solido-design.md`, seções C9, C10 e C15 e 5.2).
  `multipart/form-data`, campo `miniatura` (o PNG de 320 × 240) e o campo `solidoSha256`: o SHA-256 do
  sólido de que o navegador a desenhou, em 64 dígitos hexadecimais **minúsculos**. O servidor compara o
  hash com o do sólido atual **dentro da mesma transação** em que grava, e a ligação é condicional ao
  sólido conferido (`UPDATE … WHERE ArquivoSolidoId = <o conferido>`): um sólido trocado entre o desenho
  e a gravação, até no meio da própria requisição, dá `409` e não deixa nada gravado. A miniatura anterior
  continua na tabela sem ninguém apontando. Resposta **204**, sem corpo. Falhas: `400` (hash ausente ou
  que não seja hexadecimal de 64 caracteres minúsculos, «Informe o hash do solido de que a miniatura foi
  desenhada.»; ou miniatura inválida, com as mesmas frases do envio do sólido), `404` (Componente
  inexistente), `409` (sem sólido, «Este Componente nao tem solido para gerar a miniatura.», ou sólido
  trocado, «O solido mudou depois que a miniatura foi desenhada. Gere de novo.»), `403` (perfil sem
  escrita). O limite do corpo é o da miniatura (512 KiB) mais a margem de 4 KiB do multipart.
- `GET /componentes/{id}/filhos-padrao` *(qualquer perfil autenticado)* — filhos padrão do
  Componente, com dados do Componente filho: `{ id, componenteFilhoId, codigo, descricao,
  quantidadePadrao }[]`
- `POST /componentes/{id}/filhos-padrao` *(Administrador, PCP)* — substitui a receita de filhos
  inteira. Body: `{ linhas: [{ componenteFilhoId, quantidadePadrao }] }`. `200`, não `201`: não
  cria um recurso novo endereçável, substitui o conteúdo de um sub-recurso que já tem endereço.
  `linhas: []` apaga a receita — é o comando explícito de remoção, não erro; campo `linhas`
  **ausente** responde `400` (é o `[Required]` do DTO que impede `POST {}` de limpar a receita em
  silêncio).
- `GET /componentes/{id}/materiais-padrao` *(qualquer perfil autenticado)* — `{ id, materialId,
  codigo, descricao, unidadeMedida, quantidadePadrao }[]`
- `POST /componentes/{id}/materiais-padrao` *(Administrador, PCP)* — Body: `{ linhas: [{
  materialId, quantidadePadrao }] }`. Mesmo contrato de `200`, lista vazia e `linhas` ausente do
  item acima.
- `GET /componentes/{id}/roteiro-padrao` *(qualquer perfil autenticado)* — `{ id, setorId, nome,
  ordem }[]`, ordenado por `ordem`
- `POST /componentes/{id}/roteiro-padrao` *(Administrador, PCP)* — Body: `{ linhas: [{ setorId
  }] }`, sem `ordem`: ela é atribuída pelo servidor, pela posição de cada linha no array — 1-based
  (a primeira linha vira `ordem = 1`). **O mesmo Setor pode repetir na lista** — significa retorno
  ao setor, não erro (ver regra 21 de `01-dominio-e-regras-de-negocio.md`). Mesmo contrato de `200`,
  lista vazia e `linhas` ausente dos dois itens acima.

Contrato de erro dos três sub-recursos acima: `{ erro: "..." }`, em `400` (validação — ex.:
referência inexistente ou inativa, nos três sub-recursos (material, setor ou componente filho); em
**materiais e filhos**, também quantidade inválida ou fora da escala e linha repetida no corpo; em
filhos, também auto-referência e ciclo na receita; e, nos três, Componente da rota **inativo**),
`404` (Componente da rota inexistente) e `409` (gravação concorrente derrubada pelo banco — refazer
o `POST` é o caminho). **No roteiro não há as validações de quantidade e de linha repetida que
materiais e filhos têm**: não existe campo de quantidade, e setor repetido é aceito, não erro — ver
o item acima e a regra 21; já a recusa por referência inexistente ou inativa (aqui, do setor) vale
igualmente no roteiro. **Não** é o mesmo formato da seção "Contrato de erro dos cadastros" (mais
abaixo, depois de Pedido/Agrupamento): lá o `409` é `{ erro: "ValorDuplicado", campo, existeInativo,
idExistente }`; aqui o `409` só existe por conflito de concorrência, e uma linha repetida dentro do
próprio corpo do `POST` responde `400`, não `409`, em materiais e filhos — os dois contratos usam o
mesmo status HTTP para coisas diferentes.

## Pedido / Agrupamento

- `GET /pedidos` *(qualquer perfil autenticado)* — **página** de Pedidos, com busca e filtro. Todos
  os parâmetros são opcionais: `?busca=`, `?status=Aberto,EmProducao`, `?material=3,5`,
  `?ordem=entrega|recentes|numero|cliente`, `?pagina=1`, `?tamanho=20` (teto 100). Responde `{ itens, total, pagina, tamanho }`, o mesmo envelope de
  `GET /componentes`; `total` é contado com os mesmos filtros da página. Cada item traz `pausa`:
  `null`, ou `{ desde, porUsuarioNome, motivo }` quando há pausa aberta (regra 31). Cada item traz
  também `dataEntrega` (`"aaaa-mm-dd"`, sem hora nem fuso) e `atrasado` (regra 33, calculado no
  servidor); o mesmo vale para `GET /pedidos/{id}` e para as respostas de `POST` e `PUT`. Desde a Fase 5B-2 cada item
  traz também `pedidoOrigem` (`{ id, numero }` do Pedido de que um Retrabalho nasceu, ou `null`), `motivoRetrabalho`
  (só no Retrabalho) e `aRepor` (unidades de **Peça** que ainda faltam repor, regra 39, calculado no servidor e em
  lote; zero no `POST /pedidos` e na abertura do Retrabalho, que acabam de nascer). Desde a Fase 5A cada
  item traz também `dataConclusao` (horário de Brasília, com o offset -03:00, como `dataAbertura`): a data da escrita que concluiu o Pedido, nula
  enquanto ele não conclui e limpa quando o estorno de uma remessa o reabre (regra 13; decisão P8 do plano de
  backend da Fase 5A). Os status `AguardandoExpedicao` e `Concluido`, que o filtro já oferecia, passam a ser
  gravados pela expedição.
  - `busca` acha o Pedido pelo **número**, pelo **cliente** ou pelo **código do Componente de
    qualquer nó dele** (a Peça ou um Item, inclusive filho). O texto é literal: `%`, `_` e `[` não
    são curinga de `LIKE`. Ignora caixa **e acento** ("metalurgica" acha "Metalúrgica"). O texto é
    aparado nas pontas: só espaços equivale a não mandar `busca`.
  - `status`: lista separada por vírgula de valores entre `Aberto`, `EmProducao`,
    `AguardandoExpedicao`, `Concluido` e `Cancelado`; o Pedido casa se tem **algum** deles (OU).
  - `material`: lista separada por vírgula de ids de Material; o Pedido casa se **algum nó** dele
    tem algum deles (OU). É o Material do **nó** (`EstruturaMaterial`, gravado na criação do nó),
    nunca o da receita do catálogo (`ComponenteMaterialPadrao`).
  - Entre `busca`, `status` e `material` vale **E**. Nas duas listas, pedaço vazio é ignorado e
    valor repetido colapsa (`material=3,,3` é `material=3`).
  - `ordem`: `entrega` (a padrão — também quando ausente, vazia ou só espaços) põe primeiro os
    Pedidos **não encerrados** (nem `Concluido` nem `Cancelado`) por `DataEntrega` crescente — o mais
    atrasado no topo — e, no empate, `DataAbertura` e `Id` crescentes; depois os **encerrados**, por
    `DataEntrega` decrescente e, no empate, `Id` decrescente (ordenar só pela data poria os concluídos
    antigos no topo). `recentes` é `DataAbertura` decrescente e, no empate, `Id` decrescente (a
    ordem que a listagem tinha antes de 2026-10-08, quando passou a ser a padrão `entrega`); `numero` é
    `Numero` crescente (único); `cliente` é `Cliente` crescente e, no empate, `Id` decrescente. O
    desempate por `Id` (e a unicidade de `Numero`) é o que faz `Skip/Take` não repetir nem pular
    linha entre páginas. A comparação é ordinal: `Numero` (com maiúscula) é valor desconhecido.
  - **400** `{ "erro": "..." }` para `pagina` menor que 1, `tamanho` menor que 1 ou maior que 100,
    `status` fora dos cinco (a frase nomeia o valor recusado), `material` que não seja lista de
    inteiros positivos e `ordem` desconhecida (`Ordem 'x' desconhecida. Aceitas: entrega, recentes, numero,
    cliente.`). A `ordem` é a última a ser validada: faixa, status e material inválidos ganham dela. **Página além do fim não é erro**: responde 200 com `itens` vazio.
- `GET /pedidos/resumo` *(qualquer perfil autenticado)* — sem parâmetros. Responde
  `{ porStatus, maisUrgentes }`. `porStatus` é `{ status, quantidade }[]`, contado no servidor
  sobre **todos** os Pedidos (nunca sobre uma página) e com **sempre os cinco status**, na ordem do
  `CK_Pedido_Status` (`Aberto`, `EmProducao`, `AguardandoExpedicao`, `Concluido`, `Cancelado`),
  zeros inclusive. `maisUrgentes` são até 5 Pedidos, no mesmo formato de `itens` de `GET /pedidos` (com
  `pausa`), fora de `Concluido` e `Cancelado`, por `DataEntrega` crescente (desempate `DataAbertura` e
  `Id`) — é o que a Home mostra em "Prazos de entrega". O campo se chamava `maisAntigosAbertos` até
  2026-10-08.
- `GET /pedidos/materiais` *(qualquer perfil autenticado)* — sem parâmetros. `{ id, codigo,
  descricao }[]` dos Materiais que aparecem em **algum nó de algum Pedido** (`EstruturaMaterial`),
  ativos ou não, por descrição e, no empate, por código. São as opções do filtro de Material da
  tela de Pedidos, sem contagem por opção.
- `POST /pedidos` *(PCP, Administrador)* — `{ numero, cliente, dataEntrega }`, com `dataEntrega` em
  `"aaaa-mm-dd"`, obrigatória (ausente → 400) e de qualquer dia (regra 33). `Tipo` nasce `Fabricacao`,
  `Status` nasce `Aberto` e o autor vem da claim `sub` da sessão — nenhum dos três se aceita do
  cliente
- `GET /pedidos/{id}` — só o cabeçalho, com `pausa` como em `GET /pedidos`; os Agrupamentos saem
  pelo sub-recurso abaixo
- `PUT /pedidos/{id}` *(PCP, Administrador)* — `{ numero, cliente, dataEntrega }`, substituição inteira,
  em qualquer status. Não existe `DELETE`:
  Pedido é documento e se corrige por edição
- `POST /pedidos/{id}/retrabalhos` *(Qualidade, PCP, Administrador)* e `GET /pedidos/{id}/retrabalhos` *(qualquer perfil
  autenticado)* — abrir o Pedido de Retrabalho de `{id}` e listar os que têm `{id}` como origem. **Implementadas na Fase
  5B-2**; o contrato (corpo, portas, erros) está na seção «Reposição» abaixo. *(O corpo antigo desta rota, com
  `relatorioDimensionalAvaliacaoId`, saiu: `RelatorioDimensionalAvaliacao` deixou de existir na Fase 5A, regras 10 e 12
  de `01`.)*
- `GET /pedidos/{id}/andamento` *(qualquer perfil autenticado, sem `Roles`)* — a trilha do Roteiro de cada Peça em
  aberto do Pedido, com a idade das partes e as complicações (Fase 6A, C10 e C12). 404 sem corpo para Pedido
  inexistente. Pedido `Concluido` ou `Cancelado` devolve os números (`agora`, `abertura`, `inicioReal`,
  `pausadoDepoisDoInicioSegundos`), `maisParado: null` e `pecas: []`. Datas no formato de Brasília e durações em
  **segundos inteiros**; o cliente calcula a idade contra o `agora` da resposta (C12).

  ```jsonc
  {
    "agora": "…", "abertura": "…",
    "inicioReal": "…",                     // null: ainda não começou (regra 14: a menor linha Inicio/Devolucao não estornada)
    "pausadoDepoisDoInicioSegundos": 0,    // só a pausa que veio depois do início real; 0 sem início
    "maisParado": { "estruturaItemId": 812, "bloco": "Passo:2" },   // null: nada conta, ou Pedido encerrado
    "pecas": [
      {
        "estruturaItemId": 812, "codigo": "BASE-200", "descricao": "…", "quantidade": 10,
        "expedido": 0,                       // quanto do nó já saiu da fábrica (o saldo `Expedido`)
        "trilha": [
          { "tipo": "AIniciar", "chave": "AIniciar", "ordem": null, "setorId": null, "setor": null, "situacao": "Atual",
            "quantidade": 3, "desde": "…", "aguardandoColeta": 0, "aguardandoColetaDesde": null, "permanenciaMediaSegundos": null },
          { "tipo": "Passo", "chave": "Passo:1", "ordem": 1, "setorId": 4, "setor": "Corte", "situacao": "Passado",
            "quantidade": 0, "desde": null, "aguardandoColeta": 0, "aguardandoColetaDesde": null, "permanenciaMediaSegundos": 86400 },
          { "tipo": "Passo", "chave": "Passo:2", "ordem": 2, "setorId": 5, "setor": "Solda", "situacao": "Atual",
            "quantidade": 4, "desde": "…", "aguardandoColeta": 1, "aguardandoColetaDesde": "…", "permanenciaMediaSegundos": null },
          { "tipo": "Passo", "chave": "Passo:3", "ordem": 3, "setorId": 6, "setor": "Pintura", "situacao": "Futuro", … }
        ],
        "complicacoes": [ { "codigo": "MaterialPendente", "texto": "…" } ],
        "itens": [ /* a mesma forma, recursiva */ ]
      }
    ]
  }
  ```

  `expedido` é o saldo do nó na posição `Expedido` (zero sem remessa): a Expedição só vira bloco da trilha enquanto há peça
  no local de expedição, e é por `expedido` que a tela diz "já saíram N" depois que o resto saiu. A `quantidade` de um
  bloco `Passo` é o **total do passo**, no Setor mais esperando coleta (`aguardandoColeta` é a parte do total que espera
  coleta), como o segmento do Panorama.

  `tipo` é `AIniciar`, `Passo`, `Montagem`, `Conserto` ou `Expedicao`, e `chave` (a mesma string de
  `maisParado.bloco`) é `AIniciar`, `Passo:{ordem}`, `Montagem:{setorId}`, `Conserto:{setorId}` ou `Expedicao`. A trilha
  vem na ordem: `AIniciar` (só quando conta, C5: o "a iniciar" de um nó com filhos não conta), os passos do Roteiro na
  ordem, a montagem por Setor, o conserto por Setor e o local de expedição. `situacao`: `Atual` (há quantidade ali agora;
  `permanenciaMediaSegundos` também vem quando parte já passou), `Passado` (nada ali, mas há permanência) ou `Futuro`
  (nem um nem outro; só o passo). Bloco sem nada não aparece, exceto o passo `Futuro`: um nó **sem Roteiro** tem só os
  blocos que existem. A permanência é a média, ponderada pela quantidade, do tempo de cada parte que saiu do passo pelo
  `Termino` (a espera de coleta não entra). `pecas` são as Peças com algo que conta; `itens`, recursivo, só os Itens com
  algo que conta, algum passo `Passado` ou algum filho nessa situação. As `complicacoes` de um nó olham o nó e os
  descendentes dele (as da Peça são as do Panorama; o "a repor" é só da Peça). `maisParado` é o bloco com a menor
  `desde` (ou `aguardandoColetaDesde`) entre os blocos que contam de todo o Pedido, o menor Id do nó desempatando.
- `GET /pedidos/{id}/agrupamentos` *(qualquer perfil autenticado)*
- `POST /pedidos/{id}/agrupamentos` *(PCP, Administrador)* — `{ codigo, tipo }`,
  `tipo ∈ Kit | Avulso`
- `GET /agrupamentos/{id}`
- `PUT /agrupamentos/{id}` *(PCP, Administrador)* — `{ codigo, tipo }`
- Toda resposta de Agrupamento (as quatro rotas acima que devolvem um) traz `{ id, pedidoId, pedidoNumero,
  codigo, tipo, criadoEm, criadoPorUsuarioId, dataConclusao }` (`dataConclusao`, desde a Fase 5A: a da escrita que
  concluiu o Agrupamento, ou nula; regra 13). O `pedidoNumero` serve ao título da página do Agrupamento
  ("Pedido X — código — Kit|Avulso", com o Pedido como link) e vem em todas porque o DTO é um só.
- `DELETE /agrupamentos/{id}` *(PCP, Administrador)* — 204. **A única exclusão física do
  sistema**, e é guardada: 409 `{ "erro": "AgrupamentoNaoVazio" }` se já houver `EstruturaItem`,
  409 `{ "erro": "PedidoNaoAberto" }` se o Pedido não estiver `Aberto`, e 409
  `{ "erro": "AgrupamentoComImportacao" }` se houver rascunho de importação do BOM esperando conferência
  (seção "Importação da estrutura"): quem quer excluir descarta o rascunho antes. O rascunho tem FK para o
  Agrupamento e não é estrutura — nenhum `EstruturaItem` existe até a confirmação —, então
  `AgrupamentoNaoVazio` não o enxerga.
  A ordem de verificação é **existe → Pedido `Aberto` → vazio → sem rascunho**, então quando duas recusas
  valem ao mesmo tempo a resposta é a primeira da ordem: com o Pedido não `Aberto`, sempre `PedidoNaoAberto`;
  com estrutura num Pedido `Aberto`, `AgrupamentoNaoVazio`. Um Agrupamento com estrutura num Pedido não
  `Aberto` **nunca** responde `AgrupamentoNaoVazio`, e um com rascunho **só** responde
  `AgrupamentoComImportacao` se passou pelas três verificações que o antecedem na ordem — o cliente não pode assumir que recebe o
  código mais específico

## Contrato de erro dos cadastros

*(Nasceu na Fase 1A com `Setor`, `Material`, `Pedido` e `Agrupamento`; a Fase 1B trouxe
`Componente` para o mesmo contrato, sem alterá-lo.)*

- **400** — validação de formato (`MaxLength` do DTO, campo obrigatório ausente — inclusive o
  `ativo` do `PATCH /{recurso}/{id}/ativo`) ou de regra simples (campo em branco, `tipo` fora do
  domínio). Formato do ASP.NET.
- **403** — perfil sem permissão, do `[Authorize(Roles)]`.
- **404** — id inexistente.
- **409 duplicidade** — viola `UQ_Setor_Nome`, `UQ_Material_Codigo`, `UQ_Componente_Codigo`,
  `UQ_Pedido_Numero` ou `UQ_Agrupamento_PedidoCodigo`:
  ```json
  { "erro": "ValorDuplicado", "campo": "nome", "existeInativo": true, "idExistente": 12 }
  ```
  `existeInativo: true` só acontece em catálogo (`Setor`, `Material`, `Componente`) e é o que
  permite a tela oferecer "reativar o existente" — os índices `UNIQUE` não são filtrados por
  `Ativo`, então um nome ocupado por linha inativa continua ocupado. Em `Pedido` e `Agrupamento` é
  sempre `false`.
- **409 regra de negócio** — só no `DELETE /agrupamentos/{id}`:
  `{ "erro": "AgrupamentoNaoVazio" }`, `{ "erro": "PedidoNaoAberto" }` ou
  `{ "erro": "AgrupamentoComImportacao" }` (rascunho de importação do BOM pendente; ver "Importação da
  estrutura").

A duplicidade é verificada **no use case, antes do insert**; o índice `UNIQUE` permanece como rede
de segurança para a corrida entre a verificação e a escrita.

## Estrutura

*(Fase 2. `EstruturaItem` é a árvore real de um Agrupamento — nó sem pai é Peça, nó com pai
é Item; ver `01-dominio-e-regras-de-negocio.md`. Perfis de escrita: `PCP, Administrador`, os mesmos
de Pedido/Agrupamento — quem monta o Pedido monta a árvore dele. Leitura é liberada a qualquer
perfil autenticado.)*

- `GET /agrupamentos/{id}/estrutura` *(qualquer perfil autenticado)* — árvore completa de
  `EstruturaItem` do Agrupamento. Cada nó já sai com `Materiais` e `Roteiro` resolvidos e
  `Descricao` já com o fallback do Componente aplicado — o front nunca recebe `Descricao` nula.
  Desde a Fase 3, cada nó traz também `quantidadePorPai` (nula na Peça) e `semRoteiro` (a pendência
  da regra 28)
- `POST /agrupamentos/{id}/estrutura` *(PCP, Administrador)* — cria a Peça (nó de topo), copiando a
  receita padrão a partir de um `Componente`. Body: `{ componenteId, quantidade,
  requerRelatorioDimensional }`. Sem opção de nó ad-hoc aqui: pela regra 18 toda Peça referencia um
  `Componente` — só um Item (nó com pai) pode ser ad-hoc. Regra 18, segunda metade (cobrada desde
  a Fase 2B): o `Componente` de origem precisa ter sólido 3D (`ArquivoSolidoId` preenchido) — sem
  ele, 400; se o `Componente` não existir, 404 (ver "Contrato de erro da Estrutura")
- `POST /estrutura/{id}/filhos` *(PCP, Administrador)* — acrescenta um Item filho ao nó `{id}`
  (Peça ou Item; os dois podem ganhar filho). Body: `{ componenteId?, descricao?, quantidade,
  quantidadePorPai }` — `quantidadePorPai` obrigatória e maior que zero desde a Fase 3 (regra 26);
  os filhos copiados da receita abaixo dele a recebem de `ComponenteFilhoPadrao.QuantidadePadrao`.
  Com `componenteId`: copia a receita do Componente, com as mesmas guardas do `POST` acima;
  `descricao`, se informada, sobrepõe a herdada (regra 19). Sem `componenteId` (ad-hoc):
  `descricao` é obrigatória. Desde a Fase 3B (D1), o pai é travado e só aceita filho novo enquanto
  nada dele saiu de "a iniciar" (líquido de estorno): se já saiu, 409 `PaiJaIniciado`. Desde a Fase 5C (C8), o pai de Kit que recebe em conjunto e tem algo aguardando montagem em Setor `UtilizaKit` também recusa o filho novo, com 409 `PaiComConjuntoAEspera`
- `PUT /estrutura/{id}` *(PCP, Administrador)* — edita `Descricao`, `Quantidade` e, num Item,
  `QuantidadePorPai` do nó `{id}`. Body: `{ descricao?, quantidade, quantidadePorPai?, requerRelatorioDimensional? }`
  (`quantidadePorPai` obrigatória no Item, proibida na Peça). `requerRelatorioDimensional` é a marca da
  **Peça** (Fase 5A, C14; regra 10): nulo ou ausente **mantém** a marca, e repetir o valor atual não é mudar. Num
  Item é 400 `RelatorioSoNaPeca`, e mudar a marca de uma Peça com aferição válida é 409 `ComAfericao` (estorne
  a aferição antes). Desde a Fase 3, a quantidade não desce
  abaixo do que já saiu de "a iniciar" nem, num nó com filhos, abaixo do total montado. **Desde a Fase 5B-1
  (D12), com o Pedido fora de `Aberto` (`EmProducao` ou `AguardandoExpedicao`) a quantidade só aumenta:**
  diminuir é 409 `DiminuirPelaBaixa`, cuja `mensagem` manda para o "Dar baixa" (seção "Baixas"); com o Pedido
  `Aberto` a edição segue livre nos dois sentidos, e num `Concluido` a rota segue recusando (`PedidoFechado`). Editar a
  razão é livre, porque a baixa já gravada não muda, **exceto** no pai de Kit que recebe em conjunto com algo aguardando
  montagem em Setor `UtilizaKit`: mudar a `quantidadePorPai` de um filho dele é 409 `PaiComConjuntoAEspera` (Fase 5C, C8;
  mudar só a descrição ou a quantidade passa). Não cascateia a quantidade para os filhos — decisão de
  domínio, não lacuna (a cópia da receita é pré-preenchimento, não automação). `Descricao`
  vazia/só espaço grava `null`, que volta a herdar a do Componente — exceto num nó ad-hoc, que não
  tem de onde herdar e recusa a edição
- `DELETE /estrutura/{id}` *(PCP, Administrador)* — apaga o nó e a subárvore inteira dele
  (Material e Roteiro de cada nó, filhos antes de pais). Só permitido com o Pedido `Aberto` — ver
  "Contrato de erro da Estrutura". **Sem** essa guarda nos dois `POST` acima, de propósito:
  acrescentar estrutura a um Pedido em execução é o comportamento padrão da fábrica (decisão do usuário,
  2026-08-29), não exceção — a assimetria entre criar e excluir é deliberada. *(Emenda de 2026-10-21, Fase 5A,
  C15:* o Pedido **`Concluido`** passou a recusar os dois `POST` e o `PUT` com 409 `PedidoFechado` — quem precisa
  mudá-lo estorna a última remessa (regra 13) —, e em Pedido rodando, criar Peça e editar a quantidade dela
  **recalculam** o status e o fechamento do Pedido na mesma transação. Pedido `Cancelado` segue como era.) Esta guarda também
  impede apagar nó que já tem movimento no livro (Fase 3): o primeiro `Inicio` de qualquer nó põe o
  Pedido em `EmProducao`, e o status não volta, nem com o estorno (regra 28 e spec da Fase 3, seção
  4.1). *(Emenda de 2026-11-12, Fase 5B-2:* a guarda de status **sozinha** não basta — o Retrabalho `Aberto` que recebeu "Usar a sobra" tem `Pronto` nos nós e fica editável (C11), a baixa "a iniciar" de um Pedido `Aberto` também deixa linha, e o Retrabalho avulso nasce de um original ainda `Aberto`. A rota recusa, na transação e com a subárvore travada, o nó cuja subárvore tem **qualquer registro no livro** (linha de `Movimentacao`, `Perda`, `Reclamacao`, `Montagem`, contagem, liberação ou aferição, estornado ou não): 409 `NoComMovimentacao`; e o nó que é a **origem** de um nó de Retrabalho: 409 `NoComRetrabalho`. Nos dois, nada é apagado. Antes isso estourava na FK e voltava 500.) Desde a Fase 4 ela impede também apagar nó cuja subárvore tem **qualquer linha de separação de
  material**, ainda que já estornada: 409 `NoComSeparacao`, e nada é apagado (regra 34; decisão P2 do
  plano de backend da Fase 4). A separação pode existir num Pedido `Aberto`, porque se separa por
  antecipação, e o livro dela é só de inclusão

**Roteiro e Materiais do nó depois da cópia.** As cinco rotas de `EstruturaController` cobrem criar,
ler, editar e excluir o nó — nenhuma cobre **editar** o Roteiro ou os Materiais de um nó já
existente depois de copiados da receita; isso é de rotas próprias, abaixo. É o outro lado da regra 7 de
`01-dominio-e-regras-de-negocio.md` — o roteiro de Setores pode ser copiado de um padrão do
catálogo (`Componente`), mas pode ser customizado por Pedido/Agrupamento, não é fixo.

- **Roteiro — Fase 3.** `GET` e `PUT /estrutura/{id}/roteiro`, na seção "Execução / Rastreamento":
  sem ele, um Item ad-hoc nasce sem Roteiro e nunca pode ter a primeira entrada (regra 28).
- **Materiais — Fase 4.** `GET` e `PUT /estrutura/{id}/materiais`, na seção "Separação de materiais"
  (D8 da spec da Fase 4): o PCP edita o planejado de qualquer nó, e a leitura traz, junto de cada
  material, o separado e a pendência. Atribuída à Fase 4 em 2026-10-16; até então esta rota estava
  "sem fase atribuída", com outro nome (`estrutura-itens/{id}/materiais`).

O prefixo é `estrutura/{id}` (sem "itens"), o real, implementado na Fase 2 e usado também pelas rotas de nó
da Fase 3 e da Fase 4. Não existe rota sob `estrutura-itens/{id}`: as duas que esta seção chamava assim
foram implementadas sob `estrutura/{id}`.

### Contrato de erro da Estrutura

- **400** — vem de duas origens distintas nestas rotas, e o cliente precisa saber ler as duas.

  **Do caso de uso**, só nas três rotas com corpo: `{ "erro": "<mensagem em português>" }` — aqui o
  mesmo campo `erro` que no 409 carrega um código estável (`CicloNaReceita` etc.) carrega uma frase
  pronta para o operador ler. São sete as causas de negócio (a da Fase 5A, `RelatorioSoNaPeca`, é a exceção:
  leva código estável):
  - `quantidadePorPai` ausente ou ≤ 0 num Item, ou informada numa Peça (regra 26, desde a Fase 3);
  - quantidade **digitada** abaixo do piso da coluna (`0,0001`);
  - na cópia da receita, uma quantidade calculada sai da faixa da coluna (`DECIMAL(18,4)`) —
    `QuantidadeForaDaColunaException`, com a frase nomeando o alvo e o valor. A mesma checagem corre
    nas duas direções — **teto e piso** — e sobre os dois sujeitos — **nó e material** —, então são
    quatro combinações sob esta causa única. O piso durante a descida não é redundante com o da
    quantidade digitada — fatores fracionários encolhem o produto nó a nó, e um valor que a coluna
    arredondaria para `0,0000` seria uma Peça (ou um material) de quantidade zero gravada sem erro
    nenhum. A quantidade de material sai do mesmo `DECIMAL(18,4)`
    (`dbo.EstruturaMaterial.Quantidade`), e por isso passa pela mesma guarda;
  - na cópia da receita, a multiplicação **estoura o tipo `decimal` do próprio .NET** antes de
    chegar a comparar com o teto da coluna — `OverflowException`, caso mais raro e mais extremo que
    o anterior, com mensagem genérica ("a quantidade informada, multiplicada pela receita,
    ultrapassa o que o sistema suporta", sem números); **não** é o mesmo caso do teto da coluna, e
    as duas frases não devem ser lidas como sinônimas;
  - nó ad-hoc sem `Descricao`;
  - `requerRelatorioDimensional` informado num **Item** (só a Peça tem a marca; regra 10, Fase 5A): é a
    exceção das frases, `{ "erro": "RelatorioSoNaPeca", "mensagem": "<frase>" }`, com o código estável;
  - regra 18, segunda metade (cobrada desde a Fase 2B), só no
    `POST /agrupamentos/{id}/estrutura`: o `Componente` de origem da Peça não tem sólido 3D. Corpo
    `{ "erro": "Este Componente nao tem solido 3D (regra 18). Envie o arquivo STL no cadastro do
    Componente antes de criar a Peca." }`
    — sem `mensagem`, porque a falha não tem `Detalhe` (ver `Recusar` em `EstruturaController`).

  **Da validação de formato e de binding** (corpo malformado, `"quantidade": "abc"`), que é
  recusada antes de chegar ao caso de uso: o formato do ASP.NET, o mesmo que a seção "Contrato de
  erro dos cadastros" descreve — `EstruturaController` é `[ApiController]` e o `Program.cs` da API
  registra `AddControllers()` sem substituir a resposta padrão de model state. Um cliente que só
  souber ler `erro` quebra no primeiro corpo malformado.
- **403** — perfil sem permissão, do `[Authorize(Roles = "PCP,Administrador")]` nas quatro rotas de
  escrita (os dois `POST`, o `PUT` e o `DELETE`) — mesmo formato do "Contrato de erro dos
  cadastros".
- **404** — Agrupamento inexistente (`GET`/`POST /agrupamentos/{id}/estrutura`), `Componente`
  inexistente (`POST /agrupamentos/{id}/estrutura` — checado depois do Agrupamento, por convenção:
  o recurso da rota antes do que o corpo referencia; a ordem não protege sigilo, porque Agrupamento
  e catálogo de Componentes são legíveis por qualquer perfil autenticado) ou nó inexistente
  (`POST /estrutura/{id}/filhos`, `PUT`, `DELETE`).
- **409** — quatorze códigos, no mesmo formato do 409 de regra de negócio já usado em
  `DELETE /agrupamentos/{id}`: corpo `{ "erro": "<código>" }`. Os três códigos do
  `PlanejadorDeCopia` — `CicloNaReceita`, `EstruturaProfundaDemais` e `EstruturaGrandeDemais` —
  levam `mensagem` junto do `erro`, e o `QuantidadeAbaixoDoMovimentado`, o `PaiJaIniciado`, o `PaiComConjuntoAEspera`, o `NoComSeparacao`, o `NoComMovimentacao`, o `NoComRetrabalho` e o
  `ConflitoDeConcorrencia` também (a deste último é a frase de `CodigosDaExecucao.MensagemDeConflito`), como o
  `PedidoFechado` e o `ComAfericao` da Fase 5A;
  `PedidoNaoAberto` não — mesmo precedente do
  `DELETE /agrupamentos/{id}`.

  | Código | Onde | Motivo |
  |---|---|---|
  | `CicloNaReceita` | `POST /agrupamentos/{id}/estrutura`, `POST /estrutura/{id}/filhos` | a receita copiada do Componente tem ciclo; `mensagem` nomeia o caminho do ciclo |
  | `EstruturaProfundaDemais` | idem | a cópia recursiva passaria de 20 níveis de profundidade |
  | `EstruturaGrandeDemais` | idem | a cópia recursiva geraria mais de 500 nós |
  | `PedidoNaoAberto` | `DELETE /estrutura/{id}` | o Pedido do Agrupamento não está `Aberto` |
  | `NoComSeparacao` | `DELETE /estrutura/{id}` | alguma linha do livro de separação aponta o nó ou um descendente dele, mesmo estornada; leva `mensagem` (Fase 4, decisão P2) |
  | `NoComMovimentacao` | `DELETE /estrutura/{id}` | o nó ou um descendente dele tem linha em `Movimentacao`, `Perda`, `Reclamacao`, `Montagem`, contagem, liberação ou aferição, mesmo estornada; leva `mensagem` (Fase 5B-2) |
  | `NoComRetrabalho` | `DELETE /estrutura/{id}` | o nó ou um descendente dele é a origem (`OrigemEstruturaItemId`) de um nó de Retrabalho; leva `mensagem` (Fase 5B-2) |
  | `QuantidadeAbaixoDoMovimentado` | `PUT /estrutura/{id}` | a quantidade nova é menor do que já saiu de "a iniciar" ou, num nó com filhos, do que o total montado (Fase 3); leva `mensagem` com os números |
  | `PaiJaIniciado` | `POST /estrutura/{id}/filhos` | o nó já saiu de "a iniciar" (líquido de estorno); acrescentar filho a ele deixaria unidades iniciadas sem consumir o filho novo (Fase 3B, D1); leva `mensagem` |
  | `PaiComConjuntoAEspera` | `POST /estrutura/{id}/filhos`, `PUT /estrutura/{id}` | o pai de Kit que recebe em conjunto tem algo aguardando montagem em Setor `UtilizaKit` (líquido de estorno) e a escrita mudaria a estrutura dele: acrescentar filho, ou mudar a `quantidadePorPai` de um filho dele; mudar só a descrição ou a quantidade passa (Fase 5C, C8); leva `mensagem`: «{nome do pai} tem conjunto à espera de montagem: a estrutura dele não muda enquanto houver conjunto na Solda. Dê baixa ou descarte o que está à espera, ou monte antes.» |
  | `PedidoFechado` | `POST /agrupamentos/{id}/estrutura`, `POST /estrutura/{id}/filhos`, `PUT /estrutura/{id}` (e `POST /importacoes/{id}/confirmacao`) | o Pedido está `Concluido` (Fase 5A, C15): a estrutura de um Pedido concluído não se edita, e quem precisa mudá-lo estorna a última remessa; leva `mensagem` |
  | `DiminuirPelaBaixa` | `PUT /estrutura/{id}` | a quantidade nova é **menor** que a atual com o Pedido `EmProducao` ou `AguardandoExpedicao` (Fase 5B-1, D12); aumentar é livre; a `mensagem` manda usar o "Dar baixa" |
  | `ComAfericao` | `PUT /estrutura/{id}` | mudar `requerRelatorioDimensional` de uma Peça que tem aferição válida (Fase 5A, C14); leva `mensagem` |
  | `ConflitoDeConcorrencia` | `POST /agrupamentos/{id}/estrutura`, `POST /estrutura/{id}/filhos`, `PUT /estrutura/{id}`, `DELETE /estrutura/{id}` (e `PUT /estrutura/{id}/roteiro`, na seção "Execução / Rastreamento") | deadlock repetido até o esgotamento das 3 tentativas, ou lock timeout, na escrita; nada foi gravado, e tentar de novo é seguro. Leva `mensagem`; o `PUT` e o `DELETE` já podiam emitir desde a Fase 3, e os dois `POST` desde 2026-10-01 |

  `EstruturaProfundaDemais` e `EstruturaGrandeDemais` não são regra de negócio — são para-quedas
  contra receita corrompida ou cópia recursiva desgovernada, por isso não entram em
  `01-dominio-e-regras-de-negocio.md` (ver o comentário do planejador da cópia, no código, se o
  contrato mudar).

## Importação da estrutura

*(Spec: `docs/superpowers/specs/2026-10-02-import-de-estrutura-do-bom-design.md`. O BOM exportado do CAD
vira um **rascunho** salvo no servidor, que um humano confere e confirma; só a confirmação grava
catálogo e cria a Peça. Perfis de escrita: `PCP, Administrador`, o mesmo valor da constante
`PerfisDeEscrita` do `EstruturaController`, declarada à parte no `ImportacaoController` — quem monta a árvore
importa o BOM dela. Leitura: qualquer perfil autenticado. As
rotas são de `ImportacaoController`, que declara a própria rota em cada ação: as de criar e listar são
aninhadas sob Agrupamento, as de rascunho são de topo.)*

- `POST /agrupamentos/{id}/importacoes` *(PCP, Administrador)* — `multipart/form-data` com o campo
  `arquivo` (`.csv` ou `.xlsx`, até **5 MiB**). Lê, casa com o catálogo e cria o rascunho → **201** com o
  `ImportacaoDto`. **400** `BomInvalido` com a lista de erros do arquivo (ver "Contrato de erro da Importação");
  **404** se o Agrupamento não existe. Sem guarda de status do Pedido, pelo mesmo motivo dos `POST` da
  Estrutura; desde a Fase 5A (C15) o Pedido `Concluido` é recusado só na **confirmação**, que é quando a Peça
  nasce. O autor vem da claim `sub`
- `GET /agrupamentos/{id}/importacoes` — os rascunhos do Agrupamento, do mais novo para o mais antigo:
  `ResumoDeImportacaoDto[]`. 404 se o Agrupamento não existe
- `GET /importacoes/{id}` — o estado completo do rascunho (`ImportacaoDto`), **calculado a cada leitura**
  contra o catálogo de agora e nunca gravado. 404
- `PUT /importacoes/{id}` *(PCP, Administrador)* — a Peça: `{ versao, quantidadeDaPeca,
  requerRelatorioDimensional }`. `quantidadeDaPeca` nula a limpa (e é o bloqueio `QuantidadeDaPecaAusente`).
  → 200 `ImportacaoDto`
- `PUT /importacoes/{id}/componentes/{cid}` *(PCP, Administrador)* — um registro do rascunho (`{cid}` é o
  `registroId` do DTO; um por **código** distinto): `{ versao, componenteId, codigoNovo, descricaoNova,
  tipoNovo, escolhaDeReceita }`. `componenteId` preenchido **casa** o registro com aquele Componente e
  descarta os dados do "criar novo"; nulo o deixa "criar novo", e `codigoNovo`, `descricaoNova` e `tipoNovo`
  (`Bruto`, `Fabricado` ou `Montagem`), quando preenchidos, são os dados dele (nulo mantém o que está).
  `escolhaDeReceita` é o **estado inteiro** da escolha — `Catalogo`, `Importada` ou nulo, que a limpa. Quatro
  recusas de regra, todas 400 (ver "Contrato de erro da Importação"): casar com um Componente que outro registro do rascunho
  já tem; mandar `escolhaDeReceita` **na mesma escrita** em que o casamento muda; mandar `escolhaDeReceita`
  num registro que não diverge; e passar a `Bruto` um "criar novo" que tem filhos no BOM (só uma folha passa a
  `Bruto`; o `Bruto` que o reimport manteve num código que ganhou filhos continua aceito). → 200 `ImportacaoDto`
- `PUT /importacoes/{id}/filhos/{fid}` *(PCP, Administrador)* — corrige a quantidade por pai de uma linha da
  receita lida (`{fid}` é o `filhoId` do nó): `{ versao, quantidade }`. A quantidade vale de `0,0001` ao teto
  da coluna, com no máximo 4 casas. → 200 `ImportacaoDto`
- `POST /importacoes/{id}/componentes/{cid}/solido` *(PCP, Administrador)* — envia o STL **pendente** do
  registro: `multipart/form-data` com `arquivo` e o campo de formulário `versao`. As mesmas validações de
  `POST /componentes/{id}/solido` (16 MiB, estrutura de STL, mesmas frases). O arquivo vive em
  `dbo.ArquivoDeComponente` sem nenhum Componente apontando para ele até a confirmação; um pendente anterior
  do mesmo registro é apagado depois que o novo estiver ligado. → 200 `ImportacaoDto`. Aceita, **opcional**, o
  campo `miniatura`: o PNG isométrico de 320 × 240 que o navegador desenhou do STL (spec
  `docs/superpowers/specs/2026-11-17-miniatura-do-solido-design.md`, C5, C6, C8 e 5.1), com as mesmas
  validações e frases de `POST /componentes/{id}/solido`. O STL é validado primeiro e a miniatura depois, e
  **miniatura inválida recusa o envio inteiro** com 400 (nada é gravado). **Sem o campo, o registro fica sem
  miniatura pendente**: a anterior era do sólido anterior, e o pendente e a miniatura dele, quando trocados,
  são apagados juntos depois que o novo estiver ligado. O limite do corpo é o do `POST /componentes/{id}/solido`
  (16 MiB do STL mais 512 KiB da miniatura mais a margem de 4 KiB do multipart)
- `GET /importacoes/{id}/componentes/{cid}/solido` — o STL pendente (`application/octet-stream`), para o
  visualizador e o download. **404** sem corpo para rascunho, registro ou pendente que não existe — o cliente
  não distingue os três
- `GET /importacoes/{id}/componentes/{cid}/miniatura` — a miniatura **pendente** do registro (`image/png`), com o
  mesmo `ETag` (o SHA-256 do PNG em hexadecimal minúsculo, entre aspas) e `Cache-Control: private, no-cache` de
  `GET /componentes/{id}/miniatura`. Qualquer perfil autenticado. **404** para rascunho inexistente, registro
  inexistente e registro sem miniatura pendente — o cliente não distingue os três
- `POST /importacoes/{id}/arquivo` *(PCP, Administrador)* — **reimporta**: `multipart/form-data` com `arquivo`
  e `versao`. Lê o arquivo exatamente como a criação (mesmos erros, mesmo limite) e substitui as receitas
  lidas; preserva, **por código** que continua no arquivo, o sólido pendente, o casamento manual e os dados do
  "criar novo"; zera a escolha de receita do código cuja receita lida mudou; apaga o pendente de código que
  saiu. Arquivo recusado deixa o rascunho como estava. → 200 `ImportacaoDto`; 400 `BomInvalido`
- `DELETE /importacoes/{id}` *(PCP, Administrador)* — descarta: apaga o rascunho, os registros, as linhas da
  receita e os sólidos pendentes, numa transação. **Não pede a `versao`** — é a saída de um rascunho que
  ninguém mais quer. → 204; 404
- `POST /importacoes/{id}/confirmacao` *(PCP, Administrador)* — `{ versao }`. Confirma: numa transação,
  cria os Componentes novos, reativa os inativos que têm registro, grava os sólidos pendentes e as receitas,
  cria a Peça pelo mesmo planejamento de cópia do `POST /agrupamentos/{id}/estrutura` e apaga o rascunho. →
  **201** com o `EstruturaItemDto` da Peça (a mesma forma do `POST` da Estrutura). A Peça é **idêntica** à que
  o `POST` da Estrutura criaria a partir do catálogo resultante

### Formato do arquivo

O BOM indentado exportado do CAD, CSV ou XLSX, com uma linha de cabeçalho e as quatro colunas da tabela a seguir. Os
**apelidos de cabeçalho são provisórios** (cobrem o SolidWorks em português e em inglês; o BOM real de cada
CAD confirma ou derruba, e a emenda mexe só na tabela `ColunasDoBom`). O cabeçalho é normalizado — maiúsculas,
sem acento nem pontuação, sem o sinal de "Nº" — antes de comparar.

| Coluna | Apelidos aceitos | Conteúdo |
|---|---|---|
| Nível | `Nº do item`, `Item no`, `Item`, `Número do item` | `1`, `1.2`, `1.2.3`: inteiros positivos separados por ponto; `01` e `1` são o mesmo. Um item de nível `1` é filho da raiz |
| Código | `Nº da peça`, `Part number`, `Número da peça` | o part number; **pode ficar em branco na linha** (vira Componente novo com código em branco), mas a coluna tem de estar no cabeçalho |
| Descrição | `Descrição`, `Description` | texto, até 200 caracteres |
| Quantidade | `Qtd`, `Qty`, `Quantidade` | por pai: `1,5` ou `1.5`, sem separador de milhar, de `0,0001` ao teto da coluna (`DECIMAL(18,4)`), até 4 casas |

- **Um arquivo é uma Peça.** A montagem de topo é a **raiz**, sem linha no arquivo: ela nasce com a descrição
  igual ao nome do arquivo sem extensão e o código em branco, que a conferência exige preencher ou casar.
- **CSV:** separador `;` ou `,`, decidido pela linha de cabeçalho (empate fica com `;`); aspas no padrão
  RFC 4180. Codificação: UTF-8 com BOM; **sem BOM, tenta UTF-8 estrito e, se houver byte inválido, lê como
  Windows-1252** — ler UTF-8 sem BOM como Windows-1252 estragaria os acentos em silêncio.
- **XLSX:** só a **primeira** planilha; o cabeçalho é a primeira linha com conteúdo. A quantidade pode ser
  numérica. O nível numérico **inteiro** (`2`) é aceito; o **não inteiro** (`1.1`, `1.10`) é recusado — são o
  mesmo número no Excel e itens diferentes no BOM —, e a saída é salvar a coluna como texto.
- O mesmo filho repetido sob o mesmo pai **soma** as quantidades. O pai de uma linha é a última linha lida
  cujo nível é o prefixo do dela.
- **Erros do arquivo** (cada um vira uma linha da lista do 400): arquivo vazio, acima de 5 MiB ou de extensão
  que não seja `.csv`/`.xlsx`; XLSX que descompactado passa de 64 MiB (o limite de 5 MiB é do arquivo
  compactado); nome do arquivo acima de 260 caracteres ou, sem a extensão, acima de 200 (a raiz usa esse nome
  como descrição); coluna ausente do cabeçalho; XLSX corrompido; aspas não fechadas; nível
  inválido ou que pula um degrau (`1` direto para `1.2.3`); quantidade não numérica, fora da faixa ou com
  mais de 4 casas; o **mesmo código com filhos diferentes**; **ciclo entre códigos**; árvore acima de
  `PlanejadorDeCopia.ProfundidadeMaxima` (20 níveis) ou `NosMaximos` (500); código acima de 50 caracteres,
  descrição vazia ou acima de 200. Os erros **se acumulam por etapa**, não no arquivo todo: a leitura
  (formato, colunas, linhas), a montagem da árvore e a conferência de tamanhos rodam em sequência, e a etapa
  seguinte só roda se a anterior não achou nenhum erro. Dentro de uma etapa vêm todos, não só o primeiro;
  corrigidos esses, o arquivo pode ainda trazer os da etapa seguinte.

### Estado do rascunho (`ImportacaoDto`)

JSON em `camelCase`. A árvore e as situações são **calculadas** a cada leitura; só o que o usuário decidiu
está gravado.

```text
ImportacaoDto { id, agrupamentoId, nomeDoArquivo, criadoPor, criadoEm, atualizadoEm, versao,
                quantidadeDaPeca: number|null, requerRelatorioDimensional,
                raiz: NoDaImportacaoDto|null, componentes: SituacaoDoComponenteDto[], bloqueios: BloqueioDto[] }
NoDaImportacaoDto { registroId: number|null, componenteId: number|null, filhoId: number|null,
                    codigo, descricao, quantidadePorPai: number|null, origem: "Bom"|"Catalogo",
                    pendencias: ("Novo"|"Inativo"|"Divergente"|"SemSolido")[], filhos: NoDaImportacaoDto[] }
SituacaoDoComponenteDto { registroId, codigoLido, descricaoLida, componenteId, codigoDoCatalogo,
                    descricaoDoCatalogo, tipo, ativo, temSolido, temSolidoPendente,
                    nomeDoSolido, tamanhoDoSolidoEmBytes,
                    miniaturaVersao: string|null, miniaturaPendente,
                    codigoNovo, descricaoNova, tipoNovo, divergente, escolhaDeReceita: "Catalogo"|"Importada"|null,
                    comparativo: { codigo, descricao, noCatalogo: number|null, noBom: number|null,
                                   situacao: "Igual"|"QuantidadeMuda"|"Entra"|"Sai" }[],
                    efeitoDeManterCatalogo: { retira, traz } | null, naArvoreFinal }
BloqueioDto { tipo, registroId: number|null, componenteId: number|null, mensagem }
ResumoDeImportacaoDto { id, nomeDoArquivo, criadoPor, criadoEm, atualizadoEm }
```

- **`versao`** é o `ROWVERSION` do cabeçalho, em **base64** (o `byte[]` serializado pelo `System.Text.Json`).
  Toda escrita a manda no corpo (`versao`) ou, no multipart, no campo de formulário `versao`. Versão diferente
  da do banco → 409 `ImportacaoDesatualizada`. **Toda escrita no rascunho** — do cabeçalho, de um registro ou
  de uma linha — troca a versão, e por isso `atualizadoEm` existe no cabeçalho: sem ele, uma escrita num
  registro não mudaria o `ROWVERSION`.
- **`raiz`** é nula quando a expansão é recusada (ciclo, profundidade, tamanho ou quantidade fora da coluna):
  o motivo está em `bloqueios`. `registroId` é nulo no nó que veio **só do catálogo**; `componenteId`, no
  registro "criar novo"; `filhoId`, na raiz e na aresta que vem do catálogo.
- **`componentes`** tem um item por registro do rascunho, **inclusive os que saíram da árvore final** por uma
  escolha `Catalogo` acima deles (`naArvoreFinal: false`). `divergente` é verdadeiro quando o código está
  casado, o Componente tem receita no catálogo e ela (filhos diretos e quantidades) difere da lida — inclusive
  quando o BOM não traz filhos e o catálogo traz; casado **sem receita no catálogo** não diverge, traga o BOM
  filhos ou não; é aí que `comparativo`
  (um nível) e `efeitoDeManterCatalogo` (quantos nós saem e quantos entram se a escolha for `Catalogo`)
  vêm preenchidos. Descrição de casado vale a **do catálogo**; a lida fica ao lado.
- **`miniaturaVersao`** e **`miniaturaPendente`** seguem o sólido (C12 da spec da miniatura do sólido).
  **Com sólido pendente**, `miniaturaVersao` é a versão (o `Sha256` do PNG em hexadecimal minúsculo) da
  miniatura pendente, ou `null` quando o sólido pendente veio sem ela — **mesmo que o Componente casado tenha
  miniatura no catálogo**, porque o sólido novo substitui o antigo e a miniatura antiga sai com ele —, e
  `miniaturaPendente` é verdadeiro quando ela existe. **Sem sólido pendente**, é a versão da miniatura do
  Componente casado (ou `null`) e `miniaturaPendente` é falso. Na confirmação, todo registro com sólido
  pendente grava `ArquivoMiniaturaId` no Componente (a miniatura pendente ou `null`); o registro sem sólido
  pendente deixa a miniatura do Componente como está.
- **`bloqueios[].tipo`**, em português com acento na `mensagem`, que é texto de tela: `QuantidadeDaPecaAusente`,
  `SemSolido`, `DivergenciaSemEscolha`, `CodigoVazio`, `CodigoJaExiste` (código do "criar novo" que já existe
  no catálogo **ou** que se repete em outro "criar novo" do mesmo rascunho), `QuantidadeForaDaFaixa` (a
  quantidade da Peça, multiplicada pela receita, sai da faixa da coluna) e os três do `PlanejadorDeCopia` —
  `CicloNaReceita`, `EstruturaProfundaDemais`, `EstruturaGrandeDemais`. Os de registro (código, divergência,
  sólido) valem **só para a árvore final**. Confirmar é possível com a lista vazia.

### Contrato de erro da Importação

- **400** — mesma dupla origem da Estrutura: o formato do ASP.NET para corpo malformado e campo obrigatório
  ausente (o `arquivo` do multipart, por exemplo), e `{ "erro": ..., "mensagem"?: ... }` do caso de uso.
  - **`BomInvalido`**, em `POST /agrupamentos/{id}/importacoes` e `POST /importacoes/{id}/arquivo`:
    `erro` é o **código** e `mensagem` traz **uma linha por erro do arquivo, separadas por `\n`** (`"Linha 7:
    quantidade inválida '0': ...\nLinha 9: ..."`; sem o prefixo "Linha N:" quando o erro é do arquivo
    inteiro). As linhas são texto de tela, em português com acento; a tela escreve o título e lista as linhas
    como vêm. As **demais** frases de erro da Importação (abaixo) seguem sem acento, e a tela não as mostra.
  - **`ImportacaoComBloqueios`**, em `POST /importacoes/{id}/confirmacao`: o rascunho ainda tem bloqueio. **Sem
    a lista** — a tela relê o `GET`, que a traz, e a lista não existe em dois contratos.
  - `versao` **ausente ou vazia** (corpo JSON ou campo do multipart) não chega ao caso de uso: o parâmetro
    é `string` não anulável, e o MVC o recusa antes com o 400 no formato do ASP.NET.
  - Nas demais, `erro` é uma **frase** (como nos 400 da Estrutura): `versao` que não é base64
    («Versao do rascunho invalida.»); quantidade fora da faixa ou com mais de 4 casas; `tipoNovo` fora de `Bruto`/`Fabricado`/`Montagem`;
    `escolhaDeReceita` fora de `Catalogo`/`Importada`; código acima de 50 caracteres ou descrição acima de 200;
    Componente já casado com outro registro do rascunho; escolha de receita enviada junto de uma troca de
    casamento («Escolha a receita depois de conferir o novo casamento.»); escolha de receita num registro que
    não diverge; `Bruto` num "criar novo" com filhos no BOM («So um Componente sem filhos no BOM pode passar a
    Bruto.»); e o que `POST /componentes/{id}/solido` já recusa no STL.
- **401** — além do token ausente ou inválido, em `POST /agrupamentos/{id}/importacoes` e
  `POST /importacoes/{id}/componentes/{cid}/solido`, o **token assinado por nós mas sem a claim `sub`**: essas
  duas rotas gravam o autor (do rascunho e do arquivo) e leem o usuário da claim, então sem ela respondem
  401 sem corpo e não 500. As demais rotas de escrita não leem a claim.
- **403** — perfil sem permissão, do `[Authorize(Roles = "PCP,Administrador")]` nas rotas de escrita.
- **404** — Agrupamento, rascunho, registro, linha da receita ou Componente-alvo inexistentes, **sem corpo**.
- **409** — quatro códigos, com `erro` estável:

  | Código | Onde | Motivo |
  |---|---|---|
  | `ImportacaoDesatualizada` | toda escrita com `versao`, e a confirmação | a `versao` do corpo não é a do banco, ou outra escrita chegou entre a leitura e o salvamento. Nada foi gravado; a tela relê. Sem `mensagem` |
  | `ReceitaDoCatalogoMudou` | `POST /importacoes/{id}/confirmacao` | a receita de catálogo de um Componente com escolha mudou depois da escolha (a impressão SHA-256 que o servidor guardou não bate). A transação é desfeita, e a escolha daquele código é zerada **em melhor esforço**, fora dela: a limpeza é pulada se a versão do rascunho mudou nesse meio-tempo, e qualquer falha dela é engolida, porque a resposta já é o 409 — o pior desfecho é a escolha velha continuar, e a confirmação seguinte devolve o mesmo 409. Leva `mensagem` nomeando os códigos |
  | `ConflitoDeConcorrencia` | `POST /importacoes/{id}/confirmacao` | deadlock repetido até o esgotamento das 3 tentativas, ou lock timeout, na transação da confirmação; nada foi gravado, e tentar de novo é seguro. Leva `mensagem`, a mesma frase das demais escritas de estrutura |
  | `PedidoFechado` | `POST /importacoes/{id}/confirmacao` | o Pedido do Agrupamento está `Concluido` (Fase 5A, C15); a transação é desfeita antes de qualquer escrita do catálogo, e o rascunho continua. Leva `mensagem` |

  O `DELETE /agrupamentos/{id}` ganha o `AgrupamentoComImportacao`, descrito na seção "Pedido / Agrupamento".

## Execução / Rastreamento

*(Fase 3, redesenhada pela spec `docs/superpowers/specs/2026-09-24-fase-3-rastreamento-de-setor-design.md`
sobre as regras 22 a 30 de `01-dominio-e-regras-de-negocio.md`. Contrato da fase; a implementação é
o plano 2 da Fase 3. Rotas de nó no prefixo `estrutura/{id}`, o da Fase 2. Leitura liberada a
qualquer perfil autenticado; cada rota de escrita declara os perfis, sempre com `Administrador`.)*

**Escrita**

- `POST /estrutura/{id}/inicios` *(Operador)* — primeira entrada (regra 28). Body:
  `{ setorId, quantidade }`. Exige Roteiro, o primeiro passo em `setorId` e saldo a iniciar; põe o
  Pedido em `EmProducao` se ele estava `Aberto`. **Aceita nó com filhos** (spec da Fase 3D, §2.1):
  iniciar N do pai consome `N × QuantidadePorPai` de cada filho direto que aguarda montagem naquele
  Setor (regra 24), e exige que eles estejam lá (`FilhosInsuficientes`). A resposta é o movimento de
  Início, com `montagemId` preenchido quando houve consumo.
- `POST /estrutura/{id}/terminos` *(Operador)* — terminar. Body: `{ setorId, ordem, quantidade }`; a
  quantidade passa a aguardar coleta no mesmo Setor e passo.
- `POST /estrutura/{id}/terminos-de-conserto` *(Operador)* — terminar o **conserto** de uma Peça (Fase 5A, regra
  35 de `01`; decisão P6 do plano de backend da Fase 5A). Body: `{ setorId, quantidade }`; a quantidade vai de
  `EmConserto` a `ConsertoPronto` no mesmo Setor, sem Roteiro e sem passo — rota própria porque o `TerminoDto`
  carrega `ordem`, que o conserto não tem. 201 com o movimento de `Termino`. Setor inexistente → 404 sem corpo;
  o Setor **inativado** continua valendo (só *mandar* para Setor inativo é recusado, na seção "Aferição,
  expedição e fechamento"); 409 `SaldoInsuficiente` se o Setor não tem tanto em conserto; 409 `PedidoFechado`.
  A pausa do Pedido não recusa.
- `POST /inicios` *(Operador)* — iniciar **vários nós** no mesmo Setor, tudo ou nada (spec
  `docs/superpowers/specs/2026-09-29-filtros-e-lote-design.md`, seção 6). Body:
  `{ setorId, itens: [{ estruturaItemId, quantidade }] }`. Serve à seção "A iniciar aqui" e ao "Iniciar
  o pai" da fila do Setor: o início de um nó com filhos consome os filhos, como em
  `POST /estrutura/{id}/inicios`. A validação é **a mesma** da rota de um nó, porque as duas passam
  pelo mesmo núcleo por item (regra de saldo, de Roteiro, de filhos e de Pedido pausado): o lote não
  tem regra própria, só aplica o item 1, o 2 e assim por diante, cada um descontando do que os
  anteriores já gravaram, numa transação só. Gera as mesmas linhas de livro que a rota individual
  geraria para cada item. 201 com a lista de movimentos, **um por item, na ordem em que vieram**; no
  pai, é o movimento de Início dele (com `montagemId`), o mesmo que a rota individual devolve, e as
  baixas dos filhos ficam no livro.
- `POST /terminos` *(Operador)* — terminar vários nós, tudo ou nada, como `POST /inicios`. Body:
  `{ setorId, itens: [{ estruturaItemId, ordem?, quantidade, conserto? }] }`; cada quantidade passa a aguardar
  coleta no mesmo Setor e passo. 201 com um movimento de Término por item, na ordem dos itens. **Desde a Fase 5A
  o mesmo lote termina também o conserto** (decisão P6 do plano de backend; pedido do usuário de 2026-10-20): um
  item com `conserto: true` vem **sem `ordem`** e termina `EmConserto` → `ConsertoPronto` no Setor do lote, como
  `POST /estrutura/{id}/terminos-de-conserto`; um item sem `conserto` (o padrão, `false`) exige `ordem`. Itens
  das duas espécies se misturam, tudo ou nada. A forma de **todos** os itens é conferida antes de gravar o
  primeiro: item de conserto **com** `ordem`, ou item normal **sem** `ordem`, é 400 `OrigemInvalida` com a frase
  nomeando a Peça (um 400 não passa por um 409 anterior); item de nó inexistente fica com o 404 do núcleo.
- **Lote — recusa na entrada** (`POST /inicios` e `POST /terminos`), antes de abrir a transação e nesta ordem: `itens` ausente ou vazio → 400
  `LoteVazio`; mais de **100** itens (`ApontamentoUseCase.TamanhoMaximoDoLote`, o mesmo teto de página
  de `GET /pedidos`) → 400 `LoteGrandeDemais`; quantidade de algum item fora da regra → 400
  `QuantidadeInvalida`, com a frase da rota individual; o mesmo nó mais de uma vez no Iniciar, ou o
  mesmo par nó + `ordem` no Terminar → 400 `ItemRepetido`, e a `mensagem` diz qual ("O nó 7 aparece
  mais de uma vez no lote." / "O nó 7 no passo 2 aparece mais de uma vez no lote."); por fim, Setor
  inexistente → 404 sem corpo. O repetido do conserto tem chave própria (nó, sem passo): o mesmo nó duas vezes
  como conserto é 400 `ItemRepetido` ("O nó 7 aparece mais de uma vez no lote como conserto."), e o mesmo nó
  como conserto e como passo normal não é repetido.
- **Lote — a primeira recusa de negócio aborta tudo** (`POST /inicios` e `POST /terminos`). Os itens são avaliados na ordem do corpo; a primeira
  recusa devolve **o código e o status que a rota individual daria** — 409 `SaldoInsuficiente`,
  `SemRoteiro`, `NaoEhOPrimeiroPasso`, `FilhosInsuficientes`, `PedidoPausado`, `PedidoFechado`; 404
  sem corpo para nó inexistente; 400 `QuantidadeInvalida` para o produto por filho que não cabe na
  coluna — e **nada é gravado**: o que os itens anteriores escreveram é desfeito junto com a
  transação. A `mensagem` **nomeia o item** recusado. `SemRoteiro`, `NaoEhOPrimeiroPasso` e
  `SaldoInsuficiente` já trazem o nó na frase da rota individual e passam iguais; toda outra recusa
  do núcleo ganha o prefixo "«nome do nó»: " (a descrição da regra 19), como `Calço: O Pedido
  PED-01 está pausado.`. O `ConflitoDeConcorrencia` continua com a frase genérica, porque é do lote
  inteiro.
- **Lote — perfis e travas** (`POST /inicios` e `POST /terminos`). Os mesmos das rotas de um nó (`Operador` e `Administrador`). Antes do primeiro
  item o lote trava, na ordem fixa da spec da Fase 3 (seção 8.1): no Iniciar, os itens e os filhos
  de cada um, em ordem crescente de Id, e depois os Pedidos deles; no Terminar, só os itens, e nenhum
  Pedido, como a rota de um nó — exceto, desde a Fase 5A, os Pedidos das Peças dos itens de **conserto**, que o
  lote trava depois dos nós e cujo fechamento recalcula uma vez, no fim.
- `POST /entregas` *(Movimentador)* — entrega uma lista, tudo ou nada. Body:
  `{ itens: [{ estruturaItemId, origem: { posicao, setorId, ordem }, quantidade }] }`.
  **O destino é sempre calculado** (spec da Fase 3D, §2.2): o próximo passo, o local de expedição
  para Peça no fim do Roteiro, ou, para Item no último passo, o **primeiro passo do Roteiro do pai**
  (regra 29). `destinoSetorId` **não se manda**: o campo sobrevive no contrato só para ser recusado
  — preenchido, dá 400 `DestinoIndevido`, mesmo que aponte o Setor certo. Redirecionar o que aguarda
  montagem fora do primeiro passo do pai é uma entrega com origem `AguardandoMontagem`, e leva ao
  primeiro passo de agora; se já está nele, 409 `RedirecionamentoSemEfeito`.
  **Conserto (Fase 5A, regra 35).** A origem também pode ser `AguardandoConserto` ou `ConsertoPronto`, com
  `setorId` e **sem** `ordem`: `AguardandoConserto` leva a Peça a `EmConserto` no **mesmo** Setor, e
  `ConsertoPronto` a traz de volta ao local de expedição (`NaExpedicao`). Sem escolha, como nas outras origens:
  `destinoSetorId` mandado é 400 `DestinoIndevido`. Toda entrega que toca o fim do caminho (a ida e a volta
  do conserto, e a chegada da Peça ao local de expedição) recalcula o status e o fechamento do Pedido na mesma
  transação.
  **Kit (Fase 3B, regra 25).** A regra vale para a entrega que vai à `AguardandoMontagem` de um pai de
  Agrupamento `Kit` cujo primeiro passo é num Setor com `UtilizaKit`: ela só entra em conjunto completo.
  Há três causas de 400 `ConjuntoIncompleto` — a lista não traz todos os filhos diretos do pai; a
  quantidade de algum filho não fecha um número inteiro de conjuntos (menos de 1, ou fração); ou os
  filhos não dão o mesmo número de conjuntos — e uma de 409 `AlemDoQueOPaiPrecisa`, quando os
  conjuntos passam do que o pai ainda precisa receber (o teto: a quantidade do pai, menos o já
  montado, menos os conjuntos que já aguardam). As duas levam `mensagem`, e nada é gravado. **Três casos
  ficam de fora e seguem como antes:** o pai de Agrupamento `Avulso`; o pai cujo primeiro passo é num
  Setor sem `UtilizaKit`; e o filho que passa pela Solda no próprio Roteiro, cuja entrega para o
  próximo passo entra em `NoSetor` e não é conjunto, mesmo que o Setor tenha `UtilizaKit`.
- `POST /movimentacoes/{id}/estorno` *(Operador, Movimentador, Qualidade, PCP)* e
  `POST /montagens/{id}/estorno` *(Operador, PCP)* — desfazem um registro com o movimento inverso,
  enquanto a quantidade não tiver andado. Estornar uma montagem desfaz também o Início do pai que
  ela gravou (Fase 3D), desde que o pai ainda esteja onde o início o pôs; o Início de um pai que
  consumiu filhos não se estorna por `/movimentacoes/{id}/estorno` (`EstornoImpossivel`). **Desde a Fase 5A (C17)
  essa rota também recusa, com 409 `EstornoImpossivel`, a linha que pertence a uma contagem, a uma liberação ou
  a uma remessa**: cada um desses registros se estorna **inteiro**, pela rota dele (seção "Aferição, expedição e
  fechamento"), e a frase da recusa diz qual. O `Conserto` não tem agrupador e se estorna por aqui, pela
  Qualidade que o mandou; estornar movimento que toca o fim do caminho recalcula o fechamento do Pedido. Só o
  autor, ou PCP ou Administrador (403 para os demais, decidido no caso de uso). As duas rotas declaram os mesmos perfis no `[Authorize]` — Operador,
  Movimentador, Qualidade e PCP —, porque vivem no mesmo controller; na de montagem, o Movimentador e a
  Qualidade, que nunca são autores de uma, recebem o 403 do caso de uso.
- `PUT /estrutura/{id}/roteiro` *(PCP)* — troca os passos do Roteiro do nó. Body:
  `{ passos: [setorId, …] }`, em ordem. Passo já alcançado não muda.
- `POST /pedidos/{id}/pausas` *(PCP, Gestão)* — pausa o Pedido (regra 31; spec da Fase 3D, §2.5).
  Body: `{ motivo? }` — opcional, aparado, no máximo 200 caracteres (`MotivoLongoDemais`; texto em
  branco vira `null`). 201 com a pausa:
  `{ id, pedidoId, pausadoEm, pausadoPorUsuarioId, pausadoPorNome, motivo, retomadoEm, retomadoPorUsuarioId, retomadoPorNome }`.
  409 `PedidoJaPausado` se já há pausa aberta; 409 `PedidoFechado` se o Pedido está `Concluido` ou
  `Cancelado`. A pausa recusa só o Iniciar (409 `PedidoPausado` em `POST /estrutura/{id}/inicios`,
  também para nó com filhos); terminar, entregar e estornar continuam valendo.
- `POST /pedidos/{id}/retomada` *(PCP, Gestão)* — sem corpo; fecha a pausa aberta e responde 200 com
  a mesma forma, agora com `retomadoEm`, `retomadoPorUsuarioId` e `retomadoPorNome`. 409
  `PedidoNaoPausado` se não há pausa aberta. Retomar um Pedido que fechou com a pausa aberta é
  permitido: só fecha o intervalo.

**Leitura**

- `GET /setores/{id}/fila` — a iniciar aqui, em trabalho, aguardando coleta, aguardando montagem
  (por pai, com "Dá para iniciar N; falta iniciar X") e sobra. "A iniciar aqui" **não lista nó com
  filhos** (Fase 3D): o pai tem um lugar só, o grupo de montagem, que ganha `iniciaAqui` (este Setor
  é o primeiro passo do pai) e `primeiroPassoDoPai` (`{ id, nome }`, `null` se o pai não tem
  Roteiro). A resposta ganha `setorAtividade` (spec da Fase 3D, §2.3): a `atividade` do Setor da
  fila, que a tela usa para nomear os botões "Iniciar montagem"/"Terminar montagem" — `null` quando
  o Setor não tem uma, e os botões ficam só "Iniciar"/"Terminar". As linhas de "em trabalho",
  "aguardando coleta" e "sobra" trazem `estornaveis` (spec da Fase 3D, §2.4): os registros por trás
  da linha que ainda dá para estornar — `{ tipo, id, quantidade, usuarioId, usuarioNome, dataHora }`,
  do mais recente ao mais antigo. `tipo` é `Inicio` ou `Termino` (estornam-se por
  `POST /movimentacoes/{id}/estorno`) ou `Montagem` (o início de um pai, que consumiu os filhos —
  estorna-se por `POST /montagens/{id}/estorno`). A lista é filtrada por quem lê (o autor vê os
  seus; PCP e Administrador, todos) e cortada pelo saldo da posição (só entra o registro cuja
  quantidade ainda cabe no que está ali). Onde a mesma posição de coleta aparece em duas seções
  (tarefa e sobra do último passo), os `Termino` vão só para "aguardando coleta"; a "sobra" os
  recebe apenas quando não há tarefa (desvio D4 do plano da Fase 3D). Em "a iniciar" o campo vem
  sempre vazio; "aguardando montagem" não o tem. Todo nó resumido (`no`, `pai`, `filhos`) ganha
  `pausa`: `null`, ou `{ desde, porUsuarioNome, motivo }` quando o Pedido dele está pausado (regra
  31). As linhas de **todas** as seções vêm pela `dataEntrega` do Pedido do nó (a mais próxima primeiro),
  com o `Id` do nó desempatando (o pai, na montagem, pelo Pedido dele); a sobra desempata depois por nó e passo,
  como antes. A data não vai nas linhas desta resposta: o servidor só ordena. Em "a iniciar", o que é de Pedido pausado vem
  **depois** do resto, para a tela agrupá-lo em "Pausados"; dentro de cada grupo vale o prazo. Todo nó resumido ganha também, para os
  filtros da tela, `pedidoCliente` (o cliente do Pedido do nó, ao lado de `pedidoNumero`) e
  `materiais`: `{ id, codigo, descricao }[]`, os Materiais **do próprio nó** (`EstruturaMaterial`,
  não os do catálogo do Componente), por código; lista vazia — nunca nula — quando o nó não tem
  nenhum, como o Item ad-hoc. A fila e as Tarefas **não têm parâmetro de filtro**: chegam inteiras e
  a tela filtra no cliente, por Material e por Pedido. Todo nó resumido ganha ainda `agrupamentoTipo`
  (`Kit` ou `Avulso`, o tipo do Agrupamento do nó), e o grupo de `aguardandoMontagem` ganha
  `conjuntoCompleto` (Fase 3B): `true` quando o pai recebe os filhos só em conjunto completo (regra
  25), e a tela oferece levar o Kit inteiro em vez de filho a filho. Na Fase 4 (D12, D15) a **linha**
  de "a iniciar" e o grupo de `aguardandoMontagem` ganham `material`: `{ completos, total }` ou `null`.
  Só vem preenchido no nó que **inicia naquele Setor** — na linha de "a iniciar", e no grupo de montagem
  apenas quando `iniciaAqui` é verdadeiro, com o resumo do **pai** —, e só quando o nó tem material do
  almoxarifado no planejado; fora disso é `null`. `total` é o número de materiais do almoxarifado no
  planejado do nó e `completos` os que estão sem pendência: conta **materiais, não quantidades**. O resumo
  é informação: o início não é bloqueado por ele (regra 5). O campo está na linha e no grupo, e **não** no
  nó resumido, porque "inicia aqui" depende do Setor da fila (decisão P4 do plano de backend da Fase 4).
  Na Fase 5A a resposta ganha, **no fim**, `conserto`: `{ no, posicao, quantidade, estornaveis }[]`, as Peças em
  conserto **neste Setor** — `posicao` é `EmConserto` (o operador termina) ou `ConsertoPronto` (espera o
  Movimentador levar ao local de expedição), sem `ordem`, porque o conserto não tem passo; `estornaveis` no
  mesmo formato das outras linhas. `AguardandoConserto` **não** aparece aqui: espera o Movimentador, e está
  nas Tarefas.
- `GET /tarefas` — `{ grupos, kitsMontaveis, kitsIncompletos, consertos }` (Fase 3B, com `consertos` na Fase
  5A; antes era só a lista de grupos). `grupos`: os Itens prontos (cada nó com `pausa`, `pedidoCliente` e `materiais`, como na
  fila), com destino calculado, agrupados pelo Setor de origem (os grupos em ordem de Setor, e os itens de cada
  um, os Kits e os `consertos` pela `dataEntrega` do Pedido do nó, com o `Id` do nó desempatando); o filho de Kit no último passo, cujo
  pai começa num Setor com `UtilizaKit`, **não** aparece aqui: aparece no cartão do Kit enquanto o
  pai ainda precisa receber conjuntos (teto da regra 25 acima de zero); com o teto em zero, não
  aparece em lugar nenhum das Tarefas. Na
  montagem, `destino.setorId`/`setorNome` são o primeiro passo do pai (sem `ordem`); `destino` não
  traz mais `sugestaoSetorId` nem `setoresPossiveis` (Fase 3D). Pai sem Roteiro: `paiSemRoteiro` e
  `setorId` nulo. `kitsMontaveis` e `kitsIncompletos`: `{ pai, destino, conjuntos, filhos }[]`, em que
  `pai` é o nó resumido, `destino` é `{ id, nome }` do Setor onde o pai começa, `conjuntos` é quantos
  conjuntos completos dá para levar agora (um inteiro, já limitado pelo teto da regra 25; zero nos
  incompletos) e cada filho é `{ no, quantidadePorPai, origem, ordem, pronto, jaNoDestino }`: `origem`
  e `ordem` são o último passo do filho, onde ele aguarda coleta (nulos se ele não tem Roteiro),
  `pronto` é o que aguarda lá e `jaNoDestino` diz que esse passo é no Setor do pai. A quantidade de
  cada filho na entrega é `conjuntos × quantidadePorPai`, e quem a calcula é o front. Cai em
  `kitsMontaveis` o Kit com `conjuntos` de 1 para cima, e em `kitsIncompletos` o de zero; nas duas,
  só o Kit com teto acima de zero e algum filho com `pronto` acima de zero. `consertos` (Fase 5A): a ida e a
  volta do conserto, `{ no, origem, destino, quantidade }[]`, por Setor, nó e posição, com `origem` e `destino`
  no formato de `LocalDto` (`{ posicao, setorId, setorNome, ordem }`). Na **ida**, a `origem` é a posição do
  livro `AguardandoConserto` **com o Setor escolhido**, e o `destino`, `EmConserto` no mesmo Setor; na
  **volta**, a `origem` é `ConsertoPronto` no Setor, e o `destino`, o local de expedição (`NaExpedicao`, sem
  Setor). A `origem` é sempre a posição que a entrega consome, então serve **como está** em `POST /entregas`.
- `GET /tarefas/contagem` — só o número, para o contador do menu. Cada Kit montável conta como uma
  tarefa; os incompletos não contam. Cada ida e cada volta do conserto também conta como uma.
- `GET /agrupamentos/{id}/posicoes` — saldo por posição de todos os nós do Agrupamento, e o total
  montado dos nós com filhos.
- `GET /estrutura/{id}/movimentacoes` — o livro do nó, com autor e estorno. Desde a Fase 5A mostra os tipos
  novos (`Medicao`, `Conserto`, `PedidoDeLiberacao`, `Liberacao`, `Recusa` e `Expedicao`) e as posições novas,
  e todo `MovimentacaoDto` ganha, no fim, `contagemId`, `liberacaoId` e `remessaId` (nulos quando a linha não
  pertence a nenhum registro do fim do caminho). Desde a Fase 5B-1 mostra também o tipo `Perda` e a posição
  `Perdido`, e todo `MovimentacaoDto` ganha, no fim, `perdaId` e `motivoDaBaixa` (`PerdaArmazem`,
  `MortaEmProcesso` ou `Descarte`), preenchidos na linha `Perda` e no `Estorno` dela e nulos nas demais.
- `GET /estrutura/{id}/roteiro` — o Roteiro do nó, com os passos já alcançados marcados.

O formato exato de cada corpo e de cada resposta está na seção "Contrato JSON" do plano 2 da Fase 3
(`docs/superpowers/plans/2026-09-25-fase-3-backend.md`) **e** na seção "Contrato JSON novo" do plano da
Fase 3D (`docs/superpowers/plans/2026-09-28-fase-3d-ajustes-pos-verificacao.md`), que é o que o front
consome. O segundo traz só o que a 3D mudou (`atividade`, `estornaveis`, `pausa`, `iniciaAqui`,
`primeiroPassoDoPai`, o destino calculado e as rotas de pausa); o resto continua no primeiro. Os
campos `pedidoCliente` e `materiais` do nó resumido e as três rotas `GET /pedidos`, `GET /pedidos/resumo` e `GET /pedidos/materiais` estão na
seção "Contrato JSON novo" do plano 1 dos filtros da demanda
(`docs/superpowers/plans/2026-09-29-filtros-plano-1.md`). O corpo e as respostas de `POST /inicios` e
`POST /terminos` estão na seção "Contrato JSON novo" do plano 2 (`docs/superpowers/plans/2026-09-30-filtros-plano-2.md`).
O que a Fase 5A acrescentou ao chão de fábrica — o item `conserto` do `POST /terminos`, a origem do conserto em
`POST /entregas`, o campo `conserto` da fila e o `consertos` das Tarefas — está na seção "Contrato JSON novo" do
plano de backend da Fase 5A (`docs/superpowers/plans/2026-10-20-fase-5a-backend.md`).

**Fase 4:** as rotas de separação de material e de edição dos materiais do nó estão na seção
"Separação de materiais", abaixo. O campo `material` da fila está descrito em `GET /setores/{id}/fila`.

### Contrato de erro da Execução

Formato `{ erro, mensagem }`: `erro` é o código estável, `mensagem` a frase para o operador, com nó,
Setor e números quando ajudam.

| Status | Código | Quando |
|---|---|---|
| 400 | `QuantidadeInvalida` | quantidade ≤ 0 ou fora da coluna (no lote, a de qualquer item, na entrada, com a mesma frase da rota individual; a do produto por filho, já dentro da transação, ganha o prefixo "{nome}: ") |
| 400 | `LoteVazio` | `POST /inicios` ou `POST /terminos` sem `itens`, ou com a lista vazia |
| 400 | `LoteGrandeDemais` | mais de 100 itens no lote (`ApontamentoUseCase.TamanhoMaximoDoLote`) |
| 400 | `ItemRepetido` | o mesmo nó em `POST /inicios`, ou o mesmo nó e passo em `POST /terminos` (ou o mesmo nó duas vezes como `conserto`); a `mensagem` diz qual |
| 400 | `DestinoIndevido` | `destinoSetorId` mandado — o destino da entrega é sempre calculado, também na entrega do conserto |
| 400 | `EntregaVazia` | lista de entrega vazia |
| 400 | `RoteiroInvalido` | Setor inexistente ou inativo entrando no Roteiro |
| 400 | `OrigemInvalida` | origem da entrega fora de `AguardandoColeta`/`AguardandoMontagem`/`AguardandoConserto`/`ConsertoPronto`, ou com Setor e passo que não combinam com a posição; no `POST /terminos`, item de `conserto` **com** `ordem` ou item normal **sem** `ordem` |
| 400 | `MotivoLongoDemais` | motivo da pausa com mais de 200 caracteres (o `[MaxLength]` do corpo já dá 400 antes; o caso de uso repete a guarda) |
| 403 | `Proibido` | estorno de registro alheio sem ser PCP nem Administrador |
| 404 | — | nó, Setor, movimento ou montagem inexistente (no lote, o Setor ou o nó de algum item, se for a primeira recusa) |
| 409 | `SemRoteiro` | iniciar nó sem Roteiro |
| 409 | `NaoEhOPrimeiroPasso` | iniciar num Setor que não é o do primeiro passo |
| 409 | `SaldoInsuficiente` | a origem não tem a quantidade |
| 409 | `FilhosInsuficientes` | algum filho não tem, no Setor, o que N unidades pedem; a `mensagem` nomeia o filho |
| 409 | `RedirecionamentoSemEfeito` | redirecionar para a montagem o que já aguarda no primeiro passo do pai |
| 409 | `PaiSemRoteiro` | entrega para a montagem de pai sem Roteiro |
| 409 | `PassoJaAlcancado` | editar, remover ou inserir antes de passo que já é histórico |
| 409 | `QuantidadeAbaixoDoMovimentado` | reduzir a `Quantidade` do nó (`PUT /estrutura/{id}`) abaixo do que já saiu de "a iniciar" ou, num nó com filhos, do total já montado — mesmo código da seção "Estrutura", listado aqui também porque a spec da Fase 3 (§8.2) o inclui no catálogo de erros da Execução |
| 400 | `ConjuntoIncompleto` | entrega para a montagem de pai de Kit (regra 25, Fase 3B): a lista não traz todos os filhos diretos do pai, a quantidade de algum filho não fecha um número inteiro de conjuntos, ou os filhos não dão o mesmo número de conjuntos |
| 409 | `AlemDoQueOPaiPrecisa` | os conjuntos passam do teto de entrada do pai de Kit: o que ele ainda precisa receber menos os conjuntos à espera, que desde a Fase 5C são os completos mais os em formação (regra 25) |
| 409 | `PaiJaIniciado` | acrescentar filho (`POST /estrutura/{id}/filhos`) a nó que já saiu de "a iniciar", líquido de estorno (Fase 3B, D1; definitivo desde a Fase 5C, D1); mesmo código da seção "Estrutura", listado aqui também por ser contrato da Execução |
| 409 | `PaiComConjuntoAEspera` | acrescentar filho, ou mudar a `quantidadePorPai` de um filho, de pai de Kit que recebe em conjunto e tem algo aguardando montagem em Setor `UtilizaKit` (Fase 5C, C8); mesmo código da seção "Estrutura"; leva `mensagem` |
| 409 | `EstornoImpossivel` | a quantidade já andou; estorno de estorno; baixa de montagem, ou Início de pai que consumiu filhos, estornados sozinhos; estorno de montagem cujo pai já andou; linha de contagem, de liberação ou de remessa estornada sozinha por `POST /movimentacoes/{id}/estorno` (C17, Fase 5A) |
| 409 | `JaEstornado` | o registro já foi estornado |
| 409 | `PedidoFechado` | movimentar nó de Pedido `Concluido` ou `Cancelado`, ou pausá-lo. Desde a Fase 5A vale também para **estrutura** em Pedido `Concluido` (criar Peça, acrescentar filho, editar nó e confirmar o import; C15, seção "Estrutura"). **Não** recusa o estorno de uma remessa de Pedido `Concluido`, que o reabre (C13); o de Pedido `Cancelado`, sim |
| 409 | `PedidoPausado` | iniciar nó (ou pai) de Pedido pausado — só o Iniciar é recusado |
| 409 | `PedidoJaPausado` | pausar Pedido que já tem pausa aberta |
| 409 | `PedidoNaoPausado` | retomar Pedido sem pausa aberta |
| 409 | `ConflitoDeConcorrencia` | outra pessoa registrou no mesmo item ao mesmo tempo |

## Separação de materiais

*(Fase 4, spec `docs/superpowers/specs/2026-10-16-fase-4-separacao-de-materiais-design.md`, seção 5.2, sobre as regras
4, 5 e 34 de `01-dominio-e-regras-de-negocio.md`. Rotas de nó no prefixo `estrutura/{id}`. Leitura liberada a
qualquer perfil autenticado; cada rota de escrita declara os perfis. As decisões P1 a P8 citadas são as do plano
de backend da Fase 4, `docs/superpowers/plans/2026-10-16-fase-4-backend.md`.)*

**Materiais do nó (D8)**

- `GET /estrutura/{id}/materiais` — os materiais do nó com a conta da regra 34. `404` se o nó não existe.
  Responde `MateriaisDoNoDto` (abaixo). A lista traz o material planejado **e** o que saiu do plano mas tem
  separação, que vem com `noPlanejado: false`, `planejado: 0` e `pendencia: 0` (D14). O que saiu do plano só
  vem **enquanto o separado líquido for maior que zero**: com toda separação estornada ele sai da lista, e as
  linhas continuam no `GET /estrutura/{id}/separacoes` (decisão do usuário na conferência da Fase 4,
  2026-10-19). O material do planejado vem sempre, mesmo com separado zero. O `PUT` devolve a lista pela mesma
  regra.
- `PUT /estrutura/{id}/materiais` *(PCP, Administrador)* — **substitui a lista inteira**, no molde do
  `PUT /estrutura/{id}/roteiro`; `[]` limpa o planejado. Body: `{ linhas: [{ materialId, quantidade }] }`;
  corpo sem `linhas` é recusado antes do caso de uso, no formato de binding do ASP.NET (o mesmo da seção
  "Contrato de erro dos cadastros"), para `{}` não ser lido como `[]`. Responde **200** com o mesmo
  `MateriaisDoNoDto` do `GET`, já relido. Material repetido, inexistente ou inativo e quantidade fora da
  regra são **400**; nó inexistente, **404**. O inativo só é recusado se **não** estiver no planejado atual
  do nó: o que já está nele é aceito (emenda de 2026-10-20), porque o `PUT` reenvia a lista inteira. É a
  diferença para os materiais da receita padrão, que continuam recusando o inativo. A ordem
  é nó (404) → quantidade → repetido → material existente e ativo (ou já planejado), e nada é gravado se
  alguma falhar. Tirar
  do plano um material que já tem separação é permitido (D14); editar o planejado é livre a qualquer
  momento.

**Separação (regra 34)**

- `POST /estrutura/{id}/separacoes` *(Separador, Administrador)* — registra o que o Separador levou.
  Body: `{ linhas: [{ materialId, quantidade }] }`, **tudo ou nada** numa escrita só, sem a transação da Execução (o lote
  `POST /separacoes`, abaixo, faz o mesmo). **201** com
  `ResultadoDaSeparacaoDto`: as linhas gravadas e o resumo novo de cada material tocado — o item que passou
  do planejado volta com `acimaDoPlanejado: true` (D9: a tela já avisou antes do envio, e o sistema
  aceita). O material que fica num Setor é aceito se estiver no planejado (D16). A ordem das validações é
  a da decisão P8: nó inexistente (404) → lista vazia (400 `SeparacaoVazia`) → quantidade (400
  `QuantidadeInvalida`) → material repetido (400 `MaterialRepetido`) → material fora do planejado (409
  `MaterialForaDoPlanejado`). **A pausa do Pedido não recusa a separação** (regra 31: ela recusa só o
  início).
- `POST /separacoes` *(Separador, Administrador)* — separar em vários nós de uma vez, **tudo ou nada** (a tela
  "Separação" em lote; decisão do usuário na conferência da Fase 4, 2026-10-19). Body:
  `{ nos: [{ estruturaItemId, linhas: [{ materialId, quantidade }] }] }`. Antes de olhar os nós, as recusas de
  entrada do lote da Execução, nesta ordem: `nos` vazia ou ausente (400 `LoteVazio`), mais nós que o teto do
  lote da Execução (400 `LoteGrandeDemais`) e nó repetido no corpo (400 `ItemRepetido`). Depois cada nó, na
  ordem do corpo, pelas **mesmas regras e na mesma ordem** do `POST /estrutura/{id}/separacoes` (o mesmo
  núcleo), parando no primeiro recusado; a recusa leva o nome do nó na frente da frase (`"{nome}: {frase}"`),
  salvo o 404, que continua sem corpo, e o 409 `MaterialForaDoPlanejado`, cuja frase já nomeia o nó. Como a
  rota de um nó, sem a transação da Execução (decisão P1): valida todos os nós e grava as linhas de todos numa
  escrita só. **201** com uma entrada por nó, na ordem do corpo: o `estruturaItemId` e o mesmo conteúdo do
  `ResultadoDaSeparacaoDto`.
- `GET /estrutura/{id}/separacoes` — o histórico do nó, mais recente primeiro (`dataHora` e, no empate, `id`
  decrescente), com as separações e os estornos. `estornavel` é **calculado para quem pede**, como os
  `estornaveis` da Fila: é verdadeiro só na linha `Separacao` ainda sem estorno e que o leitor pode
  estornar (o autor, ou qualquer autor para o PCP e o Administrador). `404` se o nó não existe.
- `POST /separacoes/{id}/estorno` *(Separador, PCP, Administrador)* — sem corpo; grava o inverso da linha
  inteira, apontando-a. **201** com o `SeparacaoDto` do estorno (`estornavel: false`). O `[Authorize]`
  deixa passar o Separador, que só estorna a que **ele** registrou: de outro autor, **403** `Proibido` com
  corpo, decidido no caso de uso (o PCP e o Administrador estornam qualquer uma). A ordem é a da decisão
  P8: linha inexistente (404) → não é o autor nem PCP/Administrador (403 `Proibido`) → a linha é um estorno
  (409 `EstornoDeEstorno`) → já estornada (409 `JaEstornada`). Dois estornos simultâneos da mesma linha dão
  um **201** e um **409** `JaEstornada`, nunca 500: o índice único `UX_MaterialSeparacao_EstornoDe` fecha a
  corrida (decisão P1). Estornar não olha o planejado: a separação de um material que saiu do plano continua
  estornável.

**A lista do Separador (D11)**

- `GET /separacoes/pendencias` — todo nó com pendência maior que zero em material do almoxarifado, de
  Pedido **aberto** (status diferente de `Concluido` e de `Cancelado`). O nó entra desde que existe, e o
  Pedido pausado continua na lista, com a `pausa`. Um nó sem Roteiro aparece, com `destino: null`. Ordem:
  `dataEntrega` do Pedido, depois `pedido.id`, depois `no.id`. Chega **inteira** e a tela filtra no
  cliente (setor de destino, Pedido, Material), como a Fila e as Tarefas. O material que fica num Setor, o
  que está acima do planejado ou fora dele e o nó sem pendência não entram.

### Contrato JSON

camelCase, como o resto da API. Decimais como número. `dataHora` em ISO 8601 com offset `-03:00`;
`dataEntrega` como `"yyyy-MM-dd"`.

```jsonc
// GET e PUT /estrutura/{id}/materiais  (MateriaisDoNoDto); materiais por código
{ "estruturaItemId": 42,
  "materiais": [
    { "materialId": 7, "codigo": "PAR-M8", "descricao": "Parafuso M8", "unidadeMedida": "UN",
      "ficaEm": null,                         // ou { "setorId": 1, "nome": "Corte a Laser" }
      "planejado": 10, "separado": 8, "pendencia": 2,
      "noPlanejado": true, "acimaDoPlanejado": false } ] }
// PUT /estrutura/{id}/materiais  (corpo)  e  POST /estrutura/{id}/separacoes  (corpo)
{ "linhas": [ { "materialId": 7, "quantidade": 2 } ] }

// POST /estrutura/{id}/separacoes  → 201  (ResultadoDaSeparacaoDto)
{ "separacoes": [ /* SeparacaoDto, estornavel: true */ ],
  "materiais":  [ /* item de MateriaisDoNoDto, só os materiais tocados */ ] }

// POST /separacoes  (corpo)
{ "nos": [ { "estruturaItemId": 42, "linhas": [ { "materialId": 7, "quantidade": 2 } ] } ] }
// POST /separacoes  → 201  (uma entrada por nó, na ordem do corpo)
[ { "estruturaItemId": 42, "separacoes": [ /* SeparacaoDto */ ], "materiais": [ /* só os tocados */ ] } ]

// SeparacaoDto  (GET /estrutura/{id}/separacoes devolve a lista; POST /separacoes/{id}/estorno devolve um)
{ "id": 91, "tipo": "Separacao",              // ou "Estorno"
  "materialId": 7, "materialCodigo": "PAR-M8", "materialDescricao": "Parafuso M8", "unidadeMedida": "UN",
  "quantidade": 2,                            // sempre positiva; o Estorno subtrai pelo tipo
  "dataHora": "2026-10-16T09:12:00-03:00", "usuarioId": 15, "usuarioNome": "Separador",
  "estornoDeId": null,                        // só no Estorno: o id da linha que ele desfaz
  "estornavel": true }

// GET /separacoes/pendencias  (PendenciaDeSeparacaoDto[])
[ { "no": { "id": 42, "descricao": "Quadro soldado", "codigoDoComponente": "QD-01",
            "agrupamentoId": 3, "agrupamentoCodigo": "AG-01" },
    "pedido": { "id": 5, "numero": "PED-77", "cliente": "Cliente X", "dataEntrega": "2026-10-20",
                "atrasado": false,
                "pausa": null },              // ou { desde, porUsuarioNome, motivo }, como na Fila
    "destino": { "setorId": 3, "nome": "Solda" },   // null = nó sem Roteiro
    "materiais": [ { "materialId": 7, "codigo": "PAR-M8", "descricao": "Parafuso M8", "unidadeMedida": "UN",
                     "planejado": 10, "separado": 8, "pendencia": 2 } ] } ]
```

Regras do contrato que o formato não diz sozinho:

- **`pendencia`** só é maior que zero no material que **fica no almoxarifado** (`ficaEm: null`) **e está no
  planejado**. Em material de Setor, ou fora do planejado, é sempre `0`.
- **`acimaDoPlanejado`** é verdadeiro só no material que **está no planejado** com `separado` maior que
  `planejado`. O material que saiu do plano tem `noPlanejado: false` e `acimaDoPlanejado: false`, ainda que
  tenha separado (a tela o mostra como "fora do planejado"). O campo vai em todo item de material do nó, não só
  na resposta do `POST` (decisão P5).
- **`destino`** da lista do Separador é o Setor do **primeiro passo** do Roteiro do nó (regra 5): `{ setorId,
  nome }`, ou `null` para nó sem Roteiro. É o `SetorDeDestinoDto`, que usa `setorId` como o `ficaEm`.
- **`atrasado`** é decidido no servidor, com a regra 33, como em `GET /pedidos`.

### Contrato de erro da Separação

Formato `{ erro, mensagem }` do "Contrato de erro da Execução": `erro` é o código estável, `mensagem` a frase
para o operador. As mensagens de `MaterialForaDoPlanejado`, `JaEstornada` e `EstornoDeEstorno` **nomeiam o
material** ("PAR-M8 (Parafuso M8)") **e o nó** ("do nó Quadro soldado"), pelo nome da regra 19: a descrição
própria do nó e, sem ela, o rótulo do Componente (a descrição dele), o mesmo que a tela mostra. O `404` vai sem corpo. O `403` do `[Authorize(Roles)]` também vai sem corpo; o `403` `Proibido`
com corpo é o do caso de uso, no estorno. No `POST /separacoes`, a recusa de um nó vem com o código e o status
da rota de um nó, e a frase com o nome do nó na frente ("Quadro soldado: …", o mesmo nome da regra 19), salvo `MaterialForaDoPlanejado`, que já o nomeia.

| Status | Código | Quando |
|---|---|---|
| 400 | `QuantidadeInvalida` | quantidade ≤ 0 ou fora da coluna (`DECIMAL(18,4)`) em alguma linha do `POST /estrutura/{id}/separacoes` ou do `PUT /estrutura/{id}/materiais`; é o código da Execução, reusado |
| 400 | `SeparacaoVazia` | `POST /estrutura/{id}/separacoes` com `linhas` vazia (sem a chave, é o erro de binding do ASP.NET) |
| 400 | `MaterialRepetido` | o mesmo material duas vezes no corpo, no `POST` de separação ou no `PUT` de materiais |
| 400 | `LoteVazio` | `POST /separacoes` com `nos` vazia ou ausente ("Marque pelo menos um item."); é o código do lote da Execução, reusado |
| 400 | `LoteGrandeDemais` | `POST /separacoes` com mais nós que o teto do lote da Execução; código reusado |
| 400 | `ItemRepetido` | `POST /separacoes` com o mesmo nó duas vezes; código reusado |
| 400 | `MaterialInvalido` | `PUT /estrutura/{id}/materiais` com material inexistente, ou inativo que **não** está no planejado atual do nó (o inativo que já está nele é aceito); a `mensagem` o nomeia |
| 400 | `SetorDeEstoqueInvalido` | `POST /materiais` ou `PUT /materiais/{id}` com Setor inexistente ou inativo em `setorDeEstoqueId`; o `PUT` aceita o Setor que o Material já tem. **Sem `mensagem`**: é o formato `{ erro }` dos cadastros |
| 403 | `Proibido` | `POST /separacoes/{id}/estorno` de linha de outro autor, por quem não é PCP nem Administrador; é o código da Execução, reusado |
| 404 | — | nó ou linha de separação inexistente |
| 409 | `MaterialForaDoPlanejado` | `POST /estrutura/{id}/separacoes` com material que não está no planejado do nó (D9); a `mensagem` o nomeia e manda o PCP acrescentá-lo nos materiais do nó |
| 409 | `JaEstornada` | a linha já tem estorno, inclusive na corrida de dois estornos simultâneos |
| 409 | `EstornoDeEstorno` | tentar estornar uma linha que já é um estorno |
| 409 | `NoComSeparacao` | `DELETE /estrutura/{id}` de nó com linha de separação na subárvore (ver "Contrato de erro da Estrutura") |

## Aferição, expedição e fechamento

*(Fase 5A, spec `docs/superpowers/specs/2026-10-20-fase-5a-afericao-expedicao-e-fechamento-design.md`, seção 5,
sobre as regras 10, 11, 13, 16 e 35 a 37 de `01-dominio-e-regras-de-negocio.md`. Substitui as seções "Expedição" e
"Dimensional" deste rascunho, que descreviam as rotas `/pecas/{estruturaItemId}/...` do modelo antigo
(`Expedicao` por Peça, com `responsavel` digitado, e `RelatorioDimensionalAvaliacao` por remessa): nenhuma
delas foi implementada. O contrato JSON é o da seção "Contrato JSON novo" do plano de backend da Fase 5A,
`docs/superpowers/plans/2026-10-20-fase-5a-backend.md`, e as decisões P1 a P10 citadas são as dele. Rotas de Peça
no prefixo `estrutura/{id}`, em que `{id}` é o da **Peça** (um Item é 400 `NaoEhPeca`); a resposta da Gestão e os
estornos, em rotas de topo, pelo id do **registro**. Leitura liberada a qualquer perfil autenticado; cada rota de
escrita declara os perfis, sempre com `Administrador`, e **todas respondem 201**. Um controller por conjunto
de perfis (P7).)*

**Escrita da Qualidade** *(Qualidade, Administrador)*

- `POST /estrutura/{id}/afericoes` — registra a aferição da Peça (regra 10). Body: `{ resultado }`, com
  `resultado` `Conforme` ou `NaoConforme`. 201 com a `AfericaoDto`. Só a Peça que exige relatório e **não** tem
  aferição válida.
- `POST /estrutura/{id}/contagens` — registra a contagem unidade a unidade (regra 11). Body: `{ conformes,
  naoConformes }`, tudo ou nada; um dos dois pode ser zero, os dois não. Só com aferição válida **não conforme**, e
  até a quantidade que está em `NaExpedicao`. 201 com a `ContagemDto`.
- `POST /estrutura/{id}/consertos` — manda unidades `NaoConforme` para conserto (regra 35). Body: `{ setorId,
  quantidade }`; o Setor é qualquer um **ativo**, inclusive o Expedição (C19). 201 com o `MovimentacaoDto` do
  `Conserto`. O Setor só é conferido aqui (decisão P10): inativado depois, a peça lá dentro continua andando.
- `POST /estrutura/{id}/pedidos-de-liberacao` — pede à Gestão a liberação de unidades `NaoConforme` (regra 36).
  Body: `{ quantidade, justificativa }`; a justificativa é obrigatória, aparada, até 500 caracteres. 201 com a
  `LiberacaoDto` (`tipo` `Pedido`). No máximo um pedido em aberto por Peça (C18).
- `POST /remessas` — expede uma Peça ou um **lote** de Peças numa remessa só, **tudo ou nada** (regra 16; C8 e C9).
  Body: `{ itens: [{ estruturaItemId, quantidade }] }`. A remessa escolhe de onde tira (C10), e **nenhuma
  situação da aferição a recusa** (regra 37): o 201 traz a remessa e os `avisos`, calculados aqui e não
  confirmados antes (decisão P5). Peça repetida no lote é recusada, em vez de somada.

**Escrita da Gestão** *(Gestão, Administrador)*

- `POST /liberacoes/{id}/resposta` — responde ao pedido de liberação `{id}` (o id do **pedido**; o de uma resposta
  é 404). Body: `{ quantidadeLiberada, observacao? }`, de zero (a recusa) até a quantidade pedida; a observação é
  opcional, aparada, até 500 caracteres. 201 com a `LiberacaoDto` da **resposta** (`tipo` `Resposta`,
  `pedidoDeLiberacaoId` apontando o pedido).

**Estornos** *(Qualidade, Gestão, PCP, Administrador no `[Authorize]`; o caso de uso exige o autor, o PCP ou o
Administrador, e devolve 403 `Proibido` **com corpo** para os demais, como o estorno da Execução)*

Cada registro composto se estorna **inteiro**, numa transação (C17). Todos respondem 201.

- `POST /remessas/{id}/estorno` — as linhas `Estorno` da remessa, `MovimentacaoDto[]`. Reabre o que a remessa
  concluiu (C13), inclusive o Pedido.
- `POST /afericoes/{id}/estorno` — a `AfericaoDto` da aferição **original**, agora com `estornada: true`. A
  aferição não conforme só se estorna sem contagem válida na Peça.
- `POST /contagens/{id}/estorno` — as linhas `Estorno` das linhas `Medicao` dela (uma por resultado diferente de zero, até duas), `MovimentacaoDto[]`.
- `POST /liberacoes/{id}/estorno` — as linhas `Estorno` do **pedido** ou da **resposta** (`{id}` é o do registro),
  `MovimentacaoDto[]`. O pedido com resposta válida só se estorna depois dela, e a resposta só quando a Peça não
  tem outro pedido em aberto (C18).
- O `Conserto` se estorna por `POST /movimentacoes/{id}/estorno`, na seção "Execução / Rastreamento", que
  **recusa** as linhas de contagem, de liberação e de remessa (C17).

**No chão de fábrica** *(rotas da Execução, ampliadas; ver a seção "Execução / Rastreamento")*

- `POST /estrutura/{id}/terminos-de-conserto` e o item `conserto` de `POST /terminos` *(Operador, Administrador)*
  — terminar o conserto, `EmConserto` → `ConsertoPronto` (decisão P6).
- `POST /entregas` *(Movimentador, Administrador)* — origens `AguardandoConserto` (a ida) e `ConsertoPronto` (a
  volta).

**Leitura**

- `GET /expedicao` — a lista da Qualidade, `ExpedicaoDto`: os Pedidos **não encerrados** (nem `Concluido` nem
  `Cancelado`) com Peça que tenha quantidade em alguma das cinco posições do local de expedição ou em conserto,
  por `dataEntrega` (desempate: Pedido e Peça por `id`). Chega **inteira**, e a tela filtra no cliente. O Pedido
  pausado continua nela, com a `pausa` (a pausa recusa só o início, regra 31). Peça toda expedida sai dela.
- `GET /estrutura/{id}/expedicao` — o histórico da Peça, `RegistroDaExpedicaoDto[]`, do mais recente ao mais antigo
  (`dataHora` e, no empate, `id` decrescente). 404 se o nó não existe.
- `GET /liberacoes/pendentes` — os pedidos de liberação que a Gestão ainda não respondeu, do mais antigo ao mais
  novo, `LiberacaoPendenteDto[]`. Só de Pedidos não encerrados.
- `GET /remessas/recentes` — as remessas dos **últimos 30 dias** (decisão P9, contados do instante da consulta),
  da mais recente à mais antiga, `RemessaDto[]`, com as linhas de cada uma. É onde a remessa se estorna (C20).

### Contrato JSON

camelCase, como o resto da API. Decimais como número. `dataHora` em ISO 8601 com offset `-03:00`; `dataEntrega`
como `"yyyy-MM-dd"`. O formato é o do plano de backend da Fase 5A; aqui, o que a implementação fixou.

```jsonc
// POST /estrutura/{id}/afericoes  → 201 AfericaoDto
{ "resultado": "Conforme" }                          // ou "NaoConforme"
// AfericaoDto  (também POST /afericoes/{id}/estorno, com estornada: true)
{ "id": 4, "resultado": "NaoConforme", "dataHora": "…", "usuarioId": 20, "usuarioNome": "Qualidade",
  "estornada": false, "estornavel": true }

// POST /estrutura/{id}/contagens  → 201 ContagemDto
{ "conformes": 4, "naoConformes": 2 }
// ContagemDto
{ "id": 7, "conformes": 4, "naoConformes": 2, "dataHora": "…", "usuarioId": 20, "usuarioNome": "Qualidade",
  "estornada": false, "estornavel": true }

// POST /estrutura/{id}/consertos  → 201 MovimentacaoDto (tipo "Conserto", de NaoConforme a AguardandoConserto)
{ "setorId": 2, "quantidade": 1 }

// POST /estrutura/{id}/pedidos-de-liberacao  → 201 LiberacaoDto (tipo "Pedido")
{ "quantidade": 2, "justificativa": "Aba da dobra 1,5 mm fora; o cliente não usa." }
// POST /liberacoes/{id}/resposta  → 201 LiberacaoDto (tipo "Resposta")
{ "quantidadeLiberada": 2, "observacao": null }       // 0 = recusa total
// LiberacaoDto
{ "id": 9, "tipo": "Pedido", "pedidoDeLiberacaoId": null, "estruturaItemId": 42, "quantidade": 2,
  "texto": "…", "dataHora": "…", "usuarioId": 20, "usuarioNome": "Qualidade", "estornada": false, "estornavel": true }
//   Pedido: quantidade = a pedida, texto = a justificativa.
//   Resposta: pedidoDeLiberacaoId = o pedido, quantidade = a liberada, texto = a observação (ou null).

// GET /liberacoes/pendentes  → LiberacaoPendenteDto[]  (mais antigo primeiro)
[ { "id": 9, "quantidade": 2, "justificativa": "…", "dataHora": "…", "usuarioNome": "Qualidade",
    "peca": { "id": 42, "descricao": "Chapa dobrada 3 mm", "codigoDoComponente": "CHP-220" },
    "pedido": { "id": 5, "numero": "PED-2041", "cliente": "…", "dataEntrega": "2026-10-22", "atrasado": true } } ]

// POST /remessas  → 201 ResultadoDaRemessaDto
{ "itens": [ { "estruturaItemId": 42, "quantidade": 9 } ] }
// ResultadoDaRemessaDto
{ "remessa": { /* RemessaDto */ },
  "avisos": [ { "pecaId": 42, "tipo": "NaoConformeSemLiberacao", "quantidade": 2 } ] }   // ou "SemAfericao" | "SemMedicao"
// RemessaDto  (GET /remessas/recentes devolve a lista, mais recente primeiro)
{ "id": 3, "dataHora": "…", "usuarioId": 20, "usuarioNome": "Qualidade", "estornada": false, "estornavel": true,
  "linhas": [ { "pecaId": 42, "pecaDescricao": "Chapa dobrada 3 mm", "codigoDoComponente": "CHP-220",
                "pedidoId": 5, "pedidoNumero": "PED-2041", "pedidoConcluido": false,   // o status de AGORA
                "origem": "Conforme", "quantidade": 7 } ] }

// GET /expedicao  → ExpedicaoDto
{ "pedidos": [ { "id": 5, "numero": "PED-2041", "cliente": "…", "dataEntrega": "2026-10-22", "atrasado": true,
    "pausa": null,                                   // ou { desde, porUsuarioNome, motivo }, como na Fila
    "pecas": [ { "id": 42, "descricao": "Chapa dobrada 3 mm", "codigoDoComponente": "CHP-220",
        "agrupamentoId": 3, "agrupamentoCodigo": "AG-01", "quantidade": 10, "requerRelatorioDimensional": true,
        "situacao": "NaoConforme",                   // SemRelatorio | Pendente | Conforme | NaoConforme
        "afericao": { /* AfericaoDto */ },            // a válida, ou null
        "posicoes": { "naExpedicao": 0, "conforme": 7, "naoConforme": 2, "aguardandoLiberacao": 0, "liberada": 0,
                      "emConserto": 1, "expedido": 0 },
        "consertos": [ { "setorId": 2, "setorNome": "Dobra", "posicao": "EmConserto", "quantidade": 1 } ],
        "liberacaoPendente": null,                    // ou { id, quantidade, justificativa, dataHora, usuarioNome }
        "expedivel": 9 } ] } ] }

// GET /estrutura/{id}/expedicao  → RegistroDaExpedicaoDto[]
{ "tipo": "Contagem",                               // Afericao | Contagem | Conserto | PedidoDeLiberacao | RespostaDeLiberacao | Remessa
  "id": 7, "dataHora": "…", "usuarioId": 20, "usuarioNome": "Qualidade",
  "resultado": null, "conformes": 4, "naoConformes": 2, "quantidade": null, "setorNome": null, "texto": null,
  "estornada": false, "estornavel": true }
```

Regras do contrato que o formato não diz sozinho:

- **`situacao`** é a tabela da regra 37, decidida no servidor: `SemRelatorio` (a Peça não exige relatório; a marca
  desligada vence qualquer aferição), `Pendente` (exige e não tem aferição válida), `Conforme` e `NaoConforme`
  (o resultado da aferição válida, que vem em `afericao`).
- **`posicoes`** soma, por posição, o saldo da Peça no livro. `emConserto` é a **soma** das três posições do
  conserto, de qualquer Setor; o detalhe por Setor e posição está em `consertos` (só o que tem saldo, por
  Setor e posição). `expedivel` é o que uma remessa pode tirar agora: `liberada + conforme + naExpedicao +
  naoConforme` — **não** inclui `aguardandoLiberacao` (C10).
- **`avisos`** vêm por Peça e por tipo, com a quantidade somada, e tipo com zero não sai. `SemAfericao` e
  `SemMedicao` são o que saiu de `NaExpedicao` conforme a `situacao` (`Pendente` e `NaoConforme`);
  `NaoConformeSemLiberacao` é o que saiu de `NaoConforme`, sempre. `Liberada` e `Conforme` nunca avisam. A
  resposta é sempre 201: o aviso informa, não condiciona (regra 37).
- **`origem`** de uma linha de remessa é a posição de onde a quantidade saiu: `Liberada`, `Conforme`,
  `NaExpedicao` ou `NaoConforme`. Uma remessa com `n` posições de origem tem `n` linhas, e `estornada` marca
  a remessa já estornada, que continua na lista. `pedidoConcluido` é o status do Pedido **de agora**, não o da hora
  da remessa: é o que a tela usa para dizer que o estorno o reabre.
- **`estornavel`**, nos registros de aferição, contagem, liberação e remessa, é **calculado para quem lê**, como o
  `estornavel` da separação: verdadeiro quando o registro ainda não foi estornado e o leitor é o autor, o PCP ou
  o Administrador. As demais recusas do estorno (a quantidade que já andou, a aferição não conforme com
  contagem) ficam com a escrita, e não entram nesta conta. **A remessa é a exceção:** o `estornavel` dela é
  falso também quando algum dos Pedidos dela está `Cancelado` (C13). Nos registros do histórico da
  Peça, a **`Remessa` é sempre `estornavel: false`**: ela se estorna em "Remessas recentes" (C20).
- **Histórico da Peça.** O estorno não é registro à parte: só marca o original como `estornada`. Uma remessa é
  **um** registro por remessa, com a soma das linhas dela **nesta Peça** em `quantidade`. O `id` é o do registro
  do tipo (aferição, contagem, liberação, remessa) — exceto no `Conserto`, em que é o da **linha do livro**, que é o
  que `POST /movimentacoes/{id}/estorno` recebe. Os campos que o `tipo` não usa vão nulos.
- **`atrasado`** é decidido no servidor, com a regra 33, como em `GET /pedidos`.

### Contrato de erro da Aferição, expedição e fechamento

Formato `{ erro, mensagem }` do "Contrato de erro da Execução": `erro` é o código estável, `mensagem` a frase para a
Qualidade, a Gestão ou o operador. As frases que nomeiam uma Peça usam o nome da regra 19 (a descrição do nó e,
sem ela, a do Componente), inclusive a Peça copiada do catálogo; no lote de `POST /remessas`, a recusa nomeia a Peça.
O `404` e o `403` do `[Authorize(Roles)]` vão **sem corpo**; o `403` `Proibido` com corpo é o do caso de uso, nos
estornos.

**A ordem das recusas** é fixa, e é o que decide qual código a rota devolve quando duas valem:

1. **A validação do corpo vem antes de tudo**, porque roda antes da transação e da trava — antes do 404, do
   `NaoEhPeca` e do `PedidoFechado`: `ResultadoInvalido` na aferição; `QuantidadeInvalida` e `ContagemVazia` na
   contagem; `QuantidadeInvalida` no conserto; `QuantidadeInvalida`, `JustificativaObrigatoria` e
   `TextoLongoDemais` no pedido de liberação; `QuantidadeInvalida` e `TextoLongoDemais` na resposta; `LoteVazio`,
   `LoteGrandeDemais`, `QuantidadeInvalida` e `ItemRepetido` na remessa.
2. **Dentro da transação, com a Peça travada:** Peça inexistente (404) → Pedido `Concluido` ou `Cancelado` (409
   `PedidoFechado`) → Item (400 `NaoEhPeca`) → a regra da rota (no conserto, `SetorInvalido` antes do saldo). A
   remessa confere **cada item, na ordem do corpo**: 404, `NaoEhPeca`, `PedidoFechado`, `SaldoInsuficiente`.
3. **A resposta da Gestão:** o pedido (404 se não existe, ou se o id é de uma resposta) → `QuantidadeAcimaDaPedida`
   (400) → `PedidoFechado` → `LiberacaoNaoPendente`.
4. **Os estornos:** o registro (404) → o autor, o PCP ou o Administrador (403 `Proibido`) → o que cada um
   confere (estorno de estorno, na aferição) → dentro da transação, `PedidoFechado` → `JaEstornado` → o que
   impede o estorno (`EstornoImpossivel`). **No da remessa** o `Concluido` é aceito (C13) e só o `Cancelado` dá
   `PedidoFechado`.

| Status | Código | Quando |
|---|---|---|
| 400 | `ResultadoInvalido` | `POST /estrutura/{id}/afericoes` com `resultado` ausente ou fora de `Conforme`/`NaoConforme` |
| 400 | `QuantidadeInvalida` | quantidade ≤ 0 ou fora da coluna (`DECIMAL(18,4)`), em qualquer rota deste bloco; na contagem, `conformes` e `naoConformes` podem ser zero, mas não negativos; na resposta, `quantidadeLiberada` zero é a recusa. Código da Execução, reusado |
| 400 | `ContagemVazia` | contagem com `conformes` e `naoConformes` zero |
| 400 | `NaoEhPeca` | aferir, contar, mandar para conserto, pedir liberação ou expedir um **Item**: só a Peça chega ao local de expedição (regra 29) |
| 400 | `SetorInvalido` | conserto para Setor inexistente ou inativo (C19, decisão P10) |
| 400 | `JustificativaObrigatoria` | pedido de liberação sem justificativa, ou só com espaços (C6) |
| 400 | `TextoLongoDemais` | justificativa do pedido ou observação da resposta com mais de 500 caracteres |
| 400 | `QuantidadeAcimaDaPedida` | resposta com `quantidadeLiberada` maior que a quantidade pedida |
| 400 | `LoteVazio`, `LoteGrandeDemais`, `ItemRepetido` | `POST /remessas` sem `itens`, com mais de 100, ou com a mesma Peça duas vezes (a `mensagem` a nomeia e manda somar num item só); códigos do lote da Execução, reusados |
| 403 | `Proibido` | estorno de registro alheio por quem não é PCP nem Administrador; código da Execução, reusado |
| 404 | — | Peça, aferição, contagem, pedido de liberação, remessa ou item de remessa inexistente; na resposta, o id de uma resposta |
| 409 | `SemRelatorioDimensional` | aferir Peça que não exige relatório (regra 10) |
| 409 | `AfericaoJaRegistrada` | aferir Peça que já tem aferição válida; a `mensagem` manda estornar a anterior |
| 409 | `SemAfericaoNaoConforme` | contar sem aferição válida **não conforme** na Peça (regra 11) |
| 409 | `SaldoInsuficiente` | a posição não tem a quantidade: contagem acima do que está em `NaExpedicao`; conserto ou pedido de liberação acima do `NaoConforme`; remessa acima do expedível (a frase diz o que aguarda a Gestão); terminar conserto acima do que está em `EmConserto` no Setor. Código da Execução, reusado |
| 409 | `LiberacaoEmAberto` | pedir liberação com outro pedido em aberto na mesma Peça (C18) |
| 409 | `LiberacaoNaoPendente` | responder pedido que já foi respondido ou estornado |
| 409 | `EstornoImpossivel` | a quantidade já andou; aferição não conforme com contagem válida; estorno de estorno (aferição); pedido com resposta válida; resposta quando a Peça tem **outro** pedido em aberto (C18); linha de contagem, de liberação ou de remessa por `POST /movimentacoes/{id}/estorno` (C17) |
| 409 | `JaEstornado` | o registro já foi estornado — aferição, contagem, pedido, resposta e **remessa** (decisão R6: não é `EstornoImpossivel`). Código da Execução, reusado |
| 409 | `PedidoFechado` | escrever na expedição de Peça de Pedido `Concluido` ou `Cancelado`, **exceto** o estorno de remessa de Pedido `Concluido` (C13); estorno de remessa de Pedido `Cancelado`. Código da Execução, reusado |
| 409 | `ConflitoDeConcorrencia` | deadlock repetido até o esgotamento das 3 tentativas, ou lock timeout, numa escrita da transação da execução; nada foi gravado, e tentar de novo é seguro |

Dois casos de **concorrência**, ambos com teste: duas remessas simultâneas da mesma Peça que somadas passam do
expedível dão um 201 e um 409 (`SaldoInsuficiente`, ou `ConflitoDeConcorrencia` se o deadlock esgotou as tentativas),
nunca 500 nem saldo negativo; e a Gestão responder a um pedido no instante em que a Qualidade o estorna dá um 201 e
um 409 — `LiberacaoNaoPendente` na resposta que chega depois do estorno, `EstornoImpossivel` no estorno que chega
depois da resposta —, nunca uma resposta com linha válida num pedido estornado.

## Baixas (perda e descarte)

Fase 5B-1 (spec `docs/superpowers/specs/2026-11-03-fase-5b1-perda-e-descarte-design.md`, seção 5; regra 38 de
`01-dominio-e-regras-de-negocio.md`). Substitui as rotas em nível de Peça que este rascunho trazia
(`POST /pecas/{id}/perdas` e `GET /pecas/{id}/perdas`): **saíram**, porque a perda vale para qualquer nó, Peça ou
Item, e é um **registro por baixa** (`dbo.Perda`), não uma linha por nó. Todas as escritas correm na transação da
execução, travando os nós e depois os Pedidos (seção 8.1 da spec da Fase 3); o corpo de erro é o `{ erro, mensagem }`
da Execução.

- `POST /estrutura/{id}/baixas` *(Qualidade, PCP, Administrador)* — dá baixa no nó `{id}`. Body: `{ motivo,
  observacao?, tudo, origens?: [{ posicao, setorId?, ordem?, quantidade }], incluirTopo? }`. `motivo` é
  `PerdaArmazem`, `MortaEmProcesso` ou `Descarte` (C3; o quarto motivo da tabela, `Reaproveitado`, é recusado aqui com
  400 `MotivoInvalido`, porque só nasce pelo «Usar a sobra», seção «Reposição»); a `observacao` é aparada e vai até 500 caracteres.
  `tudo: true` exige `origens` ausente ou vazia e leva todo o saldo em produção do nó e dos descendentes (D11);
  `tudo: false` exige `origens` com pelo menos uma posição, sem repetir posição (400 `ItemRepetido`) e no máximo
  `TamanhoMaximoDoLote` (C18); a posição com Setor e passo leva `setorId` e `ordem`. `incluirTopo` (D13 e D14) leva
  junto as unidades da Peça do topo que a perda trava, calculadas e recalculadas **dentro da transação** (o cliente
  não manda a quantidade); só vale na baixa de **parte** de um Item, com qualquer motivo, ou de **tudo** de um Item por
  `PerdaArmazem` ou `MortaEmProcesso` — na baixa de **tudo** por `Descarte` e na Peça é 400 `OrigemInvalida`. `201` com a `BaixaDto`.
- `POST /estrutura/{id}/baixas/previa` *(mesmos perfis)* — o mesmo corpo; responde `200` com o que a baixa gravaria,
  **sem gravar e sem travar**, e com as mesmas recusas (C14).
- `POST /agrupamentos/{id}/descarte` e `POST /pedidos/{id}/descarte` *(Qualidade, PCP, Administrador)* — o "Descartar
  tudo" (D7, D8). Body: `{ observacao? }`; o motivo é sempre `Descarte`. Uma baixa só, com o "tudo" de cada Peça que
  ainda tem algo em produção; trava a união das árvores de todas as Peças do escopo. `201` com a `BaixaDto`.
- `POST /agrupamentos/{id}/descarte/previa` e `POST /pedidos/{id}/descarte/previa` — a prévia, `200`.
- `POST /baixas/{id}/estorno` *(Qualidade, PCP, Administrador; e só o autor, se não for PCP nem Administrador, decidido
  pelo caso de uso com `403 Proibido`)* — estorna a baixa **inteira**: `200` com os movimentos de estorno
  (`MovimentacaoDto[]`), inclusive os filhos que saíram junto (C6) e a Peça do topo. **Desde a Fase 5B-2:** a baixa de
  `PerdaArmazem` ou `MortaEmProcesso` que já tem Retrabalho ou «não repor» vigente é 409 `ReposicaoResolvida` (C20); a
  baixa `Reaproveitado` se estorna por esta mesma rota, e o estorno desfaz também os `Pronto` do Retrabalho e a baixa
  ligada da cascata, que leva a `Perdido` o "a iniciar" dos filhos e também o pronto de um uso anterior da sobra que
  o pai pronto não pede mais (409 `ProntoJaAndou` se algum pronto já andou, o do primeiro uso inclusive enquanto o
  segundo vale); e a baixa ligada, sozinha, é 409 `EstornoImpossivel`.
- `GET /estrutura/{id}/baixas` *(qualquer perfil autenticado)* — as baixas com linha no nó ou num descendente, da mais
  recente para a mais antiga. `GET /pedidos/{id}/baixas` — todas as do Pedido, na mesma forma (C27). Sem `Roles`:
  leitura é de todos.
- `POST /movimentacoes/{id}/estorno` **recusa** a linha de baixa com 409 `EstornoImpossivel` (C7), como a de contagem,
  liberação e remessa. Desde a 5B-2 recusa também a linha `Pronto` (409 `EstornoImpossivel`: ela sai com o estorno da
  baixa `Reaproveitado`) e **aceita** a `Devolucao` do Retrabalho de consertar enquanto a quantidade não andou.
- Desde a 5B-1, a posição **`Perdido`** aparece em todo `SaldoDto` e em todo `LocalDto` das rotas da Execução, e o tipo de
  movimento `Perda` nas linhas do livro.

### Contrato JSON da baixa

```jsonc
// 201 das escritas: BaixaDto
{ "id": 7, "motivo": "Descarte", "observacao": null,
  "escopo": { "tipo": "No" | "Agrupamento" | "Pedido", "id": 812 },
  "tudo": false, "dataHora": "2026-11-04T14:20:00-03:00", "usuarioId": 2, "usuarioNome": "Planejamento e Controle",
  "estornada": false, "estornavel": true,
  "pedidoRetrabalho": { "id": 51, "numero": "P-1020-R1" } | null, "dispensa": DispensaDto | null, "aRepor": 0,   // 5B-2, ver «Reposição»
  "linhas": [ { "estruturaItemId": 812, "descricao": "Suporte lateral", "codigo": "SUP-114",
                "origemPosicao": "AIniciar", "origemSetorId": null, "origemSetorNome": null, "origemOrdem": null,
                "quantidade": 3 } ] }

// 200 das prévias: PreviaDaBaixaDto
{ "linhas": [ /* LinhaDaBaixaDto, como acima */ ],
  "viramSobra": [ { "estruturaItemId": 830, "descricao": "Chapa dobrada", "codigo": "CH-210", "quantidade": 2 } ],
  "travaNoTopo": { "pecaId": 812, "descricao": "Suporte lateral", "codigo": "SUP-114", "quantidade": 1, "aIniciar": 3 } | null }
```

- **`escopo`** é o que a baixa alcançou: `No` (o nó em que se clicou; as linhas podem ser dele, de descendentes e, por
  `incluirTopo`, da Peça do topo), `Agrupamento` ou `Pedido` (o "Descartar tudo").
- **`estornavel`** é verdadeiro quando a baixa ainda não foi estornada e o leitor é o autor, o PCP ou o Administrador
  (C8), e é falso também quando o Pedido está `Cancelado`; a recusa 409 `PedidoFechado` continua na escrita. `estornada` é calculado: existe `Estorno` apontando as
  linhas.
- **`viramSobra`** lista só a sobra que **a própria baixa cria** (o filho que continua fisicamente onde está depois da
  cascata C6), não a que já existia. **`travaNoTopo`** é calculado com a fórmula da seção 4.6 da spec em **todos os
  níveis da cadeia** (o fornecimento de um pai intermediário é o que ele tem em produção menos as unidades que a
  própria baixa trava), e é nulo quando não trava; `quantidade` é o que a perda trava na Peça do topo e `aIniciar` o que
  ela ainda tem a iniciar — a baixa leva `min` dos dois. A prévia devolve `travaNoTopo` na baixa de parte de um Item,
  com qualquer motivo, e na de tudo por perda (D14), e `null` na de tudo por `Descarte` (o filho sai do projeto, C22).
- **`codigo`**, em `viramSobra` e em `travaNoTopo`, é o código do Componente do nó, como o da linha, e é `null` no nó sem
  Componente (um Item só com descrição); a tela rotula o nó com ele ("{código} — {descrição}").
- A mesma baixa de nó na prévia e na escrita faz a **mesma conta** (C14 da spec da Fase 5B-1): a prévia
  não é uma cópia da conta no cliente, ao contrário da `tiradaDaRemessa`.

### Contrato de erro das Baixas

Formato `{ erro, mensagem }` do "Contrato de erro da Execução". As frases que nomeiam um nó usam o nome da regra 19.
O `404` e o `403` do `[Authorize(Roles)]` vão **sem corpo**; o `403` `Proibido` com corpo é o do caso de uso, no estorno.
A validação do corpo vem antes da transação; dentro dela a ordem é nó inexistente (404) → Pedido `Cancelado` → Pedido
`Concluido` (só a sobra viva de Item, só `Descarte`) → a conta (`OrigemInvalida`, `ItemRepetido`, `QuantidadeInvalida`,
`SaldoInsuficiente`, `LiberacaoEmAberto`, `NadaEmProducao`).

| Status | Código | Quando |
|---|---|---|
| 400 | `MotivoInvalido` | `motivo` fora dos três (`Reaproveitado` inclusive, desde a 5B-2) |
| 400 | `OrigemInvalida` | posição que não admite baixa (`AguardandoLiberacao`, `Montado`, `Expedido`, `Perdido`), Setor ou passo incoerente com a posição, `origens` com `tudo`, `origens` vazia sem `tudo`, ou `incluirTopo` onde não vale. Código da Execução, reusado |
| 400 | `ItemRepetido` | a mesma origem duas vezes; código da Execução, reusado |
| 400 | `TextoLongoDemais` | observação acima de 500 caracteres; código da Expedição, reusado |
| 400 | `QuantidadeInvalida` | quantidade ≤ 0 ou fora da coluna (`DECIMAL(18,4)`); código da Execução, reusado |
| 400 | `LoteGrandeDemais` | mais de `TamanhoMaximoDoLote` origens informadas; código da Execução, reusado. O descarte total não tem teto de linhas |
| 403 | `Proibido` | estorno de baixa alheia por quem não é PCP nem Administrador; código da Execução, reusado |
| 404 | — | nó, Agrupamento, Pedido ou baixa inexistente |
| 409 | `SaldoInsuficiente` | acima do saldo da posição; a `mensagem` nomeia a posição |
| 409 | `NadaEmProducao` | o "tudo" (do nó, do Agrupamento ou do Pedido) não acharia nada a tirar |
| 409 | `LiberacaoEmAberto` | "tudo" com unidade aguardando liberação (C15); a `mensagem` nomeia as Peças. Código da Expedição, reusado |
| 409 | `PedidoFechado` | Pedido `Cancelado`; ou, num `Concluido`, baixa de uma Peça ou com motivo que não é `Descarte` (C12 e C24); estorno em Pedido `Cancelado`. Código da Execução, reusado |
| 409 | `JaEstornado` | estorno de baixa já estornada (relido depois da trava); código da Execução, reusado |
| 409 | `EstornoImpossivel` | a linha `Perda` por `POST /movimentacoes/{id}/estorno`; a baixa ligada da cascata do pronto, estornada sozinha (5B-2) |
| 409 | `ReposicaoResolvida` | estorno da baixa de perda que já tem Retrabalho ou «não repor» vigente (5B-2, C20) |
| 409 | `ProntoJaAndou` | estorno da baixa `Reaproveitado` cujo pronto já saiu do lugar em que foi posto (5B-2) |
| 409 | `DiminuirPelaBaixa` | `PUT /estrutura/{id}` diminuindo a quantidade com o Pedido rodando (seção "Estrutura") |
| 409 | `ConflitoDeConcorrencia` | deadlock repetido até o esgotamento das 3 tentativas; nada foi gravado. Código da Execução, reusado |

Casos de **concorrência**, com teste: duas baixas simultâneas da mesma posição que somadas passam do saldo dão um 201 e
um 409 `SaldoInsuficiente`, nunca 500 nem saldo negativo; a baixa e o início do pai sobre o mesmo "a iniciar" se
serializam, e quem chega depois vê o saldo novo; dois estornos simultâneos da mesma baixa dão um 200 e um 409
`JaEstornado`. A pausa do Pedido **não** recusa a baixa (regra 31).

## Reposição (Retrabalho, reclamação e sobra)

Fase 5B-2 (spec `docs/superpowers/specs/2026-11-05-fase-5b2-reposicao-design.md`, seção 5; regra 39 de
`01-dominio-e-regras-de-negocio.md`). Quatro controllers, um por conjunto de perfis (decisão P1 do plano de backend da
fase). Todas as escritas correm na transação da execução, travando os nós e depois os Pedidos (seção 8.1 da spec da Fase
3); o corpo de erro é o `{ erro, mensagem }` da Execução, e o `404` e o `403` do `[Authorize(Roles)]` vão **sem corpo**.

| Rota | O que faz | Quem |
|---|---|---|
| `POST /pedidos/{id}/retrabalhos` | abre o Retrabalho de `{id}` (o original); `201` com o `PedidoDto` do Retrabalho | Qualidade, PCP, Administrador |
| `GET /pedidos/{id}/retrabalhos` | os Retrabalhos que têm `{id}` como origem e o número sugerido para o próximo | qualquer perfil autenticado |
| `GET /pedidos/{id}/sobra-reaproveitavel` | a prévia do «Usar a sobra» (`{id}` = o **Retrabalho**), sem gravar | PCP, Administrador |
| `POST /pedidos/{id}/sobra-reaproveitada` | usa a sobra (`{id}` = o Retrabalho); `201` com a `BaixaDto` da baixa `Reaproveitado`, que é do original | PCP, Administrador |
| `POST /pedidos/{id}/reclamacoes` | registra a reclamação do cliente; `201` com a `ReclamacaoDto` | Qualidade, PCP, Administrador |
| `GET /pedidos/{id}/reclamacoes` | as reclamações do Pedido, a mais recente primeiro | qualquer perfil autenticado |
| `POST /reclamacoes/{id}/estorno` | estorna o registro; `200` com a `ReclamacaoDto` | Qualidade, PCP, Administrador; o autor, ou PCP e Administrador (`403 Proibido` do caso de uso) |
| `POST /baixas/{id}/dispensa` e `POST /reclamacoes/{id}/dispensa` | «não repor»; `201` com a `DispensaDto` | PCP, Administrador |
| `POST /dispensas/{id}/estorno` | desfaz o «não repor»; `204` | PCP, Administrador |

O estorno da baixa `Reaproveitado` é o da baixa (`POST /baixas/{id}/estorno`, seção «Baixas»), e o do `Pronto` isolado
não existe. A `Devolucao` do Retrabalho de consertar se estorna por `POST /movimentacoes/{id}/estorno`. As rotas de
leitura de baixas (`GET /estrutura/{id}/baixas`, `GET /pedidos/{id}/baixas`) não listam o `Pronto` do Retrabalho como
linha da baixa: ele é do Retrabalho, e a baixa `Reaproveitado` lista só as linhas `Perda` dela.

### Contrato JSON da reposição

```jsonc
// POST /api/pedidos/{id}/retrabalhos   ({id} = o original)  -> 201 PedidoDto (o Retrabalho)
// No máximo uma porta: `perdaId` (a baixa), `reclamacaoId` (com `destino`) ou nenhuma das duas (avulsa).
{ "perdaId": 7 | null, "reclamacaoId": 3 | null,
  "estruturaItemId": 812 | null, "quantidade": 2 | null,            // só na avulsa: uma Peça do original
  "destino": "Consertar" | "Refazer" | null, "setorId": 4 | null,   // só na reclamação; `setorId` só no Consertar
  "numero": "P-1020-R1", "dataEntrega": "2026-12-01" | null,         // nula: a do original (C7)
  "motivoRetrabalho": "ReprovacaoDimensional" | "ErroInterno" | "SolicitacaoCliente" | "Perda" }

// GET /api/pedidos/{id}/retrabalhos -> 200 (do mais antigo ao mais novo)
{ "numeroSugerido": "P-1020-R2",       // nunca passa de 30 caracteres: o número do original é cortado para o sufixo caber
  "retrabalhos": [ { "id": 51, "numero": "P-1020-R1", "motivoRetrabalho": "Perda", "status": "Aberto",
                     "dataEntrega": "2026-12-01", "origem": { "tipo": "Baixa" | "Reclamacao" | "Avulsa", "id": 7 | null } } ] }

// PedidoDto ganha (no fim): "pedidoOrigem": { "id": 40, "numero": "P-1020" } | null,
//                           "motivoRetrabalho": "Perda" | null, "aRepor": 0     // unidades de Peça (C1)

// BaixaDto ganha: "pedidoRetrabalho": { "id": 51, "numero": "P-1020-R1" } | null,
//                 "dispensa": DispensaDto | null, "aRepor": 0
// DispensaDto:    { "id": 2, "justificativa": "...", "dataHora": "...", "usuarioId": 3, "usuarioNome": "..." }

// POST /api/pedidos/{id}/reclamacoes   { "estruturaItemId": 812, "quantidade": 1, "descricao": "..." } -> 201 ReclamacaoDto
// ReclamacaoDto: { "id", "pecaId", "descricao" /* o nome da Peça, regra 19 */, "codigo", "quantidade",
//                  "texto" /* o que o cliente disse */, "dataHora", "usuarioId", "usuarioNome", "estornada",
//                  "estornavel", "pedidoRetrabalho": { "id", "numero" } | null, "dispensa": DispensaDto | null,
//                  "aRepor": 0 }

// POST /api/baixas/{id}/dispensa e POST /api/reclamacoes/{id}/dispensa   { "justificativa": "..." } -> 201 DispensaDto

// GET /api/pedidos/{id}/sobra-reaproveitavel   ({id} = o Retrabalho) -> 200, de cima para baixo
{ "itens": [ { "estruturaItemId": 77, "descricao": "...", "codigo": "...", "posicao": "AguardandoColeta",
               "setorId": 3, "setorNome": "Dobra", "ordem": 2, "sobra": 2, "precisa": 4, "sugerido": 2 } ] }

// POST /api/pedidos/{id}/sobra-reaproveitada   -> 201 BaixaDto (a baixa `Reaproveitado`, no original)
{ "itens": [ { "estruturaItemId": 77, "posicao": "AguardandoColeta", "setorId": 3, "ordem": 2, "quantidade": 2 } ] }
```

- **`estruturaItemId` da prévia e do corpo do «Usar a sobra» é o nó do Retrabalho** (o que recebe o pronto); `sobra` é a
  sobra viva do nó de origem naquela posição no original, `precisa` o que o nó do Retrabalho ainda pode receber de
  pronto antes dessa posição e `sugerido` o menor dos dois. Os `itens` do corpo vão no máximo até
  `TamanhoMaximoDoLote`.
- **`aRepor`** conta **unidades de Peça** (C1) e é calculado no servidor: a tela não recalcula. Na baixa e na
  reclamação é a quantidade a repor daquela linha (zero se estornada, reposta, dispensada, ou se a baixa é de
  `Descarte` ou `Reaproveitado`); no Pedido é a soma.
- **`estornavel`** da reclamação é verdadeiro quando ela não foi estornada e o leitor é o autor, o PCP ou o Administrador;
  a recusa por já ter Retrabalho ou dispensa continua sendo o 409 `ReposicaoResolvida` na escrita. Na baixa, a ligada da
  cascata do pronto vem com `estornavel: false`.

### Contrato de erro da reposição

Formato `{ erro, mensagem }` do «Contrato de erro da Execução». As frases que nomeiam um nó usam o nome da regra 19. A
validação do corpo vem antes da transação; dentro dela, as recusas que dependem do estado são lidas **depois** das
travas (decisões P5 e P6 do plano de backend). O número repetido na abertura responde o mesmo 409 do cadastro de
Pedido (`ValorDuplicado`, com o campo e o Pedido que já o tem).

| Status | Código | Quando |
|---|---|---|
| 400 | `PortaInvalida` | abertura com `perdaId` e `reclamacaoId` juntos; Peça, quantidade ou destino fora da porta que o corpo escolheu; ou nenhuma porta sem `estruturaItemId` |
| 400 | `DestinoInvalido` | reclamação sem `destino` `Consertar` (com `setorId`) ou `Refazer` (sem) |
| 400 | `MotivoInvalido` | `motivoRetrabalho` fora dos quatro; no «Dar baixa», o motivo `Reaproveitado`. Código da Baixa, reusado |
| 400 | `NumeroObrigatorio` | número do Retrabalho em branco |
| 400 | `NumeroLongoDemais` | número do Retrabalho acima de 30 caracteres (o da coluna `Pedido.Numero`); a recusa sai no `{ erro, mensagem }` como as demais, e não no `ProblemDetails` automático |
| 400 | `DescricaoObrigatoria` | texto da reclamação em branco (aparado) |
| 400 | `JustificativaObrigatoria` | justificativa do «não repor» em branco; código da Expedição, reusado |
| 400 | `TextoLongoDemais` | texto acima de 500 caracteres (reclamação e justificativa); código da Expedição, reusado |
| 400 | `QuantidadeInvalida` | quantidade ≤ 0 ou fora da coluna, na avulsa, na reclamação e nas linhas do «Usar a sobra»; código da Execução, reusado |
| 400 | `NaoEhPeca` | reclamação ou avulsa sobre um Item; código da Expedição, reusado |
| 400 | `SetorInvalido` | Setor do conserto inexistente ou inativo; código da Expedição, reusado |
| 400 | `PosicaoDoProntoInexistente` | posição ausente ou desconhecida no corpo, ou que o Roteiro copiado do nó não tem |
| 400 | `ItemRepetido` | a mesma posição do mesmo nó duas vezes no «Usar a sobra»; código da Execução, reusado |
| 400 | `LoteVazio`, `LoteGrandeDemais` | `itens` vazio ou acima de `TamanhoMaximoDoLote`; códigos da Execução, reusados |
| 403 | `Proibido` | estorno de reclamação alheia por quem não é PCP nem Administrador; código da Execução, reusado |
| 404 | — | Pedido, baixa, reclamação ou dispensa inexistente; baixa ou reclamação que não é do Pedido `{id}`; `{id}` que não é um Retrabalho no «Usar a sobra»; nó que não é do Retrabalho |
| 409 | `JaReposto` | a baixa ou a reclamação já tem Retrabalho (um por alvo, D9), na abertura ou no «não repor» |
| 409 | `ReposicaoDispensada` | abrir Retrabalho, ou dispensar de novo, onde há «não repor» vigente |
| 409 | `SemPecaARepor` | baixa de `Descarte` ou `Reaproveitado`, sem Peça levada ou estornada; reclamação estornada |
| 409 | `ReposicaoResolvida` | estorno da reclamação, ou da baixa de perda, que já tem Retrabalho ou «não repor» vigente (C20) |
| 409 | `AbaixoDoReclamado` | estorno de remessa que deixaria o expedido de uma Peça abaixo do que o cliente já reclamou dela (C20) |
| 409 | `SaldoInsuficiente` | reclamação acima do expedido menos o já reclamado; pronto acima do «a iniciar» do nó. Código da Execução, reusado |
| 409 | `AlemDaSobra` | pronto acima da sobra viva do nó de origem naquela posição (C19) |
| 409 | `AlemDoQueOPaiPrecisa` | pronto acima do que o pai ainda pede depois do pronto dele; código da Execução, reusado |
| 409 | `RetrabalhoForaDeAberto` | prévia ou «Usar a sobra» num Retrabalho que já começou (C11, C12) |
| 409 | `PedidoFechado` | «Usar a sobra» com o original `Cancelado`, ou o estorno dela com um dos dois Pedidos `Cancelado`; código da Execução, reusado |
| 409 | `JaEstornado` | estorno de reclamação, de dispensa ou de baixa já estornada; código da Execução, reusado |
| 409 | `ProntoJaAndou` | estorno da baixa `Reaproveitado` cujo pronto já andou |
| 409 | `EstornoImpossivel` | o `Pronto`, ou a baixa ligada da cascata, estornados sozinhos; código da Execução, reusado |
| 409 | `ConflitoDeConcorrencia` | deadlock repetido até o esgotamento das 3 tentativas; nada foi gravado. Código da Execução, reusado |

Casos de **concorrência**, com teste: duas aberturas simultâneas do mesmo alvo dão um 201 e um 409 (`JaReposto`); a
abertura e o «não repor» do mesmo alvo, em paralelo, deixam só um dos dois (a abertura trava o Pedido original e relê o
alvo depois, decisão P5); e o «Usar a sobra» e o descarte da mesma sobra dão um 201 e um 409, seja qual vier primeiro
(decisão P6): `AlemDaSobra` se o descarte chega antes, `SaldoInsuficiente` se o descarte chega depois.

## Panorama

*(Spec `docs/superpowers/specs/2026-11-17-panorama-design.md`, seção 5.1. Leitura liberada a qualquer perfil
autenticado, sem `Roles` (C16). Um controller só, `PanoramaController`, no contrato de erro da Execução.)*

- `GET /panorama` — `PanoramaDto`: toda Peça (nó sem pai) de Pedido **não encerrado** (nem `Concluido` nem `Cancelado`,
  inclusive `Aberto` que ninguém começou e Retrabalho) que ainda tenha unidade nem expedida nem baixada (C2). Chega
  **inteira**, na ordem de C9 (`dataEntrega` do Pedido, `numero` do Pedido, código do Componente, `id` do nó, as duas
  comparações de texto ordinais, o número e o código), e a tela filtra e ordena no cliente. **A ordem original compara o
  número do Pedido e o código como texto ordinal**, como as outras listas do servidor (o Pedido "1000" vem antes do
  "293"), enquanto o cabeçalho "Pedido" da tela ordena **numericamente**; no empate de prazo as duas podem divergir, e
  é deliberado (decisão de 2026-11-18, na review de branch). Item não tem linha. A leitura é em lote: os
  saldos de todas as Peças e dos descendentes delas, as aferições, as últimas linhas da embalagem, os nomes e as
  versões das miniaturas saem de uma consulta cada, nunca uma por Peça.

```jsonc
// GET /panorama  → PanoramaDto
{
  "agora": "2026-11-19T15:00:00-03:00",   // o relógio do servidor; o cliente calcula a idade contra ele, nunca contra o próprio (C12 da Fase 6A)
  "pecas": [
    {
      "estruturaItemId": 812, "agrupamentoId": 77, "quantidade": 5,
      "pedido": { "id": 41, "numero": "293146", "dataEntrega": "2026-11-06", "atrasado": true, "retrabalho": false,
                  "pausa": { "desde": "…", "porUsuarioNome": "…", "motivo": "Alteração de projeto" } },   // pausa: null sem pausa aberta
      "componente": { "id": 300, "codigo": "038190-C", "descricao": "…", "miniaturaVersao": "9f2c…" },     // null sem miniatura
      "itensEm": [ { "setorId": 3, "nome": "Corte" } ],   // C3/D13: Setores dos descendentes, sem repetir, por nome; [] sem nenhum
      "distribuicao": [                                   // C8, já na ordem do Roteiro; segmento com zero não vem
        { "tipo": "AIniciar",  "setorId": null, "setorNome": null,    "ordem": null, "quantidade": 2, "aguardandoColeta": 0, "desde": "…", "aguardandoColetaDesde": null },
        { "tipo": "Passo",     "setorId": 3,    "setorNome": "Solda", "ordem": 2,    "quantidade": 3, "aguardandoColeta": 1, "desde": "…", "aguardandoColetaDesde": "…" },
        { "tipo": "Conserto",  "setorId": 3,    "setorNome": "Solda", "ordem": null, "quantidade": 1, "aguardandoColeta": 0, "desde": "…", "aguardandoColetaDesde": null },
        { "tipo": "Expedicao", "setorId": null, "setorNome": null,    "ordem": null, "quantidade": 1, "aguardandoColeta": 0, "desde": "…", "aguardandoColetaDesde": null },
        { "tipo": "Expedido",  "setorId": null, "setorNome": null,    "ordem": null, "quantidade": 1, "aguardandoColeta": 0, "desde": null, "aguardandoColetaDesde": null }
      ],                                                  // tipos: AIniciar, Passo, Conserto, Expedicao, Expedido, Perdido
      "afericao": { "exigeRelatorio": true, "situacao": "Conforme" },   // SemRelatorio | Pendente | Conforme | NaoConforme (a da expedição)
      "embalagem": { "vale": false, "podeMarcar": false, "emProducao": 3,
                     "ultima": { "tipo": "Marcar", "dataHora": "…", "usuario": "qualidade" } },   // ultima: null sem registro
      "paradoDesde": "2026-11-05T10:00:00-03:00",   // null quando nenhuma parte conta (C5, C6)
      "complicacoes": [ { "codigo": "MaterialPendente", "texto": "Material não separado: Chapa 3 mm" } ]   // [] sem nenhuma
    }
  ]
}
```

- `pedido.atrasado` e `pedido.pausa` vêm do servidor, como em `GET /expedicao` (regra 33: dia de Brasília e status do
  Pedido); `pedido.retrabalho` é `true` quando o Pedido é de Retrabalho.
- `distribuicao`: um `Passo` por passo do Roteiro, na ordem do passo, com a soma de `NoSetor` e `AguardandoColeta`
  dele (`aguardandoColeta` à parte); um Setor que aparece duas vezes no Roteiro dá dois segmentos. `Conserto` é um por
  Setor, com as três posições do conserto somadas; `Expedicao` soma as cinco posições do local de expedição.
- **A idade (Fase 6A, spec `docs/superpowers/specs/2026-11-19-fase-6a-visao-ao-vivo-design.md`).** O servidor manda
  **datas** e o `agora`; quem formata "há N d" é o cliente. `desde` de um segmento é a chegada da parte mais antiga dele
  (tempo de calendário, a pausa não se desconta): `AIniciar` é a criação do Agrupamento (e **`null` quando a Peça tem
  filhos**, C5: quem espera são os filhos), `Passo` é só o `NoSetor` daquele passo (`aguardandoColetaDesde`, só o
  `AguardandoColeta`), `Conserto` as três posições do Setor, `Expedicao` as cinco do local de expedição; `Expedido` e
  `Perdido` não têm. Um estorno devolve a parte com a data original. `paradoDesde` é a menor chegada entre as partes que
  contam (C5: tudo menos `Montado`, `Expedido`, `Perdido` e o "a iniciar" de nó com filhos) da Peça **e dos descendentes
  dela**. O livro, as criações dos Agrupamentos, o planejado, o separado, os materiais e o "a repor" por Peça saem de
  uma consulta cada para todas as Peças.
- `complicacoes` (C8), no máximo uma por código, nesta ordem: `MaterialPendente`, `AguardandoLiberacao`,
  `AguardandoDecisao`, `EmConserto`, `MontagemIncompleta`, `ARepor`; o `texto` é curto e pronto para exibir. Peça sem
  nenhuma traz `[]`. O "a repor" marca só a Peça da baixa ou da reclamação, não as irmãs do Pedido.
- `embalagem.vale` e `embalagem.podeMarcar` são os da regra 40; `emProducao` é o "faltam N" das sete posições de
  produção, **sem** o local de expedição.
- Sem erro de negócio próprio: a resposta é `200`, e `401` sem sessão.
- `POST /estrutura/{id}/embalagem` *(Qualidade, PCP, Administrador — C17)* — corpo `{ "embalado": true }` marca e
  `{ "embalado": false }` desmarca; **`204`** em sucesso, sem corpo. Grava uma linha em `dbo.Embalagem` (só de inclusão), na
  transação da execução. Os outros perfis recebem o `403` do `[Authorize(Roles)]`, sem corpo. A pausa do Pedido **não**
  recusa. Recusas, nesta ordem, no contrato `{ erro, mensagem }` da Execução (o `404` sem corpo):
  - `400 CorpoInvalido` — `embalado` ausente ou nulo;
  - `404` — nó inexistente;
  - `409 PedidoFechado` — Pedido `Concluido` ou `Cancelado` (checado antes do Item, como nas escritas da expedição);
  - `400 NaoEhPeca` — o nó é um Item: «{nome} é um Item: só a Peça é embalada.»;
  - ao marcar, `409 ProducaoNaoTerminou` — a condição de C18 não vale (há unidade nas sete posições de produção, ou
    nenhuma no local de expedição). **O `faltam` da spec não é campo do corpo: é a própria frase da `mensagem`**,
    «Faltam {N} em produção.» (decisão P1), com `N` a quantidade nas sete posições de produção;
  - ao marcar, `409 JaEmbalado` — o "Embalado" já **vale** (regra 40): «Esta Peça já está embalada.» Se a última linha é
    `Marcar` mas deixou de valer, marcar de novo é permitido;
  - ao desmarcar, `409 NaoEmbalado` — o "Embalado" não vale agora (inclusive quando a marca sumiu sozinha): «Esta Peça não
    está embalada.»

```jsonc
// POST /estrutura/812/embalagem   { "embalado": true }   → 409 se faltar produção
{ "erro": "ProducaoNaoTerminou", "mensagem": "Faltam 3 em produção." }
```

## KPIs

- `GET /kpis/tempo-por-setor?de=&ate=`
- `GET /kpis/tempo-por-pedido?de=&ate=`

> Este rascunho é ponto de partida para a Fase 0/1 do roadmap — refinar contratos
> (request/response DTOs) já dentro do Claude Code, caso a caso, conforme cada
> caso de uso for implementado.
