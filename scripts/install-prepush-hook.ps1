$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$HookPath = Join-Path $RepoRoot ".git\hooks\pre-push"
if (-not (Test-Path (Join-Path $RepoRoot ".git\hooks"))) {
  throw "Run this inside a git clone of saibuilds/seo-drip-pages."
}
$hookScript = @'
#!/bin/sh
if command -v node >/dev/null 2>&1; then
  node scripts/verify-drip-prepush.mjs --git-diff origin/main..HEAD
else
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/verify-drip-prepush.ps1
fi
'@
[System.IO.File]::WriteAllText($HookPath, $hookScript, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "[OK] Installed pre-push gate at $HookPath" -ForegroundColor Green
