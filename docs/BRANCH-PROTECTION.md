# GitHub Branch Protection Rules

Configure these in **Settings → Branches → Branch protection rules** (or **Rulesets** for newer repos).

## Recommended protection matrix

| Branch     | Direct push | PR required | Reviews | Status checks | Force push |
|------------|-------------|-------------|---------|---------------|------------|
| `dev`      | Admins only | Yes (from feature/*) | 1+ | CI | Disabled |
| `stage`    | **No** (Actions only) | Yes | 1+ | CI (optional) | Disabled |
| `pre-prod` | **No** | Yes | 1–2 | CI | Disabled |
| `prod`     | **No** | Yes | 2+ | CI + prod workflow | Disabled |

---

## 1. Protect `prod` (most important)

**Branch name pattern:** `prod`

Enable:

- [x] **Require a pull request before merging**
  - Require approvals: **2** (or 1 for small teams)
  - Dismiss stale pull request approvals when new commits are pushed
- [x] **Require status checks to pass before merging**
  - Add: `Lint, Test & Build` (from `ci.yml`)
  - Add: `Validate pre-prod before prod` (from promote workflow)
- [x] **Require conversation resolution before merging**
- [x] **Do not allow bypassing the above settings**
- [x] **Restrict who can push to matching branches** → leave empty (nobody pushes directly)
- [x] **Block force pushes**
- [x] **Prevent deletion of the branch**

**Result:** No one can push directly to `prod`; changes only via approved PR or promotion workflow with environment gate.

---

## 2. Protect `pre-prod`

**Branch name pattern:** `pre-prod`

Enable:

- [x] Require pull request (1 approval)
- [x] Require status checks (CI)
- [x] Block force pushes
- Allow **GitHub Actions** to bypass if needed for auto-promote from `stage`  
  → Use **Rulesets** with "Bypass list" → include `GitHub Actions`

---

## 3. Protect `stage`

Same as `pre-prod`, but tuned for QA:

- Require PR for human changes
- Allow Actions bot to merge from `dev` promotion workflow

---

## 4. Protect `dev`

**Branch name pattern:** `dev`

Enable:

- [x] Require pull request before merging
- [x] Require approvals: **1**
- [x] **Require status checks to pass**
  - Search for job name: `Lint, Test & Build`
- [x] Require branches to be up to date before merging
- [x] Block force pushes

This ensures every feature PR runs CI before landing on `dev`.

---

## 5. Required status checks — how to add

1. Merge at least one PR so CI runs once.
2. Go to branch protection → **Require status checks**.
3. Search for: `Lint, Test & Build` (exact name from `ci.yml` job).
4. Save.

Checks appear only after the workflow has run at least once on the repo.

---

## 6. Manual approval for production (Environments)

**Settings → Environments → New environment → `production`**

Configure:

| Setting | Value |
|---------|--------|
| Required reviewers | 1–2 team leads |
| Wait timer | 0–30 min (optional cooling period) |
| Deployment branches | Selected → `prod` only |

The workflow `promote-pre-prod-to-prod.yml` uses:

```yaml
environment: production
```

Jobs targeting this environment pause until a reviewer approves in the Actions UI.

---

## 7. Actions permissions

**Settings → Actions → General**

- **Workflow permissions:** Read and write permissions
- Allow GitHub Actions to create and approve pull requests (optional, for advanced flows)

Promotion workflows need **write** access to push merges to `stage`, `pre-prod`, and `prod`.

---

## 8. Prevent direct pushes to `prod` — checklist

- [ ] Branch protection on `prod` with no bypass for developers
- [ ] No deploy keys with push access to `prod`
- [ ] Environment `production` requires reviewer approval
- [ ] Audit log monitored for unexpected pushes

---

## 9. Optional: Rulesets (GitHub Enterprise / newer UI)

**Settings → Rules → Rulesets**

Create one ruleset per branch with:

- Target: `prod`
- Rules: pull request required, required checks, linear history (optional)
- Bypass: only `repository admin` or specific automation app

Rulesets offer clearer audit trails than legacy branch protection.

---

## Quick verification

Try pushing directly to `prod` (should fail):

```bash
git checkout prod
echo "test" >> README.md
git commit -am "test: direct push"
git push origin prod
# Expected: remote rejected (protected branch)
```
