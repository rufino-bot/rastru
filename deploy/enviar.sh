#!/usr/bin/env bash
# Leva o deploy à VPS por SSH e roda o publicar.sh lá:  bash enviar.sh <usuario@host> <dir-dos-segredos> [--recriar]
# Ambiente: RASTRU_IMAGEM, RASTRU_DOMINIO_HML, RASTRU_SSH_CHAVE e RASTRU_SSH_KNOWN_HOSTS (os dois últimos são
# caminhos de arquivo). A chave do servidor é a fixada no known_hosts, sem perguntar nem aprender outra.
# Os arquivos vão num tar pelo stdin do ssh: o segredo nunca passa por argumento de comando, nem aqui nem lá.
# Sai com o código do publicar.sh (ou 255, se o próprio SSH falhar).
set -euo pipefail
# Sem isto, as faixas das expressões abaixo dependeriam do idioma da máquina.
export LC_ALL=C

uso() {
  echo "Uso: enviar.sh <usuario@host> <dir-dos-segredos> [--recriar]" >&2
  exit 2
}

falhar() {
  echo "FALHOU: $1" >&2
  exit 1
}

{ [ $# -eq 2 ] || [ $# -eq 3 ]; } || uso
destino="$1"
segredos="$2"
opcao="${3-}"
[ -z "$opcao" ] || [ "$opcao" = --recriar ] || uso

[[ $destino =~ ^[a-z_][a-z0-9_-]*@[A-Za-z0-9][A-Za-z0-9.-]*$ ]] || falhar "o destino tem de ser usuario@host."
: "${RASTRU_IMAGEM:?defina RASTRU_IMAGEM}" "${RASTRU_DOMINIO_HML:?defina RASTRU_DOMINIO_HML}"
: "${RASTRU_SSH_CHAVE:?defina RASTRU_SSH_CHAVE}" "${RASTRU_SSH_KNOWN_HOSTS:?defina RASTRU_SSH_KNOWN_HOSTS}"
# Os dois entram no comando que o shell da VPS interpreta.
[[ $RASTRU_IMAGEM =~ ^[a-z0-9./:_-]+$ ]] || falhar "RASTRU_IMAGEM tem caractere não permitido."
[[ $RASTRU_DOMINIO_HML =~ ^[a-z0-9.-]+$ ]] || falhar "RASTRU_DOMINIO_HML tem caractere não permitido."
[ -f "$RASTRU_SSH_CHAVE" ] || falhar "o arquivo de RASTRU_SSH_CHAVE não existe."
[ -f "$RASTRU_SSH_KNOWN_HOSTS" ] || falhar "o arquivo de RASTRU_SSH_KNOWN_HOSTS não existe."
for arquivo in sqlserver.env hml.env banco-hml.env; do
  [ -f "$segredos/$arquivo" ] || falhar "falta o $arquivo na pasta dos segredos."
done

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# O umask fecha a pasta dos segredos e o que o tar escreve: só o usuário do deploy lê. O `</dev/null` é para
# o publicar.sh não ler o resto do tar.
remoto="set -eu; umask 077; mkdir -p /opt/rastru/segredos; tar -xf - -C /opt/rastru; cd /opt/rastru"
remoto+="; RASTRU_IMAGEM='$RASTRU_IMAGEM' RASTRU_DOMINIO_HML='$RASTRU_DOMINIO_HML' bash publicar.sh $opcao </dev/null"

tar -cf - --owner=0 --group=0 \
  --transform='s,^\(sqlserver\|hml\|banco-hml\)\.env$,segredos/&,' \
  -C "$aqui" compose.yaml Caddyfile publicar.sh \
  -C "$(cd "$segredos" && pwd)" sqlserver.env hml.env banco-hml.env |
  ssh -i "$RASTRU_SSH_CHAVE" \
    -o BatchMode=yes \
    -o IdentitiesOnly=yes \
    -o StrictHostKeyChecking=yes \
    -o "UserKnownHostsFile=$RASTRU_SSH_KNOWN_HOSTS" \
    -o ServerAliveInterval=30 \
    "$destino" "$remoto"
