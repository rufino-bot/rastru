#!/usr/bin/env bash
# O deploy na máquina, o mesmo na VPS e no subir-local.sh:  bash publicar.sh [--recriar]
# Roda ao lado do compose.yaml e do Caddyfile. Ambiente: RASTRU_IMAGEM e RASTRU_DOMINIO_HML (obrigatórias) e
# RASTRU_SEGREDOS, a pasta dos três .env (padrão: segredos/ ao lado deste script).
# Para no primeiro passo que falhar, dizendo qual. O banco é preparado antes da troca do contêiner: se
# falhar, a versão anterior continua no ar. O .env ao lado do compose.yaml só é gravado no fim, então ele
# sempre nomeia o que está no ar (é o que faz um `docker compose` à mão funcionar).
# --recriar apaga o banco da HML (Rastreamento_HML) e o cria de novo, sem backup.
# Carregado com `.`, só define as funções.

# Lê no stdin os nomes das imagens, do mais novo para o mais velho, e escreve os que saem: ficam os 3 mais
# novos e o atual.
imagens_a_apagar() {
  local atual="$1" nome posicao=0
  while IFS= read -r nome; do
    [ -n "$nome" ] || continue
    posicao=$((posicao + 1))
    if [ "$posicao" -gt 3 ] && [ "$nome" != "$atual" ]; then
      printf '%s\n' "$nome"
    fi
  done
}

# O nome sem a tag e sem o digest (um `:` de porta de registro fica).
repositorio_de() {
  local nome="${1%@*}"
  [[ ${nome##*/} != *:* ]] || nome="${nome%:*}"
  printf '%s\n' "$nome"
}

apagar_imagens_antigas() {
  local lista nome
  # Só o repositório da imagem atual; as do SQL Server, do Caddy e as sem tag ficam.
  if ! lista="$(docker image ls --format '{{.CreatedAt}}|{{.Repository}}:{{.Tag}}' "$(repositorio_de "$RASTRU_IMAGEM")")"; then
    echo "AVISO: não consegui listar as imagens antigas." >&2
    return 0
  fi
  lista="$(printf '%s\n' "$lista" | sort -r | cut -d'|' -f2 | grep -v ':<none>$' || true)"
  while IFS= read -r nome; do
    [ -n "$nome" ] || continue
    docker image rm "$nome" >/dev/null || echo "AVISO: não consegui apagar a imagem $nome." >&2
  done < <(printf '%s\n' "$lista" | imagens_a_apagar "$RASTRU_IMAGEM")
}

espera_depois_da_troca=10

# Um contêiner pode cair segundos depois de subir: depois da espera, cada um tem de estar rodando, sem estar
# reiniciando e sem ter reiniciado.
conferir_que_ficaram_de_pe() {
  local conteiner antes=() estado i=0
  for conteiner in "$@"; do
    antes+=("$(docker inspect --format '{{.RestartCount}}' "$conteiner")")
  done
  sleep "$espera_depois_da_troca"
  for conteiner in "$@"; do
    estado="$(docker inspect --format '{{.State.Status}} {{.State.Restarting}} {{.RestartCount}}' "$conteiner")"
    if [ "$estado" != "running false ${antes[$i]}" ]; then
      echo "Um contêiner não ficou de pé depois da troca (estado, reiniciando, reinícios: $estado; reinícios antes" \
        "da espera: ${antes[$i]}): $(docker inspect --format '{{.Name}}' "$conteiner"). Veja o docker logs dele." >&2
      return 1
    fi
    i=$((i + 1))
  done
}

passo() {
  etapa="$1"
  echo "== $etapa"
}

# No EXIT: diz em que passo o deploy parou.
ao_sair() {
  local codigo=$?
  [ "$codigo" -eq 0 ] || echo "FALHOU no passo: $etapa" >&2
}

publicar() {
  local recriar=nao aqui tentativa estado conteiner caddy
  case "${1-}" in
    '') ;;
    --recriar) recriar=sim ;;
    *)
      echo "Uso: publicar.sh [--recriar]" >&2
      return 2
      ;;
  esac
  : "${RASTRU_IMAGEM:?defina RASTRU_IMAGEM}" "${RASTRU_DOMINIO_HML:?defina RASTRU_DOMINIO_HML}"

  aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  RASTRU_SEGREDOS="${RASTRU_SEGREDOS:-$aqui/segredos}"
  # Absoluto: o Compose resolve um caminho relativo a partir da pasta do compose.yaml, e não de quem chama.
  if ! RASTRU_SEGREDOS="$(cd "$RASTRU_SEGREDOS" 2>/dev/null && pwd)"; then
    echo "FALHOU: a pasta dos segredos (RASTRU_SEGREDOS) não existe." >&2
    return 1
  fi
  # O Caddyfile entra por volume, e o Compose não recria o contêiner quando só o conteúdo dele muda: o
  # resumo dele no ambiente do contêiner é o que o faz recriar.
  RASTRU_CADDYFILE_SHA="$(sha256sum "$aqui/Caddyfile" | cut -d' ' -f1)"
  export RASTRU_IMAGEM RASTRU_DOMINIO_HML RASTRU_SEGREDOS RASTRU_CADDYFILE_SHA
  local compose=(docker compose -f "$aqui/compose.yaml" --profile ferramentas)

  etapa=""
  trap ao_sair EXIT

  passo "conferir a configuração do Compose"
  "${compose[@]}" config -q

  passo "baixar as imagens"
  # `missing`: a imagem que já está na máquina vale (a construída pelo subir-local.sh).
  for tentativa in 1 2 3 4 5; do
    "${compose[@]}" pull --policy missing && break
    [ "$tentativa" -lt 5 ] || return 1
    echo "  o download falhou (tentativa $tentativa de 5); aguardando $((tentativa * 15)) s" >&2
    sleep $((tentativa * 15))
  done

  passo "subir o SQL Server"
  "${compose[@]}" up -d --wait sqlserver

  if [ "$recriar" = sim ]; then
    passo "apagar o banco da HML"
    "${compose[@]}" rm -sf api-hml
    # A senha do sa é a do próprio contêiner, por SQLCMDPASSWORD, como no healthcheck: fora da linha de comando.
    # shellcheck disable=SC2016  # o $MSSQL_SA_PASSWORD é do contêiner
    "${compose[@]}" exec -T sqlserver bash -c \
      'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b -Q "$1"' _ \
      "IF DB_ID(N'Rastreamento_HML') IS NOT NULL BEGIN ALTER DATABASE [Rastreamento_HML] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [Rastreamento_HML]; END" </dev/null
  fi

  passo "preparar o banco"
  "${compose[@]}" run --rm -T banco-hml </dev/null

  passo "conferir as senhas dos usuários"
  # A saída do comando nunca tem segredo: nomeia os usuários com a senha pública do repositório.
  "${compose[@]}" run --rm -T banco-hml conferir-senhas </dev/null

  passo "trocar a API e o Caddy"
  "${compose[@]}" up -d api-hml caddy

  passo "conferir a versão no ar"
  conteiner="$("${compose[@]}" ps -q api-hml)"
  [ -n "$conteiner" ] || { echo "O api-hml não está rodando." >&2; return 1; }
  estado="$(docker inspect --format '{{.State.Status}} {{.Config.Image}}' "$conteiner")"
  [ "$estado" = "running $RASTRU_IMAGEM" ] || { echo "O api-hml está '$estado', e não 'running $RASTRU_IMAGEM'." >&2; return 1; }
  caddy="$("${compose[@]}" ps -aq caddy)"
  [ -n "$caddy" ] || { echo "O caddy não está rodando." >&2; return 1; }
  conferir_que_ficaram_de_pe "$conteiner" "$caddy"

  passo "gravar o .env"
  printf "RASTRU_IMAGEM=%s\nRASTRU_DOMINIO_HML=%s\nRASTRU_SEGREDOS='%s'\nRASTRU_CADDYFILE_SHA=%s\n" \
    "$RASTRU_IMAGEM" "$RASTRU_DOMINIO_HML" "$RASTRU_SEGREDOS" "$RASTRU_CADDYFILE_SHA" > "$aqui/.env.novo"
  mv -f "$aqui/.env.novo" "$aqui/.env"

  passo "apagar imagens antigas"
  apagar_imagens_antigas

  echo "Publicado: $RASTRU_IMAGEM"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  set -euo pipefail
  publicar "$@"
fi
