#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <version>  (e.g. $0 1.0.1)" >&2
  exit 1
fi

VERSION="${1#v}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
FORMULA_PATH="${ROOT_DIR}/homebrew-tap/Formula/devdock.rb"
TARBALL_URL="https://github.com/sahsisunny/devdock/archive/refs/tags/v${VERSION}.tar.gz"

if [[ ! -f "${FORMULA_PATH}" ]]; then
  echo "Error: Formula not found at ${FORMULA_PATH}" >&2
  exit 1
fi

TMP_TARBALL="$(mktemp -t devdock-src.XXXXXX.tar.gz)"
trap 'rm -f "${TMP_TARBALL}"' EXIT

echo "Downloading ${TARBALL_URL}..."
curl -fsSL "${TARBALL_URL}" -o "${TMP_TARBALL}"

SHA256="$(shasum -a 256 "${TMP_TARBALL}" | awk '{print $1}')"
echo "Computed sha256: ${SHA256}"

python3 - "${FORMULA_PATH}" "${TARBALL_URL}" "${SHA256}" <<'PY'
import re
import sys
from pathlib import Path

formula_path = Path(sys.argv[1])
tarball_url = sys.argv[2]
sha256 = sys.argv[3]

text = formula_path.read_text(encoding="utf-8")
text, url_count = re.subn(r'^(\s*url\s+)"[^"]*"', rf'\1"{tarball_url}"', text, count=1, flags=re.MULTILINE)
text, sha_count = re.subn(r'^(\s*sha256\s+)"[^"]*"', rf'\1"{sha256}"', text, count=1, flags=re.MULTILINE)

if url_count != 1 or sha_count != 1:
    raise SystemExit(f"Failed to update url/sha256 in {formula_path} (url={url_count}, sha={sha_count})")

formula_path.write_text(text, encoding="utf-8")
PY

echo "Updated ${FORMULA_PATH}"
