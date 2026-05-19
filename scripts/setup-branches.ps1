# One-time script to create long-lived branches (Windows PowerShell)
# Usage: .\scripts\setup-branches.ps1

$ErrorActionPreference = "Stop"

git checkout -B dev
git push -u origin dev

git checkout -B stage
git push -u origin stage

git checkout -B pre-prod
git push -u origin pre-prod

git checkout -B prod
git push -u origin prod

git checkout dev
Write-Host "Branches created: dev, stage, pre-prod, prod"
