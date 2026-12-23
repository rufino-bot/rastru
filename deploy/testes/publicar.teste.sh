#!/usr/bin/env bash
# Testes de publicar.sh que não precisam de Docker: a escolha das imagens a apagar e a recusa sem as
# variáveis obrigatórias. O deploy de verdade é exercitado pelo subir-local.sh.
# shellcheck disable=SC2154  # `tmp` vem do `caso`
set -u

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(cd "$aqui/.." && pwd)"
# shellcheck source=comum.sh
. "$aqui/comum.sh"

unset RASTRU_IMAGEM RASTRU_DOMINIO_HML RASTRU_SEGREDOS

# Carregado, o script só define as funções. Os nomes vão do mais novo para o mais velho.
apagadas() {
  local atual="$1"
  shift
  printf '%s\n' "$@" | bash -c '. "$1"; imagens_a_apagar "$2"' _ "$deploy/publicar.sh" "$atual" | tr '\n' ' '
}

tres_mais_novas() {
  [ "$(apagadas v1 v5 v4 v3 v2 v1)" = "v2 " ] || falhar "com atual v1 esperado só v2"
  [ "$(apagadas v5 v5 v4 v3 v2 v1)" = "v2 v1 " ] || falhar "com atual v5 esperado v2 e v1"
  [ -z "$(apagadas v2 v2 v1)" ] || falhar "com duas imagens nada devia sair"
}

# Um `docker` de mentira: o script não pode chegar a chamá-lo.
sem_variaveis() {
  local saida codigo var
  printf '#!/bin/sh\ntouch "%s/chamou-docker"\nexit 0\n' "$tmp" > "$tmp/docker"
  chmod +x "$tmp/docker"
  for var in RASTRU_IMAGEM RASTRU_DOMINIO_HML; do
    codigo=0
    saida="$(
      export RASTRU_IMAGEM=rastru:teste RASTRU_DOMINIO_HML=hml.localhost RASTRU_SEGREDOS="$tmp"
      unset "$var"
      PATH="$tmp:$PATH" bash "$deploy/publicar.sh" 2>&1
    )" || codigo=$?
    [ "$codigo" -ne 0 ] || falhar "saiu 0 sem $var"
    [[ $saida == *"$var"* ]] || falhar "não citou $var: $saida"
    [ ! -e "$tmp/chamou-docker" ] || falhar "chamou o docker sem $var"
  done
}

# O `docker inspect` e o `sleep` de mentira: DEPOIS é o que o contêiner mostra passada a espera.
de_pe() {
  DEPOIS="$1" bash -c '
    . "$1"
    docker() {
      case "$3" in
        "{{.RestartCount}}") echo 2 ;;
        *) echo "$DEPOIS" ;;
      esac
    }
    sleep() { :; }
    conferir_que_ficaram_de_pe c1 c2' _ "$deploy/publicar.sh"
}

conteiner_que_cai() {
  local estado
  de_pe "running false 2" || falhar "recusou o contêiner estável"
  for estado in "running false 3" "restarting true 3" "exited false 2"; do
    if de_pe "$estado" 2>/dev/null; then falhar "aceitou '$estado'"; fi
  done
}

caso "mantem as tres mais novas e a atual" tres_mais_novas
caso "sem imagem ou dominio nao comeca" sem_variaveis
caso "conteiner que cai depois da troca nao passa" conteiner_que_cai
terminar
