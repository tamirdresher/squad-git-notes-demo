# scenarios/shared.ps1 — Shared helpers for squad-git-notes-demo

function Write-Section ([string]$Title) {
    Write-Host ""
    Write-Host ("━" * 58) -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ("━" * 58) -ForegroundColor Cyan
    Write-Host ""
}

function Write-Step ([string]$Step) {
    Write-Host "  ► $Step" -ForegroundColor Yellow
}

function Write-Cmd ([string]$Cmd) {
    Write-Host "  `$ $Cmd" -ForegroundColor DarkCyan
}

function Write-Ok ([string]$Msg) {
    Write-Host "  ✓ $Msg" -ForegroundColor Green
}

function Write-Info ([string]$Msg) {
    Write-Host "  ℹ $Msg" -ForegroundColor DarkGray
}

function Write-Fail ([string]$Msg) {
    Write-Host "  ✗ $Msg" -ForegroundColor Red
}

function Assert-Contains ([string]$Actual, [string]$Expected, [string]$Description) {
    if ($Actual -match [regex]::Escape($Expected)) {
        Write-Ok "ASSERT PASS: $Description"
    } else {
        Write-Fail "ASSERT FAIL: $Description"
        Write-Host "    Expected to contain: $Expected" -ForegroundColor Red
        Write-Host "    Actual: $Actual" -ForegroundColor Red
        throw "Assertion failed: $Description"
    }
}

function Assert-NotContains ([string]$Actual, [string]$NotExpected, [string]$Description) {
    if ($Actual -match [regex]::Escape($NotExpected)) {
        Write-Fail "ASSERT FAIL: $Description"
        Write-Host "    Should NOT contain: $NotExpected" -ForegroundColor Red
        Write-Host "    Actual: $Actual" -ForegroundColor Red
        throw "Assertion failed: $Description"
    } else {
        Write-Ok "ASSERT PASS: $Description"
    }
}

function New-DemoWorkspace ([string]$BasePath, [string]$Name) {
    <#
    .SYNOPSIS
        Creates a pair of repos for demo: a bare "remote" and a working clone.
        Returns hashtable with Remote and Local paths.
    #>
    $workspace = Join-Path $BasePath $Name
    $remote    = Join-Path $workspace "remote.git"
    $local     = Join-Path $workspace "project"
    $staterepo = Join-Path $workspace "state-repo"

    New-Item -ItemType Directory -Path $workspace -Force | Out-Null

    # Bare remote (simulates GitHub) — explicitly set default branch to main
    git init --bare -q $remote
    git -C $remote symbolic-ref HEAD refs/heads/main
    git -C $remote config receive.denyNonFastForwards false

    # Working clone
    git clone -q $remote $local 2>&1 | Out-Null
    git -C $local config user.email "squad-demo@example.com"
    git -C $local config user.name "Squad Demo"

    # Configure explicit git notes fetch refspec (THE KEY SETUP STEP)
    git -C $local config --add remote.origin.fetch 'refs/notes/*:refs/notes/*'

    # State repo (simulates squad-state or orphan branch)
    git init -q $staterepo
    git -C $staterepo config user.email "squad-demo@example.com"
    git -C $staterepo config user.name "Squad Demo"

    return @{
        Workspace = $workspace
        Remote    = $remote
        Local     = $local
        StateRepo = $staterepo
    }
}

function Add-InitialCommits ([string]$RepoPath) {
    <#
    .SYNOPSIS
        Seeds a repo with two commits so we have a real history to work with.
        Ensures the branch is named 'main' regardless of git default config.
    #>
    New-Item -ItemType Directory -Path "$RepoPath\src" -Force | Out-Null
    Set-Content -Path "$RepoPath\src\app.ts" -Value "// Entry point"
    git -C $RepoPath add . 2>&1 | Out-Null
    git -C $RepoPath commit -q -m "chore: initial scaffold"

    # Ensure branch is named 'main' (git default may be 'master' on older installs)
    $currentBranch = git -C $RepoPath rev-parse --abbrev-ref HEAD 2>&1
    if ($currentBranch -ne "main") {
        git -C $RepoPath branch -m main 2>&1 | Out-Null
    }

    Set-Content -Path "$RepoPath\src\auth.ts" -Value "// Auth module placeholder"
    git -C $RepoPath add . 2>&1 | Out-Null
    git -C $RepoPath commit -q -m "feat: add auth module placeholder"

    git -C $RepoPath push -q origin HEAD:refs/heads/main 2>&1 | Out-Null
    git -C $RepoPath branch --set-upstream-to=origin/main main 2>&1 | Out-Null
}
