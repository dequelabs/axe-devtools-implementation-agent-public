#Requires -Version 5.1
<#
.SYNOPSIS
    axe DevTools Implementation Agent — Setup (Windows)
.DESCRIPTION
    Downloads the latest binary, detects your IDE, and writes the MCP config.
#>

$ErrorActionPreference = "Stop"

$Repo      = "dequelabs/axe-devtools-implementation-agent-public"
$InstallDir = "$env:USERPROFILE\.axe-devtools"
$Binary     = "$InstallDir\axe-imp-agent.exe"

# ── Helpers ────────────────────────────────────────────────────────────────────

function Write-Step  { Write-Host "`n  -> $args" -ForegroundColor Cyan }
function Write-Ok    { Write-Host "  [OK] $args" -ForegroundColor Green }
function Write-Fail  { Write-Host "  [!] $args" -ForegroundColor Red; exit 1 }
function Write-Dim   { Write-Host "      $args" -ForegroundColor DarkGray }

# ── Banner ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "  axe DevTools Implementation Agent -- Setup" -ForegroundColor White
Write-Dim  "https://github.com/$Repo"
Write-Host ""

# ── Download binary ────────────────────────────────────────────────────────────

Write-Step "Downloading latest binary for Windows..."

if (-not (Test-Path $InstallDir)) {
    New-Item -ItemType Directory -Path $InstallDir | Out-Null
}

$GhCmd = Get-Command "gh" -ErrorAction SilentlyContinue

if ($GhCmd) {
    gh release download --repo $Repo --pattern "axe-imp-agent-win.exe" --output $Binary --clobber
    if ($LASTEXITCODE -ne 0) { Write-Fail "gh release download failed." }
} else {
    Write-Host ""
    Write-Host "  GitHub CLI (gh) is required to download the binary." -ForegroundColor Red
    Write-Host ""
    Write-Host "  Install it from https://cli.github.com/ then re-run this script,"
    Write-Host "  or download the binary manually from:"
    Write-Host "  https://github.com/$Repo/releases/latest" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  Once downloaded, place the binary at: $Binary"
    Write-Host "  Then re-run this script — it will skip the download and continue setup."
    Write-Host ""
    if (-not (Test-Path $Binary)) { exit 1 }
    Write-Dim "Binary found at $Binary — continuing with setup..."
}

Write-Ok "Binary installed to $Binary"

# ── IDE detection ──────────────────────────────────────────────────────────────

Write-Step "Detecting IDE..."

$HasVSCode = $null -ne (Get-Command "code" -ErrorAction SilentlyContinue)
$HasCursor = $null -ne (Get-Command "cursor" -ErrorAction SilentlyContinue)

if ($HasVSCode -and $HasCursor) {
    Write-Host ""
    Write-Host "  Both VS Code and Cursor detected. Which IDE would you like to configure?"
    Write-Host "  1) VS Code"
    Write-Host "  2) Cursor"
    Write-Host "  3) Both"
    Write-Host ""
    $IdeChoice = Read-Host "  Enter choice [1/2/3]"
    switch ($IdeChoice) {
        "1" { $HasCursor = $false }
        "2" { $HasVSCode = $false }
        "3" { }
        default { Write-Fail "Invalid choice." }
    }
} elseif ($HasVSCode) {
    Write-Ok "VS Code detected"
} elseif ($HasCursor) {
    Write-Ok "Cursor detected"
} else {
    Write-Host ""
    Write-Host "  Could not auto-detect VS Code or Cursor."
    Write-Host "  1) VS Code"
    Write-Host "  2) Cursor"
    Write-Host ""
    $IdeChoice = Read-Host "  Which IDE are you using? [1/2]"
    switch ($IdeChoice) {
        "1" { $HasVSCode = $true }
        "2" { $HasCursor = $true }
        default { Write-Fail "Invalid choice." }
    }
}

# ── Config scope ───────────────────────────────────────────────────────────────

Write-Step "Where should the MCP config be written?"
Write-Host ""
Write-Host "  1) This project only  (writes to .vscode\ or .cursor\ in the current directory)"
Write-Host "  2) All projects       (writes to ~\.vscode\ or ~\.cursor\)"
Write-Host ""
$ScopeChoice = Read-Host "  Enter choice [1/2]"

$ConfigBase = switch ($ScopeChoice) {
    "1" { (Get-Location).Path }
    "2" { $env:USERPROFILE }
    default { Write-Fail "Invalid choice." }
}

# ── MCP config payload ─────────────────────────────────────────────────────────

$BinaryEscaped = $Binary -replace "\\", "\\\\"

$McpJson = @"
{
  "servers": {
    "axe-imp-agent": {
      "command": "$BinaryEscaped",
      "args": ["mcp"]
    }
  }
}
"@

$CursorJson = @"
{
  "mcpServers": {
    "axe-imp-agent": {
      "command": "$BinaryEscaped",
      "args": ["mcp"]
    }
  }
}
"@

# ── Write configs ──────────────────────────────────────────────────────────────

Write-Step "Writing MCP config..."

function Write-McpConfig {
    param($Dir, $Content, $Label)
    if (-not (Test-Path $Dir)) {
        New-Item -ItemType Directory -Path $Dir | Out-Null
    }
    $ConfigPath = "$Dir\mcp.json"
    if (Test-Path $ConfigPath) {
        Write-Dim "Existing $Label\mcp.json found — backing up to mcp.json.bak"
        Copy-Item $ConfigPath "$Dir\mcp.json.bak" -Force
    }
    $Content | Set-Content -Path $ConfigPath -Encoding UTF8
    Write-Ok "$Label\mcp.json written"
}

if ($HasVSCode) { Write-McpConfig "$ConfigBase\.vscode" $McpJson ".vscode" }
if ($HasCursor) { Write-McpConfig "$ConfigBase\.cursor" $CursorJson ".cursor" }

# ── Verify ─────────────────────────────────────────────────────────────────────

Write-Step "Verifying installation..."

if (Test-Path $Binary) {
    Write-Ok "Binary is in place at $Binary"
} else {
    Write-Fail "Binary not found at expected path."
}

# ── Next steps ─────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "  ------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "  Setup complete!" -ForegroundColor Green
Write-Host "  ------------------------------------------------------" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  Next steps:" -ForegroundColor White
Write-Host ""
Write-Host "  1. Open your IDE and make sure AI chat is in Agent mode"
Write-Host "  2. Type " -NoNewline; Write-Host "#adt-hello" -ForegroundColor Cyan -NoNewline; Write-Host " to confirm the MCP server is connected"
Write-Host "  3. Run the full workflow:"
Write-Host ""
Write-Host "     #adt-start       " -ForegroundColor Cyan -NoNewline; Write-Host "Welcome & branch setup"
Write-Host "     #adt-discovery   " -ForegroundColor Cyan -NoNewline; Write-Host "Scan your project"
Write-Host "     #adt-solution    " -ForegroundColor Cyan -NoNewline; Write-Host "Get recommendations"
Write-Host "     #adt-watcher     " -ForegroundColor Cyan -NoNewline; Write-Host "Implement axe-watcher"
Write-Host ""
Write-Dim  "Full docs: https://github.com/$Repo"
Write-Host ""
