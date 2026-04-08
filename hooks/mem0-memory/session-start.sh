#!/bin/bash
# SessionStart Hook - Load memories from mem0 at session start
#
# Queries mem0 for memories relevant to the current project and user,
# then prints them to stderr so Claude loads them as context.
#
# Hook config (in ~/.claude/settings.json):
# {
#   "hooks": {
#     "SessionStart": [{
#       "matcher": "*",
#       "hooks": [{
#         "type": "command",
#         "command": "~/.claude/hooks/mem0-memory/session-start.sh"
#       }]
#     }]
#   }
# }
#
# Environment:
#   MEM0_API_KEY   - mem0 cloud API key (optional; falls back to local)
#   MEM0_USER_ID   - override default user ID
#   OPENAI_API_KEY - required for local mode

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MEM0_CLIENT="$SCRIPT_DIR/mem0_client.py"

# Check if mem0ai is installed
if ! python3 -c "import mem0" 2>/dev/null; then
  echo "[mem0] mem0ai not installed — run setup.sh to enable memory" >&2
  exit 0
fi

# Build context query from current project directory
PROJECT_DIR=$(pwd)
PROJECT_NAME=$(basename "$PROJECT_DIR")
GIT_REMOTE=$(git remote get-url origin 2>/dev/null | sed 's|.*/||' | sed 's|\.git$||' || echo "")

# Build a rich query string for semantic search
if [ -n "$GIT_REMOTE" ]; then
  QUERY="project $PROJECT_NAME $GIT_REMOTE coding preferences patterns"
else
  QUERY="project $PROJECT_NAME coding preferences patterns workflows"
fi

echo "[mem0] Loading memories for project: $PROJECT_NAME" >&2

# Search for project-specific memories
MEMORIES=$(python3 "$MEM0_CLIENT" search "$QUERY" --limit 8 2>/dev/null)

if [ -z "$MEMORIES" ] || [ "$MEMORIES" = "[]" ] || [ "$MEMORIES" = "null" ]; then
  # Try a broader query for general preferences
  MEMORIES=$(python3 "$MEM0_CLIENT" search "coding preferences workflow patterns" --limit 5 2>/dev/null)
fi

if [ -n "$MEMORIES" ] && [ "$MEMORIES" != "[]" ] && [ "$MEMORIES" != "null" ]; then
  # Format memories for Claude's context
  echo "" >&2
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
  echo "[mem0] LOADED MEMORIES — apply these automatically:" >&2
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2

  # Parse and print each memory cleanly
  echo "$MEMORIES" | python3 -c "
import sys, json
try:
    memories = json.load(sys.stdin)
    for i, m in enumerate(memories, 1):
        text = m.get('memory', m.get('text', str(m)))
        category = m.get('metadata', {}).get('category', '')
        cat_str = f' [{category}]' if category else ''
        print(f'  {i}.{cat_str} {text}', file=sys.stderr)
except Exception:
    pass
" 2>&1 >&2

  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" >&2
  echo "" >&2
else
  echo "[mem0] No relevant memories found — fresh context" >&2
fi
