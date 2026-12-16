# Comentário de próximos passos no merge

Data: 2026-12-16 · Mudança pequena (design curto)

**Intenção:** quem mergeia um PR na `main` precisa saber que a versão ainda não saiu, quando ela sai e o
que fazer depois (atualizar os projetos que usam o `@inmediam/ui`, trocar versões de teste).

**Design (aprovado):** um script chamado pelo `release.yml` depois do `changesets/action`, em todo push na `main`:

1. **PR mergeado com changeset** (`has-changesets=true`): comentário no PR com os próximos passos,
   apontando o PR "Version Packages" (`pr-number`), e label `aguardando-publicacao`.
2. **Publicação** (`published=true`, merge do "Version Packages"): o comentário de cada PR com o label
   é atualizado com a versão publicada e o comando de instalação, e o label sai. O PR "Version Packages"
   também recebe o comentário.
3. **PR sem changeset:** comentário curto dizendo que não gera versão.
4. Push direto na `main` (sem PR): nada.

Um comentário por PR, achado pelo marcador `<!-- inmediam-ui-release -->` e pelo autor `github-actions[bot]`.
Projetos consumidores numa variável do workflow: `inmediam_front`, `inmediam_clientes`, `vistoriador`,
`inmediam_chat`.

**Abordagens descartadas:** texto fixo só no merge (não diz quando nem qual versão saiu); achar os PRs de
uma versão pelo histórico de commits (mais frágil que o label).

**Não objetivos:** abrir PRs de atualização nos projetos consumidores.
