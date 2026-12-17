#!/bin/bash
# Usage: build_stubs.sh OUTDIR [name ...]
set -e
here=$(cd "$(dirname "$0")" && pwd)
if [ -z "${PYTHON:-}" ]; then
    if command -v python >/dev/null; then PYTHON=python; else PYTHON=python3; fi
fi
exec "$PYTHON" "$here/build_stubs.py" "$@"
