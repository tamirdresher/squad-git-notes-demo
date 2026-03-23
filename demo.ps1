#!/usr/bin/env pwsh
# demo.ps1 — Squad Git Notes Demo
# ─────────────────────────────────────────────────────────────────────────────
# Full walkthrough of all scenarios from the Part 7b blog post.
# Creates temp repos, runs all scenarios, cleans up.
#
# Blog post: https://tamirdresher.github.io/blog/2026/03/23/scaling-ai-part7b-git-notes
# ─────────────────────────────────────────────────────────────────────────────

[CmdletBinding()]
param(
    [switch]$SkipCleanup,
    [string]$Scenario = "all"
)

$ErrorActionPreference = "Stop"

$banner = @"

╔══════════════════════════════════════════════════════════╗
║  Squad Git Notes Demo                                    ║
║  The Invisible Layer: Git Notes for AI Agent State       ║
║                                                          ║
║  Blog: tamirdresher.github.io (Part 7b)                  ║
╚══════════════════════════════════════════════════════════╝

Three scenarios from the blog post, running live:
  1. The Rejected Feature   — rejected decisions stay out of permanent state
  2. The Universal Truth    — universal changes survive even rejected PRs
  3. The Valuable Failure   — research preserved after branch deletion
  4. Multi-Agent Namespaces — per-agent namespaces prevent overwrite conflicts

"@

Write-Host $banner -ForegroundColor White

$workspaceBase = Join-Path $env:TEMP "squad-git-notes-demo-$(Get-Date -Format 'yyyyMMddHHmmss')"
Write-Host "Working directory: $workspaceBase" -ForegroundColor DarkGray
New-Item -ItemType Directory -Path $workspaceBase -Force | Out-Null

$scenarioDir = $PSScriptRoot
if (-not (Test-Path "$scenarioDir\scenarios\shared.ps1")) {
    # If running from repo root
    $scenarioDir = Join-Path $PSScriptRoot "."
}

$passed = 0
$failed = 0

function Run-Scenario ([string]$Script, [string]$Name) {
    try {
        & "$scenarioDir\scenarios\$Script" -WorkspaceBase $workspaceBase
        $script:passed++
    } catch {
        Write-Host ""
        Write-Host "  ✗ SCENARIO FAILED: $Name" -ForegroundColor Red
        Write-Host "  Error: $_" -ForegroundColor Red
        $script:failed++
    }
}

try {
    switch ($Scenario.ToLower()) {
        "1" { Run-Scenario "01-rejected-feature.ps1"     "Rejected Feature"      }
        "2" { Run-Scenario "02-universal-truth.ps1"      "Universal Truth"       }
        "3" { Run-Scenario "03-valuable-failure.ps1"     "Valuable Failure"      }
        "4" { Run-Scenario "04-multi-agent-namespaces.ps1" "Multi-Agent Namespaces" }
        default {
            Run-Scenario "01-rejected-feature.ps1"       "Rejected Feature"
            Run-Scenario "02-universal-truth.ps1"        "Universal Truth"
            Run-Scenario "03-valuable-failure.ps1"       "Valuable Failure"
            Run-Scenario "04-multi-agent-namespaces.ps1" "Multi-Agent Namespaces"
        }
    }
} finally {
    Write-Host ""
    Write-Host ("═" * 60) -ForegroundColor White
    if ($failed -eq 0) {
        Write-Host "  ✓ ALL $passed SCENARIO(S) PASSED" -ForegroundColor Green
    } else {
        Write-Host "  ✗ $failed FAILED, $passed PASSED" -ForegroundColor Red
    }
    Write-Host ("═" * 60) -ForegroundColor White

    if (-not $SkipCleanup) {
        Remove-Item $workspaceBase -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  Temp workspace cleaned up." -ForegroundColor DarkGray
    } else {
        Write-Host "  Temp workspace kept at: $workspaceBase" -ForegroundColor DarkGray
    }
}
