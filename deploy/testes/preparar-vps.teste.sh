#!/usr/bin/env bash
# Testes de preparar-vps.sh: só as recusas de entrada. O script inteiro só roda numa máquina descartável, com systemd.
# Ele NUNCA roda como root aqui: como root, o teste troca para o usuário nobody. Assim, mesmo com uma checagem
# quebrada, o kernel não deixa mexer no SSH, no Docker nem nos usuários desta máquina.
# shellcheck disable=SC2154  # `tmp` vem do `caso`
set -u

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(cd "$aqui/.." && pwd)"
# shellcheck source=comum.sh
. "$aqui/comum.sh"

config_do_ssh=/etc/ssh/sshd_config.d/00-rastru.conf

# Roda o preparo sem privilégio e deixa a saída (as duas juntas) em $saida e o código em $codigo.
preparar() {
  local sem_privilegio=()
  if [ "$(id -u)" -eq 0 ]; then
    command -v setpriv >/dev/null || falhar "sem setpriv: o teste não roda o preparar-vps.sh como root"
    sem_privilegio=(setpriv --reuid=65534 --regid=65534 --clear-groups)
  fi
  # A cópia existe porque o nobody pode não alcançar a pasta do repositório.
  cp "$deploy/preparar-vps.sh" "$tmp/preparar-vps.sh"
  chmod 755 "$tmp"
  chmod -R a+rX "$tmp"
  codigo=0
  saida="$(cd "$tmp" && "${sem_privilegio[@]}" bash "$tmp/preparar-vps.sh" "$@" 2>&1)" || codigo=$?
}

estado_do_sistema() {
  [ -e "$config_do_ssh" ] && echo "config"
  id deploy >/dev/null 2>&1 && echo "usuario"
  return 0
}

gerar_chave() { ssh-keygen -q -t ed25519 -N '' -C teste -f "$tmp/chave"; }

# Recusa: sai diferente de 0, diz o motivo, para antes das checagens de máquina e não cria nada.
recusa() {
  local motivo="$1" antes
  shift
  antes="$(estado_do_sistema)"
  preparar "$@"
  [ "$codigo" -ne 0 ] || falhar "saiu 0 ($motivo)"
  [[ $saida == *"$motivo"* ]] || falhar "não disse '$motivo': $saida"
  [[ $saida != *"como root"* ]] || falhar "chegou às checagens de máquina: $saida"
  [ "$(estado_do_sistema)" = "$antes" ] || falhar "criou o $config_do_ssh ou o usuário deploy"
}

chave_invalida() {
  gerar_chave
  : > "$tmp/chaves"
  recusa "nenhuma chave" 203.0.113.7 "$tmp/chaves"
  printf '\n  \n' > "$tmp/chaves"
  recusa "nenhuma chave" 203.0.113.7 "$tmp/chaves"
  echo "um texto qualquer" > "$tmp/chaves"
  recusa "linha 1" 203.0.113.7 "$tmp/chaves"
  recusa "chave PRIVADA" 203.0.113.7 "$tmp/chave"
  [[ $saida != *"$(sed -n 2p "$tmp/chave")"* ]] || falhar "a saída mostra a chave privada"
  # O ssh-keygen -l aceita o arquivo inteiro se uma linha prestar, e aceita linha de known_hosts.
  { cat "$tmp/chave.pub"; echo "lixo"; } > "$tmp/chaves"
  recusa "linha 2" 203.0.113.7 "$tmp/chaves"
  { printf 'servidor '; cat "$tmp/chave.pub"; } > "$tmp/chaves"
  recusa "linha 1" 203.0.113.7 "$tmp/chaves"
  echo "ssh-ed25519 AAAAcortada" > "$tmp/chaves"
  recusa "linha 1" 203.0.113.7 "$tmp/chaves"
  recusa "não consegui ler" 203.0.113.7 "$tmp/nao-existe"
}

ip_invalido() {
  local ip
  gerar_chave
  for ip in '' abc 1.2.3 256.1.1.1 1.2.3.4.5 01.2.3.4 '::1' '1.2.3.4 ' hml.rastru.app.br; do
    recusa "IPv4" "$ip" "$tmp/chave.pub"
  done
  recusa "Uso:" 203.0.113.7
}

# O controle das recusas: entrada boa passa e para só nas checagens de máquina. Chave vinda do Windows (CRLF) e
# arquivo sem quebra de linha no fim também valem.
entrada_boa() {
  gerar_chave
  printf '%s\r\n\r\n%s' "$(cat "$tmp/chave.pub")" "$(cat "$tmp/chave.pub")" > "$tmp/chaves"
  preparar 127.0.0.1 "$tmp/chaves"
  [ "$codigo" -ne 0 ] || falhar "saiu 0 sem root"
  [[ $saida == *"como root"* ]] || falhar "não chegou à checagem de root: $saida"
  [[ $saida != *IPv4* && $saida != *"linha "* ]] || falhar "recusou a entrada boa: $saida"
}

caso "chave invalida para antes de tocar no sistema" chave_invalida
caso "ip invalido ou argumento faltando e recusado" ip_invalido
caso "entrada boa chega as checagens de maquina" entrada_boa
terminar
