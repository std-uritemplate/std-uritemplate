#! /bin/bash
set -euo pipefail

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

(cd ${SCRIPT_DIR} && go test ./...)
(cd ${SCRIPT_DIR}/v2 && go test ./...)
