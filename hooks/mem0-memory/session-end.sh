#!/bin/bash
# Stop Hook - Signal Claude to extract and persist memories at session end
#
# Reads the session transcript (via CLAUDE_TRANSCRIPT_PATH) and signals
# Claude to identify key learnings and save them to mem0.
#
# Hook config (in ~/.claude/settings.json):
# {
#   "hooks": {
#     "Stop": [{
#       "matcher": "*",
#       "hooks": [{
#         "type": "command",
#         "command": "~/.claude/hooks/mem0-memory/session-end.sh"
#       }]
#     }]
#   }
# }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MEM0_CLIENT="$SCRIPT_DIR/mem0_client.py"
MIN_MESSAGES=5

# Check if mem0ai is installed
if ! python3 -c "import mem0" 2>/dev/null; then
  exit 0
fi

transcript_path="${CLAUDE_TRANSCRIPT_PATH:-}"

if [ -z "$transcript_path" ] || [ ! -f "$transcript_path" ]; then
  exit 0
fi

# Count user messages — skip trivially short sessions
message_count=$(grep -c '"type":"user"' "$transcript_path" 2>/dev/null || echo "0")

if [ "$message_count" -lt "$MIN_MESSAGES" ]; then
  exit 0
fi

PROJECT_NAME=$(basename "$(pwd)")

echo "" >&2
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
echo "[mem0] Session complete ($message_count messages) — persist learnings" >&2
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
echo "[mem0] Project: $PROJECT_NAME" >&2
echo "[mem0] Save key facts by running:" >&2
echo "  python3 ~/.claude/hooks/mem0-memory/mem0_client.py save \"<fact>\" --category preference" >&2
echo "  python3 ~/.claude/hooks/mem0-memory/mem0_client.py save \"<fact>\" --category pattern" >&2
echo "  python3 ~/.claude/hooks/mem0-memory/mem0_client.py save \"<fact>\" --category error" >&2
echo "" >&2
echo "[mem0] Or save this whole session automatically:" >&2
echo "  ~/.claude/hooks/mem0-memory/save-session.sh" >&2
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2

# Signal to Claude to extract memories from this session
echo "[mem0] INSTRUCTION: Before ending, identify 3-5 key facts worth remembering from this session." >&2
echo "[mem0] Use: python3 ~/.claude/hooks/mem0-memory/mem0_client.py save \"<fact>\" --category <type>" >&2
echo "[mem0] Categories: preference | pattern | error | project | workflow" >&2
