# Versões de teste por PR e release via "Version Packages"

Data: 2026-12-16 · Repositório: `InMediam/design-system` · Pacote: `@inmediam/ui`

## Intenção

A 8.2.0 chegou à `latest` sem ter sido aprovada, porque hoje o merge de um PR na `main`
publica na hora e não existe forma de testar o pacote num front antes do merge. O novo
fluxo separa as duas coisas:

- **Testar** acontece no PR, sob demanda: quem abriu o PR escolhe quando publicar uma
  versão de teste e instala no front pela tag do PR.
- **Publicar na `latest`** só acontece depois do review, com um clique explícito: o merge
  na `main` abre (ou atualiza) um PR "Version Packages", e o merge dele publica.

## Objetivos

- Nenhum PR para a `main` publica na `latest`.
- Versão de teste publicada **só quando alguém pede**, de duas formas: o label `preview`
  no PR ou um comentário `/preview` de alguém da equipe.
- Enquanto o label `preview` estiver no PR, cada novo push republica a versão de teste.
- O workflow comenta no PR como instalar a versão de teste no front (um único comentário,
  atualizado a cada publicação).
- Ao tirar o label, ou quando o PR é mergeado ou fechado, a tag `pr-<N>` sai do npm.
- O merge na `main` abre ou atualiza o PR "Version Packages". O merge desse PR publica
  na `latest` com provenance.
- A `main` vira a branch padrão do GitHub e a `development` é apagada.

## Não objetivos

- Apagar as versões de teste do npm. O OIDC não cobre `unpublish` nem `deprecate`; sem a
  tag, a versão continua existindo, mas só é instalada por quem digitar o número exato.
- Versão de teste para PRs de fork.
- Promover a versão de teste a `latest` (ver [Decisões](#decisões)).

## Anti-objetivos

- Qualquer caminho em que código não aprovado chegue à `latest`.
- Versão de teste publicada automaticamente em todo PR (PRs não-draft ainda podem ser WIP).
- Código de um fork publicado com o login do npm da InMediam.

## Restrições

- **Prazo:** o trusted publisher do `preview.yml` já foi cadastrado no npmjs.com e expira
  se não fizer a primeira publicação com sucesso até **2026-12-18**. Depois disso precisa
  ser apagado e recriado.
- **Permissões no npm (trusted publishing):** o pacote aceita até 10 cadastros, então o
  do `release.yml` continua valendo ao lado do novo. O cadastro do `preview.yml` precisa de
  **Allow npm publish** e **Allow npm dist-tag**. Este segundo vem desligado por padrão e
  é o que permite o `npm dist-tag rm`. Situação confirmada: os dois estão marcados e o
  cadastro **não tem environment**, então o job não declara nenhum.
- **npm CLI:** OIDC para `dist-tag` exige npm ≥ 11.21.0 (linha 11) ou ≥ 12.2.0 (linha 12).
  O workflow atualiza o npm antes de publicar.
- **`repository.url`** do `packages/ui/package.json` precisa bater com
  `https://github.com/InMediam/design-system` (já bate).
- **`issue_comment` roda o workflow da branch padrão.** O comentário `/preview` só funciona
  depois que o `preview.yml` estiver na `main` *e* a `main` for a branch padrão.
- **Eventos gerados pelo `GITHUB_TOKEN` não disparam workflows.** Um label adicionado pelo
  bot não dispara o `pull_request: labeled`, e o PR "Version Packages" aberto pelo bot não
  dispara outros workflows.
- **Pré-release no npm exige `--tag`**: sem ela, `npm publish` recusa (ou moveria a
  `latest`, nas versões antigas). Toda publicação de teste usa `--tag pr-<N>`.
- **Changesets 3.0.3** já suporta `snapshot.useCalculatedVersion` e
  `snapshot.prereleaseTemplate` no `.changeset/config.json`.
- O repositório é **público**.
- A `main` **não tem proteção** nem checks obrigatórios (`protected: false`). Apagar o
  `version.yml` não bloqueia nada, e o PR "Version Packages" pode ser mergeado mesmo sem
  workflows rodando nele. Exigir aprovação na `main` é recomendado, mas fica fora deste
  trabalho.

## Abordagens

### Depois do merge na `main`

1. **Publicar direto no merge**: o bot commita `chore: version packages` na `main` e
   publica. Descartada: o bot passa a fazer push direto na `main`, o que conflita com
   exigir aprovação para entrar na `main`.
2. **PR "Version Packages"** (escolhida): o `changesets/action`, que o `release.yml` já
   usa, abre um PR com o bump e o CHANGELOG; o merge dele publica. Ninguém faz push direto
   na `main`, vários PRs saem numa versão só e publicar vira um clique explícito. Custa um
   merge a mais. É também como o `inmediam_lint` funciona.
3. **Manter o bump no PR** (como hoje). Descartada: o bump consome os changesets na
   branch, então o snapshot do Changesets não funciona, e PRs paralelos continuam
   brigando pela mesma versão no `package.json` e no CHANGELOG.

### Gatilho da versão de teste

1. **Label `preview`**: visível no PR, um clique, vale para draft. Republica a cada push.
2. **Comentário `/preview`**: rápido de digitar, mas exige checar quem comentou.
3. **Botão manual na aba Actions**: escondido, longe do PR. Descartada.

Escolhido: **label e comentário, os dois** (1 + 2), convergindo para o mesmo estado: o
comentário publica e põe o label, então "label presente = versão de teste ativa".

## Design

### `preview.yml` (novo)

Eventos:

- `pull_request` (qualquer base): `labeled`, `synchronize`, `reopened`. `pull_request_target` (qualquer base): `unlabeled`, `closed`, só para a limpeza.
- `issue_comment`: `created`.

**Publicar** quando:

- `labeled` com o label `preview`; ou
- `synchronize` / `reopened` com o label `preview` presente; ou
- comentário em PR cujo corpo começa com `/preview`, de autor com `author_association`
  `OWNER`, `MEMBER` ou `COLLABORATOR`.

Em todos os casos, só se o PR vier do próprio repositório (head repo == base repo) e
estiver aberto. Para o comentário isso é obrigatório: o `issue_comment` roda com
`id-token: write` mesmo em PR de fork.

Passos de publicação:

1. Se veio de comentário: reagir ao comentário (👀) e adicionar o label `preview` ao PR.
   Como o label vem do bot, ele não dispara outro run: este mesmo run publica.
2. Checkout do **merge commit do PR** (`refs/pull/<N>/merge`, ou `github.sha` no
   `pull_request`): o PR aplicado sobre a `main` atual. Assim a versão de teste usa o
   `.changeset/config.json` e a versão base da `main`, mesmo em branches criadas antes
   desta mudança, e representa o que vai entrar depois do merge. Se o PR tiver
   conflito (sem merge ref), o comentário do PR avisa e o run para. No
   `pull_request`, o run usa o merge commit do evento, então um push posterior gera
   outro run (e cancela este, pela concorrência).
3. Node 24, atualizar o npm para a última versão, `npm ci`.
4. Se não houver changeset pendente: atualizar o comentário do PR dizendo que não há o
   que publicar e parar com sucesso.
5. `changeset version --snapshot pr<N>`: gera algo como `8.4.0-pr37-<commit>`.
6. Build do `@inmediam/ui` e `changeset publish --tag pr-<N> --no-git-tag`.
7. Criar ou atualizar um único comentário no PR (identificado por um marcador HTML), com:
   - a versão publicada e o commit;
   - `npm i @inmediam/ui@pr-<N>` (acompanha o PR) e a versão exata (fixa);
   - como voltar: `npm i @inmediam/ui@latest`;
   - aviso de que a tag sai quando o label é removido ou o PR fecha.

**Limpar** quando `unlabeled` (label `preview`) ou `closed`:

- `npm dist-tag rm @inmediam/ui pr-<N>`, tolerando tag inexistente.
- Atualizar o comentário do PR dizendo que a versão de teste foi removida.
- Só para PRs do próprio repositório (fork não tem OIDC no `pull_request`).

Permissões: `id-token: write`, `contents: read`, `pull-requests: write`, `issues: write`.
Concorrência por PR (`preview-<N>`), cancelando publicação em andamento quando chega outra.

### `.changeset/config.json`

```json
"snapshot": {
  "useCalculatedVersion": true,
  "prereleaseTemplate": "{tag}-{datetime}"
}
```

### `release.yml` (ajuste)

- Continua com `changesets/action@v2` no push para a `main`. Com changesets pendentes,
  abre ou atualiza o PR "Version Packages"; sem changesets pendentes e com versão nova,
  publica.
- O passo de versão passa a sincronizar o `package-lock.json` (o que o `version.yml` faz
  hoje), via script `version-packages`: `changeset version` seguido de
  `npm install --package-lock-only --ignore-scripts --no-audit --no-fund`.
- Título e commit do PR: `chore: version packages`.

### `version.yml`

Apagado: o bump deixa de acontecer na branch do PR.

### Repositório

- Branch padrão → `main`; apagar `development` (não tem nenhum commit fora da `main`).
- Criar o label `preview`.
- Conferir em Settings → Actions → General se o GitHub Actions pode criar PRs (necessário
  para o "Version Packages"). Não consegui ler essa configuração pela API.

### Documentação

- `CONTRIBUTING.md`:
  - Repository Overview: árvore de workflows (`preview.yml` no lugar do `version.yml`).
  - Writing a Changeset: o aviso sobre não rodar `version-packages` localmente passa a
    falar do PR "Version Packages".
  - Opening a Pull Request: o changeset fica no PR até o merge; não há mais commit do bot
    na branch.
  - Versioning → vira "Testing a preview version": label `preview` ou `/preview`, como
    instalar no front, quando a tag sai, sem versão de teste para fork.
  - PR Review Process: sem `chore: version packages` na branch; sem `git pull --rebase`.
  - Release Process: merge na `main` abre/atualiza o "Version Packages"; o merge dele
    publica.
- `README.md`: só aponta para o CONTRIBUTING; não muda.
- `INMEDIAM.md` (fora do repositório, em `/home/inmediam/Desktop`): no `design-system`,
  o fluxo de versão passa a ser o do PR "Version Packages", com a versão de teste.

## Decisões

- **Pré-release não vira `latest` no merge** (confirmado). A versão
  de teste foi gerada a partir da branch do PR, não da `main` depois do merge. Se outro PR
  entrou antes, o código publicado não é o que está na `main`. Com o "Version Packages",
  vários PRs saem numa versão só, que nenhum snapshot representa. E uma `latest` com
  sufixo `-pr37-<commit>` ficaria gravada no `package.json` dos fronts. O caminho para a
  `latest` é sempre o merge do "Version Packages".
- **Comentário também põe o label** (decisão do Claude): um estado só para saber se a
  versão de teste está ativa, e a limpeza no fechamento funciona igual nos dois casos.
- **Build a partir do merge commit do PR** (decisão do Claude): ver passo 2 da publicação.
- **PRs empilhados** (decidido em 2026-12-16): o workflow vale para PRs com qualquer base. A
  versão de teste é o PR aplicado sobre a própria base (num stack `main` ← `branch_1` ←
  `branch_2`, o stack inteiro), e o comentário diz qual é a base. A limpeza também vale
  para qualquer base, senão uma tag publicada por `/preview` num stack nunca sairia.
- **Formato da versão** (decidido em 2026-12-16): `<calculada>-pr<N>-<commit curto do PR>-<data
  e hora UTC>`, via `--snapshot pr<N>-<commit curto>` e `prereleaseTemplate: "{tag}-{datetime}"`.
  O commit é o que aparece no PR (não o merge commit temporário), e a data garante um
  número novo quando só a base andou.
- **Docs (Storybook) continuam publicando a cada merge na `main`** (decisão do Claude):
  sem mudança no `deploy-docs.yml`.

## Transição

- PRs abertos que já têm um `chore: version packages` do workflow antigo levariam o bump
  direto para a `main`, e o `release.yml` publicaria no merge, sem "Version Packages".
  Antes do merge, esses PRs precisam descartar o commit de bump e manter os changesets.
  O PR #37 (draft) ainda não tem esse commit.
- **#37 e #38** já foram redirecionados da `development` para a `main` (2026-12-16), o que
  libera apagar a `development` sem fechá-los. São **alternativas concorrentes** para a
  mesma tarefa (1gannvdrerm), não uma a continuação da outra. Como cada PR tem a própria
  tag (`pr-37`, `pr-38`), dá para publicar as duas e comparar no front lado a lado.
- **Primeira publicação até 2026-12-18:** depois do merge deste trabalho, pôr o label
  `preview` no #38 (`fix/1gannvdrerm-contraste-v1`, changesets `minor` pendentes, já sobre
  a `main` atual) e conferir a publicação `8.4.0-pr38-<commit>`.

## Secrets

- `NPM_TOKEN`: apagado do repositório em 2026-12-16 (nenhum workflow usava). Falta
  revogar o token no npmjs.com, o que só o dono do token pode fazer.
- Depois que o fluxo estiver rodando: ligar "Require two-factor authentication and
  disallow tokens" no pacote (não afeta o OIDC).

## Fica com quem implementar

- Formato exato do comentário do PR e do marcador.
- Como detectar changeset pendente (`changeset status` ou listar `.changeset/*.md`).
- Se o passo de limpeza deve rodar quando o PR fecha sem nunca ter tido o label (pode
  checar se a tag existe antes, ou simplesmente tolerar o erro).

## Revisão pós-merge (2026-12-16)

O que os primeiros testes reais mostraram, e o que mudou (substitui o que contradiz acima):

- **O npm recusa o login (OIDC) vindo de `issue_comment` e `pull_request_target`.** O
  `/preview` falhou com `ENEEDAUTH`, e o GitHub também bloqueia `pull_request_target` em
  repositório público por padrão. Decisão do usuário: **só o label `preview`**, sem
  comando por comentário.
- **Limpeza:** `pull_request` com `unlabeled`/`closed`. Como o `pull_request` não dispara em
  PR com conflito, uma **varredura diária** (`schedule`, também disparável à mão por
  `workflow_dispatch`) remove `preview-<N>` de PR fechado ou sem label e as tags
  `pr-<N>` do formato anterior.
- **Formato (decisão do usuário):** `<calculada>-preview-<PR>.<n>`, com `n` = 1, 2, 3… por
  PR, e tag `preview-<PR>`. O npm não deixa reaproveitar um número, então `n` é obrigatório.
  O contador fica no comentário do PR (`<!-- preview-count: n -->`); o maior número já
  publicado no npm entra como segurança. Número repetido passa a ser erro.
- O merge commit de teste de PR em draft não é recalculado quando a base anda; um push na
  branch resolve (aconteceu com #37 e #38 depois do merge do #39).
