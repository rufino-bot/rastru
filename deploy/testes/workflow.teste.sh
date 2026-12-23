#!/usr/bin/env bash
# Testes do .github/workflows/deploy.yml, lido com python3 e PyYAML. O que dá para provar sem o GitHub e sem
# a VPS: as regras sobre o texto e o que os passos com lógica fazem, rodando o `run:` deles com `ssh`, `gh` e
# `getent` de mentira.
# shellcheck disable=SC2154  # `tmp` vem do `caso`
# shellcheck disable=SC2016  # os ${{ }} são do workflow, e ficam literais
set -u

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
raiz="$(cd "$aqui/../.." && pwd)"
export FLUXO="$raiz/.github/workflows/deploy.yml"
# shellcheck source=comum.sh
. "$aqui/comum.sh"

# Roda o python do stdin com o workflow em `fluxo`, os passos (com o job) em `passos` e os gatilhos em
# `gatilhos`. O PyYAML lê a chave `on` como o booleano True.
fluxo() {
  python3 -c '
import os, re, sys, yaml
with open(os.environ["FLUXO"], encoding="utf-8") as arquivo:
    fluxo = yaml.safe_load(arquivo)
passos = [(job, passo) for job, corpo in fluxo["jobs"].items() for passo in corpo["steps"]]
gatilhos = fluxo.get("on", fluxo.get(True))
gatilhos = {gatilhos: None} if isinstance(gatilhos, str) else dict.fromkeys(gatilhos) if isinstance(gatilhos, list) else gatilhos

def passo(ident):
    achados = [p for _, p in passos if p.get("id") == ident]
    assert len(achados) == 1, "não há um passo com id " + ident
    return achados[0]

def exigir(condicao, frase):
    if not condicao:
        sys.exit("  " + frase)

exec(sys.stdin.read())
' "$@"
}

# Escreve o `run:` do passo num arquivo e o roda como o GitHub roda o `shell: bash`, a partir de $tmp.
rodar_passo() {
  fluxo "$1" > "$tmp/passo.sh" <<'PY'
sys.stdout.write(passo(sys.argv[1])["run"])
PY
  codigo=0
  saida="$(cd "$tmp" && bash --noprofile --norc -eo pipefail "$tmp/passo.sh" 2>&1)" || codigo=$?
}

recriar_so_por_botao() {
  local valor
  fluxo <<'PY'
com_opcao = [p for _, p in passos if "--recriar" in p.get("run", "")]
exigir(len(com_opcao) == 1 and com_opcao[0].get("id") == "publicar", "--recriar fora do passo de publicar")
condicao = com_opcao[0]["env"]["RECRIAR"]
exigir(condicao == "${{ github.event_name == 'workflow_dispatch' && inputs.acao == 'recriar' }}",
       "RECRIAR não depende do botão: " + condicao)
exigir(passos[0][1].get("id") == "confirmacao", "a confirmação não é o primeiro passo")
exigir(passo("confirmacao")["if"] == "github.event_name == 'workflow_dispatch' && inputs.acao == 'recriar'",
       "a confirmação não vale para o recriar")
PY
  mkdir -p "$tmp/deploy"
  printf 'printf "%%s\\n" "$@" > argv\n' > "$tmp/deploy/enviar.sh"
  export RUNNER_TEMP="$tmp" VPS_IP=203.0.113.7
  for valor in false '' true; do
    RECRIAR="$valor" rodar_passo publicar
    [ "$codigo" -eq 0 ] || falhar "o passo de publicar saiu $codigo: $saida"
    if [ "$valor" = true ]; then
      grep -qxF -- --recriar "$tmp/argv" || falhar "com RECRIAR=true não passou --recriar"
    elif grep -qxF -- --recriar "$tmp/argv"; then
      falhar "passou --recriar com RECRIAR='$valor'"
    fi
  done
  export GITHUB_RUN_ATTEMPT=1
  for valor in '' recriar 'RECRIAR ' sim; do
    CONFIRMACAO="$valor" rodar_passo confirmacao
    [ "$codigo" -ne 0 ] || falhar "aceitou a confirmação '$valor'"
  done
  CONFIRMACAO=RECRIAR rodar_passo confirmacao
  [ "$codigo" -eq 0 ] || falhar "recusou RECRIAR"
  # "Re-run" de uma execução antiga repete o RECRIAR digitado: não pode apagar o banco de novo.
  GITHUB_RUN_ATTEMPT=2 CONFIRMACAO=RECRIAR rodar_passo confirmacao
  recusou_dizendo "execução nova"
}

sem_interpolacao() {
  fluxo <<'PY'
# Nenhum `run:` precisa de `${{ }}`: o valor entra por `env:`. Proibir tudo evita a lista de contextos.
for job, p in passos:
    exigir("${{" not in p.get("run", ""), "interpolação no run do job " + job)
PY
}

gatilho_temporario() {
  [ "${CI:-}" = "true" ] || return 0
  fluxo <<'PY'
exigir("push" not in gatilhos or os.environ.get("PR_RASCUNHO") == "true",
       "o deploy.yml tem o gatilho push, que é temporário e não pode chegar à main")
PY
}

permissoes_e_actions() {
  fluxo <<'PY'
exigir(fluxo.get("permissions") == {}, "permissions do topo não é {}")
exigir(fluxo["jobs"]["publicar"]["permissions"] == {"contents": "read", "packages": "write", "actions": "read"},
       "permissions do publicar")
exigir(fluxo["jobs"]["conferir-log"]["permissions"] == {"actions": "read", "contents": "read"},
       "permissions do conferir-log")
# Acima do passo nem o nome `secrets`, em qualquer caixa: `toJSON(secrets)` levaria todos.
for job, corpo in fluxo["jobs"].items():
    exigir("secrets" not in str(corpo.get("env", {})).lower(), "segredo no env do job inteiro: " + job)
exigir("secrets" not in str(fluxo.get("env", {})).lower(), "segredo no env do workflow")
for job, p in passos:
    if "uses" in p:
        exigir(p["uses"].startswith("actions/"), "action de terceiro: " + p["uses"])
        if p["uses"].startswith("actions/checkout@"):
            exigir(p["with"]["persist-credentials"] is False, "o checkout guarda o token no job " + job)
PY
}

gatilhos_e_condicoes() {
  fluxo <<'PY'
def linha(texto):
    return " ".join(str(texto).split())

# O `push` é governado pelo caso do gatilho temporário.
exigir(set(gatilhos) - {"push"} == {"workflow_run", "workflow_dispatch"}, "gatilhos: %s" % sorted(gatilhos))
exigir(gatilhos["workflow_run"] == {"workflows": ["CI"], "types": ["completed"], "branches": ["main"]},
       "o gatilho workflow_run mudou")
exigir(set(fluxo["jobs"]) == {"publicar", "conferir-log"}, "os jobs mudaram")
publicar, conferir = fluxo["jobs"]["publicar"], fluxo["jobs"]["conferir-log"]
exigir(linha(publicar["if"]) == "github.event_name != 'workflow_run' || "
       "(github.event.workflow_run.conclusion == 'success' && github.event.workflow_run.event == 'push' && "
       "github.event.workflow_run.head_repository.full_name == github.repository)", "a condição do publicar mudou")
exigir(publicar["concurrency"] == {"group": "deploy-hml", "cancel-in-progress": False}, "concurrency do publicar")
exigir(publicar["environment"] == "hml" and conferir["environment"] == "hml", "os jobs têm de usar o Environment hml")
exigir(conferir["needs"] == "publicar" and linha(conferir["if"]) == "always() && needs.publicar.result != 'skipped'",
       "a condição do conferir-log mudou")
exigir(passo("limpeza")["if"] == "always()", "a limpeza tem de rodar sempre")
exigir(publicar["steps"][-1].get("id") == "limpeza", "a limpeza tem de ser o último passo")
PY
}

# O `docker` de mentira: cada consulta autenticada ao manifesto consome uma linha de `respostas` (a última se
# repete); `ok` é a tag que existe. A consulta anônima (com DOCKER_CONFIG) obedece a $ANONIMO.
imagem_nunca_reconstruida() {
  mkdir -p "$tmp/bin"
  cat > "$tmp/bin/docker" <<'FALSO'
#!/usr/bin/env bash
case "$1" in
  login) cat >/dev/null ;;
  build | push) echo "$1" >> "$FALSO_DIR/feito" ;;
  manifest)
    if [ -n "${DOCKER_CONFIG:-}" ]; then
      [ "$ANONIMO" = ok ] || { echo denied >&2; exit 1; }
      exit 0
    fi
    echo x >> "$FALSO_DIR/consultas"
    resposta="$(head -n 1 "$FALSO_DIR/respostas")"
    [ "$(wc -l < "$FALSO_DIR/respostas")" -le 1 ] || sed -i 1d "$FALSO_DIR/respostas"
    [ "$resposta" = ok ] || { echo "$resposta" >&2; exit 1; }
    ;;
esac
FALSO
  printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/sleep"
  chmod +x "$tmp/bin/docker" "$tmp/bin/sleep"
  unset DOCKER_CONFIG
  export FALSO_DIR="$tmp" PATH="$tmp/bin:$PATH" ANONIMO=ok GH_TOKEN=x GITHUB_ACTOR=y IMAGEM=ghcr.io/d/r:abc VERSAO=abc

  imagem_com ok
  esperar 0 nao 1
  imagem_com 'manifest unknown'
  esperar 0 sim 1
  imagem_com 'no such manifest: ghcr.io/d/r:abc'
  esperar 0 sim 1
  imagem_com 'name unknown'
  esperar 0 sim 1
  imagem_com denied ok
  esperar 0 nao 2
  imagem_com denied
  esperar 0 sim 5
  imagem_com 'dial tcp: i/o timeout'
  esperar 1 nao 5
  imagem_com denied denied denied denied 'dial tcp: i/o timeout'
  esperar 1 nao 5
  imagem_com 'docker: executable file not found in $PATH'
  esperar 1 nao 5
  ANONIMO=recusa imagem_com ok
  esperar 1 nao 1
  [[ $saida == *"Torne o pacote"* ]] || falhar "não mandou tornar o pacote público: $saida"
}

imagem_com() {
  rm -f "$tmp/feito" "$tmp/consultas"
  printf '%s\n' "$@" > "$tmp/respostas"
  resposta_dada="$*"
  rodar_passo imagem
}

# esperar <0|1: passou ou falhou> <construiu: sim|nao> <consultas autenticadas>
esperar() {
  local construiu=nao
  [ ! -e "$tmp/feito" ] || construiu=sim
  [ "$((codigo != 0))" -eq "$1" ] || falhar "[$resposta_dada] saiu $codigo: $saida"
  [ "$construiu" = "$2" ] || falhar "[$resposta_dada] construiu=$construiu, esperado $2"
  [ "$construiu" = nao ] || [ "$(tr '\n' ' ' < "$tmp/feito")" = "build push " ] || falhar "[$resposta_dada] sem push"
  [ "$(wc -l < "$tmp/consultas")" -eq "$3" ] || falhar "[$resposta_dada] $(wc -l < "$tmp/consultas") consultas, esperado $3"
}

# O `getent` de mentira imita o de verdade numa máquina sem IPv6 (o runner): sem `-A`, o AAAA não aparece,
# e um nome só com A volta no ahostsv6 como `::ffff:`.
dns_so_o_a() {
  mkdir -p "$tmp/bin"
  cat > "$tmp/bin/getent" <<'FALSO'
#!/usr/bin/env bash
sem_filtro=nao
[ "$1" != -A ] || { sem_filtro=sim; shift; }
case "$1" in
  ahostsv4) for ip in $A; do printf '%s STREAM %s\n%s DGRAM\n' "$ip" "$2" "$ip"; done; [ -n "$A" ] || exit 2 ;;
  ahostsv6)
    [ "$sem_filtro" = sim ] || exit 2
    if [ -n "$AAAA" ]; then for ip in $AAAA; do printf '%s STREAM %s\n' "$ip" "$2"; done
    elif [ -n "$A" ]; then for ip in $A; do printf '::ffff:%s STREAM %s\n' "$ip" "$2"; done
    else exit 2; fi ;;
esac
FALSO
  chmod +x "$tmp/bin/getent"
  export PATH="$tmp/bin:$PATH" DOMINIO=hml.exemplo.invalid VPS_IP=203.0.113.7
  A=203.0.113.7 AAAA='' rodar_passo_dns
  [ "$codigo" -eq 0 ] || falhar "recusou o DNS certo: $saida"
  A='' AAAA='' rodar_passo_dns
  recusou_dizendo "registro A"
  A=198.51.100.1 AAAA='' rodar_passo_dns
  recusou_dizendo "198.51.100.1"
  A='203.0.113.7 198.51.100.1' AAAA='' rodar_passo_dns
  recusou_dizendo "198.51.100.1"
  A=203.0.113.7 AAAA=2001:db8::7 rodar_passo_dns
  recusou_dizendo "AAAA"
  VPS_IP='' A=203.0.113.7 AAAA='' rodar_passo_dns
  recusou_dizendo "VPS_IP"
}

rodar_passo_dns() {
  export A AAAA
  rodar_passo dns
}

recusou_dizendo() {
  [ "$codigo" -ne 0 ] || falhar "aceitou (esperado '$1'): $saida"
  [[ $saida == *"$1"* ]] || falhar "não disse '$1': $saida"
}

# A chave colada do Windows chega com CR e sem a quebra final, e o OpenSSH recusa as duas coisas.
chave_colada() {
  mkdir -p "$tmp/deploy"
  printf 'mkdir -p "$1"\n' > "$tmp/deploy/montar-segredos.sh"
  export RUNNER_TEMP="$tmp/runner"
  mkdir -p "$RUNNER_TEMP"
  SSH_CHAVE=$'-----BEGIN-----\r\nabc\r\n-----END-----' SSH_KNOWN_HOSTS=$'203.0.113.7 ssh-ed25519 AAAA\r' \
    rodar_passo segredos
  [ "$codigo" -eq 0 ] || falhar "saiu $codigo: $saida"
  local pasta="$RUNNER_TEMP/rastru-deploy"
  printf -- '-----BEGIN-----\nabc\n-----END-----\n' | cmp -s - "$pasta/chave" || falhar "a chave ficou errada"
  printf '203.0.113.7 ssh-ed25519 AAAA\n' | cmp -s - "$pasta/known_hosts" || falhar "o known_hosts ficou errado"
  [ "$(stat -c %a "$pasta/chave")" = 600 ] || falhar "a chave não é 600"
  SSH_CHAVE='' SSH_KNOWN_HOSTS=x rodar_passo segredos
  recusou_dizendo "SSH_CHAVE"
}

# O `gh` de mentira devolve o job de $JOB e o log do arquivo; o `sleep` não espera.
log_completo_ou_nada() {
  mkdir -p "$tmp/bin"
  cat > "$tmp/bin/gh" <<'FALSO'
#!/usr/bin/env bash
case "$2" in
  */attempts/2/jobs*) [ "$JOB" != erro ] || exit 1; printf '%s\n' "$JOB" ;;
  */attempts/1/jobs*) printf '%s\n' "${JOB_ANTERIOR:-}" ;;
  */jobs/77/logs) echo x >> "$FALSO_DIR/downloads"; cat "$FALSO_DIR/log" ;;
  *) exit 1 ;;
esac
FALSO
  printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/sleep"
  chmod +x "$tmp/bin/gh" "$tmp/bin/sleep"
  export FALSO_DIR="$tmp" PATH="$tmp/bin:$PATH" RUNNER_TEMP="$tmp" GITHUB_OUTPUT="$tmp/saidas"
  export GITHUB_REPOSITORY=dono/repo GITHUB_RUN_ID=5 GITHUB_RUN_ATTEMPT=2
  echo "2026-01-01T00:00:00Z == fim do job publicar" > "$tmp/log"
  JOB='77 success 9' rodar_passo log
  [ "$codigo" -eq 0 ] || falhar "recusou o log completo: $saida"
  grep -qx 'conferir=sim' "$tmp/saidas" || falhar "o log completo não seria conferido"

  rm "$tmp/downloads" "$tmp/saidas"
  echo "2026-01-01T00:00:00Z == Publica" > "$tmp/log"
  JOB='77 failure 9' rodar_passo log
  recusou_dizendo "não foi conferido"
  [ "$(wc -l < "$tmp/downloads")" -eq 6 ] || falhar "não tentou 6 vezes"
  : > "$tmp/log"
  JOB='77 failure 9' rodar_passo log
  [ "$codigo" -ne 0 ] || falhar "aceitou um log vazio"
  JOB='' rodar_passo log
  [ "$codigo" -ne 0 ] || falhar "aceitou a execução sem o job publicar"

  # Cancelado enquanto esperava a fila: não houve passo nenhum, então não há log nem o que vazar.
  : > "$tmp/saidas"
  JOB='77 cancelled 0' rodar_passo log
  [ "$codigo" -eq 0 ] || falhar "o job que nem começou reprovou: $saida"
  if grep -qx 'conferir=sim' "$tmp/saidas"; then falhar "mandou conferir um log que não existe"; fi

  # "Re-run" só do conferir-log: a tentativa de agora não lista o publicar, que ficou na anterior.
  : > "$tmp/saidas"
  echo "2026-01-01T00:00:00Z == fim do job publicar" > "$tmp/log"
  JOB='' JOB_ANTERIOR='77 success 9' rodar_passo log
  [ "$codigo" -eq 0 ] || falhar "não achou o publicar da tentativa anterior: $saida"
  grep -qx 'conferir=sim' "$tmp/saidas" || falhar "o log da tentativa anterior não seria conferido"
  # Já um erro da consulta não autoriza olhar a tentativa anterior: o log de agora ficaria sem conferir.
  JOB=erro JOB_ANTERIOR='77 success 9' rodar_passo log
  [ "$codigo" -ne 0 ] || falhar "com erro na consulta, conferiu o log de outra tentativa"
}

caso "recriar so por botao" recriar_so_por_botao
caso "sem interpolacao de segredo ou entrada no shell" sem_interpolacao
caso "gatilho temporario fora da main" gatilho_temporario
caso "permissoes minimas e so actions oficiais" permissoes_e_actions
caso "gatilhos, condicoes e fila" gatilhos_e_condicoes
caso "a tag publicada nunca e reconstruida" imagem_nunca_reconstruida
caso "dns so com o A da VPS" dns_so_o_a
caso "chave colada do windows" chave_colada
caso "log incompleto nao passa por limpo" log_completo_ou_nada
terminar
