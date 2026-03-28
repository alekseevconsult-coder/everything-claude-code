#!/bin/bash
# Setup Script - Install mem0 integration for Claude Code
#
# Run this once to install the hooks into ~/.claude/hooks/mem0-memory/
# and enable mem0 memory persistence across Claude Code sessions.
#
# Usage:
#   ./setup.sh              # Install with local mem0 (requires OPENAI_API_KEY)
#   ./setup.sh --cloud      # Install with mem0 cloud (requires MEM0_API_KEY)
#   ./setup.sh --uninstall  # Remove the integration

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${HOME}/.claude/hooks/mem0-memory"
SETTINGS_FILE="${HOME}/.claude/settings.json"

MODE="local"
if [[ "$1" == "--cloud" ]]; then
  MODE="cloud"
elif [[ "$1" == "--uninstall" ]]; then
  MODE="uninstall"
fi

# ── Uninstall ──────────────────────────────────────────────────────────────
if [[ "$MODE" == "uninstall" ]]; then
  echo "Uninstalling mem0 memory hooks..."
  rm -rf "$INSTALL_DIR"
  echo "Done. Remove the mem0-memory entries from $SETTINGS_FILE manually."
  exit 0
fi

# ── Install Python package ─────────────────────────────────────────────────
echo "Installing mem0ai..."
if command -v pip3 >/dev/null 2>&1; then
  pip3 install mem0ai --quiet
elif command -v pip >/dev/null 2>&1; then
  pip install mem0ai --quiet
else
  echo "ERROR: pip not found. Install Python 3 with pip first." >&2
  exit 1
fi

# ── Verify credentials ─────────────────────────────────────────────────────
if [[ "$MODE" == "cloud" ]]; then
  if [ -z "$MEM0_API_KEY" ]; then
    echo ""
    echo "WARNING: MEM0_API_KEY not set."
    echo "Get your API key at https://app.mem0.ai/dashboard/api-keys"
    echo "Then add to your shell profile:"
    echo "  export MEM0_API_KEY=your_key_here"
    echo ""
  else
    echo "✓ MEM0_API_KEY detected — will use mem0 cloud"
  fi
else
  if [ -z "$OPENAI_API_KEY" ]; then
    echo ""
    echo "WARNING: OPENAI_API_KEY not set (required for local mode)."
    echo "Add to your shell profile:"
    echo "  export OPENAI_API_KEY=your_key_here"
    echo ""
    echo "Or switch to cloud mode: ./setup.sh --cloud"
    echo ""
  else
    echo "✓ OPENAI_API_KEY detected — will use local mem0"
  fi
fi

# ── Copy hook scripts ──────────────────────────────────────────────────────
echo "Installing hooks to $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR"
cp "$SCRIPT_DIR"/*.py "$INSTALL_DIR/"
cp "$SCRIPT_DIR"/*.sh "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR"/*.sh

echo "✓ Hook scripts installed"

# ── Update settings.json ───────────────────────────────────────────────────
if [ ! -f "$SETTINGS_FILE" ]; then
  echo '{}' > "$SETTINGS_FILE"
fi

echo ""
echo "Add these entries to $SETTINGS_FILE under 'hooks':"
echo ""
cat << 'JSON'
{
  "hooks": {
    "SessionStart": [{
      "matcher": "*",
      "hooks": [{
        "type": "command",
        "command": "~/.claude/hooks/mem0-memory/session-start.sh"
      }]
    }],
    "PreCompact": [{
      "matcher": "*",
      "hooks": [{
        "type": "command",
        "command": "~/.claude/hooks/mem0-memory/pre-compact.sh"
      }]
    }],
    "Stop": [{
      "matcher": "*",
      "hooks": [{
        "type": "command",
        "command": "~/.claude/hooks/mem0-memory/session-end.sh"
      }]
    }]
  }
}
JSON

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Setup complete! mem0 memory is ready."
echo ""
echo "Test it:"
echo "  python3 $INSTALL_DIR/mem0_client.py save \"I prefer TypeScript over JavaScript\" --category preference"
echo "  python3 $INSTALL_DIR/mem0_client.py search \"language preferences\""
echo "  python3 $INSTALL_DIR/mem0_client.py list"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
