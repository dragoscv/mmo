<#
Land gate for the mmo (MixAI) repo - the `landGate.mmo` entry in agentq-config.json.

Why it exists: agentq runs the land gate in a freshly reset slot and installs deps only
when the topic's diff touches pnpm-lock.yaml, so a bare slot has NO node_modules.

Why a PER-PACKAGE install rather than `pnpm install --frozen-lockfile` at the root: mmo is a
multi-lockfile workspace (pnpm-workspace.yaml: sharedWorkspaceLockfile:false, every project
keeps its own lockfile) and its root install is unusable - all three verified in a bare slot
on 2026-12-01:
  * pnpm install --frozen-lockfile                    -> ERR_PNPM_IGNORED_BUILDS (esbuild)
  * + --config.strictDepBuilds=false                  -> "overrides configuration doesn't match
                                                          the value found in the lockfile"
  * + --ignore-scripts                                -> ERR_PNPM_IGNORED_BUILDS again
The supported install is per package - exactly what the repo's own CI does (web-ci installs
apps/web and then each packages/*).

The gate mirrors the web-ci `web` job's checks that need no production build: oxlint,
typecheck and unit tests (build / bundle-budget are deliberately left out of a land slot).
Exit 0 = the branch may land. Non-zero = it may not.
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'

# This script lives at <repo>\scripts\land_gate.ps1, so the repo root is its own
# grandparent directory - resolved from the SCRIPT location, never the caller's cwd.
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
Write-Host "land_gate: repo root $root"

$web = Join-Path $root 'apps\web'
$packagesDir = Join-Path $root 'packages'

# Prerequisite: apps/web and every packages/* project need their own node_modules
# (apps/web consumes packages/* through tsconfig paths).
if (-not (Test-Path (Join-Path $web 'node_modules'))) {
    Write-Host 'land_gate: node_modules missing - installing (per-package, --frozen-lockfile --prefer-offline)'
    pnpm -C $web install --frozen-lockfile --prefer-offline
    if ($LASTEXITCODE -ne 0) {
        Write-Host "land_gate: INSTALL FAILED (apps/web) ($LASTEXITCODE)"
        exit $LASTEXITCODE
    }
    foreach ($d in (Get-ChildItem $packagesDir -Directory)) {
        if (Test-Path (Join-Path $d.FullName 'package.json')) {
            Write-Host "land_gate: install packages/$($d.Name)"
            pnpm -C $d.FullName install --frozen-lockfile --prefer-offline
            if ($LASTEXITCODE -ne 0) {
                Write-Host "land_gate: INSTALL FAILED (packages/$($d.Name)) ($LASTEXITCODE)"
                exit $LASTEXITCODE
            }
        }
    }
    Write-Host 'land_gate: install OK'
} else {
    Write-Host 'land_gate: node_modules present - skipping install'
}

# The web-ci `web` job checks that need no build, in CI order.
foreach ($phase in @('lint:ox', 'typecheck', 'test')) {
    Write-Host "land_gate: pnpm -C apps/web $phase"
    pnpm -C $web $phase
    if ($LASTEXITCODE -ne 0) {
        Write-Host "land_gate: $($phase.ToUpper()) FAILED ($LASTEXITCODE)"
        exit $LASTEXITCODE
    }
}

Write-Host 'land_gate: PASS'
exit 0
