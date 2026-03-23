#!/usr/bin/env pwsh
# examples/setup-notes-refspec.ps1
# ─────────────────────────────────────────────────────────────────────────────
# ONE-TIME SETUP: Configure git notes fetch refspec for a repo.
#
# Run this after cloning any repo that uses git notes for squad state.
# Without this, `git fetch` will NOT pull refs/notes/* from the remote.
#
# This is the "explicit fetch required" gotcha Q identified.
# ─────────────────────────────────────────────────────────────────────────────

param(
    [string]$RepoPath = ".",
    [string]$Remote   = "origin"
)

$repo = Resolve-Path $RepoPath

Write-Host "Configuring git notes fetch refspec for: $repo" -ForegroundColor Cyan

# 1. Add refspec to fetch notes automatically
$existing = git -C $repo config --get-all "remote.$Remote.fetch" | Where-Object { $_ -match "refs/notes" }
if ($existing) {
    Write-Host "  ℹ Notes refspec already configured: $existing" -ForegroundColor DarkGray
} else {
    git -C $repo config --add "remote.$Remote.fetch" "refs/notes/*:refs/notes/*"
    Write-Host "  ✓ Added: refs/notes/*:refs/notes/* to remote.$Remote.fetch" -ForegroundColor Green
}

# 2. Fetch existing notes from remote
Write-Host ""
Write-Host "Fetching existing notes from $Remote..." -ForegroundColor Cyan
git -C $repo fetch $Remote "refs/notes/*:refs/notes/*" 2>&1

# 3. Show what's available
$noteRefs = git -C $repo for-each-ref "refs/notes/" --format="%(refname)" 2>&1
if ($noteRefs) {
    Write-Host ""
    Write-Host "Available note namespaces:" -ForegroundColor Green
    foreach ($ref in $noteRefs) {
        $count = (git -C $repo notes --ref=($ref -replace "refs/notes/", "") list 2>&1 | Measure-Object -Line).Lines
        Write-Host "  $ref ($count notes)" -ForegroundColor White
    }
} else {
    Write-Host "  ℹ No notes yet (normal for a fresh repo)" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "Done. Future 'git fetch $Remote' will now include refs/notes/*." -ForegroundColor Green
Write-Host ""
Write-Host "To read notes on a specific commit:" -ForegroundColor Yellow
Write-Host "  git notes --ref=squad/data show <commit-sha>" -ForegroundColor DarkCyan
Write-Host "  git log --notes=squad/data <branch>"          -ForegroundColor DarkCyan
