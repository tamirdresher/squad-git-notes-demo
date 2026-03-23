#!/usr/bin/env pwsh
# scenarios/02-universal-truth.ps1
# ─────────────────────────────────────────────────────────────────────────────
# SCENARIO 2: The Universal Truth
#
# Seven discovers a routing rule update while working on feature/docs-overhaul.
# The routing change is a universal truth — it should survive even if the docs
# PR is rejected.
#
# Solution: Write universal truths DIRECTLY to the state repo (not as git notes
# on the feature branch). Git notes are for commit-scoped context; universal
# truths belong in the permanent state layer.
#
# Blog post: https://tamirdresher.github.io/blog/2026/03/23/scaling-ai-part7b-git-notes
# ─────────────────────────────────────────────────────────────────────────────

param([string]$WorkspaceBase = "$env:TEMP\squad-git-notes-demo")

. "$PSScriptRoot\shared.ps1"

Write-Section "SCENARIO 2: The Universal Truth"
Write-Info "Seven is on feature/docs-overhaul."
Write-Info "She discovers: Worf should handle ALL security issues, not just tagged ones."
Write-Info "This routing change is universally true — independent of the docs feature."
Write-Info ""
Write-Info "KEY QUESTION: Does the routing change survive if the docs PR is rejected?"

$ws = New-DemoWorkspace $WorkspaceBase "scenario-2"
Add-InitialCommits $ws.Local

# ── Setup: Initialize state repo ────────────────────────────────────────────
Write-Step "Setup: Initialize state repo (squad-state — separate from main project)"
$routing = @"
# Squad Routing Rules
# Source of truth for which agent handles which issues

| Trigger | Agent | Notes |
|---------|-------|-------|
| label: bug | Ralph | Auto-triage |
| label: security | Worf | Security review required |
| label: docs | Seven | Documentation specialist |
"@
Set-Content -Path "$($ws.StateRepo)\routing.md" -Value $routing
git -C $ws.StateRepo add . 2>&1 | Out-Null
git -C $ws.StateRepo commit -q -m "chore: initial routing rules"
Write-Ok "State repo initialized with routing.md"

# ── Step 1: Seven creates feature branch ────────────────────────────────────
Write-Step "Seven creates feature/docs-overhaul"
git -C $ws.Local checkout -q -b feature/docs-overhaul
New-Item -ItemType Directory -Path "$($ws.Local)\docs" -Force | Out-Null
Set-Content -Path "$($ws.Local)\docs\README.md" -Value "# API Documentation"
git -C $ws.Local add . 2>&1 | Out-Null
git -C $ws.Local commit -q -m "docs: add API documentation"

# ── Step 2: Seven discovers universal routing truth ──────────────────────────
Write-Step "Seven discovers: routing.md needs updating — Worf covers ALL security issues"
Write-Info "(This truth is independent of the docs feature)"

# WRONG approach: writing to feature branch only
Write-Info ""
Write-Info "WRONG approach (naive): write routing update to .squad/ on feature branch"
Write-Info "  → If docs PR is rejected, the routing change is LOST"
Write-Info ""
Write-Info "RIGHT approach: write directly to state repo (independent of feature branch)"

# Update routing in state repo DIRECTLY (not on feature branch)
Write-Cmd "# Update state repo directly (not tied to feature branch lifecycle)"
$updatedRouting = @"
# Squad Routing Rules
# Source of truth for which agent handles which issues
# Updated by Seven: 2026-03-23

| Trigger | Agent | Notes |
|---------|-------|-------|
| label: bug | Ralph | Auto-triage |
| label: security | Worf | Security review required |
| label: security-* | Worf | ALL security-prefixed labels |
| keyword: vulnerability | Worf | Proactive security scan |
| keyword: auth | Worf | Auth changes need security review |
| label: docs | Seven | Documentation specialist |
"@
Set-Content -Path "$($ws.StateRepo)\routing.md" -Value $updatedRouting
git -C $ws.StateRepo add . 2>&1 | Out-Null
git -C $ws.StateRepo commit -q -m "routing: Worf handles ALL security issues (discovered by Seven)"
Write-Ok "Routing update committed directly to state repo"

# Also write a git note on the feature commit explaining WHY the routing was updated
$contextNote = '{"agent":"Seven","note":"Updated routing while on feature/docs-overhaul — discovered Worf was missing security-prefixed labels. Wrote update to state repo directly (universal truth, not feature-scoped).","timestamp":"2026-03-23T11:30:00Z"}'
git -C $ws.Local notes --ref=squad/seven add -m $contextNote HEAD
Write-Ok "Git note on feature commit explains WHY routing was updated (commit-scoped context)"

# ── Step 3: Docs PR gets rejected ───────────────────────────────────────────
Write-Step "Docs PR REJECTED — out of scope for this sprint. Branch deleted."
git -C $ws.Local checkout -q main
git -C $ws.Local branch -d feature/docs-overhaul 2>&1 | Out-Null
Write-Ok "Docs feature branch deleted"

# ── Step 4: Verify routing update survived ──────────────────────────────────
Write-Step "Check: Did the routing update survive?"
$stateRouting = Get-Content "$($ws.StateRepo)\routing.md" -Raw
Assert-Contains $stateRouting "ALL security-prefixed labels" "Routing update SURVIVED branch deletion"
Assert-Contains $stateRouting "keyword: vulnerability" "Vulnerability routing rule SURVIVED"

# ── Step 5: Verify git note is gone from main traversal (commit-scoped context) ──
Write-Step "Check: Is the git note (commit-scoped context) gone from main?"
$mainNotes = (git -C $ws.Local log --notes=squad/seven main --format="%N") -join "`n"
Assert-NotContains $mainNotes "discovered by Seven" "Feature-scoped note NOT in main traversal (correct)"

Write-Host ""
Write-Ok "SCENARIO 2 COMPLETE: Universal truths survive in the state repo ✓"
Write-Info "The two-layer architecture handles this:"
Write-Info "  • Universal truths → committed directly to state repo"
Write-Info "  • Feature-scoped context → git note on the relevant commit"
Write-Info "  • State repo is independent of feature branch lifecycle"
