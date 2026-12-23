#!/usr/bin/env bash
# Testes de enviar.sh sem servidor: um `ssh` de mentira no PATH guarda o argv e o stdin e sai com o código
# pedido. O envio de verdade, por SSH, é o do simular-vps.sh. No fim, a trava do próprio simular-vps.sh.
# shellcheck disable=SC2154  # `tmp` vem do `caso`
set -u

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(cd "$aqui/.." && pwd)"
# shellcheck source=comum.sh
. "$aqui/comum.sh"

segredo_de_teste='SegredoQueNaoPodeVazar-123'

# Monta o ambiente do caso: o ssh falso, a pasta dos três .env, a chave e o known_hosts.
preparar_caso() {
  local nome
  mkdir -p "$tmp/bin" "$tmp/segredos"
  cat > "$tmp/bin/ssh" <<'FALSO'
#!/bin/sh
printf '%s\n' "$@" > "$FALSO_DIR/argv"
cat > "$FALSO_DIR/stdin"
exit "${FALSO_CODIGO:-0}"
FALSO
  chmod +x "$tmp/bin/ssh"
  for nome in sqlserver hml banco-hml; do
    printf 'SEGREDO=%s\n' "$segredo_de_teste" > "$tmp/segredos/$nome.env"
  done
  : > "$tmp/chave"
  : > "$tmp/known_hosts"
  export FALSO_DIR="$tmp" PATH="$tmp/bin:$PATH"
  export RASTRU_IMAGEM=ghcr.io/rufino-bot/rastru:0123abc RASTRU_DOMINIO_HML=hml.rastru.app.br
  export RASTRU_SSH_CHAVE="$tmp/chave" RASTRU_SSH_KNOWN_HOSTS="$tmp/known_hosts"
}

enviar() {
  codigo=0
  saida="$(bash "$deploy/enviar.sh" "$@" 2>&1)" || codigo=$?
}

recusa() {
  local motivo="$1"
  shift
  enviar "$@"
  [ "$codigo" -ne 0 ] || falhar "saiu 0 ($motivo)"
  [[ $saida == *"$motivo"* ]] || falhar "não disse '$motivo': $saida"
  [ ! -e "$tmp/argv" ] || falhar "chamou o ssh ($motivo)"
}

recusa_antes_do_ssh() {
  local ruim
  preparar_caso
  recusa "Uso:" deploy@servidor
  recusa "Uso:" deploy@servidor "$tmp/segredos" --outra
  recusa "Uso:" deploy@servidor "$tmp/segredos" --recriar mais
  for ruim in '-oProxyCommand=x' 'servidor' 'deploy@servidor;id' 'deploy@-x'; do
    recusa "usuario@host" "$ruim" "$tmp/segredos"
  done
  for ruim in 'Rastru:1' 'rastru:1;id' "rastru:'1'" 'rastru:1 2' $'rastru\nid'; do
    RASTRU_IMAGEM="$ruim" recusa "RASTRU_IMAGEM" deploy@servidor "$tmp/segredos"
  done
  # shellcheck disable=SC2016  # o $(id) tem de chegar literal
  for ruim in 'HML.example' 'a b' 'a;id' 'a$(id)' 'a/b'; do
    RASTRU_DOMINIO_HML="$ruim" recusa "RASTRU_DOMINIO_HML" deploy@servidor "$tmp/segredos"
  done
  RASTRU_IMAGEM='' recusa "RASTRU_IMAGEM" deploy@servidor "$tmp/segredos"
  RASTRU_SSH_CHAVE="$tmp/nao-existe" recusa "RASTRU_SSH_CHAVE" deploy@servidor "$tmp/segredos"
  RASTRU_SSH_KNOWN_HOSTS="$tmp/nao-existe" recusa "RASTRU_SSH_KNOWN_HOSTS" deploy@servidor "$tmp/segredos"
  rm "$tmp/segredos/hml.env"
  recusa "hml.env" deploy@servidor "$tmp/segredos"
}

envio() {
  local opcao lista
  preparar_caso
  enviar deploy@servidor "$tmp/segredos" --recriar
  [ "$codigo" -eq 0 ] || falhar "saiu $codigo: $saida"
  if grep -qF "$segredo_de_teste" "$tmp/argv"; then falhar "o segredo foi no argumento do ssh"; fi
  [[ $saida != *"$segredo_de_teste"* ]] || falhar "o segredo apareceu na saída"
  for opcao in BatchMode=yes IdentitiesOnly=yes StrictHostKeyChecking=yes "UserKnownHostsFile=$tmp/known_hosts" \
    ServerAliveInterval=30 "$tmp/chave" deploy@servidor; do
    grep -qxF -- "$opcao" "$tmp/argv" || falhar "faltou '$opcao' no argv do ssh"
  done
  grep -qF "umask 077" "$tmp/argv" || falhar "o comando remoto não fecha o umask"
  grep -qF "RASTRU_IMAGEM='ghcr.io/rufino-bot/rastru:0123abc'" "$tmp/argv" || falhar "a imagem não foi no comando"
  grep -qF "RASTRU_DOMINIO_HML='hml.rastru.app.br'" "$tmp/argv" || falhar "o domínio não foi no comando"
  grep -qF "publicar.sh --recriar" "$tmp/argv" || falhar "o --recriar não chegou ao publicar.sh"
  lista="$(tar -tf "$tmp/stdin" | sort | tr '\n' ' ')"
  [ "$lista" = "Caddyfile compose.yaml publicar.sh segredos/banco-hml.env segredos/hml.env segredos/sqlserver.env " ] ||
    falhar "o tar leva: $lista"
  enviar deploy@servidor "$tmp/segredos"
  if grep -qF -- "--recriar" "$tmp/argv"; then falhar "mandou --recriar sem pedir"; fi
}

codigo_de_saida() {
  preparar_caso
  FALSO_CODIGO=7 enviar deploy@servidor "$tmp/segredos"
  [ "$codigo" -eq 7 ] || falhar "o ssh saiu 7 e o enviar.sh saiu $codigo"
}

# Fora do CI o simular-vps.sh não pode começar: ele desmonta a máquina em que roda. Roda sem argumento e, se
# o teste for root, como nobody: nem com a trava quebrada há o que ele consiga fazer.
simulacao_so_no_ci() {
  local sem_privilegio=()
  if [ "$(id -u)" -eq 0 ]; then
    command -v setpriv >/dev/null || falhar "sem setpriv: o teste não roda o simular-vps.sh como root"
    sem_privilegio=(setpriv --reuid=65534 --regid=65534 --clear-groups)
  fi
  cp "$aqui/simular-vps.sh" "$tmp/simular-vps.sh"
  chmod 755 "$tmp"
  chmod -R a+rX "$tmp"
  codigo=0
  saida="$(cd "$tmp" && env -u GITHUB_ACTIONS -u RASTRU_SIMULAR_VPS "${sem_privilegio[@]}" bash "$tmp/simular-vps.sh" 2>&1)" ||
    codigo=$?
  [ "$codigo" -ne 0 ] || falhar "saiu 0 fora do CI"
  [[ $saida == *GITHUB_ACTIONS* ]] || falhar "não recusou pela trava: $saida"
}

caso "imagem, dominio ou argumento ruim e recusado antes do ssh" recusa_antes_do_ssh
caso "o segredo vai pelo stdin, e nao pelo argumento" envio
caso "o codigo de saida do ssh e devolvido" codigo_de_saida
caso "a simulacao da VPS so roda no CI" simulacao_so_no_ci
terminar
