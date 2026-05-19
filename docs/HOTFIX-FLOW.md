# Hotfix Flow

Hotfixes address **critical production issues** without waiting for the normal `dev → stage → pre-prod → prod` cycle.

## When to use a hotfix

- Production outage or security vulnerability
- Fix cannot wait for the next scheduled release train
- Change is **small and targeted**

Do **not** use hotfixes for new features — use the normal feature flow.

---

## Flow diagram

```
  prod ──────────────────────────────────────────────┐
   │                                                  │
   │ git checkout -b hotfix/xxx                      │
   ▼                                                  │
 hotfix/xxx ──PR──► pre-prod ──validate──► prod ◄───┘
                           │
                           │ back-merge (manual or workflow)
                           ▼
              dev ◄── stage ◄── pre-prod
```

---

## Step-by-step

### 1. Branch from production

```bash
git fetch origin
git checkout prod
git pull origin prod
git checkout -b hotfix/fix-health-typo
```

### 2. Apply minimal fix

```bash
# edit files
npm test
git add .
git commit -m "fix: correct health response typo [hotfix]"
```

The `[hotfix]` tag triggers `hotfix-backmerge.yml` after merge to `prod`.

### 3. Merge into `pre-prod` first

```bash
git push -u origin hotfix/fix-health-typo
gh pr create --base pre-prod --head hotfix/fix-health-typo \
  --title "hotfix: health typo" \
  --label hotfix
```

Validate on pre-prod environment, then merge.

### 4. Promote to `prod`

**Option A — PR (recommended):**

```bash
gh pr create --base prod --head pre-prod --title "Release hotfix to prod"
# Requires approvals per branch protection
```

**Option B — Manual approval workflow:**

Merge pre-prod to prod via existing `promote-pre-prod-to-prod.yml` after push to `pre-prod`.

### 5. Back-merge to lower branches

Critical: without back-merge, `dev` will **not** contain the hotfix and the next release may **revert** the fix.

**Automatic** (if commit message contains `hotfix` or `[hotfix]`):

`hotfix-backmerge.yml` merges `prod` → `pre-prod`, `stage`, `dev`.

**Manual:**

```bash
for branch in pre-prod stage dev; do
  git checkout $branch
  git pull origin $branch
  git merge origin/prod -m "chore: back-merge prod after hotfix"
  git push origin $branch
done
```

---

## Hotfix vs feature comparison

| Aspect | Feature flow | Hotfix flow |
|--------|--------------|-------------|
| Branch from | `dev` | `prod` |
| First merge target | `dev` | `pre-prod` |
| CI trigger | PR → `dev` | PR → `pre-prod` |
| Urgency | Normal | Critical |
| Back-merge needed | No | **Yes** |

---

## Common hotfix mistakes

1. **Branching from `dev`** — hotfix may include unreleased features.
2. **Skipping `pre-prod`** — untested code reaches production.
3. **Forgetting back-merge** — next feature release reintroduces the bug.
4. **Large hotfix PRs** — treat as a mini-release; split if too big.

---

## Example session

```bash
git checkout prod && git pull
git checkout -b hotfix/patch-health
# fix + test
git commit -m "fix: security patch on health route [hotfix]"
git push -u origin hotfix/patch-health

gh pr create --base pre-prod --head hotfix/patch-health
gh pr merge --merge

# After validation on pre-prod
gh pr create --base prod --head pre-prod --title "Deploy hotfix"
gh pr merge --merge

# Verify back-merge workflow or run manual back-merge
git checkout dev && git pull && git merge origin/prod && git push
```
