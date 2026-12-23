#!/usr/bin/env bash
# Sobe o Rastru do zero na máquina local, com segredos aleatórios, e roda a verificação. Os segredos, o
# deploy e a verificação são os mesmos scripts da VPS (gerar-segredos.sh, montar-segredos.sh, publicar.sh e
# verificar.sh).
#   bash deploy/subir-local.sh              sobe e verifica
# A 443 é publicada só em 127.0.0.1; RASTRU_PORTA_HTTPS=443 publica em todos os endereços.
#   bash deploy/subir-local.sh --derrubar   derruba tudo, apaga os volumes, deploy/local/ e deploy/.env
#   bash deploy/subir-local.sh --logs       mostra os logs dos serviços que ficam de pé (o banco-hml é `run --rm`: a saída dele está no log do passo "preparar o banco", do publicar.sh)
set -euo pipefail

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
raiz="$(cd "$aqui/.." && pwd)"
local_dir="$aqui/local"
compose=(docker compose -f "$aqui/compose.yaml")

# RASTRU_IMAGEM passada pelo ambiente vale como está (nada é construído); sem ela, sempre se constrói.
imagem_do_ambiente="${RASTRU_IMAGEM:-}"
export RASTRU_IMAGEM="${RASTRU_IMAGEM:-rastru:local}"
export RASTRU_DOMINIO_HML="hml.localhost"
export RASTRU_SEGREDOS="$local_dir"
# Só em 127.0.0.1: o runner do GitHub (job `imagem`) pode ter um proxy dele na 443 de outro endereço de
# loopback (egress-outbound-proxy, actions/runner-images#15496), e publicar em 0.0.0.0:443 falharia.
export RASTRU_PORTA_HTTPS="${RASTRU_PORTA_HTTPS:-127.0.0.1:443}"
export NO_PROXY="hml.localhost,localhost,127.0.0.1${NO_PROXY:+,$NO_PROXY}"
export no_proxy="$NO_PROXY"

if [ "${1:-}" = "--derrubar" ]; then
  mkdir -p "$local_dir"
  # Os env_file precisam existir para o Compose ler a configuração.
  for f in sqlserver hml banco-hml; do [ -f "$local_dir/$f.env" ] || : > "$local_dir/$f.env"; done
  "${compose[@]}" --profile ferramentas down -v --remove-orphans
  rm -rf "$local_dir"
  rm -f "$aqui/.env" "$aqui/.env.novo"
  echo "Tudo derrubado: contêineres, volumes, deploy/local/ e deploy/.env removidos."
  exit 0
fi

if [ "${1:-}" = "--logs" ]; then
  mkdir -p "$local_dir"
  for f in sqlserver hml banco-hml; do [ -f "$local_dir/$f.env" ] || : > "$local_dir/$f.env"; done
  "${compose[@]}" --profile ferramentas logs --no-color
  exit 0
fi

segredos="$local_dir/segredos.env"
mkdir -p "$local_dir"
if [ ! -f "$segredos" ]; then
  if [ -f "$local_dir/sqlserver.env" ]; then
    echo "AVISO: deploy/local/ tinha segredos sem segredos.env; serão regenerados. Um volume mssql antigo guarda a senha sa velha: rode --derrubar antes se o SQL Server não ficar saudável." >&2
  fi
  bash "$aqui/gerar-segredos.sh" "$segredos"
fi
# Num subshell, para os segredos não ficarem no ambiente do resto do script.
(
  set -a
  # shellcheck source=/dev/null
  . "$segredos"
  bash "$aqui/montar-segredos.sh" "$local_dir"
)

if [ -z "$imagem_do_ambiente" ]; then
  echo "Construindo a imagem $RASTRU_IMAGEM (usa o cache)."
  docker build --build-arg VERSAO=local -t "$RASTRU_IMAGEM" "$raiz"
fi

bash "$aqui/publicar.sh"

echo "Copiando a CA local do Caddy..."
raiz_ca=""
for _ in $(seq 1 30); do
  if "${compose[@]}" cp caddy:/data/caddy/pki/authorities/local/root.crt "$local_dir/caddy-raiz.crt" >/dev/null 2>&1; then
    raiz_ca="$local_dir/caddy-raiz.crt"
    break
  fi
  sleep 2
done
[ -n "$raiz_ca" ] || { echo "FALHOU: a CA local do Caddy não apareceu em 60 s." >&2; exit 1; }
export CURL_CA_BUNDLE="$raiz_ca"

bash "$aqui/verificar.sh" "https://$RASTRU_DOMINIO_HML"
echo "Pronto: https://$RASTRU_DOMINIO_HML (usuários e senhas em deploy/local/segredos.env)."
