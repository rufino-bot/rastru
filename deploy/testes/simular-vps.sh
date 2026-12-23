#!/usr/bin/env bash
# A VPS simulada do CI (job `vps`): prepara ESTA máquina como se fosse a VPS e faz nela um deploy inteiro, por
# SSH em 127.0.0.1:  bash deploy/testes/simular-vps.sh <tar-da-imagem rastru:simulada>
# O tar recebido é APAGADO depois do `docker load`, para sobrar disco.
# ELE DESMONTA A MÁQUINA EM QUE RODA (usuários, SSH, firewall, swap, Docker). Só roda no GitHub Actions, numa
# máquina descartável, ou com RASTRU_SIMULAR_VPS=sim. Espera um Ubuntu 24.04 com systemd, sudo sem senha,
# openssh-server ligado, sem Docker e sem swap.
# Um caso por linha `ok:`, parando no primeiro que falhar. O último procura os segredos na saída inteira dos
# outros, e por isso eles rodam num bash à parte, atrás de um tee.
set -euo pipefail

if [ "${GITHUB_ACTIONS-}" != true ] && [ "${RASTRU_SIMULAR_VPS-}" != sim ]; then
  echo "RECUSADO: este script desmonta a máquina em que roda. Ele só roda no GitHub Actions (GITHUB_ACTIONS=true)" \
    "ou, numa máquina descartável, com RASTRU_SIMULAR_VPS=sim." >&2
  exit 1
fi

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(cd "$aqui/.." && pwd)"
ip=127.0.0.1
dominio=hml.localhost
url="https://$dominio"

caso_atual="preparação"
caso() {
  caso_atual="$1"
  echo "== $caso_atual"
}
passou() { echo "ok: $caso_atual"; }
falhar() {
  echo "  $1" >&2
  exit 1
}
ao_sair() {
  local codigo=$?
  [ "$codigo" -eq 0 ] || echo "FALHOU: $caso_atual" >&2
}

enviar() { bash "$deploy/enviar.sh" "deploy@$ip" "$@"; }

verificar() { RASTRU_VERSAO_ESPERADA=simulada bash "$deploy/verificar.sh" "$url"; }

# Chamada à API com os cabeçalhos num arquivo (o token não vai em argumento). Deixa o corpo em $t/corpo e
# escreve o status.
api() {
  local metodo="$1" caminho="$2" corpo="${3-}"
  curl -sS --max-time 30 -o "$t/corpo" -w '%{http_code}' -X "$metodo" -H "@$t/cabecalhos" \
    ${corpo:+--data-binary "@$corpo"} "$url/api$caminho"
}

# Login de admin com a senha gerada, que vai por arquivo.
entrar() {
  local senha status token
  senha="$(sed -n 's/^SENHA_ADMIN=//p' "$t/segredos.env")"
  printf '{"nomeUsuario":"admin","senha":"%s"}' "$senha" > "$t/login.json"
  printf 'Content-Type: application/json\n' > "$t/cabecalhos"
  status="$(api POST /auth/login "$t/login.json")"
  [ "$status" = 200 ] || falhar "o login de admin respondeu $status"
  token="$(sed -n 's/.*"accessToken":"\([^"]*\)".*/\1/p' "$t/corpo")"
  [ -n "$token" ] || falhar "o login não devolveu accessToken"
  printf 'Authorization: Bearer %s\n' "$token" >> "$t/cabecalhos"
}

tem_o_setor() {
  local status
  entrar
  status="$(api GET /setores)"
  [ "$status" = 200 ] || falhar "GET /api/setores respondeu $status"
  grep -qF '"nome":"Setor da simulacao"' "$t/corpo"
}

conteiner_da_api() { sudo docker inspect --format '{{.Id}} {{.Config.Image}} {{.State.Status}}' rastru-deploy-api-hml-1; }

# O retrato do que há em /opt/rastru: o inode e o ctime mudam quando o tar regrava um arquivo.
retrato() { sudo find /opt/rastru -printf '%p %y %m %s %i %C@\n' | sort; }

# O swap de uma VPS nova é o preparo quem cria: /swapfile ligado, de 2 GB, com uma linha no fstab.
conferir_o_swap() {
  local tamanho linhas
  swapon --show=NAME --noheadings | grep -qx /swapfile || falhar "o /swapfile não está ligado"
  tamanho="$(stat -c %s /swapfile)"
  [ "$tamanho" -eq $((2 * 1024 * 1024 * 1024)) ] || falhar "o /swapfile tem $tamanho bytes, e não 2 GB"
  linhas="$(grep -cE '^[[:space:]]*/swapfile[[:space:]]' /etc/fstab || true)"
  [ "$linhas" -eq 1 ] || falhar "o fstab tem $linhas linhas do /swapfile, e não 1"
}

# Um deploy que tem de falhar no passo dado, sem tirar do ar o que estava. $1 é o passo; o resto, o comando.
deploy_que_quebra() {
  local passo="$1" antes
  shift
  antes="$(conteiner_da_api)"
  if "$@" > "$t/falha.log" 2>&1; then
    cat "$t/falha.log"
    falhar "o deploy quebrado saiu 0"
  fi
  cat "$t/falha.log"
  grep -qF "FALHOU no passo: $passo" "$t/falha.log" || falhar "não falhou no passo '$passo'"
  [ "$(conteiner_da_api)" = "$antes" ] || falhar "o contêiner da API mudou"
  verificar
  tem_o_setor || falhar "o Setor sumiu"
  sudo grep -qx 'RASTRU_IMAGEM=rastru:simulada-2' /opt/rastru/.env || falhar "o .env não nomeia a imagem anterior"
}

casos() {
  local imagem_tar="$1" opcoes saida antes status outra
  t="$2"
  trap ao_sair EXIT

  caso "o preparo roda duas vezes"
  ssh-keygen -q -t ed25519 -N '' -C simulacao -f "$t/chave"
  [ -z "$(swapon --show --noheadings)" ] || falhar "já há swap antes do preparo, e a criação não seria exercitada"
  sudo bash "$deploy/preparar-vps.sh" "$ip" "$t/chave.pub"
  conferir_o_swap
  sudo bash "$deploy/preparar-vps.sh" "$ip" "$t/chave.pub" | tee "$t/preparo.log"
  conferir_o_swap
  grep "^${ip//./\\.} ssh-ed25519 " "$t/preparo.log" > "$t/known_hosts" || falhar "o preparo não imprimiu a linha do known_hosts"
  passou

  caso "root nao entra nem com chave valida"
  sudo install -d -m 700 /root/.ssh
  sudo tee -a /root/.ssh/authorized_keys < "$t/chave.pub" >/dev/null
  opcoes=(-i "$t/chave" -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes
    -o "UserKnownHostsFile=$t/known_hosts")
  # O controle: a mesma chave entra como deploy.
  ssh "${opcoes[@]}" "deploy@$ip" true || falhar "o deploy não entrou com a chave"
  if saida="$(ssh "${opcoes[@]}" "root@$ip" true 2>&1)"; then falhar "o root entrou"; fi
  echo "  $saida"
  [[ $saida == *"Permission denied (publickey)"* ]] || falhar "o root não foi recusado pelo servidor"
  # A recusa lista o que o servidor oferece: só a chave.
  if saida="$(ssh "${opcoes[@]}" -o PreferredAuthentications=password "deploy@$ip" true 2>&1)"; then
    falhar "entrou pedindo senha"
  fi
  echo "  $saida"
  [[ $saida == *"Permission denied (publickey)."* ]] || falhar "o servidor oferece mais que a chave"
  passou

  caso "o primeiro deploy passa na verificacao"
  # Alguns runners do GitHub rodam um proxy de saída próprio (egress-outbound-proxy, ver
  # actions/runner-images#15496) que ocupa a 443 noutro endereço de loopback, e publicar em 0.0.0.0:443 falha.
  # Aqui a 443 vai só em 127.0.0.1; a 80 segue em 0.0.0.0. Na VPS vale o padrão do compose.yaml.
  # O compose roda na sessão SSH do deploy, e o enviar.sh não repassa a variável: o pam_env a lê deste arquivo.
  echo 'RASTRU_PORTA_HTTPS=127.0.0.1:443' | sudo tee -a /etc/environment >/dev/null
  # shellcheck disable=SC2016  # a variável é a da sessão remota
  saida="$(ssh "${opcoes[@]}" "deploy@$ip" 'printf %s "$RASTRU_PORTA_HTTPS"')"
  [ "$saida" = 127.0.0.1:443 ] || falhar "a RASTRU_PORTA_HTTPS do /etc/environment não chegou à sessão SSH: '$saida'"
  sudo docker load -i "$imagem_tar"
  rm -f "$imagem_tar"
  df -h /
  bash "$deploy/gerar-segredos.sh" "$t/segredos.env"
  # Sem GITHUB_ACTIONS, o montar-segredos.sh não escreve o ::add-mask::, que repete os valores na saída que o
  # último caso confere.
  (
    set -a
    # shellcheck source=/dev/null
    . "$t/segredos.env"
    env -u GITHUB_ACTIONS bash "$deploy/montar-segredos.sh" "$t/env"
  )
  export RASTRU_IMAGEM=rastru:simulada RASTRU_DOMINIO_HML="$dominio"
  export RASTRU_SSH_CHAVE="$t/chave" RASTRU_SSH_KNOWN_HOSTS="$t/known_hosts"
  enviar "$t/env"
  saida="$(sudo docker port rastru-deploy-caddy-1 443/tcp)"
  [ "$saida" = 127.0.0.1:443 ] || falhar "a 443 do Caddy foi publicada em '$saida'"
  # A CA local do Caddy, como no subir-local.sh.
  for _ in $(seq 1 30); do
    # shellcheck disable=SC2024  # o arquivo é deste usuário: só o docker exec precisa de root
    if sudo docker exec rastru-deploy-caddy-1 cat /data/caddy/pki/authorities/local/root.crt > "$t/caddy.crt" 2>/dev/null &&
      [ -s "$t/caddy.crt" ]; then
      break
    fi
    sleep 2
  done
  [ -s "$t/caddy.crt" ] || falhar "a CA local do Caddy não apareceu em 60 s"
  export CURL_CA_BUNDLE="$t/caddy.crt" NO_PROXY="$dominio,localhost,127.0.0.1" no_proxy="$dominio,localhost,127.0.0.1"
  verificar
  passou

  caso "host desconhecido e recusado"
  ssh-keygen -q -t ed25519 -N '' -C outra -f "$t/outra"
  outra="$(cut -d' ' -f1,2 "$t/outra.pub")"
  printf '%s %s\n' "$ip" "$outra" > "$t/known_hosts_errado"
  antes="$(retrato)"
  if RASTRU_SSH_KNOWN_HOSTS="$t/known_hosts_errado" enviar "$t/env" > "$t/falha.log" 2>&1; then
    cat "$t/falha.log"
    falhar "o enviar.sh aceitou um servidor com outra chave"
  fi
  cat "$t/falha.log"
  grep -qF "Host key verification failed" "$t/falha.log" || falhar "falhou por outro motivo"
  [ "$(retrato)" = "$antes" ] || falhar "algo mudou em /opt/rastru"
  passou

  caso "os dados sobrevivem"
  entrar
  printf '{"nome":"Setor da simulacao"}' > "$t/setor.json"
  status="$(api POST /setores "$t/setor.json")"
  [ "$status" = 201 ] || falhar "POST /api/setores respondeu $status"
  antes="$(conteiner_da_api)"
  # Como num deploy de verdade, a imagem tem outro nome, e o contêiner da API é recriado.
  sudo docker tag rastru:simulada rastru:simulada-2
  export RASTRU_IMAGEM=rastru:simulada-2
  enviar "$t/env"
  [ "$(conteiner_da_api)" != "$antes" ] || falhar "o contêiner da API não foi recriado"
  verificar
  tem_o_setor || falhar "o Setor sumiu no deploy"
  passou

  caso "deploy quebrado nao derruba o que esta no ar"
  RASTRU_IMAGEM=rastru:nao-existe deploy_que_quebra "baixar as imagens" enviar "$t/env"
  cp -r "$t/env" "$t/env-errado"
  sed -i 's/^\(Banco__ConexaoAdministrativa=.*;Password=\)[^;]*;/\1SenhaErrada-123456;/' "$t/env-errado/banco-hml.env"
  if cmp -s "$t/env/banco-hml.env" "$t/env-errado/banco-hml.env"; then falhar "a senha não foi trocada"; fi
  # Aqui a imagem é outra e válida: só o banco a impede de ir ao ar.
  sudo docker tag rastru:simulada rastru:simulada-3
  RASTRU_IMAGEM=rastru:simulada-3 deploy_que_quebra "preparar o banco" enviar "$t/env-errado"
  passou

  caso "recriar zera"
  enviar "$t/env" --recriar
  verificar
  if tem_o_setor; then falhar "o Setor continua lá depois do --recriar"; fi
  status="$(api GET "/pedidos?busca=PED-1041")"
  [ "$status" = 200 ] || falhar "GET /api/pedidos respondeu $status"
  grep -qF '"numero":"PED-1041"' "$t/corpo" || falhar "o PED-1041 da vitrine não está no banco recriado"
  passou
}

if [ "${1-}" = --casos ]; then
  casos "$2" "$3"
  exit 0
fi

if [ $# -ne 1 ] || [ ! -f "$1" ]; then
  echo "Uso: simular-vps.sh <tar-da-imagem>" >&2
  exit 2
fi
trabalho="$(mktemp -d)"
log="$trabalho/saida.log"
bash "$aqui/simular-vps.sh" --casos "$1" "$trabalho" 2>&1 | tee "$log"

caso_atual="nenhum segredo na saida"
echo "== $caso_atual"
trap ao_sair EXIT
grep -q '^Publicado: ' "$log" || falhar "o log não tem a saída dos casos"
codigo=0
(
  set -a
  # shellcheck source=/dev/null
  . "$trabalho/segredos.env"
  bash "$deploy/procurar-segredos.sh" "$log"
) || codigo=$?
case "$codigo" in
  0) passou ;;
  1) falhar "há segredo na saída (os nomes estão acima)" ;;
  *) falhar "não deu para procurar os segredos na saída (o motivo está acima)" ;;
esac
