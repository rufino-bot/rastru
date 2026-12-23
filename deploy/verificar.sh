#!/usr/bin/env bash
# Verificação do que subiu (C13): bash deploy/verificar.sh <url-base> <servico-do-banco>
# Com RASTRU_VERSAO_ESPERADA definida, o /api/saude só vale se responder 200 com essa versão.
# Para no primeiro item que falha. Respeita CURL_CA_BUNDLE (CA local) e RASTRU_SEGREDOS, RASTRU_IMAGEM e
# RASTRU_DOMINIO_HML do Compose (este o exige mesmo para rodar só o banco-hml).
set -u

if [ $# -ne 2 ]; then
  echo "Uso: verificar.sh <url-base> <servico-do-banco>" >&2
  exit 2
fi
base="${1%/}"
servico="$2"
aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

falhar() {
  echo "FALHOU: $1" >&2
  exit 1
}

status() { curl -s -o /dev/null -w '%{http_code}' --max-time 20 "$@" 2>/dev/null; }

echo "Verificando $base ..."

codigo=000
versao=""
saudavel=nao
for tentativa in $(seq 1 20); do
  corpo="$(curl -s --max-time 20 -w '\n%{http_code}' "$base/api/saude" 2>/dev/null)"
  codigo="${corpo##*$'\n'}"
  versao="$(printf '%s' "$corpo" | sed -n 's/.*"versao":"\([^"]*\)".*/\1/p')"
  if [ "$codigo" = "200" ] && { [ -z "${RASTRU_VERSAO_ESPERADA+x}" ] || [ "$versao" = "$RASTRU_VERSAO_ESPERADA" ]; }; then
    saudavel=sim
    break
  fi
  echo "  /api/saude respondeu $codigo, versão '$versao' (tentativa $tentativa de 20); aguardando 5 s"
  sleep 5
done
if [ "$saudavel" != "sim" ]; then
  [ -z "${RASTRU_VERSAO_ESPERADA+x}" ] && falhar "GET /api/saude não chegou a 200 (último: $codigo)."
  falhar "GET /api/saude não chegou a 200 com a versão '$RASTRU_VERSAO_ESPERADA' (último: $codigo, versão '$versao')."
fi
echo "  ok: GET /api/saude 200, versão '$versao'"

for caminho in / /pedidos; do
  corpo="$(curl -s --max-time 20 -w '\n%{http_code}' "$base$caminho" 2>/dev/null)"
  codigo="${corpo##*$'\n'}"
  [ "$codigo" = "200" ] || falhar "GET $caminho respondeu $codigo, esperado 200."
  printf '%s' "$corpo" | grep -q '<div id="root">' || falhar "GET $caminho não trouxe o <div id=\"root\"> do SPA."
  echo "  ok: GET $caminho 200 com o SPA"
done

codigo="$(status "$base/api/setores")"
[ "$codigo" = "401" ] || falhar "GET /api/setores respondeu $codigo, esperado 401 (a API atrás do proxy)."
echo "  ok: GET /api/setores 401"

codigo="$(status "$base/API/setores")"
[ "$codigo" = "404" ] || falhar "GET /API/setores respondeu $codigo, esperado 404."
echo "  ok: GET /API/setores 404"

# A saída do comando nunca tem segredo (nomeia os usuários e a exceção): calada no sucesso, mostrada na falha.
if ! saida="$(docker compose -f "$aqui/compose.yaml" --profile ferramentas run --rm -T "$servico" conferir-senhas 2>&1)"; then
  printf '%s\n' "$saida" >&2
  falhar "conferir-senhas não saiu 0: algum usuário ainda tem a senha pública do repositório (ou o comando falhou)."
fi
echo "  ok: nenhum dos sete usuários tem a senha do repositório"

echo "Verificação concluída: tudo verde."
