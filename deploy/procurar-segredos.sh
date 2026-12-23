#!/usr/bin/env bash
# Procura os 10 segredos do ambiente num log, como texto literal: bash deploy/procurar-segredos.sh <log>
# Sai 0 se nenhum aparece; 1 se algum aparece, dizendo só os nomes; 2 se não deu para procurar (log
# ausente ou vazio, ou segredo ausente, que faria a busca passar sem procurar nada).
set -euo pipefail
export LC_ALL=C

if [ $# -ne 1 ]; then
  echo "Uso: procurar-segredos.sh <log>" >&2
  exit 2
fi
log="$1"
if [ ! -s "$log" ]; then
  echo "O log '$log' não existe ou está vazio." >&2
  exit 2
fi

nomes=(SA_SENHA LOGIN_SENHA JWT_SIGNING_KEY SENHA_ADMIN SENHA_PCP SENHA_OPERADOR SENHA_MOVIMENTADOR
  SENHA_SEPARADOR SENHA_QUALIDADE SENHA_GESTAO)

faltam=()
for nome in "${nomes[@]}"; do
  [ -n "${!nome-}" ] || faltam+=("$nome")
done
if [ "${#faltam[@]}" -gt 0 ]; then
  echo "Segredos ausentes ou vazios no ambiente: ${faltam[*]}" >&2
  exit 2
fi

vazados=()
for nome in "${nomes[@]}"; do
  codigo=0
  # O padrão chega por `-f`, escrito pelo printf do próprio bash: o segredo não aparece no `ps`.
  grep -qF -f <(printf '%s\n' "${!nome}") -- "$log" || codigo=$?
  case "$codigo" in
    0) vazados+=("$nome") ;;
    1) ;;
    *)
      echo "Não consegui ler o log '$log'." >&2
      exit 2
      ;;
  esac
done

if [ "${#vazados[@]}" -gt 0 ]; then
  echo "Segredos encontrados no log: ${vazados[*]}" >&2
  exit 1
fi
echo "Nenhum segredo no log."
