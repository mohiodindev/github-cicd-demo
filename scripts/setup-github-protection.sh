#!/usr/bin/env bash
# Auto-configure GitHub branch protection + production environment
# Usage: ./scripts/setup-github-protection.sh OWNER REPO [reviewer_username]

set -euo pipefail

OWNER="${1:?Usage: $0 OWNER REPO [reviewer_username]}"
REPO="${2:?Usage: $0 OWNER REPO [reviewer_username]}"
REVIEWER="${3:-}"
SKIP_CHECKS="${SKIP_STATUS_CHECKS:-false}"

if ! command -v gh &>/dev/null; then
  echo "Error: GitHub CLI (gh) is required."
  echo "Install: winget install --id GitHub.cli -e   OR   https://cli.github.com/"
  exit 1
fi

echo ""
echo "GitHub protection setup for ${OWNER}/${REPO}"
echo "========================================"
echo ""

# Actions read/write (must be PUT, not PATCH)
echo "Setting Actions workflow permissions..."
gh api -X PUT "repos/${OWNER}/${REPO}/actions/permissions/workflow" \
  --input - <<'EOF' || echo "Warning: set Actions permissions manually in repo Settings"
{
  "default_workflow_permissions": "write",
  "can_approve_pull_requests": false
}
EOF

protect_dev() {
  local payload
  if [[ "$SKIP_CHECKS" == "true" ]]; then
    payload='{
      "required_status_checks": null,
      "enforce_admins": true,
      "required_pull_request_reviews": {
        "dismiss_stale_reviews": true,
        "required_approving_review_count": 1
      },
      "restrictions": null,
      "allow_force_pushes": false,
      "allow_deletions": false
    }'
  else
    payload='{
      "required_status_checks": {
        "strict": true,
        "contexts": ["Lint, Test & Build"]
      },
      "enforce_admins": true,
      "required_pull_request_reviews": {
        "dismiss_stale_reviews": true,
        "required_approving_review_count": 1
      },
      "restrictions": null,
      "allow_force_pushes": false,
      "allow_deletions": false
    }'
  fi
  echo "Protecting dev..."
  gh api -X PUT "repos/${OWNER}/${REPO}/branches/dev/protection" --input - <<<"$payload"
}

protect_promotion() {
  local branch="$1"
  echo "Protecting promotion branch: ${branch}..."
  gh api -X PUT "repos/${OWNER}/${REPO}/branches/${branch}/protection" --input - <<'EOF'
{
  "required_status_checks": null,
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
}

protect_prod() {
  echo "Protecting prod..."
  gh api -X PUT "repos/${OWNER}/${REPO}/branches/prod/protection" --input - <<'EOF'
{
  "required_status_checks": null,
  "enforce_admins": true,
  "required_pull_request_reviews": {
    "dismiss_stale_reviews": true,
    "required_approving_review_count": 1
  },
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
}

setup_environment() {
  echo "Creating production environment..."
  if [[ -n "$REVIEWER" ]]; then
    USER_ID=$(gh api "users/${REVIEWER}" --jq '.id')
    gh api -X PUT "repos/${OWNER}/${REPO}/environments/production" --input - <<EOF
{
  "wait_timer": 0,
  "reviewers": [{ "type": "User", "id": ${USER_ID} }],
  "deployment_branch_policy": {
    "protected_branches": false,
    "custom_branch_policies": true
  }
}
EOF
  else
    gh api -X PUT "repos/${OWNER}/${REPO}/environments/production" --input - <<'EOF'
{
  "wait_timer": 0,
  "reviewers": [],
  "deployment_branch_policy": {
    "protected_branches": false,
    "custom_branch_policies": true
  }
}
EOF
    echo "Add reviewers in: Settings -> Environments -> production"
  fi
}

protect_dev
protect_promotion "stage"
protect_promotion "pre-prod"
protect_prod
setup_environment

echo ""
echo "Done!"
