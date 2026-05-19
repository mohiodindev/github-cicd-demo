#!/usr/bin/env bash
# One-time script to create long-lived branches locally and on origin.
# Usage: ./scripts/setup-branches.sh

set -e

git checkout -B dev
git push -u origin dev

git checkout -B stage
git push -u origin stage

git checkout -B pre-prod
git push -u origin pre-prod

git checkout -B prod
git push -u origin prod

git checkout dev
echo "Branches created: dev, stage, pre-prod, prod"
