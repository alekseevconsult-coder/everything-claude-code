#!/usr/bin/env python3
"""
mem0 client helper for Claude Code hooks.

Supports two modes:
  - Cloud:  set MEM0_API_KEY env var  →  uses mem0.MemoryClient (hosted)
  - Local:  no API key               →  uses mem0.Memory (local qdrant + LLM)

Usage:
  python3 mem0_client.py save   "<content>" [--user USER] [--tags tag1,tag2]
  python3 mem0_client.py search "<query>"   [--user USER] [--limit N]
  python3 mem0_client.py list               [--user USER]
  python3 mem0_client.py delete <memory_id> [--user USER]

Environment:
  MEM0_API_KEY   - mem0 cloud API key (optional; falls back to local mode)
  MEM0_USER_ID   - default user ID (default: claude-code-$USER)
  OPENAI_API_KEY - required for local mode (LLM + embeddings)
"""

import os
import sys
import json
import argparse
import getpass


def default_user_id() -> str:
    user = os.environ.get("MEM0_USER_ID")
    if user:
        return user
    system_user = getpass.getuser()
    return f"claude-code-{system_user}"


def get_memory():
    """Return the appropriate mem0 client based on available credentials."""
    api_key = os.environ.get("MEM0_API_KEY")
    if api_key:
        try:
            from mem0 import MemoryClient
            return MemoryClient(api_key=api_key), "cloud"
        except ImportError:
            print("[mem0] mem0ai not installed. Run: pip install mem0ai", file=sys.stderr)
            sys.exit(1)
    else:
        try:
            from mem0 import Memory
            return Memory(), "local"
        except ImportError:
            print("[mem0] mem0ai not installed. Run: pip install mem0ai", file=sys.stderr)
            sys.exit(1)


def cmd_save(args):
    """Save a memory. Content can be plain text or a list of chat messages."""
    m, mode = get_memory()
    user_id = args.user or default_user_id()

    content = args.content
    metadata = {}
    if args.tags:
        metadata["tags"] = [t.strip() for t in args.tags.split(",")]
    if args.category:
        metadata["category"] = args.category

    # If content looks like JSON chat messages, parse it
    try:
        parsed = json.loads(content)
        if isinstance(parsed, list):
            content = parsed
    except (json.JSONDecodeError, ValueError):
        pass

    result = m.add(content, user_id=user_id, metadata=metadata)
    print(json.dumps(result, indent=2))
    print(f"[mem0:{mode}] Memory saved for user '{user_id}'", file=sys.stderr)


def cmd_search(args):
    """Search memories by semantic query."""
    m, mode = get_memory()
    user_id = args.user or default_user_id()
    limit = args.limit or 5

    results = m.search(args.query, user_id=user_id, limit=limit)

    # Normalise response — cloud vs local differ slightly
    memories = results if isinstance(results, list) else results.get("results", [])

    if not memories:
        print(f"[mem0:{mode}] No relevant memories found for '{args.query}'", file=sys.stderr)
        return

    print(f"[mem0:{mode}] Found {len(memories)} relevant memor{'y' if len(memories)==1 else 'ies'}:", file=sys.stderr)
    for i, mem in enumerate(memories, 1):
        memory_text = mem.get("memory", mem.get("text", str(mem)))
        score = mem.get("score", mem.get("relevance_score", ""))
        score_str = f" (score: {score:.3f})" if isinstance(score, float) else ""
        print(f"  [{i}]{score_str} {memory_text}", file=sys.stderr)

    # Also write clean JSON to stdout for programmatic use
    print(json.dumps(memories, indent=2))


def cmd_list(args):
    """List all memories for a user."""
    m, mode = get_memory()
    user_id = args.user or default_user_id()

    results = m.get_all(user_id=user_id)
    memories = results if isinstance(results, list) else results.get("results", [])

    if not memories:
        print(f"[mem0:{mode}] No memories found for user '{user_id}'", file=sys.stderr)
        return

    print(f"[mem0:{mode}] {len(memories)} stored memor{'y' if len(memories)==1 else 'ies'} for '{user_id}':", file=sys.stderr)
    for i, mem in enumerate(memories, 1):
        memory_text = mem.get("memory", mem.get("text", str(mem)))
        mem_id = mem.get("id", "?")
        print(f"  [{i}] ({mem_id[:8]}…) {memory_text}", file=sys.stderr)

    print(json.dumps(memories, indent=2))


def cmd_delete(args):
    """Delete a specific memory by ID."""
    m, mode = get_memory()
    user_id = args.user or default_user_id()

    m.delete(args.memory_id)
    print(f"[mem0:{mode}] Deleted memory '{args.memory_id}' for user '{user_id}'", file=sys.stderr)
    print(json.dumps({"deleted": args.memory_id}))


def main():
    parser = argparse.ArgumentParser(description="mem0 client for Claude Code hooks")
    parser.add_argument("--user", help="User ID (default: claude-code-$USER)")
    sub = parser.add_subparsers(dest="command")

    # save
    p_save = sub.add_parser("save", help="Save a memory")
    p_save.add_argument("content", help="Memory content (text or JSON chat messages)")
    p_save.add_argument("--tags", help="Comma-separated tags")
    p_save.add_argument("--category", help="Category label (e.g. preference, pattern, error)")

    # search
    p_search = sub.add_parser("search", help="Semantic memory search")
    p_search.add_argument("query", help="Search query")
    p_search.add_argument("--limit", type=int, default=5, help="Max results (default: 5)")

    # list
    sub.add_parser("list", help="List all memories")

    # delete
    p_del = sub.add_parser("delete", help="Delete a memory by ID")
    p_del.add_argument("memory_id", help="Memory ID to delete")

    args = parser.parse_args()

    if args.command == "save":
        cmd_save(args)
    elif args.command == "search":
        cmd_search(args)
    elif args.command == "list":
        cmd_list(args)
    elif args.command == "delete":
        cmd_delete(args)
    else:
        parser.print_help()
        sys.exit(1)


if __name__ == "__main__":
    main()
