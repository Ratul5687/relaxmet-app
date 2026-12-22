# Copies the public website source into the existing Firebase Hosting target.
# This matches the verified TALIMET public-hosting model.
# Firebase requires the hosting root to live inside backend/firebase.
# Usage: powershell -File scripts/sync-website-hosting.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root 'website'
$destination = Join-Path $root 'backend\firebase\website'

if (Test-Path $destination) { Remove-Item $destination -Recurse -Force }
New-Item -ItemType Directory -Path $destination | Out-Null
Copy-Item -Path (Join-Path $source '*') -Destination $destination -Recurse -Force
Remove-Item (Join-Path $destination 'tools') -Recurse -Force -ErrorAction SilentlyContinue

Write-Output "Website hosting payload ready at $destination"
Write-Output 'Preview locally: node website/tools/serve.mjs 8788'
Write-Output 'Deploy after approval: firebase deploy --project monerbondhu-wellness --only hosting:website'
