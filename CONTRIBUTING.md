# Contributing to MixAI (MMO)

MixAI (ex "MMO — Multi Media Organizer") is a self-hosted media suite. The core —
MixAI Server (`server/`) and the web app (`apps/web/`) — is **AGPL-3.0**; the client
SDK (`packages/sdk/`) is **MIT**; the hosted MixAI cloud and Pro features are covered
by the commercial licence in [`COMMERCIAL-LICENSE.md`](COMMERCIAL-LICENSE.md). See
[ADR-0007](docs/adr/0007-licensing-agpl-core-mit-sdk.md) and
[`docs/legal/license-policy.md`](docs/legal/license-policy.md). By opening a pull
request you agree that your contribution is licensed under the same terms.

Read [`AGENTS.md`](AGENTS.md) first — it is the brief every contributor (human or
agent) is expected to read. Per-area rules live in
[`.github/instructions/`](.github/instructions/), multi-step procedures in
[`.github/skills/`](.github/skills/), and background in [`docs/`](docs/).

## Setup

- **Toolchain** — Node 24 and **pnpm** only (never npm or yarn). The root
  `package.json` pins `packageManager: pnpm@12.18.0` (`corepack enable` picks it up).
- **Per-app lockfiles** — `.npmrc` sets `shared-workspace-lockfile=false`, so every
  app/package keeps its own `pnpm-lock.yaml`. Add a dependency **inside the app**:
  `pnpm -C apps/web add <pkg>` (the root install is broken by the extension store
  entry). CI installs with `--frozen-lockfile`.
- **Environment** — the root [`.env.example`](.env.example) lists every variable the
  repo reads (names only); `apps/web/.env.example` and `apps/gateway/.env.example` are
  the two detailed, commented lists. The web app validates its whole server
  environment at boot in `apps/web/src/lib/env.ts`.
- **Database** — the web app's `apps/web/.env.local` `DATABASE_URL` is **PRODUCTION**
  (GCP Cloud SQL). Run `pnpm -C apps/web db:status` first; never run `db:migrate`
  "to see".

## Scripts

| Command                                                     | What it does                                                        |
| ----------------------------------------------------------- | ------------------------------------------------------------------- |
| `pnpm typecheck` / `pnpm lint` / `pnpm test` / `pnpm build` | recursive across the workspace (`--no-bail`)                        |
| `pnpm -C apps/web test` / `pnpm -C apps/web e2e`            | web unit tests (Vitest) / e2e (Playwright)                          |
| `pnpm exec vitest run`                                      | the aggregated Vitest suite from the repo root (root `vitest.config.ts`) |
| `pnpm tokens:build`                                         | regenerate design tokens + their app mirrors                        |
| `pnpm -C apps/web db:status` / `db:migrate`                 | Drizzle migrations (prod!)                                          |

Long builds go through the serialised wrapper — a bare `pnpm build` is refused by a
hook:

```powershell
pwsh -NoProfile -File "$env:USERPROFILE\.copilot\hooks\run-build.ps1" -Command 'pnpm --filter <pkg> build'
```

## Before you open a PR

1. **Run the verifying command and read its output** — `pnpm typecheck`, `pnpm lint`
   and `pnpm test` must pass. A change is not done until you have seen it pass.
2. **Conventional Commits** — `type(scope): subject`, imperative, lower-case. The
   allowed types and scopes are declared in
   [`commitlint.config.mjs`](commitlint.config.mjs) and enforced by
   `.husky/commit-msg`.
3. **Bump what you touch** — files under `apps/web/`, `apps/extension/` or the shared
   packages must bump their own `package.json` version (husky
   `apps/web/scripts/check-version.mjs`, `apps/extension/scripts/check-version.mjs`,
   `scripts/check-version-generic.mjs`).
4. **Update the changelog** — add an entry to [`CHANGELOG.md`](CHANGELOG.md) when a
   release-facing behaviour changes.
5. **Stage explicit paths only** — several agents share this clone; never
   `git add -A` / `.` / `commit -a`.

## Reporting bugs and security issues

- Bugs and feature requests go through GitHub issues.
- **Do not open a public issue for a security problem.** Report it privately to the
  maintainer (the repository owner on GitHub); never file it as a public issue.

## Where the deeper docs live

[`docs/README.md`](docs/README.md) is the index; [`AGENTS.md`](AGENTS.md) maps the
surfaces, [`docs/arhitectura/`](docs/arhitectura/) the architecture and gates,
[`docs/adr/`](docs/adr/) the decision records, and
[`docs/legal/license-policy.md`](docs/legal/license-policy.md) the licence policy.
