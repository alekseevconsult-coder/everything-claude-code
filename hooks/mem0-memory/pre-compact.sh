#!/bin/bash
# PreCompact Hook - Save critical context to mem0 before context compaction
#
# Runs before Claude compacts context. Signals Claude to extract and persist
# any important in-progress state that would otherwise be lost in summarization.
#
# Hook config (in ~/.claude/settings.json):
# {
#   "hooks": {
#     "PreCompact": [{
#       "matcher": "*",
#       "hooks": [{
#         "type": "command",
#         "command": "~/.claude/hooks/mem0-memory/pre-compact.sh"
#       }]
#     }]
#   }
# }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MEM0_CLIENT="$SCRIPT_DIR/mem0_client.py"

# Check if mem0ai is installed
if ! python3 -c "import mem0" 2>/dev/null; then
  exit 0
fi

PROJECT_NAME=$(basename "$(pwd)")

echo "" >&2
echo "[mem0] Context compaction imminent — saving critical state" >&2
echo "[mem0] Project: $PROJECT_NAME" >&2
echo "" >&2
echo "[mem0] INSTRUCTION: Before context compacts, save any critical in-progress facts:" >&2
echo "[mem0]   - Current task/goal being worked on" >&2
echo "[mem0]   - Key decisions made so far" >&2
echo "[mem0]   - Files currently being modified" >&2
echo "[mem0]   - Any unresolved blockers" >&2
echo "" >&2
echo "[mem0] Command: python3 ~/.claude/hooks/mem0-memory/mem0_client.py save \"<fact>\" --category project --tags in-progress,$PROJECT_NAME" >&2
