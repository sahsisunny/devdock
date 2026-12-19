#!/usr/bin/env bash
set -euo pipefail

BIN="${1:-}"
if [[ -z "${BIN}" ]]; then
    echo "Usage: $0 <path-to-devdock-mcp>" >&2
    exit 2
fi

if [[ ! -x "${BIN}" ]]; then
    echo "Error: executable not found at ${BIN}" >&2
    exit 1
fi

python3 - "${BIN}" <<'PY'
import json
import subprocess
import sys

binary = sys.argv[1]

proc = subprocess.Popen(
    [binary],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
    text=True,
    bufsize=1,
)

def send(obj):
    assert proc.stdin is not None
    proc.stdin.write(json.dumps(obj) + "\n")
    proc.stdin.flush()

def recv_json(label):
    assert proc.stdout is not None
    line = proc.stdout.readline()
    if not line:
        stderr = proc.stderr.read() if proc.stderr else ""
        print(f"FAIL: EOF waiting for {label}; stderr={stderr!r}", file=sys.stderr)
        proc.kill()
        sys.exit(1)
    try:
        msg = json.loads(line)
    except json.JSONDecodeError as exc:
        print(f"FAIL: non-JSON output on stdout for {label}: {line!r} ({exc})", file=sys.stderr)
        proc.kill()
        sys.exit(1)
    if msg.get("jsonrpc") != "2.0":
        print(f"FAIL: stdout message is not JSON-RPC 2.0: {msg!r}", file=sys.stderr)
        proc.kill()
        sys.exit(1)
    return msg

try:
    send({
        "jsonrpc": "2.0",
        "id": 1,
        "method": "initialize",
        "params": {
            "protocolVersion": "2025-03-26",
            "capabilities": {},
            "clientInfo": {"name": "verify-mcp-stdio", "version": "1.0.0"},
        },
    })
    init_msg = recv_json("initialize")
    init_res = init_msg.get("result", {})
    if init_res.get("serverInfo", {}).get("name") != "devdock-mcp":
        print(f"FAIL: unexpected initialize response: {init_msg!r}", file=sys.stderr)
        sys.exit(1)

    send({"jsonrpc": "2.0", "method": "notifications/initialized"})

    send({"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}})
    list_msg = recv_json("tools/list")
    read_tools = {
        "list_profiles",
        "list_projects",
        "get_project",
        "get_project_notes",
        "search",
        "get_recent_activity",
    }
    write_tools = {
        "open_project",
        "add_note",
        "toggle_checklist_item",
    }
    expected_tools = read_tools | write_tools
    tools = list_msg.get("result", {}).get("tools", [])
    actual_tools = {t.get("name") for t in tools}
    if actual_tools != expected_tools:
        print(f"FAIL: tool mismatch. expected={sorted(expected_tools)} actual={sorted(actual_tools)}", file=sys.stderr)
        sys.exit(1)

    for tool in tools:
        tname = tool.get("name")
        ann = tool.get("annotations", {})
        if "delete" in tname.lower() or "remove" in tname.lower():
            print(f"FAIL: forbidden delete tool exposed: {tname}", file=sys.stderr)
            sys.exit(1)
        if tname in read_tools:
            if ann.get("readOnlyHint") is not True or ann.get("openWorldHint") is not False:
                print(f"FAIL: bad read-only annotations on {tname}: {ann!r}", file=sys.stderr)
                sys.exit(1)
        elif tname in write_tools:
            if ann.get("readOnlyHint") is not False or ann.get("destructiveHint") is not False or ann.get("openWorldHint") is not False:
                print(f"FAIL: bad write annotations on {tname}: {ann!r}", file=sys.stderr)
                sys.exit(1)

    send({"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": "list_profiles", "arguments": {}}})
    call_msg = recv_json("tools/call")
    call_res = call_msg.get("result", {})
    if "content" not in call_res:
        print(f"FAIL: tools/call response missing content: {call_msg!r}", file=sys.stderr)
        sys.exit(1)

    # Close stdin and verify no extra garbage is written to stdout on shutdown.
    assert proc.stdin is not None
    proc.stdin.close()
    trailing = proc.stdout.read() if proc.stdout else ""
    if trailing.strip() != "":
        print(f"FAIL: unexpected trailing stdout output: {trailing!r}", file=sys.stderr)
        sys.exit(1)

    rc = proc.wait(timeout=5)
    if rc != 0:
        stderr = proc.stderr.read() if proc.stderr else ""
        print(f"FAIL: helper exited with code {rc}; stderr={stderr!r}", file=sys.stderr)
        sys.exit(1)

    print(f"OK: 3 clean JSON-RPC 2.0 responses on stdout; 0 trailing bytes; {len(tools)} tools verified ({len(read_tools)} read-only, {len(write_tools)} write, 0 delete).")
    print(f"Sample tools/call result: isError={call_res.get('isError')} text={call_res['content'][0].get('text', '')[:120]!r}")
finally:
    if proc.poll() is None:
        proc.kill()
        proc.wait(timeout=3)
PY
