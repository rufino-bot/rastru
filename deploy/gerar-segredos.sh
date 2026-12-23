#!/usr/bin/env bash
# Gera os 10 segredos da HML num arquivo, no formato do `gh secret set -f`:
#   bash deploy/gerar-segredos.sh <arquivo>
# Recusa um arquivo que já existe, para não trocar senhas em uso. O arquivo nasce só para o dono (600).
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Uso: gerar-segredos.sh <arquivo>" >&2
  exit 2
fi
arquivo="$1"
if [ -e "$arquivo" ] || [ -L "$arquivo" ]; then
  echo "O arquivo '$arquivo' já existe; nada foi gerado. Apague-o ou escolha outro nome." >&2
  exit 1
fi

# Cada valor é atribuído antes de ser escrito: assim uma falha do openssl derruba o script.
linhas=""
acrescentar() { linhas+="$1=$2"$'\n'; }

# As duas do SQL Server cumprem a política dele (maiúscula, minúscula, número).
for nome in SA_SENHA LOGIN_SENHA; do
  hexa="$(openssl rand -hex 16)"
  acrescentar "$nome" "Ra1-$hexa"
done
chave="$(openssl rand -base64 48)"
acrescentar JWT_SIGNING_KEY "${chave//$'\n'/}"
# As de usuário são mais curtas porque são digitadas no celular.
for nome in SENHA_ADMIN SENHA_PCP SENHA_OPERADOR SENHA_MOVIMENTADOR SENHA_SEPARADOR SENHA_QUALIDADE SENHA_GESTAO; do
  hexa="$(openssl rand -hex 6)"
  acrescentar "$nome" "hml-$hexa"
done

umask 077
set -o noclobber
printf '%s' "$linhas" > "$arquivo"
echo "Segredos gerados em $arquivo. Depois de cadastrá-los no GitHub, apague o arquivo."
