#!/usr/bin/env bash
# Diz qual commit publicar, escrevendo só o SHA completo na saída:  bash deploy/resolver-commit.sh [sha]
# Sem argumento, o mais novo entre os 20 últimos da linha principal do origin/main com o CI verde. Com um SHA
# (rollback), ele mesmo, se for um commit da main com o CI verde.
# Roda dentro do repositório, com o histórico baixado. Ambiente: GITHUB_REPOSITORY, o token do `gh` e,
# opcional, RASTRU_SHA_DO_CI, o commit cujo CI verde disparou o deploy: sem argumento, se ele for mais novo que o
# escolhido, a lista de execuções do GitHub está atrasada, e o script tenta de novo e falha se ela não o mostrar.
# Os commits pulados vão para a saída de erro.
# "CI verde": há execução do ci.yml daquele commit, por push, com sucesso. Falha na consulta para o script:
# tomá-la por CI vermelho publicaria um commit mais velho.
set -euo pipefail
export LC_ALL=C

falhar() {
  echo "FALHOU: $1" >&2
  exit 1
}

if [ $# -gt 1 ]; then
  echo "Uso: resolver-commit.sh [sha]" >&2
  exit 2
fi
: "${GITHUB_REPOSITORY:?defina GITHUB_REPOSITORY}"

# Sai 0 se o CI está verde e 1 se não está; se não der para saber, encerra o script.
ci_verde() {
  local total
  if ! total="$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ci.yml/runs?head_sha=$1&event=push&status=success&per_page=1" --jq .total_count)" ||
    ! [[ $total =~ ^[0-9]+$ ]]; then
    falhar "a consulta ao GitHub sobre o CI do commit $1 falhou (não é o mesmo que CI vermelho). Rode de novo."
  fi
  [ "$total" -gt 0 ]
}

git rev-parse --verify -q origin/main >/dev/null || falhar "o origin/main não está neste repositório."

if [ $# -eq 1 ]; then
  [[ $1 =~ ^[0-9a-fA-F]{40}$ ]] || falhar "o SHA tem de ter os 40 caracteres do commit, em hexadecimal."
  sha="${1,,}"
  git merge-base --is-ancestor "$sha" origin/main 2>/dev/null || falhar "o commit $sha não está na main."
  ci_verde "$sha" || falhar "o commit $sha não tem o CI verde de um push na main."
  echo "$sha"
  exit 0
fi

# Numa variável antes do laço, para uma falha do git não passar por lista vazia.
ultimos="$(git rev-list --first-parent --max-count=20 origin/main)"
disparou="${RASTRU_SHA_DO_CI-}"
if [ -n "$disparou" ] && ! git merge-base --is-ancestor "$disparou" origin/main 2>/dev/null; then
  disparou=''
fi

for tentativa in 1 2 3 4 5 6; do
  # Sem substituição de comando: o `falhar` do ci_verde tem de encerrar o script, e não um subshell.
  escolhido=''
  for sha in $ultimos; do
    if ci_verde "$sha"; then
      escolhido="$sha"
      break
    fi
    echo "Pulando o commit $sha: sem CI verde de um push na main." >&2
  done
  if [ -z "$disparou" ] ||
    { [ -n "$escolhido" ] && git merge-base --is-ancestor "$disparou" "$escolhido"; }; then
    [ -n "$escolhido" ] || falhar "nenhum dos 20 últimos commits da main está com o CI verde."
    echo "$escolhido"
    exit 0
  fi
  if [ "$tentativa" -lt 6 ]; then
    echo "O CI do commit $disparou disparou o deploy e ainda não aparece na lista; tentativa $tentativa de 6." >&2
    sleep 10
  fi
done
falhar "o CI do commit $disparou disparou o deploy, mas ele ainda não aparece como verde na lista do GitHub. Rode de novo."
