#!/usr/bin/env pwsh
# scenarios/03-valuable-failure.ps1
# ─────────────────────────────────────────────────────────────────────────────
# SCENARIO 3: The Valuable Failure
#
# Data researches JWT vs session tokens for feature/auth-middleware.
# The feature gets rejected. But the RESEARCH ITSELF — RS256 vs HS256 analysis,
# security tradeoffs, token expiration strategy — is genuinely valuable.
# Next time anyone works on auth, they should not redo it from scratch.
#
# Solution: Git notes survive branch deletion (addressable by SHA).
# Ralph detects PR close → fetches note SHAs → archives to state repo BEFORE
# branch objects get garbage-collected.
#
# Blog post: https://tamirdresher.github.io/blog/2026/03/23/scaling-ai-part7b-git-notes
# ─────────────────────────────────────────────────────────────────────────────

param([string]$WorkspaceBase = "$env:TEMP\squad-git-notes-demo")

. "$PSScriptRoot\shared.ps1"

Write-Section "SCENARIO 3: The Valuable Failure"
Write-Info "Data researches JWT vs session tokens for feature/auth-middleware."
Write-Info "Writes research to refs/notes/squad/research (a dedicated namespace)."
Write-Info "PR gets rejected. Branch deleted."
Write-Info ""
Write-Info "KEY QUESTION: Is the research still accessible? How do we preserve it?"

$ws = New-DemoWorkspace $WorkspaceBase "scenario-3"
Add-InitialCommits $ws.Local

# ── Setup: State repo for archiving ─────────────────────────────────────────
Write-Step "Setup: State repo with research archive"
New-Item -ItemType Directory -Path "$($ws.StateRepo)\research" -Force | Out-Null
Set-Content -Path "$($ws.StateRepo)\research\.gitkeep" -Value ""
git -C $ws.StateRepo add . 2>&1 | Out-Null
git -C $ws.StateRepo commit -q -m "chore: add research archive directory"

# ── Step 1: Data creates feature branch ─────────────────────────────────────
Write-Step "Data creates feature/auth-middleware"
git -C $ws.Local checkout -q -b feature/auth-middleware
Set-Content -Path "$($ws.Local)\src\auth.ts" -Value "// JWT auth middleware (in progress)"
git -C $ws.Local add . 2>&1 | Out-Null
git -C $ws.Local commit -q -m "feat(auth): add JWT middleware scaffold"
$researchCommit = git -C $ws.Local rev-parse HEAD
Write-Ok "Research commit: $researchCommit"

# ── Step 2: Data writes detailed research as git notes ─────────────────────
Write-Step "Data writes JWT vs session token research as git notes"
Write-Info "Using refs/notes/squad/research (dedicated namespace for research)"

$research = @"
{
  "agent": "Data",
  "type": "research",
  "topic": "JWT vs Session Tokens for auth middleware",
  "timestamp": "2026-03-23T03:45:00Z",
  "findings": {
    "RS256_vs_HS256": {
      "RS256": "Asymmetric — public key verification, ideal for microservices. Private key stays on auth server.",
      "HS256": "Symmetric — same secret for sign and verify. Simpler but requires secret sharing.",
      "recommendation": "RS256 for this codebase — we have 4 services that would need to verify tokens."
    },
    "token_expiry": {
      "short_lived": "15min access + 7day refresh. More secure, more network calls.",
      "long_lived": "24h access. Current pattern in codebase (see auth.go:112).",
      "recommendation": "Match existing pattern: 24h access token for now, add refresh in a followup."
    },
    "session_vs_jwt": {
      "sessions": "Server-side state. Works with our Redis setup. Simpler invalidation.",
      "jwt": "Stateless. Already used in 2 of 4 services. No Redis dependency for auth.",
      "recommendation": "JWT — reduces Redis dependency, consistent with existing pattern."
    }
  },
  "conclusion": "Use JWT RS256 with 24h expiry. Full analysis above.",
  "effort_hours": 2.5
}
"@

Write-Cmd "git notes --ref=squad/research add -m '{...research JSON...}' $researchCommit"
git -C $ws.Local notes --ref=squad/research add -m $research HEAD

# Verify note was written
$noteCheck = git -C $ws.Local notes --ref=squad/research show HEAD
Assert-Contains $noteCheck "RS256_vs_HS256" "Research note written to feature commit"

# Push notes to remote
git -C $ws.Local push -q origin feature/auth-middleware 2>&1 | Out-Null
git -C $ws.Local push -q origin 'refs/notes/*:refs/notes/*' 2>&1 | Out-Null
Write-Ok "Research notes pushed to remote"

# ── Step 3: PR rejected — BEFORE deleting, Ralph archives the research ───────
Write-Step "PR REJECTED. Ralph detects closure. Archives research BEFORE branch deletion."
Write-Info "(This is the critical window: notes survive, but archiving before GC is good practice)"

# Ralph's archival workflow: list all note SHAs in squad/research namespace
Write-Cmd "git notes --ref=squad/research list"
$notesList = git -C $ws.Local notes --ref=squad/research list 2>&1
Write-Info "Notes list: $notesList"

# Extract the commit SHA from the notes list (format: "<note-sha> <commit-sha>")
# notesList format is: "<blob-sha> <commit-sha>"
$noteSha    = ($notesList -split " ")[0]
$commitSha  = ($notesList -split " ")[1]

# Archive to state repo
Write-Cmd "# Archive: read note content and commit to state repo"
$archiveContent = git -C $ws.Local notes --ref=squad/research show $commitSha
$archivePath = "$($ws.StateRepo)\research\jwt-auth-$(Get-Date -Format 'yyyyMMdd').json"
Set-Content -Path $archivePath -Value $archiveContent
git -C $ws.StateRepo add . 2>&1 | Out-Null
git -C $ws.StateRepo commit -q -m "archive: JWT auth research from rejected feature/auth-middleware ($($commitSha.Substring(0,8)))"
Write-Ok "Research archived to state repo"

# ── Step 4: Branch deleted ───────────────────────────────────────────────────
Write-Step "Deleting branch (PR closed)"
git -C $ws.Local checkout -q main
git -C $ws.Local branch -d feature/auth-middleware 2>&1 | Out-Null
git -C $ws.Local push -q origin --delete feature/auth-middleware 2>&1 | Out-Null
Write-Ok "Branch deleted"

# ── Step 5: Research is STILL retrievable by SHA (before GC) ─────────────────
Write-Step "Research note still retrievable by SHA (before garbage collection)"
Write-Cmd "git notes --ref=squad/research show $($researchCommit.Substring(0,8))..."
$retrievedNote = git -C $ws.Local notes --ref=squad/research show $researchCommit 2>&1
Assert-Contains $retrievedNote "RS256_vs_HS256" "Research note retrievable by SHA after branch deletion"
Write-Ok "Note content: $($retrievedNote.Length) chars retrieved"

# ── Step 6: And it's permanently in state repo ─────────────────────────────
Write-Step "Research permanently preserved in state repo"
$archivedResearch = Get-Content $archivePath -Raw
Assert-Contains $archivedResearch "RS256_vs_HS256" "Research archived in state repo"
Assert-Contains $archivedResearch "effort_hours" "Full research content preserved"

Write-Host ""
Write-Ok "SCENARIO 3 COMPLETE: Valuable research preserved ✓"
Write-Info "The three-part solution:"
Write-Info "  1. Git notes survive branch deletion (addressable by object SHA)"
Write-Info "  2. Ralph archives research to state repo before branch objects are GC'd"
Write-Info "  3. Future agents read from state repo — no redo of prior research"
