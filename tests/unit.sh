#! /bin/bash
set -euo pipefail

LANGUAGE=${1}
SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

if [ ! -f ${SCRIPT_DIR}/../${LANGUAGE}/unit.sh ]; then
  echo "No unit tests for ${LANGUAGE} yet"
  exit 0
fi

bash ${SCRIPT_DIR}/../${LANGUAGE}/unit.sh
