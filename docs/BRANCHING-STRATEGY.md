# Branching Strategy

This project uses a **promotion pipeline** across four long-lived branches. Feature work never lands directly on `prod`.

## Branch overview

```
                    ┌─────────────┐
                    │   prod      │  ← Live production (protected)
                    └──────▲──────┘
                           │ manual approval
                    ┌──────┴──────┐
                    │  pre-prod   │  ← Final validation
                    └──────▲──────┘
                           │ auto (push stage)
                    ┌──────┴──────┐
                    │   stage     │  ← QA / staging
                    └──────▲──────┘
                           │ auto (push dev)
                    ┌──────┴──────┐
                    │    dev      │  ← Integration (PR target)
                    └──────▲──────┘
                           │ PR
                    ┌──────┴──────┐
                    │ feature/*   │  ← Short-lived developer branches
                    └─────────────┘
```

### `dev` — development integration

- All feature PRs merge here first.
- CI runs on every PR to `dev`.
- When `dev` is updated (merge), GitHub Actions auto-promotes to `stage`.

### `stage` — staging / QA

- Receives automatic merges from `dev`.
- Used for integration and QA testing in a staging-like environment.
- When `stage` is updated, Actions auto-promotes to `pre-prod`.

### `pre-prod` — pre-production

- Mirrors production configuration as closely as possible.
- Smoke tests and release sign-off happen here.
- When `pre-prod` is updated, the **prod promotion workflow** runs CI and waits for **manual approval** before merging to `prod`.

### `prod` — production

- Protected: no direct pushes, no force-push.
- Only updated via approved promotion or hotfix process.

---

## 1. Feature development flow

### Auto PR (no `gh` on developer machine)

Developers only **push** via SSH or HTTPS token. Workflow `auto-pr-to-dev.yml` opens a PR into `dev` automatically.

**One-time repo setting:** Settings → Actions → General → allow Actions to **create pull requests**.

```
git push origin feature/test-api   →   Auto PR to dev   →   CI runs on PR
```

If a PR already exists for that branch, the workflow skips (new commits still update the same PR).

### Manual PR (optional)

You can still open a PR from the GitHub UI or `gh pr create` if you prefer.

```
Developer                    GitHub
─────────                    ──────
git checkout dev
git pull
git checkout -b feature/test-api

# implement + test locally
git push -u origin feature/test-api

PR: auto-created OR manual → dev
                             │
                             ▼
                        CI workflow runs
                        (lint, test, build)

PR approved & merged → dev
                             │
                             ▼
                   Auto: dev → stage
                             │
                             ▼
                   Auto: stage → pre-prod
                             │
                             ▼
                   Manual: pre-prod → prod
```

**Rules:**

- Branch from `dev`, not from `prod`.
- Keep feature branches small and short-lived.
- One feature per branch when possible.

---

## 2. Hotfix flow

Used when production has a critical bug and normal promotion is too slow.

```
prod ──branch──► hotfix/fix-login
                      │
                      ▼ (PR or merge)
                 pre-prod ──► prod
                      │
                      ▼ (back-merge)
              dev, stage, pre-prod synced
```

### Steps

1. **Create hotfix from `prod`**
   ```bash
   git checkout prod
   git pull origin prod
   git checkout -b hotfix/fix-critical-bug
   ```

2. **Fix, test, commit** (use `[hotfix]` in commit message for auto back-merge)
   ```bash
   git commit -m "fix: patch login timeout [hotfix]"
   ```

3. **Merge to `pre-prod` first** (validate), then `prod`
   ```bash
   # Via PRs (recommended) or local merge + push
   gh pr create --base pre-prod --head hotfix/fix-critical-bug
   # After validation:
   gh pr create --base prod --head pre-prod
   ```

4. **Back-merge `prod` into lower branches** so they do not drift:
   ```bash
   git checkout pre-prod && git merge prod && git push
   git checkout stage   && git merge prod && git push
   git checkout dev     && git merge prod && git push
   ```
   Or rely on `hotfix-backmerge.yml` when commit message contains `hotfix` or `[hotfix]`.

---

## Common mistakes & how to avoid them

| Mistake | Problem | Fix |
|---------|---------|-----|
| Branching feature from `prod` | Missing commits from `dev` | Always branch from latest `dev` |
| Long-lived feature branches | Painful merges, conflicts | Merge to `dev` within days |
| Merging `dev` directly to `prod` | Skips QA gates | Use promotion pipeline only |
| Resolving conflicts in GitHub UI without pulling locally | Broken code on branch | Pull target branch locally, merge, test, push |
| Force-pushing shared branches | Rewrites team history | Never force-push `dev`/`stage`/`pre-prod`/`prod` |
| Ignoring failed CI | Broken `dev` blocks everyone | Fix CI before merging PR |

### Avoiding merge conflicts

1. **Sync often:** `git fetch origin && git merge origin/dev` while on your feature branch.
2. **Small PRs:** fewer files touched = fewer conflicts.
3. **Communicate** when two features touch the same files.
4. **Resolve locally:**
   ```bash
   git checkout feature/test-api
   git fetch origin
   git merge origin/dev
   # fix conflicts, npm test, commit
   git push
   ```

---

## Initial branch setup (one-time)

After creating the GitHub repository:

```bash
git init
git add .
git commit -m "chore: initial project setup"

git branch -M main
git push -u origin main

# Create long-lived branches from main
git checkout -b dev && git push -u origin dev
git checkout -b stage && git push -u origin stage
git checkout -b pre-prod && git push -u origin pre-prod
git checkout -b prod && git push -u origin prod

# Set default branch to dev (GitHub UI: Settings → Branches)
```

All four branches can start identical; promotion workflows move commits forward over time.
