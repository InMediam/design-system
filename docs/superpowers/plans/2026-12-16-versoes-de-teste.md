# Versões de teste por PR e release via "Version Packages": plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** publicar versões de teste do `@inmediam/ui` sob demanda em cada PR e só publicar na `latest` pelo merge do PR "Version Packages".

**Architecture:** um workflow novo (`preview.yml`) reage ao label `preview` e ao comentário `/preview`. Ele monta o merge commit do PR, gera uma versão snapshot do Changesets, publica com a tag `pr-<N>` via OIDC e mantém um comentário no PR. O `release.yml` passa a abrir o PR "Version Packages" (o `changesets/action` já faz isso quando há changesets pendentes), e o `version.yml` sai.

**Tech Stack:** GitHub Actions, `changesets/action@v2`, `@changesets/cli` 3.0.3, npm trusted publishing (OIDC), `gh` CLI.

**Spec:** `docs/superpowers/specs/2026-12-16-versoes-de-teste-design.md`

## Global Constraints

- Branch de trabalho: `chore/fluxo-versoes-de-teste`, PR para a `main`. O merge na `main` é manual, feito pelo usuário.
- O trusted publisher do `preview.yml` precisa publicar com sucesso até **2026-12-18**. Ele não tem environment, e **Allow npm dist-tag** está marcado.
- O nome do arquivo é exatamente `.github/workflows/preview.yml`, porque o npm compara pelo nome do arquivo.
- Label: `preview`. Comando: `/preview`. Tag do npm: `pr-<N>`. Versão: `<calculada>-pr<N>-<commit>`.
- Autores aceitos no `/preview`: `author_association` em `OWNER`, `MEMBER`, `COLLABORATOR`.
- Toda publicação de teste usa `--tag pr-<N>` e nunca toca na `latest`.
- PRs de fork nunca publicam nem limpam, em nenhum dos dois gatilhos.
- O npm precisa estar em ≥ 11.21.0 ou ≥ 12.2.0. O workflow roda `npm install -g npm@latest`.
- Comentários e textos de PR em pt-BR. `CONTRIBUTING.md` em inglês, como já está.
- Commits: Conventional Commits, terminando com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **`/preview` em PR de fork:** o `issue_comment` tem OIDC mesmo para fork. O run precisa parar antes do checkout (Task 2, step 4).
2. **`/preview` de quem não é da equipe** (repositório público): o job não roda (condição `if`, Task 2, step 4).
3. **PR sem changeset com label:** não publica nada e o comentário explica (Task 2, step 6, testado no próprio PR deste trabalho).
4. **PR com conflito com a `main` via `/preview`:** sem merge ref, o run avisa no PR e para (Task 2, step 4).
5. **Push rápido em sequência com label:** a concorrência por PR (`cancel-in-progress`) cancela o run anterior. A tag `pr-<N>` termina no último push (Task 2, step 2). Não há teste automatizado: conferir pelo `actionlint` e pela leitura do grupo.

---

### Task 1: Configuração de snapshot e script de versão

**Files:**
- Modify: `.changeset/config.json` (adicionar o bloco `snapshot`)
- Modify: `package.json` (script `version-packages`)

**Interfaces:**
- Produces: `npx changeset version --snapshot pr<N>` gera `<calculada>-pr<N>-<commit>`. `npm run version-packages` aplica os changesets e sincroniza o lockfile (usado pelo `release.yml` na Task 3).

- [ ] **Step 1: Verificar a falha.** Em `/tmp/claude-1001/s/511669634349/scratchpad/snap`, fazer um `git worktree add` de `origin/fix/1gannvdrerm-contraste-v1` (tem changesets `minor` pendentes, sobre a `main` 8.3.1), rodar `npm ci` e `npx changeset version --snapshot pr38`.
  Esperado: `packages/ui/package.json` com `0.0.0-pr38-…` (ainda sem `useCalculatedVersion`).
- [ ] **Step 2: Implementar.** Em `.changeset/config.json`:
  `"snapshot": { "useCalculatedVersion": true, "prereleaseTemplate": "{tag}-{commit}" }`.
  No `package.json`: `"version-packages": "changeset version && npm install --package-lock-only --ignore-scripts --no-audit --no-fund"`.
- [ ] **Step 3: Verificar.** No worktree, `git checkout -- .`, copiar os dois arquivos alterados e repetir o step 1.
  Esperado: a versão casa com `^8\.4\.0-pr38-[0-9a-f]{7,40}$`. Anotar se `{commit}` sai curto ou com o hash inteiro; com o hash inteiro, manter assim (a spec não fixa o tamanho).
  Depois, no mesmo worktree limpo, rodar `npm run version-packages` e conferir: `8.4.0`, CHANGELOG com as duas entradas, `.changeset/*.md` consumidos e lockfile alterado só na versão do `packages/ui`.
- [ ] **Step 4: Limpar e commitar.** `git worktree remove --force` no worktree. Depois commitar:
  `chore(changeset): gera versões de teste com a versão calculada e sincroniza o lockfile no version-packages`.

### Task 2: Workflow `preview.yml`

**Files:**
- Create: `.github/workflows/preview.yml`
- Create: `.github/scripts/preview-comment.sh`. Uso: `preview-comment.sh <pr-number> <body-file>`, com `GH_TOKEN` e `GITHUB_REPOSITORY` no ambiente. Procura o comentário do PR que contém `<!-- inmediam-ui-preview -->`: se existir, faz PATCH; senão, POST. O corpo já traz o marcador.

**Interfaces:**
- Consumes: Task 1 (snapshot).
- Produces: os jobs `publish` e `cleanup`. A Task 5 os observa pelo `gh run list --workflow Preview`.

- [ ] **Step 1: Baixar o actionlint** (binário oficial do release de `rhysd/actionlint`) para `/tmp/claude-1001/s/511669634349/scratchpad/actionlint/`. Rodar contra os workflows atuais.
  Esperado: sem erros, ou só erros que já existiam (anotar).
- [ ] **Step 2: Cabeçalho do workflow.**
  - `name: Preview`.
  - `on`: `pull_request` (`branches: [main]`; `types: [labeled, unlabeled, synchronize, reopened, closed]`) e `issue_comment` (`types: [created]`).
  - `permissions`: `contents: read`, `id-token: write`, `pull-requests: write`, `issues: write`.
  - `concurrency`: `group: preview-${{ github.event.pull_request.number || github.event.issue.number }}`, `cancel-in-progress: true`.
- [ ] **Step 3: `if` do job `publish`.** Equivale a A ou B:
  - **A:** `pull_request`, PR aberto, `head.repo.full_name == github.repository` e uma destas:
    - `action == labeled` com `label.name == preview`;
    - `action` em `synchronize`/`reopened` com o label `preview` presente.
  - **B:** `issue_comment`, `github.event.issue.pull_request` presente, `startsWith(comment.body, '/preview')` e `author_association` na lista dos Global Constraints.
- [ ] **Step 4: Resolver o PR** (step com `id: pr`). Saídas: `number`, `sha` (o commit a montar), `head_sha`.
  - **`pull_request`:** `sha = github.sha` (o merge commit) e `head_sha = pull_request.head.sha`.
  - **`issue_comment`:**
    1. Ler `gh api repos/$REPO/pulls/<N>`.
    2. Se o PR estiver fechado ou o head vier de outro repositório: `exit 1` com uma mensagem no summary, **antes** de qualquer checkout.
    3. Se `mergeable == false`: escrever o comentário de conflito (via `preview-comment.sh`) e `exit 1`.
    4. Senão: `sha = merge_commit_sha`.
    5. Reagir com 👀 ao comentário (`POST .../issues/comments/<id>/reactions`, `content=eyes`).
    6. Adicionar o label `preview` (`POST .../issues/<N>/labels`).
- [ ] **Step 5: Preparar.**
  - `actions/checkout@v6` com `ref: ${{ steps.pr.outputs.sha }}`. No `issue_comment`, buscar antes `refs/pull/<N>/merge`.
  - `actions/setup-node@v6` com Node 24 e cache npm, igual ao `release.yml` (sem `registry-url`).
  - `npm install -g npm@latest` e `npm ci`.
- [ ] **Step 6: Checar se há changeset pendente.** Mesmo teste do `version.yml` atual: `find .changeset -maxdepth 1 -name '*.md' ! -name 'README.md'`.
  Se não houver, escrever o comentário "sem changeset pendente, nada a publicar" e encerrar com sucesso. Os steps seguintes ficam com `if` nessa saída.
- [ ] **Step 7: Versão, build e publicação.**
  1. `npx changeset version --snapshot pr<N>`.
  2. Ler a versão de `packages/ui/package.json`.
  3. `npx turbo run build --filter=@inmediam/ui`.
  4. `npx changeset publish --tag pr-<N> --no-git-tag`, com `NPM_CONFIG_PROVENANCE: true`.
- [ ] **Step 8: Comentário de sucesso.** Corpo fixo, com os valores interpolados:

  ~~~markdown
  <!-- inmediam-ui-preview -->
  ### 📦 Versão de teste do `@inmediam/ui`

  **`<versão>`**: este PR (head `<head_sha curto>`) aplicado sobre a `main`.

  Para testar no front:

  ```bash
  npm i @inmediam/ui@pr-<N>      # última versão de teste deste PR (rode de novo após novos pushes)
  npm i @inmediam/ui@<versão>    # esta versão, fixa
  ```

  Para voltar: `npm i @inmediam/ui@latest`. Não leve uma versão de teste para a produção do front.

  A tag `pr-<N>` é removida quando o label `preview` sai ou o PR é fechado. Para publicar de novo, faça push com o label ou comente `/preview`.
  ~~~

- [ ] **Step 9: Job `cleanup`.**
  - `if`: `pull_request` do próprio repositório e uma destas:
    - `action == unlabeled` com `label.name == preview`;
    - `action == closed` com o label `preview` presente.
  - Passos: setup-node 24 e `npm install -g npm@latest`. Se `npm view @inmediam/ui dist-tags --json` contiver `pr-<N>`, rodar `npm dist-tag rm @inmediam/ui pr-<N>`.
  - Comentário: "Versão de teste removida: a tag `pr-<N>` saiu do npm. As versões já publicadas continuam no registry, mas só são instaladas pelo número exato."
- [ ] **Step 10: Verificar.**
  - `actionlint .github/workflows/preview.yml`: sem erros.
  - `bash -n .github/scripts/preview-comment.sh` e `shellcheck`, se houver.
  - Simulação local do step 7 no worktree da Task 1, trocando `changeset publish` por `npm publish --dry-run --tag pr-38` dentro de `packages/ui`. Esperado: `+ @inmediam/ui@8.4.0-pr38-…` com a tag `pr-38`.
- [ ] **Step 11: Commitar.** `ci(preview): publica versão de teste do PR com o label preview ou o comentário /preview`.

### Task 3: Release via "Version Packages" e fim do `version.yml`

**Files:**
- Modify: `.github/workflows/release.yml` (inputs do `changesets/action`)
- Delete: `.github/workflows/version.yml`

**Interfaces:**
- Consumes: `npm run version-packages` (Task 1).

- [ ] **Step 1: Implementar.** No step `changesets/action@v2`, adicionar:
  - `version-script: npm run version-packages`;
  - `commit-message: "chore: version packages"`;
  - `pr-title: "chore: version packages"`.

  Manter `publish-script: npm run release` e `NPM_CONFIG_PROVENANCE`. Apagar o `version.yml`.
- [ ] **Step 2: Verificar.** `actionlint .github/workflows/release.yml`: sem erros. Depois, `git grep -n "version.yml"` fora de `docs/superpowers` e do CHANGELOG: só as referências que a Task 4 vai reescrever.
- [ ] **Step 3: Commitar.** `ci(release): abre o PR Version Packages e remove o bump na branch do PR`.

### Task 4: Documentação

**Files:**
- Modify: `CONTRIBUTING.md`
- Modify: `/home/inmediam/Desktop/INMEDIAM.md`, seção "Pacotes npm (sem `release`)". Fora do repositório, sem commit.

- [ ] **Step 1: `CONTRIBUTING.md`, nas seções listadas na spec ("Documentação").**
  - **Repository Overview:** `preview.yml` ("Publishes a preview version of a PR on request") no lugar do `version.yml`. `release.yml` passa a ser "Opens the Version Packages PR and publishes on its merge".
  - **Writing a Changeset:** o aviso diz que `version-packages` roda no PR "Version Packages".
  - **Opening a Pull Request, item 4:** o changeset fica no PR até o merge.
  - **Versioning → "Testing a preview version":**
    - label `preview` ou `/preview` (só a equipe), republicação a cada push com o label;
    - comandos de instalação, remoção da tag;
    - sem versão de teste para fork, nem para PR sem changeset;
    - o build usa o PR aplicado sobre a `main`.
  - **PR Review Process:** sai o commit do bot e o `git pull --rebase`.
  - **Release Process:** merge na `main` → PR "Version Packages" (vários PRs acumulam numa versão) → o merge dele publica na `latest` com provenance. O Storybook publica a cada merge na `main`.
  - **Table of Contents:** ajustar a âncora da seção renomeada.
- [ ] **Step 2: `INMEDIAM.md`.** Trocar o bullet "No `design-system` e no `inmediam_chat`, o workflow `Version` commita…" por dois bullets:
  - `design-system`: versão de teste opcional por PR (label `preview` ou `/preview`, instalada com `npm i @inmediam/ui@pr-<N>`), e o merge na `main` abre o PR "Version Packages", cujo merge publica.
  - `inmediam_chat`: mantém o texto atual.

  Ajustar o bullet do `inmediam_lint` para citar os dois (`inmediam_lint` e `design-system`).
- [ ] **Step 3: Verificar.** `git grep -n -i -E "version\.yml|pull --rebase|commit.*version packages.*branch" -- CONTRIBUTING.md`: nenhum resultado. `grep -n "design-system" /home/inmediam/Desktop/INMEDIAM.md`: mostra o fluxo novo.
- [ ] **Step 4: Commitar.** Só o `CONTRIBUTING.md`: `docs(contributing): descreve as versões de teste e o PR Version Packages`.

### Task 5: Repositório, PR e primeira publicação (até 2026-12-18)

**Files:** nenhum. São operações no GitHub e no npm.

- [ ] **Step 1: Criar o label.** `gh label create preview --color 1D76DB --description "Publica uma versão de teste do @inmediam/ui para este PR"`.
- [ ] **Step 2: Abrir o PR.** Push da branch e PR para a `main`, com o template de descrição usado nos PRs #35 e #36. Como o PR traz o próprio `preview.yml`, o `pull_request` o executa a partir do merge commit. Pôr o label `preview` neste PR.
  Esperado: o run `Preview` passa e o comentário diz "sem changeset pendente, nada a publicar" (Review Focus 3). O `version.yml` antigo ainda roda e não faz nada.
- [ ] **Step 3: Tirar o label do PR deste trabalho.**
  Esperado: o job `cleanup` roda, não encontra `pr-<N>` nas dist-tags, não remove nada e atualiza o comentário.
- [ ] **Step 4: Esperar o merge do usuário.** Depois do merge, conferir o run `Release` na `main`: sucesso e nenhuma publicação nova (`npm view @inmediam/ui dist-tags`: `latest` continua `8.3.1`).
- [ ] **Step 5: Branch padrão e `development`.**
  - `gh api -X PATCH repos/InMediam/design-system -f default_branch=main`.
  - Conferir que nenhum PR aberto aponta para a `development`.
  - `git push origin --delete development` e `git branch -D development`.
  - Esperado: `gh repo view --json defaultBranchRef` retorna `main`.
- [ ] **Step 6: Primeira publicação.**
  1. Label `preview` no **#38**.
  2. Comentar `/preview` no **#37**, para testar o outro gatilho. Esse caminho também põe o label.

  Esperado:
  - dois runs `Preview` com sucesso;
  - `npm view @inmediam/ui dist-tags` mostra `pr-37` e `pr-38`;
  - o #37 tem o label `preview` e a reação 👀 no comentário;
  - cada PR tem o comentário de instalação;
  - `latest` continua `8.3.1`.

  Se o #37 tiver conflito com a `main`, o comentário de conflito aparece. Nesse caso, avisar o usuário e pôr só o label no #37 depois da resolução.
- [ ] **Step 7: Instalação de verdade.** Em `/tmp/claude-1001/s/511669634349/scratchpad/install`, rodar `npm init -y && npm i @inmediam/ui@pr-38`.
  Esperado: instala `8.4.0-pr38-…`.
