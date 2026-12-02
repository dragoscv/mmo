// Root test-workspace entry point. Unit tests live in each package beside its own
// `vitest.config.ts`; listing those projects here gives one command from the
// repository root —
//
//     pnpm exec vitest run
//
// — alongside the per-package `pnpm test`. Add a package here only once it ships a
// `vitest.config.ts` and tests; a project with no tests would otherwise make the
// whole run fail. `test.projects` is Vitest 5's replacement for the removed
// standalone `vitest.workspace` file.
import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    projects: [
      "apps/web",
      "apps/live/desktop",
      "packages/ui",
      "server",
    ],
  },
});
