# One-time setup: Docker Sandboxes + Orca + T3 Code on Windows.
# Run in PowerShell:  powershell -ExecutionPolicy Bypass -File $HOME\boxed\setup-windows.ps1
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

function Refresh-Path {
  $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
              [Environment]::GetEnvironmentVariable("Path", "User")
}

# 1. OpenSSH client (built into Windows 10/11, but check)
if (-not (Get-Command ssh -ErrorAction SilentlyContinue)) {
  Write-Host "OpenSSH client missing. Run this in an admin PowerShell, then rerun:"
  Write-Host "  Add-WindowsCapability -Online -Name OpenSSH.Client~~~~0.0.1.0"
  exit 1
}

# 2. Install sbx
if (-not (Get-Command sbx -ErrorAction SilentlyContinue)) {
  winget install --id Docker.sbx -e
  Refresh-Path
}

# 3. Sign in (pick "Balanced" network policy when asked)
sbx login

# 4. Claude signs in with your subscription via /login (see the end).
#    To use API keys instead (stored on the host, never in the sandbox):
# sbx secret set anthropic
# sbx secret set openai   # Codex

# 5. Enable <name>.sbx SSH hosts
sbx setup ssh

# 6. Install T3 Code (Orca: download the Windows installer from
#    https://github.com/stablyai/orca/releases)
winget install --id T3Tools.T3Code -e

# 7. Make sure ~\Dev exists, then create the sandbox from sbxenv.yaml
New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot "..\Dev") | Out-Null
sbx env create

# 8. Smoke test
ssh dev.sbx 'echo "dev.sbx is reachable"'

Write-Host ""
Write-Host "Done. Now add dev.sbx once in each app:"
Write-Host "  Orca:    Settings > SSH > Add Target, host dev.sbx, user _default_user_"
Write-Host "  T3 Code: Add SSH environment, host dev.sbx"
Write-Host ""
Write-Host "Sign in to Claude once: run 'sbx exec -it dev claude', then /login"
