# =============================================================================
# Auto-configure GitHub branch protection + production environment
# =============================================================================
# Requires: GitHub CLI (gh) OR GITHUB_TOKEN with repo admin scope
#
# Usage:
#   .\scripts\setup-github-protection.ps1 -Owner YOUR_USER -Repo github-cicd-demo
#   .\scripts\setup-github-protection.ps1 -Owner YOUR_USER -Repo github-cicd-demo -Reviewers "your-github-username"
#
# With Personal Access Token (no gh):
#   $env:GITHUB_TOKEN = "ghp_xxxx"
#   .\scripts\setup-github-protection.ps1 -Owner YOUR_USER -Repo github-cicd-demo
# =============================================================================

param(
    [Parameter(Mandatory = $true)]
    [string]$Owner,

    [Parameter(Mandatory = $true)]
    [string]$Repo,

    [string[]]$Reviewers = @(),

    [string]$Token = $env:GITHUB_TOKEN,

    [switch]$SkipStatusChecks
)

$ErrorActionPreference = "Stop"
$BaseUrl = "https://api.github.com/repos/$Owner/$Repo"
$Headers = @{
    Accept        = "application/vnd.github+json"
    "X-GitHub-Api-Version" = "2022-11-28"
}

function Get-GhToken {
    if ($Token) { return $Token }
    $gh = Get-Command gh -ErrorAction SilentlyContinue
    if ($gh) {
        $auth = gh auth token 2>$null
        if ($auth) { return $auth.Trim() }
    }
    throw @"
No GitHub token found.

Option A - Install GitHub CLI:
  winget install --id GitHub.cli -e
  gh auth login

Option B - Personal Access Token:
  GitHub -> Settings -> Developer settings -> Personal access tokens
  Scopes: repo (full control)
  `$env:GITHUB_TOKEN = 'ghp_your_token'
  Then run this script again.
"@
}

function Test-RepositoryAccess {
    Write-Host "Verifying access to $Owner/$Repo..." -ForegroundColor Cyan
    try {
        $repo = Invoke-GitHubApi -Method GET -Uri $BaseUrl
        Write-Host "  Found: $($repo.full_name) (default: $($repo.default_branch))" -ForegroundColor Green
    }
    catch {
        Write-Host ""
        Write-Host "Cannot access repository '$Owner/$Repo'." -ForegroundColor Red
        Write-Host "  - Check repo name spelling" -ForegroundColor Yellow
        Write-Host "  - Run: gh auth refresh -s repo,workflow,admin:repo_hook" -ForegroundColor Yellow
        throw
    }
}

function Invoke-GitHubApi {
    param(
        [string]$Method,
        [string]$Uri,
        [object]$Body = $null
    )
    $token = Get-GhToken
    $requestHeaders = $Headers.Clone()
    $requestHeaders.Authorization = "Bearer $token"
    $requestHeaders["User-Agent"] = "github-cicd-demo-setup"

    $params = @{
        Uri         = $Uri
        Method      = $Method
        Headers     = $requestHeaders
        ContentType = "application/json"
    }
    if ($null -ne $Body) {
        $params.Body = ($Body | ConvertTo-Json -Depth 10 -Compress)
    }

    try {
        return Invoke-RestMethod @params
    }
    catch {
        $status = $_.Exception.Response.StatusCode.value__
        $err = $_.ErrorDetails.Message
        Write-Host "API error ($status): $Uri" -ForegroundColor Red
        if ($err) { Write-Host $err -ForegroundColor Red }
        throw
    }
}

function Invoke-GhCliApi {
    param(
        [string]$Method,
        [string]$Endpoint,
        [object]$Body = $null
    )
    $gh = Get-Command gh -ErrorAction SilentlyContinue
    if (-not $gh) { return $false }

    if ($null -ne $Body) {
        $json = $Body | ConvertTo-Json -Depth 10 -Compress
        $json | gh api -X $Method $Endpoint --input - 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { return $false }
    }
    else {
        gh api -X $Method $Endpoint 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { return $false }
    }
    return $true
}

function Get-UserId {
    param([string]$Username)
    $user = Invoke-GitHubApi -Method GET -Uri "https://api.github.com/users/$Username"
    return $user.id
}

function Set-ActionsWritePermission {
    Write-Host "Setting Actions workflow permissions to read/write..." -ForegroundColor Cyan
    $body = @{
        default_workflow_permissions = "write"
        can_approve_pull_requests    = $false
    }
    $endpoint = "repos/$Owner/$Repo/actions/permissions/workflow"

    # GitHub API requires PUT (PATCH returns 404)
    if (Invoke-GhCliApi -Method PUT -Endpoint $endpoint -Body $body) {
        Write-Host "  OK (via gh)" -ForegroundColor Green
        return
    }

    try {
        Invoke-GitHubApi -Method PUT -Uri "$BaseUrl/actions/permissions/workflow" -Body $body | Out-Null
        Write-Host "  OK" -ForegroundColor Green
    }
    catch {
        Write-Host "  Skipped (set manually in GitHub UI):" -ForegroundColor Yellow
        Write-Host "  Settings -> Actions -> General -> Workflow permissions -> Read and write" -ForegroundColor Yellow
    }
}

function Set-BranchProtection {
    param(
        [string]$Branch,
        [int]$ReviewCount = 0,
        [bool]$RequireStatusChecks = $false,
        [bool]$Strict = $false,
        [string]$StatusContext = "Lint, Test & Build"
    )

    Write-Host "Protecting branch: $Branch" -ForegroundColor Cyan

    $protection = @{
        required_status_checks = $null
        enforce_admins         = $true
        required_pull_request_reviews = $null
        restrictions           = $null
        required_linear_history = $false
        allow_force_pushes     = $false
        allow_deletions        = $false
        block_creations        = $false
    }

    if ($RequireStatusChecks -and -not $SkipStatusChecks) {
        $protection.required_status_checks = @{
            strict   = $Strict
            contexts = @($StatusContext)
        }
    }

    if ($ReviewCount -gt 0) {
        $protection.required_pull_request_reviews = @{
            dismiss_stale_reviews           = $true
            require_code_owner_reviews      = $false
            required_approving_review_count = $ReviewCount
        }
    }

    $uri = "$BaseUrl/branches/$Branch/protection"
    Invoke-GitHubApi -Method PUT -Uri $uri -Body $protection | Out-Null
    Write-Host "  OK ($Branch)" -ForegroundColor Green
}

function Set-PromotionBranchProtection {
    param([string]$Branch)

    Write-Host "Protecting promotion branch (Actions can push): $Branch" -ForegroundColor Cyan

    # No PR required — allows auto-promote workflows to push merges
    $protection = @{
        required_status_checks        = $null
        enforce_admins                = $false
        required_pull_request_reviews = $null
        restrictions                  = $null
        allow_force_pushes            = $false
        allow_deletions               = $false
    }

    $uri = "$BaseUrl/branches/$Branch/protection"
    Invoke-GitHubApi -Method PUT -Uri $uri -Body $protection | Out-Null
    Write-Host "  OK ($Branch)" -ForegroundColor Green
}

function Set-ProductionEnvironment {
    param([string[]]$ReviewerUsernames)

    Write-Host "Creating/updating environment: production" -ForegroundColor Cyan

    $reviewerList = @()
    foreach ($name in $ReviewerUsernames) {
        if ([string]::IsNullOrWhiteSpace($name)) { continue }
        $id = Get-UserId -Username $name.Trim()
        $reviewerList += @{ type = "User"; id = $id }
    }

    $body = @{
        wait_timer = 0
        reviewers  = $reviewerList
        deployment_branch_policy = @{
            protected_branches     = $false
            custom_branch_policies = $true
        }
    }

    Invoke-GitHubApi -Method PUT -Uri "$BaseUrl/environments/production" -Body $body | Out-Null

    if ($reviewerList.Count -eq 0) {
        Write-Host "  Environment created. Add reviewers in GitHub UI:" -ForegroundColor Yellow
        Write-Host "  Settings -> Environments -> production -> Required reviewers" -ForegroundColor Yellow
    }
    else {
        Write-Host "  OK (reviewers: $($ReviewerUsernames -join ', '))" -ForegroundColor Green
    }
}

# --- Main ---
Write-Host ""
Write-Host "GitHub protection setup for $Owner/$Repo" -ForegroundColor White
Write-Host "========================================" -ForegroundColor White
Write-Host ""

$configPath = Join-Path $PSScriptRoot "..\config\github-protection.json"
$config = Get-Content $configPath -Raw | ConvertFrom-Json
$ciCheck = $config.ci_status_check

if (-not $SkipStatusChecks) {
    Write-Host "Note: Status check '$ciCheck' must exist on GitHub." -ForegroundColor Yellow
    Write-Host "      Run CI once (open a PR to dev) before status checks work." -ForegroundColor Yellow
    Write-Host "      If setup fails, re-run with: -SkipStatusChecks" -ForegroundColor Yellow
    Write-Host ""
}

Test-RepositoryAccess
Set-ActionsWritePermission

Set-BranchProtection -Branch "dev" -ReviewCount 1 -RequireStatusChecks $true -Strict $true -StatusContext $ciCheck
Set-PromotionBranchProtection -Branch "stage"
Set-PromotionBranchProtection -Branch "pre-prod"
Set-BranchProtection -Branch "prod" -ReviewCount 1 -RequireStatusChecks $false

Set-ProductionEnvironment -ReviewerUsernames $Reviewers

Write-Host ""
Write-Host "Done! Summary:" -ForegroundColor Green
Write-Host "  dev       -> PR required (1 review), CI status check"
Write-Host "  stage     -> force-push blocked (Actions can auto-promote)"
Write-Host "  pre-prod  -> force-push blocked (Actions can auto-promote)"
Write-Host "  prod      -> PR + no force-push; deploy approval via 'production' environment"
Write-Host ""
Write-Host "Verify: try git push origin prod (should fail if protection works)" -ForegroundColor Cyan
