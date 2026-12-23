#!/usr/bin/env bash
# Valida os 10 segredos do ambiente e escreve <dir>/{sqlserver,hml,banco-hml}.env (600), que o
# deploy/compose.yaml lê: bash deploy/montar-segredos.sh <dir>
# Nada é escrito se algum segredo for recusado, e a recusa diz só o nome da variável, nunca o valor.
set -euo pipefail
# Sem isto, as faixas de caracteres dependeriam do idioma da máquina (uma letra acentuada passaria por A-Z).
export LC_ALL=C

if [ $# -ne 1 ]; then
  echo "Uso: montar-segredos.sh <dir>" >&2
  exit 2
fi
dir="$1"

usuarios=(admin pcp operador movimentador separador qualidade gestao)
nomes=(SA_SENHA LOGIN_SENHA JWT_SIGNING_KEY)
for u in "${usuarios[@]}"; do nomes+=("SENHA_${u^^}"); done

erros=()
for nome in "${nomes[@]}"; do
  valor="${!nome-}"
  if [ -z "$valor" ]; then
    erros+=("$nome: ausente ou vazio.")
    continue
  fi

  # O env_file do Compose interpreta `$`, `#`, aspas e espaço e muda o valor sem avisar; o `;` quebra a
  # connection string. Só passa o que está na lista.
  permitidos='A-Za-z0-9._@+/-'
  [ "$nome" != JWT_SIGNING_KEY ] || permitidos='A-Za-z0-9._@+/=-'
  if [[ $valor =~ [^$permitidos] ]]; then
    erros+=("$nome: tem caractere não permitido (só A-Z a-z 0-9 . _ @ + / -; o = só na JWT_SIGNING_KEY).")
  fi

  tamanho=${#valor}
  case "$nome" in
    SA_SENHA | LOGIN_SENHA)
      if ((tamanho < 16 || tamanho > 128)) || ! [[ $valor =~ [A-Z] && $valor =~ [a-z] && $valor =~ [0-9] ]]; then
        erros+=("$nome: precisa de 16 a 128 caracteres, com maiúscula, minúscula e número.")
      fi
      ;;
    JWT_SIGNING_KEY)
      ((tamanho >= 43)) || erros+=("$nome: precisa de 43 caracteres ou mais.")
      ;;
    *)
      ((tamanho >= 10 && tamanho <= 64)) || erros+=("$nome: precisa de 10 a 64 caracteres.")
      ;;
  esac
done

if [ -n "${SA_SENHA-}" ] && [ "${SA_SENHA-}" = "${LOGIN_SENHA-}" ]; then
  erros+=("SA_SENHA e LOGIN_SENHA: precisam ser diferentes.")
fi

if [ "${#erros[@]}" -gt 0 ]; then
  echo "Segredos recusados; nenhum arquivo foi escrito:" >&2
  printf '  %s\n' "${erros[@]}" >&2
  exit 1
fi

conexao="Server=sqlserver,1433;Database=Rastreamento_HML;User Id=rastru_hml;Password=$LOGIN_SENHA;TrustServerCertificate=True;Encrypt=True"
administrativa="Server=sqlserver,1433;Database=master;User Id=sa;Password=$SA_SENHA;TrustServerCertificate=True;Encrypt=True"

# O GitHub já mascara os segredos, mas não um texto montado a partir deles: a máscara vem antes de
# qualquer outro uso.
if [ "${GITHUB_ACTIONS-}" = "true" ]; then
  printf '::add-mask::%s\n' "$conexao" "$administrativa"
fi

umask 077
mkdir -p "$dir"
# Cada arquivo é escrito ao lado e renomeado: não sobra pela metade nem herda o modo do anterior.
provisorio="$(mktemp -d "$dir/.montando.XXXXXX")"
trap 'rm -rf "$provisorio"' EXIT

printf 'MSSQL_SA_PASSWORD=%s\n' "$SA_SENHA" > "$provisorio/sqlserver.env"
printf 'ConnectionStrings__Rastreamento=%s\nJwt__SigningKey=%s\n' "$conexao" "$JWT_SIGNING_KEY" > "$provisorio/hml.env"
{
  printf 'Banco__ConexaoAdministrativa=%s\n' "$administrativa"
  printf 'Banco__Nome=Rastreamento_HML\nBanco__Login=rastru_hml\nBanco__SenhaDoLogin=%s\nBanco__Vitrine=true\n' "$LOGIN_SENHA"
  for u in "${usuarios[@]}"; do
    nome="SENHA_${u^^}"
    printf 'Senhas__%s=%s\n' "$u" "${!nome}"
  done
} > "$provisorio/banco-hml.env"

for arquivo in sqlserver hml banco-hml; do
  mv -f "$provisorio/$arquivo.env" "$dir/$arquivo.env"
done
