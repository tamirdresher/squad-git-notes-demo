#!/usr/bin/env pwsh
# scenarios/04-multi-agent-namespaces.ps1
# ─────────────────────────────────────────────────────────────────────────────
# BONUS SCENARIO: Multi-Agent Namespaces & Conflict Prevention
#
# Q's concern: one note per namespace per object.
# Two agents annotating the same commit in the same namespace → second overwrites first.
#
# Solution: per-agent namespaces (refs/notes/squad/data, refs/notes/squad/worf)
# or append mode for single-namespace accumulation.
#
# Blog post: https://tamirdresher.github.io/blog/2026/03/23/scaling-ai-part7b-git-notes
# ─────────────────────────────────────────────────────────────────────────────

param([string]$WorkspaceBase = "$env:TEMP\squad-git-notes-demo")

. "$PSScriptRoot\shared.ps1"

Write-Section "BONUS: Multi-Agent Namespaces"
Write-Info "Two agents annotate the same commit. Q's gotcha: second write overwrites first."
Write-Info "Fix 1: Per-agent namespaces (refs/notes/squad/data, refs/notes/squad/worf)"
Write-Info "Fix 2: Append mode (git notes append)"

$ws = New-DemoWorkspace $WorkspaceBase "scenario-4"
Add-InitialCommits $ws.Local

# ── Setup: single commit that two agents will annotate ─────────────────────
Write-Step "Shared commit: security-related auth change"
git -C $ws.Local checkout -q -b feature/auth-v2
Set-Content -Path "$($ws.Local)\src\auth.ts" -Value "// Auth v2 — JWT with PKCE"
git -C $ws.Local add . 2>&1 | Out-Null
git -C $ws.Local commit -q -m "feat(auth): migrate to JWT PKCE"
$sharedCommit = git -C $ws.Local rev-parse HEAD

# ── Approach 1: Per-agent namespaces ─────────────────────────────────────
Write-Step "Approach 1: Per-agent namespaces — both agents annotate the same commit"
Write-Cmd "git notes --ref=squad/data   add -m '{...data's note...}' HEAD"
Write-Cmd "git notes --ref=squad/worf   add -m '{...worf's note...}' HEAD"

git -C $ws.Local notes --ref=squad/data add `
  -m '{"agent":"Data","note":"PKCE implementation matches OAuth2 RFC 7636. Token endpoint uses /auth/token.","timestamp":"2026-03-23T04:00:00Z"}' `
  $sharedCommit

git -C $ws.Local notes --ref=squad/worf add `
  -m '{"agent":"Worf","note":"Security review: PKCE flow correct. CSRF tokens added. Approved.","timestamp":"2026-03-23T04:05:00Z","security_review":"passed"}' `
  $sharedCommit

# Both notes exist independently
$dataNoteCheck = git -C $ws.Local notes --ref=squad/data show $sharedCommit
$worfNoteCheck = git -C $ws.Local notes --ref=squad/worf show $sharedCommit
Assert-Contains $dataNoteCheck "RFC 7636" "Data's note exists in squad/data namespace"
Assert-Contains $worfNoteCheck "security_review" "Worf's note exists in squad/worf namespace"
Write-Ok "Both agents annotated the same commit — no conflict (different namespaces)"

# ── Approach 2: Append mode in a shared namespace ──────────────────────────
Write-Step "Approach 2: Append mode — accumulating notes in squad/timeline namespace"
Write-Cmd "git notes --ref=squad/timeline add    -m '{...first entry...}'  HEAD"
Write-Cmd "git notes --ref=squad/timeline append -m '{...second entry...}' HEAD"

git -C $ws.Local notes --ref=squad/timeline add `
  -m '[{"agent":"Data","event":"started","timestamp":"2026-03-23T03:50:00Z"}]' `
  $sharedCommit

git -C $ws.Local notes --ref=squad/timeline append `
  -m '[{"agent":"Worf","event":"security-reviewed","timestamp":"2026-03-23T04:05:00Z"}]' `
  $sharedCommit

$timeline = git -C $ws.Local notes --ref=squad/timeline show $sharedCommit
Assert-Contains $timeline "started" "First entry in timeline"
Assert-Contains $timeline "security-reviewed" "Second entry appended to timeline"
Write-Ok "Append mode: both entries accumulated in one note"

# ── List all note namespaces for this commit ─────────────────────────────
Write-Step "Showing all note namespaces for this commit"
$namespacesRaw = git -C $ws.Local for-each-ref 'refs/notes/' --format='%(refname)'
Write-Host ""
foreach ($ns in $namespacesRaw) {
    $content = git -C $ws.Local notes --ref=$($ns -replace 'refs/notes/', '') show $sharedCommit 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Info "$ns → $($content.Length) chars"
    }
}

Write-Host ""
Write-Ok "BONUS SCENARIO COMPLETE: Multi-agent note strategies ✓"
Write-Info "Summary of approaches:"
Write-Info "  • refs/notes/squad/<agent>  — per-agent namespaces, no conflicts"
Write-Info "  • git notes append          — accumulate entries in one namespace"
Write-Info "  • Both approaches are valid; per-agent is simpler to reason about"
