# Contributing to InMediam Design System

Thank you for your interest in contributing! This document explains everything you need to know to get your changes into the project — from setting up your environment to getting your PR merged and published.

## Table of Contents

- [Contributing to InMediam Design System](#contributing-to-inmediam-design-system)
  - [Table of Contents](#table-of-contents)
  - [Repository Overview](#repository-overview)
  - [Setting Up Locally](#setting-up-locally)
  - [Branching Strategy](#branching-strategy)
  - [Making Changes](#making-changes)
  - [Writing a Changeset](#writing-a-changeset)
  - [Opening a Pull Request](#opening-a-pull-request)
  - [Testing a Preview Version](#testing-a-preview-version)
  - [PR Review Process](#pr-review-process)
  - [Release Process](#release-process)
  - [Commit Conventions](#commit-conventions)
  - [Reporting Bugs](#reporting-bugs)
  - [Suggesting Features](#suggesting-features)

---

## Repository Overview

This is a monorepo managed with [Turborepo](https://turbo.build/repo) and npm workspaces.

```
design-system/
├── packages/
│   ├── ui/          # @inmediam/ui — the published component library
│   └── docs/        # Storybook documentation site
├── .changeset/      # Pending changeset files (created by contributors, consumed by CI)
├── .github/
│   └── workflows/
│       ├── preview.yml       # Publishes a preview version of a PR on request
│       ├── release.yml       # Opens the Version Packages PR and publishes on its merge
│       └── deploy-docs.yml   # Deploys Storybook to GitHub Pages on merge to main
└── package.json
```

The source for all components lives in `packages/ui/src/components/ui/`. The Storybook stories live in `packages/docs/`.

---

## Setting Up Locally

**Requirements:** Node.js 24 LTS and npm 10+.

1. Fork and clone the repository

```bash
git clone https://github.com/<your-username>/design-system.git
cd design-system
```

2. Install dependencies

```bash
npm install
```

3. Start Storybook

```bash
cd packages/docs
npm run dev
```

Storybook will be available at `http://localhost:6006`. It hot-reloads as you edit components.

4. Build all packages

```bash
npm run build
```

---

## Branching Strategy

Always create a branch from the latest `main`:

```bash
git checkout main
git pull origin main
git checkout -b feat/my-feature
```

Use the following prefixes for branch names:

| Prefix | Use for |
|--------|---------|
| `feat/` | New components or features |
| `fix/` | Bug fixes |
| `refactor/` | Refactoring without behavior changes |
| `docs/` | Documentation-only changes |
| `chore/` | Maintenance, dependencies, config |

Examples: `feat/tooltip-component`, `fix/button-disabled-state`, `docs/update-getting-started`.

---

## Making Changes

All components live in `packages/ui/src/components/ui/`. When adding or modifying a component:

- **Component file:** `packages/ui/src/components/ui/MyComponent.tsx`
- **Story file:** `packages/docs/src/stories/MyComponent.stories.tsx`
- **Exports:** make sure the component is exported from `packages/ui/src/index.tsx`
- **Refs:** the library targets React 19, so `ref` is a regular prop. Don't use `React.forwardRef`; type props with `React.ComponentProps<'div'>` or `React.ComponentProps<typeof Primitive.Root>` and let `ref` flow through `...props`

When writing stories, follow the existing patterns in `packages/docs/src/stories/`. Each story should demonstrate the main variants and states of the component.

Before pushing, run `npm run format` (ESLint with the `@inmediam/lint` style and Prettier, applied with `--fix`) and `npm run lint` from the root. Both run in `ui` and `docs` through Turborepo.

---

## Writing a Changeset

Every PR that modifies a package must include a changeset. A changeset is a short file that describes what changed and what kind of version bump it requires. It is what drives the automated versioning and release process.

Run this from the root of the repository:

```bash
npm run changeset
```

Follow the interactive prompts:

1. **Select the package(s) affected** — typically `@inmediam/ui`
2. **Choose the bump type:**
   - `patch` — bug fixes, internal refactoring, no API changes
   - `minor` — new components or features, backwards compatible
   - `major` — breaking changes to existing APIs or components
3. **Write a short summary** — this will appear in `CHANGELOG.md`. Write it in English, in the imperative mood, describing what changed from a consumer's perspective.

**Good changeset descriptions:**
```
Add Tooltip component with light and dark variants
Fix Button disabled state not applying correct cursor style
Add `size` prop to Avatar component
```

**Avoid:**
```
some changes
fix stuff
update
```

Commit the generated file in `.changeset/` together with your code changes.

> **Do not run `npm run version-packages` yourself.** Applying the changesets is CI's job: it runs in the **Version Packages** PR after your PR is merged — see [Release Process](#release-process). Running it locally consumes the changeset file before it ever reaches `main`, and breaks the preview version of your PR.

> PRs without a changeset will not trigger a package release. This is fine for `docs/` or `chore/` changes, but required for any change that affects the published `@inmediam/ui` package.

---

## Opening a Pull Request

1. Push your branch to GitHub

```bash
git push origin feat/my-feature
```

2. Open a Pull Request against `main` on GitHub.

3. Fill in the PR description with:
   - **What changed** and why
   - A **screenshot or recording** if the change is visual
   - Any relevant **issue number** (e.g. `Closes #42`)

4. Make sure your changeset (`.changeset/*.md`) is part of the diff. It stays in your PR until the merge; CI never commits to your branch.

5. Need to try the change in a front before it's approved? Publish a [preview version](#testing-a-preview-version).

---

## Testing a Preview Version

Merging into `main` never publishes to `latest` by itself (see [Release Process](#release-process)). To try a change in a front **before** the PR is approved, publish a preview version of the PR to npm. Nothing is published unless you ask for it, so a PR that is still a work in progress stays quiet.

**To ask for a preview, add the `preview` label to the PR.** The **Preview** workflow (`.github/workflows/preview.yml`) then:

1. Builds your PR **merged with its base branch**, so the preview is what would land after the merge
2. Turns the pending changesets into a preview version numbered per PR: `8.4.0-preview-38.1`, then `8.4.0-preview-38.2` after the next push, and so on
3. Publishes it to npm under the **`preview-<number>`** dist-tag, never under `latest`
4. Comments on the PR with the install commands

While the label stays on the PR, every push publishes a new preview. To use it in a front:

```bash
npm i @inmediam/ui@preview-38           # latest preview of PR #38 (run again after new pushes)
npm i @inmediam/ui@8.4.0-preview-38.2   # one specific preview
npm i @inmediam/ui@latest               # back to the released version
```

Never ship a preview version to a front's production branch.

**Fronts that also use `@inmediam/chat`** (`inmediam_front`, `inmediam_clientes`): `npm ci` rejects the preview with `ERESOLVE`, because the chat's peer range `^8.0.0` does not match prerelease versions (semver rule). While the front uses the preview, add this to its `package.json`, and remove it when going back to `latest`:

```json
"overrides": { "@inmediam/chat": { "@inmediam/ui": "$@inmediam/ui" } }
```

It makes the chat use the front's own `@inmediam/ui`. Don't keep it permanently: it would also hide a real incompatibility (a future major of `@inmediam/ui` against the chat's peer range).

**Removing the label, or merging or closing the PR, removes the `preview-<number>` tag.** The preview versions themselves stay on the registry, but nobody gets them without typing the exact version.

> **Things to know:**
> - A PR without a pending changeset has nothing to publish; the workflow says so in the PR comment.
> - A PR that conflicts with its base branch is skipped without a comment: GitHub does not run pull request workflows while there is a conflict. Solve the conflict and push.
> - A tag left behind by a PR closed while it had a conflict is removed by a daily sweep (also available as a manual run of the **Preview** workflow in the Actions tab).
> - **Stacked PRs work.** For `main` ← `branch_1` ← `branch_2`, the preview of the `branch_2` PR is `branch_2` merged into `branch_1`: the whole stack. Once `branch_1` is merged and deleted, GitHub retargets the `branch_2` PR to `main` and the next previews build on `main`.
> - Fork PRs are never previewed: the workflow only publishes branches of this repository.
> - The PR comment keeps the preview counter in a hidden `preview-count` line. Don't edit it.

---

## PR Review Process

- A maintainer will review your PR and may request changes.
- CI will run automatically and must pass before merging.
- Reviewers and QA can test the change in a front through a [preview version](#testing-a-preview-version).
- Once approved, a maintainer will merge the PR into `main`. CI never pushes to your branch, so there is no version commit to pull.
- Merging does not publish yet: it adds your changes to the **Version Packages** PR (see below).

**Please be patient.** We review PRs as quickly as we can. If a review is taking longer than expected, feel free to leave a comment on the PR.

---

## Release Process

Publishing to `latest` takes two merges, so it is always an explicit decision:

1. **Merge the PR into `main`.** The **Release** workflow (`release.yml`) sees the pending changesets and opens, or updates, a PR called **`chore: version packages`**. That PR runs `npm run version-packages`: it consumes the changesets, bumps the `package.json` version, writes the `CHANGELOG.md` entries, and syncs `package-lock.json`. Several merged PRs accumulate in the same Version Packages PR and go out as one version.
2. **Merge the Version Packages PR.** With no changesets left, the **Release** workflow builds the packages and publishes `@inmediam/ui` to npm under `latest`, with provenance.

After each merge, the **Release** workflow comments on the merged PR with the next steps: a PR with a changeset gets the `aguardando-publicacao` label and a note pointing to the Version Packages PR; when the version is published, that comment is updated with the version number and the label is removed. A PR without a changeset gets a short note saying it produces no new version.

**After a version is published**, update the projects that depend on `@inmediam/ui` (`inmediam_front`, `inmediam_clientes`, `vistoriador`, `inmediam_chat`) with `npm i @inmediam/ui@latest`, following each project's normal flow, and replace any preview version (`-preview-`) still in use. The list of projects lives in `CONSUMERS` in `release.yml`.

Every merge into `main` also runs **Deploy docs** (`deploy-docs.yml`), which builds Storybook and deploys it to GitHub Pages.

You never need to manually bump versions, edit changelogs, or trigger a publish step.

---

## Commit Conventions

We use [Conventional Commits](https://www.conventionalcommits.org/). Each commit message should follow this format:

```
<type>(<scope>): <short description>
```

**Types:**

| Type | When to use |
|------|-------------|
| `feat` | A new component or feature |
| `fix` | A bug fix |
| `refactor` | Code change that neither fixes a bug nor adds a feature |
| `docs` | Documentation only |
| `chore` | Build, tooling, config, or dependency updates |
| `test` | Adding or updating tests |

**Examples:**

```
feat(tooltip): add Tooltip component with dark and light modes
fix(button): resolve disabled cursor not applied on Safari
docs(readme): update installation instructions
chore(deps): update storybook to v8
```

Keep the subject line under 72 characters. Use the body for additional context when needed.

---

## Reporting Bugs

Open a [GitHub Issue](https://github.com/inmediam/design-system/issues/new) and include:

- A clear title describing the problem
- The component name and version of `@inmediam/ui` you're using
- Steps to reproduce the issue
- Expected vs actual behavior
- Browser/environment details if relevant
- A minimal reproduction (CodeSandbox or similar) if possible

---

## Suggesting Features

Open a [GitHub Issue](https://github.com/inmediam/design-system/issues/new) with the `enhancement` label and include:

- A description of the problem you're trying to solve
- What the proposed solution looks like
- Any alternatives you've considered

For large proposals (new component families, design system overhauls), consider starting a GitHub Discussion first to gather feedback before filing an issue.
