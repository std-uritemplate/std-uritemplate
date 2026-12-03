#! /bin/bash
set -euo pipefail

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

(cd ${SCRIPT_DIR} && npm ci && npm run build && node --test "test/*.test.ts")
