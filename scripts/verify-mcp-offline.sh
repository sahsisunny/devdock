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

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VERIFY_STDIO="${SCRIPT_DIR}/verify-mcp-stdio.sh"

if ! command -v sandbox-exec >/dev/null 2>&1; then
    echo "SKIP: sandbox-exec is unavailable on this system; offline sandbox proof skipped."
    exit 0
fi

# Note: sandbox-exec is deprecated by Apple, so this check is best-effort.
if ! sandbox-exec -p '(version 1)(allow default)(deny network*)' /usr/bin/true >/dev/null 2>&1; then
    echo "SKIP: sandbox-exec cannot apply network-deny profile in this environment; offline proof skipped."
    exit 0
fi

echo "Running verify-mcp-stdio.sh under sandbox-exec (deny network*)..."
sandbox-exec -p '(version 1)(allow default)(deny network*)' "${VERIFY_STDIO}" "${BIN}"
echo "OK: devdock-mcp passed stdio verification with all network access denied."
