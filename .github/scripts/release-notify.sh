#!/usr/bin/env bash
# Comenta no PR mergeado na main o resultado do release. Chamado pelo release.yml depois
# da publicação, no mesmo run do merge.
#
# - Publicou o pacote: comenta a versão e os próximos passos (atualizar os projetos que
#   usam o pacote, trocar versões de teste).
# - Não publicou (PR sem changeset): avisa que não gera versão nova.
# - Push direto na main (sem PR): nada.
#
# Ambiente: GH_TOKEN, GITHUB_REPOSITORY, GITHUB_SHA, PACKAGE, CONSUMERS e PUBLISHED_TAGS
# (tags criadas pelo changeset publish neste run, uma por linha).
set -euo pipefail

marker="<!-- inmediam-ui-release -->"
repo="$GITHUB_REPOSITORY"

# Cria ou atualiza o único comentário deste script no PR (marcador + autor do bot).
upsert_comment() {
  local pr="$1" body="$2" found id
  found=$(gh api --paginate "repos/$repo/issues/$pr/comments" \
    --jq ".[] | select(.user.login == \"github-actions[bot]\")
      | select(.body | contains(\"$marker\")) | \"\\(.id) x\"")
  id="${found%%$'\n'*}"
  id="${id%% *}"
  if [ -n "$id" ]; then
    gh api -X PATCH "repos/$repo/issues/comments/$id" -f body="$body" >/dev/null
  else
    gh api -X POST "repos/$repo/issues/$pr/comments" -f body="$body" >/dev/null
  fi
}

update_steps() {
  cat <<EOF
- **Atualizar os projetos que usam o pacote** (${CONSUMERS}) com \`npm i $1\`, seguindo o fluxo normal de cada projeto (branch a partir da \`main\`/\`master\`, PR para a \`release\`).
- **Trocar versões de teste.** Se algum projeto estiver com uma versão \`-preview-\`, troque pela \`latest\` e remova o \`overrides\` do \`@inmediam/chat\` que a versão de teste exigiu: versão de teste não vai para produção.
EOF
}

merged=$(gh api "repos/$repo/commits/$GITHUB_SHA/pulls" \
  --jq '[.[] | select(.merged_at != null and .base.ref == "main")][0]
    | select(. != null) | "\(.number) \(.head.ref)"')
if [ -z "$merged" ]; then
  echo "Push sem PR mergeado: nada a comentar."
  exit 0
fi
pr="${merged%% *}"

version=""
for tag in ${PUBLISHED_TAGS:-}; do
  if [ "${tag%@*}" = "$PACKAGE" ]; then
    version="${tag##*@}"
  fi
done

if [ -n "$version" ]; then
  upsert_comment "$pr" "$marker
### 🚀 Próximos passos

📦 Publicado em **\`$PACKAGE@$version\`** (\`latest\`).

$(update_steps "$PACKAGE@$version")"
  echo "#$pr: publicado em $version."
  exit 0
fi

upsert_comment "$pr" "$marker
### ℹ️ Sem versão nova

Este PR entrou na \`main\` sem changeset, então não gera versão nova do \`$PACKAGE\`. Não há nada a atualizar nos projetos que usam o pacote."
echo "#$pr: sem versão nova."
