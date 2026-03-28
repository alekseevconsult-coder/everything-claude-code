#!/bin/bash
# Save Session Script - Auto-extract and persist session learnings to mem0
#
# Reads CLAUDE_TRANSCRIPT_PATH and uses an LLM call (via mem0's built-in
# extraction) to identify and store key facts from the session.
#
# Usage: ~/.claude/hooks/mem0-memory/save-session.sh [user_id]
#
# Called automatically by session-end.sh suggestion, or run manually.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MEM0_CLIENT="$SCRIPT_DIR/mem0_client.py"

USER_ID="${1:-}"

if ! python3 -c "import mem0" 2>/dev/null; then
  echo "[mem0] mem0ai not installed. Run: pip install mem0ai" >&2
  exit 1
fi

transcript_path="${CLAUDE_TRANSCRIPT_PATH:-}"

if [ -z "$transcript_path" ] || [ ! -f "$transcript_path" ]; then
  echo "[mem0] No transcript found (CLAUDE_TRANSCRIPT_PATH not set or file missing)" >&2
  echo "[mem0] Save individual facts manually:" >&2
  echo "  python3 $MEM0_CLIENT save \"<fact>\" --category <type>" >&2
  exit 0
fi

PROJECT_NAME=$(basename "$(pwd)")
GIT_REMOTE=$(git remote get-url origin 2>/dev/null | sed 's|.*/||' | sed 's|\.git$||' || echo "")
CONTEXT_TAG="${GIT_REMOTE:-$PROJECT_NAME}"

echo "[mem0] Extracting session learnings from transcript..." >&2

# Extract conversation turns and pass to mem0 for automatic fact extraction
python3 << PYEOF
import sys, json, os

transcript_path = os.environ.get("CLAUDE_TRANSCRIPT_PATH", "")
user_id_arg = "${USER_ID}"

try:
    from mem0 import MemoryClient, Memory

    api_key = os.environ.get("MEM0_API_KEY")
    if api_key:
        m = MemoryClient(api_key=api_key)
    else:
        m = Memory()

    # Determine user ID
    import getpass
    user_id = user_id_arg or os.environ.get("MEM0_USER_ID") or f"claude-code-{getpass.getuser()}"

    # Read and parse transcript
    with open(transcript_path) as f:
        lines = f.readlines()

    messages = []
    for line in lines:
        line = line.strip()
        if not line:
            continue
        try:
            entry = json.loads(line)
            role = entry.get("type", "")
            if role == "user":
                content = entry.get("message", {})
                if isinstance(content, dict):
                    text = " ".join(
                        p.get("text", "") for p in content.get("content", [])
                        if isinstance(p, dict) and p.get("type") == "text"
                    )
                elif isinstance(content, str):
                    text = content
                else:
                    continue
                if text.strip():
                    messages.append({"role": "user", "content": text.strip()})
            elif role == "assistant":
                content = entry.get("message", {})
                if isinstance(content, dict):
                    text = " ".join(
                        p.get("text", "") for p in content.get("content", [])
                        if isinstance(p, dict) and p.get("type") == "text"
                    )
                elif isinstance(content, str):
                    text = content
                else:
                    continue
                if text.strip():
                    messages.append({"role": "assistant", "content": text[:2000]})  # cap size
        except (json.JSONDecodeError, KeyError):
            continue

    if len(messages) < 4:
        print("[mem0] Session too short for automatic extraction", file=sys.stderr)
        sys.exit(0)

    # Limit to last 40 messages to avoid token bloat
    messages = messages[-40:]

    result = m.add(
        messages,
        user_id=user_id,
        metadata={
            "source": "session-auto-extract",
            "project": "${CONTEXT_TAG}",
            "category": "session"
        }
    )

    saved = result if isinstance(result, list) else result.get("results", [])
    print(f"[mem0] Extracted and saved {len(saved)} memor{'y' if len(saved)==1 else 'ies'} from session", file=sys.stderr)
    for m_entry in saved:
        text = m_entry.get("memory", m_entry.get("text", ""))
        action = m_entry.get("event", "")
        if text:
            print(f"  [{action}] {text}", file=sys.stderr)

except ImportError:
    print("[mem0] mem0ai not installed. Run: pip install mem0ai", file=sys.stderr)
    sys.exit(1)
except Exception as e:
    print(f"[mem0] Error saving session: {e}", file=sys.stderr)
    sys.exit(1)
PYEOF
