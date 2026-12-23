#!/usr/bin/env bash
# Testes de resolver-commit.sh: um repositório git de verdade, temporário, e um `gh` de mentira no PATH que
# lê de um arquivo quais commits têm o CI verde.
# shellcheck disable=SC2154  # `tmp` vem do `caso`
set -u

aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="$(cd "$aqui/.." && pwd)"
# shellcheck source=comum.sh
. "$aqui/comum.sh"

git_de_teste() { git -C "$tmp/repo" -c user.name=teste -c user.email=teste@exemplo.invalid "$@"; }

commit() {
  git_de_teste commit -q --allow-empty -m "$1"
  git_de_teste rev-parse HEAD
}

# O origin/main é o HEAD da main do repositório temporário.
publicar_a_main() { git_de_teste update-ref refs/remotes/origin/main main; }

# Monta o repositório com a main A → B, o `gh` falso e a lista vazia de commits verdes.
preparar_caso() {
  mkdir -p "$tmp/bin" "$tmp/repo"
  git -C "$tmp/repo" init -q -b main
  a="$(commit A)"
  b="$(commit B)"
  publicar_a_main
  : > "$tmp/verdes"
  # Responde o total_count, e só conta o que foi pedido com os filtros certos: sem um deles, nada é verde.
  cat > "$tmp/bin/gh" <<'FALSO'
#!/usr/bin/env bash
[ ! -e "$FALSO_DIR/gh-quebrado" ] || { echo "HTTP 502: Bad Gateway" >&2; exit 1; }
url="$2"
printf '%s\n' "$url" >> "$FALSO_DIR/consultas"
[[ $1 == api && $url == repos/dono/repo/actions/workflows/ci.yml/runs\?* ]] || { echo 0; exit 0; }
[[ $url == *event=push* && $url == *status=success* ]] || { echo 0; exit 0; }
sha="${url#*head_sha=}"
sha="${sha%%&*}"
# Um commit em `atrasado` só aparece como verde depois da primeira consulta dele (a lista do GitHub atrasa).
if grep -qxF "$sha" "$FALSO_DIR/atrasado" 2>/dev/null &&
  [ "$(grep -c "head_sha=$sha&" "$FALSO_DIR/consultas")" -gt 1 ]; then
  echo 1
  exit 0
fi
if grep -qxF "$sha" "$FALSO_DIR/verdes"; then echo 1; else echo 0; fi
FALSO
  chmod +x "$tmp/bin/gh"
  printf '#!/bin/sh\necho x >> "%s/esperas"\n' "$tmp" > "$tmp/bin/sleep"
  chmod +x "$tmp/bin/sleep"
  export FALSO_DIR="$tmp" PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=dono/repo
  unset RASTRU_SHA_DO_CI
}

# A saída padrão vai para $saida (é o SHA, e nada mais) e a de erro para $erro.
resolver() {
  codigo=0
  saida="$(cd "$tmp/repo" && bash "$deploy/resolver-commit.sh" "$@" 2>"$tmp/erro")" || codigo=$?
  erro="$(cat "$tmp/erro")"
}

escolhe() {
  local esperado="$1"
  shift
  resolver "$@"
  [ "$codigo" -eq 0 ] || falhar "saiu $codigo: $erro"
  [ "$saida" = "$esperado" ] || falhar "esperado $esperado, veio '$saida'"
}

recusa() {
  local frase="$1"
  shift
  resolver "$@"
  [ "$codigo" -ne 0 ] || falhar "saiu 0 (esperada a recusa '$frase')"
  [ -z "$saida" ] || falhar "recusou e ainda assim escreveu '$saida' na saída"
  [[ $erro == *"$frase"* ]] || falhar "não disse '$frase': $erro"
}

# B é o mais novo na main; o CI de A terminou depois (fica antes na lista de quem respondeu).
ci_fora_de_ordem() {
  preparar_caso
  printf '%s\n' "$b" "$a" > "$tmp/verdes"
  escolhe "$b"
}

mais_novo_vermelho() {
  preparar_caso
  echo "$a" > "$tmp/verdes"
  escolhe "$a"
}

nenhum_verde() {
  preparar_caso
  recusa "com o CI verde"
}

# Um commit de uma branch mesclada tem CI verde, mas não está na linha da main: sem SHA ele não é escolhido.
so_a_linha_da_main() {
  local lateral
  preparar_caso
  git_de_teste checkout -q -b lateral "$a"
  lateral="$(commit lateral)"
  git_de_teste checkout -q main
  git_de_teste merge -q --no-ff -m merge lateral
  publicar_a_main
  printf '%s\n' "$a" "$lateral" > "$tmp/verdes"
  escolhe "$a"
}

# O limite é de 20: o 21º mais novo já não serve.
so_os_vinte_ultimos() {
  local i
  preparar_caso
  echo "$a" > "$tmp/verdes"
  for i in $(seq 1 18); do commit "c$i" >/dev/null; done
  publicar_a_main
  escolhe "$a"
  commit c19 >/dev/null
  publicar_a_main
  recusa "com o CI verde"
}

sha_pedido() {
  local fora
  preparar_caso
  echo "$a" > "$tmp/verdes"
  escolhe "$a" "$a"
  escolhe "$a" "${a^^}"
  git_de_teste checkout -q -b fora
  fora="$(commit fora)"
  echo "$fora" >> "$tmp/verdes"
  recusa "40 caracteres" "${a:0:7}"
  recusa "40 caracteres" "$a;id"
  recusa "não está na main" "$fora"
  recusa "não está na main" 0123456789012345678901234567890123456789
  recusa "não tem o CI verde" "$b"
}

# Erro da API não é "CI vermelho": o script para, em vez de escolher um commit mais velho.
erro_da_api() {
  preparar_caso
  echo "$a" > "$tmp/verdes"
  : > "$tmp/gh-quebrado"
  recusa "consulta ao GitHub"
  recusa "consulta ao GitHub" "$a"
}

diz_o_que_pulou() {
  preparar_caso
  echo "$a" > "$tmp/verdes"
  escolhe "$a"
  [[ $erro == *"$b"* ]] || falhar "não citou o commit pulado: $erro"
  [[ $erro != *"$a"* ]] || falhar "citou o commit escolhido como pulado: $erro"
}

# O `workflow_run` avisou que o CI de B passou, e a lista do GitHub ainda não sabe.
lista_atrasada() {
  local fora
  preparar_caso
  echo "$a" > "$tmp/verdes"
  echo "$b" > "$tmp/atrasado"
  RASTRU_SHA_DO_CI="$b" escolhe "$b"

  rm "$tmp/atrasado" "$tmp/consultas" "$tmp/esperas"
  export RASTRU_SHA_DO_CI="$b"
  recusa "ainda não aparece"
  [ "$(wc -l < "$tmp/esperas")" -eq 5 ] || falhar "não esperou 5 vezes"

  # Nenhum verde ainda, nem o mais velho.
  : > "$tmp/verdes"
  recusa "ainda não aparece"

  # O CI que disparou é o mais antigo (terminou por último), ou não é da main: não há o que esperar.
  echo "$b" > "$tmp/verdes"
  rm "$tmp/esperas"
  RASTRU_SHA_DO_CI="$a" escolhe "$b"
  git_de_teste checkout -q -b fora
  fora="$(commit fora)"
  RASTRU_SHA_DO_CI="$fora" escolhe "$b"
  [ ! -e "$tmp/esperas" ] || falhar "esperou sem precisar"
}

caso "diz o que pulou" diz_o_que_pulou
caso "lista de execucoes atrasada nao publica o anterior" lista_atrasada
caso "ci do mais antigo termina por ultimo" ci_fora_de_ordem
caso "o mais novo com ci vermelho nao sobe" mais_novo_vermelho
caso "nenhum verde" nenhum_verde
caso "sem sha so a linha da main" so_a_linha_da_main
caso "sem sha so os vinte ultimos" so_os_vinte_ultimos
caso "sha pedido" sha_pedido
caso "erro da api nao e ci vermelho" erro_da_api
terminar
