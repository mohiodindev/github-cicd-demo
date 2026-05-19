# GitHub CI/CD Branching Demo

A minimal **Express.js** API used to learn GitHub branching, pull requests, branch protection, and GitHub Actions promotion pipelines.

## API

| Method | Path     | Response                                              |
|--------|----------|-------------------------------------------------------|
| GET    | `/health` | `{ "success": true, "message": "Server running" }` |

## Project structure

```
github-cicd/
├── .github/workflows/     # CI & promotion pipelines
├── docs/                  # Branching, testing, protection guides
├── scripts/               # Build validation script
├── src/
│   ├── app.js             # Express app setup
│   ├── server.js          # HTTP server entry point
│   └── routes/
│       └── health.js      # Health check route
├── tests/
│   └── health.test.js     # Jest + Supertest tests
├── package.json
└── README.md
```

## Branching model

```
feature/*  ──PR──►  dev  ──auto──►  stage  ──auto──►  pre-prod  ──manual──►  prod
                         ▲                              ▲                        │
                         └──────────── back-merge ◄─────┴────────────────────────┘
```

| Branch     | Purpose                                      |
|------------|----------------------------------------------|
| `dev`      | Integration branch for features              |
| `stage`    | QA / staging environment                     |
| `pre-prod` | Production-like validation                   |
| `prod`     | Live production code                         |

See [docs/BRANCHING-STRATEGY.md](docs/BRANCHING-STRATEGY.md) for full details.

## Quick start (local)

```bash
npm install
npm run lint
npm test
npm run build
npm start
curl http://localhost:3000/health
```

## Documentation

| Guide | Description |
|-------|-------------|
| [BRANCHING-STRATEGY.md](docs/BRANCHING-STRATEGY.md) | Branch roles, feature & hotfix flows |
| [TESTING-GUIDE.md](docs/TESTING-GUIDE.md) | End-to-end scenario with commands |
| [BRANCH-PROTECTION.md](docs/BRANCH-PROTECTION.md) | GitHub protection rules setup |
| [HOTFIX-FLOW.md](docs/HOTFIX-FLOW.md) | Emergency fix workflow |

## GitHub Actions workflows

| Workflow | Trigger | Action |
|----------|---------|--------|
| `auto-pr-to-dev.yml` | Push `feature/**` | Auto-open PR → `dev` (no local `gh` needed) |
| `ci.yml` | PR → `dev` | Lint, test, build |
| `promote-dev-to-stage.yml` | Push `dev` | Merge `dev` → `stage` |
| `promote-stage-to-pre-prod.yml` | Push `stage` | Merge `stage` → `pre-prod` |
| `promote-pre-prod-to-prod.yml` | Push `pre-prod` | Validate + **manual approval** → `prod` |
| `hotfix-backmerge.yml` | Push `prod` (hotfix commits) | Back-merge to lower branches |

### Required GitHub setup

1. Create repository and push all branches (`dev`, `stage`, `pre-prod`, `prod`).
2. **Settings → Environments → `production`** → add required reviewers.
3. **Settings → Actions → General** → read/write permissions + **allow Actions to create pull requests**.
4. Configure [branch protection](docs/BRANCH-PROTECTION.md) (or run `setup-github-protection.ps1`).

## Scripts

| Command | Description |
|---------|-------------|
| `npm start` | Run server on port 3000 |
| `npm run dev` | Run with `--watch` |
| `npm run lint` | ESLint |
| `npm run format` | Prettier write |
| `npm test` | Jest with coverage |
| `npm run build` | Validate entry files load |

## License

MIT
