# Step-by-Step Testing Guide

This guide walks through a **complete real scenario**: feature branch → PR → CI → merge → auto-promote → manual prod approval.

## Prerequisites

- Node.js 18+
- Git and [GitHub CLI](https://cli.github.com/) (`gh`) installed
- GitHub repository created with branches: `dev`, `stage`, `pre-prod`, `prod`
- `production` environment with required reviewers (see [BRANCH-PROTECTION.md](BRANCH-PROTECTION.md))

---

## Part A — Local setup & verification

```bash
cd github-cicd
npm install
npm run lint
npm run format:check
npm test
npm run build
npm start
```

In another terminal:

```bash
curl http://localhost:3000/health
# Expected: {"success":true,"message":"Server running"}
```

---

## Part B — Push project to GitHub

```bash
git init
git add .
git commit -m "chore: initial Express CI/CD demo"

# Create repo (GitHub CLI) — or create manually on github.com
gh repo create github-cicd-demo --public --source=. --remote=origin --push

# Create promotion branches
git checkout -b dev
git push -u origin dev
git checkout -b stage
git push -u origin stage
git checkout -b pre-prod
git push -u origin pre-prod
git checkout -b prod
git push -u origin prod
```

In GitHub: **Settings → Branches → Default branch** → set to `dev` (optional, for new PRs).

---

## Part C — Full feature flow (testing scenario)

### Step 1: Create feature branch

```bash
git checkout dev
git pull origin dev
git checkout -b feature/test-api
```

### Step 2: Make an API change

Edit `src/routes/health.js` — add a version field:

```javascript
res.status(200).json({
  success: true,
  message: 'Server running',
  version: '1.1.0',
});
```

Update `tests/health.test.js` to expect `version: '1.1.0'`.

Verify locally:

```bash
npm test
npm run lint
```

### Step 3: Commit and push

```bash
git add .
git commit -m "feat: add version field to health endpoint"
git push -u origin feature/test-api
```

### Step 4: Open PR to `dev`

```bash
gh pr create --base dev --head feature/test-api \
  --title "feat: add version to health API" \
  --body "Demonstrates CI on PR to dev"
```

### Step 5: Watch CI run

```bash
gh pr checks
# Or open the PR in browser → Checks tab
```

Expected: **CI** workflow passes (lint, format, test, build).

### Step 6: Merge PR into `dev`

```bash
gh pr merge --merge --delete-branch
```

### Step 7: Observe auto-promote

GitHub Actions tab should show:

1. **Promote dev to stage** — triggered by push to `dev`
2. **Promote stage to pre-prod** — triggered by push to `stage`

Verify:

```bash
git fetch origin
git log origin/stage -1 --oneline
git log origin/pre-prod -1 --oneline
```

### Step 8: Manual promote to `prod`

Push to `pre-prod` triggers **Promote pre-prod to prod**:

1. `validate` job runs (lint, test, build)
2. `deploy-prod` job waits at **Review deployments**
3. Approver clicks **Approve and deploy** in Actions or Environments

```bash
gh run list --workflow=promote-pre-prod-to-prod.yml
```

After approval, confirm `prod` has the new commit:

```bash
git log origin/prod -1 --oneline
curl https://your-deployed-url/health   # if deployed
```

---

## Part D — Hotfix simulation

```bash
git checkout prod
git pull origin prod
git checkout -b hotfix/urgent-fix

# Make minimal fix, e.g. change message string
git commit -am "fix: correct health message [hotfix]"
git push -u origin hotfix/urgent-fix

gh pr create --base pre-prod --head hotfix/urgent-fix --title "hotfix: urgent fix"
# Merge after review, then promote pre-prod → prod (or PR to prod)

# Back-merge manually if needed:
git checkout dev && git pull && git merge origin/prod && git push
git checkout stage && git merge origin/prod && git push
```

---

## Part E — PR simulation commands (cheat sheet)

```bash
# List PRs
gh pr list

# View PR status
gh pr view 1

# Re-run failed CI
gh run rerun <run-id>

# Watch workflow live
gh run watch

# Compare branches
git log dev..stage --oneline
git log stage..pre-prod --oneline
```

---

## Part F — Troubleshooting

| Symptom | Likely cause | Action |
|---------|--------------|--------|
| CI not running on PR | PR base is not `dev` | Retarget PR to `dev` |
| Auto-promote failed | Workflow lacks write permission | Settings → Actions → Read/write |
| Prod job stuck | No `production` environment | Create environment + reviewers |
| Merge conflict on promote | Branches diverged | Merge manually, align branches |
| Infinite workflow loop | Back-merge triggered promote | Workflows skip `back-merge` commits |

---

## Expected timeline (happy path)

```
T+0m   Push feature branch, open PR
T+2m   CI green on PR
T+5m   Merge to dev
T+6m   Auto dev → stage
T+7m   Auto stage → pre-prod
T+10m  Approve prod deployment
T+11m  prod updated
```
