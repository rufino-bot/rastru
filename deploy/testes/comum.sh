# shellcheck shell=bash
# O pouco que os *.teste.sh dividem: `caso "nome" funcao` roda a função num subshell com `set -e` e num
# diretório temporário próprio ($tmp); `falhar` explica por que o caso caiu; `terminar` devolve o resultado.
# Uma asserção negada é escrita com `if ...; then falhar; fi`: o `set -e` ignora um comando começado por `!`.

falhas=0

falhar() {
  echo "  $1" >&2
  exit 1
}

caso() {
  local nome="$1" funcao="$2" tmp resultado
  tmp="$(mktemp -d)"
  ( set -euo pipefail; "$funcao" )
  resultado=$?
  rm -rf "$tmp"
  if [ "$resultado" -eq 0 ]; then
    echo "ok: $nome"
  else
    echo "FALHOU: $nome" >&2
    falhas=$((falhas + 1))
  fi
}

terminar() { [ "$falhas" -eq 0 ]; }
