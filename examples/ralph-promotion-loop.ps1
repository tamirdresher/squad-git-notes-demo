#!/usr/bin/env pwsh
# examples/ralph-promotion-loop.ps1
# ─────────────────────────────────────────────────────────────────────────────
# How Ralph-watch handles git notes in each work round:
#   1. Fetch notes from remote (explicit refspec required)
#   2. Find notes on commits reachable from main (eligible for promotion)
#   3. Promote important decisions to decisions.md in state repo
#   4. Archive research from closed PRs before GC
#
# This is the "promotion" logic described in the blog post's Two-Layer Architecture.
# In production, ralph-watch.ps1 handles this. This file shows the core pattern.
# ─────────────────────────────────────────────────────────────────────────────

param(
    [string]$RepoPath   = ".",
    [string]$StatePath  = "../squad-state",    # state repo path
    [string]$Remote     = "origin",
    [switch]$DryRun
)

$repo  = Resolve-Path $RepoPath
$label = if ($DryRun) { "[DRY-RUN] " } else { "" }

Write-Host "${label}Ralph Notes Promotion Loop" -ForegroundColor Cyan
Write-Host "  Repo:  $repo" -ForegroundColor DarkGray
Write-Host "  State: $StatePath" -ForegroundColor DarkGray

# ── Step 1: Fetch notes from remote ────────────────────────────────────────
Write-Host ""
Write-Host "${label}Step 1: Fetching notes from $Remote..." -ForegroundColor Yellow
git -C $repo fetch $Remote "refs/notes/*:refs/notes/*" 2>&1

$noteRefs = git -C $repo for-each-ref "refs/notes/squad/" --format="%(refname)"
if (-not $noteRefs) {
    Write-Host "  No squad notes found. Nothing to promote." -ForegroundColor DarkGray
    return
}
Write-Host "  Found namespaces: $($noteRefs -join ', ')" -ForegroundColor Green

# ── Step 2: Find notes on commits reachable from main ──────────────────────
Write-Host ""
Write-Host "${label}Step 2: Finding notes reachable from main (eligible for promotion)..." -ForegroundColor Yellow

$promotable = @()
foreach ($ref in $noteRefs) {
    $namespace = $ref -replace "refs/notes/", ""
    # Get all commits with notes in this namespace that are reachable from main
    $commits = git -C $repo log $Remote/main --format="%H" 2>&1
    foreach ($sha in $commits) {
        $note = git -C $repo notes --ref=$namespace show $sha 2>&1
        if ($LASTEXITCODE -eq 0 -and $note) {
            $promotable += @{
                Sha       = $sha
                Namespace = $namespace
                Content   = $note
            }
        }
    }
}
Write-Host "  Found $($promotable.Count) promotable note(s)" -ForegroundColor Green

# ── Step 3: Promote decisions to decisions.md ─────────────────────────────
Write-Host ""
Write-Host "${label}Step 3: Promoting to state repo..." -ForegroundColor Yellow

if (-not (Test-Path $StatePath)) {
    Write-Host "  ⚠ State repo not found at $StatePath — skipping promotion" -ForegroundColor DarkYellow
} elseif ($promotable.Count -gt 0) {
    $decisionsPath = Join-Path $StatePath "decisions.md"
    $existing = if (Test-Path $decisionsPath) { Get-Content $decisionsPath -Raw } else { "# Squad Decisions`n`n" }

    foreach ($item in $promotable) {
        # Parse note content (expecting JSON with "decision" or "note" field)
        try {
            $parsed = $item.Content | ConvertFrom-Json -ErrorAction Stop
            if ($parsed.decision -or $parsed.type -eq "research") {
                $entry = "## $($parsed.agent ?? 'Unknown') — $(Get-Date -Format 'yyyy-MM-dd')`n"
                $entry += "**Commit**: $($item.Sha.Substring(0,8))`n"
                $entry += "**Namespace**: $($item.Namespace)`n"
                if ($parsed.decision)  { $entry += "**Decision**: $($parsed.decision)`n" }
                if ($parsed.reasoning) { $entry += "**Reasoning**: $($parsed.reasoning)`n" }
                $entry += "`n"

                if (-not $existing.Contains($item.Sha.Substring(0,8))) {
                    $existing += $entry
                    Write-Host "  ✓ ${label}Promoted: $($parsed.agent) — $($parsed.decision ?? $parsed.type)" -ForegroundColor Green
                } else {
                    Write-Host "  ℹ Already promoted: $($item.Sha.Substring(0,8))" -ForegroundColor DarkGray
                }
            }
        } catch {
            Write-Host "  ⚠ Note on $($item.Sha.Substring(0,8)) is not valid JSON — skipping" -ForegroundColor DarkYellow
        }
    }

    if (-not $DryRun) {
        Set-Content -Path $decisionsPath -Value $existing
        git -C $StatePath add decisions.md 2>&1 | Out-Null
        git -C $StatePath commit -q -m "chore: promote squad notes to decisions log" 2>&1 | Out-Null
        Write-Host "  ✓ State repo updated" -ForegroundColor Green
    }
}

Write-Host ""
Write-Host "${label}Ralph notes promotion loop complete." -ForegroundColor Cyan
