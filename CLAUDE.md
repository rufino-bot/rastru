# CLAUDE.md

Contexto para o Claude Code trabalhar neste repositório. Leia isto antes de qualquer
tarefa; para detalhes de domínio, arquitetura e roadmap, vá para a pasta `specs/`.

## Sobre o projeto

Sistema de rastreamento de peças dentro da fábrica: do cadastro do Pedido até a entrega
para a Expedição, passando pela estrutura recursiva de Peças/Itens, pela passagem por
Setores de produção, pela separação de Materiais e pelo Relatório Dimensional (com
possibilidade de abrir Retrabalho em caso de reprovação).

A fonte da verdade do domínio e das decisões já tomadas é a pasta `specs/`. Não
re-decida algo que já está resolvido lá sem perguntar antes.

## Stack

- **Backend**: .NET (C#), ASP.NET Core Web API
- **Frontend**: React + TypeScript (Vite), responsivo/mobile-first (uso em Android via navegador, sem PWA offline no MVP — o PWA mínimo para notificação push, sem cache de API, é a Fase 3C de `specs/06-roadmap-mvp.md`)
- **Banco**: SQL Server, numa VPS paga com domínio próprio
- **Auth**: login próprio (usuário/senha) + JWT, com perfis (Operador, Separador, Movimentador, PCP, Qualidade, Gestão, Administrador — o Movimentador passa a existir na Fase 3, e o Separador é o Almoxarifado renomeado na Fase 4)
- **CI/CD**: CI no GitHub Actions (`.github/workflows/ci.yml`) desde 2026-11-25; imagem única de container e Compose com Caddy (parte 2, `Dockerfile` e `deploy/`) verificados no job `imagem` do CI; CD (HML e PRD) em desenho — ver `docs/superpowers/specs/2026-11-25-ci-cd-design.md`

## Mapa da pasta `specs/`

Leia o arquivo relevante para a tarefa em questão antes de codar — não é preciso carregar
todos de uma vez.

| Arquivo | Quando ler |
|---|---|
| `00-visao-geral.md` | Objetivo do sistema, escopo, perfis de usuário |
| `01-dominio-e-regras-de-negocio.md` | Antes de tocar em qualquer regra de negócio — glossário e regras numeradas |
| `02-modelo-de-dados.sql` | Fonte de verdade do schema do banco |
| `03-arquitetura-tecnica.md` | Estrutura de camadas, EF Core, autenticação, hospedagem |
| `04-fluxos-de-usuario.md` | Antes de implementar uma tela/fluxo — passo a passo por perfil |
| `05-api-endpoints.md` | Antes de criar/alterar um endpoint |
| `06-roadmap-mvp.md` | Para saber em que fase estamos e o que vem a seguir |

## Ordem de implementação

Seguir as fases de `06-roadmap-mvp.md` em sequência (Fase 0 → 6). Não implementar
funcionalidade de uma fase mais avançada antes da anterior estar concluída, mesmo que
pareça simples — a ordem existe para manter escopo fechado por etapa.

As exceções são as que o próprio `06-roadmap-mvp.md` declara por escrito, e são várias (as que seguem). A
**Fase 3D — Ajustes pós-verificação da Fase 3** é executada **antes da 3B** (decisão de
2026-09-28). A **Fase 3C — Notificação push** é executada **depois da Fase 5**, porque o fluxo ponta
a ponta vem primeiro e o push é reforço de uma lista de tarefas que precisa existir antes. A posição
da 3C em relação à Fase 6 ficou em aberto até 2026-11-19, quando a Fase 6 passou a vir **antes** dela (ver o
fim desta seção). Depois da 3D, a ordem é: filtros da demanda (a fila
do Setor, as Tarefas e a lista de Pedidos, mais a ação em lote) → Fase 1F → Fase 3B (decisão de
2026-09-28, oficializada em 2026-09-29; ver a nota "Ordem depois da 3D" na seção "Fase 3D" e a seção
"Filtros da demanda e ação em lote" de `06-roadmap-mvp.md`). A terceira: o **import da estrutura a
partir do CAD (BOM)**, que era "fora das fases", executa **depois da 1F e antes da 3B** (decisão de
2026-10-02, porque a 3B mexe em montagem e o import não depende dela; ver a seção «Import da estrutura
a partir do CAD» de `06-roadmap-mvp.md` e a spec
`docs/superpowers/specs/2026-10-02-import-de-estrutura-do-bom-design.md`). O import foi concluído e
mesclado em 2026-10-08 (rufino-bot/rastru#31). A quarta: a **data de entrega do Pedido** executa
**depois do import e antes da 3B** (decisão de 2026-10-08, porque não depende de Kit nem de montagem;
ver a seção «Data de entrega do Pedido» de `06-roadmap-mvp.md` e a spec
`docs/superpowers/specs/2026-10-08-data-de-entrega-do-pedido-design.md`). A data de entrega foi concluída
e mesclada em 2026-10-09 (rufino-bot/rastru#32). A **Fase 3B** veio em seguida, concluída e mesclada em
2026-10-14 (rufino-bot/rastru#33; spec
`docs/superpowers/specs/2026-10-09-fase-3b-kit-e-montagem-design.md`). A **Fase 4** veio em seguida,
concluída e mesclada em 2026-10-20 (rufino-bot/rastru#34; spec
`docs/superpowers/specs/2026-10-16-fase-4-separacao-de-materiais-design.md`). A **Fase 5** foi partida em
três em 2026-10-20: **5A** (aferição, expedição e fechamento), **5B** (perda e reposição) e **5C** (as pontas do
Kit que a 3B deixou), cada uma com spec, plano e PR próprios e **nesta ordem** — a partição não é exceção à
sequência, é a própria Fase 5, e a 3C continua depois dela. A **5A** foi concluída e mesclada em 2026-11-03
(rufino-bot/rastru#35; spec
`docs/superpowers/specs/2026-10-20-fase-5a-afericao-expedicao-e-fechamento-design.md`); a seguinte é a
**5B**, que o usuário partiu em duas em 2026-11-04, cada uma com spec, plano e PR, nesta ordem: **5B-1** (perda e
descarte; spec `docs/superpowers/specs/2026-11-03-fase-5b1-perda-e-descarte-design.md`, aprovada em 2026-11-04, e
planos `docs/superpowers/plans/2026-11-04-fase-5b1-backend.md` e `…-fase-5b1-front.md`) e **5B-2** (reposição: Pedido
de Retrabalho e nó pronto). A **5B-1** foi concluída e mesclada em 2026-11-05 (rufino-bot/rastru#36): a
regra 38 de `specs/01`, as rotas de `specs/05`, o `db/alter-fase-5b1.sql` e o módulo `web/src/baixas/`, descrito na
seção «Interface» (o "Dar baixa" do nó, o "Matar" do cartão da expedição, o "Descartar" da sobra da Fila, o "Descartar
tudo" do Pedido e do Agrupamento e a seção "Baixas"); a seguinte é a **5B-2**, que **tem spec**
(`docs/superpowers/specs/2026-11-05-fase-5b2-reposicao-design.md`, aprovada em 2026-11-06) e dois planos
(`docs/superpowers/plans/2026-11-06-fase-5b2-backend.md` e `…-fase-5b2-front.md`) e foi **concluída e mesclada em
2026-11-12** (rufino-bot/rastru#37): a regra 39 de `specs/01`, as rotas de `specs/05`, o `db/alter-fase-5b2.sql` e o
módulo `web/src/retrabalho/`, descrito na seção «Interface» (o "Abrir retrabalho", a seção "Reclamações", a seção
"Retrabalhos", o "Não repor" e o "Usar a sobra"). A conferência do usuário no navegador foi feita em 2026-11-10 e a
review de branch inteira, em 2026-11-12, consertada antes do merge. Os ajustes da conferência (F1 a F5) entraram no mesmo
PR, mas **só o F1 (a cascata do pronto) e o F2 (o painel do "Não
repor" na largura da linha) são da 5B-2**; o F3 (os grupos "Em {Setor}" de Tarefas recolhidos), o F4 (a Fila do Setor e as
Tarefas pelo prazo de entrega do Pedido) e o F5 (as frases do login) **não são**, e vieram junto por decisão do usuário
(2026-11-10). A seguinte foi a **5C** (spec `docs/superpowers/specs/2026-11-12-fase-5c-pontas-do-kit-design.md`;
planos `docs/superpowers/plans/2026-11-12-fase-5c.md` e `…-fase-5c-ajustes-da-conferencia.md`), **concluída e
mesclada em 2026-11-16** (rufino-bot/rastru#38): o Kit conta só conjuntos completos e o resto é sobra, a baixa usa a
mesma sobra, a recusa `PaiComConjuntoAEspera` e a guarda `PaiJaIniciado` definitiva (regras 24, 25, 30, 38 e 39 de
`specs/01`), sem mudança de schema. A conferência do usuário no navegador e a review de branch inteira foram feitas em
2026-11-16. Os três ajustes da conferência (F1 a F3: o "faltam N" da linha do filho na Fila, o código na prévia da baixa
e o pai sem nada a iniciar fora de "Aguardando montagem", com a sobra em montagem por Setor) **não são da 5C** e vieram
no mesmo PR por decisão do usuário. Com ela, **a Fase 5 está concluída**. A seguinte, por decisão do usuário de 2026-11-17 (mais uma exceção
declarada em `06-roadmap-mvp.md`), é a **miniatura isométrica do sólido** (spec
`docs/superpowers/specs/2026-11-17-miniatura-do-solido-design.md`; plano
`docs/superpowers/plans/2026-11-17-miniatura-do-solido.md`), **concluída e mesclada em 2026-11-17**
(rufino-bot/rastru#39): a miniatura PNG desenhada no navegador e enviada com o STL, o "Gerar miniatura" para o
Componente que já tinha sólido, a miniatura pendente no import do BOM e o `miniaturaVersao` nos DTOs, com o
`db/alter-miniatura.sql`. A conferência do usuário no navegador foi feita **só no PC**, em 2026-11-17; o teste no
**Android** (o teto de 5 s da C14) ficou **pendente** por decisão dele, e nenhum corte de desempenho foi decidido
(nota de emenda na C14 da spec). A seguinte foi o **Panorama** (spec
`docs/superpowers/specs/2026-11-17-panorama-design.md`; planos `docs/superpowers/plans/2026-11-17-panorama.md` e
`…-panorama-ajustes-da-conferencia.md`), **concluído e mesclado em 2026-11-19** (rufino-bot/rastru#40): a tela
`/panorama`, o `GET /panorama`, o "Embalado" (regra 40 de `specs/01`, `dbo.Embalagem` só de inclusão) com o
`db/alter-panorama.sql`, e as primitivas `CabecalhoOrdenavel`, `IntervaloDeDatas` e `CampoDeCaixa`. A conferência do
usuário no navegador foi feita **só no PC**, em 2026-11-18; o **celular** (os cartões, o seletor de ordem, o calendário,
o toque na caixa) e o painel "Dar baixa" com o `CampoDeCaixa` ficaram **não conferidos**, e o tempo do `GET /panorama`
falta medir com a fábrica carregada antes do primeiro uso real. O ajuste da faceta longa do `FiltroDeDemanda`
("Mostrar todos os N") veio no mesmo PR e vale para as seis telas que o usam. A miniatura e o Panorama vieram
**antes da 3C**. Por decisão do usuário de 2026-11-19 (D1 da spec `docs/superpowers/specs/2026-11-19-fase-6a-visao-ao-vivo-design.md`), a **Fase 6** vem **antes da 3C** e se parte em **6A** (visão ao vivo) e **6B** (histórico), nesta ordem, cada uma com spec, plano e PR próprios. A **6A foi concluída e mesclada em 2026-11-19** (rufino-bot/rastru#41; planos `docs/superpowers/plans/2026-11-19-fase-6a.md` e `…-fase-6a-ajustes-da-conferencia.md`): a idade das partes do lote, o "Parado há" e as complicações no Panorama, com o cache incremental `CacheDasIdades`, e a rota `GET /pedidos/{id}/andamento` com a seção «Onde está travando» da tela do Pedido, sem mudança de schema. A conferência do usuário no navegador foi feita em 2026-11-19, no PC e no celular (o Panorama, a seção «Onde está travando», o Pedido concluído e o perfil `operador`), e gerou os ajustes F1 a F3 (seção 11 da spec); a review de branch inteira foi feita no mesmo dia, e o fix wave dela entrou no mesmo PR. Ficaram **pendentes**: a trilha com Roteiro de 8 passos ou mais, que não foi vista na tela, e o tempo do `GET /panorama` com a fábrica real (medido só na máquina de dev). A seguinte é a **6B** (histórico), antes da 3C. A miniatura no chão de fábrica (Fila, Tarefas, Separação e
Expedição) fica para **depois do Panorama**. O "Descartar Peça ou Item
em Pedido rodando", marcado **obrigatório antes do primeiro uso real**, foi cumprido pelo merge da **5B-1** (a baixa
`tudo` de `Descarte` e o "Descartar tudo").

Mais uma exceção, por decisão do usuário de 2026-11-25 (D3 da spec
`docs/superpowers/specs/2026-11-25-ci-cd-design.md`): o **CI e o CD vêm antes da 6B**, em quatro partes, cada uma com
plano e PR próprios e nesta ordem — **CI**; **aplicação pronta para container**; **HML no ar**; **PRD** (esta só quando o
usuário decidir). A **parte 1 (CI)** foi concluída e mesclada em 2026-11-25 (rufino-bot/rastru#42), e a **parte 2 (aplicação
pronta para container)** em 2026-11-26 (rufino-bot/rastru#43; plano `docs/superpowers/plans/2026-11-25-cicd-parte-2-container.md`):
o `Dockerfile`, o SPA servido pela API, o `GET /api/saude`, o `ForwardedHeaders`, as migrações versionadas, o `banco preparar`
e os comandos de senha, a massa de vitrine, o `deploy/` e o job `imagem`. A seguinte é a **parte 3 (HML no ar)**, que depende
de o usuário contratar a VPS. A **6B continua depois** delas. A decisão reabre o "CI/CD fora do MVP" que a seção «CI/CD» de
`specs/03-arquitetura-tecnica.md` trazia, e a exceção também está escrita em `specs/06-roadmap-mvp.md`.

## Como este projeto executa plano — o gate de review não é opcional

Task de plano executa pelo fluxo de **`superpowers:subagent-driven-development`**, inteiro:

> **implementer → task review (conformidade com a spec + qualidade) → fix pass para
> Critical/Important → re-review** → só então a task é marcada completa. No fim da branch, a review
> de branch inteira, no modelo mais capaz.

**Invoque a skill.** Despachar implementer direto pela ferramenta de agente, sem o gate, é como a
qualidade se perde — e já se perdeu. O recorte exato, remedido em 2026-08-27 contra os artefatos do
ledger e o `git log`:

- **Tasks 1 a 6 da Fase 1C tiveram review.** A 1 tem "review APROVADA" registrada
  (`historico/05-fase-1c.md:681`), sem re-review; o `task-2-report.md` **é** o relatório de review da
  2; as 3 a 6 têm par `-review-brief` / `-review-report` em disco.
- **A Task 7 não teve review, e isso está certo:** delta de teste zero (457/457 em 3 execuções) e
  verificada ponto a ponto, com a decisão escrita no ledger na sessão da época
  (`historico/05-fase-1c.md:63-64`). Cai exatamente na segunda exceção da seção abaixo.
- **As Tasks 8 a 12 não tiveram nenhuma, e *não existe decisão registrada de parar*.** É esta a
  deriva: **15 commits, 2.711 linhas** já commitadas sem gate, achada pelo usuário em 2026-08-25.
  (O número que este parágrafo trazia antes — 3.009 linhas em 16 commits — media de a Task 7 em
  diante, e a 7 não é deriva.)

**A deriva foi fechada, e o fecho é o argumento a favor do gate:** as Tasks 10-12 receberam review
retroativa, que achou **8 Important** que a verificação do controlador não tinha achado; as Tasks 13
e 14 rodaram o fluxo inteiro. Na 13 a review achou duas afirmações falsas em spec que **nenhum teste
quebraria** (o delta de teste da task era zero); na 14, quatro rodadas seguidas acharam afirmação
inflando o rigor do processo na descrição de um PR que ia a repositório **público**.

### Pular a review exige justificativa ESCRITA, e de uma classe estreita

Não é proibido pular. É proibido pular **em silêncio**. A justificativa vai no ledger **e** no
relatório da task — se ela existe só na cabeça de quem decidiu, o próximo a retomar lê como deriva,
e é indistinguível dela. As classes que justificam:

- **Task cujo produto não é código.** Verificação manual, decisão de desenho, levantamento — o
  produto é o relatório, e revisar um relatório é lê-lo, não abrir um gate.
- **Delta zero verificado ponto a ponto** pelo controlador, com o "ponto a ponto" escrito.
  (Exemplo real, e o **único** desta fase: a Task 7 — ver acima.)

Fora dessas, a review acontece.

**Cuidado com a primeira classe: ela é a mais fácil de invocar errado.** Até 2026-08-27 este
parágrafo citava a Task 12 da Fase 1C como exemplo dela ("produto foi evidência de navegador e três
decisões"). A medição desmentiu: o relatório da Task 12 **não registra dispensa nenhuma**, e ela caiu
na review retroativa das 10-12 — ou seja, era deriva, não exceção, e a review posterior achou coisa
de verdade no escopo dela. A classe continua válida; o que não valia era o exemplo. **Se você for
invocar esta exceção, escreva a justificativa ANTES, no ledger e no relatório** — justificativa
reconstruída depois é indistinguível de racionalização.

### O que NÃO conta como review

- **A verificação do controlador.** Quem escreve o brief remede a mutação que mandou medir e confere
  contra as premissas que estabeleceu — mesmo ponto cego do implementer sobre o que ninguém pensou
  em olhar. É complemento, nunca substituto. A prova de que o ângulo externo acha o que o interno
  não acha está na Fase 1C: a verificação em navegador pegou um descumprimento de spec que **362
  testes verdes** não pegavam.
- **Review pequena e sem escopo definido.** O escopo é o diff da task, com a **base registrada antes
  de despachar o implementer** — nunca `HEAD~1`, que trunca task de múltiplos commits em silêncio.
  Gere o pacote com o `scripts/review-package BASE HEAD` da skill e passe o caminho ao revisor; o
  diff nunca entra no contexto do controlador.
- **Achado de review executado sem medir.** Recomendação de revisor se remede: três vezes na Fase 1C
  uma proposta concreta de review não sobreviveu à medição de quem foi executá-la.

### Conferência no navegador vem antes da review de branch, e quem a faz é o usuário

**Regra do usuário (2026-10-07):** se o plano tem task de conferência no navegador, a **review de branch
inteira não é despachada até que o usuário faça essa task**. Nas palavras dele: *"se tiver task pedindo
conferência no navegador, não dispare a review de branch até que eu faça a task. Se algo mudar, a task
perde parte do valor"*.

- **A task é do usuário.** Captura feita por agente, com Playwright ou Chromium na nuvem, prepara a
  conferência: mostra as telas, aponta o que olhar e serve de evidência. Ela **não** substitui a conferência
  do usuário, e não destrava a review de branch.
- **A ordem é:** as tasks de código com as reviews de cada uma, depois a conferência do usuário no
  navegador (o controlador para e avisa que chegou nela), as decisões dele, a review de branch e, por
  último, o fix wave.
- **De onde veio a regra:** no import do BOM, a verificação no navegador foi feita por agente, na nuvem. A
  review de branch foi despachada logo depois, sem esperar a conferência do usuário.

## Banco de dados — regra importante

`specs/02-modelo-de-dados.sql` é a **fonte de verdade** do schema. O mapeamento do EF
Core é *Database First*: o schema nasce no `.sql`, não em migrations do EF. Se uma
tarefa exigir mudança de schema:

1. Alterar `02-modelo-de-dados.sql` primeiro.
2. Acrescentar um script idempotente `db/migracoes/NNNN-descricao.sql` (C10 da spec
   `docs/superpowers/specs/2026-11-25-ci-cd-design.md`): número de quatro dígitos, minúsculas e hífens. `GO` é
   permitido (o migrador separa os lotes, e o script inteiro roda numa **única transação**, com o nome anotado em
   `dbo.MigracaoAplicada` na mesma transação). Não é suportado script que não roda em transação (`ALTER DATABASE`,
   `BEGIN`/`COMMIT` próprios) nem `GO <n>`. A 0001 é a exceção sem `GO`. Os `db/alter-*.sql` existentes ficam como
   estão; as mudanças de schema daqui em diante vão para `db/migracoes/`.
3. Atualizar o mapeamento EF Core a partir do novo schema.
4. Refletir a mudança em `01-dominio-e-regras-de-negocio.md` se for regra de negócio.

Nunca deixe o EF Core criar/alterar tabelas por conta própria via `Add-Migration` a
partir do zero.

## Convenções de nomenclatura

- **Nomes de domínio em português**, espelhando exatamente o DDL: `Pedido`, `Agrupamento`,
  `EstruturaItem`, `Componente`, `Material`, `Setor`, `Usuario`, `Perfil`,
  `RelatorioDimensional`, `RelatorioDimensionalAvaliacao`, `Expedicao`, `Perda`, etc. Não
  traduza entidades de negócio para inglês — isso cria divergência entre código, banco e
  as specs.
- **Nomes técnicos/padrões de projeto em inglês**: `Repository`, `UseCase`, `DTO`,
  `Controller` (ex.: `PedidoRepository`, `AbrirRetrabalhoUseCase`).
- Siga a estrutura de camadas descrita em `03-arquitetura-tecnica.md`
  (`Domain` / `Application` / `Infrastructure` / `Api`).

## Convenção de citação em comentário e prosa

Vale para código (comentário) e para prosa de `specs/`, plano ou ledger — não é regra de domínio
nem de interface, por isso vive numa seção própria em vez de dentro de "Interface" ou dos
invariantes de negócio.

**A regra:** cite o alvo **pelo nome** — o texto do `it(...)`, o nome da função, da constante, da
variante, da regra de negócio — **nunca** por `arquivo.ext:NN` nem por distância relativa ("quatro
linhas acima").

**O motivo é o modo de falha, não o número ficar errado.** Medido em 2026-09-02, na re-review da
Task 8b da Fase 2: um comentário citou um teste por número de linha; o número **era verdade quando
foi medido, no commit anterior**, e o **próprio commit** que o escreveu já tinha inserido 140
linhas acima dele — a citação nasceu já apontando para outra coisa. O número continuava apontando
para uma linha que **existe**, com outro conteúdo, então quem for atrás acha algo plausível e não
percebe que está lendo a coisa errada. Um nome, quando o alvo é renomeado, **não é achado pelo
`grep`** — quebra alto em vez de degradar em silêncio. Na mesma passada, "quatro linhas acima" já
tinha virado seis, porque um comentário entrou no meio.

**Escopo, com honestidade — para esta regra não virar afirmação falsa sobre si mesma.** Medido em
2026-09-07, no fix pass da review de branch da Fase 2, com
`grep -rE "[A-Za-z0-9_./-]+\.(cs|ts|tsx|css|sql|json|md|html):[0-9]+" web/src/ src/ tests/`:
restam **37 ocorrências** do tipo `arquivo.ext:NN` (**35 citações distintas** — o mesmo texto
repetido em dois lugares conta uma vez só). **Diga sempre qual das duas métricas é.** As duas são
legítimas e trocar uma pela outra no meio de um conserto é o próprio defeito que esta seção
descreve: a review de branch da Fase 2 recomendou corrigir o número daqui de 43 para 48, o que
trocava *distintas* por *ocorrências*, e a recomendação não sobreviveu à medição.

As 37 são **todas anteriores à Fase 2**: a contagem de cada arquivo que ainda tem citação bate, ao
número, com a do commit em que a Fase 2 começou (`9ec40e6`). Não são isentas por serem antigas —
são **passivo não varrido**, e a decisão de não varrê-lo é de **escopo**, não de mérito. Nenhuma
aponta para arquivo ausente ou linha além do fim do arquivo — mas isso **não prova que estão
certas**: o modo de falha medido acima é do tipo "a linha existe e aponta para outra coisa", que
nenhuma varredura barata alcança.

**A outra forma proibida — distância relativa — NÃO tem contagem, e a ausência é de método, não
de zelo.** "Quatro linhas acima", "o teste anterior", "o par positivo do teste acima" não têm
forma léxica que um `grep` ache: qualquer padrão que as pegue devolve prosa legítima junto, e
qualquer padrão estreito o bastante para não devolver lixo deixa passar a próxima redação. Então
o número acima (37 / 35) mede **só** `arquivo.ext:NN`, e dizer "restam 37" sem esta ressalva
reporia, um nível abaixo, a moldura que o parágrafo
*"A redação anterior desta seção era ela própria o defeito"* existe para denunciar — o passivo
contado absorvendo em silêncio o passivo não contado. A Fase 2 escreveu citações dessa forma e as
converteu em **duas rodadas** — o fix pass da review de branch achou um grupo, e a re-review dele
achou outro, no mesmo arquivo em que o fix já havia convertido a irmã. Não se dá total aqui **de
propósito**: contar esta forma exigiria o mesmo `grep` que o parágrafo acaba de declarar
impossível, e um número obtido assim seria estimativa apresentada como medição — exatamente o que
esta seção proíbe. Que a segunda rodada tenha achado o que a primeira deixou é a evidência do
ponto: a forma não se fecha por varredura, só por leitura.

Uma delas, na re-review, era pior que distância: `CriarPecaTests` dizia "o teste anterior montava
um Pedido solto" querendo dizer **a versão anterior daquele mesmo teste**, não um teste vizinho —
quem olha para cima acha `Agrupamento_inexistente_da_404` e reconstrói o argumento errado. Citação
temporal escrita como se fosse espacial é a variante mais enganosa da família, porque o leitor
encontra um alvo plausível.

**A redação anterior desta seção era ela própria o defeito, e vale registrar por quê.** Ela dizia
"43 citações" e depois, em presente, "as 43 do código" — um número congelado que virava isenção
permanente. Duas coisas nela estavam erradas. O número: no próprio commit que o escreveu
(`2ed444a`), o mesmo `grep` acima dá **44 distintas / 48 ocorrências**, então ele já nasceu
desatualizado. E a moldura: o passivo "herdado" absorvia em silêncio as **11 citações que a própria
Fase 2 escreveu** — justamente as que a regra alcança, já que ela vale para texto novo. O fix pass
da review de branch converteu as 11 para nome, e é por isso que a contagem voltou ao valor da base.

**A medição acima cobre só os diretórios de código.** A prosa foi medida à parte, em 2026-09-06, e
só em parte:
`grep -rE "[A-Za-z0-9_./-]+\.(cs|ts|tsx|css|sql|json|md|html):[0-9]+" specs/ CLAUDE.md` acha **5**
ocorrências — uma em `specs/01-dominio-e-regras-de-negocio.md`, que cita `ReceitaPadraoUseCase.cs`
por número de linha, e quatro no próprio `CLAUDE.md`, que citam `historico/05-fase-1c.md` e
`db/seed.sql` assim. **Nenhuma foi consertada**, por escolha de escopo — a regra vale para texto
novo. A prosa dos planos (`docs/superpowers/`) e a do ledger (`.superpowers/`) continuam **não
medidas**. **Remedido em 2026-10-13**, com o mesmo comando: **3** ocorrências, a de `specs/` e duas do
`CLAUDE.md`, ambas para `historico/05-fase-1c.md`. As duas citações de `db/seed.sql` saíram quando o
parágrafo dos usuários de perfil foi reescrito, porque o texto novo cita pelo nome. Não foram
consertadas por uma varredura.

- A regra vale para texto **novo**; **não** existe mandato para varrer nem consertar as que já
  estão lá — as 37 do código nem as 5 da prosa. Os dois números são a medição de uma data, não uma
  cota: quem os reescrever remede antes, e diz a métrica.
- **Não existe guarda executável** para isto, e uma guarda que checasse só "arquivo existe / linha
  existe" passaria verde exatamente no caso que motivou a regra — falso conforto pior que nenhum.
- Se um dia alguém quiser fechar isso de verdade, a guarda teria de comparar o **conteúdo** citado
  (o nome ainda existe? ainda nomeia a mesma coisa?), não a existência da linha — permanece **não
  resolvido**.

## Interface (a partir da Fase 1D)

O padrão visual e de interação nasceu na Fase 1D e vale para **toda tela nova**. A spec de origem é
`docs/superpowers/specs/2026-08-06-fase-1d-ui-e-ux-design.md`.

- **Tela nova começa por `<Pagina titulo="…">`**, dentro da rota de layout do `AppShell` em
  `web/src/App.tsx`. Não escreva container próprio, e nunca `min-h-screen` numa tela — quem faz isso
  é o shell. As duas exceções são `LoginPage` e `TelaCarregando`, ambas por renderizarem **fora**
  do shell (a segunda substitui o `AppShell` inteiro enquanto a sessão ainda carrega, em
  `ProtectedRoute`) — não numa terceira tela nova. A `Pagina` também escreve o título da aba, a partir
  do texto renderizado do `<h1>` ("{título} · Rastru", e só "Rastru" sem texto), e a tela nunca escreve
  `document.title`; as duas exceções acima, por não usarem `Pagina`, ficam com o "Rastru" do `index.html`.

  **Cadastro não fica no topo da tela** (desde a Fase 1F, spec
  `docs/superpowers/specs/2026-09-06-fase-1f-cadastro-sob-demanda-design.md`). Um bloco de campos
  logo abaixo do `<h1>` se lê como filtro, não como cadastro — e foi assim que o defeito apareceu,
  com o cadastro de Componentes **acima** da barra de busca de verdade. A tela abre em leitura; a
  ação de escrita é um `Botao` no `acao` da `Pagina`, e ele abre um `PainelDeEscrita` (ver o bullet
  dele). As cinco telas que tinham o formulário no topo — `SetoresPage`, `MateriaisPage`,
  `ComponentesPage`, `PedidosPage` e `AgrupamentoDetalhePage` — passaram a isso na Fase 1F. **Ficaram
  de fora, por decisão escrita** (seção "Fora de escopo" daquela spec), `PedidoDetalhePage` e
  `ComponenteDetalhePage`: nelas o formulário de cadastro fica numa seção com `<h2>` próprio, não
  logo abaixo do título, e o defeito é bem menor. Não são modelo para tela nova. (Ficar de fora vale
  para o formulário de Agrupamento da `PedidoDetalhePage`. A edição do próprio Pedido, que a página ganhou com a
  data de entrega, não é exceção: é um `PainelDeEscrita` aberto pelo `acao` da `Pagina`, como nas cinco
  telas.)
- **Não escreva campo, botão, banner de erro, item de lista, pílula, paginação, estado vazio ou
  estado de carregando à mão.** As primitivas estão em `web/src/components/` (`EstadoCarregando`
  inclusive). Se faltar uma, crie-a lá com teste próprio — não a embuta na tela. O `BannerDeErro`
  aceita `linhas` (um `<li>` cada, com a `mensagem` virando o título da lista) para o erro que traz
  várias causas de uma vez, como o arquivo do BOM com uma linha ruim por problema; erro de uma causa só
  continua sendo a `mensagem`.
- **Exceção deliberada: botão de chrome.** O código já contraria a proibição acima em cinco
  controles: os botões "Sair" e do hambúrguer do `AppShell` (que compartilham a constante
  `BOTAO_DO_CHROME`, dois deles anteriores à Fase 2), o alternador de expandir/recolher da
  `ArvoreDeEstrutura`, da Fase 2, o **seletor de linha** da `ArvoreDaImportacao`, do import da
  estrutura, e o **botão de grupo do menu** (`BotaoDoGrupo`, no `AppShell`), da conferência da Fase 5A.
  ("Controles", não "lugares": `grep -c "BOTAO_DO_CHROME" web/src/components/AppShell.tsx`
  devolve **4** — a declaração da constante e três usos dela: "Sair" do cabeçalho, hambúrguer, "Sair" do
  rodapé da gaveta; remedido em 2026-10-03, sem mudança, e de novo em 2026-11-03, sem mudança — o botão de
  grupo **não** usa a constante: ele monta as classes com `classesDoLink`, que já traz o `CONTROLE_BASE` e o
  anel de foco `marca`, para ganhar o destaque do link ativo. Os `<button>` da `ArvoreDeEstrutura` e da
  `ArvoreDaImportacao` **não** compartilham a constante, mas o comentário do primeiro a cita **pelo
  nome**, então um `grep -rn` sobre `web/src/` inteiro acha uma linha a mais — que é referência, não uso.
  O `grep -c` sobre `AppShell.tsx` é ancorado no arquivo da constante justamente por isso: a regra de
  citação quer que o nome apareça em mais lugares com o tempo, e uma contagem sobre a árvore inteira
  envelheceria a cada citação nova. **Medição de 2026-11-03** (a anterior, de 2026-10-03, dava 11 linhas):
  `grep -rn "<button" web/src --include=*.tsx | grep -v "\.test\."` devolve **13 linhas em 4 arquivos**
  (`AppShell`, `ArvoreDeEstrutura`, `ArvoreDaImportacao` e `Botao`), e a linha **não** é a unidade de uso:
  **6 são o elemento cru** — 4 no `AppShell`, 1 na `ArvoreDeEstrutura` e 1 na `ArvoreDaImportacao` —, 1 é
  o `<button>` da própria primitiva `Botao`, e 6 são comentário que cita a tag. **Remedido em 2026-11-17**, com o
  mesmo comando, depois do `CabecalhoOrdenavel`: **15 linhas em 5 arquivos**, e a conta por tipo é a mesma, com uma
  primitiva a mais — **6 são o elemento cru** (4 no `AppShell`, 1 na `ArvoreDeEstrutura` e 1 na `ArvoreDaImportacao`,
  **sem mudança**), **2 são `<button>` de primitiva** (o da `Botao` e o do `CabecalhoOrdenavel`, que **não** é exceção
  de chrome) e 7 são comentário que cita a tag; **remedido em 2026-11-17, depois da `PanoramaPage`, com o mesmo comando: as
  mesmas 15 linhas em 5 arquivos, sem mudança** (a tela usa só primitivas). Somando, são **seis**
  `<button>` crus, e "cinco" só é exato contando controles — o "Sair" do cabeçalho e o do rodapé da gaveta
  são o mesmo controle em dois breakpoints, e o `BotaoDoGrupo` é um elemento só, usado na barra e na gaveta.)
  Decisão do usuário (2026-08-29, na review da Task 7 da Fase
  2): aceitar a exceção e escrevê-la, não extrair uma primitiva. Essa decisão cobre os três primeiros
  controles. O **quarto**, o seletor de linha da `ArvoreDaImportacao`, foi enquadrado pela implementação,
  ao fazer a tela de conferência, e **aceito pelo usuário em 2026-10-07**, depois da verificação no
  navegador do import da estrutura: também fica sem primitiva. O **quinto**, o botão que abre e fecha um
  grupo do menu, entrou na conferência da Fase 5A, quando o menu de nove links virou quatro entradas, e foi
  **decidido pelo usuário em 2026-11-03**: `<button>` cru, sem primitiva, e **sem extrair o
  `AlternadorDeDisclosure`** nesta rodada.

  O motivo é técnico, e são **motivos diferentes** — a review da Task 7 errou ao tratá-los como o mesmo.
  Na `ArvoreDeEstrutura`: a primitiva `Botao` carrega peso de CTA que não serve a um controle de ícone —
  no mapa de variantes de `Botao`, mesmo a mais leve (`secundario`) traz `px-4 py-2`, e `primario` traz
  `px-5 py-2.5`; é padding de botão com rótulo, dimensionado para "Acrescentar filho"/"Editar"/"Excluir",
  não de um alternador de um caractere embutido na linha. No `AppShell`: a razão é outra — contraste do
  anel de foco sobre fundo escuro, que a `Botao` também não resolve, mas por um motivo que nada tem a ver
  com padding. Na `ArvoreDaImportacao`: a razão é uma terceira — o botão **é a linha**. Um `<button>` com
  `after:absolute after:inset-0` estica a área de toque por toda a linha da árvore (no celular, acertar só
  o texto é difícil), e a `Botao` traz borda e padding de botão com rótulo, que fariam a árvore inteira
  virar uma pilha de botões. O controle tem nome acessível (o código e a descrição do nó) e
  `aria-current` no selecionado, e o anel de foco mora no `::after`, para contornar a linha inteira e não
  só o texto do botão. No botão de grupo do menu: o mesmo contraste do `AppShell` — o anel de foco `marca`
  sobre o chrome escuro — e o destaque do grupo da rota atual, que é o do link ativo (fundo, tinta e peso, as
  `classesDoLink`). Ele é um *disclosure* de navegação (`aria-expanded` e `aria-controls`, com a lista de
  `NavLink` e `aria-current` no ativo), e **não** o padrão ARIA `menu`.

  **Limite da exceção**: vale só para controle de **chrome** — disclosure, navegação, ícone sem
  rótulo — nunca para ação de formulário nem para nada que a `Botao` já sirva. O seletor de linha da
  `ArvoreDaImportacao` só se sustenta como **navegação**: escolhe qual nó o painel
  mostra e não grava nada, e a ação da linha (a quantidade por pai) é um `Campo`, não um botão. Quem
  escrever o próximo caso deve considerar extrair um `AlternadorDeDisclosure` para os usos existentes —
  saída que o implementer propôs e que o usuário adiou, não descartou — e que ele adiou de novo, para o botão
  de grupo, em 2026-11-03.

  Por que escrever em vez de deixar como está: uma regra com cinco violações conhecidas e nenhuma
  exceção escrita produz deriva nos dois sentidos — quem a obedece cego acaba criando uma primitiva
  que ninguém quer, e quem só observa o código conclui que a regra não vale.
- **`data-testid` só quando o alvo não tem papel ARIA nem texto estável para achá-lo.** Não é
  atalho para fugir de `getByRole`/`getByText`: seletor por papel e nome acessível testa o que o
  leitor de tela vê, e um `data-testid` no lugar dele esconde regressão de acessibilidade. É
  aceitável quando o alvo é um **contêiner sem papel** que o teste precisa nomear — a `div` de uma
  linha ou do bloco de ações —, ou um elemento cujo papel existe mas **não distingue** (um `<form>`
  sem nome acessível numa tela que tem dois; um `<li>` entre dezenas).

  **A medição, em 2026-10-03:** `grep -rn "data-testid" web/src/ --include=*.tsx | grep -v "\.test\."`
  devolve **7 linhas em 5 arquivos**, e a linha do comando **não** é a unidade de uso — separá-las
  pede leitura. **6 são o atributo**, em 4 arquivos: `linha-no-`, `acoes-do-no-` e `passo-do-roteiro`
  na `ArvoreDeEstrutura`; `container-do-visualizador` na `VisualizadorDeSolido` (nomeia o `<div>`
  contêiner que recebe o `<canvas>` do Three.js — sem papel ARIA nem texto estável antes do clique em
  "Visualizar", quando o `<canvas>` com `aria-label` ainda não existe); `linha-importacao-` na
  `ArvoreDaImportacao` (nomeia o `<div>` de cada linha da árvore da conferência pelo caminho de índices,
  `0-1-0`: o `<button>` da linha tem papel e nome, mas o nome é o código e a descrição, **iguais** nas
  ocorrências repetidas do mesmo código, e distinguir as ocorrências é o que os testes de "mesmo código"
  precisam); e o `data-testid={testId}` do `PainelDeEscrita`, que é **repasse**: escreve o que recebe
  pela prop `testId` e, sem ela, não escreve nada. A sétima linha é um comentário da
  `AgrupamentoDetalhePage` que cita `painel-de-escrita` — referência, não uso.

  **O único consumidor do repasse** é o painel do nó da `AgrupamentoDetalhePage` (editar e
  acrescentar sub-Item), que passa `testId="painel-de-escrita"` para os testes da Fase 2 que já o
  achavam por esse identificador. Essa linha não aparece no comando registrado, porque o que ela
  escreve é a prop e não o atributo; quem quiser contá-la usa
  `grep -rn "testId=" web/src --include=*.tsx | grep -v "\.test\."` (1 linha, em 2026-10-01 e remedida
  em 2026-10-03, sem mudança). O identificador sobrevive por compatibilidade, não por falta de papel: o
  `<form>` do `PainelDeEscrita` tem nome acessível, e **painel novo não passa `testId`** — o "Nova Peça" e
  o "Importar BOM" do Agrupamento, o "Reimportar BOM" da conferência e os das quatro telas de lista
  são achados por `getByRole('form', { name })`. A prop não é atalho para fugir desta regra.

  Somando, os identificadores que chegam ao DOM são **6** (`painel-de-escrita` pelo repasse), um a mais
  que os **5** da medição anterior (2026-10-01, mesmo comando: "6 linhas em 4 arquivos", e antes dela
  2026-09-17: "5 usos em 3 arquivos", com `painel-de-escrita` escrito à mão); o que mudou desde então é o
  `linha-importacao-`, do import. A regra é escrita porque o segundo consumidor **já chegou** e nada no
  documento dizia quando o primeiro valia — mesmo desenho de risco da exceção do "botão de chrome",
  resolvido do mesmo jeito: escrevendo. A contagem é de uma data, não uma cota: quem a atualizar de novo
  remede com o mesmo comando, diz a data nova e diz quais linhas são atributo, repasse ou comentário.
- **Escolher um item de catálogo paginado usa `SeletorComBusca`** (`web/src/components/`, com
  teste próprio), não um `<select>` com a lista inteira — que não escala quando o catálogo tem mais
  itens do que cabe numa página. O gatilho é esse: catálogo paginado. Hoje tem **três** consumidores
  (duas telas e um painel), com **quatro** usos (medido em 2026-09-18 com
  `grep -rn "<SeletorComBusca" web/src --include=*.tsx | grep -v "\.test\."`, com três usos, e
  remedido em 2026-10-03 com o mesmo comando: quatro): na `AgrupamentoDetalhePage`, o painel
  "Nova Peça" (até a Fase 1F, o formulário de criar Peça fixo no topo) e o painel de acrescentar
  filho; na `ComponenteDetalhePage`, a receita padrão; e, desde o import da estrutura, o painel do
  Componente da conferência (`PainelDoComponenteDaImportacao`, em `web/src/importacao/`, o "Casar com
  outro Componente") — o bastante para nomear a primitiva certa, não para chamá-la de padrão já
  consolidado. Aceita `desabilitado` (trava o campo e não abre a lista), para o painel que a tela
  trava durante uma escrita em voo. O seletor não manda `ordem`, então recebe a padrão de
  `GET /componentes`, que **desde a Fase 1F é "Mais recentes"** (`Id` decrescente; antes era por
  código) — escolha explícita do usuário, decisão 9 da spec da 1F.
- **Formulário de escrita aberto sob demanda numa tela de leitura usa `PainelDeEscrita`**
  (`web/src/components/`, com teste próprio), aberto pelo botão do `acao` da `Pagina` — é o que a
  regra "cadastro não fica no topo", no bullet do `<Pagina>`, pede. Nasceu na Fase 1F, extraído do
  painel que a `AgrupamentoDetalhePage` escrevia à mão desde a Fase 2. Ele guarda o que não varia: a
  moldura, o `<h2>` com o nome da ação, ligado ao `<form>` por `aria-labelledby` (o form tem nome
  acessível e o teste o acha por `getByRole('form', { name })`), o subtítulo opcional, o `Cancelar`
  (que chama `aoFechar`, e fica desabilitado enquanto a prop `enviando` for verdadeira) e o foco
  inicial, dado na montagem ao primeiro controle do **conteúdo** — e não do `<form>` inteiro, onde o
  primeiro focável seria o próprio `Cancelar`. **Não** guarda os campos, o banner de erro de escrita
  nem o submit, que vêm como filhos, nem o estado aberto/fechado, que é `useState` da tela.

  **`enviando` é a requisição de escrita em voo** — o salvar e, onde existe, o "Reativar o
  existente" —, e todos os usos do painel a passam. `Cancelar` não cancela a requisição: com ele
  ativo, a resposta chegaria depois sobre o que estivesse aberto, e um sucesso fecharia um painel
  reaberto e apagaria o digitado. A recarga que vem depois da escrita não conta, com uma exceção
  conhecida: o painel do nó da `AgrupamentoDetalhePage` segura o `enviando` durante a recarga que
  segue um 409 de edição.

  **Quem devolve o foco ao fechar não é o painel**: é o hook `useDevolverFoco`
  (`web/src/hooks/`, com teste próprio), que a tela chama com o estado aberto/fechado e o botão que
  abriu o painel. O controle focado sai do DOM junto com o painel, e sem o hook o foco cairia no
  `<body>`. Ao fechar, por `Cancelar` ou por sucesso, o foco volta ao botão de origem, mas **só se
  tiver caído no `<body>`**: fechar um painel porque outro abriu não tira o foco do campo do painel
  novo. A origem é o botão do cabeçalho nas cinco telas de cadastro e na `PedidoDetalhePage` (o "Editar pedido"); no modo de edição da `SetoresPage`, é o
  "Editar" daquele setor, e o "Novo setor" do cabeçalho quando o "Editar" não volta com a recarga; a
  `MateriaisPage`, que ganhou a edição na Fase 4, faz o mesmo com o "Editar" do material e a reserva no "Novo
  material". Na `SeparacaoPage` a origem é o "Separar" do cartão, depois da recarga, e o título da tela quando o
  cartão saiu da lista (não falta mais nada); no `MateriaisDoNo`, é o "Editar materiais" do próprio bloco. Na
  `AgrupamentoDetalhePage`, o do "Nova Peça" devolve ao "Nova Peça" e o do "Importar BOM", ao "Importar
  BOM"; o painel do nó **não** devolve foco. Na `ConferenciaDeImportacaoPage` a origem **não** está no
  cabeçalho: é o "Reimportar" da faixa da Peça, que some enquanto o painel está aberto. Na `LiberacoesPage` a
  origem é o "Responder" do cartão, e o nome da Peça no cartão quando ele não volta; no `CartaoDaPeca` da expedição,
  o botão que abriu o painel (Aferir, Contar, Mandar para conserto, Pedir liberação, Matar, Expedir), e o nome da Peça
  quando a escrita o tira (a aferição registrada tira o "Aferir"); nas `RemessasRecentes`, o "Estornar remessa" da
  remessa, e o título da seção quando ele não volta. Nas baixas (Fase 5B-1): o "Dar baixa" do `PainelDoNo`, e o título
  do nó quando a baixa zera o que havia em produção; o "Descartar tudo" da `AgrupamentoDetalhePage` e da
  `PedidoDetalhePage`, e o título da tela quando o botão não volta; o "Descartar" da linha de sobra da
  `FilaDoSetorPage`, e, como o campo já vem na sobra inteira, a recarga costuma tirar a linha e o hook dela com ela: aí
  quem devolve o foco é a tela, ao título (o `<h1>` tem um `span` focável), pela linha do último painel de descarte aberto; e a seção "Baixas"
  (`HistoricoDeBaixas`), que devolve ao "Estornar" da baixa, ou ao título dela. Quando a escrita tira o **cartão** da lista (a última Peça
  expedida, a liberação respondida), o cartão e o hook dele se vão, e quem devolve o foco é a tela, ao título dela.
  Na reposição (Fase 5B-2): o "Registrar reclamação", o "Abrir retrabalho" e o "Usar a sobra" do cabeçalho da
  `PedidoDetalhePage` devolvem ao próprio botão (o "Abrir retrabalho" ao título da tela quando o botão não volta, e
  o "Usar a sobra" também); o "Não repor" da linha (`ReposicaoDaLinha`) devolve ao "Desfazer" que aparece, ou ao estado
  da linha; e a `SecaoDeReclamacoes`, ao "Estornar" da reclamação, ou ao título dela.
  Hoje o hook tem **vinte e três** chamadas em **dezessete** arquivos — dez telas (`ExpedicaoPage` não chama: o hook
  mora nos componentes dela) e sete componentes que não são tela: o `MateriaisDoNo`, o `PainelDoNo` e o
  `HistoricoDeBaixas`, do `PainelDoNo` da `AgrupamentoDetalhePage` e da `PedidoDetalhePage`, o `CartaoDaPeca` e as
  `RemessasRecentes`, da `ExpedicaoPage`, e a `ReposicaoDaLinha` e a `SecaoDeReclamacoes`, da reposição — (medido em
  2026-10-02 com
  `grep -rn "useDevolverFoco(" web/src --include=*.tsx | grep -v "\.test\."`, com cinco chamadas, e
  remedido em 2026-10-03 com o mesmo comando: seis, porque a `AgrupamentoDetalhePage` tem duas, e de novo em
  2026-10-07: sete, porque a `ConferenciaDeImportacaoPage` tem uma, de novo em 2026-10-09: oito, porque a
  `PedidoDetalhePage` tem uma, de novo em 2026-10-17: dez, porque a `SeparacaoPage` e o `MateriaisDoNo` têm uma
  cada, e de novo em 2026-10-22: treze, porque a `LiberacoesPage`, o `CartaoDaPeca` e as `RemessasRecentes` têm uma
  cada, e de novo em 2026-11-05: dezoito, porque o "Descartar tudo" deu uma chamada à `AgrupamentoDetalhePage`, que passou
  a três, e à `PedidoDetalhePage`, que passou a duas, e entraram o `PainelDoNo`, o `HistoricoDeBaixas` e a
  `FilaDoSetorPage` com uma cada, e de novo em 2026-11-07: vinte e três, porque a `PedidoDetalhePage` ganhou três
  (reclamação, abrir retrabalho e usar a sobra, e passou a cinco) e entraram a `ReposicaoDaLinha` e a
  `SecaoDeReclamacoes` com uma cada; a métrica é **linhas**, e as duas telas com mais de uma são a
  `AgrupamentoDetalhePage` e a `PedidoDetalhePage`):
  `SetoresPage`, `MateriaisPage`, `ComponentesPage`, `PedidosPage`, `AgrupamentoDetalhePage`,
  `ConferenciaDeImportacaoPage`, `PedidoDetalhePage`, `SeparacaoPage`, `LiberacoesPage`, `FilaDoSetorPage` e, fora das
  telas, o `MateriaisDoNo`, o `CartaoDaPeca`, as `RemessasRecentes`, o `PainelDoNo`, o `HistoricoDeBaixas`, a `ReposicaoDaLinha` e a
  `SecaoDeReclamacoes`. O usuário decidiu
  em 2026-10-01, depois da revisão da branch da 1F, o `Cancelar` travado durante o salvar e o foco
  devolvido ao botão que abriu o painel (na edição de setor, o "Editar" daquele setor); a
  implementação estendeu o `Cancelar` travado ao "Reativar o existente", devolve o foco só quando ele
  caiu no `<body>` e acrescentou a reserva do "Novo setor". A spec da 1F não tratava de nenhuma das
  duas regras, e do foco decidia só o da abertura.

  **Não é modal**, por decisão da spec da 1F: não fecha no `Escape` e não prende o foco — a tela
  continua utilizável, e a saída é `Cancelar` ou salvar. Registrado para não
  ser re-decidido como omissão. O erro de **escrita** mora dentro do painel; o de carga e o de ação
  de item da lista (Inativar/Reativar), fora dele. O botão do cabeçalho fica sob o mesmo
  `usePodeEscrever(recurso)` que o painel. Hoje tem **onze** telas consumidoras (sete escrevem o
  `<PainelDeEscrita` à mão e quatro só o usam por dentro de um componente: a `ConferenciaDeImportacaoPage`, pelo
  `PainelDoArquivoDoBom`, a `SeparacaoPage`, pelo `PainelDeSeparacao`, a `ExpedicaoPage`, pelos painéis do
  `CartaoDaPeca` e das `RemessasRecentes`, e a `FilaDoSetorPage`, pelo `PainelDeBaixa` da sobra), com **vinte e três**
  linhas de uso no código e **vinte e sete** painéis que a tela pode abrir (medido em 2026-10-01 com
  `grep -rn "<PainelDeEscrita" web/src --include=*.tsx | grep -v "\.test\."`, com seis linhas, remedido em
  2026-10-03 com o mesmo comando: sete, e de novo em 2026-10-07: sete, mas com outra composição — a linha do
  "Importar BOM" saiu da `AgrupamentoDetalhePage` e entrou no `PainelDoArquivoDoBom`, e de novo em 2026-10-09:
  oito, porque a `PedidoDetalhePage` ganhou o "Editar pedido", de novo em 2026-10-17: dez, porque entraram o
  "Editar materiais" do `MateriaisDoNo` e o "Separar material" do `PainelDeSeparacao`, e de novo em 2026-10-22:
  dezessete, porque entraram o "Responder" da `LiberacoesPage` e os seis da expedição — os cinco do `CartaoDaPeca`
  (`PainelDeAfericao`, `PainelDeContagem`, `PainelDeConserto`, `PainelDePedidoDeLiberacao` e `PainelDeRemessa`, uma
  linha em cada) e o das `RemessasRecentes`, e de novo em 2026-11-05: dezenove, porque entraram o `PainelDeBaixa` e o
  `PainelDeDescarteTotal`, uma linha em cada, e de novo em 2026-11-07: vinte e três, porque entraram os quatro da
  reposição, uma linha em cada, em `web/src/retrabalho/`; a métrica é **linhas**, não usos). As vinte e três linhas são
  oito nas telas — `SetoresPage` (novo e editar setor, no mesmo uso), `MateriaisPage` (novo e editar material, no mesmo
  uso, desde a Fase 4), `ComponentesPage`,
  `PedidosPage`, `PedidoDetalhePage`, `LiberacoesPage` e, duas vezes, a `AgrupamentoDetalhePage` (o painel "Nova
  Peça" e o do nó, editar e acrescentar sub-Item) — mais quinze em componentes: a do `PainelDoArquivoDoBom`, a do
  `MateriaisDoNo` (o "Editar materiais", dentro do `PainelDoNo` da `AgrupamentoDetalhePage`), a do
  `PainelDeSeparacao`, as seis da expedição, que moram em `web/src/expedicao/`, as duas de `web/src/baixas/` e as quatro de
  `web/src/retrabalho/` (`PainelDeAbertura`, `PainelDeReclamacao`, `PainelDeReaproveitamento` e `PainelDeNaoRepor`). Os
  vinte e sete painéis são os oito das
  linhas das telas (uma linha, um painel) mais os dois
  usos do `PainelDoArquivoDoBom` (o "Importar BOM" da `AgrupamentoDetalhePage` e o "Reimportar BOM" da
  `ConferenciaDeImportacaoPage`; `grep -rn "<PainelDoArquivoDoBom" web/src --include=*.tsx | grep -v "\.test\."`,
  duas linhas em 2026-10-07, em 2026-10-17 e em 2026-10-22), mais o "Editar materiais", o "Separar material", os seis
  da expedição, os três usos do `PainelDeBaixa` (o "Dar baixa" do `PainelDoNo`, o "Matar" do `CartaoDaPeca`, que é o
  `PainelDeMatar` fino sobre ele, e o "Descartar" da sobra da `FilaDoSetorPage`; `grep -rn "<PainelDeBaixa" web/src
  --include=*.tsx | grep -v "\.test\."`, três linhas em 2026-11-05) e os dois do `PainelDeDescarteTotal` (o "Descartar
  tudo" da `AgrupamentoDetalhePage` e da `PedidoDetalhePage`, duas linhas no mesmo comando) e os quatro da reposição (o
  "Abrir retrabalho", o "Registrar reclamação" e o "Usar a sobra" da `PedidoDetalhePage` e o "Não repor" da
  `ReposicaoDaLinha`, que serve às linhas da baixa e da reclamação; cada painel conta uma vez, pela linha em que é
  montado). Na
  `AgrupamentoDetalhePage` os três painéis de escrita da tela (Nova Peça, Importar BOM e o do nó) nunca coexistem:
  abrir um fecha os outros; o "Editar materiais" mora no `PainelDoNo` e fica fora dessa regra.

  **O `PainelDoArquivoDoBom`** (`web/src/importacao/`, com teste próprio) é o painel do arquivo do BOM, e o
  erro dele, inclusive a lista de linhas do arquivo, mora dentro dele. Guarda o que os dois usos pedem igual:
  o campo `.xlsx`/`.csv` com a dica do limite, a recusa antes de enviar do arquivo acima do
  `TAMANHO_MAXIMO_DO_BOM_EM_BYTES`, o descarte do arquivo depois de **qualquer** falha e o `ErroDeBom`
  como `BannerDeErro` com `linhas`. Quem o usa passa `aoEnviar(arquivo)`, que **rejeita** na falha, e o
  `mensagemDoErro` opcional, para a frase própria da tela (o 409 da conferência).
- **A conferência do import da estrutura** (`ConferenciaDeImportacaoPage`, spec
  `docs/superpowers/specs/2026-10-02-import-de-estrutura-do-bom-design.md`) reusa primitivas em vez de
  inventar telas paralelas. O sólido do Componente usa `UploadDeSolido` e `VisualizadorDeSolido`, que
  recebem o **`caminho`** do binário, sem o prefixo `/api` (`caminhoDoSolido(id)` para o do catálogo,
  `caminhoDoSolidoPendente(id, registroId)` para o enviado na conferência), em vez do id do Componente; o
  upload recebe também `enviar`, a função que faz o envio, e `desabilitado`. O upload confere o tamanho e, antes de
  enviar, lê o arquivo e desenha a miniatura (`desenharMiniatura`): o `enviar` recebe `(arquivo, miniatura)`, com a
  miniatura `null` quando o aparelho não a desenhou, e o `aoMudarEnviando` avisa a tela quando o envio começa e
  termina. Hoje são **3** usos do upload e **2** do visualizador, em 2 arquivos cada (`ComponenteDetalhePage` e
  `PainelDoComponenteDaImportacao`; medido em 2026-10-03 com
  `grep -rn "<UploadDeSolido\|<VisualizadorDeSolido" web/src --include=*.tsx | grep -v "\.test\."` e remedido em
  2026-11-17, depois da miniatura, com o mesmo comando: 5 linhas, as mesmas 3 do upload e 2 do visualizador, sem mudança). A
  árvore da conferência é **própria**, `ArvoreDaImportacao`, e não a `ArvoreDeEstrutura`: o contrato
  daquela é o nó real, com ações, posições e Roteiro que o rascunho não tem. De `lg` para cima a tela tem
  duas colunas, a faixa da Peça e a árvore à esquerda e o painel do Componente selecionado à direita, fixo
  (`sticky`) e com rolagem própria, para a árvore continuar à vista (decisão do usuário, 2026-10-07); abaixo
  de `lg` o painel é um bloco comum no topo (D16 da spec: é tela de PC). Para caber, a tela usa
  `<Pagina largura="ampla">`: a largura vem da primitiva, não de container próprio, e a `ampla` é para tela
  de PC que precisa de largura (as duas colunas desta conferência, a tabela do Panorama), não para lista comum nem cadastro. A linha da árvore é `isolate`, que prende o `z-index` do
  campo de quantidade dentro da linha, acima do overlay do seletor.
  A faixa da Peça traz o "Reimportar" ao lado de Confirmar e Descartar: ele abre o `PainelDoArquivoDoBom` (ver
  o bullet do `PainelDeEscrita`), e a escrita passa pela mesma `escrever` da tela, com a falha devolvida ao
  painel em vez de virar aviso no topo.
- **Cores só pelos tokens** de `web/src/index.css` (`text-tinta`, `bg-acao`, `border-borda`…).
  `text-gray-*`, `text-red-600` e afins não existem mais em `web/src/`. Isto é **guarda executável**,
  não só varredura pontual: `web/src/tema/semCorForaDaPaleta.test.ts` varre `web/src/` inteiro atrás
  de classe da paleta padrão do Tailwind (inclusive variantes direcionais, `border-t-` etc.) e falha
  nomeando arquivo e linha — cai na suíte normal, então uma cor fora do token não passa despercebida
  numa tela nova (planos e specs em `docs/superpowers/` citam os nomes antigos ao narrar o histórico,
  o que é esperado e fora do escopo da guarda).
- **Tom novo tem de ser medido antes de entrar.** `web/src/tema/contraste.test.ts` lê o `@theme` do
  `index.css` e reprova token sem par de contraste declarado. Os tons claros de verde-água e âmbar
  reprovam AA como texto sobre branco apesar de funcionarem como fundo de botão — a regra existe
  por causa disso.
- **O documento declara `lang="pt-BR"`.** `web/index.html` nasceu com o `lang="en"` do template do
  Vite, o que viola a WCAG 3.1.1 (Language of Page) numa interface escrita inteira em português —
  leitor de tela pronuncia o conteúdo com fonética do inglês, e a tradução automática do navegador
  trata a página como inglesa. `web/src/tema/idiomaDaPagina.test.ts` lê o `index.html` real de disco
  e reprova quem trocar o atributo por qualquer coisa que não seja exatamente `pt-BR` (a grafia
  canônica do BCP 47 — `pt-br` e `PT-BR` também reprovam, de propósito). É **guarda, não
  varredura**, e a diferença foi medida em 2026-08-28: com `lang="en"` no arquivo, os 374 testes de
  então ficavam **verdes**, porque teste de tela monta componente no jsdom e nunca olha o documento
  que hospeda o React.
- **Cor de identidade nunca significa estado; cor de estado nunca decora.** Verde (`positivo`),
  vermelho (`negativo`), âmbar (`atencao`) e roxo (`atraso`) são reservados a aprovado/ativo,
  reprovado/perda/erro, atenção (Pedido pausado e, desde a Fase 5B-2, reposição pendente — "a repor") e Pedido atrasado (desde a data de entrega, D5 da
  spec `docs/superpowers/specs/2026-10-08-data-de-entrega-do-pedido-design.md`: a mesma linha pode estar
  reprovada **e** atrasada, e as duas em vermelho não se distinguiriam). É o que faz a tela
  de Qualidade da Fase 5 funcionar, quando "Aprovado" e "Abrir retrabalho" dividem a mesma linha.
  O azul `kit` (D8 da spec `docs/superpowers/specs/2026-10-09-fase-3b-kit-e-montagem-design.md`) é a
  primeira cor de **categoria**: a identidade do nó de Agrupamento Kit, na pílula "Kit", e só na Fila
  do Setor. Até ele, toda categoria era neutra. Ele é cheio (fundo `kit` com texto `superficie`, par
  declarado em `web/src/tema/contraste.test.ts`), e as pílulas de estado são tingidas: a forma também separa
  categoria de estado. Azul nunca significa estado; a pílula "Utiliza Kit" da lista de Setores é
  atributo do Setor, não identidade de Kit, e fica neutra.

  **O âmbar da reposição** (C16 e A4 da spec da Fase 5B-2,
  `docs/superpowers/specs/2026-11-05-fase-5b2-reposicao-design.md`): "N a repor" (o cabeçalho do Pedido e a
  `LinhaDePedido`) e "A repor" (a linha da baixa e a da reclamação) são `Pilula tom="atencao"`, porque peça por repor é
  pendência que pede ação, como o Pedido pausado. O resto continua neutro: a pílula "N perdidos" da árvore, a marca
  "Retrabalho" do Pedido que repõe (na lista e no cabeçalho), o status do Retrabalho na seção "Retrabalhos" e a
  "Estornada" da reclamação. O par `atencao-texto`/`atencao-fundo` já estava declarado em
  `web/src/tema/contraste.test.ts`: a reposição não trouxe par novo.
- **Tela que busca dados tem os três estados**: carregando, vazio (com texto que distingue "não
  achei" de "não há nada") e erro (via `mensagemDeErro`), **cada um com teste que morre se o estado
  sumir**.
- **Busca paginada usa `useBuscaPaginada`** (`web/src/hooks/`), nunca `useState` + `useEffect` à
  mão: ele já resolve debounce, cancelamento por sequência, clamp de página e reset de filtro. Desde
  os filtros da demanda ele também aceita `inicial` (busca e página da primeira consulta, lidas da
  URL), `filtros` (facetas de fora do hook, comparadas por valor: mudar volta à página 1) e
  `aoMudarConsulta` (para quem guarda busca e página na URL). Desde a Fase 1F ele devolve também
  `voltarAoInicio()`: busca vazia (o campo e a consultada, o que descarta um debounce pendente),
  página 1, sem inativos, e uma recarga **forçada** mesmo quando a consulta já estava no padrão —
  sem ela, salvar na página 1 sem filtro nenhum não buscaria o item novo. Não toca no tamanho da
  página (preferência de exibição) nem nos `filtros`, que são de fora do hook: quem os zera é a
  tela, no mesmo handler.
- **Filtrar demanda por facetas usa `FiltroDeDemanda`** (`web/src/components/`, com teste próprio),
  com a seleção na URL por `useSelecaoNaUrl` (`web/src/hooks/`). São cinco primitivas de consulta
  para cinco gatilhos, e não se substituem: **escolher um item de catálogo paginado** é
  `SeletorComBusca`; **buscar numa lista paginada no servidor** é `useBuscaPaginada`; **ordenar uma
  lista de cadastro** é `SeletorDeOrdem` (ver o bullet dele); **ordenar uma tabela por coluna** é
  `CabecalhoOrdenavel` (ver o bullet dele); **restringir uma lista de demanda
  por Material, Pedido, Status…** é `FiltroDeDemanda`, seja a lista filtrada **no cliente** (a fila
  do Setor, as Tarefas, a lista de separação, a da expedição e a do Panorama, que chegam inteiras: as opções e a contagem saem da própria resposta, e
  `casaComFiltro`, exportada pelo módulo do componente, é a única implementação da regra — OU dentro
  da faceta, E entre facetas, faceta vazia não restringe; nenhuma página a reescreve) ou **no
  servidor** (a `PedidosPage`, cujos filtros vão como parâmetros de `GET /pedidos` por
  `useBuscaPaginada`). O componente é controlado: recebe `facetas` e `selecao` e devolve a seleção
  por `aoMudar`; não busca nada e não sabe de URL. A faceta com mais de `LIMITE_PARA_BUSCA_NA_FACETA` opções,
  sem busca digitada, mostra só as marcadas e as `LIMITE_DA_LISTA_CURTA_NA_FACETA` (5) primeiras, com o `Botao`
  "Mostrar todos os {N}" / "Mostrar menos"; com busca digitada a lista é a filtrada inteira. Hoje tem **seis** telas consumidoras, cada uma
  com um uso (medido em 2026-09-29 com
  `grep -rn "<FiltroDeDemanda" web/src --include=*.tsx | grep -v "\.test\."`, com três, remedido em
  2026-10-17 com o mesmo comando: quatro linhas, uma por tela, porque a `SeparacaoPage` entrou, de novo em
  2026-10-22: cinco, porque a `ExpedicaoPage` entrou, com as facetas Pedido e Aferição, e de novo em 2026-11-17:
  seis, porque a `PanoramaPage` entrou, com as facetas Pedido, Setor, Situação, Relatório e Embalado; a métrica é
  **linhas**):
  `FilaDoSetorPage`, `TarefasPage`, `PedidosPage`, `SeparacaoPage`, `ExpedicaoPage` e `PanoramaPage`. **A pílula de filtro ativo e a contagem de opção não usam cor de
  estado** (`positivo`, `negativo`, `atencao`, `atraso`): filtro ativo não é estado de negócio, então a
  pílula é o `Botao` de variante `secundario`, e o teste *"pilula de filtro nao usa cor de estado"*
  morre se isso mudar. A seleção vai para a URL com `replace` (marcar uma caixa não cria entrada de
  histórico) e a vírgula sai codificada (`?material=3%2C5`), embora o hook leia as duas formas.
- **Ordenar uma lista de cadastro usa `SeletorDeOrdem`** (`web/src/components/`, com teste
  próprio): um `Campo` "Ordenar por" com um `<select>` da lista fechada de ordens da tela, com a
  direção dentro do rótulo da opção ("Código (A→Z)"). É uma das cinco primitivas de consulta, ao lado das
  outras quatro que o bullet do `FiltroDeDemanda` enumera, e o mesmo contrato controlado dele: recebe
  `opcoes` e `valor`, devolve o **valor** escolhido por `aoMudar`; não busca nada, não ordena nada e
  não sabe de URL. Quem ordena é o servidor em `ComponentesPage` e `PedidosPage` (`?ordem=` de
  `GET /componentes` e `GET /pedidos`, que entra no `useBuscaPaginada` pelos `filtros`: trocar a
  ordem volta à página 1) e `ordenarCadastro` (`web/src/cadastros/`) em `SetoresPage` e
  `MateriaisPage`, que recebem a lista inteira — os endpoints delas não mudaram, porque alimentam
  outros seletores.

  **A padrão** é "Mais recentes" (`Id` decrescente) em `SetoresPage`, `MateriaisPage` e `ComponentesPage`,
  para o item recém-criado vir no topo, e **"Prazo de entrega" em `PedidosPage`** (D10 da spec
  `docs/superpowers/specs/2026-10-08-data-de-entrega-do-pedido-design.md`): a lista abre pelo prazo mais
  urgente, e a ordem por prazo **não** põe o item novo no topo. "Mais recentes" em Pedidos é
  `DataAbertura` decrescente com `Id` desempatando.

  **Salvar com sucesso**, nas três telas de "Mais recentes", devolve a consulta ao padrão (decisão 7 da
  spec da 1F) — ordem "Mais recentes" e, onde a tela os tem, busca vazia, página 1, sem inativos: em
  Componentes pelo `voltarAoInicio()` do `useBuscaPaginada`, com a tela zerando a ordem no mesmo handler;
  em Setores e Materiais, a própria tela zera ordem e "Mostrar inativos" e recarrega. **Em Pedidos salvar
  não volta à padrão** (D11 da spec da data de entrega): zera busca, filtros e página, põe a ordem em "Mais recentes"
  escrita na URL (`?ordem=recentes`) e chama o `voltarAoInicio()` do hook, para o Pedido novo aparecer no
  topo — a padrão, por prazo, o mandaria para o fim quando o prazo é distante. "Reativar o existente" com
  sucesso conta como salvar; **editar** um setor, não — a edição recarrega mantendo ordem e inativos,
  porque o item editado já estava na tela.

  A ordem vai para a URL em `PedidosPage` e na `PanoramaPage`, e a padrão não é escrita em nenhuma das duas
  (`/pedidos` limpa é "Prazo de entrega"; no Panorama a "Ordem da tela" é a do servidor, e o valor do seletor é
  `original`, que vira `null` e apaga o `?ordem=`); valor desconhecido lido da URL cai na padrão e, em Pedidos,
  não é enviado ao servidor, onde seria 400. Ordenar é leitura: o seletor aparece para todo perfil. Hoje tem
  **cinco** telas consumidoras, cada uma com um uso (medido em 2026-10-01 com
  `grep -rn "<SeletorDeOrdem" web/src --include=*.tsx | grep -v "\.test\."`, com quatro, e remedido em
  2026-11-17 com o mesmo comando: cinco linhas, porque a `PanoramaPage` entrou, que o usa abaixo de `lg`, no lugar
  dos cabeçalhos da tabela, e ordena no cliente; a métrica é **linhas**): `SetoresPage`,
  `MateriaisPage`, `ComponentesPage`, `PedidosPage` e `PanoramaPage`. A Fila do Setor e as Tarefas **não** ordenam
  por escolha do usuário, por decisão da spec da 1F: lá a ordem serve ao trabalho do chão de fábrica, e essa ordem é
  o **prazo de entrega** do Pedido do nó, o mais próximo primeiro, com o `Id` do nó desempatando (decisão do usuário,
  2026-11-10); quem a aplica é o servidor, e o front não reordena item.
- **Ordenar uma tabela por coluna usa `CabecalhoOrdenavel`** (`web/src/components/`, com teste próprio), D10 e C10
  da spec do Panorama (`docs/superpowers/specs/2026-11-17-panorama-design.md`): o `<th scope="col">` com
  `aria-sort` (`ascending`, `descending` ou `none`) e um `<button>` com o rótulo e a seta, que cicla **crescente,
  decrescente e de volta à ordem original** (`proximaOrdem`, função pura exportada: clicar numa coluna que não é a
  ativa começa em crescente). É a quinta primitiva de consulta, ao lado das quatro que o bullet do
  `FiltroDeDemanda` enumera, e o gatilho dela é "ordenar uma **tabela** por coluna"; o `SeletorDeOrdem`
  continua sendo o da lista de cadastro, e é o que o Panorama usa no celular (C14). Controlada, como as outras:
  recebe a `coluna`, o `rotulo` e a `ordem` atual (de qualquer coluna, ou `null`), devolve a próxima por
  `aoMudar`, e não ordena nada nem sabe de URL. O `<button>` é **da primitiva**, como o da `Botao`, e **não** é
  exceção de "botão de chrome" (ver o bullet dela, com a recontagem de 2026-11-17). Só leva a primitiva a coluna
  em que ordenar faz sentido (no Panorama, Pedido, Código, Descrição, Qtd, Prazo e, desde a Fase 6A, Parado há; Desenho, Onde está,
  Complicação, Aferição e Embalado são `<th>` simples). Um consumidor, a `PanoramaPage`, com **6 linhas** de uso (medido em
  2026-11-17 com `grep -rn "<CabecalhoOrdenavel" web/src --include=*.tsx | grep -v "\.test\."`, com 5, e remedido em 2026-11-19 com
  o mesmo comando: 6, porque o "Parado há" entrou; a métrica é **linhas**, uma por coluna).
- **Filtrar por intervalo de datas usa `IntervaloDeDatas`** (`web/src/components/`, com teste próprio), C12 da
  spec do Panorama: dois `<input type="date">` nativos (no Android cada campo abre o calendário do próprio
  celular), com nome acessível "{rótulo}: de" e "{rótulo}: até", e o `Botao` "Limpar" (variante `secundario`),
  que só aparece com algum lado preenchido. Controlado: recebe `de` e `ate` (ISO `aaaa-mm-dd` ou vazio) e devolve
  os dois por `aoMudar`; não busca nada e não sabe de URL. Qualquer lado pode ficar vazio e os limites são
  inclusivos, mas quem filtra é a tela. Se `de` passar de `ate`, a primitiva **não troca** os dois: devolve como
  foi digitado, e a tela mostra que nenhuma linha casa. Não é primitiva de consulta no sentido do bullet do
  `FiltroDeDemanda`: ela só colhe o intervalo. Um consumidor, a `PanoramaPage`, com **1 linha** de uso, no "Prazo de
  entrega" (medido em 2026-11-17 com `grep -rn "<IntervaloDeDatas" web/src --include=*.tsx | grep -v "\.test\."`; a
  métrica é **linhas**); o intervalo mora na URL como `?de=` e `?ate=`, apagados quando vazios.
- **Exibir a miniatura do sólido usa `MiniaturaDoSolido`** (`web/src/components/`, com teste próprio), nunca
  `<img src="/api/...">`: o `<img>` não manda o token, e a rota exige login. A primitiva recebe o `caminho`
  (`caminhoDaMiniatura(id)` ou `caminhoDaMiniaturaPendente(id, registroId)`, sem o prefixo `/api`), a `versao` (o hash da
  miniatura, `null` quando o Componente não tem) e o `alt`; busca pelo `apiFetch` e exibe por URL de `blob:`, com cache
  de módulo por `caminho + versao` (a mesma versão não é buscada de novo; versão nova busca). Sem versão, enquanto
  carrega e quando a busca falha, mostra o espaço neutro (`bg-fundo`, borda `borda`, proporção 4:3, `role="img"` com o
  `alt`). Os testes zeram o cache com `limparCacheDeMiniaturas()`.
- **Conteúdo que nasce recolhido usa `SecaoRecolhivel` ou `ListaRecolhivel`** (`web/src/components/`,
  com teste próprio), nunca um `<details>` escrito na tela. As duas são `<details>` nativo — abre no
  teclado e no leitor de tela sem código, e o `<summary>` é o nome do controle — e se separam pelo
  gatilho. **`SecaoRecolhivel`** é a seção **informativa de página**: título grande, moldura no padrão
  dos cartões e a contagem no título ("Kits incompletos (23)"), para a lista que pode crescer muito e
  **não pede ação** — o que se faz não fica escondido. **A exceção escrita:** os grupos "Em {Setor}" da
  `TarefasPage` pedem ação (marcar e entregar) e nascem recolhidos assim mesmo, por pedido do usuário
  (2026-11-10: ali o Movimentador procura a peça pelo Setor). Para isso a `SecaoRecolhivel` aceita a forma
  **controlada**, `aberta` e `aoAlternar` (sem elas, cuida de si e nasce recolhida): a tela guarda o aberto de cada
  grupo, e é ela que o abre — o "Marcar todos" abre os grupos que ganharam item marcado, para nada ficar marcado
  fora da vista — e que o preserva nas recargas automáticas. O fechado não tira nada do lote: o item marcado num
  grupo recolhido continua marcado e a `BarraDoLote` não o conta como "oculto pelo filtro", porque oculto é só o
  que o filtro esconde. O filtro não abre grupo, só restringe o que há nele e a contagem do título. Conserto e
  Kits montáveis continuam sempre abertos, como seções comuns. **`ListaRecolhivel`** é o disclosure **de dentro
  de um cartão**: sem moldura, texto pequeno, "Filhos (N)", para a lista de filhos que uma Peça pode ter
  às dezenas. Ela nasce recolhida, mas **abre quando algum item tem ação própria** (`temAcao`), continua
  recolhível, e, se a ação aparece depois com a lista fechada (a Fila recarrega sozinha), abre só na
  passagem de falso para verdadeiro, para quem a fechou de propósito não ser contrariado a cada recarga.
  Origem: D7 e as emendas de 2026-10-11 das seções 5.1 e 5.2 da spec da Fase 3B
  (`docs/superpowers/specs/2026-10-09-fase-3b-kit-e-montagem-design.md`). Hoje a `SecaoRecolhivel` tem
  **dois** usos, ambos na `TarefasPage` (os "Kits incompletos" e o grupo "Em {Setor}", este controlado), e a
  `ListaRecolhivel` tem **cinco**, em quatro arquivos (os dois cartões de Kit,
  em `CartaoDeKit`, o cartão de "Aguardando montagem" da `FilaDoSetorPage`, o "Histórico" do cartão da Peça da
  expedição, em `HistoricoDaExpedicao`, que passa o `rotulo` e busca ao abrir, e os "Itens" da `TrilhaDoNo`, do andamento); medido em 2026-10-14 com
  `grep -rn "<SecaoRecolhivel\|<ListaRecolhivel" web/src --include=*.tsx | grep -v "\.test\."` (4 linhas) e
  remedido em 2026-10-22 com o mesmo comando (5 linhas, porque o `HistoricoDaExpedicao` entrou) e em
  2026-11-10 (6 linhas, porque o grupo "Em {Setor}" entrou) e em 2026-11-19 (7 linhas, porque a `TrilhaDoNo` entrou: 5 de
  `ListaRecolhivel` e 2 de `SecaoRecolhivel`; a métrica é **linhas**), e o `<details>` cru
  só aparece dentro das duas primitivas (`grep -rn "<details" web/src --include=*.tsx |
  grep -v "\.test\."` devolve duas linhas de elemento e três de comentário que citam a tag, uma delas no
  `HistoricoDaExpedicao`).

  **A `BarraDoLote`** (`web/src/execucao/`, com teste próprio) é a barra fixa do lote e **serve a Fila
  do Setor, as Tarefas, a Separação e a Expedição**: a Fila para Iniciar e Terminar, as Tarefas para Entregar, a
  Separação para Separar (desde a conferência da Fase 4), a Expedição para Expedir, e o texto do botão vem de quem a usa (`rotulo` e
  `rotuloCarregando`). Só existe enquanto há seleção — quem a usa decide isso — e só usa tinta e
  superfície, porque marcar linhas não é estado de negócio. Tela nova de ação em lote usa a barra, não
  escreve outra. Quatro usos, um por tela (`grep -rn "<BarraDoLote" web/src --include=*.tsx | grep -v
  "\.test\."`, medido em 2026-10-14 com dois e remedido em 2026-10-19 com o mesmo comando: três linhas, porque
  a `SeparacaoPage` entrou, e de novo em 2026-10-22: quatro, porque a `ExpedicaoPage` entrou; a métrica é
  **linhas**).

  **A `CaixaDeLote`** (`web/src/components/`, com teste próprio) é a caixa que põe uma linha no lote, e serve a
  Fila, as Tarefas, a Separação e o cartão da Peça da expedição. Ela é o `<label>` que envolve a caixa de 20 px, com
  **pelo menos 44 × 44 px** (`min-h-11 min-w-11`) de área de toque, e o `nome` vira o `aria-label`. **Não** escreve o
  texto "Marcar" nem o "Levar" ao lado: os dois saíram na conferência da Fase 5A (pedido do usuário, 2026-11-03; o
  "Levar" das Tarefas ficou até a decisão posterior do mesmo dia, "Sim, tire"), e o "Marcar todos" é outro
  controle e fica. A primitiva não tem prop de texto: o nome acessível é o único rótulo. Tela nova
  de lote usa a caixa, não escreve `<input type="checkbox">` com `<label>` à mão. Seis linhas de uso em cinco
  arquivos (`grep -rn "<CaixaDeLote" web/src --include=*.tsx | grep -v "\.test\."`, medido em 2026-11-03 e remedido no
  mesmo dia, depois de tirar o "Levar", com o mesmo comando: as mesmas seis linhas em cinco arquivos; a
  `TarefasPage` tem duas, o item e o conserto, e o `CartaoDeKit`, da Tarefas, uma; a métrica é **linhas**).
- **A separação de material** (Fase 4, spec
  `docs/superpowers/specs/2026-10-16-fase-4-separacao-de-materiais-design.md`) mora em `web/src/separacao/`: o
  `PainelDeSeparacao` ("Separar material"), o `MateriaisDoNo` e o `HistoricoDeSeparacoes` (as seções "Materiais" e
  "Separações" do `PainelDoNo`), o `filtroDaSeparacao`, o `loteDaSeparacao` (o campo de quantidade do painel e
  do lote, e a lógica pura do lote da tela, no molde do `loteDaFila`) e o `usePermissoesDaSeparacao`. Esse hook diz o que a sessão
  pode fazer na separação (`separar`, `editarMateriais` e `podeEstornarSeparacao(autorId)`, que repete a regra do
  estorno: o autor, ou PCP e Administrador) e é o único lugar que lê `permissoes.ts` para ela, no molde do
  `usePermissoesDaExecucao`; tela e painel da separação não chamam `usePodeEscrever` direto. **A regra de cor:**
  pendência, "acima do planejado", "fora do planejado" e o resumo de material da Fila são **texto neutro**
  (`text-tinta`, `text-tinta-fraca`) ou `Pilula` neutra, porque material faltando não é estado de negócio; só
  "Atrasado" (`atraso`) e "Pausado" (`atencao`) usam tom, como já usam em `LinhaDePedido`. A lista (`SeparacaoPage`,
  em `/separacao`) chega inteira e se filtra no cliente.
- **A expedição** (Fase 5A, spec
  `docs/superpowers/specs/2026-10-20-fase-5a-afericao-expedicao-e-fechamento-design.md`, seção 6) mora em
  `web/src/expedicao/`, no molde da separação: o `CartaoDaPeca` e os cinco painéis dele (`PainelDeAfericao`,
  `PainelDeContagem`, `PainelDeConserto`, `PainelDePedidoDeLiberacao` e `PainelDeRemessa`, com o
  `useEscritaDoPainel`, em `escritaDoPainel`, que guarda o que eles repetem ao gravar), o `HistoricoDaExpedicao` (recolhido, busca ao abrir), as `RemessasRecentes`, o
  `filtroDaExpedicao`, o `loteDaExpedicao` (a lógica pura do lote da tela), a `tiradaDaRemessa` e o
  `usePermissoesDaExpedicao`. As telas são a `ExpedicaoPage` (`/expedicao`, Peças agrupadas por Pedido, na ordem do
  prazo; chega inteira e se filtra no cliente) e a `LiberacoesPage` (`/liberacoes`, a Gestão responde). O hook diz o
  que a sessão pode fazer (`registrar`: aferir, contar, conserto, pedir liberação e expedir, a Qualidade e o
  Administrador; `responder`: a Gestão e o Administrador; `podeEstornar(autorId)`, que repete a regra do estorno: o
  autor, ou PCP e Administrador) e é o único lugar que lê `permissoes.ts` para ela, no molde do
  `usePermissoesDaSeparacao`; tela e painel da expedição não chamam `usePodeEscrever` direto. **A regra de cor**
  (seção 6.5 da spec): "Conforme" é `positivo`; "Não conforme" e o aviso "{q} não conforme sem liberação" são
  `negativo`, porque são aprovado e reprovado, que é o que essas cores significam; **todo o resto é neutro** —
  "Exige relatório", "Aferição pendente", "A medir", as linhas da contagem (as de dentro são
  "· liberadas pela Gestão", "· em conserto ({Setor})", "· aguardando liberação" e "· aguardando decisão") e os
  avisos "{q} sem aferição" e "{q} sem medição". A Peça sem relatório **não leva pílula** no cartão (pedido do
  usuário na conferência da Fase 5A, 2026-11-03); a opção "Sem relatório" do filtro de Aferição continua.
  "Atrasado" (`atraso`) e
  "Pausado" (`atencao`) como já são, e a pílula "Aguardando expedição" do Pedido continua `neutro`. **A prévia do
  aviso do "Expedir"** (`tiradaDaRemessa`) é **cópia** de `CalculoDaExpedicao.Tirar` e `CalculoDaExpedicao.Avisos`
  do backend (C10 e D8 da spec): a remessa tira, nesta ordem, da liberada, da conforme, do local de expedição e por
  último da não conforme, e a unidade aguardando liberação não sai; quem grava a remessa e devolve os avisos no
  `201` é o servidor, e a tela só os mostra **antes** de confirmar. Mudou lá, muda aqui, e os testes dos dois lados
  fixam a mesma tabela. O aviso não trava (regra 37 de `specs/01`). O "Expedir {q}" trava com `enviando`, e o `ref` do
  `useEscritaDoPainel` segura o segundo `submit` contra o duplo toque, e o lote é uma remessa só, tudo ou nada (C9).
- **A baixa** (Fase 5B-1, spec `docs/superpowers/specs/2026-11-03-fase-5b1-perda-e-descarte-design.md`, seção 6) mora
  em `web/src/baixas/`, no molde da expedição e da separação: o `PainelDeBaixa` ("Dar baixa": motivo, "Tudo o que está em
  produção" ou "Uma parte" com a quantidade por posição de origem), o `PainelDeDescarteTotal` (o "Descartar tudo" do
  Pedido e do Agrupamento), o `HistoricoDeBaixas` (a seção "Baixas" do nó e do Pedido, com o estorno da baixa inteira),
  o `usePreviaDaBaixa` e a `PreviaDaBaixa`, o `useDescarteDisponivel`, a lógica pura `posicoesDaBaixa` (de onde uma baixa
  pode tirar, cópia de `Posicoes.DeOndeSeDaBaixa`, do Domain, que o `CalculoDaBaixa` consulta) e o
  `usePermissoesDaBaixa`; a primitiva `CampoDeCaixa` (a caixa de marcar com o texto visível, diferente da
  `CaixaDeLote`) mora em `web/src/components/`, com teste próprio, e o `<label>` dela é a área de toque, com
  pelo menos 44 px de altura (`min-h-11`), no molde da `CaixaDeLote` (o Panorama a usa no "Embalado"). O
  `PainelDeBaixa` aceita `motivoFixo`, `origemFixa`, `maximo`, `titulo` e `aviso`, que são o que as duas baixas "de
  atalho" decidem por conta própria: o "Matar" do cartão da expedição (`PainelDeMatar`, em `web/src/expedicao/`, motivo
  `MortaEmProcesso`, origem `NaoConforme`, teto as não conformes aguardando decisão, visível com `naoConforme > 0`) e o
  "Descartar" da linha de sobra da Fila (motivo `Descarte`, origem `AguardandoColeta` do passo da linha ou
  `AguardandoMontagem` do Setor, teto a sobra da linha). O `usePermissoesDaBaixa` diz o que a sessão pode fazer
  (`darBaixa`: Qualidade, PCP e Administrador; `podeEstornar(autorId)`: o autor, ou PCP e Administrador) e é o **único
  lugar que lê `permissoes.ts` para a baixa**; o Operador e o Movimentador não veem "Dar baixa", "Matar", "Descartar
  tudo" nem o "Descartar" da sobra (D5), e o "Matar" é da baixa, não do `registrar` da expedição: o PCP o vê sozinho no
  cartão. **A regra de cor:** só o "Descartar tudo" é `perigo`; o resto é botão comum, e a pílula de posição "N perdidos" da árvore e a "Estornada" do
  histórico são `Pilula` **neutra** (perda e estorno não são aprovado nem reprovado; o `negativo` fica para a não conformidade da
  expedição). **A prévia vem do servidor** (C14): `usePreviaDaBaixa` consulta `…/baixas/previa` com o pedido de agora
  (debounce de 300 ms, vence a última consulta enviada) e o enviar só destrava quando ela voltou sem recusa, ao
  contrário da `tiradaDaRemessa`, que é cópia no cliente — a conta da baixa percorre a árvore, e uma cópia dela no front
  não se justifica. **A caixa do topo (D13, D14):** na baixa de **parte** de um Item, com qualquer motivo, ou de **tudo**
  por perda (`PerdaArmazem` ou `MortaEmProcesso`), que trava a montagem da Peça do topo, a prévia traz `travaNoTopo` e o
  painel mostra o `CampoDeCaixa` "Isso impede montar {q} {Peça}. Dar baixa também delas", **marcado por padrão** (decisão
  do usuário, 2026-11-05: a parte com `Descarte` também o oferece); só a baixa de **tudo** por `Descarte` não tem trava
  (C22), e o painel não pede. O "Descartar tudo" só aparece com algo em produção no escopo
  (`useDescarteDisponivel`, pela prévia do servidor) e trava o segundo toque pelo `ref` do `useEscritaDoPainel`. A dica
  de D12 mora fora do módulo: o campo de quantidade da edição de nó da `AgrupamentoDetalhePage` diz "Para diminuir, use
  "Dar baixa"." quando o Pedido está `EmProducao` ou `AguardandoExpedicao`, os dois status em que o servidor recusa, e a recusa `DiminuirPelaBaixa` do servidor aparece no painel.
- **A reposição** (Fase 5B-2, spec `docs/superpowers/specs/2026-11-05-fase-5b2-reposicao-design.md`) mora em
  `web/src/retrabalho/`, no molde da baixa e da expedição, e o cliente HTTP dela é `web/src/api/retrabalho.ts` (abrir
  o Retrabalho, as listas de Retrabalhos e de reclamações, o registro e o estorno da reclamação, o "não repor" e o
  desfazer, a prévia e o "Usar a sobra"). O `usePermissoesDaReposicao` diz o que a sessão pode fazer — `abrir`
  (chave `retrabalho`: Qualidade, PCP e Administrador), `reaproveitar` (`reaproveitamento`: PCP e Administrador, e vale
  também para a prévia), `reclamar` (`reclamacao`: Qualidade, PCP e Administrador), `naoRepor` (`dispensa`: PCP e
  Administrador) e `podeEstornarReclamacao(autorId)` (o autor, ou PCP e Administrador) — e é o **único lugar que lê
  `permissoes.ts` para a reposição**; tela e painel dela não chamam `usePodeEscrever` direto. Os painéis, todos sobre o
  `PainelDeEscrita` e o `useEscritaDoPainel`: o `PainelDeAbertura` ("Abrir retrabalho", pelas três portas — a linha de
  uma baixa, a de uma reclamação ou o botão avulso do cabeçalho —, com o número sugerido pelo servidor, o prazo
  preenchido com o do original, o destino e o Setor só na reclamação), o `PainelDeReclamacao` ("Registrar
  reclamação"), o `PainelDeReaproveitamento` ("Usar a sobra") e o `PainelDeNaoRepor`. As seções e a linha: a
  `ReposicaoDaLinha` (o que a reposição acrescenta a uma linha de baixa ou de reclamação: "A repor", o vínculo "Reposta
  por {número}", "Foi para {número}" ou "Não repor: {justificativa}", e as ações "Abrir retrabalho", "Não repor" e
  "Desfazer"), montada pelo `HistoricoDeBaixas` e pela `SecaoDeReclamacoes`; a `SecaoDeReclamacoes` e a
  `SecaoDeRetrabalhos`, na `PedidoDetalhePage` do original. O Retrabalho aberto é um Pedido comum, com o cabeçalho
  "Retrabalho de {número do original} — {motivo}" na mesma `PedidoDetalhePage`. **As regras:** a tela **nunca calcula**
  o "a repor" nem o número sugerido, lê `aRepor` e `numeroSugerido` do servidor (a contagem é em unidades de Peça, C1);
  a frase de recusa do servidor (número repetido, `JaReposto`, `AlemDaSobra`, `RetrabalhoForaDeAberto`…) fica dentro
  do painel, que continua aberto com o digitado; o duplo toque vira uma requisição só, pelo `ref` do
  `useEscritaDoPainel`; a escrita bem-sucedida recarrega o cabeçalho, a lista de baixas e a de reclamações, e o âmbar
  some ou volta com elas; e a **prévia do "Usar a sobra" vem do servidor** (`sobra-reaproveitavel`), com o sugerido
  de cada posição como valor inicial e "Nada da sobra serve a este retrabalho." quando vem vazia, caso em que o painel
  não oferece o enviar. O "Usar a sobra" só aparece no Retrabalho `Aberto`. A regra de cor é a do bullet «Cor de
  identidade nunca significa estado».
- **O Panorama** (spec `docs/superpowers/specs/2026-11-17-panorama-design.md`, seção 6; plano
  `docs/superpowers/plans/2026-11-17-panorama.md`) mora em `web/src/panorama/`, no molde da expedição e da separação, e o
  cliente HTTP dele é `web/src/api/panorama.ts` (`buscarPanorama` e `registrarEmbalagem`). A `PanoramaPage` (`/panorama`,
  "Panorama" é a primeira entrada da barra, link direto) recebe toda Peça em aberto, inteira e na ordem do servidor, e
  filtra e ordena no cliente: o `filtroDoPanorama` (as facetas Pedido, Setor, Situação, Relatório, Embalado e, desde a Fase 6A,
  Complicação, com a busca e o intervalo do prazo; `casaComFiltro` é a regra, não se reescreve) e o `ordenarPanorama` (uma coluna só, com a
  posição original como desempate).

  **A idade e as duas colunas da Fase 6A** (spec `docs/superpowers/specs/2026-11-19-fase-6a-visao-ao-vivo-design.md`): o
  servidor manda as datas (`desde` e `aguardandoColetaDesde` por segmento, `paradoDesde` por Peça) e o `agora` dele, e quem
  formata é `web/src/panorama/idade.ts` (`msDesde`, `duracaoLegivel`, `idadeDesde`; C7: "menos de 1 h", "N h", "N d" em dias
  inteiros para baixo, e `agora` antes de `desde` vale zero) — o cliente **nunca** usa `Date.now()` para a idade (C12). O "Onde
  está" ganha "· há N" depois da quantidade de cada segmento com `desde` e "coleta {q} · há N" no aguardando coleta do passo.
  Depois dele vêm a coluna **"Parado há"** (`CabecalhoOrdenavel`, coluna `parado`; a duração em negrito, vazia sem
  `paradoDesde`; **crescente é o mais antigo primeiro**, e quem não tem `paradoDesde` vai para o fim nos dois sentidos;
  `?ordem=parado-asc` e `parado-desc`, e as duas opções do `SeletorDeOrdem` do celular) e a coluna **"Complicação"** (o
  `texto` de cada uma, um por linha, `text-tinta`), ambas em `CelulasDeAndamento` e também no cartão. A faceta
  **Complicação** (chave `complicacao`) tem como valores os `codigo` da Peça, `Pausado` quando o Pedido está pausado, e
  `Nenhuma` quando não há nem um nem outro. Idade, "Parado há" e complicações são **neutros** (C9). A tabela tem largura mínima de 952 px (medida no navegador em 2026-11-19, com a massa de carga) (cabeçalhos `px-2 text-sm`, células `px-1.5`, desenho de 72 px, "Complicação" e "Embalado" até 92 px) para caber em 1024 px, e o `<html>` tem o fundo da página (`fundoDaPagina.test.ts` guarda a regra), para a rolagem lateral, se vier, não mostrar faixa branca. Ela se atualiza por `useCargaPeriodica` com `INTERVALO_DA_EXECUCAO_MS`: só a
  primeira carga mostra o `EstadoCarregando`, e a recarga troca os dados sem desmontar a lista, para o filtro e a
  rolagem ficarem. A vista inteira mora na URL, com `replace` — as facetas (`useSelecaoNaUrl`), `busca`, `de`, `ate` e
  `ordem`, cada um apagado quando vazio — e o vazio distingue "Nenhuma Peça em aberto." de "Nenhuma Peça casa com o
  filtro.", este por **o que sobrou depois do filtro** e não por a faceta ainda listar a opção marcada. Tabela a
  partir de `lg` (`LinhaDoPanorama`, com o `<thead>` na página) e cartões abaixo (`CartaoDoPanorama`, com o
  `SeletorDeOrdem` no lugar dos cabeçalhos); as duas listas existem juntas no DOM e o CSS esconde uma, então o teste
  procura dentro da `table` ou da `list`. As células: a `DistribuicaoDaPeca` ("Onde está"), as pílulas de
  `pilulasDaPeca` (o prazo e a aferição) e a `CelulaDeEmbalagem`, de onde sai a escrita do "Embalado", que recarrega a
  tela. O `usePermissoesDaEmbalagem` diz se a sessão marca o "Embalado" (chave `embalagem` de `permissoes.ts`: Qualidade,
  PCP e Administrador) e é o **único lugar que lê `permissoes.ts` para ele**; a tela e a célula não chamam
  `usePodeEscrever` direto, e quem só lê vê a pílula e a data, sem caixa. **A regra de cor** (C6): só o atraso
  (`atraso`), a pausa (`atencao`), "Conforme" (`positivo`) e "Não conforme" (`negativo`) usam tom; Setor, posição,
  "Embalado" e os controles de filtro e ordenação são neutros, porque estar em produção, embalado ou ordenado não é
  aprovado nem reprovado.
- **O andamento** (Fase 6A, spec `docs/superpowers/specs/2026-11-19-fase-6a-visao-ao-vivo-design.md`; mesclada em 2026-11-19, rufino-bot/rastru#41)
  mora em `web/src/andamento/`, e o cliente HTTP dele é `web/src/api/andamento.ts` (`buscarAndamento`, `GET /pedidos/{id}/andamento`).
  A `SecaoOndeEstaTravando` ("Onde está travando") fica na `PedidoDetalhePage` entre o cabeçalho e os Agrupamentos, só com o
  Pedido fora de `Concluido` e `Cancelado`, e recarrega pela mesma `versaoDoSaldo` das baixas e das reclamações. Tem os três
  estados (carregando, erro com "Tentar de novo" e "Nada parado neste Pedido.") e os três números em cartões ("Aberto há",
  "Esperou para começar" ou "Ainda não começou", "Em produção há" com "dos quais … pausado"). A `TrilhaDoNo` é recursiva e recebe o `nivel` (`Peca` no topo, `Item` na recursão): o título é
  `{código} · {descrição} · {Peça|Item} · qtd {q}`, com o código em `font-mono` e o resto em `text-tinta-fraca`. De `md` para
  cima, a `LinhaDoRoteiro` (um ponto por bloco `Passo` e a Expedição por último, na largura inteira do cartão, cada ponto `flex-1`;
  `Passado` cheio `bg-tinta-fraca`, `Atual` cheio `bg-tinta` com anel, `Futuro` vazio com `border-borda-campo`; sem passo não há linha;
  o ponto da Expedição é `Atual` com o bloco `Expedicao`, `Passado` com "Expedição: já saíram N" ("já saiu 1") quando o nó tem `expedido > 0`
  sem o bloco, e `Futuro` sem nenhum dos dois),
  e embaixo a lista "Onde está agora" (um item por bloco `Atual`, com o texto de `textoDoBloco`) e, numa linha, "Já passaram: …"
  com a permanência de cada passo (o `textoDoBloco` do passo `Atual` que também tem permanência acrescenta "as que passaram
  ficaram {duração}"; o "no Setor" dele é `quantidade - aguardandoColeta`, porque a `quantidade` do bloco `Passo` é o total do passo). **O rótulo do ponto vai pela largura dele**, por container query (`@container` no `<li>`): com
  7 rem ou mais, o nome do Setor; abaixo disso, o número e o nome; abaixo de 4,5 rem, só o número, e o ponto `Atual` mantém o
  nome; o nome inteiro está sempre no `aria-label` e no `title`. Montagem, conserto e "a iniciar" **não** viram ponto: só aparecem
  na lista. Abaixo de `md` há uma lista vertical única (`gruposDoCelular`: passados consecutivos numa linha, cada `Atual` com o
  detalhe e futuros consecutivos numa linha, e a Expedição por último quando a trilha não tem o bloco, "já saíram N" com `expedido > 0` e "ainda não chegou" sem; as frases concordam no singular), e as duas formas ficam no DOM, com o CSS escondendo uma. Depois vêm as complicações
  em texto e os Itens numa `ListaRecolhivel`
  "Itens (N)" que abre sozinha (`temAcao`) quando o `maisParado` está entre eles (C10). A idade vem do `agora` do servidor,
  por `idadeDesde` e `duracaoLegivel` de `web/src/panorama/idade.ts` (a duração do servidor vem em segundos, e a função pede
  milissegundos); a tela nunca usa `Date.now()` (C12). **A regra de cor** (C9): nada da seção usa `positivo`, `negativo`,
  `atencao` nem `atraso`; o bloco mais parado se marca pela borda de 2 px `border-tinta` e pelo texto "mais parado". A
  leitura é de todo perfil autenticado (C13): nenhuma entrada em `permissoes.ts`. Os "Itens" da `TrilhaDoNo` são um uso novo da `ListaRecolhivel`; a contagem está no bullet «Conteúdo que nasce recolhido».
- **Gating de perfil vai na AÇÃO, não no link.** `usePodeEscrever(recurso)` esconde formulário e
  botões de escrita; o link continua visível porque leitura é de todos. **A tabela
  `web/src/auth/permissoes.ts` espelha os `[Authorize(Roles)]` do backend — mudou lá, muda aqui.**
  E o `try/catch` do F2 continua obrigatório: o 403 é a fronteira real, esconder botão não é
  segurança.
- **Teste de tela usa `web/src/testes/api.ts`** (`respostaJson`, `fetchPorRota`) e declara
  `// @vitest-environment jsdom` no topo, com `afterEach(cleanup)` explícito — este projeto não usa
  `globals: true`.
- **`npm run build` faz parte do ciclo**, não só `npm test`: erro de tipo em `.test.tsx` quebra o
  build sem quebrar a suíte (o Vitest não faz typecheck).

## Invariantes de negócio que não podem ser violadas

(resumo — ver `01-dominio-e-regras-de-negocio.md` para a lista completa)

- Um `EstruturaItem` (lote) é **divisível por quantidades livres**: pode ter quantidades em
  Setores diferentes ao mesmo tempo. Não há identidade de sub-lote (sem serial). O
  invariante a preservar é **conservação de quantidade**, para **todo** `EstruturaItem`: em
  produção (a iniciar, nos Setores, aguardando coleta ou montagem, no local de expedição — as cinco
  posições dele —, em conserto) + montado dentro do pai + expedido (a posição `Expedido` do livro, que as
  linhas `Expedicao` de uma remessa alimentam) + perdido (a posição `Perdido`, que as linhas `Perda` de uma baixa
  alimentam, desde a Fase 5B-1) = quantidade total do nó; a baixa não reduz a quantidade cadastrada do nó, o perdido
  é um termo da soma
  (validado na aplicação; regra 9).
- O **início de todo nó com filhos consome os filhos** presentes no Setor — é a montagem, e desde a
  Fase 3D "montar" não é mais uma ação própria. Ele só aceita o que os filhos diretos presentes
  permitem (`QuantidadePorPai`), sem passar do que ainda falta iniciar do nó. Como o pai só entra em
  produção assim, a **saída limitada ao total montado vale, sem validação própria, para todo nó que
  já tem filhos quando entra em produção**, Kit ou Avulso. Desde a Fase 3B isso vale **sem
  exceção**: acrescentar filho a um nó que já saiu de "a iniciar" (líquido de estorno) é recusado com
  409 `PaiJaIniciado` (D1 da spec da Fase 3B; até ali era livre, pela seção 4.7 da spec da Fase 3), e
  a guarda é definitiva (D1 da spec da Fase 5C: a árvore não muda depois que a produção começa, e a
  estrutura alterada no meio da produção é tratada pelos caminhos de D2 e D3, sem código novo). O que
  continua **só do
  Kit**: em Setor com `UtilizaKit`, os filhos que vão à montagem do pai só entram em **conjuntos
  completos**, e nunca além do que o nó ainda precisa receber (regra 25, Fase 3B).
  Terminar e mover são ações separadas, para Kit e Avulso. (Regras 22 a 27,
  decididas em 2026-09-15 — os tetos das regras 23 a 25, em 2026-09-19 — e implementadas a partir da
  Fase 3; o início que consome os filhos, decidido em 2026-09-28, é da Fase 3D.)
- **O livro de movimentações (`dbo.Movimentacao`) é só de inclusão.** Correção é estorno — um
  movimento inverso que aponta o original —, nunca `UPDATE` nem `DELETE` numa linha dele. Editar uma
  linha não desequilibra a soma (cada linha continua tirando de uma posição e pondo em outra), e é
  por isso que o estrago é silencioso: o saldo de uma posição pode ficar negativo, a baixa de filho
  de uma `Montagem` perde o vínculo com ela, e o histórico — quem fez o quê, quando — deixa de ser
  verdade. (Spec da Fase 3, seções 3.3 e 4.5.)
- **O livro de separação (`dbo.MaterialSeparacao`) também é só de inclusão.** O separado de um material num
  nó é a soma das separações menos a dos estornos, sempre calculado — nunca uma coluna —, e a correção é
  um estorno, no máximo um por linha (`UX_MaterialSeparacao_EstornoDe`). Por isso nó com qualquer linha
  de separação, ainda que estornada, não se exclui (409 `NoComSeparacao`). Separar nunca condiciona o
  início do nó. (Regra 34 de `specs/01`, Fase 4.)
- **Cada registro composto do fim do caminho se estorna inteiro, e o Rastru avisa em vez de travar.** A
  contagem (uma linha `Medicao` por resultado diferente de zero, até duas), a remessa (uma linha `Expedicao` por posição de origem), o pedido de
  liberação, a resposta e, desde a Fase 5B-1, a **baixa** (uma linha `Perda` por nó e por posição de origem, apontando a
  `dbo.Perda`, e os filhos que saíram junto pela cascata C6) se estornam **por inteiro**, pela rota do registro, e a
  rota genérica `POST /movimentacoes/{id}/estorno` recusa a linha de qualquer um deles (`EstornoImpossivel`): estornar
  metade inventaria uma contagem, uma remessa ou uma baixa que ninguém fez. A baixa só se estorna uma vez
  (`JaEstornado`), sem prazo, porque `Perdido` é terminal. E nenhuma situação da aferição trava a remessa — ela
  avisa (D8, regras 36 e 37 de `specs/01`, C17 da spec da Fase 5A).
- `EstruturaItem` é recursivo: nó sem pai = **Peça**, nó com pai = **Item**. Não crie
  tabelas separadas para Peça e Item.
- Reprovação no Relatório Dimensional **não** gera Retrabalho automaticamente — é uma
  ação separada e opcional do usuário (perfil Qualidade), com `MotivoRetrabalho`
  obrigatório quando aplicada. O mesmo vale para **perda**: registrar a perda não abre
  Retrabalho sozinho.
- Um Pedido só é concluído quando o **último** Agrupamento dele é concluído (e um Agrupamento,
  quando todas as suas Peças concluem — toda a quantidade expedida ou perdida).
- Rastreamento é por **lote agregado**, nunca por unidade física individual (serial).
- **Falha de autenticação é sempre genérica.** Login responde `"Usuário ou senha inválidos."` e
  refresh responde `"Refresh token inválido ou expirado."` — em **todos** os caminhos de falha,
  inclusive conta trancada (mesmo com a senha certa) e reuso de refresh token detectado. Variar
  corpo, status ou tipo de erro por condição vira oráculo de enumeração.
- **O BCrypt roda sempre no login**, inclusive para usuário inexistente, inativo ou trancado
  (`IPasswordHasher.HashFicticio`). Nenhum `return` antecipado antes da verificação de senha.

## Prefixo `/api`

A API é servida **somente** sob `/api`: uma guarda em `Program.cs`, **logo acima** do
`app.UsePathBase("/api")`, devolve 404 quando `Request.Path` não começa por `/api` (comparação
ordinal — `/API/setores` também recebe 404, para não gravar o cookie de refresh sob um `Path` de
casing diferente). A guarda testa `Path`, não `PathBase`: sob sub-application/virtual directory do
IIS o host já entrega `PathBase` preenchido em toda requisição, e um predicado sobre `PathBase`
deixaria `/setores` passar sem prefixo nenhum — só ler o `Path`, antes do `UsePathBase` tirar o
prefixo dele, cobre esse caso. O front nunca escreve o prefixo à mão: quem o aplica é o `rota()` de
`web/src/api/client.ts`, e chamada nova passa o caminho **sem** prefixo (`/setores`) — escrever
`/api/...` no call site duplicaria.

Existe por uma colisão real: as rotas do SPA (`/setores`, `/materiais`, `/pedidos`, `/pedidos/:id`)
têm os mesmos caminhos dos endpoints, e sem prefixo dar F5 numa dessas telas faz o navegador pedir o
**documento** à API, que responde 401 (navegação não carrega `Authorization: Bearer`). Aconteceu no
e2e da Fase 1A.

**Fechado em 2026-08-04.** Até então `UsePathBase` respondia nos dois caminhos — ele não é branch,
tira o prefixo quando existe e deixa passar quando não existe — e enquanto os caminhos nus
respondessem a colisão de produção continuava de pé. A guarda fechou isso e as 125 URLs literais dos
testes de endpoint foram reescritas junto. O `Path` do cookie de refresh acompanha o `PathBase`
(`/api/auth`) em vez de ser literal, para o cookie ser gravado sob o mesmo prefixo em que o refresh
atende. Coberto por `AuthEndpointsTests.PrefixoDeApi.cs`.

**Restrição de ordem de pipeline — cumprida assim (2026-11-25).** A guarda é um 404 cego para tudo que
não começa com `/api`, então o SPA tem de vir **antes** dela, senão ela devolve 404 para `index.html`, os
assets e toda rota do SPA, com sintoma de "o build do front não subiu". Em `Program.cs`, logo acima da guarda,
`if (SpaDaApi.Disponivel(app.Environment)) app.UsarSpa();` registra um ramo (`MapWhen`) que atende o que **não**
começa com `/api` (comparação ordinal), com `UseStaticFiles` e um terminal que serve o `index.html`. A API tem
**dois modos**: com `wwwroot/index.html` (a imagem do container põe o build do Vite ali) ela serve o SPA; sem
ele fica só-API, exatamente como antes, e a guarda responde 404 a tudo fora de `/api`. No modo SPA, o que
começa com `/api` segue para a guarda e a API, como sempre. O resto, uma frase por caso:

- `GET`/`HEAD` de arquivo que existe em `wwwroot` devolve o arquivo, com `Cache-Control: public,
  max-age=31536000, immutable` sob `/assets/` (nome com hash) e `no-cache` fora dele.
- `GET`/`HEAD` de caminho cujo último segmento não tem extensão e não é arquivo devolve o `index.html`, com
  `no-cache` (é o F5 numa rota do SPA, como `/pedidos/5`).
- `GET`/`HEAD` de caminho **com extensão** que não existe responde **404**, e não o `index.html`: o cliente
  aberto antes de um deploy pede `/assets/index-velho.js`, e receber HTML com 200 no lugar do script deixaria a
  tela branca sem erro útil; o 404 aparece no console.
- `/API/x` (só na caixa) continua 404, pelo mesmo motivo do cookie de refresh descrito acima.
- Qualquer outro método fora de `/api` (`POST /pedidos`, `POST /auth/login`) responde 404.

Coberto pelos testes `Spa_*` e `Sem_wwwroot_a_raiz_responde_404` de `AuthEndpointsTests.PrefixoDeApi.cs`.

## O que evitar (decisões já descartadas — não reabrir sem justificativa nova)

- Windows Authentication (decidido: login próprio + JWT)
- PWA/offline no MVP (decidido: não necessário agora — o PWA mínimo para notificação push da Fase
  3C, sem cache de API, não reabre esta decisão; ver `specs/03-arquitetura-tecnica.md`)
- Rastreamento por serial individual (decidido: lote agregado)
- Criar Peça e Item como tabelas separadas (decidido: tabela recursiva única)
- Roteiro de setores fixo por tipo de peça (decidido: pode variar por pedido/agrupamento)

## Comandos

Antes de qualquer coisa, para saber onde o checkout está — branch, HEAD, upstream, árvore suja e
Docker, medidos, não lembrados:

```bash
bash scripts/estado
```

`--testes` acrescenta as suítes (caro: front ~15s, backend ~2min). Ele **observa e não age**: não
sobe o banco, porque ação com efeito colateral não pertence a um script cujo propósito é medir. Um
hook `SessionStart` (em `.claude/settings.json`) já roda a forma barata na abertura da sessão e
injeta o resultado como contexto.

`.claude/settings.json` também versiona `worktree.bgIsolation: "none"`. A review de 2026-08-25
sugeriu separá-lo como "preferência de máquina" — **não é**, e por isso ele fica: é o que permite
subagente em segundo plano escrever no checkout principal, e o fluxo deste projeto é exatamente
esse (implementer, fix pass e review despachados sobre a árvore de trabalho). Com o padrão
`"worktree"`, todo agente em background pararia antes de editar. Quem clonar o repositório e usar o
mesmo fluxo precisa dos dois; por isso o arquivo é versionado inteiro. O que **não** entra nele é
credencial ou caminho de máquina — para isso existe `.claude/settings.local.json`.

### Sessão na nuvem (claude.ai/code): o que o container não traz

Um container de cloud nasce com **este** repositório e nada mais. Antes de qualquer tarefa, duas
coisas, nesta ordem:

1. **O ledger.** Anexe `rufino-bot/rastru-tcc` à sessão (pelo nome **atual** — ver a seção do ledger
   logo a seguir) e clone-o **direto** como `.superpowers/` na raiz deste checkout. Clonado como
   diretório, ele cai no `.superpowers/` do `.gitignore`; um symlink não cai (a regra só casa
   diretório), e aí seria preciso excluí-lo em `.git/info/exclude`. Medido em 2026-09-24: anexado pelo
   nome antigo (`rastru-ledger`, que o GitHub redireciona), o clone funcionou mas o push veio
   recusado; pelo nome atual, o push funcionou. Depois de clonado, leia o cartão de retomada no topo
   de `.superpowers/sdd/progress.md`.
2. **As skills `superpowers`** (`brainstorming`, `writing-plans`, `subagent-driven-development`…). O
   fluxo deste projeto depende delas, e elas **não** vêm no container: quem as instala é o setup
   script do ambiente de cloud, configurado pelo dono do projeto. Se `brainstorming` e
   `subagent-driven-development` não aparecem entre as skills disponíveis na abertura, **pare e
   avise** — não as instale por conta própria no meio da sessão, e não siga o fluxo "de cabeça"
   sem elas: a regra do gate de review exige a skill invocada.
3. **O backend, quando a tarefa toca `src/` ou `tests/`:** rode `bash scripts/backend-na-nuvem`. O
   container nasce sem `dotnet` e com o Docker parado; o script instala o SDK se faltar, sobe o
   `dockerd` e chama o `scripts/banco-de-teste`, que sobe o SQL Server do `docker compose` e cria o
   banco com schema e seed (o mesmo script que o CI usa, sem root). É idempotente. Medido
   em 2026-09-26, em `44b1d54` (merge da Fase 3 backend): depois dele, `dotnet build -warnaserror` sai
   com 0 warnings e `dotnet test Rastreamento.slnx -m:1` passa 785 de 785 (403 Application, 115
   Infrastructure, 267 Api). Rode a suíte sempre com esse comando (ver "Processos de teste também
   competem pelo banco"). O SDK vem do arquivo do Ubuntu
   (`dotnet-sdk-10.0`), não do `dotnet-install.sh`, cujo host de download a rede do ambiente recusa.
   O setup script do ambiente pode instalar o SDK de antemão (`apt-get update -qq || true;
   DEBIAN_FRONTEND=noninteractive apt-get install -y -qq dotnet-sdk-10.0`), o que só poupa ~1 min;
   Docker e banco sobem na sessão, pelo script.

### O ledger tem repositório próprio, e o script vigia isso

`.superpowers/` — ledger, briefs, relatórios, histórico de fase — é um **repositório git separado e
privado** (`rufino-bot/rastru-tcc`), desde 2026-08-25. Não é submodule: são dois repos
independentes na mesma árvore, e este aqui ignora `.superpowers/` na raiz (`.gitignore:6`). Nada do
código muda por causa disso.

Existe porque aquele conteúdo é o **único** registro das decisões, medições e dívidas do projeto, e
até então vivia no disco de uma máquina só. Ficam de fora dele os pacotes `.diff` de review (o
nome de cada um é o par de SHAs — `git diff A..B` reconstrói) e o estado de runtime do brainstorm.

**Ele também guarda os documentos do TCC** (`proposta/`, desde 2026-09-07) — e é daí que veio o
nome novo, `rastru-tcc`, que em 2026-09-07 substituiu `rastru-ledger`. O motivo de esses documentos
não viverem no repositório de código é que **este aqui é público**, e o que falta preencher na
proposta é nome, telefone e e-mail dos **dois** estudantes, mais o orientador. Publicar dado
pessoal de terceiro por conveniência de versionamento não é decisão que se tome de passagem. A
regra que fica: documento de TCC com dado de identificação vai para o repositório privado, nunca
para `docs/` daqui.

**O resíduo do rename está FECHADO, e o adiamento dele vale registro.** O comentário de
`scripts/desarma-gitignore-do-sdd` citava `rastru-ledger`, e ficou assim de propósito por quatro
dias: aquele arquivo **nasceu na branch da Fase 2** (`91e8a6f`) e não existia em `main`, então
consertá-lo enquanto a fase corria exigiria um commit avulso naquela branch, logo antes da review
dela — e um commit avulso na véspera da review é exatamente o que suja o escopo do gate. A saída
foi nomear o resíduo aqui, para quem revisasse a Fase 2 não o contar como achado dela, e fechá-lo
depois do merge. **Corrigido em 2026-09-11**, no rebase deste PR sobre o `main` já com a Fase 2, de
modo que o rename fecha inteiro num PR só. Medido depois: `grep -rn "rastru-ledger" scripts/`
devolve **zero**, e `bash scripts/desarma-gitignore-do-sdd` continua saindo em 0.

As menções que restam ao nome antigo são **narrativa histórica** — este parágrafo, o de cima, e o
ledger, que registra as decisões na ordem em que foram tomadas. A fonte de verdade da URL nunca foi
o texto: é o `git remote -v` de `.superpowers/`.

`scripts/estado` confere duas coisas na abertura, porque as duas falhas desta cópia são
**silenciosas** e só apareceriam no dia de trocar de máquina:

1. **trabalho sem commit ou sem push** — registro que existe só localmente não é backup;
2. **`sdd/.gitignore` recriado com `*`** — ele é redundante aqui (a raiz já ignora a pasta) e
   destrutivo lá, onde ignora o ledger inteiro. Já aconteceu **três vezes**. A primeira foi pega
   com `git check-ignore -v` antes do primeiro `git add`, senão o repositório teria nascido vazio
   de conteúdo; a de **2026-09-02** deu o mecanismo, medido e não inferido:
   `scripts/sdd-workspace:21` da skill `subagent-driven-development` faz
   `printf '*\n' > "$dir/.gitignore"` **incondicionalmente**, e é chamado tanto por `task-brief`
   quanto por `review-package`. Ou seja: o arquivo volta **a cada task** que gere brief ou pacote
   de review, não de vez em quando. A premissa do script (o comentário dele trata o diretório como
   scratch descartável do repo do projeto) era verdadeira até 2026-08-25 e deixou de ser.

   **Conferir só na abertura não basta**, e isso também foi medido: a ocorrência de 09-02 nasceu
   às 07:39, depois da abertura das 07:25, no primeiro `review-package` da sessão. Por isso existe
   **`scripts/desarma-gitignore-do-sdd`**, ligado a dois hooks em `.claude/settings.json`
   (`PostToolUse` de `Bash`, e `SubagentStop` para o caso de o subagente ter rodado o script). Ele
   apaga o arquivo quando o conteúdo é **exatamente** `*`, e **não toca** em nenhum outro conteúdo
   — exclusão deliberada que alguém escreva ali sobrevive. Os três casos (positivo, conteúdo
   deliberado, arquivo ausente) foram exercitados quando o script nasceu, e o hook foi visto
   disparar ao vivo. O `scripts/estado` continua conferindo na abertura, como segunda rede.

   **O modo de falha é silencioso, e é por isso que a guarda é automática em vez de um lembrete:**
   `git add -A` pula untracked ignorado sem reclamar. Um `git add` explícito falha alto — foi o que
   salvou em 09-02 —, mas isso é sorte da forma do comando, não guarda.

   **O alcance do hook, medido — ele não é absoluto.** `PostToolUse` roda **entre** chamadas de
   ferramenta, então o arquivo que um `review-package` acabou de criar continua lá até aquela
   chamada terminar. Medido na mesma sessão de 09-02: conferido **dentro** da chamada que rodou o
   script, o arquivo existia; na chamada seguinte, ausente. Consequência: um
   `review-package && git add -A` **numa só chamada** escaparia da guarda — e é a combinação exata
   dos dois parágrafos acima. O que fecha isso não é técnica e sim forma: gerar brief ou pacote é
   uma chamada, `git add` é outra, e o `git add` do ledger vai por caminho explícito.

   **O segundo limite, medido em 2026-10-09: o diretório de trabalho.** O script resolvia a raiz
   do projeto com `git rev-parse --show-toplevel`, a partir do cwd de quem o chama, e o hook roda no
   cwd que a última chamada de Bash deixou. Quando essa chamada terminava dentro de `.superpowers/`,
   que é outro repositório git, o `rev-parse` devolvia a raiz do **ledger**, o alvo virava
   `.superpowers/.superpowers/sdd/.gitignore`, que não existe, e o script saía com 0 sem apagar nada:
   com cwd na raiz do código ou em `web/` o arquivo era apagado, com cwd em `.superpowers/` ele
   continuava lá, e o hook ao vivo deu o mesmo resultado. Está **consertado**: a raiz agora vem da
   **localização do próprio script** (`BASH_SOURCE`, o mesmo idioma do `scripts/estado`), sem `git` e
   sem depender do cwd. Há duas evidências, e são **separadas**. A primeira é do **script** rodado
   direto, de novo na data: cwd na raiz do código, em `.superpowers/`, em `web/` e fora de qualquer
   repositório (`C:/`) apagam; conteúdo deliberado fica intocado; arquivo ausente sai com 0 sem
   saída — e a versão antiga, com cwd em `.superpowers/`, serviu de controle negativo (não apagou).
   Esses casos não passam pelo hook. A segunda é do **hook ao vivo**, também em 2026-10-09: com o
   script consertado no checkout principal, uma chamada de Bash criou `.superpowers/sdd/.gitignore`
   com `*` e **terminou com o cwd dentro de `.superpowers/`**; na chamada seguinte o arquivo tinha
   sumido, apagado pelo `PostToolUse` real. Isso prova que o conserto funciona pelo hook com o cwd no
   ledger e que o Claude Code passa `CLAUDE_PROJECT_DIR` ao hook — sem ela, o fallback não alcançaria
   o script. O comando do hook chama o script por `${CLAUDE_PROJECT_DIR:-.}`, e o fallback `.` é o
   que valeria **sem** a variável: ele só acha o script com o cwd na raiz, e de dentro de
   `.superpowers/` ou de `web/` o `bash` não o encontra (medido rodando o comando sem a variável: sai
   com 127, engolido pelo `|| true`, e o arquivo fica). Isso fecha o limite do cwd e **só** ele: o
   limite "entre chamadas" do parágrafo «O alcance do hook, medido — ele não é absoluto.» continua
   valendo, e o hook segue não sendo absoluto.

Backend (solution `Rastreamento.slnx`, na raiz):

```bash
docker compose up -d          # PRÉ-REQUISITO dos testes de integração (ver abaixo)
dotnet build Rastreamento.slnx -warnaserror    # o build tem que ficar em 0 warnings
dotnet test  Rastreamento.slnx -m:1             # suíte inteira, um projeto de teste por vez (ver abaixo)
```

Um projeto de teste por vez, enquanto se itera:

```bash
dotnet test tests/Rastreamento.Domain.Tests           # (vazio por enquanto)
dotnet test tests/Rastreamento.Application.Tests      # casos de uso, com fakes — não precisa de banco
dotnet test tests/Rastreamento.Infrastructure.Tests   # hashers + mapeamento EF (parte precisa de banco)
dotnet test tests/Rastreamento.Api.Tests              # ponta a ponta (a maior parte precisa de banco)
```

Frontend: ainda não criado (Fase 1 em diante).

### CI

O workflow `.github/workflows/ci.yml` (nome `CI`, desde 2026-11-25; spec
`docs/superpowers/specs/2026-11-25-ci-cd-design.md`, seção 4) roda em todo PR para a `main` e em todo push na `main`,
com três jobs em paralelo e sem segredo algum:

- **`backend`**: instala o .NET 10, prepara o banco com `bash scripts/banco-de-teste` (o mesmo script que o
  `scripts/backend-na-nuvem` chama: sobe o `sqlserver` do `docker-compose.yml`, cria o banco `Rastreamento` e aplica o
  `specs/02-modelo-de-dados.sql` e o `db/seed.sql`, só se o banco ainda não tem `dbo.Usuario`), roda
  `dotnet build Rastreamento.slnx -warnaserror` e `dotnet test Rastreamento.slnx -m:1`, e publica os `.trx` como o
  artefato `resultados-do-backend`.
- **`front`**: em `web/`, `npm ci`, `npm test -- --run --maxWorkers=2` e `npm run build` (Node 22).
- **`imagem`** (parte 2 do CI/CD; `ubuntu-24.04`, 30 min, `permissions: contents: read`, sem segredo): baixa antes, com até
  cinco tentativas e pausa crescente, as duas imagens de terceiros do Compose (`mcr.microsoft.com/mssql/server:2022-latest` e
  `caddy:2`), porque o Docker Hub responde 429 de vez em quando e o `up` do `subir-local.sh` não tenta de novo; depois roda
  `bash deploy/subir-local.sh`, que constrói a imagem do `Dockerfile`, sobe o SQL Server, prepara o banco novo da HML **com
  a massa de vitrine** (`banco preparar`, `Banco__Vitrine=true`), sobe a API e o Caddy com TLS local e roda a verificação
  C13 (`deploy/verificar.sh`). Em falha, chama `bash deploy/subir-local.sh --logs`, e **sempre** termina com
  `bash deploy/subir-local.sh --derrubar` (contêineres, volumes e `deploy/local/`). Prova, portanto, que a imagem constrói,
  que o banco novo nasce com a vitrine e que a C13 passa contra o Compose de verdade.

Os três jobs, `backend`, `front` e `imagem`, são **check obrigatório da `main`** desde 2026-11-26, configurados pelo
usuário em Settings → Rules/Branches depois do merge do PR rufino-bot/rastru#43. Renomear um job quebra essa proteção em silêncio, então o nome só muda junto com a regra.
Primeira execução: PR rufino-bot/rastru#42, em `44d209e` (2026-11-25), run https://github.com/rufino-bot/rastru/actions/runs/45679448031. O job `backend` ficou verde em 7 min 01 s (build com 0 avisos; Api 617, Application 1.335, Infrastructure 367, 0 falhas; a `Api.Tests` levou 5 min 7 s; artefato `resultados-do-backend` publicado) e o job `front`, verde em 2 min 23 s (2.425 testes em 147 arquivos; `npm run build` ok). Essa execução é anterior ao job `imagem`. Primeira execução do `imagem`: PR rufino-bot/rastru#43, em `36b6b9b` (2026-11-26), run https://github.com/rufino-bot/rastru/actions/runs/45811611394: os três jobs ficaram verdes, `backend` em 7 min 19 s, `front` em 1 min 54 s e `imagem` em 1 min 26 s (constrói a imagem do zero num `ubuntu-24.04` limpo, cria o banco novo, garante o login `rastru_hml`, passa os seis itens da C13 e o `--derrubar` limpa tudo).

**CI vermelho que passa ao rodar de novo é registrado, não só re-rodado**: o nome do teste e o link da execução vão
para o ledger da fase em curso (seção 4 da spec). Há um flaky conhecido no front (`lembra o Setor cuja fila
carregou`, descrito na seção «Pré-requisito externo dos testes») e um histórico de deadlock na suíte de Api, já
mitigado; re-rodar sem anotar apagaria a evidência de que um deles voltou, ou de que apareceu um terceiro.

### Pré-requisito externo dos testes

Parte da suíte roda contra o **SQL Server real**, não contra banco em memória — é o que
prova o mapeamento EF, os lifetimes do DI, a atomicidade da rotação de refresh token, a
queima da família de tokens no reuso e o lockout de conta ponta a ponta.

**O banco de dev é descartável** (autorização do dono do projeto, 2026-08-17): pode ser
derrubado, regenerado e populado à vontade. A restrição antiga que vivia neste parágrafo — "não
derrubar o SQL Server" — **não vale mais**, e não é motivo válido para deixar uma contagem sem
reconferir.

A suíte do backend tem **1.878 testes** (medido em 2026-11-04, em `816e621`, **executando** a suíte inteira com
`dotnet build Rastreamento.slnx -warnaserror` — 0 warnings, 0 erros — e `dotnet test Rastreamento.slnx -m:1`: 481
(Api) + 1.083 (Application) + 314 (Infrastructure) = 1.878, todos passando, e 0 em Domain, que não tem teste algum; a
métrica é a de testes executados, em que cada caso de `[Theory]` conta como um). Contra a base da 5B-1 (`010198d`, medida
executando no mesmo dia: 414 + 1.036 + 286 = 1.736), entraram **142** testes (67 em Api, 47 em Application e 28 em
Infrastructure), que são o delta da 5B-1. A medição anterior do parágrafo (2026-10-22, em `4a0fca4`) não serve de
base para isso: o intervalo até `816e621` inclui o fim da 5A. A do
frontend tem **1.912 testes em 106 arquivos** (medido na mesma data e no mesmo commit com `npm test -- --run
--maxWorkers=2`, em `web/`, que executa a suíte do Vitest; o `npm run build` fecha o ciclo, porque o Vitest não faz
typecheck, e passou). Contra a medição de 2026-10-22 (1.878 em 105 arquivos) são +34 testes e +1 arquivo, que vêm da
conferência da 5A e não da 5B-1; contra a base da 5B-1 (1.911 em 106) é +1 teste, a linha da entrada `baixa` em
`permissoes.ts` espelhada pelo teste de espelhamento. **Remedido em 2026-11-05**, na branch com o front da 5B-1 (HEAD
`7e76b4f`), com o mesmo comando: **2.050 testes em 116 arquivos**, todos passando, e o `npm run build` passou; contra a
base da 5B-1 (1.911 em 106) são +139 testes e +10 arquivos, que são o front dela.

**Remedido em 2026-11-05, depois do fix wave da review de branch** (HEAD `e011e84`, **executando** as quatro coisas
que o ciclo pede): `dotnet build Rastreamento.slnx -warnaserror` com 0 warnings e 0 erros; `dotnet test
Rastreamento.slnx -m:1` com **1.886 testes**, todos passando (485 em Api, 1.086 em Application e 315 em
Infrastructure; 0 em Domain); em `web/`, `npm test -- --run --maxWorkers=2` com **2.070 testes em 117 arquivos**,
todos passando, e `npm run build` passou. A métrica é a de testes executados. O backend ganhou 2 em Api (a Fila de
Pedido concluído e o pai Avulso cujos filhos saíram todos) e 3 em Application (a calculadora com o filho que saiu do
projeto); o front ganhou 1 (o "Descartar tudo" do Agrupamento acompanhando o estorno do painel do nó). Contra a
medição de `7e76b4f` (2.050 em 116), os +20 testes e +1 arquivo do front vêm dos ajustes da conferência (F1 a F3) e
deste fix wave, não da 5B-1 em si.

**Remedido de novo em 2026-11-05, na rodada 2 do fix wave** (HEAD `11ee76e`; o único código novo é o teste de
`a40644f`): `dotnet build Rastreamento.slnx -warnaserror` com 0 warnings e 0 erros, e `dotnet test Rastreamento.slnx
-m:1` com **1.887 testes**, todos passando (486 em Api, 1.086 em Application e 315 em Infrastructure; 0 em Domain; a
métrica é a de testes executados). O +1 em Api é o teste das Tarefas e da contagem com o Roteiro de dois passos. O front
não ganhou teste: a rodada só tocou um JSDoc, e o arquivo da `AgrupamentoDetalhePage` (110 de 110) e o `npm run build`
passaram; a suíte inteira do front segue com os 2.070 em 117 arquivos da medição anterior, sem ter sido reexecutada.

**Remedido em 2026-11-07, com o backend da Fase 5B-2 na branch** (HEAD `c06f613`, com este passe só de prosa por cima do
código): `dotnet build Rastreamento.slnx -warnaserror` com 0 warnings e 0 erros, e `dotnet test Rastreamento.slnx -m:1`
com **2.027 testes**, todos passando (554 em Api, 1.137 em Application e 336 em Infrastructure; 0 em Domain, que não
tem teste algum; a métrica é a de testes executados, em que cada caso de `[Theory]` conta como um). Contra a medição de
`11ee76e` (1.887) são **+140 testes** (+68 em Api, +51 em Application e +21 em Infrastructure), que são o backend da
5B-2 até aqui. O front foi remedido logo abaixo, depois do código dele. A suíte tem de rodar **uma vez por vez**: duas execuções de `dotnet test` ao mesmo tempo contra
o mesmo banco dão deadlock no `DisposeAsync` dos cenários (visto nesta medição, ao disparar duas por engano; a execução
única passou).

**Remedido em 2026-11-07, com o front da Fase 5B-2 na branch** (HEAD `094d58a`): em `web/`, `npm test -- --run
--maxWorkers=2` com **2.185 testes em 126 arquivos**, todos passando, e `npm run build` passou. A métrica é a de testes
executados. Contra a medição de 2026-11-05 (2.070 em 117) são **+115 testes e +9 arquivos**, que são o front da 5B-2 até
aqui: o cliente `api/retrabalho`, o `usePermissoesDaReposicao`, os sete componentes de `web/src/retrabalho/` e os testes
novos da `PedidoDetalhePage`, do `HistoricoDeBaixas` e da `LinhaDePedido`. A suíte do backend segue a medição acima.

**Remedido em 2026-11-12, depois do fix wave da review de branch da 5B-2** (HEAD `9916e58`, o commit anterior ao que escreveu este parágrafo,
com a branch já com os ajustes F1 a F5 da conferência), **executando** o ciclo inteiro: `dotnet build Rastreamento.slnx
-warnaserror` com 0 warnings e 0 erros; `dotnet test Rastreamento.slnx -m:1` com **2.055 testes**, todos passando (561
em Api, 1.158 em Application e 336 em Infrastructure; 0 em Domain); em `web/`, `npm test -- --run --maxWorkers=2` com
**2.220 testes em 126 arquivos**, todos passando, e `npm run build` passou. A métrica é a de testes executados. O fix wave
acrescentou 6 testes ao front e, no backend, os de Api (os dois 409 do excluir nó, o `NumeroLongoDemais` e a frase do
`AbaixoDoReclamado` com Retrabalho), os de Application (os dois 409 do excluir nó, o QPP da cópia e os quatro do
`NumeroDoRetrabalho`).

Na primeira execução do frontend da medição de 2026-11-04 (1.912) **1 de 1.912**
ficou vermelho, o `lembra o Setor cuja fila carregou` da `FilaDoSetorPage`; o arquivo isolado passou 3 de 3 e a
segunda execução da suíte passou 1.912 de 1.912; causa não investigada. O "passa
785 de 785" da seção de nuvem acima é de 2026-09-26 (em `44b1d54`: 267, 403, 115 e 0),
não do estado atual. Quantos
exatamente **precisam** do SQL Server (em vez de fake) **não foi remedido nesta passada** — isso
exigiria rodar a suíte de verdade (não só descobrir os testes) com o banco fora do ar e ver o que
falha por erro de conexão em vez de mensagem útil, e a execução de 2026-10-22 não separou
os testes por dependência de banco. O que se sabe
por leitura de código, sem precisar rodar nada: `Application.Tests` usa fakes e não precisa de
banco (nenhum teste seu); `Infrastructure.Tests` e `Api.Tests` precisam **em parte**, sem a fração
medida.

**Paralelismo do xUnit contra um banco só.** O xUnit roda classes de teste em paralelo dentro do
mesmo assembly, e o SQL Server de dev é compartilhado — duas classes que escrevem na **mesma
tabela** interferem uma na outra. Isso já produziu dois flakies nesta fase; o segundo
(`ComponenteMappingTests.Busca_em_branco_nao_filtra_nada`, que compara duas contagens sem escopo)
falhava em **4 de 10** execuções da suíte de Infrastructure, nos dois sentidos: insert concorrente
inflando o total e limpeza concorrente derrubando-o. A regra que saiu disso: **teste novo que
escreve numa tabela já escrita por outra classe entra na mesma `[Collection]` daquela tabela** —
hoje `ColecaoQueEscreveEmComponente` (`tests/Rastreamento.Infrastructure.Tests/Persistence/`),
aplicada a `ComponenteMappingTests`, `ReceitaPadraoMapeamentoTests` e
`ReceitaPadraoRepositoryTests`. Serializar só as classes que disputam a tabela, e não o assembly
inteiro: o resto da suíte não paga por isso. Escopar a asserção (prefixo por teste) é a alternativa
e é melhor quando dá — só não dá quando o que se afirma é uma contagem global.

**`[Collection]` não atravessa processo — medido em 2026-08-22.** A mitigação acima não bastou:
`Busca_em_branco_nao_filtra_nada` continuou intermitente (4 vermelhas em 20 execuções da solução)
porque quem escrevia na janela entre as duas consultas era **outro assembly** — `Api.Tests`, em
outro processo — e `[Collection]` só serializa classes dentro do mesmo assembly. Reproduzido em
ambiente controlado (escrita concorrente em `dbo.Componente` durante o teste): **11 vermelhas em 30**
antes (~37%, em duas rodadas de 10 e 20), **0 em 40** depois, na mesma bancada. O conserto foi **escopar a asserção**: o teste afirma sobre as linhas do
próprio prefixo (`Itens` de uma página só, `Tamanho = int.MaxValue`, para a linha do prefixo nunca
cair fora da página) em vez de comparar dois `Total` globais. A regra geral que fica: **asserção
sobre contagem global de tabela compartilhada é flaky por construção** — nenhuma `[Collection]`
resolve, porque o outro escritor pode estar em outro processo. Escope, ou afirme só o que é monótono
(`Total >= n` das linhas que o próprio teste inseriu).

**Processos de teste também competem pelo banco — por isso `-m:1`.** A lição acima ("`[Collection]`
não atravessa processo") vale igual entre PROJETOS de teste: por padrão o MSBuild roda os `dotnet
test` de `Infrastructure.Tests` e `Api.Tests` em processos separados, em paralelo. Sob SERIALIZABLE
(spec da Fase 3, seção 8.1), dois processos escrevendo no livro (`Movimentacao`) ou em
`EstruturaRoteiro` deadlockam por range lock de fim de índice — um nó novo sempre cai no mesmo
"gap". O retry de 1205 (`ExecucaoRepository.EmTransacaoAsync`, no máximo 3 tentativas no total)
reduz isso, mas não elimina: quando as 3 terminam em deadlock a resposta é um 409 limpo, o risco
residual aceito na spec — e um teste que o recebe fica vermelho. Medido na Task 11 (Fase 3, fix round 3): `-m:1` força o
MSBuild a rodar um projeto de teste por vez (confirmado por amostragem de processo — nenhum
`testhost` de dois projetos coexiste) e a suíte fica verde onde, sem `-m:1`, era intermitente.

**O `-m:1` não basta *dentro* de um assembly — `Api.Tests` roda sem paralelização entre classes.**
Medido em 2026-10-01: com a API parada e `dotnet test Rastreamento.slnx -m:1`, a suíte falhava
intermitentemente, sempre em `Api.Tests` — 4 execuções vermelhas em 7 na branch do Plano 2 dos filtros
e 1 em 5 na `main` (medição do usuário); na sessão de nuvem (4 núcleos, binários da `main` em
`1594c23`), 1 em 10 com o paralelismo padrão e 2 em 10 com `-- xUnit.MaxParallelThreads=16` (não se
verificou que esse parâmetro surtiu efeito: é uma amostra só, 3 em 20). O ciclo é de classes paralelas
do **mesmo** processo, que o `-m:1` não alcança. Por isso o assembly declara
`[assembly: CollectionBehavior(DisableTestParallelization = true)]`
(`ParalelizacaoDaSuiteDeApi.cs`), e o teste-guarda é
`Paralelizacao_entre_classes_fica_desligada_neste_assembly`, que morre se o atributo sair. O atributo
serializa classes, não a concorrência que um teste dispara dentro de si (`CorridaNaQueimaDeFamiliaTests`).
`Infrastructure.Tests` continua paralela, porque não apareceu em nenhuma dessas medições. Depois do
atributo (e do conserto de `GravarArvoreAsync`, que leva criar Peça e acrescentar filho para a transação
da execução), na mesma bancada e nas mesmas duas variantes: **0 vermelhas em 20** (`b03607b`). O custo é
de tempo: a `Duration` de `Api.Tests` foi de 33–47 s para 46–55 s. Os `.trx` das 40 execuções estão no
ledger do plano (`.superpowers/sdd/2026-10-01-deadlock-na-suite-de-api/`).

```bash
docker compose up -d
# aplicar, uma vez, no banco `Rastreamento` de localhost:1433 (sa / Your_strong_Pass123):
#   specs/02-modelo-de-dados.sql   (schema — fonte de verdade)
#   db/seed.sql                    (perfis + usuário admin / Admin@123)
#   db/seed-demo.sql               (OPCIONAL — massa de demonstração, Fase 1C)
```

**`db/seed-demo.sql` é opcional e não obrigatório** — a suíte **nunca o carrega** no banco compartilhado
(`Rastreamento`), e é isso que a torna determinística numa máquina qualquer. Desde a parte 2 do CI/CD
(2026-11-26) a suíte não o ignora mais ao pé da letra: o `CriadorDeBanco` o carrega no banco novo com
`vitrine = true` (o da HML), e os testes `MassaDaVitrineTests` e
`Criacao_interrompida_nao_deixa_banco_com_o_nome_final` o carregam num banco descartável **próprio**, que nasce e
é apagado no teste; nenhum teste depende de ele estar no banco compartilhado. Mas quem regenerar o banco **sem** ele
perde a massa de verificação manual (54 Componentes, 17 Materiais, 10 Setores, 3 receitas completas) e vai achar
que a tela está quebrada quando ela só está vazia. A dependência continua de **mão única**: a verificação manual e a
vitrine usam o demo, e a suíte não depende dele no banco compartilhado.

É idempotente (`MERGE` no catálogo, `INSERT…WHERE NOT EXISTS` nas receitas, sempre chaveado por
código/nome — nunca por Id), então rodá-lo de novo num banco que já o tem não duplica nada.
**Carregue-o com `-f 65001`**, e por `docker cp` + `-i` (o compose não monta o repo dentro do
container): a acentuação dos nomes de setor é `NVARCHAR` e, se a codepage se perder na carga, os
dados entram corrompidos **e o banco fica verde assim mesmo**. O teste de que sobreviveu não é
olhar: é medir o code point (`Rebarbação` tem `LEN = 10`; lido como Latin-1 daria 12).

**`db/massa-carga-6a.sql` é opcional, como o `seed-demo.sql`, e a suíte também o ignora** (`grep -rn "massa-carga-6a"`
em `src/` e `tests/` devolve zero). É a massa de carga do Panorama da Fase 6A (C14), e serve também à conferência visual da
Peça com filhos (C5): 50 Pedidos abertos `CARGA-6A-001` a `050`, um Agrupamento Avulso, 10 Peças e 5 Itens por Peça (3.000
nós), Roteiro de 4 passos e cerca de 66 mil linhas do livro, só com `Inicio`, `Termino`, `Entrega` e `Montagem` válidos, em
lotes parciais. **Segue a regra de montagem:** os Itens correm o Roteiro e esperam em `AguardandoMontagem` do Corte, e a Peça
só inicia um lote por uma `Montagem` (a linha de `dbo.Montagem`, a baixa de cada Item e o `Inicio` apontando-a); há Pedidos
com a Peça ainda não iniciada (o Item é a parte mais parada), com ela iniciada em parte dos lotes e em todos. Não tem
estorno, perda, aferição, liberação, expedição nem reposição. Cria os próprios Setores (`CARGA-6A …`) e Componentes
(`CARGA-6A-C01` a `10`) por nome/código, sem depender do `seed-demo.sql`, e usa o `admin` do `db/seed.sql`. É idempotente: o
que já existe não é recriado, e o livro só é gerado para os Pedidos criados na execução, tudo numa transação.
**Carregue-o com `-b -f 65001`**, por `docker compose cp` + `-i`, como os `alter-*.sql`. **O que foi medido, e só isso:** em
2026-11-19, com a massa carregada, uma execução de `dotnet test Rastreamento.slnx -m:1` passou inteira (Api 606,
Application 1.324, Infrastructure 365) e a `Api.Tests` levou cerca de 10 min. O tempo da `Api.Tests` sem a massa não foi
medido de novo, então não se sabe quanto da demora vem dela. *Hipótese não verificada:* que a lentidão seja de testes que
leem listas globais de Pedidos ou Peças. O banco de dev é descartável: quem quer a suíte sem a massa o regenera sem ela.

**`db/massa-vitrine.sql` é a massa de vitrine da HML** (D11 da spec `docs/superpowers/specs/2026-11-25-ci-cd-design.md`):
o `CriadorDeBanco` a carrega logo depois do `seed-demo.sql`, só no banco **novo** criado com `vitrine = true`, para quem abre
a HML ver cada tela com algo dentro. São oito Pedidos de fabricação, números e clientes fictícios, cada um num estágio:
`PED-1041` atrasado (entrega há 6 dias, Peças no Corte a Laser e na Dobra), `PED-1042` pausado (pausa aberta há 2 dias),
`PED-1043` no meio da produção (a Peça em 4 Setores, com lotes aguardando coleta de 2 a 9 dias), `PED-1044` com o Kit na
Solda (um conjunto montado, outro à espera de montagem e, no Corte a Laser, filhos prontos que não fecham conjunto),
`PED-1045` aguardando expedição (uma Peça aferida `Conforme`, outra `NaoConforme` com a contagem, e uma remessa parcial),
`PED-1046` com uma baixa de `MortaEmProcesso` e o Retrabalho `PED-1046-R1` que a repõe, `PED-1047` recém-aberto e
`PED-1048` concluído em duas remessas. Cada linha é a que a API gravaria para a ação (os CHECKs do livro e as regras 9 e
22 a 40 de `specs/01`), e as datas são relativas à carga. Não tem estorno, liberação, conserto, reclamação, separação,
embalagem nem "Usar a sobra". Usa os Setores e Componentes do `seed-demo.sql` por nome e código (aborta se faltarem), marca a
Solda com `UtilizaKit = 1` e usa o `admin`. É idempotente por número de Pedido: o que já existe não é recriado, e o livro só
é gerado para os Pedidos criados na execução, tudo numa transação. **Carregue-a com `-b -f 65001`**, por `docker compose
cp` e `-i`, depois do `seed-demo.sql`; os clientes são genéricos (`Cliente A` a `Cliente H`, um por Pedido, e o Retrabalho
`PED-1046-R1` fica com o `Cliente F` do original) e a massa **não tem mais texto acentuado** (os Setores que ela usa são
Corte a Laser, Dobra, Solda e Pintura), então o `-f 65001` é inócuo para ela; ele continua importando para o `seed-demo.sql`
carregado antes, e o teste de que a codepage sobreviveu é o desse parágrafo (o Setor `Rebarbação`). A cobertura é o `MassaDaVitrineTests`, num banco
descartável próprio: a suíte nunca a carrega no banco compartilhado. Medido em 2026-11-26: carregada à mão no banco de dev
depois do `seed-demo.sql`, `LEN(Cliente)` do `PED-1041` (então com acento no nome do cliente) deu 20, e a segunda carga não criou
nada. **Remedido em 2026-12-07**, depois dos clientes genéricos, no banco de dev regenerado e carregado à mão (`seed-demo.sql`
e, duas vezes, `massa-vitrine.sql`, com `-b -f 65001`): `LEN(Nome)` do Setor `Rebarbação` deu 10, a consulta de `PED-104%` deu
9 Pedidos com `Cliente A` a `Cliente H` e a segunda carga não mudou a contagem de Pedidos (9) nem a de `dbo.Movimentacao` (52).

**Banco regenerado em 2026-08-04.** Ele foi recriado do zero (`DROP DATABASE` +
`specs/02-modelo-de-dados.sql` + `db/seed.sql`) porque estava em desacordo com a fonte de
verdade: `dbo.Componente` não tinha `ArquivoSolido`/`ArquivoFoto`, que nasceram no schema depois
de o banco ter sido criado. Consequência: **os quatro blocos de `ALTER` idempotente abaixo viraram
no-op nesta máquina.** Eles continuam corretos, e necessários, para quem tiver banco anterior a
essa data — não os remova.

Num banco que já existia antes do hardening de auth, as colunas de lockout entram por `ALTER`
(o `.sql` é script de criação). É idempotente — e o `MSYS_NO_PATHCONV=1` é o que impede o Git Bash
de traduzir o caminho do `sqlcmd` dentro do container:

```bash
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF COL_LENGTH('dbo.Usuario','FalhasConsecutivas') IS NULL ALTER TABLE dbo.Usuario ADD FalhasConsecutivas INT NOT NULL CONSTRAINT DF_Usuario_FalhasConsecutivas DEFAULT (0), BloqueadoAte DATETIME2 NULL;"
```

Na Fase 1A entram as colunas de autoria, também por `ALTER` idempotente em banco pré-existente
(cobre as duas tabelas — `Pedido` e `Agrupamento` — porque é isso que o script de Task 1
efetivamente aplica):

```bash
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF COL_LENGTH('dbo.Pedido','CriadoPorUsuarioId') IS NULL ALTER TABLE dbo.Pedido ADD CriadoPorUsuarioId INT NOT NULL CONSTRAINT FK_Pedido_CriadoPorUsuario FOREIGN KEY REFERENCES dbo.Usuario(Id); IF COL_LENGTH('dbo.Agrupamento','CriadoPorUsuarioId') IS NULL ALTER TABLE dbo.Agrupamento ADD CriadoPorUsuarioId INT NOT NULL CONSTRAINT FK_Agrupamento_CriadoPorUsuario FOREIGN KEY REFERENCES dbo.Usuario(Id), CriadoEm DATETIME2 NOT NULL CONSTRAINT DF_Agrupamento_CriadoEm DEFAULT (SYSUTCDATETIME());"
```

Ainda na Fase 1A, o fix pass da Task 12 acrescenta um segundo usuário ao seed (achado B11: com
um único usuário no banco, a prova de autoria no nível HTTP era degenerada — um literal `1` no
lugar de `usuarioId.Value` coincidia com o Id do único usuário e passava). Também idempotente,
mesmo padrão do `IF NOT EXISTS` do `admin` em `db/seed.sql`:

```bash
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE NomeUsuario = 'pcp') INSERT INTO dbo.Usuario (NomeUsuario, SenhaHash, NomeCompleto, PerfilId, Ativo) SELECT 'pcp', '\$2a\$11\$gbL2eZQIk1S1zAYieDUJO.Um1Sbom9oC56Xpd3RcdYdIYRDygpSuG', 'Planejamento e Controle', (SELECT Id FROM dbo.Perfil WHERE Nome = 'PCP'), 1;"
```

**Usuários de perfil sem escrita de cadastro: `operador`/`Operador@123` (perfil `Operador`),
`movimentador`/`Movimentador@123` (perfil `Movimentador`), `separador`/`Separador@123` (perfil
`Separador`), `qualidade`/`Qualidade@123` (perfil `Qualidade`) e `gestao`/`Gestao@123` (perfil `Gestao`), no
`db/seed.sql` — os dois primeiros desde 2026-10-13, o `separador` desde a Fase 4 (2026-10-16), o `qualidade` e o
`gestao` desde a Fase 5A (2026-10-20).**
Existem para ver a tela como o chão de fábrica a vê e para verificar à mão o gating por perfil (ver a
seção Interface, "Gating de perfil vai na AÇÃO"): `admin` e `pcp` **escrevem no cadastro**, e sem um
usuário que não escreve nele não dá para provar que a AÇÃO some para quem não pode. O `operador`, o
`movimentador` e o `separador` escrevem só na execução e na separação de material: um no apontamento,
outro na entrega e o terceiro ao registrar o que levou para o nó (regra 34 de `specs/01`). O `qualidade` e o
`gestao` escrevem só no fim do caminho da Peça (Fase 5A): a Qualidade, que é a pessoa da expedição, afere, conta,
manda para conserto, pede liberação, expede e **dá baixa** (Fase 5B-1, regra 38); a Gestão responde aos pedidos de
liberação. Até essa data o
`operador` vivia só no banco de uma máquina, criado à mão em 2026-08-25 reusando o hash do `admin`, e
ficou fora do seed por decisão da Fase 1C: o seed dá ao `pcp` senha e hash distintos dos do `admin`,
de propósito, "para não virar mina para quem tentar logar depois", e versionar o hash do `admin` sob
outro nome quebraria esse padrão. **Decisão do usuário (2026-10-13): os dois entram no seed, cada um
com senha e hash próprios**, gerados com o mesmo `BCryptPasswordHasher` de produção. Isso respeita o
padrão do `pcp` e acaba com a recriação à mão a cada banco novo. O `separador` da Fase 4 seguiu o mesmo
padrão, com senha e hash próprios, também gerado com o `BCryptPasswordHasher` de produção, e o `qualidade` e o
`gestao` da Fase 5A também. O teste
`Usuario_seedado_valida_a_propria_senha_no_proprio_perfil` confere, para `pcp`, `operador`,
`movimentador`, `separador`, `qualidade` e `gestao`, a senha, o perfil e que o hash não é o do `admin`. Num banco que já existia, rodar o
`db/seed.sql` de novo os acrescenta: ele é idempotente.

Ainda na Fase 1A, decisão de domínio: `Agrupamento.Quantidade` saiu do schema — um Agrupamento é
composto por N Peças, e a contagem de Peças já responde "quantas são"; indicar uma quantidade no
Agrupamento era redundante. A quantidade com significado no domínio é `EstruturaItem.Quantidade`
("lote agregado, divisível por quantidades livres", Fase 2, intocada). `DROP COLUMN` idempotente:

```bash
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF COL_LENGTH('dbo.Agrupamento','Quantidade') IS NOT NULL ALTER TABLE dbo.Agrupamento DROP COLUMN Quantidade;"
```

Na Fase 2 entra a constraint que fecha a regra 18 no schema. **Diferente dos quatro blocos acima,
este NÃO é no-op nesta máquina:** o banco foi regenerado em 2026-08-04 a partir do `.sql`, e naquela
data a constraint ainda era comentário.

```bash
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_EstruturaItem_PecaTemComponente') ALTER TABLE dbo.EstruturaItem ADD CONSTRAINT CK_EstruturaItem_PecaTemComponente CHECK (NivelHierarquico = 'Item' OR ComponenteId IS NOT NULL);"
```

Na Fase 2B entra o schema do sólido em blob (ver `02-modelo-de-dados.sql`, tabela
`dbo.ArquivoDeComponente`). **Estes três blocos também NÃO são no-op nesta máquina**, pelo mesmo
motivo do bloco da constraint `CK_EstruturaItem_PecaTemComponente`: o banco foi regenerado em
2026-08-04, antes de este schema existir. **`TamanhoEmBytes` e `Sha256` já nascem como colunas
calculadas** no `CREATE TABLE` abaixo — quem aplicar este bloco pela primeira vez não precisa do
bloco de conversão seguinte.

```bash
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF OBJECT_ID('dbo.ArquivoDeComponente') IS NULL CREATE TABLE dbo.ArquivoDeComponente (Id INT IDENTITY(1,1) NOT NULL, NomeOriginal NVARCHAR(260) NOT NULL, Conteudo VARBINARY(MAX) NOT NULL, TamanhoEmBytes AS CAST(DATALENGTH(Conteudo) AS INT) PERSISTED, Sha256 AS CAST(HASHBYTES('SHA2_256', Conteudo) AS BINARY(32)) PERSISTED, CriadoEm DATETIME2 NOT NULL CONSTRAINT DF_ArquivoDeComponente_CriadoEm DEFAULT (SYSUTCDATETIME()), CriadoPorUsuarioId INT NOT NULL, CONSTRAINT PK_ArquivoDeComponente PRIMARY KEY CLUSTERED (Id), CONSTRAINT FK_ArquivoDeComponente_CriadoPorUsuario FOREIGN KEY (CriadoPorUsuarioId) REFERENCES dbo.Usuario(Id), CONSTRAINT CK_ArquivoDeComponente_Tamanho CHECK (TamanhoEmBytes > 0));"
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF COL_LENGTH('dbo.Componente','ArquivoSolidoId') IS NULL ALTER TABLE dbo.Componente ADD ArquivoSolidoId INT NULL CONSTRAINT FK_Componente_ArquivoSolido FOREIGN KEY REFERENCES dbo.ArquivoDeComponente(Id);"
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF COL_LENGTH('dbo.Componente','ArquivoSolido') IS NOT NULL ALTER TABLE dbo.Componente DROP COLUMN ArquivoSolido;"
```

**Emenda de 2026-09-12** (decisão do usuário, durante o fix pass da Task 2 da Fase 2B):
`TamanhoEmBytes` e `Sha256` viraram colunas **calculadas `PERSISTED`** — ver §4.1 da spec de Fase 2B
para o raciocínio. Quem tiver um banco em que a Task 1 já rodou com as duas como colunas comuns
converte com o bloco abaixo, **nesta ordem** (o `CHECK` depende da coluna, por isso vem primeiro o
`DROP CONSTRAINT` e por último o `ADD CONSTRAINT`). Idempotente: uma coluna já computed não é
recriada. **Medido nesta máquina, 2026-09-12** — `HASHBYTES('SHA2_256', ...)` sem `CAST` produz
`VARBINARY(8000)`, não `BINARY(32)`; o `CAST` para `BINARY(32)` é o que preserva o tipo fixo que o
mapeamento EF espera (achado além das cinco medições que a spec já trazia).

```bash
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ArquivoDeComponente_Tamanho') ALTER TABLE dbo.ArquivoDeComponente DROP CONSTRAINT CK_ArquivoDeComponente_Tamanho;"
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF COLUMNPROPERTY(OBJECT_ID('dbo.ArquivoDeComponente'), 'TamanhoEmBytes', 'IsComputed') = 0 ALTER TABLE dbo.ArquivoDeComponente DROP COLUMN TamanhoEmBytes; IF COLUMNPROPERTY(OBJECT_ID('dbo.ArquivoDeComponente'), 'Sha256', 'IsComputed') = 0 ALTER TABLE dbo.ArquivoDeComponente DROP COLUMN Sha256;"
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF COL_LENGTH('dbo.ArquivoDeComponente', 'TamanhoEmBytes') IS NULL ALTER TABLE dbo.ArquivoDeComponente ADD TamanhoEmBytes AS CAST(DATALENGTH(Conteudo) AS INT) PERSISTED; IF COL_LENGTH('dbo.ArquivoDeComponente', 'Sha256') IS NULL ALTER TABLE dbo.ArquivoDeComponente ADD Sha256 AS CAST(HASHBYTES('SHA2_256', Conteudo) AS BINARY(32)) PERSISTED;"
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -d Rastreamento \
  -Q "IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ArquivoDeComponente_Tamanho') ALTER TABLE dbo.ArquivoDeComponente ADD CONSTRAINT CK_ArquivoDeComponente_Tamanho CHECK (TamanhoEmBytes > 0);"
```

**Fase 3 — `db/alter-fase-3.sql`.** Daqui em diante a migração de banco anterior vive num arquivo
idempotente versionado, e não em linhas de `sqlcmd -Q` como os blocos acima: são tabelas inteiras com
vários `CHECK`, e uma linha só com elas seria impossível de revisar. Ele leva um banco anterior à Fase 3
até o `02-modelo-de-dados.sql`: a coluna `EstruturaItem.QuantidadePorPai` (com o preenchimento da seção
3.4 da spec da Fase 3), a saída de `dbo.EstruturaSetorHistorico`, o livro (`dbo.Montagem`,
`dbo.Movimentacao` e os índices) e o perfil `Movimentador`. Rodar de novo não muda nada. `-b` aborta no
primeiro erro, e `-f 65001` pelo mesmo motivo do `seed-demo.sql`:

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-fase-3.sql sqlserver:/tmp/alter-fase-3.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-fase-3.sql
```

**Fase 3D — `db/alter-fase-3d.sql`.** Mesmo formato do anterior (idempotente, `-b -f 65001`). Ele leva um
banco anterior à Fase 3D até o `02-modelo-de-dados.sql` em três blocos: a coluna `Setor.Atividade`; o
`Inicio` do pai apontando a `Montagem` (a constraint `CK_Movimentacao_MontagemSoNaBaixa` reescrita e o
índice `UX_Movimentacao_UmInicioPorMontagem`); e a tabela `dbo.PedidoPausa` com o índice
`UX_PedidoPausa_UmaAbertaPorPedido`. As montagens gravadas antes dele não têm o Início do pai, então o
banco de dev, que é descartável, deve ser **regenerado** depois da migração (seção 3.4 da spec da 3D).

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-fase-3d.sql sqlserver:/tmp/alter-fase-3d.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-fase-3d.sql
```

**Import da estrutura a partir do BOM — `db/alter-importacao-bom.sql`.** Mesmo formato dos anteriores
(idempotente, `-b -f 65001`). Leva um banco anterior ao import até o `02-modelo-de-dados.sql`: as três
tabelas do rascunho (`dbo.ImportacaoDeEstrutura`, `dbo.ImportacaoDeEstruturaComponente` e
`dbo.ImportacaoDeEstruturaFilho`), o índice filtrado de código, o índice comum de `ImportacaoId` e a FK
circular `RaizId`, criada **depois** das duas tabelas que ela liga. As FKs são `NO ACTION`, sem
`ON DELETE CASCADE` (quem apaga um rascunho é a aplicação, em ordem). `Componente`, a receita padrão e
`EstruturaItem` **não mudam**. Diferente do da 3D, não há dado a transformar: o banco que já tem o resto do
schema só ganha as tabelas, e **não** precisa ser regenerado. Sem ele, as rotas do import e o
`DELETE /agrupamentos/{id}` — que agora consulta o rascunho — falham, e a parte da suíte que usa o banco
também.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-importacao-bom.sql sqlserver:/tmp/alter-importacao-bom.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-importacao-bom.sql
```

**Data de entrega do Pedido — `db/alter-data-entrega.sql`.** Mesmo formato dos anteriores (idempotente,
`-b -f 65001`). Leva um banco anterior até o `02-modelo-de-dados.sql`: a coluna `Pedido.DataEntrega`
(`DATE NOT NULL`), em três passos — nasce nula, os Pedidos existentes recebem a **data de abertura em
Brasília** (um valor inventado, que faz todo Pedido antigo ainda aberto aparecer como atrasado; seção 3.2
da spec `docs/superpowers/specs/2026-10-08-data-de-entrega-do-pedido-design.md`) e vira `NOT NULL`. Não
precisa regenerar o banco.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-data-entrega.sql sqlserver:/tmp/alter-data-entrega.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-data-entrega.sql
```

**Fase 3B — `db/alter-fase-3b.sql`.** Mesmo formato dos anteriores (idempotente, `-b -f 65001`). Leva um banco
anterior até o `02-modelo-de-dados.sql`: a coluna `Setor.UtilizaKit` (`BIT NOT NULL`, default `0`). Todo Setor
existente nasce sem a marca; a Solda é marcada pela tela de Setores. Não precisa regenerar o banco.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-fase-3b.sql sqlserver:/tmp/alter-fase-3b.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-fase-3b.sql
```

**Fase 4 — `db/alter-fase-4.sql`.** Mesmo formato dos anteriores (idempotente, `-b -f 65001`). Leva um banco
anterior até o `02-modelo-de-dados.sql` em três blocos: a coluna `Material.SetorDeEstoqueId` com a FK
`FK_Material_SetorDeEstoque`; a `dbo.MaterialSeparacao` reescrita como livro (`Tipo`, `EstornoDeId`, `DataHora`,
`UsuarioId`, os dois índices) **só se a tabela ainda tiver a forma antiga e estiver vazia** — com alguma linha na
forma antiga ele **aborta** (`THROW 50001`) em vez de descartar dado em silêncio; e o perfil `Almoxarifado`, que
vira `Separador` (renomeado, ou, se os dois já existem, com os usuários movidos para o `Separador` e o
`Almoxarifado` apagado). O usuário `separador` não entra por ele: **depois dele, reaplique o `db/seed.sql`**,
que é idempotente (e, num banco que já tem o seed antigo, pode ser reaplicado também **antes**: os dois perfis
passam a coexistir e o `alter` os une). Não precisa regenerar o banco.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-fase-4.sql sqlserver:/tmp/alter-fase-4.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-fase-4.sql
```

**Fase 5A — `db/alter-fase-5a.sql`.** Mesmo formato dos anteriores (idempotente, `-b -f 65001`). Leva um banco
anterior até o `02-modelo-de-dados.sql` em cinco blocos: o **aborto** (`THROW 50002`) se `dbo.Expedicao`,
`dbo.RelatorioDimensionalAvaliacao` ou a forma antiga de `dbo.RelatorioDimensional` (a sem a coluna `Tipo`) tiver
alguma linha, em vez de descartar dado em silêncio; o `DROP` das três, só vazias; o `CREATE` das quatro tabelas
novas (`dbo.Remessa`, `dbo.ContagemDimensional`, `dbo.LiberacaoDimensional` e a `dbo.RelatorioDimensional`
reescrita como registro de aferições) com os índices; as colunas `ContagemId`, `LiberacaoId` e `RemessaId` de
`dbo.Movimentacao`, com FK e índice filtrado; e as sete constraints do livro recriadas com as posições e os tipos
novos (`DROP` se existir e `ADD`, sempre, e é a recriação que torna o script rodável de novo). Não precisa
regenerar o banco. O `qualidade` e o `gestao` não entram por ele: **depois dele, reaplique o `db/seed.sql`**, que é
idempotente.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-fase-5a.sql sqlserver:/tmp/alter-fase-5a.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-fase-5a.sql
```

**Fase 5B-1 — `db/alter-fase-5b1.sql`.** Mesmo formato dos anteriores (idempotente, `-b -f 65001`). Leva um banco
anterior até o `02-modelo-de-dados.sql` em cinco blocos: o **aborto** (`THROW 50003`) se a `dbo.Perda` ainda na forma
antiga (a que tem a coluna `MotivoPerda`) tiver alguma linha, em vez de descartar dado em silêncio; o `DROP` dela, só
vazia, no mesmo lote do aborto; o `CREATE` da `dbo.Perda` nova, o registro da baixa, com `CK_Perda_Motivo` e
`CK_Perda_Escopo`; a coluna `Movimentacao.PerdaId` com a FK `FK_Movimentacao_Perda` e o índice filtrado
`IX_Movimentacao_Perda`; e as **sete** constraints do livro recriadas — `CK_Movimentacao_Tipo`, `OrigemPosicao`, `DestinoPosicao`,
`OrigemCoerente`, `DestinoCoerente`, `Transicao` e `RegistroCoerente` — com a posição `Perdido` e o tipo `Perda` (`DROP`
se existir e `ADD`, sempre, e é a recriação que torna o script rodável de novo). Não precisa regenerar o banco.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-fase-5b1.sql sqlserver:/tmp/alter-fase-5b1.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-fase-5b1.sql
```

**Fase 5B-2 — `db/alter-fase-5b2.sql`.** Mesmo formato dos anteriores (idempotente, `-b -f 65001`). Leva um banco
anterior até o `02-modelo-de-dados.sql` em sete blocos: a coluna `Perda.PerdaDeOrigemId` (a baixa ligada da cascata do
pronto, auto-FK); `CK_Perda_Motivo` com o quarto motivo, `Reaproveitado`, e as duas guardas novas,
`CK_Perda_ReaproveitadoTemRetrabalho` e `CK_Perda_DescarteSemRetrabalho`; o `CREATE` de `dbo.Reclamacao` e de
`dbo.DispensaDeReposicao` (com `UX_DispensaDeReposicao_PerdaVigente` e `UX_DispensaDeReposicao_ReclamacaoVigente`,
únicos e filtrados pela dispensa vigente); a coluna `Movimentacao.ReclamacaoId` com a FK `FK_Movimentacao_Reclamacao` e
o índice filtrado `IX_Movimentacao_Reclamacao`; a coluna `EstruturaItem.OrigemEstruturaItemId` com a FK
`FK_EstruturaItem_Origem`; e as **três** constraints do livro que mudam recriadas — `CK_Movimentacao_Tipo`,
`CK_Movimentacao_Transicao` e `CK_Movimentacao_RegistroCoerente` — com os tipos `Pronto` e `Devolucao` (`DROP` se
existir e `ADD`, sempre, e é a recriação que torna o script rodável de novo). Tabelas e colunas só nascem se faltam;
nenhuma tabela antiga muda de forma, então não há aborto nem `DROP TABLE`, e não precisa regenerar o banco.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-fase-5b2.sql sqlserver:/tmp/alter-fase-5b2.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-fase-5b2.sql
```

**Miniatura do sólido — `db/alter-miniatura.sql`.** Mesmo formato dos anteriores (idempotente, `-b -f 65001`). Leva um
banco anterior até o `02-modelo-de-dados.sql`: as colunas `Componente.ArquivoMiniaturaId` e
`ImportacaoDeEstruturaComponente.ArquivoMiniaturaPendenteId` (`INT NULL`), cada uma com a FK para
`dbo.ArquivoDeComponente(Id)`, um bloco por coluna e por FK, só se faltam. Não muda dado e não precisa regenerar o banco.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-miniatura.sql sqlserver:/tmp/alter-miniatura.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-miniatura.sql
```

**Panorama — `db/alter-panorama.sql`.** Mesmo formato dos anteriores (idempotente, `-b -f 65001`). Leva um banco
anterior até o `02-modelo-de-dados.sql`: a tabela `dbo.Embalagem` (o registro do "Embalado", regra 40, só de inclusão)
e, dentro do `CREATE TABLE`, as FKs e o `CK_Embalagem_Tipo`, num bloco só; o índice `IX_Embalagem_EstruturaItem` é o
segundo bloco, e cada um só roda se falta (uma tabela já existente mas incompleta não é completada). Não muda
tabela existente, não muda dado e não precisa regenerar o banco.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/alter-panorama.sql sqlserver:/tmp/alter-panorama.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/alter-panorama.sql
```

**Migrações versionadas — `db/migracoes/0001-migracao-aplicada.sql`.** A partir da parte 2 do CI/CD, mudança de schema
também vira um script em `db/migracoes/` (ver «Banco de dados — regra importante»), aplicado pelo `MigradorDeBanco` em
ordem de nome, uma transação por script, com um backup antes da primeira pendente. A 0001 cria `dbo.MigracaoAplicada`
(`Nome` PK, `AplicadaEm`); é a que um banco de dev **anterior** a ela precisa, no mesmo formato dos `alter-*.sql`. O banco
que o `scripts/banco-de-teste` cria nasce do `02-modelo-de-dados.sql` e **já tem a tabela, vazia** — a suíte não depende
dela estar preenchida, e o `banco preparar` é quem anota as migrações de um banco novo.

```bash
MSYS_NO_PATHCONV=1 docker compose cp db/migracoes/0001-migracao-aplicada.sql sqlserver:/tmp/0001-migracao-aplicada.sql
MSYS_NO_PATHCONV=1 docker compose exec -T sqlserver /opt/mssql-tools18/bin/sqlcmd \
  -S localhost -U sa -P 'Your_strong_Pass123' -C -I -b -f 65001 -d Rastreamento -i /tmp/0001-migracao-aplicada.sql
```

O schema **não** é criado pelo EF (nada de `Add-Migration`/`EnsureCreated`): é Database
First, o `.sql` é a fonte de verdade.

### Defesas de autenticação em vigor

- **Trabalho constante + 401 genérico** no login e no refresh: nos três caminhos de falha do login
  (usuário inexistente, inativo/trancado, senha errada) o BCrypt roda sempre, contra um hash de
  mesmo custo, e o corpo da resposta é idêntico. Residual aceito, e **não corrigível em
  princípio**: a escrita no banco não é uniforme — só senha errada numa conta existente, ativa e
  destrancada faz `UPDATE` (`Senha_errada_incrementa_o_contador_e_persiste` afirma `Saves == 1`;
  `Usuario_inexistente_nao_escreve_nada` e `Tentativa_em_conta_trancada_nao_estende_a_trava`
  afirmam `Saves == 0`). A banda é baixa (~1–3 ms de `UPDATE` contra ~100–150 ms de BCrypt fator
  11) e não tem correção possível: não há como escrever uma linha de contador para um usuário que
  não tem linha.
- **Reuso de refresh token detectado:** reapresentar um token já rotacionado revoga **todos** os
  refresh tokens ativos daquele usuário e responde o mesmo 401 genérico. Limite inerente: só
  detecta quando o token **antigo** reaparece — se o atacante roubar o token atual e o legítimo
  nunca replayar o anterior, a defesa é a expiração natural do refresh.
- **Lockout de conta:** `Lockout:MaxFalhas` (5) falhas consecutivas trancam por
  `Lockout:DuracaoMinutos` (15). Cada trava expira sozinha, mas **retrancar não tem limite**: quem
  sabe o nome de usuário (inclusive `admin`) manda 5 senhas erradas a cada 15 min — 20
  requisições/hora contra um orçamento de rate limit de 600/hora (10 por minuto, ~3% dele) — e
  segura a conta trancada indefinidamente, de um único IP. O rate limit não cobre esse padrão
  porque a janela dele é curta (segundos), não de ciclos de 15 minutos; hoje não existe caminho de
  desbloqueio administrativo. Isso é inerente a lockout por contador (a própria OWASP registra o
  trade-off) — o desenho está certo, o que estava documentado errado aqui era o limite do dano.
  Concorrência: com N tentativas simultâneas o contador pode sub-contar em até N−1 (proporcional à
  concorrência, não um simples off-by-one), e existe a race reversa — um login concorrente
  bem-sucedido que leu a linha antes de uma falha travá-la grava `BloqueadoAte = null` depois,
  apagando uma trava recém-criada; benigno, porque quem venceu a race provou a senha certa. O que
  **não** acontece: uma trava que nunca libera. O timestamp da trava é capturado antes do BCrypt
  rodar, então uma requisição atrasada só consegue estender a trava pela duração dela mesma, nunca
  travar por mais tempo que isso. **Exposição mudou de tamanho com a VPS pública (2026-09-12):** o
  retrancamento sem limite descrito neste bullet ("de um único IP") descrevia alguém na rede
  interna da empresa; numa VPS com domínio próprio (ver a seção "Hospedagem" de
  `specs/03-arquitetura-tecnica.md`) o mesmo ataque fica disponível a qualquer um na internet. Não
  é para consertar nesta fase — diferente de TLS, `ForwardedHeaders` e `SigningKey`, que a seção
  "Pontos em aberto" do mesmo arquivo lista com gatilho de pré-deploy, este é só o registro de que
  o risco cresceu, sem prazo associado.
- **Rate limit por IP no `/auth/login`:** `RateLimit:PermitLimit` (10) por
  `RateLimit:WindowSeconds` (60), janela fixa, 429 com `Retry-After`. O `/auth/refresh` fica de
  fora de propósito — ver `specs/05-api-endpoints.md`, que registra a isenção e a consequência dela
  (achado ainda em aberto, pendente de decisão). Em `appsettings.Development.json` o limite é
  folgado — no `TestServer` o IP é nulo e toda a suíte cairia numa partição só.
- **Logging de auth via `ILogger`** (não há tabela de auditoria persistente): login ok/falha e
  refresh ok/falha com IP no `AuthController`; trava de conta e reuso de refresh nos casos de uso;
  429 no `OnRejected`. **Nunca** se loga senha, refresh token (plano ou hash) nem access token.

### Trade-offs conhecidos de autenticação

**Logout não invalida o access token.** O logout revoga o refresh token no banco, mas o
access token é JWT stateless e o `/me` responde só a partir das claims, sem ida ao banco.
Ou seja: depois do logout — ou de desativar um usuário, ou de a família de tokens ser queimada por
reuso — a sessão ainda funciona até o access token expirar (`Jwt:AccessTokenMinutes`, hoje 15 min).
É o comportamento padrão de JWT stateless e está aceito no MVP; se um dia precisar ser imediato, a
saída é uma denylist de tokens ou validação por requisição, não um remendo no logout.

**Queima de família por gatilho benigno (custo aceito, não é bug).** A detecção de reuso
(reapresentar um refresh já rotacionado queima toda a família de sessões do usuário) reage do
mesmo jeito a um roubo de verdade e a três cenários legítimos — não há como distinguir os dois
casos pelo request isolado, e não se quer distinguir (ver `ConflitoDeConcorrenciaException` e o
`RowVersion` em `RefreshToken`, que fecham a corrida entre a queima e uma rotação em voo):

- **Retry com resposta perdida** — o mais provável no wifi da fábrica: o cliente rotaciona,
  o servidor processa e revoga o token antigo, mas a resposta (com o token novo) se perde na
  rede; o cliente reenvia o mesmo request com o token antigo, que agora já está rotacionado.
- **Duplo refresh concorrente** — duas chamadas a `/auth/refresh` com o mesmo cookie saem
  antes que a primeira rotacione; a segunda apresenta um token que a primeira já rotacionou.
  É exatamente por isto que o cliente HTTP do frontend **deve** fazer single-flight do refresh
  (ver `03-arquitetura-tecnica.md`).
- **Replay pós-logout com 204 perdido** — o cliente desloga, a revogação é aplicada no banco,
  mas a resposta 204 se perde; o cliente (ou uma aba antiga) reapresenta o mesmo refresh token.

Nos três casos o usuário é deslogado de todos os dispositivos e precisa logar de novo. É o custo
aceito da detecção de reuso no MVP — não existe janela de graça (ex.: permitir o token antigo por
alguns segundos após a rotação) porque isso reabriria a mesma corrida que o `RowVersion` fecha.

**Rate limit atrás de proxy reverso.** A partição usa `RemoteIpAddress`, e atrás de um proxy ele seria o IP do proxy:
o limite viraria global. **Resolvido na aplicação (parte 2 do CI/CD, 2026-11-25):** a seção de configuração
`ProxyReverso`, chave `Rede` (CIDR, variável `ProxyReverso__Rede`), registra o `UseForwardedHeaders` como **primeiro**
middleware, antes do SPA e da guarda do `/api`, com `XForwardedFor | XForwardedProto`, `ForwardLimit = 1` e só essa rede em
`KnownIPNetworks` (o `KnownProxies` e o loopback padrão são limpos: só a rede configurada é confiável). `Rede` vazia ou
ausente: o middleware **não é registrado** e o cabeçalho é ignorado, como em desenvolvimento. O `ProxyReversoOptionsValidator`
derruba a aplicação no startup com rede que não é CIDR ou com prefixo zero (`0.0.0.0/0`, `::/0`), que confiaria em todo
mundo. A sub-rede vem do `deploy/compose.yaml`, e o Caddy manda `X-Forwarded-For` e `X-Forwarded-Proto`.
Os testes são `ProxyReversoTests` (três) e `Aplicacao_nao_sobe_com_rede_do_proxy_invalida`. O risco que continua valendo
para quem mexer nisso: **não** deixar `KnownProxies` e `KnownNetworks` limpos sem uma rede por cima (o exemplo da
documentação para proxy que não é IIS faz isso) nem usar `ASPNETCORE_FORWARDEDHEADERS_ENABLED`, que, segundo a
documentação, não restringe de quais IPs os cabeçalhos são aceitos: nos dois casos qualquer cliente forja o
`X-Forwarded-For` e escolhe a própria partição do rate limit. Sob IIS com hosting out-of-process, a integração do IIS já
liga o middleware, restrito ao proxy local (documentação do ASP.NET Core; não medido aqui).

**Ainda em aberto (deferido de propósito):** tabela de auditoria persistente; limpeza de linhas
`RefreshToken` expiradas. (A mensagem dedicada de 429 no front deixou de estar em aberto em 2026-11-10: o login
mostra uma frase própria para o 429 e outra para falha de rede ou 5xx, e mantém a frase única do 401/4xx.)
**`UseHttpsRedirection` saiu desta lista em 2026-09-12:** com a hospedagem
decidida como VPS pública (`specs/03-arquitetura-tecnica.md`, seção "Hospedagem"), TLS deixou de
ser melhoria deferida e passou a pré-requisito de funcionamento — está registrado com gatilho
**"obrigatório antes do primeiro deploy público"** na seção "Pontos em aberto" do mesmo arquivo,
junto de `ForwardedHeaders` e da `SigningKey`.

**Correção sobre a `SigningKey` (2026-09-12):** o parágrafo "Ainda em aberto (deferido de
propósito)" listava "`SigningKey` como segredo de ambiente" como dívida de código, e isso é
impreciso — o `JwtOptionsValidator` **já recusa no startup** o valor de placeholder commitado
(`JwtOptions.SigningKeyPlaceholder`) e exige no mínimo `TamanhoMinimoDaSigningKeyEmBytes` (32)
bytes. O que falta não é código: é **procedimento de deploy** — fornecer a `SigningKey` por
variável de ambiente na VPS, em vez de deixar o `appsettings.json` com o placeholder. Listá-la
como dívida de código faria alguém reimplementar uma guarda que já existe. Esse procedimento de
deploy está registrado com o mesmo gatilho de TLS e `ForwardedHeaders` — **"obrigatório antes do
primeiro deploy público"** — na seção "Pontos em aberto" de `specs/03-arquitetura-tecnica.md`; o
atenuante que essa lista registra e vale repetir aqui: como o validador roda em
`.ValidateOnStart()`, esquecer o procedimento **derruba a aplicação no startup** (falha alta e
imediata), não deixa uma chave fraca passar em silêncio.
