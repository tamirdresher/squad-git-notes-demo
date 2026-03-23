#!/usr/bin/env pwsh
# scenarios/01-rejected-feature.ps1
# ─────────────────────────────────────────────────────────────────────────────
# SCENARIO 1: The Rejected Feature
#
# A decision written as a git note on a feature branch commit should NOT
# appear in the permanent state if the PR is rejected (branch not merged).
#
# Blog post: https://tamirdresher.github.io/blog/2026/03/23/scaling-ai-part7b-git-notes
# ─────────────────────────────────────────────────────────────────────────────

param([string]$WorkspaceBase = "$env:TEMP\squad-git-notes-demo")

. "$PSScriptRoot\shared.ps1"

Write-Section "SCENARIO 1: The Rejected Feature"
Write-Info "Data is working on feature/auth-middleware."
Write-Info "He makes a decision: Use JWT with RS256."
Write-Info "Writes it as a git note. PR gets rejected. Branch deleted."
Write-Info ""
Write-Info "KEY QUESTION: Does the rejected decision appear in main's note traversal?"

$ws = New-DemoWorkspace $WorkspaceBase "scenario-1"
Add-InitialCommits $ws.Local

# ── Step 1: Create feature branch ──────────────────────────────────────────
Write-Step "Agent Data creates feature/auth-middleware"
Write-Cmd "git checkout -b feature/auth-middleware"
git -C $ws.Local checkout -q -b feature/auth-middleware

Set-Content -Path "$($ws.Local)\src\auth.ts" -Value @"
// JWT auth middleware
// Decision: Use JWT RS256 (see git notes refs/notes/squad/data)
export function authMiddleware(token: string) {
  // TODO: implement JWT verification
}
"@
git -C $ws.Local add . 2>&1 | Out-Null
git -C $ws.Local commit -q -m "feat(auth): implement JWT middleware"
$featureSha = git -C $ws.Local rev-parse HEAD
Write-Ok "Feature commit: $featureSha"

# ── Step 2: Agent writes decision as git note ───────────────────────────────
Write-Step "Data writes architectural decision as a git note (not in .squad/decisions.md)"
$decision = '{"agent":"Data","decision":"Use JWT RS256 for auth middleware","reasoning":"Existing pattern in codebase — auth.go:47-89 already has a JWT parser. Adding a second strategy would require refactoring the middleware chain.","timestamp":"2026-03-23T02:14:00Z","status":"proposed"}'
Write-Cmd "git notes --ref=squad/data add -m '{...decision JSON...}' HEAD"
git -C $ws.Local notes --ref=squad/data add -m $decision HEAD

# Verify note was written
$noteContent = git -C $ws.Local notes --ref=squad/data show HEAD
Assert-Contains $noteContent '"decision":"Use JWT RS256' "Note written to feature commit"

# ── Step 3: Push feature branch (simulating a PR) ───────────────────────────
Write-Step "Pushing feature branch and notes to remote (simulating PR)"
git -C $ws.Local push -q origin feature/auth-middleware 2>&1 | Out-Null
git -C $ws.Local push -q origin 'refs/notes/*:refs/notes/*' 2>&1 | Out-Null
Write-Ok "Feature branch and notes pushed"

# ── Step 4: PR gets rejected — branch deleted ───────────────────────────────
Write-Step "PR REJECTED — team wants OAuth2 with PKCE instead. Branch deleted."
Write-Cmd "git checkout main && git branch -d feature/auth-middleware"
git -C $ws.Local checkout -q main
git -C $ws.Local branch -d feature/auth-middleware 2>&1 | Out-Null
git -C $ws.Local push -q origin --delete feature/auth-middleware 2>&1 | Out-Null
Write-Ok "Branch deleted"

# ── Step 5: Simulate Ralph's promotion loop ─────────────────────────────────
Write-Step "Ralph runs its promotion loop: git log --notes=squad/data main"
Write-Info "(Ralph only promotes decisions reachable from main)"
Write-Cmd "git fetch origin 'refs/notes/*:refs/notes/*'"
git -C $ws.Local fetch -q origin 'refs/notes/*:refs/notes/*' 2>&1 | Out-Null

$mainNotes = git -C $ws.Local log --notes=squad/data origin/main --format="%N" 2>&1 | Where-Object { $_ -ne "" }
Write-Info "Notes reachable from main: $(if ($mainNotes) { $mainNotes } else { '(none)' })"

# ASSERTION: The rejected decision should NOT appear in main's note traversal
$allMainNotes = (git -C $ws.Local log --notes=squad/data main --format="%N") -join "`n"
Assert-NotContains $allMainNotes "Use JWT RS256" "Rejected decision NOT visible in main log traversal"

# ── Step 6: But the note IS still retrievable by SHA (for archival) ─────────
Write-Step "But... the note is STILL retrievable by SHA if you need to archive it"
Write-Cmd "git notes --ref=squad/data show $featureSha"
$archivedNote = git -C $ws.Local notes --ref=squad/data show $featureSha 2>&1
Assert-Contains $archivedNote "Use JWT RS256" "Note still retrievable by SHA after branch deletion"
Write-Info "This is how Ralph can archive valuable research BEFORE deleting the branch."

Write-Host ""
Write-Ok "SCENARIO 1 COMPLETE: Rejected decisions stay out of permanent state ✓"
Write-Info "The two-layer architecture handles this automatically:"
Write-Info "  • Notes on merged commits   → reachable from main → eligible for promotion"
Write-Info "  • Notes on rejected commits → not reachable from main → not promoted"
