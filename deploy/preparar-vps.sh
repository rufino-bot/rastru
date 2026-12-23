#!/usr/bin/env bash
# Prepara a VPS da HML, como root:  sudo bash preparar-vps.sh <ip-publico> <arquivo-de-chaves-publicas>
# Para Ubuntu 24.04 x86-64 com 3.500 MB de RAM ou mais. Pode ser rodado de novo sem estrago.
#
# O ARQUIVO DE CHAVES É A VERDADE: o authorized_keys do usuário `deploy` é SUBSTITUÍDO por ele, não acrescentado.
# Para revogar uma chave, tire-a do arquivo e rode o script de novo.
#
# Confere tudo antes de mudar qualquer coisa e fecha o SSH por último (sem senha e sem root). No fim confere o
# estado real da máquina, imprime a linha do segredo SSH_KNOWN_HOSTS e sai diferente de 0 se algo falhou.
# Carregado com `.`, só define as funções.
set -euo pipefail
# O que este script cria não pode nascer aberto à escrita: o sshd recusa o /run/sshd e as chaves assim.
umask 022

config_do_ssh=/etc/ssh/sshd_config.d/00-rastru.conf
chave_do_host=/etc/ssh/ssh_host_ed25519_key.pub
config_do_docker=/etc/docker/daemon.json
fstab=/etc/fstab

problemas=()
chaves=()
falhas=0

problema() { problemas+=("$1"); }

parar_se_houver_problema() {
  [ "${#problemas[@]}" -eq 0 ] && return 0
  echo "O preparo não começou. Nada foi alterado. O que está errado:" >&2
  printf '  - %s\n' "${problemas[@]}" >&2
  exit 1
}

ipv4_valido() {
  local parte='(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])'
  [[ $1 =~ ^($parte\.){3}$parte$ ]]
}

# Preenche `chaves`. Nunca mostra o conteúdo de uma linha: o arquivo pode ser uma chave privada.
conferir_chaves() {
  local arquivo="$1" linha numero=0
  if [ ! -f "$arquivo" ] || [ ! -r "$arquivo" ]; then
    problema "não consegui ler o arquivo de chaves públicas: $arquivo"
    return 0
  fi
  if grep -q 'PRIVATE KEY' "$arquivo"; then
    problema "o arquivo $arquivo é uma chave PRIVADA. Use o arquivo .pub, e não mande a privada para o servidor."
    return 0
  fi
  if ! command -v ssh-keygen >/dev/null 2>&1; then
    problema "ssh-keygen não encontrado (instale openssh-client)."
    return 0
  fi
  while IFS= read -r linha || [ -n "$linha" ]; do
    numero=$((numero + 1))
    linha="${linha%$'\r'}"
    [[ $linha =~ [^[:space:]] ]] || continue
    # A linha começa pelo tipo: o ssh-keygen também aceita linha de known_hosts, que o sshd ignoraria.
    if [[ $linha =~ ^(ssh-ed25519|ssh-rsa|ecdsa-sha2-[a-z0-9-]+|sk-[a-z0-9@.-]+)[[:space:]] ]] &&
      ssh-keygen -l -f - <<< "$linha" >/dev/null 2>&1; then
      chaves+=("$linha")
    else
      problema "a linha $numero de $arquivo não é uma chave pública do SSH."
    fi
  done < "$arquivo"
  if [ "${#chaves[@]}" -eq 0 ] && [ "${#problemas[@]}" -eq 0 ]; then
    problema "o arquivo $arquivo não tem nenhuma chave pública."
  fi
}

# As portas em que o SSH atende: a configuração, o ssh.socket e a conexão atual.
portas_do_ssh() {
  sshd -T 2>/dev/null | sed -n -e 's/^port \([0-9]*\)$/\1/p' -e 's/^listenaddress .*:\([0-9]*\)$/\1/p'
  if systemctl is-active --quiet ssh.socket 2>/dev/null; then
    systemctl show ssh.socket -p Listen --value | sed -n 's/.*:\([0-9]*\) (Stream)$/\1/p'
  fi
  if [ -n "${SSH_CONNECTION:-}" ]; then
    echo "${SSH_CONNECTION##* }"
  fi
}

# Verdadeiro se algum dos alvos é uma das palavras da lista.
lista_contem() {
  local lista=" $1 " alvo
  shift
  for alvo in "$@"; do
    [[ $lista != *" $alvo "* ]] || return 0
  done
  return 1
}

# Recebe a saída do `sshd -T`: o que nela barraria o login do deploy só com a chave.
conferir_diretivas_do_ssh() {
  local efetiva="$1" diretiva metodos arquivos
  grep -qx 'pubkeyauthentication yes' <<< "$efetiva" ||
    problema "o SSH está com o login por chave desligado (PubkeyAuthentication)."
  for diretiva in allowusers allowgroups denyusers denygroups; do
    if grep -q "^$diretiva " <<< "$efetiva"; then
      problema "o SSH tem '$diretiva', que pode barrar o usuário deploy. Tire a diretiva antes."
    fi
  done
  # Cada palavra é uma alternativa; dentro dela, os métodos separados por vírgula são exigidos juntos.
  metodos="$(sed -n 's/^authenticationmethods //p' <<< "$efetiva")"
  if [ -n "$metodos" ] && ! lista_contem "$metodos" any publickey; then
    problema "o SSH tem 'AuthenticationMethods $metodos', que a chave sozinha não satisfaz."
  fi
  arquivos="$(sed -n 's/^authorizedkeysfile //p' <<< "$efetiva")"
  if ! lista_contem "$arquivos" .ssh/authorized_keys %h/.ssh/authorized_keys; then
    problema "o AuthorizedKeysFile do SSH não inclui .ssh/authorized_keys, onde a chave do deploy é gravada."
  fi
}

conferir_ssh() {
  local efetiva porta
  if ! command -v sshd >/dev/null 2>&1; then
    problema "sshd não encontrado (instale openssh-server)."
    return 0
  fi
  [ -r "$chave_do_host" ] || problema "falta a chave do servidor, $chave_do_host."
  mkdir -p /run/sshd # o sshd -t e o -T a exigem, e com o ssh.socket ela pode ainda não existir
  if ! sshd -t; then
    problema "a configuração atual do SSH já não passa no sshd -t."
    return 0
  fi
  efetiva="$(sshd -T)"
  for porta in $(portas_do_ssh | sort -un); do
    [ "$porta" = 22 ] || problema "o SSH atende na porta $porta, e o firewall só liberaria a 22: você ficaria de fora."
  done
  conferir_diretivas_do_ssh "$efetiva"
}

conferir_maquina() {
  local arquitetura sistema memoria
  [ "$(id -u)" -eq 0 ] || problema "precisa rodar como root (sudo bash preparar-vps.sh ...)."
  arquitetura="$(uname -m)"
  [ "$arquitetura" = x86_64 ] || problema "a máquina é $arquitetura, e precisa ser x86_64."
  # shellcheck disable=SC1091
  sistema="$(. /etc/os-release && echo "${ID:-?} ${VERSION_ID:-?}")"
  [ "$sistema" = "ubuntu 24.04" ] || problema "o sistema é '$sistema', e precisa ser Ubuntu 24.04."
  memoria="$(awk '$1 == "MemTotal:" { print int($2 / 1024) }' /proc/meminfo)"
  [ "$memoria" -ge 3500 ] || problema "a máquina tem $memoria MB de RAM, e precisa de 3500 MB ou mais."
  [ -d /run/systemd/system ] || problema "a máquina não usa o systemd."
  [ "$(id -u)" -eq 0 ] && conferir_ssh
  return 0
}

passo() { echo "== $1"; }

# No EXIT, enquanto o preparo está em andamento.
ao_parar_no_meio() {
  echo "O preparo PAROU no meio (veja o erro acima). Corrija e rode de novo." >&2
  if [ -e "$config_do_ssh" ]; then
    echo "ATENÇÃO: o SSH já está fechado (sem senha e sem root). NÃO feche esta sessão sem antes testar, em outra" \
      "janela, o login do deploy. Para voltar atrás:  rm $config_do_ssh && systemctl try-reload-or-restart ssh" >&2
  else
    echo "O SSH não mudou: ele só muda no último passo." >&2
  fi
}

# Para o que falha enquanto a VPS nova ainda está se arrumando (o cloud-init segurando as travas do apt).
com_tentativas() {
  local tentativa
  for tentativa in 1 2 3 4 5; do
    "$@" && return 0
    [ "$tentativa" -lt 5 ] || break
    echo "  falhou (tentativa $tentativa de 5); aguardando $((tentativa * 15)) s" >&2
    sleep $((tentativa * 15))
  done
  return 1
}

# Termina uma instalação que ficou pela metade, sem perguntar nada.
consertar_dpkg() {
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a dpkg --force-confdef --force-confold --configure -a </dev/null
}

apt() {
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -y -o DPkg::Lock::Timeout=600 \
    -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@" </dev/null
}

instalar_pacotes() {
  passo "atualizar o sistema e instalar os pacotes"
  com_tentativas consertar_dpkg
  com_tentativas apt update
  apt upgrade
  apt install docker.io docker-compose-v2 ufw unattended-upgrades
}

# A prova da rotação: um contêiner criado agora recebe o padrão do daemon em uso, e não o do arquivo. A imagem
# é um tar vazio importado, sem baixar nada, e o contêiner nunca é iniciado.
rotacao_do_log_ativa() {
  local imagem=rastru-prova-do-log conteiner configuracao
  tar -cf - -T /dev/null | docker import - "$imagem" >/dev/null || return 1
  if ! conteiner="$(docker create "$imagem" /nada)"; then
    docker image rm "$imagem" >/dev/null || true
    return 1
  fi
  configuracao="$(docker inspect --format \
    '{{.HostConfig.LogConfig.Type}} {{index .HostConfig.LogConfig.Config "max-size"}} {{index .HostConfig.LogConfig.Config "max-file"}}' \
    "$conteiner")" || configuracao=""
  docker rm "$conteiner" >/dev/null || true
  docker image rm "$imagem" >/dev/null || true
  [ "$configuracao" = "json-file 10m 3" ]
}

configurar_docker() {
  local novo copia
  passo "limitar o log do Docker"
  novo="$(printf '{\n  "log-driver": "json-file",\n  "log-opts": { "max-size": "10m", "max-file": "3" }\n}')"
  mkdir -p /etc/docker
  systemctl enable --now docker
  if [ ! -f "$config_do_docker" ] || [ "$(cat "$config_do_docker")" != "$novo" ]; then
    if [ -f "$config_do_docker" ]; then
      copia="$config_do_docker.antes-do-rastru.$(date +%Y%m%d%H%M%S)"
      cp -p "$config_do_docker" "$copia"
      echo "AVISO: o $config_do_docker que existia foi substituído. A cópia está em $copia."
    fi
    printf '%s\n' "$novo" > "$config_do_docker"
  fi
  # O arquivo certo não basta: uma execução que morreu antes de reiniciar deixa o daemon com o padrão antigo.
  rotacao_do_log_ativa || systemctl restart docker
}

swapfile_ativo() { swapon --show=NAME --noheadings | grep -qx /swapfile; }

fstab_tem_o_swapfile() { grep -Eq '^[[:space:]]*/swapfile[[:space:]]+[^[:space:]]+[[:space:]]+swap[[:space:]]' "$fstab"; }

# O /swapfile ligado tem de voltar depois do reinício. O swap que o provedor montou vale como está.
swapfile_persistido() { ! swapfile_ativo || fstab_tem_o_swapfile; }

gravar_swapfile_no_fstab() {
  fstab_tem_o_swapfile || printf '\n/swapfile none swap sw 0 0\n' >> "$fstab"
}

criar_swap() {
  passo "swap"
  if swapfile_ativo; then
    echo "  o /swapfile já está ligado"
    gravar_swapfile_no_fstab
    return 0
  fi
  if [ -n "$(swapon --show --noheadings)" ]; then
    echo "  a máquina já tem swap"
    return 0
  fi
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  gravar_swapfile_no_fstab
}

criar_usuario() {
  local casa grupo
  passo "usuário deploy, chaves e /opt/rastru"
  id deploy >/dev/null 2>&1 || useradd --create-home --shell /bin/bash deploy
  # '*': não há senha que entre, e a conta não fica "trancada" para o login por chave.
  usermod --password '*' --shell /bin/bash --append --groups docker deploy
  casa="$(getent passwd deploy | cut -d: -f6)"
  grupo="$(id -gn deploy)"
  chmod go-w "$casa" # com a pasta aberta à escrita, o sshd recusa a chave (StrictModes)
  install -d -o deploy -g "$grupo" -m 700 "$casa/.ssh"
  printf '%s\n' "${chaves[@]}" > "$casa/.ssh/authorized_keys.novo"
  chown "deploy:$grupo" "$casa/.ssh/authorized_keys.novo"
  chmod 600 "$casa/.ssh/authorized_keys.novo"
  mv -f "$casa/.ssh/authorized_keys.novo" "$casa/.ssh/authorized_keys"
  install -d -o deploy -g "$grupo" -m 750 /opt/rastru
}

ligar_atualizacao_automatica() {
  passo "atualização automática de segurança"
  # O reinício é às 07:00 do relógio da máquina, que em UTC são 4 h de Brasília.
  timedatectl set-timezone Etc/UTC
  printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\n' \
    > /etc/apt/apt.conf.d/20auto-upgrades
  printf 'Unattended-Upgrade::Automatic-Reboot "true";\nUnattended-Upgrade::Automatic-Reboot-Time "07:00";\n' \
    > /etc/apt/apt.conf.d/52rastru
}

ligar_firewall() {
  local porta
  passo "firewall"
  # Porta publicada pelo Docker passa por fora do ufw. Quem protege a 1433 é ela não ter `ports` no Compose.
  ufw default deny incoming
  ufw default allow outgoing
  for porta in 22 80 443; do
    ufw allow "$porta/tcp"
  done
  ufw --force enable
}

# Por último: daqui em diante só entra quem tem a chave, e não como root. A sessão aberta continua.
fechar_o_ssh() {
  passo "fechar o SSH (sem senha e sem root)"
  # O 00- é necessário: no sshd vale o primeiro valor lido, e a imagem de nuvem costuma ligar a senha num 50-.
  printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' > "$config_do_ssh"
  chmod 644 "$config_do_ssh"
  mkdir -p /run/sshd
  if ! sshd -t; then
    rm -f "$config_do_ssh"
    echo "FALHOU: o sshd -t reprovou a configuração. O $config_do_ssh foi apagado e o SSH ficou como estava." >&2
    exit 1
  fi
  if systemctl is-active --quiet ssh.service; then
    systemctl reload ssh.service
  elif ! systemctl is-active --quiet ssh.socket; then
    systemctl enable --now ssh.service
  fi
  # Só com o ssh.socket ativo não há o que recarregar: o sshd que ele abrir já lê a configuração nova.
}

item() {
  local nome="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "  ok: $nome"
  else
    echo "  FALHOU: $nome"
    falhas=$((falhas + 1))
  fi
}

tem_linha() { grep -Eq -- "$2" <<< "$1"; }

como_deploy() { runuser -l deploy -c "$1"; }

conferir_resultado() {
  local ssh_efetivo firewall linha porta
  passo "conferir o que ficou"
  ssh_efetivo="$(sshd -T 2>/dev/null || true)"
  firewall="$(LC_ALL=C ufw status 2>/dev/null || true)"
  for linha in 'passwordauthentication no' 'kbdinteractiveauthentication no' 'permitrootlogin no' \
    'pubkeyauthentication yes'; do
    item "sshd: $linha" tem_linha "$ssh_efetivo" "^$linha\$"
  done
  item "ufw ativo" tem_linha "$firewall" '^Status: active$'
  for porta in 22 80 443; do
    item "ufw libera a $porta/tcp" tem_linha "$firewall" "^$porta/tcp +ALLOW"
  done
  item "swap ligado" tem_linha "$(swapon --show --noheadings)" .
  item "swap volta depois do reinício" swapfile_persistido
  item "docker compose, como deploy" como_deploy 'docker compose version'
  item "socket do Docker, como deploy" como_deploy 'docker info'
  item "log do Docker com rotação (json-file, 10m, 3 arquivos)" rotacao_do_log_ativa
  item "atualização automática ligada" tem_linha "$(apt-config dump)" '^APT::Periodic::Unattended-Upgrade "1";$'
  item "reinício automático ligado" tem_linha "$(apt-config dump)" '^Unattended-Upgrade::Automatic-Reboot "true";$'
  item "reinício automático às 07:00" tem_linha "$(apt-config dump)" \
    '^Unattended-Upgrade::Automatic-Reboot-Time "07:00";$'
  item "/opt/rastru é do deploy, modo 750" tem_linha "$(stat -c '%U %a' /opt/rastru)" '^deploy 750$'
}

principal() {
  if [ $# -ne 2 ]; then
    echo "Uso: sudo bash preparar-vps.sh <ip-publico> <arquivo-de-chaves-publicas>" >&2
    exit 2
  fi
  local ip="$1" arquivo="$2"

  ipv4_valido "$ip" || problema "'$ip' não é um endereço IPv4."
  conferir_chaves "$arquivo"
  parar_se_houver_problema
  conferir_maquina
  parar_se_houver_problema

  trap ao_parar_no_meio EXIT
  instalar_pacotes
  configurar_docker
  criar_swap
  criar_usuario
  ligar_atualizacao_automatica
  ligar_firewall
  fechar_o_ssh
  conferir_resultado
  trap - EXIT

  echo
  echo "Valor do segredo SSH_KNOWN_HOSTS (a linha abaixo, inteira):"
  awk -v ip="$ip" '{ print ip, $1, $2 }' "$chave_do_host"
  echo
  echo "NÃO FECHE esta sessão de root ainda. Em OUTRA janela, teste:  ssh deploy@$ip"
  echo "Depois do preparo, root só entra pelo console do provedor."
  echo "Se o ssh deploy@$ip NÃO entrar, volte atrás nesta sessão aberta, de um destes jeitos:"
  echo "  - rm $config_do_ssh && systemctl try-reload-or-restart ssh   (o SSH volta a aceitar o que aceitava antes)"
  echo "  - rode este preparo de novo com o arquivo da chave certa"
  if [ "$falhas" -ne 0 ]; then
    echo "O preparo terminou com $falhas item(ns) FALHOU. Corrija antes de fechar a sessão." >&2
    exit 1
  fi
  echo "Preparo concluído."
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  principal "$@"
fi
