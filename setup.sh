#!/usr/bin/env bash
set -e

REPO="dequelabs/axe-devtools-implementation-agent-public"
INSTALL_DIR="$HOME/.axe-devtools"
BINARY="$INSTALL_DIR/axe-imp-agent"

# ── Helpers ────────────────────────────────────────────────────────────────────

bold()  { printf "\033[1m%s\033[0m" "$*"; }
green() { printf "\033[32m%s\033[0m" "$*"; }
cyan()  { printf "\033[36m%s\033[0m" "$*"; }
red()   { printf "\033[31m%s\033[0m" "$*"; }
dim()   { printf "\033[2m%s\033[0m" "$*"; }

step() { echo ""; echo "  $(bold "→") $*"; }
ok()   { echo "  $(green "✓") $*"; }
err()  { echo "  $(red "✗") $*"; exit 1; }

# ── Banner ─────────────────────────────────────────────────────────────────────

echo ""
echo "  $(bold "axe DevTools Implementation Agent — Setup")"
echo "  $(dim "https://github.com/$REPO")"
echo ""

# ── OS detection ───────────────────────────────────────────────────────────────

OS="$(uname -s)"
case "$OS" in
  Darwin) ASSET="axe-imp-agent-macos" ;;
  Linux)  ASSET="axe-imp-agent-linux" ;;
  *)      err "Unsupported OS: $OS. Use setup.ps1 on Windows." ;;
esac

# ── Download binary ────────────────────────────────────────────────────────────

step "Downloading latest binary for $OS..."

mkdir -p "$INSTALL_DIR"

if command -v gh &>/dev/null; then
  gh release download --repo "$REPO" --pattern "$ASSET" --output "$BINARY" --clobber
else
  echo ""
  echo "  $(red "GitHub CLI (gh) is required to download the binary.")"
  echo ""
  echo "  Install it from $(cyan "https://cli.github.com/") then re-run this script,"
  echo "  or download the binary manually from:"
  echo "  $(cyan "https://github.com/$REPO/releases/latest")"
  echo ""
  echo "  Once downloaded, place the binary at: $(bold "$BINARY")"
  echo "  Then re-run this script — it will skip the download and continue setup."
  echo ""
  # If the binary already exists (manual download), continue anyway
  if [ ! -f "$BINARY" ]; then
    exit 1
  fi
  echo "  $(dim "Binary found at $BINARY — continuing with setup...")"
fi

chmod +x "$BINARY"

# macOS: remove quarantine flag so it runs without a security prompt
if [ "$OS" = "Darwin" ]; then
  xattr -d com.apple.quarantine "$BINARY" 2>/dev/null || true
fi

ok "Binary installed to $BINARY"

# ── IDE detection ──────────────────────────────────────────────────────────────

step "Detecting IDE..."

HAS_VSCODE=false
HAS_CURSOR=false

# Check PATH first, then fall back to common macOS install locations
if command -v code &>/dev/null; then
  HAS_VSCODE=true
elif [ -d "/Applications/Visual Studio Code.app" ] || [ -d "$HOME/Applications/Visual Studio Code.app" ]; then
  HAS_VSCODE=true
fi

if command -v cursor &>/dev/null; then
  HAS_CURSOR=true
elif [ -d "/Applications/Cursor.app" ] || [ -d "$HOME/Applications/Cursor.app" ]; then
  HAS_CURSOR=true
fi

if $HAS_VSCODE && $HAS_CURSOR; then
  echo ""
  echo "  Both VS Code and Cursor detected. Which IDE would you like to configure?"
  echo "  $(cyan "1)") VS Code"
  echo "  $(cyan "2)") Cursor"
  echo "  $(cyan "3)") Both"
  echo ""
  read -rp "  Enter choice [1/2/3]: " IDE_CHOICE
  case "$IDE_CHOICE" in
    1) HAS_CURSOR=false ;;
    2) HAS_VSCODE=false ;;
    3) ;;
    *) err "Invalid choice." ;;
  esac
elif $HAS_VSCODE; then
  ok "VS Code detected"
elif $HAS_CURSOR; then
  ok "Cursor detected"
else
  echo ""
  echo "  Could not auto-detect VS Code or Cursor."
  echo "  $(cyan "1)") VS Code"
  echo "  $(cyan "2)") Cursor"
  echo ""
  read -rp "  Which IDE are you using? [1/2]: " IDE_CHOICE
  case "$IDE_CHOICE" in
    1) HAS_VSCODE=true ;;
    2) HAS_CURSOR=true ;;
    *) err "Invalid choice." ;;
  esac
fi

# ── Config scope ───────────────────────────────────────────────────────────────

step "Where should the MCP config be written?"
echo ""
echo "  $(cyan "1)") This project only  $(dim "(writes to .vscode/ or .cursor/ in the current directory)")"
echo "  $(cyan "2)") All projects       $(dim "(writes to ~/.vscode/ or ~/.cursor/)")"
echo ""
read -rp "  Enter choice [1/2]: " SCOPE_CHOICE

case "$SCOPE_CHOICE" in
  1) CONFIG_BASE="$(pwd)" ;;
  2) CONFIG_BASE="$HOME" ;;
  *) err "Invalid choice." ;;
esac

# ── MCP config payload ─────────────────────────────────────────────────────────

MCP_JSON=$(cat <<EOF
{
  "servers": {
    "axe-imp-agent": {
      "command": "$BINARY",
      "args": ["mcp"]
    }
  }
}
EOF
)

CURSOR_JSON=$(cat <<EOF
{
  "mcpServers": {
    "axe-imp-agent": {
      "command": "$BINARY",
      "args": ["mcp"]
    }
  }
}
EOF
)

# ── Write configs ──────────────────────────────────────────────────────────────

step "Writing MCP config..."

write_config() {
  local dir="$1"
  local content="$2"
  local label="$3"
  mkdir -p "$dir"
  if [ -f "$dir/mcp.json" ]; then
    echo "  $(dim "Existing $label/mcp.json found — backing up to mcp.json.bak")"
    cp "$dir/mcp.json" "$dir/mcp.json.bak"
  fi
  echo "$content" > "$dir/mcp.json"
  ok "$label/mcp.json written"
}

$HAS_VSCODE && write_config "$CONFIG_BASE/.vscode" "$MCP_JSON"    ".vscode"
$HAS_CURSOR && write_config "$CONFIG_BASE/.cursor" "$CURSOR_JSON" ".cursor"

# ── Verify ─────────────────────────────────────────────────────────────────────

step "Verifying installation..."

if "$BINARY" --version &>/dev/null; then
  ok "Binary is executable and working"
else
  echo "  $(dim "Could not run --version (normal for some builds). Binary is in place.")"
fi

# ── Next steps ─────────────────────────────────────────────────────────────────

echo ""
echo "  ──────────────────────────────────────────────────────"
echo "  $(green "$(bold "Setup complete!")")"
echo "  ──────────────────────────────────────────────────────"
echo ""
echo "  $(bold "Next steps:")"
echo ""
echo "  1. Open your IDE and make sure AI chat is in $(bold "Agent mode")"
echo "  2. Type $(cyan "#adt-hello") to confirm the MCP server is connected"
echo "  3. Run the full workflow:"
echo ""
echo "     $(cyan "#adt-start")       Welcome & branch setup"
echo "     $(cyan "#adt-discovery")   Scan your project"
echo "     $(cyan "#adt-solution")    Get recommendations"
echo "     $(cyan "#adt-watcher")     Implement axe-watcher"
echo ""
echo "  $(dim "Full docs: https://github.com/$REPO")"
echo ""
