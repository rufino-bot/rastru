# A HML do Rastru: passo a passo

Este é o roteiro de quem opera a homologação (HML), em `https://hml.rastru.app.br`, sozinho, a partir de um Windows com
**Git Bash**. **Em 2026-12-23 ela está construída, mas ainda não publicada**: nada daqui rodou numa VPS de verdade. O
desenho está em `docs/superpowers/specs/2026-11-25-ci-cd-design.md`.

Como funciona, em três linhas: cada merge na `main` com o CI verde dispara o workflow **Deploy HML**, que constrói a
imagem, publica no GHCR (o registro de imagens do GitHub), entra na VPS por SSH, prepara o banco, troca a versão e
confere de fora. Você prepara a VPS **uma vez** (seções 1 a 6); depois só acompanha (seção 7).

Como ler os comandos:

- Cada bloco é **um passo**. Rode um, confira o que o texto diz que deve aparecer, e só então passe ao próximo.
- Salvo quando o texto diz "na VPS", o comando roda no **Git Bash do seu PC**, dentro da pasta do repositório.
- `203.0.113.7` é um IP de exemplo. Troque pelo da sua VPS.
- **Antes do merge da parte 3**, os arquivos de `deploy/` só existem na branch `claude/relaxed-albattani-wj7y0d`
  (`git fetch` e `git switch claude/relaxed-albattani-wj7y0d`). Depois do merge, use a `main`.

Várias seções usam o IP numa variável. Defina-a de novo **em cada janela nova** do Git Bash:

```bash
IP=203.0.113.7
```

## 1. O que contratar

Uma VPS com:

- Linux **x86-64** com **Ubuntu 24.04**;
- **4 GB de RAM** no mínimo (8 GB se o preço permitir), 2 vCPU e 40 GB de disco ou mais;
- **acesso root** por SSH;
- **IPv4 público** próprio.

O que descarta um plano: processador **ARM** (o SQL Server para Linux não roda nele), **menos de 4 GB**, **sem root** e
**sem IPv4 público** (IP compartilhado ou atrás de NAT). Hetzner e KingHost foram os exemplos da conversa de desenho;
serve qualquer provedor que cumpra a lista.

Se o provedor tiver um firewall próprio no painel, libere as portas **22, 80 e 443** para qualquer origem. A 22 não pode
ficar restrita ao seu IP: quem entra por ela no deploy é o GitHub, de endereços que mudam.

Anote o IP e a senha de root (ou como o provedor entrega o acesso), e descubra onde fica o **console** do provedor, um
terminal da máquina aberto pelo painel, sem SSH. Você vai precisar dele depois.

## 2. Gerar as chaves

A chave do **deploy** é a que o GitHub usa para entrar na VPS. Ela não tem senha, porque ninguém está lá para digitar.

```bash
mkdir -p ~/.ssh
```

```bash
ssh-keygen -t ed25519 -f ~/.ssh/rastru_hml_deploy -N "" -C rastru-hml-deploy
```

Nascem `~/.ssh/rastru_hml_deploy` (a **privada**, nunca saia copiando) e `~/.ssh/rastru_hml_deploy.pub` (a pública).

Recomendado: ter também a **sua** chave pessoal, para entrar à mão. Veja se já tem uma:

```bash
ls ~/.ssh/id_ed25519.pub
```

Se o comando responder "No such file or directory", crie-a (aceite o caminho padrão e defina uma senha):

```bash
ssh-keygen -t ed25519
```

Junte as duas chaves **públicas** num arquivo:

```bash
cat ~/.ssh/rastru_hml_deploy.pub ~/.ssh/id_ed25519.pub > ~/rastru-chaves.pub
```

(Sem chave pessoal: `cp ~/.ssh/rastru_hml_deploy.pub ~/rastru-chaves.pub`.)

**Este arquivo é a lista completa de quem entra** como `deploy`: o preparo **substitui** a lista da VPS por ele.

## 3. Preparar a VPS

Extraia o script de preparo do repositório. O `git show` entrega o arquivo com as quebras de linha do Linux, mesmo que o
Git no Windows as converta na sua cópia:

```bash
git show HEAD:deploy/preparar-vps.sh > ~/rastru-preparar-vps.sh
```

Entre uma vez como root, sozinho:

```bash
ssh root@$IP
```

Na primeira conexão o SSH mostra a impressão digital (`SHA256:...`) da máquina. Para conferir que é a sua VPS, rode no
**console do provedor** `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` e compare antes de responder `yes`. Alguns
provedores mandam **trocar a senha de root** neste primeiro login (e o `scp` falharia antes disso): troque e guarde a nova.
Em qualquer caso, saia com `exit` antes do próximo passo.

Leve os dois arquivos para a VPS:

```bash
scp ~/rastru-preparar-vps.sh ~/rastru-chaves.pub root@$IP:
```

Entre na VPS dentro do `tmux` (vem no Ubuntu Server), que mantém o preparo rodando se a sua conexão cair. Se responder
`tmux: command not found`, entre com `ssh root@$IP` e, se a conexão cair, só rode o preparo de novo:

```bash
ssh -t root@$IP tmux new -A -s preparo
```

**Na VPS**, veja se a 80 e a 443 estão livres (algumas imagens de provedor já vêm com um servidor web):

```bash
ss -ltnp '( sport = :80 or sport = :443 )'
```

Deve aparecer só o cabeçalho. Se aparecer `apache2` ou `nginx`, desligue-o (`systemctl disable --now apache2`, ou
`nginx`); o preparo não confere isso, e o deploy falharia com `address already in use`.

**Na VPS**, rode o preparo (troque o IP; ele demora alguns minutos, porque atualiza o sistema):

```bash
bash rastru-preparar-vps.sh 203.0.113.7 rastru-chaves.pub
```

(Se o provedor entregar um usuário comum com `sudo` em vez de root, use esse usuário no `scp` e no `ssh`, e ponha `sudo`
na frente de todo comando que esta seção manda rodar na VPS como root (o preparo, o `ss`, o `systemctl`, o desfazer do SSH,
nas duas metades do `&&`, e o `reboot`). Os arquivos ficam na pasta dele, e não em `/root`.)

O que esperar:

- Se algo estiver errado **antes** de começar, ele diz `O preparo não começou. Nada foi alterado.` e lista o que é.
- No fim, uma lista de `ok:`, a linha do `SSH_KNOWN_HOSTS` (o IP, `ssh-ed25519` e um texto longo) e
  `Preparo concluído.` Qualquer `FALHOU` precisa ser resolvido antes de seguir.
- Se parar no meio, leia o erro, corrija e **rode de novo** o mesmo comando.
- Se a conexão cair, repita o `ssh -t ... tmux new -A -s preparo`: ele volta à mesma tela. Se o `ssh root@` passar a
  responder `Permission denied`, o preparo chegou ao fim (ele fecha o root por último): teste o `deploy` abaixo, e o
  `tmux attach -t preparo` pode ser feito pelo console do provedor.

**Não feche esta janela.** Copie a linha do `SSH_KNOWN_HOSTS` e guarde-a num arquivo do seu PC (em **outra** janela do
Git Bash, com a linha entre aspas simples):

```bash
printf '%s\n' 'COLE AQUI A LINHA INTEIRA' > ~/rastru-hml-known_hosts
```

Ainda na outra janela (defina o `IP` nela), teste a chave do deploy:

```bash
ssh -i ~/.ssh/rastru_hml_deploy -o IdentitiesOnly=yes -o UserKnownHostsFile=~/rastru-hml-known_hosts -o StrictHostKeyChecking=yes deploy@$IP docker ps
```

Deve aparecer só o cabeçalho (`CONTAINER ID   IMAGE ...`). Este teste usa o mesmo arquivo que vai para o GitHub: se
responder `Host key verification failed`, a linha foi copiada quebrada ou incompleta (ela é uma linha só, com o IP,
`ssh-ed25519` e o texto longo): refaça o `printf`. Teste também a sua chave pessoal, se a incluiu:

```bash
ssh deploy@$IP docker ps
```

**Se o `deploy@` não entrar**, volte à janela de root, que continua aberta, e desfaça o fechamento do SSH (ou rode o
preparo de novo com o arquivo de chaves certo):

```bash
rm /etc/ssh/sshd_config.d/00-rastru.conf && systemctl try-reload-or-restart ssh
```

(Sem chave pessoal, onde este texto diz `ssh deploy@$IP`, use `ssh -i ~/.ssh/rastru_hml_deploy deploy@$IP`.)

Com o `deploy@` funcionando, reinicie a VPS uma vez, pela janela de root (assim o kernel atualizado entra, e você vê que
tudo volta sozinho):

```bash
reboot
```

Depois de um ou dois minutos, repita o teste do `docker ps`.

A partir daqui **root só entra pelo console do provedor**, e o `deploy` não tem `sudo`. Então **rodar o preparo de novo**
é pelo console; para trocar ou revogar uma chave, siga a seção 10.4. O `deploy` está no grupo `docker`, o que na prática
equivale a root: quem tiver a chave privada dele manda na máquina.

## 4. DNS no registro.br

No painel do registro.br, abra o domínio `rastru.app.br`, procure a edição da **zona DNS** (os nomes dos botões podem
mudar) e crie **um** registro:

- tipo **A**, nome `hml`, valor o IP da VPS.

**Não crie registro AAAA** (IPv6). A rede dos contêineres não tem IPv6, e todo visitante que chegasse por IPv6 apareceria
para a API com o mesmo endereço, dividindo o limite de tentativas de login. O deploy recusa um nome com AAAA.

Espere propagar e confira:

```bash
nslookup hml.rastru.app.br
```

Abaixo do nome `hml.rastru.app.br` deve vir o IP da VPS (o primeiro `Address:` da saída é o do seu servidor de DNS, e
não conta).

```bash
nslookup -type=AAAA hml.rastru.app.br
```

Abaixo do nome **não** pode vir nenhum endereço.

## 5. O Environment `hml`, os segredos e as variáveis

### 5.1 Criar o Environment (e limitar as branches)

No GitHub, no repositório: **Settings → Environments → New environment**, nome `hml`.

Na tela do `hml`, em **Deployment branches and tags**, escolha **Selected branches and tags** e adicione duas regras:

- `main`
- `claude/relaxed-albattani-wj7y0d` (temporária, **apague-a logo antes do merge** da parte 3)

> **Atenção: esta lista é a ÚNICA barreira que impede o `deploy.yml` de outra branch de usar os segredos.** Qualquer
> branch pode trazer um `deploy.yml` alterado; o que o impede de ler as senhas e a chave da VPS é só esta regra. Nunca
> deixe "All branches", e nunca deixe a branch temporária depois do merge.

Faça isto **antes do merge**: um workflow que cite um Environment inexistente o cria sozinho, **sem** restrição nenhuma.
Não ligue "Required reviewers", que faria cada deploy esperar aprovação.

### 5.2 Instalar o `gh` (recomendado)

```bash
winget install --id GitHub.cli
```

Feche e abra o Git Bash, e entre na sua conta:

```bash
gh auth login
```

(Se as perguntas não responderem às setas no Git Bash, rode `winpty gh auth login`.)

Sem o `gh`, use o caminho pela tela, em 5.5.

### 5.3 Gerar os 10 segredos

O arquivo nasce **fora da pasta do repositório** (na sua pasta de usuário). Nunca o ponha no repositório, que é público,
e nunca o commite.

Se você reabriu o Git Bash, volte para a pasta do repositório (troque o caminho):

```bash
cd /c/caminho/da/pasta/rastru
```

```bash
bash deploy/gerar-segredos.sh ~/rastru-hml-segredos.env
```

Deve responder `Segredos gerados em ...`. (Se o bash reclamar de `\r`, use
`git show HEAD:deploy/gerar-segredos.sh | bash -s -- ~/rastru-hml-segredos.env`.)

### 5.4 Cadastrar pelo `gh`

Os 10 do arquivo de uma vez:

```bash
gh secret set -f ~/rastru-hml-segredos.env --env hml -R rufino-bot/rastru
```

A chave privada do deploy:

```bash
gh secret set SSH_CHAVE --env hml -R rufino-bot/rastru < ~/.ssh/rastru_hml_deploy
```

A identidade da VPS (o arquivo da seção 3):

```bash
gh secret set SSH_KNOWN_HOSTS --env hml -R rufino-bot/rastru < ~/rastru-hml-known_hosts
```

As 2 **variáveis** (não são segredo). A janela nova do Git Bash esqueceu o `IP`; defina de novo:

```bash
IP=203.0.113.7
```

```bash
gh variable set VPS_IP --env hml -R rufino-bot/rastru --body "$IP"
```

```bash
gh variable set RASTRU_DOMINIO_HML --env hml -R rufino-bot/rastru --body hml.rastru.app.br
```

Confira: são **12 segredos**

```bash
gh secret list --env hml -R rufino-bot/rastru
```

e **2 variáveis**:

```bash
gh variable list --env hml -R rufino-bot/rastru
```

Os 12 segredos: `SA_SENHA`, `LOGIN_SENHA`, `JWT_SIGNING_KEY`, `SENHA_ADMIN`, `SENHA_PCP`, `SENHA_OPERADOR`,
`SENHA_MOVIMENTADOR`, `SENHA_SEPARADOR`, `SENHA_QUALIDADE`, `SENHA_GESTAO`, `SSH_CHAVE` e `SSH_KNOWN_HOSTS`.

### 5.5 Pela tela, sem o `gh`

Na tela do Environment `hml`: **Add environment secret** para cada um dos 12 (nome e valor; os 10 primeiros você copia do
arquivo, o que vem depois do primeiro `=`; `SSH_CHAVE` é o conteúdo inteiro de `~/.ssh/rastru_hml_deploy`, incluindo as
linhas `BEGIN` e `END`; `SSH_KNOWN_HOSTS` é a linha da seção 3), e **Add environment variable** para `VPS_IP` e
`RASTRU_DOMINIO_HML`. Para abrir o arquivo:

```bash
notepad ~/rastru-hml-segredos.env
```

### 5.6 Guardar e apagar

O GitHub **não mostra um segredo de volta**. Guarde o conteúdo do arquivo (e a chave privada do deploy) num gerenciador de
senhas: é com as senhas `SENHA_*` que você e os operadores entram no sistema. Depois apague o arquivo:

```bash
rm ~/rastru-hml-segredos.env
```

### Se quiser escolher uma senha à mão

O deploy recusa (pelo nome, sem mostrar o valor) o que o Docker ou o SQL Server estragariam:

- só `A-Z`, `a-z`, `0-9` e `. _ @ + / -` (o `=` só na `JWT_SIGNING_KEY`); nada de espaço, `$`, `#`, `;`, aspas nem acento;
- `SA_SENHA` e `LOGIN_SENHA`: de 16 a 128 caracteres, com maiúscula, minúscula e número, e diferentes entre si;
- `JWT_SIGNING_KEY`: 43 caracteres ou mais;
- as sete `SENHA_*`: de 10 a 64 caracteres, e diferentes da senha pública do repositório.

## 6. Primeiro deploy

No estado normal, o primeiro deploy é **automático**: o merge na `main` dispara o CI, e o CI verde dispara o
**Deploy HML**. Antes do merge da parte 3 o botão e o disparo automático ainda não existem (o GitHub só os enxerga com o
arquivo na `main`): o primeiro deploy sai de um gatilho temporário, por push na branch da execução, que é retirado antes
do merge.

Acompanhe em **Actions → Deploy HML**. O primeiro demora mais: constrói a imagem, baixa o SQL Server na VPS e cria o
banco com a massa de demonstração.

**Se falhar em "Imagem no GHCR" dizendo `A imagem não pode ser baixada sem login`**: o pacote `rastru` pode ter nascido
privado (a VPS baixa sem senha). Torne-o público:

1. No GitHub, abra o seu perfil → aba **Packages** → **rastru** (o pacote também aparece na lateral do repositório);
2. **Package settings** → no fim da página, **Danger Zone** → **Change visibility** → **Public**, e confirme.

Um pacote público não volta a ser privado; a imagem não leva segredo nenhum. Depois, na execução que falhou, clique em
**Re-run failed jobs**.

Quando ficar verde, confira do seu PC:

```bash
curl -s https://hml.rastru.app.br/api/saude
```

Deve responder `{"status":"ok","versao":"..."}`, com o SHA do commit publicado. Abra `https://hml.rastru.app.br` no
navegador e entre como `admin` com a `SENHA_ADMIN` que você guardou.

Uma conferência que só dá para fazer na VPS de verdade: a API tem de ver o **seu** IP, e não o do Docker. Depois de um
login, entre na VPS:

```bash
ssh deploy@$IP
```

**Na VPS:**

```bash
cd /opt/rastru
```

```bash
docker compose logs api-hml | grep origem | tail -3
```

O endereço depois de `origem` deve ser o seu IP público. Se for `172.30.0.…`, avise: o limite de login estaria dividido
por todo mundo.

## 7. Rotina

A cada merge na `main`: o CI roda; verde, o **Deploy HML** publica o commit **mais novo** da `main` com o CI verde. Você
não faz nada. Para ver, **Actions → Deploy HML**; para saber o que está no ar, o `curl` do `/api/saude` acima.

Só um deploy roda por vez. Se um terceiro chegar enquanto um roda e outro espera, o GitHub **cancela o que esperava**. Se
o cancelado era um automático, o mais novo cobre o conteúdo dele; se era um **recriar** ou um **rollback** seu, dispare-o
de novo.

A execução tem dois jobs: `publicar` e `conferir-log`. Se o `publicar` falhar, veja **em qual passo** (a tabela vale
para o `publicar`; no `recriar`, o banco e a API podem já ter sido apagados: seção 9):

| Falhou em | O que é | A versão anterior |
|---|---|---|
| "Commit a publicar", "DNS do domínio", "Imagem no GHCR", "Segredos e chave" | Falhou antes de tocar na VPS. A mensagem diz o que ajustar. | Continua no ar |
| "Publica na VPS", com erro do próprio SSH | Chave, `SSH_KNOWN_HOSTS`, IP ou porta 22. | Continua no ar |
| "Publica na VPS", `FALHOU no passo: baixar as imagens` | O download falhou, antes de qualquer troca. | Continua no ar |
| "Publica na VPS", `FALHOU no passo: subir o SQL Server` | O banco não ficou saudável (veja a senha do `sa`, seção 10.3). O contêiner do banco pode ter sido recriado. | **Pode não estar**: se o banco não voltou, a API fica sem ele. Confira o `/api/saude` |
| "Publica na VPS", `FALHOU no passo: preparar o banco` | Migração ou preparo do banco, antes da troca (seção 11). | Continua no ar |
| "Publica na VPS", `FALHOU no passo: conferir as senhas dos usuários` | Algum usuário está com a senha pública do repositório (a saída diz qual). | Continua no ar, **salvo** se você trocou a `LOGIN_SENHA`: a API antiga ainda tem a senha velha do banco. Resolva e rode o deploy de novo logo |
| "Publica na VPS", `FALHOU no passo: trocar a API e o Caddy` ou `conferir a versão no ar` | A troca começou. | **Pode não estar**: confira o `/api/saude`; se estiver fora, faça o rollback (seção 8) |
| "Verifica de fora" | A versão **nova já subiu** na VPS, mas a conferência pela internet falhou (DNS, certificado, portas 80 e 443). | **Não**: está a nova |

Ao corrigir, rode de novo pela execução (**Re-run failed jobs**). Num erro passageiro, isso basta.

**Depois de um deploy que falhou, não rode `docker compose up` à mão na VPS**: `/opt/rastru` já tem o `compose.yaml` e os
segredos **novos**, e o `.env` ainda nomeia a imagem **antiga**. Rode o deploy de novo.

**Se o `conferir-log` ficar vermelho** porque achou segredo no log, ele diz os **nomes**. O log de um repositório público é
visível: **primeiro** apague o log daquela execução (**Actions**, na execução, menu **…** → **Delete all logs**), **depois**
troque cada segredo (seção 10). Se ficou vermelho porque não conseguiu o log, rode de novo só esse job.

## 8. Rollback (voltar para uma versão anterior)

Ache o SHA (os 40 caracteres) do commit para onde quer voltar:

```bash
git fetch origin
```

```bash
git log origin/main --first-parent --date=short --format='%H %ad %s' -10
```

Dispare o deploy daquele commit (pelo botão: **Actions → Deploy HML → Run workflow**, ação `publicar`, campo `sha`):

```bash
gh workflow run deploy.yml -R rufino-bot/rastru -f acao=publicar -f sha=COLE_OS_40_CARACTERES
```

O commit tem de estar na `main`, com o CI verde do push, e ser posterior ao deploy automático. Se ele já foi publicado,
volta a mesma imagem; se nunca foi (o deploy pula commits quando há um mais novo), ela é construída agora.

Dois limites:

- **As migrações do banco só avançam.** Se a versão nova mudou o schema de um jeito que a antiga não entende, o rollback
  não serve sozinho; veja a seção 11.
- **O próximo merge publica o mais novo de novo.** Para a volta durar, reverta o PR na `main`.

## 9. Recriar a HML

Apaga o banco `Rastreamento_HML` e cria outro, novo, com a massa de demonstração. **Tudo o que os operadores lançaram se
perde, e não há backup antes.**

Em **Actions → Deploy HML → Run workflow**: ação `recriar`, e no campo de confirmação digite `RECRIAR`. Ou:

```bash
gh workflow run deploy.yml -R rufino-bot/rastru -f acao=recriar -f confirmacao=RECRIAR
```

Cada recriar é uma **execução nova**: o "Re-run" de uma antiga é recusado. Se o recriar falhar depois de apagar o banco, a
HML fica fora do ar; corrija a causa e rode um `publicar` (ou outro `recriar`), que cria o banco que falta.

## 10. Trocar uma senha

Trocar o segredo no GitHub **não muda nada sozinho**: a VPS recebe o valor no próximo deploy. "Publicar", nesta seção, é:

```bash
gh workflow run deploy.yml -R rufino-bot/rastru -f acao=publicar
```

(Ou o botão **Run workflow**, ação `publicar`.) Espere a execução ficar verde antes do passo seguinte.

Para gravar um segredo **sem** ele aparecer na tela nem no histórico do terminal (troque o nome no segundo comando):

```bash
read -rs VALOR
```

**Só agora**, com o `read` esperando, copie o valor novo no gerenciador de senhas (se copiar antes, a área de transferência
ainda guarda o comando que você colou daqui). Cole (no Git Bash, `Shift+Insert`) e tecle Enter; nada aparece. Confira sem
mostrar o valor:

```bash
[[ -n $VALOR && $VALOR != *" "* ]] && echo "ok, ${#VALOR} caracteres" || echo "não é a senha: refaça o read"
```

Siga só com `ok` e o tamanho esperado (dos gerados: `SENHA_*` 16, `SA_SENHA` e `LOGIN_SENHA` 36, `JWT_SIGNING_KEY` 64).
Depois:

```bash
printf '%s' "$VALOR" | gh secret set SENHA_OPERADOR --env hml -R rufino-bot/rastru
```

```bash
unset VALOR
```

Guarde o valor novo no gerenciador de senhas.

### 10.1 A senha de um usuário do sistema

Vale para os sete: `admin`, `pcp`, `operador`, `movimentador`, `separador`, `qualidade` e `gestao`. O exemplo é o
`operador`. São três passos, nesta ordem:

1. Grave o segredo `SENHA_OPERADOR` (blocos acima).
2. Publique, para o valor novo chegar à VPS. **O deploy não troca a senha de quem já existe.**
3. Aplique na VPS:

```bash
ssh deploy@$IP
```

**Na VPS:**

```bash
cd /opt/rastru
```

```bash
docker compose run --rm banco-hml definir-senha operador
```

Deve terminar com `Senha de 'operador' definida.` A senha antiga passa a ser recusada. O comando também **destranca** a
conta que se trancou por senhas erradas. Quem já estava logado continua logado.

### 10.2 A senha do login do banco (`LOGIN_SENHA`)

Grave o segredo `LOGIN_SENHA` e publique. Só isso: o deploy atualiza o login `rastru_hml` no SQL Server e reinicia a API
com o valor novo. Se o deploy falhar **depois** de `preparar o banco`, rode-o de novo logo, porque a API pode ter ficado
com a senha antiga.

A `JWT_SIGNING_KEY` também é só gravar e publicar. Ela **não** desloga ninguém: os tokens de acesso em uso são recusados,
mas as sessões ficam no banco, e o sistema as renova sozinho.

### 10.3 A senha do `sa` (`SA_SENHA`): a ordem importa

O SQL Server guarda a senha do `sa` no volume, e o segredo novo sozinho não a troca. Faça o **`ALTER LOGIN` antes** de
mudar o segredo.

Primeiro, gere a senha nova no seu PC e guarde-a no gerenciador **junto com a antiga** (não apague a antiga ainda):

```bash
echo "Ra1-$(openssl rand -hex 16)"
```

Entre na VPS:

```bash
ssh deploy@$IP
```

**Na VPS:**

```bash
cd /opt/rastru
```

```bash
read -rs SENHA_NOVA
```

**Só agora** copie a senha **nova** no gerenciador (antes disso, a área de transferência guarda o comando, e ele viraria a
senha do `sa`). Cole, tecle Enter e confira o formato, sem mostrá-la:

```bash
[[ $SENHA_NOVA =~ ^Ra1-[0-9a-f]{32}$ ]] && echo ok || echo "não é a senha gerada"
```

**Só siga se responder `ok`**; senão, repita o `read`. Então troque:

```bash
printf "ALTER LOGIN sa WITH PASSWORD = N'%s';\nGO\n" "$SENHA_NOVA" | docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b'
```

Não deve responder nada (sem `Msg`). Confirme que o SQL Server aceita a senha nova:

```bash
printf '%s\n' "$SENHA_NOVA" | docker compose exec -T sqlserver bash -c 'read -r S; SQLCMDPASSWORD="$S" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b -h -1 -Q "SET NOCOUNT ON; SELECT 1"'
```

Deve responder só `1`. Com `Login failed`, **não** mude o segredo nem feche a janela: refaça o `read` e este comando com a
senha que o gerenciador tem.

```bash
unset SENHA_NOVA
```

Agora, **no seu PC**, grave o segredo `SA_SENHA` com o valor novo e publique, **logo em seguida**. Até o deploy, o teste
de saúde do SQL Server ainda usa a senha antiga, e em poucos minutos ele aparece como `unhealthy` no
`docker compose ps`; a HML continua funcionando.

**Se você inverteu a ordem** (publicou o segredo novo sem o `ALTER LOGIN`), o deploy falha depois de uns 3 minutos com
`... is unhealthy` e `FALHOU no passo: subir o SQL Server`. A API continua no ar. Para sair:

1. grave de novo o valor **antigo** em `SA_SENHA`;
2. publique (o SQL Server volta a ficar saudável);
3. faça na ordem certa.

Sem a senha antiga não há como fazer o `ALTER LOGIN`, e recriar a HML **não** resolve (a senha do `sa` continua no
volume). Por isso a antiga só sai do gerenciador depois de o deploy com a nova ficar verde.

### 10.4 A chave SSH

Trocar a chave exige rodar o preparo de novo, pelo **console do provedor**. Entre o preparo e o novo `SSH_CHAVE` todo deploy
falha: faça os passos de uma vez, sem merge no meio. A chave nova nasce com **outro nome**, para não apagar a que funciona.

```bash
ssh-keygen -t ed25519 -f ~/.ssh/rastru_hml_deploy_2 -N "" -C rastru-hml-deploy
```

(Se perguntar `Overwrite (y/n)?`, responda `n`: é a sobra de uma tentativa anterior; siga com ela.)

```bash
cat ~/.ssh/rastru_hml_deploy_2.pub ~/.ssh/id_ed25519.pub > ~/rastru-chaves.pub
```

(Sem chave pessoal: `cp ~/.ssh/rastru_hml_deploy_2.pub ~/rastru-chaves.pub`. Para trocar só a pessoal, não gere nada: monte o
arquivo com a `rastru_hml_deploy.pub` e a pessoal nova, e o `SSH_CHAVE` fica como está: teste com a pessoal e pare no teste.)

Leve a lista, entrando com a chave **que ainda funciona**:

```bash
scp -i ~/.ssh/rastru_hml_deploy ~/rastru-chaves.pub deploy@$IP:
```

**No console, como root**, ponha a lista no lugar da antiga, para a velha não voltar num preparo futuro:

```bash
mv /home/deploy/rastru-chaves.pub /root/rastru-chaves.pub
```

```bash
bash /root/rastru-preparar-vps.sh 203.0.113.7 /root/rastru-chaves.pub
```

(Com usuário `sudo`: o destino do `mv` e o script são os da pasta dele, e os dois comandos levam `sudo`.) **No seu PC**,
teste a chave nova:

```bash
ssh -i ~/.ssh/rastru_hml_deploy_2 -o IdentitiesOnly=yes deploy@$IP docker ps
```

Só com o teste certo:

```bash
gh secret set SSH_CHAVE --env hml -R rufino-bot/rastru < ~/.ssh/rastru_hml_deploy_2
```

Publique (início da seção 10). Com o deploy verde, a nova toma o nome da velha, que é apagada:

```bash
mv ~/.ssh/rastru_hml_deploy_2 ~/.ssh/rastru_hml_deploy
```

```bash
mv ~/.ssh/rastru_hml_deploy_2.pub ~/.ssh/rastru_hml_deploy.pub
```

Guarde a chave nova no gerenciador de senhas.

**Perdeu a chave do deploy**, mas tem a pessoal: os mesmos passos, com `-i ~/.ssh/id_ed25519` no `scp`. **Sem chave que
entre**: gere a nova e monte o `~/rastru-chaves.pub` como acima, e, no console, abra `nano /root/rastru-chaves.pub`, troque o
conteúdo pelas linhas dele (`cat ~/rastru-chaves.pub` as mostra; são públicas), salve e rode o mesmo comando do preparo.

## 11. Restaurar um backup de migração

Antes de aplicar uma migração pendente, o deploy faz um backup do banco, em um de três arquivos
(`Rastreamento_HML-1.bak` a `-3.bak`) dentro do volume do SQL Server. Cada migração roda na própria transação: a que
falha é desfeita sozinha. Restaurar serve quando outras do **mesmo** deploy entraram antes dela e a versão no ar não
convive com o resultado, ou quando uma migração estragou dados. **Tudo o que foi lançado depois do backup se perde**,
inclusive senhas trocadas por `definir-senha`.

> **Antes de restaurar, não rode o deploy de novo e não faça merge.** Cada nova tentativa faz outro backup, já do banco
> meio migrado, e em três tentativas o bom é sobrescrito.

Entre na VPS:

```bash
ssh deploy@$IP
```

**Na VPS:**

```bash
cd /opt/rastru
```

Liste os backups (o horário é UTC, 3 horas à frente de Brasília). O primeiro é o mais novo:

```bash
docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b -W' <<'SQL'
SET NOCOUNT ON;
SELECT f.physical_device_name AS arquivo, CONVERT(char(19), MAX(s.backup_finish_date), 120) AS feito_em_utc
FROM msdb.dbo.backupset s
JOIN msdb.dbo.backupmediafamily f ON f.media_set_id = s.media_set_id
WHERE s.database_name = N'Rastreamento_HML'
GROUP BY f.physical_device_name
ORDER BY MAX(s.backup_set_id) DESC;
GO
SQL
```

Confira pelo horário qual é o de antes do deploy com problema e anote o caminho. Pare a API (a HML sai do ar):

```bash
docker compose stop api-hml
```

Guarde o estado de agora, para poder voltar se escolher o arquivo errado. Rode este bloco **uma vez só** (a segunda
gravaria por cima):

```bash
docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b' <<'SQL'
BACKUP DATABASE [Rastreamento_HML] TO DISK = N'/var/opt/mssql/data/Rastreamento_HML-antes-de-restaurar.bak' WITH INIT, FORMAT;
GO
SQL
```

Restaure. No lugar de `COLE_AQUI_O_CAMINHO.bak`, na linha do `RESTORE`, ponha o **caminho inteiro** que você anotou; sem
trocar, o comando falha com `Cannot open backup device` e nada é restaurado:

```bash
docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b' <<'SQL'
ALTER DATABASE [Rastreamento_HML] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
GO
RESTORE DATABASE [Rastreamento_HML] FROM DISK = N'COLE_AQUI_O_CAMINHO.bak' WITH REPLACE, RECOVERY;
GO
ALTER DATABASE [Rastreamento_HML] SET MULTI_USER;
GO
SQL
```

Deve terminar em `RESTORE DATABASE successfully processed ...`. **Se der erro** (um caminho errado, por exemplo), o banco
fica preso em um usuário só; solte-o antes de tentar de novo:

```bash
docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b' <<'SQL'
ALTER DATABASE [Rastreamento_HML] SET MULTI_USER;
GO
SQL
```

**Escolheu o arquivo errado?** Rode o mesmo bloco do `RESTORE` com
`/var/opt/mssql/data/Rastreamento_HML-antes-de-restaurar.bak`: o banco volta a como estava antes.

Agora, um dos dois:

- **O deploy tinha falhado** (a versão antiga é a que está nos contêineres): ligue a API.

  ```bash
  docker compose start api-hml
  ```

- **O deploy tinha dado certo** e você quer desfazê-lo: **não** ligue a API. Faça o rollback para o SHA anterior (seção 8),
  que sobe a versão antiga.

Confira o `/api/saude` e entre no sistema. Antes do próximo merge, conserte ou reverta a migração, senão ela roda de novo.

## 12. Atualizar o SQL Server e o Caddy, e se perder o acesso

O sistema operacional e o Docker se atualizam sozinhos (só segurança), e a VPS reinicia às 4 h de Brasília quando uma
atualização pede. **As imagens do SQL Server e do Caddy não**: o deploy só baixa a imagem que falta na máquina, então elas
ficam para sempre na versão do primeiro dia. Atualize-as, por exemplo uma vez por mês, porque é onde entram as correções
de segurança delas. Na VPS (`ssh deploy@$IP`, depois `cd /opt/rastru`), com o último deploy verde:

Faça um backup antes, porque uma atualização do SQL Server pode mudar os arquivos do banco, e não conte em voltar atrás:

```bash
docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b' <<'SQL'
BACKUP DATABASE [Rastreamento_HML] TO DISK = N'/var/opt/mssql/data/Rastreamento_HML-manual.bak' WITH INIT, FORMAT;
GO
SQL
```

Baixe as imagens novas:

```bash
docker compose pull sqlserver caddy
```

Troque o SQL Server (a HML falha por alguns instantes) e espere ficar saudável:

```bash
docker compose up -d --wait sqlserver
```

Troque o Caddy:

```bash
docker compose up -d caddy
```

```bash
docker compose ps
```

Os três serviços devem estar `Up`, e o SQL Server, `healthy`. Entre no sistema para conferir. Depois, para liberar disco:

```bash
docker image prune -f
```

Esse backup manual fica no mesmo disco: protege de uma atualização ruim, não da perda da VPS.

**Se perder o acesso SSH** (chave perdida, `deploy@` recusado): entre pelo **console do provedor** como root (se não souber
a senha de root, o painel costuma ter como redefini-la) e siga o fim da seção 10.4. Apagar o
`/etc/ssh/sshd_config.d/00-rastru.conf` não dá senha ao `deploy`, que não tem nenhuma: só devolve a configuração do
provedor para os outros usuários.

Se a VPS for trocada ou reinstalada, **o banco se perde** (os backups ficam na própria máquina). Apague a identidade antiga
no seu PC, repita as seções 3 e 4 e atualize `SSH_KNOWN_HOSTS` e `VPS_IP`:

```bash
ssh-keygen -R $IP
```
