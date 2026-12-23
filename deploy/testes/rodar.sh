#!/usr/bin/env bash
# Os testes dos scripts de deploy: bash deploy/testes/rodar.sh
# Passa o shellcheck em deploy/ e roda cada *.teste.sh desta pasta. Sai diferente de 0 se algo falhar.
set -euo pipefail

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
falhas=0

if command -v shellcheck >/dev/null 2>&1; then
  if shellcheck -S warning "$aqui"/../*.sh "$aqui"/*.sh; then
    echo "ok: shellcheck"
  else
    echo "FALHOU: shellcheck" >&2
    falhas=1
  fi
elif [ "${CI:-}" = "true" ]; then
  echo "FALHOU: shellcheck não encontrado no CI." >&2
  falhas=1
else
  echo "AVISO: shellcheck não encontrado; a verificação estática foi pulada." >&2
fi

for teste in "$aqui"/*.teste.sh; do
  echo "== ${teste##*/}"
  bash "$teste" || falhas=1
done

if [ "$falhas" -ne 0 ]; then
  echo "Há testes falhando." >&2
  exit 1
fi
echo "Todos os testes passaram."
