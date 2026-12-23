# CI/CD, parte 3 — HML no ar — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Todo merge na `main` com o CI verde chega sozinho a `https://hml.rastru.app.br`, com o banco migrado antes da troca, e existem os botões de rollback e de recriar a HML.

**Architecture:** O workflow `deploy.yml` é fino: resolve o commit, garante a imagem no GHCR, monta os segredos e chama scripts de `deploy/`. O trabalho na VPS mora num script só, `publicar.sh`, que é o mesmo que o `subir-local.sh` usa; por isso o CI o exercita em todo PR. Um job novo do CI, `vps`, prepara um runner como se fosse a VPS e faz nele um deploy inteiro por SSH, o que deixa quase tudo provado antes de a VPS existir.

**Tech Stack:** GitHub Actions (`workflow_run`, Environments), GHCR, bash, OpenSSH, Docker Compose, Ubuntu 24.04, Caddy 2, SQL Server 2022 Express; uma mudança pequena na API (.NET 10).

**Spec:** `docs/superpowers/specs/2026-11-25-ci-cd-design.md` — §7 (o CD), §8 item 3 (escopo), §6.4 (recriar), C1, C8, C13, C15, C18 a C21, C24. A decisão do `::add-mask::` está no ledger (`rastru-tcc`, `sdd/2026-11-25-ci-cd/progress.md`, entrada "Decisão do usuário para a parte 3").

## Escolhas deste plano — o usuário confere antes de executar

A spec deixou estes pontos em aberto, ou o plano se afasta dela. Aprovar o plano aprova a lista.

1. **PR em rascunho cedo.** O CI só roda em PR para a `main`, e o job `vps` precisa rodar. O controlador abre o PR como rascunho na Task 5. O merge continua sendo do usuário.
2. **Gatilho temporário.** `workflow_run` e `workflow_dispatch` só valem com o arquivo na `main`, mas a conferência no navegador vem antes da review de branch, logo antes do merge. Da Task 9 à 11, o `deploy.yml` tem também `push` na branch da execução; a Task 11 o remove antes do merge, e um teste reprova quem esquecer.
3. **O que é publicado** é sempre o commit mais novo da `main` com o CI verde, e não o commit do evento. Dois CIs que terminem fora de ordem não fazem a HML andar para trás.
4. **Versão no `/api/saude`.** O corpo ganha `versao` (o SHA). É a prova, de fora, de que a versão subiu (§1, item 2 da spec). O repositório é público, então o SHA não revela nada.
5. **`conferir-senhas` roda antes da troca do contêiner**, e não depois: senha pública no banco impede a versão de ir ao ar.
6. **DNS só com registro A, sem AAAA** (a §7.3 admitia AAAA). A rede do Compose não tem IPv6, e todo cliente IPv6 cairia numa partição só do rate limit do login.
7. **A API confia só no IP do Caddy** (`172.30.0.10/32`), e não mais no `/24`. Fecha o risco escrito em «Pontos em aberto» de `specs/03`.
8. **Docker do arquivo do Ubuntu** (`docker.io` e `docker-compose-v2`), não do repositório da Docker: assim a atualização automática de segurança também o cobre. A VPS **reinicia sozinha às 4 h de Brasília** quando uma atualização pedir.
9. **`deploy` fica no grupo `docker`**, o que na prática equivale a root na máquina. Depois do preparo, root só entra pelo console do provedor.
10. **Recriar a HML** pede que se digite `RECRIAR` e **não** faz backup antes.
11. **PRD fica inteira para a parte 4**, inclusive o botão "promover".

## Global Constraints

- Tag da imagem é o SHA completo: `ghcr.io/rufino-bot/rastru:<sha>`; nunca `latest`; tag que já existe **não** é reconstruída (C8, C20). Nenhum segredo na imagem.
- SSH: chave de segredo do Environment e `known_hosts` fixado em segredo; `StrictHostKeyChecking=yes`; nada de `ssh-keyscan` no pipeline (§7.2).
- Segredos só no Environment `hml` do GitHub; o pipeline escreve os `.env` na VPS a cada deploy (§7.1). Segredo nunca vai em argumento de comando; vai por variável de ambiente ou stdin.
- Todo valor **montado** a partir de segredo recebe `::add-mask::` antes de qualquer outro uso, e um job procura as senhas no log da execução (decisão do usuário, 2026-11-25).
- Migrar antes de trocar o contêiner: se o banco falha, a versão anterior continua no ar (§7.2, §6.1).
- Os dados da HML sobrevivem ao deploy (D6). Recriar é só `workflow_dispatch`, só para a HML, com o nome `Rastreamento_HML` fixo no script (§6.4).
- `concurrency` serializa os deploys e não cancela o que está rodando (C19).
- Os jobs `backend`, `front` e `imagem` são checks obrigatórios da `main`: não mudam de nome.
- VPS: Ubuntu 24.04 x86-64, 4 GB de RAM no mínimo, swap de 2 GB, firewall com 22, 80 e 443, SSH sem senha e sem root, atualização automática de segurança, rotação de log do Docker (C1, C21).
- Nenhum agente de IA no caminho da publicação (D9). Actions de terceiros: só as oficiais `actions/*`.
- Scripts em bash, `set -euo pipefail` (o `verificar.sh` mantém o `set -u`), mensagens em português, `shellcheck -S warning` limpo. Em `run:` do workflow, valor de `inputs`, `github.event` ou `secrets` entra por `env:`, nunca por `${{ }}` dentro do shell.
- Backend `dotnet build Rastreamento.slnx -warnaserror` e `dotnet test Rastreamento.slnx -m:1`. Comentário e prosa citam pelo nome, nunca `arquivo:NN`.

## Review Focus

1. **Dois merges seguidos cujos CIs terminam fora de ordem:** a HML fica no mais novo com CI verde. (Task 6: `ci do mais antigo termina por ultimo`.)
2. **Deploy que falha no banco ou no download da imagem:** a versão anterior continua respondendo, e o `.env` da VPS continua nomeando essa versão. (Task 5: `deploy quebrado nao derruba o que esta no ar`.)
3. **Senha com `$`, `#`, `;`, aspas ou espaço digitada pelo usuário no GitHub:** é recusada pelo nome da variável, sem mostrar o valor. Medido em 2026-12-23: o `env_file` do Compose transforma `pa$HOMEx` em `pa` e corta `a #b` em `a`, em silêncio. (Task 2: `caractere que o env_file estraga e recusado`.)
4. **`Caddyfile` mudado num deploy:** a mudança vale. Medido em 2026-12-23: com o arquivo trocado, `docker compose up -d` responde `Running` e o contêiner segue com o conteúdo antigo. (Task 3, Step 4.)
5. **Chave pública errada no preparo da VPS** (arquivo vazio, chave privada no lugar): o script para **antes** de mexer no SSH, para ninguém ficar trancado do lado de fora. (Task 4: `chave invalida para antes de tocar no sistema`.)

## Arquivos

| Arquivo | Responsabilidade |
|---|---|
| `deploy/gerar-segredos.sh` (novo) | Gera o arquivo com os 10 segredos, no formato do `gh secret set -f` |
| `deploy/montar-segredos.sh` (novo) | Valida os segredos do ambiente e escreve os três `.env`, com `::add-mask::` |
| `deploy/procurar-segredos.sh` (novo) | Procura os segredos num log e diz só os nomes |
| `deploy/publicar.sh` (novo) | O deploy na máquina: baixar, preparar o banco, conferir senhas, trocar, limpar |
| `deploy/enviar.sh` (novo) | Leva os arquivos por SSH e chama o `publicar.sh` |
| `deploy/resolver-commit.sh` (novo) | Diz qual commit publicar |
| `deploy/preparar-vps.sh` (novo) | Prepara a VPS, uma vez, com root |
| `deploy/verificar.sh` | Passa a ser só a verificação por HTTP, de fora |
| `deploy/subir-local.sh` | Passa a usar os três scripts acima em vez de ter cópia própria |
| `deploy/testes/` (novo) | `rodar.sh`, um `*.teste.sh` por script e `simular-vps.sh` |
| `.github/workflows/deploy.yml` (novo) | O CD da HML |
| `deploy/LEIAME.md` (novo) | O passo a passo do usuário |

## Antes de começar (o controlador)

- **Tasks 1 a 7 não dependem da VPS.** A Task 8 é do usuário. As Tasks 9 a 12 dependem dela.
- Na nuvem: `bash scripts/backend-na-nuvem`; build de imagem com as opções do cabeçalho do `Dockerfile` (CA extra por *build secret*) e `--network host`. `shellcheck` vem de `apt-get install -y shellcheck`.
- Registrar no ledger a base da Task 1 (o commit deste plano). `Branch da execução` abaixo é o nome real da branch em que o plano roda.

---

### Task 1: A versão no `/api/saude`

**Files:**
- Modify: `src/Rastreamento.Api/Controllers/SaudeController.cs`, `Dockerfile` (estágio final), `deploy/verificar.sh`, `specs/05-api-endpoints.md` (o bullet de `GET /saude`)
- Test: `tests/Rastreamento.Api.Tests/SaudeEndpointsTests.cs`

**Interfaces:**
- Produces: corpo `{"status":"ok","versao":"<valor>"}` no 200 e `{"status":"indisponivel","versao":"<valor>"}` no 503. O valor vem da configuração `RASTRU_VERSAO`; ausente ou vazia, é `"dev"`.
- Produces: `ARG VERSAO=local` e `ENV RASTRU_VERSAO=$VERSAO` no fim do estágio final do `Dockerfile` (depois dos `COPY`, para não invalidar o cache). Uso: `docker build --build-arg VERSAO=<sha>`.
- Produces: `deploy/verificar.sh` lê `RASTRU_VERSAO_ESPERADA`; quando definida, só aceita o `/api/saude` que responda 200 **com essa versão**, dentro das mesmas 20 tentativas. A mensagem de falha diz a versão que respondeu.

- [ ] **Step 1: Testes que falham**, no molde da fábrica com `AddInMemoryCollection` que o arquivo já tem:
  - `Saude_diz_a_versao_configurada`: com `RASTRU_VERSAO = "abc123"`, `versao` é `"abc123"`.
  - `Saude_sem_versao_configurada_diz_dev`: `versao` é `"dev"`.
  - Em `Saude_sem_banco_responde_503_sem_detalhe`, acrescentar que `versao` existe no 503.
- [ ] **Step 2: Ver falhar** — `dotnet test tests/Rastreamento.Api.Tests --filter "FullyQualifiedName~SaudeEndpoints"`. Expected: falha por propriedade `versao` ausente.
- [ ] **Step 3: Implementar** os três arquivos. O controller recebe `IConfiguration`.
- [ ] **Step 4: Ver passar** — o mesmo filtro; depois `dotnet build Rastreamento.slnx -warnaserror` com 0 avisos.
- [ ] **Step 5: Commit** — `git commit -m "feat(api): a versao em /api/saude, para o deploy provar o que subiu"`

---

### Task 2: Os segredos — gerar, montar e procurar no log

**Files:**
- Create: `deploy/gerar-segredos.sh`, `deploy/montar-segredos.sh`, `deploy/procurar-segredos.sh`, `deploy/testes/rodar.sh`, `deploy/testes/segredos.teste.sh`
- Modify: `.github/workflows/ci.yml` (job `imagem`: passo `Testes dos scripts de deploy`, logo depois do checkout, com `bash deploy/testes/rodar.sh`)

**Interfaces:**
- Os **10 nomes**, iguais no GitHub e no ambiente dos scripts: `SA_SENHA`, `LOGIN_SENHA`, `JWT_SIGNING_KEY`, `SENHA_ADMIN`, `SENHA_PCP`, `SENHA_OPERADOR`, `SENHA_MOVIMENTADOR`, `SENHA_SEPARADOR`, `SENHA_QUALIDADE`, `SENHA_GESTAO`.
- `gerar-segredos.sh <arquivo>`: escreve `NOME=valor`, um por linha, com `umask 077`; **recusa** arquivo que já existe. `SA_SENHA` e `LOGIN_SENHA` = `Ra1-` + 32 hexadecimais; `JWT_SIGNING_KEY` = `openssl rand -base64 48`; as sete de usuário = `hml-` + 12 hexadecimais (são digitadas no celular).
- `montar-segredos.sh <dir>`: lê os 10 do ambiente e escreve `<dir>/{sqlserver,hml,banco-hml}.env` (modo 600) com as mesmas chaves dos `deploy/exemplos/*.env.exemplo`. Com `GITHUB_ACTIONS=true`, imprime antes `::add-mask::<valor>` para cada uma das duas connection strings. Fora disso, não imprime valor nenhum.
- `procurar-segredos.sh <log>`: lê os 10 do ambiente, busca cada um como texto literal; sai 0 se nenhum aparece, sai 1 dizendo **só os nomes** dos que aparecem, e sai 2 se o log não existe ou está vazio.
- `testes/rodar.sh`: roda `shellcheck -S warning` em `deploy/*.sh` e `deploy/testes/*.sh` (falha se o `shellcheck` não existir e `CI=true`; fora do CI, avisa e segue) e cada `*.teste.sh`; sai ≠ 0 se algum falhar, nomeando o caso.

Regras de validação do `montar-segredos.sh`, todas conferidas **antes** de escrever qualquer arquivo, com todas as violações listadas de uma vez e só pelo nome da variável:

| Regra | Vale para |
|---|---|
| presente e não vazio | os 10 |
| só `A-Z a-z 0-9 . _ @ + / -` | os 10; `=` também, só em `JWT_SIGNING_KEY` |
| 16 a 128 caracteres, com maiúscula, minúscula e número | `SA_SENHA`, `LOGIN_SENHA` (e diferentes entre si) |
| 43 caracteres ou mais | `JWT_SIGNING_KEY` |
| 10 a 64 caracteres | as sete de usuário |

- [ ] **Step 1: `segredos.teste.sh`**, com os casos:
  - `gerar e montar fecham o ciclo`: o arquivo do `gerar`, carregado no ambiente, passa no `montar`; os três `.env` têm as mesmas chaves dos `.exemplo`; modo 600.
  - `gerar nao sobrescreve`: segunda chamada sai ≠ 0 e o arquivo não muda.
  - `segredo ausente e recusado antes de escrever`: sem `SENHA_PCP`, sai ≠ 0, cita `SENHA_PCP`, e o diretório fica vazio.
  - `caractere que o env_file estraga e recusado`: para `ab$HOMEabcdef`, `abc def ghij`, `abcdefgh;ij`, `abcdefgh#ij` e `abcdefgh"ij` em `SENHA_ADMIN`, sai ≠ 0, cita `SENHA_ADMIN` e a saída **não** contém o valor.
  - `o Compose le o que foi escrito`: `docker compose -f deploy/compose.yaml config` com esses `.env` devolve a senha do `sa` e a connection string idênticas às montadas.
  - `mascara so no Actions`: com `GITHUB_ACTIONS=true` há exatamente duas linhas `::add-mask::`, e nenhuma outra linha contém segredo; sem a variável, nenhuma linha contém segredo.
  - `procurar acha e nao mostra`: log com o valor de `LOGIN_SENHA` sai 1, cita `LOGIN_SENHA` e não contém o valor; log limpo sai 0; log vazio sai 2.
- [ ] **Step 2: Ver falhar** — `bash deploy/testes/rodar.sh`. Expected: todos os casos falham, por script ausente.
- [ ] **Step 3: Implementar** os três scripts e o passo do CI.
- [ ] **Step 4: Ver passar** — `bash deploy/testes/rodar.sh`. Avisos do `shellcheck` em `subir-local.sh` e `verificar.sh` são consertados aqui.
- [ ] **Step 5: Commit** — `git commit -m "feat(deploy): gerar, validar e montar os segredos, e procurar vazamento no log"`

---

### Task 3: `publicar.sh`, o deploy na máquina

**Files:**
- Create: `deploy/publicar.sh`, `deploy/testes/publicar.teste.sh`
- Modify: `deploy/compose.yaml`, `deploy/subir-local.sh`, `deploy/verificar.sh`

**Interfaces:**
- Consumes: Task 1 (`RASTRU_VERSAO_ESPERADA`), Task 2 (`gerar-segredos.sh`, `montar-segredos.sh`).
- Produces: `publicar.sh [--recriar]`, que roda ao lado do `compose.yaml`. Ambiente: `RASTRU_IMAGEM` e `RASTRU_DOMINIO_HML` obrigatórias; `RASTRU_SEGREDOS` (padrão: `segredos/` ao lado do script). Sai ≠ 0 no primeiro passo que falhar, dizendo qual.
- Produces: `verificar.sh <url-base>`, com um argumento só e sem Docker (a conferência das senhas muda para o `publicar.sh`).

A ordem do `publicar.sh` é o contrato:

1. `docker compose config -q`.
2. `docker compose --profile ferramentas pull --policy missing`, até 5 tentativas com pausa crescente (o Docker Hub responde 429 às vezes). A política `missing` faz a imagem local valer no `subir-local.sh`.
3. `up -d --wait sqlserver`.
4. Só com `--recriar`: para e remove `api-hml`; `DROP DATABASE [Rastreamento_HML]` (com `SINGLE_USER WITH ROLLBACK IMMEDIATE`, se existir) pelo `sqlcmd` do contêiner, com a senha por `SQLCMDPASSWORD`, como o `healthcheck` faz.
5. `run --rm -T banco-hml` (cria ou migra).
6. `run --rm -T banco-hml conferir-senhas`.
7. `up -d api-hml caddy`.
8. Confere que a imagem do contêiner `api-hml` em execução é `RASTRU_IMAGEM`.
9. Grava `.env` ao lado do `compose.yaml` (temporário + `mv`), com `RASTRU_IMAGEM`, `RASTRU_DOMINIO_HML` e `RASTRU_SEGREDOS`. Só aqui: o `.env` sempre nomeia o que está no ar, e é o que faz um `docker compose` à mão funcionar na VPS.
10. Apaga imagens antigas do Rastru: ficam as 3 mais novas e a atual. A escolha é a função `imagens_a_apagar <atual>`, que lê os nomes do mais novo para o mais velho no stdin e escreve os que saem. Falha ao apagar é aviso, não erro.

Mudanças no `compose.yaml`:
- Rede: `subnet: 172.30.0.0/24` com `ip_range: 172.30.0.128/25`; `caddy` com `ipv4_address: 172.30.0.10`; `ProxyReverso__Rede: 172.30.0.10/32`. Medido em 2026-12-23: os outros contêineres saem da faixa `.128` em diante, então o `.10` nunca é tomado.
- `caddy` ganha `RASTRU_CADDYFILE_SHA: ${RASTRU_CADDYFILE_SHA:-}` em `environment`. O `publicar.sh` a preenche com o `sha256sum` do `Caddyfile`, e é isso que faz o Compose recriar o contêiner quando o arquivo muda.

O `subir-local.sh` passa a ser: `gerar-segredos.sh deploy/local/segredos.env` se faltar → `montar-segredos.sh deploy/local` → build (com `VERSAO=local`) → `publicar.sh` → copia a CA local → `verificar.sh`. `--derrubar` apaga também o `deploy/.env`. A mensagem final aponta `deploy/local/segredos.env`.

- [ ] **Step 1: `publicar.teste.sh`** (sem Docker): `mantem as tres mais novas e a atual` — entrada `v5 v4 v3 v2 v1` com atual `v1` devolve só `v2`; com atual `v5`, devolve `v2 v1`; com duas imagens, nada. E `sem imagem ou dominio nao comeca`: sai ≠ 0 citando a variável.
- [ ] **Step 2: Ver falhar** — `bash deploy/testes/rodar.sh`.
- [ ] **Step 3: Implementar** e ver passar; depois `bash deploy/subir-local.sh` do zero. Expected: termina com a verificação verde.
- [ ] **Step 4: Medir o que os testes não veem**, com o ambiente de pé, e registrar no relatório:
  - acrescentar um comentário ao `Caddyfile`, rodar de novo o `subir-local.sh`: `docker compose exec caddy cat /etc/caddy/Caddyfile` traz o comentário (desfazer depois);
  - login errado de `admin`: o log da `api-hml` traz o IP do cliente ou o gateway, nunca `172.30.0.10`;
  - um contêiner na mesma rede, mandando `X-Forwarded-For: 9.9.9.9` direto a `api-hml:8080`: o log traz o IP dele, e não `9.9.9.9`;
  - rodar `publicar.sh` sem mudança: `api-hml` e `caddy` não são recriados.
- [ ] **Step 5: `--derrubar`** não deixa contêiner, volume nem `deploy/.env`.
- [ ] **Step 6: Commit** — `git commit -m "feat(deploy): publicar.sh, o mesmo deploy na VPS e no CI, com a API confiando so no Caddy"`

---

### Task 4: `preparar-vps.sh`

**Files:**
- Create: `deploy/preparar-vps.sh`, `deploy/testes/preparar-vps.teste.sh`

**Interfaces:**
- Produces: `sudo bash preparar-vps.sh <ip-publico> <arquivo-de-chaves-publicas>`, idempotente. No fim confere o que fez e imprime a linha `<ip-publico> ssh-ed25519 …` (lida de `/etc/ssh/ssh_host_ed25519_key.pub`), que é o valor do segredo `SSH_KNOWN_HOSTS`.
- Produces: usuário `deploy` (sem senha, no grupo `docker`, com as chaves do arquivo) e `/opt/rastru` (dono `deploy`, modo 750).

**Antes de mudar qualquer coisa**, para se algo falhar: root; `x86_64`; Ubuntu 24.04; RAM ≥ 3.500 MB; IPv4 válido; arquivo com ao menos uma chave, em que cada linha não vazia passe no `ssh-keygen -l`, e sem `PRIVATE KEY`.

Depois, nesta ordem, com o SSH por último:

1. `apt-get update`, `upgrade`, e `docker.io docker-compose-v2 ufw unattended-upgrades`.
2. `/etc/docker/daemon.json`: `log-driver json-file`, `max-size 10m`, `max-file 3`; reinicia o Docker só se o arquivo mudou.
3. Swap: `/swapfile` de 2 GB no `fstab`, só se a máquina não tem swap.
4. Usuário, chaves e `/opt/rastru`.
5. Atualização automática de segurança com `Automatic-Reboot "true"` às `07:00` (a VPS fica em UTC: 4 h de Brasília).
6. `ufw`: entrada negada por padrão, com 22, 80 e 443/tcp liberadas. Comentário no script: porta publicada pelo Docker passa por fora do `ufw`; quem protege a 1433 é ela não ter `ports` no Compose.
7. `/etc/ssh/sshd_config.d/00-rastru.conf` com `PasswordAuthentication no`, `KbdInteractiveAuthentication no` e `PermitRootLogin no`. O `00-` é necessário: no `sshd` vale o primeiro valor lido, e a imagem de nuvem do Ubuntu costuma trazer um `50-cloud-init.conf` com senha ligada. `sshd -t` antes de recarregar; se reprovar, apaga o arquivo e sai ≠ 0.

A conferência final lê o estado real: `sshd -T`, `ufw status`, `swapon --show`, `docker compose version` rodado como `deploy`, e um item por linha com `ok` ou `FALHOU`.

- [ ] **Step 1: `preparar-vps.teste.sh`** com `chave invalida para antes de tocar no sistema`: para arquivo vazio, arquivo com texto qualquer e chave privada no lugar da pública, sai ≠ 0, diz o que está errado e **não** cria `/etc/ssh/sshd_config.d/00-rastru.conf` nem o usuário `deploy`. As checagens de entrada rodam antes das de máquina, para o caso valer em qualquer lugar.
- [ ] **Step 2: Ver falhar, implementar, ver passar** — `sudo bash deploy/testes/rodar.sh`.
- [ ] **Step 3: Commit** — `git commit -m "feat(deploy): preparar-vps.sh, com o SSH fechado so no fim"`

O script inteiro roda de verdade na Task 5: o container da nuvem não tem `systemd`.

---

### Task 5: `enviar.sh` e a VPS simulada no CI

**Files:**
- Create: `deploy/enviar.sh`, `deploy/testes/simular-vps.sh`
- Modify: `.github/workflows/ci.yml` (job novo `vps`)

**Interfaces:**
- Consumes: Tasks 2, 3 e 4.
- Produces: `enviar.sh <usuario@host> <dir-dos-segredos> [--recriar]`. Ambiente: `RASTRU_IMAGEM`, `RASTRU_DOMINIO_HML`, `RASTRU_SSH_CHAVE` e `RASTRU_SSH_KNOWN_HOSTS` (caminhos de arquivo). Manda por `tar` no stdin do `ssh`, com `umask 077` do outro lado, `compose.yaml`, `Caddyfile`, `publicar.sh` e os três `.env` para `/opt/rastru` e `/opt/rastru/segredos`, e roda o `publicar.sh`. Devolve o código de saída dele.
- Imagem e domínio entram no comando remoto só depois de casar com `^[a-z0-9./:_-]+$` e `^[a-z0-9.-]+$`. Opções fixas do `ssh`: `BatchMode=yes`, `IdentitiesOnly=yes`, `StrictHostKeyChecking=yes`, `UserKnownHostsFile`, `ServerAliveInterval=30`.

O job `vps` (`ubuntu-24.04`, 30 min, `contents: read`) usa o próprio runner, que é uma VM inteira com `systemd`, como VPS descartável. Ele constrói a imagem com `VERSAO=simulada`, guarda com `docker save`, remove o Docker do runner (`docker-ce`, `docker-ce-cli`, `containerd.io` e os plugins) para o preparo instalar o do Ubuntu, e chama `simular-vps.sh`. Não é check obrigatório até o usuário marcar.

- [ ] **Step 1: `simular-vps.sh`**, um caso por linha de saída, parando no primeiro que falha:
  1. `preparar-vps.sh 127.0.0.1` duas vezes; a segunda também sai 0. O valor de `known_hosts` é a linha que ele imprime.
  2. `root nao entra nem com chave valida`: a chave é posta também no `authorized_keys` do root, e `ssh root@127.0.0.1` com ela falha, enquanto `ssh deploy@127.0.0.1` entra. Com `PreferredAuthentications=password`, o servidor não oferece senha.
  3. `docker load`; segredos por `gerar` e `montar`; `enviar.sh deploy@127.0.0.1`; busca a CA local do Caddy; `RASTRU_VERSAO_ESPERADA=simulada verificar.sh https://hml.localhost` verde.
  4. `host desconhecido e recusado`: com o `known_hosts` de outra chave, `enviar.sh` sai ≠ 0 e nada muda em `/opt/rastru`.
  5. `os dados sobrevivem`: login de `admin` com a senha gerada, `POST /api/setores`, novo `enviar.sh`, e o Setor continua lá.
  6. `deploy quebrado nao derruba o que esta no ar`: `enviar.sh` com `RASTRU_IMAGEM=rastru:nao-existe`, e depois com `LOGIN_SENHA` válida e `Banco__ConexaoAdministrativa` de senha errada; os dois saem ≠ 0, `verificar.sh` segue verde com a versão `simulada`, o Setor continua lá e o `.env` da VPS nomeia a imagem anterior.
  7. `recriar zera`: `enviar.sh … --recriar`; o Setor sumiu, `PED-1041` existe e `verificar.sh` fica verde.
  8. `nenhum segredo na saida`: a saída inteira do script passa no `procurar-segredos.sh`.
- [ ] **Step 2: Escrever o job** e conferir o YAML com `python3 -c "import yaml; yaml.safe_load(open('.github/workflows/ci.yml'))"`. Atualizar o comentário do topo do `ci.yml`.
- [ ] **Step 3: Commit, push e PR em rascunho** (escolha 1), pelo controlador, contra a `main`.
- [ ] **Step 4: Ver o job `vps` verde.** É a primeira execução real do `preparar-vps.sh`: o que ela ensinar vira conserto aqui, com o link da execução no relatório. Expected: `backend`, `front`, `imagem` e `vps` verdes.

---

### Task 6: `resolver-commit.sh` e o `deploy.yml`

**Files:**
- Create: `deploy/resolver-commit.sh`, `deploy/testes/resolver-commit.teste.sh`, `.github/workflows/deploy.yml`, `deploy/testes/workflow.teste.sh`

**Interfaces:**
- Produces: `resolver-commit.sh [sha]`, que imprime só o SHA completo a publicar. Usa `git` e `gh api` (variável `GITHUB_REPOSITORY`); "CI verde" é existir execução do `ci.yml` com `head_sha` igual, `event=push` e `conclusion=success`.
  - Sem argumento: o mais novo entre os 20 últimos de `git rev-list --first-parent origin/main` com CI verde; nenhum, sai ≠ 0.
  - Com argumento: exige 40 hexadecimais, commit ancestral de `origin/main` e CI verde; senão sai ≠ 0 dizendo qual das três falhou.
- Consumes: `montar-segredos.sh`, `procurar-segredos.sh`, `enviar.sh` e `verificar.sh`, pelos contratos das Tasks 1 a 5.
- Consumes, do Environment `hml` (o usuário cria na Task 8): os 10 segredos da Task 2, `SSH_CHAVE` e `SSH_KNOWN_HOSTS`; variáveis `VPS_IP` e `RASTRU_DOMINIO_HML`.

`deploy.yml`, nome `Deploy HML`, com `permissions: {}` no topo:

- **Gatilhos:** `workflow_run` do `CI`, `completed`, `branches: [main]`; `workflow_dispatch` com `acao` (`publicar` ou `recriar`), `sha` (opcional) e `confirmacao`. O job já aceita o evento `push`, mas o gatilho em si só entra na Task 9 (escolha 2).
- **Job `publicar`:** `environment: hml`; `concurrency: { group: deploy-hml, cancel-in-progress: false }` **no job**, para uma execução pulada não ocupar a fila (comportamento esperado, não medido; se falhar, a escolha 3 ainda leva a HML ao mais novo no evento seguinte); `contents: read`, `packages: write`, `actions: read`. Condição: `workflow_run` só com `conclusion == 'success'`, `event == 'push'` e `head_repository.full_name == github.repository`.
  1. `recriar` sem `confirmacao` igual a `RECRIAR` falha.
  2. Checkout com `fetch-depth: 0`; resolve o commit (no evento `push`, o do gatilho temporário, é o `github.sha`) e faz `git checkout --detach` dele: imagem, Compose e scripts são da mesma versão. O SHA é saída do job.
  3. DNS: `getent ahostsv4` do domínio dá só `VPS_IP`, e não há AAAA. Falha com frase que diz o que ajustar, antes de o Caddy gastar tentativa no Let's Encrypt.
  4. Imagem: `docker login ghcr.io` com o `GITHUB_TOKEN` por stdin; se `docker manifest inspect` não acha a tag, constrói com `--build-arg VERSAO=<sha>` e empurra; `docker logout`; `docker manifest inspect` **anônimo** tem de passar, senão falha dizendo para tornar o pacote público (seção do `LEIAME`). Não se achou documentação que garanta a visibilidade inicial, e por isso o passo existe.
  5. `montar-segredos.sh` num diretório de `RUNNER_TEMP`; chave e `known_hosts` em arquivos com `umask 077`.
  6. `enviar.sh deploy@$VPS_IP …`, com `--recriar` quando for o caso.
  7. `RASTRU_VERSAO_ESPERADA=<sha> verificar.sh https://$RASTRU_DOMINIO_HML`.
  8. `if: always()`: apaga segredos e chave do runner.
- **Job `conferir-log`:** depois do `publicar`, `if: always()` e só se ele não foi pulado; `environment: hml`; `actions: read`, `contents: read`. Baixa o log do job `publicar` desta tentativa por `gh api` (até 6 tentativas, 10 s entre elas) e roda `procurar-segredos.sh`. Vermelho aqui significa trocar os segredos citados e apagar o log.

- [ ] **Step 1: `resolver-commit.teste.sh`**, com repositório git temporário e um `gh` falso no `PATH` que lê a lista de SHAs verdes de um arquivo:
  - `ci do mais antigo termina por ultimo`: A e B verdes, B mais novo → B.
  - `o mais novo com ci vermelho nao sobe`: só A verde → A.
  - `nenhum verde`: sai ≠ 0.
  - `sha pedido`: ancestral e verde → ele mesmo; curto, fora da `main` ou sem CI verde → sai ≠ 0, cada um com a sua frase.
- [ ] **Step 2: `workflow.teste.sh`**, lendo o `deploy.yml` com `python3` e `yaml`:
  - `recriar so por botao`: `--recriar` só aparece condicionado a `inputs.acao == 'recriar'`.
  - `sem interpolacao de segredo ou entrada no shell`: nenhum `run:` contém `${{ secrets.`, `${{ inputs.` ou `${{ github.event.`.
  - `gatilho temporario fora da main`: no CI, falha se houver gatilho `push`, salvo em PR rascunho (`PR_RASCUNHO=true`). Vale, portanto, para o PR pronto e para o push na `main`. O passo do CI fornece `PR_RASCUNHO` a partir de `github.event.pull_request.draft`; o `ci.yml` ganha `ready_for_review` nos tipos do `pull_request`, junto dos três padrões.
- [ ] **Step 3: Ver falhar, implementar, ver passar** — `bash deploy/testes/rodar.sh`.
- [ ] **Step 4: Commit e push** — `git commit -m "feat(deploy): deploy.yml publica a HML a partir do ultimo commit verde da main"`. Expected: os quatro jobs do CI verdes. O `deploy.yml` ainda não roda: nenhum gatilho dele vale antes da Task 9.

---

### Task 7: `LEIAME` e a prosa

**Files:**
- Create: `deploy/LEIAME.md`
- Modify: `specs/03-arquitetura-tecnica.md` («Hospedagem», «CI/CD» e os itens 1 a 3 de «Pontos em aberto»), `specs/06-roadmap-mvp.md` (seção do CI e CD), `CLAUDE.md` (linha do CI/CD em «Stack», seção «CI» com o job `vps`, e o /32 em «Rate limit atrás de proxy reverso»), a spec do CI/CD (emendas datadas na C13, na §7.2 e na §7.3, com as escolhas 3 a 7)

O `LEIAME` é escrito para quem opera sozinho, em Git Bash no Windows, um comando por bloco, nesta ordem:

1. **O que contratar** (C1) e o que descarta um plano: ARM, menos de 4 GB, sem root, sem IPv4 público.
2. **Gerar a chave** do deploy (`ssh-keygen -t ed25519`, sem senha) e, se quiser entrar à mão, a chave pessoal no mesmo arquivo de chaves públicas.
3. **Preparar a VPS**: levar o script e o arquivo de chaves, rodar, guardar a linha do `known_hosts`, e **testar `ssh deploy@…` em outra janela antes de fechar a de root**.
4. **DNS** no registro.br: só o A de `hml.rastru.app.br`; sem AAAA, e por quê.
5. **Environment `hml`**: criar, limitar às branches permitidas, `gerar-segredos.sh`, `gh secret set -f … --env hml`, `gh secret set SSH_CHAVE --env hml < …`, as variáveis; o caminho equivalente pela tela, para quem não tem o `gh`. Guardar o arquivo num gerenciador de senhas e apagá-lo: o GitHub não mostra segredo de volta.
6. **Primeiro deploy** e o pacote do GHCR público.
7. **Rotina**: o que acontece no merge; onde ver; o que cada falha significa e que a versão anterior continua no ar.
8. **Rollback** pelo SHA, com o limite da C20 e o aviso de que o próximo merge publica o mais novo de novo.
9. **Recriar a HML.**
10. **Trocar uma senha**: de usuário (mudar o segredo, publicar, `docker compose run --rm banco-hml definir-senha <usuario>` na VPS), do login SQL (mudar o segredo e publicar) e do `sa` (`ALTER LOGIN` **antes** do segredo: o volume guarda a antiga).
11. **Restaurar um backup** de migração, com os comandos.
12. **Atualizar** o SQL Server e o Caddy, e o que fazer se perder o acesso SSH.

- [ ] **Step 1: Escrever** o `LEIAME` e as emendas. As specs dizem "construído, ainda não publicado" até a Task 9.
- [ ] **Step 2: Provar os comandos.** Os das seções 10 (usuário e `sa`) e 11 são executados contra o `subir-local.sh`, com a saída no relatório. Um `LEIAME` de restauração nunca testado não serve.
- [ ] **Step 3: Commit** — `git commit -m "docs(deploy): LEIAME da HML e as emendas da parte 3"`

---

### Task 8: [USUÁRIO] A VPS, o DNS e os segredos

O controlador para aqui e acompanha pelo `LEIAME`, seções 1 a 5. Nenhuma senha e nenhuma chave privada passam pelo chat.

- [ ] VPS contratada, com Ubuntu 24.04, e `preparar-vps.sh` com a conferência toda `ok`.
- [ ] `ssh deploy@<ip>` testado.
- [ ] A de `hml.rastru.app.br` apontado.
- [ ] Environment `hml` com os 12 segredos e as 2 variáveis, liberado para `main` e, por enquanto, para a branch da execução.

Produto: o usuário avisa. O que no `LEIAME` estiver errado ou confuso é anotado e consertado na Task 9.

---

### Task 9: O primeiro deploy

**Files:**
- Modify: o que o primeiro deploy obrigar; `specs/03`, `specs/06` e `CLAUDE.md` com o endereço, a data e os links

- [ ] **Step 1: Pôr o gatilho temporário** (`push` na branch da execução, com o comentário `TEMPORARIO`) e empurrar, o que dispara o `Deploy HML`. Se o anônimo do GHCR falhar, o usuário torna o pacote público e a execução é refeita.
- [ ] **Step 2: Expected:** `publicar` e `conferir-log` verdes. Registrar link e tempos.
- [ ] **Step 3: Conferir de fora**, pelo controlador se a rede deixar, senão pelo usuário: certificado do Let's Encrypt; `http://` redireciona para `https://`; `/api/saude` com o SHA; porta 1433 fechada.
- [ ] **Step 4: Conferir na VPS**, pelo usuário, com os comandos prontos: memória e swap em uso com tudo de pé (decide se 4 GB bastam), disco livre, e no log da `api-hml` o **IP público real** de quem entrou, e não o do gateway. Este último é a C15 na prática e não pode ser provado no CI.
- [ ] **Step 5: Segundo deploy**, com o commit de prosa desta task: um Setor criado antes continua lá, e a versão muda.
- [ ] **Step 6: Commit** da prosa.

---

### Task 10: [USUÁRIO] A conferência no navegador

A review de branch inteira **não** é despachada antes desta task (regra do usuário de 2026-10-07). O controlador entrega a lista e para.

- [ ] No PC: entrar com os sete usuários; Panorama, Fila do Setor, Tarefas, Separação, Expedição, Liberações e o Pedido `PED-1043`, com a massa de vitrine; F5 em `/pedidos/<id>`.
- [ ] No celular Android, fora da rede de casa: login, Panorama em cartões, uma ação da Fila, e o envio de um STL, que mede também o teto de 5 s da miniatura, pendente desde 2026-11-17.
- [ ] Deixar a tela aberta por mais de 15 minutos e continuar usando: prova que o refresh grava o cookie `Secure` pelo domínio real.
- [ ] As decisões viram consertos, com review por task.

---

### Task 11: Review de branch, fix wave e o PR pronto

- [ ] **Step 1: Review de branch inteira** no modelo mais capaz, com a lista de Minor do ledger; um fix wave; uma re-review.
- [ ] **Step 2: Remover o gatilho temporário** do `deploy.yml`; o usuário tira a branch da lista do Environment `hml`.
- [ ] **Step 3: PR pronto para revisão.** Expected: o caso `gatilho temporario fora da main` passa, e os quatro jobs ficam verdes. O merge é do usuário.

---

### Task 12: Depois do merge — os botões

Só agora `workflow_run` e `workflow_dispatch` existem. É verificação: o produto é o relatório, e por isso não tem gate de review (primeira classe de exceção do `CLAUDE.md`; a justificativa vai ao ledger antes de começar).

- [ ] **Step 1: O merge publica sozinho.** CI verde na `main` → `Deploy HML` verde → `/api/saude` com o SHA do merge.
- [ ] **Step 2: Rollback.** O usuário publica o SHA anterior que tenha o `deploy/enviar.sh`. Logo após o primeiro merge ele não existe na `main`; o passo é feito com o PR de estado pós-merge do Step 4. Expected: a versão volta, sem build novo, e publicar sem SHA traz de novo a mais nova.
- [ ] **Step 3: Recriar.** Sem `RECRIAR`, falha antes de tocar na VPS; com ela, os Pedidos `PED-104x` voltam ao estado inicial. O usuário escolhe a hora, porque apaga o que os operadores criaram.
- [ ] **Step 4: Estado pós-merge** por PR (`CLAUDE.md`, `specs/06`), e o cartão de retomada no ledger. O usuário decide se marca `vps` como check obrigatório.
