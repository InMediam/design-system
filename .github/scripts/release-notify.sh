#!/usr/bin/env bash
# Comenta os próximos passos no PR mergeado na main. Chamado pelo release.yml depois do
# changesets/action, em todo push na main.
#
# - PR com changeset (o próprio PR adicionou um em .changeset/): avisa que a versão sai no merge do "Version Packages" e põe o label
#   `aguardando-publicacao`.
# - Publicação (merge do "Version Packages"): atualiza o comentário de cada PR com o label
#   com a versão publicada, tira o label e comenta também no próprio "Version Packages".
# - PR sem changeset: avisa que não gera versão.
# - Push direto na main (sem PR): nada.
#
# Ambiente: GH_TOKEN, GITHUB_REPOSITORY, GITHUB_SHA, PACKAGE, CONSUMERS, HAS_CHANGESETS,
# PUBLISHED, PUBLISHED_PACKAGES (JSON do changesets/action) e VERSION_PR.
set -euo pipefail

marker="<!-- inmediam-ui-release -->"
label="aguardando-publicacao"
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

if [ "$PUBLISHED" = "true" ]; then
  version=$(jq -r --arg p "$PACKAGE" '.[] | select(.name == $p) | .version' <<< "$PUBLISHED_PACKAGES")
  body="$marker
### 🚀 Próximos passos

📦 Publicado em **\`$PACKAGE@$version\`** (\`latest\`).

$(update_steps "$PACKAGE@$version")"

  labeled=$(gh api "repos/$repo/issues?labels=$label&state=all&per_page=100" \
    --jq '.[] | select(.pull_request) | .number')
  for n in $labeled; do
    upsert_comment "$n" "$body"
    gh api -X DELETE "repos/$repo/issues/$n/labels/$label" >/dev/null
    echo "#$n: publicado em $version."
  done
  upsert_comment "$pr" "$body"
  exit 0
fi

# has-changesets diz se o repositório tem changesets pendentes (podem ser de outro PR).
# O que importa aqui é se este PR trouxe um changeset.
pr_changeset=$(gh api --paginate "repos/$repo/pulls/$pr/files" --jq '.[].filename' \
  | grep -E '^\.changeset/.+\.md$' | grep -v '^\.changeset/README\.md$' || true)

if [ "$HAS_CHANGESETS" = "true" ] && [ -n "$pr_changeset" ]; then
  version_pr="o PR \`chore: version packages\`"
  [ -n "${VERSION_PR:-}" ] && version_pr="o PR #$VERSION_PR (\`chore: version packages\`)"
  body="$marker
### 🚀 Próximos passos

✅ Este PR entrou na \`main\`, mas **ainda não foi publicado** no npm.

- **Aguardar a publicação.** A versão sai quando $version_pr for mergeado. Ele pode juntar outras mudanças numa versão só. Este comentário é atualizado com a versão quando ela for publicada.
$(update_steps "$PACKAGE@latest")"
  upsert_comment "$pr" "$body"
  gh api -X POST "repos/$repo/issues/$pr/labels" -f "labels[]=$label" >/dev/null
  echo "#$pr: aguardando a publicação."
  exit 0
fi

upsert_comment "$pr" "$marker
### ℹ️ Sem versão nova

Este PR entrou na \`main\` sem changeset, então não gera versão nova do \`$PACKAGE\`. Não há nada a atualizar nos projetos que usam o pacote."
echo "#$pr: sem changeset."
