# squad-git-notes-demo

**Companion demo for ["The Invisible Layer — Git Notes, Orphan Branches, and the Squad State Solution"](https://tamirdresher.github.io/blog/2026/03/23/scaling-ai-part7b-git-notes)**
(Part 7b of the [Scaling AI-Native Software Engineering](https://tamirdresher.github.io) series)

---

## What This Demonstrates

The blog post introduces a two-layer architecture for managing AI agent state in git without polluting pull requests:

```
refs/notes/squad/*        <- commit-scoped decisions (invisible in PRs)
squad-state repo          <- permanent team memory (orphan branch or separate repo)
```

This repo contains **four runnable scenarios** that prove the architecture works — each one targeting a failure mode that breaks naive solutions.

---

## Prerequisites

- Git 2.20+ (`git --version`)
- PowerShell 7+ (`pwsh --version`)
- That's it. No external dependencies.

---

## Quick Start

```powershell
git clone https://github.com/tamirdresher_microsoft/squad-git-notes-demo
cd squad-git-notes-demo

# Run all 4 scenarios (creates temp repos, asserts expected state, cleans up)
./demo.ps1

# Run a specific scenario
./demo.ps1 -Scenario 1

# Keep temp workspace for inspection after run
./demo.ps1 -SkipCleanup
```

---

## The Three Scenarios (+ One Bonus)

### Scenario 1: The Rejected Feature

**Problem**: Agent writes decision to feature branch. PR rejected. Decision pollutes permanent state.

**Solution**: Decisions as git notes. Notes on rejected (unmerged) commits are not reachable from `main` — not promoted. If PR merges, notes travel with the commit into main's history.

```bash
git notes --ref=squad/data add -m '{"decision":"Use JWT RS256","reasoning":"..."}' HEAD
# If PR rejected: git log --notes=squad/data main  <-- note NOT here
# If PR merged:   git log --notes=squad/data main  <-- note IS here, promoted to decisions.md
```

**[Run it](scenarios/01-rejected-feature.ps1)**

---

### Scenario 2: The Universal Truth

**Problem**: Agent discovers routing rule update while on a feature branch. Feature rejected. Routing update lost.

**Solution**: Universal truths go directly to the state repo — independent of feature branch lifecycle.

```bash
# Write to state repo directly (not tied to the feature branch)
git -C path/to/squad-state commit -m "routing: Worf handles ALL security issues"
# This survives regardless of whether the feature PR lands
```

**[Run it](scenarios/02-universal-truth.ps1)**

---

### Scenario 3: The Valuable Failure

**Problem**: Agent researches JWT vs session tokens. Feature rejected. 2.5 hours of research gone.

**Solution**: Research in `refs/notes/squad/research`. Notes survive branch deletion (addressed by SHA). Ralph archives to state repo before GC.

```bash
git notes --ref=squad/research add -m '{"findings":"...","effort_hours":2.5}' HEAD
# After branch deletion: still readable by SHA
git notes --ref=squad/research show <commit-sha>  # <- works
```

**[Run it](scenarios/03-valuable-failure.ps1)**

---

### Bonus: Multi-Agent Namespaces

**Q's concern**: Two agents annotating the same commit in the same namespace → second overwrites first.

**Solution**: Per-agent namespaces (`refs/notes/squad/data`, `refs/notes/squad/worf`) or append mode.

**[Run it](scenarios/04-multi-agent-namespaces.ps1)**

---

## The Critical Setup Step

Git does not fetch notes by default. Run once after cloning:

```powershell
./examples/setup-notes-refspec.ps1
# or manually:
git config --add remote.origin.fetch 'refs/notes/*:refs/notes/*'
git fetch origin 'refs/notes/*:refs/notes/*'
```

---

## Architecture

```
MAIN REPO
  src/         --> PR --> Code Review
  .squad/upstream.json   (pointer to state repo)
  refs/notes/squad/*     (invisible layer -- never in diffs)

       |
       | Ralph-watch (every round):
       |   fetch notes, promote merged-commit notes to decisions.md,
       |   archive rejected-PR research to state-repo/research/
       v

SQUAD STATE REPO
  decisions.md      (promoted from git notes)
  research/         (archived from rejected PRs)
  routing.md        (universal truths)
  agent-histories/  (per-agent context)
```

See [`.squad/upstream.json`](.squad/upstream.json) for the configuration format and [`examples/ralph-promotion-loop.ps1`](examples/ralph-promotion-loop.ps1) for the promotion logic.

---

## Related

- Blog post: [The Invisible Layer (Part 7b)](https://tamirdresher.github.io/blog/2026/03/23/scaling-ai-part7b-git-notes)
- State repo pattern: [squad-ledger](https://github.com/tamirdresher_microsoft/squad-ledger)
- Live implementation: [ralph-watch.ps1](https://github.com/tamirdresher_microsoft/tamresearch1/blob/main/ralph-watch.ps1)
- Worktrees demo: [worktrees-example](https://github.com/tamirdresher_microsoft/worktrees-example)
- Background reading: [git-notes: git's coolest, most unloved feature](https://tylercipriani.com/blog/2022/11/19/git-notes-gits-coolest-most-unloved-feature/)
