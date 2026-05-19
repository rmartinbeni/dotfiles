#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

TEST_DIR=$(mktemp -d)
trap 'rm -rf "${TEST_DIR}"' EXIT

cd "${TEST_DIR}"

MOCK_BIN_DIR="${TEST_DIR}/mock_bin"
mkdir -p "${MOCK_BIN_DIR}"
export PATH="${MOCK_BIN_DIR}:${PATH}"

cat << 'MOCK_EOF' > "${MOCK_BIN_DIR}/npm"
#!/bin/bash
if [[ "$1" == "init" ]]; then
  echo "{}" > package.json
  exit 0
elif [[ "$1" == "install" ]]; then
  exit 0
elif [[ "$1" == "pkg" && "$2" == "set" ]]; then
  ARG="$3"
  if [[ "$ARG" == scripts.* ]]; then
    KEY="${ARG%%=*}"
    VAL="${ARG#*=}"
    SCRIPT_NAME="${KEY#scripts.}"
    jq ".scripts[\"${SCRIPT_NAME}\"] = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  elif [[ "$ARG" == lint-staged.* ]]; then
    KEY="${ARG%%=*}"
    VAL="${ARG#*=}"
    GLOB="${KEY#lint-staged.}"
    jq ".[\"lint-staged\"][\"${GLOB}\"] = \"${VAL}\"" package.json > package.json.tmp && mv package.json.tmp package.json
  fi
  exit 0
fi
MOCK_EOF
chmod +x "${MOCK_BIN_DIR}/npm"

cat << 'MOCK_EOF' > "${MOCK_BIN_DIR}/npx"
#!/bin/bash
if [[ "$1" == "husky" && "$2" == "init" ]]; then
  mkdir -p .husky
  exit 0
fi
MOCK_EOF
chmod +x "${MOCK_BIN_DIR}/npx"

"${PROJECT_ROOT}/dot_local/bin/init-agentic-frontend"

if [[ ! -f "package.json" ]]; then
  echo "Error: package.json not found."
  exit 1
fi

if [[ ! -f ".prettierrc" ]]; then
  echo "Error: .prettierrc not found."
  exit 1
fi

if [[ ! -f ".eslintrc.js" ]]; then
  echo "Error: .eslintrc.js not found."
  exit 1
fi

if [[ ! -f ".husky/pre-commit" ]]; then
  echo "Error: .husky/pre-commit not found."
  exit 1
fi

if [[ ! -f "tsconfig.json" ]]; then
  echo "Error: tsconfig.json not found."
  exit 1
fi

echo "All tests passed!"
