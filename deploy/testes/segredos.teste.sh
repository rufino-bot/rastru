#!/usr/bin/env bash
# Testes de gerar-segredos.sh, montar-segredos.sh e procurar-segredos.sh. Precisa do `docker compose`
# (só o `config`, sem daemon nem imagem).
# shellcheck disable=SC2034,SC2154  # segredos reatribuídos já exportados (`set -a` no `carregar`); `tmp` vem do `caso`
set -u

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(cd "$aqui/.." && pwd)"
# shellcheck source=comum.sh
. "$aqui/comum.sh"

nomes=(SA_SENHA LOGIN_SENHA JWT_SIGNING_KEY SENHA_ADMIN SENHA_PCP SENHA_OPERADOR SENHA_MOVIMENTADOR
  SENHA_SEPARADOR SENHA_QUALIDADE SENHA_GESTAO)

# No CI a variável vem ligada; cada caso que a quer a define.
unset GITHUB_ACTIONS
unset "${nomes[@]}"

# Gera os segredos e os põe no ambiente.
carregar() {
  bash "$deploy/gerar-segredos.sh" "$tmp/segredos.txt" >/dev/null
  set -a
  # shellcheck source=/dev/null
  . "$tmp/segredos.txt"
  set +a
}

chaves() { grep -v -e '^#' -e '^$' "$1" | cut -d= -f1; }

vazio() { [ -z "$(ls -A "$1")" ]; }

# Roda o montar em $tmp/env e deixa a saída (as duas juntas) em $saida e o código em $codigo.
montar() {
  mkdir -p "$tmp/env"
  codigo=0
  saida="$(bash "$deploy/montar-segredos.sh" "$tmp/env" 2>&1)" || codigo=$?
}

# Cada segredo, um por um: nenhum pode aparecer no texto.
sem_segredo() {
  local nome
  for nome in "${nomes[@]}"; do
    [[ "$1" != *"${!nome}"* ]] || falhar "a saída contém o valor de $nome"
  done
}

ciclo() {
  local nome f
  carregar
  [ "$(cut -d= -f1 "$tmp/segredos.txt" | tr '\n' ' ')" = "${nomes[*]} " ] || falhar "o gerar não escreveu os 10 nomes"
  [ "$(stat -c %a "$tmp/segredos.txt")" = 600 ] || falhar "o arquivo gerado não é 600"
  [[ $SA_SENHA =~ ^Ra1-[0-9a-f]{32}$ && $LOGIN_SENHA =~ ^Ra1-[0-9a-f]{32}$ ]] || falhar "formato de SA_SENHA ou LOGIN_SENHA"
  [ "$SA_SENHA" != "$LOGIN_SENHA" ] || falhar "SA_SENHA igual a LOGIN_SENHA"
  [ "${#JWT_SIGNING_KEY}" -eq 64 ] || falhar "JWT_SIGNING_KEY não tem os 64 caracteres de 48 bytes"
  for nome in "${nomes[@]:3}"; do
    [[ ${!nome} =~ ^hml-[0-9a-f]{12}$ ]] || falhar "formato de $nome"
  done
  mkdir -p "$tmp/env"
  # Um arquivo que já existia aberto para todos também tem de sair 600.
  : > "$tmp/env/hml.env"
  chmod 644 "$tmp/env/hml.env"
  montar
  [ "$codigo" -eq 0 ] || falhar "o montar recusou o que o gerar gerou: $saida"
  [ "$(ls -A "$tmp/env" | tr '\n' ' ')" = "banco-hml.env hml.env sqlserver.env " ] || falhar "arquivos a mais ou a menos"
  for f in sqlserver hml banco-hml; do
    [ "$(chaves "$tmp/env/$f.env")" = "$(chaves "$deploy/exemplos/$f.env.exemplo")" ] || falhar "chaves de $f.env diferem do exemplo"
    [ "$(stat -c %a "$tmp/env/$f.env")" = 600 ] || falhar "$f.env não é 600"
  done
}

nao_sobrescreve() {
  local antes
  bash "$deploy/gerar-segredos.sh" "$tmp/segredos.txt" >/dev/null
  antes="$(sha256sum < "$tmp/segredos.txt")"
  if bash "$deploy/gerar-segredos.sh" "$tmp/segredos.txt" >/dev/null 2>&1; then falhar "a segunda chamada saiu 0"; fi
  [ "$(sha256sum < "$tmp/segredos.txt")" = "$antes" ] || falhar "o arquivo mudou"
}

ausente() {
  carregar
  unset SENHA_PCP
  montar
  [ "$codigo" -ne 0 ] || falhar "saiu 0 sem SENHA_PCP"
  [[ $saida == *SENHA_PCP* ]] || falhar "não citou SENHA_PCP"
  vazio "$tmp/env" || falhar "escreveu arquivo antes de recusar"
}

estraga() {
  local valor
  carregar
  for valor in 'ab$HOMEabcdef' 'abc def ghij' 'abcdefgh;ij' 'abcdefgh#ij' 'abcdefgh"ij' "abcdefgh'ij"; do
    SENHA_ADMIN="$valor"
    montar
    [ "$codigo" -ne 0 ] || falhar "aceitou um valor com caractere proibido"
    [[ $saida == *SENHA_ADMIN* ]] || falhar "não citou SENHA_ADMIN"
    [[ $saida != *"$valor"* ]] || falhar "a saída mostra o valor"
    vazio "$tmp/env" || falhar "escreveu arquivo antes de recusar"
  done
}

controle() {
  local valor
  carregar
  export LC_ALL=C.UTF-8
  for valor in $'abcdefgh\nijkl' $'abcdefghijkl\n' $'abcdefgh\tijkl' $'abcdefgh\rijkl' 'abcdéfghijkl' 'abcdefgh=ijkl'; do
    SENHA_ADMIN="$valor"
    montar
    [ "$codigo" -ne 0 ] || falhar "aceitou um valor com caractere proibido"
    [[ $saida == *SENHA_ADMIN* ]] || falhar "não citou SENHA_ADMIN"
    [[ $saida != *abcd* ]] || falhar "a saída mostra o valor"
    vazio "$tmp/env" || falhar "escreveu arquivo antes de recusar"
  done
}

tabela() {
  local nome a9 a10 a64
  carregar
  a9="$(printf 'a%.0s' {1..9})"
  a10="${a9}a"
  a64="$(printf 'a%.0s' {1..64})"

  # Os limites que passam.
  SA_SENHA="Aa1$(printf 'a%.0s' {1..13})"
  LOGIN_SENHA="Aa1$(printf 'b%.0s' {1..125})"
  JWT_SIGNING_KEY="$(printf 'a%.0s' {1..42})="
  SENHA_ADMIN="$a10"
  SENHA_PCP="$a64"
  SENHA_OPERADOR='a.b_c@d+e/f-g'
  montar
  [ "$codigo" -eq 0 ] || falhar "recusou valores nos limites: $saida"
  rm -rf "$tmp/env"

  # Fora de cada limite, tudo listado de uma vez.
  SA_SENHA="Aa1$(printf 'a%.0s' {1..12})"
  LOGIN_SENHA="Aa1$(printf 'b%.0s' {1..126})"
  JWT_SIGNING_KEY="$(printf 'a%.0s' {1..42})"
  SENHA_ADMIN="$a9"
  SENHA_PCP="${a64}a"
  SENHA_GESTAO=''
  montar
  [ "$codigo" -ne 0 ] || falhar "aceitou valores fora dos limites"
  for nome in SA_SENHA LOGIN_SENHA JWT_SIGNING_KEY SENHA_ADMIN SENHA_PCP SENHA_GESTAO; do
    [[ $saida == *"$nome"* ]] || falhar "não citou $nome"
  done
  vazio "$tmp/env" || falhar "escreveu arquivo antes de recusar"

  # Composição das duas senhas do SQL Server, e uma diferente da outra.
  carregar_de_novo
  for SA_SENHA in aaaaaaa1aaaaaaaaaaa AAAAAAA1AAAAAAAAAAA AaaaaaaaaaaaaaaaaaaA; do
    montar
    [ "$codigo" -ne 0 ] || falhar "aceitou SA_SENHA sem maiúscula, minúscula ou número"
    [[ $saida == *SA_SENHA* ]] || falhar "não citou SA_SENHA"
  done
  SA_SENHA="$LOGIN_SENHA"
  montar
  [ "$codigo" -ne 0 ] || falhar "aceitou SA_SENHA igual a LOGIN_SENHA"
  [[ $saida == *SA_SENHA* && $saida == *LOGIN_SENHA* ]] || falhar "não citou as duas senhas iguais"
  sem_segredo "$saida"
  vazio "$tmp/env" || falhar "escreveu arquivo antes de recusar"
}

carregar_de_novo() {
  rm -f "$tmp/segredos.txt"
  carregar
}

compose_le() {
  local conexao administrativa lido
  carregar
  montar
  [ "$codigo" -eq 0 ] || falhar "o montar falhou"
  conexao="Server=sqlserver,1433;Database=Rastreamento_HML;User Id=rastru_hml;Password=$LOGIN_SENHA;TrustServerCertificate=True;Encrypt=True"
  administrativa="Server=sqlserver,1433;Database=master;User Id=sa;Password=$SA_SENHA;TrustServerCertificate=True;Encrypt=True"
  lido="$(RASTRU_IMAGEM=rastru:teste RASTRU_DOMINIO_HML=hml.localhost RASTRU_SEGREDOS="$tmp/env" \
    docker compose -f "$deploy/compose.yaml" --profile ferramentas config --format json)"
  [[ $lido == *"\"MSSQL_SA_PASSWORD\": \"$SA_SENHA\""* ]] || falhar "o Compose leu outra senha do sa"
  [[ $lido == *"\"ConnectionStrings__Rastreamento\": \"$conexao\""* ]] || falhar "o Compose leu outra connection string"
  [[ $lido == *"\"Banco__ConexaoAdministrativa\": \"$administrativa\""* ]] || falhar "o Compose leu outra conexão administrativa"
  [[ $lido == *"\"Jwt__SigningKey\": \"$JWT_SIGNING_KEY\""* ]] || falhar "o Compose leu outra chave"
  [[ $lido == *"\"Senhas__gestao\": \"$SENHA_GESTAO\""* ]] || falhar "o Compose leu outra senha de usuário"
}

mascara() {
  local linha mascaras=0 resto=""
  carregar
  export GITHUB_ACTIONS=true
  montar
  [ "$codigo" -eq 0 ] || falhar "o montar falhou no Actions"
  while IFS= read -r linha; do
    case "$linha" in
      '::add-mask::Server=sqlserver,1433;'*) mascaras=$((mascaras + 1)) ;;
      *) resto+="$linha"$'\n' ;;
    esac
  done <<< "$saida"
  [ "$mascaras" -eq 2 ] || falhar "esperadas 2 linhas ::add-mask::, vieram $mascaras"
  sem_segredo "$resto"
  [[ $saida == *"::add-mask::$(grep '^ConnectionStrings__Rastreamento=' "$tmp/env/hml.env" | cut -d= -f2-)"* ]] || falhar "máscara da connection string"
  [[ $saida == *"::add-mask::$(grep '^Banco__ConexaoAdministrativa=' "$tmp/env/banco-hml.env" | cut -d= -f2-)"* ]] || falhar "máscara da conexão administrativa"

  unset GITHUB_ACTIONS
  montar
  [ "$codigo" -eq 0 ] || falhar "o montar falhou fora do Actions"
  [[ $saida != *::add-mask::* ]] || falhar "máscara fora do Actions"
  sem_segredo "$saida"
}

procurar() {
  codigo=0
  saida="$(bash "$deploy/procurar-segredos.sh" "$1" 2>&1)" || codigo=$?
}

acha() {
  carregar
  printf 'linha\nconectando com Password=%s;fim\n' "$LOGIN_SENHA" > "$tmp/log"
  procurar "$tmp/log"
  [ "$codigo" -eq 1 ] || falhar "com vazamento saiu $codigo, esperado 1"
  [[ $saida == *LOGIN_SENHA* ]] || falhar "não citou LOGIN_SENHA"
  [[ $saida != *SA_SENHA* ]] || falhar "citou quem não vazou"
  sem_segredo "$saida"

  echo "nada aqui" > "$tmp/log"
  procurar "$tmp/log"
  [ "$codigo" -eq 0 ] || falhar "log limpo saiu $codigo"

  : > "$tmp/log"
  procurar "$tmp/log"
  [ "$codigo" -eq 2 ] || falhar "log vazio saiu $codigo, esperado 2"
  procurar "$tmp/nao-existe"
  [ "$codigo" -eq 2 ] || falhar "log inexistente saiu $codigo, esperado 2"
}

procurar_sem_segredo() {
  carregar
  echo "nada aqui" > "$tmp/log"
  SENHA_PCP=''
  procurar "$tmp/log"
  [ "$codigo" -eq 2 ] || falhar "com SENHA_PCP vazia saiu $codigo, esperado 2"
  [[ $saida == *SENHA_PCP* ]] || falhar "não citou SENHA_PCP"
  unset SENHA_PCP
  procurar "$tmp/log"
  [ "$codigo" -eq 2 ] || falhar "sem SENHA_PCP saiu $codigo, esperado 2"
  [[ $saida == *SENHA_PCP* ]] || falhar "não citou SENHA_PCP"
}

caso "gerar e montar fecham o ciclo" ciclo
caso "gerar nao sobrescreve" nao_sobrescreve
caso "segredo ausente e recusado antes de escrever" ausente
caso "caractere que o env_file estraga e recusado" estraga
caso "quebra de linha, controle, acento e igual fora do JWT sao recusados" controle
caso "tamanho e composicao de cada segredo" tabela
caso "o Compose le o que foi escrito" compose_le
caso "mascara so no Actions" mascara
caso "procurar acha e nao mostra" acha
caso "procurar com segredo ausente sai 2" procurar_sem_segredo
terminar
