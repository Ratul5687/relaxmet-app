<#
Builds and deploys only the separate admin Hosting target by default.
Production security rules and Cloud Functions require explicit opt-in switches.

Example:
  .\scripts\deploy-firebase.ps1 -ProjectId monerbondhu-wellness

Required environment variables for an admin build:
  FIREBASE_API_KEY, FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID,
  FIREBASE_AUTH_DOMAIN, FIREBASE_STORAGE_BUCKET
#>
param(
  [string]$ProjectId = '',
  [switch]$SkipAdminBuild,
  [switch]$DeployProductionRules,
  [switch]$DeployStorageRules,
  [switch]$DeployFunctions
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$firebaseDir = Join-Path $repoRoot 'backend\firebase'
$adminDir = Join-Path $repoRoot 'admin'
$functionsDir = Join-Path $firebaseDir 'functions'

. (Join-Path $PSScriptRoot 'dev-env.ps1')

function Fail([string]$message) {
  Write-Host "ERROR: $message" -ForegroundColor Red
  exit 1
}

$firebase = Get-Command firebase -ErrorAction SilentlyContinue
if (-not $firebase) {
  Fail 'Firebase CLI not found. Install it with: npm install --global firebase-tools'
}

if (-not $ProjectId) {
  $rcPath = Join-Path $firebaseDir '.firebaserc'
  if (Test-Path $rcPath) {
    $rc = Get-Content $rcPath -Raw | ConvertFrom-Json
    $ProjectId = $rc.projects.default
  }
}
if (-not $ProjectId -or $ProjectId -eq 'REPLACE_WITH_FIREBASE_PROJECT_ID') {
  Fail 'No Firebase project id. Pass -ProjectId <id> or edit backend/firebase/.firebaserc.'
}

$login = (& firebase login:list 2>&1 | Out-String)
if ($LASTEXITCODE -ne 0 -or $login -match 'No authorized accounts') {
  Fail 'Firebase CLI is not signed in. Run: firebase login'
}

if (-not $SkipAdminBuild) {
  $defineNames = @(
    'FIREBASE_API_KEY',
    'FIREBASE_APP_ID',
    'FIREBASE_MESSAGING_SENDER_ID',
    'FIREBASE_AUTH_DOMAIN',
    'FIREBASE_STORAGE_BUCKET'
  )
  $buildDefines = @("--dart-define=FIREBASE_PROJECT_ID=$ProjectId")
  $missing = @()
  foreach ($name in $defineNames) {
    $value = [Environment]::GetEnvironmentVariable($name)
    if ([string]::IsNullOrWhiteSpace($value)) {
      $missing += $name
    } else {
      $buildDefines += "--dart-define=$name=$value"
    }
  }
  if ($missing.Count -gt 0) {
    Fail "Missing Firebase web configuration: $($missing -join ', '). Use the Firebase console web-app SDK configuration; never invent these values."
  }

  Push-Location $adminDir
  try {
    Write-Host 'Resolving admin dependencies...'
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { Fail 'flutter pub get failed in admin/.' }
    Write-Host 'Building the separate admin web app...'
    & flutter build web --release --no-web-resources-cdn --no-wasm-dry-run @buildDefines
    if ($LASTEXITCODE -ne 0) { Fail 'flutter build web failed in admin/.' }
  } finally {
    Pop-Location
  }
}

$adminBuild = Join-Path $adminDir 'build\web'
if (-not (Test-Path (Join-Path $adminBuild 'index.html'))) {
  Fail 'admin/build/web/index.html is missing. Build the admin app first.'
}

$adminHosting = Join-Path $firebaseDir 'admin'
if (Test-Path $adminHosting) {
  Remove-Item (Join-Path $adminHosting '*') -Recurse -Force
} else {
  New-Item -ItemType Directory -Path $adminHosting | Out-Null
}
Copy-Item -Path (Join-Path $adminBuild '*') -Destination $adminHosting -Recurse -Force

Push-Location $functionsDir
try {
  if ($DeployFunctions) {
    Write-Host 'Installing Cloud Functions dependencies...'
    & npm ci --no-audit --no-fund
    if ($LASTEXITCODE -ne 0) { Fail 'npm ci failed in backend/firebase/functions.' }
  }
  Write-Host 'Compiling Cloud Functions as a preflight check...'
  & npm run build
  if ($LASTEXITCODE -ne 0) { Fail 'TypeScript build failed for Cloud Functions.' }
} finally {
  Pop-Location
}

$deployTargets = @('hosting:admin')
if ($DeployProductionRules) {
  $deployTargets += @('firestore:rules', 'firestore:indexes')
}
if ($DeployStorageRules) {
  $deployTargets += 'storage'
}
if ($DeployFunctions) {
  $deployTargets += 'functions'
}

Push-Location $firebaseDir
try {
  Write-Host "Deploying only: $($deployTargets -join ', ')"
  & firebase deploy --project $ProjectId --only ($deployTargets -join ',')
  $deployCode = $LASTEXITCODE
} finally {
  Pop-Location
}

if ($deployCode -ne 0) {
  Fail 'Firebase deploy failed. No other Hosting target or rules should be changed manually until the error is understood.'
}

Write-Host 'Admin deployment finished. Verify the actual admin site URL and release in Firebase Hosting.'
